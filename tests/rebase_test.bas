' rebase_test.bas -- "the ship is here now" (REBASE_Ship, src/gameplay/rebase.bas, #356)
'
' The primitive: from several ship offsets, velocities and camera states, with stars, particles,
' explosion particles, bolts, rocks and power-ups about, a rebase leaves every one of them where it
' was on screen, the ship included, and the camera's offset from the ship unchanged; velocity kept
' or stopped as asked.
' The hand-overs, flown frame by frame through the real flight (PLAYER_Update), follow camera
' (PLAYER_CamUpdate, PLAYER_CamPose) and starfield: into the slingshot (the approach beat, then the
' stage's frame rebased onto the pocket's start) and out of it (slg_exit_frames with no input, then
' rebased onto combat's centre), from the ship off centre left, right, up and down by several
' amounts and at the centre. Each run is compared frame by frame with the same flight never
' rebased (the hand-over is invisible), and over the window the view never swings: the camera's
' look and its offset from the ship never cross to the other side (no left-then-right), each moves
' a bounded amount a frame, and the ship stays well inside the screen.
'
' Build: ./tools/buildqb tests/rebase_test.bas
' Run:   builds/rebase_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/slingshot.ini':'CFGSLINGSHOT'
$EMBED:'assets/config/camera.ini':'CFGCAMERA'
$EMBED:'assets/config/economy.ini':'CFGECONOMY'
$EMBED:'assets/config/upgrades.ini':'CFGUPGRADES'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/explosions.txt':'EXPLOSIONS'

' player.bas's collaborators this test does not exercise
Sub DBG_Print (rtDbg As String) : End Sub
Sub TELEM_NoteFire (rtnfM As Integer) : End Sub
Sub TELEM_NoteDodge : End Sub
Sub TELEM_NoteArmour (rtnaN As Integer) : End Sub
Sub TELEM_PlayerDamaged : End Sub
Sub TELEM_BossDamage (tbdD As Integer, tbdL As Integer) : End Sub
Sub TELEM_PlayerDeath : End Sub
Sub TELEM_SessionEnd : End Sub
Sub TELEM_UpgradeBought (rtuItem As String, rtuLevel As Integer, rtuPrice As Long) : End Sub
Sub TELEM_CreditBonus (rtcC As Long, rtcR As Double, rtcP As Long) : End Sub
Sub TELEM_ShipBonus (rtsbS As Integer, rtsbR As Long, rtsbP As Long) : End Sub
Sub TELEM_RunFlag (rtrfR As String, rtrfL As Integer) : End Sub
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

Dim Shared rtPassed As Integer, rtFailed As Integer

Sub RT_Assert (rtaCond As Integer, rtaName As String)
    If rtaCond Then
        Print "PASS  " + rtaName
        rtPassed = rtPassed + 1
    Else
        Print "FAIL  " + rtaName
        rtFailed = rtFailed + 1
    End If
End Sub

Function RT_F$ (rtfV As Single)
    RT_F$ = LTrim$(Str$(Int(rtfV * 10000 + 0.5) / 10000))
End Function

' This frame's view: the follow camera's pose (as playing.bas sets cam), its view-projection, and
' the look's direction (yaw across, pitch up, radians) and the camera's offset from the ship.
Dim Shared rtVp As E3D_Matrix4, rtYaw As Single, rtPitch As Single, rtOffY As Single, rtOffZ As Single
Sub RT_View
    Dim rvX As Single, rvY As Single, rvZ As Single, rvTX As Single, rvTY As Single, rvTZ As Single
    Dim rvProj As E3D_Matrix4, rvView As E3D_Matrix4
    PLAYER_CamPose rvX, rvY, rvZ, rvTX, rvTY, rvTZ
    cam.POS.x = rvX : cam.POS.y = rvY : cam.POS.z = rvZ
    cam.target.x = rvTX : cam.target.y = rvTY : cam.target.z = rvTZ
    cam.up.x = 0 : cam.up.y = 1 : cam.up.z = 0
    cam.fov = GAME_FOV
    E3D_MatPerspective cam, scrW / scrH, rvProj
    E3D_MatLookAt cam, rvView
    E3D_MatMul rvProj, rvView, rtVp
    rtYaw = _Atan2(rvTZ - rvZ, rvTX - rvX)
    rtPitch = _Atan2(rvTY - rvY, rvTX - rvX)
    rtOffY = rvY - player.py : rtOffZ = rvZ - player.pz
End Sub

' A world point on screen through this frame's view (rtOk = 0 behind the camera).
Dim Shared rtSX As Single, rtSY As Single, rtOk As Integer
Sub RT_Screen (rsX As Single, rsY As Single, rsZ As Single)
    Dim rsW As Single
    rsW = rsX * rtVp.m(3, 0) + rsY * rtVp.m(3, 1) + rsZ * rtVp.m(3, 2) + rtVp.m(3, 3)
    rtOk = (rsW > 0.0001)
    If rtOk = 0 Then Exit Sub
    rtSX = ((rsX * rtVp.m(0, 0) + rsY * rtVp.m(0, 1) + rsZ * rtVp.m(0, 2) + rtVp.m(0, 3)) / rsW + 1) * scrW * 0.5
    rtSY = (1 - (rsX * rtVp.m(1, 0) + rsY * rtVp.m(1, 1) + rsZ * rtVp.m(1, 2) + rtVp.m(1, 3)) / rsW) * scrH * 0.5
End Sub

' Everything the view shows, on screen: the ship, then the stars, particles, explosion particles,
' bolts, rocks and power-ups (rtN of them; behind-the-camera ones as -9999).
Const RT_MAXP = 1200
Dim Shared rtPX(1 To RT_MAXP) As Single, rtPY(1 To RT_MAXP) As Single, rtN As Integer
Sub RT_Add (raX As Single, raY As Single, raZ As Single)
    RT_Screen raX, raY, raZ
    rtN = rtN + 1
    If rtOk Then rtPX(rtN) = rtSX : rtPY(rtN) = rtSY Else rtPX(rtN) = -9999 : rtPY(rtN) = -9999
End Sub

' The worst gap so far between a point on screen and the same point in the reference (a point
' within 20 px of the screen; one off it or behind the camera is not drawn).
Sub RT_Diff (rdX As Single, rdY As Single, rdBX As Single, rdBY As Single, rdWorst As Single)
    If rdBX < -20 Or rdBX > scrW + 20 Or rdBY < -20 Or rdBY > scrH + 20 Then Exit Sub
    If Abs(rdX - rdBX) > rdWorst Then rdWorst = Abs(rdX - rdBX)
    If Abs(rdY - rdBY) > rdWorst Then rdWorst = Abs(rdY - rdBY)
End Sub

Sub RT_Snap
    Dim rnI As Integer
    rtN = 0
    RT_Add player.px, player.py, player.pz
    For rnI = 1 To E3D_sfCount : RT_Add E3D_sfX(rnI), E3D_sfY(rnI), E3D_sfZ(rnI) : Next rnI
    For rnI = 1 To FX_MAX_PARTICLES
        If fxPartActive(rnI) Then RT_Add fxPartPX(rnI), fxPartPY(rnI), fxPartPZ(rnI)
    Next rnI
    For rnI = 0 To XP_POOL - 1
        If xpAlive(rnI) Then RT_Add xpX(rnI), xpY(rnI), xpZ(rnI) : RT_Add xpOX(rnI), xpOY(rnI), xpOZ(rnI)
    Next rnI
    For rnI = 1 To MAX_BULLETS
        If bullets(rnI).active Then RT_Add bullets(rnI).px, bullets(rnI).py, bullets(rnI).pz
    Next rnI
    For rnI = 1 To MAX_ASTEROIDS
        If asteroids(rnI).active Then RT_Add asteroids(rnI).px, asteroids(rnI).py, asteroids(rnI).pz
    Next rnI
    For rnI = 1 To MAX_POWERUPS
        If powerups(rnI).active Then RT_Add powerups(rnI).px, powerups(rnI).py, powerups(rnI).pz
    Next rnI
End Sub

' A fresh scene: the ship at (y, z) moving (vy, vz), the camera lagging dy, dz behind with
' look-ahead fy, fz; stars, a trail, an explosion, a bolt, a rock and a power-up around it.
Sub RT_Scene (rcY As Single, rcZ As Single, rcVY As Single, rcVZ As Single, rcDY As Single, rcDZ As Single, rcFY As Single, rcFZ As Single)
    Dim rcI As Integer
    RNG_Seed 12345
    gameState = GS_PLAYING : fuelStranded = 0 : rollTimer = 0 : shipMaxVel = PLAYER_MAX_VEL
    player.px = 0 : player.py = rcY : player.pz = rcZ
    playerVY = rcVY : playerVZ = rcVZ
    camF.lagY = rcY - rcDY : camF.lagZ = rcZ - rcDZ : camF.fwdY = rcFY : camF.fwdZ = rcFZ
    camF.turnY = rcFY * camTune(CAM_T_COMBAT).pitchMax : camF.turnZ = rcFZ * camTune(CAM_T_COMBAT).turnMax
    camF.orbitMode = 0 : camF.angleLocked = 0
    E3D_StarfieldInit camF.lagY + CAM_CHASE_Y, camF.lagZ
    E3D_StarfieldAddLayer -CAM_CHASE_X, camF.lagY + CAM_CHASE_Y, camF.lagZ, 60, 60, 30, 30, 0.02, 0.06, 1
    FX_Clear : XP_Clear
    For rcI = 1 To 6 : FX_SpawnTrail player.px - 1.1, player.py, player.pz, 2, 0.005, 24, 10, _RGB(80, 140, 255), -0.035, 0, 0 : Next rcI
    xpAlive(0) = -1 : xpX(0) = 20 : xpY(0) = rcY + 2 : xpZ(0) = rcZ - 3 : xpOX(0) = 19 : xpOY(0) = rcY + 1 : xpOZ(0) = rcZ - 2
    xnOn(0) = -1 : xnX(0) = 25 : xnY(0) = rcY : xnZ(0) = rcZ
    For rcI = 1 To MAX_BULLETS : bullets(rcI).active = 0 : Next rcI
    For rcI = 1 To MAX_EBULLETS : ebullets(rcI).active = 0 : Next rcI
    For rcI = 1 To MAX_ASTEROIDS : asteroids(rcI).active = 0 : Next rcI
    For rcI = 1 To MAX_POWERUPS : powerups(rcI).active = 0 : Next rcI
    bullets(1).active = -1 : bullets(1).px = 12 : bullets(1).py = rcY + 0.5 : bullets(1).pz = rcZ
    asteroids(1).active = -1 : asteroids(1).px = 40 : asteroids(1).py = rcY - 4 : asteroids(1).pz = rcZ + 6
    powerups(1).active = -1 : powerups(1).px = 30 : powerups(1).py = rcY + 3 : powerups(1).pz = rcZ + 2
    cam.POS.x = 0 : cam.POS.y = 0 : cam.POS.z = 0
End Sub

' One frame as playing.bas runs it: the ship flies, the particles move, the frame is rebased onto
' (rfY, rfZ) when rfRb (the hand-over, in the simulation as SLINGSHOT_Begin does it), then the
' camera follows, the view is taken, and the stars move with this frame's camera.
Sub RT_Frame (rfUp As Integer, rfDown As Integer, rfLeft As Integer, rfRight As Integer, rfRb As Integer, rfY As Single, rfZ As Single)
    PLAYER_Update rfUp, rfDown, rfLeft, rfRight
    FX_Update
    If rfRb Then REBASE_Ship player.px, rfY, rfZ, -1
    PLAYER_CamUpdate
    RT_View
    E3D_StarfieldUpdate cam.POS.x, cam.POS.y, cam.POS.z
End Sub

' --- one flight, frame by frame: nF frames of input (key k on frames k0..k1: 1 up, 2 down, 3 left,
' 4 right), rebased onto (rbY, rbZ) after frame nR when rb (else never). Records every frame's
' view: the look, the camera's offset from the ship, the ship on screen, and (rtSnapAll) all of it.
Const RT_MAXF = 800
Dim Shared rtYawF(0 To RT_MAXF) As Single, rtPitchF(0 To RT_MAXF) As Single, rtOYF(0 To RT_MAXF) As Single, rtOZF(0 To RT_MAXF) As Single
Dim Shared rtShipX(0 To RT_MAXF) As Single, rtShipY(0 To RT_MAXF) As Single
Dim Shared rtAllX(0 To RT_MAXF, 1 To 80) As Single, rtAllY(0 To RT_MAXF, 1 To 80) As Single, rtAllN(0 To RT_MAXF) As Integer
Sub RT_Fly (rlF As Integer, rlKey As Integer, rlK0 As Integer, rlK1 As Integer, rlRb As Integer, rlR As Integer, rlRbY As Single, rlRbZ As Single)
    Dim rlI As Integer, rlJ As Integer, rlOn As Integer
    rtYawF(0) = 0 : rtOZF(0) = 0 : rtOYF(0) = CAM_CHASE_Y
    rtPitchF(0) = _Atan2(-CAM_CHASE_Y, CAM_CHASE_X + camTune(CAM_T_COMBAT).leadX)
    For rlI = 1 To rlF
        rlOn = (rlI >= rlK0 And rlI <= rlK1)
        RT_Frame rlOn And rlKey = 1, rlOn And rlKey = 2, rlOn And rlKey = 3, rlOn And rlKey = 4, rlRb And rlI = rlR, rlRbY, rlRbZ
        rtYawF(rlI) = rtYaw : rtPitchF(rlI) = rtPitch : rtOYF(rlI) = rtOffY : rtOZF(rlI) = rtOffZ
        RT_Snap
        rtShipX(rlI) = rtPX(1) : rtShipY(rlI) = rtPY(1)
        rtAllN(rlI) = rtN
        If rtAllN(rlI) > 80 Then rtAllN(rlI) = 80
        For rlJ = 1 To rtAllN(rlI) : rtAllX(rlI, rlJ) = rtPX(rlJ) : rtAllY(rlI, rlJ) = rtPY(rlJ) : Next rlJ
    Next rlI
End Sub

' The view never swings over frames w0..w1: the look and the camera's offset from the ship each keep
' one side (no left-then-right; within eps of centre counts as either), the look turns at most the
' rig's turn_rate a frame and the offset moves a bounded step,
' and the ship stays inside the screen's middle 80%.
Dim Shared rtWhy As String
Function RT_NoSwing% (rnW0 As Integer, rnW1 As Integer)
    Dim rnI As Integer, rnK As Integer, rnV As Single, rnPrev As Single, rnSide As Integer, rnS As Integer, rnE As Single
    RT_NoSwing% = -1 : rtWhy = ""
    For rnK = 1 To 4
        rnSide = 0
        For rnI = rnW0 To rnW1
            Select Case rnK
                Case 1: rnV = rtYawF(rnI)
                Case 2: rnV = rtPitchF(rnI) - rtPitchF(0)
                Case 3: rnV = rtOYF(rnI) - rtOYF(0)
                Case Else: rnV = rtOZF(rnI)
            End Select
            If rnK <= 2 Then rnE = 0.0005 Else rnE = 0.005
            rnS = 0
            If rnV > rnE Then rnS = 1
            If rnV < -rnE Then rnS = -1
            If rnS <> 0 And rnSide <> 0 And rnS <> rnSide Then RT_NoSwing% = 0 : rtWhy = rtWhy + " crosses(" + LTrim$(Str$(rnK)) + "@" + LTrim$(Str$(rnI)) + ")"
            If rnS <> 0 Then rnSide = rnS
            If rnI > rnW0 Then
                If rnK <= 2 And Abs(rnV - rnPrev) > camTune(CAM_T_COMBAT).turnRate + 0.0005 Then RT_NoSwing% = 0 : rtWhy = rtWhy + " turn(" + LTrim$(Str$(rnK)) + "@" + LTrim$(Str$(rnI)) + "=" + RT_F$(rnV - rnPrev) + ")"
                If rnK > 2 And Abs(rnV - rnPrev) > 0.13 Then RT_NoSwing% = 0 : rtWhy = rtWhy + " step(" + LTrim$(Str$(rnK)) + "@" + LTrim$(Str$(rnI)) + ")"
            End If
            rnPrev = rnV
        Next rnI
    Next rnK
    For rnI = rnW0 To rnW1
        If rtShipX(rnI) < scrW * 0.1 Or rtShipX(rnI) > scrW * 0.9 Or rtShipY(rnI) < scrH * 0.1 Or rtShipY(rnI) > scrH * 0.9 Then
            RT_NoSwing% = 0 : rtWhy = rtWhy + " ship off(" + LTrim$(Str$(rnI)) + ")" : Exit For
        End If
        If rnI > rnW0 Then
            If Abs(rtShipX(rnI) - rtShipX(rnI - 1)) > 3 Or Abs(rtShipY(rnI) - rtShipY(rnI - 1)) > 3 Then RT_NoSwing% = 0 : rtWhy = rtWhy + " ship jump(" + LTrim$(Str$(rnI)) + ")" : Exit For
        End If
    Next rnI
End Function

Print "=== rebase_test ==="
scrW = 320 : scrH = 240
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
Dim Shared rtOk0 As Integer
rtOk0 = SLG_Load%
RT_Assert rtOk0, "slingshot.ini loads"
RT_Assert CAM_Load%(_EMBEDDED$("CFGCAMERA")), "camera.ini loads " + camLoadErr

Print ""
Print "--- the primitive: the frame moves, nothing on screen does ---"
Dim Shared rtBX(1 To RT_MAXP) As Single, rtBY(1 To RT_MAXP) As Single, rtBN As Integer
Dim Shared rtCase As Integer, rtI As Integer, rtWorst As Single, rtOffOk As Integer, rtVelOk As Integer, rtMoved As Integer
Dim Shared rtY0 As Single, rtZ0 As Single, rtVY0 As Single, rtVZ0 As Single, rtO1 As Single, rtO2 As Single, rtLY As Single, rtLZ As Single
rtWorst = 0 : rtOffOk = -1 : rtVelOk = -1 : rtMoved = -1
For rtCase = 0 To 11
    rtY0 = (rtCase Mod 4 - 1.5) * 5 : rtZ0 = (rtCase \ 4 - 1) * 7
    rtVY0 = (rtCase Mod 3 - 1) * 0.1 : rtVZ0 = ((rtCase + 1) Mod 3 - 1) * 0.12
    RT_Scene rtY0, rtZ0, rtVY0, rtVZ0, (rtCase Mod 5 - 2) * 0.8, (rtCase Mod 3 - 1) * 1.1, (rtCase Mod 4 - 1.5) * 0.4, (rtCase Mod 2 - 0.5) * 0.9
    RT_View : RT_Snap
    rtBN = rtN
    For rtI = 1 To rtN : rtBX(rtI) = rtPX(rtI) : rtBY(rtI) = rtPY(rtI) : Next rtI
    rtO1 = rtOffY : rtO2 = rtOffZ : rtLY = camF.fwdY : rtLZ = camF.fwdZ
    REBASE_Ship player.px, (rtCase Mod 3) * -4 + 2, (rtCase Mod 2) * 9 - 3, rtCase Mod 2
    If Abs(player.py - ((rtCase Mod 3) * -4 + 2)) > 0.0001 Or Abs(player.pz - ((rtCase Mod 2) * 9 - 3)) > 0.0001 Then rtMoved = 0
    RT_View : RT_Snap
    If rtN <> rtBN Then rtWorst = 9999
    For rtI = 1 To rtN
        RT_Diff rtPX(rtI), rtPY(rtI), rtBX(rtI), rtBY(rtI), rtWorst
    Next rtI
    If Abs(rtOffY - rtO1) > 0.0005 Or Abs(rtOffZ - rtO2) > 0.0005 Or camF.fwdY <> rtLY Or camF.fwdZ <> rtLZ Then rtOffOk = 0
    If rtCase Mod 2 Then
        If playerVY <> rtVY0 Or playerVZ <> rtVZ0 Then rtVelOk = 0
    Else
        If playerVY <> 0 Or playerVZ <> 0 Then rtVelOk = 0
    End If
Next rtCase
RT_Assert rtMoved, "the ship is where it was put"
RT_Assert rtWorst < 0.1, "everything on screen (the ship, stars, trail, explosions, a bolt, a rock, a power-up) stays put, 12 cases (worst " + RT_F$(rtWorst) + " px)"
RT_Assert rtOffOk, "  the camera's offset from the ship and its look-ahead are unchanged"
RT_Assert rtVelOk, "  the velocity is kept, or stopped when asked"

Print ""
Print "--- the hand-overs, from the ship off centre left, right, up and down, and at the centre ---"
Dim Shared rtOffs(0 To 8, 1 To 2) As Single, rtKeyOf(0 To 8) As Integer, rtSide As Integer
Dim Shared rtA As Integer, rtSame As Integer, rtSw As Integer, rtWorstD As Single, rtJ As Integer, rtF As Integer, rtWhyAll As String, rtExitF As Integer
' (y, z) offsets: centre, left 3 and 8, right 3 and 8, up 2 and 6, down 2 and 6; the key that flew there
rtOffs(0, 1) = 0: rtOffs(0, 2) = 0: rtKeyOf(0) = 0
rtOffs(1, 1) = 0: rtOffs(1, 2) = -3: rtKeyOf(1) = 3
rtOffs(2, 1) = 0: rtOffs(2, 2) = -8: rtKeyOf(2) = 3
rtOffs(3, 1) = 0: rtOffs(3, 2) = 3: rtKeyOf(3) = 4
rtOffs(4, 1) = 0: rtOffs(4, 2) = 8: rtKeyOf(4) = 4
rtOffs(5, 1) = 2: rtOffs(5, 2) = 0: rtKeyOf(5) = 1
rtOffs(6, 1) = 6: rtOffs(6, 2) = 0: rtKeyOf(6) = 1
rtOffs(7, 1) = -2: rtOffs(7, 2) = 0: rtKeyOf(7) = 2
rtOffs(8, 1) = -6: rtOffs(8, 2) = 0: rtKeyOf(8) = 2
RT_Assert SLG_PocketY!(0) = 0 And SLG_PocketZ!(0) = 0, "the pocket starts on the lane's centre"
RT_Assert SLG_EnterK!(0) = 0, "the slingshot camera's bank eases in with its gates (none on the hand-over frame)"

' into the slingshot: the beat (slg_lead_frames) ends with the pilot having flown off centre and let
' go 0..60 frames before the hand-over, or still holding the key through it; then 120 stage frames
Dim Shared rtRel As Integer, rtRels(0 To 3) As Integer, rtKey1 As Integer
Dim Shared rtCtlX(0 To RT_MAXF, 1 To 80) As Single, rtCtlY(0 To RT_MAXF, 1 To 80) As Single
rtRels(0) = 0 : rtRels(1) = 20 : rtRels(2) = 60 : rtRels(3) = -1
rtSame = -1 : rtSw = -1 : rtWorstD = 0 : rtWhyAll = ""
For rtA = 0 To 8
    For rtRel = 0 To 3
        If rtRels(rtRel) >= 0 Then rtKey1 = slgLeadFrames - rtRels(rtRel) Else rtKey1 = slgLeadFrames + 120
        ' the control: the same flight, never rebased
        RT_Scene rtOffs(rtA, 1) * 0.3, rtOffs(rtA, 2) * 0.3, 0, 0, 0, 0, 0, 0
        RT_Fly slgLeadFrames + 120, rtKeyOf(rtA), 1, rtKey1, 0, 0, 0, 0
        For rtF = 1 To slgLeadFrames + 120
            For rtJ = 1 To rtAllN(rtF) : rtCtlX(rtF, rtJ) = rtAllX(rtF, rtJ) : rtCtlY(rtF, rtJ) = rtAllY(rtF, rtJ) : Next rtJ
        Next rtF
        ' the hand-over: the stage's frame rebased onto the pocket's start
        RT_Scene rtOffs(rtA, 1) * 0.3, rtOffs(rtA, 2) * 0.3, 0, 0, 0, 0, 0, 0
        RT_Fly slgLeadFrames + 120, rtKeyOf(rtA), 1, rtKey1, -1, slgLeadFrames, SLG_PocketY!(0), SLG_PocketZ!(0)
        For rtF = 1 To slgLeadFrames + 120
            For rtJ = 1 To rtAllN(rtF)
                RT_Diff rtAllX(rtF, rtJ), rtAllY(rtF, rtJ), rtCtlX(rtF, rtJ), rtCtlY(rtF, rtJ), rtWorstD
            Next rtJ
        Next rtF
        ' from the pilot's release (or the hand-over's 30 frames before, still holding) to 120 frames in
        If rtRels(rtRel) >= 0 Then
            If RT_NoSwing%(slgLeadFrames - rtRels(rtRel) + 1, slgLeadFrames + 120) = 0 Then rtSw = 0 : rtWhyAll = rtWhyAll + " [in " + LTrim$(Str$(rtA)) + "/" + LTrim$(Str$(rtRels(rtRel))) + rtWhy + "]"
        Else
            If RT_NoSwing%(slgLeadFrames - 30, slgLeadFrames + 120) = 0 Then rtSw = 0 : rtWhyAll = rtWhyAll + " [in " + LTrim$(Str$(rtA)) + "/held" + rtWhy + "]"
        End If
    Next rtRel
Next rtA
RT_Assert rtWorstD < 0.1, "into the slingshot: every frame is the same as the flight never rebased, 36 flights (worst " + RT_F$(rtWorstD) + " px)"
RT_Assert rtSw, "  and the view never swings across the hand-over: no left-then-right, bounded turn and step a frame, the ship well on screen" + rtWhyAll

' out of the slingshot: the ship flying off centre (the key held 90 frames), then slg_exit_frames
' with no input, rebased onto combat's centre, then 120 combat frames
rtSw = -1 : rtWorstD = 0 : rtWhyAll = ""
rtExitF = slgExitFrames
For rtA = 0 To 8
    RT_Scene rtOffs(rtA, 1), rtOffs(rtA, 2), 0, 0, 0, 0, 0, 0
    RT_Fly 90 + rtExitF + 120, rtKeyOf(rtA), 1, 90, 0, 0, 0, 0
    For rtF = 1 To 90 + rtExitF + 120
        For rtJ = 1 To rtAllN(rtF) : rtCtlX(rtF, rtJ) = rtAllX(rtF, rtJ) : rtCtlY(rtF, rtJ) = rtAllY(rtF, rtJ) : Next rtJ
    Next rtF
    RT_Scene rtOffs(rtA, 1), rtOffs(rtA, 2), 0, 0, 0, 0, 0, 0
    RT_Fly 90 + rtExitF + 120, rtKeyOf(rtA), 1, 90, -1, 90 + rtExitF, 0, 0
    For rtF = 1 To 90 + rtExitF + 120
        For rtJ = 1 To rtAllN(rtF)
            RT_Diff rtAllX(rtF, rtJ), rtAllY(rtF, rtJ), rtCtlX(rtF, rtJ), rtCtlY(rtF, rtJ), rtWorstD
        Next rtJ
    Next rtF
    If Abs(player.py) > 1.5 Or Abs(player.pz) > 1.5 Then rtSw = 0 : rtWhyAll = rtWhyAll + " [out " + LTrim$(Str$(rtA)) + " not near the centre]"
    If RT_NoSwing%(91, 90 + rtExitF + 120) = 0 Then rtSw = 0 : rtWhyAll = rtWhyAll + " [out " + LTrim$(Str$(rtA)) + rtWhy + "]"
Next rtA
RT_Assert rtWorstD < 0.1, "out of the slingshot: every frame is the same as the flight never rebased, 9 flights (worst " + RT_F$(rtWorstD) + " px)"
RT_Assert rtSw, "  and the view never swings over the exit and the hand-over, and combat flies about its centre" + rtWhyAll

Print ""
Print "Results:" + Str$(rtPassed) + " passed," + Str$(rtFailed) + " failed"
If rtFailed > 0 Then System 1
System 0
