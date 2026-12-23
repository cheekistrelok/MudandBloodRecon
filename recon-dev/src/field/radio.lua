--@export (none)
-- ---------------------------------------------------------------------------
-- Radio (R in the field), as in the old Recon flash game: assets/sprites/
-- reconRadio_* (the flash radio's panel, switches, channel icons, battery
-- light, log sheet and channel lists). Needs a radio on a living soldier,
-- or a living soldier next to the body of one who carried it.
--   light (top left) ...... battery: green 50-100 %, yellow 25-49, red 0-24;
--                           mouse over for the %; -1 % a call (-2 on high)
--   log (top right) ....... the whole conversation on a sheet of paper
--   left switch ........... power: normal / high (+10 % to get through, 2 % a call)
--   right switch .......... off / on / retransmit (automatic relay)
--   knobs (by the middle) . channel left / right (TOC, Hueys, Spectre, Bird
--                           dog, Fast air)
-- A call gets through 50 % of the time, +/-10 for the mission's radio
-- signal, +5 % per level of Comms (the best living radio carrier), +10 on
-- high power.
-- ---------------------------------------------------------------------------
RADIO.S = 1.5                                  -- right side of the screen (the M map is on the left)
RADIO.X, RADIO.Y = 1280 - math.ceil(289 * 1.5) - 16, 44
RADIO.channels = {
  { name = 'TOC', icon = 'reconRadio_chan1', head = 'reconRadio_tocHead', options = {
    { img = 'reconRadio_tocCheck', text = 'Radio check', call = 'check' },
    { text = 'Send SITREP', call = 'sitrep' },
    { img = 'reconRadio_tocContact', text = 'Send contact report', call = 'contact' } } },
  { name = 'Hueys', icon = 'reconRadio_chan2', head = 'reconRadio_hueyHead', options = {
    { img = 'reconRadio_hueyDust', text = 'Request a dust off at the main LZ', call = 'dustoff' },
    { img = 'reconRadio_hueyMedevac', text = 'Request a medevac at the main LZ', call = 'medevac' } } },
  -- AC-130 Spectre: its list is made from text (no flash art), see RADIO.opts
  { name = 'Spectre', icon = 'reconRadio_chan3', spectre = true, options = {} },
  { name = 'Bird dog', icon = 'reconRadio_chanBirdDog', bird = true, options = {
    { text = 'Initiate low flyover', call = 'birddog' } } },
  { name='Fast air',icon='reconRadio_chan3',fast=true,options={
    {text='500 lb Mk 82 bomb drop',call='mk82',label='Mk 82'},
    {text='20mm cannon strafe',call='cannon',label='20mm cannon'},
    {text='Napalm',call='napalm',label='Napalm'}
  }},
  {name='Cobra',cobra=true,icon='reconRadio_chan3',options={
    {text='Request gunship support',call='cobra'}
  }},
}
RADIO.MODES = { 'Off', 'On', 'Retransmit' }

function RADIO.reset()
  RADIO.open, RADIO.logOpen = false, false
  RADIO.COBRA.reset()
  RADIO.cooldowns={}
  RADIO.rtxDrain=0
  RADIO.battery = 100
  RADIO.power = 'normal'
  RADIO.mode = 1
  RADIO.channel = 1
  RADIO.lines = {}
  RADIO.logCache, RADIO.logFirst = nil, nil
  RADIO.busy, RADIO.popup, RADIO.press = nil, nil, nil
  RADIO.successes = 0
  RADIO.air=nil
  RADIO.bird=nil
  RADIO.sp, RADIO.strike = {}, nil
  RADIO.t0 = love.timer.getTime()
end

-- ---- channel lists made from text (Spectre) -------------------------------
-- black capitals in the game's impact font, drawn small and scaled up like
-- the flash art
RADIO.textCache = {}
function RADIO.textArt(text)
  local c = RADIO.textCache[text]
  if c ~= nil then return c or nil end
  local ok, canvas = pcall(function()
    local f = inkFont(14)
    local w, h = f:getWidth(text) + 4, f:getHeight() + 2
    local cv = love.graphics.newCanvas(w, h)
    cv:setFilter('nearest', 'nearest')
    local g = love.graphics
    g.push('all')
    g.setCanvas(cv)
    g.clear(0, 0, 0, 0)
    g.origin()
    g.setFont(f)
    g.setColor(0.05, 0.05, 0.05, 1)
    g.print(text, 2, 1)
    g.pop()
    return cv
  end)
  RADIO.textCache[text] = ok and canvas or false
  return ok and canvas or nil
end

-- every channel's list is drawn in this text style (the flash list art is no
-- longer used)
function RADIO.headImage(ch)
  if ch.spectre then
    local sp = RADIO.sp or {}
    return RADIO.textArt(sp.stage == 'letter' and 'SPECTRE - GRID LETTER' or (sp.stage == 'number' and
      ('SPECTRE - GRID ' .. tostring(sp.letter) .. '?') or 'SPECTRE'))
  end
  return RADIO.textArt(string.upper(ch.name))
end

function RADIO.rowImage(o)
  return RADIO.textArt('- ' .. string.upper(o.text or ''))
end

-- the Spectre list: designate (a letter, then a number: two calls), request
function RADIO.canSecondary()
  return session and session.profile and squad.MEMO.playerRank(session.profile)>=4
end
function RADIO.opts(ch)
  if ch.name=='Hueys' and RADIO.canSecondary() then
    return {ch.options[1],ch.options[2],{text='Extract at secondary LZ',call='secondary'}}
  end
  if ch.name=='TOC' and squad.OPS and squad.OPS.main then
    local k=squad.OPS.main.kind
    if k=='relay' or k=='screen' then
      return {ch.options[1],ch.options[2],ch.options[3],k=='relay' and {text='Test RTX',call='testRTX'} or {text='Answer Query',call='query'}}
    end
  end
  if not ch.spectre then return ch.options end
  local sp = RADIO.sp or {}
  local list = {}
  if sp.stage == 'letter' then
    for i = 1, SECTORS do
      list[#list + 1] = { text = 'Letter ' .. ROW_NAMES[i], call = 'gridLetter', value = ROW_NAMES[i] }
    end
    list[#list + 1] = { text = 'Cancel', menu = 'cancel' }
  elseif sp.stage == 'number' then
    for i = 1, SECTORS do list[#list + 1] = { text = 'Number ' .. i, call = 'gridNumber', value = tostring(i) } end
    list[#list + 1] = { text = 'Cancel', menu = 'cancel' }
  else
    list[1] = { text = 'Designate coordinates' .. (sp.coords and (' (' .. sp.coords .. ')') or ''), menu = 'designate' }
    list[2] = { text = 'Request support', call = 'spectre' }
  end
  return list
end

function RADIO.menu(what)
  RADIO.sp = RADIO.sp or {}
  if what == 'designate' then
    RADIO.sp = { stage = 'letter' }               -- the old grid is dropped
  else
    RADIO.sp.stage, RADIO.sp.letter = nil, nil
  end
  playSound('weaponInspect' .. love.math.random(1, 5))
end

function RADIO.pick(list) return list[love.math.random(1, #list)] end

-- living squad members in a grid square
function RADIO.inGrid(p, grid)
  for _, s in ipairs(p.deployedTroops or {}) do
    if s.faction == 'allied' and num(s.playerControlled, 0) == 1 and num(s.dead, 0) == 0
      and type(s.x) == 'number' and not s.reconAboard and sectorName(s.x, s.y) == grid then return true end
  end
  return false
end

RADIO.SPECTRE_CALL = {
  'Spectre, this is Recon, requesting fire mission on grid %s, over.',
  'Spectre, Recon. Hostiles in grid %s, light it up, over.',
  'Spectre, Recon, we need you on grid %s. Bring the rain, over.',
  'Spectre, Recon, fire mission, grid %s, all you have, over.',
}
RADIO.SPECTRE_URGENT = {
  'WE ARE IN THE SHIT HERE, REQUESTING IMMEDIATE SPECTRE BOMBARDMENT ON %s, DANGER CLOSE!!!',
  "THEY'RE EVERYWHERE, HIT EM WITH EVERYTHING YOU GOT, GRID %s, DANGER CLOSE!!!",
  "SPECTRE, SPECTRE, WE'RE BEING OVERRUN IN %s! DROP IT ON OUR HEADS, DANGER CLOSE!!!",
  'FIRE MISSION %s, DANGER CLOSE, DANGER CLOSE! WE CAN SEE THEIR FACES, HURRY!!!',
}
RADIO.SPECTRE_ANSWER = {
  'Spectre: Roger Recon, rounds on %s in %d seconds, keep your heads down, out.',
  'Spectre: Copy fire mission %s. Time on target %d seconds, out.',
  'Spectre: Inbound, %d seconds to %s. Enjoy the show, out.',
  'Spectre: Good copy, %s. We are rolling in, %d seconds, out.',
}
RADIO.SPECTRE_ANSWER_URGENT = {
  'Spectre: Copy DANGER CLOSE on %s! Get as low as you can, rounds in %d seconds!',
  'Spectre: Roger, danger close %s, God help you down there. %d seconds!',
  'Spectre: We see your position, Recon! Hug the dirt, %s in %d seconds!',
}

function RADIO.spectreCall(p, opt)
  local sp = RADIO.sp or {}
  if opt.call == 'gridLetter' then
    return string.format(RADIO.pick({
      'Spectre, Recon. Grid letter %s, over.',
      'Spectre, this is Recon, designating, letter %s, how copy, over.',
      'Spectre, Recon, first coordinate %s, I say again %s, over.',
    }), opt.value, opt.value)
  elseif opt.call == 'gridNumber' then
    return string.format(RADIO.pick({
      'Spectre, Recon. Number %s, over.',
      'Spectre, Recon, second coordinate %s, over.',
      'Spectre, this is Recon, number %s, I say again %s, over.',
    }), opt.value, opt.value)
  end
  if not sp.coords then return 'Spectre, this is Recon, requesting fire support, over.' end
  if RADIO.inGrid(p, sp.coords) then return string.format(RADIO.pick(RADIO.SPECTRE_URGENT), sp.coords) end
  return string.format(RADIO.pick(RADIO.SPECTRE_CALL), sp.coords)
end

-- a call on the Spectre channel got through (or not)
function RADIO.spectreResolve(p, b)
  local sp = RADIO.sp or {}
  RADIO.sp = sp
  local c = b.opt.call
  if not b.ok then
    if c == 'gridLetter' or c == 'gridNumber' then
      sp.stage, sp.letter = nil, nil
      return ' (coordinates not received: designate them again)'
    end
    return ''
  end
  if c == 'gridLetter' then
    sp.letter, sp.stage = b.opt.value, 'number'
    RADIO.answer(string.format(RADIO.pick({
      'Spectre: Recon, copy letter %s. Send the number, over.',
      'Spectre: Good copy on %s, go ahead with the number, over.',
    }), b.opt.value))
  elseif c == 'gridNumber' then
    sp.coords, sp.stage, sp.letter = tostring(sp.letter) .. b.opt.value, nil, nil
    RADIO.answer(string.format(RADIO.pick({
      'Spectre: Recon, grid %s locked in. Call it when you are ready, out.',
      'Spectre: Copy grid %s. Standing by, out.',
      'Spectre: %s, roger. Guns are hot, waiting on you, out.',
    }), sp.coords))
  elseif c == 'spectre' then
    if RADIO.strike then
      RADIO.answer('Spectre: Negative Recon, we are still working the last grid, out.')
      return
    end
    local delay = love.math.random(5, 10)
    local danger = RADIO.inGrid(p, sp.coords)
    local col = tonumber(sp.coords:sub(2)) or 1
    local row = 1
    for i = 1, SECTORS do if ROW_NAMES[i] == sp.coords:sub(1, 1) then row = i end end
    local size = R.mapW / SECTORS
    if R.mission then R.mission.supportCalls = num(R.mission.supportCalls, 0) + 1 end   -- (memos: overuse of support)
    RADIO.strike = { t = delay, rounds = 90, acc = 0, x0 = (col - 1) * size, y0 = (row - 1) * (R.mapH / SECTORS),
      w = size, h = R.mapH / SECTORS, grid = sp.coords }
    local fmt = RADIO.pick(danger and RADIO.SPECTRE_ANSWER_URGENT or RADIO.SPECTRE_ANSWER):gsub(', out%.$','.')..RADIO.turnaround('spectre')
    if fmt:find('%%d seconds to') then
      RADIO.answer(string.format(fmt, delay, sp.coords))
    else
      RADIO.answer(string.format(fmt, sp.coords, delay))
    end
  end
end

RADIO.SPECTRE_FRAG = 1.2               -- Spectre shells: fragment damage x1.2, not stopped by trees (see the exploDamageCheck and los hooks)
-- the bombardment: about 9 explosions a second for 10 seconds over the grid
-- square, big and small. Near the squad a shell is aimed elsewhere 4 times
-- out of 5 (a few still land close: danger close is a gamble).
RADIO.STRIKE_TAGS = { 'bombExplosion', 'bombExplosion', 'howitzerExplosion', 'howitzerExplosion',
  'boforExplosion', 'rocketExplosion', 'rocketExplosion', 'boforExplosion', 'mineExplosion' }
function RADIO.updateStrike(p, dt)
  local st = RADIO.strike
  if not st then return end
  -- Pace the salvo in simulation time. A stalled frame can earn at
  -- most one shot. Never drain a backlog or drop the remaining rounds.
  dt = math.min(dt, 1 / 9)
  if st.t > 0 then
    st.t = st.t - dt
    if st.t > 0 then return end
    dt, st.t = -st.t, 0
  end
  st.acc = st.acc + dt * 9
  local boom = rawget(_G, 'createExplosion')
  if type(boom) ~= 'function' then RADIO.strike = nil return end
  local rnd = love.math.random
  if st.acc >= 1 - 1e-9 then
    st.acc = math.max(0, st.acc - 1)
    st.rounds = st.rounds - 1
    if st.rounds == 0 then RADIO.strike = nil end
    local x, y
    for _ = 1, 5 do
      x, y = st.x0 + rnd() * st.w, st.y0 + rnd() * st.h
      local close = false
      for _, s in ipairs(p.deployedTroops or {}) do
        if s.faction == 'allied' and num(s.playerControlled, 0) == 1 and num(s.dead, 0) == 0 and type(s.x) == 'number'
          and (s.x - x) ^ 2 + (s.y - y) ^ 2 < 260 * 260 then close = true break end
      end
      if not close or rnd() < 0.2 then break end
    end
    RADIO.spectreShell = true
    local ok, err = pcall(boom, RADIO.STRIKE_TAGS[rnd(1, #RADIO.STRIKE_TAGS)], x, y)
    RADIO.spectreShell = nil
    if not ok then log('Spectre explosion error: ' .. tostring(err)) RADIO.strike = nil return end
  end
end

function RADIO.rp(x, y) return RADIO.X + x * RADIO.S, RADIO.Y + y * RADIO.S end   -- panel pixel -> screen

function RADIO.comms(s) return num(type(s.reconSkills) == 'table' and s.reconSkills.Comms or 0, 0) end

-- who works the radio: the best living carrier; else a living soldier by a
-- dead carrier's body. nil when no one can
function RADIO.operator(p)
  local best, bestC, bodies = nil, -1, {}
  local troops = p.deployedTroops or {}
  for _, s in ipairs(troops) do
    if s.faction == 'allied' and num(s.playerControlled, 0) == 1 and num(s.reconRadio, 0) > 0 and type(s.x) == 'number' then
      if num(s.dead, 0) == 0 and num(s.health, 0) >= squad.MED.DOWN and not s.reconCarriedBy then
        if RADIO.comms(s) > bestC then best, bestC = s, RADIO.comms(s) end
      else
        bodies[#bodies + 1] = s
      end
    end
  end
  if best then return best end
  for _, s in ipairs(troops) do
    if s.faction == 'allied' and num(s.playerControlled, 0) == 1 and num(s.dead, 0) == 0 and num(s.health, 0) >= squad.MED.DOWN
      and not s.reconCarriedBy and type(s.x) == 'number' then
      for _, b in ipairs(bodies) do
        if (s.x - b.x) ^ 2 + (s.y - b.y) ^ 2 < 70 * 70 and RADIO.comms(s) > bestC then best, bestC = s, RADIO.comms(s) end
      end
    end
  end
  return best
end

function RADIO.chance(p, op)
  op = op or RADIO.operator(p)
  local c = 50 + num(R.signalMod, 0) + 5 * (op and RADIO.comms(op) or 0) + (RADIO.power == 'high' and 10 or 0)
  return clamp(c + num(session and session.radioPriority,0), 0, 100)
end

-- A nil first row follows incoming traffic. Reading back keeps the same
-- wrapped row on screen even when new transmissions arrive.
function RADIO.logPage()
  local face = font(13)
  local lineH = face:getHeight() + 2
  local capacity = math.max(1, math.floor((276 * RADIO.S - 80) / lineH))
  local cache = RADIO.logCache
  if not cache or cache.source ~= RADIO.lines or cache.scale ~= RADIO.S then
    cache = {source=RADIO.lines, scale=RADIO.S, count=0, rows={}}
    RADIO.logCache = cache
  end
  for i = cache.count + 1, #RADIO.lines do
    local _, lines = face:getWrap(RADIO.lines[i], 336 * RADIO.S - 60)
    for _, row in ipairs(lines) do cache.rows[#cache.rows+1] = row end
  end
  cache.count = #RADIO.lines
  local tail = math.max(1, #cache.rows - capacity + 1)
  return cache.rows, math.min(RADIO.logFirst or tail, tail), tail, capacity, lineH
end

function RADIO.scrollLog(dy)
  if dy == 0 then return end
  local _, first, tail = RADIO.logPage()
  local step = math.max(1, math.floor(math.abs(dy)*3 + .5))
  first = clamp(first + (dy > 0 and -step or step), 1, tail)
  RADIO.logFirst = first < tail and first or nil
end

function RADIO.say(text)
  local t = math.floor(love.timer.getTime() - (RADIO.t0 or 0))
  RADIO.lines[#RADIO.lines + 1] = string.format('[%02d:%02d] %s', math.floor(t / 60), t % 60, text)
end

function RADIO.toggle(p)
  if RADIO.open then RADIO.open, RADIO.logOpen = false, false playSound('paperGrab') return end
  if not RADIO.operator(p) then
    playSound('neg' .. love.math.random(1, 15))
    if type(p.textCue) == 'table' then
      p.textCue[#p.textCue + 1] = { name = 'no radio', x = num(p.screenx, 0) + 640, y = num(p.screeny, 0) + 300, alpha = 255 }
    end
    return
  end
  RADIO.open = true
  playSound('paperSound')
end

function RADIO.call(p, opt)
  if RADIO.busy then return end
  local ch = RADIO.channels[RADIO.channel]
  local k=squad.OPS.main and squad.OPS.main.kind
  if k=='breach' and ch.name=='Hueys' then
    RADIO.popup={answer='No flights across the line. Exit on foot to the north.',t=5}
    return
  end
  if opt.call=='secondary' and not RADIO.canSecondary() then return end
  if k=='deep' then
    RADIO.popup={answer='Deep Recon: outside radio range.',t=4}
    return
  end
  if RADIO.mode==3 and opt.call~='testRTX' then
    RADIO.popup={answer='Retransmitting. Set the right switch to On to call.',t=4}
    return
  end
  if RADIO.mode == 1 then
    RADIO.popup = { answer = 'The radio is off: turn the right switch.', t = 3 }
    playSound('neg' .. love.math.random(1, 15))
    return
  end
  if RADIO.battery <= 0 then
    RADIO.popup = { answer = 'The battery is dead.', t = 3 }
    playSound('neg' .. love.math.random(1, 15))
    return
  end
  local op = RADIO.operator(p)
  if not op then return end
  if RADIO.cooling(ch,opt) then return end
  if ch.cobra and RADIO.cobra then
    RADIO.popup={answer='Snake Six, still committed, Birch. Stand by.',t=3}
    return
  end
  if ch.fast and RADIO.air then
    RADIO.popup={answer='Fast air: Finish the current pass first, Recon.',t=3}
    return
  end
  if ch.bird and RADIO.bird then
    RADIO.popup = { answer = 'Bird dog: Still on the pass, Birch. Wait one.', t = 3 }
    return
  end
  if opt.call=='testRTX' then
    local msg=squad.OPS.radio(p,'testRTX')
    RADIO.say(msg) RADIO.popup={answer=msg,t=5}
    return
  end
  local chance = RADIO.chance(p, op)
  RADIO.battery = math.max(0, RADIO.battery - (RADIO.power == 'high' and 2 or 1))
  op.reconComms = num(op.reconComms, 0) + 1
  local callText
  if opt.call=='sitrep' then
    callText=RADIO.sitrep(p)
  elseif opt.call=='secondary' then
    callText='Hueys, Birch Six. Request alternate pickup. Will mark the clearing with smoke, over.'
  elseif opt.call=='query' then
    local q=squad.OPS.main
    callText=q and q.contact and ('TOC, Recon. '..#q.men..' NVA moving south from '..q.contact..', over.') or 'TOC, Recon. No visual yet, over.'
  elseif opt.call == 'check' then
    callText = string.format('%s, this is %s, radio check, over.', ch.name, tostring(op.name))
  elseif opt.call == 'contact' then
    local spotted, killed = RADIO.contacts(p)
    callText = string.format('%s, this is Recon, contact report: %d hostile%s spotted, %d killed, over.',
      ch.name, spotted, spotted == 1 and '' or 's', killed)
  elseif ch.bird then
    callText = RADIO.BIRD.request()
  elseif ch.cobra then
    callText=RADIO.COBRA.request(op)
  elseif ch.fast then
    callText=RADIO.FAST.request(opt)
  elseif ch.spectre then
    callText = RADIO.spectreCall(p, opt)
  else
    callText = string.format('%s, this is Recon. %s, over.', ch.name, opt.text)
  end
  RADIO.say(tostring(op.name) .. ': ' .. callText)
  RADIO.popup = { call = tostring(op.name) .. ': ' .. callText, t = 99 }
  playSound('reconRadioCall')
  RADIO.busy = { t = 2.4, opt = opt, ch = ch, ok = love.math.random(1, 100) <= chance, chance = chance }
  -- a fire mission with no grid on file is turned down
  if opt.call == 'spectre' and not (RADIO.sp and RADIO.sp.coords) then RADIO.busy.ok, RADIO.busy.noGrid = false, true end
end

-- hostiles seen on this map (spotted at least once) and hostiles dead
function RADIO.contacts(p)
  local spotted, killed, killedSpotted = 0, 0, 0
  for _, t in ipairs(p.deployedTroops or {}) do
    if t.faction ~= 'allied' then
      local seen = t.reconSpotted or num(t.flagged, 0) > 0
      if seen then spotted = spotted + 1 end
      if num(t.dead, 0) ~= 0 then
        killed = killed + 1
        if seen then killedSpotted = killedSpotted + 1 end
      end
    end
  end
  return spotted, killed, killedSpotted
end

function RADIO.answer(text)
  RADIO.say(text)
  RADIO.popup = RADIO.popup or {}
  RADIO.popup.answer, RADIO.popup.t = text, 8
end

function RADIO.resolve(p)
  local b = RADIO.busy
  RADIO.busy = nil
  if not b.ok then
    if b.noGrid then
      playSound('reconRadioCall')
      RADIO.answer('Spectre: Recon, we have no grid from you. Designate coordinates first, out.')
      return
    end
    playSound('reconRadioFail')
    local extra = b.ch.spectre and RADIO.spectreResolve(p, b) or ''
    RADIO.answer(b.ch.name .. ': ...static... (no answer)' .. (extra or ''))
    return
  end
  RADIO.successes = num(RADIO.successes, 0) + 1
  if b.ch.cobra then RADIO.COBRA.accept() return end
  if b.ch.fast then RADIO.FAST.accept(b.opt) return end
  if b.ch.bird then RADIO.BIRD.accept(p) return end
  if b.ch.spectre then RADIO.spectreResolve(p, b) return end
  local c = b.opt.call
  local op = RADIO.operator(p)
  if c=='sitrep' then
    RADIO.answer(RADIO.pick({
      'Birch, TOC. Copy all. Report again at pickup, out.',
      'Birch, Control. Good copy on the SITREP. Plot updated, out.',
      'TOC to Birch. Roger your progress. Keep us advised of changes, out.'
    }))
  elseif c=='query' then RADIO.answer(squad.OPS.radio(p,c))
  elseif c == 'check' then
    RADIO.answer(string.format('TOC: %s, TOC, I read you loud and clear, over. (Chance of a call getting through: %d%%)',
      op and tostring(op.name) or 'Recon', RADIO.chance(p)))
  elseif c == 'contact' then
    local spotted, killed = RADIO.contacts(p)
    RADIO.answer(string.format('TOC: Recon, TOC, copy your contact report: %d spotted, %d killed. Keep us posted, out.', spotted, killed))
  elseif c=='secondary' then
    local eta=RADIO.canSecondary() and HELI.secondary(p)
    if eta then
      RADIO.answer(string.format('Hueys: Birch Six, entering your area in %d seconds. Wait for our call, then mark a clearing with smoke. Two minutes on station, over.',eta))
    else RADIO.answer('Hueys: Negative, bird already committed, out.') end
  elseif c == 'dustoff' or c == 'medevac' then
    local eta = HELI.request(c == 'dustoff' and 'extract' or 'medevac')
    if eta then
      RADIO.answer(c == 'dustoff'
        and string.format('Hueys: Recon, roger, dust off on the way to the main LZ. Entering your area in %d seconds, out.', eta)
        or string.format('Hueys: Recon, roger, medevac on the way to the main LZ, entering your area in %d seconds. Get your wounded and dead to it, out.', eta))
    else
      RADIO.answer('Hueys: Recon, negative, our bird is already up. Try again later, out.')
    end
  end
end

-- a call coming in (heard only with the radio on and someone on it)
function RADIO.incoming(p, text)
  if squad.OPS.main and squad.OPS.main.kind=='deep' then return end
  if RADIO.mode == 1 or RADIO.battery <= 0 or not RADIO.operator(p) then return end
  playSound('reconRadioCall')
  RADIO.popup = { call = nil, answer = text, t = 8 }
  RADIO.say(text)
end

function RADIO.update(p, dt)
  if pause==1 then RADIO.COBRA.pause() return end
  if RADIO.cobra or RADIO.escorts or RADIO.cobraMarks then
    local ok,err=pcall(RADIO.COBRA.update,p,dt)
    if not ok then
      log('Cobra error '..tostring(err))
      RADIO.COBRA.reset()
      toast('Cobra support interrupted.')
    end
  end
  if RADIO.air then
    local ok,err=pcall(RADIO.FAST.update,p,dt)
    if not ok then
      log('Fast air error '..tostring(err))
      RADIO.air=nil
      toast('Fast air pass interrupted.')
    end
  end
  if RADIO.bird then
    local okB, errB = pcall(RADIO.BIRD.update, p, dt)
    if not okB then log('Bird dog error: ' .. tostring(errB)) RADIO.bird = nil end
  end
  local okS, errS = pcall(RADIO.updateStrike, p, dt)
  if not okS then log('Spectre error: ' .. tostring(errS)) RADIO.strike = nil end
  if RADIO.busy then
    RADIO.busy.t = RADIO.busy.t - dt
    if RADIO.busy.t <= 0 then RADIO.resolve(p) end
  end
  if RADIO.popup and not RADIO.busy then
    RADIO.popup.t = math.min(RADIO.popup.t, 8) - dt
    if RADIO.popup.t <= 0 then RADIO.popup = nil end
  end
  if RADIO.open and not RADIO.operator(p) then
    RADIO.open, RADIO.logOpen = false, false
  end
end

-- hit areas, in panel pixels
RADIO.HIT = {
  light = { 31, 9, 22, 22 }, log = { 238, 3, 26, 33 },
  power = { 86, 56, 40, 36 }, mode = { 218, 45, 40, 44 },
  knobL = { 110, 28, 34, 34 }, knobR = { 176, 28, 34, 34 },
}
function RADIO.hitAt(mx, my)
  if RADIO.logOpen then return 'logsheet' end
  for k, r in pairs(RADIO.HIT) do
    local x, y = RADIO.rp(r[1], r[2])
    if inRect(mx, my, x, y, r[3] * RADIO.S, r[4] * RADIO.S) then return k end
  end
  local ch = RADIO.channels[RADIO.channel]
  for i, o in ipairs(RADIO.opts(ch)) do
    local r = RADIO.rowRect(i)
    if r and inRect(mx, my, r[1], r[2], r[3], r[4]) then return 'opt:' .. i end
  end
  local px, py = RADIO.rp(0, 0)
  if inRect(mx, my, px, py, 289 * RADIO.S, 96 * RADIO.S) then return 'panel' end
  return nil
end

function RADIO.rowRect(i)
  local ch = RADIO.channels[RADIO.channel]
  local opts = RADIO.opts(ch)
  if not opts[i] then return nil end
  local head = RADIO.headImage(ch)
  local y = RADIO.Y + 96 * RADIO.S + 10 + (type(head) == 'userdata' and head:getHeight() * RADIO.S or 30) + 6
  for k = 1, i - 1 do
    local im = RADIO.rowImage(opts[k])
    y = y + (type(im) == 'userdata' and im:getHeight() * RADIO.S or 30) + 6
  end
  local im = RADIO.rowImage(opts[i])
  local w = type(im) == 'userdata' and im:getWidth() * RADIO.S or 300
  local h = type(im) == 'userdata' and im:getHeight() * RADIO.S or 30
  return { RADIO.X, y, w, h }
end

function RADIO.click(p, what)
  if what == 'logsheet' then RADIO.logOpen = false playSound('paperGrab') return end
  if what == 'log' then RADIO.logFirst = nil RADIO.logOpen = true playSound('paperSound') return end
  if what == 'power' then
    RADIO.power = RADIO.power == 'normal' and 'high' or 'normal'
    playSound('weaponInspect' .. love.math.random(1, 5))
  elseif what == 'mode' then
    if RADIO.busy then return end
    RADIO.mode = RADIO.mode % 3 + 1
    if RADIO.mode==3 and squad.OPS.main and squad.OPS.main.kind=='relay' then
      RADIO.say('RTX active. Signal '..squad.OPS.signal(p)..'%.')
    end
    playSound('weaponInspect' .. love.math.random(1, 5))
  elseif what == 'knobL' or what == 'knobR' then
    local n = #RADIO.channels
    RADIO.channel = (RADIO.channel - 1 + (what == 'knobL' and -1 or 1)) % n + 1
    playSound('weaponInspect' .. love.math.random(1, 5))
  elseif what and what:match('^opt:') then
    local opt = RADIO.opts(RADIO.channels[RADIO.channel])[tonumber(what:sub(5))]
    if opt and opt.menu then
      if not RADIO.busy then RADIO.menu(opt.menu) end   -- a menu step, not a call
    elseif opt then
      RADIO.call(p, opt)
    end
  end
end

function RADIO.draw(g, p)
  if not RADIO.open then return end
  local S = RADIO.S
  local mx, my = love.mouse.getPosition()
  local function img(name) local i = rawget(_G, name) return type(i) == 'userdata' and i or nil end
  local function put(name, x, y)
    local i = img(name)
    if i then
      pcall(function() i:setFilter('nearest', 'nearest') end)
      local sx, sy = RADIO.rp(x, y)
      g.draw(i, sx, sy, 0, S, S)
    end
  end
  g.push('all')
  local base = img('reconRadio_base')
  if base then
    pcall(function() base:setFilter('nearest', 'nearest') end)
    g.setColor(0, 0, 0, 0.45)
    g.draw(base, RADIO.X + 8, RADIO.Y + 8, 0, S, S)
    g.setColor(1, 1, 1, 1)
    g.draw(base, RADIO.X, RADIO.Y, 0, S, S)
  end
  -- battery light: blinks in the battery's colour
  if RADIO.battery > 0 and (love.timer.getTime() % 1) < 0.6 then
    put(RADIO.battery >= 50 and 'reconRadio_light1' or (RADIO.battery >= 25 and 'reconRadio_light2' or 'reconRadio_light4'), 35, 13)
  end
  local dial=RADIO.channels[RADIO.channel]
  local aircraft=dial.cobra and reconCobra_body or dial.fast and reconFastJet
  if aircraft then
    -- the jet on a round dial badge like the other channels' icons (no box)
    local jx,jy=RADIO.rp(160.5,45.5)
    g.setColor(.24,.25,.23,1)
    g.circle('fill',jx,jy,12*S)
    g.setColor(.12,.12,.11,1)
    g.setLineWidth(1.5)
    g.circle('line',jx,jy,12*S)
    g.setLineWidth(1)
    local js=20*S/(dial.cobra and 255 or aircraft:getWidth())
    g.setColor(1,1,1,1)
    g.draw(aircraft,jx,jy,math.pi,js,js,aircraft:getWidth()/2,dial.cobra and 168 or aircraft:getHeight()/2)
  else
    put(RADIO.channels[RADIO.channel].icon,145,33)
  end
  put(RADIO.power == 'high' and 'reconRadio_power2' or 'reconRadio_power1', 83, 52)
  put('reconRadio_mode' .. RADIO.mode, 215, 39)
  put('reconRadio_logIcon', 240, 5)
  -- the channel's list
  local ch = RADIO.channels[RADIO.channel]
  local hy = RADIO.Y + 96 * S + 10
  local head = RADIO.headImage(ch)
  if head then
    g.setColor(1, 1, 1, 1)
    g.draw(head, RADIO.X, hy, 0, S, S)
  end
  local hit = RADIO.hitAt(mx, my)
  for i, o in ipairs(RADIO.opts(ch)) do
    local r = RADIO.rowRect(i)
    local im = RADIO.rowImage(o)
    if hit == 'opt:' .. i and not RADIO.busy then
      g.setColor(0.98, 0.88, 0.57, 0.35)
      g.rectangle('fill', r[1] - 4, r[2] - 2, r[3] + 8, r[4] + 4)
    end
    g.setColor(1, 1, 1, (RADIO.mode == 1 or RADIO.busy) and 0.55 or 1)
    if im then g.draw(im, r[1], r[2], 0, S, S) end
  end
  -- status under the list
  local last = RADIO.rowRect(#RADIO.opts(ch))
  local status
  if RADIO.busy then status = 'Calling ' .. ch.name .. '...'
  elseif RADIO.mode == 1 then status = 'Radio off (right switch)'
  elseif RADIO.mode==3 then
    status=squad.OPS.main and squad.OPS.main.kind=='relay' and ('Retransmit / '..squad.OPS.signal(p)..'% signal') or 'Retransmit / no traffic'
  else status = RADIO.MODES[RADIO.mode] .. ', ' .. (RADIO.power == 'high' and 'high power' or 'normal power') end
  g.setFont(font(13))
  outlinedText(g, status, RADIO.X, last[2] + last[4] + 8, 400, 'left', 0.98, 0.88, 0.57, 1)
  -- tooltips
  if hit == 'light' then
    outlinedText(g, string.format('Battery %d%%', RADIO.battery), mx + 14, my - 6, 200, 'left', 1, 1, 1, 1)
  elseif hit == 'power' then
    outlinedText(g, RADIO.power == 'high' and 'Power: high (+10%, 2% battery a call)' or 'Power: normal', mx + 14, my - 6, 320, 'left', 1, 1, 1, 1)
  elseif hit == 'mode' then
    outlinedText(g, 'Mode: ' .. RADIO.MODES[RADIO.mode], mx + 14, my - 6, 220, 'left', 1, 1, 1, 1)
  elseif hit == 'knobL' or hit == 'knobR' then
    outlinedText(g, 'Channel: ' .. ch.name, mx + 14, my - 6, 220, 'left', 1, 1, 1, 1)
  elseif hit == 'log' then
    outlinedText(g, 'Comms log', mx + 14, my - 6, 220, 'left', 1, 1, 1, 1)
  end
  -- the call and its answer, under the list
  if RADIO.popup then
    local pw = math.ceil(289 * S)
    local px, py = RADIO.X, last[2] + last[4] + 30
    local f = font(16)
    local lines = {}
    if RADIO.popup.call then lines[#lines + 1] = { RADIO.popup.call, { 1, 1, 1, 1 } } end
    if RADIO.popup.answer then lines[#lines + 1] = { RADIO.popup.answer, { 0.98, 0.88, 0.57, 1 } } end
    if RADIO.busy and not RADIO.popup.answer then lines[#lines + 1] = { '...', { 0.98, 0.88, 0.57, 1 } } end
    local h = 12
    for _, l in ipairs(lines) do
      local _, ws = f:getWrap(l[1], pw - 20)
      l.h = #ws * f:getHeight()
      h = h + l.h + 6
    end
    py=math.min(py,710-h)
    g.setColor(0, 0, 0, 0.65)
    g.rectangle('fill', px, py, pw, h)
    g.setColor(0.98, 0.88, 0.57, 1)
    g.rectangle('line', px + 0.5, py + 0.5, pw - 1, h - 1)
    g.setFont(f)
    local y = py + 8
    for _, l in ipairs(lines) do
      g.setColor(l[2])
      g.printf(l[1], px + 10, y, pw - 20, 'left')
      y = y + l.h + 6
    end
  end
  -- the log sheet
  if RADIO.logOpen then
    local paper = img('reconRadio_paper')
    local w, h = 336 * S, 276 * S
    local px, py = math.floor(640 - w / 2), math.floor(360 - h / 2)
    g.setColor(0, 0, 0, 0.35)
    g.rectangle('fill', 0, 0, 1280, 720)
    g.setColor(1, 1, 1, 1)
    if paper then
      pcall(function() paper:setFilter('nearest', 'nearest') end)
      g.draw(paper, px, py, 0, S, S)
    else
      g.rectangle('fill', px, py, w, h)
    end
    g.setColor(0.08, 0.08, 0.08, 1)
    g.setFont(font(13))
    g.print('COMMS LOG', px + 20, py + 16)
    local wrapped, first, tail, capacity, lineH = RADIO.logPage()
    local last = math.min(#wrapped, first + capacity - 1)
    for i = first, last do g.print(wrapped[i], px + 20, py + 42 + (i - first) * lineH) end
    if tail > 1 then
      g.print(string.format('Wheel to scroll     %d-%d / %d', first, last, #wrapped), px+20, py+h-29)
      local height = capacity * lineH
      local thumb = math.max(12, height * capacity / #wrapped)
      g.setColor(.12,.12,.08,.22)
      g.rectangle('fill', px+w-25, py+42, 5, height)
      g.setColor(.12,.12,.08,.8)
      g.rectangle('fill', px+w-25, py+42+(height-thumb)*(first-1)/(tail-1), 5, thumb)
    end
    if #wrapped == 0 then g.print('(nothing yet)', px + 20, py + 42) end
  end
  g.pop()
end

