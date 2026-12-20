--@export (none)
-- ---------------------------------------------------------------------------
-- After-action report (the old Recon flash game's patrol report): opens on
-- the table when a mission ends. Left page: the four soldiers (health, KIA or
-- MIA, medals won on the patrol; click one for his patrol stats). Right page:
-- Mission successful / failed, hostiles observed (rice hats) and killed
-- (skulls) typed out, Coverage / Stealth / Heat circles and the XP earned.
--   Coverage: each map sector is cut in 4 (10 x 10 cells); every cell a
--     soldier walks into is 1% (100 XP a %).
--   Stealth: share of the time on the ground with no shots fired nearby
--     (the game's gun tension) and no soldier spotted.
--   Heat: +1 an enemy killed, -2 a calendar day (also on the table's Heat).
-- ---------------------------------------------------------------------------
REPORT.GRID = 10
REPORT.HAT, REPORT.SKULL = 'reconReport_hat', 'reconReport_skull'
REPORT.STATS = { { 'Bullets fired', 'shots' }, { 'Hits', 'hits' }, { 'Health lost', 'lost' }, { 'Kills', 'kills' },
  { 'Distance walked', 'walked', ' px' }, { 'Spots', 'spots' }, { 'Radio calls', 'radio' },
  { 'Positions discovered', 'positions' }, { 'Tracks discovered', 'tracks' },
  { 'Objects searched', 'searches' }, { 'Intel recovered', 'intelRecovered' } }

-- Blood and dirt on the M map: one more pixel stain for every 10 damage the
-- squad has taken on this mission (up to 60), on a canvas the size of the
-- sheet, made again only when another stain is due.
function REPORT.drawStains(g)
  local sess = session
  if not sess or not sess.refs then return end
  local lost = 0
  for _, pair in ipairs(sess.refs) do lost = lost + num(pair.lost, 0) end
  local level = math.min(60, math.floor(lost / 10))
  if level <= 0 then return end
  sess.stainSeed = sess.stainSeed or love.math.random(1, 999999)
  if REPORT.stainLevel ~= level or REPORT.stainSeed ~= sess.stainSeed or not REPORT.stainArt then
    if REPORT.stainArt then pcall(function() REPORT.stainArt:release() end) end
    local W, H, C = MAP.pw, MAP.ph, 3
    local canvas = love.graphics.newCanvas(W, H)
    canvas:setFilter('nearest', 'nearest')
    g.push('all')
    g.setCanvas(canvas)
    g.clear(0, 0, 0, 0)
    g.origin()
    for i = 1, level do
      local rng = love.math.newRandomGenerator(sess.stainSeed + i * 7919)
      local blood = rng:random() < 0.6
      local cx, cy = 14 + rng:random() * (W - 28), 14 + rng:random() * (H - 28)
      local r = blood and (6 + rng:random() * 15) or (8 + rng:random() * 20)
      local sx = blood and 1 or (1 + rng:random() * 0.8)        -- dirt: smudged sideways
      local col = blood and { 0.42, 0.04, 0.03 } or { 0.33, 0.25, 0.14 }
      local base = blood and 0.55 or 0.32
      for y = math.floor((cy - r) / C), math.floor((cy + r) / C) do
        for x = math.floor((cx - r * sx) / C), math.floor((cx + r * sx) / C) do
          local dx, dy = (x * C - cx) / sx, y * C - cy
          local d = math.sqrt(dx * dx + dy * dy) / r
          local n = love.math.noise(x * 0.23 + i * 3.1, y * 0.23 + i * 1.7)
          if d < 0.5 + 0.5 * n then
            g.setColor(col[1], col[2], col[3], base + (1 - d) * 0.25)
            g.rectangle('fill', x * C, y * C, C, C)
          end
        end
      end
      if blood then                       -- a few drops around it
        for _ = 1, rng:random(2, 6) do
          local a, dd = rng:random() * math.pi * 2, r * (1.1 + rng:random() * 1.2)
          g.setColor(col[1], col[2], col[3], 0.6)
          g.rectangle('fill', math.floor((cx + math.cos(a) * dd) / C) * C, math.floor((cy + math.sin(a) * dd) / C) * C, C, C)
        end
      end
    end
    g.pop()
    REPORT.stainArt, REPORT.stainLevel, REPORT.stainSeed = canvas, level, sess.stainSeed
  end
  g.setColor(1, 1, 1, 1)
  g.draw(REPORT.stainArt, MAP.px, MAP.py)
end

function REPORT.begin(refs)
  R.mission = { cover = {}, coverN = 0, time = 0, quiet = 0, vcKills = 0 }
  for _, pair in ipairs(refs or {}) do
    local f = pair.field
    pair.base = { shots = num(f.shots, 0), hits = num(f.hits, 0), kills = num(f.kills, 0) }
    pair.lost, pair.walked = 0, 0
    pair.lastHealth, pair.lastX, pair.lastY = num(f.health, 100), f.x, f.y
  end
end

function REPORT.track(p, dt)
  local m, sess = R.mission, session
  if not m or not p or not sess or not sess.started then return end
  local G = REPORT.GRID
  local onGround, spotted = false, false
  for _, pair in ipairs(sess.refs or {}) do
    local f = pair.field
    if pair.base then
      local h = num(f.health, 0)
      if h < pair.lastHealth then pair.lost = pair.lost + (pair.lastHealth - h) end
      pair.lastHealth = h
      local riding = f.reconAboard or (HELI.carried and HELI.carried[f])
      local up = num(f.dead, 0) == 0 and h > 0 and not riding
      if type(f.x) == 'number' and type(f.y) == 'number' then
        if up and pair.lastX then
          local d = math.sqrt((f.x - pair.lastX) ^ 2 + (f.y - pair.lastY) ^ 2)
          if d < 60 then pair.walked = pair.walked + d end     -- (not a jump)
        end
        pair.lastX, pair.lastY = f.x, f.y
        if up then
          onGround = true
          if num(f.flagged, 0) > 0 then spotted = true end
          local cx, cy = math.floor(f.x / R.mapW * G), math.floor(f.y / R.mapH * G)
          if cx >= 0 and cy >= 0 and cx < G and cy < G then
            local k = cy * G + cx
            if not m.cover[k] then m.cover[k] = true m.coverN = m.coverN + 1 end
          end
        end
      end
    end
  end
  if onGround then                                  -- (time on the ground only)
    m.time = m.time + (dt or 0)
    if not spotted and num(p.gunTension, 0) <= 0 then m.quiet = m.quiet + (dt or 0) end
  end
end

-- the patrol's XP and what it is made of. Patrol 500; 50 a hostile spotted,
-- 50 a kill, 50 more for each spotted hostile left alive (a spotted, living
-- hostile is worth 100); 100 per 1% of coverage, 500 more for every full
-- 10% of coverage; a successful mission adds 1% per successful mission in
-- a row (this one included), a failed one pays 25% and starts the count again.
function REPORT.xpFor(p, info, success)
  local kills, coverage = num(info.kills, 0), num(info.coverage, 0)
  local spotted, alive = num(info.spotted, 0), num(info.spottedAlive, 0)
  local lines = {}
  local function add(label, v) lines[#lines + 1] = { label, math.floor(v + 0.5) } end
  local tens = math.floor(coverage / 10)
  add('Patrol', 500)
  add(string.format('Spotted: %d x 50', spotted), spotted * 50)
  add(string.format('Kills: %d x 50', kills), kills * 50)
  add(string.format('Spotted, left alive: %d x 50', alive), alive * 50)
  add(string.format('Coverage: %d%% x 100', coverage), coverage * 100)
  add(string.format('Coverage bonus: %d x 10%% x 500', tens), tens * 500)
  local sub = 500 + spotted * 50 + kills * 50 + alive * 50 + coverage * 100 + tens * 500
  local inter,service=squad.MEDALS.bonuses(info.refs)
  local assets=num(info.assets,0)
  if assets>0 then
    local value=assets*(1000+10*inter)
    add(string.format('Assets destroyed: %d (+%d%%)',assets,inter),value)
    sub=sub+value
  end
  local total
  if success then
    p.reconStreak = num(p.reconStreak, 0) + 1
    local bonus = math.floor(sub * p.reconStreak / 100 + 0.5)
    add(string.format('Success streak: +%d%% (%d in a row)', p.reconStreak, p.reconStreak), bonus)
    total = sub + bonus
  else
    p.reconStreak = 0
    local keep = math.floor(sub * 0.25 + 0.5)
    add('Mission failed: 25% of the XP', keep - sub)
    total = keep
  end
  -- bodies left behind, alive or dead: -25 % each
  local left = num(info.leftBehind, 0)
  if left > 0 then
    local cut = math.floor(total * math.min(1, 0.25 * left) + 0.5)
    add(string.format('Left behind (MIA): %d x -25%%', left), -cut)
    total = total - cut
  end
  -- a high value target eliminated: a flat bonus
  if type(info.hvt) == 'table' then
    add('HVT eliminated: ' .. tostring(info.hvt.name), squad.HVT.XP)
    total = total + squad.HVT.XP
  end
  local photo=num(info.photo,0)
  if photo>0 then
    local gain=math.floor(total*photo/10+.5)
    add(string.format('Best photo (%d) +%d%%',photo,photo*10),gain)
    total=total+gain
  end
  if service>0 then
    local extra=math.floor(total*service/100+.5)
    add(string.format('Meritorious Service +%d%%',service),extra)
    total=total+extra
  end
  local factor=num(info.cardXP,1)
  if factor>1 then
    local boosted=math.floor(total*factor+0.5)
    add('Mission Payoff x'..tostring(factor),boosted-total)
    total=boosted
  end
  return { total = total, lines = lines }
end

-- the report, made as the mission ends (field: the mission's player table)
function REPORT.build(field, saved, gained)
  local m = R.mission or { coverN = 0, time = 0, quiet = 0 }
  local spottedN, killedN, killedSeenN = RADIO.contacts(field)
  local r = { soldiers = {}, spotted = spottedN, killed = killedN, killedSeen = killedSeenN, coverage = clamp(m.coverN, 0, 100),
    stealth = m.time > 0 and math.floor(m.quiet / m.time * 100 + 0.5) or 100,
    heat = clamp(math.floor(num(saved.profile.reconHeat, 0)), 0, 100),
    xp = type(gained) == 'table' and gained.total or num(gained, 0),
    xpLines = type(gained) == 'table' and gained.lines or {}, t = 0,
    intel = type(gained) == 'table' and num(gained.intel, 0) or 0,
    objective = type(gained) == 'table' and gained.objective or nil, profile = saved.profile,
    mission = saved.profile.reconMission, success = false }
  for _, pair in ipairs(saved.refs or {}) do
    local f, ref, b = pair.field, pair.ref, pair.base or {}
    local dead = num(f.dead, 0) ~= 0 or num(f.health, 1) <= 0
    local status = f.reconLeftBehind and 'MIA' or (dead and 'KIA' or nil)
    if f.reconExtracted and not dead then r.extracted = true end
    r.soldiers[#r.soldiers + 1] = {
      name = tostring(ref.name or f.name or 'Soldier'), status = status, ref = ref,
      health = math.max(1, math.floor(num(f.health, 100))),
      face = { eyes = ref.eyes or f.eyes, nose = ref.nose or f.nose, mouth = ref.mouth or f.mouth, hair = ref.hair or f.hair,
        dead = status == 'KIA' and 1 or 0, health = status == 'KIA' and 0 or 1 },
      stats = {
        shots = math.max(0, num(f.shots, 0) - num(b.shots, 0)),
        hits = math.max(0, num(f.hits, 0) - num(b.hits, 0)),
        lost = math.floor(num(pair.lost, 0) + 0.5),
        kills = math.max(0, num(f.kills, 0) - num(b.kills, 0)),
        walked = math.floor(num(pair.walked, 0)),
        spots = num(f.reconSpots, 0),
        positions = num(f.reconFinds and f.reconFinds.positions, 0),
        tracks = num(f.reconFinds and f.reconFinds.tracks, 0),
        searches = num(f.reconFinds and f.reconFinds.searches, 0),
        intelRecovered = num(f.reconFinds and f.reconFinds.intelRecovered, 0),
        radio = num(f.reconComms, 0),
      },
    }
  end
  squad.MEDALS.roll(r,m,saved)
  r.success = r.extracted and (not r.objective or r.objective.goalMet) and true or false
  if r.objective and r.objective.card then r.card = { drawn = false } end
  return r
end

-- where the typing, the icons, the circles and the XP are at time r.t
function REPORT.timeline(r)
  local T, CH = r.t, 26
  local L = { s1 = 'observed: ' .. r.spotted, s2 = 'killed: ' .. r.killed }
  local t = 0.6
  L.c1 = clamp(math.floor((T - t) * CH), 0, #L.s1)
  t = t + #L.s1 / CH + 0.25
  L.hats = T < t and 0 or math.min(r.spotted, math.floor((T - t) / 0.14) + 1)
  t = t + r.spotted * 0.14 + 0.35
  L.c2 = clamp(math.floor((T - t) * CH), 0, #L.s2)
  t = t + #L.s2 / CH + 0.25
  L.skulls = T < t and 0 or math.min(r.killed, math.floor((T - t) / 0.16) + 1)
  t = t + r.killed * 0.16 + 0.35
  L.rings = {}
  for i = 1, 3 do
    L.rings[i] = clamp((T - t) / 1.1, 0, 1)
    t = t + 1.25
  end
  -- the XP lines, one after another
  local nl = #(r.xpLines or {})
  L.lines = T < t and 0 or math.min(nl, math.floor((T - t) / 0.3) + 1)
  t = t + nl * 0.3 + 0.2
  L.xp = clamp((T - t) / 1.4, 0, 1)
  t = t + 1.4
  L.done, L.total = T >= t, t
  return L
end

function REPORT.update(dt)
  local r = REPORT.cur
  if not r then return end
  r.t = r.t + dt
  if r.card and r.card.drawn then r.card.t = num(r.card.t, 1) + dt end
  local L = REPORT.timeline(r)
  if L.hats > num(r.lastHats, 0) or L.skulls > num(r.lastSkulls, 0) then playSound('perkClick') end
  r.lastHats, r.lastSkulls = L.hats, L.skulls
end

-- a ring filled clockwise from the top (frac 0..1), text in the middle
function REPORT.ring(g, cx, cy, r, frac, text, label, size)
  g.setLineWidth(math.max(6, r * 0.17))
  g.setColor(0.06, 0.06, 0.05, 1)
  g.circle('line', cx, cy, r, 72)
  if frac > 0 then
    g.setColor(0.62, 0.05, 0.03, 1)
    g.arc('line', 'open', cx, cy, r, -math.pi / 2, -math.pi / 2 + math.pi * 2 * math.min(1, frac), 72)
  end
  g.setLineWidth(1)
  local f = inkFont(size or 30)
  g.setFont(f)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.printf(text, cx - r, cy - f:getHeight() / 2, r * 2, 'center')
  if label then
    g.setFont(inkFont(22))
    g.printf(label, cx - r - 30, cy + r + 12, r * 2 + 60, 'center')
  end
end

function REPORT.cell(i)
  local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
  return 95 + col * 230, 64 + row * 294, 170, 170
end

REPORT.BACK = { x = 40, y = 652, w = 110, h = 34 }
REPORT.SHEET = { x = 636, y = 26, w = 590, h = 676 }
REPORT.DECK = { x = 1136, y = 474, w = 78, h = 110 }

-- a playing card: kill cards are aces of spades (the "death card")
function REPORT.spade(g, x, y, s)
  g.circle('fill', x - s * 0.5, y + s * 0.1, s * 0.55, 20)
  g.circle('fill', x + s * 0.5, y + s * 0.1, s * 0.55, 20)
  g.polygon('fill', x - s * 1.02, y - 0.05 * s, x + s * 1.02, y - 0.05 * s, x, y - s * 1.25)
  g.polygon('fill', x - s * 0.35, y + s * 1.05, x + s * 0.35, y + s * 1.05, x, y + s * 0.25)
end

function REPORT.cardBack(g, x, y, w, h)
  local k = w / 78
  g.setColor(0, 0, 0, 0.3)
  g.rectangle('fill', x + 3 * k, y + 3 * k, w, h, 6 * k, 6 * k)
  g.setColor(0.94, 0.92, 0.86, 1)
  g.rectangle('fill', x, y, w, h, 6 * k, 6 * k)
  g.setColor(0.52, 0.08, 0.07, 1)
  g.rectangle('fill', x + 5 * k, y + 5 * k, w - 10 * k, h - 10 * k, 4 * k, 4 * k)
  g.setColor(0.70, 0.20, 0.16, 1)
  for yy = y + 10 * k, y + h - 13 * k, 7 * k do
    for xx = x + 10 * k, x + w - 13 * k, 7 * k do g.rectangle('fill', xx, yy, 3 * k, 3 * k) end
  end
  g.setColor(0.94, 0.92, 0.86, 1)
  REPORT.spade(g, x + w / 2, y + h / 2, 10 * k)
end

-- a skull, (x, y) the middle of the cranium, s its radius
function REPORT.skullShape(g, x, y, s, r, gg, b)
  g.setColor(r, gg, b, 1)
  g.circle('fill', x, y, s, 24)
  g.rectangle('fill', x - s * 0.62, y + s * 0.3, s * 1.24, s * 0.95)
  g.setColor(0.06, 0.06, 0.05, 1)
  g.circle('fill', x - s * 0.40, y + s * 0.12, s * 0.30, 12)
  g.circle('fill', x + s * 0.40, y + s * 0.12, s * 0.30, 12)
  g.polygon('fill', x, y + s * 0.42, x - s * 0.14, y + s * 0.68, x + s * 0.14, y + s * 0.68)
  g.setLineWidth(math.max(1, s * 0.09))
  for i = -2, 2 do
    local tx = x + i * s * 0.22
    g.line(tx, y + s * 0.92, tx, y + s * 1.22)
  end
  g.setLineWidth(1)
end

-- a kill card is a Vietnam "death card": an ace of spades with a skull in
-- the spade, the card's name on a band at the bottom
function REPORT.cardFace(g, c, x, y, w, h)
  local k = w / 78
  g.push()
  g.translate(x, y)
  g.scale(k, k)
  local W, H = 78, 110
  g.setColor(0, 0, 0, 0.3)
  g.rectangle('fill', 3, 3, W, H, 6, 6)
  g.setColor(0.95, 0.93, 0.86, 1)
  g.rectangle('fill', 0, 0, W, H, 6, 6)
  g.setColor(0.08, 0.08, 0.07, 1)
  g.setLineWidth(1.5)
  g.rectangle('line', 0.5, 0.5, W - 1, H - 1, 6, 6)
  g.setLineWidth(1)
  -- corner indices, the bottom one upside down
  g.setFont(inkFont(16))
  g.print('A', 5, 2)
  REPORT.spade(g, 10, 27, 4)
  if not c.once and not c.rarity then
    g.push()
    g.translate(W, H)
    g.rotate(math.pi)
    g.print('A', 5, 2)
    REPORT.spade(g, 10, 27, 4)
    g.pop()
  end
  -- Use the game's loaded UI badges on both the draw and the desk.
  if c.rarity then
    local badge = rawget(_G,'rarity'..c.rarity)
    if badge then
      local iw,ih=badge:getDimensions()
      local scale=math.min(22/iw,(w<78 and 17 or 14.5)/ih)
      g.setColor(1,1,1,1)
      g.draw(badge,W/2,11,0,scale,scale,iw/2,ih/2)
      g.setColor(.08,.08,.07,1)
    end
  end
  -- the big spade with the skull
  REPORT.spade(g, W / 2, 46, 21)
  REPORT.skullShape(g, W / 2, 41, 7.5, 0.95, 0.93, 0.86)
  -- what the card is: the AK, or its value
  if c.art then
    local a=c.art
    local img=rawget(_G,a[1])
    if img then
      img:setFilter('nearest','nearest')
      if not c.artQuad then c.artQuad=g.newQuad(a[2],a[3],a[4],a[5],img:getDimensions()) end
      local scale=math.min(49/a[4],17/a[5])
      g.setColor(1,1,1,1)
      g.draw(img,c.artQuad,W/2,79,0,scale,scale,a[4]/2,a[5]/2)
    end
  elseif c.once then
    local img = rawget(_G, 'side_'..c.id)
    if type(img) == 'userdata' then
      pcall(function() img:setFilter('nearest', 'nearest') end)
      g.setColor(1, 1, 1, 1)
      local scale=c.id=='vcRpd' and .52 or .62
      g.draw(img, W / 2, 79, 0, scale, scale, 50, 50)
    end
  elseif c.hand then
    g.setFont(inkFont(15))
    g.setColor(0.52, 0.08, 0.07, 1)
    local amount=(c.id=='orange' or c.id=='airSuperiority') and ('-'..c.reward..'%')
      or (c.id=='priority' or c.id=='jungleTraining') and ('+'..c.reward..'%')
      or c.id=='hearts' and ('-'..c.reward..'%')
      or c.id=='layLow' and ('-'..c.reward)
      or c.id=='defector' and (c.reward..' px')
      or c.id=='payoff' and (c.reward..'x') or ('+'..c.reward)
    g.printf(amount, 0, 72, W, 'center')
  end
  -- the band
  g.setColor(0.08, 0.08, 0.07, 1)
  local bandY,bandH=H-21,14
  g.rectangle('fill',6,bandY,W-12,bandH)
  local face=inkFont(26)
  g.setFont(face)
  g.setColor(0.95,0.93,0.86,1)
  -- Impact at 26 px has 21 px of ink above the baseline and up to
  -- two below it. Centre the ink, leaving two units clear on each edge.
  local width=face:getWidth(c.title)
  local top=face:getBaseline()-21
  local height=c.title:find('[gjpqy]') and 23 or 21
  local scale=math.min((bandH-4)/height,(W-18)/math.max(1,width))
  g.print(c.title,W/2,bandY+bandH/2,0,scale,scale,width/2,top+height/2)
  g.pop()
end

function REPORT.drawDeck(g, r, mx, my)
  local D = REPORT.DECK
  g.setFont(typeFont(14))
  g.setColor(0.10, 0.42, 0.08, 1)
  if not r.card.drawn then
    g.printf('Bonus met: draw a kill card', D.x + D.w - 170, D.y - 22, 170, 'right')
    for i = 2, 0, -1 do REPORT.cardBack(g, D.x - i * 3, D.y - i * 3, D.w, D.h) end
    if inRect(mx, my, D.x - 8, D.y - 8, D.w + 16, D.h + 16) then
      g.setColor(0.98, 0.88, 0.57, 0.9)
      g.setLineWidth(3)
      g.rectangle('line', D.x - 4, D.y - 4, D.w + 8, D.h + 8, 6, 6)
      g.setLineWidth(1)
    end
  else
    -- the card turns over
    local t = clamp(num(r.card.t, 1) / 0.45, 0, 1)
    local sx = math.abs(math.cos(t * math.pi))
    local cx = D.x + D.w / 2
    g.push()
    g.translate(cx, 0)
    g.scale(math.max(0.02, sx), 1)
    g.translate(-cx, 0)
    if t < 0.5 then REPORT.cardBack(g, D.x, D.y, D.w, D.h) else REPORT.cardFace(g, r.card.c, D.x, D.y, D.w, D.h) end
    g.pop()
    if t >= 1 then
      g.setFont(typeFont(13))
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.printf(r.card.c.text, D.x + D.w - 170, D.y + D.h + 6, 170, 'right')
    end
  end
end

function REPORT.click(mx, my)
  local cl = FOLDER.close
  local r = REPORT.cur
  if inRect(mx, my, cl.x, cl.y, cl.w, cl.h) then return REPORT.finish() end
  if not r then return 'close' end
  if mx >= 605 then                       -- the right page: skip the typing
    if not REPORT.timeline(r).done then r.t = 999 end
    return nil
  end
  if REPORT.sel then
    local b = REPORT.BACK
    if inRect(mx, my, b.x, b.y, b.w, b.h) or inRect(mx, my, 50, 64, 200, 200) then
      REPORT.sel = nil
      playSound('paperSound')
    end
    return nil
  end
  if squad.MEDALS.click(r,mx,my) then return nil end
  for i = 1, #r.soldiers do
    local x, y, w, h = REPORT.cell(i)
    if inRect(mx, my, x, y, w, h + 60) then
      REPORT.sel = i
      playSound('paperSound')
      return nil
    end
  end
  return nil
end

function REPORT.escape()
  if REPORT.sel then REPORT.sel = nil return false end
  return REPORT.finish()
end

-- the report is closing: on to the kill card page if one was earned
function REPORT.finish()
  local r = REPORT.cur
  if r and r.offers and #r.offers>0 and not r.confirmSkip then
    REPORT.sel,r.pick,r.confirmSkip=nil,nil,true
    return nil
  end
  if r and r.card and not r.card.drawn and r.profile then
    r.card.drawn = true
    REPORT.kc = { profile = r.profile }
    return 'card'
  end
  return 'close'
end

