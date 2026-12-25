# The Ranger's frames, boxes, pistol pose and carry, from lrrp_parts.png: WHO=lrrp python3 ranger.py
from userhand import *
from bake import crop
import lrrpcarry
D['pinned']=frame(json.load(open('alliedposes.json'))['pinned'])                    # the game's own US pose
EXTRA='analyze brief faustFired flare1 flare2 flare3 flare4 mortar1 mortar2 mortar3 mortar4 bazooka bazookaFired pistolShoot'.split()
for n in EXTRA: D[n]=bake.frame(bake.MP[n])
R='/home/claude/mudandbloodrecon/'; S=R+'Recon/assets/sprites/'; p=R+'recon-dev/src/field/uniforms.lua'; s=open(p,newline='').read()
a=s.index('MEN.RANGER = {'); b_=s.index(' }\n',a)+3; NAMES=re.findall(r'(\w+)=\{',s[a:b_])      # the states he had before
fr={n:(D[n] if n=='dead' else crop(D[n])) for n in NAMES}; names=sorted(fr,key=lambda n:(-fr[n].height,n)); X=Y=rh=0; L={}
for n in names:
    w,h=fr[n].size; assert w%2==0 and h%2==0,n
    if X+w>640: X=0; Y+=rh; rh=0
    L[n]=(X,Y,w,h); X+=w; rh=max(rh,h)
o=Image.new('RGBA',(640,Y+rh))
for n,(x,y,w,h) in L.items(): o.paste(fr[n],(x,y))
o.save(S+'reconMen_ranger.png'); crop(D['pistolShoot']).save(S+'reconPistolShoot.png')
for f in lrrpcarry.F: lrrpcarry.shoulders(f).save(S+f'reconCarry_{f}.png')
q=[f'{n}={{{x},{y},{w},{h}}}' for n,(x,y,w,h) in L.items()]
s=s[:a]+'MEN.RANGER = {\n'+',\n'.join('  '+', '.join(q[i:i+4]) for i in range(0,len(q),4))+' }\n'+s[b_:]
s=s.replace('the leaf camouflage Ranger','the hand-painted Ranger'); open(p,'w',newline='').write(s); print(o.size,len(L))
