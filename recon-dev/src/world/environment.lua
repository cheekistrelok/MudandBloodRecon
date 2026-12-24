--@export drawSessionHud, drawMenuButton
-- ---------------------------------------------------------------------------
-- Weather (rolled with the mission, shown in its intel): Clear 70 %, Rain
-- 20 % (vanilla rain frames and rain sound, around the view at any zoom),
-- Storm 10 % (rain, lightning and vanilla thunder)
-- ---------------------------------------------------------------------------
function WEATHER.start(kind)
  WEATHER.kind = kind or 'Clear'
  WEATHER.drops = {}
  WEATHER.flash, WEATHER.thunderIn, WEATHER.boomIn = 0, 6 + love.math.random() * 10, nil
  if WEATHER.kind ~= 'Clear' then
    local s = rawget(_G, 'rainSound')
    if s then pcall(function() s:setLooping(true) s:play() end) end
  end
end

function WEATHER.stop()
  local s = rawget(_G, 'rainSound')
  if s and WEATHER.kind and WEATHER.kind ~= 'Clear' then pcall(function() s:stop() end) end
  WEATHER.kind, WEATHER.drops = 'Clear', {}
end

-- ---------------------------------------------------------------------------
-- Mission clock and day / night. The insertion hour is picked in the
-- insertion folder (default 0700). In the field a minute of mission time
-- passes every real second (60x). Day is 0630-2000; 2000-2100 it darkens to
-- night (as the night-op battle condition: the game's nightSky over the
-- view, lit up by fires and muzzle flashes) and 0530-0630 it gets light.
-- From half dark on, the game's night rules (bcModNight) are on.
-- ---------------------------------------------------------------------------
CLOCK.RATE = 60

function CLOCK.start(hour)
  R.clockMin = (num(hour, 7) % 24) * 60
end

function CLOCK.text(m)
  m = math.floor(num(m, R.clockMin or 420)) % 1440
  return string.format('%02d%02d', math.floor(m / 60), m % 60)
end

-- 0 day .. 1 night
function CLOCK.dark(m)
  m = num(m, R.clockMin or 420) % 1440
  if m >= 390 and m < 1200 then return 0 end
  if m >= 1200 and m < 1260 then return (m - 1200) / 60 end
  if m >= 330 and m < 390 then return 1 - (m - 330) / 60 end
  return 1
end

function CLOCK.update(p, dt)
  if not R.clockMin or pause==1 or (HELI.mission=='insert' and HELI.aboard()) then return end
  local elapsed=(dt or 0)*CLOCK.RATE/60
  R.clockMin=(R.clockMin+elapsed)%1440
  for key,left in pairs(RADIO.cooldowns or {}) do
    RADIO.cooldowns[key]=left>elapsed+1e-7 and left-elapsed or nil
  end
  p.bcModNight = CLOCK.dark() >= 0.5 and 1 or 0
end

-- the night over the view (camera coordinates, after the zoom is undone)
function CLOCK.drawNight(p)
  local d = CLOCK.dark()
  if d <= 0 then return end
  local foo = 0
  if p.bcModNight == 1 then
    foo = clamp(num(rawget(_G, 'ambientLight'), 0) + num(rawget(_G, 'ambientLightFlash'), 0), 0, 255)
  end
  local a = d * (1 - foo / 255)
  if a <= 0 then return end
  local g = love.graphics
  local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
  local sky = CLOCK.sky
  if type(sky) == 'userdata' then
    local w, h = sky:getDimensions()
    g.setColor(1, 1, 1, a)
    g.draw(sky, sx, sy, 0, 1280 / w, 720 / h)
  else
    g.setColor(0.02, 0.03, 0.08, 0.85 * a)
    g.rectangle('fill', sx, sy, 1280, 720)
  end
  g.setColor(1, 1, 1, 1)
end

-- the game draws nightSky itself where the camera was before the zoom:
-- during a session it gets a blank picture and the clock draws the night
function CLOCK.takeSky(sess)
  CLOCK.sky = rawget(_G, 'nightSky')
  if type(CLOCK.sky) ~= 'userdata' then return end
  local ok, blank = pcall(function()
    local data = love.image.newImageData(1, 1)
    return love.graphics.newImage(data)
  end)
  if ok and blank then
    sess.globals[#sess.globals + 1] = { key = 'nightSky', original = CLOCK.sky }
    rawset(_G, 'nightSky', blank)
  end
end

function WEATHER.update(p, dt)
  if not WEATHER.kind or WEATHER.kind == 'Clear' then return end
  local x0, y0, x1, y1 = ZOOM.view(p)
  local want = math.min(500, math.floor(70 * (x1 - x0) * (y1 - y0) / (1280 * 720)))
  local rnd = love.math.random
  while #WEATHER.drops < want do
    WEATHER.drops[#WEATHER.drops + 1] = { x = x0 + rnd() * (x1 - x0) - 25, y = y0 + rnd() * (y1 - y0) - 400,
      frame = rnd(1, 16), t = rnd() * 0.04 }
  end
  for i = #WEATHER.drops, want + 1, -1 do table.remove(WEATHER.drops, i) end
  for _, d in ipairs(WEATHER.drops) do
    d.t = d.t + dt
    if d.t >= 0.04 then
      d.t = 0
      d.frame = d.frame + 1
      if d.frame > 16 then
        d.frame = 1
        d.x, d.y = x0 + rnd() * (x1 - x0) - 25, y0 + rnd() * (y1 - y0) - 400
      end
    end
  end
  if WEATHER.kind == 'Storm' then
    WEATHER.flash = math.max(0, WEATHER.flash - dt * 3)
    WEATHER.thunderIn = WEATHER.thunderIn - dt
    if WEATHER.thunderIn <= 0 then
      WEATHER.thunderIn = 8 + rnd() * 14
      WEATHER.flash = 0.85
      WEATHER.boomIn = 0.2 + rnd() * 1.4
    end
    if WEATHER.boomIn then
      WEATHER.boomIn = WEATHER.boomIn - dt
      if WEATHER.boomIn <= 0 then
        WEATHER.boomIn = nil
        playSound('thunder' .. rnd(1, 4))
      end
    end
  end
end

-- in world space, over everything in the world
function WEATHER.draw(p)
  if not WEATHER.kind or WEATHER.kind == 'Clear' then return end
  local g = love.graphics
  g.push('all')
  g.setColor(1, 1, 1, 200 / 255)
  for _, d in ipairs(WEATHER.drops) do
    local im = rawget(_G, 'rain' .. d.frame)
    if type(im) == 'userdata' then g.draw(im, d.x, d.y) end
  end
  if WEATHER.flash > 0 then
    local x0, y0, x1, y1 = ZOOM.view(p)
    g.setColor(1, 1, 1, WEATHER.flash)
    g.rectangle('fill', x0 - 10, y0 - 10, x1 - x0 + 20, y1 - y0 + 20)
  end
  g.pop()
end

function drawSessionHud(g, p)
  local ok, err = pcall(squad.drawKitBar, g, p)
  if not ok and not session.kitError then session.kitError=true log('Kit draw: '..tostring(err)) end
  ok, err = pcall(squad.ROE.draw, g, p)
  if not ok and not session.roeError then session.roeError=true log('ROE draw: '..tostring(err)) end
end

function drawMenuButton(g)
  local b = MENU_BTN
  local fade = clamp(num(uiFade, 255) / 255, 0, 1)
  local mx, my = love.mouse.getPosition()
  local hot = inRect(mx, my, b.x, b.y, b.w, b.h)
  g.setColor(1, 1, 1, (hot and 0.75 or 0.47) * fade)
  g.rectangle('fill', b.x, b.y, b.w, b.h)
  g.setColor(101 / 255, 24 / 255, 24 / 255, fade)
  g.setLineWidth(2)
  g.rectangle('line', b.x, b.y, b.w, b.h)
  g.setLineWidth(1)
  local f = (type(bigFont) == 'userdata' and bigFont) or font(20)
  g.setFont(f)
  local ty = b.y + (b.h - f:getHeight()) / 2
  if hot then
    outlinedText(g, b.label, b.x, ty, b.w, 'center', 101 / 255, 24 / 255, 24 / 255, fade)
  else
    outlinedText(g, b.label, b.x, ty, b.w, 'center', 1, 1, 1, fade)
  end
end

