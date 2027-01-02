--@export install
local function wrap(name, fn)
  local native = rawget(_G, name)
  if type(native) ~= 'function' then
    log('Could not find ' .. name .. ' to hook.')
    return
  end
  _G[name] = function(...) return fn(native, ...) end
end

-- Called only when the ground layer references unavailable artwork.
local missingGroundArt = {}
rawset(_G,'QM_ReconMissingDeco',function(d,n)
  local key=tostring(d and d.name or '<unnamed>')
  if missingGroundArt[key] then return end
  missingGroundArt[key]=true
  log('Skipped missing ground sprite '..key..' at deco['..tostring(n)..'] x='..tostring(d and d.x)..' y='..tostring(d and d.y))
end)

function install()
  -- notice Cheeki's debug menu by its title (it keeps its open state to itself)
  local gprint = love.graphics.print
  love.graphics.print = function(text, ...)
    if text == "Cheeki's debug menu" then R.debugFrame = num(R.frame, 0) end
    return gprint(text, ...)
  end
  -- typing on the career page
  local originalText = love.textinput
  love.textinput = function(text, ...)
    if SQ.nameEdit and onMainMenu() then squad.nameText(text) return end
    if originalText then return originalText(text, ...) end
  end
  -- the mouse as vanilla sees it on the zoomed map (see ZOOM)
  local mouse = love.mouse
  local getPosition = mouse.getPosition
  ZOOM.rawMouse = getPosition
  mouse.getPosition = function()
    local x, y = getPosition()
    if ZOOM.mouseIsWorld(x, y) then return ZOOM.toVanilla(x, y) end
    return x, y
  end
  mouse.getX = function() local x = mouse.getPosition() return x end
  mouse.getY = function() local _, y = mouse.getPosition() return y end
  local function building() return initializing end
  for _, name in ipairs({ 'setNewBc', 'affectBc', 'mapReset', 'affectMap', 'lazarusEffect' }) do
    guard(name, building)
  end
  -- campaign / classic systems that must not run on the test field
  for _, name in ipairs({ 'mobilityCheck', 'roadCheck', 'freeAir', 'openWarfareCheck', 'bcArtyCheck',
    'counterArtyCheck', 'frontalAssault', 'leftFlank', 'rightFlank', 'spawnMNB2Wave', 'alarmSounding',
    'lazarusCheck', 'soundGeneration', 'checkRibCondition', 'postMissionAdmin',
    'postMNB2Mission', 'displayMNB2', 'storeRibs', 'saveRibs', 'uploadScoresHelper', 'idleChat',
    'displayMiniMap' }) do      -- displayMiniMap: no map bar at the top of the screen
    guard(name, active)
  end
  guard('buildSteamMessage', active, function() return 'Recon test' end)
  guard('pause_optionButton', active, requestLeave)
  -- the "reinforce" command ability assumes a squad of 6
  guard('performPlayerSkill1', active, function()
    if type(anounceStuff) == 'function' then anounceStuff('Not available in the Recon test.') end
  end)
  for name, value in pairs(_G) do
    if type(name) == 'string' and name:match('^steam_') and type(value) == 'function' then
      guard(name, active)
    end
  end

  -- no panic for your soldiers: pinned instead
  wrap('soldierAI', squad.VC.noPanic)
  wrap('thirdPartyAI',function(native,t,...)
    if session and t and not t.reconMeeting and (t.reconRelief or t.reconGuide) then
      local order=t.reconRelief or t.reconGuide
      t.targetx,t.targety=order.x,order.y
      return
    end
    return native(t,...)
  end)
  wrap('death',function(native,t,...)
    if session and type(t)=='table' and t.reconAboard then HELI.protect() return end
    return native(t,...)
  end)

  wrap('screenControl', function(native, dt, ...)
    if session then return reconScreenControl(dt) end
    return native(dt, ...)
  end)

  -- drawState0 calls displayMousePromptIcons exactly where it stops drawing
  -- the world and starts drawing the HUD: start the HUD shift there.
  wrap('displayMousePromptIcons', function(native, ...)
    if session and not hudShifted then
      local p = currentPlayer()
      if p and ZOOM.injected == true then
        -- back to the unzoomed camera for the HUD (world drawn first, below)
        ZOOM.pendingUndo = true
      end
      if p then
        pcall(HELI.drawDust)
        pcall(squad.AMMO.drawPistols, p)
        pcall(squad.VC.drawPinned, p)
        pcall(squad.VC.drawWorld)
        pcall(squad.BTR.drawWorld)
        pcall(squad.HVT.drawWorld)
        pcall(squad.TRAPS.drawWorld)
        pcall(squad.SPOT.drawWorld)
        pcall(squad.OPS.draw)
        pcall(squad.VILLAGE.draw)
        pcall(squad.MED.drawWorld, p)
        -- Restore the real unit fields before the HUD reads them.
        if squad.MED.renderSwap then
          squad.MED.showCarriers(squad.MED.renderSwap)
          squad.MED.renderSwap=nil
        end
        if session.charges or session.planting or session.heRounds then squad.Orders.drawWorld() end
        pcall(JUNGLE.drawDebris)
        local okd, errd = pcall(JUNGLE.draw, p, HELI.aboard() and HELI.carried or nil)
        if not okd then log('Jungle draw error: ' .. tostring(errd)) JUNGLE.active = false end
        local okh, errh = pcall(HELI.draw)
        if not okh then log('Helicopter draw error: ' .. tostring(errh)) HELI.active = false end
        pcall(HELI.drawSmoke)
        if RADIO.cobra or RADIO.escorts then pcall(RADIO.COBRA.draw) end
        pcall(WEATHER.draw, p)
        pcall(JUNGLE.drawDebug, p)
        if ZOOM.pendingUndo then
          ZOOM.pendingUndo = false
          ZOOM.injected = 'undone'          -- (not false: the last translate below must not zoom again)
          local gt = love.graphics.translate
          local sx, sy = num(p.screenx, 0), num(p.screeny, 0)
          gt(sx, sy)
          gt(640, 360)
          love.graphics.scale(1 / ZOOM.z, 1 / ZOOM.z)
          gt(-640, -360)
          gt(-sx, -sy)
        end
        local okN, errN = pcall(CLOCK.drawNight, p)
        if not okN then log('Night draw error: ' .. tostring(errN)) end
      end
    end
    if session then QM_ReconHudBegin() end
    ZOOM.phase = nil                                  -- the HUD: real mouse
    return native(...)
  end)

  -- an explosion skips the soldiers it cannot reach (see PERF)
  wrap('exploDamageCheck', function(native, dude, explo, ...)
    if session and type(dude)=='table' and dude.reconAboard then return end
    if session and RADIO.spectreShell and type(explo) == 'table' and not explo.reconSpectre
      and type(explo.fragDamage) == 'number' then
      explo.reconSpectre = true
      explo.fragDamage = math.floor(explo.fragDamage * RADIO.SPECTRE_FRAG + 0.5)
    end
    if session and type(dude) == 'table' and type(explo) == 'table' and not PERF.reaches(dude, explo) then return end
    return native(dude, explo, ...)
  end)

  -- calm VC walk slower and turn smoothly (squad.VC.steer), after the game moved them
  wrap('infantryUpdate', function(native, dt, ...)
    if session and session.started then squad.MEDALS.timers(session.refs,num(dt,0)) end
    local ret = native(dt, ...)
    if session then
      local okS, errS = pcall(squad.VC.steer, currentPlayer(), dt)
      if not okS then log('VC steering error: ' .. tostring(errS)) end
    end
    return ret
  end)

  -- grenades: Demo cuts the roll (squad.demoThrow / squad.demoRoll)
  for _, name in ipairs({ 'throwFrag', 'throwSmoke' }) do
    wrap(name, function(native, i, ...)
      local ret = native(i, ...)
      if session then pcall(squad.demoThrow, i) end
      return ret
    end)
  end

  -- close combat: a knife doubles the damage while overt
  wrap('cqc', function(native, attacker, defender, ...)
    if session and ((type(attacker)=='table' and attacker.reconAboard) or (type(defender)=='table' and defender.reconAboard)) then return end
    if session and type(attacker) == 'table' and attacker.reconKnife and not squad.STEALTH.covert()
      and type(attacker.hthDamage) == 'number' then
      local base = attacker.hthDamage
      attacker.hthDamage = base * 2
      local ok, ret = pcall(native, attacker, defender, ...)
      attacker.hthDamage = base
      if not ok then error(ret, 0) end
      return ret
    end
    return native(attacker, defender, ...)
  end)

  -- ROE: the squad only fires when the rules allow it (squad.ROE)
  wrap('infantryVsInfantry', function(native, dude, ...)
    if session and type(dude)=='table' and HELI.aboard() then
      if dude.reconAboard then return end
      for _,t in ipairs(HELI.troops) do
        if t.id and t.id==dude.targetPointer then
          dude.targetPointer,dude.targetOpportunities,dude.aim=0,{},0
          if dude.state=='aim' or dude.state=='fire' then dude.state='idle' end
          return
        end
      end
    end
    if session and type(dude) == 'table' and dude.faction == 'allied' and (num(dude.playerControlled, 0) == 1 or dude.reconGuide) then
      -- a knife while covert: no hand-to-hand on his own (the right-click takedown instead)
      if dude.reconKnife and squad.STEALTH.covert() and type(convertedId) == 'function' then
        local idx = convertedId(dude.targetPointer)
        local t = idx and idx ~= -1 and player.deployedTroops[idx] or nil
        if t and type(t.x) == 'number' and (t.x - dude.x) ^ 2 + (t.y - dude.y) ^ 2 < 30 * 30 then
          dude.aim = 0
          if dude.state == 'aim' or dude.state == 'fire' then dude.state = 'idle' end
          return
        end
      end
      local okR, allowed = pcall(squad.ROE.allows, dude)
      if okR and not allowed then
        dude.aim = 0
        if dude.state == 'aim' or dude.state == 'fire' then dude.state = 'idle' end
        return
      end
    end
    return native(dude, ...)
  end)

  -- dead particles leave the list in one pass (see PERF)
  wrap('particleUpdate', function(native, ...)
    if not session then return native(...) end
    PERF.inUpdate = true
    local ok, err = pcall(native, ...)
    PERF.inUpdate = false
    PERF.compact(currentPlayer())
    pcall(squad.demoRoll)
    if not ok then error(err, 0) end
  end)

  -- explosions wreck the jungle
  -- a frag of the squad's (sprite 'frag'; the VC throw 'fragVc') goes off through fragBlast
  wrap('smokeBlast',function(native,x,y,...)
    if session then
      local p=currentPlayer()
      for _,t in ipairs(p.particles or {}) do
        if t.reconSquadSmoke and t.x==x and t.y==y then
          t.reconSquadSmoke=nil
          RADIO.COBRA.mark(x,y)
          if t.reconMark and t.reconMark==HELI.flight then
            t.reconMark=nil
            HELI.markSmoke(p,x,y)
          end
          break
        end
      end
    end
    return native(x,y,...)
  end)
  wrap('fragBlast', function(native, x, y, ...)
    local mine = false
    local p = session and currentPlayer()
    for _, t in ipairs(p and p.particles or {}) do
      if t.sprite == 'frag' and t.x == x and t.y == y then mine = true break end
    end
    R.soldierBlast = mine or nil
    local ok, ret = pcall(native, x, y, ...)
    R.soldierBlast = nil
    if not ok then error(ret, 0) end
    return ret
  end)
  -- a Ranger who dies drops none of his kit (grenades, smokes...)
  wrap('dropLoot', function(native, dude, ...)
    if session and type(dude) == 'table' then
      if dude.reconSkills then return end
      if dude.reconRPG then squad.VC.dropRPG(currentPlayer(),dude) end
    end
    return native(dude, ...)
  end)
  wrap('createExplosion', function(native, tag, x, y, ...)
    local t0 = love.timer.getTime()
    local ret = native(tag, x, y, ...)
    local t1 = love.timer.getTime()
    if session and type(x) == 'number' and type(y) == 'number' then pcall(squad.QRF.explosion, x, y) end
    if session and type(x) == 'number' and type(y) == 'number' and (R.soldierBlast or tag == 'reconV40' or tag == 'rifleGrenadeExplosion' or tag == 'tntExplosion') then
      pcall(squad.VC.blastAlert, currentPlayer(), x, y)
    end
    if session and JUNGLE.active then
      local okb, errb = pcall(JUNGLE.blast, currentPlayer(), x, y)
      if not okb then log('Jungle blast error: ' .. tostring(errb)) end
    end
    if session and type(x) == 'number' and type(y) == 'number' then
      if session.charges then
        local list=currentPlayer().explosions
        local e=list and list[#list]
        if e and e.x==x and e.y==y then squad.Orders.chain(x,y,num(e.blastRadius,0)) end
      end
      local okst, errst = pcall(squad.STRUCT.blast, currentPlayer(), x, y)
      if not okst then log('Structure blast error: ' .. tostring(errst)) end
    end
    local t2 = love.timer.getTime()
    if session then pcall(HITCH.explosion, tag, (t1 - t0) * 1000, (t2 - t1) * 1000) end
    if t2 - t0 > 0.03 then
      log(string.format('Slow explosion (%s): game %.0f ms, mod %.0f ms.', tostring(tag), (t1 - t0) * 1000, (t2 - t1) * 1000))
    end
    return ret
  end)

  -- jungle blocks line of sight (vanilla's lists stay empty on the test map)
  wrap('los', function(native, x1, x2, y1, y2, ...)
    if session and JUNGLE.active and type(x1) == 'number' and type(y2) == 'number'
      and not RADIO.spectreShell and JUNGLE.blocks(x1, y1, x2, y2) then return false end
    return native(x1, x2, y1, y2, ...)
  end)
  for _, name in ipairs({ 'los2', 'los3' }) do
    wrap(name, function(native, shooter, target, ...)
      if session and type(shooter)=='table' and shooter.reconGunner then return false end
      if session and ((type(shooter)=='table' and shooter.reconAboard) or (type(target)=='table' and target.reconAboard)) then return false end
      if session and JUNGLE.active and type(shooter) == 'table' and type(target) == 'table'
        and type(shooter.x) == 'number' and type(target.x) == 'number'
        and JUNGLE.blocks(shooter.x, shooter.y, target.x, target.y,
          num(shooter.hawkEye, 0) > 0, num(target.onRock, 0) ~= 0) then
        return false
      end
      -- Hidden contacts are owned by the Recon scan, not the native per-frame scan.
      if session and session.started and type(shooter) == 'table' and shooter.reconSkills
        and shooter.faction == 'allied' and type(target) == 'table' and squad.VC.isUnit(target)
        and num(target.flagged, 0) <= 0 then return false end
      -- a VC only sees in front of him
      local vcLook = session and type(shooter) == 'table' and squad.VC.isUnit(shooter) and type(target) == 'table'
        and target.faction == 'allied' and type(target.x) == 'number'
      if vcLook and shooter.reconUnit=='daccong' and (not shooter.sapperSpent or shooter.volley) then return false end
      if vcLook and shooter.vc and shooter.vc.hiddenMedals and shooter.vc.hiddenMedals[target] then return false end
      if vcLook and not squad.VC.inCone(shooter, target.x, target.y) then return false end
      -- not alerted: he has to win his stealth roll first (squad.VC.brain)
      if vcLook and shooter.vc and shooter.vc.mode ~= 'fight' and num(R.tension, 0) <= 0
        and num(shooter.health, 0) > 0 then return false end
      local ret = native(shooter, target, ...)
      if vcLook and ret and R.mission and num(target.playerControlled, 0) == 1 then R.mission.squadSpotted = true end
      return ret
    end)
  end

  -- 1.0 puts its footer inside the table area. Replace only the home
  -- page and keep the native action handlers, options and intro.
  local menu = rawget(_G, 'MainMenu')
  if menu and menu.draw and menu.buttons and menu.keypressed then
    local draw, register, key = menu.draw, menu.buttons, menu.keypressed
    local footer = {{24, 'Quit', 'pause_yes'}, {1160, 'Mods', 'menu_mods'}}
    local function ownsHome() return onMainMenu() and deskReady() end
    menu.buttons = function(...)
      if not ownsHome() then return register(...) end
      player.brutalityWarn = 1
      if desk.screen or desk.notice then return end
      for _, b in ipairs(footer) do
        buttons[#buttons+1] = Button.new(b[1], SCENE_H, 96, 48, b[3], 'active', true, '')
      end
    end
    menu.draw = function(...)
      if not ownsHome() then return draw(...) end
      local g = love.graphics
      g.push('all')
      g.origin()
      g.setScissor()
      g.setColor(0.13, 0.13, 0.11, 1)
      g.rectangle('fill', 0, 0, 1280, 720)
      if not desk.screen and not desk.notice then
        local x,y = love.mouse.getPosition()
        g.setFont(font(20))
        for _, b in ipairs(footer) do
          local hot = inRect(x,y,b[1],SCENE_H,96,48)
          g.setColor(1, hot and 0.76 or 0.94, hot and 0.35 or 0.8, 1)
          g.printf(b[2], b[1], SCENE_H + 11, 96, 'center')
        end
      end
      g.pop()
    end
    menu.keypressed = function(...)
      if ownsHome() then return true end
      return key(...)
    end
  end

  -- main menu: the table replaces the vanilla page-1 buttons; the bottom
  -- strip (Quit, QuarterMaster's mod buttons) stays. Our own screens take
  -- every click.
  wrap('buttonUpdateMenu', function(native, ...)
    local ret = native(...)
    if onMainMenu() and deskReady() and type(buttons) == 'table' then
      local keep = {}
      if not desk.screen then
        for _, b in ipairs(buttons) do
          if type(b) == 'table' and num(b.Y, 0) >= SCENE_H then keep[#keep + 1] = b end
        end
      end
      buttons = keep
    end
    return ret
  end)

  -- drop the map bar's click zone
  wrap('buttonEngine', function(native, ...)
    local ret = native(...)
    if session and type(buttons) == 'table' then
      for i = #buttons, 1, -1 do
        if buttons[i] and buttons[i].label == 'miniMap' then table.remove(buttons, i) end
      end
    end
    return ret
  end)

  -- selecting an already selected soldier's icon also centres vertically
  wrap('iconClick', function(native, idz, ...)
    if not session then return native(idz, ...) end
    local before = player.masterScreenx
    local ret = native(idz, ...)
    if player.masterScreenx ~= before and type(convertedId) == 'function' then
      local index = convertedId(idz)
      local dude = index ~= -1 and player.deployedTroops[index] or nil
      if dude then
        player.masterScreenx, player.masterScreeny = ZOOM.clampCam(dude.x - 640, dude.y - 360)
      end
    end
    return ret
  end)

  -- blank field: hide the vanilla start / German line sprites, and undo the
  -- HUD shift once the frame is drawn
  wrap('drawState0', function(native, ...)
    if not session then return native(...) end
    pcall(squad.AMMO.preDraw, currentPlayer())
    local okPin, pinSwap = pcall(squad.VC.hidePinnedGuns, currentPlayer())
    local okCarry, carriers = pcall(squad.MED.hideCarriers, currentPlayer())
    if okCarry then squad.MED.renderSwap=carriers end
    local ml, gl = missionLine, germanLine
    missionLine, germanLine = blank(), blank()
    hudShifted = false
    local p = currentPlayer()
    local gfx = love.graphics
    local translate = gfx.translate
    local zoomed = ZOOM.z ~= 1 and p ~= nil
    ZOOM.injected = false
    if zoomed then
      -- the world part of the frame: scaled about the screen middle
      gfx.translate = function(x, y, ...)
        if not ZOOM.injected and x == -p.screenx and y == -p.screeny then
          ZOOM.injected = true
          translate(640, 360)
          gfx.scale(ZOOM.z, ZOOM.z)
          translate(-640, -360)
        end
        return translate(x, y, ...)
      end
    end
    local sel = rawget(_G, 'selecting')
    if zoomed then selecting = false end           -- the box is drawn by the mod, at the real mouse
    local ok, err = pcall(ZOOM.inWorld, native, ...)
    if okPin and type(pinSwap) == 'table' then
      for _, sw in ipairs(pinSwap) do
        sw[1][sw[2]] = sw[3]
        if sw[2]=='improvedFaust' then sw[1].reconDrawRPG=nil end
      end
    end
    if squad.MED.renderSwap then
      squad.MED.showCarriers(squad.MED.renderSwap)
      squad.MED.renderSwap=nil
    end
    gfx.translate = translate
    if zoomed then selecting = sel end
    missionLine, germanLine = ml, gl
    endHudShift()
    ZOOM.injected = false
    if not ok then error(err, 0) end
    -- Finish the patrol UI on the same target as the battlefield, before
    -- any external draw wrappers regain control.
    if session and R.drawPatrol then R.drawPatrol(p) end
  end)

  local write = love.filesystem and love.filesystem.write
  local store = rawget(_G, 'ProfileStore')
  if store and type(store.save) == 'function' then
    -- 1.0 verifies the serialized bytes, including its pending file. Never
    -- rewrite them in filesystem.write or commit the temporary field profile.
    local save = store.save
    store.save = function(slot, profile, ...)
      if session and profile == currentPlayer() then return true end
      if type(profile) ~= 'table' or profile ~= squad.SAVE.bound then
        return save(slot, profile, ...)
      end
      if not squad.SAVE.save('with the game save') then return false end
      local fields = squad.SAVE.gather(profile)
      for k in pairs(fields) do profile[k] = nil end
      local ok, result, reason = pcall(save, slot, profile, ...)
      for k, v in pairs(fields) do profile[k] = v end
      if not ok then error(result, 0) end
      return result, reason
    end
  elseif write then
    local saves = { ['saveMNB2.lua'] = true, ['saveMNB3.lua'] = true, ['backUp.lua'] = true }
    squad.SAVE.rawWrite = write
    love.filesystem.write = function(filename, data, ...)
      if session and saves[filename] then return true end
      if saves[filename] and type(data) == 'string' then
        -- Recon's fields go to reconSave.lua, not into the game's save (campaign/save.lua)
        local okS, clean = pcall(squad.SAVE.gameSave, filename, data)
        if okS and type(clean) == 'string' then data = clean end
      end
      return write(filename, data, ...)
    end
  end
  local quit = love.quit
  love.quit = function(...)
    if session then leave() end
    pcall(squad.SAVE.save, 'quit')
    if quit then return quit(...) end
  end
  -- hitch log, garbage collection pacing, indexed ground checks (core/hitch.lua)
  local okH, errH = pcall(function()
    HITCH.indexGround()
    HITCH.indexPoints()
    HITCH.install()
  end)
  if not okH then log('Hitch tools not installed: ' .. tostring(errH)) end
end

