--@export DEPLOY, SKILLS, COMBAT_PER_POINT, RANK_ICONS, INK2, FOLDER, squadTex, squadFocus, squadHover, squadPress, typeFont, dayIndex, skillTable, statTable, rankOf, pointsLeft, raiseSkill, alive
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

