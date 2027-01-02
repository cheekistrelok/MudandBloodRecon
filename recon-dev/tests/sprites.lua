-- Run in the LuaJIT harness with the decoded sprite registry as argument.
local registry=...
local f=assert(io.open('reconreleases/MudandBloodRecon/Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
love.run=function() end
local S,J,W,V,Z=assert(loadstring(src..'\nreturn squad,JUNGLE,reconWeaponByTag,reconVariants,ZOOM'))()
local missing={}
local function check(k)
 if k and not registry[k] then missing[k]=true end
end
for k,v in pairs(registry) do _G[k]=v end
for _,d in pairs(S.STRUCT.KINDS) do
 check(d.img) check(d.dead) if d.under then check(d.under[1]) end
end
for _,item in ipairs(S.ITEMS) do check(item.sprite) end
check('reconC4Charge')
for _,frame in ipairs({'idle','moving','moving2','dead','carry_idle','carry_moving','carry_moving2','carry_aim'}) do
 check('reconPOW_'..frame)
end
check('reconMen_dc1')
check('reconVC8Stand')
check('reconBTR152')
check('reconZIL151')
check('reconDShK')
for i=1,16 do check('btr152_debris'..i) end
for k,w in pairs(W) do
 if w.vanilla then check('top_'..k) check('side_'..k) end
end
for tag,v in pairs(V) do
 if not S.PISTOL[tag] then check('top_'..tag) else check('reconPTop_'..tag) end
 check('side_'..tag)
 check((v.base.artPrefix or 'reconArt_')..tag)
end
-- These weapons use the side sprite for the armory crop.
for _,tag in ipairs({'m1','vcDp','vcRp46','vcMosinPU'}) do
 local w=W[tag]
 local img=assert(registry['side_'..tag])
 for _,rest in ipairs(w.rests) do
   local x,y=w.crop[1]+rest[1],w.crop[2]+rest[2]
   assert(select(4,img:getPixel(x,y-1))>.5 and select(4,img:getPixel(x,y))<=.5,tag..' hook')
 end
end
local seen={}
local function validate(p)
 for _,d in ipairs(p.deco) do assert(d.name) check(d.name) seen[d.name]=true end
end
-- Exercise the world pass as well as the ground decal registry. Roofs
-- enter the same spatial index as foliage, with their own fade and scale.
local roofs=0
love.timer.getDelta=function() return 1/60 end
local function noop() end
love.graphics={push=noop,pop=noop,setColor=function(_,_,_,a) assert(a and a>=0 and a<=1) end,
  draw=function(img,x,y,rot,sx,sy) assert(img and sx and sx==sy and sx>0) roofs=roofs+1 end}
J.active=true
for seed=1,500 do
 math.randomseed(seed)
 J.grid={} J.vgrid={}
 local vil=S.VILLAGE
 vil.list={}
 local site={x=900,y=900,planned={x=900,y=900}}
 vil.layout(site.planned)
 local p={deco={},groundType={}}
 vil.spawn(p,site)
 vil.show(p,site)
 p.screenx,p.screeny=260,540
 p.deployedTroops={{x=900,y=900}}
 J.draw(p)
 p.deployedTroops={}
 local hut
 for _,part in ipairs(site.village.parts) do
  if part.roof then
   assert(part.canopy and part.canopy.villageRoof)
   assert(part.gt.cover==(part.hp and 20 or 45))
   if part.hp then hut=part assert(part.gt.radius==80 and part.los==55) end
  elseif part.img=='reconVil_hut7' then assert(part.gt.cover==25) end
 end
 Z.z=.75
 Z.rawMouse=function() return 640+(hut.x-900)*Z.z,360+(hut.y-900)*Z.z end
 local before=hut.canopy.fade
 J.draw(p)
 assert(hut.canopy.fade<before)
 before=hut.canopy.fade
 Z.rawMouse=nil Z.z=1
 J.draw(p)
 assert(hut.canopy.fade>before)
 validate(p)
 vil.blast(p,900,900,800,200,800)
 assert(hut.destroyed and not hut.canopy and hut.gt.cover==10)
 validate(p)
end
assert(roofs>0 and seen.smallHouse_floor and seen.reconVil_hut7)
for _,k in ipairs({'wellDestroyed','reconVil_roof_dead','reconVil_basket','reconVil_basket2','potatoPot1_post'}) do assert(seen[k],k) end
for _,k in ipairs({'antena_destroyed','antena_floor','antena_roof','barrelDebris1','barrelDebris3','crate1_destroyed'}) do check(k) end
S.VC.spawnGroup=function() end
J.wet=function() return false end
local st=S.STRUCT
local add=st.addSite
st.addSite=function(p,d,...)
 d.grouped=true
 return add(p,d,...)
end
for _,spawn in ipairs({S.HVT.spawn_radio,S.HVT.spawn_cache}) do
 local p={deco={},groundType={}}
 st.live={}
 spawn(p,500,500,{name='Test'})
 st.showGroup(p,st.live)
 validate(p)
 local a=st.live[1]
 p.explosions={{x=a.x,y=a.y,blastRadius=200,blastDamage=300}}
 st.blast(p,a.x,a.y)
 assert(a.destroyed)
 validate(p)
end
for _,kind in ipairs({'gas','cache'}) do
 local p={deco={},groundType={},particles={}}
 local def=st.KINDS[kind]
 st.live={}
 local site=st.addSite(p,def,1000,1000,.7)
 st.showGroup(p,{site})
 assert(#p.deco==4 and p.deco[4].name=='camNet_roof')
 for i=1,3 do assert(p.deco[i].name==def.img) end
 validate(p)
 local effects={}
 addParticle=function(t,tag) effects[tag]=(effects[tag] or 0)+1 end
 p.explosions={{x=1000,y=1000,blastRadius=100,blastDamage=80}}
 st.blast(p,1000,1000)
 st.blast(p,1000,1000)
 assert(site.destroyed and #p.deco==4 and p.deco[4].name=='camNet_destroyed')
 assert(effects.plant_debris==12 and effects.smallPlank==(kind=='gas' and 6 or 18))
 assert((effects.barrelDebris or 0)==(kind=='gas' and 20 or 0))
 for i=1,3 do assert(p.deco[i].name~=def.img) end
 validate(p)
end
assert(seen.antena_roof and seen.antena_destroyed)
assert(seen.reconStruct_relay and seen.reconStruct_relay_dead)
local bad={}
for k in pairs(missing) do bad[#bad+1]=k end
table.sort(bad)
assert(#bad==0,table.concat(bad,', '))
return 'PASS - village layouts and destruction over 500 seeds, structures, equipment, weapon art'