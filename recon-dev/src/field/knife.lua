--@export (none)
-- ---------------------------------------------------------------------------
-- The combat knife (the old Recon flash game's takedown): while the squad
-- is covert, a selected soldier with a knife within 40 px behind a VC who
-- has not spotted anyone (more than 100 degrees off where he looks) kills
-- him silently with a right-click anywhere. The kill is his. While covert,
-- soldiers with a knife don't start hand-to-hand fights on their own; while
-- overt, a knife doubles his close combat damage.
-- ---------------------------------------------------------------------------
squad.KNIFE = { REACH = 40, BEHIND = math.rad(100) }
function squad.KNIFE.victimFor(p, a)
  local best, bd = nil, squad.KNIFE.REACH ^ 2
  for _, t in ipairs(p.deployedTroops or {}) do
    if t.vc and squad.VC.isUnit(t) and num(t.dead, 0) == 0 and num(t.health, 0) > 0 and type(t.x) == 'number'
      and t.vc.mode ~= 'fight' then
      local d = (t.x - a.x) ^ 2 + (t.y - a.y) ^ 2
      local off = math.abs(HELI.angleDiff(math.atan2(a.y - t.y, a.x - t.x), squad.VC.facing(t)))
      if d < bd and off > squad.KNIFE.BEHIND then best, bd = t, d end
    end
  end
  return best
end

-- right-click: true when a takedown happened (the click is taken)
function squad.KNIFE.click(p)
  if not squad.STEALTH.covert() then return false end
  for _, a in ipairs(squad.VC.alive(p)) do
    if a.selected and a.reconKnife and num(a.pinned, 0) == 0 and num(a.health, 0) >= squad.MED.DOWN then
      local t = squad.KNIFE.victimFor(p, a)
      if t then
        a.rotation = math.atan2(a.y - t.y, a.x - t.x) + math.pi / 2
        a.targetx, a.targety = a.x, a.y
        t.reconSilent = true                         -- no death cry
        t.health = -1
        if type(spawnBlood) == 'function' then pcall(spawnBlood, t) end
        if type(death) == 'function' then pcall(death, t) end
        a.kills = num(a.kills, 0) + 1
        a.hthKills = num(a.hthKills, 0) + 1
        HELI.soundAt('cqcHit' .. love.math.random(1, 5), t.x, t.y, 0.4)
        return true
      end
    end
  end
  return false
end
