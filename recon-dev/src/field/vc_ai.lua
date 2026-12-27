--@export (none)
-- ---- the VC ----------------------------------------------------------------
-- A sapper uses the normal contact and last-seen logic. Hold rifle fire
-- while closing. The volley runs every frame, independent of staggered AI.
local function sapperClose(s,v,seen)
  if s.reconUnit~='daccong' or s.sapperSpent or v.mode~='fight' then return false end
  if not v.lastx or num(s.pinned,0)~=0 or num(s.onFire,0)>0 then return false end
  v.station=nil
  s.patrolTimer=2
  s.targetx,s.targety=v.lastx,v.lasty
  if seen and (s.x-seen.x)^2+(s.y-seen.y)^2<=240^2 then
    s.sapperSpent=true
    s.volley={time=0,n=0,x=seen.x,y=seen.y}
    s.targetx,s.targety=s.x,s.y
  end
  return true
end

function squad.VC.volley(s,index,dt)
  local b=s.volley
  if not b then return end
  if not alive(s) or num(s.pinned,0)~=0 or num(s.onFire,0)>0 then
    s.volley=nil
    return
  end
  s.targetx,s.targety=s.x,s.y
  s.rotation=math.atan2(s.x-b.x,b.y-s.y)
  b.time=b.time+dt
  while b.n<4 and b.time+1e-7 >= (b.n+1)*.25 do
    b.n=b.n+1
    -- Native Axis throwFrag selects fragGrenade2, including sound and fuse.
    s.frags=1
    throwFrag(index,nil,b.x+love.math.random(-35,35),b.y+love.math.random(-35,35))
    s.frags=0
  end
  if b.n==4 then s.volley=nil return end
  -- Keep the native animation timer from issuing an extra throw.
  s.state='fragThrow'..(1+math.min(2,math.floor((b.time%0.25)*12)))
  s.stateTimer=2
end

function squad.VC.brain(p, s, allies, dt)
  local v = s.vc
  local rnd = love.math.random
  local K = squad.VC.K
  -- morale: hits hurt it, it comes back slowly
  local h = num(s.health, 0)
  if h < v.lastHealth then
    v.morale = v.morale - (v.lastHealth - h) * 1.2
    -- hit: he knows he is under fire (no stealth roll to see his attackers);
    -- hit by an unsuppressed round he also knows exactly where it came from
    local sb = v.shotBy
    local known = sb and love.timer.getTime() - sb.at < 1.5
    if known then
      squad.VC.react(s, sb.x, sb.y, sb.x, sb.y)
    else
      squad.VC.react(s, s.x, s.y, s.x, s.y)              -- under fire, from he does not know where: hold here
    end
    v.shotBy = nil
  end
  v.lastHealth = h
  if v.mode ~= 'fight' then v.morale = math.min(100, v.morale + dt * 2) end
  v.t = v.t - dt
  -- who of the squad can he see (in his cone)? Alerted (fighting, or 100 s
  -- after a shot or a blast): anyone he sees. Otherwise every few seconds a
  -- stealth roll for each (squad.VC.stealthScan)
  local range = squad.VC.sightRange(p,s)
  v.hiddenMedals=nil
  local cands = {}
  for _, a in ipairs(allies) do
    local d = (a.x - s.x) ^ 2 + (a.y - s.y) ^ 2
    if d < range * range and squad.VC.inCone(s, a.x, a.y) and squad.VC.sees(s.x, s.y, a.x, a.y) then
      if squad.MEDALS.has(a,4) and rnd(0,99)<10 then
        v.hiddenMedals=v.hiddenMedals or {}
        v.hiddenMedals[a]=true
      else
        cands[#cands + 1] = { a, d }
      end
    end
  end
  table.sort(cands, function(x, y) return x[2] < y[2] end)
  local seen
  if v.mode == 'fight' or num(R.tension, 0) > 0 then
    seen = cands[1] and cands[1][1]
  else
    v.scan = num(v.scan, rnd() * 3) - dt
    if v.scan <= 0 then
      v.scan = rnd(60, 160) / squad.QRF.FPS               -- the flash game's actionTimer (frames)
      if #cands > 0 then seen = squad.VC.stealthScan(s, cands, allies) end
      if seen and not seen.reconRelief then R.tension = squad.QRF.TENSION end   -- spotted: the squad is overt
    end
  end
  local busy = s.state == 'aim' or s.state == 'fire' or s.state == 'proneAim' or s.state == 'proneFire'
  -- running away
  if v.mode ~= 'flee' and v.morale < 25 then
    local near, nd = nil, math.huge
    for _, a in ipairs(allies) do
      local d = (a.x - s.x) ^ 2 + (a.y - s.y) ^ 2
      if d < nd then near, nd = a, d end
    end
    squad.VC.leaveTrack(s)
    v.mode, v.t = 'flee', rnd(12, 20)
    local ang = near and math.atan2(s.y - near.y, s.x - near.x) or rnd() * math.pi * 2
    v.gx, v.gy = squad.VC.clampX(s.x + math.cos(ang) * 1600), squad.VC.clampY(s.y + math.sin(ang) * 1600)
    s.pinned, s.state, s.retreating = 0, 'idle', 0
  end
  if v.mode == 'flee' then
    if v.t <= 0 then v.mode, v.t, v.morale = 'patrol', 0, 60 end
  elseif v.mode == 'react' then
    -- scrambling for cover (squad.VC.react): he may fire, but does not close in yet
    if seen then
      v.after = { 'fight', seen.x, seen.y }
      if R.mission and not seen.reconRelief then R.mission.squadSpotted = true end
    end
    if v.t <= 0 then
      local af = v.after or { 'noise', s.x, s.y }
      v.after = nil
      if af[1] == 'fight' then
        v.mode, v.t, v.lastx, v.lasty = 'fight', 15, af[2], af[3]
      else
        v.mode, v.t, v.gx, v.gy = 'noise', 25, af[2], af[3]
      end
    end
  elseif seen or busy then
    if seen then
      v.lastx, v.lasty = seen.x, seen.y
      if R.mission and not seen.reconRelief then R.mission.squadSpotted = true end    -- (the bonus of a Recon mission)
    end
    if v.mode ~= 'fight' then squad.VC.leaveTrack(s) end
    v.mode, v.t = 'fight', 15
  elseif v.mode == 'fight' and v.t <= 0 then
    -- lost them: go where they were seen last
    v.mode, v.t = 'noise', 20
    v.gx, v.gy = v.lastx or s.x, v.lasty or s.y
  end
  if sapperClose(s,v,seen) then return end
  -- A garrison can break and flee, but otherwise fights from its sandbags.
  if v.station and v.station.section.destroyed then
    v.station=squad.FIREBASE.replacement(s)
    v.look=nil
  end
  if v.station and v.mode~='flee' then
    if v.mode=='patrol' or (v.mode=='noise' and v.t<=0) then v.mode='guard' end
    if v.mode~='noise' then v.gx,v.gy=v.station.x,v.station.y end
    if num(s.pinned,0)==0 then s.targetx,s.targety=v.station.x,v.station.y end
    s.patrolTimer=2
    return
  end
  -- footprints (patrolling or holding: the flash game's track search)
  if (v.mode == 'patrol' or v.mode == 'guard') and #R.tracks > 0 then
    local best, bd = nil, (500 * K) ^ 2
    for _, tr in ipairs(R.tracks) do
      if not tr.gone and num(tr.inv, 0) < 2 then
        local d = (tr.x - s.x) ^ 2 + (tr.y - s.y) ^ 2
        if d < bd and squad.VC.sees(s.x, s.y, tr.x, tr.y) then best, bd = tr, d end
      end
    end
    if best then
      v.track, best.inv = best, num(best.inv, 0) + 1
      v.mode, v.t = 'track', 40
      v.gx, v.gy = best.x, best.y
      v.following = false
    end
  end
  if v.mode == 'track' then
    local tr = v.track
    if not tr or tr.gone or v.t <= 0 then
      squad.VC.leaveTrack(s)
      v.mode, v.t = 'patrol', 0
    elseif not v.following and (tr.x - s.x) ^ 2 + (tr.y - s.y) ^ 2 < (200 * K) ^ 2 then
      -- close: follow it the way it points
      v.following = true
      v.gx, v.gy = squad.VC.clampX(tr.x + math.cos(tr.rot) * 700), squad.VC.clampY(tr.y + math.sin(tr.rot) * 700)
      v.t = 25
    end
  end
  if v.mode=='order' and (v.t<=0 or (s.x-v.gx)^2+(s.y-v.gy)^2<90^2) then
    v.mode,v.t='patrol',0
  end
  if v.mode == 'noise' or v.mode == 'go' then
    if v.t <= 0 or ((v.gx - s.x) ^ 2 + (v.gy - s.y) ^ 2 < 90 * 90 and v.mode == 'noise' and v.t < 15) then
      v.mode, v.t = (v.mode == 'go' and not v.qrf) and 'guard' or 'patrol', 0
      if v.mode == 'guard' then
        local g = R.vcGroups[v.group]
        if g then g.hx, g.hy, g.guard = s.x, s.y, true end
      end
    end
  end
  -- where to walk
  local g = R.vcGroups[v.group]
  -- Counter-LURPs keep their assigned post instead of rolling patrol waypoints.
  if v.mode=='patrol' and v.postGoal then
    local q=R.qrf or {}
    v.gx,v.gy=(q.x or v.postGoal[1])+v.ox,(q.y or v.postGoal[2])+v.oy
  elseif v.mode == 'patrol' and g then
    if g.guard then v.mode = 'guard' else
      if (g.x - s.x) ^ 2 + (g.y - s.y) ^ 2 < 220 * 220 or num(g.t, 0) <= 0 then
        g.x = squad.VC.clampX(g.x + rnd(-3000, 3000))
        g.y = squad.VC.clampY(g.y + rnd(-3000, 3000))
        g.t = 90
      end
      v.gx, v.gy = g.x + v.ox, g.y + v.oy
    end
  end
  if v.mode == 'guard' and g then
    -- a post of his own by the group's spot: he stays there and looks around (squad.VC.steer)
    if not v.post or v.post[3] ~= g.hx or v.post[4] ~= g.hy then
      v.post = { g.hx + rnd(-220, 220), g.hy + rnd(-220, 220), g.hx, g.hy }
    end
    v.gx, v.gy = v.post[1], v.post[2]
  end
  if v.mode == 'fight' then
    -- close in to about 350 px of where the squad was seen, then hold
    local tx, ty = v.lastx or s.x, v.lasty or s.y
    local d = math.sqrt((tx - s.x) ^ 2 + (ty - s.y) ^ 2)
    if d > 350 then
      v.gx, v.gy = s.x + (tx - s.x) * (d - 300) / d, s.y + (ty - s.y) * (d - 300) / d
    else
      v.gx, v.gy = s.x, s.y
    end
  end
  if v.gx and num(s.pinned, 0) == 0 then
    s.targetx, s.targety = squad.VC.clampX(v.gx), squad.VC.clampY(v.gy)
  end
  s.patrolTimer = 2                       -- the game's axis movement AI stays out of it
end

-- Stealth, as in the old Recon flash game. A VC who is not alerted looks
-- around every 3-8 s. For each of the squad in his cone, nearest first:
--   rain or storm: 15 % he misses him altogether
--   half the time he does not look his way
--   otherwise a stealth roll: pass on d100 < 30 + 10 x Stealth + 5 for each
--     other squad member within 250 px (no Stealth at all: 30 %, plus buddies)
--   failed: a man on the move is spotted. A man keeping still is not, but by
--     day the VC comes to look half the time, and spots him within 100 px.
function squad.VC.stealthScan(s, cands, allies)
  local rnd = love.math.random
  local rain = WEATHER.kind and WEATHER.kind ~= 'Clear'
  local day = CLOCK.dark() < 0.5
  for _, c in ipairs(cands) do
    local a, d2 = c[1], c[2]
    if a.reconRelief then return a end
    if not (rain and rnd(0, 99) < 15) and rnd(0, 99) < 50 then
      local stealth = num(type(a.reconSkills) == 'table' and a.reconSkills.Stealth, 0)
      local team = 0
      for _, o in ipairs(allies) do
        if o ~= a and (o.x - a.x) ^ 2 + (o.y - a.y) ^ 2 < 250 * 250 then team = team + 5 end
      end
      if rnd(0, 99) >= 30 + stealth * 10 + team then
        if a.reconMoving then return a end
        if day then
          local v = s.vc
          if rnd() < 0.5 and (v.mode == 'patrol' or v.mode == 'guard' or v.mode == 'track') then
            squad.VC.leaveTrack(s)
            v.mode, v.t, v.gx, v.gy = 'noise', 20, a.x, a.y
          end
          if d2 < 100 * 100 then return a end
        end
      end
    end
  end
  return nil
end

-- Calm VC (patrolling, guarding or following footprints, no alert):
--   walk at 60 % of their speed (slower than your soldiers)
--   turn smoothly, 90 degrees a second at most: no sudden turns
--   a guard at his post looks around very slowly: a new direction within
--   70 degrees every 6-14 s, turning 18 degrees a second
-- A VC who heard a noise turns quickly (240 degrees a second); alerted VC
-- (fighting, fleeing, the 100 s after a shot or blast) are left to the game.
squad.VC.CALM_SPEED = 0.6
squad.VC.TURN = { patrol = math.rad(90), guard = math.rad(18), noise = math.rad(240) }
function squad.VC.calm(v)
  return num(R.tension, 0) <= 0 and (v.mode == 'order' or v.mode == 'patrol' or v.mode == 'guard' or v.mode == 'track')
end

function squad.VC.steer(p, dt)
  dt = math.min(num(dt, 0), 0.1)
  local rnd = love.math.random
  for _, s in ipairs(p.deployedTroops or {}) do
    local v = s.vc
    if v and squad.VC.isUnit(s) and num(s.dead, 0) == 0 and num(s.health, 0) > 0 and type(s.rotation) == 'number' then
      if v.baseSpeed == nil and type(s.speed) == 'number' then v.baseSpeed = s.speed end
      local calm = squad.VC.calm(v)
      if v.baseSpeed then s.speed = calm and v.baseSpeed * squad.VC.CALM_SPEED or v.baseSpeed end
      if v.station and v.mode~='flee' then
        squad.FIREBASE.steer(s,v,dt)
      elseif calm or (v.mode == 'noise' and num(R.tension, 0) <= 0) then
        v.rot = v.rot or s.rotation
        local want, rate = s.rotation, squad.VC.TURN.patrol
        if v.mode == 'noise' then
          rate = squad.VC.TURN.noise
        elseif v.mode == 'guard' and v.gx and (v.gx - s.x) ^ 2 + (v.gy - s.y) ^ 2 < 40 * 40 then
          -- at his post: he stands where he is (so he doesn't walk off the way he looks)
          if v.post then v.post[1], v.post[2] = s.x, s.y end
          v.gx, v.gy = s.x, s.y
          s.targetx, s.targety = s.x, s.y
          v.lookT = num(v.lookT, 0) - dt
          if v.lookT <= 0 or not v.look then
            v.lookT = rnd(6, 14)
            v.look = (v.look or v.rot) + math.rad(rnd(-70, 70))
          end
          want, rate = v.look, squad.VC.TURN.guard
        end
        local d = HELI.angleDiff(want, v.rot)
        v.rot = v.rot + clamp(d, -rate * dt, rate * dt)
        s.rotation = v.rot
      else
        v.rot, v.look = s.rotation, nil
      end
    end
  end
end

-- Includes passengers killed before they ever enter the infantry simulation.
function squad.VC.countKills(n)
  if R.mission then
    R.mission.vcKills = num(R.mission.vcKills, 0) + n
    if CLOCK.dark()>=.5 then R.mission.nightKills=num(R.mission.nightKills,0)+n end
  end
end

-- a VC died: friends near him lose heart; a Company or Regiment replaces him
function squad.VC.died(p, s)
  squad.VC.countKills(1)
  for _, o in ipairs(p.deployedTroops or {}) do
    if o ~= s and o.vc and num(o.dead, 0) == 0 and (o.x - s.x) ^ 2 + (o.y - s.y) ^ 2 < 600 * 600 then
      o.vc.morale = o.vc.morale - 30
    end
  end
  squad.VC.leaveTrack(s)
  -- his body can be searched (squad.STRUCT.addBody)
  pcall(squad.STRUCT.addBody, p, s)
  pcall(squad.HVT.died, p, s)
  -- friends who see him drop (in their cone, in sight) come to look
  for _, o in ipairs(p.deployedTroops or {}) do
    local v = o.vc
    local range = squad.VC.sightRange(p,o)
    if o ~= s and v and num(o.dead, 0) == 0 and (v.mode == 'patrol' or v.mode == 'guard' or v.mode == 'track')
      and (o.x - s.x) ^ 2 + (o.y - s.y) ^ 2 < range * range and squad.VC.inCone(o, s.x, s.y)
      and squad.VC.sees(o.x, o.y, s.x, s.y) then
      squad.VC.leaveTrack(o)
      v.mode, v.t, v.gx, v.gy = 'noise', 25, s.x, s.y
    end
  end
  if num(R.vcForce, 0) >= 4 and love.math.random() < 0.5 then
    pcall(squad.VC.reinforce, s.x, s.y)
  end
end

function squad.VC.update(p, dt)
  if not R.tracks then squad.VC.reset() end
  local allies = squad.VC.alive(p)
  -- who of the squad is on the move (for the stealth roll)
  for _, a in ipairs(allies) do
    local lx, ly = a.reconPX, a.reconPY
    a.reconMoving = lx ~= nil and ((a.x - lx) ^ 2 + (a.y - ly) ^ 2) > 0.04
    a.reconPX, a.reconPY = a.x, a.y
  end
  pcall(squad.VC.allyStep, p, dt, allies)
  if session and session.guides then
    for _,a in ipairs(session.guides) do
      if alive(a) then
        a.reconMoving=(a.targetx-a.x)^2+(a.targety-a.y)^2>25^2
        allies[#allies+1]=a
      end
    end
  end
  for _,t in ipairs(squad.OPS.main and squad.OPS.main.relief or {}) do
    if num(t.dead,0)==0 and t.health>0 then allies[#allies+1]=t end
  end
  -- noises fade, groups tick
  for i = #R.noises, 1, -1 do
    local n = R.noises[i]
    n.t = n.t - dt
    if n.t <= 0 then table.remove(R.noises, i) end
  end
  for _, g in ipairs(R.vcGroups) do g.t = num(g.t, 0) - dt end
  -- footprints being concealed
  for i = #R.tracks, 1, -1 do
    local tr = R.tracks[i]
    local c = tr.conceal
    if c then
      local a = c.by
      if num(a.dead, 0) ~= 0 or (a.x - tr.x) ^ 2 + (a.y - tr.y) ^ 2 > 130 * 130 then
        tr.conceal = nil
      else
        c.t = c.t + dt
        if c.t >= c.need then tr.gone = true table.remove(R.tracks, i) end
      end
    end
  end
  squad.VC.orders(p, dt)
  squad.EnemyTracks.update(p, dt)
  -- the VC, a quarter of them each frame
  R.vcTick = (num(R.vcTick, 0) % 4) + 1
  local idx = 0
  for index, s in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(s) and not s.reconGunner then
      if R.mission and num(s.shots,0)>num(s.reconCountedShots,0) then
        R.mission.enemyShots=num(R.mission.enemyShots,0)+s.shots-num(s.reconCountedShots,0)
        s.reconCountedShots=s.shots
      end
      if num(s.dead, 0) ~= 0 or num(s.health, 1) <= 0 then
        if s.vc and not s.vc.dead then s.vc.dead = true pcall(squad.VC.died, p, s) end
      else
        idx = idx + 1
        if not s.vc then
          local gid = #R.vcGroups + 1
          R.vcGroups[gid] = { x = s.x, y = s.y, hx = s.x, hy = s.y }
          s.vc = { postGoal = s.reconUnit=='counter' and {s.x,s.y} or nil, group = gid, ox = 0, oy = 0, mode = 'patrol', t = 0, morale = 80, lastHealth = num(s.health, 50) }
        end
        if s.volley then
          squad.VC.volley(s,index,dt)
        elseif (idx % 4) + 1 == R.vcTick then
          local ok, err = pcall(squad.VC.brain, p, s, allies, dt * 4)
          if not ok then log('VC AI error: ' .. tostring(err)) s.vc.mode = 'patrol' end
        elseif s.vc.mode ~= 'fight' then
          s.patrolTimer = 2
        end
      end
    end
  end
end

-- footprints on the ground (world coordinates, under the canopy)
function squad.VC.drawWorld()
  if not R.tracks or #R.tracks == 0 then return end
  local g = love.graphics
  local img = rawget(_G, 'reconTrack')
  local now = love.timer.getTime()
  for _, tr in ipairs(R.tracks) do
    if type(img) == 'userdata' then
      g.setColor(1, 1, 1, 0.9)
      g.draw(img, tr.x, tr.y, tr.rot, 1, 1, img:getWidth() / 2, img:getHeight() / 2)
    else
      g.setColor(0.35, 0.30, 0.18, 0.8)
      g.rectangle('fill', tr.x - 6, tr.y - 2, 12, 4)
    end
    -- a green ring spreads out where a new one was left (as in the flash game)
    local age = now - tr.born
    if age < 1.6 then
      g.setColor(0.45, 0.65, 0.10, 1 - age / 1.6)
      g.setLineWidth(2)
      g.circle('line', tr.x, tr.y, 8 + age * 40)
    end
    if tr.conceal then
      g.setColor(0.98, 0.88, 0.57, 0.9)
      g.setLineWidth(3)
      g.arc('line', 'open', tr.x, tr.y, 16, -math.pi / 2, -math.pi / 2 + math.pi * 2 * math.min(1, tr.conceal.t / tr.conceal.need), 24)
    end
    g.setLineWidth(1)
  end
  g.setColor(1, 1, 1, 1)
end

-- the hint over a footprint under the mouse
function squad.VC.drawHud(g, p)
  if not R.tracks or #R.tracks == 0 then return end
  local mx, my = love.mouse.getPosition()
  local wx, wy = squad.VC.mouseWorld(p, mx, my)
  if squad.VC.trackAt(wx, wy) then
    g.setFont(font(13))
    outlinedText(g, 'A track you left behind: the enemy can follow it. Click it to conceal it (a soldier must be next to it).',
      mx + 16, my - 8, 330, 'left', 0.98, 0.88, 0.57, 1)
  end
end

-- your soldiers no longer panic and run: at no morale they are pinned
function squad.VC.noPanic(native, soldier, ...)
  if session and type(soldier)=='table' and (soldier.reconAboard or soldier.reconGunner or soldier.volley) then return end
  if session and type(soldier) == 'table' and soldier.faction == 'allied'
    and num(soldier.playerControlled, 0) == 1 and num(soldier.morale, 1) <= 0
    and soldier.spec ~= 'commando' and soldier.spec ~= 'sarge' and num(soldier.dead, 0) == 0 then
    soldier.morale = 1
    soldier.pinned = 1
    local uc = rawget(_G, 'underCover')
    local covered = false
    if type(uc) == 'function' then
      local ok, v = pcall(uc, soldier)
      covered = ok and v
    end
    soldier.state = covered and 'pinCover' or 'pinned'
    soldier.targetx, soldier.targety = soldier.x, soldier.y
  end
  return native(soldier, ...)
end

