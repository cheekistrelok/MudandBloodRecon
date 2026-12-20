love={run=function()end,math={random=math.random},timer={getTime=os.clock},graphics={},audio={stop=function()end}}
local f=assert(io.open('../Recon/recon.lua','rb'))
local src=f:read('*a') f:close()
return assert(loadstring(src..'\n'..[=[
local p={reconIntel=50,reconHand={'intel'}}
local calls=0
love.math.random=function(a,b) calls=calls+1 return 1 end
local ak=squad.drawCard(p)
assert(ak.id=='ak47' and not ak.rarity and calls==1 and #p.reconHand==1)
for _,d in ipairs(squad.CARDS) do if d.once then p.reconUnlocks[d.id]=true assert(not d.rarity) end end
local handCount=0
for _,d in ipairs(squad.CARDS) do if d.hand then handCount=handCount+1 end end
for tier=1,5 do
 local rolls=-1
 love.math.random=function(a,b)
  if rolls==-1 then assert(b==handCount) rolls=0 return 1 end
  assert(a==1 and b==6)
  rolls=rolls+1
  return rolls<tier and 6 or 3
 end
 local k={profile=p,paid=tier%2==0}
 squad.SAVE.save=function()end
 REPORT.turnCard(k)
 REPORT.turnCard(k)
 assert(k.c.rarity==tier and k.c.reward==5+tier*5)
 assert(k.c.text:find(squad.cardTiers[tier]) and k.c.text:find('+'..k.c.reward,1,true))
 assert(rolls==math.min(tier,4) and #p.reconHand==tier+1)
end
assert(p.reconIntel==50)
local serialize=assert(loadfile('../../../mnb/includes/ser.lua'))()
local copy=assert(loadstring(serialize(squad.SAVE.gather(p))))()
love.math.random=function() error('unexpected reroll') end
for _,i in ipairs({4,6,1,3,5,2}) do
 local index=i
 for j,v in ipairs(p.reconHand) do
  local tier=type(v)=='table' and v.rarity or 0
  if tier==i-1 then index=j break end
 end
 local amount=math.max(10,i*5)
 local c=squad.handCard(copy.reconHand[index])
 assert(c.reward==amount and c.rarity==math.max(1,i-1))
 local before=copy.reconIntel
 squad.useHandCard(copy,index)
 assert(copy.reconIntel==before+amount)
 table.remove(p.reconHand,index)
end
assert(#copy.reconHand==0 and copy.reconIntel==160)
return 'PASS - 5 tiers, legacy cards, both draw sources, equipment exemption, save and ordered payouts'
]=],'@rarity'))()
