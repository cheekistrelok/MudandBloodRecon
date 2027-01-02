-- Run this file from recon-dev under LuaJIT. No saves, files or graphics required.
love={run=function() end,math={random=math.random},timer={getTime=os.clock},graphics={}}
love.math.newRandomGenerator=function(seed)
  return {random=function(_,a,b) seed=(seed*48271)%2147483647 return a+math.floor((b-a+1)*seed/2147483647) end}
end
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
function createAlliedSoldier(t) t.weapon={} end
function weaponCreator(w,tag) w.tag=tag end
local O=squad.OPS
local S=squad.SPOT
local seen={}
for seed=1,2000 do
  local m=BOARD.mission({seed=seed*100001})
  assert(not m.side and BOARD.typeName(m.kind) and BOARD.bonusText(m) and BOARD.objectiveText(m) and BOARD.brief(m))
  seen[m.kind]=m
end
assert(#BOARD.types==18)
local p={deployedTroops={}}
player=p
session={profile=p,globals={}}
squad.STRUCT.clearObjective=nil
JUNGLE.wet=nil
squad.VC.spawn=function(x,y,id)
  table.insert(p.deployedTroops,{x=x,y=y,health=50,tag=squad.VC.byId[id].tag,faction='axis'})
  return true
end
local a={health=100,reconSkills={},reconRadio=1,playerControlled=1,faction='allied'}
local function init(k)
  R.objective=assert(seen[k],k)
  R.mainLZ={x=900,y=11000}
  a.x,a.y,a.reconExtracted=900,11000,nil
  p.deployedTroops={a}
  R.vcGroups={} R.totalOvert=1 R.tension=100
  R.mission={vcKills=0,coverN=0,squadSpotted=true}
  squad.STRUCT.live={{x=5000,y=5000,r=470,village={people={{x=5000,y=5000}}}}}
  S.reset() RADIO.reset() HELI.active=false HELI.carried=nil
  O.start(R.objective)
  assert(not O.results(R.objective,0,0,0,0,{}),k)
  assert(O.status(O.main,p))
  return O.main
end
for _,k in ipairs(BOARD.types) do
  local q=init(k)
  if k=='defend' or k=='attack' then assert(#q.posts>=22) end
  for _,o in ipairs(q.sites) do
    assert(not S.visible(o))
    a.x,a.y=o.x,o.y
    S.reveal(o,a)
    if o.search then
      assert(S.search(o,a))
      a.reconScanTimer=100 a.reconDiscoveryTimer=100
      S.update(p,7)
      assert(o.searched)
    end
  end
  if k=='attack' or k=='peril' then
    assert(#q.men>=4)
    if k=='peril' then
      assert(#q.relief==4)
      for _,t in ipairs(q.relief) do assert(t.playerControlled==0 and t.weapon.tag=='m16' and t.reconRelief) end
    end
    for _,t in ipairs(q.men) do t.dead=1 end
    O.update(p,16)
  elseif k=='relay' then
    assert(RADIO.opts(RADIO.channels[1])[4].call=='testRTX')
    RADIO.click(p,'mode') RADIO.call(p,{call='testRTX'})
    assert(RADIO.popup.answer:find('100%%'))
    RADIO.click(p,'mode') RADIO.call(p,{call='dustoff'})
    assert(not RADIO.busy)
    a.x=a.x+3000 O.update(p,12) assert(q.count==0)
    a.x=q.site.x
    for i=1,q.goal do O.update(p,12) end
    assert(q.count==q.goal and RADIO.battery<100)
  elseif k=='screen' then
    O.update(p,q.wait) assert(q.arrived) O.update(p,1)
    RADIO.mode=2 RADIO.call(p,RADIO.opts(RADIO.channels[1])[4])
    RADIO.busy.ok=true RADIO.resolve(p)
  elseif k=='breach' then O.update(p,1) assert(not q.done) a.x,a.y=R.mainLZ.x,R.mainLZ.y O.update(p,1) assert(q.done and a.reconExtracted and pendingLeave) pendingLeave=false
  elseif k=='deep' then
    RADIO.mode=2 RADIO.call(p,{call='check'}) assert(not RADIO.busy)
    O.elapsed=1439 O.update(p,4) assert(HELI.mission=='extract')
  elseif k=='defend' or k=='village' or k=='phoenix' then
    O.update(p,1) O.update(p,89) O.update(p,60) assert(q.waves==2)
  else O.update(p,1) end
  if q.escorts then
    local b=q.escorts[1]
    local M=squad.MED
    local mouse,sound=squad.VC.mouseWorld,HELI.soundAt
    squad.VC.mouseWorld=function(_,x,y) return x,y end
    HELI.soundAt=function() end
    a.selected,a.speed,a.state=true,60,'idle'
    a.x,a.y=b.x-42,b.y
    assert(b.reconSurvivor and O.survivorAt(b.x,b.y)==b)
    assert(M.click(p,b.x,b.y) and a.reconCarry==b and a.speed<60)
    assert(not O.survivorAt(b.x,b.y))
    assert(M.click(p,a.x,a.y) and not b.reconCarriedBy and a.speed==60)
    assert(M.pickUp(p,a,b))
    a.pinned=1
    M.update(p,.016)
    assert(not a.reconCarry and not b.reconCarriedBy and a.speed==60)
    a.pinned=0
    assert(M.pickUp(p,a,b))
    local hp=b.hp
    O.blast(a.x,a.y,2,5)
    assert(b.hp==hp-5,k..' '..hp..' '..b.hp)
    a.x,a.y=900,11000
    O.update(p,.1)
    assert(not a.reconCarry and b.safe and q.saved==1 and a.speed==60)
    O.secure(p,b)
    assert(q.saved==1)
    a.selected=false
    squad.VC.mouseWorld,HELI.soundAt=mouse,sound
    for _,b in ipairs(q.escorts) do b.x,b.y=900,11000 end
    a.x,a.y=900,11000
    O.update(p,.1) O.update(p,.1)
  end
  local ok,bonus=O.results(R.objective,25,50,15,0,{})
  assert(ok,k..': '..O.status(q,p))
  if BOARD.tasks[k][3]=='quiet' then
    assert(not bonus,k)
    R.mission.squadSpotted=false
    assert(select(2,O.results(R.objective,25,50,15,0,{})),k)
  end
  assert(not q.failed,k)
end
do
  local dog=RADIO.BIRD
  local function pass(mode)
    RADIO.mode,RADIO.open=mode,true
    RADIO.bird={t=0,cs='Covey Two-One'}
    dog.update(p,mode==1 and 81 or 20)
    assert(not RADIO.bird)
    return RADIO.lines[#RADIO.lines]
  end
  local q=init('drop')
  local o=q.site
  local structure={x=200,y=200,def={name='bunker'}}
  squad.STRUCT.live={structure}
  assert(not pass(1) and not o.birdDog)
  local report=pass(2)
  assert(report:find('dead drop') and report:find('grid '..sectorName(o.x,o.y)))
  assert(o.birdDog and not S.visible(o) and not o.searched and not q.done)
  assert(S.totals.positions==0 and O.status(q,p)=='Still searching, no visual')
  assert(pass(2):lower():find('bunker') and not S.visible(o))
  a.x,a.y=o.x,o.y
  assert(not S.search(o,a))
  S.reveal(o,a)
  assert(S.visible(o) and S.search(o,a))
  q=init('bda')
  S.reveal(q.sites[1],a)
  assert(pass(2):find('impact 2') and not S.visible(q.sites[2]))
  assert(not q.sites[1].birdDog and q.sites[2].birdDog)
end
for _,k in ipairs({'wire','drop','breach'}) do
  local q=init(k)
  assert(O.foot())
  local x,y=O.edge(false)
  assert(y>R.mapH*.95 and x==O.edge(false))
  local _,ny=O.edge(true)
  assert(ny<R.mapH*.05)
end
do
  local ST=squad.STRUCT
  local withBodies,empty=false,false
  for seed=1,100 do
    S.reset()
    ST.live,ST.bodies,p.deco,p.deployedTroops={},{},{},{a}
    local old={kind='bda',goal=seed%2==0 and 2 or 5,seed=seed*100001}
    O.start(old)
    local q=O.main
    assert(#q.sites==old.goal and q.goal==(seed%2==0 and 4 or 5))
    assert(q.site.craterArt~=q.sites[2].craterArt)
    for i,o in ipairs(q.sites) do
      assert(not S.visible(o) and not S.search(o,a))
      for j=1,i-1 do
        local other=q.sites[j]
        local d=(o.x-other.x)^2+(o.y-other.y)^2
        assert(d>190^2 and d<=701^2)
      end
    end
    if #ST.bodies==0 then empty=true else withBodies=true end
    assert(#p.deco==0 and #p.deployedTroops==1)
    for i,b in ipairs(ST.bodies) do
      a.x,a.y=b.x,b.y
      assert(not S.visible(b) and not ST.at(b.x,b.y) and not S.search(b,a))
      assert(S.reveal(b,a) and #p.deco==i and S.search(b,a))
      assert(not S.reveal(b,a) and #p.deco==i)
      S.cancel(b)
    end
    assert(q.count==0 and not S.visible(q.site))
  end
  assert(withBodies and empty)
end
local direct=init('breach')
local chalk={a}
for i=1,3 do
  local man={faction='allied',health=100,playerControlled=1,x=a.x+i*40,y=a.y}
  chalk[#chalk+1]=man
  p.deployedTroops[#p.deployedTroops+1]=man
end
O.update(p,.1)
assert(not direct.site.spotted and direct.done and pendingLeave)
for _,man in ipairs(chalk) do assert(man.reconExtracted) end
pendingLeave=false
local group=init('breach')
assert(not group.site.spotted and (group.site.x-500)%1050==0)
assert(O.status(group,p):find('Northern exit open'))
local last={faction='allied',health=100,playerControlled=1,x=4000,y=5000}
p.deployedTroops[#p.deployedTroops+1]=last
O.update(p,.1)
assert(a.reconExtracted and not pendingLeave)
last.x,last.y=R.mainLZ.x,R.mainLZ.y
O.update(p,.1)
assert(last.reconExtracted and pendingLeave)
pendingLeave=false
local foot=init('breach')
local lagging={faction='allied',health=100,playerControlled=1,x=4000,y=5000}
p.deployedTroops[#p.deployedTroops+1]=lagging
local casualty={health=8,reconCarriedBy=a}
a.reconCarry=casualty
assert(not foot.site.spotted)
O.update(p,.1)
assert(foot.done and casualty.reconExtracted and not lagging.reconExtracted)
O.update(p,29)
assert(not pendingLeave)
O.update(p,1)
assert(pendingLeave and not lagging.reconExtracted)
pendingLeave=false
local pilot=init('pilot')
pilot.escorts={{x=3200,y=5200,hp=100,leader=a}}
a.reconAboard='extract'
HELI.x,HELI.y,HELI.active,HELI.phase,HELI.mission=3200,5200,true,'wait','extract'
O.update(p,.1)
assert(pilot.saved==1)
a.reconAboard=nil
-- Use Steam's actual cover lookup against the generated ground entries.
local engine=assert(io.open('../../../mnb/includes/urb_engine.lua','rb'))
local code=engine:read('*a') engine:close()
assert(loadstring(code:sub(code:find('function underCover%('),code:find('function getCoverID%(')-1)))()
function distanceCheck2(l,r) return math.sqrt((l.x-r.x)^2+(l.y-r.y)^2) end
local variants={}
for seed=1,1000 do
  local layout=squad.FIREBASE.layout(love.math.newRandomGenerator(seed*32117))
  local n={}
  for _,part in ipairs(layout) do
    n[part.key]=(n[part.key] or 0)+1
    variants[part.key]=true
    if part.key=='tentage' then assert(part.x==150 and part.y==-300-70*(n.tentage-1)) end
  end
  assert(n.sandbags==4 and n.sandBagWall==12 and n.commandTable==1 and n.generator==1)
  assert((n.chair1 or 0)+(n.chair2 or 0)==4 and (n.tentage or 0)<=5)
end
for _,key in ipairs({'tentage','chair1','chair2','barrel1','barrel2','crateAmmo','stretcher','garbonzomc2'}) do assert(variants[key],key) end
for _,k in ipairs({'attack','defend'}) do
  p.deco,p.groundType={},{}
  local q=init(k)
  assert(#p.groundType==16 and #p.deco==0 and not underCover(q.site))
  S.reveal(q.site,a)
  assert(#p.deco==#q.posts)
  local wall
  for _,part in ipairs(q.posts) do
    if part.cover then
      assert(part.cover.cover==51 and underCover(part))
      assert(squad.FIREBASE.inside(q.site,part))
      if part.kind=='sandBagWall' then
        wall=part
        for i=-61,61,11 do
          assert(underCover({x=part.x+(part.horiz and i or 0),y=part.y+(part.horiz and 0 or i)}))
        end
      end
    end
  end
  for _,t in ipairs(q.men) do t.dead=1 end
  a.x,a.y=wall.x,wall.y
  O.update(p,1)
  assert(q.held==1)
  p.explosions={{x=wall.x,y=wall.y,blastRadius=35,blastDamage=110}}
  squad.STRUCT.blast(p,wall.x,wall.y)
  assert(wall.destroyed and not underCover(wall) and wall.deco.name=='reconFB_sandBagWall_dead')
end
do
  local V=squad.VC
  local factory=V.spawn
  local seenSpawn={}
  V.spawn=function(x,y,id)
    assert(underCover({x=x,y=y}),'outside cover at creation')
    seenSpawn[#seenSpawn+1]={x=x,y=y}
    return factory(x,y,id)
  end
  p.deco,p.groundType={},{}
  local q=init('attack')
  V.spawn=factory
  assert(#q.men==10 and #seenSpawn==#q.men)
  local sections={}
  local corners=0
  for i,t in ipairs(q.men) do
    local slot=t.vc.station
    assert(slot and underCover(t) and t.x==seenSpawn[i].x and t.y==seenSpawn[i].y)
    if i<=10 then
      assert(not sections[slot.section])
      sections[slot.section]=true
      if slot.section.kind=='sandbags' then corners=corners+1 end
    end
    assert(V.inCone(t,2*t.x-q.site.x,2*t.y-q.site.y))
    assert(not V.inCone(t,q.site.x,q.site.y))
  end
  assert(corners==4 and #q.stations==48)
  for _,slot in ipairs(q.stations) do assert(underCover(slot) and squad.FIREBASE.inside(q.site,slot)) end
  local g=q.men[1]
  local home=g.vc.station
  R.tension=0 R.tracks={{x=g.x,y=g.y}}
  for i=1,160 do
    V.brain(p,g,{},.1)
    V.steer(p,.1)
    assert(g.targetx==home.x and g.targety==home.y and g.vc.mode=='guard')
  end
  V.react(g,g.x+900,g.y,g.x+900,g.y)
  for i=1,60 do V.brain(p,g,{},.1) V.steer(p,.1) end
  assert(g.vc.mode=='fight' and g.targetx==home.x and g.targety==home.y)
  p.explosions={{x=home.x,y=home.y,blastRadius=28,blastDamage=110}}
  squad.STRUCT.blast(p,home.x,home.y)
  V.brain(p,g,{},.1)
  assert(home.section.destroyed and g.vc.station~=home and underCover(g.vc.station))
  assert(g.targetx==g.vc.station.x and g.targety==g.vc.station.y and g.x==home.x)
  g.vc.morale=5
  V.brain(p,g,{},.1)
  assert(g.vc.mode=='flee')
  g.vc.t=0
  V.brain(p,g,{},.1)
  assert(g.vc.mode=='guard' and g.targetx==g.vc.station.x)
  R.tracks={}
end
-- Both assaults approach from a distance, even with the site in a corner.
for _,k in ipairs({'defend','village','phoenix'}) do
  local q=init(k)
  local site=q.site
  if k=='phoenix' then site.x,site.y=400,400 end
  S.reveal(site,a)
  a.x,a.y=site.x,site.y
  O.update(p,1)
  local function checkWave()
    if k~='village' then return end
    local saved,original=session,axis_idle
    session={globals={}}
    axis_idle={getDimensions=function() return 66,66 end}
    for _,t in ipairs(q.men) do t.state='testUnavailablePose' end
    local held=squad.MED.hideCarriers(p)
    for _,t in ipairs(q.men) do
      local frame=_G[t.tag..'_'..t.state]
      local w,h=frame:getDimensions()
      assert(w==66 and h==66 and t.state=='testUnavailablePose')
    end
    squad.MED.showCarriers(held)
    for _,entry in ipairs(session.globals) do _G[entry.key]=entry.original end
    session,axis_idle=saved,original
  end
  if k~='village' then O.update(p,29) end
  checkWave()
  local first=#q.men
  O.update(p,k=='village' and 42 or 60)
  checkWave()
  if k=='defend' then assert(first==10 and #q.men==20)
  else assert(first>=5 and #q.men>=first+5) end
  for _,t in ipairs(q.men) do
    assert((t.x-site.x)^2+(t.y-site.y)^2>1450^2)
    assert(t.vc.mode=='go' and t.vc.gx==site.x and t.vc.gy==site.y)
  end
end
-- Seeded cordons fit the requested total even with an extra support group.
do
  local roll=squad.VC.rollSapper
  squad.VC.rollSapper=function() return false end
  local original,seed=squad.VC.composition,seen.peril.seed
  local counts={}
  squad.VC.composition=function(n)
    local ids={}
    for i=1,n do ids[i]='lfvc' end
    for i=1,5 do ids[n+i]='counter' end
    return ids
  end
  assert(#init('attack').men==10)
  local defense=init('defend')
  S.reveal(defense.site,a)
  a.x,a.y=defense.site.x,defense.site.y
  O.update(p,30)
  assert(#defense.men==10)
  O.update(p,60)
  assert(#defense.men==20)
  for j=1,100 do
    seen.peril.seed=j*100001
    local team=init('peril')
    local n=#team.men
    assert(n>=10 and n<=20 and #team.relief==4)
    counts[n]=true
    local support=0
    for i,t in ipairs(team.men) do
      local d=(t.x-team.site.x)^2+(t.y-team.site.y)^2
      assert(d>=600^2-.001 and d<=700^2+.001)
      assert(t.vc.post[1]==t.x and t.vc.post[2]==t.y and t.vc.mode=='guard')
      if t.tag==squad.VC.byId.counter.tag then support=support+1 end
      for k=1,i-1 do
        local other=team.men[k]
        assert((t.x-other.x)^2+(t.y-other.y)^2>100^2)
      end
    end
    assert(support==5)
  end
  for n=10,20 do assert(counts[n],n) end
  squad.VC.composition,seen.peril.seed=original,seed
  assert(#init('pow').men==4)
  squad.VC.rollSapper=roll
end
local lostTeam=init('peril')
for _,t in ipairs(lostTeam.relief) do t.dead=1 end
O.update(p,.5) assert(lostTeam.failed)
local q=init('village')
S.reveal(q.site,a) a.x,a.y=q.site.x,q.site.y
q.informant.dead=true O.update(p,1) assert(q.failed)
local counts={}
for roll=1,100 do
  local tag=squad.agentWeapon(roll)
  counts[tag]=(counts[tag] or 0)+1
end
assert(counts.swedishK==40 and counts.swedishK_supp==25 and counts.madsen==20)
assert(counts.mac10_supp==10 and counts.mac10==5)
for i=1,2 do
  for _,stage in ipairs({'insertion','approach','defense','finished'}) do
    q=init('phoenix')
    assert(#q.relief==2 and not q.site.spotted)
    local t=q.relief[i]
    assert(t.health==100 and t.maxHealth==100 and t.skill==40 and t.playerControlled==0)
    assert(t.tag=='reconAgent' and t.reconMeeting and counts[t.weapon.tag])
    t.x,t.targety=q.site.x+500,q.site.y-500
    O.update(p,.1)
    assert(not q.active and not q.site.spotted)
    assert((t.x-q.site.x)^2+(t.y-q.site.y)^2<=220^2)
    assert((t.targetx-q.site.x)^2+(t.targety-q.site.y)^2<=220^2)
    if stage=='defense' or stage=='finished' then
      S.reveal(q.site,a) a.x,a.y=q.site.x,q.site.y
      O.update(p,1) assert(q.active)
      if stage=='finished' then
        O.update(p,89) O.update(p,60) assert(q.done)
        assert(select(2,O.results(R.objective,0,0,0,0,{})))
        assert(not select(2,O.results(R.objective,0,0,0,1,{})))
      end
    end
    if stage=='insertion' then p.deployedTroops={q.relief[1],q.relief[2]} end
    t.dead=1 O.update(p,.1)
    if stage=='finished' then assert(q.done and not q.failed) else assert(q.failed and not q.done) end
  end
end
q=init('screen')
O.update(p,q.wait) O.update(p,301) assert(q.failed)
q=init('wire') q.done=true O.elapsed=301
local ok,card=O.results(R.objective,0,0,0,0,{})
assert(ok and not card)
O.clear()
return 'PASS - 18 mission types, overt completion, RTX, query, timed failures, bonuses'
]=],'@mission-tests'))()
