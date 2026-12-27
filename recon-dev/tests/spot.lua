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
assert(not S.jobs[a] and not objs[1].searched)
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
-- Two searches, independent movement cancellation and credit.
a.reconExtracted=nil
a.x,a.y=10,0
local b={x=32,y=0,health=100,faction='allied',playerControlled=1,reconSkills={Spot=5}}
p.deployedTroops={a,b}
squad.VC.mouseWorld=function(_,x,y) return x,y end
local function target(x)
  local o=S.register({x=x,y=0},{searchable=true,clickR=4,intel=5,onSearch=function() R.topNote('Found '..x) end})
  S.reveal(o,a)
  return o
end
local one,two=target(10),target(18)
assert(S.click(p,10,0) and S.jobs[a].o==one)
assert(not S.search(one,b) and not S.search(two,a))
assert(S.click(p,18,0) and S.jobs[b].o==two)
a.x=20
S.update(p,1)
assert(not S.jobs[a] and S.jobs[b].elapsed==1)
S.update(p,2.6)
assert(two.searched and not one.searched and b.reconFinds.intelRecovered==5)
local three=target(36)
assert(S.search(one,a) and S.search(three,b))
S.update(p,3.6)
assert(not next(S.jobs) and not next(S.byObject) and S.totals.intelRecovered==15)
assert(R.note.text:find('Found 10') and R.note.text:find('Found 36'))
local four=target(45)
assert(S.search(four,a))
S.remove(four)
assert(not S.jobs[a] and not S.byObject[four])
-- Occupants can exchange fire, but a hut still blocks the far side.
JUNGLE.active,JUNGLE.grid=true,{}
local hut={x=500,y=100,r=55,r2=55^2,kind='hut'}
JUNGLE.jinsert(JUNGLE.grid,JUNGLE.CELL,hut,55)
assert(not JUNGLE.blocks(0,100,500,100) and not JUNGLE.blocks(500,100,0,100))
assert(JUNGLE.blocks(0,100,750,100))
hut.kind='wall'
assert(JUNGLE.blocks(0,100,500,100))
-- Even inside automatic range, only one of three sapper checks succeeds.
local dc={x=100,y=0,tag='reconDacCong',reconUnit='daccong',faction='axis',health=50}
p.deployedTroops={a,dc}
for dice=3,1,-1 do
  love.math.random=function() return dice end
  a.reconScanTimer,a.reconDiscoveryTimer=0,100
  S.update(p,1)
  assert((dc.flagged==15)==(dice==1))
end
return 'Spot tests passed'
