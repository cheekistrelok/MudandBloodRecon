--@export (none)
-- Original career IDs. Frame 1 of Flash sprite 1417 is the empty slot.
local RB={list={},byID={},run=0}
squad.RIB=RB
local function ribbon(id,name,goal,reward,threshold)
  local entry={id=id,name=name,goal=goal,reward=reward,wins=threshold}
  RB.list[#RB.list+1]=entry
  RB.byID[id]=entry
end
local combatReward='+1 base CBT for every Ranger'
ribbon(1,'First Patrol','Return with the whole chalk unharmed.',combatReward)
for _,row in ipairs({{2,'Basic',5},{3,'Advanced',10},{4,'Expert',20},{13,'Master',50},{5,'Elite',100}}) do
  ribbon(row[1],row[2]..' Recon Operations','Win '..row[3]..' missions.',combatReward,row[3])
end
ribbon(6,'Silent Ops','Cover 50% of the AO without being spotted.','25% chance to avoid movement noise')
ribbon(7,'Tactical Observation','Capture 5 targets in one focused photo.','Quick Acquisition Lens')
ribbon(11,'Jungle Warfare','Reach 99% map coverage.','Green Beret')
ribbon(14,'Path Finders','Win with no friendly tracks left behind.','Ho Chi Minh Sandals')
ribbon(16,'Night Ops','Kill 25 enemies at night.','AN/PVS-2 Starlight Scope')
ribbon(17,'EOD','Defuse 10 mines.','EOD Kit')
ribbon(18,'Dedication','Win 3 missions in a row in one session.','+5 base health for every Ranger')

function RB.has(p,id)
  local c=p and p.reconCareer
  return c and c.ribbons and c.ribbons['r'..id]==true
end

-- Persist applied deltas on each roster entry so loading, healing and
-- recruiting cannot compound rewards or reset spent skill points.
function RB.apply(p,d)
  if not alive(d) then return end
  local cbt=0
  for _,id in ipairs({1,2,3,4,13,5}) do if RB.has(p,id) then cbt=cbt+1 end end
  local delta=cbt-num(d.reconRibbonCBT,0)
  if delta~=0 then d.skill=num(d.skill,30)+delta d.reconRibbonCBT=cbt end
  if RB.has(p,18) and not d.reconRibbonHealth then
    d.maxHealth=num(d.maxHealth,100)+5
    d.health=math.min(d.maxHealth,num(d.health,100)+5)
    d.reconRibbonHealth=true
  end
end

function RB.finish(saved,success,coverage)
  local p,m=saved.profile,R.mission or {}
  local c=squad.career(p)
  if saved.aborted then RB.run=0 return {} end
  RB.run=success and RB.run+1 or 0
  c.wins=num(c.wins,0)+(success and 1 or 0)
  c.nightKills=num(c.nightKills,0)+num(m.nightKills,0)
  c.defused=num(c.defused,0)+num(m.defused,0)
  c.bestPhoto=math.max(num(c.bestPhoto,0),num(m.bestPhoto,0))
  local earned={}
  local clean=#saved.refs>0
  for _,pair in ipairs(saved.refs) do
    local f=pair.field
    if num(pair.lost,0)>0 or not f.reconExtracted or num(f.health,0)<num(f.maxHealth,100) or not alive(f) then clean=false end
  end
  saved.tracksLeft=0
  for _,tr in ipairs(R.tracks or {}) do
    if not tr.gone then saved.tracksLeft=saved.tracksLeft+1 end
  end
  local ready={[1]=clean,[6]=coverage>=50 and not m.squadSpotted,[7]=c.bestPhoto>=5,
    [11]=coverage>=99,[14]=success and saved.tracksLeft==0,[16]=c.nightKills>=25,[17]=c.defused>=10,[18]=RB.run>=3}
  for _,r in ipairs(RB.list) do
    if not RB.has(p,r.id) and (ready[r.id] or r.wins and c.wins>=r.wins) then
      c.ribbons['r'..r.id]=true
      earned[#earned+1]=r.id
    end
  end
  return earned
end
