--@export (none)
-- ---------------------------------------------------------------------------
BOARD.PROVINCES = { 'Quang Tri', 'Thua Thien', 'Quang Nam', 'Quang Tin', 'Quang Ngai', 'Kontum', 'Pleiku',
  'Binh Dinh', 'Darlac', 'Phuoc Long', 'Binh Long', 'Tay Ninh', 'Hau Nghia', 'Long An', 'Binh Duong' }
BOARD.FIREBASES = { 'Ripcord', 'Mary Ann', 'Kate', 'Fuller', 'Gibraltar', 'Crook', 'Bastogne', 'Birmingham',
  'Jamie', 'Ellen', 'Henderson', 'Cunningham', 'Tomahawk', 'Pace', 'Illingworth', 'Buttons' }
BOARD.TEXT = {
  recon = {
    'Infiltration routes off the Ho Chi Minh Trail are feeding fresh units into %s Province. Walk and map at least %d%% of this AO so MACV can choose the targets for the next Arc Light strikes. If Charlie learns we were here, he moves, and the bombs fall on empty jungle.',
    'Air recon cannot see through the triple canopy. II Field Force wants boots on %d%% of this ground before it commits a battalion to the valley; the trails, streams and clearings you plot will decide where the helicopters go in. Stay invisible.',
    'Firebase %s is blind to its west. Map %d%% of the AO to give its guns new registration points and approach routes. We need the terrain, not a body count: the less the enemy knows, the longer this sector stays quiet.',
    'Intelligence suspects a cache network feeding the local force in %s Province. Cover %d%% of the area, note every trail, bunker and rice store, and come back unseen. What you bring back decides where the next sweep goes.',
    'The dry-season offensive will need landing zones and a way through. Survey %d%% of this sector ahead of Operation %s; the planners in Saigon are building the whole campaign around your sketch map.',
  },
  headhunter = {
    'A Viet Cong cadre has been terrorising the hamlets of %s Province. Hunt them down: %d confirmed kills will break their grip on the villages before the elections, and show the people the government can protect them.',
    'Enemy couriers carry orders between COSVN and the local units through this AO. Kill at least %d of them and cut the chain of command before the offensive the intelligence boys keep warning about.',
    'Firebase %s has taken sniper and mortar fire for a week. Find the local force responsible and kill at least %d. Every night that firebase is under fire is a night its guns are not supporting our sweeps.',
    'The old man wants to bleed the enemy where he feels safe. Ambush his patrols and confirm %d kills, then get out before his reaction force arrives. A war of attrition is won one patrol at a time.',
    'Charlie owns this jungle at night. Change that: %d confirmed kills here will tell the cadres in %s Province that nowhere is safe for them, and tell Saigon this war can be fought on our terms.',
  },
}

local function patrolText(m)
  BOARD.mission(m)
  local rng = love.math.newRandomGenerator(num(m.seed, 1) % 2147483646 + 29)
  local list = BOARD.TEXT[m.kind] or BOARD.TEXT.recon
  local i = rng:random(1, #list)
  local prov = BOARD.PROVINCES[rng:random(1, #BOARD.PROVINCES)]
  local fb = BOARD.FIREBASES[rng:random(1, #BOARD.FIREBASES)]
  local other = MISSION_NAMES[rng:random(1, #MISSION_NAMES)]
  local t = list[i]
  local goal = m.goal
  if m.kind == 'recon' then
    if i == 1 or i == 4 then return string.format(t, prov, goal) end
    if i == 2 then return string.format(t, goal) end
    if i == 3 then return string.format(t, fb, goal) end
    return string.format(t, goal, other)
  end
  if i == 1 then return string.format(t, prov, goal) end
  if i == 2 or i == 4 then return string.format(t, goal) end
  if i == 3 then return string.format(t, fb, goal) end
  return string.format(t, goal, prov)
end

-- Seeded board entries keep their original kind and goal across saves.
BOARD.types = {'headhunter','recon','scout','surveillance','pilot','drop','pow','defend','attack','relay','wire','bda','breach','screen','deep','phoenix','peril','village'}
BOARD.tasks = {
 headhunter={'Hunter/Killer','Kill %d enemies.','safe'},
 recon={'Recce','Map %d%% of the AO.','quiet'},
 scout={'Scout','Survey the marked sector.','quiet'},
 surveillance={'Surveillance','Spot %d enemies alive.','passive','Division thinks a fresh battalion has slipped across the border. Get eyes on %d enemy troops and leave them alive through extraction. The brass needs a count before it pulls a company off the line.'},
 pilot={'Pilot Rescue','Recover the downed pilot.','safe','A Phantom went down north of the valley. The pilot saw where Charlie has been hiding his guns. Find the wreck, search it and walk him to the pickup before the enemy gets his story.'},
 drop={'Dead Drop','Collect the documents.','safe','Our man on the trail has hidden the next convoy schedule in a supply box. Walk in from the south and recover the papers. With those timings the Air Force can catch the trucks out in the open.'},
 pow={'POW Rescue','Bring prisoners home.','prisoners','Three of our boys are being held for questioning. One knows the routes our teams use across the border. Search the camp and escort the prisoners to the LZ. Bring back at least one.'},
 defend={'Defend','Hold the firebase.','safe','The gun crews pulled out of Firebase %s at first light. If Charlie takes that ridge he can close the supply road by sundown. Get a man inside the perimeter, hold for 150 seconds and break both attacks.'},
 attack={'Attack','Retake the firebase.','safe','Charlie took Firebase %s last night. From that hill he can see every truck we send up the valley. Kill the garrison and hold the position for 15 seconds so the guns can move back in.'},
 relay={'Radio Relay','Relay %d messages.','quiet','A patrol behind the ridge cannot reach its lift. Find high ground with TOC > Test RTX. Set the radio to Retransmit and pass %d messages, including their pickup request. Switch back to On for your own ride.'},
 wire={'Wire Tap','Bug the field wire.','fast','The local cadre has gone quiet on the air. Walk in from the south, find the field telephone line and plant a tap. A few hours on that wire could tell us where the next attack will fall.'},
 bda={'Battle Damage Assessment','Inspect %d impacts.','quiet','The pilots claim they knocked out a supply park. Battalion has men moving through there tomorrow and wants proof. Find and inspect all %d bomb craters so we know whether to send the jets back.'},
 breach={'Breach','Reach the northern exit on foot.','fast','The enemy has strung a line of posts across the valley. Enter from the south and reach the marked northern exit by any route. Look for a gap or punch through. The company follows your route tonight. Once the first man exits, the rest have 30 seconds.'},
 screen={'Screen','Report reinforcements.','safe','Our flank is wide open while the battalion crosses the river. Watch for NVA reinforcements from the north. Check SITREP for word of their arrival, then use TOC > Answer Query within five minutes. Call too early and the reserves will be out of position.'},
 deep={'Deep Recon','Survive 24 hours.','deep','Intelligence wants a full day behind the supply line to establish the traffic pattern. Go in at 0600 and stay alive for 24 hours without radio or support. Be at the original LZ at 0600 tomorrow. The pilot gets one pass.'},
 village={'Village Defense','Protect the informant.','safe','The only man in the district willing to name the local cadre has asked for protection. Find his village, hold the perimeter for 90 seconds and defeat both assaults. If the informant dies, every other door in the district closes.'},
 peril={'Rangers in Peril','Relieve the cut-off team.','safe','Four Rangers are cut off and holding a small perimeter. They have the location of a new supply trail and Charlie knows it. Reach their position and wipe out the troops surrounding them while at least one Ranger is still alive.'},
 phoenix={'Operation Phoenix','Cover the CIA meeting.','safe','A district chief is ready to give the Agency the names of the local underground. Both men are already on the ground. Reach them before the VC do and keep both alive until the 150-second defense is complete. Stop the patrols before they break up the meeting.'}
}
BOARD.bonuses={safe='Take no damage.',quiet='Extract undetected.',passive='Do not engage the enemy.',
 prisoners='Rescue all three POWs.',fast='Extract within five hours.',deep='Kill 25 or map 25%.'}
BOARD.scouts={
 'The battery at Firebase %s cannot reach the far side of the valley. Locate and survey the high ground for a new gun position before the infantry moves out.',
 'The engineers are ready to lift in a battery, but nobody has walked the proposed site. Find it and check the ground. A bad choice here leaves the next sweep without artillery.',
 'Convoys in %s Province have been hit three nights running. Find and survey the suspected staging area so battalion can decide where to put its blocking force.',
 'The mountains have cut communications with two forward companies. Locate and survey a possible relay site before the next push leaves them beyond the reach of our radios.'}
function BOARD.mission(m)
  -- Upgrade pending contracts from the old two-to-four impact board.
  if m.kind=='bda' and m.goal then m.goal=clamp(m.goal,4,5) end
  if m.kind and m.goal then return m end
  local rng=love.math.newRandomGenerator(num(m.seed,1)%2147483646+11)
  local k=BOARD.types[rng:random(1,#BOARD.types)]
  m.kind=k
  local limits={recon={15,35},headhunter={3,15},scout={1,4},surveillance={4,10},bda={4,5},relay={4,7}}
  m.goal=limits[k] and rng:random(unpack(limits[k])) or 1
  if k=='village' then m.structures={'village'} end
  return m
end
function BOARD.typeName(k) return BOARD.tasks[k][1] end
function BOARD.objectiveText(m)
  BOARD.mission(m)
  return string.format(BOARD.tasks[m.kind][2],m.goal)
end
function BOARD.bonusText(m)
  BOARD.mission(m)
  return BOARD.bonuses[BOARD.tasks[m.kind][3]]
end
function BOARD.brief(m)
  BOARD.mission(m)
  local t=BOARD.tasks[m.kind][4]
  if m.kind=='scout' then t=BOARD.scouts[m.goal] end
  if not t then t=patrolText(m)
  elseif m.kind=='scout' or m.kind=='attack' or m.kind=='defend' then
    local list=m.kind=='scout' and m.goal==3 and BOARD.PROVINCES or BOARD.FIREBASES
    t=string.format(t,list[num(m.seed,1)%#list+1])
  else t=string.format(t,m.goal) end
  if m.kind~='breach' and m.kind~='deep' then t=t..' Extract by Huey.' end
  return t
end
