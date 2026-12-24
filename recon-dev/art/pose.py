import vc, compose as C, math
from PIL import Image
W='/home/claude/mudandbloodrecon/Recon/assets/sprites/'
GUN={'svd':W+'top_vcSvd.png','pps':W+'top_vcPps43.png','xm':W+'top_xm177.png','m16':W+'top_m16_30.png','m60':W+'top_m60.png','mat':W+'top_vcMat49s.png','rpd':W+'top_vcRpd.png','mosin':W+'top_vcMosin.png','sks':W+'top_vcSks.png','ak':W+'top_ak47.png','mas':'/mnt/user-data/uploads/MudandBlood/mnb/sprites/top_mas36.png'}
P=dict(C.POSES)
P['aim']=dict(helmet=(.5,-.4,-1.2),body=44,left=dict(elbow=(-19.5,-17),hand=(-15.5,-2),radii=(7,7,2),map='grip',art='handGrip'),right=dict(elbow=(11,15.5),hand=(-8.5,18),radii=(6,5,4),map='fistStack',art='handStack'))
GA={'idle':(-1.1,2,0),'aim':(0,0,0),'proneAim':(0,-7.5,-30)}      # drawFiles.lua: angle, xAdjust, yAdjust
def pose(A,q,gun=None):
    C.ART.update(A); C.BOX['head']=vc.BOX['head']; im=C.soldier(P[q]); o=Image.new('RGBA',(200,300)); 
    if gun and q in GA:                                             # drawn by the game under him, at twice his scale
        a,xa,ya=GA[q]; g=Image.open(GUN[gun]).convert('RGBA'); c,s=math.cos(a),math.sin(a)
        # out px -> gun px: q = R(-a)*(p-centre)/2 + pivot
        px,py=g.width/2+xa,g.height/2+ya
        o=g.transform(o.size,Image.AFFINE,(c/2,s/2,px-(c*100+s*150)/2,-s/2,c/2,py-(-s*100+c*150)/2),Image.NEAREST if a==0 else Image.BILINEAR)
    o.alpha_composite(im,(100-im.width//2,150-im.height//2)); return o
