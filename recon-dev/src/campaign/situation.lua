--@export (none)
local situationRules={
  {'vcSupplyStatus','Readiness','Changes starting and maximum health for each enemy soldier, and adds 1 to his combat skill per %.','Fresh supplies arrived at enemy camps.'},
  {'vcTroopStatus','Troop strength','Changes the number of men available to the quick reaction force.','New recruits have reached the district.'},
  {'vcWeaponStatus','Weapon quality','Each point adds 1% to automatic weapon weights for VC and NVA. Sniper, Counter-LURP and random US rolls stay fixed.','A shipment of new equipment crossed the border.'},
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
-- Named captures have base shares per thousand on all ordinary rolls.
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

-- Classify the primary before rolling its cosmetic or magazine variants.
-- Both the VC and NVA tables use these tags. No native game globals are
-- needed when the intelligence folder is opened before the first mission.
local automatic={
  ak47=true,vcVz58=true,tommy=true,vcPps43=true,vcMat49=true,
  vcPpsh41=true,vcRpd=true,vcDp=true,vcRp46=true
}
local function applyQuality(pool,quality)
  local available,weighted=0,0
  for _,entry in ipairs(pool) do
    if entry[1]~='american' then
      available=available+entry[2]
      if automatic[entry[1]] then entry[2]=entry[2]*(1+quality/100) end
      weighted=weighted+entry[2]
    end
  end
  -- Round cumulative boundaries so the integer roll retains its original
  -- total and the separate US wildcard keeps exactly the same probability.
  local cumulative,issued=0,0
  for _,entry in ipairs(pool) do
    if entry[1]~='american' then
      cumulative=cumulative+entry[2]
      local boundary=math.floor(available*cumulative/weighted+.5)
      entry[2]=boundary-issued
      issued=boundary
    end
  end
  for i=#pool,1,-1 do
    if pool[i][2]==0 then table.remove(pool,i) end
  end
end

-- Reserve named shares first. Scale the remaining historical weights as a
-- group so exclusions never change a reserved share. Tickets per thousand.
function situationRules.distribution(unit,p)
  if unit=='sniper' then return sniper,1000 end
  if unit=='counter' then return counter,100 end
  if unit=='daccong' then unit='lfvc' end
  local localForce=unit=='lfvc'
  local army=unit=='nva'
  local quality=situationRules.value('vcWeaponStatus',p)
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
  if quality>0 then applyQuality(pool,quality) end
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
        -- Madsen remains a kill-card weapon but only rolls as a capture.
        local i=love.math.random(0,#RECON_WEAPONS.extra+1)
        tag=i==0 and RECON_WEAPONS.base.tag or (RECON_WEAPONS.extra[i] or reconWeaponByTag.madsen).tag
      end
      return squad.enemyWeapon(tag)
    end
  end
end
