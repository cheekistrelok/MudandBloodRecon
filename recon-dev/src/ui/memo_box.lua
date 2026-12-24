--@export (none)
-- ---- on the table: sheets in the memo box -----------------------------------------
function M.drawBox(g, item, p)
  local n = math.min(#M.list(p), 4)
  if n == 0 then return end
  local s = item.s
  g.push()
  g.translate(item.x, item.y)
  g.rotate(math.rad(item.r or 0))
  for i = n, 1, -1 do
    local ox, oy = (i - 1) * 1.2 * s, -(i - 1) * 1.0 * s
    local px, py = -7 * s + ox, -9.5 * s + oy
    local w, h = 14 * s, 18 * s
    g.setColor(0, 0, 0, 0.25)
    g.rectangle('fill', px + s * 0.5, py + s * 0.5, w, h)
    local shade = i == 1 and 0.93 or (0.86 - i * 0.02)
    g.setColor(shade, shade * 0.98, shade * 0.90, 1)
    g.rectangle('fill', px, py, w, h)
    if i == 1 then
      g.setColor(0.25, 0.24, 0.22, 1)
      g.rectangle('fill', px + 2 * s, py + 2 * s, 7 * s, s)       -- MEMORANDUM
      for r = 0, 4 do
        local lw = (r % 2 == 0) and 10 or 8
        g.setColor(0.45, 0.44, 0.40, 1)
        g.rectangle('fill', px + 2 * s, py + (5 + r * 2.4) * s, lw * s, s * 0.8)
      end
      g.setColor(0.70, 0.10, 0.08, 1)
      g.rectangle('fill', px + 9 * s, py + 15 * s, 3 * s, s)       -- a signature
    end
  end
  g.pop()
end

-- ---- reading a memo ----------------------------------------------------------------
-- An army memorandum, typed: letterhead (Department of the Army, MACV,
-- Studies and Observations Group), a round ink seal, a red RESTRICTED stamp,
-- the memo typed out, the replies as [ ] boxes. Pick a reply, sign on the
-- line with the mouse (any scribble will do), then SUBMIT.
-- Typewriter fonts: assets/sprites/reconTypeS / M / L (bitmap fonts made
-- from Courier 10 Pitch, uneven ink; white, tinted when drawn).
M.SHEET = { x = 300, y = 30, w = 680, h = 660 }
M.INK = { 0.12, 0.12, 0.13 }
M.SEAL_INK = { 0.16, 0.21, 0.40 }
M.STAMP_INK = { 0.68, 0.16, 0.13 }
M.SIG_INK = { 0.12, 0.18, 0.52 }
M.GLYPHS = ' !"#$%&\'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~'
M.fonts = {}
function M.font(size)
  if M.fonts[size] ~= nil then return M.fonts[size] or typeFont(size == 'S' and 13 or size == 'M' and 18 or 26) end
  M.fonts[size] = false
  local img = rawget(_G, 'reconType' .. size)
  if type(img) == 'userdata' then
    local ok, fnt = pcall(function()
      local w, h = img:getDimensions()
      local cv = love.graphics.newCanvas(w, h)
      love.graphics.push('all')
      love.graphics.setCanvas(cv)
      love.graphics.clear(0, 0, 0, 0)
      love.graphics.origin()
      love.graphics.setBlendMode('replace')
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(img, 0, 0)
      love.graphics.pop()
      local f = love.graphics.newImageFont(cv:newImageData(), M.GLYPHS)
      cv:release()
      f:setFilter('nearest', 'nearest')
      return f
    end)
    if ok and fnt then M.fonts[size] = fnt else log('Memo font ' .. size .. ': ' .. tostring(fnt)) end
  end
  return M.fonts[size] or typeFont(size == 'S' and 13 or size == 'M' and 18 or 26)
end

-- the open memo's reply, signature and layout
M.ui = { memo = nil, choice = nil, strokes = {}, drawing = false, warn = 0 }
function M.layout(m)
  local S = M.SHEET
  local n = #(m.options or {})
  local L = { x0 = S.x + 40, w = S.w - 80 }
  L.sigY = S.y + S.h - 56                               -- the signature line
  L.sig = { S.x + 40, L.sigY - 46, 330, 52 }
  L.submit = { S.x + S.w - 190, S.y + S.h - 84, 150, 40 }
  L.clear = { S.x + 380, L.sigY - 22, 70, 22 }
  -- replies: the [ ] NAME column as wide as the widest name; each reply's
  -- note wrapped in the rest of the line (or under the name if the name is
  -- too long), each row as tall as its text, stacked above the signature
  local fM, fS = M.font('M'), M.font('S')
  local nameW = 0
  for _, o in ipairs(m.options or {}) do
    nameW = math.max(nameW, fM:getWidth('[X] ' .. tostring(o.name):upper()))
  end
  nameW = nameW + 16
  local under = nameW > L.w * 0.45
  local descX = under and 34 or nameW
  local descW = L.w - descX
  local rows, total = {}, 0
  for i, o in ipairs(m.options or {}) do
    local _, lines = fS:getWrap(o.desc or '', descW)
    local dh = #lines * fS:getHeight()
    local h = under and (fM:getHeight() + dh + 4) or math.max(fM:getHeight(), dh + 4)
    rows[i] = { h = h + 6, dx = descX, dy = under and fM:getHeight() or 4, dw = descW }
    total = total + h + 6
  end
  L.optTop = L.sigY - 66 - total
  L.opts = {}
  local y = L.optTop
  for i = 1, n do
    local r = rows[i]
    L.opts[i] = { S.x + 40, y, S.w - 80, r.h - 4, dx = r.dx, dy = r.dy, dw = r.dw }
    y = y + r.h
  end
  return L
end

function M.drawSeal(g, cx, cy, R)
  local ink = M.SEAL_INK
  g.setColor(ink[1], ink[2], ink[3], 0.9)
  g.setLineWidth(3)
  g.circle('line', cx, cy, R)
  g.setLineWidth(2)
  g.circle('line', cx, cy, R - 10)
  g.setLineWidth(1)
  local pts = {}
  for k = 0, 9 do
    local r, a = (k % 2 == 0) and 15 or 6, -math.pi / 2 + k * math.pi / 5
    pts[#pts + 1] = cx + r * math.cos(a)
    pts[#pts + 1] = cy + r * math.sin(a)
  end
  local ok, tris = pcall(love.math.triangulate, pts)
  if ok then for _, t in ipairs(tris) do g.polygon('fill', t) end end
  local f = M.font('S')
  g.setFont(f)
  local text = '* MACV * STUDIES AND OBSERVATIONS GROUP '
  for i = 1, #text do
    local ch = text:sub(i, i)
    local a = -math.pi / 2 + (i - 1) * 2 * math.pi / #text
    g.print(ch, cx + (R - 5) * math.cos(a), cy + (R - 5) * math.sin(a), a + math.pi / 2,
      1, 1, f:getWidth(ch) / 2, f:getHeight() / 2)
  end
end

function M.drawStamp(g, cx, cy, text, rot, color)
  local f = M.font('M')
  local w, h = f:getWidth(text) + 20, f:getHeight() + 6
  local ink = color or M.STAMP_INK
  g.push()
  g.translate(cx, cy)
  g.rotate(rot)
  g.setColor(ink[1], ink[2], ink[3], 0.75)
  g.setLineWidth(3)
  g.rectangle('line', -w / 2, -h / 2, w, h)
  g.setLineWidth(1)
  g.setFont(f)
  g.print(text, -w / 2 + 10, -h / 2 + 4)
  g.pop()
end

function M.typed(g, size, text, x, y, ink)
  ink = ink or M.INK
  g.setColor(ink[1], ink[2], ink[3], 1)
  g.setFont(M.font(size))
  g.print(text, x, y)
end

local approval = {
  'Congratulations on a fine tour of duty. I have',
  'approved your request to remain in command for',
  'another year.', '',
  'Your record of successful missions speaks well of',
  'the men you lead. The discipline and sound judgment',
  'they have shown under pressure speak well of you.', '',
  'You have earned my confidence. Please convey my',
  'personal thanks to every Ranger in your command.'
}
local denial = {
  'After reviewing your record, I have denied your',
  'request for another tour in Vietnam.', '',
  'Your Rangers have served with courage. Too many',
  'missions, however, have ended short of their',
  'objectives. As their commander, you bear',
  'responsibility for that record.', '',
  'I expect stronger leadership from an officer in',
  'this command. Report to Saigon for reassignment.'
}

function M.tourHit(x,y) return inRect(x,y,336,624,608,43) end

local function tourBody(g,c,approved,mx,my)
  M.typed(g,'M',M.rankName(c.rank)..',',340,280)
  local y=312
  for _,line in ipairs(approved and approval or denial) do
    if line=='' then y=y+9 else M.typed(g,'M',line,340,y) y=y+23 end
  end
  M.drawStamp(g,420,560,approved and 'APPROVED' or 'DENIED',-.105,approved and {.13,.34,.23} or nil)
  -- Handwritten R. E. Hart in the same blue ink as the memo signature.
  g.setColor(.12,.18,.52,1)
  g.setLineWidth(2)
  g.line(688,529,695,524,701,523,704,525,703,529,693,534,704,542)
  g.line(697,524,688,542)
  g.line(711,541,713,539)
  g.line(746,523,732,524,722,542,738,540)
  g.line(726,534,738,532)
  g.line(746,541,748,539)
  g.line(772,522,760,543)
  g.line(790,520,777,542,782,540)
  g.line(759,535,786,531)
  g.line(798,534,795,531,790,533,786,539,788,542,799,532,795,541,802,538,808,531,803,541,812,532,817,533)
  g.line(829,522,817,540,819,542,834,536)
  g.line(814,531,839,529)
  g.setLineWidth(1)
  M.typed(g,'S','ROBERT E. HART',685,560)
  M.typed(g,'S','Lieutenant General, U.S. Army',685,578)
  g.setColor(.12,.12,.13,.8)
  g.line(340,611,940,611)
  if M.tourHit(mx,my) then
    g.setColor(.86,.82,.68,.65)
    g.rectangle('fill',336,624,608,43)
  end
  M.typed(g,'M','[ ] ACKNOWLEDGE',340,633)
  local note=approved and string.format('Begin Tour %02d with 365 days and 0 Merit.',c.tours+1)
    or 'End this career and reset the Recon profile.'
  M.typed(g,'S',note,552,638,not approved and M.STAMP_INK or nil)
end

function M.draw(g, p, tour)
  drawWood(g, 720)
  local m = tour and p.reconTourDecision or M.list(p)[1]
  if not m then return end
  local U = M.ui
  if U.memo ~= m then U.memo, U.choice, U.strokes, U.drawing = m, nil, {}, false end
  local S = M.SHEET
  local L = M.layout(m)
  local mx, my = love.mouse.getPosition()
  -- the sheet
  g.setColor(0, 0, 0, 0.35)
  g.rectangle('fill', S.x + 10, S.y + 10, S.w, S.h)
  g.setColor(0.925, 0.900, 0.815, 1)
  g.rectangle('fill', S.x, S.y, S.w, S.h)
  M.paper = M.paper or {}
  if #M.paper == 0 then
    local rng = love.math.newRandomGenerator(1965)
    for _ = 1, 900 do M.paper[#M.paper + 1] = { rng:random(0, S.w - 2), rng:random(0, S.h - 2), rng:random() } end
  end
  for _, sp in ipairs(M.paper) do
    g.setColor(0.80 + sp[3] * 0.09, 0.78 + sp[3] * 0.08, 0.68 + sp[3] * 0.06, 1)
    g.rectangle('fill', S.x + sp[1], S.y + sp[2], 2, 2)
  end
  local ink = M.INK
  -- letterhead
  local function centred(size, text, y)
    local f = M.font(size)
    M.typed(g, size, text, math.floor(S.x + (S.w - f:getWidth(text)) / 2), y)
  end
  centred('L', 'DEPARTMENT OF THE ARMY', S.y + 18)
  centred('S', 'HEADQUARTERS, MILITARY ASSISTANCE COMMAND, VIETNAM', S.y + 54)
  centred('S', 'STUDIES AND OBSERVATIONS GROUP', S.y + 72)
  centred('S', 'APO SAN FRANCISCO 96222', S.y + 90)
  M.drawSeal(g, S.x + 78, S.y + 66, 46)
  M.drawStamp(g, S.x + S.w - 82, S.y + 104, 'RESTRICTED', -0.18)
  g.setColor(ink[1], ink[2], ink[3], 0.8)
  g.line(S.x + 40, S.y + 126, S.x + S.w - 40, S.y + 126)
  M.typed(g, 'S', 'MACSOG-OPS', L.x0, S.y + 132)
  local c = squad.career(p)
  local day = tour and string.format('TOUR %02d  /  DAY 365',c.tours) or 'DAY '..(366-squad.days())
  M.typed(g, 'S', day, S.x + S.w - 40 - M.font('S'):getWidth(day), S.y + 132)
  -- to / from / subject
  local y = S.y + 160
  local rows = {
    { 'TO:', string.format('%s %s, RECON TEAM', M.rankName(c.rank), tostring(c.name)) },
    { 'FROM:', tour and 'LTG R. E. HART, DEPUTY COMMANDER, MACV' or string.format('%s %s, %s', M.rankName(m.from.rank), tostring(m.from.name), tostring(m.from.unit)) },
    { 'SUBJECT:', tour and ('EXTENSION OF TOUR '..(m.approved and 'APPROVED' or 'DENIED')) or tostring(m.subject or '') },
  }
  for _, r in ipairs(rows) do
    M.typed(g, 'M', r[1], L.x0, y)
    -- a long line is typed smaller, then squeezed, so it stays on the sheet
    local text, room = r[2]:upper(), L.w - 110
    local size = M.font('M'):getWidth(text) <= room and 'M' or 'S'
    local f = M.font(size)
    local sx = math.min(1, room / math.max(1, f:getWidth(text)))
    g.setColor(ink[1], ink[2], ink[3], 1)
    g.setFont(f)
    g.print(text, L.x0 + 110, y + (size == 'S' and 4 or 0), 0, sx, 1)
    y = y + 26
  end
  if tour then return tourBody(g,c,m.approved,mx,my) end
  y = y + 10
  -- the memo (smaller type if it would run into the replies)
  local body = tostring(m.text)
  local size = 'M'
  local _, lines = M.font('M'):getWrap(body, L.w)
  if y + #lines * M.font('M'):getHeight() > L.optTop - 8 then size = 'S' end
  g.setColor(ink[1], ink[2], ink[3], 1)
  g.setFont(M.font(size))
  g.printf(body, L.x0, y, L.w, 'left')
  -- replies
  for i, o in ipairs(m.options or {}) do
    local r = L.opts[i]
    local hot = inRect(mx, my, r[1], r[2], r[3], r[4])
    if hot then
      g.setColor(0.86, 0.82, 0.68, 0.6)
      g.rectangle('fill', r[1] - 4, r[2] - 2, r[3] + 8, r[4] + 2)
    end
    M.typed(g, 'M', (U.choice == i and '[X] ' or '[ ] ') .. tostring(o.name):upper(), r[1], r[2] + 2)
    g.setColor(ink[1], ink[2], ink[3], 1)
    g.setFont(M.font('S'))
    g.printf(o.desc or '', r[1] + r.dx, r[2] + r.dy, r.dw, 'left')
  end
  -- signature: the line, the name typed under it, the scribble
  local sg = L.sig
  if love.mouse.isDown(1) and (U.drawing or inRect(mx, my, sg[1], sg[2], sg[3], sg[4])) then
    local cx, cy = clamp(mx, sg[1], sg[1] + sg[3]), clamp(my, sg[2], sg[2] + sg[4])
    if not U.drawing then
      U.drawing = true
      U.strokes[#U.strokes + 1] = { cx, cy }
    else
      local st = U.strokes[#U.strokes]
      local lx, ly = st[#st - 1], st[#st]
      if (cx - lx) ^ 2 + (cy - ly) ^ 2 >= 4 then st[#st + 1] = cx st[#st + 1] = cy end
    end
  elseif not love.mouse.isDown(1) then
    U.drawing = false
  end
  g.setColor(ink[1], ink[2], ink[3], 1)
  g.setLineWidth(2)
  g.line(sg[1], L.sigY, sg[1] + sg[3], L.sigY)
  g.setLineWidth(1)
  M.typed(g, 'S', string.format('%s %s, RECON TEAM', M.rankName(c.rank), tostring(c.name)):upper(), sg[1], L.sigY + 6)
  local signed = false
  g.setColor(M.SIG_INK[1], M.SIG_INK[2], M.SIG_INK[3], 1)
  g.setLineWidth(2)
  g.setLineJoin('none')
  for _, st in ipairs(U.strokes) do
    if #st >= 4 then g.line(st) signed = true elseif #st == 2 then g.circle('fill', st[1], st[2], 1.2) signed = true end
  end
  g.setLineWidth(1)
  g.setLineJoin('miter')
  if not signed then
    local warn = U.warn > love.timer.getTime()
    M.typed(g, 'S', 'SIGN HERE', sg[1] + sg[3] + 10, L.sigY - 20, warn and M.STAMP_INK or { 0.45, 0.20, 0.18 })
  else
    local cl = L.clear
    M.typed(g, 'S', 'CLEAR', cl[1] + 10, cl[2] + 2, inRect(mx, my, cl[1], cl[2], cl[3], cl[4]) and M.STAMP_INK or { 0.40, 0.38, 0.33 })
  end
  -- submit
  local b = L.submit
  local ready = U.choice ~= nil and signed
  local hotB = inRect(mx, my, b[1], b[2], b[3], b[4])
  g.setColor(ink[1], ink[2], ink[3], ready and 1 or 0.35)
  g.setLineWidth(2)
  g.rectangle('line', b[1], b[2], b[3], b[4])
  g.setLineWidth(1)
  if ready and hotB then
    g.setColor(0.86, 0.82, 0.68, 0.7)
    g.rectangle('fill', b[1] + 2, b[2] + 2, b[3] - 4, b[4] - 4)
  end
  local fL = M.font('L')
  g.setColor(ink[1], ink[2], ink[3], ready and 1 or 0.35)
  g.setFont(fL)
  g.print('SUBMIT', math.floor(b[1] + (b[3] - fL:getWidth('SUBMIT')) / 2), b[2] + 4)
  if U.choice == nil and U.warn > love.timer.getTime() then
    M.typed(g, 'S', 'SELECT A REPLY', b[1], b[2] - 20, M.STAMP_INK)
  end
  local more = #M.list(p) - 1
  g.setFont(inkFont(20))
  outlinedText(g, string.format('Merit: %d', M.merit(p)) .. (more > 0 and string.format('     %d more memo%s waiting', more, more > 1 and 's' or '') or ''),
    0, 694, 1280, 'center', 0.95, 0.92, 0.80, 1)
  g.setFont(inkFont(18))
  outlinedText(g, 'Esc: back to the table (the memo stays in the box)', 20, 694, 400, 'left', 0.80, 0.80, 0.78, 1)
end

-- true when the page should close
function M.click(p, mx, my)
  local m = M.list(p)[1]
  if not m then return true end
  local U = M.ui
  if U.memo ~= m then return false end
  local L = M.layout(m)
  for i, r in ipairs(L.opts) do
    if inRect(mx, my, r[1], r[2], r[3], r[4]) then
      U.choice = i
      playSound('paperSound')
      return false
    end
  end
  local signed = false
  for _, st in ipairs(U.strokes) do if #st >= 2 then signed = true end end
  local cl = L.clear
  if signed and inRect(mx, my, cl[1], cl[2], cl[3], cl[4]) and not inRect(mx, my, L.sig[1], L.sig[2], L.sig[3], L.sig[4]) then
    U.strokes = {}
    playSound('paperSound')
    return false
  end
  local b = L.submit
  if inRect(mx, my, b[1], b[2], b[3], b[4]) then
    if not U.choice or not signed then
      U.warn = love.timer.getTime() + 2
      playSound('neg' .. love.math.random(1, 15))
      return false
    end
    local o = m.options[U.choice]
    table.remove(M.list(p), 1)
    U.memo, U.choice, U.strokes = nil, nil, {}
    local ok, err = pcall(M.apply, p, m, o)
    if not ok then log('Memo effect error: ' .. tostring(err)) end
    playSound('paperGrab')
    return #M.list(p) == 0
  end
  return false
end

