--@export (none)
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

