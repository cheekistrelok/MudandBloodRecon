# Sheets, layouts and single sprites for Recon, from bake_*.pkl.
import pickle,os,shutil
from PIL import Image
R='/home/claude/mudandbloodrecon/'; S=R+'Recon/assets/sprites/'
M={}
for f in('lf','rf','mf','nva','cl','sc'):
    for i,(k,r) in enumerate(pickle.load(open(f'bake_{f}.pkl','rb')).items()):
        r.pop('pinCover',None); n=(('sn%d'%(i+1)) if i<3 else 'co%d'%(i-2)) if f=='sc' else f'{f}{i+1}'; M[n]=r
RA=pickle.load(open('bake_ra.pkl','rb'))['ranger']; pistol=RA.pop('pistolShoot')
def layout(sets,W):
    names=list(sets[0]); z={n:(max(s[n].width for s in sets),max(s[n].height for s in sets)) for n in names}; x=y=rh=0; L={}
    for n in sorted(names,key=lambda n:(-z[n][1],n)):
        w,h=z[n]; assert w%2==0 and h%2==0
        if x+w>W: x=0; y+=rh; rh=0
        L[n]=(x,y,w,h); x+=w; rh=max(rh,h)
    return L,(W,y+rh)
def sheet(s,L,size):
    o=Image.new('RGBA',size)
    for n,(x,y,w,h) in L.items(): im=s[n]; assert (w-im.width)%2==0 and (h-im.height)%2==0; o.paste(im,(x+(w-im.width)//2,y+(h-im.height)//2))
    return o
LV,zv=layout(list(M.values()),640); LR,zr=layout([RA],640); print(len(M),zv,zr)
for n,s in M.items(): sheet(s,LV,zv).save(f'{S}reconMen_{n}.png')
sheet(RA,LR,zr).save(S+'reconMen_ranger.png'); pistol.save(S+'reconPistolShoot.png')
for i in range(1,8):
    for k in('Idle','Prone','Pinned','Dead','Stand'):
        if os.path.exists(f'{S}reconVC{i}{k}.png'): os.remove(f'{S}reconVC{i}{k}.png')
for i,n in enumerate(('lf1','rf1','mf1','nva1','co1','sn1','cl1')): M[n]['idle'].save(f'{S}reconVC{i+1}Stand.png')
C='/mnt/user-data/outputs/Recon Ranger leaf camouflage/carry/'
for f in('idle','aim','moving','moving2'): shutil.copy(C+f'reconCarry_{f}.png',S)
def lua(L): 
    q=[f"{n}={{{x},{y},{w},{h}}}" for n,(x,y,w,h) in sorted(L.items(),key=lambda t:(t[1][1],t[1][0]))]; return ',\n'.join('  '+', '.join(q[i:i+4]) for i in range(0,len(q),4))
open(R+'recon-dev/src/field/uniforms.lua','w',newline='').write('''--@export (none)
-- ---------------------------------------------------------------------------
-- The men's sprites. Every look (six Local Force VC, one Ranger, ...) is one
-- sheet, assets/sprites/reconMen_<men><look>.png, cut into the game's body
-- frames when Recon starts. Painted on the Modular Soldiers rig (HappiCroco).
-- Each box is { x, y, width, height }; the soldier stands at its middle.
local MEN = {}
squad.MEN = MEN
MEN.VC = {
'''+lua(LV)+''' }
MEN.RANGER = {
'''+lua(LR)+''' }
-- the game's other states, drawn with these frames
MEN.SAME = { fire = 'aim', proneFire = 'proneAim', reload10 = 'reload8', attack2 = 'attack3', attack4 = 'attack1',
  flare5 = 'flare3', flare6 = 'flare2', flare7 = 'flare1', bazooka1 = 'faustFired', bazooka2 = 'faustToss',
  bazooka3 = 'faustToss' }
-- ... and what the enemy does in states he has no frame of his own for
MEN.LIKE = { analyze = 'parry', brief = 'parry', point = 'fragThrow3', faustFired = 'aim', bazooka = 'aim',
  bazookaFired = 'aim', bazooka1 = 'aim', bazooka2 = 'aim', bazookaDitch = 'faustToss', pistolAim = 'aim',
  flare1 = 'fragThrow1', flare2 = 'fragThrow2', flare3 = 'fragThrow3', flare4 = 'fragThrow3', flare5 = 'fragThrow3',
  flare6 = 'fragThrow2', flare7 = 'fragThrow1', mortar1 = 'parry', mortar2 = 'parry', mortar3 = 'parry',
  mortar4 = 'parry', rally1 = 'fragThrow1', rally2 = 'fragThrow2', rally3 = 'fragThrow3' }

-- a sheet cut into images (images, not canvases: those are lost when the
-- window mode changes), or nil if the sheet did not load
function MEN.cut(name, boxes)
  local sheet = rawget(_G, name)
  if type(sheet) ~= 'userdata' then log('Soldier sheet missing: ' .. tostring(name)) return nil end
  local g = love.graphics
  local w, h = sheet:getDimensions()
  local cv = g.newCanvas(w, h)
  g.push('all')
  g.setCanvas(cv)
  g.clear(0, 0, 0, 0)
  g.origin()
  g.setShader()
  g.setBlendMode('replace', 'premultiplied')      -- the pixels as they are
  g.setColor(1, 1, 1, 1)
  g.draw(sheet, 0, 0)
  g.pop()
  local all = cv:newImageData()
  cv:release()
  local like = rawget(_G, 'axis_idle')            -- filtered like the game's own soldiers
  local out = {}
  for state, b in pairs(boxes) do
    local d = love.image.newImageData(b[3], b[4])
    d:paste(all, 0, 0, b[1], b[2], b[3], b[4])
    local img = g.newImage(d)
    if type(like) == 'userdata' then img:setFilter(like:getFilter()) end
    out[state] = img
    d:release()
  end
  all:release()
  return out
end

-- the frame for one of the game's states; nil for a man on fire and a burnt
-- corpse, which are the game's own sprites
function MEN.frame(men, state)
  if state:match('^buringMan') or state:match('BBQ') then return nil end
  if state:match('^dead') then return men.dead end
  return men[state] or men[MEN.SAME[state]] or men[MEN.LIKE[state]] or men.idle
end

-- the squad: the leaf camouflage Ranger over the recoloured frames (a state he
-- has no frame for keeps the plain greens). Swapped in for a mission only.
function MEN.rangers(names)
  local men = MEN.cut('reconMen_ranger', MEN.RANGER)
  if not men then return end
  for _, name in ipairs(names) do
    local state = name:match('^allied_(.+)$')
    local img = men[state] or men[MEN.SAME[state]]
    if img then squad.GREEN[name] = img end
  end
end
''')
