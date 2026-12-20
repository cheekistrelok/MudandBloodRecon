--@export (none)
-- Defectors are field-only allies. They never occupy a roster or Huey seat.
local Guides={}
squad.Guides=Guides

local function ready(a)
  return a and num(a.dead,0)==0 and num(a.health,0)>=squad.MED.DOWN
    and not a.reconAboard and not a.reconExtracted and not a.reconEvacuated
    and not a.reconCarriedBy
end

local function guideLeader()
  local first
  for _,pair in ipairs(session.refs) do
    local s=pair.field
    if ready(s) then
      if s.selected==true or s.selected==1 then return s end
      first=first or s
    end
  end
  return first
end

local function join(p,leader,radius,index)
  local a={}
  createAlliedSoldier(a)
  weaponCreator(a.weapon,'ak47')
  a.name,a.skill='Defector',radius/20
  a.playerControlled,a.npc,a.selected,a.faction=0,1,false,'allied'
  a.shortcut,a.health,a.maxHealth,a.morale,a.maxMorale=0,100,100,100,100
  local angle=index*2.4
  local dx,dy=math.cos(angle)*55,math.sin(angle)*55
  a.x,a.y=clamp(leader.x+dx,0,R.mapW),clamp(leader.y+dy,0,R.mapH)
  a.targetx,a.targety=a.x,a.y
  a.reconGuide={range=radius,dx=dx,dy=dy,x=a.x,y=a.y}
  p.deployedTroops[#p.deployedTroops+1]=a
  return a
end

local function guideCanSee(a,t)
  local d=(t.x-a.x)^2+(t.y-a.y)^2
  return d<=a.reconGuide.range^2 and squad.VC.sees(a.x,a.y,t.x,t.y)
end

local function scout(p,a)
  for _,t in ipairs(p.deployedTroops) do
    if squad.VC.isUnit(t) and alive(t) and guideCanSee(a,t) then
      t.flagged=math.max(15,num(t.flagged,0))
      squad.SPOT.mark(t)
    end
  end
  for _,trap in ipairs(R.traps or {}) do
    if not trap.spotted and guideCanSee(a,trap) then squad.SPOT.reveal(trap,a) end
  end
  for _,track in ipairs(R.enemyTracks or {}) do
    if not (track.unitKnown and track.ageKnown and track.sizeKnown) and guideCanSee(a,track) then
      squad.EnemyTracks.identify(track,a)
    end
  end
end

function Guides.update(p,dt)
  if not session or pause==1 or not (session.guides or session.scoutOrders) then return end
  session.guideCheck=num(session.guideCheck,0)-dt
  if session.guideCheck>0 then return end
  session.guideCheck=0.4
  local leader=guideLeader()
  if session.scoutOrders and leader then
    session.guides={}
    for i,radius in ipairs(session.scoutOrders) do
      session.guides[i]=join(p,leader,radius,i)
    end
    session.scoutOrders=nil
  end
  for _,a in ipairs(session.guides or {}) do
    if ready(a) then
      local guide=a.reconGuide
      if leader then
        guide.x=clamp(leader.x+guide.dx,0,R.mapW)
        guide.y=clamp(leader.y+guide.dy,0,R.mapH)
      else guide.x,guide.y=a.x,a.y end
      a.targetx,a.targety=guide.x,guide.y
      if leader and num(a.pinned,0)==0 then scout(p,a) end
    end
  end
end
