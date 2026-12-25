# Frames, boxes and intel photo of a hand-painted unit: WHO=lf python3 handpack.py
from userhand import *
from bake import crop
NAMES='flat proneAim dead unjam1 unjam2 reload1 reload2 reload3 reload4 reload5 reload6 reload7 reload8 reload9 fragThrow1 fragThrow2 fragThrow3 attack1 attack3 call faustToss observe idle parry aim'.split()
fr={n:(crop(D[n]) if n!='dead' else D[n]) for n in NAMES}
import pickle; pickle.dump(fr,open('bake_hand_'+WHO+'.pkl','wb'))
W=Image.new('RGB',(1500,1000),(80,88,60)); x=y=0; rh=0
for n,i in fr.items():
    q=i.resize((i.width*2,i.height*2),0)
    if x+q.width>1500: x=0; y+=rh; rh=0
    W.paste(q,(x,y),q); ImageDraw.Draw(W).text((x+3,y+3),n); x+=q.width+4; rh=max(rh,q.height)
W.save('k.png')
# ---- the sheet, its boxes, the photo
R='/home/claude/mudandbloodrecon/'; names=sorted(fr,key=lambda n:(-fr[n].height,n)); X=Y=rh=0; L={}
for n in names:
    w,h=fr[n].size; assert w%2==0 and h%2==0,n
    if X+w>640: X=0; Y+=rh; rh=0
    L[n]=(X,Y,w,h); X+=w; rh=max(rh,h)
o=Image.new('RGBA',(640,Y+rh))
for n,(x,y,w,h) in L.items(): o.paste(fr[n],(x,y))
photo={'lf':1,'rf':2,'mf':3,'nva':4,'co':5,'sn':6,'cl':7}[WHO]; o.save(R+f'Recon/assets/sprites/reconMen_{WHO}1.png'); fr['idle'].save(R+f'Recon/assets/sprites/reconVC{photo}Stand.png'); print(o.size)
q=[f'{n}={{{x},{y},{w},{h}}}' for n,(x,y,w,h) in L.items()]; U=WHO.upper()
block=f'MEN.{U} = {{\n'+',\n'.join('  '+', '.join(q[i:i+4]) for i in range(0,len(q),4))+' }\n'
p=R+'recon-dev/src/field/uniforms.lua'; s=open(p,newline='').read(); a=s.find(f'MEN.{U} = {{')
if a>=0: b_=s.index(' }\n',a)+3; s=s[:a]+block+s[b_:]
else: s=s.replace("-- which boxes a unit's",block+"-- which boxes a unit's",1)
open(p,'w',newline='').write(s)
