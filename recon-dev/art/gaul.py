# Paints the Gallic warrior variants on the Modular Soldiers "allied" layout.
import numpy as np, math
from PIL import Image
from scipy.ndimage import distance_transform_edt as edt
from paint import P,BOX,S,hx,new,crop,SKIN,LEA,LEAD,BRASS
GOLD='d9ae48'; SKD='c98f62'; SKL='fbd3a6'
V={ # plaid: ground, band, thin line
 'a':dict(label='Longhair, bare chest',hair='long',hc='d8a84e',top='bare',legs=('56667a','3b4858','c9b27a'),torc=1),
 'b':dict(label='Limed hair, bare chest',hair='limed',hc='e9dcb4',top='bare',legs=('6b7050','474c34','d0c08a'),torc=1,rings=1),
 'c':dict(label='Red braid, green tunic',hair='braid',hc='b4562a',top='tunic',cloth=('62704e','424d35','c7b674'),legs=('7d6547','5d4932',None),torc=0),
 'd':dict(label='Brown hair, blue cloak',hair='long',hc='6e4a2c',top='cloak',cloth=('586c80','3b4a5a','d3c391'),under='c0a063',legs=('8a7350','66523a','c9b27a'),torc=1),
 'e':dict(label='Short dark hair, ochre tunic',hair='short',hc='4a3526',top='tunic',cloth=('c39a4c','93702f','5d4a2c'),legs=('5b6470','434a54',None),torc=0),
 'f':dict(label='Two braids, brown cloak',hair='twin',hc='c08a45',top='cloak',cloth=('7a5b3d','573f2a','b79a63'),under=None,legs=('55634a','3b4735','c9b27a'),torc=1),
}
def shade(c,k): return '%02x%02x%02x'%tuple(int(min(255,v*k)) for v in hx(c))
def tint(p,m,col,a): m=m&(p.a>0); p.c[m]=p.c[m]*(1-a)+hx(col)*p.c[m].mean(1,keepdims=True)/max(1,p.c[m].mean() if m.any() else 1)*a
def plaid(p,m,cl,ang=0,sp=7.5,ox=0,oy=0,stripe=False):
    if cl[1] is None: return
    t=math.radians(ang); u=(p.xx-ox)*math.cos(t)+(p.yy-oy)*math.sin(t); v=-(p.xx-ox)*math.sin(t)+(p.yy-oy)*math.cos(t)
    ax=(u,) if stripe else (u,v)
    for w in ax: tint(p,m&(((w/sp)%1)<.36),cl[1],.5)
    if cl[2]:
        for w in ax: tint(p,m&((((w/sp)-.62)%1)<.13),cl[2],.5)
def cloth(p,m,cl,ang=0,ow=2,rim=.35,depth=4,sp=7.5,ox=0,oy=0,**k):
    p.put(m,cl[0],ow=ow,rim=rim,depth=depth,**k); plaid(p,m,cl,ang,sp,ox,oy)

# ---- heads (from above, the face looks down) ----
def head(v):
    p=new('head'); x,y=15.5,16; h=v['hc']; dk,lt=shade(h,.66),shade(h,1.22)
    def strands(m,cx,cy,r,a0,a1,n,col,w=.6,bend=0):
        for i in range(n):
            t=math.radians(a0+(a1-a0)*i/(n-1)); q=t+bend
            p.line([(cx+math.sin(t)*1.5,cy-math.cos(t)*1.5),(cx+math.sin(t)*r*.55,cy-math.cos(t)*r*.55),(cx+math.sin(q)*r,cy-math.cos(q)*r)],w,col,m)
    st=v['hair']
    if st=='long':                                                    # loose down the nape and shoulders
        back=p.poly([(x-9,17),(x-13,10),(x-13,4.6),(x-9.6,5),(x-7.6,3),(x-4,3.8),(x-1,2.8),(x+2.4,3.6),(x+6,3),(x+8.8,4.6),(x+12.8,4),(x+13,10),(x+9,17)],1)
        p.put(back,h,rim=.35,depth=4)
        for i in range(-5,6): p.line([(x+i*1.7,13),(x+i*2.2,8),(x+i*2.5+(.7 if i%2 else -.6),2.5)],1,dk if i%2 else lt,back)
    if st=='braid':
        for bx,by,q in((x,7.6,3.2),(x+3.4,5.6,3),(x+7,5,2.7),(x+10.2,5.6,2.4)): p.put(p.ell(bx,by,q,2.3,-20),h,ow=1.3,rim=.4,depth=2)
        p.put(p.ell(x+12.4,7.6,1.2,1.6),LEA,ow=.8,depth=1)
    if st=='twin':
        for d in(-1,1):
            for i in range(4): p.put(p.ell(x+d*(8.6+.9*i),11.6-i*2.3,2.6-.2*i,2),h,ow=1.4,rim=.4,depth=2)
            p.put(p.ell(x+d*11.6,4.2,1.5,1.2),BRASS,ow=.9,depth=1)
    # face: brow, nose, moustache seen past the hair
    p.put(p.ell(x,y+3.2,7.7,8.6),SKIN,rim=.22,depth=4)
    for d in(-1,1): p.put(p.ell(x+d*8.9,y+1.8,1.7,2.6),SKIN,ow=1.1,depth=1.6)       # ears
    mo=p.poly([(x,y+9.6),(x-4.6,y+9),(x-8.2,y+12.2),(x-4,y+12),(x,y+11.4),(x+4,y+12),(x+8.2,y+12.2),(x+4.6,y+9)],.3)
    p.put(mo,h if st!='limed' else 'd8b670',ow=1.1,rim=.3,depth=1.6)
    p.put(p.ell(x,y+10.6,1.7,2.6),SKL,ow=1,rim=.2,depth=1.6)                        # nose
    if st=='limed':                                                   # stiff with lime, combed back in spikes
        pts=[]
        for i,a in enumerate(np.linspace(-118,118,15)):
            t=math.radians(a); r=(14.2 if abs(a)<70 else 11.6) if i%2==0 else 9
            pts.append((x+math.sin(t)*r*.92,y+.5-math.cos(t)*r))
        pts+=[(x+5,y+7.6),(x,y+6.4),(x-5,y+7.6)]
        m=p.poly(pts,.25); p.put(m,h,rim=.32,depth=5)
        for i,a in enumerate(np.linspace(-118,118,15)):
            t=math.radians(a); p.line([(x+math.sin(t)*2,y+5-math.cos(t)*4),(x+math.sin(t)*12.6*.92,y+.5-math.cos(t)*12.6)],.75,'b59a63' if i%2 else 'fbf4da',m)
        p.put(p.poly([(x-5.6,y+7.4),(x,y+5.6),(x+5.6,y+7.4),(x+2.4,y+3.6),(x-2.4,y+3.6)],.4),'b98f4c',ow=0,rim=.1)
    else:
        r=9.2 if st=='short' else 9.7
        dome=p.ell(x,y-.2,r,r)&~p.ell(x,y+12.4,5.6,5.2); p.put(dome,h,rim=.3,depth=5)
        cy=y-1.5
        # locks combed out from the crown, uneven so that it reads as hair and not a cap
        if st!='short':                                               # combed back off the forehead
            for i,o in enumerate(np.linspace(-9,9,13)):
                w=(.5 if i%3 else -.4); p.line([(x+o*.62,y+7.6),(x+o*.95+w,y+3),(x+o*1.02-w,y-3),(x+o*.7+w*.5,y-9.6)],1 if i%2 else .75,dk if i%2 else lt,dome)
        if st=='short':
            for i in range(26):
                a=i*2.4; q=1.6*math.sqrt(i)+1; p.line([(x+math.sin(a)*q,cy+1-math.cos(a)*q),(x+math.sin(a+.3)*(q+1.8),cy+1-math.cos(a+.3)*(q+1.8))],.8,lt if i%2 else dk,dome)
        if st in('braid','twin'): p.line([(x,y-9),(x,y+6)],.8,dk,dome)
        if st=='twin':
            for d in(-1,1): p.put(p.cap(x+d*7.4,y+3,1.7,x+d*8.6,y-5,1.9),h,ow=1,rim=.4,depth=1.6)
        if st in('braid','long') : p.line([(x-9.4,y+.6),(x-6.6,y+5),(x,y+6.4),(x+6.6,y+5),(x+9.4,y+.6)],1.2,LEA if st=='braid' else dk,dome)
        
    return p.out()

# ---- torsos ----
def torc(p,cx,cy,rx=8,ry=8.2):
    ring=p.ell(cx,cy,rx,ry)&~p.ell(cx,cy,rx-2.3,ry-2.3); p.put(ring,GOLD,ow=.9,rim=.4,depth=1.1)
def upper(p,cx,hy,v):
    f=lambda y:y+hy-34; top=v['top']; ny=f(29.5)
    if top=='bare' or (top=='cloak' and not v['under']): sk=1
    else: sk=0
    col=v['cloth'] if top=='tunic' else (v.get('under'),None,None)
    for d in(-1,1):
        m=p.ell(cx+d*15.4,f(25),6,9.4)
        if sk: p.put(m,SKIN,depth=4,rim=.26)
        else: cloth(p,m,col,depth=4,ox=cx)
    body=p.ell(cx,f(23.8),17,12.2)
    if sk:
        p.put(body,SKIN,depth=7,rim=.28)
        for d in(-1,1):
            p.line([(cx+d*3.6,f(14.4)),(cx+d*8.6,f(16.4)),(cx+d*10.4,f(21.6))],.9,SKD,body)       # shoulder blades
            p.line([(cx+d*12.6,f(17)),(cx+d*13.6,f(24)),(cx+d*12.2,f(31))],.8,SKD,body)           # deltoids
            p.put(p.ell(cx+d*8,f(20.6),2.6,1.8,d*30),SKL,ow=0,rim=0,clip=body)
        p.line([(cx,f(12.6)),(cx,f(21))],.9,SKD,body)
    else:
        cloth(p,body,col,depth=7,ox=cx,oy=f(23),ang=0)
        for d in(-1,1):
            for a,b in((4,7),(9.5,12)): p.line([(cx+d*a,f(13)),(cx+d*b,f(21))],.7,shade(col[0],.6),body)
    if top=='cloak':
        # worn over the back and one shoulder, pinned at his sword shoulder (picture left)
        m=p.poly([(cx-13.5,f(33)),(cx-17,f(26)),(cx-14.5,f(16)),(cx-7,f(10.6)),(cx+7,f(10.4)),(cx+15.5,f(14)),(cx+21,f(22)),(cx+20.2,f(31)),(cx+15,f(35)),(cx+7.6,f(33.5)),(cx-7,f(32.5))],2.4)
        cloth(p,m,v['cloth'],ang=12,depth=5,rim=.4,sp=8.2,ox=cx,oy=f(20))
        for q in(((cx-11.5,f(31)),(cx-6,f(20)),(cx+4,f(13.5))),((cx-10,f(32)),(cx+1,f(20)),(cx+13,f(16))),((cx+9,f(33)),(cx+14.6,f(25)),(cx+18.6,f(21)))):
            p.line(q,1,shade(v['cloth'][0],.55),m)
        p.put(p.ell(cx-12.6,f(31),2.3,2.3),BRASS,ow=1,depth=1.6); p.dot(cx-12.6,f(31),.8,'8a6a2c')
    p.put(p.ell(cx,ny,6.6,7),SKIN,ow=1.2,depth=4,rim=.25)
    if v['torc']: torc(p,cx,ny)
def lower(p,cx,top,to,w,v):
    """back below the shoulders: trousers, belt, back or cloth"""
    t=v['top']; cl=v['cloth'] if t!='bare' else None
    cloth(p,p.rect(cx-w*.92,top,cx+w*.92,top+9,1.5),v['legs'],depth=3,ox=cx,sp=6.5)
    y=top+8.4; m=p.poly([(cx-w*.86,y),(cx+w*.86,y),(cx+w*1.02,to+2),(cx-w*1.02,to+2)],1.2)
    if t=='bare':
        p.put(m,SKIN,depth=6,rim=.28); p.line([(cx,y+1),(cx,to+2)],1.1,SKD,m)
        for d in(-1,1):
            p.line([(cx+d*4.4,y+2),(cx+d*5.2,y+(to-y)*.55),(cx+d*4,to)],.7,SKD,m)
            for k in(.5,.7,.88): p.line([(cx+d*w*.95,y+(to-y)*k),(cx+d*w*.6,y+(to-y)*k+1.6)],.6,SKD,m)
    else:
        if t=='cloak': m=p.poly([(cx-w*1.08,y-4),(cx-w*.5,y-5.6),(cx+w*.1,y-4.2),(cx+w*.7,y-5.8),(cx+w*1.12,y-3.6),(cx+w*1.08,to+2),(cx-w*1.02,to+2)],1.2)
        cloth(p,m,cl,depth=6,ox=cx,oy=y,ang=6 if t=='cloak' else 0,rim=.36)
        for o in(-.62,-.2,.25,.66): p.line([(cx+w*o,y-3),(cx+w*o*.85,to)],.8,shade(cl[0],.6),m)
    if t!='cloak':
        b=p.rect(cx-w*.93,y-1.6,cx+w*.93,y+2,1); p.put(b,LEA,ow=1.3,depth=2)
        for i in(-2,-1,0,1,2): p.dot(cx+i*w*.36,y+.2,.8)
def torso(v): p=new('torso'); upper(p,25.5,34,v); return p.out()
def crouch(v): p=new('torsoCrouch'); lower(p,27.5,3,37,13.5,v); upper(p,27.5,54,v); return p.out()
def proneT(v): p=new('torsoProne'); lower(p,25.5,3,31,13,v); upper(p,25.5,48,v); return p.out()

# ---- limbs ----
def upperArm(n,d,v):
    p=new(n); x=12.5; arm=p.cap(x,12,5.4,x,33,4.4); p.put(arm,SKIN,ow=2,rim=.24)
    p.line([(x-d*2.4,15),(x-d*1,20),(x-d*2,25)],.7,SKD,arm)
    cl=v['cloth'] if v['top']=='tunic' else ((v['under'],None,None) if v.get('under') else None)
    if cl:
        sl=p.cap(x,12,6.1,x,25,6)&(p.yy<27.4); cloth(p,sl,cl,ow=2,ox=x,oy=11,sp=6.5); p.line([(x-5.8,25.6),(x+5.8,25.6)],1,cl[2] or shade(cl[0],1.25),sl)
    elif v.get('rings') or n=='upperArmLeft':
        r=p.rect(x-5.3,24,x+5.3,26.4,.7)&arm; p.put(r,GOLD if v['torc'] else BRASS,ow=.9,depth=1.1)
    return p.out()
def forearm(n,d,v):
    p=new(n); x=11.5; arm=p.cap(x,11,4.6,x,36,3.5); p.put(arm,SKIN,ow=2,rim=.24); p.line([(x+d*1.3,15),(x+d*.8,24)],.6,SKD,arm)
    if v['top']=='tunic':
        b=p.rect(x-4.2,26,x+4.2,34.5,.8); p.put(b,LEA,ow=1.1,depth=2.6)
        for y in(28.4,31.6): p.line([(x-4.4,y),(x+4.4,y)],.7,LEAD,b)
    elif v.get('rings') or n=='forearmLeft':
        for y in((30,33) if v.get('rings') else (32,)): p.put(p.rect(x-4,y-.9,x+4,y+.9,.5)&arm,BRASS,ow=.8,depth=1)
    return p.out()
def thigh(n,d,v):
    b=BOX[n]; ky=b[7]; p=new(n); x=16.5; c=p.cap(x,16,8.6,x,ky,7.4)
    cloth(p,c,v['legs'],ow=2,depth=5,ox=x+1,sp=7)
    for a,e in((-3.4,-5),(1.2,1.8),(4.4,3.4)): p.line([(x+a,ky-12),(x+e,ky-1)],.8,shade(v['legs'][0],.55),c)
    return p.out()
def shin(n,d,v):
    b=BOX[n]; ay=b[7]; p=new(n); x=14.5
    m=p.cap(x,6,7,x,ay-2,5.6)&(p.yy<ay+1.4); p.put(p.cap(x,ay-3,4,x,ay+1.6,4)&(p.yy<ay+4),SKIN,ow=1.6)
    cloth(p,m,v['legs'],ow=1.9,ox=x+1,sp=7); p.line([(x-6,ay-1.6),(x+6,ay-1.6)],1.6,LEA,m)       # tied at the ankle
    p.line([(x-3,8),(x-1.6,ay-3)],.8,shade(v['legs'][0],.55),m); p.line([(x+3.4,11),(x+2.2,ay-3)],.8,shade(v['legs'][0],.55),m)
    a=np.array(p.out()); f=np.clip(np.arange(a.shape[0])/5,0,1); a[...,3]=(a[...,3]*f[:,None]).astype('uint8'); return Image.fromarray(a)
def boot(n):                                                          # a plain one-piece leather shoe
    t=np.array(crop(n).resize([int(q*S) for q in BOX[n][2:4]],Image.BICUBIC)).astype(float); p=new(n)
    ins=edt(t[...,3]>110)>1.9*S; p.put(ins,'8a6038',ow=1.9,rim=.36,depth=3.4)
    e=ins&(edt(ins)<1*S); p.c[e]=hx(LEAD); return p.out()

# ---- fallen, front view ----
def dead(v):
    p=new('dead'); L=v['legs']; h=v['hc']; dk,lt=shade(h,.66),shade(h,1.22); top=v['top']; X=45.8
    if top=='cloak':                                                  # the cloak spread under him
        m=p.poly([(33,31),(24,48),(21.5,70),(27,86),(36,82.5),(46,88),(56,82.5),(67,86.5),(70.5,68),(67,48),(58.5,31)],3); cloth(p,m,v['cloth'],ang=8,depth=6,sp=9,ox=X,oy=40)
        for a,b in(((30,46),(27.5,82)),((62,46),(65.5,82)),((26,56),(24,74))): p.line([a,b],1,shade(v['cloth'][0],.55),m)
    def leg(hip,knee,ank,toe):
        f=p.cap(*ank,3.5,*toe,3.1); p.put(f,'8a6038',ow=2,rim=.34,depth=3); e=f&(edt(f)<.9*S); p.c[e]=hx(LEAD)
        a=(ank[0]+(knee[0]-ank[0])*.16,ank[1]+(knee[1]-ank[1])*.16)
        m=p.cap(*hip,7.4,*knee,6)|p.cap(*knee,6,*a,4.7); cloth(p,m,L,ow=2,depth=4,ang=math.degrees(math.atan2(knee[1]-hip[1],knee[0]-hip[0]))-90,sp=7,ox=hip[0]+1,oy=hip[1])
        dx,dy=ank[0]-knee[0],ank[1]-knee[1]; n=math.hypot(dx,dy); dx/=n; dy/=n
        p.line([(a[0]-dy*6+dx*2,a[1]+dx*6+dy*2),(a[0]+dy*6+dx*2,a[1]-dx*6+dy*2)],1.6,LEA,m)
        p.line([(knee[0]-3,knee[1]-2),(knee[0]+3,knee[1]-.6)],.8,shade(L[0],.55),m)
    leg((39.5,70),(38,89),(34.5,103.5),(27.5,109)); leg((53,70),(62.5,87),(57.5,102.5),(65,109.5))
    cloth(p,p.poly([(34.4,58),(57.4,58),(60,72),(47,77),(46,74),(45,77),(32,72)],1.5),L,depth=5,ox=X,sp=7)
    sl=v['cloth'] if top=='tunic' else ((v['under'],None,None) if v.get('under') else None)
    for S1,E1,H1,d in(((33,34),(22.5,40.5),(14.5,45.5),-1),((59,35),(70,37.6),(79,38),1)):
        p.put(p.cap(*S1,5.6,*E1,4.4)|p.cap(*E1,4.4,*H1,3.2),SKIN,ow=2,rim=.24)
        if sl:
            k=.66; m=p.cap(*S1,6.2,S1[0]+(E1[0]-S1[0])*k,S1[1]+(E1[1]-S1[1])*k,5.8); cloth(p,m,sl,ow=2,ang=math.degrees(math.atan2(E1[1]-S1[1],E1[0]-S1[0])),sp=6.5,ox=S1[0],oy=S1[1])
        elif d<0 or v.get('rings'):
            x,y=S1[0]+(E1[0]-S1[0])*.72,S1[1]+(E1[1]-S1[1])*.72; a=math.degrees(math.atan2(E1[1]-S1[1],E1[0]-S1[0])); p.put(p.ell(x,y,1.3,5,a),GOLD,ow=.9,depth=1.1)
    if sl:                                                            # tunic to mid thigh
        m=p.poly([(34.6,28.6),(57,28.6),(58.6,40),(57.4,58),(61,76.5),(53,78.6),(46,77),(39,78.6),(31,76.5),(34.2,58),(33,40)],2); cloth(p,m,sl,ow=2,depth=7,ox=X,oy=30,sp=8)
        for a,b in(((37.5,64),(35.5,76)),((43,64),(42,76.5)),((50,64),(51.5,76.5)),((55,64),(57,75))): p.line([a,b],.9,shade(sl[0],.58),m)
        p.line([(31,75),(39,77),(46,75.6),(53,77),(61,75)],1.1,sl[2] or shade(sl[0],1.25),m)
        p.put(p.poly([(40,26.5),(51.6,26.5),(45.8,35.4)],.8),SKIN,ow=1.1,depth=3)
    else:
        m=p.poly([(35,29.4),(56.6,29.4),(59.4,36),(57.4,48),(57,60),(34.6,60),(34.2,48),(32.2,36)],2.4); p.put(m,SKIN,ow=2,rim=.28,depth=6)
        for d in(-1,1):
            p.line([(X+d*1,41.6),(X+d*6,42.6),(X+d*10.6,39.4)],1,SKD,m); p.put(p.ell(X+d*5.6,36.4,3.2,2,d*10),SKL,ow=0,rim=0); p.put(p.ell(X+d*6.4,39.4,.8,.7),'b0694a',ow=0,rim=0)
            p.line([(X+d*7.4,45),(X+d*6.4,57)],.7,SKD,m)
        p.line([(X,33),(X,56)],.9,SKD,m)
        for y in(47.6,51.6): p.line([(X-5,y),(X+5,y)],.7,SKD,m)
        p.put(p.ell(X,55,.8,1),'a8704a',ow=0,rim=0)
    p.put(p.rect(33.8,58.6,57.8,62.6,1),LEA,ow=1.5,depth=2.4)
    for x in(37,41,51,55): p.dot(x,60.6,.9)
    p.put(p.ell(X,60.6,3.2,2.6),BRASS,ow=1,depth=2); p.put(p.ell(X,60.6,1.4,1.1),LEAD,ow=0,rim=0)
    if top=='cloak':
        for q in(((32,30),(39,27.4),(44,31),(37,38),(31.4,43)),((60,30),(53,27.4),(49.6,30),(56,40),(61.4,47))):
            m=p.poly(q,1.6); cloth(p,m,v['cloth'],ang=20,ow=1.7,depth=3,sp=8,ox=X)
        p.put(p.ell(38.4,33.4,2.4,2.4),BRASS,ow=1,depth=1.6)
    # head
    st=h and v['hair']; x=X
    p.put(p.rect(x-4.2,24,x+4.2,31.4,1.6),SKIN,ow=1.4)
    if v['torc']: p.put(p.ell(x,29,6.6,3.6)&~p.ell(x,27.6,5.4,2.9),GOLD,ow=1,depth=1.1); p.dot(x-1.7,32,1.2,GOLD); p.dot(x+1.7,32,1.2,GOLD)
    if st=='long':
        m=p.poly([(x-9.6,10),(x-12.4,22),(x-13.4,32),(x-8.6,30.6),(x-6.4,33),(x-5,24),(x+5,24),(x+6.4,33),(x+8.8,30.6),(x+13.4,32),(x+12.4,22),(x+9.6,10)],1); p.put(m,h,rim=.35,depth=4)
        for d in(-1,1):
            for o in(7.6,9.6,11.4): p.line([(x+d*o*.9,16),(x+d*o,31)],.7,dk if o!=9.6 else lt,m)
    if st in('braid','twin'):
        for d in((1,) if st=='braid' else (-1,1)):
            for i in range(5): p.put(p.ell(x+d*(9.4+.5*i),20.5+i*3,2.5-.15*i,2),h,ow=1.4,rim=.4,depth=2)
            p.put(p.ell(x+d*12,35,1.6,1.3),BRASS if st=='twin' else LEA,ow=.9,depth=1)
    if st=='limed':
        pts=[]
        for i,a in enumerate(np.linspace(-105,105,13)):
            t=math.radians(a); r=16 if i%2==0 else 12; pts.append((x+math.sin(t)*r*.88,17.4-math.cos(t)*r))
        m=p.poly(pts,.25); p.put(m,h,rim=.32,depth=5)
        for i,a in enumerate(np.linspace(-105,105,13)):
            t=math.radians(a); p.line([(x+math.sin(t)*6,17.4-math.cos(t)*6),(x+math.sin(t)*13*.88,17.4-math.cos(t)*13)],.75,'b59a63' if i%2 else 'fbf4da',m)
    for d in(-1,1): p.put(p.ell(x+d*8.2,19.4,1.7,2.6),SKIN,ow=1.1,depth=1.6)
    fc=p.ell(x,18.4,7.9,9.8); p.put(fc,SKIN,ow=1.7,rim=.24,depth=5)
    if 1:
        hm=p.ell(x,15.6,*((8.8,7) if st=='limed' else (9.6,10.4)))&~p.ell(x,22,7,9)&(p.yy<20); p.put(hm,h,ow=0 if st=='limed' else 1.6,rim=.36,depth=4)
        for i in range(-6,7): t=math.radians(i*15); p.line([(x+math.sin(t)*2,9-math.cos(t)*1),(x+math.sin(t)*9.6,15.6-math.cos(t)*10.4)],.6,dk if i%2 else lt,hm)
    for d in(-1,1):
        p.line([(x+d*1.8,18.8),(x+d*5,19.2)],.95,'4a2c1c',fc); p.line([(x+d*1.6,16.6),(x+d*5.2,16.2)],1,dk if st!='limed' else 'b98f4c',fc)
    p.line([(x,18.6),(x-.8,21.6),(x+.7,21.8)],.8,'b9814f',fc)
    p.put(p.ell(x,25.6,2,1),'6b2a22',ow=0,rim=.1)
    mc=h if st!='limed' else 'd8b670'; p.put(p.poly([(x,22.4),(x-4,22.8),(x-6.6,27.4),(x-3.6,25.6),(x,24.8),(x+3.6,25.6),(x+6.6,27.4),(x+4,22.8)],.3),mc,ow=.9,rim=.25,depth=1.6)
    im=p.out(); t=np.array(crop('dead')); keep=np.zeros(t.shape[:2],bool); keep[42:58,0:15]=1; keep[27:48,77:94]=1
    t[~keep]=0; return Image.alpha_composite(im,Image.fromarray(t))
BD,BS=boot('bootDown'),boot('bootSide')
def art(v):
    d={'head':head(v),'torso':torso(v),'torsoCrouch':crouch(v),'torsoProne':proneT(v),'bootDown':BD,'bootSide':BS,'dead':dead(v)}
    for f in(upperArm,forearm,thigh,shin):
        for s,k in(('Left',-1),('Right',1)): d[f.__name__+s]=f(f.__name__+s,k,v)
    return d
