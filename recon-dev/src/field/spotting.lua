--@export (none)
-- Mission-local visibility. Register world objects once, before the first frame.
-- Keep callbacks off serialized objects. An enemy flag can expire, credit cannot.
local Spot = {}
squad.SPOT = Spot

function Spot.reset()
  Spot.entries, Spot.order, Spot.jobs, Spot.byObject = {}, {}, {}, {}
  Spot.totals = { spots = 0, positions = 0, tracks = 0, searches = 0, intelRecovered = 0 }
end
Spot.reset()

function Spot.register(o, opts)
  if Spot.entries[o] then return o end
  opts = opts or {}
  local kind = opts.kind or o.kind
  local stat = opts.stat or ((kind == 'track' or kind == 'tracks') and 'tracks' or 'positions')
  Spot.entries[o] = { opts = opts, kind = kind, stat = stat }
  Spot.order[#Spot.order + 1] = o
  o.spotted, o.searched = false, false
  return o
end

function Spot.cancel(o)
  local j = Spot.byObject[o]
  if j then Spot.jobs[j.a], Spot.byObject[o] = nil, nil end
end

function Spot.remove(o)
  Spot.cancel(o)
  Spot.entries[o] = nil
  for i, obj in ipairs(Spot.order) do
    if obj == o then table.remove(Spot.order, i) break end
  end
end

function Spot.visible(o)
  return Spot.entries[o] ~= nil and o.spotted == true
end

local function awardFind(a, key, amount)
  if not Spot.totals[key] then return end
  Spot.totals[key] = Spot.totals[key] + amount
  if not a then return end
  a.reconFinds = a.reconFinds or {}
  a.reconFinds[key] = num(a.reconFinds[key], 0) + amount
end

-- credit from elsewhere (a villager's talk)
function Spot.award(a, key, amount) awardFind(a, key, amount) end

function Spot.reveal(o, a)
  local e = Spot.entries[o]
  if not e or o.spotted then return false end
  o.spotted = true
  if not e.opts.noStats then awardFind(a, e.stat, 1) end
  if e.opts.onReveal then e.opts.onReveal(o, a) end
  return true
end

function Spot.mark(t, a)
  if t.reconSpotted then return end
  t.reconSpotted = true
  Spot.totals.spots = Spot.totals.spots + 1
  if a then a.reconSpots = num(a.reconSpots, 0) + 1 end
end

local function spotLevel(a)
  return clamp(num(a.reconSkills and a.reconSkills.Spot, 0), 0, 5)
end

local function fieldObserver(a)
  return a.reconSkills and alive(a) and not a.reconAboard and not a.reconExtracted
    and not a.reconEvacuated and not (HELI.carried and HELI.carried[a])
    and not a.reconCarriedBy and num(a.health, 0) >= squad.MED.DOWN
end

local function spotDist(a, b)
  return (a.x - b.x)^2 + (a.y - b.y)^2
end

function Spot.range(a, night, e)
  if night and not e and not a.reconMoving and squad.PHOTO.wears(a,'scope') then night=false end
  local base = num(a.detectRange, 1000) * (1 + num(a.detectBonus, 0) / 100)
  if e and e.kind == 'trap' then base = num(a.mineDetectRange, 200)
  elseif e and e.opts.range then base = e.opts.range
  elseif num(R.tension, 0) > 0 then base = base * 5 / 6 end
  return base * (night and not (e and e.opts.fixedNightRange) and 0.5 or 1) + 100 * spotLevel(a)
end

local function spotScan(p, a, allies, night)
  local level, team = spotLevel(a), 0
  for _, b in ipairs(allies) do
    if a ~= b and fieldObserver(b) and spotDist(a, b) < (250 * squad.VC.K)^2 then team = team + 5 end
  end
  if num(a.heatStroke, 0) >= 3 then team = team - 10 end
  local random = love.math.random
  if a.reconScanTimer <= 0 then
    a.reconScanTimer = 1
    local range = Spot.range(a, night)
    local function detects(t, tracked)
      local d = spotDist(a, t)
      return d <= range^2 and (tracked or d <= (200 * squad.VC.K)^2 or random(100) <= 30 + 5 * level + team)
        and (t.reconUnit~='daccong' or random(3)==1)
        and squad.VC.sees(a.x, a.y, t.x, t.y)
    end
    for _, t in ipairs(p.deployedTroops or {}) do
      if squad.VC.isUnit(t) and not t.reconGunner and alive(t) and num(t.flagged, 0) <= 0 and detects(t, false) then
        t.flagged = 15
        Spot.mark(t, a)
      end
    end
    -- Refresh a known contact only on clear sight. A lost contact must be rolled again.
    local function vehicle(v, shilka)
      if not v or v.dead or not detects(v, num(v.seenT,0)>0) then return end
      v.seenT = 15
      if v.gunner and alive(v.gunner) then
        v.gunner.flagged=15
        Spot.mark(v.gunner,a)
      end
      if shilka and not v.spotted then
        v.spotted = true
        R.topNote(tostring(a.name or 'A Ranger') .. ": \"Tracked vehicle! It's the Shilka!\"")
      end
    end
    vehicle(R.qrf and R.qrf.btr)
    vehicle(squad.HVT.zsu, true)
  end
  if a.reconDiscoveryTimer > 0 then return end
  a.reconDiscoveryTimer = (200 - level * 10 - team) / 20
  local rain = WEATHER.kind and WEATHER.kind ~= 'Clear' and 15 or 0
  for i = #Spot.order, 1, -1 do
    local o = Spot.order[i]
    local e = Spot.entries[o]
    if e and not o.spotted then
      local d = spotDist(a, o)
      if d <= Spot.range(a, night, e)^2 and (not e.opts.cone or squad.VC.inCone(a, o.x, o.y))
        and ((not e.opts.rollAlways and d < (150 * squad.VC.K)^2)
        or ((not night or random(100) <= 30) and random(100) <= 30 + 10 * level + team - rain))
        and squad.VC.sees(a.x, a.y, o.x, o.y) then Spot.reveal(o, a) end
    end
  end
end

function Spot.search(o, a)
  if Spot.jobs[a] or Spot.byObject[o] or not Spot.visible(o) or o.searched or not fieldObserver(a) then return false end
  local opts = Spot.entries[o].opts
  if opts.requireSelected and not a.selected then return false end
  if not opts.searchable or spotDist(a, o) > num(opts.radius, 80)^2 then return false end
  if opts.startSound then playSound(opts.startSound) end
  Spot.jobs[a] = { o = o, a = a, x = a.x, y = a.y, elapsed = 0, duration = (120 - 10 * spotLevel(a)) / 20 }
  Spot.byObject[o] = Spot.jobs[a]
  return true
end

function Spot.click(p, mx, my)
  local x, y = squad.VC.mouseWorld(p, mx, my)
  local track = squad.EnemyTracks.at(x, y)
  if track then
    if track.searched then toast(track.report) return true end
    if Spot.byObject[track] then return true end
    local ranger
    for _, a in ipairs(squad.VC.alive(p)) do
      if a.selected and not Spot.jobs[a] and fieldObserver(a) and (not ranger or spotDist(a, track) < spotDist(ranger, track)) then ranger = a end
    end
    if not ranger then toast('Select a free Ranger first.')
    elseif not Spot.search(track, ranger) then toast('Move the selected Ranger closer to study this track.') end
    return true
  end
  for _, o in ipairs(Spot.order) do
    if Spot.visible(o) and not Spot.entries[o].opts.requireSelected and Spot.entries[o].opts.searchable and not o.searched
      and (o.x - x)^2 + (o.y - y)^2 <= num(Spot.entries[o].opts.clickR, 22)^2 then
      if Spot.byObject[o] then return true end
      local best, nearby
      local radius = num(Spot.entries[o].opts.radius, 80)
      for _, a in ipairs(squad.VC.alive(p)) do
        if fieldObserver(a) and spotDist(a, o) <= radius^2 then
          nearby = true
          if not Spot.jobs[a] and (not best or spotDist(a, o) < spotDist(best, o)) then best = a end
        end
      end
      if nearby and not best then toast('Nearby Rangers are already searching.') return true end
      -- nobody close enough: the click is a move order as usual
      if best and Spot.search(o, best) then return true end
    end
  end
end

function Spot.update(p, dt)
  for a, job in pairs(Spot.jobs) do
    local o = job.o
    local opts = Spot.entries[o].opts
    job.elapsed = job.elapsed + dt
    if not fieldObserver(a) or spotDist(a, job) > 4^2 or spotDist(a, o) > num(opts.radius, 80)^2 then
      Spot.cancel(o)
    elseif job.elapsed >= job.duration then
      Spot.cancel(o)
      o.searched = true
      if not opts.noStats then
        awardFind(a, 'searches', 1)
        awardFind(a, 'intelRecovered', math.max(0, math.floor(num(opts.intel, 0))))
      end
      if opts.onSearch then
        local previous = R.note
        opts.onSearch(o, a)
        -- Keep nearby completions readable when two searches finish together.
        if R.note and R.note ~= previous then
          R.note.search = true
          if previous and previous.search and previous.t > 5 and (previous.count or 1) < 4 then
            R.note.text = previous.text .. '\n' .. R.note.text
            R.note.count = (previous.count or 1) + 1
          end
        end
      end
    end
  end
  local allies = squad.VC.alive(p)
  for _, a in ipairs(allies) do
    if fieldObserver(a) then
      a.reconScanTimer = (a.reconScanTimer or love.math.random()) - dt
      a.reconDiscoveryTimer = (a.reconDiscoveryTimer or (a.reconScanTimer + dt)) - dt
      if a.reconScanTimer <= 0 or a.reconDiscoveryTimer <= 0 then
        spotScan(p, a, allies, CLOCK.dark() >= 0.5)
      end
    end
  end
end

function Spot.drawWorld()
  local g = love.graphics
  for _, o in ipairs(Spot.order) do
    local opts = Spot.entries[o].opts
    if Spot.visible(o) and opts.draw then opts.draw(o, g) end
  end
  for _, j in pairs(Spot.jobs) do
    g.setColor(1, 0.9, 0.5, 1)
    g.rectangle('fill', j.o.x - 20, j.o.y - 24, 40 * j.elapsed / j.duration, 4)
  end
end

function Spot.drawMap(g, insideGrid, mapCoords)
  for _, o in ipairs(Spot.order) do
    local opts = Spot.entries[o].opts
    if Spot.visible(o) and opts.map and insideGrid(o.x, o.y) then
      local x, y = mapCoords(o.x, o.y)
      opts.map(o, g, x, y)
    end
  end
end
