' cam_feel_test.bas -- the combat chase camera, by the numbers (src/3d/camrig.bas, #541)
'
' Flies the real flight (PLAYER_Update), follow camera (PLAYER_CamUpdate, PLAYER_CamPose) and starfield from
' assets/config/camera.ini at each thrust level in upgrades.ini, holding each direction, a
' diagonal and a reversal, letting go after each, and checks on every frame:
'   - the view turns at most turn_max (yaw) and pitch_max off the rail, and never more than 8
'     degrees, at every thrust level;
'   - it turns at most 0.3 degrees a frame;
'   - a held key never moves the ship on screen against the way it points (by more than a
'     quarter pixel a frame, below what the 320x240 screen shows) after its first 5 frames,
'     and after 30 frames the ship is on that side of where it rests;
'   - let go, the ship goes back to where it rests without crossing it, and is there (within a
'     pixel) 4 seconds later.
' The [legacy] tuning (the camera before #541, the --cam-dev A/B) is flown the same way and its
' numbers printed, so the before and after sit side by side.
' The starfield: a reset at a stage's pose moves no star on screen at the first update; strafing
' slides a near or medium star in proportion to 1 / depth and a far star not at all; and on a long
' strafe every star that wraps round does so off screen, while the field stays on screen.
'
' Build: ./tools/buildqb tests/cam_feel_test.bas
' Run:   builds/cam_feel_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/camera.ini':'CFGCAMERA'
$EMBED:'assets/config/economy.ini':'CFGECONOMY'
$EMBED:'assets/config/upgrades.ini':'CFGUPGRADES'
$EMBED:'assets/config/abilities.ini':'CFGABILITIES'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/explosions.txt':'EXPLOSIONS'

' player.bas's collaborators this test does not exercise
Sub DBG_Print (cfDbg As String) : End Sub
Sub TELEM_NoteFire (cfnfM As Integer) : End Sub
Sub TELEM_NoteDodge : End Sub
Sub TELEM_NoteArmour (cfnaN As Integer) : End Sub
Sub TELEM_PlayerDamaged : End Sub
Sub TELEM_BossDamage (cfbdD As Integer, cfbdL As Integer) : End Sub
Sub TELEM_PlayerDeath : End Sub
Sub TELEM_SessionEnd : End Sub
Sub TELEM_UpgradeBought (cfuItem As String, cfuLevel As Integer, cfuPrice As Long) : End Sub
Sub TELEM_CreditBonus (cfcC As Long, cfcR As Double, cfcP As Long) : End Sub
Sub TELEM_ShipBonus (cfsbS As Integer, cfsbR As Long, cfsbP As Long) : End Sub
Sub TELEM_RunFlag (cfrfR As String, cfrfL As Integer) : End Sub
Sub SND_Hit : End Sub
Sub SND_Death : End Sub
Sub SND_Shoot : End Sub
Dim Shared seqRunActive As Integer

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/gameplay/credits.bas'
'$INCLUDE:'../src/gameplay/upgrades.bas'
'$INCLUDE:'../src/2d/effects.bas'
'$INCLUDE:'../src/2d/backdrop.bas'
'$INCLUDE:'../src/2d/explosion.bas'
'$INCLUDE:'../src/3d/camrig.bas'
'$INCLUDE:'../src/gameplay/player.bas'
'$INCLUDE:'../src/gameplay/rebase.bas'
'$INCLUDE:'../src/gameplay/slingshot.bas'
'$INCLUDE:'../src/2d/planetgen.bas'


Dim Shared cfPassed As Integer, cfFailed As Integer

Sub CF_Assert (cfaCond As Integer, cfaName As String)
    If cfaCond Then
        Print "PASS  " + cfaName
        cfPassed = cfPassed + 1
    Else
        Print "FAIL  " + cfaName
        cfFailed = cfFailed + 1
    End If
End Sub

Function CF_F$ (cffV As Single)
    Dim cffS As String
    cffS = LTrim$(Str$(Int(cffV * 100 + 0.5) / 100))
    If Left$(cffS, 1) = "." Then cffS = "0" + cffS
    CF_F$ = cffS
End Function

' This frame's view through the follow camera: yaw and pitch off the rail (degrees, pitch from
' the rest pose's), the view direction, and the ship on screen.
Dim Shared cfYaw As Single, cfPitch As Single, cfDX As Single, cfDY As Single, cfDZ As Single, cfSX As Single, cfSY As Single
Dim Shared cfVp As E3D_Matrix4
Sub CF_View
    Dim cvX As Single, cvY As Single, cvZ As Single, cvTX As Single, cvTY As Single, cvTZ As Single
    Dim cvProj As E3D_Matrix4, cvView As E3D_Matrix4, cvW As Single, cvLen As Single
    PLAYER_CamPose cvX, cvY, cvZ, cvTX, cvTY, cvTZ
    cam.POS.x = cvX : cam.POS.y = cvY : cam.POS.z = cvZ
    cam.target.x = cvTX : cam.target.y = cvTY : cam.target.z = cvTZ
    cam.up.x = 0 : cam.up.y = 1 : cam.up.z = 0
    cam.fov = GAME_FOV
    E3D_MatPerspective cam, scrW / scrH, cvProj
    E3D_MatLookAt cam, cvView
    E3D_MatMul cvProj, cvView, cfVp
    cvLen = Sqr((cvTX - cvX) ^ 2 + (cvTY - cvY) ^ 2 + (cvTZ - cvZ) ^ 2)
    cfDX = (cvTX - cvX) / cvLen : cfDY = (cvTY - cvY) / cvLen : cfDZ = (cvTZ - cvZ) / cvLen
    cfYaw = Abs(_Atan2(cfDZ, cfDX)) * 180 / _Pi
    cfPitch = Abs(_Atan2(cfDY, Sqr(cfDX * cfDX + cfDZ * cfDZ)) - _Atan2(-CAM_CHASE_Y, CAM_CHASE_X + camTune(CAM_TuneFor%).leadX)) * 180 / _Pi
    cvW = player.px * cfVp.m(3, 0) + player.py * cfVp.m(3, 1) + player.pz * cfVp.m(3, 2) + cfVp.m(3, 3)
    cfSX = ((player.px * cfVp.m(0, 0) + player.py * cfVp.m(0, 1) + player.pz * cfVp.m(0, 2) + cfVp.m(0, 3)) / cvW + 1) * scrW * 0.5
    cfSY = (1 - (player.px * cfVp.m(1, 0) + player.py * cfVp.m(1, 1) + player.pz * cfVp.m(1, 2) + cfVp.m(1, 3)) / cvW) * scrH * 0.5
End Sub

' One flight at the current thrust: the holds below, each followed by 240 frames let go.
' Key codes: 1 up, 2 down, 3 left, 4 right; 5 up+right (diagonal); 6 right 120 frames then left.
Dim Shared cfMaxYaw As Single, cfMaxPitch As Single, cfMaxRot As Single, cfMaxStep As Single
Dim Shared cfWrongWay As Long, cfWrongSide As Long, cfOver As Long, cfUnsettled As Long, cfMaxOff As Single
Dim Shared cfRestX As Single, cfRestY As Single

Sub CF_Fly
    Dim cfK As Integer, cfF As Integer, cfU As Integer, cfDn As Integer, cfL As Integer, cfR As Integer
    Dim cfPX As Single, cfPY As Single, cfPDX As Single, cfPDY As Single, cfPDZ As Single, cfDot As Single
    Dim cfInZ As Integer, cfInY As Integer, cfHeldZ As Integer, cfHeldY As Integer, cfHold As Integer, cfLast As Integer, cfLastZ As Integer, cfLastY As Integer
    Dim cfCX As Single, cfCY As Single, cfCZ As Single, cfRot As Single, cfStep As Single
    gameState = GS_PLAYING : fuelStranded = 0 : rollTimer = 0 : levelType = LEVEL_COMBAT : tutorialRun = 0
    player.px = 0 : player.py = 0 : player.pz = 0 : playerVY = 0 : playerVZ = 0
    camF.lagY = 0 : camF.lagZ = 0 : camF.fwdY = 0 : camF.fwdZ = 0 : camF.turnY = 0 : camF.turnZ = 0
    camF.orbitMode = 0 : camF.angleLocked = 0
    cfMaxYaw = 0 : cfMaxPitch = 0 : cfMaxRot = 0 : cfMaxStep = 0 : cfMaxOff = 0
    cfWrongWay = 0 : cfWrongSide = 0 : cfOver = 0 : cfUnsettled = 0
    CF_View
    cfRestX = cfSX : cfRestY = cfSY
    cfPX = cfSX : cfPY = cfSY : cfPDX = cfDX : cfPDY = cfDY : cfPDZ = cfDZ
    cfCX = cam.POS.x : cfCY = cam.POS.y : cfCZ = cam.POS.z
    For cfK = 1 To 6
        cfHold = 240
        cfLastZ = 0 : cfLastY = 0
        For cfF = 1 To cfHold + 240
            cfU = 0 : cfDn = 0 : cfL = 0 : cfR = 0
            If cfF <= cfHold Then
                Select Case cfK
                    Case 1: cfU = -1
                    Case 2: cfDn = -1
                    Case 3: cfL = -1
                    Case 4: cfR = -1
                    Case 5: cfU = -1 : cfR = -1
                    Case 6: If cfF <= 120 Then cfR = -1 Else cfL = -1
                End Select
            End If
            PLAYER_Update cfU, cfDn, cfL, cfR
            PLAYER_CamUpdate
            CF_View
            If cfYaw > cfMaxYaw Then cfMaxYaw = cfYaw
            If cfPitch > cfMaxPitch Then cfMaxPitch = cfPitch
            cfDot = cfDX * cfPDX + cfDY * cfPDY + cfDZ * cfPDZ
            If cfDot > 1 Then cfDot = 1
            cfRot = _Acos(cfDot) * 180 / _Pi
            If cfRot > cfMaxRot Then cfMaxRot = cfRot
            cfStep = Sqr((cam.POS.y - cfCY) ^ 2 + (cam.POS.z - cfCZ) ^ 2)
            If cfStep > cfMaxStep Then cfMaxStep = cfStep
            If Abs(cfSX - cfRestX) > cfMaxOff Then cfMaxOff = Abs(cfSX - cfRestX)
            If Abs(cfSY - cfRestY) > cfMaxOff Then cfMaxOff = Abs(cfSY - cfRestY)
            ' the keys: right +1 (screen right), up +1 (screen up)
            cfInZ = (cfR <> 0) - (cfL <> 0) : cfInZ = -cfInZ
            cfInY = (cfU <> 0) - (cfDn <> 0) : cfInY = -cfInY
            If cfInZ <> 0 And cfInZ = cfLastZ Then cfHeldZ = cfHeldZ + 1 Else cfHeldZ = 1
            If cfInY <> 0 And cfInY = cfLastY Then cfHeldY = cfHeldY + 1 Else cfHeldY = 1
            If cfF <= cfHold Then
                If cfInZ <> 0 And cfHeldZ > 5 And cfInZ * (cfSX - cfPX) < -0.25 Then cfWrongWay = cfWrongWay + 1
                If cfInY <> 0 And cfHeldY > 5 And cfInY * (cfPY - cfSY) < -0.25 Then cfWrongWay = cfWrongWay + 1
            End If
            If cfF <= cfHold Then
                If cfInZ <> 0 And cfHeldZ > 30 And cfInZ * (cfSX - cfRestX) < -0.5 Then cfWrongSide = cfWrongSide + 1
                If cfInY <> 0 And cfHeldY > 30 And cfInY * (cfRestY - cfSY) < -0.5 Then cfWrongSide = cfWrongSide + 1
            End If
            ' let go: back toward rest without crossing it (the last key's side kept)
            If cfF > cfHold Then
                If cfLast <> 0 Then
                    If cfK = 1 And cfRestY - cfSY < -0.5 Then cfOver = cfOver + 1
                    If cfK = 2 And cfSY - cfRestY < -0.5 Then cfOver = cfOver + 1
                    If (cfK = 3 Or cfK = 6) And cfRestX - cfSX < -0.5 Then cfOver = cfOver + 1
                    If (cfK = 4 Or cfK = 5) And cfSX - cfRestX < -0.5 Then cfOver = cfOver + 1
                    If cfK = 5 And cfRestY - cfSY < -0.5 Then cfOver = cfOver + 1
                End If
                If cfF = cfHold + 240 And (Abs(cfSX - cfRestX) > 1 Or Abs(cfSY - cfRestY) > 1) Then cfUnsettled = cfUnsettled + 1
            End If
            cfLastZ = cfInZ : cfLastY = cfInY : cfLast = -1
            cfPX = cfSX : cfPY = cfSY : cfPDX = cfDX : cfPDY = cfDY : cfPDZ = cfDZ
            cfCX = cam.POS.x : cfCY = cam.POS.y : cfCZ = cam.POS.z
        Next cfF
    Next cfK
End Sub

Print "=== cam_feel_test ==="
scrW = 320 : scrH = 240
cfgEconomy = CFG_Parse$(_EMBEDDED$("CFGECONOMY"))
cfgUpgrades = CFG_Parse$(_EMBEDDED$("CFGUPGRADES"))
cfgAbilities = CFG_Parse$(_EMBEDDED$("CFGABILITIES"))
Dim Shared cfOk As Integer, cfLv As Integer, cfLvN As Integer, cfT As Integer
cfOk = CAM_Load%(_EMBEDDED$("CFGCAMERA"))
CF_Assert cfOk, "camera.ini loads " + camLoadErr
CF_Assert UPG_Load%, "upgrades.ini loads"
CF_Assert camTune(CAM_T_COMBAT).mode = CAM_MODE_RIG And camTune(CAM_T_LEGACY).mode = CAM_MODE_LEGACY, "combat flies the rig, [legacy] the camera before #541"
CF_Assert camTune(CAM_T_COMBAT).lookRate = camTune(CAM_T_COMBAT).lagRate, "the look-ahead keeps step with the lag (look_rate = lag_rate)"

Dim Shared cfVel(0 To UPG_MAX_LV) As Single
cfLvN = 0
For cfLv = 0 To UPG_MAX_LV
    upgLevel(UPG_THRUST) = cfLv : UPG_Apply
    If cfLvN = 0 Then
        cfVel(0) = shipMaxVel : cfLvN = 1
    ElseIf shipMaxVel > cfVel(cfLvN - 1) Then
        cfVel(cfLvN) = shipMaxVel : cfLvN = cfLvN + 1
    End If
Next cfLv
upgLevel(UPG_THRUST) = 0 : UPG_Apply
CF_Assert cfLvN >= 2, "thrust levels from upgrades.ini:" + Str$(cfLvN)

For cfT = 0 To 1
    Print ""
    If cfT = 0 Then camLegacy = -1 : Print "--- [legacy], the camera before #541 (printed, the A/B) ---" Else camLegacy = 0 : Print "--- [combat], the rig ---"
    For cfLv = 0 To cfLvN - 1
        shipMaxVel = cfVel(cfLv)
        CF_Fly
        Print "  thrust " + CF_F$(shipMaxVel) + ": yaw max " + CF_F$(cfMaxYaw) + ", pitch max " + CF_F$(cfMaxPitch) + ", turn a frame max " + CF_F$(cfMaxRot) + " deg; ship off rest max " + CF_F$(cfMaxOff) + " px; wrong way" + Str$(cfWrongWay) + ", wrong side" + Str$(cfWrongSide) + ", crossed rest" + Str$(cfOver) + ", unsettled" + Str$(cfUnsettled)
        If cfT = 0 Then
            CF_Assert cfMaxYaw > 30, "  [legacy] still turns the view as it did (more than 30 degrees)"
        Else
            CF_Assert cfMaxYaw <= camTune(CAM_T_COMBAT).turnMax * 180 / _Pi + 0.01 And cfMaxYaw <= 8, "  yaw stays within turn_max and 8 degrees"
            CF_Assert cfMaxPitch <= camTune(CAM_T_COMBAT).pitchMax * 180 / _Pi + 0.01 And cfMaxPitch <= 8, "  pitch stays within pitch_max and 8 degrees"
            CF_Assert cfMaxRot <= 0.3 + 0.001, "  the view turns at most 0.3 degrees a frame"
            CF_Assert cfWrongWay = 0, "  a held key moves the ship on screen the way it points, every frame after the first 5"
            CF_Assert cfWrongSide = 0, "  after 30 frames the ship is on the key's side of where it rests"
            CF_Assert cfOver = 0, "  let go, the ship goes back without crossing where it rests"
            CF_Assert cfUnsettled = 0, "  and is back there (within 1 px) 4 seconds later"
            CF_Assert cfMaxOff > 4, "  the ship does move on screen (it is not pinned to the middle)"
        End If
    Next cfLv
Next cfT
camLegacy = 0

Print ""
Print "--- the starfield ([stars] in camera.ini) ---"
Dim Shared cfSI As Integer, cfSN As Integer, cfBad As Long, cfSX0(1 To E3D_SF_MAX) As Single, cfSY0(1 To E3D_SF_MAX) As Single
Dim Shared cfSV0(1 To E3D_SF_MAX) As Integer, cfVX0(1 To E3D_SF_MAX) As Single, cfX0(1 To E3D_SF_MAX) As Single
Dim Shared cfWY0(1 To E3D_SF_MAX) As Single, cfWZ0(1 To E3D_SF_MAX) As Single
Dim Shared cfStX As Single, cfStY As Single, cfStWY As Single, cfStWZ As Single
Dim Shared cfKMin As Single, cfKMax As Single, cfFarMax As Single, cfK As Single, cfWraps As Long, cfWrapSeen As Long
Dim Shared cfVisRest As Long, cfVisMin As Long, cfVisN As Long, cfF2 As Integer, cfDYc As Single, cfDZc As Single, cfVisSum As Double
CF_Assert E3D_sfParallax(0) = 0 And E3D_sfParallax(2) > 0, "the far layer is locked to the camera; the near layer slides when the camera strafes"

' a stage's start: the field seeded round the camera it is drawn from; one update later no star on
' screen has moved but for its own scroll ahead
camLegacy = 0 : E3D_sfLocked = 0 : shipMaxVel = cfVel(0)
gameState = GS_PLAYING : levelType = LEVEL_COMBAT
player.px = 40 : player.py = 1.5 : player.pz = -2 : playerVY = 0 : playerVZ = 0
camF.lagY = 1.5 : camF.lagZ = -2 : camF.fwdY = 0 : camF.fwdZ = 0 : camF.turnY = 0 : camF.turnZ = 0
CAM_StarsReset
CF_View
For cfSI = 1 To E3D_sfCount : cfVX0(cfSI) = E3D_sfVX(cfSI) : E3D_sfVX(cfSI) = 0 : cfSV0(cfSI) = CF_StarAt%(cfSI) : cfSX0(cfSI) = cfStX : cfSY0(cfSI) = cfStY : Next cfSI
E3D_StarfieldUpdate cam.POS.x, cam.POS.y, cam.POS.z
cfBad = 0 : cfSN = 0
For cfSI = 1 To E3D_sfCount
    If CF_StarAt%(cfSI) <> cfSV0(cfSI) Then cfBad = cfBad + 1
    If cfSV0(cfSI) Then
        cfSN = cfSN + 1
        If Abs(cfStX - cfSX0(cfSI)) > 0.001 Or Abs(cfStY - cfSY0(cfSI)) > 0.001 Then cfBad = cfBad + 1
    End If
    E3D_sfVX(cfSI) = cfVX0(cfSI)
Next cfSI
cfVisRest = cfSN
CF_Assert cfBad = 0 And cfSN > 50, "a reset at the stage's pose, then an update: none of the" + Str$(cfSN) + " stars on screen moves (" + LTrim$(Str$(cfBad)) + " did)"

' strafing: a star fixed across slides by (camera step x focal length) / depth, a far star not at all
StarfieldReset 0, 0, 0
For cfSI = 1 To E3D_sfCount : E3D_sfVX(cfSI) = 0 : Next cfSI
CF_Straight 0
For cfSI = 1 To E3D_sfCount : cfSV0(cfSI) = CF_StarAt%(cfSI) : cfSX0(cfSI) = cfStX : Next cfSI
E3D_StarfieldUpdate 0, 0, 0.05
CF_Straight 0.05
cfKMin = 1E+09 : cfKMax = 0 : cfFarMax = 0 : cfSN = 0
For cfSI = 1 To E3D_sfCount
    If cfSV0(cfSI) And CF_StarAt%(cfSI) Then
        If E3D_sfF(cfSI) < 1 Then
            cfK = Abs(cfStX - cfSX0(cfSI)) * E3D_sfX(cfSI)
            If cfK < cfKMin Then cfKMin = cfK
            If cfK > cfKMax Then cfKMax = cfK
            cfSN = cfSN + 1
        ElseIf Abs(cfStX - cfSX0(cfSI)) > cfFarMax Then
            cfFarMax = Abs(cfStX - cfSX0(cfSI))
        End If
    End If
Next cfSI
Print "  strafe 0.05: slide x depth " + CF_F$(cfKMin) + " to " + CF_F$(cfKMax) + " px over" + Str$(cfSN) + " sliding stars; the others at most" + Str$(cfFarMax) + " px"
CF_Assert cfSN >= 5 And (cfKMax - cfKMin) <= cfKMax * 0.01, "  a near or medium star slides in proportion to 1 / depth (within 1%)"
CF_Assert cfFarMax < 0.001, "  a star locked to the camera does not slide"

' a long strafe at top thrust, each way: every star the camera leaves behind across wraps round
' off screen (neither where the frame's move left it nor where the wrap puts it is on screen)
' and the field does not thin out on screen
shipMaxVel = cfVel(cfLvN - 1)
player.px = 0 : player.py = 0 : player.pz = 0 : playerVY = 0 : playerVZ = 0
camF.lagY = 0 : camF.lagZ = 0 : camF.fwdY = 0 : camF.fwdZ = 0 : camF.turnY = 0 : camF.turnZ = 0
CAM_StarsReset
CF_View
cfWraps = 0 : cfWrapSeen = 0 : cfVisMin = 99999 : cfVisSum = 0
For cfF2 = 1 To 2400
    For cfSI = 1 To E3D_sfCount : cfSV0(cfSI) = CF_StarAt%(cfSI) : cfX0(cfSI) = E3D_sfX(cfSI) : cfWY0(cfSI) = E3D_sfY(cfSI) : cfWZ0(cfSI) = E3D_sfZ(cfSI) : Next cfSI
    cfDYc = cam.POS.y : cfDZc = cam.POS.z
    PLAYER_Update (cfF2 > 600 And cfF2 <= 1200), (cfF2 > 1800), (cfF2 > 1200 And cfF2 <= 1800), (cfF2 <= 600)
    PLAYER_CamUpdate
    CF_View
    E3D_StarfieldUpdate cam.POS.x, cam.POS.y, cam.POS.z
    cfDYc = cam.POS.y - cfDYc : cfDZc = cam.POS.z - cfDZc
    cfVisN = 0
    For cfSI = 1 To E3D_sfCount
        If CF_StarAt%(cfSI) And E3D_sfVX(cfSI) < -0.03 Then cfVisN = cfVisN + 1
        If E3D_sfX(cfSI) <= cfX0(cfSI) Then
            If Abs(E3D_sfY(cfSI) - cfWY0(cfSI) - cfDYc * E3D_sfF(cfSI)) > 0.0001 Or Abs(E3D_sfZ(cfSI) - cfWZ0(cfSI) - cfDZc * E3D_sfF(cfSI)) > 0.0001 Then
                cfWraps = cfWraps + 1
                If CF_StarAt%(cfSI) Then cfWrapSeen = cfWrapSeen + 1
                cfStWY = E3D_sfY(cfSI) : cfStWZ = E3D_sfZ(cfSI)
                E3D_sfY(cfSI) = cfWY0(cfSI) + cfDYc * E3D_sfF(cfSI) : E3D_sfZ(cfSI) = cfWZ0(cfSI) + cfDZc * E3D_sfF(cfSI)
                If CF_StarAt%(cfSI) Then cfWrapSeen = cfWrapSeen + 1
                E3D_sfY(cfSI) = cfStWY : E3D_sfZ(cfSI) = cfStWZ
            End If
        End If
    Next cfSI
    If cfF2 > 120 Then cfVisSum = cfVisSum + cfVisN : If cfVisN < cfVisMin Then cfVisMin = cfVisN
    If cfF2 = 1 Then cfVisRest = cfVisN
Next cfF2
cfSN = 0
For cfSI = 1 To E3D_sfCount : If E3D_sfF(cfSI) < 1 Then cfSN = cfSN + 1
Next cfSI
Print "  long strafe at thrust " + CF_F$(shipMaxVel) + ":" + Str$(cfWraps) + " wraps," + Str$(cfWrapSeen) + " on screen; near and medium stars on screen" + Str$(cfVisRest) + " at the start, after the first 2 s at least" + Str$(cfVisMin) + ", on average" + Str$(Int(cfVisSum / 2280))
CF_Assert cfWraps > 0 And cfWrapSeen = 0, "  every wrap happens off screen (no star pops in or out)"
CF_Assert cfVisMin * 2 >= cfVisRest And cfVisSum / 2280 >= cfVisRest * 0.75, "  the near and medium layers stay on screen: never under half, on average at least three quarters of the start"

Print ""
Print "Results:" + Str$(cfPassed) + " passed," + Str$(cfFailed) + " failed"
If cfFailed > 0 Then System 1
System 0

' Star sfaI through cfVp: -1 when on screen (cfStX, cfStY its pixel; set either way while ahead).
Function CF_StarAt% (sfaI As Integer)
    Dim sfaW As Single
    CF_StarAt% = 0
    sfaW = E3D_sfX(sfaI) * cfVp.m(3, 0) + E3D_sfY(sfaI) * cfVp.m(3, 1) + E3D_sfZ(sfaI) * cfVp.m(3, 2) + cfVp.m(3, 3)
    If sfaW <= 0.00001 Then Exit Function
    cfStX = ((E3D_sfX(sfaI) * cfVp.m(0, 0) + E3D_sfY(sfaI) * cfVp.m(0, 1) + E3D_sfZ(sfaI) * cfVp.m(0, 2) + cfVp.m(0, 3)) / sfaW + 1) * scrW * 0.5
    cfStY = (1 - (E3D_sfX(sfaI) * cfVp.m(1, 0) + E3D_sfY(sfaI) * cfVp.m(1, 1) + E3D_sfZ(sfaI) * cfVp.m(1, 2) + cfVp.m(1, 3)) / sfaW) * scrH * 0.5
    If cfStX >= 0 And cfStX < scrW And cfStY >= 0 And cfStY < scrH Then CF_StarAt% = -1
End Function

' A level camera at (0, 0, csZ) looking down the rail, into cfVp.
Sub CF_Straight (csZ As Single)
    Dim csProj As E3D_Matrix4, csView As E3D_Matrix4
    cam.POS.x = 0 : cam.POS.y = 0 : cam.POS.z = csZ
    cam.target.x = 10 : cam.target.y = 0 : cam.target.z = csZ
    cam.up.x = 0 : cam.up.y = 1 : cam.up.z = 0
    cam.fov = GAME_FOV
    E3D_MatPerspective cam, scrW / scrH, csProj
    E3D_MatLookAt cam, csView
    E3D_MatMul csProj, csView, cfVp
End Sub
