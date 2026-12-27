--@export HELI
-- ---------------------------------------------------------------------------
-- Helicopter insertion (as in the old Recon flash game)
--
-- A Huey (assets/sprites/reconHuey_*: body, 12 spinning-rotor frames and 30
-- dust frames, the blurred ones stored at half size) comes in from nearby,
-- turning toward the landing zone and slowing down, then settles: its
-- scale drops from 1.3 to 1 (the flash game: 100% -> 75%) while rotor wash
-- kicks up dust. The squad rides under the body until it lands, then gets
-- out and spreads around it with a "go go go" (gogo1-6), and the chopper
-- lifts off (scale back up) and leaves by the nearest map edge. The rotor
-- loop is chopperdistant / chopperclose / chopperfknclose by distance from
-- the middle of the screen, checked once a second, like the flash game.
-- ---------------------------------------------------------------------------
HELI = {
  HUB = { 280, 380 },       -- rotor hub in the 560 x 660 layout; every frame is stored at half
                            -- size (body pixelated, like the vanilla vehicles) and drawn at 2x
  AIR = 1.3, GROUND = 1.0,
  CRUISE = 300,             -- px/s
  SPAWN = 3600,             -- how far out the insertion bird starts (extraction: a map edge)
  SETTLE = 3.5,             -- seconds from AIR to GROUND scale
  active = false,
}

function HELI.aboard()
  return HELI.active and HELI.carried ~= nil and next(HELI.carried) ~= nil
end

function HELI.turnToward(a, b, max)
  local d = (b - a + math.pi) % (2 * math.pi) - math.pi
  return a + clamp(d, -max, max)
end

function HELI.stopSound(aircraft)
  local craft=aircraft or HELI
  if craft.loop then pcall(function() craft.loop:stop() end) end
  craft.loop, craft.loopName = nil, nil
end

-- Some native effects change health directly without going through a damage handler.
function HELI.secure(t)
  t.reconAboard=HELI.mission
  t.reconSeat={health=t.health,dead=t.dead,onFire=t.onFire,bleeding=t.bleeding,morale=t.morale,pinned=t.pinned}
end
function HELI.protect()
  if not HELI.active then return end
  for _,t in ipairs(HELI.troops or {}) do
    local b=t.reconSeat
    if b then
      t.health,t.dead,t.onFire,t.bleeding,t.morale,t.pinned=b.health,b.dead,b.onFire,b.bleeding,b.morale,b.pinned
    end
  end
end
function HELI.carry()
  local carried = {}
  for i, t in ipairs(HELI.troops or {}) do
    local o = HELI.offsets[(i - 1) % #HELI.offsets + 1]
    t.x, t.y = HELI.x + o[1], HELI.y + o[2]
    t.targetx, t.targety = t.x, t.y
    if not t.reconSeat then HELI.secure(t) end
    carried[t] = true
  end
  HELI.carried = carried
end

function HELI.start(field, lz)
  local W, H = R.mapW, R.mapH
  local rnd = love.math.random
  -- come in over the jungle from a nearby point inside the map, preferably
  -- from the side of the nearest map edge
  local best, bestScore
  for i = 0, 15 do
    local a = i / 16 * math.pi * 2
    local px, py = lz.x + math.cos(a) * HELI.SPAWN, lz.y + math.sin(a) * HELI.SPAWN
    local inside = px > 150 and py > 150 and px < W - 150 and py < H - 150
    local edge = math.min(px, py, W - px, H - py)
    local score = (inside and 10000 or 0) - edge + rnd() * 400
    if not bestScore or score > bestScore then best, bestScore = { px, py }, score end
  end
  HELI.x, HELI.y = clamp(best[1], 150, W - 150), clamp(best[2], 150, H - 150)
  HELI.tx, HELI.ty = lz.x, lz.y
  HELI.heading = math.atan2(lz.y - HELI.y, lz.x - HELI.x)
  HELI.speed = HELI.CRUISE
  HELI.scale = HELI.AIR
  HELI.phase = 'approach'
  HELI.damage, HELI.spin = 0, 0
  HELI.mission = 'insert'
  HELI.timer, HELI.dustTimer, HELI.soundCheck, HELI.rotorT = 0, 0, 0, 0
  HELI.dust = {}
  HELI.troops = {}
  for _, s in ipairs(field.deployedTroops or {}) do HELI.troops[#HELI.troops + 1] = s end
  HELI.offsets = { { -12, -16 }, { 12, -16 }, { -12, 16 }, { 12, 16 }, { 0, 0 }, { 0, -30 } }
  HELI.active = true
  HELI.stopSound()
  HELI.carry()
end

function HELI.dismount()
  local rnd = love.math.random
  for _, t in ipairs(HELI.troops) do
    t.reconAboard,t.reconSeat=nil,nil
    t.targetx = HELI.x + rnd(-180, 180)
    t.targety = HELI.y + rnd(-180, 180)
  end
  HELI.troops, HELI.carried = {}, nil
  playSound('reconGogo' .. rnd(1, 6))
  HELI.phase, HELI.timer = 'unload', 1.6
  -- leave by the nearest map edge
  local W, H = R.mapW, R.mapH
  local d = { HELI.x, W - HELI.x, HELI.y, H - HELI.y }
  local m = math.min(d[1], d[2], d[3], d[4])
  if m == d[1] then HELI.tx, HELI.ty = -900, HELI.y
  elseif m == d[2] then HELI.tx, HELI.ty = W + 900, HELI.y
  elseif m == d[3] then HELI.tx, HELI.ty = HELI.x, -900
  else HELI.tx, HELI.ty = HELI.x, H + 900 end
end

function HELI.updateSound(p, dt, aircraft)
  local craft=aircraft or HELI
  craft.soundCheck = craft.soundCheck - dt
  local cx, cy = num(p.screenx, 0) + 640, num(p.screeny, 0) + 360
  local d = math.sqrt((craft.x - cx) ^ 2 + (craft.y - cy) ^ 2)
  if craft.soundCheck <= 0 or not craft.loop then
    craft.soundCheck = 1
    local name = d > 1000 and 'reconChopperDistant' or (d > 500 and 'reconChopperClose' or 'reconChopperVeryClose')
    if name ~= craft.loopName then
      HELI.stopSound(aircraft)
      local src = rawget(_G, name)
      if src and type(src.clone) == 'function' then
        local ok, s = pcall(function() return src:clone() end)
        if ok and s then
          s:setLooping(true)
          s:play()
          craft.loop = s
        end
      end
      craft.loopName = name
    end
  end
  if craft.loop then pcall(function() craft.loop:setVolume(clamp(1.5 - d / 3000, 0.2, 1)) end) end
end

function HELI.secondary(p)
  return HELI.request('extract',true)
end
function HELI.waypoint()
  HELI.tx,HELI.ty=love.math.random(500,R.mapW-500),love.math.random(500,R.mapH-500)
end
function HELI.markSmoke(p,x,y)
  if not HELI.active or HELI.phase~='orbit' then return end
  local clear=JUNGLE.lzClear(x,y)
  for _,s in ipairs(squad.STRUCT.live or {}) do
    if not s.destroyed and (x-s.x)^2+(y-s.y)^2<(JUNGLE.LZR+num(s.r,0))^2 then clear=false break end
  end
  if not clear then
    RADIO.incoming(p,'Hueys: Visual on smoke. Too tight for the rotors. Mark another clearing, '..math.ceil(HELI.orbitLeft)..' seconds left, over.')
    return
  end
  HELI.tx,HELI.ty,HELI.phase=x,y,'approach'
  RADIO.incoming(p,'Hueys: Smoke in sight, '..sectorName(x,y)..'. Coming in now. Clear the pad, over.')
end
function HELI.update(p, dt)
  if HELI.pending and rawget(_G, 'pause') ~= 1 then
    HELI.pending.t = HELI.pending.t - math.min(dt or 0, 0.05)
    if HELI.pending.t <= 1e-8 and not HELI.active then
      local flight = HELI.pending
      HELI.pending = nil
      if HELI.call(p,flight.mission,flight.secondary) and flight.secondary then
        HELI.phase,HELI.orbitLeft,HELI.flight='orbit',120,{}
        HELI.waypoint()
        RADIO.incoming(p,'Hueys: Birch Six, on station. Pop smoke in a clearing now. We can hold for two minutes, over.')
        return
      end
    end
  end
  if not HELI.active then return end
  if rawget(_G, 'pause') == 1 then                 -- game paused: hold still, rotor sound paused
    if HELI.loop then pcall(function() HELI.loop:pause() end) HELI.paused = true end
    return
  end
  if HELI.paused and HELI.loop then pcall(function() HELI.loop:play() end) end
  HELI.paused = false
  dt = math.min(dt or 0, 0.05)
  HELI.rotorT = HELI.rotorT + dt
  local settle = (HELI.AIR - HELI.GROUND) / HELI.SETTLE
  if HELI.phase=='orbit' then
    HELI.orbitLeft=HELI.orbitLeft-dt
    if HELI.orbitLeft<=0 then
      HELI.phase,HELI.mission,HELI.tx,HELI.ty='dustoff','abort',HELI.exitX,HELI.exitY
      RADIO.incoming(p,'Hueys: Two minutes up. No usable mark. Breaking off, out.')
    else
      local dx,dy=HELI.tx-HELI.x,HELI.ty-HELI.y
      if dx*dx+dy*dy<500^2 then HELI.waypoint() end
      HELI.heading=HELI.turnToward(HELI.heading,math.atan2(dy,dx),1.4*dt)
      HELI.x=HELI.x+math.cos(HELI.heading)*HELI.CRUISE*dt
      HELI.y=HELI.y+math.sin(HELI.heading)*HELI.CRUISE*dt
    end
  elseif HELI.phase == 'approach' then
    local dx, dy = HELI.tx - HELI.x, HELI.ty - HELI.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 4 then
      HELI.phase = 'landing'
    else
      HELI.heading = HELI.turnToward(HELI.heading, math.atan2(dy, dx), 1.4 * dt)
      local sp = d < 500 and math.max(30, HELI.CRUISE * d / 500) or (d > 2000 and HELI.CRUISE * 1.8 or HELI.CRUISE)
      local stepLen = math.min(d, sp * dt)
      HELI.x, HELI.y = HELI.x + dx / d * stepLen, HELI.y + dy / d * stepLen
    end
  elseif HELI.phase == 'landing' then
    HELI.scale = math.max(HELI.GROUND, HELI.scale - settle * dt)
    if HELI.scale <= HELI.GROUND then
      if HELI.mission == 'insert' then
        HELI.dismount()
      else
        HELI.phase, HELI.timer = 'wait', HELI.mission=='medevac' and HELI.MED_WAIT or HELI.WAIT
        HELI.landedCall(p)
      end
      pcall(HELI.rally, p)
      pcall(squad.QRF.hueyDown, HELI.x, HELI.y)
    end
  elseif HELI.phase == 'wait' then
    HELI.boardCheck(p, dt)
    pcall(squad.QRF.hueyWaits, HELI.x, HELI.y)
  elseif HELI.phase == 'unload' then
    HELI.timer = HELI.timer - dt
    if HELI.timer <= 0 then HELI.phase, HELI.speed = 'dustoff', 0 end
  elseif HELI.phase == 'dustoff' then
    HELI.scale = math.min(HELI.AIR, HELI.scale + settle * dt)
    if HELI.scale > HELI.GROUND + 0.1 then
      HELI.speed = math.min(HELI.CRUISE * 1.3, HELI.speed + 120 * dt)
      HELI.heading = HELI.turnToward(HELI.heading, math.atan2(HELI.ty - HELI.y, HELI.tx - HELI.x), 1.2 * dt)
      HELI.x = HELI.x + math.cos(HELI.heading) * HELI.speed * dt
      HELI.y = HELI.y + math.sin(HELI.heading) * HELI.speed * dt
    end
    if HELI.x < -800 or HELI.y < -800 or HELI.x > R.mapW + 800 or HELI.y > R.mapH + 800 then
      if HELI.mission ~= 'insert' then HELI.finish(p) end
      HELI.active = false
      HELI.stopSound()
      return
    end
  end
  HELI.carry()                                       -- whoever is aboard rides under the body
  -- rotor wash: a dust burst every 0.3 s while low
  HELI.dustTimer = HELI.dustTimer - dt
  if HELI.scale < HELI.GROUND + 0.15 and HELI.dustTimer <= 0 then
    HELI.dustTimer = 0.3
    HELI.dust[#HELI.dust + 1] = { x = HELI.x, y = HELI.y, t = 0, rot = love.math.random() * math.pi * 2 }
  end
  for i = #HELI.dust, 1, -1 do
    local b = HELI.dust[i]
    b.t = b.t + dt
    if b.t >= 1.25 then table.remove(HELI.dust, i) end
  end
  HELI.updateSound(p, dt)
end


-- ---- extraction / medevac (called on the radio, Hueys channel) -----------
-- A Huey comes from a random side of the map to the main LZ (where the squad
-- was inserted), lands and waits 45 s. Dust off: anyone who gets to it
-- (within BOARD px) climbs in, the downed and dead within reach are loaded
-- too; when everyone who can still walk is aboard (or the 45 s are up) it
-- leaves the way it came with them. The mission ends once nobody of the
-- squad is left on the map alive (flown out or dead). Medevac: only the
-- downed and the dead are loaded; it leaves after 30 s (the downed survive).
HELI.BOARD = 140
HELI.WAIT, HELI.MED_WAIT = 45, 30

-- after a successful radio call: the flight enters the map 10-40 s later
function HELI.request(mission,secondary)
  if HELI.active or HELI.pending or not R.mainLZ then return false end
  HELI.pending = { mission = mission, secondary=secondary, t = love.math.random(10, 40) }
  log(string.format('%s requested: on the map in %d s.', secondary and 'Secondary pickup' or mission == 'extract' and 'Dust off' or 'Medevac', HELI.pending.t))
  return HELI.pending.t
end

-- what the Hueys say when they land (more urgent with spotted hostiles near the LZ)
HELI.LANDED = {
  extract = { 'Dust off in %d seconds!', 'Wheels down at the LZ, you have %d seconds!', 'Bird is on the ground, %d seconds, move it!',
    'We are at the LZ. %d seconds, then we are gone!' },
  medevac = { 'Medevac on the ground, %d seconds!', 'At the LZ, get your wounded to us, %d seconds!',
    'Medevac is down, you have %d seconds to load them!' },
  urgent = { '%d seconds, we can\'t stay here long!!', 'Hot LZ! %d seconds and we\'re gone!!',
    'We see movement out there, %d seconds max!!', 'Taking fire at the LZ, %d seconds! Get on board NOW!!' },
}
-- touchdown: the squad near the bird takes heart (+50 morale, up to his
-- maximum) and gets up if pinned
HELI.RALLY = 600
function HELI.rally(p)
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.faction == 'allied' and num(s.dead, 0) == 0 and num(s.health, 0) >= squad.MED.DOWN and type(s.x) == 'number'
      and (s.x - HELI.x) ^ 2 + (s.y - HELI.y) ^ 2 < HELI.RALLY * HELI.RALLY then
      local maxM = num(s.maxMorale, 100)
      s.morale = math.min(maxM, num(s.morale, 0) + 50)
      if num(s.pinned, 0) ~= 0 or s.state == 'pinned' or s.state == 'pinCover' then
        s.pinned = 0
        if s.state == 'pinned' or s.state == 'pinCover' then s.state, s.stateTimer = 'idle', 0 end
      end
    end
  end
end

function HELI.landedCall(p)
  local hot = false
  for _, t in ipairs(p.deployedTroops or {}) do
    if t.faction ~= 'allied' and num(t.dead, 0) == 0 and num(t.flagged, 0) > 0 and type(t.x) == 'number'
      and (t.x - HELI.x) ^ 2 + (t.y - HELI.y) ^ 2 < 1500 * 1500 then hot = true break end
  end
  local list = hot and HELI.LANDED.urgent or HELI.LANDED[HELI.mission] or HELI.LANDED.extract
  RADIO.incoming(p, 'Hueys: ' .. string.format(list[love.math.random(1, #list)],HELI.mission=='medevac' and HELI.MED_WAIT or HELI.WAIT))
end

function HELI.call(p, mission, secondary)
  if HELI.active or not R.mainLZ then return false end
  local W, H = R.mapW, R.mapH
  local rnd = love.math.random
  local lz = R.mainLZ
  local side = rnd(1, 4)
  local sx, sy
  if side == 1 then sx, sy = -700, clamp(lz.y + rnd(-2500, 2500), 0, H)
  elseif side == 2 then sx, sy = W + 700, clamp(lz.y + rnd(-2500, 2500), 0, H)
  elseif side == 3 then sx, sy = clamp(lz.x + rnd(-2500, 2500), 0, W), -700
  else sx, sy = clamp(lz.x + rnd(-2500, 2500), 0, W), H + 700 end
  HELI.mission = mission
  HELI.damage, HELI.spin = 0, 0
  HELI.x, HELI.y = sx, sy
  HELI.exitX, HELI.exitY = sx + (side == 1 and -300 or side == 2 and 300 or 0), sy + (side == 3 and -300 or side == 4 and 300 or 0)
  HELI.tx, HELI.ty = lz.x, lz.y
  HELI.heading = math.atan2(lz.y - sy, lz.x - sx)
  HELI.speed = HELI.CRUISE
  HELI.scale = HELI.AIR
  HELI.phase = 'approach'
  HELI.timer, HELI.dustTimer, HELI.soundCheck, HELI.rotorT = 0, 0, 0, 0
  HELI.dust = {}
  HELI.troops, HELI.carried = {}, nil
  HELI.offsets = { { -12, -16 }, { 12, -16 }, { -12, 16 }, { 12, 16 }, { 0, 0 }, { 0, -30 }, { 0, 30 }, { -20, 0 } }
  HELI.active = true
  HELI.stopSound()
  log(string.format('%s inbound (from %s).', secondary and 'Secondary pickup' or mission == 'extract' and 'Dust off' or 'Medevac',
    ({ 'the west', 'the east', 'the north', 'the south' })[side]))
  return true
end

function HELI.board(s)
  if num(s.dead, 0) ~= 0 or num(s.health, 0) <= 0 then pcall(squad.MED.removeCorpse, currentPlayer(), s) end
  HELI.secure(s)
  s.selected = false
  HELI.troops[#HELI.troops + 1] = s
end

function HELI.boardCheck(p, dt)
  HELI.timer = HELI.timer - dt
  local walkersLeft = 0
  local B2 = HELI.BOARD * HELI.BOARD
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.faction == 'allied' and num(s.playerControlled, 0) == 1 and not s.reconAboard and not s.reconCarriedBy
      and type(s.x) == 'number' then
      local dead = num(s.dead, 0) ~= 0 or num(s.health, 0) <= 0
      local downed = not dead and num(s.health, 0) < squad.MED.DOWN
      local near = (s.x - HELI.x) ^ 2 + (s.y - HELI.y) ^ 2 < B2
      local may = HELI.mission == 'extract' or dead or downed
      -- a man carried in: he goes aboard (extraction: the carrier too;
      -- medevac: only the wounded or dead man)
      if near and s.reconCarry then
        if s.reconCarry.reconSurvivor then
          if HELI.mission=='extract' then squad.OPS.secure(p,s.reconCarry) end
        else
          local b = squad.MED.release(p, s, false)
          if b then HELI.board(b) end
        end
      end
      if near and may then
        HELI.board(s)
        if not dead and not downed then playSound('reconGogo' .. love.math.random(1, 6)) end
      elseif HELI.mission == 'extract' and not dead and not downed then
        walkersLeft = walkersLeft + 1
      end
    end
  end
  if HELI.mission == 'extract' and walkersLeft == 0 and #HELI.troops > 0 and HELI.timer > 1.5 then HELI.timer = 1.5 end
  if HELI.timer <= 0 then
    HELI.phase, HELI.speed = 'dustoff', 0
    HELI.tx, HELI.ty = HELI.exitX, HELI.exitY
  end
end

-- the flight left the map
function HELI.finish(p)
  if HELI.mission == 'extract' then
    if squad.OPS.main and squad.OPS.main.kind=='deep' then pendingLeave=true end
    for _, s in ipairs(HELI.troops) do
      s.reconExtracted = true
      for i = #(p.deployedTroops or {}), 1, -1 do
        if p.deployedTroops[i] == s then table.remove(p.deployedTroops, i) end
      end
    end
    log(string.format('Dust off: %d soldier(s) flown out.', #HELI.troops))
  elseif HELI.mission == 'medevac' then
    for _, s in ipairs(HELI.troops) do
      s.reconEvacuated = true
      for i = #(p.deployedTroops or {}), 1, -1 do
        if p.deployedTroops[i] == s then table.remove(p.deployedTroops, i) end
      end
    end
    log(string.format('Medevac: %d soldier(s) flown out.', #HELI.troops))
  end
  HELI.troops, HELI.carried = {}, nil
end

function HELI.drawDust()
  if not HELI.dust or #HELI.dust == 0 then return end
  local g = love.graphics
  g.push('all')
  g.setColor(1, 1, 1, 1)
  for _, b in ipairs(HELI.dust) do
    local img = rawget(_G, 'reconHuey_dust' .. math.min(30, math.floor(b.t * 24) + 1))
    if type(img) == 'userdata' then g.draw(img, b.x, b.y, b.rot, 2, 2, HELI.HUB[1] / 2, HELI.HUB[2] / 2) end
  end
  g.pop()
end

-- All twelve Huey frames have a transparent gap between rows 40 and 55.
-- Shift only the tail hub from (133,22) to the Cobra's axle at (132,54).
local mainQuad,tailQuad
local function drawRotor(g,rotor,aircraft,x,y,rot,k,hx,hy)
  if not aircraft then
    g.draw(rotor,x,y,rot,k,k,hx,hy)
    return
  end
  if not mainQuad then
    mainQuad=g.newQuad(0,48,280,282,280,330)
    tailQuad=g.newQuad(128,4,12,38,280,330)
  end
  g.draw(rotor,tailQuad,x,y,rot,k,k,hx-128+1,hy-4-32)
  g.draw(rotor,mainQuad,x,y,rot,k,k,hx,hy-48)
end

function HELI.draw(aircraft)
  local craft=aircraft or HELI
  if not craft.active then return end
  local g = love.graphics
  local body = rawget(_G, aircraft and 'reconCobra_body' or 'reconHuey_body')
  if type(body) ~= 'userdata' then return end
  local rotor = rawget(_G, 'reconHuey_rotor' .. (math.floor(craft.rotorT * 30) % 12 + 1))
  if not craft.filtered then
    craft.filtered = true
    pcall(function() body:setFilter('nearest', 'nearest') end)
    for i = 1, 12 do
      local r = rawget(_G, 'reconHuey_rotor' .. i)
      if type(r) == 'userdata' then pcall(function() r:setFilter('nearest', 'nearest') end) end
    end
  end
  local s = craft.scale
  local alt = (s - HELI.GROUND) / (HELI.AIR - HELI.GROUND)
  local rot = craft.heading - math.pi / 2 + num(craft.spin, 0)   -- the art's nose points down (+ a crash spin)
  local hx, hy = HELI.HUB[1], HELI.HUB[2]
  g.push('all')
  -- shadow on the ground: further off the higher it is
  local off = 18 + alt * 120
  g.setColor(0, 0, 0, 0.32 - alt * 0.1)
  g.draw(body, craft.x + off, craft.y + off, rot, 2, 2, hx / 2, hy / 2)
  if type(rotor) == 'userdata' then
    g.setColor(0, 0, 0, 0.12)
    drawRotor(g,rotor,aircraft,craft.x+off,craft.y+off,rot,2,hx/2,hy/2)
  end
  g.setColor(1, 1, 1, 1)
  g.draw(body, craft.x, craft.y, rot, 2 * s, 2 * s, hx / 2, hy / 2)
  g.pop()
  if not aircraft then pcall(HELI.drawGuns) end
  if type(rotor) == 'userdata' then
    g.push('all')
    g.setColor(1, 1, 1, 1)
    drawRotor(g,rotor,aircraft,craft.x,craft.y,rot,2*s,hx/2,hy/2)
    g.pop()
  end
end

