--@export (none)
-- mission. Only for the squad's own fire (the Huey door guns and Spectre
-- are not affected); spotting is not affected either.
--   Hold fire ...... no one fires, even when spotted and shot at
--   Return fire .... only at an enemy who has fired in the last 15 s
--   Weapons free ... as the game does: any spotted enemy
-- ---------------------------------------------------------------------------
squad.ROE = { MODES = { 'free', 'return', 'hold' }, LABEL = { free = 'WEAPONS FREE', ['return'] = 'RETURN FIRE', hold = 'HOLD FIRE' },
  COLOR = { free = { 0.45, 0.80, 0.30 }, ['return'] = { 0.98, 0.78, 0.30 }, hold = { 0.92, 0.25, 0.18 } },
  W = 168, H = 40, ROW = 30, mode = 'return', MEMORY = 15, open = false }

-- the HUD row right of the vanilla portraits (x = 60 * n, y 670, 40 x 40):
-- the ROE selector, the overt / covert indicator, then the kit bar
function squad.hudX(p)
  local peeps = 0
  for _, s in ipairs(p and p.deployedTroops or {}) do
    if s.faction == 'allied' and num(s.playerControlled, 0) == 1 then peeps = peeps + 1 end
  end
  return 60 * peeps + 60
end
function squad.ROE.box(p) return squad.hudX(p), 670, squad.ROE.W, squad.ROE.H end
function squad.ROE.rowAt(p, mx, my)
  local x, y, w = squad.ROE.box(p)
  for i, m in ipairs(squad.ROE.MODES) do
    local ry = y - 4 - i * squad.ROE.ROW
    if inRect(mx, my, x, ry, w, squad.ROE.ROW) then return m end
  end
  return nil
end

-- a click in the HUD row: true when it is taken
function squad.ROE.click(p, mx, my)
  local x, y, w, h = squad.ROE.box(p)
  if squad.ROE.open then
    local m = squad.ROE.rowAt(p, mx, my)
    squad.ROE.open = false
    if m then
      squad.ROE.mode = m
      playSound('perkClick')
      return true
    end
    if inRect(mx, my, x, y, w, h) then return true end
    return false
  end
  if inRect(mx, my, x, y, w, h) then
    squad.ROE.open = true
    playSound('perkClick')
    return true
  end
  return false
end

function squad.ROE.allows(dude)
  local m = squad.ROE.mode
  if m == 'hold' then return false end
  if m == 'return' then
    local idx = type(convertedId) == 'function' and convertedId(dude.targetPointer) or -1
    local t = idx and idx ~= -1 and player.deployedTroops[idx] or nil
    return t ~= nil and t.reconFiredAt ~= nil and love.timer.getTime() - t.reconFiredAt < squad.ROE.MEMORY
  end
  return true
end

function squad.ROE.panel(g, x, y, w, h, hot)
  g.setColor(0, 0, 0, 0.55)
  g.rectangle('fill', x - 2, y - 2, w + 4, h + 4)
  g.setColor(0.13, 0.12, 0.09, hot and 1 or 0.92)
  g.rectangle('fill', x, y, w, h)
end

function squad.ROE.draw(g, p)
  local x, y, w, h = squad.ROE.box(p)
  local mx, my = love.mouse.getPosition()
  local hot = inRect(mx, my, x, y, w, h) or squad.ROE.open
  squad.ROE.panel(g, x, y, w, h, hot)
  g.setFont(font(11))
  outlinedText(g, 'ROE', x + 6, y + 2, w - 12, 'left', 0.75, 0.72, 0.62, 1)
  local c = squad.ROE.COLOR[squad.ROE.mode]
  g.setColor(c[1], c[2], c[3], 1)
  g.rectangle('fill', x + 6, y + 19, 14, 14)
  g.setFont(inkFont(18))
  outlinedText(g, squad.ROE.LABEL[squad.ROE.mode], x + 26, y + 15, w - 30, 'left',
    hot and 0.98 or 0.92, hot and 0.88 or 0.90, hot and 0.57 or 0.82, 1)
  -- the list, upwards
  if squad.ROE.open then
    local over = squad.ROE.rowAt(p, mx, my)
    for i, m in ipairs(squad.ROE.MODES) do
      local ry = y - 4 - i * squad.ROE.ROW
      squad.ROE.panel(g, x, ry, w, squad.ROE.ROW - 2, over == m)
      local cc = squad.ROE.COLOR[m]
      g.setColor(cc[1], cc[2], cc[3], 1)
      g.rectangle('fill', x + 6, ry + 7, 14, 14)
      g.setFont(inkFont(18))
      local sel = m == squad.ROE.mode
      outlinedText(g, squad.ROE.LABEL[m], x + 26, ry + 4, w - 30, 'left',
        (over == m or sel) and 0.98 or 0.85, (over == m or sel) and 0.88 or 0.85, (over == m or sel) and 0.57 or 0.80, 1)
    end
  end
  -- overt / covert, as the flash game shows it
  squad.STEALTH.draw(g, x + w + 10, y)
end

-- ---------------------------------------------------------------------------
