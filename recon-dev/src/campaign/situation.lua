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
local sniper={{'vcMosinPU',90},{'vcSvd',10}}
local counter={{'vcMat49s',70},{'american',30}}
-- NVA infantry: ten tickets per weapon in the 17,206-weapon sample
-- so the 47 scoped rifles split exactly 90/10 without rounding.
local nva={
  {'ak47',89790},{'vcSks',69350},{'vcMosin',2920},{'vcRpd',8700},
  {'vcRp46',830},{'vcMosinPU',423},{'vcSvd',47}
}
local cache={}

-- Both the dossier and the actual issue roll read these same weights.
function situationRules.distribution(unit,p)
  if unit=='nva' then return nva,172060 end
  if unit=='sniper' then return sniper,100 end
  if unit=='counter' then return counter,100 end
  local group=(unit=='lfvc' or unit=='daccong') and 'local' or 'regular'
  local quality=math.min(100,situationRules.value('vcWeaponStatus',p))
  local pool=cache[group]
  if not pool or pool.quality~=quality then
    pool={quality=quality,total=0}
    local upgrade=math.floor(245*quality/100+.5)
    for _,entry in ipairs(regular) do
      local tag,n=entry[1],entry[2]
      if group~='local' or not machineGun[tag] then
        if tag=='vcMusket' or tag=='vcBaikal' then n=n-upgrade
        elseif tag=='vcMosin' then n=n+2*upgrade end
        if n>0 then
          pool[#pool+1]={tag,n}
          pool.total=pool.total+n
        end
      end
    end
    -- Use a common integer denominator to keep both the chart percentages
    -- and the relative VC weights exact, even when LMGs are excluded.
    local vcTotal,remaining=pool.total,1000
    for _,entry in ipairs(captures) do remaining=remaining-entry[2] end
    for _,entry in ipairs(pool) do entry[2]=entry[2]*remaining end
    for _,entry in ipairs(captures) do
      pool[#pool+1]={entry[1],entry[2]*vcTotal}
    end
    pool.total=vcTotal*1000
    cache[group]=pool
  end
  return pool,pool.total
end

function situationRules.roll(unit)
  local pool,total=situationRules.distribution(unit)
  local roll=love.math.random(1,total)
  for _,entry in ipairs(pool) do
    roll=roll-entry[2]
    if roll<=0 then
      if entry[1]~='american' then return entry[1] end
      local i=love.math.random(0,#RECON_WEAPONS.extra)
      return i==0 and RECON_WEAPONS.base.tag or RECON_WEAPONS.extra[i].tag
    end
  end
end
