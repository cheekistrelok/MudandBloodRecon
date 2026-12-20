-- Run from recon-dev against the unpacked 1.0 game. All writes stay in memory.
package.path='../../../mnb/?.lua;'..package.path
local files={}
love={run=function()return function()end end,math={random=math.random},timer={getTime=os.clock},
 graphics={},mouse={getPosition=function()return 0,0 end},filesystem={
 getInfo=function(n)return files[n] and {} end,
 read=function(n)return files[n] end,
 write=function(n,s) files[n]=s return true end,
 remove=function(n) files[n]=nil return true end}}
ProfileStore=require('includes/profileStore')
local slot='saveMNB3.lua'
player={rank=1,dayz=1,gainz=1,deployedTroops={},deployedVehicles={},particles={},forest={},reconIntel=57}
function love.quit() if not ProfileStore.save(slot,player) then return true end end
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
local files,slot=...
love.run()
squad.SAVE.bound=player
assert(not love.quit(),'native quit was cancelled')
assert(files[slot] and not files[slot..'.pending'])
local clean=assert(loadstring(files[slot]))()
assert(clean.saveRevision==1 and clean.reconIntel==nil and player.reconIntel==57)
assert(assert(loadstring(files['reconSave.lua']))().reconIntel==57)
session={profile=player}
player={gameType=2}
assert(ProfileStore.save('saveMNB2.lua',player) and not files['saveMNB2.lua'])
player=session.profile session=nil
player.reconIntel=90
assert(not love.quit())
assert(files[slot..'.bak'] and not files[slot..'.pending'])
assert(assert(loadstring(files[slot]))().saveRevision==2)
assert(assert(loadstring(files['reconSave.lua']))().reconIntel==90)
return 'PASS - verified native save, backup, quit, Recon separation and temporary mission'
]=],'@save'))(files,slot)
