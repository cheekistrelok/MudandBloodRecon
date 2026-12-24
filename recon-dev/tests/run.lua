-- Run from recon-dev with LuaJIT 2.1.
love = {run=function() end, math={random=math.random}, graphics={}, timer={getTime=os.clock}}
local function contents(path)
  local f = assert(io.open(path, 'rb'))
  local s = f:read('*a')
  f:close()
  return s
end
local result = assert(loadstring(contents('../Recon/recon.lua') .. string.char(10)
  .. contents('tests/infantry.lua') .. string.char(10) .. contents('tests/uniforms.lua') .. string.char(10) .. contents('tests/enemy_tracks.lua') .. string.char(10) .. contents('tests/hud.lua') .. string.char(10) .. contents('tests/intel.lua') .. string.char(10) .. contents('tests/situation.lua') .. string.char(10) .. contents('tests/fast_air.lua') .. string.char(10) .. contents('tests/spot.lua'), '@Recon'))()
print(result)
return result
