--@export (none)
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

