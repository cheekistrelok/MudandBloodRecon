--@export layout
-- ---------------------------------------------------------------------------
-- Recon test session (a throwaway profile, same approach as the
-- Cheeki's Debug Menu test map, so the real profile is never touched)
-- ---------------------------------------------------------------------------
layout = {
  menuPage = 0, pause = 0, quitConfirm = 0, keyBoardShow = 0, showFaces = 1,
  selecting = false, dragingIcon = 0, mousePrompt = 0, mousePromptLock = 0, mousePrompter = 0, playerSkillNbr = 0,
  changeName = 0, grouping = 0, altMove = 0, buttoned = 0, activeButton = 0,
  specDisplay = 0, skillDisplay = 0, abilityDisplay = 0, mnb2MenuDisplay = 0,
  mouseOverId = -99, mouseOverId2 = -99, mouseOverIconId = 0, mouseDropIconId = 0,
  iconOn = 0, iconPosition = 0, trenchMouseOver = 0, focusTarget = -99, redText = 0, skillSpot = 0,
  mouseOverText = '', contextualText = '', mnb2MouseOver = '',
  xmomentum = 0, ymomentum = 0, screenShake = 0, screenShakeTimer = 0, screenShakeAltern = 0,
  butCpt = 1, soundCpt = 0, gameClock = 0, idleTimer = 0, tensionLoopPlaying = 0,
  musicFading = false, majorTimer = 0, specSoundSpam = 0, globalGib = 0,
  majorEvent = '', fluffClock = 0, spamTimer = 0, intensitySpam = 60,
  counterArtySpamTimer = 0, fireSpamTimer = 0, ironCrossSpam = 0,
  houseSpam = 0, trenchSpam = 0, panicSpam = 0, treeSpam = 0, healSpam = 0, frenchSpam = 0, goSpam = 0,
  breakSpam = 0, mortarSpam = 0, ditchSpam = 0, hedgeSpam = 0, sniperSpam = 0, quietSpam = 0,
  mineSpam = 0, tipSpam = 0, fjSpam = 0, ssSpam = 0, sbSpam = 0, zookSpam = 0, jagerSpam = 0,
  brandSpam = 0, gunnerSpam = 0, flamerSpam = 0, burnSpam = 0,
  optionTxt = 'Leave Recon', pause_optionTxt = 'Ends the mission. All deployed Rangers will be MIA.',
}

-- Map content tables emptied so the field starts blank.
