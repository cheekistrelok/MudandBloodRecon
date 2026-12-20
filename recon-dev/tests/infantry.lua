do
  local V=squad.VC
  local rnd,oldP,create,spawn,dark,incoming=love.math.random,player,weaponCreator,spawnAxisTroops,CLOCK.dark,RADIO.incoming
  local p={deployedTroops={}}
  player=p
  CLOCK.dark=function() return 0 end
  RADIO.incoming=function() end
  R.mapW,R.mapH=12600,12600
  weaponCreator=function(w,t) w.tag=t end
  spawnAxisTroops=function(x,y)
    table.insert(p.deployedTroops,{x=x,y=y,rotation=0,dead=0,faction='axis',weapon={},speed=1})
  end
  V.reset()
  assert(V.rollType(0)==1 and V.rollType(100)==4)
  for i,u in ipairs(V.units) do
    assert(V.spawn(3000,3100,u.id))
    local s=p.deployedTroops[i]
    assert(s.reconUnit==u.id and s.name==u.name and V.isUnit(s) and reconWeaponByTag[s.weapon.tag])
    assert(s.reconTrackExperience==u.xp and s.skill==({5,8,12,15,12,35,25})[i] and s.health==({50,55,60,60,60,100,50})[i] and s.maxHealth==s.health)
  end
  for i=1,5 do V.update(p,.1) end
  R.orderDelay=0
  V.orders(p,.1)
  for _,s in ipairs(p.deployedTroops) do
    assert(s.vc)
    V.brain(p,s,{},.1)
    assert(s.targetx and s.targety)
  end
  assert(p.deployedTroops[1].vc.mode=='order')
  assert(p.deployedTroops[6].vc.postGoal)
  assert(V.sightRange(p,p.deployedTroops[7])==1600)
  V.steer(p,.1)
  local function forced(seq)
    love.math.random=function(a,b)
      if #seq==0 then return rnd(a,b) end
      local v=table.remove(seq,1)
      assert(v>=a and v<=b)
      return v
    end
  end
  R.vcHeat=100
  for i=1,4 do
    R.vcTier=i
    forced({74,999})
    assert(V.composition(1)[1]==V.units[i].id)
    forced({75,2,999})
    assert(V.composition(1)[1]=='rfvc')
  end
  forced({0,0,0})
  assert(V.composition(1)[2]=='sniper')
  forced({0,0,3})
  assert(V.composition(1)[2]=='commander')
  forced({0,0,7,99})
  local group=V.composition(1)
  assert(#group==6 and group[6]=='counter')
  R.vcHeat=0
  forced({0,0,7,0})
  assert(#V.composition(1)==1)
  love.math.random=rnd
  p.deployedTroops={}
  V.populate(p,{intel={force=3,enemyType=3,heat=35,lzAmbush=true,boobyCount=0}},4000,5000)
  local count=#p.deployedTroops
  assert(count>=16 and R.vcTier==3)
  V.reinforce(3000,3000)
  assert(#p.deployedTroops>count)
  R.qrf.timer,R.qrf.x,R.qrf.y=1,7000,7000
  squad.QRF.update(p,.1)
  assert(p.deployedTroops[#p.deployedTroops].vc.qrf)
  for _,s in ipairs(p.deployedTroops) do assert(V.isUnit(s) and s.vc and reconWeaponByTag[s.weapon.tag]) end
  V.reset()
  player,weaponCreator,spawnAxisTroops,CLOCK.dark,RADIO.incoming=oldP,create,spawn,dark,incoming
  print('Infantry tests passed')
end
