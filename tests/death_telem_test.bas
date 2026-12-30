' death_telem_test.bas -- regression tests for issue #169
'
' Drives the real PLAYER_TakeDamage (player.bas) and TELEM_SessionEnd
' (telemetry.bas) and checks that one death ends the session exactly once:
' two lethal hits in the same frame cost one ship and log one session end,
' and a repeated TELEM_SessionEnd call does nothing. The score post carries
' the run's difficulty level (#102).
'
' Session ends are counted through the real code's DBG_Print/HTTP_Post calls,
' so ioReadOnly stays set and no sss_telemetry.csv is written. A session with telemOn = 0 posts no score (#418).
'
' Build: ./tools/buildqb tests/death_telem_test.bas
' Run:   builds/death_telem_test   (exit 0 = all pass)

$CONSOLE:ONLY
OPTION _EXPLICIT
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

Const VERSION$ = "0.0.0-test"
Const BUILD_KIND$ = "dev"




Dim Shared DB_URL As String
Dim Shared DB_KEY As String
Function UPG_ArmourDmg% (d As Integer) : UPG_ArmourDmg% = d : End Function
Dim Shared fxShakeTimer      As Integer
Dim Shared fxFlashTimer      As Integer
Function DBG_StateName$ (s As Integer) : DBG_StateName$ = "GS_TEST" : End Function
Dim Shared seqRunActive        As Integer   ' sequence.bas

Dim Shared dtEnds As Integer, dtScorePosts As Integer, dtPostBody As String
Dim Shared dtBatchN As Integer, dtBatch(1 To 20) As String
Dim Shared dtSid As String

Sub DBG_MilestoneWrite (dbgMwLine As String) : End Sub
Sub DBG_Print (msg As String)
    If Left$(msg, 18) = "TELEM: SessionEnd " Then dtEnds = dtEnds + 1
End Sub
Sub HTTP_Post (u As String, k As String, b As String, t As String)
    If t = "score_post" Then dtScorePosts = dtScorePosts + 1 : dtPostBody = b
    If t = "telem_batch" And dtBatchN < 20 Then dtBatchN = dtBatchN + 1 : dtBatch(dtBatchN) = b
End Sub
Function JSON_Obj$ (s As String) : JSON_Obj$ = "{" + s + "}" : End Function
Function JSON_S$   (k As String, v As String) : JSON_S$ = k + ":" + v : End Function
Function JSON_N$   (k As String, v As String) : JSON_N$ = k + ":" + v : End Function
Sub SND_Hit   : End Sub
Sub SND_Death : End Sub
Sub SND_Shoot : End Sub
Dim Shared xpIdPlayer As Integer
Sub XP_Spawn (xsId As Integer, xsX As Single, xsY As Single, xsZ As Single, xsVX As Single, xsVY As Single, xsVZ As Single, xsScale As Single) : End Sub

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/telemetry.bas'
'$INCLUDE:'../src/sys/cliflags.bas'
'$INCLUDE:'../src/gameplay/credits.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/3d/camrig.bas'
'$INCLUDE:'../src/gameplay/player.bas'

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

Sub DT_NewGame (dtShips As Integer)
    gameState = GS_PLAYING : lives = 100 : shipLives = dtShips
    deathTimer = 0 : gameOver = 0 : score = 500
    telemOn = -1 : ioReadOnly = -1
    dtEnds = 0 : dtScorePosts = 0 : dtPostBody = ""
    CR_ResetRun : credits = 0
    TELEM_SessionStart
End Sub

' A New Game run to its death in a process launched with dtLine$: the scores it posted.
Function DT_PostsWith% (dtLine As String)
    cliScoreBlock = CLI_ScoreBlock$(dtLine)
    dtBatchN = 0
    DT_NewGame 1
    telemExitReason = "death"
    TELEM_SessionEnd
    DT_PostsWith% = dtScorePosts
End Function

Sub DT_Posts (dtLine As String, dtWant As Integer)
    Dim dtGot As Integer
    dtGot = DT_PostsWith%(dtLine)
    If dtWant Then
        TC_Assert dtGot = 1, "26  posts: '" + dtLine + "'"
    Else
        TC_Assert dtGot = 0 And dtBatchN = 1, "26  no score, telemetry still sent: '" + dtLine + "'"
    End If
End Sub

DB_URL = "https://example.test/rest/v1" : DB_KEY = "key" : telemConsent = -1

Print "=== death_telem_test ==="
Print ""

Print "--- 1. two lethal hits in one frame on the last ship ---"
DT_NewGame 1
PLAYER_TakeDamage DMG_COLLISION * 6, SHAKE_COLLISION, FLASH_COLLISION
PLAYER_TakeDamage DMG_LASER, SHAKE_LASER, FLASH_LASER
TC_Assert shipLives = 0,     "1.01  one ship lost"
TC_Assert gameOver <> 0,     "1.02  game over set"
TC_Assert dtEnds = 1,        "1.03  one session end"
TC_Assert dtScorePosts = 1,  "1.04  one score post"
TC_Assert telemExitReason = "death", "1.05  exit reason is death"
Print ""

Print "--- 2. two lethal hits in one frame with ships to spare ---"
DT_NewGame 3
PLAYER_TakeDamage DMG_ASTEROID, SHAKE_COLLISION, FLASH_COLLISION
PLAYER_TakeDamage DMG_ASTEROID, SHAKE_COLLISION, FLASH_COLLISION
TC_Assert shipLives = 2, "2.01  one ship lost, not two"
TC_Assert gameOver = 0,  "2.02  no game over"
TC_Assert dtEnds = 0,    "2.03  session still open"
Print ""

Print "--- 2b. a death with ships to spare: the next ship comes from PLAYER_NewShip (#497) ---"
DT_NewGame 3
shieldMax = 100 : fuelMax = 100 : fuelLevel = 0 : fuelStranded = -1 : credits = 321
PLAYER_TakeDamage DMG_ASTEROID, SHAKE_COLLISION, FLASH_COLLISION
TC_Assert shipLives = 2 And lives = shieldMax, "2b.01  one ship lost, shields full again"
TC_Assert fuelLevel = fuelMax And fuelStranded = 0, "2b.02  a full tank, no longer stranded"
TC_Assert credits = 321 And gameOver = 0, "2b.03  credits kept, the run goes on"
lives = 5 : fuelLevel = 3 : fuelStranded = -1
PLAYER_NewShip
TC_Assert lives = shieldMax And fuelLevel = fuelMax And fuelStranded = 0 And shipLives = 2, "2b.04  PLAYER_NewShip alone refills both and leaves the ship count to its caller"
Print ""

Print "--- 3. TELEM_SessionEnd called twice ---"
DT_NewGame 1
telemExitReason = "quit"
TELEM_SessionEnd
Dim dt3First As Integer : dt3First = dtEnds
TELEM_SessionEnd
TC_Assert dt3First = 1,      "3.01  first call ends the session"
TC_Assert dtEnds = 1,        "3.02  second call is a no-op"
TC_Assert dtScorePosts = 1,  "3.03  score posted once"
TC_Assert telemSession = "", "3.04  session cleared"
Print ""

Print "--- 3b. telemetry off (a dev flag, --no-telem or a declined prompt): no score post (#418) ---"
DT_NewGame 1
telemOn = 0
telemExitReason = "death"
TELEM_SessionEnd
TC_Assert dtScorePosts = 0, "3b.01  no score post while telemOn = 0"
telemOn = -1
Print ""

Print "--- 4. a new session can end again ---"
DT_NewGame 1
TELEM_SessionEnd
TC_Assert dtEnds = 1, "4.01  next session ends once"
Print ""

Print "--- 5. --god: lethal hits in one frame cost nothing ---"
DT_NewGame 1
godMode = -1
PLAYER_TakeDamage DMG_ASTEROID, SHAKE_COLLISION, FLASH_COLLISION
PLAYER_TakeDamage DMG_COLLISION * 6, SHAKE_COLLISION, FLASH_COLLISION
godMode = 0
TC_Assert shipLives = 1, "5.01  no ship lost"
TC_Assert deathTimer = 0, "5.02  no death"
TC_Assert lives = 100,   "5.03  shields full"
TC_Assert dtEnds = 0,    "5.04  session still open"
Print ""

Print "--- 6. leftover credits become score once, before the score post (#268) ---"
DT_NewGame 1
credits = 300
PLAYER_TakeDamage DMG_COLLISION * 6, SHAKE_COLLISION, FLASH_COLLISION
PLAYER_TakeDamage DMG_LASER, SHAKE_LASER, FLASH_LASER
TC_Assert score = 800 And credits = 0,                 "6.01  500 score + 300 credits = 800, credits spent"
TC_Assert crBonusPts = 300 And crBonusCredits = 300,   "6.02  the game-over tally has 300 credits -> +300"
TC_Assert dtScorePosts = 1 And InStr(dtPostBody, "score:800") > 0, "6.03  the leaderboard post carries the bonus (score:800)"
CR_CashOut
TC_Assert score = 800,                                 "6.04  a later cash-out call adds nothing"
Print ""

Print "--- 7. a full bullet pool recycles the oldest shots instead of going silent (#268) ---"
Dim dtBI As Integer, dtBNew As Integer, dtBOld As Integer
For dtBI = 1 To MAX_BULLETS
    bullets(dtBI).active = -1 : bullets(dtBI).life = 100 + (dtBI Mod 100)
Next dtBI
bullets(40).life = 3 : bullets(77).life = 1 : bullets(200).life = 2
TC_Assert PLAYER_BulletSlot% = 77, "7.01  full pool: the slot with the least life left (77)"
bullets(150).active = 0
TC_Assert PLAYER_BulletSlot% = 150, "7.02  a free slot wins over recycling"
bullets(150).active = -1 : bullets(150).life = 250
gameState = GS_PLAYING : held(E3D_KEY_SPACE) = -1 : fireTimer = 0 : laserEnergy = 100
gunShots = 3 : gunSpread = 0.08 : telemShotsFired = 0
PLAYER_Fire
held(E3D_KEY_SPACE) = 0
For dtBI = 1 To MAX_BULLETS
    If bullets(dtBI).life > BULLET_RANGE / BULLET_SPEED - 0.01 Then dtBNew = dtBNew + 1
    If bullets(dtBI).active = 0 Then dtBOld = dtBOld + 1
Next dtBI
TC_Assert telemShotsFired = 3 And fireTimer > 0 And laserEnergy < 100, "7.03  a 3-shot volley fires with every slot taken"
TC_Assert dtBNew = 3 And dtBOld = 0, "7.04  it took 3 slots, all still active"
TC_Assert bullets(77).life > 300 And bullets(200).life > 300 And bullets(40).life > 300, "7.05  the three oldest (77, 200, 40) were the ones reused"
Print ""

Print "--- 8. the score post carries the run's difficulty level (#102) ---"
DT_NewGame 1
runDifficulty = "hard"
TELEM_SessionEnd
TC_Assert dtScorePosts = 1 And Right$(dtPostBody, 17) = ",difficulty:hard}", "8.01  difficulty:hard is the post's last field"
DT_NewGame 1
runDifficulty = ""
TELEM_SessionEnd
TC_Assert dtScorePosts = 1 And InStr(dtPostBody, "difficulty") = 0 And Right$(dtPostBody, 1) = "}", "8.02  no level: no difficulty field (the server stores the default)"
DT_NewGame 1
runDifficulty = "hard" : runEgg = -1
TELEM_SessionEnd
TC_Assert dtScorePosts = 1 And Right$(dtPostBody, 23) = ",difficulty:hard,egg:1}", "8.03  an easter-egg run is posted with egg:1 (#378; the server keeps it off the leaderboard)"
runEgg = 0
Print ""

Function DT_Count& (dtcHay As String, dtcNeedle As String)
    Dim dtcPos As Long, dtcN As Long
    dtcPos = InStr(dtcHay, dtcNeedle)
    Do While dtcPos > 0
        dtcN = dtcN + 1
        dtcPos = InStr(dtcPos + Len(dtcNeedle), dtcHay, dtcNeedle)
    Loop
    DT_Count& = dtcN
End Function

' The batch the session posted so far plus what's still queued, as one string.
Function DT_AllRows$
    Dim dtaI As Integer, dtaOut As String
    For dtaI = 1 To dtBatchN : dtaOut = dtaOut + dtBatch(dtaI) + ",": Next dtaI
    DT_AllRows$ = dtaOut + telemBatch
End Function

Sub DT_Telem
    dtBatchN = 0 : dtEnds = 0 : dtScorePosts = 0 : dtPostBody = ""
    telemOn = -1 : ioReadOnly = -1
    gameState = GS_PLAYING : lives = 100 : shipLives = 1 : score = 500 : credits = 0
    TELEM_SessionStart
End Sub

Print "--- 9. session_start lists the dev flags in use (#346) ---"
telemFlags = "god,fuel,script"
DT_Telem
TC_Assert InStr(telemBatch, "|flags=god,fuel,script") > 0, "9.01  flags= carries the list"
telemFlags = ""
DT_Telem
TC_Assert InStr(telemBatch, "|flags=|scene=|start=new|mode=arcade|attempt=0|resumed_from=0|tv=9") > 0, "9.02  no flags: the field is empty"
TELEM_SessionEnd
Print ""

Print "--- 10. gameplay events say where they happened (#346) ---"
levelNum = 3 : stageKills = 7 : stageKillTarget = 20
DT_Telem
TELEM_EnemyKilled
TELEM_PowerupCollected "fuel", 10
TELEM_PowerupMissed "shield"
TELEM_EnemyEscaped
TELEM_FuelExhausted
TELEM_PlayerDamaged
TELEM_PlayerDeath
TELEM_BossReached
TELEM_BossPhase 2
TELEM_BossDefeated
Dim dtAt As String : dtAt = "chapter=3|stage_kills=7|stage_target=20"
TC_Assert DT_Count&(telemBatch, dtAt) = 10, "10.01  all ten gameplay events carry chapter and stage progress"
TELEM_UpgradeBought "armour", 2, 300
TC_Assert InStr(telemBatch, "credits_left=0|chapter=3") > 0, "10.02  upgrade_bought carries the chapter"
TELEM_SessionEnd
Print ""

Print "--- 11. session_end: quit state, chapter, progress and duration (#346) ---"
levelNum = 4 : stageKills = 2 : stageKillTarget = 15
DT_Telem
telemExitReason = "quit"
TELEM_SessionEnd
Dim dtAll As String : dtAll = DT_AllRows$
TC_Assert InStr(dtAll, "exit=quit") > 0 And InStr(dtAll, "|state=GS_TEST") > 0, "11.01  exit=quit names the state it happened in"
TC_Assert InStr(dtAll, "|secs=0|chapter=4|stage_kills=2|stage_target=15") > 0, "11.02  duration, chapter and progress on session_end"
DT_Telem
telemExitReason = "death"
TELEM_SessionEnd
TC_Assert InStr(DT_AllRows$, "|state=") = 0 And InStr(DT_AllRows$, "|secs=") > 0, "11.03  other exits: duration but no state"
Print ""

Print "--- 12. ev_time counts whole seconds from the session start (#346) ---"
TC_Assert TELEM_Elapsed&(3659, 0) = 60,      "12.01  60 frames to the second, rounded down"
TC_Assert TELEM_Elapsed&(9000, 5400) = 60,   "12.02  counted from the session's first frame"
TC_Assert TELEM_Elapsed&(7, 7) = 0,           "12.03  zero at the start"
gameFrame = 5000 : DT_Telem
TELEM_EnemyKilled
gameFrame = gameFrame + 90
TELEM_EnemyKilled
gameFrame = gameFrame + 3600
TELEM_SessionEnd
dtAll = DT_AllRows$
Dim dtP As Long, dtPrev As Long, dtV As Long, dtMono As Integer, dtRows As Long
dtMono = -1 : dtP = InStr(dtAll, "ev_time:")
If dtP > 0 Then
    dtV = Val(Mid$(dtAll, dtP + 8, 6))
    TC_Assert dtV = 0, "12.04  the first row (session_start) is at 0"
End If
Do While dtP > 0
    dtV = Val(Mid$(dtAll, dtP + 8, 6)) : dtRows = dtRows + 1
    If dtV < dtPrev Then dtMono = 0
    dtPrev = dtV
    dtP = InStr(dtP + 8, dtAll, "ev_time:")
Loop
TC_Assert dtMono And dtRows = 5 And dtPrev = 61 And InStr(dtAll, "|secs=61|") > 0, "12.05  never decreases and ends at the elapsed seconds (61), not the time of day"
Print ""

Print "--- 13. long sessions go out in chunks the Worker accepts (#346) ---"
DT_Telem
Dim dtK As Long
For dtK = 1 To 2500 : TELEM_EnemyKilled : Next dtK
TC_Assert dtBatchN >= 2, "13.01  full chunks were posted before the session ended"
TELEM_SessionEnd
Dim dtOk As Integer, dtTotal As Long, dtI As Integer
dtOk = -1
For dtI = 1 To dtBatchN
    dtRows = DT_Count&(dtBatch(dtI), "ev_time:")
    dtTotal = dtTotal + dtRows
    If dtRows > 1000 Or Len(dtBatch(dtI)) > 131072 Then dtOk = 0
Next dtI
TC_Assert dtOk, "13.02  no post over 1000 rows or the 128 KB body cap"
TC_Assert dtTotal = 2503 And telemBatch = "", "13.03  every row posted once: start + 2500 + credits_earned + end (" + LTrim$(Str$(dtTotal)) + ")"
TC_Assert Left$(dtBatch(1), 1) = "[" And Right$(dtBatch(dtBatchN), 1) = "]", "13.04  each post is a JSON array"
telemOn = 0 : ioReadOnly = 0
Print ""

' The data of the last row of this event in everything the session has queued.
Function DT_Data$ (dtdEvent As String)
    Dim dtdAll As String, dtdP As Long, dtdLast As Long, dtdE As Long
    dtdAll = DT_AllRows$
    dtdP = InStr(dtdAll, "event:" + dtdEvent + ",")
    Do While dtdP > 0
        dtdLast = dtdP
        dtdP = InStr(dtdP + 1, dtdAll, "event:" + dtdEvent + ",")
    Loop
    If dtdLast = 0 Then DT_Data$ = "(no row)" : Exit Function
    dtdP = InStr(dtdLast, dtdAll, "data:") + 5
    dtdE = InStr(dtdP, dtdAll, "}")
    DT_Data$ = Mid$(dtdAll, dtdP, dtdE - dtdP)
End Function

' "a=1|b=2" -> "a b"
Function DT_Keys$ (dtkData As String)
    Dim dtkP As Long, dtkQ As Long, dtkOut As String, dtkPart As String, dtkEq As Long
    dtkP = 1
    Do
        dtkQ = InStr(dtkP, dtkData, "|")
        If dtkQ = 0 Then dtkPart = Mid$(dtkData, dtkP) Else dtkPart = Mid$(dtkData, dtkP, dtkQ - dtkP)
        dtkEq = InStr(dtkPart, "=")
        If dtkEq > 0 Then dtkPart = Left$(dtkPart, dtkEq - 1)
        If Len(dtkOut) > 0 Then dtkOut = dtkOut + " "
        dtkOut = dtkOut + dtkPart
        If dtkQ = 0 Then Exit Do
        dtkP = dtkQ + 1
    Loop
    DT_Keys$ = dtkOut
End Function

' The key list the fixture expects for a shape ("event" or "event/variant"); "" when absent.
Function DT_Fixture$ (dtfName As String)
    Dim dtfPath As String, dtfF As Integer, dtfLine As String, dtfSp As Long
    dtfPath = _StartDir$ + "/tests/input/telemetry_rows.txt"
    dtfF = FreeFile
    Open dtfPath For Input As #dtfF
    Do While Not EOF(dtfF)
        Line Input #dtfF, dtfLine
        dtfSp = InStr(dtfLine, " ")
        If Left$(dtfLine, 1) <> "#" And dtfSp > 0 Then
            If Left$(dtfLine, dtfSp - 1) = dtfName Then DT_Fixture$ = Mid$(dtfLine, dtfSp + 1) : Exit Do
        End If
    Loop
    Close #dtfF
End Function

Sub DT_Shape (dtsName As String, dtsEvent As String)
    Dim dtsWant As String, dtsGot As String
    dtsWant = DT_Fixture$(dtsName)
    dtsGot = DT_Keys$(DT_Data$(dtsEvent))
    TC_Assert Len(dtsWant) > 0 And dtsGot = dtsWant, "payload shape " + dtsName
    If dtsGot <> dtsWant Then Print "      got:  " + dtsGot : Print "      want: " + dtsWant
End Sub

Print "--- 14. every event keeps the shape in tests/input/telemetry_rows.txt (#387) ---"
telemFlags = "" : levelNum = 2 : stageKills = 4 : stageKillTarget = 20
novaMax = 2 : novaCharges = 1 : rollCoolMax = 600 : rollCool = 0
DT_Telem
TELEM_EnemyKilled
DT_Shape "enemy_killed", "enemy_killed"
TELEM_NovaKill
DT_Shape "enemy_killed/nova", "enemy_killed"
TELEM_StageClear 2, 40.4, 61.2, 55
DT_Shape "stage_clear", "stage_clear"
TELEM_FuelExhausted
DT_Shape "fuel_exhausted", "fuel_exhausted"
TELEM_PhaseStart "combat", 7
TELEM_PhaseFrame 0.5, -1
TELEM_FuelExhausted
TC_Assert InStr(DT_Data$("fuel_exhausted"), "|phase=combat|frames_into_phase=1|boost_frames=1") > 0, "14.13  fuel_exhausted says the phase and how far into it (#539: " + DT_Data$("fuel_exhausted") + ")"
TELEM_PhaseEnd "next"
DT_Shape "phase_end", "phase_end"
TELEM_PhaseStart "slingshot", 8
TELEM_PhaseEnd "next"
DT_Shape "phase_end/slingshot", "phase_end"
TELEM_ShipBurned 2, 10.6, 62.2, 147, 2
DT_Shape "ship_burned", "ship_burned"
TC_Assert InStr(DT_Data$("ship_burned"), "chapter=2|fuel=10|need=") = 1 And InStr(DT_Data$("ship_burned"), "|credits=147|ships_left=2") > 0, "14.09  ship_burned carries the burned ship's fuel and the ships left (" + DT_Data$("ship_burned") + ")"
TELEM_ShiftEnd "done", "dishes", "stranded", 3290, 46, 12, 76, 89, ""
DT_Shape "shift_end", "shift_end"
TC_Assert InStr(DT_Data$("shift_end"), "|job=dishes|from=stranded|end=done|secs=54|handled=46|broken=12|gap=76|pay=89|credits=") > 0, "14.14  shift_end carries the shift and its pay (#611: " + DT_Data$("shift_end") + ")"
TELEM_ShiftEnd "done", "ride", "board", 3300, 6, 2, 0, 120, "|warm=31|crashes=1|skids=0|late=0|stars=3"
DT_Shape "shift_end/ride", "shift_end"
TELEM_RunFlag "wormhole_1up", 5
DT_Shape "run_flag", "run_flag"
TC_Assert InStr(DT_Data$("run_flag"), "reason=wormhole_1up|loops=5|score=") = 1, "14.10  run_flag says why and on which wormhole loop (#378: " + DT_Data$("run_flag") + ")"
TELEM_PlayerDeath
TC_Assert InStr(DT_Data$("player_death"), "|boss=0|") > 0, "14.14  player_death outside a boss fight says boss=0 (#432)"
bossModel = "hydra" : boss.phase = 2
TELEM_BossReached
TELEM_BossFrame : TELEM_BossFrame : TELEM_BossFrame
TELEM_BossDamage 5, 0 : TELEM_BossDamage 30, -1
TELEM_BossLanded : TELEM_BossLanded
TELEM_BossCharge : TELEM_BossChargeHit : TELEM_BossCharge : TELEM_BossChargeDodged
TELEM_PlayerDeath
TC_Assert InStr(DT_Data$("player_death"), "|boss=1|") > 0, "14.15  player_death during a boss fight says boss=1 (#432)"
TELEM_BossEnd "kill"
DT_Shape "boss_end", "boss_end"
TC_Assert InStr(DT_Data$("boss_end"), "boss=hydra|result=kill|frames=3|hits_taken=2|shield_lost=35|ships_lost=1|hits_landed=2|charges=2|charge_hits=1|charges_dodged=1|phase=2|ai=new|") = 1, "14.16  boss_end tallies the fight (" + DT_Data$("boss_end") + ")"
TELEM_BossFrame : TELEM_BossDamage 5, 0
TELEM_PlayerDeath
TC_Assert InStr(DT_Data$("player_death"), "|boss=0|") > 0, "14.17  after the fight boss=0 again: it no longer sticks for the run"
TELEM_BossReached
telemExitReason = "quit"
TELEM_SessionEnd
TC_Assert InStr(DT_Data$("boss_end"), "boss=hydra|result=quit|frames=0|") = 1, "14.18  a run that ends in a fight closes it once: result=quit"
DT_Telem
TELEM_PlayerDeath
DT_Shape "player_death", "player_death"
telemExitReason = "death"
TELEM_SessionEnd
DT_Shape "session_start", "session_start"
DT_Shape "session_end/death", "session_end"
TC_Assert Right$(DT_Data$("session_end"), 6) = "|egg=0", "14.11  session_end of an ordinary run ends egg=0"
DT_Telem
runEgg = -1
telemExitReason = "quit"
TELEM_SessionEnd
DT_Shape "session_end/quit", "session_end"
TC_Assert Right$(DT_Data$("session_end"), 6) = "|egg=1", "14.12  session_end of an easter-egg run ends egg=1 (#378)"
runEgg = 0
TC_Assert InStr(DT_AllRows$, "|start=new|mode=arcade|attempt=0|resumed_from=0|tv=9") > 0, "14.08  session_start carries the schema version tv=9"
Print ""

Print "--- 15. starved frames and episodes come from PLAYER_Fire (#387) ---"
DT_Telem
gameState = GS_PLAYING : fireTimer = 0 : laserEnergy = 0 : held(E3D_KEY_SPACE) = -1
Dim dtF As Integer
For dtF = 1 To 5 : PLAYER_Fire : Next dtF
TC_Assert InStr(TELEM_Leg$, "|fire_f=5|starve_f=5|starve_n=1|") > 0, "15.01  5 frames held with no energy: 5 starved, one episode"
held(E3D_KEY_SPACE) = 0 : PLAYER_Fire
held(E3D_KEY_SPACE) = -1
For dtF = 1 To 3 : PLAYER_Fire : Next dtF
TC_Assert InStr(TELEM_Leg$, "|fire_f=8|starve_f=8|starve_n=2|") > 0, "15.02  letting go and pressing again starts a second episode"
laserEnergy = 100 : fireTimer = 0
PLAYER_Fire
TC_Assert InStr(TELEM_Leg$, "|fire_f=9|starve_f=8|starve_n=2|") > 0, "15.03  a frame that fires is held but not starved"
TC_Assert fireTimer > 0, "15.04  the shot went out"
laserEnergy = 0
PLAYER_Fire
TC_Assert InStr(TELEM_Leg$, "|fire_f=10|starve_f=8|starve_n=2|") > 0, "15.05  held while the gun cools: not starved yet"
fireTimer = 0
PLAYER_Fire
TC_Assert InStr(TELEM_Leg$, "|starve_f=9|starve_n=3|") > 0, "15.06  cooled down and dry: starved again, a new episode"
held(E3D_KEY_SPACE) = 0 : gameState = GS_CINEMATIC : fireTimer = 0
PLAYER_Fire
TC_Assert InStr(TELEM_Leg$, "|fire_f=11|") > 0, "15.07  a release or a screen change counts no held frame"
gameState = GS_PLAYING
Print ""

Print "--- 16. dodges are hits avoided, not frames of a per-frame source (#387) ---"
DT_Telem
rollTimer = 10 : lives = 100 : deathTimer = 0
gameFrame = 200 : PLAYER_TakeDamage 5, 1, 1
gameFrame = 201 : PLAYER_TakeDamage 5, 1, 1
gameFrame = 202 : PLAYER_TakeDamage 5, 1, 1
TC_Assert InStr(TELEM_Leg$, "|dodge=1|") > 0 And lives = 100, "16.01  three frames in a row are one dodge, no damage"
gameFrame = 230 : PLAYER_TakeDamage 5, 1, 1
TC_Assert InStr(TELEM_Leg$, "|dodge=2|") > 0, "16.02  a later hit is another dodge"
rollTimer = 0 : gameFrame = 231 : PLAYER_TakeDamage 5, 1, 1
TC_Assert InStr(TELEM_Leg$, "|dodge=2|") > 0 And lives = 95, "16.03  a hit with no roll is damage, not a dodge"
Print ""

Print "--- 17. the leg summary, its counters and its reset (#387) ---"
DT_Telem
novaMax = 3 : rollCoolMax = 0
TELEM_NoteRoll 0
TELEM_NoteRoll 0
rollCoolMax = 600
TELEM_NoteRoll 0
TELEM_NoteRoll -1
TELEM_NoteNova -1
TELEM_NoteNova 0
TELEM_NoteNova 0
novaMax = 0
TELEM_NoteNova 0
novaMax = 3
TELEM_NoteRegen 4
TELEM_NoteRegen 3
TELEM_NoteArmour 5
TELEM_NoteArmour 0
telemShotsFired = telemShotsFired + 12 : telemShotsHit = telemShotsHit + 7
TELEM_NovaKill
TC_Assert InStr(TELEM_Leg$, "|roll_have=1|roll_n=1|roll_lock=2|roll_cool=1|") > 0, "17.01  roll: owned, rolled once, two presses locked, one on cooldown"
TC_Assert InStr(TELEM_Leg$, "|nova_max=3|nova_n=1|nova_dry=2|nova_kills=1|") > 0, "17.02  nova: fired once, two dry presses (a locked press isn't dry), one nova kill"
TC_Assert InStr(TELEM_Leg$, "|regen=7|armour_saved=5") > 0, "17.03  regen and armour totals"
TC_Assert InStr(TELEM_Leg$, "|lshots=12|lhits=7|") > 0, "17.04  leg shots and hits since the leg began"
TELEM_StageClear 1, 10, 30, 80
Dim dtSc As String : dtSc = DT_Data$("stage_clear")
TC_Assert InStr(dtSc, "|roll_n=1|roll_lock=2|") > 0 And InStr(dtSc, "|lshots=12|lhits=7|") > 0, "17.05  stage_clear carries the summary"
TC_Assert InStr(TELEM_Leg$, "|fire_f=0|starve_f=0|starve_n=0|lshots=0|lhits=0|roll_have=1|roll_n=0|roll_lock=0|roll_cool=0|dodge=0|nova_max=3|nova_n=0|nova_dry=0|nova_kills=0|regen=0|armour_saved=0") > 0, "17.06  the next leg starts at zero (ownership stays)"
TELEM_NoteNova -1
telemExitReason = "quit"
TELEM_SessionEnd
TC_Assert InStr(DT_Data$("session_end"), "|nova_n=1|") > 0 And InStr(DT_Data$("session_end"), "|roll_n=0|") > 0, "17.07  session_end carries the unfinished last leg only"
DT_Telem
TC_Assert InStr(TELEM_Leg$, "|nova_n=0|") > 0 And InStr(TELEM_Leg$, "|lshots=0|") > 0, "17.08  a new session starts a fresh leg"
Print ""

Print "--- 18. player_death: nova charges left and roll readiness (#387) ---"
DT_Telem
novaCharges = 2 : rollCoolMax = 0 : rollCool = 0
TELEM_PlayerDeath
TC_Assert Right$(DT_Data$("player_death"), 25) = "|nova_left=2|roll_ready=0", "18.01  no roll owned: not ready"
rollCoolMax = 600 : rollCool = 0 : novaCharges = 0
TELEM_PlayerDeath
TC_Assert Right$(DT_Data$("player_death"), 25) = "|nova_left=0|roll_ready=1", "18.02  roll owned and cooled down: ready"
rollCool = 40
TELEM_PlayerDeath
TC_Assert Right$(DT_Data$("player_death"), 12) = "roll_ready=0", "18.03  roll cooling: not ready"
Print ""

Print "--- 19. every payload stays well under the Worker's 1024-character data cap (#387) ---"
Const DT_BIG = 2147483647
telemFlags = "god,nerf,scene,credits,ships,shields,fuel,pup,seed,script"
telemPlayerID = "00000000-0000-4000-8000-000000000000"
runDifficulty = "normal"
settingNerf = 32767 : levelNum = 32767 : stageKills = DT_BIG : stageKillTarget = DT_BIG
score = DT_BIG : waveType = 32767
telemShotsFired = 0 : telemShotsHit = 0 : telemEscapes = DT_BIG
novaMax = 32767 : novaCharges = 32767 : rollCoolMax = 32767 : rollCool = 0
DT_Telem
telemKills = DT_BIG - 5
telemDeathCause = "enemy_col"
TELEM_EnemyKilled
TELEM_NovaKill
TELEM_PlayerDeath
Sub DT_MaxLeg
    telemShotsFired = DT_BIG : telemShotsHit = DT_BIG
    telemLegFireF = DT_BIG : telemLegStarveF = DT_BIG : telemLegStarveN = DT_BIG
    telemLegRollN = DT_BIG : telemLegRollLock = DT_BIG : telemLegRollCool = DT_BIG : telemLegDodge = DT_BIG
    telemLegNovaN = DT_BIG : telemLegNovaDry = DT_BIG : telemLegNovaKills = DT_BIG
    telemLegRegen = DT_BIG : telemLegArmour = DT_BIG
End Sub
DT_MaxLeg
TELEM_StageClear 32767, 3.4E+38, 3.4E+38, 3.4E+38
DT_MaxLeg
gameFrame = DT_BIG
telemExitReason = "quit"
TELEM_SessionEnd
Dim dtCapAll As String, dtCapP As Long, dtCapE As Long, dtCapLen As Long, dtCapMax As Long, dtCapRows As Long
dtCapAll = DT_AllRows$
dtCapP = InStr(dtCapAll, "data:")
Do While dtCapP > 0
    dtCapE = InStr(dtCapP, dtCapAll, "}")
    dtCapLen = dtCapE - (dtCapP + 5)
    If dtCapLen > dtCapMax Then dtCapMax = dtCapLen
    dtCapRows = dtCapRows + 1
    dtCapP = InStr(dtCapE, dtCapAll, "data:")
Loop
Print "      longest data= " + LTrim$(Str$(dtCapMax)) + " characters over " + LTrim$(Str$(dtCapRows)) + " rows"
TC_Assert dtCapRows >= 7 And dtCapMax < 600, "19.01  every row's data under 600 characters at maximum counters"
telemOn = 0 : ioReadOnly = 0
Print ""

Print "--- 20. credits_earned reports the unspent credits, not the zero after the cash-out (#387) ---"
DT_Telem
CR_ResetRun
credits = 300 : creditsEarned = 500 : creditsSpent = 200 : deathTimer = 0
PLAYER_TakeDamage DMG_COLLISION * 6, SHAKE_COLLISION, FLASH_COLLISION
TC_Assert credits = 0 And InStr(DT_Data$("credits_earned"), "|left=300") > 0, "20.01  death: left=300 although the cash-out zeroed credits"
DT_Shape "credits_earned", "credits_earned"
DT_Telem
CR_ResetRun
credits = 40 : telemExitReason = "quit"
TELEM_SessionEnd
TC_Assert InStr(DT_Data$("credits_earned"), "|left=40") > 0, "20.02  quit (no cash-out): left is what the player holds"
DT_Telem
CR_ResetRun
credits = 90
CR_CashOut
DT_Telem
credits = 5 : telemExitReason = "quit"
TELEM_SessionEnd
TC_Assert InStr(DT_Data$("credits_earned"), "|left=5") > 0, "20.03  a later session starts clean of an earlier cash-out"
Print ""

Print "--- 20b. unspent wages are left over but earn no points (#611) ---"
DT_Telem
CR_ResetRun
credits = 300 : creditsWages = 100 : score = 0 : telemExitReason = "death"
CR_CashOut
TELEM_SessionEnd
TC_Assert score = 200 And credits = 0 And InStr(DT_Data$("credit_bonus"), "credits=200|") = 1, "20.04  300 credits, 100 of them wages: 200 cashed in (" + DT_Data$("credit_bonus") + ")"
TC_Assert InStr(DT_Data$("credits_earned"), "|left=300") > 0, "20.05  left counts the wages too"
Print ""

Print "--- 21. dock_visit: shape, fields and size at the maximum (#387) ---"
DT_Telem
levelNum = 3 : credits = 20
TELEM_DockVisit "launch", 100, 80, 0, 0, 3690, "laser:1", "cannon:1", "thrust", "refuel,repair,laser", "2,0,0,0,0,0,0,0,0,0,0", 129.33
DT_Shape "dock_visit", "dock_visit"
TC_Assert InStr(DT_Data$("dock_visit"), "chapter=3|credits_in=100|spent_upg=80|spent_fuel=0|spent_shield=0|credits_out=20|secs=61|exit=launch|bought=laser:1|denied=cannon:1|afford=thrust|seen=refuel,repair,laser|lv=2,0") = 1, "21.01  fields carry the figures given (seconds from frames)"
TC_Assert Right$(DT_Data$("dock_visit"), 12) = "|quote=129.3", "21.03  dock_visit ends with the quote for the next leg, to one decimal (#539)"
TC_Assert telemLegQuote > 129.3 And telemLegQuote < 129.4, "21.04  and keeps it for the leg's stage_clear"
Dim dtDk As Integer, dtDkN As String, dtDkB As String, dtDkS As String, dtDkU As String, dtDkL As String
dtDkN = "refuel,repair,laser,cannon,rapid,shield,regen,armour,nova,thrust,roll,tractor,fuel"
dtDkU = "laser,cannon,rapid,shield,regen,armour,nova,thrust,roll,tractor,fuel"
dtDkS = dtDkN + ",cantina"
For dtDk = 1 To Len(dtDkN)
    If Mid$(dtDkN, dtDk, 1) = "," Then dtDkB = dtDkB + ":99," Else dtDkB = dtDkB + Mid$(dtDkN, dtDk, 1)
Next dtDk
dtDkB = dtDkB + ":99"
For dtDk = 1 To 11
    If dtDk > 1 Then dtDkL = dtDkL + ","
    dtDkL = dtDkL + "5"
Next dtDk
levelNum = 32767 : credits = DT_BIG
TELEM_DockVisit "stranded", DT_BIG, DT_BIG, DT_BIG, DT_BIG, DT_BIG, dtDkB, dtDkB, dtDkU, dtDkS, dtDkL, 3.4E+38
Dim dtDkLen As Long : dtDkLen = Len(DT_Data$("dock_visit"))
Print "      longest dock_visit data= " + LTrim$(Str$(dtDkLen)) + " characters"
TC_Assert dtDkLen <= 640, "21.02  dock_visit with every list at its longest stays within 640 characters (real keys, counts capped at 99, the quote at its cap)"
telemOn = 0 : ioReadOnly = 0
Print ""

' Every CSV line in the buffer has a non-empty session column (the second field).
Function DT_CsvBlank& (dtcbBuf As String)
    Dim dtcbP As Long, dtcbE As Long, dtcbLine As String, dtcbC As Long, dtcbN As Long
    dtcbP = 1
    Do While dtcbP <= Len(dtcbBuf)
        dtcbE = InStr(dtcbP, dtcbBuf, Chr$(10))
        If dtcbE = 0 Then dtcbE = Len(dtcbBuf) + 1
        dtcbLine = Mid$(dtcbBuf, dtcbP, dtcbE - dtcbP)
        dtcbC = InStr(dtcbLine, ",")
        If dtcbC = 0 Or Mid$(dtcbLine, dtcbC + 1, 1) = "," Then dtcbN = dtcbN + 1
        dtcbP = dtcbE + 1
    Loop
    DT_CsvBlank& = dtcbN
End Function

' The event of the buffer's first CSV line.
Function DT_CsvFirst$ (dtcfBuf As String)
    Dim dtcfLine As String
    dtcfLine = Left$(dtcfBuf, InStr(dtcfBuf, Chr$(10)) - 1)
    dtcfLine = Mid$(dtcfLine, InStr(dtcfLine, ",") + 1)
    dtcfLine = Mid$(dtcfLine, InStr(dtcfLine, ",") + 1)
    DT_CsvFirst$ = Left$(dtcfLine, InStr(dtcfLine, ",") - 1)
End Function

' Where the last row of this event starts in everything queued, and that row's session id.
Function DT_LastAt& (dtlaEvent As String)
    Dim dtlaAll As String, dtlaP As Long, dtlaLast As Long
    dtlaAll = DT_AllRows$
    dtlaP = InStr(dtlaAll, "event:" + dtlaEvent + ",")
    Do While dtlaP > 0
        dtlaLast = dtlaP
        dtlaP = InStr(dtlaP + 1, dtlaAll, "event:" + dtlaEvent + ",")
    Loop
    DT_LastAt& = dtlaLast
End Function
Function DT_RowSession$ (dtrsEvent As String)
    Dim dtrsAll As String, dtrsAt As Long, dtrsP As Long
    dtrsAll = DT_AllRows$
    dtrsAt = DT_LastAt&(dtrsEvent)
    If dtrsAt = 0 Then DT_RowSession$ = "(no row)" : Exit Function
    dtrsP = _InStrRev(dtrsAt, dtrsAll, "{session:") + 9
    DT_RowSession$ = Mid$(dtrsAll, dtrsP, InStr(dtrsP, dtrsAll, ",") - dtrsP)
End Function

Print "--- 22. a --scene start and a row with no session both open one first (#548) ---"
' the CSV buffer fills only with a launch folder; it is inspected and cleared before any write
dtBatchN = 0 : dtEnds = 0 : dtScorePosts = 0
telemOn = -1 : ioReadOnly = -1 : telemFlags = "scene,boss" : telemSession = "" : telemCsvBuf = ""
telemCsvDir = "unused" : cliScene = "boss6" : score = 700 : levelNum = 6 : gameFrame = 1000
TELEM_SceneStart
TELEM_EnemyKilled
TELEM_BossReached
TC_Assert Len(telemSession) = 14, "22.01  a --scene start has a real id (" + telemSession + ")"
TC_Assert InStr(telemBatch, "event:session_start,") > 0 And InStr(telemBatch, "event:session_start,") < InStr(telemBatch, "event:enemy_killed,"), "22.02  session_start comes before the scene's first row"
TC_Assert InStr(DT_Data$("session_start"), "|flags=scene,boss|scene=boss6|start=scene|mode=arcade|attempt=0|resumed_from=0|tv=9") > 0, "22.03  session_start names the scene and how it began (" + DT_Data$("session_start") + ")"
TC_Assert DT_Count&(telemBatch, "session:,") = 0, "22.04  no row in the batch has an empty session"
TC_Assert DT_CsvFirst$(telemCsvBuf) = "session_start" And DT_CsvBlank&(telemCsvBuf) = 0, "22.05  the CSV starts with session_start and no line has an empty session"
telemCsvBuf = "" : telemCsvDir = ""
dtSid = telemSession
TELEM_EndOpen "frames"
TC_Assert dtEnds = 1 And InStr(DT_Data$("session_end"), "exit=frames|") = 1, "22.06  a --frames exit ends the open session (" + Left$(DT_Data$("session_end"), 20) + ")"
TC_Assert InStr(DT_Data$("boss_end"), "result=quit|") > 0 And DT_RowSession$("boss_end") = dtSid And DT_LastAt&("boss_end") < DT_LastAt&("session_end"), "22.06b a fight open at a --frames exit logs boss_end in the scene session, before session_end (" + DT_RowSession$("boss_end") + ")"
TC_Assert dtScorePosts = 0, "22.07  a scene run posts no score"
TELEM_EndOpen "quit"
TC_Assert dtEnds = 1 And Len(telemSession) = 0, "22.08  with no session open, TELEM_EndOpen does nothing"
dtBatchN = 0 : dtEnds = 0
TELEM_SceneStart
TELEM_BossReached
dtSid = telemSession
telemExitReason = "death" : TELEM_SessionEnd
TC_Assert dtEnds = 1 And InStr(DT_Data$("boss_end"), "result=death|") > 0 And DT_RowSession$("boss_end") = dtSid And Len(dtSid) = 14, "22.08b a scene run that dies in the fight logs boss_end result=death with its session id (" + DT_RowSession$("boss_end") + ")"
TC_Assert DT_LastAt&("boss_end") < DT_LastAt&("session_end") And DT_RowSession$("session_end") = dtSid, "22.08c and boss_end comes before that session's session_end"
TC_Assert DT_Count&(DT_AllRows$, "session:,") = 0, "22.08d no row with an empty session"
telemFlags = "" : cliScene = ""

dtBatchN = 0 : dtEnds = 0 : telemCsvDir = "unused" : telemCsvBuf = "" : gameFrame = 5000
TELEM_EnemyKilled
TC_Assert Len(telemSession) = 14 And telemStart = "lazy", "22.09  a row with no session opens one (lazy)"
TC_Assert InStr(telemBatch, "event:session_start,") > 0 And InStr(telemBatch, "event:session_start,") < InStr(telemBatch, "event:enemy_killed,"), "22.10  the lazy session_start comes before the row that opened it"
TC_Assert InStr(DT_Data$("session_start"), "|scene=|start=lazy|mode=arcade|attempt=0|resumed_from=0|tv=9") > 0, "22.11  and says it began lazily (" + DT_Data$("session_start") + ")"
TC_Assert DT_Count&(telemBatch, "session:,") = 0 And DT_CsvBlank&(telemCsvBuf) = 0 And DT_CsvFirst$(telemCsvBuf) = "session_start", "22.12  no empty session in the batch or the CSV"
TC_Assert telemT0 = 5000, "22.13  its elapsed time counts from the row that opened it"
telemCsvBuf = "" : telemCsvDir = ""
TELEM_EndOpen "restart"   ' what GAME_NewGame does first
TC_Assert dtEnds = 1 And dtScorePosts = 0 And InStr(DT_Data$("session_end"), "exit=restart|") = 1, "22.14  the next New Game ends it as exit=restart, with no score post"
TELEM_SessionStart
TC_Assert telemStart = "new" And InStr(DT_Data$("session_start"), "|scene=|start=new|mode=arcade|attempt=0|resumed_from=0|tv=9") > 0, "22.15  a New Game session says start=new and no scene"
telemExitReason = "quit" : TELEM_SessionEnd
telemOn = 0 : ioReadOnly = 0
Print ""


Print "--- 23. system_info follows session_start; perf aggregates frame times (#550) ---"
Dim dtSys As String, dtPi As Integer
dtSys = "os=linux|bits=64|arm=0|container=dev|ci=0|commit=abc1234|cc=qb64pe-4.5.0|net=0|desk=1920x1080|scr=320x240|snd_rate=48000|devices=3|pad=1|pad_layout=xpad"
settingFullscreen = 1 : volMusic = 0.3 : volSfx = 0.9 : volSpeech = 0.4 : settingNarration = 1 : settingNarrSpeed = 2
TELEM_SetSystem ""
DT_Telem
TC_Assert DT_Data$("system_info") = "(no row)", "23.01  no system info set (a test): no system_info row"
telemExitReason = "quit" : TELEM_SessionEnd
TELEM_SetSystem dtSys
DT_Telem
TC_Assert InStr(telemBatch, "event:session_start,") > 0 And InStr(telemBatch, "event:system_info,") > InStr(telemBatch, "event:session_start,"), "23.02  system_info comes right after session_start"
TC_Assert DT_Data$("system_info") = dtSys + "|fs=1|vol_music=30|vol_sfx=90|vol_speech=40|narr=1|narr_speed=2", "23.03  system_info is the startup text plus the settings (" + DT_Data$("system_info") + ")"
DT_Shape "system_info", "system_info"
TC_Assert InStr(DT_AllRows$, "event:perf,") = 0, "23.04  no frames measured: no perf row yet"
telemExitReason = "quit" : TELEM_SessionEnd
TC_Assert InStr(DT_AllRows$, "event:perf,") = 0, "23.05  a session with no frames measured logs no perf row"
' a build whose .env carries the BUILD_* keys (#555): arch and target join the row
TELEM_SetSystem "os=web|bits=32|arm=0|arch=wasm32|container=none|ci=0|commit=abc1234|cc=qbooster-0123456789ab|target=web-jspi|net=0|desk=1920x1080|scr=320x240|snd_rate=48000|devices=3|pad=0|pad_layout=none"
DT_Telem
DT_Shape "system_info/build", "system_info"
telemExitReason = "quit" : TELEM_SessionEnd
TELEM_SetSystem dtSys

' synthetic frames: 100 frames, busy 0.5..99.5 ms (one in each 1 ms bucket), gap 20 ms except
' three of 50 ms (2090 ms in all: 47.8 fps)
TELEM_PerfReset
For dtPi = 1 To 100
    If dtPi Mod 40 = 0 Or dtPi = 1 Then TELEM_PerfAdd dtPi - 0.5, 50 Else TELEM_PerfAdd dtPi - 0.5, 20
Next dtPi
TC_Assert telemPerfN = 100 And telemPerfGapN = 100, "23.06  100 frames counted"
TC_Assert TELEM_PerfP95& = 95, "23.07  p95 of busy 0.5..99.5 ms is the 95 ms bucket (" + LTrim$(Str$(TELEM_PerfP95&)) + ")"
TC_Assert telemPerfOver = 83, "23.08  83 frames over the 16.7 ms budget (16.5 is not; " + LTrim$(Str$(telemPerfOver)) + ")"
TC_Assert telemPerfLate = 3, "23.09  three gaps over 25 ms are late"
telemPerfPaced = -1
TC_Assert TELEM_Perf$ = "frames=100|fps=47.8|busy_avg=50.0|busy_p95=95|busy_max=99.5|over=83|gap_max=50.0|late=3|paced=1", "23.10  the perf text (" + TELEM_Perf$ + ")"
TELEM_PerfReset
TELEM_PerfAdd 150, -1
TELEM_PerfAdd 2, 16
TC_Assert TELEM_PerfP95& = 100 And telemPerfGapN = 1 And telemPerfBusyMax = 150, "23.11  over 100 ms lands in the last bucket; an unknown gap is left out"
TC_Assert InStr(TELEM_Perf$, "|fps=62.5|") > 0, "23.12  fps comes from the known gaps only (" + TELEM_Perf$ + ")"
TELEM_PerfReset
TC_Assert TELEM_Perf$ = "frames=0|fps=0.0|busy_avg=0.0|busy_p95=0|busy_max=0.0|over=0|gap_max=0.0|late=0|paced=1", "23.13  no frames: zeros, no division by zero"
TC_Assert TELEM_PerfMs!(86399.99#, 0.01#) > 19.9 And TELEM_PerfMs!(86399.99#, 0.01#) < 20.1, "23.14  a reading across midnight still gives the 20 ms between"

DT_Telem
For dtPi = 1 To 600 : TELEM_PerfAdd 99.9, 999.9 : Next dtPi
telemExitReason = "quit" : TELEM_SessionEnd
DT_Shape "perf", "perf"
TC_Assert InStr(DT_AllRows$, "event:perf,") < InStr(DT_AllRows$, "event:session_end,"), "23.15  perf comes before session_end"
TC_Assert Len(DT_Data$("perf")) < 1024 And Len(DT_Data$("system_info")) < 1024, "23.16  both rows fit the Worker's 1024-character data cap"
TC_Assert InStr(DT_Data$("system_info"), ",") = 0 And InStr(DT_Data$("perf"), ",") = 0, "23.17  no comma in either row (it would split the CSV)"
TELEM_SetSystem "" : telemPerfPaced = 0
telemOn = 0 : ioReadOnly = 0
Print ""

Print "--- 24. no consent: rows stay local, nothing is sent (#550) ---"
telemConsent = 0
DT_Telem
telemCsvDir = "unused" : telemCsvBuf = ""
TELEM_EnemyKilled
TC_Assert Len(telemBatch) = 0, "24.01  with no consent, rows go into no network batch"
TC_Assert InStr(telemCsvBuf, ",enemy_killed,") > 0, "24.02  but they still reach the local CSV"
telemCsvBuf = "" : telemCsvDir = ""
telemExitReason = "quit" : TELEM_SessionEnd
TC_Assert dtBatchN = 0 And dtScorePosts = 0, "24.03  and the session end posts no batch and no score"
telemConsent = -1
telemOn = 0 : ioReadOnly = 0
Print ""
Print "--- 25. Story mode: session_start says so, story_saved, and no score post (#559) ---"
runMode = MODE_STORY : runAttempt = 3 : runResumedFrom = 2
DT_NewGame 1
TC_Assert InStr(DT_Data$("session_start"), "|start=new|mode=story|attempt=3|resumed_from=2|tv=9") > 0, "25.01  a resumed Story attempt: mode=story|attempt=3|resumed_from=2 (" + DT_Data$("session_start") + ")"
TELEM_StorySaved 3, 450, 12000, 61.7, 80, "1,0,2,0,0,0,0,0,0,0,0"
DT_Shape "story_saved", "story_saved"
TC_Assert DT_Data$("story_saved") = "chapter=3|credits=450|score=12000|fuel=61|shields=80|lv=1,0,2,0,0,0,0,0,0,0,0", "25.02  story_saved carries the snapshot (" + DT_Data$("story_saved") + ")"
telemExitReason = "death"
TELEM_SessionEnd
TC_Assert dtScorePosts = 0, "25.03  a Story run's end posts no score"
runMode = MODE_ARCADE : runAttempt = 0 : runResumedFrom = 0
TC_Assert TELEM_ScoreSkip$(MODE_STORY, -1, -1, -1, "new", "death", 500, "") = "story", "25.04  the skip reason is story"
TC_Assert TELEM_ScoreSkip$(MODE_STORY, 0, 0, 0, "scene", "frames", 0, "") = "story", "25.05  story comes first, whatever else holds"
TC_Assert TELEM_ScoreSkip$(MODE_ARCADE, -1, -1, -1, "new", "death", 500, "") = "", "25.06  a whole Arcade run with telemetry, credentials and consent posts"
TC_Assert TELEM_ScoreSkip$(MODE_ARCADE, 0, -1, -1, "new", "death", 500, "") = "telemetry off", "25.07  Arcade: telemetry off"
TC_Assert TELEM_ScoreSkip$(MODE_ARCADE, -1, 0, -1, "new", "death", 500, "") = "DB_URL/DB_KEY not set in .env", "25.08  Arcade: no credentials"
TC_Assert TELEM_ScoreSkip$(MODE_ARCADE, -1, -1, 0, "new", "death", 500, "") = "no consent", "25.09  Arcade: no consent"
TC_Assert TELEM_ScoreSkip$(MODE_ARCADE, -1, -1, -1, "scene", "death", 500, "") = "not a whole run (start=scene, exit=death)", "25.10  Arcade: a --scene run"
TC_Assert TELEM_ScoreSkip$(MODE_ARCADE, -1, -1, -1, "new", "death", 0, "") = "score=0", "25.11  Arcade: score 0"
DT_NewGame 1
TELEM_SessionEnd
TC_Assert dtScorePosts = 1, "25.12  an Arcade run still posts"
telemOn = 0 : ioReadOnly = 0
Print ""

Print "--- 26. a launch flag that can affect play keeps every score of the process offline (#619) ---"
DT_Posts "", -1
DT_Posts "--debug", -1
DT_Posts "--telem", -1
DT_Posts "--difficulty hard", -1
DT_Posts "--crawls", -1
DT_Posts "--realtime --gate-tutorial --script-override", -1
DT_Posts "--screenshot-at 60,120", -1
DT_Posts "--leaderboard-file board.json", -1
DT_Posts "--backdrop-dev", -1
DT_Posts "--thruster-dev", -1
DT_Posts "--speech-dev", -1
DT_Posts "--narrator-dev", -1
DT_Posts "--god", 0
DT_Posts "--nerf", 0
DT_Posts "--scene playing2", 0
DT_Posts "--credits 900", 0
DT_Posts "--ships 9", 0
DT_Posts "--shields 200", 0
DT_Posts "--fuel 900", 0
DT_Posts "--gig-gap 5", 0
DT_Posts "--pup shield", 0
DT_Posts "--seed 1", 0
DT_Posts "--frames 600", 0
DT_Posts "--bench b.txt", 0
DT_Posts "--input-script s.txt", 0
DT_Posts "--explode boss@20", 0
DT_Posts "--settings-dir /tmp/sss", 0
DT_Posts "--explosion-dev", 0
DT_Posts "--slingshot-dev", 0
DT_Posts "--pup-dev", 0
DT_Posts "--enemy-dev", 0
DT_Posts "--pilot-dev clean", 0
DT_Posts "--cam-dev", 0
DT_Posts "--boss-dev", 0
DT_Posts "--boss-dev old", 0
DT_Posts "--some-new-flag", 0
DT_Posts "--some-new-dev", 0
DT_Posts "--debug --difficulty easy --god", 0
' CLI_Parse finds these by substring, so they switch god mode on
DT_Posts "--god-mode", 0
DT_Posts "x--god", 0
DT_Posts "--difficulty=--god", 0
DT_Posts "--leaderboard-file --god", 0
TC_Assert DT_PostsWith%("--god") = 0, "26.01  the first run posts nothing"
DT_NewGame 1 : telemExitReason = "death" : TELEM_SessionEnd
TC_Assert dtScorePosts = 0, "26.02  nor does a later run from the title in the same process"
telemFlags = "god"
DT_NewGame 1
TC_Assert InStr(DT_Data$("session_start"), "|flags=god|") > 0, "26.03  its telemetry is still labelled flags=god"
telemExitReason = "death" : TELEM_SessionEnd
telemFlags = ""
TC_Assert TELEM_ScoreSkip$(MODE_ARCADE, -1, -1, -1, "new", "win", 500, "--god") = "launched with --god", "26.04  the skip reason names the flag"
TC_Assert TELEM_ScoreSkip$(MODE_STORY, -1, -1, -1, "new", "win", 500, "--god") = "story", "26.05  Story still says story"
cliScoreBlock = ""
telemOn = 0 : ioReadOnly = 0
Print ""
Print "=== " + LTrim$(Str$(tcPass + tcFail)) + " tests: " _
    + LTrim$(Str$(tcPass)) + " passed, " + LTrim$(Str$(tcFail)) + " failed ==="
If tcFail > 0 Then System 1 Else System 0
