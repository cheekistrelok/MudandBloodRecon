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
