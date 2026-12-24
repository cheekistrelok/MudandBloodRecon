--@export (none)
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

