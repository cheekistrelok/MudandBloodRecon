--@export reconScreenControl
-- ---------------------------------------------------------------------------
-- Camera with vertical scrolling (replaces screenControl during a session)
-- ---------------------------------------------------------------------------
function reconScreenControl(dt)
  local p = player
  local down = love.keyboard.isDown
  local typing = (changeName or 0) ~= 0
  if not typing then
    if down('right', 'd') then xmomentum = math.min(7, xmomentum + 0.3) end
    if down('left', 'a') then xmomentum = math.max(-7, xmomentum - 0.3) end
    if down('down', 's') then ymomentum = math.min(7, ymomentum + 0.3) end
    if down('up', 'w') then ymomentum = math.max(-7, ymomentum - 0.3) end
  end
  -- same friction as vanilla
  if xmomentum > 0 then
    xmomentum = xmomentum - 0.05
    if xmomentum < 0.05 then xmomentum = 0 end
  elseif xmomentum < 0 then
    xmomentum = xmomentum + 0.05
    if xmomentum > -0.05 then xmomentum = 0 end
  end
  if ymomentum > 0 then
    ymomentum = ymomentum - 0.05
    if ymomentum < 0.05 then ymomentum = 0 end
  elseif ymomentum < 0 then
    ymomentum = ymomentum + 0.05
    if ymomentum > -0.05 then ymomentum = 0 end
  end
  local speed = dt * num(p.scrollSpeed, 60) / ZOOM.z   -- the same speed on screen at any zoom
  p.masterScreenx, p.masterScreeny = ZOOM.clampCam(num(p.masterScreenx, 0) + xmomentum * speed,
    num(p.masterScreeny, 0) + ymomentum * speed)
  p.screenx = p.masterScreenx
  p.screeny = p.masterScreeny
end

-- Double-tapping a soldier's number centres the camera on him. The number is
-- his place in the portrait line (the game's own shortcut for that key).
R.DOUBLE_TAP = 0.35

function R.centreOnSoldier(n)
  local p = currentPlayer()
  if not p or type(p.deployedTroops) ~= 'table' then return end
  local pick, nth, count = nil, nil, 0
  for _, dude in ipairs(p.deployedTroops) do
    if dude.faction == 'allied' and dude.playerControlled == 1 and num(dude.dead, 0) == 0 then
      count = count + 1
      if dude.shortcut == n and not pick then pick = dude end
      if count == n then nth = dude end
    end
  end
  pick = pick or nth
  if not pick then return end
  p.masterScreenx, p.masterScreeny = ZOOM.clampCam(pick.x - 640, pick.y - 360)
  p.screenx, p.screeny = p.masterScreenx, p.masterScreeny
  xmomentum, ymomentum = 0, 0
end

