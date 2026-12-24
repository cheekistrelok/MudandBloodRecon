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
local Photo,RB=squad.PHOTO,squad.RIB
local c=squad.career(prof)
a.selected=true a.maxHealth=100 a.speed=1 a.reconExtracted=true
local oldRand=love.math.random
love.mouse={getPosition=function() return 640,360 end}
p.masterScreenx,p.masterScreeny=1160,1540
assert(#RB.list==13 and #squad.ITEMS==17)
for _,id in ipairs({8,9,10,12,15}) do assert(not RB.byID[id]) end
assert(not squad.addItem(ref,'lens'))
assert(squad.addItem(ref,'camera'))
a.reconBarKit={}
Photo.equip(a,ref)
assert(a.reconFilm==10)
local function enemy(x,hp,flag)
  p.deployedTroops[#p.deployedTroops+1]={x=x,y=1900,health=hp,flagged=flag,tag=squad.VC.TAG,faction='axis'}
end
enemy(1800,60,10) enemy(1949,60,10) enemy(1951,60,10) enemy(1790,0,10) enemy(1800,60,0)
squad.STRUCT.live={{kind='bunker',x=1810,y=1900,spotted=true},{kind='camp',x=1800,y=1900},{kind='relay',x=1810,y=1900,spotted=true,destroyed=true}}
assert(Photo.count(p,1800,1900)==3)
Photo.arm(p)
assert(session.camera)
love.math.random=function()return 0 end
Photo.update(p,.11) assert(session.camera.focus)
Photo.click(p,640,360,1)
assert(R.mission.bestPhoto==3 and a.reconFilm==9)
Photo.update(p,.11)
Photo.click(p,660,360,1)
assert(a.reconFilm==8 and R.mission.bestPhoto==4)
Photo.update(p,.11)
Photo.click(p,640,360,1)
assert(a.reconFilm==7 and R.mission.bestPhoto==4)
Photo.click(p,640,360,2) assert(not session.camera)
local before=REPORT.xpFor({},{kills=2,coverage=25},true)
local after=REPORT.xpFor({},{kills=2,coverage=25,photo=R.mission.bestPhoto},true)
assert(after.total==math.floor(before.total*1.4+.5))
R.tracks={{x=1,y=2}}
RB.finish(session,true,50)
assert(RB.has(prof,1) and RB.has(prof,6) and not RB.has(prof,7) and not RB.has(prof,14))
R.tracks={}
R.mission.bestPhoto=5 R.mission.nightKills=25 R.mission.defused=10
RB.finish(session,true,99)
assert(not RB.has(prof,18))
R.mission={}
RB.finish(session,true,10)
assert(RB.has(prof,18))
for i=4,100 do
 RB.finish(session,true,1)
 for _,r in ipairs(RB.list) do
  if r.wins then assert((not not RB.has(prof,r.id))==(i>=r.wins),r.name) end
 end
end
for _,r in ipairs(RB.list) do assert(RB.has(prof,r.id),r.name) end
assert(#RB.finish(session,true,99)==0)
ref.health,ref.maxHealth,ref.skill=82,100,40
RB.apply(prof,ref) RB.apply(prof,ref)
assert(ref.skill==46 and ref.maxHealth==105 and ref.health==87)
function createAlliedSoldier(d) d.skill=30 d.health=100 d.maxHealth=100 end
local recruit=squad.newSoldier(prof)
assert(recruit.skill==36 and recruit.health==105)
player=prof
for _,id in ipairs({'scope','eod','lens','sandals','beret'}) do assert(squad.addItem({},id)) end
player=p
Photo.equip(a,{reconKit={'lens','camera','scope','sandals'}})
assert(a.speed==1.15 and a.reconSilentOps)
R.noises={} squad.VC.noise(a.x,a.y,a) assert(#R.noises==0)
a.reconMoving=false
assert(squad.SPOT.range(a,true)==squad.SPOT.range(a,false))
a.reconMoving=true
assert(squad.SPOT.range(a,true)<squad.SPOT.range(a,false))
Photo.arm(p)
love.math.random=function()return 49 end
Photo.update(p,.11) assert(session.camera.focus)
Photo.click(p,640,360,2)
a.reconBarKit.eod=1
love.math.random=function()return 14 end
R.traps={{kind='pressure',spotted=true,x=1800,y=1900,bonus=0,victim=a}}
HELI.soundAt=function()end
assert(squad.TRAPS.click(p,640,360))
assert(R.mission.defused==1 and #R.traps==0)
love.math.random=oldRand
local serialize=assert(loadfile('../../../mnb/includes/ser.lua'))()
local copy=assert(loadstring(serialize(squad.SAVE.gather(prof))))()
assert(squad.RIB.has(copy,18) and squad.RIB.has(copy,7))
squad.RIB.apply(copy,copy.reconRoster[1])
assert(copy.reconRoster[1].skill==46 and copy.reconRoster[1].health==87)
return 'PASS - 13 ribbons, all reward kits, CBT/health, camera, best shot XP, night range, EOD'
]=],'@photo62'))()