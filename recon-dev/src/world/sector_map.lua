--@export inkFont, outlinedText, drawMap
-- ---------------------------------------------------------------------------
-- Sector map (M)
-- ---------------------------------------------------------------------------

-- Structures shown as letters. Keys are object names with trailing digits
-- removed (bunker2 -> bunker). Anything in player.buildings that is not
-- listed still shows, with two letters made from its name.
local STRUCTURES = {
  -- trenches and field works (player.deco)
  trench = { 'T', 'Trench' },
  superTrench = { 'T', 'Trench' },
  improvisedTrench = { 'T', 'Improvised Trench' },
  defensivePosition = { 'DP', 'Defensive Position' },
  antiTankDitch = { 'AT', 'Anti-Tank Ditch' },
  tobruk = { 'TB', 'Tobruk' },
  mortarPit = { 'MP', 'Mortar Pit' },
  ditch = { 'D', 'Ditch' },
  bridge = { 'BR', 'Bridge' },
  -- buildings (player.buildings)
  bunker = { 'B', 'Bunker' },
  bunker2a = { 'B', 'Concrete Bunker' },
  pillBox = { 'PB', 'Pillbox' },
  tent = { 'TN', 'Tent' },
  smallHouse = { 'H', 'Small House' },
  tinyHouse = { 'H', 'Tiny House' },
  bigHouse = { 'H', 'Big House' },
  farmHouse = { 'H', 'Farmhouse' },
  germanBuilding = { 'H', 'Building' },
  mediumGermanBuilding = { 'H', 'Building' },
  manor = { 'M', 'Manor' },
  church = { 'CH', 'Church' },
  barn = { 'BN', 'Barn' },
  cityBlock = { 'CB', 'City Block' },
  mausoleum = { 'MS', 'Mausoleum' },
  brestFort = { 'F', 'Fort' },
  brestGun = { 'G', 'Gun Emplacement' },
  antena = { 'AN', 'Antenna' },
  workshop = { 'WS', 'Workshop' },
  telephonePost = { 'TP', 'Telephone Post' },
  glider = { 'GL', 'Glider' },
  boxCar = { 'BC', 'Box Car' },
  camNet = { 'CN', 'Camouflage Net' },
  -- placed defences (player.placeables)
  sandBags = { 'SB', 'Sandbags' },
  barbWire = { 'W', 'Barbed Wire' },
  entanglement = { 'W', 'Wire Entanglement' },
  coil = { 'W', 'Wire Coil' },
  dragonTooth = { 'DT', "Dragon's Teeth" },
  obstacle = { 'OB', 'Obstacle' },
  barricade = { 'BA', 'Barricade' },
  cartBarricade = { 'BA', 'Cart Barricade' },
  palisade = { 'PA', 'Palisade' },
  brestWall = { 'WL', 'Wall' },
  achWall = { 'WL', 'Wall' },
  barrelWall = { 'WL', 'Barrel Wall' },
  supplyDepot = { 'SD', 'Supply Depot' },
  radarBase = { 'R', 'Radar' },
  cannon = { 'C', 'Cannon' },
  trainArmored = { 'TR', 'Armored Train' },
  observationKitDeployed = { 'OP', 'Observation Post' },
  alarmKitDeployed = { 'AL', 'Alarm' },
  ambushSite = { 'AS', 'Ambush Site' },
  fence = { 'FN', 'Fence' },
}

-- Placeables / deco that count as vegetation (green dots).
local VEGETATION = {
  plant = true, achBush = true, hayStack = true, hayBale = true, hogBale = true,
  deadTree = true, bigWaterPlant = true,
}

local function baseName(name)
  if type(name) ~= 'string' then return '' end
  local stripped = name:gsub('%d+$', '')
  return stripped
end

local function prettyName(name)
  local s = baseName(name):gsub('(%l)(%u)', '%1 %2')
  return (s:gsub('^%l', string.upper))
end

local function structureInfo(name, fallback)
  local info = STRUCTURES[name] or STRUCTURES[baseName(name)]
  if info then return info[1], info[2] end
  if fallback then
    local pretty = prettyName(name)
    local abbr = pretty:gsub('[^%a]', ''):sub(1, 2):upper()
    if abbr == '' then abbr = '?' end
    return abbr, pretty
  end
  return nil
end

function inkFont(size)
  local key = 'ink' .. size
  if not fonts[key] then
    local ok, f = pcall(love.graphics.newFont, 'fonts/impact.ttf', size)
    if not ok or not f then f = love.graphics.newFont(size) end
    f:setFilter('nearest', 'nearest')
    fonts[key] = f
  end
  return fonts[key]
end

-- The paper sheet: generated once, at 1/PX resolution, from noise. Jungle
-- greens with white clearings inside the grid (kept plain: the
-- dots are the real information), cream paper with folds around it.
local function buildSheet()
  local tw, th = MAP.pw / PX, MAP.ph / PX
  local gx0, gy0, gs = MAP.ml / PX, MAP.mt / PX, MAP.size / PX
  local cell = gs / SECTORS
  local km = cell / 4
  local rng = love.math.newRandomGenerator(6433)
  local ox, oy = rng:random() * 100, rng:random() * 100
  local foldX, foldY = math.floor(tw / 2), math.floor(th / 2)
  local noise = love.math.noise
  local data = love.image.newImageData(tw, th)
  data:mapPixel(function(x, y)
    local r, g, b
    local lx, ly = x - gx0, y - gy0
    if lx >= 0 and lx <= gs and ly >= 0 and ly <= gs then
      local n = noise(ox + lx * 0.05, oy + ly * 0.05) * 0.7 + noise(ox + 50 + lx * 0.14, oy + 50 + ly * 0.14) * 0.3
      if n > 0.70 then r, g, b = 0.93, 0.93, 0.85          -- clearing
      elseif n > 0.58 then r, g, b = 0.78, 0.90, 0.68      -- light growth
      elseif n > 0.36 then r, g, b = 0.62, 0.83, 0.55      -- jungle
      else r, g, b = 0.50, 0.75, 0.47 end                  -- dense jungle
      if lx % km == 0 or ly % km == 0 then r, g, b = r * 0.84, g * 0.84, b * 0.84 end
      if lx % cell == 0 or ly % cell == 0 then r, g, b = INK[1], INK[2], INK[3] end
    else
      local shade = 0.90 + (noise(ox + 200 + x * 0.35, oy + 200 + y * 0.35) - 0.5) * 0.06
      r, g, b = shade, shade * 0.975, shade * 0.86
      if x == 0 or y == 0 or x == tw - 1 or y == th - 1 then r, g, b = r * 0.78, g * 0.78, b * 0.78 end
    end
    if x == foldX or y == foldY then
      r, g, b = r * 0.88, g * 0.88, b * 0.88
    elseif x == foldX + 1 or y == foldY + 1 then
      r, g, b = math.min(1, r * 1.05), math.min(1, g * 1.05), math.min(1, b * 1.05)
    end
    return r, g, b, 1
  end)
  local image = love.graphics.newImage(data)
  image:setFilter('nearest', 'nearest')
  return image
end

local function toMap(x, y)
  return MAP.gx + (x / R.mapW) * MAP.size, MAP.gy + (y / R.mapH) * MAP.size
end

local function onGrid(x, y)
  return type(x) == 'number' and type(y) == 'number'
    and x >= 0 and x <= R.mapW and y >= 0 and y <= R.mapH
end

local function collectMapObjects(p)
  local green, structures = {}, {}
  local function addStructure(obj, abbr, full)
    local mx, my = toMap(obj.x, obj.y)
    structures[#structures + 1] = { x = math.floor(mx), y = math.floor(my), abbr = abbr, full = full }
  end
  for _, b in ipairs(p.buildings or {}) do
    if onGrid(b.x, b.y) then addStructure(b, structureInfo(b.name, true)) end
  end
  for _, d in ipairs(p.deco or {}) do
    if onGrid(d.x, d.y) then
      local abbr, full = structureInfo(d.name, false)
      if abbr then
        addStructure(d, abbr, full)
      elseif VEGETATION[baseName(d.name)] then
        green[#green + 1] = d
      end
    end
  end
  for _, pl in ipairs(p.placeables or {}) do
    if pl and onGrid(pl.x, pl.y) then
      local abbr, full = structureInfo(pl.name, false)
      if abbr then
        addStructure(pl, abbr, full)
      elseif VEGETATION[baseName(pl.name)] or pl.losBlocker == 1 then
        green[#green + 1] = pl
      end
    end
  end
  for _, t in ipairs(p.forest or {}) do
    if onGrid(t.x, t.y) then green[#green + 1] = t end
  end
  local truck=squad.BTR.visible()
  if truck and onGrid(truck.x,truck.y) then addStructure(truck,truck.zil and 'ZIL' or 'BTR',truck.name) end
  local okHm, hl = pcall(function() return squad.HVT.mapList() end)
  for _, s in ipairs(okHm and hl or {}) do
    if onGrid(s.x, s.y) then addStructure(s, s.abbr, s.full) end
  end
  local okSt, list = pcall(function() return squad.STRUCT.mapList() end)
  for _, s in ipairs(okSt and list or {}) do
    if onGrid(s.x, s.y) then addStructure(s, s.abbr, s.full) end
  end
  for _, t in ipairs(JUNGLE.mapPoints or {}) do green[#green + 1] = t end
  for _, l in ipairs(p.losBlockers or {}) do
    if onGrid(l.x, l.y) then green[#green + 1] = l end
  end
  return green, structures
end

function outlinedText(g, text, x, y, w, align, r, gg, b, a)
  g.setColor(0, 0, 0, a)
  g.printf(text, x - 1, y, w, align)
  g.printf(text, x + 1, y, w, align)
  g.printf(text, x, y - 1, w, align)
  g.printf(text, x, y + 1, w, align)
  g.setColor(r, gg, b, a)
  g.printf(text, x, y, w, align)
end

-- a pixel "dot": a square with a 1px black rim, snapped to whole pixels
local function marker(g, mx, my, half, r, gg, b)
  mx, my = math.floor(mx), math.floor(my)
  g.setColor(0, 0, 0, 1)
  g.rectangle('fill', mx - half - 1, my - half - 1, half * 2 + 2, half * 2 + 2)
  g.setColor(r, gg, b, 1)
  g.rectangle('fill', mx - half, my - half, half * 2, half * 2)
end

function drawMap(g, p, preview)
  local gx, gy, size = MAP.gx, MAP.gy, MAP.size
  local cell = size / SECTORS

  if not sheetImage then
    local ok, img = pcall(buildSheet)
    if ok then sheetImage = img else log('Map sheet failed: ' .. tostring(img)) sheetImage = false end
  end

  -- drop shadow + sheet
  g.setColor(0, 0, 0, 0.45)
  g.rectangle('fill', MAP.px + 8, MAP.py + 8, MAP.pw, MAP.ph)
  g.setColor(1, 1, 1, 1)
  if sheetImage then
    g.draw(sheetImage, MAP.px, MAP.py, 0, PX, PX)
  else
    g.setColor(0.90, 0.88, 0.78, 1)
    g.rectangle('fill', MAP.px, MAP.py, MAP.pw, MAP.ph)
  end

  -- sheet header, like the margin of a 1:50,000 sheet
  g.setFont(inkFont(14))
  g.setColor(INK[1], INK[2], INK[3], 1)
  g.print('VIETNAM 1:50,000', MAP.px + 12, MAP.py + 10)
  -- the mission clock (military time; the insertion hour on the insertion map)
  local clockM = (not preview and R.clockMin) or ((R.plan and R.plan.hour or 7) * 60)
  g.setFont(inkFont(18))
  g.printf(CLOCK.text(clockM) .. (preview and ' INSERT' or ' HRS'), MAP.px, MAP.py + 7, MAP.pw - 12, 'right')
  local opName = session and session.profile and session.profile.reconMission or (R.selMission and R.selMission.name)
  g.printf(opName and ('OP. ' .. string.upper(tostring(opName))) or 'RECON', MAP.px + 120, MAP.py + 7, MAP.pw - 240, 'center')
  g.rectangle('fill', MAP.px + 12, MAP.py + 30, MAP.pw - 24, 2)
  -- blood and dirt from the squad's wounds (more every 50 damage)
  if not preview then pcall(REPORT.drawStains, g) end

  -- sector labels
  g.setFont(inkFont(20))
  g.setColor(INK_GREEN[1], INK_GREEN[2], INK_GREEN[3], 1)
  for i = 1, SECTORS do
    g.printf(tostring(i), gx + (i - 1) * cell, gy - 28, cell, 'center')
    g.printf(ROW_NAMES[i], MAP.px, gy + (i - 1) * cell + cell / 2 - 12, MAP.ml, 'center')
  end

  g.setScissor(gx, gy, size, size)
  local green, structures = collectMapObjects(p)

  -- rivers: blue pixel lines (the printed sector lines stay on top)
  local cellT = (MAP.size / PX) / SECTORS
  g.setColor(0.24, 0.45, 0.80, 1)
  for _, river in ipairs(R.rivers or {}) do
    for _, t in ipairs(river.texels) do
      if t[1] % cellT ~= 0 and t[2] % cellT ~= 0 then
        g.rectangle('fill', gx + t[1] * PX, gy + t[2] * PX, PX, PX)
      end
    end
  end

  -- trees, vegetation, other line of sight blockers
  g.setColor(0.05, 0.26, 0.06, 1)
  for _, o in ipairs(green) do
    local mx, my = toMap(o.x, o.y)
    g.rectangle('fill', math.floor(mx) - 2, math.floor(my) - 2, 4, 4)
  end

  if R.road then
    g.setColor(.48,.29,.13,1)
    for _,t in ipairs(R.road.texels) do
      if t[1]%cellT~=0 and t[2]%cellT~=0 then
        g.rectangle('fill',gx+t[1]*PX,gy+t[2]*PX,PX,PX)
      end
    end
  end

  -- camera view
  if not preview then
    local vx0, vy0, vx1, vy1 = ZOOM.view({ screenx = p.masterScreenx, screeny = p.masterScreeny })
    local vx, vy = toMap(vx0, vy0)
    g.setColor(INK[1], INK[2], INK[3], 0.85)
    g.rectangle('line', math.floor(vx) + 0.5, math.floor(vy) + 0.5,
      math.floor((vx1 - vx0) / R.mapW * size), math.floor((vy1 - vy0) / R.mapH * size))
  end

  -- structures: letters on paper chits
  local chitFont = inkFont(12)
  g.setFont(chitFont)
  for _, s in ipairs(structures) do
    local w = chitFont:getWidth(s.abbr) + 6
    local h = chitFont:getHeight() + 2
    local x0, y0 = math.floor(s.x - w / 2), math.floor(s.y - h / 2)
    g.setColor(INK[1], INK[2], INK[3], 1)
    g.rectangle('fill', x0 - 1, y0 - 1, w + 2, h + 2)
    g.setColor(0.94, 0.92, 0.82, 1)
    g.rectangle('fill', x0, y0, w, h)
    g.setColor(INK[1], INK[2], INK[3], 1)
    g.printf(s.abbr, x0, y0 + 1, w, 'center')
  end

  if preview and squad.OPS.foot() then
    local sx,sy=toMap(squad.OPS.edge(false))
    g.push('all')
    g.setColor(.12,.25,.08,1) g.setFont(inkFont(12))
    g.circle('fill',sx,sy,4)
    g.print('START',sx-17,sy-20)
    g.pop()
  end
  -- the main LZ (insertion; dust off and medevac come here)
  if not preview and R.mainLZ and onGrid(R.mainLZ.x, R.mainLZ.y) then
    local lx, ly = toMap(R.mainLZ.x, R.mainLZ.y)
    local rr = math.max(5, R.LZR / R.mapW * size)
    g.setColor(INK[1], INK[2], INK[3], 0.9)
    g.setLineWidth(2)
    g.circle('line', lx, ly, rr)
    g.setLineWidth(1)
    g.setFont(inkFont(11))
    g.print(R.objective and R.objective.kind=='breach' and 'EXIT' or 'LZ', lx + rr + 2, ly - 7)
  end

  -- the helicopter, while it is on the map
  if not preview and HELI.active then
    local body = rawget(_G, 'reconHuey_body')
    local hx, hy = toMap(HELI.x, HELI.y)
    if type(body) == 'userdata' and onGrid(HELI.x, HELI.y) then
      local s = 26 / body:getHeight()
      g.setColor(0, 0, 0, 0.35)
      g.draw(body, hx + 2, hy + 2, HELI.heading - math.pi / 2, s, s, HELI.HUB[1] / 2, HELI.HUB[2] / 2)
      g.setColor(1, 1, 1, 1)
      g.draw(body, hx, hy, HELI.heading - math.pi / 2, s, s, HELI.HUB[1] / 2, HELI.HUB[2] / 2)
    end
  end

  -- spotted booby traps: small red dots
  if not preview then
    g.setColor(0.78, 0.08, 0.05, 1)
    squad.SPOT.drawMap(g, onGrid, toMap)
    g.setColor(0.78, 0.08, 0.05, 1)
    for _, tr in ipairs(R.traps or {}) do
      if tr.spotted and onGrid(tr.x, tr.y) then
        local tx, ty = toMap(tr.x, tr.y)
        g.circle('fill', math.floor(tx) + 0.5, math.floor(ty) + 0.5, 2)
      end
    end
  end
  -- hostile troops (spotted only), then the squad on top
  for _, dude in ipairs(p.deployedTroops or {}) do
    if num(dude.dead, 0) == 0 and dude.faction ~= 'allied' and num(dude.flagged, 0) > 0 and onGrid(dude.x, dude.y) then
      local mx, my = toMap(dude.x, dude.y)
      marker(g, mx, my, 3, 0.86, 0.12, 0.10)
    end
  end
  for _, dude in ipairs(p.deployedTroops or {}) do
    if num(dude.dead, 0) == 0 and dude.faction == 'allied' and onGrid(dude.x, dude.y) then
      local mx, my = toMap(dude.x, dude.y)
      if dude.reconRelief or dude.reconGuide then marker(g,mx,my,4,.08,.65,.82)
      else marker(g, mx, my, 3, 0.20, 0.42, 0.95) end
    end
  end
  g.setScissor()

  -- bottom margin: no legend (the marks speak for themselves)
  g.setFont(inkFont(14))
  local ly = gy + size + 16
  g.setColor(INK[1], INK[2], INK[3], 1)
  if preview then
    g.printf(squad.OPS.foot() and 'CLICK MAP TO ENTER ON FOOT' or 'CLICK A CLEARING TO LAND', MAP.px, ly, MAP.pw - 16, 'right')
    return
  end
  g.printf('M: CLOSE', MAP.px, ly, MAP.pw - 16, 'right')

  -- full name of the structure under the mouse
  local mx, my = love.mouse.getPosition()
  if inRect(mx, my, gx, gy, size, size) then
    local best, bestD = nil, 100
    for _, s in ipairs(structures) do
      local d = (s.x - mx) ^ 2 + (s.y - my) ^ 2
      if d < bestD then best, bestD = s, d end
    end
    if best then
      local f = inkFont(14)
      g.setFont(f)
      local tw = f:getWidth(best.full) + 12
      local tx = clamp(mx + 14, 0, 1280 - tw)
      g.setColor(INK[1], INK[2], INK[3], 1)
      g.rectangle('fill', tx - 2, my - 24, tw + 4, 24)
      g.setColor(0.94, 0.92, 0.82, 1)
      g.rectangle('fill', tx, my - 22, tw, 20)
      g.setColor(INK[1], INK[2], INK[3], 1)
      g.print(best.full, tx + 6, my - 21)
    end
  end
end


