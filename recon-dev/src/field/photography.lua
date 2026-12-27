--@export (none)
-- Equipment frames from DefineSprite_1249. Original bulk and camera capacity.
local Photo={}
squad.PHOTO=Photo
local function gear(id,index,label,bounds,weight,award,description)
  local it={id=id,name=label,sprite='reconGear'..index,crop=bounds,bulk=weight,
    max=1,['ribbon']=award,desc=description,index=#squad.ITEMS+1}
  if award then it.stats={{'Ribbon',squad.RIB.byID[award].name}}
  else it.key='P' it.stats={{'Film','10 exposures'},{'Frame','300 x 200 px'}} end
  squad.ITEMS[it.index],squad.ITEM[id]=it,it
end
gear('camera',3,'Camera',{16,22,34,29},1,nil,
  'Press P or click the camera. Left-click to shoot. Only the best frame counts, adding 10% XP per visible living enemy or intact military asset. Right-click to stow.')
gear('lens',14,'Quick Lens',{12,17,43,22},3,7,
  'Quick Acquisition Lens. Equip with a camera on the same Ranger for ten times faster refocusing.')
gear('beret',18,'Green Beret',{19,29,29,15},0,11,
  'The wearer has an extra 10% chance to avoid making noise or leaving a track when moving.')
gear('sandals',20,'Ho Chi Minh Sandals',{16,15,37,37},2,14,
  'Leave no tracks and move 15% faster. Other Rangers still leave tracks.')
gear('scope',28,'Starlight Scope',{9,21,49,23},10,16,
  'AN/PVS-2. While stationary the wearer spots enemies at daytime range in darkness.')
gear('eod',31,'EOD Kit',{16,10,44,42},3,17,
  'Adds 15 percentage points to the chance of disarming a pressure switch mine.')
function Photo.equip(s,d)
  local p=session and session.profile or currentPlayer()
  s.reconFilm=squad.kitCount(d,'camera')*10
  for _,id in ipairs({'lens','beret','sandals','scope','eod'}) do
    s.reconBarKit[id]=squad.RIB.has(p,squad.ITEM[id].ribbon) and squad.kitCount(d,id) or 0
  end
  if s.reconBarKit.sandals>0 and s.speed then s.speed=s.speed*1.15 end
  s.reconSilentOps=squad.RIB.has(p,6)
end
function Photo.wears(s,id)
  return s.reconBarKit and num(s.reconBarKit[id],0)>0
end
local function usable(s)
  return s and s.selected and squad.MED.able(s) and num(s.pinned,0)==0 and num(s.onFire,0)<1 and num(s.reconFilm,0)>0
end
function Photo.hit(mx,my)
  local b=session.cameraBox
  return b and session.started and not RADIO.FAST.aiming()
    and inRect(mx,my,b.x,b.y,b.size,b.size)
end
function Photo.arm(p)
  if session.camera then session.camera=nil return end
  for _,s in ipairs(p.deployedTroops or {}) do
    if usable(s) then
      squad.MED.cancel()
      session.camera={user=s,focus=true,time=0}
      playSound('reconCameraDeploy')
      R.topNote('Camera ready. Left-click to shoot. Right-click to stow.')
      return
    end
  end
  R.topNote('Select a ready Ranger carrying a camera with film.')
end
local military={bunker=true,cache=true,food=true,gas=true,camp=true,relay=true,defpos=true,
  trench=true,hvtClue=true,hvtCache=true,hvtRadio=true,site=true,sandbags=true,sandBagWall=true,
  generator=true,commandTable=true,barrel1=true,barrel2=true,crateAmmo=true,stretcher=true,tentage=true}
function Photo.asset(s) return military[s.kind] and (not (s.def and s.def.grouped) or R.objective and R.objective.kind=='attack') end
Photo.halfW,Photo.halfH=150,100
function Photo.count(p,x,y)
  local n,seen=0,{}
  local function count(t)
    if not seen[t] and t.x and t.y and math.abs(x-t.x)<=Photo.halfW and math.abs(y-t.y)<=Photo.halfH then
      seen[t]=true
      n=n+1
    end
  end
  for _,t in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(t) and num(t.dead,0)==0 and num(t.health,0)>0 and num(t.flagged,0)>0 then count(t) end
  end
  for _,s in ipairs(squad.STRUCT.live) do
    if s.spotted and not s.destroyed and Photo.asset(s) then count(s) end
  end
  local truck=squad.BTR.visible()
  if truck then count(truck) end
  local z=squad.HVT.zsu
  if z and not z.dead and num(z.seenT,0)>0 then count(z) end
  local q=squad.OPS.main
  if q and q.site and not q.site.destroyed and q.site.spotted and (q.kind=='wire' or q.kind=='drop' or q.kind=='pow') then count(q.site) end
  return n
end
-- The preview and shutter share the same clamped, zoom-aware rectangle.
function Photo.frame(p,mx,my)
  local w,h=Photo.halfW*ZOOM.z,Photo.halfH*ZOOM.z
  local cx,cy=clamp(mx,w+6,1274-w),clamp(my,h+34,648-h)
  local x,y=squad.VC.mouseWorld(p,cx,cy)
  return x,y,cx-w,cy-h,w*2,h*2
end
function Photo.update(p,dt)
  local c=session.camera
  if not c or pause==1 then return end
  if not usable(c.user) or RADIO.FAST.aiming() then session.camera=nil return end
  c.time=math.max(0,c.time-dt)
  c.focus=c.time<=0
end
function Photo.click(p,mx,my,button)
  local c=session.camera
  if button~=1 or not usable(c.user) then session.camera=nil return end
  local m=R.mission
  if not c.focus or not m then return end
  local x,y=Photo.frame(p,mx,my)
  local n=Photo.count(p,x,y)
  m.bestPhoto=math.max(num(m.bestPhoto,0),n)
  c.user.reconFilm=c.user.reconFilm-1
  playSound('reconCameraClick')
  R.topNote(string.format('Photo taken: %d targets    Best shot: +%d%% XP    Film left: %d',n,m.bestPhoto*10,c.user.reconFilm))
  c.focus,c.time=false,Photo.wears(c.user,'lens') and .01 or .10
  if c.user.reconFilm==0 then session.camera=nil end
end
function Photo.draw(g,p)
  local c=session.camera
  local wx,wy,x,y,w,h=Photo.frame(p,love.mouse.getPosition())
  local n=Photo.count(p,wx,wy)
  local best=num(R.mission and R.mission.bestPhoto,0)
  local cx,cy=x+w/2,y+h/2
  g.push('all')
  g.setColor(.02,.035,.018,.56)
  g.rectangle('fill',0,0,1280,y)
  g.rectangle('fill',0,y+h,1280,720-y-h)
  g.rectangle('fill',0,y,x,h)
  g.rectangle('fill',x+w,y,1280-x-w,h)
  g.setLineWidth(1)
  g.setColor(.96,.97,.79,.38)
  g.rectangle('line',x,y,w,h)
  for i=1,2 do
    g.line(x+w*i/3,y,x+w*i/3,y+h)
    g.line(x,y+h*i/3,x+w,y+h*i/3)
  end
  if not c.focus then g.setColor(1,1,.9,.5) g.rectangle('fill',x,y,w,h) end
  local k=math.min(23,h*.21)
  for pass=1,2 do
    if pass==1 then g.setLineWidth(5) g.setColor(0,0,0,.82)
    else g.setLineWidth(2) g.setColor(.99,.96,.79,1) end
    for i=0,1 do for j=0,1 do
      local a,b=x+i*w,y+j*h
      g.line(a+(1-i*2)*k,b,a,b,a,b+(1-j*2)*k)
    end end
    g.circle('line',cx,cy,math.min(12,h*.17))
    g.line(cx-4,cy,cx+4,cy) g.line(cx,cy-4,cx,cy+4)
  end
  local bx=clamp(cx-158,4,960)
  g.setColor(.055,.068,.048,.97)
  g.rectangle('fill',bx,y-29,316,24)
  g.setFont(font(14))
  g.setColor(.97,.91,.7,1)
  g.print(string.format('FILM  %02d',c.user.reconFilm),bx+9,y-26)
  g.printf('BEST  +'..best*10 ..'%',bx+198,y-26,108,'right')
  g.setColor(.62,1,.5,1)
  g.printf(c.focus and ('TARGETS  '..n) or 'WINDING',bx+87,y-26,130,'center')
  outlinedText(g,'LMB  Shoot     RMB  Stow',bx,y+h+7,316,'center',1,1,.85,1)
  g.pop()
end
