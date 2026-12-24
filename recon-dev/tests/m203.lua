love={run=function() return function() end end,math={random=math.random},timer={getTime=os.clock},
  mouse={getPosition=function()return 640,360 end},graphics={},audio={stop=function()end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[

local a={x=1000,y=1000,health=100,playerControlled=1,faction='allied',reconSkills={Demo=5},selected=true,
  weapon={tag='m16',ammo=20,bulk=3}}
player={deployedTroops={a},screenx=560,screeny=640,gameState=0}
session={started=true,profile={reconUnlocks={m203=true,extendedMags=true,suppressor=true}}}
R.mapW,R.mapH=4000,4000
love.handlers={keypressed=function()error('V leaked to native')end}
love.run()
local ref={}
assert(squad.addItem(ref,'he40') and squad.kitBulk(ref)==5)
squad.equip(a,ref)
assert(a.reconHE40==8)
local function fire(repeated) love.handlers.keypressed('v','v',repeated or false) end
fire()
assert(not session.heRounds and a.reconHE40==8)
a.weapon.tag=reconBuild(RECON_WEAPONS.base,{rounds=20,under='m203'})
a.reconPistolMode=true
fire()
a.reconPistolMode=nil
a.pinned=1
fire()
a.pinned=0
player.screenx=1500
fire()
player.screenx=560
fire(true)
assert(not session.heRounds and a.reconHE40==8)
local hits=0
createExplosion=function(tag,x,y)
  assert(tag=='rifleGrenadeExplosion' and x==1200 and y==1000)
  hits=hits+1
end
RADIO.open,R.mapOpen=true,true
fire()
assert(a.reconHE40==7 and a.weapon.ammo==20 and #session.heRounds==1)
local counts={}
squad.barCounts(a,counts)
assert(counts.he40==7)
pause=1 squad.Orders.update(2)
pause=0 squad.Orders.update(.05)
assert(hits==0 and session.heRounds[1].t==.05)
squad.Orders.update(.2)
assert(hits==1 and not session.heRounds)
a.weapon.tag=reconBuild(RECON_WEAPONS.base,{rounds=30,muzzle='supp',under='m203'})
ZOOM.z=.5
love.mouse.getPosition=function()return 590,360 end
player.masterScreenx=660
for i=1,9 do fire() end
assert(#session.heRounds==7 and a.reconHE40==0)
squad.Orders.update(.6)
squad.Orders.update(1)
counts={}
squad.barCounts(a,counts)
assert(not counts.he40 and hits==8 and not session.heRounds)
assert(squad.addItem(ref,'he40') and squad.kitBulk(ref)==10)
squad.equip(a,ref)
assert(a.reconHE40==16)
for i=1,#squad.ITEMS do
 local x,y,w,h=SQ.tileRect(i)
 assert(y+h<SQ.KIT_LABEL_Y)
end
return 'PASS - M203 loadouts, aim, pauses, travel, bursts, ammo and equipment layout'
]=],'@m203'))()
