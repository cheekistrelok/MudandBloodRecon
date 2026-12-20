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
local D=squad.DECK
love.math.newRandomGenerator=function() return {random=function(_,lo,hi) return math.random(lo,hi) end} end
local snapshot
local ser=assert(loadfile('../../../mnb/includes/ser.lua'))()
squad.SAVE.save=function() snapshot=assert(loadstring(ser(squad.SAVE.gather(prof))))() end
local function add(id,t)
 prof.reconHand=prof.reconHand or {}
 table.insert(prof.reconHand,{id=id,rarity=t})
 return squad.useHandCard(prof,#prof.reconHand)
end
for tier=1,5 do
 for id,v in pairs({rangeDay=tier*3,jungleTraining=tier*5,airSuperiority=tier*15,layLow=tier*5,
     opportunities=tier,hearts=tier,market=tier,defector=100+tier*100}) do
   assert(squad.handCard({id=id,rarity=tier}).reward==v,id)
 end
end
prof.reconHeat=12
assert(add('layLow',2) and prof.reconHeat==2)
assert(add('layLow',1) and snapshot.reconHeat==0)
assert(not add('layLow',1) and #prof.reconHand==1)
assert(not add('hearts',1))
for i,row in ipairs(squad.STRAT) do squad.STRAT.change(prof,row[1],i) end
assert(add('hearts',3))
for i,row in ipairs(squad.STRAT) do assert(squad.STRAT.value(row[1],prof)==math.max(i-3,0)) end
local board=BOARD.get(prof)
local before=#board.missions
assert(add('opportunities',5) and #board.missions==before+5)
local normal=love.math.random
local used=prof.reconMissionUsed
local n=#board.missions
local function firstSpot(lo,hi)
 if lo then return lo end
 return 0.5
end
love.math.random=firstSpot
assert(not add('opportunities',2))
assert(#board.missions==n and prof.reconMissionUsed==used and prof.reconHand[#prof.reconHand].id=='opportunities')
love.math.random=function() return 1 end
local hand=#prof.reconHand
assert(add('market',5) and #D.drawn==5 and D.tab==4)
assert(prof.reconUnlocks.ak47 and #prof.reconHand==hand+4 and D.drawn[2].id=='intel')
love.math.random=normal
D.click(prof,'tab1')
ref.skill,ref.speed=20,100
a.skill,a.speed=20,100
assert(add('rangeDay',2) and add('rangeDay',3) and add('jungleTraining',5))
assert(add('airSuperiority',3) and add('defector',1) and add('defector',5))
prof=snapshot session.profile=prof
D.deploy(prof,p)
assert(a.skill==35 and a.speed==125 and ref.skill==20 and ref.speed==100)
for _,key in ipairs({'cobra','bird','fast','spectre'}) do
 assert(RADIO.turnaround(key):find('66 minutes') and RADIO.cooldowns[key]==66)
end
assert(not prof.reconNextCards)
function createAlliedSoldier(t) t.weapon={} t.dead=0 end
function weaponCreator(w,id) w.tag=id end
local G=squad.Guides
a.reconAboard='insert'
G.update(p,1) assert(not session.guides)
a.reconAboard=nil
G.update(p,1)
assert(#session.guides==2 and #session.refs==1 and #p.deployedTroops==3)
local b,c=unpack(session.guides)
assert(b.skill==10 and c.skill==30 and b.weapon.tag=='ak47' and c.playerControlled==0)
assert(#squad.VC.alive(p)==1)
local vc={tag='reconLFVC',health=50,x=a.x+450,y=a.y,dead=0,faction='enemy'}
table.insert(p.deployedTroops,vc)
local track=squad.EnemyTracks.add(p,vc)
local trap=squad.SPOT.register({kind='punji',x=vc.x,y=vc.y},{kind='trap'})
R.traps={trap}
squad.VC.sees=function()return false end
G.update(p,1) assert(not track.spotted and not trap.spotted and not vc.flagged)
squad.VC.sees=function()return true end
c.health=1 G.update(p,1) assert(not track.spotted and not trap.spotted and not vc.flagged)
c.health=100 G.update(p,1)
assert(track.searched and track.report and track.unitKnown and track.ageKnown and track.sizeKnown)
assert(trap.spotted and vc.flagged==15 and vc.reconSpotted)
local old=b.targetx
a.x=a.x+400
G.update(p,1) assert(b.targetx==old+400)
session={profile=prof,started=true,refs={}}
assert(add('airSuperiority',5) and add('airSuperiority',3))
assert(not add('airSuperiority',1))
D.deploy(prof,p)
assert(RADIO.turnaround('fast'):find('No turnaround') and not RADIO.cooldowns.fast)
session={profile=prof}
RADIO.turnaround('fast') assert(RADIO.cooldowns.fast==120)
return 'PASS - eight cards, tiers, saves, stacking, draws, guide movement, LOS, identification, cooldowns'
]=],'@extra_cards'))()
