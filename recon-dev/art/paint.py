# Paints the Roman legionary parts sheet on the Modular Soldiers "allied" layout.
import numpy as np, math, re
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt as edt
S=8; MS='/tmp/ms/art/modular-soldiers-for-artists/templates/allied/'
tpl=Image.open(MS+'parts.png').convert('RGBA')
BOX={m[0]:[float(v) for v in m[1].split(',')[:8] if '=' not in v] for m in re.findall(r'^    (\w+) = \{ ([^}]*) \}',open(MS+'parts.lua').read(),re.M)}
hx=lambda s:np.array([int(s[i:i+2],16) for i in (0,2,4)],float)
STEEL,STEELD,BRASS,RED,REDD,SKIN,LEA,LEAD='a3a7a8','858a8d','c39a45','a5342b','7c2620','f4c08e','7a5232','5b3c25'
OUT='333333'
class P:
    def __init__(s,w,h):
        s.w,s.h=int(w),int(h); s.c=np.zeros((s.h*S,s.w*S,3)); s.a=np.zeros((s.h*S,s.w*S))
        s.yy,s.xx=(np.mgrid[0:s.h*S,0:s.w*S]+.5)/S
    def ell(s,cx,cy,rx,ry,ang=0):
        t=math.radians(ang); X,Y=s.xx-cx,s.yy-cy
        u,v=X*math.cos(t)+Y*math.sin(t),-X*math.sin(t)+Y*math.cos(t); return (u/rx)**2+(v/ry)**2<1
    def cap(s,x1,y1,r1,x2,y2,r2):
        dx,dy=x2-x1,y2-y1; L=dx*dx+dy*dy or 1; t=np.clip(((s.xx-x1)*dx+(s.yy-y1)*dy)/L,0,1)
        return np.hypot(s.xx-x1-t*dx,s.yy-y1-t*dy)<r1+(r2-r1)*t
    def poly(s,pts,r=0):
        im=Image.new('1',(s.w*S,s.h*S)); ImageDraw.Draw(im).polygon([(x*S,y*S) for x,y in pts],fill=1); m=np.array(im)
        if r: m=edt(m)>r*S; m=edt(~m)<r*S
        return m
    def rect(s,x0,y0,x1,y1,r=1): return s.poly([(x0,y0),(x1,y0),(x1,y1),(x0,y1)],r)
    def put(s,m,col,ow=1.7,rim=.30,depth=4,up=.10,oc=OUT,clip=None,side=0):
        if clip is not None: m=m&clip
        if not m.any(): return
        if ow:
            o=(edt(~m)<ow*S)
            if clip is not None: o&=clip
            s.c[o]=hx(oc); s.a[o]=1
        d=np.clip(edt(m)/S/depth,0,1); d=d*(2-d)
        ys,xs=np.where(m); y0,y1=ys.min(),ys.max()+1; x0,x1=xs.min(),xs.max()+1
        gy=(np.arange(s.h*S)[:,None]-(y0+y1)/2)/(y1-y0)*2; gx=(np.arange(s.w*S)[None,:]-(x0+x1)/2)/(x1-x0)*2
        k=(1-rim)+rim*1.25*d - up*gy + side*gx
        s.c[m]=np.clip(hx(col)*k[...,None],0,255)[m]; s.a[m]=1
    def mul(s,m,k,blur=0): m=m&(s.a>0); s.c[m]=np.clip(s.c[m]*k,0,255)
    def line(s,pts,w,col,clip=None):
        im=Image.new('1',(s.w*S,s.h*S)); d=ImageDraw.Draw(im); d.line([(x*S,y*S) for x,y in pts],fill=1,width=max(1,int(w*S)),joint='curve'); m=np.array(im)&(s.a>0)
        if clip is not None: m&=clip
        s.c[m]=hx(col)
    def dot(s,x,y,r,col=BRASS):
        s.put(s.ell(x,y,r,r),col,ow=.5,rim=.2,depth=r,up=.35)
    def out(s):
        a=s.a.reshape(s.h,S,s.w,S).mean((1,3)); c=(s.c*s.a[...,None]).reshape(s.h,S,s.w,S,3).mean((1,3))/np.maximum(a,1e-6)[...,None]
        return Image.fromarray(np.dstack([c,a*255]).round().clip(0,255).astype('uint8'),'RGBA')
def new(n): return P(*BOX[n][2:4])

def head():
    p=new('head'); x,y=15.5,16.5
    p.put(p.ell(x,8.2,11.2,5.6),STEELD,up=.25)                        # neck guard (behind him)
    p.line([(x-9.5,6.6),(x-5,4.4),(x,3.8),(x+5,4.4),(x+9.5,6.6)],.8,'c5c8c7',p.ell(x,8.2,11.2,5.6))
    for d in(-1,1): p.put(p.ell(x+d*9.7,19,2.3,4.2,d*-10),BRASS,depth=2)   # ear and cheek pieces
    dome=p.ell(x,y+.4,9.5,10.6); p.put(dome,'b1b4b3',rim=.42,depth=8)
    p.put(dome&~p.ell(x,y-3,11.5,11.4),BRASS,ow=.9,clip=dome,depth=2)       # brow band
    p.put(p.ell(x-5.3,y-3,1.5,4,12),'dfe2df',ow=0,rim=0,clip=dome)
    crest=p.rect(x-2.7,3,x+2.7,28.6,2.2); p.put(crest,'c23a2c',rim=.35,depth=2.7,ow=1.4)
    for i in range(9): yy=5.4+i*2.6; p.line([(x-2.8,yy),(x,yy+.9),(x+2.8,yy)],.55,'86231b',crest)
    p.line([(x,4),(x,27.6)],.7,'e06a50',crest)
    return p.out()

def upper(p,cx,hy):
    """the shoulders and upper back; hy = head pivot row"""
    f=lambda y:y+hy-34
    for d in(-1,1):                                                   # tunic sleeves showing at the sides
        p.put(p.ell(cx+d*16.6,f(25),4.6,9.6),RED,depth=3)
    body=p.ell(cx,f(23.6),16.6,12.6); p.put(body,STEELD,depth=7)
    for i,y in enumerate((12.2,16.2,20.2)):                            # back plates
        w=(9.6,12.5,13.5)[i]
        p.put(p.poly([(cx-w,f(y+1)),(cx-w*.5,f(y)),(cx+w*.5,f(y)),(cx+w,f(y+1)),(cx+w,f(y+4.4)),(cx-w,f(y+4.4))],.8),STEEL,ow=1,depth=2.2,up=.2)
        for d in(-1,1): p.dot(cx+d*2.3,f(y+2.5),.75)
    for d in(-1,1):                                                   # shoulder lames, front to back
        for k,(o,r) in enumerate(((16.2,8.4),(13.1,10.2),(9.9,11.4))):
            m=p.ell(cx+d*(o-1.2),f(25),3.6,r); p.put(m,('989da0',STEEL,'b4b8b7')[k],ow=1.1,depth=2.4,up=.12,side=-.1*d)
        for yy in(17.4,32.2): p.dot(cx+d*9.6,f(yy),.9)
    p.put(p.ell(cx,f(29.5),7.5,8),RED,ow=1.2,depth=4)                  # scarf at the neck
def lower(p,cx,top,to,w,n):
    """back below the shoulders, up the picture: tunic, belt, back plates"""
    for i in range(7):
        x=cx-w*.86+i*w*1.72/6; p.put(p.rect(x-w*.17,top,x+w*.17,top+9,1),RED if i%2 else 'b23b30',ow=.9,depth=2,up=.1)
    y=top+10.2; h=(to-y)/n
    for i in range(n):
        ww=w*(.88+.12*i/max(1,n-1))
        p.put(p.rect(cx-ww,y+i*h,cx+ww,y+(i+1)*h+1.5,1.4),STEEL if i%2 else 'afb3b3',ow=1.1,depth=2.6,up=.22)
        for d in(-1,1): p.dot(cx+d*2.4,y+(i+.55)*h,.75)
    p.put(p.rect(cx-w*.95,top+6.4,cx+w*.95,top+10.2,1),LEA,ow=1.3,depth=2)
    for i in(-2,-1,0,1,2): p.put(p.rect(cx+i*w*.38-1.7,top+7,cx+i*w*.38+1.7,top+9.6,.4),BRASS,ow=.5,depth=1.3,up=.25)
def torso(): p=new('torso'); upper(p,25.5,34); return p.out()
def crouch(): p=new('torsoCrouch'); lower(p,27.5,2.4,35,13.5,5); upper(p,27.5,54); return p.out()
def proneT(): p=new('torsoProne'); lower(p,25.5,2.4,29,13,4); upper(p,25.5,48); return p.out()

def upperArm(n,d):
    p=new(n); x=12.5
    p.put(p.cap(x,12,4.9,x,33,4.4),SKIN,ow=2,rim=.22)
    sl=p.cap(x,12,6.1,x,24,5.9)&(p.yy<25.6); p.put(sl,RED,ow=2,rim=.35)
    p.line([(x-5.6,23.6),(x+5.6,23.6)],.9,'d98a5a',sl)
    for o in(-2.2,1.6): p.line([(x+o,13),(x+o*1.25,23)],.7,REDD,sl)
    return p.out()
def forearm(n,d):
    p=new(n); x=11.5; arm=p.cap(x,11,4.5,x,36,3.6); p.put(arm,SKIN,ow=2,rim=.22)
    br=p.poly([(x-4.4,22.5),(x+4.4,22.5),(x+4,35),(x-4,35)],.8); p.put(br,LEA,ow=1.2,depth=3)
    for y in(25,28.4,31.8): p.line([(x-4.6,y),(x+4.6,y)],.8,LEAD,br); p.dot(x+d*1.2,y,.6)
    return p.out()
def thigh(n,d):
    b=BOX[n]; ky=b[7]; p=new(n); x=16.5
    p.put(p.cap(x,16,7.6,x,ky,6.6),SKIN,ow=2,rim=.25)
    c=p.cap(x,16,9,x,ky-8,9.2)&(p.yy<ky-5.5); p.put(c,RED,ow=2,rim=.36,depth=5)
    for o in(-4.8,-.8,3.6): p.line([(x+o*.7,12),(x+o,ky-6)],.9,REDD,c)
    p.line([(x-9,ky-7.2),(x+9,ky-7.2)],1,'d98a5a',c)
    return p.out()
def shin(n,d):
    b=BOX[n]; ay=b[7]; p=new(n); x=14.5; H=b[3]
    m=p.cap(x,6,6.2,x,ay+1,4.3)&(p.yy<ay+4); p.put(m,SKIN,ow=1.9,rim=.26)
    p.put(p.ell(x,7.6,4.2,3.4),'f2c496',ow=0,rim=.12)
    p.line([(x-3.4,10.8),(x,12),(x+3.4,10.8)],.8,'b9814f',m)
    for k,y in enumerate((ay-6.5,ay-2.8,ay+.9)): p.line([(x-5.2,y-1.3),(x,y+1),(x+5.2,y-1.3)],1.5,LEA,m)
    p.line([(x,ay-5.6),(x,ay+4)],1.3,LEA,m)
    im=p.out(); a=np.array(im); f=np.clip((np.arange(a.shape[0])-0)/5,0,1); a[...,3]=(a[...,3]*f[:,None]).astype('uint8'); return Image.fromarray(a)
def crop(n): b=BOX[n]; return tpl.crop([int(b[0]),int(b[1]),int(b[0]+b[2]),int(b[1]+b[3])])
def boot(n):
    # the template boot's silhouette, repainted as a caliga: leather straps over the bare foot
    t=np.array(crop(n).resize([int(v*S) for v in BOX[n][2:4]],Image.BICUBIC)).astype(float)
    p=new(n); lum=t[...,:3].sum(2); sil=t[...,3]>110; ins=edt(sil)>1.9*S
    p.put(ins,SKIN,ow=1.9,rim=.3,depth=3)
    ys,xs=np.where(ins); pts=np.c_[xs,ys]/S; c=pts.mean(0); v=np.linalg.svd(pts[::97]-c,full_matrices=False)[2][0]
    if n=='bootSide' and v[0]>0: v=-v
    if n=='bootDown' and v[1]<0: v=-v
    q=np.array([-v[1],v[0]]); L=(pts-c)@v
    u=(p.xx-c[0])*v[0]+(p.yy-c[1])*v[1]; w=(p.xx-c[0])*q[0]+(p.yy-c[1])*q[1]
    lo,hi=L.min(),L.max()
    lea=ins&((u<lo+(hi-lo)*.26)|(np.abs(((u-lo)/2.9)%1-.5)<.24)&(u<hi-1.8)|(edt(ins)<1.1*S))
    d=np.clip(edt(ins)/S/3,0,1); p.c[lea]=(hx(LEA)*(.68+.42*d)[...,None])[lea]
    return p.out()

def dead():
    p=new('dead')
    def leg(hip,knee,ank,toe):
        p.put(p.cap(*hip,5.6,*knee,4.9)|p.cap(*knee,4.9,*ank,3.3),SKIN,ow=2,rim=.25,depth=4)
        p.put(p.ell(knee[0],knee[1],3.2,2.8),'f2c496',ow=0,rim=.1)
        f=p.cap(*ank,3.5,*toe,3.1); p.put(f,SKIN,ow=2,rim=.25,depth=3)
        L=f|(p.cap(*knee,4.9,*ank,3.3)&(np.hypot(p.xx-ank[0],p.yy-ank[1])<8.5))
        dx,dy=toe[0]-ank[0],toe[1]-ank[1]; n=math.hypot(dx,dy); dx/=n; dy/=n
        for t in(.15,.45,.75):
            x,y=ank[0]+(toe[0]-ank[0])*t,ank[1]+(toe[1]-ank[1])*t; p.line([(x-dy*5,y+dx*5),(x+dy*5,y-dx*5)],1.35,LEA,L)
        for t in(3,6.4):
            kx,ky=knee[0]-ank[0],knee[1]-ank[1]; m=math.hypot(kx,ky); kx/=m; ky/=m
            x,y=ank[0]+kx*t,ank[1]+ky*t; p.line([(x-ky*5,y+kx*5),(x+ky*5,y-kx*5)],1.35,LEA,L)
        e=f&(edt(f)<1.0*S)&((p.yy-ank[1])>1.5); p.c[e]=hx(LEAD)
    leg((38.5,78),(38.5,91),(34.5,103.5),(27.5,109)); leg((55,78),(63,89),(57.5,102.5),(65,109.5))
    # arms: skin, bracer, tunic sleeve; hands are the template's
    for S1,E1,H1,d in(((33,34),(22.5,40.5),(14.5,45.5),-1),((59,35),(70,37.6),(79,38),1)):
        p.put(p.cap(*S1,5,*E1,4.2)|p.cap(*E1,4.2,*H1,3.2),SKIN,ow=2,rim=.22)
        dx,dy=H1[0]-E1[0],H1[1]-E1[1]
        b=p.cap(E1[0]+dx*.3,E1[1]+dy*.3,3.9,E1[0]+dx*.8,E1[1]+dy*.8,3.4); p.put(b,LEA,ow=1.1,depth=3)
        n=math.hypot(dx,dy)
        for t in(.35,.62): x,y=E1[0]+dx*t,E1[1]+dy*t; p.line([(x-dy/n*4,y+dx/n*4),(x+dy/n*4,y-dx/n*4)],.8,LEAD,b)
        k=.62; p.put(p.cap(*S1,6,S1[0]+(E1[0]-S1[0])*k,S1[1]+(E1[1]-S1[1])*k,5.6),RED,ow=2,rim=.35)
    # tunic skirt
    sk=p.poly([(33,60),(58.5,60),(62.5,83),(49,85.5),(46,82.5),(43,85.5),(31,83.5)],1.2); p.put(sk,RED,ow=2,rim=.33,depth=6)
    for a,b in(((36,64),(34.5,82)),((40,64),(39.5,83)),((53,64),(54.5,82.5)),((57,64),(59.2,81))): p.line([a,b],1,REDD,sk)
    p.line([(31,82),(43,84),(46,81.2),(49,84),(62.5,81.6)],1,'d98a5a',sk)
    # cuirass: girth hoops, then chest plates and shoulder guards
    for i in range(5):
        y=39.5+i*4.1; w=12.6-i*.35; p.put(p.rect(45.8-w,y,45.8+w,y+5.2,1.4),STEEL if i%2 else 'b2b6b5',ow=1.1,depth=2.6,up=.25)
        p.dot(44,y+2.4,.8); p.dot(47.6,y+2.4,.8)
    p.put(p.poly([(35,29),(45,31),(45,40.5),(35,40.5)],1.4),'b4b8b7',ow=1.2,depth=3); p.put(p.poly([(46.6,31),(56.6,29),(56.6,40.5),(46.6,40.5)],1.4),STEEL,ow=1.2,depth=3)
    p.put(p.rect(43.4,33.4,48.2,35.2,.4),BRASS,ow=.6,depth=1); p.put(p.rect(43.4,37.2,48.2,39,.4),BRASS,ow=.6,depth=1)
    for d,cx in((-1,34.2),(1,57.4)):
        for k in range(3):
            p.put(p.ell(cx+d*(2.6-k*3.0),32.6-k*1.0,3.4,6.6,d*14),('989da0',STEEL,'b9bdbc')[k],ow=1.1,depth=2.4,up=.15)
        p.dot(cx-d*3.2,34.8,.9)
    p.put(p.poly([(38.5,26.5),(53,26.5),(50.5,31.6),(45.8,34),(41,31.6)],1),'b23b30',ow=1.3,depth=3)  # scarf
    # belt and studded apron
    p.put(p.rect(32.8,59.4,58.8,63.8,1),LEA,ow=1.5,depth=2.4)
    for x in(35.8,40,51.6,55.8): p.put(p.rect(x-1.6,60.2,x+1.6,63,.4),BRASS,ow=.5,depth=1.3,up=.25)
    p.put(p.rect(43,59.2,48.6,64,1),BRASS,ow=.9,depth=2,up=.25)
    for i in range(4):
        x=41.4+i*2.95; p.put(p.rect(x-1.15,64.6,x+1.15,77.5,.5),LEA,ow=.7,depth=1.2)
        for y in(67,70,73): p.dot(x,y,.6)
        p.dot(x,76.6,1)
    # head: crest, dome, face, cheek guards, brow
    x=45.8
    cr=p.ell(x,9.4,10.8,8.4)&(p.yy<12); p.put(cr,'c23a2c',ow=1.6,rim=.3,depth=5)
    for i in range(-5,6): t=math.radians(i*15); p.line([(x+math.sin(t)*6,9.6-math.cos(t)*5),(x+math.sin(t)*11,9.6-math.cos(t)*8.6)],.6,'86231b',cr)
    p.put(p.ell(x,18,9.6,8)&(p.yy<20),STEELD,ow=0)
    p.put(p.rect(x-6.4,14,x+6.4,28.4,4),SKIN,ow=1.7,rim=.2)
    p.put(p.ell(x,14.6,9,8.6)&(p.yy<16),'b1b4b3',ow=1.6,rim=.35,depth=6)
    p.put(p.ell(x-4,10.6,2.4,1.5,-30),'dfe2df',ow=0,rim=0)
    p.put(p.rect(x-10,14.6,x+10,17.4,1.2),BRASS,ow=1.1,depth=1.6,up=.25)
    for d in(-1,1):
        p.put(p.poly([(x+d*9,18.2),(x+d*4.6,18.2),(x+d*5.2,22),(x+d*3.4,27.4),(x+d*6.6,28.4),(x+d*8.8,24)],.7),STEEL,ow=1.1,depth=2); p.dot(x+d*6.9,20.2,.8)
        p.line([(x+d*1.6,20.4),(x+d*3.8,20.8)],.9,'4a2c1c')
    p.line([(x,20.6),(x-.7,23.2),(x+.6,23.4)],.8,'b9814f'); p.put(p.ell(x,25.8,1.9,1.1),'6b2a22',ow=0,rim=.1)
    im=p.out()
    t=np.array(crop('dead')); keep=np.zeros(t.shape[:2],bool); keep[42:58,0:15]=1; keep[27:48,77:94]=1
    h=t.copy(); h[~keep]=0; return Image.alpha_composite(im,Image.fromarray(h))

ART={'head':head(),'torso':torso(),'torsoCrouch':crouch(),'torsoProne':proneT(),'upperArmLeft':upperArm('upperArmLeft',-1),'upperArmRight':upperArm('upperArmRight',1),
 'forearmLeft':forearm('forearmLeft',-1),'forearmRight':forearm('forearmRight',1),'thighLeft':thigh('thighLeft',-1),'thighRight':thigh('thighRight',1),
 'shinLeft':shin('shinLeft',-1),'shinRight':shin('shinRight',1),'bootDown':boot('bootDown'),'bootSide':boot('bootSide'),'dead':dead()}
def template_hand(n):
    b=BOX[n]; return tpl.crop([int(b[0]),int(b[1]),int(b[0]+b[2]),int(b[1]+b[3])])
def clean(im):   # drop the grey guide frame / white ground if the box has one
    a=np.array(im); a[0,:]=0; a[-1,:]=0; a[:,0]=0; a[:,-1]=0
    w=(a[...,:3].min(2)>250); a[w]=0; return Image.fromarray(a)
