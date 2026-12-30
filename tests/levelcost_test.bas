' levelcost_test.bas -- the level cost calculator (src/gameplay/levelcost.bas, #591)
'
' Works out every level's seconds, fuel and credits from the real data files at every difficulty
' and prints them as tables, with each level's phases at the default difficulty. Asserts only what
' is exact: the burn arithmetic, the phases of fixed length, the credits without near misses,
' minimum <= typical <= high, the formation sizes and the refusal of bad settings. The balance
' lines (the tank) are a report, not a check (#597). Then the dock (#592) on every level at every
' difficulty with these figures: the quote, the launch gate, the low-fuel warning, stranded on the
' last ship and with a spare one, and boss fights long enough for a quote above every tank.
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
Sub TELEM_BossDamage (lctdD As Integer, lctdL As Integer) : End Sub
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
'$INCLUDE:'../src/gameplay/bosscfg.bas'
'$INCLUDE:'../src/gameplay/bosshp.bas'
'$INCLUDE:'../src/gameplay/slingshot.bas'
'$INCLUDE:'../src/gameplay/enemyatk.bas'
'$INCLUDE:'../src/gameplay/roster.bas'
'$INCLUDE:'../src/3d/camrig.bas'
'$INCLUDE:'../src/gameplay/player.bas'
'$INCLUDE:'../src/gameplay/levelcost.bas'
'$INCLUDE:'../src/sys/inputscript.bas'
'$INCLUDE:'../src/sys/menunav.bas'
'$INCLUDE:'../src/state/pauselogic.bas'
'$INCLUDE:'../src/state/docklogic.bas'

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

' A dock visit before the level in use: lctdFuel in the tank, broke, lctdShips ships; the launch key
' pressed until the dock is left or a dialog opens. "L" warned first, "G" left, "A" the stranded
' dialog, "S" sent to REFUEL.
Function LCT_Leave$ (lctdFuel As Single, lctdShips As Integer)
    Dim lctdI As Integer, lctdR As Integer, lctdOut As String
    credits = 0 : fuelLevel = lctdFuel : lives = shieldMax : shipLives = lctdShips
    DOCK_Open
    For lctdI = 1 To 3
        lctdR = DOCK_Step%(0, 0, 0, 0, 0, -1)
        If lctdR = DOCK_LOW Then lctdOut = lctdOut + "L"
        If lctdR = DOCK_SHORT Then lctdOut = lctdOut + "S"
        If lctdR = DOCK_LEAVE Then lctdOut = lctdOut + "G" : Exit For
        If lctdR = DOCK_ASK Then lctdOut = lctdOut + "A" : Exit For
    Next lctdI
    LCT_Leave$ = lctdOut
End Function

' Replaces secs= of every boss fight.
Sub LCT_BossSecs (lctbSecs As String)
    Dim lctbI As Integer, lctbP As Integer, lctbQ As Integer
    For lctbI = 0 To seqCount - 1
        lctbP = InStr(seqSval$(lctbI), " secs=")
        If lctbP > 0 Then
            lctbQ = InStr(lctbP + 1, seqSval$(lctbI) + " ", " ")
            seqSval$(lctbI) = Left$(seqSval$(lctbI), lctbP) + "secs=" + lctbSecs + Mid$(seqSval$(lctbI), lctbQ)
        End If
    Next lctbI
End Sub

Dim lcGate As Single, lcWarn As Single, lcRamp As Single, lcText As String, lcTank As Integer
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
    Print DLV_Name$(DLV_LevelAt$(lcD)) + "         seconds                 fuel              credits  near misses   dock quote   gate"
    Print "level     min    typ   high      min    typ   high     earned    typ   high                     "
    LVC_Start 0
    For lcC = 1 To 3 : lcTot(lcC) = 0 : Next lcC
    diffTime = 0
    For lcL = 1 To 6
        levelNum = lcL - 1
        lcQuote = SUP_LegNeed! : lcGate = SUP_LegGate!
        LVC_Start diffTime
        LVC_Level lcL
        diffTime = lvcTicks(LVC_TYP)
        lcMax = 0
        For lcP = 1 To lvcPhN
            If lvcPhMax(lcP) = 0 And lvcPhKind(lcP) <> "exit" Then lcMax = -1 : Exit For
            lcMax = lcMax + lvcPhMax(lcP)
        Next lcP
        lcFlag = ""
        If lcMax > 0 And lcQuote > lcMax Then lcFlag = "  quote above the" + LCT_F$(lcMax, 6) + " that can be burned"
        If LVC_Fuel!(LVC_TYP) > fuelMax Then lcFlag = lcFlag + "  typical above the base tank"
        Print LCT_N$(lcL, 5) + LCT_F$(LVC_Secs!(1), 8) + LCT_F$(LVC_Secs!(2), 7) + LCT_F$(LVC_Secs!(3), 7) + LCT_F$(LVC_Fuel!(1), 9) + LCT_F$(LVC_Fuel!(2), 7) + LCT_F$(LVC_Fuel!(3), 7) + LCT_N$(LVC_Credits&, 11) + LCT_N$(LVC_NearCredits&(2), 7) + LCT_N$(LVC_NearCredits&(3), 7) + LCT_F$(lcQuote, 12) + LCT_F$(lcGate, 7) + lcFlag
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

Print "--- boss fights last as long as the boss's own hit points ask (#432) ---"
LVC_Start 0
For lcL = 3 To 6
    LVC_Level lcL
    lcP = LCT_Phase%("boss")
    If lcP > 0 Then
        lcSum = lvcPhFrames(lcP, LVC_TYP)
        settingNerf = -1
        LVC_Level lcL
        settingNerf = 0
        lcMax = BOSS_WARN_FRAMES + 2 * BHP_ShieldFrames&(0) + BOSS_END_FRAMES
        LCT_Assert LCT_Near%(lvcPhFrames(lcP, LVC_TYP), lcMax + (lcSum - lcMax) * 0.1, 0.5), "level" + Str$(lcL) + "'s boss:" + LCT_F$(lcSum / 60, 5) + " s, a tenth of the hits under --nerf" + LCT_F$(lvcPhFrames(lcP, LVC_TYP) / 60, 5) + " s"
    End If
Next lcL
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

Print "--- the dock before every level, every difficulty (#592) ---"
For lcD = 1 To DLV_Count%
    lcOk = LCT_Use%(DLV_LevelAt$(lcD))
    diffTime = 0
    For lcL = 1 To 6
        levelNum = lcL - 1
        lcFlag = DLV_LevelAt$(lcD) + " level" + Str$(lcL)
        lcQuote = SUP_LegNeed! : lcGate = SUP_LegGate!
        LVC_Start diffTime
        LVC_Level lcL
        lcSum = LVC_Fuel!(LVC_TYP) * 1.15 : lcMax = 0
        For lcP = 1 To lvcPhN
            If lvcPhMax(lcP) > 0 And lvcPhFuel(lcP, LVC_TYP) * 1.15 > lvcPhMax(lcP) Then lcMax = lcMax + lvcPhFuel(lcP, LVC_TYP) * 1.15 - lvcPhMax(lcP)
        Next lcP
        LCT_Assert LCT_Near%(lcQuote, lcSum - lcMax, 0.01) And lcQuote > LVC_Fuel!(LVC_TYP), lcFlag + ": quote" + LCT_F$(lcQuote, 6) + ", the typical" + LCT_F$(LVC_Fuel!(LVC_TYP), 6) + " + 15%, less" + LCT_F$(lcMax, 4) + " that cannot be burned"
        If lcL = 4 Then LCT_Assert LCT_Near%(lcQuote, lvcPhMax(1), 0.01), lcFlag + ": the whole field at full steering, no more"
        LCT_Assert LCT_Near%(lcGate, LVC_Fuel!(LVC_MIN), 0.01) And lcGate <= 100 And lcGate < lcQuote, lcFlag + ": gate" + LCT_F$(lcGate, 5) + ", the minimum, within the base tank"
        lcRamp = lvcTicks(LVC_TYP)
        lcWarn = lcQuote : If lcWarn > fuelMax Then lcWarn = fuelMax
        lcWarn = (lcGate + lcWarn) / 2
        lcText = LCT_Leave$(lcWarn, 1)
        LCT_Assert lcText = "LG" And Left$(DOCK_LaunchText$, 9) = "LOW FUEL:" And Len(DOCK_LaunchText$) <= 25, lcFlag + ":" + LCT_F$(lcWarn, 6) + " fuel, broke, the last ship: warned, then launches (" + DOCK_LaunchText$ + ")"
        LCT_Assert Right$(LCT_Leave$(fuelMax, 1), 1) = "G", lcFlag + ": a full base tank always launches"
        lcText = LCT_Leave$(lcGate - 2, 1)
        LCT_Assert lcText = "A" And dockAskTwo = 0, lcFlag + ": under the gate, broke, the last ship: stranded"
        lcText = LCT_Leave$(lcGate - 2, 2)
        LCT_Assert lcText = "A" And dockAskTwo <> 0, lcFlag + ": with a spare ship it offers BURN"
        diffTime = lcRamp
    Next lcL
Next lcD
Print ""

Print "--- boss fights so long that the quote passes every tank (#547, #593) ---"
LCT_BossSecs "130"
For lcD = 1 To DLV_Count%
    lcOk = LCT_Use%(DLV_LevelAt$(lcD))
    diffTime = 0
    For lcL = 5 To 6
        levelNum = lcL - 1
        For lcTank = 0 To upgMax(UPG_FUEL) Step upgMax(UPG_FUEL)
            upgLevel(UPG_FUEL) = lcTank : UPG_Apply
            lcFlag = DLV_LevelAt$(lcD) + " level" + Str$(lcL) + ", tank" + Str$(fuelMax)
            lcQuote = SUP_LegNeed! : lcGate = SUP_LegGate!
            LCT_Assert lcQuote > 160 And lcGate <= fuelMax, lcFlag + ": quote" + LCT_F$(lcQuote, 6) + ", gate" + LCT_F$(lcGate, 6)
            lcText = LCT_Leave$(fuelMax, 1)
            LCT_Assert lcText = "LG" And DOCK_LaunchText$ = "TANK FULL: MAY RUN DRY", lcFlag + ": full, broke, the last ship: launches (" + DOCK_LaunchText$ + ")"
            LCT_Assert Sgn(InStr(DOCK_TankWarnText$(fuelMax), "UPGRADE")) = -(lcTank = 0), lcFlag + ": " + DOCK_TankWarnText$(fuelMax)
        Next lcTank
        lcText = LCT_Leave$(lcGate + 1, 1)
        LCT_Assert lcText = "LG", lcFlag + ": just over the gate, broke, the last ship: launches (" + DOCK_LaunchText$ + ")"
    Next lcL
Next lcD
SEQ_Load _EMBEDDED$("SEQTXT")
lcOk = LCT_Use%("normal") : levelNum = 1 : diffTime = 0
lcQuote = SUP_LegNeed!
diffTime = 1000 : lcSum = SUP_LegNeed!
settingNerf = -1 : lcMax = SUP_LegNeed!
settingNerf = 0 : diffTime = 0 : lcGate = SUP_LegNeed!
LCT_Assert lcSum < lcQuote And lcMax < lcSum And lcGate = lcQuote, "level 2's quote follows the ramp and --nerf:" + LCT_F$(lcQuote, 6) + ", late in the ramp" + LCT_F$(lcSum, 6) + ", then nerfed" + LCT_F$(lcMax, 6)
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
