love={run=function()return function()end end,math={random=math.random},timer={getTime=os.clock},graphics={},audio={stop=function()end}}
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
assert(#RB.list==13 and #squad.ITEMS==16)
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
love.filesystem={}
love.run()
session.cameraBox={x=690,y=660,size=44}
p.gameState=0
love.mousepressed(700,680,1)
love.mousereleased(700,680,1)
assert(session.camera and a.reconFilm==10)
love.mousepressed(640,360,1)
love.mousereleased(640,360,1)
assert(a.reconFilm==9 and R.mission.bestPhoto==3)
love.keypressed('p')
assert(not session.camera)
love.keypressed('p')
assert(session.camera)
for _,scale in ipairs({.25,.5,1,1.5,2}) do
 ZOOM.z=scale
 local x,y,l,t,w,h=Photo.frame(p,0,720)
 assert(l>=0 and t>=0 and t+h<=720 and w==300*scale and h==200*scale)
 local tx,ty=squad.VC.mouseWorld(p,l+w/2,t+h/2)
 assert(tx==x and ty==y)
end
love.mousepressed(640,360,2)
assert(not session.camera)
return 'PASS - equipment icon, P, click, stow, zoom and clamped frame'
]=],'@viewfinder'))()
