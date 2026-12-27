--@export (none)
local situationRules={
  {'vcSupplyStatus','Readiness','Changes starting and maximum health for each enemy soldier, and adds 1 to his combat skill per %.','Fresh supplies arrived at enemy camps.'},
  {'vcTroopStatus','Troop strength','Changes the number of men available to the quick reaction force.','New recruits have reached the district.'},
  {'vcWeaponStatus','Weapon quality','Positive values improve enemy equipment rolls. Negative values favor older equipment.','A shipment of new equipment crossed the border.'},
  {'vcCommsStatus','Communications','Changes how often enemy commanders issue orders.','New relay stations are on the air.'},
  {'vcRoadStatus','HCM trail','Changes how quickly enemy reinforcements arrive after a call.','Crews have reopened sections of the trail.'},
  {'vcVehicleStatus','Vehicle fleet','Raises the chance of another BTR-152 on later QRF calls. A road and eight available troops are required.','Fuel deliveries have increased across the district.'}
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
-- Keep Flash's chance of rolling each type of weapon. Split only the
-- sniper and machine gun slots, including heat, quality and counter-LURP rolls.
local issued={}
for id,tag in pairs(RECON_WEAPONS.flash) do issued[id]={tag} end
issued[93][2]='vcMosinPU'
issued[97][2],issued[97][3]='vcDp','vcRp46'
situationRules.issued=issued
local function issue(id)
  local choices=issued[id]
  return choices[#choices==1 and 1 or love.math.random(1,#choices)]
end

local basic={94,95,96,99}
local regular={100,99,98,97,91}
local elite={92,93}
function situationRules.roll(unit)
  local rnd=love.math.random
  if rnd(0,99)==0 then
    local i=rnd(0,#RECON_WEAPONS.extra)
    return i==0 and RECON_WEAPONS.base.tag or RECON_WEAPONS.extra[i].tag
  end
  if unit=='sniper' then return issue(93) end
  if unit=='counter' then return issue(rnd(0,99)<50 and 92 or rnd(96,100)) end
  local localForce=unit=='lfvc'
  if localForce and rnd(0,99)<num(R.vcHeat,0) then return issue(rnd(91,100)) end
  local status=situationRules.value('vcWeaponStatus')
  local pool=localForce and basic or regular
  if status~=0 and rnd(0,99)<math.abs(status) then
    if status<0 and localForce then return issue(94) end
    pool=status<0 and basic or (localForce and regular or elite)
  end
  return issue(pool[rnd(1,#pool)])
end
