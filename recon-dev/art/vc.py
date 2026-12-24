# Local Force VC: farmer guerrilla variants on the Modular Soldiers "allied" layout.
# Uses the Gallic warband's brush code (paint.P).
import numpy as np, math
from PIL import Image
from scipy.ndimage import distance_transform_edt as edt
import paint, gaul as G
from paint import P,BOX,S,hx,new,crop,tpl
BOX['head']=[434,119,43,43,21,21]           # wider than the template's: room for the conical hat
SK,SKD,SKL='d9a06b','b07645','eebb87'; HAIR='37302c'
import os
UNIT=os.environ.get('UNIT')
TIGER='59614a' if UNIT!='ra' else '748055'
ERDL='75814f'
AUT='937743'
BELT,POUCH=('4a4c40','5d5a48') if UNIT=='cl' else ('5d6446','6d7450') if UNIT=='ra' else ('7d7a52','8f8759')
_put=P.put
def tput(s,m,col,*a,**k):                                             # tiger-stripe cloth: wavy, broken dark stripes
    _put(s,m,col,*a,**k)
    if col==TIGER:
        w=s.yy*1.35+1.5*np.sin(s.xx*.5+s.yy*.12)+.8*np.sin(s.xx*1.05+1.3); q=m&(np.sin(w)>.22)&(np.sin(s.xx*.42+s.yy*.33)>-.72)
        s.c[q]=s.c[q]*np.array([.4,.42,.42]); q=m&(np.sin(w+2.6)>.8); s.c[q]=s.c[q]*np.array([1.16,1.02,.8])
def eput(s,m,col,*a,**k):
    tput(s,m,col,*a,**k)
    if col==ERDL:
        X,Y=s.xx,s.yy; b=np.sin(X*.62+1.9*np.sin(Y*.47))+np.sin(Y*.71+1.6*np.sin(X*.41+1)); d=np.sin(X*.83+Y*.35+1.4*np.sin(Y*.6))+np.sin(Y*.93-1.3*np.sin(X*.52+2.2)); q=m&(b>.75); s.c[q]=s.c[q]*np.array([.98,.72,.68])
        q=m&(d>1.05); s.c[q]=s.c[q]*.42; q=m&(d<-1.45); s.c[q]=np.clip(s.c[q]*np.array([1.32,1.2,1.25]),0,255)
def aput(s,m,col,*a,**k):                                              # the sniper's tan, brown and green blotches
    eput(s,m,col,*a,**k)
    if col==AUT:
        X,Y=s.xx,s.yy; b=np.sin(X*.58+1.8*np.sin(Y*.5+.7))+np.sin(Y*.66+1.7*np.sin(X*.44)); d=np.sin(X*.8-Y*.3+1.5*np.sin(Y*.55+2))+np.sin(Y*.88+1.3*np.sin(X*.5+.4))
        q=m&(b>.62); s.c[q]=s.c[q]*np.array([.68,.6,.62]); q=m&(d>.95); s.c[q]=s.c[q]*np.array([.56,.78,.95]); q=m&(d<-1.5); s.c[q]=np.clip(s.c[q]*np.array([1.2,1.24,1.4]),0,255)
P.put=aput
if UNIT=='cl':                                                        # charcoal on the skin, blacker edges
    SK,SKD,SKL='bd8a5e','8f633f','d3a377'; HAIR='2a2523'; paint.OUT='232526'
    _put.__defaults__=tuple('232526' if q=='333333' else q for q in _put.__defaults__)
shade=G.shade; cloth=G.cloth
GREY='8b8377'
OUT=paint.OUT
CHECK=('d6d0be','4a4a4c',None)               # khan ran, the checked scarf
V={
 'a':dict(fn='1_straw_hat',label='Straw hat, tan shirt, brown shorts',head='hat',hat='d6a44c',top='shirt',shirt='b9ad86',sleeve='short',legs='shorts',pants='96622f',feet='bare',belt='rope'),
 'b':dict(fn='2_black_pyjamas',label='Black pyjamas, checked scarf, rice roll',head='hat',hat='dcb566',top='shirt',shirt='58575e',sleeve='rolled',legs='rolled',pants='504f56',feet='sandal',belt='canvas',scarf=1,roll=1),
 'c':dict(fn='3_field_hand',label='Bare chest, hat on his back',head='hair',hat='cf9d48',top='bare',sleeve='none',legs='shorts',pants='5c6d7c',feet='bare',belt='rope',slung=1),
 'd':dict(fn='4_head_scarf',label='Checked head scarf, faded blue shirt',head='scarf',hat='d6a44c',top='shirt',shirt='7f949d',sleeve='short',legs='shorts',pants='55545a',feet='sandal',belt='canvas',bag=1,patch='a4a08a'),
 'e':dict(fn='5_old_farmer',label='Old farmer, mended hat, undershirt',head='hat',hat='b08d5a',mended=1,top='vest',shirt='d2c8ae',sleeve='none',legs='rolled',pants='7f6040',feet='bare',belt='rope',beard='d9d5c8',hair='a5a098',patch='a98a5c'),
 'f':dict(fn='6_palm_cape',label='Palm-leaf rain cape',head='hat',hat='c4984a',top='shirt',shirt='8a7350',sleeve='short',legs='shorts',pants='55545a',feet='bare',belt='rope',cape='ab9a55'),
}

RF={
 'a':dict(fn='1_straw_hat_rig',label='Straw hat, black pyjamas, chest rig',head='hat',hat='d6a44c',top='shirt',shirt='58575e',sleeve='rolled',legs='rolled',pants='504f56',feet='sandal',belt='canvas',rig='b09a68'),
 'b':dict(fn='2_boonie_scarf',label='Bush hat, checked scarf, chest rig',head='boonie',hat='737a50',top='shirt',shirt='504f55',sleeve='rolled',legs='long',pants='504f55',feet='sandal',belt='canvas',rig='8b8759',scarf=1),
 'c':dict(fn='3_woman_fighter',label='Woman fighter, long hair, checked scarf',head='tail',hat='d6a44c',top='shirt',shirt='5b595f',sleeve='long',legs='long',pants='504f56',feet='sandal',belt='canvas',scarf=1,bag=1),
 'd':dict(fn='4_scarf_captured_kit',label='Head scarf, captured American webbing',head='scarf',hat='d6a44c',top='shirt',shirt='605d5c',sleeve='rolled',legs='rolled',pants='565456',feet='sandal',belt='canvas',web=1,pack='6b734b'),
 'e':dict(fn='5_leaf_camouflage',label='Leaf camouflage on hat and pack',head='hat',hat='c4984a',top='shirt',shirt='55555a',sleeve='long',legs='rolled',pants='504f56',feet='sandal',belt='canvas',rig='a08f62',pack='7d7850',foliage=1),
 'f':dict(fn='6_olive_shirt_pack',label='Bush hat, olive shirt, pack and rice roll',head='boonie',hat='8a8458',top='shirt',shirt='7b8058',sleeve='rolled',legs='long',pants='545359',feet='sandal',belt='canvas',pack='8a8256',packroll=1,patch='9c9468'),
}
def leaf(p,x,y,L,a,col):
    t=math.radians(a); dx,dy=math.sin(t),-math.cos(t); w=L*.24; m=p.poly([(x,y),(x+dx*L*.45-dy*w,y+dy*L*.45+dx*w),(x+dx*L,y+dy*L),(x+dx*L*.45+dy*w,y+dy*L*.45-dx*w)]); p.put(m,col,ow=.8,oc='2f3a22',rim=.2,depth=1.4); p.line([(x,y),(x+dx*L*.8,y+dy*L*.8)],.5,shade(col,1.35),m)
GRN=('5f7a3a','4d6631','76904a','68803c','8a9a50')
def sprigs(p,pts,seed,L=8,out=None):
    rg=np.random.RandomState(seed)
    for i,(x,y,a) in enumerate(pts):
        for k in(-34,30,0): leaf(p,x,y,L*(.85+.3*rg.rand()),a+k+rg.uniform(-9,9),GRN[rg.randint(5)])
def boonie(p,x,y,col):
    pts=[(x+math.sin(t)*(13.6+.7*math.sin(5*t+.6)),y+.4-math.cos(t)*(13.2+.7*math.cos(4*t))) for t in np.linspace(0,2*math.pi,60)[:-1]]
    b=p.poly(pts,.3); p.put(b,col,ow=1.9,rim=.24,depth=3); R=np.hypot(p.xx-x,p.yy-y-.4)
    for q in(10.2,11.8): m=b&(np.abs(R-q)<.4); p.c[m]=p.c[m]*.78
    c=p.ell(x,y-.2,8.3,8.7); p.put(c,col if col in(TIGER,AUT) else shade(col,1.06),ow=1.3,rim=.3,depth=4); m=c&(np.hypot((p.xx-x)/8.3,(p.yy-y+.2)/8.7)>.8); p.c[m]=p.c[m]*.8
    p.line([(x-3.4,y-5.4),(x-.6,y-.4),(x-2,y+4.6)],.9,shade(col,.68),c); p.line([(x+2.4,y-4.6),(x+3.2,y+1)],.8,shade(col,.74),c)
def pack(p,cx,y0,y1,col,v):
    """three-pocket canvas rucksack from behind and above"""
    b=p.rect(cx-10.4,y0,cx+10.4,y1,3); p.put(b,col,ow=1.7,rim=.32,depth=4)
    fl=p.rect(cx-9.6,y0+(y1-y0)*.42,cx+9.6,y1-.6,2.2); p.put(fl,shade(col,1.08),ow=1,depth=3)
    for d in(-1,1): p.line([(cx+d*4.6,y1-1),(cx+d*4.6,y0+(y1-y0)*.34)],1.3,shade(col,.6),b); p.dot(cx+d*4.6,y0+(y1-y0)*.42,.8,'8c8f8c')
    if v.get('packroll'):
        q=p.cap(cx-10.6,y0+1.4,2.7,cx+10.6,y0+1.4,2.7); p.put(q,'b7a67c',ow=1.4,depth=2.2,rim=.36)
        for i in(-7,-2.4,2.4,7): p.line([(cx+i,y0-1.6),(cx+i,y0+4.2)],.9,'6d5f40',q)
def rig_back(p,cx,f,col):
    for d in(-1,1): p.line([(cx+d*9,f(31)),(cx+d*8,f(20)),(cx-d*5,f(12))],2.8,OUT); p.line([(cx+d*9,f(31)),(cx+d*8,f(20)),(cx-d*5,f(12))],1.6,col)

_U=dict(top='shirt',belt='canvas')
MF={
 'a':dict(_U,fn='1_straw_hat_bandolier',label='Straw hat, indigo uniform, bandolier',head='hat',hat='cf9d48',shirt='505a70',sleeve='long',legs='rolled',pants='4a5266',feet='sandal',band='a89468'),
 'b':dict(_U,fn='2_bush_hat_pack',label='Bush hat, chest rig, bandolier and pack',head='boonie',hat='596073',shirt='505a70',sleeve='long',legs='long',pants='4a5266',feet='sandal',rig='a08f62',band='8f8759',pack='7d7850'),
 'c':dict(_U,fn='3_pith_helmet_pack',label='Pith helmet, full marching pack',head='pith',hat='77794f',shirt='545f75',sleeve='rolled',legs='long',pants='4c5468',feet='boots',rig='8b8759',pack='6f7449',packroll=1),
 'd':dict(_U,fn='4_parachute_cape',label='Captured parachute-silk cape',head='boonie',hat='737a50',shirt='4a5266',sleeve='long',legs='rolled',pants='474f62',feet='sandal',silk=1,rig='a08f62'),
 'e':dict(_U,fn='5_veteran',label='Veteran, bare head, crossed bandoliers',head='crop',hat='cf9d48',shirt='687388',sleeve='rolled',legs='long',pants='4a5266',feet='boots',band='a89468',cross=1,scarf=1),
 'f':dict(_U,fn='6_netted_helmet',label='Netted pith helmet with leaves',head='pith',hat='6a7048',net=1,shirt='4b5469',sleeve='long',legs='long',pants='464e61',feet='boots',band='8f8759',pack='6f7449',foliage=1),
}
def pith(p,x,y,col,net):
    b=p.ell(x,y+.4,13.2,14.8); p.put(b,col,ow=1.9,rim=.3,depth=3.4); R=np.hypot((p.xx-x)/13.2,(p.yy-y-.4)/14.8); m=b&(np.abs(R-.9)<.03); p.c[m]=p.c[m]*.74
    c=p.ell(x,y-.2,9,10.2); p.put(c,shade(col,1.08),ow=1.2,rim=.34,depth=6); m=c&(np.hypot((p.xx-x)/9,(p.yy-y+.2)/10.2)>.84); p.c[m]=p.c[m]*.72
    for a in(0,60,120): t=math.radians(a); p.line([(x-math.sin(t)*7.4,y-.2+math.cos(t)*8.4),(x+math.sin(t)*7.4,y-.2-math.cos(t)*8.4)],.7,shade(col,.76),c)
    p.put(p.ell(x-3,y-4,2.4,1.7,-30),shade(col,1.32),ow=0,rim=0,clip=c); p.put(p.ell(x,y-.2,1.5,1.5),shade(col,.9),ow=.8,depth=1)
    if net:
        for k in range(-7,8):
            for g in(1,-1): m=b&(np.abs((p.xx-x)+g*(p.yy-y)-k*4.4)<.42); p.c[m]=p.c[m]*.62
def bandolier(p,A,B,col,n=6,w=2.9,clip=None):
    """a cloth bandolier: a strap sewn into ammunition pockets"""
    t=p.cap(*A,w,*B,w); p.put(t,col,ow=1.4,depth=2.2,rim=.34,clip=clip); dx,dy=B[0]-A[0],B[1]-A[1]; l=math.hypot(dx,dy); dx/=l; dy/=l
    for i in range(1,n+1):
        a=l*i/(n+1); x,y=A[0]+dx*a,A[1]+dy*a; p.line([(x-dy*w,y+dx*w),(x+dy*w,y-dx*w)],.95,shade(col,.5),t)
        a-=l/(n+1)*.5; x,y=A[0]+dx*a,A[1]+dy*a; p.dot(x,y,.55,'5b4a2c')
SILK=('707a4c','4c5a34','7d6544','a39a68')
def silk(p,m,SILK,seed,ox,oy,folds):
    """camouflage parachute cloth: soft blotches and long folds"""
    p.put(m,SILK[0],ow=1.9,rim=.34,depth=4); rg=np.random.RandomState(seed); ys,xs=np.where(m); x0,x1,y0,y1=xs.min()/S,xs.max()/S,ys.min()/S,ys.max()/S; k=(p.c/np.maximum(hx(SILK[0]),1)).mean(2)
    for i in range(int((x1-x0)*(y1-y0)/42)):
        c=hx(SILK[1+i%3]); x,y=rg.uniform(x0,x1),rg.uniform(y0,y1); b=m&(p.ell(x,y,rg.uniform(2.2,4.4),rg.uniform(1.6,3),rg.uniform(0,180))|p.ell(x+rg.uniform(-3,3),y+rg.uniform(-2,2),2.2,1.7,rg.uniform(0,180)))
        p.c[b]=np.clip(c*k[...,None],0,255)[b]
    for q in folds: p.line(q,1,shade(SILK[1],.7),m)

_N=dict(top='shirt',belt='canvas',star=1,tabs=1,legs='long',feet='boots')
NVA={
 'a':dict(_N,fn='1_pith_helmet_rig',label='Tan pith helmet, chest rig, brown boots',head='pith',hat='aba178',shirt='6d7a48',pants='667244',sleeve='long',rig='ac9966',bootcol='85592f'),
 'b':dict(_N,fn='2_trail_soldier',label='Off the trail: bush hat, pack, rice tube, sandals',head='boonie',hat='69744a',shirt='727e50',pants='6a7549',sleeve='rolled',feet='sandal',roll=1,pack='8a8256',packroll=1),
 'c':dict(_N,fn='3_netted_helmet',label='Netted helmet with leaves, rig and pack',head='pith',hat='6c734a',net=1,shirt='66734a',pants='606c46',sleeve='long',rig='8b8759',pack='6f7449',foliage=1),
 'd':dict(_N,fn='4_steel_helmet',label='Steel helmet, assault troops',head='steel',hat='5a6549',shirt='6d7a48',pants='667244',sleeve='rolled',rig='ac9966',band='a89468',bootcol='85592f'),
 'e':dict(_N,fn='5_leaf_ring',label='Leaf camouflage ring on his back',head='pith',hat='7d8055',shirt='66734a',pants='606c46',sleeve='long',rig='a08f62',ring=1),
 'f':dict(_N,fn='6_khaki_uniform',label='Fresh from the North: khaki uniform, full pack',head='pith',hat='b5a97e',shirt='a5966a',pants='9a8b60',sleeve='long',rig='7d8055',pack='6f7449',packroll=1),
}
def steel(p,x,y,col):
    b=p.ell(x,y,11.4,12.6); p.put(b,col,ow=1.9,rim=.44,depth=8); R=np.hypot((p.xx-x)/11.4,(p.yy-y)/12.6); m=b&(np.abs(R-.88)<.035); p.c[m]=p.c[m]*.68; m=b&(R>.93); p.c[m]=np.clip(p.c[m]*1.25,0,255)
    p.put(p.ell(x-3.6,y-4.6,3,2,-35),shade(col,1.4),ow=0,rim=0,clip=b)
    for d in(-1,1): p.dot(x+d*8.2,y+1,.6,shade(col,.7))
    p.line([(x+2,y+3),(x+5.4,y+6)],.7,shade(col,1.45),b); p.line([(x-1,y+7),(x+1.4,y+8.4)],.6,shade(col,.6),b)
def leafring(p,cx,cy,r,seed,L=8):
    """leaves woven into a hoop, worn on the back"""
    p.put(p.ell(cx,cy,r*.84,r*.84),'4a5a30',ow=1.7,rim=.3,depth=4); rg=np.random.RandomState(seed)
    for q,n in((.66,16),(.38,9),(.1,4)):
        for i in range(n): a=360*i/n+rg.uniform(-9,9); t=math.radians(a); leaf(p,cx+math.sin(t)*r*q,cy-math.cos(t)*r*q,L*(.8+.3*rg.rand()),a+rg.uniform(-28,28),GRN[rg.randint(5)])

_C=dict(top='shirt',belt='canvas',legs='long',feet='boots',bootcol='3f4138',paint=1)
CL={
 'a':dict(_C,fn='1_leader_ranger_beret',label="Team leader, dead Ranger's beret and dog tags",head='beret',hat='303236',shirt='464845',pants='404240',sleeve='long',rig='5d5a48',tags=1,scroll=1,pack='4f5840'),
 'b':dict(_C,fn='2_pointman_tiger_stripes',label='Pointman, captured tiger-stripe jacket',head='hair',band_col='1',hat='303236',shirt=TIGER,pants='404240',sleeve='rolled',rig='5d5a48',tags=1),
 'c':dict(_C,fn='3_radio_thief',label='Listener, captured PRC-25 radio',head='boonie',hat='474b40',shirt='474a44',pants='404240',sleeve='long',radio=1,web=1,wcol='565b43'),
 'd':dict(_C,fn='4_gunner_m1_helmet',label='Gunner, captured M1 helmet and webbing',head='m1',hat='4f563c',shirt='464845',pants='404240',sleeve='rolled',band='6a6550',cross=1,web=1,wcol='565b43',smoke=1,pack='4f5840',scroll=1),
 'e':dict(_C,fn='5_hooded_stalker',label='Stalker, black hood and cape',head='hood',hat='3a3d3e',shirt='434541',pants='3d3f3c',sleeve='long',silk=1,silkcol=('3f4340','2f3331','4d4a3c','57594a'),rig='5d5a48'),
 'f':dict(_C,fn='6_trophy_hunter',label='Trophy hunter, tiger-stripe hat, Ranger patches',head='boonie',hat=TIGER,shirt='464845',pants='404240',sleeve='none',rig='5d5a48',tags=2,scroll=2,smoke=1,bag=1,knife=1),
}
def scroll(p,x,y,a=0,k=1):
    """a cut-off Ranger scroll: black, red edge, white letters"""
    t=math.radians(a); c,q=math.cos(t),math.sin(t); f=lambda u,v:(x+(u*c-v*q)*k,y+(u*q+v*c)*k)
    m=p.poly([f(-5.4,-1),f(-2,-1.5),f(2,-1.5),f(5.4,-1),f(5.4,1.5),f(2,1.1),f(-2,1.1),f(-5.4,1.5)]); p.put(m,'17181a',ow=.95,oc='b8382c',rim=0,depth=1)
    p.line([f(-3.6,.15),f(-.7,-.15)],.75*k,'d8d3c4',m); p.line([f(.6,-.15),f(3.6,.15)],.75*k,'d8d3c4',m)
def beret(p,x,y,col):
    m=p.poly([(x+math.sin(t)*(11.4 if math.sin(t)<0 else 9.6)-.8,y-.2-math.cos(t)*10.8) for t in np.linspace(0,2*math.pi,50)[:-1]],.5); p.put(m,col,ow=1.7,rim=.2,depth=5,up=.12)
    p.line([(x-6.6,y-5.6),(x-8.6,y),(x-6.4,y+5.6)],1,shade(col,1.5),m); p.line([(x-2,y-7),(x+1,y-1),(x-1,y+5)],.9,shade(col,.6),m); p.line([(x+5.6,y-6),(x+7.2,y+1),(x+4.6,y+6.4)],.8,shade(col,1.35),m); p.dot(x,y-.4,.8,shade(col,1.6))
    q=p.poly([(x+2,y+6),(x+6.4,y+4.4),(x+6.4,y+8),(x+3,y+9.6)],.4); p.put(q,'b8382c',ow=.8,oc='17181a',rim=.1,depth=1); p.put(p.ell(x+4.4,y+6.9,1,1),'ece8dc',ow=0,rim=0)
def m1(p,x,y,col):
    b=p.ell(x,y,11.4,12.8); p.put(b,TIGER if 0 else col,ow=1.8,rim=.36,depth=7); R=np.hypot((p.xx-x)/11.4,(p.yy-y)/12.8); m=b&(np.abs(R-.84)<.06); p.c[m]=p.c[m]*.5
    rg=np.random.RandomState(4)
    for i in range(15): u,w=rg.uniform(-8,8),rg.uniform(-9,9); q=b&(R<.76)&p.ell(x+u,y+w,rg.uniform(1.2,2.6),rg.uniform(.9,1.7),rg.uniform(0,180)); p.c[q]=p.c[q]*(.62 if i%3 else 1.3)
    q=p.poly([(x+6,y+4.6),(x+10,y+2),(x+11.8,y+5.4),(x+8,y+8)],.2); p.put(q,'ddd8c8',ow=.7,oc='232526',rim=0,depth=1); p.put(p.ell(x+9,y+5,1,1),'1a1a1a',ow=0,rim=0)      # a playing card in the band
def hood(p,x,y,col):
    m=p.poly([(x-9.6,y+5),(x-10.4,y-2),(x-7.6,y-8.6),(x-2,y-12.6),(x+2.4,y-12.4),(x+7.8,y-8.4),(x+10.4,y-2),(x+9.6,y+5),(x+5.4,y+10.6),(x,y+12),(x-5.4,y+10.6)],1.4); p.put(m,col,ow=1.8,rim=.3,depth=5)
    for q in(((x,y-11),(x-.6,y-2),(x+.4,y+7)),((x-5,y-8),(x-6.4,y),(x-4,y+7.6)),((x+5,y-8),(x+6.4,y),(x+4,y+7.6))): p.line(q,1,shade(col,.58),m); p.line([(a+1,b) for a,b in q],.7,shade(col,1.35),m)
    p.put(p.ell(x,y+10.2,4.4,2),'17181a',ow=0,rim=0,clip=m)
def radio(p,cx,y0,y1):
    b=p.rect(cx-9.4,y0,cx+9.4,y1,1.4); p.put(b,'565c44',ow=1.7,rim=.3,depth=3); p.put(p.rect(cx-9.4,y0,cx+9.4,y0+5,1),'6b7156',ow=1,depth=2)
    for u in(-6,-1.6): p.dot(cx+u,y0+2.6,1.3,'2b2d28')
    p.put(p.rect(cx+2,y0+1.3,cx+6,y0+3.8,.4),'b9b48c',ow=.6,depth=1)
    for q in(.55,.8): p.line([(cx-9.4,y0+(y1-y0)*q),(cx+9.4,y0+(y1-y0)*q)],1.1,'3a3e30',b)
    a=[(cx+7.6,y0+1.4),(cx+13,y0+.2),(cx+19,y0+3.6),(cx+22.6,y0+10)]; p.line(a,1.5,'232526')
    im=Image.new('1',(p.w*S,p.h*S)); from PIL import ImageDraw as D_; D_.Draw(im).line([(u*S,w*S) for u,w in a],fill=1,width=int(1.7*S),joint='curve'); q=np.array(im); p.c[q]=hx('232526'); p.a[q]=1; im=Image.new('1',(p.w*S,p.h*S)); D_.Draw(im).line([(u*S,w*S) for u,w in a],fill=1,width=int(.7*S),joint='curve'); q=np.array(im); p.c[q]=hx('8a8d80')

_R=dict(top='shirt',belt='canvas',legs='long',feet='boots',bootcol='4c5038',gpaint=1,web=1,wcol='5f6847')
RA={
 'a':dict(_R,fn='1_team_leader',label='Team leader (One-Zero): tiger stripes, smokes',head='boonie',hat=TIGER,shirt=TIGER,pants=TIGER,sleeve='long',pack='6a7349',ruck=1,smoke=1,knife=1,skin='f0ba88'),
 'b':dict(_R,fn='2_radio_operator',label='Radio operator: leaf camouflage, PRC-25',head='boonie',hat='6d7650',shirt=ERDL,pants=ERDL,sleeve='rolled',radio=1,smoke=1,skin='f0ba88',hair='8a5f38'),
 'c':dict(_R,fn='3_point_man',label='Point man: green cravat, captured AK and chest rig',head='scarf',rag='68724a',hat='6d7650',shirt=TIGER,pants=TIGER,sleeve='rolled',web=0,rig='ac9966',skin='c98e5c'),
 'd':dict(_R,fn='4_machine_gunner',label='Machine gunner: belts of 7.62, towel, bare arms',head='crop',hat='6d7650',shirt='6f7850',pants='6a7349',sleeve='none',web=0,links=1,scarf=1,rag='7c8558',skin='8f5f3f',hair='211d1b',gpaint=0,pack='6a7349',ruck=1),
 'e':dict(_R,fn='5_medic',label='Medic: jungle fatigues and aid bag',head='boonie',hat='6d7650',shirt='737c54',pants='6d7650',sleeve='rolled',bag=1,medic=1,pack='6a7349',skin='f0ba88',hair='5a3f2a',gpaint=0),
 'f':dict(_R,fn='6_grenadier',label='Grenadier: tiger hat, 40mm vest, leaf camouflage',head='boonie',hat=TIGER,shirt=ERDL,pants=ERDL,sleeve='long',web=0,forty=1,pack='6a7349',ruck=1,skin='e3ab78'),
}
def links(p,A,B,clip=None):
    """a belt of linked 7.62"""
    t=p.cap(*A,2.5,*B,2.5); p.put(t,'b88d3e',ow=1.4,depth=2,rim=.25); dx,dy=B[0]-A[0],B[1]-A[1]; l=math.hypot(dx,dy); dx/=l; dy/=l; n=int(l/2)
    for i in range(1,n): a=l*i/n; x,y=A[0]+dx*a,A[1]+dy*a; p.line([(x-dy*2.6,y+dx*2.6),(x+dy*2.6,y-dx*2.6)],.75,'5b4320',t)
    p.line([(A[0]-dy*.9,A[1]+dx*.9),(B[0]-dy*.9,B[1]+dx*.9)],.8,'3c3a34',t)

_S=dict(top='shirt',belt='canvas',feet='sandal',gpaint=1,hat=AUT,shirt=AUT,pants=AUT,sleeve='long',legs='long',bagcol='7d7850')
_O=dict(top='shirt',belt='canvas',feet='boots',legs='long',star=1,holster=1,bagcol='7a5230',hair='7d776c')
SC={
 'a':dict(_S,fn='sniper_1_hooded_camouflage',label='Sniper: hooded camouflage suit',head='hood',bag=1),
 'b':dict(_S,fn='sniper_2_grass_suit',label='Sniper: grass and leaf suit',head='ghillie',hat='8a7f4a',cape='94884e',foliage=1),
 'c':dict(_S,fn='sniper_3_tree_climber',label='Sniper: tree climber, leafed hat, cape, rope',head='boonie',feet='bare',silk=1,silkcol=('9a7a40','5f5230','6b7244','b79a5e'),foliage=1,coil=1,legs='rolled'),
 'd':dict(_O,fn='commander_1_field_commander',label='Commander: greying, olive uniform, chest rig',head='crop',hat='6f7449',shirt='747448',pants='6c6c43',sleeve='rolled',rig='ac9966',bag=1,bootcol='85592f'),
 'e':dict(_O,fn='commander_2_senior_officer',label='Commander: peaked cap, khaki, field glasses',head='cap',hat='8f8a5a',shirt='a5966a',pants='9a8b60',sleeve='long',sam=1,tabs=1,binos=1,glasses=1,bag=1,bootcol='4a3524'),
 'f':dict(_O,fn='commander_3_guerrilla_leader',label='Commander: black pyjamas, map case, field glasses',head='crop',hat='6f7449',shirt='55545a',pants='504f56',sleeve='rolled',feet='sandal',scarf=1,binos=1,bag=1,hair='37302c',band_=1),
}
def ghillie(p,x,y,col):
    cape(p,x,y,16.4,16.4,col,9); sprigs(p,[(x+math.sin(math.radians(a))*q,y-math.cos(math.radians(a))*q,a+b) for a,q,b in((-150,7,0),(-95,8,10),(-40,8,-8),(20,8,5),(75,8,-5),(130,7,0),(0,1,20))],17,6.4)
def cap(p,x,y,col):
    """a peaked officer's cap: soft crown, red band, black visor to the front"""
    q=p.poly([(x-8.4,y+7),(x-7,y+12.4),(x-3,y+15),(x+3,y+15),(x+7,y+12.4),(x+8.4,y+7)],.8); p.put(q,'2a2826',ow=1.7,rim=.2,depth=2); p.line([(x-4.4,y+12.6),(x,y+13.6),(x+4.4,y+12.6)],.9,'77736c',q)
    b=p.ell(x,y+1.6,10,10.6); p.put(b,'a83428',ow=1.6,rim=.2,depth=2)
    c=p.ell(x,y-2.2,11.2,10); p.put(c,col,ow=1.2,rim=.34,depth=4); R=np.hypot((p.xx-x)/11.2,(p.yy-y+2.2)/10); m=c&(np.abs(R-.8)<.035); p.c[m]=p.c[m]*.7
    p.line([(x-5,y-5),(x-2,y-1),(x-4,y+3.6)],.9,shade(col,.7),c); p.line([(x+4,y-5.6),(x+4.8,y+1)],.8,shade(col,.74),c); p.put(p.ell(x,y+9.6,1.8,1.5),'e2b84a',ow=.8,depth=1)
def binos(p,x,y,k=1):
    for d in(-1,1): p.put(p.rect(x+d*2.5-1.9,y-3.6*k,x+d*2.5+1.9,y+3.6*k,1),'34373a',ow=1.1,rim=.3,depth=1.6); p.put(p.ell(x+d*2.5,y+3*k,1.3,.8),'8fa7b0',ow=0,rim=0)
    p.put(p.rect(x-1,y-1.6,x+1,y+1,.3),'4a4d50',ow=.6,depth=1)
def coil(p,x,y,r):
    m=p.ell(x,y,r,r)&~p.ell(x,y,r*.5,r*.5); p.put(m,'b0935c',ow=1.4,rim=.3,depth=2); R=np.hypot(p.xx-x,p.yy-y); T=np.arctan2(p.yy-y,p.xx-x)
    for q in(.62,.76,.89): e=m&(np.abs(R-q*r)<.36); p.c[e]=p.c[e]*.62
    e=m&(np.sin(T*26+R*2)>.6); p.c[e]=p.c[e]*.84; p.put(p.rect(x-1.4,y-r-.4,x+1.4,y-r*.44,.4),'8a6f40',ow=.9,depth=1)

# ---- the conical hat from above: a shaded cone, woven rings, bamboo ribs ----
def hat(p,cx,cy,r,col,mended=0,ry=None):
    ry=ry or r; m=p.ell(cx,cy,r,ry); p.put(m,col,ow=1.9,rim=.2,depth=3,up=.04)
    X,Y=(p.xx-cx)/r,(p.yy-cy)/ry; R=np.hypot(X,Y); lit=(-.55*X-.83*Y)/np.maximum(R,1e-3)
    k=1+.17*lit*np.clip(R*5,0,1); k*=.86+.2*np.clip(R,0,1); p.c[m]=np.clip(p.c[m]*k[m][:,None],0,255)
    dk,lt=shade(col,.68),shade(col,1.2)
    for q in(.3,.53,.76):
        ring=m&(np.abs(R-q)<.45/r); p.c[ring]=p.c[ring]*.76
        ring=m&(np.abs(R-q-.95/r)<.4/r); p.c[ring]=np.clip(p.c[ring]*1.1,0,255)
    for i in range(16):
        t=math.radians(i*22.5+8); w=.55
        a=(.12 if i%2 else .34); ray=m&(np.abs(X*math.cos(t)+Y*math.sin(t))*r<w*.5)&((-X*math.sin(t)+Y*math.cos(t))>a)&(R<.93); p.c[ray]=p.c[ray]*.84
    band=m&(R>1-1.9/r); p.c[band]=np.clip(p.c[band]*1.1,0,255); e=m&(np.abs(R-(1-2/r))<.42/r); p.c[e]=p.c[e]*.72
    p.put(p.ell(cx,cy,r*.11,ry*.11),shade(col,.74),ow=.6,oc=shade(col,.5),rim=.2,depth=1,up=.4)
    if mended:
        q=p.poly([(cx+r*.2,cy-r*.62),(cx+r*.62,cy-r*.42),(cx+r*.5,cy-r*.05),(cx+r*.12,cy-r*.22)],.4); p.put(q,'8d7d62',ow=.8,oc='5a4630',rim=.2,depth=2)
        for a,b in(((cx+r*.28,cy-r*.68),(cx+r*.24,cy-r*.5)),((cx+r*.48,cy-r*.57),(cx+r*.43,cy-r*.4)),((cx+r*.66,cy-r*.25),(cx+r*.5,cy-r*.26))): p.line([a,b],.7,'e6d9b8',m)
        f=p.poly([(cx-r*1.1,cy+r*.5),(cx-r*.74,cy+r*.42),(cx-r*.98,cy+r*.2)])&m; p.c[f]=p.c[f]*.62   # frayed rim
        for d in(-.62,-.5): p.line([(cx+r*d,cy+r*.8),(cx+r*(d+.08),cy+r*.6)],.7,dk,m)

def head(v):
    p=new('head'); x,y=21.5,21.5
    if v['head']=='hat':
        if v.get('beard'): p.put(p.poly([(x-3,y+12),(x+3,y+12),(x+1.4,y+19.6),(x-1.2,y+19.6)],.8),v['beard'],ow=1.2,depth=2)
        hat(p,x,y-.6,15.8,v['hat'],v.get('mended'))
        if v.get('foliage'): sprigs(p,[(x+math.sin(math.radians(a))*q,y-.6-math.cos(math.radians(a))*q,a+b) for a,q,b in((-150,9,10),(-95,10,0),(-42,10,-8),(15,10,8),(70,10,5),(125,9,-10),(-20,3,30),(150,3,-20),(-110,3,0))],4,8)
        return p.out()
    if v['head']=='boonie':
        boonie(p,x,y,v['hat'])
        if v.get('foliage'): sprigs(p,[(x+math.sin(math.radians(a))*q,y-math.cos(math.radians(a))*q,a+b) for a,q,b in((-150,8,0),(-80,8,0),(-25,8,-8),(40,8,6),(105,8,0),(165,8,8))],15,6.6)
        return p.out()
    if v['head'] in('steel','beret','m1','hood','ghillie','cap'): globals()[v['head']](p,x,y,v['hat']); return p.out()
    if v['head']=='pith':
        pith(p,x,y,v['hat'],v.get('net'))
        if v.get('foliage'): sprigs(p,[(x+math.sin(math.radians(a))*q,y-math.cos(math.radians(a))*q,a+b) for a,q,b in((-140,8,0),(-70,8,0),(-20,8.5,-10),(35,8,8),(100,8,0),(160,8,10))],14,6.6)
        return p.out()
    p.put(p.ell(x,y+3.2,7.5,8.2),SK,rim=.22,depth=4)
    for d in(-1,1): p.put(p.ell(x+d*8.7,y+1.8,1.7,2.6),SK,ow=1.1,depth=1.6)
    p.put(p.ell(x,y+10.2,1.7,2.3),SKL,ow=1,rim=.2,depth=1.5)
    if v['head']=='tail':                                             # parted hair, tied low, hanging down her back
        t_=p.poly([(x-3.2,y-7),(x-4,y-13),(x-2.6,y-18),(x+1.6,y-18.4),(x+4,y-13.6),(x+3.2,y-7)],1); p.put(t_,HAIR,ow=1.7,rim=.32,depth=3)
        for o in(-1.8,.2,2): p.line([(x+o,y-9),(x+o*1.2,y-15),(x+o*.4,y-19)],.7,'5d5249' if o!=.2 else '1f1b19',t_)
        dome=p.ell(x,y-.4,9.2,9.6)&~p.ell(x,y+12.4,6,5.6); p.put(dome,HAIR,rim=.3,depth=5)
        for i,o in enumerate(np.linspace(-9,9,13)): p.line([(x+o*.25,y+7),(x+o*.98,y),(x+o*.3,y-9.4)],.75,'5d5249' if i%2 else '1f1b19',dome)
        p.line([(x,y+6.6),(x,y-4)],.7,SKD,dome); p.put(p.rect(x-3.6,y-10,x+3.6,y-7.8,.8),'a8483a',ow=.9,depth=1)
    elif v['head']=='crop':                                           # cropped short, greying at the sides
        dome=p.ell(x,y-.4,9.1,9.5)&~p.ell(x,y+12.8,6,5.4); p.put(dome,HAIR,rim=.3,depth=5)
        rg=np.random.RandomState(3)
        for i,o in enumerate(np.linspace(-8.4,8.4,12)):
            for j in range(4): q=y-8.6+j*4.1+(i%2)*1.6; p.line([(x+o*(.72+.09*j),q),(x+o*(.76+.09*j)+rg.uniform(-.4,.4),q+2.4)],.8,(shade(HAIR,1.35) if (i+j)%2 else shade(HAIR,.7)) if UNIT=='ra' else GREY if abs(o)>6.6 else '5d5249' if (i+j)%2 else '1f1b19',dome)
    elif v['head']=='hair':
        dome=p.ell(x,y-.4,9.4,9.6)&~p.ell(x,y+12.6,6,5.4); p.put(dome,HAIR,rim=.3,depth=5)
        for i,o in enumerate(np.linspace(-9,9,13)):
            w=.5 if i%3 else -.4; p.line([(x+o*.62,y+7.4),(x+o*.98+w,y+2),(x+o*.7,y-9.6)],.8,'5d5249' if i%2 else '1f1b19',dome)
        p.line([(x-9.8,y+1.4),(x-6.8,y+5.4),(x,y+7),(x+6.8,y+5.4),(x+9.8,y+1.4)],2.3,'1c1b1b',dome); p.line([(x-9.8,y+1.4),(x-6.8,y+5.4),(x,y+7),(x+6.8,y+5.4),(x+9.8,y+1.4)],1.5,'c9b184' if not v.get('paint') else '55595a',dome)
        p.put(p.cap(x+3,y-9.6,1.4,x+7,y-13,1.1),'c9b184' if not v.get('paint') else '45494a',ow=1,depth=1); p.put(p.cap(x+3,y-9.6,1.3,x+1.4,y-14,1),'c9b184' if not v.get('paint') else '45494a',ow=1,depth=1)
    else:                                                             # khan ran wound round the head, ends behind
        p.put(p.poly([(x-1,y-8),(x-6,y-15.5),(x-1.6,y-17),(x+1.6,y-9)],.8),CHECK[0],ow=1.4,depth=2); p.put(p.poly([(x+1,y-8),(x+4,y-16.6),(x+8.4,y-14.4),(x+4,y-7.4)],.8),CHECK[0],ow=1.4,depth=2)
        dome=p.ell(x,y-.2,10.2,10.4)&~p.ell(x,y+13.4,6.2,5.4); cloth(p,dome,CHECK,ang=35,sp=4.3,ox=x,oy=y,depth=5,rim=.3)
        for q in(((x-9.6,y+3),(x-2,y+5.6),(x+8.6,y-3.6)),((x-10,y-1.6),(x-1,y+1),(x+6.6,y-8)),((x-8,y-6),(x-2,y-4.4),(x+2.6,y-10))): p.line(q,1,shade(CHECK[0],.55),dome)
        for q in(((x-3,y-9),(x-4.6,y-15)),((x+3,y-9),(x+6,y-14.6))): p.line(q,.8,'5c5c5c')
    return p.out()

# ---- torsos ----
def scarf(p,cx,cy):
    m=p.ell(cx,cy,9.4,8.6); cloth(p,m,CHECK,ang=30,sp=4,ox=cx,oy=cy,ow=1.4,depth=3,rim=.34)
    p.line([(cx-8,cy-3),(cx,cy-6.4),(cx+8,cy-2)],.9,shade(CHECK[0],.55),m)
def patch(p,x,y,w,h,col,clip):
    m=p.rect(x-w/2,y-h/2,x+w/2,y+h/2,.4); p.put(m,col,ow=.7,oc='5a5648',rim=.12,depth=2,clip=clip)
def leaves(p,m,cx,cy,r0,r1,a0,a1,n,col,seed):
    rg=np.random.RandomState(seed)
    for i in range(n):
        t=math.radians(a0+(a1-a0)*(i+rg.rand())/n); q=r0+rg.rand()*(r1-r0)*.4; e=q+(r1-r0)*(.45+.4*rg.rand())
        p.line([(cx+math.sin(t)*q,cy-math.cos(t)*q),(cx+math.sin(t+.05)*e,cy-math.cos(t+.05)*e)],.85,shade(col,(.62,.78,1.2,1.34)[i%4]),m)
def cape(p,cx,cy,rx,ry,col,seed=3,top=None):
    """layered palm thatch with a ragged hem"""
    rg=np.random.RandomState(seed)
    for lay,(q,c) in enumerate(((1,shade(col,.86)),(.76,col),(.5,shade(col,1.1)))):
        n=44; pts=[]
        for i in range(n):
            t=2*math.pi*i/n; j=(1 if i%2 else .87)+rg.uniform(-.045,.045); up=-math.cos(t)
            yy=cy+up*ry*q*j
            if top is not None and up<0: yy=cy+up*(cy-top)*q*j
            pts.append((cx+math.sin(t)*rx*q*j,yy))
        m=p.poly(pts); p.put(m,c,ow=(1.9,1.1,1)[lay],oc=OUT if lay==0 else shade(col,.42),rim=.26,depth=4)
        for i in range(60):
            t=2*math.pi*(i+rg.rand())/60; a,b=q*(.45+.2*rg.rand()),q*(.8+.18*rg.rand()); u,w=math.sin(t),-math.cos(t); h=(cy-top if top is not None and w<0 else ry)
            p.line([(cx+u*rx*a,cy+w*h*a),(cx+u*rx*b,cy+w*h*b)],.8,shade(col,(.6,.76,1.22,1.36)[i%4]),m)
def neck(p,cx,cy): p.put(p.ell(cx,cy,6.4,6.6),SK,ow=1.2,depth=4,rim=.25)
def redcross(p,x,y,k):
    p.put(p.rect(x-k,y-k,x+k,y+k,.4),'e6e0d0',ow=.6,oc='5a5648',rim=0,depth=1); p.put(p.rect(x-k*.28,y-k*.78,x+k*.28,y+k*.78,.1)|p.rect(x-k*.78,y-k*.28,x+k*.78,y+k*.28,.1),'b8382c',ow=0,rim=0)
def gear_back(p,cx,f,v,top=None):
    if v.get('band'):
        bandolier(p,(cx-14.6,f(30)),(cx+13,f(14.6)),v['band'],6,2.7)
        if v.get('cross'): bandolier(p,(cx+14.6,f(30)),(cx-13,f(14.6)),v['band'],6,2.7)
    if v.get('rig'): rig_back(p,cx,f,v['rig'])
    if v.get('web'): rig_back(p,cx,f,v.get('wcol','6f7650'))
    if v.get('pack'):
        for d in(-1,1): p.line([(cx+d*9.4,f(32)),(cx+d*9,f(20))],2.8,OUT); p.line([(cx+d*9.4,f(32)),(cx+d*9,f(20))],1.6,shade(v['pack'],.8))
        y0=f(5.6 if top is None else -8 if v.get('foliage') or v.get('packroll') else -6)
        y0=f(5.6 if top is None else -8 if v.get('foliage') or v.get('packroll') else -6); pack(p,cx,y0,f(21),v['pack'],v)
        if v.get('scroll'): scroll(p,cx,y0+4.4,0,1.25)
        if v.get('foliage'): sprigs(p,[(cx-7,y0+5,-50),(cx,y0+6,-8),(cx+7,y0+5,48),(cx-6,f(16),-80),(cx+6.4,f(16),80)],6,6.4)
    if v.get('roll'):                                                 # rice in a cloth tube, slung across
        t=p.cap(cx-17.5,f(27.5),2.9,cx+15,f(13 if top is None else 9),2.9); p.put(t,'b7a67c',ow=1.3,depth=2.4,rim=.36)
        for i in range(1,6): a=i/6; X,Y=cx-17.5+32.5*a,f(27.5)+(f(13 if top is None else 9)-f(27.5))*a; p.line([(X-1.5,Y-3.2),(X+1.5,Y+3.2)],.9,'6d5f40',t)
    if v.get('links'):
        links(p,(cx-14.6,f(30)),(cx+13,f(14.6))); links(p,(cx+14.6,f(30)),(cx-13,f(14.6)))
        if v.get('pack'): pack(p,cx,y0,f(21),v['pack'],v)
    if v.get('forty'): rig_back(p,cx,f,'5f6847') if not v.get('pack') else None
    if v.get('ruck'):                                                 # two-quart canteens on the sides of the rucksack
        for d in(-1,1): c_=p.rect(cx+d*12.4-2.7,f(9.5 if top is None else 1),cx+d*12.4+2.7,f(18.5 if top is None else 11),2); p.put(c_,'58613f',ow=1.4,depth=2.4); p.put(p.rect(cx+d*12.4-1.1,f(8.6 if top is None else .1),cx+d*12.4+1.1,f(10.2 if top is None else 1.8),.4),'2f3128',ow=.7,depth=1)
        p.put(p.rect(cx-3.2,y0+2,cx+3.2,y0+4.4,.4),'4a5238',ow=.7,depth=1)
    if v.get('sam'): p.line([(cx-13,f(30)),(cx+11,f(13))],2.9,OUT); p.line([(cx-13,f(30)),(cx+11,f(13))],1.7,'7a4f2c')
    if v.get('binos'): binos(p,cx-10.4,f(16.4 if top is None else 14))
    if v.get('radio'): radio(p,cx,f(5 if top is None else -4),f(21))
    if v.get('bag'):
        p.line([(cx-13,f(30)),(cx+13,f(15))],1.9,'4a4430'); p.line([(cx-13,f(30)),(cx+13,f(15))],1.1,'9a9062')
        b=p.rect(cx+5.6,f(9.4),cx+17,f(18.4),1.6); p.put(b,v.get('bagcol','8f8759' if UNIT not in('cl','ra') else '6a7349'),ow=1.5,depth=3); p.line([(cx+5.6,f(13.2)),(cx+17,f(13.2))],.9,'5a5434',b); p.dot(cx+11.3,f(14.6),.8,'6a5a34')
        if v.get('medic'): redcross(p,cx+11.3,f(14.2),2.7)
def upper(p,cx,hy,v,low=None):
    f=lambda y:y+hy-34; t=v['top']; sk=t in('bare','vest'); col=SK if sk else v['shirt']
    for d in(-1,1): p.put(p.ell(cx+d*15,f(25),5.8,9.2),col,depth=4,rim=.3)
    body=p.ell(cx,f(23.8),16.4,11.8); p.put(body,col,depth=7,rim=.3)
    if sk:
        for d in(-1,1):
            p.line([(cx+d*3.4,f(14.6)),(cx+d*8.4,f(16.6)),(cx+d*10,f(21.6))],.9,SKD,body); p.line([(cx+d*12.4,f(17)),(cx+d*13.4,f(24)),(cx+d*12,f(31))],.8,SKD,body); p.put(p.ell(cx+d*8,f(20.4),2.5,1.7,d*30),SKL,ow=0,rim=0,clip=body)
        p.line([(cx,f(12.8)),(cx,f(21))],.9,SKD,body)
    if t=='vest':
        m=p.poly([(cx-9.6,f(11.6)),(cx+9.6,f(11.6)),(cx+10.4,f(20)),(cx+9.4,f(33)),(cx+4.8,f(33)),(cx+6,f(23)),(cx-6,f(23)),(cx-4.8,f(33)),(cx-9.4,f(33)),(cx-10.4,f(20))],1.2)&body
        p.put(m,v['shirt'],ow=1.1,depth=3); p.line([(cx-3,f(13)),(cx-4,f(21))],.8,shade(v['shirt'],.7),m); p.line([(cx+5,f(12.6)),(cx+5.6,f(20))],.8,shade(v['shirt'],.7),m)
    if t=='shirt':
        dk=shade(col,.64); lt=shade(col,1.18)
        p.line([(cx-12.6,f(16)),(cx-10.4,f(24)),(cx-12,f(31))],.9,dk,body); p.line([(cx+12.6,f(16)),(cx+10.4,f(24)),(cx+12,f(31))],.9,dk,body)
        for a,b in((3,5),(-4,-7),(8,9)): p.line([(cx+a,f(12.6)),(cx+b,f(20.4))],.8,dk,body)
        p.line([(cx-7.4,f(14.6)),(cx-1.6,f(13.2))],.9,lt,body)
        if v.get('patch') : patch(p,cx-9.4,f(20),5.4,5,v['patch'],body)
    gear_back(p,cx,f,v,low)
    if v.get('cape'): cape(p,cx,f(24),21.4,12.6,v['cape'],top=None if low is None else low)
    if v.get('silk'):
        t0=f(11.6) if low is None else low
        m=p.poly([(cx-9,f(35)),(cx-18.6,f(32)),(cx-21,f(24)),(cx-17,f(15.6)),(cx-(9 if low is None else 14),t0+1),(cx-3,t0-.8),(cx+4,t0+1.2),(cx+(11 if low is None else 15),t0),(cx+17.6,f(15.6)),(cx+21,f(24)),(cx+18.6,f(32)),(cx+9,f(35))],2)
        silk(p,m,v.get('silkcol',SILK),11,cx,f(24),[[(cx+d*7,f(31)),(cx+d*11,f(22)),(cx+d*8.6,t0+3)] for d in(-1,1)]+[[(cx+d*13,f(31)),(cx+d*17,f(24))] for d in(-1,1)]+[[(cx+1.4,f(22)),(cx-.6,t0+3)]])
    if v.get('coil'): coil(p,cx-1,f(15.4 if low is None else 11),8.4)
    if v.get('cape') and v.get('foliage'): sprigs(p,[(cx-14,f(25),-80),(cx-9,f(17),-40),(cx+1,f(16),6),(cx+10,f(17),44),(cx+14,f(25),82)]+([] if low is None else [(cx-6,f(5),-20),(cx+7,f(4),24)]),21,6.6)
    if v.get('ring'): leafring(p,cx,f(18.4 if low is None else 10.4),(13 if low is None else 16),8,6.4 if low is None else 8)
    if v.get('slung'):
        hat(p,cx,f(17 if low is None else 11.5),13.4,v['hat']); 
        for d in(-1,1): p.line([(cx+d*4,f(24)),(cx+d*6.6,f(32))],.9,'5b4326')
    if v.get('scarf'): scarf(p,cx,f(29.4))
    elif t=='shirt' and not v.get('cape') and not v.get('silk'): p.put(p.ell(cx,f(28.8),8.4,7.6),shade(col,.9),ow=1.1,depth=2.4)
    neck(p,cx,f(30))
def lower(p,cx,top,to,w,v):
    p.put(p.rect(cx-w*.92,top,cx+w*.92,top+9.4,1.6),v['pants'],ow=2,depth=3,rim=.34)
    p.line([(cx,top),(cx,top+7)],.9,shade(v['pants'],.6))
    y=top+8.2; m=p.poly([(cx-w*.84,y),(cx+w*.84,y),(cx+w,to+2),(cx-w,to+2)],1.2); sk=v['top']=='bare'
    p.put(m,SK if sk else v['shirt'],depth=6,rim=.32)
    if sk:
        p.line([(cx,y+1),(cx,to+2)],1.1,SKD,m)
        for d in(-1,1):
            for k in(.3,.5,.7,.88): p.line([(cx+d*w*.95,y+(to-y)*k),(cx+d*w*.52,y+(to-y)*k+1.8)],.7,SKD,m)     # lean: the ribs show
    else:
        for o in(-.62,-.2,.25,.66): p.line([(cx+w*o,y+1),(cx+w*o*.85,to)],.9,shade(v['shirt'],.64),m)
        if v['top']=='shirt': p.line([(cx-w*.84,y+.6),(cx+w*.84,y+.6)],1,shade(v['shirt'],1.2),m)
        if v.get('patch'): patch(p,cx+w*.42,y+(to-y)*.42,6,5.4,v['patch'],m)
    if v['belt']=='rope':
        b=p.rect(cx-w*.88,y-1.4,cx+w*.88,y+.9,.8); p.put(b,'a58a56',ow=1.1,depth=1.4)
        for i in range(-6,7): p.line([(cx+i*w*.14-.7,y-1.4),(cx+i*w*.14+.7,y+.9)],.6,'5f4b2a',b)
    else:
        b=p.rect(cx-w*.9,y-1.8,cx+w*.9,y+1.8,1); p.put(b,BELT,ow=1.2,depth=2)
        if v.get('web'): p.put(p.rect(cx-w*.9,y-3.6,cx-w*.36,y+5,2),'66704a',ow=1.2,depth=2.4); p.put(p.rect(cx-w*.74,y-4.4,cx-w*.52,y-2.6,.4),'2f3128',ow=.7,depth=1)
        if v.get('holster'): p.put(p.rect(cx-w*1.02,y-2,cx-w*.6,y+7,1.2),'7a4f2c',ow=1.2,depth=2); p.line([(cx-w*1,y+1.4),(cx-w*.62,y+1.4)],.8,'4a2f1a')
        for d in((.5,) if v.get('web') else (-.62,.5)): p.put(p.rect(cx+w*d-2.8,y-2.6,cx+w*d+2.8,y+3.6,1),POUCH,ow=1.1,depth=2); p.line([(cx+w*d-2.6,y+.4),(cx+w*d+2.6,y+.4)],.8,'55502f')
def torso(v): p=new('torso'); upper(p,25.5,34,v); return p.out()
def crouch(v): p=new('torsoCrouch'); lower(p,27.5,3,37,13,v); upper(p,27.5,54,v,8); return p.out()
def proneT(v): p=new('torsoProne'); lower(p,25.5,3,31,12.6,v); upper(p,25.5,48,v,8); return p.out()

# ---- limbs: thin, sunburnt, mostly bare ----
def upperArm(n,d,v):
    p=new(n); x=12.5; arm=p.cap(x,12,5,x,33,4); p.put(arm,SK,ow=2,rim=.25); p.line([(x-d*2,17),(x-d*.8,22),(x-d*1.8,27)],.7,SKD,arm)
    if v['sleeve']!='none':
        e=26 if v['sleeve']=='short' else 40; sl=p.cap(x,12,6.1,x,e if e<30 else 34,6.2 if e<30 else 5.4)&(p.yy<e); p.put(sl,v['shirt'],ow=2,rim=.34)
        dk=shade(v['shirt'],.62); p.line([(x-2.6,13),(x-3.4,e-2)],.8,dk,sl); p.line([(x+2,14),(x+2.8,e-2)],.8,dk,sl)
        if e<30: p.line([(x-6.4,e-1.6),(x+6.4,e-1.6)],1.1,shade(v['shirt'],1.2),sl)
        if v.get('patch') and d>0: patch(p,x+1,18.4,5,4.6,v['patch'],sl)
    if v.get('cape'):
        m=p.poly([(x-7.6,9),(x+7.6,9),(x+7.8,21),(x+5.6,19.6),(x+4,23.4),(x+1.6,20.6),(x-.6,24),(x-3,20.6),(x-5,23),(x-7.8,20)]); p.put(m,v['cape'],ow=1.7,rim=.3,depth=3)
        for i in range(7): p.line([(x-6+i*2,10),(x-6.4+i*2.1,20+i%2*2)],.8,shade(v['cape'],(.62,1.25,.8)[i%3]),m)
    return p.out()
def forearm(n,d,v):
    p=new(n); x=11.5; arm=p.cap(x,11,4.2,x,36,3.2); p.put(arm,SK,ow=2,rim=.25); p.line([(x+d*1.2,16),(x+d*.7,26)],.6,SKD,arm)
    if v['sleeve']=='long':
        sl=p.cap(x,11,5.2,x,34,4.4)&(p.yy<34.6); p.put(sl,v['shirt'],ow=2,rim=.34); p.line([(x-1.4,14),(x-2,30)],.8,shade(v['shirt'],.62),sl); p.line([(x-4.6,32.6),(x+4.6,32.6)],1,shade(v['shirt'],1.22),sl)
    if v['sleeve']=='rolled':
        sl=p.cap(x,11,5.2,x,20,5.2)&(p.yy<21.4); p.put(sl,v['shirt'],ow=2,rim=.34); p.put(p.rect(x-5.6,17.6,x+5.6,21.6,1.2),shade(v['shirt'],1.12),ow=1.2,depth=2)
    return p.out()
def thigh(n,d,v):
    b=BOX[n]; ky=b[7]; p=new(n); x=16.5; c=v['pants']
    p.put(p.cap(x,16,6.8,x,ky,5.6),SK,ow=2,rim=.25)
    if v['legs']=='shorts':
        m=p.cap(x,16,8.4,x,ky-7,8.8)&(p.yy<ky-5); p.put(m,c,ow=2,rim=.34,depth=5); p.line([(x-9,ky-6.8),(x+9,ky-6.8)],1.1,shade(c,1.22),m)
    else: m=p.cap(x,16,8.2,x,ky,7.2); p.put(m,c,ow=2,rim=.34,depth=5)
    for a,e in((-3.6,-5),(1,1.8),(4.6,4)): p.line([(x+a,ky-15),(x+e,ky-7)],.9,shade(c,.6),m)
    if v.get('patch') and d<0: patch(p,x+1.4,ky-13,6.4,6,v['patch'],m)
    return p.out()
def shin(n,d,v):
    b=BOX[n]; ay=b[7]; p=new(n); x=14.5
    m=p.cap(x,6,5.4,x,ay+1,3.5)&(p.yy<ay+4); p.put(m,SK,ow=1.9,rim=.26); p.put(p.ell(x,8,3.4,2.8),SKL,ow=0,rim=.12); p.line([(x+1.4,13),(x+.8,ay-2)],.7,SKD,m)
    if v['legs']=='long':
        q=p.cap(x,4,7,x,ay-1,6.2)&(p.yy<ay+.4); p.put(q,v['pants'],ow=1.9,rim=.34); p.line([(x-2.6,8),(x-1.8,ay-3)],.8,shade(v['pants'],.6),q); p.line([(x+3.2,11),(x+2.4,ay-3)],.8,shade(v['pants'],.6),q); p.line([(x-6.4,ay-1.4),(x+6.4,ay-1.4)],1,shade(v['pants'],1.22),q)
    if v['legs']=='rolled':
        q=p.cap(x,4,7,x,14,6.8)&(p.yy<14.6); p.put(q,v['pants'],ow=1.9,rim=.34); p.put(p.rect(x-7.2,11,x+7.2,15.2,1.3),shade(v['pants'],1.14),ow=1.2,depth=2)
    elif v['legs']=='shorts' and v['feet']=='bare' : # paddy mud drying on the shins
        md=m&(p.yy>ay-4.5+np.sin(p.xx*1.7)*1.1); p.c[md]=p.c[md]*np.array([.74,.68,.62])
    a=np.array(p.out()); f=np.clip(np.arange(a.shape[0])/5,0,1); a[...,3]=(a[...,3]*f[:,None]).astype('uint8'); return Image.fromarray(a)
def boot(n,v):
    t=np.array(crop(n).resize([int(q*S) for q in BOX[n][2:4]],Image.BICUBIC)).astype(float); p=new(n); ins=edt(t[...,3]>110)>1.9*S; sd=v['feet']=='sandal'
    p.put(ins,SK,ow=1.9,rim=.3,depth=3)
    ys,xs=np.where(ins); pts=np.c_[xs,ys]/S; c=pts.mean(0); w=np.linalg.svd(pts[::97]-c,full_matrices=False)[2][0]
    if n=='bootSide' and w[0]>0: w=-w
    if n=='bootDown' and w[1]<0: w=-w
    q=np.array([-w[1],w[0]]); L=(pts-c)@w; lo,hi=L.min(),L.max(); u=(p.xx-c[0])*w[0]+(p.yy-c[1])*w[1]; z=(p.xx-c[0])*q[0]+(p.yy-c[1])*q[1]; T=(u-lo)/(hi-lo)
    if v['feet']=='boots':                                            # green canvas, black rubber toe and sole
        p.put(ins,v.get('bootcol','636b48'),ow=1.9,rim=.34,depth=3); q_=ins&((T>.78)|(edt(ins)<.8*S)); p.c[q_]=p.c[q_]*.5
        for k in(.3,.44,.58): l_=ins&(np.abs(T-k)<.028)&(np.abs(z)<2); p.c[l_]=hx('c9c3a2')
    elif sd:                                                            # Ho Chi Minh sandals: tyre-rubber soles and straps
        s_=ins&((edt(ins)<1.1*S)|(np.abs(T-.7)<.055)|(np.abs(T-.3)<.055)); p.c[s_]=hx('2c2b2b')
    else:
        toe=ins&(T>.8)&(np.abs((z/1.5)%1-.5)<.16); p.c[toe]=hx(SKD); md=ins&(T>.62)&(T<=.8); p.c[md]=p.c[md]*.9
    return p.out()

# ---- fallen, front view ----
def dead(v):
    p=new('dead'); X=45.8; t=v['top']; pc=v['pants']
    if v.get('cape'):
        rg=np.random.RandomState(5); pts=[(34,29),(28,38)]
        n=22
        for i in range(n+1): a=i/n; pts.append((22+48*a,68+math.sin(a*math.pi)*9+(4.5 if i%2 else 0)+rg.uniform(-1,1)))
        pts+=[(64,38),(58,29)]; m=p.poly(pts); p.put(m,shade(v['cape'],.86),ow=2,rim=.28,depth=5)
        for i in range(40): a=(i+rg.rand())/40; y0=rg.uniform(34,60); p.line([(X+(a-.5)*30,y0),(X+(a-.5)*46,y0+rg.uniform(8,16))],.85,shade(v['cape'],(.6,.76,1.2,1.34)[i%4]),m)
    if v.get('silk'):
        m=p.poly([(34,28),(27,38),(23.6,56),(22.4,74),(30,81),(38,77),(46,82),(54,77),(62,81.6),(69.4,74),(68,56),(64.6,38),(58,28)],2.4); silk(p,m,v.get('silkcol',SILK),5,X,50,[[(30,42),(27,74)],[(61.6,42),(65,74)],[(34,60),(33,78)],[(58,60),(59,78)]])
    if v.get('ring'): leafring(p,X,49,27.5,8,10)
    if v.get('radio'):
        p.put(p.rect(31.4,29.4,60.4,55,2),'565c44',ow=1.9,rim=.3,depth=4)
        im=Image.new('1',(p.w*S,p.h*S)); from PIL import ImageDraw as D_
        for w_,c_ in((2,'232526'),(.8,'8a8d80')): im=Image.new('1',(p.w*S,p.h*S)); D_.Draw(im).line([(u*S,w*S) for u,w in((59,32),(66,18),(75,8),(86,4))],fill=1,width=int(w_*S),joint='curve'); q=np.array(im); p.c[q]=hx(c_); p.a[q]=1
    if v.get('pack'):
        b=p.rect(30.4,29.4,61.4,56,4); p.put(b,v['pack'],ow=1.9,rim=.3,depth=4)
        if v.get('foliage'): sprigs(p,[(31.6,34,-60),(30.6,45,-95),(60.4,35,60),(61.6,46,95),(33,54,-130),(59.6,54,130)],9,7)
    if v.get('slung'): hat(p,X+15,36,15,v['hat'],ry=13.4)
    def leg(hip,knee,ank,toe):
        p.put(p.cap(*hip,5.8,*knee,4.8)|p.cap(*knee,4.8,*ank,3.1),SK,ow=2,rim=.25,depth=4)
        p.put(p.ell(knee[0],knee[1],2.9,2.5),SKL,ow=0,rim=.1)
        ft=p.cap(*ank,3.1,*toe,3.2); p.put(ft,SK,ow=2,rim=.28,depth=3)
        dx,dy=toe[0]-ank[0],toe[1]-ank[1]; n=math.hypot(dx,dy); dx/=n; dy/=n
        if v['feet']=='boots':
            ft=p.cap(*ank,4,*toe,3.7); p.put(ft,v.get('bootcol','636b48'),ow=2,rim=.34,depth=3); u_=((p.xx-ank[0])*dx+(p.yy-ank[1])*dy)/n; e=ft&((u_>.88)|(edt(ft)<.8*S)); p.c[e]=p.c[e]*.5
            for k in(.2,.44,.68): x,y=ank[0]+(toe[0]-ank[0])*k,ank[1]+(toe[1]-ank[1])*k; p.line([(x-dy*1.7,y+dx*1.7),(x+dy*1.7,y-dx*1.7)],.8,'c9c3a2',ft)
        elif v['feet']=='sandal':
            e=ft&(edt(ft)<1*S); p.c[e]=hx('2c2b2b')
            for k in(.2,.78): x,y=ank[0]+(toe[0]-ank[0])*k,ank[1]+(toe[1]-ank[1])*k; p.line([(x-dy*5,y+dx*5),(x+dy*5,y-dx*5)],1.4,'2c2b2b',ft)
        else:
            for o in(-1.7,0,1.7): x,y=toe[0]-dy*o,toe[1]+dx*o; p.line([(x+dx*.8,y+dy*.8),(x+dx*4,y+dy*4)],.7,SKD,ft)
        if v['legs']=='shorts':
            k=.62; e=(hip[0]+(knee[0]-hip[0])*k,hip[1]+(knee[1]-hip[1])*k); m=p.cap(*hip,8,*e,7.6); a,b=knee[0]-hip[0],knee[1]-hip[1]; l=math.hypot(a,b); m&=((p.xx-hip[0])*a+(p.yy-hip[1])*b)/l<l*k+2.4
            p.put(m,pc,ow=2,rim=.34,depth=5); a/=l; b/=l; h=(hip[0]+a*(l*k+1),hip[1]+b*(l*k+1)); p.line([(h[0]-b*9,h[1]+a*9),(h[0]+b*9,h[1]-a*9)],1.1,shade(pc,1.22),m)
        else:
            k=.42 if v['legs']=='rolled' else .84; e=(knee[0]+(ank[0]-knee[0])*k,knee[1]+(ank[1]-knee[1])*k); m=p.cap(*hip,7.8,*knee,6.4)|p.cap(*knee,6.4,*e,5.8); p.put(m,pc,ow=2,rim=.34,depth=5)
            a,b=e[0]-knee[0],e[1]-knee[1]; l=math.hypot(a,b); a/=l; b/=l; c1=(e[0]+a*3,e[1]+b*3); cf=p.cap(c1[0]-b*4.6,c1[1]+a*4.6,1.9,c1[0]+b*4.6,c1[1]-a*4.6,1.9); p.put(cf,shade(pc,1.14),ow=1.3,depth=2)
            p.line([(knee[0]-3.4,knee[1]-2),(knee[0]+3,knee[1]-.4)],.9,shade(pc,.6),m)
        p.line([(hip[0]+1,hip[1]+3),(hip[0]+(knee[0]-hip[0])*.5+1.6,hip[1]+(knee[1]-hip[1])*.5)],.9,shade(pc,.6),m)
    leg((39.5,70),(38,89),(34.5,103.5),(28,109)); leg((53,70),(62.5,87),(57.5,102.5),(64.6,109.5))
    p.put(p.poly([(35,57),(56.8,57),(60,71),(47,76),(46,73),(45,76),(32,71)],1.5),pc,depth=5,rim=.32); p.line([(X,63),(X,73)],.9,shade(pc,.58))
    for S1,E1,H1,d in(((33.4,34),(22.5,40.5),(14.5,45.5),-1),((58.6,35),(70,37.6),(79,38),1)):
        p.put(p.cap(*S1,5.2,*E1,4.1)|p.cap(*E1,4.1,*H1,2.9),SK,ow=2,rim=.25)
        sl=v['sleeve']
        if sl!='none':
            m=p.cap(*S1,6,S1[0]+(E1[0]-S1[0])*.68,S1[1]+(E1[1]-S1[1])*.68,5.8) if sl=='short' else p.cap(*S1,6,*E1,5.2)|p.cap(*E1,5.2,E1[0]+(H1[0]-E1[0])*.3,E1[1]+(H1[1]-E1[1])*.3,4.8)
            p.put(m,v['shirt'],ow=2,rim=.34); p.line([(S1[0]+d*2,S1[1]-2),(E1[0]-d*3,E1[1]-1.6)],.8,shade(v['shirt'],.62),m)
            if sl=='long':
                m=p.cap(*E1,5.2,E1[0]+(H1[0]-E1[0])*.72,E1[1]+(H1[1]-E1[1])*.72,4.5); p.put(m|p.cap(*S1,6,*E1,5.2),v['shirt'],ow=2,rim=.34); p.line([(S1[0]+d*2,S1[1]-2),(E1[0]-d*3,E1[1]-1.6)],.8,shade(v['shirt'],.62)); p.line([(E1[0],E1[1]-3),(E1[0]+d*2.4,E1[1]+1)],.8,shade(v['shirt'],.6))
            if sl=='rolled': x,y=E1[0]+(H1[0]-E1[0])*.42,E1[1]+(H1[1]-E1[1])*.42; p.put(p.ell(x,y,2.1,5.2,math.degrees(math.atan2(H1[1]-E1[1],H1[0]-E1[0]))),shade(v['shirt'],1.12),ow=1.2,depth=2)
    tr=p.poly([(35.4,29.2),(56.2,29.2),(59,36),(56.6,48),(56.2,60),(35.4,60),(35,48),(32.6,36)],2.4)
    if t in('bare','vest'):
        p.put(tr,SK,ow=2,rim=.3,depth=6)
        for d in(-1,1):
            p.line([(X+d*1,40.8),(X+d*6,41.6),(X+d*10,38.6)],.9,SKD,tr); p.put(p.ell(X+d*6.2,38.6,.8,.7),'94583a',ow=0,rim=0)
            for y in(44.6,47.6,50.6): p.line([(X+d*3.4,y),(X+d*10,y+1.6)],.75,SKD,tr)        # ribs
            p.line([(X+d*2,31.4),(X+d*9,30.8)],.9,SKD,tr)
        p.line([(X,34),(X,55)],.8,SKD,tr); p.put(p.ell(X,55.4,.8,1),'94583a',ow=0,rim=0)
    if t=='vest':
        m=p.poly([(37.6,28.6),(41.6,28.6),(43,36),(48.6,36),(50,28.6),(54,28.6),(55.6,40),(57.4,42),(57,61),(34.6,61),(34.2,42),(36,40)],1); p.put(m,v['shirt'],ow=1.6,rim=.26,depth=6)
        for a,b in(((39.6,44),(38.6,59)),((51.6,43),(53,59)),((45,48),(44.4,59))): p.line([a,b],.8,shade(v['shirt'],.7),m)
        patch(p,50.6,53,6,5.6,v['patch'],m); h=p.poly([(38,47),(41,46),(41.4,49.4),(38.8,50.4)],.4); p.put(h,SK,ow=.8,oc='6d644e',depth=2)
    if t=='shirt':
        m=p.poly([(35,28.6),(56.6,28.6),(58.6,38),(57,56),(59,66.6),(50.6,68),(46.4,65.6),(41,68),(32.8,66.4),(34.8,56),(33,38)],1.6); p.put(m,v['shirt'],ow=2,rim=.32,depth=7); dk=shade(v['shirt'],.6)
        p.line([(X,34),(46.2,65)],1,dk,m)
        for y in(40,46,52): p.dot(X+1.9,y,.75,'d8cfb0')
        for a,b in(((38.4,38),(37,63)),((53,37),(54.6,63)),((41.6,50),(41,64)),((50.4,52),(51,64))): p.line([a,b],.85,dk,m)
        p.line([(33,65),(41,66.6),(46.4,64.2),(50.6,66.6),(59,65.2)],1,shade(v['shirt'],1.2),m)
        p.put(p.poly([(40.6,26.8),(51,26.8),(45.8,36.6)],.6),SK,ow=1.1,depth=3)
        for d in(-1,1): p.put(p.poly([(X+d*5.6,26.6),(X+d*8,29.4),(X+d*3.4,34.6),(X+d*1.4,34)],.5),shade(v['shirt'],1.08),ow=1,depth=2)
        if v.get('patch'): patch(p,51.8,57,6.6,6,v['patch'],m)
    if v['belt']=='rope':
        if t!='shirt':
            b=p.rect(34.6,58.4,57,61.2,.9); p.put(b,'a58a56',ow=1.2,depth=1.5)
            for i in range(10): p.line([(35.6+i*2.3,58.4),(36.8+i*2.3,61.2)],.6,'5f4b2a',b)
            p.put(p.cap(47,61,1.1,49,67,1),'a58a56',ow=1,depth=1); p.put(p.cap(46,61,1.1,44.6,66,1),'a58a56',ow=1,depth=1); p.put(p.ell(46.4,60,2,1.8),'a58a56',ow=1,depth=1.4)
        else:
            b=p.rect(34.2,54.4,57.4,57,.9); p.put(b,'a58a56',ow=1.1,depth=1.5)
            for i in range(10): p.line([(35.2+i*2.3,54.4),(36.4+i*2.3,57)],.6,'5f4b2a',b)
            p.put(p.cap(47,57,1.1,48.6,62,1),'a58a56',ow=1,depth=1); p.put(p.ell(46.6,55.8,1.9,1.7),'a58a56',ow=1,depth=1.4)
    else:
        b=p.rect(33.8,54.2,57.8,58,1); p.put(b,BELT,ow=1.4,depth=2.2)
        for x in(36.4,41.2,51.4): p.put(p.rect(x-2.2,54,x+2.2,61.4,.9),POUCH,ow=1.1,depth=2); p.line([(x-2,57.2),(x+2,57.2)],.8,'55502f')
        p.put(p.rect(44.6,53.9,48.4,58.3,.6),'9da1a0',ow=1,depth=1.4)
        g=p.ell(56,60.4,2.5,3.2); p.put(g,'5f6a48',ow=1.1,depth=2); p.line([(53.8,60.4),(58.2,60.4)],.6,'3b4430',g); p.put(p.rect(55,55.8,57,57.8,.4),'9da1a0',ow=.8,depth=1)   # a grenade on the belt
    if v.get('bag'):
        p.line([(37.4,30),(57.6,60)],2.4,'4a4430'); p.line([(37.4,30),(57.6,60)],1.4,'9a9062'); q=p.rect(56,59.4,67,70,1.6); p.put(q,v.get('bagcol','8f8759' if UNIT not in('cl','ra') else '6a7349'),ow=1.6,depth=3); p.line([(56,64),(67,64)],.9,'5a5434',q); p.dot(61.5,65.4,.8,'6a5a34')
        if v.get('medic'): redcross(p,61.5,65.2,3.3)
    if v.get('roll'):
        q=p.cap(56.4,31.6,3,36,58.6,3); p.put(q,'b7a67c',ow=1.5,depth=2.4,rim=.36)
        for i in range(1,7): a=i/7; x,y=56.4-20.4*a,31.6+27*a; p.line([(x-2.6,y-2),(x+2.6,y+2)],.9,'6d5f40',q)
    if v.get('cape'):
        for d in(-1,1):
            rg=np.random.RandomState(8+d); pts=[(X+d*2.6,27.4),(X+d*13,27.4),(X+d*18.4,33)]
            for i in range(9): a=i/8; pts.append((X+d*(19-13*a),42+9*a+(3 if i%2 else 0)))
            pts.append((X+d*4.6,38)); m=p.poly(pts); p.put(m,v['cape'],ow=1.7,rim=.28,depth=4)
            for i in range(16): a=i/15; p.line([(X+d*(4+8*a),30+rg.rand()*3),(X+d*(6+12.6*a),40+rg.rand()*8-4*a)],.85,shade(v['cape'],(.6,.78,1.22,1.36)[i%4]),m)
        p.line([(X-3.4,33),(X+3.4,33)],1.3,'5f4b2a')
    if v.get('web') or v.get('pack'):                                 # webbing or pack straps
        c=shade(v['pack'],1.04) if not v.get('web') else v.get('wcol','6f7650')
        for d in(-1,1): p.line([(X+d*6.8,28),(X+d*8.2,40),(X+d*7.6,54.6)],3.4,OUT); p.line([(X+d*6.8,28),(X+d*8.2,40),(X+d*7.6,54.6)],2.1,c); p.put(p.rect(X+d*8.2-1.5,38.6,X+d*8.2+1.5,40.4,.3),'9da1a0',ow=.6,depth=1)
    if v.get('web'):
        q=p.rect(28.8,55,36.4,65.6,2.6); p.put(q,'66704a',ow=1.6,depth=3); p.put(p.rect(31,52.8,34.2,55.4,.6),'2f3128',ow=1,depth=1); p.line([(29,59),(36.2,59)],.8,'434b30',q)    # canteen
    if v.get('rig'):                                                  # chest rig: three magazine pouches
        c=v['rig']
        for d in(-1,1): p.line([(X+d*7.4,28),(X+d*8.4,41)],3.2,OUT); p.line([(X+d*7.4,28),(X+d*8.4,41)],2,c)
        b=p.rect(33.4,39.6,58.2,43.2,.8); p.put(b,shade(c,.9),ow=1.4,depth=2)
        for o in(-8,0,8):
            q=p.rect(X+o-3.6,38.8,X+o+3.6,51.6,1.2); p.put(q,c,ow=1.4,rim=.32,depth=2.6); fl=p.poly([(X+o-3.7,38.7),(X+o+3.7,38.7),(X+o+3.3,43.6),(X+o,45),(X+o-3.3,43.6)],.4); p.put(fl,shade(c,1.1),ow=.9,depth=2); p.dot(X+o,43.2,.7,'5b4a2c')
    if v.get('band'):
        if v.get('cross'): bandolier(p,(35.8,31.4),(56,54),v['band'],6,2.8)
        bandolier(p,(56,31.4),(35.6,54),v['band'],6,2.8)
        pass
    if v.get('band') or v.get('star'):
        b=p.rect(33.8,54.2,57.8,58,1); p.put(b,BELT if not v.get('star') else '6b4a2c',ow=1.4,depth=2.2); p.put(p.rect(43.6,53.7,48.4,58.5,.6),'9da1a0' if not v.get('star') else 'd2a544',ow=1,depth=1.4); st=p.poly([(X,54.4),(46.5,55.7),(47.8,55.7),(46.8,56.5),(47.2,57.8),(X+.2,57),(44.8,57.8),(45.2,56.5),(44.2,55.7),(45.5,55.7)]); p.c[st]=hx('b5402f')
    if v.get('links'): links(p,(35.8,31.4),(56,54)); links(p,(56,31.4),(35.6,54))
    if v.get('forty'):                                                # 40mm vest: rows of gold-tipped rounds
        for d in(-1,1): p.line([(X+d*7,28),(X+d*8.4,37)],3.2,OUT); p.line([(X+d*7,28),(X+d*8.4,37)],2,'5f6847')
        for y in(36.6,45):
            for o in(-9,-3,3,9):
                p.put(p.rect(X+o-2.6,y,X+o+2.6,y+7.6,.7),'66704c',ow=1.1,depth=2); p.put(p.ell(X+o,y+.4,1.75,1.9),'c9a040' if (o+y)%2<1.2 else 'b8bcb8',ow=.8,depth=1.4)
    if v.get('coil'): coil(p,60.6,57,8)
    if v.get('sam'): p.line([(55.6,30),(37,55.4)],3.1,OUT); p.line([(55.6,30),(37,55.4)],1.9,'7a4f2c')
    if v.get('holster'):
        q=p.rect(28.6,56.4,35.4,69,1.8); p.put(q,'7a4f2c',ow=1.5,rim=.3,depth=2.6); p.put(p.poly([(28.6,56.2),(35.4,56.2),(35.2,61.4),(32,63.2),(28.8,61.4)],.5),'8c5d36',ow=1,depth=2); p.dot(32,61.4,.8,'d2a544')
    if v.get('binos'):
        for d in(-1,1): p.line([(X+d*6,28.6),(X+d*5,36),(X+d*2.6,40.6)],.9,'2b2622')
        binos(p,X,44.4,1.15)
    if v.get('sam'):
        for u,c_ in((51.4,'c9a040'),(53,'8a3327')): p.line([(u,34.6),(u,38.4)],.9,c_)          # two pens in the pocket
        p.line([(49.8,38.2),(54.8,38.2)],.8,shade(v['shirt'],.6))
    if v.get('smoke'):                                                # American smoke grenades: grey cans, coloured tops
        for u,c_ in((34.6,'7d4a93'),(56.8,'c9a02f')): p.put(p.rect(u-2,60,u+2,67,.8),'6b7156',ow=1.1,depth=1.6); p.put(p.rect(u-2,59.4,u+2,61.6,.6),c_,ow=.8,depth=1)
    if v.get('knife'): p.put(p.rect(35.4,30.6,38,39.6,.8),'4b3524',ow=1,depth=1.4); p.put(p.rect(35.6,37.4,37.8,43.6,.8),'2b2623',ow=1,depth=1); p.line([(35.6,34.4),(37.8,34.4)],.8,'8a8d80')
    for i in range(min(2,v.get('scroll',0))): scroll(p,*((52.4,34.6) if v.get('scroll')==1 else ((52,33.4),(52,36.8))[i]),6 if i==0 else -4,.95)
    if v.get('tags'):
        p.line([(X-5,29),(X-3,34.6),(X-.4,38)],.75,'c9ccca'); p.line([(X+5,29),(X+3,34.6),(X+.4,38)],.75,'c9ccca')
        for i in range(v['tags']*2): u,w=((-1.2,39.4),(1.3,40.2),(-3.8,37.4),(3.8,38))[i]; p.put(p.ell(X+u,w,1.25,1.9,(-12,14,20,-22)[i]),'c9ccca',ow=.75,depth=1)
    if v.get('tabs'):
        for d in(-1,1): p.put(p.poly([(X+d*4.4,28.8),(X+d*6.8,30),(X+d*5,33),(X+d*3,31.6)],.3),'b5402f',ow=.7,depth=1)
    if v.get('silk'):                                                 # tied at the throat, open down the front
        for d in(-1,1):
            m=p.poly([(X+d*2,27.6),(X+d*12,27.4),(X+d*16.6,33),(X+d*17,46),(X+d*11.6,43),(X+d*8.6,36.4)],1.4); silk(p,m,v.get('silkcol',SILK),20+d,X,30,[[(X+d*6,30),(X+d*13,41)]])
        p.put(p.ell(X,32.4,2.6,2.1),SILK[3],ow=1.2,depth=1.6); 
    # head
    x=X; hc=v.get('hair',HAIR); dk,lt=shade(hc,.62),shade(hc,1.5)
    p.put(p.rect(x-3.9,24,x+3.9,31.4,1.6),SK,ow=1.4)
    if v.get('scarf'):
        m=p.poly([(x-9,27.4),(x+9,27.4),(x+7.6,33),(x,36),(x-7.6,33)],1.6); cloth(p,m,CHECK,ang=20,sp=4,ox=x,oy=30,ow=1.5,depth=3); m=p.poly([(x+1,33),(x+7,33),(x+9,45),(x+3.4,46.4)],.8); cloth(p,m,CHECK,ang=10,sp=4,ox=x,oy=30,ow=1.4,depth=3)
    for d in(-1,1): p.put(p.ell(x+d*7.8,19.4,1.6,2.5),SK,ow=1.1,depth=1.6)
    if v['head']=='tail':
        t_=p.poly([(x-8.6,14),(x-9.6,24),(x-11.6,33),(x-7.4,40),(x-4.6,33),(x-6,24)],1.2); p.put(t_,hc,ow=1.6,rim=.3,depth=3); p.line([(x-8,22),(x-9,31),(x-7.6,38)],.8,lt,t_); p.line([(x-7,24),(x-7,33)],.7,dk,t_); p.put(p.rect(x-10.4,24.4,x-5.6,26.6,.6),'a8483a',ow=.9,depth=1)
    if v['head']!='scarf': p.put(p.ell(x,15.4,9.2,10.2)&(p.yy<20.4),hc,ow=1.6,rim=.34,depth=4)
    fc=p.ell(x,18.4,7.5,9.4); p.put(fc,SK,ow=1.6,rim=.24,depth=5)
    for d in(-1,1):
        p.line([(x+d*1.8,19),(x+d*3.4,19.6),(x+d*5,18.9)],.95,'3a241a',fc); p.line([(x+d*1.6,16.7),(x+d*5,16.2)],.95,dk if not v.get('beard') else 'b9b4a6',fc)
    p.line([(x,19),(x-.8,21.6),(x+.8,21.8)],.8,SKD,fc); p.put(p.ell(x,24.8,1.9,.8),'7a3a2a',ow=0,rim=.1)
    if v.get('beard'):
        p.line([(x-4.6,22.4),(x-3.4,25.6)],.7,SKD,fc); p.line([(x+4.6,22.4),(x+3.4,25.6)],.7,SKD,fc)
        p.put(p.poly([(x-3.6,23.2),(x,22.8),(x+3.6,23.2),(x+3,24.2),(x,23.8),(x-3,24.2)],.2),v['beard'],ow=.6,oc='8c877a',depth=1); p.put(p.poly([(x-2.4,26.2),(x+2.4,26.2),(x+1.2,34),(x-.8,34)],.7),v['beard'],ow=1.1,depth=2)
    if v['head']=='tail':
        hm=p.ell(x,15.2,9.2,10.2)&~p.ell(x,22.6,6.7,10.6)&(p.yy<20); p.put(hm,hc,ow=1.2,rim=.3,depth=4)
        for i in range(-6,7): a=math.radians(i*15); p.line([(x,5.4),(x+math.sin(a)*9,15.2-math.cos(a)*7)],.7,lt if i%2 else dk,hm)
    if v['head']=='crop':
        hm=p.ell(x,15.2,9,9.8)&~p.ell(x,22,6.9,9.4)&(p.yy<18.6); p.put(hm,hc,ow=1.2,rim=.3,depth=4)
        for i in range(-7,8): p.line([(x+i*.95,6+abs(i)*.32),(x+i*1.12,11.4+abs(i)*.4)],.75,GREY if abs(i)>5 else lt if i%2 else dk,hm)
        p.line([(x+3.2,20.4),(x+5,24.2)],.9,'b0573f',fc&(UNIT!='ra')&(not v.get('scarf') or UNIT!='sc'))      # an old scar
    if v['head']=='steel':
        h=v['hat']; c=p.poly([(x-11.4,14.8),(x-10.4,8),(x-6.4,3.9),(x,2.8),(x+6.4,3.9),(x+10.4,8),(x+11.4,14.8),(x+5,13.4),(x-5,13.4)],1.2); p.put(c,h,ow=1.9,rim=.42,depth=6); p.put(p.ell(x-4,7,2.6,1.6,-32),shade(h,1.4),ow=0,rim=0,clip=c)
        p.line([(x-10.8,13.4),(x-5,12),(x+5,12),(x+10.8,13.4)],.8,shade(h,.62),c); p.put(p.poly([(x,6.2),(x+.8,8),(x+2.6,8.1),(x+1.2,9.2),(x+1.7,11),(x,10),(x-1.7,11),(x-1.2,9.2),(x-2.6,8.1),(x-.8,8)]),'b5402f',ow=0,rim=.1)
        for d in(-1,1): p.line([(x+d*7.6,15),(x+d*6,24),(x+d*1.6,28.8)],1.3,'5f4630')
    if v['head']=='pith':
        h=v['hat']; c=p.poly([(x-9.4,12.6),(x-8.8,7.4),(x-5.6,4),(x,2.9),(x+5.6,4),(x+8.8,7.4),(x+9.4,12.6)],1.6); p.put(c,shade(h,1.06),ow=1.7,rim=.32,depth=5); p.put(p.ell(x-3.6,6.8,2.2,1.4,-30),shade(h,1.34),ow=0,rim=0,clip=c); p.put(p.rect(x-1.4,1.9,x+1.4,3.6,.6),h,ow=.8,depth=1)
        b=p.poly([(x-15,15.8),(x-11.4,11.4),(x-5,10.4),(x+5,10.4),(x+11.4,11.4),(x+15,15.8),(x+8,14.6),(x,14.9),(x-8,14.6)],.9); p.put(b,h,ow=1.7,rim=.28,depth=3); p.line([(x-9.4,10.6),(x,9.6),(x+9.4,10.6)],1.4,shade(h,.6),c)
        if v.get('net'):
            for k in range(-7,8):
                for g_ in(1,-1): m=(c|b)&(np.abs((p.xx-x)+g_*(p.yy-9)-k*4)<.4); p.c[m]=p.c[m]*.6
        else: p.put(p.ell(x,8,1.5,1.5),'b5402f',ow=.7,depth=1); p.dot(x,8,.6,'e2c04c')
        for d in(-1,1): p.line([(x+d*7.4,15.6),(x+d*5.6,24),(x+d*1.2,28.6)],.8,'3c3526')
    if v['head']=='boonie':
        h=v['hat']; c=p.poly([(x-8.6,12),(x-7.8,4.6),(x-3.6,2.6),(x+3.6,2.6),(x+7.8,4.6),(x+8.6,12)],1.6); p.put(c,h if h in(TIGER,AUT) else shade(h,1.04),ow=1.7,rim=.3,depth=4)
        p.line([(x-8.4,9.8),(x+8.4,9.8)],1.8,shade(h,.72),c); p.line([(x-2,3.4),(x-3,8.4)],.8,shade(h,.7),c); p.line([(x+3.4,3.6),(x+4.4,8.2)],.8,shade(h,.76),c)
        b=p.poly([(x-15,14.6),(x-12.6,11.4),(x-7,10.8),(x,11.6),(x+7,10.8),(x+12.6,11.4),(x+15,14.4),(x+10.4,16),(x+4,14.8),(x-3,15.6),(x-9.6,16.4)],.9); p.put(b,h,ow=1.7,rim=.26,depth=3); p.line([(x-13.4,14),(x-9,14.9),(x-3,14.2),(x+4,13.5),(x+10.4,14.6),(x+13.6,13.8)],.7,shade(h,.72),b)
        for d in(-1,1): p.line([(x+d*7.2,16),(x+d*5.6,24),(x+d*1.2,28.6)],.8,'3c3526')
    if v.get('gpaint'):                                               # green and loam camouflage stick
        fc_=fc; fc=fc&~p.ell(x,24.4,4.6,2.4)
        q=fc&(np.sin(p.xx*.55+p.yy*.8+1)>.45); p.c[q]=p.c[q]*np.array([.55,.68,.52]); q=fc&(np.sin(p.xx*.6-p.yy*.7+2.2)>.72); p.c[q]=p.c[q]*np.array([.6,.55,.5])
        for d in(-1,1): p.line([(x+d*1.8,19),(x+d*3.4,19.6),(x+d*5,18.9)],.95,'2a1c15',fc_)
    if v.get('paint'):                                                # charcoal stripes across the face
        q=fc&(np.abs(p.yy-18.6-.25*np.sin(p.xx*2))<1.9); p.c[q]=p.c[q]*.5                          # a band over the eyes, bars down the jaw
        for u in(-4.4,-1.9,1.9,4.4): q=fc&(np.abs(p.xx-x-u)<.62)&(p.yy>22.6); p.c[q]=p.c[q]*.5
        q=fc&(p.yy<13.4); p.c[q]=p.c[q]*.62
        for d in(-1,1): p.put(p.ell(x+d*3.2,19,1.25,.5),'e6d9c0',ow=0,rim=0)
    if v['head']=='beret':
        h=v['hat']; hm=p.ell(x,15.2,9,9.8)&~p.ell(x,22,6.8,9.6)&(p.yy<18.6); p.put(hm,hc,ow=1.2,rim=.3,depth=4)
        m=p.poly([(x-15,13.4),(x-14.4,8.4),(x-8.6,4),(x,2.9),(x+6.4,4.4),(x+9.6,9),(x+9.4,12),(x,11.2),(x-8,12.2)],1.4); p.put(m,h,ow=1.8,rim=.24,depth=4,up=.14); p.line([(x-12.8,9.6),(x-8,6),(x-1,4.8)],1,shade(h,1.6),m); p.line([(x-9,11.4),(x,10.2),(x+9.2,11.2)],1.2,shade(h,.55),m)
        q=p.poly([(x+1.4,6),(x+6,6),(x+6,9.4),(x+3.7,10.8),(x+1.4,9.4)],.4); p.put(q,'b8382c',ow=.8,oc='17181a',rim=.1,depth=1); p.put(p.ell(x+3.7,8,1,1),'ece8dc',ow=0,rim=0)
    if v['head']=='m1':
        h=v['hat']; c=p.poly([(x-11,14.6),(x-10.4,8),(x-6.6,3.9),(x,2.9),(x+6.6,3.9),(x+10.4,8),(x+11,14.6),(x+5,13.6),(x-5,13.6)],1.3); p.put(c,h,ow=1.8,rim=.36,depth=6); rg=np.random.RandomState(6)
        for i in range(12): q=c&p.ell(x+rg.uniform(-9,9),rg.uniform(4,11),rg.uniform(1.2,2.6),rg.uniform(.8,1.5),rg.uniform(0,180)); p.c[q]=p.c[q]*(.62 if i%3 else 1.3)
        p.line([(x-10.8,11.2),(x,10.4),(x+10.8,11.2)],1.7,'2b2d28',c); q=p.poly([(x+3,6.2),(x+6.6,6.8),(x+6,11.6),(x+2.4,11)],.2); p.put(q,'ddd8c8',ow=.7,oc='232526',rim=0,depth=1); p.put(p.ell(x+4.5,8.9,.95,1.2),'1a1a1a',ow=0,rim=0)
        for d in(-1,1): p.line([(x+d*8,15),(x+d*6.4,24),(x+d*1.6,28.8)],1,'3a3e30')
    if v['head'] in('hood','ghillie'):
        h=v['hat']; m=p.poly([(x-11,30),(x-11.6,16),(x-8.6,6.6),(x-1,2.9),(x+3,3.2),(x+9,7.2),(x+11.6,16),(x+11,30),(x,33.6)],1.6)&~p.ell(x,18.6,6.4,8.2); p.put(m,h,ow=1.8,rim=.3,depth=4)
        q=p.ell(x,18.6,6.4,8.2)&(p.yy>19.9); p.put(q,'2b2d2e' if UNIT!='sc' else '5b5132',ow=.9,rim=.2,depth=3); p.line([(x-5.6,22.4),(x,23.4),(x+5.6,22.2)],.7,'1a1b1c',q); q=p.ell(x,18.6,6.4,8.2)&(p.yy<14.8); p.c[q]=p.c[q]*.4
        for d in(-1,1): p.line([(x+d*8,9),(x+d*9.4,17),(x+d*8,28)],.9,shade(h,1.4),m)
    if v['head']=='ghillie':
        rg=np.random.RandomState(6)
        for i in range(70):
            t=math.radians(rg.uniform(-150,150)); q=rg.uniform(8.4,11.6); u,w=x+math.sin(t)*q,17-math.cos(t)*q*1.18
            if w<31: p.line([(u,w),(u+math.sin(t)*2.4+rg.uniform(-.8,.8),min(w+rg.uniform(2,4.4),35))],.85,shade(h,(.55,.78,1.25,1.42)[i%4]))
    if v['head']=='cap':
        h=v['hat']; hm=p.ell(x,15.2,9,9.8)&~p.ell(x,22,6.9,9.4)&(p.yy<18.6); p.put(hm,hc,ow=1.2,rim=.3,depth=4)
        c=p.poly([(x-12.4,8.4),(x-10,4.4),(x-4,2.9),(x+4,2.9),(x+10,4.4),(x+12.4,8.4),(x+9,10.6),(x-9,10.6)],1.4); p.put(c,h,ow=1.7,rim=.3,depth=4); p.line([(x-4,4),(x-6,9)],.8,shade(h,.7),c); p.line([(x+4,4),(x+6,9)],.8,shade(h,.74),c)
        b=p.rect(x-9.2,9.4,x+9.2,12.6,.5); p.put(b,'a83428',ow=1.1,rim=.2,depth=1.6); q=p.poly([(x-9,12.4),(x+9,12.4),(x+6.6,15.4),(x,16.4),(x-6.6,15.4)],.6); p.put(q,'2a2826',ow=1.1,rim=.2,depth=1.6); p.line([(x-5.6,13.8),(x+5.6,13.8)],.8,'77736c',q)
        p.put(p.poly([(x,6.6),(x+1,8.8),(x+3.2,9),(x+1.5,10.4),(x+2.1,12.6),(x,11.4),(x-2.1,12.6),(x-1.5,10.4),(x-3.2,9),(x-1,8.8)]),'e2b84a',ow=.7,rim=0,depth=1)
    if v.get('glasses'):
        for d in(-1,1): e=p.ell(x+d*3.4,19.3,2.4,1.9)&~p.ell(x+d*3.4,19.3,1.65,1.2); p.c[e]=hx('2b2622')
        p.line([(x-1.1,19),(x+1.1,19)],.7,'2b2622',fc)
    if v['head']=='hair':
        hm=p.ell(x,15.4,9.2,10.2)&~p.ell(x,22.4,6.8,9.2)&(p.yy<19); p.put(hm,hc,ow=1.2,rim=.3,depth=4)
        for i in range(-6,7): a=math.radians(i*15); p.line([(x+math.sin(a)*2,8),(x+math.sin(a)*9.4,15.4-math.cos(a)*10)],.7,lt if i%2 else dk,hm)
        b=p.poly([(x-8.8,11.4),(x,9.8),(x+8.8,11.4),(x+8.6,14.4),(x,12.8),(x-8.6,14.4)],.4); p.put(b,'c9b184' if not v.get('paint') else '35383a',ow=1,depth=1.6)
    if v['head']=='scarf':
        p.put(p.poly([(x+7,10),(x+14.6,13.4),(x+13,18),(x+7,14)],.8),CHECK[0],ow=1.3,depth=2); p.put(p.poly([(x+7,11),(x+13,20),(x+9.6,23.6),(x+6.4,15)],.8),CHECK[0],ow=1.3,depth=2)
        m=p.poly([(x-9.6,16),(x-9.4,9),(x-5,4.2),(x+1,3),(x+6.6,5),(x+9.8,9),(x+9.4,15),(x+3,12),(x-3,12.6)],1.4); cloth(p,m,CHECK,ang=35,sp=4.3,ox=x,oy=8,ow=1.7,depth=5,rim=.3)
        for q in(((x-9,11),(x-1,7),(x+8,10)),((x-7,7.2),(x,5.8),(x+6,6.8))): p.line(q,.95,shade(CHECK[0],.55),m)
    if v['head']=='hat':
        for d in(-1,1): p.line([(x+d*7.2,15),(x+d*6,23),(x+d*1.6,28.6)],.8,'4b3a22')             # chin cord
        h=v['hat']; m=p.poly([(x-20,14.6),(x-1.6,3),(x+1.6,3),(x+20,14.6),(x+12,16.8),(x,17.6),(x-12,16.8)],.9); p.put(m,h,ow=1.9,rim=.26,depth=4,up=-.06,side=-.16)
        for k in(.3,.53,.78):
            y=3+11.8*k; w=20*k; q=[(x-w,y),(x-w*.5,y+2.1*k),(x,y+2.8*k),(x+w*.5,y+2.1*k),(x+w,y)]; p.line(q,.8,shade(h,.64),m); p.line([(a,b+.9) for a,b in q],.6,shade(h,1.2),m)
        for o in(-.82,-.55,-.28,0,.28,.55,.82): p.line([(x+o*3,4.6),(x+o*19,14.8+2.4*(1-o*o))],.6,shade(h,.74),m)
        p.line([(x-19,14.4),(x-12,16.1),(x,16.9),(x+12,16.1),(x+19,14.4)],1,shade(h,1.18),m)
        if v.get('mended'):
            q=p.poly([(x+3.6,6.6),(x+8.4,8),(x+10,13),(x+4,12.6)],.4)&m; p.put(q,'8d7d62',ow=.8,oc='5a4630',rim=.2,depth=2); p.line([(x+2.6,9),(x+5,9.4)],.7,'e6d9b8',m); p.line([(x+7.4,12.2),(x+7.6,14.4)],.7,'e6d9b8',m)
            q=p.poly([(x-16,18),(x-13.4,13),(x-11,18)])&m; p.c[q]=p.c[q]*.55
    if v.get('foliage'): sprigs(p,[(x-13,13,-70),(x-8,11.2,-58),(x-2.6,9.4,-62),(x+4,9.6,62),(x+9,10.4,56),(x+14,13.4,72)],12,6.4)
    im=p.out(); tt=np.array(crop('dead')); keep=np.zeros(tt.shape[:2],bool); keep[42:58,0:15]=1; keep[27:48,77:94]=1; tt[~keep]=0
    return Image.alpha_composite(im,tan(Image.fromarray(tt)))
def tan(im):                                                          # template hands, sunburnt to match
    a=np.array(im).astype(float); r=hx(SK)/hx('fcc898'); lum=a[...,:3].mean(2); m=(lum>75)[...,None]; a[...,:3]=np.where(m,a[...,:3]*r,a[...,:3]); return Image.fromarray(a.clip(0,255).astype('uint8'),'RGBA')
HANDS={n:tan(paint.template_hand(n)) for n in BOX if n.startswith('hand')}
def art(v):
    global SK,SKD,SKL,HAIR,CHECK,GREY,HANDS
    if UNIT=='sc': HAIR=v.get('hair','37302c'); GREY=shade(HAIR,1.45 if HAIR!='37302c' else 2.1)
    if UNIT=='ra':                                                    # each man his own colouring
        SK=v['skin']; SKD,SKL=shade(SK,.74),shade(SK,1.12); HAIR=v.get('hair','3b2a20'); GREY=shade(HAIR,1.5); CHECK=(v.get('rag','7c8558'),None,None); HANDS={n:tan(paint.template_hand(n)) for n in BOX if n.startswith('hand')}
    d={'head':head(v),'torso':torso(v),'torsoCrouch':crouch(v),'torsoProne':proneT(v),'bootDown':boot('bootDown',v),'bootSide':boot('bootSide',v),'dead':dead(v),**HANDS}
    for f in(upperArm,forearm,thigh,shin):
        for s,k in(('Left',-1),('Right',1)): d[f.__name__+s]=f(f.__name__+s,k,v)
    return d

import os
V={'rf':RF,'mf':MF,'nva':NVA,'cl':CL,'ra':RA,'sc':SC}.get(os.environ.get('UNIT'),V)
