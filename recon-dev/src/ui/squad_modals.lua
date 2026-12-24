--@export modalTarget, modalAction
-- equipment folder layout. Left page: the items as a grid of tiles (4 a
-- row, room for 20; hover for details on the right page, click to add),
-- then the soldier's carried slots (click to take out).
SQ.KIT_LABEL_Y = 474
function SQ.tileRect(i)
  return 296 + ((i - 1) % 4) * 82, 175 + math.floor((i - 1) / 4) * 59, 78, 56
end
function SQ.slotRect(i)
  return 305 + (i - 1) * 80, 500, 70, 70
end
SQ.equipMsg, SQ.equipMsgT = nil, 0

function modalTarget(mx, my)
  if squadModal == 'customize' then
    if inRect(mx, my, SQ.HF_CLOSE.x, SQ.HF_CLOSE.y, SQ.HF_CLOSE.w, SQ.HF_CLOSE.h) then return 'close' end
    if not inRect(mx, my, SQ.HF.x - 18, SQ.HF.y, SQ.HF.w + 18, SQ.HF.h) then return 'close' end
  else
    if inRect(mx, my, SQ.MF_CLOSE.x, SQ.MF_CLOSE.y, SQ.MF_CLOSE.w, SQ.MF_CLOSE.h) then return 'close' end
    if not inRect(mx, my, SQ.MF.x, SQ.MF.y - 18, SQ.MF.w, SQ.MF.h + 18) then return 'close' end
  end
  if squadModal == 'weapons' then
    for i = 1, #RECON_WEAPONS do
      local x, y, cw, ch = SQ.cardRect(i)
      if inRect(mx, my, x, y, cw, ch) then return 'card:' .. i end
    end
    if inRect(mx, my, SQ.CUSTOM_BTN.x, SQ.CUSTOM_BTN.y, SQ.CUSTOM_BTN.w, SQ.CUSTOM_BTN.h) then return 'customize' end
    if inRect(mx, my, SQ.MAG_DN.x, SQ.MAG_DN.y, SQ.MAG_DN.w, SQ.MAG_DN.h) then return 'magdn' end
    if inRect(mx, my, SQ.MAG_UP.x, SQ.MAG_UP.y, SQ.MAG_UP.w, SQ.MAG_UP.h) then return 'magup' end
  elseif squadModal == 'pistols' then
    for i = 1, #squad.pistolsUnlocked() do
      local x, y, cw, ch = SQ.cardRect(i)
      if inRect(mx, my, x, y, cw, ch) then return 'pcard:' .. i end
    end
  elseif squadModal == 'customize' then
    local _, cur = soldierWeapon(focused())
    for r, row in ipairs(SQ.customRows(cur)) do
      for i in ipairs(row.options) do
        local x, y, bw, bh = SQ.optRect(r, i)
        if inRect(mx, my, x, y, bw, bh) then return 'opt:' .. r .. ':' .. i end
      end
    end
    if inRect(mx, my, SQ.BACK2.x, SQ.BACK2.y, SQ.BACK2.w, SQ.BACK2.h) then return 'back' end
  elseif squadModal == 'equipment' then
    for i = 1, #squad.ITEMS do
      local x, y, w, h = SQ.tileRect(i)
      if inRect(mx, my, x, y, w, h) then return 'item:' .. i end
    end
    for i = 1, squad.KIT_MAX do
      local x, y, w, h = SQ.slotRect(i)
      if inRect(mx, my, x, y, w, h) then return 'slot:' .. i end
    end
  end
  return nil
end

function modalAction(t)
  local dude = focused()
  if not dude or not t then return end
  local rw, cur = soldierWeapon(dude)
  if t == 'close' then
    squadModal = nil
    playSound('paperGrab')
  elseif t == 'customize' then
    squadModal = 'customize'
    playSound('paperSound')
  elseif t == 'back' then
    squadModal = 'weapons'
    playSound('paperSound')
  elseif t:match('^card:') then
    local w = RECON_WEAPONS[tonumber(t:sub(6))]
    if w and w ~= cur then
      dude.reconWeapon = { base = w.tag, rounds = w.defaultMag }
      dude.reconMags = nil                          -- the new weapon's usual load
    end
    playSound('weaponInspect' .. love.math.random(1, 5))
  elseif t:match('^pcard:') then
    local w = squad.pistolsUnlocked()[tonumber(t:sub(7))]
    if w then dude.reconPistol = w.tag end
    playSound('weaponInspect' .. love.math.random(1, 5))
  elseif t == 'magdn' or t == 'magup' then
    local n = squad.mags(dude) + (t == 'magup' and 1 or -1)
    if n >= 0 and n <= squad.magsMax(dude) then
      dude.reconMags = n
      playSound(t == 'magup' and ('magIn' .. love.math.random(1, 5)) or ('magPouch' .. love.math.random(1, 4)))
    else
      playSound('neg' .. love.math.random(1, 15))
    end
  elseif t:match('^item:') then
    local it = squad.ITEMS[tonumber(t:sub(6)) or 0]
    if it then
      local ok, why = squad.addItem(dude, it.id)
      if ok then
        playSound('magPouch' .. love.math.random(1, 4))
        log(string.format('%s carries: %s', tostring(dude.name), table.concat(squad.kit(dude), ', ')))
      else
        SQ.equipMsg, SQ.equipMsgT = why, love.timer.getTime() + 2
        playSound('neg' .. love.math.random(1, 15))
      end
    end
  elseif t:match('^slot:') then
    local kit = squad.kit(dude)
    local i = tonumber(t:sub(6))
    if kit[i] then
      table.remove(kit, i)
      playSound('weaponInspect' .. love.math.random(1, 5))
    end
  elseif t:match('^opt:') then
    local r, i = t:match('^opt:(%d+):(%d+)$')
    local row = SQ.customRows(cur)[tonumber(r)]
    local o = row and row.options[tonumber(i)]
    if o then
      local need=squad.optionLock(cur,row.key,o)
      if need then toast('Kill card required - '..squad.CARD[need].title) return end
      if row.key == 'rounds' then
        rw.rounds = o.rounds
        playSound('magIn' .. love.math.random(1, 5))
      else
        rw[row.key] = o.id
        playSound('weaponInspect' .. love.math.random(1, 5))
      end
      log(string.format('%s: %s, %s', tostring(dude.name), cur.name, SQ.setupText(cur, rw)))
    end
  end
end

