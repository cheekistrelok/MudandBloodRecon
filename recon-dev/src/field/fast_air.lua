--@export (none)
-- One accepted pass at a time. All coordinates are in the mission world.
local flight={length=800,half=125}
RADIO.FAST=flight
-- Close air support radio talk. A new flight answers each request (callsign
-- picked then); %s in a line is the flight's callsign.
flight.CALLSIGNS={'Hobo','Sandy','Gunfighter','Blade','Panther','Dragon','Sabre','Tiger','Viper','Hellborne','Misty','Bulldog'}
flight.NUMBERS={'Two-One','One-Three','Zero-Two','Four-One','Three-Two','One-One','Two-Four'}
local phrases={
  mk82={
    ask={'%s, Birch Six. Troops in contact. Request one Mk 82 on my mark, over.',
      'Birch Six to %s. We have enemy in the treeline. Can you put a five-hundred pounder on them? Over.',
      '%s, this is Birch Six. Request immediate air, one Mk 82, single release. Will mark target, over.',
      'Birch Six calling %s. Need a heavy drop on a bunker line. One Mk 82, how copy? Over.',
      '%s, Birch. We are compromised and taking fire. Need that five-hundred, over.',
      '%s, Birch Six. Dug-in enemy, small arms will not move them. One bomb on my mark, over.'},
    ready={'Copy one Mk 82, Birch. Standing by for your mark.',
      'Roger, Birch Six. Five-hundred pounder is hot, waiting on your mark.',
      'Solid copy. Rolling in from the east, give me a mark.',
      'Birch, we have one Snake left on the rack. Mark your target.',
      'Copy, one Mk 82 armed. Show me where you want it.'},
    confirm={'Mark in sight. One away.','Pickle, pickle. Bomb away, Birch.','Have your mark. Releasing now.',
      'Visual on the mark. Snake away, keep your heads down.','Off target. One Mk 82 released.'}},
  cannon={
    ask={'%s, Birch Six. Request a gun run, twenty mike-mike on my mark, over.',
      'Birch to %s. Enemy in the open. Can you strafe that treeline with your guns? Over.',
      '%s, this is Birch Six. Need a guns pass along the trail. Will mark the run line, over.',
      'Birch Six calling %s. Hose down that trail with your cannon, over.',
      '%s, Birch. Request strafe, troops in contact. Marking the line for you, over.',
      '%s, Birch Six. They are moving along the stream bed. Guns only, over.'},
    ready={'Copy guns, Birch. Mark the line.','Roger, twenty mike-mike hot. Give me a run-in heading.',
      'Guns armed, Birch. Waiting on your mark.','Copy strafe. Coming around for a guns pass.',
      'Birch, guns are hot. Show me the line.'},
    confirm={'Tally your mark. In hot with guns.','Line in sight. Guns, guns, guns.','Rolling in, cannon hot.',
      'Have the run line. Strafing now.','Tally. In from the north with guns.'}},
  napalm={
    ask={'%s, Birch Six. Request napalm on my mark, troops in contact, over.',
      'Birch to %s. Enemy dug in along the trail. Need nape, over.',
      '%s, this is Birch Six. Can you lay napalm down that treeline? Will mark, over.',
      'Birch Six calling %s. Requesting a napalm run. We will mark the line, over.',
      '%s, Birch. They are coming through the trees. Burn them out, over.',
      '%s, Birch Six. Bunkers in the bamboo. We need fire on them, over.'},
    ready={'Copy napalm, Birch. Two cans on board.','Roger, nape is hot. Mark your line.',
      'Birch, we have napalm. Give me the run-in.','Copy, two tanks of nape ready. Waiting on your mark.',
      'Napalm armed, Birch Six. Show me the line.'},
    confirm={'Have your mark. Nape away.','Line in sight. Cans away, heads down.','Tally the mark. Dropping napalm now.',
      'In hot with napalm. Released.','Visual on your line. Burning it.'}}
}
function flight.request(opt)
  flight.cs=RADIO.pick(flight.CALLSIGNS)..' '..RADIO.pick(flight.NUMBERS)
  return string.format(RADIO.pick(phrases[opt.call].ask),flight.cs)
end
local function cs() return flight.cs or 'Viper Two-One' end
function flight.aiming()
  return RADIO.air and RADIO.air.phase=='aim'
end
function flight.accept(opt)
  local seconds=love.math.random(7,14)
  local response=cs()..': '..RADIO.pick(phrases[opt.call].ready)..' '..RADIO.pick({
    'On station for %d seconds.','I have %d seconds of fuel for this.','Mark within %d seconds.',
    'You have %d seconds, Birch.'}):format(seconds)..RADIO.turnaround('fast')
  RADIO.air={phase='aim',opt=opt,time=seconds,response=response}
  RADIO.answer(response)
  playSound('reconRadioCall')
  RADIO.open,RADIO.logOpen,RADIO.press,R.mapOpen=false,false,nil,false
end
local function overflight(a)
  a.phase,a.elapsed='fly',0
  a.angle=a.angle or -.28
  playSound('reconJetFlyby')
end
function flight.abort(manual)
  local a=RADIO.air
  if not flight.aiming() then return end
  a.request=nil
  a.response=cs()..': '..(manual and RADIO.pick({'Copy, pass cancelled. Flying over.',
    'Roger, aborting. Coming off dry.','Copy abort, Birch. Passing overhead.'}) or RADIO.pick({
    'No mark, Birch. Passing overhead, aborting.',
    'Bingo fuel, no mark. Coming off dry.',
    'Negative mark. Breaking off over your position.',
    'Lost you in the canopy, Birch. Aborting the pass.'}))
  RADIO.popup=nil
  RADIO.answer(a.response)
  playSound('reconRadioCall')
  overflight(a)
end

-- Distance to the closest point of the footprint, including the far end.
local function proximity(m,x,y)
  local dx,dy=x-m.x,y-m.y
  if not m.ux then return dx*dx+dy*dy end
  local along=dx*m.ux+dy*m.uy
  local side=math.abs(dy*m.ux-dx*m.uy)
  return math.max(0,-along,along-flight.length)^2+math.max(0,side-flight.half)^2
end
function flight.mark(p,a,x,y)
  local m={x=a.x or x,y=a.y or y}
  if a.x then
    local dx,dy=x-a.x,y-a.y
    local distance=math.sqrt(dx*dx+dy*dy)
    if distance<2 then m.invalid='Move cursor to set direction' return m end
    m.ux,m.uy=dx/distance,dy/distance
    m.angle=math.atan2(dy,dx)
  end
  local w,h=R.mapW,R.mapH
  local ex,ey=m.x+(m.ux or 0)*flight.length,m.y+(m.uy or 0)*flight.length
  local px,py=math.abs(m.uy or 0)*flight.half,math.abs(m.ux or 0)*flight.half
  if math.min(m.x,ex)<px or math.max(m.x,ex)>w-px or math.min(m.y,ey)<py or math.max(m.y,ey)>h-py then
    m.invalid='Outside map'
  end
  for _,s in ipairs(p.deployedTroops or {}) do
    if s.faction=='allied' and num(s.dead,0)==0 and num(s.health,1)>0 and s.x and s.y
      and proximity(m,s.x,s.y)<=1000^2 then m.close=true break end
  end
  return m
end
function flight.click(p,mx,my,button)
  local a=RADIO.air
  if not flight.aiming() then return end
  if button==2 then
    if a.x then a.x,a.y=nil,nil else flight.abort(true) end
    return
  end
  if ZOOM.overHud(mx,my) then return end
  local m=flight.mark(p,a,squad.VC.mouseWorld(p,mx,my))
  if m.invalid then return end
  if a.opt.call~='mk82' and not a.x then a.x,a.y=m.x,m.y return end
  a.mark,a.angle,a.phase,a.time=m,m.angle,'inbound',1.6
  local label=a.opt.label
  if m.close then
    a.request='Birch Six: '..string.format(RADIO.pick({
      'Danger close! %s, now! We are pinned down!',
      'Danger close, danger close! Put the %s on my mark!',
      'They are right on top of us! %s on my mark, danger close!',
      'Danger close! I accept responsibility. Bring the %s in!'}),label)
    a.response=cs()..': '..string.format(RADIO.pick({
      'Danger close, copy! %s inbound! Get down!',
      'Heads down, Birch! Danger close! %s coming in!',
      'Copy danger close, your initials! %s on the way!',
      'Roger danger close! Eat dirt, Birch! %s in hot!'}),label)
  else
    a.request='Birch Six: '..string.format(RADIO.pick({
      'Mark is out. Cleared hot, %s.','That is our mark. Bring in the %s.',
      'Birch has the mark down. You are cleared hot for %s.','Mark is on the deck. Cleared hot, %s, over.',
      'You see our mark? Put the %s right there.'}),label)
    a.response=cs()..': '..RADIO.pick(phrases[a.opt.call].confirm)
  end
  RADIO.say(a.request)
  RADIO.popup={call=a.request,t=8}
  RADIO.answer(a.response)
  playSound('reconRadioCall')
end

local function ignite(p,m)
  for _,group in ipairs({p.deployedTroops or {},p.deployedVehicles or {},p.neutrals or {}}) do
    for _,s in ipairs(group) do
      if s.x and s.y and num(s.dead,0)==0 and num(s.health,1)>0 and proximity(m,s.x,s.y)==0 then
        s.onFire=1
      end
    end
  end
end
function flight.update(p,dt)
  local a=RADIO.air
  if a.phase=='fly' then
    a.elapsed=a.elapsed+dt
    if a.elapsed>=3.6 then RADIO.air=nil end
    return
  end
  if a.phase=='aim' or a.phase=='inbound' then
    a.time=a.time-dt
    if a.phase=='inbound' and a.opt.call=='napalm' and a.time<=.55 and not a.soundStarted then
      playSound('reconNapalm')
      a.soundStarted=true
    end
    if a.time>0 then return end
    if a.phase=='aim' then flight.abort(false) return end
    if a.opt.call=='mk82' then
      createExplosion('reconMk82',a.mark.x,a.mark.y)
      overflight(a)
      return
    end
    a.phase,a.shots,a.elapsed='run',0,0
    if a.opt.call=='napalm' then ignite(p,a.mark)
    else playSound('p47FiringSound') end
  end
  local m=a.mark
  local guns=a.opt.call=='cannon'
  local count=guns and 96 or 48
  a.elapsed=a.elapsed+dt
  -- Meter work even on a slow frame. Do not lose the tail of the run.
  local due=math.min(count,a.shots+4,1+math.floor(a.elapsed*count/2.4))
  local rnd=love.math.random
  while a.shots<due do
    local i=a.shots
    local along=(i+rnd())/count*flight.length
    local side=guns and (rnd()+rnd()-1)*flight.half or ((i%3)+rnd()*.7+.15-1.5)*flight.half/1.5
    local x,y=m.x+along*m.ux-side*m.uy,m.y+along*m.uy+side*m.ux
    if guns then createExplosion('flakExplosion',x,y)
    else createFire(x,y,rnd(5,10)) end
    a.shots=i+1
  end
  if a.shots==count then overflight(a) end
end

-- Flash jetmc is a moving silhouette, with its nose pointing left.
function flight.fly(g)
  local a=RADIO.air
  -- 0.126 s across (v0.52.4: 30% slower than v0.52.2's 0.088 s), centred
  -- on the loudest moment of reconJetFlyby (2.30 s)
  local dur=.088/.7
  local t0=2.30-dur/2
  if a.phase~='fly' or not reconFastJet or a.elapsed<t0 or a.elapsed>t0+dur then return end
  local distance=((a.elapsed-t0)/dur-.5)*2020
  g.push('all')
  g.setColor(0,0,0,.61)
  g.draw(reconFastJet,640+math.cos(a.angle)*distance,360+math.sin(a.angle)*distance,
    a.angle+math.pi,1,1,reconFastJet:getWidth()/2,reconFastJet:getHeight()/2)
  g.pop()
end

-- no box behind it: outlined text, like the radio's own lines
local function fastPanel(g,text,detail,warning)
  local face=inkFont(19)
  g.setFont(face)
  local r,gg,b=1,warning and .34 or .88,warning and .21 or .57
  if face:getWidth(text)>900 then g.setFont(font(16)) end
  outlinedText(g,text,140,28,1000,'center',r,gg,b,1)
  if detail then
    g.setFont(font(15))
    outlinedText(g,detail,190,56,900,'center',.97,.95,.82,1)
  end
end
function flight.draw(g,p)
  local a=RADIO.air
  if RADIO.open or R.mapOpen then return end
  g.push('all')
  if a.phase~='aim' then
    fastPanel(g,a.request or a.response,a.request and a.response,a.mark and a.mark.close)
    g.pop()
    return
  end
  local mx,my=love.mouse.getPosition()
  local m=flight.mark(p,a,squad.VC.mouseWorld(p,mx,my))
  local warn=m.invalid or m.close
  local red,green,blue=1,warn and .28 or .85,warn and .16 or .36
  local hint=a.opt.call=='mk82' and 'Click to mark bomb' or (a.x and 'Click direction   /   Right click to reset' or 'Click start of pass')
  if ZOOM.overHud(mx,my) then hint='Move onto the map'
  elseif m.invalid then hint=m.invalid..(a.x and '   /   Right click to reset' or '') end
  if a.x then
    local centerX,centerY=squad.VC.mouseWorld(p,640,360)
    local z=ZOOM.z
    g.push()
    g.translate(640+(a.x-centerX)*z,360+(a.y-centerY)*z)
    g.setLineWidth(2)
    g.setColor(red,green,blue,1)
    g.circle('line',0,0,7)
    if m.angle then
      g.rotate(m.angle)
      local w,h=flight.length*z,flight.half*z
      g.setColor(red,green,blue,.23)
      g.rectangle('fill',0,-h,w,2*h)
      g.setColor(red,green,blue,.94)
      g.rectangle('line',0,-h,w,2*h)
      g.line(0,0,w,0)
      for i=1,3 do
        local x=i*w/4
        g.line(x-10,-8,x,0,x-10,8)
      end
    end
    g.pop()
  end
  fastPanel(g,string.format('FAST AIR    /    %s    /    %.1f s    /    %s',a.opt.label,a.time,hint),
    (m.close and 'DANGER CLOSE    /    ' or '')..a.response,warn)
  for i=1,2 do
    if i==1 then g.setColor(0,0,0,.82) g.setLineWidth(4)
    else g.setColor(red,green,blue,1) g.setLineWidth(2) end
    g.circle('line',mx,my,12)
    for _,s in ipairs({-1,1}) do
      g.line(mx+5*s,my,mx+21*s,my)
      g.line(mx,my+5*s,mx,my+21*s)
    end
  end
  g.pop()
end
