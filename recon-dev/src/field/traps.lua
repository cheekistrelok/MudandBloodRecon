--@export (none)
-- ---------------------------------------------------------------------------
-- Booby traps, as in the old Recon flash game: one per point of heat, put
-- anywhere on the map (none in the water; the landing zone is not spared,
-- as in flash). A trap goes off when one of the squad is within reach of it (each
-- trap checks every 3 s, the flash game's 60 frames), unless it has been
-- spotted. 1 in 5 each:
--   punji pit (40 px) ...... up to 84 damage, down he goes (pinned)
--   VC mine (40 px) ........ explodes (the game's mine explosion)
--   flare trap (80 px) ..... a flare pops: every VC is alerted, the QRF is
--                            sent to it
--   pressure switch (2/5) .. 40 px: he is stuck on it. If he moves 40 px off
--                            it, it explodes. Click it to disarm it: the
--                            selected soldier (else the nearest) within
--                            80 px tries, Demo x 10 + 5 a buddy within
--                            250 px + 0-29 %; 3 failures and it blows.
-- Shared discovery owns visibility. Existing trap actions remain separate.
-- ---------------------------------------------------------------------------
squad.TRAPS = { K = 1.6, CHECK = 3, NAMES = { punji = 'punji pit', mine = 'VC mine', flare = 'flare trap',
  pressure = 'pressure switch mine' } }

-- the brief's word for a number of traps
function squad.TRAPS.level(n)
  n = num(n, 0)
  if n <= 5 then return 0 elseif n <= 20 then return 1 elseif n <= 45 then return 2 elseif n <= 75 then return 3 end
  return 4
end

function squad.TRAPS.place(count, lzx, lzy)
  R.traps = {}
  local rnd = love.math.random
  local kinds = { 'punji', 'mine', 'flare', 'pressure', 'pressure' }
  for _ = 1, count do
    for _ = 1, 20 do
      local x, y = rnd(300, R.mapW - 300), rnd(300, R.mapH - 300)
      local wet = JUNGLE.wet and JUNGLE.wet(x, y, 30)
      if not wet then
        R.traps[#R.traps + 1] = { x = x, y = y, kind = kinds[rnd(1, 5)], t = rnd() * squad.TRAPS.CHECK,
          rot = rnd() * math.pi * 2, bonus = rnd(0, 29), strikes = 0 }
        squad.SPOT.register(R.traps[#R.traps], { kind = 'trap', onReveal = squad.TRAPS.notice })
        break
      end
    end
  end
  log(string.format('Booby traps: %d.', #R.traps))
end

function squad.TRAPS.notice(tr, a)
  local rnd = love.math.random
  local src = rawget(_G, 'mineDetected' .. rnd(1, 11))
  if src and src.clone then
    pcall(function() local c = src:clone() c:setVolume(clamp(num(stepScale and stepScale(a), 1), 0, 1)) c:play() end)
  end
  if type(floatyText) == 'function' then pcall(floatyText, tr, 'Booby trap!') end
end

function squad.TRAPS.remove(tr)
  squad.SPOT.remove(tr)
  for i = #R.traps, 1, -1 do if R.traps[i] == tr then table.remove(R.traps, i) end end
end

function squad.TRAPS.boom(tr)
  squad.TRAPS.remove(tr)
  local boom = rawget(_G, 'createExplosion')
  if type(boom) == 'function' then pcall(boom, 'mineExplosion', tr.x, tr.y) end
end

function squad.TRAPS.name(a) return tostring(a.name or 'A soldier') end

function squad.TRAPS.trigger(p, tr, a)
  if a.reconAboard then return end
  local K = squad.TRAPS.K
  if tr.kind == 'punji' then
    tr.spotted = true
    local dmg = love.math.random(0, 84)
    a.health = num(a.health, 0) - dmg
    if type(spawnBlood) == 'function' then pcall(spawnBlood, a) end
    HELI.soundAt('bodyFalls' .. love.math.random(1, 5), a.x, a.y, 1)
    a.pinned, a.state, a.stateTimer = 1, 'pinned', 3
    R.topNote(squad.TRAPS.name(a) .. ' fell into a punji pit!')
    if a.health <= 0 and type(death) == 'function' then pcall(death, a) end
  elseif tr.kind == 'mine' then
    R.topNote(squad.TRAPS.name(a) .. ' set off a VC mine!')
    squad.TRAPS.boom(tr)
  elseif tr.kind == 'flare' then
    squad.TRAPS.remove(tr)
    HELI.soundAt('flareFire', tr.x, tr.y, 1)
    R.flares[#R.flares + 1] = { x = tr.x, y = tr.y, t = 0 }
    R.topNote(squad.TRAPS.name(a) .. ' tripped a flare! Every VC around knows you are here.')
    R.tension = squad.QRF.TENSION
    squad.QRF.alert(tr.x, tr.y)
  elseif tr.kind == 'pressure' then
    tr.spotted, tr.victim = true, a
    tr.x, tr.y = a.x, a.y
    a.targetx, a.targety = a.x, a.y
    HELI.soundAt('mineTrigger', a.x, a.y, 1)
    R.topNote(squad.TRAPS.name(a) .. " has stepped on a pressure switch mine!!!! If he moves again, it'll vaporise him. Someone should try to disarm it.")
  end
end

function squad.TRAPS.update(p, dt)
  if not R.traps or #R.traps == 0 then
    for i = #(R.flares or {}), 1, -1 do R.flares[i].t = R.flares[i].t + dt if R.flares[i].t > 6 then table.remove(R.flares, i) end end
    return
  end
  local K = squad.TRAPS.K
  local allies = squad.VC.alive(p)
  local rnd = love.math.random
  for i = #R.flares, 1, -1 do
    local f = R.flares[i]
    f.t = f.t + dt
    if f.t > 6 then table.remove(R.flares, i) end
  end
  -- going off
  for i = #R.traps, 1, -1 do
    local tr = R.traps[i]
    if tr then
      tr.t = tr.t - dt
      if tr.victim then
        -- the pressure switch: off it and it blows
        if tr.t <= 0 then
          tr.t = 1
          local a = tr.victim
          if not a.reconAboard and not a.reconExtracted and type(a.x) == 'number' and num(a.dead, 0) == 0 and (a.x - tr.x) ^ 2 + (a.y - tr.y) ^ 2 > (25 * K) ^ 2 then
            squad.TRAPS.boom(tr)
          end
        end
      elseif not tr.spotted and tr.t <= 0 then
        tr.t = squad.TRAPS.CHECK
        local reach = (tr.kind == 'flare' and 50 or 25) * K
        for _, a in ipairs(allies) do
          if (a.x - tr.x) ^ 2 + (a.y - tr.y) ^ 2 < reach * reach then
            squad.TRAPS.trigger(p, tr, a)
            break
          end
        end
      end
    end
  end

end

-- a click on a pressure switch mine: try to disarm it (true: the click is taken)
function squad.TRAPS.click(p, mx, my)
  if not R.traps then return false end
  local wx, wy = squad.VC.mouseWorld(p, mx, my)
  local hit
  for _, tr in ipairs(R.traps) do
    if tr.spotted and tr.kind == 'pressure' and (tr.x - wx) ^ 2 + (tr.y - wy) ^ 2 < 22 * 22 then hit = tr break end
  end
  if not hit then return false end
  if not hit.victim then
    R.topNote('This is a pressure switch mine. Better leave that bugger alone.')
    return true
  end
  local K = squad.TRAPS.K
  local reach = 50 * K
  local allies = squad.VC.alive(p)
  local who, wd = nil, reach * reach
  for _, a in ipairs(allies) do
    local d = (a.x - hit.x) ^ 2 + (a.y - hit.y) ^ 2
    if a.selected and d < reach * reach then who = a break end
  end
  if not who then
    for _, a in ipairs(allies) do
      local d = (a.x - hit.x) ^ 2 + (a.y - hit.y) ^ 2
      if d < wd then who, wd = a, d end
    end
  end
  if not who then
    R.topNote('No one is close enough to the device.')
    playSound('poop')
    return true
  end
  local demo = num(type(who.reconSkills) == 'table' and who.reconSkills.Demo, 0)
  local team = 0
  for _, o in ipairs(allies) do
    if o ~= who and (o.x - who.x) ^ 2 + (o.y - who.y) ^ 2 < 250 * 250 then team = team + 5 end
  end
  local chance = math.min(100,demo * 10 + team + hit.bonus + (squad.PHOTO.wears(who,'eod') and 15 or 0))
  if love.math.random(0, 99) < chance then
    R.topNote(string.format('The mine has been disarmed (%d%%). %s can move now.', chance, squad.TRAPS.name(hit.victim)))
    if R.mission then R.mission.defused=num(R.mission.defused,0)+1 end
    HELI.soundAt('mineDisarmSound', hit.x, hit.y, 1)
    squad.TRAPS.remove(hit)
  else
    hit.strikes = hit.strikes + 1
    if hit.strikes == 1 then
      R.topNote(string.format('Oops, not the red wire!! Two more tries. (%d%%)', chance))
    elseif hit.strikes == 2 then
      R.topNote(string.format('Oh shit, not the blue one either.. next failed attempt will blow up the mine. (%d%%)', chance))
    else
      squad.TRAPS.boom(hit)
    end
  end
  return true
end

-- spotted traps become visible on the ground (placeholder art: the game's AP mine), flares
function squad.TRAPS.drawWorld()
  local g = love.graphics
  local img = rawget(_G, 'APMine')
  local all = rawget(_G, 'showLOS') == 1
  for _, tr in ipairs(R.traps or {}) do
    if tr.spotted then
      if type(img) == 'userdata' then
        g.setColor(1, 1, 1, 1)
        g.draw(img, tr.x, tr.y, tr.rot, 1, 1, img:getWidth() / 2, img:getHeight() / 2)
      end
    elseif all then                                 -- F9: every trap
      g.setColor(0.86, 0.12, 0.10, 0.5)
      g.setLineWidth(1)
      g.circle('line', tr.x, tr.y, 10)
    end
  end
  for _, f in ipairs(R.flares or {}) do
    local a = math.max(0, 1 - f.t / 6)
    g.setColor(1, 0.85, 0.75, 0.18 * a)
    g.circle('fill', f.x, f.y, 160 + f.t * 20)
    g.setColor(1, 0.35, 0.25, 0.9 * a)
    g.circle('fill', f.x, f.y - math.min(f.t, 1.5) * 40, 4)
  end
end

