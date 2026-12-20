-- Append to the compiled chunk in a disposable LuaJIT state.
local S = squad.SPOT
for _, key in ipairs(SKILLS) do
  local d = { xp=100, skill=30 }
  for i=1,5 do assert(raiseSkill(d,key)) end
  assert(not raiseSkill(d,key) and not squad.grantSkill(d,key) and pointsLeft(d)==6)
end
local old = {xp=100,skill=65,reconSkills={Combat=7,Spot=6}}
assert(pointsLeft(old)==1 and pointsLeft(old)==1 and old.skill==55)
local a={x=0,y=0,health=100,faction='allied',playerControlled=1,reconSkills={Spot=0}}
for i=0,5 do
  a.reconSkills.Spot=i
  assert(S.range(a,false)==1000+100*i and S.range(a,true)==500+100*i)
end
local t={x=1500,y=0,tag=squad.VC.TAG,faction='axis',health=100}
local p={deployedTroops={a,t}}
local n=0
local function draw() n=n+1 end
local function render()
  S.drawWorld()
  S.drawMap(love.graphics,function() return true end,function(x,y) return x,y end)
end
local objs={}
for i, kind in ipairs({'trench','civilian','village','track','objective'}) do
  objs[i]=S.register({x=20,y=0,kind=kind,spotted=true},{draw=draw,map=draw,searchable=true,intel=3})
  assert(not S.visible(objs[i]) and not S.search(objs[i],a))
end
render()
assert(n==0)
CLOCK.dark=function() return 0 end
love.math.random=function() return 1 end
squad.VC.sees=function() return false end
S.update(p,1)
assert(not t.flagged and not S.visible(objs[1]))
squad.VC.sees=function() return true end
S.update(p,7.5)
render()
assert(t.flagged==15 and a.reconSpots==1 and n==10)
assert(S.totals.positions==4 and S.totals.tracks==1)
t.flagged=0
S.update(p,1)
assert(t.flagged==15 and a.reconSpots==1)
local ext={flagged=15,faction='axis'}
p.deployedTroops[3]=ext
squad.trackSpots(p)
squad.trackSpots(p)
assert(S.totals.spots==2 and a.reconSpots==1)
assert(S.search(objs[1],a))
a.x=10
S.update(p,4)
assert(not S.job and not objs[1].searched)
assert(S.search(objs[1],a))
S.update(p,3.49)
assert(not objs[1].searched)
S.update(p,0.02)
assert(objs[1].searched and not S.search(objs[1],a))
local ref={}
squad.writeBack(a,ref)
local st=ref.reconStats
assert(st.spots==1 and st.positions==4 and st.tracks==1 and st.searches==1 and st.intelRecovered==3)
assert(squad.career({}).intelRecovered==0)
S.remove(objs[1])
assert(not S.visible(objs[1]))
local roster={name='Tester'}
local profile={reconRoster={roster},reconIntel=50}
session={profile=profile,refs={{field=a,ref=roster}},globals={},started=true}
player=p
a.reconExtracted=true
love.audio={stop=function() end}
squad.MEMO.afterMission=function() end
squad.passDay=function() end
leave()
assert(profile.reconCareer.spots==2 and profile.reconCareer.positions==4)
assert(profile.reconCareer.intelRecovered==3 and profile.reconIntel==55)
assert(REPORT.pending.soldiers[1].stats.searches==1 and REPORT.pending.intel==5)
assert(roster.reconStats.tracks==1 and roster.reconStats.spots==1)

assert(not S.visible(objs[2]) and S.totals.spots==0)
return 'Spot tests passed'
