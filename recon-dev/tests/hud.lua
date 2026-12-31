do
  local oldFont,oldText,oldDraw=font,outlinedText,squad.drawItem
  local items,keys,labels={},{},{}
  font=function() return {} end
  outlinedText=function(g,label) labels[label]=true end
  squad.drawItem=function(g,it) items[it.id]=true end
  local g={push=function()end,pop=function()end,translate=function()end,scale=function()end,setColor=function()end,rectangle=function()end,setFont=function()end,
    printf=function(key) assert(key) keys[key]=true end}
  local a={selected=true, faction='allied', playerControlled=1, radio=1, reconKnife=true, reconMed={dressing=3,iv=3,morphine=3,firstaid=3}, frags=3, smoke=0}
  local b={selected=true, faction='allied', playerControlled=1, radio=1, bazooka=1,reconFilm=10,reconHE40=8,reconBarKit={lens=1,beret=1,sandals=1,scope=1,eod=1}, smoke=2,reconC4=2,reconMines=1}
  local counts={}
  squad.barCounts(a,counts)
  squad.barCounts(b,counts)
  assert(counts.radio==2 and counts.knife==1 and counts.frag==3 and counts.smoke==2 and counts.mine==1 and counts.c4==2)
  squad.drawKitBar(g,{deployedTroops={a,b}})
  for _,it in ipairs(squad.ITEMS) do assert(items[it.id]) end
  assert(keys.V and labels.x8 and keys.X and keys.P and labels.x10 and keys.G and keys.C and keys.B and labels.x2)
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
  RADIO.battery,RADIO.mode=battery,mode
  RADIO.open,RADIO.channel,RADIO.sp=oldOpen,oldChannel,oldSp
  inkFont,font,outlinedText,love.mouse=oldInk,oldFont,oldText,oldMouse
  print('Radio label and hit area tests passed')
end
