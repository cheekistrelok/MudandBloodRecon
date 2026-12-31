--@export (none)
-- ---------------------------------------------------------------------------
-- The men's sprites. Every look of a unit is one
-- sheet, assets/sprites/reconMen_<men><look>.png, cut into the game's body
-- frames when Recon starts. Painted on the Modular Soldiers rig (HappiCroco).
-- Each box is { x, y, width, height }; the soldier stands at its middle.
local MEN = {}
squad.MEN = MEN
-- The enemy: painted by hand on Modular Soldiers sheets (Local Force on the crew
-- one, the sniper on the infiltrator one, the rest on the axis one), so each unit's
-- frames have their own sizes
MEN.LF = {
  flat={0,0,78,172}, proneAim={78,0,74,122}, dead={152,0,94,116}, reload3={246,0,82,94},
  unjam1={328,0,80,94}, reload6={408,0,76,92}, unjam2={484,0,82,92}, faustToss={0,172,90,84},
  fragThrow3={90,172,72,84}, attack3={162,172,94,78}, fragThrow2={256,172,76,74}, reload9={332,172,68,74},
  observe={400,172,88,72}, reload7={488,172,74,70}, reload1={562,172,72,68}, reload2={0,256,72,68},
  reload8={72,256,64,68}, fragThrow1={136,256,62,66}, idle={198,256,66,66}, parry={264,256,56,66},
  reload5={320,256,74,66}, attack1={394,256,72,62}, call={466,256,96,62}, reload4={562,256,72,62},
  aim={0,324,62,60} }
MEN.RF = {
  flat={0,0,82,164}, proneAim={82,0,76,132}, dead={158,0,94,116}, unjam1={252,0,88,106},
  unjam2={340,0,90,104}, reload6={430,0,74,100}, reload3={504,0,86,92}, fragThrow3={0,164,82,90},
  reload9={82,164,74,86}, attack3={156,164,94,84}, faustToss={250,164,90,84}, observe={340,164,88,80},
  reload5={428,164,74,78}, reload7={502,164,74,78}, attack1={0,254,80,74}, fragThrow2={80,254,80,74},
  idle={160,254,66,74}, parry={226,254,60,74}, reload1={286,254,80,74}, reload2={366,254,80,74},
  reload4={446,254,80,74}, reload8={526,254,66,74}, call={0,328,96,72}, fragThrow1={96,328,66,72},
  aim={162,328,68,70} }
MEN.MF = {
  flat={0,0,82,164}, proneAim={82,0,76,132}, dead={158,0,94,116}, unjam1={252,0,88,106},
  unjam2={340,0,90,104}, reload6={430,0,74,100}, reload3={504,0,86,92}, fragThrow3={0,164,82,90},
  reload9={82,164,74,86}, attack3={156,164,94,84}, faustToss={250,164,90,84}, observe={340,164,88,80},
  reload5={428,164,74,78}, reload7={502,164,74,78}, attack1={0,254,80,74}, fragThrow2={80,254,80,74},
  idle={160,254,66,74}, parry={226,254,60,74}, reload1={286,254,80,74}, reload2={366,254,80,74},
  reload4={446,254,80,74}, reload8={526,254,66,74}, call={0,328,96,72}, fragThrow1={96,328,66,72},
  aim={162,328,68,70} }
MEN.NVA = {
  flat={0,0,82,164}, proneAim={82,0,76,132}, dead={158,0,94,116}, unjam1={252,0,88,106},
  unjam2={340,0,90,104}, reload6={430,0,74,100}, reload3={504,0,86,92}, fragThrow3={0,164,82,90},
  reload9={82,164,74,86}, attack3={156,164,94,84}, faustToss={250,164,90,84}, observe={340,164,88,80},
  reload5={428,164,74,78}, reload7={502,164,74,78}, attack1={0,254,80,74}, fragThrow2={80,254,80,74},
  idle={160,254,66,74}, parry={226,254,60,74}, reload1={286,254,80,74}, reload2={366,254,80,74},
  reload4={446,254,80,74}, reload8={526,254,66,74}, call={0,328,96,72}, fragThrow1={96,328,66,72},
  aim={162,328,68,70} }
MEN.CL = {
  flat={0,0,82,164}, proneAim={82,0,76,132}, dead={158,0,94,116}, unjam1={252,0,88,106},
  unjam2={340,0,90,104}, reload6={430,0,74,100}, reload3={504,0,86,92}, fragThrow3={0,164,82,90},
  reload9={82,164,74,86}, attack3={156,164,94,84}, faustToss={250,164,90,84}, observe={340,164,88,80},
  reload5={428,164,74,78}, reload7={502,164,74,78}, attack1={0,254,80,74}, fragThrow2={80,254,80,74},
  idle={160,254,66,74}, parry={226,254,60,74}, reload1={286,254,80,74}, reload2={366,254,80,74},
  reload4={446,254,80,74}, reload8={526,254,66,74}, call={0,328,96,72}, fragThrow1={96,328,66,72},
  aim={162,328,68,70} }
MEN.CO = {
  flat={0,0,82,164}, proneAim={82,0,76,132}, dead={158,0,94,116}, unjam1={252,0,88,106},
  unjam2={340,0,90,104}, reload6={430,0,74,100}, reload3={504,0,86,92}, fragThrow3={0,164,82,90},
  reload9={82,164,74,86}, attack3={156,164,94,84}, faustToss={250,164,90,84}, observe={340,164,88,80},
  reload5={428,164,74,78}, reload7={502,164,74,78}, attack1={0,254,80,74}, fragThrow2={80,254,80,74},
  idle={160,254,66,74}, parry={226,254,60,74}, reload1={286,254,80,74}, reload2={366,254,80,74},
  reload4={446,254,80,74}, reload8={526,254,66,74}, call={0,328,96,72}, fragThrow1={96,328,66,72},
  aim={162,328,68,70} }
MEN.SN = {
  flat={0,0,74,174}, proneAim={74,0,68,126}, dead={142,0,94,116}, unjam1={236,0,86,102},
  reload6={322,0,74,100}, unjam2={396,0,88,98}, reload3={484,0,86,92}, fragThrow3={0,174,82,90},
  reload9={82,174,74,86}, faustToss={156,174,94,80}, fragThrow2={250,174,82,76}, attack3={332,174,94,74},
  fragThrow1={426,174,58,74}, reload5={484,174,74,74}, reload7={558,174,74,74}, attack1={0,264,78,70},
  observe={78,264,88,70}, reload1={166,264,78,70}, reload2={244,264,78,70}, reload4={322,264,78,70},
  reload8={400,264,62,70}, aim={462,264,64,66}, parry={526,264,56,66}, call={0,334,96,64},
  idle={96,334,66,64} }
-- which boxes a unit's sheets are cut by
MEN.BOXES = { lf = MEN.LF, dc = MEN.LF, rf = MEN.RF, mf = MEN.MF, nva = MEN.NVA, co = MEN.CO, sn = MEN.SN, cl = MEN.CL }
MEN.RANGER = {
  proneAim={0,0,68,126}, dead={68,0,94,116}, pinned={162,0,80,112}, unjam1={242,0,92,108},
  brief={334,0,80,106}, analyze={414,0,74,104}, unjam2={488,0,94,104}, faustFired={0,126,80,102},
  reload6={80,126,74,100}, bazooka={154,126,72,98}, flare2={226,126,104,98}, flare3={330,126,74,96},
  flare4={404,126,78,94}, bazookaFired={482,126,88,92}, reload3={0,228,86,92}, fragThrow3={86,228,82,90},
  attack3={168,228,94,86}, reload9={262,228,74,86}, faustToss={336,228,94,84}, observe={430,228,88,80},
  reload5={518,228,74,80}, flare1={0,320,70,78}, reload7={70,320,74,78}, attack1={144,320,84,76},
  fragThrow2={228,320,82,76}, reload1={310,320,84,76}, reload2={394,320,84,76}, reload8={478,320,70,76},
  call={0,398,96,74}, fragThrow1={96,398,64,74}, idle={160,398,66,74}, reload4={226,398,84,74},
  aim={310,398,72,72}, mortar4={382,398,78,72}, parry={460,398,56,72}, mortar1={516,398,78,68},
  pinCover={0,472,80,68}, mortar2={80,472,80,62}, mortar3={160,472,78,62} }
-- the game's other states, drawn with these frames
MEN.SAME = { fire = 'aim', proneFire = 'proneAim', reload10 = 'reload8', attack2 = 'attack3', attack4 = 'attack1',
  flare5 = 'flare3', flare6 = 'flare2', flare7 = 'flare1', bazooka1 = 'faustFired', bazooka2 = 'aim',
  bazooka3 = 'faustToss' }
-- ... and what the enemy does in states he has no frame of his own for
MEN.LIKE = { analyze = 'parry', brief = 'parry', point = 'fragThrow3', faustFired = 'aim', bazooka = 'aim',
  bazookaFired = 'aim', bazooka1 = 'aim', bazooka2 = 'aim', bazookaDitch = 'faustToss', pistolAim = 'aim',
  flare1 = 'fragThrow1', flare2 = 'fragThrow2', flare3 = 'fragThrow3', flare4 = 'fragThrow3', flare5 = 'fragThrow3',
  flare6 = 'fragThrow2', flare7 = 'fragThrow1', mortar1 = 'parry', mortar2 = 'parry', mortar3 = 'parry',
  mortar4 = 'parry', rally1 = 'fragThrow1', rally2 = 'fragThrow2', rally3 = 'fragThrow3' }

-- a sheet cut into images (images, not canvases: those are lost when the
-- window mode changes), or nil if the sheet did not load
function MEN.cut(name, boxes)
  local sheet = rawget(_G, name)
  if type(sheet) ~= 'userdata' then log('Soldier sheet missing: ' .. tostring(name)) return nil end
  local g = love.graphics
  local w, h = sheet:getDimensions()
  local cv = g.newCanvas(w, h)
  g.push('all')
  g.setCanvas(cv)
  g.clear(0, 0, 0, 0)
  g.origin()
  g.setShader()
  g.setBlendMode('replace', 'premultiplied')      -- the pixels as they are
  g.setColor(1, 1, 1, 1)
  g.draw(sheet, 0, 0)
  g.pop()
  local all = cv:newImageData()
  cv:release()
  local like = rawget(_G, 'axis_idle')            -- filtered like the game's own soldiers
  local out = {}
  for state, b in pairs(boxes) do
    local d = love.image.newImageData(b[3], b[4])
    d:paste(all, 0, 0, b[1], b[2], b[3], b[4])
    local img = g.newImage(d)
    if type(like) == 'userdata' then img:setFilter(like:getFilter()) end
    out[state] = img
    d:release()
  end
  all:release()
  return out
end

-- the frame for one of the game's states; nil for a man on fire and a burnt
-- corpse, which are the game's own sprites
function MEN.frame(men, state)
  if state:match('^buringMan') or state:match('BBQ') then return nil end
  if state:match('^dead') then return men.dead end
  return men[state] or men[MEN.SAME[state]] or men[MEN.LIKE[state]] or men.idle
end

-- drawFiles indexes tag_state even for short-lived transitional poses.
-- Provide an alias for the mission only. Never change the AI state or tag.
function MEN.ensureFrame(s,sess)
  if type(s.tag)~='string' or type(s.state)~='string' then return end
  local prefix=s.tag..'_'
  local key=prefix..s.state
  if rawget(_G,key) then return end
  local base=s.faction=='axis' and 'axis_' or 'allied_'
  local pose=MEN.SAME[s.state] or MEN.LIKE[s.state]
  if s.state:match('^dead') then pose='dead' end
  local alias=pose and prefix..pose
  if not alias or not rawget(_G,alias) then alias=base..s.state end
  if not rawget(_G,alias) then alias=prefix..'idle' end
  if not rawget(_G,alias) then alias=base..'idle' end
  local img=rawget(_G,alias)
  if not img then return end
  sess.globals[#sess.globals+1]={key=key}
  rawset(_G,key,img)
  log('Missing soldier frame '..key..', using '..alias)
end

-- the squad: the hand-painted Ranger over the recoloured frames (a state he
-- has no frame for keeps the plain greens). Swapped in for a mission only.
function MEN.rangers(names)
  local men = MEN.cut('reconMen_ranger', MEN.RANGER)
  if not men then return end
  local agent=MEN.cut('reconMen_agent',MEN.LF)
  for _, name in ipairs(names) do
    local state = name:match('^allied_(.+)$')
    local img = men[state] or men[MEN.SAME[state]]
    if img then squad.GREEN[name] = img end
    if agent and state then
      local frame=MEN.frame(agent,state) or rawget(_G,name)
      squad.GREEN['reconAgent_'..state]=frame
    end
  end
  -- Native drawing uses a pack overlay but embeds the tube in both firing poses.
  -- Native AI drops emptyFaust for the LAW and emptyImprovedFaust for the RPG.
  -- Centre both for spinning debris and omit the RPG warhead. Session-only aliases.
  local law = MEN.cut('reconLawPack', {tube={15,21,70,19}})
  local rpg = MEN.cut('top_reconRPG2', {tube={39,48,11,40}})
  if law then squad.GREEN.emptyFaust=law.tube end
  if rpg then squad.GREEN.emptyImprovedFaust=rpg.tube end
  squad.GREEN.allied_bazooka3=men.faustToss
  for key, asset in pairs({frag='reconM67Thrown', smokeGrenade='reconSmokeM8Thrown', pack_zook='reconLawPack', allied_bazooka='reconLawReady',
                           allied_bazookaFired='reconLawFired', allied_bazooka2='reconLawFired'}) do
    local sprite = rawget(_G, asset)
    if type(sprite) == 'userdata' then squad.GREEN[key] = sprite end
  end
end
