--@export (none)
-- Flash's 25 px becomes 40 here, inside the VC's 60 px all-around scan.
-- Leave room for a manual rear attack before that scan can spot the Ranger.
local K = { REACH = 80, BEHIND = math.rad(100) }
squad.KNIFE = K

function K.victimFor(p, a)
  local best, bd = nil, K.REACH ^ 2
  for _, t in ipairs(p.deployedTroops) do
    if t.vc and squad.VC.isUnit(t) and num(t.dead,0)==0 and num(t.health,0)>0
      and t.vc.mode~='fight' and type(t.x)=='number' and type(t.y)=='number' then
      local dx, dy = a.x-t.x, a.y-t.y
      local d = dx*dx + dy*dy
      if d <= bd and (not best or d < bd)
        and math.abs(HELI.angleDiff(math.atan2(dy,dx),squad.VC.facing(t))) > K.BEHIND
        and squad.VC.sees(a.x,a.y,t.x,t.y) then
        best, bd = t, d
      end
    end
  end
  return best
end

-- Both the prompt and the click use the same world-space check. Recheck at
-- click time because the enemy can turn, move or spot us between frames.
local function knifePair(p, hint)
  if not session or not session.started or pause==1 or session.confirmLeave
    or R.mapOpen or RADIO.open or session.camera or RADIO.FAST.aiming()
    or session.formation or session.scatter or session.c4Aim or squad.MED.armed or not squad.STEALTH.covert() then return end
  local nearby
  for _,a in ipairs(p.deployedTroops) do
    if a.reconKnife and squad.MED.able(a) and num(a.pinned,0)==0
      and not a.reconExtracted and not a.reconEvacuated then
      if a.selected==true or a.selected==1 then
        local t=K.victimFor(p,a)
        if t then return a,t end
      elseif hint and not nearby then
        -- The game's move order clears selection on the way to the target.
        local t=K.victimFor(p,a)
        if t and num(t.flagged,0)>0 then nearby=a end
      end
    end
  end
  return nearby
end

function K.hud(g,p)
  local a,t=knifePair(p,true)
  if not a or (t and num(t.flagged,0)<=0) then return end
  local cx,cy=squad.VC.mouseWorld(p,640,360)
  local at=t or a
  local x,y=640+(at.x-cx)*ZOOM.z,360+(at.y-cy)*ZOOM.z
  if x<0 or y<0 or x>1280 or y>720 then return end
  local text=t and 'Right-click to take down' or 'Select Ranger for takedown'
  g.setFont(font(13))
  outlinedText(g,text,clamp(x-110,0,1060),clamp(y-27*ZOOM.z-20,4,640),220,'center',1,0.88,0.5,1)
end

function K.click(p)
  local a,t=knifePair(p,false)
  if not t then return false end
  a.rotation = math.atan2(a.y-t.y,a.x-t.x) + math.pi/2
  a.targetx,a.targety = a.x,a.y
  t.reconSilent = true
  t.health = -1
  if type(spawnBlood)=='function' then pcall(spawnBlood,t) end
  if type(death)=='function' then
    local ok,err=pcall(death,t)
    if not ok then log('Knife death error: '..tostring(err)) end
  end
  a.kills = num(a.kills,0)+1
  a.xp = num(a.xp,0)+5
  a.hthKills = num(a.hthKills,0)+1
  HELI.soundAt('cqcHit'..love.math.random(1,5),t.x,t.y,0.4)
  return true
end
