--@export (none)
-- One monotone centreline, sampled at fixed intervals on its longer axis.
-- Use the same points for terrain exclusion, the paper map and the field.
local roads={step=64,edge=256,half=64}
R.roads=roads

local function traceRoad()
  local rand=love.math.random
  local vertical=rand()<.5
  local axis=vertical and 2 or 1
  local length=vertical and R.mapH or R.mapW
  local span=vertical and R.mapW or R.mapH
  local phase,phase2=rand()*6.283,rand()*6.283
  local mag=math.min(span*.045,300+rand()*280)
  local freq=(1.1+rand()*.5)*2*math.pi/length
  local margin=mag*1.45+400
  local a=margin+rand()*(span-2*margin)
  local b=clamp(a+(rand()-.5)*span*.55,margin,span-margin)
  local pts={}
  for i=0,math.ceil((length+2*roads.edge)/roads.step) do
    local s=i*roads.step-roads.edge
    local t=a+(b-a)*s/length+mag*(math.sin(phase+s*freq)+.24*math.sin(phase2+s*freq*2.2))
    if (s-length*.5)^2+(t-span*.5)^2 < (R.LZR+200)^2 then return end
    pts[i+1]=vertical and {t,s} or {s,t}
  end
  return {pts=pts,axis=axis,bridges={}}
end

-- Test only the road intervals spanned by each river segment. Reject
-- glancing passes, junctions and closely spaced double crossings.
local function bambooSections(pts,i,t,scale)
  local deck={}
  for n=1,5 do
    -- Walk the road by arc length from the actual segment intersection.
    local k,offset=i,(n-3)*22*scale
    local function length(j)
      local a,b=pts[j],pts[j+1]
      return math.sqrt((b[1]-a[1])^2+(b[2]-a[2])^2)
    end
    local d=t*length(k)+offset
    while d<0 do k=k-1 d=d+length(k) end
    while d>length(k) do d=d-length(k) k=k+1 end
    local u=d/length(k)
    local a,b=pts[k],pts[k+1]
    local angle=R.pathRotation(pts,k)
    local delta=(R.pathRotation(pts,k+1)-angle+math.pi)%(2*math.pi)-math.pi
    angle=angle+delta*u
    deck[n]={x=a[1]+u*(b[1]-a[1]),y=a[2]+u*(b[2]-a[2]),
      angle=angle,ux=-math.sin(angle),uy=math.cos(angle)}
  end
  return deck
end

local function roadCrossings(road)
  local pts,axis=road.pts,road.axis
  local bridges=road.bridges
  local function index(s) return math.floor((s+roads.edge)/roads.step)+1 end
  for _,rv in ipairs(R.rivers) do
    local first=#bridges+1
    for j=2,#rv.pts do
      local c,d=rv.pts[j-1],rv.pts[j]
      local rx,ry=d[1]-c[1],d[2]-c[2]
      local lo,hi=index(c[axis]),index(d[axis])
      for i=math.max(1,math.min(lo,hi)),math.min(#pts-1,math.max(lo,hi)) do
        local a,b=pts[i],pts[i+1]
        local dx,dy=b[1]-a[1],b[2]-a[2]
        local det=dx*ry-dy*rx
        if math.abs(det)>1e-6 then
          local qx,qy=c[1]-a[1],c[2]-a[2]
          local t=(qx*ry-qy*rx)/det
          local u=(qx*dy-qy*dx)/det
          if t>=0 and t<1 and u>=0 and u<1 then
            local x,y=a[1]+dx*t,a[2]+dy*t
            local len=math.sqrt(dx*dx+dy*dy)
            local sine=math.abs(det)/(len*math.sqrt(rx*rx+ry*ry))
            if sine<math.cos(math.rad(20)) or math.min(x,y,R.mapW-x,R.mapH-y)<320 then return false end
            for _,old in ipairs(bridges) do
              if (x-old.x)^2+(y-old.y)^2<520^2 then return false end
            end
            -- Follow the channel over the full length of the pipe. A
            -- single river slice may be turning just under the road.
            local upstream=rv.pts[math.max(1,j-3)]
            local downstream=rv.pts[math.min(#rv.pts,j+2)]
            local vx,vy=downstream[1]-upstream[1],downstream[2]-upstream[2]
            local norm=math.sqrt(vx*vx+vy*vy)
            if norm<1 then return false end
            local ux,uy=-vy/norm,vx/norm
            local alignment=(dx*ux+dy*uy)/len
            if math.abs(alignment)<math.cos(math.rad(20)) then return false end
            if alignment<0 then ux,uy=-ux,-uy end
            local scale=(2*rv.half+8)/(64*sine)
            bridges[#bridges+1]={x=x,y=y,ux=ux,uy=uy,deck=bambooSections(pts,i,t,scale),
              angle=math.atan2(-ux,uy),sine=sine,scale=scale,segment=j}
          end
        end
      end
    end
    -- A river that nearly touches the road must actually pass through
    -- the deck, not wander back alongside it on the next bend.
    for j,q in ipairs(rv.pts) do
      local i=index(q[axis])
      if i>=1 and i<#pts then
        local a,b=pts[i],pts[i+1]
        local t=(q[axis]-a[axis])/roads.step
        local dist=math.abs(q[3-axis]-a[3-axis]-t*(b[3-axis]-a[3-axis]))
        if dist<185 then
          local valid=false
          for k=first,#bridges do
            local bridge=bridges[k]
            local dx,dy=q[1]-bridge.x,q[2]-bridge.y
            if math.abs(j-bridge.segment)<=6 and dx*dx+dy*dy<285^2
              and math.abs(dx*bridge.ux+dy*bridge.uy)<100 then valid=true break end
          end
          if not valid then return false end
        end
      end
    end
  end
  return true
end

function roads.plan()
  R.road=nil
  if love.math.random()>=.5 then return end
  for attempt=1,48 do
    local route=traceRoad()
    if route and roadCrossings(route) then
      route.texels=R.riverTexels(route.pts)
      R.road=route
      return
    end
  end
end

local function roadTextures()
  if roads.tiles then return roads.tiles end
  local src=love.image.newImageData('sprites/dirtRoad.png')
  local width=src:getWidth()
  local tiles={}
  -- Contiguous sections of the source texture with feathered overlap.
  for v=1,12 do
    local start=40+(v-1)*80
    local data=love.image.newImageData(width,160)
    data:mapPixel(function(x,y)
      local r,g,b,a=src:getPixel(x,start+y)
      return r,g,b,a*math.min(1,y/66)
    end)
    local name='reconRoadSlice'..v
    _G[name]=love.graphics.newImage(data)
    tiles[v]=name
  end
  roads.tiles=tiles
  return tiles
end

function roads.place(field)
  if not R.road then return end
  local tiles=roadTextures()
  local function lay(name,x,y,angle,scale)
    field.deco[#field.deco+1]={name=name,x=x,y=y,rotation=angle,size=10*scale,
      imunity=1,radius=roads.half,cheeseID=love.math.random(1,2147483646),reconRoad=true}
  end
  for i,p in ipairs(R.road.pts) do
    lay(tiles[1+(i-1)%#tiles],p[1],p[2],R.pathRotation(R.road.pts,i),.8)
  end
  -- Flash bitmap 3304 contains the pipe alone. Its throat centre is
  -- offset from the transparent bitmap's centre. Keep it on the river.
  for _,b in ipairs(R.road.bridges) do
    local scale=b.scale
    local along=(reconCulvertPipe:getHeight()/2-37)*scale
    local across=(reconCulvertPipe:getWidth()/2-151)*scale
    lay('reconCulvertPipe',b.x+along*b.ux+across*b.uy,b.y+along*b.uy-across*b.ux,b.angle,scale)
    for n,tile in ipairs(b.deck) do
      lay('reconBamboo'..n,tile.x,tile.y,tile.angle,scale)
    end
  end
end

-- Limit each water circle to the nearest point of the actual deck.
function roads.waterRadius(x,y,r)
  if R.road then
    for _,b in ipairs(R.road.bridges) do
      if (x-b.x)^2+(y-b.y)^2 < (r+90*b.scale)^2 then
        for _,tile in ipairs(b.deck) do
          local dx,dy=x-tile.x,y-tile.y
          local along=math.max(0,math.abs(dx*tile.ux+dy*tile.uy)-12*b.scale)
          local across=math.max(0,math.abs(dx*tile.uy-dy*tile.ux)-math.max(56,39*b.scale))
          r=math.min(r,math.sqrt(along^2+across^2))
        end
      end
    end
  end
  return r
end
