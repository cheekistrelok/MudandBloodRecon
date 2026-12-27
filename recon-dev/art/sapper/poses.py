# Convert the existing crew pose coordinates to a Lua table for LOVE.
import json,os
os.chdir(os.path.dirname(os.path.abspath(__file__)))
def lua(v):
    if isinstance(v,dict):
        return '{'+','.join('['+json.dumps(k)+']='+lua(v[k]) for k in sorted(v))+'}'
    if isinstance(v,list): return '{'+','.join(map(lua,v))+'}'
    return json.dumps(v)
with open('../crewposes.json') as f: poses=json.load(f)
with open('poses.lua','w') as f: f.write('return '+lua(poses))
