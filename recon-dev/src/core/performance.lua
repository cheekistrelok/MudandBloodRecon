--@export PERF, endHudShift
-- ---------------------------------------------------------------------------
-- Explosion and particle housekeeping. Only during a Recon session; outside
-- one every function below hands straight back to the game's own code.
--   * finished explosions are dropped wherever they are (the game only drops
--     them within 1000 px of the camera, so off-screen ones pile up forever)
--   * an explosion only runs its damage checks on soldiers it can reach
--     (a grid of the soldiers, built once a frame when something explodes)
--   * particleUpdate removes dead particles in one pass at the end (the game
--     shifts the whole list once per dead particle)
--   * removed particle tables are cleared and reused for new particles
-- ---------------------------------------------------------------------------
PERF = {
  CELL = 256,          -- soldier grid cell (px)
  MARGIN = 64,         -- slack for soldiers that moved since the grid was built
  POOL_MAX = 16384,    -- spare particle tables kept (big fights run 30,000+ particles)
  frame = 0, gridFrame = -1, grid = {}, inGrid = {},
  near = nil, nearFor = nil, nearFrame = -1,
  dead = {}, deadN = 0, pool = {}, inUpdate = false,
}

-- Run after native damage, terrain, and support updates. Both Steam renderers
-- advance currentFrame only on draw, and skip visuals >=1000px from center.
function PERF.purgeExplosions(p,dt)
  PERF.nearFor,PERF.near=nil,nil
  local list = p and p.explosions
  if type(list) ~= 'table' then return end
  local n,j=#list,0
  if n==0 then return end
  local cx=p.screenx and p.screenx+640
  local cy=p.screeny and p.screeny+360
  for i=1,n do
    local e=list[i]
    if type(e)=='table' and e.tag~='delete' and type(e.currentFrame)=='number'
      and e.currentFrame<7 and type(e.x)=='number' and type(e.y)=='number'
      and (not cx or not cy or (e.x-cx)^2+(e.y-cy)^2<1000^2) then
      -- Normal playback takes 12 draws. Bound stalled entries without
      -- double-advancing frames or cutting short low-FPS animations.
      if e.reconLastFrame~=e.currentFrame then
        e.reconLastFrame,e.reconStalled=e.currentFrame,0
      elseif pause~=1 then
        e.reconStalled=e.reconStalled+(dt or 0)
      end
      if e.reconStalled<0.2 then
        j=j+1
        if j~=i then list[j]=e end
      end
    end
  end
  for i = j + 1, n do list[i] = nil end
end

function PERF.buildGrid(p)
  PERF.gridFrame = PERF.frame
  local grid, inGrid, C = {}, {}, PERF.CELL
  for _, d in ipairs(p and p.deployedTroops or {}) do
    if type(d) == 'table' and type(d.x) == 'number' and type(d.y) == 'number' then
      local key = math.floor(d.x / C) * 65536 + math.floor(d.y / C)
      local cell = grid[key]
      if not cell then cell = {} grid[key] = cell end
      cell[#cell + 1] = d
      inGrid[d] = true
    end
  end
  PERF.grid, PERF.inGrid = grid, inGrid
end

-- the soldiers an explosion can touch: exploDamageCheck does nothing past
-- fragRadius * 2 (and blastRadius / 2) except finish off a dying soldier,
-- which the caller still lets through. nil: check everyone.
function PERF.nearSet(p, explo)
  local fr, br = explo.fragRadius, explo.blastRadius
  if type(fr) ~= 'number' or type(br) ~= 'number' or type(explo.x) ~= 'number' or type(explo.y) ~= 'number' then
    return nil
  end
  if PERF.gridFrame ~= PERF.frame then PERF.buildGrid(p) end
  local r = math.max(fr * 2, br / 2) + PERF.MARGIN
  local C, x, y = PERF.CELL, explo.x, explo.y
  local set, grid = {}, PERF.grid
  for cx = math.floor((x - r) / C), math.floor((x + r) / C) do
    for cy = math.floor((y - r) / C), math.floor((y + r) / C) do
      local cell = grid[cx * 65536 + cy]
      if cell then
        for _, d in ipairs(cell) do
          if (d.x - x) ^ 2 + (d.y - y) ^ 2 <= r * r then set[d] = true end
        end
      end
    end
  end
  return set
end

-- false: this soldier is out of the explosion's reach (skip the game's check)
function PERF.reaches(dude, explo)
  if PERF.nearFor ~= explo or PERF.nearFrame ~= PERF.frame then
    PERF.nearFor, PERF.nearFrame = explo, PERF.frame
    PERF.near = PERF.nearSet(currentPlayer(), explo)
  end
  local near = PERF.near
  if not near or near[dude] or not PERF.inGrid[dude] then return true end   -- (new this frame: checked)
  return num(dude.health, 0) <= 10 and num(dude.called, 0) == 0             -- dying: the game finishes him off
end

-- particleUpdate's removals (qm.toml routes them here): marked now, removed
-- in one pass when particleUpdate is done
function QM_ReconPartKill(i, ticle)
  if session and PERF.inUpdate and type(ticle) == 'table' then
    if not PERF.dead[ticle] then
      PERF.dead[ticle] = true
      PERF.deadN = PERF.deadN + 1
    end
    return
  end
  local p = currentPlayer()
  if p and type(p.particles) == 'table' then table.remove(p.particles, i) end
end

function PERF.compact(p)
  if PERF.deadN == 0 then return end
  local dead, found = PERF.dead, {}
  PERF.dead, PERF.deadN = {}, 0
  local list = p and p.particles
  if type(list) ~= 'table' then return end
  local n, j = #list, 0
  for i = 1, n do
    local t = list[i]
    if dead[t] then
      found[t] = true
    else
      j = j + 1
      list[j] = t
    end
  end
  for i = j + 1, n do list[i] = nil end
  -- the removed tables, emptied, for the next particles
  local pool = PERF.pool
  for t in pairs(found) do
    if #pool >= PERF.POOL_MAX then break end
    for k in pairs(t) do t[k] = nil end
    pool[#pool + 1] = t
  end
end

-- every `newPart = {}` of the game (qm.toml): a spare table when there is one
function QM_ReconNewPart()
  if session then
    local pool = PERF.pool
    local n = #pool
    if n > 0 then
      local t = pool[n]
      pool[n] = nil
      return t
    end
  end
  return {}
end

function PERF.reset()
  PERF.pool, PERF.dead, PERF.deadN = {}, {}, 0
  PERF.grid, PERF.inGrid, PERF.gridFrame = {}, {}, -1
  PERF.near, PERF.nearFor, PERF.inUpdate = nil, nil, false
end

-- Called (from the displayMousePromptIcons hook) right where drawState0 stops drawing
-- the world and starts drawing the HUD. Much of the vanilla HUD is placed at
-- a fixed y without player.screeny (the game never scrolled vertically), so
-- for the rest of the frame the HUD is drawn with the vertical scroll removed.
function QM_ReconHudBegin()
  local p = currentPlayer()
  if session and not hudShifted and p and type(p.screeny) == 'number' then
    savedScreeny = p.screeny
    love.graphics.translate(0, savedScreeny)
    p.screeny = 0
    hudShifted = true
  end
end

function endHudShift()
  if hudShifted then
    local p = currentPlayer()
    if p then p.screeny = savedScreeny end
    hudShifted = false
  end
end


-- The game applies losses in both moraleHit and direct event handlers.
function QM_ReconMoraleLoss(d, amount)
  if session and d and d.faction=='allied' and amount>0 then return amount*.5 end
  return amount
end

-- Debris rolls twice per frame for 15-second smoke puffs. Allow a short
-- burst for isolated hits, then 240 puffs per second across all fragments.
function PERF.refillSmoke(dt)
  session.smokeBudget = math.min(48, (session.smokeBudget or 48) + 240 * dt)
end

function QM_ReconTrail(kind)
  if kind ~= 'smokeDrip' or not session then return true end
  local left = session.smokeBudget or 48
  if left < 1 then return false end
  session.smokeBudget = left - 1
  return true
end

-- Bound cosmetic loops only. Preserve the original control flow and all damage.
function QM_ReconFxCount(n,limit)
  if not session then return n end
  if PERF.fxFrame~=PERF.frame then PERF.fxFrame,PERF.fxLeft=PERF.frame,140 end
  local count=math.min(math.floor(n),limit,PERF.fxLeft)
  PERF.fxLeft=PERF.fxLeft-count
  return count
end
