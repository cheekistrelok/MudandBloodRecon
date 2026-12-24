# New top-down SVD for Recon (muzzle down, like the game's own guns): python3 svd.py
import math
from PIL import Image,ImageDraw,ImageFont
S='/home/claude/mudandbloodrecon/Recon/assets/sprites/'; G='/tmp/src/mnb/sprites/'; O='/mnt/user-data/outputs/Recon SVD/'
C={'#':'111112','L':'c07a2e','W':'a8641f','D':'7c4513','d':'4f2c10','S':'a4a9ad','s':'7b8186','g':'565b60','k':'33363a','b':'22242a','c':'8fc0cc','v':'2c1a0c'}
A='''
..###..
.#LWD#.
.#LWD#.
.#LvD#.
.#LvD#.
.#LvD#.
.#LWD#.
.#bkb#.
.#bkb#.
.#LWD#.
.##d##.
.##k##.
.#kcb#.
.#kgb#.
.##k##.
.#sgk#.
##sgk#.
#ksgkk#
#ksgkk#
##sgk#.
.##k##.
.#gsk#.
.#kgb#.
.#kgb#.
.##k##.
.#LWD#.
.#LWD#.
.#vWv#.
.#LWD#.
.#vWv#.
.#LWD#.
.#vWv#.
.#LWD#.
.#dDd#.
..#s#..
..#g#..
..#s#..
..#s#..
..#g#..
..#g#..
..#g#..
.#ksk#.
..#g#..
..#s#..
..#k#..
..#g#..
'''.strip().split('\n')
assert len(A)==46 and all(len(r)==7 for r in A),(len(A),[i for i,r in enumerate(A) if len(r)!=7])
N=Image.new('RGBA',(100,100))
for y,r in enumerate(A):
    for x,q in enumerate(r):
        if q!='.': N.putpixel((43+x,33+y),tuple(int(C[q][i:i+2],16) for i in(0,2,4))+(255,))
N.save(O+'top_vcSvd.png')
if __name__=='__main__':
    import re
    src=open('/home/claude/mudandbloodrecon/recon-dev/src/field/uniforms.lua').read(); b=src[src.index('MEN.VC'):src.index('MEN.RANGER')]
    LV={m[0]:tuple(map(int,m[1:])) for m in re.findall(r'(\w+)=\{(\d+),(\d+),(\d+),(\d+)\}',b)}
    fr=lambda n,s:(lambda x,y,w,h:Image.open(S+f'reconMen_{n}.png').crop((x,y,x+w,y+h)))(*LV[s])
    F=lambda s,bd=0:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans'+('-Bold' if bd else '')+'.ttf',s)
    W=Image.new('RGB',(1200,1330),(27,27,25)); d=ImageDraw.Draw(W); d.text((40,28),'SVD, TOP VIEW',font=F(38,1),fill=(240,236,224))
    P=Image.new('RGBA',(1120,560),(80,88,60,255)); q=ImageDraw.Draw(P); old=Image.open(S+'top_vcSvd.png').convert('RGBA')
    for i,(l,im) in enumerate((('old',old),('new',N),('AK-47',Image.open(S+'top_ak47.png')),('SKS',Image.open(S+'top_vcSks.png')),('Mosin',Image.open(S+'top_vcMosin.png')),('K98 (vanilla)',Image.open(G+'top_k98.png')),('scoped K98 (vanilla)',Image.open(G+'top_scopedK98.png')))):
        c=im.convert('RGBA').crop((35,30,55,86)).resize((180,504),0); P.alpha_composite(c,(i*158-10,16)); q.text((80+i*158,530),l,font=F(14),fill=(240,236,224),anchor='ma')
    W.paste(P.convert('RGB'),(40,90))
    def scene(Z,w,h,items):
        f=Image.new('RGBA',(w,h),(80,88,60,255))
        def dr(im,x,y,rot,sc,ox=None,oy=None,sh=0):
            ox=im.width/2 if ox is None else ox; oy=im.height/2 if oy is None else oy; c,s=math.cos(rot),math.sin(rot); k=1/(sc*Z); X,Y=x*Z,y*Z
            o=im.transform(f.size,Image.AFFINE,(c*k,s*k,ox-(c*X+s*Y)*k,-s*k,c*k,oy-(-s*X+c*Y)*k),Image.BILINEAR)
            if sh: a=o.getchannel('A').point(lambda v:v*100//255); o=Image.new('RGBA',f.size); o.putalpha(a)
            f.alpha_composite(o)
        for n,st,x,y,g in items:
            b=fr(n,st); dr(b,x+2,y+2,0,.5,sh=1)
            if st=='flat': dr(g,x,y+15,math.pi/2,1,46.5,56.5)
            else: a,xa,ya={'idle':(-1.1,2,0),'aim':(0,0,0),'proneAim':(0,-7.5,-30)}[st]; dr(g,x,y,a,1,g.width/2+xa,g.height/2+ya)
            dr(b,x,y,0,.5)
        return f.convert('RGB')
    I=[('sn1','aim',35,48,old)]+[(n,s,x,y,N) for n,s,x,y in(('sn1','aim',85,48),('sn2','idle',138,48),('sn3','proneAim',192,45),('sn1','flat',246,55))]
    W.paste(scene(4,1120,440,I),(40,690)); d.text((180,1138),'old',font=F(14),fill=(240,236,224),anchor='ma'); d.text((700,1138),'new: aiming, standing, prone, pinned',font=F(14),fill=(240,236,224),anchor='ma')
    W.paste(scene(1,1120,110,[(n,s,60+i*70,y-8 if s=='aim' else y,N if i else old) for i,(n,s,x,y,g) in enumerate(I)]),(40,1180)); d.text((40,1298),'At game size (old first)',font=F(14),fill=(240,236,224))
    W.save('/mnt/user-data/outputs/Recon SVD top sheet.png')
