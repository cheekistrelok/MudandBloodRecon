--@export JUNGLE
-- ---------------------------------------------------------------------------
-- Jungle
--
-- Custom crowns and ground cover with Flash Recon rocks (assets/sprites/
-- reconJungle_*), plus the vanilla rocks, spread over the test map by two
-- octaves of noise: thick patches, sparse scrub and open clearings. None in
-- the rivers. The middle of the map is always a clearing big enough for a
-- helicopter; the squad lands in a clearing picked on the mission map.
--   canopy (palms, bushes): drawn by the mod over the soldiers, like the
--     vanilla trees, culled to the screen; see-through near your own men.
--   ground (rocks, ferns): vanilla deco entries, only those near the camera
--     are in player.deco at any time.
-- No cover: jungle only blocks line of sight. A tree blocks with its trunk
-- (a small circle on the crown, where the fronds meet), not its whole crown.
-- Trees, bushes and rocks block line of sight (ferns don't): los/los2/los3 are wrapped with a check
-- against a spatial grid (vanilla's own check loops over every object at
-- every step, which would crawl with thousands of them). F9 shows the
-- line-of-sight circles, like the vanilla trees'.
-- ---------------------------------------------------------------------------
JUNGLE = {
  CELL = 256,             -- line-of-sight grid
  VCELL = 512,            -- drawing grid
  LZR = R.LZR,            -- clear radius a helicopter needs to land
  FADE = 1.7,             -- canopy turns see-through within this x its radius of a soldier
  canopyKinds = {
    -- Keep original placement, LOS and debris scales. The new textures
    -- are already sized for normal zoom and use a separate draw scale.
    { img = 'reconJungle_palm1', w = 55, scale = { 2.0, 2.8 }, los = 0.11, weight = 30 },
    { img = 'reconJungle_palm2', w = 54, scale = { 2.0, 2.8 }, los = 0.11, weight = 25 },
    { img = 'reconJungle_palm3', w = 55, scale = { 2.0, 2.8 }, los = 0.11, weight = 25 },
    { img = 'reconJungle_palm3', w = 54, scale = { 1.8, 2.4 }, los = 0.11, weight = 6, debris = 'reconJungle_palm4' },
    { img = 'reconJungle_bush1', bush = true, w = 89, scale = { 1.5, 2.1 }, los = 0.09, weight = 20 },
  },
  groundKinds = {
    -- Native ground decals ignore alpha fields, so this sprite has 50% alpha baked in.
    fern = {
      { img = 'reconJungle_groundBush', w = 23, scale = { 2.0, 2.8 }, coverScale = 0.37 },
      { img = 'reconJungle_groundBush', w = 32, scale = { 1.8, 2.5 }, coverScale = 0.49 },
    },
    rock = {
      { img = 'reconJungle_rock1', w = 63, scale = { 1.3, 1.9 }, los = 0.38, shadow = 'reconJungle_rock1_sh' },
      { img = 'reconJungle_rock2', w = 48, scale = { 1.4, 2.0 }, los = 0.42, shadow = 'reconJungle_rock2_sh' },
      { img = 'reconJungle_rock3', w = 30, scale = { 1.5, 2.2 }, los = 0.42, shadow = 'reconJungle_rock3_sh' },
      { img = 'rock1', w = 123, scale = { 0.4, 0.7 }, los = 0.40, shadow = 'reconJungle_vrock1_sh' },
      { img = 'rock2', w = 141, scale = { 0.4, 0.7 }, los = 0.40, shadow = 'reconJungle_vrock2_sh' },
      { img = 'rock3', w = 123, scale = { 0.4, 0.7 }, los = 0.40, shadow = 'reconJungle_vrock3_sh' },
      { img = 'rock4', w = 144, scale = { 0.4, 0.7 }, los = 0.40, shadow = 'reconJungle_vrock4_sh' },
      { img = 'rock5', w = 106, scale = { 0.4, 0.7 }, los = 0.40, shadow = 'reconJungle_vrock5_sh' },
    },
  },
  -- canopy chance per 72 px cell: thick / sparse / clearing
  density = { 0.585, 0.2, 0.004 },
  active = false,
  canopy = {}, ground = {}, grid = {}, vgrid = {}, ggrid = {}, mapPoints = {},
  stamp = 0, lastWin = nil, timer = 0,
}

function JUNGLE.jkey(cx, cy) return cy * 65536 + cx end

function JUNGLE.jinsert(grid, cell, o, rad)
  for cy = math.floor((o.y - rad) / cell), math.floor((o.y + rad) / cell) do
    for cx = math.floor((o.x - rad) / cell), math.floor((o.x + rad) / cell) do
      local k = JUNGLE.jkey(cx, cy)
      local list = grid[k]
      if not list then list = {} grid[k] = list end
      list[#list + 1] = o
    end
  end
end

function JUNGLE.clear()
  if JUNGLE.clearDebris then JUNGLE.clearDebris() end
  JUNGLE.active = false
  JUNGLE.canopy, JUNGLE.ground, JUNGLE.grid, JUNGLE.vgrid, JUNGLE.ggrid = {}, {}, {}, {}, {}
  JUNGLE.lastWin = nil
  JUNGLE.patchGrid = {}
  JUNGLE.mapPoints = {}
end

-- Vanilla bgPatch draws beneath roads and all ground objects. Keep its
-- random stream separate so foliage, objectives and patrols stay on seed.
local function groundPatches(w,h,seed,density)
  local kinds={}
  for i=1,6 do
    local name='bg'..i
    if type(rawget(_G,name))=='userdata' then kinds[i]=name end
  end
  if not next(kinds) then return end
  local rng=love.math.newRandomGenerator(seed)
  local step=190
  for gy=-2,math.ceil(h/step)+1 do
    for gx=-2,math.ceil(w/step)+1 do
      local x,y=(gx+rng:random())*step,(gy+rng:random())*step
      -- Olive shade under stands of palms, straw and earth in clearings.
      local shade=density(x,y)+.32*(love.math.noise(x/380,y/380)-.5)
      local first=shade>.56 and 1 or (shade>.44 and 3 or 5)
      local name=kinds[first+rng:random(0,1)]
      if name then
        local patch={x=x,y=y,name=name,scale=1.35+rng:random()*1.45,rotation=rng:random()*math.pi*2}
        JUNGLE.jinsert(JUNGLE.patchGrid,JUNGLE.VCELL,patch,0)
      end
    end
  end
end

function JUNGLE.generate()
  JUNGLE.clear()
  JUNGLE.warmed = nil
  local rnd = love.math.random
  local W, H = R.mapW, R.mapH
  local rgrid, RC = {}, 256
  for _, rv in ipairs(R.rivers or {}) do
    for _, p in ipairs(rv.pts) do
      local k = JUNGLE.jkey(math.floor(p[1] / RC), math.floor(p[2] / RC))
      rgrid[k] = rgrid[k] or {}
      table.insert(rgrid[k], { p[1], p[2], rv.half })
    end
  end
  if R.road then
    local function reserve(x,y,radius)
      local key=JUNGLE.jkey(math.floor(x/RC),math.floor(y/RC))
      rgrid[key]=rgrid[key] or {}
      table.insert(rgrid[key],{x,y,radius})
    end
    for _,p in ipairs(R.road.pts) do reserve(p[1],p[2],R.roads.half+8) end
    for _,b in ipairs(R.road.bridges) do
      for i=-2,2 do reserve(b.x+i*57*b.scale*b.uy,b.y-i*57*b.scale*b.ux,54*b.scale) end
    end
  end
  local function wet(x, y, pad)
    local gx, gy = math.floor(x / RC), math.floor(y / RC)
    local span = 1 + math.floor(pad / RC)
    for yy = gy - span, gy + span do
      for xx = gx - span, gx + span do
        for _, q in ipairs(rgrid[JUNGLE.jkey(xx, yy)] or {}) do
          local reach = q[3] + pad
          if (x - q[1]) ^ 2 + (y - q[2]) ^ 2 < reach * reach then return true end
        end
      end
    end
    return false
  end
  JUNGLE.wet = wet
  local s1, s2, s3, s4 = rnd() * 500, rnd() * 500, rnd() * 500, rnd() * 500
  local function density(x, y)
    return 0.65 * love.math.noise(x / 2300 + s1, y / 2300 + s2) + 0.35 * love.math.noise(x / 650 + s3, y / 650 + s4)
  end
  groundPatches(W,H,math.floor(s1*1000000),density)
  local function image(name)
    local img = rawget(_G, name)
    if type(img) ~= 'userdata' then return nil end
    if name:match('^reconJungle_') then pcall(function() img:setFilter('linear', 'linear') end) end
    return img
  end
  local function pick(list)
    local total = 0
    for _, k in ipairs(list) do total = total + (k.weight or 1) end
    local r = rnd() * total
    for _, k in ipairs(list) do
      r = r - (k.weight or 1)
      if r <= 0 then return k end
    end
    return list[#list]
  end
  local function blocker(o, kind, k, s)
    o.kind = kind
    if kind == 'fern' then return end            -- ferns are ground cover: they don't block sight
    o.r = k.w * s * k.los
    o.r2 = o.r * o.r
    JUNGLE.jinsert(JUNGLE.grid, JUNGLE.CELL, o, o.r)
  end
  local D = JUNGLE.density
  local mcx, mcy = W / 2, H / 2
  local function middle(x, y, pad)            -- inside the guaranteed middle clearing
    local reach = JUNGLE.LZR + 60 + pad
    return (x - mcx) ^ 2 + (y - mcy) ^ 2 < reach * reach
  end
  -- canopy
  local SP = 72
  for gy = 0, math.floor(H / SP) do
    for gx = 0, math.floor(W / SP) do
      local x, y = (gx + rnd()) * SP, (gy + rnd()) * SP
      local v = density(x, y)
      local p = v > 0.57 and D[1] or (v > 0.44 and D[2] or D[3])
      if rnd() < p then
        local k = pick(JUNGLE.canopyKinds)
        local img = image(k.img)
        local s = k.scale[1] + rnd() * (k.scale[2] - k.scale[1])
        local opacity = 0.5
        local drawScale = (k.bush and 1 or 0.72) * 2 * s / (k.scale[1] + k.scale[2])
        if img and not wet(x, y, k.w * s * 0.35) and not middle(x, y, k.w * s * 0.5) then
          local o = { x = x, y = y, img = img, s = s, rot = rnd() * math.pi * 2,
            ox = img:getWidth() / 2, oy = img:getHeight() / 2, drawScale = drawScale,
            fadeRadius = math.max(img:getWidth(), img:getHeight()) * drawScale * 0.5,
            vis = k.w * s * 0.5, opacity = opacity, fade = opacity }
          o.kindName = k.debris or k.img
          blocker(o, 'tree', k, s)
          JUNGLE.canopy[#JUNGLE.canopy + 1] = o
          JUNGLE.jinsert(JUNGLE.vgrid, JUNGLE.VCELL, o, 0)
        end
      end
    end
  end
  -- ground: ferns, and (rarer) rocks
  SP = 110
  for gy = 0, math.floor(H / SP) do
    for gx = 0, math.floor(W / SP) do
      local x, y = (gx + rnd()) * SP, (gy + rnd()) * SP
      local v = density(x, y)
      local kind
      local roll = rnd()
      if roll < 0.011 then kind = 'rock'
      elseif roll < 0.011 + (v > 0.57 and 0.3 or (v > 0.44 and 0.18 or 0.05)) then kind = 'fern' end
      if kind then
        local list = JUNGLE.groundKinds[kind]
        local k = list[rnd(1, #list)]
        local img = image(k.img)
        local s = k.scale[1] + rnd() * (k.scale[2] - k.scale[1])
        if img and not wet(x, y, k.w * s * 0.5) and not (kind == 'rock' and middle(x, y, k.w * s * 0.5)) then
          local rot = rnd() * math.pi * 2
          local o = { x = x, y = y, vis = k.w * s * 0.5 }
          o.deco = { name = k.img, x = x, y = y, size = s * (k.coverScale or 1) * 10, rotation = rot, imunity = 1,
            cheeseID = rnd(1, 2147483646), reconJungle = true }
          if k.shadow and type(rawget(_G, k.shadow)) == 'userdata' then
            o.shadow = { name = k.shadow, x = x + 5, y = y + 5, size = s * 10, rotation = rot, imunity = 1,
              cheeseID = rnd(1, 2147483646), reconJungle = true }
          end
          blocker(o, kind, k, s)
          JUNGLE.ground[#JUNGLE.ground + 1] = o
          JUNGLE.jinsert(JUNGLE.ggrid, JUNGLE.VCELL, o, 0)
        end
      end
    end
  end
  JUNGLE.rebuildMapPoints()
  JUNGLE.active = true
  return #JUNGLE.canopy, #JUNGLE.ground
end

-- one point per sector-map texel with standing trees in it (for the M map)
function JUNGLE.rebuildMapPoints()
  local W, H = R.mapW, R.mapH
  local tw = MAP.size / PX
  local seenT, pts = {}, {}
  for _, o in ipairs(JUNGLE.canopy) do
    if not o.dead then
      local tx, ty = math.floor(o.x / W * tw), math.floor(o.y / H * tw)
      local k = ty * 4096 + tx
      if not seenT[k] and tx >= 0 and ty >= 0 and tx < tw and ty < tw then
        seenT[k] = true
        pts[#pts + 1] = { x = (tx + 0.5) / tw * W, y = (ty + 0.5) / tw * H }
      end
    end
  end
  JUNGLE.mapPoints = pts
end

-- objects of the drawing grids within rectangles {x0, y0, x1, y1} (each once)
function JUNGLE.jquery(grids, rects, out)
  JUNGLE.stamp = JUNGLE.stamp + 1
  local st = JUNGLE.stamp
  local C = JUNGLE.VCELL
  for _, grid in ipairs(grids) do
    for _, r in ipairs(rects) do
      for cy = math.floor(r[2] / C), math.floor(r[4] / C) do
        for cx = math.floor(r[1] / C), math.floor(r[3] / C) do
          for _, o in ipairs(grid[JUNGLE.jkey(cx, cy)] or {}) do
            if o.seen ~= st then
              o.seen = st
              out[#out + 1] = o
            end
          end
        end
      end
    end
  end
  return out
end

-- is there room for a helicopter at (x, y)? (no tree or rock within LZR, no
-- water, not at the map edge; ferns are fine)
function JUNGLE.lzClear(x, y)
  local R0 = JUNGLE.LZR
  if x < R0 + 150 or y < R0 + 150 or x > R.mapW - R0 - 150 or y > R.mapH - R0 - 150 then return false end
  if JUNGLE.wet and JUNGLE.wet(x, y, R0 * 0.8) then return false end
  local near = JUNGLE.jquery({ JUNGLE.vgrid, JUNGLE.ggrid }, { { x - R0 - 200, y - R0 - 200, x + R0 + 200, y + R0 + 200 } }, {})
  for _, o in ipairs(near) do
    if o.kind ~= 'fern' and o.kind ~= 'bake' and not o.dead then
      local reach = R0 + (o.kind == 'rock' and o.r or o.vis * 0.5)
      if (o.x - x) ^ 2 + (o.y - y) ^ 2 < reach * reach then return false end
    end
  end
  return true
end

-- the nearest clearing to (x, y), searching outward
function JUNGLE.findLZ(x, y)
  if JUNGLE.lzClear(x, y) then return x, y end
  for ring = 1, 60 do
    local d = ring * 150
    local n = 8 + ring * 4
    for i = 0, n - 1 do
      local a = i / n * math.pi * 2
      local px, py = x + math.cos(a) * d, y + math.sin(a) * d
      if JUNGLE.lzClear(px, py) then return px, py end
    end
  end
  return x, y
end

-- the next mission's ground: rivers and jungle, made when its map is first
-- looked at (and kept until the mission is flown)
-- Each mission on the table's board has its own seed: its ground and intel
-- come out the same every time it is opened.
function JUNGLE.ensurePlan(mapW)
  local seed = R.selMission and R.selMission.seed
  if R.plan and R.plan.seed == seed then return R.plan end
  R.mapW = mapW or R.mapW or 12600
  R.mapH = R.mapW
  local state = love.math.getRandomState()
  if seed then love.math.setRandomSeed(seed) end
  local okR, nRivers = pcall(planRivers)
  if not okR then log('River planning failed: ' .. tostring(nRivers)) R.rivers = {} end
  local okRoad,errRoad=pcall(R.roads.plan)
  if not okRoad then R.road=nil log('Road planning failed '..tostring(errRoad)) end
  local okJ, err = pcall(JUNGLE.generate)
  if not okJ then log('Jungle generation failed: ' .. tostring(err)) JUNGLE.clear() end
  -- structures (flash createBattlefield), with the trees cleared round them
  local hp = currentPlayer()
  local okS, errS = pcall(squad.STRUCT.plan, num(hp and hp.reconHeat, 0), R.selMission and R.selMission.structures)
  if not okS then log('Structures not planned: ' .. tostring(errS)) squad.STRUCT.planned = {} end
  local rnd = love.math.random
  local signal = ({ 'Poor', 'Normal', 'Good' })[rnd(1, 3)]
  local w = rnd(1, 100)
  R.plan = { mapW = R.mapW, seed = seed,
    intel = { signal = signal, weather = (w <= 20 and 'Rain') or (w <= 30 and 'Storm') or 'Clear' } }
  -- the enemy force, from the heat (as the flash game)
  local prof = currentPlayer()
  local okF, errF = pcall(squad.VC.planForce, R.plan.intel, clamp(num(prof and prof.reconHeat, 0), 0, 100),
    num(prof and prof.reconIntel, 50))
  if not okF then log('Enemy force not planned: ' .. tostring(errF)) end
  if seed then love.math.setRandomState(state) end
  return R.plan
end

-- keeps the ground objects near the camera in player.deco
function JUNGLE.update(p, dt)
  if not JUNGLE.active or type(p.deco) ~= 'table' then return end
  JUNGLE.timer = JUNGLE.timer - (dt or 0)
  local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
  local w = JUNGLE.lastWin
  if w and JUNGLE.timer > 0 and math.abs(sx - w[1]) < 200 and math.abs(sy - w[2]) < 200 and w[3] == ZOOM.z then return end
  JUNGLE.timer = 0.25
  JUNGLE.lastWin = { sx, sy, ZOOM.z }
  -- ground sprites: around the camera
  local keep = {}
  for _, d in ipairs(p.deco) do if not d.reconJungle then keep[#keep + 1] = d end end
  local vx0, vy0, vx1, vy1 = ZOOM.view(p)
  -- A rotated 300 px patch reaches at most 594 px, plus 200 px of camera travel.
  if JUNGLE.patchGrid then
    local patches={}
    local area={vx0-800,vy0-800,vx1+800,vy1+800}
    for _,o in ipairs(JUNGLE.jquery({JUNGLE.patchGrid},{area},{})) do
      local pad=200+213*o.scale
      if o.x>=vx0-pad and o.x<=vx1+pad and o.y>=vy0-pad and o.y<=vy1+pad then
        patches[#patches+1]=o
      end
    end
    p.bgPatch=patches
  end
  local near = JUNGLE.jquery({ JUNGLE.ggrid }, { { vx0 - 700, vy0 - 700, vx1 + 700, vy1 + 700 } }, {})
  for _, o in ipairs(near) do
    if o.shadow and not o.dead then keep[#keep + 1] = o.shadow end
  end
  local debris = {}
  for _, o in ipairs(near) do
    if o.kind == 'bake' then debris[#debris + 1] = o
    elseif not o.dead then keep[#keep + 1] = o.deco end
  end
  -- the baked wreckage on top of the ferns
  table.sort(debris, function(a, b) return a.n < b.n end)
  for _, o in ipairs(debris) do keep[#keep + 1] = o.deco end
  p.deco = keep
end

-- Roofs share the canopy pass but retain their own footprint, full
-- opacity and structure scale instead of the foliage adjustments.
function JUNGLE.addRoof(site,img,scale,radius)
  local roof={x=site.x,y=site.y,img=img,s=scale,drawScale=scale,rot=site.rot,
    ox=img:getWidth()/2,oy=img:getHeight()/2,vis=radius,fadeRadius=radius,
    opacity=1,fade=1,kind='hut',reconStruct=true}
  site.canopy=roof
  JUNGLE.jinsert(JUNGLE.vgrid,JUNGLE.VCELL,roof,0)
  JUNGLE.lastWin=nil
end

-- Test the thatch in sprite coordinates, including the narrower porch.
function JUNGLE.overHut(o,x,y)
  local dx,dy=x-o.x,y-o.y
  local c,s=math.cos(o.rot),math.sin(o.rot)
  local u,v=math.abs(dx*c+dy*s)/o.drawScale,(dy*c-dx*s)/o.drawScale
  return (u<=180 and math.abs(v)<=126) or (o.awning and u<=80 and v>126 and v<=157)
end

-- canopy, in world space, after everything else in the world
JUNGLE.CANOPY_TINT = 1
function JUNGLE.draw(p, carried)
  if not JUNGLE.active then return end
  local g = love.graphics
  local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
  local vx0, vy0, vx1, vy1 = ZOOM.view(p)
  local list = {}
  for _, o in ipairs(JUNGLE.jquery({ JUNGLE.vgrid }, { { vx0 - 220, vy0 - 220, vx1 + 220, vy1 + 220 } }, {})) do
    if not o.dead then list[#list + 1] = o end
  end
  table.sort(list, function(a, b) return a.y < b.y end)
  local troops = {}
  for _, s in ipairs(p.deployedTroops or {}) do
    if num(s.dead, 0) == 0 and type(s.x) == 'number' and not (carried and carried[s]) then troops[#troops + 1] = s end
  end
  local mx,my
  if ZOOM.rawMouse and not R.mapOpen and not (session and session.portraitDrag) then
    local x,y=ZOOM.rawMouse()
    if not ZOOM.overHud(x,y) then
      mx,my=ZOOM.toVanilla(x,y)
      mx,my=mx+sx,my+sy
    end
  end
  local step = math.min(1, (love.timer.getDelta() or 0.016) * 6)
  for _, o in ipairs(list) do
    local target = o.opacity
    local reach = o.fadeRadius * JUNGLE.FADE
    for _, s in ipairs(troops) do
      if (s.x - o.x) ^ 2 + (s.y - o.y) ^ 2 < reach * reach then target = 0.35 break end
    end
    if mx and o.villageRoof and JUNGLE.overHut(o,mx,my) then target=25/255 end
    o.fade = o.fade + (target - o.fade) * step
  end
  g.push('all')
  for _, o in ipairs(list) do
    g.setColor(0, 0, 0, 0.12 * o.fade)
    g.draw(o.img, o.x + 15, o.y + 15, o.rot, o.drawScale, o.drawScale, o.ox, o.oy)
  end
  for _, o in ipairs(list) do
    g.setColor(JUNGLE.CANOPY_TINT, JUNGLE.CANOPY_TINT, JUNGLE.CANOPY_TINT, o.fade)
    g.draw(o.img, o.x, o.y, o.rot, o.drawScale, o.drawScale, o.ox, o.oy)
  end
  g.pop()
end

-- F9 (vanilla tactical view): line-of-sight circles, white like vanilla's
function JUNGLE.drawDebug(p)
  if not JUNGLE.active or rawget(_G, 'showLOS') ~= 1 then return end
  pcall(squad.VC.drawCones, p)
  local g = love.graphics
  local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
  g.push('all')
  g.setColor(1, 1, 1, 1)
  g.setLineWidth(1)
  local vx0, vy0, vx1, vy1 = ZOOM.view(p)
  for _, o in ipairs(JUNGLE.jquery({ JUNGLE.vgrid, JUNGLE.ggrid }, { { vx0 - 150, vy0 - 150, vx1 + 150, vy1 + 150 } }, {})) do
    if o.r and not o.dead then g.circle('line', o.x, o.y, o.r) end
  end
  g.pop()
end

