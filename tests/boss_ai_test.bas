' boss_ai_test.bas -- the NEW boss behaviour's pure parts (#432): each boss's block in the real
' assets/config/bosses.ini (src/gameplay/bosscfg.bas: loading, and rejecting broken values), the
' station orbit (src/gameplay/bossmove.bas: it stays on screen, never sits on the ship's line
' outside the telegraphed line-up, and the line-up does put it there), and the charge (the wind-up
' is long enough to read, the line is fixed at launch, the dodge window, a ship that stays is hit
' and one that moves away at its base speed is not). Box sizes are the real models' own.
'
' Build: ./tools/buildqb tests/boss_ai_test.bas
' Run:   builds/boss_ai_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/bosses.ini':'CFGBOSSES'
$EMBED:'assets/models_ships_v2.e3d':'SHIPMODELS'

Sub DBG_Print (bttDbg As String) : End Sub
Sub TELEM_UpgradeBought (btuItem As String, btuLevel As Integer, btuPrice As Long) : End Sub
Sub TELEM_CreditBonus (btcC As Long, btcR As Double, btcP As Long) : End Sub
Sub TELEM_ShipBonus (tsbS As Integer, tsbR As Long, tsbP As Long) : End Sub
Sub TELEM_RunFlag (trfR As String, trfL As Integer) : End Sub

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/gameplay/credits.bas'
'$INCLUDE:'../src/gameplay/upgrades.bas'
'$INCLUDE:'../src/gameplay/bosscfg.bas'
'$INCLUDE:'../src/gameplay/bosshp.bas'
'$INCLUDE:'../src/gameplay/bossmove.bas'

Dim Shared baPassed As Integer, baFailed As Integer

Sub BA_Assert (baaCond As Integer, baaName As String)
    If baaCond Then
        Print "PASS  " + baaName
        baPassed = baPassed + 1
    Else
        Print "FAIL  " + baaName
        baFailed = baFailed + 1
    End If
End Sub

' Loads the real file with one key's value replaced (or the key dropped, for "-"); returns BHP_Load%.
Function BA_LoadWith% (balKey As String, balVal As String)
    Dim balSrc As String, balP As Long, balQ As Long
    balSrc = _EMBEDDED$("CFGBOSSES")
    balP = InStr(balSrc, Chr$(10) + balKey + "=")
    If balP > 0 Then
        balQ = InStr(balP + 1, balSrc, Chr$(10))
        If balQ = 0 Then balQ = Len(balSrc) + 1
        If balVal = "-" Then
            balSrc = Left$(balSrc, balP) + Mid$(balSrc, balQ + 1)
        Else
            balSrc = Left$(balSrc, balP) + balKey + "=" + balVal + Mid$(balSrc, balQ)
        End If
    End If
    cfgBosses = CFG_Parse$(balSrc)
    BA_LoadWith% = BHP_Load%
End Function

Function BA_Dist! (badY As Single, badZ As Single)
    BA_Dist! = Sqr(badY * badY + badZ * badZ)
End Function

Function BA_Min! (bamA As Single, bamB As Single)
    If bamA < bamB Then BA_Min! = bamA Else BA_Min! = bamB
End Function

Function BA_Mesh% (bamB As Integer)
    Select Case bamB
        Case 2 : BA_Mesh% = MESH_BOSS2
        Case 3 : BA_Mesh% = MESH_BOSS3
        Case Else : BA_Mesh% = MESH_BOSS
    End Select
End Function

Dim baB As Integer, baP As Integer, baF As Long, baOk As Integer, baName As String
Dim baAY As Single, baAZ As Single, baAng As Single, baDir As Single, baHop As Single
Dim baBY As Single, baBZ As Single, baAlign As Long, baPY As Single, baPZ As Single
Dim baD As Single, baMinD As Single, baMaxD As Single, baRMin As Single, baMaxOff As Single
Dim baHalf As Single, baBig As Single, baN As Long, baX0 As Single, baReach As Single, baSpd As Single
Dim baT As Single, baY As Single, baZ As Single, baHit As Integer, baEver As Integer, baRel As Single
Dim baSeed As Long

Print "=== boss_ai_test ==="
Print ""

Print "--- 1. bosses.ini: every boss's block loads and is checked ---"
cfgBosses = CFG_Parse$(_EMBEDDED$("CFGBOSSES"))
BA_Assert BHP_Load% <> 0, "1.01  the real bosses.ini loads " + bhpLoadErr
BA_Assert BCF_Get!(1, BCF_HP, 1) = 30 And BCF_Get!(2, BCF_HP, 1) = 90 And BCF_Get!(3, BCF_HP, 1) = 130, "1.02  hit points: bastion 30, hydra 90, orbiter 130"
BA_Assert Abs(BCF_Get!(1, BCF_SEEK, 1) - 0.015) < 0.0001 And Abs(BCF_Get!(3, BCF_SEEK, 1) - 0.055) < 0.0001, "1.03  seek: bastion 0.015, orbiter 0.055"
BA_Assert Abs(BCF_Get!(1, BCF_FIRE, 1) - 2.2) < 0.0001 And Abs(BCF_Get!(1, BCF_FIRE, 3) - 0.9) < 0.0001, "1.04  a per-phase knob keeps each phase's value (fire 2.2 .. 0.9)"
BA_Assert BCF_Get!(2, BCF_COMBAT_DIST, 3) = BCF_Get!(2, BCF_COMBAT_DIST, 1), "1.05  a single value stands for every phase"
BA_Assert BCF_BossIdx%("hydra") = 2 And BCF_BossIdx%("ORBITER") = 3 And BCF_BossIdx%("") = 1 And BCF_BossIdx%("nonesuch") = 1, "1.06  model names pick blocks; none or unknown is bastion"
BA_Assert BA_LoadWith%("hydra_fire", "-") = 0 And InStr(bhpLoadErr, "hydra_fire") > 0, "1.07  a missing key is refused, naming it (" + bhpLoadErr + ")"
BA_Assert BA_LoadWith%("bastion_fire", "2.2,1.5") = 0 And InStr(bhpLoadErr, "bastion_fire") > 0, "1.08  a per-phase knob with 2 values is refused"
BA_Assert BA_LoadWith%("orbiter_hp", "40,50") = 0, "1.09  a one-value knob with 2 values is refused"
BA_Assert BA_LoadWith%("bastion_orbit_speed", "0.01,0.9,0.01") = 0 And InStr(bhpLoadErr, "orbit_speed") > 0, "1.10  out of range is refused"
BA_Assert BA_LoadWith%("bastion_burst_shots", "3,2.5,4") = 0 And InStr(bhpLoadErr, "whole") > 0, "1.11  a whole-number knob refuses a fraction"
BA_Assert BA_LoadWith%("hydra_hop", "160,70") = 0 And InStr(bhpLoadErr, "min above max") > 0, "1.12  a min,max pair the wrong way round is refused"
BA_Assert BA_LoadWith%("bastion_charge_reach", "12") = 0 And InStr(bhpLoadErr, "charge_reach") > 0, "1.13  a charge that ends behind its stall point is refused"
BA_Assert BA_LoadWith%("orbiter_combat_dist", "60") = 0, "1.14  a combat distance beyond the spawn distance is refused"
BA_Assert BA_LoadWith%("bastion_hp", "45") <> 0 And BCF_Get!(1, BCF_HP, 1) = 45, "1.15  a good value loads"
BA_Assert BA_LoadWith%("bastion_hp", "x9") = 0 And BCF_Get!(1, BCF_HP, 1) = 45, "1.16  a failed load keeps the knobs it had"
cfgBosses = CFG_Parse$(_EMBEDDED$("CFGBOSSES"))
BA_Assert BHP_Load% <> 0 And BCF_Get!(1, BCF_HP, 1) = 30, "1.17  the real file loads again"
Print ""

E3D_LoadMesh _EMBEDDED$("SHIPMODELS"), "S2_PLAYER", meshLib(MESH_PLAYER), boxLib(MESH_PLAYER)
E3D_LoadMesh _EMBEDDED$("SHIPMODELS"), "S2_BOSS_BASTION", meshLib(MESH_BOSS), boxLib(MESH_BOSS)
E3D_LoadMesh _EMBEDDED$("SHIPMODELS"), "S2_BOSS_HYDRA", meshLib(MESH_BOSS2), boxLib(MESH_BOSS2)
E3D_LoadMesh _EMBEDDED$("SHIPMODELS"), "S2_BOSS_ORBITER", meshLib(MESH_BOSS3), boxLib(MESH_BOSS3)

Print "--- 2. the station orbit: on screen, off the ship's line, eased ---"
baHalf = Tan(GAME_FOV / 2 * 3.14159265 / 180)
For baB = 1 To 3
    baName = BCF_BossName$(baB)
    baBig = boxLib(BA_Mesh%(baB)).hy : If boxLib(BA_Mesh%(baB)).hz > baBig Then baBig = boxLib(BA_Mesh%(baB)).hz
    baMaxOff = BCF_Get!(baB, BCF_MAX_OFFSET, 1)
    BA_Assert baMaxOff + baBig < baHalf * (BCF_Get!(baB, BCF_COMBAT_DIST, 1) + CAM_OFFSET_X), "2.01  " + baName + ": max_offset plus its size fits in the view at combat_dist"
    For baP = 1 To 3
        ' a ship holding still: after the boss settles onto its ellipse, a volley's hop every 90 frames
        baRMin = BA_Min!(BCF_Get!(baB, BCF_ORBIT_RY, baP), BCF_Get!(baB, BCF_ORBIT_RZ, baP))
        BA_Assert baRMin > BA_Min!(boxLib(BA_Mesh%(baB)).hy, boxLib(BA_Mesh%(baB)).hz) + boxLib(MESH_PLAYER).hz, "2.02  " + baName + " phase" + Str$(baP) + ": the ellipse is wider than the boss, so on it the boss is off the guns"
        baAY = 0 : baAZ = 0 : baAng = 0.7 : baDir = 1 : baHop = 0 : baBY = 0 : baBZ = 0 : baAlign = 0 : baPY = 0 : baPZ = 0
        baMinD = 1E+9 : baMaxD = 0 : baOk = -1 : baSeed = 7
        For baF = 1 To 2400
            If baF Mod 90 = 0 Then
                baSeed = (baSeed * 1103515245 + 12345) And &H7FFFFFFF
                baHop = baHop + BMV_HopSweep!(BCF_Get!(baB, BCF_HOP, 1), BCF_Get!(baB, BCF_HOP, 2), (baSeed Mod 1000) / 1000)
                If (baSeed \ 1000) Mod 3 = 0 Then baDir = -baDir
            End If
            baY = baBY : baZ = baBZ
            BMV_OrbitStep baAY, baAZ, baAng, baDir, baHop, baBY, baBZ, baAlign, baPY, baPZ, BCF_Get!(baB, BCF_ORBIT_RY, baP), BCF_Get!(baB, BCF_ORBIT_RZ, baP), _
                BCF_Get!(baB, BCF_ORBIT_SPEED, baP), BCF_Get!(baB, BCF_HOP_SPEED, baP), BCF_Get!(baB, BCF_ORBIT_EASE, baP), BCF_Get!(baB, BCF_ORBIT_STEP, 1), _
                BCF_Get!(baB, BCF_ANCHOR_FOLLOW, baP), baMaxOff, BCF_Get!(baB, BCF_ALIGN_EASE, 1)
            If BA_Dist!(baBY - baY, baBZ - baZ) > BCF_Get!(baB, BCF_ORBIT_STEP, 1) + 0.0001 Then baOk = 0
            If baF > 240 Then
                baD = BA_Dist!(baBY - baPY, baBZ - baPZ)
                If baD < baMinD Then baMinD = baD
                If baD > baMaxD Then baMaxD = baD
            End If
        Next baF
        BA_Assert baOk, "2.03  " + baName + " phase" + Str$(baP) + ": never moves more than orbit_step in a frame (no snap)"
        BA_Assert baMinD > 0.8 * baRMin, "2.04  " + baName + " phase" + Str$(baP) + ": with the ship still, never nearer its line than" + Str$(Int(baMinD * 10) / 10) + " (ellipse" + Str$(baRMin) + ")"
        BA_Assert baMaxD <= baMaxOff + 0.01, "2.05  " + baName + " phase" + Str$(baP) + ": never further than max_offset (" + Str$(Int(baMaxD * 10) / 10) + ")"
        ' a ship weaving at its base top speed: the boss lags its station a little but stays in the view
        baMaxD = 0
        For baF = 1 To 2400
            baPY = 6 * Sin(baF * shipMaxVel / 6) : baPZ = 8 * Sin(baF * shipMaxVel / 8 + 1)
            BMV_OrbitStep baAY, baAZ, baAng, baDir, baHop, baBY, baBZ, baAlign, baPY, baPZ, BCF_Get!(baB, BCF_ORBIT_RY, baP), BCF_Get!(baB, BCF_ORBIT_RZ, baP), _
                BCF_Get!(baB, BCF_ORBIT_SPEED, baP), BCF_Get!(baB, BCF_HOP_SPEED, baP), BCF_Get!(baB, BCF_ORBIT_EASE, baP), BCF_Get!(baB, BCF_ORBIT_STEP, 1), _
                BCF_Get!(baB, BCF_ANCHOR_FOLLOW, baP), baMaxOff, BCF_Get!(baB, BCF_ALIGN_EASE, 1)
            baD = BA_Dist!(baBY - baPY, baBZ - baPZ)
            If baD > baMaxD Then baMaxD = baD
        Next baF
        BA_Assert baMaxD + baBig < baHalf * (BCF_Get!(baB, BCF_COMBAT_DIST, 1) + CAM_OFFSET_X), "2.06  " + baName + " phase" + Str$(baP) + ": with the ship weaving, still in the view (" + Str$(Int(baMaxD * 10) / 10) + " off its line)"
        ' the telegraphed line-up: from the far side of the ellipse onto the ship's line inside align_frames
        If BCF_Get!(baB, BCF_BURST_EVERY, baP) > 0 Then
            baPY = 0 : baPZ = 0 : baAY = 0 : baAZ = 0 : baHop = 0
            baBY = 0 : baBZ = BCF_Get!(baB, BCF_ORBIT_RZ, baP) : If BCF_Get!(baB, BCF_ORBIT_RY, baP) > baBZ Then baBZ = 0 : baBY = BCF_Get!(baB, BCF_ORBIT_RY, baP)
            baAlign = BCF_Get!(baB, BCF_ALIGN_FRAMES, baP)
            For baF = 1 To BCF_Get!(baB, BCF_ALIGN_FRAMES, baP)
                BMV_OrbitStep baAY, baAZ, baAng, baDir, baHop, baBY, baBZ, baAlign, baPY, baPZ, BCF_Get!(baB, BCF_ORBIT_RY, baP), BCF_Get!(baB, BCF_ORBIT_RZ, baP), _
                    BCF_Get!(baB, BCF_ORBIT_SPEED, baP), BCF_Get!(baB, BCF_HOP_SPEED, baP), BCF_Get!(baB, BCF_ORBIT_EASE, baP), BCF_Get!(baB, BCF_ORBIT_STEP, 1), _
                    BCF_Get!(baB, BCF_ANCHOR_FOLLOW, baP), baMaxOff, BCF_Get!(baB, BCF_ALIGN_EASE, 1)
            Next baF
            baD = BA_Dist!(baBY, baBZ)
            BA_Assert baD < boxLib(MESH_PLAYER).hy + 0.5 And baAlign = 0, "2.07  " + baName + " phase" + Str$(baP) + ": the line-up puts it on the ship's line within align_frames (" + Str$(Int(baD * 100) / 100) + " off)"
        End If
    Next baP
Next baB
Print ""

Print "--- 3. the charge: a readable wind-up, a line fixed at launch, a fair dodge window ---"
For baB = 1 To 3
    baName = BCF_BossName$(baB)
    BA_Assert BCF_Get!(baB, BCF_CHARGE_FROM, 1) >= 2, "3.01  " + baName + ": no charge in phase 1"
    For baP = BCF_Get!(baB, BCF_CHARGE_FROM, 1) To 3
        BA_Assert BCF_Get!(baB, BCF_CHARGE_WINDUP, baP) >= 40, "3.02  " + baName + " phase" + Str$(baP) + ": the wind-up tell lasts at least 40 frames (" + LTrim$(Str$(BCF_Get!(baB, BCF_CHARGE_WINDUP, baP))) + ")"
        baX0 = BCF_Get!(baB, BCF_COMBAT_DIST, 1) + BCF_Get!(baB, BCF_CHARGE_PULL, 1)
        baReach = BCF_Get!(baB, BCF_CHARGE_REACH, 1) : baSpd = BCF_Get!(baB, BCF_CHARGE_SPEED, baP)
        baN = BMV_DodgeFrames&(baX0, baReach, baSpd)
        BA_Assert baN >= 30 And baN <= 60, "3.03  " + baName + " phase" + Str$(baP) + ": launch to the end of the lunge takes" + Str$(baN) + " frames (30 to 60)"
        ' launched from the boss's station at (4, -5) at a ship at (1, 2): the line ends where the ship WAS
        baEver = 0 : baRel = baX0
        For baF = 1 To baN
            baRel = baRel - baSpd : If baRel < baReach Then baRel = baReach
            baT = BMV_ChargeT!(baX0, baReach, baRel)
            BMV_ChargeAt 4, -5, 1, 2, baT, baY, baZ
        Next baF
        BA_Assert baT = 1 And Abs(baY - 1) < 0.001 And Abs(baZ - 2) < 0.001, "3.04  " + baName + " phase" + Str$(baP) + ": the lunge ends on the launch point, wherever the ship went"
        ' a ship that stays put is hit; one that moves off at its base top speed from launch is not
        baHit = BMV_Overlap%(baReach, baY, baZ, boxLib(BA_Mesh%(baB)).hx, boxLib(BA_Mesh%(baB)).hy, boxLib(BA_Mesh%(baB)).hz, 1, 2, boxLib(MESH_PLAYER).hx, boxLib(MESH_PLAYER).hy, boxLib(MESH_PLAYER).hz)
        BA_Assert baHit, "3.05  " + baName + " phase" + Str$(baP) + ": a ship that stays on the spot is hit"
        baEver = 0 : baRel = baX0
        For baF = 1 To baN
            baRel = baRel - baSpd : If baRel < baReach Then baRel = baReach
            baT = BMV_ChargeT!(baX0, baReach, baRel)
            BMV_ChargeAt 4, -5, 1, 2, baT, baY, baZ
            ' off along the boss's thinner side (up/down for the bastion and orbiter, sideways for the hydra)
            If boxLib(BA_Mesh%(baB)).hy + boxLib(MESH_PLAYER).hy <= boxLib(BA_Mesh%(baB)).hz + boxLib(MESH_PLAYER).hz Then
                baPY = 1 - shipMaxVel * baF : baPZ = 2
            Else
                baPY = 1 : baPZ = 2 + shipMaxVel * baF
            End If
            If BMV_Overlap%(baRel, baY, baZ, boxLib(BA_Mesh%(baB)).hx, boxLib(BA_Mesh%(baB)).hy, boxLib(BA_Mesh%(baB)).hz, baPY, baPZ, boxLib(MESH_PLAYER).hx, boxLib(MESH_PLAYER).hy, boxLib(MESH_PLAYER).hz) Then baEver = -1
        Next baF
        BA_Assert baEver = 0, "3.06  " + baName + " phase" + Str$(baP) + ": a ship moving off its thinner side at base speed from launch gets clear"
    Next baP
Next baB
BA_Assert BMV_ChargeT!(20, 2.5, 20) = 0 And BMV_ChargeT!(20, 2.5, 2.5) = 1 And Abs(BMV_ChargeT!(20, 2.5, 11.25) - 0.5) < 0.0001, "3.07  the line's progress runs 0 at launch to 1 at charge_reach"
BA_Assert BMV_DodgeFrames&(20, 2.5, 0.5) = 35 And BMV_DodgeFrames&(20, 2.5, 0.6) = 30, "3.08  dodge frames: (20 - 2.5) / speed, rounded up"
BA_Assert BMV_Overlap%(10, 0, 0, 2.5, 2.5, 2.5, 0, 0, 0.8, 0.3, 0.8) = 0, "3.09  ten units ahead is no hit"
Print ""

Print "passed:" + Str$(baPassed) + "  failed:" + Str$(baFailed)
If baFailed > 0 Then System 1
System 0
