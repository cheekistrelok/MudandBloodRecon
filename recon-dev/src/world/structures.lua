--@export (none)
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
