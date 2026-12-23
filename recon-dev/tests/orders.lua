love={run=function() return function() end end,math={random=math.random},timer={getTime=os.clock},
  mouse={getPosition=function()return 640,360 end},graphics={},audio={stop=function()end}}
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
love.run()
local function click(x,y,button)
  love.mousepressed(x,y,button or 1)
  love.mousereleased(x,y,button or 1)
end
local O=squad.Orders
local ref={}
assert(squad.addItem(ref,'c4') and squad.kitBulk(ref)==4)
squad.equip(a,ref)
assert(a.reconC4==2)
love.keypressed('5')
assert(a.selected and b.selected and c.selected and d.selected and not ai.selected and not session.formation)
love.keypressed('6')
assert(session.formation and not d.selected and not ai.selected)
ZOOM.z=0.5
click(940,410)
assert(a.targetx==1700 and a.targety==1500 and b.targetx==2300 and c.targety==1800)
assert(not session.formation and not d.targetx and not ai.targetx)
love.keypressed('6')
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
