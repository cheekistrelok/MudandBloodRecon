-- Run this directory with LOVE to bake rescue frames from both Modular Soldiers sheets.
local g=love.graphics
local root=love.filesystem.getSource()..'/'
local function load(path)
  local f=assert(io.open(root..path,'rb'))
  local bytes=f:read('*a') f:close()
  local sheet=g.newImage(love.filesystem.newFileData(bytes,path))
  sheet:setFilter('nearest','nearest') -- keep template borders out of each quad
  return sheet
end
local function part(im,x,y,w,h)
  local q=g.newQuad(x,y,w,h,im:getDimensions())
  return function(a,b,r,s,t)
    g.draw(im,q,a,b,r or 0,s or 1,t or s or 1,w/2,h/2)
  end
end
local function limb(piece,x,y,u,v,length)
  local dx,dy=u-x,v-y
  piece((x+u)/2,(y+v)/2,math.atan2(-dx,dy),1,(math.sqrt(dx*dx+dy*dy)+7)/length)
end
local function bake(name,w,h,draw)
  local cv=g.newCanvas(w*3,h*3,{mipmaps='auto'})
  g.push('all')
  g.setCanvas(cv) g.clear(0,0,0,0) g.scale(3) g.translate(w/2,h/2)
  draw()
  g.pop()
  local out=g.newCanvas(w,h)
  g.push('all') g.setCanvas(out) g.clear(0,0,0,0)
  g.setBlendMode('alpha','premultiplied')
  cv:setMipmapFilter('linear') g.draw(cv,0,0,0,1/3)
  g.pop()
  local data=out:newImageData()
  data:mapPixel(function(_,_,r,b,c,a)
    if a==0 then return 0,0,0,0 end
    return r/a,b/a,c/a,a
  end)
  local f=assert(io.open(root..'../../../Recon/assets/sprites/reconPOW_'..name..'.png','wb'))
  f:write(data:encode('png'):getString()) f:close()
end
local function build()
  local pow,ra=load('parts_POW.png'),load('../lrrp_parts.png')
  local head=part(pow,13,30,23,29)
  local torso=part(pow,118,31,46,38)
  local arm=part(pow,438,31,16,37)
  local fore=part(pow,120,129,17,36)
  local hand=part(pow,331,129,18,18)
  local foot=part(pow,225,281,29,30)
  local thigh=part(pow,225,199,25,49)
  local shin=part(pow,331,198,23,20)
  local palm=part(pow,14,199,23,22)
  local face=part(pow,42,359,23,27)
  local chest=part(pow,40,385,31,38)
  local body=part(ra,117,30,48,43)
  local helmet=part(ra,12,29,26,30)
  local sleeve=part(ra,437,30,18,38)
  local cuff=part(ra,118,132,19,38)
  local fist=part(ra,330,131,19,21)
  local boot=part(ra,225,288,30,32)
  local function arms(upper,lower,x,y,u,v,a,b)
    limb(upper,x,y,u,v,31)
    limb(lower,u,v,a,b,30)
  end
  bake('dead',94,116,function() part(pow,10,359,94,116)(0,0) end)
  for _,frame in ipairs({'idle','moving','moving2','aim'}) do
    local k=frame=='moving' and 1 or frame=='moving2' and -1 or 0
    local h=k*2.4
    if frame~='aim' then
      bake(frame,72,76,function()
        -- Foreshorten relaxed arms from above. Swing opposite the leading foot.
        if k~=0 then
          limb(shin,8*k,3,8*k,15,19)
          foot(8*k,16,-math.pi/2,.65,k*.65)
        end
        for side=-1,1,2 do
          local swing=-side*k
          local elbow=-5+swing*5
          local wrist=6+swing*10
          limb(arm,side*16,-9+swing*2,side*22,elbow,31)
          limb(fore,side*22,elbow,side*21,wrist,30)
          hand(side*20,wrist+2,-side*.2,.78)
        end
        torso(0,-2,k*.13)
        head(0,5,k*.045,1.11)
      end)
    end
    bake('carry_'..frame,128,128,function()
      if k~=0 then boot(11*k,19,0,-k,1) end
      local aim=frame=='aim'
      local hx,hy=aim and -9 or -12,aim and 16 or 9
      arms(sleeve,cuff,-18,-8,-24,aim and 11 or 4,hx,hy)
      arms(sleeve,cuff,18,-8,28,5,24,-8)
      body(0,0,h*.01)
      -- Fold the casualty over the Ranger's shoulders. Only the ends of the
      -- hanging limbs project beyond his torso when seen from directly above.
      arms(arm,fore,-17,-24,-29,-30,-39,-23-h*.6)
      palm(-41,-22-h*.6,1.2,-1,1)
      for i=0,1 do
        local x,y=36-i*3,-21+15*i+h*.3
        local fx,fy=45-i*8,-5+18*i+h
        limb(thigh,9,-22+i*11,x,y,44)
        limb(shin,x,y,fx,fy,19)
        foot(fx,fy,-.3,i==0 and .76 or -.76,.76)
      end
      arms(arm,fore,-18,-8,-34,2,-34,17-h)
      palm(-34,20-h,-.1)
      chest(-4,-16,-math.pi/2+h*.018,1,1.06)
      face(-30,-16-h*.2,-1.29)
      limb(cuff,27,3,22,-13,31)
      fist(22,-14,2.6)
      helmet(1,6,-.04-h*.01)
      fist(hx,hy)
    end)
  end
end
function love.load()
  local ok,err=xpcall(build,debug.traceback)
  if not ok then print(err) end
  love.event.quit(ok and 0 or 1)
end
