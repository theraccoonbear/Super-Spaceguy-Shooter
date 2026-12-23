' camrig.bas -- the camera rig (#541): one follow model, its tunings, and the pose it gives
'
' The follow state is camF (dims.bas): the lagged ship position (lagY/Z), the look-ahead (fwdY/Z,
' the ship's velocity over a full-speed divisor, eased) and the view's turn (turnY/Z, radians).
' Each frame
'   CAM_Follow t, ...     eases that state toward the ship (PLAYER_CamUpdate calls it)
'   CAM_Pose t, ...       turns it and the ship into a camera position and target (pure)
' t is a tuning, camTune(CAM_T_*), read from assets/config/camera.ini: one [section] per
' camera state (combat, boss, asteroid, slingshot, arrival, cinematic, tutorial, and legacy, the
' camera before #541 for the --cam-dev A/B), each key falling back to [combat] when its section
' leaves it out.
'
' mode=rig: the camera follows the ship by moving, not by turning. Its position and its aim
' both trail the ship by the same lag (so the lag never turns the view), both shifted lead_lat
' toward where the ship is heading (the look-ahead), and the view turns at most turn_max (yaw)
' and pitch_max toward it, by at most turn_rate a frame. With look_rate equal to lag_rate the
' look-ahead stays in step with the lag, so the ship moves on screen the way it is steered and
' settles back to the middle without crossing it. mode=legacy: the camera as it was (aimed at
' the ship itself plus lead_x times the look-ahead, pulled back fwd_scale against it).
'
'   ok = CAM_Load%(text$)    parse camera.ini; 0 and camLoadErr on a bad or missing value
'   t = CAM_TuneFor%         the tuning for this frame's state
'   CAM_SkyAt vp, dx, dy, dz, x, y, ok   where a body infinitely far along a direction shows (the sky)
'   tan = CAM_SkyTan!(px)    a screen offset at the rest view as a turn of the sky, for directions
' No drawing and no game flow here; the measurement and the dev readout are cammetric.bas.
' Local variable prefix: cr*

Const CAM_T_COMBAT = 0
Const CAM_T_BOSS = 1
Const CAM_T_ASTEROID = 2
Const CAM_T_SLINGSHOT = 3
Const CAM_T_ARRIVAL = 4
Const CAM_T_CINEMATIC = 5
Const CAM_T_TUTORIAL = 6
Const CAM_T_LEGACY = 7   ' the camera before #541 (--cam-dev O)
Const CAM_TUNES = 8
Const CAM_MODE_LEGACY = 0
Const CAM_MODE_RIG = 1

Type CamTune
    lagRate  As Double   ' position lag: share of the gap to the ship closed a frame
    lookRate As Double   ' look-ahead: share of the gap to its target closed a frame
    lookDiv  As Double   ' the sideways speed that gives a full look-ahead (0 = the ship's top speed)
    leadX    As Double   ' the target's distance ahead of the ship
    fwdScale As Double   ' legacy: the camera pulled back against the look-ahead
    mode     As Integer  ' CAM_MODE_RIG or CAM_MODE_LEGACY
    leadLat  As Double   ' rig: the camera and its aim shifted this far toward a full look-ahead
    turnMax  As Double   ' rig: the largest yaw toward the look-ahead, radians
    pitchMax As Double   ' rig: the largest pitch toward the look-ahead, radians
    turnRate As Double   ' rig: the most the view turns a frame, radians
End Type

Dim Shared camTune(0 To CAM_TUNES - 1) As CamTune
Dim Shared camLoadErr As String
Dim Shared camCfg As String   ' camera.ini parsed, keys "section.key"
Dim Shared camLegacy As Integer   ' --cam-dev O: every chase state uses [legacy] (the A/B)
Dim Shared camArrivalCin As Integer   ' the arrival's frame the cinematic starts on ([arrival] cinematic_at)
Const STAGE_WIPE_AT = 30              ' the arrival's frame the planet's defences wipe the enemies (stage.bas)
Dim Shared camViewRoll As Single, camViewFov As Single   ' this frame's scenery roll (radians) and FOV, set with the view (the readout and the measurement)
Dim Shared camShiftX As Single, camShiftY As Single, camShiftZ As Single   ' how far REBASE_Ship has moved the frame since the last measurement (cammetric.bas leaves it out of the camera's motion)
Dim Shared camSkyPx As Single, camSkyPop As Long   ' this phase: the scenery's largest miss off where the sky puts it (px), and its pops (CAM_SkyNote)
Dim Shared camLockKeep As Double   ' [lock] exit_keep: the share of the orbit view's offset kept each frame after it closes
Dim Shared camBlendX As Single, camBlendY As Single, camBlendZ As Single, camBlendTX As Single, camBlendTY As Single, camBlendTZ As Single   ' that offset, easing out
Dim Shared camOrbitWas As Integer, camLastX As Single, camLastY As Single, camLastZ As Single, camLastTX As Single, camLastTY As Single, camLastTZ As Single

Function CAM_TuneName$ (crnT As Integer)
    Select Case crnT
        Case CAM_T_COMBAT: CAM_TuneName$ = "combat"
        Case CAM_T_BOSS: CAM_TuneName$ = "boss"
        Case CAM_T_ASTEROID: CAM_TuneName$ = "asteroid"
        Case CAM_T_SLINGSHOT: CAM_TuneName$ = "slingshot"
        Case CAM_T_ARRIVAL: CAM_TuneName$ = "arrival"
        Case CAM_T_CINEMATIC: CAM_TuneName$ = "cinematic"
        Case CAM_T_LEGACY: CAM_TuneName$ = "legacy"
        Case Else: CAM_TuneName$ = "tutorial"
    End Select
End Function

' The ini's text with every key prefixed by its [section] ("combat.lag_rate=0.08"), for CFG_Parse$.
Function CAM_Sectioned$ (crsSrc As String)
    Dim crsP As Long, crsQ As Long, crsL As String, crsSec As String, crsOut As String
    crsP = 1 : crsSec = "combat"
    Do While crsP <= Len(crsSrc)
        crsQ = InStr(crsP, crsSrc, Chr$(10))
        If crsQ = 0 Then crsQ = Len(crsSrc) + 1
        crsL = LTrim$(RTrim$(Mid$(crsSrc, crsP, crsQ - crsP)))
        If Right$(crsL, 1) = Chr$(13) Then crsL = RTrim$(Left$(crsL, Len(crsL) - 1))
        crsP = crsQ + 1
        If Left$(crsL, 1) = "[" And Right$(crsL, 1) = "]" Then
            crsSec = LCase$(Mid$(crsL, 2, Len(crsL) - 2))
        ElseIf InStr(crsL, "=") > 1 And Left$(crsL, 1) <> ";" Then
            crsOut = crsOut + crsSec + "." + crsL + Chr$(10)
        End If
    Loop
    CAM_Sectioned$ = crsOut
End Function

' A knob for tuning crkT: its own section's value, else [combat]'s, else crkDef when crkReq is 0;
' with crkReq set and neither section having it, crkOk = 0 and camLoadErr names it.
Function CAM_KnobS$ (crkT As Integer, crkKey As String, crkReq As Integer, crkDef As String, crkOk As Integer)
    Dim crkV As String
    crkV = CFG_Get$(camCfg, CAM_TuneName$(crkT) + "." + crkKey)
    If crkV = "" Then crkV = CFG_Get$(camCfg, "combat." + crkKey)
    If crkV = "" Then
        crkV = crkDef
        If crkReq Then
            crkOk = 0
            If camLoadErr = "" Then camLoadErr = "camera.ini: no " + crkKey + " for [" + CAM_TuneName$(crkT) + "]"
        End If
    End If
    CAM_KnobS$ = crkV
End Function

Function CAM_Knob# (crkT As Integer, crkKey As String, crkOk As Integer)
    CAM_Knob# = Val(CAM_KnobS$(crkT, crkKey, -1, "", crkOk))
End Function

Function CAM_Load% (crlSrc As String)
    Dim crlT As Integer, crlOk As Integer, crlM As String, crlD As Double
    camLoadErr = "" : crlOk = -1
    camCfg = CFG_Parse$(CAM_Sectioned$(crlSrc))
    crlD = _Pi / 180
    For crlT = 0 To CAM_TUNES - 1
        crlM = LCase$(CAM_KnobS$(crlT, "mode", 0, "rig", crlOk))
        If crlM = "legacy" Then
            camTune(crlT).mode = CAM_MODE_LEGACY
        ElseIf crlM = "rig" Then
            camTune(crlT).mode = CAM_MODE_RIG
        ElseIf crlOk Then
            crlOk = 0 : camLoadErr = "camera.ini: [" + CAM_TuneName$(crlT) + "] mode must be rig or legacy, got " + crlM
        End If
        camTune(crlT).lagRate = CAM_Knob#(crlT, "lag_rate", crlOk)
        camTune(crlT).lookRate = CAM_Knob#(crlT, "look_rate", crlOk)
        camTune(crlT).lookDiv = CAM_Knob#(crlT, "look_div", crlOk)
        camTune(crlT).leadX = CAM_Knob#(crlT, "lead_x", crlOk)
        camTune(crlT).fwdScale = Val(CAM_KnobS$(crlT, "fwd_scale", 0, "0", crlOk))
        camTune(crlT).leadLat = Val(CAM_KnobS$(crlT, "lead_lat", 0, "0", crlOk))
        camTune(crlT).turnMax = Val(CAM_KnobS$(crlT, "turn_max", 0, "0", crlOk)) * crlD
        camTune(crlT).pitchMax = Val(CAM_KnobS$(crlT, "pitch_max", 0, "0", crlOk)) * crlD
        camTune(crlT).turnRate = Val(CAM_KnobS$(crlT, "turn_rate", 0, "0", crlOk)) * crlD
        If crlOk Then
            If camTune(crlT).lagRate <= 0 Or camTune(crlT).lagRate > 1 Or camTune(crlT).lookRate <= 0 Or camTune(crlT).lookRate > 1 Then
                crlOk = 0 : camLoadErr = "camera.ini: [" + CAM_TuneName$(crlT) + "] lag_rate and look_rate must be in (0, 1]"
            ElseIf camTune(crlT).lookDiv < 0 Or camTune(crlT).leadX <= 0 Then
                crlOk = 0 : camLoadErr = "camera.ini: [" + CAM_TuneName$(crlT) + "] look_div must be 0 or more, lead_x more than 0"
            ElseIf camTune(crlT).mode = CAM_MODE_RIG And (camTune(crlT).turnMax < 0 Or camTune(crlT).turnMax > 30 * crlD Or camTune(crlT).pitchMax < 0 Or camTune(crlT).pitchMax > 30 * crlD Or camTune(crlT).turnRate <= 0 Or camTune(crlT).leadLat < 0) Then
                crlOk = 0 : camLoadErr = "camera.ini: [" + CAM_TuneName$(crlT) + "] turn_max and pitch_max must be 0 to 30, turn_rate more than 0, lead_lat 0 or more"
            End If
        End If
    Next crlT
    For crlT = 1 To 2
        If crlT = 1 Then crlM = "parallax_mid" Else crlM = "parallax_near"
        If CFG_Get$(camCfg, "stars." + crlM) = "" Then
            If crlOk Then crlOk = 0 : camLoadErr = "camera.ini: no " + crlM + " in [stars]"
        Else
            E3D_sfParallax(crlT) = Val(CFG_Get$(camCfg, "stars." + crlM))
            If crlOk And (E3D_sfParallax(crlT) < 0 Or E3D_sfParallax(crlT) > 1) Then crlOk = 0 : camLoadErr = "camera.ini: [stars] " + crlM + " must be 0 to 1"
        End If
    Next crlT
    E3D_sfParallax(0) = 0
    camArrivalCin = Val(CFG_Get$(camCfg, "arrival.cinematic_at"))
    If crlOk And CFG_Get$(camCfg, "arrival.cinematic_at") = "" Then crlOk = 0 : camLoadErr = "camera.ini: no cinematic_at in [arrival]"
    If crlOk And (camArrivalCin <= STAGE_WIPE_AT Or camArrivalCin > 600) Then crlOk = 0 : camLoadErr = "camera.ini: [arrival] cinematic_at must be after the arrival's enemy wipe (frame" + Str$(STAGE_WIPE_AT) + ") and at most 600"
    camLockKeep = Val(CFG_Get$(camCfg, "lock.exit_keep"))
    If crlOk And CFG_Get$(camCfg, "lock.exit_keep") = "" Then crlOk = 0 : camLoadErr = "camera.ini: no exit_keep in [lock]"
    If crlOk And (camLockKeep < 0 Or camLockKeep >= 1) Then crlOk = 0 : camLoadErr = "camera.ini: [lock] exit_keep must be 0 to below 1"
    CAM_Load% = crlOk
End Function

' The tuning for this frame's camera state ([legacy] for every state under the --cam-dev A/B).
Function CAM_TuneFor%
    If camLegacy Then CAM_TuneFor% = CAM_T_LEGACY : Exit Function
    If gameState = GS_CINEMATIC Then CAM_TuneFor% = CAM_T_CINEMATIC : Exit Function
    If gameState = GS_PLANET Then CAM_TuneFor% = CAM_T_ARRIVAL : Exit Function
    If tutorialRun Then CAM_TuneFor% = CAM_T_TUTORIAL : Exit Function
    Select Case levelType
        Case LEVEL_BOSS: CAM_TuneFor% = CAM_T_BOSS
        Case LEVEL_ASTEROID: CAM_TuneFor% = CAM_T_ASTEROID
        Case LEVEL_SLINGSHOT: CAM_TuneFor% = CAM_T_SLINGSHOT
        Case Else: CAM_TuneFor% = CAM_T_COMBAT
    End Select
End Function

' Ease the follow state toward the ship: the lag toward its position (held when crfHold), the
' look-ahead toward its velocity over the tuning's divisor (crfMaxV, the ship's top speed, when 0;
' at most 1 either way in a rig tuning), and in a rig tuning the view's turn toward its share of
' turn_max / pitch_max, by at most turn_rate (the two together).
Sub CAM_Follow (crfT As Integer, crfY As Single, crfZ As Single, crfVY As Single, crfVZ As Single, crfMaxV As Single, crfHold As Integer, crfLagY As Single, crfLagZ As Single, crfFwdY As Single, crfFwdZ As Single, crfTurnY As Single, crfTurnZ As Single)
    Dim crfDiv As Double, crfTY As Single, crfTZ As Single, crfDY As Double, crfDZ As Double, crfM As Double
    If crfHold = 0 Then
        crfLagY = crfLagY + (crfY - crfLagY) * camTune(crfT).lagRate
        crfLagZ = crfLagZ + (crfZ - crfLagZ) * camTune(crfT).lagRate
    End If
    crfDiv = camTune(crfT).lookDiv
    If crfDiv <= 0 Then crfDiv = crfMaxV
    If crfDiv <= 0 Then crfDiv = 1
    crfTY = crfVY / crfDiv : crfTZ = crfVZ / crfDiv
    If camTune(crfT).mode = CAM_MODE_RIG Then
        If crfTY > 1 Then crfTY = 1
        If crfTY < -1 Then crfTY = -1
        If crfTZ > 1 Then crfTZ = 1
        If crfTZ < -1 Then crfTZ = -1
    End If
    crfFwdY = crfFwdY + (crfTY - crfFwdY) * camTune(crfT).lookRate
    crfFwdZ = crfFwdZ + (crfTZ - crfFwdZ) * camTune(crfT).lookRate
    If camTune(crfT).mode = CAM_MODE_RIG Then
        crfDY = crfFwdY * camTune(crfT).pitchMax - crfTurnY
        crfDZ = crfFwdZ * camTune(crfT).turnMax - crfTurnZ
        crfM = Sqr(crfDY * crfDY + crfDZ * crfDZ)
        If crfM > camTune(crfT).turnRate Then crfDY = crfDY * camTune(crfT).turnRate / crfM : crfDZ = crfDZ * camTune(crfT).turnRate / crfM
        crfTurnY = crfTurnY + crfDY : crfTurnZ = crfTurnZ + crfDZ
    Else
        crfTurnY = 0 : crfTurnZ = 0
    End If
End Sub

' The camera's position and target from the follow state and the ship (chase offset crpCX
' behind, crpCY above).
Sub CAM_Pose (crpT As Integer, crpSX As Single, crpSY As Single, crpSZ As Single, crpLagY As Single, crpLagZ As Single, crpFwdY As Single, crpFwdZ As Single, crpTurnY As Single, crpTurnZ As Single, crpCX As Double, crpCY As Double, crpX As Single, crpY As Single, crpZ As Single, crpTX As Single, crpTY As Single, crpTZ As Single)
    Dim crpD As Double, crpLY As Single, crpLZ As Single
    crpX = crpSX - crpCX
    crpTX = crpSX + camTune(crpT).leadX
    If camTune(crpT).mode = CAM_MODE_RIG Then
        crpLY = crpLagY + crpFwdY * camTune(crpT).leadLat
        crpLZ = crpLagZ + crpFwdZ * camTune(crpT).leadLat
        crpD = crpCX + camTune(crpT).leadX
        crpY = crpLY + crpCY
        crpZ = crpLZ
        crpTY = crpLY + Tan(crpTurnY) * crpD
        crpTZ = crpLZ + Tan(crpTurnZ) * crpD
    Else
        crpY = crpLagY + crpCY - crpFwdY * camTune(crpT).fwdScale
        crpZ = crpLagZ - crpFwdZ * camTune(crpT).fwdScale
        crpTY = crpSY + crpFwdY * camTune(crpT).leadX
        crpTZ = crpSZ + crpFwdZ * camTune(crpT).leadX
    End If
End Sub

' The follow state (camF) eased toward the ship for this frame's tuning; the lag is held in the cinematic.
Sub CAM_FollowShip
    Dim crsLY As Single, crsLZ As Single, crsFY As Single, crsFZ As Single, crsTY As Single, crsTZ As Single
    crsLY = camF.lagY : crsLZ = camF.lagZ : crsFY = camF.fwdY : crsFZ = camF.fwdZ : crsTY = camF.turnY : crsTZ = camF.turnZ
    CAM_Follow CAM_TuneFor%, player.py, player.pz, playerVY, playerVZ, shipMaxVel, (gameState = GS_CINEMATIC), crsLY, crsLZ, crsFY, crsFZ, crsTY, crsTZ
    camF.lagY = crsLY : camF.lagZ = crsLZ : camF.fwdY = crsFY : camF.fwdZ = crsFZ : camF.turnY = crsTY : camF.turnZ = crsTZ
End Sub

' The locked angle (TAB, #311: the orbit view's phi and distance, saved as cam_phi / cam_r) under a
' rig tuning: the chase pose with that offset in place of the default one, so it keeps the rig's
' lag and look-ahead and does not turn with them. Under [legacy] the lock is the old orbit position.
Function CAM_LockRig%
    CAM_LockRig% = (camF.angleLocked <> 0 And camF.orbitMode = 0 And camTune(CAM_TuneFor%).mode = CAM_MODE_RIG)
End Function

' How far behind the ship (x) and above it (y) the camera sits this frame: the chase offset, or the
' locked angle's.
Function CAM_BackX#
    If CAM_LockRig% Then CAM_BackX# = camF.orbitR * Cos(camF.orbitPhi) Else CAM_BackX# = CAM_CHASE_X
End Function

Function CAM_UpY#
    If CAM_LockRig% Then CAM_UpY# = camF.orbitR * Sin(camF.orbitPhi) Else CAM_UpY# = CAM_CHASE_Y
End Function

' The chase pose from the follow state and the ship, for this frame's tuning.
Sub CAM_ShipPose (crhX As Single, crhY As Single, crhZ As Single, crhTX As Single, crhTY As Single, crhTZ As Single)
    CAM_Pose CAM_TuneFor%, player.px, player.py, player.pz, camF.lagY, camF.lagZ, camF.fwdY, camF.fwdZ, camF.turnY, camF.turnZ, CAM_BackX#, CAM_UpY#, crhX, crhY, crhZ, crhTX, crhTY, crhTZ
End Sub

' A fresh starfield round the camera where the chase pose puts it for the ship now, so the first
' frame's stars sit where they will be drawn from (a stage's start in play).
Sub CAM_StarsReset
    Dim crrX As Single, crrY As Single, crrZ As Single, crrTX As Single, crrTY As Single, crrTZ As Single
    CAM_ShipPose crrX, crrY, crrZ, crrTX, crrTY, crrTZ
    StarfieldReset crrX, crrY, crrZ
End Sub

' This frame's camera (cam.POS, cam.target) in play: the follow state eased, the chase pose, then
' the cinematic's held camera, or the orbit view / the old locked angle. When the orbit view closes
' (TAB to the lock, R back to the chase) the camera eases from where the view was ([lock] exit_keep)
' instead of snapping. The view matrices are the caller's.
Sub CAM_Frame
    Dim crfX As Single, crfY As Single, crfZ As Single, crfTX As Single, crfTY As Single, crfTZ As Single
    CAM_FollowShip
    CAM_ShipPose crfX, crfY, crfZ, crfTX, crfTY, crfTZ
    cam.POS.x = crfX : cam.POS.y = crfY : cam.POS.z = crfZ
    cam.target.x = crfTX : cam.target.y = crfTY : cam.target.z = crfTZ
    camViewRoll = 0 : camViewFov = cam.fov
    If gameState = GS_CINEMATIC Then
        ' the camera stops where it is along the rail while the ship flies on; a rig tuning eases its
        ' aim back to the rail itself (the look-ahead and turn running out with the ship's sideways
        ' speed), where [legacy] snapped it there
        cam.POS.x = cinematicCamX + CAM_CHASE_X - CAM_BackX#
        cam.target.x = cam.POS.x + CAM_BackX# + camTune(CAM_TuneFor%).leadX
        If camTune(CAM_TuneFor%).mode = CAM_MODE_LEGACY Then
            cam.target.y = camF.lagY
            cam.target.z = camF.lagZ
        End If
    End If
    If (camF.orbitMode Or (camF.angleLocked And CAM_LockRig% = 0)) And gameState <> GS_CINEMATIC Then
        cam.POS.x = player.px + camF.orbitR * Cos(camF.orbitPhi) * Cos(camF.orbitTheta)
        cam.POS.y = player.py + camF.orbitR * Sin(camF.orbitPhi)
        cam.POS.z = player.pz + camF.orbitR * Cos(camF.orbitPhi) * Sin(camF.orbitTheta)
    End If
    If camF.orbitMode = 0 And camOrbitWas Then
        camBlendX = camLastX - cam.POS.x : camBlendY = camLastY - cam.POS.y : camBlendZ = camLastZ - cam.POS.z
        camBlendTX = camLastTX - cam.target.x : camBlendTY = camLastTY - cam.target.y : camBlendTZ = camLastTZ - cam.target.z
    End If
    If camF.orbitMode = 0 Then
        cam.POS.x = cam.POS.x + camBlendX : cam.POS.y = cam.POS.y + camBlendY : cam.POS.z = cam.POS.z + camBlendZ
        cam.target.x = cam.target.x + camBlendTX : cam.target.y = cam.target.y + camBlendTY : cam.target.z = cam.target.z + camBlendTZ
        camBlendX = camBlendX * camLockKeep : camBlendY = camBlendY * camLockKeep : camBlendZ = camBlendZ * camLockKeep
        camBlendTX = camBlendTX * camLockKeep : camBlendTY = camBlendTY * camLockKeep : camBlendTZ = camBlendTZ * camLockKeep
        If Abs(camBlendX) + Abs(camBlendY) + Abs(camBlendZ) + Abs(camBlendTX) + Abs(camBlendTY) + Abs(camBlendTZ) < 0.001 Then CAM_BlendClear
    End If
    camOrbitWas = camF.orbitMode
    camLastX = cam.POS.x : camLastY = cam.POS.y : camLastZ = cam.POS.z
    camLastTX = cam.target.x : camLastTY = cam.target.y : camLastTZ = cam.target.z
End Sub

' No orbit-exit ease in progress (a new game, or when it has run out).
Sub CAM_BlendClear
    camBlendX = 0 : camBlendY = 0 : camBlendZ = 0 : camBlendTX = 0 : camBlendTY = 0 : camBlendTZ = 0
End Sub

' Where a body infinitely far along the direction (dx, dy, dz) shows through vp: where every star
' straight along it shows (the far stars follow the camera across, so they keep to directions too).
' Roll and FOV come with vp. ok 0 when the direction is behind the view.
Sub CAM_SkyAt (crsVp As E3D_Matrix4, crsDX As Single, crsDY As Single, crsDZ As Single, crsX As Single, crsY As Single, crsOk As Integer)
    Dim crsW As Single
    crsW = crsDX * crsVp.m(3, 0) + crsDY * crsVp.m(3, 1) + crsDZ * crsVp.m(3, 2)
    crsOk = (crsW > 0.00001)
    If crsOk = 0 Then Exit Sub
    crsX = ((crsDX * crsVp.m(0, 0) + crsDY * crsVp.m(0, 1) + crsDZ * crsVp.m(0, 2)) / crsW + 1) * scrW * 0.5
    crsY = (1 - (crsDX * crsVp.m(1, 0) + crsDY * crsVp.m(1, 1) + crsDZ * crsVp.m(1, 2)) / crsW) * scrH * 0.5
End Sub

' px pixels across the screen at the rest view (GAME_FOV, no turn) as the tangent of the sky's turn:
' a direction (1, tan y, tan z) off (1, 0, 0) shows that far off it there.
Function CAM_SkyTan! (crtPx As Single)
    CAM_SkyTan! = crtPx * Tan(GAME_FOV * _Pi / 360) / (scrH / 2)
End Function

' A scenery body drawn missPx off where the sky puts it, and one vanishing while it still showed (pop): the
' phase's largest miss and its count of pops (cammetric.bas writes them as sky_px, sky_pop).
Sub CAM_SkyNote (crnMiss As Single, crnPop As Integer)
    If crnMiss > camSkyPx Then camSkyPx = crnMiss
    If crnPop Then camSkyPop = camSkyPop + 1
End Sub
