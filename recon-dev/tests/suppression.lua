love={run=function()end,math={random=math.random},timer={getTime=os.clock},graphics={},audio={stop=function()end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[

local now=10
love.timer.getTime=function() return now end
local alerts,heard,under=0,0,0
squad.QRF.alert=function() alerts=alerts+1 end
squad.VC.noise=function(x,y,who,radius)
  assert(radius==320)
  heard=heard+1
end
squad.VC.underFire=function() under=under+1 end
R.qrf={heat=100}
local function shoot(tag,enemy,roll)
  R.tension,alerts,heard,under=0,0,0,0
  love.math.random=function()return roll end
  local s={weapon={tag=tag,ammo=32},faction=enemy and 'axis' or 'allied',playerControlled=1,vc=enemy and {} or nil}
  local p={deployedTroops={s}}
  squad.QRF.watchShots(p)
  s.weapon.ammo=31
  squad.QRF.watchShots(p)
  return s
end
for _,tag in ipairs({'vcMat49s','m16_30_supp_m203'}) do
  shoot(tag,false,5)
  assert(R.tension==0 and alerts==0 and heard==1 and under==0)
  shoot(tag,false,4)
  assert(R.tension==0 and alerts==1 and heard==1 and under==0)
  local enemy=shoot(tag,true,10)
  assert(R.tension==0 and enemy.reconFiredAt==now)
end
shoot('vcMat49',false,50)
assert(R.tension==squad.QRF.TENSION and alerts==1 and under==1)
shoot('vcMat49',true,50)
assert(R.tension==squad.QRF.TENSION)
return 'PASS - integral and attached suppressors, regular MAT-49, QRF and return fire'
]=],'@suppression'))()
