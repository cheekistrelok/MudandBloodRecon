from userlf import *
from bake import crop
src=open('/home/claude/mudandbloodrecon/recon-dev/src/field/uniforms.lua').read(); b=src[src.index('MEN.VC'):src.index('MEN.RANGER')]; LV={m[0]:tuple(map(int,m[1:])) for m in re.findall(r'(\w+)=\{(\d+),(\d+),(\d+),(\d+)\}',b)}
fr={n:(crop(D[n]) if n!='dead' else D[n]) for n in LV}
bad=[(n,fr[n].size,LV[n][2:]) for n in LV if fr[n].width>LV[n][2] or fr[n].height>LV[n][3] or (LV[n][2]-fr[n].width)%2 or (LV[n][3]-fr[n].height)%2]; print('does not fit',bad)
import pickle; pickle.dump(fr,open('bake_userlf.pkl','wb'))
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
o.save(R+'Recon/assets/sprites/reconMen_lf1.png'); fr['idle'].save(R+'Recon/assets/sprites/reconVC1Stand.png'); print(o.size)
q=[f'{n}={{{x},{y},{w},{h}}}' for n,(x,y,w,h) in L.items()]
block='-- Local Force: painted by hand on the Modular Soldiers crew sheet, so his frames\n-- have their own sizes\nMEN.LF = {\n'+',\n'.join('  '+', '.join(q[i:i+4]) for i in range(0,len(q),4))+' }\n-- which boxes a unit\'s sheets are cut by (MEN.VC if not named here)\nMEN.BOXES = { lf = MEN.LF }\n'
p=R+'recon-dev/src/field/uniforms.lua'; s=open(p,newline='').read()
if 'MEN.LF = {' in s: a=s.index('-- Local Force: painted'); b_=s.index('MEN.RANGER = {'); s=s[:a]+block+s[b_:]
else: s=s.replace('MEN.RANGER = {',block+'MEN.RANGER = {',1)
open(p,'w',newline='').write(s)
