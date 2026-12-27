' story_save_test.bas -- Story mode save model (storylogic.bas, #559)
'
' The story_* keys of sss_settings.ini through the real SETTINGS_Parse / SETTINGS_Serialize$ and
' SETTINGS_LoadFile: a settings file without story keys is unchanged byte for byte, a full round
' trip, a missing file, corrupt values (no save, or the one dock dropped), clamping, the fallback
' when a saved dock no longer exists, the last-mode preference, the locked difficulty, and a
' snapshot reaching the file only once it is committed at launch.
'
' Build: ./tools/buildqb tests/story_save_test.bas
' Run:   builds/story_save_test   (from the repo root; exit 0 = all pass)

$CONSOLE:ONLY
OPTION _EXPLICIT
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/config/economy.ini':'CFGECONOMY'
$EMBED:'assets/config/upgrades.ini':'CFGUPGRADES'
$EMBED:'assets/config/abilities.ini':'CFGABILITIES'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

Const VERSION$ = "0.0.0-test"
Const BUILD_KIND$ = "dev"

Dim Shared DB_URL As String
Dim Shared DB_KEY As String
Function DBG_StateName$ (s As Integer) : DBG_StateName$ = "GS_TEST" : End Function

Sub DBG_MilestoneWrite (dbgMwLine As String) : End Sub
Sub DBG_Print (msg As String) : End Sub
Sub HTTP_Post (u As String, k As String, b As String, t As String) : End Sub
Sub HTTP_Get  (u As String, k As String, t As String) : End Sub
Function JSON_Obj$ (s As String) : JSON_Obj$ = "{" + s + "}" : End Function
Function JSON_S$   (k As String, v As String) : JSON_S$ = k + ":" + v : End Function
Function JSON_N$   (k As String, v As String) : JSON_N$ = k + ":" + v : End Function

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/sys/telemetry.bas'
'$INCLUDE:'../src/gameplay/credits.bas'
'$INCLUDE:'../src/gameplay/upgrades.bas'
'$INCLUDE:'../src/sys/storylogic.bas'
'$INCLUDE:'../src/sys/settingslogic.bas'
'$INCLUDE:'../src/sys/settingsio.bas'

Dim Shared tcPass As Integer, tcFail As Integer

Sub TC_Assert (condition As Integer, label As String)
    If condition Then
        Print "PASS  " + label
        tcPass = tcPass + 1
    Else
        Print "FAIL  " + label
        tcFail = tcFail + 1
    End If
End Sub

Function SS_Near% (ssA As Single, ssB As Single)
    SS_Near% = (Abs(ssA - ssB) < 0.0005)
End Function

' The non-story settings to fixed values, the story state to none.
Sub SS_Reset
    volMusic = 1 : volSfx = 0 : volSpeech = 1
    settingNarration = 1 : settingNarrSpeed = 2 : settingFullscreen = 0
    settingDifficulty = DLV_Default$ : highScore = 4200 : settingTutorialDone = -1
    telemPlayerID = "" : leaderboardPlayerID = "" : telemPlayerName = "ACE" : telemConsent = 0
    camF.angleLocked = 0
    E3D_KeyDefaults
    STORY_Clear
    storyLastMode = MODE_ARCADE
End Sub

' A live loadout, as the run would have it on arriving at a dock.
Sub SS_Loadout (ssCr As Long, ssSc As Long, ssFuel As Single, ssSh As Integer, ssLvl As Integer)
    Dim ssU As Integer
    credits = ssCr : score = ssSc : fuelLevel = ssFuel : lives = ssSh
    For ssU = 1 To UPG_COUNT
        upgLevel(ssU) = ssLvl
        If upgLevel(ssU) > upgMax(ssU) Then upgLevel(ssU) = upgMax(ssU)
    Next ssU
End Sub

Dim ssLf As String, ssText As String, ssBack As String, ssLegacy As String, ssOk As Integer, ssI As Integer
Dim ssMissing As String

ssLf = Chr$(10)

Print "=== story_save_test ==="
Print ""

cfgDifficulty = CFG_Parse$(_EMBEDDED$("CFGDIFFICULTY"))
TC_Assert DLV_Load% <> 0, "0.01  difficulty.ini loads " + dlvLoadErr
cfgEconomy = CFG_Parse$(_EMBEDDED$("CFGECONOMY"))
cfgUpgrades = CFG_Parse$(_EMBEDDED$("CFGUPGRADES"))
cfgAbilities = CFG_Parse$(_EMBEDDED$("CFGABILITIES"))
TC_Assert UPG_Load% <> 0, "0.02  upgrade tables load " + upgLoadErr
TC_Assert upgMax(UPG_FUEL) >= 1 And upgMax(UPG_SHIELD) >= 1, "0.03  fuel and shield upgrades have levels to clamp against"
Print ""

Print "--- 1. no story keys: the file is unchanged ---"
SS_Reset
ssLegacy = "music=1" + ssLf + "sfx=0" + ssLf + "speech=1" + ssLf + "narration=1" + ssLf
ssLegacy = ssLegacy + "narration_speed=2" + ssLf + "fullscreen=0" + ssLf + "difficulty=" + DLV_Default$ + ssLf
ssLegacy = ssLegacy + "highscore=4200" + ssLf + "tutorial_done=1" + ssLf + "player_name=ACE" + ssLf
ssLegacy = ssLegacy + E3D_BindsLines$
TC_Assert STORY_Lines$ = "", "1.01  no story and ARCADE: no story lines"
TC_Assert SETTINGS_Serialize$ = ssLegacy, "1.02  serialize writes exactly the pre-Story lines"
SS_Reset
SETTINGS_Parse ssLegacy
TC_Assert storyActive = 0 And STORY_Furthest% = 0 And storyLastMode = MODE_ARCADE, "1.03  a file without story keys loads as no save, ARCADE"
TC_Assert SETTINGS_Serialize$ = ssLegacy, "1.04  parse -> serialize of a pre-Story file is byte-identical"
TC_Assert InStr(SETTINGS_Serialize$, "story_") = 0, "1.05  no story_ key appears"
Print ""

Print "--- 2. round trip ---"
SS_Reset
STORY_New "hard"
STORY_BeginAttempt : STORY_BeginAttempt
STORY_AddDeath : STORY_AddDeath : STORY_AddDeath
SS_Loadout 1234, 56789, 87.5, 90, 1
STORY_Capture 1
TC_Assert STORY_Commit% <> 0, "2.01  commit of a held snapshot succeeds"
SS_Loadout 345, 99000, 120.25, 150, 2
STORY_Capture 2
ssOk = STORY_Commit%
storyLastMode = MODE_STORY
ssText = SETTINGS_Serialize$
TC_Assert InStr(ssText, "story_v=1" + ssLf) > 0, "2.02  story_v=1 written"
TC_Assert InStr(ssText, "story_difficulty=hard" + ssLf) > 0, "2.03  story_difficulty written"
TC_Assert InStr(ssText, "story_dock1=1234,56789,87.5,90,1,1,1,1,1,1,1,1,1,1,1" + ssLf) > 0, "2.04  story_dock1 line: credits,score,fuel,shields,11 upgrade levels"
TC_Assert InStr(ssText, "story_last_mode=story" + ssLf) > 0, "2.05  last mode written"
TC_Assert InStr(ssText, "story_v=") < InStr(ssText, "keys="), "2.06  story lines come before the bindings"

STORY_Clear : storyLastMode = MODE_ARCADE
SETTINGS_Parse ssText
TC_Assert storyActive <> 0 And storyDifficulty = "hard", "2.07  story and difficulty survive"
TC_Assert storyAttempts = 2 And storyDeaths = 3 And storyDone = 0, "2.08  attempts, deaths and done survive"
TC_Assert storyHas(1) <> 0 And storyHas(2) <> 0 And storyHas(3) = 0, "2.09  docks 1 and 2 saved, 3 not"
TC_Assert storyCredits(1) = 1234 And storyScore(1) = 56789 And SS_Near%(storyFuel(1), 87.5) And storyShields(1) = 90, "2.10  dock 1 loadout survives"
TC_Assert storyCredits(2) = 345 And storyScore(2) = 99000 And SS_Near%(storyFuel(2), 120.25) And storyShields(2) = 150, "2.11  dock 2 loadout survives"
ssOk = -1
For ssI = 1 To UPG_COUNT
    If storyUpg(2, ssI) <> upgLevel(ssI) Then ssOk = 0
Next ssI
TC_Assert ssOk, "2.12  dock 2 upgrade levels survive"
TC_Assert storyLastMode = MODE_STORY, "2.13  last mode survives"
TC_Assert STORY_Furthest% = 2, "2.14  furthest dock is 2"
ssBack = SETTINGS_Serialize$
TC_Assert ssBack = ssText, "2.15  serialize -> parse -> serialize is stable"
STORY_MarkDone
SETTINGS_Parse SETTINGS_Serialize$
TC_Assert storyDone <> 0, "2.16  story_done survives"
SETTINGS_Parse ssText
SS_Loadout 0, 0, 1, 1, 0
TC_Assert STORY_Apply%(1) <> 0, "2.17  apply dock 1"
TC_Assert credits = 1234 And score = 56789 And SS_Near%(fuelLevel, 87.5) And lives = 90, "2.18  apply restores credits, score, fuel and shields"
TC_Assert upgLevel(UPG_FUEL) = 1 And SS_Near%(fuelMax, upgFxA(UPG_FUEL, 1)), "2.19  apply restores upgrade levels and their effects"
TC_Assert STORY_Apply%(3) = 0 And credits = 1234, "2.20  apply of an unsaved dock does nothing"
Print ""

Print "--- 3. missing file ---"
SS_Reset
STORY_New "normal" : SS_Loadout 10, 10, 50, 50, 0 : STORY_Capture 1 : ssOk = STORY_Commit%
SETTINGS_Parse ssLegacy
TC_Assert storyActive = 0 And storyHas(1) = 0, "3.01  a parse starts empty: no story keys = no save"
ssMissing = "builds/story_save_test_missing.ini"
If _FileExists(ssMissing) Then Kill ssMissing
SS_Reset
SETTINGS_LoadFile ssMissing
TC_Assert storyActive = 0 And STORY_Furthest% = 0 And STORY_Lines$ = "", "3.02  no settings file: no save"
SETTINGS_Parse ""
TC_Assert storyActive = 0 And STORY_Furthest% = 0, "3.03  empty file: no save"
Print ""

Print "--- 4. corrupt values ---"
SS_Reset
SETTINGS_Parse "story_difficulty=normal" + ssLf + "story_dock1=1,2,3,4" + ssLf
TC_Assert storyActive = 0 And STORY_Furthest% = 0 And STORY_Lines$ = "", "4.01  no story_v: no save"
SETTINGS_Parse "story_v=2" + ssLf + "story_difficulty=normal" + ssLf + "story_dock1=1,2,3,4" + ssLf
TC_Assert storyActive = 0 And STORY_Furthest% = 0, "4.02  unknown story_v: no save"
SETTINGS_Parse "story_v=abc" + ssLf + "story_difficulty=normal" + ssLf
TC_Assert storyActive = 0, "4.03  non-numeric story_v: no save"
SETTINGS_Parse "story_v=1" + ssLf + "story_difficulty=insane" + ssLf + "story_dock1=1,2,3,4" + ssLf
TC_Assert storyActive = 0 And STORY_Furthest% = 0, "4.04  unknown difficulty: no save"
SETTINGS_Parse "story_v=1" + ssLf + "story_dock1=1,2,3,4" + ssLf
TC_Assert storyActive = 0, "4.05  missing difficulty: no save"
SETTINGS_Parse "story_v=1" + ssLf + "story_difficulty=easy" + ssLf
TC_Assert storyActive <> 0 And STORY_Furthest% = 0 And storyAttempts = 0, "4.06  a story with no dock cleared yet is still a story"
ssText = "story_v=1" + ssLf + "story_difficulty=normal" + ssLf
ssText = ssText + "story_dock1=100,200,50,60" + ssLf
ssText = ssText + "story_dock2=abc,200,50,60" + ssLf
ssText = ssText + "story_dock3=100,200,50" + ssLf
ssText = ssText + "story_dock4=" + ssLf
ssText = ssText + "story_dock5=100,,50,60" + ssLf
ssText = ssText + "story_dock0=1,2,3,4" + ssLf + "story_dock10=1,2,3,4" + ssLf + "story_dockx=1,2,3,4" + ssLf
ssText = ssText + "story_attempts=lots" + ssLf + "story_deaths=1e" + ssLf + "story_wat=9" + ssLf
SETTINGS_Parse ssText
TC_Assert storyActive <> 0 And storyHas(1) <> 0, "4.07  a good dock line next to bad ones is kept"
TC_Assert storyHas(2) = 0, "4.08  a non-numeric field drops that dock"
TC_Assert storyHas(3) = 0 And storyHas(4) = 0, "4.09  a truncated or empty dock line is dropped"
TC_Assert storyHas(5) = 0, "4.10  an empty field drops that dock"
TC_Assert STORY_Furthest% = 1, "4.11  dock0, dock10 and dockx are ignored"
TC_Assert storyAttempts = 0 And storyDeaths = 0, "4.12  non-numeric counts read as 0"
TC_Assert InStr(STORY_Lines$, "story_wat") = 0 And InStr(STORY_Lines$, "story_dock2") = 0, "4.13  dropped and unknown story keys are not written back"
TC_Assert volMusic = 1 And highScore = 4200, "4.14  story keys never reach the other settings"
SETTINGS_Parse "story_v=1" + ssLf + "story_difficulty=normal" + ssLf + "story_dock1=1.5E+02,2E1,-0.5e-1,+60" + ssLf
TC_Assert storyHas(1) <> 0 And storyCredits(1) = 150 And storyScore(1) = 20, "4.15  exponent forms read as numbers"
Print ""

Print "--- 5. clamping ---"
SS_Reset
ssText = "story_v=1" + ssLf + "story_difficulty=normal" + ssLf
ssText = ssText + "story_attempts=-4" + ssLf + "story_deaths=99999999999" + ssLf
ssText = ssText + "story_dock1=-5,-7,-3,0" + ssLf
ssText = ssText + "story_dock2=5000000000000,5000000000000,99999,9999,99,99,99,99,99,99,99,99,99,99,99" + ssLf
ssText = ssText + "story_dock3=10,20,99999,9999,1,1,1" + ssLf
ssText = ssText + "story_dock4=10,20,30,40,0,0,0,0,0,0,0,0,0,0,0,7,8,9" + ssLf
SETTINGS_Parse ssText
TC_Assert storyAttempts = 0 And storyDeaths = STORY_MAX_COUNT, "5.01  attempts and deaths clamp to 0..STORY_MAX_COUNT"
TC_Assert storyCredits(1) = 0 And storyScore(1) = 0 And SS_Near%(storyFuel(1), 0) And storyShields(1) = 1, "5.02  negatives clamp up; shields at least 1"
TC_Assert storyCredits(2) = STORY_MAX_NUM And storyScore(2) = STORY_MAX_NUM, "5.03  huge credits and score clamp to STORY_MAX_NUM"
ssOk = -1
For ssI = 1 To UPG_COUNT
    If storyUpg(2, ssI) <> upgMax(ssI) Then ssOk = 0
Next ssI
TC_Assert ssOk, "5.04  upgrade levels clamp to upgMax"
TC_Assert SS_Near%(storyFuel(2), upgFxA(UPG_FUEL, upgMax(UPG_FUEL))), "5.05  fuel clamps to the snapshot's own (maxed) tank"
TC_Assert storyShields(2) = Int(upgFxA(UPG_SHIELD, upgMax(UPG_SHIELD))), "5.06  shields clamp to the snapshot's own (maxed) shield capacity"
TC_Assert storyHas(3) <> 0 And storyUpg(3, 1) = 1 And storyUpg(3, 3) = 1 And storyUpg(3, 4) = 0 And storyUpg(3, UPG_FUEL) = 0, "5.07  missing upgrade fields read as level 0"
TC_Assert SS_Near%(storyFuel(3), upgFxA(UPG_FUEL, 0)) And storyShields(3) = Int(upgFxA(UPG_SHIELD, 0)), "5.08  fuel and shields clamp to the level-0 tank and shields"
TC_Assert storyHas(4) <> 0 And storyCredits(4) = 10 And storyShields(4) = 40, "5.09  extra fields after the upgrades are ignored"
Print ""

Print "--- 6. dock fallback ---"
SS_Reset
SETTINGS_Parse "story_v=1" + ssLf + "story_difficulty=normal" + ssLf + "story_dock2=1,2,3,4" + ssLf + "story_dock4=5,6,7,8" + ssLf
TC_Assert STORY_Furthest% = 4, "6.01  furthest saved dock is 4"
STORY_SetDockExists 4, 0
TC_Assert STORY_Furthest% = 2, "6.02  dock 4 gone from sequence.txt: falls back to dock 2"
TC_Assert InStr(STORY_Lines$, "story_dock4=") > 0, "6.03  the gone dock's snapshot stays in the file"
STORY_SetDockExists 2, 0
TC_Assert STORY_Furthest% = 0, "6.04  no saved dock exists: nothing to continue"
STORY_SetDockExists 2, -1 : STORY_SetDockExists 4, -1
TC_Assert STORY_Furthest% = 4, "6.05  docks back: dock 4 again"
STORY_SetDockExists 0, 0 : STORY_SetDockExists STORY_MAX_DOCKS + 1, 0
TC_Assert STORY_Furthest% = 4, "6.06  out-of-range dock numbers are ignored"
Print ""

Print "--- 7. last-mode preference ---"
SS_Reset
TC_Assert storyLastMode = MODE_ARCADE And STORY_Lines$ = "", "7.01  default is ARCADE and writes nothing"
storyLastMode = MODE_STORY
TC_Assert STORY_Lines$ = "story_last_mode=story" + ssLf, "7.02  STORY with no story writes only story_last_mode"
SETTINGS_Parse SETTINGS_Serialize$
TC_Assert storyLastMode = MODE_STORY And storyActive = 0, "7.03  it survives a round trip on its own"
STORY_Clear
TC_Assert storyLastMode = MODE_STORY, "7.04  erasing story progress keeps the last mode"
SETTINGS_Parse "story_last_mode=bogus" + ssLf
TC_Assert storyLastMode = MODE_ARCADE, "7.05  an unknown mode reads as ARCADE"
storyLastMode = MODE_STORY
SETTINGS_Parse ssLegacy
TC_Assert storyLastMode = MODE_ARCADE, "7.06  a file without the key reads as ARCADE"
Print ""

Print "--- 8. difficulty locked per story ---"
SS_Reset
settingDifficulty = "easy"
STORY_New settingDifficulty
settingDifficulty = "hard"
SETTINGS_Parse SETTINGS_Serialize$
TC_Assert storyDifficulty = "easy" And settingDifficulty = "hard", "8.01  changing the settings difficulty leaves the story's alone"
TC_Assert InStr(SETTINGS_Serialize$, "difficulty=hard" + ssLf) > 0 And InStr(SETTINGS_Serialize$, "story_difficulty=easy" + ssLf) > 0, "8.02  both are written separately"
STORY_New "nightmare"
TC_Assert storyDifficulty = DLV_Default$, "8.03  a new story with an unknown difficulty takes the default"
STORY_New "hard"
TC_Assert storyDifficulty = "hard" And STORY_Furthest% = 0 And storyAttempts = 0, "8.04  a new story replaces the old one"
Print ""

Print "--- 9. a snapshot is saved only when committed at launch ---"
SS_Reset
STORY_New "normal"
SS_Loadout 500, 1000, 80, 100, 0
STORY_Capture 1
TC_Assert InStr(STORY_Lines$, "story_dock1") = 0 And STORY_Furthest% = 0, "9.01  dock entry alone saves nothing"
SS_Loadout 0, 1000, 10, 100, 1
TC_Assert STORY_Commit% <> 0, "9.02  launch commits the held snapshot"
TC_Assert storyCredits(1) = 500 And SS_Near%(storyFuel(1), 80) And storyUpg(1, 1) = 0, "9.03  the committed loadout is the one held at dock entry, not after shopping"
TC_Assert STORY_Commit% = 0, "9.04  a second launch with nothing held commits nothing"
SS_Loadout 900, 5000, 5, 30, 1
STORY_Capture 2
TC_Assert STORY_Furthest% = 1 And InStr(STORY_Lines$, "story_dock2") = 0, "9.05  stranded at dock 2 (no launch): dock 1 stays the furthest"
STORY_Capture 3
STORY_New "normal"
TC_Assert STORY_Commit% = 0, "9.06  a new story drops a held snapshot"
STORY_Clear
STORY_Capture 1
TC_Assert STORY_Commit% = 0 And STORY_Lines$ = "", "9.07  no story: nothing is committed"
STORY_New "normal"
STORY_Capture 0
TC_Assert STORY_Commit% = 0, "9.08  an out-of-range dock is never held"
Print ""

Print "--- 10. labels: the level the player flies next (#559 PR B) ---"
SS_Reset
TC_Assert STORY_LaunchLabel$ = "STORY" And STORY_NextLevel% = 1, "10.01  no story: STORY, level 1 next"
STORY_New "normal"
TC_Assert STORY_LaunchLabel$ = "STORY - LEVEL 1" And STORY_ContinueLabel$ = "CONTINUE - LEVEL 1", "10.02  a story with no dock yet: LEVEL 1 (" + STORY_LaunchLabel$ + ")"
STORY_BeginAttempt : STORY_BeginAttempt
TC_Assert STORY_ContinueLabel$ = "CONTINUE - LEVEL 1" And STORY_AttemptLine$ = "ATTEMPT 2", "10.03  attempts but no dock: still CONTINUE - LEVEL 1; ATTEMPT 2"
SS_Loadout 500, 1000, 80, 100, 0
STORY_Capture 2
ssOk = STORY_Commit%
TC_Assert STORY_LaunchLabel$ = "STORY - LEVEL 3" And STORY_ContinueLabel$ = "CONTINUE - LEVEL 3", "10.04  dock 2 saved: LEVEL 3 next"
STORY_SetDockExists 2, 0
TC_Assert STORY_LaunchLabel$ = "STORY - LEVEL 1", "10.05  a saved dock the sequence no longer has falls back (" + STORY_LaunchLabel$ + ")"
STORY_SetDockExists 2, -1
STORY_MarkDone
TC_Assert STORY_LaunchLabel$ = "STORY - COMPLETE", "10.06  a won story: STORY - COMPLETE"
STORY_Capture 2
ssOk = STORY_Commit%
TC_Assert Len(STORY_UpgStr$(2)) = UPG_COUNT * 2 - 1 And Left$(STORY_UpgStr$(2), 2) = "0,", "10.07  STORY_UpgStr$ lists the dock's upgrade levels (" + STORY_UpgStr$(2) + ")"
Print ""

Print "Passed:" + Str$(tcPass) + "   Failed:" + Str$(tcFail)
If tcFail > 0 Then System 1
System 0
