--@export (none)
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
  for _, s in ipairs(made or {}) do
    if s.reconUnit == 'commander' then
      s.tag = squad.VC.byId.commander.tag     -- the man in the photograph
      s.reconHVT, s.name = true, h.name
      s.trackName = h.name
    end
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
  site(field, { kind = 'hvtCache', img = 'reconStruct_cache', dead = 'reconStruct_cache_dead', size = 26, r = 140,
    name = h.name:gsub('^%u', string.lower), abbr = 'AC', hp = 120, cover = { 90, 40 }, rubble = 20, range = 1400,
    clearR = 220, intel = 3,
    extras = { { 'ammoCrateLargeClosed', -90, -40, 10, .3, 'crate1_destroyed' }, { 'ammoCrateLargeClosed', 80, 30, 10, -.4, 'crate1_destroyed' },
      { 'ammoCrateMedClosed', 20, 90, 10, 1.2, 'barrelDebris3' }, { 'ammoCrateMedClosed', -40, 80, 10, .7, 'barrelDebris1' },
      { 'gunCrate', 100, -70, 4, .2, 'crate1_destroyed' }, { 'sandBags', 0, -130, 10, 0 }, { 'sandBags', 0, 140, 10, 0 } },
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
    extras = { { 'antena_floor', 0, 0, 14, 0 }, { 'reconStruct_relay', 110, 40, 18, .5, 'reconStruct_relay_dead' },
      { 'reconStruct_bunker', -100, 70, 18, -.3, 'reconStruct_bunker_dead' }, { 'sandBags', 60, -110, 10, .2 },
      { 'sandBags', -70, -100, 10, -.4 } },
    onDestroy = function(p, s) H.complete('(the station is off the air)') end }, lzx, lzy)
end

-- ---- deaths --------------------------------------------------------------------------
function H.died(p, s)
  if not s.reconHVT or H.done then return end
  if H.target == 'commander' and s.reconUnit == 'commander' then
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

local function zsuHit(p, t, dmg)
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
  -- seen by the squad: shown for 20 s
  for _, a in ipairs(squad.VC.alive(p)) do
    local d2 = (a.x - z.x) ^ 2 + (a.y - z.y) ^ 2
    if d2 < 300 * 300 or (d2 < 1100 * 1100 and squad.VC.sees(a.x, a.y, z.x, z.y)) then
      if not z.spotted then
        z.spotted = true
        R.topNote(tostring(a.name or 'A Ranger') .. ': "Tracked vehicle! It\'s the Shilka!"')
      end
      z.seenT = 20
    end
  end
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
      z.seenT = math.max(z.seenT, 8)
      if kind == 'air' then
        if rnd(1, 100) <= 35 then HELI.critical(p) end
        HELI.soundAt('metalHit' .. rnd(1, 6), HELI.x, HELI.y, 0.9)
      else
        for _, a in ipairs(squad.VC.alive(p)) do
          if (a.x - tx) ^ 2 + (a.y - ty) ^ 2 < 90 * 90 and rnd(1, 100) <= 45 then zsuHit(p, a, rnd(20, 60)) end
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
  z.seenT = math.max(num(z.seenT, 0), 8)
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
