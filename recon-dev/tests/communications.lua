love={run=function()end,math={random=math.random},timer={getTime=os.clock},graphics={},audio={stop=function()end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
local a={x=1800,y=1900,name='Allen',playerControlled=1,health=100,dead=0,reconRadio=1,faction='allied',reconSkills={}}
local p={deployedTroops={a}}
local ref={name='Allen'}
local prof={reconRoster={ref},reconIntel=50}
player=p
session={profile=prof,refs={{field=a,ref=ref}},globals={},started=true}
squad.SPOT.reset()
R.mission={time=0,quiet=0,coverN=31,vcKills=1,squadSpotted=false}
R.objective={kind='recon',goal=30}
squad.OPS.main=R.objective
R.signalMod=100
CLOCK.start(23)
RADIO.reset() RADIO.mode=2
local function call(channel,index)
 RADIO.channel=channel
 RADIO.call(p,RADIO.opts(RADIO.channels[channel])[index])
 if RADIO.busy then RADIO.resolve(p) end
 return RADIO.popup.answer
end
assert(RADIO.channels[1].options[2].call=='sitrep' and RADIO.channels[1].options[3].call=='contact')
local texts={}
for i=1,10 do
 call(1,2)
 local l=RADIO.popup.call
 assert(l:find('31 percent') and l:find('Recce') and l:lower():find('kill card'))
 texts[l]=true
end
assert(next(texts,next(texts))~=nil)
R.mission.squadSpotted=true R.mission.coverN=11
assert(not squad.OPS.assess(p,R.objective,session.refs))
call(1,2)
assert(RADIO.popup.call:find('11 percent') and RADIO.popup.call:find('30 percent'))
R.signalMod=-100
call(4,1)
assert(not RADIO.cooldowns.bird)
R.signalMod=100
call(3,2)
assert(not RADIO.cooldowns.spectre)
RADIO.sp.coords='A1'
assert(call(3,2):find('two hours') and RADIO.cooldowns.spectre==120)
-- A stalled frame must not empty the Spectre salvo or truncate it.
local fired=0
function createExplosion(tag,x,y)
  assert(RADIO.spectreShell and x>=0 and x<=R.mapW/SECTORS and y>=0 and y<=R.mapH/SECTORS)
  fired=fired+1
end
local st=RADIO.strike
local delay=st.t
pause=1 RADIO.update(p,6.109) pause=0
assert(st.t==delay and fired==0)
for i=1,delay*60 do RADIO.updateStrike(p,1/60) end
assert(fired==0)
RADIO.updateStrike(p,6.109) assert(fired==1)
RADIO.updateStrike(p,6.300) assert(fired==2)
for i=1,600 do
  local n=fired
  RADIO.updateStrike(p,1/60)
  assert(fired-n<=1)
end
assert(fired==90 and not RADIO.strike)
st.t,st.rounds,st.acc=0,90,0
RADIO.strike=st
for i=1,600 do
  RADIO.updateStrike(p,1/60)
  assert(fired==90+math.floor(i*9/60))
end
assert(not RADIO.strike and not RADIO.spectreShell)
assert(QM_ReconBlastSkip({x=401,y=50},0,0,200))
assert(not QM_ReconBlastSkip({x=399,y=0},0,0,200))
assert(QM_ReconBlastSkip({reconJungle=true},0,0,200))
assert(call(4,1):find('two hours') and RADIO.cooldowns.bird==120)
assert(call(5,1):find('two hours') and RADIO.cooldowns.fast==120)
local b=RADIO.battery
assert(call(5,2):find('2 hours') and RADIO.battery==b)
pause=1 CLOCK.update(p,100) assert(RADIO.cooldowns.fast==120)
pause=0 CLOCK.update(p,1)
assert(R.clockMin==1381 and RADIO.cooldowns.fast==119)
CLOCK.update(p,59)
assert(R.clockMin==0 and call(4,1):find('1 hour'))
assert(call(3,2):find('1 hour'))
CLOCK.update(p,59) assert(call(5,2):find('1 minute'))
CLOCK.update(p,1) assert(not next(RADIO.cooldowns))
RADIO.air=nil
assert(call(5,3):find('two hours') and not RADIO.cooldowns.spectre)
RADIO.reset() assert(not next(RADIO.cooldowns))
requestLeave() assert(session.confirmLeave and not pendingLeave)
R.leaveDecision('stay') assert(not session.confirmLeave and not pendingLeave)
requestLeave() R.leaveDecision('leave')
assert(session.aborted and pendingLeave)
squad.MEMO.afterMission=function() end
squad.passDay=function() end
a.reconEvacuated=true R.mission.coverN=42 R.mission.squadSpotted=false
leave()
assert(ref.reconMIA and ref.dead==1 and not REPORT.pending.success and not REPORT.pending.card)
assert(REPORT.pending.soldiers[1].status=='MIA')
return 'PASS - SITREP, separate cooldowns, midnight, pause, Leave Recon confirmation and MIA debrief'
]=],'@communications'))()
