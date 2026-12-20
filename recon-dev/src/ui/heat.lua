--@export drawScreen, deskAction
-- ---- heat (the radio on the table) -----------------------------------------
-- A thermometer on a wooden board, drawn small (1 px = 3 screen px, hard
-- edges, dark outlines, like the game's sprites) and filled to the heat.
REPORT.THERMO = { W = 44, H = 160, S = 3, X = 300, Y = 128 }
function REPORT.thermoArt(heat)
  local T = REPORT.THERMO
  if REPORT.thermo and REPORT.thermo.heat == heat then return REPORT.thermo.canvas end
  local canvas = REPORT.thermo and REPORT.thermo.canvas
  if not canvas then
    canvas = love.graphics.newCanvas(T.W, T.H)
    canvas:setFilter('nearest', 'nearest')
  end
  local g = love.graphics
  g.push('all')
  g.setCanvas(canvas)
  g.origin()
  g.clear(0, 0, 0, 0)
  g.setLineWidth(1)
  g.setLineStyle('rough')
  local function box(x, y, w, h, r, gg, b) g.setColor(r, gg, b, 1) g.rectangle('fill', x, y, w, h) end
  -- the board: dark outline, planks, a lighter edge, nails
  box(2, 2, 40, 156, 0.13, 0.08, 0.05)
  box(3, 3, 38, 154, 0.45, 0.29, 0.16)
  box(3, 3, 38, 2, 0.58, 0.40, 0.23)
  box(3, 3, 2, 154, 0.55, 0.37, 0.21)
  box(3, 80, 38, 1, 0.33, 0.21, 0.11)
  for _, n in ipairs({ { 6, 6 }, { 36, 6 }, { 6, 152 }, { 36, 152 } }) do
    box(n[1], n[2], 2, 2, 0.16, 0.14, 0.12)
    box(n[1], n[2], 1, 1, 0.62, 0.60, 0.55)
  end
  -- the scale: a tick every 10 %, longer at 0, 50 and 100
  local top, bottom = 16, 128
  for i = 0, 10 do
    local y = math.floor(bottom - i * (bottom - top) / 10 + 0.5)
    local long = i % 5 == 0
    box(long and 9 or 12, y, long and 8 or 5, 1, 0.14, 0.09, 0.05)
    box(28, y, long and 8 or 5, 1, 0.14, 0.09, 0.05)
  end
  -- the glass tube and the bulb
  box(18, 10, 9, 124, 0.12, 0.09, 0.07)
  box(19, 11, 7, 122, 0.86, 0.86, 0.80)
  box(20, 12, 1, 118, 0.97, 0.97, 0.93)
  g.setColor(0.12, 0.09, 0.07, 1)
  g.circle('fill', 22.5, 140.5, 11)
  g.setColor(0.66, 0.07, 0.04, 1)
  g.circle('fill', 22.5, 140.5, 9)
  box(19, 135, 2, 2, 0.93, 0.45, 0.35)
  -- the mercury
  local y0 = math.floor(bottom - heat / 100 * (bottom - top) + 0.5)
  if heat > 0 then y0 = math.min(y0, bottom - 1) end
  box(21, y0, 4, 134 - y0, 0.66, 0.07, 0.04)
  box(21, y0, 1, 134 - y0, 0.85, 0.27, 0.19)
  g.setCanvas()
  g.pop()
  REPORT.thermo = { heat = heat, canvas = canvas }
  return canvas
end

-- what heat does, with this heat's numbers
function REPORT.heatLines(h)
  return {
    string.format('Enemy force: each step up from a Det (Section, Platoon, Company, Regiment) has a %d%% chance.', math.floor(h / 2)),
    string.format('QRF size: each step up has a %d%% chance.', math.min(100, h * 2)),
    string.format('QRF readiness: each step up has a %d%% chance. The readier it is, the sooner it arrives.', h),
    string.format('LZ ambush: a %d%% chance that a force waits at your landing zone.', math.floor(h / 2)),
    string.format('In the field: each shot without a suppressor has a %d%% chance to send the QRF your way '
      .. '(with one: 5%% of that), a landing Huey %d%%. Explosions always do.', h, math.min(100, h + 25)),
    string.format('Booby traps: one for every point of heat (%d on the next mission).', h),
    'Rises 1 for each enemy killed, falls 2 for each day that passes.',
  }
end

function REPORT.drawHeat(g, heat)
  local T = REPORT.THERMO
  local ok, art = pcall(REPORT.thermoArt, heat)
  if ok and art then
    g.setColor(0, 0, 0, 0.35)
    g.rectangle('fill', T.X + 4 * T.S, T.Y + 4 * T.S, (T.W - 4) * T.S, (T.H - 4) * T.S)
    g.setColor(1, 1, 1, 1)
    g.draw(art, T.X, T.Y, 0, T.S, T.S)
  end
  -- scale numbers beside the board
  g.setFont(inkFont(20))
  for _, v in ipairs({ 0, 50, 100 }) do
    local y = T.Y + (128 - v / 100 * 112) * T.S
    outlinedText(g, tostring(v), T.X - 70, y - 12, 60, 'right', 0.95, 0.92, 0.80, 1)
  end
  local x, w = 500, 700
  g.setFont(inkFont(40))
  outlinedText(g, 'HEAT  ' .. heat .. '%', x, 128, w, 'left', 0.98, 0.88, 0.57, 1)
  local f = inkFont(20)
  g.setFont(f)
  local y = 188
  for _, line in ipairs(REPORT.heatLines(heat)) do
    outlinedText(g, line, x, y, w, 'left', 0.95, 0.92, 0.80, 1)
    local _, wrapped = f:getWrap(line, w)
    y = y + #wrapped * f:getHeight() + 12
  end
end

function drawScreen(g)
  drawWood(g, 720)
  drawTitle(g, SCREEN_TITLES[desk.screen])
  if desk.screen == 'heat' then
    -- heat: +1 an enemy killed, -2 a calendar day
    local p = currentPlayer()
    local heat = clamp(math.floor(num(p and p.reconHeat, 0)), 0, 100)
    pcall(REPORT.drawHeat, g, heat)
  else
    g.setFont(inkFont(22))
    outlinedText(g, 'Nothing here yet.', 0, 330, 1280, 'center', 0.95, 0.92, 0.80, 1)
  end
  local mx, my = love.mouse.getPosition()
  local hot = inRect(mx, my, BACK_BTN.x, BACK_BTN.y, BACK_BTN.w, BACK_BTN.h)
  g.setFont(inkFont(24))
  if hot then
    outlinedText(g, 'Back', BACK_BTN.x, BACK_BTN.y + 3, BACK_BTN.w, 'left', 0.98, 0.88, 0.57, 1)
  else
    outlinedText(g, 'Back', BACK_BTN.x, BACK_BTN.y + 3, BACK_BTN.w, 'left', 0.85, 0.85, 0.85, 1)
  end
end

squad.missionComplete = newMission

local function openScreen(name)
  desk.screen = name
  playSound('paperGrab')
end

function deskAction(item)
  log('Table click: ' .. tostring(item.id))
  if item.id == 'map' then
    -- a mission is picked by its red X
    local p = currentPlayer()
    local mx, my = love.mouse.getPosition()
    local m = BOARD.missionAt(p, mx, my)
    if not m then return end
    local why = squad.notReady(p)
    if squad.MEMO.waiting(p) then why = 'There is a memo in your box. Deal with it before going on patrol.' end
    if why then
      desk.notice = why
      playSound('paperSound')
    else
      R.selMission = m
      BOARD.mission(m)
      R.objective = { kind = m.kind, goal = m.goal, name = m.name, seed = m.seed }
      p.reconMission = m.name
      JUNGLE.ensurePlan()
      if m.kind=='deep' then R.plan.hour=6 end
      playSound('mapClick')
      openScreen('deploy')
    end
  elseif item.id == 'calendar' then
    if squad.MEMO.waiting(currentPlayer()) then
      desk.notice = 'There is a memo in your box. Deal with it before the day can end.'
      playSound('paperSound')
      return
    end
    squad.passDay()
    playSound('paperSound')
  elseif item.id == 'memo' then
    if squad.MEMO.waiting(currentPlayer()) then
      openScreen('memo')
    else
      toast('No memos.')
      playSound('paperSound')
    end
  elseif item.id == 'armory' then
    playSound('weaponInspect' .. love.math.random(1, 5))
    openScreen('armory')
  elseif item.id == 'heat' then
    openScreen('heat')
  elseif item.id == 'intel' then
    squad.INTEL.open()
    openScreen('intel')
  elseif item.id == 'career' then
    openScreen('career')
  elseif item.id == 'squad' then
    squad.roster()
    openScreen('squad')
  elseif item.id == 'options' and type(menu_optionsButton) == 'function' then
    menu_optionsButton()
  end
end

