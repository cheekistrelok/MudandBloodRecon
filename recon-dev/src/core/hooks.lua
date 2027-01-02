--@export (none)
-- ---------------------------------------------------------------------------
-- LOVE callbacks
-- ---------------------------------------------------------------------------
local installed = false
love.run = function(...)
  local loop = oldRun(...)
  if installed or type(loop) ~= 'function' then return loop end
  installed = true

  local okw, errw = pcall(installWeapons)
  if not okw then log('Weapon install error: ' .. tostring(errw)) end
  local ok, err = pcall(install)
  if not ok then log('Install error: ' .. tostring(err)) end
  local okU, errU = pcall(squad.greenUniforms)
  if not okU then log('Uniform recolour error: ' .. tostring(errU)) end
  local okC, errC = pcall(squad.STRUCT.prepareCraters)
  if not okC then log('Crater shading error: ' .. tostring(errC)) end
  local okV, errV = pcall(squad.VC.install)
  if not okV then log('Recon infantry install error: ' .. tostring(errV)) end

  local originalUpdate = love.update
  local originalDraw = love.draw
  local originalKeys = love.keypressed
  local originalPress = love.mousepressed
  local originalRelease = love.mousereleased

  love.update = function(dt, ...)
    if session and session.confirmLeave then return end
    local ret
    pcall(HITCH.frame, dt)
    local okSv, errSv = pcall(squad.SAVE.tick, dt)
    if not okSv and not squad.SAVE.warned then squad.SAVE.warned = true log('Recon save error: ' .. tostring(errSv)) end
    if session and not session.aborted then
      local p = currentPlayer()
      PERF.refillSmoke(dt or 0)
      if p then ZOOM.update(p, dt) end
      if originalUpdate then ret = ZOOM.inWorld(originalUpdate, dt, ...) end
    elseif not session and originalUpdate then
      ret = originalUpdate(dt, ...)
    end
    if session and session.confirmLeave then return ret end
    if messageTimer > 0 then messageTimer = math.max(0, messageTimer - (dt or 0)) end
    if R.note then
      R.note.t = R.note.t - (dt or 0)
      if R.note.t <= 0 then R.note = nil end
    end
    if pendingLeave then
      leave()
      if not session then pcall(squad.SAVE.save, 'mission over') end
    end
    if pendingStart then
      local prof = currentPlayer()
      local why = (onMainMenu() and prof) and squad.notReady(prof) or nil
      if why then
        pendingStart = false
        desk.notice = why
        playSound('paperSound')
      else
        start()
      end
    end
    squad.clearPromotions()
    if session then
      HELI.protect()
      squad.trackSpots(currentPlayer())
      local okT, errT = pcall(REPORT.track, currentPlayer(), dt)
      if not okT then log('Report tracking error: ' .. tostring(errT)) R.mission = nil end
    end
    local open = onMainMenu()
    if open then pcall(squad.syncWeapons, currentPlayer()) end
    if open then pcall(squad.MEMO.check, currentPlayer()) end
    if open and REPORT.pending and deskReady() then
      REPORT.cur, REPORT.pending, REPORT.sel = REPORT.pending, nil, nil
      desk.screen, desk.notice = 'report', nil
      playSound('paperGrab')
    end
    if open and desk.screen == 'report' then REPORT.update(dt or 0) end
    if open and not desk.screen and deskReady() then
      local p=currentPlayer()
      if squad.MEMO.reviewTour(p) then
        desk.screen,desk.notice,desk.tourPress='tour',nil,nil
        playSound('paperGrab')
      else
        squad.INTEL.resume(p)
      end
    end
    if open and desk.screen == 'killcard' then REPORT.kcUpdate(dt or 0) end
    if open and not desk.wasOpen then rollDesk() end
    if not open then desk.screen, desk.notice = nil, nil SQ.nameEdit = nil end
    if open and desk.screen == 'armory' then armory.update(dt or 0) end
    desk.wasOpen = open
    if session then
      local p = currentPlayer()
      if not p or p.gameState ~= 0 then
        leave()
      else
        p.ui_squadLostFade = 0   -- the test field stays open even if the squad is lost
        R.updateRiverSound(dt or 0)
        HELI.update(p, dt)
        if session.camera then squad.PHOTO.update(p,dt) end
        local okG, errG = pcall(HELI.updateGuns, p, dt)
        if not okG then log('Door gun error: ' .. tostring(errG)) HELI.guns = nil end
        JUNGLE.update(p, dt)
        PERF.frame = PERF.frame + 1
        -- the game parks a gibbed soldier at (10000, 10000): on this map that is
        -- inside the field, so his remains would show there
        for _, t in ipairs(p.deployedTroops or {}) do
          if t.x == 10000 and t.y == 10000 and num(t.dead, 0) ~= 0 then t.x, t.y = -5000, -5000 end
        end
        local okDb, errDb = pcall(JUNGLE.updateDebris, dt)
        if not okDb then log('Debris error: ' .. tostring(errDb)) JUNGLE.flying = {} end
        RADIO.update(p, dt)
        WEATHER.update(p, dt)
        CLOCK.update(p, dt)
        if session.started then
          if session.scoutOrders or session.guides then
            local okGuide,errGuide=pcall(squad.Guides.update,p,dt)
            if not okGuide then log('Defector error: '..tostring(errGuide)) session.scoutOrders=nil session.guides=nil end
          end
          local okSpot, errSpot = pcall(squad.SPOT.update, p, dt)
          if not okSpot then log('Spot update error: ' .. tostring(errSpot)) end
        end
        local okVC, errVC = pcall(squad.VC.update, p, dt)
        if not okVC then log('VC update error: ' .. tostring(errVC)) end
        local okQ, errQ = pcall(squad.QRF.update, p, dt)
        if not okQ then log('QRF error: ' .. tostring(errQ)) end
        local okTr, errTr = pcall(squad.TRAPS.update, p, dt)
        if not okTr then log('Booby trap error: ' .. tostring(errTr)) end
        local okMd, errMd = pcall(squad.MED.update, p, dt)
        if not okMd then log('Medical error: ' .. tostring(errMd)) end
        squad.Orders.update(dt)
        local okVu, errVu = pcall(squad.VILLAGE.update, p, dt)
        if not okVu then log('Village error: ' .. tostring(errVu)) end
        local okHv, errHv = pcall(squad.HVT.update, p, dt)
        if not okHv then log('HVT error: ' .. tostring(errHv)) end
        local okSu, errSu = pcall(squad.STRUCT.update, p, dt)
        if not okSu then log('Structure error: ' .. tostring(errSu)) squad.STRUCT.queue = {} end
        if session.started then squad.OPS.update(p,dt) end
        HELI.protect()
        PERF.purgeExplosions(p,dt)
        squad.checkMissionOver(dt)
      end
    end
    pcall(HITCH.updateDone)
    pcall(HITCH.gc)
    return ret
  end

  -- Handle number-row scancodes on alternate layouts and keypad digits.
  local function groupKey(key,scan)
    if key=='5' or key=='6' then return key end
    if key=='kp5' or scan=='5' then return '5' end
    if key=='kp6' or scan=='6' then return '6' end
  end

  love.keypressed = function(key, ...)
    if session and session.confirmLeave then
      if key=='escape' then R.leaveDecision('stay') end
      return
    end
    if SQ.nameEdit and onMainMenu() then squad.nameKey(key) return end
    if desk.notice and onMainMenu() then
      if key == 'escape' or key == 'return' or key == 'space' then desk.notice = nil end
      return
    end
    if desk.screen=='tour' and onMainMenu() then return end
    if desk.screen and onMainMenu() then
      if key == 'escape' then
        local close = true
        if desk.screen == 'armory' then close = armory.escape() end
        if desk.screen == 'intel' and squad.INTEL.dossier then squad.INTEL.dossier, close = nil, false end
        if desk.screen == 'squad' then close = squad.escape() end
        if desk.screen == 'career' and SQ.resetAsk then SQ.resetAsk, close = nil, false end
        local nextScreen
        if desk.screen == 'report' then
          local r = REPORT.escape()
          if r == 'card' then nextScreen, close = 'killcard', false elseif not r then close = false end
        elseif desk.screen == 'killcard' then close = REPORT.kcEscape() end
        if nextScreen then desk.screen = nextScreen playSound('paperGrab') end
        if close then desk.screen = nil end
      end
      return
    end
    if session and R.debugOpen() then              -- the debug menu has the keys
      if originalKeys then return originalKeys(key, ...) end
      return
    end
    if session and num(changeName,0)==0 then
      key=groupKey(key,...) or key
      if key=='5' or key=='6' or key=='7' then
        if key~='7' and not select(2,...) and pause~=1 and session.started and not RADIO.FAST.aiming() then
          squad.Orders.group(currentPlayer(),key=='6')
        end
        return
      end
      if session.formation or session.scatter or session.c4Aim then
        if key=='escape' or key=='backspace' then squad.Orders.cancel() return end
        if key=='p' or key:match('^[1-4]$') or squad.MED.KEYS[key]
          or (squad.ITEM_KEYS[key] and key~='x') then squad.Orders.cancel() end
      end
      if (key=='x' or key=='v') and select(2,...) then return end
    end
    if session and session.camera then
      if key=='escape' or key=='p' then session.camera=nil return end
      if squad.ITEM_KEYS[key] or squad.MED.KEYS[key] then session.camera=nil end
    end
    if session and key=='p' and num(changeName,0)==0 then
      if pause~=1 and session.started and not RADIO.FAST.aiming() then
        squad.PHOTO.arm(currentPlayer())
      end
      return
    end
    if session and RADIO.FAST.aiming() then
      if key=='escape' then RADIO.FAST.abort(true) return end
      if key=='m' or key=='r' or squad.ITEM_KEYS[key] then return end
    end
    if session and key == 'escape' and squad.MED.cancel() then return end
    if session and squad.MED.KEYS[key] and num(changeName, 0) == 0 then
      if squad.MED.arm(currentPlayer(), key) then return end
    end
    if session and RADIO.open and key == 'escape' then
      if RADIO.logOpen then RADIO.logOpen = false else RADIO.open = false end
      return
    end
    if session and key == 'r' and num(changeName, 0) == 0 then
      local p = currentPlayer()
      if p then RADIO.toggle(p) end
      return
    end
    if session and squad.ITEM_KEYS[key] and num(changeName, 0) == 0 then
      if squad.useItem(currentPlayer(), key) then return end
    end
    -- debug: the Huey on the map goes down (field/heli_crash)
    if session and key == 'k' and num(changeName, 0) == 0 then
      local okK, down = pcall(HELI.goDown, currentPlayer(), 'K key')
      if okK and not down then toast('No Huey on the map.') end
      return
    end
    if session and key == 'm' and num(changeName, 0) == 0 then
      R.mapOpen = not R.mapOpen
      playSound(R.mapOpen and 'mapClick' or 'weaponInspect1')
      return
    end
    local ret
    if originalKeys then
      if session then ret = ZOOM.inWorld(originalKeys, key, ...) else ret = originalKeys(key, ...) end
    end
    if session and key == 'f9' then
      local p = currentPlayer()
      local cue = p and type(p.textCue) == 'table' and p.textCue[#p.textCue]
      if type(cue) == 'table' then cue.y = num(p.screeny, 0) + 300 end
      if p then JUNGLE.lastWin = nil end
    end
    if session and num(changeName, 0) == 0 and type(key) == 'string' and key:match('^%d$') then
      local now = love.timer.getTime()
      if lastTapKey == key and now - lastTapTime <= R.DOUBLE_TAP then
        R.centreOnSoldier(tonumber(key))
        lastTapKey = nil
      else
        lastTapKey, lastTapTime = key, now
      end
    end
    return ret
  end

  -- Native portraits occupy screen coordinates even when the world is zoomed.
  local function portraitAt(p,x,y)
    if not p or showFaces~=1 or y<670 or y>=710 or x%60>=40 then return end
    local slot=math.floor(x/60)
    if slot<1 then return end
    local n=0
    for i,s in ipairs(p.deployedTroops) do
      if s.playerControlled==1 then
        n=n+1
        if n==slot then return i,n end
      end
    end
  end

  local function dropPortrait(x,y)
    local p=currentPlayer()
    local drag=session.portraitDrag
    session.portraitDrag=nil
    dragingIcon,mouseOverIconId,mouseDropIconId,iconOn=0,0,0,0
    if pause==1 or session.confirmLeave or R.debugOpen() then return end
    local dest,slot=portraitAt(p,x,y)
    if not dest or p.deployedTroops[drag.index]~=drag.soldier or drag.soldier.playerControlled~=1 then
      playSound('iconBad')
      return
    end
    -- Match vanilla's swap. Keep each soldier's kit and report reference intact.
    local troops=p.deployedTroops
    local other=troops[dest]
    troops[drag.index],troops[dest]=other,drag.soldier
    other.shortcut,drag.soldier.shortcut=drag.slot,slot
    lastTapKey=nil
    playSound('iconGood')
  end

  local function onPress(mx, my, button, ...)
    if session and session.confirmLeave then
      session.leavePress=button==1 and R.leaveChoice(mx,my) or nil
      return true
    end
    if session and pause==1 then return false end
    if desk.notice and onMainMenu() then
      captured[button] = true
      return true
    end

    if onMainMenu() and deskReady() then
      if desk.screen or my < SCENE_H then
        captured[button] = true
        if button==1 then
          desk.deckPress=nil
          if desk.screen=='tour' then
            desk.tourPress=squad.MEMO.tourHit(mx,my)
          elseif desk.screen=='deck' then
            desk.deckPress=squad.DECK.at(currentPlayer(),mx,my)
          elseif not desk.screen and squad.DECK.hit(mx,my) then
            desk.deckPress='open'
            desk.pressed=nil
            return true
          end
        end
        desk.pressed = (button == 1 and not desk.screen) and deskItemAt(mx, my) or nil
        if button == 1 and desk.screen == 'squad' then squad.press(mx, my) end
        if button == 1 and desk.screen == 'armory' then armory.pressAt(mx, my) end
        return true
      end
    elseif onMainMenu() and button == 1 and inRect(mx, my, MENU_BTN.x, MENU_BTN.y, MENU_BTN.w, MENU_BTN.h) then
      captured[button] = true
      return true
    end
    -- Panels own their rectangles. All exposed terrain still accepts orders.
    if session and RADIO.open then
      local hit = RADIO.hitAt(mx, my)
      if hit then
        captured[button] = true
        RADIO.press = hit
        return true
      end
    end
    if session and R.mapOpen and inRect(mx, my, MAP.px, MAP.py, MAP.pw, MAP.ph) then
      captured[button] = true
      -- a click on the map moves the camera there
      if button == 1 and inRect(mx, my, MAP.gx, MAP.gy, MAP.size, MAP.size) then
        local p = currentPlayer()
        local wx = (mx - MAP.gx) / MAP.size * R.mapW
        local wy = (my - MAP.gy) / MAP.size * R.mapH
        p.masterScreenx, p.masterScreeny = ZOOM.clampCam(wx - 640, wy - 360)
        p.screenx, p.screeny = p.masterScreenx, p.masterScreeny
        xmomentum, ymomentum = 0, 0
        playSound('mapClick')
      end
      return true
    end
    if session and button==2 then
      local p=currentPlayer()
      local index,slot=portraitAt(p,mx,my)
      if index then
        session.portraitDrag={index=index,slot=slot,soldier=p.deployedTroops[index]}
        selecting,dragingIcon,mouseOverIconId,mouseDropIconId=false,1,index,0
        for _,s in ipairs(p.deployedTroops) do s.selected=false end
        playSound('iconSlide')
        return true
      end
    end
    if session and not RADIO.FAST.aiming()
      and squad.Orders.click(currentPlayer(),mx,my,button) then
      captured[button]=true
      return true
    end
    if session and button==1 and squad.PHOTO.hit(mx,my) then
      squad.Orders.cancel()
      captured[button]=true
      squad.PHOTO.arm(currentPlayer())
      return true
    end
    if session and session.camera and (button==1 or button==2) then
      captured[button]=true
      squad.PHOTO.click(currentPlayer(),mx,my,button)
      return true
    end
    if session and RADIO.FAST.aiming() and (button==1 or button==2) then
      captured[button]=true
      RADIO.FAST.click(currentPlayer(),mx,my,button)
      return true
    end
    -- a knife takedown (right-click, anywhere)
    -- right click: an armed medical item is put away
    if session and button == 2 and squad.MED.cancel() then
      captured[button] = true
      return true
    end
    if session and button == 2 and not R.mapOpen then
      local okK, hitK = pcall(squad.KNIFE.click, currentPlayer())
      if not okK then log('Knife click error: '..tostring(hitK)) end
      if okK and hitK then
        captured[button] = true
        return true
      end
    end
    -- the ROE selector
    if session and button == 1 then
      local okR, hitR = pcall(squad.ROE.click, currentPlayer(), mx, my)
      if okR and hitR then
        captured[button] = true
        return true
      end
      local okD, hitD = pcall(squad.TRAPS.click, currentPlayer(), mx, my)
      local okMc, hitMc = pcall(squad.MED.click, currentPlayer(), mx, my)
      if not okMc then log('Medical click error: ' .. tostring(hitMc)) end
      local okV, hitV = false, false
      if not (okMc and hitMc) then okV, hitV = pcall(squad.VILLAGE.click, currentPlayer(), mx, my) end
      if (okD and hitD) or (okMc and hitMc) or (okV and hitV) or squad.SPOT.click(currentPlayer(), mx, my) then
        captured[button] = true
        return true
      end
      -- a footprint: conceal it
      local p = currentPlayer()
      local okT, hit = pcall(squad.VC.clickTrack, p, mx, my)
      if okT and hit then
        captured[button] = true
        return true
      end
    end
    return false
  end

  local function onRelease(mx, my, button, ...)
    if session and button==2 and session.portraitDrag then
      dropPortrait(mx,my)
      return true
    end
    if session and session.confirmLeave then
      local choice=R.leaveChoice(mx,my)
      if button==1 and choice and choice==session.leavePress then R.leaveDecision(choice) end
      session.leavePress=nil
      return true
    end
    if session and RADIO.press and captured[button] then
      captured[button] = nil
      local hit = RADIO.hitAt(mx, my)
      if button == 1 and hit == RADIO.press then RADIO.click(currentPlayer(), hit) end
      RADIO.press = nil
      return true
    end
    if desk.notice and captured[button] then
      captured[button] = nil
      if button == 1 then
        desk.notice = nil
        playSound('paperGrab')
      end
      return true
    end
    if captured[button] then
      captured[button] = nil
      if onMainMenu() and deskReady() then
        if button==1 and desk.screen=='tour' then
          if desk.tourPress and squad.MEMO.tourHit(mx,my) then squad.MEMO.acknowledgeTour(currentPlayer()) end
          desk.tourPress=nil
        elseif button==1 and desk.screen=='deck' then
          local hit=squad.DECK.at(currentPlayer(),mx,my)
          if hit and hit==desk.deckPress then squad.DECK.click(currentPlayer(),hit) end
          desk.deckPress=nil
        elseif button==1 and not desk.screen and desk.deckPress=='open' then
          desk.deckPress=nil
          if squad.DECK.hit(mx,my) then
            squad.DECK.tab,squad.DECK.page=1,1
            desk.screen='deck'
            playSound('paperGrab')
          end
        elseif button == 1 and desk.screen == 'squad' then
          if squad.release(mx, my) then desk.screen = nil end
        elseif button == 1 and desk.screen == 'armory' then
          if armory.releaseAt(mx, my) then desk.screen = nil playSound('paperGrab') end
        elseif button == 1 and desk.screen == 'career' then
          local cl = FOLDER.close
          local nr = SQ.nameRect
          if SQ.nameEdit then squad.endNameEdit(true) end
          if squad.resetClick(mx, my) then
            -- (Reset profile and its confirmation)
          elseif inRect(mx, my, cl.x, cl.y, cl.w, cl.h) then
            desk.screen = nil
            playSound('paperGrab')
          elseif nr and inRect(mx, my, nr[1], nr[2], nr[3], nr[4]) then
            SQ.nameEdit = squad.career(currentPlayer()).name
            playSound('paperSound')
          end
        elseif button == 1 and desk.screen == 'report' then
          local r = REPORT.click(mx, my)
          if r == 'close' then
            desk.screen = nil
            playSound('paperGrab')
          elseif r == 'card' then
            desk.screen = 'killcard'
            playSound('paperGrab')
          end
        elseif button == 1 and desk.screen == 'memo' then
          local okM, done = pcall(squad.MEMO.click, currentPlayer(), mx, my)
          if not okM then log('Memo error: ' .. tostring(done)) done = true end
          if done then desk.screen = nil end
        elseif button == 1 and desk.screen == 'intel' then
          squad.INTEL.click(currentPlayer(), mx, my)
        elseif button == 1 and desk.screen == 'killcard' then
          if REPORT.kcClick(mx, my) then
            desk.screen = nil
            playSound('paperGrab')
          end
        elseif button == 1 and desk.screen == 'deploy' then
          local r = squad.deployClick(mx, my)
          if r == 'close' then
            desk.screen = nil
            playSound('paperGrab')
          elseif r == 'start' then
            desk.screen = nil
            playSound('mapClick')
            pendingStart = true   -- started on the next update, outside the click
          end
        elseif button == 1 and desk.screen then
          if inRect(mx, my, BACK_BTN.x, BACK_BTN.y, BACK_BTN.w, BACK_BTN.h) then
            desk.screen = nil
            playSound('paperGrab')
          end
        elseif button == 1 and desk.pressed and deskItemAt(mx, my) == desk.pressed then
          deskAction(desk.pressed)
        end
        desk.pressed = nil
        return true
      end
      if onMainMenu() and button == 1 and inRect(mx, my, MENU_BTN.x, MENU_BTN.y, MENU_BTN.w, MENU_BTN.h) then
        playSound('weaponInspect' .. math.random(1, 5))
        pendingStart = true   -- started on the next update, outside the click
      end
      return true
    end
    return false
  end

  -- Clicks are taken at the event-handler level (love.handlers), which the
  -- game loop calls before love.mousepressed. A mod or loader that later
  -- replaces love.mousepressed without chaining can't bypass the table.
  local handlers = love.handlers
  -- Dispatch patrol toggles once, even if another mod replaces keypressed.
  local patrolKey = love.keypressed
  if handlers and handlers.keypressed then
    local dispatch = handlers.keypressed
    handlers.keypressed = function(key, scancode, repeated, ...)
      if session and not R.debugOpen() and (key == 'm' or key == 'r' or groupKey(key,scancode)
        or key=='p' or key=='k' or squad.ITEM_KEYS[key] or squad.MED.KEYS[key] or session.confirmLeave) then
        if not repeated then return patrolKey(key, scancode, repeated, ...) end
        return
      end
      return dispatch(key, scancode, repeated, ...)
    end
  end
  if handlers and handlers.wheelmoved then
    local hw = handlers.wheelmoved
    handlers.wheelmoved = function(dx, dy, ...)
      if session and session.confirmLeave then return end
      if R.debugOpen() then return hw(dx, dy, ...) end     -- Cheeki's debug menu is in front
      if session and RADIO.open and RADIO.logOpen then
        local x,y=love.mouse.getPosition()
        if math.abs(x-640)<=168*RADIO.S and math.abs(y-360)<=138*RADIO.S then
          RADIO.scrollLog(dy or 0)
          return
        end
      end
      if onMainMenu() and desk.screen == 'armory' then armory.wheel(dy or 0) return end
      if session then
        local mx, my = love.mouse.getPosition()
        ZOOM.wheel(dy or 0, mx, my)
        return
      end
      return hw(dx, dy, ...)
    end
  end
  if handlers and handlers.mousepressed and handlers.mousereleased then
    local hp, hr = handlers.mousepressed, handlers.mousereleased
    -- on the zoomed map, vanilla gets the position the zoomed view stands for
    local function toGame(fn, mx, my, button, ...)
      if session and ZOOM.z ~= 1 and not R.debugOpen() then
        ZOOM.gen = ZOOM.gen + 1
        if not ZOOM.overHud(mx, my) then
          local vx, vy = ZOOM.toVanilla(mx, my)
          return ZOOM.inWorld(fn, vx, vy, button, ...)
        end
      end
      return fn(mx, my, button, ...)
    end
    handlers.mousepressed = function(mx, my, button, ...)
      if R.debugOpen() then return hp(mx, my, button, ...) end   -- the debug menu takes the click
      if onPress(mx, my, button, ...) then return end
      if button == 1 then ZOOM.selRaw = { mx, my } end
      return toGame(hp, mx, my, button, ...)
    end
    handlers.mousereleased = function(mx, my, button, ...)
      if R.debugOpen() then
        if session and button==2 and session.portraitDrag then dropPortrait(mx,my) end
        return hr(mx, my, button, ...)
      end
      if onRelease(mx, my, button, ...) then return end
      return toGame(hr, mx, my, button, ...)
    end
  else
    love.mousepressed = function(mx, my, button, ...)
      if onPress(mx, my, button, ...) then return end
      if originalPress then return originalPress(mx, my, button, ...) end
    end
    love.mousereleased = function(mx, my, button, ...)
      if onRelease(mx, my, button, ...) then return end
      if originalRelease then return originalRelease(mx, my, button, ...) end
    end
  end

  function R.drawPatrol(p)
    R.patrolDrawn = true
    local g = love.graphics
    g.push('all')
    g.origin()
    g.setScissor()
    g.setShader()
    g.setBlendMode('alpha')
    g.setColor(1,1,1,1)
    if g.setStencilTest then g.setStencilTest() end
    if g.setColorMask then g.setColorMask(true,true,true,true) end
    if ZOOM.z ~= 1 and rawget(_G, 'selecting') and ZOOM.selRaw and love.mouse.isDown(1) then
      local mx, my = love.mouse.getPosition()
      g.setColor(0, 150 / 255, 0, 1)
      g.rectangle('line', ZOOM.selRaw[1], ZOOM.selRaw[2], mx - ZOOM.selRaw[1], my - ZOOM.selRaw[2])
    end
    if RADIO.air then RADIO.FAST.fly(g) end
    drawSessionHud(g, p)
    -- search results (R.topNote), at the top of the screen
    if R.note and not R.debugOpen() then
      g.setFont(font(16))
      outlinedText(g, R.note.text, 190, 56, 900, 'center', 0.98, 0.88, 0.57, math.min(1, R.note.t * 2))
    end
    if not R.debugOpen() then                  -- (not over Cheeki's debug menu)
      local okMh, overMed = pcall(squad.MED.hud, g, p)
      if squad.Orders.hud(g,p) or (okMh and overMed) then
      elseif not squad.EnemyTracks.hud(g, p) then
        local okHh, overH = pcall(squad.HVT.hud, g, p, love.mouse.getPosition())
        local okSh, overStruct = true, okHh and overH
        if not overStruct then okSh, overStruct = pcall(squad.BTR.hud,g,p,love.mouse.getPosition()) end
        if not overStruct then okSh, overStruct = pcall(squad.STRUCT.hud, g, p) end
        if not (okSh and overStruct) then pcall(squad.VC.drawHud, g, p) end
      end
      squad.KNIFE.hud(g,p)
      if session.camera and pause~=1 then squad.PHOTO.draw(g,p) end
      if R.mapOpen then drawMap(g, p) end
      local okr, errr = pcall(RADIO.draw, g, p)
      if not okr then log('Radio draw error: ' .. tostring(errr)) RADIO.open = false end
      if RADIO.air then RADIO.FAST.draw(g,p) end
    end
    if session.confirmLeave then R.leaveWarning(g) end
    g.pop()
  end

  love.draw = function(...)
    R.frame = num(R.frame, 0) + 1
    local drawT0 = love.timer.getTime()
    R.patrolDrawn = false
    if originalDraw then originalDraw(...) end
    local g = love.graphics
    g.push('all')
    g.origin()
    g.setScissor()
    local p = currentPlayer()
    if session and p then
      if not R.patrolDrawn then R.drawPatrol(p) end
    elseif onMainMenu() then
      if deskReady() then
        if desk.screen == 'squad' then squad.draw(g)
        elseif desk.screen == 'deploy' then squad.drawDeploy(g)
        elseif desk.screen == 'career' then squad.drawCareer(g)
        elseif desk.screen == 'report' then
          local okD, errD = pcall(REPORT.draw, g)
          if not okD then log('Report draw error: ' .. tostring(errD)) desk.screen = nil end
        elseif desk.screen == 'armory' then armory.draw(g)
        elseif desk.screen == 'tour' then squad.MEMO.draw(g,currentPlayer(),true)
        elseif desk.screen == 'memo' then
          local okM, errM = pcall(squad.MEMO.draw, g, currentPlayer())
          if not okM then log('Memo draw error: ' .. tostring(errM)) desk.screen = nil end
        elseif desk.screen=='deck' then squad.DECK.draw(g,currentPlayer())
        elseif desk.screen == 'intel' then squad.INTEL.draw(g, currentPlayer())
        elseif desk.screen == 'killcard' then
          local okK, errK = pcall(REPORT.kcDraw, g)
          if not okK then log('Kill card draw error: ' .. tostring(errK)) desk.screen = nil end
        elseif desk.screen then drawScreen(g) else drawDesk(g) end
      else
        drawMenuButton(g)   -- fallback if the table art did not load
      end
      if desk.notice then squad.drawNotice(g, desk.notice) end
    end
    if message and messageTimer > 0 then
      g.setFont(font(14))
      outlinedText(g, message, 10, 690, 1260, 'center', 0.98, 0.88, 0.57, 1)
    end
    g.pop()
    if session then
      pcall(HITCH.drawWarm)
      HITCH.drawTime(love.timer.getTime() - drawT0)
    end
  end

  log('v0.78.0 installed: commander\'s table main menu (table art ' .. (deskReady() and 'loaded' or 'MISSING, using the fallback button') .. ').')
  return loop
end
