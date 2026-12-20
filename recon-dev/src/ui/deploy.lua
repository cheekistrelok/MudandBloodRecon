--@export (none)
-- ---- deploy folder: the mission map; click a clearing to land there ----
SQ.deployMsg, SQ.deployMsgT = nil, 0
function squad.drawDeploy(g)
  local tex = textures()
  local mx, my = love.mouse.getPosition()
  g.setColor(1, 1, 1, 1)
  g.draw(tex.left, 0, 0, 0, 10, 10)
  g.draw(tex.right, 605, 0, 0, 10, 10)
  g.setColor(0.42, 0.40, 0.34, 1)
  g.rectangle('fill', 590, 0, 15, 720)
  g.setColor(0.30, 0.28, 0.24, 1)
  g.rectangle('fill', 0, 0, 1280, 12)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(26))
  g.print(R.selMission and ('Operation ' .. tostring(R.selMission.name)) or 'Insertion', 18, 24)
  drawMap(g, {}, true)
  -- landing zone under the mouse: green if a helicopter fits, red if not
  local pl = R.plan
  if pl and not squad.OPS.foot() and inRect(mx, my, MAP.gx, MAP.gy, MAP.size, MAP.size) then
    local wx = (mx - MAP.gx) / MAP.size * R.mapW
    local wy = (my - MAP.gy) / MAP.size * R.mapH
    local ok = JUNGLE.lzClear(wx, wy)
    local rr = math.max(4, JUNGLE.LZR / R.mapW * MAP.size)
    g.setLineWidth(2)
    if ok then g.setColor(0.10, 0.55, 0.15, 1) else g.setColor(0.80, 0.10, 0.08, 1) end
    g.circle('line', mx, my, rr)
    g.line(mx - rr - 4, my, mx - rr + 3, my)
    g.line(mx + rr - 3, my, mx + rr + 4, my)
    g.line(mx, my - rr - 4, mx, my - rr + 3)
    g.line(mx, my + rr - 3, mx, my + rr + 4)
    g.setLineWidth(1)
    g.setFont(inkFont(14))
    g.print(ok and ('LZ  ' .. sectorName(wx, wy)) or 'NO ROOM TO LAND', mx + rr + 6, my - rr - 14)
  end
  -- right page: intel
  local intel = (R.plan and R.plan.intel) or {}
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(26))
  g.print('Intel', 650, 24)
  local signalText = ({ Poor = 'Poor (-10% to radio calls)', Normal = 'Normal', Good = 'Good (+10% to radio calls)' })[intel.signal or 'Normal']
  if intel.signalKnown == false then signalText = 'Unknown' end
  local weatherText = intel.weather or ''
  if intel.weatherKnown == false then weatherText = 'Unknown' end
  local rows = {
    { 'Enemy force:', squad.VC.intelText(intel, 'force') }, { 'QRF forces:', squad.VC.intelText(intel, 'qrf') },
    { 'QRF readiness:', squad.VC.intelText(intel, 'ready') }, { 'Devices:', squad.VC.intelText(intel, 'booby') },
    { 'Battle conditions:', '' },
    { 'Radio signal:', signalText or '' }, { 'Weather:', weatherText },
  }
  for i, r in ipairs(rows) do
    local y = 96 + (i - 1) * 46
    g.setFont(typeFont(22))
    g.print(r[1], 660, y)
    g.setFont(typeFont(20))
    g.print(r[2], 860, y + 2)
    g.setColor(0.55, 0.50, 0.40, 0.6)
    g.line(660, y + 32, 1230, y + 32)
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
  end
  -- insertion time: < 0700 >
  do
    local y = 96 + #rows * 46
    local hour = R.plan and R.plan.hour or 7
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(22))
    g.print('Insertion time:', 660, y)
    for _, b in ipairs({ { SQ.HOUR_L, '<' }, { SQ.HOUR_R, '>' } }) do
      local r = b[1]
      local hot = inRect(mx, my, r[1], r[2], r[3], r[4])
      g.setColor(hot and 0.30 or INK2[1], hot and 0.22 or INK2[2], hot and 0.05 or INK2[3], 1)
      g.rectangle('line', r[1] + 0.5, r[2] + 0.5, r[3] - 1, r[4] - 1)
      g.printf(b[2], r[1], r[2] + 2, r[3], 'center')
    end
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    local dark = CLOCK.dark(hour * 60)
    g.printf(CLOCK.text(hour * 60), 892, y + 2, 70, 'center')
    g.setFont(typeFont(18))
    g.print(dark >= 1 and 'night' or (dark > 0 and 'dusk / dawn' or 'day'), 1006, y + 5)
    g.setColor(0.55, 0.50, 0.40, 0.6)
    g.line(660, y + 32, 1230, y + 32)
  end
  -- the mission: type, goal, bonus and the brief
  if R.selMission then
    local m = R.selMission
    local y = 96 + 8 * 46 + 6
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(16))
    g.print(BOARD.typeName(BOARD.mission(m).kind) .. ': ' .. BOARD.objectiveText(m), 660, y)
    g.setFont(typeFont(16))
    g.setColor(0.10, 0.42, 0.08, 1)
    g.print('Bonus (kill card): ' .. BOARD.bonusText(m), 660, y + 28)
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(15))
    g.printf(BOARD.brief(m), 660, y + 56, 560, 'left')
  end
  if SQ.deployMsg and love.timer.getTime() < SQ.deployMsgT then
    g.setColor(0.80, 0.10, 0.08, 1)
    g.setFont(typeFont(18))
    g.printf(SQ.deployMsg, 0, 690, 590, 'center')
  end
  local cl = FOLDER.close
  g.setColor(inRect(mx, my, cl.x, cl.y, cl.w, cl.h) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(7)
  g.line(cl.x + 6, cl.y + 6, cl.x + cl.w - 6, cl.y + cl.h - 6)
  g.line(cl.x + cl.w - 6, cl.y + 6, cl.x + 6, cl.y + cl.h - 6)
  g.setLineWidth(1)
end

-- a click in the deploy folder: 'close', 'start' or nil
SQ.HOUR_L = { 860, 96 + 7 * 46, 32, 30 }
SQ.HOUR_R = { 962, 96 + 7 * 46, 32, 30 }
function squad.deployClick(mx, my)
  local cl = FOLDER.close
  if inRect(mx, my, cl.x, cl.y, cl.w, cl.h) then return 'close' end
  for _, b in ipairs({ { SQ.HOUR_L, -1 }, { SQ.HOUR_R, 1 } }) do
    local r = b[1]
    if R.plan and inRect(mx, my, r[1], r[2], r[3], r[4]) then
      if R.objective and R.objective.kind=='deep' then return nil end
      R.plan.hour = ((R.plan.hour or 7) + b[2]) % 24
      playSound('perkClick')
      return nil
    end
  end
  if R.plan and inRect(mx, my, MAP.gx, MAP.gy, MAP.size, MAP.size) then
    local wx = (mx - MAP.gx) / MAP.size * R.mapW
    local wy = (my - MAP.gy) / MAP.size * R.mapH
    if squad.OPS.foot() then return 'start' end
    if JUNGLE.lzClear(wx, wy) then
      R.plan.lz = { x = wx, y = wy }
      return 'start'
    end
    SQ.deployMsg, SQ.deployMsgT = 'No room for a helicopter there: pick a clearing.', love.timer.getTime() + 2.5
    playSound('weaponInspect1')
  end
  return nil
end

-- a note over the table (e.g. "select 4 soldiers"), with an OK button
SQ.NOTE = { x = 390, y = 250, w = 500, h = 210 }
SQ.NOTE_OK = { x = 580, y = 400, w = 120, h = 38 }
function squad.drawNotice(g, text)
  local n = SQ.NOTE
  local mx, my = love.mouse.getPosition()
  g.setColor(0, 0, 0, 0.45)
  g.rectangle('fill', 0, 0, 1280, 720)
  g.setColor(0, 0, 0, 0.25)
  g.rectangle('fill', n.x + 8, n.y + 8, n.w, n.h)
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', n.x, n.y, n.w, n.h)
  g.setColor(0.70, 0.66, 0.55, 1)
  g.rectangle('line', n.x + 0.5, n.y + 0.5, n.w - 1, n.h - 1)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(24))
  g.printf('Not ready to deploy', n.x, n.y + 24, n.w, 'center')
  g.setFont(typeFont(18))
  g.printf(text, n.x + 30, n.y + 70, n.w - 60, 'center')
  local b = SQ.NOTE_OK
  SQ.drawButton(g, b, 'OK', false, inRect(mx, my, b.x, b.y, b.w, b.h))
end

-- Esc: close the open folder first; true when the squad folder itself should close
function squad.escape()
  if squadModal == 'customize' then squadModal = 'weapons' return false end
  if squadModal then squadModal = nil return false end
  return true
end

function squad.draw(g)
  local tex = textures()
  local r = squad.roster()
  local mx, my = love.mouse.getPosition()
  squadHover = (not squadModal) and cellAt(mx, my) or nil
  -- folder: left page, spine, right page
  g.setColor(1, 1, 1, 1)
  g.draw(tex.left, 0, 0, 0, 10, 10)
  g.draw(tex.right, 605, 0, 0, 10, 10)
  g.setColor(0.42, 0.40, 0.34, 1)
  g.rectangle('fill', 590, 0, 15, 720)
  g.setColor(0.30, 0.28, 0.24, 1)
  g.rectangle('fill', 0, 0, 1280, 12)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(26))
  g.print('Nominal Roll', 18, 30)

  -- roster
  local picked = 0
  for i, dude in ipairs(r) do
    local x, y, w, h = cellRect(i)
    if dude.reconSelected then picked = picked + 1 end
    g.setColor(0.13, 0.12, 0.09, 1)
    g.rectangle('fill', x, y, w, h)
    g.setScissor(x, y, w, h)
    g.setColor(1, 1, 1, 1)
    drawFace(g, dude, x + 2, y + 8, 1.5)
    if dude.reconSelected then                       -- yellow corner band: going on the next map
      g.setColor(0.86, 0.78, 0.18, 1)
      g.polygon('fill', x + w - 34, y, x + w - 22, y, x + w, y + 22, x + w, y + 34)
    end
    if type(dude.reconAway) == 'table' then         -- sent away by a memo
      g.setColor(0, 0, 0, 0.55)
      g.rectangle('fill', x, y, w, h)
      g.setFont(typeFont(16))
      g.setColor(0.95, 0.92, 0.80, 1)
      g.printf('AWAY\n' .. num(dude.reconAway.days, 0) .. ' days', x, y + h / 2 - 20, w, 'center')
    end
    g.setScissor()
    g.setColor(0.05, 0.05, 0.04, 1)
    g.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
    if squadHover == i or (not squadHover and squadFocus == i) then
      g.setColor(0.98, 0.88, 0.57, 1)
      g.rectangle('line', x - 1.5, y - 1.5, w + 3, h + 3)
    end
    -- rank box, bottom right
    local bx, by = x + w - 18, y + h - 26
    g.setColor(0, 0, 0, 1)
    g.rectangle('fill', bx, by, 44, 44)
    g.setColor(0.90, 0.55, 0.12, 1)
    g.rectangle('line', bx + 0.5, by + 0.5, 43, 43)
    local rk = rankOf(dude)
    local icon = rk > 0 and image('reconRank' .. math.min(rk, RANK_ICONS))
    if icon then
      local iw, ih = icon:getDimensions()
      local s = math.min(2, 38 / ih)
      g.setColor(1, 1, 1, 1)
      g.draw(icon, bx + 22, by + 22, 0, s, s, iw / 2, ih / 2)
    end
  end
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(18))
  g.print(string.format('Click a soldier to take him on the next map  (%d/%d)', picked, DEPLOY), 18, 676)

  -- right page: the soldier card
  local c = FOLDER.card
  g.setColor(0.48, 0.55, 0.42, 1)
  g.rectangle('fill', c.x - 6, c.y - 6, c.w + 12, c.h + 12)
  g.setColor(1, 1, 1, 1)
  g.draw(tex.card, c.x, c.y, 0, c.w / 41, c.h / 41)
  local dude = shown(r)
  if dude then
    local st, sk = statTable(dude), skillTable(dude)
    local lx = c.x + 25
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(22))
    line(g, 'Name:', dude.name or '?', lx, 76)
    line(g, 'Patrols:', st.patrols, lx, 112)
    line(g, 'Spots:', st.spots, lx, 140)
    line(g, 'Comms:', st.comms, lx, 168)
    line(g, 'Kills:', num(dude.kills, 0), lx, 196)
    do
      local status
      if type(dude.reconAway) == 'table' then
        status = string.format('Away, %d days', num(dude.reconAway.days, 0))
      else
        local mv, md = squad.MEMO.moraleOf(dude)
        if mv ~= 0 then status = string.format('Morale %s (%d days)', squad.MEMO.signed(mv), md) end
      end
      if status then line(g, 'Status:', status, lx, 220) end
    end
    line(g, 'Days in theater:', math.max(0, dayIndex() - num(dude.reconJoinDay, 0)), lx, 244)
    line(g, 'Health:', alive(dude) and math.floor(num(dude.health, 100)) or 'KIA', lx, 272)
    g.setFont(typeFont(14))
    g.print(string.format('Positions %d   Tracks %d   Searches %d', st.positions, st.tracks, st.searches), lx, 300)
    g.print(string.format('Intel found %d   Spot range +%d px', st.intelRecovered, sk.Spot * 100), lx, 318)
    g.setFont(typeFont(22))
    local left = alive(dude) and pointsLeft(dude) or 0
    for i, name in ipairs(SKILLS) do
      local x, y, w, h = plusRect(i)
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.print(name .. ':', lx, y - 2)
      g.print(tostring(sk[name]) .. '/5', lx + 175, y - 2)
      if left > 0 and sk[name] < 5 then
        local hot = inRect(mx, my, x, y, w, h)
        g.setColor(hot and 0.30 or 0.18, hot and 0.36 or 0.22, 0.14, 1)
        g.rectangle('fill', x, y, w, h)
        g.setColor(0.95, 0.92, 0.80, 1)
        g.printf('+', x, y - 2, w, 'center')
      end
    end
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    line(g, 'Experience:', math.floor(num(dude.xp, 0)), lx, 568)
    g.setFont(typeFont(18))
    g.print(left > 0 and ('Skill points: ' .. left) or '', lx + 300, 572)
    drawCardWeapon(g, dude, mx, my)
    -- perks and decorations, right of the skills
    local rx = c.x + 335
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(22))
    g.print('Perks:', rx, 340)
    g.setFont(typeFont(16))
    local y = 370
    for _, id in ipairs(dude.perks or {}) do
      if y < 440 then g.print(perkName(id), rx + 10, y) end
      y = y + 20
    end
    g.setFont(typeFont(22))
    g.print('Decorations:', rx, 452)
    g.setFont(typeFont(16))
    local medalHover=squad.MEDALS.strip(g,dude,rx,485,215,mx,my)
    if not squadModal then squad.MEDALS.tip(g,medalHover,mx,my) end
    if not alive(dude) then
      local b = SQ.REPLACE_BTN
      SQ.drawButton(g, b, 'Replace', false, inRect(mx, my, b.x, b.y, b.w, b.h) and not squadModal)
    end
    if SQ.bulkHover and not squadModal then pcall(SQ.drawBulkTip, g, dude, mx, my) end
    local skillHover = not squadModal and SQ.skillRowAt(mx, my, lx)
    if skillHover then pcall(SQ.drawSkillTip, g, skillHover, sk[skillHover], mx, my,dude) end
  end

  -- close (red X)
  local cl = FOLDER.close
  local hot = inRect(mx, my, cl.x, cl.y, cl.w, cl.h)
  g.setColor(hot and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(7)
  g.line(cl.x + 6, cl.y + 6, cl.x + cl.w - 6, cl.y + cl.h - 6)
  g.line(cl.x + cl.w - 6, cl.y + 6, cl.x + 6, cl.y + cl.h - 6)
  g.setLineWidth(1)
  if squadModal then drawModal(g) end
end

-- clicks on the folder; returns true when the folder is closed
function squad.press(mx, my)
  if squadModal then
    squadPress = { modal = modalTarget(mx, my) }
    return
  end
  squadPress = { cell = cellAt(mx, my), plus = plusAt(mx, my),
    weapon = inRect(mx, my, SQ.WEAP_AREA.x, SQ.WEAP_AREA.y, SQ.WEAP_AREA.w, SQ.WEAP_AREA.h),
    pistol = inRect(mx, my, SQ.PIST_AREA.x, SQ.PIST_AREA.y, SQ.PIST_AREA.w, SQ.PIST_AREA.h),
    equip = inRect(mx, my, SQ.EQUIP_BTN.x, SQ.EQUIP_BTN.y, SQ.EQUIP_BTN.w, SQ.EQUIP_BTN.h),
    replace = inRect(mx, my, SQ.REPLACE_BTN.x, SQ.REPLACE_BTN.y, SQ.REPLACE_BTN.w, SQ.REPLACE_BTN.h),
    close = inRect(mx, my, FOLDER.close.x, FOLDER.close.y, FOLDER.close.w, FOLDER.close.h) }
end

function squad.release(mx, my)
  local p = squadPress
  squadPress = nil
  if not p then return false end
  if squadModal then
    if p.modal and modalTarget(mx, my) == p.modal then modalAction(p.modal) end
    return false
  end
  if p.weapon and inRect(mx, my, SQ.WEAP_AREA.x, SQ.WEAP_AREA.y, SQ.WEAP_AREA.w, SQ.WEAP_AREA.h) then
    squadModal = 'weapons'
    playSound('paperGrab')
    return false
  end
  if p.pistol and inRect(mx, my, SQ.PIST_AREA.x, SQ.PIST_AREA.y, SQ.PIST_AREA.w, SQ.PIST_AREA.h) then
    squadModal = 'pistols'
    playSound('paperGrab')
    return false
  end
  if p.replace and inRect(mx, my, SQ.REPLACE_BTN.x, SQ.REPLACE_BTN.y, SQ.REPLACE_BTN.w, SQ.REPLACE_BTN.h) then
    local r = squad.roster()
    local i = squadFocus
    local old = r[i]
    if old and not alive(old) then
      local d = squad.newSoldier(currentPlayer())
      if d then
        r[i] = d
        currentPlayer().reconRoster[i] = d
        log(string.format('%s (KIA) replaced by %s', tostring(old.name), tostring(d.name)))
        playSound('paperSound')
      end
    end
    return false
  end
  if p.equip and inRect(mx, my, SQ.EQUIP_BTN.x, SQ.EQUIP_BTN.y, SQ.EQUIP_BTN.w, SQ.EQUIP_BTN.h) then
    squadModal = 'equipment'
    playSound('paperGrab')
    return false
  end
  if p.close and inRect(mx, my, FOLDER.close.x, FOLDER.close.y, FOLDER.close.w, FOLDER.close.h) then
    playSound('paperGrab')
    return true
  end
  local r = squad.roster()
  if p.plus and plusAt(mx, my) == p.plus then
    local dude = shown(r)
    if dude and raiseSkill(dude, p.plus) then
      playSound('skillSelectedSound')
      log(string.format('%s: %s raised to %d', tostring(dude.name), p.plus, dude.reconSkills[p.plus]))
    end
    return false
  end
  if p.cell and cellAt(mx, my) == p.cell and r[p.cell] then
    local dude = r[p.cell]
    squadFocus = p.cell
    if not alive(dude) or dude.reconAway then
      playSound('poop')
    elseif dude.reconSelected then
      dude.reconSelected = nil
      playSound('paperSound')
    else
      local picked = 0
      for _, d in ipairs(r) do if d.reconSelected then picked = picked + 1 end end
      if picked < DEPLOY then
        dude.reconSelected = true
        playSound('paperGrab')
      else
        playSound('poop')                   -- already four going
      end
    end
  end
  return false
end

-- no vanilla promotion credits: skill points replace them
function squad.clearPromotions()
  local p = currentPlayer()
  if not p or type(p.deployedTroops) ~= 'table' then return end
  for _, dude in ipairs(p.deployedTroops) do
    if type(dude) == 'table' and dude.faction == 'allied' and num(dude.promo, 0) > 0 then dude.promo = 0 end
  end
end

