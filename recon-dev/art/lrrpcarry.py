# The user's Ranger carrying a wounded Ranger, from the pieces of lrrp_parts.png: WHO=lrrp python3 lrrpcarry.py
from userhand import *
def cutout(name,poly,px,py):                                        # a piece cut out of the front view
    d=C.ART['dead']; k=8; m=Image.new('L',(d.width*k,d.height*k)); ImageDraw.Draw(m).polygon([(x*k,y*k) for x,y in poly],fill=255); m=np.array(m.resize(d.size,Image.BOX)); a=np.array(d); a[...,3]=np.minimum(a[...,3],m); C.ART[name]=Image.fromarray(a); C.BOX[name]=[0,0,d.width,d.height,px,py]
cutout('chest',[(31,25),(39,24),(43,27),(48,27),(52,24.5),(60,26.5),(61,46),(65.5,48),(65.5,62),(61,67.5),(28,66),(27,60),(27,50),(31,46.5),(30.5,34)],45,45)
cutout('face',[(28,-1),(57,-1),(57,12),(53,27),(41,28),(33,20),(28,16)],43,20)
def limbs(c):
    up=lambda s,A,E,H,r=(6,5,3.5):(c.sleeve('upperArm'+s,A,E,r[0]/6,r[1]/5,False),c.sleeve('forearm'+s,E,H,r[1]/5,r[2]/3.5,True))
    def leg(s,hip,knee,foot,t=0,k=.9): c.limb('thigh'+s,hip,knee); d=math.dist(knee,foot); c.limb('shin'+s,knee,foot); c.piece('bootDown',*foot,math.degrees(math.atan2(foot[1]-knee[1],foot[0]-knee[0]))-90+t,(-1 if s=='Right' else 1)*k,k)
    return up,leg
F={'idle':dict(),'moving':dict(sw=2.4,hang=2.4,step=1),'moving2':dict(sw=-2.4,hang=-2.4,step=-1),'aim':dict(sw=-1,hang=.6)}
def shoulders(f):
    q=F[f]; sw,h=q.get('sw',0),q.get('hang',0); c=C.C(128,128); up,leg=limbs(c); a=math.radians(sw); R=lambda x,y:(x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a))
    if q.get('step'): k=q['step']; c.piece('bootDown',*((13,20) if k>0 else (-7,18)),0,-1 if k>0 else 1)
    e,hd,art=((-20.5,11),(-8.5,16),'handStack') if f=='aim' else ((-23.5,4+h*.25),(-11,9),'handSide')
    up('Left',(-18.5,-7.4),e,hd); up('Right',(17.4,-7.1),(28,5),(24,-8)); c.piece('torso',0,0,sw*.4)
    arm2=lambda: (up('Right',R(-20,-25),R(-31,-31),(-40,-24-h*.6),(5.2,4.6,3.3)),c.piece('handOpen',-41,-23.4-h*.6,70,-1))
    arm2()                                                                                                      # one arm trailing behind
    leg('Left',R(15,-23),(37,-21+h*.3),(47,-4+h),6,.78); leg('Right',R(15,-12),(34,-6+h*.4),(38,14+h),6,.78)    # legs over his left shoulder
    up('Left',R(-21,-7),(-35,3+h*.3),(-34,20-h),(5.4,4.6,3.4)); c.piece('handOpen',-34,21-h,-6,1)               # the other hanging in front
    c.piece('chest',*R(-4,-15.5),-90+sw,.92,.94); c.piece('face',*R(-28.5,-15),-74+sw,.9,.9)
    c.sleeve('forearmRight',(27,3),(22,-13),1,1,False); c.piece('handFist',21.6,-14.6,150)                      # his arm locked over the legs
    c.piece('head',1.5,5,sw*-.6-2); c.piece(art,*hd,0); return c.out()
def cradle(f):
    q=F[f]; sw,h=q.get('sw',0),q.get('hang',0); c=C.C(128,128); up,leg=limbs(c)
    if q.get('step'): k=q['step']; c.piece('bootDown',*((9,-20) if k>0 else (-9,-20)),0,-1 if k>0 else 1)
    up('Left',(-18.5,-7.4),(-25,6),(-17,22)); up('Right',(17.4,-7.1),(26,8),(23,24)); c.piece('torso',0,-1,0)
    leg('Left',(13,13),(33,10+h*.3),(42,26+h),6,.78); leg('Right',(13,24),(31,24+h*.3),(35,42+h),6,.78)
    up('Left',(-18,28),(-22,39),(-18,49-h*.6),(5.2,4.6,3.4)); c.piece('handOpen',-17.8,50-h*.6,0,1)
    c.piece('chest',-4,19,-90+sw*.4,.92,.94); c.piece('face',-28.5,18.5,-80+sw*.5,.9,.9)
    c.sleeve('upperArmRight',(-18,11),(-3,12),5.2/6,.9,False); c.sleeve('forearmRight',(-3,12),(5,20),.9,.9,True); c.piece('handGrip',6,21.4,-30)
    c.sleeve('forearmRight',(26,8),(23,24),1,1,False); c.piece('handFist',22.6,27,10); c.piece('head',0,0,0); return c.out()
def gunned(im,f):
    o=Image.new('RGBA',(200,300)); a,xa,ya=GA['aim' if f=='aim' else 'idle']; g=Image.open(S+G['m16']+'.png').convert('RGBA'); k,s=math.cos(a),math.sin(a); px,py=g.width/2+xa,g.height/2+ya
    o=g.transform(o.size,Image.AFFINE,(k/2,s/2,px-(k*100+s*150)/2,-s/2,k/2,py-(-s*100+k*150)/2),Image.NEAREST if a==0 else Image.BILINEAR); o.alpha_composite(im,(36,86)); return o
if __name__=='__main__':
    W=Image.new('RGB',(2000,1000),(80,88,60))
    for j,fn in enumerate((shoulders,cradle)):
        for i,f in enumerate(F):
            im=gunned(fn(f),f) if fn is shoulders else Image.new('RGBA',(200,300))
            if fn is cradle: im.alpha_composite(fn(f),(36,86))
            im=im.crop((38,85,163,210)).resize((500,500),0); W.paste(im,(i*500,j*500),im)
    W.save('k.png')
