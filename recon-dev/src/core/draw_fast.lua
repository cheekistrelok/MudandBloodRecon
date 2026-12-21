--@export FAST
-- ---------------------------------------------------------------------------
-- Faster drawing of particles, smoke and ground decals (Recon sessions only;
-- outside one every function here hands straight back to the game's code).
-- Nothing on screen changes:
--   * off-screen culling: a particle, smoke puff or ground decal that cannot
--     reach the view is not drawn. It still updates every frame (it moves,
--     fades and expires as before), so when the camera gets there it is
--     drawn exactly where and how it would have been. The view is taken from
--     the transform in use when the loop runs (zoom and screen shake
--     included), and each sprite's reach from its image size, scale and
--     origin, plus a margin.
--   * particle atlas: the plain particle images are copied, texel for texel
--     and with their edge pixels repeated around them, into one texture, and
--     the plain particles are drawn through a SpriteBatch in the same order,
--     with the same transforms and colours. One draw call instead of one per
--     change of image. A particle whose image can't be copied exactly
--     (another filter, wrap, format, mipmaps, too big) is drawn as before.
--   * the colour is only set when it changes.
--   * the muzzle flash, bazooka flash and flare branches are kept as the
--     game has them (the flare still draws its random numbers, culled or
--     not, so the game's random sequence is untouched); the drawing state
--     left after the loop is the one the game's loop leaves.
-- FAST.CULL / FAST.ATLAS switch each part off; an error turns both off and
-- the game's own loop draws.
-- ---------------------------------------------------------------------------
FAST = { CULL = true, ATLAS = true, MARGIN = 4, failed = false, viewFrame = -1 }
local gfx = love.graphics
local colorFromBytes = love.math.colorFromBytes
local abs, sqrt, floor = math.abs, math.sqrt, math.floor

-- ---- the view -------------------------------------------------------------
-- world rectangle visible through the current transform and render target
function FAST.view()
  local w, h
  local cv = gfx.getCanvas()
  if cv and cv.getDimensions then w, h = cv:getDimensions() else w, h = gfx.getDimensions() end
  local x0, y0 = gfx.inverseTransformPoint(0, 0)
  local x1, y1 = gfx.inverseTransformPoint(w, 0)
  local x2, y2 = gfx.inverseTransformPoint(0, h)
  local x3, y3 = gfx.inverseTransformPoint(w, h)
  local m = FAST.MARGIN
  return math.min(x0, x1, x2, x3) - m, math.min(y0, y1, y2, y3) - m,
    math.max(x0, x1, x2, x3) + m, math.max(y0, y1, y2, y3) + m
end

-- half-diagonal and size of each image
local dims = setmetatable({}, { __mode = 'k' })
local function diag(img)
  local d = dims[img]
  if not d then
    local w, h = img:getDimensions()
    d = { sqrt(w * w + h * h), w, h }
    dims[img] = d
  end
  return d
end

-- can a sprite drawn at (x, y), scale s, origin (ox, oy) reach the view?
local vx0, vy0, vx1, vy1
local function seen(img, x, y, s, ox, oy)
  local r = (diag(img)[1] + abs(ox) + abs(oy)) * abs(s)
  if r ~= r then return true end
  return not (x + r < vx0 or x - r > vx1 or y + r < vy0 or y - r > vy1)
end

-- ---- the atlas ------------------------------------------------------------
local ATLAS = { SIZE = 2048, PAD = 2, MAXSIDE = 256, books = {}, quads = setmetatable({}, { __mode = 'k' }) }
FAST.atlas = ATLAS

-- the atlas page for images with this filter (made on first use)
local function book(fmin, fmag, anis)
  local key = fmin .. '|' .. fmag .. '|' .. tostring(anis)
  local b = ATLAS.books[key]
  if b == nil then
    local ok, cv = pcall(gfx.newCanvas, ATLAS.SIZE, ATLAS.SIZE, { dpiscale = 1 })
    if not ok or not cv then ATLAS.books[key] = false return false end
    cv:setFilter(fmin, fmag, anis)
    gfx.push('all')
    gfx.setCanvas(cv)
    gfx.clear(0, 0, 0, 0)
    gfx.pop()
    b = { canvas = cv, batch = gfx.newSpriteBatch(cv, 4096, 'stream'), x = 0, y = 0, rowH = 0,
      format = cv:getFormat() }
    ATLAS.books[key] = b
  end
  return b
end

-- copies img into an atlas: { book, quad } or false (draw it directly)
local function atlasPlace(img)
  local q = ATLAS.quads[img]
  if q ~= nil then return q end
  ATLAS.quads[img] = false
  if not img.typeOf or not img:typeOf('Image') then return false end
  if img:getMipmapCount() > 1 or img:getDPIScale() ~= 1 then return false end
  local wx, wy = img:getWrap()
  if wx ~= 'clamp' or wy ~= 'clamp' then return false end
  local w, h = img:getPixelDimensions()
  if w > ATLAS.MAXSIDE or h > ATLAS.MAXSIDE then return false end
  local fmin, fmag, anis = img:getFilter()
  local b = book(fmin, fmag, anis)
  if not b or img:getFormat() ~= b.format then return false end
  local P, S = ATLAS.PAD, ATLAS.SIZE
  local cw, ch = w + 2 * P, h + 2 * P
  if b.x + cw > S then b.x, b.y, b.rowH = 0, b.y + b.rowH, 0 end
  if b.y + ch > S then return false end              -- page full: drawn directly
  local x, y = b.x, b.y
  b.x, b.rowH = b.x + cw, math.max(b.rowH, ch)
  -- the copy: exact texels ('replace', premultiplied: no blending, no
  -- alpha applied), then the edge rows and columns repeated PAD times, so
  -- filtering at the edges reads what the image's own clamp would give
  FAST.flush()
  gfx.push('all')
  gfx.origin()
  gfx.setScissor()
  gfx.setShader()
  gfx.setCanvas(b.canvas)
  gfx.setBlendMode('replace', 'premultiplied')
  gfx.setColor(1, 1, 1, 1)
  img:setFilter('nearest', 'nearest')
  local nq = gfx.newQuad
  gfx.draw(img, x + P, y + P)
  gfx.draw(img, nq(0, 0, w, 1, w, h), x + P, y, 0, 1, P)
  gfx.draw(img, nq(0, h - 1, w, 1, w, h), x + P, y + P + h, 0, 1, P)
  gfx.draw(img, nq(0, 0, 1, h, w, h), x, y + P, 0, P, 1)
  gfx.draw(img, nq(w - 1, 0, 1, h, w, h), x + P + w, y + P, 0, P, 1)
  gfx.draw(img, nq(0, 0, 1, 1, w, h), x, y, 0, P, P)
  gfx.draw(img, nq(w - 1, 0, 1, 1, w, h), x + P + w, y, 0, P, P)
  gfx.draw(img, nq(0, h - 1, 1, 1, w, h), x, y + P + h, 0, P, P)
  gfx.draw(img, nq(w - 1, h - 1, 1, 1, w, h), x + P + w, y + P + h, 0, P, P)
  img:setFilter(fmin, fmag, anis)
  gfx.pop()
  q = { b, nq(x + P, y + P, w, h, S, S) }
  ATLAS.quads[img] = q
  return q
end

-- the batch being filled, and the colour last given to it
local cur, curR, curG, curB, curA = nil
function FAST.flush()
  if cur and cur.batch:getCount() > 0 then
    local r, gg, bb, a = gfx.getColor()
    gfx.setColor(1, 1, 1, 1)
    gfx.draw(cur.batch)
    gfx.setColor(r, gg, bb, a)
    cur.batch:clear()
  end
  cur = nil
end

-- a plain particle: batched when its image is in an atlas, else drawn
local function plain(img, x, y, rot, s, ox, oy, r, gg, bb, a)
  local q = FAST.ATLAS and img and atlasPlace(img)
  if q then
    local b = q[1]
    if cur ~= b then FAST.flush() cur = b curR = nil end
    if r ~= curR or gg ~= curG or bb ~= curB or a ~= curA then
      b.batch:setColor(r, gg, bb, a)
      curR, curG, curB, curA = r, gg, bb, a
    end
    b.batch:add(q[2], x, y, rot, s, s, ox, oy)
    if b.batch:getCount() >= b.batch:getBufferSize() then FAST.flush() end
    return false                       -- the global colour was not set
  end
  FAST.flush()
  gfx.setColor(r, gg, bb, a)
  gfx.draw(img, x, y, rot, s, s, ox, oy)
  return true
end

-- ---- the game's particle loop (drawFiles: drawState0) ----------------------
local function particles(p, casings)
  local list = p.particles
  local n = #list
  if n == 0 then return end
  local cull = FAST.CULL
  if cull then vx0, vy0, vx1, vy1 = FAST.view() end
  local last                          -- the colour the game's loop would leave set
  cur = nil
  for i = 1, n do
    local q = list[i]
    local t = q.typez
    local img = _G[q.sprite]
    local r, gg, bb, a = colorFromBytes(255, 255, 255, q.alpha)
    if casings and t == 'cannonCasing' then
      FAST.flush()
      casings.draw(q)
      last = false
    elseif t == 'muzzleFlash' then
      FAST.flush()
      gfx.setColor(r, gg, bb, a)
      local s, ox, oy = q.scale, q.xoffset, q.yoffset - 20
      if not cull or not img or seen(img, q.x, q.y, s * 1.1, ox, oy) then
        if not casings then gfx.setShader(muzzleFlashShader) end
        gfx.setBlendMode('add')
        gfx.draw(img, q.x, q.y, q.innerRotation, s, s, ox, oy)
        if not casings then gfx.setShader() end
        local al = q.alpha
        if casings then gfx.setColor(colorFromBytes(255, 230, 160, math.min(180, al))) else gfx.setColor(255, 230, 160, math.min(180, al)) end
        gfx.draw(img, q.x, q.y, q.innerRotation, s * 1.1, s * 1.1, ox, oy)
        gfx.setBlendMode('alpha')
      else
        if not casings then gfx.setShader(muzzleFlashShader) end
        if not casings then gfx.setShader() end
        if casings then gfx.setColor(colorFromBytes(255, 230, 160, math.min(180, q.alpha))) else gfx.setColor(255, 230, 160, math.min(180, q.alpha)) end
        gfx.setBlendMode('alpha')
      end
      last = false
    elseif t == 'flarePart' or t == 'redFlarePart' then
      FAST.flush()
      gfx.setColor(r, gg, bb, a)
      if randNbr(100) < 50 then
        local flareScale = randNbr(15) / 10
        local rot = math.rad(randNbr(360))
        if not cull or not img or seen(img, q.x, q.y, flareScale, q.xoffset, q.yoffset) then
          gfx.draw(img, q.x, q.y, rot, flareScale, flareScale, q.xoffset, q.yoffset)
        end
      end
      last = false
    else
      local oy = t == 'bazookaFlash' and q.yoffset - 20 or q.yoffset
      if not img then
        FAST.flush()
        gfx.setColor(r, gg, bb, a)
        gfx.draw(img, q.x, q.y, q.innerRotation, q.scale, q.scale, q.xoffset, oy)   -- the game's own error
      elseif not cull or seen(img, q.x, q.y, q.scale, q.xoffset, oy) then
        if plain(img, q.x, q.y, q.innerRotation, q.scale, q.xoffset, oy, r, gg, bb, a) then last = false
        else last = q end
      else
        last = q
      end
    end
  end
  FAST.flush()
  if last then gfx.setColor(colorFromBytes(255, 255, 255, last.alpha)) end
end

-- ---- the game's smoke loop (topParticles) ---------------------------------
local function topParticles(p, casings)
  local list = p.topParticles
  local n = #list
  if n == 0 then return end
  local cull = FAST.CULL
  if cull then vx0, vy0, vx1, vy1 = FAST.view() end
  local last
  cur = nil
  for i = 1, n do
    local q = list[i]
    local img = _G[q.sprite]
    local r, gg, bb, a = colorFromBytes(255, 255, 255, q.alpha)
    if casings and q.typez == 'cannonCasing' then
      FAST.flush()
      casings.draw(q)
      last = false
    elseif not img then
      FAST.flush()
      gfx.setColor(r, gg, bb, a)
      gfx.draw(img, q.x, q.y, q.innerRotation, q.scale, q.scale, q.xoffset, q.yoffset)
    elseif not cull or seen(img, q.x, q.y, q.scale, q.xoffset, q.yoffset) then
      if plain(img, q.x, q.y, q.innerRotation, q.scale, q.xoffset, q.yoffset, r, gg, bb, a) then last = false
      else last = q end
    else
      last = q
    end
  end
  FAST.flush()
  if last then gfx.setColor(colorFromBytes(255, 255, 255, last.alpha)) end
end

-- the entry points the qm.toml patches call: true = drawn here, false = the
-- game draws (outside a session, or after an error)
local function run(fn, casings)
  if not session or FAST.failed or not (FAST.CULL or FAST.ATLAS) then return false end
  local p = player
  if type(p) ~= 'table' then return false end
  local ok, err = pcall(fn, p, casings)
  if not ok then
    FAST.failed = true
    cur = nil
    pcall(gfx.setShader)
    pcall(gfx.setBlendMode, 'alpha')
    log('Fast particle drawing switched off: ' .. tostring(err))
    return false
  end
  return true
end
function QM_ReconDrawParticles(casings) return run(particles, casings) end
function QM_ReconDrawTopParticles(casings) return run(topParticles, casings) end

-- The largest native destruction check reaches live rounds at 2x radius.
function QM_ReconBlastSkip(d, x, y, radius)
  if not session then return false end
  if d.reconJungle then return true end -- handled separately by JUNGLE.blast
  if not (d.x and d.y) then return false end
  return math.abs(d.x-x) > 2*radius or math.abs(d.y-y) > 2*radius
end

-- a ground decal (deco): drawn centred, at size / 10
function QM_ReconDecoSeen(img, d)
  if not session or not FAST.CULL or FAST.failed then return true end
  local frame = R.frame
  if FAST.viewFrame ~= frame then
    FAST.viewFrame = frame
    FAST.dv = { FAST.view() }
  end
  local v = FAST.dv
  local rr = diag(img)[1] * 0.5 * abs((d.size or 0) / 10)
  if rr ~= rr then return true end
  local x, y = d.x, d.y
  return not (x + rr < v[1] or x - rr > v[3] or y + rr < v[2] or y - rr > v[4])
end

-- ---- cached name matches (the game's fire update) ----------------------------
-- fireUpdate tests every ground decal's name against "liveRoundLarge",
-- "liveRoundMed" and "liveRoundSmall" for every fire, every second. The
-- answer for a name never changes, so it is worked out once.
local matches = {}
function QM_ReconMatch(s, pat)
  local c = matches[pat]
  if not c then c = {} matches[pat] = c end
  local r = c[s]
  if r == nil then
    r = string.match(s, pat) or false
    c[s] = r
  end
  return r
end

function FAST.reset()
  FAST.viewFrame = -1
  cur = nil
end

-- made ahead (first frames of a mission), so the first blast doesn't pay
-- for a new 2048 px canvas: the page for the default filter
function FAST.prewarm()
  if not FAST.ATLAS then return end
  local fmin, fmag, anis = gfx.getDefaultFilter()
  book(fmin, fmag, anis)
end
