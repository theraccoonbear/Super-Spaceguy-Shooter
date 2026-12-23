' camrig.bas -- the camera rig (#541): one follow model, its tunings, and the pose it gives
'
' The follow state is camF (dims.bas): the lagged ship position (lagY/Z) and the smoothed
' look-ahead (fwdY/Z, the ship's velocity over a full-speed divisor). Each frame
'   CAM_Follow t, ...     eases that state toward the ship (PLAYER_CamUpdate calls it)
'   CAM_Pose t, ...       turns it and the ship into a camera position and target (pure)
' t is a tuning, camTune(CAM_T_*), read from assets/config/camera.ini: one [section] per
' camera state (combat, boss, asteroid, slingshot, arrival, cinematic, tutorial), each key
' falling back to [combat] when its section leaves it out.
'
'   ok = CAM_Load%(text$)    parse camera.ini; 0 and camLoadErr on a bad or missing value
'   t = CAM_TuneFor%         the tuning for this frame's state
' No drawing and no game flow here; the measurement and the dev readout are cammetric.bas.
' Local variable prefix: cr*

Const CAM_T_COMBAT = 0
Const CAM_T_BOSS = 1
Const CAM_T_ASTEROID = 2
Const CAM_T_SLINGSHOT = 3
Const CAM_T_ARRIVAL = 4
Const CAM_T_CINEMATIC = 5
Const CAM_T_TUTORIAL = 6
Const CAM_TUNES = 7

Type CamTune
    lagRate  As Double   ' position lag: share of the gap to the ship closed a frame
    lookRate As Double   ' look-ahead: share of the gap to its target closed a frame
    lookDiv  As Double   ' the sideways speed that gives a full look-ahead (0 = the ship's top speed)
    leadX    As Double   ' the target's distance ahead of the ship
    fwdScale As Double   ' the camera pulled back against the look-ahead
End Type

Dim Shared camTune(0 To CAM_TUNES - 1) As CamTune
Dim Shared camLoadErr As String
Dim Shared camCfg As String   ' camera.ini parsed, keys "section.key"
Dim Shared camViewRoll As Single, camViewFov As Single   ' this frame's scenery roll (radians) and FOV, set with the view (the readout and the measurement)
Dim Shared camShiftX As Single, camShiftY As Single, camShiftZ As Single   ' how far REBASE_Ship has moved the frame since the last measurement (cammetric.bas leaves it out of the camera's motion)

Function CAM_TuneName$ (crnT As Integer)
    Select Case crnT
        Case CAM_T_COMBAT: CAM_TuneName$ = "combat"
        Case CAM_T_BOSS: CAM_TuneName$ = "boss"
        Case CAM_T_ASTEROID: CAM_TuneName$ = "asteroid"
        Case CAM_T_SLINGSHOT: CAM_TuneName$ = "slingshot"
        Case CAM_T_ARRIVAL: CAM_TuneName$ = "arrival"
        Case CAM_T_CINEMATIC: CAM_TuneName$ = "cinematic"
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

' A knob for tuning crkT: its own section's value, else [combat]'s; crkOk = 0 when neither has it.
Function CAM_Knob# (crkT As Integer, crkKey As String, crkOk As Integer)
    Dim crkV As String
    crkV = CFG_Get$(camCfg, CAM_TuneName$(crkT) + "." + crkKey)
    If crkV = "" Then crkV = CFG_Get$(camCfg, "combat." + crkKey)
    If crkV = "" Then
        crkOk = 0
        If camLoadErr = "" Then camLoadErr = "camera.ini: no " + crkKey + " for [" + CAM_TuneName$(crkT) + "]"
    End If
    CAM_Knob# = Val(crkV)
End Function

Function CAM_Load% (crlSrc As String)
    Dim crlT As Integer, crlOk As Integer
    camLoadErr = "" : crlOk = -1
    camCfg = CFG_Parse$(CAM_Sectioned$(crlSrc))
    For crlT = 0 To CAM_TUNES - 1
        camTune(crlT).lagRate = CAM_Knob#(crlT, "lag_rate", crlOk)
        camTune(crlT).lookRate = CAM_Knob#(crlT, "look_rate", crlOk)
        camTune(crlT).lookDiv = CAM_Knob#(crlT, "look_div", crlOk)
        camTune(crlT).leadX = CAM_Knob#(crlT, "lead_x", crlOk)
        camTune(crlT).fwdScale = CAM_Knob#(crlT, "fwd_scale", crlOk)
        If crlOk Then
            If camTune(crlT).lagRate <= 0 Or camTune(crlT).lagRate > 1 Or camTune(crlT).lookRate <= 0 Or camTune(crlT).lookRate > 1 Then
                crlOk = 0 : camLoadErr = "camera.ini: [" + CAM_TuneName$(crlT) + "] lag_rate and look_rate must be in (0, 1]"
            ElseIf camTune(crlT).lookDiv < 0 Or camTune(crlT).leadX <= 0 Then
                crlOk = 0 : camLoadErr = "camera.ini: [" + CAM_TuneName$(crlT) + "] look_div must be 0 or more, lead_x more than 0"
            End If
        End If
    Next crlT
    CAM_Load% = crlOk
End Function

' The tuning for this frame's camera state.
Function CAM_TuneFor%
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
' look-ahead toward its velocity over the tuning's divisor (crfMaxV, the ship's top speed, when 0).
Sub CAM_Follow (crfT As Integer, crfY As Single, crfZ As Single, crfVY As Single, crfVZ As Single, crfMaxV As Single, crfHold As Integer, crfLagY As Single, crfLagZ As Single, crfFwdY As Single, crfFwdZ As Single)
    Dim crfDiv As Double, crfTY As Single, crfTZ As Single
    If crfHold = 0 Then
        crfLagY = crfLagY + (crfY - crfLagY) * camTune(crfT).lagRate
        crfLagZ = crfLagZ + (crfZ - crfLagZ) * camTune(crfT).lagRate
    End If
    crfDiv = camTune(crfT).lookDiv
    If crfDiv <= 0 Then crfDiv = crfMaxV
    If crfDiv <= 0 Then crfDiv = 1
    crfTY = crfVY / crfDiv : crfTZ = crfVZ / crfDiv
    crfFwdY = crfFwdY + (crfTY - crfFwdY) * camTune(crfT).lookRate
    crfFwdZ = crfFwdZ + (crfTZ - crfFwdZ) * camTune(crfT).lookRate
End Sub

' The camera's position and target from the follow state and the ship (chase offset crpCX
' behind, crpCY above).
Sub CAM_Pose (crpT As Integer, crpSX As Single, crpSY As Single, crpSZ As Single, crpLagY As Single, crpLagZ As Single, crpFwdY As Single, crpFwdZ As Single, crpCX As Double, crpCY As Double, crpX As Single, crpY As Single, crpZ As Single, crpTX As Single, crpTY As Single, crpTZ As Single)
    crpX = crpSX - crpCX
    crpY = crpLagY + crpCY - crpFwdY * camTune(crpT).fwdScale
    crpZ = crpLagZ - crpFwdZ * camTune(crpT).fwdScale
    crpTX = crpSX + camTune(crpT).leadX
    crpTY = crpSY + crpFwdY * camTune(crpT).leadX
    crpTZ = crpSZ + crpFwdZ * camTune(crpT).leadX
End Sub

' The follow state (camF) eased toward the ship for this frame's tuning; the lag is held in the cinematic.
Sub CAM_FollowShip
    Dim crsLY As Single, crsLZ As Single, crsFY As Single, crsFZ As Single
    crsLY = camF.lagY : crsLZ = camF.lagZ : crsFY = camF.fwdY : crsFZ = camF.fwdZ
    CAM_Follow CAM_TuneFor%, player.py, player.pz, playerVY, playerVZ, shipMaxVel, (gameState = GS_CINEMATIC), crsLY, crsLZ, crsFY, crsFZ
    camF.lagY = crsLY : camF.lagZ = crsLZ : camF.fwdY = crsFY : camF.fwdZ = crsFZ
End Sub

' The chase pose from the follow state and the ship, for this frame's tuning.
Sub CAM_ShipPose (crhX As Single, crhY As Single, crhZ As Single, crhTX As Single, crhTY As Single, crhTZ As Single)
    CAM_Pose CAM_TuneFor%, player.px, player.py, player.pz, camF.lagY, camF.lagZ, camF.fwdY, camF.fwdZ, CAM_CHASE_X, CAM_CHASE_Y, crhX, crhY, crhZ, crhTX, crhTY, crhTZ
End Sub

' This frame's camera (cam.POS, cam.target) in play: the follow state eased, the chase pose, then
' the cinematic's held camera, or the orbit view / the locked angle. The view matrices are the caller's.
Sub CAM_Frame
    Dim crfX As Single, crfY As Single, crfZ As Single, crfTX As Single, crfTY As Single, crfTZ As Single
    CAM_FollowShip
    CAM_ShipPose crfX, crfY, crfZ, crfTX, crfTY, crfTZ
    cam.POS.x = crfX : cam.POS.y = crfY : cam.POS.z = crfZ
    cam.target.x = crfTX : cam.target.y = crfTY : cam.target.z = crfTZ
    camViewRoll = 0 : camViewFov = cam.fov
    If gameState = GS_CINEMATIC Then
        cam.POS.x = cinematicCamX
        cam.target.x = cinematicCamX + CAM_CHASE_X + camTune(CAM_T_CINEMATIC).leadX
        cam.target.y = camF.lagY
        cam.target.z = camF.lagZ
    End If
    If (camF.orbitMode Or camF.angleLocked) And gameState <> GS_CINEMATIC Then
        cam.POS.x = player.px + camF.orbitR * Cos(camF.orbitPhi) * Cos(camF.orbitTheta)
        cam.POS.y = player.py + camF.orbitR * Sin(camF.orbitPhi)
        cam.POS.z = player.pz + camF.orbitR * Cos(camF.orbitPhi) * Sin(camF.orbitTheta)
    End If
End Sub
