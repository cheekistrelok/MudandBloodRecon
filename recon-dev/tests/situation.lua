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
 assert(roll('nva',1,99,2,1)=='vcSvd')
 assert(roll('nva',1,99,2,2)=='vcMosinPU')
 assert(roll('lfvc',1,99,99,1)=='ak47')
 assert(roll('counter',1,49)=='vcMat49s')
 assert(roll('sniper',1,1)=='vcSvd' and roll('sniper',1,2)=='vcMosinPU')
 T.change(p,'vcWeaponStatus',-300)
 assert(T.value('vcWeaponStatus')==0 and roll('lfvc',1,99,1)=='vcMusket')
 assert(roll('mfvc',1,2)==RECON_WEAPONS.flash[99])
 for i,tag in ipairs({'vcRpd','vcDp','vcRp46'}) do
   assert(roll('mfvc',1,4,i)==tag and roll('counter',1,50,97,i)==tag)
   assert(roll('nva',1,4,i)==tag)
 end
 local function chances(unit,heat)
   local odds,total={},0
   for _,row in ipairs(I.weaponTable(unit,{reconHeat=heat})) do
     odds[row[1]]=row[2]
     total=total+row[2]
   end
   assert(math.abs(total-100)<.001 and odds['Captured US weapon (any)']==1)
   return odds
 end
 local sniper=chances('sniper',0)
 assert(sniper.SVD==49.5 and sniper['Mosin PU']==49.5)
 local regular=chances('nva',0)
 for _,name in ipairs({'RPD','DP-27','RP-46'}) do assert(math.abs(regular[name]-6.6)<.001) end
 R.vcHeat=100
 local all=chances('lfvc',100)
 for id=91,100 do
   for i,tag in ipairs(T.issued[id]) do
     local selectGun=#T.issued[id]>1 and i or nil
     assert(roll('lfvc',1,99,id,selectGun)==tag and all[reconWeaponByTag[tag].name])
   end
 end
 for i=0,#RECON_WEAPONS.extra do assert(roll('nva',0,i)==(i==0 and 'm16' or RECON_WEAPONS.extra[i].tag)) end
 love.math.random=function(a,b) return b end
 local setup={base='m16',rounds=30,muzzle='supp',under='m203'}
 assert(reconBuild(RECON_WEAPONS.base,setup)=='m16')
 assert(setup.rounds==20 and setup.muzzle=='none' and setup.under=='none')
 local memo=squad.MEMO
 assert(memo.promotion(p,2).text:find('BAR') and memo.promotion(p,3).text:find('Shotgun'))
 for rank,size in ipairs({5,7,9}) do
   squad.syncWeapons({reconCareer={rank=rank}})
   assert(RECON_WEAPONS[1].tag=='m16' and RECON_WEAPONS[3].tag=='m1')
   assert(reconWeaponByTag.m1.vanilla and not squad.CARD.m1)
   assert(#RECON_WEAPONS==size and RECON_WEAPONS[2].tag=='m1Carbine')
 end
 local unlocks={}
 for i=1,15 do
   local card=squad.drawCard(p)
   assert(card.once and not unlocks[card.id])
   unlocks[card.id]=true
 end
 assert(unlocks.suppressor and unlocks.extendedMags and unlocks.m203)
 for tag,n in pairs({vcRp46=250,vcDp=47,vcMosinPU=5}) do
   local w=reconWeaponByTag[tag]
   local c=squad.CARD[tag]
   assert(unlocks[tag] and c.once and c.art[1]=='side_'..tag and not c.rarity)
   assert(w.defaultMag==n and w.title and #w.brief>120 and w.rests[2])
 end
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
 assert(#RECON_WEAPONS==24)
 weaponCreator=function(w,t) w.tag=t w.range=10 end
 installWeapons()
 assert(weaponStats('vcDp').magSprite=='ammoPan')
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
