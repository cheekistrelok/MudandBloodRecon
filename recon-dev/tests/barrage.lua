-- Run from recon-dev with LuaJIT. Exercise smoke emission and pre-draw asset discovery.
dofile('src/core/performance.lua')
for _,fps in ipairs({30,60,144}) do
  session={}
  local accepted=0
  for frame=1,10*fps do
    PERF.refillSmoke(1/fps)
    for i=1,100 do
      if QM_ReconTrail('smokeDrip') then accepted=accepted+1 end
    end
    assert(QM_ReconTrail('waterDrips') and QM_ReconTrail('wpDrip'))
  end
  assert(accepted>=2439 and accepted<=2448)
end
session=nil
for i=1,200 do assert(QM_ReconTrail('smokeDrip')) end

love={run=function()return function()end end,graphics={},timer={getTime=os.clock},mouse={},draw=function()end}
player={gameState=0,deployedTroops={}}
local active=true
ReconDebug={profile=function() if not active then return player end end}
local f=assert(io.open('../../CheekisDebugMenuQM_v1.7.5/repository/cheekis_debug_menu.lua'))
local src=f:read('*a')
f:close()
local n=0
probed=function() n=n+1 end
src=src:gsub('local function discover%(%)','local function discover() probed() do return end')
assert(loadstring(src))()
love.run()
for i=1,120 do
  player.deco={{name='reconBake_1_2',x=10,y=10,reconJungle=true}}
  love.draw()
end
assert(n==0)
love.keypressed('f7')
love.draw()
assert(n==0) -- transient Recon mission, even with F7 open
love.keypressed('f7')
active=false
player.deco={{name='missingSprite',x=10,y=10}}
love.draw()
assert(n==0) -- normal save, F7 closed
love.keypressed('f7')
love.draw()
love.draw()
assert(n==1)
love.keypressed('escape')
player.deco={{name='anotherMissingSprite',x=10,y=10}}
love.draw()
assert(n==1)
return 'PASS - bounded smoke at 30/60/144 FPS, F7 auto-discovery only while open outside Recon'
