--@export (none)
local function careerInk(g,text,x,y,size,width,center)
  local face=squad.fileType(g)
  g.setFont(face)
  local sx=math.min(size/12.6,width/math.max(1,face:getWidth(text)))
  local offset=center and (width-face:getWidth(text)*sx)/2 or 0
  g.print(text,x+offset,y,0,sx,size/11)
end
function squad.drawCareer(g)
  local tex = textures()
  local p = currentPlayer()
  if not p then return end
  local c = squad.career(p)
  local mx, my = love.mouse.getPosition()
  g.setColor(1, 1, 1, 1)
  g.draw(tex.left, 0, 0, 0, 10, 10)
  g.draw(tex.right, 605, 0, 0, 10, 10)
  g.setColor(0.42, 0.40, 0.34, 1)
  g.rectangle('fill', 590, 0, 15, 720)
  g.setColor(0.30, 0.28, 0.24, 1)
  g.rectangle('fill', 0, 0, 1280, 12)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  careerInk(g,'Career',18,24,26,300)
  -- the commander's photo, black and white
  local px, py, pw, ph = 175, 46, 240, 270
  g.setColor(0, 0, 0, 0.25)
  g.rectangle('fill', px + 6, py + 6, pw, ph)
  g.setColor(0.94, 0.93, 0.88, 1)
  g.rectangle('fill', px, py, pw, ph)
  g.setColor(0.70, 0.68, 0.62, 1)
  g.rectangle('line', px + 0.5, py + 0.5, pw - 1, ph - 1)
  g.setColor(0.18, 0.18, 0.18, 1)
  g.rectangle('fill', px + 20, py + 20, pw - 40, pw - 40)
  if not SQ.gray then
    local ok, sh = pcall(love.graphics.newShader, [[
      vec4 effect(vec4 c, Image t, vec2 tc, vec2 sc) {
        vec4 p = Texel(t, tc) * c;
        float l = dot(p.rgb, vec3(0.299, 0.587, 0.114));
        return vec4(l, l, l, p.a);
      }]])
    SQ.gray = ok and sh or false
  end
  local base = rawget(_G, 'faceBase')
  if type(base) == 'userdata' then
    local s = (pw - 40) / math.max(base:getWidth(), base:getHeight())
    local fx, fy = px + 20, py + 20
    if SQ.gray then g.setShader(SQ.gray) end
    g.setColor(1, 1, 1, 1)
    for _, part in ipairs({ { 'faceBase' }, { 'face_eyes', p.eyes }, { 'face_nose', p.nose }, { 'face_mouth', p.mouth }, { 'face_hair', p.hair } }) do
      local im = rawget(_G, part[2] and (part[1] .. tostring(part[2])) or part[1])
      if type(im) == 'userdata' then g.draw(im, fx, fy, 0, s, s) end
    end
    g.setShader()
  end
  -- caption: the career rank's name and the player's name (click the name to change it)
  local rankName = type(rankTell) == 'function' and rankTell(c.rank) or 'Commanding'
  local name = c.name
  if SQ.nameEdit then name = SQ.nameEdit .. ((love.timer.getTime() % 1 < 0.5) and '_' or ' ') end
  local f=squad.fileType(g)
  if not f:hasGlyphs(name) then f=typeFont(16) end
  g.setFont(f)
  local left = tostring(rankName) .. ' '
  local w1, w2 = f:getWidth(left), f:getWidth(name)
  local sx=math.min(f==squad.fileFont and 1.25 or 1,510/math.max(1,w1+w2))
  w1,w2=w1*sx,w2*sx
  local tx = px + (pw - w1 - w2) / 2
  local ty = py + pw - 8
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  g.print(left,tx,ty,0,sx,sx)
  local hot = inRect(mx, my, tx + w1 - 2, ty - 2, w2 + 4, f:getHeight()*sx + 4)
  if SQ.nameEdit then
    g.setColor(0.98, 0.95, 0.80, 1)
    g.rectangle('fill', tx + w1 - 2, ty - 2, w2 + 4, f:getHeight()*sx + 4)
  elseif hot then
    g.setColor(0.30, 0.22, 0.05, 1)
    g.line(tx + w1, ty + f:getHeight()*sx, tx + w1 + w2, ty + f:getHeight()*sx)
  end
  g.setColor(hot and 0.30 or INK2[1], hot and 0.22 or INK2[2], hot and 0.05 or INK2[3], 1)
  g.print(name,tx+w1,ty,0,sx,sx)
  SQ.nameRect = { tx + w1 - 2, ty - 2, math.max(w2, 40) + 4, f:getHeight()*sx + 4 }
  -- rank and XP bar (campaign art and thresholds)
  local rank = c.rank
  local icon = rawget(_G, 'playerRank' .. rank)
  local by = 370
  if type(icon) == 'userdata' then
    g.setColor(1, 1, 1, 1)
    g.draw(icon, 295, by, 0, 1, 1, icon:getWidth() / 2, icon:getHeight() / 2)
  end
  local lo = type(nextLevel) == 'function' and num(nextLevel(rank - 1), 0) or 0
  local hi = type(nextLevel) == 'function' and num(nextLevel(rank), lo + 1) or lo + 1
  local frac = clamp((c.xp - lo) / math.max(1, hi - lo), 0, 1)
  local bx, bw, bly = 145, 300, by + 50
  g.setLineWidth(4)
  g.setColor(0, 0, 0, 1)
  g.line(bx, bly, bx + bw, bly)
  g.setColor(0, 1, 0, 1)
  if frac > 0 then g.line(bx, bly, bx + bw * frac, bly) end
  g.setLineWidth(1)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  careerInk(g,string.format('%d / %d XP', math.floor(c.xp - lo), math.floor(hi - lo)), bx, bly + 8, 15,bw,true)
  local hover,earned=nil,0
  for i,entry in ipairs(squad.RIB.list) do
    local x=60+((i-1)%7)*74
    local y=501+math.floor((i-1)/7)*33
    local awarded=squad.RIB.has(p,entry.id)
    if awarded then earned=earned+1 end
    local over=not SQ.resetAsk and inRect(mx,my,x-2,y-2,70,29)
    if over then hover=entry end
    g.setColor(.2,.16,.08,over and .95 or .38)
    g.rectangle('fill',x-1,y-1,68,27)
    local rib=rawget(_G,'reconRibbon'..entry.id)
    if type(rib)=='userdata' then
      rib:setFilter('nearest','nearest')
      g.setColor(1,1,1,awarded and 1 or (over and .60 or .20))
      g.draw(rib,x,y,0,66/rib:getWidth(),25/rib:getHeight())
    end
  end
  g.setColor(INK2[1],INK2[2],INK2[3],1)
  careerInk(g,'Ribbons   '..earned..' / 13',60,467,20,335)
  careerInk(g,'Missions won  '..num(c.wins,0),400,470,15,169)
  if hover then
    local won=squad.RIB.has(p,hover.id)
    careerInk(g,hover.name..(won and '   /   AWARDED' or '   /   LOCKED'),60,571,18,510)
    careerInk(g,hover.goal,60,600,16,510)
    g.setColor(.21,.29,.09,1)
    careerInk(g,'Reward   '..hover.reward,60,625,16,510)
  else
    careerInk(g,'Point at a ribbon to see its requirements and reward.',60,575,15,510)
    careerInk(g,'Night kills  '..num(c.nightKills,0)..'     Mines defused  '..num(c.defused,0),60,605,16,510)
    careerInk(g,'Best photo  '..num(c.bestPhoto,0)..'     Session streak  '..squad.RIB.run,60,631,16,510)
  end
  -- right page: stats
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  careerInk(g,'Stats',650,24,26,350)
  local avg = c.patrols > 0 and string.format('%.1f', c.kills / c.patrols) or '0'
  local rows = { { 'Tours:', c.tours }, { 'Patrols:', c.patrols }, { 'Radio:', c.radio }, { 'Kills:', c.kills }, { 'Avg. kills:', avg },
    { 'Enemies spotted:', c.spots }, { 'Positions discovered:', c.positions },
    { 'Tracks discovered:', c.tracks }, { 'Objects searched:', c.searches },
    { 'Intel recovered:', c.intelRecovered }, { 'Intel balance:', math.floor(num(p.reconIntel, 50)) }, { 'Merit:', squad.MEMO.merit(p) } }
  for i, r in ipairs(rows) do
    local y = 90 + (i - 1) * 40
    careerInk(g,r[1],660,y,21,312)
    careerInk(g,tostring(r[2]),990,y,21,230)
    g.setColor(0.55, 0.50, 0.40, 0.6)
    g.line(660, y + 32, 1230, y + 32)
    g.setColor(INK2[1], INK2[2], INK2[3], 1)
  end
  -- Reset profile (bottom right), and its confirmation
  local b = SQ.RESET_BTN
  local hotR = not SQ.resetAsk and inRect(mx, my, b.x, b.y, b.w, b.h)
  g.setColor(hotR and 0.66 or 0.52, 0.08, 0.06, 1)
  g.setLineWidth(2)
  g.rectangle('line', b.x, b.y, b.w, b.h)
  g.setLineWidth(1)
  careerInk(g,'Reset profile',b.x,b.y+7,18,b.w,true)
  g.setColor(INK2[1], INK2[2], INK2[3], 1)
  if SQ.resetAsk then squad.drawResetAsk(g, mx, my) end
  local cl = FOLDER.close
  g.setColor(inRect(mx, my, cl.x, cl.y, cl.w, cl.h) and 1 or 0.85, 0.08, 0.06, 1)
  g.setLineWidth(7)
  g.line(cl.x + 6, cl.y + 6, cl.x + cl.w - 6, cl.y + cl.h - 6)
  g.line(cl.x + cl.w - 6, cl.y + 6, cl.x + 6, cl.y + cl.h - 6)
  g.setLineWidth(1)
end

