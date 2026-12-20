--@export TAG, oldRun, VANILLA_H, SECTORS, ROW_NAMES, MENU_BTN, PX, MAP, INK, INK_GREEN, R, RADIO, WEATHER, REPORT, CLOCK, squad, session, initializing, pendingStart, pendingLeave, hudShifted, savedScreeny, captured, fonts, blankImage, message, messageTimer, sheetImage, silentSource, lastTapKey, lastTapTime


TAG = '[Recon]'
oldRun = love.run

VANILLA_H = 720
SECTORS = 5
ROW_NAMES = { 'A', 'B', 'C', 'D', 'E' }

-- Menu button (screen coordinates, top-left corner of the main menu)
MENU_BTN = { x = 25, y = 20, w = 190, h = 44, label = 'Recon test' }

-- Map panel (screen coordinates, left side of the screen)
-- Every measurement is a multiple of PX: the paper sheet is generated at
-- 1/PX resolution and scaled up with nearest filtering (vanilla pixel look).
PX = 4
MAP = { px = 12, py = 66, pw = 536, ph = 588, ml = 40, mt = 64, size = 480 }
MAP.gx, MAP.gy = MAP.px + MAP.ml, MAP.py + MAP.mt
INK = { 0.13, 0.13, 0.10 }
INK_GREEN = { 0.14, 0.30, 0.13 }

R = { mapW = 12600, mapH = 12600, mapOpen = false, rivers = {}, LZR = 320 }   -- LZR: room a helicopter needs to land
RADIO, WEATHER, REPORT, CLOCK = {}, {}, {}, {}   -- in-mission radio, weather, after-action report, clock (filled in further down)
squad = {}               -- squad folder, roster and stats (filled in further down)
session = nil            -- non-nil while the Recon test field is running
initializing = false     -- true while newProfile builds the field
pendingStart, pendingLeave = false, false
hudShifted, savedScreeny = false, 0
captured = {}            -- mouse buttons whose press we swallowed
fonts = {}
blankImage = nil
message, messageTimer = nil, 0
sheetImage = nil
silentSource = nil
lastTapKey, lastTapTime = nil, 0

