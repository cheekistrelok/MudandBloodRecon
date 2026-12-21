-- Run with LuaJIT from recon-dev. Use the actual debug menu callback chain.
love={run=function()return function()end end,math={random=math.random},timer={getTime=os.clock},
 mouse={getPosition=function()return 0,0 end},graphics={},audio={stop=function()end}}
local noop=function() end
for _,k in ipairs({'draw','update','mousepressed','mousereleased','wheelmoved','keypressed'}) do love[k]=noop end
for _,k in ipairs({'push','pop','origin','setScissor','newFont','print','getDimensions','setFont','setColor','printf'}) do love.graphics[k]=noop end
local function read(path)
 local f=assert(io.open(path,'rb'))
 local src=f:read('*a') f:close() return src
end
assert(loadstring(read('../../CheekisDebugMenuQM_v1.7.5/repository/cheekis_debug_menu.lua')))()
local src=read('../Recon/recon.lua')
return assert(loadstring(src..'\n'..[=[
local originalRun=oldRun
local debugUpdate
oldRun=function(...)
 local loop=originalRun(...)
 debugUpdate=love.update
 return loop
end
love.run()
player={gameState=1,deployedTroops={}}
menuPage=1
debugUpdate(0)
session={}
for i=1,10 do HITCH.outerInstall() debugUpdate(0) end
session=nil
deskReady=function()return true end
desk.screen='report'
local draws=0
REPORT.draw=function() draws=draws+1 end
love.draw()
assert(draws==1,'debug menu displaced the report renderer')
return 'PASS - patrol report reached exactly once with the debug menu enabled'
]=],'@exit'))()
