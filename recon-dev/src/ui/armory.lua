--@export armory
-- ---------------------------------------------------------------------------
-- Armory: weapons hung on a wall on pairs of hooks, with empty hooks for the
-- weapons still to come. The wall scrolls sideways like the vanilla memorial
-- (A / D or the arrow keys, or the mouse wheel). Clicking a weapon opens its
-- briefing paper in a folder.
-- ---------------------------------------------------------------------------
armory = { scroll = 0, momentum = 0, brief = nil, tex = nil, press = nil }
local ARMORY = { slotW = 460, firstX = 40, rows = { 205, 395, 585 }, scale = 6, minSlots = 12 }

-- slots fill the three rows column by column; at least minSlots, always a
-- spare column of empty hooks
local function armorySlots()
  local rows = #ARMORY.rows
  local n = math.max(ARMORY.minSlots, #RECON_WEAPONS + rows)
  return math.ceil(n / rows) * rows
end

local function armoryColumns()
  return armorySlots() / #ARMORY.rows
end

local function armoryMaxScroll()
  return math.max(0, ARMORY.firstX * 2 + armoryColumns() * ARMORY.slotW - 1280)
end

-- wall planks, generated once at 1/8 size and drawn chunky
local function armoryWall()
  if armory.tex then return armory.tex end
  local tw, th = 64, 90
  local data = love.image.newImageData(tw, th)
  local rng = love.math.newRandomGenerator(7)
  local tint = {}
  for i = 0, th do tint[i] = 0.9 + rng:random() * 0.2 end
  data:mapPixel(function(x, y)
    local plank = math.floor(y / 6)
    local n = love.math.noise(x * 0.15, y * 0.5 + plank * 3) * 0.12
    local t = tint[plank] + n
    local r, g, b = 0.36 * t, 0.29 * t, 0.20 * t
    if y % 6 == 0 then r, g, b = r * 0.72, g * 0.72, b * 0.72 end
    return r, g, b, 1
  end)
  armory.tex = love.graphics.newImage(data)
  armory.tex:setFilter('nearest', 'nearest')
  return armory.tex
end

local function slotX(i)
  local col = math.floor((i - 1) / #ARMORY.rows)
  return ARMORY.firstX + col * ARMORY.slotW - armory.scroll
end

local function slotY(i)
  local gun=RECON_WEAPONS[i]
  local row=(i-1)%#ARMORY.rows+1
  local lift=gun and gun.tag=='vcRpd' and 40 or 0
  return ARMORY.rows[row]-lift
end

-- a wall hook whose cradle top is at (x, y): the weapon's underside rests on
-- it, behind the upturned front lip. `front`: draw only the lip (over the gun).
local function drawHook(g, x, y, front)
  local u = 3
  if not front then
    g.setColor(0.09, 0.09, 0.08, 1)
    g.rectangle('fill', x - 4 * u, y - 13 * u, 8 * u, 5 * u)      -- wall plate
    g.rectangle('fill', x - 2 * u, y - 9 * u, 4 * u, 10 * u)      -- arm down the wall
    g.rectangle('fill', x - 2 * u, y, 8 * u, 3 * u)               -- cradle
    g.setColor(0.40, 0.40, 0.37, 1)
    g.rectangle('fill', x - 3 * u, y - 12 * u, 2 * u, u)          -- screw heads
    g.rectangle('fill', x + 1 * u, y - 12 * u, 2 * u, u)
    g.rectangle('fill', x - 1 * u, y - 8 * u, u, 8 * u)
  end
  g.setColor(0.09, 0.09, 0.08, 1)
  g.rectangle('fill', x + 4 * u, y - 4 * u, 2 * u, 7 * u)         -- front lip
  g.setColor(0.40, 0.40, 0.37, 1)
  g.rectangle('fill', x + 4 * u, y - 4 * u, u, 6 * u)
end

local DEFAULT_RESTS = { { -95, 0 }, { 95, 6 } }   -- empty hooks: offsets from the slot centre

-- the weapon in slot i: its on-screen box (left, top, width, height); the
-- first rest point's underside sits on the rack line
local function rackedBox(i)
  local w = RECON_WEAPONS[i]
  if not w then return nil end
  local img, quad, ww, wh = weaponArt(w)
  if not img then return nil end
  local s = w.rackScale or ARMORY.scale
  local cx = slotX(i) + ARMORY.slotW / 2
  local r1 = w.rests and w.rests[1] or { ww / 4, wh / 2 }
  return cx - ww * s / 2, slotY(i) - r1[2] * s, ww * s, wh * s, img, quad
end

-- the two hook positions of slot i (screen x, cradle y)
local function hookPoints(i)
  local cx = slotX(i) + ARMORY.slotW / 2
  local w = RECON_WEAPONS[i]
  local bx, by = rackedBox(i)
  if w and bx and w.rests then
    local s = w.rackScale or ARMORY.scale
    return { { bx + w.rests[1][1] * s, by + w.rests[1][2] * s }, { bx + w.rests[2][1] * s, by + w.rests[2][2] * s } }
  end
  local y = slotY(i)
  return { { cx + DEFAULT_RESTS[1][1], y + DEFAULT_RESTS[1][2] }, { cx + DEFAULT_RESTS[2][1], y + DEFAULT_RESTS[2][2] } }
end

-- the pistol rack along the top of the wall: small pegs, each pistol hung
-- by its trigger guard, turned 45 degrees (muzzle down); the unlocked
-- pistols first, then empty pegs
ARMORY.pistol = { y = 84, first = 140, gap = 230, scale = 3, rot = math.rad(45), hang = { 0.60, 0.55 } }
local function pegCount()
  return math.max(#squad.PISTOLS, math.floor((armoryColumns() * ARMORY.slotW) / ARMORY.pistol.gap))
end
local function pegX(k)
  return ARMORY.firstX + ARMORY.pistol.first + (k - 1) * ARMORY.pistol.gap - armory.scroll
end
-- pistol k: its art, quad, size and the screen point of its middle
local function pistolPlace(k)
  local w = squad.pistolsUnlocked()[k]
  if not w then return nil end
  local img, quad, ww, wh = weaponArt(w)
  if not img then return nil end
  local P = ARMORY.pistol
  local hx, hy = ww * P.hang[1], wh * P.hang[2]
  local dx, dy = (ww / 2 - hx) * P.scale, (wh / 2 - hy) * P.scale
  local c, s = math.cos(P.rot), math.sin(P.rot)
  local px, py = pegX(k), P.y
  return w, img, quad, ww, wh, hx, hy, px + dx * c - dy * s, py + dx * s + dy * c
end

local function drawPeg(g, x, y, front)
  local u = 2
  g.setColor(0.09, 0.09, 0.08, 1)
  if not front then
    g.rectangle('fill', x - 4 * u, y - 6 * u, 8 * u, 6 * u)        -- wall plate
    g.setColor(0.40, 0.40, 0.37, 1)
    g.rectangle('fill', x - 3 * u, y - 5 * u, u, u)                -- screws
    g.rectangle('fill', x + 2 * u, y - 5 * u, u, u)
  else
    g.rectangle('fill', x - u, y - u, 3 * u, 3 * u)                -- the peg's end, over the guard
    g.setColor(0.40, 0.40, 0.37, 1)
    g.rectangle('fill', x - u, y - u, u, u)
  end
end

-- the weapon under the mouse (a table from RECON_WEAPONS or squad.PISTOLS)
local function armoryWeaponAt(mx, my)
  for i = 1, #RECON_WEAPONS do
    local x, y, w, h = rackedBox(i)
    if x and inRect(mx, my, x, y, w, h) then return RECON_WEAPONS[i] end
  end
  for k = 1, #squad.pistolsUnlocked() do
    local w, _, _, ww, wh, _, _, cx, cy = pistolPlace(k)
    if w then
      local r = math.max(ww, wh) * ARMORY.pistol.scale * 0.5
      if (mx - cx) ^ 2 + (my - cy) ^ 2 < r * r then return w end
    end
  end
  return nil
end

function armory.update(dt)
  local down = love.keyboard.isDown
  if not armory.brief then
    if down('right', 'd') then armory.momentum = math.min(14, armory.momentum + 1.2) end
    if down('left', 'a') then armory.momentum = math.max(-14, armory.momentum - 1.2) end
  end
  armory.momentum = armory.momentum * 0.88
  if math.abs(armory.momentum) < 0.05 then armory.momentum = 0 end
  armory.scroll = clamp(armory.scroll + armory.momentum * dt * 60, 0, armoryMaxScroll())
end

function armory.wheel(dy)
  if not armory.brief then armory.momentum = clamp(armory.momentum - dy * 6, -20, 20) end
end

local BRIEF = { x = 240, y = 60, w = 800, h = 600 }
local function briefClose()
  return BRIEF.x + BRIEF.w - 46, BRIEF.y + 8, 38, 38
end

local function drawBrief(g, w)
  local f = BRIEF
  g.setColor(0, 0, 0, 0.55)
  g.rectangle('fill', 0, 0, 1280, 720)
  -- manila folder with the paper on it
  g.setColor(0.70, 0.58, 0.34, 1)
  g.rectangle('fill', f.x, f.y, f.w, f.h)
  g.rectangle('fill', f.x + 24, f.y - 18, 180, 22)
  g.setColor(0.55, 0.45, 0.25, 1)
  g.rectangle('line', f.x + 0.5, f.y + 0.5, f.w - 1, f.h - 1)
  local px, py, pw, ph = f.x + 40, f.y + 34, f.w - 80, f.h - 64
  g.setColor(0.93, 0.91, 0.84, 1)
  g.rectangle('fill', px, py, pw, ph)
  g.setColor(0.70, 0.12, 0.10, 1)
  g.setFont(font(14))
  g.print('RESTRICTED  //  WEAPONS BRIEFING', px + 24, py + 16)
  g.setColor(0.10, 0.10, 0.08, 1)
  g.setFont(font(28))
  g.print(w.title or w.name, px + 24, py + 40)
  g.rectangle('fill', px + 24, py + 78, pw - 48, 2)
  -- picture of the weapon
  local img, quad, ww, wh = weaponArt(w)
  if img then
    local s = math.min(5, w.rackScale or 5, 120 / wh)
    g.setColor(1, 1, 1, 1)
    g.draw(img, quad, px + pw / 2, py + 142, 0, w.tag=='stoner63' and -s or s, s, ww / 2, wh / 2)
  end
  -- description
  g.setColor(0.10, 0.10, 0.08, 1)
  g.setFont(font(16))
  g.printf(w.brief or '', px + 24, py + 206, pw - 48, 'left')
  -- stats, as the game builds the weapon
  local st = weaponStats(w.tag) or {}
  local rof = st.action == 'auto' and st.rofTime and (math.floor(60 / st.rofTime + 0.5) .. ' rpm') or tostring(st.action or '?')
  local rows = {
    { 'Action', tostring(st.action or '?') }, { 'Magazine', tostring(st.maxAmmo or '?') .. ' rounds' },
    { 'Range', tostring(st.range or '?') }, { 'Damage', tostring(st.damage or '?') },
    { 'Rate of fire', rof }, { 'Recoil', tostring(st.recoil or '?') },
    { 'Bulk', tostring(st.bulk or '?') }, { 'Jam chance', tostring(st.jam or '?') .. '%' },
  }
  g.setFont(font(18))
  local sy = py + 352
  for i, row in ipairs(rows) do
    local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
    local x = px + 24 + col * (pw / 2)
    g.print(row[1] .. ':', x, sy + line * 30)
    g.print(row[2], x + 150, sy + line * 30)
  end
  g.setFont(font(13))
  g.setColor(0.35, 0.33, 0.28, 1)
  g.print('Click anywhere or press Esc to close', px + 24, py + ph - 26)
  -- close X
  local cx, cy, cw, ch = briefClose()
  local mx, my = love.mouse.getPosition()
  g.setColor(inRect(mx, my, cx, cy, cw, ch) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(6)
  g.line(cx + 6, cy + 6, cx + cw - 6, cy + ch - 6)
  g.line(cx + cw - 6, cy + 6, cx + 6, cy + ch - 6)
  g.setLineWidth(1)
end

function armory.draw(g)
  local wall = armoryWall()
  local mx, my = love.mouse.getPosition()
  -- wall, scrolling (drawn in tiles of 512 px)
  g.setColor(1, 1, 1, 1)
  local tileW = 512
  local off = -(armory.scroll % tileW)
  for x = off, 1280, tileW do g.draw(wall, x, 0, 0, tileW / 64, 720 / 90) end
  -- a batten along the wall behind each row of hooks
  for _, ry in ipairs(ARMORY.rows) do
    g.setColor(0.18, 0.13, 0.08, 1)
    g.rectangle('fill', 0, ry - 44, 1280, 16)
    g.setColor(0.30, 0.22, 0.14, 1)
    g.rectangle('fill', 0, ry - 44, 1280, 3)
  end
  local hover = (not armory.brief) and armoryWeaponAt(mx, my) or nil
  -- the pistol rack (top of the wall)
  local P = ARMORY.pistol
  g.setColor(0.18, 0.13, 0.08, 1)
  g.rectangle('fill', 0, P.y - 16, 1280, 12)
  g.setColor(0.30, 0.22, 0.14, 1)
  g.rectangle('fill', 0, P.y - 16, 1280, 3)
  for k = 1, pegCount() do
    local px = pegX(k)
    if px > -120 and px < 1400 then
      drawPeg(g, px, P.y)
      local w, img, quad, ww, wh, hx, hy = pistolPlace(k)
      if w then
        g.setColor(0, 0, 0, 0.35)
        g.draw(img, quad, px + 6, P.y + 8, P.rot, P.scale, P.scale, hx, hy)
        g.setColor(1, 1, 1, 1)
        g.draw(img, quad, px, P.y, P.rot, P.scale, P.scale, hx, hy)
        if hover == w then
          g.setBlendMode('add')
          g.setColor(1, 1, 1, 0.18)
          g.draw(img, quad, px, P.y, P.rot, P.scale, P.scale, hx, hy)
          g.setBlendMode('alpha')
        end
        drawPeg(g, px, P.y, true)
      end
    end
  end
  for i = 1, armorySlots() do
    local x0 = slotX(i)
    if x0 + ARMORY.slotW > -50 and x0 < 1330 then
      local cx = x0 + ARMORY.slotW / 2
      -- two hooks under where a rifle rests
      local hooks = hookPoints(i)
      for _, h in ipairs(hooks) do drawHook(g, h[1], h[2]) end
      local w = RECON_WEAPONS[i]
      local bx, by, bw, bh, img, quad = rackedBox(i)
      if img then
        local hv = hover == w
        local rackSize=w.rackScale or ARMORY.scale
        g.push()
        if w and w.tag=='stoner63' then g.translate(2*bx+bw,0) g.scale(-1,1) end
        g.setColor(0, 0, 0, 0.35)
        g.draw(img, quad, bx + 8, by + 10, 0, rackSize, rackSize)
        g.setColor(1, 1, 1, 1)
        g.draw(img, quad, bx, by, 0, rackSize, rackSize)
        if hv then
          g.setBlendMode('add')
          g.setColor(1, 1, 1, 0.18)
          g.draw(img, quad, bx, by, 0, rackSize, rackSize)
          g.setBlendMode('alpha')
        end
        g.pop()
      end
      for _, h in ipairs(hooks) do drawHook(g, h[1], h[2], true) end   -- lips in front of the gun
    end
  end
  g.setFont(font(14))
  outlinedText(g, 'A / D or mouse wheel to look along the wall  -  click a weapon for its briefing',
    0, 676, 1280, 'center', 0.85, 0.82, 0.70, 1)
  local hot = inRect(mx, my, BACK_BTN.x, BACK_BTN.y, BACK_BTN.w, BACK_BTN.h)
  g.setFont(inkFont(24))
  outlinedText(g, 'Back', BACK_BTN.x, BACK_BTN.y + 3, BACK_BTN.w, 'left',
    hot and 0.98 or 0.85, hot and 0.88 or 0.85, hot and 0.57 or 0.85, 1)
  if armory.brief then drawBrief(g, armory.brief) end
end

function armory.pressAt(mx, my)
  armory.press = { weapon = (not armory.brief) and armoryWeaponAt(mx, my) or nil }
end

-- returns true when the armory should close
function armory.releaseAt(mx, my)
  local p = armory.press
  armory.press = nil
  if armory.brief then
    armory.brief = nil
    playSound('paperGrab')
    return false
  end
  if inRect(mx, my, BACK_BTN.x, BACK_BTN.y, BACK_BTN.w, BACK_BTN.h) then return true end
  if p and p.weapon and armoryWeaponAt(mx, my) == p.weapon then
    armory.brief = p.weapon
    playSound('paperSound')
  end
  return false
end

-- Esc: close the briefing first, then the armory
function armory.escape()
  if armory.brief then armory.brief = nil return false end
  return true
end

