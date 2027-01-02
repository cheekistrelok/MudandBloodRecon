-- Exercise the packaged mod through the dispatched right mouse button.
love={run=function()return function()end end,math={random=math.random},graphics={},
  audio={stop=function()end},timer={getTime=os.clock},mouse={getPosition=function()return 640,360 end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[

local RB=squad.RIB
local prof={reconRoster={}}
local saved={profile=prof,refs={}}
player=prof
R.mission={bestPhoto=5,defused=10,nightKills=25}
saved.aborted=true
assert(#RB.finish(saved,false,0)==0)
saved.aborted=false
R.mission={}
R.tracks={}
R.enemyTracks={{x=100,y=50}}
RB.finish(saved,false,1)
assert(not RB.has(prof,14) and not RB.has(prof,7) and not RB.has(prof,16) and not RB.has(prof,17))
assert(not squad.addItem({},'sandals'))
love.math.random=function(lo,hi)
 if hi==199 then return 0 elseif hi==99 then return 99 else return .9 end
end
local a={speed=1,reconBarKit={},weapon={bulk=5},health=100}
local function step(x)
 a.x,a.y,a.reconNoiseT=x,50,0
 squad.VC.allyStep(prof,1,{a})
end
step(20)
a.reconCarriedBy={}
step(-9000)
a.reconCarriedBy=nil
step(100)
assert(#R.tracks==0)
step(200)
assert(#R.tracks==1)
RB.finish(saved,true,1)
assert(not RB.has(prof,14) and saved.tracksLeft==1)
R.tracks[1].gone=true
local earned=RB.finish(saved,true,1)
assert(earned[1]==14 and saved.tracksLeft==0)
local serialize=assert(loadfile('../../../mnb/includes/ser.lua'))()
player=assert(loadstring(serialize(squad.SAVE.gather(prof))))()
assert(RB.has(player,14))
local d={}
assert(squad.addItem(d,'sandals'))
squad.PHOTO.equip(a,d)
assert(a.speed==1.15 and squad.PHOTO.wears(a,'sandals'))
step(300)
assert(#R.tracks==1)
-- A profile from before ribbons: previous wins alone are not evidence of a clean patrol.
local old={reconCareer={wins=8,patrols=12},reconRoster={}}
player=assert(loadstring(serialize(old)))()
assert(not RB.has(player,14))
local legacy={profile=player,refs={{field={health=100,maxHealth=100,dead=0,reconExtracted=true}}}}
R.tracks={}
RB.finish(legacy,true,10)
player=assert(loadstring(serialize(squad.SAVE.gather(player))))()
assert(RB.has(player,14) and squad.addItem({},'sandals'))
return 'PASS - Path Finders, old profile, save reload, sandals speed and footprint prevention'
]=],'@patrol_rewards'))()
