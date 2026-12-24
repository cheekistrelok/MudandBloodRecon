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
  for _,u in ipairs(V.units) do for n=1,u.looks do tags=tags+1 _G['reconMen_'..u.men..n]=img(u.men..n,640,398) end end
  assert(tags==36)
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
  -- six men of one group: six looks
  V.deals={}
  local seen={}
  for i=1,6 do local n=V.dealLook(V.byId.counter) assert(n>=1 and n<=6 and not seen[n]) seen[n]=true end
  for i=1,50 do local n=V.dealLook(V.byId.sniper) assert(n>=1 and n<=3) end
  -- the squad
  _G.reconMen_ranger=img('ranger',640,454)
  local names={}
  for _,st in ipairs({'idle','aim','fire','dead','deadBBQ','buringMan1','pinned','reload10','mortar3','crew'}) do names[#names+1]='allied_'..st end
  squad.GREEN={}
  MEN.rangers(names)
  assert(squad.GREEN.allied_idle and squad.GREEN.allied_dead and squad.GREEN.allied_reload10 and squad.GREEN.allied_fire==squad.GREEN.allied_aim)
  assert(not squad.GREEN.allied_deadBBQ and not squad.GREEN.allied_buringMan1 and not squad.GREEN.allied_crew)
  -- a pinned VC of a later look
  local gun={tag='ak47'}
  local s={tag='reconNVA4',state='pinned',dead=0,x=10,y=20,rotation=0,flagged=10,weapon=gun}
  local p={deployedTroops={s}}
  local sw=V.hidePinnedGuns(p)
  assert(#sw==1 and gun.tag=='ak47ReconPin') gun.tag=sw[1][2]
  drawn={} V.drawPinned(p)
  assert(drawn[1][1]==V.flat.reconNVA4 and drawn[#drawn][1]==V.flat.reconNVA4)
  -- the carry stands in for the carrier and gives him back
  local time=0
  love.timer={getTime=function() return time end}
  for _,f in ipairs({'idle','aim','moving','moving2'}) do _G['reconCarry_'..f]=img(f,128,128) end
  local c={tag='allied',state='idle',dead=0,onFire=0,x=0,y=0,targetx=0,targety=0,reconCarry={},rotation=1}
  p={deployedTroops={c,{tag='allied',state='idle',x=5,y=5}}}
  local function look() local h=MED.hideCarriers(p) local i=_G[c.tag..'_'..c.state] drawn={} MED.drawWorld(p) assert(#drawn>=1 and drawn[#drawn][1]==i) MED.showCarriers(h)
    assert(c.tag=='allied' and not c.reconCarryDrawn and #h==1) return i.name end
  assert(look()=='idle') c.targetx=100 assert(look()=='moving') time=.23 assert(look()=='moving2')
  c.state='fire' assert(look()=='aim')
  c.tag,c.reconPistolMode,c.reconPistolTag='reconP',true,'x' _G.reconPTop_x=img('pistol')
  local h=MED.hideCarriers(p) drawn={} MED.drawWorld(p) assert(#drawn==2 and drawn[1][1].name=='pistol') MED.showCarriers(h) assert(c.tag=='reconP')
  c.onFire=1 assert(#MED.hideCarriers(p)==0 and c.tag=='reconP') drawn={} MED.drawWorld(p) assert(#drawn==0)
  love.graphics,love.image,love.timer=saved.g,saved.i,saved.t
  for k in pairs(_G) do if type(k)=='string' and (k:match('^axis_') or k:match('^reconMen_') or k:match('^reconCarry_')) then _G[k]=nil end end
  print('Uniform tests passed')
end
