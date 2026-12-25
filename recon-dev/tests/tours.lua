love={run=function()return function()end end,math={random=math.random},timer={getTime=os.clock},graphics={},audio={stop=function()end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[

love.mouse={getPosition=function()return 410,642 end}
love.update=function()end
love.run()
onMainMenu=function()return true end
deskReady=function()return true end
desk.wasOpen=true
local memo=squad.MEMO
do
  local fresh={}
  memo.check(fresh)
  assert(fresh.reconIntel==0 and #fresh.reconMemos==2)
  assert(fresh.reconMemos[1].kind=='welcome' and fresh.reconMemos[2].kind=='firstPatrol')
  table.remove(fresh.reconMemos,1)
  fresh.reconIntel=12
  memo.check(fresh)
  assert(fresh.reconIntel==12 and #fresh.reconMemos==1 and fresh.reconMemos[1].kind=='firstPatrol')
  local veteran={reconCareer={patrols=3},reconIntel=75}
  memo.check(veteran)
  assert(veteran.reconIntel==75 and not memo.waiting(veteran))
end
local save=squad.SAVE
local serialize=assert(loadfile('../../../mnb/includes/ser.lua'))()
save.tick=function()end
local disk
save.save=function()return true end
local roll,draws=0,0
love.math.random=function(lo,hi)
  if lo==0 and hi==99 then draws=draws+1 return roll end
  return hi or .95
end
for merit=0,100 do
  local count=0
  for value=0,99 do
    roll=value
    if memo.reviewTour({reconDays=0,reconMerit=merit}).approved then count=count+1 end
  end
  assert(count==merit)
end
local p={vanilla=42,reconCareer={name='Miller',rank=4,patrols=8},reconDays=1,reconMerit=54,
  reconRoster={{name='Allen',dead=0,health=77,reconJoinDay=20,reconMedals={1}}},reconIntel=86,reconMemoInit=true}
player=p
save.save=function()disk=serialize(save.gather(player)) return true end
memo.passDay=function()end
roll,draws=54,0
memo.addMerit(p,1)
squad.passDay(p)
assert(p.reconDays==0 and p.reconTourDecision.approved and draws==1)
local hp=p.reconRoster[1].health
squad.passDay(p)
assert(p.reconRoster[1].health==hp and draws==1)
roll=99
player=assert(loadstring(disk))()
p=player
local ranger=p.reconRoster[1]
desk.screen='report'
REPORT.update=function()end
love.update(.01)
assert(desk.screen=='report')
desk.screen='killcard'
REPORT.kcUpdate=function()end
love.update(.01)
assert(desk.screen=='killcard')
desk.screen=nil
love.update(.01)
assert(desk.screen=='tour' and draws==1 and p.reconTourDecision.approved)
love.keypressed('escape')
assert(desk.screen=='tour')
drawWood=function()end
memo.paper={{1,2,.5}}
memo.font=function()return {getWidth=function(_,s)return #s*11 end,getHeight=function()return 25 end} end
local function checkLetter(subject)
  local labels={}
  local g=setmetatable({print=function(s)labels[s]=true end},{__index=function()return function()end end})
  memo.draw(g,player,true)
  assert(labels['EXTENSION OF TOUR '..subject] and labels['[ ] ACKNOWLEDGE'])
end
checkLetter('APPROVED')
local function click(x,y)
  love.mousepressed(x,y,1)
  love.mousereleased(x,y,1)
end
click(450,250)
assert(desk.screen=='tour')
click(410,642)
assert(not desk.screen and p.reconMerit==0 and p.reconDays==365 and squad.career(p).tours==2)
assert(ranger==p.reconRoster[1] and ranger.reconMedals[1]==1 and p.reconIntel==86 and dayIndex()-ranger.reconJoinDay==345)
assert(assert(loadstring(disk))().reconCareer.tours==2)
p.reconDays,p.reconMerit,p.vanilla=0,0,42
love.update(.01)
assert(desk.screen=='tour' and not p.reconTourDecision.approved and p.reconRoster)
checkLetter('DENIED')
click(410,642)
assert(not desk.screen and p.vanilla==42 and not p.reconRoster and not p.reconCareer)
assert(not next(assert(loadstring(disk))()))
return 'PASS - tour odds, reload, debrief order, both letters, roster continuity and reset'
]=],'@tours'))()
