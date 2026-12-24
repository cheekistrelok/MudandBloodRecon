# One Ranger: leaf camouflage and a boonie hat, with his carry pose.   UNIT=ra python3 one.py
import vc,pose,carry,os,re,shutil,random,numpy as np
from PIL import Image,ImageDraw,ImageFont
from paint import MS,tpl
v=dict(vc._R,fn='ranger_leaf_camouflage',head='boonie',hat='6d7650',shirt=vc.ERDL,pants=vc.ERDL,sleeve='rolled',pack='6a7349',ruck=1,smoke=1,knife=1,skin='f0ba88',hair='5a3f2a')
O='/mnt/user-data/outputs/Recon Ranger leaf camouflage'; os.makedirs(O+'/carry',exist_ok=True); os.makedirs(O+'/scripts',exist_ok=True)
A=vc.art(v); sh=Image.new('RGBA',tpl.size)
for n in vc.BOX:
    if n.startswith('_') or ':' in n or n=='wrap': continue
    b=vc.BOX[n]; im=A[n]; assert im.size==(int(b[2]),int(b[3])),n; a=np.array(im)[...,3]; e=[int(q.max()) for q in(a[0],a[-1],a[:,0],a[:,-1])]
    if max(e)>90 and not n.startswith('hand'): print('edge',n,e)
    sh.paste(im,(int(b[0]),int(b[1])))
sh.save(O+'/parts.png'); lua,n=re.subn(r'head = \{ 10, 28, 31, 32, 15, 16','head = { 434, 119, 43, 43, 21, 21',open(MS+'parts.lua').read()); assert n==1; open(O+'/parts.lua','w').write(lua)
D={q:pose.pose(A,q,'m16') for q in('idle','aim','proneAim','pinCover')}; D['dead']=A['dead']
for q in('idle','aim','proneAim','pinCover'): D[q].save(f'{O}/preview_{q}.png')
# the carry: the same uniform on both men, the casualty's hat gone
carry.load('B:',dict(v,pack=None,ruck=None,smoke=None,knife=None,web=0,head='crop',hair='6b4a2c')); carry.load('A:',carry.carrier(v)); K={f:carry.draw(f) for f in carry.F}
for f,im in K.items():
    a=np.array(im)[...,3]; assert max(a[0].max(),a[-1].max(),a[:,0].max(),a[:,-1].max())==0,f; im.save(f'{O}/carry/reconCarry_{f}.png')
for f in('one.py','carry.py','vc.py','pose.py','compose.py','paint.py','gaul.py'): shutil.copy(f,O+'/scripts/')
open(O+'/scripts/README.txt','w').write('UNIT=ra python3 one.py\n')
F=lambda s,b=0,m=0: ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans'+('Mono' if m else '')+('-Bold' if b else '')+'.ttf',s)
W=Image.new('RGB',(1460,4000),(27,27,25)); g=ImageDraw.Draw(W); AC=(132,152,84); CR=(240,236,224); GR=(150,150,138)
g.text((40,38),'RECON',font=F(52,1),fill=CR); g.text((40+g.textlength('RECON ',font=F(52,1)),38),'RANGER',font=F(52,1),fill=AC); g.text((1420,46),'MUD AND BLOOD  /  RECON',font=F(15,m=1),fill=(203,166,80),anchor='ra'); g.text((1420,70),'LEAF CAMOUFLAGE, BOONIE HAT  /  MODULAR SOLDIERS',font=F(15,m=1),fill=CR,anchor='ra'); g.rectangle((40,117,1420,119),fill=AC)
def tile(w,h): yy,xx=np.mgrid[0:h,0:w]; k=((xx//16+yy//16)%2)[...,None]; return Image.fromarray(np.where(k,(62,65,56),(57,60,52)).astype('uint8'))
def card(x,y,w,h,l,ims):
    t=tile(w,h)
    for im,k,cx,cy in ims: c=im.crop(im.getbbox()); c=c.resize((c.width*k,c.height*k),0); t.paste(c,(int(cx-c.width/2),int(cy-c.height/2)),c)
    W.paste(t,(x,y)); g.rectangle((x,y+h,x+w-1,y+h+29),fill=(43,45,40)); g.rectangle((x,y+h,x+3,y+h+29),fill=AC); g.text((x+12,y+h+7),l,font=F(13,m=1),fill=CR)
def title(y,a,b): g.text((40,y),a,font=F(26,1),fill=CR); g.text((54+g.textlength(a,font=F(26,1)),y+11),b,font=F(13,m=1),fill=GR)
y=146; title(y,'RANGER','5x  ·  with an M16, and fallen'); y+=46
card(40,y,683,620,'Standing',[(D['idle'],5,341,310)]); card(737,y,683,620,'Fallen',[(D['dead'],5,341,310)]); y+=664
title(y,'POSES','4x  ·  aiming, prone, in cover'); y+=46
for i,(q,l) in enumerate((('aim','Aiming'),('proneAim','Prone'),('pinCover','In cover'))): card(40+i*465,y,450,770,l,[(D[q],4,225,385)])
y+=816; title(y,"FIREMAN'S CARRY",'4x  ·  carrying a man in the same uniform'); y+=46
for i,(f,l) in enumerate((('idle','Standing'),('aim','Aiming, one-handed'),('moving','Walking, frame 1'),('moving2','Walking, frame 2'))): card(40+i%2*697,y+i//2*434,683,390,l,[(carry.gunned(K[f],f,'m16'),4,341,195)])
y+=2*434+16; title(y,'IN THE FIELD','2x game size with the game\'s shadow  ·  current sprites on the left'); y+=46
f=Image.new('RGB',(1380,270),(80,88,60)); ng=np.random.RandomState(2).randint(-5,6,(68,345,1)); f=Image.fromarray((np.array(f).astype(int)+np.kron(ng,np.ones((4,4,1),int))[:270]).clip(0,255).astype('uint8')); dr=ImageDraw.Draw(f)
def put(im,x,y_,a):
    r=im.rotate(a,Image.BICUBIC); s=Image.new('RGBA',r.size); s.putalpha(r.getchannel('A').point(lambda q:q*100//255)); f.paste(s,(int(x-r.width/2+4),int(y_-r.height/2+4)),s); f.paste(r,(int(x-r.width/2),int(y_-r.height/2)),r)
put(Image.open('/mnt/user-data/uploads/MudandBlood/mnb/sprites/allied_idle.png').convert('RGBA'),90,120,0); put(Image.open('/home/claude/mudandbloodrecon/Recon/assets/sprites/reconCarry_idle.png').convert('RGBA'),230,120,0)
for x,l in((90,'current'),(230,'current carry')): dr.text((x,186),l,font=F(12,m=1),fill=(220,218,200),anchor='ma')
for x,yy,q,a in((390,90,'idle',-12),(520,170,'aim',18),(660,85,'idle',24),(790,175,'pinCover',-10)): put(D[q],x,yy,a)
for x,yy,q,a in((950,100,'idle',-14),(1110,165,'moving',22),(1270,100,'aim',-24)): put(carry.gunned(K[q],q,'m16'),x,yy,a)
W.paste(f,(40,y)); y+=286; g.rectangle((40,y+8,1420,y+9),fill=(80,80,72)); g.text((1420,y+20),'RIG AND HANDS: MODULAR SOLDIERS / HAPPICROCO',font=F(12,m=1),fill=GR,anchor='ra')
W=W.crop((0,0,1460,y+56)); W.save('/mnt/user-data/outputs/Recon Ranger leaf camouflage sheet.png'); W.save(O+'/sheet.png'); print(W.size,sorted(os.listdir(O+'/carry')))
