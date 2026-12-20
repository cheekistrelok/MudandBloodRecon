love={run=function()end,math={random=math.random},timer={getTime=os.clock},graphics={},audio={stop=function()end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
local D=squad.DECK
local p={reconHand={},reconRoster={{health=79,maxHealth=105},{health=97,maxHealth=100},{health=0,dead=1},{health=90,reconAway=true}}}
player=p
local saved
local ser=assert(loadfile('../../../mnb/includes/ser.lua'))()
squad.SAVE.save=function() saved=assert(loadstring(ser(squad.SAVE.gather(p))))() end
nextLevel=function(rank) return 5000*rank end
local function add(id,t)
 table.insert(p.reconHand,{id=id,rarity=t})
end
for tier=1,5 do
 for id,v in pairs({paperwork=tier*5,chow=tier*10,experience=tier*5000,orange=20+10*tier,preflight=tier*2}) do
  assert(squad.handCard({id=id,rarity=tier}).reward==v)
 end
end
assert(D.hit(400,600) and not D.hit(405,550))
add('paperwork',5) add('chow',3) add('experience',2)
add('orange',1) add('orange',2) add('preflight',1) add('preflight',2)
D.click(p,D.at(p,701,603))
assert(D.page==2 and D.at(p,200,201)==7)
D.click(p,D.at(p,220,600))
assert(D.page==1)
D.click(p,D.at(p,190,191))
assert(saved.reconMerit==25)
D.click(p,1)
assert(p.reconRoster[1].health==105 and p.reconRoster[2].health==100 and p.reconRoster[3].health==0 and p.reconRoster[4].health==100)
D.click(p,1)
assert(saved.reconCareer.xp==10000 and saved.reconCareer.rank==3 and saved.reconCareer.patrols==0 and #saved.reconMemos==2)
for i=1,4 do D.click(p,1) end
assert(#saved.reconNextCards==4 and #saved.reconHand==0)
p=saved player=p
D.click(p,D.at(p,400,120)) assert(D.tab==2)
D.click(p,2)
assert(#p.reconNextCards==3 and p.reconHand[1].rarity==2)
D.click(p,'tab1') D.click(p,1)
add('chow',1) D.click(p,1) assert(#p.reconHand==1)
local trees,assets=D.bonuses(p)
assert(trees==70 and assets==6)
local field={deco={}}
local ST=squad.STRUCT
ST.live={}
for i=1,10 do
 ST.live[i]={kind='cache',def=ST.KINDS.cache,x=i*100,y=200,rot=0}
end
ST.live[1].destroyed=true
ST.live[2].spotted=true
ST.live[3].kind='village'
for i=1,101 do JUNGLE.canopy[i]={kind='tree',x=i*100,y=100,dead=i==101} end
D.deploy(p,field)
assert(not p.reconNextCards and not saved.reconNextCards)
local aliveTrees,n=0,0
for _,o in ipairs(JUNGLE.canopy) do if not o.dead then aliveTrees=aliveTrees+1 end end
for _,s in ipairs(ST.live) do if s.spotted then n=n+1 end end
assert(aliveTrees==30 and n==7 and not ST.live[1].spotted and not ST.live[3].spotted)
local count=#field.deco
assert(count>=6)
D.deploy(p,field)
assert(#field.deco==count)
p.reconNextCards={{id='orange',rarity=5},{id='orange',rarity=3}}
assert(D.bonuses(p)==100)
p.reconUnlocks={ak47=true}
D.click(p,'tab3') D.click(p,1)
assert(p.reconUnlocks.ak47 and #p.reconHand==1)
return 'PASS - deck UI, tiers, promotions, healing, persistence, stacking, distinct assets and trees, one mission only'
]=],'@deck'))()
