--@export (none)
-- ---- ammunition: spare magazines and the pistol ---------------------------
-- A soldier carries his weapon's loaded magazine plus spare magazines picked
-- in the weapons folder; spare rounds weigh 1 bulk per 40 (a 200-round M60
-- belt = ten 20-round M16 magazines). Each reload in the field uses one;
-- when the last is gone he draws his pistol (no bulk, never runs dry).
squad.AMMO = {}
squad.AMMO.ROUNDS_PER_BULK = 40
squad.AMMO.SPEED = 1.1             -- allied base move speed (the extra rounds weigh)
-- his pistol; one not unlocked yet (or none) falls back to the first unlocked
function squad.pistolOf(d)
  local w = squad.PISTOL[d.reconPistol]
  if not w or num(w.unlock, 1) > squad.careerRank() then
    w = squad.pistolsUnlocked()[1] or squad.PISTOL[squad.PISTOL_DEFAULT]
    d.reconPistol = w.tag
  end
  return w
end
-- rounds in one magazine of his primary weapon
function squad.magRounds(d)
  local st = weaponStats(squad.weaponTag(d)) or {}
  return math.max(1, math.floor(num(st.maxAmmo, 20)))
end
squad.AMMO.MAX_ROUNDS, squad.AMMO.DEFAULT_ROUNDS = 1000, 200   -- MACV-SOG men carried 500-600
function squad.noSpareAmmo(d)
  local v = reconVariants[squad.weaponTag(d)]
  for _, o in ipairs(v and v.opts or {}) do if o.noSpares then return true end end
  return false
end
function squad.magsMax(d)
  if squad.noSpareAmmo(d) then return 0 end
  return math.max(1, math.floor(squad.AMMO.MAX_ROUNDS / squad.magRounds(d)))
end
-- spare magazines (default: about 200 rounds)
function squad.mags(d)
  if squad.noSpareAmmo(d) then return 0 end -- preserve the standard barrel loadout
  if d.reconMagsV ~= 2 then d.reconMags, d.reconMagsV = nil, 2 end   -- v0.37.0's 80-round default
  if type(d.reconMags) ~= 'number' then
    d.reconMags = math.max(1, math.floor(squad.AMMO.DEFAULT_ROUNDS / squad.magRounds(d) + 0.5))
  end
  d.reconMags = clamp(math.floor(d.reconMags), 0, squad.magsMax(d))
  return d.reconMags
end
function squad.magBulk(d) return squad.mags(d) * squad.magRounds(d) / squad.AMMO.ROUNDS_PER_BULK end
function squad.AMMO.round1(x) return math.floor(x * 10 + 0.5) / 10 end
-- what makes up a soldier's bulk: { {label, bulk}, ... }, total
function squad.bulkParts(d)
  local _, w = soldierWeapon(d)
  local st = weaponStats(squad.weaponTag(d)) or {}
  local rows = { { w.name, num(st.bulk, 0) } }
  rows[#rows + 1] = { string.format('Spare magazines (%d x %d rds)', squad.mags(d), squad.magRounds(d)), squad.magBulk(d) }
  for _, k in ipairs(squad.kit(d)) do rows[#rows + 1] = { squad.ITEM[k].name, squad.ITEM[k].bulk } end
  rows[#rows + 1] = { 'Pistol (' .. squad.pistolOf(d).name .. ')', 0 }
  local total = 0
  for _, r in ipairs(rows) do total = total + r[2] end
  return rows, squad.AMMO.round1(total)
end
-- what that bulk does in the field (the game's own formulas)
function squad.bulkEffects(d, bulk)
  local base = num(d.speed, 0) * squad.AMMO.SPEED
  local rows = {}
  if base > 0 then
    local sp = math.max(0, base - bulk)
    rows[#rows + 1] = { 'Move speed', string.format('%d (of %d, -%d%%)', math.floor(sp + 0.5), math.floor(base + 0.5),
      math.floor(100 * (base - sp) / base + 0.5)) }
  else
    rows[#rows + 1] = { 'Move speed', string.format('-%g', bulk) }
  end
  rows[#rows + 1] = { 'Between shots', string.format('0.1 - %.1f s', (1 + bulk) / 10) }
  local xp = num(d.xp, 0)
  rows[#rows + 1] = { 'Ready again', string.format('up to %.1f s', math.max(0.01, (300 + bulk * 5 - xp) / 100)) }
  rows[#rows + 1] = { 'Reload', string.format('%.1f - %.1f s', math.max(0, 5 - xp / 30), math.max(0, 4 + math.max(1, bulk) - xp / 30)) }
  local stealth = num(skillTable(d).Stealth, 0)
  local noise = math.min(1, bulk / 200) * math.max(0, 69 - stealth * 10) / 100
  rows[#rows + 1] = { 'Footstep noise', string.format('%.1f%% a step', noise * 100) }
  return rows
end

-- in the field ---------------------------------------------------------------
-- the soldier's ammunition for the mission (squad.equip)
function squad.AMMO.equip(soldier, d)
  local w = soldier.weapon
  if type(w) ~= 'table' then return end
  soldier.reconPrimaryTag = w.tag
  soldier.reconPrimaryBulk = num(w.bulk, 0)
  soldier.reconMagsLeft = squad.mags(d)
  soldier.reconMagRounds = squad.magRounds(d)
  soldier.reconMagSprite = w.magSprite
  soldier.reconPistolTag = squad.pistolOf(d).tag
  soldier.reconPistolMode = nil
  soldier.reconAmmoSeen = nil
end

-- bulk = weapon + spare rounds + kit
function squad.AMMO.rebulk(s)
  local w = s.weapon
  if type(w) ~= 'table' then return end
  local mags = s.reconPistolMode and 0 or num(s.reconMagsLeft, 0) * num(s.reconMagRounds, 0) / squad.AMMO.ROUNDS_PER_BULK
  w.bulk = num(s.reconPrimaryBulk, 0) + num(s.reconKitBulk, 0) + mags
end

-- out of magazines: the pistol (the rifle stays slung, its bulk with it)
function squad.AMMO.toPistol(s)
  if s.reconPistolMode or not s.reconPistolTag then return end
  s.reconPistolMode = true
  s.reconHoldTag = squad.AMMO.holdTag(s.reconPistolTag, s.reconPrimaryTag)
  local ok = pcall(weaponCreator, s.weapon, s.reconHoldTag)
  if not ok then s.reconPistolMode = nil return end
  squad.AMMO.rebulk(s)
  if s.tag == 'allied' then s.reconTagWas, s.tag = s.tag, 'reconP' end
  s.reconAmmoSeen = nil
  pcall(floatyText, s, 'Out of ammo: pistol')
  pcall(playSound, 'weaponInspect' .. love.math.random(1, 5))
  log(string.format('%s is out of magazines and draws his pistol.', tostring(s.name)))
end

-- each frame: a reload uses a spare magazine
function squad.AMMO.update(p)
  for _, s in ipairs(p.deployedTroops or {}) do
    local w = s.weapon
    if s.reconMagsLeft and not s.reconPistolMode and type(w) == 'table' and type(w.ammo) == 'number'
      and num(s.dead, 0) == 0 then
      local last = s.reconAmmoSeen
      if last and w.ammo > last and w.tag == s.reconPrimaryTag then
        if s.reconMagsLeft > 0 then
          s.reconMagsLeft = s.reconMagsLeft - 1
          squad.AMMO.rebulk(s)
        else
          w.ammo = last                                   -- nothing to reload with
        end
      end
      s.reconAmmoSeen = w.ammo
      if w.ammo <= 0 and s.reconMagsLeft <= 0 then squad.AMMO.toPistol(s) end
    end
  end
end

-- The pistol pose. Not aiming or firing, he looks as usual, the primary in his hands:
-- his weapon's tag is then a "hold" tag (the pistol's stats, the primary's
-- top sprite, the pistol's side sprite for reloads). Aiming and firing,
-- the tag is the pistol's own (an empty top sprite) and the body frame is
-- reconPistolShoot: arms out, the pistol in the right hand (reconPTop_),
-- the primary's side sprite in the left (squad.AMMO.drawPistols).
squad.AMMO.RIGHT, squad.AMMO.LEFT, squad.AMMO.SIDE_SCALE = { -6, 20 }, { 16, -4 }, 0.6
-- where the left hand holds each primary's side sprite (pixels of its 100x100
-- canvas): by the middle of the weapon, not the grip (it is empty)
squad.AMMO.GRIP = { bar={51,48},shotgun={54,48},browningAuto5={54,8},swedishK={40,10},swedishK_supp={51,10},mac10_supp={48,20},m1Carbine={58,48},m2CarbineA1={58,48},m16 = { 50, 47 }, ak47 = { 50, 49 }, tommy = { 62, 48 }, tommy_cut = { 37, 10 }, m3 = { 64, 52 }, m60 = { 50, 56 },
  m14 = { 50, 49 }, xm177 = { 50, 49 }, stoner63 = { 50, 48 } }
for _,w in ipairs(RECON_WEAPONS.enemy) do squad.AMMO.GRIP[w.tag]=w.grip or {50,49} end
squad.AMMO.SHOOT = { aim = true, fire = true }         -- states drawn in the pistol pose
squad.AMMO.holds = {}
function squad.AMMO.holdTag(pistolTag, primaryTag)
  local key = tostring(pistolTag) .. '|' .. tostring(primaryTag)
  local tag = squad.AMMO.holds[key]
  if tag then return tag end
  local n = 0
  for _ in pairs(squad.AMMO.holds) do n = n + 1 end
  tag = pistolTag .. 'Hold' .. (n + 1)
  local base = reconVariants[pistolTag]
  local v = { base = base.base, rounds = base.rounds, magTag = pistolTag, opts = {} }
  reconVariants[tag] = v
  registerVariant(tag, v)
  rawset(_G, 'top_' .. tag, rawget(_G, 'top_' .. tostring(primaryTag)))
  rawset(_G, 'side_' .. tag, rawget(_G, 'side_' .. pistolTag))
  squad.AMMO.holds[key] = tag
  return tag
end

function squad.AMMO.aliases(sess)
  local set = {}
  for name, v in pairs(_G) do
    if type(name) == 'string' and type(v) == 'userdata' then
      local st = name:match('^allied_(.+)$')
      if st and not st:match('^pistol') then set['reconP_' .. st] = v end
    end
  end
  local shoot = rawget(_G, 'reconPistolShoot')
  if type(shoot) == 'userdata' then
    set.reconP_fire, set.reconP_aim = shoot, shoot
  end
  for k, v in pairs(set) do
    sess.globals[#sess.globals + 1] = { key = k, original = rawget(_G, k) }
    rawset(_G, k, v)
  end
  for _, w in ipairs(squad.PISTOLS) do
    local img = rawget(_G, 'reconPTop_' .. w.tag)
    if type(img) == 'userdata' then pcall(function() img:setFilter('nearest', 'nearest') end) end
  end
end

-- before the world is drawn: the pistol's tag while firing, the hold tag otherwise
function squad.AMMO.preDraw(p)
  for _, s in ipairs(p.deployedTroops or {}) do
    local w = s.weapon
    if s.reconPistolMode and s.reconHoldTag and type(w) == 'table' then
      w.tag = (squad.AMMO.SHOOT[s.state] and s.tag == 'reconP') and s.reconPistolTag or s.reconHoldTag
    end
  end
end

function squad.AMMO.drawPistols(p)
  local g = love.graphics
  local hb = rawget(_G, 'hasBuffByTag')
  local A = squad.AMMO
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.reconPistolMode and A.SHOOT[s.state] and s.tag == 'reconP' and num(s.dead, 0) == 0
      and num(s.onFire, 0) == 0 and type(s.x) == 'number' and not (HELI.carried and HELI.carried[s]) then
      local a = 1
      if type(hb) == 'function' then
        local ok, hid = pcall(function() return hb('stealth', s) or hb('camo', s) end)
        if ok and hid then a = 50 / 255 end
      end
      local rot = num(s.rotation, 0)
      local c, sn = math.cos(rot), math.sin(rot)
      local function at(ox, oy) return s.x + ox * c - oy * sn, s.y + ox * sn + oy * c end
      g.setColor(1, 1, 1, a)
      -- the primary, side on, in the left hand, pointing forward
      local side = rawget(_G, 'side_' .. tostring(s.reconPrimaryTag))
      if type(side) == 'userdata' then
        local v = reconVariants[s.reconPrimaryTag]
        local grip = A.GRIP[s.reconPrimaryTag] or A.GRIP[v and v.base.tag or s.reconPrimaryTag] or { 50, 49 }
        local lx, ly = at(A.LEFT[1], A.LEFT[2])
        g.draw(side, lx, ly, rot - math.pi / 2, A.SIDE_SCALE, A.SIDE_SCALE, grip[1], grip[2])
      end
      -- the pistol in the right hand
      local pt = rawget(_G, 'reconPTop_' .. tostring(s.reconPistolTag))
      if type(pt) == 'userdata' then
        local hx, hy = at(A.RIGHT[1], A.RIGHT[2])
        g.draw(pt, hx, hy, rot, 1, 1, 50, 40)
      end
      if s.state == 'fire' and love.math.random() < 0.6 then
        local fx, fy = at(A.RIGHT[1], A.RIGHT[2] + 13)
        g.setColor(1, 0.9, 0.5, a)
        g.circle('fill', fx, fy, 2.5)
      end
    end
  end
  g.setColor(1, 1, 1, 1)
end

