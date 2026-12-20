--@export BOARD
-- ---------------------------------------------------------------------------
-- The commander's board: the table map carries hasty black-marker notes
-- (arrows, circled areas, unit boxes, hill numbers, phase lines) and a red X
-- for each mission on offer, its name under it: one X at rank 1 and one
-- more per career rank (up to 8). Each X has its own map and intel (made
-- from its own random seed). Clicking an X opens that mission's insertion
-- folder. The board stays in the profile (player.reconBoard) until a
-- mission is flown, failed or successful; then a new one is drawn.
-- ---------------------------------------------------------------------------
BOARD = { MAX = 8, PX = 2, art = nil, key = nil }
BOARD.NOTES = { 'Hill 471', 'Hill 881', 'Hill 230', 'TRAIL?', 'AMBUSH', 'VILLE', 'NO GO', 'VC?', 'NVA Bn?',
  'cache?', 'PL GOLD', 'PL BLUE', 'arty', 'bunkers', 'river X-ing', 'LZ HOT', 'ARVN', 'sniper?' }
BOARD.UNITS = { '2/7', 'C Co', 'D/1-9', 'A/2', '1/26', 'B Co', '3/5', 'K/3' }

function BOARD.wanted(p)
  local rank = 1
  if type(p.reconCareer) == 'table' then rank = math.max(1, num(p.reconCareer.rank, 1)) end
  return math.min(BOARD.MAX, rank)
end

-- a mission name not used lately (and not on the board)
function BOARD.pickName(p, taken)
  if type(p.reconMissionUsed) ~= 'table' then p.reconMissionUsed = {} end
  local free = {}
  for _, n in ipairs(MISSION_NAMES) do if not p.reconMissionUsed[n] and not taken[n] then free[#free + 1] = n end end
  if #free == 0 then
    p.reconMissionUsed = {}
    for _, n in ipairs(MISSION_NAMES) do if not taken[n] then free[#free + 1] = n end end
  end
  local n = free[love.math.random(1, #free)]
  p.reconMissionUsed[n] = true
  return n
end

-- the board, made or topped up to the rank's number of missions
function BOARD.get(p, extra)
  if not p then return nil end
  local b = p.reconBoard
  if type(b) ~= 'table' or type(b.missions) ~= 'table' then
    b = { seed = love.math.random(1, 2147483646), missions = {} }
    p.reconBoard = b
  end
  local want = BOARD.wanted(p)
  if extra then want = #b.missions + 1 end
  local tries = 0
  while #b.missions < want and tries < 400 do
    tries = tries + 1
    -- map fractions, clear of the recorder (top right) and the rifle (right)
    local nx, ny = 0.10 + love.math.random() * 0.62, 0.10 + love.math.random() * 0.72
    local ok = not (nx > 0.58 and ny < 0.20) and not (nx < 0.55 and ny > 0.68)   -- recorder, mission name
    for _, m in ipairs(b.missions) do
      if math.abs(m.nx - nx) < 0.12 and math.abs(m.ny - ny) < 0.12 then ok = false end
    end
    if ok or (not extra and tries > 300) then
      local taken = {}
      for _, m in ipairs(b.missions) do taken[m.name] = true end
      b.missions[#b.missions + 1] = BOARD.mission({ name = BOARD.pickName(p, taken), nx = nx, ny = ny,
        seed = love.math.random(1, 2147483646) })
    end
  end
  return b
end

-- the X's spot on the screen
function BOARD.spot(m)
  local w, h = DESK_MAP.tw * DESK_MAP.px, DESK_MAP.th * DESK_MAP.px
  return DESK_MAP.x + m.nx * w, DESK_MAP.y + m.ny * h
end

function BOARD.missionAt(p, mx, my)
  local b = p and p.reconBoard
  if type(b) ~= 'table' or type(b.missions) ~= 'table' then return nil end
  for _, m in ipairs(b.missions) do
    local x, y = BOARD.spot(m)
    if inRect(mx, my, x - 22, y - 22, 44, 44) then return m end
  end
  return nil
end

-- a hasty marker stroke through points (canvas pixels), wobbling a little
function BOARD.stroke(g, rng, pts, closed)
  local out = {}
  local n = #pts / 2
  for i = 1, n do
    out[#out + 1] = pts[i * 2 - 1] + (rng:random() - 0.5) * 0.9
    out[#out + 1] = pts[i * 2] + (rng:random() - 0.5) * 0.9
  end
  if closed then
    local k = #out
    out[k + 1] = out[1] + rng:random() * 2
    out[k + 2] = out[2] + rng:random() * 2
  end
  if #out >= 4 then g.line(out) end
end

function BOARD.text(g, rng, f, text, x, y)
  local cx = x
  for i = 1, #text do
    local ch = text:sub(i, i)
    g.print(ch, math.floor(cx), math.floor(y + (rng:random() - 0.5) * 2), (rng:random() - 0.5) * 0.14)
    cx = cx + f:getWidth(ch) + rng:random() * 0.8
  end
  return cx - x
end

-- the notes and X marks, drawn small on a canvas and scaled up 2x
function BOARD.build(b)
  local W, H = DESK_MAP.tw * DESK_MAP.px / BOARD.PX, DESK_MAP.th * DESK_MAP.px / BOARD.PX
  if not BOARD.font then
    local ok, f = pcall(love.graphics.newFont, 10, 'mono')
    BOARD.font = ok and f or love.graphics.newFont(10)
    BOARD.font:setFilter('nearest', 'nearest')
  end
  local f = BOARD.font
  local canvas = love.graphics.newCanvas(W, H)
  canvas:setFilter('nearest', 'nearest')
  local rng = love.math.newRandomGenerator(b.seed)
  local g = love.graphics
  g.push('all')
  g.setCanvas(canvas)
  g.clear(0, 0, 0, 0)
  g.origin()
  g.setLineStyle('rough')
  g.setLineWidth(1)
  g.setFont(f)
  -- room taken by the X marks and their names
  local busy = {}
  for _, m in ipairs(b.missions) do
    busy[#busy + 1] = { m.nx * W - 16, m.ny * H - 14, 32, 28 }
  end
  local function free(x, y, w, h)
    if x < 4 or y < 4 or x + w > W - 4 or y + h > H - 4 then return false end
    if x + w > W * 0.80 or (x + w > W * 0.62 and y < H * 0.22) then return false end   -- rifle, recorder
    if x < W * 0.55 and y + h > H * 0.70 then return false end                           -- the mission name
    for _, r in ipairs(busy) do
      if x < r[1] + r[3] and x + w > r[1] and y < r[2] + r[4] and y + h > r[2] then return false end
    end
    return true
  end
  local function place(w, h)
    for _ = 1, 60 do
      local x, y = rng:random() * (W - w), rng:random() * (H - h)
      if free(x, y, w, h) then busy[#busy + 1] = { x - 4, y - 4, w + 8, h + 8 } return x, y end
    end
    return nil
  end
  local ink = { 0.07, 0.07, 0.06, 0.9 }
  g.setColor(ink)
  local count = rng:random(4, 7)
  for _ = 1, count do
    local kind = rng:random(1, 5)
    if kind == 1 then
      -- an arrow, a little bent, with a two-stroke head
      local len = rng:random(34, 70)
      local x, y = place(len, len * 0.6)
      if x then
        local flip = rng:random() < 0.5
        local x0, y0 = x, y + (flip and len * 0.6 or 0)
        local x1, y1 = x + len, y + (flip and 0 or len * 0.6)
        if rng:random() < 0.5 then x0, x1 = x1, x0 y0, y1 = y1, y0 end
        local mx = (x0 + x1) / 2 + (rng:random() - 0.5) * 16
        local my = (y0 + y1) / 2 + (rng:random() - 0.5) * 16
        local pts = {}
        for i = 0, 8 do
          local t = i / 8
          pts[#pts + 1] = (1 - t) ^ 2 * x0 + 2 * (1 - t) * t * mx + t * t * x1
          pts[#pts + 1] = (1 - t) ^ 2 * y0 + 2 * (1 - t) * t * my + t * t * y1
        end
        BOARD.stroke(g, rng, pts)
        local a = math.atan2(y1 - my, x1 - mx)
        for _, s in ipairs({ 2.6, -2.6 }) do
          BOARD.stroke(g, rng, { x1, y1, x1 + math.cos(a + s) * 6, y1 + math.sin(a + s) * 6 })
        end
      end
    elseif kind == 2 then
      -- a circled area, sometimes with a word beside it
      local rx, ry = rng:random(9, 20), rng:random(6, 13)
      local word = rng:random() < 0.6 and BOARD.NOTES[rng:random(1, #BOARD.NOTES)] or nil
      local tw = word and f:getWidth(word) + 6 or 0
      local x, y = place(rx * 2 + tw, ry * 2 + 2)
      if x then
        local cx, cy = x + rx, y + ry
        local pts = {}
        local a0 = rng:random() * math.pi * 2
        for i = 0, 16 do
          local a = a0 + i / 16 * math.pi * 2.1
          pts[#pts + 1] = cx + math.cos(a) * rx * (0.92 + rng:random() * 0.14)
          pts[#pts + 1] = cy + math.sin(a) * ry * (0.92 + rng:random() * 0.14)
        end
        BOARD.stroke(g, rng, pts)
        if word then BOARD.text(g, rng, f, word, cx + rx + 4, cy - f:getHeight() / 2) end
      end
    elseif kind == 3 then
      -- a unit box (infantry: crossed) with its number
      local word = BOARD.UNITS[rng:random(1, #BOARD.UNITS)]
      local tw = f:getWidth(word) + 4
      local x, y = place(14 + tw, 11)
      if x then
        local x1, y1 = x + 13, y + 9
        BOARD.stroke(g, rng, { x, y, x1, y, x1, y1, x, y1 }, true)
        BOARD.stroke(g, rng, { x, y, x1, y1 })
        BOARD.stroke(g, rng, { x1, y, x, y1 })
        BOARD.text(g, rng, f, word, x1 + 3, y - 1)
      end
    elseif kind == 4 then
      -- a hill number or a note, underlined
      local word = BOARD.NOTES[rng:random(1, #BOARD.NOTES)]
      local tw = f:getWidth(word) + 4
      local x, y = place(tw, f:getHeight() + 3)
      if x then
        local w = BOARD.text(g, rng, f, word, x, y)
        if rng:random() < 0.5 then BOARD.stroke(g, rng, { x, y + f:getHeight() + 1, x + w, y + f:getHeight() + 1 + (rng:random() - 0.5) * 2 }) end
      end
    else
      -- a dashed line (a phase line or a trail)
      local len = rng:random(40, 80)
      local x, y = place(len, 12)
      if x then
        local y0, y1 = y + rng:random() * 10, y + rng:random() * 10
        local dashes = math.floor(len / 7)
        for i = 0, dashes - 1 do
          local t0, t1 = i / dashes, (i + 0.55) / dashes
          BOARD.stroke(g, rng, { x + len * t0, y0 + (y1 - y0) * t0, x + len * t1, y0 + (y1 - y0) * t1 })
        end
      end
    end
  end
  -- red X marks
  g.setColor(0.76, 0.09, 0.07, 1)
  for _, m in ipairs(b.missions) do
    local cx, cy = m.nx * W, m.ny * H
    local s = 6
    g.setLineWidth(2)
    BOARD.stroke(g, rng, { cx - s, cy - s, cx + s, cy + s })
    BOARD.stroke(g, rng, { cx + s, cy - s, cx - s, cy + s })
    g.setLineWidth(1)
  end
  g.setCanvas()
  g.pop()
  return canvas
end

function BOARD.draw(g, p, hoverMap)
  local b = BOARD.get(p)
  if not b then return end
  local key = tostring(b.seed) .. ':' .. #b.missions
  if BOARD.key ~= key then
    if BOARD.art then pcall(function() BOARD.art:release() end) end
    local ok, c = pcall(BOARD.build, b)
    BOARD.art, BOARD.key = ok and c or nil, key
    if not ok then log('Board marks: ' .. tostring(c)) end
  end
  if BOARD.art then
    g.setColor(1, 1, 1, 0.95)
    g.draw(BOARD.art, DESK_MAP.x, DESK_MAP.y, 0, BOARD.PX, BOARD.PX)
  end
  -- the X under the mouse
  if hoverMap then
    local mx, my = love.mouse.getPosition()
    local m = BOARD.missionAt(p, mx, my)
    if m then
      local x, y = BOARD.spot(m)
      g.setColor(0.95, 0.15, 0.10, 0.9)
      g.setLineWidth(3)
      g.circle('line', x, y, 22)
      g.setLineWidth(1)
    end
  end
end

