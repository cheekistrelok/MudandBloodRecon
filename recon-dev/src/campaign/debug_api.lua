--@export (none)
-- ---------------------------------------------------------------------------
-- ReconDebug: a small global table for debug tools (Cheeki's F7 debug menu,
-- Recon patch v1.7.5: its Recon page). Main menu only: profile() is nil
-- during a mission. Changes are kept by Recon's own save (campaign/save.lua).
-- ---------------------------------------------------------------------------
local D = { version = '0.48.1' }

function D.profile()
  if session then return nil end
  local p = currentPlayer()
  return type(p) == 'table' and p or nil
end
function D.intel(p) return math.floor(num(p.reconIntel, 50)) end
function D.addIntel(p, n) p.reconIntel = num(p.reconIntel, 50) + num(n, 0) end
function D.heat(p) return clamp(math.floor(num(p.reconHeat, 0)), 0, 100) end
function D.addHeat(p, n) p.reconHeat = clamp(num(p.reconHeat, 0) + num(n, 0), 0, 100) end
function D.rank(p) return squad.career(p).rank end
function D.rankName(r) return squad.MEMO.rankName(r) end
-- the career rank, with XP at the start of that rank (no promotion memo);
-- the armory and pistols follow it
function D.setRank(p, r)
  local c = squad.career(p)
  r = clamp(math.floor(num(r, 1)), 1, 13)
  c.rank = r
  local xp = 0
  if r > 1 and type(nextLevel) == 'function' then
    local ok, v = pcall(nextLevel, r - 1)
    if ok and type(v) == 'number' then xp = v end
  end
  c.xp = xp
  if type(squad.syncWeapons) == 'function' then pcall(squad.syncWeapons, p) end
  log('Debug: career rank set to ' .. D.rankName(r) .. '.')
end

function D.spawnVehicle(kind,x,y)
  if not session or not squad.BTR then return false,'Start a Recon patrol first.' end
  if kind~='btr152' and kind~='zil151' and kind~='zil151dshk' then
    return false,'Unknown Recon carrier.'
  end
  return squad.BTR.debugSpawn(currentPlayer(),kind,x,y)
end

rawset(_G, 'ReconDebug', D)
