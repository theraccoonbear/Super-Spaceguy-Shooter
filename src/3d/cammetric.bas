' cammetric.bas -- measuring the camera (#541): per-phase numbers in the milestone log, and the
' --cam-dev readout
'
'   CAM_Measure     once per rendered frame of play, after the frame's view is set
'   CAM_MeasureEnd  write the open phase's line (the run ends)
'   CAM_DevFrame    --cam-dev keys (O switches the chase camera between NEW, the rig, and OLD, [legacy]:
'                   the camera before #541; L reloads assets/config/camera.ini from disk)
'   CAM_DevDraw     --cam-dev readout
'
' A phase is a stretch of frames with one camera state, level and sequence step: combat, boss,
' asteroid, lead (the approach beat), slingshot (slg_fly, slg_warp, slg_dive, slg_exit), arrival,
' cinematic, tutorial. When it ends, with SSS_MILESTONE_LOG set, one line:
'   <frame> CAM phase=<p> level=<n> frames=<n> yaw_max= yaw_p95= pitch_max= roll_max= jump_deg=
'       jump_pos= jump_px= hand_deg= hand_pos= hand_px= off_max= off_p95= wrong_way= wrong_side=
'       sky_px= sky_pop=
' yaw and pitch: the view's turn off the rail (pitch from the chase pose's rest pitch), degrees;
' roll: the scenery view's roll; jump_deg: the largest one-frame change of view direction plus
' roll plus FOV, degrees; jump_pos: of the camera position, units; jump_px: of the ship on screen,
' pixels; hand_*: the same three on the phase's first frame (the hand-over from the phase before,
' 0 after a cut); off: the ship's distance from where a still ship sits on screen, pixels;
' wrong_way: frames with a direction key held past its first 5 frames on which the ship moves the
' other way on screen (more than a quarter pixel); wrong_side: frames with a key held past 30
' frames and the ship on the other side of where a still ship sits (more than 2 px), both resting
' while a force other than the keys moves the ship and a second after; sky_px: the largest distance
' between where a scenery body (the giant, the moons) is drawn and where its direction shows through
' the scenery's view (CAM_SkyAt; the stars' rule), pixels; sky_pop: times the slingshot's giant
' vanishes while it still showed on screen, not faded out (CAM_SkyNote). Orbit-view
' frames are left out. tests/camcheck/check.sh reads the lines.
' Local variable prefix: cm*

Const CM_YAW_BINS = 1800   ' 0.05 degree bins up to 90
Const CM_QUIET = 60
Const CM_OFF_BINS = 400    ' 1 px bins

Dim Shared cmOpen As Integer, cmPhase As String, cmLevel As Integer, cmSeq As Integer, cmLastFrame As Long
Dim Shared cmFrames As Long, cmYawMax As Single, cmPitchMax As Single, cmRollMax As Single
Dim Shared cmJumpDeg As Single, cmJumpPos As Single, cmJumpPx As Single, cmHandDeg As Single, cmHandPos As Single, cmHandPx As Single
Dim Shared cmOffMax As Single, cmWrongWay As Long, cmWrongSide As Long
Dim Shared cmYawHist(0 To CM_YAW_BINS) As Long, cmOffHist(0 To CM_OFF_BINS) As Long
Dim Shared cmPrevDX As Single, cmPrevDY As Single, cmPrevDZ As Single, cmPrevRoll As Single, cmPrevFov As Single
Dim Shared cmPrevX As Single, cmPrevY As Single, cmPrevZ As Single, cmPrevSX As Single, cmPrevSY As Single
Dim Shared cmHeldY As Long, cmHeldZ As Long, cmLastInY As Integer, cmLastInZ As Integer, cmQuiet As Integer
' the readout's latest frame
Dim Shared cmNowYaw As Single, cmNowPitch As Single, cmNowJump As Single, cmNowSX As Single, cmNowSY As Single
Dim Shared cmDevMsg As String, cmDevWasL As Integer, cmDevWasO As Integer

Function CAM_PhaseName$
    If gameState = GS_CINEMATIC Then CAM_PhaseName$ = "cinematic" : Exit Function
    If gameState = GS_PLANET Then CAM_PhaseName$ = "arrival" : Exit Function
    If tutorialRun Then CAM_PhaseName$ = "tutorial" : Exit Function
    Select Case levelType
        Case LEVEL_BOSS: CAM_PhaseName$ = "boss"
        Case LEVEL_ASTEROID: CAM_PhaseName$ = "asteroid"
        Case LEVEL_SLINGSHOT
            Select Case slgsPhase
                Case SLGS_WARP: CAM_PhaseName$ = "slg_warp"
                Case SLGS_DIVE: CAM_PhaseName$ = "slg_dive"
                Case SLGS_EXIT: CAM_PhaseName$ = "slg_exit"
                Case Else: CAM_PhaseName$ = "slg_fly"
            End Select
        Case Else
            If slgLeadF > 0 Then CAM_PhaseName$ = "lead" Else CAM_PhaseName$ = "combat"
    End Select
End Function

Function CM_F$ (cmfV As Single)
    Dim cmfS As String
    cmfS = LTrim$(Str$(Int(cmfV * 100 + 0.5) / 100))
    If Left$(cmfS, 1) = "." Then cmfS = "0" + cmfS
    CM_F$ = cmfS
End Function

' The value under which 95% of a histogram's samples fall (bin width cmpW).
Function CM_P95! (cmpH() As Long, cmpN As Integer, cmpW As Single)
    Dim cmpT As Long, cmpI As Integer, cmpS As Long
    For cmpI = 0 To cmpN : cmpT = cmpT + cmpH(cmpI) : Next cmpI
    If cmpT = 0 Then Exit Function
    For cmpI = 0 To cmpN
        cmpS = cmpS + cmpH(cmpI)
        If cmpS >= cmpT * 0.95 Then CM_P95! = (cmpI + 1) * cmpW : Exit Function
    Next cmpI
    CM_P95! = (cmpN + 1) * cmpW
End Function

Sub CAM_MeasureEnd
    If cmOpen = 0 Then Exit Sub
    cmOpen = 0
    DBG_MilestoneWrite LTrim$(Str$(cmLastFrame)) + " CAM phase=" + cmPhase + " level=" + LTrim$(Str$(cmLevel)) _
        + " frames=" + LTrim$(Str$(cmFrames)) + " yaw_max=" + CM_F$(cmYawMax) + " yaw_p95=" + CM_F$(CM_P95!(cmYawHist(), CM_YAW_BINS, 0.05)) _
        + " pitch_max=" + CM_F$(cmPitchMax) + " roll_max=" + CM_F$(cmRollMax) _
        + " jump_deg=" + CM_F$(cmJumpDeg) + " jump_pos=" + CM_F$(cmJumpPos) + " jump_px=" + CM_F$(cmJumpPx) _
        + " hand_deg=" + CM_F$(cmHandDeg) + " hand_pos=" + CM_F$(cmHandPos) + " hand_px=" + CM_F$(cmHandPx) _
        + " off_max=" + CM_F$(cmOffMax) + " off_p95=" + CM_F$(CM_P95!(cmOffHist(), CM_OFF_BINS, 1)) _
        + " wrong_way=" + LTrim$(Str$(cmWrongWay)) + " wrong_side=" + LTrim$(Str$(cmWrongSide)) _
        + " sky_px=" + CM_F$(camSkyPx) + " sky_pop=" + LTrim$(Str$(camSkyPop))
End Sub

' This frame's view: cam.POS / cam.target, camViewRoll / camViewFov, and the ship through the play
' layer's view (unrolled in the slingshot).
Sub CAM_Measure
    Dim cmP As String, cmCont As Integer, cmI As Integer
    Dim cmDX As Single, cmDY As Single, cmDZ As Single, cmL As Single, cmH As Single
    Dim cmYaw As Single, cmPitch As Single, cmRest As Single, cmDeg As Single, cmPos As Single, cmPx As Single
    Dim cmVp As E3D_Matrix4, cmW As Single, cmSX As Single, cmSY As Single, cmDot As Single
    Dim cmInY As Integer, cmInZ As Integer, cmOff As Single, cmRestSY As Single

    If camF.orbitMode Then cmLastFrame = -9 : Exit Sub
    cmP = CAM_PhaseName$
    cmCont = (gameFrame = cmLastFrame + 1)
    If cmOpen And (cmP <> cmPhase Or levelNum <> cmLevel Or seqIdx <> cmSeq Or cmCont = 0) Then CAM_MeasureEnd
    If cmOpen = 0 Then
        cmOpen = -1 : cmPhase = cmP : cmLevel = levelNum : cmSeq = seqIdx
        cmFrames = 0 : cmYawMax = 0 : cmPitchMax = 0 : cmRollMax = 0
        cmJumpDeg = 0 : cmJumpPos = 0 : cmJumpPx = 0 : cmHandDeg = 0 : cmHandPos = 0 : cmHandPx = 0
        cmOffMax = 0 : cmWrongWay = 0 : cmWrongSide = 0 : camSkyPx = 0 : camSkyPop = 0
        For cmI = 0 To CM_YAW_BINS : cmYawHist(cmI) = 0 : Next cmI
        For cmI = 0 To CM_OFF_BINS : cmOffHist(cmI) = 0 : Next cmI
    End If
    cmFrames = cmFrames + 1

    cmDX = cam.target.x - cam.POS.x : cmDY = cam.target.y - cam.POS.y : cmDZ = cam.target.z - cam.POS.z
    cmL = Sqr(cmDX * cmDX + cmDY * cmDY + cmDZ * cmDZ)
    If cmL < 0.000001 Then cmL = 0.000001
    cmDX = cmDX / cmL : cmDY = cmDY / cmL : cmDZ = cmDZ / cmL
    cmH = Sqr(cmDX * cmDX + cmDZ * cmDZ)
    cmYaw = Abs(_Atan2(cmDZ, cmDX)) * 180 / _Pi
    cmRest = _Atan2(-CAM_CHASE_Y, CAM_CHASE_X + camTune(CAM_T_COMBAT).leadX)
    cmPitch = Abs(_Atan2(cmDY, cmH) - cmRest) * 180 / _Pi
    If cmYaw > cmYawMax Then cmYawMax = cmYaw
    If cmPitch > cmPitchMax Then cmPitchMax = cmPitch
    If Abs(camViewRoll) * 180 / _Pi > cmRollMax Then cmRollMax = Abs(camViewRoll) * 180 / _Pi
    cmI = Int(cmYaw / 0.05) : If cmI > CM_YAW_BINS Then cmI = CM_YAW_BINS
    cmYawHist(cmI) = cmYawHist(cmI) + 1

    ' the ship on screen, through the play layer's view
    If levelType = LEVEL_SLINGSHOT And gameState = GS_PLAYING Then cmVp = slgsVpLevel Else cmVp = vpMat
    cmW = player.px * cmVp.m(3, 0) + player.py * cmVp.m(3, 1) + player.pz * cmVp.m(3, 2) + cmVp.m(3, 3)
    If cmW > 0.0001 Then
        cmSX = ((player.px * cmVp.m(0, 0) + player.py * cmVp.m(0, 1) + player.pz * cmVp.m(0, 2) + cmVp.m(0, 3)) / cmW + 1) * scrW * 0.5
        cmSY = (1 - (player.px * cmVp.m(1, 0) + player.py * cmVp.m(1, 1) + player.pz * cmVp.m(1, 2) + cmVp.m(1, 3)) / cmW) * scrH * 0.5
    Else
        cmSX = cmPrevSX : cmSY = cmPrevSY
    End If
    ' where a still ship sits on screen: the middle across, below it by the chase angle less the aim's
    cmRestSY = scrH / 2 + (scrH / 2) / Tan(camViewFov * _Pi / 360) * Tan(_Atan2(CAM_CHASE_Y, CAM_CHASE_X) - _Atan2(CAM_CHASE_Y, CAM_CHASE_X + camTune(CAM_T_COMBAT).leadX))
    cmOff = Sqr((cmSX - scrW / 2) ^ 2 + (cmSY - cmRestSY) ^ 2)
    If cmOff > cmOffMax Then cmOffMax = cmOff
    cmI = Int(cmOff) : If cmI > CM_OFF_BINS Then cmI = CM_OFF_BINS
    cmOffHist(cmI) = cmOffHist(cmI) + 1

    ' the keys held (none while the flight takes no input)
    If (gameState = GS_PLAYING Or gameState = GS_PLANET) And fuelStranded = 0 And SLINGSHOT_InputOff% = 0 Then
        ' held() is 1 from the keyboard, -1 from a script: compare with 0 (true = -1)
        cmInZ = ((held(E3D_KEY_LEFT) <> 0) Or (held(E3D_KEY_A) <> 0)) - ((held(E3D_KEY_RIGHT) <> 0) Or (held(E3D_KEY_D) <> 0))
        cmInY = ((held(E3D_KEY_DOWN) <> 0) Or (held(E3D_KEY_S) <> 0)) - ((held(E3D_KEY_UP) <> 0) Or (held(E3D_KEY_W) <> 0))
    End If
    If cmInZ <> 0 And cmInZ = cmLastInZ Then cmHeldZ = cmHeldZ + 1 Else cmHeldZ = 1
    If cmInY <> 0 And cmInY = cmLastInY Then cmHeldY = cmHeldY + 1 Else cmHeldY = 1
    ' a force other than the keys (the devourer's pull, an evasive roll) moves the ship past the
    ' camera's lag; the held-key checks rest while it does and for CM_QUIET frames after
    If devPullY <> 0 Or devPullZ <> 0 Or rollTimer > 0 Then cmQuiet = CM_QUIET Else If cmQuiet > 0 Then cmQuiet = cmQuiet - 1
    cmLastInZ = cmInZ : cmLastInY = cmInY

    If cmCont Then
        cmDot = cmDX * cmPrevDX + cmDY * cmPrevDY + cmDZ * cmPrevDZ
        If cmDot > 1 Then cmDot = 1
        If cmDot < -1 Then cmDot = -1
        cmDeg = _Acos(cmDot) * 180 / _Pi + Abs(camViewRoll - cmPrevRoll) * 180 / _Pi + Abs(camViewFov - cmPrevFov)
        cmPos = Sqr((cam.POS.x - cmPrevX - camShiftX) ^ 2 + (cam.POS.y - cmPrevY - camShiftY) ^ 2 + (cam.POS.z - cmPrevZ - camShiftZ) ^ 2)
        cmPx = Sqr((cmSX - cmPrevSX) ^ 2 + (cmSY - cmPrevSY) ^ 2)
        If cmDeg > cmJumpDeg Then cmJumpDeg = cmDeg
        If cmPos > cmJumpPos Then cmJumpPos = cmPos
        If cmPx > cmJumpPx Then cmJumpPx = cmPx
        If cmFrames = 1 Then cmHandDeg = cmDeg : cmHandPos = cmPos : cmHandPx = cmPx
        cmNowJump = cmDeg
        If cmQuiet = 0 And cmInZ <> 0 And cmHeldZ > 5 And cmInZ * (cmSX - cmPrevSX) < -0.25 Then cmWrongWay = cmWrongWay + 1
        If cmQuiet = 0 And cmInY <> 0 And cmHeldY > 5 And cmInY * (cmPrevSY - cmSY) < -0.25 Then cmWrongWay = cmWrongWay + 1
    End If
    If cmQuiet = 0 And cmInZ <> 0 And cmHeldZ > 30 And cmInZ * (cmSX - scrW / 2) < -2 Then cmWrongSide = cmWrongSide + 1
    If cmQuiet = 0 And cmInY <> 0 And cmHeldY > 30 And cmInY * (cmRestSY - cmSY) < -2 Then cmWrongSide = cmWrongSide + 1

    cmPrevDX = cmDX : cmPrevDY = cmDY : cmPrevDZ = cmDZ : cmPrevRoll = camViewRoll : cmPrevFov = camViewFov
    cmPrevX = cam.POS.x : cmPrevY = cam.POS.y : cmPrevZ = cam.POS.z : cmPrevSX = cmSX : cmPrevSY = cmSY
    camShiftX = 0 : camShiftY = 0 : camShiftZ = 0
    cmLastFrame = gameFrame
    cmNowYaw = cmYaw : cmNowPitch = cmPitch : cmNowSX = cmSX - scrW / 2 : cmNowSY = cmSY - cmRestSY
End Sub

Function CAM_DevPath$
    Dim cmdA As String
    cmdA = _StartDir$ + "/assets/config/camera.ini"
    If _FileExists(cmdA) Then CAM_DevPath$ = cmdA : Exit Function
    cmdA = _CWD$ + "/../assets/config/camera.ini"
    If _FileExists(cmdA) Then CAM_DevPath$ = cmdA : Exit Function
    CAM_DevPath$ = ""
End Function

Sub CAM_DevFrame
    Dim cmdL As Integer, cmdO As Integer, cmdP As String
    If cliCamDev = 0 Then Exit Sub
    cmdL = KEY_Down%(76) Or KEY_Down%(108)
    If cmdL And cmDevWasL = 0 Then
        cmdP = CAM_DevPath$
        If cmdP = "" Then
            cmDevMsg = "L: camera.ini not found (run from repo)"
        ElseIf CAM_Load%(_ReadFile$(cmdP)) Then
            cmDevMsg = "camera.ini reloaded"
        Else
            cmDevMsg = camLoadErr
            If CAM_Load%(_Embedded$("CFGCAMERA")) Then cmDevMsg = cmDevMsg + " (kept the built-in)"
        End If
    End If
    cmDevWasL = cmdL
    cmdO = KEY_Down%(79) Or KEY_Down%(111)
    If cmdO And cmDevWasO = 0 Then camLegacy = Not camLegacy : E3D_sfLocked = camLegacy
    cmDevWasO = cmdO
End Sub

Sub CAM_DevLine (cmlRow As Integer, cmlTxt As String)
    Line (0, cmlRow * 9)-(Len(cmlTxt) * 8 + 2, cmlRow * 9 + 8), _RGBA(0, 0, 0, 200), BF
    _PrintString (1, cmlRow * 9), cmlTxt
End Sub

Sub CAM_DevDraw
    If cliCamDev = 0 Then Exit Sub
    _Dest backBuffer
    Color _RGB32(255, 230, 120)
    If camLegacy Then Color _RGB32(255, 140, 90) Else Color _RGB32(120, 255, 160)
    If camLegacy Then CAM_DevLine 0, "CAM OLD (legacy) " + cmPhase + "  O:A/B L:reload" Else CAM_DevLine 0, "CAM NEW " + CAM_TuneName$(CAM_TuneFor%) + " " + cmPhase + "  O:A/B L:reload"
    Color _RGB32(220, 220, 220)
    CAM_DevLine 1, "yaw " + CM_F$(cmNowYaw) + " pit " + CM_F$(cmNowPitch) + " rol " + CM_F$(camViewRoll * 180 / _Pi) + " fov " + CM_F$(camViewFov)
    CAM_DevLine 2, "jump " + CM_F$(cmNowJump) + " max " + CM_F$(cmJumpDeg) + " yawmax " + CM_F$(cmYawMax)
    CAM_DevLine 3, "ship " + CM_F$(cmNowSX) + "," + CM_F$(cmNowSY) + " px  max " + CM_F$(cmOffMax)
    If cmDevMsg <> "" Then Color _RGB32(120, 220, 255) : CAM_DevLine 4, cmDevMsg
End Sub
