--@export drawDesk
-- ---- kill cards -------------------------------------------------------------
-- A bonus objective met on a successful mission earns a kill card: when the
-- report closes, the deck comes up on its own page; click it to draw.
-- Weapon and equipment cards come once and take effect at once. Cards that
-- stay in the deck until played. Mission cards can be returned before deployment.
squad.CARDS = {
  { id = 'ak47', title = 'AK-47', text = 'Captured AK-47s: the rifle joins the armory.', once = true },
  { id = 'intel', title = 'INTEL', hand = true, baseReward = 10, perTier = 5,
    describe = function(value) return '+' .. value .. ' intel from captured documents.' end,
    use = function(p, value) p.reconIntel = num(p.reconIntel, 50) + value end },
  {id='rangeDay',title='Range Day',hand=true,mission=true,baseReward=3,perTier=3,
    describe=function(v) return '+'..v..' CBT for each ranger.' end},
  {id='jungleTraining',title='Jungle Training',hand=true,mission=true,baseReward=5,perTier=5,
    describe=function(v) return '+'..v..'% ranger movement speed.' end},
  {id='airSuperiority',title='Air Superiority',hand=true,mission=true,baseReward=15,perTier=15,
    describe=function(v) return 'Reduce support cooldowns by '..v..'%.' end},
  {id='defector',title='Defector',hand=true,mission=true,baseReward=200,perTier=100,
    describe=function(v) return 'AI scout with '..(v/20)..' CBT and '..v..' px sight.' end},
  {id='layLow',title='Lay Low',hand=true,baseReward=5,perTier=5,
    describe=function(v) return 'Reduce campaign heat by '..v..'.' end,
    use=function(p,v)
      if num(p.reconHeat,0)<=0 then toast('Heat is already zero. Card kept.') return false end
      p.reconHeat=math.max(0,p.reconHeat-v)
    end},
  {id='opportunities',title='New Opportunities',hand=true,baseReward=1,perTier=1,
    describe=function(v) return 'Add '..v..(v==1 and ' mission.' or ' missions.') end,
    use=function(p,v)
      local board=BOARD.get(p)
      local start=#board.missions
      local used=p.reconMissionUsed
      p.reconMissionUsed={}
      for name,taken in pairs(used or {}) do p.reconMissionUsed[name]=taken end
      for n=1,v do
        BOARD.get(p,true)
        if #board.missions<start+n then
          for j=#board.missions,start+1,-1 do board.missions[j]=nil end
          p.reconMissionUsed=used
          toast('Not enough room on the board. Card kept.')
          return false
        end
      end
    end},
  {id='hearts',title='Hearts and Minds',hand=true,baseReward=1,perTier=1,
    describe=function(v) return 'Reduce all tactical variables by '..v..'%.' end,
    use=function(p,v)
      local changed=false
      for _,row in ipairs(squad.STRAT) do
        if squad.STRAT.value(row[1],p)>0 then
          squad.STRAT.change(p,row[1],-v)
          changed=true
        end
      end
      if not changed then toast('All tactical variables are zero. Card kept.') return false end
    end},
  {id='market',title='Black Market',hand=true,baseReward=1,perTier=1,
    describe=function(v) return 'Draw '..v..(v==1 and ' kill card.' or ' kill cards.') end,
    use=function(p,v)
      local results={}
      for i=1,v do results[i]=squad.drawCard(p) end
      squad.DECK.drawn,squad.DECK.tab,squad.DECK.page=results,4,1
    end},
  {id='paperwork',title='Detailed Paperwork',hand=true,baseReward=5,perTier=5,
    describe=function(v) return '+'..v..' merit.' end,
    use=function(p,v) squad.MEMO.addMerit(p,v) end},
  {id='chow',title='Good Chow',hand=true,baseReward=10,perTier=10,
    describe=function(v) return 'Restore '..v..' HP to every living ranger.' end,
    use=function(p,v)
      local healed=false
      for _,d in ipairs(p.reconRoster or {}) do
        local cap=num(d.maxHealth,100)
        if num(d.dead,0)==0 and num(d.health,cap)>0 and num(d.health,cap)<cap then
          d.health=math.min(cap,d.health+v)
          healed=true
        end
      end
      if not healed then toast('No wounded rangers. Good Chow kept in the deck.') return false end
    end},
  {id='experience',title='Field Experience',hand=true,baseReward=5000,perTier=5000,
    describe=function(v) return '+'..v..' profile XP.' end,
    use=function(p,v) squad.addCareerXP(p,v) end},
  {id='orange',title='Agent Orange',hand=true,mission=true,baseReward=30,perTier=10,
    describe=function(v) return 'Remove '..v..'% of the trees.' end},
  {id='cobra',title='Cobra Support',hand=true,mission=true,baseReward=1,perTier=1,
    describe=function(v) return 'Start with '..v..(v==1 and ' Cobra gunship.' or ' Cobra gunships.') end},
  {id='priority',title='Radio Priority',hand=true,mission=true,baseReward=15,perTier=10,
    describe=function(v) return '+'..v..'% radio success chance.' end},
  {id='payoff',title='Mission Payoff',hand=true,mission=true,baseReward=1.5,perTier=0.5,
    describe=function(v) return v..'x final mission XP.' end},
  {id='preflight',title='Birddog Preflight',hand=true,mission=true,baseReward=2,perTier=2,
    describe=function(v) return 'Start with '..v..' enemy assets spotted.' end},
}
for _,w in ipairs(RECON_WEAPONS.enemy) do
  if w.tag~='ak47' and not w.variantOnly then
    local art=w.artPrefix=='side_' and {'side_'..w.tag,unpack(w.crop)} or nil
    table.insert(squad.CARDS,{id=w.tag,title=w.name,text='Captured equipment added to the armory.',once=true,art=art})
  end
end
-- Shared permissions, independent of the weapon currently selected.
for _,card in ipairs({
  {id='m7a3cs',title='M7A3 CS',text='Unlocks three CS gas grenades per equipment slot.',art={'reconM7A3CS',3,7,36,34}},
  {id='m34wp',title='M34WP',text='Unlocks three white phosphorus grenades per equipment slot.',art={'reconM34WP',7,7,32,30}},
  {id='mk3a2',title='MK3A2',text='Unlocks three airburst grenades per equipment slot.',art={'reconMK3A2',3,7,36,34}},
  {id='scopes',title='Scopes',text='Unlocks scopes for the Mosin-Nagant, M1 Garand and M14.',art={'side_vcMosinPU',60,33,19,6}},
  {id='suppressor',title='Suppressor',text='Suppressors unlocked for compatible weapons.',art={'reconArt_reconPart_m16_supp',13,42,13,4}},
  {id='extendedMags',title='Extended mags',text='Larger magazines unlocked for compatible weapons.',art={'reconArt_m16_30',92,72,15,19}},
  {id='m203',title='M203',text='Underbarrel attachments unlocked for compatible weapons.',art={'reconArt_reconPart_m16_m203',25,41,31,11}}
}) do
  card.once=true
  squad.CARDS[#squad.CARDS+1]=card
end
squad.CARD = {}
for _, c in ipairs(squad.CARDS) do squad.CARD[c.id] = c end

-- Steam shuffleAbilities: each consecutive six promotes one tier.
squad.cardTiers = {'Bronze','Silver','Gold','Ruby','Skull'}
function squad.rollCardTier()
  local tier = 1
  while tier < #squad.cardTiers and love.math.random(1,6) == 6 do tier = tier + 1 end
  return tier
end

-- Save just ID and tier. Old hands stored bare IDs and retain base rewards.
-- Cache display data per tier so multiple copies never change one another.
function squad.handCard(entry)
  local record = type(entry)=='table'
  local card = squad.CARD[record and entry.id or entry]
  if not card or not card.hand then return nil end
  local tier = record and entry.rarity or 1
  if not squad.cardTiers[tier] then tier=1 end
  card.faces = card.faces or {}
  if not card.faces[tier] then
    local value = card.baseReward + (tier-1)*card.perTier
    card.faces[tier] = {id=card.id, title=card.title, hand=true, rarity=tier,
      reward=value, mission=card.mission, text=squad.cardTiers[tier]..'  '..card.describe(value), use=card.use}
  end
  return card.faces[tier]
end

function squad.drawCard(p)
  squad.migrateVariantUnlocks(p)
  if type(p.reconUnlocks) ~= 'table' then p.reconUnlocks = {} end
  local pool = {}
  for _, c in ipairs(squad.CARDS) do
    if not (c.once and p.reconUnlocks[c.id]) then pool[#pool + 1] = c end
  end
  local c = pool[love.math.random(1, #pool)]
  if c.once then p.reconUnlocks[c.id] = true squad.syncWeapons(p) end
  if c.hand then
    if type(p.reconHand) ~= 'table' then p.reconHand = {} end
    local entry = {id=c.id, rarity=squad.rollCardTier()}
    table.insert(p.reconHand, entry)
    c = squad.handCard(entry)
  end
  log('Kill card drawn: ' .. c.title)
  return c
end

-- Pending cards stay on the profile until deployment succeeds.
local Deck={tab=1,page=1,rows=6}
squad.DECK=Deck
function Deck.bonuses(p)
  local trees,assets,cobras,priority,xp=0,0,0,0,1
  local buffs={combat=0,speed=0,air=0,scouts={}}
  for _,entry in ipairs(p.reconNextCards or {}) do
    local c=squad.handCard(entry)
    if c and c.id=='orange' then trees=math.min(100,trees+c.reward)
    elseif c and c.id=='preflight' then assets=assets+c.reward
    elseif c and c.id=='cobra' then cobras=cobras+c.reward
    elseif c and c.id=='priority' then priority=priority+c.reward
    elseif c and c.id=='payoff' then xp=xp*c.reward
    elseif c and c.id=='rangeDay' then buffs.combat=buffs.combat+c.reward
    elseif c and c.id=='jungleTraining' then buffs.speed=buffs.speed+c.reward
    elseif c and c.id=='airSuperiority' then buffs.air=math.min(100,buffs.air+c.reward)
    elseif c and c.id=='defector' then table.insert(buffs.scouts,c.reward) end
  end
  return trees,assets,cobras,priority,xp,buffs
end

function squad.useHandCard(p,i)
  local c=squad.handCard(p.reconHand[i])
  if not c then return false end
  if c.mission then
    local trees,_,_,_,_,buffs=Deck.bonuses(p)
    if c.id=='airSuperiority' and buffs.air>=100 then
      toast('Support cooldowns already removed. Card kept.') return false
    end
    if c.id=='orange' and trees>=100 then
      toast('All trees are already marked for removal.') return false
    end
    p.reconNextCards=p.reconNextCards or {}
    table.insert(p.reconNextCards,p.reconHand[i])
  elseif c.use(p,c.reward)==false then return false end
  table.remove(p.reconHand,i)
  squad.SAVE.save('kill card played')
  playSound('paperGrab')
  toast((c.mission and 'Next mission  ' or 'Applied  ')..c.title..'   '..c.text)
  return true
end

-- Partial shuffle: exact sample without replacement, including stacked cards.
local function choose(items,n)
  n=math.min(n,#items)
  for i=1,n do
    local j=love.math.random(i,#items)
    items[i],items[j]=items[j],items[i]
  end
  for i=#items,n+1,-1 do items[i]=nil end
end
function Deck.deploy(p,field)
  if not p.reconNextCards or #p.reconNextCards==0 then return end
  local trees,assets,cobras,priority,xp,buffs=Deck.bonuses(p)
  if buffs.combat>0 or buffs.speed>0 then
    for _,pair in ipairs(session.refs) do
      local a=pair.field
      a.skill=num(a.skill,30)+buffs.combat
      a.speed=num(a.speed,1)*(1+buffs.speed/100)
    end
  end
  if buffs.air>0 then session.airReduction=buffs.air end
  if #buffs.scouts>0 then session.scoutOrders=buffs.scouts end
  if priority>0 then session.radioPriority=priority end
  if xp>1 then session.cardXP=xp end
  if cobras>0 then RADIO.COBRA.deploy(cobras) end
  if trees>0 then
    local live={}
    for _,o in ipairs(JUNGLE.canopy) do
      if not o.dead and o.kind=='tree' then live[#live+1]=o end
    end
    choose(live,math.floor(#live*trees/100+0.5))
    -- The visibility grid, LOS blockers and landing checks share these objects.
    for _,o in ipairs(live) do o.dead=true end
    JUNGLE.lastWin=nil
    JUNGLE.rebuildMapPoints()
  end
  if assets>0 then
    local targets={}
    for _,s in ipairs(squad.STRUCT.live) do
      if not s.spotted and not s.destroyed and not s.def.grouped and squad.PHOTO.asset(s) then
        targets[#targets+1]=s
      end
    end
    choose(targets,assets)
    -- Reveal actual sites without granting a ranger credit for an aerial find.
    squad.STRUCT.showGroup(field,targets)
  end
  p.reconNextCards=nil
  squad.SAVE.save('mission cards applied')
end

function Deck.hit(x,y) return inRect(x,y,370,579,62,76) or inRect(x,y,432,590,160,52) end
function squad.drawHand(g,p,mx,my)
  local hot=Deck.hit(mx,my)
  local y=hot and 581 or 585
  for i=2,0,-1 do REPORT.cardBack(g,380-i*4,y-i*2,47,66) end
  local count=#(p.reconHand or {})
  local queued=#(p.reconNextCards or {})
  g.setFont(inkFont(18))
  outlinedText(g,'KILL CARDS   '..count,439,596,230,'left',1,0.93,0.72,1)
  g.setFont(font(14))
  outlinedText(g,queued..' for next mission',439,619,230,'left',0.96,0.9,0.76,1)
  return hot
end
local tabs={'Available','Next mission','Permanent'}
local function entries(p)
  if Deck.tab==4 then return Deck.drawn end
  if Deck.tab==1 then return p.reconHand or {} end
  if Deck.tab==2 then return p.reconNextCards or {} end
  local unlocked={}
  for _,c in ipairs(squad.CARDS) do
    if c.once and p.reconUnlocks and p.reconUnlocks[c.id] then unlocked[#unlocked+1]=c end
  end
  return unlocked
end
local function page(p)
  local list=entries(p)
  local pages=math.max(1,math.ceil(#list/Deck.rows))
  Deck.page=clamp(Deck.page,1,pages)
  return list,pages,(Deck.page-1)*Deck.rows
end
local function face(entry)
  if Deck.tab>=3 then return entry end
  return squad.handCard(entry)
end
function Deck.at(p,x,y)
  if inRect(x,y,998,98,141,40) then return 'back' end
  for i=1,3 do
    if inRect(x,y,142+(i-1)*221,98,215,44) then return 'tab'..i end
  end
  local list,pages,offset=page(p)
  if Deck.page>1 and inRect(x,y,163,588,120,40) then return 'prev' end
  if Deck.page<pages and inRect(x,y,650,588,120,40) then return 'next' end
  for i=1,Deck.rows do
    if list[offset+i] and inRect(x,y,163,171+(i-1)*68,607,63) then return offset+i end
  end
end
function Deck.click(p,hit)
  if not hit then return end
  if type(hit)=='number' then
    if Deck.tab==1 then squad.useHandCard(p,hit)
    elseif Deck.tab==2 then
      local entry=table.remove(p.reconNextCards,hit)
      if entry then
        p.reconHand=p.reconHand or {}
        table.insert(p.reconHand,entry)
        squad.SAVE.save('kill card returned')
        playSound('paperGrab')
        toast('Returned to the deck.')
      end
    end
    return
  end
  if hit=='back' then desk.screen=nil
  elseif hit=='prev' then Deck.page=Deck.page-1
  elseif hit=='next' then Deck.page=Deck.page+1
  else Deck.tab,Deck.page=tonumber(hit:sub(4)),1 end
  playSound('paperGrab')
end

function Deck.draw(g,p)
  drawWood(g,720)
  drawTitle(g,'Kill Cards')
  local mx,my=love.mouse.getPosition()
  local hit=Deck.at(p,mx,my)
  local list,pages,offset=page(p)
  local ink={0.14,0.15,0.10}
  local paper={0.90,0.85,0.69}
  local light={0.99,0.94,0.79}
  local olive={0.21,0.25,0.15}
  local red={0.48,0.13,0.09}
  local function box(x,y,w,h,c)
    g.setColor(c[1],c[2],c[3],1)
    g.rectangle('fill',x,y,w,h)
  end
  local function label(s,x,y,w,size,c,align)
    local f=inkFont(size)
    g.setFont(f)
    g.setColor(c[1],c[2],c[3],1)
    g.printf(s,x,y,w,align or 'center')
  end
  local function button(id,s,x,y,w)
    box(x,y,w,40,hit==id and red or olive)
    label(s,x,y+7,w,20,light)
  end
  box(150,150,997,508,ink)
  box(142,142,997,508,paper)
  box(794,142,345,508,ink)
  for i,name in ipairs(tabs) do
    local x=142+(i-1)*221
    local active=i==Deck.tab
    box(x,98,215,44,active and paper or hit=='tab'..i and red or olive)
    label(name,x,107,215,21,active and ink or light)
  end
  if Deck.tab==4 then
    box(805,98,185,44,paper)
    label('Black Market',805,107,185,21,ink)
  end
  button('back','Back  [Esc]',998,98,141)
  local focus=type(hit)=='number' and hit or offset+1
  if #list==0 then
    label(({'No cards in hand','No cards queued','No equipment unlocked'})[Deck.tab],163,306,607,30,ink)
    label(({'Earn a mission bonus or brief contacts for a draw.',
      'Click a mission card in Available to queue it.',
      'Equipment cards unlock automatically when drawn.'})[Deck.tab],163,353,607,19,olive)
  end
  for i=1,Deck.rows do
    local index=offset+i
    local c=face(list[index])
    if c then
      local y=171+(i-1)*68
      local hot=hit==index
      box(163,y,607,63,hot and light or {0.84,0.79,0.62})
      box(163,y,5,63,hot and red or olive)
      local badge=c.rarity and rawget(_G,'rarity'..c.rarity)
      if badge then
        local w,h=badge:getDimensions()
        local k=math.min(40/w,36/h)
        g.setColor(1,1,1,1)
        g.draw(badge,198,y+31,0,k,k,w/2,h/2)
      else g.setColor(0.15,0.16,0.11,1) REPORT.spade(g,198,y+31,11) end
      label(c.title,231,y+5,383,21,ink,'left')
      label(c.text,231,y+33,401,16,olive,'left')
      local action=c.once and 'Unlocked' or Deck.tab==4 and 'In deck' or Deck.tab==2 and 'Return' or c.mission and 'Next mission' or 'Use now'
      label(action,635,y+18,126,19,c.once and olive or red)
    end
  end
  if Deck.page>1 then button('prev','< Previous',163,588,120) end
  if Deck.page<pages then button('next','Next >',650,588,120) end
  label(Deck.page..' / '..pages..'     '..#list..' cards',284,596,365,18,ink)
  local c=face(list[focus])
  local trees,assets,cobras,priority,xp,buffs=Deck.bonuses(p)
  local compact=buffs.combat+buffs.speed+buffs.air+#buffs.scouts>0
  local w=compact and 148 or 192
  local top=compact and 388 or 459
  if c then REPORT.cardFace(g,c,966-w/2,top-16-math.floor(w*110/78),w,w*110/78)
  else REPORT.cardBack(g,966-w/2,top-16-math.floor(w*110/78),w,w*110/78) end
  local n=#(p.reconNextCards or {})
  label('NEXT MISSION   /   '..n..' QUEUED',807,top,319,20,light)
  box(836,top+33,261,2,olive)
  local y=top+44
  local function summary(text)
    label(text,807,y,319,18,paper)
    y=y+(compact and 23 or 27)
  end
  if trees>0 then summary(trees..'% of trees removed') end
  if assets>0 then summary(assets..' assets spotted') end
  if cobras>0 then summary(cobras..(cobras==1 and ' Cobra gunship' or ' Cobra gunships')) end
  if priority>0 then summary('+'..priority..'% radio success chance') end
  if xp>1 then summary(string.format('%.6g',xp)..'x mission XP') end
  if buffs.combat>0 then summary('+'..buffs.combat..' ranger CBT') end
  if buffs.speed>0 then summary('+'..buffs.speed..'% movement speed') end
  if buffs.air>0 then summary('-'..buffs.air..'% support cooldowns') end
  if #buffs.scouts>0 then summary('Defectors   '..#buffs.scouts) end
  if n==0 then summary('No mission cards queued') end
end

function drawDesk(g)
  local mx, my = love.mouse.getPosition()
  local hover = deskItemAt(mx, my)
  drawWood(g, SCENE_H)
  g.setColor(0, 0, 0, 0.35)
  local tab = image(TABLE.img)
  g.rectangle('fill', TABLE.x + 10, TABLE.y + 10, tab:getWidth() * TABLE.s, tab:getHeight() * TABLE.s)
  g.setColor(1, 1, 1, 1)
  g.draw(tab, TABLE.x, TABLE.y, 0, TABLE.s, TABLE.s)

  for _, item in ipairs(DESK) do
    if item.id == 'map' then
      if not desk.mapImage then
        local ok, img = pcall(buildDeskMap)
        desk.mapImage = ok and img or false
      end
      if desk.mapImage then
        g.setColor(0, 0, 0, 0.35)
        g.rectangle('fill', DESK_MAP.x + 8, DESK_MAP.y + 8, DESK_MAP.tw * DESK_MAP.px, DESK_MAP.th * DESK_MAP.px)
        g.setColor(1, 1, 1, 1)
        g.draw(desk.mapImage, DESK_MAP.x, DESK_MAP.y, 0, DESK_MAP.px, DESK_MAP.px)
        local okB, errB = pcall(BOARD.draw, g, currentPlayer(), hover == item)
        if not okB then log('Board error: ' .. tostring(errB)) end
        drawMission(g)
      end
      desk.handHover=squad.drawHand(g,currentPlayer(),mx,my)
    elseif item.id == 'bullets' then
      local bullet = image('reconDeskBullet')
      if bullet then
        g.setColor(1, 1, 1, 1)
        for _, b in ipairs(desk.bullets) do
          drawProp(g, { x = b.x, y = b.y, r = b.r, s = R.BULLET_SCALE }, bullet)
        end
      end
    else
      local img = itemImage(item)
      if img then
        g.setColor(1, 1, 1, 1)
        drawProp(g, item, img)
        if item.id == 'memo' then pcall(squad.MEMO.drawBox, g, item, currentPlayer()) end
        if hover == item then
          g.setBlendMode('add')
          g.setColor(1, 1, 1, 0.22)
          drawProp(g, item, img)
          if item.id == 'memo' then pcall(squad.MEMO.drawBox, g, item, currentPlayer()) end
          g.setBlendMode('alpha')
        end
        if item.page then
          -- day count centred on the calendar page
          local w, h = img:getDimensions()
          local px, py, pw, ph = item.page[1], item.page[2], item.page[3], item.page[4]
          local cx = item.x + (px + pw / 2 - w / 2) * item.s
          local cy = item.y + (py + ph / 2 - h / 2) * item.s
          -- pixel digits (3x5) on the calendar's own pixel grid
          local text = tostring(squad.days())
          local px = item.s
          local tw = (#text * 4 - 1) * px
          -- snapped to the prop's own pixels
          local gx, gy = item.x - w / 2 * px, item.y - h / 2 * px
          local x0 = gx + math.floor((cx - tw / 2 - gx) / px + 0.5) * px
          local y0 = gy + math.floor((cy - 2.5 * px - gy) / px + 0.5) * px
          g.setColor(0.10, 0.09, 0.08, 1)
          for i = 1, #text do
            local rows = desk.DIGITS[text:sub(i, i)]
            if rows then
              for r = 1, 5 do
                local row = rows[r]
                for c = 1, 3 do
                  if row:sub(c, c) == '#' then
                    g.rectangle('fill', x0 + ((i - 1) * 4 + c - 1) * px, y0 + (r - 1) * px, px, px)
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  if desk.handHover then
    drawTitle(g, 'Kill Cards')
    g.setFont(inkFont(18))
    outlinedText(g,'Click to open the deck',0,70,1280,'center',0.98,0.88,0.57,1)
  elseif hover and hover.id == 'calendar' then
    local p=currentPlayer()
    drawTitle(g, string.format('Tour %d  -  %d%% chance of another tour',squad.career(p).tours,squad.MEMO.merit(p)))
  elseif hover and hover.id == 'map' then
    -- over the map: only a mission's red X has a title
    local m = BOARD.missionAt(currentPlayer(), mx, my)
    drawTitle(g, m and ('Operation ' .. m.name .. ' - ' .. BOARD.typeName(BOARD.mission(m).kind)) or nil)
  else
    drawTitle(g, hover and hover.name)
  end
end

