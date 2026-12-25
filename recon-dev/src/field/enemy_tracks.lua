--@export (none)
-- Ordinary Flash vcTrack objects. Keep the snapshot independent of the
-- source actor and of the team's own concealable R.tracks.
local Tracks = { limit = 50, time = 0 }
squad.EnemyTracks = Tracks

function Tracks.reset()
  for _, o in ipairs(R.enemyTracks or {}) do squad.SPOT.remove(o) end
  R.enemyTracks, Tracks.time = {}, 0
end
Tracks.reset()

local function foundTrack(o)
  o.revealedAt = Tracks.time
  playSound('reconTrackFound')
end

local function drawTrack(o, g)
  local frame = math.min(40, 2 + math.floor((Tracks.time - o.revealedAt) * 20))
  local img = rawget(_G, 'reconEnemyTrack' .. frame) or rawget(_G, 'reconEnemyTrack40')
  g.setColor(1, 1, 1, o.searched and 0.62 or 1)
  if img then
    local k = squad.VC.K
    g.draw(img, o.x, o.y, o.rot, k, k, img:getWidth()/2, img:getHeight()/2)
  else
    g.setColor(0.85, 0.69, 0.27, o.searched and 0.45 or 0.9)
    g.ellipse('line', o.x, o.y, 7, 4)
  end
  g.setColor(1, 1, 1, 1)
end

local function trackReport(o)
  local age = math.max(0, math.floor(Tracks.time - o.created))
  local text = o.unitKnown and ('Tracks left by ' .. o.unit .. '.') or 'Unidentified enemy tracks.'
  local when = o.ageKnown and string.format('%dm %02ds old.', math.floor(age/60), age%60) or 'Age unknown.'
  local size = o.sizeKnown and ('Group size ' .. o.count .. '.') or 'At least one. Possibly more.'
  o.report = text .. ' ' .. when .. ' ' .. size
end

function Tracks.identify(o,a)
  if not o.spotted and not squad.SPOT.reveal(o,a) then return end
  squad.SPOT.cancel(o)
  o.searched,o.unitKnown,o.ageKnown,o.sizeKnown=true,true,true,true
  trackReport(o)
end

local function studyTrack(o, a)
  local chance = 30 + 5 * clamp(num(a.reconSkills.Viet, 0), 0, 5)
  local rand = love.math.random
  o.unitKnown = rand(100) <= chance
  o.ageKnown = rand(100) <= chance
  o.sizeKnown = rand(100) <= chance
  trackReport(o)
  toast(o.report)
end

function Tracks.add(p, s)
  local list = R.enemyTracks
  if #list >= Tracks.limit then
    local first = 1
    while list[first] and squad.SPOT.byObject[list[first]] do first = first + 1 end
    if not list[first] then return end
    squad.SPOT.remove(table.remove(list, first))
  end
  local count = 1
  for _, other in ipairs(p.deployedTroops) do
    if other ~= s and squad.VC.isUnit(other) and alive(other)
      and (other.x-s.x)^2 + (other.y-s.y)^2 < (400*squad.VC.K)^2 then count = count+1 end
  end
  local o = { kind='track', x=s.x, y=s.y, rot=num(s.rotation, 0), created=Tracks.time,
    unit=s.trackName or 'a Local Force VC', count=count }
  list[#list+1] = squad.SPOT.register(o, {
    range=300*squad.VC.K, fixedNightRange=true, cone=true, rollAlways=true,
    searchable=true, requireSelected=true, radius=50*squad.VC.K, noStats=true,
    draw=drawTrack, onReveal=foundTrack, onSearch=studyTrack, startSound='reconTrackingAction'
  })
  return o
end

-- The original local force has experience 10. Run its movement timer
-- in simulated seconds independently of the staggered AI update rate.
function Tracks.update(p, dt)
  Tracks.time = Tracks.time + dt
  local rand = love.math.random
  for _, s in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(s) and alive(s) and s.vc then
      local v = s.vc
      if v.lastTrackX and (s.x ~= v.lastTrackX or s.y ~= v.lastTrackY) then
        v.trackDelay = (v.trackDelay or 3) - dt - num(v.trackIdle, 0)
        v.trackIdle = 0
        if v.trackDelay <= 0 then
          v.trackDelay = rand(1,100)/20
          if rand(0,49) > num(s.reconTrackExperience, 10) and rand(0,99) >= 90 then
            Tracks.add(p, s)
          end
        end
      else
        v.trackIdle = num(v.trackIdle, 0) + dt
        if v.trackIdle > 0.25 then v.trackDelay, v.trackIdle = 3, 0 end
      end
      v.lastTrackX, v.lastTrackY = s.x, s.y
    end
  end
end

function Tracks.at(x, y)
  local best, dist = nil, 16^2
  for i = #R.enemyTracks, 1, -1 do
    local o = R.enemyTracks[i]
    if squad.SPOT.visible(o) then
      local d = (o.x-x)^2 + (o.y-y)^2
      if d < dist then best, dist = o, d end
    end
  end
  return best
end

function Tracks.hud(g, p)
  if #R.enemyTracks == 0 or R.mapOpen or RADIO.open then return false end
  local mx, my = love.mouse.getPosition()
  if ZOOM.overHud(mx, my) then return false end
  local o = Tracks.at(squad.VC.mouseWorld(p, mx, my))
  if not o then return false end
  local hint = o.report or 'Enemy track. Select a nearby Ranger and click to study.'
  g.setFont(font(13))
  outlinedText(g, hint, clamp(mx+16, 4, 942), clamp(my-8, 4, 653), 330, 'left', 0.98, 0.88, 0.57, 1)
  return true
end
