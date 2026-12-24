# Puts the parts together in the mod's poses, the way script_rig.lua does.
import numpy as np, math
from PIL import Image
from scipy.ndimage import map_coordinates
from paint import ART,BOX,template_hand
K=6
HG={'fistDiag':7}
for n in BOX: 
    if n.startswith('hand'): ART[n]=template_hand(n)
SH={'left':(-18.5,-7.4),'right':(17.4,-7.1)}
class C:
    def __init__(s,w,h): s.w,s.h=w,h; s.buf=np.zeros((h*K,w*K,4)); yy,xx=np.mgrid[0:h*K,0:w*K]; s.x=(xx+.5)/K-w/2; s.y=(yy+.5)/K-h/2
    def blend(s,n,u,v,mul=1):
        a=np.array(ART[n]).astype(float)/255; a[...,:3]*=a[...,3:]
        a=np.pad(a,((1,1),(1,1),(0,0)))
        o=np.dstack([map_coordinates(a[...,i],[v+.5,u+.5],order=1,cval=0) for i in range(4)])*(mul if np.isscalar(mul) else mul[...,None])
        s.buf=o+s.buf*(1-o[...,3:])
    def piece(s,n,x,y,deg=0,sx=1,sy=1):
        t=math.radians(deg); X,Y=s.x-x,s.y-y; u=(X*math.cos(t)+Y*math.sin(t))/sx; v=(-X*math.sin(t)+Y*math.cos(t))/sy
        b=BOX[n]; s.blend(n,u+b[4],v+b[5])
    def limb(s,n,A,B):
        b=BOX[n]; d=math.dist(A,B); s.piece(n,*A,math.degrees(math.atan2(B[1]-A[1],B[0]-A[0]))-90,1,max(.4,d/(b[7]-b[5])))
    def sleeve(s,n,A,B,es,ws,joined):
        b=BOX[n]; ax,ay,by,h=b[4],b[5],b[7],b[3]; L=math.dist(A,B); nat=by-ay; cap=nat*.25; inner=min(cap,L*.22); cuff=min(cap,L*.38); tb=(ws-es)*.25
        t=math.atan2(B[1]-A[1],B[0]-A[0])-math.pi/2; X,Y=s.x-A[0],s.y-A[1]; u=X*math.cos(t)+Y*math.sin(t); v=-X*math.sin(t)+Y*math.cos(t)
        dist=[-ay,0,inner,L-cuff,L,L+h-by]; src=[0,ay,ay+cap,by-cap,by,h]; xs=[es,es,es+tb,ws-tb,ws,ws]; al=[0 if joined else 1,.25 if joined else 1,1,1,1,1]
        w=np.interp(v,dist,xs); s.blend(n,u/w+ax,np.interp(v,dist,src,left=-9,right=h+9),np.interp(v,dist,al))
    def out(s):
        o=s.buf.reshape(s.h,K,s.w,K,4).mean((1,3)); a=o[...,3:]; o[...,:3]/=np.maximum(a,1e-6); return Image.fromarray((o*255).round().clip(0,255).astype('uint8'),'RGBA')
def soldier(p):
    c=C(*p.get('size',(100,100))) if 'size' not in p else C(p['size'][0]+16,p['size'][1]+16)
    h=p['helmet']; ang=p.get('body',0); r=math.radians(ang)
    for side,l in (p.get('legs') or {}).items():
        Sd=side.capitalize(); k,f=l['knee'],l['foot']; d=math.dist(k,f); A=(f[0]-(f[0]-k[0])/d*4.5*.5,f[1]-(f[1]-k[1])/d*4.5*.5)
        c.limb('thigh'+Sd,l['hip'],k); c.limb('shin'+Sd,k,A); deg=math.degrees(math.atan2(f[1]-k[1],f[0]-k[0]))-90
        if l['toe']=='down': c.piece('bootDown',*A,deg,-1 if side=='right' else 1)
        else: c.piece('bootSide',*A,deg,l['toe'])
    for side in('left','right'):
        a=p[side]; q=SH[side]; S=a.get('shoulder') or (h[0]+q[0]*math.cos(r)-q[1]*math.sin(r),h[1]+q[0]*math.sin(r)+q[1]*math.cos(r))
        E,H,F=a['elbow'],a['hand'],a.get('from') or a['elbow']; rs,re,rw=a.get('radii',(6,5,3.5)); Sd=side.capitalize(); W=H
        g=HG.get(a['map'])
        if g: L=math.dist(F,H); b=min(.8,(g+rw+2-24.9552*.12)/L); W=(H[0]-(H[0]-F[0])*b,H[1]-(H[1]-F[1])*b)
        j='from' not in a
        U=lambda:c.sleeve('upperArm'+Sd,S,E,rs/6,re/5,False); Fo=lambda:c.sleeve('forearm'+Sd,F,W,a.get('foreR',re)/5,rw/3.5,j)
        (U(),Fo()) if j else (Fo(),U())
    c.piece(p.get('torso','torso'),h[0],h[1],ang)
    c.piece('head',h[0],h[1],h[2] if len(h)>2 else ang)
    for side in('left','right'):
        a=p[side]
        if a.get('art'): c.piece(a['art'],*a['hand'],a.get('deg',0),-1 if a.get('flip') else 1)
    return c.out()
POSES={
 'idle':dict(helmet=(4.3,-.4,-3.5),left=dict(elbow=(-23,-6),**{'from':(-24,-3.5)},foreR=3.4,hand=(-11,9),radii=(5.5,5,3),map='fistSide',art='handSide'),
   right=dict(elbow=(24,-6.5),**{'from':(23.5,-3.5)},foreR=4.4,hand=(12.5,21),radii=(5.5,5,3.5),map='fistDiag',art='handDiag')),
 'parry':dict(helmet=(-1.2,.2,7),body=2.5,left=dict(elbow=(-19,8),hand=(-17,21),map='bag',art='handBag'),right=dict(elbow=(19,8),hand=(16.5,21),map='bag',art='handBag',flip=True)),
 'pinCover':dict(helmet=(-5,13),torso='torsoCrouch',left=dict(elbow=(-28,-6),hand=(-27,9),map='palm',art='handPalm',deg=70),right=dict(elbow=(24,2),hand=(27,13),map='palm',art='handPalm',deg=-70)),
 'proneAim':dict(size=(67,126),helmet=(2.5,38),torso='torsoProne',legs=dict(left=dict(hip=(-7,-8),knee=(-21,-23),foot=(-9,-46),toe=-1),right=dict(hip=(10,-8),knee=(12.5,-32),foot=(16,-53),toe='down')),
   left=dict(elbow=(-26,42),hand=(8.5,57),map='ball',art='handBall'),right=dict(elbow=(26,26),**{'from':(25.5,32)},foreR=4,hand=(12.5,37),map='wrap')),
}
def allposes(): d={k:soldier(v) for k,v in POSES.items()}; d['dead']=ART['dead']; return d
if __name__=='__main__':
    d=allposes(); W=Image.new('RGBA',(1500,1250),(66,70,60,255)); x=0
    for n in('idle','parry','pinCover'): im=d[n].resize((500,500),0); W.paste(im,(x,0),im); x+=500
    x=0
    for n in('proneAim','dead'): im=d[n]; im=im.resize((im.width*5,im.height*5),0); W.paste(im,(x,500),im); x+=450
    y=500; x=940
    for n in('head','torso','torsoCrouch','upperArmLeft','forearmLeft','thighRight','shinLeft','shinRight','bootDown','bootSide'):
        im=ART[n]; im=im.resize((im.width*5,im.height*5),0)
        if x+im.width>1500: x=940; y+=240
        W.paste(im,(x,y),im); x+=im.width+10
    W.convert('RGB').save('/tmp/c.png')
