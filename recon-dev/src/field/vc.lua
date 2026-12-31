--@export (none)
-- ---------------------------------------------------------------------------
-- Infantry rendering and shared Flash voice banks. See vc_types.lua.
squad.VC = { TAG = 'reconLFVC', PRONE = { pinned = true, proneAim = true, proneFire = true },
  PINNED = { pinned = true, pinCover = true } }

-- Pinned (flat, the weapon held across at his hat, as in
-- Recon-VC-Pinned-AK): the game would draw the weapon side on along his
-- body, so while the world is drawn a pinned VC's weapon tag points at empty
-- art (restored right after) and his game frame is empty too; the mod draws
-- him itself (squad.VC.drawPinned): his equipped top sprite across
-- under the hands, then the unit's pinned frame over it.
squad.VC.pinTags = {}
function squad.VC.pinTag(tag)
  local t = squad.VC.pinTags[tag]
  if t then return t end
  t = tostring(tag) .. 'ReconPin'
  if not squad.VC.blank then
    squad.VC.blank = love.graphics.newImage(love.image.newImageData(2, 2))
  end
  rawset(_G, 'side_' .. t, squad.VC.blank)
  rawset(_G, 'top_' .. t, squad.VC.blank)
  squad.VC.pinTags[tag] = t
  return t
end
-- Spot credit persists, but the current contact timer expires. Neither
-- alone should reveal a shoulder weapon (including one on a hidden gunner).
local function rpgVisible(s)
  return s.reconSpotted and num(s.flagged,0)>0 and not s.reconGunner
end

function squad.VC.dropRPG(p,s)
  if not s.reconRPG or num(s.improvedFaust,0)<=0 then return end
  -- Blast deaths can call dropLoot twice. Consume the proxy before vanilla
  -- builds its pickups, without touching the soldier's other equipment.
  s.improvedFaust=0
  if not (p and p.deco and top_reconRPG2) then return end
  local angle=num(s.rotation,0)
  local tube={name='top_reconRPG2',size=7,rotation=angle+math.pi/2,
    x=s.x+18*math.cos(angle),y=s.y+18*math.sin(angle)}
  if rpgVisible(s) then
    p.deco[#p.deco+1]=tube
  else
    squad.SPOT.register(tube,{kind='discard',noStats=true,onReveal=function(o)
      squad.SPOT.remove(o)
      p.deco[#p.deco+1]=o
    end})
  end
end

function squad.VC.hidePinnedGuns(p)
  local swapped = {}
  if not squad.VC.pinnedImg then return swapped end
  for _, s in ipairs(p and p.deployedTroops or {}) do
    local w = s.weapon
    -- Suppress only the native pack during rendering. The AI owns the charge.
    -- The charge is spent before the firing frame. Keep the launcher
    -- through bazooka2 until native AI emits the spent tube in bazooka3.
    if s.reconRPG and (s.improvedFaust>0 or (s.state=='bazooka2' and s.improvedFaustFired==1))
      and top_reconRPG2 and alive(s) then
      swapped[#swapped+1]={s,'improvedFaust',s.improvedFaust}
      s.improvedFaust=0
      s.reconDrawRPG=rpgVisible(s)
    end
    if s.reconGunner and alive(s) then
      -- Draw only the mounted pose above the truck, never a rifle underneath.
      swapped[#swapped+1]={s,'flagged',s.flagged}
      s.flagged=0
    elseif squad.VC.flat[s.tag] and squad.VC.PINNED[s.state] and type(w) == 'table' and type(w.tag) == 'string' then
      swapped[#swapped + 1] = { w, 'tag', w.tag }
      w.tag = squad.VC.pinTag(w.tag)
    end
  end
  return swapped
end

-- Rotate the equipped top sprite across the pinned character's hands.
squad.VC.topCentre={m1={45,58},bar={45,60},shotgun={45,59},browningAuto5={45,59},swedishK={46,56},m1Carbine={44,54},m2CarbineA1={44,54}}
for _,w in ipairs(RECON_WEAPONS.enemy) do squad.VC.topCentre[w.tag]=w.topCentre or {46.5,56.5} end
function squad.VC.drawPinned(p)
  if not squad.VC.pinnedImg then return end
  local g = love.graphics
  local showAll = num(rawget(_G, 'showEnemy'), 0) == 1
  for _, s in ipairs(p.deployedTroops or {}) do
    local body = squad.VC.flat[s.tag]
    if body and not s.reconGunner and squad.VC.PINNED[s.state] and num(s.dead,0)==0 and type(s.x)=='number'
      and (num(s.flagged,0)>0 or showAll) then
      local bw,bh = body:getDimensions()
      local a = showAll and 1 or math.min(1,s.flagged*100/255)
      local rot = num(s.rotation,0)
      g.setColor(0,0,0,math.min(a,100/255))
      g.draw(body,s.x+2,s.y+2,rot,.5,.5,bw/2,bh/2)
      g.setColor(1,1,1,a)
      local tag = type(s.weapon)=='table' and s.weapon.tag
      if tag and tag:match('ReconPin$') then tag=tag:gsub('ReconPin$','') end
      local top = tag and rawget(_G,'top_'..tag)
      if type(top)=='userdata' then
        local base=reconVariants[tag] and reconVariants[tag].base.tag or tag
        local mid=squad.VC.topCentre[base] or squad.AMMO.GRIP[base] or {top:getWidth()/2,top:getHeight()/2}
        local c,sn=math.cos(rot),math.sin(rot)
        g.draw(top,s.x-15*sn,s.y+15*c,rot+math.pi/2,1,1,mid[1],mid[2])
      end
      g.draw(body,s.x,s.y,rot,.5,.5,bw/2,bh/2)
    end
    if s.reconDrawRPG and rpgVisible(s) and alive(s) and s.onFire==0 then
      g.setColor(1,1,1,math.min(1,s.flagged*100/255))
      g.push()
      g.translate(s.x,s.y)
      g.rotate(s.rotation)
      if s.state=='bazooka1' or s.state=='bazooka2' then
        -- Align the tube with the two grips on the modular aim frame.
        g.draw(top_reconRPG2,-6,4,math.rad(166),1,1,44.5,64)
      else
        local back=squad.VC.PINNED[s.state] and -15 or -10
        g.draw(top_reconRPG2,0,back,-math.pi/2,.6,.6,44.5,59)
      end
      g.pop()
    end
  end
  g.setColor(1,1,1,1)
end

-- Voices: during a mission the game's axis voice lines are swapped for
-- stand-ins (silenceChatter). The game plays a line as clone, setVolume(
-- stepScale(speaker)), play: stepScale tells who speaks, and a Local Force
-- VC says the closest flash Recon line instead (assets/reconVC_<set><n>.mp3);
-- anyone else stays silent, as before.
squad.VC.MAP = {
  germ = { 'viet', 'vietorder' }, germIdle = { 'vietchill' }, germFiring = { 'vietfight' },
  germPinned = { 'vietalert', 'vietmad' }, germReload = { 'viet' }, germJam = { 'vietmad' },
  germBleed = { 'viethurt' }, germCasualty = { 'vietmad', 'vcsave' }, germBack = { 'vietorder' },
  germTrapDoor = { 'vietorder' }, germFrag = { 'vietalert' }, germFragWarn = { 'vietalert' },
  germArtyWarn = { 'vietalert' }, germPlaneWarn = { 'vietalert' }, germTankWarn = { 'vietalert' },
  germBazoookaWarn = { 'vietalert' }, germFlareInc = { 'vietalert' }, germHurt = { 'vchurt' },
  axisHurt = { 'vchurt', 'viethurt' }, axisSwing = { 'vietfight' }, huh = { 'vietalert' },
  intelSpeak = { 'vietTransmit' }, ironCrossCall = { 'viethappy' }, germanCharge = { 'vietfight' },
}
squad.VC.lines = {}

function squad.VC.say(prefix, vol, pitch)
  local d = R.voiceDude
  if type(d) ~= 'table' or not squad.VC.isUnit(d) or d.reconSilent then return end
  if (d.reconUnit=='sniper' or d.reconUnit=='counter') and
    (prefix=='germIdle' or prefix=='germ') then return end
  local cats = squad.VC.MAP[prefix] or { 'viet' }
  if (prefix == 'axisHurt' or prefix == 'germHurt') and (num(d.dead, 0) ~= 0 or num(d.health, 1) <= 0) then
    cats = { 'vcdeath' }
  end
  local pool = {}
  for _, c in ipairs(cats) do
    for _, src in ipairs(squad.VC.lines[c] or {}) do pool[#pool + 1] = src end
  end
  if #pool == 0 then return end
  local ok, s = pcall(function() return pool[love.math.random(1, #pool)]:clone() end)
  if not ok or not s then return end
  pcall(function()
    s:setVolume(clamp(num(vol, 1), 0, 1))
    s:setPitch(clamp(num(pitch, 1), 0.5, 2))
    s:play()
  end)
end

-- a stand-in for one of the game's axis voice sounds
function squad.VC.voiceSource(prefix)
  local noop = function() end
  local mt = { __index = function() return noop end }
  local src = setmetatable({}, mt)
  src.clone = function()
    local o = setmetatable({ vol = 1, pitch = 1 }, mt)
    o.setVolume = function(self, v) self.vol = v end
    o.setPitch = function(self, v) self.pitch = v end
    o.play = function(self) squad.VC.say(prefix, self.vol, self.pitch) end
    return o
  end
  src.play = function() squad.VC.say(prefix, 1, 1) end
  return src
end

-- Your soldiers in Vietnam greens: every allied_<state> frame (the 29th
-- Division grunt the squad uses) redrawn once through a shader: the pale
-- field jacket and the grey helmet become OG-107 green, the tan webbing goes
-- olive; skin, boots and outlines stay. Swapped in for a mission only.
squad.GREEN = {}
squad.GREEN_SHADER = [[
  vec4 effect(vec4 c, Image t, vec2 tc, vec2 sc) {
    vec4 p = Texel(t, tc);
    if (p.a <= 0.0) return p;
    vec3 col = p.rgb;
    float mx = max(col.r, max(col.g, col.b));
    float mn = min(col.r, min(col.g, col.b));
    float lum = dot(col, vec3(0.299, 0.587, 0.114));
    if (mx - mn < 0.16 && lum > 0.33 && !(col.r > col.g + 0.03 && col.g > col.b + 0.10)) {
      col = mix(vec3(0.24, 0.29, 0.16), vec3(0.55, 0.60, 0.38), min(1.0, (lum - 0.33) / 0.5));
    } else if (col.r > col.g && col.g > col.b && col.r - col.b > 0.15 && col.r - col.b < 0.35 && lum < 0.55) {
      col = vec3(col.r * 0.82, col.g * 0.9, col.b * 0.75);
    }
    return vec4(col, p.a) * c;
  }
]]
function squad.greenUniforms()
  local ok, sh = pcall(love.graphics.newShader, squad.GREEN_SHADER)
  if not ok then log('Uniform shader failed: ' .. tostring(sh)) return end
  local names = {}
  for name, v in pairs(_G) do
    if type(name) == 'string' and name:match('^allied_') and type(v) == 'userdata' then
      local okT, isImg = pcall(function() return v:typeOf('Image') end)
      if okT and isImg then names[#names + 1] = name end
    end
  end
  local g = love.graphics
  for _, name in ipairs(names) do
    local img = rawget(_G, name)
    local okC, green = pcall(function()
      local w, h = img:getDimensions()
      local cv = g.newCanvas(w, h)
      g.push('all')
      g.setCanvas(cv)
      g.clear(0, 0, 0, 0)
      g.origin()
      g.setShader(sh)
      g.setBlendMode('replace')
      g.setColor(1, 1, 1, 1)
      g.draw(img, 0, 0)
      g.pop()
      local out = g.newImage(cv:newImageData())
      out:setFilter(img:getFilter())
      cv:release()
      return out
    end)
    if okC and green then squad.GREEN[name] = green end
  end
  log(string.format('Vietnam uniforms: %d allied frames recoloured.', #names))
  -- prisoners, pilots and informants on the ground keep the plain greens
  rawset(_G, 'reconGreen_idle', squad.GREEN.allied_idle or rawget(_G, 'allied_idle'))
  rawset(_G, 'reconGreen_dead', squad.GREEN.allied_dead or rawget(_G, 'allied_dead'))
  squad.MEN.rangers(names)
end

function squad.VC.install()
  local states = {}
  for name, v in pairs(_G) do
    if type(name) == 'string' and type(v) == 'userdata' then
      local st = name:match('^axis_(.+)$')
      if st then states[#states + 1] = st end
    end
  end
  if not squad.VC.installFrames(states) then return false end
  local lines = 0
  for name, v in pairs(_G) do
    if type(name) == 'string' and type(v) == 'userdata' then
      local set = name:match('^reconVC_(%a+)%d+$')
      if set then
        squad.VC.lines[set] = squad.VC.lines[set] or {}
        table.insert(squad.VC.lines[set], v)
        lines = lines + 1
      end
    end
  end
  -- who is speaking: the game passes the speaker to stepScale for the volume
  local step = rawget(_G, 'stepScale')
  if type(step) == 'function' then
    _G.stepScale = function(dude, ...)
      R.voiceDude = dude
      return step(dude, ...)
    end
  end
  log(string.format('Recon infantry installed (%d states, %d voice lines).', #states, lines))
  return true
end

-- Replace the native spawn rolls for these items, leaving the native
-- infantry AI, weapon animations, projectiles and ammunition use intact.
function squad.VC.issueSupport(s)
  local id=s.reconUnit
  if id~='nva' and id~='mfvc' then return end
  local rnd=love.math.random
  s.improvedFaust=rnd(1,100)<=2 and 1 or 0
  s.reconRPG=s.improvedFaust==1
  s.mortar=rnd(1,100)==1 and 6 or 0
  s.rifleGrenade=0
  s.weapon.rgCapable=0
  if s.weapon.tag~='ak47' then return end
  -- Allocate 2% of all soldiers within the existing AK share. This keeps
  -- the primary weapon table unchanged and avoids unusable grenades.
  local pool,total=squad.STRAT.distribution(id)
  for _,entry in ipairs(pool) do
    if entry[1]=='ak47' then
      if rnd(1,entry[2]*100)<=2*total then
        s.rifleGrenade=rnd(1,3)
        s.weapon.rgCapable=1
      end
      return
    end
  end
end

function squad.VC.make(s,id,weapon,mounted)
  local u = squad.VC.byId[id] or squad.VC.units[1]
  s.tag,s.name,s.reconUnit=squad.VC.lookTag(u,squad.VC.dealLook(u)),u.name,u.id
  s.trackName=(u.id=='nva' and 'an ' or 'a ')..u.name
  s.reconTrackExperience,s.reconRank=u.xp,u.rank
  s.health=squad.STRAT.count(u.health,'vcSupplyStatus')
  s.maxHealth=s.health
  -- Readiness: +1 combat for each % (negative: less), never under 1
  s.skill=math.max(1,u.combat+math.floor(squad.STRAT.value('vcSupplyStatus')))
  s.helmet=0
  if id=='daccong' then s.frags=0 end -- only the scripted volley owns grenades
  if type(s.weapon)~='table' then s.weapon={} end
  weaponCreator(s.weapon,weapon or squad.STRAT.roll(u.id))
  if not mounted then squad.VC.issueSupport(s) end
  return s
end

function squad.VC.spawn(x, y, id, weapon, mounted)
  local p = currentPlayer()
  if not p or type(spawnAxisTroops) ~= 'function' or type(p.deployedTroops) ~= 'table' then
    return false, 'The game cannot spawn soldiers here.'
  end
  local before = #p.deployedTroops
  spawnAxisTroops(x, y, '')
  if #p.deployedTroops <= before then return false, 'No soldier was made.' end
  squad.VC.make(p.deployedTroops[#p.deployedTroops],id,weapon,mounted)
  return true
end

