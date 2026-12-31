--@export (none)
-- The red file on the commander's desk. Selection never spends intel.
local I = {}
squad.INTEL = I
local tabs = {
  {'Intelligence actions', 122, 228, {136,48,39}},
  {'Enemy intel', 354, 169, {67,91,56}},
  {'Tactical situation', 527, 211, {50,80,98}},
  {'HVTs', 742, 138, {144,93,32}},
}
local briefs = {
  {'Brief rangers', 25, 'Assemble your chalk and brief your boys on the situation.', '-10 heat'},
  {'Brief the main body', 15, 'Pass on intel to the troops on the ground to open up a new opportunity.', '+1 random mission on the board'},
  {'Brief contacts', 35, 'Trade intel with your contacts for a draw from the kill card deck.', 'Draw one kill card'},
  {'Brief the CIA', 25, 'Try to impress the CIA with strategic material.', '+5 merit'},
}

function I.open()
  I.tab, I.choice, I.note, I.dossier = 1, 1, nil, nil
end
I.open()

function I.resume(p)
  if p and p.reconIntelDraw then
    REPORT.kc = { profile=p, paid=true }
    desk.screen = 'killcard'
  end
end

local function blocked(p, n)
  if p.reconIntelDraw then return 'A card is waiting.' end
  if num(p.reconIntel,50) < briefs[n][2] then return 'Insufficient intel' end
  if n == 1 and num(p.reconHeat,0) <= 0 then return 'Heat is already zero' end
end

function I.spend(p, n)
  if not p or not briefs[n] or blocked(p,n) then return false end
  local note
  if n == 1 then
    local heat = num(p.reconHeat,0)
    p.reconHeat = math.max(0, heat-10)
    note = 'Rangers briefed. Heat fell by ' .. (heat-p.reconHeat) .. '.'
  elseif n == 2 then
    local b = BOARD.get(p)
    local count = #b.missions
    BOARD.get(p, true)
    if #b.missions == count then
      I.note = 'No room on the board. Intel kept.'
      return false
    end
    note = 'Added Operation ' .. b.missions[count+1].name .. '.'
  elseif n == 3 then
    p.reconIntelDraw = true
  else
    squad.MEMO.addMerit(p,5)
    note = 'CIA briefed. Merit increased by 5.'
  end
  p.reconIntel = num(p.reconIntel,50) - briefs[n][2]
  I.note = note
  squad.SAVE.save('intelligence briefing')
  I.resume(p)
  playSound('paperGrab')
  return true
end

local function intelHit(mx,my)
  if I.dossier then return I.dossierHit(mx,my) end
  if inRect(mx,my,834,169,44,42) then return 'close' end
  for i,t in ipairs(tabs) do
    if inRect(mx,my,t[2],I.tab==i and 111 or 119,t[3],I.tab==i and 50 or 42) then return 'tab',i end
  end
  if I.tab==3 then
    for i=1,#squad.STRAT do
      local y=252+(i-1)*44
      if inRect(mx,my,147,y,303,40) then return mx>=393 and 'reduce' or 'status',i end
    end
  end
  if I.tab==2 then
    local e=I.enemyHit(mx,my)
    if e then return 'enemy',e end
  end
  if I.tab ~= 1 then return end
  for i=1,4 do
    if inRect(mx,my,147,252+(i-1)*65,303,59) then return 'choice',i end
  end
  if inRect(mx,my,514,469,337,52) then return 'buy' end
end

function I.click(p,mx,my)
  local action,n = intelHit(mx,my)
  if action=='dclose' then I.dossier=nil
  elseif action=='dprev' then I.dossier.page=1
  elseif action=='dnext' then I.dossier.page=2
  elseif action=='dsheet' then return
  elseif action=='enemy' then I.dossier={unit=n,page=1}
  elseif action=='close' then desk.screen=nil
  elseif action=='tab' then I.tab,I.note=n,nil
  elseif action=='reduce' then
    local row=squad.STRAT[n]
    if squad.STRAT.value(row[1],p)<=0 then I.note=row[2]..' is already at 0%.' return end
    if num(p.reconIntel,50)<5 then I.note='Need 5 intel.' return end
    squad.STRAT.change(p,row[1],-1)
    p.reconIntel=num(p.reconIntel,50)-5
    I.note=row[2]..' reduced by 1%.'
    squad.SAVE.save('tactical situation')
  elseif action=='choice' then I.choice,I.note=n,nil
  elseif action=='buy' then I.spend(p,I.choice) return
  else return end
  playSound('paperSound')
end

local ink, faint, red, cream = {47,42,31},{99,85,60},{131,43,32},{246,237,206}
local function tint(g,c,a) g.setColor(c[1]/255,c[2]/255,c[3]/255,a or 1) end
local function rect(g,c,x,y,w,h,a)
  tint(g,c,a)
  g.rectangle('fill',x,y,w,h)
end
local function intelLabel(g,s,x,y,w,sz,c,align,plain)
  tint(g,c)
  local face = squad.fileType(g)
  g.setFont(face)
  local sy = sz/11
  local sx = math.min(sz/12.6, plain and 1.45 or w/math.max(1,face:getWidth(s)))
  local limit = math.ceil(w/sx)+1
  g.printf(s,x,y,limit,align or 'left',0,sx,sy)
  if not plain then
    tint(g,c,.62)
    g.printf(s,x+1,y,limit,align or 'left',0,sx,sy)
  end
end
local function stamp(g,s,x,y,w,sz,rot)
  g.push('all')
  g.translate(x,y)
  g.rotate(rot)
  tint(g,red,.86)
  g.setLineStyle('rough')
  g.setLineWidth(3)
  g.rectangle('line',0,0,w,sz+10)
  g.setLineWidth(1)
  g.rectangle('line',4,4,w-8,sz+2)
  intelLabel(g,s,8,5,w-16,sz,red,'center')
  for i=1,61 do
    rect(g,cream,(i*43)%w,(i*17+i*i*3)%(sz+10),1+i%4,1+i%2,.42)
  end
  g.pop()
end


-- ---- Enemy intel (tab 2) -----------------------------------------------------------
-- A polaroid for each enemy unit: a question mark until a body of that unit
-- has been searched (p.reconEnemyIntel, counted in world/structures), then
-- the unit's own sprite. Click one for its file: a redacted TOP SECRET
-- document; every 5 bodies searched declassify one more section (the
-- unit's name shows from the first): background and training, starting
-- health, combat skill (both with the tactical situation's Readiness), and
-- the weapons issued (the current spawn distribution). Two pages.
I.UNITS = {
  lfvc = { file = '01', history = 'Village and hamlet guerrillas: the part-time militia of the Front. Most are farmers by day, '
    .. 'organised in squads and platoons around their own village, given a few weeks of training at a local camp. They '
    .. 'carry old or captured weapons, lay booby traps, act as guides, porters and lookouts for the regular units, '
    .. 'and know every trail around their homes.' },
  rfvc = { file = '02', history = 'Full-time district and provincial companies and battalions. Recruited mostly from the best '
    .. 'of the local guerrillas and trained for some months in provincial camps, they fight inside their own province: '
    .. 'raids, ambushes and the defence of base areas, often with local force units as guides and reserves.' },
  mfvc = { file = '03', history = 'Regular battalions and regiments of the Liberation Army, under the military regions and COSVN. '
    .. 'Full-time soldiers with months of formal training, some of it in the North, and leaders schooled in the Viet '
    .. 'Minh war. Uniformed, well armed and disciplined; they move across provinces to mass for major attacks.' },
  nva = { file = '04', history = 'Regulars of the People\'s Army of Vietnam, sent south down the Ho Chi Minh trail. Mostly '
    .. 'conscripts given several months of infantry training in the North before a march of weeks or months. Most carry '
    .. 'an AK-47 or an SKS. RPD and RP-46 crews provide supporting fire. Scoped rifles are rare.' },
  commander = { file = '05', history = 'Military and political cadre: party members who lead the units and answer for them to the '
    .. 'Front. Veterans, often of the war against the French, trained in command and political work. They carry maps, '
    .. 'orders and rosters, and rarely move without guards.' },
  counter = { file = '06', history = 'Hunter-killer teams raised to find and destroy allied reconnaissance teams. Picked men from '
    .. 'regular units, trained as trackers and fast-moving pursuit troops; they watch the likely landing zones, follow '
    .. 'a team\'s trail and try to fix it until the main force arrives.' },
  sniper = { file = '07', history = 'Marksmen picked from the regular units and trained in sniper courses: concealment, range '
    .. 'estimation and patience. They work alone or in pairs to cover trails and landing zones, harass, and pin a '
    .. 'patrol down for the units moving in behind it.' },
  daccong = { file = '08', history = 'Sappers trained to slip through the wire at firebases and airfields. They travel light, '
    .. 'with mud and charcoal rubbed into bare skin. Patrols report little warning before four stick grenades land in quick '
    .. 'succession. Once the grenades are gone, the sapper fights with his issued weapon.' },
}
I.EVERY = 5
I.SLOTS = { { 156, 254, -.05 }, { 304, 252, .04 }, { 156, 388, .03 }, { 304, 386, -.04 },
  { 528, 214, .05 }, { 694, 212, -.03 }, { 528, 352, .02 }, { 694, 352, -.04 } }

local function searched(p, id) return math.floor(num(p and p.reconEnemyIntel and p.reconEnemyIntel[id], 0)) end
local function wname(tag)
  if tag=='scopedGarand' then return 'M1 Garand (scoped)' end
  local w = reconWeaponByTag[tag]
  return w and w.name or tostring(tag)
end

function I.weaponTable(id,p)
  local pool,total=squad.STRAT.distribution(id,p)
  local list,shares={},{}
  local function add(name,n) shares[name]=(shares[name] or 0)+n end
  for _,entry in ipairs(pool) do
    local tag,n=entry[1],entry[2]
    local w=reconWeaponByTag[tag]
    if tag=='american' then
      add('Captured US weapon (any)',n)
    elseif tag=='vcRpd' then add(w.name,n)
    elseif w.mags and #w.mags>1 then
      for _,mag in ipairs(w.mags) do
        add(w.name..' ('..mag.rounds..' rds)',n/#w.mags)
      end
    elseif w.attach then
      -- Combine randomly selected optics with dedicated sniper issue.
      local options=w.attach[1].options
      for _,o in ipairs(options) do
        local name=o.weaponTag and wname(o.weaponTag) or w.name
        if o.id~='none' and not o.weaponTag then name=name..' ('..o.name..')' end
        add(name,n/#options)
      end
    else
      add(w.name,n)
    end
  end
  for name,n in pairs(shares) do list[#list+1]={name,100*n/total} end
  table.sort(list,function(a,b)
    if a[2]==b[2] then return a[1]<b[1] end
    return a[2]>b[2]
  end)
  return list
end

local function unitStats(id, p)
  local u = squad.VC.byId[id]
  local ready = squad.STRAT.value('vcSupplyStatus', p)
  return u, squad.STRAT.count(u.health, 'vcSupplyStatus'), math.max(1, u.combat + math.floor(ready)), ready
end

-- The dossier photo advances through the painted patrol uniforms with
-- each search, independently of the random look sequence used by spawns.
function I.portrait(u,n)
  if n<1 then return nil end
  local img=rawget(_G,squad.VC.lookTag(u,1+n%u.looks)..'_idle')
  if type(img)=='userdata' then return img end
  return image('reconVC'..u.art..'Stand')
end

-- Older files have search counts only. Give them a representative
-- weapon from the unit's pool until a new search records the actual one.
local issue={lfvc='vcMosin',rfvc='vcSks',mfvc='ak47',nva='vcRpd',
  commander='vcMat49',counter='vcMat49s',sniper='vcSvd',daccong='vcMosin'}
function I.portraitWeapon(p,u)
  local tag=p.reconIntelWeapons and p.reconIntelWeapons[u.id]
  local gun=tag and rawget(_G,'top_'..tag)
  if type(gun)=='userdata' then return gun end
  return rawget(_G,'top_'..issue[u.id])
end

local function polaroid(g, p, i, hot)
  local u = squad.VC.units[i]
  local sl = I.SLOTS[i]
  if not u or not sl then return end
  local n = searched(p, u.id)
  g.push('all')
  g.translate(sl[1] + 66, sl[2] + 58)
  g.rotate(sl[3])
  rect(g, ink, -62, -54, 132, 120, .45)
  rect(g, { 244, 239, 220 }, -66, -58, 132, 118)
  if hot then rect(g, red, -66, -58, 132, 118, .12) end
  rect(g, { 40, 44, 36 }, -58, -50, 116, 84)
  if n > 0 then
    local img=I.portrait(u,n)
    if img then
      local w,h=img:getDimensions()
      local scale=math.min(100/w,74/h)
      g.setColor(1,1,1,1)
      local gun=I.portraitWeapon(p,u)
      if gun then
        -- Same idle grip and 2:1 weapon/body scale as the Steam renderer.
        g.draw(gun,-6,-12,-1.1,scale*2,scale*2,gun:getWidth()/2+2,gun:getHeight()/2)
      end
      g.draw(img,-6,-12,0,scale,scale,w/2,h/2)
    end
  else
    intelLabel(g, '?', -58, -32, 116, 44, { 210, 200, 170 }, 'center')
  end
  intelLabel(g, n > 0 and u.name or 'UNKNOWN', -60, 37, 120, 12, ink, 'center')
  intelLabel(g, n .. ' searched', -60, 50, 120, 10, faint, 'center', true)
  g.pop()
end

function I.enemyHit(mx, my)
  for i = 1, #squad.VC.units do
    local sl = I.SLOTS[i]
    if sl and inRect(mx, my, sl[1], sl[2], 132, 118) then return i end
  end
end

-- the file over the desk: 300-980 x 60-670
local D = { x = 300, y = 56, w = 680, h = 616 }
function I.dossierHit(mx, my)
  if inRect(mx, my, D.x + D.w - 44, D.y + 10, 34, 32) then return 'dclose' end
  if inRect(mx, my, D.x + 24, D.y + D.h - 46, 120, 32) then return 'dprev' end
  if inRect(mx, my, D.x + D.w - 144, D.y + D.h - 46, 120, 32) then return 'dnext' end
  if inRect(mx, my, D.x, D.y, D.w, D.h) then return 'dsheet' end
  return 'dclose'
end

local function bars(g, x, y, w, rows)
  for r = 1, rows do
    local bw = (r == rows) and w * (0.45 + (r * 37 % 40) / 100) or w - (r * 23 % 40)
    rect(g, { 18, 16, 14 }, x, y + (r - 1) * 18, bw, 13)
  end
end

local function section(g, x, y, num_, title, open, draw, rows)
  intelLabel(g, num_ .. '.  ' .. title, x, y, 600, 15, red)
  if open then return draw(y + 24) end
  bars(g, x, y + 24, 600, rows)
  return y + 24 + rows * 18 + 10
end

function I.drawDossier(g, p, hot)
  local d = I.dossier
  local u = squad.VC.units[d.unit]
  local info = I.UNITS[u.id] or { file = '0' .. d.unit, history = '' }
  local n = searched(p, u.id)
  local open = math.floor(n / I.EVERY)               -- sections declassified
  g.push('all')
  rect(g, { 0, 0, 0 }, 0, 0, 1280, 720, .45)
  rect(g, ink, D.x + 9, D.y + 10, D.w, D.h, .5)
  rect(g, { 214, 202, 166 }, D.x, D.y, D.w, D.h)
  rect(g, cream, D.x + 6, D.y + 6, D.w - 12, D.h - 12, .7)
  for j = 1, 160 do rect(g, faint, D.x + 14 + (j * 157) % (D.w - 30), D.y + 14 + (j * 89) % (D.h - 30), 2 + j % 5, 2, .05) end
  stamp(g, 'TOP SECRET', D.x + 236, D.y + 18, 208, 26, -.03)
  intelLabel(g, 'MACV-SOG  /  S-2  /  ENEMY ORDER OF BATTLE', D.x + 30, D.y + 66, 620, 14, faint, 'center')
  intelLabel(g, 'FILE VC-OB-' .. info.file .. '      PAGE ' .. d.page .. ' OF 2', D.x + 30, D.y + 86, 620, 13, faint, 'center')
  rect(g, faint, D.x + 30, D.y + 108, D.w - 60, 2)
  local x, y = D.x + 40, D.y + 122
  intelLabel(g, 'SUBJECT:', x, y, 110, 17, ink)
  if n >= 1 then intelLabel(g, u.name:upper(), x + 120, y, 460, 17, ink) else bars(g, x + 120, y + 2, 300, 1) end
  intelLabel(g, 'BODIES EXAMINED: ' .. n, x, y + 26, 600, 13, faint, 'left', true)
  y = y + 56
  local wnd = D.w - 80
  if d.page == 1 then
    local _, hp, cbt, ready = unitStats(u.id, p)
    y = section(g, x, y, '1', 'BACKGROUND AND TRAINING', open >= 1, function(yy)
      intelLabel(g, info.history, x, yy, wnd, 15, ink, 'left', true)
      local face = squad.fileType(g)
      local sx = math.min(15 / 12.6, 1.45)
      local _, lines = face:getWrap(info.history, math.ceil(wnd / sx) + 1)
      return yy + #lines * 15 * 13 / 11 + 14
    end, 6)
    y = section(g, x, y, '2', 'STRENGTH', open >= 2, function(yy)
      intelLabel(g, string.format('Starting health %d   (base %d, Readiness +%d%%)', hp, u.health, ready), x, yy, wnd, 15, ink, 'left', true)
      return yy + 34
    end, 1)
    y = section(g, x, y, '3', 'COMBAT SKILL', open >= 3, function(yy)
      intelLabel(g, string.format('Combat %d   (base %d, Readiness +%d)', cbt, u.combat, math.floor(ready)), x, yy, wnd, 15, ink, 'left', true)
      return yy + 34
    end, 1)
  else
    section(g, x, y, '4', 'WEAPONS ISSUED', open >= 4, function(yy)
      local list = I.weaponTable(u.id, p)
      local step=math.min(26,math.floor(330/#list))
      local size=math.min(15,step-4)
      for _, row in ipairs(list) do
        intelLabel(g, row[1], x + 10, yy, 380, size, ink, 'left', true)
        intelLabel(g, string.format(u.id=='nva' and '%.3f%%' or '%.2f%%', row[2]), x + 400, yy, 160, size, red, 'right', true)
        rect(g, faint, x + 10, yy + step - 3, 550, 1, .35)
        yy = yy + step
      end
      if u.id~='counter' and u.id~='sniper' then
        local quality=math.floor(squad.STRAT.value('vcWeaponStatus',p))
        intelLabel(g,'Weapon quality +'..quality..'%  /  Automatic weapon weight x'..string.format('%.2f',1+quality/100),x+10,yy+6,560,12,faint,'left',true)
      end
      return yy
    end, 12)
  end
  -- what it takes to read more
  local nextAt = (open + 1) * I.EVERY
  local msg = n < 1 and 'No body of this unit has been searched yet.'
    or (open >= 4 and 'File complete.' or ('Next section declassified at ' .. nextAt .. ' bodies searched.'))
  intelLabel(g, msg, D.x + 150, D.y + D.h - 40, D.w - 300, 13, faint, 'center', true)
  -- page buttons and close
  rect(g, hot == 'dprev' and red or ink, D.x + 24, D.y + D.h - 46, 120, 32, d.page > 1 and .9 or .25)
  intelLabel(g, '< PAGE 1', D.x + 24, D.y + D.h - 38, 120, 15, cream, 'center')
  rect(g, hot == 'dnext' and red or ink, D.x + D.w - 144, D.y + D.h - 46, 120, 32, d.page < 2 and .9 or .25)
  intelLabel(g, 'PAGE 2 >', D.x + D.w - 144, D.y + D.h - 38, 120, 15, cream, 'center')
  rect(g, hot == 'dclose' and red or ink, D.x + D.w - 44, D.y + 10, 34, 32)
  intelLabel(g, 'X', D.x + D.w - 44, D.y + 13, 34, 21, cream, 'center')
  g.pop()
end


-- ---- HVTs (tab 4) -------------------------------------------------------------------
-- The current high value target (field/hvt): its photo and file, and the
-- three steps (find, fix, finish), the ones not done yet blacked out.
local function hvtBars(g, x, y, w, rows)
  for r = 1, rows do rect(g, { 18, 16, 14 }, x, y + (r - 1) * 16, w - (r * 29) % 60, 11) end
end
local function wrapH(g, s, w, sz)
  local face = squad.fileType(g)
  local sx = math.min(sz / 12.6, 1.45)
  local _, lines = face:getWrap(s, math.ceil(w / sx) + 1)
  return #lines * sz * 13 / 11
end
function I.drawHVT(g, p)
  local H = squad.HVT
  local h = p.reconHVT
  local k = h and H.KINDS[h.kind]
  -- the photo
  g.push('all')
  g.translate(298, 368)
  g.rotate(-.04)
  rect(g, ink, -98, -98, 204, 196, .45)
  rect(g, { 244, 239, 220 }, -102, -104, 204, 196)
  rect(g, { 40, 44, 36 }, -92, -94, 184, 140)
  local img = k and image(k.pic)
  if img then
    local s = 120 / math.max(img:getWidth(), img:getHeight())
    g.setColor(0.93, 0.92, 0.86, 1)
    g.draw(img, 0, -24, 0, s, s, img:getWidth() / 2, img:getHeight() / 2)
  else
    intelLabel(g, '?', -92, -60, 184, 64, { 210, 200, 170 }, 'center')
  end
  intelLabel(g, h and h.name or 'NO CURRENT HVT', -96, 54, 192, 13, ink, 'center')
  if k then intelLabel(g, k.title, -96, 72, 192, 11, faint, 'center', true) end
  g.pop()
  local done = p.reconHVTDone or {}
  intelLabel(g, 'HVTs eliminated: ' .. #done, 147, 482, 303, 13, red)
  if done[#done] then intelLabel(g, 'Last: ' .. tostring(done[#done].name), 147, 500, 303, 11, faint, 'left', true) end
  -- the file
  intelLabel(g, 'S-2 / HIGH VALUE TARGET', 514, 189, 260, 15, red)
  stamp(g, 'TOP SECRET', 700, 184, 140, 20, .05)
  local x, w, y = 514, 335, 222
  if not h then
    local msg = 'You haven\'t found any indication of a HVT in your AO yet. Recce the area and find clues about high value targets.'
    intelLabel(g, msg, x, y, w, 14, ink, 'left', true)
    y = y + wrapH(g, msg, w, 14) + 10
  else
    intelLabel(g, h.file or '', x, y, w, 13, ink, 'left', true)
    y = y + wrapH(g, h.file or '', w, 13) + 8
  end
  rect(g, faint, x, y, w, 2, .6)
  y = y + 10
  local steps = {
    { 'FIND', h and ('Clue: ' .. tostring(h.clue) .. '. Target identified and locked in.') or nil },
    { 'FIX', h and h.phase >= 2 and 'Target fixed. It will be in your AO on every mission until it is destroyed.' or nil,
      h and h.phase == 1 and (num(h.fix, 0) .. '% - each clue found adds 25%') or nil },
    { 'FINISH', nil },
  }
  for n, st in ipairs(steps) do
    intelLabel(g, n .. '.  ' .. st[1], x, y, 200, 14, red)
    y = y + 18
    if st[2] then
      intelLabel(g, st[2], x + 12, y, w - 12, 12, ink, 'left', true)
      y = y + wrapH(g, st[2], w - 12, 12) + 6
    else
      hvtBars(g, x + 12, y, w - 12, 2)
      if st[3] then intelLabel(g, st[3], x + 16, y + 34, w - 20, 11, red, 'left', true) y = y + 14 end
      y = y + 38
    end
  end
  intelLabel(g, 'Reward: ' .. H.XP .. ' XP', x, math.max(y, 548), w, 13, red)
end

local function document(g,x,y,r)
  g.push()
  g.translate(x,y)
  g.rotate(r)
  rect(g,ink,6,7,206,250,.48)
  rect(g,{207,193,154},0,0,206,250)
  rect(g,cream,4,4,198,242,.63)
  stamp(g,'CLASSIFIED',22,17,122,19,-.04)
  for j=1,13 do
    rect(g,ink,19,57+j*11,167-(j*29)%62,j==4 and 8 or 3,j==4 and .9 or .38)
  end
  g.pop()
end

-- Sample the actual three scenes at the resolution of the printed photos.
local function photo(g,n,x,y,angle)
  local img = image('reconIntelPhoto'..n)
  if not img then return end
  if not I.mono then
    I.mono = g.newShader([[
      vec4 effect(vec4 color, Image src, vec2 uv, vec2 screen) {
        vec2 grid = vec2(112.0,63.0);
        vec2 pt = (floor(uv*grid)+0.5)/grid;
        vec3 rgb = vec3(0.0);
        for (int i=-1; i<=1; ++i) {
          for (int j=-1; j<=1; ++j) {
            rgb += Texel(src,pt+vec2(float(i),float(j))/(grid*3.0)).rgb/9.0;
          }
        }
        float v = dot(rgb,vec3(0.299,0.587,0.114));
        v = floor(clamp((v-0.23)*1.7+0.34,0.0,1.0)*16.0+0.5)/16.0;
        return vec4(vec3(v),1.0);
      }
    ]])
  end
  g.push('all')
  g.translate(x,y)
  g.rotate(angle)
  rect(g,{20,13,7},-116,-80,246,180,.54)
  rect(g,{188,177,151},-123,-88,246,179)
  rect(g,{244,239,220},-123,-90,246,178)
  rect(g,ink,-114,-82,228,130)
  g.setColor(1,1,1,1)
  g.setShader(I.mono)
  g.draw(img,-112,-80,0,224/img:getWidth(),126/img:getHeight())
  g.setShader()
  g.pop()
end

local function intelDesk(g)
  drawWood(g,720)
  local board = image(TABLE.img)
  rect(g,{14,9,5},TABLE.x+10,TABLE.y+10,board:getWidth()*TABLE.s,board:getHeight()*TABLE.s,.45)
  g.setColor(1,1,1,1)
  g.draw(board,TABLE.x,TABLE.y,0,TABLE.s,TABLE.s)
  document(g,105,275,-.18)
  document(g,174,379,.18)
  document(g,629,349,-.13)
  document(g,925,20,.11)
  document(g,1008,363,.19)
  photo(g,1,1037,185,-.098)
  photo(g,2,1060,356,.088)
  photo(g,3,1031,526,-.06)
  local cup=image('reconDeskCoffee')
  if cup then
    g.setColor(1,1,1,1)
    drawProp(g,{x=1163,y=625,r=-14,s=6},cup)
  end
end

local function intelFile(g,hot,index)
  rect(g,{23,14,6},115,161,796,452,.53)
  rect(g,{99,33,26},105,153,796,451)
  rect(g,{148,53,41},105,153,796,444)
  for i,t in ipairs(tabs) do
    local y=I.tab==i and 111 or 119
    rect(g,ink,t[2]+4,y+4,t[3],43,.55)
    rect(g,t[4],t[2],y,t[3],166-y)
    if hot=='tab' and index==i then rect(g,cream,t[2],y,t[3],166-y,.14) end
    intelLabel(g,t[1],t[2]+10,y+9,t[3]-20,19,cream,'center')
    if I.tab==i then rect(g,cream,t[2]+9,y+37,t[3]-18,4) end
  end
  rect(g,{172,144,98},120,167,764,420)
  rect(g,{225,209,167},118,162,359,420)
  rect(g,{238,225,188},482,162,401,420)
  for j=1,5 do
    rect(g,ink,478-4*j,162,4,420,.17/j)
    rect(g,ink,478+4*j,162,4,420,.19/j)
  end
  for j=1,380 do
    rect(g,faint,126+(j*157)%742,166+(j*137+math.floor(j/5)*13)%406,3+j%7,3,.045)
  end
  for _,y in ipairs({205,546}) do
    rect(g,ink,466,y,25,6,.42)
    rect(g,{142,136,111},467,y-2,23,5)
    rect(g,cream,469,y-2,18,2,.8)
  end
  rect(g,hot=='close' and red or ink,840,173,33,32)
  intelLabel(g,'X',840,175,33,21,cream,'center')
end

function I.draw(g,p)
  local hot,index=intelHit(love.mouse.getPosition())
  g.push('all')
  intelDesk(g)
  intelFile(g,hot,index)
  intelLabel(g,'INTELLIGENCE',147,178,303,30,ink)
  if I.tab==2 then
    stamp(g,'CLASSIFIED',704,178,116,17,-.055)
  else
    stamp(g,'CLASSIFIED',668,184,148,22,-.074)
  end
  intelLabel(g,'MACV   /   S-2   /   VIETNAM',148,216,305,15,faint)
  rect(g,faint,147,241,303,2)
  if I.tab==1 then
    for i,b in ipairs(briefs) do
      local y=252+(i-1)*65
      local active=i==I.choice
      rect(g,active and red or faint,147,y,303,59,active and 1 or (hot=='choice' and index==i and .26 or .11))
      intelLabel(g,b[1],159,y+18,220,19,active and cream or ink)
      intelLabel(g,'-'..b[2],380,y+16,55,21,active and cream or red,'right')
    end
    local b = briefs[I.choice]
    intelLabel(g,'S-2 / FILE 0'..I.choice,514,189,148,15,red)
    intelLabel(g,b[1],514,230,342,26,ink)
    intelLabel(g,b[3],514,274,336,18,ink,'left',true)
    rect(g,faint,514,363,337,2,.55)
    intelLabel(g,'RESULT',514,376,330,15,faint)
    intelLabel(g,b[4],514,403,337,20,red)
    local why=blocked(p,I.choice)
    local btn=why and {107,100,83} or (hot=='buy' and {63,91,47} or {52,69,41})
    rect(g,ink,517,473,337,52,.36)
    rect(g,btn,514,469,337,52)
    intelLabel(g,why or ('Spend '..b[2]..' intel'),514,481,337,22,cream,'center')
    if I.note then intelLabel(g,I.note,509,533,350,15,red,'center',true) end
  elseif I.tab==3 then
    local T=squad.STRAT
    local selected=(hot=='status' or hot=='reduce') and index
    for i,row in ipairs(T) do
      local y=252+(i-1)*44
      local v=T.value(row[1],p)
      rect(g,faint,147,y,242,40,selected==i and .26 or .09)
      intelLabel(g,row[2],154,y+11,155,17,ink)
      intelLabel(g,(v>0 and '+' or '')..v..'%',312,y+11,70,17,red,'right')
      rect(g,(num(p.reconIntel,50)>=5 and v>0) and red or faint,393,y,57,40,hot=='reduce' and selected==i and 1 or .81)
      intelLabel(g,'-1%',393,y+11,57,17,cream,'center')
    end
    intelLabel(g,'S-2 / SITREP',514,189,148,15,red)
    intelLabel(g,'Tactical situation',514,231,335,25,ink)
    rect(g,faint,514,268,335,2)
    intelLabel(g,selected and T[selected][2] or 'Enemy capabilities',514,287,335,20,red)
    intelLabel(g,selected and T[selected][3] or 'Move over an entry to see how it affects the campaign.',514,321,332,18,ink,'left',true)
    rect(g,faint,514,443,335,2)
    intelLabel(g,'Each -1% costs 5 intel.',514,465,335,19,ink)
    if I.note then intelLabel(g,I.note,514,512,335,16,red) end
  elseif I.tab==4 then
    I.drawHVT(g,p)
  elseif I.tab==2 then
    for i=1,#squad.VC.units do polaroid(g,p,i,hot=='enemy' and index==i) end
    intelLabel(g,'S-2 / ORDER OF BATTLE',510,182,182,15,red)
    intelLabel(g,'Search enemy dead to build the file. Click a photo to read it.',514,500,335,14,ink,'left',true)
  else
    intelLabel(g,tabs[I.tab][1],147,258,300,26,ink)
  end
  rect(g,ink,147,521,303,2,.5)
  intelLabel(g,'INTEL  '..math.floor(num(p.reconIntel,50)),147,535,98,17,red)
  intelLabel(g,'HEAT  '..math.floor(num(p.reconHeat,0)),259,535,86,17,ink)
  intelLabel(g,'MERIT  '..squad.MEMO.merit(p),354,535,96,17,ink,'right')
  if I.dossier then I.drawDossier(g,p,hot) end
  g.pop()
end
