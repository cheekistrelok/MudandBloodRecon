local TAG, oldRun, VANILLA_H, SECTORS, ROW_NAMES, MENU_BTN, PX, MAP, INK, INK_GREEN, R, RADIO, WEATHER, REPORT, CLOCK, squad, session, initializing, pendingStart, pendingLeave, hudShifted, savedScreeny, captured, fonts, blankImage, message, messageTimer, sheetImage, silentSource, lastTapKey, lastTapTime; do  -- src/core/header.lua


TAG = '[Recon]'
oldRun = love.run

VANILLA_H = 720
SECTORS = 5
ROW_NAMES = { 'A', 'B', 'C', 'D', 'E' }

-- Menu button (screen coordinates, top-left corner of the main menu)
MENU_BTN = { x = 25, y = 20, w = 190, h = 44, label = 'Recon test' }

-- Map panel (screen coordinates, left side of the screen)
-- Every measurement is a multiple of PX: the paper sheet is generated at
-- 1/PX resolution and scaled up with nearest filtering (vanilla pixel look).
PX = 4
MAP = { px = 12, py = 66, pw = 536, ph = 588, ml = 40, mt = 64, size = 480 }
MAP.gx, MAP.gy = MAP.px + MAP.ml, MAP.py + MAP.mt
INK = { 0.13, 0.13, 0.10 }
INK_GREEN = { 0.14, 0.30, 0.13 }

R = { mapW = 12600, mapH = 12600, mapOpen = false, rivers = {}, LZR = 320 }   -- LZR: room a helicopter needs to land
RADIO, WEATHER, REPORT, CLOCK = {}, {}, {}, {}   -- in-mission radio, weather, after-action report, clock (filled in further down)
squad = {}               -- squad folder, roster and stats (filled in further down)
session = nil            -- non-nil while the Recon test field is running
initializing = false     -- true while newProfile builds the field
pendingStart, pendingLeave = false, false
hudShifted, savedScreeny = false, 0
captured = {}            -- mouse buttons whose press we swallowed
fonts = {}
blankImage = nil
message, messageTimer = nil, 0
sheetImage = nil
silentSource = nil
lastTapKey, lastTapTime = nil, 0

end
local clamp, num, log, toast, active, currentPlayer, onMainMenu, inRect, font, blank, playSound, sectorName, maxCamX, maxCamY; do  -- src/core/helpers.lua
-- ---------------------------------------------------------------------------
-- small helpers
-- ---------------------------------------------------------------------------
function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

function num(v, fallback)
  if type(v) == 'number' then return v end
  return fallback
end

function log(txt)
  print(TAG .. ' ' .. tostring(txt))
end

function toast(txt)
  message, messageTimer = txt, 4
  log(txt)
end

function active()
  return session ~= nil
end

function currentPlayer()
  if type(player) == 'table' then return player end
  return nil
end

function onMainMenu()
  local p = currentPlayer()
  return (not session) and p ~= nil and p.gameState ~= 0 and menuPage == 1
end

function inRect(mx, my, x, y, w, h)
  return mx >= x and mx < x + w and my >= y and my < y + h
end

function font(size)
  if not fonts[size] then fonts[size] = love.graphics.newFont(size) end
  return fonts[size]
end

function blank()
  if not blankImage then
    blankImage = love.graphics.newImage(love.image.newImageData(1, 1))
  end
  return blankImage
end

function playSound(name)
  pcall(function()
    local snd = _G[name]
    if snd and snd.clone then snd:clone():play() end
  end)
end

function sectorName(x, y)
  local col = clamp(math.floor(x / (R.mapW / SECTORS)) + 1, 1, SECTORS)
  local row = clamp(math.floor(y / (R.mapH / SECTORS)) + 1, 1, SECTORS)
  return ROW_NAMES[row] .. col
end

function maxCamX()
  local p = currentPlayer()
  return num(p and p.endLine, R.mapW) - 1000   -- vanilla horizontal limit
end

function maxCamY()
  return math.max(0, R.mapH - VANILLA_H)
end

end
local ZOOM; do  -- src/world/zoom.lua
-- ---------------------------------------------------------------------------
-- Zoom (mouse wheel, test map only): 2x closer to 4x wider than the vanilla
-- view. The world is drawn scaled about the middle of the screen (inserted
-- where drawState0 sets up its camera, undone where the HUD starts, so the
-- HUD stays as it is). Vanilla turns the mouse into map positions as
-- mouse + screenx, so while it handles the world it is given the mouse
-- position the zoomed view stands for; over HUD buttons it gets the real one.
-- The camera limits follow the zoom, so the view stays on the map.
-- ---------------------------------------------------------------------------
ZOOM = { z = 1, target = 1, MIN = 0.25, MAX = 2, STEP = 1.2, phase = nil, gen = 0 }

-- the camera clamped for the current zoom (screen middle stays the view's middle)
function ZOOM.clampCam(x, y)
  local dx, dy = 640 - 640 / ZOOM.z, 360 - 360 / ZOOM.z
  return clamp(x, -dx, maxCamX() + dx), clamp(y, -dy, maxCamY() + dy)
end

-- the map rectangle on screen: x0, y0, x1, y1
function ZOOM.view(p)
  local cx, cy = num(p.screenx, 0) + 640, num(p.screeny, 0) + 360
  return cx - 640 / ZOOM.z, cy - 360 / ZOOM.z, cx + 640 / ZOOM.z, cy + 360 / ZOOM.z
end

-- a real screen position -> the position vanilla should see (mouse + screenx = map point)
function ZOOM.toVanilla(mx, my)
  return 640 + (mx - 640) / ZOOM.z, 360 + (my - 360) / ZOOM.z
end

-- is the real mouse over one of the HUD's buttons? (soldier / vehicle buttons
-- are on the map, not the HUD)
function ZOOM.overHud(mx, my)
  if ZOOM.cacheGen == ZOOM.gen and ZOOM.cacheX == mx and ZOOM.cacheY == my then return ZOOM.cacheHit end
  local hit = false
  local p = currentPlayer()
  local list = rawget(_G, 'buttons')
  if p and type(list) == 'table' then
    local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
    for _, b in ipairs(list) do
      if type(b) == 'table' and type(b.X) == 'number' and type(b.label) == 'string'
        and not b.label:match('^troop_') and not b.label:match('^veh_') then
        local x, y = mx + sx, my + sy
        if x > b.X and x < b.X + num(b.width, 0) and y > b.Y and y < b.Y + num(b.height, 0) then hit = true break end
      end
    end
  end
  ZOOM.cacheGen, ZOOM.cacheX, ZOOM.cacheY, ZOOM.cacheHit = ZOOM.gen, mx, my, hit
  return hit
end

-- Cheeki's debug menu (F7) is on screen: it was drawn this frame or the last
-- (seen through its title, see install). It gets the real mouse, wheel and keys.
function R.debugOpen()
  return R.debugFrame ~= nil and num(R.frame, 0) - R.debugFrame <= 1
end

function ZOOM.mouseIsWorld(mx, my)
  return session ~= nil and not session.portraitDrag and ZOOM.z ~= 1 and not R.debugOpen() and ZOOM.phase == 'world' and not ZOOM.overHud(mx, my)
end

-- run fn with vanilla seeing the zoomed mouse
function ZOOM.inWorld(fn, ...)
  local before = ZOOM.phase
  ZOOM.phase = 'world'
  ZOOM.gen = ZOOM.gen + 1
  local ret = { n = 0 }
  local function keep(...) ret = { n = select('#', ...), ... } end
  keep(pcall(fn, ...))
  ZOOM.phase = before
  if not ret[1] then error(ret[2], 0) end
  return unpack(ret, 2, ret.n)
end

function ZOOM.wheel(dy, mx, my)
  if dy == 0 then return end
  ZOOM.target = clamp(ZOOM.target * (ZOOM.STEP ^ dy), ZOOM.MIN, ZOOM.MAX)
  if math.abs(ZOOM.target - 1) < 0.04 then ZOOM.target = 1 end
  ZOOM.anchor = { mx, my }
end

-- eases toward the wheel's zoom, keeping the map point under the mouse in place
function ZOOM.update(p, dt)
  if ZOOM.z == ZOOM.target then return end
  local old = ZOOM.z
  local nz = old + (ZOOM.target - old) * math.min(1, (dt or 0.016) * 14)
  if math.abs(nz - ZOOM.target) < 0.002 then nz = ZOOM.target end
  local a = ZOOM.anchor or { 640, 360 }
  local sx, sy = num(p.masterScreenx, num(p.screenx, 0)), num(p.masterScreeny, num(p.screeny, 0))
  local wx, wy = sx + 640 + (a[1] - 640) / old, sy + 360 + (a[2] - 360) / old
  ZOOM.z = nz
  sx, sy = ZOOM.clampCam(wx - 640 - (a[1] - 640) / nz, wy - 360 - (a[2] - 360) / nz)
  p.masterScreenx, p.masterScreeny = sx, sy
  p.screenx, p.screeny = sx, sy
end

function ZOOM.reset()
  ZOOM.z, ZOOM.target, ZOOM.anchor, ZOOM.phase = 1, 1, nil, nil
end

end
do  -- src/core/qm_globals.lua
-- ---------------------------------------------------------------------------
-- Globals used by the qm.toml patches
-- ---------------------------------------------------------------------------

-- Vanilla code limits things to y 0..720 (and a few off-map margins such as
-- 900 / 1010). During a Recon session the same margin is kept relative to
-- the bottom of the taller map: 710 -> mapH - 10, 720 -> mapH, and so on.
function QM_ReconYMax(v)
  if session then return v + (R.mapH - VANILLA_H) end
  return v
end

end
local PERF, endHudShift; do  -- src/core/performance.lua
-- ---------------------------------------------------------------------------
-- Explosion and particle housekeeping. Only during a Recon session; outside
-- one every function below hands straight back to the game's own code.
--   * finished explosions are dropped wherever they are (the game only drops
--     them within 1000 px of the camera, so off-screen ones pile up forever)
--   * an explosion only runs its damage checks on soldiers it can reach
--     (a grid of the soldiers, built once a frame when something explodes)
--   * particleUpdate removes dead particles in one pass at the end (the game
--     shifts the whole list once per dead particle)
--   * removed particle tables are cleared and reused for new particles
-- ---------------------------------------------------------------------------
PERF = {
  CELL = 256,          -- soldier grid cell (px)
  MARGIN = 64,         -- slack for soldiers that moved since the grid was built
  POOL_MAX = 16384,    -- spare particle tables kept (big fights run 30,000+ particles)
  frame = 0, gridFrame = -1, grid = {}, inGrid = {},
  near = nil, nearFor = nil, nearFrame = -1,
  dead = {}, deadN = 0, pool = {}, inUpdate = false,
}

-- Run after native damage, terrain, and support updates. Both Steam renderers
-- advance currentFrame only on draw, and skip visuals >=1000px from center.
function PERF.purgeExplosions(p,dt)
  PERF.nearFor,PERF.near=nil,nil
  local list = p and p.explosions
  if type(list) ~= 'table' then return end
  local n,j=#list,0
  if n==0 then return end
  local cx=p.screenx and p.screenx+640
  local cy=p.screeny and p.screeny+360
  for i=1,n do
    local e=list[i]
    if type(e)=='table' and e.tag~='delete' and type(e.currentFrame)=='number'
      and e.currentFrame<7 and type(e.x)=='number' and type(e.y)=='number'
      and (not cx or not cy or (e.x-cx)^2+(e.y-cy)^2<1000^2) then
      -- Normal playback takes 12 draws. Bound stalled entries without
      -- double-advancing frames or cutting short low-FPS animations.
      if e.reconLastFrame~=e.currentFrame then
        e.reconLastFrame,e.reconStalled=e.currentFrame,0
      elseif pause~=1 then
        e.reconStalled=e.reconStalled+(dt or 0)
      end
      if e.reconStalled<0.2 then
        j=j+1
        if j~=i then list[j]=e end
      end
    end
  end
  for i = j + 1, n do list[i] = nil end
end

function PERF.buildGrid(p)
  PERF.gridFrame = PERF.frame
  local grid, inGrid, C = {}, {}, PERF.CELL
  for _, d in ipairs(p and p.deployedTroops or {}) do
    if type(d) == 'table' and type(d.x) == 'number' and type(d.y) == 'number' then
      local key = math.floor(d.x / C) * 65536 + math.floor(d.y / C)
      local cell = grid[key]
      if not cell then cell = {} grid[key] = cell end
      cell[#cell + 1] = d
      inGrid[d] = true
    end
  end
  PERF.grid, PERF.inGrid = grid, inGrid
end

-- the soldiers an explosion can touch: exploDamageCheck does nothing past
-- fragRadius * 2 (and blastRadius / 2) except finish off a dying soldier,
-- which the caller still lets through. nil: check everyone.
function PERF.nearSet(p, explo)
  local fr, br = explo.fragRadius, explo.blastRadius
  if type(fr) ~= 'number' or type(br) ~= 'number' or type(explo.x) ~= 'number' or type(explo.y) ~= 'number' then
    return nil
  end
  if PERF.gridFrame ~= PERF.frame then PERF.buildGrid(p) end
  local r = math.max(fr * 2, br / 2) + PERF.MARGIN
  local C, x, y = PERF.CELL, explo.x, explo.y
  local set, grid = {}, PERF.grid
  for cx = math.floor((x - r) / C), math.floor((x + r) / C) do
    for cy = math.floor((y - r) / C), math.floor((y + r) / C) do
      local cell = grid[cx * 65536 + cy]
      if cell then
        for _, d in ipairs(cell) do
          if (d.x - x) ^ 2 + (d.y - y) ^ 2 <= r * r then set[d] = true end
        end
      end
    end
  end
  return set
end

-- false: this soldier is out of the explosion's reach (skip the game's check)
function PERF.reaches(dude, explo)
  if PERF.nearFor ~= explo or PERF.nearFrame ~= PERF.frame then
    PERF.nearFor, PERF.nearFrame = explo, PERF.frame
    PERF.near = PERF.nearSet(currentPlayer(), explo)
  end
  local near = PERF.near
  if not near or near[dude] or not PERF.inGrid[dude] then return true end   -- (new this frame: checked)
  return num(dude.health, 0) <= 10 and num(dude.called, 0) == 0             -- dying: the game finishes him off
end

-- particleUpdate's removals (qm.toml routes them here): marked now, removed
-- in one pass when particleUpdate is done
function QM_ReconPartKill(i, ticle)
  if session and PERF.inUpdate and type(ticle) == 'table' then
    if not PERF.dead[ticle] then
      PERF.dead[ticle] = true
      PERF.deadN = PERF.deadN + 1
    end
    return
  end
  local p = currentPlayer()
  if p and type(p.particles) == 'table' then table.remove(p.particles, i) end
end

function PERF.compact(p)
  if PERF.deadN == 0 then return end
  local dead, found = PERF.dead, {}
  PERF.dead, PERF.deadN = {}, 0
  local list = p and p.particles
  if type(list) ~= 'table' then return end
  local n, j = #list, 0
  for i = 1, n do
    local t = list[i]
    if dead[t] then
      found[t] = true
    else
      j = j + 1
      list[j] = t
    end
  end
  for i = j + 1, n do list[i] = nil end
  -- the removed tables, emptied, for the next particles
  local pool = PERF.pool
  for t in pairs(found) do
    if #pool >= PERF.POOL_MAX then break end
    for k in pairs(t) do t[k] = nil end
    pool[#pool + 1] = t
  end
end

-- every `newPart = {}` of the game (qm.toml): a spare table when there is one
function QM_ReconNewPart()
  if session then
    local pool = PERF.pool
    local n = #pool
    if n > 0 then
      local t = pool[n]
      pool[n] = nil
      return t
    end
  end
  return {}
end

function PERF.reset()
  PERF.pool, PERF.dead, PERF.deadN = {}, {}, 0
  PERF.grid, PERF.inGrid, PERF.gridFrame = {}, {}, -1
  PERF.near, PERF.nearFor, PERF.inUpdate = nil, nil, false
end

-- Called (from the displayMousePromptIcons hook) right where drawState0 stops drawing
-- the world and starts drawing the HUD. Much of the vanilla HUD is placed at
-- a fixed y without player.screeny (the game never scrolled vertically), so
-- for the rest of the frame the HUD is drawn with the vertical scroll removed.
function QM_ReconHudBegin()
  local p = currentPlayer()
  if session and not hudShifted and p and type(p.screeny) == 'number' then
    savedScreeny = p.screeny
    love.graphics.translate(0, savedScreeny)
    p.screeny = 0
    hudShifted = true
  end
end

function endHudShift()
  if hudShifted then
    local p = currentPlayer()
    if p then p.screeny = savedScreeny end
    hudShifted = false
  end
end


-- The game applies losses in both moraleHit and direct event handlers.
function QM_ReconMoraleLoss(d, amount)
  if session and d and d.faction=='allied' and amount>0 then return amount*.5 end
  return amount
end

-- Debris rolls twice per frame for 15-second smoke puffs. Allow a short
-- burst for isolated hits, then 240 puffs per second across all fragments.
function PERF.refillSmoke(dt)
  session.smokeBudget = math.min(48, (session.smokeBudget or 48) + 240 * dt)
end

function QM_ReconTrail(kind)
  if kind ~= 'smokeDrip' or not session then return true end
  local left = session.smokeBudget or 48
  if left < 1 then return false end
  session.smokeBudget = left - 1
  return true
end

-- Bound cosmetic loops only. Preserve the original control flow and all damage.
function QM_ReconFxCount(n,limit)
  if not session then return n end
  if PERF.fxFrame~=PERF.frame then PERF.fxFrame,PERF.fxLeft=PERF.frame,140 end
  local count=math.min(math.floor(n),limit,PERF.fxLeft)
  PERF.fxLeft=PERF.fxLeft-count
  return count
end
end
local FAST; do  -- src/core/draw_fast.lua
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
end
local planRivers, placeRivers; do  -- src/world/rivers.lua
-- ---------------------------------------------------------------------------
-- Rivers
--
-- The vanilla river is one straight 155 x 1128 sprite. Here it is cut into
-- short slices (several source offsets, each also mirrored), the back edge of
-- each slice is feathered, and the slices are chained along a winding path:
-- each one rotated to the path direction and overlapping the previous one by
-- half, so the joins blend into one continuous river of any length or shape.
-- Water behaviour comes from the same "water" groundType the vanilla river
-- uses (splash footsteps, ripples, drips, fire put out, bullet and shell
-- impacts on water), laid along the path as overlapping circles.
-- ---------------------------------------------------------------------------
local RIVER = {
  sliceLen = 128,      -- source pixels per slice
  feather = 48,        -- feathered pixels at the back of each slice
  variants = 6,        -- source offsets (x2 with mirroring)
  waterHalf = 45,      -- half the width of the open water in the sprite
  baseStep = 64,       -- path step = half a slice, at scale 1
  maxRivers = 3,
}
local riverSlices, riverCores = nil, nil

-- Each slice also gets a water-only twin ("core"): the same pixels with the
-- banks cut away row by row (kept 3px inside the darker rim, soft sides).
-- Where rivers cross, the cores are drawn over both rivers, so each river's
-- water covers the other's banks and they flow through each other.
local function waterExtents(src, y0, L, sw, flip)
  local ext = {}
  for y = 0, L - 1 do
    local l, r = sw, -1
    for x = 0, sw - 1 do
      local sx = x
      if flip == 1 then sx = sw - 1 - x end
      local cr, _, cb, ca = src:getPixel(sx, y0 + y)
      if ca > 0.78 and cb > cr + 0.1 then
        if x < l then l = x end
        if x > r then r = x end
      end
    end
    ext[y] = { l, r }
  end
  return ext
end

local function buildRiverSlices()
  if riverSlices then return riverSlices, riverCores end
  local src = love.image.newImageData('sprites/river.png')
  local sw, sh = src:getWidth(), src:getHeight()
  local L, F = RIVER.sliceLen, RIVER.feather
  local list, cores = {}, {}
  for v = 1, RIVER.variants do
    local y0 = 100 + math.floor((sh - 200 - L) * (v - 1) / (RIVER.variants - 1))
    for flip = 0, 1 do
      local ext = waterExtents(src, y0, L, sw, flip)
      local data = love.image.newImageData(sw, L)
      data:mapPixel(function(x, y)
        local sx = x
        if flip == 1 then sx = sw - 1 - x end
        local r, g, b, a = src:getPixel(sx, y0 + y)
        if y < F then a = a * (y / F) end
        return r, g, b, a
      end)
      local core = love.image.newImageData(sw, L)
      core:mapPixel(function(x, y)
        local r, g, b, a = data:getPixel(x, y)
        local inside = math.min(x - ext[y][1], ext[y][2] - x) - 3
        if inside < 0 then return r, g, b, 0 end
        return r, g, b, a * math.min(1, (inside + 1) / 4)
      end)
      local n = #list + 1
      rawset(_G, 'reconRiverSlice' .. n, love.graphics.newImage(data))
      rawset(_G, 'reconRiverCore' .. n, love.graphics.newImage(core))
      list[n] = 'reconRiverSlice' .. n
      cores[n] = 'reconRiverCore' .. n
    end
  end
  riverSlices, riverCores = list, cores
  return list, cores
end

local function wrapAngle(a)
  return (a + math.pi) % (2 * math.pi) - math.pi
end

-- A path from one map edge to another (opposite edge 70%, a neighbouring
-- edge 30%). The heading is pulled toward the exit and pushed around by two
-- octaves of noise, with a limited turn rate, so the river weaves naturally;
-- a low meander value gives a fairly straight river.
local function riverPath()
  local W, H = R.mapW, R.mapH
  local rnd = love.math.random
  local scale = 0.8 + rnd() * 0.5
  local step = RIVER.baseStep * scale
  local function edgePoint(side)
    local m = 900
    if side == 1 then return rnd(m, W - m), -250
    elseif side == 2 then return W + 250, rnd(m, H - m)
    elseif side == 3 then return rnd(m, W - m), H + 250
    end
    return -250, rnd(m, H - m)
  end
  local entry = rnd(1, 4)
  local exit = (entry + 1) % 4 + 1                       -- opposite edge
  if rnd() < 0.3 then
    if rnd() < 0.5 then exit = entry % 4 + 1 else exit = (entry + 2) % 4 + 1 end
  end
  local x, y = edgePoint(entry)
  local gx, gy = edgePoint(exit)
  local heading = math.atan2(gy - y, gx - x)
  local meander = (rnd() ^ 0.7) * 1.15
  local freq = 0.00025 + rnd() * 0.0005
  local seedA, seedB = rnd() * 1000, rnd() * 1000
  local maxTurn = step / 380
  local pts = { { x, y } }
  local travelled = 0
  for _ = 1, 3000 do
    local toGoal = math.atan2(gy - y, gx - x)
    local wobble = clamp((love.math.noise(seedA, travelled * freq) - 0.5) * 3, -1, 1) * meander
      + (love.math.noise(seedB, travelled * freq * 3.1) - 0.5) * 0.5 * meander
    local turn = clamp(wrapAngle(toGoal + wobble - heading), -maxTurn, maxTurn)
    heading = heading + turn
    x, y = x + math.cos(heading) * step, y + math.sin(heading) * step
    travelled = travelled + step
    pts[#pts + 1] = { x, y }
    if (gx - x) ^ 2 + (gy - y) ^ 2 < (step * 2) ^ 2 then break end
    if travelled > 1500 and (x < -400 or y < -400 or x > W + 400 or y > H + 400) then break end
  end
  return pts, scale, step
end

-- the pixel line for the M map: one texel per cell the river passes through
function R.riverTexels(pts)
  local tpw = MAP.size / PX
  local seen, list = {}, {}
  for i = 2, #pts do
    local ax, ay = pts[i - 1][1] / R.mapW * tpw, pts[i - 1][2] / R.mapH * tpw
    local bx, by = pts[i][1] / R.mapW * tpw, pts[i][2] / R.mapH * tpw
    local n = math.max(1, math.ceil(math.max(math.abs(bx - ax), math.abs(by - ay)) * 2))
    for k = 0, n do
      local tx = math.floor(ax + (bx - ax) * k / n)
      local ty = math.floor(ay + (by - ay) * k / n)
      if tx >= 0 and ty >= 0 and tx < tpw and ty < tpw then
        local key = ty * 4096 + tx
        if not seen[key] then
          seen[key] = true
          list[#list + 1] = { tx, ty }
        end
      end
    end
  end
  return list
end

function R.pathRotation(pts, i)
  local a, b = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
  return math.atan2(-(b[1] - a[1]), b[2] - a[2])   -- slice's long axis along the path
end

local function placeRiver(field, pts, scale)
  local slices = buildRiverSlices()
  local half = RIVER.waterHalf * scale
  local used = {}
  for i, p in ipairs(pts) do
    local id = love.math.random(1, 2147483646)
    used[i] = love.math.random(1, #slices)
    field.deco[#field.deco + 1] = {
      name = slices[used[i]],
      x = p[1], y = p[2], size = 10 * scale,
      rotation = R.pathRotation(pts, i),
      imunity = 1, radius = half, cheeseID = id, reconRiver = true,
    }
    local wetRadius=R.roads.waterRadius(p[1],p[2],half)
    if wetRadius>0 then
      field.groundType[#field.groundType + 1] = {
        name = 'water', incline = 0, x = p[1], y = p[2],
        radius = wetRadius, width = 0, length = 0, offSet = 0,
        noisy = 'yes', noiseRange = 300, slowy = 'yes', parts = 'no', smoke = 'no',
        water = 'no', cover = 0, midpoint = 0, cheeseID = id,
      }
    end
  end
  return used
end

-- water-only cores over every stretch of a river near another river
-- (drawn after all rivers, so they sit on top of both)
local CROSS_PAD = 5
function R.addCrossings(field)
  local _, cores = buildRiverSlices()
  for i, A in ipairs(R.rivers) do
    local mark = {}
    for j, B in ipairs(R.rivers) do
      if j ~= i then
        local reach = (A.half + B.half + 90 * (A.scale + B.scale) / 2) ^ 2
        for ia, p in ipairs(A.pts) do
          for _, q in ipairs(B.pts) do
            if (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2 < reach then
              for k = ia - CROSS_PAD, ia + CROSS_PAD do
                if A.pts[k] then mark[k] = true end
              end
              break
            end
          end
        end
      end
    end
    for k = 1, #A.pts do
      if mark[k] then
        local p = A.pts[k]
        field.deco[#field.deco + 1] = {
          name = cores[A.slices[k]], x = p[1], y = p[2], size = 10 * A.scale,
          rotation = R.pathRotation(A.pts, k), imunity = 1, radius = A.half,
          cheeseID = love.math.random(1, 2147483646), reconRiver = true,
        }
      end
    end
  end
end

-- 0-3 rivers: their paths are planned with the mission (the landing zone
-- is then picked clear of them), the sprites placed when the map loads
function planRivers()
  R.rivers = {}
  local count = love.math.random(0, RIVER.maxRivers)
  local cx, cy = R.mapW / 2, R.mapH / 2
  for _ = 1, count do
    local pts, scale
    for _ = 1, 15 do                       -- keep the middle clearing dry
      pts, scale = riverPath()
      local reach = R.LZR + 120 + RIVER.waterHalf * scale
      local clear = true
      for _, p in ipairs(pts) do
        if (p[1] - cx) ^ 2 + (p[2] - cy) ^ 2 < reach * reach then clear = false break end
      end
      if clear then break end
      pts = nil
    end
    if pts then
      R.rivers[#R.rivers + 1] = {
        pts = pts, texels = R.riverTexels(pts), scale = scale, half = RIVER.waterHalf * scale,
      }
    end
  end
  return #R.rivers
end

function placeRivers(field)
  for _, rv in ipairs(R.rivers or {}) do rv.slices = placeRiver(field, rv.pts, rv.scale) end
  if #(R.rivers or {}) > 1 then R.addCrossings(field) end
  return #(R.rivers or {})
end

-- vanilla river ambience, louder the closer the camera is to a river
local riverSoundTimer = 0
function R.updateRiverSound(dt)
  riverSoundTimer = riverSoundTimer - dt
  if riverSoundTimer > 0 then return end
  riverSoundTimer = 0.25
  if #R.rivers == 0 or not riverSound then return end
  local p = currentPlayer()
  local cx, cy = num(p.masterScreenx, 0) + 640, num(p.masterScreeny, 0) + 360
  local best = math.huge
  for _, river in ipairs(R.rivers) do
    for i = 1, #river.pts, 3 do
      local q = river.pts[i]
      local d = (q[1] - cx) ^ 2 + (q[2] - cy) ^ 2
      if d < best then best = d end
    end
  end
  local volume = clamp(1 - (math.sqrt(best) - 200) / 1400, 0, 1) * 0.7
  pcall(function()
    riverSound:setLooping(true)
    riverSound:setVolume(volume)
    if volume > 0 and not riverSound:isPlaying() then riverSound:play() end
  end)
end

end
do  -- src/world/roads.lua
-- One monotone centreline, sampled at fixed intervals on its longer axis.
-- Use the same points for terrain exclusion, the paper map and the field.
local roads={step=64,edge=256,half=64}
R.roads=roads

local function traceRoad()
  local rand=love.math.random
  local vertical=rand()<.5
  local axis=vertical and 2 or 1
  local length=vertical and R.mapH or R.mapW
  local span=vertical and R.mapW or R.mapH
  local phase,phase2=rand()*6.283,rand()*6.283
  local mag=math.min(span*.045,300+rand()*280)
  local freq=(1.1+rand()*.5)*2*math.pi/length
  local margin=mag*1.45+400
  local a=margin+rand()*(span-2*margin)
  local b=clamp(a+(rand()-.5)*span*.55,margin,span-margin)
  local pts={}
  for i=0,math.ceil((length+2*roads.edge)/roads.step) do
    local s=i*roads.step-roads.edge
    local t=a+(b-a)*s/length+mag*(math.sin(phase+s*freq)+.24*math.sin(phase2+s*freq*2.2))
    if (s-length*.5)^2+(t-span*.5)^2 < (R.LZR+200)^2 then return end
    pts[i+1]=vertical and {t,s} or {s,t}
  end
  return {pts=pts,axis=axis,bridges={}}
end

-- Test only the road intervals spanned by each river segment. Reject
-- glancing passes, junctions and closely spaced double crossings.
local function bambooSections(pts,i,t,scale)
  local deck={}
  for n=1,5 do
    -- Walk the road by arc length from the actual segment intersection.
    local k,offset=i,(n-3)*22*scale
    local function length(j)
      local a,b=pts[j],pts[j+1]
      return math.sqrt((b[1]-a[1])^2+(b[2]-a[2])^2)
    end
    local d=t*length(k)+offset
    while d<0 do k=k-1 d=d+length(k) end
    while d>length(k) do d=d-length(k) k=k+1 end
    local u=d/length(k)
    local a,b=pts[k],pts[k+1]
    local angle=R.pathRotation(pts,k)
    local delta=(R.pathRotation(pts,k+1)-angle+math.pi)%(2*math.pi)-math.pi
    angle=angle+delta*u
    deck[n]={x=a[1]+u*(b[1]-a[1]),y=a[2]+u*(b[2]-a[2]),
      angle=angle,ux=-math.sin(angle),uy=math.cos(angle)}
  end
  return deck
end

local function roadCrossings(road)
  local pts,axis=road.pts,road.axis
  local bridges=road.bridges
  local function index(s) return math.floor((s+roads.edge)/roads.step)+1 end
  for _,rv in ipairs(R.rivers) do
    local first=#bridges+1
    for j=2,#rv.pts do
      local c,d=rv.pts[j-1],rv.pts[j]
      local rx,ry=d[1]-c[1],d[2]-c[2]
      local lo,hi=index(c[axis]),index(d[axis])
      for i=math.max(1,math.min(lo,hi)),math.min(#pts-1,math.max(lo,hi)) do
        local a,b=pts[i],pts[i+1]
        local dx,dy=b[1]-a[1],b[2]-a[2]
        local det=dx*ry-dy*rx
        if math.abs(det)>1e-6 then
          local qx,qy=c[1]-a[1],c[2]-a[2]
          local t=(qx*ry-qy*rx)/det
          local u=(qx*dy-qy*dx)/det
          if t>=0 and t<1 and u>=0 and u<1 then
            local x,y=a[1]+dx*t,a[2]+dy*t
            local len=math.sqrt(dx*dx+dy*dy)
            local sine=math.abs(det)/(len*math.sqrt(rx*rx+ry*ry))
            if sine<math.cos(math.rad(20)) or math.min(x,y,R.mapW-x,R.mapH-y)<320 then return false end
            for _,old in ipairs(bridges) do
              if (x-old.x)^2+(y-old.y)^2<520^2 then return false end
            end
            -- Follow the channel over the full length of the pipe. A
            -- single river slice may be turning just under the road.
            local upstream=rv.pts[math.max(1,j-3)]
            local downstream=rv.pts[math.min(#rv.pts,j+2)]
            local vx,vy=downstream[1]-upstream[1],downstream[2]-upstream[2]
            local norm=math.sqrt(vx*vx+vy*vy)
            if norm<1 then return false end
            local ux,uy=-vy/norm,vx/norm
            local alignment=(dx*ux+dy*uy)/len
            if math.abs(alignment)<math.cos(math.rad(20)) then return false end
            if alignment<0 then ux,uy=-ux,-uy end
            local scale=(2*rv.half+8)/(64*sine)
            bridges[#bridges+1]={x=x,y=y,ux=ux,uy=uy,deck=bambooSections(pts,i,t,scale),
              angle=math.atan2(-ux,uy),sine=sine,scale=scale,segment=j}
          end
        end
      end
    end
    -- A river that nearly touches the road must actually pass through
    -- the deck, not wander back alongside it on the next bend.
    for j,q in ipairs(rv.pts) do
      local i=index(q[axis])
      if i>=1 and i<#pts then
        local a,b=pts[i],pts[i+1]
        local t=(q[axis]-a[axis])/roads.step
        local dist=math.abs(q[3-axis]-a[3-axis]-t*(b[3-axis]-a[3-axis]))
        if dist<185 then
          local valid=false
          for k=first,#bridges do
            local bridge=bridges[k]
            local dx,dy=q[1]-bridge.x,q[2]-bridge.y
            if math.abs(j-bridge.segment)<=6 and dx*dx+dy*dy<285^2
              and math.abs(dx*bridge.ux+dy*bridge.uy)<100 then valid=true break end
          end
          if not valid then return false end
        end
      end
    end
  end
  return true
end

function roads.plan()
  R.road=nil
  if love.math.random()>=.5 then return end
  for attempt=1,48 do
    local route=traceRoad()
    if route and roadCrossings(route) then
      route.texels=R.riverTexels(route.pts)
      R.road=route
      return
    end
  end
end

local function roadTextures()
  if roads.tiles then return roads.tiles end
  local src=love.image.newImageData('sprites/dirtRoad.png')
  local width=src:getWidth()
  local tiles={}
  -- Contiguous sections of the source texture with feathered overlap.
  for v=1,12 do
    local start=40+(v-1)*80
    local data=love.image.newImageData(width,160)
    data:mapPixel(function(x,y)
      local r,g,b,a=src:getPixel(x,start+y)
      return r,g,b,a*math.min(1,y/66)
    end)
    local name='reconRoadSlice'..v
    _G[name]=love.graphics.newImage(data)
    tiles[v]=name
  end
  roads.tiles=tiles
  return tiles
end

function roads.place(field)
  if not R.road then return end
  local tiles=roadTextures()
  local function lay(name,x,y,angle,scale)
    field.deco[#field.deco+1]={name=name,x=x,y=y,rotation=angle,size=10*scale,
      imunity=1,radius=roads.half,cheeseID=love.math.random(1,2147483646),reconRoad=true}
  end
  for i,p in ipairs(R.road.pts) do
    lay(tiles[1+(i-1)%#tiles],p[1],p[2],R.pathRotation(R.road.pts,i),.8)
  end
  -- Flash bitmap 3304 contains the pipe alone. Its throat centre is
  -- offset from the transparent bitmap's centre. Keep it on the river.
  for _,b in ipairs(R.road.bridges) do
    local scale=b.scale
    local along=(reconCulvertPipe:getHeight()/2-37)*scale
    local across=(reconCulvertPipe:getWidth()/2-151)*scale
    lay('reconCulvertPipe',b.x+along*b.ux+across*b.uy,b.y+along*b.uy-across*b.ux,b.angle,scale)
    for n,tile in ipairs(b.deck) do
      lay('reconBamboo'..n,tile.x,tile.y,tile.angle,scale)
    end
  end
end

-- Limit each water circle to the nearest point of the actual deck.
function roads.waterRadius(x,y,r)
  if R.road then
    for _,b in ipairs(R.road.bridges) do
      if (x-b.x)^2+(y-b.y)^2 < (r+90*b.scale)^2 then
        for _,tile in ipairs(b.deck) do
          local dx,dy=x-tile.x,y-tile.y
          local along=math.max(0,math.abs(dx*tile.ux+dy*tile.uy)-12*b.scale)
          local across=math.max(0,math.abs(dx*tile.uy-dy*tile.ux)-math.max(56,39*b.scale))
          r=math.min(r,math.sqrt(along^2+across^2))
        end
      end
    end
  end
  return r
end
end
local layout; do  -- src/core/session_layout.lua
-- ---------------------------------------------------------------------------
-- Recon test session (a throwaway profile, same approach as the
-- Cheeki's Debug Menu test map, so the real profile is never touched)
-- ---------------------------------------------------------------------------
layout = {
  menuPage = 0, pause = 0, quitConfirm = 0, keyBoardShow = 0, showFaces = 1,
  selecting = false, dragingIcon = 0, mousePrompt = 0, mousePromptLock = 0, mousePrompter = 0, playerSkillNbr = 0,
  changeName = 0, grouping = 0, altMove = 0, buttoned = 0, activeButton = 0,
  specDisplay = 0, skillDisplay = 0, abilityDisplay = 0, mnb2MenuDisplay = 0,
  mouseOverId = -99, mouseOverId2 = -99, mouseOverIconId = 0, mouseDropIconId = 0,
  iconOn = 0, iconPosition = 0, trenchMouseOver = 0, focusTarget = -99, redText = 0, skillSpot = 0,
  mouseOverText = '', contextualText = '', mnb2MouseOver = '',
  xmomentum = 0, ymomentum = 0, screenShake = 0, screenShakeTimer = 0, screenShakeAltern = 0,
  butCpt = 1, soundCpt = 0, gameClock = 0, idleTimer = 0, tensionLoopPlaying = 0,
  musicFading = false, majorTimer = 0, specSoundSpam = 0, globalGib = 0,
  majorEvent = '', fluffClock = 0, spamTimer = 0, intensitySpam = 60,
  counterArtySpamTimer = 0, fireSpamTimer = 0, ironCrossSpam = 0,
  houseSpam = 0, trenchSpam = 0, panicSpam = 0, treeSpam = 0, healSpam = 0, frenchSpam = 0, goSpam = 0,
  breakSpam = 0, mortarSpam = 0, ditchSpam = 0, hedgeSpam = 0, sniperSpam = 0, quietSpam = 0,
  mineSpam = 0, tipSpam = 0, fjSpam = 0, ssSpam = 0, sbSpam = 0, zookSpam = 0, jagerSpam = 0,
  brandSpam = 0, gunnerSpam = 0, flamerSpam = 0, burnSpam = 0,
  optionTxt = 'Leave Recon', pause_optionTxt = 'Ends the mission. All deployed Rangers will be MIA.',
}

-- Map content tables emptied so the field starts blank.
end
local JUNGLE; do  -- src/world/jungle.lua
-- ---------------------------------------------------------------------------
-- Jungle
--
-- Custom crowns and ground cover with Flash Recon rocks (assets/sprites/
-- reconJungle_*), plus the vanilla rocks, spread over the test map by two
-- octaves of noise: thick patches, sparse scrub and open clearings. None in
-- the rivers. The middle of the map is always a clearing big enough for a
-- helicopter; the squad lands in a clearing picked on the mission map.
--   canopy (palms, bushes): drawn by the mod over the soldiers, like the
--     vanilla trees, culled to the screen; see-through near your own men.
--   ground (rocks, ferns): vanilla deco entries, only those near the camera
--     are in player.deco at any time.
-- No cover: jungle only blocks line of sight. A tree blocks with its trunk
-- (a small circle on the crown, where the fronds meet), not its whole crown.
-- Trees, bushes and rocks block line of sight (ferns don't): los/los2/los3 are wrapped with a check
-- against a spatial grid (vanilla's own check loops over every object at
-- every step, which would crawl with thousands of them). F9 shows the
-- line-of-sight circles, like the vanilla trees'.
-- ---------------------------------------------------------------------------
JUNGLE = {
  CELL = 256,             -- line-of-sight grid
  VCELL = 512,            -- drawing grid
  LZR = R.LZR,            -- clear radius a helicopter needs to land
  FADE = 1.7,             -- canopy turns see-through within this x its radius of a soldier
  canopyKinds = {
    -- Keep original placement, LOS and debris scales. The new textures
    -- are already sized for normal zoom and use a separate draw scale.
    { img = 'reconJungle_palm1', w = 55, scale = { 2.0, 2.8 }, los = 0.11, weight = 30 },
    { img = 'reconJungle_palm2', w = 54, scale = { 2.0, 2.8 }, los = 0.11, weight = 25 },
    { img = 'reconJungle_palm3', w = 55, scale = { 2.0, 2.8 }, los = 0.11, weight = 25 },
    { img = 'reconJungle_palm3', w = 54, scale = { 1.8, 2.4 }, los = 0.11, weight = 6, debris = 'reconJungle_palm4' },
    { img = 'reconJungle_bush1', bush = true, w = 89, scale = { 1.5, 2.1 }, los = 0.09, weight = 20 },
  },
  groundKinds = {
    -- Native ground decals ignore alpha fields, so this sprite has 50% alpha baked in.
    fern = {
      { img = 'reconJungle_groundBush', w = 23, scale = { 2.0, 2.8 }, coverScale = 0.37 },
      { img = 'reconJungle_groundBush', w = 32, scale = { 1.8, 2.5 }, coverScale = 0.49 },
    },
    rock = {
      { img = 'reconJungle_rock1', w = 63, scale = { 1.3, 1.9 }, los = 0.38, shadow = 'reconJungle_rock1_sh' },
      { img = 'reconJungle_rock2', w = 48, scale = { 1.4, 2.0 }, los = 0.42, shadow = 'reconJungle_rock2_sh' },
      { img = 'reconJungle_rock3', w = 30, scale = { 1.5, 2.2 }, los = 0.42, shadow = 'reconJungle_rock3_sh' },
      { img = 'rock1', w = 123, scale = { 0.4, 0.7 }, los = 0.40, shadow = 'reconJungle_vrock1_sh' },
      { img = 'rock2', w = 141, scale = { 0.4, 0.7 }, los = 0.40, shadow = 'reconJungle_vrock2_sh' },
      { img = 'rock3', w = 123, scale = { 0.4, 0.7 }, los = 0.40, shadow = 'reconJungle_vrock3_sh' },
      { img = 'rock4', w = 144, scale = { 0.4, 0.7 }, los = 0.40, shadow = 'reconJungle_vrock4_sh' },
      { img = 'rock5', w = 106, scale = { 0.4, 0.7 }, los = 0.40, shadow = 'reconJungle_vrock5_sh' },
    },
  },
  -- canopy chance per 72 px cell: thick / sparse / clearing
  density = { 0.585, 0.2, 0.004 },
  active = false,
  canopy = {}, ground = {}, grid = {}, vgrid = {}, ggrid = {}, mapPoints = {},
  stamp = 0, lastWin = nil, timer = 0,
}

function JUNGLE.jkey(cx, cy) return cy * 65536 + cx end

function JUNGLE.jinsert(grid, cell, o, rad)
  for cy = math.floor((o.y - rad) / cell), math.floor((o.y + rad) / cell) do
    for cx = math.floor((o.x - rad) / cell), math.floor((o.x + rad) / cell) do
      local k = JUNGLE.jkey(cx, cy)
      local list = grid[k]
      if not list then list = {} grid[k] = list end
      list[#list + 1] = o
    end
  end
end

function JUNGLE.clear()
  if JUNGLE.clearDebris then JUNGLE.clearDebris() end
  JUNGLE.active = false
  JUNGLE.canopy, JUNGLE.ground, JUNGLE.grid, JUNGLE.vgrid, JUNGLE.ggrid = {}, {}, {}, {}, {}
  JUNGLE.lastWin = nil
  JUNGLE.patchGrid = {}
  JUNGLE.mapPoints = {}
end

-- Vanilla bgPatch draws beneath roads and all ground objects. Keep its
-- random stream separate so foliage, objectives and patrols stay on seed.
local function groundPatches(w,h,seed,density)
  local kinds={}
  for i=1,6 do
    local name='bg'..i
    if type(rawget(_G,name))=='userdata' then kinds[i]=name end
  end
  if not next(kinds) then return end
  local rng=love.math.newRandomGenerator(seed)
  local step=190
  for gy=-2,math.ceil(h/step)+1 do
    for gx=-2,math.ceil(w/step)+1 do
      local x,y=(gx+rng:random())*step,(gy+rng:random())*step
      -- Olive shade under stands of palms, straw and earth in clearings.
      local shade=density(x,y)+.32*(love.math.noise(x/380,y/380)-.5)
      local first=shade>.56 and 1 or (shade>.44 and 3 or 5)
      local name=kinds[first+rng:random(0,1)]
      if name then
        local patch={x=x,y=y,name=name,scale=1.35+rng:random()*1.45,rotation=rng:random()*math.pi*2}
        JUNGLE.jinsert(JUNGLE.patchGrid,JUNGLE.VCELL,patch,0)
      end
    end
  end
end

function JUNGLE.generate()
  JUNGLE.clear()
  JUNGLE.warmed = nil
  local rnd = love.math.random
  local W, H = R.mapW, R.mapH
  local rgrid, RC = {}, 256
  for _, rv in ipairs(R.rivers or {}) do
    for _, p in ipairs(rv.pts) do
      local k = JUNGLE.jkey(math.floor(p[1] / RC), math.floor(p[2] / RC))
      rgrid[k] = rgrid[k] or {}
      table.insert(rgrid[k], { p[1], p[2], rv.half })
    end
  end
  if R.road then
    local function reserve(x,y,radius)
      local key=JUNGLE.jkey(math.floor(x/RC),math.floor(y/RC))
      rgrid[key]=rgrid[key] or {}
      table.insert(rgrid[key],{x,y,radius})
    end
    for _,p in ipairs(R.road.pts) do reserve(p[1],p[2],R.roads.half+8) end
    for _,b in ipairs(R.road.bridges) do
      for i=-2,2 do reserve(b.x+i*57*b.scale*b.uy,b.y-i*57*b.scale*b.ux,54*b.scale) end
    end
  end
  local function wet(x, y, pad)
    local gx, gy = math.floor(x / RC), math.floor(y / RC)
    local span = 1 + math.floor(pad / RC)
    for yy = gy - span, gy + span do
      for xx = gx - span, gx + span do
        for _, q in ipairs(rgrid[JUNGLE.jkey(xx, yy)] or {}) do
          local reach = q[3] + pad
          if (x - q[1]) ^ 2 + (y - q[2]) ^ 2 < reach * reach then return true end
        end
      end
    end
    return false
  end
  JUNGLE.wet = wet
  local s1, s2, s3, s4 = rnd() * 500, rnd() * 500, rnd() * 500, rnd() * 500
  local function density(x, y)
    return 0.65 * love.math.noise(x / 2300 + s1, y / 2300 + s2) + 0.35 * love.math.noise(x / 650 + s3, y / 650 + s4)
  end
  groundPatches(W,H,math.floor(s1*1000000),density)
  local function image(name)
    local img = rawget(_G, name)
    if type(img) ~= 'userdata' then return nil end
    if name:match('^reconJungle_') then pcall(function() img:setFilter('linear', 'linear') end) end
    return img
  end
  local function pick(list)
    local total = 0
    for _, k in ipairs(list) do total = total + (k.weight or 1) end
    local r = rnd() * total
    for _, k in ipairs(list) do
      r = r - (k.weight or 1)
      if r <= 0 then return k end
    end
    return list[#list]
  end
  local function blocker(o, kind, k, s)
    o.kind = kind
    if kind == 'fern' then return end            -- ferns are ground cover: they don't block sight
    o.r = k.w * s * k.los
    o.r2 = o.r * o.r
    JUNGLE.jinsert(JUNGLE.grid, JUNGLE.CELL, o, o.r)
  end
  local D = JUNGLE.density
  local mcx, mcy = W / 2, H / 2
  local function middle(x, y, pad)            -- inside the guaranteed middle clearing
    local reach = JUNGLE.LZR + 60 + pad
    return (x - mcx) ^ 2 + (y - mcy) ^ 2 < reach * reach
  end
  -- canopy
  local SP = 72
  for gy = 0, math.floor(H / SP) do
    for gx = 0, math.floor(W / SP) do
      local x, y = (gx + rnd()) * SP, (gy + rnd()) * SP
      local v = density(x, y)
      local p = v > 0.57 and D[1] or (v > 0.44 and D[2] or D[3])
      if rnd() < p then
        local k = pick(JUNGLE.canopyKinds)
        local img = image(k.img)
        local s = k.scale[1] + rnd() * (k.scale[2] - k.scale[1])
        local opacity = 0.5
        local drawScale = (k.bush and 1 or 0.72) * 2 * s / (k.scale[1] + k.scale[2])
        if img and not wet(x, y, k.w * s * 0.35) and not middle(x, y, k.w * s * 0.5) then
          local o = { x = x, y = y, img = img, s = s, rot = rnd() * math.pi * 2,
            ox = img:getWidth() / 2, oy = img:getHeight() / 2, drawScale = drawScale,
            fadeRadius = math.max(img:getWidth(), img:getHeight()) * drawScale * 0.5,
            vis = k.w * s * 0.5, opacity = opacity, fade = opacity }
          o.kindName = k.debris or k.img
          blocker(o, 'tree', k, s)
          JUNGLE.canopy[#JUNGLE.canopy + 1] = o
          JUNGLE.jinsert(JUNGLE.vgrid, JUNGLE.VCELL, o, 0)
        end
      end
    end
  end
  -- ground: ferns, and (rarer) rocks
  SP = 110
  for gy = 0, math.floor(H / SP) do
    for gx = 0, math.floor(W / SP) do
      local x, y = (gx + rnd()) * SP, (gy + rnd()) * SP
      local v = density(x, y)
      local kind
      local roll = rnd()
      if roll < 0.011 then kind = 'rock'
      elseif roll < 0.011 + (v > 0.57 and 0.3 or (v > 0.44 and 0.18 or 0.05)) then kind = 'fern' end
      if kind then
        local list = JUNGLE.groundKinds[kind]
        local k = list[rnd(1, #list)]
        local img = image(k.img)
        local s = k.scale[1] + rnd() * (k.scale[2] - k.scale[1])
        if img and not wet(x, y, k.w * s * 0.5) and not (kind == 'rock' and middle(x, y, k.w * s * 0.5)) then
          local rot = rnd() * math.pi * 2
          local o = { x = x, y = y, vis = k.w * s * 0.5 }
          o.deco = { name = k.img, x = x, y = y, size = s * (k.coverScale or 1) * 10, rotation = rot, imunity = 1,
            cheeseID = rnd(1, 2147483646), reconJungle = true }
          if k.shadow and type(rawget(_G, k.shadow)) == 'userdata' then
            o.shadow = { name = k.shadow, x = x + 5, y = y + 5, size = s * 10, rotation = rot, imunity = 1,
              cheeseID = rnd(1, 2147483646), reconJungle = true }
          end
          blocker(o, kind, k, s)
          JUNGLE.ground[#JUNGLE.ground + 1] = o
          JUNGLE.jinsert(JUNGLE.ggrid, JUNGLE.VCELL, o, 0)
        end
      end
    end
  end
  JUNGLE.rebuildMapPoints()
  JUNGLE.active = true
  return #JUNGLE.canopy, #JUNGLE.ground
end

-- one point per sector-map texel with standing trees in it (for the M map)
function JUNGLE.rebuildMapPoints()
  local W, H = R.mapW, R.mapH
  local tw = MAP.size / PX
  local seenT, pts = {}, {}
  for _, o in ipairs(JUNGLE.canopy) do
    if not o.dead then
      local tx, ty = math.floor(o.x / W * tw), math.floor(o.y / H * tw)
      local k = ty * 4096 + tx
      if not seenT[k] and tx >= 0 and ty >= 0 and tx < tw and ty < tw then
        seenT[k] = true
        pts[#pts + 1] = { x = (tx + 0.5) / tw * W, y = (ty + 0.5) / tw * H }
      end
    end
  end
  JUNGLE.mapPoints = pts
end

-- objects of the drawing grids within rectangles {x0, y0, x1, y1} (each once)
function JUNGLE.jquery(grids, rects, out)
  JUNGLE.stamp = JUNGLE.stamp + 1
  local st = JUNGLE.stamp
  local C = JUNGLE.VCELL
  for _, grid in ipairs(grids) do
    for _, r in ipairs(rects) do
      for cy = math.floor(r[2] / C), math.floor(r[4] / C) do
        for cx = math.floor(r[1] / C), math.floor(r[3] / C) do
          for _, o in ipairs(grid[JUNGLE.jkey(cx, cy)] or {}) do
            if o.seen ~= st then
              o.seen = st
              out[#out + 1] = o
            end
          end
        end
      end
    end
  end
  return out
end

-- is there room for a helicopter at (x, y)? (no tree or rock within LZR, no
-- water, not at the map edge; ferns are fine)
function JUNGLE.lzClear(x, y)
  local R0 = JUNGLE.LZR
  if x < R0 + 150 or y < R0 + 150 or x > R.mapW - R0 - 150 or y > R.mapH - R0 - 150 then return false end
  if JUNGLE.wet and JUNGLE.wet(x, y, R0 * 0.8) then return false end
  local near = JUNGLE.jquery({ JUNGLE.vgrid, JUNGLE.ggrid }, { { x - R0 - 200, y - R0 - 200, x + R0 + 200, y + R0 + 200 } }, {})
  for _, o in ipairs(near) do
    if o.kind ~= 'fern' and o.kind ~= 'bake' and not o.dead then
      local reach = R0 + (o.kind == 'rock' and o.r or o.vis * 0.5)
      if (o.x - x) ^ 2 + (o.y - y) ^ 2 < reach * reach then return false end
    end
  end
  return true
end

-- the nearest clearing to (x, y), searching outward
function JUNGLE.findLZ(x, y)
  if JUNGLE.lzClear(x, y) then return x, y end
  for ring = 1, 60 do
    local d = ring * 150
    local n = 8 + ring * 4
    for i = 0, n - 1 do
      local a = i / n * math.pi * 2
      local px, py = x + math.cos(a) * d, y + math.sin(a) * d
      if JUNGLE.lzClear(px, py) then return px, py end
    end
  end
  return x, y
end

-- the next mission's ground: rivers and jungle, made when its map is first
-- looked at (and kept until the mission is flown)
-- Each mission on the table's board has its own seed: its ground and intel
-- come out the same every time it is opened.
function JUNGLE.ensurePlan(mapW)
  local seed = R.selMission and R.selMission.seed
  if R.plan and R.plan.seed == seed then return R.plan end
  R.mapW = mapW or R.mapW or 12600
  R.mapH = R.mapW
  local state = love.math.getRandomState()
  if seed then love.math.setRandomSeed(seed) end
  local okR, nRivers = pcall(planRivers)
  if not okR then log('River planning failed: ' .. tostring(nRivers)) R.rivers = {} end
  local okRoad,errRoad=pcall(R.roads.plan)
  if not okRoad then R.road=nil log('Road planning failed '..tostring(errRoad)) end
  local okJ, err = pcall(JUNGLE.generate)
  if not okJ then log('Jungle generation failed: ' .. tostring(err)) JUNGLE.clear() end
  -- structures (flash createBattlefield), with the trees cleared round them
  local hp = currentPlayer()
  local okS, errS = pcall(squad.STRUCT.plan, num(hp and hp.reconHeat, 0), R.selMission and R.selMission.structures)
  if not okS then log('Structures not planned: ' .. tostring(errS)) squad.STRUCT.planned = {} end
  local rnd = love.math.random
  local signal = ({ 'Poor', 'Normal', 'Good' })[rnd(1, 3)]
  local w = rnd(1, 100)
  R.plan = { mapW = R.mapW, seed = seed,
    intel = { signal = signal, weather = (w <= 20 and 'Rain') or (w <= 30 and 'Storm') or 'Clear' } }
  -- the enemy force, from the heat (as the flash game)
  local prof = currentPlayer()
  local okF, errF = pcall(squad.VC.planForce, R.plan.intel, clamp(num(prof and prof.reconHeat, 0), 0, 100),
    num(prof and prof.reconIntel, 50))
  if not okF then log('Enemy force not planned: ' .. tostring(errF)) end
  if seed then love.math.setRandomState(state) end
  return R.plan
end

-- keeps the ground objects near the camera in player.deco
function JUNGLE.update(p, dt)
  if not JUNGLE.active or type(p.deco) ~= 'table' then return end
  JUNGLE.timer = JUNGLE.timer - (dt or 0)
  local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
  local w = JUNGLE.lastWin
  if w and JUNGLE.timer > 0 and math.abs(sx - w[1]) < 200 and math.abs(sy - w[2]) < 200 and w[3] == ZOOM.z then return end
  JUNGLE.timer = 0.25
  JUNGLE.lastWin = { sx, sy, ZOOM.z }
  -- ground sprites: around the camera
  local keep = {}
  for _, d in ipairs(p.deco) do if not d.reconJungle then keep[#keep + 1] = d end end
  local vx0, vy0, vx1, vy1 = ZOOM.view(p)
  -- A rotated 300 px patch reaches at most 594 px, plus 200 px of camera travel.
  if JUNGLE.patchGrid then
    local patches={}
    local area={vx0-800,vy0-800,vx1+800,vy1+800}
    for _,o in ipairs(JUNGLE.jquery({JUNGLE.patchGrid},{area},{})) do
      local pad=200+213*o.scale
      if o.x>=vx0-pad and o.x<=vx1+pad and o.y>=vy0-pad and o.y<=vy1+pad then
        patches[#patches+1]=o
      end
    end
    p.bgPatch=patches
  end
  local near = JUNGLE.jquery({ JUNGLE.ggrid }, { { vx0 - 700, vy0 - 700, vx1 + 700, vy1 + 700 } }, {})
  for _, o in ipairs(near) do
    if o.shadow and not o.dead then keep[#keep + 1] = o.shadow end
  end
  local debris = {}
  for _, o in ipairs(near) do
    if o.kind == 'bake' then debris[#debris + 1] = o
    elseif not o.dead then keep[#keep + 1] = o.deco end
  end
  -- the baked wreckage on top of the ferns
  table.sort(debris, function(a, b) return a.n < b.n end)
  for _, o in ipairs(debris) do keep[#keep + 1] = o.deco end
  p.deco = keep
end

-- Roofs share the canopy pass but retain their own footprint, full
-- opacity and structure scale instead of the foliage adjustments.
function JUNGLE.addRoof(site,img,scale,radius)
  local roof={x=site.x,y=site.y,img=img,s=scale,drawScale=scale,rot=site.rot,
    ox=img:getWidth()/2,oy=img:getHeight()/2,vis=radius,fadeRadius=radius,
    opacity=1,fade=1,kind='hut',reconStruct=true}
  site.canopy=roof
  JUNGLE.jinsert(JUNGLE.vgrid,JUNGLE.VCELL,roof,0)
  JUNGLE.lastWin=nil
end

-- Test the thatch in sprite coordinates, including the narrower porch.
function JUNGLE.overHut(o,x,y)
  local dx,dy=x-o.x,y-o.y
  local c,s=math.cos(o.rot),math.sin(o.rot)
  local u,v=math.abs(dx*c+dy*s)/o.drawScale,(dy*c-dx*s)/o.drawScale
  return (u<=180 and math.abs(v)<=126) or (o.awning and u<=80 and v>126 and v<=157)
end

-- canopy, in world space, after everything else in the world
JUNGLE.CANOPY_TINT = 1
function JUNGLE.draw(p, carried)
  if not JUNGLE.active then return end
  local g = love.graphics
  local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
  local vx0, vy0, vx1, vy1 = ZOOM.view(p)
  local list = {}
  for _, o in ipairs(JUNGLE.jquery({ JUNGLE.vgrid }, { { vx0 - 220, vy0 - 220, vx1 + 220, vy1 + 220 } }, {})) do
    if not o.dead then list[#list + 1] = o end
  end
  table.sort(list, function(a, b) return a.y < b.y end)
  local troops = {}
  for _, s in ipairs(p.deployedTroops or {}) do
    if num(s.dead, 0) == 0 and type(s.x) == 'number' and not (carried and carried[s]) then troops[#troops + 1] = s end
  end
  local mx,my
  if ZOOM.rawMouse and not R.mapOpen and not (session and session.portraitDrag) then
    local x,y=ZOOM.rawMouse()
    if not ZOOM.overHud(x,y) then
      mx,my=ZOOM.toVanilla(x,y)
      mx,my=mx+sx,my+sy
    end
  end
  local step = math.min(1, (love.timer.getDelta() or 0.016) * 6)
  for _, o in ipairs(list) do
    local target = o.opacity
    local reach = o.fadeRadius * JUNGLE.FADE
    for _, s in ipairs(troops) do
      if (s.x - o.x) ^ 2 + (s.y - o.y) ^ 2 < reach * reach then target = 0.35 break end
    end
    if mx and o.villageRoof and JUNGLE.overHut(o,mx,my) then target=25/255 end
    o.fade = o.fade + (target - o.fade) * step
  end
  g.push('all')
  for _, o in ipairs(list) do
    g.setColor(0, 0, 0, 0.12 * o.fade)
    g.draw(o.img, o.x + 15, o.y + 15, o.rot, o.drawScale, o.drawScale, o.ox, o.oy)
  end
  for _, o in ipairs(list) do
    g.setColor(JUNGLE.CANOPY_TINT, JUNGLE.CANOPY_TINT, JUNGLE.CANOPY_TINT, o.fade)
    g.draw(o.img, o.x, o.y, o.rot, o.drawScale, o.drawScale, o.ox, o.oy)
  end
  g.pop()
end

-- F9 (vanilla tactical view): line-of-sight circles, white like vanilla's
function JUNGLE.drawDebug(p)
  if not JUNGLE.active or rawget(_G, 'showLOS') ~= 1 then return end
  pcall(squad.VC.drawCones, p)
  local g = love.graphics
  local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
  g.push('all')
  g.setColor(1, 1, 1, 1)
  g.setLineWidth(1)
  local vx0, vy0, vx1, vy1 = ZOOM.view(p)
  for _, o in ipairs(JUNGLE.jquery({ JUNGLE.vgrid, JUNGLE.ggrid }, { { vx0 - 150, vy0 - 150, vx1 + 150, vy1 + 150 } }, {})) do
    if o.r and not o.dead then g.circle('line', o.x, o.y, o.r) end
  end
  g.pop()
end

end
do  -- src/world/jungle_debris.lua
-- an explosion at (x, y): palms, bushes and ferns inside the blast are
-- destroyed (assets/sprites/reconDebris_*): a palm leaves a stump, a fallen
-- trunk, branches, leaves and splinters; a bush and a fern their wrecks.
-- Destroyed vegetation no longer blocks sight or draws.
-- Wrecked vegetation. As in the game (destruction(): a stump decal, then
-- tree_debris and tree_leaf particles thrown out with drag), but in the
-- Recon art: the stump stays where the tree stood, the trunk is thrown into
-- the air away from the blast and lands, branches, splinters and leaves
-- scatter (the leaves drift down from the crown). A piece that has come to
-- rest is drawn once onto a 1024 px canvas of the ground ("baked", as
-- PerfKit does with settled debris) and dropped, so a wrecked forest costs
-- a few canvases, not thousands of sprites, and nothing goes into the game's
-- lists or save files.
JUNGLE.BAKE = 1024
JUNGLE.wreckQueue={}
JUNGLE.flying, JUNGLE.bakes, JUNGLE.toBake = {}, {}, {}
JUNGLE.MAX_FLYING = 260            -- past this (a bombardment), pieces land at once where they would stop
JUNGLE.soundT = 0
-- The first blast of a mission used to make its ground canvases (4 MB each)
-- and draw the explosion and debris art for the first time, all in one
-- frame: a hitch. Canvases are now made ahead, one per frame, and the art
-- is drawn once, out of sight, when the mission starts.
JUNGLE.spare, JUNGLE.SPARE = {}, 4

function JUNGLE.prepare()
  local g = love.graphics
  if #JUNGLE.spare < JUNGLE.SPARE then
    local ok, c = pcall(g.newCanvas, JUNGLE.BAKE, JUNGLE.BAKE)
    if ok and c then
      pcall(function()
        g.push('all')
        g.setCanvas(c)
        g.clear(0, 0, 0, 0)
        g.pop()
      end)
      JUNGLE.spare[#JUNGLE.spare + 1] = c
    end
    return
  end
  if JUNGLE.warmed then return end
  JUNGLE.warmed = true
  local t0 = love.timer.getTime()
  pcall(function()
    local c = JUNGLE.warmCanvas or g.newCanvas(8, 8)
    JUNGLE.warmCanvas = c
    g.push('all')
    g.setCanvas(c)
    g.setShader()
    local n = 0
    for name, img in pairs(_G) do
      if type(name) == 'string' and type(img) == 'userdata' and type(img.typeOf) == 'function'
        and img:typeOf('Texture') and (name:find('xplo') or name:find('Debris') or name:find('crater')
        or name:find('moke') or name:find('dirt') or name:find('fire') or name:find('spark') or name:find('frag')) then
        for _, mode in ipairs({ 'alpha', 'add' }) do
          g.setBlendMode(mode)
          g.setColor(1, 1, 1, 0.01)
          g.draw(img, 0, 0, 0, 0.01, 0.01)
        end
        n = n + 1
      end
    end
    g.pop()
    log(string.format('Warmed %d effect images in %.0f ms.', n, (love.timer.getTime() - t0) * 1000))
  end)
end

-- the canvas under (x, y) (made, and put on the ground, the first time)
function JUNGLE.bakeChunk(x, y)
  local C = JUNGLE.BAKE
  local cx, cy = math.floor(x / C), math.floor(y / C)
  local key = JUNGLE.jkey(cx, cy)
  local b = JUNGLE.bakes[key]
  if b then return b end
  local spare = JUNGLE.spare
  local ok, canvas = true, spare[#spare]
  if canvas then spare[#spare] = nil else ok, canvas = pcall(love.graphics.newCanvas, C, C) end
  if not ok or not canvas then return nil end
  canvas:setFilter('nearest', 'nearest')
  local prev = love.graphics.getCanvas()
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setCanvas(prev)
  local name = 'reconBake_' .. cx .. '_' .. cy
  rawset(_G, name, canvas)
  JUNGLE.debrisN = (JUNGLE.debrisN or 0) + 1
  local o = { x = cx * C + C / 2, y = cy * C + C / 2, kind = 'bake', vis = C, n = JUNGLE.debrisN, name = name }
  o.deco = { name = name, x = o.x, y = o.y, size = 10, rotation = 0, imunity = 1,
    cheeseID = love.math.random(1, 2147483646), reconJungle = true }
  b = { canvas = canvas, x0 = cx * C, y0 = cy * C, o = o, name = name }
  JUNGLE.bakes[key] = b
  JUNGLE.ground[#JUNGLE.ground + 1] = o
  JUNGLE.jinsert(JUNGLE.ggrid, JUNGLE.VCELL, o, 0)
  JUNGLE.lastWin = nil
  return b
end

-- draws pieces onto the canvases they touch (all of them at once)
function JUNGLE.bake(list)
  if #list == 0 then return end
  local g = love.graphics
  g.push('all')
  g.origin()
  g.setScissor()
  g.setShader()
  g.setBlendMode('alpha')
  g.setColor(1, 1, 1, 1)
  -- the pieces sorted by the canvases they touch: each canvas is set once
  local byChunk, order = {}, {}
  local corners={{-1,-1},{1,-1},{-1,1},{1,1}}
  for _, d in ipairs(list) do
    local w, h = d.img:getDimensions()
    local reach = math.sqrt(w * w + h * h) * d.s / 2 + 2
    local done = {}
    for _, c in ipairs(corners) do
      local b = JUNGLE.bakeChunk(d.x + c[1] * reach, d.y + c[2] * reach)
      if b and not done[b] then
        done[b] = true
        if not byChunk[b] then byChunk[b] = {} order[#order + 1] = b end
        local l = byChunk[b]
        l[#l + 1] = d
      end
    end
  end
  for _, b in ipairs(order) do
    g.setCanvas(b.canvas)
    for _, d in ipairs(byChunk[b]) do
      local w, h = d.img:getDimensions()
      g.draw(d.img, d.x - b.x0, d.y - b.y0, d.rot, d.s, d.s, w / 2, h / 2)
    end
  end
  g.pop()
  -- PerfKit keeps its own copy of the ground decals: tell it they changed
  local pk = rawget(_G, 'PerfKit')
  if type(pk) == 'table' and type(pk.Decals) == 'table' and type(pk.Decals.invalidate) == 'function' then
    pcall(pk.Decals.invalidate)
  end
end

function JUNGLE.clearDebris()
  JUNGLE.wreckQueue={}
  for _, b in pairs(JUNGLE.bakes or {}) do
    rawset(_G, b.name, nil)
    local sp = JUNGLE.spare
    if #sp < JUNGLE.SPARE then sp[#sp + 1] = b.canvas            -- kept for the next mission
    else pcall(function() b.canvas:release() end) end
  end
  JUNGLE.flying, JUNGLE.bakes, JUNGLE.toBake = {}, {}, {}
end

function JUNGLE.debrisImage(name)
  local img = rawget(_G, name)
  if type(img) ~= 'userdata' then return nil end
  pcall(function() img:setFilter('nearest', 'nearest') end)
  return img
end

-- a piece thrown from (x, y): angle a, speed v (px/s), up speed vz, start height z
-- kind: 'heavy' (trunk), 'debris' (branches, splinters) or 'leaf' (drifts down)
function JUNGLE.throw(name, x, y, s, a, v, z, vz, kind)
  local img = JUNGLE.debrisImage(name)
  if not img then return end
  local rnd = love.math.random
  if #JUNGLE.flying >= JUNGLE.MAX_FLYING then
    local d = v * (kind == 'leaf' and 0.5 or 0.35)
    local rot = kind == 'heavy' and a + (rnd() - 0.5) * 0.6 or rnd() * math.pi * 2
    JUNGLE.lay(name, x + math.cos(a) * d, y + math.sin(a) * d, s, rot)
    return
  end
  local d = { img = img, x = x, y = y, s = s, z = z or 0, vz = vz or 0,
    vx = math.cos(a) * v, vy = math.sin(a) * v, rot = rnd() * math.pi * 2, kind = kind or 'debris' }
  if kind == 'heavy' then
    d.rot = a + (rnd() - 0.5) * 0.6
    d.spin = (rnd() - 0.5) * 3
    d.grav, d.air, d.ground = 700, 0.3, 500
  elseif kind == 'leaf' then
    d.spin = (rnd() - 0.5) * 4
    d.grav, d.air, d.ground = 90, 1.6, 400
    d.phase = rnd() * 6
  else
    d.spin = (rnd() - 0.5) * 10
    d.grav, d.air, d.ground = 800, 0.4, 700
  end
  JUNGLE.flying[#JUNGLE.flying + 1] = d
end

-- leaves the piece where it is: straight onto the ground canvas
function JUNGLE.lay(name, x, y, s, rot)
  local img = JUNGLE.debrisImage(name)
  if img then
    local q = JUNGLE.toBake
    q[#q + 1] = { img = img, x = x, y = y, s = s, rot = rot or love.math.random() * math.pi * 2 }
  end
end

function JUNGLE.updateDebris(dt)
  if JUNGLE.active and (not JUNGLE.warmed or #JUNGLE.spare < JUNGLE.SPARE) then pcall(JUNGLE.prepare) end
  JUNGLE.soundT = math.max(0, JUNGLE.soundT - (dt or 0))
  -- Visibility and collision change on impact. Cosmetic work can span frames.
  local work=JUNGLE.wreckQueue
  for i=1,math.min(6,#work) do JUNGLE.wreck(table.remove(work)) end
  if #JUNGLE.toBake > 0 then
    local q,pending={},JUNGLE.toBake
    -- Each piece intersects up to four chunks. Defer a piece if its
    -- canvases are not yet preallocated, so a blast cannot force a burst
    -- of large GPU allocations. The warmup adds one canvas per frame.
    local reserved,free={},#JUNGLE.spare
    local C=JUNGLE.BAKE
    for i=1,math.min(24,#pending) do
      local piece=pending[#pending]
      local w,h=piece.img:getDimensions()
      local radius=math.sqrt(w*w+h*h)*piece.s/2+2
      for cx=math.floor((piece.x-radius)/C),math.floor((piece.x+radius)/C) do
        for cy=math.floor((piece.y-radius)/C),math.floor((piece.y+radius)/C) do
          local key=JUNGLE.jkey(cx,cy)
          if not reserved[key] and not JUNGLE.bakes[key] then
            free=free-1
            reserved[key]=true
          end
        end
      end
      if free<0 and (i>1 or #JUNGLE.spare<JUNGLE.SPARE) then break end
      q[i]=table.remove(pending)
    end
    local t0 = love.timer.getTime()
    JUNGLE.bake(q)
    local ms = (love.timer.getTime() - t0) * 1000
    if ms > 30 then log(string.format('Slow debris bake: %d pieces, %.0f ms.', #q, ms)) end
  end
  local fl = JUNGLE.flying
  if #fl == 0 then return end
  dt = math.min(dt or 0, 0.05)
  local rest, keep = {}, {}
  for _, d in ipairs(fl) do
    if d.z > 0 or d.vz > 0 then
      d.vz = d.vz - d.grav * dt
      d.z = d.z + d.vz * dt
      local k = math.max(0, 1 - d.air * dt)
      d.vx, d.vy = d.vx * k, d.vy * k
      if d.kind == 'leaf' then               -- flutter on the way down
        d.phase = d.phase + dt * 5
        d.x = d.x + math.cos(d.phase) * 18 * dt
        d.vz = math.max(d.vz, -70)
      end
      if d.z <= 0 then
        d.z = 0
        if d.vz < -160 and d.kind ~= 'leaf' then
          d.vz = -d.vz * 0.25                 -- one small bounce
          d.vx, d.vy = d.vx * 0.6, d.vy * 0.6
          d.spin = d.spin * 0.5
          if d.kind == 'heavy' and JUNGLE.soundT <= 0 then
            JUNGLE.soundT = 0.2
            playSound('treeDestroyed' .. love.math.random(1, 4))
          end
        else
          d.vz = 0
          d.spin = d.spin * 0.3
        end
      end
    else
      -- sliding on the ground
      local sp = math.sqrt(d.vx * d.vx + d.vy * d.vy)
      local ns = math.max(0, sp - d.ground * dt)
      if sp > 0 then d.vx, d.vy = d.vx / sp * ns, d.vy / sp * ns end
      d.spin = d.spin * math.max(0, 1 - 6 * dt)
    end
    d.x, d.y = d.x + d.vx * dt, d.y + d.vy * dt
    d.rot = d.rot + d.spin * dt
    if d.z <= 0 and d.vz == 0 and math.abs(d.vx) + math.abs(d.vy) < 1 then
      rest[#rest + 1] = d
    else
      keep[#keep + 1] = d
    end
  end
  JUNGLE.flying = keep
  for _,piece in ipairs(rest) do JUNGLE.toBake[#JUNGLE.toBake+1]=piece end
end

-- the pieces still moving (world coordinates; over the ground, under the canopy)
function JUNGLE.drawDebris()
  local fl = JUNGLE.flying
  if #fl == 0 then return end
  local g = love.graphics
  for _, d in ipairs(fl) do
    local w, h = d.img:getDimensions()
    local sc = d.s * (1 + d.z / 260)              -- higher up looks bigger
    if d.z > 0 then
      g.setColor(0, 0, 0, 0.28)
      g.draw(d.img, d.x + d.z * 0.45, d.y + d.z * 0.45, d.rot, d.s, d.s, w / 2, h / 2)
    end
    g.setColor(1, 1, 1, 1)
    g.draw(d.img, d.x, d.y, d.rot, sc, sc, w / 2, h / 2)
  end
end

function JUNGLE.wreck(o, bx, by)
  local rnd = love.math.random
  local s = (o.s or 2) * 0.45                    -- about the palm art's pixel size
  local away = o.fallAngle or rnd() * math.pi * 2
  local function pick(fmt, n) return string.format(fmt, rnd(1, n)) end
  local function spread(a, w) return a + (rnd() - 0.5) * w end
  if o.kind == 'fern' or o.kindName == 'reconJungle_fern1' then
    JUNGLE.lay(pick('reconDebris_fern_destroyed_%02d', 2), o.x, o.y, 1.0)
    for _ = 1, rnd(1, 2) do
      JUNGLE.throw(pick('reconDebris_leaf_single_%02d', 3), o.x, o.y, 1.0, spread(away, 3), 40 + rnd() * 80, 10, 60, 'leaf')
    end
  elseif o.kindName == 'reconJungle_bush1' then
    JUNGLE.lay(pick('reconDebris_bush_destroyed_%02d', 2), o.x, o.y, s * 1.6)
    for _ = 1, rnd(1, 2) do
      JUNGLE.throw(pick('reconDebris_leaves_%02d', 3), o.x, o.y, s, spread(away, 2.5), 40 + rnd() * 100, 20, 80, 'leaf')
    end
    JUNGLE.throw(pick('reconDebris_splinters_%02d', 4), o.x, o.y, s, spread(away, 2), 120 + rnd() * 140, 5, 120)
  else
    local dead = o.kindName == 'reconJungle_palm4'
    JUNGLE.lay(pick('reconDebris_stump_%02d', 4), o.x, o.y, s * 0.8)
    -- the trunk is thrown up and away from the blast
    JUNGLE.throw(pick('reconDebris_trunk_%02d', 4), o.x + math.cos(away) * 30, o.y + math.sin(away) * 30, s,
      spread(away, 0.5), 80 + rnd() * 110, 10, 170 + rnd() * 110, 'heavy')
    for _ = 1, rnd(1, 2) do
      JUNGLE.throw(pick('reconDebris_branch_%02d', 4), o.x, o.y, s, spread(away, 2.2), 80 + rnd() * 170, 50, 60 + rnd() * 120)
    end
    for _ = 1, rnd(1, 3) do
      JUNGLE.throw(pick('reconDebris_splinters_%02d', 4), o.x, o.y, s, spread(away, 3), 140 + rnd() * 160, 8, 100 + rnd() * 140)
    end
    -- the crown's leaves drift down around where it stood
    for _ = 1, rnd(2, 3) do
      JUNGLE.throw(dead and 'reconDebris_leaves_04' or pick('reconDebris_leaves_%02d', 3), o.x, o.y, s,
        spread(away, 2.5), 30 + rnd() * 110, 70 + rnd() * 60, 20 + rnd() * 50, 'leaf')
    end
    for _ = 1, rnd(2, 4) do
      JUNGLE.throw(dead and 'reconDebris_leaf_single_04' or pick('reconDebris_leaf_single_%02d', 3), o.x, o.y, s,
        rnd() * math.pi * 2, 40 + rnd() * 140, 90 + rnd() * 60, 30 + rnd() * 50, 'leaf')
    end
  end
end

function JUNGLE.blast(p, x, y)
  if not JUNGLE.active or type(x) ~= 'number' or type(y) ~= 'number' then return end
  local e = p and p.explosions and p.explosions[#p.explosions]
  if type(e) ~= 'table' or e.x ~= x or e.y ~= y then return end
  local r = num(e.blastRadius, 0)
  if r < 25 then return end                          -- flak, flares and the like leave the trees
  local hit, palms = 0, 0
  local near = JUNGLE.jquery({ JUNGLE.vgrid, JUNGLE.ggrid }, { { x - r - 60, y - r - 60, x + r + 60, y + r + 60 } }, {})
  for _, o in ipairs(near) do
    if not o.dead and (o.kind == 'tree' or o.kind == 'fern') then
      local reach = r + (o.r or 10)
      if (o.x - x) ^ 2 + (o.y - y) ^ 2 < reach * reach then
        o.dead = true
        o.fallAngle = math.atan2(o.y - y, o.x - x)
        local work=JUNGLE.wreckQueue
        work[#work+1]=o
        hit = hit + 1
        if o.kind == 'tree' then palms = palms + 1 end
      end
    end
  end
  if palms > 0 and JUNGLE.soundT <= 0 then
    JUNGLE.soundT = 0.2
    playSound('treeDestroyed' .. love.math.random(1, 4))
  end
  if hit > 0 then JUNGLE.lastWin = nil end           -- refresh the ground sprites now
end

-- true when jungle blocks the line from (x1, y1) to (x2, y2).
-- A blocker around the shooter doesn't blind him; one around the target
-- hides it except at close range.
function JUNGLE.blocks(x1, y1, x2, y2, noTrees, noRocks)
  if not JUNGLE.active then return false end
  local dx, dy = x2 - x1, y2 - y1
  local len2 = dx * dx + dy * dy
  if len2 < 50 * 50 then return false end
  local len = math.sqrt(len2)
  JUNGLE.stamp = JUNGLE.stamp + 1
  local st, C, grid = JUNGLE.stamp, JUNGLE.CELL, JUNGLE.grid
  local n = math.ceil(len / (C / 4))
  for i = 0, n do
    local px, py = x1 + dx * i / n, y1 + dy * i / n
    local list = grid[JUNGLE.jkey(math.floor(px / C), math.floor(py / C))]
    if list then
      for _, o in ipairs(list) do
        if o.seen ~= st then
          o.seen = st
          local skip = o.dead or (noTrees and (o.kind == 'tree' or o.kind == 'fern')) or (noRocks and o.kind == 'rock')
          if not skip and (x1 - o.x) ^ 2 + (y1 - o.y) ^ 2 >= o.r2 then
            local t = clamp(((o.x - x1) * dx + (o.y - y1) * dy) / len2, 0, 1)
            local qx, qy = x1 + dx * t, y1 + dy * t
            if (qx - o.x) ^ 2 + (qy - o.y) ^ 2 < o.r2 then
              local aroundTarget = (x2 - o.x) ^ 2 + (y2 - o.y) ^ 2 < o.r2
              if not (aroundTarget and (o.kind == 'hut' or len < 140)) then return true end
            end
          end
        end
      end
    end
  end
  return false
end

end
local HELI; do  -- src/field/helicopter.lua
-- ---------------------------------------------------------------------------
-- Helicopter insertion (as in the old Recon flash game)
--
-- A Huey (assets/sprites/reconHuey_*: body, 12 spinning-rotor frames and 30
-- dust frames, the blurred ones stored at half size) comes in from nearby,
-- turning toward the landing zone and slowing down, then settles: its
-- scale drops from 1.3 to 1 (the flash game: 100% -> 75%) while rotor wash
-- kicks up dust. The squad rides under the body until it lands, then gets
-- out and spreads around it with a "go go go" (gogo1-6), and the chopper
-- lifts off (scale back up) and leaves by the nearest map edge. The rotor
-- loop is chopperdistant / chopperclose / chopperfknclose by distance from
-- the middle of the screen, checked once a second, like the flash game.
-- ---------------------------------------------------------------------------
HELI = {
  HUB = { 280, 380 },       -- rotor hub in the 560 x 660 layout; every frame is stored at half
                            -- size (body pixelated, like the vanilla vehicles) and drawn at 2x
  AIR = 1.3, GROUND = 1.0,
  CRUISE = 300,             -- px/s
  SPAWN = 3600,             -- how far out the insertion bird starts (extraction: a map edge)
  SETTLE = 3.5,             -- seconds from AIR to GROUND scale
  active = false,
}

function HELI.aboard()
  return HELI.active and HELI.carried ~= nil and next(HELI.carried) ~= nil
end

function HELI.turnToward(a, b, max)
  local d = (b - a + math.pi) % (2 * math.pi) - math.pi
  return a + clamp(d, -max, max)
end

function HELI.stopSound(aircraft)
  local craft=aircraft or HELI
  if craft.loop then pcall(function() craft.loop:stop() end) end
  craft.loop, craft.loopName = nil, nil
end

-- Some native effects change health directly without going through a damage handler.
function HELI.secure(t)
  t.reconAboard=HELI.mission
  t.reconSeat={health=t.health,dead=t.dead,onFire=t.onFire,bleeding=t.bleeding,morale=t.morale,pinned=t.pinned}
end
function HELI.protect()
  if not HELI.active then return end
  for _,t in ipairs(HELI.troops or {}) do
    local b=t.reconSeat
    if b then
      t.health,t.dead,t.onFire,t.bleeding,t.morale,t.pinned=b.health,b.dead,b.onFire,b.bleeding,b.morale,b.pinned
    end
  end
end
function HELI.carry()
  local carried = {}
  for i, t in ipairs(HELI.troops or {}) do
    local o = HELI.offsets[(i - 1) % #HELI.offsets + 1]
    t.x, t.y = HELI.x + o[1], HELI.y + o[2]
    t.targetx, t.targety = t.x, t.y
    if not t.reconSeat then HELI.secure(t) end
    carried[t] = true
  end
  HELI.carried = carried
end

function HELI.start(field, lz)
  local W, H = R.mapW, R.mapH
  local rnd = love.math.random
  -- come in over the jungle from a nearby point inside the map, preferably
  -- from the side of the nearest map edge
  local best, bestScore
  for i = 0, 15 do
    local a = i / 16 * math.pi * 2
    local px, py = lz.x + math.cos(a) * HELI.SPAWN, lz.y + math.sin(a) * HELI.SPAWN
    local inside = px > 150 and py > 150 and px < W - 150 and py < H - 150
    local edge = math.min(px, py, W - px, H - py)
    local score = (inside and 10000 or 0) - edge + rnd() * 400
    if not bestScore or score > bestScore then best, bestScore = { px, py }, score end
  end
  HELI.x, HELI.y = clamp(best[1], 150, W - 150), clamp(best[2], 150, H - 150)
  HELI.tx, HELI.ty = lz.x, lz.y
  HELI.heading = math.atan2(lz.y - HELI.y, lz.x - HELI.x)
  HELI.speed = HELI.CRUISE
  HELI.scale = HELI.AIR
  HELI.phase = 'approach'
  HELI.damage, HELI.spin = 0, 0
  HELI.mission = 'insert'
  HELI.timer, HELI.dustTimer, HELI.soundCheck, HELI.rotorT = 0, 0, 0, 0
  HELI.dust = {}
  HELI.troops = {}
  for _, s in ipairs(field.deployedTroops or {}) do HELI.troops[#HELI.troops + 1] = s end
  HELI.offsets = { { -12, -16 }, { 12, -16 }, { -12, 16 }, { 12, 16 }, { 0, 0 }, { 0, -30 } }
  HELI.active = true
  HELI.stopSound()
  HELI.carry()
end

function HELI.dismount()
  local rnd = love.math.random
  for _, t in ipairs(HELI.troops) do
    t.reconAboard,t.reconSeat=nil,nil
    t.targetx = HELI.x + rnd(-180, 180)
    t.targety = HELI.y + rnd(-180, 180)
  end
  HELI.troops, HELI.carried = {}, nil
  playSound('reconGogo' .. rnd(1, 6))
  HELI.phase, HELI.timer = 'unload', 1.6
  -- leave by the nearest map edge
  local W, H = R.mapW, R.mapH
  local d = { HELI.x, W - HELI.x, HELI.y, H - HELI.y }
  local m = math.min(d[1], d[2], d[3], d[4])
  if m == d[1] then HELI.tx, HELI.ty = -900, HELI.y
  elseif m == d[2] then HELI.tx, HELI.ty = W + 900, HELI.y
  elseif m == d[3] then HELI.tx, HELI.ty = HELI.x, -900
  else HELI.tx, HELI.ty = HELI.x, H + 900 end
end

function HELI.updateSound(p, dt, aircraft)
  local craft=aircraft or HELI
  craft.soundCheck = craft.soundCheck - dt
  local cx, cy = num(p.screenx, 0) + 640, num(p.screeny, 0) + 360
  local d = math.sqrt((craft.x - cx) ^ 2 + (craft.y - cy) ^ 2)
  if craft.soundCheck <= 0 or not craft.loop then
    craft.soundCheck = 1
    local name = d > 1000 and 'reconChopperDistant' or (d > 500 and 'reconChopperClose' or 'reconChopperVeryClose')
    if name ~= craft.loopName then
      HELI.stopSound(aircraft)
      local src = rawget(_G, name)
      if src and type(src.clone) == 'function' then
        local ok, s = pcall(function() return src:clone() end)
        if ok and s then
          s:setLooping(true)
          s:play()
          craft.loop = s
        end
      end
      craft.loopName = name
    end
  end
  if craft.loop then pcall(function() craft.loop:setVolume(clamp(1.5 - d / 3000, 0.2, 1)) end) end
end

function HELI.secondary(p)
  return HELI.request('extract',true)
end
function HELI.waypoint()
  HELI.tx,HELI.ty=love.math.random(500,R.mapW-500),love.math.random(500,R.mapH-500)
end
function HELI.markSmoke(p,x,y)
  if not HELI.active or HELI.phase~='orbit' then return end
  local clear=JUNGLE.lzClear(x,y)
  for _,s in ipairs(squad.STRUCT.live or {}) do
    if not s.destroyed and (x-s.x)^2+(y-s.y)^2<(JUNGLE.LZR+num(s.r,0))^2 then clear=false break end
  end
  if not clear then
    RADIO.incoming(p,'Hueys: Visual on smoke. Too tight for the rotors. Mark another clearing, '..math.ceil(HELI.orbitLeft)..' seconds left, over.')
    return
  end
  HELI.tx,HELI.ty,HELI.phase=x,y,'approach'
  RADIO.incoming(p,'Hueys: Smoke in sight, '..sectorName(x,y)..'. Coming in now. Clear the pad, over.')
end
function HELI.update(p, dt)
  if HELI.pending and rawget(_G, 'pause') ~= 1 then
    HELI.pending.t = HELI.pending.t - math.min(dt or 0, 0.05)
    if HELI.pending.t <= 1e-8 and not HELI.active then
      local flight = HELI.pending
      HELI.pending = nil
      if HELI.call(p,flight.mission,flight.secondary) and flight.secondary then
        HELI.phase,HELI.orbitLeft,HELI.flight='orbit',120,{}
        HELI.waypoint()
        RADIO.incoming(p,'Hueys: Birch Six, on station. Pop smoke in a clearing now. We can hold for two minutes, over.')
        return
      end
    end
  end
  if not HELI.active then return end
  if rawget(_G, 'pause') == 1 then                 -- game paused: hold still, rotor sound paused
    if HELI.loop then pcall(function() HELI.loop:pause() end) HELI.paused = true end
    return
  end
  if HELI.paused and HELI.loop then pcall(function() HELI.loop:play() end) end
  HELI.paused = false
  dt = math.min(dt or 0, 0.05)
  HELI.rotorT = HELI.rotorT + dt
  local settle = (HELI.AIR - HELI.GROUND) / HELI.SETTLE
  if HELI.phase=='orbit' then
    HELI.orbitLeft=HELI.orbitLeft-dt
    if HELI.orbitLeft<=0 then
      HELI.phase,HELI.mission,HELI.tx,HELI.ty='dustoff','abort',HELI.exitX,HELI.exitY
      RADIO.incoming(p,'Hueys: Two minutes up. No usable mark. Breaking off, out.')
    else
      local dx,dy=HELI.tx-HELI.x,HELI.ty-HELI.y
      if dx*dx+dy*dy<500^2 then HELI.waypoint() end
      HELI.heading=HELI.turnToward(HELI.heading,math.atan2(dy,dx),1.4*dt)
      HELI.x=HELI.x+math.cos(HELI.heading)*HELI.CRUISE*dt
      HELI.y=HELI.y+math.sin(HELI.heading)*HELI.CRUISE*dt
    end
  elseif HELI.phase == 'approach' then
    local dx, dy = HELI.tx - HELI.x, HELI.ty - HELI.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 4 then
      HELI.phase = 'landing'
    else
      HELI.heading = HELI.turnToward(HELI.heading, math.atan2(dy, dx), 1.4 * dt)
      local sp = d < 500 and math.max(30, HELI.CRUISE * d / 500) or (d > 2000 and HELI.CRUISE * 1.8 or HELI.CRUISE)
      local stepLen = math.min(d, sp * dt)
      HELI.x, HELI.y = HELI.x + dx / d * stepLen, HELI.y + dy / d * stepLen
    end
  elseif HELI.phase == 'landing' then
    HELI.scale = math.max(HELI.GROUND, HELI.scale - settle * dt)
    if HELI.scale <= HELI.GROUND then
      if HELI.mission == 'insert' then
        HELI.dismount()
      else
        HELI.phase, HELI.timer = 'wait', HELI.mission=='medevac' and HELI.MED_WAIT or HELI.WAIT
        HELI.landedCall(p)
      end
      pcall(HELI.rally, p)
      pcall(squad.QRF.hueyDown, HELI.x, HELI.y)
    end
  elseif HELI.phase == 'wait' then
    HELI.boardCheck(p, dt)
    pcall(squad.QRF.hueyWaits, HELI.x, HELI.y)
  elseif HELI.phase == 'unload' then
    HELI.timer = HELI.timer - dt
    if HELI.timer <= 0 then HELI.phase, HELI.speed = 'dustoff', 0 end
  elseif HELI.phase == 'dustoff' then
    HELI.scale = math.min(HELI.AIR, HELI.scale + settle * dt)
    if HELI.scale > HELI.GROUND + 0.1 then
      HELI.speed = math.min(HELI.CRUISE * 1.3, HELI.speed + 120 * dt)
      HELI.heading = HELI.turnToward(HELI.heading, math.atan2(HELI.ty - HELI.y, HELI.tx - HELI.x), 1.2 * dt)
      HELI.x = HELI.x + math.cos(HELI.heading) * HELI.speed * dt
      HELI.y = HELI.y + math.sin(HELI.heading) * HELI.speed * dt
    end
    if HELI.x < -800 or HELI.y < -800 or HELI.x > R.mapW + 800 or HELI.y > R.mapH + 800 then
      if HELI.mission ~= 'insert' then HELI.finish(p) end
      HELI.active = false
      HELI.stopSound()
      return
    end
  end
  HELI.carry()                                       -- whoever is aboard rides under the body
  -- rotor wash: a dust burst every 0.3 s while low
  HELI.dustTimer = HELI.dustTimer - dt
  if HELI.scale < HELI.GROUND + 0.15 and HELI.dustTimer <= 0 then
    HELI.dustTimer = 0.3
    HELI.dust[#HELI.dust + 1] = { x = HELI.x, y = HELI.y, t = 0, rot = love.math.random() * math.pi * 2 }
  end
  for i = #HELI.dust, 1, -1 do
    local b = HELI.dust[i]
    b.t = b.t + dt
    if b.t >= 1.25 then table.remove(HELI.dust, i) end
  end
  HELI.updateSound(p, dt)
end


-- ---- extraction / medevac (called on the radio, Hueys channel) -----------
-- A Huey comes from a random side of the map to the main LZ (where the squad
-- was inserted), lands and waits 45 s. Dust off: anyone who gets to it
-- (within BOARD px) climbs in, the downed and dead within reach are loaded
-- too; when everyone who can still walk is aboard (or the 45 s are up) it
-- leaves the way it came with them. The mission ends once nobody of the
-- squad is left on the map alive (flown out or dead). Medevac: only the
-- downed and the dead are loaded; it leaves after 30 s (the downed survive).
HELI.BOARD = 140
HELI.WAIT, HELI.MED_WAIT = 45, 30

-- after a successful radio call: the flight enters the map 10-40 s later
function HELI.request(mission,secondary)
  if HELI.active or HELI.pending or not R.mainLZ then return false end
  HELI.pending = { mission = mission, secondary=secondary, t = love.math.random(10, 40) }
  log(string.format('%s requested: on the map in %d s.', secondary and 'Secondary pickup' or mission == 'extract' and 'Dust off' or 'Medevac', HELI.pending.t))
  return HELI.pending.t
end

-- what the Hueys say when they land (more urgent with spotted hostiles near the LZ)
HELI.LANDED = {
  extract = { 'Dust off in %d seconds!', 'Wheels down at the LZ, you have %d seconds!', 'Bird is on the ground, %d seconds, move it!',
    'We are at the LZ. %d seconds, then we are gone!' },
  medevac = { 'Medevac on the ground, %d seconds!', 'At the LZ, get your wounded to us, %d seconds!',
    'Medevac is down, you have %d seconds to load them!' },
  urgent = { '%d seconds, we can\'t stay here long!!', 'Hot LZ! %d seconds and we\'re gone!!',
    'We see movement out there, %d seconds max!!', 'Taking fire at the LZ, %d seconds! Get on board NOW!!' },
}
-- touchdown: the squad near the bird takes heart (+50 morale, up to his
-- maximum) and gets up if pinned
HELI.RALLY = 600
function HELI.rally(p)
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.faction == 'allied' and num(s.dead, 0) == 0 and num(s.health, 0) >= squad.MED.DOWN and type(s.x) == 'number'
      and (s.x - HELI.x) ^ 2 + (s.y - HELI.y) ^ 2 < HELI.RALLY * HELI.RALLY then
      local maxM = num(s.maxMorale, 100)
      s.morale = math.min(maxM, num(s.morale, 0) + 50)
      if num(s.pinned, 0) ~= 0 or s.state == 'pinned' or s.state == 'pinCover' then
        s.pinned = 0
        if s.state == 'pinned' or s.state == 'pinCover' then s.state, s.stateTimer = 'idle', 0 end
      end
    end
  end
end

function HELI.landedCall(p)
  local hot = false
  for _, t in ipairs(p.deployedTroops or {}) do
    if t.faction ~= 'allied' and num(t.dead, 0) == 0 and num(t.flagged, 0) > 0 and type(t.x) == 'number'
      and (t.x - HELI.x) ^ 2 + (t.y - HELI.y) ^ 2 < 1500 * 1500 then hot = true break end
  end
  local list = hot and HELI.LANDED.urgent or HELI.LANDED[HELI.mission] or HELI.LANDED.extract
  RADIO.incoming(p, 'Hueys: ' .. string.format(list[love.math.random(1, #list)],HELI.mission=='medevac' and HELI.MED_WAIT or HELI.WAIT))
end

function HELI.call(p, mission, secondary)
  if HELI.active or not R.mainLZ then return false end
  local W, H = R.mapW, R.mapH
  local rnd = love.math.random
  local lz = R.mainLZ
  local side = rnd(1, 4)
  local sx, sy
  if side == 1 then sx, sy = -700, clamp(lz.y + rnd(-2500, 2500), 0, H)
  elseif side == 2 then sx, sy = W + 700, clamp(lz.y + rnd(-2500, 2500), 0, H)
  elseif side == 3 then sx, sy = clamp(lz.x + rnd(-2500, 2500), 0, W), -700
  else sx, sy = clamp(lz.x + rnd(-2500, 2500), 0, W), H + 700 end
  HELI.mission = mission
  HELI.damage, HELI.spin = 0, 0
  HELI.x, HELI.y = sx, sy
  HELI.exitX, HELI.exitY = sx + (side == 1 and -300 or side == 2 and 300 or 0), sy + (side == 3 and -300 or side == 4 and 300 or 0)
  HELI.tx, HELI.ty = lz.x, lz.y
  HELI.heading = math.atan2(lz.y - sy, lz.x - sx)
  HELI.speed = HELI.CRUISE
  HELI.scale = HELI.AIR
  HELI.phase = 'approach'
  HELI.timer, HELI.dustTimer, HELI.soundCheck, HELI.rotorT = 0, 0, 0, 0
  HELI.dust = {}
  HELI.troops, HELI.carried = {}, nil
  HELI.offsets = { { -12, -16 }, { 12, -16 }, { -12, 16 }, { 12, 16 }, { 0, 0 }, { 0, -30 }, { 0, 30 }, { -20, 0 } }
  HELI.active = true
  HELI.stopSound()
  log(string.format('%s inbound (from %s).', secondary and 'Secondary pickup' or mission == 'extract' and 'Dust off' or 'Medevac',
    ({ 'the west', 'the east', 'the north', 'the south' })[side]))
  return true
end

function HELI.board(s)
  if num(s.dead, 0) ~= 0 or num(s.health, 0) <= 0 then pcall(squad.MED.removeCorpse, currentPlayer(), s) end
  HELI.secure(s)
  s.selected = false
  HELI.troops[#HELI.troops + 1] = s
end

function HELI.boardCheck(p, dt)
  HELI.timer = HELI.timer - dt
  local walkersLeft = 0
  local B2 = HELI.BOARD * HELI.BOARD
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.faction == 'allied' and num(s.playerControlled, 0) == 1 and not s.reconAboard and not s.reconCarriedBy
      and type(s.x) == 'number' then
      local dead = num(s.dead, 0) ~= 0 or num(s.health, 0) <= 0
      local downed = not dead and num(s.health, 0) < squad.MED.DOWN
      local near = (s.x - HELI.x) ^ 2 + (s.y - HELI.y) ^ 2 < B2
      local may = HELI.mission == 'extract' or dead or downed
      -- a man carried in: he goes aboard (extraction: the carrier too;
      -- medevac: only the wounded or dead man)
      if near and s.reconCarry then
        if s.reconCarry.reconSurvivor then
          if HELI.mission=='extract' then squad.OPS.secure(p,s.reconCarry) end
        else
          local b = squad.MED.release(p, s, false)
          if b then HELI.board(b) end
        end
      end
      if near and may then
        HELI.board(s)
        if not dead and not downed then playSound('reconGogo' .. love.math.random(1, 6)) end
      elseif HELI.mission == 'extract' and not dead and not downed then
        walkersLeft = walkersLeft + 1
      end
    end
  end
  if HELI.mission == 'extract' and walkersLeft == 0 and #HELI.troops > 0 and HELI.timer > 1.5 then HELI.timer = 1.5 end
  if HELI.timer <= 0 then
    HELI.phase, HELI.speed = 'dustoff', 0
    HELI.tx, HELI.ty = HELI.exitX, HELI.exitY
  end
end

-- the flight left the map
function HELI.finish(p)
  if HELI.mission == 'extract' then
    if squad.OPS.main and squad.OPS.main.kind=='deep' then pendingLeave=true end
    for _, s in ipairs(HELI.troops) do
      s.reconExtracted = true
      for i = #(p.deployedTroops or {}), 1, -1 do
        if p.deployedTroops[i] == s then table.remove(p.deployedTroops, i) end
      end
    end
    log(string.format('Dust off: %d soldier(s) flown out.', #HELI.troops))
  elseif HELI.mission == 'medevac' then
    for _, s in ipairs(HELI.troops) do
      s.reconEvacuated = true
      for i = #(p.deployedTroops or {}), 1, -1 do
        if p.deployedTroops[i] == s then table.remove(p.deployedTroops, i) end
      end
    end
    log(string.format('Medevac: %d soldier(s) flown out.', #HELI.troops))
  end
  HELI.troops, HELI.carried = {}, nil
end

function HELI.drawDust()
  if not HELI.dust or #HELI.dust == 0 then return end
  local g = love.graphics
  g.push('all')
  g.setColor(1, 1, 1, 1)
  for _, b in ipairs(HELI.dust) do
    local img = rawget(_G, 'reconHuey_dust' .. math.min(30, math.floor(b.t * 24) + 1))
    if type(img) == 'userdata' then g.draw(img, b.x, b.y, b.rot, 2, 2, HELI.HUB[1] / 2, HELI.HUB[2] / 2) end
  end
  g.pop()
end

-- All twelve Huey frames have a transparent gap between rows 40 and 55.
-- Shift only the tail hub from (133,22) to the Cobra's axle at (132,54).
local mainQuad,tailQuad
local function drawRotor(g,rotor,aircraft,x,y,rot,k,hx,hy)
  if not aircraft then
    g.draw(rotor,x,y,rot,k,k,hx,hy)
    return
  end
  if not mainQuad then
    mainQuad=g.newQuad(0,48,280,282,280,330)
    tailQuad=g.newQuad(128,4,12,38,280,330)
  end
  g.draw(rotor,tailQuad,x,y,rot,k,k,hx-128+1,hy-4-32)
  g.draw(rotor,mainQuad,x,y,rot,k,k,hx,hy-48)
end

function HELI.draw(aircraft)
  local craft=aircraft or HELI
  if not craft.active then return end
  local g = love.graphics
  local body = rawget(_G, aircraft and 'reconCobra_body' or 'reconHuey_body')
  if type(body) ~= 'userdata' then return end
  local rotor = rawget(_G, 'reconHuey_rotor' .. (math.floor(craft.rotorT * 30) % 12 + 1))
  if not craft.filtered then
    craft.filtered = true
    pcall(function() body:setFilter('nearest', 'nearest') end)
    for i = 1, 12 do
      local r = rawget(_G, 'reconHuey_rotor' .. i)
      if type(r) == 'userdata' then pcall(function() r:setFilter('nearest', 'nearest') end) end
    end
  end
  local s = craft.scale
  local alt = (s - HELI.GROUND) / (HELI.AIR - HELI.GROUND)
  local rot = craft.heading - math.pi / 2 + num(craft.spin, 0)   -- the art's nose points down (+ a crash spin)
  local hx, hy = HELI.HUB[1], HELI.HUB[2]
  g.push('all')
  -- shadow on the ground: further off the higher it is
  local off = 18 + alt * 120
  g.setColor(0, 0, 0, 0.32 - alt * 0.1)
  g.draw(body, craft.x + off, craft.y + off, rot, 2, 2, hx / 2, hy / 2)
  if type(rotor) == 'userdata' then
    g.setColor(0, 0, 0, 0.12)
    drawRotor(g,rotor,aircraft,craft.x+off,craft.y+off,rot,2,hx/2,hy/2)
  end
  g.setColor(1, 1, 1, 1)
  g.draw(body, craft.x, craft.y, rot, 2 * s, 2 * s, hx / 2, hy / 2)
  g.pop()
  if not aircraft then pcall(HELI.drawGuns) end
  if type(rotor) == 'userdata' then
    g.push('all')
    g.setColor(1, 1, 1, 1)
    drawRotor(g,rotor,aircraft,craft.x,craft.y,rot,2*s,hx/2,hy/2)
    g.pop()
  end
end

end
do  -- src/field/door_guns.lua
-- ---------------------------------------------------------------------------
-- Door guns: an M60 in each cabin door (the game's M1919: its stats and
-- sound), crewed by door gunners of combat skill 45. Each covers its side
-- (150 degrees), turns to its target and fires bursts on its own at
-- spotted enemies, whoever rides in the cabin. Flying over enemies (and
-- being shot at) spots them. Enemies near it shoot back: for now a hit
-- only sparks and rings on the airframe.
-- ---------------------------------------------------------------------------
HELI.GUN_ARC = math.rad(75)
HELI.GUN_SKILL = 45
HELI.GUN_RANGE = 3                       -- the M60s reach 3x the m1919's range
HELI.SPOT = 480 * 3                      -- the crew spots within this (3x, to match the guns)
HELI.DOOR = { 40, 31 }                   -- door mounts from the rotor hub (full-size art frame, x mirrored per side)

function HELI.gunStats()
  if HELI.gunW then return HELI.gunW end
  local w = {}
  if type(weaponCreator) == 'function' then pcall(weaponCreator, w, 'm1919') end
  w.damage = num(w.damage, 30)
  w.range = math.min(num(w.range, 900), 1000) * HELI.GUN_RANGE
  w.sound = (type(w.sound) == 'string' and rawget(_G, w.sound)) and w.sound or 'm1919Sound'
  HELI.gunW = w
  return w
end

-- a door's mount (world) and the direction it faces out of the cabin
function HELI.doorPos(side)
  local s = HELI.scale or 1
  local rot = HELI.heading - math.pi / 2 + num(HELI.spin, 0)
  local lx, ly = HELI.DOOR[1] * side * s, HELI.DOOR[2] * s
  local c, sn = math.cos(rot), math.sin(rot)
  return HELI.x + lx * c - ly * sn, HELI.y + lx * sn + ly * c, side > 0 and rot or rot + math.pi
end

function HELI.angleDiff(a, b) return (a - b + math.pi) % (2 * math.pi) - math.pi end

function HELI.soundAt(name, x, y, vol)
  local src = rawget(_G, name)
  if not (src and src.clone) then return end
  pcall(function()
    local c = src:clone()
    local step = rawget(_G, 'stepScale')
    local v = vol or 1
    if type(step) == 'function' then v = v * clamp(num(step({ x = x, y = y }), 1), 0, 1) end
    c:setVolume(v)
    c:play()
  end)
end

function HELI.updateGuns(p, dt)
  if not HELI.active then HELI.guns = nil HELI.sparks = {} return end
  dt = math.min(dt or 0, 0.05)
  local rnd = love.math.random
  HELI.sparks = HELI.sparks or {}
  for i = #HELI.sparks, 1, -1 do
    local sp = HELI.sparks[i]
    sp.t = sp.t - dt
    if sp.t <= 0 then table.remove(HELI.sparks, i) end
  end
  -- how fast it moves (shooting from a fast chopper is harder)
  local speed = 0
  if HELI.lastX then speed = math.sqrt((HELI.x - HELI.lastX) ^ 2 + (HELI.y - HELI.lastY) ^ 2) / math.max(dt, 0.001) end
  HELI.lastX, HELI.lastY = HELI.x, HELI.y
  local w = HELI.gunStats()
  if not HELI.guns then
    HELI.guns = {}
    for _, side in ipairs({ 1, -1 }) do
      local _, _, out = HELI.doorPos(side)
      HELI.guns[#HELI.guns + 1] = { side = side, aim = out, cool = rnd() * 0.5, burst = 0, flash = 0 }
    end
  end
  -- spotting: flying over, and being shot at
  HELI.spotT = num(HELI.spotT, 0) - dt
  local spot = HELI.spotT <= 0
  if spot then HELI.spotT = 0.5 end
  local enemies = {}
  for _, t in ipairs(p.deployedTroops or {}) do
    if t.faction ~= 'allied' and num(t.dead, 0) == 0 and num(t.health, 0) > 0 and type(t.x) == 'number' then
      local d2 = (t.x - HELI.x) ^ 2 + (t.y - HELI.y) ^ 2
      if d2 < (w.range + 200) ^ 2 then
        enemies[#enemies + 1] = { t, d2 }
        if spot and d2 < HELI.SPOT * HELI.SPOT then t.flagged = math.max(num(t.flagged, 0), 15) end
      end
      -- Ground fire has its own range independent of the door guns.
      if spot then HELI.groundFire(p, t, d2) end
    end
  end
  -- the guns
  for _, gun in ipairs(HELI.guns) do
    gun.flash = math.max(0, gun.flash - dt)
    gun.cool = gun.cool - dt
    local gx, gy, out = HELI.doorPos(gun.side)
    if HELI.phase == 'crash' then
      -- going down: the gun stays as it was on the spinning body, silent
      gun.rel = gun.rel or HELI.angleDiff(gun.aim, out)
      gun.aim, gun.target, gun.flash = out + gun.rel, nil, 0
    else
    gun.rel = nil
    -- the nearest spotted enemy in its arc
    local best, bd = nil, w.range * w.range
    for _, e in ipairs(enemies) do
      local t = e[1]
      if num(t.flagged, 0) > 0 then
        local d2 = (t.x - gx) ^ 2 + (t.y - gy) ^ 2
        if d2 < bd and math.abs(HELI.angleDiff(math.atan2(t.y - gy, t.x - gx), out)) <= HELI.GUN_ARC then best, bd = t, d2 end
      end
    end
    local want = best and math.atan2(best.y - gy, best.x - gx) or out
    -- turn (the aim stays inside the arc)
    local cur = HELI.angleDiff(gun.aim, out)
    local goal = clamp(HELI.angleDiff(want, out), -HELI.GUN_ARC, HELI.GUN_ARC)
    cur = cur + clamp(goal - cur, -4 * dt, 4 * dt)
    gun.aim = out + cur
    gun.target = best
    if best and math.abs(HELI.angleDiff(want, gun.aim)) < math.rad(8) and gun.cool <= 0 then
      if gun.burst <= 0 then gun.burst = rnd(6, 12) end
      gun.burst = gun.burst - 1
      gun.cool = gun.burst > 0 and 0.11 or (0.6 + rnd() * 0.8)
      gun.flash = 0.06
      gun.mf = 'muzzleFlash' .. rnd(1, 5)
      local d = math.sqrt(bd)
      gun.tx, gun.ty = best.x + rnd(-14, 14), best.y + rnd(-14, 14)
      HELI.soundAt(w.sound, gx, gy, 0.9)
      local chance = HELI.GUN_SKILL / 100 * (1 - 0.6 * d / w.range) * (speed > 60 and 0.6 or 1)
      if rnd() < chance then
        local dmg = rnd(1, math.max(1, math.floor(w.damage)))
        best.health = num(best.health, 0) - dmg
        best.flagged = math.max(num(best.flagged, 0), 15)
        if type(spawnBlood) == 'function' then pcall(spawnBlood, best) end
        if best.health <= 0 then
          if type(death) == 'function' then pcall(death, best) end
        elseif rnd() < 0.3 then
          best.pinned, best.state = 1, 'pinned'
        end
      end
    end
    end
  end
end

-- the guns, muzzle flashes, tracers and sparks (after the body)
function HELI.drawGuns()
  if not HELI.active or not HELI.guns then return end
  local g = love.graphics
  local s = HELI.scale or 1
  g.push('all')
  -- the gun is the art's own door gun (assets/sprites/reconHuey_gun, cut out
  -- of the body): it pivots at the door and points along its aim
  local art = rawget(_G, 'reconHuey_gun')
  if type(art) == 'userdata' then pcall(function() art:setFilter('nearest', 'nearest') end) end
  for _, gun in ipairs(HELI.guns) do
    local gx, gy = HELI.doorPos(gun.side)
    local L = (type(art) == 'userdata' and art:getWidth() * 2 or 34) * s
    local ex, ey = gx + math.cos(gun.aim) * L, gy + math.sin(gun.aim) * L
    g.setColor(1, 1, 1, 1)
    if type(art) == 'userdata' then
      g.draw(art, gx, gy, gun.aim, 2 * s, 2 * s * gun.side, 0, art:getHeight() / 2)
    else
      g.setColor(0.08, 0.08, 0.07, 1)
      g.setLineWidth(2 * s)
      g.line(gx, gy, ex, ey)
    end
    if gun.flash > 0 then
      local mf = rawget(_G, gun.mf or 'muzzleFlash1')
      if type(mf) == 'userdata' then
        g.setColor(1, 1, 1, 1)
        g.draw(mf, ex, ey, gun.aim, 0.6 * s, 0.6 * s, 0, mf:getHeight() / 2)
      end
      if gun.tx then
        g.setColor(1, 0.85, 0.4, 0.55)
        g.setLineWidth(1)
        g.line(ex, ey, gun.tx, gun.ty)
      end
    end
  end
  for _, sp in ipairs(HELI.sparks or {}) do
    local im = rawget(_G, sp.img)
    g.setColor(1, 1, 1, math.min(1, sp.t * 6))
    if type(im) == 'userdata' then
      g.draw(im, sp.x, sp.y, sp.rot, 0.6, 0.6, im:getWidth() / 2, im:getHeight() / 2)
    else
      g.setColor(1, 0.9, 0.4, 1)
      g.circle('fill', sp.x, sp.y, 2)
    end
  end
  g.pop()
end

end
do  -- src/field/heli_crash.lua
-- ---------------------------------------------------------------------------
-- A Huey shot down, after the old Recon flash game (combat2 and the
-- hueyChopper clips):
--   Any VC within 1280 px of a Huey (flash: 800 x 1.6), not pinned and not
--   running, shoots at it (the door-gun scan, every 0.5 s, 30 % of the time).
--   A shot hits 20 % of the time (spark, metal ricochet); 1 % is a critical
--   hit: "A chopper has been critically damaged by ground fire!!!", damage
--   sound and the cockpit alarm. The second critical brings it down.
--   Going down: the rotor sound stops, the crash sound plays, and for 5 s it
--   carries on the way it was going, slowing down, spinning faster and faster
--   and dropping, trailing black smoke. Where it comes down: an explosion,
--   the wreck (the crashed Huey structure, spotted, with cover) and the
--   trees flattened round it; the camera goes to it. Rangers aboard are put
--   on the ground round it, pinned, each losing 0-99 health (the dead stay
--   dead). The flight is gone; another can be called.
--   K (in a mission): the Huey on the map goes down (for testing).
-- ---------------------------------------------------------------------------
HELI.FIRE_RANGE = 1280
HELI.HIT, HELI.CRIT, HELI.DOWN = 20, 1, 2
HELI.CRASH_T = 5
HELI.smoke = HELI.smoke or {}

-- the crash sounds carry: full volume near the screen, never below 40 %
-- (HELI.soundAt follows the game's stepScale, silent past ~1250 px)
function HELI.loudAt(name, x, y, vol)
  local src = rawget(_G, name)
  if not (src and src.clone) then log('Missing sound ' .. tostring(name)) return end
  local p = currentPlayer()
  local cx, cy = num(p and p.screenx, 0) + 640, num(p and p.screeny, 0) + 360
  local d = math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2)
  pcall(function()
    local c = src:clone()
    c:setVolume(clamp((vol or 1) * (1.25 - d / 4000), 0.4, 1))
    c:play()
  end)
end

-- one VC's shot at the Huey (from HELI.updateGuns' scan)
function HELI.groundFire(p, t, d2, aircraft)
  local craft=aircraft or HELI
  if not craft.active or craft.phase == 'crash' then return end
  if d2 > HELI.FIRE_RANGE * HELI.FIRE_RANGE or not t.vc or t.vc.mode == 'flee' or num(t.pinned, 0) ~= 0 then return end
  local rnd = love.math.random
  if rnd() >= 0.3 then return end
  t.flagged = math.max(num(t.flagged, 0), 15)
  t.rotation = math.atan2(craft.y - t.y, craft.x - t.x) - math.pi / 2
  local snd = type(t.weapon) == 'table' and t.weapon.sound
  if snd then HELI.soundAt(snd, t.x, t.y, 0.8) end
  local roll = rnd(1, 100)
  if roll <= HELI.HIT then
    local a, r = rnd() * math.pi * 2, rnd() * 40 * (craft.scale or 1)
    craft.sparks = craft.sparks or {}
    craft.sparks[#craft.sparks + 1] = { x = craft.x + math.cos(a) * r, y = craft.y + math.sin(a) * r, t = 0.25,
      img = 'spark' .. rnd(1, 3), rot = rnd() * math.pi * 2 }
    HELI.soundAt('metalHit' .. rnd(1, 6), craft.x, craft.y, 0.9)
  end
  if not aircraft and roll <= HELI.CRIT then HELI.critical(p) end
end

function HELI.critical(p)
  if not HELI.active or HELI.phase == 'crash' then return end
  HELI.damage = num(HELI.damage, 0) + 1
  R.topNote('A chopper has been critically damaged by ground fire!!!')
  HELI.loudAt('reconChopperDamage' .. love.math.random(1, 3), HELI.x, HELI.y, 1)
  HELI.loudAt('reconChopperAlarm', HELI.x, HELI.y, 0.8)
  if HELI.damage >= HELI.DOWN then HELI.goDown(p) end
end

-- the Huey goes down from where it is, the way it was going
function HELI.goDown(p, why)
  if not HELI.active or HELI.phase == 'crash' then return false end
  HELI.phase, HELI.crashT, HELI.spin = 'crash', 0, 0
  HELI.scale0 = HELI.scale or HELI.AIR
  HELI.cvx, HELI.cvy = num(HELI.vx, 0), num(HELI.vy, 0)
  HELI.smokeT = 0
  HELI.stopSound()
  HELI.loudAt('reconChopperAlarm', HELI.x, HELI.y, 0.8)
  HELI.loudAt('reconChopperCrash', HELI.x, HELI.y, 1)
  log('Huey going down' .. (why and (' (' .. why .. ')') or '') .. '.')
  return true
end

local function puff(x, y, big)
  local rnd = love.math.random
  HELI.smoke[#HELI.smoke + 1] = { x = x + rnd(-10, 10), y = y + rnd(-10, 10), t = 0, life = (big and 2.6 or 1.6) + rnd(),
    s = (big and 1.6 or 0.7) + rnd() * 0.5, rot = rnd() * math.pi * 2, vr = (rnd() - 0.5) * 1.5,
    vx = rnd(-14, 14), vy = rnd(-14, 14), img = 'blackSmokeBall' .. rnd(1, 3) }
end

function HELI.updateSmoke(dt)
  for i = #HELI.smoke, 1, -1 do
    local m = HELI.smoke[i]
    m.t = m.t + dt
    m.x, m.y, m.rot = m.x + m.vx * dt, m.y + m.vy * dt, m.rot + m.vr * dt
    if m.t >= m.life then table.remove(HELI.smoke, i) end
  end
end

function HELI.drawSmoke()
  if #HELI.smoke == 0 then return end
  local g = love.graphics
  g.push('all')
  for _, m in ipairs(HELI.smoke) do
    local i = rawget(_G, m.img)
    local k = m.t / m.life
    local s = m.s * (0.6 + k * 1.6)
    g.setColor(1, 1, 1, 0.75 * (1 - k))
    if type(i) == 'userdata' then
      g.draw(i, m.x, m.y, m.rot, s, s, i:getWidth() / 2, i:getHeight() / 2)
    else
      g.setColor(0.1, 0.1, 0.1, 0.5 * (1 - k))
      g.circle('fill', m.x, m.y, 20 * s)
    end
  end
  g.pop()
end

-- where it comes down
function HELI.impact(p)
  local rnd = love.math.random
  local x = clamp(HELI.x, 200, R.mapW - 200)
  local y = clamp(HELI.y, 200, R.mapH - 200)
  local aboard = HELI.troops or {}
  for _, t in ipairs(aboard) do t.x, t.y = -9000, -9000 end        -- (out of the blast)
  HELI.carried = nil
  local boom = rawget(_G, 'createExplosion')
  if type(boom) == 'function' then pcall(boom, 'tntExplosion', x, y) end
  HELI.loudAt('reconChopperExplo', x, y, 1)
  for _ = 1, 8 do puff(x, y, true) end
  for _, t in ipairs(aboard) do
    t.reconAboard,t.reconSeat=nil,nil
    t.selected = false
    t.x, t.y = x + rnd(-160, 160), y + rnd(-160, 160)
    t.targetx, t.targety = t.x, t.y
    if num(t.dead, 0) ~= 0 or num(t.health, 0) <= 0 then
      pcall(squad.MED.placeBody, p, t, t.x, t.y)
    else
      t.health = num(t.health, 0) - rnd(0, 99)
      if type(spawnBlood) == 'function' then pcall(spawnBlood, t) end
      if t.health <= 0 then
        if type(death) == 'function' then pcall(death, t) end
      else
        t.pinned, t.state, t.stateTimer = 1, 'pinned', 3
      end
    end
  end
  pcall(squad.STRUCT.addWreck, p, x, y, rnd() * math.pi * 2)
  -- the camera goes to it
  if p and ZOOM.clampCam then
    p.masterScreenx, p.masterScreeny = ZOOM.clampCam(x - 640, y - 360)
    p.screenx, p.screeny = p.masterScreenx, p.masterScreeny
    xmomentum, ymomentum = 0, 0
  end
  log(string.format('Huey down at %s (%d aboard).', sectorName(x, y), #aboard))
  HELI.troops, HELI.carried = {}, nil
  HELI.active, HELI.phase, HELI.damage, HELI.spin = false, nil, 0, 0
  HELI.dust, HELI.guns = {}, nil
  HELI.stopSound()
end

function HELI.crashUpdate(p, dt)
  if rawget(_G, 'pause') == 1 then return end
  dt = math.min(dt or 0, 0.05)
  HELI.crashT = HELI.crashT + dt
  local k = math.min(1, HELI.crashT / HELI.CRASH_T)
  -- on the way it was going, slowing down
  local f = 1 - 0.85 * k
  HELI.x, HELI.y = HELI.x + HELI.cvx * f * dt, HELI.y + HELI.cvy * f * dt
  -- spinning faster and faster, dropping
  HELI.spin = HELI.spin + (2.5 + 7 * k) * dt
  HELI.scale = HELI.scale0 + (HELI.GROUND * 0.9 - HELI.scale0) * k
  HELI.rotorT = HELI.rotorT + dt * (1 - 0.6 * k)
  HELI.smokeT = HELI.smokeT - dt
  if HELI.smokeT <= 0 then
    HELI.smokeT = 0.06
    puff(HELI.x, HELI.y)
  end
  HELI.carry()
  if HELI.crashT >= HELI.CRASH_T then HELI.impact(p) end
end

-- the flight update: the crash, else as before (its speed noted for a crash)
local baseUpdate = HELI.update
function HELI.update(p, dt)
  HELI.updateSmoke(math.min(dt or 0, 0.05))
  if HELI.active and HELI.phase == 'crash' then
    if HELI.pending and rawget(_G, 'pause') ~= 1 then
      HELI.pending.t = HELI.pending.t - math.min(dt or 0, 0.05)
    end
    return HELI.crashUpdate(p, dt)
  end
  local x0, y0 = HELI.x, HELI.y
  baseUpdate(p, dt)
  local step = math.min(dt or 0, 0.05)
  if HELI.active and x0 and step > 0 and rawget(_G, 'pause') ~= 1 then
    HELI.vx, HELI.vy = (HELI.x - x0) / step, (HELI.y - y0) / step
  end
end
end
local leave, requestLeave, start; do  -- src/core/session.lua
local MAP_TABLES = {
  'bgPatch', 'road', 'deco', 'buildings', 'placeables', 'lootables', 'rocks', 'forest',
  'leaves', 'mineField', 'losBlockers', 'groundType', 'xmasLights', 'neutrals',
  'deployedVehicles', 'fire', 'particles', 'topParticles', 'explosions', 'poppy',
}

-- Voices swapped for a silent sound while the Recon test runs:
--   squad idle chatter: idle, frenchIdle, sargeIdle
--   every enemy voice line (sounds/vo/axis): germ*, axisHurt, axisSwing,
--   huh, intelSpeak, ironCrossCall, plus the germanCharge shout
-- Only sound sources are swapped (an image with a similar name is left alone).
local CHATTER = {
  '^idle%d+$', '^frenchIdle%d+$', '^sargeIdle%d+$',
  '^germ%a*%d+$', '^axisHurt%d+$', '^axisSwing%d+$', '^huh%d+$', '^intelSpeak%d+$',
  '^ironCrossCall$', '^germanCharge$',
}

local function isSource(value)
  local ok, yes = pcall(function() return value:typeOf('Source') end)
  return ok and yes == true
end

local function silence()
  if not silentSource then
    silentSource = love.audio.newSource(love.sound.newSoundData(64, 22050, 16, 1), 'static')
  end
  return silentSource
end

function silenceChatter()
  if not session then return end
  session.sounds = session.sounds or {}
  local found = {}
  for name, value in pairs(_G) do
    if type(name) == 'string' and type(value) == 'userdata' then
      for _, pattern in ipairs(CHATTER) do
        if name:match(pattern) and isSource(value) then found[#found + 1] = name break end
      end
    end
  end
  local ok, quiet = pcall(silence)
  if not ok then log('Could not make a silent sound: ' .. tostring(quiet)) return end
  for _, name in ipairs(found) do
    if session.sounds[name] == nil then session.sounds[name] = rawget(_G, name) end
    -- enemy voices: silent, except from Recon infantry (his flash Recon lines)
    local prefix = name:match('^(%a+)%d*$')
    local vc = prefix and squad.VC and squad.VC.MAP[prefix] and squad.VC.voiceSource(prefix)
    rawset(_G, name, vc or quiet)
  end
end

function leave()
  pendingLeave = false
  if not session then return end
  local saved = session
  local survivors = 0
  -- the career: a patrol, its kills and radio calls (before the roster is updated)
  local report
  if saved.started then
    -- a body left behind, alive or dead, is MIA (and costs 25 % of the XP)
    local leftBehind = 0
    for _, pair in ipairs(saved.refs or {}) do
      local f = pair.field
      if saved.aborted then f.reconExtracted,f.reconEvacuated=nil,nil end
      if not f.reconExtracted and not f.reconEvacuated then f.reconLeftBehind = true leftBehind = leftBehind + 1 end
    end
    local extracted=false
    for _,pair in ipairs(saved.refs or {}) do
      local f=pair.field
      if f.reconExtracted and num(f.dead,0)==0 and num(f.health,1)>0 then extracted=true end
    end
    local ob = R.objective or { kind = 'recon', goal = 0 }
    local goalMet,bonusMet,coverage,obKills = squad.OPS.assess(player,ob,saved.refs)
    if saved.aborted then bonusMet=false end
    local success = extracted and goalMet
    -- hostiles spotted on the map, and those of them still alive
    local spotted, spottedAlive = 0, 0
    for _, t in ipairs(player.deployedTroops or {}) do
      if t.faction ~= 'allied' and t.reconSpotted then
        spotted = spotted + 1
        if num(t.dead, 0) == 0 and num(t.health, 1) > 0 then spottedAlive = spottedAlive + 1 end
      end
    end
    local discoveries = squad.SPOT.totals
    spotted = math.max(spotted, discoveries.spots)
    local career = squad.career(saved.profile)
    for k, v in pairs(discoveries) do career[k] = career[k] + v end
    local okX, xp = pcall(REPORT.xpFor, saved.profile,
      { kills = obKills, coverage = coverage, spotted = spotted, spottedAlive = spottedAlive, leftBehind = leftBehind,
        refs=saved.refs, cardXP=saved.cardXP, assets=R.mission and R.mission.assets,
        hvt = squad.HVT.done, photo=not saved.aborted and R.mission and R.mission.bestPhoto }, success)
    if not okX then log('XP error: ' .. tostring(xp)) xp = { total = 0, lines = {} } end
    -- every dead VC counts for the career, XP and heat (support kills too);
    -- a soldier's own kill count stays his own
    local okC, err = pcall(squad.addPatrol, saved.profile, obKills, num(RADIO.successes, 0), xp.total)
    if not okC then log('Career not updated: ' .. tostring(err)) end
    local awards=squad.RIB.finish(saved,success,coverage)
    local gained = xp
    xp.objective = { kind = ob.kind, goal = ob.goal, goalMet = goalMet, bonusMet = bonusMet,
      extracted = extracted, kills = obKills, coverage = coverage, card = success and bonusMet }
    -- intel: 1 a spotted hostile left alive, 1 per full 10% of coverage
    xp.intel = spottedAlive + math.floor(coverage / 10) + discoveries.intelRecovered
    saved.profile.reconIntel = num(saved.profile.reconIntel, 50) + xp.intel
    -- heat: +1 an enemy killed
    saved.profile.reconHeat = clamp(num(saved.profile.reconHeat, 0) + obKills, 0, 100)
    -- merit: +1 a successful mission, -1 a failed one; then the memos it may bring
    squad.MEMO.addMerit(saved.profile, success and 1 or -1)
    local kia = 0
    for _, pair in ipairs(saved.refs or {}) do
      local f = pair.field
      if num(f.dead, 0) ~= 0 or num(f.health, 1) <= 0 then kia = kia + 1 end
    end
    local okMm, errMm = pcall(squad.MEMO.afterMission, saved.profile, { success = success, bonusMet = bonusMet,
      kills = obKills, coverage = coverage, lost = kia, support = R.mission and num(R.mission.supportCalls, 0) or 0 })
    if not okMm then log('Memo error: ' .. tostring(errMm)) end
    local okR, r = pcall(REPORT.build, player, saved, gained)
    if okR then report = r report.newRibbons=awards report.tracksLeft=saved.tracksLeft else log('No mission report: ' .. tostring(r)) end
  end
  squad.overT = nil
  for _, pair in ipairs(saved.started and saved.refs or {}) do
    local ok, err = pcall(squad.writeBack, pair.field, pair.ref)
    if not ok then log('Could not update ' .. tostring(pair.ref.name) .. ': ' .. tostring(err)) end
    if num(pair.ref.dead, 0) == 0 then survivors = survivors + 1 end
  end
  -- mission successful (for now: someone extracted alive):
  -- a new mission name goes on the table map
  -- a flown mission (successful or failed) clears the table's board: new
  -- notes and missions are drawn
  if saved.started then
    for _,d in ipairs(saved.profile.reconRoster or {}) do squad.RIB.apply(saved.profile,d) end
    saved.profile.reconBoard = nil
  end
  squad.OPS.clear()
  R.selMission, R.objective = nil, nil
  -- a finished map takes a day off the calendar (everyone heals 10)
  if saved.started then pcall(squad.passDay, saved.profile) end
  squad.SPOT.reset()
  session = nil
  PERF.reset()
  FAST.reset()
  hudShifted = false
  R.mapOpen = false
  R.rivers = {}
  R.road = nil
  R.plan = nil
  JUNGLE.clear()
  HELI.active = false
  HELI.pending = nil
  RADIO.COBRA.reset()
  HELI.stopSound()
  ZOOM.reset()
  pcall(WEATHER.stop)
  RADIO.open, RADIO.logOpen = false, false
  RADIO.air=nil
  R.mainLZ = nil
  R.clockMin = nil
  squad.VC.reset()
  captured = {}
  player = saved.profile
  for _, entry in ipairs(saved.globals) do rawset(_G, entry.key, entry.original) end
  for name, source in pairs(saved.sounds or {}) do rawset(_G, name, source) end
  if saved.started then love.audio.stop() end
  R.mission = nil
  if report then REPORT.pending = report end      -- opens on the table (see love.update)
  log('Left the Recon test.')
end

function requestLeave()
  if not session or pendingLeave then return end
  session.confirmLeave=true
  session.leavePress=nil
  pause=1
end

function R.leaveChoice(x,y)
  if inRect(x,y,389,409,228,46) then return 'stay' end
  if inRect(x,y,663,409,228,46) then return 'leave' end
end

function R.leaveDecision(choice)
  if not session or not session.confirmLeave then return end
  session.confirmLeave,session.leavePress=nil,nil
  if choice=='leave' then
    session.aborted=true
    pendingLeave=true
  end
end

function R.leaveWarning(g)
  local hot=R.leaveChoice(love.mouse.getPosition())
  g.push('all')
  g.setColor(.02,.025,.015,.78) g.rectangle('fill',0,0,1280,720)
  g.setColor(.12,.145,.09,1) g.rectangle('fill',348,225,584,266)
  g.setLineWidth(2)
  g.setColor(.71,.66,.44,1) g.rectangle('line',353,230,574,256)
  g.setFont(font(25)) g.setColor(1,.84,.48,1)
  g.printf('END THIS MISSION?',370,255,540,'center')
  g.setFont(font(18)) g.setColor(.97,.94,.81,1)
  g.printf('Leaving now fails the mission. Every deployed Ranger will be listed as MIA and lost from your roster.',390,304,500,'center')
  g.printf(R.objective and R.objective.kind=='breach' and 'Stay and leave through the northern exit on foot.' or 'Stay and extract by helicopter to bring them home.',380,365,520,'center')
  for _,key in ipairs({'stay','leave'}) do
    local stay=key=='stay'
    local x=stay and 389 or 663
    if stay then g.setColor(.32,.4,.22,1) else g.setColor(.56,.16,.09,1) end
    g.rectangle('fill',x,409,228,46)
    g.setColor(1,.95,.81,1)
    if hot==key then g.rectangle('line',x,409,228,46) end
    g.printf(stay and 'Stay on patrol  [Esc]' or 'Leave Recon',x,421,228,'center')
  end
  g.pop()
end

function start()
  pendingStart = false
  local profile = currentPlayer()
  if session or not profile or profile.gameState == 0 then return end
  if type(newProfile) ~= 'function' then
    toast('Recon test is unavailable: the game has not finished loading.')
    return
  end

  local field = {}
  squad.SPOT.reset()
  session = { profile = profile, globals = {} }
  for key, value in pairs(layout) do
    session.globals[#session.globals + 1] = { key = key, original = rawget(_G, key) }
    rawset(_G, key, value)
  end
  for _, key in ipairs({ 'bg', 'buttons' }) do
    session.globals[#session.globals + 1] = { key = key, original = rawget(_G, key) }
  end

  player = field
  initializing = true
  local ok, err = pcall(function()
    newProfile()
    if type(updateProfile) == 'function' then updateProfile(player) end
  end)
  initializing = false
  if not ok or player ~= field or type(field.deployedTroops) ~= 'table' or #field.deployedTroops < 4 then
    leave()
    toast('Recon test could not start: ' .. tostring(err or 'squad initialization failed'))
    return
  end

  -- keep the player's own options
  for key, value in pairs(profile) do
    if type(key) == 'string' and key:match('^option_') then field[key] = value end
  end
  -- no tutorial tips on the field: the "right click and drag a portrait"
  -- line over the portraits and the tip bubbles
  field.option_textCues = 0
  field.dragTipTimer = 0
  field.tipCue = {}
  for _, key in ipairs({ 'scrollSpeed', 'fadeTimer', 'deadSelectable' }) do
    if profile[key] ~= nil then field[key] = profile[key] end
  end

  -- gameType 2: neither Campaign (0) nor Classic (1) victory/wave logic runs
  field.gameType, field.gameState, field.ui_gameStarted = 2, 0, 1
  field.reconTest = true
  field.gainz, field.dayz, field.gainStart = 2, 2, 2
  field.landed, field.beachFade, field.halfway = 1, -12, 1
  field.freePlane, field.fluff, field.subtype = 0, 0, 8
  field.bc = { { id = 0 }, { id = 0 }, { id = 0 } }
  field.highGroundX, field.highGroundY = -999, -999

  -- blank map
  for _, key in ipairs(MAP_TABLES) do
    if type(field[key]) == 'table' then field[key] = {} end
  end

  -- the mission's ground (planned when its map was opened; made now if not):
  -- map as tall as a vanilla map is long, 0-3 rivers, jungle
  local plan = JUNGLE.ensurePlan(num(field.endLine, 12600))
  local okRivers, rivers = pcall(placeRivers, field)
  if not okRivers then
    log('River placement failed: ' .. tostring(rivers))
    rivers = 0
  end
  local okRoad,roadError=pcall(R.roads.place,field)
  if not okRoad then log('Road placement failed '..tostring(roadError)) end
  local trees, ground = #JUNGLE.canopy, #JUNGLE.ground

  -- landing zone: picked on the mission map, else the nearest clearing to the middle
  local cx, cy = (plan.lz or {}).x, (plan.lz or {}).y
  if squad.OPS.foot() then
    cx,cy=squad.OPS.edge(false)
    squad.STRUCT.clearObjective(cx,cy,120)
  elseif not cx or not JUNGLE.lzClear(cx, cy) then cx, cy = JUNGLE.findLZ(R.mapW / 2, R.mapH / 2) end

  -- 4 allied soldiers in the middle of the map
  while #field.deployedTroops > 4 do table.remove(field.deployedTroops) end
  -- the test squad: the four soldiers picked in the squad folder; what they
  -- do (health, kills, XP, spots, comms, patrols) goes back to the roster
  -- when you leave
  session.refs = {}
  local deploy = squad.deployment(profile)   -- profile: player is already the field here
  for i, soldier in ipairs(field.deployedTroops) do
    local ref = deploy[i]
    if ref then
      squad.copyOnto(soldier, ref)
      if type(soldier.weapon) == 'table' then pcall(weaponCreator, soldier.weapon, squad.weaponTag(ref)) end
      local okKit, errKit = pcall(squad.equip, soldier, ref)
      if not okKit then log('Could not equip ' .. tostring(ref.name) .. ': ' .. tostring(errKit)) end
      session.refs[i] = { field = soldier, ref = ref }
    end
  end
  local offsets = { { -35, -40 }, { 35, -40 }, { -35, 40 }, { 35, 40 } }
  for i, soldier in ipairs(field.deployedTroops) do
    local o = offsets[i]
    soldier.x, soldier.y = cx + o[1], cy + o[2]
    soldier.targetx, soldier.targety = soldier.x, soldier.y
    soldier.morale = soldier.maxMorale or soldier.morale
    soldier.shortcut = i
    soldier.selected = false
  end

  -- the main LZ (dust off / medevac come here), the mission's radio signal and weather
  R.mainLZ = { x = cx, y = cy }
  if R.objective and R.objective.kind=='breach' then
    local x,y=squad.OPS.edge(true)
    squad.STRUCT.clearObjective(x,y,145)
    R.mainLZ={x=x,y=y}
  elseif squad.OPS.foot() then
    local x,y=JUNGLE.findLZ(cx,cy-550)
    R.mainLZ={x=x,y=y}
  end
  local intel = plan.intel or {}
  R.signalMod = ({ Poor = -10, Normal = 0, Good = 10 })[intel.signal or 'Normal'] or 0
  RADIO.reset()
  WEATHER.start(intel.weather)
  CLOCK.start(plan.hour or 7)
  CLOCK.takeSky(session)
  -- the squad in Vietnam greens for this mission
  for name, img in pairs(squad.GREEN) do
    session.globals[#session.globals + 1] = { key = name, original = rawget(_G, name) }
    rawset(_G, name, img)
  end
  local okP, errP = pcall(squad.AMMO.aliases, session)
  if not okP then log('Pistol poses not set up: ' .. tostring(errP)) end
  field.bcModNight = CLOCK.dark() >= 0.5 and 1 or 0

  -- the squad comes in by helicopter (they ride under it until it lands)
  local okHeli, errHeli=true,nil
  if squad.OPS.foot() then
    HELI.active,HELI.carried,HELI.troops,HELI.mission=false,nil,{},nil
  else okHeli,errHeli=pcall(HELI.start, field, { x = cx, y = cy }) end
  if not okHeli then log('Helicopter insertion failed: ' .. tostring(errHeli)) HELI.active = false end

  -- the map's structures (start unspotted), then the enemy infantry
  local okSt, errSt = pcall(squad.STRUCT.spawn, field, cx, cy)
  if not okSt then log('Structures not placed: ' .. tostring(errSt)) squad.STRUCT.live = {} end
  local okE, errE = pcall(squad.VC.populate, field, plan, cx, cy)
  if not okE then log('Enemy not placed: ' .. tostring(errE)) end
  -- the high value target hunt (clues, or the fixed target itself)
  local okH, errH = pcall(squad.HVT.spawn, field, cx, cy)
  if not okH then log('HVT not placed: ' .. tostring(errH)) end

  -- the after-action report's counters start now
  pcall(REPORT.begin, session.refs)
  if R.objective then squad.OPS.start(R.objective) end

  -- camera on the landing zone
  ZOOM.reset()
  local camX, camY = ZOOM.clampCam(cx - 640, cy - 360)
  field.masterScreenx, field.masterScreeny = camX, camY
  field.screenx, field.screeny = camX, camY

  local loaded, image = pcall(love.graphics.newImage, 'sprites/bg.png')
  if not loaded or not image then
    leave()
    toast('Recon test could not load the field background.')
    return
  end
  bg = image
  buttons = {}
  love.audio.stop()
  session.started = true
  squad.DECK.deploy(profile,field)
  playSound('bgSound')
  silenceChatter()
  -- Comms: count accepted radio calls (every one plays callAccepted)
  local accepted = rawget(_G, 'callAccepted')
  if accepted and session.sounds then
    session.sounds.callAccepted = accepted
    rawset(_G, 'callAccepted', {
      clone = function() pcall(squad.creditComms) return accepted:clone() end,
      play = function() pcall(squad.creditComms) return accepted:play() end,
    })
  end
  R.mapOpen = false
  captured = {}
  log(string.format('Recon test started: map %dx%d, squad of %d landing at sector %s, %d river(s), %d trees, %d rocks/ferns.',
    R.mapW, R.mapH, #field.deployedTroops, sectorName(cx, cy), rivers, trees, ground))
end

end
local reconScreenControl; do  -- src/world/camera.lua
-- ---------------------------------------------------------------------------
-- Camera with vertical scrolling (replaces screenControl during a session)
-- ---------------------------------------------------------------------------
function reconScreenControl(dt)
  local p = player
  local down = love.keyboard.isDown
  local typing = (changeName or 0) ~= 0
  if not typing then
    if down('right', 'd') then xmomentum = math.min(7, xmomentum + 0.3) end
    if down('left', 'a') then xmomentum = math.max(-7, xmomentum - 0.3) end
    if down('down', 's') then ymomentum = math.min(7, ymomentum + 0.3) end
    if down('up', 'w') then ymomentum = math.max(-7, ymomentum - 0.3) end
  end
  -- same friction as vanilla
  if xmomentum > 0 then
    xmomentum = xmomentum - 0.05
    if xmomentum < 0.05 then xmomentum = 0 end
  elseif xmomentum < 0 then
    xmomentum = xmomentum + 0.05
    if xmomentum > -0.05 then xmomentum = 0 end
  end
  if ymomentum > 0 then
    ymomentum = ymomentum - 0.05
    if ymomentum < 0.05 then ymomentum = 0 end
  elseif ymomentum < 0 then
    ymomentum = ymomentum + 0.05
    if ymomentum > -0.05 then ymomentum = 0 end
  end
  local speed = dt * num(p.scrollSpeed, 60) / ZOOM.z   -- the same speed on screen at any zoom
  p.masterScreenx, p.masterScreeny = ZOOM.clampCam(num(p.masterScreenx, 0) + xmomentum * speed,
    num(p.masterScreeny, 0) + ymomentum * speed)
  p.screenx = p.masterScreenx
  p.screeny = p.masterScreeny
end

-- Double-tapping a soldier's number centres the camera on him. The number is
-- his place in the portrait line (the game's own shortcut for that key).
R.DOUBLE_TAP = 0.35

function R.centreOnSoldier(n)
  local p = currentPlayer()
  if not p or type(p.deployedTroops) ~= 'table' then return end
  local pick, nth, count = nil, nil, 0
  for _, dude in ipairs(p.deployedTroops) do
    if dude.faction == 'allied' and dude.playerControlled == 1 and num(dude.dead, 0) == 0 then
      count = count + 1
      if dude.shortcut == n and not pick then pick = dude end
      if count == n then nth = dude end
    end
  end
  pick = pick or nth
  if not pick then return end
  p.masterScreenx, p.masterScreeny = ZOOM.clampCam(pick.x - 640, pick.y - 360)
  p.screenx, p.screeny = p.masterScreenx, p.masterScreeny
  xmomentum, ymomentum = 0, 0
end

end
local inkFont, outlinedText, drawMap; do  -- src/world/sector_map.lua
-- ---------------------------------------------------------------------------
-- Sector map (M)
-- ---------------------------------------------------------------------------

-- Structures shown as letters. Keys are object names with trailing digits
-- removed (bunker2 -> bunker). Anything in player.buildings that is not
-- listed still shows, with two letters made from its name.
local STRUCTURES = {
  -- trenches and field works (player.deco)
  trench = { 'T', 'Trench' },
  superTrench = { 'T', 'Trench' },
  improvisedTrench = { 'T', 'Improvised Trench' },
  defensivePosition = { 'DP', 'Defensive Position' },
  antiTankDitch = { 'AT', 'Anti-Tank Ditch' },
  tobruk = { 'TB', 'Tobruk' },
  mortarPit = { 'MP', 'Mortar Pit' },
  ditch = { 'D', 'Ditch' },
  bridge = { 'BR', 'Bridge' },
  -- buildings (player.buildings)
  bunker = { 'B', 'Bunker' },
  bunker2a = { 'B', 'Concrete Bunker' },
  pillBox = { 'PB', 'Pillbox' },
  tent = { 'TN', 'Tent' },
  smallHouse = { 'H', 'Small House' },
  tinyHouse = { 'H', 'Tiny House' },
  bigHouse = { 'H', 'Big House' },
  farmHouse = { 'H', 'Farmhouse' },
  germanBuilding = { 'H', 'Building' },
  mediumGermanBuilding = { 'H', 'Building' },
  manor = { 'M', 'Manor' },
  church = { 'CH', 'Church' },
  barn = { 'BN', 'Barn' },
  cityBlock = { 'CB', 'City Block' },
  mausoleum = { 'MS', 'Mausoleum' },
  brestFort = { 'F', 'Fort' },
  brestGun = { 'G', 'Gun Emplacement' },
  antena = { 'AN', 'Antenna' },
  workshop = { 'WS', 'Workshop' },
  telephonePost = { 'TP', 'Telephone Post' },
  glider = { 'GL', 'Glider' },
  boxCar = { 'BC', 'Box Car' },
  camNet = { 'CN', 'Camouflage Net' },
  -- placed defences (player.placeables)
  sandBags = { 'SB', 'Sandbags' },
  barbWire = { 'W', 'Barbed Wire' },
  entanglement = { 'W', 'Wire Entanglement' },
  coil = { 'W', 'Wire Coil' },
  dragonTooth = { 'DT', "Dragon's Teeth" },
  obstacle = { 'OB', 'Obstacle' },
  barricade = { 'BA', 'Barricade' },
  cartBarricade = { 'BA', 'Cart Barricade' },
  palisade = { 'PA', 'Palisade' },
  brestWall = { 'WL', 'Wall' },
  achWall = { 'WL', 'Wall' },
  barrelWall = { 'WL', 'Barrel Wall' },
  supplyDepot = { 'SD', 'Supply Depot' },
  radarBase = { 'R', 'Radar' },
  cannon = { 'C', 'Cannon' },
  trainArmored = { 'TR', 'Armored Train' },
  observationKitDeployed = { 'OP', 'Observation Post' },
  alarmKitDeployed = { 'AL', 'Alarm' },
  ambushSite = { 'AS', 'Ambush Site' },
  fence = { 'FN', 'Fence' },
}

-- Placeables / deco that count as vegetation (green dots).
local VEGETATION = {
  plant = true, achBush = true, hayStack = true, hayBale = true, hogBale = true,
  deadTree = true, bigWaterPlant = true,
}

local function baseName(name)
  if type(name) ~= 'string' then return '' end
  local stripped = name:gsub('%d+$', '')
  return stripped
end

local function prettyName(name)
  local s = baseName(name):gsub('(%l)(%u)', '%1 %2')
  return (s:gsub('^%l', string.upper))
end

local function structureInfo(name, fallback)
  local info = STRUCTURES[name] or STRUCTURES[baseName(name)]
  if info then return info[1], info[2] end
  if fallback then
    local pretty = prettyName(name)
    local abbr = pretty:gsub('[^%a]', ''):sub(1, 2):upper()
    if abbr == '' then abbr = '?' end
    return abbr, pretty
  end
  return nil
end

function inkFont(size)
  local key = 'ink' .. size
  if not fonts[key] then
    local ok, f = pcall(love.graphics.newFont, 'fonts/impact.ttf', size)
    if not ok or not f then f = love.graphics.newFont(size) end
    f:setFilter('nearest', 'nearest')
    fonts[key] = f
  end
  return fonts[key]
end

-- The paper sheet: generated once, at 1/PX resolution, from noise. Jungle
-- greens with white clearings inside the grid (kept plain: the
-- dots are the real information), cream paper with folds around it.
local function buildSheet()
  local tw, th = MAP.pw / PX, MAP.ph / PX
  local gx0, gy0, gs = MAP.ml / PX, MAP.mt / PX, MAP.size / PX
  local cell = gs / SECTORS
  local km = cell / 4
  local rng = love.math.newRandomGenerator(6433)
  local ox, oy = rng:random() * 100, rng:random() * 100
  local foldX, foldY = math.floor(tw / 2), math.floor(th / 2)
  local noise = love.math.noise
  local data = love.image.newImageData(tw, th)
  data:mapPixel(function(x, y)
    local r, g, b
    local lx, ly = x - gx0, y - gy0
    if lx >= 0 and lx <= gs and ly >= 0 and ly <= gs then
      local n = noise(ox + lx * 0.05, oy + ly * 0.05) * 0.7 + noise(ox + 50 + lx * 0.14, oy + 50 + ly * 0.14) * 0.3
      if n > 0.70 then r, g, b = 0.93, 0.93, 0.85          -- clearing
      elseif n > 0.58 then r, g, b = 0.78, 0.90, 0.68      -- light growth
      elseif n > 0.36 then r, g, b = 0.62, 0.83, 0.55      -- jungle
      else r, g, b = 0.50, 0.75, 0.47 end                  -- dense jungle
      if lx % km == 0 or ly % km == 0 then r, g, b = r * 0.84, g * 0.84, b * 0.84 end
      if lx % cell == 0 or ly % cell == 0 then r, g, b = INK[1], INK[2], INK[3] end
    else
      local shade = 0.90 + (noise(ox + 200 + x * 0.35, oy + 200 + y * 0.35) - 0.5) * 0.06
      r, g, b = shade, shade * 0.975, shade * 0.86
      if x == 0 or y == 0 or x == tw - 1 or y == th - 1 then r, g, b = r * 0.78, g * 0.78, b * 0.78 end
    end
    if x == foldX or y == foldY then
      r, g, b = r * 0.88, g * 0.88, b * 0.88
    elseif x == foldX + 1 or y == foldY + 1 then
      r, g, b = math.min(1, r * 1.05), math.min(1, g * 1.05), math.min(1, b * 1.05)
    end
    return r, g, b, 1
  end)
  local image = love.graphics.newImage(data)
  image:setFilter('nearest', 'nearest')
  return image
end

local function toMap(x, y)
  return MAP.gx + (x / R.mapW) * MAP.size, MAP.gy + (y / R.mapH) * MAP.size
end

local function onGrid(x, y)
  return type(x) == 'number' and type(y) == 'number'
    and x >= 0 and x <= R.mapW and y >= 0 and y <= R.mapH
end

local function collectMapObjects(p)
  local green, structures = {}, {}
  local function addStructure(obj, abbr, full)
    local mx, my = toMap(obj.x, obj.y)
    structures[#structures + 1] = { x = math.floor(mx), y = math.floor(my), abbr = abbr, full = full }
  end
  for _, b in ipairs(p.buildings or {}) do
    if onGrid(b.x, b.y) then addStructure(b, structureInfo(b.name, true)) end
  end
  for _, d in ipairs(p.deco or {}) do
    if onGrid(d.x, d.y) then
      local abbr, full = structureInfo(d.name, false)
      if abbr then
        addStructure(d, abbr, full)
      elseif VEGETATION[baseName(d.name)] then
        green[#green + 1] = d
      end
    end
  end
  for _, pl in ipairs(p.placeables or {}) do
    if pl and onGrid(pl.x, pl.y) then
      local abbr, full = structureInfo(pl.name, false)
      if abbr then
        addStructure(pl, abbr, full)
      elseif VEGETATION[baseName(pl.name)] or pl.losBlocker == 1 then
        green[#green + 1] = pl
      end
    end
  end
  for _, t in ipairs(p.forest or {}) do
    if onGrid(t.x, t.y) then green[#green + 1] = t end
  end
  local truck=squad.BTR.visible()
  if truck and onGrid(truck.x,truck.y) then addStructure(truck,truck.zil and 'ZIL' or 'BTR',truck.name) end
  local okHm, hl = pcall(function() return squad.HVT.mapList() end)
  for _, s in ipairs(okHm and hl or {}) do
    if onGrid(s.x, s.y) then addStructure(s, s.abbr, s.full) end
  end
  local okSt, list = pcall(function() return squad.STRUCT.mapList() end)
  for _, s in ipairs(okSt and list or {}) do
    if onGrid(s.x, s.y) then addStructure(s, s.abbr, s.full) end
  end
  for _, t in ipairs(JUNGLE.mapPoints or {}) do green[#green + 1] = t end
  for _, l in ipairs(p.losBlockers or {}) do
    if onGrid(l.x, l.y) then green[#green + 1] = l end
  end
  return green, structures
end

function outlinedText(g, text, x, y, w, align, r, gg, b, a)
  g.setColor(0, 0, 0, a)
  g.printf(text, x - 1, y, w, align)
  g.printf(text, x + 1, y, w, align)
  g.printf(text, x, y - 1, w, align)
  g.printf(text, x, y + 1, w, align)
  g.setColor(r, gg, b, a)
  g.printf(text, x, y, w, align)
end

-- a pixel "dot": a square with a 1px black rim, snapped to whole pixels
local function marker(g, mx, my, half, r, gg, b)
  mx, my = math.floor(mx), math.floor(my)
  g.setColor(0, 0, 0, 1)
  g.rectangle('fill', mx - half - 1, my - half - 1, half * 2 + 2, half * 2 + 2)
  g.setColor(r, gg, b, 1)
  g.rectangle('fill', mx - half, my - half, half * 2, half * 2)
end

function drawMap(g, p, preview)
  local gx, gy, size = MAP.gx, MAP.gy, MAP.size
  local cell = size / SECTORS

  if not sheetImage then
    local ok, img = pcall(buildSheet)
    if ok then sheetImage = img else log('Map sheet failed: ' .. tostring(img)) sheetImage = false end
  end

  -- drop shadow + sheet
  g.setColor(0, 0, 0, 0.45)
  g.rectangle('fill', MAP.px + 8, MAP.py + 8, MAP.pw, MAP.ph)
  g.setColor(1, 1, 1, 1)
  if sheetImage then
    g.draw(sheetImage, MAP.px, MAP.py, 0, PX, PX)
  else
    g.setColor(0.90, 0.88, 0.78, 1)
    g.rectangle('fill', MAP.px, MAP.py, MAP.pw, MAP.ph)
  end

  -- sheet header, like the margin of a 1:50,000 sheet
  g.setFont(inkFont(14))
  g.setColor(INK[1], INK[2], INK[3], 1)
  g.print('VIETNAM 1:50,000', MAP.px + 12, MAP.py + 10)
  -- the mission clock (military time; the insertion hour on the insertion map)
  local clockM = (not preview and R.clockMin) or ((R.plan and R.plan.hour or 7) * 60)
  g.setFont(inkFont(18))
  g.printf(CLOCK.text(clockM) .. (preview and ' INSERT' or ' HRS'), MAP.px, MAP.py + 7, MAP.pw - 12, 'right')
  local opName = session and session.profile and session.profile.reconMission or (R.selMission and R.selMission.name)
  g.printf(opName and ('OP. ' .. string.upper(tostring(opName))) or 'RECON', MAP.px + 120, MAP.py + 7, MAP.pw - 240, 'center')
  g.rectangle('fill', MAP.px + 12, MAP.py + 30, MAP.pw - 24, 2)
  -- blood and dirt from the squad's wounds (more every 50 damage)
  if not preview then pcall(REPORT.drawStains, g) end

  -- sector labels
  g.setFont(inkFont(20))
  g.setColor(INK_GREEN[1], INK_GREEN[2], INK_GREEN[3], 1)
  for i = 1, SECTORS do
    g.printf(tostring(i), gx + (i - 1) * cell, gy - 28, cell, 'center')
    g.printf(ROW_NAMES[i], MAP.px, gy + (i - 1) * cell + cell / 2 - 12, MAP.ml, 'center')
  end

  g.setScissor(gx, gy, size, size)
  local green, structures = collectMapObjects(p)

  -- rivers: blue pixel lines (the printed sector lines stay on top)
  local cellT = (MAP.size / PX) / SECTORS
  g.setColor(0.24, 0.45, 0.80, 1)
  for _, river in ipairs(R.rivers or {}) do
    for _, t in ipairs(river.texels) do
      if t[1] % cellT ~= 0 and t[2] % cellT ~= 0 then
        g.rectangle('fill', gx + t[1] * PX, gy + t[2] * PX, PX, PX)
      end
    end
  end

  -- trees, vegetation, other line of sight blockers
  g.setColor(0.05, 0.26, 0.06, 1)
  for _, o in ipairs(green) do
    local mx, my = toMap(o.x, o.y)
    g.rectangle('fill', math.floor(mx) - 2, math.floor(my) - 2, 4, 4)
  end

  if R.road then
    g.setColor(.48,.29,.13,1)
    for _,t in ipairs(R.road.texels) do
      if t[1]%cellT~=0 and t[2]%cellT~=0 then
        g.rectangle('fill',gx+t[1]*PX,gy+t[2]*PX,PX,PX)
      end
    end
  end

  -- camera view
  if not preview then
    local vx0, vy0, vx1, vy1 = ZOOM.view({ screenx = p.masterScreenx, screeny = p.masterScreeny })
    local vx, vy = toMap(vx0, vy0)
    g.setColor(INK[1], INK[2], INK[3], 0.85)
    g.rectangle('line', math.floor(vx) + 0.5, math.floor(vy) + 0.5,
      math.floor((vx1 - vx0) / R.mapW * size), math.floor((vy1 - vy0) / R.mapH * size))
  end

  -- structures: letters on paper chits
  local chitFont = inkFont(12)
  g.setFont(chitFont)
  for _, s in ipairs(structures) do
    local w = chitFont:getWidth(s.abbr) + 6
    local h = chitFont:getHeight() + 2
    local x0, y0 = math.floor(s.x - w / 2), math.floor(s.y - h / 2)
    g.setColor(INK[1], INK[2], INK[3], 1)
    g.rectangle('fill', x0 - 1, y0 - 1, w + 2, h + 2)
    g.setColor(0.94, 0.92, 0.82, 1)
    g.rectangle('fill', x0, y0, w, h)
    g.setColor(INK[1], INK[2], INK[3], 1)
    g.printf(s.abbr, x0, y0 + 1, w, 'center')
  end

  if preview and squad.OPS.foot() then
    local sx,sy=toMap(squad.OPS.edge(false))
    g.push('all')
    g.setColor(.12,.25,.08,1) g.setFont(inkFont(12))
    g.circle('fill',sx,sy,4)
    g.print('START',sx-17,sy-20)
    g.pop()
  end
  -- the main LZ (insertion; dust off and medevac come here)
  if not preview and R.mainLZ and onGrid(R.mainLZ.x, R.mainLZ.y) then
    local lx, ly = toMap(R.mainLZ.x, R.mainLZ.y)
    local rr = math.max(5, R.LZR / R.mapW * size)
    g.setColor(INK[1], INK[2], INK[3], 0.9)
    g.setLineWidth(2)
    g.circle('line', lx, ly, rr)
    g.setLineWidth(1)
    g.setFont(inkFont(11))
    g.print(R.objective and R.objective.kind=='breach' and 'EXIT' or 'LZ', lx + rr + 2, ly - 7)
  end

  -- the helicopter, while it is on the map
  if not preview and HELI.active then
    local body = rawget(_G, 'reconHuey_body')
    local hx, hy = toMap(HELI.x, HELI.y)
    if type(body) == 'userdata' and onGrid(HELI.x, HELI.y) then
      local s = 26 / body:getHeight()
      g.setColor(0, 0, 0, 0.35)
      g.draw(body, hx + 2, hy + 2, HELI.heading - math.pi / 2, s, s, HELI.HUB[1] / 2, HELI.HUB[2] / 2)
      g.setColor(1, 1, 1, 1)
      g.draw(body, hx, hy, HELI.heading - math.pi / 2, s, s, HELI.HUB[1] / 2, HELI.HUB[2] / 2)
    end
  end

  -- spotted booby traps: small red dots
  if not preview then
    g.setColor(0.78, 0.08, 0.05, 1)
    squad.SPOT.drawMap(g, onGrid, toMap)
    g.setColor(0.78, 0.08, 0.05, 1)
    for _, tr in ipairs(R.traps or {}) do
      if tr.spotted and onGrid(tr.x, tr.y) then
        local tx, ty = toMap(tr.x, tr.y)
        g.circle('fill', math.floor(tx) + 0.5, math.floor(ty) + 0.5, 2)
      end
    end
  end
  -- hostile troops (spotted only), then the squad on top
  for _, dude in ipairs(p.deployedTroops or {}) do
    if num(dude.dead, 0) == 0 and dude.faction ~= 'allied' and num(dude.flagged, 0) > 0 and onGrid(dude.x, dude.y) then
      local mx, my = toMap(dude.x, dude.y)
      marker(g, mx, my, 3, 0.86, 0.12, 0.10)
    end
  end
  for _, dude in ipairs(p.deployedTroops or {}) do
    if num(dude.dead, 0) == 0 and dude.faction == 'allied' and onGrid(dude.x, dude.y) then
      local mx, my = toMap(dude.x, dude.y)
      if dude.reconRelief or dude.reconGuide then marker(g,mx,my,4,.08,.65,.82)
      else marker(g, mx, my, 3, 0.20, 0.42, 0.95) end
    end
  end
  g.setScissor()

  -- bottom margin: no legend (the marks speak for themselves)
  g.setFont(inkFont(14))
  local ly = gy + size + 16
  g.setColor(INK[1], INK[2], INK[3], 1)
  if preview then
    g.printf(squad.OPS.foot() and 'CLICK MAP TO ENTER ON FOOT' or 'CLICK A CLEARING TO LAND', MAP.px, ly, MAP.pw - 16, 'right')
    return
  end
  g.printf('M: CLOSE', MAP.px, ly, MAP.pw - 16, 'right')

  -- full name of the structure under the mouse
  local mx, my = love.mouse.getPosition()
  if inRect(mx, my, gx, gy, size, size) then
    local best, bestD = nil, 100
    for _, s in ipairs(structures) do
      local d = (s.x - mx) ^ 2 + (s.y - my) ^ 2
      if d < bestD then best, bestD = s, d end
    end
    if best then
      local f = inkFont(14)
      g.setFont(f)
      local tw = f:getWidth(best.full) + 12
      local tx = clamp(mx + 14, 0, 1280 - tw)
      g.setColor(INK[1], INK[2], INK[3], 1)
      g.rectangle('fill', tx - 2, my - 24, tw + 4, 24)
      g.setColor(0.94, 0.92, 0.82, 1)
      g.rectangle('fill', tx, my - 22, tw, 20)
      g.setColor(INK[1], INK[2], INK[3], 1)
      g.print(best.full, tx + 6, my - 21)
    end
  end
end


end
do  -- src/field/radio.lua
-- ---------------------------------------------------------------------------
-- Radio (R in the field), as in the old Recon flash game: assets/sprites/
-- reconRadio_* (the flash radio's panel, switches, channel icons, battery
-- light, log sheet and channel lists). Needs a radio on a living soldier,
-- or a living soldier next to the body of one who carried it.
--   light (top left) ...... battery: green 50-100 %, yellow 25-49, red 0-24;
--                           mouse over for the %; -1 % a call (-2 on high)
--   log (below CH) ....... the whole conversation on a sheet of paper
--   left switch ........... power: normal / high (+10 % to get through, 2 % a call)
--   right switch .......... off / on / retransmit (automatic relay)
--   knobs (by the middle) . channel left / right (TOC, Hueys, Spectre, Bird
--                           dog, Fast air)
-- A call gets through 50 % of the time, +/-10 for the mission's radio
-- signal, +5 % per level of Comms (the best living radio carrier), +10 on
-- high power.
-- ---------------------------------------------------------------------------
RADIO.S = 1.5                                  -- right side of the screen (the M map is on the left)
RADIO.W, RADIO.H = 324, 119
RADIO.X, RADIO.Y = 1280 - math.ceil(RADIO.W * RADIO.S) - 16, 10
RADIO.channels = {
  { name = 'TOC', icon = 'reconRadio_chan1', head = 'reconRadio_tocHead', options = {
    { img = 'reconRadio_tocCheck', text = 'Radio check', call = 'check' },
    { text = 'Send SITREP', call = 'sitrep' },
    { img = 'reconRadio_tocContact', text = 'Send contact report', call = 'contact' } } },
  { name = 'Hueys', icon = 'reconRadio_chan2', head = 'reconRadio_hueyHead', options = {
    { img = 'reconRadio_hueyDust', text = 'Request a dust off at the main LZ', call = 'dustoff' },
    { img = 'reconRadio_hueyMedevac', text = 'Request a medevac at the main LZ', call = 'medevac' } } },
  -- AC-130 Spectre: its list is made from text (no flash art), see RADIO.opts
  { name = 'Spectre', icon = 'reconRadio_chan3', spectre = true, options = {} },
  { name = 'Bird dog', icon = 'reconRadio_chanBirdDog', bird = true, options = {
    { text = 'Initiate low flyover', call = 'birddog' } } },
  { name='Fast air',icon='reconRadio_chan3',fast=true,options={
    {text='500 lb Mk 82 bomb drop',call='mk82',label='Mk 82'},
    {text='20mm cannon strafe',call='cannon',label='20mm cannon'},
    {text='Napalm',call='napalm',label='Napalm'}
  }},
  {name='Cobra',cobra=true,icon='reconRadio_chan3',options={
    {text='Request gunship support',call='cobra'}
  }},
}
RADIO.MODES = { 'Off', 'On', 'Retransmit' }

function RADIO.reset()
  RADIO.open, RADIO.logOpen = false, false
  RADIO.COBRA.reset()
  RADIO.cooldowns={}
  RADIO.rtxDrain=0
  RADIO.battery = 100
  RADIO.power = 'normal'
  RADIO.mode = 1
  RADIO.channel = 1
  RADIO.lines = {}
  RADIO.logCache, RADIO.logFirst = nil, nil
  RADIO.busy, RADIO.popup, RADIO.press = nil, nil, nil
  RADIO.successes = 0
  RADIO.air=nil
  RADIO.bird=nil
  RADIO.sp, RADIO.strike = {}, nil
  RADIO.t0 = love.timer.getTime()
end

-- ---- channel lists made from text (Spectre) -------------------------------
-- Draw from the font every frame. Offscreen canvases can lose their contents
-- on display changes, leaving invisible but clickable radio options.
local function heading(ch)
  if ch.spectre then
    local sp = RADIO.sp or {}
    if sp.stage == 'letter' then return 'SPECTRE - GRID LETTER' end
    if sp.stage == 'number' then return 'SPECTRE - GRID ' .. tostring(sp.letter) .. '?' end
  end
  return string.upper(ch.name)
end

local function rowText(o)
  return '- ' .. string.upper(o.text or '')
end

-- the Spectre list: designate (a letter, then a number: two calls), request
function RADIO.canSecondary()
  return session and session.profile and squad.MEMO.playerRank(session.profile)>=4
end
function RADIO.opts(ch)
  if ch.name=='Hueys' and RADIO.canSecondary() then
    return {ch.options[1],ch.options[2],{text='Extract at secondary LZ',call='secondary'}}
  end
  if ch.name=='TOC' and squad.OPS and squad.OPS.main then
    local k=squad.OPS.main.kind
    if k=='relay' or k=='screen' then
      return {ch.options[1],ch.options[2],ch.options[3],k=='relay' and {text='Test RTX',call='testRTX'} or {text='Answer Query',call='query'}}
    end
  end
  if not ch.spectre then return ch.options end
  local sp = RADIO.sp or {}
  local list = {}
  if sp.stage == 'letter' then
    for i = 1, SECTORS do
      list[#list + 1] = { text = 'Letter ' .. ROW_NAMES[i], call = 'gridLetter', value = ROW_NAMES[i] }
    end
    list[#list + 1] = { text = 'Cancel', menu = 'cancel' }
  elseif sp.stage == 'number' then
    for i = 1, SECTORS do list[#list + 1] = { text = 'Number ' .. i, call = 'gridNumber', value = tostring(i) } end
    list[#list + 1] = { text = 'Cancel', menu = 'cancel' }
  else
    list[1] = { text = 'Designate coordinates' .. (sp.coords and (' (' .. sp.coords .. ')') or ''), menu = 'designate' }
    list[2] = { text = 'Request support', call = 'spectre' }
  end
  return list
end

function RADIO.menu(what)
  RADIO.sp = RADIO.sp or {}
  if what == 'designate' then
    RADIO.sp = { stage = 'letter' }               -- the old grid is dropped
  else
    RADIO.sp.stage, RADIO.sp.letter = nil, nil
  end
  playSound('weaponInspect' .. love.math.random(1, 5))
end

function RADIO.pick(list) return list[love.math.random(1, #list)] end

-- living squad members in a grid square
function RADIO.inGrid(p, grid)
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.faction == 'allied' and num(s.playerControlled, 0) == 1 and num(s.dead, 0) == 0
      and type(s.x) == 'number' and not s.reconAboard and sectorName(s.x, s.y) == grid then return true end
  end
  return false
end

RADIO.SPECTRE_CALL = {
  'Spectre, this is Recon, requesting fire mission on grid %s, over.',
  'Spectre, Recon. Hostiles in grid %s, light it up, over.',
  'Spectre, Recon, we need you on grid %s. Bring the rain, over.',
  'Spectre, Recon, fire mission, grid %s, all you have, over.',
}
RADIO.SPECTRE_URGENT = {
  'WE ARE IN THE SHIT HERE, REQUESTING IMMEDIATE SPECTRE BOMBARDMENT ON %s, DANGER CLOSE!!!',
  "THEY'RE EVERYWHERE, HIT EM WITH EVERYTHING YOU GOT, GRID %s, DANGER CLOSE!!!",
  "SPECTRE, SPECTRE, WE'RE BEING OVERRUN IN %s! DROP IT ON OUR HEADS, DANGER CLOSE!!!",
  'FIRE MISSION %s, DANGER CLOSE, DANGER CLOSE! WE CAN SEE THEIR FACES, HURRY!!!',
}
RADIO.SPECTRE_ANSWER = {
  'Spectre: Roger Recon, rounds on %s in %d seconds, keep your heads down, out.',
  'Spectre: Copy fire mission %s. Time on target %d seconds, out.',
  'Spectre: Inbound, %d seconds to %s. Enjoy the show, out.',
  'Spectre: Good copy, %s. We are rolling in, %d seconds, out.',
}
RADIO.SPECTRE_ANSWER_URGENT = {
  'Spectre: Copy DANGER CLOSE on %s! Get as low as you can, rounds in %d seconds!',
  'Spectre: Roger, danger close %s, God help you down there. %d seconds!',
  'Spectre: We see your position, Recon! Hug the dirt, %s in %d seconds!',
}

function RADIO.spectreCall(p, opt)
  local sp = RADIO.sp or {}
  if opt.call == 'gridLetter' then
    return string.format(RADIO.pick({
      'Spectre, Recon. Grid letter %s, over.',
      'Spectre, this is Recon, designating, letter %s, how copy, over.',
      'Spectre, Recon, first coordinate %s, I say again %s, over.',
    }), opt.value, opt.value)
  elseif opt.call == 'gridNumber' then
    return string.format(RADIO.pick({
      'Spectre, Recon. Number %s, over.',
      'Spectre, Recon, second coordinate %s, over.',
      'Spectre, this is Recon, number %s, I say again %s, over.',
    }), opt.value, opt.value)
  end
  if not sp.coords then return 'Spectre, this is Recon, requesting fire support, over.' end
  if RADIO.inGrid(p, sp.coords) then return string.format(RADIO.pick(RADIO.SPECTRE_URGENT), sp.coords) end
  return string.format(RADIO.pick(RADIO.SPECTRE_CALL), sp.coords)
end

-- a call on the Spectre channel got through (or not)
function RADIO.spectreResolve(p, b)
  local sp = RADIO.sp or {}
  RADIO.sp = sp
  local c = b.opt.call
  if not b.ok then
    if c == 'gridLetter' or c == 'gridNumber' then
      sp.stage, sp.letter = nil, nil
      return ' (coordinates not received: designate them again)'
    end
    return ''
  end
  if c == 'gridLetter' then
    sp.letter, sp.stage = b.opt.value, 'number'
    RADIO.answer(string.format(RADIO.pick({
      'Spectre: Recon, copy letter %s. Send the number, over.',
      'Spectre: Good copy on %s, go ahead with the number, over.',
    }), b.opt.value))
  elseif c == 'gridNumber' then
    sp.coords, sp.stage, sp.letter = tostring(sp.letter) .. b.opt.value, nil, nil
    RADIO.answer(string.format(RADIO.pick({
      'Spectre: Recon, grid %s locked in. Call it when you are ready, out.',
      'Spectre: Copy grid %s. Standing by, out.',
      'Spectre: %s, roger. Guns are hot, waiting on you, out.',
    }), sp.coords))
  elseif c == 'spectre' then
    if RADIO.strike then
      RADIO.answer('Spectre: Negative Recon, we are still working the last grid, out.')
      return
    end
    local delay = love.math.random(5, 10)
    local danger = RADIO.inGrid(p, sp.coords)
    local col = tonumber(sp.coords:sub(2)) or 1
    local row = 1
    for i = 1, SECTORS do if ROW_NAMES[i] == sp.coords:sub(1, 1) then row = i end end
    local size = R.mapW / SECTORS
    if R.mission then R.mission.supportCalls = num(R.mission.supportCalls, 0) + 1 end   -- (memos: overuse of support)
    RADIO.strike = { t = delay, rounds = 90, acc = 0, x0 = (col - 1) * size, y0 = (row - 1) * (R.mapH / SECTORS),
      w = size, h = R.mapH / SECTORS, grid = sp.coords }
    local fmt = RADIO.pick(danger and RADIO.SPECTRE_ANSWER_URGENT or RADIO.SPECTRE_ANSWER):gsub(', out%.$','.')..RADIO.turnaround('spectre')
    if fmt:find('%%d seconds to') then
      RADIO.answer(string.format(fmt, delay, sp.coords))
    else
      RADIO.answer(string.format(fmt, sp.coords, delay))
    end
  end
end

RADIO.SPECTRE_FRAG = 1.2               -- Spectre shells: fragment damage x1.2, not stopped by trees (see the exploDamageCheck and los hooks)
-- the bombardment: about 9 explosions a second for 10 seconds over the grid
-- square, big and small. Near the squad a shell is aimed elsewhere 4 times
-- out of 5 (a few still land close: danger close is a gamble).
RADIO.STRIKE_TAGS = { 'bombExplosion', 'bombExplosion', 'howitzerExplosion', 'howitzerExplosion',
  'boforExplosion', 'rocketExplosion', 'rocketExplosion', 'boforExplosion', 'mineExplosion' }
function RADIO.updateStrike(p, dt)
  local st = RADIO.strike
  if not st then return end
  -- Pace the salvo in simulation time. A stalled frame can earn at
  -- most one shot. Never drain a backlog or drop the remaining rounds.
  dt = math.min(dt, 1 / 9)
  if st.t > 0 then
    st.t = st.t - dt
    if st.t > 0 then return end
    dt, st.t = -st.t, 0
  end
  st.acc = st.acc + dt * 9
  local boom = rawget(_G, 'createExplosion')
  if type(boom) ~= 'function' then RADIO.strike = nil return end
  local rnd = love.math.random
  if st.acc >= 1 - 1e-9 then
    st.acc = math.max(0, st.acc - 1)
    st.rounds = st.rounds - 1
    if st.rounds == 0 then RADIO.strike = nil end
    local x, y
    for _ = 1, 5 do
      x, y = st.x0 + rnd() * st.w, st.y0 + rnd() * st.h
      local close = false
      for _, s in ipairs(p.deployedTroops or {}) do
        if s.faction == 'allied' and num(s.playerControlled, 0) == 1 and num(s.dead, 0) == 0 and type(s.x) == 'number'
          and (s.x - x) ^ 2 + (s.y - y) ^ 2 < 260 * 260 then close = true break end
      end
      if not close or rnd() < 0.2 then break end
    end
    RADIO.spectreShell = true
    local ok, err = pcall(boom, RADIO.STRIKE_TAGS[rnd(1, #RADIO.STRIKE_TAGS)], x, y)
    RADIO.spectreShell = nil
    if not ok then log('Spectre explosion error: ' .. tostring(err)) RADIO.strike = nil return end
  end
end

function RADIO.rp(x, y) return RADIO.X + x * RADIO.S, RADIO.Y + y * RADIO.S end   -- panel pixel -> screen

function RADIO.comms(s) return num(type(s.reconSkills) == 'table' and s.reconSkills.Comms or 0, 0) end

-- who works the radio: the best living carrier; else a living soldier by a
-- dead carrier's body. nil when no one can
function RADIO.operator(p)
  local best, bestC, bodies = nil, -1, {}
  local troops = p.deployedTroops or {}
  for _, s in ipairs(troops) do
    if s.faction == 'allied' and num(s.playerControlled, 0) == 1 and num(s.reconRadio, 0) > 0 and type(s.x) == 'number' then
      if num(s.dead, 0) == 0 and num(s.health, 0) >= squad.MED.DOWN and not s.reconCarriedBy then
        if RADIO.comms(s) > bestC then best, bestC = s, RADIO.comms(s) end
      else
        bodies[#bodies + 1] = s
      end
    end
  end
  if best then return best end
  for _, s in ipairs(troops) do
    if s.faction == 'allied' and num(s.playerControlled, 0) == 1 and num(s.dead, 0) == 0 and num(s.health, 0) >= squad.MED.DOWN
      and not s.reconCarriedBy and type(s.x) == 'number' then
      for _, b in ipairs(bodies) do
        if (s.x - b.x) ^ 2 + (s.y - b.y) ^ 2 < 70 * 70 and RADIO.comms(s) > bestC then best, bestC = s, RADIO.comms(s) end
      end
    end
  end
  return best
end

function RADIO.chance(p, op)
  op = op or RADIO.operator(p)
  local c = 50 + num(R.signalMod, 0) + 5 * (op and RADIO.comms(op) or 0) + (RADIO.power == 'high' and 10 or 0)
  return clamp(c + num(session and session.radioPriority,0), 0, 100)
end

-- A nil first row follows incoming traffic. Reading back keeps the same
-- wrapped row on screen even when new transmissions arrive.
function RADIO.logPage()
  local face = font(13)
  local lineH = face:getHeight() + 2
  local capacity = math.max(1, math.floor((276 * RADIO.S - 80) / lineH))
  local cache = RADIO.logCache
  if not cache or cache.source ~= RADIO.lines or cache.scale ~= RADIO.S then
    cache = {source=RADIO.lines, scale=RADIO.S, count=0, rows={}}
    RADIO.logCache = cache
  end
  for i = cache.count + 1, #RADIO.lines do
    local _, lines = face:getWrap(RADIO.lines[i], 336 * RADIO.S - 60)
    for _, row in ipairs(lines) do cache.rows[#cache.rows+1] = row end
  end
  cache.count = #RADIO.lines
  local tail = math.max(1, #cache.rows - capacity + 1)
  return cache.rows, math.min(RADIO.logFirst or tail, tail), tail, capacity, lineH
end

function RADIO.scrollLog(dy)
  if dy == 0 then return end
  local _, first, tail = RADIO.logPage()
  local step = math.max(1, math.floor(math.abs(dy)*3 + .5))
  first = clamp(first + (dy > 0 and -step or step), 1, tail)
  RADIO.logFirst = first < tail and first or nil
end

function RADIO.say(text)
  local t = math.floor(love.timer.getTime() - (RADIO.t0 or 0))
  RADIO.lines[#RADIO.lines + 1] = string.format('[%02d:%02d] %s', math.floor(t / 60), t % 60, text)
end

function RADIO.toggle(p)
  if RADIO.open then RADIO.open, RADIO.logOpen = false, false playSound('paperGrab') return end
  if not RADIO.operator(p) then
    playSound('neg' .. love.math.random(1, 15))
    if type(p.textCue) == 'table' then
      p.textCue[#p.textCue + 1] = { name = 'no radio', x = num(p.screenx, 0) + 640, y = num(p.screeny, 0) + 300, alpha = 255 }
    end
    return
  end
  RADIO.open = true
  playSound('paperSound')
end

function RADIO.call(p, opt)
  if RADIO.busy then return end
  local ch = RADIO.channels[RADIO.channel]
  local k=squad.OPS.main and squad.OPS.main.kind
  if k=='breach' and ch.name=='Hueys' then
    RADIO.popup={answer='No flights across the line. Exit on foot to the north.',t=5}
    return
  end
  if opt.call=='secondary' and not RADIO.canSecondary() then return end
  if k=='deep' then
    RADIO.popup={answer='Deep Recon: outside radio range.',t=4}
    return
  end
  if RADIO.mode==3 and opt.call~='testRTX' then
    RADIO.popup={answer='Retransmitting. Set the right switch to On to call.',t=4}
    return
  end
  if RADIO.mode == 1 then
    RADIO.popup = { answer = 'The radio is off: turn the right switch.', t = 3 }
    playSound('neg' .. love.math.random(1, 15))
    return
  end
  if RADIO.battery <= 0 then
    RADIO.popup = { answer = 'The battery is dead.', t = 3 }
    playSound('neg' .. love.math.random(1, 15))
    return
  end
  local op = RADIO.operator(p)
  if not op then return end
  if RADIO.cooling(ch,opt) then return end
  if ch.cobra and RADIO.cobra then
    RADIO.popup={answer='Snake Six, still committed, Birch. Stand by.',t=3}
    return
  end
  if ch.fast and RADIO.air then
    RADIO.popup={answer='Fast air: Finish the current pass first, Recon.',t=3}
    return
  end
  if ch.bird and RADIO.bird then
    RADIO.popup = { answer = 'Bird dog: Still on the pass, Birch. Wait one.', t = 3 }
    return
  end
  if opt.call=='testRTX' then
    local msg=squad.OPS.radio(p,'testRTX')
    RADIO.say(msg) RADIO.popup={answer=msg,t=5}
    return
  end
  local chance = RADIO.chance(p, op)
  RADIO.battery = math.max(0, RADIO.battery - (RADIO.power == 'high' and 2 or 1))
  op.reconComms = num(op.reconComms, 0) + 1
  local callText
  if opt.call=='sitrep' then
    callText=RADIO.sitrep(p)
  elseif opt.call=='secondary' then
    callText='Hueys, Birch Six. Request alternate pickup. Will mark the clearing with smoke, over.'
  elseif opt.call=='query' then
    callText='TOC, Recon. NVA reinforcements moving south. Alert the main body, over.'
  elseif opt.call == 'check' then
    callText = string.format('%s, this is %s, radio check, over.', ch.name, tostring(op.name))
  elseif opt.call == 'contact' then
    local spotted, killed = RADIO.contacts(p)
    callText = string.format('%s, this is Recon, contact report: %d hostile%s spotted, %d killed, over.',
      ch.name, spotted, spotted == 1 and '' or 's', killed)
  elseif ch.bird then
    callText = RADIO.BIRD.request()
  elseif ch.cobra then
    callText=RADIO.COBRA.request(op)
  elseif ch.fast then
    callText=RADIO.FAST.request(opt)
  elseif ch.spectre then
    callText = RADIO.spectreCall(p, opt)
  else
    callText = string.format('%s, this is Recon. %s, over.', ch.name, opt.text)
  end
  RADIO.say(tostring(op.name) .. ': ' .. callText)
  RADIO.popup = { call = tostring(op.name) .. ': ' .. callText, t = 99 }
  playSound('reconRadioCall')
  RADIO.busy = { t = 2.4, opt = opt, ch = ch, ok = love.math.random(1, 100) <= chance, chance = chance }
  -- Judge the report when transmitted, before the 2.4-second reply delay.
  if opt.call=='query' and RADIO.busy.ok then RADIO.busy.reply=squad.OPS.radio(p,'query') end
  -- a fire mission with no grid on file is turned down
  if opt.call == 'spectre' and not (RADIO.sp and RADIO.sp.coords) then RADIO.busy.ok, RADIO.busy.noGrid = false, true end
end

-- hostiles seen on this map (spotted at least once) and hostiles dead
function RADIO.contacts(p)
  local spotted, killed, killedSpotted = 0, 0, 0
  for _, t in ipairs(p.deployedTroops or {}) do
    if t.faction ~= 'allied' then
      local seen = t.reconSpotted or num(t.flagged, 0) > 0
      if seen then spotted = spotted + 1 end
      if num(t.dead, 0) ~= 0 then
        killed = killed + 1
        if seen then killedSpotted = killedSpotted + 1 end
      end
    end
  end
  return spotted, killed, killedSpotted
end

function RADIO.answer(text)
  RADIO.say(text)
  RADIO.popup = RADIO.popup or {}
  RADIO.popup.answer, RADIO.popup.t = text, 8
end

function RADIO.resolve(p)
  local b = RADIO.busy
  RADIO.busy = nil
  if not b.ok then
    if b.noGrid then
      playSound('reconRadioCall')
      RADIO.answer('Spectre: Recon, we have no grid from you. Designate coordinates first, out.')
      return
    end
    playSound('reconRadioFail')
    local extra = b.ch.spectre and RADIO.spectreResolve(p, b) or ''
    RADIO.answer(b.ch.name .. ': ...static... (no answer)' .. (extra or ''))
    return
  end
  RADIO.successes = num(RADIO.successes, 0) + 1
  if b.ch.cobra then RADIO.COBRA.accept() return end
  if b.ch.fast then RADIO.FAST.accept(b.opt) return end
  if b.ch.bird then RADIO.BIRD.accept(p) return end
  if b.ch.spectre then RADIO.spectreResolve(p, b) return end
  local c = b.opt.call
  local op = RADIO.operator(p)
  if c=='sitrep' then
    RADIO.answer(RADIO.pick({
      'Birch, TOC. Copy all. Report again at pickup, out.',
      'Birch, Control. Good copy on the SITREP. Plot updated, out.',
      'TOC to Birch. Roger your progress. Keep us advised of changes, out.'
    }))
  elseif c=='query' then RADIO.answer(b.reply)
  elseif c == 'check' then
    RADIO.answer(string.format('TOC: %s, TOC, I read you loud and clear, over. (Chance of a call getting through: %d%%)',
      op and tostring(op.name) or 'Recon', RADIO.chance(p)))
  elseif c == 'contact' then
    local spotted, killed = RADIO.contacts(p)
    RADIO.answer(string.format('TOC: Recon, TOC, copy your contact report: %d spotted, %d killed. Keep us posted, out.', spotted, killed))
  elseif c=='secondary' then
    local eta=RADIO.canSecondary() and HELI.secondary(p)
    if eta then
      RADIO.answer(string.format('Hueys: Birch Six, entering your area in %d seconds. Wait for our call, then mark a clearing with smoke. Two minutes on station, over.',eta))
    else RADIO.answer('Hueys: Negative, bird already committed, out.') end
  elseif c == 'dustoff' or c == 'medevac' then
    local eta = HELI.request(c == 'dustoff' and 'extract' or 'medevac')
    if eta then
      RADIO.answer(c == 'dustoff'
        and string.format('Hueys: Recon, roger, dust off on the way to the main LZ. Entering your area in %d seconds, out.', eta)
        or string.format('Hueys: Recon, roger, medevac on the way to the main LZ, entering your area in %d seconds. Get your wounded and dead to it, out.', eta))
    else
      RADIO.answer('Hueys: Recon, negative, our bird is already up. Try again later, out.')
    end
  end
end

-- a call coming in (heard only with the radio on and someone on it)
function RADIO.incoming(p, text)
  if squad.OPS.main and squad.OPS.main.kind=='deep' then return end
  if RADIO.mode == 1 or RADIO.battery <= 0 or not RADIO.operator(p) then return end
  playSound('reconRadioCall')
  RADIO.popup = { call = nil, answer = text, t = 8 }
  RADIO.say(text)
end

function RADIO.update(p, dt)
  if pause==1 then RADIO.COBRA.pause() return end
  if RADIO.cobra or RADIO.escorts or RADIO.cobraMarks then
    local ok,err=pcall(RADIO.COBRA.update,p,dt)
    if not ok then
      log('Cobra error '..tostring(err))
      RADIO.COBRA.reset()
      toast('Cobra support interrupted.')
    end
  end
  if RADIO.air then
    local ok,err=pcall(RADIO.FAST.update,p,dt)
    if not ok then
      log('Fast air error '..tostring(err))
      RADIO.air=nil
      toast('Fast air pass interrupted.')
    end
  end
  if RADIO.bird then
    local okB, errB = pcall(RADIO.BIRD.update, p, dt)
    if not okB then log('Bird dog error: ' .. tostring(errB)) RADIO.bird = nil end
  end
  local okS, errS = pcall(RADIO.updateStrike, p, dt)
  if not okS then log('Spectre error: ' .. tostring(errS)) RADIO.strike = nil end
  if RADIO.busy then
    RADIO.busy.t = RADIO.busy.t - dt
    if RADIO.busy.t <= 0 then RADIO.resolve(p) end
  end
  if RADIO.popup and not RADIO.busy then
    RADIO.popup.t = math.min(RADIO.popup.t, 8) - dt
    if RADIO.popup.t <= 0 then RADIO.popup = nil end
  end
  if RADIO.open and not RADIO.operator(p) then
    RADIO.open, RADIO.logOpen = false, false
  end
end

-- hit areas, in panel pixels
RADIO.HIT = {
  light = { 46, 26, 27, 28 }, log = { 178, 86, 26, 25 },
  power = { 84, 67, 54, 40 }, mode = { 233, 83, 61, 27 },
  knobL = { 139, 38, 38, 45 }, knobR = { 206, 38, 38, 45 },
  -- Extend the switches over their labels without catching channel clicks.
  powerLever = {119,83,40,26,'power'}, retLabel = {244,76,19,8,'mode'},
}
function RADIO.hitAt(mx, my)
  if RADIO.logOpen then return 'logsheet' end
  for k, r in pairs(RADIO.HIT) do
    local x, y = RADIO.rp(r[1], r[2])
    if inRect(mx, my, x, y, r[3] * RADIO.S, r[4] * RADIO.S) then return r[5] or k end
  end
  local ch = RADIO.channels[RADIO.channel]
  for i, o in ipairs(RADIO.opts(ch)) do
    local r = RADIO.rowRect(i, o)
    if r and inRect(mx, my, r[1], r[2], r[3], r[4]) then return 'opt:' .. i end
  end
  local px, py = RADIO.rp(0, 0)
  if inRect(mx, my, px, py, RADIO.W * RADIO.S, RADIO.H * RADIO.S) then return 'panel' end
  return nil
end

function RADIO.rowRect(i, opt)
  opt = opt or RADIO.opts(RADIO.channels[RADIO.channel])[i]
  if not opt then return nil end
  local f, S = inkFont(14), RADIO.S
  local h = (f:getHeight() + 2) * S
  local y = RADIO.Y + RADIO.H * S + 10 + i * (h + 6)
  return { RADIO.X, y, (f:getWidth(rowText(opt)) + 4) * S, h }
end

function RADIO.click(p, what)
  if what == 'logsheet' then RADIO.logOpen = false playSound('paperGrab') return end
  if what == 'log' then RADIO.logFirst = nil RADIO.logOpen = true playSound('paperSound') return end
  if what == 'power' then
    RADIO.power = RADIO.power == 'normal' and 'high' or 'normal'
    playSound('weaponInspect' .. love.math.random(1, 5))
  elseif what == 'mode' then
    if RADIO.busy then return end
    RADIO.mode = RADIO.mode % 3 + 1
    if RADIO.mode==3 and squad.OPS.main and squad.OPS.main.kind=='relay' then
      RADIO.say('RTX active. Signal '..squad.OPS.signal(p)..'%.')
    end
    playSound('weaponInspect' .. love.math.random(1, 5))
  elseif what == 'knobL' or what == 'knobR' then
    local n = #RADIO.channels
    RADIO.channel = (RADIO.channel - 1 + (what == 'knobL' and -1 or 1)) % n + 1
    playSound('weaponInspect' .. love.math.random(1, 5))
  elseif what and what:match('^opt:') then
    local opt = RADIO.opts(RADIO.channels[RADIO.channel])[tonumber(what:sub(5))]
    if opt and opt.menu then
      if not RADIO.busy then RADIO.menu(opt.menu) end   -- a menu step, not a call
    elseif opt then
      RADIO.call(p, opt)
    end
  end
end

-- PRC-25 sheet: face, then three pointers. Origins are the switch screws.
local panel,face,levers
local function radioSheet(g,base)
  if panel==base then return end
  local w,h=base:getDimensions()
  face=g.newQuad(0,0,RADIO.W,RADIO.H,w,h)
  levers={
    {g.newQuad(37,136,38,24,w,h),21,8},
    {g.newQuad(82,138,38,28,w,h),25,8},
    {g.newQuad(124,134,34,32,w,h),20,14},
  }
  panel=base
end

function RADIO.draw(g, p)
  if not RADIO.open then return end
  local S = RADIO.S
  local mx, my = love.mouse.getPosition()
  local function img(name) local i = rawget(_G, name) return type(i) == 'userdata' and i or nil end
  local function put(name, x, y, w, h)
    local i = img(name)
    if i then
      pcall(function() i:setFilter('nearest', 'nearest') end)
      local sx, sy = RADIO.rp(x, y)
      g.draw(i, sx, sy, 0, w and S*w/i:getWidth() or S, h and S*h/i:getHeight() or S)
    end
  end
  g.push('all')
  local base = img('reconRadio_base')
  if base then
    radioSheet(g,base)
    pcall(function() base:setFilter('nearest', 'nearest') end)
    g.setColor(0, 0, 0, 0.45)
    g.draw(base, face, RADIO.X + 8, RADIO.Y + 8, 0, S, S)
    g.setColor(1, 1, 1, 1)
    g.draw(base, face, RADIO.X, RADIO.Y, 0, S, S)
    local function lever(index,x,y)
      local l=levers[index]
      local px,py=RADIO.rp(x,y)
      g.draw(base,l[1],px,py,0,S*.83,S*.83,l[2],l[3])
    end
    lever(RADIO.power=='high' and 3 or 1,142,92)
    lever(RADIO.mode,276,94)
  end
  -- battery light: blinks in the battery's colour
  if RADIO.battery > 0 and (love.timer.getTime() % 1) < 0.6 then
    put(RADIO.battery >= 50 and 'reconRadio_light1' or (RADIO.battery >= 25 and 'reconRadio_light2' or 'reconRadio_light4'), 53, 32, 11, 11)
  end
  local dial=RADIO.channels[RADIO.channel]
  local aircraft=dial.cobra and reconCobra_body or dial.fast and reconFastJet
  if base then
    local jx,jy=RADIO.rp(191,72)
    g.setColor(.44,.5,.56,1)
    g.circle('fill',jx,jy,13*S)
    g.setColor(1,1,1,1)
  end
  if aircraft then
    local jx,jy=RADIO.rp(191,72)
    local js=20*S/(dial.cobra and 255 or aircraft:getWidth())
    g.setColor(1,1,1,1)
    g.draw(aircraft,jx,jy,math.pi,js,js,aircraft:getWidth()/2,dial.cobra and 168 or aircraft:getHeight()/2)
  else
    put(dial.icon,175.5,59.5)
  end
  put('reconRadio_logIcon',182,87,18,22)
  -- the channel's list
  local ch = RADIO.channels[RADIO.channel]
  local hy = RADIO.Y + RADIO.H * S + 10
  g.setFont(inkFont(14))
  g.setColor(0.05, 0.05, 0.05, 1)
  g.print(heading(ch), RADIO.X + 2*S, hy + S, 0, S, S)
  local hit = RADIO.hitAt(mx, my)
  local last
  for i, o in ipairs(RADIO.opts(ch)) do
    local r = RADIO.rowRect(i, o)
    last = r
    if hit == 'opt:' .. i and not RADIO.busy then
      g.setColor(0.98, 0.88, 0.57, 0.35)
      g.rectangle('fill', r[1] - 4, r[2] - 2, r[3] + 8, r[4] + 4)
    end
    g.setColor(0.05, 0.05, 0.05, (RADIO.mode == 1 or RADIO.busy) and 0.55 or 1)
    g.print(rowText(o), r[1] + 2*S, r[2] + S, 0, S, S)
  end
  -- status under the list
  local status
  if RADIO.busy then status = 'Calling ' .. ch.name .. '...'
  elseif RADIO.mode == 1 then status = 'Radio off (right switch)'
  elseif RADIO.mode==3 then
    status=squad.OPS.main and squad.OPS.main.kind=='relay' and ('Retransmit / '..squad.OPS.signal(p)..'% signal') or 'Retransmit / no traffic'
  else status = RADIO.MODES[RADIO.mode] .. ', ' .. (RADIO.power == 'high' and 'high power' or 'normal power') end
  g.setFont(font(13))
  outlinedText(g, status, RADIO.X, last[2] + last[4] + 8, 400, 'left', 0.98, 0.88, 0.57, 1)
  -- tooltips
  if hit == 'light' then
    outlinedText(g, string.format('Battery %d%%', RADIO.battery), mx + 14, my - 6, 200, 'left', 1, 1, 1, 1)
  elseif hit == 'power' then
    outlinedText(g, RADIO.power == 'high' and 'Power: high (+10%, 2% battery a call)' or 'Power: normal', mx + 14, my - 6, 320, 'left', 1, 1, 1, 1)
  elseif hit == 'mode' then
    outlinedText(g, 'Mode: ' .. RADIO.MODES[RADIO.mode], mx + 14, my - 6, 220, 'left', 1, 1, 1, 1)
  elseif hit == 'knobL' or hit == 'knobR' then
    outlinedText(g, 'Channel: ' .. ch.name, mx + 14, my - 6, 220, 'left', 1, 1, 1, 1)
  elseif hit == 'log' then
    outlinedText(g, 'Comms log', mx + 14, my - 6, 220, 'left', 1, 1, 1, 1)
  end
  -- the call and its answer, under the list
  if RADIO.popup then
    local pw = math.ceil(RADIO.W * S)
    local px, py = RADIO.X, last[2] + last[4] + 30
    local f = font(16)
    local lines = {}
    if RADIO.popup.call then lines[#lines + 1] = { RADIO.popup.call, { 1, 1, 1, 1 } } end
    if RADIO.popup.answer then lines[#lines + 1] = { RADIO.popup.answer, { 0.98, 0.88, 0.57, 1 } } end
    if RADIO.busy and not RADIO.popup.answer then lines[#lines + 1] = { '...', { 0.98, 0.88, 0.57, 1 } } end
    local h = 12
    for _, l in ipairs(lines) do
      local _, ws = f:getWrap(l[1], pw - 20)
      l.h = #ws * f:getHeight()
      h = h + l.h + 6
    end
    py=math.min(py,710-h)
    g.setColor(0, 0, 0, 0.65)
    g.rectangle('fill', px, py, pw, h)
    g.setColor(0.98, 0.88, 0.57, 1)
    g.rectangle('line', px + 0.5, py + 0.5, pw - 1, h - 1)
    g.setFont(f)
    local y = py + 8
    for _, l in ipairs(lines) do
      g.setColor(l[2])
      g.printf(l[1], px + 10, y, pw - 20, 'left')
      y = y + l.h + 6
    end
  end
  -- the log sheet
  if RADIO.logOpen then
    local paper = img('reconRadio_paper')
    local w, h = 336 * S, 276 * S
    local px, py = math.floor(640 - w / 2), math.floor(360 - h / 2)
    g.setColor(0, 0, 0, 0.35)
    g.rectangle('fill', 0, 0, 1280, 720)
    g.setColor(1, 1, 1, 1)
    if paper then
      pcall(function() paper:setFilter('nearest', 'nearest') end)
      g.draw(paper, px, py, 0, S, S)
    else
      g.rectangle('fill', px, py, w, h)
    end
    g.setColor(0.08, 0.08, 0.08, 1)
    g.setFont(font(13))
    g.print('COMMS LOG', px + 20, py + 16)
    local wrapped, first, tail, capacity, lineH = RADIO.logPage()
    local last = math.min(#wrapped, first + capacity - 1)
    for i = first, last do g.print(wrapped[i], px + 20, py + 42 + (i - first) * lineH) end
    if tail > 1 then
      g.print(string.format('Wheel to scroll     %d-%d / %d', first, last, #wrapped), px+20, py+h-29)
      local height = capacity * lineH
      local thumb = math.max(12, height * capacity / #wrapped)
      g.setColor(.12,.12,.08,.22)
      g.rectangle('fill', px+w-25, py+42, 5, height)
      g.setColor(.12,.12,.08,.8)
      g.rectangle('fill', px+w-25, py+42+(height-thumb)*(first-1)/(tail-1), 5, thumb)
    end
    if #wrapped == 0 then g.print('(nothing yet)', px + 20, py + 42) end
  end
  g.pop()
end

end
do  -- src/field/cobra.lua
-- AH-1G. Positions are world coordinates at the rotor mast, shared with the Huey.
local C={}
RADIO.COBRA=C
local function rnd(...) return love.math.random(...) end
local function dist2(a,b) return (a.x-b.x)^2+(a.y-b.y)^2 end
local function alive(t) return t and num(t.health,0)>0 and num(t.dead,0)==0 and not t.reconAboard end
local function ranger(t) return alive(t) and t.faction=='allied' and t.playerControlled==1 end
local function spotted(t) return alive(t) and squad.VC.isUnit(t) and num(t.flagged,0)>0 end

function C.request(op)
  return RADIO.pick({
    'Snake Six, Birch. Request gunship cover in %s. We have friendlies on the ground, over.',
    'Birch to Snake Six. Need a pair of eyes and some firepower over %s. Can you cover us?',
    'Snake Six, pick up our patrol in %s. Request guns and rockets on call, over.',
    'Snake, Birch here. Can you put a Cobra over %s? We need cover moving through the bush.'
  }):format(sectorName(op.x,op.y))
end
local function aircraft(eta)
  return {eta=eta,left=120,scan=0,rotorT=0,soundCheck=0,scale=HELI.AIR,sparks={},runs=0}
end
function C.accept()
  local eta=rnd(20,45)
  RADIO.cobra=aircraft(eta)
  if R.mission then R.mission.supportCalls=num(R.mission.supportCalls,0)+1 end
  RADIO.answer(RADIO.pick({
    'Snake Six inbound, %d seconds. Pop smoke so we know where you are. Two minutes on station.',
    'Roger, Birch. Guns overhead in %d seconds. Pop smoke to keep us off your boys. We have two minutes.',
    'Birch, Snake Six. ETA %d seconds, two minutes of cover. Mark friendlies with smoke to avoid friendly fire.'
  }):format(eta)..RADIO.turnaround('cobra'))
  playSound('reconRadioCall')
end
function C.reset()
  if RADIO.cobra then HELI.stopSound(RADIO.cobra) end
  if RADIO.escorts then HELI.stopSound(RADIO.escorts) end
  RADIO.cobra,RADIO.cobraMarks,RADIO.escorts=nil,nil,nil
end
local function pauseLoop(a)
  if a and a.loop and not a.paused then a.loop:pause() a.paused=true end
end
function C.pause()
  pauseLoop(RADIO.cobra)
  pauseLoop(RADIO.escorts)
end

-- Remember the pilot's visual fix, even after the smoke particles disperse.
function C.mark(x,y)
  RADIO.cobraMarks=RADIO.cobraMarks or {}
  table.insert(RADIO.cobraMarks,{x=x,y=y,age=0})
end
local function marked(p)
  for _,m in ipairs(RADIO.cobraMarks or {}) do
    for _,t in ipairs(p.deployedTroops) do
      if ranger(t) and dist2(t,m)<=300^2 then return true end
    end
  end
  return false
end
local function edge(t,off)
  local w,h=R.mapW,R.mapH
  local d=math.min(t.x,t.y,w-t.x,h-t.y)
  if d==t.x then return -off,t.y elseif d==t.y then return t.x,-off
  elseif d==w-t.x then return w+off,t.y else return t.x,h+off end
end
-- Free gunships enter together near the insertion sector. Keep the radio
-- sortie independent so it retains its own ETA, cooldown and departure.
function C.deploy(count)
  local t=R.mainLZ
  local x,y=edge(t,0)
  local vertical=x==0 or x==R.mapW
  local span=vertical and R.mapH or R.mapW
  local step=count>1 and math.min(650,(span-200)/(count-1)) or 0
  local width=step*(count-1)
  local start=clamp((vertical and y or x)-width/2,100,span-100-width)
  local group={soundCheck=0}
  for i=1,count do
    local a=aircraft(0)
    local offset=start+(i-1)*step
    a.x,a.y=vertical and x or offset,vertical and offset or y
    a.heading=math.atan2(t.y-a.y,t.x-a.x)
    a.active,a.escort,a.rotorT=true,i,(i-1)/30
    group[i]=a
  end
  RADIO.escorts=group
  R.topNote(count..(count==1 and ' Cobra' or ' Cobras')..' on station for two minutes. Pop smoke to mark friendlies.')
end
local function arrive(p,a)
  local t=RADIO.operator(p) or {x=R.mapW/2,y=R.mapH/2}
  a.x,a.y=edge(t,0)
  a.heading=math.atan2(t.y-a.y,t.x-a.x)
  a.active=true
  RADIO.incoming(p,RADIO.pick({
    'Birch, Snake Six on station. Pop smoke to mark your patrol. Looking for targets.',
    'Snake Six overhead, Birch. Give me smoke on your position. Guns are hot.'
  }))
end
local function scan(p,a)
  local near,friend=math.huge,math.huge
  a.enemy,a.friend=nil,nil
  for _,t in ipairs(p.deployedTroops) do
    if alive(t) and squad.VC.isUnit(t) then
      local d=dist2(a,t)
      HELI.groundFire(p,t,d,a)
      if spotted(t) and d<near then near,a.enemy=d,t end
    elseif ranger(t) and dist2(a,t)<friend then friend,a.friend=dist2(a,t),t end
  end
end

-- Project offsets in the 280 x 330 body image through the same transform as HELI.draw.
local function mount(a,side,forward)
  local c,s,k=math.cos(a.heading),math.sin(a.heading),2*a.scale
  return a.x+(forward*c+side*s)*k,a.y+(forward*s-side*c)*k
end
local pods={-33,33,-24,24}
local function fire(p,a,r)
  local i=r.fired
  if r.rockets then
    local x,y=mount(a,pods[i%4+1],26)
    local tx,ty=r.x+rnd(-65,65),r.y+rnd(-65,65)
    -- Steam's single round creates rocketGrenade, smokeDrip trail and fleigExplosion.
    local rot=math.atan2(ty-y,tx-x)-math.pi/2
    fliegering({x=x,y=y,rotation=rot},tx,ty)
    local puff={}
    addParticle(puff,'smokeDrip',x,y,rot)
    table.insert(p.particles,puff)
    HELI.soundAt('rocketFire'..rnd(1,6),x,y,0.65)
  else
    local x,y=mount(a,0,106)
    local f,l=600*i/(r.count-1)-300,rnd(-100,100)
    local tx,ty=r.x+f*r.c-l*r.s,r.y+f*r.s+l*r.c
    a.trace={x=x,y=y,tx=tx,ty=ty,t=0.045}
    if i%6==0 then HELI.soundAt('p47FiringSound',x,y,0.45) end
    createExplosion('flakExplosion',tx,ty)
  end
  r.fired=i+1
end
local function warn(p,r)
  if not R.mission or R.mission.cobraDanger or RADIO.mode==1 or RADIO.battery<=0 then return end
  for _,t in ipairs(p.deployedTroops) do
    if ranger(t) then
      local dx,dy=t.x-r.x,t.y-r.y
      local f=math.max(0,math.abs(dx*r.c+dy*r.s)-(r.rockets and 0 or 300))
      local l=math.max(0,math.abs(dy*r.c-dx*r.s)-(r.rockets and 0 or 100))
      if f*f+l*l<=800^2 and RADIO.operator(p) then
        R.mission.cobraDanger=true
        RADIO.incoming(p,RADIO.pick({
          'Birch, get down! Snake Six rolling in, danger close! Keep your heads down!',
          'Danger close! Danger close! Birch, hit the dirt, we are coming in low!',
          'Snake Six is hot! Birch, take cover NOW! Danger close!'
        }))
        return
      end
    end
  end
end
local function commit(p,a,t)
  a.runs=a.runs+1
  local rockets=a.runs%2==0
  local h=a.heading
  a.run={x=t.x,y=t.y,c=math.cos(h),s=math.sin(h),rockets=rockets,
    count=rockets and 6 or 28,interval=rockets and 0.25 or 0.055,fired=0,time=-0.65,
    drift=not a.mistake and rnd()<0.5,friend=a.mistake}
  a.target,a.mistake=nil,nil
  warn(p,a.run)
end
local function move(a,dx,dy,dt)
  a.x=clamp(a.x+dx*dt,0,R.mapW)
  a.y=clamp(a.y+dy*dt,0,R.mapH)
end
local function attack(p,a,dt)
  local r=a.run
  if r.friend and marked(p) then
    a.run=nil
    a.breakTime=2
    return
  end
  if r.time<0 and r.time+dt>=0 then warn(p,r) end
  r.time=r.time+dt
  if r.drift then move(a,-r.s*42,r.c*42,dt)
  else move(a,r.c*245,r.s*245,dt) end
  while r.fired<r.count and r.time+1e-8>=r.fired*r.interval do fire(p,a,r) end
  if r.fired==r.count then
    a.run=nil
    a.breakTime=r.drift and 2.5 or 3.8
    a.hover=r.drift
  end
end
local function navigate(p,a,dt)
  if a.breakTime then
    a.breakTime=a.breakTime-dt
    local h=a.heading
    if a.hover then move(a,-65*math.sin(h),65*math.cos(h),dt)
    else move(a,530*math.cos(h),530*math.sin(h),dt) end
    if a.breakTime<=0 then a.breakTime,a.hover=nil,nil end
    return
  end
  if a.target then
    if a.mistake then
      if not ranger(a.target) or marked(p) or not spotted(a.enemy) then
        a.target,a.mistake=nil,nil
      end
    elseif not spotted(a.target) then a.target=nil end
  end
  if not a.target and spotted(a.enemy) then
    -- One decision per run. A patrol with no contacts never rolls for friendly fire.
    a.mistake=ranger(a.friend) and not marked(p) and rnd()<0.10
    a.target=a.mistake and a.friend or a.enemy
  end
  if not a.target then
    if not a.way or dist2(a,a.way)<250^2 then
      a.way={x=rnd(400,R.mapW-400),y=rnd(400,R.mapH-400)}
    end
    local h=math.atan2(a.way.y-a.y,a.way.x-a.x)
    a.heading=HELI.turnToward(a.heading,h,2.5*dt)
    move(a,465*math.cos(a.heading),465*math.sin(a.heading),dt)
    return
  end
  local t=a.target
  local dx,dy=t.x-a.x,t.y-a.y
  local d=math.sqrt(dx*dx+dy*dy)
  local h=math.atan2(dy,dx)
  a.heading=HELI.turnToward(a.heading,h,2.6*dt)
  if d<940 then
    -- Back off before firing. At a map edge peel toward the interior for clearance.
    local bx,by=-math.cos(h),-math.sin(h)
    if a.x+bx*80<0 or a.x+bx*80>R.mapW or a.y+by*80<0 or a.y+by*80>R.mapH then
      local out=math.atan2(R.mapH/2-t.y,R.mapW/2-t.x)
      a.reposition={x=t.x+1050*math.cos(out),y=t.y+1050*math.sin(out)}
    end
    move(a,420*bx,420*by,dt)
  elseif d>1150 then
    local speed=540*math.max(0,math.cos(a.heading-h))
    move(a,speed*math.cos(a.heading),speed*math.sin(a.heading),dt)
  elseif math.abs(HELI.angleDiff(a.heading,h))<0.045 then
    a.heading=h
    commit(p,a,t)
  end
end
local function updateOne(p,dt,a)
  if not a.active then
    a.eta=a.eta-dt
    if a.eta>1e-8 then return end
    arrive(p,a)
    dt=math.max(0,-a.eta)
  end
  if a.paused and a.loop then a.loop:play() a.paused=nil end
  a.rotorT=a.rotorT+dt
  a.left=a.left-dt
  if a.trace then
    a.trace.t=a.trace.t-dt
    if a.trace.t<=0 then a.trace=nil end
  end
  for i=#a.sparks,1,-1 do
    local sp=a.sparks[i]
    sp.t=sp.t-dt
    if sp.t<=0 then table.remove(a.sparks,i) end
  end
  if a.left<=1e-8 then
    if not a.exit then
      a.run,a.trace=nil,nil
      local x,y=edge(a,850)
      a.exit={x=x,y=y}
      if a.escort then
        if a.escort==1 then RADIO.incoming(p,'Birch, Cobra flight returning to base. Good hunting, out.') end
      else RADIO.incoming(p,RADIO.pick({
        'Birch, Snake Six breaking station. Heading home for fuel and ammo, out.',
        'Snake Six off your net, Birch. Two minutes are up. Good hunting, out.'
      })) end
    end
    local h=math.atan2(a.exit.y-a.y,a.exit.x-a.x)
    a.heading=HELI.turnToward(a.heading,h,2.6*dt)
    a.x,a.y=a.x+600*math.cos(a.heading)*dt,a.y+600*math.sin(a.heading)*dt
    if a.x< -600 or a.y< -600 or a.x>R.mapW+600 or a.y>R.mapH+600 then return true end
  else
    a.scan=a.scan-dt
    if a.scan<=0 then scan(p,a) a.scan=0.5 end
    if a.run then attack(p,a,dt)
    elseif a.reposition then
      local h=math.atan2(a.reposition.y-a.y,a.reposition.x-a.x)
      a.heading=HELI.turnToward(a.heading,h,2.6*dt)
      move(a,460*math.cos(h),460*math.sin(h),dt)
      if dist2(a,a.reposition)<60^2 then a.reposition=nil end
    else navigate(p,a,dt) end
  end
  if not a.escort then HELI.updateSound(p,dt,a) end
end

function C.update(p,dt)
  local called,group=RADIO.cobra,RADIO.escorts
  if not called and not group then
    local marks=RADIO.cobraMarks or {}
    for i=#marks,1,-1 do
      marks[i].age=marks[i].age+dt
      if marks[i].age>45 then table.remove(marks,i) end
    end
    if #marks==0 then RADIO.cobraMarks=nil end
    return
  end
  if called and updateOne(p,dt,called) then
    HELI.stopSound(called)
    RADIO.cobra=nil
  end
  if group then
    -- One rotor loop follows the nearest escort to avoid stacking audio.
    local nearest=math.huge
    local cx,cy=num(p.screenx,0)+640,num(p.screeny,0)+360
    for i=#group,1,-1 do
      local a=group[i]
      if updateOne(p,dt,a) then table.remove(group,i)
      else
        local d=(a.x-cx)^2+(a.y-cy)^2
        if d<nearest then nearest,group.x,group.y=d,a.x,a.y end
      end
    end
    if #group==0 then
      HELI.stopSound(group)
      RADIO.escorts=nil
    else
      if group.paused and group.loop then group.loop:play() group.paused=nil end
      HELI.updateSound(p,dt,group)
    end
  end
  if not RADIO.cobra and not RADIO.escorts then RADIO.cobraMarks=nil end
end

local function drawOne(a)
  if not a or not a.active then return end
  HELI.draw(a)
  local g=love.graphics
  g.push('all')
  local tr=a.trace
  if tr then
    g.setColor(1,0.8,0.32,0.7)
    g.circle('fill',tr.x,tr.y,6)
    g.setLineWidth(2)
    local f=tr.t/0.045
    g.line(tr.tx+(tr.x-tr.tx)*f,tr.ty+(tr.y-tr.ty)*f,
      tr.tx+(tr.x-tr.tx)*f*0.7,tr.ty+(tr.y-tr.ty)*f*0.7)
  end
  for _,sp in ipairs(a.sparks) do
    local im=rawget(_G,sp.img)
    if type(im)=='userdata' then
      g.setColor(1,1,1,math.min(1,sp.t*6))
      g.draw(im,sp.x,sp.y,sp.rot,0.6,0.6,im:getWidth()/2,im:getHeight()/2)
    end
  end
  g.pop()
end
function C.draw()
  if RADIO.escorts then
    for _,a in ipairs(RADIO.escorts) do drawOne(a) end
  end
  drawOne(RADIO.cobra)
end
end
do  -- src/field/fast_air.lua
-- One accepted pass at a time. All coordinates are in the mission world.
local flight={length=800,half=125}
RADIO.FAST=flight
-- Close air support radio talk. A new flight answers each request (callsign
-- picked then); %s in a line is the flight's callsign.
flight.CALLSIGNS={'Hobo','Sandy','Gunfighter','Blade','Panther','Dragon','Sabre','Tiger','Viper','Hellborne','Misty','Bulldog'}
flight.NUMBERS={'Two-One','One-Three','Zero-Two','Four-One','Three-Two','One-One','Two-Four'}
local phrases={
  mk82={
    ask={'%s, Birch Six. Troops in contact. Request one Mk 82 on my mark, over.',
      'Birch Six to %s. We have enemy in the treeline. Can you put a five-hundred pounder on them? Over.',
      '%s, this is Birch Six. Request immediate air, one Mk 82, single release. Will mark target, over.',
      'Birch Six calling %s. Need a heavy drop on a bunker line. One Mk 82, how copy? Over.',
      '%s, Birch. We are compromised and taking fire. Need that five-hundred, over.',
      '%s, Birch Six. Dug-in enemy, small arms will not move them. One bomb on my mark, over.'},
    ready={'Copy one Mk 82, Birch. Standing by for your mark.',
      'Roger, Birch Six. Five-hundred pounder is hot, waiting on your mark.',
      'Solid copy. Rolling in from the east, give me a mark.',
      'Birch, we have one Snake left on the rack. Mark your target.',
      'Copy, one Mk 82 armed. Show me where you want it.'},
    confirm={'Mark in sight. One away.','Pickle, pickle. Bomb away, Birch.','Have your mark. Releasing now.',
      'Visual on the mark. Snake away, keep your heads down.','Off target. One Mk 82 released.'}},
  cannon={
    ask={'%s, Birch Six. Request a gun run, twenty mike-mike on my mark, over.',
      'Birch to %s. Enemy in the open. Can you strafe that treeline with your guns? Over.',
      '%s, this is Birch Six. Need a guns pass along the trail. Will mark the run line, over.',
      'Birch Six calling %s. Hose down that trail with your cannon, over.',
      '%s, Birch. Request strafe, troops in contact. Marking the line for you, over.',
      '%s, Birch Six. They are moving along the stream bed. Guns only, over.'},
    ready={'Copy guns, Birch. Mark the line.','Roger, twenty mike-mike hot. Give me a run-in heading.',
      'Guns armed, Birch. Waiting on your mark.','Copy strafe. Coming around for a guns pass.',
      'Birch, guns are hot. Show me the line.'},
    confirm={'Tally your mark. In hot with guns.','Line in sight. Guns, guns, guns.','Rolling in, cannon hot.',
      'Have the run line. Strafing now.','Tally. In from the north with guns.'}},
  napalm={
    ask={'%s, Birch Six. Request napalm on my mark, troops in contact, over.',
      'Birch to %s. Enemy dug in along the trail. Need nape, over.',
      '%s, this is Birch Six. Can you lay napalm down that treeline? Will mark, over.',
      'Birch Six calling %s. Requesting a napalm run. We will mark the line, over.',
      '%s, Birch. They are coming through the trees. Burn them out, over.',
      '%s, Birch Six. Bunkers in the bamboo. We need fire on them, over.'},
    ready={'Copy napalm, Birch. Two cans on board.','Roger, nape is hot. Mark your line.',
      'Birch, we have napalm. Give me the run-in.','Copy, two tanks of nape ready. Waiting on your mark.',
      'Napalm armed, Birch Six. Show me the line.'},
    confirm={'Have your mark. Nape away.','Line in sight. Cans away, heads down.','Tally the mark. Dropping napalm now.',
      'In hot with napalm. Released.','Visual on your line. Burning it.'}}
}
function flight.request(opt)
  flight.cs=RADIO.pick(flight.CALLSIGNS)..' '..RADIO.pick(flight.NUMBERS)
  return string.format(RADIO.pick(phrases[opt.call].ask),flight.cs)
end
local function cs() return flight.cs or 'Viper Two-One' end
function flight.aiming()
  return RADIO.air and RADIO.air.phase=='aim'
end
function flight.accept(opt)
  local seconds=love.math.random(7,14)
  local response=cs()..': '..RADIO.pick(phrases[opt.call].ready)..' '..RADIO.pick({
    'On station for %d seconds.','I have %d seconds of fuel for this.','Mark within %d seconds.',
    'You have %d seconds, Birch.'}):format(seconds)..RADIO.turnaround('fast')
  RADIO.air={phase='aim',opt=opt,time=seconds,response=response}
  RADIO.answer(response)
  playSound('reconRadioCall')
  RADIO.open,RADIO.logOpen,RADIO.press,R.mapOpen=false,false,nil,false
end
local function overflight(a)
  a.phase,a.elapsed='fly',0
  a.angle=a.angle or -.28
  playSound('reconJetFlyby')
end
function flight.abort(manual)
  local a=RADIO.air
  if not flight.aiming() then return end
  a.request=nil
  a.response=cs()..': '..(manual and RADIO.pick({'Copy, pass cancelled. Flying over.',
    'Roger, aborting. Coming off dry.','Copy abort, Birch. Passing overhead.'}) or RADIO.pick({
    'No mark, Birch. Passing overhead, aborting.',
    'Bingo fuel, no mark. Coming off dry.',
    'Negative mark. Breaking off over your position.',
    'Lost you in the canopy, Birch. Aborting the pass.'}))
  RADIO.popup=nil
  RADIO.answer(a.response)
  playSound('reconRadioCall')
  overflight(a)
end

-- Distance to the closest point of the footprint, including the far end.
local function proximity(m,x,y)
  local dx,dy=x-m.x,y-m.y
  if not m.ux then return dx*dx+dy*dy end
  local along=dx*m.ux+dy*m.uy
  local side=math.abs(dy*m.ux-dx*m.uy)
  return math.max(0,-along,along-flight.length)^2+math.max(0,side-flight.half)^2
end
function flight.mark(p,a,x,y)
  local m={x=a.x or x,y=a.y or y}
  if a.x then
    local dx,dy=x-a.x,y-a.y
    local distance=math.sqrt(dx*dx+dy*dy)
    if distance<2 then m.invalid='Move cursor to set direction' return m end
    m.ux,m.uy=dx/distance,dy/distance
    m.angle=math.atan2(dy,dx)
  end
  local w,h=R.mapW,R.mapH
  local ex,ey=m.x+(m.ux or 0)*flight.length,m.y+(m.uy or 0)*flight.length
  local px,py=math.abs(m.uy or 0)*flight.half,math.abs(m.ux or 0)*flight.half
  if math.min(m.x,ex)<px or math.max(m.x,ex)>w-px or math.min(m.y,ey)<py or math.max(m.y,ey)>h-py then
    m.invalid='Outside map'
  end
  for _,s in ipairs(p.deployedTroops or {}) do
    if s.faction=='allied' and num(s.dead,0)==0 and num(s.health,1)>0 and s.x and s.y
      and proximity(m,s.x,s.y)<=1000^2 then m.close=true break end
  end
  return m
end
function flight.click(p,mx,my,button)
  local a=RADIO.air
  if not flight.aiming() then return end
  if button==2 then
    if a.x then a.x,a.y=nil,nil else flight.abort(true) end
    return
  end
  if ZOOM.overHud(mx,my) then return end
  local m=flight.mark(p,a,squad.VC.mouseWorld(p,mx,my))
  if m.invalid then return end
  if a.opt.call~='mk82' and not a.x then a.x,a.y=m.x,m.y return end
  a.mark,a.angle,a.phase,a.time=m,m.angle,'inbound',1.6
  local label=a.opt.label
  if m.close then
    a.request='Birch Six: '..string.format(RADIO.pick({
      'Danger close! %s, now! We are pinned down!',
      'Danger close, danger close! Put the %s on my mark!',
      'They are right on top of us! %s on my mark, danger close!',
      'Danger close! I accept responsibility. Bring the %s in!'}),label)
    a.response=cs()..': '..string.format(RADIO.pick({
      'Danger close, copy! %s inbound! Get down!',
      'Heads down, Birch! Danger close! %s coming in!',
      'Copy danger close, your initials! %s on the way!',
      'Roger danger close! Eat dirt, Birch! %s in hot!'}),label)
  else
    a.request='Birch Six: '..string.format(RADIO.pick({
      'Mark is out. Cleared hot, %s.','That is our mark. Bring in the %s.',
      'Birch has the mark down. You are cleared hot for %s.','Mark is on the deck. Cleared hot, %s, over.',
      'You see our mark? Put the %s right there.'}),label)
    a.response=cs()..': '..RADIO.pick(phrases[a.opt.call].confirm)
  end
  RADIO.say(a.request)
  RADIO.popup={call=a.request,t=8}
  RADIO.answer(a.response)
  playSound('reconRadioCall')
end

local function ignite(p,m)
  for _,group in ipairs({p.deployedTroops or {},p.deployedVehicles or {},p.neutrals or {}}) do
    for _,s in ipairs(group) do
      if s.x and s.y and num(s.dead,0)==0 and num(s.health,1)>0 and proximity(m,s.x,s.y)==0 then
        s.onFire=1
      end
    end
  end
end
function flight.update(p,dt)
  local a=RADIO.air
  if a.phase=='fly' then
    a.elapsed=a.elapsed+dt
    if a.elapsed>=3.6 then RADIO.air=nil end
    return
  end
  if a.phase=='aim' or a.phase=='inbound' then
    a.time=a.time-dt
    if a.phase=='inbound' and a.opt.call=='napalm' and a.time<=.55 and not a.soundStarted then
      playSound('reconNapalm')
      a.soundStarted=true
    end
    if a.time>0 then return end
    if a.phase=='aim' then flight.abort(false) return end
    if a.opt.call=='mk82' then
      createExplosion('reconMk82',a.mark.x,a.mark.y)
      overflight(a)
      return
    end
    a.phase,a.shots,a.elapsed='run',0,0
    if a.opt.call=='napalm' then ignite(p,a.mark)
    else playSound('p47FiringSound') end
  end
  local m=a.mark
  local guns=a.opt.call=='cannon'
  local count=guns and 96 or 48
  a.elapsed=a.elapsed+dt
  -- Meter work even on a slow frame. Do not lose the tail of the run.
  local due=math.min(count,a.shots+4,1+math.floor(a.elapsed*count/2.4))
  local rnd=love.math.random
  while a.shots<due do
    local i=a.shots
    local along=(i+rnd())/count*flight.length
    local side=guns and (rnd()+rnd()-1)*flight.half or ((i%3)+rnd()*.7+.15-1.5)*flight.half/1.5
    local x,y=m.x+along*m.ux-side*m.uy,m.y+along*m.uy+side*m.ux
    if guns then createExplosion('flakExplosion',x,y)
    else createFire(x,y,rnd(5,10)) end
    a.shots=i+1
  end
  if a.shots==count then overflight(a) end
end

-- Flash jetmc is a moving silhouette, with its nose pointing left.
function flight.fly(g)
  local a=RADIO.air
  -- 0.126 s across (v0.52.4: 30% slower than v0.52.2's 0.088 s), centred
  -- on the loudest moment of reconJetFlyby (2.30 s)
  local dur=.088/.7
  local t0=2.30-dur/2
  if a.phase~='fly' or not reconFastJet or a.elapsed<t0 or a.elapsed>t0+dur then return end
  local distance=((a.elapsed-t0)/dur-.5)*2020
  g.push('all')
  g.setColor(0,0,0,.61)
  g.draw(reconFastJet,640+math.cos(a.angle)*distance,360+math.sin(a.angle)*distance,
    a.angle+math.pi,1,1,reconFastJet:getWidth()/2,reconFastJet:getHeight()/2)
  g.pop()
end

-- no box behind it: outlined text, like the radio's own lines
local function fastPanel(g,text,detail,warning)
  local face=inkFont(19)
  g.setFont(face)
  local r,gg,b=1,warning and .34 or .88,warning and .21 or .57
  if face:getWidth(text)>900 then g.setFont(font(16)) end
  outlinedText(g,text,140,28,1000,'center',r,gg,b,1)
  if detail then
    g.setFont(font(15))
    outlinedText(g,detail,190,56,900,'center',.97,.95,.82,1)
  end
end
function flight.draw(g,p)
  local a=RADIO.air
  if RADIO.open or R.mapOpen then return end
  g.push('all')
  if a.phase~='aim' then
    fastPanel(g,a.request or a.response,a.request and a.response,a.mark and a.mark.close)
    g.pop()
    return
  end
  local mx,my=love.mouse.getPosition()
  local m=flight.mark(p,a,squad.VC.mouseWorld(p,mx,my))
  local warn=m.invalid or m.close
  local red,green,blue=1,warn and .28 or .85,warn and .16 or .36
  local hint=a.opt.call=='mk82' and 'Click to mark bomb' or (a.x and 'Click direction   /   Right click to reset' or 'Click start of pass')
  if ZOOM.overHud(mx,my) then hint='Move onto the map'
  elseif m.invalid then hint=m.invalid..(a.x and '   /   Right click to reset' or '') end
  if a.x then
    local centerX,centerY=squad.VC.mouseWorld(p,640,360)
    local z=ZOOM.z
    g.push()
    g.translate(640+(a.x-centerX)*z,360+(a.y-centerY)*z)
    g.setLineWidth(2)
    g.setColor(red,green,blue,1)
    g.circle('line',0,0,7)
    if m.angle then
      g.rotate(m.angle)
      local w,h=flight.length*z,flight.half*z
      g.setColor(red,green,blue,.23)
      g.rectangle('fill',0,-h,w,2*h)
      g.setColor(red,green,blue,.94)
      g.rectangle('line',0,-h,w,2*h)
      g.line(0,0,w,0)
      for i=1,3 do
        local x=i*w/4
        g.line(x-10,-8,x,0,x-10,8)
      end
    end
    g.pop()
  end
  fastPanel(g,string.format('FAST AIR    /    %s    /    %.1f s    /    %s',a.opt.label,a.time,hint),
    (m.close and 'DANGER CLOSE    /    ' or '')..a.response,warn)
  for i=1,2 do
    if i==1 then g.setColor(0,0,0,.82) g.setLineWidth(4)
    else g.setColor(red,green,blue,1) g.setLineWidth(2) end
    g.circle('line',mx,my,12)
    for _,s in ipairs({-1,1}) do
      g.line(mx+5*s,my,mx+21*s,my)
      g.line(mx,my+5*s,mx,my+21*s)
    end
  end
  g.pop()
end
end
do  -- src/field/bird_dog.lua
-- ---------------------------------------------------------------------------
-- Bird dog (radio channel): an O-1 forward air controller makes one low pass
-- over the AO, as the old Recon flash game's bird dog: about 20 s later he
-- reports a grid for one unlocated mission site, otherwise a random unseen
-- structure and the hostiles within 800 px. Radio and log only. The ground
-- team still has to spot the site to reveal it or activate the objective.
-- Grid: the M map's square (A1-E5).
-- ---------------------------------------------------------------------------
local dog = { REPORT = 20, SOUND = 3.5 }
RADIO.BIRD = dog

dog.CALLSIGNS = { 'Covey', 'Jake', 'Bilk', 'Helix', 'Nail', 'Rustic', 'Sidewinder', 'Tamale', 'Rash', 'Raven' }
dog.NUMBERS = { 'Two-One', 'One-Four', 'Three-Zero', 'Five-Two', 'Two-Six', 'One-One' }

dog.ASK = {
  '{CS}, Birch Six. Request a low pass over our AO. Pass a grid on anything of interest, over.',
  "{CS}, this is Birch Six. Need eyes from above. Make a low pass and tell us what's built down there, over.",
  'Birch Six calling {CS}. Request visual recon of the AO. Bunkers, hootches, caches, anything dug in, over.',
  "{CS}, Birch. Can you drop down and take a look around our area? We'll keep our heads down, over.",
  '{CS}, Birch Six. Request low-level visual recon. Grid and a head count on anything you find, over.',
  '{CS}, Birch Six. We are blind under this canopy. One low pass, tell us where they live, over.',
}
dog.ACK = {
  'Roger, Birch Six. Coming down for a look. Give me about twenty seconds.',
  'Copy, Birch. Dropping to the treetops. Stand by.',
  'Birch Six, {CS}, wilco. Low pass over your AO, wait one.',
  "Roger that. One pass only, I'm not loitering down there. Stand by.",
  'Good copy, Birch. Turning inbound, low and slow. Keep your heads down.',
  "Copy your request. I'm two minutes out... make that twenty seconds. Wait one.",
}
local siteNames = {
  pilot='crash site', pow='POW camp', peril='cut-off patrol', phoenix='meeting site',
  village='village', relay='relay position', wire='field wire', breach='gap in the line',
  attack='firebase', defend='firebase',
}
dog.OBJECTIVE = {
  'Birch Six, possible {SITE} in grid {GRID}. Canopy is thick. Confirm on the ground, over.',
  'Birch, check grid {GRID} for your {SITE}. Best I can give you from up here, over.',
  'Birch Six, I make your {SITE} somewhere in grid {GRID}. You have to pin it down on foot, over.',
}
dog.FOUND = {
  'Birch Six, {CS}. Be advised, {OBJ} at grid {GRID}. {WHO} Over.',
  'Birch, {CS}. Got {OBJ} at {GRID}. {WHO} How copy? Over.',
  '{CS} to Birch Six. Picked out {OBJ} on that pass, grid {GRID}. {WHO} Over.',
  'Birch Six, {CS}. Eyes on {OBJ} at grid {GRID}. {WHO} Plot it, over.',
  'Birch, coming off the pass now. {OBJC} at grid {GRID}. {WHO} Over.',
  'Birch Six, {CS}. Under the trees at {GRID} you have {OBJ}. {WHO} Over.',
}
dog.WHO = {
  [0] = { 'No movement around it.', 'Nobody home that I could see.', 'Looks deserted from up here.',
    'No people, but it has been used.' },
  [1] = { 'One individual near it.', 'Saw a single pax by it.', 'One man, he went under cover when I came over.' },
  few = { 'Counted %d pax around it.', 'I make it %d individuals there.', '%d bad guys hanging around it.',
    '%d of them, they froze when they heard me.' },
  many = { 'At least %d around it, could be more under the canopy.', 'A good %d bad guys there. Watch yourselves.',
    'Counted %d plus. They know you are in the area.', 'I make it %d, and that is just what I could see.' },
}
dog.HOT = { ' Took some ground fire on the way out.', ' They put some rounds up at me.',
  ' Somebody down there has a rifle and a temper.' }
dog.NONE = {
  'Birch Six, {CS}. Negative results on that pass. Just canopy from up here, out.',
  'Birch, {CS}. Made my pass, nothing new on the ground for you. Out.',
  "{CS} to Birch Six. Can't see a thing through the triple canopy. Negative results, out.",
  "Birch, {CS}. Nothing I haven't already given you. Negative, out.",
  'Birch Six, {CS}. Pass complete. No structures, no smoke, no trails I can see. Out.',
}

local function fill(t, v)
  return (t:gsub('{(%u+)}', function(k) return v[k] or '' end))
end
local function article(name)
  return (name:match('^[aeiou]') and 'an ' or 'a ') .. name
end

-- the M map's square: 'C3'
function dog.grid(x, y) return sectorName(x, y) end

function dog.hostilesNear(p, x, y, reach)
  local n = 0
  for _, t in ipairs(p.deployedTroops or {}) do
    if t.faction ~= 'allied' and squad.VC.isUnit(t) and num(t.dead, 0) == 0 and num(t.health, 1) > 0
      and type(t.x) == 'number' and (t.x - x) ^ 2 + (t.y - y) ^ 2 < reach * reach then n = n + 1 end
  end
  return n
end

function dog.request()
  dog.cs = RADIO.pick(dog.CALLSIGNS) .. ' ' .. RADIO.pick(dog.NUMBERS)
  return fill(RADIO.pick(dog.ASK), { CS = dog.cs })
end

local function cs() return dog.cs or 'Covey Two-One' end

function dog.accept(p)
  RADIO.bird = { t = 0, cs = cs() }
  RADIO.answer(cs() .. ': ' .. fill(RADIO.pick(dog.ACK), { CS = cs() })..RADIO.turnaround('bird'))
end

function dog.report(p)
  local b = RADIO.bird
  local q = squad.OPS.main
  if q and not q.done and not q.failed then
    for _, o in ipairs(q.sites) do
      if not o.spotted and not o.searched and not o.birdDog then
        b.site = o
        return b.cs .. ': ' .. fill(RADIO.pick(dog.OBJECTIVE), {
          SITE = siteNames[o.kind] or o.label:lower(), GRID = dog.grid(o.x, o.y) })
      end
    end
  end
  local s = squad.STRUCT and squad.STRUCT.unreported()
  if not s then return b.cs .. ': ' .. fill(RADIO.pick(dog.NONE), { CS = b.cs }) end
  b.site = s
  local n = dog.hostilesNear(p, s.x, s.y, 800)
  local who
  if n <= 1 then who = RADIO.pick(dog.WHO[n])
  else who = string.format(RADIO.pick(n >= 5 and dog.WHO.many or dog.WHO.few), n) end
  if n >= 5 and love.math.random(1, 100) <= 35 then who = who .. RADIO.pick(dog.HOT) end
  local obj = article(s.destroyed and ('destroyed ' .. s.def.name) or s.def.name)
  local text = fill(RADIO.pick(dog.FOUND), { CS = b.cs, OBJ = obj, OBJC = (obj:gsub('^%l', string.upper)),
    GRID = dog.grid(s.x, s.y), WHO = who })
  return b.cs .. ': ' .. text
end

function dog.update(p, dt)
  local b = RADIO.bird
  b.t = b.t + dt
  if not b.played and b.t >= dog.SOUND then
    b.played = true
    playSound('reconBirdDogFlyover')
  end
  if b.t < dog.REPORT then return end
  b.text = b.text or dog.report(p)
  if RADIO.mode ~= 1 and RADIO.battery > 0 and RADIO.operator(p) then
    RADIO.incoming(p, b.text)
    -- A missed transmission must not use up the lead for later passes.
    if b.site then b.site.birdDog = true end
    if not RADIO.open then
      toast(b.text)
      messageTimer = 9
    end
    RADIO.bird = nil
  elseif b.t > dog.REPORT + 60 then
    RADIO.bird = nil                       -- nobody on the radio: the report is lost
  end
end
end
local drawSessionHud, drawMenuButton; do  -- src/world/environment.lua
-- ---------------------------------------------------------------------------
-- Weather (rolled with the mission, shown in its intel): Clear 70 %, Rain
-- 20 % (vanilla rain frames and rain sound, around the view at any zoom),
-- Storm 10 % (rain, lightning and vanilla thunder)
-- ---------------------------------------------------------------------------
function WEATHER.start(kind)
  WEATHER.kind = kind or 'Clear'
  WEATHER.drops = {}
  WEATHER.flash, WEATHER.thunderIn, WEATHER.boomIn = 0, 6 + love.math.random() * 10, nil
  if WEATHER.kind ~= 'Clear' then
    local s = rawget(_G, 'rainSound')
    if s then pcall(function() s:setLooping(true) s:play() end) end
  end
end

function WEATHER.stop()
  local s = rawget(_G, 'rainSound')
  if s and WEATHER.kind and WEATHER.kind ~= 'Clear' then pcall(function() s:stop() end) end
  WEATHER.kind, WEATHER.drops = 'Clear', {}
end

-- ---------------------------------------------------------------------------
-- Mission clock and day / night. The insertion hour is picked in the
-- insertion folder (default 0700). In the field a minute of mission time
-- passes every real second (60x). Day is 0630-2000; 2000-2100 it darkens to
-- night (as the night-op battle condition: the game's nightSky over the
-- view, lit up by fires and muzzle flashes) and 0530-0630 it gets light.
-- From half dark on, the game's night rules (bcModNight) are on.
-- ---------------------------------------------------------------------------
CLOCK.RATE = 60

function CLOCK.start(hour)
  R.clockMin = (num(hour, 7) % 24) * 60
end

function CLOCK.text(m)
  m = math.floor(num(m, R.clockMin or 420)) % 1440
  return string.format('%02d%02d', math.floor(m / 60), m % 60)
end

-- 0 day .. 1 night
function CLOCK.dark(m)
  m = num(m, R.clockMin or 420) % 1440
  if m >= 390 and m < 1200 then return 0 end
  if m >= 1200 and m < 1260 then return (m - 1200) / 60 end
  if m >= 330 and m < 390 then return 1 - (m - 330) / 60 end
  return 1
end

function CLOCK.update(p, dt)
  if not R.clockMin or pause==1 or (HELI.mission=='insert' and HELI.aboard()) then return end
  local elapsed=(dt or 0)*CLOCK.RATE/60
  R.clockMin=(R.clockMin+elapsed)%1440
  for key,left in pairs(RADIO.cooldowns or {}) do
    RADIO.cooldowns[key]=left>elapsed+1e-7 and left-elapsed or nil
  end
  p.bcModNight = CLOCK.dark() >= 0.5 and 1 or 0
end

-- the night over the view (camera coordinates, after the zoom is undone)
function CLOCK.drawNight(p)
  local d = CLOCK.dark()
  if d <= 0 then return end
  local foo = 0
  if p.bcModNight == 1 then
    foo = clamp(num(rawget(_G, 'ambientLight'), 0) + num(rawget(_G, 'ambientLightFlash'), 0), 0, 255)
  end
  local a = d * (1 - foo / 255)
  if a <= 0 then return end
  local g = love.graphics
  local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
  local sky = CLOCK.sky
  if type(sky) == 'userdata' then
    local w, h = sky:getDimensions()
    g.setColor(1, 1, 1, a)
    g.draw(sky, sx, sy, 0, 1280 / w, 720 / h)
  else
    g.setColor(0.02, 0.03, 0.08, 0.85 * a)
    g.rectangle('fill', sx, sy, 1280, 720)
  end
  g.setColor(1, 1, 1, 1)
end

-- the game draws nightSky itself where the camera was before the zoom:
-- during a session it gets a blank picture and the clock draws the night
function CLOCK.takeSky(sess)
  CLOCK.sky = rawget(_G, 'nightSky')
  if type(CLOCK.sky) ~= 'userdata' then return end
  local ok, blank = pcall(function()
    local data = love.image.newImageData(1, 1)
    return love.graphics.newImage(data)
  end)
  if ok and blank then
    sess.globals[#sess.globals + 1] = { key = 'nightSky', original = CLOCK.sky }
    rawset(_G, 'nightSky', blank)
  end
end

function WEATHER.update(p, dt)
  if not WEATHER.kind or WEATHER.kind == 'Clear' then return end
  local x0, y0, x1, y1 = ZOOM.view(p)
  local want = math.min(500, math.floor(70 * (x1 - x0) * (y1 - y0) / (1280 * 720)))
  local rnd = love.math.random
  while #WEATHER.drops < want do
    WEATHER.drops[#WEATHER.drops + 1] = { x = x0 + rnd() * (x1 - x0) - 25, y = y0 + rnd() * (y1 - y0) - 400,
      frame = rnd(1, 16), t = rnd() * 0.04 }
  end
  for i = #WEATHER.drops, want + 1, -1 do table.remove(WEATHER.drops, i) end
  for _, d in ipairs(WEATHER.drops) do
    d.t = d.t + dt
    if d.t >= 0.04 then
      d.t = 0
      d.frame = d.frame + 1
      if d.frame > 16 then
        d.frame = 1
        d.x, d.y = x0 + rnd() * (x1 - x0) - 25, y0 + rnd() * (y1 - y0) - 400
      end
    end
  end
  if WEATHER.kind == 'Storm' then
    WEATHER.flash = math.max(0, WEATHER.flash - dt * 3)
    WEATHER.thunderIn = WEATHER.thunderIn - dt
    if WEATHER.thunderIn <= 0 then
      WEATHER.thunderIn = 8 + rnd() * 14
      WEATHER.flash = 0.85
      WEATHER.boomIn = 0.2 + rnd() * 1.4
    end
    if WEATHER.boomIn then
      WEATHER.boomIn = WEATHER.boomIn - dt
      if WEATHER.boomIn <= 0 then
        WEATHER.boomIn = nil
        playSound('thunder' .. rnd(1, 4))
      end
    end
  end
end

-- in world space, over everything in the world
function WEATHER.draw(p)
  if not WEATHER.kind or WEATHER.kind == 'Clear' then return end
  local g = love.graphics
  g.push('all')
  g.setColor(1, 1, 1, 200 / 255)
  for _, d in ipairs(WEATHER.drops) do
    local im = rawget(_G, 'rain' .. d.frame)
    if type(im) == 'userdata' then g.draw(im, d.x, d.y) end
  end
  if WEATHER.flash > 0 then
    local x0, y0, x1, y1 = ZOOM.view(p)
    g.setColor(1, 1, 1, WEATHER.flash)
    g.rectangle('fill', x0 - 10, y0 - 10, x1 - x0 + 20, y1 - y0 + 20)
  end
  g.pop()
end

function drawSessionHud(g, p)
  local ok, err = pcall(squad.drawKitBar, g, p)
  if not ok and not session.kitError then session.kitError=true log('Kit draw: '..tostring(err)) end
  ok, err = pcall(squad.ROE.draw, g, p)
  if not ok and not session.roeError then session.roeError=true log('ROE draw: '..tostring(err)) end
end

function drawMenuButton(g)
  local b = MENU_BTN
  local fade = clamp(num(uiFade, 255) / 255, 0, 1)
  local mx, my = love.mouse.getPosition()
  local hot = inRect(mx, my, b.x, b.y, b.w, b.h)
  g.setColor(1, 1, 1, (hot and 0.75 or 0.47) * fade)
  g.rectangle('fill', b.x, b.y, b.w, b.h)
  g.setColor(101 / 255, 24 / 255, 24 / 255, fade)
  g.setLineWidth(2)
  g.rectangle('line', b.x, b.y, b.w, b.h)
  g.setLineWidth(1)
  local f = (type(bigFont) == 'userdata' and bigFont) or font(20)
  g.setFont(f)
  local ty = b.y + (b.h - f:getHeight()) / 2
  if hot then
    outlinedText(g, b.label, b.x, ty, b.w, 'center', 101 / 255, 24 / 255, 24 / 255, fade)
  else
    outlinedText(g, b.label, b.x, ty, b.w, 'center', 1, 1, 1, fade)
  end
end

end
local RECON_WEAPONS, reconWeaponByTag, reconVariants, attachOption, registerVariant, reconBuild, installWeapons, weaponStats, weaponArt; do  -- src/campaign/weapons.lua
-- ---------------------------------------------------------------------------
-- Recon weapons
--
-- New weapons the mod adds. Each is built by the game's own weaponCreator
-- from the vanilla weapon it is `like` (stats for now), then given its own
-- tag; QuarterMaster's weapon behaviour (QM.Weapons) is copied the same way.
-- Art: assets/sprites/side_<tag>.png and top_<tag>.png (vanilla 100x100
-- layout), loaded by QuarterMaster as the globals the game looks up; the
-- side view is sized like the vanilla rifles (dropped weapon, portrait).
-- The mod's own screens use reconArt_<tag>.png, with its own crop.
-- `crop`: where the reconArt sprite's pixels are in its 100x100 canvas.
-- ---------------------------------------------------------------------------
RECON_WEAPONS = {
  {
    tag = 'm16', name = 'M16', like = 'stg44', crop = { 28, 43, 131, 48 },
    rackScale = 3, completeSide = true,
    rests = { { 37, 20 }, { 112, 24 } },    -- where it lies on the armory hooks (sprite pixels: x, underside)
    -- magazine options: each has its own complete sprites (side_/top_<tag>)
    mags = { { rounds = 20, tag = 'm16' }, { rounds = 30, tag = 'm16_30' } },
    defaultMag = 20,
    sound = 'reconM16Shot',               -- assets/reconM16Shot.wav (old Recon flash game)
    -- Only the top view needs layers. Each side view has its own sprite.
    attach = {
      { key = 'muzzle', label = 'Muzzle', options = {
        { id = 'none', name = 'None' },
        { id = 'supp', name = 'Suppressor', layer = 'reconPart_m16_supp', cropX = 3,
          sound = 'reconM16sShot' },
      } },
      { key = 'under', label = 'Underbarrel', options = {
        { id = 'none', name = 'None' },
        { id = 'm203', name = 'M203', layer = 'reconPart_m16_m203',
          sound = 'reconM16m203Shot', bulk = 3 },
      } },
    },
    text = 'M16, 5.56mm select-fire rifle. Light, fast and accurate, if it is kept clean.',
    title = 'Rifle, 5.56mm, M16A1',
    brief = 'Gas-operated, select-fire rifle designed by Eugene Stoner at ArmaLite as the AR-15 '
      .. 'and manufactured by Colt\'s Patent Firearms. Adopted as the M16 in 1964 and issued '
      .. 'to Army and Marine units in Vietnam from 1965-66; standardised as the M16A1 in 1967 '
      .. 'with a forward assist and a chromed chamber. Light, short and quick to handle in '
      .. 'jungle, but the early rifles earned a reputation for jamming until cleaning kits '
      .. 'and better ammunition reached the field.',
  },
}
reconWeaponByTag = {}
-- every game tag the mod adds -> { base = weapon, rounds = n, opts = {attachment options} }
-- Magazine tags are registered at start; attachment builds (e.g. m16_30_supp_m203)
-- are made the first time a soldier carries one (reconBuild).
reconVariants = {}
-- Captured equipment is unlocked by card.
-- AK-47: Type 56 side art and Flash Recon sound (AK47shot);
-- top_ak47 drawn for the mod in the vanilla top-sprite style.
RECON_WEAPONS.enemy = {
  {
    tag = 'ak47', name = 'AK-47', like = 'stg44', sound = 'reconAK47Shot',
    mags = { { rounds = 30, tag = 'ak47', jamPercent = 0.8 } }, defaultMag = 30,
    artPrefix = 'side_', rackScale = 4,
    crop = { 2, 32, 96, 32 }, rests = { { 31, 15 }, { 84, 17 } },
    brief = 'Gas-operated 7.62x39mm assault rifle designed by Mikhail Kalashnikov and adopted by the '
      .. 'Soviet Army in 1949. Copies from the Soviet Union, China (Type 56) and the Eastern Bloc armed '
      .. 'the NVA and the Viet Cong. Heavier and less accurate at range than the M16, but famously '
      .. 'reliable: it fires wet, muddy and uncleaned. Captured rifles were prized by recon teams, whose '
      .. 'muzzle report then sounded like the enemy\'s.',
    text = 'AK-47, 7.62mm assault rifle. Rugged, simple and reliable, it keeps firing when wet and dirty.',
    title = 'Rifle, 7.62mm, AK-47',
  },
}
-- The rest of the armory, in wall order after the M16. unlock: the career
-- rank that puts it on the wall (1: from the start). vanilla: the game's own
-- weapon, used as it is (its tag, stats, sprites and sound). The flash
-- weapons (side sprite from the old Recon flash game, scaled to the M16's
-- size; top sprite drawn from it; shot sound from the flash game) take the
-- stats of the closest vanilla weapon (`like`) with their own magazine.
RECON_WEAPONS.extra = {
  {tag='m1Carbine',name='M1 Carbine',vanilla=true,unlock=1,artPrefix='side_',
   rackScale=5,crop={24,44,70,18},rests={{21,7},{53,13}},
   title='Carbine, cal .30, M1',
   text='M1 Carbine, .30 caliber semi-automatic carbine. Light and handy, but weak at range.',
   brief='Light semi-automatic carbine developed by Winchester in 1941 for rear-echelon troops, '
     ..'officers and crews who needed more than a pistol. Over six million were made in the Second '
     ..'World War, more than any other American service arm. In Vietnam it armed advisers, '
     ..'Special Forces camps, the ARVN and the CIDG irregulars, and its small size and light '
     ..'weight suited the Vietnamese soldiers who carried it. The .30 Carbine round lacks the '
     ..'reach and stopping power of a rifle cartridge.'},
  {tag='m2CarbineA1',name='M2A1 Carbine',vanilla=true,unlock=3,artPrefix='side_',
   rackScale=5,crop={24,44,70,18},rests={{21,7},{52,13}},
   title='Carbine, cal .30, M2A1',
   text='M2A1 Carbine, .30 caliber automatic carbine with a 30-round magazine.',
   brief='In 1944 the US Army adopted the M2, a selective-fire version of the Winchester M1 Carbine. '
     ..'A small lever on the left side of the receiver gave the rifleman automatic fire, and a '
     ..'curved 30-round magazine doubled the capacity of the original carbine. The M2 saw extensive'
     ..' service in Korea. In Vietnam it was a familiar sight in the hands of South Vietnamese '
     ..'troops and their American advisers, particularly in the years before the M16 arrived.'},
  {tag='m1',name='M1 Garand',vanilla=true,unlock=1,artPrefix='side_',rackScale=5,
   crop={10,36,79,25},rests={{30,13},{62,19}},
   attach={{key='optic',label='Optic',options={
     {id='none',name='Iron sights'},
     {id='scope',name='Scope',weaponTag='scopedGarand',requires='scopes',
      sideRegion={x=37,y=36,w=29,h=6,dx=37,dy=36}},
   }}},
   title='Rifle, cal .30, M1 Garand',
   text='M1 Garand, .30-06 semi-automatic rifle. Eight rounds in an en bloc clip.',
   brief='Designed by John Garand at Springfield Armory and adopted by the US Army in 1936. The M1 '
     ..'was the standard American infantry rifle through the Second World War and Korea. Its '
     ..'eight-round clip flies out with a distinctive ping after the last shot. In Vietnam the ARVN'
     ..' carried large numbers of surplus Garands until the issue of M16s gathered pace in 1968. The'
     ..'change saved a rifleman several pounds before he even counted his ammunition.'},
  {tag='bar',name='BAR',vanilla=true,unlock=2,rackScale=3,
   crop={1,4,117,31},rests={{52,16},{96,21}},
   title='Rifle, automatic, cal .30, M1918A2',
   text='Browning Automatic Rifle, .30-06 automatic rifle. Heavy, but it hits hard at any range.',
   brief='John Browning\'s automatic rifle, rushed to France in 1918 and the backbone of the '
     ..'American rifle squad through the Second World War and Korea. The M1918A2 fires the full-power '
     ..'.30-06 round from 20-round magazines, at a slow or fast rate selected on the receiver. At '
     ..'nearly twenty pounds it is a load, but stocks were handed to the ARVN, the CIDG and early '
     ..'advisers, and its long-range punch still counted in the hills.'},
  {tag='shotgun',name='Steven 77E',vanilla=true,unlock=3,artPrefix='side_',rackScale=4,
   crop={0,40,91,23},rests={{32,11},{76,17}},
   title='Shotgun, 12 gauge, Steven 77E',
   text='Steven 77E, 12-gauge pump shotgun. Effective at close quarters, short ranged.',
   brief='In 1963 the US government turned to Stevens Arms to supplement its supply of Ithaca '
     ..'Model 37 shotguns. The 77E was a military version of the commercial Model 77, with a '
     ..'short barrel and a rubber pad on the butt. Most had a shortened stock to suit the '
     ..'South Vietnamese troops who were to carry them. In Vietnam the 77E also saw service '
     ..'with American military police and infantry patrols. Point men valued the heavy charge '
     ..'of buckshot at the short ranges common on a jungle trail.'},
  {
    tag = 'tommy', name = 'Thompson', vanilla = true, unlock = 1, artPrefix = 'side_',
    rackScale = 5, crop = { 26, 40, 69, 21 }, rests = { { 15, 8 }, { 56, 17 } },
    like = 'tommy',
    attach = { { key = 'stock', label = 'Stock', options = {
      { id = 'none', name = 'Standard' },
      { id = 'cut', name = 'Cut-down', completeSide = true, topStart = 51,
        crop = { 1, 2, 50, 21 }, recoil = 2, bulk = -2 },
    } } },
    title = 'Submachine gun, cal .45, Thompson M1A1',
    text = 'Thompson M1A1, .45 caliber submachine gun. Heavy, but it hits hard and fires fast.',
    brief = 'The "Tommy gun", designed by John T. Thompson and made by Auto-Ordnance. The simplified '
      .. 'M1 and M1A1 of 1942 equipped American troops through the Second World War, and stocks of '
      .. 'them were still being handed out in Vietnam to advisers, Special Forces, the ARVN and local '
      .. 'militias. Heavy for its size and short ranged, but its .45 ACP rounds stop a man at jungle '
      .. 'distances and the weapon keeps working when dirty.',
  },
  {
    tag = 'm3', name = 'Grease gun', vanilla = true, unlock = 1, artPrefix = 'side_',
    like = 'm3', rackScale = 4,
    crop = { 25, 38, 72, 27 }, rests = { { 10, 5 }, { 56, 7 } },
    attach = { { key = 'muzzle', label = 'Muzzle', options = {
      { id = 'none', name = 'None' },
      { id = 'supp', name = 'Suppressor', sound = 'reconM16sShot',
        -- Use only the vanilla Sten Mk VI suppressor, aligned to the M3 muzzle.
        cropX = 2, completeSide = true, layer = 'stenMKVI',
        region = { x = 44, y = 75, w = 4, h = 10, dx = 43, dy = 65 } },
    } } },
    title = 'Submachine gun, cal .45, M3A1',
    text = 'M3A1 "grease gun", .45 caliber submachine gun. Cheap, light and slow firing.',
    brief = 'Stamped-steel .45 submachine gun built by General Motors\' Guide Lamp division as a '
      .. 'cheap replacement for the Thompson, adopted in 1942 and nicknamed for its likeness to a '
      .. 'mechanic\'s grease gun. The M3A1 stayed in service with tank crews and support units well '
      .. 'into Vietnam, where recon men liked its light weight and slow, controllable rate of fire.',
  },
  {
    tag = 'm14', name = 'M14', like = 'g43', unlock = 2, sound = 'reconM14Shot',
    mags = { { rounds = 20, tag = 'm14' } }, defaultMag = 20,
    rackScale = 4, crop = { 1, 5, 109, 31 }, rests = { { 39, 14 }, { 92, 23 } },
    attach = { { key = 'optic', label = 'Optic', options = {
      { id = 'none', name = 'Iron sights' },
      { id = 'scope', name = 'Scope', requires = 'scopes', rangeDelta = 100,
        completeSide = true, layer = 'reconPart_m14_scope' },
    } } },
    title = 'Rifle, 7.62mm, M14',
    text = 'M14, 7.62mm battle rifle. Long range and hard hitting, but heavy, with a strong kick.',
    brief = 'Springfield Armory\'s successor to the M1 Garand, adopted in 1957 and chambered for the '
      .. '7.62mm NATO round with a 20-round box magazine. The first US troops in Vietnam carried it '
      .. 'until the M16 replaced it from 1966-67. Accurate and powerful at long range, it was too '
      .. 'heavy and too long for jungle work, and nearly uncontrollable on full auto, so most were '
      .. 'locked to semi-automatic fire.',
  },
  {
    tag = 'm14e2', name = 'M14E2', like = 'g43', unlock = 4, sound = 'reconM14Shot',
    autoRPM = 750, defaultMag = 20,
    mags = { { rounds = 20, tag = 'm14e2' }, { rounds = 40, tag = 'm14e2_40' } },
    attach = { { key = 'barrel', label = 'Barrel', options = {
      { id = 'none', name = 'Standard' },
      { id = 'cut', name = 'Cut-down', topRows = 76, cropLeft = 19, bulk = -2 },
    } } },
    rackScale = 4, crop = { 1, 9, 110, 28 }, rests = { { 28, 11 }, { 94, 16 } },
    title = 'Rifle, automatic, 7.62mm, M14E2',
    text = 'M14E2, 7.62mm automatic rifle. Hard hitting, with a heavy kick on full auto.',
    brief = 'Developed in the early 1960s to take over the squad automatic rifle role formerly filled by'
      .. ' the BAR. Springfield Armory fitted the M14 with a straight-line stock, pistol grip, '
      .. 'folding foregrip and bipod. Men of the US 1st Infantry Division carried the M14E2 in '
      .. 'Vietnam in 1966. The new stock helped keep the muzzle down, but the rifle still kicked hard'
      .. ' and a burst could empty the 20-round magazine in less than two seconds.',
  },
  {
    tag = 'stoner63', name = 'Stoner 63', autoRPM = 600, range = 350, like = 'fg42', unlock = 3, sound = 'reconStoner63Shot',
    mags = { { rounds = 30, tag = 'stoner63' } }, defaultMag = 30,
    rackScale = 3, crop = { 1, 15, 117, 32 }, rests = { { 41, 13 }, { 95, 16 } },
    title = 'Rifle, 5.56mm, Stoner 63',
    text = 'Stoner 63, 5.56mm automatic rifle. Accurate and reliable; a favorite of special forces.',
    brief = 'A modular 5.56mm weapon system designed by Eugene Stoner after he left ArmaLite and '
      .. 'built by Cadillac Gage: one receiver could be set up as a carbine, a rifle or a machine gun. '
      .. 'The Navy SEALs and some Marine and Army recon units took it to Vietnam. More demanding to '
      .. 'maintain than the M16, but accurate and steady in automatic fire.',
  },
  {
    tag = 'stonerLMG', name = 'Stoner LMG', autoRPM = 600, range = 350, like = 'fg42', unlock = 3,
    sound = 'reconStoner63Shot', bulk = 12, feed = 'belt',
    mags = { { rounds = 150, tag = 'stonerLMG' } }, defaultMag = 150,
    rackScale = 3, crop = { 5, 14, 113, 31 }, rests = { { 37, 14 }, { 91, 17 } },
    title = 'Machine gun, light, 5.56mm, Stoner 63A',
    text = 'Stoner LMG, 5.56mm. Belt-fed automatic fire with a heavier load.',
    brief = 'Eugene Stoner designed the 63 series at Cadillac Gage in the early 1960s. Turning the rifle'
      .. ' receiver upside down put the gas system below the barrel and left room on top for a belt '
      .. 'feed. In Vietnam the Navy SEALs took a particular liking to the 63A light machine gun. A '
      .. 'drum slung under the gun held a 150-round belt of 5.56mm ammunition, giving a small patrol '
      .. 'considerable firepower in a very light package.',
  },
  {
    tag = 'xm177', name = 'XM177', range = 325, like = 'm2CarbineA1', unlock = 4, sound = 'reconXM177Shot',   -- full auto, the M2A1's stats
    mags = { { rounds = 20, tag = 'xm177' }, { rounds = 30, tag = 'xm177_30' } }, defaultMag = 20,
    rackScale = 3, crop = { 5, 44, 118, 47 }, rests = { { 35, 20 }, { 100, 25 } },
    title = 'Submachine gun, 5.56mm, XM177E2 (Colt Commando)',
    text = 'XM177E2 "Colt Commando", 5.56mm carbine. Short and handy; loud, with less range.',
    brief = 'Colt\'s shortened M16 with a telescoping stock and a long moderator on its 11.5-inch '
      .. 'barrel, issued from 1967 to Special Forces, MACV-SOG and LRRP teams who needed a compact '
      .. 'weapon for helicopter work and close jungle fighting. The short barrel costs range and '
      .. 'velocity and makes a fierce muzzle flash and report.',
  },
  {
    tag = 'm60', name = 'M60', like = 'm1919', unlock = 5, sound = 'reconM60Shot',
    mags = { { rounds = 200, tag = 'm60' } }, defaultMag = 200,
    feed = 'belt', rackScale = 3, crop = { 3, 1, 120, 52 }, rests = { { 32, 25 }, { 98, 25 } },
    attach = { { key = 'barrel', label = 'Barrel', options = {
      { id = 'none', name = 'Standard' },
      { id = 'cut', name = 'Cut-down', topRows = 81, cropLeft = 10, cropRight = 103,
        capacity = 400, noSpares = true, recoil = 1, bulk = -1 },
    } } },
    title = 'Machine gun, 7.62mm, M60',
    text = 'M60, 7.62mm belt-fed machine gun. A lot of firepower; heavy and slow to handle.',
    brief = 'The US Army\'s general purpose machine gun from 1957, borrowing from the German FG 42 '
      .. 'and MG 42 and fed from a belt of 7.62mm NATO. Nicknamed "the Pig" by the grunts who carried '
      .. 'it, it gave a squad its base of fire in Vietnam. Recon teams sometimes carried one to break '
      .. 'contact. The cut-down version carries one 400-round belt and no spares. It kicks harder and is less accurate.',
  },
  {
    tag = 'swedishK', name = 'Swedish K', like = 'sten', unlock = 5,
    autoRPM = 600, range = 200, bulk = 6, recoilDelta = -3,
    defaultMag = 36, mags = { { tag = 'swedishK', rounds = 36, jamPercent = 0.3 } },
    artPrefix = 'side_', rackScale = 5, crop = { 6, 5, 66, 23 }, rests = { { 9, 6 }, { 52, 9 } },
    attach = { { key = 'muzzle', label = 'Muzzle', options = {
      { id = 'none', name = 'None' },
      { id = 'supp', name = 'Suppressor', requires = 'suppressor', sound = 'reconM16sShot',
        completeArt = true, cropLeft = 0, cropRight = 83 },
    } } },
    title = 'Submachine gun, 9mm, Carl Gustaf m/45',
    text = 'Swedish K, 9mm submachine gun. Reliable, with a light kick and a 36-round magazine.',
    brief = 'Adopted by the Swedish Army in 1945, the Carl Gustaf m/45 took its American nickname '
      .. 'from the Swedish word kulsprutepistol. In Vietnam the Swedish K was a favorite of Navy '
      .. 'SEALs and men working for the CIA. Its straight 36-round magazine fed reliably in mud '
      .. 'and sand. The slow, even beat of the gun and its light recoil made it easy to keep a '
      .. 'short burst on target. Suppressed versions saw service on clandestine patrols.',
  },
  {
    tag = 'browningAuto5', name = 'Browning Auto 5', like = 'shotgun', action = 'semi', unlock = 5,
    defaultMag = 5, mags = { { tag = 'browningAuto5', rounds = 5 } },
    artPrefix = 'side_', rackScale = 4, crop = { 0, 0, 91, 23 }, rests = { { 32, 10 }, { 76, 17 } },
    title = 'Shotgun, 12 gauge, Browning Auto 5',
    text = 'Browning Auto 5, 12-gauge semi-automatic shotgun. Quick follow-up shots at close range.',
    brief = 'John Browning designed the Auto 5 at the turn of the century. First made in Belgium '
      .. 'by Fabrique Nationale, the gun was known to generations of duck hunters by the hump '
      .. 'at the rear of its receiver. The British SAS carried it on jungle patrols in Malaya. '
      .. 'In Vietnam the Auto 5 was a rare sight. Some American troops reportedly wrote home '
      .. 'for one. Its long-recoil action let a point man fire a second shot without working a pump.',
  },
}
-- Original Flash inventory IDs. Keep the Steam game behaviour templates.
RECON_WEAPONS.flash={[100]='ak47'}
do
  local captures={
    {91,'vcPps43','PPS-43','tommy',35,44},
    {92,'vcMat49s','MAT-49S','m3',32,49},
    {93,'vcSvd','SVD','g43',10,62},
    {94,'vcMusket','Musket','g43',1,64},
    {95,'vcBaikal','SxS shotgun','g43',2,59},
    {96,'vcMosin','Mosin-Nagant','g43',5,62},
    {97,'vcRpd','RPD','m1919',100,58},
    {98,'vcMat49','MAT-49','m3',32,40},
    {99,'vcSks','SKS','g43',10,55},
  }
  -- The two supports are measured from the top left of the 68 x 32 crop.
  -- rack supports (from the top left of the 68 x 32 crop), then the armory texts
  local display={
    [91]={14,7,56,10,artPrefix='side_',rackScale=4,crop={0,3,72,28},title='Submachine gun, 7.62mm, PPS-43',
      text='PPS-43, 7.62mm submachine gun. Compact and fast firing, short ranged.',
      brief='Designed by Alexei Sudayev and built inside besieged Leningrad from 1942, the PPS-43 '
        ..'is stamped steel with a folding stock: cheap, light and quick to make. It fires the '
        ..'7.62x25mm Tokarev pistol round from a curved 35-round magazine. China copied it as the '
        ..'Type 54, and Soviet and Chinese guns reached Main Force and local units alike.'},
    [92]={27,8,68,8,variantOnly=true,artPrefix='side_',rackScale=4,crop={12,39,81,30},title='Submachine gun, 9mm, MAT-49 (suppressed)',
      text='MAT-49, suppressed submachine gun. Quiet, compact, short ranged.',
      brief='A MAT-49 with a long suppressor in place of its barrel shroud, as carried by the '
        ..'counter-recon teams that hunted American patrols on the infiltration routes. Captured '
        ..'French guns were reworked in Viet Minh and Viet Cong workshops, and a quiet weapon gave '
        ..'its owner the first shot in an ambush. The suppressor cuts its report at the cost of '
        ..'range and extra weight.'},
    [93]={32,15,85,24,artPrefix='side_',rackScale=4,crop={0,0,104,27},title='Rifle, 7.62mm, sniper, SVD',
      text='SVD Dragunov, 7.62mm sniper rifle. Scoped, semi-automatic, ten rounds.',
      brief='Yevgeny Dragunov\'s semi-automatic sniper rifle, adopted by the Soviet Army in 1963 '
        ..'with the PSO-1 telescopic sight. It fires the full-power 7.62x54R round from a 10-round '
        ..'magazine. Few if any reached Vietnam during the war, where enemy snipers mostly used '
        ..'scoped Mosin-Nagants, but in Recon it marks the enemy\'s best marksmen.'},
    [94]={32,10,78,14,artPrefix='side_',rackScale=4,crop={0,0,103,23},title='Musket, muzzle-loading',
      text='Muzzle-loading musket. One shot, then a long reload.',
      brief='Old muzzle-loading long guns, some from the French colonial years and some made by '
        ..'village smiths, hung in Vietnamese homes for hunting and for driving off thieves. Early '
        ..'in the war local guerrillas fought with whatever they had, and a musket loaded with '
        ..'scrap and black powder still kills at close range. One shot, then a long reload.'},
    [95]={32,7,78,17,artPrefix='side_',rackScale=4,crop={0,0,91,23},
      title='SxS shotgun, break action',
      text='SxS shotgun. Two shots before the barrels must be broken open to reload.',
      brief='The two barrels of this sporting gun sit side by side and hinge down together to '
        ..'expose the chambers. In the early years of the war in Vietnam, local guerrillas often '
        ..'carried whatever hunting arms they could find. A load of buckshot was dangerous at '
        ..'the width of a village lane, but the gun had little reach across an open paddy.'},
    [96]={24,9,73,18,artPrefix='side_',rackScale=4,crop={8,37,90,23},
      attach={{key='optic',label='Optic',options={
        {id='none',name='Iron sights'},
        {id='pu',name='PU scope',weaponTag='vcMosinPU',requires='scopes'},
      }}},
      title='Rifle, 7.62mm, Mosin-Nagant',
      text='Mosin-Nagant, 7.62mm bolt-action rifle. Slow, but powerful and accurate.',
      brief='The Russian Empire\'s service rifle of 1891, made by the millions through two world '
        ..'wars as the M1891/30 rifle and the M44 carbine. China built the carbine as the Type 53, '
        ..'and both reached the NVA and the Viet Cong in large numbers. A five-round bolt action, '
        ..'slow to fire but powerful and accurate; with a PU scope it was the enemy\'s standard '
        ..'sniper rifle in Vietnam.'},
    [97]={28,10,78,17,artPrefix='side_',rackScale=4,crop={2,34,96,36},
      attach={{key='barrel',label='Barrel',options={
        {id='none',name='Standard'},
        {id='cut',name='Cut-down',topRows=69,cropLeft=24,rangeDelta=-50,bulk=-6},
      }}},
      title='Machine gun, light, 7.62mm, RPD',
      text='RPD, 7.62mm belt-fed light machine gun.',
      brief='Vasily Degtyaryov\'s light machine gun, adopted by the Soviet Army around 1953 and '
        ..'chambered for the same 7.62x39mm round as the AK and SKS. It feeds from a 100-round '
        ..'belt carried in a drum under the gun and fires from a folding bipod. China built it '
        ..'as the Type 56 light machine gun, and it was the base of fire of the NVA infantry '
        ..'squad. Recon teams cut down captured RPDs for their point and tail men.'},
    [98]={14,7,55,8,artPrefix='side_',rackScale=4,crop={25,39,68,30},
      attach={{key='muzzle',label='Muzzle',options={
        {id='none',name='Standard'},
        {id='supp',name='Suppressor',weaponTag='vcMat49s',requires='suppressor'},
      }}},
      title='Submachine gun, 9mm, MAT-49',
      text='MAT-49, 9mm submachine gun. Compact and reliable, short ranged.',
      brief='The French Army\'s submachine gun from 1949, made by the Manufacture d\'Armes de Tulle. '
        ..'Its 32-round magazine folds forward under the barrel for carrying, and a grip safety '
        ..'keeps it from firing if dropped. Thousands were captured from the French in Indochina, '
        ..'and Viet Minh workshops rebarrelled many of them for the Soviet 7.62x25mm round.'},
    [99]={33,10,72,17,artPrefix='side_',rackScale=4,crop={12,40,86,21},title='Carbine, 7.62mm, SKS',
      text='SKS, 7.62mm semi-automatic carbine. Ten rounds, accurate and reliable.',
      brief='Sergei Simonov\'s semi-automatic carbine, adopted by the Soviet Army after the Second '
        ..'World War and the first to fire the 7.62x39mm round. It loads from stripper clips into '
        ..'a fixed 10-round magazine and carries a folding bayonet. China made it as the Type 56 '
        ..'carbine, and until AKs were plentiful it was the most common rifle of the Viet Cong and '
        ..'the NVA.'},
  }
  for _,row in ipairs(captures) do
    local id,tag,label,template,n,width=unpack(row)
    RECON_WEAPONS.flash[id]=tag
    local info=display[id]
    table.insert(RECON_WEAPONS.enemy,{
      tag=tag,name=label,like=template,autoRPM=(tag=='vcMat49' or tag=='vcMat49s') and 600 or nil,defaultMag=n,mags={{tag=tag,rounds=n}},
      title=info.title,text=info.text,brief=info.brief,
      sound=id==92 and 'reconM16sShot' or nil,
      variantOnly=info.variantOnly,attach=info.attach,artPrefix=info.artPrefix,rackScale=info.rackScale,
      crop=info.crop or {16,34,68,32},rests={{info[1],info[2]},{info[3],info[4]}}
    })
  end
  -- Additional captures use their full-size side art in the folder and on
  -- the rack. Coordinates are measured from the cropped sprite's top left.
  local ak = RECON_WEAPONS.enemy[1]
  local additions={
    {tag='madsen',name='Madsen M/50',like='sten',autoRPM=550,range=200,bulk=5,recoilDelta=-2,
      defaultMag=32,mags={{tag='madsen',rounds=32,jamPercent=0.6}},
      crop={8,6,64,22},rests={{8,4},{51,6}},grip={42,10},
      title='Submachine gun, 9mm, Madsen M/50',
      text='Madsen M/50, 9mm submachine gun. Compact, with a steady rate of fire and little kick.',
      brief='The Danish firm Dansk Industri Syndikat introduced its first postwar submachine gun '
        ..'in 1946. The M/50 had a receiver made of two pressed steel halves that opened like a book. '
        ..'With the wire stock folded against the side it made a handy traveling companion. '
        ..'A rare sight in Vietnam, one turned up at the Da Nang air terminal slung over the '
        ..'shoulder of a man in civilian clothes. He declined to say where he got it.'},
    {tag='mac10',name='MAC-10',like='m3',autoRPM=1100,range=150,bulk=5,recoilDelta=-2,
      defaultMag=30,mags={{tag='mac10',rounds=30,jamPercent=0.8}},
      crop={16,14,32,26},rests={{5,9},{26,10}},grip={33,20},
      attach={{key='muzzle',label='Muzzle',options={
        {id='none',name='None'},
        {id='supp',name='Suppressor',requires='suppressor',sound='reconM16sShot',
          completeArt=true,cropLeft=5,cropRight=63},
      }}},
      title='Submachine gun, cal .45, Ingram M10',
      text='MAC-10, .45 caliber submachine gun. Compact and very fast firing.',
      brief='Gordon Ingram designed the Model 10 in the 1960s. The magazine went up through '
        ..'the pistol grip and the bolt rode over the barrel, making the gun little longer '
        ..'than a service pistol with its stock collapsed. In Vietnam, Mitch WerBell used '
        ..'early Ingrams to demonstrate his SIONICS suppressors. The .45 model took a modified '
        ..'30-round magazine from the M3 grease gun and could empty it in under two seconds.'},
    {tag='vcVz58',name='VZ 58',like=ak.like,sound=ak.sound,defaultMag=ak.defaultMag,
      mags={{tag='vcVz58',rounds=ak.defaultMag,jamPercent=0.4}},
      recoilDelta=-3,bulkDelta=-1,crop={0,0,100,34},rests={{32,11},{82,19}},grip={56,9},
      title='Rifle, 7.62mm, VZ 58',
      text='VZ 58, 7.62mm assault rifle. Lighter than the AK-47 with less recoil.',
      brief='Adopted by Czechoslovakia in 1958, the VZ 58 was the work of Czech designer '
        ..'Jiri Cermak. A few came home from Vietnam as war trophies. The curved magazine '
        ..'and the shape of the front sight make it easy to mistake for a Kalashnikov. '
        ..'Both rifles fire the same 7.62x39mm cartridge, but the Czech rifle has a different '
        ..'action and its light alloy magazine will not fit the AK.'},
    {tag='vcPpsh41',name='PPSh-41',like='ppsh41',range=175,defaultMag=35,
      mags={{tag='vcPpsh41',rounds=35,jamPercent=0.8,magSprite='mp40Mag'},
            {tag='vcPpsh41_71',rounds=71,bulkDelta=2,jamPercent=1.8,feed='drum'}},
      crop={1,3,70,27},rests={{11,9},{54,16}},grip={45,46},
      title='Submachine gun, 7.62mm, PPSh-41',
      text='PPSh-41, 7.62mm submachine gun. Fast firing, with a short effective range.',
      brief='Designed by Georgy Shpagin for the Red Army, the PPSh-41 used stamped steel parts '
        ..'that Soviet factories could turn out by the million during the Second World War. '
        ..'In Vietnam the North Vietnamese carried both Soviet guns and the Chinese Type 50 copy. '
        ..'The curved box holds 35 rounds. The familiar 71-round drum gives the gunner twice as '
        ..'much ammunition at hand, but adds weight and is more prone to feed trouble.'},
    {tag='vcRp46',name='RP-46',like='m1919',defaultMag=250,feed='belt',
      crop={2,32,93,24},rests={{28,16},{78,16}},topCentre={44,59},grip={50,43},
      title='Machine gun, 7.62mm, RP-46',
      text='RP-46 belt-fed machine gun. Heavy, with a long burst and a large ammunition supply.',
      brief='Adopted by the Soviet Army in 1946 as a company machine gun. A heavier barrel and a '
        ..'removable belt feed allowed the wartime DPM to sustain longer bursts. With the feed unit '
        ..'removed it could still take the old 47-round pans. In Vietnam the NVA and Viet Cong used '
        ..'the RP-46 alongside the lighter RPD. The two guns took different ammunition. The RP-46 '
        ..'fired the full-length 7.62mm rifle cartridge from a 250-round belt.'},
    {tag='vcDp',name='DP-27',like='bren',defaultMag=47,feed='pan',magSprite='ammoPan',
      crop={2,38,97,17},rests={{30,12},{83,13}},topCentre={44,59},grip={50,43},
      title='Light machine gun, 7.62mm, DP-27',
      text='DP-27 light machine gun. Pan-fed and lighter than the RP-46.',
      brief='Vasily Degtyaryov designed this light machine gun for the Red Army in the 1920s. It served '
        ..'as the standard Soviet squad automatic weapon through the Second World War. In Vietnam the Viet'
        ..' Cong still carried the old Degtyaryov alongside newer belt-fed guns. Its broad, flat pan'
        ..' makes it easy to recognize from above. Each pan holds 47 rounds of the same'
        ..' rimmed 7.62mm cartridge as the Mosin-Nagant rifle.'},
    {tag='vcMosinPU',variantOnly=true,name='Mosin PU',like='scopedK98',defaultMag=5,
      crop={3,33,95,27},rests={{27,12},{77,20}},topCentre={44,60},grip={50,43},
      title='Sniper rifle, 7.62mm, Mosin-Nagant PU',
      text='Mosin-Nagant with a PU scope. Long range, bolt action.',
      brief='The short PU telescope sits above the receiver of this Mosin-Nagant. A turned-down '
        ..'bolt handle clears the sight as the rifleman works the action. The scope gives a '
        ..'marksman a better view down a trail or across a clearing. The magazine holds five '
        ..'rounds and the bolt must be worked after every shot.'},
  }
  for _,w in ipairs(additions) do
    w.artPrefix,w.rackScale='side_',4
    w.mags=w.mags or {{tag=w.tag,rounds=w.defaultMag}}
    RECON_WEAPONS.enemy[#RECON_WEAPONS.enemy+1]=w
  end
end
for _, list in ipairs({ RECON_WEAPONS, RECON_WEAPONS.enemy, RECON_WEAPONS.extra }) do
  for _, w in ipairs(list) do
    reconWeaponByTag[w.tag] = w
    if not w.vanilla then
      for _, m in ipairs(w.mags or { { tag = w.tag } }) do
        reconVariants[m.tag] = { base = w, rounds = m.rounds, magTag = m.tag, magazine = m, opts = {} }
      end
    end
  end
end

-- Pistols: the sidearm every soldier carries (art and sounds from the old
-- Recon flash game). unlock: the career rank that puts it in the armory (on
-- the pistol rack along the top of the wall) and in the squad folder's
-- pistol folder. Built from the M1 Carbine, then given their own stats; no
-- bulk, and a soldier never runs out of pistol rounds.
squad.PISTOLS = {
  { tag = 'colt1903', unlock = 1, name = 'Colt M1903', sound = 'reconHiPowerShot', crop = { 37, 40, 27, 20 },
    stats = { ammo = 8, range = 160, damage = 35, recoil = 3, jam = 2 },
    title = 'Pistol, cal .32, Colt M1903 Pocket Hammerless',
    text = 'Colt M1903, .32 caliber pocket pistol. Small and light; weak rounds.',
    brief = 'A slim .32 ACP pocket pistol designed by John Browning and made by Colt until 1945. The '
      .. 'Army issued it to general officers, and old ones were still carried in Vietnam as a light '
      .. 'last-ditch weapon.' },
  { tag = 'm10revolver', unlock = 1, name = 'S&W Model 10', sound = 'reconColt1911Shot', crop = { 33, 40, 34, 23 },
    stats = { ammo = 6, range = 170, damage = 50, recoil = 6, jam = 0 },
    title = 'Revolver, cal .38, Smith & Wesson Model 10',
    text = 'Smith & Wesson Model 10, .38 Special revolver. Six rounds; it never jams.',
    brief = 'The Military & Police revolver, made by Smith & Wesson since 1899. The Air Force and Navy '
      .. 'issued .38s to aircrew, and Army helicopter crews and tunnel rats carried them in Vietnam. '
      .. 'Slow to reload, but it never jams.' },
  { tag = 'coltCommander', unlock = 3, name = 'Colt Commander', sound = 'reconColtCommanderShot', crop = { 34, 40, 32, 26 },
    stats = { ammo = 7, range = 160, damage = 60, recoil = 8, jam = 2 },
    title = 'Pistol, cal .45, Colt Commander',
    text = 'Colt Commander, .45 caliber pistol. A shorter, lighter 1911; a little less range.',
    brief = 'Colt\'s shortened 1911 with an aluminium frame and a 4.25-inch barrel, introduced in 1950 '
      .. 'as a lighter pistol for officers. Privately bought Commanders found their way into the '
      .. 'holsters of advisers and Special Forces men in Vietnam.' },
  { tag = 'hiPower', unlock = 3, name = 'Browning Hi-Power', sound = 'reconHiPowerShot', crop = { 34, 40, 32, 21 },
    stats = { ammo = 13, range = 180, damage = 45, recoil = 5, jam = 2 },
    title = 'Pistol, 9mm, Browning Hi-Power',
    text = 'Browning Hi-Power, 9mm pistol. Thirteen rounds in the magazine; light recoil.',
    brief = 'The last design of John Browning, finished by Dieudonne Saive at FN Herstal in 1935. Its '
      .. 'double-stack 13-round magazine made it popular with special operations units, and MACV-SOG '
      .. 'teams carried them, often with a suppressor, across the border.' },
  { tag = 'colt1911', unlock = 4, name = 'M1911A1', sound = 'reconColt1911Shot', crop = { 33, 40, 35, 22 },
    stats = { ammo = 7, range = 180, damage = 60, recoil = 7, jam = 2 },
    title = 'Pistol, cal .45, M1911A1',
    text = 'M1911A1, .45 caliber pistol. Standard issue sidearm; heavy rounds that stop a man.',
    brief = 'John Browning\'s .45 automatic, adopted by the US Army in 1911 and improved as the M1911A1 '
      .. 'in 1924. The standard American sidearm through two world wars, Korea and Vietnam, carried '
      .. 'by officers, machine gunners, radiomen and tunnel rats. Seven rounds of .45 ACP.' },
}
squad.PISTOL, squad.PISTOL_DEFAULT = {}, 'colt1903'
-- the career rank of the player's profile (also during a mission)
function squad.careerRank()
  local p = (session and session.profile) or currentPlayer()
  return p and type(p.reconCareer) == 'table' and num(p.reconCareer.rank, 1) or 1
end
function squad.pistolsUnlocked(rank)
  rank = rank or squad.careerRank()
  local list = {}
  for _, w in ipairs(squad.PISTOLS) do if num(w.unlock, 1) <= rank then list[#list + 1] = w end end
  return list
end
function squad.pistolsAt(rank)
  local list = {}
  for _, w in ipairs(squad.PISTOLS) do if num(w.unlock, 1) == rank then list[#list + 1] = w end end
  return list
end
for _, w in ipairs(squad.PISTOLS) do
  w.like, w.pistol = 'm1Carbine', true
  w.mags, w.defaultMag = { { rounds = w.stats.ammo, tag = w.tag } }, w.stats.ammo
  squad.PISTOL[w.tag] = w
  reconVariants[w.tag] = { base = w, rounds = w.stats.ammo, magTag = w.tag, opts = {} }
end

-- the game tag for a weapon with a given magazine
-- the armory for this profile: the M16, the weapons its career rank has
-- unlocked, and the captured equipment awarded by cards
RECON_WEAPONS.base = RECON_WEAPONS[1]
function squad.weaponsAt(rank)
  local list = {}
  for _, w in ipairs(RECON_WEAPONS.extra) do if num(w.unlock, 1) == rank then list[#list + 1] = w end end
  return list
end
-- Preserve captured variants previously awarded as standalone weapons.
function squad.migrateVariantUnlocks(p)
  local u=p and p.reconUnlocks
  if type(u)~='table' then return end
  if u.vcMat49s then
    u.vcMat49,u.suppressor,u.vcMat49s=true,true,nil
  end
  if u.vcMosinPU then
    u.vcMosin,u.scopes,u.vcMosinPU=true,true,nil
  end
end
function squad.syncWeapons(p)
  squad.migrateVariantUnlocks(p)
  local rank = p and type(p.reconCareer) == 'table' and num(p.reconCareer.rank, 1) or 1
  local want = { RECON_WEAPONS.base }
  for _, w in ipairs(RECON_WEAPONS.extra) do
    if num(w.unlock, 1) <= rank then want[#want + 1] = w end
  end
  if p and type(p.reconUnlocks)=='table' then
    for _,w in ipairs(RECON_WEAPONS.enemy) do
      if not w.variantOnly and p.reconUnlocks[w.tag] then want[#want+1]=w end
    end
  end
  local same = #want == #RECON_WEAPONS
  for i = 1, #want do if RECON_WEAPONS[i] ~= want[i] then same = false end end
  if same then return end
  for i = #RECON_WEAPONS, 1, -1 do RECON_WEAPONS[i] = nil end
  for i, w in ipairs(want) do RECON_WEAPONS[i] = w end
end

local function variantTag(w, rounds)
  for _, m in ipairs(w.mags or {}) do if m.rounds == rounds then return m.tag end end
  return w.tag
end

function attachOption(w, key, id)
  for _, slot in ipairs(w.attach or {}) do
    if slot.key == key then
      for _, o in ipairs(slot.options) do if o.id == id then return o end end
    end
  end
  return nil
end

function registerVariant(tag, v)
  local txt = v.base.text
  if v.rounds then txt = txt .. ' ' .. v.rounds .. '-round '..(v.magazine and v.magazine.feed or v.base.feed or 'magazine')..'.' end
  for _, o in ipairs(v.opts) do txt = txt .. ' ' .. o.name .. '.' end
  rawset(_G, 'weaponText_' .. tag, txt)
  local QW = _G.QM and _G.QM.Weapons
  if QW and QW.set then pcall(QW.set, tag, { like = v.base.like }) end
end

-- draws a magazine sprite and attachment layers into one new image
local function layered(base, layers, topRows, topStart)
  local w, h = base:getDimensions()
  local c = love.graphics.newCanvas(w, h)
  love.graphics.push('all')
  love.graphics.setCanvas(c)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.origin()
  love.graphics.setBlendMode('alpha')
  love.graphics.setColor(1, 1, 1, 1)
  if topRows or topStart then
    -- Trim a barrel or stock without moving the grip on the canvas.
    local y = topStart or 0
    love.graphics.setScissor(0,y,w,(topRows or h)-y)
  end
  love.graphics.draw(base, 0, 0)
  for _, l in ipairs(layers) do
    local r = l.region
    if r then
      local quad = love.graphics.newQuad(r.x, r.y, r.w, r.h, l.image:getDimensions())
      love.graphics.draw(l.image, quad, r.dx, r.dy)
    else
      love.graphics.draw(l.image, 0, 0)
    end
  end
  love.graphics.pop()
  local img = love.graphics.newImage(c:newImageData())
  pcall(function() img:setFilter(base:getFilter()) end)
  return img
end

local function buildArt(tag, v)
  -- Complete side sprites are already loaded under the attachment tag.
  local first = v.opts[1]
  if first and first.completeArt then return end
  local topRows = first and first.topRows
  local prefixes = (v.base.completeSide or topRows or (first and first.completeSide)) and {'top_'} or {'side_', 'top_', 'reconArt_'}
  for _, prefix in ipairs(prefixes) do
    local base = rawget(_G, prefix .. v.magTag)
    if type(base) == 'userdata' then
      local layers = {}
      for _, o in ipairs(v.opts) do
        local l = o.layer and rawget(_G, prefix .. o.layer)
        if type(l) == 'userdata' then layers[#layers + 1] = { image = l, region = o.region } end
      end
      local ok, img = pcall(layered, base, layers, topRows, first and first.topStart)
      rawset(_G, prefix .. tag, ok and img or base)
      if not ok then log('could not draw ' .. prefix .. tag .. ': ' .. tostring(img)) end
    end
  end
end

-- the game tag for a soldier's weapon setup {rounds, muzzle, under, ...};
-- attachment builds get their stats and sprites made here, once
function squad.optionLock(w,key,o)
  local need=o.requires
  if key=='rounds' and o.rounds and o.rounds>(w.defaultMag or o.rounds) then need='extendedMags'
  elseif key=='under' and o.id~='none' then need='m203'
  elseif o.id=='supp' or o.id=='suppressor' then need='suppressor' end
  if not need then return end
  local p=(session and session.profile) or currentPlayer()
  if need=='scopes' or need=='suppressor' then squad.migrateVariantUnlocks(p) end
  if not (p and p.reconUnlocks and p.reconUnlocks[need]) then return need end
end

function squad.isSuppressed(tag)
  return tag=='vcMat49s' or (type(tag)=='string' and tag:find('_supp',1,true)~=nil)
end

function squad.checkSetup(w,cfg)
  if w.tag=='vcBaikal' and cfg.rounds==1 then cfg.rounds=w.defaultMag end
  -- Preserve the extended magazine selection on older profiles.
  if w.tag=='m14e2' and cfg.rounds==30 then cfg.rounds=40 end
  if squad.optionLock(w,'rounds',cfg) then cfg.rounds=w.defaultMag end
  for _,slot in ipairs(w.attach or {}) do
    local o=attachOption(w,slot.key,cfg[slot.key])
    if not o or squad.optionLock(w,slot.key,o) then cfg[slot.key]='none' end
  end
end

local function buildSetup(w, cfg)
  local magTag = variantTag(w, cfg.rounds)
  local tag, opts, rounds = magTag, {}, cfg.rounds
  for _, slot in ipairs(w.attach or {}) do
    local o = attachOption(w, slot.key, cfg[slot.key])
    if o and o.id ~= 'none' then
      if o.weaponTag then
        -- Keep the native weapon and top view. Mount its optic on the replacement stock once.
        if o.sideRegion then
          local key = 'side_' .. o.weaponTag
          local base, source = rawget(_G,'side_' .. w.tag), rawget(_G,key)
          if base and source and source ~= o.cachedSide then
            local ok, img = pcall(layered, base, {{image=source,region=o.sideRegion}})
            if ok then
              o.cachedSide = img
              rawset(_G,key,img)
            else
              log('Could not mount scope on '..key..': '..tostring(img))
            end
          end
        end
        return o.weaponTag
      end
      tag = tag .. '_' .. o.id
      opts[#opts + 1] = o
      rounds = o.capacity or rounds
    end
  end
  if w.vanilla and tag == w.tag then return tag end
  if not reconVariants[tag] then
    local source = reconVariants[magTag]
    local v = { base = w, rounds = rounds, magTag = magTag, opts = opts,
      magazine = source and source.magazine }
    reconVariants[tag] = v
    registerVariant(tag, v)
    buildArt(tag, v)
  end
  return tag
end

function reconBuild(w,cfg)
  squad.checkSetup(w,cfg)
  return buildSetup(w,cfg)
end

-- Agency issue ignores armory unlocks and uses a single mission-seeded roll.
function squad.agentWeapon(roll)
  local tag=roll<=65 and 'swedishK' or roll<=85 and 'madsen' or 'mac10'
  if (roll>40 and roll<=65) or (roll>85 and roll<=95) then
    local w=reconWeaponByTag[tag]
    return buildSetup(w,{rounds=w.defaultMag,muzzle='supp'})
  end
  return tag
end

-- Enemy gear is independent of the player's rank and attachment cards.
-- Roll each slot uniformly, including its standard option. Explicit
-- specialist tags (Mosin PU and MAT-49S) are already complete weapons.
function squad.enemyWeapon(tag)
  if tag=='vcRpd' then return tag end
  local w=reconWeaponByTag[tag]
  if not w or (not w.attach and #(w.mags or {})<2) then return tag end
  local cfg={rounds=w.defaultMag}
  if w.mags and #w.mags>1 then cfg.rounds=w.mags[love.math.random(1,#w.mags)].rounds end
  for _,slot in ipairs(w.attach or {}) do
    cfg[slot.key]=slot.options[love.math.random(1,#slot.options)].id
  end
  return buildSetup(w,cfg)
end

function installWeapons()
  for tag, v in pairs(reconVariants) do registerVariant(tag, v) end
  local native = rawget(_G, 'weaponCreator')
  if type(native) == 'function' then
    _G.weaponCreator = function(weapon, tag, ...)
      local v = reconVariants[tag]
      if v and type(weapon) == 'table' then
        local ret = native(weapon, v.base.like, ...)     -- the vanilla weapon's stats
        weapon.tag = tag
        if v.base.action then weapon.action = v.base.action end
        if v.base.autoRPM then weapon.action, weapon.rofTime = 'auto', 60 / v.base.autoRPM end
        if v.base.bulk then weapon.bulk = v.base.bulk end
        if v.base.recoilDelta then weapon.recoil = weapon.recoil + v.base.recoilDelta end
        if v.base.bulkDelta then weapon.bulk = weapon.bulk + v.base.bulkDelta end
        if v.base.range then weapon.range = v.base.range end
        local mag = v.magazine
        if mag and mag.bulkDelta then weapon.bulk = weapon.bulk + mag.bulkDelta end
        -- Vanilla tests randNbr(1000) < jam, with rolls starting at 1.
        if mag and mag.jamPercent then weapon.jam = 10 * mag.jamPercent + 1 end
        weapon.magSprite = (mag and mag.magSprite) or v.base.magSprite or weapon.magSprite
        if v.rounds then weapon.ammo, weapon.maxAmmo = v.rounds, v.rounds end
        local snd = v.base.sound
        for i = #v.opts, 1, -1 do                        -- muzzle first, then underbarrel
          local o = v.opts[i]
          if o.sound then snd = o.sound end
          if o.range and weapon.range then weapon.range = math.floor(weapon.range * o.range + 0.5) end
          if o.rangeDelta and weapon.range then weapon.range = weapon.range + o.rangeDelta end
          if o.recoil then weapon.recoil = weapon.recoil + o.recoil end
          if o.bulk and weapon.bulk then weapon.bulk = weapon.bulk + o.bulk end
        end
        if squad.isSuppressed(tag) then
          weapon.range = weapon.range - 25
          weapon.bulk = weapon.bulk + 1
        end
        if snd and rawget(_G, snd) ~= nil then weapon.sound = snd end
        if v.base.pistol then
          for k, val in pairs(v.base.stats) do weapon[k] = val end
          weapon.maxAmmo, weapon.bulk, weapon.action, weapon.rgCapable = weapon.ammo, 0, 'semi', 0
        end
        return ret
      end
      return native(weapon, tag, ...)
    end
  else
    log('weaponCreator not found: Recon weapons are not available.')
  end
end

-- a weapon's stats as the game builds them
function weaponStats(tag)
  if type(weaponCreator) ~= 'function' then return nil end
  local t = {}
  local ok = pcall(weaponCreator, t, tag)
  -- Count integer rolls in [1,1000] strictly below the native threshold.
  if ok and type(t.jam)=='number' then
    t.jamPercent=clamp(math.ceil(t.jam)-1,0,1000)/10
  end
  return ok and t or nil
end

-- the side sprite as image + quad of its pixels (nil if the art did not load);
-- tag: a magazine variant's or build's tag, default the weapon's own
function weaponArt(w, tag)
  tag = tag or w.tag
  local variant = reconWeaponByTag[tag]
  if variant and variant.variantOnly then w = variant end
  local img = rawget(_G, (w.artPrefix or 'reconArt_') .. tag)
  if type(img) ~= 'userdata' then return nil end
  w.quads = w.quads or {}
  local q = w.quads[tag]
  if not q or q.img ~= img then
    pcall(function() img:setFilter('nearest', 'nearest') end)
    local v = reconVariants[tag]
    local crop = (v and v.opts[1] and v.opts[1].crop) or w.crop
    local x0, x1 = crop[1], crop[1] + crop[3]
    for _, o in ipairs(v and v.opts or {}) do
      if o.cropX then x0 = math.min(x0, o.cropX) end
      if o.cropLeft then x0 = o.cropLeft end
      if o.cropRight then x1 = o.cropRight end
    end
    local iw, ih = img:getDimensions()
    q = { img = img, quad = love.graphics.newQuad(x0, crop[2], x1 - x0, crop[4], iw, ih), w = x1 - x0, h = crop[4] }
    w.quads[tag] = q
  end
  return img, q.quad, q.w, q.h
end

end
do  -- src/campaign/situation.lua
local situationRules={
  {'vcSupplyStatus','Readiness','Changes starting and maximum health for each enemy soldier, and adds 1 to his combat skill per %.','Fresh supplies arrived at enemy camps.'},
  {'vcTroopStatus','Troop strength','Changes the number of men available to the quick reaction force.','New recruits have reached the district.'},
  {'vcWeaponStatus','Weapon quality','Each point adds 1% to automatic weapon weights for VC and NVA. Sniper, Counter-LURP and random US rolls stay fixed.','A shipment of new equipment crossed the border.'},
  {'vcCommsStatus','Communications','Changes how often enemy commanders issue orders.','New relay stations are on the air.'},
  {'vcRoadStatus','HCM trail','Changes how quickly enemy reinforcements arrive after a call.','Crews have reopened sections of the trail.'},
  {'vcVehicleStatus','Vehicle fleet','Raises the chance of another BTR-152 or ZIL-151 on later QRF calls. A road and eight available troops are required.','Fuel deliveries have increased across the district.'}
}
squad.STRAT=situationRules
function situationRules.value(key,p)
  p=p or squad.SAVE.target()
  return math.max(0,num(p and p.reconSituation and p.reconSituation[key],0))   -- never below 0
end
function situationRules.change(p,key,delta)
  p.reconSituation=p.reconSituation or {}
  p.reconSituation[key]=math.max(0,situationRules.value(key,p)+delta)
end
function situationRules.count(base,key)
  return math.max(key=='vcTroopStatus' and 0 or 1,math.floor(base*(1+situationRules.value(key)/100)+.5))
end
function situationRules.delay(base,key)
  return base/math.max(.01,1+situationRules.value(key)/100)
end
function situationRules.vehicleChance(base)
  return clamp(base+situationRules.value('vcVehicleStatus'),0,100)
end
function situationRules.memo(p)
  local M=squad.MEMO
  local row=situationRules[love.math.random(1,#situationRules)]
  local delta=love.math.random(1,math.max(1,M.playerRank(p)))
  situationRules.change(p,row[1],delta)
  M.add(p,{kind='situation',from=M.sender(),subject=row[2],
    text=row[4]..' Enemy '..row[2]:lower()..' increased by '..delta..'%. Review Tactical situation in the intel folder.',
    options=M.ack()})
end
-- Named captures have base shares per thousand on all ordinary rolls.
-- Only VC weapons share the remainder after RPG and Local Force exclusions.
local captures={{'m1Carbine',143},{'tommy',99},{'m1',47}}
local regular={
  {'vcSks',1000},{'ak47',2590},{'vcMosin',2270}, -- M44
  {'vcMosinPU',126},{'vcSvd',14},
  {'vcRpd',90},{'vcDp',90},{'vcRp46',90},
  {'vcMusket',245},{'vcBaikal',245}, -- other long guns
  {'vcPps43',110},{'vcMat49',110}, -- remaining unlabelled 2.2%
}
local machineGun={vcRpd=true,vcDp=true,vcRp46=true}
local sniper={{'vcMosinPU',891},{'vcSvd',99},{'american',10}}
local counter={{'vcMat49s',70},{'american',30}}
-- NVA infantry: ten tickets per weapon in the 17,206-weapon sample
-- so the 47 scoped rifles split exactly 90/10 without rounding.
local nva={
  {'ak47',89790},{'vcSks',69350},{'vcMosin',2920},{'vcRpd',8700},
  {'vcRp46',830},{'vcMosinPU',423},{'vcSvd',47}
}
local cache={}

-- Classify the primary before rolling its cosmetic or magazine variants.
-- Both the VC and NVA tables use these tags. No native game globals are
-- needed when the intelligence folder is opened before the first mission.
local automatic={
  ak47=true,vcVz58=true,tommy=true,vcPps43=true,vcMat49=true,
  vcPpsh41=true,vcRpd=true,vcDp=true,vcRp46=true
}
local function applyQuality(pool,quality)
  local available,weighted=0,0
  for _,entry in ipairs(pool) do
    if entry[1]~='american' then
      available=available+entry[2]
      if automatic[entry[1]] then entry[2]=entry[2]*(1+quality/100) end
      weighted=weighted+entry[2]
    end
  end
  -- Round cumulative boundaries so the integer roll retains its original
  -- total and the separate US wildcard keeps exactly the same probability.
  local cumulative,issued=0,0
  for _,entry in ipairs(pool) do
    if entry[1]~='american' then
      cumulative=cumulative+entry[2]
      local boundary=math.floor(available*cumulative/weighted+.5)
      entry[2]=boundary-issued
      issued=boundary
    end
  end
  for i=#pool,1,-1 do
    if pool[i][2]==0 then table.remove(pool,i) end
  end
end

-- Reserve named shares first. Scale the remaining historical weights as a
-- group so exclusions never change a reserved share. Tickets per thousand.
function situationRules.distribution(unit,p)
  if unit=='sniper' then return sniper,1000 end
  if unit=='counter' then return counter,100 end
  if unit=='daccong' then unit='lfvc' end
  local localForce=unit=='lfvc'
  local army=unit=='nva'
  local quality=situationRules.value('vcWeaponStatus',p)
  local pool=cache[unit]
  if pool and pool.quality==quality then return pool,pool.total end
  local fixed,remaining={},1000
  local function reserve(tag,n)
    fixed[#fixed+1]={tag,n}
    remaining=remaining-n
  end
  reserve('american',10)
  if not army then
    for _,e in ipairs(captures) do reserve(e[1],e[2]) end
  end
  if localForce or unit=='rfvc' or unit=='mfvc' or army then
    reserve('vcPpsh41',30)
  end
  if unit=='mfvc' or army then reserve('vcVz58',50) end
  if localForce then
    reserve('vcMusket',80)
    reserve('vcBaikal',80)
  end

  pool={quality=quality}
  local weight=0
  for _,e in ipairs(army and nva or regular) do
    local tag=e[1]
    if not (localForce and (machineGun[tag] or tag=='vcMusket' or tag=='vcBaikal')) then
      pool[#pool+1]={tag,e[2]}
      weight=weight+e[2]
    end
  end
  -- NVA shares are whole percentages. Reduce the denominator to keep
  -- the AK-only rifle grenade roll within the signed integer range.
  local divisor=army and 10 or 1
  pool.total=weight*1000/divisor
  for _,e in ipairs(pool) do e[2]=e[2]*remaining/divisor end
  for _,e in ipairs(fixed) do
    pool[#pool+1]={e[1],e[2]*weight/divisor}
  end
  if quality>0 then applyQuality(pool,quality) end
  cache[unit]=pool
  return pool,pool.total
end

function situationRules.roll(unit)
  local pool,total=situationRules.distribution(unit)
  local roll=love.math.random(1,total)
  for _,entry in ipairs(pool) do
    roll=roll-entry[2]
    if roll<=0 then
      local tag=entry[1]
      if tag=='american' then
        -- Madsen remains a kill-card weapon but only rolls as a capture.
        local i=love.math.random(0,#RECON_WEAPONS.extra+1)
        tag=i==0 and RECON_WEAPONS.base.tag or (RECON_WEAPONS.extra[i] or reconWeaponByTag.madsen).tag
      end
      return squad.enemyWeapon(tag)
    end
  end
end
end
local SCENE_H, TABLE, DESK_MAP, DESK, SCREEN_TITLES, BACK_BTN, desk, image, deskReady, rollDesk, buildDeskMap, itemImage, drawProp, deskItemAt, drawWood, drawTitle; do  -- src/ui/desk.lua
-- ---------------------------------------------------------------------------
-- Main menu: the commander's table
--
-- Original pixel art (assets/sprites, loaded by QuarterMaster as globals
-- named after the files): soft painted shading like the old Recon flash
-- game, with the vanilla game's darker edges. Props at 6x, the table and
-- floor at 8x, with nearest filtering (chunky, like the vanilla weapons). The weapon is a random vanilla side_ sprite. The
-- paper map is generated like the M map. Everything above y = SCENE_H is the
-- table; the strip below keeps the vanilla Quit button and QuarterMaster's
-- mod buttons.
-- ---------------------------------------------------------------------------
SCENE_H = 672
TABLE = { img = 'reconDeskTable', x = 88, y = 80, s = 8 }
local FLOOR = 'reconDeskFloor'
DESK_MAP = { x = 352, y = 176, tw = 120, th = 79, px = 5, border = 3, grid = 15, name = 'Recon Test' }
R.BULLET_SCALE = 3          -- cartridges at true scale next to the weapon
-- draw order; hit tests run in reverse. ox/oy: origin in source pixels
-- (default: image centre). hit: clickable box in source pixels around it.
DESK = {
  { id = 'calendar', img = 'reconDeskCalendar', x = 205, y = 165, s = 6, r = 0, name = 'Calendar',
    page = { 2, 8, 20, 12 } },            -- page area for the day count (source pixels)
  { id = 'intel', img = 'reconDeskFolderRed', x = 165, y = 330, s = 6, r = -3, name = 'Intel' },
  { id = 'squad', img = 'reconDeskFolderGrey', x = 240, y = 336, s = 6, r = 4, name = 'Squad' },
  { id = 'memo', img = 'reconDeskMemo', x = 205, y = 545, s = 6, r = -4, name = 'Memos' },
  { id = 'map', name = 'Recon Test' },   -- clickable: needs a name like every other item
  { id = 'bullets' },
  { id = 'recorder', img = 'reconDeskRecorder', x = 800, y = 146, s = 6, r = 4 },
  -- field radio + handset; only the antenna cable leaves the table (off the top)
  { id = 'heat', img = 'reconDeskRadio', x = 1063, y = 232, s = 6, r = 0, ox = 11, oy = 42,
    hit = { -11, -16, 32, 32 }, name = 'Heat' },
  { id = 'career', img = 'reconDeskDogtags', x = 1090, y = 445, s = 6, r = 0, name = 'Career' },
  { id = 'options', img = 'reconDeskCoffee', x = 1100, y = 592, s = 6, r = 0, name = 'Options' },
  { id = 'armory', weapon = true, x = 893, y = 418, s = 6, r = 102, name = 'Armory' },
}
-- vanilla weapons (side view, muzzle pointing left); the pistol is left out
local VANILLA_WEAPONS = {
  '1917', 'bar', 'boysRifle', 'bren', 'chauchat', 'fg42', 'g33', 'g43', 'g98', 'irstg44', 'johnson',
  'k98', 'm1', 'm1919', 'm1941', 'm1A1Carbine', 'm1Carbine', 'm1CarbinePara', 'm1Shorty',
  'm2A1Carbine', 'm2Carbine', 'm2CarbineA1', 'm3', 'm38', 'mas36', 'matchGarand', 'mg15', 'mg34',
  'mg42', 'mp40', 'mp41', 'ppsh41', 'pz39', 'scopedEnfield', 'scopedGarand', 'scopedK98',
  'scopedSpringfield', 'shotgun', 'slamShotgun', 'springfield', 'sten', 'stenMKVI', 'stg44',
  'svt40', 't20', 't22', 'tommy', 'vg15', 'vicker', 'zb26',
}
local WEAPON_LENGTH = 450      -- on-screen length the weapon is scaled toward
SCREEN_TITLES = { armory = 'Armory', heat = 'Heat', intel = 'Intel' }
BACK_BTN = { x = 32, y = 676, w = 110, h = 34 }

desk = { days = 365, weapon = nil, weaponScale = 4, bullets = {}, screen = nil, wasOpen = false,
  pressed = nil, mapImage = nil, prepared = {}, weaponCache = {} }
-- the calendar's day count: 3x5 pixel digits drawn on the prop's pixel grid
desk.DIGITS = {
  ['0'] = { '###', '#.#', '#.#', '#.#', '###' }, ['1'] = { '.#.', '##.', '.#.', '.#.', '###' },
  ['2'] = { '###', '..#', '###', '#..', '###' }, ['3'] = { '###', '..#', '.##', '..#', '###' },
  ['4'] = { '#.#', '#.#', '###', '..#', '..#' }, ['5'] = { '###', '#..', '###', '..#', '###' },
  ['6'] = { '###', '#..', '###', '#.#', '###' }, ['7'] = { '###', '..#', '.#.', '.#.', '.#.' },
  ['8'] = { '###', '#.#', '###', '#.#', '###' }, ['9'] = { '###', '#.#', '###', '..#', '###' },
}

function image(name)
  local img = rawget(_G, name)
  if type(img) ~= 'userdata' then return nil end
  if not desk.prepared[name] then
    pcall(function() img:setFilter('nearest', 'nearest') end)
    desk.prepared[name] = true
  end
  return img
end

function deskReady()
  return image(TABLE.img) ~= nil
end

-- a vanilla side_ weapon sprite cropped to its pixels (they sit in a 100x100 canvas)
local function vanillaWeapon(name)
  if desk.weaponCache[name] ~= nil then return desk.weaponCache[name] end
  local ok, img = pcall(function()
    local data = love.image.newImageData('sprites/side_' .. name .. '.png')
    local w, h = data:getDimensions()
    local x0, y0, x1, y1 = w, h, -1, -1
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local _, _, _, a = data:getPixel(x, y)
        if a > 0.05 then
          if x < x0 then x0 = x end
          if x > x1 then x1 = x end
          if y < y0 then y0 = y end
          if y > y1 then y1 = y end
        end
      end
    end
    if x1 < x0 then return false end
    local crop = love.image.newImageData(x1 - x0 + 1, y1 - y0 + 1)
    crop:paste(data, 0, 0, x0, y0, x1 - x0 + 1, y1 - y0 + 1)
    local cropped = love.graphics.newImage(crop)
    cropped:setFilter('nearest', 'nearest')
    return cropped
  end)
  if not ok then log('Weapon ' .. name .. ': ' .. tostring(img)) img = false end
  desk.weaponCache[name] = img or false
  return desk.weaponCache[name]
end

-- a new random weapon and bullet scatter each time the menu opens
function rollDesk()
  -- only the mod's own weapons lie on the table (no vanilla ones)
  desk.weapon = nil
  local pool = {}
  for _, w in ipairs(RECON_WEAPONS) do if weaponArt(w) then pool[#pool + 1] = w end end
  if #pool > 0 then
    local w = pool[love.math.random(1, #pool)]
    local img, quad, ww, wh = weaponArt(w)
    desk.weapon = { img = img, quad = quad, w = ww, h = wh, def = w }
    desk.weaponScale = clamp(math.floor(WEAPON_LENGTH / math.max(ww, 1) + 0.5), 3, 7)
  end
  desk.bullets = {}
  -- a few loose rounds along the top edge of the map, clear of most of it
  local mapW = DESK_MAP.tw * DESK_MAP.px
  for _ = 1, love.math.random(2, 4) do
    desk.bullets[#desk.bullets + 1] = {
      x = DESK_MAP.x + 40 + love.math.random() * (mapW - 310),   -- clear of the recorder
      y = DESK_MAP.y + 16 + love.math.random() * 26,
      r = love.math.random() * 360,
    }
  end
end

function buildDeskMap()
  local tw, th = DESK_MAP.tw, DESK_MAP.th
  local rng = love.math.newRandomGenerator(365)
  local ox, oy = rng:random() * 100, rng:random() * 100
  local noise = love.math.noise
  local data = love.image.newImageData(tw, th)
  data:mapPixel(function(x, y)
    local r, g, b
    local m = DESK_MAP.border
    if x < m or y < m or x >= tw - m or y >= th - m then
      local shade = 0.90 + (noise(ox + 200 + x * 0.35, oy + 200 + y * 0.35) - 0.5) * 0.06
      r, g, b = shade, shade * 0.975, shade * 0.86
      if x == 0 or y == 0 or x == tw - 1 or y == th - 1 then r, g, b = r * 0.8, g * 0.8, b * 0.8 end
    else
      local n = noise(ox + x * 0.065, oy + y * 0.065) * 0.7 + noise(ox + 50 + x * 0.19, oy + 50 + y * 0.19) * 0.3
      if n > 0.68 then r, g, b = 0.93, 0.93, 0.85
      elseif n > 0.56 then r, g, b = 0.78, 0.90, 0.68
      elseif n > 0.37 then r, g, b = 0.62, 0.83, 0.55
      else r, g, b = 0.50, 0.75, 0.47 end
      if (x - m) % DESK_MAP.grid == 0 or (y - m) % DESK_MAP.grid == 0 then r, g, b = r * 0.9, g * 0.9, b * 0.9 end
    end
    if x == math.floor(tw / 2) then r, g, b = r * 0.9, g * 0.9, b * 0.9 end
    return r, g, b, 1
  end)
  local img = love.graphics.newImage(data)
  img:setFilter('nearest', 'nearest')
  return img
end

function itemImage(item)
  if item.weapon then return desk.weapon or nil end
  return item.img and image(item.img)
end

local function itemScale(item)
  if item.weapon then return desk.weaponScale end
  return item.s
end

function drawProp(g, item, img)
  local s = itemScale(item)
  if item.weapon and desk.weapon then
    local wp = desk.weapon
    g.draw(wp.img, wp.quad, item.x, item.y, math.rad(item.r or 0), s, s, wp.w / 2, wp.h / 2)
    return
  end
  local w, h = img:getDimensions()
  g.draw(img, item.x, item.y, math.rad(item.r or 0), s, s, item.ox or w / 2, item.oy or h / 2)
end

-- point inside an item, in the item's own (unrotated, source pixel) frame
local function overItem(item, mx, my)
  if item.id == 'map' then
    return inRect(mx, my, DESK_MAP.x, DESK_MAP.y, DESK_MAP.tw * DESK_MAP.px, DESK_MAP.th * DESK_MAP.px)
  end
  if not item.name then return false end
  local img = itemImage(item)
  if not img then return false end
  local w, h
  if item.weapon then w, h = img.w, img.h else w, h = img:getDimensions() end
  local a = -math.rad(item.r or 0)
  local dx, dy = mx - item.x, my - item.y
  local s = itemScale(item)
  local lx = (dx * math.cos(a) - dy * math.sin(a)) / s
  local ly = (dx * math.sin(a) + dy * math.cos(a)) / s
  if item.hit then
    return lx >= item.hit[1] and ly >= item.hit[2] and lx <= item.hit[1] + item.hit[3] and ly <= item.hit[2] + item.hit[4]
  end
  local ox, oy = item.ox or w / 2, item.oy or h / 2
  return lx >= -ox and ly >= -oy and lx <= w - ox and ly <= h - oy
end

function deskItemAt(mx, my)
  if my >= SCENE_H then return nil end
  for i = #DESK, 1, -1 do
    local item = DESK[i]
    if item.name and overItem(item, mx, my) then return item end
  end
  return nil
end

function drawWood(g, h)
  local floor = image(FLOOR) or image(TABLE.img)
  local w, th = floor:getDimensions()
  if image(FLOOR) then g.setColor(1, 1, 1, 1) else g.setColor(0.36, 0.33, 0.30, 1) end
  g.draw(floor, 0, 0, 0, 1280 / w, h / th)
end

function drawTitle(g, text)
  if not text then return end
  g.setFont(inkFont(56))
  outlinedText(g, text, 0, 6, 1280, 'center', 1, 1, 1, 1)
end

end
local MISSION_NAMES, newMission, drawMission; do  -- src/ui/mission_names.lua
-- ---------------------------------------------------------------------------
-- Mission name, hand-written in red marker across the bottom left of the table
-- map. Kept in the profile (player.reconMission) until a mission is
-- completed; then a new one is drawn (no repeats until all have been used).
-- ---------------------------------------------------------------------------
MISSION_NAMES = {
  'Rolling Thunder', 'Arc Light', 'Starlite', 'Masher', 'White Wing', 'Attleboro', 'Cedar Falls',
  'Junction City', 'Hastings', 'Prairie', 'Hickory', 'Kingfisher', 'Buffalo', 'Pegasus', 'Delaware',
  'Toan Thang', 'Speedy Express', 'Dewey Canyon', 'Apache Snow', 'Lam Son 719', 'Linebacker',
  'Ranch Hand', 'Market Time', 'Game Warden', 'Sea Dragon', 'Shining Brass', 'Igloo White',
  'Tiger Hound', 'Steel Tiger', 'Barrel Roll', 'Commando Hunt', 'Frequent Wind', 'Silver Bayonet',
  'Irving', 'Thayer', 'Paul Revere', 'Birmingham', 'El Paso', 'Hawthorne', 'Nathan Hale', 'Crimp',
  'Marauder', 'Rolling Stone', 'Fairfax', 'Utah', 'Texas', 'Double Eagle', 'Colorado', 'Deckhouse',
  'Hump', 'Harvest Moon', 'Piranha', 'Jackstay', 'Swift', 'Medina', 'Kentucky', 'Napoleon',
  'Lancaster', 'Scotland', 'Jeb Stuart', 'Wheeler', 'Wallowa', 'MacArthur', 'Francis Marion',
  'Greeley', 'Pershing', 'Malheur', 'Benton', 'Shenandoah', 'Billings', 'Manhattan', 'Enterprise',
  'Coronado', 'Fortress Sentry', 'Allen Brook', 'Mameluke Thrust', 'Houston', 'Carentan',
  'Somerset Plain', 'Meade River', 'Taylor Common', 'Kentucky Jumper', 'Virginia Ridge',
  'Oklahoma Hills', 'Pipestone Canyon', 'Montana Mauler', 'Idaho Canyon', 'Randolph Glen',
  'Texas Star', 'Jefferson Glenn', 'Imperial Lake', 'Gibraltar', 'Niagara', 'Flaming Dart',
  'Bolo', 'Hardihood', 'Crazy Horse', 'Byrd', 'Davy Crockett', 'Lexington', 'Sam Houston',
  'Bushmaster', 'Iron Triangle', 'Nevada Eagle', 'Wayne Grey', 'Golden Fleece',
}
local missionArt = { name = nil, canvas = nil }

function newMission(p)
  if not p then return end
  if type(p.reconMissionUsed) ~= 'table' then p.reconMissionUsed = {} end
  local used = p.reconMissionUsed
  local free = {}
  for _, n in ipairs(MISSION_NAMES) do if not used[n] and n ~= p.reconMission then free[#free + 1] = n end end
  if #free == 0 then
    p.reconMissionUsed = {}
    used = p.reconMissionUsed
    for _, n in ipairs(MISSION_NAMES) do if n ~= p.reconMission then free[#free + 1] = n end end
  end
  p.reconMission = free[love.math.random(1, #free)]
  used[p.reconMission] = true
  log('New mission: Operation ' .. p.reconMission)
end

local function currentMission()
  local p = currentPlayer()
  if not p then return nil end
  local b = p.reconBoard
  local list = type(b) == 'table' and type(b.missions) == 'table' and b.missions or {}
  local known = false
  for _, m in ipairs(list) do if m.name == p.reconMission then known = true end end
  if not known then
    if list[1] then p.reconMission = list[1].name
    elseif type(p.reconMission) ~= 'string' then newMission(p) end
  end
  return 'Operation ' .. tostring(p.reconMission)
end

-- Each letter jittered and tilted a little, drawn small with an unsmoothed
-- ('mono') font on a canvas and scaled up 2x with nearest filtering.
local MARKER_PX = 2
local markerFont = nil
local function buildMarker(text)
  if not markerFont then
    local ok, f = pcall(love.graphics.newFont, 15, 'mono')
    markerFont = ok and f or love.graphics.newFont(15)
    markerFont:setFilter('nearest', 'nearest')
  end
  local f = markerFont
  local rng = love.math.newRandomGenerator(#text * 131 + text:byte(-1))
  local w, h = f:getWidth(text) + #text * 2 + 24, f:getHeight() + 22
  local canvas = love.graphics.newCanvas(w, h)
  canvas:setFilter('nearest', 'nearest')
  local g = love.graphics
  g.push('all')
  g.setCanvas(canvas)
  g.clear(0, 0, 0, 0)
  g.origin()
  g.setFont(f)
  g.setColor(0.76, 0.09, 0.07, 1)
  local x = 6
  for i = 1, #text do
    local ch = text:sub(i, i)
    local dy = 8 + (rng:random() - 0.5) * 3
    local rot = (rng:random() - 0.5) * 0.16
    g.print(ch, x, dy, rot)
    x = x + f:getWidth(ch) + rng:random() * 1.4 - 0.2
  end
  g.setCanvas()
  g.pop()
  return canvas
end

function drawMission(g)
  local text = currentMission()
  if not text then return end
  if missionArt.name ~= text then
    local ok, canvas = pcall(buildMarker, text)
    missionArt.name, missionArt.canvas = text, ok and canvas or false
    if not ok then log('Mission text: ' .. tostring(canvas)) end
  end
  if missionArt.canvas then
    g.setColor(1, 1, 1, 0.92)
    -- bottom left of the map, rising slightly to the right
    local mapH = DESK_MAP.th * DESK_MAP.px
    g.draw(missionArt.canvas, DESK_MAP.x + 22, DESK_MAP.y + mapH - 94, -0.11, MARKER_PX, MARKER_PX)
  end
end

end
local BOARD; do  -- src/ui/board.lua
-- ---------------------------------------------------------------------------
-- The commander's board: the table map carries hasty black-marker notes
-- (arrows, circled areas, unit boxes, hill numbers, phase lines) and a red X
-- for each mission on offer, its name under it: one X at rank 1 and one
-- more per career rank (up to 8). Each X has its own map and intel (made
-- from its own random seed). Clicking an X opens that mission's insertion
-- folder. The board stays in the profile (player.reconBoard) until a
-- mission is flown, failed or successful; then a new one is drawn.
-- ---------------------------------------------------------------------------
BOARD = { MAX = 8, PX = 2, art = nil, key = nil }
BOARD.NOTES = { 'Hill 471', 'Hill 881', 'Hill 230', 'TRAIL?', 'AMBUSH', 'VILLE', 'NO GO', 'VC?', 'NVA Bn?',
  'cache?', 'PL GOLD', 'PL BLUE', 'arty', 'bunkers', 'river X-ing', 'LZ HOT', 'ARVN', 'sniper?' }
BOARD.UNITS = { '2/7', 'C Co', 'D/1-9', 'A/2', '1/26', 'B Co', '3/5', 'K/3' }

function BOARD.wanted(p)
  local rank = 1
  if type(p.reconCareer) == 'table' then rank = math.max(1, num(p.reconCareer.rank, 1)) end
  return math.min(BOARD.MAX, rank)
end

-- a mission name not used lately (and not on the board)
function BOARD.pickName(p, taken)
  if type(p.reconMissionUsed) ~= 'table' then p.reconMissionUsed = {} end
  local free = {}
  for _, n in ipairs(MISSION_NAMES) do if not p.reconMissionUsed[n] and not taken[n] then free[#free + 1] = n end end
  if #free == 0 then
    p.reconMissionUsed = {}
    for _, n in ipairs(MISSION_NAMES) do if not taken[n] then free[#free + 1] = n end end
  end
  local n = free[love.math.random(1, #free)]
  p.reconMissionUsed[n] = true
  return n
end

-- the board, made or topped up to the rank's number of missions
function BOARD.get(p, extra)
  if not p then return nil end
  local b = p.reconBoard
  if type(b) ~= 'table' or type(b.missions) ~= 'table' then
    b = { seed = love.math.random(1, 2147483646), missions = {} }
    p.reconBoard = b
  end
  local want = BOARD.wanted(p)
  if extra then want = #b.missions + 1 end
  local tries = 0
  while #b.missions < want and tries < 400 do
    tries = tries + 1
    -- map fractions, clear of the recorder (top right) and the rifle (right)
    local nx, ny = 0.10 + love.math.random() * 0.62, 0.10 + love.math.random() * 0.72
    local ok = not (nx > 0.58 and ny < 0.20) and not (nx < 0.55 and ny > 0.68)   -- recorder, mission name
    for _, m in ipairs(b.missions) do
      if math.abs(m.nx - nx) < 0.12 and math.abs(m.ny - ny) < 0.12 then ok = false end
    end
    if ok or (not extra and tries > 300) then
      local taken = {}
      for _, m in ipairs(b.missions) do taken[m.name] = true end
      b.missions[#b.missions + 1] = BOARD.mission({ name = BOARD.pickName(p, taken), nx = nx, ny = ny,
        seed = love.math.random(1, 2147483646) })
    end
  end
  return b
end

-- the X's spot on the screen
function BOARD.spot(m)
  local w, h = DESK_MAP.tw * DESK_MAP.px, DESK_MAP.th * DESK_MAP.px
  return DESK_MAP.x + m.nx * w, DESK_MAP.y + m.ny * h
end

function BOARD.missionAt(p, mx, my)
  local b = p and p.reconBoard
  if type(b) ~= 'table' or type(b.missions) ~= 'table' then return nil end
  for _, m in ipairs(b.missions) do
    local x, y = BOARD.spot(m)
    if inRect(mx, my, x - 22, y - 22, 44, 44) then return m end
  end
  return nil
end

-- a hasty marker stroke through points (canvas pixels), wobbling a little
function BOARD.stroke(g, rng, pts, closed)
  local out = {}
  local n = #pts / 2
  for i = 1, n do
    out[#out + 1] = pts[i * 2 - 1] + (rng:random() - 0.5) * 0.9
    out[#out + 1] = pts[i * 2] + (rng:random() - 0.5) * 0.9
  end
  if closed then
    local k = #out
    out[k + 1] = out[1] + rng:random() * 2
    out[k + 2] = out[2] + rng:random() * 2
  end
  if #out >= 4 then g.line(out) end
end

function BOARD.text(g, rng, f, text, x, y)
  local cx = x
  for i = 1, #text do
    local ch = text:sub(i, i)
    g.print(ch, math.floor(cx), math.floor(y + (rng:random() - 0.5) * 2), (rng:random() - 0.5) * 0.14)
    cx = cx + f:getWidth(ch) + rng:random() * 0.8
  end
  return cx - x
end

-- the notes and X marks, drawn small on a canvas and scaled up 2x
function BOARD.build(b)
  local W, H = DESK_MAP.tw * DESK_MAP.px / BOARD.PX, DESK_MAP.th * DESK_MAP.px / BOARD.PX
  if not BOARD.font then
    local ok, f = pcall(love.graphics.newFont, 10, 'mono')
    BOARD.font = ok and f or love.graphics.newFont(10)
    BOARD.font:setFilter('nearest', 'nearest')
  end
  local f = BOARD.font
  local canvas = love.graphics.newCanvas(W, H)
  canvas:setFilter('nearest', 'nearest')
  local rng = love.math.newRandomGenerator(b.seed)
  local g = love.graphics
  g.push('all')
  g.setCanvas(canvas)
  g.clear(0, 0, 0, 0)
  g.origin()
  g.setLineStyle('rough')
  g.setLineWidth(1)
  g.setFont(f)
  -- room taken by the X marks and their names
  local busy = {}
  for _, m in ipairs(b.missions) do
    busy[#busy + 1] = { m.nx * W - 16, m.ny * H - 14, 32, 28 }
  end
  local function free(x, y, w, h)
    if x < 4 or y < 4 or x + w > W - 4 or y + h > H - 4 then return false end
    if x + w > W * 0.80 or (x + w > W * 0.62 and y < H * 0.22) then return false end   -- rifle, recorder
    if x < W * 0.55 and y + h > H * 0.70 then return false end                           -- the mission name
    for _, r in ipairs(busy) do
      if x < r[1] + r[3] and x + w > r[1] and y < r[2] + r[4] and y + h > r[2] then return false end
    end
    return true
  end
  local function place(w, h)
    for _ = 1, 60 do
      local x, y = rng:random() * (W - w), rng:random() * (H - h)
      if free(x, y, w, h) then busy[#busy + 1] = { x - 4, y - 4, w + 8, h + 8 } return x, y end
    end
    return nil
  end
  local ink = { 0.07, 0.07, 0.06, 0.9 }
  g.setColor(ink)
  local count = rng:random(4, 7)
  for _ = 1, count do
    local kind = rng:random(1, 5)
    if kind == 1 then
      -- an arrow, a little bent, with a two-stroke head
      local len = rng:random(34, 70)
      local x, y = place(len, len * 0.6)
      if x then
        local flip = rng:random() < 0.5
        local x0, y0 = x, y + (flip and len * 0.6 or 0)
        local x1, y1 = x + len, y + (flip and 0 or len * 0.6)
        if rng:random() < 0.5 then x0, x1 = x1, x0 y0, y1 = y1, y0 end
        local mx = (x0 + x1) / 2 + (rng:random() - 0.5) * 16
        local my = (y0 + y1) / 2 + (rng:random() - 0.5) * 16
        local pts = {}
        for i = 0, 8 do
          local t = i / 8
          pts[#pts + 1] = (1 - t) ^ 2 * x0 + 2 * (1 - t) * t * mx + t * t * x1
          pts[#pts + 1] = (1 - t) ^ 2 * y0 + 2 * (1 - t) * t * my + t * t * y1
        end
        BOARD.stroke(g, rng, pts)
        local a = math.atan2(y1 - my, x1 - mx)
        for _, s in ipairs({ 2.6, -2.6 }) do
          BOARD.stroke(g, rng, { x1, y1, x1 + math.cos(a + s) * 6, y1 + math.sin(a + s) * 6 })
        end
      end
    elseif kind == 2 then
      -- a circled area, sometimes with a word beside it
      local rx, ry = rng:random(9, 20), rng:random(6, 13)
      local word = rng:random() < 0.6 and BOARD.NOTES[rng:random(1, #BOARD.NOTES)] or nil
      local tw = word and f:getWidth(word) + 6 or 0
      local x, y = place(rx * 2 + tw, ry * 2 + 2)
      if x then
        local cx, cy = x + rx, y + ry
        local pts = {}
        local a0 = rng:random() * math.pi * 2
        for i = 0, 16 do
          local a = a0 + i / 16 * math.pi * 2.1
          pts[#pts + 1] = cx + math.cos(a) * rx * (0.92 + rng:random() * 0.14)
          pts[#pts + 1] = cy + math.sin(a) * ry * (0.92 + rng:random() * 0.14)
        end
        BOARD.stroke(g, rng, pts)
        if word then BOARD.text(g, rng, f, word, cx + rx + 4, cy - f:getHeight() / 2) end
      end
    elseif kind == 3 then
      -- a unit box (infantry: crossed) with its number
      local word = BOARD.UNITS[rng:random(1, #BOARD.UNITS)]
      local tw = f:getWidth(word) + 4
      local x, y = place(14 + tw, 11)
      if x then
        local x1, y1 = x + 13, y + 9
        BOARD.stroke(g, rng, { x, y, x1, y, x1, y1, x, y1 }, true)
        BOARD.stroke(g, rng, { x, y, x1, y1 })
        BOARD.stroke(g, rng, { x1, y, x, y1 })
        BOARD.text(g, rng, f, word, x1 + 3, y - 1)
      end
    elseif kind == 4 then
      -- a hill number or a note, underlined
      local word = BOARD.NOTES[rng:random(1, #BOARD.NOTES)]
      local tw = f:getWidth(word) + 4
      local x, y = place(tw, f:getHeight() + 3)
      if x then
        local w = BOARD.text(g, rng, f, word, x, y)
        if rng:random() < 0.5 then BOARD.stroke(g, rng, { x, y + f:getHeight() + 1, x + w, y + f:getHeight() + 1 + (rng:random() - 0.5) * 2 }) end
      end
    else
      -- a dashed line (a phase line or a trail)
      local len = rng:random(40, 80)
      local x, y = place(len, 12)
      if x then
        local y0, y1 = y + rng:random() * 10, y + rng:random() * 10
        local dashes = math.floor(len / 7)
        for i = 0, dashes - 1 do
          local t0, t1 = i / dashes, (i + 0.55) / dashes
          BOARD.stroke(g, rng, { x + len * t0, y0 + (y1 - y0) * t0, x + len * t1, y0 + (y1 - y0) * t1 })
        end
      end
    end
  end
  -- red X marks
  g.setColor(0.76, 0.09, 0.07, 1)
  for _, m in ipairs(b.missions) do
    local cx, cy = m.nx * W, m.ny * H
    local s = 6
    g.setLineWidth(2)
    BOARD.stroke(g, rng, { cx - s, cy - s, cx + s, cy + s })
    BOARD.stroke(g, rng, { cx + s, cy - s, cx - s, cy + s })
    g.setLineWidth(1)
  end
  g.setCanvas()
  g.pop()
  return canvas
end

function BOARD.draw(g, p, hoverMap)
  local b = BOARD.get(p)
  if not b then return end
  local key = tostring(b.seed) .. ':' .. #b.missions
  if BOARD.key ~= key then
    if BOARD.art then pcall(function() BOARD.art:release() end) end
    local ok, c = pcall(BOARD.build, b)
    BOARD.art, BOARD.key = ok and c or nil, key
    if not ok then log('Board marks: ' .. tostring(c)) end
  end
  if BOARD.art then
    g.setColor(1, 1, 1, 0.95)
    g.draw(BOARD.art, DESK_MAP.x, DESK_MAP.y, 0, BOARD.PX, BOARD.PX)
  end
  -- the X under the mouse
  if hoverMap then
    local mx, my = love.mouse.getPosition()
    local m = BOARD.missionAt(p, mx, my)
    if m then
      local x, y = BOARD.spot(m)
      g.setColor(0.95, 0.15, 0.10, 0.9)
      g.setLineWidth(3)
      g.circle('line', x, y, 22)
      g.setLineWidth(1)
    end
  end
end

end
do  -- src/campaign/mission_types.lua
-- ---------------------------------------------------------------------------
BOARD.PROVINCES = { 'Quang Tri', 'Thua Thien', 'Quang Nam', 'Quang Tin', 'Quang Ngai', 'Kontum', 'Pleiku',
  'Binh Dinh', 'Darlac', 'Phuoc Long', 'Binh Long', 'Tay Ninh', 'Hau Nghia', 'Long An', 'Binh Duong' }
BOARD.FIREBASES = { 'Ripcord', 'Mary Ann', 'Kate', 'Fuller', 'Gibraltar', 'Crook', 'Bastogne', 'Birmingham',
  'Jamie', 'Ellen', 'Henderson', 'Cunningham', 'Tomahawk', 'Pace', 'Illingworth', 'Buttons' }
BOARD.TEXT = {
  recon = {
    'Infiltration routes off the Ho Chi Minh Trail are feeding fresh units into %s Province. Walk and map at least %d%% of this AO so MACV can choose the targets for the next Arc Light strikes. If Charlie learns we were here, he moves, and the bombs fall on empty jungle.',
    'Air recon cannot see through the triple canopy. II Field Force wants boots on %d%% of this ground before it commits a battalion to the valley; the trails, streams and clearings you plot will decide where the helicopters go in. Stay invisible.',
    'Firebase %s is blind to its west. Map %d%% of the AO to give its guns new registration points and approach routes. We need the terrain, not a body count: the less the enemy knows, the longer this sector stays quiet.',
    'Intelligence suspects a cache network feeding the local force in %s Province. Cover %d%% of the area, note every trail, bunker and rice store, and come back unseen. What you bring back decides where the next sweep goes.',
    'The dry-season offensive will need landing zones and a way through. Survey %d%% of this sector ahead of Operation %s; the planners in Saigon are building the whole campaign around your sketch map.',
  },
  headhunter = {
    'A Viet Cong cadre has been terrorising the hamlets of %s Province. Hunt them down: %d confirmed kills will break their grip on the villages before the elections, and show the people the government can protect them.',
    'Enemy couriers carry orders between COSVN and the local units through this AO. Kill at least %d of them and cut the chain of command before the offensive the intelligence boys keep warning about.',
    'Firebase %s has taken sniper and mortar fire for a week. Find the local force responsible and kill at least %d. Every night that firebase is under fire is a night its guns are not supporting our sweeps.',
    'The old man wants to bleed the enemy where he feels safe. Ambush his patrols and confirm %d kills, then get out before his reaction force arrives. A war of attrition is won one patrol at a time.',
    'Charlie owns this jungle at night. Change that: %d confirmed kills here will tell the cadres in %s Province that nowhere is safe for them, and tell Saigon this war can be fought on our terms.',
  },
}

local function patrolText(m)
  BOARD.mission(m)
  local rng = love.math.newRandomGenerator(num(m.seed, 1) % 2147483646 + 29)
  local list = BOARD.TEXT[m.kind] or BOARD.TEXT.recon
  local i = rng:random(1, #list)
  local prov = BOARD.PROVINCES[rng:random(1, #BOARD.PROVINCES)]
  local fb = BOARD.FIREBASES[rng:random(1, #BOARD.FIREBASES)]
  local other = MISSION_NAMES[rng:random(1, #MISSION_NAMES)]
  local t = list[i]
  local goal = m.goal
  if m.kind == 'recon' then
    if i == 1 or i == 4 then return string.format(t, prov, goal) end
    if i == 2 then return string.format(t, goal) end
    if i == 3 then return string.format(t, fb, goal) end
    return string.format(t, goal, other)
  end
  if i == 1 then return string.format(t, prov, goal) end
  if i == 2 or i == 4 then return string.format(t, goal) end
  if i == 3 then return string.format(t, fb, goal) end
  return string.format(t, goal, prov)
end

-- Seeded board entries keep their original kind and goal across saves.
BOARD.types = {'headhunter','recon','scout','surveillance','pilot','drop','pow','defend','attack','relay','wire','bda','breach','screen','deep','phoenix','peril','village'}
BOARD.tasks = {
 headhunter={'Hunter/Killer','Kill %d enemies.','safe'},
 recon={'Recce','Map %d%% of the AO.','quiet'},
 scout={'Scout','Survey the marked sector.','quiet'},
 surveillance={'Surveillance','Spot %d enemies alive.','passive','Division thinks a fresh battalion has slipped across the border. Get eyes on %d enemy troops and leave them alive through extraction. The brass needs a count before it pulls a company off the line.'},
 pilot={'Pilot Rescue','Recover the downed pilot.','safe','A Phantom went down north of the valley. The pilot saw where Charlie has been hiding his guns. Find the wreck, search it and walk him to the pickup before the enemy gets his story.'},
 drop={'Dead Drop','Collect the documents.','safe','Our man on the trail has hidden the next convoy schedule in a supply box. Walk in from the south and recover the papers. With those timings the Air Force can catch the trucks out in the open.'},
 pow={'POW Rescue','Bring prisoners home.','prisoners','Three of our boys are being held for questioning. One knows the routes our teams use across the border. Search the camp and escort the prisoners to the LZ. Bring back at least one.'},
 defend={'Defend','Hold the firebase.','safe','The gun crews pulled out of Firebase %s at first light. If Charlie takes that ridge he can close the supply road by sundown. Get a man inside the perimeter, hold for 150 seconds and break both attacks.'},
 attack={'Attack','Retake the firebase.','safe','Charlie took Firebase %s last night. From that hill he can see every truck we send up the valley. Kill the garrison and hold the position for 15 seconds so the guns can move back in.'},
 relay={'Radio Relay','Relay %d messages.','quiet','A patrol behind the ridge cannot reach its lift. Find high ground with TOC > Test RTX. Set the radio to Retransmit and pass %d messages, including their pickup request. Switch back to On for your own ride.'},
 wire={'Wire Tap','Bug the field wire.','fast','The local cadre has gone quiet on the air. Walk in from the south, find the field telephone line and plant a tap. A few hours on that wire could tell us where the next attack will fall.'},
 bda={'Battle Damage Assessment','Inspect %d impacts.','quiet','The pilots claim they knocked out a supply park. Battalion has men moving through there tomorrow and wants proof. Find and inspect all %d bomb craters so we know whether to send the jets back.'},
 breach={'Breach','Reach the northern exit on foot.','fast','The enemy has strung a line of posts across the valley. Enter from the south and reach the marked northern exit by any route. Look for a gap or punch through. The company follows your route tonight. Once the first man exits, the rest have 30 seconds.'},
 screen={'Screen','Report reinforcements.','safe','Our flank is wide open while the battalion crosses the river. Watch for NVA reinforcements from the north. Check SITREP for word of their arrival, then use TOC > Answer Query within five minutes. Call too early and the reserves will be out of position.'},
 deep={'Deep Recon','Survive 24 hours.','deep','Intelligence wants a full day behind the supply line to establish the traffic pattern. Go in at 0600 and stay alive for 24 hours without radio or support. Be at the original LZ at 0600 tomorrow. The pilot gets one pass.'},
 village={'Village Defense','Protect the informant.','safe','The only man in the district willing to name the local cadre has asked for protection. Find his village, hold the perimeter for 90 seconds and defeat both assaults. If the informant dies, every other door in the district closes.'},
 peril={'Rangers in Peril','Relieve the cut-off team.','safe','Four Rangers are cut off and holding a small perimeter. They have the location of a new supply trail and Charlie knows it. Reach their position and wipe out the troops surrounding them while at least one Ranger is still alive.'},
 phoenix={'Operation Phoenix','Cover the CIA meeting.','safe','A district chief is ready to give the Agency the names of the local underground. Both men are already on the ground. Reach them before the VC do and keep both alive until the 150-second defense is complete. Stop the patrols before they break up the meeting.'}
}
BOARD.bonuses={safe='Take no damage.',quiet='Extract undetected.',passive='Do not engage the enemy.',
 prisoners='Rescue all three POWs.',fast='Extract within five hours.',deep='Kill 25 or map 25%.'}
BOARD.scouts={
 'The battery at Firebase %s cannot reach the far side of the valley. Locate and survey the high ground for a new gun position before the infantry moves out.',
 'The engineers are ready to lift in a battery, but nobody has walked the proposed site. Find it and check the ground. A bad choice here leaves the next sweep without artillery.',
 'Convoys in %s Province have been hit three nights running. Find and survey the suspected staging area so battalion can decide where to put its blocking force.',
 'The mountains have cut communications with two forward companies. Locate and survey a possible relay site before the next push leaves them beyond the reach of our radios.'}
function BOARD.mission(m)
  -- Upgrade pending contracts from the old two-to-four impact board.
  if m.kind=='bda' and m.goal then m.goal=clamp(m.goal,4,5) end
  if m.kind and m.goal then return m end
  local rng=love.math.newRandomGenerator(num(m.seed,1)%2147483646+11)
  local k=BOARD.types[rng:random(1,#BOARD.types)]
  m.kind=k
  local limits={recon={15,35},headhunter={3,15},scout={1,4},surveillance={4,10},bda={4,5},relay={4,7}}
  m.goal=limits[k] and rng:random(unpack(limits[k])) or 1
  if k=='village' then m.structures={'village'} end
  return m
end
function BOARD.typeName(k) return BOARD.tasks[k][1] end
function BOARD.objectiveText(m)
  BOARD.mission(m)
  return string.format(BOARD.tasks[m.kind][2],m.goal)
end
function BOARD.bonusText(m)
  BOARD.mission(m)
  return BOARD.bonuses[BOARD.tasks[m.kind][3]]
end
function BOARD.brief(m)
  BOARD.mission(m)
  local t=BOARD.tasks[m.kind][4]
  if m.kind=='scout' then t=BOARD.scouts[m.goal] end
  if not t then t=patrolText(m)
  elseif m.kind=='scout' or m.kind=='attack' or m.kind=='defend' then
    local list=m.kind=='scout' and m.goal==3 and BOARD.PROVINCES or BOARD.FIREBASES
    t=string.format(t,list[num(m.seed,1)%#list+1])
  else t=string.format(t,m.goal) end
  if m.kind~='breach' and m.kind~='deep' then t=t..' Extract by Huey.' end
  return t
end
end
local drawDesk; do  -- src/campaign/kill_cards.lua
-- ---- kill cards -------------------------------------------------------------
-- A bonus objective met on a successful mission earns a kill card: when the
-- report closes, the deck comes up on its own page; click it to draw.
-- Weapon and equipment cards come once and take effect at once. Cards that
-- stay in the deck until played. Mission cards can be returned before deployment.
squad.CARDS = {
  { id = 'ak47', title = 'AK-47', text = 'Captured AK-47s: the rifle joins the armory.', once = true },
  { id = 'intel', title = 'INTEL', hand = true, baseReward = 10, perTier = 5,
    describe = function(value) return '+' .. value .. ' intel from captured documents.' end,
    use = function(p, value) p.reconIntel = num(p.reconIntel, 50) + value end },
  {id='rangeDay',title='Range Day',hand=true,mission=true,baseReward=3,perTier=3,
    describe=function(v) return '+'..v..' CBT for each ranger.' end},
  {id='jungleTraining',title='Jungle Training',hand=true,mission=true,baseReward=5,perTier=5,
    describe=function(v) return '+'..v..'% ranger movement speed.' end},
  {id='airSuperiority',title='Air Superiority',hand=true,mission=true,baseReward=15,perTier=15,
    describe=function(v) return 'Reduce support cooldowns by '..v..'%.' end},
  {id='defector',title='Defector',hand=true,mission=true,baseReward=200,perTier=100,
    describe=function(v) return 'AI scout with '..(v/20)..' CBT and '..v..' px sight.' end},
  {id='layLow',title='Lay Low',hand=true,baseReward=5,perTier=5,
    describe=function(v) return 'Reduce campaign heat by '..v..'.' end,
    use=function(p,v)
      if num(p.reconHeat,0)<=0 then toast('Heat is already zero. Card kept.') return false end
      p.reconHeat=math.max(0,p.reconHeat-v)
    end},
  {id='opportunities',title='New Opportunities',hand=true,baseReward=1,perTier=1,
    describe=function(v) return 'Add '..v..(v==1 and ' mission.' or ' missions.') end,
    use=function(p,v)
      local board=BOARD.get(p)
      local start=#board.missions
      local used=p.reconMissionUsed
      p.reconMissionUsed={}
      for name,taken in pairs(used or {}) do p.reconMissionUsed[name]=taken end
      for n=1,v do
        BOARD.get(p,true)
        if #board.missions<start+n then
          for j=#board.missions,start+1,-1 do board.missions[j]=nil end
          p.reconMissionUsed=used
          toast('Not enough room on the board. Card kept.')
          return false
        end
      end
    end},
  {id='hearts',title='Hearts and Minds',hand=true,baseReward=1,perTier=1,
    describe=function(v) return 'Reduce all tactical variables by '..v..'%.' end,
    use=function(p,v)
      local changed=false
      for _,row in ipairs(squad.STRAT) do
        if squad.STRAT.value(row[1],p)>0 then
          squad.STRAT.change(p,row[1],-v)
          changed=true
        end
      end
      if not changed then toast('All tactical variables are zero. Card kept.') return false end
    end},
  {id='market',title='Black Market',hand=true,baseReward=1,perTier=1,
    describe=function(v) return 'Draw '..v..(v==1 and ' kill card.' or ' kill cards.') end,
    use=function(p,v)
      local results={}
      for i=1,v do results[i]=squad.drawCard(p) end
      squad.DECK.drawn,squad.DECK.tab,squad.DECK.page=results,4,1
    end},
  {id='paperwork',title='Detailed Paperwork',hand=true,baseReward=5,perTier=5,
    describe=function(v) return '+'..v..' merit.' end,
    use=function(p,v) squad.MEMO.addMerit(p,v) end},
  {id='chow',title='Good Chow',hand=true,baseReward=10,perTier=10,
    describe=function(v) return 'Restore '..v..' HP to every living ranger.' end,
    use=function(p,v)
      local healed=false
      for _,d in ipairs(p.reconRoster or {}) do
        local cap=num(d.maxHealth,100)
        if num(d.dead,0)==0 and num(d.health,cap)>0 and num(d.health,cap)<cap then
          d.health=math.min(cap,d.health+v)
          healed=true
        end
      end
      if not healed then toast('No wounded rangers. Good Chow kept in the deck.') return false end
    end},
  {id='experience',title='Field Experience',hand=true,baseReward=5000,perTier=5000,
    describe=function(v) return '+'..v..' profile XP.' end,
    use=function(p,v) squad.addCareerXP(p,v) end},
  {id='orange',title='Agent Orange',hand=true,mission=true,baseReward=30,perTier=10,
    describe=function(v) return 'Remove '..v..'% of the trees.' end},
  {id='cobra',title='Cobra Support',hand=true,mission=true,baseReward=1,perTier=1,
    describe=function(v) return 'Start with '..v..(v==1 and ' Cobra gunship.' or ' Cobra gunships.') end},
  {id='priority',title='Radio Priority',hand=true,mission=true,baseReward=15,perTier=10,
    describe=function(v) return '+'..v..'% radio success chance.' end},
  {id='payoff',title='Mission Payoff',hand=true,mission=true,baseReward=1.5,perTier=0.5,
    describe=function(v) return v..'x final mission XP.' end},
  {id='preflight',title='Birddog Preflight',hand=true,mission=true,baseReward=2,perTier=2,
    describe=function(v) return 'Start with '..v..' enemy assets spotted.' end},
}
for _,w in ipairs(RECON_WEAPONS.enemy) do
  if w.tag~='ak47' and not w.variantOnly then
    local art=w.artPrefix=='side_' and {'side_'..w.tag,unpack(w.crop)} or nil
    table.insert(squad.CARDS,{id=w.tag,title=w.name,text='Captured equipment added to the armory.',once=true,art=art})
  end
end
-- Shared permissions, independent of the weapon currently selected.
for _,card in ipairs({
  {id='m7a3cs',title='M7A3 CS',text='Unlocks three CS gas grenades per equipment slot.',art={'reconM7A3CS',3,7,36,34}},
  {id='m34wp',title='M34WP',text='Unlocks three white phosphorus grenades per equipment slot.',art={'reconM34WP',7,7,32,30}},
  {id='mk3a2',title='MK3A2',text='Unlocks three airburst grenades per equipment slot.',art={'reconMK3A2',3,7,36,34}},
  {id='scopes',title='Scopes',text='Unlocks scopes for the Mosin-Nagant, M1 Garand and M14.',art={'side_vcMosinPU',60,33,19,6}},
  {id='suppressor',title='Suppressor',text='Suppressors unlocked for compatible weapons.',art={'reconArt_reconPart_m16_supp',13,42,13,4}},
  {id='extendedMags',title='Extended mags',text='Larger magazines unlocked for compatible weapons.',art={'reconArt_m16_30',92,72,15,19}},
  {id='m203',title='M203',text='Underbarrel attachments unlocked for compatible weapons.',art={'reconArt_reconPart_m16_m203',25,41,31,11}}
}) do
  card.once=true
  squad.CARDS[#squad.CARDS+1]=card
end
squad.CARD = {}
for _, c in ipairs(squad.CARDS) do squad.CARD[c.id] = c end

-- Steam shuffleAbilities: each consecutive six promotes one tier.
squad.cardTiers = {'Bronze','Silver','Gold','Ruby','Skull'}
function squad.rollCardTier()
  local tier = 1
  while tier < #squad.cardTiers and love.math.random(1,6) == 6 do tier = tier + 1 end
  return tier
end

-- Save just ID and tier. Old hands stored bare IDs and retain base rewards.
-- Cache display data per tier so multiple copies never change one another.
function squad.handCard(entry)
  local record = type(entry)=='table'
  local card = squad.CARD[record and entry.id or entry]
  if not card or not card.hand then return nil end
  local tier = record and entry.rarity or 1
  if not squad.cardTiers[tier] then tier=1 end
  card.faces = card.faces or {}
  if not card.faces[tier] then
    local value = card.baseReward + (tier-1)*card.perTier
    card.faces[tier] = {id=card.id, title=card.title, hand=true, rarity=tier,
      reward=value, mission=card.mission, text=squad.cardTiers[tier]..'  '..card.describe(value), use=card.use}
  end
  return card.faces[tier]
end

function squad.drawCard(p)
  squad.migrateVariantUnlocks(p)
  if type(p.reconUnlocks) ~= 'table' then p.reconUnlocks = {} end
  local pool = {}
  for _, c in ipairs(squad.CARDS) do
    if not (c.once and p.reconUnlocks[c.id]) then pool[#pool + 1] = c end
  end
  local c = pool[love.math.random(1, #pool)]
  if c.once then p.reconUnlocks[c.id] = true squad.syncWeapons(p) end
  if c.hand then
    if type(p.reconHand) ~= 'table' then p.reconHand = {} end
    local entry = {id=c.id, rarity=squad.rollCardTier()}
    table.insert(p.reconHand, entry)
    c = squad.handCard(entry)
  end
  log('Kill card drawn: ' .. c.title)
  return c
end

-- Pending cards stay on the profile until deployment succeeds.
local Deck={tab=1,page=1,rows=6}
squad.DECK=Deck
function Deck.bonuses(p)
  local trees,assets,cobras,priority,xp=0,0,0,0,1
  local buffs={combat=0,speed=0,air=0,scouts={}}
  for _,entry in ipairs(p.reconNextCards or {}) do
    local c=squad.handCard(entry)
    if c and c.id=='orange' then trees=math.min(100,trees+c.reward)
    elseif c and c.id=='preflight' then assets=assets+c.reward
    elseif c and c.id=='cobra' then cobras=cobras+c.reward
    elseif c and c.id=='priority' then priority=priority+c.reward
    elseif c and c.id=='payoff' then xp=xp*c.reward
    elseif c and c.id=='rangeDay' then buffs.combat=buffs.combat+c.reward
    elseif c and c.id=='jungleTraining' then buffs.speed=buffs.speed+c.reward
    elseif c and c.id=='airSuperiority' then buffs.air=math.min(100,buffs.air+c.reward)
    elseif c and c.id=='defector' then table.insert(buffs.scouts,c.reward) end
  end
  return trees,assets,cobras,priority,xp,buffs
end

function squad.useHandCard(p,i)
  local c=squad.handCard(p.reconHand[i])
  if not c then return false end
  if c.mission then
    local trees,_,_,_,_,buffs=Deck.bonuses(p)
    if c.id=='airSuperiority' and buffs.air>=100 then
      toast('Support cooldowns already removed. Card kept.') return false
    end
    if c.id=='orange' and trees>=100 then
      toast('All trees are already marked for removal.') return false
    end
    p.reconNextCards=p.reconNextCards or {}
    table.insert(p.reconNextCards,p.reconHand[i])
  elseif c.use(p,c.reward)==false then return false end
  table.remove(p.reconHand,i)
  squad.SAVE.save('kill card played')
  playSound('paperGrab')
  toast((c.mission and 'Next mission  ' or 'Applied  ')..c.title..'   '..c.text)
  return true
end

-- Partial shuffle: exact sample without replacement, including stacked cards.
local function choose(items,n)
  n=math.min(n,#items)
  for i=1,n do
    local j=love.math.random(i,#items)
    items[i],items[j]=items[j],items[i]
  end
  for i=#items,n+1,-1 do items[i]=nil end
end
function Deck.deploy(p,field)
  if not p.reconNextCards or #p.reconNextCards==0 then return end
  local trees,assets,cobras,priority,xp,buffs=Deck.bonuses(p)
  if buffs.combat>0 or buffs.speed>0 then
    for _,pair in ipairs(session.refs) do
      local a=pair.field
      a.skill=num(a.skill,30)+buffs.combat
      a.speed=num(a.speed,1)*(1+buffs.speed/100)
    end
  end
  if buffs.air>0 then session.airReduction=buffs.air end
  if #buffs.scouts>0 then session.scoutOrders=buffs.scouts end
  if priority>0 then session.radioPriority=priority end
  if xp>1 then session.cardXP=xp end
  if cobras>0 then RADIO.COBRA.deploy(cobras) end
  if trees>0 then
    local live={}
    for _,o in ipairs(JUNGLE.canopy) do
      if not o.dead and o.kind=='tree' then live[#live+1]=o end
    end
    choose(live,math.floor(#live*trees/100+0.5))
    -- The visibility grid, LOS blockers and landing checks share these objects.
    for _,o in ipairs(live) do o.dead=true end
    JUNGLE.lastWin=nil
    JUNGLE.rebuildMapPoints()
  end
  if assets>0 then
    local targets={}
    for _,s in ipairs(squad.STRUCT.live) do
      if not s.spotted and not s.destroyed and not s.def.grouped and squad.PHOTO.asset(s) then
        targets[#targets+1]=s
      end
    end
    choose(targets,assets)
    -- Reveal actual sites without granting a ranger credit for an aerial find.
    squad.STRUCT.showGroup(field,targets)
  end
  p.reconNextCards=nil
  squad.SAVE.save('mission cards applied')
end

function Deck.hit(x,y) return inRect(x,y,370,579,62,76) or inRect(x,y,432,590,160,52) end
function squad.drawHand(g,p,mx,my)
  local hot=Deck.hit(mx,my)
  local y=hot and 581 or 585
  for i=2,0,-1 do REPORT.cardBack(g,380-i*4,y-i*2,47,66) end
  local count=#(p.reconHand or {})
  local queued=#(p.reconNextCards or {})
  g.setFont(inkFont(18))
  outlinedText(g,'KILL CARDS   '..count,439,596,230,'left',1,0.93,0.72,1)
  g.setFont(font(14))
  outlinedText(g,queued..' for next mission',439,619,230,'left',0.96,0.9,0.76,1)
  return hot
end
local tabs={'Available','Next mission','Permanent'}
local function entries(p)
  if Deck.tab==4 then return Deck.drawn end
  if Deck.tab==1 then return p.reconHand or {} end
  if Deck.tab==2 then return p.reconNextCards or {} end
  local unlocked={}
  for _,c in ipairs(squad.CARDS) do
    if c.once and p.reconUnlocks and p.reconUnlocks[c.id] then unlocked[#unlocked+1]=c end
  end
  return unlocked
end
local function page(p)
  local list=entries(p)
  local pages=math.max(1,math.ceil(#list/Deck.rows))
  Deck.page=clamp(Deck.page,1,pages)
  return list,pages,(Deck.page-1)*Deck.rows
end
local function face(entry)
  if Deck.tab>=3 then return entry end
  return squad.handCard(entry)
end
function Deck.at(p,x,y)
  if inRect(x,y,998,98,141,40) then return 'back' end
  for i=1,3 do
    if inRect(x,y,142+(i-1)*221,98,215,44) then return 'tab'..i end
  end
  local list,pages,offset=page(p)
  if Deck.page>1 and inRect(x,y,163,588,120,40) then return 'prev' end
  if Deck.page<pages and inRect(x,y,650,588,120,40) then return 'next' end
  for i=1,Deck.rows do
    if list[offset+i] and inRect(x,y,163,171+(i-1)*68,607,63) then return offset+i end
  end
end
function Deck.click(p,hit)
  if not hit then return end
  if type(hit)=='number' then
    if Deck.tab==1 then squad.useHandCard(p,hit)
    elseif Deck.tab==2 then
      local entry=table.remove(p.reconNextCards,hit)
      if entry then
        p.reconHand=p.reconHand or {}
        table.insert(p.reconHand,entry)
        squad.SAVE.save('kill card returned')
        playSound('paperGrab')
        toast('Returned to the deck.')
      end
    end
    return
  end
  if hit=='back' then desk.screen=nil
  elseif hit=='prev' then Deck.page=Deck.page-1
  elseif hit=='next' then Deck.page=Deck.page+1
  else Deck.tab,Deck.page=tonumber(hit:sub(4)),1 end
  playSound('paperGrab')
end

function Deck.draw(g,p)
  drawWood(g,720)
  drawTitle(g,'Kill Cards')
  local mx,my=love.mouse.getPosition()
  local hit=Deck.at(p,mx,my)
  local list,pages,offset=page(p)
  local ink={0.14,0.15,0.10}
  local paper={0.90,0.85,0.69}
  local light={0.99,0.94,0.79}
  local olive={0.21,0.25,0.15}
  local red={0.48,0.13,0.09}
  local function box(x,y,w,h,c)
    g.setColor(c[1],c[2],c[3],1)
    g.rectangle('fill',x,y,w,h)
  end
  local function label(s,x,y,w,size,c,align)
    local f=inkFont(size)
    g.setFont(f)
    g.setColor(c[1],c[2],c[3],1)
    g.printf(s,x,y,w,align or 'center')
  end
  local function button(id,s,x,y,w)
    box(x,y,w,40,hit==id and red or olive)
    label(s,x,y+7,w,20,light)
  end
  box(150,150,997,508,ink)
  box(142,142,997,508,paper)
  box(794,142,345,508,ink)
  for i,name in ipairs(tabs) do
    local x=142+(i-1)*221
    local active=i==Deck.tab
    box(x,98,215,44,active and paper or hit=='tab'..i and red or olive)
    label(name,x,107,215,21,active and ink or light)
  end
  if Deck.tab==4 then
    box(805,98,185,44,paper)
    label('Black Market',805,107,185,21,ink)
  end
  button('back','Back  [Esc]',998,98,141)
  local focus=type(hit)=='number' and hit or offset+1
  if #list==0 then
    label(({'No cards in hand','No cards queued','No equipment unlocked'})[Deck.tab],163,306,607,30,ink)
    label(({'Earn a mission bonus or brief contacts for a draw.',
      'Click a mission card in Available to queue it.',
      'Equipment cards unlock automatically when drawn.'})[Deck.tab],163,353,607,19,olive)
  end
  for i=1,Deck.rows do
    local index=offset+i
    local c=face(list[index])
    if c then
      local y=171+(i-1)*68
      local hot=hit==index
      box(163,y,607,63,hot and light or {0.84,0.79,0.62})
      box(163,y,5,63,hot and red or olive)
      local badge=c.rarity and rawget(_G,'rarity'..c.rarity)
      if badge then
        local w,h=badge:getDimensions()
        local k=math.min(40/w,36/h)
        g.setColor(1,1,1,1)
        g.draw(badge,198,y+31,0,k,k,w/2,h/2)
      else g.setColor(0.15,0.16,0.11,1) REPORT.spade(g,198,y+31,11) end
      label(c.title,231,y+5,383,21,ink,'left')
      label(c.text,231,y+33,401,16,olive,'left')
      local action=c.once and 'Unlocked' or Deck.tab==4 and 'In deck' or Deck.tab==2 and 'Return' or c.mission and 'Next mission' or 'Use now'
      label(action,635,y+18,126,19,c.once and olive or red)
    end
  end
  if Deck.page>1 then button('prev','< Previous',163,588,120) end
  if Deck.page<pages then button('next','Next >',650,588,120) end
  label(Deck.page..' / '..pages..'     '..#list..' cards',284,596,365,18,ink)
  local c=face(list[focus])
  local trees,assets,cobras,priority,xp,buffs=Deck.bonuses(p)
  local compact=buffs.combat+buffs.speed+buffs.air+#buffs.scouts>0
  local w=compact and 148 or 192
  local top=compact and 388 or 459
  if c then REPORT.cardFace(g,c,966-w/2,top-16-math.floor(w*110/78),w,w*110/78)
  else REPORT.cardBack(g,966-w/2,top-16-math.floor(w*110/78),w,w*110/78) end
  local n=#(p.reconNextCards or {})
  label('NEXT MISSION   /   '..n..' QUEUED',807,top,319,20,light)
  box(836,top+33,261,2,olive)
  local y=top+44
  local function summary(text)
    label(text,807,y,319,18,paper)
    y=y+(compact and 23 or 27)
  end
  if trees>0 then summary(trees..'% of trees removed') end
  if assets>0 then summary(assets..' assets spotted') end
  if cobras>0 then summary(cobras..(cobras==1 and ' Cobra gunship' or ' Cobra gunships')) end
  if priority>0 then summary('+'..priority..'% radio success chance') end
  if xp>1 then summary(string.format('%.6g',xp)..'x mission XP') end
  if buffs.combat>0 then summary('+'..buffs.combat..' ranger CBT') end
  if buffs.speed>0 then summary('+'..buffs.speed..'% movement speed') end
  if buffs.air>0 then summary('-'..buffs.air..'% support cooldowns') end
  if #buffs.scouts>0 then summary('Defectors   '..#buffs.scouts) end
  if n==0 then summary('No mission cards queued') end
end

function drawDesk(g)
  local mx, my = love.mouse.getPosition()
  local hover = deskItemAt(mx, my)
  drawWood(g, SCENE_H)
  g.setColor(0, 0, 0, 0.35)
  local tab = image(TABLE.img)
  g.rectangle('fill', TABLE.x + 10, TABLE.y + 10, tab:getWidth() * TABLE.s, tab:getHeight() * TABLE.s)
  g.setColor(1, 1, 1, 1)
  g.draw(tab, TABLE.x, TABLE.y, 0, TABLE.s, TABLE.s)

  for _, item in ipairs(DESK) do
    if item.id == 'map' then
      if not desk.mapImage then
        local ok, img = pcall(buildDeskMap)
        desk.mapImage = ok and img or false
      end
      if desk.mapImage then
        g.setColor(0, 0, 0, 0.35)
        g.rectangle('fill', DESK_MAP.x + 8, DESK_MAP.y + 8, DESK_MAP.tw * DESK_MAP.px, DESK_MAP.th * DESK_MAP.px)
        g.setColor(1, 1, 1, 1)
        g.draw(desk.mapImage, DESK_MAP.x, DESK_MAP.y, 0, DESK_MAP.px, DESK_MAP.px)
        local okB, errB = pcall(BOARD.draw, g, currentPlayer(), hover == item)
        if not okB then log('Board error: ' .. tostring(errB)) end
        drawMission(g)
      end
      desk.handHover=squad.drawHand(g,currentPlayer(),mx,my)
    elseif item.id == 'bullets' then
      local bullet = image('reconDeskBullet')
      if bullet then
        g.setColor(1, 1, 1, 1)
        for _, b in ipairs(desk.bullets) do
          drawProp(g, { x = b.x, y = b.y, r = b.r, s = R.BULLET_SCALE }, bullet)
        end
      end
    else
      local img = itemImage(item)
      if img then
        g.setColor(1, 1, 1, 1)
        drawProp(g, item, img)
        if item.id == 'memo' then pcall(squad.MEMO.drawBox, g, item, currentPlayer()) end
        if hover == item then
          g.setBlendMode('add')
          g.setColor(1, 1, 1, 0.22)
          drawProp(g, item, img)
          if item.id == 'memo' then pcall(squad.MEMO.drawBox, g, item, currentPlayer()) end
          g.setBlendMode('alpha')
        end
        if item.page then
          -- day count centred on the calendar page
          local w, h = img:getDimensions()
          local px, py, pw, ph = item.page[1], item.page[2], item.page[3], item.page[4]
          local cx = item.x + (px + pw / 2 - w / 2) * item.s
          local cy = item.y + (py + ph / 2 - h / 2) * item.s
          -- pixel digits (3x5) on the calendar's own pixel grid
          local text = tostring(squad.days())
          local px = item.s
          local tw = (#text * 4 - 1) * px
          -- snapped to the prop's own pixels
          local gx, gy = item.x - w / 2 * px, item.y - h / 2 * px
          local x0 = gx + math.floor((cx - tw / 2 - gx) / px + 0.5) * px
          local y0 = gy + math.floor((cy - 2.5 * px - gy) / px + 0.5) * px
          g.setColor(0.10, 0.09, 0.08, 1)
          for i = 1, #text do
            local rows = desk.DIGITS[text:sub(i, i)]
            if rows then
              for r = 1, 5 do
                local row = rows[r]
                for c = 1, 3 do
                  if row:sub(c, c) == '#' then
                    g.rectangle('fill', x0 + ((i - 1) * 4 + c - 1) * px, y0 + (r - 1) * px, px, px)
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  if desk.handHover then
    drawTitle(g, 'Kill Cards')
    g.setFont(inkFont(18))
    outlinedText(g,'Click to open the deck',0,70,1280,'center',0.98,0.88,0.57,1)
  elseif hover and hover.id == 'calendar' then
    local p=currentPlayer()
    drawTitle(g, string.format('Tour %d  -  %d%% chance of another tour',squad.career(p).tours,squad.MEMO.merit(p)))
  elseif hover and hover.id == 'map' then
    -- over the map: only a mission's red X has a title
    local m = BOARD.missionAt(currentPlayer(), mx, my)
    drawTitle(g, m and ('Operation ' .. m.name .. ' - ' .. BOARD.typeName(BOARD.mission(m).kind)) or nil)
  else
    drawTitle(g, hover and hover.name)
  end
end

end
local armory; do  -- src/ui/armory.lua
-- ---------------------------------------------------------------------------
-- Armory: weapons hung on a wall on pairs of hooks, with empty hooks for the
-- weapons still to come. The wall scrolls sideways like the vanilla memorial
-- (A / D or the arrow keys, or the mouse wheel). Clicking a weapon opens its
-- briefing paper in a folder.
-- ---------------------------------------------------------------------------
armory = { scroll = 0, momentum = 0, brief = nil, tex = nil, press = nil }
local ARMORY = { slotW = 460, firstX = 40, rows = { 205, 395, 585 }, scale = 6, minSlots = 12 }

-- slots fill the three rows column by column; at least minSlots, always a
-- spare column of empty hooks
local function armorySlots()
  local rows = #ARMORY.rows
  local n = math.max(ARMORY.minSlots, #RECON_WEAPONS + rows)
  return math.ceil(n / rows) * rows
end

local function armoryColumns()
  return armorySlots() / #ARMORY.rows
end

local function armoryMaxScroll()
  return math.max(0, ARMORY.firstX * 2 + armoryColumns() * ARMORY.slotW - 1280)
end

-- wall planks, generated once at 1/8 size and drawn chunky
local function armoryWall()
  if armory.tex then return armory.tex end
  local tw, th = 64, 90
  local data = love.image.newImageData(tw, th)
  local rng = love.math.newRandomGenerator(7)
  local tint = {}
  for i = 0, th do tint[i] = 0.9 + rng:random() * 0.2 end
  data:mapPixel(function(x, y)
    local plank = math.floor(y / 6)
    local n = love.math.noise(x * 0.15, y * 0.5 + plank * 3) * 0.12
    local t = tint[plank] + n
    local r, g, b = 0.36 * t, 0.29 * t, 0.20 * t
    if y % 6 == 0 then r, g, b = r * 0.72, g * 0.72, b * 0.72 end
    return r, g, b, 1
  end)
  armory.tex = love.graphics.newImage(data)
  armory.tex:setFilter('nearest', 'nearest')
  return armory.tex
end

local function slotX(i)
  local col = math.floor((i - 1) / #ARMORY.rows)
  return ARMORY.firstX + col * ARMORY.slotW - armory.scroll
end

local function slotY(i)
  local gun=RECON_WEAPONS[i]
  local row=(i-1)%#ARMORY.rows+1
  local lift=gun and gun.tag=='vcRpd' and 40 or 0
  return ARMORY.rows[row]-lift
end

-- a wall hook whose cradle top is at (x, y): the weapon's underside rests on
-- it, behind the upturned front lip. `front`: draw only the lip (over the gun).
local function drawHook(g, x, y, front)
  local u = 3
  if not front then
    g.setColor(0.09, 0.09, 0.08, 1)
    g.rectangle('fill', x - 4 * u, y - 13 * u, 8 * u, 5 * u)      -- wall plate
    g.rectangle('fill', x - 2 * u, y - 9 * u, 4 * u, 10 * u)      -- arm down the wall
    g.rectangle('fill', x - 2 * u, y, 8 * u, 3 * u)               -- cradle
    g.setColor(0.40, 0.40, 0.37, 1)
    g.rectangle('fill', x - 3 * u, y - 12 * u, 2 * u, u)          -- screw heads
    g.rectangle('fill', x + 1 * u, y - 12 * u, 2 * u, u)
    g.rectangle('fill', x - 1 * u, y - 8 * u, u, 8 * u)
  end
  g.setColor(0.09, 0.09, 0.08, 1)
  g.rectangle('fill', x + 4 * u, y - 4 * u, 2 * u, 7 * u)         -- front lip
  g.setColor(0.40, 0.40, 0.37, 1)
  g.rectangle('fill', x + 4 * u, y - 4 * u, u, 6 * u)
end

local DEFAULT_RESTS = { { -95, 0 }, { 95, 6 } }   -- empty hooks: offsets from the slot centre

-- the weapon in slot i: its on-screen box (left, top, width, height); the
-- first rest point's underside sits on the rack line
local function rackedBox(i)
  local w = RECON_WEAPONS[i]
  if not w then return nil end
  local img, quad, ww, wh = weaponArt(w)
  if not img then return nil end
  local s = w.rackScale or ARMORY.scale
  local cx = slotX(i) + ARMORY.slotW / 2
  local r1 = w.rests and w.rests[1] or { ww / 4, wh / 2 }
  return cx - ww * s / 2, slotY(i) - r1[2] * s, ww * s, wh * s, img, quad
end

-- the two hook positions of slot i (screen x, cradle y)
local function hookPoints(i)
  local cx = slotX(i) + ARMORY.slotW / 2
  local w = RECON_WEAPONS[i]
  local bx, by = rackedBox(i)
  if w and bx and w.rests then
    local s = w.rackScale or ARMORY.scale
    return { { bx + w.rests[1][1] * s, by + w.rests[1][2] * s }, { bx + w.rests[2][1] * s, by + w.rests[2][2] * s } }
  end
  local y = slotY(i)
  return { { cx + DEFAULT_RESTS[1][1], y + DEFAULT_RESTS[1][2] }, { cx + DEFAULT_RESTS[2][1], y + DEFAULT_RESTS[2][2] } }
end

-- the pistol rack along the top of the wall: small pegs, each pistol hung
-- by its trigger guard, turned 45 degrees (muzzle down); the unlocked
-- pistols first, then empty pegs
ARMORY.pistol = { y = 84, first = 140, gap = 230, scale = 3, rot = math.rad(45), hang = { 0.60, 0.55 } }
local function pegCount()
  return math.max(#squad.PISTOLS, math.floor((armoryColumns() * ARMORY.slotW) / ARMORY.pistol.gap))
end
local function pegX(k)
  return ARMORY.firstX + ARMORY.pistol.first + (k - 1) * ARMORY.pistol.gap - armory.scroll
end
-- pistol k: its art, quad, size and the screen point of its middle
local function pistolPlace(k)
  local w = squad.pistolsUnlocked()[k]
  if not w then return nil end
  local img, quad, ww, wh = weaponArt(w)
  if not img then return nil end
  local P = ARMORY.pistol
  local hx, hy = ww * P.hang[1], wh * P.hang[2]
  local dx, dy = (ww / 2 - hx) * P.scale, (wh / 2 - hy) * P.scale
  local c, s = math.cos(P.rot), math.sin(P.rot)
  local px, py = pegX(k), P.y
  return w, img, quad, ww, wh, hx, hy, px + dx * c - dy * s, py + dx * s + dy * c
end

local function drawPeg(g, x, y, front)
  local u = 2
  g.setColor(0.09, 0.09, 0.08, 1)
  if not front then
    g.rectangle('fill', x - 4 * u, y - 6 * u, 8 * u, 6 * u)        -- wall plate
    g.setColor(0.40, 0.40, 0.37, 1)
    g.rectangle('fill', x - 3 * u, y - 5 * u, u, u)                -- screws
    g.rectangle('fill', x + 2 * u, y - 5 * u, u, u)
  else
    g.rectangle('fill', x - u, y - u, 3 * u, 3 * u)                -- the peg's end, over the guard
    g.setColor(0.40, 0.40, 0.37, 1)
    g.rectangle('fill', x - u, y - u, u, u)
  end
end

-- the weapon under the mouse (a table from RECON_WEAPONS or squad.PISTOLS)
local function armoryWeaponAt(mx, my)
  for i = 1, #RECON_WEAPONS do
    local x, y, w, h = rackedBox(i)
    if x and inRect(mx, my, x, y, w, h) then return RECON_WEAPONS[i] end
  end
  for k = 1, #squad.pistolsUnlocked() do
    local w, _, _, ww, wh, _, _, cx, cy = pistolPlace(k)
    if w then
      local r = math.max(ww, wh) * ARMORY.pistol.scale * 0.5
      if (mx - cx) ^ 2 + (my - cy) ^ 2 < r * r then return w end
    end
  end
  return nil
end

function armory.update(dt)
  local down = love.keyboard.isDown
  if not armory.brief then
    if down('right', 'd') then armory.momentum = math.min(14, armory.momentum + 1.2) end
    if down('left', 'a') then armory.momentum = math.max(-14, armory.momentum - 1.2) end
  end
  armory.momentum = armory.momentum * 0.88
  if math.abs(armory.momentum) < 0.05 then armory.momentum = 0 end
  armory.scroll = clamp(armory.scroll + armory.momentum * dt * 60, 0, armoryMaxScroll())
end

function armory.wheel(dy)
  if not armory.brief then armory.momentum = clamp(armory.momentum - dy * 6, -20, 20) end
end

local BRIEF = { x = 240, y = 60, w = 800, h = 600 }
local function briefClose()
  return BRIEF.x + BRIEF.w - 46, BRIEF.y + 8, 38, 38
end

local function drawBrief(g, w)
  local f = BRIEF
  g.setColor(0, 0, 0, 0.55)
  g.rectangle('fill', 0, 0, 1280, 720)
  -- manila folder with the paper on it
  g.setColor(0.70, 0.58, 0.34, 1)
  g.rectangle('fill', f.x, f.y, f.w, f.h)
  g.rectangle('fill', f.x + 24, f.y - 18, 180, 22)
  g.setColor(0.55, 0.45, 0.25, 1)
  g.rectangle('line', f.x + 0.5, f.y + 0.5, f.w - 1, f.h - 1)
  local px, py, pw, ph = f.x + 40, f.y + 34, f.w - 80, f.h - 64
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', px, py, pw, ph)
  g.setColor(0.70, 0.12, 0.10, 1)
  g.setFont(font(14))
  g.print('RESTRICTED  //  WEAPONS BRIEFING', px + 24, py + 16)
  g.setColor(0.10, 0.10, 0.08, 1)
  g.setFont(font(28))
  g.print(w.title or w.name, px + 24, py + 40)
  g.rectangle('fill', px + 24, py + 78, pw - 48, 2)
  -- picture of the weapon
  local img, quad, ww, wh = weaponArt(w)
  if img then
    local s = math.min(5, w.rackScale or 5, 120 / wh)
    g.setColor(1, 1, 1, 1)
    g.draw(img, quad, px + pw / 2, py + 142, 0, s, s, ww / 2, wh / 2)
  end
  -- description
  g.setColor(0.10, 0.10, 0.08, 1)
  g.setFont(font(16))
  g.printf(w.brief or '', px + 24, py + 206, pw - 48, 'left')
  -- stats, as the game builds the weapon
  local st = weaponStats(w.tag) or {}
  local rof = st.action == 'auto' and st.rofTime and (math.floor(60 / st.rofTime + 0.5) .. ' rpm') or tostring(st.action or '?')
  local rows = {
    { 'Action', tostring(st.action or '?') }, { 'Magazine', tostring(st.maxAmmo or '?') .. ' rounds' },
    { 'Range', tostring(st.range or '?') }, { 'Damage', tostring(st.damage or '?') },
    { 'Rate of fire', rof }, { 'Recoil', tostring(st.recoil or '?') },
    { 'Bulk', tostring(st.bulk or '?') }, { 'Jam chance', tostring(st.jamPercent or '?') .. '%' },
  }
  g.setFont(font(18))
  local sy = py + 352
  for i, row in ipairs(rows) do
    local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
    local x = px + 24 + col * (pw / 2)
    g.print(row[1] .. ':', x, sy + line * 30)
    g.print(row[2], x + 150, sy + line * 30)
  end
  g.setFont(font(13))
  g.setColor(0.35, 0.33, 0.28, 1)
  g.print('Click anywhere or press Esc to close', px + 24, py + ph - 26)
  -- close X
  local cx, cy, cw, ch = briefClose()
  local mx, my = love.mouse.getPosition()
  g.setColor(inRect(mx, my, cx, cy, cw, ch) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(6)
  g.line(cx + 6, cy + 6, cx + cw - 6, cy + ch - 6)
  g.line(cx + cw - 6, cy + 6, cx + 6, cy + ch - 6)
  g.setLineWidth(1)
end

function armory.draw(g)
  local wall = armoryWall()
  local mx, my = love.mouse.getPosition()
  -- wall, scrolling (drawn in tiles of 512 px)
  g.setColor(1, 1, 1, 1)
  local tileW = 512
  local off = -(armory.scroll % tileW)
  for x = off, 1280, tileW do g.draw(wall, x, 0, 0, tileW / 64, 720 / 90) end
  -- a batten along the wall behind each row of hooks
  for _, ry in ipairs(ARMORY.rows) do
    g.setColor(0.18, 0.13, 0.08, 1)
    g.rectangle('fill', 0, ry - 44, 1280, 16)
    g.setColor(0.30, 0.22, 0.14, 1)
    g.rectangle('fill', 0, ry - 44, 1280, 3)
  end
  local hover = (not armory.brief) and armoryWeaponAt(mx, my) or nil
  -- the pistol rack (top of the wall)
  local P = ARMORY.pistol
  g.setColor(0.18, 0.13, 0.08, 1)
  g.rectangle('fill', 0, P.y - 16, 1280, 12)
  g.setColor(0.30, 0.22, 0.14, 1)
  g.rectangle('fill', 0, P.y - 16, 1280, 3)
  for k = 1, pegCount() do
    local px = pegX(k)
    if px > -120 and px < 1400 then
      drawPeg(g, px, P.y)
      local w, img, quad, ww, wh, hx, hy = pistolPlace(k)
      if w then
        g.setColor(0, 0, 0, 0.35)
        g.draw(img, quad, px + 6, P.y + 8, P.rot, P.scale, P.scale, hx, hy)
        g.setColor(1, 1, 1, 1)
        g.draw(img, quad, px, P.y, P.rot, P.scale, P.scale, hx, hy)
        if hover == w then
          g.setBlendMode('add')
          g.setColor(1, 1, 1, 0.18)
          g.draw(img, quad, px, P.y, P.rot, P.scale, P.scale, hx, hy)
          g.setBlendMode('alpha')
        end
        drawPeg(g, px, P.y, true)
      end
    end
  end
  for i = 1, armorySlots() do
    local x0 = slotX(i)
    if x0 + ARMORY.slotW > -50 and x0 < 1330 then
      local cx = x0 + ARMORY.slotW / 2
      -- two hooks under where a rifle rests
      local hooks = hookPoints(i)
      for _, h in ipairs(hooks) do drawHook(g, h[1], h[2]) end
      local w = RECON_WEAPONS[i]
      local bx, by, bw, bh, img, quad = rackedBox(i)
      if img then
        local hv = hover == w
        local rackSize=w.rackScale or ARMORY.scale
        g.push()
        g.setColor(0, 0, 0, 0.35)
        g.draw(img, quad, bx + 8, by + 10, 0, rackSize, rackSize)
        g.setColor(1, 1, 1, 1)
        g.draw(img, quad, bx, by, 0, rackSize, rackSize)
        if hv then
          g.setBlendMode('add')
          g.setColor(1, 1, 1, 0.18)
          g.draw(img, quad, bx, by, 0, rackSize, rackSize)
          g.setBlendMode('alpha')
        end
        g.pop()
      end
      for _, h in ipairs(hooks) do drawHook(g, h[1], h[2], true) end   -- lips in front of the gun
    end
  end
  g.setFont(font(14))
  outlinedText(g, 'A / D or mouse wheel to look along the wall  -  click a weapon for its briefing',
    0, 676, 1280, 'center', 0.85, 0.82, 0.70, 1)
  local hot = inRect(mx, my, BACK_BTN.x, BACK_BTN.y, BACK_BTN.w, BACK_BTN.h)
  g.setFont(inkFont(24))
  outlinedText(g, 'Back', BACK_BTN.x, BACK_BTN.y + 3, BACK_BTN.w, 'left',
    hot and 0.98 or 0.85, hot and 0.88 or 0.85, hot and 0.57 or 0.85, 1)
  if armory.brief then drawBrief(g, armory.brief) end
end

function armory.pressAt(mx, my)
  armory.press = { weapon = (not armory.brief) and armoryWeaponAt(mx, my) or nil }
end

-- returns true when the armory should close
function armory.releaseAt(mx, my)
  local p = armory.press
  armory.press = nil
  if armory.brief then
    armory.brief = nil
    playSound('paperGrab')
    return false
  end
  if inRect(mx, my, BACK_BTN.x, BACK_BTN.y, BACK_BTN.w, BACK_BTN.h) then return true end
  if p and p.weapon and armoryWeaponAt(mx, my) == p.weapon then
    armory.brief = p.weapon
    playSound('paperSound')
  end
  return false
end

-- Esc: close the briefing first, then the armory
function armory.escape()
  if armory.brief then armory.brief = nil return false end
  return true
end

end
local drawScreen, deskAction; do  -- src/ui/heat.lua
-- ---- heat (the radio on the table) -----------------------------------------
-- A thermometer on a wooden board, drawn small (1 px = 3 screen px, hard
-- edges, dark outlines, like the game's sprites) and filled to the heat.
REPORT.THERMO = { W = 44, H = 160, S = 3, X = 300, Y = 128 }
function REPORT.thermoArt(heat)
  local T = REPORT.THERMO
  if REPORT.thermo and REPORT.thermo.heat == heat then return REPORT.thermo.canvas end
  local canvas = REPORT.thermo and REPORT.thermo.canvas
  if not canvas then
    canvas = love.graphics.newCanvas(T.W, T.H)
    canvas:setFilter('nearest', 'nearest')
  end
  local g = love.graphics
  g.push('all')
  g.setCanvas(canvas)
  g.origin()
  g.clear(0, 0, 0, 0)
  g.setLineWidth(1)
  g.setLineStyle('rough')
  local function box(x, y, w, h, r, gg, b) g.setColor(r, gg, b, 1) g.rectangle('fill', x, y, w, h) end
  -- the board: dark outline, planks, a lighter edge, nails
  box(2, 2, 40, 156, 0.13, 0.08, 0.05)
  box(3, 3, 38, 154, 0.45, 0.29, 0.16)
  box(3, 3, 38, 2, 0.58, 0.40, 0.23)
  box(3, 3, 2, 154, 0.55, 0.37, 0.21)
  box(3, 80, 38, 1, 0.33, 0.21, 0.11)
  for _, n in ipairs({ { 6, 6 }, { 36, 6 }, { 6, 152 }, { 36, 152 } }) do
    box(n[1], n[2], 2, 2, 0.16, 0.14, 0.12)
    box(n[1], n[2], 1, 1, 0.62, 0.60, 0.55)
  end
  -- the scale: a tick every 10 %, longer at 0, 50 and 100
  local top, bottom = 16, 128
  for i = 0, 10 do
    local y = math.floor(bottom - i * (bottom - top) / 10 + 0.5)
    local long = i % 5 == 0
    box(long and 9 or 12, y, long and 8 or 5, 1, 0.14, 0.09, 0.05)
    box(28, y, long and 8 or 5, 1, 0.14, 0.09, 0.05)
  end
  -- the glass tube and the bulb
  box(18, 10, 9, 124, 0.12, 0.09, 0.07)
  box(19, 11, 7, 122, 0.86, 0.86, 0.80)
  box(20, 12, 1, 118, 0.97, 0.97, 0.93)
  g.setColor(0.12, 0.09, 0.07, 1)
  g.circle('fill', 22.5, 140.5, 11)
  g.setColor(0.66, 0.07, 0.04, 1)
  g.circle('fill', 22.5, 140.5, 9)
  box(19, 135, 2, 2, 0.93, 0.45, 0.35)
  -- the mercury
  local y0 = math.floor(bottom - heat / 100 * (bottom - top) + 0.5)
  if heat > 0 then y0 = math.min(y0, bottom - 1) end
  box(21, y0, 4, 134 - y0, 0.66, 0.07, 0.04)
  box(21, y0, 1, 134 - y0, 0.85, 0.27, 0.19)
  g.setCanvas()
  g.pop()
  REPORT.thermo = { heat = heat, canvas = canvas }
  return canvas
end

-- what heat does, with this heat's numbers
function REPORT.heatLines(h)
  return {
    string.format('Enemy force: each step up from a Det (Section, Platoon, Company, Regiment) has a %d%% chance.', math.floor(h / 2)),
    string.format('QRF size: each step up has a %d%% chance.', math.min(100, h * 2)),
    string.format('QRF readiness: each step up has a %d%% chance. The readier it is, the sooner it arrives.', h),
    string.format('LZ ambush: a %d%% chance that a force waits at your landing zone.', math.floor(h / 2)),
    string.format('In the field: each shot without a suppressor has a %d%% chance to send the QRF your way '
      .. '(with one: 5%% of that), a landing Huey %d%%. Explosions always do.', h, math.min(100, h + 25)),
    string.format('Booby traps: one for every point of heat (%d on the next mission).', h),
    'Rises 1 for each enemy killed, falls 2 for each day that passes.',
  }
end

function REPORT.drawHeat(g, heat)
  local T = REPORT.THERMO
  local ok, art = pcall(REPORT.thermoArt, heat)
  if ok and art then
    g.setColor(0, 0, 0, 0.35)
    g.rectangle('fill', T.X + 4 * T.S, T.Y + 4 * T.S, (T.W - 4) * T.S, (T.H - 4) * T.S)
    g.setColor(1, 1, 1, 1)
    g.draw(art, T.X, T.Y, 0, T.S, T.S)
  end
  -- scale numbers beside the board
  g.setFont(inkFont(20))
  for _, v in ipairs({ 0, 50, 100 }) do
    local y = T.Y + (128 - v / 100 * 112) * T.S
    outlinedText(g, tostring(v), T.X - 70, y - 12, 60, 'right', 0.95, 0.92, 0.80, 1)
  end
  local x, w = 500, 700
  g.setFont(inkFont(40))
  outlinedText(g, 'HEAT  ' .. heat .. '%', x, 128, w, 'left', 0.98, 0.88, 0.57, 1)
  local f = inkFont(20)
  g.setFont(f)
  local y = 188
  for _, line in ipairs(REPORT.heatLines(heat)) do
    outlinedText(g, line, x, y, w, 'left', 0.95, 0.92, 0.80, 1)
    local _, wrapped = f:getWrap(line, w)
    y = y + #wrapped * f:getHeight() + 12
  end
end

function drawScreen(g)
  drawWood(g, 720)
  drawTitle(g, SCREEN_TITLES[desk.screen])
  if desk.screen == 'heat' then
    -- heat: +1 an enemy killed, -2 a calendar day
    local p = currentPlayer()
    local heat = clamp(math.floor(num(p and p.reconHeat, 0)), 0, 100)
    pcall(REPORT.drawHeat, g, heat)
  else
    g.setFont(inkFont(22))
    outlinedText(g, 'Nothing here yet.', 0, 330, 1280, 'center', 0.95, 0.92, 0.80, 1)
  end
  local mx, my = love.mouse.getPosition()
  local hot = inRect(mx, my, BACK_BTN.x, BACK_BTN.y, BACK_BTN.w, BACK_BTN.h)
  g.setFont(inkFont(24))
  if hot then
    outlinedText(g, 'Back', BACK_BTN.x, BACK_BTN.y + 3, BACK_BTN.w, 'left', 0.98, 0.88, 0.57, 1)
  else
    outlinedText(g, 'Back', BACK_BTN.x, BACK_BTN.y + 3, BACK_BTN.w, 'left', 0.85, 0.85, 0.85, 1)
  end
end

squad.missionComplete = newMission

local function openScreen(name)
  desk.screen = name
  playSound('paperGrab')
end

function deskAction(item)
  log('Table click: ' .. tostring(item.id))
  if item.id == 'map' then
    -- a mission is picked by its red X
    local p = currentPlayer()
    local mx, my = love.mouse.getPosition()
    local m = BOARD.missionAt(p, mx, my)
    if not m then return end
    local why = squad.notReady(p)
    if squad.MEMO.waiting(p) then why = 'There is a memo in your box. Deal with it before going on patrol.' end
    if why then
      desk.notice = why
      playSound('paperSound')
    else
      R.selMission = m
      BOARD.mission(m)
      R.objective = { kind = m.kind, goal = m.goal, name = m.name, seed = m.seed }
      p.reconMission = m.name
      JUNGLE.ensurePlan()
      if m.kind=='deep' then R.plan.hour=6 end
      playSound('mapClick')
      openScreen('deploy')
    end
  elseif item.id == 'calendar' then
    if squad.MEMO.waiting(currentPlayer()) then
      desk.notice = 'There is a memo in your box. Deal with it before the day can end.'
      playSound('paperSound')
      return
    end
    squad.passDay()
    playSound('paperSound')
  elseif item.id == 'memo' then
    if squad.MEMO.waiting(currentPlayer()) then
      openScreen('memo')
    else
      toast('No memos.')
      playSound('paperSound')
    end
  elseif item.id == 'armory' then
    playSound('weaponInspect' .. love.math.random(1, 5))
    openScreen('armory')
  elseif item.id == 'heat' then
    openScreen('heat')
  elseif item.id == 'intel' then
    squad.INTEL.open()
    openScreen('intel')
  elseif item.id == 'career' then
    openScreen('career')
  elseif item.id == 'squad' then
    squad.roster()
    openScreen('squad')
  elseif item.id == 'options' and type(menu_optionsButton) == 'function' then
    menu_optionsButton()
  end
end

end
local DEPLOY, SKILLS, COMBAT_PER_POINT, RANK_ICONS, INK2, FOLDER, squadTex, squadFocus, squadHover, squadPress, typeFont, dayIndex, skillTable, statTable, rankOf, pointsLeft, raiseSkill, alive; do  -- src/campaign/roster.lua
-- ---------------------------------------------------------------------------
-- Squad folder (grey folder on the table)
--
-- A roster of 10 soldiers kept in the profile (player.reconRoster). Click a
-- portrait to take him on the next map (4 go). The right page shows the
-- soldier under the mouse, or the last one clicked.
-- Ranks: one insignia per 10 XP (old Recon flash insignia). Skill points:
-- 1 at 0 XP plus 1 per 10 XP; all skills cap at 5. Combat (+5 combat
-- skill, base 30, per point). The vanilla promotion picker is switched off.
-- Days come from the calendar (player.reconDays, 365 counting down); each
-- day passed heals every soldier 10. Health is not refilled after a map.
-- ---------------------------------------------------------------------------
DEPLOY = 4
SKILLS = { 'Combat', 'Medic', 'Demo', 'Spot', 'Stealth', 'Comms', 'Viet' }
COMBAT_PER_POINT = 5
RANK_ICONS = 6
INK2 = { 0.10, 0.10, 0.08 }
FOLDER = {
  card = { x = 625, y = 46, w = 615, h = 612 },
  close = { x = 1236, y = 6, w = 38, h = 38 },
  cell = { x0 = 18, y0 = 84, dx = 142, dy = 150, w = 116, h = 104 },
}
squadTex = {}
squadFocus, squadHover, squadPress = 1, nil, nil

function typeFont(size)
  return font(size)
end

function squad.days()
  local p = currentPlayer()
  if not p then return 365 end
  p.reconDays = num(p.reconDays, 365)
  return p.reconDays
end

function dayIndex(p)
  p = p or currentPlayer()
  if not p then return 0 end
  return squad.career(p).tours * 365 - num(p.reconDays, 365)
end

function skillTable(dude)
  if type(dude.reconSkills) ~= 'table' then dude.reconSkills = {} end
  for _, name in ipairs(SKILLS) do
    local old = num(dude.reconSkills[name], 0)
    local level = clamp(math.floor(old), 0, 5)
    if name == 'Combat' and old > level then
      dude.skill = num(dude.skill, 30 + old * COMBAT_PER_POINT) - (old - level) * COMBAT_PER_POINT
    end
    dude.reconSkills[name] = level
  end
  return dude.reconSkills
end

function statTable(dude)
  if type(dude.reconStats) ~= 'table' then dude.reconStats = {} end
  for _, k in ipairs({ 'patrols', 'spots', 'comms', 'positions', 'tracks', 'searches', 'intelRecovered' }) do dude.reconStats[k] = num(dude.reconStats[k], 0) end
  return dude.reconStats
end

function rankOf(dude)
  return math.floor(clamp(num(dude.xp, 0), 0, 100) / 10)
end

function pointsLeft(dude)
  local spent = 0
  for _, v in pairs(skillTable(dude)) do spent = spent + v end
  return 1 + rankOf(dude) - spent
end

function raiseSkill(dude, name)
  return pointsLeft(dude) > 0 and squad.grantSkill(dude, name)
end

function squad.grantSkill(dude, name)
  local t = skillTable(dude)
  if not t[name] or t[name] >= 5 then return false end
  t[name] = t[name] + 1
  if name == 'Combat' then dude.skill = num(dude.skill, 30) + COMBAT_PER_POINT end
  return true
end

function alive(dude)
  return num(dude.dead, 0) == 0 and num(dude.health, 100) > 0
end
-- alive and here (not sent away by a memo)
function squad.free(dude) return alive(dude) and not dude.reconAway end

-- a fresh recruit for the roster (nil if the game can't make one)
function squad.newSoldier(p)
  if type(createAlliedSoldier) ~= 'function' then return nil end
  local d = {}
  local ok, err = pcall(createAlliedSoldier, d)
  if not ok then log('Could not create a roster soldier: ' .. tostring(err)) return nil end
  d.faction, d.playerControlled, d.dead = 'allied', 1, 0
  d.reconJoinDay = dayIndex(p)
  statTable(d)
  skillTable(d)
  squad.RIB.apply(p,d)
  return d
end

-- soldiers on the roster: 6 at career rank 1, one more per rank (up to 16)
function squad.slots(p)
  local rank = type(p.reconCareer) == 'table' and num(p.reconCareer.rank, 1) or 1
  return clamp(5 + rank, 6, 16)
end

function squad.roster(p)
  p = p or currentPlayer()
  if not p then return {} end
  if type(p.reconRoster) ~= 'table' then p.reconRoster = {} end
  local all = p.reconRoster
  local n = squad.slots(p)
  while #all < n do
    local d = squad.newSoldier(p)
    if not d then break end
    all[#all + 1] = d
  end
  -- the ones the rank allows (the rest wait in the profile for promotions)
  local r = {}
  for i = 1, math.min(n, #all) do r[i] = all[i] end
  for i = n + 1, #all do all[i].reconSelected = nil end
  local picked = 0
  for _, d in ipairs(r) do if d.reconSelected and squad.free(d) then picked = picked + 1 else d.reconSelected = nil end end
  if picked == 0 then
    for _, d in ipairs(r) do
      if picked < DEPLOY and squad.free(d) then d.reconSelected = true picked = picked + 1 end
    end
  end
  return r
end

-- the soldiers who go on the next map: the selected ones, topped up with
-- other living soldiers if fewer than 4 are selected
function squad.deployment(p)
  local list = {}
  local r = squad.roster(p)
  for _, d in ipairs(r) do if d.reconSelected and squad.free(d) and #list < DEPLOY then list[#list + 1] = d end end
  for _, d in ipairs(r) do
    if #list < DEPLOY and not d.reconSelected and squad.free(d) then list[#list + 1] = d end
  end
  return list
end

-- how many soldiers are picked for the next map (and alive)
function squad.readyCount(p)
  local n = 0
  for _, d in ipairs(squad.roster(p)) do if d.reconSelected and squad.free(d) then n = n + 1 end end
  return n
end

-- why the squad can't go yet (nil when it can)
function squad.notReady(p)
  if p and num(p.reconDays,365)<=0 then return 'Acknowledge your tour orders first.' end
  if not p then return nil end
  local n = squad.readyCount(p)
  if n < DEPLOY then
    return string.format('Select %d soldiers in the squad folder before going on a mission (%d selected).', DEPLOY, n)
  end
  for _, d in ipairs(squad.roster(p)) do
    if d.reconSelected and squad.free(d) and squad.kitCount(d, 'radio') > 0 then return nil end
  end
  return 'At least one soldier going on the mission must carry a radio (squad folder: Equipment).'
end

end
local M; do  -- src/campaign/memos.lua
-- ---------------------------------------------------------------------------
-- Memos (the old Recon flash game's memorandums): sheets of paper in the
-- memo box on the table, one more sheet behind for each memo waiting.
-- While a memo waits, the calendar can't be turned and no patrol can start.
-- Click the box to read the top memo and answer it.
-- Each memo comes from a random officer (rank Second Lieutenant to General,
-- a random name). Merit won or lost on a memo is the rank difference
-- between him and you (when you outrank him: a merit gain memo still gives
-- 1, a merit loss memo takes nothing).
-- Merit (career page): +1 a successful mission, -1 a failed one, and the
-- memos. It decides who gets another tour and keeps his men.
-- ---------------------------------------------------------------------------
squad.MEMO = { MORALE_DAYS = 5, AWAY_DAYS = 7, MORALE_COMPLY = -10, MORALE_CHANCE = 0.10, AWAY_CHANCE = 0.01 }
M = squad.MEMO

M.NAMES = { 'Rambo', 'Fridge', 'Edward', 'Lamb', 'Draper', 'King', 'Whitmer', 'West', 'Moncayo', 'Garcia', 'Davison',
  'Perkins', 'Bennett', 'Tucson', 'Francis', 'Clarke', 'Dwight', 'Walter', 'Harrison', 'Daniels', 'Jefferson', 'Norman',
  'Randall', 'Winters', 'Bannon', 'Lewis', 'Briggs', 'Goldberg', 'Smith', 'Lambert', 'Mores', 'Church', 'White',
  'Perez', 'Halls', 'Turesky', 'Cooper', 'Handley', 'Kellerman', 'Dolesman', 'Halsband', 'Dunbar', 'Lane', 'Lutes',
  'Doyle', 'Hawke', 'Sinclair', 'Johnson', 'Clark', 'Baxter', 'Turner', 'Jackson', 'Woo', 'Terence', 'Willis',
  'Wilson', 'Radjack', 'McCoy', 'Fidler', 'Sanchez', 'Burton', 'Winston', 'Leblanc', 'Ramirez', 'Ryker', 'Adams',
  'Akins', 'Anderson', 'Alvarez', 'Braun', 'Brown', 'Bullock', 'Childers', 'Cook', 'Cutter', 'Connor', 'Collins',
  'Duncan', 'Elliot', 'Ferry', 'Griffin', 'Harmon', 'Hoke', 'Horn', 'Hook', 'Hood', 'Kilbuck', 'Oligny', 'Valiquette',
  'Jacques', 'Spencer' }
M.UNITS = { 'Task Force HQ', 'S3 Operations', 'S2 Intelligence', 'MACV', '5th Special Forces Group',
  '75th Infantry (Ranger)', 'I Field Force', '1st Cavalry Division', 'Bien Hoa Air Base', 'Camp Command' }
M.RANKS = { [1] = 'Cadet', [2] = 'Second Lieutenant', [3] = 'First Lieutenant', [4] = 'Captain', [5] = 'Major',
  [6] = 'Lieutenant Colonel', [7] = 'Colonel', [8] = 'Brigadier General', [9] = 'Major General',
  [10] = 'Lieutenant General', [11] = 'General', [12] = 'General', [13] = 'General' }
function M.rankName(r) return M.RANKS[clamp(math.floor(num(r, 1)), 1, 13)] or 'Officer' end
function M.pick(list) return list[love.math.random(1, #list)] end

function M.sender(minR, maxR)
  local rnd = love.math.random
  return { rank = rnd(minR or 2, maxR or 11), name = string.char(64 + rnd(1, 26)) .. '. ' .. M.pick(M.NAMES),
    unit = M.pick(M.UNITS) }
end
function M.playerRank(p) return squad.career(p).rank end
function M.diff(p, m) return num(m.from.rank, 1) - M.playerRank(p) end
function M.gain(p, m) return math.max(1, M.diff(p, m)) end
function M.loss(p, m) return math.max(0, M.diff(p, m)) end
function M.merit(p) return clamp(math.floor(num(p.reconMerit, 0)), 0, 100) end
function M.addMerit(p, v) p.reconMerit = clamp(M.merit(p) + v, 0, 100) end

-- Save one decision per tour, including a career already at day zero
-- when upgrading. Leave the final report and its rewards available first.
function M.reviewTour(p)
  if not p or num(p.reconDays,365)>0 then return end
  if not p.reconTourDecision then
    local chance=M.merit(p)
    p.reconTourDecision={approved=love.math.random(0,99)<chance, merit=chance}
    squad.SAVE.save('tour decision')
  end
  return p.reconTourDecision
end

function M.acknowledgeTour(p)
  local decision=p.reconTourDecision
  if not decision then return end
  if decision.approved then
    local career=squad.career(p)
    career.tours=career.tours+1
    p.reconDays,p.reconMerit,p.reconTourDecision=365,0,nil
  else
    squad.resetProfile(p)
  end
  desk.screen,desk.notice,desk.tourPress=nil,nil,nil
  squad.SAVE.save('tour orders acknowledged')
  playSound('paperGrab')
end
function M.list(p)
  if type(p.reconMemos) ~= 'table' then p.reconMemos = {} end
  return p.reconMemos
end
function M.waiting(p) return p ~= nil and #M.list(p) > 0 end
function M.add(p, m)
  table.insert(M.list(p), m)
  log('Memo: ' .. tostring(m.kind))
end
function M.signed(n) return n >= 0 and ('+' .. n) or tostring(n) end

end
do  -- src/campaign/memo_texts.lua
-- ---- texts (the flash game's style; several of each) -----------------------
M.TEXT = {}
M.TEXT.firstPatrol = [[Commander, the pilot knows where to put you down. Getting your boys home is up to you. Press R to open the radio and call for support or extraction.

Search bodies, scout the map and spot enemy troops to earn Intel. Spend it in the Intel menu. The more you keep on hand, the better we can brief you on enemy strength and conditions before your next patrol.

Each successful mission earns Merit. At year's end, your Merit is your percentage chance of another tour. With 60 Merit, your odds are 60%.

Complete the mission and its bonus objective to draw a Kill Card for extra benefits or new equipment. As you rise in rank, you'll also unlock more gear and radio support.]]

M.TEXT.welcome = {
  "Welcome to Vietnam. We have assigned a small recon team to your command and a few weapons have been added to your armory. More soldiers, weapons and missions will be made available as you rank up. One word of advice: watch your Merit. The Task Force keeps a record on every commander in country, and only the ones with a clean record get assigned another tour and get to keep their men. Take the time to familiarize yourself with your office, then start planning Ops. The war won't win itself.",
  "Commander, welcome in country. Your team is small and your armory is light, but both will grow as you earn your rank. Better weapons and bigger missions go to the officers who prove themselves. Keep in mind that your Merit follows you everywhere. When your tour is up, the Task Force decides who stays on and who keeps his team based on it. Get settled in and get to work.",
  "Welcome to the 75th, Commander. A handful of Rangers and a few rifles is what we could spare for now; more men, weapons and missions will come your way as you climb the ranks. Do yourself a favor and keep your Merit up. Commanders with a poor record don't get a second tour, and their men get split up across the Task Force. Your office is ready. Start planning Ops.",
}
-- post-mission, merit gain
M.TEXT.bonus = {
  "I was just backbriefed on the details of your latest sortie. I'm impressed by the actions of your Rangers. They did everything that was asked of them and then some. Bravo Zulu, Commander. I'll be sure to put in a good word for you.",
  "Word of your last patrol made it to this morning's brief. Objective met and the extra mile on top of it. That is exactly the kind of work this Task Force needs. Your name was mentioned in very favorable terms.",
  "Outstanding work on your last mission. Clean, professional and above the standard. I have forwarded a letter of appreciation to the Task Force Commander.",
}
M.TEXT.kills = {
  "I was looking at the kill board in the Ops Room this morning and was shocked by the number of enemy your team bagged on its last sortie (%d). Rangers lead the way!!",
  "Good job on the body count. I've gone over the reports of your last mission and your numbers check out: %d enemy KIA. If you want the job done, just give it to the Rangers.",
  "The S2 shop is still counting the enemy dead from your last patrol. %d confirmed. That is a serious dent in Charlie's numbers in that sector. Keep it up.",
}
M.TEXT.recon = {
  "We wanted to let you know that the map data from your Rangers' detailed reporting is impressive (%d%% of the AO). Knowing the ground that well will make upcoming operations a lot easier. Great work.",
  "The map shop has been working overtime on your team's route reports. Trails, streams, clearings, all of it (%d%% of the AO). That kind of ground truth saves lives. Well done.",
  "Your last patrol report has been passed around the planning cell as an example of what a recon report should look like. %d%% of the AO mapped. The area is a lot less of a mystery thanks to your men.",
}
-- post-mission, merit loss
M.TEXT.failure = {
  "We received word of your team's failure at this morning's brief. I personally recommend that you figure out a way to ensure this does not happen again. Unfortunately, I have no option but to inform the Task Force Commander of your shortcomings.",
  "Your last mission was a failure, plain and simple. Lives and resources were put on the line with nothing to show for it. This will be going in your file.",
  "I have read the after action report of your last patrol. The objective was not met. I expect better from a Ranger commander and so does the Task Force Commander, who has been informed.",
}
M.TEXT.casualties = {
  "Most of today's command briefing was about the number of casualties your chalk has taken (%d). I would like to believe it was bad luck, but your reports suggest it has more to do with your command style. The Task Force Commander will be briefed.",
  "%d of your men did not come back from your last patrol. Every commander loses men in this war, but the way you lost yours raises questions about your judgement. This will be noted.",
  "I had to sign %d letters to families back home this morning because of your last patrol. I am not interested in excuses. I am interested in you bringing your men back. Consider this a formal warning.",
}
M.TEXT.support = {
  "As you may already know, resources are limited in this country. I recognize your men work in small teams with limited firepower, but that does not justify the amount of support they used on the last patrol (%d fire missions). I will be sure to point out your overuse to the Task Force Commander.",
  "The Air Force is asking questions about your team. %d support missions for a single recon patrol is not what we call staying quiet. Spectre is not a taxi service. This is going up the chain.",
  "I have the Air Liaison Officer on my back about the number of fire missions your team called in last time (%d). Recon teams are supposed to see without being seen. You will hear about this from higher.",
}
-- morale memos: what happened, then what complying / ignoring means.
-- who = 'squad' or 'soldier' (%s: the soldier's name)
M.MORALE = {
  { who = 'squad', text = "I will be straight to the point. Your troops have the most eccentric haircuts in the entire Task Force. This is the Army, not a rock and roll band.",
    comply = "Tell the Sergeant Major the men will have fresh buzz cuts by tomorrow.",
    ignore = "There's a war going on and grooming standards should be the least of their concerns." },
  { who = 'squad', text = "I understand that your troops spend a lot of time in the field and can drift from Army grooming standards, but this is getting out of hand. I have seen more creative beards and mustaches in your unit than in all my studies of the Napoleonic Wars. Your men will be clean shaven from now on.",
    comply = "The razors come out tonight. Clean shaven, every one of them.",
    ignore = "A beard keeps the mosquitoes off. Let them be." },
  { who = 'squad', text = "It has been brought to my attention that your team is faking contacts on patrol to justify an early extraction. These are serious allegations. I strongly advise you to address the issue with your team and reinforce the core values of the Army Rangers.",
    comply = "Line the men up and give them a dressing-down. Nobody wins, but it gets the naysayers off your back.",
    ignore = "It's a false statement from someone jealous of the freedom of action your unit enjoys." },
  { who = 'squad', text = "It has come to our attention that soldiers are sneaking off base after curfew to mingle with the local population. It goes without saying that if any of your Rangers are involved in this, it will be enough to shut your chalk down on the spot. Consider yourself warned.",
    comply = "Bed checks every night and the curfew enforced to the minute.",
    ignore = "Your men work hard. What they do on their own time is their business." },
  { who = 'squad', text = "It has been reported that your unit is running an unauthorized bar tent. Let me remind you of the camp drinking policy: all personnel, your very special Rangers included, drink at the main mess tent and nowhere else. Correct the situation.",
    comply = "Tear the tent down and send the beer back to the main mess.",
    ignore = "The Rangers' tent stays. It's the only place your men can unwind." },
  { who = 'squad', text = "Rumor has it that some of your men stray outside their mission parameters just to stand on the Ho Chi Minh Trail. Let me be clear: this initiation ritual puts lives and resources at risk for no reason. Put a stop to it immediately.",
    comply = "The tradition ends today. Anyone caught near the trail off mission gets charged.",
    ignore = "It's a Ranger tradition. Your men know the risks." },
  { who = 'squad', text = "I have had complaints from the support troops that your men test fire their weapons early in the morning before their missions. This is neither safe nor necessary. Tell your men to stop waking up the hard-working support troops.",
    comply = "No more test firing in camp. Weapons get checked at the range or not at all.",
    ignore = "A weapon that hasn't been test fired is a weapon you can't trust. They keep doing it." },
  { who = 'squad', text = "Your men have been reported to be keeping a wild animal inside their barracks. Besides the obvious risk of disease, it is against policy to keep a private zoo. Get rid of it.",
    comply = "The monkey goes back to the jungle. Orders are orders.",
    ignore = "That monkey is the team mascot and nobody is touching him." },
  { who = 'squad', text = "It appears your men celebrated a little too hard last night. According to the duty report, drunk troops from your barracks fired a para flare around midnight and lit up the whole camp for every VC gunner in the province. If we take rockets this week, it is on you. Fix your discipline issues.",
    comply = "Confined to barracks and no alcohol for the week.",
    ignore = "They just came back from a rough patrol. Let it slide this once." },
  { who = 'squad', text = "Today your men chewed out a supply clerk who was only following the previous CO's instructions. The policy stands: NCOs get one soda and two beers a day, officers four of each. Please educate your men on the rank structure.",
    comply = "Have the men apologize to the supply clerk and stick to the ration.",
    ignore = "Two beers a day after what your men go through is a joke. You back them up." },
  { who = 'soldier', text = "It has come to our attention that %s was being extremely disrespectful to an officer earlier today at the helipad. I strongly recommend that you get a grip on your men's behavior before we move forward with formal charges of insubordination.",
    comply = "Dress him down in front of the officer and put him on extra duty.",
    ignore = "Knowing your man, the officer probably had it coming." },
  { who = 'soldier', text = "The MPs escorted one of your men to the Duty Officer this morning. According to the report, %s started a fight while drinking at the mess. I suggest you start showing some leadership and deal with this.",
    comply = "Extra duties and no pass for him until further notice.",
    ignore = "Rangers fight. Better at the mess than in the field." },
  { who = 'soldier', text = "The MPs report that they found %s passed out in the ditch behind the shacks this morning, drunk out of his skull and lying in his own vomit. I expected better from your unit. Control your men.",
    comply = "Have him clean the latrines for the week and sober up.",
    ignore = "Everyone needs to let off steam once in a while." },
  { who = 'soldier', text = "Sir, %s was brought back this morning from one of the less reputable establishments in the local village. He showed no intention of sobering up or returning to duty. This conduct is unacceptable and will not go unpunished. I'll leave the matter to you.",
    comply = "He's confined to camp and loses his next R&R.",
    ignore = "He came back, didn't he? Nothing to see here." },
  { who = 'soldier', text = "This memo is to report an incident at the range today. %s had a negligent discharge while clearing his weapon. He was clearly fatigued and unfocused. I suggest you deal with this before someone gets killed.",
    comply = "Formal reprimand and remedial weapon handling drills.",
    ignore = "The man is exhausted, not careless. You'll handle it your own way." },
  { who = 'soldier', text = "We found a service weapon at the helipad today. We ran the serial and it belongs to %s. Incidents like this make you and the Rangers look very bad. When we returned it, your Ranger looked like he hadn't slept in a month.",
    comply = "Charge him for the lost weapon. He'll remember it next time.",
    ignore = "Thank the MPs for finding it and leave the man alone." },
}
-- sent away: other assignments, leave, training (skill)
M.AWAY = {
  { kind = 'duty', text = "The supply depot needs help from every section for a base-wide inventory. %s has been attached to us for a week. No one is too special for supply work.",
    back = "%s is back from the supply depot. The inventory is done and we thank you for the loan." },
  { kind = 'duty', text = "The Saigon post office needs extra hands to get through the monthly mail backlog. %s has been tasked to help them for the next week.",
    back = "%s is back from the post office in Saigon. The mail should flow again." },
  { kind = 'duty', text = "The rainy season has hit the nearby villages hard and many homes were damaged. We are running a program to help the locals rebuild. %s will be under our command for a week, clearing debris.",
    back = "%s is back from the village relief program. The locals were grateful." },
  { kind = 'duty', text = "The Recondo School is short on instructors for its next serial. %s has been picked to help teach it for a week. We know it costs your team a man, but those students are the next generation of recon men.",
    back = "%s is back from instructing at the Recondo School. The students learned a thing or two." },
  { kind = 'leave', text = "This is to inform you that %s is going on R&R in a local village for a week. Hopefully this will give him the rest he needs to carry on with operations.",
    back = "This is to inform you that %s is back from his R&R in a local village. Hopefully he is rested enough to carry on with operations." },
  { kind = 'leave', text = "%s has been granted a week of R&R in Saigon. Effective immediately.",
    back = "This is to inform you that %s is back from his R&R in Saigon. He had better start acting like he has his act together." },
  { kind = 'leave', text = "%s is flying back stateside for a week on compassionate leave. A family matter. The Red Cross will bring him back to you.",
    back = "This is to inform you that %s is back from stateside. Let's make sure this man puts his remaining time in theater to good use, shall we?" },
  { kind = 'train', skill = 'Combat', text = "A last-minute spot opened on next week's combat training course at Khe Sanh. %s has been loaded on it.",
    back = "Sir, %s represented your company with honor and passed the combat training course. It is always a pleasure to deal with professional soldiers such as your Rangers." },
  { kind = 'train', skill = 'Medic', text = "To improve our survivability, the Task Force Commander requested spots on the upcoming combat medical course in Saigon. %s will be attending.",
    back = "This memo is to inform you that %s has completed the combat medical course. I must say we were impressed by the medical knowledge he had already acquired during his Ranger training." },
  { kind = 'train', skill = 'Demo', text = "The in-theater Combat Engineer Course starts its demolition phase next week. The school's CO granted us a spot, and %s is the man going.",
    back = "%s has passed the demolition course. May the training serve your team well and help keep them alive." },
  { kind = 'train', skill = 'Spot', text = "Marine Recon and the LRRPs are running an exchange program. %s has been selected for a week of training in advanced scouting techniques. Lucky guy!",
    back = "Not bad for an Army guy. %s has passed the scouting phase of the Marine Recon course. Looking forward to collaborating with your company again in the future. Semper Fi." },
  { kind = 'train', skill = 'Stealth', text = "The in-theater sniper course is starting its infiltration phase. We have secured a spot for one of your Rangers, and %s has been nominated.",
    back = "%s has passed the infiltration phase of the sniper course. We are satisfied with your Ranger's abilities and hope his new skill set makes him a force multiplier." },
  { kind = 'train', skill = 'Comms', text = "The Forward Air Control course is running at Bien Hoa Air Base. A spot came up for one of your men, and %s is on it. A great opportunity to sharpen his radio procedure and his control of air assets.",
    back = "%s has passed the Forward Air Control course and can now direct air strikes and artillery over the radio. Good luck." },
  { kind = 'train', skill = 'Viet', text = "Looks like the weirdos from Psy Ops are running a familiarization course in Nha Trang. %s has been sent to attend.",
    back = "This is to inform you that %s has met the standard on his Psy Ops training and will hopefully be an asset in dealing with the local population. Good job." },
}

end
do  -- src/campaign/memo_rules.lua
-- ---- making memos ------------------------------------------------------------
function M.ack(name, desc) return { { name = name or 'Ack', desc = desc or 'Acknowledge the memo.', effect = 'none' } } end

function M.welcome(p)
  local m = { kind = 'welcome', from = M.sender(6, 8), subject = 'Welcome to Vietnam', text = M.pick(M.TEXT.welcome) }
  m.from.unit = 'Task Force HQ'
  m.options = M.ack('Ack', 'Acknowledge the welcome and get to work.')
  return m
end

-- a merit memo: sign = 1 (gain) or -1 (loss); fmt values in ...
function M.meritMemo(p, kind, sign, subject, ...)
  local m = { kind = kind, from = M.sender(), subject = subject }
  local t = M.pick(M.TEXT[kind])
  m.text = select('#', ...) > 0 and string.format(t, ...) or t
  local v = sign > 0 and M.gain(p, m) or -M.loss(p, m)
  m.merit = v
  local why
  if sign > 0 then
    why = M.diff(p, m) > 0 and string.format('%s merit: a word from a %s carries weight.', M.signed(v), M.rankName(m.from.rank))
      or string.format('%s merit: you outrank him, but a good word is a good word.', M.signed(v))
  else
    why = v < 0 and string.format('%s merit: a %s reporting you up the chain hurts.', M.signed(v), M.rankName(m.from.rank))
      or 'No merit lost: you outrank him, his complaint goes nowhere.'
  end
  m.options = { { name = 'Ack', desc = why, effect = 'merit', value = v } }
  return m
end

-- after a mission (info: success, bonusMet, kills, coverage, lost, support)
function M.afterMission(p, info)
  local rnd = love.math.random
  if info.success and info.bonusMet and rnd() < 0.10 then
    M.add(p, M.meritMemo(p, 'bonus', 1, 'Commendation'))
  end
  if info.kills > 0 and rnd() < info.kills / 1000 then
    M.add(p, M.meritMemo(p, 'kills', 1, 'Enemy casualties', info.kills))
  end
  if info.coverage > 0 and rnd() < info.coverage / 100 then
    M.add(p, M.meritMemo(p, 'recon', 1, 'Recon commendation', info.coverage))
  end
  if not info.success and rnd() < 0.10 then
    M.add(p, M.meritMemo(p, 'failure', -1, 'Mission failure'))
  end
  if info.lost > 0 and rnd() < 0.10 * info.lost then
    M.add(p, M.meritMemo(p, 'casualties', -1, 'Friendly casualties', info.lost))
  end
  if info.support > 0 and rnd() < 0.01 * info.support then
    M.add(p, M.meritMemo(p, 'support', -1, 'Use of fire support', info.support))
  end
end

-- a promotion: +5 merit, and what the new rank brings
M.TEXT.promotion = {
  "Congratulations, Commander. The promotion board has reviewed your record and you are hereby promoted to the rank of %s, effective immediately. Your conduct in the field has not gone unnoticed. %s Keep up the good work.",
  "It is my pleasure to inform you that you have been promoted to %s. Rangers lead the way, and so do their officers. %s Wear the new rank with pride.",
  "Well done. Your name was on the list at this morning's brief: you are now a %s. With the new rank comes more responsibility, and more tools to do the job. %s",
}
function M.unlocksText(rank)
  local parts, guns = {}, {}
  for _, w in ipairs(squad.weaponsAt(rank)) do guns[#guns + 1] = 'the ' .. w.name end
  for _, w in ipairs(squad.pistolsAt(rank)) do guns[#guns + 1] = 'the ' .. w.name .. ' pistol' end
  if #guns > 0 then
    local g = guns[1]
    for i = 2, #guns do g = g .. (i == #guns and ' and ' or ', ') .. guns[i] end
    parts[1] = g .. ' in your armory'
  end
  if rank==4 then parts[#parts+1]='secondary LZ extraction by smoke on the Hueys channel' end
  local before, after = clamp(5 + rank - 1, 6, 16), clamp(5 + rank, 6, 16)
  if after > before then parts[#parts + 1] = 'one more soldier on your roster' end
  if rank <= BOARD.MAX then parts[#parts + 1] = 'one more mission on the operations map' end
  if #parts == 0 then return 'There is nothing more we can give you at this rank but our trust.' end
  local list = parts[1]
  for i = 2, #parts do list = list .. (i == #parts and ' and ' or ', ') .. parts[i] end
  return 'The rank comes with ' .. list .. '.'
end
function M.promotion(p, rank)
  local m = { kind = 'promotion', from = M.sender(math.min(11, rank + 1), 11), subject = 'Promotion',
    text = string.format(M.pick(M.TEXT.promotion), M.rankName(rank), M.unlocksText(rank)) }
  m.options = { { name = 'Ack', desc = '+5 merit for the promotion.', effect = 'merit', value = 5 } }
  return m
end

-- a soldier the memo can be about (alive, not away); nil when none
function M.someone(p)
  local list = {}
  for _, d in ipairs(squad.roster(p)) do
    if alive(d) and not d.reconAway then list[#list + 1] = d end
  end
  if #list == 0 then return nil end
  return list[love.math.random(1, #list)]
end

function M.moraleMemo(p)
  local e = M.pick(M.MORALE)
  local d
  if e.who == 'soldier' then
    d = M.someone(p)
    if not d then return nil end
  end
  local m = { kind = 'morale', from = M.sender(), subject = 'Discipline', who = e.who,
    target = d and M.key(d) or nil, targetName = d and tostring(d.name) or nil }
  m.text = d and string.format(e.text, tostring(d.name)) or e.text
  local diff = M.diff(p, m)
  local whom = d and tostring(d.name) or 'the squad'
  local up = diff > 0 and diff * 2 or 2
  local lose = diff > 0 and diff or 1
  m.options = {
    { name = 'Comply', desc = string.format('%s (%d morale for %s, %d days.)', e.comply, M.MORALE_COMPLY, whom, M.MORALE_DAYS),
      effect = 'morale', value = M.MORALE_COMPLY },
    { name = 'Ignore', desc = string.format('%s (+%d morale for %s, %d days, for standing up for them; -%d merit%s.)',
        e.ignore, up, whom, M.MORALE_DAYS, lose,
        diff > 0 and (' for defying a ' .. M.rankName(m.from.rank)) or ', he is junior to you but word gets around'),
      effect = 'defy', value = up, merit = -lose },
  }
  return m
end

function M.awayMemo(p)
  local d = M.someone(p)
  if not d then return nil end
  local e = M.pick(M.AWAY)
  if e.skill and skillTable(d)[e.skill] >= 5 then return nil end
  local m = { kind = 'away', from = M.sender(), target = M.key(d), targetName = tostring(d.name),
    subject = e.kind == 'train' and 'Course nomination' or (e.kind == 'leave' and 'Leave' or 'Tasking'),
    text = string.format(e.text, tostring(d.name)), back = string.format(e.back, tostring(d.name)), skill = e.skill }
  local what = e.skill and string.format(' and comes back with +1 %s', e.skill) or ''
  m.options = { { name = 'Ack', desc = string.format('%s is away for %d days%s.', tostring(d.name), M.AWAY_DAYS, what),
    effect = 'away' } }
  return m
end

-- ---- effects -----------------------------------------------------------------
-- a soldier's own key (kept on him) so a memo finds him again
function M.key(d)
  if type(d.reconMemoKey) ~= 'string' then
    d.reconMemoKey = string.format('%d-%d', love.math.random(1, 999999), love.math.random(1, 999999))
  end
  return d.reconMemoKey
end
function M.find(p, key)
  for _, d in ipairs(squad.roster(p)) do
    if d.reconMemoKey == key then return d end
  end
  return nil
end
function M.addMorale(d, v)
  if type(d.reconMoraleMods) ~= 'table' then d.reconMoraleMods = {} end
  table.insert(d.reconMoraleMods, { v = v, days = M.MORALE_DAYS })
end
function M.moraleOf(d)
  local v, days = 0, 0
  for _, x in ipairs(type(d.reconMoraleMods) == 'table' and d.reconMoraleMods or {}) do
    v = v + num(x.v, 0)
    days = math.max(days, num(x.days, 0))
  end
  return v, days
end
function M.moraleTargets(p, m)
  if m.who == 'soldier' then
    local d = M.find(p, m.target)
    return d and { d } or {}
  end
  local list = {}
  for _, d in ipairs(squad.roster(p)) do if alive(d) then list[#list + 1] = d end end
  return list
end

function M.apply(p, m, o)
  if o.effect == 'merit' then
    M.addMerit(p, num(o.value, 0))
  elseif o.effect == 'morale' then
    for _, d in ipairs(M.moraleTargets(p, m)) do M.addMorale(d, num(o.value, 0)) end
  elseif o.effect == 'defy' then
    for _, d in ipairs(M.moraleTargets(p, m)) do M.addMorale(d, num(o.value, 0)) end
    M.addMerit(p, num(o.merit, 0))
  elseif o.effect == 'away' then
    local d = M.find(p, m.target)
    if d then
      d.reconAway = { days = M.AWAY_DAYS, skill = m.skill, back = m.back }
      d.reconSelected = nil
    end
  end
end

-- ---- the calendar --------------------------------------------------------------
function M.passDay(p)
  -- away soldiers count down; back: a memo (training: +1 to the skill)
  for _, d in ipairs(squad.roster(p)) do
    local a = d.reconAway
    if type(a) == 'table' then
      a.days = num(a.days, 0) - 1
      if a.days <= 0 then
        d.reconAway = nil
        local trained = a.skill and alive(d) and squad.grantSkill(d, a.skill)
        if a.back then
          local m = { kind = 'back', from = M.sender(), subject = a.skill and 'Course results' or 'Return to unit', text = a.back }
          m.options = M.ack('Ack', trained and string.format('%s: +1 %s.', tostring(d.name), a.skill)
            or string.format('%s is available again.', tostring(d.name)))
          M.add(p, m)
        end
      end
    end
    -- morale effects wear off
    local mods = d.reconMoraleMods
    if type(mods) == 'table' then
      for i = #mods, 1, -1 do
        mods[i].days = num(mods[i].days, 0) - 1
        if mods[i].days <= 0 then table.remove(mods, i) end
      end
    end
  end
  local rnd = love.math.random
  if rnd() < .05 then squad.STRAT.memo(p) end
  if rnd() < M.AWAY_CHANCE then
    local m = M.awayMemo(p)
    if m then M.add(p, m) end
  end
  if rnd() < M.MORALE_CHANCE then
    local m = M.moraleMemo(p)
    if m then M.add(p, m) end
  end
end

function M.firstPatrol()
  local from = M.sender(4, 5)
  from.unit = 'S3 Operations'
  return { kind = 'firstPatrol', from = from, subject = 'Before your first patrol',
    text = M.TEXT.firstPatrol, options = M.ack('Ack', 'Brief the team before boarding.') }
end

-- Initialize once. Older commanders can still have an implicit 50 Intel.
function M.check(p)
  if not p or p.reconMemoInit then return end
  if squad.career(p).patrols == 0 then
    if p.reconIntel == nil then p.reconIntel = 0 end
    M.add(p, M.welcome(p))
    M.add(p, M.firstPatrol())
  end
  p.reconMemoInit = true
end

end
do  -- src/ui/memo_box.lua
-- ---- on the table: sheets in the memo box -----------------------------------------
function M.drawBox(g, item, p)
  local n = math.min(#M.list(p), 4)
  if n == 0 then return end
  local s = item.s
  g.push()
  g.translate(item.x, item.y)
  g.rotate(math.rad(item.r or 0))
  for i = n, 1, -1 do
    local ox, oy = (i - 1) * 1.2 * s, -(i - 1) * 1.0 * s
    local px, py = -7 * s + ox, -9.5 * s + oy
    local w, h = 14 * s, 18 * s
    g.setColor(0, 0, 0, 0.25)
    g.rectangle('fill', px + s * 0.5, py + s * 0.5, w, h)
    local shade = i == 1 and 0.93 or (0.86 - i * 0.02)
    g.setColor(shade, shade * 0.98, shade * 0.90, 1)
    g.rectangle('fill', px, py, w, h)
    if i == 1 then
      g.setColor(0.25, 0.24, 0.22, 1)
      g.rectangle('fill', px + 2 * s, py + 2 * s, 7 * s, s)       -- MEMORANDUM
      for r = 0, 4 do
        local lw = (r % 2 == 0) and 10 or 8
        g.setColor(0.45, 0.44, 0.40, 1)
        g.rectangle('fill', px + 2 * s, py + (5 + r * 2.4) * s, lw * s, s * 0.8)
      end
      g.setColor(0.70, 0.10, 0.08, 1)
      g.rectangle('fill', px + 9 * s, py + 15 * s, 3 * s, s)       -- a signature
    end
  end
  g.pop()
end

-- ---- reading a memo ----------------------------------------------------------------
-- An army memorandum, typed: letterhead (Department of the Army, MACV,
-- Studies and Observations Group), a round ink seal, a red RESTRICTED stamp,
-- the memo typed out, the replies as [ ] boxes. Pick a reply, sign on the
-- line with the mouse (any scribble will do), then SUBMIT.
-- Typewriter fonts: assets/sprites/reconTypeS / M / L (bitmap fonts made
-- from Courier 10 Pitch, uneven ink; white, tinted when drawn).
M.SHEET = { x = 300, y = 30, w = 680, h = 660 }
M.INK = { 0.12, 0.12, 0.13 }
M.SEAL_INK = { 0.16, 0.21, 0.40 }
M.STAMP_INK = { 0.68, 0.16, 0.13 }
M.SIG_INK = { 0.12, 0.18, 0.52 }
M.GLYPHS = ' !"#$%&\'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~'
M.fonts = {}
function M.font(size)
  if M.fonts[size] ~= nil then return M.fonts[size] or typeFont(size == 'S' and 13 or size == 'M' and 18 or 26) end
  M.fonts[size] = false
  local img = rawget(_G, 'reconType' .. size)
  if type(img) == 'userdata' then
    local ok, fnt = pcall(function()
      local w, h = img:getDimensions()
      local cv = love.graphics.newCanvas(w, h)
      love.graphics.push('all')
      love.graphics.setCanvas(cv)
      love.graphics.clear(0, 0, 0, 0)
      love.graphics.origin()
      love.graphics.setBlendMode('replace')
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(img, 0, 0)
      love.graphics.pop()
      local f = love.graphics.newImageFont(cv:newImageData(), M.GLYPHS)
      cv:release()
      f:setFilter('nearest', 'nearest')
      return f
    end)
    if ok and fnt then M.fonts[size] = fnt else log('Memo font ' .. size .. ': ' .. tostring(fnt)) end
  end
  return M.fonts[size] or typeFont(size == 'S' and 13 or size == 'M' and 18 or 26)
end

-- the open memo's reply, signature and layout
M.ui = { memo = nil, choice = nil, strokes = {}, drawing = false, warn = 0 }
function M.layout(m)
  local S = M.SHEET
  local n = #(m.options or {})
  local L = { x0 = S.x + 40, w = S.w - 80 }
  L.sigY = S.y + S.h - 56                               -- the signature line
  L.sig = { S.x + 40, L.sigY - 46, 330, 52 }
  L.submit = { S.x + S.w - 190, S.y + S.h - 84, 150, 40 }
  L.clear = { S.x + 380, L.sigY - 22, 70, 22 }
  -- replies: the [ ] NAME column as wide as the widest name; each reply's
  -- note wrapped in the rest of the line (or under the name if the name is
  -- too long), each row as tall as its text, stacked above the signature
  local fM, fS = M.font('M'), M.font('S')
  local nameW = 0
  for _, o in ipairs(m.options or {}) do
    nameW = math.max(nameW, fM:getWidth('[X] ' .. tostring(o.name):upper()))
  end
  nameW = nameW + 16
  local under = nameW > L.w * 0.45
  local descX = under and 34 or nameW
  local descW = L.w - descX
  local rows, total = {}, 0
  for i, o in ipairs(m.options or {}) do
    local _, lines = fS:getWrap(o.desc or '', descW)
    local dh = #lines * fS:getHeight()
    local h = under and (fM:getHeight() + dh + 4) or math.max(fM:getHeight(), dh + 4)
    rows[i] = { h = h + 6, dx = descX, dy = under and fM:getHeight() or 4, dw = descW }
    total = total + h + 6
  end
  L.optTop = L.sigY - 66 - total
  L.opts = {}
  local y = L.optTop
  for i = 1, n do
    local r = rows[i]
    L.opts[i] = { S.x + 40, y, S.w - 80, r.h - 4, dx = r.dx, dy = r.dy, dw = r.dw }
    y = y + r.h
  end
  return L
end

function M.drawSeal(g, cx, cy, R)
  local ink = M.SEAL_INK
  g.setColor(ink[1], ink[2], ink[3], 0.9)
  g.setLineWidth(3)
  g.circle('line', cx, cy, R)
  g.setLineWidth(2)
  g.circle('line', cx, cy, R - 10)
  g.setLineWidth(1)
  local pts = {}
  for k = 0, 9 do
    local r, a = (k % 2 == 0) and 15 or 6, -math.pi / 2 + k * math.pi / 5
    pts[#pts + 1] = cx + r * math.cos(a)
    pts[#pts + 1] = cy + r * math.sin(a)
  end
  local ok, tris = pcall(love.math.triangulate, pts)
  if ok then for _, t in ipairs(tris) do g.polygon('fill', t) end end
  local f = M.font('S')
  g.setFont(f)
  local text = '* MACV * STUDIES AND OBSERVATIONS GROUP '
  for i = 1, #text do
    local ch = text:sub(i, i)
    local a = -math.pi / 2 + (i - 1) * 2 * math.pi / #text
    g.print(ch, cx + (R - 5) * math.cos(a), cy + (R - 5) * math.sin(a), a + math.pi / 2,
      1, 1, f:getWidth(ch) / 2, f:getHeight() / 2)
  end
end

function M.drawStamp(g, cx, cy, text, rot, color)
  local f = M.font('M')
  local w, h = f:getWidth(text) + 20, f:getHeight() + 6
  local ink = color or M.STAMP_INK
  g.push()
  g.translate(cx, cy)
  g.rotate(rot)
  g.setColor(ink[1], ink[2], ink[3], 0.75)
  g.setLineWidth(3)
  g.rectangle('line', -w / 2, -h / 2, w, h)
  g.setLineWidth(1)
  g.setFont(f)
  g.print(text, -w / 2 + 10, -h / 2 + 4)
  g.pop()
end

function M.typed(g, size, text, x, y, ink)
  ink = ink or M.INK
  g.setColor(ink[1], ink[2], ink[3], 1)
  g.setFont(M.font(size))
  g.print(text, x, y)
end

local approval = {
  'Congratulations on a fine tour of duty. I have',
  'approved your request to remain in command for',
  'another year.', '',
  'Your record of successful missions speaks well of',
  'the men you lead. The discipline and sound judgment',
  'they have shown under pressure speak well of you.', '',
  'You have earned my confidence. Please convey my',
  'personal thanks to every Ranger in your command.'
}
local denial = {
  'After reviewing your record, I have denied your',
  'request for another tour in Vietnam.', '',
  'Your Rangers have served with courage. Too many',
  'missions, however, have ended short of their',
  'objectives. As their commander, you bear',
  'responsibility for that record.', '',
  'I expect stronger leadership from an officer in',
  'this command. Report to Saigon for reassignment.'
}

function M.tourHit(x,y) return inRect(x,y,336,624,608,43) end

local function tourBody(g,c,approved,mx,my)
  M.typed(g,'M',M.rankName(c.rank)..',',340,280)
  local y=312
  for _,line in ipairs(approved and approval or denial) do
    if line=='' then y=y+9 else M.typed(g,'M',line,340,y) y=y+23 end
  end
  M.drawStamp(g,420,560,approved and 'APPROVED' or 'DENIED',-.105,approved and {.13,.34,.23} or nil)
  -- Handwritten R. E. Hart in the same blue ink as the memo signature.
  g.setColor(.12,.18,.52,1)
  g.setLineWidth(2)
  g.line(688,529,695,524,701,523,704,525,703,529,693,534,704,542)
  g.line(697,524,688,542)
  g.line(711,541,713,539)
  g.line(746,523,732,524,722,542,738,540)
  g.line(726,534,738,532)
  g.line(746,541,748,539)
  g.line(772,522,760,543)
  g.line(790,520,777,542,782,540)
  g.line(759,535,786,531)
  g.line(798,534,795,531,790,533,786,539,788,542,799,532,795,541,802,538,808,531,803,541,812,532,817,533)
  g.line(829,522,817,540,819,542,834,536)
  g.line(814,531,839,529)
  g.setLineWidth(1)
  M.typed(g,'S','ROBERT E. HART',685,560)
  M.typed(g,'S','Lieutenant General, U.S. Army',685,578)
  g.setColor(.12,.12,.13,.8)
  g.line(340,611,940,611)
  if M.tourHit(mx,my) then
    g.setColor(.86,.82,.68,.65)
    g.rectangle('fill',336,624,608,43)
  end
  M.typed(g,'M','[ ] ACKNOWLEDGE',340,633)
  local note=approved and string.format('Begin Tour %02d with 365 days and 0 Merit.',c.tours+1)
    or 'End this career and reset the Recon profile.'
  M.typed(g,'S',note,552,638,not approved and M.STAMP_INK or nil)
end

function M.draw(g, p, tour)
  drawWood(g, 720)
  local m = tour and p.reconTourDecision or M.list(p)[1]
  if not m then return end
  local U = M.ui
  if U.memo ~= m then U.memo, U.choice, U.strokes, U.drawing = m, nil, {}, false end
  local S = M.SHEET
  local L = M.layout(m)
  local mx, my = love.mouse.getPosition()
  -- the sheet
  g.setColor(0, 0, 0, 0.35)
  g.rectangle('fill', S.x + 10, S.y + 10, S.w, S.h)
  g.setColor(0.925, 0.900, 0.815, 1)
  g.rectangle('fill', S.x, S.y, S.w, S.h)
  M.paper = M.paper or {}
  if #M.paper == 0 then
    local rng = love.math.newRandomGenerator(1965)
    for _ = 1, 900 do M.paper[#M.paper + 1] = { rng:random(0, S.w - 2), rng:random(0, S.h - 2), rng:random() } end
  end
  for _, sp in ipairs(M.paper) do
    g.setColor(0.80 + sp[3] * 0.09, 0.78 + sp[3] * 0.08, 0.68 + sp[3] * 0.06, 1)
    g.rectangle('fill', S.x + sp[1], S.y + sp[2], 2, 2)
  end
  local ink = M.INK
  -- letterhead
  local function centred(size, text, y)
    local f = M.font(size)
    M.typed(g, size, text, math.floor(S.x + (S.w - f:getWidth(text)) / 2), y)
  end
  centred('L', 'DEPARTMENT OF THE ARMY', S.y + 18)
  centred('S', 'HEADQUARTERS, MILITARY ASSISTANCE COMMAND, VIETNAM', S.y + 54)
  centred('S', 'STUDIES AND OBSERVATIONS GROUP', S.y + 72)
  centred('S', 'APO SAN FRANCISCO 96222', S.y + 90)
  M.drawSeal(g, S.x + 78, S.y + 66, 46)
  M.drawStamp(g, S.x + S.w - 82, S.y + 104, 'RESTRICTED', -0.18)
  g.setColor(ink[1], ink[2], ink[3], 0.8)
  g.line(S.x + 40, S.y + 126, S.x + S.w - 40, S.y + 126)
  M.typed(g, 'S', 'MACSOG-OPS', L.x0, S.y + 132)
  local c = squad.career(p)
  local day = tour and string.format('TOUR %02d  /  DAY 365',c.tours) or 'DAY '..(366-squad.days())
  M.typed(g, 'S', day, S.x + S.w - 40 - M.font('S'):getWidth(day), S.y + 132)
  -- to / from / subject
  local y = S.y + 160
  local rows = {
    { 'TO:', string.format('%s %s, RECON TEAM', M.rankName(c.rank), tostring(c.name)) },
    { 'FROM:', tour and 'LTG R. E. HART, DEPUTY COMMANDER, MACV' or string.format('%s %s, %s', M.rankName(m.from.rank), tostring(m.from.name), tostring(m.from.unit)) },
    { 'SUBJECT:', tour and ('EXTENSION OF TOUR '..(m.approved and 'APPROVED' or 'DENIED')) or tostring(m.subject or '') },
  }
  for _, r in ipairs(rows) do
    M.typed(g, 'M', r[1], L.x0, y)
    -- a long line is typed smaller, then squeezed, so it stays on the sheet
    local text, room = r[2]:upper(), L.w - 110
    local size = M.font('M'):getWidth(text) <= room and 'M' or 'S'
    local f = M.font(size)
    local sx = math.min(1, room / math.max(1, f:getWidth(text)))
    g.setColor(ink[1], ink[2], ink[3], 1)
    g.setFont(f)
    g.print(text, L.x0 + 110, y + (size == 'S' and 4 or 0), 0, sx, 1)
    y = y + 26
  end
  if tour then return tourBody(g,c,m.approved,mx,my) end
  y = y + 10
  -- the memo (smaller type if it would run into the replies)
  local body = tostring(m.text)
  local size = 'M'
  local _, lines = M.font('M'):getWrap(body, L.w)
  if y + #lines * M.font('M'):getHeight() > L.optTop - 8 then size = 'S' end
  g.setColor(ink[1], ink[2], ink[3], 1)
  g.setFont(M.font(size))
  g.printf(body, L.x0, y, L.w, 'left')
  -- replies
  for i, o in ipairs(m.options or {}) do
    local r = L.opts[i]
    local hot = inRect(mx, my, r[1], r[2], r[3], r[4])
    if hot then
      g.setColor(0.86, 0.82, 0.68, 0.6)
      g.rectangle('fill', r[1] - 4, r[2] - 2, r[3] + 8, r[4] + 2)
    end
    M.typed(g, 'M', (U.choice == i and '[X] ' or '[ ] ') .. tostring(o.name):upper(), r[1], r[2] + 2)
    g.setColor(ink[1], ink[2], ink[3], 1)
    g.setFont(M.font('S'))
    g.printf(o.desc or '', r[1] + r.dx, r[2] + r.dy, r.dw, 'left')
  end
  -- signature: the line, the name typed under it, the scribble
  local sg = L.sig
  if love.mouse.isDown(1) and (U.drawing or inRect(mx, my, sg[1], sg[2], sg[3], sg[4])) then
    local cx, cy = clamp(mx, sg[1], sg[1] + sg[3]), clamp(my, sg[2], sg[2] + sg[4])
    if not U.drawing then
      U.drawing = true
      U.strokes[#U.strokes + 1] = { cx, cy }
    else
      local st = U.strokes[#U.strokes]
      local lx, ly = st[#st - 1], st[#st]
      if (cx - lx) ^ 2 + (cy - ly) ^ 2 >= 4 then st[#st + 1] = cx st[#st + 1] = cy end
    end
  elseif not love.mouse.isDown(1) then
    U.drawing = false
  end
  g.setColor(ink[1], ink[2], ink[3], 1)
  g.setLineWidth(2)
  g.line(sg[1], L.sigY, sg[1] + sg[3], L.sigY)
  g.setLineWidth(1)
  M.typed(g, 'S', string.format('%s %s, RECON TEAM', M.rankName(c.rank), tostring(c.name)):upper(), sg[1], L.sigY + 6)
  local signed = false
  g.setColor(M.SIG_INK[1], M.SIG_INK[2], M.SIG_INK[3], 1)
  g.setLineWidth(2)
  g.setLineJoin('none')
  for _, st in ipairs(U.strokes) do
    if #st >= 4 then g.line(st) signed = true elseif #st == 2 then g.circle('fill', st[1], st[2], 1.2) signed = true end
  end
  g.setLineWidth(1)
  g.setLineJoin('miter')
  if not signed then
    local warn = U.warn > love.timer.getTime()
    M.typed(g, 'S', 'SIGN HERE', sg[1] + sg[3] + 10, L.sigY - 20, warn and M.STAMP_INK or { 0.45, 0.20, 0.18 })
  else
    local cl = L.clear
    M.typed(g, 'S', 'CLEAR', cl[1] + 10, cl[2] + 2, inRect(mx, my, cl[1], cl[2], cl[3], cl[4]) and M.STAMP_INK or { 0.40, 0.38, 0.33 })
  end
  -- submit
  local b = L.submit
  local ready = U.choice ~= nil and signed
  local hotB = inRect(mx, my, b[1], b[2], b[3], b[4])
  g.setColor(ink[1], ink[2], ink[3], ready and 1 or 0.35)
  g.setLineWidth(2)
  g.rectangle('line', b[1], b[2], b[3], b[4])
  g.setLineWidth(1)
  if ready and hotB then
    g.setColor(0.86, 0.82, 0.68, 0.7)
    g.rectangle('fill', b[1] + 2, b[2] + 2, b[3] - 4, b[4] - 4)
  end
  local fL = M.font('L')
  g.setColor(ink[1], ink[2], ink[3], ready and 1 or 0.35)
  g.setFont(fL)
  g.print('SUBMIT', math.floor(b[1] + (b[3] - fL:getWidth('SUBMIT')) / 2), b[2] + 4)
  if U.choice == nil and U.warn > love.timer.getTime() then
    M.typed(g, 'S', 'SELECT A REPLY', b[1], b[2] - 20, M.STAMP_INK)
  end
  local more = #M.list(p) - 1
  g.setFont(inkFont(20))
  outlinedText(g, string.format('Merit: %d', M.merit(p)) .. (more > 0 and string.format('     %d more memo%s waiting', more, more > 1 and 's' or '') or ''),
    0, 694, 1280, 'center', 0.95, 0.92, 0.80, 1)
  g.setFont(inkFont(18))
  outlinedText(g, 'Esc: back to the table (the memo stays in the box)', 20, 694, 400, 'left', 0.80, 0.80, 0.78, 1)
end

-- true when the page should close
function M.click(p, mx, my)
  local m = M.list(p)[1]
  if not m then return true end
  local U = M.ui
  if U.memo ~= m then return false end
  local L = M.layout(m)
  for i, r in ipairs(L.opts) do
    if inRect(mx, my, r[1], r[2], r[3], r[4]) then
      U.choice = i
      playSound('paperSound')
      return false
    end
  end
  local signed = false
  for _, st in ipairs(U.strokes) do if #st >= 2 then signed = true end end
  local cl = L.clear
  if signed and inRect(mx, my, cl[1], cl[2], cl[3], cl[4]) and not inRect(mx, my, L.sig[1], L.sig[2], L.sig[3], L.sig[4]) then
    U.strokes = {}
    playSound('paperSound')
    return false
  end
  local b = L.submit
  if inRect(mx, my, b[1], b[2], b[3], b[4]) then
    if not U.choice or not signed then
      U.warn = love.timer.getTime() + 2
      playSound('neg' .. love.math.random(1, 15))
      return false
    end
    local o = m.options[U.choice]
    table.remove(M.list(p), 1)
    U.memo, U.choice, U.strokes = nil, nil, {}
    local ok, err = pcall(M.apply, p, m, o)
    if not ok then log('Memo effect error: ' .. tostring(err)) end
    playSound('paperGrab')
    return #M.list(p) == 0
  end
  return false
end

end
do  -- src/campaign/roster_field.lua
-- a calendar day passes: everyone heals 5, +1 a level of his own Medic skill
function squad.passDay(p)
  p = p or currentPlayer()
  if not p or num(p.reconDays,365)<=0 then return end
  p.reconDays = math.max(0, num(p.reconDays, 365) - 1)
  p.reconHeat = math.max(0, num(p.reconHeat, 0) - 2)       -- heat cools 2 a day
  for _, d in ipairs(squad.roster(p)) do
    if alive(d) then
      local medic = clamp(num(type(d.reconSkills) == 'table' and d.reconSkills.Medic or nil, 0), 0, 5)
      d.health = math.min(num(d.maxHealth, 100), num(d.health, 100) + 5 + medic + (squad.MEDALS.has(d,8) and 1 or 0))
    end
  end
  local okM, errM = pcall(squad.MEMO.passDay, p)
  if not okM then log('Memo day error: ' .. tostring(errM)) end
  if p.reconDays==0 then squad.MEMO.reviewTour(p) end
end

-- after a Recon test: what the field soldier did goes back to his roster
-- entry (health stays where it ended, but at least 20)
function squad.writeBack(field, ref)
  local st = statTable(ref)
  for k, v in pairs(field.reconFinds or {}) do st[k] = num(st[k], 0) + v end
  st.spots = st.spots + num(field.reconSpots, 0)
  st.comms = st.comms + num(field.reconComms, 0)
  ref.kills = num(field.kills, num(ref.kills, 0))
  ref.xp = num(field.xp, num(ref.xp, 0))
  if type(field.awards) == 'table' then ref.awards = field.awards end
  if num(field.dead, 0) ~= 0 or num(field.health, 1) <= 0 or field.reconLeftBehind then
    if field.reconLeftBehind then ref.reconMIA = true end   -- left behind, alive or dead
    ref.dead, ref.health, ref.reconSelected = 1, 0, nil
  else
    ref.health = math.max(20, math.floor(num(field.health, 100)))   -- back from a mission: at least 20
    st.patrols = st.patrols + 1
  end
end

-- copy a roster soldier onto a fresh field soldier
function squad.copyOnto(field, ref)
  for _, key in ipairs({ 'name', 'eyes', 'nose', 'mouth', 'hair', 'xp', 'level', 'rank', 'skill',
    'health', 'maxHealth', 'kills', 'tag', 'speed' }) do
    if ref[key] ~= nil then field[key] = ref[key] end
  end
  squad.MEDALS.deploy(field,ref)
  field.perks, field.awards = {}, {}
  for i, v in ipairs(ref.perks or {}) do field.perks[i] = v end
  for i, v in ipairs(ref.awards or {}) do field.awards[i] = v end
  field.reconSkills = {}
  for k, v in pairs(skillTable(ref)) do field.reconSkills[k] = v end
  -- memo morale effects
  local mv = squad.MEMO.moraleOf(ref)
  if mv ~= 0 then
    local mm = math.max(10, num(field.maxMorale, 100) + mv)
    field.maxMorale = mm
    field.morale = clamp(num(field.morale, mm) + mv, 1, mm)
  end
  field.reconFinds = {}
  field.reconSpots, field.reconComms = 0, 0
end

-- External reveals count once for the mission, without inventing an observer.
function squad.trackSpots(p)
  for _, t in ipairs(p.deployedTroops or {}) do
    if t.faction ~= 'allied' and num(t.dead, 0) == 0 and num(t.flagged, 0) > 0 then
      squad.SPOT.mark(t)
    end
  end
end

-- Comms: every accepted radio call plays callAccepted; credit the caller
function squad.creditComms()
  local p = currentPlayer()
  if not p or type(convertedId) ~= 'function' then return end
  for _, id in ipairs({ rawget(_G, 'siggyID'), rawget(_G, 'mousePrompter') }) do
    if type(id) == 'number' and id > 0 then
      local ok, idx = pcall(convertedId, id)
      local dude = ok and idx and idx ~= -1 and p.deployedTroops[idx]
      if dude and dude.faction == 'allied' then
        dude.reconComms = num(dude.reconComms, 0) + 1
        return
      end
    end
  end
end

end
local textures, cellRect, cellAt, plusRect, shown, plusAt, drawFace, line, perkName, SQ, squadModal, soldierWeapon; do  -- src/ui/squad_folder.lua
-- ---- drawing ------------------------------------------------------------
local function mottled(tw, th, seed, c0, c1, edge)
  local data = love.image.newImageData(tw, th)
  local rng = love.math.newRandomGenerator(seed)
  local ox, oy = rng:random() * 100, rng:random() * 100
  data:mapPixel(function(x, y)
    local n = love.math.noise(ox + x * 0.12, oy + y * 0.12) * 0.7 + love.math.noise(ox + 40 + x * 0.4, oy + y * 0.4) * 0.3
    local r = c0[1] + (c1[1] - c0[1]) * n
    local g = c0[2] + (c1[2] - c0[2]) * n
    local b = c0[3] + (c1[3] - c0[3]) * n
    if edge and (x < edge or y < edge or x >= tw - edge or y >= th - edge) then r, g, b = r * 0.78, g * 0.78, b * 0.78 end
    return r, g, b, 1
  end)
  local img = love.graphics.newImage(data)
  img:setFilter('nearest', 'nearest')
  return img
end

function textures()
  if not squadTex.left then
    squadTex.left = mottled(62, 72, 11, { 0.72, 0.68, 0.56 }, { 0.84, 0.80, 0.68 })
    squadTex.right = mottled(68, 72, 12, { 0.74, 0.70, 0.58 }, { 0.86, 0.82, 0.70 })
    squadTex.card = mottled(41, 41, 13, { 0.62, 0.71, 0.54 }, { 0.88, 0.94, 0.82 }, 1)
  end
  if not squadTex.sheet then
    local ok, t = pcall(mottled, 40, 45, 17, { 0.84, 0.82, 0.74 }, { 0.95, 0.94, 0.88 }, 1)
    squadTex.sheet = ok and t or false
  end
  return squadTex
end

function cellRect(i)
  local c = FOLDER.cell
  local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
  return c.x0 + col * c.dx, c.y0 + row * c.dy, c.w, c.h
end

function cellAt(mx, my)
  for i = 1, #squad.roster() do
    local x, y, w, h = cellRect(i)
    if inRect(mx, my, x, y, w + 26, h + 18) then return i end
  end
  return nil
end

function plusRect(i)
  return 905, 344 + (i - 1) * 30, 24, 22
end

function shown(r)
  return r[squadHover or squadFocus] or r[1]
end

function plusAt(mx, my)
  local dude = shown(squad.roster())
  if not dude or not alive(dude) or pointsLeft(dude) <= 0 then return nil end
  for i, name in ipairs(SKILLS) do
    local x, y, w, h = plusRect(i)
    if skillTable(dude)[name] < 5 and inRect(mx, my, x, y, w, h) then return name end
  end
  return nil
end

function drawFace(g, dude, x, y, s)
  local parts = { { 'faceBase', 0 }, { 'face_eyes' .. tostring(dude.eyes), 0 }, { 'face_nose' .. tostring(dude.nose), 0 },
    { 'face_mouth' .. tostring(dude.mouth), 0 }, { 'face_hair' .. tostring(dude.hair), 3 } }
  for _, part in ipairs(parts) do
    local img = rawget(_G, part[1])
    if type(img) == 'userdata' then g.draw(img, x + part[2] * s / 2, y, 0, s, s) end
  end
  if not alive(dude) and type(rawget(_G, 'kiaMask')) == 'userdata' then g.draw(kiaMask, x, y, 0, s, s) end
end

function line(g, label, value, x, y)
  g.print(label, x, y)
  if value ~= nil then g.print(tostring(value), x + typeFont(22):getWidth(label) + 18, y) end
end

function perkName(id)
  local text = rawget(_G, 'perkText' .. tostring(id))
  if type(text) == 'string' then return (text:match('^([^:]+)') or text) end
  return 'Perk ' .. tostring(id)
end

-- ---- weapon, customize and equipment folders over the squad folder --------
SQ = {}                     -- squad folder layout and helpers (keeps the main chunk under 200 locals)
squadModal = nil            -- nil, 'weapons', 'customize', 'equipment'
SQ.WEAP_AREA = { x = 935, y = 66, w = 230, h = 92 }        -- "Weapon:" + sprite on the card
SQ.PIST_AREA = { x = 935, y = 160, w = 230, h = 64 }       -- "Pistol:" + sprite
SQ.EQUIP_BTN = { x = 960, y = 228, w = 180, h = 36 }
SQ.MAG_DN = { x = 820, y = 458, w = 30, h = 30 }           -- weapons folder: spare magazines
SQ.MAG_UP = { x = 900, y = 458, w = 30, h = 30 }
SQ.REPLACE_BTN = { x = 960, y = 562, w = 180, h = 34 }    -- KIA only: level with Experience
SQ.MF = { x = 270, y = 110, w = 740, h = 500 }             -- the intel folder
SQ.MF_CLOSE = { x = SQ.MF.x + SQ.MF.w - 46, y = SQ.MF.y + 6, w = 38, h = 38 }
SQ.CUSTOM_BTN = { x = 668, y = 536, w = 300, h = 40 }
-- the customize folder, held landscape: weapon on the top page, options below
SQ.HF = { x = 250, y = 64, w = 780, h = 592 }
SQ.HF_FOLD = SQ.HF.y + 300
SQ.HF_CLOSE = { x = SQ.HF.x + SQ.HF.w - 46, y = SQ.HF.y + 6, w = 38, h = 38 }
SQ.BACK2 = { x = 290, y = 596, w = 120, h = 36 }

function soldierWeapon(d)
  local rw = d.reconWeapon
  if type(rw) ~= 'table' or not reconWeaponByTag[rw.base] then
    local w = RECON_WEAPONS[1]
    rw = { base = w.tag, rounds = w.defaultMag }
    d.reconWeapon = rw
  end
  if rw.base=='vcMat49s' then
    rw.base,rw.muzzle,rw.rounds='vcMat49','supp',32
  elseif rw.base=='vcMosinPU' then
    rw.base,rw.optic,rw.rounds='vcMosin','pu',5
  end
  local w = reconWeaponByTag[rw.base]
  squad.checkSetup(w,rw)
  return rw, w
end

function squad.weaponTag(d)
  local rw, w = soldierWeapon(d)
  return reconBuild(w, rw)
end

end
do  -- src/campaign/ammo.lua
-- ---- ammunition: spare magazines and the pistol ---------------------------
-- A soldier carries his weapon's loaded magazine plus spare magazines picked
-- in the weapons folder; spare rounds weigh 1 bulk per 40 (a 200-round M60
-- belt = ten 20-round M16 magazines). Each reload in the field uses one;
-- when the last is gone he draws his pistol (no bulk, never runs dry).
squad.AMMO = {}
squad.AMMO.ROUNDS_PER_BULK = 40
squad.AMMO.SPEED = 1.1             -- allied base move speed (the extra rounds weigh)
-- his pistol; one not unlocked yet (or none) falls back to the first unlocked
function squad.pistolOf(d)
  local w = squad.PISTOL[d.reconPistol]
  if not w or num(w.unlock, 1) > squad.careerRank() then
    w = squad.pistolsUnlocked()[1] or squad.PISTOL[squad.PISTOL_DEFAULT]
    d.reconPistol = w.tag
  end
  return w
end
-- rounds in one magazine of his primary weapon
function squad.magRounds(d)
  local st = weaponStats(squad.weaponTag(d)) or {}
  return math.max(1, math.floor(num(st.maxAmmo, 20)))
end
squad.AMMO.MAX_ROUNDS, squad.AMMO.DEFAULT_ROUNDS = 1000, 200   -- MACV-SOG men carried 500-600
function squad.noSpareAmmo(d)
  local v = reconVariants[squad.weaponTag(d)]
  for _, o in ipairs(v and v.opts or {}) do if o.noSpares then return true end end
  return false
end
function squad.magsMax(d)
  if squad.noSpareAmmo(d) then return 0 end
  return math.max(1, math.floor(squad.AMMO.MAX_ROUNDS / squad.magRounds(d)))
end
-- spare magazines (default: about 200 rounds)
function squad.mags(d)
  if squad.noSpareAmmo(d) then return 0 end -- preserve the standard barrel loadout
  if d.reconMagsV ~= 2 then d.reconMags, d.reconMagsV = nil, 2 end   -- v0.37.0's 80-round default
  if type(d.reconMags) ~= 'number' then
    d.reconMags = math.max(1, math.floor(squad.AMMO.DEFAULT_ROUNDS / squad.magRounds(d) + 0.5))
  end
  d.reconMags = clamp(math.floor(d.reconMags), 0, squad.magsMax(d))
  return d.reconMags
end
function squad.magBulk(d) return squad.mags(d) * squad.magRounds(d) / squad.AMMO.ROUNDS_PER_BULK end
function squad.AMMO.round1(x) return math.floor(x * 10 + 0.5) / 10 end
-- what makes up a soldier's bulk: { {label, bulk}, ... }, total
function squad.bulkParts(d)
  local _, w = soldierWeapon(d)
  local st = weaponStats(squad.weaponTag(d)) or {}
  local rows = { { w.name, num(st.bulk, 0) } }
  rows[#rows + 1] = { string.format('Spare magazines (%d x %d rds)', squad.mags(d), squad.magRounds(d)), squad.magBulk(d) }
  for _, k in ipairs(squad.kit(d)) do rows[#rows + 1] = { squad.ITEM[k].name, squad.ITEM[k].bulk } end
  rows[#rows + 1] = { 'Pistol (' .. squad.pistolOf(d).name .. ')', 0 }
  local total = 0
  for _, r in ipairs(rows) do total = total + r[2] end
  return rows, squad.AMMO.round1(total)
end
-- what that bulk does in the field (the game's own formulas)
function squad.bulkEffects(d, bulk)
  local base = num(d.speed, 0) * squad.AMMO.SPEED
  local rows = {}
  if base > 0 then
    local sp = math.max(0, base - bulk)
    rows[#rows + 1] = { 'Move speed', string.format('%d (of %d, -%d%%)', math.floor(sp + 0.5), math.floor(base + 0.5),
      math.floor(100 * (base - sp) / base + 0.5)) }
  else
    rows[#rows + 1] = { 'Move speed', string.format('-%g', bulk) }
  end
  rows[#rows + 1] = { 'Between shots', string.format('0.1 - %.1f s', (1 + bulk) / 10) }
  local xp = num(d.xp, 0)
  rows[#rows + 1] = { 'Ready again', string.format('up to %.1f s', math.max(0.01, (300 + bulk * 5 - xp) / 100)) }
  rows[#rows + 1] = { 'Reload', string.format('%.1f - %.1f s', math.max(0, 5 - xp / 30), math.max(0, 4 + math.max(1, bulk) - xp / 30)) }
  local stealth = num(skillTable(d).Stealth, 0)
  local noise = math.min(1, bulk / 200) * math.max(0, 69 - stealth * 10) / 100
  rows[#rows + 1] = { 'Footstep noise', string.format('%.1f%% a step', noise * 100) }
  return rows
end

-- in the field ---------------------------------------------------------------
-- the soldier's ammunition for the mission (squad.equip)
function squad.AMMO.equip(soldier, d)
  local w = soldier.weapon
  if type(w) ~= 'table' then return end
  soldier.reconPrimaryTag = w.tag
  soldier.reconPrimaryBulk = num(w.bulk, 0)
  soldier.reconMagsLeft = squad.mags(d)
  soldier.reconMagRounds = squad.magRounds(d)
  soldier.reconMagSprite = w.magSprite
  soldier.reconPistolTag = squad.pistolOf(d).tag
  soldier.reconPistolMode = nil
  soldier.reconAmmoSeen = nil
end

-- bulk = weapon + spare rounds + kit
function squad.AMMO.rebulk(s)
  local w = s.weapon
  if type(w) ~= 'table' then return end
  local mags = s.reconPistolMode and 0 or num(s.reconMagsLeft, 0) * num(s.reconMagRounds, 0) / squad.AMMO.ROUNDS_PER_BULK
  w.bulk = num(s.reconPrimaryBulk, 0) + num(s.reconKitBulk, 0) + mags
end

-- out of magazines: the pistol (the rifle stays slung, its bulk with it)
function squad.AMMO.toPistol(s)
  if s.reconPistolMode or not s.reconPistolTag then return end
  s.reconPistolMode = true
  s.reconHoldTag = squad.AMMO.holdTag(s.reconPistolTag, s.reconPrimaryTag)
  local ok = pcall(weaponCreator, s.weapon, s.reconHoldTag)
  if not ok then s.reconPistolMode = nil return end
  squad.AMMO.rebulk(s)
  if s.tag == 'allied' then s.reconTagWas, s.tag = s.tag, 'reconP' end
  s.reconAmmoSeen = nil
  pcall(floatyText, s, 'Out of ammo: pistol')
  pcall(playSound, 'weaponInspect' .. love.math.random(1, 5))
  log(string.format('%s is out of magazines and draws his pistol.', tostring(s.name)))
end

-- each frame: a reload uses a spare magazine
function squad.AMMO.update(p)
  for _, s in ipairs(p.deployedTroops or {}) do
    local w = s.weapon
    if s.reconMagsLeft and not s.reconPistolMode and type(w) == 'table' and type(w.ammo) == 'number'
      and num(s.dead, 0) == 0 then
      local last = s.reconAmmoSeen
      if last and w.ammo > last and w.tag == s.reconPrimaryTag then
        if s.reconMagsLeft > 0 then
          s.reconMagsLeft = s.reconMagsLeft - 1
          squad.AMMO.rebulk(s)
        else
          w.ammo = last                                   -- nothing to reload with
        end
      end
      s.reconAmmoSeen = w.ammo
      if w.ammo <= 0 and s.reconMagsLeft <= 0 then squad.AMMO.toPistol(s) end
    end
  end
end

-- The pistol pose. Not aiming or firing, he looks as usual, the primary in his hands:
-- his weapon's tag is then a "hold" tag (the pistol's stats, the primary's
-- top sprite, the pistol's side sprite for reloads). Aiming and firing,
-- the tag is the pistol's own (an empty top sprite) and the body frame is
-- reconPistolShoot: arms out, the pistol in the right hand (reconPTop_),
-- the primary's side sprite in the left (squad.AMMO.drawPistols).
squad.AMMO.RIGHT, squad.AMMO.LEFT, squad.AMMO.SIDE_SCALE = { -6, 20 }, { 16, -4 }, 0.6
-- where the left hand holds each primary's side sprite (pixels of its 100x100
-- canvas): by the middle of the weapon, not the grip (it is empty)
squad.AMMO.GRIP = { bar={51,48},shotgun={54,48},browningAuto5={54,8},swedishK={40,10},swedishK_supp={51,10},mac10_supp={48,20},m1Carbine={58,48},m2CarbineA1={58,48},m16 = { 50, 47 }, ak47 = { 50, 49 }, tommy = { 62, 48 }, tommy_cut = { 37, 10 }, m3 = { 64, 52 }, m60 = { 50, 56 },
  m14 = { 50, 49 }, xm177 = { 50, 49 }, stoner63 = { 50, 48 } }
for _,w in ipairs(RECON_WEAPONS.enemy) do squad.AMMO.GRIP[w.tag]=w.grip or {50,49} end
squad.AMMO.SHOOT = { aim = true, fire = true }         -- states drawn in the pistol pose
squad.AMMO.holds = {}
function squad.AMMO.holdTag(pistolTag, primaryTag)
  local key = tostring(pistolTag) .. '|' .. tostring(primaryTag)
  local tag = squad.AMMO.holds[key]
  if tag then return tag end
  local n = 0
  for _ in pairs(squad.AMMO.holds) do n = n + 1 end
  tag = pistolTag .. 'Hold' .. (n + 1)
  local base = reconVariants[pistolTag]
  local v = { base = base.base, rounds = base.rounds, magTag = pistolTag, opts = {} }
  reconVariants[tag] = v
  registerVariant(tag, v)
  rawset(_G, 'top_' .. tag, rawget(_G, 'top_' .. tostring(primaryTag)))
  rawset(_G, 'side_' .. tag, rawget(_G, 'side_' .. pistolTag))
  squad.AMMO.holds[key] = tag
  return tag
end

function squad.AMMO.aliases(sess)
  local set = {}
  for name, v in pairs(_G) do
    if type(name) == 'string' and type(v) == 'userdata' then
      local st = name:match('^allied_(.+)$')
      if st and not st:match('^pistol') then set['reconP_' .. st] = v end
    end
  end
  local shoot = rawget(_G, 'reconPistolShoot')
  if type(shoot) == 'userdata' then
    set.reconP_fire, set.reconP_aim = shoot, shoot
  end
  for k, v in pairs(set) do
    sess.globals[#sess.globals + 1] = { key = k, original = rawget(_G, k) }
    rawset(_G, k, v)
  end
  for _, w in ipairs(squad.PISTOLS) do
    local img = rawget(_G, 'reconPTop_' .. w.tag)
    if type(img) == 'userdata' then pcall(function() img:setFilter('nearest', 'nearest') end) end
  end
end

-- before the world is drawn: the pistol's tag while firing, the hold tag otherwise
function squad.AMMO.preDraw(p)
  for _, s in ipairs(p.deployedTroops or {}) do
    local w = s.weapon
    if s.reconPistolMode and s.reconHoldTag and type(w) == 'table' then
      w.tag = (squad.AMMO.SHOOT[s.state] and s.tag == 'reconP') and s.reconPistolTag or s.reconHoldTag
    end
  end
end

function squad.AMMO.drawPistols(p)
  local g = love.graphics
  local hb = rawget(_G, 'hasBuffByTag')
  local A = squad.AMMO
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.reconPistolMode and A.SHOOT[s.state] and s.tag == 'reconP' and num(s.dead, 0) == 0
      and num(s.onFire, 0) == 0 and type(s.x) == 'number' and not (HELI.carried and HELI.carried[s]) then
      local a = 1
      if type(hb) == 'function' then
        local ok, hid = pcall(function() return hb('stealth', s) or hb('camo', s) end)
        if ok and hid then a = 50 / 255 end
      end
      local rot = num(s.rotation, 0)
      local c, sn = math.cos(rot), math.sin(rot)
      local function at(ox, oy) return s.x + ox * c - oy * sn, s.y + ox * sn + oy * c end
      g.setColor(1, 1, 1, a)
      -- the primary, side on, in the left hand, pointing forward
      local side = rawget(_G, 'side_' .. tostring(s.reconPrimaryTag))
      if type(side) == 'userdata' then
        local v = reconVariants[s.reconPrimaryTag]
        local grip = A.GRIP[s.reconPrimaryTag] or A.GRIP[v and v.base.tag or s.reconPrimaryTag] or { 50, 49 }
        local lx, ly = at(A.LEFT[1], A.LEFT[2])
        g.draw(side, lx, ly, rot - math.pi / 2, A.SIDE_SCALE, A.SIDE_SCALE, grip[1], grip[2])
      end
      -- the pistol in the right hand
      local pt = rawget(_G, 'reconPTop_' .. tostring(s.reconPistolTag))
      if type(pt) == 'userdata' then
        local hx, hy = at(A.RIGHT[1], A.RIGHT[2])
        g.draw(pt, hx, hy, rot, 1, 1, 50, 40)
      end
      if s.state == 'fire' and love.math.random() < 0.6 then
        local fx, fy = at(A.RIGHT[1], A.RIGHT[2] + 13)
        g.setColor(1, 0.9, 0.5, a)
        g.circle('fill', fx, fy, 2.5)
      end
    end
  end
  g.setColor(1, 1, 1, 1)
end

end
local focused, drawCardWeapon, drawModal; do  -- src/ui/squad_weapons.lua
-- "20 rds, Suppressor, M203"
function SQ.setupText(w, rw)
  local t = rw.rounds and (tostring(rw.rounds) .. ' rds') or 'Standard issue'
  for _, slot in ipairs(w.attach or {}) do
    local o = attachOption(w, slot.key, rw[slot.key])
    if o and o.capacity then t = o.capacity .. ' rds' end
    if o and o.id ~= 'none' then t = t .. ', ' .. o.name end
  end
  return t
end

-- the customize folder's option rows: magazine first, then each attachment slot
function SQ.customRows(w)
  local rows = {}
  if w.mags and #w.mags > 1 then
    local opts = {}
    for _, m in ipairs(w.mags) do opts[#opts + 1] = { name = m.rounds .. ' round', rounds = m.rounds } end
    rows[1] = { label = 'Magazine', key = 'rounds', options = opts }
  end
  for _, slot in ipairs(w.attach or {}) do rows[#rows + 1] = { label = slot.label, key = slot.key, options = slot.options } end
  return rows
end

function SQ.optRect(r, i)
  return 470 + (i - 1) * 185, SQ.HF_FOLD + 34 + (r - 1) * 62, 170, 40
end

function focused()
  local r = squad.roster()
  return r[squadFocus] or r[1]
end

function SQ.cardRect(i)
  if squadModal=='weapons' and #RECON_WEAPONS>8 then
    local step=math.min(58,math.floor(414/math.ceil(#RECON_WEAPONS/3)))
    return 302+((i-1)%3)*108,180+math.floor((i-1)/3)*step,103,step-3
  end
  return 305 + ((i - 1) % 2) * 165, 180 + math.floor((i - 1) / 2) * 102, 150, 96
end

function SQ.drawButton(g, b, text, selected, hot)
  g.setColor(selected and 0.30 or 0.20, selected and 0.36 or 0.24, selected and 0.20 or 0.15, 1)
  g.rectangle('fill', b.x, b.y, b.w, b.h)
  g.setColor(hot and 0.98 or 0.55, hot and 0.88 or 0.50, hot and 0.57 or 0.35, 1)
  g.rectangle('line', b.x + 0.5, b.y + 0.5, b.w - 1, b.h - 1)
  g.setColor(0.95, 0.92, 0.80, 1)
  g.setFont(typeFont(18))
  g.printf(text, b.x, b.y + (b.h - typeFont(18):getHeight()) / 2, b.w, 'center')
end

function SQ.drawWeaponSprite(g, w, tag, cx, cy, s)
  local img, quad, ww, wh = weaponArt(w, tag)
  if img then
    g.setColor(1, 1, 1, 1)
    g.draw(img, quad, math.floor(cx - ww * s / 2), math.floor(cy - wh * s / 2), 0, s, s)
  end
end

-- the soldier card's weapon and pistol, the Equipment button and kit
function drawCardWeapon(g, dude, mx, my)
  local rw, w = soldierWeapon(dude)
  local hot = inRect(mx, my, SQ.WEAP_AREA.x, SQ.WEAP_AREA.y, SQ.WEAP_AREA.w, SQ.WEAP_AREA.h) and not squadModal
  g.setColor(hot and 0.30 or INK2[1], hot and 0.22 or INK2[2], hot and 0.05 or INK2[3], 1)
  g.setFont(typeFont(22))
  local b = SQ.EQUIP_BTN
  local cx = b.x + b.w / 2
  g.printf('Weapon:  ' .. w.name, cx - 120, 70, 240, 'center')
  SQ.drawWeaponSprite(g, w, squad.weaponTag(dude), cx, 125, math.min(2, 64 / w.crop[4]))
  local pw = squad.pistolOf(dude)
  local phot = inRect(mx, my, SQ.PIST_AREA.x, SQ.PIST_AREA.y, SQ.PIST_AREA.w, SQ.PIST_AREA.h) and not squadModal
  g.setColor(phot and 0.30 or INK2[1], phot and 0.22 or INK2[2], phot and 0.05 or INK2[3], 1)
  g.setFont(typeFont(22))
  g.printf('Pistol:  ' .. pw.name, cx - 130, 162, 260, 'center')
  SQ.drawWeaponSprite(g, pw, pw.tag, cx, 207, 1.5)
  SQ.drawButton(g, SQ.EQUIP_BTN, 'Equipment', false, inRect(mx, my, SQ.EQUIP_BTN.x, SQ.EQUIP_BTN.y, SQ.EQUIP_BTN.w, SQ.EQUIP_BTN.h) and not squadModal)
  local kit = squad.kit(dude)
  for i = 1, squad.KIT_MAX do
    local x, y = b.x + (i - 1) * 46, b.y + b.h + 6
    g.setColor(0.86, 0.84, 0.76, 1)
    g.rectangle('fill', x, y, 40, 40)
    g.setColor(0.45, 0.42, 0.35, 1)
    g.rectangle('line', x + 0.5, y + 0.5, 39, 39)
    if kit[i] then squad.drawItem(g, squad.ITEM[kit[i]], x + 20, y + 20, 30) end
  end
  -- total bulk: weapon + spare magazines + kit (hover: what makes it up and what it does)
  local _, total = squad.bulkParts(dude)
  local ty = b.y + b.h + 50
  SQ.BULK_TEXT = { x = b.x, y = ty, w = 180, h = 20 }
  SQ.bulkHover = inRect(mx, my, b.x, ty, 180, 20) and not squadModal
  g.setColor(SQ.bulkHover and 0.30 or INK2[1], SQ.bulkHover and 0.22 or INK2[2], SQ.bulkHover and 0.05 or INK2[3], 1)
  g.setFont(typeFont(16))
  g.print(string.format('Total bulk: %g', total), b.x, ty)
end

-- the bulk breakdown under the mouse (drawn over the perks)
function SQ.drawBulkTip(g, dude, mx, my)
  local rows, total = squad.bulkParts(dude)
  local fx = squad.bulkEffects(dude, total)
  local f = typeFont(15)
  local lh = f:getHeight() + 3
  local w, h = 330, (#rows + #fx + 4) * lh + 18
  local x, y = math.min(mx + 16, 1270 - w), math.min(my + 12, 712 - h)
  g.setColor(0, 0, 0, 0.35)
  g.rectangle('fill', x + 4, y + 4, w, h)
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', x, y, w, h)
  g.setColor(0.45, 0.42, 0.35, 1)
  g.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
  g.setFont(f)
  local ty = y + 8
  local function row(a, b, bold)
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.print(a, x + 12, ty)
    if b then g.printf(b, x + 12, ty, w - 24, 'right') end
    if bold then g.line(x + 12, ty + lh - 2, x + w - 12, ty + lh - 2) end
    ty = ty + lh
  end
  row('Bulk', nil, true)
  for _, r in ipairs(rows) do row(r[1], string.format('%g', squad.AMMO.round1(r[2]))) end
  row('Total', string.format('%g', total))
  ty = ty + 4
  row('In the field', nil, true)
  for _, r in ipairs(fx) do row(r[1], r[2]) end
end

-- what each skill does (the numbers the field code uses), at level L
local function pct(v) return string.format('%d%%', math.min(100, math.floor(v + 0.5))) end
local function inSecs(v) return string.format('%.1f s', v) end
SQ.SKILL_FX = {
  Combat = { 'Aim and reactions in a firefight.', {
    { 'Combat skill', function(L,d) return tostring(30 + num(d and d.reconRibbonCBT,0) + squad.MEDALS.combat(d) + COMBAT_PER_POINT * L) end } } },
  Medic = { 'Saving downed Rangers, and healing at base.', {
    { 'Field dressing works', function(L) return pct(30 + 10 * L) end },
    { '   stabilized for', function(L) return string.format('60-%d s', 120 + 30 * L) end },
    { 'IV works', function(L) return pct(15 + 15 * L) end },
    { '   stabilized for', function(L) return string.format('150-%d s', 270 + 60 * L) end },
    { 'Morphine works', function(L) return pct(45 + 6 * L) end },
    { '   stabilized for', function(L) return string.format('15-%d s', 30 + 6 * L) end },
    { 'First aid kit heals', function(L) return tostring(25 + 2 * L) end },
    { 'His own healing a day', function(L) return tostring(5 + L) end } },
    '+5% for each able Ranger within 400 px of the medic.' },
  Demo = { 'Grenades, and disarming booby traps.', {
    { 'Grenade throw range', function(L) return string.format('%d px', 800 + 160 * L) end },
    { 'Grenade scatter and roll', function(L) return L > 0 and string.format('-%d%%', 18 * L) or '0%' end },
    { 'Disarming a trap', function(L) return pct(10 * L) end } },
    'Disarming: +5% for each Ranger within 250 px.' },
  Spot = { 'Seeing the enemy and finding things.', {
    { 'Spot range', function(L) return string.format('+%d px', 100 * L) end },
    { 'Spotting enemy troops', function(L) return pct(30 + 5 * L) end },
    { 'Finding hidden things', function(L) return pct(30 + 10 * L) end },
    { 'Looks around every', function(L) return inSecs((200 - 10 * L) / 20) end },
    { 'A search takes', function(L) return inSecs((120 - 10 * L) / 20) end } },
    '+5% for each Ranger within 250 px.' },
  Stealth = { 'Moving without being seen or heard.', {
    { 'Unseen when a VC looks', function(L) return pct(30 + 10 * L) end },
    { 'Steps that can be heard', function(L) return pct(69 - 10 * L) end },
    { 'Hiding tracks takes', function(L) return inSecs(math.max(10, 100 - 10 * L) / 30) end } },
    'Unseen: +5% for each Ranger within 250 px. Noise also grows with bulk.' },
  Comms = { 'Getting radio calls through.', {
    { 'Radio call gets through', function(L) return pct(50 + 5 * L) end } },
    'Plus the signal, and +10% on high power. The best Comms man carrying a radio makes the call.' },
  Viet = { 'Reading the enemy and talking to villagers.', {
    { 'Reading tracks (each detail)', function(L) return pct(30 + 5 * L) end },
    { 'Questioning a villager', function(L) return pct(25 + 15 * L) end } } },
}

function SQ.skillRowAt(mx, my, lx)
  for i, name in ipairs(SKILLS) do
    local _, y = plusRect(i)
    if inRect(mx, my, lx, y - 2, 240, 28) then return name end
  end
  return nil
end

function SQ.drawSkillTip(g, name, level, mx, my, soldier)
  local fx = SQ.SKILL_FX[name]
  if not fx then return end
  local f = typeFont(15)
  local lh = f:getHeight() + 3
  local w = 400
  local _, noteLines = f:getWrap(fx[3] or '', w - 24)
  local _, descLines = f:getWrap(fx[1], w - 24)
  local h = (#descLines + #fx[2] + 2 + (fx[3] and #noteLines or 0)) * lh + 26
  local x, y = math.min(mx + 16, 1270 - w), math.min(my + 12, 712 - h)
  g.setColor(0, 0, 0, 0.35)
  g.rectangle('fill', x + 4, y + 4, w, h)
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', x, y, w, h)
  g.setColor(0.45, 0.42, 0.35, 1)
  g.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
  g.setFont(f)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  local ty = y + 8
  g.print(string.format('%s  %d/5', name, level), x + 12, ty)
  g.printf('Now', x + 12, ty, w - 104, 'right')
  if level < 5 then g.printf('Next', x + 12, ty, w - 24, 'right') end
  g.line(x + 12, ty + lh - 2, x + w - 12, ty + lh - 2)
  ty = ty + lh + 2
  for _, l in ipairs(descLines) do g.print(l, x + 12, ty) ty = ty + lh end
  for _, r in ipairs(fx[2]) do
    g.print(r[1], x + 12, ty)
    g.printf(r[2](level,soldier), x + 12, ty, w - 104, 'right')
    if level < 5 then g.printf(r[2](level + 1,soldier), x + 12, ty, w - 24, 'right') end
    ty = ty + lh
  end
  if fx[3] then
    ty = ty + 6
    g.setColor(INK2[1], INK2[2], INK2[3], 0.75)
    for _, l in ipairs(noteLines) do g.print(l, x + 12, ty) ty = ty + lh end
  end
end

-- the same manila folder, held landscape: a page above the fold, a page below
function SQ.drawFolderH(g, mx, my)
  g.setColor(0, 0, 0, 0.5)
  g.rectangle('fill', 0, 0, 1280, 720)
  g.setColor(0.70, 0.58, 0.34, 1)
  g.rectangle('fill', SQ.HF.x, SQ.HF.y, SQ.HF.w, SQ.HF.h)
  g.rectangle('fill', SQ.HF.x - 18, SQ.HF.y + 40, 22, 170)                        -- tab
  g.setColor(0.55, 0.45, 0.25, 1)
  g.rectangle('line', SQ.HF.x + 0.5, SQ.HF.y + 0.5, SQ.HF.w - 1, SQ.HF.h - 1)
  g.rectangle('fill', SQ.HF.x + 10, SQ.HF_FOLD - 3, SQ.HF.w - 20, 6)                 -- fold
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', SQ.HF.x + 18, SQ.HF.y + 20, SQ.HF.w - 36, SQ.HF_FOLD - SQ.HF.y - 30) -- top page
  g.rectangle('fill', SQ.HF.x + 18, SQ.HF_FOLD + 10, SQ.HF.w - 36, SQ.HF.y + SQ.HF.h - SQ.HF_FOLD - 30)
  local c = SQ.HF_CLOSE
  g.setColor(inRect(mx, my, c.x, c.y, c.w, c.h) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(6)
  g.line(c.x + 7, c.y + 7, c.x + c.w - 7, c.y + c.h - 7)
  g.line(c.x + c.w - 7, c.y + 7, c.x + 7, c.y + c.h - 7)
  g.setLineWidth(1)
end

function SQ.drawIntelFolder(g, mx, my)
  g.setColor(0, 0, 0, 0.5)
  g.rectangle('fill', 0, 0, 1280, 720)
  g.setColor(0.70, 0.58, 0.34, 1)
  g.rectangle('fill', SQ.MF.x, SQ.MF.y, SQ.MF.w, SQ.MF.h)
  g.rectangle('fill', SQ.MF.x + 30, SQ.MF.y - 18, 170, 22)
  g.setColor(0.55, 0.45, 0.25, 1)
  g.rectangle('line', SQ.MF.x + 0.5, SQ.MF.y + 0.5, SQ.MF.w - 1, SQ.MF.h - 1)
  g.rectangle('fill', SQ.MF.x + SQ.MF.w / 2 - 3, SQ.MF.y + 10, 6, SQ.MF.h - 20)          -- fold
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', SQ.MF.x + 20, SQ.MF.y + 18, SQ.MF.w / 2 - 30, SQ.MF.h - 36)        -- left page
  g.rectangle('fill', SQ.MF.x + SQ.MF.w / 2 + 10, SQ.MF.y + 18, SQ.MF.w / 2 - 30, SQ.MF.h - 36)
  local c = SQ.MF_CLOSE
  g.setColor(inRect(mx, my, c.x, c.y, c.w, c.h) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(6)
  g.line(c.x + 7, c.y + 7, c.x + c.w - 7, c.y + c.h - 7)
  g.line(c.x + c.w - 7, c.y + 7, c.x + 7, c.y + c.h - 7)
  g.setLineWidth(1)
end

function SQ.statRows(tag)
  local st = weaponStats(tag) or {}
  local rof = st.action == 'auto' and st.rofTime and (math.floor(60 / st.rofTime + 0.5) .. ' rpm') or tostring(st.action or '?')
  return {
    { 'Action', tostring(st.action or '?') }, { 'Magazine', tostring(st.maxAmmo or '?') .. ' rounds' },
    { 'Range', tostring(st.range or '?') }, { 'Damage', tostring(st.damage or '?') },
    { 'Rate of fire', rof }, { 'Recoil', tostring(st.recoil or '?') },
    { 'Bulk', tostring(st.bulk or '?') }, { 'Jam chance', tostring(st.jamPercent or '?') .. '%' },
  }
end

function drawModal(g)
  local mx, my = love.mouse.getPosition()
  local dude = focused()
  if not dude then squadModal = nil return end
  if squadModal == 'customize' then SQ.drawFolderH(g, mx, my) else SQ.drawIntelFolder(g, mx, my) end
  local rw, cur = soldierWeapon(dude)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  if squadModal == 'weapons' then
    g.setFont(typeFont(24))
    g.print('Weapons', 308, 140)
    g.setFont(typeFont(14))
    g.print(tostring(dude.name), 420, 148)
    for i, w in ipairs(RECON_WEAPONS) do
      local x, y, cw, ch = SQ.cardRect(i)
      local hot = inRect(mx, my, x, y, cw, ch)
      if w == cur then
        g.setColor(0.86, 0.82, 0.66, 1)
        g.rectangle('fill', x, y, cw, ch)
      end
      g.setColor(hot and 0.70 or 0.45, hot and 0.55 or 0.42, hot and 0.20 or 0.35, 1)
      g.rectangle('line', x + 0.5, y + 0.5, cw - 1, ch - 1)
      local compact=ch<=55
      local area=ch-(compact and 17 or 24)
      local scale=math.min(compact and 1.2 or 2,(cw-6)/w.crop[3],(area-2)/w.crop[4])
      SQ.drawWeaponSprite(g,w,w.tag,x+cw/2,y+area/2,scale)
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(compact and 12 or 18))
      g.printf(w.name, x, y + ch - (compact and 16 or 24), cw, 'center')
    end
    -- right page: the soldier's weapon's stats
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(24))
    g.print(cur.name, 668, 140)
    g.setFont(typeFont(18))
    g.setFont(typeFont(14))
    g.print(SQ.setupText(cur, rw), 668, 170)
    g.setFont(typeFont(18))
    for i, row in ipairs(SQ.statRows(squad.weaponTag(dude))) do
      g.print(row[1] .. ':', 668, 196 + (i - 1) * 32)
      g.print(row[2], 820, 196 + (i - 1) * 32)
    end
    -- spare magazines: < n >
    if squad.noSpareAmmo(dude) then
      g.print(squad.magRounds(dude) .. ' rounds, no spare belts', 668, SQ.MAG_DN.y + 4)
    else
      local n, r = squad.mags(dude), squad.magRounds(dude)
      g.print('Spare mags:', 668, SQ.MAG_DN.y + 4)
      for _, bt in ipairs({ { SQ.MAG_DN, '<', n > 0 }, { SQ.MAG_UP, '>', n < squad.magsMax(dude) } }) do
        local b = bt[1]
        SQ.drawButton(g, b, bt[2], false, bt[3] and inRect(mx, my, b.x, b.y, b.w, b.h))
      end
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(20))
      g.printf(tostring(n), SQ.MAG_DN.x + SQ.MAG_DN.w, SQ.MAG_DN.y + 3, SQ.MAG_UP.x - SQ.MAG_DN.x - SQ.MAG_DN.w, 'center')
      g.setFont(typeFont(14))
      g.print(string.format('%d rounds, bulk +%g', n * r, squad.AMMO.round1(squad.magBulk(dude))), 668, SQ.MAG_DN.y + 36)
    end
    SQ.drawButton(g, SQ.CUSTOM_BTN, 'Customize weapon', false, inRect(mx, my, SQ.CUSTOM_BTN.x, SQ.CUSTOM_BTN.y, SQ.CUSTOM_BTN.w, SQ.CUSTOM_BTN.h))
  elseif squadModal == 'pistols' then
    g.setFont(typeFont(24))
    g.print('Pistols', 308, 140)
    g.setFont(typeFont(14))
    g.print(tostring(dude.name), 420, 148)
    local curP = squad.pistolOf(dude)
    for i, w in ipairs(squad.pistolsUnlocked()) do
      local x, y, cw, ch = SQ.cardRect(i)
      local hot = inRect(mx, my, x, y, cw, ch)
      if w == curP then
        g.setColor(0.86, 0.82, 0.66, 1)
        g.rectangle('fill', x, y, cw, ch)
      end
      g.setColor(hot and 0.70 or 0.45, hot and 0.55 or 0.42, hot and 0.20 or 0.35, 1)
      g.rectangle('line', x + 0.5, y + 0.5, cw - 1, ch - 1)
      SQ.drawWeaponSprite(g, w, w.tag, x + cw / 2, y + 38, 2)
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(18))
      g.printf(w.name, x, y + ch - 24, cw, 'center')
    end
    -- right page: the pistol's stats and story
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(24))
    g.print(curP.name, 668, 140)
    g.setFont(typeFont(14))
    g.print(curP.title, 668, 170)
    local st = weaponStats(curP.tag) or {}
    g.setFont(typeFont(18))
    local rows = { { 'Action', 'semi' }, { 'Magazine', tostring(st.maxAmmo or '?') .. ' rounds' },
      { 'Range', tostring(st.range or '?') }, { 'Damage', tostring(st.damage or '?') },
      { 'Recoil', tostring(st.recoil or '?') }, { 'Bulk', '0' }, { 'Jam chance', tostring(st.jamPercent or '?') .. '%' } }
    for i, row in ipairs(rows) do
      g.print(row[1] .. ':', 668, 196 + (i - 1) * 30)
      g.print(row[2], 820, 196 + (i - 1) * 30)
    end
  elseif squadModal == 'customize' then
    -- top page: the weapon, zoomed in
    g.setFont(typeFont(24))
    g.print('Customize: ' .. cur.name, SQ.HF.x + 40, SQ.HF.y + 34)
    g.setFont(typeFont(14))
    g.print(tostring(dude.name), SQ.HF.x + 40, SQ.HF.y + 66)
    local tag = squad.weaponTag(dude)
    local _, _, ww, wh = weaponArt(cur, tag)
    local zs = math.min(9, math.floor(680 / math.max(1, ww or 56)), math.floor(190 / math.max(1, wh or 32)))
    SQ.drawWeaponSprite(g, cur, tag, SQ.HF.x + SQ.HF.w / 2, SQ.HF.y + 175, zs)
    -- bottom page: the options
    for r, row in ipairs(SQ.customRows(cur)) do
      local _, y = SQ.optRect(r, 1)
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(20))
      g.print(row.label .. ':', SQ.HF.x + 44, y + 8)
      for i, o in ipairs(row.options) do
        local x, oy, bw, bh = SQ.optRect(r, i)
        local on = (row.key == 'rounds') and (o.rounds == rw.rounds) or (rw[row.key] == o.id)
        local need=squad.optionLock(cur,row.key,o)
        if need then
          g.setColor(.36,.29,.22,1)
          g.rectangle('fill',x,oy,bw,bh)
          g.setFont(typeFont(14))
          g.setColor(1,.91,.71,1)
          g.printf(o.name,x,oy+2,bw,'center')
          g.setFont(typeFont(11))
          g.printf('LOCKED - '..squad.CARD[need].title,x,oy+21,bw,'center')
        else
          SQ.drawButton(g,{x=x,y=oy,w=bw,h=bh},o.name,on,inRect(mx,my,x,oy,bw,bh))
        end
      end
    end
    local st = weaponStats(tag) or {}
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(16))
    g.printf(string.format('Range %s   Bulk %s   Magazine %s   Jam %s%%', tostring(st.range or '?'), tostring(st.bulk or '?'), tostring(st.maxAmmo or '?'), tostring(st.jamPercent or '?')),
      SQ.HF.x + 190, SQ.BACK2.y + 9, SQ.HF.w - 230, 'right')
    SQ.drawButton(g, SQ.BACK2, 'Back', false, inRect(mx, my, SQ.BACK2.x, SQ.BACK2.y, SQ.BACK2.w, SQ.BACK2.h))
  elseif squadModal == 'equipment' then
    g.setFont(typeFont(24))
    g.print('Equipment', 308, 140)
    g.setFont(typeFont(14))
    g.print(tostring(dude.name), 450, 148)
    local kit = squad.kit(dude)
    local show, fromSlot = nil, nil              -- the item under the mouse, for the right page
    -- left page: the items
    for i, it in ipairs(squad.ITEMS) do
      local x, y, w, h = SQ.tileRect(i)
      local hot = inRect(mx, my, x, y, w, h)
      local locked=squad.itemCardLocked(it) or it.ribbon and not squad.RIB.has(currentPlayer(),it.ribbon)
      local full = locked or #kit >= squad.KIT_MAX or squad.kitCount(dude, it.id) >= (it.max or squad.KIT_MAX)
      if hot then show = it end
      g.setColor(hot and 0.86 or 0.90, hot and 0.82 or 0.88, hot and 0.66 or 0.80, 1)
      g.rectangle('fill', x, y, w, h)
      g.setColor(hot and 0.70 or 0.45, hot and 0.55 or 0.42, hot and 0.20 or 0.35, 1)
      g.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
      squad.drawItem(g, it, x + w / 2, y + (locked and 21 or 16), locked and 18 or 28)
      if full then
        g.setColor(0.93, 0.91, 0.84, 0.55)
        g.rectangle('fill', x + 1, y + 1, w - 2, h - 2)
      end
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(11))
      if locked then g.printf('LOCKED',x,y+1,w,'center') end
      g.printf(it.id=='sandals' and 'Sandals' or it.name,x+1,y+31,w-2,'center')
    end
    -- carried slots
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(18))
    g.print(string.format('Carried (%d/%d)', #kit, squad.KIT_MAX), 308, SQ.KIT_LABEL_Y)
    g.setFont(typeFont(14))
    g.printf(string.format('Bulk +%g', squad.kitBulk(dude)), 470, SQ.KIT_LABEL_Y + 3, 160, 'right')
    for i = 1, squad.KIT_MAX do
      local x, y, w, h = SQ.slotRect(i)
      local hot = kit[i] and inRect(mx, my, x, y, w, h)
      if hot then show, fromSlot = squad.ITEM[kit[i]], true end
      g.setColor(0.86, 0.84, 0.76, 1)
      g.rectangle('fill', x, y, w, h)
      g.setColor(hot and 0.80 or 0.45, hot and 0.10 or 0.42, hot and 0.08 or 0.35, 1)
      g.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
      if kit[i] then squad.drawItem(g, squad.ITEM[kit[i]], x + w / 2, y + h / 2, 44) end
    end
    -- right page: the item under the mouse, else how it works
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    if show then
      g.setFont(typeFont(24))
      g.print(show.id=='lens' and 'Quick Acquisition Lens' or show.name, 668, 140)
      -- the description and the rows, wrapped inside the page (x 668-978):
      -- smaller type until it all fits above the bottom note (y 540)
      local rows = {}
      for _, row in ipairs(show.stats or {}) do rows[#rows + 1] = { row[1] .. ':', row[2] } end
      rows[#rows + 1] = { 'Bulk:', '+' .. show.bulk }
      if show.key then rows[#rows + 1] = { 'Use:', show.key .. ' (soldier selected)' } end
      local sizes = { { 15, 17 }, { 14, 15 }, { 13, 14 }, { 12, 13 } }
      for k, sz in ipairs(sizes) do
        local fd, fr = typeFont(sz[1]), typeFont(sz[2])
        local _, dl = fd:getWrap(show.desc, 310)
        local h = #dl * fd:getHeight() + 18
        for _, r in ipairs(rows) do
          local _, vl = fr:getWrap(r[2], 188)
          h = h + math.max(1, #vl) * fr:getHeight() + 8
        end
        if 180 + h <= 540 or k == #sizes then
          g.setFont(fd)
          g.printf(show.desc, 668, 180, 310, 'left')
          local y = 180 + #dl * fd:getHeight() + 18
          g.setFont(fr)
          for _, r in ipairs(rows) do
            local _, vl = fr:getWrap(r[2], 188)
            g.printf(r[1], 668, y, 118, 'left')
            g.printf(r[2], 790, y, 188, 'left')
            y = y + math.max(1, #vl) * fr:getHeight() + 8
          end
          break
        end
      end
      g.setFont(typeFont(15))
      g.setColor(0.30, 0.22, 0.05, 1)
      local locked=show.ribbon and not squad.RIB.has(currentPlayer(),show.ribbon)
      local needsCard=squad.itemCardLocked(show)
      g.print(needsCard and ('Draw the '..show.name..' kill card to unlock.') or locked and ('Earn '..squad.RIB.byID[show.ribbon].name..' to unlock.') or fromSlot and 'Click to take it out.' or 'Click to add it.',668,548)
    else
      g.setFont(typeFont(24))
      g.print('Kit', 668, 140)
      g.setFont(typeFont(15))
      g.printf('Point at an item for its details. Click an item to add it to the kit, '
        .. 'click a carried item to take it out. Up to ' .. squad.KIT_MAX .. ' items; they go on '
        .. 'every mission. A mission needs at least one radio in the squad.', 668, 180, 310, 'left')
    end
    if SQ.equipMsg and love.timer.getTime() < SQ.equipMsgT then
      g.setColor(0.80, 0.10, 0.08, 1)
      g.setFont(typeFont(16))
      g.printf(SQ.equipMsg, 650, 574, 340, 'center')
    end
  end
end

end
do  -- src/campaign/equipment.lua
-- ---- equipment: up to 4 items per soldier, carried on every mission ------
-- Uses vanilla's own soldier fields: radio (radio pack on the back, needed
-- for support), frags / smoke (thrown with vanilla's throw: G / C at the
-- cursor), plus reconMines (AP mines laid with B, vanilla AP mine as an
-- allied mine, so your own men never set it off). Each item adds bulk to
-- the soldier's weapon for the mission (vanilla bulk: slower to aim/react).
squad.KIT_MAX = 4
squad.ITEMS = {
  { id = 'radio', name = 'Radio', sprite = 'radioProp', crop = { 0, 0, 43, 34 }, bulk = 8, max = 1,
    desc = 'AN/PRC-25 field radio, carried on the back. Your link to HQ for support and extraction. '
      .. 'Every mission needs at least one radio in the squad.',
    stats = { { 'Range', 'HQ and air support' }, { 'Limit', 'one per soldier' } } },
  { id = 'frag', name = 'Frag grenade', sprite = 'reconM67', crop = { 13, 12, 21, 26 }, bulk = 1.5, key = 'G',
    desc = 'Four M67 fragmentation grenades. Select the soldier and press G to throw one at '
      .. 'the mouse (up to 800 px; the farther, the less accurate).',
    stats = { { 'Grenades', '4' }, { 'Blast', '75 px, 50 damage' }, { 'Fragments', '100 px, 50 damage' }, { 'Stun', '100 px, 5 s' } } },
  { id = 'v40', name = 'V40', sprite = 'reconV40', crop = { 12, 16, 17, 22 }, bulk = 1.5, key = 'Y', ammoField = 'reconV40', rangeMult = 1.25,
    desc = 'Six V40 miniature fragmentation grenades. Press Y to throw one at the cursor. The V40 reaches 25% farther than the M67 but covers a smaller area.',
    stats = { { 'Grenades', '6' }, { 'Base range', '1000 px' }, { 'Blast', '56.25 px, 40 damage' }, { 'Fragments', '75 px, 40 damage' } } },
  { id = 'mk3a2', name = 'MK3A2', sprite = 'reconMK3A2', crop = { 3, 7, 36, 34 }, bulk = 1.5, key = 'H', card = 'mk3a2', ammoField = 'reconMK3A2',
    desc = 'Three MK3A2 grenades. Press H to throw one at the cursor. The airburst hits exposed troops on both sides. Keep your Rangers clear.',
    stats = { { 'Grenades', '3' }, { 'Airburst', '300 px' }, { 'Protection', 'Overhead cover' } } },
  { id = 'm34wp', name = 'M34WP', sprite = 'reconM34WP', crop = { 7, 7, 32, 30 }, bulk = 1.5, key = 'J', card = 'm34wp', ammoField = 'reconM34WP',
    desc = 'Three M34 white phosphorus grenades. Press J to throw one at the cursor. The smoke screens movement and the fire can burn friendlies. The burst alone does not make the patrol overt.',
    stats = { { 'Grenades', '3' }, { 'Smoke radius', '75 px' }, { 'Screen', '20 seconds' } } },
  { id = 'm7a3cs', name = 'M7A3 CS', sprite = 'reconM7A3CS', crop = { 3, 7, 36, 34 }, bulk = 1.5, key = 'U', card = 'm7a3cs', ammoField = 'reconM7A3CS',
    desc = 'Three M7A3 CS grenades. Press U to throw one at the cursor. The gas makes troops on either side choke and lose their aim. The cloud alone does not make the patrol overt.',
    stats = { { 'Grenades', '3' }, { 'Gas radius', '75 px' }, { 'Exposure', '4 pulses over 12 s' } } },
  { id = 'smoke', name = 'Smoke grenade', sprite = 'reconSmokeM8', crop = { 3, 7, 36, 34 }, bulk = 1, key = 'C',
    desc = 'Four AN-M8 smoke grenades. Select the soldier and press C to throw one at the mouse; the '
      .. 'cloud hides movement and blocks line of sight.',
    stats = { { 'Grenades', '4' }, { 'Smoke', 'about 20 seconds' }, { 'Cloud', '5 puffs, ~50 px apart' } } },
  { id = 'mine', name = 'AP mine', sprite = 'APMine', crop = { 0, 0, 16, 16 }, bulk = 2, key = 'B',
    desc = 'Anti-personnel mine. Select the soldier and press B to lay it at his feet. It goes off under '
      .. 'the first enemy to step on it; your own men can walk over it.',
    stats = { { 'Trigger', 'within 25 px' }, { 'Damage', 'up to 50, 0.7 s fuse' } } },
  { id = 'he40', name = '40mm HE', sprite = 'reconGear24', crop = {14,21,42,22}, bulk = 5, key = 'V',
    desc = 'Eight HE rounds for the M203. Fit the launcher to an M16, select the Ranger and press V to fire at the cursor. Demo improves accuracy.',
    stats = { {'Rounds','8'}, {'Range','960 px'}, {'Impact','Rifle grenade blast'} } },
  { id = 'm72', name = 'M72 LAW', sprite = 'reconLaw', crop = {2,7,96,26}, bulk = 6, max = 1, key = 'L',
    desc = 'Single-use rocket launcher. Select the Ranger and press L to fire at the cursor. Watch the backblast.',
    stats = { {'Rockets','1'}, {'Range','10 to 999 px'}, {'Limit','one per Ranger'} } },
  { id = 'c4', name = 'C4', sprite = 'reconGear12', crop = {19,11,43,43}, bulk = 4, key = 'X',
    desc = 'Press X and click near the Ranger. Stay nearby until the charge is armed, then clear the area. A nearby blast can set it off early.',
    stats = { {'Charges','2'}, {'Planting','10 s minus 1 s per Demo point'}, {'Fuse','30 seconds'}, {'Blast','TNT'} } },
  { id = 'knife', name = 'Combat knife', sprite = 'reconKnife', crop = { 0, 0, 45, 32 }, bulk = 1, max = 1,
    desc = 'A fighting knife. While the squad is covert, get behind an enemy who has not seen you, '
      .. 'select the soldier and right-click to kill him silently. While covert he no longer fights '
      .. 'hand to hand on his own; when overt his close combat damage is doubled.',
    stats = { { 'Takedown', 'covert, from behind, 80 px' }, { 'Overt', 'x2 close combat damage' } } },
}
squad.ITEM = {}
for i, it in ipairs(squad.ITEMS) do it.index = i squad.ITEM[it.id] = it end

-- the soldier's kit: a list of item ids (at most KIT_MAX)
function squad.kit(d)
  if type(d.reconKit) ~= 'table' then d.reconKit = {} end
  local kit = d.reconKit                     -- cleaned in place: callers keep the same table
  local n, i = {}, 1
  while kit[i] ~= nil do
    local id = kit[i]
    local it = squad.ITEM[id]
    if it and i <= squad.KIT_MAX and (n[id] or 0) < (it.max or squad.KIT_MAX) then
      n[id] = (n[id] or 0) + 1
      i = i + 1
    else
      table.remove(kit, i)
    end
  end
  return kit
end

function squad.itemCardLocked(it)
  local p=currentPlayer()
  return it.card and not (p and p.reconUnlocks and p.reconUnlocks[it.card])
end

-- adds an item to a soldier's kit; false + why when it can't
function squad.addItem(d, id)
  local it = squad.ITEM[id]
  local kit = squad.kit(d)
  if not it then return false, 'Unknown item' end
  if squad.itemCardLocked(it) then
    return false,'Draw the '..it.name..' kill card first.'
  end
  if it.ribbon and not squad.RIB.has(currentPlayer(),it.ribbon) then
    return false,'Earn '..squad.RIB.byID[it.ribbon].name..' first.'
  end
  if #kit >= squad.KIT_MAX then return false, 'Kit is full (' .. squad.KIT_MAX .. ' items)' end
  if squad.kitCount(d, id) >= (it.max or squad.KIT_MAX) then return false, 'Only one ' .. it.name:lower() .. ' per soldier' end
  kit[#kit + 1] = id
  return true
end

function squad.kitCount(d, id)
  local n = 0
  for _, k in ipairs(squad.kit(d)) do if k == id then n = n + 1 end end
  return n
end

function squad.kitBulk(d)
  local b = 0
  for _, k in ipairs(squad.kit(d)) do b = b + squad.ITEM[k].bulk end
  return b
end

-- puts the kit on the soldier for a mission
function squad.equip(soldier, d)
  soldier.reconBarKit = {}
  for _, id in ipairs(squad.kit(d)) do
    soldier.reconBarKit[id] = (soldier.reconBarKit[id] or 0) + 1
  end
  soldier.radio = squad.kitCount(d, 'radio')
  soldier.reconRadio = soldier.radio                 -- kept on death (vanilla clears radio): his body's radio
  soldier.reconV40 = squad.kitCount(d, 'v40') * 6
  soldier.reconM7A3CS = squad.kitCount(d, 'm7a3cs') * 3
  soldier.reconM34WP = squad.kitCount(d, 'm34wp') * 3
  soldier.reconMK3A2 = squad.kitCount(d, 'mk3a2') * 3
  soldier.frags = squad.kitCount(d, 'frag') * 4      -- an item is 4 grenades
  soldier.smoke = squad.kitCount(d, 'smoke') * 4
  soldier.bazooka = squad.kitCount(d, 'm72')
  soldier.reconHE40 = squad.kitCount(d, 'he40') * 8
  soldier.reconC4 = squad.kitCount(d, 'c4') * 2
  soldier.reconMines = squad.kitCount(d, 'mine')
  soldier.reconKnife = squad.kitCount(d, 'knife') > 0 or nil
  soldier.reconKitBulk = squad.kitBulk(d)
  squad.PHOTO.equip(soldier,d)
  if squad.MED then squad.MED.equip(soldier, d) end
  squad.AMMO.equip(soldier, d)
  squad.AMMO.rebulk(soldier)                         -- weapon + spare magazines + kit
  if type(soldier.speed) == 'number' then soldier.speed = soldier.speed * squad.AMMO.SPEED end
end

function squad.drawItem(g, it, cx, cy, box)
  local img = rawget(_G, it.sprite)
  if type(img) ~= 'userdata' then return end
  local c = it.crop
  it.quad = it.quad or love.graphics.newQuad(c[1], c[2], c[3], c[4], img:getDimensions())
  local s = math.min(box / c[3], box / c[4])
  g.setColor(1, 1, 1, 1)
  g.draw(img, it.quad, math.floor(cx - c[3] * s / 2), math.floor(cy - c[4] * s / 2), 0, s, s)
end

-- Demo skill and grenades: 0 at Demo 0, 1 at Demo 5 (the most it counts)
squad.DEMO_MAX = 5
function squad.demoFactor(s)
  local d = num(type(s.reconSkills) == 'table' and s.reconSkills.Demo, 0)
  return clamp(d / squad.DEMO_MAX, 0, 1)
end

-- the grenade just thrown (the game's throwFrag / throwSmoke) remembers the
-- thrower's Demo; when it lands its roll is cut (squad.demoRoll)
function squad.demoThrow(i)
  local p = currentPlayer()
  local s = p and p.deployedTroops and p.deployedTroops[i]
  local grenade=p and p.particles and p.particles[#p.particles]
  -- throwFrag has just charged one M67. Transfer the cost only on release.
  local special = s and squad.ITEM[s.reconSpecialThrow]
  if special and grenade and grenade.sprite=='frag' then
    s.reconSpecialThrow=nil
    s.frags=s.frags+1
    s[special.ammoField]=s[special.ammoField]-1
    grenade.sprite=special.sprite..'Thrown'
    grenade.xoffset,grenade.yoffset=8,8
  end
  if s and s.playerControlled==1 and s.faction=='allied' and not s.reconAboard and grenade
    and grenade.sprite=='smokeGrenade' then
    grenade.reconSquadSmoke=true
    if HELI.active and HELI.phase=='orbit' then grenade.reconMark=HELI.flight end
  end
  if not s or not s.reconThrowDemo then return end
  local f = s.reconThrowDemo
  s.reconThrowDemo = nil
  local t = p.particles and p.particles[#p.particles]
  if f > 0 and type(t) == 'table' then
    t.reconDemo = f
    R.demoParts = R.demoParts or {}
    R.demoParts[#R.demoParts + 1] = t
  end
end

function squad.demoRoll()
  local list = R.demoParts
  if not list or #list == 0 then return end
  for i = #list, 1, -1 do
    local t = list[i]
    if not t.reconDemo then
      table.remove(list, i)                          -- gone (the table was reused)
    elseif num(t.bounce, 0) == 1 then
      local k = 1 - 0.9 * t.reconDemo
      t.velocity = num(t.velocity, 0) * k
      if type(t.targetx) == 'number' then t.targetx = t.x + (t.targetx - t.x) * k end
      if type(t.targety) == 'number' then t.targety = t.y + (t.targety - t.y) * k end
      t.reconDemo = nil
      table.remove(list, i)
    end
  end
end

-- in the field: a selected soldier uses an item (G frag, C smoke, B mine, X C4)
squad.ITEM_KEYS = { g = 'frag', y = 'v40', h = 'mk3a2', j = 'm34wp', u = 'm7a3cs', c = 'smoke', b = 'mine', x = 'c4', v = 'he40', l = 'm72' }
function squad.useItem(p, key)
  local id = squad.ITEM_KEYS[key]
  if not id or not p then return false end
  if id=='m72' then squad.Orders.fireLAW(p) return true end
  if id=='he40' then squad.Orders.launch(p) return true end
  if id=='c4' then squad.Orders.arm(p) return true end
  local mx, my = love.mouse.getPosition()
  local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
  local wx, wy = sx + 640 + (mx - 640) / ZOOM.z, sy + 360 + (my - 360) / ZOOM.z
  local field = squad.ITEM[id].ammoField or ({ frag = 'frags', smoke = 'smoke', mine = 'reconMines' })[id]
  local anySelected, tooFar = false, false
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.selected and s.faction == 'allied' and num(s.dead, 0) == 0 and num(s.health, 0) >= squad.MED.DOWN
      and not s.reconCarriedBy
      and num(s.onFire, 0) < 1 and num(s.pinned, 0) == 0 and not (HELI.carried and HELI.carried[s]) then
      anySelected = true
      if num(s[field], 0) > 0 then
        if id == 'mine' then
          s[field] = s[field] - 1
          p.mineField = p.mineField or {}
          p.mineField[#p.mineField + 1] = { faction = 'allied', type = 'APMine', x = s.x, y = s.y, radius = 25,
            explo = 'apExplosion', flagged = 1, rotation = love.math.random() * math.pi * 2 }
          playSound('mineDrop')
          return true
        end
        -- Demo: up to twice as far (800 px -> 1600 at Demo 5) and up to 90%
        -- less scatter and roll (squad.demoThrow)
        local f = squad.demoFactor(s)
        local d = math.sqrt((s.x - wx) ^ 2 + (s.y - wy) ^ 2)
        if d < 800 * (squad.ITEM[id].rangeMult or 1) * (1 + f) then
          local spread = d / 8 * (1 - 0.9 * f)
          s.reconThrowDemo = f
          s.targetx, s.targety = s.x, s.y
          s.state = 'fragThrow1'
          s.fragx = wx + (love.math.random() * 2 - 1) * spread
          s.fragy = wy + (love.math.random() * 2 - 1) * spread
          s.reconSpecialThrow = squad.ITEM[id].ammoField and id or nil
          s.grenadeType = id == 'smoke' and 2 or 1
          s.stateTimer, s.actionTimer, s.targetPointer = 0.1, 5, 0
          return true
        end
        tooFar = true
      end
    end
  end
  if anySelected then
    playSound('neg' .. love.math.random(1, 15))
    if tooFar and type(p.textCue) == 'table' then
      p.textCue[#p.textCue + 1] = { name = 'too far', x = wx, y = wy, alpha = 255 }
    end
  end
  return anySelected
end

-- Visible bounds of the Steam icons, excluding transparent padding.
local magBounds = {
  ammoPan={17,17,15,16}, ammoBox={16,14,15,20},
  genericMag={19,20,8,9}, barMag={21,17,6,8}, brenMag={20,15,10,19},
  g43Mag={21,17,5,6}, m1CarbineMag={22,17,4,6}, m3Mag={23,18,3,14},
  mg15Mag={12,21,26,12}, mp40Mag={22,18,4,14}, ppshMag={18,17,14,15},
  stgMag={21,20,10,14}, tommyMag={23,18,3,8},
}

-- Live quantities override the deployment snapshot for consumables.
function squad.barCounts(s, counts)
  local med = s.reconMed or {}
  local live = { m72=s.bazooka, he40=s.reconHE40, camera=s.reconFilm, c4=s.reconC4, radio=s.radio, frag=s.frags, smoke=s.smoke, mine=s.reconMines,
    knife=s.reconKnife and 1 or 0, dressing=med.dressing, iv=med.iv, morphine=med.morphine, firstaid=med.firstaid }
  for _, it in ipairs(squad.ITEMS) do
    local n = it.ammoField and s[it.ammoField] or live[it.id]
    if n == nil then n = (s.reconBarKit or {})[it.id] or 0 end
    if n > 0 then counts[it.id] = (counts[it.id] or 0) + n end
  end
end

function squad.drawKitBar(g, p)
  if session then session.cameraBox,session.c4Box=nil,nil end
  local counts, magName = {}, nil
  local mags, magImg, pistols, armed = 0, nil, 0, 0
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.selected and s.faction == 'allied' and num(s.dead, 0) == 0 then
      if s.reconMagsLeft then
        armed = armed + 1
        mags = mags + num(s.reconMagsLeft, 0)
        if s.reconPistolMode then pistols = pistols + 1 end
        if not magImg and not s.reconPistolMode then
          magName = tostring(s.reconMagSprite)
          magImg = rawget(_G, magName)
        end
      end
      squad.barCounts(s, counts)
    end
  end
  if armed == 0 and not next(counts) then return end
  local x = squad.hudX(p) + squad.ROE.W + 10 + squad.STEALTH.W + 14   -- after the ROE and status boxes
  local y = 670
  local width=armed>0 and 120 or 0
  for _ in pairs(counts) do width=width+50 end
  local originX=x
  local shrink=width>1275-x
  if shrink then
    local scale=(1275-x)/width
    g.push() g.translate(x,y+20) g.scale(scale,scale) g.translate(-x,-y-20)
  end
  for _, it in ipairs(squad.ITEMS) do
    local n = counts[it.id]
    if n then
      if session and (it.id=='camera' or it.id=='c4') then
        local k=shrink and (1275-originX)/width or 1
        session[it.id..'Box']={x=originX+(x-originX-2)*k,y=y+20-22*k,size=44*k}
      end
      g.setColor(0, 0, 0, 0.55)
      g.rectangle('fill', x - 2, y - 2, 44, 44)
      g.setColor(0.86, 0.84, 0.76, 0.95)
      g.rectangle('fill', x, y, 40, 40)
      squad.drawItem(g, it, x + 20, y + 19, it.key and 26 or 32)
      -- key letter (top-left) and count (bottom-right)
      g.setFont(font(13))
      if it.key then
        g.setColor(0.13, 0.12, 0.09, 1)
        g.rectangle('fill', x, y, 15, 15)
        g.setColor(0.98, 0.88, 0.57, 1)
        g.printf(it.key, x, y, 15, 'center')
      end
      outlinedText(g, 'x' .. n, x, y + 25, 38, 'right', 1, 1, 1, 1)
      x = x + 50
    end
  end
  -- spare magazines: a counter of their own after the equipment (no box)
  if armed > 0 then
    local img = pistols < armed and (magImg or rawget(_G, 'genericMag')) or nil
    local cy = y + 20
    if type(img) == 'userdata' then
      local iw, ih = img:getDimensions()
      local crop = magBounds[magImg and magName or 'genericMag']
      local ox, oy = iw/2, ih/2
      if crop and iw == 50 and ih == 50 then
        iw, ih = crop[3], crop[4]
        ox, oy = crop[1]+iw/2, crop[2]+ih/2
      end
      local sc = 38 / math.max(iw, ih)
      g.setColor(0, 0, 0, 0.6)
      g.draw(img, x + 21, cy + 1, 0, sc, sc, ox, oy)
      g.setColor(1, 1, 1, 1)
      g.draw(img, x + 20, cy, 0, sc, sc, ox, oy)
    else
      local s1 = nil
      for _, s in ipairs(p.deployedTroops or {}) do
        if s.selected and s.reconPistolTag then s1 = s break end
      end
      local pw = s1 and squad.PISTOL[s1.reconPistolTag]
      if pw then SQ.drawWeaponSprite(g, pw, pw.tag, x + 12, cy, 0.8) end
    end
    g.setFont(font(16))
    local text = (pistols == armed) and 'pistol' or ('x' .. mags)
    local red = mags == 0
    outlinedText(g, text, x + (img and 44 or 30), cy - 9, 80, 'left', 1, red and 0.35 or 1, red and 0.3 or 1, 1)
  end
  if shrink then g.pop() end
end

-- HUD line: what the selected soldiers carry
function squad.kitHud(p)
  local mk, wp, cs, v40 = 0, 0, 0, 0
  local f, sm, mi, c4, he, law, any = 0, 0, 0, 0, 0, 0, false
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.selected and s.faction == 'allied' and num(s.dead, 0) == 0 then
      any = true
      v40 = v40 + num(s.reconV40,0)
      cs = cs + num(s.reconM7A3CS,0)
      wp = wp + num(s.reconM34WP,0)
      mk = mk + num(s.reconMK3A2,0)
      law = law + num(s.bazooka,0)
      he = he + num(s.reconHE40,0)
      c4 = c4 + num(s.reconC4, 0)
      f, sm, mi = f + num(s.frags, 0), sm + num(s.smoke, 0), mi + num(s.reconMines, 0)
    end
  end
  if not any then return nil end
  return string.format('G frag %d   C smoke %d   B mine %d   X C4 %d', f, sm, mi, c4)..(he>0 and '   V 40mm '..he or '')
    ..(v40>0 and '   Y V40 '..v40 or '')
    ..(mk>0 and '   H MK3A2 '..mk or '')..(wp>0 and '   J M34WP '..wp or '')
    ..(cs>0 and '   U M7A3 CS '..cs or '')..(law>0 and '   L M72 '..law or '')
end

end
local modalTarget, modalAction; do  -- src/ui/squad_modals.lua
-- equipment folder layout. Left page: the items as a grid of tiles (4 a
-- row, room for 24; hover for details on the right page, click to add),
-- then the soldier's carried slots (click to take out).
SQ.KIT_LABEL_Y = 474
function SQ.tileRect(i)
  return 296 + ((i - 1) % 4) * 82, 175 + math.floor((i - 1) / 4) * 49, 78, 47
end
function SQ.slotRect(i)
  return 305 + (i - 1) * 80, 500, 70, 70
end
SQ.equipMsg, SQ.equipMsgT = nil, 0

function modalTarget(mx, my)
  if squadModal == 'customize' then
    if inRect(mx, my, SQ.HF_CLOSE.x, SQ.HF_CLOSE.y, SQ.HF_CLOSE.w, SQ.HF_CLOSE.h) then return 'close' end
    if not inRect(mx, my, SQ.HF.x - 18, SQ.HF.y, SQ.HF.w + 18, SQ.HF.h) then return 'close' end
  else
    if inRect(mx, my, SQ.MF_CLOSE.x, SQ.MF_CLOSE.y, SQ.MF_CLOSE.w, SQ.MF_CLOSE.h) then return 'close' end
    if not inRect(mx, my, SQ.MF.x, SQ.MF.y - 18, SQ.MF.w, SQ.MF.h + 18) then return 'close' end
  end
  if squadModal == 'weapons' then
    for i = 1, #RECON_WEAPONS do
      local x, y, cw, ch = SQ.cardRect(i)
      if inRect(mx, my, x, y, cw, ch) then return 'card:' .. i end
    end
    if inRect(mx, my, SQ.CUSTOM_BTN.x, SQ.CUSTOM_BTN.y, SQ.CUSTOM_BTN.w, SQ.CUSTOM_BTN.h) then return 'customize' end
    if inRect(mx, my, SQ.MAG_DN.x, SQ.MAG_DN.y, SQ.MAG_DN.w, SQ.MAG_DN.h) then return 'magdn' end
    if inRect(mx, my, SQ.MAG_UP.x, SQ.MAG_UP.y, SQ.MAG_UP.w, SQ.MAG_UP.h) then return 'magup' end
  elseif squadModal == 'pistols' then
    for i = 1, #squad.pistolsUnlocked() do
      local x, y, cw, ch = SQ.cardRect(i)
      if inRect(mx, my, x, y, cw, ch) then return 'pcard:' .. i end
    end
  elseif squadModal == 'customize' then
    local _, cur = soldierWeapon(focused())
    for r, row in ipairs(SQ.customRows(cur)) do
      for i in ipairs(row.options) do
        local x, y, bw, bh = SQ.optRect(r, i)
        if inRect(mx, my, x, y, bw, bh) then return 'opt:' .. r .. ':' .. i end
      end
    end
    if inRect(mx, my, SQ.BACK2.x, SQ.BACK2.y, SQ.BACK2.w, SQ.BACK2.h) then return 'back' end
  elseif squadModal == 'equipment' then
    for i = 1, #squad.ITEMS do
      local x, y, w, h = SQ.tileRect(i)
      if inRect(mx, my, x, y, w, h) then return 'item:' .. i end
    end
    for i = 1, squad.KIT_MAX do
      local x, y, w, h = SQ.slotRect(i)
      if inRect(mx, my, x, y, w, h) then return 'slot:' .. i end
    end
  end
  return nil
end

function modalAction(t)
  local dude = focused()
  if not dude or not t then return end
  local rw, cur = soldierWeapon(dude)
  if t == 'close' then
    squadModal = nil
    playSound('paperGrab')
  elseif t == 'customize' then
    squadModal = 'customize'
    playSound('paperSound')
  elseif t == 'back' then
    squadModal = 'weapons'
    playSound('paperSound')
  elseif t:match('^card:') then
    local w = RECON_WEAPONS[tonumber(t:sub(6))]
    if w and w ~= cur then
      dude.reconWeapon = { base = w.tag, rounds = w.defaultMag }
      dude.reconMags = nil                          -- the new weapon's usual load
    end
    playSound('weaponInspect' .. love.math.random(1, 5))
  elseif t:match('^pcard:') then
    local w = squad.pistolsUnlocked()[tonumber(t:sub(7))]
    if w then dude.reconPistol = w.tag end
    playSound('weaponInspect' .. love.math.random(1, 5))
  elseif t == 'magdn' or t == 'magup' then
    local n = squad.mags(dude) + (t == 'magup' and 1 or -1)
    if n >= 0 and n <= squad.magsMax(dude) then
      dude.reconMags = n
      playSound(t == 'magup' and ('magIn' .. love.math.random(1, 5)) or ('magPouch' .. love.math.random(1, 4)))
    else
      playSound('neg' .. love.math.random(1, 15))
    end
  elseif t:match('^item:') then
    local it = squad.ITEMS[tonumber(t:sub(6)) or 0]
    if it then
      local ok, why = squad.addItem(dude, it.id)
      if ok then
        playSound('magPouch' .. love.math.random(1, 4))
        log(string.format('%s carries: %s', tostring(dude.name), table.concat(squad.kit(dude), ', ')))
      else
        SQ.equipMsg, SQ.equipMsgT = why, love.timer.getTime() + 2
        playSound('neg' .. love.math.random(1, 15))
      end
    end
  elseif t:match('^slot:') then
    local kit = squad.kit(dude)
    local i = tonumber(t:sub(6))
    if kit[i] then
      table.remove(kit, i)
      playSound('weaponInspect' .. love.math.random(1, 5))
    end
  elseif t:match('^opt:') then
    local r, i = t:match('^opt:(%d+):(%d+)$')
    local row = SQ.customRows(cur)[tonumber(r)]
    local o = row and row.options[tonumber(i)]
    if o then
      local need=squad.optionLock(cur,row.key,o)
      if need then toast('Kill card required - '..squad.CARD[need].title) return end
      if row.key == 'rounds' then
        rw.rounds = o.rounds
        playSound('magIn' .. love.math.random(1, 5))
      else
        rw[row.key] = o.id
        playSound('weaponInspect' .. love.math.random(1, 5))
      end
      log(string.format('%s: %s, %s', tostring(dude.name), cur.name, SQ.setupText(cur, rw)))
    end
  end
end

end
do  -- src/ui/career.lua
-- ---- career (the dog tags on the table) ----------------------------------
-- Kept in the profile (p.reconCareer), separate from vanilla's campaign and
-- classic careers; the XP bar uses the campaign's rank art and thresholds
-- (vanilla nextLevel). Career XP: 500 a patrol, 100 a kill.
function squad.career(p)
  if type(p.reconCareer) ~= 'table' then p.reconCareer = {} end
  local c = p.reconCareer
  c.tours = math.max(1, num(c.tours, 1))
  c.wins=num(c.wins,num(p.reconStreak,0))
  for _, k in ipairs({ 'patrols', 'radio', 'kills', 'xp', 'spots', 'positions', 'tracks', 'searches', 'intelRecovered' }) do c[k] = num(c[k], 0) end
  c.rank = math.max(1, num(c.rank, 1))
  if type(c.name) ~= 'string' or c.name == '' then c.name = 'Player' end
  if type(c.ribbons) ~= 'table' then c.ribbons = {} end
  return c
end

-- a mission over: patrols, kills, radio calls, XP (and rank) for the career
function squad.addPatrol(p, kills, radioCalls, gained)
  local c = squad.career(p)
  gained = num(gained, 0)
  c.patrols = c.patrols + 1
  c.kills = c.kills + kills
  c.radio = c.radio + radioCalls
  return squad.addCareerXP(p,gained)
end

function squad.addCareerXP(p,gained)
  local c=squad.career(p)
  c.xp = c.xp + gained
  local was = c.rank
  while type(nextLevel) == 'function' and c.rank < 13 and c.xp >= num(nextLevel(c.rank), math.huge) do
    c.rank = c.rank + 1
  end
  -- a memo for each new rank (+5 merit each)
  for r = was + 1, c.rank do
    local ok, err = pcall(function() squad.MEMO.add(p, squad.MEMO.promotion(p, r)) end)
    if not ok then log('Promotion memo error: ' .. tostring(err)) end
  end
  return gained
end

-- the mission ends once nobody of the squad is left on the map alive
-- (flown out by dust off / medevac, or dead), 3 s after that
function squad.checkMissionOver(dt)
  local sess = session
  if not sess or not sess.started then return end
  for _, pair in ipairs(sess.refs or {}) do
    local f = pair.field
    if not f.reconExtracted and not f.reconEvacuated and num(f.dead, 0) == 0 and num(f.health, 0) > 0
      and (num(f.health, 0) >= squad.MED.DOWN or f.reconAboard) then
      squad.overT = nil
      return
    end
  end
  squad.overT = (squad.overT or 3) - (dt or 0)
  if squad.overT <= 0 then
    squad.overT = nil
    pendingLeave = true
  end
end

-- typing the player's name on the career page
function squad.endNameEdit(keep)
  local t = SQ.nameEdit
  SQ.nameEdit = nil
  if keep and t then
    t = t:gsub('^%s+', ''):gsub('%s+$', '')
    local p = currentPlayer()
    if p and t ~= '' then squad.career(p).name = t end
  end
end

function squad.nameKey(key)
  if not SQ.nameEdit then return false end
  if key == 'return' or key == 'kpenter' then squad.endNameEdit(true)
  elseif key == 'escape' then squad.endNameEdit(false)
  elseif key == 'backspace' then
    local t = SQ.nameEdit
    local cut = #t
    while cut > 0 do
      local b = t:byte(cut)
      cut = cut - 1
      if b < 0x80 or b >= 0xC0 then break end   -- start of a UTF-8 character
    end
    SQ.nameEdit = t:sub(1, cut)
  end
  return true
end

function squad.nameText(text)
  if not SQ.nameEdit then return false end
  if #SQ.nameEdit + #text <= 24 then SQ.nameEdit = SQ.nameEdit .. text end
  return true
end

end
do  -- src/ui/reset_profile.lua
-- ---- Reset profile -------------------------------------------------------------
SQ.RESET_BTN = { x = 1030, y = 632, w = 196, h = 36 }
SQ.RESET_BOX = { x = 390, y = 230, w = 500, h = 240 }
SQ.RESET_YES = { x = 430, y = 410, w = 190, h = 40 }
SQ.RESET_NO = { x = 660, y = 410, w = 190, h = 40 }
function squad.drawResetAsk(g, mx, my)
  local B = SQ.RESET_BOX
  g.setColor(0, 0, 0, 0.55)
  g.rectangle('fill', 0, 0, 1280, 720)
  g.setColor(0, 0, 0, 0.4)
  g.rectangle('fill', B.x + 8, B.y + 8, B.w, B.h)
  g.setColor(0.93, 0.91, 0.83, 1)
  g.rectangle('fill', B.x, B.y, B.w, B.h)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(26))
  g.printf('Reset your Recon profile?', B.x, B.y + 24, B.w, 'center')
  g.setFont(typeFont(17))
  g.printf('Your career, rank, merit, roster, weapons, cards, memos, heat and intel start over. '
    .. 'This cannot be undone.', B.x + 30, B.y + 72, B.w - 60, 'center')
  for _, it in ipairs({ { SQ.RESET_YES, 'Reset', true }, { SQ.RESET_NO, 'Cancel', false } }) do
    local r = it[1]
    local hot = inRect(mx, my, r.x, r.y, r.w, r.h)
    g.setColor(it[3] and (hot and 0.66 or 0.52) or (hot and 0.30 or INK2[1]), it[3] and 0.08 or (hot and 0.22 or INK2[2]),
      it[3] and 0.06 or (hot and 0.05 or INK2[3]), 1)
    g.setLineWidth(2)
    g.rectangle('line', r.x, r.y, r.w, r.h)
    g.setLineWidth(1)
    g.setFont(typeFont(22))
    g.printf(it[2], r.x, r.y + 8, r.w, 'center')
  end
end

-- everything the mod keeps in the profile (every recon* field) goes
function squad.resetProfile(p)
  squad.RIB.run=0
  if not p then return end
  local keys = {}
  for k in pairs(p) do if type(k) == 'string' and k:match('^recon') then keys[#keys + 1] = k end end
  for _, k in ipairs(keys) do p[k] = nil end
  R.selMission, R.objective, R.plan = nil, nil, nil
  desk.mapImage = nil
  REPORT.pending, REPORT.cur, REPORT.kc = nil, nil, nil
  squadFocus, squadHover = 1, nil
  pcall(squad.syncWeapons, p)
  log('Recon profile reset (' .. #keys .. ' fields).')
end

-- a click on the career page while the confirmation is up: true when handled
function squad.resetClick(mx, my)
  if SQ.resetAsk then
    local Y, N = SQ.RESET_YES, SQ.RESET_NO
    if inRect(mx, my, Y.x, Y.y, Y.w, Y.h) then
      SQ.resetAsk = nil
      squad.resetProfile(currentPlayer())
      playSound('paperGrab')
      toast('Recon profile reset.')
      desk.screen = nil
    elseif inRect(mx, my, N.x, N.y, N.w, N.h) then
      SQ.resetAsk = nil
      playSound('paperSound')
    end
    return true
  end
  local b = SQ.RESET_BTN
  if inRect(mx, my, b.x, b.y, b.w, b.h) then
    SQ.resetAsk = true
    playSound('paperSound')
    return true
  end
  return false
end

end
do  -- src/campaign/ribbons.lua
-- Original career IDs. Frame 1 of Flash sprite 1417 is the empty slot.
local RB={list={},byID={},run=0}
squad.RIB=RB
local function ribbon(id,name,goal,reward,threshold)
  local entry={id=id,name=name,goal=goal,reward=reward,wins=threshold}
  RB.list[#RB.list+1]=entry
  RB.byID[id]=entry
end
local combatReward='+1 base CBT for every Ranger'
ribbon(1,'First Patrol','Return with the whole chalk unharmed.',combatReward)
for _,row in ipairs({{2,'Basic',5},{3,'Advanced',10},{4,'Expert',20},{13,'Master',50},{5,'Elite',100}}) do
  ribbon(row[1],row[2]..' Recon Operations','Win '..row[3]..' missions.',combatReward,row[3])
end
ribbon(6,'Silent Ops','Cover 50% of the AO without being spotted.','25% chance to avoid movement noise')
ribbon(7,'Tactical Observation','Capture 5 targets in one focused photo.','Quick Acquisition Lens')
ribbon(11,'Jungle Warfare','Reach 99% map coverage.','Green Beret')
ribbon(14,'Path Finders','Win with no friendly tracks left behind.','Ho Chi Minh Sandals')
ribbon(16,'Night Ops','Kill 25 enemies at night.','AN/PVS-2 Starlight Scope')
ribbon(17,'EOD','Defuse 10 mines.','EOD Kit')
ribbon(18,'Dedication','Win 3 missions in a row in one session.','+5 base health for every Ranger')

function RB.has(p,id)
  local c=p and p.reconCareer
  return c and c.ribbons and c.ribbons['r'..id]==true
end

-- Persist applied deltas on each roster entry so loading, healing and
-- recruiting cannot compound rewards or reset spent skill points.
function RB.apply(p,d)
  if not alive(d) then return end
  local cbt=0
  for _,id in ipairs({1,2,3,4,13,5}) do if RB.has(p,id) then cbt=cbt+1 end end
  local delta=cbt-num(d.reconRibbonCBT,0)
  if delta~=0 then d.skill=num(d.skill,30)+delta d.reconRibbonCBT=cbt end
  if RB.has(p,18) and not d.reconRibbonHealth then
    d.maxHealth=num(d.maxHealth,100)+5
    d.health=math.min(d.maxHealth,num(d.health,100)+5)
    d.reconRibbonHealth=true
  end
end

function RB.finish(saved,success,coverage)
  local p,m=saved.profile,R.mission or {}
  local c=squad.career(p)
  if saved.aborted then RB.run=0 return {} end
  RB.run=success and RB.run+1 or 0
  c.wins=num(c.wins,0)+(success and 1 or 0)
  c.nightKills=num(c.nightKills,0)+num(m.nightKills,0)
  c.defused=num(c.defused,0)+num(m.defused,0)
  c.bestPhoto=math.max(num(c.bestPhoto,0),num(m.bestPhoto,0))
  local earned={}
  local clean=#saved.refs>0
  for _,pair in ipairs(saved.refs) do
    local f=pair.field
    if num(pair.lost,0)>0 or not f.reconExtracted or num(f.health,0)<num(f.maxHealth,100) or not alive(f) then clean=false end
  end
  saved.tracksLeft=0
  for _,tr in ipairs(R.tracks or {}) do
    if not tr.gone then saved.tracksLeft=saved.tracksLeft+1 end
  end
  local ready={[1]=clean,[6]=coverage>=50 and not m.squadSpotted,[7]=c.bestPhoto>=5,
    [11]=coverage>=99,[14]=success and saved.tracksLeft==0,[16]=c.nightKills>=25,[17]=c.defused>=10,[18]=RB.run>=3}
  for _,r in ipairs(RB.list) do
    if not RB.has(p,r.id) and (ready[r.id] or r.wins and c.wins>=r.wins) then
      c.ribbons['r'..r.id]=true
      earned[#earned+1]=r.id
    end
  end
  return earned
end
end
do  -- src/ui/career_page.lua
local function careerInk(g,text,x,y,size,width,center)
  local face=squad.fileType(g)
  g.setFont(face)
  local sx=math.min(size/12.6,width/math.max(1,face:getWidth(text)))
  local offset=center and (width-face:getWidth(text)*sx)/2 or 0
  g.print(text,x+offset,y,0,sx,size/11)
end
function squad.drawCareer(g)
  local tex = textures()
  local p = currentPlayer()
  if not p then return end
  local c = squad.career(p)
  local mx, my = love.mouse.getPosition()
  g.setColor(1, 1, 1, 1)
  g.draw(tex.left, 0, 0, 0, 10, 10)
  g.draw(tex.right, 605, 0, 0, 10, 10)
  g.setColor(0.42, 0.40, 0.34, 1)
  g.rectangle('fill', 590, 0, 15, 720)
  g.setColor(0.30, 0.28, 0.24, 1)
  g.rectangle('fill', 0, 0, 1280, 12)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  careerInk(g,'Career',18,24,26,300)
  -- the commander's photo, black and white
  local px, py, pw, ph = 175, 46, 240, 270
  g.setColor(0, 0, 0, 0.25)
  g.rectangle('fill', px + 6, py + 6, pw, ph)
  g.setColor(0.94, 0.93, 0.88, 1)
  g.rectangle('fill', px, py, pw, ph)
  g.setColor(0.70, 0.68, 0.62, 1)
  g.rectangle('line', px + 0.5, py + 0.5, pw - 1, ph - 1)
  g.setColor(0.18, 0.18, 0.18, 1)
  g.rectangle('fill', px + 20, py + 20, pw - 40, pw - 40)
  if not SQ.gray then
    local ok, sh = pcall(love.graphics.newShader, [[
      vec4 effect(vec4 c, Image t, vec2 tc, vec2 sc) {
        vec4 p = Texel(t, tc) * c;
        float l = dot(p.rgb, vec3(0.299, 0.587, 0.114));
        return vec4(l, l, l, p.a);
      }]])
    SQ.gray = ok and sh or false
  end
  local base = rawget(_G, 'faceBase')
  if type(base) == 'userdata' then
    local s = (pw - 40) / math.max(base:getWidth(), base:getHeight())
    local fx, fy = px + 20, py + 20
    if SQ.gray then g.setShader(SQ.gray) end
    g.setColor(1, 1, 1, 1)
    for _, part in ipairs({ { 'faceBase' }, { 'face_eyes', p.eyes }, { 'face_nose', p.nose }, { 'face_mouth', p.mouth }, { 'face_hair', p.hair } }) do
      local im = rawget(_G, part[2] and (part[1] .. tostring(part[2])) or part[1])
      if type(im) == 'userdata' then g.draw(im, fx, fy, 0, s, s) end
    end
    g.setShader()
  end
  -- caption: the career rank's name and the player's name (click the name to change it)
  local rankName = type(rankTell) == 'function' and rankTell(c.rank) or 'Commanding'
  local name = c.name
  if SQ.nameEdit then name = SQ.nameEdit .. ((love.timer.getTime() % 1 < 0.5) and '_' or ' ') end
  local f=squad.fileType(g)
  if not f:hasGlyphs(name) then f=typeFont(16) end
  g.setFont(f)
  local left = tostring(rankName) .. ' '
  local w1, w2 = f:getWidth(left), f:getWidth(name)
  local sx=math.min(f==squad.fileFont and 1.25 or 1,510/math.max(1,w1+w2))
  w1,w2=w1*sx,w2*sx
  local tx = px + (pw - w1 - w2) / 2
  local ty = py + pw - 8
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.print(left,tx,ty,0,sx,sx)
  local hot = inRect(mx, my, tx + w1 - 2, ty - 2, w2 + 4, f:getHeight()*sx + 4)
  if SQ.nameEdit then
    g.setColor(0.98, 0.95, 0.80, 1)
    g.rectangle('fill', tx + w1 - 2, ty - 2, w2 + 4, f:getHeight()*sx + 4)
  elseif hot then
    g.setColor(0.30, 0.22, 0.05, 1)
    g.line(tx + w1, ty + f:getHeight()*sx, tx + w1 + w2, ty + f:getHeight()*sx)
  end
  g.setColor(hot and 0.30 or INK2[1], hot and 0.22 or INK2[2], hot and 0.05 or INK2[3], 1)
  g.print(name,tx+w1,ty,0,sx,sx)
  SQ.nameRect = { tx + w1 - 2, ty - 2, math.max(w2, 40) + 4, f:getHeight()*sx + 4 }
  -- rank and XP bar (campaign art and thresholds)
  local rank = c.rank
  local icon = rawget(_G, 'playerRank' .. rank)
  local by = 370
  if type(icon) == 'userdata' then
    g.setColor(1, 1, 1, 1)
    g.draw(icon, 295, by, 0, 1, 1, icon:getWidth() / 2, icon:getHeight() / 2)
  end
  local lo = type(nextLevel) == 'function' and num(nextLevel(rank - 1), 0) or 0
  local hi = type(nextLevel) == 'function' and num(nextLevel(rank), lo + 1) or lo + 1
  local frac = clamp((c.xp - lo) / math.max(1, hi - lo), 0, 1)
  local bx, bw, bly = 145, 300, by + 50
  g.setLineWidth(4)
  g.setColor(0, 0, 0, 1)
  g.line(bx, bly, bx + bw, bly)
  g.setColor(0, 1, 0, 1)
  if frac > 0 then g.line(bx, bly, bx + bw * frac, bly) end
  g.setLineWidth(1)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  careerInk(g,string.format('%d / %d XP', math.floor(c.xp - lo), math.floor(hi - lo)), bx, bly + 8, 15,bw,true)
  local hover,earned=nil,0
  for i,entry in ipairs(squad.RIB.list) do
    local x=60+((i-1)%7)*74
    local y=501+math.floor((i-1)/7)*33
    local awarded=squad.RIB.has(p,entry.id)
    if awarded then earned=earned+1 end
    local over=not SQ.resetAsk and inRect(mx,my,x-2,y-2,70,29)
    if over then hover=entry end
    g.setColor(.2,.16,.08,over and .95 or .38)
    g.rectangle('fill',x-1,y-1,68,27)
    local rib=rawget(_G,'reconRibbon'..entry.id)
    if type(rib)=='userdata' then
      rib:setFilter('nearest','nearest')
      g.setColor(1,1,1,awarded and 1 or (over and .60 or .20))
      g.draw(rib,x,y,0,66/rib:getWidth(),25/rib:getHeight())
    end
  end
  g.setColor(INK2[1],INK2[2],INK2[3],1)
  careerInk(g,'Ribbons   '..earned..' / 13',60,467,20,335)
  careerInk(g,'Missions won  '..num(c.wins,0),400,470,15,169)
  if hover then
    local won=squad.RIB.has(p,hover.id)
    careerInk(g,hover.name..(won and '   /   AWARDED' or '   /   LOCKED'),60,571,18,510)
    careerInk(g,hover.goal,60,600,16,510)
    g.setColor(.21,.29,.09,1)
    careerInk(g,'Reward   '..hover.reward,60,625,16,510)
  else
    careerInk(g,'Point at a ribbon to see its requirements and reward.',60,575,15,510)
    careerInk(g,'Night kills  '..num(c.nightKills,0)..'     Mines defused  '..num(c.defused,0),60,605,16,510)
    careerInk(g,'Best photo  '..num(c.bestPhoto,0)..'     Session streak  '..squad.RIB.run,60,631,16,510)
  end
  -- right page: stats
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  careerInk(g,'Stats',650,24,26,350)
  local avg = c.patrols > 0 and string.format('%.1f', c.kills / c.patrols) or '0'
  local rows = { { 'Tours:', c.tours }, { 'Patrols:', c.patrols }, { 'Radio:', c.radio }, { 'Kills:', c.kills }, { 'Avg. kills:', avg },
    { 'Enemies spotted:', c.spots }, { 'Positions discovered:', c.positions },
    { 'Tracks discovered:', c.tracks }, { 'Objects searched:', c.searches },
    { 'Intel recovered:', c.intelRecovered }, { 'Intel balance:', math.floor(num(p.reconIntel, 50)) }, { 'Merit:', squad.MEMO.merit(p) } }
  for i, r in ipairs(rows) do
    local y = 90 + (i - 1) * 40
    careerInk(g,r[1],660,y,21,312)
    careerInk(g,tostring(r[2]),990,y,21,230)
    g.setColor(0.55, 0.50, 0.40, 0.6)
    g.line(660, y + 32, 1230, y + 32)
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
  end
  -- Reset profile (bottom right), and its confirmation
  local b = SQ.RESET_BTN
  local hotR = not SQ.resetAsk and inRect(mx, my, b.x, b.y, b.w, b.h)
  g.setColor(hotR and 0.66 or 0.52, 0.08, 0.06, 1)
  g.setLineWidth(2)
  g.rectangle('line', b.x, b.y, b.w, b.h)
  g.setLineWidth(1)
  careerInk(g,'Reset profile',b.x,b.y+7,18,b.w,true)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  if SQ.resetAsk then squad.drawResetAsk(g, mx, my) end
  local cl = FOLDER.close
  g.setColor(inRect(mx, my, cl.x, cl.y, cl.w, cl.h) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(7)
  g.line(cl.x + 6, cl.y + 6, cl.x + cl.w - 6, cl.y + cl.h - 6)
  g.line(cl.x + cl.w - 6, cl.y + 6, cl.x + 6, cl.y + cl.h - 6)
  g.setLineWidth(1)
end

end
do  -- src/campaign/medals.lua
-- Flash DefineSprite_1600 frame = medal ID + 1. Save IDs only.
local MedalOps={}
squad.MEDALS=MedalOps
MedalOps.def={
 [1]={'Gallantry Medal','Adds 10 percentage points to the holder\'s stabilization rolls.'},
 [2]={'Bravery Medal','Action and aiming timers run 15% faster.'},
 [3]={'Lone Survivor Medal','One extra veteran save each patrol. Stacks with Medal of Honor.'},
 [4]={'Covert Operations Medal','10% chance to evade an enemy sighting check.'},
 [5]={'Interdiction Medal','+10% destroyed asset XP if above 25 HP on return. Stacks across Rangers.'},
 [6]={'Meritorious Service Medal','+4% patrol XP per deployed holder. Two holders give +8%.'},
 [8]={'Purple Heart','Heals 1 additional HP each campaign day. Award to a survivor below 25 HP.'},
 [10]={'Medal of Honor','One extra veteran save each patrol. Stacks with Lone Survivor.'},
 [16]={'Bronze Star','+3 permanent combat skill. Stacks with Silver Star.'},
 [17]={'Silver Star','+5 permanent combat skill. Stacks with Bronze Star.'}
}
function MedalOps.has(d,id)
 if d and d.reconMedals then
  for _,v in ipairs(d.reconMedals) do if v==id then return true end end
 end
 return false
end
function MedalOps.combat(d)
 return (MedalOps.has(d,16) and 3 or 0)+(MedalOps.has(d,17) and 5 or 0)
end
function MedalOps.deploy(f,d)
 f.reconMedals=d.reconMedals
 local extra=(MedalOps.has(d,3) and 1 or 0)+(MedalOps.has(d,10) and 1 or 0)
 if extra>0 then
  f.maxSave=num(f.maxSave,num(f.save,0))+extra
  f.save=num(f.save,0)+extra
 end
end
function MedalOps.timers(refs,dt)
 for _,pair in ipairs(refs or {}) do
  local f=pair.field
  if MedalOps.has(f,2) and not f.reconAboard then
   if num(f.actionTimer,0)>0 then f.actionTimer=f.actionTimer-dt*.15 end
   if (f.state=='aim' or f.state=='proneAim') and num(f.stateTimer,0)>0 then f.stateTimer=f.stateTimer-dt*.15 end
  end
 end
end
function MedalOps.bonuses(refs)
 local inter,service=0,0
 for _,pair in ipairs(refs or {}) do
  local f=pair.field
  if MedalOps.has(f,6) then service=service+4 end
  if MedalOps.has(f,5) and not f.reconLeftBehind and num(f.dead,0)==0 and num(f.health,0)>25 then inter=inter+10 end
 end
 return inter,service
end
function MedalOps.eligible(s,id)
 return s.ref and not s.status and not MedalOps.has(s.ref,id) and (id~=8 or s.health<25)
end
local function possible(r,id)
 for _,s in ipairs(r.soldiers) do if MedalOps.eligible(s,id) then return true end end
end
function MedalOps.roll(r,m,saved)
 r.offers={}
 if saved.aborted then return end
 local deaths,saves=0,0
 for _,pair in ipairs(saved.refs or {}) do
  local f=pair.field
  if num(f.dead,0)~=0 or num(f.health,1)<=0 then deaths=deaths+1 end
  saves=saves+num(f.reconSaves,0)
 end
 local function offer(id,score,n)
  if love.math.random(0,n-1)<score and possible(r,id) then table.insert(r.offers,id) end
 end
 local kills=num(r.objective and r.objective.kills,r.killed)
 offer(1,saves,100)
 offer(16,kills,100)
 offer(17,kills,200)
 offer(10,kills,300)
 for _,s in ipairs(r.soldiers) do if MedalOps.eligible(s,8) then table.insert(r.offers,8) end end
 offer(2,num(m.enemyShots,0),500)
 offer(5,num(m.assets,0)*5,100)
 if not m.squadSpotted and m.time>0 then offer(4,r.stealth/10,100) end
 offer(6,num(r.profile.reconStreak,0),100)
 if deaths==3 and #r.soldiers==4 then offer(3,kills,100) end
end
local function medalSlot(r,i)
 return 295-#r.offers*20+(i-1)*40,661
end
function MedalOps.click(r,mx,my)
 r.confirmSkip=nil
 for i in ipairs(r.offers or {}) do
  local x,y=medalSlot(r,i)
  if inRect(mx,my,x,y,39,52) then
   if r.pick==i then r.pick=nil else r.pick=i end
   return true
  end
 end
 if not r.pick then return false end
 local id=r.offers[r.pick]
 for i,s in ipairs(r.soldiers) do
  local x,y,w,h=REPORT.cell(i)
  if inRect(mx,my,x,y,w,h+60) and MedalOps.eligible(s,id) then
   local d=s.ref
   d.reconMedals=d.reconMedals or {}
   table.insert(d.reconMedals,id)
   if id==16 or id==17 then d.skill=num(d.skill,30)+(id==16 and 3 or 5) end
   table.remove(r.offers,r.pick)
   r.pick=nil
   pcall(squad.SAVE.save,'soldier medal')
   return true
  end
 end
 return true
end
local function medalIcon(g,id,x,y,h)
 local img=rawget(_G,'reconMedal'..id)
 if img then
  g.setColor(1,1,1,1)
  local scale=h/img:getHeight()
  g.draw(img,math.floor(x-img:getWidth()*scale/2+.5),y,0,scale,scale)
 end
end
function MedalOps.strip(g,d,x,y,w,mx,my,h)
 local list=d and d.reconMedals
 if not list or #list==0 then return end
 h=h or 28
 local step=math.min(w/#list,math.ceil(h*.8))
 local first=x+(w-step*#list)/2
 local hot
 for i,id in ipairs(list) do
  local left=first+step*(i-1)
  medalIcon(g,id,left+step/2,y,h)
  if inRect(mx,my,left,y,step,h) then hot=id end
 end
 return hot
end
function MedalOps.tray(g,r,mx,my)
 local id=r.pick and r.offers[r.pick]
 local hint='Click a soldier for his stats'
 if r.confirmSkip then hint='Close again to forfeit unassigned medals.'
 elseif id then hint=MedalOps.def[id][1]..'  /  Click a highlighted Ranger'
 elseif r.offers and #r.offers>0 then hint='Select a medal, then click a Ranger to award it.' end
 g.setColor(.24,.19,.12,1)
 g.setFont(typeFont(15))
 g.printf(hint,4,638,582,'center')
 local hot
 for i,v in ipairs(r.offers or {}) do
  local x,y=medalSlot(r,i)
  local over=inRect(mx,my,x,y,39,52)
  if over then hot=v end
  g.setColor(.2,.18,.09,r.pick==i and .42 or over and .25 or .09)
  g.rectangle('fill',x,y,38,52)
  medalIcon(g,v,x+19,y+2,47)
 end
 return hot
end
function MedalOps.tip(g,id,mx,my)
 if not id then return end
 local def=MedalOps.def[id]
 local font=typeFont(15)
 local _,rows=font:getWrap(def[2],302)
 local h=43+#rows*font:getHeight()
 local x,y=clamp(mx-160,8,950),my-h-12
 if y<8 then y=my+20 end
 g.push('all')
 g.setColor(.1,.12,.08,.98) g.rectangle('fill',x,y,324,h)
 g.setFont(typeFont(18)) g.setColor(.97,.81,.41,1) g.print(def[1],x+10,y+6)
 g.setFont(font) g.setColor(.97,.94,.83,1) g.printf(def[2],x+10,y+31,302,'left')
 g.pop()
end
end
do  -- src/campaign/reports.lua
-- ---------------------------------------------------------------------------
-- After-action report (the old Recon flash game's patrol report): opens on
-- the table when a mission ends. Left page: the four soldiers (health, KIA or
-- MIA, medals won on the patrol; click one for his patrol stats). Right page:
-- Mission successful / failed, hostiles observed (rice hats) and killed
-- (skulls) typed out, Coverage / Stealth / Heat circles and the XP earned.
--   Coverage: each map sector is cut in 4 (10 x 10 cells); every cell a
--     soldier walks into is 1% (100 XP a %).
--   Stealth: share of the time on the ground with no shots fired nearby
--     (the game's gun tension) and no soldier spotted.
--   Heat: +1 an enemy killed, -2 a calendar day (also on the table's Heat).
-- ---------------------------------------------------------------------------
REPORT.GRID = 10
REPORT.HAT, REPORT.SKULL = 'reconReport_hat', 'reconReport_skull'
REPORT.STATS = { { 'Bullets fired', 'shots' }, { 'Hits', 'hits' }, { 'Health lost', 'lost' }, { 'Kills', 'kills' },
  { 'Distance walked', 'walked', ' px' }, { 'Spots', 'spots' }, { 'Radio calls', 'radio' },
  { 'Positions discovered', 'positions' }, { 'Tracks discovered', 'tracks' },
  { 'Objects searched', 'searches' }, { 'Intel recovered', 'intelRecovered' } }

-- Blood and dirt on the M map: one more pixel stain for every 10 damage the
-- squad has taken on this mission (up to 60), on a canvas the size of the
-- sheet, made again only when another stain is due.
function REPORT.drawStains(g)
  local sess = session
  if not sess or not sess.refs then return end
  local lost = 0
  for _, pair in ipairs(sess.refs) do lost = lost + num(pair.lost, 0) end
  local level = math.min(60, math.floor(lost / 10))
  if level <= 0 then return end
  sess.stainSeed = sess.stainSeed or love.math.random(1, 999999)
  if REPORT.stainLevel ~= level or REPORT.stainSeed ~= sess.stainSeed or not REPORT.stainArt then
    if REPORT.stainArt then pcall(function() REPORT.stainArt:release() end) end
    local W, H, C = MAP.pw, MAP.ph, 3
    local canvas = love.graphics.newCanvas(W, H)
    canvas:setFilter('nearest', 'nearest')
    g.push('all')
    g.setCanvas(canvas)
    g.clear(0, 0, 0, 0)
    g.origin()
    for i = 1, level do
      local rng = love.math.newRandomGenerator(sess.stainSeed + i * 7919)
      local blood = rng:random() < 0.6
      local cx, cy = 14 + rng:random() * (W - 28), 14 + rng:random() * (H - 28)
      local r = blood and (6 + rng:random() * 15) or (8 + rng:random() * 20)
      local sx = blood and 1 or (1 + rng:random() * 0.8)        -- dirt: smudged sideways
      local col = blood and { 0.42, 0.04, 0.03 } or { 0.33, 0.25, 0.14 }
      local base = blood and 0.55 or 0.32
      for y = math.floor((cy - r) / C), math.floor((cy + r) / C) do
        for x = math.floor((cx - r * sx) / C), math.floor((cx + r * sx) / C) do
          local dx, dy = (x * C - cx) / sx, y * C - cy
          local d = math.sqrt(dx * dx + dy * dy) / r
          local n = love.math.noise(x * 0.23 + i * 3.1, y * 0.23 + i * 1.7)
          if d < 0.5 + 0.5 * n then
            g.setColor(col[1], col[2], col[3], base + (1 - d) * 0.25)
            g.rectangle('fill', x * C, y * C, C, C)
          end
        end
      end
      if blood then                       -- a few drops around it
        for _ = 1, rng:random(2, 6) do
          local a, dd = rng:random() * math.pi * 2, r * (1.1 + rng:random() * 1.2)
          g.setColor(col[1], col[2], col[3], 0.6)
          g.rectangle('fill', math.floor((cx + math.cos(a) * dd) / C) * C, math.floor((cy + math.sin(a) * dd) / C) * C, C, C)
        end
      end
    end
    g.pop()
    REPORT.stainArt, REPORT.stainLevel, REPORT.stainSeed = canvas, level, sess.stainSeed
  end
  g.setColor(1, 1, 1, 1)
  g.draw(REPORT.stainArt, MAP.px, MAP.py)
end

function REPORT.begin(refs)
  R.mission = { cover = {}, coverN = 0, time = 0, quiet = 0, vcKills = 0 }
  for _, pair in ipairs(refs or {}) do
    local f = pair.field
    pair.base = { shots = num(f.shots, 0), hits = num(f.hits, 0), kills = num(f.kills, 0) }
    pair.lost, pair.walked = 0, 0
    pair.lastHealth, pair.lastX, pair.lastY = num(f.health, 100), f.x, f.y
  end
end

function REPORT.track(p, dt)
  local m, sess = R.mission, session
  if not m or not p or not sess or not sess.started then return end
  local G = REPORT.GRID
  local onGround, spotted = false, false
  for _, pair in ipairs(sess.refs or {}) do
    local f = pair.field
    if pair.base then
      local h = num(f.health, 0)
      if h < pair.lastHealth then pair.lost = pair.lost + (pair.lastHealth - h) end
      pair.lastHealth = h
      local riding = f.reconAboard or (HELI.carried and HELI.carried[f])
      local up = num(f.dead, 0) == 0 and h > 0 and not riding
      if type(f.x) == 'number' and type(f.y) == 'number' then
        if up and pair.lastX then
          local d = math.sqrt((f.x - pair.lastX) ^ 2 + (f.y - pair.lastY) ^ 2)
          if d < 60 then pair.walked = pair.walked + d end     -- (not a jump)
        end
        pair.lastX, pair.lastY = f.x, f.y
        if up then
          onGround = true
          if num(f.flagged, 0) > 0 then spotted = true end
          local cx, cy = math.floor(f.x / R.mapW * G), math.floor(f.y / R.mapH * G)
          if cx >= 0 and cy >= 0 and cx < G and cy < G then
            local k = cy * G + cx
            if not m.cover[k] then m.cover[k] = true m.coverN = m.coverN + 1 end
          end
        end
      end
    end
  end
  if onGround then                                  -- (time on the ground only)
    m.time = m.time + (dt or 0)
    if not spotted and num(p.gunTension, 0) <= 0 then m.quiet = m.quiet + (dt or 0) end
  end
end

-- the patrol's XP and what it is made of. Patrol 500; 50 a hostile spotted,
-- 50 a kill, 50 more for each spotted hostile left alive (a spotted, living
-- hostile is worth 100); 100 per 1% of coverage, 500 more for every full
-- 10% of coverage; a successful mission adds 1% per successful mission in
-- a row (this one included), a failed one pays 25% and starts the count again.
function REPORT.xpFor(p, info, success)
  local kills, coverage = num(info.kills, 0), num(info.coverage, 0)
  local spotted, alive = num(info.spotted, 0), num(info.spottedAlive, 0)
  local lines = {}
  local function add(label, v) lines[#lines + 1] = { label, math.floor(v + 0.5) } end
  local tens = math.floor(coverage / 10)
  add('Patrol', 500)
  add(string.format('Spotted: %d x 50', spotted), spotted * 50)
  add(string.format('Kills: %d x 50', kills), kills * 50)
  add(string.format('Spotted, left alive: %d x 50', alive), alive * 50)
  add(string.format('Coverage: %d%% x 100', coverage), coverage * 100)
  add(string.format('Coverage bonus: %d x 10%% x 500', tens), tens * 500)
  local sub = 500 + spotted * 50 + kills * 50 + alive * 50 + coverage * 100 + tens * 500
  local inter,service=squad.MEDALS.bonuses(info.refs)
  local assets=num(info.assets,0)
  if assets>0 then
    local value=assets*(1000+10*inter)
    add(string.format('Assets destroyed: %d (+%d%%)',assets,inter),value)
    sub=sub+value
  end
  local total
  if success then
    p.reconStreak = num(p.reconStreak, 0) + 1
    local bonus = math.floor(sub * p.reconStreak / 100 + 0.5)
    add(string.format('Success streak: +%d%% (%d in a row)', p.reconStreak, p.reconStreak), bonus)
    total = sub + bonus
  else
    p.reconStreak = 0
    local keep = math.floor(sub * 0.25 + 0.5)
    add('Mission failed: 25% of the XP', keep - sub)
    total = keep
  end
  -- bodies left behind, alive or dead: -25 % each
  local left = num(info.leftBehind, 0)
  if left > 0 then
    local cut = math.floor(total * math.min(1, 0.25 * left) + 0.5)
    add(string.format('Left behind (MIA): %d x -25%%', left), -cut)
    total = total - cut
  end
  -- a high value target eliminated: a flat bonus
  if type(info.hvt) == 'table' then
    add('HVT eliminated: ' .. tostring(info.hvt.name), squad.HVT.XP)
    total = total + squad.HVT.XP
  end
  local photo=num(info.photo,0)
  if photo>0 then
    local gain=math.floor(total*photo/10+.5)
    add(string.format('Best photo (%d) +%d%%',photo,photo*10),gain)
    total=total+gain
  end
  if service>0 then
    local extra=math.floor(total*service/100+.5)
    add(string.format('Meritorious Service +%d%%',service),extra)
    total=total+extra
  end
  local factor=num(info.cardXP,1)
  if factor>1 then
    local boosted=math.floor(total*factor+0.5)
    add('Mission Payoff x'..tostring(factor),boosted-total)
    total=boosted
  end
  return { total = total, lines = lines }
end

-- the report, made as the mission ends (field: the mission's player table)
function REPORT.build(field, saved, gained)
  local m = R.mission or { coverN = 0, time = 0, quiet = 0 }
  local spottedN, killedN, killedSeenN = RADIO.contacts(field)
  local r = { soldiers = {}, spotted = spottedN, killed = killedN, killedSeen = killedSeenN, coverage = clamp(m.coverN, 0, 100),
    stealth = m.time > 0 and math.floor(m.quiet / m.time * 100 + 0.5) or 100,
    heat = clamp(math.floor(num(saved.profile.reconHeat, 0)), 0, 100),
    xp = type(gained) == 'table' and gained.total or num(gained, 0),
    xpLines = type(gained) == 'table' and gained.lines or {}, t = 0,
    intel = type(gained) == 'table' and num(gained.intel, 0) or 0,
    objective = type(gained) == 'table' and gained.objective or nil, profile = saved.profile,
    mission = saved.profile.reconMission, success = false }
  for _, pair in ipairs(saved.refs or {}) do
    local f, ref, b = pair.field, pair.ref, pair.base or {}
    local dead = num(f.dead, 0) ~= 0 or num(f.health, 1) <= 0
    local status = f.reconLeftBehind and 'MIA' or (dead and 'KIA' or nil)
    if f.reconExtracted and not dead then r.extracted = true end
    r.soldiers[#r.soldiers + 1] = {
      name = tostring(ref.name or f.name or 'Soldier'), status = status, ref = ref,
      health = math.max(1, math.floor(num(f.health, 100))),
      face = { eyes = ref.eyes or f.eyes, nose = ref.nose or f.nose, mouth = ref.mouth or f.mouth, hair = ref.hair or f.hair,
        dead = status == 'KIA' and 1 or 0, health = status == 'KIA' and 0 or 1 },
      stats = {
        shots = math.max(0, num(f.shots, 0) - num(b.shots, 0)),
        hits = math.max(0, num(f.hits, 0) - num(b.hits, 0)),
        lost = math.floor(num(pair.lost, 0) + 0.5),
        kills = math.max(0, num(f.kills, 0) - num(b.kills, 0)),
        walked = math.floor(num(pair.walked, 0)),
        spots = num(f.reconSpots, 0),
        positions = num(f.reconFinds and f.reconFinds.positions, 0),
        tracks = num(f.reconFinds and f.reconFinds.tracks, 0),
        searches = num(f.reconFinds and f.reconFinds.searches, 0),
        intelRecovered = num(f.reconFinds and f.reconFinds.intelRecovered, 0),
        radio = num(f.reconComms, 0),
      },
    }
  end
  squad.MEDALS.roll(r,m,saved)
  r.success = r.extracted and (not r.objective or r.objective.goalMet) and true or false
  if r.objective and r.objective.card then r.card = { drawn = false } end
  return r
end

-- where the typing, the icons, the circles and the XP are at time r.t
function REPORT.timeline(r)
  local T, CH = r.t, 26
  local L = { s1 = 'observed: ' .. r.spotted, s2 = 'killed: ' .. r.killed }
  local t = 0.6
  L.c1 = clamp(math.floor((T - t) * CH), 0, #L.s1)
  t = t + #L.s1 / CH + 0.25
  L.hats = T < t and 0 or math.min(r.spotted, math.floor((T - t) / 0.14) + 1)
  t = t + r.spotted * 0.14 + 0.35
  L.c2 = clamp(math.floor((T - t) * CH), 0, #L.s2)
  t = t + #L.s2 / CH + 0.25
  L.skulls = T < t and 0 or math.min(r.killed, math.floor((T - t) / 0.16) + 1)
  t = t + r.killed * 0.16 + 0.35
  L.rings = {}
  for i = 1, 3 do
    L.rings[i] = clamp((T - t) / 1.1, 0, 1)
    t = t + 1.25
  end
  -- the XP lines, one after another
  local nl = #(r.xpLines or {})
  L.lines = T < t and 0 or math.min(nl, math.floor((T - t) / 0.3) + 1)
  t = t + nl * 0.3 + 0.2
  L.xp = clamp((T - t) / 1.4, 0, 1)
  t = t + 1.4
  L.done, L.total = T >= t, t
  return L
end

function REPORT.update(dt)
  local r = REPORT.cur
  if not r then return end
  r.t = r.t + dt
  if r.card and r.card.drawn then r.card.t = num(r.card.t, 1) + dt end
  local L = REPORT.timeline(r)
  if L.hats > num(r.lastHats, 0) or L.skulls > num(r.lastSkulls, 0) then playSound('perkClick') end
  r.lastHats, r.lastSkulls = L.hats, L.skulls
end

-- a ring filled clockwise from the top (frac 0..1), text in the middle
function REPORT.ring(g, cx, cy, r, frac, text, label, size)
  g.setLineWidth(math.max(6, r * 0.17))
  g.setColor(0.06, 0.06, 0.05, 1)
  g.circle('line', cx, cy, r, 72)
  if frac > 0 then
    g.setColor(0.62, 0.05, 0.03, 1)
    g.arc('line', 'open', cx, cy, r, -math.pi / 2, -math.pi / 2 + math.pi * 2 * math.min(1, frac), 72)
  end
  g.setLineWidth(1)
  local f = inkFont(size or 30)
  g.setFont(f)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.printf(text, cx - r, cy - f:getHeight() / 2, r * 2, 'center')
  if label then
    g.setFont(inkFont(22))
    g.printf(label, cx - r - 30, cy + r + 12, r * 2 + 60, 'center')
  end
end

function REPORT.cell(i)
  local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
  return 95 + col * 230, 64 + row * 294, 170, 170
end

REPORT.BACK = { x = 40, y = 652, w = 110, h = 34 }
REPORT.SHEET = { x = 636, y = 26, w = 590, h = 676 }
REPORT.DECK = { x = 1136, y = 474, w = 78, h = 110 }

-- a playing card: kill cards are aces of spades (the "death card")
function REPORT.spade(g, x, y, s)
  g.circle('fill', x - s * 0.5, y + s * 0.1, s * 0.55, 20)
  g.circle('fill', x + s * 0.5, y + s * 0.1, s * 0.55, 20)
  g.polygon('fill', x - s * 1.02, y - 0.05 * s, x + s * 1.02, y - 0.05 * s, x, y - s * 1.25)
  g.polygon('fill', x - s * 0.35, y + s * 1.05, x + s * 0.35, y + s * 1.05, x, y + s * 0.25)
end

function REPORT.cardBack(g, x, y, w, h)
  local k = w / 78
  g.setColor(0, 0, 0, 0.3)
  g.rectangle('fill', x + 3 * k, y + 3 * k, w, h, 6 * k, 6 * k)
  g.setColor(0.94, 0.92, 0.86, 1)
  g.rectangle('fill', x, y, w, h, 6 * k, 6 * k)
  g.setColor(0.52, 0.08, 0.07, 1)
  g.rectangle('fill', x + 5 * k, y + 5 * k, w - 10 * k, h - 10 * k, 4 * k, 4 * k)
  g.setColor(0.70, 0.20, 0.16, 1)
  for yy = y + 10 * k, y + h - 13 * k, 7 * k do
    for xx = x + 10 * k, x + w - 13 * k, 7 * k do g.rectangle('fill', xx, yy, 3 * k, 3 * k) end
  end
  g.setColor(0.94, 0.92, 0.86, 1)
  REPORT.spade(g, x + w / 2, y + h / 2, 10 * k)
end

-- a skull, (x, y) the middle of the cranium, s its radius
function REPORT.skullShape(g, x, y, s, r, gg, b)
  g.setColor(r, gg, b, 1)
  g.circle('fill', x, y, s, 24)
  g.rectangle('fill', x - s * 0.62, y + s * 0.3, s * 1.24, s * 0.95)
  g.setColor(0.06, 0.06, 0.05, 1)
  g.circle('fill', x - s * 0.40, y + s * 0.12, s * 0.30, 12)
  g.circle('fill', x + s * 0.40, y + s * 0.12, s * 0.30, 12)
  g.polygon('fill', x, y + s * 0.42, x - s * 0.14, y + s * 0.68, x + s * 0.14, y + s * 0.68)
  g.setLineWidth(math.max(1, s * 0.09))
  for i = -2, 2 do
    local tx = x + i * s * 0.22
    g.line(tx, y + s * 0.92, tx, y + s * 1.22)
  end
  g.setLineWidth(1)
end

-- a kill card is a Vietnam "death card": an ace of spades with a skull in
-- the spade, the card's name on a band at the bottom
function REPORT.cardFace(g, c, x, y, w, h)
  local k = w / 78
  g.push()
  g.translate(x, y)
  g.scale(k, k)
  local W, H = 78, 110
  g.setColor(0, 0, 0, 0.3)
  g.rectangle('fill', 3, 3, W, H, 6, 6)
  g.setColor(0.95, 0.93, 0.86, 1)
  g.rectangle('fill', 0, 0, W, H, 6, 6)
  g.setColor(0.08, 0.08, 0.07, 1)
  g.setLineWidth(1.5)
  g.rectangle('line', 0.5, 0.5, W - 1, H - 1, 6, 6)
  g.setLineWidth(1)
  -- corner indices, the bottom one upside down
  g.setFont(inkFont(16))
  g.print('A', 5, 2)
  REPORT.spade(g, 10, 27, 4)
  if not c.once and not c.rarity then
    g.push()
    g.translate(W, H)
    g.rotate(math.pi)
    g.print('A', 5, 2)
    REPORT.spade(g, 10, 27, 4)
    g.pop()
  end
  -- Use the game's loaded UI badges on both the draw and the desk.
  if c.rarity then
    local badge = rawget(_G,'rarity'..c.rarity)
    if badge then
      local iw,ih=badge:getDimensions()
      local scale=math.min(22/iw,(w<78 and 17 or 14.5)/ih)
      g.setColor(1,1,1,1)
      g.draw(badge,W/2,11,0,scale,scale,iw/2,ih/2)
      g.setColor(.08,.08,.07,1)
    end
  end
  -- the big spade with the skull
  REPORT.spade(g, W / 2, 46, 21)
  REPORT.skullShape(g, W / 2, 41, 7.5, 0.95, 0.93, 0.86)
  -- what the card is: the AK, or its value
  if c.art then
    local a=c.art
    local img=rawget(_G,a[1])
    if img then
      img:setFilter('nearest','nearest')
      if not c.artQuad then c.artQuad=g.newQuad(a[2],a[3],a[4],a[5],img:getDimensions()) end
      local scale=math.min(49/a[4],17/a[5])
      g.setColor(1,1,1,1)
      g.draw(img,c.artQuad,W/2,79,0,scale,scale,a[4]/2,a[5]/2)
    end
  elseif c.once then
    local img = rawget(_G, 'side_'..c.id)
    if type(img) == 'userdata' then
      pcall(function() img:setFilter('nearest', 'nearest') end)
      g.setColor(1, 1, 1, 1)
      local scale=c.id=='vcRpd' and .52 or .62
      g.draw(img, W / 2, 79, 0, scale, scale, 50, 50)
    end
  elseif c.hand then
    g.setFont(inkFont(15))
    g.setColor(0.52, 0.08, 0.07, 1)
    local amount=(c.id=='orange' or c.id=='airSuperiority') and ('-'..c.reward..'%')
      or (c.id=='priority' or c.id=='jungleTraining') and ('+'..c.reward..'%')
      or c.id=='hearts' and ('-'..c.reward..'%')
      or c.id=='layLow' and ('-'..c.reward)
      or c.id=='defector' and (c.reward..' px')
      or c.id=='payoff' and (c.reward..'x') or ('+'..c.reward)
    g.printf(amount, 0, 72, W, 'center')
  end
  -- the band
  g.setColor(0.08, 0.08, 0.07, 1)
  local bandY,bandH=H-21,14
  g.rectangle('fill',6,bandY,W-12,bandH)
  local face=inkFont(26)
  g.setFont(face)
  g.setColor(0.95,0.93,0.86,1)
  -- Impact at 26 px has 21 px of ink above the baseline and up to
  -- two below it. Centre the ink, leaving two units clear on each edge.
  local width=face:getWidth(c.title)
  local top=face:getBaseline()-21
  local height=c.title:find('[gjpqy]') and 23 or 21
  local scale=math.min((bandH-4)/height,(W-18)/math.max(1,width))
  g.print(c.title,W/2,bandY+bandH/2,0,scale,scale,width/2,top+height/2)
  g.pop()
end

function REPORT.drawDeck(g, r, mx, my)
  local D = REPORT.DECK
  g.setFont(typeFont(14))
  g.setColor(0.10, 0.42, 0.08, 1)
  if not r.card.drawn then
    g.printf('Bonus met: draw a kill card', D.x + D.w - 170, D.y - 22, 170, 'right')
    for i = 2, 0, -1 do REPORT.cardBack(g, D.x - i * 3, D.y - i * 3, D.w, D.h) end
    if inRect(mx, my, D.x - 8, D.y - 8, D.w + 16, D.h + 16) then
      g.setColor(0.98, 0.88, 0.57, 0.9)
      g.setLineWidth(3)
      g.rectangle('line', D.x - 4, D.y - 4, D.w + 8, D.h + 8, 6, 6)
      g.setLineWidth(1)
    end
  else
    -- the card turns over
    local t = clamp(num(r.card.t, 1) / 0.45, 0, 1)
    local sx = math.abs(math.cos(t * math.pi))
    local cx = D.x + D.w / 2
    g.push()
    g.translate(cx, 0)
    g.scale(math.max(0.02, sx), 1)
    g.translate(-cx, 0)
    if t < 0.5 then REPORT.cardBack(g, D.x, D.y, D.w, D.h) else REPORT.cardFace(g, r.card.c, D.x, D.y, D.w, D.h) end
    g.pop()
    if t >= 1 then
      g.setFont(typeFont(13))
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.printf(r.card.c.text, D.x + D.w - 170, D.y + D.h + 6, 170, 'right')
    end
  end
end

function REPORT.click(mx, my)
  local cl = FOLDER.close
  local r = REPORT.cur
  if inRect(mx, my, cl.x, cl.y, cl.w, cl.h) then return REPORT.finish() end
  if not r then return 'close' end
  if mx >= 605 then                       -- the right page: skip the typing
    if not REPORT.timeline(r).done then r.t = 999 end
    return nil
  end
  if REPORT.sel then
    local b = REPORT.BACK
    if inRect(mx, my, b.x, b.y, b.w, b.h) or inRect(mx, my, 50, 64, 200, 200) then
      REPORT.sel = nil
      playSound('paperSound')
    end
    return nil
  end
  if squad.MEDALS.click(r,mx,my) then return nil end
  for i = 1, #r.soldiers do
    local x, y, w, h = REPORT.cell(i)
    if inRect(mx, my, x, y, w, h + 60) then
      REPORT.sel = i
      playSound('paperSound')
      return nil
    end
  end
  return nil
end

function REPORT.escape()
  if REPORT.sel then REPORT.sel = nil return false end
  return REPORT.finish()
end

-- the report is closing: on to the kill card page if one was earned
function REPORT.finish()
  local r = REPORT.cur
  if r and r.offers and #r.offers>0 and not r.confirmSkip then
    REPORT.sel,r.pick,r.confirmSkip=nil,nil,true
    return nil
  end
  if r and r.card and not r.card.drawn and r.profile then
    r.card.drawn = true
    REPORT.kc = { profile = r.profile }
    return 'card'
  end
  return 'close'
end

end
do  -- src/ui/killcard_page.lua
-- ---- the kill card page -------------------------------------------------------
REPORT.KC = { x = 640 - 98, y = 190, w = 196, h = 276 }
function REPORT.kcUpdate(dt)
  local k = REPORT.kc
  if k and k.c then k.t = num(k.t, 0) + (dt or 0) end
end
function REPORT.kcDraw(g)
  drawWood(g, 720)
  drawTitle(g, 'Kill Card')
  local k = REPORT.kc or {}
  local D = REPORT.KC
  local mx, my = love.mouse.getPosition()
  g.setFont(inkFont(24))
  if not k.c then
    for i = 2, 0, -1 do REPORT.cardBack(g, D.x - i * 5, D.y - i * 5, D.w, D.h) end
    if inRect(mx, my, D.x - 10, D.y - 10, D.w + 20, D.h + 20) then
      g.setColor(0.98, 0.88, 0.57, 0.9)
      g.setLineWidth(3)
      g.rectangle('line', D.x - 6, D.y - 6, D.w + 12, D.h + 12, 8, 8)
      g.setLineWidth(1)
    end
    outlinedText(g, 'Bonus met. Click the deck to draw a card.', 0, D.y + D.h + 30, 1280, 'center', 0.95, 0.92, 0.80, 1)
    return
  end
  -- the card turns over
  local t = clamp(num(k.t, 0) / 0.45, 0, 1)
  local sx = math.abs(math.cos(t * math.pi))
  local cx = D.x + D.w / 2
  g.push()
  g.translate(cx, 0)
  g.scale(math.max(0.02, sx), 1)
  g.translate(-cx, 0)
  if t < 0.5 then REPORT.cardBack(g, D.x, D.y, D.w, D.h) else REPORT.cardFace(g, k.c, D.x, D.y, D.w, D.h) end
  g.pop()
  if t >= 1 then
    outlinedText(g, k.c.title .. ': ' .. k.c.text, 0, D.y + D.h + 30, 1280, 'center', 0.98, 0.88, 0.57, 1)
    g.setFont(inkFont(20))
    local more = k.c.hand and 'Open the deck below the mission map to play this card.'
      or ''
    outlinedText(g, more, 0, D.y + D.h + 66, 1280, 'center', 0.95, 0.92, 0.80, 1)
    outlinedText(g, 'Click or Esc to go back to the table', 0, 640, 1280, 'center', 0.85, 0.85, 0.85, 1)
  end
end
-- true when the page should close
function REPORT.turnCard(k)
  if k.c then return end
  k.c, k.t = squad.drawCard(k.profile), 0
  if k.paid then
    k.profile.reconIntelDraw = nil
    squad.SAVE.save('intel card drawn')
  end
end

function REPORT.kcClick(mx, my)
  local k = REPORT.kc
  if not k then return true end
  local D = REPORT.KC
  if not k.c then
    if inRect(mx, my, D.x - 10, D.y - 10, D.w + 20, D.h + 20) then
      REPORT.turnCard(k)
      playSound('paperGrab')
    end
    return false
  end
  return num(k.t, 0) >= 0.45
end
function REPORT.kcEscape()
  local k = REPORT.kc
  if k and not k.c then REPORT.turnCard(k) return false end   -- Esc draws it for you
  return true
end

function REPORT.image(name)
  local img = rawget(_G, name)
  if type(img) ~= 'userdata' then return nil end
  pcall(function() img:setFilter('nearest', 'nearest') end)
  return img
end

-- a photo of the soldier (black and white, like the career page)
function REPORT.photo(g, s, x, y, w, hot)
  g.setColor(0, 0, 0, 0.25)
  g.rectangle('fill', x + 5, y + 5, w, w)
  g.setColor(0.94, 0.93, 0.88, 1)
  g.rectangle('fill', x, y, w, w)
  g.setColor(hot and 0.30 or 0.70, hot and 0.22 or 0.68, hot and 0.05 or 0.62, 1)
  g.setLineWidth(hot and 3 or 1)
  g.rectangle('line', x + 0.5, y + 0.5, w - 1, w - 1)
  g.setLineWidth(1)
  local pad = math.floor(w * 0.07)
  g.setColor(0.18, 0.18, 0.18, 1)
  g.rectangle('fill', x + pad, y + pad, w - pad * 2, w - pad * 2)
  local base = rawget(_G, 'faceBase')
  if type(base) == 'userdata' then
    local sc = (w - pad * 2) / math.max(base:getWidth(), base:getHeight())
    if SQ.gray then g.setShader(SQ.gray) end
    g.setColor(1, 1, 1, 1)
    drawFace(g, s.face, x + pad, y + pad, sc)
    g.setShader()
  end
end

function REPORT.stamp(g, text, cx, cy)
  local f = inkFont(40)
  g.push()
  g.translate(cx, cy)
  g.rotate(-0.16)
  g.setFont(f)
  local w = f:getWidth(text) + 18
  g.setColor(0.70, 0.06, 0.04, 0.9)
  g.setLineWidth(3)
  g.rectangle('line', -w / 2, -f:getHeight() / 2 - 2, w, f:getHeight() + 4)
  g.setLineWidth(1)
  g.print(text, -w / 2 + 9, -f:getHeight() / 2)
  g.pop()
end

function REPORT.draw(g)
  local r = REPORT.cur
  if not r then return end
  if not SQ.gray then
    local ok, sh = pcall(love.graphics.newShader, [[
      vec4 effect(vec4 c, Image t, vec2 tc, vec2 sc) {
        vec4 p = Texel(t, tc) * c;
        float l = dot(p.rgb, vec3(0.299, 0.587, 0.114));
        return vec4(l, l, l, p.a);
      }]])
    SQ.gray = ok and sh or false
  end
  local tex = textures()
  local mx, my = love.mouse.getPosition()
  g.setColor(1, 1, 1, 1)
  g.draw(tex.left, 0, 0, 0, 10, 10)
  g.draw(tex.right, 605, 0, 0, 10, 10)
  g.setColor(0.42, 0.40, 0.34, 1)
  g.rectangle('fill', 590, 0, 15, 720)
  g.setColor(0.30, 0.28, 0.24, 1)
  g.rectangle('fill', 0, 0, 1280, 12)

  -- left page: the squad
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(26))
  g.print(r.mission and ('Operation ' .. tostring(r.mission)) or 'Patrol', 18, 24)
  local medalHover
  local sel = REPORT.sel and r.soldiers[REPORT.sel]
  if sel then
    local hot = inRect(mx, my, 50, 64, 200, 200)
    REPORT.photo(g, sel, 50, 64, 200, hot)
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(26))
    g.print(sel.name, 280, 80)
    g.setFont(typeFont(20))
    if sel.status == 'MIA' then
      REPORT.stamp(g, sel.status, 150, 164)
    elseif sel.status == 'KIA' then
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.print('Killed in action', 280, 124)
    else
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.print('Health: ' .. sel.health, 280, 124)
    end
    for i, row in ipairs(REPORT.STATS) do
      local y = 275 + (i - 1) * 29
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(18))
      g.print(row[1] .. ':', 60, y)
      g.print(tostring(sel.stats[row[2]] or 0) .. (row[3] or ''), 340, y)
      g.setColor(0.55, 0.50, 0.40, 0.6)
      g.line(60, y + 24, 540, y + 24)
    end
    local my2 = 275 + #REPORT.STATS * 29 + 8
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(22))
    g.print('Medals:', 60, my2)
    if sel.ref and sel.ref.reconMedals then medalHover=squad.MEDALS.strip(g,sel.ref,184,my2-6,360,mx,my,41)
    else g.print('none', 340, my2) end
    local b = REPORT.BACK
    local bh = inRect(mx, my, b.x, b.y, b.w, b.h)
    g.setFont(typeFont(22))
    g.setColor(bh and 0.30 or INK2[1], bh and 0.22 or INK2[2], bh and 0.05 or INK2[3], 1)
    g.print('< Back', b.x, b.y + 4)
  else
    for i, s in ipairs(r.soldiers) do
      local x, y, w = REPORT.cell(i)
      local hot = inRect(mx, my, x, y, w, w + 60)
      REPORT.photo(g, s, x, y, w, hot)
      if r.pick and squad.MEDALS.eligible(s,r.offers[r.pick]) then
        g.setColor(.17,.42,.12,1) g.setLineWidth(4)
        g.rectangle('line',x-3,y-3,w+6,w+6) g.setLineWidth(1)
      end
      g.setFont(typeFont(18))
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.printf(s.name, x - 30, y + w + 10, w + 60, 'center')
      if s.status == 'MIA' then
        REPORT.stamp(g, s.status, x + w / 2, y + w / 2)
      elseif s.status == 'KIA' then
        g.setFont(typeFont(16))
        g.printf('Killed in action', x - 30, y + w + 34, w + 60, 'center')
      else
        g.setFont(typeFont(16))
        g.printf('Health: ' .. s.health, x - 30, y + w + 34, w + 60, 'center')
      end
      medalHover=squad.MEDALS.strip(g,s.ref,x-25,y+w+55,w+50,mx,my) or medalHover
    end
    medalHover=squad.MEDALS.tray(g,r,mx,my) or medalHover
  end

  -- right page: the patrol report, typed on a sheet of paper
  local L = REPORT.timeline(r)
  local P = REPORT.SHEET
  g.setColor(0, 0, 0, 0.28)
  g.rectangle('fill', P.x + 7, P.y + 7, P.w, P.h)
  g.setColor(1, 1, 1, 1)
  if tex.sheet then g.draw(tex.sheet, P.x, P.y, 0, P.w / 40, P.h / 45) else g.rectangle('fill', P.x, P.y, P.w, P.h) end
  g.setColor(0.62, 0.60, 0.52, 1)
  g.rectangle('line', P.x + 0.5, P.y + 0.5, P.w - 1, P.h - 1)
  g.setFont(inkFont(46))
  if r.success then g.setColor(0.10, 0.42, 0.08, 1) else g.setColor(0.66, 0.07, 0.04, 1) end
  g.printf(r.success and 'MISSION SUCCESSFUL' or 'MISSION FAILED', P.x, 40, P.w, 'center')
  g.setFont(typeFont(22))
  g.setColor(0.78, 0.08, 0.05, 1)
  g.print('PATROL REPORT', 660, 126)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setLineWidth(2)
  g.line(658, 154, 880, 154)
  g.setLineWidth(1)
  -- the mission's goal and bonus
  local ob = r.objective
  if ob then
    g.setFont(typeFont(15))
    local goalTxt = BOARD.typeName(ob.kind)..(ob.goalMet and ' complete' or ' incomplete')
    if ob.kind=='headhunter' then goalTxt=goalTxt..' '..ob.kills..'/'..ob.goal
    elseif ob.kind=='recon' then goalTxt=goalTxt..' '..ob.coverage..'/'..ob.goal..'%' end
    if not ob.extracted then goalTxt = goalTxt .. ', not extracted' end
    local ok = ob.goalMet and ob.extracted
    g.setColor(ok and 0.10 or 0.66, ok and 0.42 or 0.07, ok and 0.08 or 0.04, 1)
    g.print(goalTxt, 660, 88)
    local bonusTxt='Bonus: '..BOARD.bonusText(ob)
    g.setColor(ob.bonusMet and 0.10 or 0.45, ob.bonusMet and 0.42 or 0.42, ob.bonusMet and 0.08 or 0.38, 1)
    g.print(bonusTxt .. (ob.bonusMet and ' - done' or ' - missed'), 660, 106)
  end
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(20))
  g.print(L.s1:sub(1, L.c1), 660, 162)
  -- rice hats (observed), skulls on them (killed)
  local hat, skull = REPORT.image(REPORT.HAT), REPORT.image(REPORT.SKULL)
  -- the spotted (hats; a skull under the hat if killed), then the killed
  -- who were never spotted (a bare skull)
  local ks = math.min(num(r.killedSeen, r.killed), r.spotted)
  local n = r.spotted + math.max(0, r.killed - ks)
  -- one row; past 10 the icons overlap (a second row only past 60)
  local perRow = n <= 10 and 10 or math.ceil(n / math.min(2,math.ceil(n / 60)))
  local step = math.min(54, 520 / math.max(1, perRow))
  local hs = 2.5
  local rows = math.max(1, math.ceil(n / perRow))
  local rowH = 54
  for i = 1, n do
    local hx = 660 + ((i - 1) % perRow) * step
    local hy = 196 + math.floor((i - 1) / perRow) * rowH
    -- a skull (killed) under the hat, the brim over the top of the skull
    local skullOn = (i <= ks and i <= L.skulls) or (i > r.spotted and ks + (i - r.spotted) <= L.skulls)
    if skullOn and skull then
      local ss = hs * 0.38
      g.setColor(1, 1, 1, 1)
      g.draw(skull, hx + 19 * hs / 2 - 16 * ss, hy + 10 * hs * 0.72 - 4 * ss, 0, ss, ss)
    end
    if i <= r.spotted and (i <= L.hats or skullOn) and hat then
      g.setColor(1, 1, 1, 1)
      g.draw(hat, hx, hy, 0, hs, hs)
    end
  end
  local ky = 196 + rows * rowH + 8
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(20))
  g.print(L.s2:sub(1, L.c2), 660, ky)
  -- circles
  local cy = math.max(370, ky + 78)
  local vals = { { r.coverage, 'COVERAGE' }, { r.stealth, 'STEALTH' }, { r.heat, 'HEAT' } }
  for i, v in ipairs(vals) do
    local f = L.rings[i]
    if L.c2 >= #L.s2 and (f > 0 or L.skulls >= r.killed) then
      local shown = math.floor(v[1] * f + 0.5)
      REPORT.ring(g, 740 + (i - 1) * 160, cy, 50, v[1] / 100 * f, shown .. '%', v[2], 30)
    end
  end
  -- what the XP is made of
  local ly=cy+94
  local pitch=math.min(19,(606-ly)/math.max(1,#(r.xpLines or {})))
  local lf=typeFont(math.max(10,math.min(15,math.floor(pitch*.82))))
  g.setFont(lf)
  for i = 1, L.lines do
    local line = r.xpLines[i]
    local v = line[2]
    if v < 0 then g.setColor(0.66, 0.07, 0.04, 1) else g.setColor(INK2[1], INK2[2], INK2[3], 1) end
    g.print(line[1], 666, ly)
    g.printf((v >= 0 and '+' or '') .. tostring(v), 900, ly, 140, 'right')
    ly=ly+pitch
  end
  -- XP
  g.setFont(inkFont(40))
  g.setColor(0.08, 0.08, 0.07, 1)
  g.print('XP', 660, 640)
  g.setColor(0.10, 0.42, 0.08, 1)
  g.print(tostring(math.floor(r.xp * L.xp + 0.5)), 730, 640)
  -- the kill card (a bonus objective met on a successful mission)
  if r.card and not r.card.drawn and L.done then
    local D = REPORT.DECK
    g.setFont(typeFont(14))
    g.setColor(0.10, 0.42, 0.08, 1)
    g.printf('Kill card earned. Close the report to draw.',1052,555,162,'right')
  end
  if L.done and r.newRibbons and #r.newRibbons>0 then
    local n=#r.newRibbons
    g.setColor(.24,.31,.08,1) g.setFont(typeFont(14))
    g.print(n==1 and 'Ribbon earned' or n..' ribbons earned',660,612)
    g.setColor(1,1,1,1)
    for i,id in ipairs(r.newRibbons) do
      local icon=rawget(_G,'reconRibbon'..id)
      if icon then g.draw(icon,817+(i-1)*math.min(49,200/n),612,0,.72,.72) end
    end
  end
  if L.done and r.tracksLeft then
    local label = 'Friendly tracks left: '..r.tracksLeft
    for _,id in ipairs(r.newRibbons or {}) do
      if id==14 then label='Ho Chi Minh Sandals unlocked' end
    end
    g.push('all')
    g.setColor(.24,.31,.08,1)
    g.setFont(typeFont(14))
    g.print(label,660,640)
    g.pop()
  end
  -- intel gained (bottom right)
  g.setColor(0.08, 0.08, 0.07, 1)
  g.printf('INTEL', P.x, 640, P.w - 110, 'right')
  g.setColor(0.10, 0.30, 0.62, 1)
  g.print(tostring(math.floor(num(r.intel, 0) * L.xp + 0.5)), P.x + P.w - 96, 640)
  -- close
  local cl = FOLDER.close
  g.setColor(inRect(mx, my, cl.x, cl.y, cl.w, cl.h) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(7)
  g.line(cl.x + 6, cl.y + 6, cl.x + cl.w - 6, cl.y + cl.h - 6)
  g.line(cl.x + cl.w - 6, cl.y + 6, cl.x + 6, cl.y + cl.h - 6)
  g.setLineWidth(1)
  squad.MEDALS.tip(g,medalHover,mx,my)
end

end
do  -- src/ui/deploy.lua
-- ---- deploy folder: the mission map; click a clearing to land there ----
SQ.deployMsg, SQ.deployMsgT = nil, 0
function squad.drawDeploy(g)
  local tex = textures()
  local mx, my = love.mouse.getPosition()
  g.setColor(1, 1, 1, 1)
  g.draw(tex.left, 0, 0, 0, 10, 10)
  g.draw(tex.right, 605, 0, 0, 10, 10)
  g.setColor(0.42, 0.40, 0.34, 1)
  g.rectangle('fill', 590, 0, 15, 720)
  g.setColor(0.30, 0.28, 0.24, 1)
  g.rectangle('fill', 0, 0, 1280, 12)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(26))
  g.print(R.selMission and ('Operation ' .. tostring(R.selMission.name)) or 'Insertion', 18, 24)
  drawMap(g, {}, true)
  -- landing zone under the mouse: green if a helicopter fits, red if not
  local pl = R.plan
  if pl and not squad.OPS.foot() and inRect(mx, my, MAP.gx, MAP.gy, MAP.size, MAP.size) then
    local wx = (mx - MAP.gx) / MAP.size * R.mapW
    local wy = (my - MAP.gy) / MAP.size * R.mapH
    local ok = JUNGLE.lzClear(wx, wy)
    local rr = math.max(4, JUNGLE.LZR / R.mapW * MAP.size)
    g.setLineWidth(2)
    if ok then g.setColor(0.10, 0.55, 0.15, 1) else g.setColor(0.80, 0.10, 0.08, 1) end
    g.circle('line', mx, my, rr)
    g.line(mx - rr - 4, my, mx - rr + 3, my)
    g.line(mx + rr - 3, my, mx + rr + 4, my)
    g.line(mx, my - rr - 4, mx, my - rr + 3)
    g.line(mx, my + rr - 3, mx, my + rr + 4)
    g.setLineWidth(1)
    g.setFont(inkFont(14))
    g.print(ok and ('LZ  ' .. sectorName(wx, wy)) or 'NO ROOM TO LAND', mx + rr + 6, my - rr - 14)
  end
  -- right page: intel
  local intel = (R.plan and R.plan.intel) or {}
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(26))
  g.print('Intel', 650, 24)
  local signalText = ({ Poor = 'Poor (-10% to radio calls)', Normal = 'Normal', Good = 'Good (+10% to radio calls)' })[intel.signal or 'Normal']
  if intel.signalKnown == false then signalText = 'Unknown' end
  local weatherText = intel.weather or ''
  if intel.weatherKnown == false then weatherText = 'Unknown' end
  local rows = {
    { 'Enemy force:', squad.VC.intelText(intel, 'force') }, { 'QRF forces:', squad.VC.intelText(intel, 'qrf') },
    { 'QRF readiness:', squad.VC.intelText(intel, 'ready') }, { 'Devices:', squad.VC.intelText(intel, 'booby') },
    { 'Battle conditions:', '' },
    { 'Radio signal:', signalText or '' }, { 'Weather:', weatherText },
  }
  for i, r in ipairs(rows) do
    local y = 96 + (i - 1) * 46
    g.setFont(typeFont(22))
    g.print(r[1], 660, y)
    g.setFont(typeFont(20))
    g.print(r[2], 860, y + 2)
    g.setColor(0.55, 0.50, 0.40, 0.6)
    g.line(660, y + 32, 1230, y + 32)
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
  end
  -- insertion time: < 0700 >
  do
    local y = 96 + #rows * 46
    local hour = R.plan and R.plan.hour or 7
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(22))
    g.print('Insertion time:', 660, y)
    for _, b in ipairs({ { SQ.HOUR_L, '<' }, { SQ.HOUR_R, '>' } }) do
      local r = b[1]
      local hot = inRect(mx, my, r[1], r[2], r[3], r[4])
      g.setColor(hot and 0.30 or INK2[1], hot and 0.22 or INK2[2], hot and 0.05 or INK2[3], 1)
      g.rectangle('line', r[1] + 0.5, r[2] + 0.5, r[3] - 1, r[4] - 1)
      g.printf(b[2], r[1], r[2] + 2, r[3], 'center')
    end
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    local dark = CLOCK.dark(hour * 60)
    g.printf(CLOCK.text(hour * 60), 892, y + 2, 70, 'center')
    g.setFont(typeFont(18))
    g.print(dark >= 1 and 'night' or (dark > 0 and 'dusk / dawn' or 'day'), 1006, y + 5)
    g.setColor(0.55, 0.50, 0.40, 0.6)
    g.line(660, y + 32, 1230, y + 32)
  end
  -- the mission: type, goal, bonus and the brief
  if R.selMission then
    local m = R.selMission
    local y = 96 + 8 * 46 + 6
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(16))
    g.print(BOARD.typeName(BOARD.mission(m).kind) .. ': ' .. BOARD.objectiveText(m), 660, y)
    g.setFont(typeFont(16))
    g.setColor(0.10, 0.42, 0.08, 1)
    g.print('Bonus (kill card): ' .. BOARD.bonusText(m), 660, y + 28)
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(15))
    g.printf(BOARD.brief(m), 660, y + 56, 560, 'left')
  end
  if SQ.deployMsg and love.timer.getTime() < SQ.deployMsgT then
    g.setColor(0.80, 0.10, 0.08, 1)
    g.setFont(typeFont(18))
    g.printf(SQ.deployMsg, 0, 690, 590, 'center')
  end
  local cl = FOLDER.close
  g.setColor(inRect(mx, my, cl.x, cl.y, cl.w, cl.h) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(7)
  g.line(cl.x + 6, cl.y + 6, cl.x + cl.w - 6, cl.y + cl.h - 6)
  g.line(cl.x + cl.w - 6, cl.y + 6, cl.x + 6, cl.y + cl.h - 6)
  g.setLineWidth(1)
end

-- a click in the deploy folder: 'close', 'start' or nil
SQ.HOUR_L = { 860, 96 + 7 * 46, 32, 30 }
SQ.HOUR_R = { 962, 96 + 7 * 46, 32, 30 }
function squad.deployClick(mx, my)
  local cl = FOLDER.close
  if inRect(mx, my, cl.x, cl.y, cl.w, cl.h) then return 'close' end
  for _, b in ipairs({ { SQ.HOUR_L, -1 }, { SQ.HOUR_R, 1 } }) do
    local r = b[1]
    if R.plan and inRect(mx, my, r[1], r[2], r[3], r[4]) then
      if R.objective and R.objective.kind=='deep' then return nil end
      R.plan.hour = ((R.plan.hour or 7) + b[2]) % 24
      playSound('perkClick')
      return nil
    end
  end
  if R.plan and inRect(mx, my, MAP.gx, MAP.gy, MAP.size, MAP.size) then
    local wx = (mx - MAP.gx) / MAP.size * R.mapW
    local wy = (my - MAP.gy) / MAP.size * R.mapH
    if squad.OPS.foot() then return 'start' end
    if JUNGLE.lzClear(wx, wy) then
      R.plan.lz = { x = wx, y = wy }
      return 'start'
    end
    SQ.deployMsg, SQ.deployMsgT = 'No room for a helicopter there: pick a clearing.', love.timer.getTime() + 2.5
    playSound('weaponInspect1')
  end
  return nil
end

-- a note over the table (e.g. "select 4 soldiers"), with an OK button
SQ.NOTE = { x = 390, y = 250, w = 500, h = 210 }
SQ.NOTE_OK = { x = 580, y = 400, w = 120, h = 38 }
function squad.drawNotice(g, text)
  local n = SQ.NOTE
  local mx, my = love.mouse.getPosition()
  g.setColor(0, 0, 0, 0.45)
  g.rectangle('fill', 0, 0, 1280, 720)
  g.setColor(0, 0, 0, 0.25)
  g.rectangle('fill', n.x + 8, n.y + 8, n.w, n.h)
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', n.x, n.y, n.w, n.h)
  g.setColor(0.70, 0.66, 0.55, 1)
  g.rectangle('line', n.x + 0.5, n.y + 0.5, n.w - 1, n.h - 1)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(24))
  g.printf('Not ready to deploy', n.x, n.y + 24, n.w, 'center')
  g.setFont(typeFont(18))
  g.printf(text, n.x + 30, n.y + 70, n.w - 60, 'center')
  local b = SQ.NOTE_OK
  SQ.drawButton(g, b, 'OK', false, inRect(mx, my, b.x, b.y, b.w, b.h))
end

-- Esc: close the open folder first; true when the squad folder itself should close
function squad.escape()
  if squadModal == 'customize' then squadModal = 'weapons' return false end
  if squadModal then squadModal = nil return false end
  return true
end

function squad.draw(g)
  local tex = textures()
  local r = squad.roster()
  local mx, my = love.mouse.getPosition()
  squadHover = (not squadModal) and cellAt(mx, my) or nil
  -- folder: left page, spine, right page
  g.setColor(1, 1, 1, 1)
  g.draw(tex.left, 0, 0, 0, 10, 10)
  g.draw(tex.right, 605, 0, 0, 10, 10)
  g.setColor(0.42, 0.40, 0.34, 1)
  g.rectangle('fill', 590, 0, 15, 720)
  g.setColor(0.30, 0.28, 0.24, 1)
  g.rectangle('fill', 0, 0, 1280, 12)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(26))
  g.print('Nominal Roll', 18, 30)

  -- roster
  local picked = 0
  for i, dude in ipairs(r) do
    local x, y, w, h = cellRect(i)
    if dude.reconSelected then picked = picked + 1 end
    g.setColor(0.13, 0.12, 0.09, 1)
    g.rectangle('fill', x, y, w, h)
    g.setScissor(x, y, w, h)
    g.setColor(1, 1, 1, 1)
    drawFace(g, dude, x + 2, y + 8, 1.5)
    if dude.reconSelected then                       -- yellow corner band: going on the next map
      g.setColor(0.86, 0.78, 0.18, 1)
      g.polygon('fill', x + w - 34, y, x + w - 22, y, x + w, y + 22, x + w, y + 34)
    end
    if type(dude.reconAway) == 'table' then         -- sent away by a memo
      g.setColor(0, 0, 0, 0.55)
      g.rectangle('fill', x, y, w, h)
      g.setFont(typeFont(16))
      g.setColor(0.95, 0.92, 0.80, 1)
      g.printf('AWAY\n' .. num(dude.reconAway.days, 0) .. ' days', x, y + h / 2 - 20, w, 'center')
    end
    g.setScissor()
    g.setColor(0.05, 0.05, 0.04, 1)
    g.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
    if squadHover == i or (not squadHover and squadFocus == i) then
      g.setColor(0.98, 0.88, 0.57, 1)
      g.rectangle('line', x - 1.5, y - 1.5, w + 3, h + 3)
    end
    -- rank box, bottom right
    local bx, by = x + w - 18, y + h - 26
    g.setColor(0, 0, 0, 1)
    g.rectangle('fill', bx, by, 44, 44)
    g.setColor(0.90, 0.55, 0.12, 1)
    g.rectangle('line', bx + 0.5, by + 0.5, 43, 43)
    local rk = rankOf(dude)
    local icon = rk > 0 and image('reconRank' .. math.min(rk, RANK_ICONS))
    if icon then
      local iw, ih = icon:getDimensions()
      local s = math.min(2, 38 / ih)
      g.setColor(1, 1, 1, 1)
      g.draw(icon, bx + 22, by + 22, 0, s, s, iw / 2, ih / 2)
    end
  end
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(18))
  g.print(string.format('Click a soldier to take him on the next map  (%d/%d)', picked, DEPLOY), 18, 676)

  -- right page: the soldier card
  local c = FOLDER.card
  g.setColor(0.48, 0.55, 0.42, 1)
  g.rectangle('fill', c.x - 6, c.y - 6, c.w + 12, c.h + 12)
  g.setColor(1, 1, 1, 1)
  g.draw(tex.card, c.x, c.y, 0, c.w / 41, c.h / 41)
  local dude = shown(r)
  if dude then
    local st, sk = statTable(dude), skillTable(dude)
    local lx = c.x + 25
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(22))
    line(g, 'Name:', dude.name or '?', lx, 76)
    line(g, 'Patrols:', st.patrols, lx, 112)
    line(g, 'Spots:', st.spots, lx, 140)
    line(g, 'Comms:', st.comms, lx, 168)
    line(g, 'Kills:', num(dude.kills, 0), lx, 196)
    do
      local status
      if type(dude.reconAway) == 'table' then
        status = string.format('Away, %d days', num(dude.reconAway.days, 0))
      else
        local mv, md = squad.MEMO.moraleOf(dude)
        if mv ~= 0 then status = string.format('Morale %s (%d days)', squad.MEMO.signed(mv), md) end
      end
      if status then line(g, 'Status:', status, lx, 220) end
    end
    line(g, 'Days in theater:', math.max(0, dayIndex() - num(dude.reconJoinDay, 0)), lx, 244)
    line(g, 'Health:', alive(dude) and math.floor(num(dude.health, 100)) or 'KIA', lx, 272)
    g.setFont(typeFont(14))
    g.print(string.format('Positions %d   Tracks %d   Searches %d', st.positions, st.tracks, st.searches), lx, 300)
    g.print(string.format('Intel found %d   Spot range +%d px', st.intelRecovered, sk.Spot * 100), lx, 318)
    g.setFont(typeFont(22))
    local left = alive(dude) and pointsLeft(dude) or 0
    for i, name in ipairs(SKILLS) do
      local x, y, w, h = plusRect(i)
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.print(name .. ':', lx, y - 2)
      g.print(tostring(sk[name]) .. '/5', lx + 175, y - 2)
      if left > 0 and sk[name] < 5 then
        local hot = inRect(mx, my, x, y, w, h)
        g.setColor(hot and 0.30 or 0.18, hot and 0.36 or 0.22, 0.14, 1)
        g.rectangle('fill', x, y, w, h)
        g.setColor(0.95, 0.92, 0.80, 1)
        g.printf('+', x, y - 2, w, 'center')
      end
    end
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    line(g, 'Experience:', math.floor(num(dude.xp, 0)), lx, 568)
    g.setFont(typeFont(18))
    g.print(left > 0 and ('Skill points: ' .. left) or '', lx + 300, 572)
    drawCardWeapon(g, dude, mx, my)
    -- perks and decorations, right of the skills
    local rx = c.x + 335
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(22))
    g.print('Perks:', rx, 340)
    g.setFont(typeFont(16))
    local y = 370
    for _, id in ipairs(dude.perks or {}) do
      if y < 440 then g.print(perkName(id), rx + 10, y) end
      y = y + 20
    end
    g.setFont(typeFont(22))
    g.print('Decorations:', rx, 452)
    g.setFont(typeFont(16))
    local medalHover=squad.MEDALS.strip(g,dude,rx,485,215,mx,my)
    if not squadModal then squad.MEDALS.tip(g,medalHover,mx,my) end
    if not alive(dude) then
      local b = SQ.REPLACE_BTN
      SQ.drawButton(g, b, 'Replace', false, inRect(mx, my, b.x, b.y, b.w, b.h) and not squadModal)
    end
    if SQ.bulkHover and not squadModal then pcall(SQ.drawBulkTip, g, dude, mx, my) end
    local skillHover = not squadModal and SQ.skillRowAt(mx, my, lx)
    if skillHover then pcall(SQ.drawSkillTip, g, skillHover, sk[skillHover], mx, my,dude) end
  end

  -- close (red X)
  local cl = FOLDER.close
  local hot = inRect(mx, my, cl.x, cl.y, cl.w, cl.h)
  g.setColor(hot and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(7)
  g.line(cl.x + 6, cl.y + 6, cl.x + cl.w - 6, cl.y + cl.h - 6)
  g.line(cl.x + cl.w - 6, cl.y + 6, cl.x + 6, cl.y + cl.h - 6)
  g.setLineWidth(1)
  if squadModal then drawModal(g) end
end

-- clicks on the folder; returns true when the folder is closed
function squad.press(mx, my)
  if squadModal then
    squadPress = { modal = modalTarget(mx, my) }
    return
  end
  squadPress = { cell = cellAt(mx, my), plus = plusAt(mx, my),
    weapon = inRect(mx, my, SQ.WEAP_AREA.x, SQ.WEAP_AREA.y, SQ.WEAP_AREA.w, SQ.WEAP_AREA.h),
    pistol = inRect(mx, my, SQ.PIST_AREA.x, SQ.PIST_AREA.y, SQ.PIST_AREA.w, SQ.PIST_AREA.h),
    equip = inRect(mx, my, SQ.EQUIP_BTN.x, SQ.EQUIP_BTN.y, SQ.EQUIP_BTN.w, SQ.EQUIP_BTN.h),
    replace = inRect(mx, my, SQ.REPLACE_BTN.x, SQ.REPLACE_BTN.y, SQ.REPLACE_BTN.w, SQ.REPLACE_BTN.h),
    close = inRect(mx, my, FOLDER.close.x, FOLDER.close.y, FOLDER.close.w, FOLDER.close.h) }
end

function squad.release(mx, my)
  local p = squadPress
  squadPress = nil
  if not p then return false end
  if squadModal then
    if p.modal and modalTarget(mx, my) == p.modal then modalAction(p.modal) end
    return false
  end
  if p.weapon and inRect(mx, my, SQ.WEAP_AREA.x, SQ.WEAP_AREA.y, SQ.WEAP_AREA.w, SQ.WEAP_AREA.h) then
    squadModal = 'weapons'
    playSound('paperGrab')
    return false
  end
  if p.pistol and inRect(mx, my, SQ.PIST_AREA.x, SQ.PIST_AREA.y, SQ.PIST_AREA.w, SQ.PIST_AREA.h) then
    squadModal = 'pistols'
    playSound('paperGrab')
    return false
  end
  if p.replace and inRect(mx, my, SQ.REPLACE_BTN.x, SQ.REPLACE_BTN.y, SQ.REPLACE_BTN.w, SQ.REPLACE_BTN.h) then
    local r = squad.roster()
    local i = squadFocus
    local old = r[i]
    if old and not alive(old) then
      local d = squad.newSoldier(currentPlayer())
      if d then
        r[i] = d
        currentPlayer().reconRoster[i] = d
        log(string.format('%s (KIA) replaced by %s', tostring(old.name), tostring(d.name)))
        playSound('paperSound')
      end
    end
    return false
  end
  if p.equip and inRect(mx, my, SQ.EQUIP_BTN.x, SQ.EQUIP_BTN.y, SQ.EQUIP_BTN.w, SQ.EQUIP_BTN.h) then
    squadModal = 'equipment'
    playSound('paperGrab')
    return false
  end
  if p.close and inRect(mx, my, FOLDER.close.x, FOLDER.close.y, FOLDER.close.w, FOLDER.close.h) then
    playSound('paperGrab')
    return true
  end
  local r = squad.roster()
  if p.plus and plusAt(mx, my) == p.plus then
    local dude = shown(r)
    if dude and raiseSkill(dude, p.plus) then
      playSound('skillSelectedSound')
      log(string.format('%s: %s raised to %d', tostring(dude.name), p.plus, dude.reconSkills[p.plus]))
    end
    return false
  end
  if p.cell and cellAt(mx, my) == p.cell and r[p.cell] then
    local dude = r[p.cell]
    squadFocus = p.cell
    if not alive(dude) or dude.reconAway then
      playSound('poop')
    elseif dude.reconSelected then
      dude.reconSelected = nil
      playSound('paperSound')
    else
      local picked = 0
      for _, d in ipairs(r) do if d.reconSelected then picked = picked + 1 end end
      if picked < DEPLOY then
        dude.reconSelected = true
        playSound('paperGrab')
      else
        playSound('poop')                   -- already four going
      end
    end
  end
  return false
end

-- no vanilla promotion credits: skill points replace them
function squad.clearPromotions()
  local p = currentPlayer()
  if not p or type(p.deployedTroops) ~= 'table' then return end
  for _, dude in ipairs(p.deployedTroops) do
    if type(dude) == 'table' and dude.faction == 'allied' and num(dude.promo, 0) > 0 then dude.promo = 0 end
  end
end

end
do  -- src/ui/intel_type.lua
-- Seven-column type slugs, one hex byte per scanline. The two extra
-- rows below the baseline carry the descenders and the impression gap.
local slugs = {
  A='1c08081414223e2263', B='7e2121213e2121217e', C='1d234140404041221c',
  D='7c222121212121227c', E='7f212428382824217f', F='7f2124283828202070',
  G='1d234140404741231d', H='772222223e22222277', I='3e080808080808083e',
  J='1f0404040404444438', K='772224283028242277', L='70202020202021217f',
  M='634155554949414163', N='734151494945454371', O='1c224141414141221c',
  P='7e2121213e20202070', Q='1c224141414149261c0201', R='7e2121213e24242271',
  S='1d2340403e0101625c', T='7f494908080808081c', U='77222222222222221c',
  V='634141222214140808', W='634141494955552222', X='634122140814224163',
  Y='63412214080808081c', Z='7f410204081020417f',
  a='0000003c023e42463b', b='6020202e312121316e', c='0000001d234040211e',
  d='0602023a464242463b', e='0000001c227f40211e', f='0e11103e101010103c',
  g='0000001b264242261a023c', h='6020202c3222222277', i='00080018080808083e',
  j='0004001c04040404042418', k='602020262428302473', l='18080808080808083e',
  m='000000764949494949', n='0000006c3222222277', o='0000001c224141221c',
  p='0000006e312121312e2070', q='0000003b464242463a0207', r='0000006e3120202070',
  s='0000001e20201c023c', t='0010103e101010120c', u='00000066222222261b',
  v='000000634122221408', w='000000634149555522', x='000000632214142263',
  y='0000006341222214081030', z='0000003e220408123e',
  ['0']='1c2222262a3222221c', ['1']='08182808080808083e', ['2']='1c222202040810223e',
  ['3']='1c2202040c0222221c', ['4']='040c142424447e040e', ['5']='3e20203c020222221c',
  ['6']='0c1020203c2222221c', ['7']='3e2202040408081010', ['8']='1c2222221c2222221c',
  ['9']='1c2222221e02020418', [' ']='00', ['.']='000000000000001818',
  [',']='0000000000000018180810', ['-']='00000000003e', ['+']='00000808083e080808',
  ['/']='010102040810204040', ["'"]='080810', ['?']='1c2222040808000808',
  [':']='000018180000001818', ['_']='0000000000000000007f', ['%']='314a34081016293100', ['!']='080808080808000808',
}
-- A second alphabet for grease-pencil captions. Narrow strokes, slant and
-- a slightly uneven baseline keep the handwriting distinct from the file.
local pen = {
  R='1e11121c140a0909', C='0718101010100906', S='0f1010080601011e',
  a='0000000d1315150b', c='000000070810110e', d='0101010f1111130d',
  e='0000000e131c110e', h='0808101619151111', i='0004000004080806',
  l='0605090a0c080805', m='0000001a15151515', n='0000001619191111',
  o='0000000e1111120c', p='00000016191916181010', u='000000091111130d',
  v='0000001111121408', y='0000000911110f01021c', [' ']='00',
}
local function fileFace(g, data, width, height)
  local chars = {}
  for ch in pairs(data) do chars[#chars+1] = ch end
  table.sort(chars)
  local pixels=love.image.newImageData(#chars*(width+1)+1,height)
  for i=0,#chars do pixels:setPixel(i*(width+1),0,1,0,1,1) end
  for i,ch in ipairs(chars) do
    local rows=data[ch]
    for y=1,#rows,2 do
      local bits=tonumber(rows:sub(y,y+1),16)
      for x=0,width-1 do
        if math.floor(bits/2^(width-1-x))%2==1 then
          pixels:setPixel((i-1)*(width+1)+1+x,(y-1)/2+1,1,1,1,1)
        end
      end
    end
  end
  local face=g.newImageFont(pixels,table.concat(chars),1)
  face:setFilter('nearest','nearest')
  return face
end

function squad.fileType(g)
  if not squad.fileFont then squad.fileFont=fileFace(g,slugs,7,13) end
  return squad.fileFont
end

function squad.photoScript(g,caption)
  if not squad.penFont then squad.penFont=fileFace(g,pen,5,12) end
  g.setFont(squad.penFont)
  local x=-#caption*6
  for i=1,#caption do
    local ch=caption:sub(i,i)
    g.print(ch,x,52+math.floor(math.sin(i*1.9)*1.2),math.sin(i*8)*.065,2,2,0,0,-.23,0)
    x=x+((ch=='i' or ch=='l') and 9 or 12)
  end
end
end
do  -- src/ui/intel.lua
-- The red file on the commander's desk. Selection never spends intel.
local I = {}
squad.INTEL = I
local tabs = {
  {'Intelligence actions', 122, 228, {136,48,39}},
  {'Enemy intel', 354, 169, {67,91,56}},
  {'Tactical situation', 527, 211, {50,80,98}},
  {'HVTs', 742, 138, {144,93,32}},
}
local briefs = {
  {'Brief rangers', 25, 'Assemble your chalk and brief your boys on the situation.', '-10 heat'},
  {'Brief the main body', 15, 'Pass on intel to the troops on the ground to open up a new opportunity.', '+1 random mission on the board'},
  {'Brief contacts', 35, 'Trade intel with your contacts for a draw from the kill card deck.', 'Draw one kill card'},
  {'Brief the CIA', 25, 'Try to impress the CIA with strategic material.', '+5 merit'},
}

function I.open()
  I.tab, I.choice, I.note, I.dossier = 1, 1, nil, nil
end
I.open()

function I.resume(p)
  if p and p.reconIntelDraw then
    REPORT.kc = { profile=p, paid=true }
    desk.screen = 'killcard'
  end
end

local function blocked(p, n)
  if p.reconIntelDraw then return 'A card is waiting.' end
  if num(p.reconIntel,50) < briefs[n][2] then return 'Insufficient intel' end
  if n == 1 and num(p.reconHeat,0) <= 0 then return 'Heat is already zero' end
end

function I.spend(p, n)
  if not p or not briefs[n] or blocked(p,n) then return false end
  local note
  if n == 1 then
    local heat = num(p.reconHeat,0)
    p.reconHeat = math.max(0, heat-10)
    note = 'Rangers briefed. Heat fell by ' .. (heat-p.reconHeat) .. '.'
  elseif n == 2 then
    local b = BOARD.get(p)
    local count = #b.missions
    BOARD.get(p, true)
    if #b.missions == count then
      I.note = 'No room on the board. Intel kept.'
      return false
    end
    note = 'Added Operation ' .. b.missions[count+1].name .. '.'
  elseif n == 3 then
    p.reconIntelDraw = true
  else
    squad.MEMO.addMerit(p,5)
    note = 'CIA briefed. Merit increased by 5.'
  end
  p.reconIntel = num(p.reconIntel,50) - briefs[n][2]
  I.note = note
  squad.SAVE.save('intelligence briefing')
  I.resume(p)
  playSound('paperGrab')
  return true
end

local function intelHit(mx,my)
  if I.dossier then return I.dossierHit(mx,my) end
  if inRect(mx,my,834,169,44,42) then return 'close' end
  for i,t in ipairs(tabs) do
    if inRect(mx,my,t[2],I.tab==i and 111 or 119,t[3],I.tab==i and 50 or 42) then return 'tab',i end
  end
  if I.tab==3 then
    for i=1,#squad.STRAT do
      local y=252+(i-1)*44
      if inRect(mx,my,147,y,303,40) then return mx>=393 and 'reduce' or 'status',i end
    end
  end
  if I.tab==2 then
    local e=I.enemyHit(mx,my)
    if e then return 'enemy',e end
  end
  if I.tab ~= 1 then return end
  for i=1,4 do
    if inRect(mx,my,147,252+(i-1)*65,303,59) then return 'choice',i end
  end
  if inRect(mx,my,514,469,337,52) then return 'buy' end
end

function I.click(p,mx,my)
  local action,n = intelHit(mx,my)
  if action=='dclose' then I.dossier=nil
  elseif action=='dprev' then I.dossier.page=1
  elseif action=='dnext' then I.dossier.page=2
  elseif action=='dsheet' then return
  elseif action=='enemy' then I.dossier={unit=n,page=1}
  elseif action=='close' then desk.screen=nil
  elseif action=='tab' then I.tab,I.note=n,nil
  elseif action=='reduce' then
    local row=squad.STRAT[n]
    if squad.STRAT.value(row[1],p)<=0 then I.note=row[2]..' is already at 0%.' return end
    if num(p.reconIntel,50)<5 then I.note='Need 5 intel.' return end
    squad.STRAT.change(p,row[1],-1)
    p.reconIntel=num(p.reconIntel,50)-5
    I.note=row[2]..' reduced by 1%.'
    squad.SAVE.save('tactical situation')
  elseif action=='choice' then I.choice,I.note=n,nil
  elseif action=='buy' then I.spend(p,I.choice) return
  else return end
  playSound('paperSound')
end

local ink, faint, red, cream = {47,42,31},{99,85,60},{131,43,32},{246,237,206}
local function tint(g,c,a) g.setColor(c[1]/255,c[2]/255,c[3]/255,a or 1) end
local function rect(g,c,x,y,w,h,a)
  tint(g,c,a)
  g.rectangle('fill',x,y,w,h)
end
local function intelLabel(g,s,x,y,w,sz,c,align,plain)
  tint(g,c)
  local face = squad.fileType(g)
  g.setFont(face)
  local sy = sz/11
  local sx = math.min(sz/12.6, plain and 1.45 or w/math.max(1,face:getWidth(s)))
  local limit = math.ceil(w/sx)+1
  g.printf(s,x,y,limit,align or 'left',0,sx,sy)
  if not plain then
    tint(g,c,.62)
    g.printf(s,x+1,y,limit,align or 'left',0,sx,sy)
  end
end
local function stamp(g,s,x,y,w,sz,rot)
  g.push('all')
  g.translate(x,y)
  g.rotate(rot)
  tint(g,red,.86)
  g.setLineStyle('rough')
  g.setLineWidth(3)
  g.rectangle('line',0,0,w,sz+10)
  g.setLineWidth(1)
  g.rectangle('line',4,4,w-8,sz+2)
  intelLabel(g,s,8,5,w-16,sz,red,'center')
  for i=1,61 do
    rect(g,cream,(i*43)%w,(i*17+i*i*3)%(sz+10),1+i%4,1+i%2,.42)
  end
  g.pop()
end


-- ---- Enemy intel (tab 2) -----------------------------------------------------------
-- A polaroid for each enemy unit: a question mark until a body of that unit
-- has been searched (p.reconEnemyIntel, counted in world/structures), then
-- the unit's own sprite. Click one for its file: a redacted TOP SECRET
-- document; every 5 bodies searched declassify one more section (the
-- unit's name shows from the first): background and training, starting
-- health, combat skill (both with the tactical situation's Readiness), and
-- the weapons issued (the current spawn distribution). Two pages.
I.UNITS = {
  lfvc = { file = '01', history = 'Village and hamlet guerrillas: the part-time militia of the Front. Most are farmers by day, '
    .. 'organised in squads and platoons around their own village, given a few weeks of training at a local camp. They '
    .. 'carry old or captured weapons, lay booby traps, act as guides, porters and lookouts for the regular units, '
    .. 'and know every trail around their homes.' },
  rfvc = { file = '02', history = 'Full-time district and provincial companies and battalions. Recruited mostly from the best '
    .. 'of the local guerrillas and trained for some months in provincial camps, they fight inside their own province: '
    .. 'raids, ambushes and the defence of base areas, often with local force units as guides and reserves.' },
  mfvc = { file = '03', history = 'Regular battalions and regiments of the Liberation Army, under the military regions and COSVN. '
    .. 'Full-time soldiers with months of formal training, some of it in the North, and leaders schooled in the Viet '
    .. 'Minh war. Uniformed, well armed and disciplined; they move across provinces to mass for major attacks.' },
  nva = { file = '04', history = 'Regulars of the People\'s Army of Vietnam, sent south down the Ho Chi Minh trail. Mostly '
    .. 'conscripts given several months of infantry training in the North before a march of weeks or months. Most carry '
    .. 'an AK-47 or an SKS. RPD and RP-46 crews provide supporting fire. Scoped rifles are rare.' },
  commander = { file = '05', history = 'Military and political cadre: party members who lead the units and answer for them to the '
    .. 'Front. Veterans, often of the war against the French, trained in command and political work. They carry maps, '
    .. 'orders and rosters, and rarely move without guards.' },
  counter = { file = '06', history = 'Hunter-killer teams raised to find and destroy allied reconnaissance teams. Picked men from '
    .. 'regular units, trained as trackers and fast-moving pursuit troops; they watch the likely landing zones, follow '
    .. 'a team\'s trail and try to fix it until the main force arrives.' },
  sniper = { file = '07', history = 'Marksmen picked from the regular units and trained in sniper courses: concealment, range '
    .. 'estimation and patience. They work alone or in pairs to cover trails and landing zones, harass, and pin a '
    .. 'patrol down for the units moving in behind it.' },
  daccong = { file = '08', history = 'Sappers trained to slip through the wire at firebases and airfields. They travel light, '
    .. 'with mud and charcoal rubbed into bare skin. Patrols report little warning before four stick grenades land in quick '
    .. 'succession. Once the grenades are gone, the sapper fights with his issued weapon.' },
}
I.EVERY = 5
I.SLOTS = { { 156, 254, -.05 }, { 304, 252, .04 }, { 156, 388, .03 }, { 304, 386, -.04 },
  { 528, 214, .05 }, { 694, 212, -.03 }, { 528, 352, .02 }, { 694, 352, -.04 } }

local function searched(p, id) return math.floor(num(p and p.reconEnemyIntel and p.reconEnemyIntel[id], 0)) end
local function wname(tag)
  if tag=='scopedGarand' then return 'M1 Garand (scoped)' end
  local w = reconWeaponByTag[tag]
  return w and w.name or tostring(tag)
end

function I.weaponTable(id,p)
  local pool,total=squad.STRAT.distribution(id,p)
  local list,shares={},{}
  local function add(name,n) shares[name]=(shares[name] or 0)+n end
  for _,entry in ipairs(pool) do
    local tag,n=entry[1],entry[2]
    local w=reconWeaponByTag[tag]
    if tag=='american' then
      add('Captured US weapon (any)',n)
    elseif tag=='vcRpd' then add(w.name,n)
    elseif w.mags and #w.mags>1 then
      for _,mag in ipairs(w.mags) do
        add(w.name..' ('..mag.rounds..' rds)',n/#w.mags)
      end
    elseif w.attach then
      -- Combine randomly selected optics with dedicated sniper issue.
      local options=w.attach[1].options
      for _,o in ipairs(options) do
        local name=o.weaponTag and wname(o.weaponTag) or w.name
        if o.id~='none' and not o.weaponTag then name=name..' ('..o.name..')' end
        add(name,n/#options)
      end
    else
      add(w.name,n)
    end
  end
  for name,n in pairs(shares) do list[#list+1]={name,100*n/total} end
  table.sort(list,function(a,b)
    if a[2]==b[2] then return a[1]<b[1] end
    return a[2]>b[2]
  end)
  return list
end

local function unitStats(id, p)
  local u = squad.VC.byId[id]
  local ready = squad.STRAT.value('vcSupplyStatus', p)
  return u, squad.STRAT.count(u.health, 'vcSupplyStatus'), math.max(1, u.combat + math.floor(ready)), ready
end

-- The dossier photo advances through the painted patrol uniforms with
-- each search, independently of the random look sequence used by spawns.
function I.portrait(u,n)
  if n<1 then return nil end
  local img=rawget(_G,squad.VC.lookTag(u,1+n%u.looks)..'_idle')
  if type(img)=='userdata' then return img end
  return image('reconVC'..u.art..'Stand')
end

-- Older files have search counts only. Give them a representative
-- weapon from the unit's pool until a new search records the actual one.
local issue={lfvc='vcMosin',rfvc='vcSks',mfvc='ak47',nva='vcRpd',
  commander='vcMat49',counter='vcMat49s',sniper='vcSvd',daccong='vcMosin'}
function I.portraitWeapon(p,u)
  local tag=p.reconIntelWeapons and p.reconIntelWeapons[u.id]
  local gun=tag and rawget(_G,'top_'..tag)
  if type(gun)=='userdata' then return gun end
  return rawget(_G,'top_'..issue[u.id])
end

local function polaroid(g, p, i, hot)
  local u = squad.VC.units[i]
  local sl = I.SLOTS[i]
  if not u or not sl then return end
  local n = searched(p, u.id)
  g.push('all')
  g.translate(sl[1] + 66, sl[2] + 58)
  g.rotate(sl[3])
  rect(g, ink, -62, -54, 132, 120, .45)
  rect(g, { 244, 239, 220 }, -66, -58, 132, 118)
  if hot then rect(g, red, -66, -58, 132, 118, .12) end
  rect(g, { 40, 44, 36 }, -58, -50, 116, 84)
  if n > 0 then
    local img=I.portrait(u,n)
    if img then
      local w,h=img:getDimensions()
      local scale=math.min(100/w,74/h)
      g.setColor(1,1,1,1)
      local gun=I.portraitWeapon(p,u)
      if gun then
        -- Same idle grip and 2:1 weapon/body scale as the Steam renderer.
        g.draw(gun,-6,-12,-1.1,scale*2,scale*2,gun:getWidth()/2+2,gun:getHeight()/2)
      end
      g.draw(img,-6,-12,0,scale,scale,w/2,h/2)
    end
  else
    intelLabel(g, '?', -58, -32, 116, 44, { 210, 200, 170 }, 'center')
  end
  intelLabel(g, n > 0 and u.name or 'UNKNOWN', -60, 37, 120, 12, ink, 'center')
  intelLabel(g, n .. ' searched', -60, 50, 120, 10, faint, 'center', true)
  g.pop()
end

function I.enemyHit(mx, my)
  for i = 1, #squad.VC.units do
    local sl = I.SLOTS[i]
    if sl and inRect(mx, my, sl[1], sl[2], 132, 118) then return i end
  end
end

-- the file over the desk: 300-980 x 60-670
local D = { x = 300, y = 56, w = 680, h = 616 }
function I.dossierHit(mx, my)
  if inRect(mx, my, D.x + D.w - 44, D.y + 10, 34, 32) then return 'dclose' end
  if inRect(mx, my, D.x + 24, D.y + D.h - 46, 120, 32) then return 'dprev' end
  if inRect(mx, my, D.x + D.w - 144, D.y + D.h - 46, 120, 32) then return 'dnext' end
  if inRect(mx, my, D.x, D.y, D.w, D.h) then return 'dsheet' end
  return 'dclose'
end

local function bars(g, x, y, w, rows)
  for r = 1, rows do
    local bw = (r == rows) and w * (0.45 + (r * 37 % 40) / 100) or w - (r * 23 % 40)
    rect(g, { 18, 16, 14 }, x, y + (r - 1) * 18, bw, 13)
  end
end

local function section(g, x, y, num_, title, open, draw, rows)
  intelLabel(g, num_ .. '.  ' .. title, x, y, 600, 15, red)
  if open then return draw(y + 24) end
  bars(g, x, y + 24, 600, rows)
  return y + 24 + rows * 18 + 10
end

function I.drawDossier(g, p, hot)
  local d = I.dossier
  local u = squad.VC.units[d.unit]
  local info = I.UNITS[u.id] or { file = '0' .. d.unit, history = '' }
  local n = searched(p, u.id)
  local open = math.floor(n / I.EVERY)               -- sections declassified
  g.push('all')
  rect(g, { 0, 0, 0 }, 0, 0, 1280, 720, .45)
  rect(g, ink, D.x + 9, D.y + 10, D.w, D.h, .5)
  rect(g, { 214, 202, 166 }, D.x, D.y, D.w, D.h)
  rect(g, cream, D.x + 6, D.y + 6, D.w - 12, D.h - 12, .7)
  for j = 1, 160 do rect(g, faint, D.x + 14 + (j * 157) % (D.w - 30), D.y + 14 + (j * 89) % (D.h - 30), 2 + j % 5, 2, .05) end
  stamp(g, 'TOP SECRET', D.x + 236, D.y + 18, 208, 26, -.03)
  intelLabel(g, 'MACV-SOG  /  S-2  /  ENEMY ORDER OF BATTLE', D.x + 30, D.y + 66, 620, 14, faint, 'center')
  intelLabel(g, 'FILE VC-OB-' .. info.file .. '      PAGE ' .. d.page .. ' OF 2', D.x + 30, D.y + 86, 620, 13, faint, 'center')
  rect(g, faint, D.x + 30, D.y + 108, D.w - 60, 2)
  local x, y = D.x + 40, D.y + 122
  intelLabel(g, 'SUBJECT:', x, y, 110, 17, ink)
  if n >= 1 then intelLabel(g, u.name:upper(), x + 120, y, 460, 17, ink) else bars(g, x + 120, y + 2, 300, 1) end
  intelLabel(g, 'BODIES EXAMINED: ' .. n, x, y + 26, 600, 13, faint, 'left', true)
  y = y + 56
  local wnd = D.w - 80
  if d.page == 1 then
    local _, hp, cbt, ready = unitStats(u.id, p)
    y = section(g, x, y, '1', 'BACKGROUND AND TRAINING', open >= 1, function(yy)
      intelLabel(g, info.history, x, yy, wnd, 15, ink, 'left', true)
      local face = squad.fileType(g)
      local sx = math.min(15 / 12.6, 1.45)
      local _, lines = face:getWrap(info.history, math.ceil(wnd / sx) + 1)
      return yy + #lines * 15 * 13 / 11 + 14
    end, 6)
    y = section(g, x, y, '2', 'STRENGTH', open >= 2, function(yy)
      intelLabel(g, string.format('Starting health %d   (base %d, Readiness +%d%%)', hp, u.health, ready), x, yy, wnd, 15, ink, 'left', true)
      return yy + 34
    end, 1)
    y = section(g, x, y, '3', 'COMBAT SKILL', open >= 3, function(yy)
      intelLabel(g, string.format('Combat %d   (base %d, Readiness +%d)', cbt, u.combat, math.floor(ready)), x, yy, wnd, 15, ink, 'left', true)
      return yy + 34
    end, 1)
  else
    section(g, x, y, '4', 'WEAPONS ISSUED', open >= 4, function(yy)
      local list = I.weaponTable(u.id, p)
      local step=math.min(26,math.floor(330/#list))
      local size=math.min(15,step-4)
      for _, row in ipairs(list) do
        intelLabel(g, row[1], x + 10, yy, 380, size, ink, 'left', true)
        intelLabel(g, string.format(u.id=='nva' and '%.3f%%' or '%.2f%%', row[2]), x + 400, yy, 160, size, red, 'right', true)
        rect(g, faint, x + 10, yy + step - 3, 550, 1, .35)
        yy = yy + step
      end
      if u.id~='counter' and u.id~='sniper' then
        local quality=math.floor(squad.STRAT.value('vcWeaponStatus',p))
        intelLabel(g,'Weapon quality +'..quality..'%  /  Automatic weapon weight x'..string.format('%.2f',1+quality/100),x+10,yy+6,560,12,faint,'left',true)
      end
      return yy
    end, 12)
  end
  -- what it takes to read more
  local nextAt = (open + 1) * I.EVERY
  local msg = n < 1 and 'No body of this unit has been searched yet.'
    or (open >= 4 and 'File complete.' or ('Next section declassified at ' .. nextAt .. ' bodies searched.'))
  intelLabel(g, msg, D.x + 150, D.y + D.h - 40, D.w - 300, 13, faint, 'center', true)
  -- page buttons and close
  rect(g, hot == 'dprev' and red or ink, D.x + 24, D.y + D.h - 46, 120, 32, d.page > 1 and .9 or .25)
  intelLabel(g, '< PAGE 1', D.x + 24, D.y + D.h - 38, 120, 15, cream, 'center')
  rect(g, hot == 'dnext' and red or ink, D.x + D.w - 144, D.y + D.h - 46, 120, 32, d.page < 2 and .9 or .25)
  intelLabel(g, 'PAGE 2 >', D.x + D.w - 144, D.y + D.h - 38, 120, 15, cream, 'center')
  rect(g, hot == 'dclose' and red or ink, D.x + D.w - 44, D.y + 10, 34, 32)
  intelLabel(g, 'X', D.x + D.w - 44, D.y + 13, 34, 21, cream, 'center')
  g.pop()
end


-- ---- HVTs (tab 4) -------------------------------------------------------------------
-- The current high value target (field/hvt): its photo and file, and the
-- three steps (find, fix, finish), the ones not done yet blacked out.
local function hvtBars(g, x, y, w, rows)
  for r = 1, rows do rect(g, { 18, 16, 14 }, x, y + (r - 1) * 16, w - (r * 29) % 60, 11) end
end
local function wrapH(g, s, w, sz)
  local face = squad.fileType(g)
  local sx = math.min(sz / 12.6, 1.45)
  local _, lines = face:getWrap(s, math.ceil(w / sx) + 1)
  return #lines * sz * 13 / 11
end
function I.drawHVT(g, p)
  local H = squad.HVT
  local h = p.reconHVT
  local k = h and H.KINDS[h.kind]
  -- the photo
  g.push('all')
  g.translate(298, 368)
  g.rotate(-.04)
  rect(g, ink, -98, -98, 204, 196, .45)
  rect(g, { 244, 239, 220 }, -102, -104, 204, 196)
  rect(g, { 40, 44, 36 }, -92, -94, 184, 140)
  local img = k and image(k.pic)
  if img then
    local s = 120 / math.max(img:getWidth(), img:getHeight())
    g.setColor(0.93, 0.92, 0.86, 1)
    g.draw(img, 0, -24, 0, s, s, img:getWidth() / 2, img:getHeight() / 2)
  else
    intelLabel(g, '?', -92, -60, 184, 64, { 210, 200, 170 }, 'center')
  end
  intelLabel(g, h and h.name or 'NO CURRENT HVT', -96, 54, 192, 13, ink, 'center')
  if k then intelLabel(g, k.title, -96, 72, 192, 11, faint, 'center', true) end
  g.pop()
  local done = p.reconHVTDone or {}
  intelLabel(g, 'HVTs eliminated: ' .. #done, 147, 482, 303, 13, red)
  if done[#done] then intelLabel(g, 'Last: ' .. tostring(done[#done].name), 147, 500, 303, 11, faint, 'left', true) end
  -- the file
  intelLabel(g, 'S-2 / HIGH VALUE TARGET', 514, 189, 260, 15, red)
  stamp(g, 'TOP SECRET', 700, 184, 140, 20, .05)
  local x, w, y = 514, 335, 222
  if not h then
    local msg = 'You haven\'t found any indication of a HVT in your AO yet. Recce the area and find clues about high value targets.'
    intelLabel(g, msg, x, y, w, 14, ink, 'left', true)
    y = y + wrapH(g, msg, w, 14) + 10
  else
    intelLabel(g, h.file or '', x, y, w, 13, ink, 'left', true)
    y = y + wrapH(g, h.file or '', w, 13) + 8
  end
  rect(g, faint, x, y, w, 2, .6)
  y = y + 10
  local steps = {
    { 'FIND', h and ('Clue: ' .. tostring(h.clue) .. '. Target identified and locked in.') or nil },
    { 'FIX', h and h.phase >= 2 and 'Target fixed. It will be in your AO on every mission until it is destroyed.' or nil,
      h and h.phase == 1 and (num(h.fix, 0) .. '% - each clue found adds 25%') or nil },
    { 'FINISH', nil },
  }
  for n, st in ipairs(steps) do
    intelLabel(g, n .. '.  ' .. st[1], x, y, 200, 14, red)
    y = y + 18
    if st[2] then
      intelLabel(g, st[2], x + 12, y, w - 12, 12, ink, 'left', true)
      y = y + wrapH(g, st[2], w - 12, 12) + 6
    else
      hvtBars(g, x + 12, y, w - 12, 2)
      if st[3] then intelLabel(g, st[3], x + 16, y + 34, w - 20, 11, red, 'left', true) y = y + 14 end
      y = y + 38
    end
  end
  intelLabel(g, 'Reward: ' .. H.XP .. ' XP', x, math.max(y, 548), w, 13, red)
end

local function document(g,x,y,r)
  g.push()
  g.translate(x,y)
  g.rotate(r)
  rect(g,ink,6,7,206,250,.48)
  rect(g,{207,193,154},0,0,206,250)
  rect(g,cream,4,4,198,242,.63)
  stamp(g,'CLASSIFIED',22,17,122,19,-.04)
  for j=1,13 do
    rect(g,ink,19,57+j*11,167-(j*29)%62,j==4 and 8 or 3,j==4 and .9 or .38)
  end
  g.pop()
end

-- Sample the actual three scenes at the resolution of the printed photos.
local function photo(g,n,x,y,angle)
  local img = image('reconIntelPhoto'..n)
  if not img then return end
  if not I.mono then
    I.mono = g.newShader([[
      vec4 effect(vec4 color, Image src, vec2 uv, vec2 screen) {
        vec2 grid = vec2(112.0,63.0);
        vec2 pt = (floor(uv*grid)+0.5)/grid;
        vec3 rgb = vec3(0.0);
        for (int i=-1; i<=1; ++i) {
          for (int j=-1; j<=1; ++j) {
            rgb += Texel(src,pt+vec2(float(i),float(j))/(grid*3.0)).rgb/9.0;
          }
        }
        float v = dot(rgb,vec3(0.299,0.587,0.114));
        v = floor(clamp((v-0.23)*1.7+0.34,0.0,1.0)*16.0+0.5)/16.0;
        return vec4(vec3(v),1.0);
      }
    ]])
  end
  g.push('all')
  g.translate(x,y)
  g.rotate(angle)
  rect(g,{20,13,7},-116,-80,246,180,.54)
  rect(g,{188,177,151},-123,-88,246,179)
  rect(g,{244,239,220},-123,-90,246,178)
  rect(g,ink,-114,-82,228,130)
  g.setColor(1,1,1,1)
  g.setShader(I.mono)
  g.draw(img,-112,-80,0,224/img:getWidth(),126/img:getHeight())
  g.setShader()
  g.pop()
end

local function intelDesk(g)
  drawWood(g,720)
  local board = image(TABLE.img)
  rect(g,{14,9,5},TABLE.x+10,TABLE.y+10,board:getWidth()*TABLE.s,board:getHeight()*TABLE.s,.45)
  g.setColor(1,1,1,1)
  g.draw(board,TABLE.x,TABLE.y,0,TABLE.s,TABLE.s)
  document(g,105,275,-.18)
  document(g,174,379,.18)
  document(g,629,349,-.13)
  document(g,925,20,.11)
  document(g,1008,363,.19)
  photo(g,1,1037,185,-.098)
  photo(g,2,1060,356,.088)
  photo(g,3,1031,526,-.06)
  local cup=image('reconDeskCoffee')
  if cup then
    g.setColor(1,1,1,1)
    drawProp(g,{x=1163,y=625,r=-14,s=6},cup)
  end
end

local function intelFile(g,hot,index)
  rect(g,{23,14,6},115,161,796,452,.53)
  rect(g,{99,33,26},105,153,796,451)
  rect(g,{148,53,41},105,153,796,444)
  for i,t in ipairs(tabs) do
    local y=I.tab==i and 111 or 119
    rect(g,ink,t[2]+4,y+4,t[3],43,.55)
    rect(g,t[4],t[2],y,t[3],166-y)
    if hot=='tab' and index==i then rect(g,cream,t[2],y,t[3],166-y,.14) end
    intelLabel(g,t[1],t[2]+10,y+9,t[3]-20,19,cream,'center')
    if I.tab==i then rect(g,cream,t[2]+9,y+37,t[3]-18,4) end
  end
  rect(g,{172,144,98},120,167,764,420)
  rect(g,{225,209,167},118,162,359,420)
  rect(g,{238,225,188},482,162,401,420)
  for j=1,5 do
    rect(g,ink,478-4*j,162,4,420,.17/j)
    rect(g,ink,478+4*j,162,4,420,.19/j)
  end
  for j=1,380 do
    rect(g,faint,126+(j*157)%742,166+(j*137+math.floor(j/5)*13)%406,3+j%7,3,.045)
  end
  for _,y in ipairs({205,546}) do
    rect(g,ink,466,y,25,6,.42)
    rect(g,{142,136,111},467,y-2,23,5)
    rect(g,cream,469,y-2,18,2,.8)
  end
  rect(g,hot=='close' and red or ink,840,173,33,32)
  intelLabel(g,'X',840,175,33,21,cream,'center')
end

function I.draw(g,p)
  local hot,index=intelHit(love.mouse.getPosition())
  g.push('all')
  intelDesk(g)
  intelFile(g,hot,index)
  intelLabel(g,'INTELLIGENCE',147,178,303,30,ink)
  if I.tab==2 then
    stamp(g,'CLASSIFIED',704,178,116,17,-.055)
  else
    stamp(g,'CLASSIFIED',668,184,148,22,-.074)
  end
  intelLabel(g,'MACV   /   S-2   /   VIETNAM',148,216,305,15,faint)
  rect(g,faint,147,241,303,2)
  if I.tab==1 then
    for i,b in ipairs(briefs) do
      local y=252+(i-1)*65
      local active=i==I.choice
      rect(g,active and red or faint,147,y,303,59,active and 1 or (hot=='choice' and index==i and .26 or .11))
      intelLabel(g,b[1],159,y+18,220,19,active and cream or ink)
      intelLabel(g,'-'..b[2],380,y+16,55,21,active and cream or red,'right')
    end
    local b = briefs[I.choice]
    intelLabel(g,'S-2 / FILE 0'..I.choice,514,189,148,15,red)
    intelLabel(g,b[1],514,230,342,26,ink)
    intelLabel(g,b[3],514,274,336,18,ink,'left',true)
    rect(g,faint,514,363,337,2,.55)
    intelLabel(g,'RESULT',514,376,330,15,faint)
    intelLabel(g,b[4],514,403,337,20,red)
    local why=blocked(p,I.choice)
    local btn=why and {107,100,83} or (hot=='buy' and {63,91,47} or {52,69,41})
    rect(g,ink,517,473,337,52,.36)
    rect(g,btn,514,469,337,52)
    intelLabel(g,why or ('Spend '..b[2]..' intel'),514,481,337,22,cream,'center')
    if I.note then intelLabel(g,I.note,509,533,350,15,red,'center',true) end
  elseif I.tab==3 then
    local T=squad.STRAT
    local selected=(hot=='status' or hot=='reduce') and index
    for i,row in ipairs(T) do
      local y=252+(i-1)*44
      local v=T.value(row[1],p)
      rect(g,faint,147,y,242,40,selected==i and .26 or .09)
      intelLabel(g,row[2],154,y+11,155,17,ink)
      intelLabel(g,(v>0 and '+' or '')..v..'%',312,y+11,70,17,red,'right')
      rect(g,(num(p.reconIntel,50)>=5 and v>0) and red or faint,393,y,57,40,hot=='reduce' and selected==i and 1 or .81)
      intelLabel(g,'-1%',393,y+11,57,17,cream,'center')
    end
    intelLabel(g,'S-2 / SITREP',514,189,148,15,red)
    intelLabel(g,'Tactical situation',514,231,335,25,ink)
    rect(g,faint,514,268,335,2)
    intelLabel(g,selected and T[selected][2] or 'Enemy capabilities',514,287,335,20,red)
    intelLabel(g,selected and T[selected][3] or 'Move over an entry to see how it affects the campaign.',514,321,332,18,ink,'left',true)
    rect(g,faint,514,443,335,2)
    intelLabel(g,'Each -1% costs 5 intel.',514,465,335,19,ink)
    if I.note then intelLabel(g,I.note,514,512,335,16,red) end
  elseif I.tab==4 then
    I.drawHVT(g,p)
  elseif I.tab==2 then
    for i=1,#squad.VC.units do polaroid(g,p,i,hot=='enemy' and index==i) end
    intelLabel(g,'S-2 / ORDER OF BATTLE',510,182,182,15,red)
    intelLabel(g,'Search enemy dead to build the file. Click a photo to read it.',514,500,335,14,ink,'left',true)
  else
    intelLabel(g,tabs[I.tab][1],147,258,300,26,ink)
  end
  rect(g,ink,147,521,303,2,.5)
  intelLabel(g,'INTEL  '..math.floor(num(p.reconIntel,50)),147,535,98,17,red)
  intelLabel(g,'HEAT  '..math.floor(num(p.reconHeat,0)),259,535,86,17,ink)
  intelLabel(g,'MERIT  '..squad.MEMO.merit(p),354,535,96,17,ink,'right')
  if I.dossier then I.drawDossier(g,p,hot) end
  g.pop()
end
end
do  -- src/campaign/save.lua
-- ---------------------------------------------------------------------------
-- Recon's own save file
--
-- Everything Recon keeps (the profile fields named recon*: career, roster,
-- memos, board, heat, intel, kill cards, unlocks ...) is saved to
-- reconSave.lua in the game's save folder, written with the game's own
-- serializer (includes/ser), and no longer goes into the game's saves
-- (saveMNB3.lua, saveMNB2.lua, backUp.lua): those are written without it.
-- The first save of each launch first copies the old file to
-- reconSave_backup.lua.
--
-- In the game, the Recon fields still sit on the profile table (player) as
-- before, so the rest of the mod is unchanged: they are put on it when the
-- game loads or reloads a profile, and gathered from it to save. They are
-- shared by every vanilla profile (Campaign and MnB2 alike).
--
-- Older saves: if there is no reconSave.lua yet, the Recon fields found in
-- the loaded game save are taken over (and saved to the new file at once).
-- ---------------------------------------------------------------------------
squad.SAVE = { FILE = 'reconSave.lua', BACKUP = 'reconSave_backup.lua', EVERY = 5,
  data = nil, bound = nil, last = nil, t = 0, backedUp = false }
local S = squad.SAVE

local function isReconKey(k) return type(k) == 'string' and k:sub(1, 5) == 'recon' end

function S.serializer()
  if S.ser == nil then
    local ok, f = pcall(require, 'includes/ser')
    S.ser = (ok and type(f) == 'function') and f or false
    if not S.ser then log('Recon save: the game serializer was not found (' .. tostring(f) .. ').') end
  end
  return S.ser or nil
end

function S.write(name, text)
  local w = S.rawWrite or love.filesystem.write
  local ok, res = pcall(w, name, text)
  return ok and res ~= false
end

-- the profile that is really the player's (during a mission: the one put aside)
function S.target()
  if session and type(session.profile) == 'table' then return session.profile end
  return currentPlayer()
end

-- the Recon fields of a profile, as a new table (same values)
function S.gather(p)
  local t = {}
  for k, v in pairs(p) do if isReconKey(k) then t[k] = v end end
  return t
end

function S.load()
  S.data = {}
  if love.filesystem.getInfo(S.FILE) then
    local ok, t = pcall(function() return love.filesystem.load(S.FILE)() end)
    if ok and type(t) == 'table' then
      for k, v in pairs(t) do if isReconKey(k) then S.data[k] = v end end
      S.loaded = true
      log('Recon save loaded (' .. S.FILE .. ').')
    else
      -- unreadable: keep it as it is (a backup is made before it is replaced)
      log('Recon save could not be read: ' .. tostring(t) .. '. Using the game save.')
    end
  end
end

-- each frame: the Recon fields on the current profile; a reloaded or
-- swapped profile gets them again
function S.sync()
  local p = S.target()
  if type(p) ~= 'table' then return end
  if not S.data then
    S.load()
    if not S.loaded then
      S.data = S.gather(p)                       -- first run: take them from the game save
      S.migrate = true
      log('Recon save: taking over the Recon fields of the game save.')
    end
  end
  if p == S.bound then return end
  local old = S.bound
  if type(old) == 'table' then S.data = S.gather(old) end   -- (empty after a profile reset)
  for k in pairs(S.gather(p)) do p[k] = nil end  -- leftovers of the game save: the Recon save wins
  for k, v in pairs(S.data) do p[k] = v end
  for _, d in ipairs(p.reconRoster or {}) do
    skillTable(d)
    statTable(d)
  end
  S.bound = p
  if S.migrate then S.migrate = nil S.save('first save') end
end

function S.text()
  local p = S.target()
  local ser = S.serializer()
  if type(p) ~= 'table' or not ser or p ~= S.bound then return nil end
  S.data = S.gather(p)
  local ok, text = pcall(ser, S.data)
  if not ok then log('Recon save: could not serialize: ' .. tostring(text)) return nil end
  return text
end

-- writes reconSave.lua if anything changed; true when the file is up to date
function S.save(why)
  local text = S.text()
  if not text then return false end
  if text == S.last then return true end
  if not S.backedUp then
    S.backedUp = true
    if love.filesystem.getInfo(S.FILE) then
      local okR, old = pcall(love.filesystem.read, S.FILE)
      if okR and type(old) == 'string' then S.write(S.BACKUP, old) end
    end
  end
  if not S.write(S.FILE, text) then
    log('Recon save: could not write ' .. S.FILE .. '.')
    return false
  end
  S.last = text
  if why then log('Recon saved (' .. why .. ').') end
  return true
end

function S.tick(dt)
  S.sync()
  if session then return end                    -- saved when the mission is over
  S.t = S.t + (dt or 0)
  if S.t >= S.EVERY then
    S.t = 0
    S.save()
  end
end

-- the game writes one of its saves (text = what it is writing): Recon's own
-- file first, then the game's without the Recon fields
function S.gameSave(filename, text)
  local p = currentPlayer()
  if session or type(p) ~= 'table' or p ~= S.bound or not S.save('with the game save') then return text end
  local keys = S.gather(p)
  if next(keys) == nil then return text end
  local ser = S.serializer()
  for k in pairs(keys) do p[k] = nil end
  local ok, clean = pcall(ser, p)
  for k, v in pairs(keys) do p[k] = v end
  if ok and type(clean) == 'string' then return clean end
  return text
end
end
do  -- src/campaign/debug_api.lua
-- ---------------------------------------------------------------------------
-- ReconDebug: a small global table for debug tools (Cheeki's F7 debug menu,
-- Recon patch v1.7.5: its Recon page). Main menu only: profile() is nil
-- during a mission. Changes are kept by Recon's own save (campaign/save.lua).
-- ---------------------------------------------------------------------------
local D = { version = '0.48.1' }

function D.profile()
  if session then return nil end
  local p = currentPlayer()
  return type(p) == 'table' and p or nil
end
function D.intel(p) return math.floor(num(p.reconIntel, 50)) end
function D.addIntel(p, n) p.reconIntel = num(p.reconIntel, 50) + num(n, 0) end
function D.heat(p) return clamp(math.floor(num(p.reconHeat, 0)), 0, 100) end
function D.addHeat(p, n) p.reconHeat = clamp(num(p.reconHeat, 0) + num(n, 0), 0, 100) end
function D.rank(p) return squad.career(p).rank end
function D.rankName(r) return squad.MEMO.rankName(r) end
-- the career rank, with XP at the start of that rank (no promotion memo);
-- the armory and pistols follow it
function D.setRank(p, r)
  local c = squad.career(p)
  r = clamp(math.floor(num(r, 1)), 1, 13)
  c.rank = r
  local xp = 0
  if r > 1 and type(nextLevel) == 'function' then
    local ok, v = pcall(nextLevel, r - 1)
    if ok and type(v) == 'number' then xp = v end
  end
  c.xp = xp
  if type(squad.syncWeapons) == 'function' then pcall(squad.syncWeapons, p) end
  log('Debug: career rank set to ' .. D.rankName(r) .. '.')
end

function D.spawnVehicle(kind,x,y)
  if not session or not squad.BTR then return false,'Start a Recon patrol first.' end
  if kind~='btr152' and kind~='zil151' and kind~='zil151dshk' then
    return false,'Unknown Recon carrier.'
  end
  return squad.BTR.debugSpawn(currentPlayer(),kind,x,y)
end

rawset(_G, 'ReconDebug', D)
end
local guard; do  -- src/core/guards.lua
-- ---------------------------------------------------------------------------
-- Function guards / wrappers (installed once the game has loaded)
-- ---------------------------------------------------------------------------
function guard(name, when, replacement)
  local native = rawget(_G, name)
  if type(native) ~= 'function' then return end
  _G[name] = function(...)
    if when() then
      if replacement then return replacement(...) end
      return
    end
    return native(...)
  end
end

end
do  -- src/field/vc.lua
-- ---------------------------------------------------------------------------
-- Infantry rendering and shared Flash voice banks. See vc_types.lua.
squad.VC = { TAG = 'reconLFVC', PRONE = { pinned = true, proneAim = true, proneFire = true },
  PINNED = { pinned = true, pinCover = true } }

-- Pinned (flat, the weapon held across at his hat, as in
-- Recon-VC-Pinned-AK): the game would draw the weapon side on along his
-- body, so while the world is drawn a pinned VC's weapon tag points at empty
-- art (restored right after) and his game frame is empty too; the mod draws
-- him itself (squad.VC.drawPinned): his equipped top sprite across
-- under the hands, then the unit's pinned frame over it.
squad.VC.pinTags = {}
function squad.VC.pinTag(tag)
  local t = squad.VC.pinTags[tag]
  if t then return t end
  t = tostring(tag) .. 'ReconPin'
  if not squad.VC.blank then
    squad.VC.blank = love.graphics.newImage(love.image.newImageData(2, 2))
  end
  rawset(_G, 'side_' .. t, squad.VC.blank)
  rawset(_G, 'top_' .. t, squad.VC.blank)
  squad.VC.pinTags[tag] = t
  return t
end
-- Spot credit persists, but the current contact timer expires. Neither
-- alone should reveal a shoulder weapon (including one on a hidden gunner).
local function rpgVisible(s)
  return s.reconSpotted and num(s.flagged,0)>0 and not s.reconGunner
end

function squad.VC.dropRPG(p,s)
  if not s.reconRPG or num(s.improvedFaust,0)<=0 then return end
  -- Blast deaths can call dropLoot twice. Consume the proxy before vanilla
  -- builds its pickups, without touching the soldier's other equipment.
  s.improvedFaust=0
  if not (p and p.deco and top_reconRPG2) then return end
  local angle=num(s.rotation,0)
  local tube={name='top_reconRPG2',size=7,rotation=angle+math.pi/2,
    x=s.x+18*math.cos(angle),y=s.y+18*math.sin(angle)}
  if rpgVisible(s) then
    p.deco[#p.deco+1]=tube
  else
    squad.SPOT.register(tube,{kind='discard',noStats=true,onReveal=function(o)
      squad.SPOT.remove(o)
      p.deco[#p.deco+1]=o
    end})
  end
end

function squad.VC.hidePinnedGuns(p)
  local swapped = {}
  if not squad.VC.pinnedImg then return swapped end
  for _, s in ipairs(p and p.deployedTroops or {}) do
    local w = s.weapon
    -- Suppress only the native pack during rendering. The AI owns the charge.
    -- The charge is spent before the firing frame. Keep the launcher
    -- through bazooka2 until native AI emits the spent tube in bazooka3.
    if s.reconRPG and (s.improvedFaust>0 or (s.state=='bazooka2' and s.improvedFaustFired==1))
      and top_reconRPG2 and alive(s) then
      swapped[#swapped+1]={s,'improvedFaust',s.improvedFaust}
      s.improvedFaust=0
      s.reconDrawRPG=rpgVisible(s)
    end
    if s.reconGunner and alive(s) then
      -- Draw only the mounted pose above the truck, never a rifle underneath.
      swapped[#swapped+1]={s,'flagged',s.flagged}
      s.flagged=0
    elseif squad.VC.flat[s.tag] and squad.VC.PINNED[s.state] and type(w) == 'table' and type(w.tag) == 'string' then
      swapped[#swapped + 1] = { w, 'tag', w.tag }
      w.tag = squad.VC.pinTag(w.tag)
    end
  end
  return swapped
end

-- Rotate the equipped top sprite across the pinned character's hands.
squad.VC.topCentre={m1={45,58},bar={45,60},shotgun={45,59},browningAuto5={45,59},swedishK={46,56},m1Carbine={44,54},m2CarbineA1={44,54}}
for _,w in ipairs(RECON_WEAPONS.enemy) do squad.VC.topCentre[w.tag]=w.topCentre or {46.5,56.5} end
function squad.VC.drawPinned(p)
  if not squad.VC.pinnedImg then return end
  local g = love.graphics
  local showAll = num(rawget(_G, 'showEnemy'), 0) == 1
  for _, s in ipairs(p.deployedTroops or {}) do
    local body = squad.VC.flat[s.tag]
    if body and not s.reconGunner and squad.VC.PINNED[s.state] and num(s.dead,0)==0 and type(s.x)=='number'
      and (num(s.flagged,0)>0 or showAll) then
      local bw,bh = body:getDimensions()
      local a = showAll and 1 or math.min(1,s.flagged*100/255)
      local rot = num(s.rotation,0)
      g.setColor(0,0,0,math.min(a,100/255))
      g.draw(body,s.x+2,s.y+2,rot,.5,.5,bw/2,bh/2)
      g.setColor(1,1,1,a)
      local tag = type(s.weapon)=='table' and s.weapon.tag
      if tag and tag:match('ReconPin$') then tag=tag:gsub('ReconPin$','') end
      local top = tag and rawget(_G,'top_'..tag)
      if type(top)=='userdata' then
        local base=reconVariants[tag] and reconVariants[tag].base.tag or tag
        local mid=squad.VC.topCentre[base] or squad.AMMO.GRIP[base] or {top:getWidth()/2,top:getHeight()/2}
        local c,sn=math.cos(rot),math.sin(rot)
        g.draw(top,s.x-15*sn,s.y+15*c,rot+math.pi/2,1,1,mid[1],mid[2])
      end
      g.draw(body,s.x,s.y,rot,.5,.5,bw/2,bh/2)
    end
    if s.reconDrawRPG and rpgVisible(s) and alive(s) and s.onFire==0 then
      g.setColor(1,1,1,math.min(1,s.flagged*100/255))
      g.push()
      g.translate(s.x,s.y)
      g.rotate(s.rotation)
      if s.state=='bazooka1' or s.state=='bazooka2' then
        -- Align the tube with the two grips on the modular aim frame.
        g.draw(top_reconRPG2,-6,4,math.rad(166),1,1,44.5,64)
      else
        local back=squad.VC.PINNED[s.state] and -15 or -10
        g.draw(top_reconRPG2,0,back,-math.pi/2,.6,.6,44.5,59)
      end
      g.pop()
    end
  end
  g.setColor(1,1,1,1)
end

-- Voices: during a mission the game's axis voice lines are swapped for
-- stand-ins (silenceChatter). The game plays a line as clone, setVolume(
-- stepScale(speaker)), play: stepScale tells who speaks, and a Local Force
-- VC says the closest flash Recon line instead (assets/reconVC_<set><n>.mp3);
-- anyone else stays silent, as before.
squad.VC.MAP = {
  germ = { 'viet', 'vietorder' }, germIdle = { 'vietchill' }, germFiring = { 'vietfight' },
  germPinned = { 'vietalert', 'vietmad' }, germReload = { 'viet' }, germJam = { 'vietmad' },
  germBleed = { 'viethurt' }, germCasualty = { 'vietmad', 'vcsave' }, germBack = { 'vietorder' },
  germTrapDoor = { 'vietorder' }, germFrag = { 'vietalert' }, germFragWarn = { 'vietalert' },
  germArtyWarn = { 'vietalert' }, germPlaneWarn = { 'vietalert' }, germTankWarn = { 'vietalert' },
  germBazoookaWarn = { 'vietalert' }, germFlareInc = { 'vietalert' }, germHurt = { 'vchurt' },
  axisHurt = { 'vchurt', 'viethurt' }, axisSwing = { 'vietfight' }, huh = { 'vietalert' },
  intelSpeak = { 'vietTransmit' }, ironCrossCall = { 'viethappy' }, germanCharge = { 'vietfight' },
}
squad.VC.lines = {}

function squad.VC.say(prefix, vol, pitch)
  local d = R.voiceDude
  if type(d) ~= 'table' or not squad.VC.isUnit(d) or d.reconSilent then return end
  if (d.reconUnit=='sniper' or d.reconUnit=='counter') and
    (prefix=='germIdle' or prefix=='germ') then return end
  local cats = squad.VC.MAP[prefix] or { 'viet' }
  if (prefix == 'axisHurt' or prefix == 'germHurt') and (num(d.dead, 0) ~= 0 or num(d.health, 1) <= 0) then
    cats = { 'vcdeath' }
  end
  local pool = {}
  for _, c in ipairs(cats) do
    for _, src in ipairs(squad.VC.lines[c] or {}) do pool[#pool + 1] = src end
  end
  if #pool == 0 then return end
  local ok, s = pcall(function() return pool[love.math.random(1, #pool)]:clone() end)
  if not ok or not s then return end
  pcall(function()
    s:setVolume(clamp(num(vol, 1), 0, 1))
    s:setPitch(clamp(num(pitch, 1), 0.5, 2))
    s:play()
  end)
end

-- a stand-in for one of the game's axis voice sounds
function squad.VC.voiceSource(prefix)
  local noop = function() end
  local mt = { __index = function() return noop end }
  local src = setmetatable({}, mt)
  src.clone = function()
    local o = setmetatable({ vol = 1, pitch = 1 }, mt)
    o.setVolume = function(self, v) self.vol = v end
    o.setPitch = function(self, v) self.pitch = v end
    o.play = function(self) squad.VC.say(prefix, self.vol, self.pitch) end
    return o
  end
  src.play = function() squad.VC.say(prefix, 1, 1) end
  return src
end

-- Your soldiers in Vietnam greens: every allied_<state> frame (the 29th
-- Division grunt the squad uses) redrawn once through a shader: the pale
-- field jacket and the grey helmet become OG-107 green, the tan webbing goes
-- olive; skin, boots and outlines stay. Swapped in for a mission only.
squad.GREEN = {}
squad.GREEN_SHADER = [[
  vec4 effect(vec4 c, Image t, vec2 tc, vec2 sc) {
    vec4 p = Texel(t, tc);
    if (p.a <= 0.0) return p;
    vec3 col = p.rgb;
    float mx = max(col.r, max(col.g, col.b));
    float mn = min(col.r, min(col.g, col.b));
    float lum = dot(col, vec3(0.299, 0.587, 0.114));
    if (mx - mn < 0.16 && lum > 0.33 && !(col.r > col.g + 0.03 && col.g > col.b + 0.10)) {
      col = mix(vec3(0.24, 0.29, 0.16), vec3(0.55, 0.60, 0.38), min(1.0, (lum - 0.33) / 0.5));
    } else if (col.r > col.g && col.g > col.b && col.r - col.b > 0.15 && col.r - col.b < 0.35 && lum < 0.55) {
      col = vec3(col.r * 0.82, col.g * 0.9, col.b * 0.75);
    }
    return vec4(col, p.a) * c;
  }
]]
function squad.greenUniforms()
  local ok, sh = pcall(love.graphics.newShader, squad.GREEN_SHADER)
  if not ok then log('Uniform shader failed: ' .. tostring(sh)) return end
  local names = {}
  for name, v in pairs(_G) do
    if type(name) == 'string' and name:match('^allied_') and type(v) == 'userdata' then
      local okT, isImg = pcall(function() return v:typeOf('Image') end)
      if okT and isImg then names[#names + 1] = name end
    end
  end
  local g = love.graphics
  for _, name in ipairs(names) do
    local img = rawget(_G, name)
    local okC, green = pcall(function()
      local w, h = img:getDimensions()
      local cv = g.newCanvas(w, h)
      g.push('all')
      g.setCanvas(cv)
      g.clear(0, 0, 0, 0)
      g.origin()
      g.setShader(sh)
      g.setBlendMode('replace')
      g.setColor(1, 1, 1, 1)
      g.draw(img, 0, 0)
      g.pop()
      local out = g.newImage(cv:newImageData())
      out:setFilter(img:getFilter())
      cv:release()
      return out
    end)
    if okC and green then squad.GREEN[name] = green end
  end
  log(string.format('Vietnam uniforms: %d allied frames recoloured.', #names))
  -- prisoners, pilots and informants on the ground keep the plain greens
  rawset(_G, 'reconGreen_idle', squad.GREEN.allied_idle or rawget(_G, 'allied_idle'))
  rawset(_G, 'reconGreen_dead', squad.GREEN.allied_dead or rawget(_G, 'allied_dead'))
  squad.MEN.rangers(names)
end

function squad.VC.install()
  local states = {}
  for name, v in pairs(_G) do
    if type(name) == 'string' and type(v) == 'userdata' then
      local st = name:match('^axis_(.+)$')
      if st then states[#states + 1] = st end
    end
  end
  if not squad.VC.installFrames(states) then return false end
  local lines = 0
  for name, v in pairs(_G) do
    if type(name) == 'string' and type(v) == 'userdata' then
      local set = name:match('^reconVC_(%a+)%d+$')
      if set then
        squad.VC.lines[set] = squad.VC.lines[set] or {}
        table.insert(squad.VC.lines[set], v)
        lines = lines + 1
      end
    end
  end
  -- who is speaking: the game passes the speaker to stepScale for the volume
  local step = rawget(_G, 'stepScale')
  if type(step) == 'function' then
    _G.stepScale = function(dude, ...)
      R.voiceDude = dude
      return step(dude, ...)
    end
  end
  log(string.format('Recon infantry installed (%d states, %d voice lines).', #states, lines))
  return true
end

-- Replace the native spawn rolls for these items, leaving the native
-- infantry AI, weapon animations, projectiles and ammunition use intact.
function squad.VC.issueSupport(s)
  local id=s.reconUnit
  if id~='nva' and id~='mfvc' then return end
  local rnd=love.math.random
  s.improvedFaust=rnd(1,100)<=2 and 1 or 0
  s.reconRPG=s.improvedFaust==1
  s.mortar=rnd(1,100)==1 and 6 or 0
  s.rifleGrenade=0
  s.weapon.rgCapable=0
  if s.weapon.tag~='ak47' then return end
  -- Allocate 2% of all soldiers within the existing AK share. This keeps
  -- the primary weapon table unchanged and avoids unusable grenades.
  local pool,total=squad.STRAT.distribution(id)
  for _,entry in ipairs(pool) do
    if entry[1]=='ak47' then
      if rnd(1,entry[2]*100)<=2*total then
        s.rifleGrenade=rnd(1,3)
        s.weapon.rgCapable=1
      end
      return
    end
  end
end

function squad.VC.make(s,id,weapon,mounted)
  local u = squad.VC.byId[id] or squad.VC.units[1]
  s.tag,s.name,s.reconUnit=squad.VC.lookTag(u,squad.VC.dealLook(u)),u.name,u.id
  s.trackName=(u.id=='nva' and 'an ' or 'a ')..u.name
  s.reconTrackExperience,s.reconRank=u.xp,u.rank
  s.health=squad.STRAT.count(u.health,'vcSupplyStatus')
  s.maxHealth=s.health
  -- Readiness: +1 combat for each % (negative: less), never under 1
  s.skill=math.max(1,u.combat+math.floor(squad.STRAT.value('vcSupplyStatus')))
  s.helmet=0
  if id=='daccong' then s.frags=0 end -- only the scripted volley owns grenades
  if type(s.weapon)~='table' then s.weapon={} end
  weaponCreator(s.weapon,weapon or squad.STRAT.roll(u.id))
  if not mounted then squad.VC.issueSupport(s) end
  return s
end

function squad.VC.spawn(x, y, id, weapon, mounted)
  local p = currentPlayer()
  if not p or type(spawnAxisTroops) ~= 'function' or type(p.deployedTroops) ~= 'table' then
    return false, 'The game cannot spawn soldiers here.'
  end
  local before = #p.deployedTroops
  spawnAxisTroops(x, y, '')
  if #p.deployedTroops <= before then return false, 'No soldier was made.' end
  squad.VC.make(p.deployedTroops[#p.deployedTroops],id,weapon,mounted)
  return true
end

end
do  -- src/field/uniforms.lua
-- ---------------------------------------------------------------------------
-- The men's sprites. Every look of a unit is one
-- sheet, assets/sprites/reconMen_<men><look>.png, cut into the game's body
-- frames when Recon starts. Painted on the Modular Soldiers rig (HappiCroco).
-- Each box is { x, y, width, height }; the soldier stands at its middle.
local MEN = {}
squad.MEN = MEN
-- The enemy: painted by hand on Modular Soldiers sheets (Local Force on the crew
-- one, the sniper on the infiltrator one, the rest on the axis one), so each unit's
-- frames have their own sizes
MEN.LF = {
  flat={0,0,78,172}, proneAim={78,0,74,122}, dead={152,0,94,116}, reload3={246,0,82,94},
  unjam1={328,0,80,94}, reload6={408,0,76,92}, unjam2={484,0,82,92}, faustToss={0,172,90,84},
  fragThrow3={90,172,72,84}, attack3={162,172,94,78}, fragThrow2={256,172,76,74}, reload9={332,172,68,74},
  observe={400,172,88,72}, reload7={488,172,74,70}, reload1={562,172,72,68}, reload2={0,256,72,68},
  reload8={72,256,64,68}, fragThrow1={136,256,62,66}, idle={198,256,66,66}, parry={264,256,56,66},
  reload5={320,256,74,66}, attack1={394,256,72,62}, call={466,256,96,62}, reload4={562,256,72,62},
  aim={0,324,62,60} }
MEN.RF = {
  flat={0,0,82,164}, proneAim={82,0,76,132}, dead={158,0,94,116}, unjam1={252,0,88,106},
  unjam2={340,0,90,104}, reload6={430,0,74,100}, reload3={504,0,86,92}, fragThrow3={0,164,82,90},
  reload9={82,164,74,86}, attack3={156,164,94,84}, faustToss={250,164,90,84}, observe={340,164,88,80},
  reload5={428,164,74,78}, reload7={502,164,74,78}, attack1={0,254,80,74}, fragThrow2={80,254,80,74},
  idle={160,254,66,74}, parry={226,254,60,74}, reload1={286,254,80,74}, reload2={366,254,80,74},
  reload4={446,254,80,74}, reload8={526,254,66,74}, call={0,328,96,72}, fragThrow1={96,328,66,72},
  aim={162,328,68,70} }
MEN.MF = {
  flat={0,0,82,164}, proneAim={82,0,76,132}, dead={158,0,94,116}, unjam1={252,0,88,106},
  unjam2={340,0,90,104}, reload6={430,0,74,100}, reload3={504,0,86,92}, fragThrow3={0,164,82,90},
  reload9={82,164,74,86}, attack3={156,164,94,84}, faustToss={250,164,90,84}, observe={340,164,88,80},
  reload5={428,164,74,78}, reload7={502,164,74,78}, attack1={0,254,80,74}, fragThrow2={80,254,80,74},
  idle={160,254,66,74}, parry={226,254,60,74}, reload1={286,254,80,74}, reload2={366,254,80,74},
  reload4={446,254,80,74}, reload8={526,254,66,74}, call={0,328,96,72}, fragThrow1={96,328,66,72},
  aim={162,328,68,70} }
MEN.NVA = {
  flat={0,0,82,164}, proneAim={82,0,76,132}, dead={158,0,94,116}, unjam1={252,0,88,106},
  unjam2={340,0,90,104}, reload6={430,0,74,100}, reload3={504,0,86,92}, fragThrow3={0,164,82,90},
  reload9={82,164,74,86}, attack3={156,164,94,84}, faustToss={250,164,90,84}, observe={340,164,88,80},
  reload5={428,164,74,78}, reload7={502,164,74,78}, attack1={0,254,80,74}, fragThrow2={80,254,80,74},
  idle={160,254,66,74}, parry={226,254,60,74}, reload1={286,254,80,74}, reload2={366,254,80,74},
  reload4={446,254,80,74}, reload8={526,254,66,74}, call={0,328,96,72}, fragThrow1={96,328,66,72},
  aim={162,328,68,70} }
MEN.CL = {
  flat={0,0,82,164}, proneAim={82,0,76,132}, dead={158,0,94,116}, unjam1={252,0,88,106},
  unjam2={340,0,90,104}, reload6={430,0,74,100}, reload3={504,0,86,92}, fragThrow3={0,164,82,90},
  reload9={82,164,74,86}, attack3={156,164,94,84}, faustToss={250,164,90,84}, observe={340,164,88,80},
  reload5={428,164,74,78}, reload7={502,164,74,78}, attack1={0,254,80,74}, fragThrow2={80,254,80,74},
  idle={160,254,66,74}, parry={226,254,60,74}, reload1={286,254,80,74}, reload2={366,254,80,74},
  reload4={446,254,80,74}, reload8={526,254,66,74}, call={0,328,96,72}, fragThrow1={96,328,66,72},
  aim={162,328,68,70} }
MEN.CO = {
  flat={0,0,82,164}, proneAim={82,0,76,132}, dead={158,0,94,116}, unjam1={252,0,88,106},
  unjam2={340,0,90,104}, reload6={430,0,74,100}, reload3={504,0,86,92}, fragThrow3={0,164,82,90},
  reload9={82,164,74,86}, attack3={156,164,94,84}, faustToss={250,164,90,84}, observe={340,164,88,80},
  reload5={428,164,74,78}, reload7={502,164,74,78}, attack1={0,254,80,74}, fragThrow2={80,254,80,74},
  idle={160,254,66,74}, parry={226,254,60,74}, reload1={286,254,80,74}, reload2={366,254,80,74},
  reload4={446,254,80,74}, reload8={526,254,66,74}, call={0,328,96,72}, fragThrow1={96,328,66,72},
  aim={162,328,68,70} }
MEN.SN = {
  flat={0,0,74,174}, proneAim={74,0,68,126}, dead={142,0,94,116}, unjam1={236,0,86,102},
  reload6={322,0,74,100}, unjam2={396,0,88,98}, reload3={484,0,86,92}, fragThrow3={0,174,82,90},
  reload9={82,174,74,86}, faustToss={156,174,94,80}, fragThrow2={250,174,82,76}, attack3={332,174,94,74},
  fragThrow1={426,174,58,74}, reload5={484,174,74,74}, reload7={558,174,74,74}, attack1={0,264,78,70},
  observe={78,264,88,70}, reload1={166,264,78,70}, reload2={244,264,78,70}, reload4={322,264,78,70},
  reload8={400,264,62,70}, aim={462,264,64,66}, parry={526,264,56,66}, call={0,334,96,64},
  idle={96,334,66,64} }
-- which boxes a unit's sheets are cut by
MEN.BOXES = { lf = MEN.LF, dc = MEN.LF, rf = MEN.RF, mf = MEN.MF, nva = MEN.NVA, co = MEN.CO, sn = MEN.SN, cl = MEN.CL }
MEN.RANGER = {
  proneAim={0,0,68,126}, dead={68,0,94,116}, pinned={162,0,80,112}, unjam1={242,0,92,108},
  brief={334,0,80,106}, analyze={414,0,74,104}, unjam2={488,0,94,104}, faustFired={0,126,80,102},
  reload6={80,126,74,100}, bazooka={154,126,72,98}, flare2={226,126,104,98}, flare3={330,126,74,96},
  flare4={404,126,78,94}, bazookaFired={482,126,88,92}, reload3={0,228,86,92}, fragThrow3={86,228,82,90},
  attack3={168,228,94,86}, reload9={262,228,74,86}, faustToss={336,228,94,84}, observe={430,228,88,80},
  reload5={518,228,74,80}, flare1={0,320,70,78}, reload7={70,320,74,78}, attack1={144,320,84,76},
  fragThrow2={228,320,82,76}, reload1={310,320,84,76}, reload2={394,320,84,76}, reload8={478,320,70,76},
  call={0,398,96,74}, fragThrow1={96,398,64,74}, idle={160,398,66,74}, reload4={226,398,84,74},
  aim={310,398,72,72}, mortar4={382,398,78,72}, parry={460,398,56,72}, mortar1={516,398,78,68},
  pinCover={0,472,80,68}, mortar2={80,472,80,62}, mortar3={160,472,78,62} }
-- the game's other states, drawn with these frames
MEN.SAME = { fire = 'aim', proneFire = 'proneAim', reload10 = 'reload8', attack2 = 'attack3', attack4 = 'attack1',
  flare5 = 'flare3', flare6 = 'flare2', flare7 = 'flare1', bazooka1 = 'faustFired', bazooka2 = 'aim',
  bazooka3 = 'faustToss' }
-- ... and what the enemy does in states he has no frame of his own for
MEN.LIKE = { analyze = 'parry', brief = 'parry', point = 'fragThrow3', faustFired = 'aim', bazooka = 'aim',
  bazookaFired = 'aim', bazooka1 = 'aim', bazooka2 = 'aim', bazookaDitch = 'faustToss', pistolAim = 'aim',
  flare1 = 'fragThrow1', flare2 = 'fragThrow2', flare3 = 'fragThrow3', flare4 = 'fragThrow3', flare5 = 'fragThrow3',
  flare6 = 'fragThrow2', flare7 = 'fragThrow1', mortar1 = 'parry', mortar2 = 'parry', mortar3 = 'parry',
  mortar4 = 'parry', rally1 = 'fragThrow1', rally2 = 'fragThrow2', rally3 = 'fragThrow3' }

-- a sheet cut into images (images, not canvases: those are lost when the
-- window mode changes), or nil if the sheet did not load
function MEN.cut(name, boxes)
  local sheet = rawget(_G, name)
  if type(sheet) ~= 'userdata' then log('Soldier sheet missing: ' .. tostring(name)) return nil end
  local g = love.graphics
  local w, h = sheet:getDimensions()
  local cv = g.newCanvas(w, h)
  g.push('all')
  g.setCanvas(cv)
  g.clear(0, 0, 0, 0)
  g.origin()
  g.setShader()
  g.setBlendMode('replace', 'premultiplied')      -- the pixels as they are
  g.setColor(1, 1, 1, 1)
  g.draw(sheet, 0, 0)
  g.pop()
  local all = cv:newImageData()
  cv:release()
  local like = rawget(_G, 'axis_idle')            -- filtered like the game's own soldiers
  local out = {}
  for state, b in pairs(boxes) do
    local d = love.image.newImageData(b[3], b[4])
    d:paste(all, 0, 0, b[1], b[2], b[3], b[4])
    local img = g.newImage(d)
    if type(like) == 'userdata' then img:setFilter(like:getFilter()) end
    out[state] = img
    d:release()
  end
  all:release()
  return out
end

-- the frame for one of the game's states; nil for a man on fire and a burnt
-- corpse, which are the game's own sprites
function MEN.frame(men, state)
  if state:match('^buringMan') or state:match('BBQ') then return nil end
  if state:match('^dead') then return men.dead end
  return men[state] or men[MEN.SAME[state]] or men[MEN.LIKE[state]] or men.idle
end

-- drawFiles indexes tag_state even for short-lived transitional poses.
-- Provide an alias for the mission only. Never change the AI state or tag.
function MEN.ensureFrame(s,sess)
  if type(s.tag)~='string' or type(s.state)~='string' then return end
  local prefix=s.tag..'_'
  local key=prefix..s.state
  if rawget(_G,key) then return end
  local base=s.faction=='axis' and 'axis_' or 'allied_'
  local pose=MEN.SAME[s.state] or MEN.LIKE[s.state]
  if s.state:match('^dead') then pose='dead' end
  local alias=pose and prefix..pose
  if not alias or not rawget(_G,alias) then alias=base..s.state end
  if not rawget(_G,alias) then alias=prefix..'idle' end
  if not rawget(_G,alias) then alias=base..'idle' end
  local img=rawget(_G,alias)
  if not img then return end
  sess.globals[#sess.globals+1]={key=key}
  rawset(_G,key,img)
  log('Missing soldier frame '..key..', using '..alias)
end

-- the squad: the hand-painted Ranger over the recoloured frames (a state he
-- has no frame for keeps the plain greens). Swapped in for a mission only.
function MEN.rangers(names)
  local men = MEN.cut('reconMen_ranger', MEN.RANGER)
  if not men then return end
  local agent=MEN.cut('reconMen_agent',MEN.LF)
  for _, name in ipairs(names) do
    local state = name:match('^allied_(.+)$')
    local img = men[state] or men[MEN.SAME[state]]
    if img then squad.GREEN[name] = img end
    if agent and state then
      local frame=MEN.frame(agent,state) or rawget(_G,name)
      squad.GREEN['reconAgent_'..state]=frame
    end
  end
  -- Native drawing uses a pack overlay but embeds the tube in both firing poses.
  -- Native AI drops emptyFaust for the LAW and emptyImprovedFaust for the RPG.
  -- Centre both for spinning debris and omit the RPG warhead. Session-only aliases.
  local law = MEN.cut('reconLawPack', {tube={15,21,70,19}})
  local rpg = MEN.cut('top_reconRPG2', {tube={39,48,11,40}})
  if law then squad.GREEN.emptyFaust=law.tube end
  if rpg then squad.GREEN.emptyImprovedFaust=rpg.tube end
  squad.GREEN.allied_bazooka3=men.faustToss
  for key, asset in pairs({frag='reconM67Thrown', smokeGrenade='reconSmokeM8Thrown', pack_zook='reconLawPack', allied_bazooka='reconLawReady',
                           allied_bazookaFired='reconLawFired', allied_bazooka2='reconLawFired'}) do
    local sprite = rawget(_G, asset)
    if type(sprite) == 'userdata' then squad.GREEN[key] = sprite end
  end
end
end
do  -- src/field/vc_types.lua
-- Flash infantry classes. Explicit Recon combat and health values.
local V = squad.VC
V.units = {
  {id='lfvc', tag=V.TAG, name='Local Force VC', art=1, men='lf', looks=1, xp=10, combat=5, health=50, rank=1, support=1},
  {id='rfvc', tag='reconRFVC', name='Regional Force VC', art=2, men='rf', looks=1, xp=15, combat=8, health=55, rank=2, support=30},
  {id='mfvc', tag='reconMFVC', name='Main Force VC', art=3, men='mf', looks=1, xp=20, combat=12, health=60, rank=3, support=10},
  {id='nva', tag='reconNVA', name='NVA Soldier', art=4, men='nva', looks=1, xp=25, combat=15, health=60, rank=4, support=50},
  {id='commander', tag='reconCommander', name='VC Commander', art=5, men='co', looks=1, xp=50, combat=12, health=60, rank=5, support=1},
  {id='counter', tag='reconCounter', name='Counter-LURP', art=7, men='cl', looks=1, xp=60, combat=35, health=100, rank=4, support=50},
  {id='sniper', tag='reconSniper', name='VC Sniper', art=6, men='sn', looks=1, xp=30, combat=25, health=50, rank=3, support=0},
  {id='daccong', tag='reconDacCong', name='Dac Cong', art=8, men='dc', looks=1, xp=10, combat=5, health=50, rank=1, support=1},
}
V.byTag, V.byId = {}, {}
-- Each unit has one look now; more can be added (looks=, and a sheet for each).
-- Every look of a unit has its own sprite tag, so the game finds his frames,
-- his corpse, his burns and his gibs by itself. The first look keeps the
-- unit's tag (reconCounter), the others add a number (reconCounter2 ... 6).
function V.lookTag(u,n) return n>1 and u.tag..n or u.tag end
for _,u in ipairs(V.units) do
  V.byId[u.id] = u
  for n=1,u.looks do V.byTag[V.lookTag(u,n)] = u end
end
-- Looks are dealt like cards: nobody in a group repeats one until the unit's
-- looks have all been used (spawnGroup starts a new deal). Own dice, so the
-- mission's rolls stay as they were.
V.deals = {}
function V.dealLook(u)
  local d = V.deals[u.id]
  if not d or #d==0 then
    d = {}
    for n=1,u.looks do d[n]=n end
    V.deals[u.id] = d
  end
  if not V.dice then
    local make = love.math.newRandomGenerator
    local rng = make and make(os.time())
    V.dice = rng and function(n) return rng:random(1,n) end or math.random
  end
  return table.remove(d,V.dice(#d))
end
function V.isUnit(s) return s and V.byTag[s.tag] ~= nil end
-- a Recon unit's corpse (deco '<unit tag>_dead'): the game gibs and burns
-- it like its own axis_dead bodies (qm.toml patches)
-- (asked for every ground decal by every fire and blast: the answer for a
-- name never changes, so it is kept)
local isBody = {}
rawset(_G,'QM_ReconIsBody',function(name)
  if type(name)~='string' then return false end
  local r = isBody[name]
  if r == nil then
    local tag = name:match('^(.-)_dead$')
    -- (reconP: a Ranger who died with his pistol out)
    r = tag~=nil and (V.byTag[tag]~=nil or tag=='reconP')
    isBody[name] = r
  end
  return r
end)

function V.installFrames(states)
  local dbg = rawget(_G,'CheekisDebugMenu')
  V.blank = V.blank or love.graphics.newImage(love.image.newImageData(2,2))
  V.flat = {}
  for _,u in ipairs(V.units) do
    for n=1,u.looks do
      local tag, men = V.lookTag(u,n), squad.MEN.cut('reconMen_'..u.men..n,squad.MEN.BOXES[u.men])
      if not men then return false end
      V.flat[tag] = men.flat
      for _,st in ipairs(states) do
        rawset(_G,tag..'_'..st,V.PINNED[st] and V.blank or squad.MEN.frame(men,st) or rawget(_G,'axis_'..st))
      end
    end
    if type(dbg)=='table' and type(dbg.register)=='function' then
      local id=u.id
      local ok,res=pcall(dbg.register,'soldiers',{id=u.tag,label=u.name..' (Recon)',faction='axis',
        spawn=function(x,y) return V.spawn(x,y,id) end})
      if not ok or res==false then log('Could not register '..u.name) end
    end
  end
  V.pinnedImg=V.flat[V.TAG]
  return true
end

function V.rollType(heat)
  local tier=1
  while tier<4 and love.math.random(0,99)<heat do tier=tier+1 end
  return tier
end

-- Flash spawnEnemies chooses once per group. deploySupport is rolled per
-- infantryman. Preserve the unused dice slots for out-of-scope units.
function V.composition(n)
  local rnd=love.math.random
  local tier=R.vcTier or 1
  if rnd(0,99)>=75 then tier=rnd(1,4) end
  local u=V.units[tier]
  local list={}
  for i=1,n do list[i]=u.id end
  for i=1,n do
    if rnd(0,999)<u.support then
      local roll=rnd(0,8)
      if roll==0 then list[#list+1]='sniper'
      elseif roll==3 then list[#list+1]='commander'
      elseif roll==7 and rnd(0,99)<num(R.vcHeat,0) then
        for j=1,5 do list[#list+1]='counter' end
      end
    end
  end
  return list
end

-- Shared Flash commander cooldown. Use existing group movement states,
-- not Flash's instantaneous position changes.
function V.orders(p,dt)
  R.orderDelay=num(R.orderDelay,15)-dt
  if R.orderDelay>0 then return end
  local leader
  for _,s in ipairs(p.deployedTroops) do
    if s.reconUnit=='commander' and s.vc and alive(s) and num(s.pinned,0)==0
      and s.vc.mode~='flee' then leader=s break end
  end
  if not leader then R.orderDelay=2 return end
  local rnd=love.math.random
  R.orderDelay=squad.STRAT.delay(rnd(1,50)*100/squad.QRF.FPS,'vcCommsStatus')
  local q=R.qrf or {}
  local order=num(R.tension,0)>0 and rnd(1,3) or 0
  local x,y=q.x,q.y
  if not x or not y or order==0 then
    order=0
    x,y=rnd(400,R.mapW-400),rnd(400,R.mapH-400)
  end
  local phase=rnd()*math.pi*2
  local total=0
  for _,s in ipairs(p.deployedTroops) do
    local v=s.vc
    if v and not v.station and V.isUnit(s) and alive(s) and (v.mode=='patrol' or v.mode=='guard' or v.mode=='go')
      and (not (v.qrf or v.screen) or v.mode~='go') and s.reconUnit~='counter' then
      local tx,ty=x+v.ox,y+v.oy
      if order==2 then
        phase=phase+2.4
        tx,ty=x+math.cos(phase)*500,y+math.sin(phase)*500
      elseif order==3 then
        tx,ty=s.x+(s.x-x)*.8,s.y+(s.y-y)*.8
      end
      v.mode,v.t,v.gx,v.gy='order',rnd(15,35),V.clampX(tx),V.clampY(ty)
      total=total+1
    end
  end
  if total>0 then
    local src=rawget(_G,'reconVC_vcCommanderScream'..rnd(1,3))
    if src and type(stepScale)=='function' then
      local sound=src:clone()
      sound:setVolume(clamp(num(stepScale(leader),0)*.5,0,1))
      sound:play()
    end
  end
end
end
do  -- src/field/vc_force.lua
-- ---------------------------------------------------------------------------
-- Enemy force, Local Force VC behaviour, footprints and noise, after the old
-- Recon flash game (recon.swf, read from its ActionScript):
--   Force (generatePatrolObjectives): size 1 Det, 2 Section, 3 Platoon,
--     4 Company, 5 Regiment; starts at Det and goes up one step while a
--     random 0-199 is under the heat (0-100). Men (squadComposition): Det
--     1-3, Section 3-9, Platoon 15-29, Company 30, Regiment 60. The intel
--     shows the size only when the intel roll comes good (else "Unknown").
--     A Company replaces a man killed half the time, a Regiment always: the
--     replacement walks in from a map edge to where he died.
--   VC (enemyAI): patrol (a group walks to a waypoint, then the next one),
--     or hold a post. Tracks: a VC who sees one of your footprints goes to
--     it; close to it he follows it the way it points. Noise: VC who hear it
--     go to look (vietalert). Here no more than 2 follow the same footprint
--     and 4 answer the same noise. Seeing the squad, they fight (the game's
--     own aiming and firing); morale low (hits, friends killed near them),
--     they run away from the squad, then come back to it later.
--   Your soldiers (the player clip): about every 1.7 s a moving soldier
--     may make noise: odds bulk/200 (weapon + kit), then over 30 + 10 x
--     Stealth; 3 times in 4 it is a noise (noisez, heard by VC in reach),
--     once in 4 a footprint (up to 26 on the map, the oldest goes). Rain
--     halves it. Click a footprint with a soldier selected next to it to
--     conceal it (100 - 10 x Stealth frames, hideshit).
-- Distances are the flash game's x 1.6 (the map and the soldiers are bigger).
-- ---------------------------------------------------------------------------
squad.VC.FORCE = { 'Det', 'Section', 'Platoon', 'Company', 'Regiment' }
squad.VC.FORCE_MEN = { { 1, 7 }, { 8, 15 }, { 16, 50 }, { 51, 100 }, { 101, 250 } }
squad.VC.K = 1.6
squad.VC.MAX_TRACKS = 26

function squad.VC.forceText(intel)
  if not intel or not intel.force then return '' end
  if not intel.forceKnown then return 'Unknown' end
  local m = squad.VC.FORCE_MEN[intel.force]
  local men = m[1] == m[2] and tostring(m[1]) or (m[1] .. '-' .. m[2])
  return squad.VC.FORCE[intel.force] .. ' (' .. men .. ' men)'
end

-- the force on a mission's plan (seeded with the plan, see JUNGLE.ensurePlan)
-- the mission's intel, rolled as the flash game's generatePatrolObjectives:
-- each line is known when a roll of 0-99 is under the player's intel + 15
function squad.VC.planForce(intel, heat, playerIntel)
  local rnd = love.math.random
  local function known() return rnd(0, 99) < num(playerIntel, 50) + 15 end
  local size = 1
  while size < 5 and rnd(0, 199) < heat do size = size + 1 end
  intel.force, intel.forceKnown = size, known()
  intel.typeKnown = known()
  local qrf = 1
  while qrf < 5 and rnd(0, 99) < heat * 2 do qrf = qrf + 1 end
  intel.qrf, intel.qrfKnown = qrf, known()
  local ready = 1
  while ready < 4 and rnd(0, 99) < heat do ready = ready + 1 end
  intel.ready, intel.readyKnown = ready, known()
  -- booby traps: one per point of heat; a good intel roll reports them right
  intel.boobyCount = math.floor(heat)
  intel.booby, intel.boobyKnown = squad.TRAPS.level(intel.boobyCount), known()
  intel.signalKnown, intel.weatherKnown = known(), known()
  -- a force waiting at the landing zone (a heat roll)
  intel.lzAmbush = rnd(0, 99) < heat / 2
  intel.heat = heat
  intel.enemyType = squad.VC.rollType(heat)
end

squad.VC.REDCON = { 'Stand By', 'Posturing', 'Ready to Move', 'High Alert' }
squad.VC.DEVICES = { [0] = 'Very Few', 'Minor', 'Substantial', 'Extreme', 'Mine Field' }

-- the brief's lines ('Unknown' where the intel roll failed)
function squad.VC.intelText(intel, key)
  local U = 'Unknown'
  if key == 'force' then
    if not intel.force then return '' end
    local f = intel.forceKnown and squad.VC.FORCE[intel.force] or U
    return f .. ' of ' .. (intel.typeKnown and squad.VC.units[intel.enemyType or 1].name or U)
  elseif key == 'qrf' then
    if not intel.qrf then return '' end
    return intel.qrfKnown and squad.VC.FORCE[intel.qrf] or U
  elseif key == 'ready' then
    if not intel.ready then return '' end
    return intel.readyKnown and squad.VC.REDCON[intel.ready] or U
  elseif key == 'booby' then
    if not intel.booby then return '' end
    return intel.boobyKnown and squad.VC.DEVICES[intel.booby] or U
  end
  return ''
end

function squad.VC.reset()
  squad.EnemyTracks.reset()
  R.vcHeat,R.vcTier,R.orderDelay,R.vcSpawned = 0,1,15,0
  R.tracks, R.noises, R.vcGroups, R.vcForce = {}, {}, {}, nil
  R.qrf, R.tension = nil, 0
  R.traps, R.flares, R.demoParts = {}, {}, {}
end

function squad.VC.clampX(x) return clamp(x, 150, R.mapW - 150) end
function squad.VC.clampY(y) return clamp(y, 150, R.mapH - 150) end

function squad.VC.rollSapper()
  return love.math.random(0,99)==0
end

-- a group of n at (x, y): patrol (default) or hold a post
function squad.VC.spawnGroup(x, y, n, guard, goal, spread, ids, stations, guardPost)
  spread = spread or 250
  local p = currentPlayer()
  local gid = #R.vcGroups + 1
  local wx, wy = goal and goal[1] or x, goal and goal[2] or y
  R.vcGroups[gid] = { x = wx, y = wy, guard = guard and true or false, hx = x, hy = y }
  local rnd = love.math.random
  local members = ids or squad.VC.composition(n)
  local made = {}
  squad.VC.deals = {}
  for _, member in ipairs(members) do
    -- Mounted troops already have a weapon when they enter the map.
    local id,weapon=member,nil
    if type(member)=='table' then id,weapon=member.id,member.weapon end
    -- The scripted Screen wave is entirely NVA.
    if not (type(member)=='table' and member.fixed) and squad.VC.rollSapper() then id,weapon='daccong',nil end
    local station=stations and stations[#made+1]
    local sx,sy
    if guardPost then sx,sy=guardPost(#made+1)
    elseif station then sx,sy=station.x,station.y
    else sx,sy=squad.VC.clampX(x+rnd(-spread,spread)),squad.VC.clampY(y+rnd(-spread,spread)) end
    local ok = squad.VC.spawn(sx, sy,id,weapon)
    local s = ok and p.deployedTroops[#p.deployedTroops]
    if s then
      made[#made + 1] = s
      R.vcSpawned=num(R.vcSpawned,0)+1
      s.vc = { group = gid, ox = rnd(-160, 160), oy = rnd(-160, 160), mode = guard and 'guard' or 'patrol',
        t = 0, morale = rnd(70, 100), lastHealth = num(s.health, 50) }
      if guard and guardPost then s.vc.post={sx,sy,x,y} end
      if goal then s.vc.mode, s.vc.t, s.vc.gx, s.vc.gy = 'go', 120, wx, wy end
      if id=='counter' then
        local q=R.qrf or {}
        s.vc.postGoal={q.x or wx,q.y or wy}
      end
      if station then
        s.x,s.y,s.rotation,s.patrolTimer=sx,sy,station.rot,2
        s.vc.station,s.vc.gx,s.vc.gy=station,sx,sy
      end
      s.targetx, s.targety = sx, sy
    end
  end
  return #members, made
end

-- the mission's enemy, spread over the map away from the landing zone
function squad.VC.populate(field, plan, lzx, lzy)
  squad.VC.reset()
  local intel = plan and plan.intel or {}
  local size = clamp(num(intel.force, 1), 1, 5)
  R.vcForce = size
  R.vcHeat = num(intel.heat,0)
  R.vcTier = intel.enemyType or squad.VC.rollType(R.vcHeat)
  local m = squad.VC.FORCE_MEN[size]
  local rnd = love.math.random
  local total = rnd(m[1], m[2])
  if R.objective and R.objective.kind=='surveillance' then total=math.max(total,R.objective.goal+6) end
  -- a Headhunter mission always has at least the kills it asks for
  if R.objective and R.objective.kind == 'headhunter' then total = math.max(total, num(R.objective.goal, 0)) end
  local made = 0
  -- the posts at the map's structures (squad.STRUCT): part of the same force
  local okG, posts = pcall(squad.STRUCT.garrisons, total, lzx, lzy, R.vcHeat)
  if okG and type(posts) == 'table' then
    for _, g in ipairs(posts) do
      squad.VC.spawnGroup(g.x, g.y, g.n, true, nil, g.spread)
      made = made + g.n
    end
  elseif not okG then log('Garrisons not placed: ' .. tostring(posts)) end
  while made < total do
    local n = size <= 2 and (total - made) or math.min(total - made, rnd(3, 6))
    local x, y = rnd(400, R.mapW - 400), rnd(400, R.mapH - 400)
    squad.VC.spawnGroup(x, y, n, rnd() < 0.25)
    made = made + n
  end
  -- a force waiting at the landing zone (heat roll in the plan): a Det or a
  -- Section, holding around the clearing
  local ambush = 0
  if intel.lzAmbush then
    local am = squad.VC.FORCE_MEN[math.min(size, 2)]
    ambush = rnd(am[1], am[2])
    local left = ambush
    while left > 0 do
      local n = math.min(left, rnd(2, 5))
      local a, d = rnd() * math.pi * 2, rnd(450, 900)
      squad.VC.spawnGroup(lzx + math.cos(a) * d, lzy + math.sin(a) * d, n, true)
      left = left - n
    end
  end
  log(string.format('Enemy force: %s, %d infantry in %d groups (%d waiting at the LZ).',
    squad.VC.FORCE[size], R.vcSpawned, #R.vcGroups, ambush))
  squad.QRF.reset(intel)
  local okT, errT = pcall(squad.TRAPS.place, num(intel.boobyCount, 0), lzx, lzy)
  if not okT then log('Booby traps not placed: ' .. tostring(errT)) end
end

-- a replacement walks in from a map edge to (x, y)
function squad.VC.reinforce(x, y)
  local rnd = love.math.random
  local e = rnd(1, 4)
  local sx = (e == 1 and 200) or (e == 2 and R.mapW - 200) or rnd(200, R.mapW - 200)
  local sy = (e == 3 and 200) or (e == 4 and R.mapH - 200) or rnd(200, R.mapH - 200)
  squad.VC.spawnGroup(sx, sy, 1, false, { x, y })
end

end
do  -- src/field/btr.lua
-- Road-borne QRF. Passengers join infantry on dismount. The exposed gunner
-- is targetable throughout the trip. The carrier
-- follows the actual road (including culverts), never the game's free-roaming AI.
local B = {}
squad.BTR = B
local CAPACITY, SPEED, ARMOUR = 8, 180, 100
function B.rollVehicle()
  local zil=love.math.random(100)<=50
  return zil,zil and love.math.random(100)<=30
end

local SCALE = .163  -- 288 x 94 visible hull on a 128 px road

-- Arc lengths make a change in road direction independent of speed and dt.
local function path(road)
  local nodes=road.pts
  local dist={0}
  for i=2,#nodes do
    local a,b=nodes[i-1],nodes[i]
    dist[i]=dist[i-1]+math.sqrt((b[1]-a[1])^2+(b[2]-a[2])^2)
  end
  return {nodes=nodes,axis=road.axis,dist=dist,length=dist[#dist]}
end

-- Project the last report onto every segment. Keep the unloading area in
-- bounds even when the sound came from a corner or outside the map.
local function retarget(v,q)
  local k=v.axis
  local limit=(k==1 and R.mapW or R.mapH)-160
  local best=math.huge
  for i=2,#v.nodes do
    local a,b=v.nodes[i-1],v.nodes[i]
    if b[k]>=160 and a[k]<=limit then
      local dx,dy=b[1]-a[1],b[2]-a[2]
      local t=((q.x-a[1])*dx+(q.y-a[2])*dy)/(dx*dx+dy*dy)
      t=clamp(t,math.max(0,(160-a[k])/(b[k]-a[k])),math.min(1,(limit-a[k])/(b[k]-a[k])))
      local d=(a[1]+dx*t-q.x)^2+(a[2]+dy*t-q.y)^2
      if d<best then
        best=d
        v.goal=v.dist[i-1]+t*(v.dist[i]-v.dist[i-1])
      end
    end
  end
  v.tx,v.ty=q.x,q.y
end

local function position(v,s)
  local i=v.segment
  while i<#v.nodes and s>v.dist[i] do i=i+1 end
  while i>2 and s<v.dist[i-1] do i=i-1 end
  local a,b=v.nodes[i-1],v.nodes[i]
  local t=(s-v.dist[i-1])/(v.dist[i]-v.dist[i-1])
  v.segment,v.s=i,s
  v.x,v.y=a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t
  -- The sprite faces left. Back up if a new report is behind us.
  v.rot=math.atan2((a[2]-b[2])*v.dir,(a[1]-b[1])*v.dir)
end

local function world(v,x,y)
  local c,s=math.cos(v.rot),math.sin(v.rot)
  return v.x+x*c-y*s,v.y+x*s+y*c
end

-- Keep a normal axis infantry target behind the grips, with the turret
-- controlling his position and fire instead of a second infantry weapon.
local GRIP=22
local GUN_TRUCK_SEATS={7,35,108,136}
local function mount(v)
  local t=v.gunner
  local x,y=world(v,71,-2)
  local a=v.gun.angle
  t.x,t.y=x-GRIP*math.cos(a),y-GRIP*math.sin(a)
  t.rotation,t.flagged=a-math.pi/2,v.seenT
  t.targetx,t.targety,t.speed,t.patrolTimer=t.x,t.y,0,2
  t.state,t.stateTimer='idle',2
end

-- Preserve native troop indices for pending shots. An exiting operator
-- leaves no corpse or kill credit. A dead operator cannot be counted twice.
local function detach(v,reason)
  local t=v.gunner
  if not t then return end
  v.gunner=nil
  v.gun.flash,v.gun.burst=0,0
  if not alive(t) or reason=='blast' then
    squad.VC.countKills(1)
    if reason=='blast' and alive(t) then fakeGib(t.x,t.y,'axis') end
  end
  if reason then
    t.dead,t.health,t.flagged,t.onFire=1,-230,0,0
    t.x,t.y=-4096,-4096
  end
end

function B.dispatch(p,q)
  if q.btr or q.pool<CAPACITY or not R.road then return false end
  -- First eligible wave rides in. Later calls can draw another carrier.
  if q.sentBTR and love.math.random(0,99)>=squad.STRAT.vehicleChance(20) then return false end
  local v=path(R.road)
  retarget(v,q)
  if not v.goal then return false end
  local first=v.goal<=v.length/2
  v.dir,v.segment=first and 1 or -1,first and 2 or #v.nodes
  v.exit=first and v.length or 0
  position(v,first and 0 or v.length)
  return B.launch(p,q,v,first,B.rollVehicle())
end

-- F7 uses the real carrier slot, but supplies its own passengers and orders.
function B.debugSpawn(p,kind,x,y)
  local q=R.qrf
  if not q then return false,'Start a Recon patrol first.' end
  if q.btr then return false,'A carrier is already on the map.' end
  local road=R.road or {axis=1,pts={{0,y},{R.mapW,y}}}
  local v=path(road)
  retarget(v,{x=x,y=y})
  local start=v.goal
  if not start then return false,'No usable route here.' end
  local target=squad.VC.alive(p)[1] or {x=x,y=y}
  retarget(v,target)
  local first=start<=v.goal
  v.dir,v.segment=first and 1 or -1,2
  v.exit=first and v.length or 0
  position(v,start)
  v.debugSpawn=true
  return B.launch(p,q,v,first,kind~='btr152',kind=='zil151dshk')
end

function B.launch(p,q,v,first,zil,armed)
  v.zil,v.armed=zil,armed
  v.name=v.armed and 'ZIL-151 DShK' or v.zil and 'ZIL-151' or 'BTR-152'
  v.maxHp=v.zil and 60 or ARMOUR
  v.men,v.hp,v.seenT={},v.maxHp,0
  if v.armed then
    if not squad.VC.spawn(v.x,v.y,'nva',nil,true) then return false end
    v.gun={angle=v.rot+math.pi,cool=1,burst=0,flash=0}
    v.gunner=p.deployedTroops[#p.deployedTroops]
    v.gunner.reconGunner,v.gunner.name=true,'NVA DShK gunner'
    R.vcSpawned=num(R.vcSpawned,0)+1
    mount(v)
  end
  for row=-1,1,2 do
    for i=0,3 do
      v.men[#v.men+1]={id='nva',weapon=squad.STRAT.roll('nva'),
        x=v.armed and GUN_TRUCK_SEATS[i+1] or v.zil and 15+i*36 or (8+i*207)*SCALE,
        y=row*((v.armed and 28 or v.zil and 25 or 20)+love.math.random(-1,1)),
        rot=(row==1 and math.pi or 0)+love.math.random()*.26-.13}
    end
  end
  q.btr=v
  if v.debugSpawn then
    v.seenT=5
    return true
  end
  q.sentBTR,q.pool=true,q.pool-CAPACITY
  local side=v.axis==1 and (first and 'west' or 'east') or (first and 'north' or 'south')
  local cargo=v.armed and 'Eight NVA plus a gunner' or 'Eight NVA in back'
  log('QRF: '..v.name..' from the '..side..', '..cargo..'. Pool: '..q.pool)
  RADIO.incoming(p,'TOC: Recon, heads up. '..v.name..' inbound on the road from the '..side..'. '..cargo..', over.')
  return true
end

local function unload(v)
  local function door(i)
    local side=i<=4 and -1 or 1
    local along=((i-1)%4)*56-84
    local x,y=world(v,along,side*79)
    -- On a culvert keep the men on the deck instead of in the river.
    if JUNGLE.wet and JUNGLE.wet(x,y,12) then x,y=world(v,along,side*26) end
    return x,y
  end
  local men=v.men
  v.men,v.goal=nil,v.exit
  squad.QRF.deploy(v.x,v.y,#men,v.tx,v.ty,men,door)
end

-- The tripod is fixed in the centre of the bed. Traverse in world space,
-- independent of road bends, and check cover again before every shot.
local function gunUpdate(p,v,dt)
  local gun=v.gun
  gun.cool=math.max(0,gun.cool-dt)
  gun.flash=math.max(0,gun.flash-dt)
  local x,y=world(v,71,-2)
  local target,best=nil,1200^2
  for _,a in ipairs(squad.VC.alive(p)) do
    local d=(a.x-x)^2+(a.y-y)^2
    if d<best and a.health>=squad.MED.DOWN and not a.reconCarriedBy and not a.reconExtracted
        and not a.reconEvacuated and squad.VC.sees(x,y,a.x,a.y) then
      target,best=a,d
    end
  end
  if not target then gun.burst=0 return end
  local want=math.atan2(target.y-y,target.x-x)
  gun.angle=HELI.turnToward(gun.angle,want,2.5*dt)
  if gun.cool>0 or math.abs(HELI.angleDiff(gun.angle,want))>.09 then return end
  local rnd=love.math.random
  if gun.burst==0 then gun.burst=rnd(4,7) end
  gun.burst=gun.burst-1
  gun.cool=gun.burst>0 and .11 or rnd(16,28)/10
  gun.flash=.065
  HELI.soundAt('fifty',x,y,.75)
  -- Vanilla jeep coax accuracy roll. Recon carriers aren't native vehicle
  -- indices, so use the Shilka's infantry damage path for a confirmed hit.
  local hit=rnd(200)<20+(best<400^2 and 15 or 1)
  gun.range=math.sqrt(best)
  gun.shot=gun.angle+(hit and 0 or (rnd()-.5)*.13)
  if hit then squad.HVT.vehicleHit(p,target,rnd(20,45)) end
end

function B.update(p,dt,q)
  local v=q.btr
  if v.men and not v.debugSpawn and (q.x~=v.tx or q.y~=v.ty) then retarget(v,q) end
  local step=SPEED*dt
  position(v,v.s+clamp(v.goal-v.s,-step,step))
  if math.abs(v.s-v.goal)<.001 then
    if v.men then unload(v) else detach(v,'exit') q.btr=nil return end
  end
  v.seenT=math.max(0,v.seenT-dt)
  if v.gunner then
    if not alive(v.gunner) then detach(v) return end
    gunUpdate(p,v,dt)
    mount(v)
  end
end

local function destroy(p,v)
  R.qrf.btr=nil
  detach(v,'blast')
  if R.mission then R.mission.assets=num(R.mission.assets,0)+1 end
  if v.men then
    squad.VC.countKills(#v.men)
    R.vcSpawned=num(R.vcSpawned,0)+#v.men
    for _,seat in ipairs(v.men) do
      local x,y=world(v,seat.x,seat.y)
      fakeGib(x,y,'axis')
    end
  end
  -- Use the vanilla half-track debris physics, with the sixteen BTR pieces.
  -- No vehicle death routine, parked hull, or wreck decal.
  local copies={[7]=3,[9]=3,[12]=3,[13]=3,[14]=2}
  for i=1,16 do
    local name='btr152_debris'..i
    local image=rawget(_G,name)
    if image then
      for j=1,copies[i] or 1 do
        local part={}
        local x,y=world(v,love.math.random(-100,100),love.math.random(-32,32))
        addParticle(part,'halfTrack_debris'..i,x,y,math.rad(love.math.random(360)))
        part.sprite,part.xoffset,part.yoffset=name,image:getWidth()/2,image:getHeight()/2
        p.particles[#p.particles+1]=part
      end
    end
  end
end

-- Distance to the rotated hull, not the centre of a long vehicle.
local function distance2(v,x,y)
  local c,s=math.cos(v.rot),math.sin(v.rot)
  local dx,dy=x-v.x,y-v.y
  return math.max(0,math.abs(c*dx+s*dy)-144)^2+math.max(0,math.abs(c*dy-s*dx)-47)^2
end

function B.blast(p,e)
  local v=R.qrf.btr
  local d=distance2(v,e.x,e.y)
  local dmg=0
  if d<=num(e.atRadius,0)^2 then dmg=num(e.atDamage,0) end
  if d<=num(e.blastRadius,0)^2 then dmg=dmg+num(e.blastDamage,0)*.5 end
  if dmg<=0 then return end
  v.hp=v.hp-dmg
  if v.hp<=0 then destroy(p,v) end
end

function B.visible()
  local v=R.qrf and R.qrf.btr
  if v and (v.seenT>0 or rawget(_G,'showEnemy')==1) then return v end
end

function B.drawWorld()
  local v=B.visible()
  if not v then return end
  local g=love.graphics
  local truck,body=v.zil and reconZIL151 or reconBTR152,reconNVA_idle
  local w,h=truck:getWidth()/2,truck:getHeight()/2
  g.push('all')
  g.translate(v.x,v.y)
  g.rotate(v.rot)
  g.setColor(0,0,0,.36)
  g.draw(truck,4,5,0,SCALE,SCALE,w,h)
  g.setColor(1,1,1)
  g.draw(truck,0,0,0,SCALE,SCALE,w,h)
  if v.men then
    local bx,by=body:getWidth()/2,body:getHeight()/2
    local size=v.armed and .44 or .5
    for _,m in ipairs(v.men) do
      local gun=rawget(_G,'top_'..m.weapon) or top_ak47
      g.setColor(0,0,0,.42)
      g.draw(body,m.x+2,m.y+3,m.rot,size+.02,size+.02,bx,by)
      g.setColor(1,1,1)
      g.draw(gun,m.x,m.y,m.rot-1.1,1,1,gun:getWidth()/2+2,gun:getHeight()/2)
      g.draw(body,m.x,m.y,m.rot,size,size,bx,by)
    end
  end
  if v.gun then
    local gun=v.gun
    g.translate(71,-2)
    g.rotate(gun.angle-v.rot)
    if v.gunner and alive(v.gunner) then
      g.draw(body,-GRIP,0,-math.pi/2,.5,.5,body:getWidth()/2,body:getHeight()/2)
    end
    g.draw(reconDShK,0,0,0,1.55,-1.55,62,23)
    if gun.flash>0 then
      g.setColor(1,.8,.3,.9)
      g.circle('fill',68,0,5)
      g.rotate(gun.shot-gun.angle)
      g.line(68,0,gun.range,0)
    end
  end
  g.pop()
end

function B.hud(g,p,mx,my)
  local v=B.visible()
  if not v or distance2(v,squad.VC.mouseWorld(p,mx,my))>0 then return false end
  g.setFont(font(13))
  local cargo=v.men and '8 NVA aboard' or 'Empty'
  local hint='Use explosives or air support.'
  if v.gun then
    if v.gunner and alive(v.gunner) then
      cargo=v.men and '8 + gunner' or 'Gunner'
      hint=string.format('Gunner: %d HP. Target with small arms.',v.gunner.health)
    else hint='Gunner killed. DShK disabled.' end
  end
  outlinedText(g,string.format('%s  /  %s  /  Armour %d of %d\n%s',v.name,cargo,v.hp,v.maxHp,hint),
    clamp(mx+16,4,942),clamp(my-40,4,600),330,'left',.98,.88,.57,1)
  return true
end
end
do  -- src/field/qrf.lua
-- ---------------------------------------------------------------------------
-- QRF (quick reaction force), as in the old Recon flash game:
--   * the brief's QRF size (Det .. Regiment) is a pool of men: Flash base pool
--     3 / 10 / 30 / 90 / 500, modified by campaign troop strength.
--   * things the enemy notices put the QRF on its way to that spot:
--       every unsuppressed shot of the squad: heat % chance
--       a suppressed shot: 5 % of that
--       any explosion; a Huey touching down: heat + 25 %; a Huey waiting at the LZ
--     each also moves the spot the QRF heads for. A QRF already on its way
--     keeps its time; only once it has arrived does the next one start.
--   * time to arrive: random(8000 / readiness) + 100 frames of the flash
--     game (20 a second): Stand By 5-405 s, Posturing 5-205 s,
--     Ready to Move 5-138 s, High Alert 5-105 s
--   * it comes from a random map edge (north, west, east or south, in line
--     with the spot): 1-3 men x the QRF size step (Det 1-3 .. Regiment 5-15),
--     taken from the pool; once the pool is empty, 1 man each time
--   * a BTR wave instead spends eight men on mounted NVA (field/btr.lua)
--   * on the TOC channel (radio on, the call gets through) you hear about it
--   * any of these events also alerts every VC for 100 s (2000 flash frames):
--     no stealth roll, a VC who sees you spots you
-- ---------------------------------------------------------------------------
squad.QRF = { FPS = 20, TENSION = 100 }
squad.QRF.SIDES = { 'North', 'West', 'East', 'South' }
-- the TOC's warning, by the QRF's size (Det .. Regiment); %s: the side
squad.QRF.WARN = {
  { 'TOC: Heads up, bird dog has eyes on a VC squad coming to check things out from the %s.',
    'TOC: Recon, be advised, a handful of Charlies moving your way from the %s. Probably just curious, over.',
    'TOC: Recon, small VC element headed into your AO from the %s. Keep your eyes open, out.' },
  { 'TOC: Recon, bird dog reports a VC section moving in from the %s, a dozen or so. Stay sharp, over.',
    'TOC: Heads up, Recon. Charlie is sending a section your way from the %s, over.',
    'TOC: Recon, we have movement from the %s, looks like a VC section coming to sniff around, over.' },
  { 'TOC: Recon, be advised, a full VC platoon is pushing in from the %s. They know something is up, over.',
    'TOC: Recon, bird dog counts thirty plus VC moving from the %s toward your position. Recommend you relocate, over.',
    'TOC: Recon, VC platoon inbound from the %s. You do not want to be there when they arrive, over.' },
  { 'TOC: Recon, Recon, a VC company is moving in from the %s! That is a hundred men, get moving now!',
    'TOC: Recon, bird dog has a VC company on the move from the %s, heading straight for you! Break contact, over!',
    'TOC: Be advised Recon, heavy enemy movement from the %s, company strength! Get out of there, over!' },
  { 'TOC: Holy shit guys, the whole VC army is storming in from the %s, get the hell out of there now!!!',
    'TOC: RECON, RECON! Bird dog sees hundreds of them pouring in from the %s! Run, God damn it, RUN!!!',
    'TOC: Jesus Christ Recon, it is a whole regiment coming from the %s! Drop everything and get out of there!!!' },
  lone = { 'TOC: Recon, bird dog spotted a lone VC heading your way from the %s, over.',
    'TOC: Heads up Recon, one more straggler coming in from the %s, over.',
    'TOC: Recon, single VC moving into your AO from the %s. Probably a runner, over.' },
}

function squad.QRF.reset(intel)
  intel = intel or {}
  local t = clamp(num(intel.qrf, 1), 1, 5)
  local basePool = ({3,10,30,90,500})[t]
  R.qrf = { size = t, ready = clamp(num(intel.ready, 1), 1, 4), pool = squad.STRAT.count(basePool,'vcTroopStatus'),
    timer = -999, heat = clamp(num(intel.heat, 0), 0, 100) }
  R.tension = 0
  squad.ROE.mode, squad.ROE.open = 'return', false   -- each mission starts on Return fire
  R.totalOvert, R.wasOvert = 0, false
  log(string.format('QRF: %s, %d men, %s.', squad.VC.FORCE[t], R.qrf.pool, squad.VC.REDCON[R.qrf.ready]))
end

-- something the enemy noticed at (x, y)
function squad.QRF.alert(x, y)
  local q = R.qrf
  if not q or type(x) ~= 'number' or type(y) ~= 'number' then return end
  q.x, q.y = x, y
  if q.timer < 1 then
    q.timer = love.math.random(0, math.max(1, math.floor(8000 / q.ready)) - 1) + 100
    q.timer=math.max(1,squad.STRAT.delay(q.timer,'vcRoadStatus'))
    log(string.format('QRF on its way: %d s.', math.floor(q.timer / squad.QRF.FPS)))
  end
end

function squad.QRF.explosion(x, y)
  R.tension = squad.QRF.TENSION
  squad.QRF.alert(x, y)
end

function squad.QRF.hueyDown(x, y)
  R.tension = squad.QRF.TENSION
  local q = R.qrf
  if q and love.math.random(0, 99) < q.heat + 25 then squad.QRF.alert(x, y) end
end

function squad.QRF.hueyWaits(x, y)
  R.tension = squad.QRF.TENSION
  squad.QRF.alert(x, y)
end

-- shots, counted from the magazines: the squad's (QRF, alert, noise) and
-- the enemy's (remembered for Return fire)
squad.QRF.SUPP_NOISE = 200            -- a suppressed shot is heard this far (x squad.VC.K)
-- The MAT-49S has an integral suppressor, so its tag has no attachment suffix.
local function suppressed(w)
  return squad.isSuppressed(w.tag)
end

function squad.QRF.watchShots(p)
  local q = R.qrf
  local now = love.timer.getTime()
  for _, a in ipairs(p.deployedTroops or {}) do
    local w = a.weapon
    if a.faction ~= 'allied' and type(w) == 'table' and type(w.ammo) == 'number' then
      local last = a.reconLastAmmo
      a.reconLastAmmo = w.ammo
      if last and w.ammo < last then
        a.reconFiredAt = now
        if a.vc and not suppressed(w) then R.tension = squad.QRF.TENSION end
      end
    elseif a.faction == 'allied' and num(a.playerControlled, 0) == 1 and type(w) == 'table' and type(w.ammo) == 'number' then
      local last = a.reconLastAmmo
      a.reconLastAmmo = w.ammo
      if last and w.ammo < last and last - w.ammo <= 10 then
        if R.mission then R.mission.engaged=true end
        local supp = suppressed(w)
        if not supp then
          R.tension = squad.QRF.TENSION
          pcall(squad.VC.underFire, p, a)
        elseif now - num(a.reconSuppNoise, 0) > 1.5 then
          -- a suppressor: no alarm, but VC close by hear something and come to look
          a.reconSuppNoise = now
          pcall(squad.VC.noise, a.x, a.y, nil, squad.QRF.SUPP_NOISE * squad.VC.K)
        end
        for _ = 1, last - w.ammo do
          if q and (not supp or love.math.random(0, 99) < 5) and love.math.random(0, 99) < q.heat then
            squad.QRF.alert(a.x, a.y)
          end
        end
      end
    end
  end
end

-- Foot patrols and dismounts take the same orders and timeout.
function squad.QRF.deploy(sx,sy,n,tx,ty,men,place)
  local count,made=squad.VC.spawnGroup(sx,sy,n,false,{tx,ty},nil,men,nil,place)
  for _,s in ipairs(made) do
    s.vc.qrf=true
    s.vc.t=math.sqrt((tx-s.x)^2+(ty-s.y)^2)/40+30
  end
  return count
end

function squad.QRF.update(p, dt)
  R.tension = math.max(0, num(R.tension, 0) - dt)
  squad.STEALTH.update()
  pcall(squad.QRF.watchShots, p)
  pcall(squad.AMMO.update, p)
  local q = R.qrf
  if q and q.btr then squad.BTR.update(p,dt,q) end
  if not q or q.timer <= 0 then return end
  q.timer = q.timer - dt * squad.QRF.FPS
  if q.timer > 0 then return end
  q.timer = -10
  if squad.BTR.dispatch(p,q) then return end
  local rnd = love.math.random
  local n
  if q.pool > 0 then
    n = rnd(1, 3) * q.size
    q.pool = q.pool - n
  else
    n = 1
  end
  local side = rnd(1, 4)
  local sx, sy = q.x, q.y
  if side == 1 then sy = 0 elseif side == 2 then sx = 0 elseif side == 3 then sx = R.mapW else sy = R.mapH end
  n = squad.QRF.deploy(sx,sy,n,q.x,q.y)
  log(string.format('QRF: %d VC from the %s (%d left in the pool).', n, squad.QRF.SIDES[side], math.max(0, q.pool)))
  -- the TOC tells you (any channel, as long as the radio is on)
  local list = q.pool <= 0 and n == 1 and squad.QRF.WARN.lone or squad.QRF.WARN[q.size] or squad.QRF.WARN[1]
  RADIO.incoming(p, string.format(list[rnd(1, #list)], string.lower(squad.QRF.SIDES[side])))
end

end
do  -- src/field/traps.lua
-- ---------------------------------------------------------------------------
-- Booby traps, as in the old Recon flash game: one per point of heat, put
-- anywhere on the map (none in the water; the landing zone is not spared,
-- as in flash). A trap goes off when one of the squad is within reach of it (each
-- trap checks every 3 s, the flash game's 60 frames), unless it has been
-- spotted. 1 in 5 each:
--   punji pit (40 px) ...... up to 84 damage, down he goes (pinned)
--   VC mine (40 px) ........ explodes (the game's mine explosion)
--   flare trap (80 px) ..... a flare pops: every VC is alerted, the QRF is
--                            sent to it
--   pressure switch (2/5) .. 40 px: he is stuck on it. If he moves 40 px off
--                            it, it explodes. Click it to disarm it: the
--                            selected soldier (else the nearest) within
--                            80 px tries, Demo x 10 + 5 a buddy within
--                            250 px + 0-29 %; 3 failures and it blows.
-- Shared discovery owns visibility. Existing trap actions remain separate.
-- ---------------------------------------------------------------------------
squad.TRAPS = { K = 1.6, CHECK = 3, NAMES = { punji = 'punji pit', mine = 'VC mine', flare = 'flare trap',
  pressure = 'pressure switch mine' } }

-- the brief's word for a number of traps
function squad.TRAPS.level(n)
  n = num(n, 0)
  if n <= 5 then return 0 elseif n <= 20 then return 1 elseif n <= 45 then return 2 elseif n <= 75 then return 3 end
  return 4
end

function squad.TRAPS.place(count, lzx, lzy)
  R.traps = {}
  local rnd = love.math.random
  local kinds = { 'punji', 'mine', 'flare', 'pressure', 'pressure' }
  for _ = 1, count do
    for _ = 1, 20 do
      local x, y = rnd(300, R.mapW - 300), rnd(300, R.mapH - 300)
      local wet = JUNGLE.wet and JUNGLE.wet(x, y, 30)
      if not wet then
        R.traps[#R.traps + 1] = { x = x, y = y, kind = kinds[rnd(1, 5)], t = rnd() * squad.TRAPS.CHECK,
          rot = rnd() * math.pi * 2, bonus = rnd(0, 29), strikes = 0 }
        squad.SPOT.register(R.traps[#R.traps], { kind = 'trap', onReveal = squad.TRAPS.notice })
        break
      end
    end
  end
  log(string.format('Booby traps: %d.', #R.traps))
end

function squad.TRAPS.notice(tr, a)
  local rnd = love.math.random
  local src = rawget(_G, 'mineDetected' .. rnd(1, 11))
  if src and src.clone then
    pcall(function() local c = src:clone() c:setVolume(clamp(num(stepScale and stepScale(a), 1), 0, 1)) c:play() end)
  end
  if type(floatyText) == 'function' then pcall(floatyText, tr, 'Booby trap!') end
end

function squad.TRAPS.remove(tr)
  squad.SPOT.remove(tr)
  for i = #R.traps, 1, -1 do if R.traps[i] == tr then table.remove(R.traps, i) end end
end

function squad.TRAPS.boom(tr)
  squad.TRAPS.remove(tr)
  local boom = rawget(_G, 'createExplosion')
  if type(boom) == 'function' then pcall(boom, 'mineExplosion', tr.x, tr.y) end
end

function squad.TRAPS.name(a) return tostring(a.name or 'A soldier') end

function squad.TRAPS.trigger(p, tr, a)
  if a.reconAboard then return end
  local K = squad.TRAPS.K
  if tr.kind == 'punji' then
    tr.spotted = true
    local dmg = love.math.random(0, 84)
    a.health = num(a.health, 0) - dmg
    if type(spawnBlood) == 'function' then pcall(spawnBlood, a) end
    HELI.soundAt('bodyFalls' .. love.math.random(1, 5), a.x, a.y, 1)
    a.pinned, a.state, a.stateTimer = 1, 'pinned', 3
    R.topNote(squad.TRAPS.name(a) .. ' fell into a punji pit!')
    if a.health <= 0 and type(death) == 'function' then pcall(death, a) end
  elseif tr.kind == 'mine' then
    R.topNote(squad.TRAPS.name(a) .. ' set off a VC mine!')
    squad.TRAPS.boom(tr)
  elseif tr.kind == 'flare' then
    squad.TRAPS.remove(tr)
    HELI.soundAt('flareFire', tr.x, tr.y, 1)
    R.flares[#R.flares + 1] = { x = tr.x, y = tr.y, t = 0 }
    R.topNote(squad.TRAPS.name(a) .. ' tripped a flare! Every VC around knows you are here.')
    R.tension = squad.QRF.TENSION
    squad.QRF.alert(tr.x, tr.y)
  elseif tr.kind == 'pressure' then
    tr.spotted, tr.victim = true, a
    tr.x, tr.y = a.x, a.y
    a.targetx, a.targety = a.x, a.y
    HELI.soundAt('mineTrigger', a.x, a.y, 1)
    R.topNote(squad.TRAPS.name(a) .. " has stepped on a pressure switch mine!!!! If he moves again, it'll vaporise him. Someone should try to disarm it.")
  end
end

function squad.TRAPS.update(p, dt)
  if not R.traps or #R.traps == 0 then
    for i = #(R.flares or {}), 1, -1 do R.flares[i].t = R.flares[i].t + dt if R.flares[i].t > 6 then table.remove(R.flares, i) end end
    return
  end
  local K = squad.TRAPS.K
  local allies = squad.VC.alive(p)
  local rnd = love.math.random
  for i = #R.flares, 1, -1 do
    local f = R.flares[i]
    f.t = f.t + dt
    if f.t > 6 then table.remove(R.flares, i) end
  end
  -- going off
  for i = #R.traps, 1, -1 do
    local tr = R.traps[i]
    if tr then
      tr.t = tr.t - dt
      if tr.victim then
        -- the pressure switch: off it and it blows
        if tr.t <= 0 then
          tr.t = 1
          local a = tr.victim
          if not a.reconAboard and not a.reconExtracted and type(a.x) == 'number' and num(a.dead, 0) == 0 and (a.x - tr.x) ^ 2 + (a.y - tr.y) ^ 2 > (25 * K) ^ 2 then
            squad.TRAPS.boom(tr)
          end
        end
      elseif not tr.spotted and tr.t <= 0 then
        tr.t = squad.TRAPS.CHECK
        local reach = (tr.kind == 'flare' and 50 or 25) * K
        for _, a in ipairs(allies) do
          if (a.x - tr.x) ^ 2 + (a.y - tr.y) ^ 2 < reach * reach then
            squad.TRAPS.trigger(p, tr, a)
            break
          end
        end
      end
    end
  end

end

-- a click on a pressure switch mine: try to disarm it (true: the click is taken)
function squad.TRAPS.click(p, mx, my)
  if not R.traps then return false end
  local wx, wy = squad.VC.mouseWorld(p, mx, my)
  local hit
  for _, tr in ipairs(R.traps) do
    if tr.spotted and tr.kind == 'pressure' and (tr.x - wx) ^ 2 + (tr.y - wy) ^ 2 < 22 * 22 then hit = tr break end
  end
  if not hit then return false end
  if not hit.victim then
    R.topNote('This is a pressure switch mine. Better leave that bugger alone.')
    return true
  end
  local K = squad.TRAPS.K
  local reach = 50 * K
  local allies = squad.VC.alive(p)
  local who, wd = nil, reach * reach
  for _, a in ipairs(allies) do
    local d = (a.x - hit.x) ^ 2 + (a.y - hit.y) ^ 2
    if a.selected and d < reach * reach then who = a break end
  end
  if not who then
    for _, a in ipairs(allies) do
      local d = (a.x - hit.x) ^ 2 + (a.y - hit.y) ^ 2
      if d < wd then who, wd = a, d end
    end
  end
  if not who then
    R.topNote('No one is close enough to the device.')
    playSound('poop')
    return true
  end
  local demo = num(type(who.reconSkills) == 'table' and who.reconSkills.Demo, 0)
  local team = 0
  for _, o in ipairs(allies) do
    if o ~= who and (o.x - who.x) ^ 2 + (o.y - who.y) ^ 2 < 250 * 250 then team = team + 5 end
  end
  local chance = math.min(100,demo * 10 + team + hit.bonus + (squad.PHOTO.wears(who,'eod') and 15 or 0))
  if love.math.random(0, 99) < chance then
    R.topNote(string.format('The mine has been disarmed (%d%%). %s can move now.', chance, squad.TRAPS.name(hit.victim)))
    if R.mission then R.mission.defused=num(R.mission.defused,0)+1 end
    HELI.soundAt('mineDisarmSound', hit.x, hit.y, 1)
    squad.TRAPS.remove(hit)
  else
    hit.strikes = hit.strikes + 1
    if hit.strikes == 1 then
      R.topNote(string.format('Oops, not the red wire!! Two more tries. (%d%%)', chance))
    elseif hit.strikes == 2 then
      R.topNote(string.format('Oh shit, not the blue one either.. next failed attempt will blow up the mine. (%d%%)', chance))
    else
      squad.TRAPS.boom(hit)
    end
  end
  return true
end

-- spotted traps become visible on the ground (placeholder art: the game's AP mine), flares
function squad.TRAPS.drawWorld()
  local g = love.graphics
  local img = rawget(_G, 'APMine')
  local all = rawget(_G, 'showLOS') == 1
  for _, tr in ipairs(R.traps or {}) do
    if tr.spotted then
      if type(img) == 'userdata' then
        g.setColor(1, 1, 1, 1)
        g.draw(img, tr.x, tr.y, tr.rot, 1, 1, img:getWidth() / 2, img:getHeight() / 2)
      end
    elseif all then                                 -- F9: every trap
      g.setColor(0.86, 0.12, 0.10, 0.5)
      g.setLineWidth(1)
      g.circle('line', tr.x, tr.y, 10)
    end
  end
  for _, f in ipairs(R.flares or {}) do
    local a = math.max(0, 1 - f.t / 6)
    g.setColor(1, 0.85, 0.75, 0.18 * a)
    g.circle('fill', f.x, f.y, 160 + f.t * 20)
    g.setColor(1, 0.35, 0.25, 0.9 * a)
    g.circle('fill', f.x, f.y - math.min(f.t, 1.5) * 40, 4)
  end
end

end
do  -- src/field/knife.lua
-- Flash's 25 px becomes 40 here, inside the VC's 60 px all-around scan.
-- Leave room for a manual rear attack before that scan can spot the Ranger.
local K = { REACH = 80, BEHIND = math.rad(100) }
squad.KNIFE = K

function K.victimFor(p, a)
  local best, bd = nil, K.REACH ^ 2
  for _, t in ipairs(p.deployedTroops) do
    if t.vc and squad.VC.isUnit(t) and num(t.dead,0)==0 and num(t.health,0)>0
      and t.vc.mode~='fight' and type(t.x)=='number' and type(t.y)=='number' then
      local dx, dy = a.x-t.x, a.y-t.y
      local d = dx*dx + dy*dy
      if d <= bd and (not best or d < bd)
        and math.abs(HELI.angleDiff(math.atan2(dy,dx),squad.VC.facing(t))) > K.BEHIND
        and squad.VC.sees(a.x,a.y,t.x,t.y) then
        best, bd = t, d
      end
    end
  end
  return best
end

-- Both the prompt and the click use the same world-space check. Recheck at
-- click time because the enemy can turn, move or spot us between frames.
local function knifePair(p, hint)
  if not session or not session.started or pause==1 or session.confirmLeave
    or R.mapOpen or RADIO.open or session.camera or RADIO.FAST.aiming()
    or session.formation or session.scatter or session.c4Aim or squad.MED.armed or not squad.STEALTH.covert() then return end
  local nearby
  for _,a in ipairs(p.deployedTroops) do
    if a.reconKnife and squad.MED.able(a) and num(a.pinned,0)==0
      and not a.reconExtracted and not a.reconEvacuated then
      if a.selected==true or a.selected==1 then
        local t=K.victimFor(p,a)
        if t then return a,t end
      elseif hint and not nearby then
        -- The game's move order clears selection on the way to the target.
        local t=K.victimFor(p,a)
        if t and num(t.flagged,0)>0 then nearby=a end
      end
    end
  end
  return nearby
end

function K.hud(g,p)
  local a,t=knifePair(p,true)
  if not a or (t and num(t.flagged,0)<=0) then return end
  local cx,cy=squad.VC.mouseWorld(p,640,360)
  local at=t or a
  local x,y=640+(at.x-cx)*ZOOM.z,360+(at.y-cy)*ZOOM.z
  if x<0 or y<0 or x>1280 or y>720 then return end
  local text=t and 'Right-click to take down' or 'Select Ranger for takedown'
  g.setFont(font(13))
  outlinedText(g,text,clamp(x-110,0,1060),clamp(y-27*ZOOM.z-20,4,640),220,'center',1,0.88,0.5,1)
end

function K.click(p)
  local a,t=knifePair(p,false)
  if not t then return false end
  a.rotation = math.atan2(a.y-t.y,a.x-t.x) + math.pi/2
  a.targetx,a.targety = a.x,a.y
  t.reconSilent = true
  t.health = -1
  if type(spawnBlood)=='function' then pcall(spawnBlood,t) end
  if type(death)=='function' then
    local ok,err=pcall(death,t)
    if not ok then log('Knife death error: '..tostring(err)) end
  end
  a.kills = num(a.kills,0)+1
  a.xp = num(a.xp,0)+5
  a.hthKills = num(a.hthKills,0)+1
  HELI.soundAt('cqcHit'..love.math.random(1,5),t.x,t.y,0.4)
  return true
end
end
do  -- src/field/roe.lua
-- mission. Only for the squad's own fire (the Huey door guns and Spectre
-- are not affected); spotting is not affected either.
--   Hold fire ...... no one fires, even when spotted and shot at
--   Return fire .... only at an enemy who has fired in the last 15 s
--   Weapons free ... as the game does: any spotted enemy
-- ---------------------------------------------------------------------------
squad.ROE = { MODES = { 'free', 'return', 'hold' }, LABEL = { free = 'WEAPONS FREE', ['return'] = 'RETURN FIRE', hold = 'HOLD FIRE' },
  COLOR = { free = { 0.45, 0.80, 0.30 }, ['return'] = { 0.98, 0.78, 0.30 }, hold = { 0.92, 0.25, 0.18 } },
  W = 168, H = 40, ROW = 30, mode = 'return', MEMORY = 15, open = false }

-- the HUD row right of the vanilla portraits (x = 60 * n, y 670, 40 x 40):
-- the ROE selector, the overt / covert indicator, then the kit bar
function squad.hudX(p)
  local peeps = 0
  for _, s in ipairs(p and p.deployedTroops or {}) do
    if s.faction == 'allied' and num(s.playerControlled, 0) == 1 then peeps = peeps + 1 end
  end
  return 60 * peeps + 60
end
function squad.ROE.box(p) return squad.hudX(p), 670, squad.ROE.W, squad.ROE.H end
function squad.ROE.rowAt(p, mx, my)
  local x, y, w = squad.ROE.box(p)
  for i, m in ipairs(squad.ROE.MODES) do
    local ry = y - 4 - i * squad.ROE.ROW
    if inRect(mx, my, x, ry, w, squad.ROE.ROW) then return m end
  end
  return nil
end

-- a click in the HUD row: true when it is taken
function squad.ROE.click(p, mx, my)
  local x, y, w, h = squad.ROE.box(p)
  if squad.ROE.open then
    local m = squad.ROE.rowAt(p, mx, my)
    squad.ROE.open = false
    if m then
      squad.ROE.mode = m
      playSound('perkClick')
      return true
    end
    if inRect(mx, my, x, y, w, h) then return true end
    return false
  end
  if inRect(mx, my, x, y, w, h) then
    squad.ROE.open = true
    playSound('perkClick')
    return true
  end
  return false
end

function squad.ROE.allows(dude)
  local m = squad.ROE.mode
  if m == 'hold' then return false end
  if m == 'return' then
    local idx = type(convertedId) == 'function' and convertedId(dude.targetPointer) or -1
    local t = idx and idx ~= -1 and player.deployedTroops[idx] or nil
    return t ~= nil and t.reconFiredAt ~= nil and love.timer.getTime() - t.reconFiredAt < squad.ROE.MEMORY
  end
  return true
end

function squad.ROE.panel(g, x, y, w, h, hot)
  g.setColor(0, 0, 0, 0.55)
  g.rectangle('fill', x - 2, y - 2, w + 4, h + 4)
  g.setColor(0.13, 0.12, 0.09, hot and 1 or 0.92)
  g.rectangle('fill', x, y, w, h)
end

function squad.ROE.draw(g, p)
  local x, y, w, h = squad.ROE.box(p)
  local mx, my = love.mouse.getPosition()
  local hot = inRect(mx, my, x, y, w, h) or squad.ROE.open
  squad.ROE.panel(g, x, y, w, h, hot)
  g.setFont(font(11))
  outlinedText(g, 'ROE', x + 6, y + 2, w - 12, 'left', 0.75, 0.72, 0.62, 1)
  local c = squad.ROE.COLOR[squad.ROE.mode]
  g.setColor(c[1], c[2], c[3], 1)
  g.rectangle('fill', x + 6, y + 19, 14, 14)
  g.setFont(inkFont(18))
  outlinedText(g, squad.ROE.LABEL[squad.ROE.mode], x + 26, y + 15, w - 30, 'left',
    hot and 0.98 or 0.92, hot and 0.88 or 0.90, hot and 0.57 or 0.82, 1)
  -- the list, upwards
  if squad.ROE.open then
    local over = squad.ROE.rowAt(p, mx, my)
    for i, m in ipairs(squad.ROE.MODES) do
      local ry = y - 4 - i * squad.ROE.ROW
      squad.ROE.panel(g, x, ry, w, squad.ROE.ROW - 2, over == m)
      local cc = squad.ROE.COLOR[m]
      g.setColor(cc[1], cc[2], cc[3], 1)
      g.rectangle('fill', x + 6, ry + 7, 14, 14)
      g.setFont(inkFont(18))
      local sel = m == squad.ROE.mode
      outlinedText(g, squad.ROE.LABEL[m], x + 26, ry + 4, w - 30, 'left',
        (over == m or sel) and 0.98 or 0.85, (over == m or sel) and 0.88 or 0.85, (over == m or sel) and 0.57 or 0.80, 1)
    end
  end
  -- overt / covert, as the flash game shows it
  squad.STEALTH.draw(g, x + w + 10, y)
end

-- ---------------------------------------------------------------------------
end
do  -- src/field/stealth.lua
-- Overt / covert, as in the old Recon flash game: the squad is overt while
-- the enemy is alerted (_root.tension: 100 s after an unsuppressed shot, a
-- blast, a Huey on the ground, a flare trap, a VC spotting one of you or
-- firing), covert the rest of the time. Each time you go overt the enemy
-- grows more watchful: a calm VC sees 50 px (x 1.6) farther, up to the
-- alert range (the flash game: 200 + 50 per time overt). Movement is not
-- affected.
-- ---------------------------------------------------------------------------
squad.STEALTH = { W = 120 }
function squad.STEALTH.covert() return num(R.tension, 0) <= 0 end
function squad.STEALTH.update()
  local overt = not squad.STEALTH.covert()
  if overt and not R.wasOvert then R.totalOvert = num(R.totalOvert, 0) + 1 end
  R.wasOvert = overt
end
function squad.STEALTH.draw(g, x, y)
  local w, h = squad.STEALTH.W, squad.ROE.H
  squad.ROE.panel(g, x, y, w, h, false)
  g.setFont(font(11))
  outlinedText(g, 'STATUS', x + 6, y + 2, w - 12, 'left', 0.75, 0.72, 0.62, 1)
  g.setFont(inkFont(20))
  if squad.STEALTH.covert() then
    outlinedText(g, 'COVERT', x, y + 14, w, 'center', 0.45, 0.80, 0.30, 1)
  else
    outlinedText(g, 'OVERT', x, y + 13, w, 'center', 0.92, 0.25, 0.18, 1)
    local f = clamp(num(R.tension, 0) / squad.QRF.TENSION, 0, 1)
    g.setColor(0.92, 0.25, 0.18, 0.9)
    g.rectangle('fill', x + 6, y + h - 5, (w - 12) * f, 2)
  end
end

-- A VC sees in a cone in front of him (110 degrees; anything within 60 px
-- he notices anyway). The game turns a soldier with rotation = facing - 90.
squad.VC.CONE = math.rad(55)
function squad.VC.facing(s) return num(s.rotation, 0) + math.pi / 2 end
function squad.VC.inCone(s, tx, ty)
  local dx, dy = tx - s.x, ty - s.y
  if dx * dx + dy * dy < 60 * 60 then return true end
  local d = (math.atan2(dy, dx) - squad.VC.facing(s) + math.pi) % (2 * math.pi) - math.pi
  return math.abs(d) <= squad.VC.CONE
end

-- the sight range the AI uses (shorter at night)
function squad.VC.sightRange(p,s)
  local night = CLOCK.dark() >= 0.5
  if s and s.reconUnit=='sniper' then return 1000*squad.VC.K*(night and .5 or 1) end
  local calm = math.min(400, 300 + 50 * num(R.totalOvert, 0))
  return ((num(p.tension, 0) > 0 or num(R.tension, 0) > 0) and 400 or calm) * squad.VC.K * (night and 0.5 or 1)
end

-- F9 (tactical view): the cones of the VC you can see
function squad.VC.drawCones(p)
  local g = love.graphics
  for _, s in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(s) and num(s.dead, 0) == 0 and type(s.x) == 'number'
      and (num(s.flagged, 0) > 0 or rawget(_G, 'showEnemy') == 1) then
      local r = squad.VC.sightRange(p,s)
      local f = squad.VC.facing(s)
      g.setColor(0.9, 0.15, 0.1, 0.12)
      g.arc('fill', 'pie', s.x, s.y, r, f - squad.VC.CONE, f + squad.VC.CONE, 24)
      g.setColor(0.9, 0.15, 0.1, 0.55)
      g.arc('line', 'pie', s.x, s.y, r, f - squad.VC.CONE, f + squad.VC.CONE, 24)
    end
  end
end

-- line of sight through the jungle (and the game's own buildings and smoke)
function squad.VC.sees(x1, y1, x2, y2)
  if JUNGLE.blocks(x1, y1, x2, y2) then return false end
  local los = rawget(_G, 'los')
  if type(los) == 'function' then
    local ok, v = pcall(los, x1, x2, y1, y2)
    if ok and v == false then return false end
  end
  return true
end

function squad.VC.alive(p)
  local list = {}
  for _, a in ipairs(p.deployedTroops or {}) do
    if a.faction == 'allied' and num(a.playerControlled, 0) == 1 and num(a.dead, 0) == 0
      and num(a.health, 0) > 0 and not a.reconAboard and type(a.x) == 'number' then list[#list + 1] = a end
  end
  return list
end

end
do  -- src/field/squad_noise.lua
-- ---- your soldiers: noise and footprints ----------------------------------
function squad.VC.allyStep(p, dt, allies)
  local rnd = love.math.random
  for _, a in ipairs(allies) do
    -- Transport and casualty placement are not footsteps.
    if a.reconCarriedBy or a.reconExtracted or a.reconEvacuated or a.reconAboard or squad.MED.downed(a) then
      a.reconStepX, a.reconStepY = nil, nil
    else
      a.reconNoiseT = num(a.reconNoiseT, rnd() * 3) - dt
      local lx, ly = a.reconStepX or a.x, a.reconStepY or a.y
      if a.reconNoiseT <= 0 then
        a.reconNoiseT = rnd() * 3.3
        local dx, dy = a.x - lx, a.y - ly
        a.reconStepX, a.reconStepY = a.x, a.y
        if dx * dx + dy * dy > 15 * 15 then                    -- he has been moving
          local bulk = num(type(a.weapon) == 'table' and a.weapon.bulk, 0)   -- weapon, spare rounds and kit
          local stealth = num(type(a.reconSkills) == 'table' and a.reconSkills.Stealth, 0)
          local rain = WEATHER.kind and WEATHER.kind ~= 'Clear'
          if rnd(0, 199) < bulk and rnd(0, 99) > 30 + stealth * 10 and not (rain and rnd() < 0.5) then
            if squad.PHOTO.wears(a,'beret') and rnd()<.10 then
              -- Green Beret prevents this movement event.
            elseif rnd() < 0.75 then
              squad.VC.noise(a.x, a.y, a)
            elseif not squad.PHOTO.wears(a,'sandals') then
              squad.VC.addTrack(a.x, a.y, math.atan2(dy, dx))
            end
          end
        end
      end
    end
  end
end

-- Under fire. The VC shot at learns the shooter's exact spot only if the
-- round hits him (squad.VC.brain); he and the VC within ALERT_R of him are
-- alerted and go to look where the squad roughly is. Not for suppressed fire.
squad.VC.ALERT_R = 300
-- roughly where the squad is: the middle of its living soldiers, give or take 150 px
function squad.VC.squadArea(p)
  local sx, sy, n = 0, 0, 0
  for _, a in ipairs(p.deployedTroops or {}) do
    if a.faction == 'allied' and num(a.playerControlled, 0) == 1 and num(a.dead, 0) == 0 and type(a.x) == 'number' then
      sx, sy, n = sx + a.x, sy + a.y, n + 1
    end
  end
  if n == 0 then return nil end
  local rnd = love.math.random
  return sx / n + rnd(-150, 150), sy / n + rnd(-150, 150)
end
function squad.VC.alertAt(p, x, y, r)
  if not p or type(x) ~= 'number' then return end
  local ax, ay = squad.VC.squadArea(p)
  if not ax then return end
  for _, d in ipairs(p.deployedTroops or {}) do
    local v = d.vc
    if v and num(d.dead, 0) == 0 and num(d.health, 0) > 0 and v.mode ~= 'flee'
      and (d.x - x) ^ 2 + (d.y - y) ^ 2 < r * r then
      squad.VC.react(d, squad.VC.clampX(ax + love.math.random(-60, 60)), squad.VC.clampY(ay + love.math.random(-60, 60)))
    end
  end
end

-- Coming under fire, a VC does not charge: for 2.5-5 s he scrambles, to
-- the far side of the nearest tree or rock within 180 px, else a few steps
-- aside; a shaken man (morale under 55) may bolt back first. The shock
-- costs 5-15 morale. Then he goes to look where the squad roughly is
-- (ax, ay), or, if he knows where the shot came from (kx, ky: hit, or he
-- saw one of the squad meanwhile), he fights towards it.
squad.VC.REACT_T, squad.VC.COVER_R = { 25, 50 }, 180
function squad.VC.react(d, ax, ay, kx, ky)
  local v = d.vc
  if not v or v.mode == 'flee' then return end
  local rnd = love.math.random
  if v.mode == 'fight' then
    if kx then v.lastx, v.lasty, v.t = kx, ky, 15 end
    return
  end
  if v.mode == 'react' then                          -- already scrambling: just learn more
    if kx then v.after = { 'fight', kx, ky } end
    return
  end
  pcall(squad.VC.leaveTrack, d)
  v.post = nil
  v.morale = v.morale - rnd(5, 15)
  v.after = kx and { 'fight', kx, ky } or { 'noise', ax, ay }
  v.mode, v.t = 'react', rnd(squad.VC.REACT_T[1], squad.VC.REACT_T[2]) / 10
  if v.station and not v.station.section.destroyed then
    v.gx,v.gy=v.station.x,v.station.y
    return
  end
  local tx, ty = kx or ax, ky or ay                   -- where the danger is
  local away = math.atan2(d.y - ty, d.x - tx)
  if v.morale < 55 and rnd() < 0.5 then
    -- panic: back off the way he came
    local dist = rnd(150, 260)
    local a = away + (rnd() - 0.5) * 1.2
    v.gx, v.gy = squad.VC.clampX(d.x + math.cos(a) * dist), squad.VC.clampY(d.y + math.sin(a) * dist)
    return
  end
  -- cover: the far side of the nearest tree or rock
  local best, bd = nil, squad.VC.COVER_R ^ 2
  if JUNGLE.active then
    local R0 = squad.VC.COVER_R
    local near = JUNGLE.jquery({ JUNGLE.vgrid, JUNGLE.ggrid }, { { d.x - R0, d.y - R0, d.x + R0, d.y + R0 } }, {})
    for _, o in ipairs(near) do
      if not o.dead and (o.kind == 'tree' or o.kind == 'rock') then
        local dd = (o.x - d.x) ^ 2 + (o.y - d.y) ^ 2
        if dd < bd then best, bd = o, dd end
      end
    end
  end
  if best then
    local a = math.atan2(best.y - ty, best.x - tx)
    local off = num(best.r, 10) + 14
    v.gx, v.gy = squad.VC.clampX(best.x + math.cos(a) * off), squad.VC.clampY(best.y + math.sin(a) * off)
  else
    -- scatter: a few steps aside, away from the danger
    local a = away + (rnd() < 0.5 and 1 or -1) * (0.6 + rnd() * 0.9)
    local dist = rnd(60, 140)
    v.gx, v.gy = squad.VC.clampX(d.x + math.cos(a) * dist), squad.VC.clampY(d.y + math.sin(a) * dist)
  end
end

-- an allied soldier fired an unsuppressed shot at a VC
function squad.VC.underFire(p, a)
  local cid = rawget(_G, 'convertedId')
  if type(cid) ~= 'function' or a.targetPointer == nil then return end
  local ok, id = pcall(cid, a.targetPointer)
  local t = ok and p.deployedTroops[id]
  if type(t) ~= 'table' or not t.vc or type(t.x) ~= 'number' then return end
  t.vc.shotBy = { x = a.x, y = a.y, at = love.timer.getTime() }   -- if it hits, he knows from where
  squad.VC.alertAt(p, t.x, t.y, squad.VC.ALERT_R)
end

-- a blast set off by one of the squad (his grenade, his rifle grenade): the VC near it
function squad.VC.blastAlert(p, x, y)
  squad.VC.alertAt(p, x, y, squad.VC.ALERT_R)
end

function squad.VC.noise(x, y, who, reach)
  if who and who.reconSilentOps and love.math.random()<.25 then return end
  R.noises[#R.noises + 1] = { x = x, y = y, t = 1.2, heard = 0 }
  if who then
    R.voiceDude = nil
    local n = love.math.random(1, 7)
    local src = rawget(_G, 'reconNoise' .. n)
    if src and src.clone then
      pcall(function()
        local c = src:clone()
        local stepScale = rawget(_G, 'stepScale')
        if type(stepScale) == 'function' then c:setVolume(clamp(num(stepScale(who), 1), 0, 1) * 0.7) end
        c:play()
      end)
    end
  end
  -- VC in earshot go and look (no more than 4)
  local p = currentPlayer()
  reach = reach or 450 * squad.VC.K
  local near = {}
  for _, s in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(s) and num(s.dead, 0) == 0 and s.vc and s.vc.mode ~= 'fight' and s.vc.mode ~= 'flee' then
      local d = (s.x - x) ^ 2 + (s.y - y) ^ 2
      if d < reach * reach then near[#near + 1] = { s, d } end
    end
  end
  table.sort(near, function(a, b) return a[2] < b[2] end)
  for i = 1, math.min(4, #near) do
    local s = near[i][1]
    squad.VC.leaveTrack(s)
    s.vc.mode, s.vc.t = 'noise', 25
    s.vc.gx, s.vc.gy = x + love.math.random(-120, 120), y + love.math.random(-120, 120)
    if i == 1 then R.voiceDude = s pcall(squad.VC.say, 'huh', 0.6, 1) end
  end
end

function squad.VC.addTrack(x, y, rot)
  if x<0 or y<0 or (R.mapW and x>R.mapW) or (R.mapH and y>R.mapH) then return end
  local t = R.tracks
  t[#t + 1] = { x = x, y = y, rot = rot, born = love.timer.getTime(), inv = 0 }
  while #t > squad.VC.MAX_TRACKS do
    local old = table.remove(t, 1)
    old.gone = true
  end
end

function squad.VC.leaveTrack(s)
  local tr = s.vc and s.vc.track
  if tr then tr.inv = math.max(0, num(tr.inv, 0) - 1) end
  if s.vc then s.vc.track = nil end
end

-- the footprint under a world point
function squad.VC.trackAt(wx, wy)
  for i = #R.tracks, 1, -1 do
    local t = R.tracks[i]
    if (t.x - wx) ^ 2 + (t.y - wy) ^ 2 < 18 * 18 then return t end
  end
  return nil
end

function squad.VC.mouseWorld(p, mx, my)
  local vx, vy = mx, my
  if ZOOM.z ~= 1 then vx, vy = ZOOM.toVanilla(mx, my) end
  return vx + num(p.masterScreenx, num(p.screenx, 0)), vy + num(p.masterScreeny, num(p.screeny, 0))
end

-- a click on a footprint: the selected soldier next to it conceals it
function squad.VC.clickTrack(p, mx, my)
  local wx, wy = squad.VC.mouseWorld(p, mx, my)
  local tr = squad.VC.trackAt(wx, wy)
  if not tr then return false end
  local best, bd = nil, 100 * 100
  for _, a in ipairs(squad.VC.alive(p)) do
    local d = (a.x - tr.x) ^ 2 + (a.y - tr.y) ^ 2
    if d < bd then best, bd = a, d end
  end
  if not best then
    toast('No one is near enough to the tracks..')
    playSound('poop')
    return true
  end
  local stealth = num(type(best.reconSkills) == 'table' and best.reconSkills.Stealth, 0)
  tr.conceal = { by = best, t = 0, need = math.max(10, 100 - stealth * 10) / 30 }
  playSound('reconHideShit')
  return true
end

end
do  -- src/field/vc_ai.lua
-- ---- the VC ----------------------------------------------------------------
-- A sapper uses the normal contact and last-seen logic. Hold rifle fire
-- while closing. The volley runs every frame, independent of staggered AI.
local function sapperClose(s,v,seen)
  if s.reconUnit~='daccong' or s.sapperSpent or v.mode~='fight' then return false end
  if not v.lastx or num(s.pinned,0)~=0 or num(s.onFire,0)>0 then return false end
  v.station=nil
  s.patrolTimer=2
  s.targetx,s.targety=v.lastx,v.lasty
  if seen and (s.x-seen.x)^2+(s.y-seen.y)^2<=240^2 then
    s.sapperSpent=true
    s.volley={time=0,n=0,x=seen.x,y=seen.y}
    s.targetx,s.targety=s.x,s.y
  end
  return true
end

function squad.VC.volley(s,index,dt)
  local b=s.volley
  if not b then return end
  if not alive(s) or num(s.pinned,0)~=0 or num(s.onFire,0)>0 then
    s.volley=nil
    return
  end
  s.targetx,s.targety=s.x,s.y
  s.rotation=math.atan2(s.x-b.x,b.y-s.y)
  b.time=b.time+dt
  while b.n<4 and b.time+1e-7 >= (b.n+1)*.25 do
    b.n=b.n+1
    -- Native Axis throwFrag selects fragGrenade2, including sound and fuse.
    s.frags=1
    throwFrag(index,nil,b.x+love.math.random(-35,35),b.y+love.math.random(-35,35))
    s.frags=0
  end
  if b.n==4 then s.volley=nil return end
  -- Keep the native animation timer from issuing an extra throw.
  s.state='fragThrow'..(1+math.min(2,math.floor((b.time%0.25)*12)))
  s.stateTimer=2
end

function squad.VC.brain(p, s, allies, dt)
  local v = s.vc
  local rnd = love.math.random
  local K = squad.VC.K
  -- morale: hits hurt it, it comes back slowly
  local h = num(s.health, 0)
  if h < v.lastHealth then
    v.morale = v.morale - (v.lastHealth - h) * 1.2
    -- hit: he knows he is under fire (no stealth roll to see his attackers);
    -- hit by an unsuppressed round he also knows exactly where it came from
    local sb = v.shotBy
    local known = sb and love.timer.getTime() - sb.at < 1.5
    if known then
      squad.VC.react(s, sb.x, sb.y, sb.x, sb.y)
    else
      squad.VC.react(s, s.x, s.y, s.x, s.y)              -- under fire, from he does not know where: hold here
    end
    v.shotBy = nil
  end
  v.lastHealth = h
  if v.mode ~= 'fight' then v.morale = math.min(100, v.morale + dt * 2) end
  v.t = v.t - dt
  -- who of the squad can he see (in his cone)? Alerted (fighting, or 100 s
  -- after a shot or a blast): anyone he sees. Otherwise every few seconds a
  -- stealth roll for each (squad.VC.stealthScan)
  local range = squad.VC.sightRange(p,s)
  v.hiddenMedals=nil
  local cands = {}
  for _, a in ipairs(allies) do
    local d = (a.x - s.x) ^ 2 + (a.y - s.y) ^ 2
    if d < range * range and squad.VC.inCone(s, a.x, a.y) and squad.VC.sees(s.x, s.y, a.x, a.y) then
      if squad.MEDALS.has(a,4) and rnd(0,99)<10 then
        v.hiddenMedals=v.hiddenMedals or {}
        v.hiddenMedals[a]=true
      else
        cands[#cands + 1] = { a, d }
      end
    end
  end
  table.sort(cands, function(x, y) return x[2] < y[2] end)
  local seen
  if v.mode == 'fight' or num(R.tension, 0) > 0 then
    seen = cands[1] and cands[1][1]
  else
    v.scan = num(v.scan, rnd() * 3) - dt
    if v.scan <= 0 then
      v.scan = rnd(60, 160) / squad.QRF.FPS               -- the flash game's actionTimer (frames)
      if #cands > 0 then seen = squad.VC.stealthScan(s, cands, allies) end
      if seen and not seen.reconRelief then R.tension = squad.QRF.TENSION end   -- spotted: the squad is overt
    end
  end
  local busy = s.state == 'aim' or s.state == 'fire' or s.state == 'proneAim' or s.state == 'proneFire'
  -- running away
  if v.mode ~= 'flee' and v.morale < 25 then
    local near, nd = nil, math.huge
    for _, a in ipairs(allies) do
      local d = (a.x - s.x) ^ 2 + (a.y - s.y) ^ 2
      if d < nd then near, nd = a, d end
    end
    squad.VC.leaveTrack(s)
    v.mode, v.t = 'flee', rnd(12, 20)
    local ang = near and math.atan2(s.y - near.y, s.x - near.x) or rnd() * math.pi * 2
    v.gx, v.gy = squad.VC.clampX(s.x + math.cos(ang) * 1600), squad.VC.clampY(s.y + math.sin(ang) * 1600)
    s.pinned, s.state, s.retreating = 0, 'idle', 0
  end
  if v.mode == 'flee' then
    if v.t <= 0 then v.mode, v.t, v.morale = 'patrol', 0, 60 end
  elseif v.mode == 'react' then
    -- scrambling for cover (squad.VC.react): he may fire, but does not close in yet
    if seen then
      v.after = { 'fight', seen.x, seen.y }
      if R.mission and not seen.reconRelief then R.mission.squadSpotted = true end
    end
    if v.t <= 0 then
      local af = v.after or { 'noise', s.x, s.y }
      v.after = nil
      if af[1] == 'fight' then
        v.mode, v.t, v.lastx, v.lasty = 'fight', 15, af[2], af[3]
      else
        v.mode, v.t, v.gx, v.gy = 'noise', 25, af[2], af[3]
      end
    end
  elseif seen or busy then
    if seen then
      v.lastx, v.lasty = seen.x, seen.y
      if R.mission and not seen.reconRelief then R.mission.squadSpotted = true end    -- (the bonus of a Recon mission)
    end
    if v.mode ~= 'fight' then squad.VC.leaveTrack(s) end
    v.mode, v.t = 'fight', 15
  elseif v.mode == 'fight' and v.t <= 0 then
    -- lost them: go where they were seen last
    v.mode, v.t = 'noise', 20
    v.gx, v.gy = v.lastx or s.x, v.lasty or s.y
  end
  if sapperClose(s,v,seen) then return end
  -- A garrison can break and flee, but otherwise fights from its sandbags.
  if v.station and v.station.section.destroyed then
    v.station=squad.FIREBASE.replacement(s)
    v.look=nil
  end
  if v.station and v.mode~='flee' then
    if v.mode=='patrol' or (v.mode=='noise' and v.t<=0) then v.mode='guard' end
    if v.mode~='noise' then v.gx,v.gy=v.station.x,v.station.y end
    if num(s.pinned,0)==0 then s.targetx,s.targety=v.station.x,v.station.y end
    s.patrolTimer=2
    return
  end
  -- footprints (patrolling or holding: the flash game's track search)
  if (v.mode == 'patrol' or v.mode == 'guard') and #R.tracks > 0 then
    local best, bd = nil, (500 * K) ^ 2
    for _, tr in ipairs(R.tracks) do
      if not tr.gone and num(tr.inv, 0) < 2 then
        local d = (tr.x - s.x) ^ 2 + (tr.y - s.y) ^ 2
        if d < bd and squad.VC.sees(s.x, s.y, tr.x, tr.y) then best, bd = tr, d end
      end
    end
    if best then
      v.track, best.inv = best, num(best.inv, 0) + 1
      v.mode, v.t = 'track', 40
      v.gx, v.gy = best.x, best.y
      v.following = false
    end
  end
  if v.mode == 'track' then
    local tr = v.track
    if not tr or tr.gone or v.t <= 0 then
      squad.VC.leaveTrack(s)
      v.mode, v.t = 'patrol', 0
    elseif not v.following and (tr.x - s.x) ^ 2 + (tr.y - s.y) ^ 2 < (200 * K) ^ 2 then
      -- close: follow it the way it points
      v.following = true
      v.gx, v.gy = squad.VC.clampX(tr.x + math.cos(tr.rot) * 700), squad.VC.clampY(tr.y + math.sin(tr.rot) * 700)
      v.t = 25
    end
  end
  if v.mode=='order' and (v.t<=0 or (s.x-v.gx)^2+(s.y-v.gy)^2<90^2) then
    v.mode,v.t='patrol',0
  end
  if v.mode == 'noise' or v.mode == 'go' then
    if v.t <= 0 or ((v.gx - s.x) ^ 2 + (v.gy - s.y) ^ 2 < 90 * 90 and v.mode == 'noise' and v.t < 15) then
      v.mode, v.t = (v.mode == 'go' and not v.qrf) and 'guard' or 'patrol', 0
      if v.mode == 'guard' then
        local g = R.vcGroups[v.group]
        if g then g.hx, g.hy, g.guard = s.x, s.y, true end
      end
    end
  end
  -- where to walk
  local g = R.vcGroups[v.group]
  -- Counter-LURPs keep their assigned post instead of rolling patrol waypoints.
  if v.mode=='patrol' and v.postGoal then
    local q=R.qrf or {}
    v.gx,v.gy=(q.x or v.postGoal[1])+v.ox,(q.y or v.postGoal[2])+v.oy
  elseif v.mode == 'patrol' and g then
    if g.guard then v.mode = 'guard' else
      if (g.x - s.x) ^ 2 + (g.y - s.y) ^ 2 < 220 * 220 or num(g.t, 0) <= 0 then
        g.x = squad.VC.clampX(g.x + rnd(-3000, 3000))
        g.y = squad.VC.clampY(g.y + rnd(-3000, 3000))
        g.t = 90
      end
      v.gx, v.gy = g.x + v.ox, g.y + v.oy
    end
  end
  if v.mode == 'guard' and g then
    -- a post of his own by the group's spot: he stays there and looks around (squad.VC.steer)
    if not v.post or v.post[3] ~= g.hx or v.post[4] ~= g.hy then
      v.post = { g.hx + rnd(-220, 220), g.hy + rnd(-220, 220), g.hx, g.hy }
    end
    v.gx, v.gy = v.post[1], v.post[2]
  end
  if v.mode == 'fight' then
    -- close in to about 350 px of where the squad was seen, then hold
    local tx, ty = v.lastx or s.x, v.lasty or s.y
    local d = math.sqrt((tx - s.x) ^ 2 + (ty - s.y) ^ 2)
    if d > 350 then
      v.gx, v.gy = s.x + (tx - s.x) * (d - 300) / d, s.y + (ty - s.y) * (d - 300) / d
    else
      v.gx, v.gy = s.x, s.y
    end
  end
  if v.gx and num(s.pinned, 0) == 0 then
    s.targetx, s.targety = squad.VC.clampX(v.gx), squad.VC.clampY(v.gy)
  end
  s.patrolTimer = 2                       -- the game's axis movement AI stays out of it
end

-- Stealth, as in the old Recon flash game. A VC who is not alerted looks
-- around every 3-8 s. For each of the squad in his cone, nearest first:
--   rain or storm: 15 % he misses him altogether
--   half the time he does not look his way
--   otherwise a stealth roll: pass on d100 < 30 + 10 x Stealth + 5 for each
--     other squad member within 250 px (no Stealth at all: 30 %, plus buddies)
--   failed: a man on the move is spotted. A man keeping still is not, but by
--     day the VC comes to look half the time, and spots him within 100 px.
function squad.VC.stealthScan(s, cands, allies)
  local rnd = love.math.random
  local rain = WEATHER.kind and WEATHER.kind ~= 'Clear'
  local day = CLOCK.dark() < 0.5
  for _, c in ipairs(cands) do
    local a, d2 = c[1], c[2]
    if a.reconRelief then return a end
    if not (rain and rnd(0, 99) < 15) and rnd(0, 99) < 50 then
      local stealth = num(type(a.reconSkills) == 'table' and a.reconSkills.Stealth, 0)
      local team = 0
      for _, o in ipairs(allies) do
        if o ~= a and (o.x - a.x) ^ 2 + (o.y - a.y) ^ 2 < 250 * 250 then team = team + 5 end
      end
      if rnd(0, 99) >= 30 + stealth * 10 + team then
        if a.reconMoving then return a end
        if day then
          local v = s.vc
          if rnd() < 0.5 and (v.mode == 'patrol' or v.mode == 'guard' or v.mode == 'track') then
            squad.VC.leaveTrack(s)
            v.mode, v.t, v.gx, v.gy = 'noise', 20, a.x, a.y
          end
          if d2 < 100 * 100 then return a end
        end
      end
    end
  end
  return nil
end

-- Calm VC (patrolling, guarding or following footprints, no alert):
--   walk at 60 % of their speed (slower than your soldiers)
--   turn smoothly, 90 degrees a second at most: no sudden turns
--   a guard at his post looks around very slowly: a new direction within
--   70 degrees every 6-14 s, turning 18 degrees a second
-- A VC who heard a noise turns quickly (240 degrees a second); alerted VC
-- (fighting, fleeing, the 100 s after a shot or blast) are left to the game.
squad.VC.CALM_SPEED = 0.6
squad.VC.TURN = { patrol = math.rad(90), guard = math.rad(18), noise = math.rad(240) }
function squad.VC.calm(v)
  return num(R.tension, 0) <= 0 and (v.mode == 'order' or v.mode == 'patrol' or v.mode == 'guard' or v.mode == 'track')
end

function squad.VC.steer(p, dt)
  dt = math.min(num(dt, 0), 0.1)
  local rnd = love.math.random
  for _, s in ipairs(p.deployedTroops or {}) do
    local v = s.vc
    if v and squad.VC.isUnit(s) and num(s.dead, 0) == 0 and num(s.health, 0) > 0 and type(s.rotation) == 'number' then
      if v.baseSpeed == nil and type(s.speed) == 'number' then v.baseSpeed = s.speed end
      local calm = squad.VC.calm(v)
      if v.baseSpeed then s.speed = calm and v.baseSpeed * squad.VC.CALM_SPEED or v.baseSpeed end
      if v.station and v.mode~='flee' then
        squad.FIREBASE.steer(s,v,dt)
      elseif calm or (v.mode == 'noise' and num(R.tension, 0) <= 0) then
        v.rot = v.rot or s.rotation
        local want, rate = s.rotation, squad.VC.TURN.patrol
        if v.mode == 'noise' then
          rate = squad.VC.TURN.noise
        elseif v.mode == 'guard' and v.gx and (v.gx - s.x) ^ 2 + (v.gy - s.y) ^ 2 < 40 * 40 then
          -- at his post: he stands where he is (so he doesn't walk off the way he looks)
          if v.post then v.post[1], v.post[2] = s.x, s.y end
          v.gx, v.gy = s.x, s.y
          s.targetx, s.targety = s.x, s.y
          v.lookT = num(v.lookT, 0) - dt
          if v.lookT <= 0 or not v.look then
            v.lookT = rnd(6, 14)
            v.look = (v.look or v.rot) + math.rad(rnd(-70, 70))
          end
          want, rate = v.look, squad.VC.TURN.guard
        end
        local d = HELI.angleDiff(want, v.rot)
        v.rot = v.rot + clamp(d, -rate * dt, rate * dt)
        s.rotation = v.rot
      else
        v.rot, v.look = s.rotation, nil
      end
    end
  end
end

-- Includes passengers killed before they ever enter the infantry simulation.
function squad.VC.countKills(n)
  if R.mission then
    R.mission.vcKills = num(R.mission.vcKills, 0) + n
    if CLOCK.dark()>=.5 then R.mission.nightKills=num(R.mission.nightKills,0)+n end
  end
end

-- a VC died: friends near him lose heart; a Company or Regiment replaces him
function squad.VC.died(p, s)
  squad.VC.countKills(1)
  for _, o in ipairs(p.deployedTroops or {}) do
    if o ~= s and o.vc and num(o.dead, 0) == 0 and (o.x - s.x) ^ 2 + (o.y - s.y) ^ 2 < 600 * 600 then
      o.vc.morale = o.vc.morale - 30
    end
  end
  squad.VC.leaveTrack(s)
  -- his body can be searched (squad.STRUCT.addBody)
  pcall(squad.STRUCT.addBody, p, s)
  pcall(squad.HVT.died, p, s)
  -- friends who see him drop (in their cone, in sight) come to look
  for _, o in ipairs(p.deployedTroops or {}) do
    local v = o.vc
    local range = squad.VC.sightRange(p,o)
    if o ~= s and v and num(o.dead, 0) == 0 and (v.mode == 'patrol' or v.mode == 'guard' or v.mode == 'track')
      and (o.x - s.x) ^ 2 + (o.y - s.y) ^ 2 < range * range and squad.VC.inCone(o, s.x, s.y)
      and squad.VC.sees(o.x, o.y, s.x, s.y) then
      squad.VC.leaveTrack(o)
      v.mode, v.t, v.gx, v.gy = 'noise', 25, s.x, s.y
    end
  end
  if num(R.vcForce, 0) >= 4 and love.math.random() < 0.5 then
    pcall(squad.VC.reinforce, s.x, s.y)
  end
end

function squad.VC.update(p, dt)
  if not R.tracks then squad.VC.reset() end
  local allies = squad.VC.alive(p)
  -- who of the squad is on the move (for the stealth roll)
  for _, a in ipairs(allies) do
    local lx, ly = a.reconPX, a.reconPY
    a.reconMoving = lx ~= nil and ((a.x - lx) ^ 2 + (a.y - ly) ^ 2) > 0.04
    a.reconPX, a.reconPY = a.x, a.y
  end
  pcall(squad.VC.allyStep, p, dt, allies)
  if session and session.guides then
    for _,a in ipairs(session.guides) do
      if alive(a) then
        a.reconMoving=(a.targetx-a.x)^2+(a.targety-a.y)^2>25^2
        allies[#allies+1]=a
      end
    end
  end
  for _,t in ipairs(squad.OPS.main and squad.OPS.main.relief or {}) do
    if num(t.dead,0)==0 and t.health>0 then allies[#allies+1]=t end
  end
  -- noises fade, groups tick
  for i = #R.noises, 1, -1 do
    local n = R.noises[i]
    n.t = n.t - dt
    if n.t <= 0 then table.remove(R.noises, i) end
  end
  for _, g in ipairs(R.vcGroups) do g.t = num(g.t, 0) - dt end
  -- footprints being concealed
  for i = #R.tracks, 1, -1 do
    local tr = R.tracks[i]
    local c = tr.conceal
    if c then
      local a = c.by
      if num(a.dead, 0) ~= 0 or (a.x - tr.x) ^ 2 + (a.y - tr.y) ^ 2 > 130 * 130 then
        tr.conceal = nil
      else
        c.t = c.t + dt
        if c.t >= c.need then tr.gone = true table.remove(R.tracks, i) end
      end
    end
  end
  squad.VC.orders(p, dt)
  squad.EnemyTracks.update(p, dt)
  -- the VC, a quarter of them each frame
  R.vcTick = (num(R.vcTick, 0) % 4) + 1
  local idx = 0
  for index, s in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(s) and not s.reconGunner then
      if R.mission and num(s.shots,0)>num(s.reconCountedShots,0) then
        R.mission.enemyShots=num(R.mission.enemyShots,0)+s.shots-num(s.reconCountedShots,0)
        s.reconCountedShots=s.shots
      end
      if num(s.dead, 0) ~= 0 or num(s.health, 1) <= 0 then
        if s.vc and not s.vc.dead then s.vc.dead = true pcall(squad.VC.died, p, s) end
      else
        idx = idx + 1
        if not s.vc then
          local gid = #R.vcGroups + 1
          R.vcGroups[gid] = { x = s.x, y = s.y, hx = s.x, hy = s.y }
          s.vc = { postGoal = s.reconUnit=='counter' and {s.x,s.y} or nil, group = gid, ox = 0, oy = 0, mode = 'patrol', t = 0, morale = 80, lastHealth = num(s.health, 50) }
        end
        if s.volley then
          squad.VC.volley(s,index,dt)
        elseif (idx % 4) + 1 == R.vcTick then
          local ok, err = pcall(squad.VC.brain, p, s, allies, dt * 4)
          if not ok then log('VC AI error: ' .. tostring(err)) s.vc.mode = 'patrol' end
        elseif s.vc.mode ~= 'fight' then
          s.patrolTimer = 2
        end
      end
    end
  end
end

-- footprints on the ground (world coordinates, under the canopy)
function squad.VC.drawWorld()
  if not R.tracks or #R.tracks == 0 then return end
  local g = love.graphics
  local img = rawget(_G, 'reconTrack')
  local now = love.timer.getTime()
  for _, tr in ipairs(R.tracks) do
    if type(img) == 'userdata' then
      g.setColor(1, 1, 1, 0.9)
      g.draw(img, tr.x, tr.y, tr.rot, 1, 1, img:getWidth() / 2, img:getHeight() / 2)
    else
      g.setColor(0.35, 0.30, 0.18, 0.8)
      g.rectangle('fill', tr.x - 6, tr.y - 2, 12, 4)
    end
    -- a green ring spreads out where a new one was left (as in the flash game)
    local age = now - tr.born
    if age < 1.6 then
      g.setColor(0.45, 0.65, 0.10, 1 - age / 1.6)
      g.setLineWidth(2)
      g.circle('line', tr.x, tr.y, 8 + age * 40)
    end
    if tr.conceal then
      g.setColor(0.98, 0.88, 0.57, 0.9)
      g.setLineWidth(3)
      g.arc('line', 'open', tr.x, tr.y, 16, -math.pi / 2, -math.pi / 2 + math.pi * 2 * math.min(1, tr.conceal.t / tr.conceal.need), 24)
    end
    g.setLineWidth(1)
  end
  g.setColor(1, 1, 1, 1)
end

-- the hint over a footprint under the mouse
function squad.VC.drawHud(g, p)
  if not R.tracks or #R.tracks == 0 then return end
  local mx, my = love.mouse.getPosition()
  local wx, wy = squad.VC.mouseWorld(p, mx, my)
  if squad.VC.trackAt(wx, wy) then
    g.setFont(font(13))
    outlinedText(g, 'A track you left behind: the enemy can follow it. Click it to conceal it (a soldier must be next to it).',
      mx + 16, my - 8, 330, 'left', 0.98, 0.88, 0.57, 1)
  end
end

-- your soldiers no longer panic and run: at no morale they are pinned
function squad.VC.noPanic(native, soldier, ...)
  if session and type(soldier)=='table' and (soldier.reconAboard or soldier.reconGunner or soldier.volley) then return end
  if session and type(soldier) == 'table' and soldier.faction == 'allied'
    and num(soldier.playerControlled, 0) == 1 and num(soldier.morale, 1) <= 0
    and soldier.spec ~= 'commando' and soldier.spec ~= 'sarge' and num(soldier.dead, 0) == 0 then
    soldier.morale = 1
    soldier.pinned = 1
    local uc = rawget(_G, 'underCover')
    local covered = false
    if type(uc) == 'function' then
      local ok, v = pcall(uc, soldier)
      covered = ok and v
    end
    soldier.state = covered and 'pinCover' or 'pinned'
    soldier.targetx, soldier.targety = soldier.x, soldier.y
  end
  return native(soldier, ...)
end

end
do  -- src/field/spotting.lua
-- Mission-local visibility. Register world objects once, before the first frame.
-- Keep callbacks off serialized objects. An enemy flag can expire, credit cannot.
local Spot = {}
squad.SPOT = Spot

function Spot.reset()
  Spot.entries, Spot.order, Spot.jobs, Spot.byObject = {}, {}, {}, {}
  Spot.totals = { spots = 0, positions = 0, tracks = 0, searches = 0, intelRecovered = 0 }
end
Spot.reset()

function Spot.register(o, opts)
  if Spot.entries[o] then return o end
  opts = opts or {}
  local kind = opts.kind or o.kind
  local stat = opts.stat or ((kind == 'track' or kind == 'tracks') and 'tracks' or 'positions')
  Spot.entries[o] = { opts = opts, kind = kind, stat = stat }
  Spot.order[#Spot.order + 1] = o
  o.spotted, o.searched = false, false
  return o
end

function Spot.cancel(o)
  local j = Spot.byObject[o]
  if j then Spot.jobs[j.a], Spot.byObject[o] = nil, nil end
end

function Spot.remove(o)
  Spot.cancel(o)
  Spot.entries[o] = nil
  for i, obj in ipairs(Spot.order) do
    if obj == o then table.remove(Spot.order, i) break end
  end
end

function Spot.visible(o)
  return Spot.entries[o] ~= nil and o.spotted == true
end

local function awardFind(a, key, amount)
  if not Spot.totals[key] then return end
  Spot.totals[key] = Spot.totals[key] + amount
  if not a then return end
  a.reconFinds = a.reconFinds or {}
  a.reconFinds[key] = num(a.reconFinds[key], 0) + amount
end

-- credit from elsewhere (a villager's talk)
function Spot.award(a, key, amount) awardFind(a, key, amount) end

function Spot.reveal(o, a)
  local e = Spot.entries[o]
  if not e or o.spotted then return false end
  o.spotted = true
  if not e.opts.noStats then awardFind(a, e.stat, 1) end
  if e.opts.onReveal then e.opts.onReveal(o, a) end
  return true
end

function Spot.mark(t, a)
  if t.reconSpotted then return end
  t.reconSpotted = true
  Spot.totals.spots = Spot.totals.spots + 1
  if a then a.reconSpots = num(a.reconSpots, 0) + 1 end
end

local function spotLevel(a)
  return clamp(num(a.reconSkills and a.reconSkills.Spot, 0), 0, 5)
end

local function fieldObserver(a)
  return a.reconSkills and alive(a) and not a.reconAboard and not a.reconExtracted
    and not a.reconEvacuated and not (HELI.carried and HELI.carried[a])
    and not a.reconCarriedBy and num(a.health, 0) >= squad.MED.DOWN
end

local function spotDist(a, b)
  return (a.x - b.x)^2 + (a.y - b.y)^2
end

function Spot.range(a, night, e)
  if night and not e and not a.reconMoving and squad.PHOTO.wears(a,'scope') then night=false end
  local base = num(a.detectRange, 1000) * (1 + num(a.detectBonus, 0) / 100)
  if e and e.kind == 'trap' then base = num(a.mineDetectRange, 200)
  elseif e and e.opts.range then base = e.opts.range
  elseif num(R.tension, 0) > 0 then base = base * 5 / 6 end
  return base * (night and not (e and e.opts.fixedNightRange) and 0.5 or 1) + 100 * spotLevel(a)
end

local function spotScan(p, a, allies, night)
  local level, team = spotLevel(a), 0
  for _, b in ipairs(allies) do
    if a ~= b and fieldObserver(b) and spotDist(a, b) < (250 * squad.VC.K)^2 then team = team + 5 end
  end
  if num(a.heatStroke, 0) >= 3 then team = team - 10 end
  local random = love.math.random
  if a.reconScanTimer <= 0 then
    a.reconScanTimer = 1
    local range = Spot.range(a, night)
    local function detects(t, tracked)
      local d = spotDist(a, t)
      return d <= range^2 and (tracked or d <= (200 * squad.VC.K)^2 or random(100) <= 30 + 5 * level + team)
        and (t.reconUnit~='daccong' or random(3)==1)
        and squad.VC.sees(a.x, a.y, t.x, t.y)
    end
    for _, t in ipairs(p.deployedTroops or {}) do
      if squad.VC.isUnit(t) and not t.reconGunner and alive(t) and num(t.flagged, 0) <= 0 and detects(t, false) then
        t.flagged = 15
        Spot.mark(t, a)
      end
    end
    -- Refresh a known contact only on clear sight. A lost contact must be rolled again.
    local function vehicle(v, shilka)
      if not v or v.dead or not detects(v, num(v.seenT,0)>0) then return end
      v.seenT = 15
      if v.gunner and alive(v.gunner) then
        v.gunner.flagged=15
        Spot.mark(v.gunner,a)
      end
      if shilka and not v.spotted then
        v.spotted = true
        R.topNote(tostring(a.name or 'A Ranger') .. ": \"Tracked vehicle! It's the Shilka!\"")
      end
    end
    vehicle(R.qrf and R.qrf.btr)
    vehicle(squad.HVT.zsu, true)
  end
  if a.reconDiscoveryTimer > 0 then return end
  a.reconDiscoveryTimer = (200 - level * 10 - team) / 20
  local rain = WEATHER.kind and WEATHER.kind ~= 'Clear' and 15 or 0
  for i = #Spot.order, 1, -1 do
    local o = Spot.order[i]
    local e = Spot.entries[o]
    if e and not o.spotted then
      local d = spotDist(a, o)
      if d <= Spot.range(a, night, e)^2 and (not e.opts.cone or squad.VC.inCone(a, o.x, o.y))
        and ((not e.opts.rollAlways and d < (150 * squad.VC.K)^2)
        or ((not night or random(100) <= 30) and random(100) <= 30 + 10 * level + team - rain))
        and squad.VC.sees(a.x, a.y, o.x, o.y) then Spot.reveal(o, a) end
    end
  end
end

function Spot.search(o, a)
  if Spot.jobs[a] or Spot.byObject[o] or not Spot.visible(o) or o.searched or not fieldObserver(a) then return false end
  local opts = Spot.entries[o].opts
  if opts.requireSelected and not a.selected then return false end
  if not opts.searchable or spotDist(a, o) > num(opts.radius, 80)^2 then return false end
  if opts.startSound then playSound(opts.startSound) end
  Spot.jobs[a] = { o = o, a = a, x = a.x, y = a.y, elapsed = 0, duration = (120 - 10 * spotLevel(a)) / 20 }
  Spot.byObject[o] = Spot.jobs[a]
  return true
end

function Spot.click(p, mx, my)
  local x, y = squad.VC.mouseWorld(p, mx, my)
  local track = squad.EnemyTracks.at(x, y)
  if track then
    if track.searched then toast(track.report) return true end
    if Spot.byObject[track] then return true end
    local ranger
    for _, a in ipairs(squad.VC.alive(p)) do
      if a.selected and not Spot.jobs[a] and fieldObserver(a) and (not ranger or spotDist(a, track) < spotDist(ranger, track)) then ranger = a end
    end
    if not ranger then toast('Select a free Ranger first.')
    elseif not Spot.search(track, ranger) then toast('Move the selected Ranger closer to study this track.') end
    return true
  end
  for _, o in ipairs(Spot.order) do
    if Spot.visible(o) and not Spot.entries[o].opts.requireSelected and Spot.entries[o].opts.searchable and not o.searched
      and (o.x - x)^2 + (o.y - y)^2 <= num(Spot.entries[o].opts.clickR, 22)^2 then
      if Spot.byObject[o] then return true end
      local best, nearby
      local radius = num(Spot.entries[o].opts.radius, 80)
      for _, a in ipairs(squad.VC.alive(p)) do
        if fieldObserver(a) and spotDist(a, o) <= radius^2 then
          nearby = true
          if not Spot.jobs[a] and (not best or spotDist(a, o) < spotDist(best, o)) then best = a end
        end
      end
      if nearby and not best then toast('Nearby Rangers are already searching.') return true end
      -- nobody close enough: the click is a move order as usual
      if best and Spot.search(o, best) then return true end
    end
  end
end

function Spot.update(p, dt)
  for a, job in pairs(Spot.jobs) do
    local o = job.o
    local opts = Spot.entries[o].opts
    job.elapsed = job.elapsed + dt
    if not fieldObserver(a) or spotDist(a, job) > 4^2 or spotDist(a, o) > num(opts.radius, 80)^2 then
      Spot.cancel(o)
    elseif job.elapsed >= job.duration then
      Spot.cancel(o)
      o.searched = true
      if not opts.noStats then
        awardFind(a, 'searches', 1)
        awardFind(a, 'intelRecovered', math.max(0, math.floor(num(opts.intel, 0))))
      end
      if opts.onSearch then
        local previous = R.note
        opts.onSearch(o, a)
        -- Keep nearby completions readable when two searches finish together.
        if R.note and R.note ~= previous then
          R.note.search = true
          if previous and previous.search and previous.t > 5 and (previous.count or 1) < 4 then
            R.note.text = previous.text .. '\n' .. R.note.text
            R.note.count = (previous.count or 1) + 1
          end
        end
      end
    end
  end
  local allies = squad.VC.alive(p)
  for _, a in ipairs(allies) do
    if fieldObserver(a) then
      a.reconScanTimer = (a.reconScanTimer or love.math.random()) - dt
      a.reconDiscoveryTimer = (a.reconDiscoveryTimer or (a.reconScanTimer + dt)) - dt
      if a.reconScanTimer <= 0 or a.reconDiscoveryTimer <= 0 then
        spotScan(p, a, allies, CLOCK.dark() >= 0.5)
      end
    end
  end
end

function Spot.drawWorld()
  local g = love.graphics
  for _, o in ipairs(Spot.order) do
    local opts = Spot.entries[o].opts
    if Spot.visible(o) and opts.draw then opts.draw(o, g) end
  end
  for _, j in pairs(Spot.jobs) do
    g.setColor(1, 0.9, 0.5, 1)
    g.rectangle('fill', j.o.x - 20, j.o.y - 24, 40 * j.elapsed / j.duration, 4)
  end
end

function Spot.drawMap(g, insideGrid, mapCoords)
  for _, o in ipairs(Spot.order) do
    local opts = Spot.entries[o].opts
    if Spot.visible(o) and opts.map and insideGrid(o.x, o.y) then
      local x, y = mapCoords(o.x, o.y)
      opts.map(o, g, x, y)
    end
  end
end
end
do  -- src/field/enemy_tracks.lua
-- Ordinary Flash vcTrack objects. Keep the snapshot independent of the
-- source actor and of the team's own concealable R.tracks.
local Tracks = { limit = 50, time = 0 }
squad.EnemyTracks = Tracks

function Tracks.reset()
  for _, o in ipairs(R.enemyTracks or {}) do squad.SPOT.remove(o) end
  R.enemyTracks, Tracks.time = {}, 0
end
Tracks.reset()

local function foundTrack(o)
  o.revealedAt = Tracks.time
  playSound('reconTrackFound')
end

local function drawTrack(o, g)
  local frame = math.min(40, 2 + math.floor((Tracks.time - o.revealedAt) * 20))
  local img = rawget(_G, 'reconEnemyTrack' .. frame) or rawget(_G, 'reconEnemyTrack40')
  g.setColor(1, 1, 1, o.searched and 0.62 or 1)
  if img then
    local k = squad.VC.K
    g.draw(img, o.x, o.y, o.rot, k, k, img:getWidth()/2, img:getHeight()/2)
  else
    g.setColor(0.85, 0.69, 0.27, o.searched and 0.45 or 0.9)
    g.ellipse('line', o.x, o.y, 7, 4)
  end
  g.setColor(1, 1, 1, 1)
end

local function trackReport(o)
  local age = math.max(0, math.floor(Tracks.time - o.created))
  local text = o.unitKnown and ('Tracks left by ' .. o.unit .. '.') or 'Unidentified enemy tracks.'
  local when = o.ageKnown and string.format('%dm %02ds old.', math.floor(age/60), age%60) or 'Age unknown.'
  local size = o.sizeKnown and ('Group size ' .. o.count .. '.') or 'At least one. Possibly more.'
  o.report = text .. ' ' .. when .. ' ' .. size
end

function Tracks.identify(o,a)
  if not o.spotted and not squad.SPOT.reveal(o,a) then return end
  squad.SPOT.cancel(o)
  o.searched,o.unitKnown,o.ageKnown,o.sizeKnown=true,true,true,true
  trackReport(o)
end

local function studyTrack(o, a)
  local chance = 30 + 5 * clamp(num(a.reconSkills.Viet, 0), 0, 5)
  local rand = love.math.random
  o.unitKnown = rand(100) <= chance
  o.ageKnown = rand(100) <= chance
  o.sizeKnown = rand(100) <= chance
  trackReport(o)
  toast(o.report)
end

function Tracks.add(p, s)
  local list = R.enemyTracks
  if #list >= Tracks.limit then
    local first = 1
    while list[first] and squad.SPOT.byObject[list[first]] do first = first + 1 end
    if not list[first] then return end
    squad.SPOT.remove(table.remove(list, first))
  end
  local count = 1
  for _, other in ipairs(p.deployedTroops) do
    if other ~= s and squad.VC.isUnit(other) and alive(other)
      and (other.x-s.x)^2 + (other.y-s.y)^2 < (400*squad.VC.K)^2 then count = count+1 end
  end
  local o = { kind='track', x=s.x, y=s.y, rot=num(s.rotation, 0), created=Tracks.time,
    unit=s.trackName or 'a Local Force VC', count=count }
  list[#list+1] = squad.SPOT.register(o, {
    range=300*squad.VC.K, fixedNightRange=true, cone=true, rollAlways=true,
    searchable=true, requireSelected=true, radius=50*squad.VC.K, noStats=true,
    draw=drawTrack, onReveal=foundTrack, onSearch=studyTrack, startSound='reconTrackingAction'
  })
  return o
end

-- The original local force has experience 10. Run its movement timer
-- in simulated seconds independently of the staggered AI update rate.
function Tracks.update(p, dt)
  Tracks.time = Tracks.time + dt
  local rand = love.math.random
  for _, s in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(s) and alive(s) and s.vc then
      local v = s.vc
      if v.lastTrackX and (s.x ~= v.lastTrackX or s.y ~= v.lastTrackY) then
        v.trackDelay = (v.trackDelay or 3) - dt - num(v.trackIdle, 0)
        v.trackIdle = 0
        if v.trackDelay <= 0 then
          v.trackDelay = rand(1,100)/20
          if rand(0,49) > num(s.reconTrackExperience, 10) and rand(0,99) >= 90 then
            Tracks.add(p, s)
          end
        end
      else
        v.trackIdle = num(v.trackIdle, 0) + dt
        if v.trackIdle > 0.25 then v.trackDelay, v.trackIdle = 3, 0 end
      end
      v.lastTrackX, v.lastTrackY = s.x, s.y
    end
  end
end

function Tracks.at(x, y)
  local best, dist = nil, 16^2
  for i = #R.enemyTracks, 1, -1 do
    local o = R.enemyTracks[i]
    if squad.SPOT.visible(o) then
      local d = (o.x-x)^2 + (o.y-y)^2
      if d < dist then best, dist = o, d end
    end
  end
  return best
end

function Tracks.hud(g, p)
  if #R.enemyTracks == 0 or R.mapOpen or RADIO.open then return false end
  local mx, my = love.mouse.getPosition()
  if ZOOM.overHud(mx, my) then return false end
  local o = Tracks.at(squad.VC.mouseWorld(p, mx, my))
  if not o then return false end
  local hint = o.report or 'Enemy track. Select a nearby Ranger and click to study.'
  g.setFont(font(13))
  outlinedText(g, hint, clamp(mx+16, 4, 942), clamp(my-8, 4, 653), 330, 'left', 0.98, 0.88, 0.57, 1)
  return true
end
end
do  -- src/field/defectors.lua
-- Defectors are field-only allies. They never occupy a roster or Huey seat.
local Guides={}
squad.Guides=Guides

local function ready(a)
  return a and num(a.dead,0)==0 and num(a.health,0)>=squad.MED.DOWN
    and not a.reconAboard and not a.reconExtracted and not a.reconEvacuated
    and not a.reconCarriedBy
end

local function guideLeader()
  local first
  for _,pair in ipairs(session.refs) do
    local s=pair.field
    if ready(s) then
      if s.selected==true or s.selected==1 then return s end
      first=first or s
    end
  end
  return first
end

local function join(p,leader,radius,index)
  local a={}
  createAlliedSoldier(a)
  weaponCreator(a.weapon,'ak47')
  a.name,a.skill='Defector',radius/20
  a.playerControlled,a.npc,a.selected,a.faction=0,1,false,'allied'
  a.shortcut,a.health,a.maxHealth,a.morale,a.maxMorale=0,100,100,100,100
  local angle=index*2.4
  local dx,dy=math.cos(angle)*55,math.sin(angle)*55
  a.x,a.y=clamp(leader.x+dx,0,R.mapW),clamp(leader.y+dy,0,R.mapH)
  a.targetx,a.targety=a.x,a.y
  a.reconGuide={range=radius,dx=dx,dy=dy,x=a.x,y=a.y}
  p.deployedTroops[#p.deployedTroops+1]=a
  return a
end

local function guideCanSee(a,t)
  local d=(t.x-a.x)^2+(t.y-a.y)^2
  return d<=a.reconGuide.range^2 and squad.VC.sees(a.x,a.y,t.x,t.y)
end

local function scout(p,a)
  for _,t in ipairs(p.deployedTroops) do
    if squad.VC.isUnit(t) and alive(t) and guideCanSee(a,t) then
      t.flagged=math.max(15,num(t.flagged,0))
      squad.SPOT.mark(t)
    end
  end
  for _,trap in ipairs(R.traps or {}) do
    if not trap.spotted and guideCanSee(a,trap) then squad.SPOT.reveal(trap,a) end
  end
  for _,track in ipairs(R.enemyTracks or {}) do
    if not (track.unitKnown and track.ageKnown and track.sizeKnown) and guideCanSee(a,track) then
      squad.EnemyTracks.identify(track,a)
    end
  end
end

function Guides.update(p,dt)
  if not session or pause==1 or not (session.guides or session.scoutOrders) then return end
  session.guideCheck=num(session.guideCheck,0)-dt
  if session.guideCheck>0 then return end
  session.guideCheck=0.4
  local leader=guideLeader()
  if session.scoutOrders and leader then
    session.guides={}
    for i,radius in ipairs(session.scoutOrders) do
      session.guides[i]=join(p,leader,radius,i)
    end
    session.scoutOrders=nil
  end
  for _,a in ipairs(session.guides or {}) do
    if ready(a) then
      local guide=a.reconGuide
      if leader then
        guide.x=clamp(leader.x+guide.dx,0,R.mapW)
        guide.y=clamp(leader.y+guide.dy,0,R.mapH)
      else guide.x,guide.y=a.x,a.y end
      a.targetx,a.targety=guide.x,guide.y
      if leader and num(a.pinned,0)==0 then scout(p,a) end
    end
  end
end
end
do  -- src/world/structures.lua
-- ---------------------------------------------------------------------------
-- Structures, after the old Recon flash game's createBattlefield (recon.swf):
-- bunkers, caches, camps, a radio antenna, a crashed Huey, fighting positions, trench
-- lines, craters, graves, an old temple, a statue, ruins, mounds, woodpiles,
-- culverts and a big dud bomb; and 1 map in 5 a village (world/village).
--   Counts: each kind as the flash game, "another one while a roll of 0-99 is
--     under its chance" (10, 20 or 30), run RUNS times (the map is about six
--     times the flash map).
--   Art: the flash sprites (assets/sprites/reconStruct_*), x ART; the Mud and
--     Blood ones where they are better: trench (+ trenchProp litter), crater,
--     woodPile1. Destroyed art: the flash game's second frame where it has
--     one, else made from the sprite (reconStruct_*_dead).
--   Planned with the mission's ground (its seed: the same mission has the
--     same ones), and the trees cleared where they would be: a fire lane in
--     front of a trench line or fighting position, a clearing round a camp, a
--     village, a crashed helicopter or a crater; only the
--     footprint of a cache, a bunker or something long abandoned (temple,
--     statue, ruins), which keep the jungle all round them.
--   Cover: vanilla cover (player.groundType): a trench like the game's own
--     (76), a crater like a bomb crater (44), the rest by what it is.
--   Spotting: every one starts unspotted (squad.SPOT) and stays shown once
--     seen; then its sprite is on the ground, its letter on the M map, and a
--     Ranger standing at one can search it (a little intel).
--   Garrisons: some of the mission's own enemy force holds the posts the
--     flash game manned (the force's size does not change).
--   Explosions damage them; destroyed ones show their wreck (fuel drums and
--     the dud bomb go up).
-- ---------------------------------------------------------------------------
local ST = { ART = 18, RUNS = 4, planned = {}, live = {}, queue = {}, killed = {}, bodies = {} }
squad.STRUCT = ST

-- r: footprint radius (world px); clear: 'foot' (only the footprint), a
-- radius (clearing), or 'lane' (fighting position: clearing + fire lane);
-- cover {radius, value}; rubble: cover left when destroyed; hp: blast
-- damage it takes; garrison {chance %, min, max} (+ 0..heat/10 more as the
-- flash game); intel: what a search turns up; range: spotting distance
ST.KINDS = {
  bunker = { img = 'reconStruct_bunker', dead = 'reconStruct_bunker_dead', chance = 10, r = 80, clear = 'foot',
    cover = { 55, 80 }, rubble = 45, hp = 140, garrison = { 50, 1, 4 }, intel = 5, range = 480,
    name = 'VC bunker', abbr = 'B' },
  cache = { img = 'reconAmmoCrates', dead = 'crate1_destroyed', size = 6.4, chance = 10, r = 55, clear = 'foot',
    cover = { 40, 25 }, hp = 30, garrison = { 75, 1, 3 }, intel = 2, range = 1600, name = 'weapons cache', abbr = 'WC' },
  food = { img = 'reconStruct_food', dead = 'reconStruct_food_dead', chance = 10, r = 60, clear = 'foot',
    cover = { 40, 20 }, hp = 25, garrison = { 50, 1, 3 }, intel = 3, range = 1600, name = 'rice cache', abbr = 'RC' },
  gas = { img = 'reconFuelDrums', dead = 'barrelDebris3', size = 6.4, chance = 10, r = 65, clear = 'foot',
    cover = { 45, 20 }, hp = 20, garrison = { 75, 1, 3 }, intel = 2, range = 1600, boom = 'mineExplosion',
    name = 'fuel drum cache', abbr = 'FD' },
  -- a downed Huey (your sprite) on a black blast crater (Steam deepCrater)
  crash = { img = 'reconStruct_crash', size = 10, under = { 'deepCrater', 10, 0, -110 }, chance = 10, r = 220, clear = 320,
    -- cover in circles along the cabin (in the sprite's own frame)
    cover = { 55, 45 }, coverShape = { { 0, -130, 55 }, { 0, -45, 55 }, { 0, 40, 55 }, { 0, 125, 55 } }, garrison = { 50, 1, 3 }, intel = 4, range = 1000, name = 'crashed helicopter', abbr = 'CR' },
  camp = { img = 'reconStruct_camp', dead = 'reconStruct_camp_dead', chance = 10, r = 75, clear = 240,
    hp = 20, garrison = { 100, 1, 6 }, intel = 3, range = 1600, name = 'minor camp site', abbr = 'CP' },
  relay = { img = 'reconStruct_relay', size = 10, dead = 'reconStruct_relay_dead', chance = 10, r = 60, clear = 170,
    hp = 20, garrison = { 100, 1, 3 }, intel = 5, range = 1600, name = 'radio antenna', abbr = 'RA' },
  defpos = { img = 'reconStruct_defpos', size = 11, chance = 10, r = 110, clear = 'lane',
    cover = { 70, 60 }, garrison = { 100, 1, 6 }, intel = 3, range = 1600, name = 'fighting position', abbr = 'FP' },
  -- the dud goes off when a blast reaches it; the bomb's own crater is left
  uxo = { img = 'reconStruct_uxo', chance = 10, r = 40, clear = 'foot', hp = 1, boom = 'bombExplosion',
    gone = true, range = 800, name = 'large unexploded bomb', abbr = 'UX' },
  grave = { img = 'reconStruct_grave', chance = 10, r = 100, clear = 140, garrison = { 20, 1, 3 }, intel = 3,
    range = 1600, name = 'mass grave', abbr = 'MG' },
  pond = { img = 'reconStruct_pond', chance = 10, r = 85, clear = 150, garrison = { 50, 1, 3 }, intel = 1,
    range = 800, name = 'flooded bomb crater', abbr = 'FC' },
  junk = { img = 'reconStruct_junk', chance = 20, r = 80, clear = 'foot', intel = 2, range = 800,
    name = 'pile of junk', abbr = 'J' },
  temple = { img = 'reconStruct_temple', dead = 'reconStruct_temple_dead', chance = 10, r = 120, clear = 'foot',
    cover = { 90, 60 }, rubble = 40, hp = 250, los = 55, range = 1000, name = 'old temple', abbr = 'TM' },
  statue = { img = 'reconStruct_statue', dead = 'reconStruct_statue_dead', chance = 10, r = 115, clear = 'foot',
    cover = { 60, 40 }, rubble = 30, hp = 150, los = 40, range = 1000, name = 'old statue', abbr = 'ST' },
  ruins = { img = 'reconStruct_ruins', chance = 30, r = 160, clear = 'foot', cover = { 100, 50 }, los = 50,
    range = 1000, name = 'ruined hootch', abbr = 'RU' },
  mound = { img = 'reconStruct_mound', chance = 30, r = 120, size = 15, clear = 'foot', cover = { 70, 30 },
    range = 1000, name = 'earth mound', abbr = 'MD' },
  woodpile = { img = 'woodPile1', dead = 'reconStruct_woodPile1_dead', chance = 20, r = 70, size = 10, clear = 'foot',
    cover = { 45, 35 }, rubble = 15, hp = 30, range = 1000, name = 'woodpile', abbr = 'WP' },
  -- a log-and-earth culvert over a stream (none on a map without one)
  culvert = { img = 'reconStruct_culvert', dead = 'reconStruct_culvert_dead', chance = 10, r = 130, clear = 'foot', river = true,
    cover = { 50, 50 }, rubble = 25, hp = 90, intel = 3, range = 640, name = 'makeshift culvert', abbr = 'CV' },
  crater = { img = 'reconStruct_crater1', chance = 20, r = 110, size = 7, clear = 200, cover = { 60, 44 }, range = 1000,
    name = 'bomb crater', abbr = 'BC' },
  -- a whole village (world/village.lua): its own layout, villagers
  village = { r = 470, chance = 20, clear = 470, range = 1800, name = 'village', abbr = 'VL', village = true },
  -- (trench lines are planned on their own, see planTrenches)
  trench = { img = 'trench', r = 110, size = 10, cover = 'trench', garrison = { 100, 2, 2 }, intel = 2,
    range = 1600, name = 'trench line', abbr = 'T', nomap = true },
}
-- Three stacks under the Steam camouflage net. The outer stakes sit
-- beyond the load. Each stack and the net have their own destroyed state.
function ST.cacheParts(fuel,scale)
  local name=fuel and 'reconFuelDrums' or 'reconAmmoCrates'
  local gap=(fuel and 39 or 44)*scale
  return {
    {name,-gap,5*scale,6.4*scale,-.09,fuel and 'barrelDebris1' or 'crate2_destroyed'},
    {name,gap,-3*scale,6.4*scale,.08,fuel and 'barrelDebris5' or 'crate1_destroyed'},
    {'camNet_roof',0,11*scale,10*scale,0,'camNet_destroyed'}
  }
end
ST.KINDS.cache.extras=ST.cacheParts(false,1)
ST.KINDS.gas.extras=ST.cacheParts(true,1)

ST.ORDER = { 'crash', 'temple', 'ruins', 'statue', 'mound', 'culvert', 'defpos', 'camp', 'grave', 'crater',
  'pond', 'bunker', 'relay', 'junk', 'cache', 'food', 'gas', 'woodpile', 'uxo' }

ST.FINDS = {
  bunker = { 'Documents and a hand-drawn sketch of the trails.', 'A sleeping mat, rice and a notebook of unit names.' },
  cache = { 'Rifles in grease paper and a ledger of what went out.', 'Mortar rounds, grenades and a stores list.' },
  food = { 'Rice sacks stamped with a district mark.', 'Rice, salt and a tally of who was fed.' },
  gas = { 'Fuel drums and a delivery chit.', 'Drums of diesel and a route sketch.' },
  camp = { 'Cold ashes, hammock lines and a letter home.', 'Ponchos, cooking pots and a duty roster.' },
  relay = { 'A field radio log with call times.', 'Frequency notes and a battery sling.' },
  defpos = { 'Range cards scratched on bamboo.', 'Empty cases and a sector sketch.' },
  grave = { 'Unit insignia among the remains.', 'Fresh earth. A count, nothing more.' },
  pond = { 'Ammunition boxes sunk at the edge.' },
  junk = { 'Ration tins and a torn map sheet.', 'Spent batteries and a scrap of orders.' },
  crash = { 'The aircraft log and a map case.', 'Dog tags and a map case. No survivors.',
    'The radios are smashed. The crew are gone.' },
  culvert = { 'A dry hide inside, with a few papers.', 'Bedding and a sketch of the road.' },
  trench = { 'Firing steps and a range card.', 'Fresh spoil: dug this week.' },
}

local function rnd(a, b) return love.math.random(a, b) end

-- a search result, shown at the top of the screen for 7 s (and in the log)
function R.topNote(text)
  R.note = { text = text, t = 7 }
  log(text)
end
local function img(name) local i = rawget(_G, name) return type(i) == 'userdata' and i or nil end
local function sizeOf(def) return def.size or ST.ART end

-- The sheet cuts through the soft shadow at the texture border. Cache the
-- falloff once for both the native ground pass and the BDA markers.
function ST.prepareCraters()
  local g=love.graphics
  local shader=g.newShader([[
    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 pos) {
      vec4 p=Texel(tex,uv);
      vec2 edge=min(uv,1.0-uv);
      float fade=smoothstep(0.002,0.065,min(edge.x,edge.y));
      p.a *= mix(fade,1.0,smoothstep(0.32,0.86,p.a));
      return p*color;
    }
  ]])
  for i=1,2 do
    local name='reconStruct_crater'..i
    local source=img(name)
    if source then
      local cv=g.newCanvas(source:getDimensions())
      g.push('all')
      g.setCanvas(cv)
      g.origin()
      g.setShader(shader)
      g.setBlendMode('replace','premultiplied')
      g.setColor(1,1,1,1)
      g.draw(source)
      g.pop()
      -- Keep a normal image so resizing the game cannot clear the texture.
      local pixels=cv:newImageData()
      local shaded=g.newImage(pixels)
      pixels:release()
      cv:release()
      shaded:setFilter('linear','linear')
      rawset(_G,name,shaded)
    end
  end
  shader:release()
end

-- ---- planning (with the mission's ground) ----------------------------------
local function okAt(x, y, r)
  local W, H = R.mapW, R.mapH
  if x < r + 300 or y < r + 300 or x > W - r - 300 or y > H - r - 300 then return false end
  if JUNGLE.wet and JUNGLE.wet(x, y, r * 0.75 + 30) then return false end
  for _, o in ipairs(ST.planned) do
    local d = r + o.r + 140
    if (x - o.x) ^ 2 + (y - o.y) ^ 2 < d * d then return false end
  end
  return true
end

-- trees (trunks), ferns and rocks within rad of (x, y) go
local function clearAt(x, y, rad, keepTrees)
  local near = JUNGLE.jquery({ JUNGLE.vgrid, JUNGLE.ggrid }, { { x - rad - 80, y - rad - 80, x + rad + 80, y + rad + 80 } }, {})
  for _, o in ipairs(near) do
    if not o.dead and (o.kind == 'fern' or o.kind == 'rock' or (o.kind == 'tree' and not keepTrees)) then
      local reach = rad + (o.kind == 'tree' and num(o.r, 6) or num(o.vis, 20) * 0.5)
      if (o.x - x) ^ 2 + (o.y - y) ^ 2 < reach * reach then
        o.dead = true
        ST.killed[#ST.killed + 1] = o
      end
    end
  end
end

ST.clearObjective = clearAt
local function clearLane(x, y, ux, uy, len, half)
  for d = 0, len, 90 do clearAt(x + ux * d, y + uy * d, half) end
end

local function add(kind, x, y, rot, extra)
  local def = ST.KINDS[kind]
  local o = { kind = kind, x = x, y = y, rot = rot, r = def.r }
  for k, v in pairs(extra or {}) do o[k] = v end
  ST.planned[#ST.planned + 1] = o
  if def.clear == 'foot' then clearAt(x, y, def.r * 0.7)
  elseif def.clear == 'lane' then
    clearAt(x, y, def.r + 90)
    local a = love.math.random() * math.pi * 2
    o.fx, o.fy = math.cos(a), math.sin(a)
    clearLane(x, y, o.fx, o.fy, 750, 170)
  elseif type(def.clear) == 'number' then clearAt(x, y, def.clear) end
  if def.village then squad.VILLAGE.layout(o) end
  if def.los then
    o.blocker = { x = x, y = y, r = def.los, r2 = def.los * def.los, kind = 'wall' }
    JUNGLE.jinsert(JUNGLE.grid, JUNGLE.CELL, o.blocker, def.los)
  end
  return o
end

local function place(r)
  for _ = 1, 40 do
    local x, y = rnd(300, R.mapW - 300), rnd(300, R.mapH - 300)
    if okAt(x, y, r) then return x, y end
  end
end

-- a point on a river, away from the road and the rest; the angle runs with
-- the water
local function placeOnRiver(r)
  local rivers = R.rivers or {}
  if #rivers == 0 then return end
  for _ = 1, 40 do
    local rv = rivers[rnd(1, #rivers)]
    local pts = rv.pts
    if #pts > 8 then
      local i = rnd(4, #pts - 4)
      local x, y = pts[i][1], pts[i][2]
      local a = math.atan2(pts[i + 1][2] - y, pts[i + 1][1] - x)
      local ok = x > r + 300 and y > r + 300 and x < R.mapW - r - 300 and y < R.mapH - r - 300
      if ok and R.road then
        for _, q in ipairs(R.road.pts) do
          if (q[1] - x) ^ 2 + (q[2] - y) ^ 2 < 700 * 700 then ok = false break end
        end
      end
      if ok then
        for _, o in ipairs(ST.planned) do
          local d = r + o.r + 140
          if (x - o.x) ^ 2 + (y - o.y) ^ 2 < d * d then ok = false break end
        end
      end
      if ok then return x, y, a end
    end
  end
end

-- a trench line: 2 to 5 trenches end to end (a little zig-zag), facing one
-- way, the fire lane in front cleared
local function planTrenches(heat)
  local n = 2 + rnd(0, math.min(3, math.floor(heat / 25)))
  local horiz = love.math.random() < 0.5
  local seg = 250
  local half = n * seg / 2 + 150
  local x, y = place(half)
  if not x then return end
  local ax, ay = horiz and 1 or 0, horiz and 0 or 1           -- along the line
  local face = love.math.random() < 0.5 and 1 or -1
  local fx, fy = ay * face, ax * face                          -- across it, the way it faces
  for i = 1, n do
    local t = (i - (n + 1) / 2) * seg
    local zig = (i % 2 == 0) and 22 or -22
    local tx, ty = x + ax * t + fx * zig, y + ay * t + fy * zig
    local o = add('trench', tx, ty, horiz and math.pi / 2 or 0, { fx = fx, fy = fy, horiz = horiz })
    o.r = 110
    clearAt(tx, ty, 150)
    clearLane(tx + fx * 120, ty + fy * 120, fx, fy, 800, 170)
  end
  -- one entry for the whole line in the spacing checks
  ST.planned[#ST.planned + 1] = { kind = 'spacer', x = x, y = y, r = half }
end

-- the last mission's clearings grow back, its blockers go
local function undo()
  for _, o in ipairs(ST.killed or {}) do o.dead = nil end
  ST.killed = {}
  for _, o in ipairs(ST.planned) do
    if o.blocker then o.blocker.dead = true end
    for _, pt in ipairs(o.parts or {}) do if pt.blocker then pt.blocker.dead = true end end
  end
  JUNGLE.lastWin = nil
end

-- with the mission's ground (JUNGLE.ensurePlan, seeded). required: kinds a
-- mission asks for, each placed once whatever the rolls ({ 'cache', ... })
function ST.plan(heat, required)
  undo()
  ST.planned = {}
  if not JUNGLE.active then return 0 end
  heat = clamp(num(heat, 0), 0, 100)
  for _, kind in ipairs(required or {}) do
    local def = ST.KINDS[kind]
    if def then
      local x, y, a
      if def.river then x, y, a = placeOnRiver(def.r) else x, y = place(def.r) end
      if x then add(kind, x, y, a or love.math.random() * math.pi * 2) end
    end
  end
  -- a village, 1 map in 5 (first, it needs the most room)
  if love.math.random(0, 99) < ST.KINDS.village.chance then
    local x, y = place(ST.KINDS.village.r + 60)
    if x then add('village', x, y, 0) end
  end
  for _ = 1, ST.RUNS do
    while love.math.random(0, 99) < 10 do planTrenches(heat) end
  end
  for _, kind in ipairs(ST.ORDER) do
    local def = ST.KINDS[kind]
    for _ = 1, ST.RUNS do
      while love.math.random(0, 99) < def.chance do
        if def.river then
          local x, y, a = placeOnRiver(def.r)
          if x then add(kind, x, y, a) end
        else
          local x, y = place(def.r)
          if x then add(kind, x, y, love.math.random() * math.pi * 2) end
        end
      end
    end
  end
  -- drop the spacers
  local list = {}
  for _, o in ipairs(ST.planned) do if o.kind ~= 'spacer' then list[#list + 1] = o end end
  ST.planned = list
  if JUNGLE.rebuildMapPoints then JUNGLE.rebuildMapPoints() end
  log(string.format('Structures planned: %d.', #list))
  return #list
end


-- ---- in the field -----------------------------------------------------------
local function filterOut(list, flag)
  if type(list) ~= 'table' then return end
  for i = #list, 1, -1 do
    if type(list[i]) == 'table' and list[i][flag] then table.remove(list, i) end
  end
end

local function coverEntry(p, s, def)
  if not def.cover then return end
  local e = { name = 'dirt', incline = 0, offSet = 0, noisy = 'yes', noiseRange = 300, slowy = 'no', parts = 'no',
    smoke = 'no', water = 'no', midpoint = 0, cheeseID = s.cheeseID, reconStruct = true }
  if def.coverRect then
    local w,h=def.coverRect[1],def.coverRect[2]
    if not s.horiz then w,h=h,w end
    e.x,e.y,e.width,e.length=s.x-w/2,s.y-h/2,w,h
    e.radius,e.cover=0,def.cover[2]
  elseif def.cover == 'trench' then
    -- as the game's own trench: a 40 x 200 box along it, cover 76
    e.radius, e.cover = 0, 76
    if s.horiz then e.x, e.y, e.width, e.length = s.x - 100, s.y - 20, 200, 40
    else e.x, e.y, e.width, e.length = s.x - 20, s.y - 100, 40, 200 end
  elseif def.coverShape then
    -- several circles, turned with the sprite
    local c, sn = math.cos(s.rot or 0), math.sin(s.rot or 0)
    local first
    for _, q in ipairs(def.coverShape) do
      local ce = {}
      for k, v in pairs(e) do ce[k] = v end
      ce.x, ce.y = s.x + q[1] * c - q[2] * sn, s.y + q[1] * sn + q[2] * c
      ce.radius, ce.width, ce.length, ce.cover = q[3], 0, 0, def.cover[2]
      p.groundType[#p.groundType + 1] = ce
      first = first or ce
    end
    return first
  else
    e.x, e.y, e.radius, e.width, e.length, e.cover = s.x, s.y, def.cover[1], 0, 0, def.cover[2]
  end
  p.groundType[#p.groundType + 1] = e
  return e
end

local function decoName(s)
  local def = s.def
  if s.destroyed then return def.dead or def.img end
  return s.craterArt or def.img
end

-- put a revealed structure's sprites on the ground
local function show(p, s)
  local def = s.def
  if def.village then squad.VILLAGE.show(p, s) return end
  if def.roof and not s.destroyed then
    local i = img(def.img)
    if i then
      pcall(function() i:setFilter('linear', 'linear') end)
      JUNGLE.addRoof(s, i, sizeOf(def)/10, def.r)
    end
  elseif not (s.destroyed and def.gone) then
    if def.under then
      -- (centred on the burnt engine deck, ox/oy in the sprite's own frame)
      local ox, oy = def.under[3] or 0, def.under[4] or 0
      local c, sn = math.cos(s.rot), math.sin(s.rot)
      p.deco[#p.deco + 1] = { name = def.under[1], x = s.x + ox * c - oy * sn, y = s.y + ox * sn + oy * c,
        size = def.under[2], rotation = s.rot, imunity = 1, reconStruct = true }
    end
    local name = decoName(s)
    local i = img(name)
    if i and name:match('^reconStruct_') then pcall(function() i:setFilter('linear', 'linear') end) end
    if s.deco then s.deco.name=name
    else
      s.deco = { name = name, x = s.x, y = s.y, size = sizeOf(def),
        rotation = s.rot, imunity = 1, cheeseID = s.cheeseID, reconStruct = true }
      p.deco[#p.deco + 1] = s.deco
    end
  end
  if s.kind == 'trench' then
    for _ = 1, 3 do
      p.deco[#p.deco + 1] = { name = 'trenchProp' .. rnd(1, 27), x = s.x + rnd(-90, 90), y = s.y + rnd(-90, 90),
        size = 8, rotation = love.math.random() * math.pi * 2, imunity = 1, reconStruct = true }
    end
  end
  -- extra parts (HVT sites): { img, dx, dy, size, rot, dead } in the site's own frame
  if def.extras then
    local c, sn = math.cos(s.rot or 0), math.sin(s.rot or 0)
    s.extraDecos = s.extraDecos or {}
    for k, e in ipairs(def.extras) do
      local name = (s.destroyed and e[6]) or e[1]
      if name then
        local d = s.extraDecos[k]
        if d then d.name = name
        else
          d = { name = name, x = s.x + e[2] * c - e[3] * sn, y = s.y + e[2] * sn + e[3] * c, size = e[4],
            rotation = (s.rot or 0) + (e[5] or 0), imunity = 1, reconStruct = true }
          s.extraDecos[k] = d
          p.deco[#p.deco + 1] = d
        end
      end
    end
  end
end

-- A compound is one discoverable objective. Reveal its pieces in Flash depth order.
function ST.showGroup(p,parts)
  for _,s in ipairs(parts) do
    if not s.spotted then
      s.spotted=true
      show(p,s)
    end
  end
end

function ST.reveal(s, a)
  local p = currentPlayer()
  if p then pcall(show, p, s) end
  playSound('reconTrackFound')
  if type(floatyText) == 'function' then pcall(floatyText, s, (s.def.name:gsub('^%l', string.upper))) end
end

function ST.searched(s, a)
  local list = ST.FINDS[s.kind] or { 'Nothing of use.' }
  R.topNote(string.format('%s searched the %s. %s', tostring(a and a.name or 'A Ranger'), s.def.name, list[rnd(1, #list)]))
end

-- the mission's structures (planned with its ground), before the enemy
function ST.spawn(p, lzx, lzy)
  for _, s in ipairs(ST.live) do if s.canopy then s.canopy.dead = true end end
  squad.VILLAGE.reset()
  ST.live, ST.queue, ST.bodies = {}, {}, {}
  p.deco = p.deco or {}
  p.groundType = p.groundType or {}
  filterOut(p.deco, 'reconStruct')
  filterOut(p.groundType, 'reconStruct')
  for _, o in ipairs(ST.planned) do
    if o.blocker then o.blocker.dead = nil end
    local def = ST.KINDS[o.kind]
    local s = { kind = o.kind, def = def, x = o.x, y = o.y, rot = o.rot, r = o.r, horiz = o.horiz,
      fx = o.fx, fy = o.fy, hp = def.hp, blocker = o.blocker, cheeseID = rnd(1, 2147483646), structure = true,
      planned = o }
    if o.kind=='crater' then s.craterArt='reconStruct_crater'..(1+math.floor(s.rot/math.pi)%2) end
    s.cover = coverEntry(p, s, def)
    if def.village then squad.VILLAGE.spawn(p, s) end
    ST.live[#ST.live + 1] = s
    squad.SPOT.register(s, { kind = 'structure', stat = 'positions', range = def.range or 1000,
      searchable = num(def.intel, 0) > 0, intel = def.intel, radius = math.max(60, s.r * 0.7),
      clickR = math.max(24, s.r * 0.35), onReveal = ST.reveal, onSearch = ST.searched,
      startSound = 'reconTrackingAction' })
  end
  log(string.format('Structures placed: %d.', #ST.live))
end

-- a one-off site (field/hvt: HVT clues and targets): def as ST.KINDS, plus
-- onSearch (else ST.searched), onDestroy, extras, clearR; starts unspotted
function ST.addSite(p, def, x, y, rot)
  p.deco = p.deco or {}
  p.groundType = p.groundType or {}
  local s = { kind = def.kind or 'site', def = def, x = x, y = y, rot = rot or 0, r = def.r, hp = def.hp,
    cheeseID = rnd(1, 2147483646), structure = true, horiz = def.horiz }
  s.cover = coverEntry(p, s, def)
  ST.live[#ST.live + 1] = s
  if def.grouped then return s end
  squad.SPOT.register(s, { kind = 'structure', stat = 'positions', range = def.range or 1000,
    searchable = num(def.intel, 0) > 0, intel = def.intel, radius = math.max(60, s.r * 0.7),
    clickR = math.max(24, s.r * 0.35), onReveal = ST.reveal, onSearch = def.onSearch or ST.searched,
    startSound = 'reconTrackingAction' })
  if def.clearR then
    clearAt(x, y, def.clearR)
    JUNGLE.lastWin = nil
    if JUNGLE.rebuildMapPoints then JUNGLE.rebuildMapPoints() end
  end
  return s
end

-- a Huey that has just come down (field/heli_crash): the crash structure,
-- spotted at once, with the trees round it flattened
function ST.addWreck(p, x, y, rot)
  local def = ST.KINDS.crash
  p.deco = p.deco or {}
  p.groundType = p.groundType or {}
  local s = { kind = 'crash', def = def, x = x, y = y, rot = rot, r = def.r, cheeseID = rnd(1, 2147483646),
    structure = true, wreck = true }
  s.cover = coverEntry(p, s, def)
  ST.live[#ST.live + 1] = s
  squad.SPOT.register(s, { kind = 'structure', stat = 'positions', range = def.range,
    searchable = true, intel = def.intel, radius = math.max(60, s.r * 0.7), clickR = math.max(24, s.r * 0.35),
    onSearch = ST.searched, startSound = 'reconTrackingAction' })
  s.spotted = true
  clearAt(x, y, 200)
  JUNGLE.lastWin = nil
  show(p, s)
  return s
end

-- the posts the flash game manned, taken out of the mission's own force
-- (at most 60 % of it), wherever they are
function ST.garrisons(total, lzx, lzy, heat)
  local out, budget = {}, math.floor(num(total, 0) * 0.6)
  local order = {}
  for _, s in ipairs(ST.live) do order[#order + 1] = s end
  for i = #order, 2, -1 do local j = rnd(1, i) order[i], order[j] = order[j], order[i] end
  for _, s in ipairs(order) do
    local gsn = s.def.garrison
    if gsn and budget > 0 and rnd(0, 99) < gsn[1] then
      local n = rnd(gsn[2], gsn[3])
      if gsn[3] > 2 then n = n + rnd(0, math.floor(num(heat, 0) / 10)) end
      n = math.min(n, budget)
      if n > 0 then
        budget = budget - n
        out[#out + 1] = { x = s.x, y = s.y, n = n, spread = s.kind == 'trench' and 40 or math.max(60, s.r) }
      end
    end
  end
  return out
end

-- ---- damage -----------------------------------------------------------------
local function cacheDebris(p,s)
  if not (p.particles and type(addParticle)=='function') then return end
  local fuel=s.def.img=='reconFuelDrums'
  local function scatter(kind,count)
    for i=1,count do
      local t={}
      local origin=i%3==0 and s or s.extraDecos and s.extraDecos[i%3] or s
      addParticle(t,kind,origin.x+rnd(-12,12),origin.y+rnd(-30,30),math.rad(rnd(1,360)))
      p.particles[#p.particles+1]=t
    end
  end
  if fuel then scatter('barrelDebris',20) end
  scatter('smallPlank',fuel and 6 or 18)
  scatter('plant_debris',12)
end

local function destroy(p, s)
  if s.destroyed then return end
  s.destroyed = true
  if R.mission and squad.PHOTO.asset(s) then R.mission.assets=num(R.mission.assets,0)+1 end
  local def = s.def
  if s.cover then s.cover.cover = num(def.rubble, 0) end
  if s.blocker then s.blocker.dead = true end
  if def.onDestroy then pcall(def.onDestroy, p, s) end
  if def.boom then ST.queue[#ST.queue + 1] = { tag = def.boom, x = s.x, y = s.y, t = def.gone and 0 or 0.15 } end
  if def.img=='reconFuelDrums' or def.img=='reconAmmoCrates' then cacheDebris(p,s) end
  -- what is on the ground now (if it has been seen)
  if s.spotted then
    if s.canopy then s.canopy.dead = true s.canopy = nil JUNGLE.lastWin = nil end
    if s.deco and def.gone then
      for i = #p.deco, 1, -1 do if p.deco[i] == s.deco then table.remove(p.deco, i) end end
      s.deco = nil
    elseif s.deco then
      s.deco.name = decoName(s)
      if def.extras then show(p, s) end
    else
      show(p, s)
    end
  end
end

function ST.blast(p, x, y)
  if type(p) ~= 'table' then return end
  local e = p.explosions and p.explosions[#p.explosions]
  if type(e) ~= 'table' or e.x ~= x or e.y ~= y then return end
  local reach = math.max(num(e.blastRadius, 0), num(e.demoRadius, 0), num(e.atRadius, 0))
  if R.qrf and R.qrf.btr then squad.BTR.blast(p,e) end
  if reach < 20 then return end
  local dmg = num(e.blastDamage, 0) + num(e.atDamage, 0) * 0.5
  squad.OPS.blast(x,y,reach,dmg)
  pcall(squad.HVT.blast, p, x, y, reach, e)
  pcall(squad.VILLAGE.blast, p, x, y, reach, dmg, num(e.blastRadius, 0))
  for _, s in ipairs(ST.live) do
    if s.hp and not s.destroyed then
      local d = reach + s.r * 0.6
      if (s.x - x) ^ 2 + (s.y - y) ^ 2 < d * d then
        s.hp = s.hp - dmg
        if s.hp <= 0 then destroy(p, s) end
      end
    end
  end
end

function ST.update(p, dt)
  for i = #ST.queue, 1, -1 do
    local q = ST.queue[i]
    q.t = q.t - dt
    if q.t <= 0 then
      table.remove(ST.queue, i)
      local boom = rawget(_G, 'createExplosion')
      if type(boom) == 'function' then pcall(boom, q.tag, q.x, q.y) end
    end
  end
end

-- ---- map and hover ----------------------------------------------------------
function ST.mapList()
  local out = {}
  for _, s in ipairs(ST.live) do
    if s.spotted and not s.def.nomap then
      local full = s.def.name:gsub('^%l', string.upper)
      out[#out + 1] = { x = s.x, y = s.y, abbr = s.def.abbr, full = full .. (s.destroyed and ' (destroyed)' or '') }
    end
  end
  return out
end

function ST.at(x, y)
  local best, bd
  for _, s in ipairs(ST.live) do
    if s.spotted and not s.def.village then
      local d = (s.x - x) ^ 2 + (s.y - y) ^ 2
      local lim = math.max(40, s.r * 0.6)
      if d < lim * lim and (not bd or d < bd) then best, bd = s, d end
    end
  end
  for _, b in ipairs(ST.bodies) do
    local d = (b.x - x) ^ 2 + (b.y - y) ^ 2
    if b.spotted and d < 26 * 26 and (not bd or d < bd) then best, bd = b, d end
  end
  return best
end

function ST.hud(g, p)
  if R.mapOpen or RADIO.open then return false end
  local mx, my = love.mouse.getPosition()
  if ZOOM.overHud(mx, my) then return false end
  local okV, overV = pcall(squad.VILLAGE.hud, g, p, mx, my)
  if okV and overV then return true end
  local s = ST.at(squad.VC.mouseWorld(p, mx, my))
  if not s then return false end
  local text = s.def.name:gsub('^%l', string.upper)
  if s.destroyed then text = text .. ' (destroyed)'
  elseif squad.SPOT.byObject[s] then text = text .. ': searching...'
  elseif s.searched then text = text .. ' (searched)'
  elseif s.body or num(s.def.intel, 0) > 0 then text = text .. '. Click it with a Ranger next to it to search.' end
  g.setFont(font(13))
  outlinedText(g, text, clamp(mx + 16, 4, 942), clamp(my - 8, 4, 653), 330, 'left', 0.98, 0.88, 0.57, 1)
  return true
end

-- ---- VC bodies ------------------------------------------------------------------
-- every dead VC can be searched (click him with a Ranger next to him). The
-- chance he carries something goes up with his tier: Local Force 20 %,
-- Regional 35, Main Force 50, NVA and Counter-LURP 65, Sniper 50; a
-- Commander always has papers.
ST.BODY_CHANCE = { [1] = 20, [2] = 35, [3] = 50, [4] = 65 }
ST.BODY_FINDS = {
  'a notebook of names and dates', 'a letter with a unit number on it', 'a hand-drawn trail map',
  'a ration card and orders', 'a pay book and a few photographs', 'a strip of signal codes',
}
ST.BODY_COMMANDER = { 'a map case with marked positions and orders', 'a satchel of orders and a unit roster',
  'a code book and a marked map' }
ST.BODY_NOTHING = { 'Nothing on him.', 'Only rice and a few rounds.', 'Nothing useful: a canteen and a spoon.',
  'Empty pockets.' }

local function bodySearched(b, a)
  -- the enemy intel file (ui/intel): bodies searched, by unit
  local prof = session and session.profile
  if prof and b.unit then
    prof.reconEnemyIntel = prof.reconEnemyIntel or {}
    prof.reconEnemyIntel[b.unit] = num(prof.reconEnemyIntel[b.unit], 0) + 1
    prof.reconIntelWeapons = prof.reconIntelWeapons or {}
    if b.weaponTag then prof.reconIntelWeapons[b.unit] = b.weaponTag end
  end
  local who = tostring(a and a.name or 'A Ranger')
  if num(b.intel, 0) > 0 then
    local list = b.commander and ST.BODY_COMMANDER or ST.BODY_FINDS
    R.topNote(string.format('%s searched the %s: %s. (+%d intel)', who, b.def.name, list[rnd(1, #list)], b.intel))
  else
    R.topNote(string.format('%s searched the %s. %s', who, b.def.name, ST.BODY_NOTHING[rnd(1, #ST.BODY_NOTHING)]))
  end
end

function ST.addBody(p, s, hiddenRotation)
  local u = squad.VC.byTag and squad.VC.byTag[s.tag]
  if not u or type(s.x) ~= 'number' then return end
  local commander = u.id == 'commander'
  local chance = commander and 100 or (u.id == 'sniper' and 50 or ST.BODY_CHANCE[clamp(num(u.rank, 1), 1, 4)])
  local intel = 0
  if rnd(1, 100) <= chance then intel = commander and 5 or clamp(num(u.rank, 1), 1, 4) end
  local b = { x = s.x, y = s.y, body = true, commander = commander, intel = intel, unit = u.id,
    weaponTag = type(s.weapon)=='table' and s.weapon.tag or nil,
    def = { name = 'dead ' .. u.name } }
  squad.SPOT.register(b, { kind = 'body', stat = 'positions', noStats = false, searchable = true, intel = intel,
    radius = 70, clickR = 24, onSearch = bodySearched, startSound = 'reconTrackingAction',
    onReveal = hiddenRotation and function()
      p.deco[#p.deco+1]={name=s.tag..'_dead',x=b.x,y=b.y,rotation=hiddenRotation,size=5.1,imunity=1}
    end })
  b.spotted = not hiddenRotation -- ordinary casualties were seen falling
  ST.bodies[#ST.bodies + 1] = b
end

-- ---- for the bird dog ----------------------------------------------------------
-- a structure not yet seen nor reported, picked at random
function ST.unreported()
  local list = {}
  for _, s in ipairs(ST.live) do
    if not s.def.grouped and not s.spotted and not s.birdDog and not (s.destroyed and s.def.gone) then list[#list + 1] = s end
  end
  if #list == 0 then return nil end
  return list[rnd(1, #list)]
end
end
do  -- src/world/village.lua
-- ---------------------------------------------------------------------------
-- Village (1 map in 5): a clearing of hootches round a well, with the
-- village's things (hay, baskets, pots, a cart, log piles, a chicken pen)
-- and 4-5 villagers in three outfits who wander about it and never leave it. Laid out like the village
-- mock-up: six thatched roofs, construction timbers, a stone path (3556), log piles (2817, 2804), a mat (3110), a
-- bamboo gate (2975); Steam well, hay, baskets, pots, cart, fences,
-- chickens, mud and dirt.
-- It is one of the map's structures (squad.STRUCT, kind 'village'): it
-- starts unspotted and everything in it shows once a Ranger sees it.
-- Hootch roofs are drawn over the soldiers like the jungle canopy (see-
-- through near your men), block line of sight, give a little cover and can
-- be blown down. Click a villager with a Ranger next to him to ask him
-- about the VC: 25 % + 15 % a level of Viet. A villager talks once: some
-- intel, where a structure is, where a group of VC is, or (flash) the booby
-- traps round the village (spotted).
-- ---------------------------------------------------------------------------
local VIL = { R = 470, SCALE = .5, list = {} }
squad.VILLAGE = VIL

local function rnd(a, b) return love.math.random(a, b) end
local function frand(a, b) return a + love.math.random() * (b - a) end
local function img(name) local i = rawget(_G, name) return type(i) == 'userdata' and i or nil end

-- ---- layout (when the structures are planned) ----------------------------------
-- parts: { img, x, y, size, rot, roof, cover = {r, v}, los, hp, dead }
function VIL.layout(o)
  local cx, cy = o.x, o.y
  local parts, taken = {}, {}
  local function free(x, y, r)
    for _, t in ipairs(taken) do
      if (x - t[1]) ^ 2 + (y - t[2]) ^ 2 < (r + t[3]) ^ 2 then return false end
    end
    return true
  end
  local function part(t)
    parts[#parts + 1] = t
    if t.r then taken[#taken + 1] = { t.x, t.y, t.r } end
    return t
  end
  local function spot(r, d0, d1)
    for _ = 1, 30 do
      local a, d = love.math.random() * math.pi * 2, frand(d0, d1)
      local x, y = cx + math.cos(a) * d, cy + math.sin(a) * d
      if free(x, y, r) then return x, y, a end
    end
  end
  -- ground first: mud and dirt
  for _ = 1, 5 do
    part({ img = 'mudSpot' .. rnd(1, 3), x = cx + rnd(-170, 170), y = cy + rnd(-170, 170), size = frand(22, 32),
      rot = love.math.random() * math.pi * 2 })
  end
  for _ = 1, 45 do
    local a, d = love.math.random() * math.pi * 2, frand(0, 360)
    part({ img = 'dirt' .. rnd(1, 3), x = cx + math.cos(a) * d, y = cy + math.sin(a) * d, size = 20,
      rot = love.math.random() * math.pi * 2 })
  end
  -- the well, with the stone path to it
  local wa = love.math.random() * math.pi * 2
  local wx, wy = cx + rnd(-50, 50), cy + rnd(-50, 50)
  part({ img = 'reconVil_path', x = wx + math.cos(wa) * 85, y = wy + math.sin(wa) * 85, size = 10,
    rot = wa + math.pi / 2, r = 45 })
  part({ img = 'well', x = wx, y = wy, size = 5.5, rot = 0, r = 75, cover = { 40, 40 }, hp = 60,
    dead = 'wellDestroyed' })
  -- the hootches, round the well, doors in
  local n = rnd(3, 5)
  local a0 = love.math.random() * math.pi * 2
  -- Use the existing layout seed to vary roofs without changing prop or troop rolls.
  local styles={1,2,5,3,4,6}
  local first=math.floor(a0*#styles/(2*math.pi))
  local function building(t,i)
    local variant=styles[1+(first+i-1)%#styles]
    t.img='reconVil_hut'..variant
    t.roof=true
    t.awning=variant%2==0
    part({img='smallHouse_floor',x=t.x,y=t.y,size=t.size,rot=t.rot})
    return part(t)
  end
  for i = 1, n do
    local a = a0 + (i - 1) * math.pi * 2 / n + frand(-0.25, 0.25)
    local d = frand(235, 300)
    local x, y = cx + math.cos(a) * d, cy + math.sin(a) * d
    building({ x = x, y = y, size = 5, rot = a + math.pi / 2 + frand(-0.2, 0.2), r = 95,
      cover = { 80, 20 }, los = 55, hp = 40, dead = 'reconVil_roof_dead', name = 'hootch' }, i)
  end
  -- a hootch going up, a cellar roof
  if rnd(1, 2) == 1 then
    local x, y, a = spot(80, 230, 330)
    if x then
      part({img='smallHouse_floor',x=x,y=y,size=4.4,rot=a})
      part({img='reconVil_hut7',x=x,y=y,size=4.4,rot=a,r=80,cover={60,25}})
    end
  end
  if rnd(1, 2) == 1 then
    local x, y, a = spot(70, 300, 380)
    if x then building({ x = x, y = y, size = 3.6, rot = a, r = 70, cover = { 55, 45 } }, n+1) end
  end
  -- a chicken pen
  do
    local x, y = spot(75, 330, 400)
    if x then
      taken[#taken + 1] = { x, y, 75 }
      part({ img = 'fence2', x = x - 50, y = y, size = 10, rot = 0 })
      part({ img = 'fence2', x = x + 50, y = y, size = 10, rot = 0 })
      part({ img = 'fence2', x = x, y = y - 50, size = 10, rot = math.pi / 2 })
      part({ img = 'reconVil_gate', x = x, y = y + 50, size = 5, rot = 0 })
      for _ = 1, rnd(2, 4) do
        part({ img = 'chicken_idle', x = x + rnd(-32, 32), y = y + rnd(-32, 32), size = 8,
          rot = love.math.random() * math.pi * 2 })
      end
    end
  end
  -- the village's things
  local things = {
    { 'hayStack', 10, 50, { 30, 20 } }, { 'hayStack', 10, 50 }, { 'hayBale', 10, 25 }, { 'hayBale', 10, 25 },
    { 'reconVil_basket', 6, 20 }, { 'reconVil_basket2', 5, 22 }, { 'pot', 8, 16 }, { 'potatoPot1_post', 8, 16 },
    { 'cart', 10, 50, { 35, 25 } }, { 'reconVil_logs1', 6, 85, { 50, 30 } }, { 'reconVil_logs2', 7, 50, { 35, 30 } },
    { 'reconVil_mat', 10, 30 },
  }
  for _, t in ipairs(things) do
    if rnd(1, 100) <= 80 then
      local x, y = spot(t[3], 110, 370)
      if x then
        part({ img = t[1], x = x, y = y, size = t[2], rot = love.math.random() * math.pi * 2, r = t[3], cover = t[4] })
      end
    end
  end
  -- Huts screen troops behind them. Occupants retain the separate cover bonus.
  for _, p in ipairs(parts) do
    if p.los then
      p.blocker = { x = p.x, y = p.y, r = p.los, r2 = p.los * p.los, kind = 'hut' }
      JUNGLE.jinsert(JUNGLE.grid, JUNGLE.CELL, p.blocker, p.los)
    end
  end
  o.parts = parts
end

-- ---- in the field ------------------------------------------------------------
local outfits={'reconCiv1_', 'reconCiv2_', 'reconCiv3_'}
local stride={'idle','walk1','idle','walk2'}
function VIL.frame(m)
  local pose='idle'
  if m.dead then pose='dead'
  elseif m.talk then pose='talk'
  elseif m.tx and m.wait<=0 then pose=stride[1+math.floor(m.bob*6)%4] end
  return m.outfit..pose
end

function VIL.spawn(p, s)
  local v = { s = s, people = {}, parts = s.planned.parts }
  s.village = v
  VIL.list[#VIL.list + 1] = v
  for _, pt in ipairs(v.parts) do
    pt.destroyed, pt.hpLeft = nil, pt.hp
    if pt.blocker then pt.blocker.dead = nil end
    if pt.cover then
      pt.gt = { name = 'dirt', incline = 0, offSet = 0, noisy = 'yes', noiseRange = 300, slowy = 'no', parts = 'no',
        smoke = 'no', water = 'no', midpoint = 0, x = pt.x, y = pt.y, radius = pt.cover[1], width = 0, length = 0,
        cover = pt.cover[2], reconStruct = true }
      p.groundType[#p.groundType + 1] = pt.gt
    end
  end
  for i = 1, rnd(4, 5) do
    local a, d = love.math.random() * math.pi * 2, frand(0, 250)
    v.people[i] = { x = s.x + math.cos(a) * d, y = s.y + math.sin(a) * d, rot = love.math.random() * math.pi * 2,
      outfit = outfits[rnd(1, #outfits)], wait = frand(0, 5), speed = frand(20, 32), bob = love.math.random() * 6 }
  end
end

local function partImage(pt)
  local name = pt.destroyed and pt.dead or pt.img
  local i = img(name)
  if i and (name:match('^reconVil') or name:match('^reconVillager')) then pcall(function() i:setFilter('linear', 'linear') end) end
  return i, name
end

local function showPart(p, pt)
  if pt.roof and not pt.destroyed then
    local i = partImage(pt)
    if not i then return end
    JUNGLE.addRoof(pt, i, pt.size/10, pt.r)
    pt.canopy.villageRoof=true
    pt.canopy.awning=pt.awning
  else
    local _, name = partImage(pt)
    pt.deco = { name = name, x = pt.x, y = pt.y, size = pt.destroyed and pt.roof and 12 or pt.size, rotation = pt.rot, imunity = 1, reconStruct = true }
    p.deco[#p.deco + 1] = pt.deco
  end
end

-- the structure has been spotted: the whole village shows
function VIL.show(p, s)
  local v = s.village
  if not v or v.shown then return end
  v.shown = true
  for _, pt in ipairs(v.parts) do showPart(p, pt) end
end

-- drop the last session's canopy roofs
function VIL.reset()
  for _, v in ipairs(VIL.list) do
    for _, pt in ipairs(v.parts or {}) do
      if pt.canopy then pt.canopy.dead = true pt.canopy = nil end
      pt.deco = nil
    end
  end
  VIL.list = {}
end

-- blasts: roofs and the well can be blown down, villagers killed
function VIL.blast(p, x, y, reach, dmg, blastR)
  for _, v in ipairs(VIL.list) do
    if (v.s.x - x) ^ 2 + (v.s.y - y) ^ 2 < (VIL.R + reach + 100) ^ 2 then
      for _, pt in ipairs(v.parts) do
        if pt.hpLeft and not pt.destroyed then
          local d = reach + pt.r * 0.6
          if (pt.x - x) ^ 2 + (pt.y - y) ^ 2 < d * d then
            pt.hpLeft = pt.hpLeft - dmg
            if pt.hpLeft <= 0 then
              pt.destroyed = true
              if pt.blocker then pt.blocker.dead = true end
              if pt.gt then pt.gt.cover = math.floor(pt.gt.cover / 2) end
              if v.shown then
                if pt.canopy then pt.canopy.dead = true pt.canopy = nil JUNGLE.lastWin = nil showPart(p, pt)
                elseif pt.deco then pt.deco.name = select(2, partImage(pt)) end
              end
            end
          end
        end
      end
      local kill = math.max(blastR, 30) + 10
      for _, m in ipairs(v.people) do
        if not m.dead and (m.x - x) ^ 2 + (m.y - y) ^ 2 < kill * kill then m.dead = true end
      end
    end
  end
end

function VIL.update(p, dt)
  for _, v in ipairs(VIL.list) do
    local s = v.s
    for _, m in ipairs(v.people) do
      if not m.dead then
        m.bob = m.bob + dt
        if m.talk then
          m.talk = m.talk - dt
          if m.talk <= 0 then m.talk = nil end
        elseif m.wait > 0 then
          m.wait = m.wait - dt
          if m.wait <= 0 then
            local a, d = love.math.random() * math.pi * 2, frand(0, 330)
            m.tx, m.ty = s.x + math.cos(a) * d, s.y + math.sin(a) * d
          end
        elseif m.tx then
          local dx, dy = m.tx - m.x, m.ty - m.y
          local d = math.sqrt(dx * dx + dy * dy)
          if d < 4 then
            m.tx, m.wait = nil, frand(2, 8)
          else
            local step = math.min(d, m.speed * dt)
            m.x, m.y = m.x + dx / d * step, m.y + dy / d * step
            local want = math.atan2(dy, dx)
            local diff = (want - m.rot + math.pi) % (math.pi * 2) - math.pi
            m.rot = m.rot + diff * math.min(1, dt * 6)
          end
        else
          m.wait = frand(1, 4)
        end
      end
    end
  end
end

-- in world space, under the canopy (so the roofs cover them)
function VIL.draw()
  local g = love.graphics
  for _, v in ipairs(VIL.list) do
    if v.shown then
      for _, m in ipairs(v.people) do
        local i = img(VIL.frame(m))
        if i then
          pcall(function() i:setFilter('linear', 'linear') end)
          local k = VIL.SCALE
          g.setColor(0, 0, 0, 0.22)
          if not m.dead then g.ellipse('fill', m.x + 2, m.y + 3, 14, 10) end
          g.setColor(1, 1, 1, 1)
          g.draw(i, m.x, m.y, m.rot - math.pi/2, k, k, i:getWidth() / 2, i:getHeight() / 2)
        end
      end
    end
  end
  g.setColor(1, 1, 1, 1)
end

-- ---- talking to them ---------------------------------------------------------
local DIRS = { 'east', 'southeast', 'south', 'southwest', 'west', 'northwest', 'north', 'northeast' }
local function direction(dx, dy)
  local a = math.atan2(dy, dx)
  return DIRS[(math.floor((a + math.pi / 8) / (math.pi / 4)) % 8) + 1]
end
local function viet(a) return clamp(num(a.reconSkills and a.reconSkills.Viet, 0), 0, 5) end

VIL.FAIL = {
  '%s asks about the VC. The villager shakes his head: "Khong biet." (I don\'t know.)',
  'The villager looks at the ground and says nothing to %s.',
  'The villager smiles, nods, and tells %s nothing at all.',
  '%s cannot make himself understood. The villager walks away.',
  'The villager glances at the tree line and will not answer %s.',
}
VIL.INTEL = {
  '%s talks with the villager: names, a few dates, who comes at night. (+%d intel)',
  'The villager tells %s which families feed the VC and when they collect. (+%d intel)',
  'The villager tells %s where the tax collectors stay. (+%d intel)',
}
VIL.STRUCT = {
  'The villager points out a way for %s: "Over there." A %s to the %s, grid %s.',
  'The villager draws in the dirt for %s: a %s to the %s, grid %s.',
  'The villager tells %s about a %s to the %s, in grid %s.',
}
VIL.TRAPS = {
  'The villager walks %s round the paths and points out %d booby trap%s.',
  'The villager warns %s: %d trap%s on the trails round the village. He shows where.',
}
VIL.ENEMY = {
  'The villager whispers to %s: about %d men with rifles, to the %s, grid %s.',
  'The villager tells %s that %d VC went %s this morning. Grid %s.',
}

local function tell(text)
  toast(text)
  messageTimer = 9
  RADIO.say('Village: ' .. text)
end

local function answer(p, v, m, a)
  local name = tostring(a.name or 'The Ranger')
  if love.math.random(1, 100) > 25 + 15 * viet(a) then
    tell(string.format(RADIO.pick(VIL.FAIL), name))
    return
  end
  local roll = love.math.random(1, 100)
  if roll > 75 then
    -- the booby traps round the village (flash: within 1000 px, here 1600)
    local n = 0
    for _, tr in ipairs(R.traps or {}) do
      if not tr.spotted and (tr.x - v.s.x) ^ 2 + (tr.y - v.s.y) ^ 2 < 1600 * 1600 then
        squad.SPOT.reveal(tr, a)
        n = n + 1
      end
    end
    if n > 0 then
      tell(string.format(RADIO.pick(VIL.TRAPS), name, n, n == 1 and '' or 's'))
      return
    end
  elseif roll > 25 and roll <= 50 then
    -- the nearest structure the team has not seen
    local best, bd
    for _, s in ipairs(squad.STRUCT.live) do
      if s ~= v.s and not s.spotted then
        local d = (s.x - v.s.x) ^ 2 + (s.y - v.s.y) ^ 2
        if not bd or d < bd then best, bd = s, d end
      end
    end
    if best then
      local dir, grid = direction(best.x - v.s.x, best.y - v.s.y), sectorName(best.x, best.y)
      tell(string.format(RADIO.pick(VIL.STRUCT), name, best.def.name, dir, grid))
      return
    end
  elseif roll > 50 then
    -- the nearest VC, and how many are with him
    local best, bd
    for _, t in ipairs(p.deployedTroops or {}) do
      if squad.VC.isUnit(t) and num(t.dead, 0) == 0 and num(t.health, 1) > 0 and type(t.x) == 'number' then
        local d = (t.x - v.s.x) ^ 2 + (t.y - v.s.y) ^ 2
        if not bd or d < bd then best, bd = t, d end
      end
    end
    if best then
      local count = 0
      for _, t in ipairs(p.deployedTroops or {}) do
        if squad.VC.isUnit(t) and num(t.dead, 0) == 0 and num(t.health, 1) > 0 and type(t.x) == 'number'
          and (t.x - best.x) ^ 2 + (t.y - best.y) ^ 2 < 600 * 600 then count = count + 1 end
      end
      local dir, grid = direction(best.x - v.s.x, best.y - v.s.y), sectorName(best.x, best.y)
      tell(string.format(RADIO.pick(VIL.ENEMY), name, count, dir, grid))
      return
    end
  end
  local n = love.math.random(2, 4)
  squad.SPOT.award(a, 'intelRecovered', n)
  tell(string.format(RADIO.pick(VIL.INTEL), name, n))
end

function VIL.at(x, y)
  local best, bd
  for _, v in ipairs(VIL.list) do
    if v.shown then
      for _, m in ipairs(v.people) do
        if not m.dead then
          local d = (m.x - x) ^ 2 + (m.y - y) ^ 2
          if d < 22 * 22 and (not bd or d < bd) then best, bd = { v, m }, d end
        end
      end
    end
  end
  if best then return best[1], best[2] end
end

-- a click on a villager: the selected Ranger next to him (else the nearest
-- one within reach) asks him. Nobody close: an ordinary move order.
function VIL.click(p, mx, my)
  if #VIL.list == 0 then return false end
  local x, y = squad.VC.mouseWorld(p, mx, my)
  local v, m = VIL.at(x, y)
  if not m then return false end
  local asker, ad
  for _, a in ipairs(squad.VC.alive(p)) do
    if a.reconSkills and squad.MED.able(a) then
      local d = (a.x - m.x) ^ 2 + (a.y - m.y) ^ 2
      if d < 130 * 130 then
        local score = d - (a.selected and 1e6 or 0)
        if not ad or score < ad then asker, ad = a, score end
      end
    end
  end
  if not asker then
    toast('Move a Ranger next to the villager to talk to him.')
    return false
  end
  m.rot = math.atan2(asker.y - m.y, asker.x - m.x)
  m.talk, m.tx, m.wait = 3, nil, 3
  if m.asked then
    tell('The villager has told ' .. tostring(asker.name or 'you') .. ' all he will.')
    return true
  end
  m.asked = true
  answer(p, v, m, asker)
  return true
end

function VIL.hud(g, p, mx, my)
  local x, y = squad.VC.mouseWorld(p, mx, my)
  local _, m = VIL.at(x, y)
  if not m then return false end
  local text = m.asked and 'Villager (asked)' or 'Villager. Click with a Ranger next to him to ask about the VC.'
  g.setFont(font(13))
  outlinedText(g, text, clamp(mx + 16, 4, 942), clamp(my - 8, 4, 653), 330, 'left', 0.98, 0.88, 0.57, 1)
  return true
end
end
do  -- src/field/medical.lua
-- ---------------------------------------------------------------------------
-- Wounds, medical kit and carrying the wounded and the dead, after the old
-- Recon flash game (its soldier buttons and playerAI):
--   Downed: a Ranger under 15 health is down: he lies where he is (pinned),
--     can't be ordered, and drops whatever he carries. Not stabilized, he
--     bleeds: about once every 25 s (flash: 1 in 500 a frame) he loses 1
--     health, with blood and a moan; at 0 he is dead.
--   Stabilizing (select a Ranger, press the item's key, click the downed
--     man; the medic has to be within 80 px, flash 50 x 1.6). The chance and
--     the time both grow with the medic's Medic skill, +5 % for each other
--     Ranger within 400 px (flash: 250 x 1.6). Used up either way.
--       F field dressing . 30 % + 10 % a level; 60 s + 0..(60 + 30 x Medic) s
--                          (not on a man already stabilized)
--       I IV ............. 15 % + 15 % a level; 150 s + 0..(120 + 60 x Medic) s
--       N morphine ....... 45 % + 6 % a level; 15 s + 0..(15 + 6 x Medic) s
--     A stabilized man doesn't bleed; when it wears off he starts again.
--     Stabilizing heals nothing.
--   T first aid kit: +25 health (+2 a level of Medic), only above 50 health.
--   Litter: bandages, scissors, wrappers, IV bags, syrettes left on the
--     ground (flash garbonzo art).
--   Carrying: with a Ranger selected, click a downed or dead Ranger next to
--     him (80 px) to put him over his shoulder (an item armed first: the item
--     is used instead). He moves 30 % slower and can still shoot. Pinned,
--     downed or killed, he drops him; select him and click him to put the
--     man down. At a Huey see field/helicopter.
--   All Rangers left on the map down (or dead) ends the mission (ui/career);
--     anyone not flown out, alive or dead, is MIA (core/session).
-- ---------------------------------------------------------------------------
local MED = { DOWN = 15, BLEED = 25, REACH = 80, TEAM = 400, SLOW = 0.7 }
squad.MED = MED

MED.ITEMS = {
  dressing = { name = 'Field dressing', base = 30, per = 10, t0 = 60, tr = 60, trPer = 30, refuseStab = true,
    litter = { 'band1', 'band2', 'band3', 'band4', 'band5', 'band6' } },
  iv = { name = 'IV', base = 15, per = 15, t0 = 150, tr = 120, trPer = 60, litter = { 'iv' } },
  morphine = { name = 'Morphine', base = 45, per = 6, t0 = 15, tr = 15, trPer = 6, litter = { 'morph' } },
  firstaid = { name = 'First aid kit', heal = 25, healPer = 2, above = 50, litter = { 'band4', 'wrap' } },
}
MED.KEYS = { f = 'dressing', i = 'iv', n = 'morphine', t = 'firstaid' }
MED.USES = { dressing = 3, iv = 3, morphine = 3, firstaid = 1 }

-- the kit (squad.ITEMS): icons from the flash item cursor (sprite 1249)
local function kitItem(t) squad.ITEMS[#squad.ITEMS + 1] = t t.index = #squad.ITEMS squad.ITEM[t.id] = t end
kitItem({ id = 'dressing', name = 'Field dressing', sprite = 'reconMed_dressing', crop = { 0, 0, 50, 44 }, bulk = 1, key = 'F',
  desc = 'Three field dressings. Select the soldier, press F, then click a downed Ranger next to him to stop '
    .. 'his bleeding for a while. Medic skill raises the chance and the time.',
  stats = { { 'Uses', '3' }, { 'Chance', '30% + 10% per Medic level' }, { 'Stabilized', '60 s + up to 60-210 s' } } })
kitItem({ id = 'iv', name = 'IV', sprite = 'reconMed_iv', crop = { 0, 0, 40, 44 }, bulk = 3, key = 'I',
  desc = 'Three IV bags of plasma. Select the soldier, press I, then click a downed Ranger next to him. Hard to '
    .. 'get right without training, but it holds a man the longest.',
  stats = { { 'Uses', '3' }, { 'Chance', '15% + 15% per Medic level' }, { 'Stabilized', '150 s + up to 120-420 s' } } })
kitItem({ id = 'morphine', name = 'Morphine', sprite = 'reconMed_morphine', crop = { 0, 0, 47, 44 }, bulk = 1, key = 'N',
  desc = 'Three morphine syrettes. Select the soldier, press N, then click a downed Ranger next to him. The '
    .. 'easiest to give, the shortest relief.',
  stats = { { 'Uses', '3' }, { 'Chance', '45% + 6% per Medic level' }, { 'Stabilized', '15 s + up to 15-45 s' } } })
kitItem({ id = 'firstaid', name = 'First aid kit', sprite = 'reconMed_firstaid', crop = { 0, 0, 33, 22 }, bulk = 4, key = 'T',
  desc = 'A first aid kit for the walking wounded. Select the soldier, press T, then click a Ranger next to him '
    .. '(or himself) with more than 50 health: +25 health, +2 per Medic level.',
  stats = { { 'Uses', '1' }, { 'Heals', '25 + 2 per Medic level' }, { 'Only', 'above 50 health' } } })

function MED.equip(soldier, d)
  soldier.reconMed = {}
  for id, n in pairs(MED.USES) do soldier.reconMed[id] = squad.kitCount(d, id) * n end
end

local function rnd(a, b) return love.math.random(a, b) end
local function medic(a) return clamp(num(a.reconSkills and a.reconSkills.Medic, 0), 0, 5) end
local function isRanger(s)
  return type(s) == 'table' and s.faction == 'allied' and num(s.playerControlled, 0) == 1 and s.reconSkills ~= nil
end
function MED.dead(s) return num(s.dead, 0) ~= 0 or num(s.health, 0) <= 0 end
function MED.downed(s) return not MED.dead(s) and num(s.health, 0) < MED.DOWN end
-- can act: alive, up, not riding a Huey, not carried
function MED.able(s)
  return isRanger(s) and not MED.dead(s) and not MED.downed(s) and not s.reconAboard and not s.reconCarriedBy
    and type(s.x) == 'number'
end

local function sound(name, n, x, y)
  local key = n and (name .. rnd(1, n)) or name
  if HELI.soundAt then HELI.soundAt(key, x, y, 1) else playSound(key) end
end

local function note(text) if R.topNote then R.topNote(text) else toast(text) end end

-- ---- bodies on the ground -------------------------------------------------------
-- a dead Ranger's corpse is a deco (the game's death: '<tag>_dead')
function MED.removeCorpse(p, s)
  if type(p) ~= 'table' or type(p.deco) ~= 'table' then return end
  local want = tostring(s.tag) .. '_dead'
  for i = #p.deco, 1, -1 do
    local d = p.deco[i]
    if d.name == want and type(d.x) == 'number' and math.abs(d.x - s.x) < 3 and math.abs(d.y - s.y) < 3 then
      s.reconCorpseRot = d.rotation
      table.remove(p.deco, i)
      return true
    end
  end
end

-- put a man (dead or downed) on the ground at (x, y)
function MED.placeBody(p, s, x, y)
  s.x, s.y, s.targetx, s.targety = x, y, x, y
  s.reconDownAngle = s.rotation
  if MED.dead(s) then
    s.state = 'dead'
    if type(p) == 'table' and type(p.deco) == 'table' then
      p.deco[#p.deco + 1] = { name = tostring(s.tag) .. '_dead', x = x, y = y, size = 5.1,
        rotation = s.reconCorpseRot or num(s.rotation, 0) }
    end
  else
    s.pinned, s.state, s.stateTimer = 1, 'pinned', 3
  end
end

-- ---- carrying ------------------------------------------------------------------
function MED.pickUp(p, a, b)
  if a.reconCarry or b.reconCarriedBy then return false end
  if not b.reconSurvivor and MED.dead(b) then MED.removeCorpse(p, b) end
  a.reconCarry, b.reconCarriedBy = b, a
  a.reconGait = {x=a.x,y=a.y,angle=a.rotation,distance=0}
  b.reconStepX, b.reconStepY = nil, nil
  a.reconSpeed0 = num(a.speed, 1)
  a.speed = a.reconSpeed0 * MED.SLOW
  b.selected = false
  if b.reconSurvivor then b.leader,b.x,b.y=a,a.x,a.y
  else b.x, b.y, b.targetx, b.targety = -9000, -9000, -9000, -9000 end
  sound('reconMedPickup', nil, a.x, a.y)
  note(string.format('%s picks up %s.', tostring(a.name or 'A Ranger'), tostring(b.name or 'the body')))
  return true
end

-- the carrier lets go; onGround: put him on the ground (else he goes where the
-- caller puts him, e.g. into a Huey)
function MED.release(p, a, onGround)
  local b = a.reconCarry
  if not b then return nil end
  a.reconCarry, b.reconCarriedBy, a.reconGait = nil, nil, nil
  if a.reconSpeed0 then a.speed, a.reconSpeed0 = a.reconSpeed0, nil end
  if onGround then
    local ang = love.math.random() * math.pi * 2
    if b.reconSurvivor then
      b.x,b.y=a.x+math.cos(ang)*36,a.y+math.sin(ang)*36
    else
      MED.placeBody(p, b, a.x + math.cos(ang) * 22, a.y + math.sin(ang) * 22)
    end
    sound('reconMedDrop', nil, a.x, a.y)
  end
  return b
end

-- ---- using the medical items -----------------------------------------------------
-- the item's key: the first selected Ranger who can use it and has one gets
-- it ready; the next click on a Ranger uses it
function MED.arm(p, key)
  local id = MED.KEYS[key]
  if not id or not p then return false end
  local any = false
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.selected and MED.able(s) and num(s.pinned, 0) == 0 then
      any = true
      if num(s.reconMed and s.reconMed[id], 0) > 0 then
        MED.armed = { user = s, item = id }
        playSound('weaponInspect' .. rnd(1, 5))
        return true
      end
    end
  end
  if any then
    playSound('neg' .. rnd(1, 15))
    toast('No ' .. MED.ITEMS[id].name:lower() .. ' left.')
    return true
  end
  return false
end

local function teamBonus(p, a)
  local n = 0
  for _, s in ipairs(p.deployedTroops or {}) do
    if s ~= a and MED.able(s) and (s.x - a.x) ^ 2 + (s.y - a.y) ^ 2 < MED.TEAM * MED.TEAM then n = n + 1 end
  end
  return 5 * n
end

local function litter(p, list, x, y, n)
  if type(p.deco) ~= 'table' then return end
  for _ = 1, n do
    p.deco[#p.deco + 1] = { name = 'reconLitter_' .. list[rnd(1, #list)], x = x + rnd(-40, 40), y = y + rnd(-40, 40),
      size = 16, rotation = love.math.random() * math.pi * 2, imunity = 1 }
  end
end

-- the medic a uses item id on b; returns true when the item went (or was refused)
function MED.use(p, a, b, id)
  local it = MED.ITEMS[id]
  local an, bn = tostring(a.name or 'The medic'), tostring(b.name or 'the soldier')
  if (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 > MED.REACH * MED.REACH and a ~= b then
    note(an .. ' is too far from ' .. bn .. '.')
    playSound('neg' .. rnd(1, 15))
    return false
  end
  if MED.dead(b) then note(bn .. ' has no vital signs. It\'s too late.') return true end
  local m = medic(a)
  if id == 'firstaid' then
    local hp = num(b.health, 0)
    if MED.downed(b) or hp <= it.above then
      note(bn .. '\'s wounds are beyond a first aid kit.')
      playSound('neg' .. rnd(1, 15))
      return true
    end
    local maxH = num(b.maxHealth, 100)
    if hp >= maxH then note(bn .. ' does not need medical attention.') return true end
    a.reconMed[id] = a.reconMed[id] - 1
    b.health = math.min(maxH, hp + it.heal + it.healPer * m)
    litter(p, it.litter, b.x, b.y, 2)
    note(string.format('%s patches up %s with a first aid kit (%d health).', an, bn, math.floor(b.health)))
    return true
  end
  if not MED.downed(b) then note(bn .. ' is not in critical condition.') playSound('neg' .. rnd(1, 15)) return true end
  if it.refuseStab and num(b.reconStab, 0) > 0 then note(bn .. ' is already stabilized.') return true end
  a.reconMed[id] = a.reconMed[id] - 1
  local chance = it.base + it.per * m + teamBonus(p, a) + (squad.MEDALS.has(a,1) and 10 or 0)
  if rnd(1, 100) <= chance then
    local secs = it.t0 + love.math.random() * (it.tr + it.trPer * m)
    b.reconStab = num(b.reconStab, 0) + secs
    a.reconSaves = num(a.reconSaves, 0) + 1
    note(string.format('%s has been stabilized by %s (%s, %d s).', bn, an, it.name:lower(), math.floor(b.reconStab)))
    sound('reconMedStabilized', 6, b.x, b.y)
  else
    note(string.format('%s failed to stabilize %s (%s).', an, bn, it.name:lower()))
    sound('reconMedFailed', nil, b.x, b.y)
  end
  litter(p, it.litter, b.x, b.y, id == 'dressing' and 3 or 1)
  if id == 'dressing' then
    if rnd(1, 100) <= 25 then litter(p, { 'cisors' }, b.x, b.y, 1) end
    litter(p, { 'wrap' }, b.x, b.y, 1)
  end
  return true
end

-- a Ranger (any state) under the point, not carried, not aboard
local function rangerAt(p, x, y, filter)
  local best, bd
  for _, s in ipairs(p.deployedTroops or {}) do
    if isRanger(s) and not s.reconCarriedBy and not s.reconAboard and type(s.x) == 'number' and (not filter or filter(s)) then
      local d = (s.x - x) ^ 2 + (s.y - y) ^ 2
      if d < 24 * 24 and (not bd or d < bd) then best, bd = s, d end
    end
  end
  return best
end

-- a left click in the field: an armed item on the Ranger clicked, else a
-- selected Ranger next to a downed or dead one picks him up
function MED.click(p, mx, my)
  if not p then return false end
  local x, y = squad.VC.mouseWorld(p, mx, my)
  if MED.armed then
    local a, id = MED.armed.user, MED.armed.item
    local b = rangerAt(p, x, y)
    if not b or not MED.able(a) then MED.armed = nil return true end
    if MED.use(p, a, b, id) then MED.armed = nil end
    return true
  end
  -- a selected carrier clicked: he puts his man down
  local c = rangerAt(p, x, y, function(s) return s.reconCarry ~= nil and s.selected end)
  if c then MED.release(p, c, true) return true end
  local b = rangerAt(p, x, y, function(s) return MED.dead(s) or MED.downed(s) end)
  b=b or squad.OPS.survivorAt(x,y)
  if not b then return false end
  local best, bd
  for _, a in ipairs(p.deployedTroops or {}) do
    if a.selected and a ~= b and MED.able(a) and num(a.pinned, 0) == 0 and not a.reconCarry then
      local d = (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2
      if d < MED.REACH * MED.REACH and (not bd or d < bd) then best, bd = a, d end
    end
  end
  if not best then return false end          -- nobody next to him: an ordinary move order
  MED.pickUp(p, best, b)
  return true
end

function MED.cancel() if MED.armed then MED.armed = nil return true end end

-- ---- every frame -------------------------------------------------------------
function MED.update(p, dt)
  if not p or rawget(_G, 'pause') == 1 then return end
  dt = math.min(dt or 0, 0.05)
  for _, s in ipairs(p.deployedTroops or {}) do
    if isRanger(s) then
      -- carriers: pinned, downed or killed, they drop their load
      if s.reconCarry then
        local b = s.reconCarry
        if MED.dead(s) or MED.downed(s) or num(s.pinned, 0) ~= 0 or s.state == 'pinned' or s.state == 'pinCover' then
          MED.release(p, s, true)
        else
          MED.advanceCarry(s,dt)
          if b.reconSurvivor then b.x,b.y=s.x,s.y
          else b.x, b.y, b.targetx, b.targety = -9000, -9000, -9000, -9000 end
        end
      end
      if MED.downed(s) and not s.reconAboard then
        if not s.reconDowned then
          s.reconDowned = true
          if not s.reconCarriedBy then
            note(tostring(s.name or 'A Ranger') .. ' is down!')
            sound('reconMedCritical', 9, s.x, s.y)
          end
        end
        if s.reconCarry then MED.release(p, s, true) end
        if MED.armed and MED.armed.user == s then MED.armed = nil end
        -- he lies where he is
        if not s.reconCarriedBy and not s.reconDownAngle then s.reconDownAngle=s.rotation end
        if not s.reconCarriedBy then
          s.pinned, s.aim = 1, 0
          if s.state ~= 'pinned' and s.state ~= 'dead' then s.state = 'pinned' end
          s.stateTimer = 3
          s.targetx, s.targety = s.x, s.y
        end
        s.selected = false
        -- bleeding (not while stabilized)
        if num(s.reconStab, 0) > 0 then
          s.reconStab = s.reconStab - dt
          if s.reconStab <= 0 then
            s.reconStab = nil
            if not s.reconCarriedBy then sound('reconMedBleeding', 3, s.x, s.y) end
            note(tostring(s.name or 'A Ranger') .. ' is bleeding again.')
          end
        elseif love.math.random() < dt / MED.BLEED then
          s.health = num(s.health, 0) - 1
          if not s.reconCarriedBy then
            if type(spawnBlood) == 'function' then pcall(spawnBlood, s) end
            sound('reconMedCritical', 9, s.x, s.y)
          end
          if s.health <= 0 then
            local carrier = s.reconCarriedBy
            if type(death) == 'function' then
              if carrier then s.x, s.y = carrier.x, carrier.y end
              pcall(death, s)
              -- still over a shoulder: his corpse goes with him
              if carrier then MED.removeCorpse(p, s) s.x, s.y = -9000, -9000 end
            end
            note(tostring(s.name or 'A Ranger') .. ' has bled out.')
          end
        end
      elseif s.reconDowned and not MED.dead(s) then
        s.reconDowned, s.reconStab, s.reconDownAngle = nil, nil, nil
        s.pinned = 0
      end
    end
  end
  if MED.armed and not MED.able(MED.armed.user) then MED.armed = nil end
end

-- ---- drawing -------------------------------------------------------------------
-- The fireman's carry: both men are one sprite (reconCarry_idle, _aim and two
-- walking steps, _moving and _moving2), which stands in for the carrier's own
-- body while the world is drawn. The game draws it like any soldier: shadow,
-- then his weapon, then him.
MED.CARRY_SCALE = 0.5
local stride = {'moving','idle','moving2','idle'}
local function aiming(s)
  local st = tostring(s.state or '')
  return st:match('[Aa]im$') or st:match('[Ff]ire$')
end

-- The carrier and casualty share a single pose. Advance it by ground
-- covered, never by wall time or by the distance to an unfulfilled order.
function MED.advanceCarry(s,dt)
  local gait=s.reconGait
  if not gait then
    s.reconGait={x=s.x,y=s.y,angle=s.rotation,distance=0}
    return
  end
  local dx,dy=s.x-gait.x,s.y-gait.y
  local step=math.sqrt(dx*dx+dy*dy)
  if step>32 then
    gait.x,gait.y,gait.distance,gait.moving=s.x,s.y,0,false
  elseif step>=.25 then
    gait.x,gait.y=s.x,s.y
    gait.distance=(gait.distance+step)%32
    gait.moving,gait.rest=true,0
  else
    gait.rest=(gait.rest or 0)+dt
    if gait.rest>=.08 then gait.distance,gait.moving=0,false end
  end
  if gait.moving or aiming(s) then gait.angle=s.rotation end
end

function MED.carryFrame(s)
  if aiming(s) then return 'aim' end
  local gait=s.reconGait
  if gait and gait.moving then return stride[1+math.floor(gait.distance/8)] end
  return 'idle'
end
-- before the world is drawn; the result goes to showCarriers after it
local function carryImage(s,frame)
  local pow=s.reconCarry and s.reconCarry.reconSurvivor
  return rawget(_G,(pow and 'reconPOW_carry_' or 'reconCarry_')..frame)
end

function MED.hideCarriers(p)
  local held = {}
  for _, s in ipairs(p and p.deployedTroops or {}) do
    local st = s.state
    -- Borrow only the face-up art during rendering. Keep the patient alive,
    -- selectable for medical care, and separate from ordinary suppression.
    if isRanger(s) and MED.downed(s) and not s.reconAboard and not s.reconCarriedBy
      and num(s.onFire,0)==0 and type(allied_dead)=='userdata' then
      held[#held+1]={s,s.tag,st,s.rotation,s.radio,s.spec}
      s.tag,s.state,s.rotation='allied','dead',s.reconDownAngle or s.rotation
      s.radio,s.spec=0,''
    elseif s.reconCarry and type(s.x) == 'number' and type(st) == 'string' and num(s.dead, 0) == 0
      and num(s.onFire, 0) == 0 then
      local f = MED.carryFrame(s)
      local img=carryImage(s,f)
      if type(img) == 'userdata' then
        held[#held + 1] = {s,s.tag,st,s.rotation,s.radio,s.spec}
        if s.reconGait then s.rotation=s.reconGait.angle or s.rotation end
        s.radio,s.spec=0,''
        s.reconCarryDrawn = f
        s.tag = (s.reconCarry.reconSurvivor and 'reconPC' or 'reconC') .. f
        rawset(_G, s.tag .. '_' .. st, img)
      end
    end
    if session and session.globals then squad.MEN.ensureFrame(s,session) end
  end
  return held
end
function MED.showCarriers(held)
  for _,h in ipairs(held) do
    local s=h[1]
    s.tag,s.state,s.rotation,s.radio,s.spec=h[2],h[3],h[4],h[5],h[6]
    s.reconCarryDrawn=nil
  end
end
-- The native pass already draws the pair. Only pistol aiming needs a weapon overlay.
function MED.drawWorld(p)
  local g = love.graphics
  local hidden = rawget(_G, 'hasBuffByTag')
  for _, s in ipairs(p.deployedTroops or {}) do
    local i = s.reconCarryDrawn and carryImage(s,s.reconCarryDrawn)
    if type(i) == 'userdata' and s.reconPistolMode and s.reconCarryDrawn=='aim' then
      local a, rot = 1, num(s.rotation, 0)
      if type(hidden) == 'function' then
        local ok, h = pcall(function() return hidden('stealth', s) or hidden('camo', s) end)
        if ok and h then a = 50 / 255 end
      end
      g.setColor(1, 1, 1, a)
      -- out of rifle ammunition: the pistol in his free hand
      local pt = s.reconPistolMode and s.reconCarryDrawn == 'aim' and rawget(_G, 'reconPTop_' .. tostring(s.reconPistolTag))
      if type(pt) == 'userdata' then
        local c, sn = math.cos(rot), math.sin(rot)
        g.draw(pt, s.x - 4 * c - 9 * sn, s.y - 4 * sn + 9 * c, rot, 1, 1, 50, 40)
      end
      g.draw(i, s.x, s.y, rot, MED.CARRY_SCALE, MED.CARRY_SCALE, i:getWidth() / 2, i:getHeight() / 2)
    end
  end
  g.setColor(1, 1, 1, 1)
end

-- screen space: the item waiting for a target; what a downed man is doing
function MED.hud(g, p)
  local mx, my = love.mouse.getPosition()
  if MED.armed then
    local it = squad.ITEM[MED.armed.item]
    if it then
      g.setColor(0, 0, 0, 0.55)
      g.rectangle('fill', mx + 14, my + 8, 30, 30)
      squad.drawItem(g, it, mx + 29, my + 23, 26)
    end
    g.setFont(font(13))
    outlinedText(g, MED.ITEMS[MED.armed.item].name .. ': click a Ranger next to ' .. tostring(MED.armed.user.name or 'him')
      .. '  (Esc / right click: cancel)', clamp(mx + 48, 4, 842), clamp(my + 14, 4, 653), 430, 'left', 0.98, 0.88, 0.57, 1)
    return true
  end
  if R.mapOpen or RADIO.open or ZOOM.overHud(mx, my) then return false end
  local x, y = squad.VC.mouseWorld(p, mx, my)
  local c = rangerAt(p, x, y, function(s) return s.reconCarry ~= nil end)
  if c then
    g.setFont(font(13))
    outlinedText(g, string.format('%s is carrying %s.%s', tostring(c.name), tostring(c.reconCarry.name),
      c.selected and ' Click him to put him down.' or ' Select him, then click him to put him down.'),
      clamp(mx + 16, 4, 942), clamp(my - 56, 4, 560), 330, 'left', 0.98, 0.88, 0.57, 1)
    return true
  end
  local b = rangerAt(p, x, y, function(s) return MED.dead(s) or MED.downed(s) end)
  b=b or squad.OPS.survivorAt(x,y)
  if not b then return false end
  local text
  if b.reconSurvivor then text=b.name..'. Select a nearby Ranger and click to carry.'
  elseif MED.dead(b) then text = tostring(b.name) .. ' (dead). Select a Ranger next to him and click to carry him.'
  elseif num(b.reconStab, 0) > 0 then text = string.format('%s: down, stabilized (%d s), %d health. Click to carry; F / I / N to treat.',
    tostring(b.name), math.ceil(b.reconStab), math.floor(num(b.health, 0)))
  else text = string.format('%s: down and bleeding, %d health. Click to carry; F / I / N to treat.', tostring(b.name),
    math.floor(num(b.health, 0))) end
  g.setFont(font(13))
  outlinedText(g, text, clamp(mx + 16, 4, 942), clamp(my - 56, 4, 560), 330, 'left', 0.98, 0.88, 0.57, 1)
  return true
end
end
do  -- src/field/photography.lua
-- Equipment frames from DefineSprite_1249. Original bulk and camera capacity.
local Photo={}
squad.PHOTO=Photo
local function gear(id,index,label,bounds,weight,award,description)
  local it={id=id,name=label,sprite='reconGear'..index,crop=bounds,bulk=weight,
    max=1,['ribbon']=award,desc=description,index=#squad.ITEMS+1}
  if award then it.stats={{'Ribbon',squad.RIB.byID[award].name}}
  else it.key='P' it.stats={{'Film','10 exposures'},{'Frame','300 x 200 px'}} end
  squad.ITEMS[it.index],squad.ITEM[id]=it,it
end
gear('camera',3,'Camera',{16,22,34,29},1,nil,
  'Press P or click the camera. Left-click to shoot. Only the best frame counts, adding 10% XP per visible living enemy or intact military asset. Right-click to stow.')
gear('lens',14,'Quick Lens',{12,17,43,22},3,7,
  'Quick Acquisition Lens. Equip with a camera on the same Ranger for ten times faster refocusing.')
gear('beret',18,'Green Beret',{19,29,29,15},0,11,
  'The wearer has an extra 10% chance to avoid making noise or leaving a track when moving.')
gear('sandals',20,'Ho Chi Minh Sandals',{16,15,37,37},2,14,
  'Leave no tracks and move 15% faster. Other Rangers still leave tracks.')
gear('scope',28,'Starlight Scope',{9,21,49,23},10,16,
  'AN/PVS-2. While stationary the wearer spots enemies at daytime range in darkness.')
gear('eod',31,'EOD Kit',{16,10,44,42},3,17,
  'Adds 15 percentage points to the chance of disarming a pressure switch mine.')
function Photo.equip(s,d)
  local p=session and session.profile or currentPlayer()
  s.reconFilm=squad.kitCount(d,'camera')*10
  for _,id in ipairs({'lens','beret','sandals','scope','eod'}) do
    s.reconBarKit[id]=squad.RIB.has(p,squad.ITEM[id].ribbon) and squad.kitCount(d,id) or 0
  end
  if s.reconBarKit.sandals>0 and s.speed then s.speed=s.speed*1.15 end
  s.reconSilentOps=squad.RIB.has(p,6)
end
function Photo.wears(s,id)
  return s.reconBarKit and num(s.reconBarKit[id],0)>0
end
local function usable(s)
  return s and s.selected and squad.MED.able(s) and num(s.pinned,0)==0 and num(s.onFire,0)<1 and num(s.reconFilm,0)>0
end
function Photo.hit(mx,my)
  local b=session.cameraBox
  return b and session.started and not RADIO.FAST.aiming()
    and inRect(mx,my,b.x,b.y,b.size,b.size)
end
function Photo.arm(p)
  if session.camera then session.camera=nil return end
  for _,s in ipairs(p.deployedTroops or {}) do
    if usable(s) then
      squad.MED.cancel()
      session.camera={user=s,focus=true,time=0}
      playSound('reconCameraDeploy')
      R.topNote('Camera ready. Left-click to shoot. Right-click to stow.')
      return
    end
  end
  R.topNote('Select a ready Ranger carrying a camera with film.')
end
local military={bunker=true,cache=true,food=true,gas=true,camp=true,relay=true,defpos=true,
  trench=true,hvtClue=true,hvtCache=true,hvtRadio=true,site=true,sandbags=true,sandBagWall=true,
  generator=true,commandTable=true,barrel1=true,barrel2=true,crateAmmo=true,stretcher=true,tentage=true}
function Photo.asset(s) return military[s.kind] and (not (s.def and s.def.grouped) or R.objective and R.objective.kind=='attack') end
Photo.halfW,Photo.halfH=150,100
function Photo.count(p,x,y)
  local n,seen=0,{}
  local function count(t)
    if not seen[t] and t.x and t.y and math.abs(x-t.x)<=Photo.halfW and math.abs(y-t.y)<=Photo.halfH then
      seen[t]=true
      n=n+1
    end
  end
  for _,t in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(t) and num(t.dead,0)==0 and num(t.health,0)>0 and num(t.flagged,0)>0 then count(t) end
  end
  for _,s in ipairs(squad.STRUCT.live) do
    if s.spotted and not s.destroyed and Photo.asset(s) then count(s) end
  end
  local truck=squad.BTR.visible()
  if truck then count(truck) end
  local z=squad.HVT.zsu
  if z and not z.dead and num(z.seenT,0)>0 then count(z) end
  local q=squad.OPS.main
  if q and q.site and not q.site.destroyed and q.site.spotted and (q.kind=='wire' or q.kind=='drop' or q.kind=='pow') then count(q.site) end
  return n
end
-- The preview and shutter share the same clamped, zoom-aware rectangle.
function Photo.frame(p,mx,my)
  local w,h=Photo.halfW*ZOOM.z,Photo.halfH*ZOOM.z
  local cx,cy=clamp(mx,w+6,1274-w),clamp(my,h+34,648-h)
  local x,y=squad.VC.mouseWorld(p,cx,cy)
  return x,y,cx-w,cy-h,w*2,h*2
end
function Photo.update(p,dt)
  local c=session.camera
  if not c or pause==1 then return end
  if not usable(c.user) or RADIO.FAST.aiming() then session.camera=nil return end
  c.time=math.max(0,c.time-dt)
  c.focus=c.time<=0
end
function Photo.click(p,mx,my,button)
  local c=session.camera
  if button~=1 or not usable(c.user) then session.camera=nil return end
  local m=R.mission
  if not c.focus or not m then return end
  local x,y=Photo.frame(p,mx,my)
  local n=Photo.count(p,x,y)
  m.bestPhoto=math.max(num(m.bestPhoto,0),n)
  c.user.reconFilm=c.user.reconFilm-1
  playSound('reconCameraClick')
  R.topNote(string.format('Photo taken: %d targets    Best shot: +%d%% XP    Film left: %d',n,m.bestPhoto*10,c.user.reconFilm))
  c.focus,c.time=false,Photo.wears(c.user,'lens') and .01 or .10
  if c.user.reconFilm==0 then session.camera=nil end
end
function Photo.draw(g,p)
  local c=session.camera
  local wx,wy,x,y,w,h=Photo.frame(p,love.mouse.getPosition())
  local n=Photo.count(p,wx,wy)
  local best=num(R.mission and R.mission.bestPhoto,0)
  local cx,cy=x+w/2,y+h/2
  g.push('all')
  g.setColor(.02,.035,.018,.56)
  g.rectangle('fill',0,0,1280,y)
  g.rectangle('fill',0,y+h,1280,720-y-h)
  g.rectangle('fill',0,y,x,h)
  g.rectangle('fill',x+w,y,1280-x-w,h)
  g.setLineWidth(1)
  g.setColor(.96,.97,.79,.38)
  g.rectangle('line',x,y,w,h)
  for i=1,2 do
    g.line(x+w*i/3,y,x+w*i/3,y+h)
    g.line(x,y+h*i/3,x+w,y+h*i/3)
  end
  if not c.focus then g.setColor(1,1,.9,.5) g.rectangle('fill',x,y,w,h) end
  local k=math.min(23,h*.21)
  for pass=1,2 do
    if pass==1 then g.setLineWidth(5) g.setColor(0,0,0,.82)
    else g.setLineWidth(2) g.setColor(.99,.96,.79,1) end
    for i=0,1 do for j=0,1 do
      local a,b=x+i*w,y+j*h
      g.line(a+(1-i*2)*k,b,a,b,a,b+(1-j*2)*k)
    end end
    g.circle('line',cx,cy,math.min(12,h*.17))
    g.line(cx-4,cy,cx+4,cy) g.line(cx,cy-4,cx,cy+4)
  end
  local bx=clamp(cx-158,4,960)
  g.setColor(.055,.068,.048,.97)
  g.rectangle('fill',bx,y-29,316,24)
  g.setFont(font(14))
  g.setColor(.97,.91,.7,1)
  g.print(string.format('FILM  %02d',c.user.reconFilm),bx+9,y-26)
  g.printf('BEST  +'..best*10 ..'%',bx+198,y-26,108,'right')
  g.setColor(.62,1,.5,1)
  g.printf(c.focus and ('TARGETS  '..n) or 'WINDING',bx+87,y-26,130,'center')
  outlinedText(g,'LMB  Shoot     RMB  Stow',bx,y+h+7,316,'center',1,1,.85,1)
  g.pop()
end
end
do  -- src/field/orders.lua
-- One pending map click per patrol. Planted charges survive the planter.
local O={}
squad.Orders=O
local function distance2(a,b)
  return (a.x-b.x)^2+(a.y-b.y)^2
end
local function ready(s)
  return squad.MED.able(s) and not s.reconExtracted and not s.reconEvacuated
    and num(s.onFire,0)<1 and num(s.retreating,0)<=0
    and not (HELI.carried and HELI.carried[s])
end

-- Test against the other mobile Rangers, never against AI allies or enemies.
-- Chained neighbours and separate pairs count. Do this again at click time.
local function members(p,formation)
  local all,group={},{}
  for _,s in ipairs(p.deployedTroops) do
    if ready(s) then all[#all+1]=s end
  end
  if not formation then return all end
  for _,s in ipairs(all) do
    for _,other in ipairs(all) do
      if s~=other and distance2(s,other)<=600^2 then
        group[#group+1]=s
        break
      end
    end
  end
  return group
end

function O.cancel()
  for _,s in ipairs(session.formation or session.scatter or {}) do s.selected=false end
  session.formation,session.scatter,session.c4Aim=nil,nil,nil
end

function O.group(p,formation)
  O.cancel()
  squad.MED.cancel()
  session.camera=nil
  local group=members(p,formation)
  for _,s in ipairs(p.deployedTroops) do s.selected=false end
  if #group==0 then
    R.topNote(formation and 'Formation needs two Rangers within 600 px.' or 'No Rangers available.')
    return
  end
  for _,s in ipairs(group) do s.selected=true end
  -- Keep the order independent of native selection and shortcut groups.
  if formation then session.formation=group else session.scatter=group end
  playSound('button7')
end

local function march(p,x,y)
  local formation=session.formation~=nil
  local group=members(p,formation)
  O.cancel()
  if #group==0 then R.topNote(formation and 'Formation broken. No Rangers within 600 px of each other.' or 'No Rangers available.') return end
  local sx,sy,minX,minY,maxX,maxY=0,0,R.mapW,R.mapH,0,0
  for _,s in ipairs(group) do
    sx,sy=sx+s.x,sy+s.y
    minX,minY=math.min(minX,s.x),math.min(minY,s.y)
    maxX,maxY=math.max(maxX,s.x),math.max(maxY,s.y)
  end
  -- Clamp the translation once so a map edge never stacks the outside men.
  local dx=clamp(x-sx/#group,-minX,R.mapW-maxX)
  local dy=clamp(y-sy/#group,-minY,R.mapH-maxY)
  for _,s in ipairs(group) do
    if type(enemyCqc)=='function' and enemyCqc(s)>0 then opportunityOfActionOnSoldier(s) end
    if ready(s) then
      if formation then
        s.targetx,s.targety=s.x+dx,s.y+dy
      else
        -- The native group move scatters up to 100 px along each axis.
        local spread=#group>1 and 100 or 0
        s.targetx=clamp(x+love.math.random(-spread,spread),0,R.mapW)
        s.targety=clamp(y+love.math.random(-spread,spread),0,R.mapH)
      end
      s.selected,s.targetPointer,s.temporaryStop=false,0,0
      if num(s.pinned,0)==0 then s.state,s.stateTimer='idle',0.3 end
      if p.particles and addParticle then
        for i=#p.particles,1,-1 do
          local t=p.particles[i]
          if t.faction==s.id and (t.typez=='moveDot' or t.typez=='moveDot2') then table.remove(p.particles,i) end
        end
        local mark={}
        addParticle(mark,'moveDot',s.targetx,s.targety,s.rotation or 0)
        mark.faction=s.id
        p.particles[#p.particles+1]=mark
      end
    end
  end
  playSound('groupRdy'..love.math.random(1,18))
end

-- Flash equipment 24. Read the current weapon, not the armory unlock
-- or a stowed rifle while the Ranger is using his pistol.
local function launcher(s)
  local v=s.weapon and reconVariants[s.weapon.tag]
  if not v or v.base.tag~='m16' or s.reconPistolMode then return false end
  for _,o in ipairs(v.opts) do if o.id=='m203' then return true end end
  return false
end

function O.fireLAW(p)
  if pause==1 or not session.started or RADIO.FAST.aiming() then return end
  local x,y=squad.VC.mouseWorld(p,love.mouse.getPosition())
  local reason='Select a Ranger carrying an unused M72.'
  for _,s in ipairs(p.deployedTroops) do
    if s.selected and ready(s) and num(s.bazooka,0)>0 and (s.reconBarKit or {}).m72 then
      local range2=(x-s.x)^2+(y-s.y)^2
      if num(s.pinned,0)>0 or s.reconCarry then
        reason='Ranger unavailable.'
      elseif range2<100 then
        -- Vanilla rolls random(1, distance / 10) for dispersion.
        reason='M72 target too close.'
      elseif range2>=1000^2 or x<0 or y<0 or x>R.mapW or y>R.mapH then
        reason='M72 target out of range.'
      elseif ClassicBalance and ClassicBalance.clearATAim and not ClassicBalance.clearATAim(s,x,y) then
        reason='M72 line of fire blocked.'
      else
        zooking(s,x,y)
        s.bazooka=0
        -- zooking already fired. Enter only the native post-shot and toss
        -- states, never bazooka1 (which would launch a second projectile).
        s.state,s.stateTimer,s.improvedFaustFired='bazooka2',1,0
        R.tension=squad.QRF.TENSION
        if R.mission then R.mission.engaged=true end
        return
      end
    end
  end
  R.topNote(reason)
end

function O.launch(p)
  if pause==1 or not session.started or RADIO.FAST.aiming() then return end
  local x,y=squad.VC.mouseWorld(p,love.mouse.getPosition())
  local reason='Select a Ranger with an M16 fitted with an M203.'
  for _,s in ipairs(p.deployedTroops) do
    if s.selected and ready(s) and launcher(s) then
      local dx,dy=x-s.x,y-s.y
      local dist=math.sqrt(dx*dx+dy*dy)
      if num(s.reconHE40,0)<=0 then reason='No 40mm HE rounds.'
      elseif num(s.pinned,0)>0 or s.reconCarry then reason='Ranger unavailable.'
      elseif dist>=960 or x<0 or y<0 or x>R.mapW or y>R.mapH then reason='M203 target out of range.'
      else
        -- 600 Flash pixels, with the original distance/4 minus 10 per
        -- Demo point spread converted to Recon map coordinates.
        local spread=math.max(0,dist/4-16*num(s.reconSkills.Demo,0))
        local tx=clamp(x+(love.math.random()*2-1)*spread,0,R.mapW)
        local ty=clamp(y+(love.math.random()*2-1)*spread,0,R.mapH)
        local angle=math.atan2(ty-s.y,tx-s.x)
        local muzzle=math.min(dist*.5,32)
        local ox,oy=s.x+math.cos(angle)*muzzle,s.y+math.sin(angle)*muzzle
        local duration=math.max(.04,math.sqrt((tx-ox)^2+(ty-oy)^2)/1600)
        session.heRounds=session.heRounds or {}
        table.insert(session.heRounds,{x=ox,y=oy,tx=tx,ty=ty,t=0,duration=duration})
        s.reconHE40=s.reconHE40-1
        s.rotation=angle-math.pi/2
        s.actionTimer=math.max(num(s.actionTimer,0),.3)
        R.tension=squad.QRF.TENSION
        if R.mission then R.mission.engaged=true end
        HELI.soundAt('reconM16m203Shot',s.x,s.y,.7)
        return
      end
    end
  end
  R.topNote(reason)
end

-- Flash item 12. As with the medical kit, convert Flash distances at 1.6x.
local function planter(s)
  return ready(s) and s.health>25 and num(s.reconC4,0)>0
end
function O.arm(p)
  if pause==1 or not session.started or RADIO.FAST.aiming() then return end
  if session.c4Aim then O.cancel() return end
  for _,s in ipairs(p.deployedTroops) do
    if s.selected and planter(s) and num(s.pinned,0)==0 and not (session.planting or {})[s] then
      O.cancel()
      squad.MED.cancel()
      session.camera=nil
      session.c4Aim=s
      playSound('button7')
      return
    end
  end
  R.topNote('Select a ready Ranger carrying C4 with more than 25 HP.')
end

function O.click(p,mx,my,button)
  if button~=1 and button~=2 then return false end
  local b=session.c4Box
  if button==1 and b and inRect(mx,my,b.x,b.y,b.size,b.size) then O.arm(p) return true end
  if not session.c4Aim and not session.formation and not session.scatter then return false end
  if button==2 then O.cancel() return true end
  if ZOOM.overHud(mx,my) then O.cancel() return false end
  local x,y=squad.VC.mouseWorld(p,mx,my)
  if session.formation or session.scatter then march(p,x,y) return true end
  local s=session.c4Aim
  local a={x=x,y=y,elapsed=0,duration=10-5*squad.demoFactor(s)}
  if not planter(s) or num(s.pinned,0)>0 then
    O.cancel()
    R.topNote('Ranger unavailable.')
  elseif distance2(s,a)>=80^2 or x<0 or y<0 or x>R.mapW or y>R.mapH then
    R.topNote('Too far. Plant C4 within 80 px of the Ranger.')
  else
    session.c4Aim=nil
    session.planting=session.planting or {}
    session.planting[s]=a
    playSound('mineDrop')
  end
  return true
end

function O.chain(x,y,r)
  for _,a in ipairs(session.charges) do
    if (x-a.x)^2+(y-a.y)^2<r*r then a.fuse=math.min(a.fuse,0.3) end
  end
end

function O.update(dt)
  if pause==1 or not session.started then return end
  if session.c4Aim and not planter(session.c4Aim) then O.cancel() end
  local rounds=session.heRounds
  if rounds then
    for i=#rounds,1,-1 do
      local r=rounds[i]
      r.t=r.t+dt
      if r.t>=r.duration then
        table.remove(rounds,i)
        createExplosion('rifleGrenadeExplosion',r.tx,r.ty)
      end
    end
    if #rounds==0 then session.heRounds=nil end
  end
  local charges=session.charges
  if charges then
    for i=#charges,1,-1 do
      local a=charges[i]
      a.fuse=a.fuse-dt
      if a.fuse<=0 then
        table.remove(charges,i)
        createExplosion('tntExplosion',a.x,a.y)
        -- Flash explosionz frame 7 sets off other charges within 400 Flash px.
        O.chain(a.x,a.y,640)
      end
    end
  end
  if not session.planting then return end
  for s,a in pairs(session.planting) do
    a.elapsed=a.elapsed+dt
    if not planter(s) or distance2(s,a)>=160^2 then
      session.planting[s]=nil
      R.topNote('C4 placement interrupted. Charge retained.')
    elseif a.elapsed>=a.duration then
      session.planting[s]=nil
      s.reconC4=s.reconC4-1
      a.fuse,a.angle=30,love.math.random()*math.pi*2
      session.charges=session.charges or {}
      session.charges[#session.charges+1]=a
      playSound('mineDrop')
      R.topNote('C4 armed. 30 seconds to clear the area.')
    end
  end
end

function O.drawWorld()
  local g=love.graphics
  g.setColor(1,1,1,1)
  if session.heRounds then
    g.push('all')
    g.setLineWidth(2)
    for _,r in ipairs(session.heRounds) do
      local t=r.t/r.duration
      local dx,dy=r.tx-r.x,r.ty-r.y
      local x,y=r.x+dx*t,r.y+dy*t
      local z=math.min(26,r.duration*65)*4*t*(1-t)
      local tail=math.min(t,.016/r.duration)
      g.setColor(0,0,0,.45)
      g.circle('fill',x,y,3)
      g.setColor(.96,.81,.42,.7)
      g.line(x-dx*tail,y-z-dy*tail,x,y-z)
      g.setColor(.19,.2,.09,1)
      g.circle('fill',x,y-z,4)
      g.setColor(.95,.77,.32,1)
      g.circle('fill',x,y-z,2)
    end
    g.pop()
  end
  if session.charges and reconC4Charge then
    for _,a in ipairs(session.charges) do
      g.draw(reconC4Charge,a.x,a.y,a.angle,1,1,10,8)
    end
  end
  if session.planting then
    for _,a in pairs(session.planting) do
      g.setColor(0,0,0,0.8)
      g.rectangle('fill',a.x-21,a.y-26,42,7)
      g.setColor(0.85,0.76,0.42,1)
      g.rectangle('fill',a.x-20,a.y-25,40*a.elapsed/a.duration,5)
    end
    g.setColor(1,1,1,1)
  end
end

function O.hud(g,p)
  if pause==1 or not (session.c4Aim or session.formation or session.scatter) then return false end
  local mx,my=love.mouse.getPosition()
  local s=session.c4Aim
  if s then
    local x,y=squad.VC.mouseWorld(p,mx,my)
    g.setColor(0.9,0.8,0.4,0.8)
    g.circle('line',mx+(s.x-x)*ZOOM.z,my+(s.y-y)*ZOOM.z,80*ZOOM.z)
    squad.drawItem(g,squad.ITEM.c4,mx+18,my-16,28)
  end
  g.setFont(font(15))
  outlinedText(g,s and 'C4   /   Click inside the ring to plant   /   Right-click to cancel'
    or session.scatter and 'Scatter   /   Click to move the patrol   /   Right-click to cancel'
    or 'Formation   /   Click to move the center   /   Right-click to cancel',160,(R.mapOpen or RADIO.open) and 16 or 82,960,'center',1,0.9,0.6,1)
  return true
end
end
do  -- src/field/hvt.lua
-- ---------------------------------------------------------------------------
-- High value targets, as the old Recon flash game's (its ZSU-23 hunt:
-- missionHVT / missionHVTPhase / missionHVTCompletion, the zsuhint and
-- zsutrack clues and the zsu23 vehicle), for five targets:
--   FIND: with no HVT, a patrol map may hold a clue (chance: the intel
--     score, 10-90 %). Search it: that HVT is locked in until it is done.
--   FIX: each map then may hold a fix clue (intel score, 25-95 %): each one
--     searched is +25 %; at 100 % the target is fixed.
--   FINISH: the target is on every map from then on until it is destroyed
--     or killed: +25000 XP. Then the hunt starts again.
-- Targets:
--   zsu23 ..... ZSU-23-4: drives about the map knocking trees down, fires
--               23 mm bursts at Rangers it sees (640 px, flash 400 x 1.6)
--               and at any Huey within 2000 px (a burst can be a critical
--               hit: two bring it down). Explosives and air support only.
--   commander . a named VC Commander with his bodyguard
--   counter ... a Counter-LURP team of six that hunts the squad
--   cache ..... an ammunition cache, heavily guarded; blow it up
--   radio ..... a radio station, heavily guarded; blow it up
-- The intel folder's HVT tab shows the target and the steps (the ones not
-- done yet redacted). State: profile.reconHVT, profile.reconHVTDone.
-- ---------------------------------------------------------------------------
local H = { XP = 25000, ZSU_EYE = 640, ZSU_AA = 2000, ZSU_SPEED = 45 }
squad.HVT = H

local function rnd(a, b) return love.math.random(a, b) end
local function img(name) local i = rawget(_G, name) return type(i) == 'userdata' and i or nil end
local function pick(t) return t[rnd(1, #t)] end
local function hvtProfile() return session and session.profile end
local function score(p) return clamp(num(p and p.reconIntel, 50), 0, 100) end

-- ---- the targets -----------------------------------------------------------------
H.KINDS = {
  zsu23 = { title = 'ZSU-23-4 "Shilka"', pic = 'reconHVT_zsu', short = 'AA',
    clue = { img = 'reconHVT_casings', size = 26, name = 'pile of triple-A casings', r = 40,
      extras = { { 'reconHVT_casings', 30, 12, 22, 1.2 }, { 'reconHVT_casings', -24, 20, 20, 2.4 } } },
    fix = { img = 'reconHVT_tracks', size = 20, name = 'tracked vehicle trail', r = 70 } },
  commander = { title = 'Enemy commander', pic = 'reconVC5Stand', short = 'CO',
    clue = { img = 'reconHVT_satchel', size = 18, name = 'courier\'s satchel', r = 40,
      extras = { { 'reconHVT_papers', 34, 10, 18, .6 }, { 'reconHVT_paper', -26, 22, 20, 2.0 } } },
    fix = { img = 'reconHVT_papers', size = 20, name = 'bundle of orders', r = 40,
      extras = { { 'reconHVT_paper', 28, -8, 20, .9 }, { 'reconHVT_paper', -22, 18, 20, 2.6 } } } },
  counter = { title = 'Counter-LURP team', pic = 'reconVC7Stand', short = 'CL',
    clue = { img = 'reconHVT_papers', size = 20, name = 'landing zone sketches', r = 40,
      extras = { { 'reconStruct_camp_dead', 0, 0, 14 }, { 'reconHVT_paper', -30, 14, 20, 1.3 } } },
    fix = { img = 'reconHVT_paper', size = 22, name = 'tracker\'s notes', r = 40,
      extras = { { 'reconHVT_papers', 24, 16, 18, 2.1 } } } },
  cache = { title = 'Ammunition cache', pic = 'ammoCrateLargeClosed', short = 'AC',
    clue = { img = 'ammoCrateMedClosed', size = 10, name = 'stencilled ammunition crate', r = 40 },
    fix = { img = 'reconHVT_papers', size = 20, name = 'porter\'s supply ledger', r = 40,
      extras = { { 'reconHVT_paper', 26, 12, 20, 1.6 } } } },
  radio = { title = 'Radio station', pic = 'antena_roof', short = 'RS',
    clue = { img = 'reconStruct_relay_dead', size = 18, name = 'spool of cut field wire', r = 50 },
    fix = { img = 'reconHVT_paper', size = 22, name = 'signal log', r = 40,
      extras = { { 'reconHVT_papers', -24, 14, 18, 2.2 } } } },
}
H.ORDER = { 'zsu23', 'commander', 'counter', 'cache', 'radio' }

-- ---- names and files ---------------------------------------------------------------
local FAMILY = { 'Nguyen', 'Tran', 'Le', 'Pham', 'Hoang', 'Phan', 'Vu', 'Dang', 'Bui', 'Do', 'Ho', 'Ngo', 'Duong', 'Ly' }
local MIDDLE = { 'Van', 'Duc', 'Huu', 'Minh', 'Quang', 'Dinh', 'Ngoc' }
local GIVEN = { 'Thanh', 'Hung', 'Dung', 'Hai', 'Tuan', 'Son', 'Long', 'Cuong', 'Binh', 'Phuc', 'Lam', 'Thang', 'Khanh', 'Tam' }
local function person() return pick(FAMILY) .. ' ' .. pick(MIDDLE) .. ' ' .. pick(GIVEN) end
local UNITS = { 'the 9th VC Division', 'the 5th VC Division', 'the 7th NVA Division', 'Military Region 7',
  'the 274th VC Regiment', 'the 33rd NVA Regiment', 'the D445 Provincial Battalion', 'the 1st Bn, 101D Regiment' }
local CODE = function() return string.char(rnd(65, 90)) .. '-' .. rnd(10, 99) end

H.FILES = {
  zsu23 = {
    'An NVA air defence battalion has pushed a ZSU-23-4 into the area, call sign "%s". Its four radar-laid 23 mm '
      .. 'guns cover the infiltration routes and the landing zones; no Huey flying near it is safe. It moves at night '
      .. 'and hides under the canopy by day. Destroying it reopens the area to air-mobile operations.',
    'Signals intelligence places a ZSU-23-4 of %s in the AO. Two slicks and a Bird Dog are already put down to it. '
      .. 'The gun shifts position every few days to avoid air strikes. As long as it lives, every insertion is a gamble.',
  },
  commander = {
    '%s, %s of %s. A veteran of the war against the French, he plans the attacks in the province and keeps its '
      .. 'courier and supply cells together. The Front would need months to replace him.',
    '%s, %s of %s. He answers to COSVN for every ambush and every tax collection in the district, and his '
      .. 'couriers carry its orders. Remove him and the network goes deaf.',
  },
  counter = {
    'A counter-reconnaissance team of %s led by %s: picked men who watch the landing zones, read a team\'s trail '
      .. 'and fix it for the main force. Three of our teams lost in this area are put down to them.',
    'Hunter-killer team "%s" under %s, raised by %s to destroy allied recon teams. They move fast and light, '
      .. 'track by sign and by the sound of our helicopters, and they do not give up a trail.',
  },
  cache = {
    'Cache %s: a rear services depot of %s holding ammunition for months of operations - mortar and rocket '
      .. 'rounds, grenades and small arms ammunition carried down the trail. A security company guards it. '
      .. 'Destroying it starves the next offensive.',
    'Depot %s of %s, dug into the jungle and fed by porter columns. Enough munitions for a regiment\'s '
      .. 'offensive. Heavily defended: bunkers, trenches and a standing guard.',
  },
  radio = {
    'Signal station %s: the link between %s and its battalions, and its relay to COSVN. Guarded by a security '
      .. 'company. Silence it and the enemy is deaf and blind for weeks.',
    'Radio station %s of %s. Its traffic sets the timing of every attack in the province. Heavily defended, '
      .. 'with bunkers and trenches round the antenna.',
  },
}

function H.newFile(kind)
  local f, unit = H.FILES[kind], pick(UNITS)
  if kind == 'zsu23' then
    local callsign = pick({ 'Iron Hammer', 'Red River', 'Thunder 7', 'Song Lam 2', 'Dragon Eye' })
    return 'ZSU-23-4 "' .. callsign .. '"', rnd(1, 2) == 1 and string.format(f[1], callsign) or string.format(f[2], unit)
  elseif kind == 'commander' then
    local name = person()
    local rank = pick({ 'Senior Colonel', 'Lieutenant Colonel', 'Major', 'Political Commissar' })
    local role = pick({ 'commander', 'deputy commander', 'chief of operations', 'political officer' })
    return rank .. ' ' .. name, string.format(pick(f), rank .. ' ' .. name, role, unit)
  elseif kind == 'counter' then
    local leader = 'Captain ' .. person()
    local team = pick({ 'K-3', 'Tiger 5', 'Night Hunter', 'Doan 12', 'Black Ghost' })
    if rnd(1, 2) == 1 then return 'Counter-LURP team ' .. team, string.format(f[1], 'six men', leader) end
    return 'Counter-LURP team ' .. team, string.format(f[2], team, leader, unit)
  elseif kind == 'cache' then
    local c = CODE()
    return 'Ammunition cache ' .. c, string.format(pick(f), c, unit)
  else
    local c = CODE()
    return 'Radio station ' .. c, string.format(pick(f), c, unit)
  end
end

-- ---- placing things -------------------------------------------------------------------
local function spot(r, away, ax, ay)
  for _ = 1, 60 do
    local x, y = rnd(600, R.mapW - 600), rnd(600, R.mapH - 600)
    local ok = not (JUNGLE.wet and JUNGLE.wet(x, y, r + 60))
    if ok and ax and (x - ax) ^ 2 + (y - ay) ^ 2 < away * away then ok = false end
    if ok then return x, y end
  end
end

local function clueSite(p, kind, which, lzx, lzy)
  local k = H.KINDS[kind]
  local c = k[which]
  local x, y = spot(c.r, 900, lzx, lzy)
  if not x then return end
  local def = { kind = 'hvtClue', img = c.img, size = c.size, r = c.r, name = c.name, abbr = '?', intel = 2,
    range = 900, extras = c.extras, nomap = true }
  def.onSearch = function(s, a) H.searched(kind, which, a) end
  return squad.STRUCT.addSite(p, def, x, y, love.math.random() * math.pi * 2)
end

function H.searched(kind, which, a)
  local p = hvtProfile()
  if not p then return end
  local who = tostring(a and a.name or 'A Ranger')
  local k = H.KINDS[kind]
  local h = p.reconHVT
  if which == 'clue' then
    if h then R.topNote(who .. ' searched the ' .. k.clue.name .. '. Nothing new.') return end
    local name, file = H.newFile(kind)
    p.reconHVT = { kind = kind, name = name, file = file, phase = 1, fix = 0, clue = k.clue.name, day = num(p.reconDays, 365) }
    R.topNote(string.format('%s found a %s: %s is operating in the area. HVT acquired!! Find more clues on your next patrols.',
      who, k.clue.name, name))
    playSound('reconIntelFound')
  elseif h and h.kind == kind and h.phase == 1 then
    h.fix = math.min(100, num(h.fix, 0) + 25)
    if h.fix >= 100 then
      h.phase = 2
      R.topNote(who .. ' studied the ' .. k.fix.name .. '. ' .. h.name .. ' is FIXED: it will be in your AO on your next mission.')
      playSound('reconIntelFound')
    else
      R.topNote(string.format('%s studied the %s. Fix phase %d%% complete.', who, k.fix.name, h.fix))
      playSound('reconTrackFound')
    end
  else
    R.topNote(who .. ' searched the ' .. (which == 'fix' and k.fix.name or k.clue.name) .. '. Nothing new.')
  end
end

-- the mission's HVT things (after the enemy force is placed)
function H.spawn(field, lzx, lzy)
  H.zsu, H.team, H.target, H.done = nil, nil, nil, nil
  local p = hvtProfile()
  if not p then return end
  local h = p.reconHVT
  local roll = rnd(0, 99)
  if not h then
    if roll < clamp(score(p), 10, 90) then
      local kind = pick(H.ORDER)
      clueSite(field, kind, 'clue', lzx, lzy)
      log('HVT clue on the map: ' .. kind)
    end
  elseif h.phase == 1 then
    if roll < clamp(score(p), 25, 95) then
      clueSite(field, h.kind, 'fix', lzx, lzy)
      log('HVT fix clue on the map: ' .. h.kind)
    end
  elseif h.phase == 2 then
    H.target = h.kind
    local ok, err = pcall(H['spawn_' .. h.kind], field, lzx, lzy, h)
    if not ok then log('HVT not placed: ' .. tostring(err)) end
  end
end

-- the target is gone
function H.complete(how)
  local p = hvtProfile()
  local h = p and p.reconHVT
  if not h or H.done then return end
  H.done = { kind = h.kind, name = h.name }
  p.reconHVTDone = p.reconHVTDone or {}
  table.insert(p.reconHVTDone, { kind = h.kind, name = h.name, day = num(p.reconDays, 365) })
  p.reconHVT = nil
  R.topNote('HVT ELIMINATED: ' .. h.name .. (how and (' ' .. how) or '') .. '!! +' .. H.XP .. ' XP')
  playSound('reconIntelFound')
end

-- ---- commander and counter team ------------------------------------------------------
local function farSpot(lzx, lzy, r)
  local x, y = spot(r or 200, 2200, lzx, lzy)
  return x or rnd(800, R.mapW - 800), y or rnd(800, R.mapH - 800)
end

function H.spawn_commander(field, lzx, lzy, h)
  local x, y = farSpot(lzx, lzy)
  local ids = { 'commander' }
  for i = 1, rnd(4, 6) do ids[#ids + 1] = (i <= 2) and 'mfvc' or pick({ 'mfvc', 'nva', 'rfvc' }) end
  local _, made = squad.VC.spawnGroup(x, y, #ids, true, nil, 120, ids)
  -- The first slot is the named target even on a sapper replacement.
  local leader=made and made[1]
  if leader then
    leader.reconHVT,leader.name,leader.trackName=true,h.name,h.name
  end
  log('HVT commander placed with ' .. (#ids - 1) .. ' guards.')
end

function H.spawn_counter(field, lzx, lzy, h)
  local x, y = farSpot(lzx, lzy)
  local ids = {}
  for i = 1, 6 do ids[i] = 'counter' end
  local _, made = squad.VC.spawnGroup(x, y, 6, false, { lzx or x, lzy or y }, 150, ids)
  H.team = {}
  for _, s in ipairs(made or {}) do s.reconHVT = true H.team[#H.team + 1] = s end
  H.huntT = 30
  log('HVT counter-LURP team placed: ' .. #H.team .. ' men.')
end

-- ---- cache and radio station: sites, heavily defended -------------------------------------
local function defend(x, y, n)
  local left = n
  while left > 0 do
    local k = math.min(left, rnd(3, 5))
    local a, d = love.math.random() * math.pi * 2, rnd(80, 320)
    squad.VC.spawnGroup(x + math.cos(a) * d, y + math.sin(a) * d, k, true, nil, 90)
    left = left - k
  end
end

local function site(field, def, lzx, lzy)
  local x, y = farSpot(lzx, lzy, def.r)
  local s = squad.STRUCT.addSite(field, def, x, y, love.math.random() * math.pi * 2)
  -- trenches round it, facing out
  for i = 1, 2 do
    local a = love.math.random() * math.pi * 2
    local tx, ty = x + math.cos(a) * 330, y + math.sin(a) * 330
    local horiz = math.abs(math.cos(a)) < 0.7
    squad.STRUCT.addSite(field, { kind = 'trench', img = 'trench', size = 10, r = 110, cover = 'trench', name = 'trench',
      abbr = 'T', range = 1600, nomap = true, horiz = horiz }, tx, ty, horiz and math.pi / 2 or 0)
  end
  defend(x, y, rnd(12, 16) + math.floor(num(R.vcHeat, 0) / 20))
  return s
end

function H.spawn_cache(field, lzx, lzy, h)
  local parts=squad.STRUCT.cacheParts(false,1.45)
  parts[#parts+1]={'sandBags',0,-130,10,0}
  parts[#parts+1]={'sandBags',0,140,10,0}
  site(field, { kind = 'hvtCache', img = 'reconAmmoCrates', dead = 'crate1_destroyed', size = 6.4*1.45, r = 140,
    name = h.name:gsub('^%u', string.lower), abbr = 'AC', hp = 120, cover = { 90, 40 }, rubble = 20, range = 1400,
    clearR = 220, intel = 3,
    extras = parts,
    onDestroy = function(p, s)
      for i = 1, 3 do
        squad.STRUCT.queue[#squad.STRUCT.queue + 1] = { tag = i == 1 and 'bombExplosion' or 'tntExplosion',
          x = s.x + rnd(-80, 80), y = s.y + rnd(-80, 80), t = 0.2 + i * 0.35 }
      end
      H.complete('(the cache went up)')
    end }, lzx, lzy)
end

function H.spawn_radio(field, lzx, lzy, h)
  site(field, { kind = 'hvtRadio', img = 'antena_roof', dead = 'antena_destroyed', size = 26, r = 130,
    name = h.name:gsub('^%u', string.lower), abbr = 'RS', hp = 100, cover = { 60, 30 }, rubble = 10, range = 1600,
    clearR = 240, intel = 3,
    extras = { { 'antena_floor', 0, 0, 14, 0 }, { 'reconStruct_relay', 110, 40, 10, .5, 'reconStruct_relay_dead' },
      { 'reconStruct_bunker', -100, 70, 18, -.3, 'reconStruct_bunker_dead' }, { 'sandBags', 60, -110, 10, .2 },
      { 'sandBags', -70, -100, 10, -.4 } },
    onDestroy = function(p, s) H.complete('(the station is off the air)') end }, lzx, lzy)
end

-- ---- deaths --------------------------------------------------------------------------
function H.died(p, s)
  if not s.reconHVT or H.done then return end
  if H.target == 'commander' then
    H.complete('(killed)')
  elseif H.target == 'counter' and H.team then
    for _, m in ipairs(H.team) do
      if num(m.dead, 0) == 0 and num(m.health, 1) > 0 then
        R.topNote('Counter-LURP team member down.')
        return
      end
    end
    H.complete('(the whole team is dead)')
  end
end

-- ---- the ZSU-23-4 -------------------------------------------------------------------------
function H.spawn_zsu23(field, lzx, lzy, h)
  local x, y = farSpot(lzx, lzy, 120)
  H.zsu = { x = x, y = y, rot = love.math.random() * math.pi * 2, hp = 300, maxHp = 300, cool = 3, flags = 0,
    name = h.name, wait = 0 }
end

local function zsuWaypoint(z)
  for _ = 1, 30 do
    local a, d = love.math.random() * math.pi * 2, rnd(600, 2200)
    local x, y = clamp(z.x + math.cos(a) * d, 500, R.mapW - 500), clamp(z.y + math.sin(a) * d, 500, R.mapH - 500)
    local dry = true
    for k = 1, 10 do
      local t = k / 10
      if JUNGLE.wet and JUNGLE.wet(z.x + (x - z.x) * t, z.y + (y - z.y) * t, 70) then dry = false break end
    end
    if dry then return x, y end
  end
end

function H.vehicleHit(p, t, dmg)
  t.health = num(t.health, 0) - dmg
  if type(spawnBlood) == 'function' then pcall(spawnBlood, t) end
  if t.health <= 0 then
    if type(death) == 'function' then pcall(death, t) end
  else
    t.pinned, t.state, t.stateTimer = 1, 'pinned', 3
  end
end

function H.zsuUpdate(p, dt)
  local z = H.zsu
  if not z or z.dead then return end
  z.cool = z.cool - dt
  z.flash = math.max(0, num(z.flash, 0) - dt)
  z.seenT = math.max(0, num(z.seenT, 0) - dt)
  -- target: a Huey in reach, else a Ranger it sees
  local tx, ty, kind, who
  if HELI.active and HELI.phase ~= 'crash' and (HELI.x - z.x) ^ 2 + (HELI.y - z.y) ^ 2 < H.ZSU_AA * H.ZSU_AA then
    tx, ty, kind = HELI.x, HELI.y, 'air'
  else
    local bd
    for _, a in ipairs(squad.VC.alive(p)) do
      if not a.reconCarriedBy then
        local d2 = (a.x - z.x) ^ 2 + (a.y - z.y) ^ 2
        if d2 < H.ZSU_EYE * H.ZSU_EYE and (not bd or d2 < bd) and squad.VC.sees(z.x, z.y, a.x, a.y) then
          tx, ty, kind, who, bd = a.x, a.y, 'ground', a, d2
        end
      end
    end
  end
  if tx then
    -- stop, swing onto the target, fire bursts
    local want = math.atan2(ty - z.y, tx - z.x)
    z.rot = HELI.turnToward(z.rot, want, 1.2 * dt)
    if z.cool <= 0 and math.abs(HELI.angleDiff(z.rot, want)) < 0.2 then
      z.cool = rnd(30, 60) / 10
      z.flash, z.tx, z.ty = 0.35, tx, ty
      HELI.loudAt('reconZsuFire', z.x, z.y, 1)
      if kind == 'air' then
        if rnd(1, 100) <= 35 then HELI.critical(p) end
        HELI.soundAt('metalHit' .. rnd(1, 6), HELI.x, HELI.y, 0.9)
      else
        for _, a in ipairs(squad.VC.alive(p)) do
          if (a.x - tx) ^ 2 + (a.y - ty) ^ 2 < 90 * 90 and rnd(1, 100) <= 45 then H.vehicleHit(p, a, rnd(20, 60)) end
        end
      end
    end
    return
  end
  -- drive: to a waypoint, flattening the trees in the way
  if not z.wx or z.wait > 0 then
    z.wait = math.max(0, z.wait - dt)
    if z.wait <= 0 then
      z.wx, z.wy = zsuWaypoint(z)
      if not z.wx then z.wait = 5 end
    end
    return
  end
  local dx, dy = z.wx - z.x, z.wy - z.y
  local d = math.sqrt(dx * dx + dy * dy)
  if d < 10 then z.wx, z.wait = nil, rnd(5, 20) return end
  local want = math.atan2(dy, dx)
  z.rot = HELI.turnToward(z.rot, want, 0.8 * dt)
  if math.abs(HELI.angleDiff(z.rot, want)) < 0.4 then
    local step = math.min(d, H.ZSU_SPEED * dt)
    z.x, z.y = z.x + math.cos(z.rot) * step, z.y + math.sin(z.rot) * step
  end
  z.treeT = num(z.treeT, 0) - dt
  if z.treeT <= 0 then
    z.treeT = 0.4
    local near = JUNGLE.jquery({ JUNGLE.vgrid, JUNGLE.ggrid }, { { z.x - 90, z.y - 90, z.x + 90, z.y + 90 } }, {})
    local fell = false
    for _, o in ipairs(near) do
      if not o.dead and (o.kind == 'tree' or o.kind == 'fern') and (o.x - z.x) ^ 2 + (o.y - z.y) ^ 2 < 75 * 75 then
        o.dead, o.fallAngle = true, z.rot
        if JUNGLE.wreckQueue then JUNGLE.wreckQueue[#JUNGLE.wreckQueue + 1] = o end
        fell = true
      end
    end
    if fell then JUNGLE.lastWin = nil end
  end
end

-- blasts (from squad.STRUCT.blast): only explosives hurt it
function H.blast(p, x, y, reach, e)
  local z = H.zsu
  if not z or z.dead then return end
  local r = reach + 60
  if (z.x - x) ^ 2 + (z.y - y) ^ 2 > r * r then return end
  z.hp = z.hp - (num(e.atDamage, 0) + num(e.blastDamage, 0) * 0.5)
  if z.hp <= 0 then
    z.dead = true
    if R.mission then R.mission.assets=num(R.mission.assets,0)+1 end
    p.deco = p.deco or {}
    p.deco[#p.deco + 1] = { name = 'reconHVT_zsu_dead', x = z.x, y = z.y, size = 16, rotation = z.rot + math.pi / 2, imunity = 1 }
    squad.STRUCT.queue[#squad.STRUCT.queue + 1] = { tag = 'tntExplosion', x = z.x, y = z.y, t = 0.2 }
    H.complete('(destroyed)')
  end
end

function H.update(p, dt)
  if rawget(_G, 'pause') == 1 then return end
  dt = math.min(dt or 0, 0.05)
  pcall(H.zsuUpdate, p, dt)
  -- the counter team keeps after the squad
  if H.team and not H.done then
    H.huntT = num(H.huntT, 30) - dt
    if H.huntT <= 0 then
      H.huntT = 45
      local list = squad.VC.alive(p)
      local a = list[rnd(1, math.max(1, #list))]
      if a then
        for _, s in ipairs(H.team) do
          if s.vc and num(s.dead, 0) == 0 and (s.vc.mode == 'patrol' or s.vc.mode == 'guard' or s.vc.mode == 'go') then
            s.vc.mode, s.vc.t, s.vc.gx, s.vc.gy = 'go', 120, a.x + rnd(-300, 300), a.y + rnd(-300, 300)
          end
        end
      end
    end
  end
end

function H.drawWorld()
  local z = H.zsu
  if not z or z.dead or num(z.seenT, 0) <= 0 then return end
  local g = love.graphics
  local i = rawget(_G, 'reconHVT_zsu')
  if type(i) ~= 'userdata' then return end
  pcall(function() i:setFilter('linear', 'linear') end)
  local k = 1.6
  g.setColor(0, 0, 0, 0.3)
  g.draw(i, z.x + 8, z.y + 8, z.rot + math.pi / 2, k, k, i:getWidth() / 2, i:getHeight() / 2)
  g.setColor(1, 1, 1, 1)
  g.draw(i, z.x, z.y, z.rot + math.pi / 2, k, k, i:getWidth() / 2, i:getHeight() / 2)
  if num(z.flash, 0) > 0 and z.tx then
    local fx, fy = z.x + math.cos(z.rot) * 120, z.y + math.sin(z.rot) * 120
    local mf = rawget(_G, 'muzzleFlash' .. rnd(1, 5))
    if type(mf) == 'userdata' then g.draw(mf, fx, fy, z.rot, 1, 1, 0, mf:getHeight() / 2) end
    g.setColor(1, 0.85, 0.4, 0.6)
    g.setLineWidth(1.5)
    for n = 1, 4 do g.line(fx, fy, z.tx + rnd(-40, 40), z.ty + rnd(-40, 40)) end
    g.setLineWidth(1)
  end
  g.setColor(1, 1, 1, 1)
end

-- M map: the ZSU while it is seen
function H.mapList()
  local z = H.zsu
  if z and not z.dead and num(z.seenT, 0) > 0 then return { { x = z.x, y = z.y, abbr = 'AA', full = 'ZSU-23-4 (HVT)' } } end
  return {}
end

function H.hud(g, p, mx, my)
  local z = H.zsu
  if not z or z.dead or num(z.seenT, 0) <= 0 then return false end
  local x, y = squad.VC.mouseWorld(p, mx, my)
  if (x - z.x) ^ 2 + (y - z.y) ^ 2 > 110 * 110 then return false end
  g.setFont(font(13))
  outlinedText(g, string.format('%s (HVT): armour %d / %d. Explosives and air support only.', z.name,
    math.max(0, math.floor(z.hp)), z.maxHp), clamp(mx + 16, 4, 942), clamp(my - 40, 4, 600), 330, 'left', 0.98, 0.88, 0.57, 1)
  return true
end
end
do  -- src/field/firebase.lua
-- recon.swf spawnFireBase. Layout coordinates are relative to the command table.
local FB={}
squad.FIREBASE=FB
local names={sandBagWall='sandbag wall',sandbags='sandbag position',generator='generator',
 chair1='chair',chair2='chair',barrel1='barrel',barrel2='barrel',crateAmmo='ammunition crate',
 stretcher='stretcher',tentage='tent',commandTable='command table',garbonzomc2='field equipment'}

function FB.layout(rng)
  local layout={}
  local function put(k,x,y,a)
    layout[#layout+1]={key=k,x=x,y=y,rot=math.rad(a)}
  end
  local function flashRoll(n) return rng:random(0,n-1) end
  local function scatter(k,d) put(k,flashRoll(2*d)-d,flashRoll(2*d)-d,flashRoll(360)) end
  -- Flash rolls until the first miss, separately for each type of equipment.
  while flashRoll(100)<20 do scatter('garbonzomc2',200) end
  put('sandBagWall',-120.5,-236.2,90)
  put('sandBagWall',9.5,-236.2,90)
  put('sandBagWall',139.5,-236.2,90)
  put('sandBagWall',-138.5,246.8,90)
  put('sandBagWall',-8.5,246.8,90)
  put('sandBagWall',121.5,246.8,90)
  put('sandBagWall',-276.6,-133.5,0)
  put('sandBagWall',-276.6,-3.5,0)
  put('sandBagWall',-276.6,126.5,0)
  put('sandBagWall',277.1,-126.5,0)
  put('sandBagWall',277.1,3.5,0)
  put('sandBagWall',271.1,133.5,0)
  put('sandbags',-236.8,-229.9,495)
  put('sandbags',239.9,-233.1,225)
  put('sandbags',-239.3,233.1,405)
  put('sandbags',237.4,229.9,315)
  scatter('generator',200)
  for i=1,4 do scatter('chair'..(1+flashRoll(2)),50) end
  local function count(chance)
   local n=0
   while flashRoll(100)<chance do n=n+1 end
   return n
  end
  for i=1,count(25) do scatter('barrel'..(1+flashRoll(2)),200) end
  for i=1,count(25) do scatter('crateAmmo',200) end
  for i=1,count(20) do scatter('stretcher',200) end
  for i=0,math.min(5,count(25))-1 do put('tentage',150,-(300+i*70),90) end
  put('commandTable',0,0,flashRoll(360))
  return layout
end

-- Include the full sandbag line and the four diagonal emplacements.
function FB.inside(o,t)
  local dx,dy=math.abs(t.x-o.x),math.abs(t.y-o.y-5)
  return dx<=304 and dy<=271 and dx+dy<=534
end

function FB.build(p,o,layout)
  local parts={}
  for _,item in ipairs(layout) do
    local k=item.key
    local def={kind=k,["img"]='reconFB_'..k,name=names[k],size=10,nomap=true,grouped=true,r=36}
    if k=='sandBagWall' or k=='sandbags' then
      def.r,def.hp,def.dead= k=='sandBagWall' and 65 or 48,100,def.img..'_dead'
      def.cover={48,51}
      if k=='sandbags' then def.size=9.97 end
      if k=='sandBagWall' then
        def.horiz=item.rot~=0
        def.coverRect={132,54}
      end
    elseif k=='garbonzomc2' then def.size=8.74
    elseif k=='tentage' then def.r=72 end
    parts[#parts+1]=squad.STRUCT.addSite(p,def,o.x+item.x,o.y+item.y,item.rot)
  end
  return parts
end

-- Assign the four corners and four side centres first. Support troops take
-- the remaining panels, then stagger along the longer straight sections.
function FB.stations(q)
  local slots,extra={},{}
  local function addStation(list,s,shift)
    local dx,dy=s.x-q.site.x,s.y-q.site.y
    local a=math.atan2(dy,dx)
    local x,y=s.x-12*math.cos(a),s.y-12*math.sin(a)
    if s.kind=='sandbags' then
      x,y=x-shift*math.sin(a),y+shift*math.cos(a)
    elseif s.horiz then x=x+shift else y=y+shift end
    list[#list+1]={x=x,y=y,rot=a-math.pi/2,['section']=s}
  end
  for _,s in ipairs(q.posts) do
    if s.cover then
      local primary=s.kind=='sandbags' or math.min(math.abs(s.x-q.site.x),math.abs(s.y-q.site.y))<50
      addStation(primary and slots or extra,s,0)
    end
  end
  for _,slot in ipairs(extra) do slots[#slots+1]=slot end
  for _,shift in ipairs({-43,43}) do
    for _,s in ipairs(q.posts) do
      if s.kind=='sandBagWall' then addStation(slots,s,shift)
      elseif s.kind=='sandbags' then addStation(slots,s,shift*.8) end
    end
  end
  return slots
end

function FB.replacement(s)
  local q=squad.OPS.main
  if not q or not q.stations then return end
  local occupied={}
  for _,other in ipairs(q.men) do
    if other.vc.station and num(other.dead,0)==0 and other.health>0 then occupied[other.vc.station]=true end
  end
  local nearestSlot,best=nil,math.huge
  for _,slot in ipairs(q.stations) do
    if not occupied[slot] and not slot.section.destroyed then
      local d=(s.x-slot.x)^2+(s.y-slot.y)^2
      if d<best then nearestSlot,best=slot,d end
    end
  end
  return nearestSlot
end

function FB.steer(s,v,dt)
  if num(s.pinned,0)~=0 then return end
  local slot=v.station
  s.targetx,s.targety=slot.x,slot.y
  -- Native aiming and firing control the weapon once a target is acquired.
  if (s.x-slot.x)^2+(s.y-slot.y)^2>16^2 or s.state=='aim' or s.state=='fire'
    or s.state=='proneAim' or s.state=='proneFire' then return end
  local x,y
  if v.mode=='react' and v.after then x,y=v.after[2],v.after[3]
  elseif v.mode=='noise' then x,y=v.gx,v.gy
  elseif v.mode=='fight' then x,y=v.lastx,v.lasty end
  local angle,rate
  if x and y and (x~=s.x or y~=s.y) then
    angle,rate=math.atan2(y-s.y,x-s.x)-math.pi/2,squad.VC.TURN.noise
  else
    v.lookT=num(v.lookT,0)-dt
    if v.lookT<=0 or not v.look then
      v.lookT=love.math.random(5,12)
      v.look=slot.rot+math.rad(love.math.random(-28,28))
    end
    angle,rate=v.look,squad.VC.TURN.guard
  end
  s.rotation=s.rotation+clamp(HELI.angleDiff(angle,s.rotation),-rate*dt,rate*dt)
end
end
do  -- src/field/objectives.lua
-- Per-sortie state only. The board stores the seed and contract, never field references.
local O = {}
squad.OPS = O
function O.foot()
  local k=R.objective and R.objective.kind
  return k=='breach' or k=='drop' or k=='wire'
end
function O.edge(north)
  local rng=love.math.newRandomGenerator(num(R.objective.seed,1)%2147483646+(north and 79 or 71))
  local y=R.mapH*(north and .03 or .97)
  for i=1,100 do
    local x=rng:random(500,R.mapW-500)
    if not JUNGLE.wet or not JUNGLE.wet(x,y,145) then return x,y end
  end
  return R.mapW/2,y
end
local function dist(a,b) return (a.x-b.x)^2+(a.y-b.y)^2 end
local function live(t) return t and num(t.health,0)>0 and num(t.dead,0)==0 end
local function present(t) return live(t) and t.health>=squad.MED.DOWN and not t.reconAboard
  and not t.reconCarriedBy and not t.reconExtracted and not t.reconEvacuated end
local function walkOut(p,q,allies,dt)
  local function evacuate(a)
    if not a then return end
    a.reconExtracted,a.selected=true,false
    for i,t in ipairs(p.deployedTroops) do
      if t==a then table.remove(p.deployedTroops,i) break end
    end
  end
  for _,a in ipairs(allies) do
    if present(a) and dist(a,R.mainLZ)<=230^2 then
      if a.reconCarry then evacuate(squad.MED.release(p,a,false)) end
      evacuate(a)
      if not q.exitTime then
        q.exitTime,q.done=30,true
        R.topNote('First man across. Thirty seconds to get everyone through!')
      end
    end
  end
  if q.exitTime then
    q.exitTime=q.exitTime-dt
    if q.exitTime<=0 or #squad.VC.alive(p)==0 then pendingLeave=true end
  end
end
local function nearest(list,o,r)
  local best,d=nil,r*r
  for _,a in ipairs(list) do
    if present(a) and dist(a,o)<=d then best,d=a,dist(a,o) end
  end
  return best
end
local function finish(q,failed)
  if q.done or q.failed then return end
  q.failed,q.done=failed or false,not failed
end
-- In fixed-size mission groups, specialists replace line infantry.
local function fixedComposition(n)
  local ids=squad.VC.composition(n)
  while #ids>n do table.remove(ids,1) end
  return ids
end
local function troopGroup(x,y,n,goal,ids)
  local _,men=squad.VC.spawnGroup(x,y,n,not goal,goal and {goal.x,goal.y},90,ids)
  return men
end
local function image(g,key,x,y,width,angle)
  local im=rawget(_G,key)
  if not im then return end
  local w,h=im:getDimensions()
  g.setColor(1,1,1,1)
  g.draw(im,x,y,angle or 0,width/w,width/w,w/2,h/2)
end
local art={pilot={'crash',205},pow={'camp',150},drop={'cache',56},
 peril={'camp',115},phoenix={'camp',90},wire={'relay',55}}
local function drawSite(o,g)
  local k,x,y=o.kind,o.x,o.y
  g.push('all')
  if k=='scout' then
    local feature=({'reconStruct_mound','reconStruct_ruins','reconStruct_camp','reconStruct_mound'})[o.task.goal]
    image(g,feature,x,y,120)
  elseif k=='wire' then
    g.setColor(.1,.09,.07,1) g.setLineWidth(3) g.line(x-160,y-42,x,y,x+150,y+30)
  elseif k=='bda' then
    image(g,o.craterArt,x,y,190,o.angle)
  end
  if k=='village' and o.task.informant and not o.task.informant.dead then
    g.setColor(1,.86,.33,1) g.circle('line',o.task.informant.x,o.task.informant.y,18)
  end
  if art[k] then image(g,'reconStruct_'..art[k][1],x,y,art[k][2]) end
  if (k=='pow' or k=='pilot') and not o.searched then
    for i=1,(k=='pilot' and 1 or 3) do
      image(g,'reconPOW_idle',x+(k=='pilot' and 0 or (i-2)*37),y+36,36,.3*i)
    end
  end
  g.setColor(.98,.83,.32,.94) g.setLineWidth(2)
  if not o.firebase then g.circle('line',x,y,o.search and 32 or o.zone) end
  g.setFont(font(13))
  g.printf(o.label..(o.search and (o.searched and ' / checked' or ' / click nearby') or ''),x-150,y-(o.firebase and 284 or 55),300,'center')
  g.pop()
end
local function mark(o,g,x,y)
  g.push('all') g.setColor(.36,.09,.04,1) g.setLineWidth(2)
  g.circle('line',x,y,6) g.setFont(font(12)) g.print('P',x+6,y-9) g.pop()
end
local function rescue(q,a,o)
  q.escorts={}
  for i=1,q.kind=='pilot' and 1 or 3 do
    q.escorts[i]={x=o.x+(q.kind=='pilot' and 0 or (i-2)*37),y=o.y+36,leader=a,hp=100,
      reconSurvivor=true,name=q.kind=='pilot' and 'Pilot' or 'POW '..i,angle=.3*i}
  end
  R.topNote('Escort survivors to the LZ. Select a nearby Ranger and click a survivor to carry him.')
end
local function inspect(o,a)
  local q=o.task
  if q.kind=='pilot' or q.kind=='pow' then rescue(q,a,o) return end
  q.count=q.count+1
  if q.count>=q.goal then finish(q) end
end
local function place(q,k)
  local radius=q.layout and 415 or (k=='bda' and 495 or 220)
  local x,y
  local rng=O.rng
  for n=1,250 do
    x,y=rng:random(850,R.mapW-850),rng:random(1100,R.mapH-1100)
    if k=='bda' and q.site then
      local a=q.phase+2*math.pi*(#q.sites-1)/(q.goal-1)+rng:random(-13,13)*math.pi/180
      local r=rng:random(260,350)
      x,y=q.site.x+r*math.cos(a),q.site.y+r*math.sin(a)
      break -- the first site reserved the entire strike area
    end
    if k=='breach' then
      -- Skip one actual interior post, even when the random point falls between posts.
      local last=math.floor((R.mapW-900)/1050)
      x=500+1050*clamp(math.floor((x-500)/1050+.5),1,last-1)
      y=math.floor(R.mapH*.5)
    end
    local pos={x=x,y=y}
    local ok=dist(pos,R.mainLZ)>(k=='bda' and 1600 or 1250)^2
      and not (JUNGLE.wet and JUNGLE.wet(x,y,(q.layout or k=='bda') and radius or 100))
    for _,s in ipairs(O.sites) do if dist(pos,s)<1100^2 then ok=false end end
    for _,s in ipairs(squad.STRUCT.live) do if dist(pos,s)<(s.r+radius)^2 then ok=false end end
    if ok and q.layout then
      for _,part in ipairs(q.layout) do
        if part.key=='tentage' then
          local tent={x=x+part.x,y=y+part.y}
          if JUNGLE.wet and JUNGLE.wet(tent.x,tent.y,80) then ok=false end
          for _,s in ipairs(squad.STRUCT.live) do if dist(tent,s)<(s.r+80)^2 then ok=false end end
        end
      end
    end
    if ok then break end
  end
  if k=='village' then
    for _,s in ipairs(squad.STRUCT.live) do
      if s.village then x,y,q.village=s.x,s.y,s break end
    end
  end
  if not q.village and squad.STRUCT.clearObjective then
    squad.STRUCT.clearObjective(x,y,q.layout and radius or 140)
    if q.layout then
      for _,part in ipairs(q.layout) do
        if part.key=='tentage' then squad.STRUCT.clearObjective(x+part.x,y+part.y,80) end
      end
      JUNGLE.lastWin=nil
      if JUNGLE.rebuildMapPoints then JUNGLE.rebuildMapPoints() end
    end
  end
  local search=k=='pilot' or k=='pow' or k=='wire' or k=='bda' or k=='drop'
  local o={x=x,y=y,task=q,kind=k,label=BOARD.typeName(k),search=search,zone=220}
  if k=='village' and q.village then
    q.informant=q.village.village.people[1]
    o.zone=350
  end
  if k=='breach' then o.label='Gap' o.zone=320 end
  if k=='scout' then o.label=({'High ground','Firebase site','Staging area','Relay site'})[q.goal] end
  if k=='bda' then
    o.label='Impact '..(#q.sites+1)
    o.craterArt='reconStruct_crater'..(1+(q.firstArt+#q.sites)%2)
    o.angle=math.rad(rng:random(0,359))
    if rng:random(1,100)<=40 then
      local unit=squad.VC.units[rng:random(1,3)]
      local a=math.rad(rng:random(0,359))
      local body={tag=unit.tag,x=x+112*math.cos(a),y=y+112*math.sin(a)}
      squad.STRUCT.addBody(currentPlayer(),body,math.rad(rng:random(0,359)))
    end
  end
  O.sites[#O.sites+1]=o
  q.sites[#q.sites+1]=o
  squad.SPOT.register(o,{kind='objective',range=1100,searchable=search,clickR=50,radius=110,
    draw=drawSite,map=mark,onSearch=inspect,onReveal=function()
      R.topNote(o.label..' located in '..sectorName(x,y)..(search and '. Move close and click the ring.' or '.'))
      if q.village then squad.SPOT.reveal(q.village) end
      if q.posts then squad.STRUCT.showGroup(currentPlayer(),q.posts) end
    end})
  return o
end
-- A separate AI fireteam. Only the player's chalk belongs in session.refs.
local function fireteam(p,o)
  local team={}
  for i=1,4 do
    local a={}
    createAlliedSoldier(a)
    weaponCreator(a.weapon,'m16')
    a.playerControlled,a.npc,a.selected,a.faction=0,1,false,'allied'
    a.shortcut,a.health,a.maxHealth,a.morale,a.maxMorale=0,100,100,100,100
    a.x,a.y=o.x+(i%2==0 and 58 or -58),o.y+(i>2 and 58 or -58)
    a.targetx,a.targety=a.x,a.y
    a.reconRelief={x=a.x,y=a.y}
    p.deployedTroops[#p.deployedTroops+1]=a
    team[i]=a
  end
  return team
end
-- Let native allied infantry scan, aim and fire. Only override their movement orders.
local function defendTeam(q)
  local survivors=0
  for _,a in ipairs(q.relief) do
    if live(a) then
      survivors=survivors+1
      a.targetx,a.targety=a.reconRelief.x,a.reconRelief.y
    end
  end
  if survivors==0 then finish(q,true) end
end
-- Native AI controls the two contacts. Only constrain movement to the meeting.
local function meetingTeam(p,o)
  local team={}
  for i,name in ipairs({'CIA agent','District chief'}) do
    local a={}
    createAlliedSoldier(a)
    weaponCreator(a.weapon,squad.agentWeapon(O.rng:random(1,100)))
    a.name,a.tag,a.skill=name,'reconAgent',40
    a.playerControlled,a.npc,a.selected,a.faction=0,1,false,'allied'
    a.shortcut,a.health,a.maxHealth,a.morale,a.maxMorale=0,100,100,100,100
    a.x,a.y=o.x+(i==1 and -36 or 36),o.y+36
    a.targetx,a.targety=a.x,a.y
    a.reconRelief={x=a.x,y=a.y}
    a.reconMeeting=true
    p.deployedTroops[#p.deployedTroops+1]=a
    team[i]=a
  end
  return team
end

local function contain(o,x,y)
  local dx,dy=x-o.x,y-o.y
  local radius=o.zone-18
  local d2=dx*dx+dy*dy
  if d2<=radius*radius then return x,y end
  local scale=radius/math.sqrt(d2)
  return o.x+dx*scale,o.y+dy*scale
end

local function meetingUpdate(q)
  for _,a in ipairs(q.relief) do
    if live(a) then
      a.x,a.y=contain(q.site,a.x,a.y)
      a.targetx,a.targety=contain(q.site,a.targetx,a.targety)
    elseif not q.failed and not q.done then
      finish(q,true)
      R.topNote(a.name..' killed. Operation Phoenix failed. Extract.')
    end
  end
end

local function task(k,goal)
  local q={kind=k,goal=goal,sites={},count=0,held=0,waves=0,men={},saved=0}
  if k=='screen' then
    -- Flash checks frame 100 of a 201-frame loop at 20 fps.
    q.wait=(100+201*(love.math.random(9,28)-1))/20
    q.strength=15+squad.MEMO.playerRank(session.profile)
    return q
  end
  if k=='recon' or k=='headhunter' or k=='deep' or k=='surveillance' then return q end
  if k=='attack' or k=='defend' then q.layout=squad.FIREBASE.layout(O.rng) end
  if k=='bda' then
    q.phase=math.rad(O.rng:random(0,359))
    q.firstArt=O.rng:random(0,1)
  end
  local o=place(q,k)
  q.site=o
  if q.layout then
    o.firebase=true
    q.posts=squad.FIREBASE.build(currentPlayer(),o,q.layout)
  end
  if k=='bda' then for i=2,goal do place(q,k) end
  elseif k=='attack' then
    q.stations=squad.FIREBASE.stations(q)
    local _,guards=squad.VC.spawnGroup(o.x,o.y,10,true,nil,90,fixedComposition(10),q.stations)
    q.men=guards
  elseif k=='phoenix' then
    q.relief=meetingTeam(currentPlayer(),o)
  elseif k=='pow' then
    q.men=troopGroup(o.x,o.y,4)
  elseif k=='peril' then
    local n=O.rng:random(10,20)
    local ids=fixedComposition(n)
    -- Sites have at least 850 px of margin. Leave 150 px for the AI map limits.
    local phase=math.rad(O.rng:random(0,359))
    local function post(i)
      local angle=phase+(i-1)*2*math.pi/n
      local x,y
      for attempt=1,8 do
        local radius=O.rng:random(600,700)
        local a=angle+O.rng:random(-20,20)*.01*2*math.pi/n
        x,y=o.x+radius*math.cos(a),o.y+radius*math.sin(a)
        if not JUNGLE.wet or not JUNGLE.wet(x,y,20) then break end
      end
      return x,y
    end
    local _,men=squad.VC.spawnGroup(o.x,o.y,n,true,nil,90,ids,nil,post)
    q.men=men
    q.relief=fireteam(currentPlayer(),o)
  elseif k=='breach' then
    for x=500,R.mapW-400,1050 do
      if math.abs(x-o.x)>480 then troopGroup(x,o.y,3) end
    end
  end
  return q
end
function O.start(ob)
  O.main,O.sites,O.elapsed=nil,{},0
  O.rng=love.math.newRandomGenerator(num(ob.seed,1)%2147483646+17)
  if ob.kind=='bda' then BOARD.mission(ob) end
  O.main=task(ob.kind,ob.goal)

end
function O.clear() O.main,O.sites,O.rng=nil,nil,nil end
function O.signal(p)
  local op=RADIO.operator(p)
  local q=O.main
  if not op or not q or q.kind~='relay' or not present(op) then return 0 end
  return clamp(100-math.floor(math.sqrt(dist(op,q.site))/25+.5),0,100)
end
function O.radio(p,c)
  local q=O.main
  if c=='testRTX' then
    if not q or q.kind~='relay' then return 'No relay task on this patrol.' end
    return 'RTX signal '..O.signal(p)..'%. Move closer to '..sectorName(q.site.x,q.site.y)..' and set the right switch to Retransmit.'
  end
  if not q or q.kind~='screen' or q.failed or q.done then return 'TOC: No outstanding query.' end
  if not q.arrived then
    finish(q,true)
    return 'TOC: Negative, Recon. You called it too early. Reserves are committed. Mission failed, extract.'
  end
  finish(q)
  return 'TOC: Solid copy. Reserves moving to intercept. Engage or extract at your discretion, over.'
end
local traffic={'Checking the net','Crossing the trail','Taking fire','Moving to alternate','Objective secure','Moving to pickup'}
local function relay(p,q,dt)
  if RADIO.mode~=3 or RADIO.battery<=0 or not RADIO.operator(p) then return end
  q.wait=(q.wait or 5)-dt
  if q.wait>0 then return end
  q.wait=12
  local power=O.signal(p)
  local ok=love.math.random(100)<=power
  local msg=q.count==q.goal-1 and 'Request extraction' or traffic[q.count+1]
  RADIO.incoming(p,'Birch Two: '..msg..' / RTX '..power..(ok and '% passed.' or '% failed.'))
  if ok then
    q.count=q.count+1
    if q.count>=q.goal then finish(q) end
  end
end
function O.blast(x,y,r,dmg)
  local q=O.main
  if not q or q.done then return end
  for _,b in ipairs(q.escorts or {}) do
    local pos=b.reconCarriedBy or b
    if not b.safe and (pos.x-x)^2+(pos.y-y)^2<r*r then b.hp=b.hp-dmg end
  end
end
local function hostiles(p,o,r,includePerimeter)
  local count=0
  for _,t in ipairs(p.deployedTroops) do
    if squad.VC.isUnit(t) and live(t) and (dist(t,o)<r*r or (includePerimeter and squad.FIREBASE.inside(o,t))) then count=count+1 end
  end
  return count
end
function O.survivorAt(x,y)
  local best,d=nil,17^2
  for _,b in ipairs(O.main and O.main.escorts or {}) do
    local r=(x-b.x)^2+(y-b.y)^2
    if b.hp>0 and not b.safe and not b.reconCarriedBy and r<d then best,d=b,r end
  end
  return best
end

function O.secure(p,b)
  if b.reconCarriedBy then squad.MED.release(p,b.reconCarriedBy,false) end
  if b.hp>0 and not b.safe then
    b.safe=true
    O.main.saved=O.main.saved+1
  end
end

local walkFrames={'moving','idle','moving2','idle'}
local function escort(p,q,allies,dt)
  local survivors=0
  for i,b in ipairs(q.escorts) do
    local carrier=b.reconCarriedBy
    if carrier and b.hp<=0 then squad.MED.release(p,carrier,true) end
    if b.hp>0 and not b.safe then
      b.frame='idle'
      if carrier then
        b.x,b.y=carrier.x,carrier.y
      else
        local a=b.leader
        if not present(a) then a=nearest(allies,b,600) b.leader=a end
        if a then
          local d=math.sqrt(dist(a,b))
          local travel=math.min(dt*180,d-i*38)
          if travel>0 then
            b.angle=math.atan2(b.x-a.x,a.y-b.y)
            b.stride=((b.stride or 0)+travel)%32
            b.frame=walkFrames[1+math.floor(b.stride/8)]
            b.x,b.y=b.x+(a.x-b.x)*travel/d,b.y+(a.y-b.y)*travel/d
          end
        end
      end
      if hostiles(p,b,95)>0 then b.hp=b.hp-12*dt end
      if b.hp>0 and (dist(b,R.mainLZ)<220^2 or HELI.active and HELI.phase=='wait' and HELI.mission=='extract' and dist(b,HELI)<220^2) then
        O.secure(p,b)
      elseif b.hp>0 then survivors=survivors+1
      elseif carrier then squad.MED.release(p,carrier,true) end
    end
  end
  if survivors==0 then finish(q,q.saved==0) end
end
function O.draw()
  local g=love.graphics
  g.push('all')
  local q=O.main
  if q then
    if q.kind=='breach' and R.mainLZ then
      g.setColor(.76,.92,.52,.85) g.setLineWidth(2)
      g.circle('line',R.mainLZ.x,R.mainLZ.y,230)
      g.setFont(font(16))
      g.print('EXIT',R.mainLZ.x-18,R.mainLZ.y-14)
    end
    for _,b in ipairs(q.escorts or {}) do
      if not b.safe and not b.reconCarriedBy then
        image(g,'reconPOW_'..(b.hp>0 and (b.frame or 'idle') or 'dead'),b.x,b.y,b.hp>0 and 36 or 47,b.angle)
        if b.hp>0 then g.setColor(.9,.84,.51,1) g.rectangle('fill',b.x-9,b.y-16,18*b.hp/100,2) end
      end
    end
  end
  g.pop()
end
-- Leave room to deploy before contact. Rotate the approach around the site
-- instead of letting the map edge clamp an entire squad onto the defenders.
local bearings={'east','southeast','south','southwest','west','northwest','north','northeast'}
local defense={distance=2400,waves={30,90},duration=150}
local villageDefense={distance=1600,waves={0,42},duration=90}
local function schedule(q)
  return q.kind=='village' and villageDefense or defense
end

local function approach(p,o,wave,radius)
  local allies=squad.VC.alive(p)
  local best,score
  for _,offset in ipairs({0,-1,1,-2,2,-3,3,4}) do
    local b=(wave*4+offset)%8
    local angle=b*math.pi/4
    local x,y=o.x+radius*math.cos(angle),o.y+radius*math.sin(angle)
    if x>=240 and x<=R.mapW-240 and y>=240 and y<=R.mapH-240 then
      local pos={x=x,y=y,dir=bearings[b+1]}
      local clearance=1200^2
      for _,a in ipairs(allies) do clearance=math.min(clearance,dist(a,pos)) end
      if JUNGLE.wet and JUNGLE.wet(x,y,130) then clearance=clearance-1200^2 end
      if clearance==1200^2 then return pos end
      if not best or clearance>score then best,score=pos,clearance end
    end
  end
  return best
end

local function hold(p,q,near,dt)
  local o=q.site
  if not q.active and not near then return end
  q.active=true
  if near then q.held=q.held+dt end
  local plan=schedule(q)
  local nextWave=plan.waves[q.waves+1]
  if nextWave and q.held>=nextWave then
    local from=approach(p,o,q.waves,plan.distance)
    local size=q.kind=='defend' and 10 or 5
    local wave=troopGroup(from.x,from.y,size,o,q.kind=='defend' and fixedComposition(size) or nil)
    for _,t in ipairs(wave) do q.men[#q.men+1]=t end
    q.waves=q.waves+1
    R.topNote(o.label..': inbound from '..from.dir..'.')
  end
  if q.informant then
    local v=q.informant
    if hostiles(p,v,95)>0 then q.exposed=(q.exposed or 0)+dt end
    if (q.exposed or 0)>=12 then v.dead=true end
    if v.dead then finish(q,true) return end
  end
  local close=hostiles(p,o,145)
  q.overrun=math.max(0,(q.overrun or 0)+dt*(close>0 and 1 or -1))
  if q.overrun>=25 then finish(q,true)
  elseif q.waves==#plan.waves and q.held>=plan.duration and near and hostiles(p,o,320,o.firebase)==0 then finish(q) end
end
local function screen(q,dt)
  if q.failed or q.done then return end
  q.wait=q.wait-dt
  if not q.arrived then
    if q.wait>0 then return end
    local function entry(i) return R.mapW*.1+(i-1)*100,150 end
    local ids={}
    for i=1,q.strength do ids[i]={id='nva',fixed=true} end
    local south=R.mapH-150
    local _,men=squad.VC.spawnGroup(R.mapW*.1,150,q.strength,false,{R.mapW*.1,south},0,ids,nil,entry)
    for _,s in ipairs(men) do
      -- Each man crosses in his own lane. A regular go order expires mid-map.
      s.vc.gx,s.vc.t,s.vc.screen=s.x,300,true
    end
    q.arrived=true
    q.wait=q.wait+300
  elseif q.wait<=0 then
    finish(q,true)
    R.topNote('TOC: Reinforcements reached the main body. Screen failed. Extract.')
  end
end
local function updateTask(p,q,allies,dt)
  local k,o=q.kind,q.site
  if k=='peril' then defendTeam(q) end
  if k=='breach' then walkOut(p,q,allies,dt) return end
  if q.failed or q.done then return end
  if q.escorts then escort(p,q,allies,dt) return end

  if k=='deep' then
    if O.elapsed>=1440 and not HELI.active and HELI.call(p,'extract') then
      q.done=true
      R.topNote('0600. Pickup inbound to original LZ. One pass only.')
    end
    return
  end
  if not o then return end
  local near
  if o.spotted and o.firebase then
    for _,a in ipairs(allies) do
      if present(a) and squad.FIREBASE.inside(o,a) then near=a break end
    end
  elseif o.spotted then near=nearest(allies,o,o.zone) end
  if k=='relay' then relay(p,q,dt)
  elseif k=='scout' and near then finish(q)
  elseif k=='attack' or k=='peril' then
    q.left=0
    for _,t in ipairs(q.men) do if live(t) then q.left=q.left+1 end end
    if q.left==0 and near then
      if k=='peril' then finish(q) return end
      q.held=q.held+dt
    end
    if q.held>=15 then finish(q) end
  elseif k=='defend' or k=='village' or k=='phoenix' then hold(p,q,near,dt) end
end
function O.spots(p)
  local count=0
  for _,t in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(t) and t.reconSpotted and live(t) then count=count+1 end
  end
  return count
end
function O.update(p,dt)
  if not O.main or not R.mission or pause==1 then return end
  if O.main.kind=='phoenix' then meetingUpdate(O.main) end
  if O.main.kind=='screen' then screen(O.main,dt) end
  if HELI.mission=='insert' and HELI.aboard() then return end
  if O.main.kind=='deep' and O.main.done and not HELI.active then pendingLeave=true return end
  local allies=squad.VC.alive(p)
  if #allies==0 then
    if O.main.exitTime then pendingLeave=true return end
    if O.main.escorts and not O.main.done and HELI.active and HELI.phase=='wait' then
      escort(p,O.main,allies,dt)
    end
    return
  end
  O.elapsed=O.elapsed+dt*CLOCK.RATE/60
  if RADIO.mode==3 and RADIO.battery>0 and RADIO.operator(p) then
    RADIO.rtxDrain=(RADIO.rtxDrain or 0)+dt*(RADIO.power=='high' and 2 or 1)
    if RADIO.rtxDrain>=30 then RADIO.rtxDrain=RADIO.rtxDrain-30 RADIO.battery=RADIO.battery-1 end
  end
  updateTask(p,O.main,allies,dt)

end
function O.status(q,p)
  local k=q.kind
  if q.failed then return 'Failed - extract' end
  if q.exitTime then return 'Foot exit closes in '..math.ceil(q.exitTime)..' seconds' end
  if q.done and not q.escorts then return 'Ready for pickup' end
  if k=='screen' then
    if q.arrived then return 'NVA moving south. Answer Query within '..math.ceil(q.wait)..'s' end
    return 'Watch north. Hold your report until reinforcements arrive'
  end
  if k=='headhunter' then return 'Confirmed '..R.mission.vcKills..' of '..q.goal..' kills' end
  if k=='recon' then return 'Tasking calls for '..q.goal..' percent' end
  if k=='surveillance' then return O.spots(p)..' of '..q.goal..' still in sight or accounted for' end
  if k=='deep' then return 'Pickup in '..math.ceil(1440-O.elapsed)..' game min' end
  if q.escorts then
    for _,b in ipairs(q.escorts) do
      if not b.safe and b.hp>0 and not b.leader then return 'Recover survivor at '..sectorName(b.x,b.y) end
    end
    return q.saved..' of '..#q.escorts..' safe at the LZ'
  end
  if k=='breach' then return 'Northern exit open at '..sectorName(R.mainLZ.x,R.mainLZ.y) end
  local o=q.site
  for _,s in ipairs(q.sites) do if not s.searched then o=s break end end
  if not o.spotted then
    return k=='bda' and q.count..' of '..q.goal..' impacts checked. Searching for the next site' or 'Still searching, no visual'
  end
  local grid=sectorName(o.x,o.y)
  if k=='relay' then return 'Relay at '..grid..', '..q.count..' of '..q.goal..' messages passed' end
  if q.active then
    local duration=schedule(q).duration
    local warning=q.overrun>0 and ' Overrun in '..math.ceil(25-q.overrun) or q.held>=duration and ' Secure ring' or ''
    if q.exposed then warning=' Informant '..math.max(0,math.ceil(100-q.exposed*100/12))..'%' end
    if k=='phoenix' then
      warning=warning..' Agent '..math.ceil(q.relief[1].health)..' HP, chief '..math.ceil(q.relief[2].health)..' HP'
    end
    return grid..' Hold '..math.min(duration,math.floor(q.held))..'/'..duration..'s'..warning
  end
  if k=='peril' and o.spotted then return grid..' Encircling VC '..(q.left or #q.men)..' / reach team' end
  if k=='attack' and o.spotted then return grid..' Guards '..(q.left or #q.men)..' Hold '..math.floor(q.held)..'/15s' end
  return 'Site located in '..grid..(k=='bda' and ', '..q.count..' of '..q.goal..' impacts checked' or '')
end
-- Radio and debrief use the same counters, including kills from support.
function O.assess(p,ob,refs)
  local kills,lost=0,0
  for _,pair in ipairs(refs or {}) do
    kills=kills+math.max(0,num(pair.field.kills,0)-num(pair.ref and pair.ref.kills,0))
    lost=lost+num(pair.lost,0)
  end
  local m=R.mission or {}
  kills=math.max(kills,num(m.vcKills,0))
  local cover=num(m.coverN,0)
  local met,bonus=O.results(ob,kills,cover,O.spots(p),lost,refs or {})
  return met,bonus,cover,kills
end

function RADIO.sitrep(p)
  local ob=R.objective or {kind='recon',goal=0}
  local done,bonus,coverage=O.assess(p,ob,session and session.refs)
  local task=BOARD.typeName(ob.kind)
  local status=done and RADIO.pick({'objective secure','task complete','mission objective met'})
    or O.main and O.main.failed and 'objective failed'
    or RADIO.pick({'objective outstanding','task still open','objective incomplete'})
  if O.main and not O.main.failed and (not done or O.main.escorts or O.main.exitTime) then
    status=status..'. '..O.status(O.main,p)
  end
  local card=bonus and RADIO.pick({'Kill card conditions met so far','Still good for the kill card','Kill card requirement met'})
    or RADIO.pick({'Kill card requirement not met','Negative on the kill card','Kill card conditions unmet'})
  if O.main and O.main.failed then card='Kill card unavailable' end
  local fmt=RADIO.pick({
    'TOC, Birch Six. SITREP. Covered %d percent of the AO. %s, %s. %s. Over.',
    'Control, this is Birch. Patrol report follows. %d percent swept. %s, %s. %s. Over.',
    'TOC, Birch Six on the net. We have checked %d percent of the AO. %s, %s. %s. How copy?'
  })
  return string.format(fmt,coverage,task,status,card)
end

-- One turnaround clock per aircraft service. Count mission minutes, never wall time.
function RADIO.turnaround(key)
  RADIO.cooldowns=RADIO.cooldowns or {}
  local minutes=math.floor(120*(100-num(session and session.airReduction,0))/100+0.5)
  RADIO.cooldowns[key]=minutes>0 and minutes or nil
  if minutes==0 then return ' No turnaround delay after this sortie.' end
  if minutes<120 then return string.format(' Next sortie in %d minutes, Birch.',minutes) end
  return RADIO.pick({
    ' Figure two hours before we can cover you again.',
    ' Allow two hours for turnaround.',
    ' Next sortie in two hours, Birch.'
  })
end
function RADIO.cooling(ch,opt)
  local key=ch.cobra and 'cobra' or ch.fast and 'fast' or ch.bird and 'bird' or opt.call=='spectre' and 'spectre'
  local minutes=key and RADIO.cooldowns and RADIO.cooldowns[key]
  if not minutes or minutes<=0 then return false end
  local n=math.ceil(minutes)
  local wait=(n>=60 and (math.floor(n/60)..(n>=120 and ' hours' or ' hour')) or '')
  if n%60>0 then wait=wait..(n>=60 and ' ' or '')..(n%60)..(n%60==1 and ' minute' or ' minutes') end
  local line=ch.name..': '..string.format(RADIO.pick({
    'Negative, Birch. Still turning the aircraft around. Try again in %s, out.',
    'Birch, unable at this time. Next aircraft available in %s, over.',
    'Stand down on that request. We need another %s before we can get back on station.'
  }),wait)
  RADIO.popup=nil
  RADIO.answer(line)
  playSound('reconRadioCall')
  return true
end

-- Only rewards consult exposure. Mission success is always objective + live extraction.
function O.results(ob,kills,coverage,spots,lost,refs)
  local q=O.main or {}
  local goal=q.done or (q.saved or 0)>0
  if ob.kind=='headhunter' then goal=kills>=ob.goal
  elseif ob.kind=='recon' then goal=coverage>=ob.goal
  elseif ob.kind=='surveillance' then goal=spots>=ob.goal end
  local bonus=BOARD.tasks[ob.kind][3]
  local earned=false
  if bonus=='safe' then earned=lost<=0
  elseif bonus=='quiet' then earned=not (R.mission and R.mission.squadSpotted)
  elseif bonus=='fast' then earned=(O.elapsed or 0)<300
  elseif bonus=='deep' then earned=kills>=25 or coverage>=25
  elseif bonus=='prisoners' then earned=q.saved==3
  elseif bonus=='passive' then
    earned=kills==0 and not (R.mission and R.mission.engaged)
    for _,pair in ipairs(refs) do
      if num(pair.field.shots,0)>num(pair.base and pair.base.shots,0) then earned=false end
    end
  end
  return goal,earned
end
end
local HITCH; do  -- src/core/hitch.lua
-- ---------------------------------------------------------------------------
-- Frame hitches. During a Recon session:
--   * a frame that takes longer than HITCH.LIMIT is written to
--     qm-data/logs/recon_hitches.log (or recon_hitches.log in the save
--     folder): how long the update, the draw and the rest of the frame took,
--     the slowest game functions in it, the explosions, and the Lua memory.
--   * the Lua garbage collector gets a small slice of every frame, so the
--     burst of new tables from an explosion does not make it catch up all
--     at once.
--   * every image is drawn once, invisibly, on the screen in the first
--     frames of a mission (the effect images first), and the fire glow
--     shader with the flames, so the first explosion, fire or debris does
--     not make the graphics driver set them up mid-fight.
--   * the game's water and ground-surface checks (inWater, groundSurfaceTell)
--     look only at the ground areas near the point (the rivers add hundreds
--     of water circles); same answer as looping over all of them. Its
--     building and cover checks (coveredBuilding, blastSave, insideBuilding
--     and the rest, HITCH.POINT) get the same treatment: for the length of
--     the call they see only the ground areas whose bounds hold their point,
--     in list order, which are the only ones that can answer.
--   * the log also times what runs outside Recon's update and draw: the
--     whole of love.update and Recon's draw callback,
--     the input handlers and the frame being presented, and how much Lua
--     memory each timed function allocated.
-- None of this changes what is drawn.
-- ---------------------------------------------------------------------------
HITCH = {
  LIMIT = 0.05,             -- seconds
  MAXLINES = 300,           -- per mission
  GC_BUDGET = 0.001,        -- seconds of collector work a frame
  acc = {}, cnt = {}, mem = {}, explo = {}, lines = 0, prev = nil, outer = {},
  warm = nil, warmIndex = 0,
}
local clock = love.timer.getTime

local gcount = collectgarbage
function HITCH.done(name, t, m, ...)
  local acc, cnt, mem = HITCH.acc, HITCH.cnt, HITCH.mem
  acc[name] = (acc[name] or 0) + clock() - t
  cnt[name] = (cnt[name] or 0) + 1
  local d = gcount('count') - m
  if d > 0 then mem[name] = (mem[name] or 0) + d end   -- (a collection during the call reads as 0)
  return ...
end

-- times a game function (only while a Recon session runs)
function HITCH.time(name)
  local native = rawget(_G, name)
  if type(native) ~= 'function' then return end
  local done = HITCH.done
  _G[name] = function(...)
    if not session then return native(...) end
    return done(name, clock(), gcount('count'), native(...))
  end
end

-- the time and memory of what runs outside Recon's own update and draw:
-- the outermost love.update (with other mods' wrappers), the
-- input handlers (love.handlers) and love.graphics.present
local function outerAdd(key, t, m)
  local o = HITCH.outer
  local e = o[key]
  if not e then e = { 0, 0, 0 } o[key] = e end
  e[1] = e[1] + clock() - t
  e[2] = e[2] + 1
  local d = gcount('count') - m
  if d > 0 then e[3] = e[3] + d end
end
local function outerWrap(key, fn)
  return function(...)
    if not session then return fn(...) end
    local t, m = clock(), gcount('count')
    local a, b, c, d = fn(...)
    outerAdd(key, t, m)
    return a, b, c, d
  end
end
HITCH.wraps = 0
function HITCH.outerInstall()
  if HITCH.wraps > 6 then return end               -- someone re-wraps every frame: stop
  if love.update ~= HITCH.outerUpdate and type(love.update) == 'function' then
    HITCH.outerUpdate = outerWrap('love.update', love.update)
    love.update = HITCH.outerUpdate
    HITCH.wraps = HITCH.wraps + 1
  end
  -- Do not replace love.draw mid-mission. The F7 menu puts itself back
  -- in front of new draw callbacks. Wrapping its front callback creates
  -- a cycle that bypasses the desk and report even after leaving patrol.
  local gr = love.graphics
  if gr.present ~= HITCH.outerPresent and type(gr.present) == 'function' then
    HITCH.outerPresent = outerWrap('present', gr.present)
    gr.present = HITCH.outerPresent
  end
  if type(love.handlers) == 'table' then
    HITCH.handlerWraps = HITCH.handlerWraps or {}
    for name, fn in pairs(love.handlers) do
      if type(name) == 'string' and type(fn) == 'function' and HITCH.handlerWraps[name] ~= fn then
        local w = outerWrap('on ' .. name, fn)
        HITCH.handlerWraps[name] = w
        love.handlers[name] = w
      end
    end
  end
end

function HITCH.install()
  for _, name in ipairs({ 'createExplosion', 'addParticle', 'particleUpdate', 'topParticleUpdate', 'fireUpdate',
    'exploDamageCheck', 'destruction', 'bridgeDestruction', 'createCrater', 'confuseTroops', 'scareNeutrals',
    'inWater', 'groundSurfaceTell', 'soldierAI', 'drawState0', 'dropLoot', 'death', 'createFire',
    'createWaterCircle', 'delayUpdate', 'buffUpdate', 'getOccupantBuildingId', 'coveredBuilding',
    'inWoodenBuilding', 'blastSave', 'insideBuilding', 'insideBunker', 'insidePillBox', 'savedByCover',
    'vehicleUpdate', 'neutralUpdate', 'QM_ReconDrawParticles', 'QM_ReconDrawTopParticles' }) do
    HITCH.time(name)
  end
end

-- the log file: the game folder's qm-data/logs, else the save folder
function HITCH.write(text)
  if HITCH.lines >= HITCH.MAXLINES then return end
  HITCH.lines = HITCH.lines + 1
  if HITCH.path == nil then
    HITCH.path = false
    local base = love.filesystem.getSourceBaseDirectory and love.filesystem.getSourceBaseDirectory() or ''
    for _, dir in ipairs({ 'qm-data/logs', base .. '/qm-data/logs', base .. '/../qm-data/logs' }) do
      local f = io and io.open(dir .. '/recon_hitches.log', 'a')
      if f then f:close() HITCH.path = dir .. '/recon_hitches.log' break end
    end
  end
  if HITCH.path then
    local f = io.open(HITCH.path, 'a')
    if f then f:write(text, '\n') f:close() return end
  end
  pcall(love.filesystem.append, 'recon_hitches.log', text .. '\n')
end

function HITCH.begin(p)
  HITCH.lines, HITCH.prev, HITCH.t0 = 0, nil, nil
  HITCH.acc, HITCH.cnt, HITCH.mem, HITCH.explo, HITCH.outer = {}, {}, {}, {}, {}
  HITCH.warm, HITCH.warmIndex = nil, 0
  HITCH.write(string.format('--- %s  Recon mission start: %d ground areas, %d deco, %d KB Lua memory',
    os.date('%Y-%m-%d %H:%M:%S'), p and #(p.groundType or {}) or 0,
    p and #(p.deco or {}) or 0, math.floor(collectgarbage('count'))))
end

function HITCH.explosion(tag, gameMs, modMs)
  local e = HITCH.explo
  e[#e + 1] = string.format('%s %.0f+%.0f', tostring(tag), gameMs, modMs)
end

-- start of love.update: the frame before is written down if it was slow
function HITCH.frame(dt)
  if not session then HITCH.session = nil return end
  if HITCH.session ~= session then
    HITCH.session = session
    HITCH.begin(currentPlayer())
  end
  pcall(HITCH.outerInstall)
  local now = clock()
  local prev = HITCH.prev
  if prev and dt and dt > HITCH.LIMIT then
    local list = {}
    for name, t in pairs(HITCH.acc) do list[#list + 1] = { name, t } end
    table.sort(list, function(a, b) return a[2] > b[2] end)
    local top = {}
    for i = 1, math.min(8, #list) do
      local kb = HITCH.mem[list[i][1]]
      top[#top + 1] = string.format('%s %.1f(%d)%s', list[i][1], list[i][2] * 1000, HITCH.cnt[list[i][1]] or 0,
        kb and kb >= 1 and string.format(' %dKB', math.floor(kb)) or '')
    end
    -- outside Recon's update/draw: outer update/draw, input handlers, present
    -- Distinguish a stall between frames from the work a large dt
    -- triggers on the next update. Never wrap the renderer to time it.
    local outer = {}
    if prev.drawEnd then
      outer[#outer+1] = { 'post-draw gap', { now-prev.drawEnd, 1, 0 } }
      outer[#outer+1] = { 'pre-draw gap', { math.max(0,prev.drawEnd-prev.draw-prev.updEnd), 1, 0 } }
    end
    for key, e in pairs(HITCH.outer) do outer[#outer + 1] = { key, e } end
    table.sort(outer, function(a, b) return a[2][1] > b[2][1] end)
    local ot = {}
    for _, o in ipairs(outer) do
      local e = o[2]
      if e[1] >= 0.0005 or e[3] >= 64 then
        ot[#ot + 1] = string.format('%s %.1f(%d)%s', o[1], e[1] * 1000, e[2],
          e[3] >= 1 and string.format(' %dKB', math.floor(e[3])) or '')
      end
    end
    -- the biggest allocators, whatever their time
    local al = {}
    for name, kb in pairs(HITCH.mem) do al[#al + 1] = { name, kb } end
    table.sort(al, function(a, b) return a[2] > b[2] end)
    local at = {}
    for i = 1, math.min(5, #al) do
      if al[i][2] >= 64 then at[#at + 1] = string.format('%s %dKB', al[i][1], math.floor(al[i][2])) end
    end
    local extra = (#ot > 0 and (' | outside: ' .. table.concat(ot, ', ')) or '')
      .. (#at > 0 and (' | alloc: ' .. table.concat(at, ', ')) or '')
    local p = currentPlayer()
    -- Sample a bounded number of slots, even during a very large barrage.
    local parts = p and p.particles
    if parts and #parts >= 1000 then
      local smoke = 0
      for i=0,255 do
        local part = parts[1 + math.floor(i * #parts / 256)]
        if part and part.typez == 'smokeDrip' then smoke = smoke + 1 end
      end
      extra = extra .. ' | smokeDrip sample ' .. smoke .. '/256'
    end
    local mem = collectgarbage('count')
    HITCH.write(string.format('%.1fs frame %.0f ms: update %.0f, draw %.0f, other %.0f | mem %d KB (%+d) gc %.1f | parts %d fire %d deco %d | %s%s',
      now - (HITCH.t0 or now), dt * 1000, (prev.updEnd - prev.updStart) * 1000, prev.draw * 1000,
      dt * 1000 - (prev.updEnd - prev.updStart) * 1000 - prev.draw * 1000,
      math.floor(mem), math.floor(mem - prev.mem), prev.gc * 1000,
      p and #(p.particles or {}) or 0, p and #(p.fire or {}) or 0, p and #(p.deco or {}) or 0,
      table.concat(top, ', '), (#HITCH.explo > 0 and (' | blasts: ' .. table.concat(HITCH.explo, ', ')) or '') .. extra))
  end
  HITCH.t0 = HITCH.t0 or now
  HITCH.acc, HITCH.cnt, HITCH.mem, HITCH.explo, HITCH.outer = {}, {}, {}, {}, {}
  HITCH.prev = { updStart = now, updEnd = now, draw = 0, gc = 0, mem = collectgarbage('count') }
end

function HITCH.updateDone()
  if HITCH.prev then HITCH.prev.updEnd = clock() end
end

function HITCH.drawTime(t)
  if HITCH.prev then
    HITCH.prev.draw = HITCH.prev.draw + t
    HITCH.prev.drawEnd = clock()
  end
end

-- a slice of garbage collection
function HITCH.gc()
  if not session then return end
  local t0 = clock()
  local n = 0
  repeat
    n = n + 1
    if collectgarbage('step', 0) then break end
  until clock() - t0 > HITCH.GC_BUDGET or n > 200
  if HITCH.prev then HITCH.prev.gc = HITCH.prev.gc + clock() - t0 end
end

-- the images to draw once: effect images first
local EFFECT = { 'xplo', 'Debris', 'debris', 'crater', 'rater', 'moke', 'dirt', 'fire', 'Fire', 'flame', 'spark',
  'Spark', 'frag', 'pix', 'blood', 'Blood', 'gib', 'Gib', 'burned', 'water', 'Water', 'Ball', 'plank', 'Plank',
  'metal', 'Chunk', 'leaf', 'tree', 'dust', 'Dust', 'reconDebris' }
local function isEffect(name)
  for _, k in ipairs(EFFECT) do if name:find(k, 1, true) then return true end end
  return false
end

function HITCH.warmList()
  local first, rest = {}, {}
  for name, tex in pairs(_G) do
    if type(name) == 'string' and type(tex) == 'userdata' then
      local ok, isTex = pcall(function() return tex:typeOf('Texture') end)
      if ok and isTex then
        if isEffect(name) then first[#first + 1] = tex else rest[#rest + 1] = tex end
      end
    end
  end
  for _, tex in ipairs(rest) do first[#first + 1] = tex end
  return first
end

-- in love.draw: a share of the images, at alpha 0 (nothing shows)
HITCH.WARM_PIXELS = 3000000
function HITCH.drawWarm()
  if not session or HITCH.warm == false then return end
  local g = love.graphics
  if not HITCH.warm then
    pcall(FAST.prewarm)
    HITCH.warm = HITCH.warmList()
    HITCH.warmIndex = 0
    HITCH.warmT = clock()
  end
  local list = HITCH.warm
  g.push('all')
  g.origin()
  g.setScissor()
  g.setShader()
  local budget = HITCH.WARM_PIXELS
  -- the fire glow pass, as the game draws it: shader, additive, flames
  if HITCH.warmIndex == 0 and type(rawget(_G, 'spriteGlow')) == 'userdata' then
    pcall(function()
      g.setShader(spriteGlow)
      g.setBlendMode('add')
      g.setColor(1, 1, 1, 0)
      for z = 1, 7 do
        local flame = rawget(_G, 'flame' .. z)
        if type(flame) == 'userdata' then g.draw(flame, 0, 0, 0, 0.05, 0.05) end
      end
      g.setShader()
    end)
  end
  while HITCH.warmIndex < #list and budget > 0 do
    HITCH.warmIndex = HITCH.warmIndex + 1
    local tex = list[HITCH.warmIndex]
    local ok, w, h = pcall(tex.getDimensions, tex)
    if ok and w then
      budget = budget - w * h
      pcall(function()
        g.setBlendMode('alpha')
        g.setColor(1, 1, 1, 0)
        g.draw(tex, 0, 0, 0, 0.01, 0.01)
        g.setBlendMode('add')
        g.draw(tex, 0, 0, 0, 0.01, 0.01)
      end)
    end
  end
  g.pop()
  if HITCH.warmIndex >= #list then
    log(string.format('Warmed %d images in %.1f s.', #list, clock() - HITCH.warmT))
    HITCH.warm = false
  end
end

-- ---- the ground areas, indexed -------------------------------------------------
-- inWater and groundSurfaceTell loop over every entry of player.groundType.
-- The index keeps, per 512 px cell, the entries whose area touches it (in
-- list order), and the very large ones apart; a query runs the game's own
-- test on those, in list order, so the first match is the same.
HITCH.GCELL = 512
local GI = { list = nil }

local function giStale(list)
  local n = #list
  return GI.list ~= list or GI.n ~= n or GI.last ~= list[n] or GI.first ~= list[1]
end

local function giBuild(list)
  local C = HITCH.GCELL
  local cells, big = {}, {}
  for u = 1, #list do
    local e = list[u]
    if type(e) == 'table' and type(e.x) == 'number' and type(e.y) == 'number' then
      local x0, y0, x1, y1
      local r, w, l = tonumber(e.radius) or 0, tonumber(e.width) or 0, tonumber(e.length) or 0
      if r ~= 0 then
        local a = math.abs(r)
        x0, y0, x1, y1 = e.x - a, e.y - a, e.x + a, e.y + a
      end
      if w ~= 0 then
        local rx0, rx1 = math.min(e.x, e.x + w), math.max(e.x, e.x + w)
        local ry0, ry1 = math.min(e.y, e.y + l), math.max(e.y, e.y + l)
        if x0 then
          x0, y0, x1, y1 = math.min(x0, rx0), math.min(y0, ry0), math.max(x1, rx1), math.max(y1, ry1)
        else
          x0, y0, x1, y1 = rx0, ry0, rx1, ry1
        end
      end
      if x0 then
        local cx0, cx1 = math.floor(x0 / C), math.floor(x1 / C)
        local cy0, cy1 = math.floor(y0 / C), math.floor(y1 / C)
        if (cx1 - cx0 + 1) * (cy1 - cy0 + 1) > 64 then
          big[#big + 1] = u
        else
          for cx = cx0, cx1 do
            for cy = cy0, cy1 do
              local k = cx * 65536 + cy
              local c = cells[k]
              if not c then c = {} cells[k] = c end
              c[#c + 1] = u
            end
          end
        end
      end
    else
      big[#big + 1] = u                    -- odd entry: always checked, as the game does
    end
  end
  GI.list, GI.n, GI.first, GI.last = list, #list, list[1], list[#list]
  GI.cells, GI.big = cells, big
end

-- the entries to test at (x, y), in list order (nil: test them all)
local EMPTY = {}
local function giNear(list, x, y)
  if type(x) ~= 'number' or type(y) ~= 'number' or x ~= x or y ~= y then return nil end
  if giStale(list) then giBuild(list) end
  local C = HITCH.GCELL
  local c = GI.cells[math.floor(x / C) * 65536 + math.floor(y / C)] or EMPTY
  local big = GI.big
  if #big == 0 then return c end
  if #c == 0 then return big end
  local out, i, j = {}, 1, 1
  while i <= #c or j <= #big do
    if j > #big or (i <= #c and c[i] < big[j]) then out[#out + 1] = c[i] i = i + 1
    else out[#out + 1] = big[j] j = j + 1 end
  end
  return out
end

-- the game's own tests, entry by entry
local function waterHit(dude, e)
  if e.radius ~= 0 and e.name == 'water' then
    return distanceCheck2(dude, e) < e.radius
  elseif e.width ~= 0 and e.name == 'water' then
    return dude.x > e.x and dude.x < e.x + e.width and dude.y > e.y and dude.y < e.y + e.length
  end
  return false
end

local function surfaceOf(ticle, e)
  if e ~= nil and (e.width ~= 0 or e.radius ~= 0) then
    if (ticle.x > e.x and ticle.x < e.x + e.width and ticle.y > e.y and ticle.y < e.y + e.length)
      or distanceCheck2(ticle, e) < e.radius then
      local n = e.name
      if n == 'wood' or n == 'metal' or n == 'concrete' or n == 'water' then return n end
      return 'grass'
    end
  end
  return nil
end

-- the building and cover checks: each loops over every ground area testing
-- one point (the soldier, the explosion, or x, y). For the call, the game's
-- list is swapped for the entries whose bounds hold that point (in list
-- order), then put back; the functions only read the list, and a nested
-- check gets its own entries from the full list.
HITCH.POINT = {
  getOccupantBuildingId = 'dude', coveredBuilding = 'dude', inWoodenBuilding = 'dude', blastSave = 'dude',
  insideBuilding = 'dude', insideBunker = 'dude', insidePillBox = 'xy',
}
local full, depth = nil, 0
local function restoreAfter(p, saved, ok, ...)
  depth = depth - 1
  p.groundType = saved
  if depth == 0 then full = nil end
  if not ok then error((...), 0) end
  return ...
end
function HITCH.indexPoints()
  for name, how in pairs(HITCH.POINT) do
    local native = rawget(_G, name)
    if type(native) == 'function' then
      _G[name] = function(a, b, ...)
        local p = player
        if not session or type(p) ~= 'table' or type(p.groundType) ~= 'table' then return native(a, b, ...) end
        local x, y
        if how == 'xy' then x, y = a, b
        elseif type(a) == 'table' then x, y = a.x, a.y end
        local list = full or p.groundType
        local near = giNear(list, x, y)
        if not near then return native(a, b, ...) end
        local sub = {}
        for i, u in ipairs(near) do sub[i] = list[u] end
        local saved = p.groundType
        full = list
        depth = depth + 1
        p.groundType = sub
        return restoreAfter(p, saved, pcall(native, a, b, ...))
      end
    end
  end
end

function HITCH.indexGround()
  local nativeWater = rawget(_G, 'inWater')
  if type(nativeWater) == 'function' then
    _G.inWater = function(dude)
      local p = player
      if not session or type(dude) ~= 'table' or type(p) ~= 'table' or type(p.groundType) ~= 'table' then
        return nativeWater(dude)
      end
      local list = full or p.groundType
      local near = giNear(list, dude.x, dude.y)
      if not near then return nativeWater(dude) end
      for _, u in ipairs(near) do
        local e = list[u]
        if e ~= nil and waterHit(dude, e) then return true end
      end
      return false
    end
  end
  local nativeSurface = rawget(_G, 'groundSurfaceTell')
  if type(nativeSurface) == 'function' then
    _G.groundSurfaceTell = function(ticle)
      local p = player
      if not session or type(ticle) ~= 'table' or type(p) ~= 'table' or type(p.groundType) ~= 'table' then
        return nativeSurface(ticle)
      end
      local list = full or p.groundType
      local near = giNear(list, ticle.x, ticle.y)
      if not near then return nativeSurface(ticle) end
      for _, u in ipairs(near) do
        local s = surfaceOf(ticle, list[u])
        if s then return s end
      end
      return 'grass'
    end
  end
end
end
local install; do  -- src/core/install.lua
local function wrap(name, fn)
  local native = rawget(_G, name)
  if type(native) ~= 'function' then
    log('Could not find ' .. name .. ' to hook.')
    return
  end
  _G[name] = function(...) return fn(native, ...) end
end

-- Called only when the ground layer references unavailable artwork.
local missingGroundArt = {}
rawset(_G,'QM_ReconMissingDeco',function(d,n)
  local key=tostring(d and d.name or '<unnamed>')
  if missingGroundArt[key] then return end
  missingGroundArt[key]=true
  log('Skipped missing ground sprite '..key..' at deco['..tostring(n)..'] x='..tostring(d and d.x)..' y='..tostring(d and d.y))
end)

function install()
  -- notice Cheeki's debug menu by its title (it keeps its open state to itself)
  local gprint = love.graphics.print
  love.graphics.print = function(text, ...)
    if text == "Cheeki's debug menu" then R.debugFrame = num(R.frame, 0) end
    return gprint(text, ...)
  end
  -- typing on the career page
  local originalText = love.textinput
  love.textinput = function(text, ...)
    if SQ.nameEdit and onMainMenu() then squad.nameText(text) return end
    if originalText then return originalText(text, ...) end
  end
  -- the mouse as vanilla sees it on the zoomed map (see ZOOM)
  local mouse = love.mouse
  local getPosition = mouse.getPosition
  ZOOM.rawMouse = getPosition
  mouse.getPosition = function()
    local x, y = getPosition()
    if ZOOM.mouseIsWorld(x, y) then return ZOOM.toVanilla(x, y) end
    return x, y
  end
  mouse.getX = function() local x = mouse.getPosition() return x end
  mouse.getY = function() local _, y = mouse.getPosition() return y end
  local function building() return initializing end
  for _, name in ipairs({ 'setNewBc', 'affectBc', 'mapReset', 'affectMap', 'lazarusEffect' }) do
    guard(name, building)
  end
  -- campaign / classic systems that must not run on the test field
  for _, name in ipairs({ 'mobilityCheck', 'roadCheck', 'freeAir', 'openWarfareCheck', 'bcArtyCheck',
    'counterArtyCheck', 'frontalAssault', 'leftFlank', 'rightFlank', 'spawnMNB2Wave', 'alarmSounding',
    'lazarusCheck', 'soundGeneration', 'checkRibCondition', 'postMissionAdmin',
    'postMNB2Mission', 'displayMNB2', 'storeRibs', 'saveRibs', 'uploadScoresHelper', 'idleChat',
    'displayMiniMap' }) do      -- displayMiniMap: no map bar at the top of the screen
    guard(name, active)
  end
  guard('buildSteamMessage', active, function() return 'Recon test' end)
  guard('pause_optionButton', active, requestLeave)
  -- the "reinforce" command ability assumes a squad of 6
  guard('performPlayerSkill1', active, function()
    if type(anounceStuff) == 'function' then anounceStuff('Not available in the Recon test.') end
  end)
  for name, value in pairs(_G) do
    if type(name) == 'string' and name:match('^steam_') and type(value) == 'function' then
      guard(name, active)
    end
  end

  -- no panic for your soldiers: pinned instead
  wrap('soldierAI', squad.VC.noPanic)
  wrap('thirdPartyAI',function(native,t,...)
    if session and t and not t.reconMeeting and (t.reconRelief or t.reconGuide) then
      local order=t.reconRelief or t.reconGuide
      t.targetx,t.targety=order.x,order.y
      return
    end
    return native(t,...)
  end)
  wrap('death',function(native,t,...)
    if session and type(t)=='table' and t.reconAboard then HELI.protect() return end
    return native(t,...)
  end)

  wrap('screenControl', function(native, dt, ...)
    if session then return reconScreenControl(dt) end
    return native(dt, ...)
  end)

  -- drawState0 calls displayMousePromptIcons exactly where it stops drawing
  -- the world and starts drawing the HUD: start the HUD shift there.
  wrap('displayMousePromptIcons', function(native, ...)
    if session and not hudShifted then
      local p = currentPlayer()
      if p and ZOOM.injected == true then
        -- back to the unzoomed camera for the HUD (world drawn first, below)
        ZOOM.pendingUndo = true
      end
      if p then
        pcall(HELI.drawDust)
        pcall(squad.AMMO.drawPistols, p)
        pcall(squad.VC.drawPinned, p)
        pcall(squad.VC.drawWorld)
        pcall(squad.BTR.drawWorld)
        pcall(squad.HVT.drawWorld)
        pcall(squad.TRAPS.drawWorld)
        pcall(squad.SPOT.drawWorld)
        pcall(squad.OPS.draw)
        pcall(squad.VILLAGE.draw)
        pcall(squad.MED.drawWorld, p)
        -- Restore the real unit fields before the HUD reads them.
        if squad.MED.renderSwap then
          squad.MED.showCarriers(squad.MED.renderSwap)
          squad.MED.renderSwap=nil
        end
        if session.charges or session.planting or session.heRounds then squad.Orders.drawWorld() end
        pcall(JUNGLE.drawDebris)
        local okd, errd = pcall(JUNGLE.draw, p, HELI.aboard() and HELI.carried or nil)
        if not okd then log('Jungle draw error: ' .. tostring(errd)) JUNGLE.active = false end
        local okh, errh = pcall(HELI.draw)
        if not okh then log('Helicopter draw error: ' .. tostring(errh)) HELI.active = false end
        pcall(HELI.drawSmoke)
        if RADIO.cobra or RADIO.escorts then pcall(RADIO.COBRA.draw) end
        pcall(WEATHER.draw, p)
        pcall(JUNGLE.drawDebug, p)
        if ZOOM.pendingUndo then
          ZOOM.pendingUndo = false
          ZOOM.injected = 'undone'          -- (not false: the last translate below must not zoom again)
          local gt = love.graphics.translate
          local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
          gt(sx, sy)
          gt(640, 360)
          love.graphics.scale(1 / ZOOM.z, 1 / ZOOM.z)
          gt(-640, -360)
          gt(-sx, -sy)
        end
        local okN, errN = pcall(CLOCK.drawNight, p)
        if not okN then log('Night draw error: ' .. tostring(errN)) end
      end
    end
    if session then QM_ReconHudBegin() end
    ZOOM.phase = nil                                  -- the HUD: real mouse
    return native(...)
  end)

  -- an explosion skips the soldiers it cannot reach (see PERF)
  wrap('exploDamageCheck', function(native, dude, explo, ...)
    if session and type(dude)=='table' and dude.reconAboard then return end
    if session and RADIO.spectreShell and type(explo) == 'table' and not explo.reconSpectre
      and type(explo.fragDamage) == 'number' then
      explo.reconSpectre = true
      explo.fragDamage = math.floor(explo.fragDamage * RADIO.SPECTRE_FRAG + 0.5)
    end
    if session and type(dude) == 'table' and type(explo) == 'table' and not PERF.reaches(dude, explo) then return end
    return native(dude, explo, ...)
  end)

  -- calm VC walk slower and turn smoothly (squad.VC.steer), after the game moved them
  wrap('infantryUpdate', function(native, dt, ...)
    if session and session.started then squad.MEDALS.timers(session.refs,num(dt,0)) end
    local ret = native(dt, ...)
    if session then
      local okS, errS = pcall(squad.VC.steer, currentPlayer(), dt)
      if not okS then log('VC steering error: ' .. tostring(errS)) end
    end
    return ret
  end)

  -- grenades: Demo cuts the roll (squad.demoThrow / squad.demoRoll)
  for _, name in ipairs({ 'throwFrag', 'throwSmoke' }) do
    wrap(name, function(native, i, ...)
      local ret = native(i, ...)
      if session then pcall(squad.demoThrow, i) end
      return ret
    end)
  end

  -- close combat: a knife doubles the damage while overt
  wrap('cqc', function(native, attacker, defender, ...)
    if session and ((type(attacker)=='table' and attacker.reconAboard) or (type(defender)=='table' and defender.reconAboard)) then return end
    if session and type(attacker) == 'table' and attacker.reconKnife and not squad.STEALTH.covert()
      and type(attacker.hthDamage) == 'number' then
      local base = attacker.hthDamage
      attacker.hthDamage = base * 2
      local ok, ret = pcall(native, attacker, defender, ...)
      attacker.hthDamage = base
      if not ok then error(ret, 0) end
      return ret
    end
    return native(attacker, defender, ...)
  end)

  -- ROE: the squad only fires when the rules allow it (squad.ROE)
  wrap('infantryVsInfantry', function(native, dude, ...)
    if session and type(dude)=='table' and HELI.aboard() then
      if dude.reconAboard then return end
      for _,t in ipairs(HELI.troops) do
        if t.id and t.id==dude.targetPointer then
          dude.targetPointer,dude.targetOpportunities,dude.aim=0,{},0
          if dude.state=='aim' or dude.state=='fire' then dude.state='idle' end
          return
        end
      end
    end
    if session and type(dude) == 'table' and dude.faction == 'allied' and (num(dude.playerControlled, 0) == 1 or dude.reconGuide) then
      -- a knife while covert: no hand-to-hand on his own (the right-click takedown instead)
      if dude.reconKnife and squad.STEALTH.covert() and type(convertedId) == 'function' then
        local idx = convertedId(dude.targetPointer)
        local t = idx and idx ~= -1 and player.deployedTroops[idx] or nil
        if t and type(t.x) == 'number' and (t.x - dude.x) ^ 2 + (t.y - dude.y) ^ 2 < 30 * 30 then
          dude.aim = 0
          if dude.state == 'aim' or dude.state == 'fire' then dude.state = 'idle' end
          return
        end
      end
      local okR, allowed = pcall(squad.ROE.allows, dude)
      if okR and not allowed then
        dude.aim = 0
        if dude.state == 'aim' or dude.state == 'fire' then dude.state = 'idle' end
        return
      end
    end
    return native(dude, ...)
  end)

  -- dead particles leave the list in one pass (see PERF)
  wrap('particleUpdate', function(native, ...)
    if not session then return native(...) end
    PERF.inUpdate = true
    local ok, err = pcall(native, ...)
    PERF.inUpdate = false
    PERF.compact(currentPlayer())
    pcall(squad.demoRoll)
    if not ok then error(err, 0) end
  end)

  -- explosions wreck the jungle
  -- a frag of the squad's (sprite 'frag'; the VC throw 'fragVc') goes off through fragBlast
  wrap('smokeBlast',function(native,x,y,...)
    if session then
      local p=currentPlayer()
      for _,t in ipairs(p.particles or {}) do
        if t.reconSquadSmoke and t.x==x and t.y==y then
          t.reconSquadSmoke=nil
          RADIO.COBRA.mark(x,y)
          if t.reconMark and t.reconMark==HELI.flight then
            t.reconMark=nil
            HELI.markSmoke(p,x,y)
          end
          break
        end
      end
    end
    return native(x,y,...)
  end)
  wrap('fragBlast', function(native, x, y, ...)
    local mine = false
    local p = session and currentPlayer()
    for _, t in ipairs(p and p.particles or {}) do
      if t.sprite == 'frag' and t.x == x and t.y == y then mine = true break end
    end
    R.soldierBlast = mine or nil
    local ok, ret = pcall(native, x, y, ...)
    R.soldierBlast = nil
    if not ok then error(ret, 0) end
    return ret
  end)
  -- a Ranger who dies drops none of his kit (grenades, smokes...)
  wrap('dropLoot', function(native, dude, ...)
    if session and type(dude) == 'table' then
      if dude.reconSkills then return end
      if dude.reconRPG then squad.VC.dropRPG(currentPlayer(),dude) end
    end
    return native(dude, ...)
  end)
  wrap('createExplosion', function(native, tag, x, y, ...)
    local t0 = love.timer.getTime()
    local ret = native(tag, x, y, ...)
    local t1 = love.timer.getTime()
    if session and type(x) == 'number' and type(y) == 'number' then pcall(squad.QRF.explosion, x, y) end
    if session and type(x) == 'number' and type(y) == 'number' and (R.soldierBlast or tag == 'reconV40' or tag == 'rifleGrenadeExplosion' or tag == 'tntExplosion') then
      pcall(squad.VC.blastAlert, currentPlayer(), x, y)
    end
    if session and JUNGLE.active then
      local okb, errb = pcall(JUNGLE.blast, currentPlayer(), x, y)
      if not okb then log('Jungle blast error: ' .. tostring(errb)) end
    end
    if session and type(x) == 'number' and type(y) == 'number' then
      if session.charges then
        local list=currentPlayer().explosions
        local e=list and list[#list]
        if e and e.x==x and e.y==y then squad.Orders.chain(x,y,num(e.blastRadius,0)) end
      end
      local okst, errst = pcall(squad.STRUCT.blast, currentPlayer(), x, y)
      if not okst then log('Structure blast error: ' .. tostring(errst)) end
    end
    local t2 = love.timer.getTime()
    if session then pcall(HITCH.explosion, tag, (t1 - t0) * 1000, (t2 - t1) * 1000) end
    if t2 - t0 > 0.03 then
      log(string.format('Slow explosion (%s): game %.0f ms, mod %.0f ms.', tostring(tag), (t1 - t0) * 1000, (t2 - t1) * 1000))
    end
    return ret
  end)

  -- jungle blocks line of sight (vanilla's lists stay empty on the test map)
  wrap('los', function(native, x1, x2, y1, y2, ...)
    if session and JUNGLE.active and type(x1) == 'number' and type(y2) == 'number'
      and not RADIO.spectreShell and JUNGLE.blocks(x1, y1, x2, y2) then return false end
    return native(x1, x2, y1, y2, ...)
  end)
  for _, name in ipairs({ 'los2', 'los3' }) do
    wrap(name, function(native, shooter, target, ...)
      if session and type(shooter)=='table' and shooter.reconGunner then return false end
      if session and ((type(shooter)=='table' and shooter.reconAboard) or (type(target)=='table' and target.reconAboard)) then return false end
      if session and JUNGLE.active and type(shooter) == 'table' and type(target) == 'table'
        and type(shooter.x) == 'number' and type(target.x) == 'number'
        and JUNGLE.blocks(shooter.x, shooter.y, target.x, target.y,
          num(shooter.hawkEye, 0) > 0, num(target.onRock, 0) ~= 0) then
        return false
      end
      -- Hidden contacts are owned by the Recon scan, not the native per-frame scan.
      if session and session.started and type(shooter) == 'table' and shooter.reconSkills
        and shooter.faction == 'allied' and type(target) == 'table' and squad.VC.isUnit(target)
        and num(target.flagged, 0) <= 0 then return false end
      -- a VC only sees in front of him
      local vcLook = session and type(shooter) == 'table' and squad.VC.isUnit(shooter) and type(target) == 'table'
        and target.faction == 'allied' and type(target.x) == 'number'
      if vcLook and shooter.reconUnit=='daccong' and (not shooter.sapperSpent or shooter.volley) then return false end
      if vcLook and shooter.vc and shooter.vc.hiddenMedals and shooter.vc.hiddenMedals[target] then return false end
      if vcLook and not squad.VC.inCone(shooter, target.x, target.y) then return false end
      -- not alerted: he has to win his stealth roll first (squad.VC.brain)
      if vcLook and shooter.vc and shooter.vc.mode ~= 'fight' and num(R.tension, 0) <= 0
        and num(shooter.health, 0) > 0 then return false end
      local ret = native(shooter, target, ...)
      if vcLook and ret and R.mission and num(target.playerControlled, 0) == 1 then R.mission.squadSpotted = true end
      return ret
    end)
  end

  -- 1.0 puts its footer inside the table area. Replace only the home
  -- page and keep the native action handlers, options and intro.
  local menu = rawget(_G, 'MainMenu')
  if menu and menu.draw and menu.buttons and menu.keypressed then
    local draw, register, key = menu.draw, menu.buttons, menu.keypressed
    local footer = {{24, 'Quit', 'pause_yes'}, {1160, 'Mods', 'menu_mods'}}
    local function ownsHome() return onMainMenu() and deskReady() end
    menu.buttons = function(...)
      if not ownsHome() then return register(...) end
      player.brutalityWarn = 1
      if desk.screen or desk.notice then return end
      for _, b in ipairs(footer) do
        buttons[#buttons+1] = Button.new(b[1], SCENE_H, 96, 48, b[3], 'active', true, '')
      end
    end
    menu.draw = function(...)
      if not ownsHome() then return draw(...) end
      local g = love.graphics
      g.push('all')
      g.origin()
      g.setScissor()
      g.setColor(0.13, 0.13, 0.11, 1)
      g.rectangle('fill', 0, 0, 1280, 720)
      if not desk.screen and not desk.notice then
        local x,y = love.mouse.getPosition()
        g.setFont(font(20))
        for _, b in ipairs(footer) do
          local hot = inRect(x,y,b[1],SCENE_H,96,48)
          g.setColor(1, hot and 0.76 or 0.94, hot and 0.35 or 0.8, 1)
          g.printf(b[2], b[1], SCENE_H + 11, 96, 'center')
        end
      end
      g.pop()
    end
    menu.keypressed = function(...)
      if ownsHome() then return true end
      return key(...)
    end
  end

  -- main menu: the table replaces the vanilla page-1 buttons; the bottom
  -- strip (Quit, QuarterMaster's mod buttons) stays. Our own screens take
  -- every click.
  wrap('buttonUpdateMenu', function(native, ...)
    local ret = native(...)
    if onMainMenu() and deskReady() and type(buttons) == 'table' then
      local keep = {}
      if not desk.screen then
        for _, b in ipairs(buttons) do
          if type(b) == 'table' and num(b.Y, 0) >= SCENE_H then keep[#keep + 1] = b end
        end
      end
      buttons = keep
    end
    return ret
  end)

  -- drop the map bar's click zone
  wrap('buttonEngine', function(native, ...)
    local ret = native(...)
    if session and type(buttons) == 'table' then
      for i = #buttons, 1, -1 do
        if buttons[i] and buttons[i].label == 'miniMap' then table.remove(buttons, i) end
      end
    end
    return ret
  end)

  -- selecting an already selected soldier's icon also centres vertically
  wrap('iconClick', function(native, idz, ...)
    if not session then return native(idz, ...) end
    local before = player.masterScreenx
    local ret = native(idz, ...)
    if player.masterScreenx ~= before and type(convertedId) == 'function' then
      local index = convertedId(idz)
      local dude = index ~= -1 and player.deployedTroops[index] or nil
      if dude then
        player.masterScreenx, player.masterScreeny = ZOOM.clampCam(dude.x - 640, dude.y - 360)
      end
    end
    return ret
  end)

  -- blank field: hide the vanilla start / German line sprites, and undo the
  -- HUD shift once the frame is drawn
  wrap('drawState0', function(native, ...)
    if not session then return native(...) end
    pcall(squad.AMMO.preDraw, currentPlayer())
    local okPin, pinSwap = pcall(squad.VC.hidePinnedGuns, currentPlayer())
    local okCarry, carriers = pcall(squad.MED.hideCarriers, currentPlayer())
    if okCarry then squad.MED.renderSwap=carriers end
    local ml, gl = missionLine, germanLine
    missionLine, germanLine = blank(), blank()
    hudShifted = false
    local p = currentPlayer()
    local gfx = love.graphics
    local translate = gfx.translate
    local zoomed = ZOOM.z ~= 1 and p ~= nil
    ZOOM.injected = false
    if zoomed then
      -- the world part of the frame: scaled about the screen middle
      gfx.translate = function(x, y, ...)
        if not ZOOM.injected and x == -p.screenx and y == -p.screeny then
          ZOOM.injected = true
          translate(640, 360)
          gfx.scale(ZOOM.z, ZOOM.z)
          translate(-640, -360)
        end
        return translate(x, y, ...)
      end
    end
    local sel = rawget(_G, 'selecting')
    if zoomed then selecting = false end           -- the box is drawn by the mod, at the real mouse
    local ok, err = pcall(ZOOM.inWorld, native, ...)
    if okPin and type(pinSwap) == 'table' then
      for _, sw in ipairs(pinSwap) do
        sw[1][sw[2]] = sw[3]
        if sw[2]=='improvedFaust' then sw[1].reconDrawRPG=nil end
      end
    end
    if squad.MED.renderSwap then
      squad.MED.showCarriers(squad.MED.renderSwap)
      squad.MED.renderSwap=nil
    end
    gfx.translate = translate
    if zoomed then selecting = sel end
    missionLine, germanLine = ml, gl
    endHudShift()
    ZOOM.injected = false
    if not ok then error(err, 0) end
    -- Finish the patrol UI on the same target as the battlefield, before
    -- any external draw wrappers regain control.
    if session and R.drawPatrol then R.drawPatrol(p) end
  end)

  local write = love.filesystem and love.filesystem.write
  local store = rawget(_G, 'ProfileStore')
  if store and type(store.save) == 'function' then
    -- 1.0 verifies the serialized bytes, including its pending file. Never
    -- rewrite them in filesystem.write or commit the temporary field profile.
    local save = store.save
    store.save = function(slot, profile, ...)
      if session and profile == currentPlayer() then return true end
      if type(profile) ~= 'table' or profile ~= squad.SAVE.bound then
        return save(slot, profile, ...)
      end
      if not squad.SAVE.save('with the game save') then return false end
      local fields = squad.SAVE.gather(profile)
      for k in pairs(fields) do profile[k] = nil end
      local ok, result, reason = pcall(save, slot, profile, ...)
      for k, v in pairs(fields) do profile[k] = v end
      if not ok then error(result, 0) end
      return result, reason
    end
  elseif write then
    local saves = { ['saveMNB2.lua'] = true, ['saveMNB3.lua'] = true, ['backUp.lua'] = true }
    squad.SAVE.rawWrite = write
    love.filesystem.write = function(filename, data, ...)
      if session and saves[filename] then return true end
      if saves[filename] and type(data) == 'string' then
        -- Recon's fields go to reconSave.lua, not into the game's save (campaign/save.lua)
        local okS, clean = pcall(squad.SAVE.gameSave, filename, data)
        if okS and type(clean) == 'string' then data = clean end
      end
      return write(filename, data, ...)
    end
  end
  local quit = love.quit
  love.quit = function(...)
    if session then leave() end
    pcall(squad.SAVE.save, 'quit')
    if quit then return quit(...) end
  end
  -- hitch log, garbage collection pacing, indexed ground checks (core/hitch.lua)
  local okH, errH = pcall(function()
    HITCH.indexGround()
    HITCH.indexPoints()
    HITCH.install()
  end)
  if not okH then log('Hitch tools not installed: ' .. tostring(errH)) end
end

end
do  -- src/core/hooks.lua
-- ---------------------------------------------------------------------------
-- LOVE callbacks
-- ---------------------------------------------------------------------------
local installed = false
love.run = function(...)
  local loop = oldRun(...)
  if installed or type(loop) ~= 'function' then return loop end
  installed = true

  local okw, errw = pcall(installWeapons)
  if not okw then log('Weapon install error: ' .. tostring(errw)) end
  local ok, err = pcall(install)
  if not ok then log('Install error: ' .. tostring(err)) end
  local okU, errU = pcall(squad.greenUniforms)
  if not okU then log('Uniform recolour error: ' .. tostring(errU)) end
  local okC, errC = pcall(squad.STRUCT.prepareCraters)
  if not okC then log('Crater shading error: ' .. tostring(errC)) end
  local okV, errV = pcall(squad.VC.install)
  if not okV then log('Recon infantry install error: ' .. tostring(errV)) end

  local originalUpdate = love.update
  local originalDraw = love.draw
  local originalKeys = love.keypressed
  local originalPress = love.mousepressed
  local originalRelease = love.mousereleased

  love.update = function(dt, ...)
    if session and session.confirmLeave then return end
    local ret
    pcall(HITCH.frame, dt)
    local okSv, errSv = pcall(squad.SAVE.tick, dt)
    if not okSv and not squad.SAVE.warned then squad.SAVE.warned = true log('Recon save error: ' .. tostring(errSv)) end
    if session and not session.aborted then
      local p = currentPlayer()
      PERF.refillSmoke(dt or 0)
      if p then ZOOM.update(p, dt) end
      if originalUpdate then ret = ZOOM.inWorld(originalUpdate, dt, ...) end
    elseif not session and originalUpdate then
      ret = originalUpdate(dt, ...)
    end
    if session and session.confirmLeave then return ret end
    if messageTimer > 0 then messageTimer = math.max(0, messageTimer - (dt or 0)) end
    if R.note then
      R.note.t = R.note.t - (dt or 0)
      if R.note.t <= 0 then R.note = nil end
    end
    if pendingLeave then
      leave()
      if not session then pcall(squad.SAVE.save, 'mission over') end
    end
    if pendingStart then
      local prof = currentPlayer()
      local why = (onMainMenu() and prof) and squad.notReady(prof) or nil
      if why then
        pendingStart = false
        desk.notice = why
        playSound('paperSound')
      else
        start()
      end
    end
    squad.clearPromotions()
    if session then
      HELI.protect()
      squad.trackSpots(currentPlayer())
      local okT, errT = pcall(REPORT.track, currentPlayer(), dt)
      if not okT then log('Report tracking error: ' .. tostring(errT)) R.mission = nil end
    end
    local open = onMainMenu()
    if open then pcall(squad.syncWeapons, currentPlayer()) end
    if open then pcall(squad.MEMO.check, currentPlayer()) end
    if open and REPORT.pending and deskReady() then
      REPORT.cur, REPORT.pending, REPORT.sel = REPORT.pending, nil, nil
      desk.screen, desk.notice = 'report', nil
      playSound('paperGrab')
    end
    if open and desk.screen == 'report' then REPORT.update(dt or 0) end
    if open and not desk.screen and deskReady() then
      local p=currentPlayer()
      if squad.MEMO.reviewTour(p) then
        desk.screen,desk.notice,desk.tourPress='tour',nil,nil
        playSound('paperGrab')
      else
        squad.INTEL.resume(p)
      end
    end
    if open and desk.screen == 'killcard' then REPORT.kcUpdate(dt or 0) end
    if open and not desk.wasOpen then rollDesk() end
    if not open then desk.screen, desk.notice = nil, nil SQ.nameEdit = nil end
    if open and desk.screen == 'armory' then armory.update(dt or 0) end
    desk.wasOpen = open
    if session then
      local p = currentPlayer()
      if not p or p.gameState ~= 0 then
        leave()
      else
        p.ui_squadLostFade = 0   -- the test field stays open even if the squad is lost
        R.updateRiverSound(dt or 0)
        HELI.update(p, dt)
        if session.camera then squad.PHOTO.update(p,dt) end
        local okG, errG = pcall(HELI.updateGuns, p, dt)
        if not okG then log('Door gun error: ' .. tostring(errG)) HELI.guns = nil end
        JUNGLE.update(p, dt)
        PERF.frame = PERF.frame + 1
        -- the game parks a gibbed soldier at (10000, 10000): on this map that is
        -- inside the field, so his remains would show there
        for _, t in ipairs(p.deployedTroops or {}) do
          if t.x == 10000 and t.y == 10000 and num(t.dead, 0) ~= 0 then t.x, t.y = -5000, -5000 end
        end
        local okDb, errDb = pcall(JUNGLE.updateDebris, dt)
        if not okDb then log('Debris error: ' .. tostring(errDb)) JUNGLE.flying = {} end
        RADIO.update(p, dt)
        WEATHER.update(p, dt)
        CLOCK.update(p, dt)
        if session.started then
          if session.scoutOrders or session.guides then
            local okGuide,errGuide=pcall(squad.Guides.update,p,dt)
            if not okGuide then log('Defector error: '..tostring(errGuide)) session.scoutOrders=nil session.guides=nil end
          end
          local okSpot, errSpot = pcall(squad.SPOT.update, p, dt)
          if not okSpot then log('Spot update error: ' .. tostring(errSpot)) end
        end
        local okVC, errVC = pcall(squad.VC.update, p, dt)
        if not okVC then log('VC update error: ' .. tostring(errVC)) end
        local okQ, errQ = pcall(squad.QRF.update, p, dt)
        if not okQ then log('QRF error: ' .. tostring(errQ)) end
        local okTr, errTr = pcall(squad.TRAPS.update, p, dt)
        if not okTr then log('Booby trap error: ' .. tostring(errTr)) end
        local okMd, errMd = pcall(squad.MED.update, p, dt)
        if not okMd then log('Medical error: ' .. tostring(errMd)) end
        squad.Orders.update(dt)
        local okVu, errVu = pcall(squad.VILLAGE.update, p, dt)
        if not okVu then log('Village error: ' .. tostring(errVu)) end
        local okHv, errHv = pcall(squad.HVT.update, p, dt)
        if not okHv then log('HVT error: ' .. tostring(errHv)) end
        local okSu, errSu = pcall(squad.STRUCT.update, p, dt)
        if not okSu then log('Structure error: ' .. tostring(errSu)) squad.STRUCT.queue = {} end
        if session.started then squad.OPS.update(p,dt) end
        HELI.protect()
        PERF.purgeExplosions(p,dt)
        squad.checkMissionOver(dt)
      end
    end
    pcall(HITCH.updateDone)
    pcall(HITCH.gc)
    return ret
  end

  -- Handle number-row scancodes on alternate layouts and keypad digits.
  local function groupKey(key,scan)
    if key=='5' or key=='6' then return key end
    if key=='kp5' or scan=='5' then return '5' end
    if key=='kp6' or scan=='6' then return '6' end
  end

  love.keypressed = function(key, ...)
    if session and session.confirmLeave then
      if key=='escape' then R.leaveDecision('stay') end
      return
    end
    if SQ.nameEdit and onMainMenu() then squad.nameKey(key) return end
    if desk.notice and onMainMenu() then
      if key == 'escape' or key == 'return' or key == 'space' then desk.notice = nil end
      return
    end
    if desk.screen=='tour' and onMainMenu() then return end
    if desk.screen and onMainMenu() then
      if key == 'escape' then
        local close = true
        if desk.screen == 'armory' then close = armory.escape() end
        if desk.screen == 'intel' and squad.INTEL.dossier then squad.INTEL.dossier, close = nil, false end
        if desk.screen == 'squad' then close = squad.escape() end
        if desk.screen == 'career' and SQ.resetAsk then SQ.resetAsk, close = nil, false end
        local nextScreen
        if desk.screen == 'report' then
          local r = REPORT.escape()
          if r == 'card' then nextScreen, close = 'killcard', false elseif not r then close = false end
        elseif desk.screen == 'killcard' then close = REPORT.kcEscape() end
        if nextScreen then desk.screen = nextScreen playSound('paperGrab') end
        if close then desk.screen = nil end
      end
      return
    end
    if session and R.debugOpen() then              -- the debug menu has the keys
      if originalKeys then return originalKeys(key, ...) end
      return
    end
    if session and num(changeName,0)==0 then
      key=groupKey(key,...) or key
      if key=='5' or key=='6' or key=='7' then
        if key~='7' and not select(2,...) and pause~=1 and session.started and not RADIO.FAST.aiming() then
          squad.Orders.group(currentPlayer(),key=='6')
        end
        return
      end
      if session.formation or session.scatter or session.c4Aim then
        if key=='escape' or key=='backspace' then squad.Orders.cancel() return end
        if key=='p' or key:match('^[1-4]$') or squad.MED.KEYS[key]
          or (squad.ITEM_KEYS[key] and key~='x') then squad.Orders.cancel() end
      end
      if (key=='x' or key=='v') and select(2,...) then return end
    end
    if session and session.camera then
      if key=='escape' or key=='p' then session.camera=nil return end
      if squad.ITEM_KEYS[key] or squad.MED.KEYS[key] then session.camera=nil end
    end
    if session and key=='p' and num(changeName,0)==0 then
      if pause~=1 and session.started and not RADIO.FAST.aiming() then
        squad.PHOTO.arm(currentPlayer())
      end
      return
    end
    if session and RADIO.FAST.aiming() then
      if key=='escape' then RADIO.FAST.abort(true) return end
      if key=='m' or key=='r' or squad.ITEM_KEYS[key] then return end
    end
    if session and key == 'escape' and squad.MED.cancel() then return end
    if session and squad.MED.KEYS[key] and num(changeName, 0) == 0 then
      if squad.MED.arm(currentPlayer(), key) then return end
    end
    if session and RADIO.open and key == 'escape' then
      if RADIO.logOpen then RADIO.logOpen = false else RADIO.open = false end
      return
    end
    if session and key == 'r' and num(changeName, 0) == 0 then
      local p = currentPlayer()
      if p then RADIO.toggle(p) end
      return
    end
    if session and squad.ITEM_KEYS[key] and num(changeName, 0) == 0 then
      if squad.useItem(currentPlayer(), key) then return end
    end
    -- debug: the Huey on the map goes down (field/heli_crash)
    if session and key == 'k' and num(changeName, 0) == 0 then
      local okK, down = pcall(HELI.goDown, currentPlayer(), 'K key')
      if okK and not down then toast('No Huey on the map.') end
      return
    end
    if session and key == 'm' and num(changeName, 0) == 0 then
      R.mapOpen = not R.mapOpen
      playSound(R.mapOpen and 'mapClick' or 'weaponInspect1')
      return
    end
    local ret
    if originalKeys then
      if session then ret = ZOOM.inWorld(originalKeys, key, ...) else ret = originalKeys(key, ...) end
    end
    if session and key == 'f9' then
      local p = currentPlayer()
      local cue = p and type(p.textCue) == 'table' and p.textCue[#p.textCue]
      if type(cue) == 'table' then cue.y = num(p.screeny, 0) + 300 end
      if p then JUNGLE.lastWin = nil end
    end
    if session and num(changeName, 0) == 0 and type(key) == 'string' and key:match('^%d$') then
      local now = love.timer.getTime()
      if lastTapKey == key and now - lastTapTime <= R.DOUBLE_TAP then
        R.centreOnSoldier(tonumber(key))
        lastTapKey = nil
      else
        lastTapKey, lastTapTime = key, now
      end
    end
    return ret
  end

  -- Native portraits occupy screen coordinates even when the world is zoomed.
  local function portraitAt(p,x,y)
    if not p or showFaces~=1 or y<670 or y>=710 or x%60>=40 then return end
    local slot=math.floor(x/60)
    if slot<1 then return end
    local n=0
    for i,s in ipairs(p.deployedTroops) do
      if s.playerControlled==1 then
        n=n+1
        if n==slot then return i,n end
      end
    end
  end

  local function dropPortrait(x,y)
    local p=currentPlayer()
    local drag=session.portraitDrag
    session.portraitDrag=nil
    dragingIcon,mouseOverIconId,mouseDropIconId,iconOn=0,0,0,0
    if pause==1 or session.confirmLeave or R.debugOpen() then return end
    local dest,slot=portraitAt(p,x,y)
    if not dest or p.deployedTroops[drag.index]~=drag.soldier or drag.soldier.playerControlled~=1 then
      playSound('iconBad')
      return
    end
    -- Match vanilla's swap. Keep each soldier's kit and report reference intact.
    local troops=p.deployedTroops
    local other=troops[dest]
    troops[drag.index],troops[dest]=other,drag.soldier
    other.shortcut,drag.soldier.shortcut=drag.slot,slot
    lastTapKey=nil
    playSound('iconGood')
  end

  local function onPress(mx, my, button, ...)
    if session and session.confirmLeave then
      session.leavePress=button==1 and R.leaveChoice(mx,my) or nil
      return true
    end
    if session and pause==1 then return false end
    if desk.notice and onMainMenu() then
      captured[button] = true
      return true
    end

    if onMainMenu() and deskReady() then
      if desk.screen or my < SCENE_H then
        captured[button] = true
        if button==1 then
          desk.deckPress=nil
          if desk.screen=='tour' then
            desk.tourPress=squad.MEMO.tourHit(mx,my)
          elseif desk.screen=='deck' then
            desk.deckPress=squad.DECK.at(currentPlayer(),mx,my)
          elseif not desk.screen and squad.DECK.hit(mx,my) then
            desk.deckPress='open'
            desk.pressed=nil
            return true
          end
        end
        desk.pressed = (button == 1 and not desk.screen) and deskItemAt(mx, my) or nil
        if button == 1 and desk.screen == 'squad' then squad.press(mx, my) end
        if button == 1 and desk.screen == 'armory' then armory.pressAt(mx, my) end
        return true
      end
    elseif onMainMenu() and button == 1 and inRect(mx, my, MENU_BTN.x, MENU_BTN.y, MENU_BTN.w, MENU_BTN.h) then
      captured[button] = true
      return true
    end
    -- Panels own their rectangles. All exposed terrain still accepts orders.
    if session and RADIO.open then
      local hit = RADIO.hitAt(mx, my)
      if hit then
        captured[button] = true
        RADIO.press = hit
        return true
      end
    end
    if session and R.mapOpen and inRect(mx, my, MAP.px, MAP.py, MAP.pw, MAP.ph) then
      captured[button] = true
      -- a click on the map moves the camera there
      if button == 1 and inRect(mx, my, MAP.gx, MAP.gy, MAP.size, MAP.size) then
        local p = currentPlayer()
        local wx = (mx - MAP.gx) / MAP.size * R.mapW
        local wy = (my - MAP.gy) / MAP.size * R.mapH
        p.masterScreenx, p.masterScreeny = ZOOM.clampCam(wx - 640, wy - 360)
        p.screenx, p.screeny = p.masterScreenx, p.masterScreeny
        xmomentum, ymomentum = 0, 0
        playSound('mapClick')
      end
      return true
    end
    if session and button==2 then
      local p=currentPlayer()
      local index,slot=portraitAt(p,mx,my)
      if index then
        session.portraitDrag={index=index,slot=slot,soldier=p.deployedTroops[index]}
        selecting,dragingIcon,mouseOverIconId,mouseDropIconId=false,1,index,0
        for _,s in ipairs(p.deployedTroops) do s.selected=false end
        playSound('iconSlide')
        return true
      end
    end
    if session and not RADIO.FAST.aiming()
      and squad.Orders.click(currentPlayer(),mx,my,button) then
      captured[button]=true
      return true
    end
    if session and button==1 and squad.PHOTO.hit(mx,my) then
      squad.Orders.cancel()
      captured[button]=true
      squad.PHOTO.arm(currentPlayer())
      return true
    end
    if session and session.camera and (button==1 or button==2) then
      captured[button]=true
      squad.PHOTO.click(currentPlayer(),mx,my,button)
      return true
    end
    if session and RADIO.FAST.aiming() and (button==1 or button==2) then
      captured[button]=true
      RADIO.FAST.click(currentPlayer(),mx,my,button)
      return true
    end
    -- a knife takedown (right-click, anywhere)
    -- right click: an armed medical item is put away
    if session and button == 2 and squad.MED.cancel() then
      captured[button] = true
      return true
    end
    if session and button == 2 and not R.mapOpen then
      local okK, hitK = pcall(squad.KNIFE.click, currentPlayer())
      if not okK then log('Knife click error: '..tostring(hitK)) end
      if okK and hitK then
        captured[button] = true
        return true
      end
    end
    -- the ROE selector
    if session and button == 1 then
      local okR, hitR = pcall(squad.ROE.click, currentPlayer(), mx, my)
      if okR and hitR then
        captured[button] = true
        return true
      end
      local okD, hitD = pcall(squad.TRAPS.click, currentPlayer(), mx, my)
      local okMc, hitMc = pcall(squad.MED.click, currentPlayer(), mx, my)
      if not okMc then log('Medical click error: ' .. tostring(hitMc)) end
      local okV, hitV = false, false
      if not (okMc and hitMc) then okV, hitV = pcall(squad.VILLAGE.click, currentPlayer(), mx, my) end
      if (okD and hitD) or (okMc and hitMc) or (okV and hitV) or squad.SPOT.click(currentPlayer(), mx, my) then
        captured[button] = true
        return true
      end
      -- a footprint: conceal it
      local p = currentPlayer()
      local okT, hit = pcall(squad.VC.clickTrack, p, mx, my)
      if okT and hit then
        captured[button] = true
        return true
      end
    end
    return false
  end

  local function onRelease(mx, my, button, ...)
    if session and button==2 and session.portraitDrag then
      dropPortrait(mx,my)
      return true
    end
    if session and session.confirmLeave then
      local choice=R.leaveChoice(mx,my)
      if button==1 and choice and choice==session.leavePress then R.leaveDecision(choice) end
      session.leavePress=nil
      return true
    end
    if session and RADIO.press and captured[button] then
      captured[button] = nil
      local hit = RADIO.hitAt(mx, my)
      if button == 1 and hit == RADIO.press then RADIO.click(currentPlayer(), hit) end
      RADIO.press = nil
      return true
    end
    if desk.notice and captured[button] then
      captured[button] = nil
      if button == 1 then
        desk.notice = nil
        playSound('paperGrab')
      end
      return true
    end
    if captured[button] then
      captured[button] = nil
      if onMainMenu() and deskReady() then
        if button==1 and desk.screen=='tour' then
          if desk.tourPress and squad.MEMO.tourHit(mx,my) then squad.MEMO.acknowledgeTour(currentPlayer()) end
          desk.tourPress=nil
        elseif button==1 and desk.screen=='deck' then
          local hit=squad.DECK.at(currentPlayer(),mx,my)
          if hit and hit==desk.deckPress then squad.DECK.click(currentPlayer(),hit) end
          desk.deckPress=nil
        elseif button==1 and not desk.screen and desk.deckPress=='open' then
          desk.deckPress=nil
          if squad.DECK.hit(mx,my) then
            squad.DECK.tab,squad.DECK.page=1,1
            desk.screen='deck'
            playSound('paperGrab')
          end
        elseif button == 1 and desk.screen == 'squad' then
          if squad.release(mx, my) then desk.screen = nil end
        elseif button == 1 and desk.screen == 'armory' then
          if armory.releaseAt(mx, my) then desk.screen = nil playSound('paperGrab') end
        elseif button == 1 and desk.screen == 'career' then
          local cl = FOLDER.close
          local nr = SQ.nameRect
          if SQ.nameEdit then squad.endNameEdit(true) end
          if squad.resetClick(mx, my) then
            -- (Reset profile and its confirmation)
          elseif inRect(mx, my, cl.x, cl.y, cl.w, cl.h) then
            desk.screen = nil
            playSound('paperGrab')
          elseif nr and inRect(mx, my, nr[1], nr[2], nr[3], nr[4]) then
            SQ.nameEdit = squad.career(currentPlayer()).name
            playSound('paperSound')
          end
        elseif button == 1 and desk.screen == 'report' then
          local r = REPORT.click(mx, my)
          if r == 'close' then
            desk.screen = nil
            playSound('paperGrab')
          elseif r == 'card' then
            desk.screen = 'killcard'
            playSound('paperGrab')
          end
        elseif button == 1 and desk.screen == 'memo' then
          local okM, done = pcall(squad.MEMO.click, currentPlayer(), mx, my)
          if not okM then log('Memo error: ' .. tostring(done)) done = true end
          if done then desk.screen = nil end
        elseif button == 1 and desk.screen == 'intel' then
          squad.INTEL.click(currentPlayer(), mx, my)
        elseif button == 1 and desk.screen == 'killcard' then
          if REPORT.kcClick(mx, my) then
            desk.screen = nil
            playSound('paperGrab')
          end
        elseif button == 1 and desk.screen == 'deploy' then
          local r = squad.deployClick(mx, my)
          if r == 'close' then
            desk.screen = nil
            playSound('paperGrab')
          elseif r == 'start' then
            desk.screen = nil
            playSound('mapClick')
            pendingStart = true   -- started on the next update, outside the click
          end
        elseif button == 1 and desk.screen then
          if inRect(mx, my, BACK_BTN.x, BACK_BTN.y, BACK_BTN.w, BACK_BTN.h) then
            desk.screen = nil
            playSound('paperGrab')
          end
        elseif button == 1 and desk.pressed and deskItemAt(mx, my) == desk.pressed then
          deskAction(desk.pressed)
        end
        desk.pressed = nil
        return true
      end
      if onMainMenu() and button == 1 and inRect(mx, my, MENU_BTN.x, MENU_BTN.y, MENU_BTN.w, MENU_BTN.h) then
        playSound('weaponInspect' .. math.random(1, 5))
        pendingStart = true   -- started on the next update, outside the click
      end
      return true
    end
    return false
  end

  -- Clicks are taken at the event-handler level (love.handlers), which the
  -- game loop calls before love.mousepressed. A mod or loader that later
  -- replaces love.mousepressed without chaining can't bypass the table.
  local handlers = love.handlers
  -- Dispatch patrol toggles once, even if another mod replaces keypressed.
  local patrolKey = love.keypressed
  if handlers and handlers.keypressed then
    local dispatch = handlers.keypressed
    handlers.keypressed = function(key, scancode, repeated, ...)
      if session and not R.debugOpen() and (key == 'm' or key == 'r' or groupKey(key,scancode)
        or key=='p' or key=='k' or squad.ITEM_KEYS[key] or squad.MED.KEYS[key] or session.confirmLeave) then
        if not repeated then return patrolKey(key, scancode, repeated, ...) end
        return
      end
      return dispatch(key, scancode, repeated, ...)
    end
  end
  if handlers and handlers.wheelmoved then
    local hw = handlers.wheelmoved
    handlers.wheelmoved = function(dx, dy, ...)
      if session and session.confirmLeave then return end
      if R.debugOpen() then return hw(dx, dy, ...) end     -- Cheeki's debug menu is in front
      if session and RADIO.open and RADIO.logOpen then
        local x,y=love.mouse.getPosition()
        if math.abs(x-640)<=168*RADIO.S and math.abs(y-360)<=138*RADIO.S then
          RADIO.scrollLog(dy or 0)
          return
        end
      end
      if onMainMenu() and desk.screen == 'armory' then armory.wheel(dy or 0) return end
      if session then
        local mx, my = love.mouse.getPosition()
        ZOOM.wheel(dy or 0, mx, my)
        return
      end
      return hw(dx, dy, ...)
    end
  end
  if handlers and handlers.mousepressed and handlers.mousereleased then
    local hp, hr = handlers.mousepressed, handlers.mousereleased
    -- on the zoomed map, vanilla gets the position the zoomed view stands for
    local function toGame(fn, mx, my, button, ...)
      if session and ZOOM.z ~= 1 and not R.debugOpen() then
        ZOOM.gen = ZOOM.gen + 1
        if not ZOOM.overHud(mx, my) then
          local vx, vy = ZOOM.toVanilla(mx, my)
          return ZOOM.inWorld(fn, vx, vy, button, ...)
        end
      end
      return fn(mx, my, button, ...)
    end
    handlers.mousepressed = function(mx, my, button, ...)
      if R.debugOpen() then return hp(mx, my, button, ...) end   -- the debug menu takes the click
      if onPress(mx, my, button, ...) then return end
      if button == 1 then ZOOM.selRaw = { mx, my } end
      return toGame(hp, mx, my, button, ...)
    end
    handlers.mousereleased = function(mx, my, button, ...)
      if R.debugOpen() then
        if session and button==2 and session.portraitDrag then dropPortrait(mx,my) end
        return hr(mx, my, button, ...)
      end
      if onRelease(mx, my, button, ...) then return end
      return toGame(hr, mx, my, button, ...)
    end
  else
    love.mousepressed = function(mx, my, button, ...)
      if onPress(mx, my, button, ...) then return end
      if originalPress then return originalPress(mx, my, button, ...) end
    end
    love.mousereleased = function(mx, my, button, ...)
      if onRelease(mx, my, button, ...) then return end
      if originalRelease then return originalRelease(mx, my, button, ...) end
    end
  end

  function R.drawPatrol(p)
    R.patrolDrawn = true
    local g = love.graphics
    g.push('all')
    g.origin()
    g.setScissor()
    g.setShader()
    g.setBlendMode('alpha')
    g.setColor(1,1,1,1)
    if g.setStencilTest then g.setStencilTest() end
    if g.setColorMask then g.setColorMask(true,true,true,true) end
    if ZOOM.z ~= 1 and rawget(_G, 'selecting') and ZOOM.selRaw and love.mouse.isDown(1) then
      local mx, my = love.mouse.getPosition()
      g.setColor(0, 150 / 255, 0, 1)
      g.rectangle('line', ZOOM.selRaw[1], ZOOM.selRaw[2], mx - ZOOM.selRaw[1], my - ZOOM.selRaw[2])
    end
    if RADIO.air then RADIO.FAST.fly(g) end
    drawSessionHud(g, p)
    -- search results (R.topNote), at the top of the screen
    if R.note and not R.debugOpen() then
      g.setFont(font(16))
      outlinedText(g, R.note.text, 190, 56, 900, 'center', 0.98, 0.88, 0.57, math.min(1, R.note.t * 2))
    end
    if not R.debugOpen() then                  -- (not over Cheeki's debug menu)
      local okMh, overMed = pcall(squad.MED.hud, g, p)
      if squad.Orders.hud(g,p) or (okMh and overMed) then
      elseif not squad.EnemyTracks.hud(g, p) then
        local okHh, overH = pcall(squad.HVT.hud, g, p, love.mouse.getPosition())
        local okSh, overStruct = true, okHh and overH
        if not overStruct then okSh, overStruct = pcall(squad.BTR.hud,g,p,love.mouse.getPosition()) end
        if not overStruct then okSh, overStruct = pcall(squad.STRUCT.hud, g, p) end
        if not (okSh and overStruct) then pcall(squad.VC.drawHud, g, p) end
      end
      squad.KNIFE.hud(g,p)
      if session.camera and pause~=1 then squad.PHOTO.draw(g,p) end
      if R.mapOpen then drawMap(g, p) end
      local okr, errr = pcall(RADIO.draw, g, p)
      if not okr then log('Radio draw error: ' .. tostring(errr)) RADIO.open = false end
      if RADIO.air then RADIO.FAST.draw(g,p) end
    end
    if session.confirmLeave then R.leaveWarning(g) end
    g.pop()
  end

  love.draw = function(...)
    R.frame = num(R.frame, 0) + 1
    local drawT0 = love.timer.getTime()
    R.patrolDrawn = false
    if originalDraw then originalDraw(...) end
    local g = love.graphics
    g.push('all')
    g.origin()
    g.setScissor()
    local p = currentPlayer()
    if session and p then
      if not R.patrolDrawn then R.drawPatrol(p) end
    elseif onMainMenu() then
      if deskReady() then
        if desk.screen == 'squad' then squad.draw(g)
        elseif desk.screen == 'deploy' then squad.drawDeploy(g)
        elseif desk.screen == 'career' then squad.drawCareer(g)
        elseif desk.screen == 'report' then
          local okD, errD = pcall(REPORT.draw, g)
          if not okD then log('Report draw error: ' .. tostring(errD)) desk.screen = nil end
        elseif desk.screen == 'armory' then armory.draw(g)
        elseif desk.screen == 'tour' then squad.MEMO.draw(g,currentPlayer(),true)
        elseif desk.screen == 'memo' then
          local okM, errM = pcall(squad.MEMO.draw, g, currentPlayer())
          if not okM then log('Memo draw error: ' .. tostring(errM)) desk.screen = nil end
        elseif desk.screen=='deck' then squad.DECK.draw(g,currentPlayer())
        elseif desk.screen == 'intel' then squad.INTEL.draw(g, currentPlayer())
        elseif desk.screen == 'killcard' then
          local okK, errK = pcall(REPORT.kcDraw, g)
          if not okK then log('Kill card draw error: ' .. tostring(errK)) desk.screen = nil end
        elseif desk.screen then drawScreen(g) else drawDesk(g) end
      else
        drawMenuButton(g)   -- fallback if the table art did not load
      end
      if desk.notice then squad.drawNotice(g, desk.notice) end
    end
    if message and messageTimer > 0 then
      g.setFont(font(14))
      outlinedText(g, message, 10, 690, 1260, 'center', 0.98, 0.88, 0.57, 1)
    end
    g.pop()
    if session then
      pcall(HITCH.drawWarm)
      HITCH.drawTime(love.timer.getTime() - drawT0)
    end
  end

  log('v0.78.0 installed: commander\'s table main menu (table art ' .. (deskReady() and 'loaded' or 'MISSING, using the fallback button') .. ').')
  return loop
end
end
