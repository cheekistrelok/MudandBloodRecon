-- Exercise the packaged mod through the dispatched right mouse button.
love={run=function()return function()end end,math={random=math.random},graphics={},
  audio={stop=function()end},timer={getTime=os.clock},mouse={getPosition=function()return 640,360 end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[

love.handlers={wheelmoved=function()error('wheel forwarded')end}
love.run()
session={started=true}
RADIO.reset()
local calls=0
font=function() return {getHeight=function() return 14 end,getWrap=function(_,s)
 calls=calls+1 return 80,{s,s..'b'} end} end
RADIO.open,RADIO.logOpen=true,true
local wheel=love.handlers.wheelmoved
wheel(0,1)
assert(not RADIO.logFirst)
for i=1,30 do RADIO.lines[i]='msg'..i end
local rows,first,tail,n=RADIO.logPage()
assert(#rows==60 and first==tail and tail==61-n and calls==30)
wheel(0,1)
assert(RADIO.logFirst==tail-3)
RADIO.lines[31]='incoming'
RADIO.logPage()
assert(calls==31 and RADIO.logFirst==tail-3)
wheel(0,100)
assert(RADIO.logFirst==1)
wheel(0,-100)
assert(not RADIO.logFirst)
RADIO.reset()
assert(not RADIO.logCache and not RADIO.logFirst)
return 'PASS - comm log wheel, wrapping, live traffic and limits'
]=],'@comm_log'))()
