--@export (none)
-- Overt / covert, as in the old Recon flash game: the squad is overt while
-- the enemy is alerted (_root.tension: 100 s after an unsuppressed shot, a
-- blast, a Huey on the ground, a flare trap, a VC spotting one of you or
-- firing), covert the rest of the time. Each time you go overt the enemy
-- grows more watchful: a calm VC sees 50 px (x 1.6) farther, up to the
-- alert range (the flash game: 200 + 50 per time overt). Movement is not
-- affected.
-- ---------------------------------------------------------------------------
squad.STEALTH = { W = 120 }
function squad.STEALTH.covert() return num(R.tension, 0) <= 0 end
function squad.STEALTH.update()
  local overt = not squad.STEALTH.covert()
  if overt and not R.wasOvert then R.totalOvert = num(R.totalOvert, 0) + 1 end
  R.wasOvert = overt
end
function squad.STEALTH.draw(g, x, y)
  local w, h = squad.STEALTH.W, squad.ROE.H
  squad.ROE.panel(g, x, y, w, h, false)
  g.setFont(font(11))
  outlinedText(g, 'STATUS', x + 6, y + 2, w - 12, 'left', 0.75, 0.72, 0.62, 1)
  g.setFont(inkFont(20))
  if squad.STEALTH.covert() then
    outlinedText(g, 'COVERT', x, y + 14, w, 'center', 0.45, 0.80, 0.30, 1)
  else
    outlinedText(g, 'OVERT', x, y + 13, w, 'center', 0.92, 0.25, 0.18, 1)
    local f = clamp(num(R.tension, 0) / squad.QRF.TENSION, 0, 1)
    g.setColor(0.92, 0.25, 0.18, 0.9)
    g.rectangle('fill', x + 6, y + h - 5, (w - 12) * f, 2)
  end
end

-- A VC sees in a cone in front of him (110 degrees; anything within 60 px
-- he notices anyway). The game turns a soldier with rotation = facing - 90.
squad.VC.CONE = math.rad(55)
function squad.VC.facing(s) return num(s.rotation, 0) + math.pi / 2 end
function squad.VC.inCone(s, tx, ty)
  local dx, dy = tx - s.x, ty - s.y
  if dx * dx + dy * dy < 60 * 60 then return true end
  local d = (math.atan2(dy, dx) - squad.VC.facing(s) + math.pi) % (2 * math.pi) - math.pi
  return math.abs(d) <= squad.VC.CONE
end

-- the sight range the AI uses (shorter at night)
function squad.VC.sightRange(p,s)
  local night = CLOCK.dark() >= 0.5
  if s and s.reconUnit=='sniper' then return 1000*squad.VC.K*(night and .5 or 1) end
  local calm = math.min(400, 300 + 50 * num(R.totalOvert, 0))
  return ((num(p.tension, 0) > 0 or num(R.tension, 0) > 0) and 400 or calm) * squad.VC.K * (night and 0.5 or 1)
end

-- F9 (tactical view): the cones of the VC you can see
function squad.VC.drawCones(p)
  local g = love.graphics
  for _, s in ipairs(p.deployedTroops or {}) do
    if squad.VC.isUnit(s) and num(s.dead, 0) == 0 and type(s.x) == 'number'
      and (num(s.flagged, 0) > 0 or rawget(_G, 'showEnemy') == 1) then
      local r = squad.VC.sightRange(p,s)
      local f = squad.VC.facing(s)
      g.setColor(0.9, 0.15, 0.1, 0.12)
      g.arc('fill', 'pie', s.x, s.y, r, f - squad.VC.CONE, f + squad.VC.CONE, 24)
      g.setColor(0.9, 0.15, 0.1, 0.55)
      g.arc('line', 'pie', s.x, s.y, r, f - squad.VC.CONE, f + squad.VC.CONE, 24)
    end
  end
end

-- line of sight through the jungle (and the game's own buildings and smoke)
function squad.VC.sees(x1, y1, x2, y2)
  if JUNGLE.blocks(x1, y1, x2, y2) then return false end
  local los = rawget(_G, 'los')
  if type(los) == 'function' then
    local ok, v = pcall(los, x1, x2, y1, y2)
    if ok and v == false then return false end
  end
  return true
end

function squad.VC.alive(p)
  local list = {}
  for _, a in ipairs(p.deployedTroops or {}) do
    if a.faction == 'allied' and num(a.playerControlled, 0) == 1 and num(a.dead, 0) == 0
      and num(a.health, 0) > 0 and not a.reconAboard and type(a.x) == 'number' then list[#list + 1] = a end
  end
  return list
end

