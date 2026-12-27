--@export (none)
-- ---------------------------------------------------------------------------
-- QRF (quick reaction force), as in the old Recon flash game:
--   * the brief's QRF size (Det .. Regiment) is a pool of men: Flash base pool
--     3 / 10 / 30 / 90 / 500, modified by campaign troop strength.
--   * things the enemy notices put the QRF on its way to that spot:
--       every unsuppressed shot of the squad: heat % chance
--       a suppressed shot: 5 % of that
--       any explosion; a Huey touching down: heat + 25 %; a Huey waiting at the LZ
--     each also moves the spot the QRF heads for. A QRF already on its way
--     keeps its time; only once it has arrived does the next one start.
--   * time to arrive: random(8000 / readiness) + 100 frames of the flash
--     game (20 a second): Stand By 5-405 s, Posturing 5-205 s,
--     Ready to Move 5-138 s, High Alert 5-105 s
--   * it comes from a random map edge (north, west, east or south, in line
--     with the spot): 1-3 men x the QRF size step (Det 1-3 .. Regiment 5-15),
--     taken from the pool; once the pool is empty, 1 man each time
--   * a BTR wave instead spends eight men on mounted NVA (field/btr.lua)
--   * on the TOC channel (radio on, the call gets through) you hear about it
--   * any of these events also alerts every VC for 100 s (2000 flash frames):
--     no stealth roll, a VC who sees you spots you
-- ---------------------------------------------------------------------------
squad.QRF = { FPS = 20, TENSION = 100 }
squad.QRF.SIDES = { 'North', 'West', 'East', 'South' }
-- the TOC's warning, by the QRF's size (Det .. Regiment); %s: the side
squad.QRF.WARN = {
  { 'TOC: Heads up, bird dog has eyes on a VC squad coming to check things out from the %s.',
    'TOC: Recon, be advised, a handful of Charlies moving your way from the %s. Probably just curious, over.',
    'TOC: Recon, small VC element headed into your AO from the %s. Keep your eyes open, out.' },
  { 'TOC: Recon, bird dog reports a VC section moving in from the %s, a dozen or so. Stay sharp, over.',
    'TOC: Heads up, Recon. Charlie is sending a section your way from the %s, over.',
    'TOC: Recon, we have movement from the %s, looks like a VC section coming to sniff around, over.' },
  { 'TOC: Recon, be advised, a full VC platoon is pushing in from the %s. They know something is up, over.',
    'TOC: Recon, bird dog counts thirty plus VC moving from the %s toward your position. Recommend you relocate, over.',
    'TOC: Recon, VC platoon inbound from the %s. You do not want to be there when they arrive, over.' },
  { 'TOC: Recon, Recon, a VC company is moving in from the %s! That is a hundred men, get moving now!',
    'TOC: Recon, bird dog has a VC company on the move from the %s, heading straight for you! Break contact, over!',
    'TOC: Be advised Recon, heavy enemy movement from the %s, company strength! Get out of there, over!' },
  { 'TOC: Holy shit guys, the whole VC army is storming in from the %s, get the hell out of there now!!!',
    'TOC: RECON, RECON! Bird dog sees hundreds of them pouring in from the %s! Run, God damn it, RUN!!!',
    'TOC: Jesus Christ Recon, it is a whole regiment coming from the %s! Drop everything and get out of there!!!' },
  lone = { 'TOC: Recon, bird dog spotted a lone VC heading your way from the %s, over.',
    'TOC: Heads up Recon, one more straggler coming in from the %s, over.',
    'TOC: Recon, single VC moving into your AO from the %s. Probably a runner, over.' },
}

function squad.QRF.reset(intel)
  intel = intel or {}
  local t = clamp(num(intel.qrf, 1), 1, 5)
  local basePool = ({3,10,30,90,500})[t]
  R.qrf = { size = t, ready = clamp(num(intel.ready, 1), 1, 4), pool = squad.STRAT.count(basePool,'vcTroopStatus'),
    timer = -999, heat = clamp(num(intel.heat, 0), 0, 100) }
  R.tension = 0
  squad.ROE.mode, squad.ROE.open = 'return', false   -- each mission starts on Return fire
  R.totalOvert, R.wasOvert = 0, false
  log(string.format('QRF: %s, %d men, %s.', squad.VC.FORCE[t], R.qrf.pool, squad.VC.REDCON[R.qrf.ready]))
end

-- something the enemy noticed at (x, y)
function squad.QRF.alert(x, y)
  local q = R.qrf
  if not q or type(x) ~= 'number' or type(y) ~= 'number' then return end
  q.x, q.y = x, y
  if q.timer < 1 then
    q.timer = love.math.random(0, math.max(1, math.floor(8000 / q.ready)) - 1) + 100
    q.timer=math.max(1,squad.STRAT.delay(q.timer,'vcRoadStatus'))
    log(string.format('QRF on its way: %d s.', math.floor(q.timer / squad.QRF.FPS)))
  end
end

function squad.QRF.explosion(x, y)
  R.tension = squad.QRF.TENSION
  squad.QRF.alert(x, y)
end

function squad.QRF.hueyDown(x, y)
  R.tension = squad.QRF.TENSION
  local q = R.qrf
  if q and love.math.random(0, 99) < q.heat + 25 then squad.QRF.alert(x, y) end
end

function squad.QRF.hueyWaits(x, y)
  R.tension = squad.QRF.TENSION
  squad.QRF.alert(x, y)
end

-- shots, counted from the magazines: the squad's (QRF, alert, noise) and
-- the enemy's (remembered for Return fire)
squad.QRF.SUPP_NOISE = 200            -- a suppressed shot is heard this far (x squad.VC.K)
-- The MAT-49S has an integral suppressor, so its tag has no attachment suffix.
local function suppressed(w)
  return w.tag=='vcMat49s' or (type(w.tag)=='string' and w.tag:find('_supp',1,true)~=nil)
end

function squad.QRF.watchShots(p)
  local q = R.qrf
  local now = love.timer.getTime()
  for _, a in ipairs(p.deployedTroops or {}) do
    local w = a.weapon
    if a.faction ~= 'allied' and type(w) == 'table' and type(w.ammo) == 'number' then
      local last = a.reconLastAmmo
      a.reconLastAmmo = w.ammo
      if last and w.ammo < last then
        a.reconFiredAt = now
        if a.vc and not suppressed(w) then R.tension = squad.QRF.TENSION end
      end
    elseif a.faction == 'allied' and num(a.playerControlled, 0) == 1 and type(w) == 'table' and type(w.ammo) == 'number' then
      local last = a.reconLastAmmo
      a.reconLastAmmo = w.ammo
      if last and w.ammo < last and last - w.ammo <= 10 then
        if R.mission then R.mission.engaged=true end
        local supp = suppressed(w)
        if not supp then
          R.tension = squad.QRF.TENSION
          pcall(squad.VC.underFire, p, a)
        elseif now - num(a.reconSuppNoise, 0) > 1.5 then
          -- a suppressor: no alarm, but VC close by hear something and come to look
          a.reconSuppNoise = now
          pcall(squad.VC.noise, a.x, a.y, nil, squad.QRF.SUPP_NOISE * squad.VC.K)
        end
        for _ = 1, last - w.ammo do
          if q and (not supp or love.math.random(0, 99) < 5) and love.math.random(0, 99) < q.heat then
            squad.QRF.alert(a.x, a.y)
          end
        end
      end
    end
  end
end

-- Foot patrols and dismounts take the same orders and timeout.
function squad.QRF.deploy(sx,sy,n,tx,ty,men,place)
  local count,made=squad.VC.spawnGroup(sx,sy,n,false,{tx,ty},nil,men,nil,place)
  for _,s in ipairs(made) do
    s.vc.qrf=true
    s.vc.t=math.sqrt((tx-s.x)^2+(ty-s.y)^2)/40+30
  end
  return count
end

function squad.QRF.update(p, dt)
  R.tension = math.max(0, num(R.tension, 0) - dt)
  squad.STEALTH.update()
  pcall(squad.QRF.watchShots, p)
  pcall(squad.AMMO.update, p)
  local q = R.qrf
  if q and q.btr then squad.BTR.update(p,dt,q) end
  if not q or q.timer <= 0 then return end
  q.timer = q.timer - dt * squad.QRF.FPS
  if q.timer > 0 then return end
  q.timer = -10
  if squad.BTR.dispatch(p,q) then return end
  local rnd = love.math.random
  local n
  if q.pool > 0 then
    n = rnd(1, 3) * q.size
    q.pool = q.pool - n
  else
    n = 1
  end
  local side = rnd(1, 4)
  local sx, sy = q.x, q.y
  if side == 1 then sy = 0 elseif side == 2 then sx = 0 elseif side == 3 then sx = R.mapW else sy = R.mapH end
  n = squad.QRF.deploy(sx,sy,n,q.x,q.y)
  log(string.format('QRF: %d VC from the %s (%d left in the pool).', n, squad.QRF.SIDES[side], math.max(0, q.pool)))
  -- the TOC tells you (any channel, as long as the radio is on)
  local list = q.pool <= 0 and n == 1 and squad.QRF.WARN.lone or squad.QRF.WARN[q.size] or squad.QRF.WARN[1]
  RADIO.incoming(p, string.format(list[rnd(1, #list)], string.lower(squad.QRF.SIDES[side])))
end

