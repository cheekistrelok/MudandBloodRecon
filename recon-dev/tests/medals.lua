love={run=function()end,math={random=math.random},timer={getTime=os.clock},graphics={},audio={stop=function()end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
local A=squad.MEDALS
local prof={reconRoster={},reconStreak=1}
local saved={profile=prof,refs={}}
for i=1,4 do
 local d={name='Ranger '..i,health=100,dead=0,skill=30}
 prof.reconRoster[i]=d
 saved.refs[i]={ref=d,field={health=i==1 and 24 or 0,dead=i==1 and 0 or 1,reconSaves=1,reconExtracted=true}}
end
local d=prof.reconRoster[1]
player=prof
local before=love.math.random
love.math.random=function(a,b) return 0 end
squad.SAVE.save=function() return true end
R.mission={enemyShots=1,assets=1,time=1,quiet=1,coverN=0}
local r=REPORT.build({deployedTroops={}},saved,{objective={kills=1,card=true},total=5})
assert(table.concat(r.offers,',')=='1,16,17,10,8,2,5,4,6,3')
local full={profile=prof,refs={}}
for i=1,4 do
 full.refs[i]={ref=prof.reconRoster[i],field={health=24,dead=0,reconSaves=1,reconExtracted=true}}
end
local many=REPORT.build({deployedTroops={}},full,{objective={kills=1},total=5})
assert(table.concat(many.offers,',')=='1,16,17,10,8,8,8,8,2,5,4,6')
REPORT.cur=r
assert(not REPORT.finish() and r.confirmSkip)
for n=10,1,-1 do
 REPORT.click(305-20*n,678)
 assert(r.pick==1)
 REPORT.click(370,120)
 assert(#r.offers==n)
 REPORT.click(150,120)
 assert(#r.offers==n-1 and not r.pick)
end
assert(REPORT.finish()=='card')
assert(#d.reconMedals==10 and d.skill==38 and A.combat(d)==8)
A.roll(r,R.mission,saved)
assert(#r.offers==0)
local serialize=assert(loadfile('../../../mnb/includes/ser.lua'))()
local copy=assert(loadstring(serialize(squad.SAVE.gather(prof))))()
local a={save=1,maxSave=1,x=0,y=0,actionTimer=1,stateTimer=1,state='aim'}
squad.copyOnto(a,copy.reconRoster[1])
assert(a.save==3 and a.maxSave==3 and a.skill==38)
local refs={{field=a},{field={reconMedals={5,6},health=25}}}
A.timers(refs,1)
assert(a.actionTimer==.85 and a.stateTimer==.85)
local xp=REPORT.xpFor({},{assets=1,refs=refs,photo=1},true)
assert(xp.total==1920,xp.total)
love.math.random=before
d.health=40
squad.passDay(prof)
assert(d.health==46,d.health)
love.math.random=function(a,b) if b==100 then return 40 end return a or .5 end
a.reconMed={dressing=2}
local b={health=10,dead=0,x=1,y=1}
squad.MED.use({},a,b,'dressing')
assert(a.reconSaves==1)
a.reconMedals=nil b.reconStab=0
squad.MED.use({},a,b,'dressing')
assert(a.reconSaves==1)
d.reconMedals=nil
love.math.random=function(a,b) return b end
A.roll(r,R.mission,saved)
assert(#r.offers==1 and r.offers[1]==8)
r.soldiers[1].health=25
A.roll(r,R.mission,saved)
assert(#r.offers==0)
saved.aborted=true
love.math.random=function()return 0 end
A.roll(r,R.mission,saved)
assert(#r.offers==0)
local enemy={x=40,y=0,health=50,vc={mode='fight',morale=75,lastHealth=50,t=3,station={section={},x=40,y=0}}}
squad.VC.sightRange=function() return 120 end
squad.VC.inCone=function()return true end
squad.VC.sees=function()return true end
a.reconMedals={4}
love.math.random=function()return 9 end
squad.VC.brain({},enemy,{a},.1)
assert(enemy.vc.hiddenMedals[a] and not R.mission.squadSpotted)
love.math.random=function()return 10 end
squad.VC.brain({},enemy,{a},.1)
assert(not enemy.vc.hiddenMedals and R.mission.squadSpotted)
return 'PASS - 10 medals, assignment, eligibility, persistence, native saves, skill, healing, medical rolls, speed, stacked XP'
]=],'@medals'))()
