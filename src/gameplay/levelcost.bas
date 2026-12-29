' levelcost.bas -- what a level costs and earns, worked out from the game data without playing (#591)
'
' Walks the PLAY tasks of a "levelN" block of assets/sequence.txt and gives its seconds, fuel and
' credits for three pilots: the minimum (every enemy shot down as soon as a shot can reach it, no
' steering), the typical one and a high one. Every rule comes from the module that owns it
' (wavetiming.bas, roster.bas, slingshot.bas, bosshp.bas, bosscfg.bas, player.bas, sequence.bas, credits.bas) at
' the difficulty level in use; what depends on the player is lvc_* in assets/config/economy.ini.
' No drawing and no input; it writes only its own lvc* results.
'   ok = LVC_Load%          read the lvc_* keys (after CFG_Parse$ of economy.ini); 0 + lvcLoadErr
'   LVC_Start ticks         the difficulty ramp's diffTime before the next LVC_Level (0 for a new run)
'   LVC_Level n             work out level n; the ramp carries on into the next LVC_Level
'   s = LVC_Secs!(c)        seconds of play for case c (LVC_MIN, LVC_TYP, LVC_HIGH)
'   f = LVC_Fuel!(c)        fuel burnt
'   n = LVC_Credits&        credits earned whatever the pilot: kills, boss, asteroid field, stage clear
'   n = LVC_NearCredits&(c) credits from near misses, on top
'   f = LVC_Quote!(n)       what the dock advises for level n, from the ramp as it stands now (#592)
'   f = LVC_Least!(n)       the least fuel level n can be flown on, from the same ramp
' Each phase is in lvcPh*(1 To lvcPhN). lvcPhMax is the most fuel a phase of fixed length can burn
' (0 when its length depends on the pilot).
' Not modelled: ships lost, power-ups, wormhole loops, rocks destroyed by the nova, and the planet
' arrival's few seconds of ramp.
' Local variable prefix: lvc*

Const LVC_MIN = 1
Const LVC_TYP = 2
Const LVC_HIGH = 3
Const LVC_MAX_PH = 12
Const LVC_MAX_CH = 16
Const LVC_ROLLS = 240       ' evenly spaced rolls that turn ROS_Pick% into the odds of each type
Const LVC_MAX_WAVES = 2000

Dim Shared lvcLoadErr As String
Dim Shared lvcShare(1 To 3, 1 To LVC_MAX_CH) As Single, lvcShareN(1 To 3) As Integer
Dim Shared lvcSteer(1 To 3) As Single, lvcSlgSteer(1 To 3) As Single, lvcLag(1 To 3) As Single
Dim Shared lvcClear(1 To 3) As Single, lvcBossRate(1 To 3) As Single, lvcNear(1 To 3) As Single
Dim Shared lvcTicks(1 To 3) As Single
Dim Shared lvcPhN As Integer, lvcPhKind(1 To LVC_MAX_PH) As String
Dim Shared lvcPhFrames(1 To LVC_MAX_PH, 1 To 3) As Single, lvcPhFuel(1 To LVC_MAX_PH, 1 To 3) As Single
Dim Shared lvcPhMax(1 To LVC_MAX_PH) As Single
Dim Shared lvcCr As Long, lvcCrNear(1 To 3) As Long
Dim Shared lvcAskN As Integer, lvcAskTicks As Single, lvcAskNerf As Integer, lvcAskQuote As Single, lvcAskLeast As Single
Dim Shared lvcOdds(0 To EAT_TYPES, 0 To EAT_TYPES - 1) As Single   ' (previous type + 1, next type)

' Three values, minimum, typical, high, each within lvctLo..lvctHi and never falling (lvctDir 1) or
' never rising (-1) from one to the next.
Function LVC_Three% (lvctKey As String, lvctOut() As Single, lvctLo As Single, lvctHi As Single, lvctDir As Integer)
    Dim lvctV(1 To 4) As String, lvctN As Integer, lvctI As Integer
    LVC_Three% = 0
    UPG_Split CFG_Get$(cfgEconomy, lvctKey), ",", lvctV(), lvctN
    lvcLoadErr = "config/economy.ini " + lvctKey + " needs 3 values (minimum, typical, high) in order," + Str$(lvctLo) + " to" + Str$(lvctHi)
    If lvctN <> 3 Then Exit Function
    For lvctI = 1 To 3
        lvctOut(lvctI) = Val(lvctV(lvctI))
        If lvctOut(lvctI) < lvctLo Or lvctOut(lvctI) > lvctHi Then Exit Function
        If lvctI > 1 Then
            If (lvctOut(lvctI) - lvctOut(lvctI - 1)) * lvctDir < 0 Then Exit Function
        End If
    Next lvctI
    lvcLoadErr = ""
    LVC_Three% = -1
End Function

Function LVC_Load%
    Dim lvclC As Integer, lvclI As Integer, lvclN As Integer, lvclKey As String, lvclV(1 To LVC_MAX_CH) As String
    LVC_Load% = 0
    lvcAskN = 0
    For lvclC = LVC_MIN To LVC_HIGH
        lvclKey = "lvc_kill_share_" + LVC_CaseName$(lvclC)
        UPG_Split CFG_Get$(cfgEconomy, lvclKey), ",", lvclV(), lvclN
        lvcLoadErr = "config/economy.ini " + lvclKey + ": one or more values above 0, at most 1"
        If lvclN < 1 Then Exit Function
        For lvclI = 1 To lvclN
            lvcShare(lvclC, lvclI) = Val(lvclV(lvclI))
            If lvcShare(lvclC, lvclI) <= 0 Or lvcShare(lvclC, lvclI) > 1 Then Exit Function
        Next lvclI
        lvcShareN(lvclC) = lvclN
    Next lvclC
    If LVC_Three%("lvc_steer", lvcSteer(), 0, 1, 1) = 0 Then Exit Function
    If LVC_Three%("lvc_slg_steer", lvcSlgSteer(), 0, 1, 1) = 0 Then Exit Function
    If LVC_Three%("lvc_kill_lag", lvcLag(), 0, 60, 1) = 0 Then Exit Function
    If LVC_Three%("lvc_clear", lvcClear(), 0, 1, 1) = 0 Then Exit Function
    If LVC_Three%("lvc_boss_rate", lvcBossRate(), 0.01, 100, -1) = 0 Then Exit Function
    If LVC_Three%("lvc_ast_near", lvcNear(), 0, 1000, 1) = 0 Then Exit Function
    LVC_Load% = -1
End Function

Function LVC_CaseName$ (lvccnC As Integer)
    Select Case lvccnC
        Case LVC_MIN : LVC_CaseName$ = "min"
        Case LVC_TYP : LVC_CaseName$ = "typ"
        Case Else : LVC_CaseName$ = "high"
    End Select
End Function

Sub LVC_Start (lvcsTicks As Single)
    Dim lvcsC As Integer
    For lvcsC = LVC_MIN To LVC_HIGH : lvcTicks(lvcsC) = lvcsTicks : Next lvcsC
End Sub

' Adds a phase: frames per case in lvcaFr(), a frame burning lvcaB0, or lvcaB1 while steering, over
' the share lvcaSt() of the frames. The ramp moves on by the phase's length.
Sub LVC_Add (lvcaKind As String, lvcaFr() As Single, lvcaSt() As Single, lvcaB0 As Single, lvcaB1 As Single, lvcaFixed As Integer)
    Dim lvcaC As Integer
    If lvcPhN >= LVC_MAX_PH Then Exit Sub
    lvcPhN = lvcPhN + 1
    lvcPhKind(lvcPhN) = lvcaKind
    For lvcaC = LVC_MIN To LVC_HIGH
        lvcPhFrames(lvcPhN, lvcaC) = lvcaFr(lvcaC)
        lvcPhFuel(lvcPhN, lvcaC) = lvcaFr(lvcaC) * (lvcaB0 + (lvcaB1 - lvcaB0) * lvcaSt(lvcaC))
        lvcTicks(lvcaC) = lvcTicks(lvcaC) + lvcaFr(lvcaC) * WVT_TICK
    Next lvcaC
    If lvcaFixed Then lvcPhMax(lvcPhN) = lvcaFr(LVC_HIGH) * lvcaB1 Else lvcPhMax(lvcPhN) = 0
End Sub

' The same length for every pilot.
Sub LVC_AddFixed (lvcfKind As String, lvcfFrames As Single, lvcfSt() As Single, lvcfB0 As Single, lvcfB1 As Single)
    Dim lvcfFr(1 To 3) As Single, lvcfC As Integer
    For lvcfC = LVC_MIN To LVC_HIGH : lvcfFr(lvcfC) = lvcfFrames : Next lvcfC
    LVC_Add lvcfKind, lvcfFr(), lvcfSt(), lvcfB0, lvcfB1, -1
End Sub

Sub LVC_Level (lvcvLvl As Integer)
    Dim lvcvB As Integer, lvcvI As Integer, lvcvC As Integer, lvcvFr(1 To 3) As Single
    Dim lvcvKills As Long, lvcvGrace As Single, lvcvB0 As Single, lvcvB1 As Single, lvcvMask As Integer, lvcvDebut As Integer, lvcvHp As Integer
    lvcPhN = 0 : lvcCr = 0
    For lvcvC = LVC_MIN To LVC_HIGH
        lvcCrNear(lvcvC) = 0
        If lvcTicks(lvcvC) < SEQ_DiffFloor!(lvcvLvl) Then lvcTicks(lvcvC) = SEQ_DiffFloor!(lvcvLvl)
    Next lvcvC
    lvcvB = SEQ_FindBlock%("level" + LTrim$(Str$(lvcvLvl)))
    If lvcvB < 0 Then Exit Sub
    lvcvB0 = PLAYER_FuelBurn!(0) : lvcvB1 = PLAYER_FuelBurn!(-1)
    For lvcvI = seqBlkFirst(lvcvB) To seqBlkFirst(lvcvB) + seqBlkLen(lvcvB) - 1
        If seqKind(lvcvI) = SEQ_ARRIVE Then lvcCr = lvcCr + crStage
        If seqKind(lvcvI) = SEQ_PLAY Then
            Select Case LCase$(SEQ_GetKV$(seqSval$(lvcvI), "type"))
                Case "combat"
                    lvcvKills = SEQ_KillTarget&(lvcvI)
                    lvcCr = lvcCr + lvcvKills * crKill
                    lvcvGrace = 0
                    If SEQ_BlockPlay$(lvcvI, -1) = "slingshot" Then lvcvGrace = slgExitGrace * 60
                    lvcvMask = rosMask : lvcvDebut = rosDebut
                    ROS_Enter SEQ_GetKV$(seqSval$(lvcvI), "roster"), SEQ_PrevRoster$(lvcvI)
                    LVC_Odds
                    For lvcvC = LVC_MIN To LVC_HIGH
                        lvcvFr(lvcvC) = lvcvGrace + LVC_CombatFrames!(lvcvC, lvcvLvl, lvcvKills, lvcvGrace)
                    Next lvcvC
                    rosMask = lvcvMask : rosDebut = lvcvDebut
                    LVC_Add "combat", lvcvFr(), lvcSteer(), lvcvB0, lvcvB1, 0
                    If SEQ_BlockPlay$(lvcvI, 1) = "slingshot" Then LVC_AddFixed "lead", CSng(slgLeadFrames), lvcSteer(), lvcvB0, lvcvB1
                Case "slingshot"
                    LVC_AddFixed "slingshot", SLG_Secs!(settingNerf) * 60, lvcSlgSteer(), SLG_FuelBurn!(0) * dlvFFuelBurn, SLG_FuelBurn!(-1) * dlvFFuelBurn
                    LVC_AddFixed "exit", CSng(slgExitFrames), lvcSlgSteer(), 0, 0
                Case "asteroid"
                    LVC_AddFixed "asteroid", WVT_AstTicks!(settingNerf) / WVT_TICK, lvcSteer(), lvcvB0, lvcvB1
                    lvcCr = lvcCr + crAstSurvive
                    For lvcvC = LVC_MIN To LVC_HIGH
                        lvcCrNear(lvcvC) = lvcCrNear(lvcvC) + CLng(lvcNear(lvcvC) * WVT_AstTicks!(settingNerf) / WVT_AstTicks!(0)) * crAstNear
                    Next lvcvC
                Case "boss"
                    lvcvHp = Val(SEQ_GetKV$(seqSval$(lvcvI), "hp"))
                    If lvcvHp <= 0 Then lvcvHp = BCF_Get!(BCF_BossIdx%(SEQ_GetKV$(seqSval$(lvcvI), "model")), BCF_HP, 1)
                    For lvcvC = LVC_MIN To LVC_HIGH
                        lvcvFr(lvcvC) = LVC_BossFrames!(lvcvC, lvcvHp, Val(SEQ_GetKV$(seqSval$(lvcvI), "secs")))
                    Next lvcvC
                    LVC_Add "boss", lvcvFr(), lvcSteer(), lvcvB0, lvcvB1, 0
                    lvcCr = lvcCr + crBoss
            End Select
        End If
    Next lvcvI
End Sub

' Fills lvcOdds from ROS_Pick% for the roster ROS_Enter set.
Sub LVC_Odds
    Dim lvcoP As Integer, lvcoT As Integer, lvcoK As Integer
    For lvcoP = 0 To EAT_TYPES
        For lvcoT = 0 To EAT_TYPES - 1 : lvcOdds(lvcoP, lvcoT) = 0 : Next lvcoT
        For lvcoK = 0 To LVC_ROLLS - 1
            lvcoT = ROS_Pick%(lvcoP - 1, eatDebutW, (lvcoK + 0.5) / LVC_ROLLS)
            lvcOdds(lvcoP, lvcoT) = lvcOdds(lvcoP, lvcoT) + 1 / LVC_ROLLS
        Next lvcoK
    Next lvcoP
End Sub

' Frames of a combat after any grace: the waves until lvcqKills are down, the last one's kill lag,
' then the clear-out. One kill per fighter. The minimum meets the largest formation of the roster
' in every wave, the others the average one.
Function LVC_CombatFrames! (lvcqC As Integer, lvcqLvl As Integer, lvcqKills As Long, lvcqGrace As Single)
    Dim lvcqT As Single, lvcqD As Single, lvcqGap As Single, lvcqDown As Single, lvcqSize As Single, lvcqOne As Single
    Dim lvcqN As Integer, lvcqA As Integer, lvcqB As Integer, lvcqShare As Single
    Dim lvcqP(0 To EAT_TYPES - 1) As Single, lvcqQ(0 To EAT_TYPES - 1) As Single
    lvcqShare = lvcShare(lvcqC, WVT_StageIdx%(lvcqLvl, lvcShareN(lvcqC)))
    lvcqD = lvcTicks(lvcqC) + lvcqGrace * WVT_TICK
    Do
        ' the gap shrinks as the ramp climbs: taken at the ramp it ends on
        lvcqGap = WVT_GapTicks!(lvcqN, SEQ_DiffScale!(lvcqD), lvcqLvl)
        lvcqGap = WVT_GapTicks!(lvcqN, SEQ_DiffScale!(lvcqD + lvcqGap), lvcqLvl)
        lvcqD = lvcqD + lvcqGap
        lvcqT = lvcqT + lvcqGap / WVT_TICK
        ' the odds of each type for this wave
        For lvcqB = 0 To EAT_TYPES - 1
            lvcqQ(lvcqB) = 0
            If lvcqN = 0 Then
                If ROS_FirstDebut% >= 0 Then lvcqQ(lvcqB) = -(lvcqB = ROS_FirstDebut%) Else lvcqQ(lvcqB) = lvcOdds(0, lvcqB)
            Else
                For lvcqA = 0 To EAT_TYPES - 1
                    lvcqQ(lvcqB) = lvcqQ(lvcqB) + lvcqP(lvcqA) * lvcOdds(lvcqA + 1, lvcqB)
                Next lvcqA
            End If
        Next lvcqB
        lvcqSize = 0
        For lvcqB = 0 To EAT_TYPES - 1
            lvcqP(lvcqB) = lvcqQ(lvcqB)
            lvcqOne = WVT_WaveSize%(lvcqN, lvcqLvl, WVT_FormationSize%(lvcqB, lvcqLvl))
            If lvcqC <> LVC_MIN Then
                lvcqSize = lvcqSize + lvcqP(lvcqB) * lvcqOne
            ElseIf (rosMask And (2 ^ lvcqB)) <> 0 And lvcqOne > lvcqSize Then
                lvcqSize = lvcqOne
            End If
        Next lvcqB
        lvcqDown = lvcqDown + lvcqSize * lvcqShare
        lvcqN = lvcqN + 1
    Loop While lvcqDown < lvcqKills - 0.001 And lvcqN < LVC_MAX_WAVES
    LVC_CombatFrames! = lvcqT + lvcLag(lvcqC) * 60 + wvtClear + (wvtClearMax - wvtClear) * lvcClear(lvcqC)
End Function

' Frames of a boss fight, from the warning to the arrival. The typical fight at Normal is its secs=
' (else fuel_boss_secs); what is left of it without the fixed parts (warning, two phase shields,
' the end) is time spent hitting the boss, which grows with its hit points and shrinks with the
' pilot's hit rate. The one place that decides a fight's length: #593 replaces it with the guns.
Function LVC_BossFrames! (lvcbC As Integer, lvcbHp As Integer, lvcbSecs As Single)
    Dim lvcbFixed As Single, lvcbHit As Single
    lvcbFixed = BOSS_WARN_FRAMES + 2 * BHP_ShieldFrames&(0) + BOSS_END_FRAMES
    lvcbHit = lvcbSecs * 60
    If lvcbHit <= 0 Then lvcbHit = supBossSecs / supBossHpMult * 60
    lvcbHit = lvcbHit - lvcbFixed
    If lvcbHit < 60 Then lvcbHit = 60
    lvcbHit = lvcbHit * supBossHpMult * BHP_MaxHP%(lvcbHp, settingNerf) / BHP_MaxHP%(lvcbHp, 0)
    LVC_BossFrames! = lvcbFixed + lvcbHit / lvcBossRate(lvcbC)
End Function

Function LVC_Secs! (lvcscC As Integer)
    Dim lvcscI As Integer, lvcscS As Single
    For lvcscI = 1 To lvcPhN : lvcscS = lvcscS + lvcPhFrames(lvcscI, lvcscC) : Next lvcscI
    LVC_Secs! = lvcscS / 60
End Function

Function LVC_Fuel! (lvcfuC As Integer)
    Dim lvcfuI As Integer, lvcfuS As Single
    For lvcfuI = 1 To lvcPhN : lvcfuS = lvcfuS + lvcPhFuel(lvcfuI, lvcfuC) : Next lvcfuI
    LVC_Fuel! = lvcfuS
End Function

' Works out level n for LVC_Quote! and LVC_Least!. Kept until the level, the ramp or --nerf changes or
' the tuning is loaded again: a level takes milliseconds and the dock asks several times a frame.
Sub LVC_Ask (lvckN As Integer)
    Dim lvckI As Integer, lvckF As Single
    If lvckN = lvcAskN And diffTime = lvcAskTicks And settingNerf = lvcAskNerf Then Exit Sub
    lvcAskN = lvckN : lvcAskTicks = diffTime : lvcAskNerf = settingNerf
    LVC_Start diffTime
    LVC_Level lvckN
    lvcAskLeast = LVC_Fuel!(LVC_MIN)
    lvcAskQuote = 0
    For lvckI = 1 To lvcPhN
        lvckF = lvcPhFuel(lvckI, LVC_TYP) * supMargin
        If lvcPhMax(lvckI) > 0 And lvckF > lvcPhMax(lvckI) Then lvckF = lvcPhMax(lvckI)
        lvcAskQuote = lvcAskQuote + lvckF
    Next lvckI
End Sub

' The dock's advice for level n, 0 when there is no such level: the typical fuel x fuel_margin, a
' phase of fixed length never above the most it can burn.
Function LVC_Quote! (lvcquN As Integer)
    LVC_Ask lvcquN
    LVC_Quote! = lvcAskQuote
End Function

Function LVC_Least! (lvclsN As Integer)
    LVC_Ask lvclsN
    LVC_Least! = lvcAskLeast
End Function

Function LVC_Credits&
    LVC_Credits& = lvcCr
End Function

Function LVC_NearCredits& (lvcncC As Integer)
    LVC_NearCredits& = lvcCrNear(lvcncC)
End Function
