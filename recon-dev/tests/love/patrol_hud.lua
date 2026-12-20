-- Standalone L?VE test with an initialized graphics context, cwd recon-dev.
love.run=function()return function()end end
love.mouse={getPosition=function()return 640,360 end,isDown=function()return false end}
love.audio={stop=function()end}

local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
local a={x=1800,y=1900,name='Allen',playerControlled=1,health=100,dead=0,reconRadio=1,faction='allied',reconSkills={}}
local p={deployedTroops={a}}
player=p
session={profile={},refs={{field=a,ref={name='Allen'}}},globals={},started=true}
squad.SPOT.reset()
R.mission={time=0,quiet=0,coverN=31,vcKills=1,squadSpotted=false}
R.objective={kind='recon',goal=30}
squad.OPS.main=R.objective
R.signalMod=100
CLOCK.start(23)
RADIO.reset() RADIO.mode=2

local g=love.graphics
p.gameState=0 p.screenx,p.screeny=1160,1540 p.masterScreenx,p.masterScreeny=1160,1540
a.selected=true a.reconBarKit={radio=1,knife=1} a.reconMagsLeft=3 a.maxHealth=100
local canvas=g.newCanvas(1280,720)
function drawState0() g.translate(-1160,-1540) g.setScissor(0,0,1,1) end
function love.draw() drawState0() end
function pause_optionButton()error('native pause')end
love.handlers={keypressed=function(...) return love.keypressed(...) end}
love.run()
-- Simulate a later wrapper bypassing the outer callbacks.
love.draw=function() drawState0() end
love.keypressed=function()error('unexpected forwarding')end
local function frame()
 g.push('all') g.setCanvas(canvas) g.clear(0,0,0,0)
 love.draw()
 g.pop()
 local data=canvas:newImageData()
 local visible=0
 for x=0,1279,4 do for y=0,719,4 do local _,_,_,alpha=data:getPixel(x,y) if alpha>0 then visible=visible+1 end end end
 return visible
end
local base=frame()
print('base',base)
assert(base>200 and not session.kitError and not session.roeError)
love.handlers.keypressed('m') assert(R.mapOpen) love.handlers.keypressed('m','m',true) assert(R.mapOpen)
local map=frame() print('map',map) assert(map>base+5000)
love.handlers.keypressed('m') love.handlers.keypressed('r') assert(RADIO.open)
local radio=frame() print('radio',radio) assert(radio>base and RADIO.open)
love.handlers.keypressed('r') pause_optionButton()
assert(session.confirmLeave and frame()>50000)
love.handlers.keypressed('escape') assert(not session.confirmLeave)
pause_optionButton()
love.mousepressed(702,432,1) love.mousereleased(702,432,1)
assert(pendingLeave and session.aborted)
return 'HUD OK'
]=],'@hud'))()
