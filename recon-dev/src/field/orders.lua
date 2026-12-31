--@export (none)
-- One pending map click per patrol. Planted charges survive the planter.
local O={}
squad.Orders=O
local function distance2(a,b)
  return (a.x-b.x)^2+(a.y-b.y)^2
end
local function ready(s)
  return squad.MED.able(s) and not s.reconExtracted and not s.reconEvacuated
    and num(s.onFire,0)<1 and num(s.retreating,0)<=0
    and not (HELI.carried and HELI.carried[s])
end

-- Test against the other mobile Rangers, never against AI allies or enemies.
-- Chained neighbours and separate pairs count. Do this again at click time.
local function members(p,formation)
  local all,group={},{}
  for _,s in ipairs(p.deployedTroops) do
    if ready(s) then all[#all+1]=s end
  end
  if not formation then return all end
  for _,s in ipairs(all) do
    for _,other in ipairs(all) do
      if s~=other and distance2(s,other)<=600^2 then
        group[#group+1]=s
        break
      end
    end
  end
  return group
end

function O.cancel()
  for _,s in ipairs(session.formation or session.scatter or {}) do s.selected=false end
  session.formation,session.scatter,session.c4Aim=nil,nil,nil
end

function O.group(p,formation)
  O.cancel()
  squad.MED.cancel()
  session.camera=nil
  local group=members(p,formation)
  for _,s in ipairs(p.deployedTroops) do s.selected=false end
  if #group==0 then
    R.topNote(formation and 'Formation needs two Rangers within 600 px.' or 'No Rangers available.')
    return
  end
  for _,s in ipairs(group) do s.selected=true end
  -- Keep the order independent of native selection and shortcut groups.
  if formation then session.formation=group else session.scatter=group end
  playSound('button7')
end

local function march(p,x,y)
  local formation=session.formation~=nil
  local group=members(p,formation)
  O.cancel()
  if #group==0 then R.topNote(formation and 'Formation broken. No Rangers within 600 px of each other.' or 'No Rangers available.') return end
  local sx,sy,minX,minY,maxX,maxY=0,0,R.mapW,R.mapH,0,0
  for _,s in ipairs(group) do
    sx,sy=sx+s.x,sy+s.y
    minX,minY=math.min(minX,s.x),math.min(minY,s.y)
    maxX,maxY=math.max(maxX,s.x),math.max(maxY,s.y)
  end
  -- Clamp the translation once so a map edge never stacks the outside men.
  local dx=clamp(x-sx/#group,-minX,R.mapW-maxX)
  local dy=clamp(y-sy/#group,-minY,R.mapH-maxY)
  for _,s in ipairs(group) do
    if type(enemyCqc)=='function' and enemyCqc(s)>0 then opportunityOfActionOnSoldier(s) end
    if ready(s) then
      if formation then
        s.targetx,s.targety=s.x+dx,s.y+dy
      else
        -- The native group move scatters up to 100 px along each axis.
        local spread=#group>1 and 100 or 0
        s.targetx=clamp(x+love.math.random(-spread,spread),0,R.mapW)
        s.targety=clamp(y+love.math.random(-spread,spread),0,R.mapH)
      end
      s.selected,s.targetPointer,s.temporaryStop=false,0,0
      if num(s.pinned,0)==0 then s.state,s.stateTimer='idle',0.3 end
      if p.particles and addParticle then
        for i=#p.particles,1,-1 do
          local t=p.particles[i]
          if t.faction==s.id and (t.typez=='moveDot' or t.typez=='moveDot2') then table.remove(p.particles,i) end
        end
        local mark={}
        addParticle(mark,'moveDot',s.targetx,s.targety,s.rotation or 0)
        mark.faction=s.id
        p.particles[#p.particles+1]=mark
      end
    end
  end
  playSound('groupRdy'..love.math.random(1,18))
end

-- Flash equipment 24. Read the current weapon, not the armory unlock
-- or a stowed rifle while the Ranger is using his pistol.
local function launcher(s)
  local v=s.weapon and reconVariants[s.weapon.tag]
  if not v or v.base.tag~='m16' or s.reconPistolMode then return false end
  for _,o in ipairs(v.opts) do if o.id=='m203' then return true end end
  return false
end

function O.fireLAW(p)
  if pause==1 or not session.started or RADIO.FAST.aiming() then return end
  local x,y=squad.VC.mouseWorld(p,love.mouse.getPosition())
  local reason='Select a Ranger carrying an unused M72.'
  for _,s in ipairs(p.deployedTroops) do
    if s.selected and ready(s) and num(s.bazooka,0)>0 and (s.reconBarKit or {}).m72 then
      local range2=(x-s.x)^2+(y-s.y)^2
      if num(s.pinned,0)>0 or s.reconCarry then
        reason='Ranger unavailable.'
      elseif range2<100 then
        -- Vanilla rolls random(1, distance / 10) for dispersion.
        reason='M72 target too close.'
      elseif range2>=1000^2 or x<0 or y<0 or x>R.mapW or y>R.mapH then
        reason='M72 target out of range.'
      elseif ClassicBalance and ClassicBalance.clearATAim and not ClassicBalance.clearATAim(s,x,y) then
        reason='M72 line of fire blocked.'
      else
        zooking(s,x,y)
        s.bazooka=0
        -- zooking already fired. Enter only the native post-shot and toss
        -- states, never bazooka1 (which would launch a second projectile).
        s.state,s.stateTimer,s.improvedFaustFired='bazooka2',1,0
        R.tension=squad.QRF.TENSION
        if R.mission then R.mission.engaged=true end
        return
      end
    end
  end
  R.topNote(reason)
end

function O.launch(p)
  if pause==1 or not session.started or RADIO.FAST.aiming() then return end
  local x,y=squad.VC.mouseWorld(p,love.mouse.getPosition())
  local reason='Select a Ranger with an M16 fitted with an M203.'
  for _,s in ipairs(p.deployedTroops) do
    if s.selected and ready(s) and launcher(s) then
      local dx,dy=x-s.x,y-s.y
      local dist=math.sqrt(dx*dx+dy*dy)
      if num(s.reconHE40,0)<=0 then reason='No 40mm HE rounds.'
      elseif num(s.pinned,0)>0 or s.reconCarry then reason='Ranger unavailable.'
      elseif dist>=960 or x<0 or y<0 or x>R.mapW or y>R.mapH then reason='M203 target out of range.'
      else
        -- 600 Flash pixels, with the original distance/4 minus 10 per
        -- Demo point spread converted to Recon map coordinates.
        local spread=math.max(0,dist/4-16*num(s.reconSkills.Demo,0))
        local tx=clamp(x+(love.math.random()*2-1)*spread,0,R.mapW)
        local ty=clamp(y+(love.math.random()*2-1)*spread,0,R.mapH)
        local angle=math.atan2(ty-s.y,tx-s.x)
        local muzzle=math.min(dist*.5,32)
        local ox,oy=s.x+math.cos(angle)*muzzle,s.y+math.sin(angle)*muzzle
        local duration=math.max(.04,math.sqrt((tx-ox)^2+(ty-oy)^2)/1600)
        session.heRounds=session.heRounds or {}
        table.insert(session.heRounds,{x=ox,y=oy,tx=tx,ty=ty,t=0,duration=duration})
        s.reconHE40=s.reconHE40-1
        s.rotation=angle-math.pi/2
        s.actionTimer=math.max(num(s.actionTimer,0),.3)
        R.tension=squad.QRF.TENSION
        if R.mission then R.mission.engaged=true end
        HELI.soundAt('reconM16m203Shot',s.x,s.y,.7)
        return
      end
    end
  end
  R.topNote(reason)
end

-- Flash item 12. As with the medical kit, convert Flash distances at 1.6x.
local function planter(s)
  return ready(s) and s.health>25 and num(s.reconC4,0)>0
end
function O.arm(p)
  if pause==1 or not session.started or RADIO.FAST.aiming() then return end
  if session.c4Aim then O.cancel() return end
  for _,s in ipairs(p.deployedTroops) do
    if s.selected and planter(s) and num(s.pinned,0)==0 and not (session.planting or {})[s] then
      O.cancel()
      squad.MED.cancel()
      session.camera=nil
      session.c4Aim=s
      playSound('button7')
      return
    end
  end
  R.topNote('Select a ready Ranger carrying C4 with more than 25 HP.')
end

function O.click(p,mx,my,button)
  if button~=1 and button~=2 then return false end
  local b=session.c4Box
  if button==1 and b and inRect(mx,my,b.x,b.y,b.size,b.size) then O.arm(p) return true end
  if not session.c4Aim and not session.formation and not session.scatter then return false end
  if button==2 then O.cancel() return true end
  if ZOOM.overHud(mx,my) then O.cancel() return false end
  local x,y=squad.VC.mouseWorld(p,mx,my)
  if session.formation or session.scatter then march(p,x,y) return true end
  local s=session.c4Aim
  local a={x=x,y=y,elapsed=0,duration=10-5*squad.demoFactor(s)}
  if not planter(s) or num(s.pinned,0)>0 then
    O.cancel()
    R.topNote('Ranger unavailable.')
  elseif distance2(s,a)>=80^2 or x<0 or y<0 or x>R.mapW or y>R.mapH then
    R.topNote('Too far. Plant C4 within 80 px of the Ranger.')
  else
    session.c4Aim=nil
    session.planting=session.planting or {}
    session.planting[s]=a
    playSound('mineDrop')
  end
  return true
end

function O.chain(x,y,r)
  for _,a in ipairs(session.charges) do
    if (x-a.x)^2+(y-a.y)^2<r*r then a.fuse=math.min(a.fuse,0.3) end
  end
end

function O.update(dt)
  if pause==1 or not session.started then return end
  if session.c4Aim and not planter(session.c4Aim) then O.cancel() end
  local rounds=session.heRounds
  if rounds then
    for i=#rounds,1,-1 do
      local r=rounds[i]
      r.t=r.t+dt
      if r.t>=r.duration then
        table.remove(rounds,i)
        createExplosion('rifleGrenadeExplosion',r.tx,r.ty)
      end
    end
    if #rounds==0 then session.heRounds=nil end
  end
  local charges=session.charges
  if charges then
    for i=#charges,1,-1 do
      local a=charges[i]
      a.fuse=a.fuse-dt
      if a.fuse<=0 then
        table.remove(charges,i)
        createExplosion('tntExplosion',a.x,a.y)
        -- Flash explosionz frame 7 sets off other charges within 400 Flash px.
        O.chain(a.x,a.y,640)
      end
    end
  end
  if not session.planting then return end
  for s,a in pairs(session.planting) do
    a.elapsed=a.elapsed+dt
    if not planter(s) or distance2(s,a)>=160^2 then
      session.planting[s]=nil
      R.topNote('C4 placement interrupted. Charge retained.')
    elseif a.elapsed>=a.duration then
      session.planting[s]=nil
      s.reconC4=s.reconC4-1
      a.fuse,a.angle=30,love.math.random()*math.pi*2
      session.charges=session.charges or {}
      session.charges[#session.charges+1]=a
      playSound('mineDrop')
      R.topNote('C4 armed. 30 seconds to clear the area.')
    end
  end
end

function O.drawWorld()
  local g=love.graphics
  g.setColor(1,1,1,1)
  if session.heRounds then
    g.push('all')
    g.setLineWidth(2)
    for _,r in ipairs(session.heRounds) do
      local t=r.t/r.duration
      local dx,dy=r.tx-r.x,r.ty-r.y
      local x,y=r.x+dx*t,r.y+dy*t
      local z=math.min(26,r.duration*65)*4*t*(1-t)
      local tail=math.min(t,.016/r.duration)
      g.setColor(0,0,0,.45)
      g.circle('fill',x,y,3)
      g.setColor(.96,.81,.42,.7)
      g.line(x-dx*tail,y-z-dy*tail,x,y-z)
      g.setColor(.19,.2,.09,1)
      g.circle('fill',x,y-z,4)
      g.setColor(.95,.77,.32,1)
      g.circle('fill',x,y-z,2)
    end
    g.pop()
  end
  if session.charges and reconC4Charge then
    for _,a in ipairs(session.charges) do
      g.draw(reconC4Charge,a.x,a.y,a.angle,1,1,10,8)
    end
  end
  if session.planting then
    for _,a in pairs(session.planting) do
      g.setColor(0,0,0,0.8)
      g.rectangle('fill',a.x-21,a.y-26,42,7)
      g.setColor(0.85,0.76,0.42,1)
      g.rectangle('fill',a.x-20,a.y-25,40*a.elapsed/a.duration,5)
    end
    g.setColor(1,1,1,1)
  end
end

function O.hud(g,p)
  if pause==1 or not (session.c4Aim or session.formation or session.scatter) then return false end
  local mx,my=love.mouse.getPosition()
  local s=session.c4Aim
  if s then
    local x,y=squad.VC.mouseWorld(p,mx,my)
    g.setColor(0.9,0.8,0.4,0.8)
    g.circle('line',mx+(s.x-x)*ZOOM.z,my+(s.y-y)*ZOOM.z,80*ZOOM.z)
    squad.drawItem(g,squad.ITEM.c4,mx+18,my-16,28)
  end
  g.setFont(font(15))
  outlinedText(g,s and 'C4   /   Click inside the ring to plant   /   Right-click to cancel'
    or session.scatter and 'Scatter   /   Click to move the patrol   /   Right-click to cancel'
    or 'Formation   /   Click to move the center   /   Right-click to cancel',160,(R.mapOpen or RADIO.open) and 16 or 82,960,'center',1,0.9,0.6,1)
  return true
end
