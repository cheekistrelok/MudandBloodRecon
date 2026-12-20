do
 local T,I=squad.STRAT,squad.INTEL
 local old,random,save,roster,create,modal,heat=player,love.math.random,squad.SAVE.save,squad.roster,weaponCreator,squadModal,R.vcHeat
 local p={reconCareer={rank=5},reconIntel=30}
 player=p
 local saved=0
 squad.SAVE.save=function() saved=saved+1 end
 p.reconSituation={}
 for _,row in ipairs(T) do p.reconSituation[row[1]]=1 end
 I.open()
 I.click(p,620,136)
 assert(I.tab==3)
 for i,row in ipairs(T) do
   I.click(p,420,270+(i-1)*44)
   assert(T.value(row[1])==0)
 end
 I.click(p,420,270)
 assert(saved==6 and p.reconIntel==0 and T.value('vcSupplyStatus')==0)
 assert(squad.SAVE.gather(p).reconSituation.vcWeaponStatus==0)
 for i,row in ipairs(T) do
   local first=true
   love.math.random=function(a,b) if first then first=false return i end return b end
   T.memo(p)
   assert(T.value(row[1])==5 and #p.reconMemos==i)
 end
 p.reconSituation={vcWeaponStatus=150,vcTroopStatus=100,vcSupplyStatus=50}
 squad.QRF.reset({qrf=3})
 assert(R.qrf.pool==60 and T.count(60,'vcSupplyStatus')==90)
 local function roll(unit,...)
   local seq={...}
   love.math.random=function(a,b)
     local n=table.remove(seq,1)
     assert(n and n>=a and n<=b)
     return n
   end
   local tag=T.roll(unit)
   assert(#seq==0)
   return tag
 end
 R.vcHeat=0
 assert(roll('nva',1,99,2)=='vcSvd')
 assert(roll('lfvc',1,99,99,1)=='ak47')
 assert(roll('counter',1,49)=='vcMat49s')
 assert(roll('sniper',1)=='vcSvd')
 T.change(p,'vcWeaponStatus',-300)
 assert(T.value('vcWeaponStatus')==0 and roll('lfvc',1,99,1)=='vcMusket')
 assert(roll('mfvc',1,2)==RECON_WEAPONS.flash[99])
 R.vcHeat=100
 for id=91,100 do assert(roll('lfvc',1,99,id)==RECON_WEAPONS.flash[id]) end
 for i=0,#RECON_WEAPONS.extra do assert(roll('nva',0,i)==(i==0 and 'm16' or RECON_WEAPONS.extra[i].tag)) end
 love.math.random=function(a,b) return b end
 local setup={base='m16',rounds=30,muzzle='supp',under='m203'}
 assert(reconBuild(RECON_WEAPONS.base,setup)=='m16')
 assert(setup.rounds==20 and setup.muzzle=='none' and setup.under=='none')
 local memo=squad.MEMO
 assert(memo.promotion(p,2).text:find('BAR') and memo.promotion(p,3).text:find('Shotgun'))
 for rank,size in ipairs({4,6,8}) do
   squad.syncWeapons({reconCareer={rank=rank}})
   assert(#RECON_WEAPONS==size and RECON_WEAPONS[2].tag=='m1Carbine')
 end
 local unlocks={}
 for i=1,12 do
   local card=squad.drawCard(p)
   assert(card.once and not unlocks[card.id])
   unlocks[card.id]=true
 end
 assert(unlocks.suppressor and unlocks.extendedMags and unlocks.m203)
 assert(reconBuild(RECON_WEAPONS.base,{rounds=30,muzzle='supp',under='m203'})=='m16_30_supp_m203')
 local oldSession=session
 do
   local savedJungle=JUNGLE
   local mock={active=true,warmed=true,spare={},bakes={},toBake={},flying={},wreckQueue={},
     BAKE=1024,SPARE=4,soundT=0,jkey=JUNGLE.jkey}
   local count,stamps=0,0
   mock.prepare=function() table.insert(mock.spare,true) end
   mock.wreck=function() count=count+1 end
   mock.bake=function(q) assert(#q<=24) stamps=stamps+#q end
   for i=1,101 do
     mock.wreckQueue[i]={}
     mock.toBake[i]={x=1024,y=1024,img={getDimensions=function() return 30,30 end},s=1}
   end
   local update=JUNGLE.updateDebris
   JUNGLE=mock
   local timer=love.timer
   love.timer={getTime=os.clock}
   update(.016)
   assert(count==6 and stamps==0)
   for i=1,20 do update(.016) end
   assert(count==101 and stamps==101)
   JUNGLE,love.timer=savedJungle,timer
 end
 session={}
 assert(QM_ReconMoraleLoss({faction='allied'},11)==5.5 and QM_ReconMoraleLoss({faction='axis'},12)==12)
 assert(QM_ReconMoraleLoss({faction='allied'},-8)==-8)
 local total=0
 for i=1,100 do total=total+QM_ReconFxCount(160,32) end
 assert(total==140)
 PERF.frame=PERF.frame+1
 assert(QM_ReconFxCount(200,16)==16)
 session=oldSession
 assert(QM_ReconFxCount(200,16)==200 and QM_ReconMoraleLoss({faction='allied'},11)==11)
 love.math.random=function(a,b) return a end
 assert(squad.drawCard(p).id=='ak47' and squad.drawCard(p).hand)
 assert(#RECON_WEAPONS==20)
 weaponCreator=function(w,t) w.tag=t w.range=10 end
 installWeapons()
 assert(weaponStats('xm177').range==325 and weaponStats('stoner63').range==350)
 local d={}
 squad.roster=function() return {d} end
 squadModal='weapons'
 for i,w in ipairs(RECON_WEAPONS) do
   local x,y,c,h=SQ.cardRect(i)
   assert(x+c<640 and y+h<595)
   local target=modalTarget(x+10,y+10)
   assert(target=='card:'..i)
   modalAction(target)
   assert(squad.weaponTag(d)==w.tag)
   if w.defaultMag then assert(weaponStats(w.tag).maxAmmo==w.defaultMag) end
 end
 player,love.math.random,squad.SAVE.save,squad.roster,weaponCreator,squadModal,R.vcHeat=old,random,save,roster,create,modal,heat
 squad.syncWeapons(old)
 I.open()
 print('Situation, cards, selection and ranges passed')
end
