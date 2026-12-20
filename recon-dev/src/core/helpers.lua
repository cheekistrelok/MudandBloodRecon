--@export clamp, num, log, toast, active, currentPlayer, onMainMenu, inRect, font, blank, playSound, sectorName, maxCamX, maxCamY
-- ---------------------------------------------------------------------------
-- small helpers
-- ---------------------------------------------------------------------------
function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

function num(v, fallback)
  if type(v) == 'number' then return v end
  return fallback
end

function log(txt)
  print(TAG .. ' ' .. tostring(txt))
end

function toast(txt)
  message, messageTimer = txt, 4
  log(txt)
end

function active()
  return session ~= nil
end

function currentPlayer()
  if type(player) == 'table' then return player end
  return nil
end

function onMainMenu()
  local p = currentPlayer()
  return (not session) and p ~= nil and p.gameState ~= 0 and menuPage == 1
end

function inRect(mx, my, x, y, w, h)
  return mx >= x and mx < x + w and my >= y and my < y + h
end

function font(size)
  if not fonts[size] then fonts[size] = love.graphics.newFont(size) end
  return fonts[size]
end

function blank()
  if not blankImage then
    blankImage = love.graphics.newImage(love.image.newImageData(1, 1))
  end
  return blankImage
end

function playSound(name)
  pcall(function()
    local snd = _G[name]
    if snd and snd.clone then snd:clone():play() end
  end)
end

function sectorName(x, y)
  local col = clamp(math.floor(x / (R.mapW / SECTORS)) + 1, 1, SECTORS)
  local row = clamp(math.floor(y / (R.mapH / SECTORS)) + 1, 1, SECTORS)
  return ROW_NAMES[row] .. col
end

function maxCamX()
  local p = currentPlayer()
  return num(p and p.endLine, R.mapW) - 1000   -- vanilla horizontal limit
end

function maxCamY()
  return math.max(0, R.mapH - VANILLA_H)
end

