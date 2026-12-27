local g=love.graphics
local root=love.filesystem.getSource()..'/'
local dest=root..'../../../Recon/'
local function save(path,bytes)
  local f=assert(io.open(path,'wb')) f:write(bytes) f:close()
end
local function bake()
  local f=assert(io.open(dest..'recon.lua','rb'))
  local boxes=assert(loadstring(f:read('*a')..'\nreturn squad.MEN.LF'))() f:close()
  local poses=require('poses')
  local sheet=g.newImage('parts_Sappers.png')
  sheet:setFilter('nearest','nearest')
  local function part(x,y,w,h,X,Y,r,s,t)
    local q=g.newQuad(x,y,w,h,sheet:getDimensions())
    g.draw(sheet,q,X,Y,r or 0,s or 1,t or 1,w/2,h/2)
  end
  local function limb(x,y,w,h,a,b,len)
    local dx,dy=b[1]-a[1],b[2]-a[2]
    part(x,y,w,h,(a[1]+b[1])/2,(a[2]+b[2])/2,math.atan2(-dx,dy),1,(math.sqrt(dx*dx+dy*dy)+7)/len)
  end
  local hands={fistSide={222,752},fistDiag={10,587},fistStack={10,809},palm={10,694},grip={116,809},ball={116,531},knob={222,639},reloadReceiver={434,694},reloadMagazine={434,531},reloadGrab={10,639},fistBino={222,531},fistFront={328,587},fistWide={328,809},hook={116,639}}
  local function pose(n)
    if n=='dead' then part(10,359,94,116,0,0) return end
    local flat=n=='flat'
    local p=poses[flat and 'proneAim' or n]
    local h=p.helmet
    local x,y=h[1],h[2]
    if flat then g.translate(-x,17-y) end
    local r=math.rad(p.body and p.body.angle or 0)
    local function arm(side)
      local left=side=='left'
      local a=p[side]
      local dx=left and -18 or 18
      local sh=a.shoulder or {x+dx*math.cos(r)+7*math.sin(r),y+dx*math.sin(r)-7*math.cos(r)}
      local e,b=a.elbow,a.hand
      if flat then e={x+dx*1.55,y+1} b={x+dx*.94,y+14} end
      limb(left and 438 or 14,left and 31 or 128,16,37,sh,e,31)
      limb(left and 120 or 226,129,17,36,flat and e or a.foreFrom or e,b,30)
      local grip=a.grip or {}
      local hand=hands[flat and 'fistStack' or grip.map]
      if hand then part(hand[1]+1,hand[2]+1,19,18,b[1],b[2],math.rad(flat and 90 or a.handAngle or 0))
      elseif not grip.hidden then part(331,129,18,18,b[1],b[2]) end
    end
    if p.legs then
      for side,l in pairs(p.legs) do
        limb(side=='left' and 225 or 13,side=='left' and 199 or 281,25,48,l.hip,l.knee,44)
        limb(331,198,23,20,l.knee,l.foot,14)
        part(225,281,29,30,l.foot[1],l.foot[2],math.atan2(l.foot[2]-l.knee[2],l.foot[1]-l.knee[1]),.8,.8)
      end
    end
    if p.front~='left' then arm('left') end
    if p.front~='right' then arm('right') end
    if p.legs then part(329,29,57,67,x,y-23,r)
    elseif p.gear then part(223,29,57,65,x,y-15,r,p.gearFlip and -1 or 1)
    else part(118,31,46,38,x,y-5,r) end
    part(13,30,23,29,x,y,h[3] and math.rad(h[3]) or r)
    if p.front then arm(p.front) end
  end
  local cv=g.newCanvas(640,384)
  g.setCanvas(cv) g.clear(0,0,0,0)
  for n,b in pairs(boxes) do
    g.push() g.setScissor(unpack(b)) g.translate(b[1]+b[3]/2,b[2]+b[4]/2)
    pose(n) g.pop()
  end
  g.setScissor() g.setCanvas()
  local data=cv:newImageData()
  data:mapPixel(function(_,_,r,g,b,a) if a==0 then return 0,0,0,0 end return r/a,g/a,b/a,a end)
  save(dest..'assets/sprites/reconMen_dc1.png',data:encode('png'):getString())
  local b=boxes.idle
  local photo=love.image.newImageData(b[3],b[4]) photo:paste(data,0,0,unpack(b))
  save(dest..'assets/sprites/reconVC8Stand.png',photo:encode('png'):getString())
  local view=g.newCanvas(396,354)
  g.setCanvas(view) g.clear(.96,.94,.86,1)
  g.setColor(.16,.17,.14,1) g.rectangle('fill',24,24,348,252)
  g.setColor(1,1,1)
  local f=assert(io.open(dest..'assets/sprites/top_vcMosin.png','rb'))
  local gun=g.newImage(love.filesystem.newFileData(f:read('*a'),'gun.png')) f:close()
  local scale=3*74/b[4]
  local img=g.newImage(photo)
  img:setFilter('nearest','nearest') gun:setFilter('nearest','nearest')
  g.draw(gun,180,138,-1.1,scale*2,scale*2,gun:getWidth()/2+2,gun:getHeight()/2)
  g.draw(img,180,138,0,scale,scale,b[3]/2,b[4]/2)
  g.setColor(.16,.17,.14,1)
  g.printf('Dac Cong',g.newFont(29),0,294,396,'center')
  g.setCanvas()
  save(root..'portrait.png',view:newImageData():encode('png'):getString())
end
function love.load()
  local ok,e=pcall(bake)
  if not ok then save(root..'error.txt',tostring(e)) end
  love.event.quit(ok and 0 or 1)
end
