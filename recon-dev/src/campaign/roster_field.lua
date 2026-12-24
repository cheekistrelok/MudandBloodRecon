--@export (none)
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

