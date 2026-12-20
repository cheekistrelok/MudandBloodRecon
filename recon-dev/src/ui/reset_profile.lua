--@export (none)
-- ---- Reset profile -------------------------------------------------------------
SQ.RESET_BTN = { x = 1030, y = 632, w = 196, h = 36 }
SQ.RESET_BOX = { x = 390, y = 230, w = 500, h = 240 }
SQ.RESET_YES = { x = 430, y = 410, w = 190, h = 40 }
SQ.RESET_NO = { x = 660, y = 410, w = 190, h = 40 }
function squad.drawResetAsk(g, mx, my)
  local B = SQ.RESET_BOX
  g.setColor(0, 0, 0, 0.55)
  g.rectangle('fill', 0, 0, 1280, 720)
  g.setColor(0, 0, 0, 0.4)
  g.rectangle('fill', B.x + 8, B.y + 8, B.w, B.h)
  g.setColor(0.93, 0.91, 0.83, 1)
  g.rectangle('fill', B.x, B.y, B.w, B.h)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(26))
  g.printf('Reset your Recon profile?', B.x, B.y + 24, B.w, 'center')
  g.setFont(typeFont(17))
  g.printf('Your career, rank, merit, roster, weapons, cards, memos, heat and intel start over. '
    .. 'This cannot be undone.', B.x + 30, B.y + 72, B.w - 60, 'center')
  for _, it in ipairs({ { SQ.RESET_YES, 'Reset', true }, { SQ.RESET_NO, 'Cancel', false } }) do
    local r = it[1]
    local hot = inRect(mx, my, r.x, r.y, r.w, r.h)
    g.setColor(it[3] and (hot and 0.66 or 0.52) or (hot and 0.30 or INK2[1]), it[3] and 0.08 or (hot and 0.22 or INK2[2]),
      it[3] and 0.06 or (hot and 0.05 or INK2[3]), 1)
    g.setLineWidth(2)
    g.rectangle('line', r.x, r.y, r.w, r.h)
    g.setLineWidth(1)
    g.setFont(typeFont(22))
    g.printf(it[2], r.x, r.y + 8, r.w, 'center')
  end
end

-- everything the mod keeps in the profile (every recon* field) goes
function squad.resetProfile(p)
  squad.RIB.run=0
  if not p then return end
  local keys = {}
  for k in pairs(p) do if type(k) == 'string' and k:match('^recon') then keys[#keys + 1] = k end end
  for _, k in ipairs(keys) do p[k] = nil end
  R.selMission, R.objective, R.plan = nil, nil, nil
  desk.mapImage = nil
  REPORT.pending, REPORT.cur, REPORT.kc = nil, nil, nil
  squadFocus, squadHover = 1, nil
  pcall(squad.syncWeapons, p)
  log('Recon profile reset (' .. #keys .. ' fields).')
end

-- a click on the career page while the confirmation is up: true when handled
function squad.resetClick(mx, my)
  if SQ.resetAsk then
    local Y, N = SQ.RESET_YES, SQ.RESET_NO
    if inRect(mx, my, Y.x, Y.y, Y.w, Y.h) then
      SQ.resetAsk = nil
      squad.resetProfile(currentPlayer())
      playSound('paperGrab')
      toast('Recon profile reset.')
      desk.screen = nil
    elseif inRect(mx, my, N.x, N.y, N.w, N.h) then
      SQ.resetAsk = nil
      playSound('paperSound')
    end
    return true
  end
  local b = SQ.RESET_BTN
  if inRect(mx, my, b.x, b.y, b.w, b.h) then
    SQ.resetAsk = true
    playSound('paperSound')
    return true
  end
  return false
end

