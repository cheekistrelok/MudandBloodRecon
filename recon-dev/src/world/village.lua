--@export (none)
-- ---------------------------------------------------------------------------
-- Village (1 map in 5): a clearing of hootches round a well, with the
-- village's things (hay, baskets, pots, a cart, log piles, a chicken pen)
-- and 4-5 villagers in three outfits who wander about it and never leave it. Laid out like the village
-- mock-up: six thatched roofs, construction timbers, a stone path (3556), log piles (2817, 2804), a mat (3110), a
-- bamboo gate (2975); Steam well, hay, baskets, pots, cart, fences,
-- chickens, mud and dirt.
-- It is one of the map's structures (squad.STRUCT, kind 'village'): it
-- starts unspotted and everything in it shows once a Ranger sees it.
-- Hootch roofs are drawn over the soldiers like the jungle canopy (see-
-- through near your men), block line of sight, give a little cover and can
-- be blown down. Click a villager with a Ranger next to him to ask him
-- about the VC: 25 % + 15 % a level of Viet. A villager talks once: some
-- intel, where a structure is, where a group of VC is, or (flash) the booby
-- traps round the village (spotted).
-- ---------------------------------------------------------------------------
local VIL = { R = 470, SCALE = .5, list = {} }
squad.VILLAGE = VIL

local function rnd(a, b) return love.math.random(a, b) end
local function frand(a, b) return a + love.math.random() * (b - a) end
local function img(name) local i = rawget(_G, name) return type(i) == 'userdata' and i or nil end

-- ---- layout (when the structures are planned) ----------------------------------
-- parts: { img, x, y, size, rot, roof, cover = {r, v}, los, hp, dead }
function VIL.layout(o)
  local cx, cy = o.x, o.y
  local parts, taken = {}, {}
  local function free(x, y, r)
    for _, t in ipairs(taken) do
      if (x - t[1]) ^ 2 + (y - t[2]) ^ 2 < (r + t[3]) ^ 2 then return false end
    end
    return true
  end
  local function part(t)
    parts[#parts + 1] = t
    if t.r then taken[#taken + 1] = { t.x, t.y, t.r } end
    return t
  end
  local function spot(r, d0, d1)
    for _ = 1, 30 do
      local a, d = love.math.random() * math.pi * 2, frand(d0, d1)
      local x, y = cx + math.cos(a) * d, cy + math.sin(a) * d
      if free(x, y, r) then return x, y, a end
    end
  end
  -- ground first: mud and dirt
  for _ = 1, 5 do
    part({ img = 'mudSpot' .. rnd(1, 3), x = cx + rnd(-170, 170), y = cy + rnd(-170, 170), size = frand(22, 32),
      rot = love.math.random() * math.pi * 2 })
  end
  for _ = 1, 45 do
    local a, d = love.math.random() * math.pi * 2, frand(0, 360)
    part({ img = 'dirt' .. rnd(1, 3), x = cx + math.cos(a) * d, y = cy + math.sin(a) * d, size = 20,
      rot = love.math.random() * math.pi * 2 })
  end
  -- the well, with the stone path to it
  local wa = love.math.random() * math.pi * 2
  local wx, wy = cx + rnd(-50, 50), cy + rnd(-50, 50)
  part({ img = 'reconVil_path', x = wx + math.cos(wa) * 85, y = wy + math.sin(wa) * 85, size = 10,
    rot = wa + math.pi / 2, r = 45 })
  part({ img = 'well', x = wx, y = wy, size = 5.5, rot = 0, r = 75, cover = { 40, 40 }, hp = 60,
    dead = 'wellDestroyed' })
  -- the hootches, round the well, doors in
  local n = rnd(3, 5)
  local a0 = love.math.random() * math.pi * 2
  -- Use the existing layout seed to vary roofs without changing prop or troop rolls.
  local styles={1,2,5,3,4,6}
  local first=math.floor(a0*#styles/(2*math.pi))
  local function building(t,i)
    local variant=styles[1+(first+i-1)%#styles]
    t.img='reconVil_hut'..variant
    t.roof=true
    t.awning=variant%2==0
    part({img='smallHouse_floor',x=t.x,y=t.y,size=t.size,rot=t.rot})
    return part(t)
  end
  for i = 1, n do
    local a = a0 + (i - 1) * math.pi * 2 / n + frand(-0.25, 0.25)
    local d = frand(235, 300)
    local x, y = cx + math.cos(a) * d, cy + math.sin(a) * d
    building({ x = x, y = y, size = 5, rot = a + math.pi / 2 + frand(-0.2, 0.2), r = 95,
      cover = { 80, 20 }, los = 55, hp = 40, dead = 'reconVil_roof_dead', name = 'hootch' }, i)
  end
  -- a hootch going up, a cellar roof
  if rnd(1, 2) == 1 then
    local x, y, a = spot(80, 230, 330)
    if x then
      part({img='smallHouse_floor',x=x,y=y,size=4.4,rot=a})
      part({img='reconVil_hut7',x=x,y=y,size=4.4,rot=a,r=80,cover={60,25}})
    end
  end
  if rnd(1, 2) == 1 then
    local x, y, a = spot(70, 300, 380)
    if x then building({ x = x, y = y, size = 3.6, rot = a, r = 70, cover = { 55, 45 } }, n+1) end
  end
  -- a chicken pen
  do
    local x, y = spot(75, 330, 400)
    if x then
      taken[#taken + 1] = { x, y, 75 }
      part({ img = 'fence2', x = x - 50, y = y, size = 10, rot = 0 })
      part({ img = 'fence2', x = x + 50, y = y, size = 10, rot = 0 })
      part({ img = 'fence2', x = x, y = y - 50, size = 10, rot = math.pi / 2 })
      part({ img = 'reconVil_gate', x = x, y = y + 50, size = 5, rot = 0 })
      for _ = 1, rnd(2, 4) do
        part({ img = 'chicken_idle', x = x + rnd(-32, 32), y = y + rnd(-32, 32), size = 8,
          rot = love.math.random() * math.pi * 2 })
      end
    end
  end
  -- the village's things
  local things = {
    { 'hayStack', 10, 50, { 30, 20 } }, { 'hayStack', 10, 50 }, { 'hayBale', 10, 25 }, { 'hayBale', 10, 25 },
    { 'reconVil_basket', 6, 20 }, { 'reconVil_basket2', 5, 22 }, { 'pot', 8, 16 }, { 'potatoPot1_post', 8, 16 },
    { 'cart', 10, 50, { 35, 25 } }, { 'reconVil_logs1', 6, 85, { 50, 30 } }, { 'reconVil_logs2', 7, 50, { 35, 30 } },
    { 'reconVil_mat', 10, 30 },
  }
  for _, t in ipairs(things) do
    if rnd(1, 100) <= 80 then
      local x, y = spot(t[3], 110, 370)
      if x then
        part({ img = t[1], x = x, y = y, size = t[2], rot = love.math.random() * math.pi * 2, r = t[3], cover = t[4] })
      end
    end
  end
  -- Huts screen troops behind them. Occupants retain the separate cover bonus.
  for _, p in ipairs(parts) do
    if p.los then
      p.blocker = { x = p.x, y = p.y, r = p.los, r2 = p.los * p.los, kind = 'hut' }
      JUNGLE.jinsert(JUNGLE.grid, JUNGLE.CELL, p.blocker, p.los)
    end
  end
  o.parts = parts
end

-- ---- in the field ------------------------------------------------------------
local outfits={'reconCiv1_', 'reconCiv2_', 'reconCiv3_'}
local stride={'idle','walk1','idle','walk2'}
function VIL.frame(m)
  local pose='idle'
  if m.dead then pose='dead'
  elseif m.talk then pose='talk'
  elseif m.tx and m.wait<=0 then pose=stride[1+math.floor(m.bob*6)%4] end
  return m.outfit..pose
end

function VIL.spawn(p, s)
  local v = { s = s, people = {}, parts = s.planned.parts }
  s.village = v
  VIL.list[#VIL.list + 1] = v
  for _, pt in ipairs(v.parts) do
    pt.destroyed, pt.hpLeft = nil, pt.hp
    if pt.blocker then pt.blocker.dead = nil end
    if pt.cover then
      pt.gt = { name = 'dirt', incline = 0, offSet = 0, noisy = 'yes', noiseRange = 300, slowy = 'no', parts = 'no',
        smoke = 'no', water = 'no', midpoint = 0, x = pt.x, y = pt.y, radius = pt.cover[1], width = 0, length = 0,
        cover = pt.cover[2], reconStruct = true }
      p.groundType[#p.groundType + 1] = pt.gt
    end
  end
  for i = 1, rnd(4, 5) do
    local a, d = love.math.random() * math.pi * 2, frand(0, 250)
    v.people[i] = { x = s.x + math.cos(a) * d, y = s.y + math.sin(a) * d, rot = love.math.random() * math.pi * 2,
      outfit = outfits[rnd(1, #outfits)], wait = frand(0, 5), speed = frand(20, 32), bob = love.math.random() * 6 }
  end
end

local function partImage(pt)
  local name = pt.destroyed and pt.dead or pt.img
  local i = img(name)
  if i and (name:match('^reconVil') or name:match('^reconVillager')) then pcall(function() i:setFilter('linear', 'linear') end) end
  return i, name
end

local function showPart(p, pt)
  if pt.roof and not pt.destroyed then
    local i = partImage(pt)
    if not i then return end
    JUNGLE.addRoof(pt, i, pt.size/10, pt.r)
    pt.canopy.villageRoof=true
    pt.canopy.awning=pt.awning
  else
    local _, name = partImage(pt)
    pt.deco = { name = name, x = pt.x, y = pt.y, size = pt.destroyed and pt.roof and 12 or pt.size, rotation = pt.rot, imunity = 1, reconStruct = true }
    p.deco[#p.deco + 1] = pt.deco
  end
end

-- the structure has been spotted: the whole village shows
function VIL.show(p, s)
  local v = s.village
  if not v or v.shown then return end
  v.shown = true
  for _, pt in ipairs(v.parts) do showPart(p, pt) end
end

-- drop the last session's canopy roofs
function VIL.reset()
  for _, v in ipairs(VIL.list) do
    for _, pt in ipairs(v.parts or {}) do
      if pt.canopy then pt.canopy.dead = true pt.canopy = nil end
      pt.deco = nil
    end
  end
  VIL.list = {}
end

-- blasts: roofs and the well can be blown down, villagers killed
function VIL.blast(p, x, y, reach, dmg, blastR)
  for _, v in ipairs(VIL.list) do
    if (v.s.x - x) ^ 2 + (v.s.y - y) ^ 2 < (VIL.R + reach + 100) ^ 2 then
      for _, pt in ipairs(v.parts) do
        if pt.hpLeft and not pt.destroyed then
          local d = reach + pt.r * 0.6
          if (pt.x - x) ^ 2 + (pt.y - y) ^ 2 < d * d then
            pt.hpLeft = pt.hpLeft - dmg
            if pt.hpLeft <= 0 then
              pt.destroyed = true
              if pt.blocker then pt.blocker.dead = true end
              if pt.gt then pt.gt.cover = math.floor(pt.gt.cover / 2) end
              if v.shown then
                if pt.canopy then pt.canopy.dead = true pt.canopy = nil JUNGLE.lastWin = nil showPart(p, pt)
                elseif pt.deco then pt.deco.name = select(2, partImage(pt)) end
              end
            end
          end
        end
      end
      local kill = math.max(blastR, 30) + 10
      for _, m in ipairs(v.people) do
        if not m.dead and (m.x - x) ^ 2 + (m.y - y) ^ 2 < kill * kill then m.dead = true end
      end
    end
  end
end

function VIL.update(p, dt)
  for _, v in ipairs(VIL.list) do
    local s = v.s
    for _, m in ipairs(v.people) do
      if not m.dead then
        m.bob = m.bob + dt
        if m.talk then
          m.talk = m.talk - dt
          if m.talk <= 0 then m.talk = nil end
        elseif m.wait > 0 then
          m.wait = m.wait - dt
          if m.wait <= 0 then
            local a, d = love.math.random() * math.pi * 2, frand(0, 330)
            m.tx, m.ty = s.x + math.cos(a) * d, s.y + math.sin(a) * d
          end
        elseif m.tx then
          local dx, dy = m.tx - m.x, m.ty - m.y
          local d = math.sqrt(dx * dx + dy * dy)
          if d < 4 then
            m.tx, m.wait = nil, frand(2, 8)
          else
            local step = math.min(d, m.speed * dt)
            m.x, m.y = m.x + dx / d * step, m.y + dy / d * step
            local want = math.atan2(dy, dx)
            local diff = (want - m.rot + math.pi) % (math.pi * 2) - math.pi
            m.rot = m.rot + diff * math.min(1, dt * 6)
          end
        else
          m.wait = frand(1, 4)
        end
      end
    end
  end
end

-- in world space, under the canopy (so the roofs cover them)
function VIL.draw()
  local g = love.graphics
  for _, v in ipairs(VIL.list) do
    if v.shown then
      for _, m in ipairs(v.people) do
        local i = img(VIL.frame(m))
        if i then
          pcall(function() i:setFilter('linear', 'linear') end)
          local k = VIL.SCALE
          g.setColor(0, 0, 0, 0.22)
          if not m.dead then g.ellipse('fill', m.x + 2, m.y + 3, 14, 10) end
          g.setColor(1, 1, 1, 1)
          g.draw(i, m.x, m.y, m.rot - math.pi/2, k, k, i:getWidth() / 2, i:getHeight() / 2)
        end
      end
    end
  end
  g.setColor(1, 1, 1, 1)
end

-- ---- talking to them ---------------------------------------------------------
local DIRS = { 'east', 'southeast', 'south', 'southwest', 'west', 'northwest', 'north', 'northeast' }
local function direction(dx, dy)
  local a = math.atan2(dy, dx)
  return DIRS[(math.floor((a + math.pi / 8) / (math.pi / 4)) % 8) + 1]
end
local function viet(a) return clamp(num(a.reconSkills and a.reconSkills.Viet, 0), 0, 5) end

VIL.FAIL = {
  '%s asks about the VC. The villager shakes his head: "Khong biet." (I don\'t know.)',
  'The villager looks at the ground and says nothing to %s.',
  'The villager smiles, nods, and tells %s nothing at all.',
  '%s cannot make himself understood. The villager walks away.',
  'The villager glances at the tree line and will not answer %s.',
}
VIL.INTEL = {
  '%s talks with the villager: names, a few dates, who comes at night. (+%d intel)',
  'The villager tells %s which families feed the VC and when they collect. (+%d intel)',
  'The villager tells %s where the tax collectors stay. (+%d intel)',
}
VIL.STRUCT = {
  'The villager points out a way for %s: "Over there." A %s to the %s, grid %s.',
  'The villager draws in the dirt for %s: a %s to the %s, grid %s.',
  'The villager tells %s about a %s to the %s, in grid %s.',
}
VIL.TRAPS = {
  'The villager walks %s round the paths and points out %d booby trap%s.',
  'The villager warns %s: %d trap%s on the trails round the village. He shows where.',
}
VIL.ENEMY = {
  'The villager whispers to %s: about %d men with rifles, to the %s, grid %s.',
  'The villager tells %s that %d VC went %s this morning. Grid %s.',
}

local function tell(text)
  toast(text)
  messageTimer = 9
  RADIO.say('Village: ' .. text)
end

local function answer(p, v, m, a)
  local name = tostring(a.name or 'The Ranger')
  if love.math.random(1, 100) > 25 + 15 * viet(a) then
    tell(string.format(RADIO.pick(VIL.FAIL), name))
    return
  end
  local roll = love.math.random(1, 100)
  if roll > 75 then
    -- the booby traps round the village (flash: within 1000 px, here 1600)
    local n = 0
    for _, tr in ipairs(R.traps or {}) do
      if not tr.spotted and (tr.x - v.s.x) ^ 2 + (tr.y - v.s.y) ^ 2 < 1600 * 1600 then
        squad.SPOT.reveal(tr, a)
        n = n + 1
      end
    end
    if n > 0 then
      tell(string.format(RADIO.pick(VIL.TRAPS), name, n, n == 1 and '' or 's'))
      return
    end
  elseif roll > 25 and roll <= 50 then
    -- the nearest structure the team has not seen
    local best, bd
    for _, s in ipairs(squad.STRUCT.live) do
      if s ~= v.s and not s.spotted then
        local d = (s.x - v.s.x) ^ 2 + (s.y - v.s.y) ^ 2
        if not bd or d < bd then best, bd = s, d end
      end
    end
    if best then
      local dir, grid = direction(best.x - v.s.x, best.y - v.s.y), sectorName(best.x, best.y)
      tell(string.format(RADIO.pick(VIL.STRUCT), name, best.def.name, dir, grid))
      return
    end
  elseif roll > 50 then
    -- the nearest VC, and how many are with him
    local best, bd
    for _, t in ipairs(p.deployedTroops or {}) do
      if squad.VC.isUnit(t) and num(t.dead, 0) == 0 and num(t.health, 1) > 0 and type(t.x) == 'number' then
        local d = (t.x - v.s.x) ^ 2 + (t.y - v.s.y) ^ 2
        if not bd or d < bd then best, bd = t, d end
      end
    end
    if best then
      local count = 0
      for _, t in ipairs(p.deployedTroops or {}) do
        if squad.VC.isUnit(t) and num(t.dead, 0) == 0 and num(t.health, 1) > 0 and type(t.x) == 'number'
          and (t.x - best.x) ^ 2 + (t.y - best.y) ^ 2 < 600 * 600 then count = count + 1 end
      end
      local dir, grid = direction(best.x - v.s.x, best.y - v.s.y), sectorName(best.x, best.y)
      tell(string.format(RADIO.pick(VIL.ENEMY), name, count, dir, grid))
      return
    end
  end
  local n = love.math.random(2, 4)
  squad.SPOT.award(a, 'intelRecovered', n)
  tell(string.format(RADIO.pick(VIL.INTEL), name, n))
end

function VIL.at(x, y)
  local best, bd
  for _, v in ipairs(VIL.list) do
    if v.shown then
      for _, m in ipairs(v.people) do
        if not m.dead then
          local d = (m.x - x) ^ 2 + (m.y - y) ^ 2
          if d < 22 * 22 and (not bd or d < bd) then best, bd = { v, m }, d end
        end
      end
    end
  end
  if best then return best[1], best[2] end
end

-- a click on a villager: the selected Ranger next to him (else the nearest
-- one within reach) asks him. Nobody close: an ordinary move order.
function VIL.click(p, mx, my)
  if #VIL.list == 0 then return false end
  local x, y = squad.VC.mouseWorld(p, mx, my)
  local v, m = VIL.at(x, y)
  if not m then return false end
  local asker, ad
  for _, a in ipairs(squad.VC.alive(p)) do
    if a.reconSkills and squad.MED.able(a) then
      local d = (a.x - m.x) ^ 2 + (a.y - m.y) ^ 2
      if d < 130 * 130 then
        local score = d - (a.selected and 1e6 or 0)
        if not ad or score < ad then asker, ad = a, score end
      end
    end
  end
  if not asker then
    toast('Move a Ranger next to the villager to talk to him.')
    return false
  end
  m.rot = math.atan2(asker.y - m.y, asker.x - m.x)
  m.talk, m.tx, m.wait = 3, nil, 3
  if m.asked then
    tell('The villager has told ' .. tostring(asker.name or 'you') .. ' all he will.')
    return true
  end
  m.asked = true
  answer(p, v, m, asker)
  return true
end

function VIL.hud(g, p, mx, my)
  local x, y = squad.VC.mouseWorld(p, mx, my)
  local _, m = VIL.at(x, y)
  if not m then return false end
  local text = m.asked and 'Villager (asked)' or 'Villager. Click with a Ranger next to him to ask about the VC.'
  g.setFont(font(13))
  outlinedText(g, text, clamp(mx + 16, 4, 942), clamp(my - 8, 4, 653), 330, 'left', 0.98, 0.88, 0.57, 1)
  return true
end
