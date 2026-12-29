--@export ZOOM
-- ---------------------------------------------------------------------------
-- Zoom (mouse wheel, test map only): 2x closer to 4x wider than the vanilla
-- view. The world is drawn scaled about the middle of the screen (inserted
-- where drawState0 sets up its camera, undone where the HUD starts, so the
-- HUD stays as it is). Vanilla turns the mouse into map positions as
-- mouse + screenx, so while it handles the world it is given the mouse
-- position the zoomed view stands for; over HUD buttons it gets the real one.
-- The camera limits follow the zoom, so the view stays on the map.
-- ---------------------------------------------------------------------------
ZOOM = { z = 1, target = 1, MIN = 0.25, MAX = 2, STEP = 1.2, phase = nil, gen = 0 }

-- the camera clamped for the current zoom (screen middle stays the view's middle)
function ZOOM.clampCam(x, y)
  local dx, dy = 640 - 640 / ZOOM.z, 360 - 360 / ZOOM.z
  return clamp(x, -dx, maxCamX() + dx), clamp(y, -dy, maxCamY() + dy)
end

-- the map rectangle on screen: x0, y0, x1, y1
function ZOOM.view(p)
  local cx, cy = num(p.screenx, 0) + 640, num(p.screeny, 0) + 360
  return cx - 640 / ZOOM.z, cy - 360 / ZOOM.z, cx + 640 / ZOOM.z, cy + 360 / ZOOM.z
end

-- a real screen position -> the position vanilla should see (mouse + screenx = map point)
function ZOOM.toVanilla(mx, my)
  return 640 + (mx - 640) / ZOOM.z, 360 + (my - 360) / ZOOM.z
end

-- is the real mouse over one of the HUD's buttons? (soldier / vehicle buttons
-- are on the map, not the HUD)
function ZOOM.overHud(mx, my)
  if ZOOM.cacheGen == ZOOM.gen and ZOOM.cacheX == mx and ZOOM.cacheY == my then return ZOOM.cacheHit end
  local hit = false
  local p = currentPlayer()
  local list = rawget(_G, 'buttons')
  if p and type(list) == 'table' then
    local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
    for _, b in ipairs(list) do
      if type(b) == 'table' and type(b.X) == 'number' and type(b.label) == 'string'
        and not b.label:match('^troop_') and not b.label:match('^veh_') then
        local x, y = mx + sx, my + sy
        if x > b.X and x < b.X + num(b.width, 0) and y > b.Y and y < b.Y + num(b.height, 0) then hit = true break end
      end
    end
  end
  ZOOM.cacheGen, ZOOM.cacheX, ZOOM.cacheY, ZOOM.cacheHit = ZOOM.gen, mx, my, hit
  return hit
end

-- Cheeki's debug menu (F7) is on screen: it was drawn this frame or the last
-- (seen through its title, see install). It gets the real mouse, wheel and keys.
function R.debugOpen()
  return R.debugFrame ~= nil and num(R.frame, 0) - R.debugFrame <= 1
end

function ZOOM.mouseIsWorld(mx, my)
  return session ~= nil and not session.portraitDrag and ZOOM.z ~= 1 and not R.debugOpen() and ZOOM.phase == 'world' and not ZOOM.overHud(mx, my)
end

-- run fn with vanilla seeing the zoomed mouse
function ZOOM.inWorld(fn, ...)
  local before = ZOOM.phase
  ZOOM.phase = 'world'
  ZOOM.gen = ZOOM.gen + 1
  local ret = { n = 0 }
  local function keep(...) ret = { n = select('#', ...), ... } end
  keep(pcall(fn, ...))
  ZOOM.phase = before
  if not ret[1] then error(ret[2], 0) end
  return unpack(ret, 2, ret.n)
end

function ZOOM.wheel(dy, mx, my)
  if dy == 0 then return end
  ZOOM.target = clamp(ZOOM.target * (ZOOM.STEP ^ dy), ZOOM.MIN, ZOOM.MAX)
  if math.abs(ZOOM.target - 1) < 0.04 then ZOOM.target = 1 end
  ZOOM.anchor = { mx, my }
end

-- eases toward the wheel's zoom, keeping the map point under the mouse in place
function ZOOM.update(p, dt)
  if ZOOM.z == ZOOM.target then return end
  local old = ZOOM.z
  local nz = old + (ZOOM.target - old) * math.min(1, (dt or 0.016) * 14)
  if math.abs(nz - ZOOM.target) < 0.002 then nz = ZOOM.target end
  local a = ZOOM.anchor or { 640, 360 }
  local sx, sy = num(p.masterScreenx, num(p.screenx, 0)), num(p.masterScreeny, num(p.screeny, 0))
  local wx, wy = sx + 640 + (a[1] - 640) / old, sy + 360 + (a[2] - 360) / old
  ZOOM.z = nz
  sx, sy = ZOOM.clampCam(wx - 640 - (a[1] - 640) / nz, wy - 360 - (a[2] - 360) / nz)
  p.masterScreenx, p.masterScreeny = sx, sy
  p.screenx, p.screeny = sx, sy
end

function ZOOM.reset()
  ZOOM.z, ZOOM.target, ZOOM.anchor, ZOOM.phase = 1, 1, nil, nil
end

