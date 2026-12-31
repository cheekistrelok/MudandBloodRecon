--@export (none)
local situationRules={
  {'vcSupplyStatus','Readiness','Changes starting and maximum health for each enemy soldier, and adds 1 to his combat skill per %.','Fresh supplies arrived at enemy camps.'},
  {'vcTroopStatus','Troop strength','Changes the number of men available to the quick reaction force.','New recruits have reached the district.'},
  {'vcWeaponStatus','Weapon quality','Each point adds a 1% chance to replace a musket or SxS shotgun with a Mosin rifle.','A shipment of new equipment crossed the border.'},
  {'vcCommsStatus','Communications','Changes how often enemy commanders issue orders.','New relay stations are on the air.'},
  {'vcRoadStatus','HCM trail','Changes how quickly enemy reinforcements arrive after a call.','Crews have reopened sections of the trail.'},
  {'vcVehicleStatus','Vehicle fleet','Raises the chance of another BTR-152 or ZIL-151 on later QRF calls. A road and eight available troops are required.','Fuel deliveries have increased across the district.'}
}
squad.STRAT=situationRules
function situationRules.value(key,p)
  p=p or squad.SAVE.target()
  return math.max(0,num(p and p.reconSituation and p.reconSituation[key],0))   -- never below 0
end
function situationRules.change(p,key,delta)
  p.reconSituation=p.reconSituation or {}
  p.reconSituation[key]=math.max(0,situationRules.value(key,p)+delta)
end
function situationRules.count(base,key)
  return math.max(key=='vcTroopStatus' and 0 or 1,math.floor(base*(1+situationRules.value(key)/100)+.5))
end
function situationRules.delay(base,key)
  return base/math.max(.01,1+situationRules.value(key)/100)
end
function situationRules.vehicleChance(base)
  return clamp(base+situationRules.value('vcVehicleStatus'),0,100)
end
function situationRules.memo(p)
  local M=squad.MEMO
  local row=situationRules[love.math.random(1,#situationRules)]
  local delta=love.math.random(1,math.max(1,M.playerRank(p)))
  situationRules.change(p,row[1],delta)
  M.add(p,{kind='situation',from=M.sender(),subject=row[2],
    text=row[4]..' Enemy '..row[2]:lower()..' increased by '..delta..'%. Review Tactical situation in the intel folder.',
    options=M.ack()})
end
-- Named captures have fixed shares per thousand on all ordinary rolls.
-- Only VC weapons share the remainder after RPG and Local Force exclusions.
local captures={{'m1Carbine',143},{'tommy',99},{'m1',47}}
local regular={
  {'vcSks',1000},{'ak47',2590},{'vcMosin',2270}, -- M44
  {'vcMosinPU',126},{'vcSvd',14},
  {'vcRpd',90},{'vcDp',90},{'vcRp46',90},
  {'vcMusket',245},{'vcBaikal',245}, -- other long guns
  {'vcPps43',110},{'vcMat49',110}, -- remaining unlabelled 2.2%
}
local machineGun={vcRpd=true,vcDp=true,vcRp46=true}
local sniper={{'vcMosinPU',891},{'vcSvd',99},{'american',10}}
local counter={{'vcMat49s',70},{'american',30}}
-- NVA infantry: ten tickets per weapon in the 17,206-weapon sample
-- so the 47 scoped rifles split exactly 90/10 without rounding.
local nva={
  {'ak47',89790},{'vcSks',69350},{'vcMosin',2920},{'vcRpd',8700},
  {'vcRp46',830},{'vcMosinPU',423},{'vcSvd',47}
}
local cache={}

-- Reserve named shares first. Scale the remaining historical weights as a
-- group so exclusions never change a reserved share. Tickets per thousand.
function situationRules.distribution(unit,p)
  if unit=='sniper' then return sniper,1000 end
  if unit=='counter' then return counter,100 end
  if unit=='daccong' then unit='lfvc' end
  local localForce=unit=='lfvc'
  local army=unit=='nva'
  local quality=army and 0 or math.min(100,situationRules.value('vcWeaponStatus',p))
  local pool=cache[unit]
  if pool and pool.quality==quality then return pool,pool.total end
  local fixed,remaining={},1000
  local function reserve(tag,n)
    fixed[#fixed+1]={tag,n}
    remaining=remaining-n
  end
  reserve('american',10)
  if not army then
    for _,e in ipairs(captures) do reserve(e[1],e[2]) end
  end
  if localForce or unit=='rfvc' or unit=='mfvc' or army then
    reserve('vcPpsh41',30)
    reserve('madsen',10)
  end
  if unit=='mfvc' or army then reserve('vcVz58',50) end
  if localForce then
    reserve('vcMusket',80)
    reserve('vcBaikal',80)
  end

  pool={quality=quality}
  local weight=0
  for _,e in ipairs(army and nva or regular) do
    local tag=e[1]
    if not (localForce and (machineGun[tag] or tag=='vcMusket' or tag=='vcBaikal')) then
      pool[#pool+1]={tag,e[2]}
      weight=weight+e[2]
    end
  end
  -- NVA shares are whole percentages. Reduce the denominator to keep
  -- the AK-only rifle grenade roll within the signed integer range.
  local divisor=army and 10 or 1
  pool.total=weight*1000/divisor
  for _,e in ipairs(pool) do e[2]=e[2]*remaining/divisor end
  for _,e in ipairs(fixed) do
    pool[#pool+1]={e[1],e[2]*weight/divisor}
  end
  local upgraded,mosin=0
  for i=#pool,1,-1 do
    local e=pool[i]
    if e[1]=='vcMosin' then mosin=e end
    if e[1]=='vcMusket' or e[1]=='vcBaikal' then
      local n=math.floor(e[2]*quality/100+.5)
      upgraded=upgraded+n
      e[2]=e[2]-n
      if e[2]==0 then table.remove(pool,i) end
    end
  end
  mosin[2]=mosin[2]+upgraded
  cache[unit]=pool
  return pool,pool.total
end

function situationRules.roll(unit)
  local pool,total=situationRules.distribution(unit)
  local roll=love.math.random(1,total)
  for _,entry in ipairs(pool) do
    roll=roll-entry[2]
    if roll<=0 then
      local tag=entry[1]
      if tag=='american' then
        local i=love.math.random(0,#RECON_WEAPONS.extra)
        tag=i==0 and RECON_WEAPONS.base.tag or RECON_WEAPONS.extra[i].tag
      end
      return squad.enemyWeapon(tag)
    end
  end
end
