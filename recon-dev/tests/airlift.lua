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
prof.reconCareer={rank=3}
local ch=RADIO.channels[2]
assert(#RADIO.opts(ch)==2)
prof.reconCareer.rank=4
assert(#RADIO.opts(ch)==3 and squad.MEMO.unlocksText(4):find('secondary LZ'))
R.mainLZ={x=4200,y=4200}
HELI.updateSound=function() end
love.mouse={getPosition=function() return 0,0 end}
love.filesystem={}
function smokeBlast(x,y) p.popped=true end
function throwSmoke(i) p.particles={{sprite='smokeGrenade',x=2000,y=2000}} end
function los2(shooter,t) return true end
function exploDamageCheck(t) t.health=0 end
function death(t) t.dead=1 end
function infantryVsInfantry(t) error('shot at passenger') end
function thirdPartyAI(t) error('left the perimeter') end
install()
local ally={reconRelief={x=20,y=30}}
thirdPartyAI(ally)
assert(ally.targetx==20 and ally.targety==30)
HELI.start(p,R.mainLZ)
a.id=125
local enemy={targetPointer=125}
infantryVsInfantry(enemy)
assert(enemy.targetPointer==0 and not los2(enemy,a))
exploDamageCheck(a,{}) death(a)
assert(a.health==100 and a.dead==0)
assert(a.reconAboard=='insert' and #squad.VC.alive(p)==0)
squad.TRAPS.trigger(p,{kind='punji'},a)
a.dead,a.health,a.onFire=1,0,1
HELI.protect()
assert(a.health==100 and a.dead==0 and not a.onFire)
HELI.dismount()
assert(not a.reconAboard and #squad.VC.alive(p)==1)
HELI.active=false
a.x,a.y=2000,2000
squad.OPS.main={kind='breach'}
RADIO.channel=2
RADIO.call(p,RADIO.opts(ch)[3])
assert(not RADIO.busy and RADIO.popup.answer:find('on foot'))
squad.OPS.main={kind='wire',site={x=4200,y=4200},sites={}}
assert(not RADIO.sitrep(p):find(sectorName(4200,4200)))
RADIO.call(p,RADIO.opts(ch)[3])
assert(RADIO.busy) RADIO.busy.ok=true RADIO.resolve(p)
local function awaitPickup()
 local eta=HELI.pending.t
 assert(eta>=10 and eta<=40 and HELI.pending.secondary and not HELI.active)
 assert(not HELI.request('extract') and not HELI.secondary(p))
 pause=1 HELI.update(p,.05) assert(HELI.pending.t==eta)
 pause=0
 for i=1,eta*20-1 do HELI.update(p,.05) end
 assert(not HELI.active)
 HELI.update(p,.05)
 assert(not HELI.pending)
end
assert(RADIO.popup.answer:find(tostring(HELI.pending.t)..' seconds'))
awaitPickup()
assert(HELI.active and HELI.phase=='orbit' and HELI.orbitLeft==120)
pause=1 HELI.update(p,.05) assert(HELI.orbitLeft==120)
pause=0
for i=1,2399 do HELI.update(p,.05) end
assert(HELI.phase=='orbit')
for i=1,2 do HELI.update(p,.05) end
assert(HELI.phase=='dustoff' and not a.reconAboard)
for i=1,1500 do HELI.update(p,.05) end
assert(not HELI.active)
assert(HELI.secondary(p)) awaitPickup()
throwSmoke(1)
assert(p.particles[1].reconMark==HELI.flight)
JUNGLE.lzClear=function(x,y) return x>=1000 end
squad.STRUCT.live={{x=3000,y=3000,r=150}}
HELI.markSmoke(p,500,500) assert(HELI.phase=='orbit')
HELI.markSmoke(p,3000,3000) assert(HELI.phase=='orbit')
smokeBlast(2000,2000) assert(p.popped)
assert(HELI.phase=='approach' and HELI.tx==2000 and R.mainLZ.x==4200)
local voice
RADIO.incoming=function(_,line)voice=line end
a.x,a.y=3000,3000
for i=1,1600 do HELI.update(p,.05) if HELI.phase=='wait' then break end end
assert(HELI.phase=='wait' and HELI.timer==45 and voice:find('45 seconds'),voice)
for i=1,880 do HELI.update(p,.05) end
assert(HELI.phase=='wait' and math.abs(HELI.timer-1)<.01)
a.x,a.y=2000,2000
for i=1,1600 do HELI.update(p,.05) if a.reconAboard then break end end
assert(a.reconAboard=='extract')
a.health=10 HELI.protect() assert(a.health==100)
for i=1,1600 do HELI.update(p,.05) end
assert(a.reconExtracted and not HELI.active)
return 'PASS - passenger protection, secondary LZ, timers, blocked markers, rank, SITREP, pickup'
]=],'@airlift'))()