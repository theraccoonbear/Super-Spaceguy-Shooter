' camrig_test.bas -- the camera rig (src/3d/camrig.bas, #541)
'
' camera.ini loads, every state's tuning is there (a section's missing key comes from [combat]),
' a bad value is refused; and the rig's follow and pose give exactly the chase camera the game had
' before the rig (the formula as it stood in player.bas), over a grid of ship positions,
' velocities, lag and look-ahead states and top speeds.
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
ctOk = CAM_Load%("[combat]" + Chr$(10) + "lag_rate=0.1" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "look_div=0" + Chr$(10) + "lead_x=7" + Chr$(10) + "fwd_scale=0" + Chr$(10) + "[boss]" + Chr$(13) + Chr$(10) + "lag_rate=0.2" + Chr$(10))
CT_Assert ctOk And camTune(CAM_T_BOSS).lagRate = Val("0.2") And camTune(CAM_T_BOSS).leadX = 7 And camTune(CAM_T_ASTEROID).lagRate = Val("0.1"), "a section's own key wins; a key it leaves out comes from [combat]"
ctOk = CAM_Load%("[combat]" + Chr$(10) + "lag_rate=0.1" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "lead_x=7" + Chr$(10) + "fwd_scale=0" + Chr$(10))
CT_Assert ctOk = 0 And InStr(camLoadErr, "look_div") > 0, "a missing key is refused, by name (" + camLoadErr + ")"
ctOk = CAM_Load%("[combat]" + Chr$(10) + "lag_rate=0" + Chr$(10) + "look_rate=0.05" + Chr$(10) + "look_div=0" + Chr$(10) + "lead_x=7" + Chr$(10) + "fwd_scale=0" + Chr$(10))
CT_Assert ctOk = 0, "a lag_rate of 0 is refused (" + camLoadErr + ")"

Print ""
Print "--- the rig gives the chase camera as it was before it ---"
ctOk = CAM_Load%(_EMBEDDED$("CFGCAMERA"))
Dim Shared ctI As Integer, ctBad As Integer, ctN As Integer, ctF As Integer
Dim Shared ctSX As Single, ctSY As Single, ctSZ As Single, ctVY As Single, ctVZ As Single, ctMax As Single
Dim Shared ctLY As Single, ctLZ As Single, ctFY As Single, ctFZ As Single
Dim Shared ctOLY As Single, ctOLZ As Single, ctOFY As Single, ctOFZ As Single
Dim Shared ctX As Single, ctY As Single, ctZ As Single, ctTX As Single, ctTY As Single, ctTZ As Single
Dim Shared ctOX As Single, ctOY As Single, ctOZ As Single, ctOTX As Single, ctOTY As Single, ctOTZ As Single
Dim Shared ctHold As Integer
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
        CAM_Follow CAM_T_COMBAT, ctSY, ctSZ, ctVY, ctVZ, ctMax, ctHold, ctLY, ctLZ, ctFY, ctFZ
        CAM_Pose CAM_T_COMBAT, ctSX, ctSY, ctSZ, ctLY, ctLZ, ctFY, ctFZ, CAM_CHASE_X, CAM_CHASE_Y, ctX, ctY, ctZ, ctTX, ctTY, ctTZ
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
Print "Results:" + Str$(ctPassed) + " passed," + Str$(ctFailed) + " failed"
If ctFailed > 0 Then System 1
System 0
