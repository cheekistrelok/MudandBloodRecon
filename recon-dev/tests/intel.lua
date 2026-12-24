do
  local I=squad.INTEL
  for _,u in ipairs(squad.VC.units) do
    assert(not I.portrait(u,0))
    for i=1,u.looks do
      local tag=squad.VC.lookTag(u,i)..'_idle'
      local previous=_G[tag]
      local frame=newproxy(true)
      _G[tag]=frame
      assert(I.portrait(u,i+u.looks-1)==frame)
      _G[tag]=previous
    end
  end
  do
    local oldSession,oldBodies,oldGun=session,squad.STRUCT.bodies,top_m16
    local profile={}
    session={profile=profile}
    squad.STRUCT.bodies={}
    top_m16=newproxy(true)
    for _,u in ipairs(squad.VC.units) do
      squad.STRUCT.addBody({}, {tag=u.tag,x=100,y=100,weapon={tag='m16'}})
      local b=squad.STRUCT.bodies[#squad.STRUCT.bodies]
      assert(not profile.reconIntelWeapons or not profile.reconIntelWeapons[u.id])
      squad.SPOT.entries[b].opts.onSearch(b,{name='Allen'})
      assert(profile.reconEnemyIntel[u.id]==1 and I.portraitWeapon(profile,u)==top_m16)
      squad.SPOT.remove(b)
    end
    session,squad.STRUCT.bodies,top_m16=oldSession,oldBodies,oldGun
  end
  local save,gen,screen,kc=squad.SAVE.save,love.math.newRandomGenerator,desk.screen,REPORT.kc
  local saves=0
  squad.SAVE.save=function() saves=saves+1 return true end
  love.math.newRandomGenerator=function() return {random=function(_,...) return math.random(...) end} end
  local p={reconIntel=100,reconHeat=17,reconCareer={rank=8}}
  deskAction({id='intel'})
  assert(desk.screen=='intel' and I.tab==1 and I.choice==1)
  for i,x in ipairs({420,630,810}) do
    I.click(p,x,130)
    assert(I.tab==i+1)
    I.click(p,600,486)
    assert(p.reconIntel==100)
  end
  I.click(p,165,130)
  I.click(p,600,486)
  assert(p.reconHeat==7 and p.reconIntel==75)
  local board=BOARD.get(p)
  local first=board.missions[1]
  I.click(p,204,330)
  assert(p.reconIntel==75 and I.choice==2)
  I.click(p,600,486)
  assert(p.reconIntel==60 and #BOARD.get(p).missions==9 and board.missions[1]==first)
  local extra=board.missions[9]
  assert(extra.goal and extra.kind and BOARD.missionAt(p,BOARD.spot(extra))==extra)
  I.click(p,200,470)
  I.click(p,600,486)
  assert(p.reconIntel==35 and p.reconMerit==5)
  I.click(p,210,400)
  I.click(p,600,486)
  assert(p.reconIntel==0 and p.reconIntelDraw and desk.screen=='killcard' and not REPORT.kc.c)
  REPORT.kc=nil
  I.resume(p)
  assert(not REPORT.kcClick(640,300) and REPORT.kc.c and not p.reconIntelDraw)
  assert(saves==5)
  assert(not REPORT.kcClick(640,300) and saves==5)
  for n=1,4 do assert(not I.spend(p,n)) end
  p.reconIntel=100
  assert(I.spend(p,1) and p.reconHeat==0 and not I.spend(p,1) and p.reconIntel==75)
  assert(I.spend(p,3) and not REPORT.kcEscape() and not p.reconIntelDraw and REPORT.kcEscape())
  I.open()
  I.click(p,850,182)
  assert(not desk.screen and I.tab==1)
  squad.SAVE.save,love.math.newRandomGenerator,desk.screen,REPORT.kc=save,gen,screen,kc
  print('Intel actions passed')
end
