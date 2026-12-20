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
local D,C=squad.DECK,RADIO.COBRA
R.signalMod=0
R.mainLZ={x=1800,y=1900}
local saved
squad.SAVE.save=function() saved=squad.SAVE.gather(prof) end
for tier=1,5 do
 for id,v in pairs({cobra=tier,priority=5+tier*10,payoff=1+tier*0.5}) do
  assert(squad.handCard({id=id,rarity=tier}).reward==v)
 end
end
prof.reconHand={{id='cobra',rarity=5},{id='priority',rarity=1},{id='payoff',rarity=1},{id='payoff',rarity=2}}
for i=1,4 do assert(squad.useHandCard(prof,1)) end
assert(#saved.reconNextCards==4)
assert(RADIO.chance(p)==50)
D.deploy(prof,p)
assert(not saved.reconNextCards and session.cardXP==3 and RADIO.chance(p)==65)
RADIO.channel=1
RADIO.call(p,RADIO.opts(RADIO.channels[1])[1])
assert(RADIO.busy.chance==65) RADIO.resolve(p)
RADIO.power='high' assert(RADIO.chance(p)==75)
session.radioPriority=55 assert(RADIO.chance(p)==100)
local info={kills=2,photo=3,refs={{field={reconMedals={6}}}}}
local normal=REPORT.xpFor({},info,true)
info.cardXP=session.cardXP
local xp=REPORT.xpFor({},info,true)
assert(xp.total==normal.total*3 and xp.lines[#xp.lines][2]==2*normal.total)
assert(xp.lines[#xp.lines-1][1]:find('Meritorious'))
assert(#RADIO.escorts==5 and not RADIO.cobra and not RADIO.cooldowns.cobra)
local group=RADIO.escorts
for i,b in ipairs(group) do
 assert(b.active and b.left==120 and b.x==0 and b.eta==0)
 if i>1 then assert(group[i-1].y~=b.y) end
end
pause=1 RADIO.update(p,1) pause=0 assert(group[1].left==120)
call(6,1)
assert(RADIO.cobra and RADIO.cooldowns.cobra==120)
local vc={tag='reconLFVC',x=2120,y=1900,health=50,dead=0,faction='enemy',flagged=25,vc={mode='flee'}}
p.deployedTroops[2]=vc
p.particles={}
local guns,rockets=0,0
function createExplosion(tag) assert(tag=='flakExplosion') guns=guns+1 end
function fliegering() rockets=rockets+1 end
function addParticle() end
C.mark(a.x,a.y)
for i=1,2000 do C.update(p,.05) end
for _,b in ipairs(group) do assert(b.runs>=2 and b.active) end
assert(rockets>0 and guns>0 and RADIO.cobra.active)
for i=1,400 do C.update(p,.05) end
for _,b in ipairs(group) do assert(b.exit) end
for i=1,360 do C.update(p,.05) end
assert(not RADIO.escorts and RADIO.cobra and RADIO.cobraMarks)
for i=1,1000 do C.update(p,.05) end
assert(not RADIO.cobra and not RADIO.cobraMarks)
session={profile=prof,started=true}
RADIO.reset()
assert(RADIO.chance(p)==50 and not session.cardXP)
return 'PASS - all tiers, priority roll and cap, stacked XP, five escorts plus radio Cobra, reset'
]=],'@mission_cards'))()
