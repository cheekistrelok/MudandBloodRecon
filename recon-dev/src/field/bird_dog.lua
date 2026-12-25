--@export (none)
-- ---------------------------------------------------------------------------
-- Bird dog (radio channel): an O-1 forward air controller makes one low pass
-- over the AO, as the old Recon flash game's bird dog: about 20 s later he
-- reports a grid for one unlocated mission site, otherwise a random unseen
-- structure and the hostiles within 800 px. Radio and log only. The ground
-- team still has to spot the site to reveal it or activate the objective.
-- Grid: the M map's square (A1-E5).
-- ---------------------------------------------------------------------------
local dog = { REPORT = 20, SOUND = 3.5 }
RADIO.BIRD = dog

dog.CALLSIGNS = { 'Covey', 'Jake', 'Bilk', 'Helix', 'Nail', 'Rustic', 'Sidewinder', 'Tamale', 'Rash', 'Raven' }
dog.NUMBERS = { 'Two-One', 'One-Four', 'Three-Zero', 'Five-Two', 'Two-Six', 'One-One' }

dog.ASK = {
  '{CS}, Birch Six. Request a low pass over our AO. Pass a grid on anything of interest, over.',
  "{CS}, this is Birch Six. Need eyes from above. Make a low pass and tell us what's built down there, over.",
  'Birch Six calling {CS}. Request visual recon of the AO. Bunkers, hootches, caches, anything dug in, over.',
  "{CS}, Birch. Can you drop down and take a look around our area? We'll keep our heads down, over.",
  '{CS}, Birch Six. Request low-level visual recon. Grid and a head count on anything you find, over.',
  '{CS}, Birch Six. We are blind under this canopy. One low pass, tell us where they live, over.',
}
dog.ACK = {
  'Roger, Birch Six. Coming down for a look. Give me about twenty seconds.',
  'Copy, Birch. Dropping to the treetops. Stand by.',
  'Birch Six, {CS}, wilco. Low pass over your AO, wait one.',
  "Roger that. One pass only, I'm not loitering down there. Stand by.",
  'Good copy, Birch. Turning inbound, low and slow. Keep your heads down.',
  "Copy your request. I'm two minutes out... make that twenty seconds. Wait one.",
}
local siteNames = {
  pilot='crash site', pow='POW camp', peril='cut-off patrol', phoenix='meeting site',
  village='village', relay='relay position', wire='field wire', breach='gap in the line',
  attack='firebase', defend='firebase', screen='observation post',
}
dog.OBJECTIVE = {
  'Birch Six, possible {SITE} in grid {GRID}. Canopy is thick. Confirm on the ground, over.',
  'Birch, check grid {GRID} for your {SITE}. Best I can give you from up here, over.',
  'Birch Six, I make your {SITE} somewhere in grid {GRID}. You have to pin it down on foot, over.',
}
dog.FOUND = {
  'Birch Six, {CS}. Be advised, {OBJ} at grid {GRID}. {WHO} Over.',
  'Birch, {CS}. Got {OBJ} at {GRID}. {WHO} How copy? Over.',
  '{CS} to Birch Six. Picked out {OBJ} on that pass, grid {GRID}. {WHO} Over.',
  'Birch Six, {CS}. Eyes on {OBJ} at grid {GRID}. {WHO} Plot it, over.',
  'Birch, coming off the pass now. {OBJC} at grid {GRID}. {WHO} Over.',
  'Birch Six, {CS}. Under the trees at {GRID} you have {OBJ}. {WHO} Over.',
}
dog.WHO = {
  [0] = { 'No movement around it.', 'Nobody home that I could see.', 'Looks deserted from up here.',
    'No people, but it has been used.' },
  [1] = { 'One individual near it.', 'Saw a single pax by it.', 'One man, he went under cover when I came over.' },
  few = { 'Counted %d pax around it.', 'I make it %d individuals there.', '%d bad guys hanging around it.',
    '%d of them, they froze when they heard me.' },
  many = { 'At least %d around it, could be more under the canopy.', 'A good %d bad guys there. Watch yourselves.',
    'Counted %d plus. They know you are in the area.', 'I make it %d, and that is just what I could see.' },
}
dog.HOT = { ' Took some ground fire on the way out.', ' They put some rounds up at me.',
  ' Somebody down there has a rifle and a temper.' }
dog.NONE = {
  'Birch Six, {CS}. Negative results on that pass. Just canopy from up here, out.',
  'Birch, {CS}. Made my pass, nothing new on the ground for you. Out.',
  "{CS} to Birch Six. Can't see a thing through the triple canopy. Negative results, out.",
  "Birch, {CS}. Nothing I haven't already given you. Negative, out.",
  'Birch Six, {CS}. Pass complete. No structures, no smoke, no trails I can see. Out.',
}

local function fill(t, v)
  return (t:gsub('{(%u+)}', function(k) return v[k] or '' end))
end
local function article(name)
  return (name:match('^[aeiou]') and 'an ' or 'a ') .. name
end

-- the M map's square: 'C3'
function dog.grid(x, y) return sectorName(x, y) end

function dog.hostilesNear(p, x, y, reach)
  local n = 0
  for _, t in ipairs(p.deployedTroops or {}) do
    if t.faction ~= 'allied' and squad.VC.isUnit(t) and num(t.dead, 0) == 0 and num(t.health, 1) > 0
      and type(t.x) == 'number' and (t.x - x) ^ 2 + (t.y - y) ^ 2 < reach * reach then n = n + 1 end
  end
  return n
end

function dog.request()
  dog.cs = RADIO.pick(dog.CALLSIGNS) .. ' ' .. RADIO.pick(dog.NUMBERS)
  return fill(RADIO.pick(dog.ASK), { CS = dog.cs })
end

local function cs() return dog.cs or 'Covey Two-One' end

function dog.accept(p)
  RADIO.bird = { t = 0, cs = cs() }
  RADIO.answer(cs() .. ': ' .. fill(RADIO.pick(dog.ACK), { CS = cs() })..RADIO.turnaround('bird'))
end

function dog.report(p)
  local b = RADIO.bird
  local q = squad.OPS.main
  if q and not q.done and not q.failed then
    for _, o in ipairs(q.sites) do
      if not o.spotted and not o.searched and not o.birdDog then
        b.site = o
        return b.cs .. ': ' .. fill(RADIO.pick(dog.OBJECTIVE), {
          SITE = siteNames[o.kind] or o.label:lower(), GRID = dog.grid(o.x, o.y) })
      end
    end
  end
  local s = squad.STRUCT and squad.STRUCT.unreported()
  if not s then return b.cs .. ': ' .. fill(RADIO.pick(dog.NONE), { CS = b.cs }) end
  b.site = s
  local n = dog.hostilesNear(p, s.x, s.y, 800)
  local who
  if n <= 1 then who = RADIO.pick(dog.WHO[n])
  else who = string.format(RADIO.pick(n >= 5 and dog.WHO.many or dog.WHO.few), n) end
  if n >= 5 and love.math.random(1, 100) <= 35 then who = who .. RADIO.pick(dog.HOT) end
  local obj = article(s.destroyed and ('destroyed ' .. s.def.name) or s.def.name)
  local text = fill(RADIO.pick(dog.FOUND), { CS = b.cs, OBJ = obj, OBJC = (obj:gsub('^%l', string.upper)),
    GRID = dog.grid(s.x, s.y), WHO = who })
  return b.cs .. ': ' .. text
end

function dog.update(p, dt)
  local b = RADIO.bird
  b.t = b.t + dt
  if not b.played and b.t >= dog.SOUND then
    b.played = true
    playSound('reconBirdDogFlyover')
  end
  if b.t < dog.REPORT then return end
  b.text = b.text or dog.report(p)
  if RADIO.mode ~= 1 and RADIO.battery > 0 and RADIO.operator(p) then
    RADIO.incoming(p, b.text)
    -- A missed transmission must not use up the lead for later passes.
    if b.site then b.site.birdDog = true end
    if not RADIO.open then
      toast(b.text)
      messageTimer = 9
    end
    RADIO.bird = nil
  elseif b.t > dog.REPORT + 60 then
    RADIO.bird = nil                       -- nobody on the radio: the report is lost
  end
end
