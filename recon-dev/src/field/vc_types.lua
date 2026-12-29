--@export (none)
-- Flash infantry classes. Explicit Recon combat and health values.
local V = squad.VC
V.units = {
  {id='lfvc', tag=V.TAG, name='Local Force VC', art=1, men='lf', looks=1, xp=10, combat=5, health=50, rank=1, support=1},
  {id='rfvc', tag='reconRFVC', name='Regional Force VC', art=2, men='rf', looks=1, xp=15, combat=8, health=55, rank=2, support=30},
  {id='mfvc', tag='reconMFVC', name='Main Force VC', art=3, men='mf', looks=1, xp=20, combat=12, health=60, rank=3, support=10},
  {id='nva', tag='reconNVA', name='NVA Soldier', art=4, men='nva', looks=1, xp=25, combat=15, health=60, rank=4, support=50},
  {id='commander', tag='reconCommander', name='VC Commander', art=5, men='co', looks=1, xp=50, combat=12, health=60, rank=5, support=1},
  {id='counter', tag='reconCounter', name='Counter-LURP', art=7, men='cl', looks=1, xp=60, combat=35, health=100, rank=4, support=50},
  {id='sniper', tag='reconSniper', name='VC Sniper', art=6, men='sn', looks=1, xp=30, combat=25, health=50, rank=3, support=0},
  {id='daccong', tag='reconDacCong', name='Dac Cong', art=8, men='dc', looks=1, xp=10, combat=5, health=50, rank=1, support=1},
}
V.byTag, V.byId = {}, {}
-- Each unit has one look now; more can be added (looks=, and a sheet for each).
-- Every look of a unit has its own sprite tag, so the game finds his frames,
-- his corpse, his burns and his gibs by itself. The first look keeps the
-- unit's tag (reconCounter), the others add a number (reconCounter2 ... 6).
function V.lookTag(u,n) return n>1 and u.tag..n or u.tag end
for _,u in ipairs(V.units) do
  V.byId[u.id] = u
  for n=1,u.looks do V.byTag[V.lookTag(u,n)] = u end
end
-- Looks are dealt like cards: nobody in a group repeats one until the unit's
-- looks have all been used (spawnGroup starts a new deal). Own dice, so the
-- mission's rolls stay as they were.
V.deals = {}
function V.dealLook(u)
  local d = V.deals[u.id]
  if not d or #d==0 then
    d = {}
    for n=1,u.looks do d[n]=n end
    V.deals[u.id] = d
  end
  if not V.dice then
    local make = love.math.newRandomGenerator
    local rng = make and make(os.time())
    V.dice = rng and function(n) return rng:random(1,n) end or math.random
  end
  return table.remove(d,V.dice(#d))
end
function V.isUnit(s) return s and V.byTag[s.tag] ~= nil end
-- a Recon unit's corpse (deco '<unit tag>_dead'): the game gibs and burns
-- it like its own axis_dead bodies (qm.toml patches)
-- (asked for every ground decal by every fire and blast: the answer for a
-- name never changes, so it is kept)
local isBody = {}
rawset(_G,'QM_ReconIsBody',function(name)
  if type(name)~='string' then return false end
  local r = isBody[name]
  if r == nil then
    local tag = name:match('^(.-)_dead$')
    -- (reconP: a Ranger who died with his pistol out)
    r = tag~=nil and (V.byTag[tag]~=nil or tag=='reconP')
    isBody[name] = r
  end
  return r
end)

function V.installFrames(states)
  local dbg = rawget(_G,'CheekisDebugMenu')
  V.blank = V.blank or love.graphics.newImage(love.image.newImageData(2,2))
  V.flat = {}
  for _,u in ipairs(V.units) do
    for n=1,u.looks do
      local tag, men = V.lookTag(u,n), squad.MEN.cut('reconMen_'..u.men..n,squad.MEN.BOXES[u.men])
      if not men then return false end
      V.flat[tag] = men.flat
      for _,st in ipairs(states) do
        rawset(_G,tag..'_'..st,V.PINNED[st] and V.blank or squad.MEN.frame(men,st) or rawget(_G,'axis_'..st))
      end
    end
    if type(dbg)=='table' and type(dbg.register)=='function' then
      local id=u.id
      local ok,res=pcall(dbg.register,'soldiers',{id=u.tag,label=u.name..' (Recon)',faction='axis',
        spawn=function(x,y) return V.spawn(x,y,id) end})
      if not ok or res==false then log('Could not register '..u.name) end
    end
  end
  V.pinnedImg=V.flat[V.TAG]
  return true
end

function V.rollType(heat)
  local tier=1
  while tier<4 and love.math.random(0,99)<heat do tier=tier+1 end
  return tier
end

-- Flash spawnEnemies chooses once per group. deploySupport is rolled per
-- infantryman. Preserve the unused dice slots for out-of-scope units.
function V.composition(n)
  local rnd=love.math.random
  local tier=R.vcTier or 1
  if rnd(0,99)>=75 then tier=rnd(1,4) end
  local u=V.units[tier]
  local list={}
  for i=1,n do list[i]=u.id end
  for i=1,n do
    if rnd(0,999)<u.support then
      local roll=rnd(0,8)
      if roll==0 then list[#list+1]='sniper'
      elseif roll==3 then list[#list+1]='commander'
      elseif roll==7 and rnd(0,99)<num(R.vcHeat,0) then
        for j=1,5 do list[#list+1]='counter' end
      end
    end
  end
  return list
end

-- Shared Flash commander cooldown. Use existing group movement states,
-- not Flash's instantaneous position changes.
function V.orders(p,dt)
  R.orderDelay=num(R.orderDelay,15)-dt
  if R.orderDelay>0 then return end
  local leader
  for _,s in ipairs(p.deployedTroops) do
    if s.reconUnit=='commander' and s.vc and alive(s) and num(s.pinned,0)==0
      and s.vc.mode~='flee' then leader=s break end
  end
  if not leader then R.orderDelay=2 return end
  local rnd=love.math.random
  R.orderDelay=squad.STRAT.delay(rnd(1,50)*100/squad.QRF.FPS,'vcCommsStatus')
  local q=R.qrf or {}
  local order=num(R.tension,0)>0 and rnd(1,3) or 0
  local x,y=q.x,q.y
  if not x or not y or order==0 then
    order=0
    x,y=rnd(400,R.mapW-400),rnd(400,R.mapH-400)
  end
  local phase=rnd()*math.pi*2
  local total=0
  for _,s in ipairs(p.deployedTroops) do
    local v=s.vc
    if v and not v.station and V.isUnit(s) and alive(s) and (v.mode=='patrol' or v.mode=='guard' or v.mode=='go')
      and (not (v.qrf or v.screen) or v.mode~='go') and s.reconUnit~='counter' then
      local tx,ty=x+v.ox,y+v.oy
      if order==2 then
        phase=phase+2.4
        tx,ty=x+math.cos(phase)*500,y+math.sin(phase)*500
      elseif order==3 then
        tx,ty=s.x+(s.x-x)*.8,s.y+(s.y-y)*.8
      end
      v.mode,v.t,v.gx,v.gy='order',rnd(15,35),V.clampX(tx),V.clampY(ty)
      total=total+1
    end
  end
  if total>0 then
    local src=rawget(_G,'reconVC_vcCommanderScream'..rnd(1,3))
    if src and type(stepScale)=='function' then
      local sound=src:clone()
      sound:setVolume(clamp(num(stepScale(leader),0)*.5,0,1))
      sound:play()
    end
  end
end
