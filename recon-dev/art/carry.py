# Fireman's carry, from the Ranger kits: UNIT=ra python3 carry.py
import vc,compose as C,pose,math,pickle,os,sys
from PIL import Image
import numpy as np
from paint import P
B=vc.BOX; NM=[n for n in B if not n.startswith('_')]
def load(pre,v):
    a=vc.art(v)
    for n in NM: C.ART[pre+n]=a[n]; C.BOX[pre+n]=list(B[n])
def bandage():                                                       # a field dressing: gauze pad with its tails wound round him
    p=P(15,33); m=p.poly([(4,1.5),(9.4,1.5),(10.6,31),(5.2,31.4)],.6); p.put(m,'cfc5a4',ow=1.1,oc='4f4b3c',rim=.25,depth=2)
    for k in range(9): p.line([(3.6,3+k*3.4),(11,4.4+k*3.4)],.6,'9d9476',m)
    q=p.poly([(2.6,11),(11.6,10),(12.6,20.6),(3.4,21.6)],1.4); p.put(q,'d9d0b2',ow=1,oc='4f4b3c',rim=.2,depth=2)
    for x,y,a,b,t in((7,15,3.2,2.4,30),(9.2,17.4,2.4,1.7,-20),(5.6,18,1.7,1.3,0)): z=p.ell(x,y,a,b,t)&q; p.c[z]=vc.hx('8a3327')
    z=p.ell(7.4,15.6,1.8,1.3,20)&q; p.c[z]=vc.hx('6e241c'); return p.out()
C.ART['wrap']=bandage(); C.BOX['wrap']=[0,0,15,33,7.5,16]
CAS=dict(vc.RA['e'],pack=None,bag=None,medic=None,web=0,head='crop',hair='6b4a2c',sleeve='rolled',belt='canvas')
def carrier(v): return dict(v,pack=None,radio=None,ruck=None,bag=None,scroll=0)
# frame: sway of the whole load, the free (rifle) arm, the stride of the boots
F={'idle':  dict(sw=0,gun=((-23.5,4),(-11,9),'handSide',0),hang=0),
   'moving':dict(sw=2.6,gun=((-23.5,4.6),(-11,9),'handSide',0),hang=2.2,step=1),
   'moving2':dict(sw=-2.6,gun=((-23.5,3.4),(-11,9),'handSide',0),hang=-2,step=-1),
   'aim':   dict(sw=-1,gun=((-20.5,11),(-8.5,16),'handStack',0),hang=.6)}
def draw(f):
    q=F[f]; c=C.C(128,128); a=math.radians(q['sw']); h=q['hang']
    R=lambda x,y:(x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a))
    up=lambda pre,s,A,E,H,r=(6,5,3.5):(c.sleeve(pre+'upperArm'+s,A,E,r[0]/6,r[1]/5,False),c.sleeve(pre+'forearm'+s,E,H,r[1]/5,r[2]/3.5,True))
    if q.get('step'):                                                # his boots, striding out from under him
        k=q['step']; c.piece('A:bootDown',*((17.5,21) if k>0 else (-4,17)),0,-1 if k>0 else 1)
    # the Ranger: arms first, then his shoulders
    e,hd,art,deg=q['gun']; up('A:','Left',(-18.5,-7.4),e,hd)
    up('A:','Right',(17.4,-7.1),(24.5,8),(11.5,17.5))
    c.piece('A:torso',0,0,q['sw']*.5)
    # the casualty, face down across the shoulders: legs over the left one
    for s,hip,knee,foot in(('Left',(20,-16),(34,-9+h*.4),(35,8+h)),('Right',(19,-8),(29.5,0+h*.4),(28.5,15+h))):
        hip=R(*hip); c.limb('B:thigh'+s,hip,knee); c.limb('B:shin'+s,knee,foot); c.piece('B:bootDown',*foot,math.degrees(math.atan2(foot[1]-knee[1],foot[0]-knee[0]))-90+14,-1 if s=='Right' else 1)
    up('B:','Left',R(-19,-17),(-36.5,1+h*.3),(-31.5,19-h),(5.6,4.8,3.4)); c.piece('B:handOpen',-31.2,19.6-h,-14,1)   # the arm that hangs loose
    up('B:','Right',R(-13,-5),(-3,10),(6.5,18.5),(5.4,4.8,3.4)); c.piece('B:handGrip',5.2,20.2,34)                                          # the wrist he holds
    x,y=R(-21.5,-12); c.piece('B:torsoProne',x,y,90+q['sw'],.74,.86)
    x,y=R(3,-15); c.piece('wrap',x,y,6+q['sw'],1,.74)
    x,y=R(-29.5,-11); c.piece('B:head',x,y,62+q['sw'])
    # his arm locked over the legs, the hand closed on the wrist; then his own head
    c.sleeve('A:forearmRight',(24.5,8),(12.5,17),5/5,3.6/3.5,False); c.piece('A:handFist',11.4,17,66)
    c.piece('A:head',1.2,3.4,q['sw']*-.6-2)
    c.piece('A:'+art,*hd,deg)
    return c.out()
def gunned(im,f,gun):
    o=Image.new('RGBA',(200,300)); a,xa,ya=pose.GA['aim' if f=='aim' else 'idle']; g=Image.open(pose.GUN[gun]).convert('RGBA'); k,s=math.cos(a),math.sin(a); px,py=g.width/2+xa,g.height/2+ya
    o=g.transform(o.size,Image.AFFINE,(k/2,s/2,px-(k*100+s*150)/2,-s/2,k/2,py-(-s*100+k*150)/2),Image.NEAREST if a==0 else Image.BILINEAR); o.alpha_composite(im,(36,86)); return o
if __name__=='__main__':
    load('B:',CAS); ks=sys.argv[1] if len(sys.argv)>1 else 'abcdef'; R={}
    for k in ks:
        load('A:',carrier(vc.RA[k])); R[k]={f:draw(f) for f in F}
    pickle.dump(R,open('carry.pkl','wb'))
    W=Image.new('RGB',(4*500,len(ks)*480),(80,88,60))
    for j,k in enumerate(ks):
        for i,f in enumerate(F): im=gunned(R[k][f],f,dict(zip('abcdef',['xm','xm','ak','m60','m16','m16']))[k]).crop((40,95,165,215)); im=im.resize((500,480),0); W.paste(im,(i*500,j*480),im)
    W.save('/tmp/vc/k.png')
