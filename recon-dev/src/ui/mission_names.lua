--@export MISSION_NAMES, newMission, drawMission
-- ---------------------------------------------------------------------------
-- Mission name, hand-written in red marker across the bottom left of the table
-- map. Kept in the profile (player.reconMission) until a mission is
-- completed; then a new one is drawn (no repeats until all have been used).
-- ---------------------------------------------------------------------------
MISSION_NAMES = {
  'Rolling Thunder', 'Arc Light', 'Starlite', 'Masher', 'White Wing', 'Attleboro', 'Cedar Falls',
  'Junction City', 'Hastings', 'Prairie', 'Hickory', 'Kingfisher', 'Buffalo', 'Pegasus', 'Delaware',
  'Toan Thang', 'Speedy Express', 'Dewey Canyon', 'Apache Snow', 'Lam Son 719', 'Linebacker',
  'Ranch Hand', 'Market Time', 'Game Warden', 'Sea Dragon', 'Shining Brass', 'Igloo White',
  'Tiger Hound', 'Steel Tiger', 'Barrel Roll', 'Commando Hunt', 'Frequent Wind', 'Silver Bayonet',
  'Irving', 'Thayer', 'Paul Revere', 'Birmingham', 'El Paso', 'Hawthorne', 'Nathan Hale', 'Crimp',
  'Marauder', 'Rolling Stone', 'Fairfax', 'Utah', 'Texas', 'Double Eagle', 'Colorado', 'Deckhouse',
  'Hump', 'Harvest Moon', 'Piranha', 'Jackstay', 'Swift', 'Medina', 'Kentucky', 'Napoleon',
  'Lancaster', 'Scotland', 'Jeb Stuart', 'Wheeler', 'Wallowa', 'MacArthur', 'Francis Marion',
  'Greeley', 'Pershing', 'Malheur', 'Benton', 'Shenandoah', 'Billings', 'Manhattan', 'Enterprise',
  'Coronado', 'Fortress Sentry', 'Allen Brook', 'Mameluke Thrust', 'Houston', 'Carentan',
  'Somerset Plain', 'Meade River', 'Taylor Common', 'Kentucky Jumper', 'Virginia Ridge',
  'Oklahoma Hills', 'Pipestone Canyon', 'Montana Mauler', 'Idaho Canyon', 'Randolph Glen',
  'Texas Star', 'Jefferson Glenn', 'Imperial Lake', 'Gibraltar', 'Niagara', 'Flaming Dart',
  'Bolo', 'Hardihood', 'Crazy Horse', 'Byrd', 'Davy Crockett', 'Lexington', 'Sam Houston',
  'Bushmaster', 'Iron Triangle', 'Nevada Eagle', 'Wayne Grey', 'Golden Fleece',
}
local missionArt = { name = nil, canvas = nil }

function newMission(p)
  if not p then return end
  if type(p.reconMissionUsed) ~= 'table' then p.reconMissionUsed = {} end
  local used = p.reconMissionUsed
  local free = {}
  for _, n in ipairs(MISSION_NAMES) do if not used[n] and n ~= p.reconMission then free[#free + 1] = n end end
  if #free == 0 then
    p.reconMissionUsed = {}
    used = p.reconMissionUsed
    for _, n in ipairs(MISSION_NAMES) do if n ~= p.reconMission then free[#free + 1] = n end end
  end
  p.reconMission = free[love.math.random(1, #free)]
  used[p.reconMission] = true
  log('New mission: Operation ' .. p.reconMission)
end

local function currentMission()
  local p = currentPlayer()
  if not p then return nil end
  local b = p.reconBoard
  local list = type(b) == 'table' and type(b.missions) == 'table' and b.missions or {}
  local known = false
  for _, m in ipairs(list) do if m.name == p.reconMission then known = true end end
  if not known then
    if list[1] then p.reconMission = list[1].name
    elseif type(p.reconMission) ~= 'string' then newMission(p) end
  end
  return 'Operation ' .. tostring(p.reconMission)
end

-- Each letter jittered and tilted a little, drawn small with an unsmoothed
-- ('mono') font on a canvas and scaled up 2x with nearest filtering.
local MARKER_PX = 2
local markerFont = nil
local function buildMarker(text)
  if not markerFont then
    local ok, f = pcall(love.graphics.newFont, 15, 'mono')
    markerFont = ok and f or love.graphics.newFont(15)
    markerFont:setFilter('nearest', 'nearest')
  end
  local f = markerFont
  local rng = love.math.newRandomGenerator(#text * 131 + text:byte(-1))
  local w, h = f:getWidth(text) + #text * 2 + 24, f:getHeight() + 22
  local canvas = love.graphics.newCanvas(w, h)
  canvas:setFilter('nearest', 'nearest')
  local g = love.graphics
  g.push('all')
  g.setCanvas(canvas)
  g.clear(0, 0, 0, 0)
  g.origin()
  g.setFont(f)
  g.setColor(0.76, 0.09, 0.07, 1)
  local x = 6
  for i = 1, #text do
    local ch = text:sub(i, i)
    local dy = 8 + (rng:random() - 0.5) * 3
    local rot = (rng:random() - 0.5) * 0.16
    g.print(ch, x, dy, rot)
    x = x + f:getWidth(ch) + rng:random() * 1.4 - 0.2
  end
  g.setCanvas()
  g.pop()
  return canvas
end

function drawMission(g)
  local text = currentMission()
  if not text then return end
  if missionArt.name ~= text then
    local ok, canvas = pcall(buildMarker, text)
    missionArt.name, missionArt.canvas = text, ok and canvas or false
    if not ok then log('Mission text: ' .. tostring(canvas)) end
  end
  if missionArt.canvas then
    g.setColor(1, 1, 1, 0.92)
    -- bottom left of the map, rising slightly to the right
    local mapH = DESK_MAP.th * DESK_MAP.px
    g.draw(missionArt.canvas, DESK_MAP.x + 22, DESK_MAP.y + mapH - 94, -0.11, MARKER_PX, MARKER_PX)
  end
end

