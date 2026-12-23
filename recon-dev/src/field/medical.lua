--@export (none)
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
  if MED.dead(b) then MED.removeCorpse(p, b) end
  a.reconCarry, b.reconCarriedBy = b, a
  b.reconStepX, b.reconStepY = nil, nil
  a.reconSpeed0 = num(a.speed, 1)
  a.speed = a.reconSpeed0 * MED.SLOW
  b.selected = false
  b.x, b.y, b.targetx, b.targety = -9000, -9000, -9000, -9000
  sound('reconMedPickup', nil, a.x, a.y)
  note(string.format('%s picks up %s.', tostring(a.name or 'A Ranger'), tostring(b.name or 'the body')))
  return true
end

-- the carrier lets go; onGround: put him on the ground (else he goes where the
-- caller puts him, e.g. into a Huey)
function MED.release(p, a, onGround)
  local b = a.reconCarry
  if not b then return nil end
  a.reconCarry, b.reconCarriedBy = nil, nil
  if a.reconSpeed0 then a.speed, a.reconSpeed0 = a.reconSpeed0, nil end
  if onGround then
    local ang = love.math.random() * math.pi * 2
    MED.placeBody(p, b, a.x + math.cos(ang) * 22, a.y + math.sin(ang) * 22)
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
          b.x, b.y, b.targetx, b.targety = -9000, -9000, -9000, -9000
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
        s.reconDowned, s.reconStab = nil, nil
        s.pinned = 0
      end
    end
  end
  if MED.armed and not MED.able(MED.armed.user) then MED.armed = nil end
end

-- ---- drawing -------------------------------------------------------------------
-- the man over the shoulder (assets/sprites/reconCarry_idle / _moving / _aim),
-- turned with the carrier, at the soldiers' scale
MED.CARRY_SCALE, MED.CARRY_OX, MED.CARRY_OY = 0.5, 0, 0
function MED.drawWorld(p)
  local g = love.graphics
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.reconCarry and type(s.x) == 'number' then
      local st = tostring(s.state or '')
      local frame = 'idle'
      if st == 'aim' or st == 'fire' or st:match('[Ff]ire') or num(s.aim, 0) > 0 then frame = 'aim'
      elseif type(s.targetx) == 'number' and ((s.targetx - s.x) ^ 2 + (s.targety - s.y) ^ 2) > 16 then frame = 'moving' end
      local i = rawget(_G, 'reconCarry_' .. frame)
      if type(i) == 'userdata' then
        g.setColor(1, 1, 1, 1)
        g.draw(i, s.x, s.y, num(s.rotation, 0), MED.CARRY_SCALE, MED.CARRY_SCALE,
          i:getWidth() / 2 + MED.CARRY_OX, i:getHeight() / 2 + MED.CARRY_OY)
      end
    end
  end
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
  if not b then return false end
  local text
  if MED.dead(b) then text = tostring(b.name) .. ' (dead). Select a Ranger next to him and click to carry him.'
  elseif num(b.reconStab, 0) > 0 then text = string.format('%s: down, stabilized (%d s), %d health. Click to carry; F / I / N to treat.',
    tostring(b.name), math.ceil(b.reconStab), math.floor(num(b.health, 0)))
  else text = string.format('%s: down and bleeding, %d health. Click to carry; F / I / N to treat.', tostring(b.name),
    math.floor(num(b.health, 0))) end
  g.setFont(font(13))
  outlinedText(g, text, clamp(mx + 16, 4, 942), clamp(my - 56, 4, 560), 330, 'left', 0.98, 0.88, 0.57, 1)
  return true
end
