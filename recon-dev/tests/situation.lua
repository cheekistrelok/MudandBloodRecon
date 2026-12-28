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
 -- Exhaust specialist rolls and check both boundaries of each ordinary interval.
 for i=1,100 do
   assert(roll('sniper',i)==(i<=90 and 'vcMosinPU' or 'vcSvd'))
   if i<=70 then assert(roll('counter',i)=='vcMat49s')
   else assert(roll('counter',i,0)=='m16') end
 end
 for i=1,#RECON_WEAPONS.extra do assert(roll('counter',71,i)==RECON_WEAPONS.extra[i].tag) end
 local function check(unit,vcTotal)
   local counts,dossier={},{}
   local pool,total=T.distribution(unit,p)
   assert(total==(unit=="nva" and 172060 or vcTotal*1000))
   for _,row in ipairs(I.weaponTable(unit,p)) do dossier[row[1]]=row[2] end
   local offset=0
   for _,entry in ipairs(pool) do
     local tag,n=entry[1],entry[2]
     assert(not counts[tag] and roll(unit,offset+1)==tag and roll(unit,offset+n)==tag)
     offset=offset+n
     local name=reconWeaponByTag[tag].name
     assert(math.abs(dossier[name]-100*n/total)<.0001)
     dossier[name]=nil
     counts[tag]=n
   end
   assert(not next(dossier) and offset==total)
   if unit=='nva' then
     for tag,n in pairs({ak47=89790,vcSks=69350,vcMosin=2920,vcRpd=8700,vcRp46=830,vcMosinPU=423,vcSvd=47}) do
       assert(counts[tag]==n,tag)
     end
     return counts
   end
   assert(counts.m1Carbine==143*vcTotal and counts.tommy==99*vcTotal and counts.m1==47*vcTotal)
   return counts
 end
 R.vcHeat=100
 check('nva')
 local localForce=check('lfvc',6710)
 assert(not localForce.vcRpd and not localForce.vcDp and not localForce.vcRp46)
 assert(not localForce.vcMusket and localForce.vcMosin==2760*711)
 T.change(p,'vcWeaponStatus',-300)
 assert(T.value('vcWeaponStatus')==0)
 local expected={vcSks=1000,ak47=2590,vcMosin=2270,vcMosinPU=126,vcSvd=14,
    vcRpd=90,vcDp=90,vcRp46=90,
    vcMusket=245,vcBaikal=245,vcPps43=110,vcMat49=110}
 check('nva')
 for _,unit in ipairs({'mfvc','rfvc','commander','lfvc','daccong'}) do
   local localPool=unit=='lfvc' or unit=='daccong'
   local counts=check(unit,localPool and 6710 or 6980)
   for tag,n in pairs(expected) do
     local excluded=localPool and (tag=='vcRpd' or tag=='vcDp' or tag=='vcRp46')
     assert((counts[tag] or 0)==(excluded and 0 or n*711))
   end
 end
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
