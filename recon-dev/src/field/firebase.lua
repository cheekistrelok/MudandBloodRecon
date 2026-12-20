--@export (none)
-- recon.swf spawnFireBase. Layout coordinates are relative to the command table.
local FB={}
squad.FIREBASE=FB
local names={sandBagWall='sandbag wall',sandbags='sandbag position',generator='generator',
 chair1='chair',chair2='chair',barrel1='barrel',barrel2='barrel',crateAmmo='ammunition crate',
 stretcher='stretcher',tentage='tent',commandTable='command table',garbonzomc2='field equipment'}

function FB.layout(rng)
  local layout={}
  local function put(k,x,y,a)
    layout[#layout+1]={key=k,x=x,y=y,rot=math.rad(a)}
  end
  local function flashRoll(n) return rng:random(0,n-1) end
  local function scatter(k,d) put(k,flashRoll(2*d)-d,flashRoll(2*d)-d,flashRoll(360)) end
  -- Flash rolls until the first miss, separately for each type of equipment.
  while flashRoll(100)<20 do scatter('garbonzomc2',200) end
  put('sandBagWall',-120.5,-236.2,90)
  put('sandBagWall',9.5,-236.2,90)
  put('sandBagWall',139.5,-236.2,90)
  put('sandBagWall',-138.5,246.8,90)
  put('sandBagWall',-8.5,246.8,90)
  put('sandBagWall',121.5,246.8,90)
  put('sandBagWall',-276.6,-133.5,0)
  put('sandBagWall',-276.6,-3.5,0)
  put('sandBagWall',-276.6,126.5,0)
  put('sandBagWall',277.1,-126.5,0)
  put('sandBagWall',277.1,3.5,0)
  put('sandBagWall',271.1,133.5,0)
  put('sandbags',-236.8,-229.9,495)
  put('sandbags',239.9,-233.1,225)
  put('sandbags',-239.3,233.1,405)
  put('sandbags',237.4,229.9,315)
  scatter('generator',200)
  for i=1,4 do scatter('chair'..(1+flashRoll(2)),50) end
  local function count(chance)
   local n=0
   while flashRoll(100)<chance do n=n+1 end
   return n
  end
  for i=1,count(25) do scatter('barrel'..(1+flashRoll(2)),200) end
  for i=1,count(25) do scatter('crateAmmo',200) end
  for i=1,count(20) do scatter('stretcher',200) end
  for i=0,math.min(5,count(25))-1 do put('tentage',150,-(300+i*70),90) end
  put('commandTable',0,0,flashRoll(360))
  return layout
end

-- Include the full sandbag line and the four diagonal emplacements.
function FB.inside(o,t)
  local dx,dy=math.abs(t.x-o.x),math.abs(t.y-o.y-5)
  return dx<=304 and dy<=271 and dx+dy<=534
end

function FB.build(p,o,layout)
  local parts={}
  for _,item in ipairs(layout) do
    local k=item.key
    local def={kind=k,["img"]='reconFB_'..k,name=names[k],size=10,nomap=true,grouped=true,r=36}
    if k=='sandBagWall' or k=='sandbags' then
      def.r,def.hp,def.dead= k=='sandBagWall' and 65 or 48,100,def.img..'_dead'
      def.cover={48,51}
      if k=='sandbags' then def.size=9.97 end
      if k=='sandBagWall' then
        def.horiz=item.rot~=0
        def.coverRect={132,54}
      end
    elseif k=='garbonzomc2' then def.size=8.74
    elseif k=='tentage' then def.r=72 end
    parts[#parts+1]=squad.STRUCT.addSite(p,def,o.x+item.x,o.y+item.y,item.rot)
  end
  return parts
end

-- Assign the four corners and four side centres first. Support troops take
-- the remaining panels, then stagger along the longer straight sections.
function FB.stations(q)
  local slots,extra={},{}
  local function addStation(list,s,shift)
    local dx,dy=s.x-q.site.x,s.y-q.site.y
    local a=math.atan2(dy,dx)
    local x,y=s.x-12*math.cos(a),s.y-12*math.sin(a)
    if s.kind=='sandbags' then
      x,y=x-shift*math.sin(a),y+shift*math.cos(a)
    elseif s.horiz then x=x+shift else y=y+shift end
    list[#list+1]={x=x,y=y,rot=a-math.pi/2,['section']=s}
  end
  for _,s in ipairs(q.posts) do
    if s.cover then
      local primary=s.kind=='sandbags' or math.min(math.abs(s.x-q.site.x),math.abs(s.y-q.site.y))<50
      addStation(primary and slots or extra,s,0)
    end
  end
  for _,slot in ipairs(extra) do slots[#slots+1]=slot end
  for _,shift in ipairs({-43,43}) do
    for _,s in ipairs(q.posts) do
      if s.kind=='sandBagWall' then addStation(slots,s,shift)
      elseif s.kind=='sandbags' then addStation(slots,s,shift*.8) end
    end
  end
  return slots
end

function FB.replacement(s)
  local q=squad.OPS.main
  if not q or not q.stations then return end
  local occupied={}
  for _,other in ipairs(q.men) do
    if other.vc.station and num(other.dead,0)==0 and other.health>0 then occupied[other.vc.station]=true end
  end
  local nearestSlot,best=nil,math.huge
  for _,slot in ipairs(q.stations) do
    if not occupied[slot] and not slot.section.destroyed then
      local d=(s.x-slot.x)^2+(s.y-slot.y)^2
      if d<best then nearestSlot,best=slot,d end
    end
  end
  return nearestSlot
end

function FB.steer(s,v,dt)
  if num(s.pinned,0)~=0 then return end
  local slot=v.station
  s.targetx,s.targety=slot.x,slot.y
  -- Native aiming and firing control the weapon once a target is acquired.
  if (s.x-slot.x)^2+(s.y-slot.y)^2>16^2 or s.state=='aim' or s.state=='fire'
    or s.state=='proneAim' or s.state=='proneFire' then return end
  local x,y
  if v.mode=='react' and v.after then x,y=v.after[2],v.after[3]
  elseif v.mode=='noise' then x,y=v.gx,v.gy
  elseif v.mode=='fight' then x,y=v.lastx,v.lasty end
  local angle,rate
  if x and y and (x~=s.x or y~=s.y) then
    angle,rate=math.atan2(y-s.y,x-s.x)-math.pi/2,squad.VC.TURN.noise
  else
    v.lookT=num(v.lookT,0)-dt
    if v.lookT<=0 or not v.look then
      v.lookT=love.math.random(5,12)
      v.look=slot.rot+math.rad(love.math.random(-28,28))
    end
    angle,rate=v.look,squad.VC.TURN.guard
  end
  s.rotation=s.rotation+clamp(HELI.angleDiff(angle,s.rotation),-rate*dt,rate*dt)
end
