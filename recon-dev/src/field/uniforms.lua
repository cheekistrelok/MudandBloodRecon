--@export (none)
-- ---------------------------------------------------------------------------
-- The men's sprites. Every look (six Local Force VC, one Ranger, ...) is one
-- sheet, assets/sprites/reconMen_<men><look>.png, cut into the game's body
-- frames when Recon starts. Painted on the Modular Soldiers rig (HappiCroco).
-- Each box is { x, y, width, height }; the soldier stands at its middle.
local MEN = {}
squad.MEN = MEN
MEN.VC = {
  flat={0,0,80,160}, proneAim={80,0,74,132}, dead={154,0,94,116}, unjam1={248,0,86,106},
  unjam2={334,0,88,102}, reload6={422,0,74,100}, reload3={496,0,86,92}, reload9={0,160,74,92},
  fragThrow3={74,160,74,90}, attack3={148,160,94,82}, call={242,160,100,80}, faustToss={342,160,102,78},
  fragThrow2={444,160,84,78}, reload5={528,160,74,78}, reload7={0,252,74,78}, observe={74,252,88,76},
  attack1={162,252,78,74}, reload1={240,252,78,74}, reload2={318,252,78,74}, reload4={396,252,80,74},
  reload8={476,252,66,74}, idle={542,252,72,70}, fragThrow1={0,330,68,68}, parry={68,330,60,68},
  aim={128,330,70,66} }
MEN.RANGER = {
  proneAim={0,0,74,132}, pinned={74,0,86,122}, dead={160,0,94,116}, faustFired={254,0,70,102},
  reload6={324,0,74,100}, bazooka={398,0,64,98}, brief={462,0,80,98}, unjam1={542,0,82,98},
  analyze={0,132,76,96}, flare2={76,132,104,96}, flare3={180,132,76,96}, unjam2={256,132,84,96},
  bazookaFired={340,132,82,92}, reload3={422,132,86,92}, reload9={508,132,74,92}, flare4={0,228,80,86},
  fragThrow3={80,228,72,86}, pinCover={152,228,80,84}, attack3={232,228,94,78}, faustToss={326,228,102,78},
  fragThrow2={428,228,76,78}, call={504,228,100,74}, mortar4={0,314,76,74}, reload7={76,314,74,74},
  mortar1={150,314,74,72}, observe={224,314,88,70}, reload5={312,314,74,70}, attack1={386,314,74,66},
  flare1={460,314,62,66}, fragThrow1={522,314,64,66}, reload1={0,388,76,66}, reload2={76,388,76,66},
  reload4={152,388,76,66}, reload8={228,388,66,66}, idle={294,388,72,64}, parry={366,388,58,64},
  aim={424,388,62,62}, mortar2={486,388,74,62}, mortar3={560,388,74,62} }
-- the game's other states, drawn with these frames
MEN.SAME = { fire = 'aim', proneFire = 'proneAim', reload10 = 'reload8', attack2 = 'attack3', attack4 = 'attack1',
  flare5 = 'flare3', flare6 = 'flare2', flare7 = 'flare1', bazooka1 = 'faustFired', bazooka2 = 'faustToss',
  bazooka3 = 'faustToss' }
-- ... and what the enemy does in states he has no frame of his own for
MEN.LIKE = { analyze = 'parry', brief = 'parry', point = 'fragThrow3', faustFired = 'aim', bazooka = 'aim',
  bazookaFired = 'aim', bazooka1 = 'aim', bazooka2 = 'aim', bazookaDitch = 'faustToss', pistolAim = 'aim',
  flare1 = 'fragThrow1', flare2 = 'fragThrow2', flare3 = 'fragThrow3', flare4 = 'fragThrow3', flare5 = 'fragThrow3',
  flare6 = 'fragThrow2', flare7 = 'fragThrow1', mortar1 = 'parry', mortar2 = 'parry', mortar3 = 'parry',
  mortar4 = 'parry', rally1 = 'fragThrow1', rally2 = 'fragThrow2', rally3 = 'fragThrow3' }

-- a sheet cut into images (images, not canvases: those are lost when the
-- window mode changes), or nil if the sheet did not load
function MEN.cut(name, boxes)
  local sheet = rawget(_G, name)
  if type(sheet) ~= 'userdata' then log('Soldier sheet missing: ' .. tostring(name)) return nil end
  local g = love.graphics
  local w, h = sheet:getDimensions()
  local cv = g.newCanvas(w, h)
  g.push('all')
  g.setCanvas(cv)
  g.clear(0, 0, 0, 0)
  g.origin()
  g.setShader()
  g.setBlendMode('replace', 'premultiplied')      -- the pixels as they are
  g.setColor(1, 1, 1, 1)
  g.draw(sheet, 0, 0)
  g.pop()
  local all = cv:newImageData()
  cv:release()
  local like = rawget(_G, 'axis_idle')            -- filtered like the game's own soldiers
  local out = {}
  for state, b in pairs(boxes) do
    local d = love.image.newImageData(b[3], b[4])
    d:paste(all, 0, 0, b[1], b[2], b[3], b[4])
    local img = g.newImage(d)
    if type(like) == 'userdata' then img:setFilter(like:getFilter()) end
    out[state] = img
    d:release()
  end
  all:release()
  return out
end

-- the frame for one of the game's states; nil for a man on fire and a burnt
-- corpse, which are the game's own sprites
function MEN.frame(men, state)
  if state:match('^buringMan') or state:match('BBQ') then return nil end
  if state:match('^dead') then return men.dead end
  return men[state] or men[MEN.SAME[state]] or men[MEN.LIKE[state]] or men.idle
end

-- the squad: the leaf camouflage Ranger over the recoloured frames (a state he
-- has no frame for keeps the plain greens). Swapped in for a mission only.
function MEN.rangers(names)
  local men = MEN.cut('reconMen_ranger', MEN.RANGER)
  if not men then return end
  for _, name in ipairs(names) do
    local state = name:match('^allied_(.+)$')
    local img = men[state] or men[MEN.SAME[state]]
    if img then squad.GREEN[name] = img end
  end
end
