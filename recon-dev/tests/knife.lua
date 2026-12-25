-- Exercise the packaged mod through the dispatched right mouse button.
love={run=function()return function()end end,math={random=math.random},graphics={newFont=function() -- clicks measure the radio's text
    return {setFilter=function() end,getWidth=function(_,t) return #tostring(t)*8 end,getHeight=function() return 12 end} end},
  audio={stop=function()end},timer={getTime=os.clock},mouse={getPosition=function()return 640,360 end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
local forwarded,deaths=0,0
local function fallback() forwarded=forwarded+1 end
love.handlers={mousepressed=fallback,mousereleased=fallback}
death=function(t) assert(t.reconSilent and t.health<0) deaths=deaths+1 t.dead=1 end
local blocked=false
los=function()return not blocked end
cqc=function(s) return s.hthDamage end
local attacks=0
infantryVsInfantry=function() attacks=attacks+1 end
convertedId=function(id) if id==2 then return 2 end return -1 end
love.run()
local a={id=1,x=640,y=360,targetPointer=2,selected=true,reconSkills={},reconKnife=true,
  faction='allied',playerControlled=1,health=100,dead=0}
local t={id=2,x=710,y=360,tag=squad.VC.TAG,health=100,vc={mode='guard'},
  rotation=-math.pi/2,dead=0,flagged=15,faction='axis'}
player={gameState=0,deployedTroops={a,t},screenx=0,screeny=0}
session={started=true,refs={{field=a}}}
pause=0
RADIO.reset()
R.tension=0
local K=squad.KNIFE
local function click()
  love.handlers.mousepressed(400,500,2)
  love.handlers.mousereleased(400,500,2)
end
local message
font=function()return {} end
outlinedText=function(g,text) message=text end
local function hint()
  message=nil
  K.hud({setFont=function()end},player)
  return message
end
local function miss()
  assert(not hint())
  click()
  assert(t.health==100 and deaths==0)
end
assert(not squad.VC.inCone(t,a.x,a.y))
assert(hint():find('Right%-click'))
a.selected=false
assert(hint():find('Select Ranger'))
click()
assert(deaths==0)
a.selected=1
a.pinned=1 miss() a.pinned=0
a.health=14 miss() a.health=100
a.reconAboard=true miss() a.reconAboard=nil
a.reconKnife=false miss() a.reconKnife=true
a.hthDamage=10
R.tension=1 miss()
assert(cqc(a,t)==20 and a.hthDamage==10)
R.tension=0
pause=1 miss() pause=0
RADIO.open=true miss() RADIO.open=false
blocked=true miss() blocked=false
t.vc.mode='fight' miss() t.vc.mode='patrol'
t.rotation=math.pi/2 miss()
t.rotation=0 miss()
t.rotation=-math.pi/2
t.x=721 miss()
t.x=720 assert(hint())
t.flagged=0 assert(not hint()) t.flagged=15
t.x=665
assert(squad.VC.inCone(t,a.x,a.y))
infantryVsInfantry(a)
assert(attacks==0 and hint())
-- At every zoom level and heading, a target at 70 px is eligible.
for _,z in ipairs({0.5,1,2}) do
  ZOOM.z=z
  for i=0,7 do
    local r=i*math.pi/4
    t.x,t.y,t.rotation=a.x+70*math.cos(r),a.y+70*math.sin(r),r-math.pi/2
    assert(hint())
  end
end
t.x,t.y,t.rotation=710,360,-math.pi/2
for _,u in ipairs(squad.VC.units) do
  t.tag=u.tag
  assert(K.victimFor(player,a)==t)
end
local witness={id=3,x=780,y=360,tag=t.tag,health=60,dead=0,flagged=15,
  rotation=math.pi/2,vc={mode='guard',morale=100}}
player.deployedTroops[3]=witness
a.kills,a.xp=7,23
session.refs[1].ref={kills=7,xp=23}
session.profile={}
REPORT.begin(session.refs)
squad.SPOT.reset()
squad.STRUCT.bodies={}
local before=forwarded
click()
assert(forwarded==before and deaths==1 and t.dead==1)
assert(a.kills==8 and a.xp==28 and a.hthKills==1 and a.targetx==a.x and a.targety==a.y and R.tension==0)
click()
assert(forwarded==before+2 and deaths==1 and a.kills==8 and a.xp==28)
local report=REPORT.build(player,session,0)
assert(report.soldiers[1].stats.kills==1)
local roster=session.refs[1].ref
squad.writeBack(a,roster)
assert(roster.kills==8 and roster.xp==28)
squad.VC.died(player,t)
assert(R.mission.vcKills==1 and #squad.STRUCT.bodies==1)
assert(witness.vc.mode=='noise' and witness.vc.morale==70 and R.tension==0)
return 'PASS - knife reach, eligibility, HUD, all VC tags, zoom, right-click, kill credit and fallback'
]=],'@knife'))()
