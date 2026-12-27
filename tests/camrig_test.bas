' camrig_test.bas -- the camera rig (src/3d/camrig.bas, #541)
'
' camera.ini loads, every state's tuning is there (a section's missing key comes from [combat]),
' a bad value is refused; the [legacy] tuning (the --cam-dev A/B) gives exactly the chase camera
' the game had before the rig (the formula as it stood in player.bas), over a grid of ship
' positions, velocities, lag and look-ahead states and top speeds; and the rig: at rest it is that
' same camera, its lag moves the view without turning it, its look-ahead is at most 1 either way,
' and its turn reaches turn_max / pitch_max at most turn_rate a frame. The locked angle (TAB) is the
' chase pose at its offset, not turning with the lag, and closing the orbit view eases onto it.
'
' Build: ./tools/buildqb tests/camrig_test.bas
' Run:   builds/camrig_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/camera.ini':'CFGCAMERA'

Sub DBG_Print (ctDbg As String) : End Sub

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/3d/camrig.bas'

Dim Shared ctPassed As Integer, ctFailed As Integer

Sub CT_Assert (ctaCond As Integer, ctaName As String)
    If ctaCond Then
        Print "PASS  " + ctaName
        ctPassed = ctPassed + 1
    Else
        Print "FAIL  " + ctaName
        ctFailed = ctFailed + 1
    End If
End Sub

Print "=== camrig_test ==="

Print ""
Print "--- camera.ini ---"
Dim Shared ctOk As Integer, ctT As Integer, ctAll As Integer
ctOk = CAM_Load%(_EMBEDDED$("CFGCAMERA"))
CT_Assert ctOk, "camera.ini loads " + camLoadErr
ctAll = -1
For ctT = 0 To CAM_TUNES - 1
    If camTune(ctT).lagRate <= 0 Or camTune(ctT).lookRate <= 0 Or camTune(ctT).leadX <= 0 Then ctAll = 0
Next ctT
CT_Assert ctAll, "every camera state has a tuning (combat, boss, asteroid, slingshot, arrival, cinematic, tutorial)"
ctOk = CAM_Load%("[combat]" + Chr$(10) + "lag_rate=0.1" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "look_div=0" + Chr$(10) + "lead_x=7" + Chr$(10) + "fwd_scale=0" + Chr$(10) + "turn_rate=1" + Chr$(10) + "[stars]" + Chr$(10) + "parallax_mid=0.5" + Chr$(10) + "parallax_near=1" + Chr$(10) + "[arrival]" + Chr$(10) + "cinematic_at=60" + Chr$(10) + "[lock]" + Chr$(10) + "exit_keep=0.85" + Chr$(10) + "[boss]" + Chr$(13) + Chr$(10) + "lag_rate=0.2" + Chr$(10))
CT_Assert ctOk And camTune(CAM_T_BOSS).lagRate = Val("0.2") And camTune(CAM_T_BOSS).leadX = 7 And camTune(CAM_T_ASTEROID).lagRate = Val("0.1") And E3D_sfParallax(1) = 0.5 And E3D_sfParallax(2) = 1, "a section's own key wins; a key it leaves out comes from [combat]; [stars] sets the parallax"
ctOk = CAM_Load%("[combat]" + Chr$(10) + "lag_rate=0.1" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "lead_x=7" + Chr$(10) + "fwd_scale=0" + Chr$(10))
CT_Assert ctOk = 0 And InStr(camLoadErr, "look_div") > 0, "a missing key is refused, by name (" + camLoadErr + ")"
ctOk = CAM_Load%("[combat]" + Chr$(10) + "lag_rate=0" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "look_div=0" + Chr$(10) + "lead_x=7" + Chr$(10) + "fwd_scale=0" + Chr$(10))
CT_Assert ctOk = 0, "a lag_rate of 0 is refused (" + camLoadErr + ")"
ctOk = CAM_Load%("[combat]" + Chr$(10) + "lag_rate=0.1" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "look_div=0" + Chr$(10) + "lead_x=7" + Chr$(10) + "turn_rate=1" + Chr$(10) + "[stars]" + Chr$(10) + "parallax_mid=1.5" + Chr$(10) + "parallax_near=1" + Chr$(10))
CT_Assert ctOk = 0 And InStr(camLoadErr, "parallax_mid") > 0, "a star parallax past 1 is refused (" + camLoadErr + ")"
ctOk = CAM_Load%("[combat]" + Chr$(10) + "lag_rate=0.1" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "look_div=0" + Chr$(10) + "lead_x=7" + Chr$(10) + "turn_rate=1" + Chr$(10))
CT_Assert ctOk = 0 And InStr(camLoadErr, "[stars]") > 0, "a missing [stars] parallax is refused (" + camLoadErr + ")"
ctOk = CAM_Load%("[combat]" + Chr$(10) + "lag_rate=0.1" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "look_div=0" + Chr$(10) + "lead_x=7" + Chr$(10) + "turn_rate=1" + Chr$(10) + "[stars]" + Chr$(10) + "parallax_mid=0" + Chr$(10) + "parallax_near=1" + Chr$(10) + "[arrival]" + Chr$(10) + "cinematic_at=20" + Chr$(10))
CT_Assert ctOk = 0 And InStr(camLoadErr, "cinematic_at") > 0, "a cinematic before the arrival's enemy wipe is refused (" + camLoadErr + ")"

Print ""
Print "--- [legacy] is the chase camera as it was before the rig ---"
ctOk = CAM_Load%(_EMBEDDED$("CFGCAMERA"))
Dim Shared ctI As Integer, ctBad As Integer, ctN As Integer, ctF As Integer
Dim Shared ctSX As Single, ctSY As Single, ctSZ As Single, ctVY As Single, ctVZ As Single, ctMax As Single
Dim Shared ctLY As Single, ctLZ As Single, ctFY As Single, ctFZ As Single
Dim Shared ctOLY As Single, ctOLZ As Single, ctOFY As Single, ctOFZ As Single
Dim Shared ctX As Single, ctY As Single, ctZ As Single, ctTX As Single, ctTY As Single, ctTZ As Single
Dim Shared ctOX As Single, ctOY As Single, ctOZ As Single, ctOTX As Single, ctOTY As Single, ctOTZ As Single
Dim Shared ctHold As Integer, ctUY As Single, ctUZ As Single
ctBad = 0 : ctN = 0
For ctI = 0 To 239
    ctSX = (ctI Mod 5) * 13.7 - 20
    ctSY = ((ctI \ 5) Mod 4 - 1.5) * 4.3 : ctSZ = ((ctI \ 20) Mod 3 - 1) * 6.1
    ctVY = ((ctI \ 3) Mod 5 - 2) * 0.06 : ctVZ = ((ctI \ 7) Mod 5 - 2) * 0.07
    ctMax = 0.12 + (ctI Mod 3) * 0.03
    ctHold = (ctI Mod 11 = 0)
    ctLY = ctSY - ((ctI Mod 7) - 3) * 0.4 : ctLZ = ctSZ - ((ctI Mod 9) - 4) * 0.5
    ctFY = ((ctI Mod 6) - 2.5) * 0.3 : ctFZ = ((ctI Mod 4) - 1.5) * 0.5
    ctOLY = ctLY : ctOLZ = ctLZ : ctOFY = ctFY : ctOFZ = ctFZ
    For ctF = 1 To 3
        ' the rig
        CAM_Follow CAM_T_LEGACY, ctSY, ctSZ, ctVY, ctVZ, ctMax, ctHold, ctLY, ctLZ, ctFY, ctFZ, ctUY, ctUZ
        CAM_Pose CAM_T_LEGACY, ctSX, ctSY, ctSZ, ctLY, ctLZ, ctFY, ctFZ, ctUY, ctUZ, CAM_CHASE_X, CAM_CHASE_Y, ctX, ctY, ctZ, ctTX, ctTY, ctTZ
        ' the formula as player.bas had it (PLAYER_CamUpdate, PLAYER_CamPose before #541)
        If ctHold = 0 Then
            ctOLY = ctOLY + (ctSY - ctOLY) * 0.08
            ctOLZ = ctOLZ + (ctSZ - ctOLZ) * 0.08
        End If
        ctOFY = ctOFY + (ctVY / 0.12 - ctOFY) * 0.04
        ctOFZ = ctOFZ + (ctVZ / 0.12 - ctOFZ) * 0.04
        ctOX = ctSX - CAM_CHASE_X
        ctOY = ctOLY + CAM_CHASE_Y - ctOFY * 1.0
        ctOZ = ctOLZ - ctOFZ * 1.0
        ctOTX = ctSX + 8
        ctOTY = ctSY + ctOFY * 8
        ctOTZ = ctSZ + ctOFZ * 8
        ctN = ctN + 1
        If Abs(ctX - ctOX) > 0.00001 Or Abs(ctY - ctOY) > 0.00001 Or Abs(ctZ - ctOZ) > 0.00001 Then ctBad = ctBad + 1
        If Abs(ctTX - ctOTX) > 0.00001 Or Abs(ctTY - ctOTY) > 0.00001 Or Abs(ctTZ - ctOTZ) > 0.00001 Then ctBad = ctBad + 1
        If Abs(ctLY - ctOLY) > 0.00001 Or Abs(ctFZ - ctOFZ) > 0.00001 Then ctBad = ctBad + 1
        ctSY = ctSY + ctVY : ctSZ = ctSZ + ctVZ
    Next ctF
Next ctI
CT_Assert ctBad = 0, "position, target, lag and look-ahead match the old formula," + Str$(ctN) + " frames (" + LTrim$(Str$(ctBad)) + " differ)"

Print ""
Print "--- the rig ---"
Dim Shared ctRX As Single, ctRY As Single, ctRZ As Single, ctRTX As Single, ctRTY As Single, ctRTZ As Single, ctYaw As Single
CT_Assert camTune(CAM_T_COMBAT).mode = CAM_MODE_RIG And camTune(CAM_T_LEGACY).mode = CAM_MODE_LEGACY, "combat is a rig tuning, [legacy] the old camera"
' at rest (the lag on the ship, no look-ahead) the rig and [legacy] give one pose: a still ship looks as it did
ctBad = 0
For ctI = 0 To 11
    ctSX = ctI * 3.1 - 9 : ctSY = (ctI Mod 4 - 1.5) * 3 : ctSZ = (ctI Mod 3 - 1) * 5
    CAM_Pose CAM_T_COMBAT, ctSX, ctSY, ctSZ, ctSY, ctSZ, 0, 0, 0, 0, CAM_CHASE_X, CAM_CHASE_Y, ctRX, ctRY, ctRZ, ctRTX, ctRTY, ctRTZ
    CAM_Pose CAM_T_LEGACY, ctSX, ctSY, ctSZ, ctSY, ctSZ, 0, 0, 0, 0, CAM_CHASE_X, CAM_CHASE_Y, ctX, ctY, ctZ, ctTX, ctTY, ctTZ
    If Abs(ctRX - ctX) + Abs(ctRY - ctY) + Abs(ctRZ - ctZ) + Abs(ctRTX - ctTX) + Abs(ctRTY - ctTY) + Abs(ctRTZ - ctTZ) > 0.00001 Then ctBad = ctBad + 1
Next ctI
CT_Assert ctBad = 0, "at rest the rig's pose is the old one (a still ship is framed as before)"
' the lag alone moves the camera and its aim together: the view stays parallel to the rail
ctBad = 0
For ctI = 0 To 11
    ctLY = (ctI Mod 4 - 1.5) * 2 : ctLZ = (ctI Mod 3 - 1) * 3
    CAM_Pose CAM_T_COMBAT, 0, 0, 0, ctLY, ctLZ, 0, 0, 0, 0, CAM_CHASE_X, CAM_CHASE_Y, ctRX, ctRY, ctRZ, ctRTX, ctRTY, ctRTZ
    If Abs(ctRTZ - ctRZ) > 0.00001 Or Abs((ctRTY - ctRY) + CAM_CHASE_Y) > 0.00001 Then ctBad = ctBad + 1
Next ctI
CT_Assert ctBad = 0, "the lag moves the view without turning it"
' a look-ahead toward the side shifts the camera lead_lat that way and turns it by the turn state
CAM_Pose CAM_T_COMBAT, 0, 0, 0, 0, 0, 0, 1, 0, camTune(CAM_T_COMBAT).turnMax, CAM_CHASE_X, CAM_CHASE_Y, ctRX, ctRY, ctRZ, ctRTX, ctRTY, ctRTZ
ctYaw = _Atan2(ctRTZ - ctRZ, ctRTX - ctRX)
CT_Assert Abs(ctRZ - camTune(CAM_T_COMBAT).leadLat) < 0.00001 And Abs(ctYaw - camTune(CAM_T_COMBAT).turnMax) < 0.0001, "a full look-ahead: the camera shifted lead_lat, the view turned turn_max"
' the follow: the look-ahead tops out at 1, the turn reaches its share of turn_max by turn_rate steps
ctLY = 0 : ctLZ = 0 : ctFY = 0 : ctFZ = 0 : ctUY = 0 : ctUZ = 0
ctBad = 0
Dim Shared ctPrevU As Single, ctStepMax As Single
ctStepMax = 0
For ctF = 1 To 400
    ctPrevU = ctUZ
    CAM_Follow CAM_T_COMBAT, 0, 0, 0, 0.3, 0.12, 0, ctLY, ctLZ, ctFY, ctFZ, ctUY, ctUZ
    If Abs(ctUZ - ctPrevU) > ctStepMax Then ctStepMax = Abs(ctUZ - ctPrevU)
    If ctFZ > 1.00001 Then ctBad = ctBad + 1
Next ctF
CT_Assert ctBad = 0 And Abs(ctFZ - 1) < 0.0001, "a sideways speed past the top speed gives a look-ahead of 1, no more"
CT_Assert Abs(ctUZ - camTune(CAM_T_COMBAT).turnMax) < 0.0001 And ctStepMax <= camTune(CAM_T_COMBAT).turnRate + 0.000001, "the turn reaches turn_max, at most turn_rate a frame"
ctLY = 0 : ctLZ = 0 : ctFY = 0 : ctFZ = 0 : ctUY = 0 : ctUZ = 0
For ctF = 1 To 400 : CAM_Follow CAM_T_LEGACY, 0, 0, 0, 0.12, 0.12, 0, ctLY, ctLZ, ctFY, ctFZ, ctUY, ctUZ : Next ctF
CT_Assert ctUY = 0 And ctUZ = 0, "[legacy] has no turn state (its turn is the old aim)"
ctOk = CAM_Load%("[combat]" + Chr$(10) + "mode=spin" + Chr$(10) + "lag_rate=0.1" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "look_div=0" + Chr$(10) + "lead_x=7" + Chr$(10) + "turn_rate=1" + Chr$(10))
CT_Assert ctOk = 0 And InStr(camLoadErr, "mode") > 0, "an unknown mode is refused (" + camLoadErr + ")"
ctOk = CAM_Load%("[combat]" + Chr$(10) + "mode=rig" + Chr$(10) + "lag_rate=0.1" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "look_div=0" + Chr$(10) + "lead_x=7" + Chr$(10))
CT_Assert ctOk = 0 And InStr(camLoadErr, "turn_rate") > 0, "a rig tuning needs a turn_rate (" + camLoadErr + ")"
ctOk = CAM_Load%(_EMBEDDED$("CFGCAMERA"))

' the locked angle (P5): the chase pose with the lock's offset, keeping the rig's lag and look-ahead
Dim Shared ctK As Single, ctE As Single, ctDX As Single, ctDY As Single, ctDZ As Single, ctL As Single
ctOk = CAM_Load%("[combat]" + Chr$(10) + "lag_rate=0.1" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "look_div=0" + Chr$(10) + "lead_x=7" + Chr$(10) + "turn_rate=1" + Chr$(10) + "[stars]" + Chr$(10) + "parallax_mid=0" + Chr$(10) + "parallax_near=1" + Chr$(10) + "[arrival]" + Chr$(10) + "cinematic_at=60" + Chr$(10))
CT_Assert ctOk = 0 And InStr(camLoadErr, "exit_keep") > 0, "a missing [lock] exit_keep is refused (" + camLoadErr + ")"
ctOk = CAM_Load%("[combat]" + Chr$(10) + "lag_rate=0.1" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "look_div=0" + Chr$(10) + "lead_x=7" + Chr$(10) + "turn_rate=1" + Chr$(10) + "[stars]" + Chr$(10) + "parallax_mid=0" + Chr$(10) + "parallax_near=1" + Chr$(10) + "[arrival]" + Chr$(10) + "cinematic_at=60" + Chr$(10) + "[lock]" + Chr$(10) + "exit_keep=1" + Chr$(10))
CT_Assert ctOk = 0 And InStr(camLoadErr, "exit_keep") > 0, "an exit_keep of 1 (never closing) is refused (" + camLoadErr + ")"
ctOk = CAM_Load%(_EMBEDDED$("CFGCAMERA"))
gameState = GS_PLAYING : levelType = LEVEL_COMBAT : tutorialRun = 0 : camLegacy = 0
shipMaxVel = 0.12 : player.px = 40 : player.py = 1.5 : player.pz = -2
camF.lagY = 0.4 : camF.lagZ = -0.7 : camF.fwdY = 0.5 : camF.fwdZ = -0.3 : camF.turnY = 0.02 : camF.turnZ = -0.03
camF.orbitMode = 0 : camF.angleLocked = 0
CAM_ShipPose ctOX, ctOY, ctOZ, ctOTX, ctOTY, ctOTZ
camF.angleLocked = -1 : camF.orbitPhi = CAM_DEFAULT_PHI : camF.orbitR = CAM_DEFAULT_R : camF.orbitTheta = _Pi
CAM_ShipPose ctX, ctY, ctZ, ctTX, ctTY, ctTZ
ctE = Abs(ctX - ctOX) + Abs(ctY - ctOY) + Abs(ctZ - ctOZ) + Abs(ctTX - ctOTX) + Abs(ctTY - ctOTY) + Abs(ctTZ - ctOTZ)
CT_Assert ctE < 0.01, "locked at the default angle is the chase pose (off by" + Str$(ctE) + ")"
camF.orbitPhi = 0.5 : camF.orbitR = 9
CAM_ShipPose ctX, ctY, ctZ, ctTX, ctTY, ctTZ
ctE = Abs(ctX - (player.px - 9 * Cos(0.5))) + Abs(ctY - (ctOY - CAM_CHASE_Y + 9 * Sin(0.5))) + Abs(ctZ - ctOZ) + Abs(ctTX - ctOTX)
CT_Assert ctE < 0.001, "a locked angle puts the camera at its offset from the rig's lagged point, aimed the rig's lead ahead (off by" + Str$(ctE) + ")"
ctDX = ctTX - ctX : ctDY = ctTY - ctY : ctDZ = ctTZ - ctZ
camF.lagY = camF.lagY + 2 : camF.lagZ = camF.lagZ - 3
CAM_ShipPose ctX, ctY, ctZ, ctTX, ctTY, ctTZ
ctE = Abs(ctTX - ctX - ctDX) + Abs(ctTY - ctY - ctDY) + Abs(ctTZ - ctZ - ctDZ)
CT_Assert ctE < 0.0001, "the locked view does not turn with the lag (its direction off by" + Str$(ctE) + ")"
' the orbit view closing: the first frame is where the orbit view was, then it eases onto the lock
camF.orbitMode = -1 : camOrbitWas = 0 : CAM_BlendClear
CAM_Frame
ctOX = cam.POS.x : ctOY = cam.POS.y : ctOZ = cam.POS.z : ctOTX = cam.target.x : ctOTY = cam.target.y : ctOTZ = cam.target.z
camF.orbitMode = 0 : camF.angleLocked = -1
CAM_Frame
ctE = Abs(cam.POS.x - ctOX) + Abs(cam.POS.y - ctOY) + Abs(cam.POS.z - ctOZ) + Abs(cam.target.x - ctOTX) + Abs(cam.target.y - ctOTY) + Abs(cam.target.z - ctOTZ)
CT_Assert ctE < 0.001, "the frame the orbit view closes starts where the view was (off by" + Str$(ctE) + ")"
For ctF = 1 To 40 : CAM_Frame : Next ctF
CAM_ShipPose ctX, ctY, ctZ, ctTX, ctTY, ctTZ
ctE = Abs(cam.POS.x - ctX) + Abs(cam.POS.y - ctY) + Abs(cam.POS.z - ctZ) + Abs(cam.target.x - ctTX) + Abs(cam.target.y - ctTY) + Abs(cam.target.z - ctTZ)
CT_Assert ctE < 0.01, "40 frames on it has eased onto the locked pose (off by" + Str$(ctE) + ")"
camF.orbitMode = 0 : camF.angleLocked = 0 : camOrbitWas = 0 : CAM_BlendClear

Print ""
Print "Results:" + Str$(ctPassed) + " passed," + Str$(ctFailed) + " failed"
If ctFailed > 0 Then System 1
System 0
