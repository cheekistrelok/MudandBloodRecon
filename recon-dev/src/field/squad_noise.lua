--@export (none)
-- ---- your soldiers: noise and footprints ----------------------------------
function squad.VC.allyStep(p, dt, allies)
  local rnd = love.math.random
  for _, a in ipairs(allies) do
    -- Transport and casualty placement are not footsteps.
    if a.reconCarriedBy or a.reconExtracted or a.reconEvacuated or a.reconAboard or squad.MED.downed(a) then
      a.reconStepX, a.reconStepY = nil, nil
    else
      a.reconNoiseT = num(a.reconNoiseT, rnd() * 3) - dt
      local lx, ly = a.reconStepX or a.x, a.reconStepY or a.y
      if a.reconNoiseT <= 0 then
        a.reconNoiseT = rnd() * 3.3
        local dx, dy = a.x - lx, a.y - ly
        a.reconStepX, a.reconStepY = a.x, a.y
        if dx * dx + dy * dy > 15 * 15 then                    -- he has been moving
          local bulk = num(type(a.weapon) == 'table' and a.weapon.bulk, 0)   -- weapon, spare rounds and kit
          local stealth = num(type(a.reconSkills) == 'table' and a.reconSkills.Stealth, 0)
          local rain = WEATHER.kind and WEATHER.kind ~= 'Clear'
          if rnd(0, 199) < bulk and rnd(0, 99) > 30 + stealth * 10 and not (rain and rnd() < 0.5) then
            if squad.PHOTO.wears(a,'beret') and rnd()<.10 then
              -- Green Beret prevents this movement event.
            elseif rnd() < 0.75 then
              squad.VC.noise(a.x, a.y, a)
            elseif not squad.PHOTO.wears(a,'sandals') then
              squad.VC.addTrack(a.x, a.y, math.atan2(dy, dx))
            end
          end
        end
      end
    end
  end
end

-- Under fire. The VC shot at learns the shooter's exact spot only if the
-- round hits him (squad.VC.brain); he and the VC within ALERT_R of him are
-- alerted and go to look where the squad roughly is. Not for suppressed fire.
squad.VC.ALERT_R = 300
-- roughly where the squad is: the middle of its living soldiers, give or take 150 px
function squad.VC.squadArea(p)
  local sx, sy, n = 0, 0, 0
  for _, a in ipairs(p.deployedTroops or {}) do
    if a.faction == 'allied' and num(a.playerControlled, 0) == 1 and num(a.dead, 0) == 0 and type(a.x) == 'number' then
      sx, sy, n = sx + a.x, sy + a.y, n + 1
    end
  end
  if n == 0 then return nil end
  local rnd = love.math.random
  return sx / n + rnd(-150, 150), sy / n + rnd(-150, 150)
end
function squad.VC.alertAt(p, x, y, r)
  if not p or type(x) ~= 'number' then return end
  local ax, ay = squad.VC.squadArea(p)
  if not ax then return end
  for _, d in ipairs(p.deployedTroops or {}) do
    local v = d.vc
    if v and num(d.dead, 0) == 0 and num(d.health, 0) > 0 and v.mode ~= 'flee'
      and (d.x - x) ^ 2 + (d.y - y) ^ 2 < r * r then
      squad.VC.react(d, squad.VC.clampX(ax + love.math.random(-60, 60)), squad.VC.clampY(ay + love.math.random(-60, 60)))
    end
  end
end

-- Coming under fire, a VC does not charge: for 2.5-5 s he scrambles, to
-- the far side of the nearest tree or rock within 180 px, else a few steps
-- aside; a shaken man (morale under 55) may bolt back first. The shock
-- costs 5-15 morale. Then he goes to look where the squad roughly is
-- (ax, ay), or, if he knows where the shot came from (kx, ky: hit, or he
-- saw one of the squad meanwhile), he fights towards it.
squad.VC.REACT_T, squad.VC.COVER_R = { 25, 50 }, 180
function squad.VC.react(d, ax, ay, kx, ky)
  local v = d.vc
  if not v or v.mode == 'flee' then return end
  local rnd = love.math.random
  if v.mode == 'fight' then
    if kx then v.lastx, v.lasty, v.t = kx, ky, 15 end
    return
  end
  if v.mode == 'react' then                          -- already scrambling: just learn more
    if kx then v.after = { 'fight', kx, ky } end
    return
  end
  pcall(squad.VC.leaveTrack, d)
  v.post = nil
  v.morale = v.morale - rnd(5, 15)
  v.after = kx and { 'fight', kx, ky } or { 'noise', ax, ay }
  v.mode, v.t = 'react', rnd(squad.VC.REACT_T[1], squad.VC.REACT_T[2]) / 10
  if v.station and not v.station.section.destroyed then
    v.gx,v.gy=v.station.x,v.station.y
    return
  end
  local tx, ty = kx or ax, ky or ay                   -- where the danger is
  local away = math.atan2(d.y - ty, d.x - tx)
  if v.morale < 55 and rnd() < 0.5 then
    -- panic: back off the way he came
    local dist = rnd(150, 260)
    local a = away + (rnd() - 0.5) * 1.2
    v.gx, v.gy = squad.VC.clampX(d.x + math.cos(a) * dist), squad.VC.clampY(d.y + math.sin(a) * dist)
    return
  end
  -- cover: the far side of the nearest tree or rock
  local best, bd = nil, squad.VC.COVER_R ^ 2
  if JUNGLE.active then
    local R0 = squad.VC.COVER_R
    local near = JUNGLE.jquery({ JUNGLE.vgrid, JUNGLE.ggrid }, { { d.x - R0, d.y - R0, d.x + R0, d.y + R0 } }, {})
    for _, o in ipairs(near) do
      if not o.dead and (o.kind == 'tree' or o.kind == 'rock') then
        local dd = (o.x - d.x) ^ 2 + (o.y - d.y) ^ 2
        if dd < bd then best, bd = o, dd end
      end
    end
  end
  if best then
    local a = math.atan2(best.y - ty, best.x - tx)
    local off = num(best.r, 10) + 14
    v.gx, v.gy = squad.VC.clampX(best.x + math.cos(a) * off), squad.VC.clampY(best.y + math.sin(a) * off)
  else
    -- scatter: a few steps aside, away from the danger
    local a = away + (rnd() < 0.5 and 1 or -1) * (0.6 + rnd() * 0.9)
    local dist = rnd(60, 140)
    v.gx, v.gy = squad.VC.clampX(d.x + math.cos(a) * dist), squad.VC.clampY(d.y + math.sin(a) * dist)
  end
end

-- an allied soldier fired an unsuppressed shot at a VC
function squad.VC.underFire(p, a)
  local cid = rawget(_G, 'convertedId')
  if type(cid) ~= 'function' or a.targetPointer == nil then return end
  local ok, id = pcall(cid, a.targetPointer)
  local t = ok and p.deployedTroops[id]
  if type(t) ~= 'table' or not t.vc or type(t.x) ~= 'number' then return end
  t.vc.shotBy = { x = a.x, y = a.y, at = love.timer.getTime() }   -- if it hits, he knows from where
  squad.VC.alertAt(p, t.x, t.y, squad.VC.ALERT_R)
end

-- a blast set off by one of the squad (his grenade, his rifle grenade): the VC near it
function squad.VC.blastAlert(p, x, y)
  squad.VC.alertAt(p, x, y, squad.VC.ALERT_R)
end

function squad.VC.noise(x, y, who, reach)
  if who and who.reconSilentOps and love.math.random()<.25 then return end
  R.noises[#R.noises + 1] = { x = x, y = y, t = 1.2, heard = 0 }
  if who then
    R.voiceDude = nil
    local n = love.math.random(1, 7)
    local src = rawget(_G, 'reconNoise' .. n)
    if src and src.clone then
      pcall(function()
        local c = src:clone()
        local stepScale = rawget(_G, 'stepScale')
        if type(stepScale) == 'function' then c:setVolume(clamp(num(stepScale(who), 1), 0, 1) * 0.7) end
        c:play()
      end)
    end
  end
  -- VC in earshot go and look (no more than 4)
  local p = currentPlayer()
  reach = reach or 450 * squad.VC.K
  local near = {}
  for _, s in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(s) and num(s.dead, 0) == 0 and s.vc and s.vc.mode ~= 'fight' and s.vc.mode ~= 'flee' then
      local d = (s.x - x) ^ 2 + (s.y - y) ^ 2
      if d < reach * reach then near[#near + 1] = { s, d } end
    end
  end
  table.sort(near, function(a, b) return a[2] < b[2] end)
  for i = 1, math.min(4, #near) do
    local s = near[i][1]
    squad.VC.leaveTrack(s)
    s.vc.mode, s.vc.t = 'noise', 25
    s.vc.gx, s.vc.gy = x + love.math.random(-120, 120), y + love.math.random(-120, 120)
    if i == 1 then R.voiceDude = s pcall(squad.VC.say, 'huh', 0.6, 1) end
  end
end

function squad.VC.addTrack(x, y, rot)
  if x<0 or y<0 or (R.mapW and x>R.mapW) or (R.mapH and y>R.mapH) then return end
  local t = R.tracks
  t[#t + 1] = { x = x, y = y, rot = rot, born = love.timer.getTime(), inv = 0 }
  while #t > squad.VC.MAX_TRACKS do
    local old = table.remove(t, 1)
    old.gone = true
  end
end

function squad.VC.leaveTrack(s)
  local tr = s.vc and s.vc.track
  if tr then tr.inv = math.max(0, num(tr.inv, 0) - 1) end
  if s.vc then s.vc.track = nil end
end

-- the footprint under a world point
function squad.VC.trackAt(wx, wy)
  for i = #R.tracks, 1, -1 do
    local t = R.tracks[i]
    if (t.x - wx) ^ 2 + (t.y - wy) ^ 2 < 18 * 18 then return t end
  end
  return nil
end

function squad.VC.mouseWorld(p, mx, my)
  local vx, vy = mx, my
  if ZOOM.z ~= 1 then vx, vy = ZOOM.toVanilla(mx, my) end
  return vx + num(p.masterScreenx, num(p.screenx, 0)), vy + num(p.masterScreeny, num(p.screeny, 0))
end

-- a click on a footprint: the selected soldier next to it conceals it
function squad.VC.clickTrack(p, mx, my)
  local wx, wy = squad.VC.mouseWorld(p, mx, my)
  local tr = squad.VC.trackAt(wx, wy)
  if not tr then return false end
  local best, bd = nil, 100 * 100
  for _, a in ipairs(squad.VC.alive(p)) do
    local d = (a.x - tr.x) ^ 2 + (a.y - tr.y) ^ 2
    if d < bd then best, bd = a, d end
  end
  if not best then
    toast('No one is near enough to the tracks..')
    playSound('poop')
    return true
  end
  local stealth = num(type(best.reconSkills) == 'table' and best.reconSkills.Stealth, 0)
  tr.conceal = { by = best, t = 0, need = math.max(10, 100 - stealth * 10) / 30 }
  playSound('reconHideShit')
  return true
end

