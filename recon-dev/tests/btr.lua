-- From recon-dev with LuaJIT. Use actual QRF, group creation, road and blast paths.
love={run=function() end,math={random=math.random},timer={getTime=os.clock},graphics={}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
local Q,B=squad.QRF,squad.BTR
-- Pin the replacement roll for the passenger identity assertions.
squad.VC.rollSapper=function() return false end
local roll=B.rollVehicle
local random=love.math.random
local zilCount,gunCount=0,0
for i=1,100 do
  for j=1,100 do
    local n=0
    love.math.random=function() n=n+1 return n==1 and i or j end
    local zil,armed=roll()
    if zil then zilCount=zilCount+1 end
    if armed then assert(zil) gunCount=gunCount+1 end
  end
end
assert(zilCount==5000 and gunCount==1500)
love.math.random=random
B.rollVehicle=function() return false,false end
local p={deployedTroops={},particles={},deco={},explosions={}}
player=p
R.mapW,R.mapH=4000,4000
local calls,gibs={},{}
function RADIO.incoming(_,msg) calls[#calls+1]=msg end
function squad.STEALTH.update() end
function squad.AMMO.update() end
function CLOCK.dark() return 1 end
function spawnAxisTroops(x,y)
  p.deployedTroops[#p.deployedTroops+1]={x=x,y=y,faction='axis'}
end
function weaponCreator(w,tag) w.tag=assert(tag) end
function fakeGib(x,y,faction)
  assert(faction=='axis')
  gibs[#gibs+1]={x,y}
end
function addParticle(t,tag,x,y,rot)
  assert(tag:match('^halfTrack_debris%d+$'))
  t.typez,t.x,t.y,t.rot=tag,x,y,rot
end
local image={getWidth=function() return 32 end,getHeight=function() return 16 end}
for i=1,16 do _G['btr152_debris'..i]=image end
reconNVA_idle,reconBTR152,top_ak47=image,image,image
local draws=0
local function noop() end
love.graphics={push=noop,pop=noop,rotate=noop,translate=noop,setColor=noop,
  draw=function(im) assert(im) draws=draws+1 end}
local function start(road,pool,x,y)
  p.deployedTroops,p.particles,p.deco={},{},{}
  R.mission={vcKills=0}
  squad.VC.reset()
  squad.STRUCT.live={}
  Q.reset({qrf=3})
  local q=R.qrf
  R.road=road
  q.pool=pool
  Q.alert(x,y)
  q.timer=2
  Q.update(p,.05)
  assert(not q.btr and #p.deployedTroops==0)
  Q.update(p,.051)
  return q,q.btr
end
local road={axis=1,pts={{-256,1000},{1000,1000},{2000,1500},{3000,1000},{4256,1000}}}
local function hit(x,y,damage)
  p.explosions={{x=x,y=y,atDamage=damage,atRadius=25,blastRadius=15,blastDamage=0}}
  squad.STRUCT.blast(p,x,y)
end

-- Roadless and undersized QRFs still send infantry.
local q,v=start(nil,30,900,1600)
assert(not v and #p.deployedTroops>=3)
q,v=start(road,7,900,1600)
assert(not v and #p.deployedTroops>=3)
q,v=start(road,30,900,1000)
assert(v and q.pool==22 and not B.visible() and #v.men==8 and v.x<0)
assert(calls[#calls]:find('west') and not B.dispatch(p,q))
local seats=v.men
Q.update(p,5)
assert(math.abs(v.x-644)<.001 and #p.deployedTroops==0)
Q.alert(1275,1700) -- perpendicular projection onto the diagonal is (1500,1250)
q.timer=-10
for i=1,1000 do
  Q.update(p,.016)
  if not v.men then break end
  assert(#p.deployedTroops==0)
  if v.x>1000 then assert(math.abs(v.y-1000-(v.x-1000)*.5)<.001) end
end
assert(math.abs(v.x-1500)<.001 and math.abs(v.y-1250)<.001)
assert(#p.deployedTroops==8 and R.vcSpawned==8)
for i,s in ipairs(p.deployedTroops) do
  assert(s.reconUnit=='nva' and s.vc.qrf and s.vc.mode=='go' and s.weapon.tag==seats[i].weapon)
  assert(s.vc.gx==1275 and s.vc.gy==1700 and not s.vc.post)
end
hit(v.x,v.y,100)
assert(not q.btr and #gibs==0 and #p.deployedTroops==8 and #p.particles==25 and R.mission.vcKills==0)

-- A loaded carrier takes damage along the hull and dies once, without a wreck.
local vertical={axis=2,pts={{1300,-256},{1300,4256}}}
q,v=start(vertical,8,1650,2900)
assert(q.pool==0 and v.y>4000 and calls[#calls]:find('south'))
Q.update(p,5)
assert(math.abs(v.y-3356)<.001,v.y)
p.deployedTroops[1]={x=1400,y=3356,health=100,reconSkills={},reconDiscoveryTimer=100,reconScanTimer=0,faction='allied',playerControlled=1}
Q.update(p,.25)
local clear=false
squad.VC.sees=function() return clear end
squad.HVT.zsu={x=v.x,y=v.y,spotted=true}
squad.SPOT.update(p,1)
assert(not B.visible() and not squad.HVT.zsu.seenT)
clear=true
squad.SPOT.update(p,1)
assert(B.visible()==v and squad.HVT.zsu.seenT==15)
squad.HVT.zsu=nil
clear=false
assert(v.seenT==15)
v.seenT=.001
B.update(p,.002,q)
squad.SPOT.update(p,1)
assert(not B.visible())
clear=true
squad.SPOT.update(p,1)
assert(B.visible()==v)
B.drawWorld()
assert(draws==26)
hit(v.x+95,v.y,100)
assert(v.hp==100)
hit(v.x,v.y+150,60)
assert(v.hp==40)
hit(v.x,v.y-140,50)
hit(v.x,v.y,100)
Q.update(p,20)
assert(not q.btr and #p.deployedTroops==1 and #p.deco==0 and #gibs==8)
assert(R.mission.vcKills==8 and R.mission.nightKills==8 and R.mission.assets==1)
local kinds={}
assert(#p.particles==25)
for _,t in ipairs(p.particles) do kinds[t.sprite]=true end
for i=1,16 do assert(kinds['btr152_debris'..i]) end

-- Unload on a bridge, then cross the far edge without a second drop.
q,v=start(vertical,30,1400,650)
JUNGLE.wet=function(x,y) return math.abs(x-1300)>45 end
Q.update(p,50)
assert(math.abs(v.y-650)<.001 and not v.men and #p.deployedTroops==8)
for _,s in ipairs(p.deployedTroops) do assert(not JUNGLE.wet(s.x,s.y)) end
v.seenT=1
B.drawWorld()
assert(draws==28)
Q.update(p,50)
assert(not q.btr and #p.deployedTroops==8 and #gibs==8)
assert(R.mission.vcKills==0 and R.mission.assets==nil)
squad.STRAT.vehicleChance=function() return 100 end
assert(B.dispatch(p,q) and q.pool==14)
Q.update(p,3)
local prev=q.btr.y
Q.alert(1550,-300)
q.timer=-10
Q.update(p,.25)
assert(q.btr.y<prev and q.btr.men)
Q.update(p,10)
assert(not q.btr.men and math.abs(q.btr.y-160)<.001 and #p.deployedTroops==16)
B.rollVehicle=function() return true,false end
q,v=start(road,8,900,1000)
assert(v.zil and not v.gun and v.hp==60 and #v.men==8)
hit(v.x,v.y,10)
assert(not B.visible() and v.hp==50)
hit(v.x,v.y,50)
assert(not q.btr and #gibs==16 and #p.particles==25)
B.rollVehicle=function() return true,true end
q,v=start(road,8,1600,1000)
B.update(p,3,q)
local a={x=v.x,y=v.y+600,faction='allied',health=100,playerControlled=1}
local gunner=assert(v.gunner)
assert(gunner==p.deployedTroops[1] and gunner.reconUnit=='nva' and gunner.health==60 and #v.men==8)
p.deployedTroops[2]=a
local shots=0
HELI.soundAt=function(name) assert(name=='fifty') shots=shots+1 end
clear=false
B.update(p,1,q)
assert(shots==0)
clear=true
local angle=v.gun.angle
love.math.random=function(lo,hi) return hi and lo or 1 end
for i=1,30 do
  B.update(p,.05,q)
  if shots>0 then break end
end
love.math.random=random
assert(shots==1 and a.health==80 and v.gun.angle~=angle and not B.visible())
v.seenT=1
reconZIL151,reconDShK=image,image
love.graphics.line,love.graphics.circle=noop,noop
B.drawWorld()
a.reconAboard=true
B.update(p,12,q)
assert(shots==1 and not v.men and #p.deployedTroops==10 and v.gunner==gunner)
assert(math.abs(gunner.x-v.x)<140 and math.abs(gunner.y-v.y)<100)
a.reconAboard=nil
a.x,a.y,a.reconSkills,a.reconScanTimer,a.reconDiscoveryTimer=v.x,v.y+100,{},0,100
squad.SPOT.update(p,1)
assert(gunner.flagged==15 and gunner.reconSpotted and B.visible()==v)
gunner.health=0
local hp=v.hp
B.update(p,.05,q)
assert(not v.gunner and v.hp==hp and R.mission.vcKills==1)
local x=v.x
B.update(p,1,q)
assert(shots==1 and x~=v.x and R.mission.vcKills==1)
hit(v.x,v.y,100)
assert(R.mission.vcKills==1 and not q.btr)
q,v=start(road,8,1600,1000)
gunner=v.gunner
hit(v.x,v.y,100)
assert(not q.btr and gunner.dead==1 and R.mission.vcKills==9 and #gibs==25)
q,v=start(road,8,1600,1000)
gunner=v.gunner
B.update(p,20,q)
assert(v.gunner==gunner and not v.men)
B.update(p,20,q)
assert(not q.btr and gunner.dead==1 and R.mission.vcKills==0)
squad.VC.reset()
assert(not B.visible())
print('BTR: routing, dispatch, passengers, visibility, exit, casualties and debris OK')
]=]))()
