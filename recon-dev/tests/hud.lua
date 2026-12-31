do
  local saved,mouse=player,love.mouse
  local s={x=640,y=360,selected=true,faction='allied',health=100,playerControlled=1}
  player={deployedTroops={s},particles={},reconUnlocks={}}
  love.mouse={getPosition=function() return 640,360 end}
  local mini={reconKit={}}
  assert(not squad.CARD.v40 and squad.addItem(mini,'v40'))
  squad.equip(s,mini)
  assert(s.reconV40==6)
  local oldZoom,oldSound=ZOOM.z,playSound
  ZOOM.z=0.25
  playSound=function() end
  for _,level in ipairs({0,5}) do
    s.reconSkills={Demo=level}
    local limit=1000*(1+level/5)
    s.state='idle'
    love.mouse.getPosition=function() return 640+(limit+1)/4,360 end
    squad.useItem(player,'y')
    assert(s.state=='idle')
    love.mouse.getPosition=function() return 640+(limit-1)/4,360 end
    assert(squad.useItem(player,'y') and s.state=='fragThrow1' and s.grenadeType==1)
  end
  ZOOM.z,playSound=oldZoom,oldSound
  love.mouse.getPosition=function() return 640,360 end
  s.reconSkills={}
  for n=6,1,-1 do
    assert(squad.useItem(player,'y') and s.reconV40==n)
    s.frags=-1
    player.particles={{sprite='frag'}}
    squad.demoThrow(1)
    assert(player.particles[1].sprite=='reconV40Thrown' and s.reconV40==n-1 and s.frags==0)
  end
  local d={reconKit={}}
  assert(squad.CARD.mk3a2.once and not squad.addItem(d,'mk3a2'))
  player.reconUnlocks.mk3a2=true
  assert(squad.addItem(d,'mk3a2') and squad.addItem(d,'mk3a2'))
  squad.equip(s,d)
  assert(s.reconMK3A2==6 and s.frags==0)
  for n=6,1,-1 do
    assert(squad.useItem(player,'h') and s.grenadeType==1 and s.reconMK3A2==n)
    s.frags=s.frags-1 -- native throwFrag
    local t={sprite='frag'}
    player.particles[#player.particles+1]=t
    squad.demoThrow(1)
    assert(s.frags==0 and s.reconMK3A2==n-1 and t.sprite=='reconMK3A2Thrown')
  end
  assert(squad.CARD.m34wp.once and not squad.addItem(d,'m34wp'))
  player.reconUnlocks.m34wp=true
  assert(squad.addItem(d,'m34wp'))
  squad.equip(s,d)
  assert(s.reconM34WP==3 and s.reconMK3A2==6)
  local tension=R.tension
  assert(squad.useItem(player,'j') and s.grenadeType==1)
  s.frags=-1
  player.particles={{sprite='frag'}}
  squad.demoThrow(1)
  assert(player.particles[1].sprite=='reconM34WPThrown' and R.tension==tension)
  assert(s.reconM34WP==2 and s.frags==0 and s.reconMK3A2==6)
  assert(squad.CARD.m7a3cs.once and not squad.addItem(d,'m7a3cs'))
  player.reconUnlocks.m7a3cs=true
  assert(squad.addItem(d,'m7a3cs'))
  squad.equip(s,d)
  for n=3,1,-1 do
    assert(s.reconM7A3CS==n and squad.useItem(player,'u') and s.grenadeType==1)
    s.frags=-1
    player.particles={{sprite='frag'}}
    squad.demoThrow(1)
    assert(player.particles[1].sprite=='reconM7A3CSThrown' and R.tension==tension)
    assert(s.reconM7A3CS==n-1 and s.frags==0 and s.reconM34WP==3 and s.reconMK3A2==6)
  end
  for i=1,#squad.ITEMS do
    local x,y,w,h=SQ.tileRect(i)
    assert(y+h<SQ.KIT_LABEL_Y)
  end
  s.frags=1
  assert(squad.useItem(player,'g'))
  s.frags=0
  player.particles={{sprite='frag'}}
  squad.demoThrow(1)
  assert(s.frags==0 and s.reconMK3A2==6 and s.reconM34WP==3 and player.particles[1].sprite=='frag')
  player,love.mouse=saved,mouse
end
do
  local oldFont,oldText,oldDraw=font,outlinedText,squad.drawItem
  local items,keys,labels={},{},{}
  font=function() return {} end
  outlinedText=function(g,label) labels[label]=true end
  squad.drawItem=function(g,it) items[it.id]=true end
  local g={push=function()end,pop=function()end,translate=function()end,scale=function()end,setColor=function()end,rectangle=function()end,setFont=function()end,
    printf=function(key) assert(key) keys[key]=true end}
  local a={selected=true, faction='allied', playerControlled=1, radio=1, reconKnife=true, reconMed={dressing=3,iv=3,morphine=3,firstaid=3}, frags=3, reconMK3A2=6, reconM34WP=3, reconM7A3CS=3, reconV40=6, smoke=0}
  local b={selected=true, faction='allied', playerControlled=1, radio=1, bazooka=1,reconFilm=10,reconHE40=8,reconBarKit={lens=1,beret=1,sandals=1,scope=1,eod=1}, smoke=2,reconC4=2,reconMines=1}
  local counts={}
  squad.barCounts(a,counts)
  squad.barCounts(b,counts)
  assert(counts.radio==2 and counts.knife==1 and counts.frag==3 and counts.smoke==2 and counts.mine==1 and counts.c4==2)
  squad.drawKitBar(g,{deployedTroops={a,b}})
  for _,it in ipairs(squad.ITEMS) do assert(items[it.id]) end
  assert(keys.Y and counts.v40==6 and keys.U and counts.m7a3cs==3 and keys.J and counts.m34wp==3 and keys.H and counts.mk3a2==6 and keys.V and labels.x8 and keys.X and keys.P and labels.x10 and keys.G and keys.C and keys.B and labels.x2)
  local old=genericMag
  genericMag=newproxy(true)
  getmetatable(genericMag).__index={getDimensions=function()return 50,50 end}
  local calls=0
  g.draw=function(im,x,y,angle,sx,sy,ox,oy)
    assert(sx*9==38 and ox==23 and oy==24.5)
    calls=calls+1
  end
  a.reconMagsLeft=5
  squad.drawKitBar(g,{deployedTroops={a}})
  assert(calls==2 and labels.x5)
  genericMag=old
  font,outlinedText,squad.drawItem=oldFont,oldText,oldDraw
  print('Kit bar tests passed')
end
do
  -- A second frame must redraw every label even with no canvas support.
  local oldInk,oldFont,oldText,oldMouse=inkFont,font,outlinedText,love.mouse
  local oldOpen,oldChannel,oldSp=RADIO.open,RADIO.channel,RADIO.sp
  local function noop() end
  local f={getHeight=function() return 16 end,getWidth=function(_,t) return #t*7 end}
  inkFont=function() return f end
  font,outlinedText=noop,noop
  love.mouse={getPosition=function() return 0,0 end}
  local labels
  local g={push=noop,pop=noop,setColor=noop,setFont=noop,rectangle=noop,
    print=function(t,x,y) labels[#labels+1]={t,x,y} end}
  local battery,mode=RADIO.battery,RADIO.mode
  RADIO.battery,RADIO.mode=100,2
  RADIO.open=true
  local function check()
    local opts=RADIO.opts(RADIO.channels[RADIO.channel])
    for frame=1,2 do
      labels={}
      RADIO.draw(g,{})
      assert(#labels==#opts+1 and #labels[1][1]>0)
      for i,o in ipairs(opts) do
        local line=labels[i+1]
        assert(line[1]=='- '..string.upper(o.text))
        assert(RADIO.hitAt(line[2]+1,line[3]+1)=='opt:'..i)
      end
    end
  end
  for i,ch in ipairs(RADIO.channels) do
    RADIO.channel=i
    RADIO.sp={}
    check()
    if ch.spectre then
      RADIO.sp={stage='letter'}
      check()
      RADIO.sp={stage='number',letter='A'}
      check()
    end
  end
  for _,point in ipairs({
    {59,39,'light'},{191,98,'log'},{158,63,'knobL'},{225,63,'knobR'},
    {142,92,'power'},{97,71,'power'},{105,101,'power'},
    {276,94,'mode'},{250,79,'mode'},{241,89,'mode'},{240,104,'mode'},
    {322,112,'panel'},{191,72,'panel'}
  }) do
    assert(RADIO.hitAt(RADIO.rp(point[1],point[2]))==point[3],point[3])
  end
  local oldBase,oldPower=reconRadio_base,RADIO.power
  reconRadio_base=newproxy(true)
  getmetatable(reconRadio_base).__index={getDimensions=function() return 344,199 end,setFilter=noop}
  local quads,parts=0,{}
  g.newQuad=function(x,y,w,h,sw,sh)
    assert(x+w<=sw and y+h<=sh)
    quads=quads+1
    return x
  end
  g.draw=function(img,q,x,y)
    if img==reconRadio_base then parts[#parts+1]={q,x,y} end
  end
  g.circle=noop
  for pos=1,3 do
    parts={}
    RADIO.power,RADIO.mode=pos==1 and 'normal' or 'high',pos
    RADIO.draw(g,{})
    assert(quads==4 and #parts==4 and parts[2][1]==0)
    assert(parts[3][1]==(pos==1 and 37 or 124) and parts[4][1]==({37,82,124})[pos])
    for i,key in ipairs({'power','mode'}) do
      assert(RADIO.hitAt(parts[i+2][2],parts[i+2][3])==key)
    end
  end
  reconRadio_base,RADIO.power=oldBase,oldPower
  RADIO.battery,RADIO.mode=battery,mode
  RADIO.open,RADIO.channel,RADIO.sp=oldOpen,oldChannel,oldSp
  inkFont,font,outlinedText,love.mouse=oldInk,oldFont,oldText,oldMouse
  print('Radio label and hit area tests passed')
end
