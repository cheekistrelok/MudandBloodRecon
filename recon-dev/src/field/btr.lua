--@export (none)
-- Road-borne QRF. Passengers join infantry on dismount. The exposed gunner
-- is targetable throughout the trip. The carrier
-- follows the actual road (including culverts), never the game's free-roaming AI.
local B = {}
squad.BTR = B
local CAPACITY, SPEED, ARMOUR = 8, 180, 100
function B.rollVehicle()
  local zil=love.math.random(100)<=50
  return zil,zil and love.math.random(100)<=30
end

local SCALE = .163  -- 288 x 94 visible hull on a 128 px road

-- Arc lengths make a change in road direction independent of speed and dt.
local function path(road)
  local nodes=road.pts
  local dist={0}
  for i=2,#nodes do
    local a,b=nodes[i-1],nodes[i]
    dist[i]=dist[i-1]+math.sqrt((b[1]-a[1])^2+(b[2]-a[2])^2)
  end
  return {nodes=nodes,axis=road.axis,dist=dist,length=dist[#dist]}
end

-- Project the last report onto every segment. Keep the unloading area in
-- bounds even when the sound came from a corner or outside the map.
local function retarget(v,q)
  local k=v.axis
  local limit=(k==1 and R.mapW or R.mapH)-160
  local best=math.huge
  for i=2,#v.nodes do
    local a,b=v.nodes[i-1],v.nodes[i]
    if b[k]>=160 and a[k]<=limit then
      local dx,dy=b[1]-a[1],b[2]-a[2]
      local t=((q.x-a[1])*dx+(q.y-a[2])*dy)/(dx*dx+dy*dy)
      t=clamp(t,math.max(0,(160-a[k])/(b[k]-a[k])),math.min(1,(limit-a[k])/(b[k]-a[k])))
      local d=(a[1]+dx*t-q.x)^2+(a[2]+dy*t-q.y)^2
      if d<best then
        best=d
        v.goal=v.dist[i-1]+t*(v.dist[i]-v.dist[i-1])
      end
    end
  end
  v.tx,v.ty=q.x,q.y
end

local function position(v,s)
  local i=v.segment
  while i<#v.nodes and s>v.dist[i] do i=i+1 end
  while i>2 and s<v.dist[i-1] do i=i-1 end
  local a,b=v.nodes[i-1],v.nodes[i]
  local t=(s-v.dist[i-1])/(v.dist[i]-v.dist[i-1])
  v.segment,v.s=i,s
  v.x,v.y=a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t
  -- The sprite faces left. Back up if a new report is behind us.
  v.rot=math.atan2((a[2]-b[2])*v.dir,(a[1]-b[1])*v.dir)
end

local function world(v,x,y)
  local c,s=math.cos(v.rot),math.sin(v.rot)
  return v.x+x*c-y*s,v.y+x*s+y*c
end

-- Keep a normal axis infantry target behind the grips, with the turret
-- controlling his position and fire instead of a second infantry weapon.
local GRIP=22
local GUN_TRUCK_SEATS={7,35,108,136}
local function mount(v)
  local t=v.gunner
  local x,y=world(v,71,-2)
  local a=v.gun.angle
  t.x,t.y=x-GRIP*math.cos(a),y-GRIP*math.sin(a)
  t.rotation,t.flagged=a-math.pi/2,v.seenT
  t.targetx,t.targety,t.speed,t.patrolTimer=t.x,t.y,0,2
  t.state,t.stateTimer='idle',2
end

-- Preserve native troop indices for pending shots. An exiting operator
-- leaves no corpse or kill credit. A dead operator cannot be counted twice.
local function detach(v,reason)
  local t=v.gunner
  if not t then return end
  v.gunner=nil
  v.gun.flash,v.gun.burst=0,0
  if not alive(t) or reason=='blast' then
    squad.VC.countKills(1)
    if reason=='blast' and alive(t) then fakeGib(t.x,t.y,'axis') end
  end
  if reason then
    t.dead,t.health,t.flagged,t.onFire=1,-230,0,0
    t.x,t.y=-4096,-4096
  end
end

function B.dispatch(p,q)
  if q.btr or q.pool<CAPACITY or not R.road then return false end
  -- First eligible wave rides in. Later calls can draw another carrier.
  if q.sentBTR and love.math.random(0,99)>=squad.STRAT.vehicleChance(20) then return false end
  local v=path(R.road)
  retarget(v,q)
  if not v.goal then return false end
  local first=v.goal<=v.length/2
  v.dir,v.segment=first and 1 or -1,first and 2 or #v.nodes
  v.exit=first and v.length or 0
  position(v,first and 0 or v.length)
  return B.launch(p,q,v,first,B.rollVehicle())
end

-- F7 uses the real carrier slot, but supplies its own passengers and orders.
function B.debugSpawn(p,kind,x,y)
  local q=R.qrf
  if not q then return false,'Start a Recon patrol first.' end
  if q.btr then return false,'A carrier is already on the map.' end
  local road=R.road or {axis=1,pts={{0,y},{R.mapW,y}}}
  local v=path(road)
  retarget(v,{x=x,y=y})
  local start=v.goal
  if not start then return false,'No usable route here.' end
  local target=squad.VC.alive(p)[1] or {x=x,y=y}
  retarget(v,target)
  local first=start<=v.goal
  v.dir,v.segment=first and 1 or -1,2
  v.exit=first and v.length or 0
  position(v,start)
  v.debugSpawn=true
  return B.launch(p,q,v,first,kind~='btr152',kind=='zil151dshk')
end

function B.launch(p,q,v,first,zil,armed)
  v.zil,v.armed=zil,armed
  v.name=v.armed and 'ZIL-151 DShK' or v.zil and 'ZIL-151' or 'BTR-152'
  v.maxHp=v.zil and 60 or ARMOUR
  v.men,v.hp,v.seenT={},v.maxHp,0
  if v.armed then
    if not squad.VC.spawn(v.x,v.y,'nva',nil,true) then return false end
    v.gun={angle=v.rot+math.pi,cool=1,burst=0,flash=0}
    v.gunner=p.deployedTroops[#p.deployedTroops]
    v.gunner.reconGunner,v.gunner.name=true,'NVA DShK gunner'
    R.vcSpawned=num(R.vcSpawned,0)+1
    mount(v)
  end
  for row=-1,1,2 do
    for i=0,3 do
      v.men[#v.men+1]={id='nva',weapon=squad.STRAT.roll('nva'),
        x=v.armed and GUN_TRUCK_SEATS[i+1] or v.zil and 15+i*36 or (8+i*207)*SCALE,
        y=row*((v.armed and 28 or v.zil and 25 or 20)+love.math.random(-1,1)),
        rot=(row==1 and math.pi or 0)+love.math.random()*.26-.13}
    end
  end
  q.btr=v
  if v.debugSpawn then
    v.seenT=5
    return true
  end
  q.sentBTR,q.pool=true,q.pool-CAPACITY
  local side=v.axis==1 and (first and 'west' or 'east') or (first and 'north' or 'south')
  local cargo=v.armed and 'Eight NVA plus a gunner' or 'Eight NVA in back'
  log('QRF: '..v.name..' from the '..side..', '..cargo..'. Pool: '..q.pool)
  RADIO.incoming(p,'TOC: Recon, heads up. '..v.name..' inbound on the road from the '..side..'. '..cargo..', over.')
  return true
end

local function unload(v)
  local function door(i)
    local side=i<=4 and -1 or 1
    local along=((i-1)%4)*56-84
    local x,y=world(v,along,side*79)
    -- On a culvert keep the men on the deck instead of in the river.
    if JUNGLE.wet and JUNGLE.wet(x,y,12) then x,y=world(v,along,side*26) end
    return x,y
  end
  local men=v.men
  v.men,v.goal=nil,v.exit
  squad.QRF.deploy(v.x,v.y,#men,v.tx,v.ty,men,door)
end

-- The tripod is fixed in the centre of the bed. Traverse in world space,
-- independent of road bends, and check cover again before every shot.
local function gunUpdate(p,v,dt)
  local gun=v.gun
  gun.cool=math.max(0,gun.cool-dt)
  gun.flash=math.max(0,gun.flash-dt)
  local x,y=world(v,71,-2)
  local target,best=nil,1200^2
  for _,a in ipairs(squad.VC.alive(p)) do
    local d=(a.x-x)^2+(a.y-y)^2
    if d<best and a.health>=squad.MED.DOWN and not a.reconCarriedBy and not a.reconExtracted
        and not a.reconEvacuated and squad.VC.sees(x,y,a.x,a.y) then
      target,best=a,d
    end
  end
  if not target then gun.burst=0 return end
  local want=math.atan2(target.y-y,target.x-x)
  gun.angle=HELI.turnToward(gun.angle,want,2.5*dt)
  if gun.cool>0 or math.abs(HELI.angleDiff(gun.angle,want))>.09 then return end
  local rnd=love.math.random
  if gun.burst==0 then gun.burst=rnd(4,7) end
  gun.burst=gun.burst-1
  gun.cool=gun.burst>0 and .11 or rnd(16,28)/10
  gun.flash=.065
  HELI.soundAt('fifty',x,y,.75)
  -- Vanilla jeep coax accuracy roll. Recon carriers aren't native vehicle
  -- indices, so use the Shilka's infantry damage path for a confirmed hit.
  local hit=rnd(200)<20+(best<400^2 and 15 or 1)
  gun.range=math.sqrt(best)
  gun.shot=gun.angle+(hit and 0 or (rnd()-.5)*.13)
  if hit then squad.HVT.vehicleHit(p,target,rnd(20,45)) end
end

function B.update(p,dt,q)
  local v=q.btr
  if v.men and not v.debugSpawn and (q.x~=v.tx or q.y~=v.ty) then retarget(v,q) end
  local step=SPEED*dt
  position(v,v.s+clamp(v.goal-v.s,-step,step))
  if math.abs(v.s-v.goal)<.001 then
    if v.men then unload(v) else detach(v,'exit') q.btr=nil return end
  end
  v.seenT=math.max(0,v.seenT-dt)
  if v.gunner then
    if not alive(v.gunner) then detach(v) return end
    gunUpdate(p,v,dt)
    mount(v)
  end
end

local function destroy(p,v)
  R.qrf.btr=nil
  detach(v,'blast')
  if R.mission then R.mission.assets=num(R.mission.assets,0)+1 end
  if v.men then
    squad.VC.countKills(#v.men)
    R.vcSpawned=num(R.vcSpawned,0)+#v.men
    for _,seat in ipairs(v.men) do
      local x,y=world(v,seat.x,seat.y)
      fakeGib(x,y,'axis')
    end
  end
  -- Use the vanilla half-track debris physics, with the sixteen BTR pieces.
  -- No vehicle death routine, parked hull, or wreck decal.
  local copies={[7]=3,[9]=3,[12]=3,[13]=3,[14]=2}
  for i=1,16 do
    local name='btr152_debris'..i
    local image=rawget(_G,name)
    if image then
      for j=1,copies[i] or 1 do
        local part={}
        local x,y=world(v,love.math.random(-100,100),love.math.random(-32,32))
        addParticle(part,'halfTrack_debris'..i,x,y,math.rad(love.math.random(360)))
        part.sprite,part.xoffset,part.yoffset=name,image:getWidth()/2,image:getHeight()/2
        p.particles[#p.particles+1]=part
      end
    end
  end
end

-- Distance to the rotated hull, not the centre of a long vehicle.
local function distance2(v,x,y)
  local c,s=math.cos(v.rot),math.sin(v.rot)
  local dx,dy=x-v.x,y-v.y
  return math.max(0,math.abs(c*dx+s*dy)-144)^2+math.max(0,math.abs(c*dy-s*dx)-47)^2
end

function B.blast(p,e)
  local v=R.qrf.btr
  local d=distance2(v,e.x,e.y)
  local dmg=0
  if d<=num(e.atRadius,0)^2 then dmg=num(e.atDamage,0) end
  if d<=num(e.blastRadius,0)^2 then dmg=dmg+num(e.blastDamage,0)*.5 end
  if dmg<=0 then return end
  v.hp=v.hp-dmg
  if v.hp<=0 then destroy(p,v) end
end

function B.visible()
  local v=R.qrf and R.qrf.btr
  if v and (v.seenT>0 or rawget(_G,'showEnemy')==1) then return v end
end

function B.drawWorld()
  local v=B.visible()
  if not v then return end
  local g=love.graphics
  local truck,body=v.zil and reconZIL151 or reconBTR152,reconNVA_idle
  local w,h=truck:getWidth()/2,truck:getHeight()/2
  g.push('all')
  g.translate(v.x,v.y)
  g.rotate(v.rot)
  g.setColor(0,0,0,.36)
  g.draw(truck,4,5,0,SCALE,SCALE,w,h)
  g.setColor(1,1,1)
  g.draw(truck,0,0,0,SCALE,SCALE,w,h)
  if v.men then
    local bx,by=body:getWidth()/2,body:getHeight()/2
    local size=v.armed and .44 or .5
    for _,m in ipairs(v.men) do
      local gun=rawget(_G,'top_'..m.weapon) or top_ak47
      g.setColor(0,0,0,.42)
      g.draw(body,m.x+2,m.y+3,m.rot,size+.02,size+.02,bx,by)
      g.setColor(1,1,1)
      g.draw(gun,m.x,m.y,m.rot-1.1,1,1,gun:getWidth()/2+2,gun:getHeight()/2)
      g.draw(body,m.x,m.y,m.rot,size,size,bx,by)
    end
  end
  if v.gun then
    local gun=v.gun
    g.translate(71,-2)
    g.rotate(gun.angle-v.rot)
    if v.gunner and alive(v.gunner) then
      g.draw(body,-GRIP,0,-math.pi/2,.5,.5,body:getWidth()/2,body:getHeight()/2)
    end
    g.draw(reconDShK,0,0,0,1.55,-1.55,62,23)
    if gun.flash>0 then
      g.setColor(1,.8,.3,.9)
      g.circle('fill',68,0,5)
      g.rotate(gun.shot-gun.angle)
      g.line(68,0,gun.range,0)
    end
  end
  g.pop()
end

function B.hud(g,p,mx,my)
  local v=B.visible()
  if not v or distance2(v,squad.VC.mouseWorld(p,mx,my))>0 then return false end
  g.setFont(font(13))
  local cargo=v.men and '8 NVA aboard' or 'Empty'
  local hint='Use explosives or air support.'
  if v.gun then
    if v.gunner and alive(v.gunner) then
      cargo=v.men and '8 + gunner' or 'Gunner'
      hint=string.format('Gunner: %d HP. Target with small arms.',v.gunner.health)
    else hint='Gunner killed. DShK disabled.' end
  end
  outlinedText(g,string.format('%s  /  %s  /  Armour %d of %d\n%s',v.name,cargo,v.hp,v.maxHp,hint),
    clamp(mx+16,4,942),clamp(my-40,4,600),330,'left',.98,.88,.57,1)
  return true
end
