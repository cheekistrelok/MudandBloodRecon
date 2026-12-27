# Python 2.7, run from reconreleases with the game's lua51.dll and love.dll
import os,re,sys,zipfile,shutil
root='MudandBloodRecon/Recon/'
s=open(root+'recon.lua','rb').read()
lines=open('../mnb/main.lua','rb').read().splitlines()
sprites=set(os.path.splitext(f)[0] for f in os.listdir(root+'assets/sprites'))
available=set(sprites)
paths={}
for i,l in enumerate(lines):
 m=re.match(r'\s*(\w+|_G\[[^\]]+\])\s*=\s*love\.graphics\.newImage\s*\((.*)',l)
 if not m: continue
 key,path=m.groups()
 bounds=re.findall(r'for\s+(\w+)\s*=\s*(\d+)\s*,\s*(\d+)', '\n'.join(lines[max(0,i-12):i]))
 if key.startswith('_G['):
  if '..' in key and not bounds:continue
  var,a,b=bounds[-1] if bounds else ('z','1','1')
  for j in range(int(a),int(b)+1):
   def expand(t):return re.sub(r'["\s]','',re.sub(r'\.\.\s*'+var+r'\s*\.\.',str(j),re.sub(r'\.\.\s*'+var+r'\s*$',str(j),t.strip())))
   name=expand(key[3:-1])
   available.add(name);paths[name]=expand(path.split(')')[0])
 else:available.add(key);paths[key]=path
allfiles=set(os.path.splitext(f)[0] for f in os.listdir('../mnb/sprites'))
tokens=set(re.findall(r"""['"](\w+)['"]""",s))
import ctypes as c
lib=c.CDLL(os.path.abspath('../lua51.dll'))
ptr=c.c_void_p
lib.luaL_newstate.restype=ptr
lib.lua_tolstring.restype=c.c_char_p
def run(code):
 L=ptr(lib.luaL_newstate());lib.luaL_openlibs(L)
 err=lib.luaL_loadstring(L,code) or lib.lua_pcall(L,0,1,0)
 msg=lib.lua_tolstring(L,-1,None)
 lib.lua_close(L)
 if err:raise Exception(msg)
 print msg

import json
keys=dict((k,'reconreleases/'+root+'assets/sprites/'+k+'.png') for k in sprites)
for k,v in paths.items():
 path=v.split(')')[0].strip().strip('"')
 if k in tokens or k in 'potatoPot1_post antena_destroyed camNet_roof camNet_destroyed barrelDebris5 crate2_destroyed'.split() or re.match(r'^(?:rain|trenchProp|mudSpot|dirt|spark|flame|blackSmokeBall|muzzleFlash|playerRank)\d+$|^(?:top|side)_',k):
  if os.path.isfile('../mnb/'+path):keys.setdefault(k,'mnb/'+path)
for prefix,count in [('reconHuey_dust',30),('reconHuey_rotor',12),('reconRank',6),('rain',16),('muzzleFlash',5),('trenchProp',27),('spark',3),('blackSmokeBall',3),('flame',7)]:
 for i in range(1,count+1):assert prefix+str(i) in keys,prefix+str(i)
for key in 'sandBagWall sandbags generator chair1 chair2 barrel1 barrel2 crateAmmo stretcher tentage commandTable garbonzomc2 sandbags_dead sandBagWall_dead'.split():assert 'reconFB_'+key in keys
for i in range(1,8):assert 'reconVC'+str(i)+'Stand' in keys
for men,looks in [('lf',1),('rf',1),('mf',1),('nva',1),('cl',1),('co',1),('sn',1)]:
 for i in range(1,looks+1):assert 'reconMen_'+men+str(i) in keys
for key in 'reconMen_ranger reconPistolShoot reconCarry_idle reconCarry_aim reconCarry_moving reconCarry_moving2'.split():assert key in keys
print 'decoding',len(keys),len(sprites)
os.chdir('..')
run("""assert(package.loadlib('./love.dll','luaopen_love'))()
require('love.filesystem')
love.filesystem.init('mnb.exe')
love.filesystem.setSource('mnb')
require('love.image')
love.math={random=math.random} love.timer={getTime=os.clock} love.graphics={} love.audio={}
local registry={}
local function load(k,path)
 local file=assert(io.open(path,'rb'))
 local bytes=file:read('*a') file:close()
 local img=love.image.newImageData(love.filesystem.newFileData(bytes,path))
 assert(img:getWidth()>0 and img:getHeight()>0,k)
 registry[k]=img
end
""" + '\n'.join('load(%s,%s)'%(json.dumps(k),json.dumps(v)) for k,v in keys.items())+"""
return assert(loadfile('reconreleases/MudandBloodRecon/recon-dev/tests/sprites.lua'))(registry)""")