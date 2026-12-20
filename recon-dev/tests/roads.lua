-- Append to Recon/recon.lua in a LuaJIT harness with love.math loaded.
local total,cross,multi,skew=0,0,0,0
for seed=1,1000 do
 love.math.setRandomSeed(seed)
 planRivers()
 R.roads.plan()
 local road=R.road
 if road then
  total=total+1
  if #road.bridges>1 then multi=multi+1 end
  local pts=road.pts
  assert(pts[1][road.axis]<0 and pts[#pts][road.axis]>R.mapW)
  local last
  for i,p in ipairs(pts) do
   assert(p[3-road.axis]>0 and p[3-road.axis]<R.mapW)
   local a=R.pathRotation(pts,i)
   if last then assert(math.abs((a-last+math.pi)%(2*math.pi)-math.pi)<.08) end
   last=a
  end
  local n=0
  for _,river in ipairs(R.rivers) do
   for i=2,#pts do
    local a,b=pts[i-1],pts[i]
    local dx,dy=b[1]-a[1],b[2]-a[2]
    for j=2,#river.pts do
     local c,d=river.pts[j-1],river.pts[j]
     local rx,ry=d[1]-c[1],d[2]-c[2]
     local function side(p,q,s,t) return (p[1]-q[1])*t-(p[2]-q[2])*s end
     if side(c,a,dx,dy)*side(d,a,dx,dy)<0 and side(a,c,rx,ry)*side(b,c,rx,ry)<0 then
       n=n+1
       assert(math.abs(dx*rx+dy*ry)/math.sqrt((dx*dx+dy*dy)*(rx*rx+ry*ry))<math.sin(math.rad(20)))
     end
    end
   end
  end
  assert(n==#road.bridges)
  for _,b in ipairs(road.bridges) do
   cross=cross+1
   assert(#b.deck==5)
   for i,tile in ipairs(b.deck) do
     assert(R.roads.waterRadius(tile.x,tile.y,60)==0)
     if i>1 then
       local prev=b.deck[i-1]
       assert((prev.x-tile.x)^2+(prev.y-tile.y)^2<=(22.01*b.scale)^2)
       assert(math.abs(prev.angle-tile.angle)<.042)
     end
   end
   assert(math.abs(b.deck[3].x-b.x)+math.abs(b.deck[3].y-b.y)<.001)
   assert(b.sine>=math.cos(math.rad(20)))
   assert(R.roads.waterRadius(b.x,b.y,45)==0)
   skew=math.max(skew,math.deg(math.acos(math.min(1,b.sine))))
  end
 end
end
return table.concat({total,cross,multi,skew},', ')