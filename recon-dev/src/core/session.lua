--@export leave, requestLeave, start
local MAP_TABLES = {
  'bgPatch', 'road', 'deco', 'buildings', 'placeables', 'lootables', 'rocks', 'forest',
  'leaves', 'mineField', 'losBlockers', 'groundType', 'xmasLights', 'neutrals',
  'deployedVehicles', 'fire', 'particles', 'topParticles', 'explosions', 'poppy',
}

-- Voices swapped for a silent sound while the Recon test runs:
--   squad idle chatter: idle, frenchIdle, sargeIdle
--   every enemy voice line (sounds/vo/axis): germ*, axisHurt, axisSwing,
--   huh, intelSpeak, ironCrossCall, plus the germanCharge shout
-- Only sound sources are swapped (an image with a similar name is left alone).
local CHATTER = {
  '^idle%d+$', '^frenchIdle%d+$', '^sargeIdle%d+$',
  '^germ%a*%d+$', '^axisHurt%d+$', '^axisSwing%d+$', '^huh%d+$', '^intelSpeak%d+$',
  '^ironCrossCall$', '^germanCharge$',
}

local function isSource(value)
  local ok, yes = pcall(function() return value:typeOf('Source') end)
  return ok and yes == true
end

local function silence()
  if not silentSource then
    silentSource = love.audio.newSource(love.sound.newSoundData(64, 22050, 16, 1), 'static')
  end
  return silentSource
end

function silenceChatter()
  if not session then return end
  session.sounds = session.sounds or {}
  local found = {}
  for name, value in pairs(_G) do
    if type(name) == 'string' and type(value) == 'userdata' then
      for _, pattern in ipairs(CHATTER) do
        if name:match(pattern) and isSource(value) then found[#found + 1] = name break end
      end
    end
  end
  local ok, quiet = pcall(silence)
  if not ok then log('Could not make a silent sound: ' .. tostring(quiet)) return end
  for _, name in ipairs(found) do
    if session.sounds[name] == nil then session.sounds[name] = rawget(_G, name) end
    -- enemy voices: silent, except from Recon infantry (his flash Recon lines)
    local prefix = name:match('^(%a+)%d*$')
    local vc = prefix and squad.VC and squad.VC.MAP[prefix] and squad.VC.voiceSource(prefix)
    rawset(_G, name, vc or quiet)
  end
end

function leave()
  pendingLeave = false
  if not session then return end
  local saved = session
  local survivors = 0
  -- the career: a patrol, its kills and radio calls (before the roster is updated)
  local report
  if saved.started then
    -- a body left behind, alive or dead, is MIA (and costs 25 % of the XP)
    local leftBehind = 0
    for _, pair in ipairs(saved.refs or {}) do
      local f = pair.field
      if saved.aborted then f.reconExtracted,f.reconEvacuated=nil,nil end
      if not f.reconExtracted and not f.reconEvacuated then f.reconLeftBehind = true leftBehind = leftBehind + 1 end
    end
    local extracted=false
    for _,pair in ipairs(saved.refs or {}) do
      local f=pair.field
      if f.reconExtracted and num(f.dead,0)==0 and num(f.health,1)>0 then extracted=true end
    end
    local ob = R.objective or { kind = 'recon', goal = 0 }
    local goalMet,bonusMet,coverage,obKills = squad.OPS.assess(player,ob,saved.refs)
    if saved.aborted then bonusMet=false end
    local success = extracted and goalMet
    -- hostiles spotted on the map, and those of them still alive
    local spotted, spottedAlive = 0, 0
    for _, t in ipairs(player.deployedTroops or {}) do
      if t.faction ~= 'allied' and t.reconSpotted then
        spotted = spotted + 1
        if num(t.dead, 0) == 0 and num(t.health, 1) > 0 then spottedAlive = spottedAlive + 1 end
      end
    end
    local discoveries = squad.SPOT.totals
    spotted = math.max(spotted, discoveries.spots)
    local career = squad.career(saved.profile)
    for k, v in pairs(discoveries) do career[k] = career[k] + v end
    local okX, xp = pcall(REPORT.xpFor, saved.profile,
      { kills = obKills, coverage = coverage, spotted = spotted, spottedAlive = spottedAlive, leftBehind = leftBehind,
        refs=saved.refs, cardXP=saved.cardXP, assets=R.mission and R.mission.assets,
        hvt = squad.HVT.done, photo=not saved.aborted and R.mission and R.mission.bestPhoto }, success)
    if not okX then log('XP error: ' .. tostring(xp)) xp = { total = 0, lines = {} } end
    -- every dead VC counts for the career, XP and heat (support kills too);
    -- a soldier's own kill count stays his own
    local okC, err = pcall(squad.addPatrol, saved.profile, obKills, num(RADIO.successes, 0), xp.total)
    if not okC then log('Career not updated: ' .. tostring(err)) end
    local awards=squad.RIB.finish(saved,success,coverage)
    local gained = xp
    xp.objective = { kind = ob.kind, goal = ob.goal, goalMet = goalMet, bonusMet = bonusMet,
      extracted = extracted, kills = obKills, coverage = coverage, card = success and bonusMet }
    -- intel: 1 a spotted hostile left alive, 1 per full 10% of coverage
    xp.intel = spottedAlive + math.floor(coverage / 10) + discoveries.intelRecovered
    saved.profile.reconIntel = num(saved.profile.reconIntel, 50) + xp.intel
    -- heat: +1 an enemy killed
    saved.profile.reconHeat = clamp(num(saved.profile.reconHeat, 0) + obKills, 0, 100)
    -- merit: +1 a successful mission, -1 a failed one; then the memos it may bring
    squad.MEMO.addMerit(saved.profile, success and 1 or -1)
    local kia = 0
    for _, pair in ipairs(saved.refs or {}) do
      local f = pair.field
      if num(f.dead, 0) ~= 0 or num(f.health, 1) <= 0 then kia = kia + 1 end
    end
    local okMm, errMm = pcall(squad.MEMO.afterMission, saved.profile, { success = success, bonusMet = bonusMet,
      kills = obKills, coverage = coverage, lost = kia, support = R.mission and num(R.mission.supportCalls, 0) or 0 })
    if not okMm then log('Memo error: ' .. tostring(errMm)) end
    local okR, r = pcall(REPORT.build, player, saved, gained)
    if okR then report = r report.newRibbons=awards report.tracksLeft=saved.tracksLeft else log('No mission report: ' .. tostring(r)) end
  end
  squad.overT = nil
  for _, pair in ipairs(saved.started and saved.refs or {}) do
    local ok, err = pcall(squad.writeBack, pair.field, pair.ref)
    if not ok then log('Could not update ' .. tostring(pair.ref.name) .. ': ' .. tostring(err)) end
    if num(pair.ref.dead, 0) == 0 then survivors = survivors + 1 end
  end
  -- mission successful (for now: someone extracted alive):
  -- a new mission name goes on the table map
  -- a flown mission (successful or failed) clears the table's board: new
  -- notes and missions are drawn
  if saved.started then
    for _,d in ipairs(saved.profile.reconRoster or {}) do squad.RIB.apply(saved.profile,d) end
    saved.profile.reconBoard = nil
  end
  squad.OPS.clear()
  R.selMission, R.objective = nil, nil
  -- a finished map takes a day off the calendar (everyone heals 10)
  if saved.started then pcall(squad.passDay, saved.profile) end
  squad.SPOT.reset()
  session = nil
  PERF.reset()
  FAST.reset()
  hudShifted = false
  R.mapOpen = false
  R.rivers = {}
  R.road = nil
  R.plan = nil
  JUNGLE.clear()
  HELI.active = false
  HELI.pending = nil
  RADIO.COBRA.reset()
  HELI.stopSound()
  ZOOM.reset()
  pcall(WEATHER.stop)
  RADIO.open, RADIO.logOpen = false, false
  RADIO.air=nil
  R.mainLZ = nil
  R.clockMin = nil
  squad.VC.reset()
  captured = {}
  player = saved.profile
  for _, entry in ipairs(saved.globals) do rawset(_G, entry.key, entry.original) end
  for name, source in pairs(saved.sounds or {}) do rawset(_G, name, source) end
  if saved.started then love.audio.stop() end
  R.mission = nil
  if report then REPORT.pending = report end      -- opens on the table (see love.update)
  log('Left the Recon test.')
end

function requestLeave()
  if not session or pendingLeave then return end
  session.confirmLeave=true
  session.leavePress=nil
  pause=1
end

function R.leaveChoice(x,y)
  if inRect(x,y,389,409,228,46) then return 'stay' end
  if inRect(x,y,663,409,228,46) then return 'leave' end
end

function R.leaveDecision(choice)
  if not session or not session.confirmLeave then return end
  session.confirmLeave,session.leavePress=nil,nil
  if choice=='leave' then
    session.aborted=true
    pendingLeave=true
  end
end

function R.leaveWarning(g)
  local hot=R.leaveChoice(love.mouse.getPosition())
  g.push('all')
  g.setColor(.02,.025,.015,.78) g.rectangle('fill',0,0,1280,720)
  g.setColor(.12,.145,.09,1) g.rectangle('fill',348,225,584,266)
  g.setLineWidth(2)
  g.setColor(.71,.66,.44,1) g.rectangle('line',353,230,574,256)
  g.setFont(font(25)) g.setColor(1,.84,.48,1)
  g.printf('END THIS MISSION?',370,255,540,'center')
  g.setFont(font(18)) g.setColor(.97,.94,.81,1)
  g.printf('Leaving now fails the mission. Every deployed Ranger will be listed as MIA and lost from your roster.',390,304,500,'center')
  g.printf(R.objective and R.objective.kind=='breach' and 'Stay and leave through the northern exit on foot.' or 'Stay and extract by helicopter to bring them home.',380,365,520,'center')
  for _,key in ipairs({'stay','leave'}) do
    local stay=key=='stay'
    local x=stay and 389 or 663
    if stay then g.setColor(.32,.4,.22,1) else g.setColor(.56,.16,.09,1) end
    g.rectangle('fill',x,409,228,46)
    g.setColor(1,.95,.81,1)
    if hot==key then g.rectangle('line',x,409,228,46) end
    g.printf(stay and 'Stay on patrol  [Esc]' or 'Leave Recon',x,421,228,'center')
  end
  g.pop()
end

function start()
  pendingStart = false
  local profile = currentPlayer()
  if session or not profile or profile.gameState == 0 then return end
  if type(newProfile) ~= 'function' then
    toast('Recon test is unavailable: the game has not finished loading.')
    return
  end

  local field = {}
  squad.SPOT.reset()
  session = { profile = profile, globals = {} }
  for key, value in pairs(layout) do
    session.globals[#session.globals + 1] = { key = key, original = rawget(_G, key) }
    rawset(_G, key, value)
  end
  for _, key in ipairs({ 'bg', 'buttons' }) do
    session.globals[#session.globals + 1] = { key = key, original = rawget(_G, key) }
  end

  player = field
  initializing = true
  local ok, err = pcall(function()
    newProfile()
    if type(updateProfile) == 'function' then updateProfile(player) end
  end)
  initializing = false
  if not ok or player ~= field or type(field.deployedTroops) ~= 'table' or #field.deployedTroops < 4 then
    leave()
    toast('Recon test could not start: ' .. tostring(err or 'squad initialization failed'))
    return
  end

  -- keep the player's own options
  for key, value in pairs(profile) do
    if type(key) == 'string' and key:match('^option_') then field[key] = value end
  end
  -- no tutorial tips on the field: the "right click and drag a portrait"
  -- line over the portraits and the tip bubbles
  field.option_textCues = 0
  field.dragTipTimer = 0
  field.tipCue = {}
  for _, key in ipairs({ 'scrollSpeed', 'fadeTimer', 'deadSelectable' }) do
    if profile[key] ~= nil then field[key] = profile[key] end
  end

  -- gameType 2: neither Campaign (0) nor Classic (1) victory/wave logic runs
  field.gameType, field.gameState, field.ui_gameStarted = 2, 0, 1
  field.reconTest = true
  field.gainz, field.dayz, field.gainStart = 2, 2, 2
  field.landed, field.beachFade, field.halfway = 1, -12, 1
  field.freePlane, field.fluff, field.subtype = 0, 0, 8
  field.bc = { { id = 0 }, { id = 0 }, { id = 0 } }
  field.highGroundX, field.highGroundY = -999, -999

  -- blank map
  for _, key in ipairs(MAP_TABLES) do
    if type(field[key]) == 'table' then field[key] = {} end
  end

  -- the mission's ground (planned when its map was opened; made now if not):
  -- map as tall as a vanilla map is long, 0-3 rivers, jungle
  local plan = JUNGLE.ensurePlan(num(field.endLine, 12600))
  local okRivers, rivers = pcall(placeRivers, field)
  if not okRivers then
    log('River placement failed: ' .. tostring(rivers))
    rivers = 0
  end
  local okRoad,roadError=pcall(R.roads.place,field)
  if not okRoad then log('Road placement failed '..tostring(roadError)) end
  local trees, ground = #JUNGLE.canopy, #JUNGLE.ground

  -- landing zone: picked on the mission map, else the nearest clearing to the middle
  local cx, cy = (plan.lz or {}).x, (plan.lz or {}).y
  if squad.OPS.foot() then
    cx,cy=squad.OPS.edge(false)
    squad.STRUCT.clearObjective(cx,cy,120)
  elseif not cx or not JUNGLE.lzClear(cx, cy) then cx, cy = JUNGLE.findLZ(R.mapW / 2, R.mapH / 2) end

  -- 4 allied soldiers in the middle of the map
  while #field.deployedTroops > 4 do table.remove(field.deployedTroops) end
  -- the test squad: the four soldiers picked in the squad folder; what they
  -- do (health, kills, XP, spots, comms, patrols) goes back to the roster
  -- when you leave
  session.refs = {}
  local deploy = squad.deployment(profile)   -- profile: player is already the field here
  for i, soldier in ipairs(field.deployedTroops) do
    local ref = deploy[i]
    if ref then
      squad.copyOnto(soldier, ref)
      if type(soldier.weapon) == 'table' then pcall(weaponCreator, soldier.weapon, squad.weaponTag(ref)) end
      local okKit, errKit = pcall(squad.equip, soldier, ref)
      if not okKit then log('Could not equip ' .. tostring(ref.name) .. ': ' .. tostring(errKit)) end
      session.refs[i] = { field = soldier, ref = ref }
    end
  end
  local offsets = { { -35, -40 }, { 35, -40 }, { -35, 40 }, { 35, 40 } }
  for i, soldier in ipairs(field.deployedTroops) do
    local o = offsets[i]
    soldier.x, soldier.y = cx + o[1], cy + o[2]
    soldier.targetx, soldier.targety = soldier.x, soldier.y
    soldier.morale = soldier.maxMorale or soldier.morale
    soldier.shortcut = i
    soldier.selected = false
  end

  -- the main LZ (dust off / medevac come here), the mission's radio signal and weather
  R.mainLZ = { x = cx, y = cy }
  if R.objective and R.objective.kind=='breach' then
    local x,y=squad.OPS.edge(true)
    squad.STRUCT.clearObjective(x,y,145)
    R.mainLZ={x=x,y=y}
  elseif squad.OPS.foot() then
    local x,y=JUNGLE.findLZ(cx,cy-550)
    R.mainLZ={x=x,y=y}
  end
  local intel = plan.intel or {}
  R.signalMod = ({ Poor = -10, Normal = 0, Good = 10 })[intel.signal or 'Normal'] or 0
  RADIO.reset()
  WEATHER.start(intel.weather)
  CLOCK.start(plan.hour or 7)
  CLOCK.takeSky(session)
  -- the squad in Vietnam greens for this mission
  for name, img in pairs(squad.GREEN) do
    session.globals[#session.globals + 1] = { key = name, original = rawget(_G, name) }
    rawset(_G, name, img)
  end
  local okP, errP = pcall(squad.AMMO.aliases, session)
  if not okP then log('Pistol poses not set up: ' .. tostring(errP)) end
  field.bcModNight = CLOCK.dark() >= 0.5 and 1 or 0

  -- the squad comes in by helicopter (they ride under it until it lands)
  local okHeli, errHeli=true,nil
  if squad.OPS.foot() then
    HELI.active,HELI.carried,HELI.troops,HELI.mission=false,nil,{},nil
  else okHeli,errHeli=pcall(HELI.start, field, { x = cx, y = cy }) end
  if not okHeli then log('Helicopter insertion failed: ' .. tostring(errHeli)) HELI.active = false end

  -- the map's structures (start unspotted), then the enemy infantry
  local okSt, errSt = pcall(squad.STRUCT.spawn, field, cx, cy)
  if not okSt then log('Structures not placed: ' .. tostring(errSt)) squad.STRUCT.live = {} end
  local okE, errE = pcall(squad.VC.populate, field, plan, cx, cy)
  if not okE then log('Enemy not placed: ' .. tostring(errE)) end
  -- the high value target hunt (clues, or the fixed target itself)
  local okH, errH = pcall(squad.HVT.spawn, field, cx, cy)
  if not okH then log('HVT not placed: ' .. tostring(errH)) end

  -- the after-action report's counters start now
  pcall(REPORT.begin, session.refs)
  if R.objective then squad.OPS.start(R.objective) end

  -- camera on the landing zone
  ZOOM.reset()
  local camX, camY = ZOOM.clampCam(cx - 640, cy - 360)
  field.masterScreenx, field.masterScreeny = camX, camY
  field.screenx, field.screeny = camX, camY

  local loaded, image = pcall(love.graphics.newImage, 'sprites/bg.png')
  if not loaded or not image then
    leave()
    toast('Recon test could not load the field background.')
    return
  end
  bg = image
  buttons = {}
  love.audio.stop()
  session.started = true
  squad.DECK.deploy(profile,field)
  playSound('bgSound')
  silenceChatter()
  -- Comms: count accepted radio calls (every one plays callAccepted)
  local accepted = rawget(_G, 'callAccepted')
  if accepted and session.sounds then
    session.sounds.callAccepted = accepted
    rawset(_G, 'callAccepted', {
      clone = function() pcall(squad.creditComms) return accepted:clone() end,
      play = function() pcall(squad.creditComms) return accepted:play() end,
    })
  end
  R.mapOpen = false
  captured = {}
  log(string.format('Recon test started: map %dx%d, squad of %d landing at sector %s, %d river(s), %d trees, %d rocks/ferns.',
    R.mapW, R.mapH, #field.deployedTroops, sectorName(cx, cy), rivers, trees, ground))
end

