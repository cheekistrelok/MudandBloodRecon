--@export (none)
-- Road-borne QRF. Only dismounted men belong in deployedTroops. The carrier
-- follows the actual road (including culverts), never the game's free-roaming AI.
local B = {}
squad.BTR = B
local CAPACITY, SPEED, ARMOUR = 8, 180, 100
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
  v.men,v.hp,v.seenT,v.scan={},ARMOUR,0,0
  for row=-1,1,2 do
    for i=0,3 do
      v.men[#v.men+1]={id='nva',weapon=squad.STRAT.roll('nva'),
        x=(8+i*207)*SCALE,y=row*(20+love.math.random(-1,1)),
        rot=(row==1 and math.pi or 0)+love.math.random()*.26-.13}
    end
  end
  q.btr,q.sentBTR,q.pool=v,true,q.pool-CAPACITY
  local side=v.axis==1 and (first and 'west' or 'east') or (first and 'north' or 'south')
  log('QRF: BTR-152 from the '..side..', eight NVA aboard. Pool: '..q.pool)
  RADIO.incoming(p,'TOC: Recon, heads up. BTR-152 inbound on the road from the '..side..'. Eight NVA in back, over.')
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

function B.update(p,dt,q)
  local v=q.btr
  if v.men and (q.x~=v.tx or q.y~=v.ty) then retarget(v,q) end
  local step=SPEED*dt
  position(v,v.s+clamp(v.goal-v.s,-step,step))
  if math.abs(v.s-v.goal)<.001 then
    if v.men then unload(v) else q.btr=nil return end
  end
  -- Short visibility memory as on the Shilka. Never use observers for routing.
  v.seenT=math.max(0,v.seenT-dt)
  v.scan=v.scan-dt
  if v.scan<=0 then
    v.scan=.25
    for _,a in ipairs(squad.VC.alive(p)) do
      local d=(a.x-v.x)^2+(a.y-v.y)^2
      if d<300^2 or (d<squad.SPOT.range(a,CLOCK.dark()>=.5)^2 and squad.VC.sees(a.x,a.y,v.x,v.y)) then
        v.seenT=5
        break
      end
    end
  end
end

local function destroy(p,v)
  R.qrf.btr=nil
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
  v.hp,v.seenT=v.hp-dmg,5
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
  local truck,body=reconBTR152,reconNVA_idle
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
    for _,m in ipairs(v.men) do
      local gun=rawget(_G,'top_'..m.weapon) or top_ak47
      g.setColor(0,0,0,.42)
      g.draw(body,m.x+2,m.y+3,m.rot,.52,.52,bx,by)
      g.setColor(1,1,1)
      g.draw(gun,m.x,m.y,m.rot-1.1,1,1,gun:getWidth()/2+2,gun:getHeight()/2)
      g.draw(body,m.x,m.y,m.rot,.5,.5,bx,by)
    end
  end
  g.pop()
end

function B.hud(g,p,mx,my)
  local v=B.visible()
  if not v or distance2(v,squad.VC.mouseWorld(p,mx,my))>0 then return false end
  g.setFont(font(13))
  local cargo=v.men and '8 NVA aboard' or 'Empty'
  outlinedText(g,string.format('BTR-152  /  %s  /  Armour %d of %d\nUse explosives or air support.',cargo,v.hp,ARMOUR),
    clamp(mx+16,4,942),clamp(my-40,4,600),330,'left',.98,.88,.57,1)
  return true
end
