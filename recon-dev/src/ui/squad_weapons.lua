--@export focused, drawCardWeapon, drawModal
-- "20 rds, Suppressor, M203"
function SQ.setupText(w, rw)
  local t = rw.rounds and (tostring(rw.rounds) .. ' rds') or 'Standard issue'
  for _, slot in ipairs(w.attach or {}) do
    local o = attachOption(w, slot.key, rw[slot.key])
    if o and o.capacity then t = o.capacity .. ' rds' end
    if o and o.id ~= 'none' then t = t .. ', ' .. o.name end
  end
  return t
end

-- the customize folder's option rows: magazine first, then each attachment slot
function SQ.customRows(w)
  local rows = {}
  if w.mags and #w.mags > 1 then
    local opts = {}
    for _, m in ipairs(w.mags) do opts[#opts + 1] = { name = m.rounds .. ' round', rounds = m.rounds } end
    rows[1] = { label = 'Magazine', key = 'rounds', options = opts }
  end
  for _, slot in ipairs(w.attach or {}) do rows[#rows + 1] = { label = slot.label, key = slot.key, options = slot.options } end
  return rows
end

function SQ.optRect(r, i)
  return 470 + (i - 1) * 185, SQ.HF_FOLD + 34 + (r - 1) * 62, 170, 40
end

function focused()
  local r = squad.roster()
  return r[squadFocus] or r[1]
end

function SQ.cardRect(i)
  if squadModal=='weapons' and #RECON_WEAPONS>8 then
    local step=math.min(58,math.floor(414/math.ceil(#RECON_WEAPONS/3)))
    return 302+((i-1)%3)*108,180+math.floor((i-1)/3)*step,103,step-3
  end
  return 305 + ((i - 1) % 2) * 165, 180 + math.floor((i - 1) / 2) * 102, 150, 96
end

function SQ.drawButton(g, b, text, selected, hot)
  g.setColor(selected and 0.30 or 0.20, selected and 0.36 or 0.24, selected and 0.20 or 0.15, 1)
  g.rectangle('fill', b.x, b.y, b.w, b.h)
  g.setColor(hot and 0.98 or 0.55, hot and 0.88 or 0.50, hot and 0.57 or 0.35, 1)
  g.rectangle('line', b.x + 0.5, b.y + 0.5, b.w - 1, b.h - 1)
  g.setColor(0.95, 0.92, 0.80, 1)
  g.setFont(typeFont(18))
  g.printf(text, b.x, b.y + (b.h - typeFont(18):getHeight()) / 2, b.w, 'center')
end

function SQ.drawWeaponSprite(g, w, tag, cx, cy, s)
  local img, quad, ww, wh = weaponArt(w, tag)
  if img then
    g.setColor(1, 1, 1, 1)
    g.draw(img, quad, math.floor(cx - ww * s / 2), math.floor(cy - wh * s / 2), 0, s, s)
  end
end

-- the soldier card's weapon and pistol, the Equipment button and kit
function drawCardWeapon(g, dude, mx, my)
  local rw, w = soldierWeapon(dude)
  local hot = inRect(mx, my, SQ.WEAP_AREA.x, SQ.WEAP_AREA.y, SQ.WEAP_AREA.w, SQ.WEAP_AREA.h) and not squadModal
  g.setColor(hot and 0.30 or INK2[1], hot and 0.22 or INK2[2], hot and 0.05 or INK2[3], 1)
  g.setFont(typeFont(22))
  local b = SQ.EQUIP_BTN
  local cx = b.x + b.w / 2
  g.printf('Weapon:  ' .. w.name, cx - 120, 70, 240, 'center')
  SQ.drawWeaponSprite(g, w, squad.weaponTag(dude), cx, 125, math.min(2, 64 / w.crop[4]))
  local pw = squad.pistolOf(dude)
  local phot = inRect(mx, my, SQ.PIST_AREA.x, SQ.PIST_AREA.y, SQ.PIST_AREA.w, SQ.PIST_AREA.h) and not squadModal
  g.setColor(phot and 0.30 or INK2[1], phot and 0.22 or INK2[2], phot and 0.05 or INK2[3], 1)
  g.setFont(typeFont(22))
  g.printf('Pistol:  ' .. pw.name, cx - 130, 162, 260, 'center')
  SQ.drawWeaponSprite(g, pw, pw.tag, cx, 207, 1.5)
  SQ.drawButton(g, SQ.EQUIP_BTN, 'Equipment', false, inRect(mx, my, SQ.EQUIP_BTN.x, SQ.EQUIP_BTN.y, SQ.EQUIP_BTN.w, SQ.EQUIP_BTN.h) and not squadModal)
  local kit = squad.kit(dude)
  for i = 1, squad.KIT_MAX do
    local x, y = b.x + (i - 1) * 46, b.y + b.h + 6
    g.setColor(0.86, 0.84, 0.76, 1)
    g.rectangle('fill', x, y, 40, 40)
    g.setColor(0.45, 0.42, 0.35, 1)
    g.rectangle('line', x + 0.5, y + 0.5, 39, 39)
    if kit[i] then squad.drawItem(g, squad.ITEM[kit[i]], x + 20, y + 20, 30) end
  end
  -- total bulk: weapon + spare magazines + kit (hover: what makes it up and what it does)
  local _, total = squad.bulkParts(dude)
  local ty = b.y + b.h + 50
  SQ.BULK_TEXT = { x = b.x, y = ty, w = 180, h = 20 }
  SQ.bulkHover = inRect(mx, my, b.x, ty, 180, 20) and not squadModal
  g.setColor(SQ.bulkHover and 0.30 or INK2[1], SQ.bulkHover and 0.22 or INK2[2], SQ.bulkHover and 0.05 or INK2[3], 1)
  g.setFont(typeFont(16))
  g.print(string.format('Total bulk: %g', total), b.x, ty)
end

-- the bulk breakdown under the mouse (drawn over the perks)
function SQ.drawBulkTip(g, dude, mx, my)
  local rows, total = squad.bulkParts(dude)
  local fx = squad.bulkEffects(dude, total)
  local f = typeFont(15)
  local lh = f:getHeight() + 3
  local w, h = 330, (#rows + #fx + 4) * lh + 18
  local x, y = math.min(mx + 16, 1270 - w), math.min(my + 12, 712 - h)
  g.setColor(0, 0, 0, 0.35)
  g.rectangle('fill', x + 4, y + 4, w, h)
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', x, y, w, h)
  g.setColor(0.45, 0.42, 0.35, 1)
  g.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
  g.setFont(f)
  local ty = y + 8
  local function row(a, b, bold)
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.print(a, x + 12, ty)
    if b then g.printf(b, x + 12, ty, w - 24, 'right') end
    if bold then g.line(x + 12, ty + lh - 2, x + w - 12, ty + lh - 2) end
    ty = ty + lh
  end
  row('Bulk', nil, true)
  for _, r in ipairs(rows) do row(r[1], string.format('%g', squad.AMMO.round1(r[2]))) end
  row('Total', string.format('%g', total))
  ty = ty + 4
  row('In the field', nil, true)
  for _, r in ipairs(fx) do row(r[1], r[2]) end
end

-- what each skill does (the numbers the field code uses), at level L
local function pct(v) return string.format('%d%%', math.min(100, math.floor(v + 0.5))) end
local function inSecs(v) return string.format('%.1f s', v) end
SQ.SKILL_FX = {
  Combat = { 'Aim and reactions in a firefight.', {
    { 'Combat skill', function(L,d) return tostring(30 + num(d and d.reconRibbonCBT,0) + squad.MEDALS.combat(d) + COMBAT_PER_POINT * L) end } } },
  Medic = { 'Saving downed Rangers, and healing at base.', {
    { 'Field dressing works', function(L) return pct(30 + 10 * L) end },
    { '   stabilized for', function(L) return string.format('60-%d s', 120 + 30 * L) end },
    { 'IV works', function(L) return pct(15 + 15 * L) end },
    { '   stabilized for', function(L) return string.format('150-%d s', 270 + 60 * L) end },
    { 'Morphine works', function(L) return pct(45 + 6 * L) end },
    { '   stabilized for', function(L) return string.format('15-%d s', 30 + 6 * L) end },
    { 'First aid kit heals', function(L) return tostring(25 + 2 * L) end },
    { 'His own healing a day', function(L) return tostring(5 + L) end } },
    '+5% for each able Ranger within 400 px of the medic.' },
  Demo = { 'Grenades, and disarming booby traps.', {
    { 'Grenade throw range', function(L) return string.format('%d px', 800 + 160 * L) end },
    { 'Grenade scatter and roll', function(L) return L > 0 and string.format('-%d%%', 18 * L) or '0%' end },
    { 'Disarming a trap', function(L) return pct(10 * L) end } },
    'Disarming: +5% for each Ranger within 250 px.' },
  Spot = { 'Seeing the enemy and finding things.', {
    { 'Spot range', function(L) return string.format('+%d px', 100 * L) end },
    { 'Spotting enemy troops', function(L) return pct(30 + 5 * L) end },
    { 'Finding hidden things', function(L) return pct(30 + 10 * L) end },
    { 'Looks around every', function(L) return inSecs((200 - 10 * L) / 20) end },
    { 'A search takes', function(L) return inSecs((120 - 10 * L) / 20) end } },
    '+5% for each Ranger within 250 px.' },
  Stealth = { 'Moving without being seen or heard.', {
    { 'Unseen when a VC looks', function(L) return pct(30 + 10 * L) end },
    { 'Steps that can be heard', function(L) return pct(69 - 10 * L) end },
    { 'Hiding tracks takes', function(L) return inSecs(math.max(10, 100 - 10 * L) / 30) end } },
    'Unseen: +5% for each Ranger within 250 px. Noise also grows with bulk.' },
  Comms = { 'Getting radio calls through.', {
    { 'Radio call gets through', function(L) return pct(50 + 5 * L) end } },
    'Plus the signal, and +10% on high power. The best Comms man carrying a radio makes the call.' },
  Viet = { 'Reading the enemy and talking to villagers.', {
    { 'Reading tracks (each detail)', function(L) return pct(30 + 5 * L) end },
    { 'Questioning a villager', function(L) return pct(25 + 15 * L) end } } },
}

function SQ.skillRowAt(mx, my, lx)
  for i, name in ipairs(SKILLS) do
    local _, y = plusRect(i)
    if inRect(mx, my, lx, y - 2, 240, 28) then return name end
  end
  return nil
end

function SQ.drawSkillTip(g, name, level, mx, my, soldier)
  local fx = SQ.SKILL_FX[name]
  if not fx then return end
  local f = typeFont(15)
  local lh = f:getHeight() + 3
  local w = 400
  local _, noteLines = f:getWrap(fx[3] or '', w - 24)
  local _, descLines = f:getWrap(fx[1], w - 24)
  local h = (#descLines + #fx[2] + 2 + (fx[3] and #noteLines or 0)) * lh + 26
  local x, y = math.min(mx + 16, 1270 - w), math.min(my + 12, 712 - h)
  g.setColor(0, 0, 0, 0.35)
  g.rectangle('fill', x + 4, y + 4, w, h)
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', x, y, w, h)
  g.setColor(0.45, 0.42, 0.35, 1)
  g.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
  g.setFont(f)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  local ty = y + 8
  g.print(string.format('%s  %d/5', name, level), x + 12, ty)
  g.printf('Now', x + 12, ty, w - 104, 'right')
  if level < 5 then g.printf('Next', x + 12, ty, w - 24, 'right') end
  g.line(x + 12, ty + lh - 2, x + w - 12, ty + lh - 2)
  ty = ty + lh + 2
  for _, l in ipairs(descLines) do g.print(l, x + 12, ty) ty = ty + lh end
  for _, r in ipairs(fx[2]) do
    g.print(r[1], x + 12, ty)
    g.printf(r[2](level,soldier), x + 12, ty, w - 104, 'right')
    if level < 5 then g.printf(r[2](level + 1,soldier), x + 12, ty, w - 24, 'right') end
    ty = ty + lh
  end
  if fx[3] then
    ty = ty + 6
    g.setColor(INK2[1], INK2[2], INK2[3], 0.75)
    for _, l in ipairs(noteLines) do g.print(l, x + 12, ty) ty = ty + lh end
  end
end

-- the same manila folder, held landscape: a page above the fold, a page below
function SQ.drawFolderH(g, mx, my)
  g.setColor(0, 0, 0, 0.5)
  g.rectangle('fill', 0, 0, 1280, 720)
  g.setColor(0.70, 0.58, 0.34, 1)
  g.rectangle('fill', SQ.HF.x, SQ.HF.y, SQ.HF.w, SQ.HF.h)
  g.rectangle('fill', SQ.HF.x - 18, SQ.HF.y + 40, 22, 170)                        -- tab
  g.setColor(0.55, 0.45, 0.25, 1)
  g.rectangle('line', SQ.HF.x + 0.5, SQ.HF.y + 0.5, SQ.HF.w - 1, SQ.HF.h - 1)
  g.rectangle('fill', SQ.HF.x + 10, SQ.HF_FOLD - 3, SQ.HF.w - 20, 6)                 -- fold
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', SQ.HF.x + 18, SQ.HF.y + 20, SQ.HF.w - 36, SQ.HF_FOLD - SQ.HF.y - 30) -- top page
  g.rectangle('fill', SQ.HF.x + 18, SQ.HF_FOLD + 10, SQ.HF.w - 36, SQ.HF.y + SQ.HF.h - SQ.HF_FOLD - 30)
  local c = SQ.HF_CLOSE
  g.setColor(inRect(mx, my, c.x, c.y, c.w, c.h) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(6)
  g.line(c.x + 7, c.y + 7, c.x + c.w - 7, c.y + c.h - 7)
  g.line(c.x + c.w - 7, c.y + 7, c.x + 7, c.y + c.h - 7)
  g.setLineWidth(1)
end

function SQ.drawIntelFolder(g, mx, my)
  g.setColor(0, 0, 0, 0.5)
  g.rectangle('fill', 0, 0, 1280, 720)
  g.setColor(0.70, 0.58, 0.34, 1)
  g.rectangle('fill', SQ.MF.x, SQ.MF.y, SQ.MF.w, SQ.MF.h)
  g.rectangle('fill', SQ.MF.x + 30, SQ.MF.y - 18, 170, 22)
  g.setColor(0.55, 0.45, 0.25, 1)
  g.rectangle('line', SQ.MF.x + 0.5, SQ.MF.y + 0.5, SQ.MF.w - 1, SQ.MF.h - 1)
  g.rectangle('fill', SQ.MF.x + SQ.MF.w / 2 - 3, SQ.MF.y + 10, 6, SQ.MF.h - 20)          -- fold
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', SQ.MF.x + 20, SQ.MF.y + 18, SQ.MF.w / 2 - 30, SQ.MF.h - 36)        -- left page
  g.rectangle('fill', SQ.MF.x + SQ.MF.w / 2 + 10, SQ.MF.y + 18, SQ.MF.w / 2 - 30, SQ.MF.h - 36)
  local c = SQ.MF_CLOSE
  g.setColor(inRect(mx, my, c.x, c.y, c.w, c.h) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(6)
  g.line(c.x + 7, c.y + 7, c.x + c.w - 7, c.y + c.h - 7)
  g.line(c.x + c.w - 7, c.y + 7, c.x + 7, c.y + c.h - 7)
  g.setLineWidth(1)
end

function SQ.statRows(tag)
  local st = weaponStats(tag) or {}
  local rof = st.action == 'auto' and st.rofTime and (math.floor(60 / st.rofTime + 0.5) .. ' rpm') or tostring(st.action or '?')
  return {
    { 'Action', tostring(st.action or '?') }, { 'Magazine', tostring(st.maxAmmo or '?') .. ' rounds' },
    { 'Range', tostring(st.range or '?') }, { 'Damage', tostring(st.damage or '?') },
    { 'Rate of fire', rof }, { 'Recoil', tostring(st.recoil or '?') },
    { 'Bulk', tostring(st.bulk or '?') }, { 'Jam chance', tostring(st.jamPercent or '?') .. '%' },
  }
end

function drawModal(g)
  local mx, my = love.mouse.getPosition()
  local dude = focused()
  if not dude then squadModal = nil return end
  if squadModal == 'customize' then SQ.drawFolderH(g, mx, my) else SQ.drawIntelFolder(g, mx, my) end
  local rw, cur = soldierWeapon(dude)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  if squadModal == 'weapons' then
    g.setFont(typeFont(24))
    g.print('Weapons', 308, 140)
    g.setFont(typeFont(14))
    g.print(tostring(dude.name), 420, 148)
    for i, w in ipairs(RECON_WEAPONS) do
      local x, y, cw, ch = SQ.cardRect(i)
      local hot = inRect(mx, my, x, y, cw, ch)
      if w == cur then
        g.setColor(0.86, 0.82, 0.66, 1)
        g.rectangle('fill', x, y, cw, ch)
      end
      g.setColor(hot and 0.70 or 0.45, hot and 0.55 or 0.42, hot and 0.20 or 0.35, 1)
      g.rectangle('line', x + 0.5, y + 0.5, cw - 1, ch - 1)
      local compact=ch<=55
      local area=ch-(compact and 17 or 24)
      local scale=math.min(compact and 1.2 or 2,(cw-6)/w.crop[3],(area-2)/w.crop[4])
      SQ.drawWeaponSprite(g,w,w.tag,x+cw/2,y+area/2,scale)
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(compact and 12 or 18))
      g.printf(w.name, x, y + ch - (compact and 16 or 24), cw, 'center')
    end
    -- right page: the soldier's weapon's stats
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(24))
    g.print(cur.name, 668, 140)
    g.setFont(typeFont(18))
    g.setFont(typeFont(14))
    g.print(SQ.setupText(cur, rw), 668, 170)
    g.setFont(typeFont(18))
    for i, row in ipairs(SQ.statRows(squad.weaponTag(dude))) do
      g.print(row[1] .. ':', 668, 196 + (i - 1) * 32)
      g.print(row[2], 820, 196 + (i - 1) * 32)
    end
    -- spare magazines: < n >
    if squad.noSpareAmmo(dude) then
      g.print(squad.magRounds(dude) .. ' rounds, no spare belts', 668, SQ.MAG_DN.y + 4)
    else
      local n, r = squad.mags(dude), squad.magRounds(dude)
      g.print('Spare mags:', 668, SQ.MAG_DN.y + 4)
      for _, bt in ipairs({ { SQ.MAG_DN, '<', n > 0 }, { SQ.MAG_UP, '>', n < squad.magsMax(dude) } }) do
        local b = bt[1]
        SQ.drawButton(g, b, bt[2], false, bt[3] and inRect(mx, my, b.x, b.y, b.w, b.h))
      end
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(20))
      g.printf(tostring(n), SQ.MAG_DN.x + SQ.MAG_DN.w, SQ.MAG_DN.y + 3, SQ.MAG_UP.x - SQ.MAG_DN.x - SQ.MAG_DN.w, 'center')
      g.setFont(typeFont(14))
      g.print(string.format('%d rounds, bulk +%g', n * r, squad.AMMO.round1(squad.magBulk(dude))), 668, SQ.MAG_DN.y + 36)
    end
    SQ.drawButton(g, SQ.CUSTOM_BTN, 'Customize weapon', false, inRect(mx, my, SQ.CUSTOM_BTN.x, SQ.CUSTOM_BTN.y, SQ.CUSTOM_BTN.w, SQ.CUSTOM_BTN.h))
  elseif squadModal == 'pistols' then
    g.setFont(typeFont(24))
    g.print('Pistols', 308, 140)
    g.setFont(typeFont(14))
    g.print(tostring(dude.name), 420, 148)
    local curP = squad.pistolOf(dude)
    for i, w in ipairs(squad.pistolsUnlocked()) do
      local x, y, cw, ch = SQ.cardRect(i)
      local hot = inRect(mx, my, x, y, cw, ch)
      if w == curP then
        g.setColor(0.86, 0.82, 0.66, 1)
        g.rectangle('fill', x, y, cw, ch)
      end
      g.setColor(hot and 0.70 or 0.45, hot and 0.55 or 0.42, hot and 0.20 or 0.35, 1)
      g.rectangle('line', x + 0.5, y + 0.5, cw - 1, ch - 1)
      SQ.drawWeaponSprite(g, w, w.tag, x + cw / 2, y + 38, 2)
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(18))
      g.printf(w.name, x, y + ch - 24, cw, 'center')
    end
    -- right page: the pistol's stats and story
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(24))
    g.print(curP.name, 668, 140)
    g.setFont(typeFont(14))
    g.print(curP.title, 668, 170)
    local st = weaponStats(curP.tag) or {}
    g.setFont(typeFont(18))
    local rows = { { 'Action', 'semi' }, { 'Magazine', tostring(st.maxAmmo or '?') .. ' rounds' },
      { 'Range', tostring(st.range or '?') }, { 'Damage', tostring(st.damage or '?') },
      { 'Recoil', tostring(st.recoil or '?') }, { 'Bulk', '0' }, { 'Jam chance', tostring(st.jamPercent or '?') .. '%' } }
    for i, row in ipairs(rows) do
      g.print(row[1] .. ':', 668, 196 + (i - 1) * 30)
      g.print(row[2], 820, 196 + (i - 1) * 30)
    end
  elseif squadModal == 'customize' then
    -- top page: the weapon, zoomed in
    g.setFont(typeFont(24))
    g.print('Customize: ' .. cur.name, SQ.HF.x + 40, SQ.HF.y + 34)
    g.setFont(typeFont(14))
    g.print(tostring(dude.name), SQ.HF.x + 40, SQ.HF.y + 66)
    local tag = squad.weaponTag(dude)
    local _, _, ww, wh = weaponArt(cur, tag)
    local zs = math.min(9, math.floor(680 / math.max(1, ww or 56)), math.floor(190 / math.max(1, wh or 32)))
    SQ.drawWeaponSprite(g, cur, tag, SQ.HF.x + SQ.HF.w / 2, SQ.HF.y + 175, zs)
    -- bottom page: the options
    for r, row in ipairs(SQ.customRows(cur)) do
      local _, y = SQ.optRect(r, 1)
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(20))
      g.print(row.label .. ':', SQ.HF.x + 44, y + 8)
      for i, o in ipairs(row.options) do
        local x, oy, bw, bh = SQ.optRect(r, i)
        local on = (row.key == 'rounds') and (o.rounds == rw.rounds) or (rw[row.key] == o.id)
        local need=squad.optionLock(cur,row.key,o)
        if need then
          g.setColor(.36,.29,.22,1)
          g.rectangle('fill',x,oy,bw,bh)
          g.setFont(typeFont(14))
          g.setColor(1,.91,.71,1)
          g.printf(o.name,x,oy+2,bw,'center')
          g.setFont(typeFont(11))
          g.printf('LOCKED - '..squad.CARD[need].title,x,oy+21,bw,'center')
        else
          SQ.drawButton(g,{x=x,y=oy,w=bw,h=bh},o.name,on,inRect(mx,my,x,oy,bw,bh))
        end
      end
    end
    local st = weaponStats(tag) or {}
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(16))
    g.printf(string.format('Range %s   Bulk %s   Magazine %s   Jam %s%%', tostring(st.range or '?'), tostring(st.bulk or '?'), tostring(st.maxAmmo or '?'), tostring(st.jamPercent or '?')),
      SQ.HF.x + 190, SQ.BACK2.y + 9, SQ.HF.w - 230, 'right')
    SQ.drawButton(g, SQ.BACK2, 'Back', false, inRect(mx, my, SQ.BACK2.x, SQ.BACK2.y, SQ.BACK2.w, SQ.BACK2.h))
  elseif squadModal == 'equipment' then
    g.setFont(typeFont(24))
    g.print('Equipment', 308, 140)
    g.setFont(typeFont(14))
    g.print(tostring(dude.name), 450, 148)
    local kit = squad.kit(dude)
    local show, fromSlot = nil, nil              -- the item under the mouse, for the right page
    -- left page: the items
    for i, it in ipairs(squad.ITEMS) do
      local x, y, w, h = SQ.tileRect(i)
      local hot = inRect(mx, my, x, y, w, h)
      local locked=squad.itemCardLocked(it) or it.ribbon and not squad.RIB.has(currentPlayer(),it.ribbon)
      local full = locked or #kit >= squad.KIT_MAX or squad.kitCount(dude, it.id) >= (it.max or squad.KIT_MAX)
      if hot then show = it end
      g.setColor(hot and 0.86 or 0.90, hot and 0.82 or 0.88, hot and 0.66 or 0.80, 1)
      g.rectangle('fill', x, y, w, h)
      g.setColor(hot and 0.70 or 0.45, hot and 0.55 or 0.42, hot and 0.20 or 0.35, 1)
      g.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
      squad.drawItem(g, it, x + w / 2, y + (locked and 21 or 16), locked and 18 or 28)
      if full then
        g.setColor(0.93, 0.91, 0.84, 0.55)
        g.rectangle('fill', x + 1, y + 1, w - 2, h - 2)
      end
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(11))
      if locked then g.printf('LOCKED',x,y+1,w,'center') end
      g.printf(it.id=='sandals' and 'Sandals' or it.name,x+1,y+31,w-2,'center')
    end
    -- carried slots
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(18))
    g.print(string.format('Carried (%d/%d)', #kit, squad.KIT_MAX), 308, SQ.KIT_LABEL_Y)
    g.setFont(typeFont(14))
    g.printf(string.format('Bulk +%g', squad.kitBulk(dude)), 470, SQ.KIT_LABEL_Y + 3, 160, 'right')
    for i = 1, squad.KIT_MAX do
      local x, y, w, h = SQ.slotRect(i)
      local hot = kit[i] and inRect(mx, my, x, y, w, h)
      if hot then show, fromSlot = squad.ITEM[kit[i]], true end
      g.setColor(0.86, 0.84, 0.76, 1)
      g.rectangle('fill', x, y, w, h)
      g.setColor(hot and 0.80 or 0.45, hot and 0.10 or 0.42, hot and 0.08 or 0.35, 1)
      g.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
      if kit[i] then squad.drawItem(g, squad.ITEM[kit[i]], x + w / 2, y + h / 2, 44) end
    end
    -- right page: the item under the mouse, else how it works
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    if show then
      g.setFont(typeFont(24))
      g.print(show.id=='lens' and 'Quick Acquisition Lens' or show.name, 668, 140)
      -- the description and the rows, wrapped inside the page (x 668-978):
      -- smaller type until it all fits above the bottom note (y 540)
      local rows = {}
      for _, row in ipairs(show.stats or {}) do rows[#rows + 1] = { row[1] .. ':', row[2] } end
      rows[#rows + 1] = { 'Bulk:', '+' .. show.bulk }
      if show.key then rows[#rows + 1] = { 'Use:', show.key .. ' (soldier selected)' } end
      local sizes = { { 15, 17 }, { 14, 15 }, { 13, 14 }, { 12, 13 } }
      for k, sz in ipairs(sizes) do
        local fd, fr = typeFont(sz[1]), typeFont(sz[2])
        local _, dl = fd:getWrap(show.desc, 310)
        local h = #dl * fd:getHeight() + 18
        for _, r in ipairs(rows) do
          local _, vl = fr:getWrap(r[2], 188)
          h = h + math.max(1, #vl) * fr:getHeight() + 8
        end
        if 180 + h <= 540 or k == #sizes then
          g.setFont(fd)
          g.printf(show.desc, 668, 180, 310, 'left')
          local y = 180 + #dl * fd:getHeight() + 18
          g.setFont(fr)
          for _, r in ipairs(rows) do
            local _, vl = fr:getWrap(r[2], 188)
            g.printf(r[1], 668, y, 118, 'left')
            g.printf(r[2], 790, y, 188, 'left')
            y = y + math.max(1, #vl) * fr:getHeight() + 8
          end
          break
        end
      end
      g.setFont(typeFont(15))
      g.setColor(0.30, 0.22, 0.05, 1)
      local locked=show.ribbon and not squad.RIB.has(currentPlayer(),show.ribbon)
      local needsCard=squad.itemCardLocked(show)
      g.print(needsCard and ('Draw the '..show.name..' kill card to unlock.') or locked and ('Earn '..squad.RIB.byID[show.ribbon].name..' to unlock.') or fromSlot and 'Click to take it out.' or 'Click to add it.',668,548)
    else
      g.setFont(typeFont(24))
      g.print('Kit', 668, 140)
      g.setFont(typeFont(15))
      g.printf('Point at an item for its details. Click an item to add it to the kit, '
        .. 'click a carried item to take it out. Up to ' .. squad.KIT_MAX .. ' items; they go on '
        .. 'every mission. A mission needs at least one radio in the squad.', 668, 180, 310, 'left')
    end
    if SQ.equipMsg and love.timer.getTime() < SQ.equipMsgT then
      g.setColor(0.80, 0.10, 0.08, 1)
      g.setFont(typeFont(16))
      g.printf(SQ.equipMsg, 650, 574, 340, 'center')
    end
  end
end

