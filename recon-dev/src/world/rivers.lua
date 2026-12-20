--@export planRivers, placeRivers
-- ---------------------------------------------------------------------------
-- Rivers
--
-- The vanilla river is one straight 155 x 1128 sprite. Here it is cut into
-- short slices (several source offsets, each also mirrored), the back edge of
-- each slice is feathered, and the slices are chained along a winding path:
-- each one rotated to the path direction and overlapping the previous one by
-- half, so the joins blend into one continuous river of any length or shape.
-- Water behaviour comes from the same "water" groundType the vanilla river
-- uses (splash footsteps, ripples, drips, fire put out, bullet and shell
-- impacts on water), laid along the path as overlapping circles.
-- ---------------------------------------------------------------------------
local RIVER = {
  sliceLen = 128,      -- source pixels per slice
  feather = 48,        -- feathered pixels at the back of each slice
  variants = 6,        -- source offsets (x2 with mirroring)
  waterHalf = 45,      -- half the width of the open water in the sprite
  baseStep = 64,       -- path step = half a slice, at scale 1
  maxRivers = 3,
}
local riverSlices, riverCores = nil, nil

-- Each slice also gets a water-only twin ("core"): the same pixels with the
-- banks cut away row by row (kept 3px inside the darker rim, soft sides).
-- Where rivers cross, the cores are drawn over both rivers, so each river's
-- water covers the other's banks and they flow through each other.
local function waterExtents(src, y0, L, sw, flip)
  local ext = {}
  for y = 0, L - 1 do
    local l, r = sw, -1
    for x = 0, sw - 1 do
      local sx = x
      if flip == 1 then sx = sw - 1 - x end
      local cr, _, cb, ca = src:getPixel(sx, y0 + y)
      if ca > 0.78 and cb > cr + 0.1 then
        if x < l then l = x end
        if x > r then r = x end
      end
    end
    ext[y] = { l, r }
  end
  return ext
end

local function buildRiverSlices()
  if riverSlices then return riverSlices, riverCores end
  local src = love.image.newImageData('sprites/river.png')
  local sw, sh = src:getWidth(), src:getHeight()
  local L, F = RIVER.sliceLen, RIVER.feather
  local list, cores = {}, {}
  for v = 1, RIVER.variants do
    local y0 = 100 + math.floor((sh - 200 - L) * (v - 1) / (RIVER.variants - 1))
    for flip = 0, 1 do
      local ext = waterExtents(src, y0, L, sw, flip)
      local data = love.image.newImageData(sw, L)
      data:mapPixel(function(x, y)
        local sx = x
        if flip == 1 then sx = sw - 1 - x end
        local r, g, b, a = src:getPixel(sx, y0 + y)
        if y < F then a = a * (y / F) end
        return r, g, b, a
      end)
      local core = love.image.newImageData(sw, L)
      core:mapPixel(function(x, y)
        local r, g, b, a = data:getPixel(x, y)
        local inside = math.min(x - ext[y][1], ext[y][2] - x) - 3
        if inside < 0 then return r, g, b, 0 end
        return r, g, b, a * math.min(1, (inside + 1) / 4)
      end)
      local n = #list + 1
      rawset(_G, 'reconRiverSlice' .. n, love.graphics.newImage(data))
      rawset(_G, 'reconRiverCore' .. n, love.graphics.newImage(core))
      list[n] = 'reconRiverSlice' .. n
      cores[n] = 'reconRiverCore' .. n
    end
  end
  riverSlices, riverCores = list, cores
  return list, cores
end

local function wrapAngle(a)
  return (a + math.pi) % (2 * math.pi) - math.pi
end

-- A path from one map edge to another (opposite edge 70%, a neighbouring
-- edge 30%). The heading is pulled toward the exit and pushed around by two
-- octaves of noise, with a limited turn rate, so the river weaves naturally;
-- a low meander value gives a fairly straight river.
local function riverPath()
  local W, H = R.mapW, R.mapH
  local rnd = love.math.random
  local scale = 0.8 + rnd() * 0.5
  local step = RIVER.baseStep * scale
  local function edgePoint(side)
    local m = 900
    if side == 1 then return rnd(m, W - m), -250
    elseif side == 2 then return W + 250, rnd(m, H - m)
    elseif side == 3 then return rnd(m, W - m), H + 250
    end
    return -250, rnd(m, H - m)
  end
  local entry = rnd(1, 4)
  local exit = (entry + 1) % 4 + 1                       -- opposite edge
  if rnd() < 0.3 then
    if rnd() < 0.5 then exit = entry % 4 + 1 else exit = (entry + 2) % 4 + 1 end
  end
  local x, y = edgePoint(entry)
  local gx, gy = edgePoint(exit)
  local heading = math.atan2(gy - y, gx - x)
  local meander = (rnd() ^ 0.7) * 1.15
  local freq = 0.00025 + rnd() * 0.0005
  local seedA, seedB = rnd() * 1000, rnd() * 1000
  local maxTurn = step / 380
  local pts = { { x, y } }
  local travelled = 0
  for _ = 1, 3000 do
    local toGoal = math.atan2(gy - y, gx - x)
    local wobble = clamp((love.math.noise(seedA, travelled * freq) - 0.5) * 3, -1, 1) * meander
      + (love.math.noise(seedB, travelled * freq * 3.1) - 0.5) * 0.5 * meander
    local turn = clamp(wrapAngle(toGoal + wobble - heading), -maxTurn, maxTurn)
    heading = heading + turn
    x, y = x + math.cos(heading) * step, y + math.sin(heading) * step
    travelled = travelled + step
    pts[#pts + 1] = { x, y }
    if (gx - x) ^ 2 + (gy - y) ^ 2 < (step * 2) ^ 2 then break end
    if travelled > 1500 and (x < -400 or y < -400 or x > W + 400 or y > H + 400) then break end
  end
  return pts, scale, step
end

-- the pixel line for the M map: one texel per cell the river passes through
function R.riverTexels(pts)
  local tpw = MAP.size / PX
  local seen, list = {}, {}
  for i = 2, #pts do
    local ax, ay = pts[i - 1][1] / R.mapW * tpw, pts[i - 1][2] / R.mapH * tpw
    local bx, by = pts[i][1] / R.mapW * tpw, pts[i][2] / R.mapH * tpw
    local n = math.max(1, math.ceil(math.max(math.abs(bx - ax), math.abs(by - ay)) * 2))
    for k = 0, n do
      local tx = math.floor(ax + (bx - ax) * k / n)
      local ty = math.floor(ay + (by - ay) * k / n)
      if tx >= 0 and ty >= 0 and tx < tpw and ty < tpw then
        local key = ty * 4096 + tx
        if not seen[key] then
          seen[key] = true
          list[#list + 1] = { tx, ty }
        end
      end
    end
  end
  return list
end

function R.pathRotation(pts, i)
  local a, b = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
  return math.atan2(-(b[1] - a[1]), b[2] - a[2])   -- slice's long axis along the path
end

local function placeRiver(field, pts, scale)
  local slices = buildRiverSlices()
  local half = RIVER.waterHalf * scale
  local used = {}
  for i, p in ipairs(pts) do
    local id = love.math.random(1, 2147483646)
    used[i] = love.math.random(1, #slices)
    field.deco[#field.deco + 1] = {
      name = slices[used[i]],
      x = p[1], y = p[2], size = 10 * scale,
      rotation = R.pathRotation(pts, i),
      imunity = 1, radius = half, cheeseID = id, reconRiver = true,
    }
    local wetRadius=R.roads.waterRadius(p[1],p[2],half)
    if wetRadius>0 then
      field.groundType[#field.groundType + 1] = {
        name = 'water', incline = 0, x = p[1], y = p[2],
        radius = wetRadius, width = 0, length = 0, offSet = 0,
        noisy = 'yes', noiseRange = 300, slowy = 'yes', parts = 'no', smoke = 'no',
        water = 'no', cover = 0, midpoint = 0, cheeseID = id,
      }
    end
  end
  return used
end

-- water-only cores over every stretch of a river near another river
-- (drawn after all rivers, so they sit on top of both)
local CROSS_PAD = 5
function R.addCrossings(field)
  local _, cores = buildRiverSlices()
  for i, A in ipairs(R.rivers) do
    local mark = {}
    for j, B in ipairs(R.rivers) do
      if j ~= i then
        local reach = (A.half + B.half + 90 * (A.scale + B.scale) / 2) ^ 2
        for ia, p in ipairs(A.pts) do
          for _, q in ipairs(B.pts) do
            if (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2 < reach then
              for k = ia - CROSS_PAD, ia + CROSS_PAD do
                if A.pts[k] then mark[k] = true end
              end
              break
            end
          end
        end
      end
    end
    for k = 1, #A.pts do
      if mark[k] then
        local p = A.pts[k]
        field.deco[#field.deco + 1] = {
          name = cores[A.slices[k]], x = p[1], y = p[2], size = 10 * A.scale,
          rotation = R.pathRotation(A.pts, k), imunity = 1, radius = A.half,
          cheeseID = love.math.random(1, 2147483646), reconRiver = true,
        }
      end
    end
  end
end

-- 0-3 rivers: their paths are planned with the mission (the landing zone
-- is then picked clear of them), the sprites placed when the map loads
function planRivers()
  R.rivers = {}
  local count = love.math.random(0, RIVER.maxRivers)
  local cx, cy = R.mapW / 2, R.mapH / 2
  for _ = 1, count do
    local pts, scale
    for _ = 1, 15 do                       -- keep the middle clearing dry
      pts, scale = riverPath()
      local reach = R.LZR + 120 + RIVER.waterHalf * scale
      local clear = true
      for _, p in ipairs(pts) do
        if (p[1] - cx) ^ 2 + (p[2] - cy) ^ 2 < reach * reach then clear = false break end
      end
      if clear then break end
      pts = nil
    end
    if pts then
      R.rivers[#R.rivers + 1] = {
        pts = pts, texels = R.riverTexels(pts), scale = scale, half = RIVER.waterHalf * scale,
      }
    end
  end
  return #R.rivers
end

function placeRivers(field)
  for _, rv in ipairs(R.rivers or {}) do rv.slices = placeRiver(field, rv.pts, rv.scale) end
  if #(R.rivers or {}) > 1 then R.addCrossings(field) end
  return #(R.rivers or {})
end

-- vanilla river ambience, louder the closer the camera is to a river
local riverSoundTimer = 0
function R.updateRiverSound(dt)
  riverSoundTimer = riverSoundTimer - dt
  if riverSoundTimer > 0 then return end
  riverSoundTimer = 0.25
  if #R.rivers == 0 or not riverSound then return end
  local p = currentPlayer()
  local cx, cy = num(p.masterScreenx, 0) + 640, num(p.masterScreeny, 0) + 360
  local best = math.huge
  for _, river in ipairs(R.rivers) do
    for i = 1, #river.pts, 3 do
      local q = river.pts[i]
      local d = (q[1] - cx) ^ 2 + (q[2] - cy) ^ 2
      if d < best then best = d end
    end
  end
  local volume = clamp(1 - (math.sqrt(best) - 200) / 1400, 0, 1) * 0.7
  pcall(function()
    riverSound:setLooping(true)
    riverSound:setVolume(volume)
    if volume > 0 and not riverSound:isPlaying() then riverSound:play() end
  end)
end

