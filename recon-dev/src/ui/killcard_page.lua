--@export (none)
-- ---- the kill card page -------------------------------------------------------
REPORT.KC = { x = 640 - 98, y = 190, w = 196, h = 276 }
function REPORT.kcUpdate(dt)
  local k = REPORT.kc
  if k and k.c then k.t = num(k.t, 0) + (dt or 0) end
end
function REPORT.kcDraw(g)
  drawWood(g, 720)
  drawTitle(g, 'Kill Card')
  local k = REPORT.kc or {}
  local D = REPORT.KC
  local mx, my = love.mouse.getPosition()
  g.setFont(inkFont(24))
  if not k.c then
    for i = 2, 0, -1 do REPORT.cardBack(g, D.x - i * 5, D.y - i * 5, D.w, D.h) end
    if inRect(mx, my, D.x - 10, D.y - 10, D.w + 20, D.h + 20) then
      g.setColor(0.98, 0.88, 0.57, 0.9)
      g.setLineWidth(3)
      g.rectangle('line', D.x - 6, D.y - 6, D.w + 12, D.h + 12, 8, 8)
      g.setLineWidth(1)
    end
    outlinedText(g, 'Bonus met. Click the deck to draw a card.', 0, D.y + D.h + 30, 1280, 'center', 0.95, 0.92, 0.80, 1)
    return
  end
  -- the card turns over
  local t = clamp(num(k.t, 0) / 0.45, 0, 1)
  local sx = math.abs(math.cos(t * math.pi))
  local cx = D.x + D.w / 2
  g.push()
  g.translate(cx, 0)
  g.scale(math.max(0.02, sx), 1)
  g.translate(-cx, 0)
  if t < 0.5 then REPORT.cardBack(g, D.x, D.y, D.w, D.h) else REPORT.cardFace(g, k.c, D.x, D.y, D.w, D.h) end
  g.pop()
  if t >= 1 then
    outlinedText(g, k.c.title .. ': ' .. k.c.text, 0, D.y + D.h + 30, 1280, 'center', 0.98, 0.88, 0.57, 1)
    g.setFont(inkFont(20))
    local more = k.c.hand and 'Open the deck below the mission map to play this card.'
      or ''
    outlinedText(g, more, 0, D.y + D.h + 66, 1280, 'center', 0.95, 0.92, 0.80, 1)
    outlinedText(g, 'Click or Esc to go back to the table', 0, 640, 1280, 'center', 0.85, 0.85, 0.85, 1)
  end
end
-- true when the page should close
function REPORT.turnCard(k)
  if k.c then return end
  k.c, k.t = squad.drawCard(k.profile), 0
  if k.paid then
    k.profile.reconIntelDraw = nil
    squad.SAVE.save('intel card drawn')
  end
end

function REPORT.kcClick(mx, my)
  local k = REPORT.kc
  if not k then return true end
  local D = REPORT.KC
  if not k.c then
    if inRect(mx, my, D.x - 10, D.y - 10, D.w + 20, D.h + 20) then
      REPORT.turnCard(k)
      playSound('paperGrab')
    end
    return false
  end
  return num(k.t, 0) >= 0.45
end
function REPORT.kcEscape()
  local k = REPORT.kc
  if k and not k.c then REPORT.turnCard(k) return false end   -- Esc draws it for you
  return true
end

function REPORT.image(name)
  local img = rawget(_G, name)
  if type(img) ~= 'userdata' then return nil end
  pcall(function() img:setFilter('nearest', 'nearest') end)
  return img
end

-- a photo of the soldier (black and white, like the career page)
function REPORT.photo(g, s, x, y, w, hot)
  g.setColor(0, 0, 0, 0.25)
  g.rectangle('fill', x + 5, y + 5, w, w)
  g.setColor(0.94, 0.93, 0.88, 1)
  g.rectangle('fill', x, y, w, w)
  g.setColor(hot and 0.30 or 0.70, hot and 0.22 or 0.68, hot and 0.05 or 0.62, 1)
  g.setLineWidth(hot and 3 or 1)
  g.rectangle('line', x + 0.5, y + 0.5, w - 1, w - 1)
  g.setLineWidth(1)
  local pad = math.floor(w * 0.07)
  g.setColor(0.18, 0.18, 0.18, 1)
  g.rectangle('fill', x + pad, y + pad, w - pad * 2, w - pad * 2)
  local base = rawget(_G, 'faceBase')
  if type(base) == 'userdata' then
    local sc = (w - pad * 2) / math.max(base:getWidth(), base:getHeight())
    if SQ.gray then g.setShader(SQ.gray) end
    g.setColor(1, 1, 1, 1)
    drawFace(g, s.face, x + pad, y + pad, sc)
    g.setShader()
  end
end

function REPORT.stamp(g, text, cx, cy)
  local f = inkFont(40)
  g.push()
  g.translate(cx, cy)
  g.rotate(-0.16)
  g.setFont(f)
  local w = f:getWidth(text) + 18
  g.setColor(0.70, 0.06, 0.04, 0.9)
  g.setLineWidth(3)
  g.rectangle('line', -w / 2, -f:getHeight() / 2 - 2, w, f:getHeight() + 4)
  g.setLineWidth(1)
  g.print(text, -w / 2 + 9, -f:getHeight() / 2)
  g.pop()
end

function REPORT.draw(g)
  local r = REPORT.cur
  if not r then return end
  if not SQ.gray then
    local ok, sh = pcall(love.graphics.newShader, [[
      vec4 effect(vec4 c, Image t, vec2 tc, vec2 sc) {
        vec4 p = Texel(t, tc) * c;
        float l = dot(p.rgb, vec3(0.299, 0.587, 0.114));
        return vec4(l, l, l, p.a);
      }]])
    SQ.gray = ok and sh or false
  end
  local tex = textures()
  local mx, my = love.mouse.getPosition()
  g.setColor(1, 1, 1, 1)
  g.draw(tex.left, 0, 0, 0, 10, 10)
  g.draw(tex.right, 605, 0, 0, 10, 10)
  g.setColor(0.42, 0.40, 0.34, 1)
  g.rectangle('fill', 590, 0, 15, 720)
  g.setColor(0.30, 0.28, 0.24, 1)
  g.rectangle('fill', 0, 0, 1280, 12)

  -- left page: the squad
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(26))
  g.print(r.mission and ('Operation ' .. tostring(r.mission)) or 'Patrol', 18, 24)
  local medalHover
  local sel = REPORT.sel and r.soldiers[REPORT.sel]
  if sel then
    local hot = inRect(mx, my, 50, 64, 200, 200)
    REPORT.photo(g, sel, 50, 64, 200, hot)
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(26))
    g.print(sel.name, 280, 80)
    g.setFont(typeFont(20))
    if sel.status == 'MIA' then
      REPORT.stamp(g, sel.status, 150, 164)
    elseif sel.status == 'KIA' then
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.print('Killed in action', 280, 124)
    else
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.print('Health: ' .. sel.health, 280, 124)
    end
    for i, row in ipairs(REPORT.STATS) do
      local y = 275 + (i - 1) * 29
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.setFont(typeFont(18))
      g.print(row[1] .. ':', 60, y)
      g.print(tostring(sel.stats[row[2]] or 0) .. (row[3] or ''), 340, y)
      g.setColor(0.55, 0.50, 0.40, 0.6)
      g.line(60, y + 24, 540, y + 24)
    end
    local my2 = 275 + #REPORT.STATS * 29 + 8
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
    g.setFont(typeFont(22))
    g.print('Medals:', 60, my2)
    if sel.ref and sel.ref.reconMedals then medalHover=squad.MEDALS.strip(g,sel.ref,184,my2-6,360,mx,my,41)
    else g.print('none', 340, my2) end
    local b = REPORT.BACK
    local bh = inRect(mx, my, b.x, b.y, b.w, b.h)
    g.setFont(typeFont(22))
    g.setColor(bh and 0.30 or INK2[1], bh and 0.22 or INK2[2], bh and 0.05 or INK2[3], 1)
    g.print('< Back', b.x, b.y + 4)
  else
    for i, s in ipairs(r.soldiers) do
      local x, y, w = REPORT.cell(i)
      local hot = inRect(mx, my, x, y, w, w + 60)
      REPORT.photo(g, s, x, y, w, hot)
      if r.pick and squad.MEDALS.eligible(s,r.offers[r.pick]) then
        g.setColor(.17,.42,.12,1) g.setLineWidth(4)
        g.rectangle('line',x-3,y-3,w+6,w+6) g.setLineWidth(1)
      end
      g.setFont(typeFont(18))
      g.setColor(INK2[1], INK2[2], INK2[3], 1)
      g.printf(s.name, x - 30, y + w + 10, w + 60, 'center')
      if s.status == 'MIA' then
        REPORT.stamp(g, s.status, x + w / 2, y + w / 2)
      elseif s.status == 'KIA' then
        g.setFont(typeFont(16))
        g.printf('Killed in action', x - 30, y + w + 34, w + 60, 'center')
      else
        g.setFont(typeFont(16))
        g.printf('Health: ' .. s.health, x - 30, y + w + 34, w + 60, 'center')
      end
      medalHover=squad.MEDALS.strip(g,s.ref,x-25,y+w+55,w+50,mx,my) or medalHover
    end
    medalHover=squad.MEDALS.tray(g,r,mx,my) or medalHover
  end

  -- right page: the patrol report, typed on a sheet of paper
  local L = REPORT.timeline(r)
  local P = REPORT.SHEET
  g.setColor(0, 0, 0, 0.28)
  g.rectangle('fill', P.x + 7, P.y + 7, P.w, P.h)
  g.setColor(1, 1, 1, 1)
  if tex.sheet then g.draw(tex.sheet, P.x, P.y, 0, P.w / 40, P.h / 45) else g.rectangle('fill', P.x, P.y, P.w, P.h) end
  g.setColor(0.62, 0.60, 0.52, 1)
  g.rectangle('line', P.x + 0.5, P.y + 0.5, P.w - 1, P.h - 1)
  g.setFont(inkFont(46))
  if r.success then g.setColor(0.10, 0.42, 0.08, 1) else g.setColor(0.66, 0.07, 0.04, 1) end
  g.printf(r.success and 'MISSION SUCCESSFUL' or 'MISSION FAILED', P.x, 40, P.w, 'center')
  g.setFont(typeFont(22))
  g.setColor(0.78, 0.08, 0.05, 1)
  g.print('PATROL REPORT', 660, 126)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setLineWidth(2)
  g.line(658, 154, 880, 154)
  g.setLineWidth(1)
  -- the mission's goal and bonus
  local ob = r.objective
  if ob then
    g.setFont(typeFont(15))
    local goalTxt = BOARD.typeName(ob.kind)..(ob.goalMet and ' complete' or ' incomplete')
    if ob.kind=='headhunter' then goalTxt=goalTxt..' '..ob.kills..'/'..ob.goal
    elseif ob.kind=='recon' then goalTxt=goalTxt..' '..ob.coverage..'/'..ob.goal..'%' end
    if not ob.extracted then goalTxt = goalTxt .. ', not extracted' end
    local ok = ob.goalMet and ob.extracted
    g.setColor(ok and 0.10 or 0.66, ok and 0.42 or 0.07, ok and 0.08 or 0.04, 1)
    g.print(goalTxt, 660, 88)
    local bonusTxt='Bonus: '..BOARD.bonusText(ob)
    g.setColor(ob.bonusMet and 0.10 or 0.45, ob.bonusMet and 0.42 or 0.42, ob.bonusMet and 0.08 or 0.38, 1)
    g.print(bonusTxt .. (ob.bonusMet and ' - done' or ' - missed'), 660, 106)
  end
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(20))
  g.print(L.s1:sub(1, L.c1), 660, 162)
  -- rice hats (observed), skulls on them (killed)
  local hat, skull = REPORT.image(REPORT.HAT), REPORT.image(REPORT.SKULL)
  -- the spotted (hats; a skull under the hat if killed), then the killed
  -- who were never spotted (a bare skull)
  local ks = math.min(num(r.killedSeen, r.killed), r.spotted)
  local n = r.spotted + math.max(0, r.killed - ks)
  -- one row; past 10 the icons overlap (a second row only past 60)
  local perRow = n <= 10 and 10 or math.ceil(n / math.min(2,math.ceil(n / 60)))
  local step = math.min(54, 520 / math.max(1, perRow))
  local hs = 2.5
  local rows = math.max(1, math.ceil(n / perRow))
  local rowH = 54
  for i = 1, n do
    local hx = 660 + ((i - 1) % perRow) * step
    local hy = 196 + math.floor((i - 1) / perRow) * rowH
    -- a skull (killed) under the hat, the brim over the top of the skull
    local skullOn = (i <= ks and i <= L.skulls) or (i > r.spotted and ks + (i - r.spotted) <= L.skulls)
    if skullOn and skull then
      local ss = hs * 0.38
      g.setColor(1, 1, 1, 1)
      g.draw(skull, hx + 19 * hs / 2 - 16 * ss, hy + 10 * hs * 0.72 - 4 * ss, 0, ss, ss)
    end
    if i <= r.spotted and (i <= L.hats or skullOn) and hat then
      g.setColor(1, 1, 1, 1)
      g.draw(hat, hx, hy, 0, hs, hs)
    end
  end
  local ky = 196 + rows * rowH + 8
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.setFont(typeFont(20))
  g.print(L.s2:sub(1, L.c2), 660, ky)
  -- circles
  local cy = math.max(370, ky + 78)
  local vals = { { r.coverage, 'COVERAGE' }, { r.stealth, 'STEALTH' }, { r.heat, 'HEAT' } }
  for i, v in ipairs(vals) do
    local f = L.rings[i]
    if L.c2 >= #L.s2 and (f > 0 or L.skulls >= r.killed) then
      local shown = math.floor(v[1] * f + 0.5)
      REPORT.ring(g, 740 + (i - 1) * 160, cy, 50, v[1] / 100 * f, shown .. '%', v[2], 30)
    end
  end
  -- what the XP is made of
  local ly=cy+94
  local pitch=math.min(19,(606-ly)/math.max(1,#(r.xpLines or {})))
  local lf=typeFont(math.max(10,math.min(15,math.floor(pitch*.82))))
  g.setFont(lf)
  for i = 1, L.lines do
    local line = r.xpLines[i]
    local v = line[2]
    if v < 0 then g.setColor(0.66, 0.07, 0.04, 1) else g.setColor(INK2[1], INK2[2], INK2[3], 1) end
    g.print(line[1], 666, ly)
    g.printf((v >= 0 and '+' or '') .. tostring(v), 900, ly, 140, 'right')
    ly=ly+pitch
  end
  -- XP
  g.setFont(inkFont(40))
  g.setColor(0.08, 0.08, 0.07, 1)
  g.print('XP', 660, 640)
  g.setColor(0.10, 0.42, 0.08, 1)
  g.print(tostring(math.floor(r.xp * L.xp + 0.5)), 730, 640)
  -- the kill card (a bonus objective met on a successful mission)
  if r.card and not r.card.drawn and L.done then
    local D = REPORT.DECK
    g.setFont(typeFont(14))
    g.setColor(0.10, 0.42, 0.08, 1)
    g.printf('Kill card earned. Close the report to draw.',1052,555,162,'right')
  end
  if L.done and r.newRibbons and #r.newRibbons>0 then
    local n=#r.newRibbons
    g.setColor(.24,.31,.08,1) g.setFont(typeFont(14))
    g.print(n==1 and 'Ribbon earned' or n..' ribbons earned',660,612)
    g.setColor(1,1,1,1)
    for i,id in ipairs(r.newRibbons) do
      local icon=rawget(_G,'reconRibbon'..id)
      if icon then g.draw(icon,817+(i-1)*math.min(49,200/n),612,0,.72,.72) end
    end
  end
  if L.done and r.tracksLeft then
    local label = 'Friendly tracks left: '..r.tracksLeft
    for _,id in ipairs(r.newRibbons or {}) do
      if id==14 then label='Ho Chi Minh Sandals unlocked' end
    end
    g.push('all')
    g.setColor(.24,.31,.08,1)
    g.setFont(typeFont(14))
    g.print(label,660,640)
    g.pop()
  end
  -- intel gained (bottom right)
  g.setColor(0.08, 0.08, 0.07, 1)
  g.printf('INTEL', P.x, 640, P.w - 110, 'right')
  g.setColor(0.10, 0.30, 0.62, 1)
  g.print(tostring(math.floor(num(r.intel, 0) * L.xp + 0.5)), P.x + P.w - 96, 640)
  -- close
  local cl = FOLDER.close
  g.setColor(inRect(mx, my, cl.x, cl.y, cl.w, cl.h) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(7)
  g.line(cl.x + 6, cl.y + 6, cl.x + cl.w - 6, cl.y + cl.h - 6)
  g.line(cl.x + cl.w - 6, cl.y + 6, cl.x + 6, cl.y + cl.h - 6)
  g.setLineWidth(1)
  squad.MEDALS.tip(g,medalHover,mx,my)
end

