love={run=function()end,math={random=math.random},timer={getTime=os.clock},graphics={},audio={stop=function()end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
local p={screenx=4500,screeny=3500,explosions={}}
player=p
local function blast(x,y) return {x=x,y=y,currentFrame=1,tag='flakExplosion',size=1} end
local function step(dt) PERF.purgeExplosions(p,dt or 1/60) end
local cx,cy=5140,3860
for i=1,10000 do p.explosions[i]=blast(cx+1000+i%5000,cy) end
local keep=blast(cx+999,cy)
p.explosions[501]=keep
p.explosions[502]=blast(cx,cy)
p.explosions[502].tag='delete'
PERF.nearFor=p.explosions[20]
step()
assert(#p.explosions==1 and p.explosions[1]==keep and PERF.nearFor==nil)
pause=1 step(1) assert(#p.explosions==1)
pause=0
for i=1,13 do step() end
assert(#p.explosions==0)
local img={getWidth=function()return 80 end,getHeight=function()return 80 end}
explosion_1,explosion_2,explosion_3,explosion_4=img,img,img,img
love.math.colorFromBytes=function(...) return ... end
love.graphics.draw=function() end
love.graphics.setColor=function() end
function distanceCheck(x,y,u,v) return math.sqrt((x-u)^2+(y-v)^2) end
for _,name in ipairs({'drawFiles','drawFiles_1'}) do
 local file=assert(io.open('../../../mnb/includes/'..name..'.lua','rb'))
 local s=file:read('*a') file:close()
 local i=assert(s:find('if%(#player.explosions > 0%)'))
 local j=assert(s:find('%-%- fire',i))
 local render=assert(loadstring(s:sub(i,j-1)))
 for n=1,250 do p.explosions[n]=blast(cx,cy) end
 for k=1,12 do
   step(0.12)
   assert(#p.explosions==250 and p.explosions[1].currentFrame==1+(k-1)*0.5)
   render()
 end
 step()
 assert(#p.explosions==0)
end
return 'PASS - 10k mixed entries, skipped draws, pause, both native explosion draw loops'
]=],'@explosions'))()
