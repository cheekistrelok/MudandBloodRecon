# Every body frame the game asks for, from the painted kits: UNIT=<set> python3 bake.py
# One sheet per man (Recon cuts it into frames when it starts).
import vc,compose as C,math,re,os,sys,json,numpy as np
from PIL import Image
from paint import P as Paint
from compose import SH,HG,K
MSL='/tmp/src/qm-data/library/modular-soldiers/0.8.5/'
# ---- the Modular Soldiers poses, read from its own file
def lua(src,i,env):
    def ws(i):
        while True:
            m=re.compile(r'\s+|--[^\n]*').match(src,i)
            if not m: return i
            i=m.end()
    def val(i):
        i=ws(i)
        if src[i]=='{':
            i=ws(i+1); L=[]; D={}
            while src[i]!='}':
                m=re.compile(r'(\w+)\s*=(?!=)').match(src,i)
                if m: v,i=val(m.end()); D[m[1]]=v
                else: v,i=val(i); L.append(v)
                i=ws(i)
                if src[i]==',': i=ws(i+1)
            if L and D: D['_']=L; return D,i+1
            return (L or D),i+1
        m=re.compile(r'"([^"]*)"').match(src,i)
        if m: return m[1],m.end()
        m=re.compile(r'-?[\d.]+').match(src,i)
        if m: return float(m[0]),m.end()
        m=re.compile(r'[\w.]+').match(src,i); w=m[0]
        return {'true':True,'false':False,'nil':None}[w] if w in('true','false','nil') else env.get(w),m.end()
    return val(i)
src=open(MSL+'script_poses.lua').read(); env={}; MP={}
for m in re.finditer(r'^(?:local (\w+)|P\.(\w+)) = (?=\{|P\.\w+\s*(?:--.*)?$)',src,re.M):
    if m.start()>src.index('-- Per-kit differences'): break
    q=re.compile(r'P\.(\w+)').match(src,m.end())
    v=MP[q[1]] if q else lua(src,m.end(),env)[0]
    if m[1]: env[m[1]]=v
    else: MP[m[2]]=v
E=lua(re.sub(r'\["(\w+)(?:@\w+)?"\] =',r'\1 =',re.sub(r'\["\w+@\w+"\] = \{.*?\n    \},','',open(MSL+'script_poseEdits.lua').read(),flags=re.S)),0,{}) if 0 else None
ed=open(MSL+'script_poseEdits.lua').read()
for n in('reload2','reload4','reload5','reload7','reload8'):
    v,_=lua(ed,ed.index('["%s"] = '%n)+len(n)+7,{}); 
    for s in('left','right'): MP[n][s]={**{k:x for k,x in MP[n][s].items() if k not in('shoulder','elbow','foreFrom','mid','hand','handAngle')},**v[s]}
    MP[n]['helmet']=v['helmet']; MP[n]['body']=v['body']
KIND=dict(palm='handPalm',palmUp='handOpen',grip='handGrip',hook='handHook',mitten='handFist',fistDiag='handDiag',fistSide='handSide',fistStack='handStack',fistWide='handWide',fistFront='handFront',
  knuckles='handKnuckles',bag='handBag',pinch='handPinch',spread='handSpread',spread3='handSwing',fistBino='handBino',knob='handKnob',ball='handBall',reloadMagazine='handClip',reloadGrab='handGrab',pistolFree='handFree')
# ---- what he holds in some frames (the game draws rifles itself)
EDGE='333333'
def prop(k,o):
    if k in('paper','map'):
        w,h=(14,19) if k=='paper' else (50,42); p=Paint(w+6,h+6); x,y=(w+6)/2,(h+6)/2; m=p.rect(3,3,3+w,3+h,.6); p.put(m,'e9e4d2' if k=='paper' else 'c9bf98',ow=1.4,rim=.12,depth=2)
        if k=='paper':
            for i,yy in enumerate((.3,.52,.74)): p.line([(6+i%2*1.5,3+h*yy),(12+i%2*2,3+h*yy)],.9,'5b574d',m)
        else:
            p.put(p.rect(5,5,1+w,1+h,.4),'8fa06a',ow=0,rim=.08,depth=2,clip=m); p.line([(6,12),(18,17),(27,15),(38,25),(51,28)],3,'5d8798',m); p.line([(10,38),(22,28),(33,33),(46,14)],1,'8a5a3a',m)
            for a,b in(((35,17),(40,22)),((40,17),(35,22))): p.line([a,b],1.5,'a8352a',m)
    elif k=='handset': p=Paint(15,17); x,y=7.5,8; p.put(p.rect(5.4,2.4,9.6,13,1.6),'2b2d2a',ow=1); p.put(p.ell(7.5,8.6,3.8,2.9),'3a3c38',ow=1)
    elif k=='binoculars':
        p=Paint(25,25); x=y=12.5
        for s in(-1,1): p.put(p.rect(12.5+s*5.7-3.3,11.4,12.5+s*5.7+3.3,22,1),'3d4038',ow=1.2,rim=.4,depth=2)
        p.put(p.rect(3,3,22,12.4,1.6),'34372f',ow=1.2,rim=.35,depth=3); p.dot(12.5,7.6,1.7,'55594c')
    elif k in('flarePistol','flareTube'):
        w=6.5 if k=='flarePistol' else 7; l=o.get('len',14 if k=='flarePistol' else 26); p=Paint(14,int(l)+16); x=7
        if k=='flarePistol': y=l+6; p.put(p.rect(7-w/2,2,7+w/2,2+l,1),'6c6d68',ow=1.4,rim=.45,depth=3); p.put(p.rect(4.2,l+3.4,9.8,l+8.6,1),'7a5a34',ow=1.4)
        else: y=(l+4)/2; m=p.rect(7-w/2,2,7+w/2,2+l,1); p.put(m,'8b8b80',ow=1.4,rim=.45,depth=3); p.put(p.rect(3,2,11,2+l*.3,1),'8a3a2c',ow=0,rim=.3,clip=m)
    elif k in('faust','bazooka'):
        w=o.get('w',7 if k=='faust' else 8.4); l=o['len']; p=Paint(int(w)+8,int(l)+6); x,y=(int(w)+8)/2,(int(l)+6)/2; p.put(p.rect(x-w/2,3,x+w/2,3+l,1.4),'59643c',ow=1.6,rim=.45,depth=3)
        for a in(.25,.5,.75): p.line([(x-w/2,3+l*a),(x+w/2,3+l*a)],1.2,'3d4529')
    elif k=='mortar':
        p=Paint(27,42); x,y=13.5,10; b=o.get('base',22); p.put(p.rect(8,y+b-5,19,y+b+4,2.4),'33342f',ow=1.6); p.put(p.rect(10,y,17,y+b-3,1.6),'7d7f78',ow=1.6,rim=.55,depth=3.4); p.put(p.ell(x,y,9,6.2),'8e908a',ow=1.8,rim=.6,depth=5); p.put(p.ell(x,y,3.6,2.4),'22231f',ow=0)
    elif k=='shell': r=o.get('r',3.2); p=Paint(14,14); x=y=7; p.put(p.ell(7,7,r,r),'828450',ow=1.4,rim=.4,depth=r)
    im=p.out(); n='p:'+k; C.ART[n]=im; C.BOX[n]=[0,0,im.width,im.height,x,y]; return n
def frame(p):
    w,h=p.get('size') or (100,100); c=C.C(int(w)+int(w)%2+20,int(h)+int(h)%2+20); k=p.get('scale',1); c.x=c.x/k; c.y=c.y/k
    H=p['helmet']; ang=(p.get('body') or {}).get('angle',0); r=math.radians(ang); legs=p.get('legs')
    def props(layer):
        for q in p.get('props') or []:
            o=q if isinstance(q,dict) else {'_':q}; z=o['_']
            if o.get('layer','mid')==layer: c.piece(prop(z[0],o),z[1],z[2],z[3] if len(z)>3 else 0)
    props('under')
    for s,l in(legs or {}).items():
        S=s.capitalize(); kn,f=l['knee'],l['foot']; d=math.dist(kn,f); A=(f[0]-(f[0]-kn[0])/d*2.25,f[1]-(f[1]-kn[1])/d*2.25); deg=math.degrees(math.atan2(f[1]-kn[1],f[0]-kn[0]))-90
        c.limb('thigh'+S,l['hip'],kn); c.limb('shin'+S,kn,A); t=l.get('toe','down')
        if t=='down': c.piece('bootDown',*A,deg,-1 if s=='right' else 1)
        else: c.piece('bootSide',*A,deg+t*(l.get('footAngle',70)-70),t)
    def arm(s,part=None):
        a=p[s]; q=SH[s]; S=a.get('shoulder') or (H[0]+q[0]*math.cos(r)-q[1]*math.sin(r),H[1]+q[0]*math.sin(r)+q[1]*math.cos(r)); El,Ha,F=a['elbow'],a['hand'],a.get('foreFrom') or a['elbow']
        rs,re_,rw=a.get('radii',(6,5,3.5)); Sd=s.capitalize(); g=(a.get('grip') or {}); gap=g.get('gap',HG.get(g.get('map'))); W=Ha
        if gap: L=max(.01,math.dist(F,Ha)); b=min(.8,(gap+rw+2-24.9552*.12)/L); W=(Ha[0]-(Ha[0]-F[0])*b,Ha[1]-(Ha[1]-F[1])*b)
        j='foreFrom' not in a and not a.get('foreTop') and part is None
        U=lambda: part!='fore' and c.sleeve('upperArm'+Sd,S,El,rs/6,re_/5,False); O=lambda: part!='upper' and c.sleeve('forearm'+Sd,F,W,a.get('foreR',re_)/5,rw/3.5,j)
        (U(),O()) if j or a.get('foreTop') else (O(),U())
    fr=p.get('front')
    for s in('left','right'):
        if s!=fr: arm(s)
        elif p[s].get('foreTop'): arm(s,'upper')
    c.piece('torsoProne' if legs else 'torsoCrouch' if p.get('crouch') else 'torso',H[0],H[1],ang); props('body')
    c.piece('head',H[0],H[1],H[2] if len(H)>2 else ang)
    if fr: arm(fr,'fore' if p[fr].get('foreTop') else None)
    props('mid')
    for s in('left','right'):
        a=p[s]; g=a.get('grip') or {}
        if not g.get('hidden') and g.get('map') in KIND: c.piece(g.get('art') or KIND[g['map']],*a['hand'],a.get('handAngle',0)+g.get('restAngle',0),-1 if g.get('flip') else 1)
    props('top'); return c.out()
A_=lambda e,h,m=None,**k: dict(elbow=e,hand=h,grip=dict(map=m,**{x:k.pop(x) for x in('flip','gap','art','hidden') if x in k}),**k)
FL=lambda dx,dy: dict(left=dict(hip=(-7+dx,-8+dy),knee=(-21+dx,-23+dy),foot=(-9+dx,-46+dy),toe=-1),right=dict(hip=(10+dx,-8+dy),knee=(12.5+dx,-32+dy),foot=(16+dx,-53+dy)))
MP['proneAim']=dict(size=(67,126),helmet=(2.5,38),legs=FL(0,0),left=A_((-26,42),(8.5,57),'ball'),right=A_((26,26),(12.5,37),'wrap',foreFrom=(25.5,32),foreR=4))
MP['pinCover']=dict(helmet=(-5,13),crouch=1,left=A_((-28,-6),(-27,9),'palm',handAngle=70),right=A_((24,2),(27,13),'palm',handAngle=-70))
MP['idle']['left']['foreFrom']=(-24,-3.5); MP['idle']['left']['elbow']=(-23,-6); MP['idle']['right']['foreFrom']=(23.5,-3.5)
MP['aim']['left']['grip']['map']='grip'
# the Ranger, pinned or down: the game's own US pose, a hand on his hat
MP['pinned']=dict(size=(67,115),helmet=(-1.5,42),front='left',legs=dict(left=dict(hip=(-14,-4),knee=(-16.5,-28),foot=(-20,-46)),right=dict(hip=(3,-4),knee=(17,-19),foot=(7,-37),toe=-1,footAngle=35)),
  left=A_((-31,29),(-15.5,48.5),'knob',foreFrom=(-25,33),foreTop=True),right=A_((24,33),(5,44),hidden=True))
# the VC, pinned: flat, both hands on the weapon Recon lays across in front of him (its middle is 30 px ahead)
MP['flat']=dict(size=(90,170),helmet=(0,17),legs=FL(-2.5,-19),left=A_((-28,18),(-17,31.5),'fistStack',handAngle=90,radii=(6,5,3.8)),right=A_((28,18),(17,31.5),'fistStack',handAngle=90,radii=(6,5,3.8)))
MP['pistolShoot']=dict(helmet=(1.5,1,0),body=dict(angle=-15),left=A_((-17,14),(-13,37),'pistolFree'),right=A_((19,-10),(33,-8),'mitten',handAngle=-80))
COMMON=['idle','aim']+['reload%d'%i for i in range(1,10)]+['unjam1','unjam2','attack1','attack3','parry','call','observe','fragThrow1','fragThrow2','fragThrow3','proneAim','pinCover']
VCF=COMMON+['faustToss','flat','dead']
RAF=COMMON+['analyze','brief','faustToss','faustFired','flare1','flare2','flare3','flare4','mortar1','mortar2','mortar3','mortar4','bazooka','bazookaFired','pinned','pistolShoot','dead']
def crop(im):                                                         # trimmed evenly, so its middle stays the soldier's
    a=np.array(im)[...,3]>3; h,w=a.shape; ys=np.where(a.any(1))[0]; xs=np.where(a.any(0))[0]; m=min(ys[0],h-1-ys[-1]); n=min(xs[0],w-1-xs[-1]); assert min(m,n)>0,(m,n,w,h); m-=1; n-=1; return im.crop((n,m,w-n,h-m))
def man(v,names):
    A=vc.art(v); C.ART.update(A); C.BOX['head']=vc.BOX['head']; out={}
    for n in names:
        try: out[n]=crop(A['dead'].convert('RGBA') if 0 else frame(MP[n])) if n!='dead' else A['dead']
        except AssertionError as e: print('EDGE',v['fn'],n,e); raise
    return out
if __name__=='__main__':
    import pickle; from multiprocessing import Pool
    if vc.UNIT=='ra':
        import one_v; J=[('ranger',one_v.v,RAF)]
    else: J=[((vc.UNIT or 'lf')+'_'+k,v,VCF) for k,v in vc.V.items()]
    if len(sys.argv)>1: J=J[:1]
    with Pool(2) as p: R=p.starmap(man,[(v,n) for _,v,n in J])
    pickle.dump({k:r for (k,_,_),r in zip(J,R)},open('bake_%s.pkl'%(vc.UNIT or 'lf'),'wb'))
    print([(k,v['fn']) for k,v,_ in J])
