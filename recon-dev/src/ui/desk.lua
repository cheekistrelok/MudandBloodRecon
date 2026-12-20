--@export SCENE_H, TABLE, DESK_MAP, DESK, SCREEN_TITLES, BACK_BTN, desk, image, deskReady, rollDesk, buildDeskMap, itemImage, drawProp, deskItemAt, drawWood, drawTitle
-- ---------------------------------------------------------------------------
-- Main menu: the commander's table
--
-- Original pixel art (assets/sprites, loaded by QuarterMaster as globals
-- named after the files): soft painted shading like the old Recon flash
-- game, with the vanilla game's darker edges. Props at 6x, the table and
-- floor at 8x, with nearest filtering (chunky, like the vanilla weapons). The weapon is a random vanilla side_ sprite. The
-- paper map is generated like the M map. Everything above y = SCENE_H is the
-- table; the strip below keeps the vanilla Quit button and QuarterMaster's
-- mod buttons.
-- ---------------------------------------------------------------------------
SCENE_H = 672
TABLE = { img = 'reconDeskTable', x = 88, y = 80, s = 8 }
local FLOOR = 'reconDeskFloor'
DESK_MAP = { x = 352, y = 176, tw = 120, th = 79, px = 5, border = 3, grid = 15, name = 'Recon Test' }
R.BULLET_SCALE = 3          -- cartridges at true scale next to the weapon
-- draw order; hit tests run in reverse. ox/oy: origin in source pixels
-- (default: image centre). hit: clickable box in source pixels around it.
DESK = {
  { id = 'calendar', img = 'reconDeskCalendar', x = 205, y = 165, s = 6, r = 0, name = 'Calendar',
    page = { 2, 8, 20, 12 } },            -- page area for the day count (source pixels)
  { id = 'intel', img = 'reconDeskFolderRed', x = 165, y = 330, s = 6, r = -3, name = 'Intel' },
  { id = 'squad', img = 'reconDeskFolderGrey', x = 240, y = 336, s = 6, r = 4, name = 'Squad' },
  { id = 'memo', img = 'reconDeskMemo', x = 205, y = 545, s = 6, r = -4, name = 'Memos' },
  { id = 'map', name = 'Recon Test' },   -- clickable: needs a name like every other item
  { id = 'bullets' },
  { id = 'recorder', img = 'reconDeskRecorder', x = 800, y = 146, s = 6, r = 4 },
  -- field radio + handset; only the antenna cable leaves the table (off the top)
  { id = 'heat', img = 'reconDeskRadio', x = 1063, y = 232, s = 6, r = 0, ox = 11, oy = 42,
    hit = { -11, -16, 32, 32 }, name = 'Heat' },
  { id = 'career', img = 'reconDeskDogtags', x = 1090, y = 445, s = 6, r = 0, name = 'Career' },
  { id = 'options', img = 'reconDeskCoffee', x = 1100, y = 592, s = 6, r = 0, name = 'Options' },
  { id = 'armory', weapon = true, x = 893, y = 418, s = 6, r = 102, name = 'Armory' },
}
-- vanilla weapons (side view, muzzle pointing left); the pistol is left out
local VANILLA_WEAPONS = {
  '1917', 'bar', 'boysRifle', 'bren', 'chauchat', 'fg42', 'g33', 'g43', 'g98', 'irstg44', 'johnson',
  'k98', 'm1', 'm1919', 'm1941', 'm1A1Carbine', 'm1Carbine', 'm1CarbinePara', 'm1Shorty',
  'm2A1Carbine', 'm2Carbine', 'm2CarbineA1', 'm3', 'm38', 'mas36', 'matchGarand', 'mg15', 'mg34',
  'mg42', 'mp40', 'mp41', 'ppsh41', 'pz39', 'scopedEnfield', 'scopedGarand', 'scopedK98',
  'scopedSpringfield', 'shotgun', 'slamShotgun', 'springfield', 'sten', 'stenMKVI', 'stg44',
  'svt40', 't20', 't22', 'tommy', 'vg15', 'vicker', 'zb26',
}
local WEAPON_LENGTH = 450      -- on-screen length the weapon is scaled toward
SCREEN_TITLES = { armory = 'Armory', heat = 'Heat', intel = 'Intel' }
BACK_BTN = { x = 32, y = 676, w = 110, h = 34 }

desk = { days = 365, weapon = nil, weaponScale = 4, bullets = {}, screen = nil, wasOpen = false,
  pressed = nil, mapImage = nil, prepared = {}, weaponCache = {} }
-- the calendar's day count: 3x5 pixel digits drawn on the prop's pixel grid
desk.DIGITS = {
  ['0'] = { '###', '#.#', '#.#', '#.#', '###' }, ['1'] = { '.#.', '##.', '.#.', '.#.', '###' },
  ['2'] = { '###', '..#', '###', '#..', '###' }, ['3'] = { '###', '..#', '.##', '..#', '###' },
  ['4'] = { '#.#', '#.#', '###', '..#', '..#' }, ['5'] = { '###', '#..', '###', '..#', '###' },
  ['6'] = { '###', '#..', '###', '#.#', '###' }, ['7'] = { '###', '..#', '.#.', '.#.', '.#.' },
  ['8'] = { '###', '#.#', '###', '#.#', '###' }, ['9'] = { '###', '#.#', '###', '..#', '###' },
}

function image(name)
  local img = rawget(_G, name)
  if type(img) ~= 'userdata' then return nil end
  if not desk.prepared[name] then
    pcall(function() img:setFilter('nearest', 'nearest') end)
    desk.prepared[name] = true
  end
  return img
end

function deskReady()
  return image(TABLE.img) ~= nil
end

-- a vanilla side_ weapon sprite cropped to its pixels (they sit in a 100x100 canvas)
local function vanillaWeapon(name)
  if desk.weaponCache[name] ~= nil then return desk.weaponCache[name] end
  local ok, img = pcall(function()
    local data = love.image.newImageData('sprites/side_' .. name .. '.png')
    local w, h = data:getDimensions()
    local x0, y0, x1, y1 = w, h, -1, -1
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local _, _, _, a = data:getPixel(x, y)
        if a > 0.05 then
          if x < x0 then x0 = x end
          if x > x1 then x1 = x end
          if y < y0 then y0 = y end
          if y > y1 then y1 = y end
        end
      end
    end
    if x1 < x0 then return false end
    local crop = love.image.newImageData(x1 - x0 + 1, y1 - y0 + 1)
    crop:paste(data, 0, 0, x0, y0, x1 - x0 + 1, y1 - y0 + 1)
    local cropped = love.graphics.newImage(crop)
    cropped:setFilter('nearest', 'nearest')
    return cropped
  end)
  if not ok then log('Weapon ' .. name .. ': ' .. tostring(img)) img = false end
  desk.weaponCache[name] = img or false
  return desk.weaponCache[name]
end

-- a new random weapon and bullet scatter each time the menu opens
function rollDesk()
  -- only the mod's own weapons lie on the table (no vanilla ones)
  desk.weapon = nil
  local pool = {}
  for _, w in ipairs(RECON_WEAPONS) do if weaponArt(w) then pool[#pool + 1] = w end end
  if #pool > 0 then
    local w = pool[love.math.random(1, #pool)]
    local img, quad, ww, wh = weaponArt(w)
    desk.weapon = { img = img, quad = quad, w = ww, h = wh, def = w }
    desk.weaponScale = clamp(math.floor(WEAPON_LENGTH / math.max(ww, 1) + 0.5), 4, 7)
  end
  desk.bullets = {}
  -- a few loose rounds along the top edge of the map, clear of most of it
  local mapW = DESK_MAP.tw * DESK_MAP.px
  for _ = 1, love.math.random(2, 4) do
    desk.bullets[#desk.bullets + 1] = {
      x = DESK_MAP.x + 40 + love.math.random() * (mapW - 310),   -- clear of the recorder
      y = DESK_MAP.y + 16 + love.math.random() * 26,
      r = love.math.random() * 360,
    }
  end
end

function buildDeskMap()
  local tw, th = DESK_MAP.tw, DESK_MAP.th
  local rng = love.math.newRandomGenerator(365)
  local ox, oy = rng:random() * 100, rng:random() * 100
  local noise = love.math.noise
  local data = love.image.newImageData(tw, th)
  data:mapPixel(function(x, y)
    local r, g, b
    local m = DESK_MAP.border
    if x < m or y < m or x >= tw - m or y >= th - m then
      local shade = 0.90 + (noise(ox + 200 + x * 0.35, oy + 200 + y * 0.35) - 0.5) * 0.06
      r, g, b = shade, shade * 0.975, shade * 0.86
      if x == 0 or y == 0 or x == tw - 1 or y == th - 1 then r, g, b = r * 0.8, g * 0.8, b * 0.8 end
    else
      local n = noise(ox + x * 0.065, oy + y * 0.065) * 0.7 + noise(ox + 50 + x * 0.19, oy + 50 + y * 0.19) * 0.3
      if n > 0.68 then r, g, b = 0.93, 0.93, 0.85
      elseif n > 0.56 then r, g, b = 0.78, 0.90, 0.68
      elseif n > 0.37 then r, g, b = 0.62, 0.83, 0.55
      else r, g, b = 0.50, 0.75, 0.47 end
      if (x - m) % DESK_MAP.grid == 0 or (y - m) % DESK_MAP.grid == 0 then r, g, b = r * 0.9, g * 0.9, b * 0.9 end
    end
    if x == math.floor(tw / 2) then r, g, b = r * 0.9, g * 0.9, b * 0.9 end
    return r, g, b, 1
  end)
  local img = love.graphics.newImage(data)
  img:setFilter('nearest', 'nearest')
  return img
end

function itemImage(item)
  if item.weapon then return desk.weapon or nil end
  return item.img and image(item.img)
end

local function itemScale(item)
  if item.weapon then return desk.weaponScale end
  return item.s
end

function drawProp(g, item, img)
  local s = itemScale(item)
  if item.weapon and desk.weapon then
    local wp = desk.weapon
    g.draw(wp.img, wp.quad, item.x, item.y, math.rad(item.r or 0), s, s, wp.w / 2, wp.h / 2)
    return
  end
  local w, h = img:getDimensions()
  g.draw(img, item.x, item.y, math.rad(item.r or 0), s, s, item.ox or w / 2, item.oy or h / 2)
end

-- point inside an item, in the item's own (unrotated, source pixel) frame
local function overItem(item, mx, my)
  if item.id == 'map' then
    return inRect(mx, my, DESK_MAP.x, DESK_MAP.y, DESK_MAP.tw * DESK_MAP.px, DESK_MAP.th * DESK_MAP.px)
  end
  if not item.name then return false end
  local img = itemImage(item)
  if not img then return false end
  local w, h
  if item.weapon then w, h = img.w, img.h else w, h = img:getDimensions() end
  local a = -math.rad(item.r or 0)
  local dx, dy = mx - item.x, my - item.y
  local s = itemScale(item)
  local lx = (dx * math.cos(a) - dy * math.sin(a)) / s
  local ly = (dx * math.sin(a) + dy * math.cos(a)) / s
  if item.hit then
    return lx >= item.hit[1] and ly >= item.hit[2] and lx <= item.hit[1] + item.hit[3] and ly <= item.hit[2] + item.hit[4]
  end
  local ox, oy = item.ox or w / 2, item.oy or h / 2
  return lx >= -ox and ly >= -oy and lx <= w - ox and ly <= h - oy
end

function deskItemAt(mx, my)
  if my >= SCENE_H then return nil end
  for i = #DESK, 1, -1 do
    local item = DESK[i]
    if item.name and overItem(item, mx, my) then return item end
  end
  return nil
end

function drawWood(g, h)
  local floor = image(FLOOR) or image(TABLE.img)
  local w, th = floor:getDimensions()
  if image(FLOOR) then g.setColor(1, 1, 1, 1) else g.setColor(0.36, 0.33, 0.30, 1) end
  g.draw(floor, 0, 0, 0, 1280 / w, h / th)
end

function drawTitle(g, text)
  if not text then return end
  g.setFont(inkFont(56))
  outlinedText(g, text, 0, 6, 1280, 'center', 1, 1, 1, 1)
end

