--@export (none)
-- Per-sortie state only. The board stores the seed and contract, never field references.
local O = {}
squad.OPS = O
function O.foot()
  local k=R.objective and R.objective.kind
  return k=='breach' or k=='drop' or k=='wire'
end
function O.edge(north)
  local rng=love.math.newRandomGenerator(num(R.objective.seed,1)%2147483646+(north and 79 or 71))
  local y=R.mapH*(north and .03 or .97)
  for i=1,100 do
    local x=rng:random(500,R.mapW-500)
    if not JUNGLE.wet or not JUNGLE.wet(x,y,145) then return x,y end
  end
  return R.mapW/2,y
end
local function dist(a,b) return (a.x-b.x)^2+(a.y-b.y)^2 end
local function live(t) return t and num(t.health,0)>0 and num(t.dead,0)==0 end
local function present(t) return live(t) and t.health>=squad.MED.DOWN and not t.reconAboard
  and not t.reconCarriedBy and not t.reconExtracted and not t.reconEvacuated end
local function walkOut(p,q,allies,dt)
  local function evacuate(a)
    if not a then return end
    a.reconExtracted,a.selected=true,false
    for i,t in ipairs(p.deployedTroops) do
      if t==a then table.remove(p.deployedTroops,i) break end
    end
  end
  for _,a in ipairs(allies) do
    if present(a) and dist(a,R.mainLZ)<=230^2 then
      if a.reconCarry then evacuate(squad.MED.release(p,a,false)) end
      evacuate(a)
      if not q.exitTime then
        q.exitTime,q.done=30,true
        R.topNote('First man across. Thirty seconds to get everyone through!')
      end
    end
  end
  if q.exitTime then
    q.exitTime=q.exitTime-dt
    if q.exitTime<=0 or #squad.VC.alive(p)==0 then pendingLeave=true end
  end
end
local function nearest(list,o,r)
  local best,d=nil,r*r
  for _,a in ipairs(list) do
    if present(a) and dist(a,o)<=d then best,d=a,dist(a,o) end
  end
  return best
end
local function finish(q,failed)
  if q.done or q.failed then return end
  q.failed,q.done=failed or false,not failed
end
-- In fixed-size mission groups, specialists replace line infantry.
local function fixedComposition(n)
  local ids=squad.VC.composition(n)
  while #ids>n do table.remove(ids,1) end
  return ids
end
local function troopGroup(x,y,n,goal,ids)
  local _,men=squad.VC.spawnGroup(x,y,n,not goal,goal and {goal.x,goal.y},90,ids)
  return men
end
local function image(g,key,x,y,width,angle)
  local im=rawget(_G,key)
  if not im then return end
  local w,h=im:getDimensions()
  g.setColor(1,1,1,1)
  g.draw(im,x,y,angle or 0,width/w,width/w,w/2,h/2)
end
local art={pilot={'crash',205},pow={'camp',150},drop={'cache',56},
 peril={'camp',115},phoenix={'camp',90},wire={'relay',55}}
local function drawSite(o,g)
  local k,x,y=o.kind,o.x,o.y
  g.push('all')
  if k=='scout' then
    local feature=({'reconStruct_mound','reconStruct_ruins','reconStruct_camp','reconStruct_mound'})[o.task.goal]
    image(g,feature,x,y,120)
  elseif k=='wire' then
    g.setColor(.1,.09,.07,1) g.setLineWidth(3) g.line(x-160,y-42,x,y,x+150,y+30)
  elseif k=='bda' then
    image(g,o.craterArt,x,y,190,o.angle)
  end
  if k=='village' and o.task.informant and not o.task.informant.dead then
    g.setColor(1,.86,.33,1) g.circle('line',o.task.informant.x,o.task.informant.y,18)
  end
  if art[k] then image(g,'reconStruct_'..art[k][1],x,y,art[k][2]) end
  if (k=='pow' or k=='pilot') and not o.searched then
    for i=1,(k=='pilot' and 1 or 3) do
      image(g,'reconPOW_idle',x+(k=='pilot' and 0 or (i-2)*37),y+36,36,.3*i)
    end
  end
  g.setColor(.98,.83,.32,.94) g.setLineWidth(2)
  if not o.firebase then g.circle('line',x,y,o.search and 32 or o.zone) end
  g.setFont(font(13))
  g.printf(o.label..(o.search and (o.searched and ' / checked' or ' / click nearby') or ''),x-150,y-(o.firebase and 284 or 55),300,'center')
  g.pop()
end
local function mark(o,g,x,y)
  g.push('all') g.setColor(.36,.09,.04,1) g.setLineWidth(2)
  g.circle('line',x,y,6) g.setFont(font(12)) g.print('P',x+6,y-9) g.pop()
end
local function rescue(q,a,o)
  q.escorts={}
  for i=1,q.kind=='pilot' and 1 or 3 do
    q.escorts[i]={x=o.x+(q.kind=='pilot' and 0 or (i-2)*37),y=o.y+36,leader=a,hp=100,
      reconSurvivor=true,name=q.kind=='pilot' and 'Pilot' or 'POW '..i,angle=.3*i}
  end
  R.topNote('Escort survivors to the LZ. Select a nearby Ranger and click a survivor to carry him.')
end
local function inspect(o,a)
  local q=o.task
  if q.kind=='pilot' or q.kind=='pow' then rescue(q,a,o) return end
  q.count=q.count+1
  if q.count>=q.goal then finish(q) end
end
local function place(q,k)
  local radius=q.layout and 415 or (k=='bda' and 495 or 220)
  local x,y
  local rng=O.rng
  for n=1,250 do
    x,y=rng:random(850,R.mapW-850),rng:random(1100,R.mapH-1100)
    if k=='bda' and q.site then
      local a=q.phase+2*math.pi*(#q.sites-1)/(q.goal-1)+rng:random(-13,13)*math.pi/180
      local r=rng:random(260,350)
      x,y=q.site.x+r*math.cos(a),q.site.y+r*math.sin(a)
      break -- the first site reserved the entire strike area
    end
    if k=='breach' then
      -- Skip one actual interior post, even when the random point falls between posts.
      local last=math.floor((R.mapW-900)/1050)
      x=500+1050*clamp(math.floor((x-500)/1050+.5),1,last-1)
      y=math.floor(R.mapH*.5)
    end
    local pos={x=x,y=y}
    local ok=dist(pos,R.mainLZ)>(k=='bda' and 1600 or 1250)^2
      and not (JUNGLE.wet and JUNGLE.wet(x,y,(q.layout or k=='bda') and radius or 100))
    for _,s in ipairs(O.sites) do if dist(pos,s)<1100^2 then ok=false end end
    for _,s in ipairs(squad.STRUCT.live) do if dist(pos,s)<(s.r+radius)^2 then ok=false end end
    if ok and q.layout then
      for _,part in ipairs(q.layout) do
        if part.key=='tentage' then
          local tent={x=x+part.x,y=y+part.y}
          if JUNGLE.wet and JUNGLE.wet(tent.x,tent.y,80) then ok=false end
          for _,s in ipairs(squad.STRUCT.live) do if dist(tent,s)<(s.r+80)^2 then ok=false end end
        end
      end
    end
    if ok then break end
  end
  if k=='village' then
    for _,s in ipairs(squad.STRUCT.live) do
      if s.village then x,y,q.village=s.x,s.y,s break end
    end
  end
  if not q.village and squad.STRUCT.clearObjective then
    squad.STRUCT.clearObjective(x,y,q.layout and radius or 140)
    if q.layout then
      for _,part in ipairs(q.layout) do
        if part.key=='tentage' then squad.STRUCT.clearObjective(x+part.x,y+part.y,80) end
      end
      JUNGLE.lastWin=nil
      if JUNGLE.rebuildMapPoints then JUNGLE.rebuildMapPoints() end
    end
  end
  local search=k=='pilot' or k=='pow' or k=='wire' or k=='bda' or k=='drop'
  local o={x=x,y=y,task=q,kind=k,label=BOARD.typeName(k),search=search,zone=220}
  if k=='village' and q.village then
    q.informant=q.village.village.people[1]
    o.zone=350
  end
  if k=='breach' then o.label='Gap' o.zone=320 end
  if k=='scout' then o.label=({'High ground','Firebase site','Staging area','Relay site'})[q.goal] end
  if k=='bda' then
    o.label='Impact '..(#q.sites+1)
    o.craterArt='reconStruct_crater'..(1+(q.firstArt+#q.sites)%2)
    o.angle=math.rad(rng:random(0,359))
    if rng:random(1,100)<=40 then
      local unit=squad.VC.units[rng:random(1,3)]
      local a=math.rad(rng:random(0,359))
      local body={tag=unit.tag,x=x+112*math.cos(a),y=y+112*math.sin(a)}
      squad.STRUCT.addBody(currentPlayer(),body,math.rad(rng:random(0,359)))
    end
  end
  O.sites[#O.sites+1]=o
  q.sites[#q.sites+1]=o
  squad.SPOT.register(o,{kind='objective',range=1100,searchable=search,clickR=50,radius=110,
    draw=drawSite,map=mark,onSearch=inspect,onReveal=function()
      R.topNote(o.label..' located in '..sectorName(x,y)..(search and '. Move close and click the ring.' or '.'))
      if q.village then squad.SPOT.reveal(q.village) end
      if q.posts then squad.STRUCT.showGroup(currentPlayer(),q.posts) end
    end})
  return o
end
-- A separate AI fireteam. Only the player's chalk belongs in session.refs.
local function fireteam(p,o)
  local team={}
  for i=1,4 do
    local a={}
    createAlliedSoldier(a)
    weaponCreator(a.weapon,'m16')
    a.playerControlled,a.npc,a.selected,a.faction=0,1,false,'allied'
    a.shortcut,a.health,a.maxHealth,a.morale,a.maxMorale=0,100,100,100,100
    a.x,a.y=o.x+(i%2==0 and 58 or -58),o.y+(i>2 and 58 or -58)
    a.targetx,a.targety=a.x,a.y
    a.reconRelief={x=a.x,y=a.y}
    p.deployedTroops[#p.deployedTroops+1]=a
    team[i]=a
  end
  return team
end
-- Let native allied infantry scan, aim and fire. Only override their movement orders.
local function defendTeam(q)
  local survivors=0
  for _,a in ipairs(q.relief) do
    if live(a) then
      survivors=survivors+1
      a.targetx,a.targety=a.reconRelief.x,a.reconRelief.y
    end
  end
  if survivors==0 then finish(q,true) end
end
-- Native AI controls the two contacts. Only constrain movement to the meeting.
local function meetingTeam(p,o)
  local team={}
  for i,name in ipairs({'CIA agent','District chief'}) do
    local a={}
    createAlliedSoldier(a)
    weaponCreator(a.weapon,squad.agentWeapon(O.rng:random(1,100)))
    a.name,a.tag,a.skill=name,'reconAgent',40
    a.playerControlled,a.npc,a.selected,a.faction=0,1,false,'allied'
    a.shortcut,a.health,a.maxHealth,a.morale,a.maxMorale=0,100,100,100,100
    a.x,a.y=o.x+(i==1 and -36 or 36),o.y+36
    a.targetx,a.targety=a.x,a.y
    a.reconRelief={x=a.x,y=a.y}
    a.reconMeeting=true
    p.deployedTroops[#p.deployedTroops+1]=a
    team[i]=a
  end
  return team
end

local function contain(o,x,y)
  local dx,dy=x-o.x,y-o.y
  local radius=o.zone-18
  local d2=dx*dx+dy*dy
  if d2<=radius*radius then return x,y end
  local scale=radius/math.sqrt(d2)
  return o.x+dx*scale,o.y+dy*scale
end

local function meetingUpdate(q)
  for _,a in ipairs(q.relief) do
    if live(a) then
      a.x,a.y=contain(q.site,a.x,a.y)
      a.targetx,a.targety=contain(q.site,a.targetx,a.targety)
    elseif not q.failed and not q.done then
      finish(q,true)
      R.topNote(a.name..' killed. Operation Phoenix failed. Extract.')
    end
  end
end

local function task(k,goal)
  local q={kind=k,goal=goal,sites={},count=0,held=0,waves=0,men={},saved=0}
  if k=='screen' then
    -- Flash checks frame 100 of a 201-frame loop at 20 fps.
    q.wait=(100+201*(love.math.random(9,28)-1))/20
    q.strength=15+squad.MEMO.playerRank(session.profile)
    return q
  end
  if k=='recon' or k=='headhunter' or k=='deep' or k=='surveillance' then return q end
  if k=='attack' or k=='defend' then q.layout=squad.FIREBASE.layout(O.rng) end
  if k=='bda' then
    q.phase=math.rad(O.rng:random(0,359))
    q.firstArt=O.rng:random(0,1)
  end
  local o=place(q,k)
  q.site=o
  if q.layout then
    o.firebase=true
    q.posts=squad.FIREBASE.build(currentPlayer(),o,q.layout)
  end
  if k=='bda' then for i=2,goal do place(q,k) end
  elseif k=='attack' then
    q.stations=squad.FIREBASE.stations(q)
    local _,guards=squad.VC.spawnGroup(o.x,o.y,10,true,nil,90,fixedComposition(10),q.stations)
    q.men=guards
  elseif k=='phoenix' then
    q.relief=meetingTeam(currentPlayer(),o)
  elseif k=='pow' then
    q.men=troopGroup(o.x,o.y,4)
  elseif k=='peril' then
    local n=O.rng:random(10,20)
    local ids=fixedComposition(n)
    -- Sites have at least 850 px of margin. Leave 150 px for the AI map limits.
    local phase=math.rad(O.rng:random(0,359))
    local function post(i)
      local angle=phase+(i-1)*2*math.pi/n
      local x,y
      for attempt=1,8 do
        local radius=O.rng:random(600,700)
        local a=angle+O.rng:random(-20,20)*.01*2*math.pi/n
        x,y=o.x+radius*math.cos(a),o.y+radius*math.sin(a)
        if not JUNGLE.wet or not JUNGLE.wet(x,y,20) then break end
      end
      return x,y
    end
    local _,men=squad.VC.spawnGroup(o.x,o.y,n,true,nil,90,ids,nil,post)
    q.men=men
    q.relief=fireteam(currentPlayer(),o)
  elseif k=='breach' then
    for x=500,R.mapW-400,1050 do
      if math.abs(x-o.x)>480 then troopGroup(x,o.y,3) end
    end
  end
  return q
end
function O.start(ob)
  O.main,O.sites,O.elapsed=nil,{},0
  O.rng=love.math.newRandomGenerator(num(ob.seed,1)%2147483646+17)
  if ob.kind=='bda' then BOARD.mission(ob) end
  O.main=task(ob.kind,ob.goal)

end
function O.clear() O.main,O.sites,O.rng=nil,nil,nil end
function O.signal(p)
  local op=RADIO.operator(p)
  local q=O.main
  if not op or not q or q.kind~='relay' or not present(op) then return 0 end
  return clamp(100-math.floor(math.sqrt(dist(op,q.site))/25+.5),0,100)
end
function O.radio(p,c)
  local q=O.main
  if c=='testRTX' then
    if not q or q.kind~='relay' then return 'No relay task on this patrol.' end
    return 'RTX signal '..O.signal(p)..'%. Move closer to '..sectorName(q.site.x,q.site.y)..' and set the right switch to Retransmit.'
  end
  if not q or q.kind~='screen' or q.failed or q.done then return 'TOC: No outstanding query.' end
  if not q.arrived then
    finish(q,true)
    return 'TOC: Negative, Recon. You called it too early. Reserves are committed. Mission failed, extract.'
  end
  finish(q)
  return 'TOC: Solid copy. Reserves moving to intercept. Engage or extract at your discretion, over.'
end
local traffic={'Checking the net','Crossing the trail','Taking fire','Moving to alternate','Objective secure','Moving to pickup'}
local function relay(p,q,dt)
  if RADIO.mode~=3 or RADIO.battery<=0 or not RADIO.operator(p) then return end
  q.wait=(q.wait or 5)-dt
  if q.wait>0 then return end
  q.wait=12
  local power=O.signal(p)
  local ok=love.math.random(100)<=power
  local msg=q.count==q.goal-1 and 'Request extraction' or traffic[q.count+1]
  RADIO.incoming(p,'Birch Two: '..msg..' / RTX '..power..(ok and '% passed.' or '% failed.'))
  if ok then
    q.count=q.count+1
    if q.count>=q.goal then finish(q) end
  end
end
function O.blast(x,y,r,dmg)
  local q=O.main
  if not q or q.done then return end
  for _,b in ipairs(q.escorts or {}) do
    local pos=b.reconCarriedBy or b
    if not b.safe and (pos.x-x)^2+(pos.y-y)^2<r*r then b.hp=b.hp-dmg end
  end
end
local function hostiles(p,o,r,includePerimeter)
  local count=0
  for _,t in ipairs(p.deployedTroops) do
    if squad.VC.isUnit(t) and live(t) and (dist(t,o)<r*r or (includePerimeter and squad.FIREBASE.inside(o,t))) then count=count+1 end
  end
  return count
end
function O.survivorAt(x,y)
  local best,d=nil,17^2
  for _,b in ipairs(O.main and O.main.escorts or {}) do
    local r=(x-b.x)^2+(y-b.y)^2
    if b.hp>0 and not b.safe and not b.reconCarriedBy and r<d then best,d=b,r end
  end
  return best
end

function O.secure(p,b)
  if b.reconCarriedBy then squad.MED.release(p,b.reconCarriedBy,false) end
  if b.hp>0 and not b.safe then
    b.safe=true
    O.main.saved=O.main.saved+1
  end
end

local walkFrames={'moving','idle','moving2','idle'}
local function escort(p,q,allies,dt)
  local survivors=0
  for i,b in ipairs(q.escorts) do
    local carrier=b.reconCarriedBy
    if carrier and b.hp<=0 then squad.MED.release(p,carrier,true) end
    if b.hp>0 and not b.safe then
      b.frame='idle'
      if carrier then
        b.x,b.y=carrier.x,carrier.y
      else
        local a=b.leader
        if not present(a) then a=nearest(allies,b,600) b.leader=a end
        if a then
          local d=math.sqrt(dist(a,b))
          local travel=math.min(dt*180,d-i*38)
          if travel>0 then
            b.angle=math.atan2(b.x-a.x,a.y-b.y)
            b.stride=((b.stride or 0)+travel)%32
            b.frame=walkFrames[1+math.floor(b.stride/8)]
            b.x,b.y=b.x+(a.x-b.x)*travel/d,b.y+(a.y-b.y)*travel/d
          end
        end
      end
      if hostiles(p,b,95)>0 then b.hp=b.hp-12*dt end
      if b.hp>0 and (dist(b,R.mainLZ)<220^2 or HELI.active and HELI.phase=='wait' and HELI.mission=='extract' and dist(b,HELI)<220^2) then
        O.secure(p,b)
      elseif b.hp>0 then survivors=survivors+1
      elseif carrier then squad.MED.release(p,carrier,true) end
    end
  end
  if survivors==0 then finish(q,q.saved==0) end
end
function O.draw()
  local g=love.graphics
  g.push('all')
  local q=O.main
  if q then
    if q.kind=='breach' and R.mainLZ then
      g.setColor(.76,.92,.52,.85) g.setLineWidth(2)
      g.circle('line',R.mainLZ.x,R.mainLZ.y,230)
      g.setFont(font(16))
      g.print('EXIT',R.mainLZ.x-18,R.mainLZ.y-14)
    end
    for _,b in ipairs(q.escorts or {}) do
      if not b.safe and not b.reconCarriedBy then
        image(g,'reconPOW_'..(b.hp>0 and (b.frame or 'idle') or 'dead'),b.x,b.y,b.hp>0 and 36 or 47,b.angle)
        if b.hp>0 then g.setColor(.9,.84,.51,1) g.rectangle('fill',b.x-9,b.y-16,18*b.hp/100,2) end
      end
    end
  end
  g.pop()
end
-- Leave room to deploy before contact. Rotate the approach around the site
-- instead of letting the map edge clamp an entire squad onto the defenders.
local bearings={'east','southeast','south','southwest','west','northwest','north','northeast'}
local defense={distance=2400,waves={30,90},duration=150}
local villageDefense={distance=1600,waves={0,42},duration=90}
local function schedule(q)
  return q.kind=='village' and villageDefense or defense
end

local function approach(p,o,wave,radius)
  local allies=squad.VC.alive(p)
  local best,score
  for _,offset in ipairs({0,-1,1,-2,2,-3,3,4}) do
    local b=(wave*4+offset)%8
    local angle=b*math.pi/4
    local x,y=o.x+radius*math.cos(angle),o.y+radius*math.sin(angle)
    if x>=240 and x<=R.mapW-240 and y>=240 and y<=R.mapH-240 then
      local pos={x=x,y=y,dir=bearings[b+1]}
      local clearance=1200^2
      for _,a in ipairs(allies) do clearance=math.min(clearance,dist(a,pos)) end
      if JUNGLE.wet and JUNGLE.wet(x,y,130) then clearance=clearance-1200^2 end
      if clearance==1200^2 then return pos end
      if not best or clearance>score then best,score=pos,clearance end
    end
  end
  return best
end

local function hold(p,q,near,dt)
  local o=q.site
  if not q.active and not near then return end
  q.active=true
  if near then q.held=q.held+dt end
  local plan=schedule(q)
  local nextWave=plan.waves[q.waves+1]
  if nextWave and q.held>=nextWave then
    local from=approach(p,o,q.waves,plan.distance)
    local size=q.kind=='defend' and 10 or 5
    local wave=troopGroup(from.x,from.y,size,o,q.kind=='defend' and fixedComposition(size) or nil)
    for _,t in ipairs(wave) do q.men[#q.men+1]=t end
    q.waves=q.waves+1
    R.topNote(o.label..': inbound from '..from.dir..'.')
  end
  if q.informant then
    local v=q.informant
    if hostiles(p,v,95)>0 then q.exposed=(q.exposed or 0)+dt end
    if (q.exposed or 0)>=12 then v.dead=true end
    if v.dead then finish(q,true) return end
  end
  local close=hostiles(p,o,145)
  q.overrun=math.max(0,(q.overrun or 0)+dt*(close>0 and 1 or -1))
  if q.overrun>=25 then finish(q,true)
  elseif q.waves==#plan.waves and q.held>=plan.duration and near and hostiles(p,o,320,o.firebase)==0 then finish(q) end
end
local function screen(q,dt)
  if q.failed or q.done then return end
  q.wait=q.wait-dt
  if not q.arrived then
    if q.wait>0 then return end
    local function entry(i) return R.mapW*.1+(i-1)*100,150 end
    local ids={}
    for i=1,q.strength do ids[i]={id='nva',fixed=true} end
    local south=R.mapH-150
    local _,men=squad.VC.spawnGroup(R.mapW*.1,150,q.strength,false,{R.mapW*.1,south},0,ids,nil,entry)
    for _,s in ipairs(men) do
      -- Each man crosses in his own lane. A regular go order expires mid-map.
      s.vc.gx,s.vc.t,s.vc.screen=s.x,300,true
    end
    q.arrived=true
    q.wait=q.wait+300
  elseif q.wait<=0 then
    finish(q,true)
    R.topNote('TOC: Reinforcements reached the main body. Screen failed. Extract.')
  end
end
local function updateTask(p,q,allies,dt)
  local k,o=q.kind,q.site
  if k=='peril' then defendTeam(q) end
  if k=='breach' then walkOut(p,q,allies,dt) return end
  if q.failed or q.done then return end
  if q.escorts then escort(p,q,allies,dt) return end

  if k=='deep' then
    if O.elapsed>=1440 and not HELI.active and HELI.call(p,'extract') then
      q.done=true
      R.topNote('0600. Pickup inbound to original LZ. One pass only.')
    end
    return
  end
  if not o then return end
  local near
  if o.spotted and o.firebase then
    for _,a in ipairs(allies) do
      if present(a) and squad.FIREBASE.inside(o,a) then near=a break end
    end
  elseif o.spotted then near=nearest(allies,o,o.zone) end
  if k=='relay' then relay(p,q,dt)
  elseif k=='scout' and near then finish(q)
  elseif k=='attack' or k=='peril' then
    q.left=0
    for _,t in ipairs(q.men) do if live(t) then q.left=q.left+1 end end
    if q.left==0 and near then
      if k=='peril' then finish(q) return end
      q.held=q.held+dt
    end
    if q.held>=15 then finish(q) end
  elseif k=='defend' or k=='village' or k=='phoenix' then hold(p,q,near,dt) end
end
function O.spots(p)
  local count=0
  for _,t in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(t) and t.reconSpotted and live(t) then count=count+1 end
  end
  return count
end
function O.update(p,dt)
  if not O.main or not R.mission or pause==1 then return end
  if O.main.kind=='phoenix' then meetingUpdate(O.main) end
  if O.main.kind=='screen' then screen(O.main,dt) end
  if HELI.mission=='insert' and HELI.aboard() then return end
  if O.main.kind=='deep' and O.main.done and not HELI.active then pendingLeave=true return end
  local allies=squad.VC.alive(p)
  if #allies==0 then
    if O.main.exitTime then pendingLeave=true return end
    if O.main.escorts and not O.main.done and HELI.active and HELI.phase=='wait' then
      escort(p,O.main,allies,dt)
    end
    return
  end
  O.elapsed=O.elapsed+dt*CLOCK.RATE/60
  if RADIO.mode==3 and RADIO.battery>0 and RADIO.operator(p) then
    RADIO.rtxDrain=(RADIO.rtxDrain or 0)+dt*(RADIO.power=='high' and 2 or 1)
    if RADIO.rtxDrain>=30 then RADIO.rtxDrain=RADIO.rtxDrain-30 RADIO.battery=RADIO.battery-1 end
  end
  updateTask(p,O.main,allies,dt)

end
function O.status(q,p)
  local k=q.kind
  if q.failed then return 'Failed - extract' end
  if q.exitTime then return 'Foot exit closes in '..math.ceil(q.exitTime)..' seconds' end
  if q.done and not q.escorts then return 'Ready for pickup' end
  if k=='screen' then
    if q.arrived then return 'NVA moving south. Answer Query within '..math.ceil(q.wait)..'s' end
    return 'Watch north. Hold your report until reinforcements arrive'
  end
  if k=='headhunter' then return 'Confirmed '..R.mission.vcKills..' of '..q.goal..' kills' end
  if k=='recon' then return 'Tasking calls for '..q.goal..' percent' end
  if k=='surveillance' then return O.spots(p)..' of '..q.goal..' still in sight or accounted for' end
  if k=='deep' then return 'Pickup in '..math.ceil(1440-O.elapsed)..' game min' end
  if q.escorts then
    for _,b in ipairs(q.escorts) do
      if not b.safe and b.hp>0 and not b.leader then return 'Recover survivor at '..sectorName(b.x,b.y) end
    end
    return q.saved..' of '..#q.escorts..' safe at the LZ'
  end
  if k=='breach' then return 'Northern exit open at '..sectorName(R.mainLZ.x,R.mainLZ.y) end
  local o=q.site
  for _,s in ipairs(q.sites) do if not s.searched then o=s break end end
  if not o.spotted then
    return k=='bda' and q.count..' of '..q.goal..' impacts checked. Searching for the next site' or 'Still searching, no visual'
  end
  local grid=sectorName(o.x,o.y)
  if k=='relay' then return 'Relay at '..grid..', '..q.count..' of '..q.goal..' messages passed' end
  if q.active then
    local duration=schedule(q).duration
    local warning=q.overrun>0 and ' Overrun in '..math.ceil(25-q.overrun) or q.held>=duration and ' Secure ring' or ''
    if q.exposed then warning=' Informant '..math.max(0,math.ceil(100-q.exposed*100/12))..'%' end
    if k=='phoenix' then
      warning=warning..' Agent '..math.ceil(q.relief[1].health)..' HP, chief '..math.ceil(q.relief[2].health)..' HP'
    end
    return grid..' Hold '..math.min(duration,math.floor(q.held))..'/'..duration..'s'..warning
  end
  if k=='peril' and o.spotted then return grid..' Encircling VC '..(q.left or #q.men)..' / reach team' end
  if k=='attack' and o.spotted then return grid..' Guards '..(q.left or #q.men)..' Hold '..math.floor(q.held)..'/15s' end
  return 'Site located in '..grid..(k=='bda' and ', '..q.count..' of '..q.goal..' impacts checked' or '')
end
-- Radio and debrief use the same counters, including kills from support.
function O.assess(p,ob,refs)
  local kills,lost=0,0
  for _,pair in ipairs(refs or {}) do
    kills=kills+math.max(0,num(pair.field.kills,0)-num(pair.ref and pair.ref.kills,0))
    lost=lost+num(pair.lost,0)
  end
  local m=R.mission or {}
  kills=math.max(kills,num(m.vcKills,0))
  local cover=num(m.coverN,0)
  local met,bonus=O.results(ob,kills,cover,O.spots(p),lost,refs or {})
  return met,bonus,cover,kills
end

function RADIO.sitrep(p)
  local ob=R.objective or {kind='recon',goal=0}
  local done,bonus,coverage=O.assess(p,ob,session and session.refs)
  local task=BOARD.typeName(ob.kind)
  local status=done and RADIO.pick({'objective secure','task complete','mission objective met'})
    or O.main and O.main.failed and 'objective failed'
    or RADIO.pick({'objective outstanding','task still open','objective incomplete'})
  if O.main and not O.main.failed and (not done or O.main.escorts or O.main.exitTime) then
    status=status..'. '..O.status(O.main,p)
  end
  local card=bonus and RADIO.pick({'Kill card conditions met so far','Still good for the kill card','Kill card requirement met'})
    or RADIO.pick({'Kill card requirement not met','Negative on the kill card','Kill card conditions unmet'})
  if O.main and O.main.failed then card='Kill card unavailable' end
  local fmt=RADIO.pick({
    'TOC, Birch Six. SITREP. Covered %d percent of the AO. %s, %s. %s. Over.',
    'Control, this is Birch. Patrol report follows. %d percent swept. %s, %s. %s. Over.',
    'TOC, Birch Six on the net. We have checked %d percent of the AO. %s, %s. %s. How copy?'
  })
  return string.format(fmt,coverage,task,status,card)
end

-- One turnaround clock per aircraft service. Count mission minutes, never wall time.
function RADIO.turnaround(key)
  RADIO.cooldowns=RADIO.cooldowns or {}
  local minutes=math.floor(120*(100-num(session and session.airReduction,0))/100+0.5)
  RADIO.cooldowns[key]=minutes>0 and minutes or nil
  if minutes==0 then return ' No turnaround delay after this sortie.' end
  if minutes<120 then return string.format(' Next sortie in %d minutes, Birch.',minutes) end
  return RADIO.pick({
    ' Figure two hours before we can cover you again.',
    ' Allow two hours for turnaround.',
    ' Next sortie in two hours, Birch.'
  })
end
function RADIO.cooling(ch,opt)
  local key=ch.cobra and 'cobra' or ch.fast and 'fast' or ch.bird and 'bird' or opt.call=='spectre' and 'spectre'
  local minutes=key and RADIO.cooldowns and RADIO.cooldowns[key]
  if not minutes or minutes<=0 then return false end
  local n=math.ceil(minutes)
  local wait=(n>=60 and (math.floor(n/60)..(n>=120 and ' hours' or ' hour')) or '')
  if n%60>0 then wait=wait..(n>=60 and ' ' or '')..(n%60)..(n%60==1 and ' minute' or ' minutes') end
  local line=ch.name..': '..string.format(RADIO.pick({
    'Negative, Birch. Still turning the aircraft around. Try again in %s, out.',
    'Birch, unable at this time. Next aircraft available in %s, over.',
    'Stand down on that request. We need another %s before we can get back on station.'
  }),wait)
  RADIO.popup=nil
  RADIO.answer(line)
  playSound('reconRadioCall')
  return true
end

-- Only rewards consult exposure. Mission success is always objective + live extraction.
function O.results(ob,kills,coverage,spots,lost,refs)
  local q=O.main or {}
  local goal=q.done or (q.saved or 0)>0
  if ob.kind=='headhunter' then goal=kills>=ob.goal
  elseif ob.kind=='recon' then goal=coverage>=ob.goal
  elseif ob.kind=='surveillance' then goal=spots>=ob.goal end
  local bonus=BOARD.tasks[ob.kind][3]
  local earned=false
  if bonus=='safe' then earned=lost<=0
  elseif bonus=='quiet' then earned=not (R.mission and R.mission.squadSpotted)
  elseif bonus=='fast' then earned=(O.elapsed or 0)<300
  elseif bonus=='deep' then earned=kills>=25 or coverage>=25
  elseif bonus=='prisoners' then earned=q.saved==3
  elseif bonus=='passive' then
    earned=kills==0 and not (R.mission and R.mission.engaged)
    for _,pair in ipairs(refs) do
      if num(pair.field.shots,0)>num(pair.base and pair.base.shots,0) then earned=false end
    end
  end
  return goal,earned
end
