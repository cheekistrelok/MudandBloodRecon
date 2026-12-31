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
 -- Check exact ticket shares and the displayed probabilities for every class.
 for i=1,100 do
   if i<=70 then assert(roll('counter',i)=='vcMat49s')
   else assert(roll('counter',i,0,1,1,1)=='m16') end
 end
 assert(roll('sniper',891)=='vcMosinPU' and roll('sniper',892)=='vcSvd')
 assert(roll('sniper',990)=='vcSvd' and roll('sniper',991,0,2,2,2)=='m16_30_supp_m203')
 for i,w in ipairs(RECON_WEAPONS.extra) do
   local args={71,i}
   if w.mags and #w.mags>1 then args[#args+1]=1 end
   for _,slot in ipairs(w.attach or {}) do args[#args+1]=1 end
   assert(roll('counter',unpack(args))==w.tag)
 end
 local baseline={}
 local function check(unit)
   local pool,total=T.distribution(unit,p)
   local shares,offset={},0
   for _,e in ipairs(pool) do
     local tag,n=e[1],e[2]
     assert(not shares[tag] and n>0 and n==math.floor(n))
     shares[tag]=n*100/total
     if tag=='american' then assert(roll(unit,offset+1,#RECON_WEAPONS.extra+1)=='madsen') end
     if tag=='vcRpd' then assert(roll(unit,offset+n)=='vcRpd') end
     if tag=='vcPpsh41' then
       assert(roll(unit,offset+1,1)=='vcPpsh41' and roll(unit,offset+n,2)=='vcPpsh41_71')
     end
     offset=offset+n
   end
   assert(offset==total and shares.american==(unit=='counter' and 30 or 1))
   local sum,shown=0,{}
   for _,row in ipairs(I.weaponTable(unit,p)) do
     assert(not shown[row[1]])
     shown[row[1]]=row[2]
     sum=sum+row[2]
   end
   assert(math.abs(sum-100)<.00001)
   local q=p.reconSituation.vcWeaponStatus
   if unit=='sniper' then assert(shares.vcMosinPU==89.1 and shares.vcSvd==9.9) return end
   if unit=='counter' then assert(shares.vcMat49s==70) return end
   if q>0 then
     local base=baseline[unit]
     local auto={ak47=true,vcVz58=true,tommy=true,vcPps43=true,vcMat49=true,
       vcPpsh41=true,vcRpd=true,vcDp=true,vcRp46=true}
     local weight=0
     for tag,n in pairs(base) do
       if tag~='american' then weight=weight+n*(auto[tag] and 1+q/100 or 1) end
     end
     for tag,n in pairs(base) do
       if tag~='american' then
         local expected=99*n*(auto[tag] and 1+q/100 or 1)/weight
         assert(math.abs(shares[tag]-expected)<=100/total,unit..' '..tag)
       end
     end
     assert(shares.ak47>base.ak47 and shares.vcSks<base.vcSks)
     return
   end
   baseline[unit]=shares
   if unit~='commander' then
     assert(shares.vcPpsh41==3 and not shares.madsen)
     assert(shown['PPSh-41 (35 rds)']==1.5 and shown['PPSh-41 (71 rds)']==1.5)
   else assert(not shares.vcPpsh41 and not shares.madsen) end
   assert((shares.vcVz58 or 0)==((unit=='mfvc' or unit=='nva') and 5 or 0))
   if unit~='nva' then
     assert(shares.m1Carbine==14.3 and shares.tommy==9.9 and shares.m1==4.7)
   else assert(math.abs(shares.ak47-91*89790/172060)<.00001) end
   if unit=='lfvc' or unit=='daccong' then
     assert(not shares.vcRpd and not shares.vcDp and not shares.vcRp46)
     local expected=8
     assert((shares.vcMusket or 0)==expected and (shares.vcBaikal or 0)==expected)
   end
 end
 for _,quality in ipairs({0,1,50,100,150,0}) do
   p.reconSituation.vcWeaponStatus=quality
   for _,unit in ipairs(squad.VC.units) do check(unit.id) end
 end
 love.math.random=function(a,b) return b end
 local setup={base='m16',rounds=30,muzzle='supp',under='m203'}
 assert(reconBuild(RECON_WEAPONS.base,setup)=='m16')
 assert(setup.rounds==20 and setup.muzzle=='none' and setup.under=='none')
 local memo=squad.MEMO
 assert(memo.promotion(p,2).text:find('BAR') and memo.promotion(p,3).text:find('Steven 77E'))
 for rank,size in ipairs({5,7,11}) do
   squad.syncWeapons({reconCareer={rank=rank}})
   assert(RECON_WEAPONS[1].tag=='m16' and RECON_WEAPONS[rank>=3 and 4 or 3].tag=='m1')
   assert(reconWeaponByTag.m1.vanilla and not squad.CARD.m1)
   assert(#RECON_WEAPONS==size and RECON_WEAPONS[2].tag=='m1Carbine')
 end
 local unlocks={}
 for i=1,21 do
   local card=squad.drawCard(p)
   assert(card.once and not unlocks[card.id])
   unlocks[card.id]=true
 end
 assert(unlocks.m7a3cs and unlocks.m34wp and unlocks.mk3a2 and unlocks.suppressor and unlocks.extendedMags and unlocks.m203)
 for tag,n in pairs({vcRp46=250,vcDp=47,vcPpsh41=35}) do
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
 assert(#RECON_WEAPONS==31)
 weaponCreator=function(w,t) w.tag=t w.range=10 w.bulk=10 w.recoil=10 w.jam=15 end
 installWeapons()
 for tag,percent in pairs({m16=1.4,ak47=0.8,vcVz58=0.4,vcPpsh41=0.8,vcPpsh41_71=1.8,
                           m10revolver=0,colt1911=0.1,swedishK=0.3}) do
   local stats=weaponStats(tag)
   local jams=0
   for roll=1,1000 do if roll<stats.jam then jams=jams+1 end end
   assert(stats.jamPercent==percent and jams/10==percent,tag)
 end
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
