--@export (none)
-- Flash DefineSprite_1600 frame = medal ID + 1. Save IDs only.
local MedalOps={}
squad.MEDALS=MedalOps
MedalOps.def={
 [1]={'Gallantry Medal','Adds 10 percentage points to the holder\'s stabilization rolls.'},
 [2]={'Bravery Medal','Action and aiming timers run 15% faster.'},
 [3]={'Lone Survivor Medal','One extra veteran save each patrol. Stacks with Medal of Honor.'},
 [4]={'Covert Operations Medal','10% chance to evade an enemy sighting check.'},
 [5]={'Interdiction Medal','+10% destroyed asset XP if above 25 HP on return. Stacks across Rangers.'},
 [6]={'Meritorious Service Medal','+4% patrol XP per deployed holder. Two holders give +8%.'},
 [8]={'Purple Heart','Heals 1 additional HP each campaign day. Award to a survivor below 25 HP.'},
 [10]={'Medal of Honor','One extra veteran save each patrol. Stacks with Lone Survivor.'},
 [16]={'Bronze Star','+3 permanent combat skill. Stacks with Silver Star.'},
 [17]={'Silver Star','+5 permanent combat skill. Stacks with Bronze Star.'}
}
function MedalOps.has(d,id)
 if d and d.reconMedals then
  for _,v in ipairs(d.reconMedals) do if v==id then return true end end
 end
 return false
end
function MedalOps.combat(d)
 return (MedalOps.has(d,16) and 3 or 0)+(MedalOps.has(d,17) and 5 or 0)
end
function MedalOps.deploy(f,d)
 f.reconMedals=d.reconMedals
 local extra=(MedalOps.has(d,3) and 1 or 0)+(MedalOps.has(d,10) and 1 or 0)
 if extra>0 then
  f.maxSave=num(f.maxSave,num(f.save,0))+extra
  f.save=num(f.save,0)+extra
 end
end
function MedalOps.timers(refs,dt)
 for _,pair in ipairs(refs or {}) do
  local f=pair.field
  if MedalOps.has(f,2) and not f.reconAboard then
   if num(f.actionTimer,0)>0 then f.actionTimer=f.actionTimer-dt*.15 end
   if (f.state=='aim' or f.state=='proneAim') and num(f.stateTimer,0)>0 then f.stateTimer=f.stateTimer-dt*.15 end
  end
 end
end
function MedalOps.bonuses(refs)
 local inter,service=0,0
 for _,pair in ipairs(refs or {}) do
  local f=pair.field
  if MedalOps.has(f,6) then service=service+4 end
  if MedalOps.has(f,5) and not f.reconLeftBehind and num(f.dead,0)==0 and num(f.health,0)>25 then inter=inter+10 end
 end
 return inter,service
end
function MedalOps.eligible(s,id)
 return s.ref and not s.status and not MedalOps.has(s.ref,id) and (id~=8 or s.health<25)
end
local function possible(r,id)
 for _,s in ipairs(r.soldiers) do if MedalOps.eligible(s,id) then return true end end
end
function MedalOps.roll(r,m,saved)
 r.offers={}
 if saved.aborted then return end
 local deaths,saves=0,0
 for _,pair in ipairs(saved.refs or {}) do
  local f=pair.field
  if num(f.dead,0)~=0 or num(f.health,1)<=0 then deaths=deaths+1 end
  saves=saves+num(f.reconSaves,0)
 end
 local function offer(id,score,n)
  if #r.offers<10 and love.math.random(0,n-1)<score and possible(r,id) then table.insert(r.offers,id) end
 end
 local kills=num(r.objective and r.objective.kills,r.killed)
 offer(1,saves,100)
 offer(16,kills,100)
 offer(17,kills,200)
 offer(10,kills,300)
 for _,s in ipairs(r.soldiers) do if MedalOps.eligible(s,8) then table.insert(r.offers,8) end end
 offer(2,num(m.enemyShots,0),500)
 offer(5,num(m.assets,0)*5,100)
 if not m.squadSpotted and m.time>0 then offer(4,r.stealth/10,100) end
 offer(6,num(r.profile.reconStreak,0),100)
 if deaths==3 and #r.soldiers==4 then offer(3,kills,100) end
end
local function medalSlot(r,i)
 return 295-#r.offers*20+(i-1)*40,661
end
function MedalOps.click(r,mx,my)
 r.confirmSkip=nil
 for i in ipairs(r.offers or {}) do
  local x,y=medalSlot(r,i)
  if inRect(mx,my,x,y,39,52) then
   if r.pick==i then r.pick=nil else r.pick=i end
   return true
  end
 end
 if not r.pick then return false end
 local id=r.offers[r.pick]
 for i,s in ipairs(r.soldiers) do
  local x,y,w,h=REPORT.cell(i)
  if inRect(mx,my,x,y,w,h+60) and MedalOps.eligible(s,id) then
   local d=s.ref
   d.reconMedals=d.reconMedals or {}
   table.insert(d.reconMedals,id)
   if id==16 or id==17 then d.skill=num(d.skill,30)+(id==16 and 3 or 5) end
   table.remove(r.offers,r.pick)
   r.pick=nil
   pcall(squad.SAVE.save,'soldier medal')
   return true
  end
 end
 return true
end
local function medalIcon(g,id,x,y,h)
 local img=rawget(_G,'reconMedal'..id)
 if img then
  g.setColor(1,1,1,1)
  local scale=h/img:getHeight()
  g.draw(img,math.floor(x-img:getWidth()*scale/2+.5),y,0,scale,scale)
 end
end
function MedalOps.strip(g,d,x,y,w,mx,my,h)
 local list=d and d.reconMedals
 if not list or #list==0 then return end
 h=h or 28
 local step=math.min(w/#list,math.ceil(h*.8))
 local first=x+(w-step*#list)/2
 local hot
 for i,id in ipairs(list) do
  local left=first+step*(i-1)
  medalIcon(g,id,left+step/2,y,h)
  if inRect(mx,my,left,y,step,h) then hot=id end
 end
 return hot
end
function MedalOps.tray(g,r,mx,my)
 local id=r.pick and r.offers[r.pick]
 local hint='Click a soldier for his stats'
 if r.confirmSkip then hint='Close again to forfeit unassigned medals.'
 elseif id then hint=MedalOps.def[id][1]..'  /  Click a highlighted Ranger'
 elseif r.offers and #r.offers>0 then hint='Select a medal, then click a Ranger to award it.' end
 g.setColor(.24,.19,.12,1)
 g.setFont(typeFont(15))
 g.printf(hint,4,638,582,'center')
 local hot
 for i,v in ipairs(r.offers or {}) do
  local x,y=medalSlot(r,i)
  local over=inRect(mx,my,x,y,39,52)
  if over then hot=v end
  g.setColor(.2,.18,.09,r.pick==i and .42 or over and .25 or .09)
  g.rectangle('fill',x,y,38,52)
  medalIcon(g,v,x+19,y+2,47)
 end
 return hot
end
function MedalOps.tip(g,id,mx,my)
 if not id then return end
 local def=MedalOps.def[id]
 local font=typeFont(15)
 local _,rows=font:getWrap(def[2],302)
 local h=43+#rows*font:getHeight()
 local x,y=clamp(mx-160,8,950),my-h-12
 if y<8 then y=my+20 end
 g.push('all')
 g.setColor(.1,.12,.08,.98) g.rectangle('fill',x,y,324,h)
 g.setFont(typeFont(18)) g.setColor(.97,.81,.41,1) g.print(def[1],x+10,y+6)
 g.setFont(font) g.setColor(.97,.94,.83,1) g.printf(def[2],x+10,y+31,302,'left')
 g.pop()
end
