-- The men's sprites: every look, every state, corpses, burning, carrying.
do
  local V,MEN,MED=squad.VC,squad.MEN,squad.MED
  local saved={g=love.graphics,i=love.image,cur=currentPlayer,t=love.timer}
  local function img(name,w,h) local m=newproxy(true) getmetatable(m).__index={name=name,getDimensions=function() return w or 100,h or 100 end,
    getWidth=function() return w or 100 end,getHeight=function() return h or 100 end,getFilter=function() return 'linear','linear' end,setFilter=function() end,typeOf=function(_,k) return k=='Image' end} return m end
  local pasted
  local drawn={}
  local g=setmetatable({newCanvas=function(w,h) return {newImageData=function() return {w=w,h=h,release=function() end} end,release=function() end} end,
    newImage=function(d) return img(d.box or 'blank',d.w,d.h) end,newShader=function() return {} end,
    draw=function(i,...) drawn[#drawn+1]={i,...} end},{__index=function() return function() end end})
  love.graphics=g
  love.image={newImageData=function(w,h) return {w=w,h=h,release=function() end,paste=function(d,s,dx,dy,x,y,pw,ph)
    assert(x>=0 and y>=0 and x+pw<=s.w and y+ph<=s.h and pw==w and ph==h) d.box=s end} end}
  local states={'idle','aim','fire','pinned','pinCover','parry','call','observe','dead','deadBBQ','proneAim','proneFire','point','unjam1','unjam2','bazooka','bazooka1','bazooka2','bazooka3','bazookaDitch'}
  for i=1,10 do states[#states+1]='reload'..i end
  for i=1,4 do states[#states+1]='attack'..i states[#states+1]='buringMan'..i states[#states+1]='mortar'..i end
  for i=1,7 do states[#states+1]='flare'..i end
  for i=1,3 do states[#states+1]='fragThrow'..i states[#states+1]='rally'..i end
  local fire={}
  for _,st in ipairs(states) do _G['axis_'..st]=img('axis_'..st) end
  local tags=0
  for _,u in ipairs(V.units) do for n=1,u.looks do tags=tags+1 _G['reconMen_'..u.men..n]=img(u.men..n,640,({lf=384,dc=384,rf=400,mf=400,nva=400,co=400,cl=400,sn=398})[u.men]) end end
  assert(tags==8)
  assert(V.installFrames(states))
  for _,u in ipairs(V.units) do for n=1,u.looks do
    local tag=V.lookTag(u,n)
    assert(V.byTag[tag]==u and V.flat[tag])
    for _,st in ipairs(states) do assert(_G[tag..'_'..st],tag..'_'..st) end
    for i=1,4 do assert(_G[tag..'_buringMan'..i]==_G['axis_buringMan'..i]) end
    assert(_G[tag..'_deadBBQ']==axis_deadBBQ and _G[tag..'_dead']~=axis_dead)
    assert(_G[tag..'_pinned']==V.blank and _G[tag..'_reload3']~=_G[tag..'_idle'])
    assert(QM_ReconIsBody(tag..'_dead'))
  end end
  assert(QM_ReconIsBody('reconP_dead') and not QM_ReconIsBody('axis_dead') and not QM_ReconIsBody('reconNVA7_dead'))
  -- every unit has one look, in its own boxes, for every man and in the intel photo
  for _,u in ipairs(V.units) do
    for i=1,8 do assert(V.dealLook(u)==1) end
    assert(V.byTag[u.tag]==u and not V.byTag[u.tag..'2'])
    local boxes=MEN.BOXES[u.men]
    for st in pairs(MEN.LF) do assert(boxes[st],u.men..' '..st) end
    for n=1,7 do assert(squad.INTEL.portrait(u,n)==_G[u.tag..'_idle']) end
  end
  local sess={globals={}}
  for _,u in ipairs(V.units) do
    local t={tag=u.tag,state='missingWavePose',faction='axis'}
    MEN.ensureFrame(t,sess)
    MEN.ensureFrame(t,sess)
    assert(t.state=='missingWavePose' and _G[t.tag..'_'..t.state]==_G[t.tag..'_idle'])
    t.state='aim'
    MEN.ensureFrame(t,sess)
  end
  assert(#sess.globals==#V.units)
  for _,v in ipairs(sess.globals) do _G[v.key]=nil end
  -- a unit with more looks deals them all before it repeats one
  local many={id='many',tag='many',looks=6}
  local seen={}
  for i=1,6 do local n=V.dealLook(many) assert(n>=1 and n<=6 and not seen[n]) seen[n]=true end
  for i=1,50 do local n=V.dealLook(many) assert(n>=1 and n<=6) end
  V.deals={}
  -- the squad
  _G.reconMen_agent=img('agent',640,384)
  _G.reconMen_ranger=img('ranger',640,540)
  local names={}
  for _,st in ipairs({'idle','aim','fire','dead','deadBBQ','buringMan1','pinned','reload10','mortar3','crew'}) do names[#names+1]='allied_'..st end
  squad.GREEN={}
  reconLawPack,reconLawReady,reconLawFired=img('pack'),img('ready'),img('fired')
  top_reconRPG2=img('RPG')
  MEN.rangers(names)
  assert(squad.GREEN.reconAgent_idle and squad.GREEN.reconAgent_fire==squad.GREEN.reconAgent_aim)
  assert(squad.GREEN.reconAgent_dead and squad.GREEN.reconAgent_pinned)
  _G.reconMen_agent=nil
  assert(squad.GREEN.allied_bazooka2==reconLawFired and squad.GREEN.allied_bazooka3)
  assert(squad.GREEN.emptyFaust:getWidth()==70 and squad.GREEN.emptyImprovedFaust:getHeight()==40)
  assert(reconNVA_bazooka2==reconNVA_aim and reconNVA_bazooka3~=reconNVA_aim)
  local shooter={tag='reconNVA',reconRPG=true,reconSpotted=true,flagged=5,onFire=0,rotation=0,x=10,y=20}
  local patrol={deployedTroops={shooter}}
  for _,state in ipairs({'idle','bazooka1','bazooka2','bazooka3'}) do
    local charge=(state=='idle' or state=='bazooka1') and 1 or 0
    shooter.state,shooter.improvedFaust,shooter.improvedFaustFired=state,charge,state=='bazooka2' and 1 or 0
    local swaps=V.hidePinnedGuns(patrol)
    drawn={} V.drawPinned(patrol)
    if state=='bazooka3' then assert(#drawn==0 and #swaps==0)
    else
      assert(#drawn==1 and drawn[1][1]==top_reconRPG2 and drawn[1][2]==(state=='idle' and 0 or -6))
      assert(swaps[1][3]==charge)
      shooter.improvedFaust,shooter.reconDrawRPG=charge,nil
    end
  end
  local oldShow=showEnemy
  showEnemy=1
  for _,case in ipairs({{false,0},{false,15},{true,0}}) do
    shooter.reconSpotted,shooter.flagged=case[1],case[2]
    shooter.state,shooter.improvedFaust='idle',1
    local hidden=V.hidePinnedGuns(patrol)
    assert(shooter.improvedFaust==0 and not shooter.reconDrawRPG)
    drawn={} V.drawPinned(patrol)
    assert(#drawn==0)
    shooter.improvedFaust=hidden[1][3]
  end
  showEnemy=oldShow
  patrol.deco={}
  V.dropRPG(patrol,shooter)
  V.dropRPG(patrol,shooter)
  assert(shooter.improvedFaust==0 and #patrol.deco==0)
  local spot=squad.SPOT
  local tube=spot.order[#spot.order]
  local before=spot.totals.positions
  assert(tube.name=='top_reconRPG2' and spot.reveal(tube))
  assert(not spot.reveal(tube) and spot.totals.positions==before and #patrol.deco==1)
  shooter.flagged,shooter.improvedFaust=5,1
  V.dropRPG(patrol,shooter)
  V.dropRPG(patrol,shooter)
  assert(#patrol.deco==2 and patrol.deco[2].name=='top_reconRPG2' and shooter.improvedFaust==0)
  top_reconRPG2=nil
  assert(squad.GREEN.pack_zook==reconLawPack and squad.GREEN.allied_bazooka==reconLawReady
    and squad.GREEN.allied_bazookaFired==reconLawFired)
  reconLawPack,reconLawReady,reconLawFired=nil,nil,nil
  for _,st in ipairs({'pinned','pinCover','mortar1','mortar4','flare1','flare4','bazooka','bazookaFired','faustFired','brief','analyze','call','observe'}) do assert(MEN.RANGER[st],st) end
  assert(squad.GREEN.allied_idle and squad.GREEN.allied_dead and squad.GREEN.allied_reload10 and squad.GREEN.allied_fire==squad.GREEN.allied_aim)
  assert(not squad.GREEN.allied_deadBBQ and not squad.GREEN.allied_buringMan1 and not squad.GREEN.allied_crew)
  -- a pinned VC
  local gun={tag='ak47'}
  local s={tag='reconCounter',state='pinned',dead=0,x=10,y=20,rotation=0,flagged=10,weapon=gun}
  local p={deployedTroops={s}}
  local sw=V.hidePinnedGuns(p)
  assert(#sw==1 and gun.tag=='ak47ReconPin') gun.tag=sw[1][2]
  drawn={} V.drawPinned(p)
  assert(drawn[1][1]==V.flat.reconCounter and drawn[#drawn][1]==V.flat.reconCounter)
  -- the carry stands in for the carrier and gives him back
  for _,f in ipairs({'idle','aim','moving','moving2'}) do _G['reconCarry_'..f]=img(f,128,128) end
  local c={tag='allied',state='idle',dead=0,onFire=0,x=0,y=0,targetx=0,targety=0,reconCarry={},rotation=1}
  p={deployedTroops={c,{tag='allied',state='idle',x=5,y=5}}}
  local function look() local h=MED.hideCarriers(p) local i=_G[c.tag..'_'..c.state] drawn={} MED.drawWorld(p) assert(#drawn==0) MED.showCarriers(h)
    assert(c.tag=='allied' and not c.reconCarryDrawn and #h==1) return i.name end
  c.faction,c.playerControlled,c.reconSkills,c.health='allied',1,{},100
  reconPOW_carry_idle=img('survivor',128,128)
  c.reconCarry.reconSurvivor=true
  assert(look()=='survivor')
  c.reconCarry.reconSurvivor=nil
  assert(look()=='idle')
  c.radio,c.spec=1,'comms'
  c.targetx=100
  for _=1,60 do MED.update(p,1/60) end
  assert(look()=='idle' and c.radio==1 and c.spec=='comms')
  for _,rate in ipairs({30,60,144}) do
    c.x,c.reconGait=0,nil
    MED.update(p,0)
    for step,pose in ipairs({'moving','idle','moving2','idle'}) do
      local start=c.x
      for tick=1,rate/6 do
        c.x=start+48*tick/rate
        MED.update(p,1/rate)
        if tick==math.ceil(rate/12) then assert(look()==pose,pose) end
      end
    end
  end
  c.x=36 MED.update(p,.03)
  assert(look()=='moving')
  local oldPause=pause
  pause=1 MED.update(p,.5) assert(look()=='moving') pause=oldPause
  c.rotation=2
  for i=1,10 do MED.update(p,.02) end
  assert(look()=='idle')
  local oldBody=allied_dead
  allied_dead=squad.GREEN.allied_dead
  local casualty={tag='reconP',state='pinned',dead=0,pinned=1,health=10,x=5,y=5,
    faction='allied',playerControlled=1,reconSkills={},rotation=1,radio=1,spec='comms'}
  p.deployedTroops[2]=casualty
  local swap=MED.hideCarriers(p)
  assert(#swap==2 and casualty.dead==0 and casualty.health==10 and casualty.radio==0)
  assert(_G[casualty.tag..'_'..casualty.state]==allied_dead)
  MED.showCarriers(swap)
  assert(casualty.tag=='reconP' and casualty.state=='pinned' and casualty.radio==1 and casualty.spec=='comms')
  casualty.health=15
  swap=MED.hideCarriers(p)
  assert(#swap==1 and casualty.state=='pinned')
  MED.showCarriers(swap)
  casualty.health,casualty.reconCarriedBy=10,c
  swap=MED.hideCarriers(p)
  assert(#swap==1)
  MED.showCarriers(swap)
  -- Physical pickup and drop: one sprite, no individual body at the pickup spot.
  c.reconCarry,c.reconGait,c.speed=nil,nil,60
  casualty.reconCarriedBy=nil
  assert(MED.pickUp(p,c,casualty))
  assert(casualty.x==-9000 and c.speed==60*MED.SLOW and look()=='idle')
  assert(MED.release(p,c,true)==casualty and not c.reconGait and c.speed==60)
  assert(not casualty.reconCarriedBy and casualty.state=='pinned' and casualty.health==10)
  swap=MED.hideCarriers(p)
  assert(#swap==1 and casualty.state=='dead' and casualty.dead==0)
  MED.showCarriers(swap)
  assert(casualty.state=='pinned')
  casualty.health=50
  c.reconCarry={}
  allied_dead=oldBody
  c.state='fire' assert(look()=='aim')
  c.tag,c.reconPistolMode,c.reconPistolTag='reconP',true,'x' _G.reconPTop_x=img('pistol')
  local h=MED.hideCarriers(p) drawn={} MED.drawWorld(p) assert(#drawn==2 and drawn[1][1].name=='pistol') MED.showCarriers(h) assert(c.tag=='reconP')
  c.onFire=1 assert(#MED.hideCarriers(p)==0 and c.tag=='reconP') drawn={} MED.drawWorld(p) assert(#drawn==0)
  love.graphics,love.image,love.timer=saved.g,saved.i,saved.t
  for k in pairs(_G) do if type(k)=='string' and (k:match('^axis_') or k:match('^reconMen_') or k:match('^reconCarry_')) then _G[k]=nil end end
  print('Uniform tests passed')
end

do
  local village=squad.VILLAGE
  for i=1,3 do
    local base='reconCiv'..i..'_'
    local m={outfit=base,wait=0,bob=0}
    assert(village.frame(m)==base..'idle')
    m.tx,m.bob=50,.2
    assert(village.frame(m)==base..'walk1')
    m.bob=.55
    assert(village.frame(m)==base..'walk2')
    m.talk=3
    assert(village.frame(m)==base..'talk')
    m.dead=true
    assert(village.frame(m)==base..'dead')
  end
end
