do
 local timer,orig,fire,old,oldZ,signal=love.timer,createExplosion,createFire,player,ZOOM.z,R.signalMod
 love.timer={getTime=os.clock}
 local op={name='One',health=60,faction='allied',reconRadio=1,playerControlled=1,x=2300,y=2300}
 local enemy={x=2810,y=2315,faction='axis'}
 local other={x=2700,y=2430,faction='axis'}
 local p={masterScreenx=2000,masterScreeny=2000,deployedTroops={op,enemy,other}}
 player=p
 ZOOM.z=1
 local fx,flames={},{}
 createExplosion=function(tag,x,y) fx[#fx+1]={tag,x,y} end
 createFire=function(x,y,size) flames[#flames+1]={x,y,size} end
 local F=RADIO.FAST
 local function call(i)
   RADIO.reset()
   RADIO.mode,RADIO.channel=2,5
   RADIO.click(p,'opt:'..i)
   assert(RADIO.busy and RADIO.battery==99)
   RADIO.update(p,2.5)
   if R.signalMod>0 then
     assert(F.aiming() and RADIO.air.time>=7 and RADIO.air.time<=14)
     assert(RADIO.air.response:find(tostring(RADIO.air.time)))
   end
 end
 R.signalMod=-100
 call(1)
 assert(not RADIO.air)
 R.signalMod=100
 call(1)
 RADIO.update(p,14.1)
 assert(RADIO.air.phase=='fly' and #fx==0)
 RADIO.update(p,4)
 assert(not RADIO.air)
 call(1)
 ZOOM.z=2
 F.click(p,440,360,1)
 assert(RADIO.air.mark.close and RADIO.air.request:lower():find('danger close') and RADIO.air.response:lower():find('danger close'))
 RADIO.update(p,1.7)
 assert(#fx==1 and fx[1][1]=='reconMk82' and fx[1][2]==2540 and fx[1][3]==2360)
 ZOOM.z=1
 call(2)
 F.click(p,300,300,1)
 assert(F.aiming() and RADIO.air.x==2300)
 F.click(p,300,300,1)
 assert(F.aiming())
 F.click(p,300,300,2)
 assert(F.aiming() and not RADIO.air.x)
 F.click(p,300,300,1)
 RADIO.update(p,15)
 assert(RADIO.air.phase=='fly' and #fx==1)
 for i=2,3 do
   call(i)
   F.click(p,300,300,1)
   op.x,op.y=4100,2300
   assert(F.mark(p,RADIO.air,2600,2300).close)
   op.x=4101
   assert(not F.mark(p,RADIO.air,2600,2300).close)
   op.x=2300
   F.click(p,600,300,1)
   for t=1,140 do RADIO.update(p,1/30) end
   assert(RADIO.air.phase=='fly')
 end
 assert(#fx==97 and #flames==48)
 assert(op.onFire==1 and enemy.onFire==1 and not other.onFire)
 for i=2,#fx do
   local e=fx[i]
   assert(e[1]=='flakExplosion' and e[2]>=2300 and e[2]<=3100 and math.abs(e[3]-2300)<=125)
 end
 for _,e in ipairs(flames) do assert(e[1]>=2300 and e[1]<=3100 and math.abs(e[2]-2300)<=125) end
 RADIO.reset()
 love.timer,createExplosion,createFire,player,ZOOM.z,R.signalMod=timer,orig,fire,old,oldZ,signal
 print('Fast air tests passed')
end
