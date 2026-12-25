# The user's own sheets on the Modular Soldiers rig: WHO=lf (crew template) WHO=rf, mf, nva, co, cl (axis template), WHO=sn (infiltrator).
import json,re,math,copy,os,numpy as np
from PIL import Image,ImageDraw,ImageFont
import compose as C,bake
from compose import SH,HG
WHO=os.environ.get('WHO','lf'); SRC,TEMPLATE=dict(lf=('local_force_parts.png','crew'),rf=('regional_force_parts.png','axis'),mf=('main_force_parts.png','axis'),nva=('nva_parts.png','axis'),
  co=('commander_parts.png','axis'),cl=('counter_lurp_parts.png','axis'),sn=('sniper_parts.png','infiltrator'),lrrp=('lrrp_parts.png','frie'))[WHO]; S='/home/claude/mudandbloodrecon/Recon/assets/sprites/'
sheet=Image.open(SRC).convert('RGBA'); lay=open('/tmp/ms/art/modular-soldiers-for-artists/templates/'+TEMPLATE+'/parts.lua').read()
for n,b in re.findall(r'(\w+) = \{ ([\d., ]+)',lay):
    b=[float(x) for x in b.split(',') if x.strip()]; C.BOX[n]=b; x,y,w,h=map(int,b[:4]); C.ART[n]=sheet.crop((x,y,x+w,y+h))
FOOT=float(re.search(r'bootSide = .*angle = (\d+)',lay)[1])
KIND=dict(bake.KIND,grip='handStock',fistEnd='handEnd',clamp='handClamp',reloadReceiver='handReceiver',palmUp='handOpen',mitten='handFist')
P=json.load(open(TEMPLATE+'poses.json'))
def prop(q):
    if q['1']=='binoculars': return bake.prop('binoculars',{})
    from paint import P as Pt
    p=Pt(26,20); m=p.rect(4,4,22,15,1.6); p.put(m,'4d5638',ow=1.6,rim=.4,depth=3); p.put(p.rect(6.4,6.4,13,12.6,.8),'2b2d2a',ow=.6); p.put(p.ell(17.6,9.4,2,2),'b9b48f',ow=.8); im=p.out(); C.ART['p:radio']=im; C.BOX['p:radio']=[0,0,26,20,13,9.5]; return 'p:radio'
def frame(p):
    w,h=p.get('size') or (100,100); c=C.C(int(w)+int(w)%2+20,int(h)+int(h)%2+20); sc=p.get('scale',1); c.x=c.x/sc; c.y=c.y/sc; H=p['helmet']; ang=(p.get('body') or {}).get('angle',0); r=math.radians(ang); legs=p.get('legs')
    for s in('left','right'):
        l=(legs or {}).get(s)
        if not l: continue
        Sd=s.capitalize(); k,f=l['knee'],l['foot']; d=math.dist(k,f); A=(f[0]-(f[0]-k[0])/d*2.25,f[1]-(f[1]-k[1])/d*2.25); deg=math.degrees(math.atan2(f[1]-k[1],f[0]-k[0]))-90
        c.limb('thigh'+Sd,l['hip'],k); c.limb('shin'+Sd,k,A); t=l.get('toe','down')
        if t=='down': c.piece('bootDown',*A,deg,-1 if s=='right' else 1)
        else: c.piece('bootSide',*A,deg+t*(l.get('footAngle',FOOT)-FOOT),t)
    def arm(s,part=None):
        a=p[s]; q=SH[s]; Sx=a.get('shoulder') or (H[0]+q[0]*math.cos(r)-q[1]*math.sin(r),H[1]+q[0]*math.sin(r)+q[1]*math.cos(r)); E,Ha,F=a['elbow'],a['hand'],a.get('foreFrom') or a['elbow']
        rs,re_,rw=a.get('radii',(6,5,3.5)); Sd=s.capitalize(); g=a.get('grip') or {}; gap=g.get('gap',HG.get(g.get('map'))); W=Ha
        if gap: L=max(.01,math.dist(F,Ha)); b=min(.8,(gap+rw+2-24.9552*.12)/L); W=(Ha[0]-(Ha[0]-F[0])*b,Ha[1]-(Ha[1]-F[1])*b)
        j='foreFrom' not in a and not a.get('foreTop') and not a.get('upperTop') and part is None
        U=lambda: part!='fore' and c.sleeve('upperArm'+Sd,Sx,E,rs/6,re_/5,False); O=lambda: part!='upper' and c.sleeve('forearm'+Sd,F,W,a.get('foreR',re_)/5,rw/3.5,j)
        (U(),O()) if j or a.get('foreTop') else (O(),U())
    def hand(s):
        a=p[s]; g=a.get('grip') or {}
        if g.get('hidden') or g.get('map') not in KIND: return
        c.piece(KIND[g['map']],*a['hand'],a.get('handAngle',0)+g.get('restAngle',0),-1 if g.get('flip') else 1)
    fr,ov=p.get('front'),p.get('over') or {}
    for s in('left','right'):
        if s!=fr and not ov.get(s): arm(s)
        elif s==fr and p[s].get('foreTop'): arm(s,'upper')
    c.piece('torsoProne' if legs else 'torsoCrouch' if p.get('gear') else 'torso',H[0],H[1],ang,-1 if p.get('gearFlip') else 1)
    for s in('left','right'):
        if ov.get(s) and s!=fr: arm(s)
    for s in('left','right'):
        if (p[s].get('grip') or {}).get('under'): hand(s)
    c.piece('head',H[0],H[1],H[2] if len(H)>2 else ang)
    for q in p.get('props') or []:
        if q['1'] in('binoculars','radio'): c.piece(prop(q),q['2'],q['3'],q['4'])
    if fr: arm(fr,'fore' if p[fr].get('foreTop') else None)
    for s in('left','right'):
        if not (p[s].get('grip') or {}).get('under'): hand(s)
    return c.out()
f_=copy.deepcopy(P['proneAim']['legs']); hx_,hy=P['proneAim']['helmet'][:2]
for l in f_.values():
    for k in('hip','knee','foot'): l[k]=[l[k][0]-hx_,l[k][1]-hy+17]
P['flat']=dict(size=(90,170),helmet=(0,17),legs=f_,left=bake.A_((-28,18),(-17,31.5),'fistStack',handAngle=90,radii=(6,5,3.8)),right=bake.A_((28,18),(17,31.5),'fistStack',handAngle=90,radii=(6,5,3.8)))
D={n:frame(p) for n,p in P.items()}; D['dead']=C.ART['dead']
GA={'idle':(-1.1,2,0),'aim':(0,0,0),'proneAim':(0,-7.5,-30)}
SD={'reload3':(-100,.7,-.9,30,10),'attack1':(-15,.7,.8,0,-15),'fragThrow2':(-65,.7,.8,10,-25)}      # drawFiles.lua: side view, degrees, scale x y, offset
G={'mosin':'top_vcMosin','sks':'top_vcSks','ak':'top_ak47','rpd':'top_vcRpd','mat':'top_vcMat49','mats':'top_vcMat49s','svd':'top_vcSvd','m16':'top_m16_30'}
def unit(F,Z,n,x,y,rot=0,gun='mosin',shadow=True,b=None):              # what the game does, Z screen px per world px
    b=b or D[n]
    def dr(im,x,y,rot,sc,ox=None,oy=None,sh=0,sy=None):
        ox=im.width/2 if ox is None else ox; oy=im.height/2 if oy is None else oy; c,s=math.cos(rot),math.sin(rot); k=1/(sc*Z); m=1/((sy or sc)*Z); X,Y=x*Z,y*Z
        o=im.transform(F.size,Image.AFFINE,(c*k,s*k,ox-(c*X+s*Y)*k,-s*m,c*m,oy-(-s*X+c*Y)*m),Image.BILINEAR if Z<4 or rot or sc!=1 else 0)
        if sh: a=o.getchannel('A').point(lambda v:v*100//255); o=Image.new('RGBA',F.size); o.putalpha(a)
        F.alpha_composite(o)
    if shadow: dr(b,x+2,y+2,rot,.5,sh=1)
    g=Image.open(S+G[gun]+'.png').convert('RGBA')
    if n=='flat': dr(g,x-15*math.sin(rot),y+15*math.cos(rot),rot+math.pi/2,1,46.5,56.5)
    elif n in SD: q=Image.open(S+G[gun].replace('top_','side_')+'.png').convert('RGBA'); a,sx,sy,xa,ya=SD[n]; dr(q,x,y,rot+math.radians(a),sx,q.width/2+xa,q.height/2+ya,sy=sy)
    elif n in GA: a,xa,ya=GA[n]; dr(g,x,y,rot+a,1,g.width/2+xa,g.height/2+ya)
    dr(b,x,y,rot,.5)
def ground(w,h,sd=2): n=np.kron(np.random.RandomState(sd).randint(-5,6,(h//4+1,w//4+1,1)),np.ones((4,4,1),int))[:h,:w]; return Image.fromarray((np.array([80,88,60])+n).clip(0,255).astype('uint8')).convert('RGBA')
if __name__=='__main__':
    W=Image.new('RGBA',(1500,1000),(80,88,60,255))
    for i,n in enumerate(D): unit(W,6 if 0 else 4.4,n,30+i%6*56,35+i//6*75,shadow=False)
    W.convert('RGB').save('k.png'); print(list(D))
