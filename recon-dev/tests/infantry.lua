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
  local function validWeapon(tag)
    return reconWeaponByTag[tag] or reconVariants[tag] or tag=='scopedGarand'
  end
  V.reset()
  assert(V.rollType(0)==1 and V.rollType(100)==4)
  for i,u in ipairs(V.units) do
    assert(V.spawn(3000,3100,u.id))
    local s=p.deployedTroops[i]
    assert(s.reconUnit==u.id and s.name==u.name and V.isUnit(s) and validWeapon(s.weapon.tag))
    assert(s.reconTrackExperience==u.xp and s.skill==({5,8,12,15,12,35,25,5})[i] and s.health==({50,55,60,60,60,100,50,50})[i] and s.maxHealth==s.health)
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
  do
    for n=0,99 do
      forced({n})
      assert(V.rollSapper()==(n==0))
    end
    love.math.random=rnd
    assert(squad.STRAT.distribution('daccong')==squad.STRAT.distribution('lfvc'))
    local roll,throw=V.rollSapper,throwFrag
    V.rollSapper=function() return true end
    local _,made=V.spawnGroup(3000,3000,1,false,nil,0,{{id='nva',weapon='vcRp46'}})
    V.rollSapper=roll
    local sap=made[1]
    assert(sap.reconUnit=='daccong' and sap.frags==0 and sap.weapon.tag~='vcRp46')
    local a={x=3000,y=3400,health=100}
    R.tension=30
    sap.rotation=0
    V.brain(p,sap,{a},.04)
    assert(not sap.volley and sap.targety==3400)
    a.y=3200
    V.brain(p,sap,{a},.04)
    assert(sap.volley and sap.sapperSpent)
    local throws=0
    throwFrag=function(i,gear,x,y)
      assert(p.deployedTroops[i]==sap and sap.frags==1 and math.abs(x-a.x)<=35 and math.abs(y-a.y)<=35)
      throws=throws+1
    end
    for i=1,24 do
      V.volley(sap,#p.deployedTroops,.05)
      assert(throws==math.min(4,math.floor(i/5)))
    end
    V.brain(p,sap,{a},.04)
    assert(not sap.volley and sap.frags==0)
    throwFrag=throw
    R.tension=0
  end
  do
    for _,u in ipairs(V.units) do
      if u.id=='nva' or u.id=='mfvc' then
        local pool,total=squad.STRAT.distribution(u.id)
        local ak
        for _,row in ipairs(pool) do if row[1]=='ak47' then ak=row[2] end end
        assert(ak*100>total*2)
        local t={reconUnit=u.id,weapon={tag='ak47'}}
        for i=1,100 do
          forced({i,i,2*total+1})
          V.issueSupport(t)
          assert(t.improvedFaust==(i<=2 and 1 or 0))
          assert(t.mortar==(i==1 and 6 or 0))
          assert(t.rifleGrenade==0 and t.weapon.rgCapable==0)
        end
        for n=1,3 do
          forced({2,1,2*total,n})
          V.issueSupport(t)
          assert(t.rifleGrenade==n and t.weapon.rgCapable==1 and t.mortar==6 and t.improvedFaust==1)
        end
        for _,row in ipairs(pool) do
          if row[1]~='ak47' then
            t.weapon.tag=row[1]
            forced({100,100})
            V.issueSupport(t)
            assert(t.rifleGrenade==0 and t.weapon.rgCapable==0)
          end
        end
      else
        local t={reconUnit=u.id,weapon={tag='ak47'}}
        V.issueSupport(t)
        assert(not t.rifleGrenade and not t.mortar and not t.improvedFaust)
      end
    end
    love.math.random=rnd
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
  for _,s in ipairs(p.deployedTroops) do assert(V.isUnit(s) and s.vc and validWeapon(s.weapon.tag)) end
  V.reset()
  player,weaponCreator,spawnAxisTroops,CLOCK.dark,RADIO.incoming=oldP,create,spawn,dark,incoming
  print('Infantry tests passed')
end
