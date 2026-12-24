love={run=function()end,math={random=math.random},timer={getTime=os.clock},graphics={},audio={stop=function()end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
local a={x=1800,y=1900,name='Allen',playerControlled=1,health=100,dead=0,reconRadio=1,faction='allied',reconSkills={}}
local p={deployedTroops={a}}
local ref={name='Allen'}
local prof={reconRoster={ref},reconIntel=50}
player=p
session={profile=prof,refs={{field=a,ref=ref}},globals={},started=true}
squad.SPOT.reset()
R.mission={time=0,quiet=0,coverN=31,vcKills=1,squadSpotted=false}
R.objective={kind='recon',goal=30}
squad.OPS.main=R.objective
R.signalMod=100
CLOCK.start(23)
RADIO.reset() RADIO.mode=2
local function call(channel,index)
 RADIO.channel=channel
 RADIO.call(p,RADIO.opts(RADIO.channels[channel])[index])
 if RADIO.busy then RADIO.resolve(p) end
 return RADIO.popup.answer
end
local C=RADIO.COBRA
local vc={tag='reconLFVC',x=2020,y=1900,health=50,dead=0,faction='enemy',flagged=0,vc={mode='flee'}}
p.deployedTroops[2]=vc
p.particles={}
local engine=assert(io.open('../../../mnb/includes/urb_engine.lua','rb'))
assert(loadstring(assert(engine:read('*a'):match('(function fliegering.-\nend)'))))()
engine:close()
-- 1.0 tracks rescue ribbon sources in Classic only.
function classicRescueSource() return nil end
CampaignMemorial={launch=function() return nil end}
function distanceCheck(x,y,u,v) return math.sqrt((x-u)^2+(y-v)^2) end
function insideBunker() return false end
coveredBuilding=insideBunker
randNbr=math.random
local shots,rockets,smoke,alerts=0,0,0,0
local incoming=RADIO.incoming
function RADIO.incoming(pl,msg)
 if msg:lower():find('danger close') then alerts=alerts+1 end
 incoming(pl,msg)
end
function createExplosion(name,x,y)
 assert(name=='flakExplosion')
 shots=shots+1
end
local now,last=0,nil
function addParticle(t,k,x,y,h)
 t.x,t.y,t.sprite=x,y,k
 if k=='rocketGrenade' then
   local b=RADIO.cobra
   local dx,dy=(x-b.x)/2.6,(y-b.y)/2.6
   local f=dx*math.cos(b.heading)+dy*math.sin(b.heading)
   local l=dx*math.sin(b.heading)-dy*math.cos(b.heading)
   assert(math.abs(f-26)<0.001 and math.abs(l-({-33,33,-24,24})[b.run.fired%4+1])<0.001)
   if b.run.fired>0 then assert(math.abs(now-last-0.25)<0.001) end
   last=now
   rockets=rockets+1
 else assert(k=='smokeDrip') smoke=smoke+1 end
end
local function advance(n)
 for i=1,n do now=now+0.01 C.update(p,0.01) end
end
assert(RADIO.channels[6].cobra)
RADIO.open=true
local msg=call(6,1)
assert(RADIO.open and RADIO.channel==6)
local b=assert(RADIO.cobra,msg)
assert(msg:find('smoke') and msg:find('two hours') and RADIO.cooldowns.cobra==120)
assert(b.eta>=20 and b.eta<=45)
local eta=b.eta
pause=1 RADIO.update(p,1) pause=0 assert(b.eta==eta)
call(6,1) assert(RADIO.cobra==b)
advance(eta*100-1) assert(not b.active)
advance(1) assert(b.active and b.x<0.001)
local draws={}
local g=love.graphics
g.push,g.pop,g.setColor=function() end,function() end,function() end
g.newQuad=function(x,y,w,h) return {x=x,y=y,w=w,h=h} end
g.draw=function(img,q,x,y,rot,sx,sy,ox,oy)
 if type(q)~='table' then q,x,y,rot,sx,sy,ox,oy={x=0,y=0},q,x,y,rot,sx,sy,ox end
 draws[#draws+1]={img=img,x=x,y=y,rot=rot,s=sx,ox=ox+q.x,oy=oy+q.y}
end
reconCobra_body=newproxy(true)
for i=1,12 do _G['reconHuey_rotor'..i]=newproxy(true) end
for i=1,12 do
 b.rotorT=(i-0.5)/30
 draws={}
 C.draw()
 assert(#draws==6 and draws[4].img==reconCobra_body)
 for j=1,6 do
  local d=draws[j]
  local body=draws[j<=3 and 1 or 4]
  assert(d.x==body.x and d.y==body.y and d.s==(j<=3 and 2 or 2.6) and d.rot==b.heading-math.pi/2)
  if j%3~=1 then assert(d.img==_G['reconHuey_rotor'..i]) end
  if j%3==2 then assert(133-d.ox==132-140 and 22-d.oy==54-190)
  else assert(d.ox==140 and d.oy==190) end
 end
end
advance(300) assert(not b.run and b.runs==0 and b.x>0)
C.mark(a.x,a.y)
vc.flagged=20
advance(11700)
assert(b.exit and alerts==1 and shots>=28 and rockets>=6 and smoke==rockets)
local n=shots+rockets
for i=1,2000 do if not RADIO.cobra then break end advance(1) end
assert(not RADIO.cobra and n==shots+rockets)
RADIO.cooldowns.cobra=nil
call(6,1)
b=RADIO.cobra
C.update(p,b.eta)
local saved=love.math.random
love.math.random=function(lo,hi) if lo then return lo end return 0.099 end
vc.vc.mode='patrol'
b.target=nil
b.x,b.y,b.heading,b.scan=800,1900,0,0
local damage=HELI.damage
C.update(p,0.01)
assert(b.run and b.run.friend and b.run.x==a.x and alerts==1)
assert(#b.sparks>0 and vc.rotation and damage==HELI.damage)
C.mark(a.x+299,a.y)
C.update(p,0.01)
assert(not b.run and n==shots+rockets)
b.breakTime=nil
advance(100)
assert(not b.mistake and b.run and not b.run.friend)
love.math.random=saved
C.reset()
return 'PASS - Cobra: ETA, cooldown, pause, patrol, smoke, diversion, warning, ground fire, exit, '..shots..' gun rounds, '..rockets..' Steam rockets'
]=],'@cobra'))()
