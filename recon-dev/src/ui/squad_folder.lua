--@export textures, cellRect, cellAt, plusRect, shown, plusAt, drawFace, line, perkName, SQ, squadModal, soldierWeapon
-- ---- drawing ------------------------------------------------------------
local function mottled(tw, th, seed, c0, c1, edge)
  local data = love.image.newImageData(tw, th)
  local rng = love.math.newRandomGenerator(seed)
  local ox, oy = rng:random() * 100, rng:random() * 100
  data:mapPixel(function(x, y)
    local n = love.math.noise(ox + x * 0.12, oy + y * 0.12) * 0.7 + love.math.noise(ox + 40 + x * 0.4, oy + y * 0.4) * 0.3
    local r = c0[1] + (c1[1] - c0[1]) * n
    local g = c0[2] + (c1[2] - c0[2]) * n
    local b = c0[3] + (c1[3] - c0[3]) * n
    if edge and (x < edge or y < edge or x >= tw - edge or y >= th - edge) then r, g, b = r * 0.78, g * 0.78, b * 0.78 end
    return r, g, b, 1
  end)
  local img = love.graphics.newImage(data)
  img:setFilter('nearest', 'nearest')
  return img
end

function textures()
  if not squadTex.left then
    squadTex.left = mottled(62, 72, 11, { 0.72, 0.68, 0.56 }, { 0.84, 0.80, 0.68 })
    squadTex.right = mottled(68, 72, 12, { 0.74, 0.70, 0.58 }, { 0.86, 0.82, 0.70 })
    squadTex.card = mottled(41, 41, 13, { 0.62, 0.71, 0.54 }, { 0.88, 0.94, 0.82 }, 1)
  end
  if not squadTex.sheet then
    local ok, t = pcall(mottled, 40, 45, 17, { 0.84, 0.82, 0.74 }, { 0.95, 0.94, 0.88 }, 1)
    squadTex.sheet = ok and t or false
  end
  return squadTex
end

function cellRect(i)
  local c = FOLDER.cell
  local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
  return c.x0 + col * c.dx, c.y0 + row * c.dy, c.w, c.h
end

function cellAt(mx, my)
  for i = 1, #squad.roster() do
    local x, y, w, h = cellRect(i)
    if inRect(mx, my, x, y, w + 26, h + 18) then return i end
  end
  return nil
end

function plusRect(i)
  return 905, 344 + (i - 1) * 30, 24, 22
end

function shown(r)
  return r[squadHover or squadFocus] or r[1]
end

function plusAt(mx, my)
  local dude = shown(squad.roster())
  if not dude or not alive(dude) or pointsLeft(dude) <= 0 then return nil end
  for i, name in ipairs(SKILLS) do
    local x, y, w, h = plusRect(i)
    if skillTable(dude)[name] < 5 and inRect(mx, my, x, y, w, h) then return name end
  end
  return nil
end

function drawFace(g, dude, x, y, s)
  local parts = { { 'faceBase', 0 }, { 'face_eyes' .. tostring(dude.eyes), 0 }, { 'face_nose' .. tostring(dude.nose), 0 },
    { 'face_mouth' .. tostring(dude.mouth), 0 }, { 'face_hair' .. tostring(dude.hair), 3 } }
  for _, part in ipairs(parts) do
    local img = rawget(_G, part[1])
    if type(img) == 'userdata' then g.draw(img, x + part[2] * s / 2, y, 0, s, s) end
  end
  if not alive(dude) and type(rawget(_G, 'kiaMask')) == 'userdata' then g.draw(kiaMask, x, y, 0, s, s) end
end

function line(g, label, value, x, y)
  g.print(label, x, y)
  if value ~= nil then g.print(tostring(value), x + typeFont(22):getWidth(label) + 18, y) end
end

function perkName(id)
  local text = rawget(_G, 'perkText' .. tostring(id))
  if type(text) == 'string' then return (text:match('^([^:]+)') or text) end
  return 'Perk ' .. tostring(id)
end

-- ---- weapon, customize and equipment folders over the squad folder --------
SQ = {}                     -- squad folder layout and helpers (keeps the main chunk under 200 locals)
squadModal = nil            -- nil, 'weapons', 'customize', 'equipment'
SQ.WEAP_AREA = { x = 935, y = 66, w = 230, h = 92 }        -- "Weapon:" + sprite on the card
SQ.PIST_AREA = { x = 935, y = 160, w = 230, h = 64 }       -- "Pistol:" + sprite
SQ.EQUIP_BTN = { x = 960, y = 228, w = 180, h = 36 }
SQ.MAG_DN = { x = 820, y = 458, w = 30, h = 30 }           -- weapons folder: spare magazines
SQ.MAG_UP = { x = 900, y = 458, w = 30, h = 30 }
SQ.REPLACE_BTN = { x = 960, y = 562, w = 180, h = 34 }    -- KIA only: level with Experience
SQ.MF = { x = 270, y = 110, w = 740, h = 500 }             -- the intel folder
SQ.MF_CLOSE = { x = SQ.MF.x + SQ.MF.w - 46, y = SQ.MF.y + 6, w = 38, h = 38 }
SQ.CUSTOM_BTN = { x = 668, y = 536, w = 300, h = 40 }
-- the customize folder, held landscape: weapon on the top page, options below
SQ.HF = { x = 250, y = 64, w = 780, h = 592 }
SQ.HF_FOLD = SQ.HF.y + 300
SQ.HF_CLOSE = { x = SQ.HF.x + SQ.HF.w - 46, y = SQ.HF.y + 6, w = 38, h = 38 }
SQ.BACK2 = { x = 290, y = 596, w = 120, h = 36 }

function soldierWeapon(d)
  local rw = d.reconWeapon
  if type(rw) ~= 'table' or not reconWeaponByTag[rw.base] then
    local w = RECON_WEAPONS[1]
    rw = { base = w.tag, rounds = w.defaultMag }
    d.reconWeapon = rw
  end
  if rw.base=='vcMat49s' then
    rw.base,rw.muzzle,rw.rounds='vcMat49','supp',32
  elseif rw.base=='vcMosinPU' then
    rw.base,rw.optic,rw.rounds='vcMosin','pu',5
  end
  local w = reconWeaponByTag[rw.base]
  squad.checkSetup(w,rw)
  return rw, w
end

function squad.weaponTag(d)
  local rw, w = soldierWeapon(d)
  return reconBuild(w, rw)
end

