love={run=function() return function() end end,math={random=math.random},timer={getTime=os.clock},
  mouse={getPosition=function()return 640,360 end},graphics={newFont=function() -- clicks measure the radio's text
    return {setFilter=function() end,getWidth=function(_,t) return #tostring(t)*8 end,getHeight=function() return 12 end} end},audio={stop=function()end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
local function ranger(x,y)
  return {x=x,y=y,playerControlled=1,health=100,dead=0,faction='allied',reconSkills={}}
end
local a,b,c,d,ai=ranger(1500,1500),ranger(2100,1500),ranger(2100,1800),ranger(3400,1700),ranger(3401,1700)
ai.playerControlled=0
local p={gameState=0,masterScreenx=860,masterScreeny=1140,deployedTroops={a,b,c,d,ai}}
player=p
local prof={}
session={started=true,profile=prof}
R.mapW,R.mapH=4000,4000
local function unexpected() error('order leaked into native input') end
love.handlers={wheelmoved=unexpected,keypressed=unexpected,mousepressed=unexpected,mousereleased=unexpected}
love.run()
local function click(x,y,button)
  love.handlers.mousepressed(x,y,button or 1)
  love.handlers.mousereleased(x,y,button or 1)
end
local O=squad.Orders
local ref={}
assert(squad.addItem(ref,'c4') and squad.kitBulk(ref)==4)
squad.equip(a,ref)
assert(a.reconC4==2)
local key=love.handlers.keypressed
key('5','5',false)
assert(session.scatter)
key('6','6',true)
assert(session.scatter and not session.formation)
click(640,360,2)
assert(not session.scatter and not a.selected)
ZOOM.z=.5
key('kp5','kp5',false)
for _,s in ipairs(p.deployedTroops) do s.selected=false end
click(940,410)
for _,s in ipairs({a,b,c,d}) do
  assert(math.abs(s.targetx-2100)<=100 and math.abs(s.targety-1600)<=100)
  assert(not s.selected and s.targetPointer==0 and s.temporaryStop==0)
end
assert(not ai.targetx and not session.scatter)
local dx,dy=d.targetx,d.targety
key('percent','5',false)
assert(a.selected and b.selected and c.selected and d.selected and not ai.selected and not session.formation)
key('6','6',false)
assert(not session.scatter and session.formation and not d.selected and not ai.selected)
ZOOM.z=0.5
click(940,410)
assert(a.targetx==1700 and a.targety==1500 and b.targetx==2300 and c.targety==1800)
assert(not session.formation and d.targetx==dx and d.targety==dy and not ai.targetx)
key('kp6','kp6',false)
b.reconAboard=true
click(640,360)
assert(not session.formation and a.targetx==1700 and not a.selected)
b.reconAboard=nil
love.keypressed('6')
click(640,360,2)
assert(not session.formation and not b.selected)
b.reconExtracted=true
love.keypressed('6')
assert(not session.formation)
b.reconExtracted=nil
love.keypressed('6')
p.masterScreenx=0
click(320,360)
assert(a.targetx==0 and b.targetx==600 and c.targetx==600)
p.masterScreenx=860
a.selected=true
love.keypressed('x')
assert(session.c4Aim==a)
click(680,360)
assert(session.c4Aim and not session.planting)
click(670,360)
assert(session.planting[a].duration==10)
O.update(5)
a.x=1400
O.update(5)
assert(not session.planting[a] and a.reconC4==2)
a.x=1500
a.reconSkills.Demo=5
session.c4Box={x=600,y=660,size=44}
click(620,680)
click(640,360)
pause=1
O.update(30)
assert(session.planting[a].elapsed==0)
pause=0
O.update(5)
assert(a.reconC4==1 and session.charges[1].fuse==30)
love.keypressed('x')
click(650,360)
a.health=25
O.update(5)
assert(not session.planting[a] and a.reconC4==1)
a.health=100
love.keypressed('x')
click(650,360)
O.update(5)
assert(a.reconC4==0 and #session.charges==2)
-- Both panels can stay open while targeting exposed terrain.
RADIO.reset()
a.reconRadio=1
key('m','m',false)
key('r','r',false)
assert(R.mapOpen and RADIO.open)
local z=ZOOM.target
love.handlers.wheelmoved(0,1)
assert(ZOOM.target>z)
key('6','6',false)
local previous=a.targetx
click(MAP.gx+240,MAP.gy+240)
assert(session.formation and a.targetx==previous)
click(RADIO.X+1,RADIO.Y+1)
assert(session.formation and a.targetx==previous)
click(640,360)
assert(not session.formation and a.targetx~=previous and b.targetx-a.targetx==600)
key('5','5',false)
click(640,360)
assert(not session.scatter and math.abs(a.targetx-(p.masterScreenx+640))<=100)
a.selected=true
a.reconFilm=2
key('p','p',false)
squad.PHOTO.update(p,.1)
assert(session.camera)
key('p','p',false)
a.reconMed={dressing=1,iv=1,morphine=1,firstaid=1}
for k,id in pairs(squad.MED.KEYS) do
  key(k,k,false)
  assert(squad.MED.armed.item==id)
  squad.MED.cancel()
end
a.frags,a.smoke,a.reconMines=1,1,1
p.screenx,p.screeny=a.x-640,a.y-360
key('g','g',false)
assert(a.grenadeType==1 and a.fragx==a.x and a.fragy==a.y)
key('c','c',false)
assert(a.grenadeType==2)
key('b','b',false)
assert(#p.mineField==1 and a.reconMines==0)
a.reconC4=1
key('x','x',false)
assert(session.c4Aim==a)
click(640,360,2)
assert(not session.c4Aim and R.mapOpen and RADIO.open)
key('m','m',false)
key('r','r',false)
assert(not R.mapOpen and not RADIO.open)
local hits={}
createExplosion=function(tag,x,y)
  assert(tag=='tntExplosion' and y==1500)
  hits[#hits+1]=x
end
a.dead=1
O.update(19.9)
assert(#hits==0)
O.update(0.11)
assert(#hits==1 and hits[1]==1500)
O.update(0.31)
assert(#hits==2 and hits[2]==1520 and #session.charges==0)
return 'PASS - kit, C4 placement, cancellation, fuse, chain, zoom and both group orders'
]=],'@orders'))()
