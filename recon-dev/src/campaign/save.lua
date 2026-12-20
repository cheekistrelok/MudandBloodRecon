--@export (none)
-- ---------------------------------------------------------------------------
-- Recon's own save file
--
-- Everything Recon keeps (the profile fields named recon*: career, roster,
-- memos, board, heat, intel, kill cards, unlocks ...) is saved to
-- reconSave.lua in the game's save folder, written with the game's own
-- serializer (includes/ser), and no longer goes into the game's saves
-- (saveMNB3.lua, saveMNB2.lua, backUp.lua): those are written without it.
-- The first save of each launch first copies the old file to
-- reconSave_backup.lua.
--
-- In the game, the Recon fields still sit on the profile table (player) as
-- before, so the rest of the mod is unchanged: they are put on it when the
-- game loads or reloads a profile, and gathered from it to save. They are
-- shared by every vanilla profile (Campaign and MnB2 alike).
--
-- Older saves: if there is no reconSave.lua yet, the Recon fields found in
-- the loaded game save are taken over (and saved to the new file at once).
-- ---------------------------------------------------------------------------
squad.SAVE = { FILE = 'reconSave.lua', BACKUP = 'reconSave_backup.lua', EVERY = 5,
  data = nil, bound = nil, last = nil, t = 0, backedUp = false }
local S = squad.SAVE

local function isReconKey(k) return type(k) == 'string' and k:sub(1, 5) == 'recon' end

function S.serializer()
  if S.ser == nil then
    local ok, f = pcall(require, 'includes/ser')
    S.ser = (ok and type(f) == 'function') and f or false
    if not S.ser then log('Recon save: the game serializer was not found (' .. tostring(f) .. ').') end
  end
  return S.ser or nil
end

function S.write(name, text)
  local w = S.rawWrite or love.filesystem.write
  local ok, res = pcall(w, name, text)
  return ok and res ~= false
end

-- the profile that is really the player's (during a mission: the one put aside)
function S.target()
  if session and type(session.profile) == 'table' then return session.profile end
  return currentPlayer()
end

-- the Recon fields of a profile, as a new table (same values)
function S.gather(p)
  local t = {}
  for k, v in pairs(p) do if isReconKey(k) then t[k] = v end end
  return t
end

function S.load()
  S.data = {}
  if love.filesystem.getInfo(S.FILE) then
    local ok, t = pcall(function() return love.filesystem.load(S.FILE)() end)
    if ok and type(t) == 'table' then
      for k, v in pairs(t) do if isReconKey(k) then S.data[k] = v end end
      S.loaded = true
      log('Recon save loaded (' .. S.FILE .. ').')
    else
      -- unreadable: keep it as it is (a backup is made before it is replaced)
      log('Recon save could not be read: ' .. tostring(t) .. '. Using the game save.')
    end
  end
end

-- each frame: the Recon fields on the current profile; a reloaded or
-- swapped profile gets them again
function S.sync()
  local p = S.target()
  if type(p) ~= 'table' then return end
  if not S.data then
    S.load()
    if not S.loaded then
      S.data = S.gather(p)                       -- first run: take them from the game save
      S.migrate = true
      log('Recon save: taking over the Recon fields of the game save.')
    end
  end
  if p == S.bound then return end
  local old = S.bound
  if type(old) == 'table' then S.data = S.gather(old) end   -- (empty after a profile reset)
  for k in pairs(S.gather(p)) do p[k] = nil end  -- leftovers of the game save: the Recon save wins
  for k, v in pairs(S.data) do p[k] = v end
  for _, d in ipairs(p.reconRoster or {}) do
    skillTable(d)
    statTable(d)
  end
  S.bound = p
  if S.migrate then S.migrate = nil S.save('first save') end
end

function S.text()
  local p = S.target()
  local ser = S.serializer()
  if type(p) ~= 'table' or not ser or p ~= S.bound then return nil end
  S.data = S.gather(p)
  local ok, text = pcall(ser, S.data)
  if not ok then log('Recon save: could not serialize: ' .. tostring(text)) return nil end
  return text
end

-- writes reconSave.lua if anything changed; true when the file is up to date
function S.save(why)
  local text = S.text()
  if not text then return false end
  if text == S.last then return true end
  if not S.backedUp then
    S.backedUp = true
    if love.filesystem.getInfo(S.FILE) then
      local okR, old = pcall(love.filesystem.read, S.FILE)
      if okR and type(old) == 'string' then S.write(S.BACKUP, old) end
    end
  end
  if not S.write(S.FILE, text) then
    log('Recon save: could not write ' .. S.FILE .. '.')
    return false
  end
  S.last = text
  if why then log('Recon saved (' .. why .. ').') end
  return true
end

function S.tick(dt)
  S.sync()
  if session then return end                    -- saved when the mission is over
  S.t = S.t + (dt or 0)
  if S.t >= S.EVERY then
    S.t = 0
    S.save()
  end
end

-- the game writes one of its saves (text = what it is writing): Recon's own
-- file first, then the game's without the Recon fields
function S.gameSave(filename, text)
  local p = currentPlayer()
  if session or type(p) ~= 'table' or p ~= S.bound or not S.save('with the game save') then return text end
  local keys = S.gather(p)
  if next(keys) == nil then return text end
  local ser = S.serializer()
  for k in pairs(keys) do p[k] = nil end
  local ok, clean = pcall(ser, p)
  for k, v in pairs(keys) do p[k] = v end
  if ok and type(clean) == 'string' then return clean end
  return text
end
