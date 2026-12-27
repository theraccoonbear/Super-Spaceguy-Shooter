' levelcost_test.bas -- the level cost calculator (src/gameplay/levelcost.bas, #591)
'
' Works out every level's seconds, fuel and credits from the real data files at every difficulty
' and prints them as tables, with each level's phases at the default difficulty. Asserts only what
' is exact: the burn arithmetic, the phases of fixed length, the credits without near misses,
' minimum <= typical <= high, the formation sizes and the refusal of bad settings. The balance
' lines (the dock's quote today, the tank, what can be burned) are a report, not a check (#597).
'
' Build: ./tools/buildqb tests/levelcost_test.bas
' Run:   builds/levelcost_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/sequence.txt':'SEQTXT'
$EMBED:'assets/config/economy.ini':'CFGECONOMY'
$EMBED:'assets/config/upgrades.ini':'CFGUPGRADES'
$EMBED:'assets/config/abilities.ini':'CFGABILITIES'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/config/waves.ini':'CFGWAVES'
$EMBED:'assets/config/bosses.ini':'CFGBOSSES'
$EMBED:'assets/config/slingshot.ini':'CFGSLINGSHOT'
$EMBED:'assets/config/enemies.ini':'CFGENEMIES'

Sub DBG_Print (lctDbg As String) : End Sub
Sub TELEM_UpgradeBought (lctuI As String, lctuL As Integer, lctuP As Long) : End Sub
Sub TELEM_CreditBonus (lctcC As Long, lctcR As Double, lctcP As Long) : End Sub
Sub TELEM_ShipBonus (lctsS As Integer, lctsR As Long, lctsP As Long) : End Sub
Sub TELEM_RunFlag (lctrR As String, lctrL As Integer) : End Sub
Sub TELEM_FuelBought (lctfA As Integer, lctfP As Long, lctfU As Single, lctfM As Single, lctfC As Integer) : End Sub
Sub TELEM_ShieldBought (lctbA As Integer, lctbP As Long, lctbC As Integer) : End Sub
Sub TELEM_NoteFire (lctnM As Integer) : End Sub
Sub TELEM_NoteDodge : End Sub
Sub TELEM_NoteArmour (lctaN As Integer) : End Sub
Sub TELEM_PlayerDamaged : End Sub
Sub TELEM_PlayerDeath : End Sub
Sub TELEM_SessionEnd : End Sub
Sub TELEM_PhaseEnd (lcteE As String) : End Sub
Sub TELEM_PhaseStart (lctpN As String, lctpS As Integer) : End Sub
Sub SND_Hit : End Sub
Sub SND_Death : End Sub
Sub SND_Shoot : End Sub
Dim Shared fxShakeTimer As Integer, fxFlashTimer As Integer, xpIdPlayer As Integer
Sub XP_Spawn (lctxI As Integer, lctxX As Single, lctxY As Single, lctxZ As Single, lctxVX As Single, lctxVY As Single, lctxVZ As Single, lctxS As Single) : End Sub
Sub MUS_SetCue (lctmC As String) : End Sub
Sub CRAWL_Prep (lctwK As String, lctwH As Single) : End Sub
Sub SETTINGS_Save : End Sub
Sub GAME_StoryRunEnd (lctgW As Integer) : End Sub
Sub DOCK_Enter : End Sub
Sub SPK_Say (lctyS As String) : End Sub
Function GTEXT_Get$ (lcttK As String) : GTEXT_Get$ = "" : End Function

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/sys/sequence.bas'
'$INCLUDE:'../src/gameplay/credits.bas'
'$INCLUDE:'../src/gameplay/upgrades.bas'
'$INCLUDE:'../src/gameplay/supplies.bas'
'$INCLUDE:'../src/gameplay/wavetiming.bas'
'$INCLUDE:'../src/gameplay/bosshp.bas'
'$INCLUDE:'../src/gameplay/slingshot.bas'
'$INCLUDE:'../src/gameplay/enemyatk.bas'
'$INCLUDE:'../src/gameplay/roster.bas'
'$INCLUDE:'../src/3d/camrig.bas'
'$INCLUDE:'../src/gameplay/player.bas'
'$INCLUDE:'../src/gameplay/levelcost.bas'

Dim Shared lctPassed As Integer, lctFailed As Integer

Sub LCT_Assert (lctCond As Integer, lctName As String)
    If lctCond Then
        Print "PASS  " + lctName
        lctPassed = lctPassed + 1
    Else
        Print "FAIL  " + lctName
        lctFailed = lctFailed + 1
    End If
End Sub

Function LCT_Near% (lctA As Single, lctB As Single, lctTol As Single)
    LCT_Near% = (Abs(lctA - lctB) <= lctTol)
End Function

' lctfV with one decimal, right-aligned in lctfW columns.
Function LCT_F$ (lctfV As Single, lctfW As Integer)
    Dim lctfN As Long, lctfS As String
    lctfN = Int(lctfV * 10 + 0.5)
    lctfS = LTrim$(Str$(lctfN \ 10)) + "." + LTrim$(Str$(lctfN Mod 10))
    LCT_F$ = Right$(Space$(lctfW) + lctfS, lctfW)
End Function

Function LCT_N$ (lctnV As Long, lctnW As Integer)
    LCT_N$ = Right$(Space$(lctnW) + LTrim$(Str$(lctnV)), lctnW)
End Function

' Every loader at difficulty level lctuL, as GAME_LoadTuning does.
Function LCT_Use% (lctuL As String)
    LCT_Use% = 0
    DLV_Use lctuL
    If UPG_Load% = 0 Then Print upgLoadErr : Exit Function
    If SUP_Load% = 0 Then Print supLoadErr : Exit Function
    If WVT_Load% = 0 Then Print wvtLoadErr : Exit Function
    If BHP_Load% = 0 Then Print bhpLoadErr : Exit Function
    If SLG_Load% = 0 Then Print slgLoadErr : Exit Function
    If LVC_Load% = 0 Then Print lvcLoadErr : Exit Function
    UPG_Reset
    LCT_Use% = -1
End Function

' LVC_Load% with one key's value replaced.
Function LCT_LoadWith% (lctlKey As String, lctlVal As String)
    Dim lctlSrc As String, lctlP As Long, lctlQ As Long
    lctlSrc = _EMBEDDED$("CFGECONOMY")
    lctlP = InStr(lctlSrc, Chr$(10) + lctlKey + "=")
    lctlQ = InStr(lctlP + 1, lctlSrc, Chr$(10))
    cfgEconomy = CFG_Parse$(Left$(lctlSrc, lctlP) + lctlKey + "=" + lctlVal + Mid$(lctlSrc, lctlQ))
    LCT_LoadWith% = LVC_Load%
    cfgEconomy = CFG_Parse$(_EMBEDDED$("CFGECONOMY"))
End Function

' The phase of kind lctpK in the level just worked out, 0 when it has none.
Function LCT_Phase% (lctpK As String)
    Dim lctpI As Integer
    LCT_Phase% = 0
    For lctpI = 1 To lvcPhN
        If lvcPhKind(lctpI) = lctpK Then LCT_Phase% = lctpI : Exit Function
    Next lctpI
End Function

Dim lcOk As Integer, lcL As Integer, lcD As Integer, lcC As Integer, lcP As Integer, lcBad As Integer
Dim lcQuote As Single, lcMax As Single, lcFlag As String, lcMask As Integer, lcTot(1 To 3) As Single, lcSum As Single
Dim lcWant(1 To 6) As Long

Print "=== levelcost_test ==="
Print ""
SEQ_Load _EMBEDDED$("SEQTXT")
cfgDifficulty = CFG_Parse$(_EMBEDDED$("CFGDIFFICULTY"))
cfgEconomy = CFG_Parse$(_EMBEDDED$("CFGECONOMY"))
cfgUpgrades = CFG_Parse$(_EMBEDDED$("CFGUPGRADES"))
cfgAbilities = CFG_Parse$(_EMBEDDED$("CFGABILITIES"))
cfgWaves = CFG_Parse$(_EMBEDDED$("CFGWAVES"))
cfgBosses = CFG_Parse$(_EMBEDDED$("CFGBOSSES"))
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
lcOk = DLV_Load% : LCT_Assert lcOk <> 0 And DLV_Count% = 3, "difficulty.ini loads: 3 levels"
lcOk = EAT_Load%(_EMBEDDED$("CFGENEMIES")) : LCT_Assert lcOk <> 0, "enemies.ini loads"
lcOk = LCT_Use%("normal") : LCT_Assert lcOk <> 0, "every other loader, normal"
Print ""

Print "--- the report ---"
For lcD = 1 To DLV_Count%
    lcOk = LCT_Use%(DLV_LevelAt$(lcD)) : LCT_Assert lcOk <> 0, DLV_LevelAt$(lcD) + ": every loader"
    Print ""
    Print DLV_Name$(DLV_LevelAt$(lcD)) + "         seconds                 fuel              credits  near misses        dock quote"
    Print "level     min    typ   high      min    typ   high     earned    typ   high       today"
    LVC_Start 0
    For lcC = 1 To 3 : lcTot(lcC) = 0 : Next lcC
    For lcL = 1 To 6
        LVC_Level lcL
        lcOk = SEQ_JumpToLabel%("level" + LTrim$(Str$(lcL))) : levelNum = lcL - 1
        lcQuote = SUP_LegNeed!
        lcMax = 0
        For lcP = 1 To lvcPhN
            If lvcPhMax(lcP) = 0 And lvcPhKind(lcP) <> "exit" Then lcMax = -1 : Exit For
            lcMax = lcMax + lvcPhMax(lcP)
        Next lcP
        lcFlag = ""
        If lcMax > 0 And lcQuote > lcMax Then lcFlag = "  quote above the" + LCT_F$(lcMax, 6) + " that can be burned"
        If LVC_Fuel!(LVC_TYP) > fuelMax Then lcFlag = lcFlag + "  typical above the base tank"
        Print LCT_N$(lcL, 5) + LCT_F$(LVC_Secs!(1), 8) + LCT_F$(LVC_Secs!(2), 7) + LCT_F$(LVC_Secs!(3), 7) + LCT_F$(LVC_Fuel!(1), 9) + LCT_F$(LVC_Fuel!(2), 7) + LCT_F$(LVC_Fuel!(3), 7) + LCT_N$(LVC_Credits&, 11) + LCT_N$(LVC_NearCredits&(2), 7) + LCT_N$(LVC_NearCredits&(3), 7) + LCT_F$(lcQuote, 12) + lcFlag
        For lcC = 1 To 3 : lcTot(lcC) = lcTot(lcC) + LVC_Fuel!(lcC) : Next lcC
    Next lcL
    Print "  run" + Space$(22) + LCT_F$(lcTot(1), 9) + LCT_F$(lcTot(2), 7) + LCT_F$(lcTot(3), 7)
    Print ""
Next lcD
lcOk = LCT_Use%(DLV_Default$)
Print "phases at " + DLV_Name$(DLV_Default$) + ": seconds and fuel (min typ high), most that can be burned if the length is fixed"
LVC_Start 0
For lcL = 1 To 6
    LVC_Level lcL
    For lcP = 1 To lvcPhN
        Print LCT_N$(lcL, 5) + "  " + Left$(lvcPhKind(lcP) + Space$(10), 10) + LCT_F$(lvcPhFrames(lcP, 1) / 60, 7) + LCT_F$(lvcPhFrames(lcP, 2) / 60, 7) + LCT_F$(lvcPhFrames(lcP, 3) / 60, 7) + LCT_F$(lvcPhFuel(lcP, 1), 9) + LCT_F$(lvcPhFuel(lcP, 2), 7) + LCT_F$(lvcPhFuel(lcP, 3), 7) + LCT_F$(lvcPhMax(lcP), 9)
    Next lcP
Next lcL
Print ""

Print "--- burn arithmetic (normal) ---"
lcSum = (4021 - 2078) * PLAYER_FuelBurn!(0) + 2078 * PLAYER_FuelBurn!(-1)
LCT_Assert LCT_Near%(lcSum, 86.86, 0.01), "open flight, 4021 frames, 2078 manoeuvring: 86.9 (" + LTrim$(LCT_F$(lcSum, 8)) + ")"
lcSum = (2160 - 1462) * SLG_FuelBurn!(0) + 1462 * SLG_FuelBurn!(-1)
LCT_Assert LCT_Near%(lcSum, 21.1, 0.01), "slingshot, 2160 frames, 1462 steering: 21.1 (" + LTrim$(LCT_F$(lcSum, 8)) + ")"
Print ""

Print "--- phases of fixed length (normal) ---"
LVC_Start 0
LVC_Level 2
lcP = LCT_Phase%("lead")
LCT_Assert lvcPhFrames(lcP, 1) = 240 And lvcPhFrames(lcP, 3) = 240 And LCT_Near%(lvcPhMax(lcP), 240 * 0.0245, 0.001), "level 2's approach beat: 240 frames, at most 5.9 fuel"
lcP = LCT_Phase%("slingshot")
LCT_Assert lvcPhFrames(lcP, 1) = 2160 And lvcPhFrames(lcP, 3) = 2160 And LCT_Near%(lvcPhMax(lcP), 2160 * 0.013, 0.001), "its slingshot: 2160 frames, at most 28.1 fuel"
LCT_Assert lvcPhKind(lcP + 1) = "exit" And lvcPhFrames(lcP + 1, 2) = 210 And lvcPhFuel(lcP + 1, 3) = 0, "its exit: 210 frames burning nothing"
LVC_Level 4
LCT_Assert lvcPhN = 1 And LCT_Near%(lvcPhFrames(1, 1), 4800, 0.01) And LCT_Near%(lvcPhFrames(1, 3), 4800, 0.01), "level 4 is the asteroid field alone: 4800 frames"
LCT_Assert LCT_Near%(lvcPhMax(1), 117.6, 0.01) And LCT_Near%(LVC_Fuel!(LVC_MIN), 88.8, 0.01), "88.8 fuel without steering, at most 117.6"
Print ""

Print "--- credits without near misses ---"
lcWant(1) = 500 : lcWant(2) = 525 : lcWant(3) = 1100 : lcWant(4) = 600 : lcWant(5) = 1250 : lcWant(6) = 1400
For lcL = 1 To 6
    LVC_Level lcL
    LCT_Assert LVC_Credits& = lcWant(lcL), "level" + Str$(lcL) + ":" + Str$(lcWant(lcL))
Next lcL
Print ""

Print "--- every difficulty: minimum <= typical <= high ---"
For lcD = 1 To DLV_Count%
    lcOk = LCT_Use%(DLV_LevelAt$(lcD))
    lcBad = 0
    LVC_Start 0
    For lcL = 1 To 6
        LVC_Level lcL
        For lcC = 2 To 3
            If LVC_Secs!(lcC) < LVC_Secs!(lcC - 1) Or LVC_Fuel!(lcC) < LVC_Fuel!(lcC - 1) Or LVC_NearCredits&(lcC) < LVC_NearCredits&(lcC - 1) Then lcBad = lcBad + 1
            For lcP = 1 To lvcPhN
                If lvcPhFrames(lcP, lcC) < lvcPhFrames(lcP, lcC - 1) Then lcBad = lcBad + 1
                If lvcPhMax(lcP) > 0 And lvcPhFuel(lcP, lcC) > lvcPhMax(lcP) + 0.001 Then lcBad = lcBad + 1
            Next lcP
        Next lcC
        If LVC_Fuel!(LVC_MIN) <= 0 Or LVC_Credits& <= 0 Then lcBad = lcBad + 1
    Next lcL
    LCT_Assert lcBad = 0, DLV_LevelAt$(lcD) + ": seconds, fuel and near misses in order, no fixed phase past its most"
Next lcD
lcOk = LCT_Use%("normal")
Print ""

Print "--- formation sizes ---"
lcFlag = ""
For lcP = 0 To EAT_TYPES - 1
    For lcL = 1 To 6 : lcFlag = lcFlag + LTrim$(Str$(WVT_FormationSize%(lcP, lcL))) : Next lcL
    lcFlag = lcFlag + " "
Next lcP
LCT_Assert lcFlag = "111111 223333 233333 223333 222233 222333 ", "solo, arrow, hline, vcol, pincer, vwedge in stages 1-6: " + lcFlag
Print ""

Print "--- it leaves the game's state alone ---"
ROS_Enter "solo,vcol,arrow", "solo,vcol"
lcMask = rosMask * 64 + rosDebut
LVC_Level 6
LCT_Assert rosMask * 64 + rosDebut = lcMask, "the level's roster and debut are as they were"
LVC_Level 7
LCT_Assert lvcPhN = 0 And LVC_Fuel!(LVC_HIGH) = 0 And LVC_Credits& = 0, "a level sequence.txt does not have costs and earns nothing"
Print ""

Print "--- bad settings are refused ---"
lcOk = LCT_LoadWith%("lvc_steer", "0,0.5") : LCT_Assert lcOk = 0 And InStr(lvcLoadErr, "lvc_steer") > 0, "two values: " + lvcLoadErr
lcOk = LCT_LoadWith%("lvc_steer", "0,0.8,0.5") : LCT_Assert lcOk = 0, "high below typical"
lcOk = LCT_LoadWith%("lvc_boss_rate", "0.6,1,1.3") : LCT_Assert lcOk = 0, "a boss hit rate that rises toward high"
lcOk = LCT_LoadWith%("lvc_kill_share_typ", "0.8,0") : LCT_Assert lcOk = 0, "a kill share of 0"
lcOk = LCT_LoadWith%("lvc_kill_share_high", "1.5") : LCT_Assert lcOk = 0, "a kill share above 1 (one kill per fighter)"
lcOk = LVC_Load% : LCT_Assert lcOk <> 0 And lvcLoadErr = "", "the shipped file loads again"
Print ""

Print "=== " + LTrim$(Str$(lctPassed + lctFailed)) + " tests: " + LTrim$(Str$(lctPassed)) + " passed, " + LTrim$(Str$(lctFailed)) + " failed ==="
If lctFailed > 0 Then System 1 Else System 0
