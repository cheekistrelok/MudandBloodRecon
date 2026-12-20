--@export (none)
-- ---------------------------------------------------------------------------
-- Door guns: an M60 in each cabin door (the game's M1919: its stats and
-- sound), crewed by door gunners of combat skill 45. Each covers its side
-- (150 degrees), turns to its target and fires bursts on its own at
-- spotted enemies, whoever rides in the cabin. Flying over enemies (and
-- being shot at) spots them. Enemies near it shoot back: for now a hit
-- only sparks and rings on the airframe.
-- ---------------------------------------------------------------------------
HELI.GUN_ARC = math.rad(75)
HELI.GUN_SKILL = 45
HELI.GUN_RANGE = 3                       -- the M60s reach 3x the m1919's range
HELI.SPOT = 480 * 3                      -- the crew spots within this (3x, to match the guns)
HELI.DOOR = { 40, 31 }                   -- door mounts from the rotor hub (full-size art frame, x mirrored per side)

function HELI.gunStats()
  if HELI.gunW then return HELI.gunW end
  local w = {}
  if type(weaponCreator) == 'function' then pcall(weaponCreator, w, 'm1919') end
  w.damage = num(w.damage, 30)
  w.range = math.min(num(w.range, 900), 1000) * HELI.GUN_RANGE
  w.sound = (type(w.sound) == 'string' and rawget(_G, w.sound)) and w.sound or 'm1919Sound'
  HELI.gunW = w
  return w
end

-- a door's mount (world) and the direction it faces out of the cabin
function HELI.doorPos(side)
  local s = HELI.scale or 1
  local rot = HELI.heading - math.pi / 2 + num(HELI.spin, 0)
  local lx, ly = HELI.DOOR[1] * side * s, HELI.DOOR[2] * s
  local c, sn = math.cos(rot), math.sin(rot)
  return HELI.x + lx * c - ly * sn, HELI.y + lx * sn + ly * c, side > 0 and rot or rot + math.pi
end

function HELI.angleDiff(a, b) return (a - b + math.pi) % (2 * math.pi) - math.pi end

function HELI.soundAt(name, x, y, vol)
  local src = rawget(_G, name)
  if not (src and src.clone) then return end
  pcall(function()
    local c = src:clone()
    local step = rawget(_G, 'stepScale')
    local v = vol or 1
    if type(step) == 'function' then v = v * clamp(num(step({ x = x, y = y }), 1), 0, 1) end
    c:setVolume(v)
    c:play()
  end)
end

function HELI.updateGuns(p, dt)
  if not HELI.active then HELI.guns = nil HELI.sparks = {} return end
  dt = math.min(dt or 0, 0.05)
  local rnd = love.math.random
  HELI.sparks = HELI.sparks or {}
  for i = #HELI.sparks, 1, -1 do
    local sp = HELI.sparks[i]
    sp.t = sp.t - dt
    if sp.t <= 0 then table.remove(HELI.sparks, i) end
  end
  -- how fast it moves (shooting from a fast chopper is harder)
  local speed = 0
  if HELI.lastX then speed = math.sqrt((HELI.x - HELI.lastX) ^ 2 + (HELI.y - HELI.lastY) ^ 2) / math.max(dt, 0.001) end
  HELI.lastX, HELI.lastY = HELI.x, HELI.y
  local w = HELI.gunStats()
  if not HELI.guns then
    HELI.guns = {}
    for _, side in ipairs({ 1, -1 }) do
      local _, _, out = HELI.doorPos(side)
      HELI.guns[#HELI.guns + 1] = { side = side, aim = out, cool = rnd() * 0.5, burst = 0, flash = 0 }
    end
  end
  -- spotting: flying over, and being shot at
  HELI.spotT = num(HELI.spotT, 0) - dt
  local spot = HELI.spotT <= 0
  if spot then HELI.spotT = 0.5 end
  local enemies = {}
  for _, t in ipairs(p.deployedTroops or {}) do
    if t.faction ~= 'allied' and num(t.dead, 0) == 0 and num(t.health, 0) > 0 and type(t.x) == 'number' then
      local d2 = (t.x - HELI.x) ^ 2 + (t.y - HELI.y) ^ 2
      if d2 < (w.range + 200) ^ 2 then
        enemies[#enemies + 1] = { t, d2 }
        if spot and d2 < HELI.SPOT * HELI.SPOT then t.flagged = math.max(num(t.flagged, 0), 15) end
      end
      -- Ground fire has its own range independent of the door guns.
      if spot then HELI.groundFire(p, t, d2) end
    end
  end
  -- the guns
  for _, gun in ipairs(HELI.guns) do
    gun.flash = math.max(0, gun.flash - dt)
    gun.cool = gun.cool - dt
    local gx, gy, out = HELI.doorPos(gun.side)
    if HELI.phase == 'crash' then
      -- going down: the gun stays as it was on the spinning body, silent
      gun.rel = gun.rel or HELI.angleDiff(gun.aim, out)
      gun.aim, gun.target, gun.flash = out + gun.rel, nil, 0
    else
    gun.rel = nil
    -- the nearest spotted enemy in its arc
    local best, bd = nil, w.range * w.range
    for _, e in ipairs(enemies) do
      local t = e[1]
      if num(t.flagged, 0) > 0 then
        local d2 = (t.x - gx) ^ 2 + (t.y - gy) ^ 2
        if d2 < bd and math.abs(HELI.angleDiff(math.atan2(t.y - gy, t.x - gx), out)) <= HELI.GUN_ARC then best, bd = t, d2 end
      end
    end
    local want = best and math.atan2(best.y - gy, best.x - gx) or out
    -- turn (the aim stays inside the arc)
    local cur = HELI.angleDiff(gun.aim, out)
    local goal = clamp(HELI.angleDiff(want, out), -HELI.GUN_ARC, HELI.GUN_ARC)
    cur = cur + clamp(goal - cur, -4 * dt, 4 * dt)
    gun.aim = out + cur
    gun.target = best
    if best and math.abs(HELI.angleDiff(want, gun.aim)) < math.rad(8) and gun.cool <= 0 then
      if gun.burst <= 0 then gun.burst = rnd(6, 12) end
      gun.burst = gun.burst - 1
      gun.cool = gun.burst > 0 and 0.11 or (0.6 + rnd() * 0.8)
      gun.flash = 0.06
      gun.mf = 'muzzleFlash' .. rnd(1, 5)
      local d = math.sqrt(bd)
      gun.tx, gun.ty = best.x + rnd(-14, 14), best.y + rnd(-14, 14)
      HELI.soundAt(w.sound, gx, gy, 0.9)
      local chance = HELI.GUN_SKILL / 100 * (1 - 0.6 * d / w.range) * (speed > 60 and 0.6 or 1)
      if rnd() < chance then
        local dmg = rnd(1, math.max(1, math.floor(w.damage)))
        best.health = num(best.health, 0) - dmg
        best.flagged = math.max(num(best.flagged, 0), 15)
        if type(spawnBlood) == 'function' then pcall(spawnBlood, best) end
        if best.health <= 0 then
          if type(death) == 'function' then pcall(death, best) end
        elseif rnd() < 0.3 then
          best.pinned, best.state = 1, 'pinned'
        end
      end
    end
    end
  end
end

-- the guns, muzzle flashes, tracers and sparks (after the body)
function HELI.drawGuns()
  if not HELI.active or not HELI.guns then return end
  local g = love.graphics
  local s = HELI.scale or 1
  g.push('all')
  -- the gun is the art's own door gun (assets/sprites/reconHuey_gun, cut out
  -- of the body): it pivots at the door and points along its aim
  local art = rawget(_G, 'reconHuey_gun')
  if type(art) == 'userdata' then pcall(function() art:setFilter('nearest', 'nearest') end) end
  for _, gun in ipairs(HELI.guns) do
    local gx, gy = HELI.doorPos(gun.side)
    local L = (type(art) == 'userdata' and art:getWidth() * 2 or 34) * s
    local ex, ey = gx + math.cos(gun.aim) * L, gy + math.sin(gun.aim) * L
    g.setColor(1, 1, 1, 1)
    if type(art) == 'userdata' then
      g.draw(art, gx, gy, gun.aim, 2 * s, 2 * s * gun.side, 0, art:getHeight() / 2)
    else
      g.setColor(0.08, 0.08, 0.07, 1)
      g.setLineWidth(2 * s)
      g.line(gx, gy, ex, ey)
    end
    if gun.flash > 0 then
      local mf = rawget(_G, gun.mf or 'muzzleFlash1')
      if type(mf) == 'userdata' then
        g.setColor(1, 1, 1, 1)
        g.draw(mf, ex, ey, gun.aim, 0.6 * s, 0.6 * s, 0, mf:getHeight() / 2)
      end
      if gun.tx then
        g.setColor(1, 0.85, 0.4, 0.55)
        g.setLineWidth(1)
        g.line(ex, ey, gun.tx, gun.ty)
      end
    end
  end
  for _, sp in ipairs(HELI.sparks or {}) do
    local im = rawget(_G, sp.img)
    g.setColor(1, 1, 1, math.min(1, sp.t * 6))
    if type(im) == 'userdata' then
      g.draw(im, sp.x, sp.y, sp.rot, 0.6, 0.6, im:getWidth() / 2, im:getHeight() / 2)
    else
      g.setColor(1, 0.9, 0.4, 1)
      g.circle('fill', sp.x, sp.y, 2)
    end
  end
  g.pop()
end

