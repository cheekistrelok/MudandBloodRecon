local function read(path)
  local f=assert(io.open(path,'rb'))
  local s=f:read('*a') f:close()
  return s
end
love={run=function()end,graphics={}}
local src=read('../Recon/recon.lua')
local helper=assert(src:match('(local missingGroundArt.-)\nfunction install%('))
local logs={}
local log=function(t) logs[#logs+1]=t end
assert(loadstring('local log=...\n'..helper))(log)
local calls=0
local img={getWidth=function()return 16 end,getHeight=function()return 20 end}
love.graphics.draw=function(tex,x,y,rot,sx,sy,ox,oy)
 assert(tex==img and x==80 and y==60 and rot==.4 and sx==1.2 and sy==1.2 and ox==8 and oy==10)
 calls=calls+1
end
local function deco(name)return {name=name,x=80,y=60,rotation=.4,size=12} end
valid=img
player={deco={deco('valid'),deco('gone'),deco('valid'),deco(nil),deco('valid')}}
local rules=read('../Recon/qm.toml')
local template=assert(rules:match('id = "recon_ground_guard_drawFiles".-payload = '.."'''(.-)'''"))
for _,sprite in ipairs({'_G[player.deco[n].name]', 'frame'}) do
 local original='love.graphics.draw('..sprite..',80,60,.4,1.2,1.2,'..sprite..':getWidth()/2,'..sprite..':getHeight()/2)'
 local patch=template:gsub('%${sprite}',sprite):gsub('%${draw}',original)
 local function renderer(line)return assert(loadstring('for n=1,#player.deco do local frame=_G[player.deco[n].name]\n'..line..'\nend')) end
 local ok,err=pcall(renderer(original))
 assert(not ok and err:find('nil value'))
 local draw=renderer(patch)
 calls=0
 draw() draw()
 assert(calls==6 and #logs==2)
 gone=img
 draw()
 assert(calls==10)
 gone=nil
end
return 'PASS - reproduced crash in both renderers, skipped missing names, retained valid draws and recovered restored sprite'
