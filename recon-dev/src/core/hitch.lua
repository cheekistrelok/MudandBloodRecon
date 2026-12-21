--@export HITCH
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
