do
  local T,S=squad.EnemyTracks,squad.SPOT
  local rng, dark, sees, mouse=love.math.random,CLOCK.dark,squad.VC.sees,squad.VC.mouseWorld
  local a={x=10,y=10,faction='allied',playerControlled=1,health=100,reconSkills={Spot=5,Viet=2}}
  local s={x=20,y=10,tag=squad.VC.TAG,health=100,vc={},flagged=15}
  local b={x=30,y=0,tag=squad.VC.TAG,health=100,vc={},flagged=15}
  local p={deployedTroops={s,b,a}}
  R.tracks={{x=1}}
  love.math.random=function(lo,hi) return hi or 1 end
  T.update(p,0)
  s.x=21
  T.update(p,3)
  local o=R.enemyTracks[1]
  assert(#R.enemyTracks==1 and o.count==2 and not S.visible(o) and not T.at(21,10))
  b.x=3000
  squad.VC.mouseWorld=function(_,x,y) return x,y end
  assert(not S.click(p,21,10))
  CLOCK.dark=function() return 0 end
  squad.VC.sees=function() return true end
  message=nil
  S.update(p,1)
  assert(S.visible(o) and T.at(21,10)==o and not message)
  assert(S.click(p,21,10) and not S.jobs[a])
  a.selected=true
  assert(S.click(p,21,10) and S.jobs[a].a==a and S.jobs[a].duration==3.5)
  for i=1,50 do T.add(p,b) end
  assert(#R.enemyTracks==50 and #S.order==50 and S.jobs[a].o==o and #R.tracks==1)
  local rolls={40,41,12}
  love.math.random=function() return table.remove(rolls,1) end
  S.update(p,3.51)
  assert(o.searched and o.unitKnown and not o.ageKnown and o.sizeKnown and o.count==2 and #rolls==0)
  local report=o.report
  assert(S.click(p,21,10) and message==report and not S.jobs[a])
  assert(S.totals.tracks==0 and S.totals.searches==0 and S.totals.intelRecovered==0 and not a.reconFinds)
  T.add(p,b)
  assert(not S.entries[o] and #R.enemyTracks==50)
  T.reset()
  assert(#S.order==0 and #R.enemyTracks==0 and #R.tracks==1)
  local logger=log
  log=function() end
  for level=0,5 do
    a.reconSkills.Viet=level
    a.x=21
    a.reconDiscoveryTimer=2000
    for mask=0,7 do
      local obj=T.add(p,s)
      S.reveal(obj,a)
      local pass={}
      for i=1,3 do
        pass[i]=math.floor(mask/2^(i-1))%2==1
        rolls[i]=30+5*level+(pass[i] and 0 or 1)
      end
      assert(S.search(obj,a))
      S.update(p,4)
      assert(obj.unitKnown==pass[1] and obj.ageKnown==pass[2] and obj.sizeKnown==pass[3])
    end
  end
  assert(not a.reconFinds and S.totals.searches==0 and S.totals.tracks==0 and S.totals.intelRecovered==0)
  T.reset()
  log=logger
  love.math.random,CLOCK.dark,squad.VC.sees,squad.VC.mouseWorld=rng,dark,sees,mouse
  S.reset()
  print('Enemy track tests passed')
end
