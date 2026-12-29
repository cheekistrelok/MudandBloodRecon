--@export (none)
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

