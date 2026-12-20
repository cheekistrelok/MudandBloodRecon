--@export M
-- ---------------------------------------------------------------------------
-- Memos (the old Recon flash game's memorandums): sheets of paper in the
-- memo box on the table, one more sheet behind for each memo waiting.
-- While a memo waits, the calendar can't be turned and no patrol can start.
-- Click the box to read the top memo and answer it.
-- Each memo comes from a random officer (rank Second Lieutenant to General,
-- a random name). Merit won or lost on a memo is the rank difference
-- between him and you (when you outrank him: a merit gain memo still gives
-- 1, a merit loss memo takes nothing).
-- Merit (career page): +1 a successful mission, -1 a failed one, and the
-- memos. It decides who gets another tour and keeps his men.
-- ---------------------------------------------------------------------------
squad.MEMO = { MORALE_DAYS = 5, AWAY_DAYS = 7, MORALE_COMPLY = -10, MORALE_CHANCE = 0.10, AWAY_CHANCE = 0.01 }
M = squad.MEMO

M.NAMES = { 'Rambo', 'Fridge', 'Edward', 'Lamb', 'Draper', 'King', 'Whitmer', 'West', 'Moncayo', 'Garcia', 'Davison',
  'Perkins', 'Bennett', 'Tucson', 'Francis', 'Clarke', 'Dwight', 'Walter', 'Harrison', 'Daniels', 'Jefferson', 'Norman',
  'Randall', 'Winters', 'Bannon', 'Lewis', 'Briggs', 'Goldberg', 'Smith', 'Lambert', 'Mores', 'Church', 'White',
  'Perez', 'Halls', 'Turesky', 'Cooper', 'Handley', 'Kellerman', 'Dolesman', 'Halsband', 'Dunbar', 'Lane', 'Lutes',
  'Doyle', 'Hawke', 'Sinclair', 'Johnson', 'Clark', 'Baxter', 'Turner', 'Jackson', 'Woo', 'Terence', 'Willis',
  'Wilson', 'Radjack', 'McCoy', 'Fidler', 'Sanchez', 'Burton', 'Winston', 'Leblanc', 'Ramirez', 'Ryker', 'Adams',
  'Akins', 'Anderson', 'Alvarez', 'Braun', 'Brown', 'Bullock', 'Childers', 'Cook', 'Cutter', 'Connor', 'Collins',
  'Duncan', 'Elliot', 'Ferry', 'Griffin', 'Harmon', 'Hoke', 'Horn', 'Hook', 'Hood', 'Kilbuck', 'Oligny', 'Valiquette',
  'Jacques', 'Spencer' }
M.UNITS = { 'Task Force HQ', 'S3 Operations', 'S2 Intelligence', 'MACV', '5th Special Forces Group',
  '75th Infantry (Ranger)', 'I Field Force', '1st Cavalry Division', 'Bien Hoa Air Base', 'Camp Command' }
M.RANKS = { [1] = 'Cadet', [2] = 'Second Lieutenant', [3] = 'First Lieutenant', [4] = 'Captain', [5] = 'Major',
  [6] = 'Lieutenant Colonel', [7] = 'Colonel', [8] = 'Brigadier General', [9] = 'Major General',
  [10] = 'Lieutenant General', [11] = 'General', [12] = 'General', [13] = 'General' }
function M.rankName(r) return M.RANKS[clamp(math.floor(num(r, 1)), 1, 13)] or 'Officer' end
function M.pick(list) return list[love.math.random(1, #list)] end

function M.sender(minR, maxR)
  local rnd = love.math.random
  return { rank = rnd(minR or 2, maxR or 11), name = string.char(64 + rnd(1, 26)) .. '. ' .. M.pick(M.NAMES),
    unit = M.pick(M.UNITS) }
end
function M.playerRank(p) return squad.career(p).rank end
function M.diff(p, m) return num(m.from.rank, 1) - M.playerRank(p) end
function M.gain(p, m) return math.max(1, M.diff(p, m)) end
function M.loss(p, m) return math.max(0, M.diff(p, m)) end
function M.merit(p) return math.floor(num(p.reconMerit, 0)) end
function M.addMerit(p, v) p.reconMerit = math.max(0, num(p.reconMerit, 0) + v) end   -- never below 0
function M.list(p)
  if type(p.reconMemos) ~= 'table' then p.reconMemos = {} end
  return p.reconMemos
end
function M.waiting(p) return p ~= nil and #M.list(p) > 0 end
function M.add(p, m)
  table.insert(M.list(p), m)
  log('Memo: ' .. tostring(m.kind))
end
function M.signed(n) return n >= 0 and ('+' .. n) or tostring(n) end

