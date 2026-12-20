local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
local code=assert(src:match("(  local menu = rawget%(_G, 'MainMenu'%).-)%s+%-%- main menu: the table"))
local home,art=true,true
local env=setmetatable({
  desk={},player={},SCENE_H=672,buttons={},
  onMainMenu=function()return home end, deskReady=function()return art end,
  font=function()end, inRect=function()return false end,
  Button={new=function(x,y,w,h,id)return {Y=y,label=id} end},
},{__index=_G})
env._G=env
local labels={}
env.love={mouse={getPosition=function()return 0,0 end},graphics=setmetatable({
  printf=function(label)table.insert(labels,label)end
},{__index=function()return function()end end})}
local init=setfenv(assert(loadstring(code)),env)
init() -- 0.5.3b
local calls=0
local function native() calls=calls+1 end
local m={draw=native,buttons=native,keypressed=native}
env.MainMenu=m
init()
m.buttons() m.draw()
assert(m.keypressed('return') and calls==0)
assert(table.concat(labels,',')=='Quit,Mods')
assert(#env.buttons==2 and env.buttons[1].label=='pause_yes' and env.buttons[2].label=='menu_mods')
env.buttons={} env.desk.screen='career'
m.buttons() m.draw()
assert(#env.buttons==0 and #labels==2)
home=false
m.buttons() m.draw() m.keypressed('return')
home=true art=false
m.buttons() m.draw() m.keypressed('return')
assert(calls==6)
return 'PASS - legacy menu, 1.0 footer, hidden buttons, keyboard, subpages and missing art fallback'
