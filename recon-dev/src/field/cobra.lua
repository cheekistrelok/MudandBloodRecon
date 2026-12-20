--@export (none)
-- AH-1G. Positions are world coordinates at the rotor mast, shared with the Huey.
local C={}
RADIO.COBRA=C
local function rnd(...) return love.math.random(...) end
local function dist2(a,b) return (a.x-b.x)^2+(a.y-b.y)^2 end
local function alive(t) return t and num(t.health,0)>0 and num(t.dead,0)==0 and not t.reconAboard end
local function ranger(t) return alive(t) and t.faction=='allied' and t.playerControlled==1 end
local function spotted(t) return alive(t) and squad.VC.isUnit(t) and num(t.flagged,0)>0 end

function C.request(op)
  return RADIO.pick({
    'Snake Six, Birch. Request gunship cover in %s. We have friendlies on the ground, over.',
    'Birch to Snake Six. Need a pair of eyes and some firepower over %s. Can you cover us?',
    'Snake Six, pick up our patrol in %s. Request guns and rockets on call, over.',
    'Snake, Birch here. Can you put a Cobra over %s? We need cover moving through the bush.'
  }):format(sectorName(op.x,op.y))
end
local function aircraft(eta)
  return {eta=eta,left=120,scan=0,rotorT=0,soundCheck=0,scale=HELI.AIR,sparks={},runs=0}
end
function C.accept()
  local eta=rnd(20,45)
  RADIO.cobra=aircraft(eta)
  if R.mission then R.mission.supportCalls=num(R.mission.supportCalls,0)+1 end
  RADIO.answer(RADIO.pick({
    'Snake Six inbound, %d seconds. Pop smoke so we know where you are. Two minutes on station.',
    'Roger, Birch. Guns overhead in %d seconds. Pop smoke to keep us off your boys. We have two minutes.',
    'Birch, Snake Six. ETA %d seconds, two minutes of cover. Mark friendlies with smoke to avoid friendly fire.'
  }):format(eta)..RADIO.turnaround('cobra'))
  playSound('reconRadioCall')
  RADIO.open,RADIO.logOpen,RADIO.press=false,false,nil
end
function C.reset()
  if RADIO.cobra then HELI.stopSound(RADIO.cobra) end
  if RADIO.escorts then HELI.stopSound(RADIO.escorts) end
  RADIO.cobra,RADIO.cobraMarks,RADIO.escorts=nil,nil,nil
end
local function pauseLoop(a)
  if a and a.loop and not a.paused then a.loop:pause() a.paused=true end
end
function C.pause()
  pauseLoop(RADIO.cobra)
  pauseLoop(RADIO.escorts)
end

-- Remember the pilot's visual fix, even after the smoke particles disperse.
function C.mark(x,y)
  RADIO.cobraMarks=RADIO.cobraMarks or {}
  table.insert(RADIO.cobraMarks,{x=x,y=y,age=0})
end
local function marked(p)
  for _,m in ipairs(RADIO.cobraMarks or {}) do
    for _,t in ipairs(p.deployedTroops) do
      if ranger(t) and dist2(t,m)<=300^2 then return true end
    end
  end
  return false
end
local function edge(t,off)
  local w,h=R.mapW,R.mapH
  local d=math.min(t.x,t.y,w-t.x,h-t.y)
  if d==t.x then return -off,t.y elseif d==t.y then return t.x,-off
  elseif d==w-t.x then return w+off,t.y else return t.x,h+off end
end
-- Free gunships enter together near the insertion sector. Keep the radio
-- sortie independent so it retains its own ETA, cooldown and departure.
function C.deploy(count)
  local t=R.mainLZ
  local x,y=edge(t,0)
  local vertical=x==0 or x==R.mapW
  local span=vertical and R.mapH or R.mapW
  local step=count>1 and math.min(650,(span-200)/(count-1)) or 0
  local width=step*(count-1)
  local start=clamp((vertical and y or x)-width/2,100,span-100-width)
  local group={soundCheck=0}
  for i=1,count do
    local a=aircraft(0)
    local offset=start+(i-1)*step
    a.x,a.y=vertical and x or offset,vertical and offset or y
    a.heading=math.atan2(t.y-a.y,t.x-a.x)
    a.active,a.escort,a.rotorT=true,i,(i-1)/30
    group[i]=a
  end
  RADIO.escorts=group
  R.topNote(count..(count==1 and ' Cobra' or ' Cobras')..' on station for two minutes. Pop smoke to mark friendlies.')
end
local function arrive(p,a)
  local t=RADIO.operator(p) or {x=R.mapW/2,y=R.mapH/2}
  a.x,a.y=edge(t,0)
  a.heading=math.atan2(t.y-a.y,t.x-a.x)
  a.active=true
  RADIO.incoming(p,RADIO.pick({
    'Birch, Snake Six on station. Pop smoke to mark your patrol. Looking for targets.',
    'Snake Six overhead, Birch. Give me smoke on your position. Guns are hot.'
  }))
end
local function scan(p,a)
  local near,friend=math.huge,math.huge
  a.enemy,a.friend=nil,nil
  for _,t in ipairs(p.deployedTroops) do
    if alive(t) and squad.VC.isUnit(t) then
      local d=dist2(a,t)
      HELI.groundFire(p,t,d,a)
      if spotted(t) and d<near then near,a.enemy=d,t end
    elseif ranger(t) and dist2(a,t)<friend then friend,a.friend=dist2(a,t),t end
  end
end

-- Project offsets in the 280 x 330 body image through the same transform as HELI.draw.
local function mount(a,side,forward)
  local c,s,k=math.cos(a.heading),math.sin(a.heading),2*a.scale
  return a.x+(forward*c+side*s)*k,a.y+(forward*s-side*c)*k
end
local pods={-33,33,-24,24}
local function fire(p,a,r)
  local i=r.fired
  if r.rockets then
    local x,y=mount(a,pods[i%4+1],26)
    local tx,ty=r.x+rnd(-65,65),r.y+rnd(-65,65)
    -- Steam's single round creates rocketGrenade, smokeDrip trail and fleigExplosion.
    local rot=math.atan2(ty-y,tx-x)-math.pi/2
    fliegering({x=x,y=y,rotation=rot},tx,ty)
    local puff={}
    addParticle(puff,'smokeDrip',x,y,rot)
    table.insert(p.particles,puff)
    HELI.soundAt('rocketFire'..rnd(1,6),x,y,0.65)
  else
    local x,y=mount(a,0,106)
    local f,l=600*i/(r.count-1)-300,rnd(-100,100)
    local tx,ty=r.x+f*r.c-l*r.s,r.y+f*r.s+l*r.c
    a.trace={x=x,y=y,tx=tx,ty=ty,t=0.045}
    if i%6==0 then HELI.soundAt('p47FiringSound',x,y,0.45) end
    createExplosion('flakExplosion',tx,ty)
  end
  r.fired=i+1
end
local function warn(p,r)
  if not R.mission or R.mission.cobraDanger or RADIO.mode==1 or RADIO.battery<=0 then return end
  for _,t in ipairs(p.deployedTroops) do
    if ranger(t) then
      local dx,dy=t.x-r.x,t.y-r.y
      local f=math.max(0,math.abs(dx*r.c+dy*r.s)-(r.rockets and 0 or 300))
      local l=math.max(0,math.abs(dy*r.c-dx*r.s)-(r.rockets and 0 or 100))
      if f*f+l*l<=800^2 and RADIO.operator(p) then
        R.mission.cobraDanger=true
        RADIO.incoming(p,RADIO.pick({
          'Birch, get down! Snake Six rolling in, danger close! Keep your heads down!',
          'Danger close! Danger close! Birch, hit the dirt, we are coming in low!',
          'Snake Six is hot! Birch, take cover NOW! Danger close!'
        }))
        return
      end
    end
  end
end
local function commit(p,a,t)
  a.runs=a.runs+1
  local rockets=a.runs%2==0
  local h=a.heading
  a.run={x=t.x,y=t.y,c=math.cos(h),s=math.sin(h),rockets=rockets,
    count=rockets and 6 or 28,interval=rockets and 0.25 or 0.055,fired=0,time=-0.65,
    drift=not a.mistake and rnd()<0.5,friend=a.mistake}
  a.target,a.mistake=nil,nil
  warn(p,a.run)
end
local function move(a,dx,dy,dt)
  a.x=clamp(a.x+dx*dt,0,R.mapW)
  a.y=clamp(a.y+dy*dt,0,R.mapH)
end
local function attack(p,a,dt)
  local r=a.run
  if r.friend and marked(p) then
    a.run=nil
    a.breakTime=2
    return
  end
  if r.time<0 and r.time+dt>=0 then warn(p,r) end
  r.time=r.time+dt
  if r.drift then move(a,-r.s*42,r.c*42,dt)
  else move(a,r.c*245,r.s*245,dt) end
  while r.fired<r.count and r.time+1e-8>=r.fired*r.interval do fire(p,a,r) end
  if r.fired==r.count then
    a.run=nil
    a.breakTime=r.drift and 2.5 or 3.8
    a.hover=r.drift
  end
end
local function navigate(p,a,dt)
  if a.breakTime then
    a.breakTime=a.breakTime-dt
    local h=a.heading
    if a.hover then move(a,-65*math.sin(h),65*math.cos(h),dt)
    else move(a,530*math.cos(h),530*math.sin(h),dt) end
    if a.breakTime<=0 then a.breakTime,a.hover=nil,nil end
    return
  end
  if a.target then
    if a.mistake then
      if not ranger(a.target) or marked(p) or not spotted(a.enemy) then
        a.target,a.mistake=nil,nil
      end
    elseif not spotted(a.target) then a.target=nil end
  end
  if not a.target and spotted(a.enemy) then
    -- One decision per run. A patrol with no contacts never rolls for friendly fire.
    a.mistake=ranger(a.friend) and not marked(p) and rnd()<0.10
    a.target=a.mistake and a.friend or a.enemy
  end
  if not a.target then
    if not a.way or dist2(a,a.way)<250^2 then
      a.way={x=rnd(400,R.mapW-400),y=rnd(400,R.mapH-400)}
    end
    local h=math.atan2(a.way.y-a.y,a.way.x-a.x)
    a.heading=HELI.turnToward(a.heading,h,2.5*dt)
    move(a,465*math.cos(a.heading),465*math.sin(a.heading),dt)
    return
  end
  local t=a.target
  local dx,dy=t.x-a.x,t.y-a.y
  local d=math.sqrt(dx*dx+dy*dy)
  local h=math.atan2(dy,dx)
  a.heading=HELI.turnToward(a.heading,h,2.6*dt)
  if d<940 then
    -- Back off before firing. At a map edge peel toward the interior for clearance.
    local bx,by=-math.cos(h),-math.sin(h)
    if a.x+bx*80<0 or a.x+bx*80>R.mapW or a.y+by*80<0 or a.y+by*80>R.mapH then
      local out=math.atan2(R.mapH/2-t.y,R.mapW/2-t.x)
      a.reposition={x=t.x+1050*math.cos(out),y=t.y+1050*math.sin(out)}
    end
    move(a,420*bx,420*by,dt)
  elseif d>1150 then
    local speed=540*math.max(0,math.cos(a.heading-h))
    move(a,speed*math.cos(a.heading),speed*math.sin(a.heading),dt)
  elseif math.abs(HELI.angleDiff(a.heading,h))<0.045 then
    a.heading=h
    commit(p,a,t)
  end
end
local function updateOne(p,dt,a)
  if not a.active then
    a.eta=a.eta-dt
    if a.eta>1e-8 then return end
    arrive(p,a)
    dt=math.max(0,-a.eta)
  end
  if a.paused and a.loop then a.loop:play() a.paused=nil end
  a.rotorT=a.rotorT+dt
  a.left=a.left-dt
  if a.trace then
    a.trace.t=a.trace.t-dt
    if a.trace.t<=0 then a.trace=nil end
  end
  for i=#a.sparks,1,-1 do
    local sp=a.sparks[i]
    sp.t=sp.t-dt
    if sp.t<=0 then table.remove(a.sparks,i) end
  end
  if a.left<=1e-8 then
    if not a.exit then
      a.run,a.trace=nil,nil
      local x,y=edge(a,850)
      a.exit={x=x,y=y}
      if a.escort then
        if a.escort==1 then RADIO.incoming(p,'Birch, Cobra flight returning to base. Good hunting, out.') end
      else RADIO.incoming(p,RADIO.pick({
        'Birch, Snake Six breaking station. Heading home for fuel and ammo, out.',
        'Snake Six off your net, Birch. Two minutes are up. Good hunting, out.'
      })) end
    end
    local h=math.atan2(a.exit.y-a.y,a.exit.x-a.x)
    a.heading=HELI.turnToward(a.heading,h,2.6*dt)
    a.x,a.y=a.x+600*math.cos(a.heading)*dt,a.y+600*math.sin(a.heading)*dt
    if a.x< -600 or a.y< -600 or a.x>R.mapW+600 or a.y>R.mapH+600 then return true end
  else
    a.scan=a.scan-dt
    if a.scan<=0 then scan(p,a) a.scan=0.5 end
    if a.run then attack(p,a,dt)
    elseif a.reposition then
      local h=math.atan2(a.reposition.y-a.y,a.reposition.x-a.x)
      a.heading=HELI.turnToward(a.heading,h,2.6*dt)
      move(a,460*math.cos(h),460*math.sin(h),dt)
      if dist2(a,a.reposition)<60^2 then a.reposition=nil end
    else navigate(p,a,dt) end
  end
  if not a.escort then HELI.updateSound(p,dt,a) end
end

function C.update(p,dt)
  local called,group=RADIO.cobra,RADIO.escorts
  if not called and not group then
    local marks=RADIO.cobraMarks or {}
    for i=#marks,1,-1 do
      marks[i].age=marks[i].age+dt
      if marks[i].age>45 then table.remove(marks,i) end
    end
    if #marks==0 then RADIO.cobraMarks=nil end
    return
  end
  if called and updateOne(p,dt,called) then
    HELI.stopSound(called)
    RADIO.cobra=nil
  end
  if group then
    -- One rotor loop follows the nearest escort to avoid stacking audio.
    local nearest=math.huge
    local cx,cy=num(p.screenx,0)+640,num(p.screeny,0)+360
    for i=#group,1,-1 do
      local a=group[i]
      if updateOne(p,dt,a) then table.remove(group,i)
      else
        local d=(a.x-cx)^2+(a.y-cy)^2
        if d<nearest then nearest,group.x,group.y=d,a.x,a.y end
      end
    end
    if #group==0 then
      HELI.stopSound(group)
      RADIO.escorts=nil
    else
      if group.paused and group.loop then group.loop:play() group.paused=nil end
      HELI.updateSound(p,dt,group)
    end
  end
  if not RADIO.cobra and not RADIO.escorts then RADIO.cobraMarks=nil end
end

local function drawOne(a)
  if not a or not a.active then return end
  HELI.draw(a)
  local g=love.graphics
  g.push('all')
  local tr=a.trace
  if tr then
    g.setColor(1,0.8,0.32,0.7)
    g.circle('fill',tr.x,tr.y,6)
    g.setLineWidth(2)
    local f=tr.t/0.045
    g.line(tr.tx+(tr.x-tr.tx)*f,tr.ty+(tr.y-tr.ty)*f,
      tr.tx+(tr.x-tr.tx)*f*0.7,tr.ty+(tr.y-tr.ty)*f*0.7)
  end
  for _,sp in ipairs(a.sparks) do
    local im=rawget(_G,sp.img)
    if type(im)=='userdata' then
      g.setColor(1,1,1,math.min(1,sp.t*6))
      g.draw(im,sp.x,sp.y,sp.rot,0.6,0.6,im:getWidth()/2,im:getHeight()/2)
    end
  end
  g.pop()
end
function C.draw()
  if RADIO.escorts then
    for _,a in ipairs(RADIO.escorts) do drawOne(a) end
  end
  drawOne(RADIO.cobra)
end
