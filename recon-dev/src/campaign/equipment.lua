--@export (none)
-- ---- equipment: up to 4 items per soldier, carried on every mission ------
-- Uses vanilla's own soldier fields: radio (radio pack on the back, needed
-- for support), frags / smoke (thrown with vanilla's throw: G / C at the
-- cursor), plus reconMines (AP mines laid with B, vanilla AP mine as an
-- allied mine, so your own men never set it off). Each item adds bulk to
-- the soldier's weapon for the mission (vanilla bulk: slower to aim/react).
squad.KIT_MAX = 4
squad.ITEMS = {
  { id = 'radio', name = 'Radio', sprite = 'radioProp', crop = { 0, 0, 43, 34 }, bulk = 8, max = 1,
    desc = 'AN/PRC-25 field radio, carried on the back. Your link to HQ for support and extraction. '
      .. 'Every mission needs at least one radio in the squad.',
    stats = { { 'Range', 'HQ and air support' }, { 'Limit', 'one per soldier' } } },
  { id = 'frag', name = 'Frag grenade', sprite = 'reconM67', crop = { 13, 12, 21, 26 }, bulk = 1.5, key = 'G',
    desc = 'Four M67 fragmentation grenades. Select the soldier and press G to throw one at '
      .. 'the mouse (up to 800 px; the farther, the less accurate).',
    stats = { { 'Grenades', '4' }, { 'Blast', '75 px, 50 damage' }, { 'Fragments', '100 px, 50 damage' }, { 'Stun', '100 px, 5 s' } } },
  { id = 'v40', name = 'V40', sprite = 'reconV40', crop = { 12, 16, 17, 22 }, bulk = 1.5, key = 'Y', ammoField = 'reconV40', rangeMult = 1.25,
    desc = 'Five V40 miniature fragmentation grenades. Press Y to throw one at the cursor. The V40 reaches 25% farther than the M67 but covers a smaller area.',
    stats = { { 'Grenades', '5' }, { 'Base range', '1000 px' }, { 'Blast', '56.25 px, 50 damage' }, { 'Fragments', '75 px, 50 damage' } } },
  { id = 'mk3a2', name = 'MK3A2', sprite = 'reconMK3A2', crop = { 3, 7, 36, 34 }, bulk = 1.5, key = 'H', card = 'mk3a2', ammoField = 'reconMK3A2',
    desc = 'Three MK3A2 grenades. Press H to throw one at the cursor. The airburst hits exposed troops on both sides. Keep your Rangers clear.',
    stats = { { 'Grenades', '3' }, { 'Airburst', '300 px' }, { 'Protection', 'Overhead cover' } } },
  { id = 'm34wp', name = 'M34WP', sprite = 'reconM34WP', crop = { 7, 7, 32, 30 }, bulk = 1.5, key = 'J', card = 'm34wp', ammoField = 'reconM34WP',
    desc = 'Three M34 white phosphorus grenades. Press J to throw one at the cursor. The smoke screens movement and the fire can burn friendlies. The burst alone does not make the patrol overt.',
    stats = { { 'Grenades', '3' }, { 'Smoke radius', '75 px' }, { 'Screen', '20 seconds' } } },
  { id = 'm7a3cs', name = 'M7A3 CS', sprite = 'reconM7A3CS', crop = { 3, 7, 36, 34 }, bulk = 1.5, key = 'U', card = 'm7a3cs', ammoField = 'reconM7A3CS',
    desc = 'Three M7A3 CS grenades. Press U to throw one at the cursor. The gas makes troops on either side choke and lose their aim. The cloud alone does not make the patrol overt.',
    stats = { { 'Grenades', '3' }, { 'Gas radius', '75 px' }, { 'Exposure', '4 pulses over 12 s' } } },
  { id = 'smoke', name = 'Smoke grenade', sprite = 'reconSmokeM8', crop = { 3, 7, 36, 34 }, bulk = 1, key = 'C',
    desc = 'Four AN-M8 smoke grenades. Select the soldier and press C to throw one at the mouse; the '
      .. 'cloud hides movement and blocks line of sight.',
    stats = { { 'Grenades', '4' }, { 'Smoke', 'about 20 seconds' }, { 'Cloud', '5 puffs, ~50 px apart' } } },
  { id = 'mine', name = 'AP mine', sprite = 'APMine', crop = { 0, 0, 16, 16 }, bulk = 2, key = 'B',
    desc = 'Anti-personnel mine. Select the soldier and press B to lay it at his feet. It goes off under '
      .. 'the first enemy to step on it; your own men can walk over it.',
    stats = { { 'Trigger', 'within 25 px' }, { 'Damage', 'up to 50, 0.7 s fuse' } } },
  { id = 'he40', name = '40mm HE', sprite = 'reconGear24', crop = {14,21,42,22}, bulk = 5, key = 'V',
    desc = 'Eight HE rounds for the M203. Fit the launcher to an M16, select the Ranger and press V to fire at the cursor. Demo improves accuracy.',
    stats = { {'Rounds','8'}, {'Range','960 px'}, {'Impact','Rifle grenade blast'} } },
  { id = 'm72', name = 'M72 LAW', sprite = 'reconLaw', crop = {2,7,96,26}, bulk = 6, max = 1, key = 'L',
    desc = 'Single-use rocket launcher. Select the Ranger and press L to fire at the cursor. Watch the backblast.',
    stats = { {'Rockets','1'}, {'Range','10 to 999 px'}, {'Limit','one per Ranger'} } },
  { id = 'c4', name = 'C4', sprite = 'reconGear12', crop = {19,11,43,43}, bulk = 4, key = 'X',
    desc = 'Press X and click near the Ranger. Stay nearby until the charge is armed, then clear the area. A nearby blast can set it off early.',
    stats = { {'Charges','2'}, {'Planting','10 s minus 1 s per Demo point'}, {'Fuse','30 seconds'}, {'Blast','TNT'} } },
  { id = 'knife', name = 'Combat knife', sprite = 'reconKnife', crop = { 0, 0, 45, 32 }, bulk = 1, max = 1,
    desc = 'A fighting knife. While the squad is covert, get behind an enemy who has not seen you, '
      .. 'select the soldier and right-click to kill him silently. While covert he no longer fights '
      .. 'hand to hand on his own; when overt his close combat damage is doubled.',
    stats = { { 'Takedown', 'covert, from behind, 80 px' }, { 'Overt', 'x2 close combat damage' } } },
}
squad.ITEM = {}
for i, it in ipairs(squad.ITEMS) do it.index = i squad.ITEM[it.id] = it end

-- the soldier's kit: a list of item ids (at most KIT_MAX)
function squad.kit(d)
  if type(d.reconKit) ~= 'table' then d.reconKit = {} end
  local kit = d.reconKit                     -- cleaned in place: callers keep the same table
  local n, i = {}, 1
  while kit[i] ~= nil do
    local id = kit[i]
    local it = squad.ITEM[id]
    if it and i <= squad.KIT_MAX and (n[id] or 0) < (it.max or squad.KIT_MAX) then
      n[id] = (n[id] or 0) + 1
      i = i + 1
    else
      table.remove(kit, i)
    end
  end
  return kit
end

function squad.itemCardLocked(it)
  local p=currentPlayer()
  return it.card and not (p and p.reconUnlocks and p.reconUnlocks[it.card])
end

-- adds an item to a soldier's kit; false + why when it can't
function squad.addItem(d, id)
  local it = squad.ITEM[id]
  local kit = squad.kit(d)
  if not it then return false, 'Unknown item' end
  if squad.itemCardLocked(it) then
    return false,'Draw the '..it.name..' kill card first.'
  end
  if it.ribbon and not squad.RIB.has(currentPlayer(),it.ribbon) then
    return false,'Earn '..squad.RIB.byID[it.ribbon].name..' first.'
  end
  if #kit >= squad.KIT_MAX then return false, 'Kit is full (' .. squad.KIT_MAX .. ' items)' end
  if squad.kitCount(d, id) >= (it.max or squad.KIT_MAX) then return false, 'Only one ' .. it.name:lower() .. ' per soldier' end
  kit[#kit + 1] = id
  return true
end

function squad.kitCount(d, id)
  local n = 0
  for _, k in ipairs(squad.kit(d)) do if k == id then n = n + 1 end end
  return n
end

function squad.kitBulk(d)
  local b = 0
  for _, k in ipairs(squad.kit(d)) do b = b + squad.ITEM[k].bulk end
  return b
end

-- puts the kit on the soldier for a mission
function squad.equip(soldier, d)
  soldier.reconBarKit = {}
  for _, id in ipairs(squad.kit(d)) do
    soldier.reconBarKit[id] = (soldier.reconBarKit[id] or 0) + 1
  end
  soldier.radio = squad.kitCount(d, 'radio')
  soldier.reconRadio = soldier.radio                 -- kept on death (vanilla clears radio): his body's radio
  soldier.reconV40 = squad.kitCount(d, 'v40') * 5
  soldier.reconM7A3CS = squad.kitCount(d, 'm7a3cs') * 3
  soldier.reconM34WP = squad.kitCount(d, 'm34wp') * 3
  soldier.reconMK3A2 = squad.kitCount(d, 'mk3a2') * 3
  soldier.frags = squad.kitCount(d, 'frag') * 4      -- an item is 4 grenades
  soldier.smoke = squad.kitCount(d, 'smoke') * 4
  soldier.bazooka = squad.kitCount(d, 'm72')
  soldier.reconHE40 = squad.kitCount(d, 'he40') * 8
  soldier.reconC4 = squad.kitCount(d, 'c4') * 2
  soldier.reconMines = squad.kitCount(d, 'mine')
  soldier.reconKnife = squad.kitCount(d, 'knife') > 0 or nil
  soldier.reconKitBulk = squad.kitBulk(d)
  squad.PHOTO.equip(soldier,d)
  if squad.MED then squad.MED.equip(soldier, d) end
  squad.AMMO.equip(soldier, d)
  squad.AMMO.rebulk(soldier)                         -- weapon + spare magazines + kit
  if type(soldier.speed) == 'number' then soldier.speed = soldier.speed * squad.AMMO.SPEED end
end

function squad.drawItem(g, it, cx, cy, box)
  local img = rawget(_G, it.sprite)
  if type(img) ~= 'userdata' then return end
  local c = it.crop
  it.quad = it.quad or love.graphics.newQuad(c[1], c[2], c[3], c[4], img:getDimensions())
  local s = math.min(box / c[3], box / c[4])
  g.setColor(1, 1, 1, 1)
  g.draw(img, it.quad, math.floor(cx - c[3] * s / 2), math.floor(cy - c[4] * s / 2), 0, s, s)
end

-- Demo skill and grenades: 0 at Demo 0, 1 at Demo 5 (the most it counts)
squad.DEMO_MAX = 5
function squad.demoFactor(s)
  local d = num(type(s.reconSkills) == 'table' and s.reconSkills.Demo, 0)
  return clamp(d / squad.DEMO_MAX, 0, 1)
end

-- the grenade just thrown (the game's throwFrag / throwSmoke) remembers the
-- thrower's Demo; when it lands its roll is cut (squad.demoRoll)
function squad.demoThrow(i)
  local p = currentPlayer()
  local s = p and p.deployedTroops and p.deployedTroops[i]
  local grenade=p and p.particles and p.particles[#p.particles]
  -- throwFrag has just charged one M67. Transfer the cost only on release.
  local special = s and squad.ITEM[s.reconSpecialThrow]
  if special and grenade and grenade.sprite=='frag' then
    s.reconSpecialThrow=nil
    s.frags=s.frags+1
    s[special.ammoField]=s[special.ammoField]-1
    grenade.sprite=special.sprite..'Thrown'
    grenade.xoffset,grenade.yoffset=8,8
  end
  if s and s.playerControlled==1 and s.faction=='allied' and not s.reconAboard and grenade
    and grenade.sprite=='smokeGrenade' then
    grenade.reconSquadSmoke=true
    if HELI.active and HELI.phase=='orbit' then grenade.reconMark=HELI.flight end
  end
  if not s or not s.reconThrowDemo then return end
  local f = s.reconThrowDemo
  s.reconThrowDemo = nil
  local t = p.particles and p.particles[#p.particles]
  if f > 0 and type(t) == 'table' then
    t.reconDemo = f
    R.demoParts = R.demoParts or {}
    R.demoParts[#R.demoParts + 1] = t
  end
end

function squad.demoRoll()
  local list = R.demoParts
  if not list or #list == 0 then return end
  for i = #list, 1, -1 do
    local t = list[i]
    if not t.reconDemo then
      table.remove(list, i)                          -- gone (the table was reused)
    elseif num(t.bounce, 0) == 1 then
      local k = 1 - 0.9 * t.reconDemo
      t.velocity = num(t.velocity, 0) * k
      if type(t.targetx) == 'number' then t.targetx = t.x + (t.targetx - t.x) * k end
      if type(t.targety) == 'number' then t.targety = t.y + (t.targety - t.y) * k end
      t.reconDemo = nil
      table.remove(list, i)
    end
  end
end

-- in the field: a selected soldier uses an item (G frag, C smoke, B mine, X C4)
squad.ITEM_KEYS = { g = 'frag', y = 'v40', h = 'mk3a2', j = 'm34wp', u = 'm7a3cs', c = 'smoke', b = 'mine', x = 'c4', v = 'he40', l = 'm72' }
function squad.useItem(p, key)
  local id = squad.ITEM_KEYS[key]
  if not id or not p then return false end
  if id=='m72' then squad.Orders.fireLAW(p) return true end
  if id=='he40' then squad.Orders.launch(p) return true end
  if id=='c4' then squad.Orders.arm(p) return true end
  local mx, my = love.mouse.getPosition()
  local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
  local wx, wy = sx + 640 + (mx - 640) / ZOOM.z, sy + 360 + (my - 360) / ZOOM.z
  local field = squad.ITEM[id].ammoField or ({ frag = 'frags', smoke = 'smoke', mine = 'reconMines' })[id]
  local anySelected, tooFar = false, false
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.selected and s.faction == 'allied' and num(s.dead, 0) == 0 and num(s.health, 0) >= squad.MED.DOWN
      and not s.reconCarriedBy
      and num(s.onFire, 0) < 1 and num(s.pinned, 0) == 0 and not (HELI.carried and HELI.carried[s]) then
      anySelected = true
      if num(s[field], 0) > 0 then
        if id == 'mine' then
          s[field] = s[field] - 1
          p.mineField = p.mineField or {}
          p.mineField[#p.mineField + 1] = { faction = 'allied', type = 'APMine', x = s.x, y = s.y, radius = 25,
            explo = 'apExplosion', flagged = 1, rotation = love.math.random() * math.pi * 2 }
          playSound('mineDrop')
          return true
        end
        -- Demo: up to twice as far (800 px -> 1600 at Demo 5) and up to 90%
        -- less scatter and roll (squad.demoThrow)
        local f = squad.demoFactor(s)
        local d = math.sqrt((s.x - wx) ^ 2 + (s.y - wy) ^ 2)
        if d < 800 * (squad.ITEM[id].rangeMult or 1) * (1 + f) then
          local spread = d / 8 * (1 - 0.9 * f)
          s.reconThrowDemo = f
          s.targetx, s.targety = s.x, s.y
          s.state = 'fragThrow1'
          s.fragx = wx + (love.math.random() * 2 - 1) * spread
          s.fragy = wy + (love.math.random() * 2 - 1) * spread
          s.reconSpecialThrow = squad.ITEM[id].ammoField and id or nil
          s.grenadeType = id == 'smoke' and 2 or 1
          s.stateTimer, s.actionTimer, s.targetPointer = 0.1, 5, 0
          return true
        end
        tooFar = true
      end
    end
  end
  if anySelected then
    playSound('neg' .. love.math.random(1, 15))
    if tooFar and type(p.textCue) == 'table' then
      p.textCue[#p.textCue + 1] = { name = 'too far', x = wx, y = wy, alpha = 255 }
    end
  end
  return anySelected
end

-- Visible bounds of the Steam icons, excluding transparent padding.
local magBounds = {
  ammoPan={17,17,15,16}, ammoBox={16,14,15,20},
  genericMag={19,20,8,9}, barMag={21,17,6,8}, brenMag={20,15,10,19},
  g43Mag={21,17,5,6}, m1CarbineMag={22,17,4,6}, m3Mag={23,18,3,14},
  mg15Mag={12,21,26,12}, mp40Mag={22,18,4,14}, ppshMag={18,17,14,15},
  stgMag={21,20,10,14}, tommyMag={23,18,3,8},
}

-- Live quantities override the deployment snapshot for consumables.
function squad.barCounts(s, counts)
  local med = s.reconMed or {}
  local live = { m72=s.bazooka, he40=s.reconHE40, camera=s.reconFilm, c4=s.reconC4, radio=s.radio, frag=s.frags, smoke=s.smoke, mine=s.reconMines,
    knife=s.reconKnife and 1 or 0, dressing=med.dressing, iv=med.iv, morphine=med.morphine, firstaid=med.firstaid }
  for _, it in ipairs(squad.ITEMS) do
    local n = it.ammoField and s[it.ammoField] or live[it.id]
    if n == nil then n = (s.reconBarKit or {})[it.id] or 0 end
    if n > 0 then counts[it.id] = (counts[it.id] or 0) + n end
  end
end

function squad.drawKitBar(g, p)
  if session then session.cameraBox,session.c4Box=nil,nil end
  local counts, magName = {}, nil
  local mags, magImg, pistols, armed = 0, nil, 0, 0
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.selected and s.faction == 'allied' and num(s.dead, 0) == 0 then
      if s.reconMagsLeft then
        armed = armed + 1
        mags = mags + num(s.reconMagsLeft, 0)
        if s.reconPistolMode then pistols = pistols + 1 end
        if not magImg and not s.reconPistolMode then
          magName = tostring(s.reconMagSprite)
          magImg = rawget(_G, magName)
        end
      end
      squad.barCounts(s, counts)
    end
  end
  if armed == 0 and not next(counts) then return end
  local x = squad.hudX(p) + squad.ROE.W + 10 + squad.STEALTH.W + 14   -- after the ROE and status boxes
  local y = 670
  local width=armed>0 and 120 or 0
  for _ in pairs(counts) do width=width+50 end
  local originX=x
  local shrink=width>1275-x
  if shrink then
    local scale=(1275-x)/width
    g.push() g.translate(x,y+20) g.scale(scale,scale) g.translate(-x,-y-20)
  end
  for _, it in ipairs(squad.ITEMS) do
    local n = counts[it.id]
    if n then
      if session and (it.id=='camera' or it.id=='c4') then
        local k=shrink and (1275-originX)/width or 1
        session[it.id..'Box']={x=originX+(x-originX-2)*k,y=y+20-22*k,size=44*k}
      end
      g.setColor(0, 0, 0, 0.55)
      g.rectangle('fill', x - 2, y - 2, 44, 44)
      g.setColor(0.86, 0.84, 0.76, 0.95)
      g.rectangle('fill', x, y, 40, 40)
      squad.drawItem(g, it, x + 20, y + 19, it.key and 26 or 32)
      -- key letter (top-left) and count (bottom-right)
      g.setFont(font(13))
      if it.key then
        g.setColor(0.13, 0.12, 0.09, 1)
        g.rectangle('fill', x, y, 15, 15)
        g.setColor(0.98, 0.88, 0.57, 1)
        g.printf(it.key, x, y, 15, 'center')
      end
      outlinedText(g, 'x' .. n, x, y + 25, 38, 'right', 1, 1, 1, 1)
      x = x + 50
    end
  end
  -- spare magazines: a counter of their own after the equipment (no box)
  if armed > 0 then
    local img = pistols < armed and (magImg or rawget(_G, 'genericMag')) or nil
    local cy = y + 20
    if type(img) == 'userdata' then
      local iw, ih = img:getDimensions()
      local crop = magBounds[magImg and magName or 'genericMag']
      local ox, oy = iw/2, ih/2
      if crop and iw == 50 and ih == 50 then
        iw, ih = crop[3], crop[4]
        ox, oy = crop[1]+iw/2, crop[2]+ih/2
      end
      local sc = 38 / math.max(iw, ih)
      g.setColor(0, 0, 0, 0.6)
      g.draw(img, x + 21, cy + 1, 0, sc, sc, ox, oy)
      g.setColor(1, 1, 1, 1)
      g.draw(img, x + 20, cy, 0, sc, sc, ox, oy)
    else
      local s1 = nil
      for _, s in ipairs(p.deployedTroops or {}) do
        if s.selected and s.reconPistolTag then s1 = s break end
      end
      local pw = s1 and squad.PISTOL[s1.reconPistolTag]
      if pw then SQ.drawWeaponSprite(g, pw, pw.tag, x + 12, cy, 0.8) end
    end
    g.setFont(font(16))
    local text = (pistols == armed) and 'pistol' or ('x' .. mags)
    local red = mags == 0
    outlinedText(g, text, x + (img and 44 or 30), cy - 9, 80, 'left', 1, red and 0.35 or 1, red and 0.3 or 1, 1)
  end
  if shrink then g.pop() end
end

-- HUD line: what the selected soldiers carry
function squad.kitHud(p)
  local mk, wp, cs, v40 = 0, 0, 0, 0
  local f, sm, mi, c4, he, law, any = 0, 0, 0, 0, 0, 0, false
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.selected and s.faction == 'allied' and num(s.dead, 0) == 0 then
      any = true
      v40 = v40 + num(s.reconV40,0)
      cs = cs + num(s.reconM7A3CS,0)
      wp = wp + num(s.reconM34WP,0)
      mk = mk + num(s.reconMK3A2,0)
      law = law + num(s.bazooka,0)
      he = he + num(s.reconHE40,0)
      c4 = c4 + num(s.reconC4, 0)
      f, sm, mi = f + num(s.frags, 0), sm + num(s.smoke, 0), mi + num(s.reconMines, 0)
    end
  end
  if not any then return nil end
  return string.format('G frag %d   C smoke %d   B mine %d   X C4 %d', f, sm, mi, c4)..(he>0 and '   V 40mm '..he or '')
    ..(v40>0 and '   Y V40 '..v40 or '')
    ..(mk>0 and '   H MK3A2 '..mk or '')..(wp>0 and '   J M34WP '..wp or '')
    ..(cs>0 and '   U M7A3 CS '..cs or '')..(law>0 and '   L M72 '..law or '')
end

