--@export (none)
-- ---------------------------------------------------------------------------
-- A Huey shot down, after the old Recon flash game (combat2 and the
-- hueyChopper clips):
--   Any VC within 1280 px of a Huey (flash: 800 x 1.6), not pinned and not
--   running, shoots at it (the door-gun scan, every 0.5 s, 30 % of the time).
--   A shot hits 20 % of the time (spark, metal ricochet); 1 % is a critical
--   hit: "A chopper has been critically damaged by ground fire!!!", damage
--   sound and the cockpit alarm. The second critical brings it down.
--   Going down: the rotor sound stops, the crash sound plays, and for 5 s it
--   carries on the way it was going, slowing down, spinning faster and faster
--   and dropping, trailing black smoke. Where it comes down: an explosion,
--   the wreck (the crashed Huey structure, spotted, with cover) and the
--   trees flattened round it; the camera goes to it. Rangers aboard are put
--   on the ground round it, pinned, each losing 0-99 health (the dead stay
--   dead). The flight is gone; another can be called.
--   K (in a mission): the Huey on the map goes down (for testing).
-- ---------------------------------------------------------------------------
HELI.FIRE_RANGE = 1280
HELI.HIT, HELI.CRIT, HELI.DOWN = 20, 1, 2
HELI.CRASH_T = 5
HELI.smoke = HELI.smoke or {}

-- the crash sounds carry: full volume near the screen, never below 40 %
-- (HELI.soundAt follows the game's stepScale, silent past ~1250 px)
function HELI.loudAt(name, x, y, vol)
  local src = rawget(_G, name)
  if not (src and src.clone) then log('Missing sound ' .. tostring(name)) return end
  local p = currentPlayer()
  local cx, cy = num(p and p.screenx, 0) + 640, num(p and p.screeny, 0) + 360
  local d = math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2)
  pcall(function()
    local c = src:clone()
    c:setVolume(clamp((vol or 1) * (1.25 - d / 4000), 0.4, 1))
    c:play()
  end)
end

-- one VC's shot at the Huey (from HELI.updateGuns' scan)
function HELI.groundFire(p, t, d2, aircraft)
  local craft=aircraft or HELI
  if not craft.active or craft.phase == 'crash' then return end
  if d2 > HELI.FIRE_RANGE * HELI.FIRE_RANGE or not t.vc or t.vc.mode == 'flee' or num(t.pinned, 0) ~= 0 then return end
  local rnd = love.math.random
  if rnd() >= 0.3 then return end
  t.flagged = math.max(num(t.flagged, 0), 15)
  t.rotation = math.atan2(craft.y - t.y, craft.x - t.x) - math.pi / 2
  local snd = type(t.weapon) == 'table' and t.weapon.sound
  if snd then HELI.soundAt(snd, t.x, t.y, 0.8) end
  local roll = rnd(1, 100)
  if roll <= HELI.HIT then
    local a, r = rnd() * math.pi * 2, rnd() * 40 * (craft.scale or 1)
    craft.sparks = craft.sparks or {}
    craft.sparks[#craft.sparks + 1] = { x = craft.x + math.cos(a) * r, y = craft.y + math.sin(a) * r, t = 0.25,
      img = 'spark' .. rnd(1, 3), rot = rnd() * math.pi * 2 }
    HELI.soundAt('metalHit' .. rnd(1, 6), craft.x, craft.y, 0.9)
  end
  if not aircraft and roll <= HELI.CRIT then HELI.critical(p) end
end

function HELI.critical(p)
  if not HELI.active or HELI.phase == 'crash' then return end
  HELI.damage = num(HELI.damage, 0) + 1
  R.topNote('A chopper has been critically damaged by ground fire!!!')
  HELI.loudAt('reconChopperDamage' .. love.math.random(1, 3), HELI.x, HELI.y, 1)
  HELI.loudAt('reconChopperAlarm', HELI.x, HELI.y, 0.8)
  if HELI.damage >= HELI.DOWN then HELI.goDown(p) end
end

-- the Huey goes down from where it is, the way it was going
function HELI.goDown(p, why)
  if not HELI.active or HELI.phase == 'crash' then return false end
  HELI.phase, HELI.crashT, HELI.spin = 'crash', 0, 0
  HELI.scale0 = HELI.scale or HELI.AIR
  HELI.cvx, HELI.cvy = num(HELI.vx, 0), num(HELI.vy, 0)
  HELI.smokeT = 0
  HELI.stopSound()
  HELI.loudAt('reconChopperAlarm', HELI.x, HELI.y, 0.8)
  HELI.loudAt('reconChopperCrash', HELI.x, HELI.y, 1)
  log('Huey going down' .. (why and (' (' .. why .. ')') or '') .. '.')
  return true
end

local function puff(x, y, big)
  local rnd = love.math.random
  HELI.smoke[#HELI.smoke + 1] = { x = x + rnd(-10, 10), y = y + rnd(-10, 10), t = 0, life = (big and 2.6 or 1.6) + rnd(),
    s = (big and 1.6 or 0.7) + rnd() * 0.5, rot = rnd() * math.pi * 2, vr = (rnd() - 0.5) * 1.5,
    vx = rnd(-14, 14), vy = rnd(-14, 14), img = 'blackSmokeBall' .. rnd(1, 3) }
end

function HELI.updateSmoke(dt)
  for i = #HELI.smoke, 1, -1 do
    local m = HELI.smoke[i]
    m.t = m.t + dt
    m.x, m.y, m.rot = m.x + m.vx * dt, m.y + m.vy * dt, m.rot + m.vr * dt
    if m.t >= m.life then table.remove(HELI.smoke, i) end
  end
end

function HELI.drawSmoke()
  if #HELI.smoke == 0 then return end
  local g = love.graphics
  g.push('all')
  for _, m in ipairs(HELI.smoke) do
    local i = rawget(_G, m.img)
    local k = m.t / m.life
    local s = m.s * (0.6 + k * 1.6)
    g.setColor(1, 1, 1, 0.75 * (1 - k))
    if type(i) == 'userdata' then
      g.draw(i, m.x, m.y, m.rot, s, s, i:getWidth() / 2, i:getHeight() / 2)
    else
      g.setColor(0.1, 0.1, 0.1, 0.5 * (1 - k))
      g.circle('fill', m.x, m.y, 20 * s)
    end
  end
  g.pop()
end

-- where it comes down
function HELI.impact(p)
  local rnd = love.math.random
  local x = clamp(HELI.x, 200, R.mapW - 200)
  local y = clamp(HELI.y, 200, R.mapH - 200)
  local aboard = HELI.troops or {}
  for _, t in ipairs(aboard) do t.x, t.y = -9000, -9000 end        -- (out of the blast)
  HELI.carried = nil
  local boom = rawget(_G, 'createExplosion')
  if type(boom) == 'function' then pcall(boom, 'tntExplosion', x, y) end
  HELI.loudAt('reconChopperExplo', x, y, 1)
  for _ = 1, 8 do puff(x, y, true) end
  for _, t in ipairs(aboard) do
    t.reconAboard,t.reconSeat=nil,nil
    t.selected = false
    t.x, t.y = x + rnd(-160, 160), y + rnd(-160, 160)
    t.targetx, t.targety = t.x, t.y
    if num(t.dead, 0) ~= 0 or num(t.health, 0) <= 0 then
      pcall(squad.MED.placeBody, p, t, t.x, t.y)
    else
      t.health = num(t.health, 0) - rnd(0, 99)
      if type(spawnBlood) == 'function' then pcall(spawnBlood, t) end
      if t.health <= 0 then
        if type(death) == 'function' then pcall(death, t) end
      else
        t.pinned, t.state, t.stateTimer = 1, 'pinned', 3
      end
    end
  end
  pcall(squad.STRUCT.addWreck, p, x, y, rnd() * math.pi * 2)
  -- the camera goes to it
  if p and ZOOM.clampCam then
    p.masterScreenx, p.masterScreeny = ZOOM.clampCam(x - 640, y - 360)
    p.screenx, p.screeny = p.masterScreenx, p.masterScreeny
    xmomentum, ymomentum = 0, 0
  end
  log(string.format('Huey down at %s (%d aboard).', sectorName(x, y), #aboard))
  HELI.troops, HELI.carried = {}, nil
  HELI.active, HELI.phase, HELI.damage, HELI.spin = false, nil, 0, 0
  HELI.dust, HELI.guns = {}, nil
  HELI.stopSound()
end

function HELI.crashUpdate(p, dt)
  if rawget(_G, 'pause') == 1 then return end
  dt = math.min(dt or 0, 0.05)
  HELI.crashT = HELI.crashT + dt
  local k = math.min(1, HELI.crashT / HELI.CRASH_T)
  -- on the way it was going, slowing down
  local f = 1 - 0.85 * k
  HELI.x, HELI.y = HELI.x + HELI.cvx * f * dt, HELI.y + HELI.cvy * f * dt
  -- spinning faster and faster, dropping
  HELI.spin = HELI.spin + (2.5 + 7 * k) * dt
  HELI.scale = HELI.scale0 + (HELI.GROUND * 0.9 - HELI.scale0) * k
  HELI.rotorT = HELI.rotorT + dt * (1 - 0.6 * k)
  HELI.smokeT = HELI.smokeT - dt
  if HELI.smokeT <= 0 then
    HELI.smokeT = 0.06
    puff(HELI.x, HELI.y)
  end
  HELI.carry()
  if HELI.crashT >= HELI.CRASH_T then HELI.impact(p) end
end

-- the flight update: the crash, else as before (its speed noted for a crash)
local baseUpdate = HELI.update
function HELI.update(p, dt)
  HELI.updateSmoke(math.min(dt or 0, 0.05))
  if HELI.active and HELI.phase == 'crash' then
    if HELI.pending and rawget(_G, 'pause') ~= 1 then
      HELI.pending.t = HELI.pending.t - math.min(dt or 0, 0.05)
    end
    return HELI.crashUpdate(p, dt)
  end
  local x0, y0 = HELI.x, HELI.y
  baseUpdate(p, dt)
  local step = math.min(dt or 0, 0.05)
  if HELI.active and x0 and step > 0 and rawget(_G, 'pause') ~= 1 then
    HELI.vx, HELI.vy = (HELI.x - x0) / step, (HELI.y - y0) / step
  end
end
