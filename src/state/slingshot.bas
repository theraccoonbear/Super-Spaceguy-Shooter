' slingshot.bas (state) -- plays the moon slingshot stage (#356, prototype) inside GS_PLAYING
'
' levelType = LEVEL_SLINGSHOT. The rules live in src/gameplay/slingshot.bas (SLG_), the tuning in
' assets/config/slingshot.ini, the moon's surface in src/2d/planetgen.bas (PGN_). Called from
' src/state/playing.bas (update, fuel, camera, drawing) and src/gameplay/wave.bas (debris);
' everything is frame-stepped, debris uses RNG_GAME only, the effects fixed hashes (PGN_Hash!).
'   SLINGSHOT_Update     after PLAYER_Update: progress, gravity, the gauge, the outcome, transitions,
'                        the trajectory ahead (slgsPathX/Lat/Phi) and the debris bent along it
'   SLINGSHOT_Fuel       in place of the open-flight fuel burn
'   SLINGSHOT_Spawn      from WAVE_Spawn: sparse debris placed around the pocket
'   SLINGSHOT_Camera     in place of the look-at: offsets, roll, FOV (cam.up and projMat stay untouched)
'   SLINGSHOT_DrawBack   after the starfield, before the 3D scene: star sweep/streaks, the stars
'                        pulled into the wormhole, the moon, the wormhole's edge pull, the gates
'                        ahead and the ship-plane brackets (so the ship and debris draw over them)
'   SLINGSHOT_DrawPocket after the scene: the steer arrow, clear of the ship
'   SLINGSHOT_DrawHud    after the HUD: the gauge, phase, warnings, the wormhole and dive overlays
' Local variable prefix: ss*

Const SLGS_FLY = 0
Const SLGS_WARP = 1
Const SLGS_DIVE = 2
Const SLGS_PATH_STEP = 2
Const SLGS_PATH_MAX = 400
Const SLGS_MOON_TURN = 1.9

Dim Shared slgsFrame As Long, slgsTotal As Long, slgsP As Single
Dim Shared slgsPhase As Integer, slgsT As Integer, slgsLoops As Integer, slgsShips As Integer
Dim Shared slgsScroll As Single, slgsDebrisT As Single, slgsInside As Integer
Dim Shared slgsRoll As Single, slgsWarnI As Single
' the trajectory ahead, every SLGS_PATH_STEP units (SLINGSHOT_Path), and each debris rock's rail Y/Z
Dim Shared slgsPathN As Integer, slgsPathX(0 To SLGS_PATH_MAX) As Single, slgsPathLat(0 To SLGS_PATH_MAX) As Single, slgsPathPhi(0 To SLGS_PATH_MAX) As Single
Dim Shared slgsAstY(1 To MAX_ASTEROIDS) As Single, slgsAstZ(1 To MAX_ASTEROIDS) As Single
' the moon this frame (screen), and its fade-in once its surface (built a slice a frame) is ready
Dim Shared slgsMoonX As Single, slgsMoonY As Single, slgsMoonR As Single, slgsMoonDX As Single, slgsMoonDY As Single
Dim Shared slgsMoonFade As Single
' the wormhole's per-pixel swirl: phase (0..1023 of a turn) and weight for each screen pixel
ReDim Shared slgsWPh(0) As Integer, slgsWW(0) As Integer
Dim Shared slgsSin(0 To 1023) As Single, slgsWarpReady As Integer

' The stage's first frame after SEQ_Advance (slgStartReq) and every restart.
Sub SLINGSHOT_Begin
    slgsLoops = 0
    slgsShips = shipLives
    SLINGSHOT_Restart
    slgsPhase = SLGS_FLY
    If pgnStage = 0 Then PGN_Begin slgMoonSeed, slgMoonCraters, SLGS_MOON_TURN
    If slgsWarpReady = 0 Then SLINGSHOT_WarpTables
End Sub

' Back to the stage start: progress 0, the ship on the pocket's first centre, a full gauge, no debris.
Sub SLINGSHOT_Restart
    Dim ssrI As Integer
    slgsTotal = CLng(SLG_Secs!(settingNerf) * 60)
    slgsFrame = 0 : slgsP = 0 : slgsScroll = 0
    slgsDebrisT = 90
    player.py = SLG_PocketY!(0) : player.pz = SLG_PocketZ!(0)
    playerVY = 0 : playerVZ = 0
    camF.lagY = player.py : camF.lagZ = player.pz : camF.fwdY = 0 : camF.fwdZ = 0
    SLG_GaugeReset
    slgsInside = -1 : slgsWarnI = 0
    For ssrI = 1 To MAX_ASTEROIDS : asteroids(ssrI).active = 0 : Next ssrI
    For ssrI = 1 To MAX_BULLETS : bullets(ssrI).active = 0 : Next ssrI
    SLINGSHOT_Path
End Sub

' The trajectory ahead of the ship at this frame's progress, out to the farthest gate.
Sub SLINGSHOT_Path
    Dim sspK As Integer, sspX As Single, sspL As Single, sspF As Single
    slgsPathN = Int((slgRingCount * slgRingGap + 4) / SLGS_PATH_STEP) + 1
    If slgsPathN > SLGS_PATH_MAX Then slgsPathN = SLGS_PATH_MAX
    sspX = 0 : sspL = 0 : sspF = 0
    slgsPathX(0) = 0 : slgsPathLat(0) = 0 : slgsPathPhi(0) = 0
    For sspK = 1 To slgsPathN
        SLG_PathStep slgsP, (sspK - 1) * SLGS_PATH_STEP, SLGS_PATH_STEP, sspX, sspL, sspF
        slgsPathX(sspK) = sspX : slgsPathLat(sspK) = sspL : slgsPathPhi(sspK) = sspF
    Next sspK
End Sub

' A point of the bent trajectory: (across, along) the pocket-plane offset from the rail (across and
' along the moon direction) at distance d ahead, to world (x, y, z); phi is the path's turn there.
Sub SLINGSHOT_PathPoint (sspD As Single, sspAcross As Single, sspAlong As Single, sspWX As Single, sspWY As Single, sspWZ As Single, sspPhi As Single)
    Dim sspI As Integer, sspF As Single, sspX As Single, sspL As Single
    sspF = sspD / SLGS_PATH_STEP
    If sspF < 0 Then sspF = 0
    If sspF > slgsPathN - 0.001 Then sspF = slgsPathN - 0.001
    sspI = Int(sspF) : sspF = sspF - sspI
    sspX = slgsPathX(sspI) + (slgsPathX(sspI + 1) - slgsPathX(sspI)) * sspF
    sspL = slgsPathLat(sspI) + (slgsPathLat(sspI + 1) - slgsPathLat(sspI)) * sspF
    sspPhi = slgsPathPhi(sspI) + (slgsPathPhi(sspI + 1) - slgsPathPhi(sspI)) * sspF
    If sspD < 0 Then sspX = sspD
    sspWX = player.px + sspX - sspAlong * Sin(sspPhi)
    sspL = sspL + sspAlong * Cos(sspPhi)
    sspWY = sspAcross * slgMoonZ + sspL * slgMoonY
    sspWZ = -sspAcross * slgMoonY + sspL * slgMoonZ
End Sub

' A debris rock, kept on its rail Y/Z, drawn where the bent trajectory puts it (no bend at the ship,
' so what it hits is unchanged).
Sub SLINGSHOT_BendRock (ssbI As Integer)
    Dim ssbX As Single, ssbY As Single, ssbZ As Single, ssbF As Single
    SLINGSHOT_PathPoint asteroids(ssbI).px - player.px, slgsAstY(ssbI) * slgMoonZ - slgsAstZ(ssbI) * slgMoonY, slgsAstY(ssbI) * slgMoonY + slgsAstZ(ssbI) * slgMoonZ, ssbX, ssbY, ssbZ, ssbF
    If asteroids(ssbI).px - player.px > 0 Then
        asteroids(ssbI).py = ssbY : asteroids(ssbI).pz = ssbZ
    Else
        asteroids(ssbI).py = slgsAstY(ssbI) : asteroids(ssbI).pz = slgsAstZ(ssbI)
    End If
End Sub

Sub SLINGSHOT_Update
    Dim ssuG As Single, ssuO As Integer, ssuI As Integer, ssuK As Single, ssuSw As Single, ssuW As Single

    If slgStartReq Then slgStartReq = 0 : SLINGSHOT_Begin
    ' the moon's surface, a slice a frame until it is ready; then the moon fades in over half a second
    If pgnStage > 0 And pgnReady = 0 Then ssuO = PGN_Step%
    If pgnReady And slgsMoonFade < 1 Then slgsMoonFade = slgsMoonFade + 1 / 30
    If slgsMoonFade > 1 Then slgsMoonFade = 1
    ' a ship was lost here (the moon, or debris): this level type restarts the stage
    If shipLives <> slgsShips Then
        slgsShips = shipLives
        SLINGSHOT_Restart
        slgsPhase = SLGS_FLY
        Exit Sub
    End If

    ' stars sweep away from the moon as the path curves toward it, and rush past at the slingshot
    ssuSw = slgStarSweep * SLG_Round!(slgsP)
    ssuK = SLG_Sling!(slgsP)
    For ssuI = 1 To E3D_sfCount
        E3D_sfY(ssuI) = E3D_sfY(ssuI) - slgMoonY * ssuSw
        E3D_sfZ(ssuI) = E3D_sfZ(ssuI) - slgMoonZ * ssuSw
        If E3D_sfY(ssuI) - E3D_sfLastCamY > E3D_sfRY(ssuI) * 0.5 Then E3D_sfY(ssuI) = E3D_sfY(ssuI) - E3D_sfRY(ssuI)
        If E3D_sfY(ssuI) - E3D_sfLastCamY < -E3D_sfRY(ssuI) * 0.5 Then E3D_sfY(ssuI) = E3D_sfY(ssuI) + E3D_sfRY(ssuI)
        If E3D_sfZ(ssuI) - E3D_sfLastCamZ > E3D_sfRZ(ssuI) * 0.5 Then E3D_sfZ(ssuI) = E3D_sfZ(ssuI) - E3D_sfRZ(ssuI)
        If E3D_sfZ(ssuI) - E3D_sfLastCamZ < -E3D_sfRZ(ssuI) * 0.5 Then E3D_sfZ(ssuI) = E3D_sfZ(ssuI) + E3D_sfRZ(ssuI)
        E3D_sfX(ssuI) = E3D_sfX(ssuI) + E3D_sfVX(ssuI) * 5 * ssuK
    Next ssuI

    Select Case slgsPhase
        Case SLGS_FLY
            slgsFrame = slgsFrame + 1
            slgsP = slgsFrame / slgsTotal
            If slgsP > 1 Then slgsP = 1
            slgsScroll = slgsScroll + SLG_Speed!(settingNerf)
            ssuG = SLG_Gravity!(slgsP)
            player.py = player.py + ssuG * slgMoonY
            player.pz = player.pz + ssuG * slgMoonZ
            slgsInside = SLG_Inside%(player.py, player.pz, slgsP)
            SLG_GaugeStep slgsInside, SLG_OutDist!(player.py, player.pz, slgsP), settingNerf
            ' the wormhole's pull at the screen edge: strong while drifting out to it
            ssuW = 0
            If slgsInside = 0 And SLG_Side!(player.py, player.pz, slgsP) < 0 Then ssuW = 1
            slgsWarnI = slgsWarnI + (ssuW - slgsWarnI) * 0.06
            ssuO = SLG_Outcome%(slgsP, player.py, player.pz, settingNerf)
            Select Case ssuO
                Case SLG_DIVE
                    slgsPhase = SLGS_DIVE : slgsT = 0
                    SND_Whoosh 3.0
                Case SLG_WORMHOLE
                    slgsPhase = SLGS_WARP : slgsT = 0
                    SND_Whoosh 2.0
                Case SLG_SUCCESS
                    SLINGSHOT_Success
                    Exit Sub
            End Select
        Case SLGS_WARP
            ' the wormhole takes the ship: pulled outward and spun; the stage restarts at the midpoint
            slgsT = slgsT + 1
            If slgsT < slgWarpFrames \ 2 Then
                player.py = player.py - slgMoonY * 0.12
                player.pz = player.pz - slgMoonZ * 0.12
            End If
            player.rx = player.rx + 18
            If slgsT = slgWarpFrames \ 2 Then
                slgsLoops = slgsLoops + 1
                SLINGSHOT_Restart
                fxFlashTimer = 6
            End If
            If slgsT >= slgWarpFrames Then slgsPhase = SLGS_FLY
        Case SLGS_DIVE
            ' an uncontrolled dive: the ship falls toward the moon, then it is lost
            slgsT = slgsT + 1
            player.py = player.py + slgMoonY * 0.06 * (1 + slgsT * 0.1)
            player.pz = player.pz + slgMoonZ * 0.06 * (1 + slgsT * 0.1)
            player.rz = player.rz - 6
            fxShakeTimer = 2 + slgsT \ 10
            If slgsT >= slgDiveFrames Then
                telemDeathCause = "moon"
                rollTimer = 0
                PLAYER_TakeDamage lives, SHAKE_COLLISION, FLASH_COLLISION
                If deathTimer = 0 And gameOver = 0 Then
                    ' --god: no ship is lost, the stage still restarts
                    SLINGSHOT_Restart
                    fxFlashTimer = 10
                End If
                slgsPhase = SLGS_FLY
            End If
    End Select

    SLINGSHOT_Path
    For ssuI = 1 To MAX_ASTEROIDS
        If asteroids(ssuI).active Then SLINGSHOT_BendRock ssuI
    Next ssuI
End Sub

' Held the pocket through the rounding: on into the rest of the level.
Sub SLINGSHOT_Success
    Dim sssI As Integer
    For sssI = 1 To MAX_ASTEROIDS : asteroids(sssI).active = 0 : Next sssI
    score = score + 1000
    scorePopVal = 1000 : scorePopTimer = 45 : scorePopY = scrH * 0.4
    slgsPhase = SLGS_FLY
    SEQ_Advance
End Sub

' The well's fuel model (slingshot.ini): coasting is cheap, steering costs. The wormhole and the
' dive burn nothing.
Sub SLINGSHOT_Fuel
    Dim ssfB As Single
    If slgsPhase <> SLGS_FLY Then Exit Sub
    ssfB = SLG_FuelBurn!(isManeuver) * dlvFFuelBurn
    fuelLevel = fuelLevel - ssfB
    telemLegFuel = telemLegFuel + ssfB : telemLegFrames = telemLegFrames + 1
End Sub

' Debris placed around where the pocket will be when it reaches the ship.
Sub SLINGSHOT_Spawn
    Dim sspI As Integer, sspPa As Single, sspA As Single, sspRr As Single, sspN As Integer, sspK As Integer
    If slgsPhase <> SLGS_FLY Or gameState <> GS_PLAYING Then Exit Sub
    slgsDebrisT = slgsDebrisT - 1
    If slgsDebrisT > 0 Then Exit Sub
    slgsDebrisT = slgDebrisSecs * 60 * (0.7 + RNG!(RNG_GAME) * 0.6)
    sspPa = slgsP + slgDebrisX / SLG_WorldLen!
    If sspPa >= 0.97 Then Exit Sub
    sspN = 1
    If RNG!(RNG_GAME) < 0.3 Then sspN = 2
    For sspK = 1 To sspN
        sspA = RNG!(RNG_GAME) * _PI(2)
        sspRr = SLG_PocketR!(sspPa) * (slgDebrisRMin + RNG!(RNG_GAME) * (slgDebrisRMax - slgDebrisRMin))
        For sspI = 1 To MAX_ASTEROIDS
            If asteroids(sspI).active = 0 Then
                asteroids(sspI).active = -1
                asteroids(sspI).px = player.px + slgDebrisX + (sspK - 1) * 6
                slgsAstY(sspI) = SLG_PocketY!(sspPa) + Sin(sspA) * sspRr
                slgsAstZ(sspI) = SLG_PocketZ!(sspPa) + Cos(sspA) * sspRr
                SLINGSHOT_BendRock sspI
                asteroids(sspI).vx = -SLG_Speed!(settingNerf)
                asteroids(sspI).vy = 0 : asteroids(sspI).vz = 0
                asteroids(sspI).drx = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(sspI).dry = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(sspI).drz = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(sspI).meshIdx = astShapeMesh(AST_ShapeFor%(asteroids(sspI).dry))
                asteroids(sspI).scl = 0.6 + RNG!(RNG_GAME) * 1.0
                asteroids(sspI).life = 0
                asteroids(sspI).strafeCool = 3 + Int(RNG!(RNG_GAME) * 2)
                Exit For
            End If
        Next sspI
    Next sspK
End Sub

' The chase camera, bent around the moon: lifted out of the orbit plane (the plane of the bend, the
' rail and the moon direction), so the trajectory ahead is seen from above it and curves on screen
' instead of running straight from the vanishing point; pushed out of the turn, looking along the
' tangent (a touch into the turn), rolled until the moon lies to the side (plus slg_cam_roll, and
' banked with sideways speed), the FOV widened at the slingshot. A copy of cam takes the roll and
' FOV, so cam.up and projMat are never changed.
Sub SLINGSHOT_Camera
    Dim sscC As E3D_Camera, sscProj As E3D_Matrix4
    Dim sscR As Single, sscS As Single, sscRoll As Single, sscLift As Single
    sscR = SLG_Round!(slgsP)
    If slgsPhase = SLGS_DIVE Then sscR = sscR + (1 - sscR) * slgsT / slgDiveFrames
    sscS = SLG_Sling!(slgsP)
    sscLift = slgCamLift * SLG_Smooth!(0, slgRoundA, slgsP) * (1 - 0.6 * SLG_Smooth!(slgRoundB, 1, slgsP))
    If slgsPhase = SLGS_DIVE Then sscLift = sscLift + (slgCamLift - sscLift) * slgsT / slgDiveFrames
    ' across the orbit plane: (mZ, -mY)
    cam.POS.y = cam.POS.y - slgMoonY * slgCamSwing * sscR + slgMoonZ * sscLift
    cam.POS.z = cam.POS.z - slgMoonZ * slgCamSwing * sscR - slgMoonY * sscLift
    cam.target.y = cam.target.y + slgMoonY * slgCamLook * sscR
    cam.target.z = cam.target.z + slgMoonZ * slgCamLook * sscR
    sscRoll = sscR * (_Atan2(-slgMoonY, slgMoonZ) + slgCamRoll * _PI / 180) - slgCamBank * playerVZ / shipMaxVel * _PI / 180
    If slgsPhase = SLGS_WARP Then sscRoll = sscRoll + slgsT * slgsT * 0.0012
    slgsRoll = sscRoll
    sscC = cam
    sscC.up.x = 0 : sscC.up.y = Cos(sscRoll) : sscC.up.z = Sin(sscRoll)
    sscC.fov = GAME_FOV + slgFovKick * sscS
    E3D_MatLookAt sscC, viewMat
    E3D_MatPerspective sscC, scrW / scrH, sscProj
    E3D_MatMul sscProj, viewMat, vpMat
End Sub

' The moon this frame: off to the moon side of the view's vanishing point (the screen direction the
' trajectory bends, so it follows the camera's roll), its limb slgsMoonLimb pixels from that point;
' a horizon through the rounding, swallowing the view in a dive. Sets slgsMoonX/Y/R and DX/DY.
Sub SLINGSHOT_MoonAt
    Dim ssmAX As Single, ssmAY As Single, ssmBX As Single, ssmBY As Single, ssmOk As Integer, ssmOk2 As Integer
    Dim ssmL As Single, ssmR As Single, ssmT As Single, ssmA As Single, ssmC As Single, ssmS As Single, ssmDX As Single
    Dim ssmPY As Single, ssmPZ As Single
    ssmPY = SLG_PocketY!(slgsP) : ssmPZ = SLG_PocketZ!(slgsP)
    COMBAT_Project player.px + 400, ssmPY, ssmPZ, ssmAX, ssmAY, ssmOk
    COMBAT_Project player.px + 400, ssmPY + slgMoonY * 40, ssmPZ + slgMoonZ * 40, ssmBX, ssmBY, ssmOk2
    If ssmOk And ssmOk2 And (Abs(ssmBX - ssmAX) + Abs(ssmBY - ssmAY)) > 0.01 Then
        ssmL = Sqr((ssmBX - ssmAX) ^ 2 + (ssmBY - ssmAY) ^ 2)
        slgsMoonDX = (ssmBX - ssmAX) / ssmL : slgsMoonDY = (ssmBY - ssmAY) / ssmL
    Else
        ssmAX = scrW / 2 : ssmAY = scrH / 2
        slgsMoonDX = slgMoonZ : slgsMoonDY = -slgMoonY
    End If
    ' the sweep across the rounding
    ssmA = slgMoonSweep * (SLG_Smooth!(slgRoundA, slgRoundB, slgsP) - 0.5)
    ssmC = Cos(ssmA) : ssmS = Sin(ssmA)
    ssmDX = slgsMoonDX * ssmC - slgsMoonDY * ssmS
    slgsMoonDY = slgsMoonDX * ssmS + slgsMoonDY * ssmC : slgsMoonDX = ssmDX
    ssmR = SLG_MoonR!(slgsP)
    ssmL = SLG_MoonLimb!(slgsP)
    If slgsPhase = SLGS_DIVE Then
        ssmT = slgsT / slgDiveFrames
        ssmR = ssmR * (1 + 1.5 * ssmT)
        ssmL = ssmL - (ssmL + 150) * ssmT
    End If
    slgsMoonR = ssmR
    slgsMoonX = ssmAX + slgsMoonDX * (ssmL + ssmR)
    slgsMoonY = ssmAY + slgsMoonDY * (ssmL + ssmR)
End Sub

' The moon, drawn per pixel at the radius it is shown at (src/2d/planetgen.bas), only the part on
' screen, fading in once its surface is ready.
Sub SLINGSHOT_DrawMoon
    If slgsMoonFade <= 0 Or slgsMoonR < 1 Then Exit Sub
    PGN_Render backBuffer, slgsMoonX, slgsMoonY, slgsMoonR, 0.9, 0.95, 1.0, slgsMoonFade, -1
End Sub

' The wormhole's swirl, once: each pixel's spiral phase (arms around, twist out) and weight
' (densest in the middle).
Sub SLINGSHOT_WarpTables
    Dim sswX As Long, sswY As Long, sswDX As Single, sswDY As Single, sswR As Single, sswPh As Single, sswI As Long
    ReDim slgsWPh(0 To scrW * scrH - 1) As Integer, slgsWW(0 To scrW * scrH - 1) As Integer
    For sswI = 0 To 1023 : slgsSin(sswI) = Sin(sswI * _PI(2) / 1024) : Next sswI
    For sswY = 0 To scrH - 1
        For sswX = 0 To scrW - 1
            sswDX = sswX + 0.5 - scrW / 2 : sswDY = sswY + 0.5 - scrH / 2
            sswR = Sqr(sswDX * sswDX + sswDY * sswDY) + 1
            sswPh = (slgWarpArms * _Atan2(sswDY, sswDX) + slgWarpTwist * 2 * Log(sswR)) / _PI(2) * 1024
            sswI = sswY * scrW + sswX
            slgsWPh(sswI) = Int(sswPh) And 1023
            slgsWW(sswI) = Int(255 * (0.3 + 0.7 / (1 + (sswR / 80) ^ 2)))
        Next sswX
    Next sswY
    slgsWarpReady = -1
End Sub

' How strongly the wormhole has the ship: up over the first half, held through the flash, gone by the end.
Function SLINGSHOT_WarpI!
    Dim sswU As Single
    sswU = slgsT / slgWarpFrames
    SLINGSHOT_WarpI! = SLG_Smooth!(0, 0.42, sswU) * (1 - SLG_Smooth!(0.58, 1, sswU))
End Function

$Checking:Off
' The swirl tint over the whole view: violet arms turning inward, densest in the middle. Per-pixel
' tables (SLINGSHOT_WarpTables), indices bounded by construction, so this runs unchecked.
Sub SLINGSHOT_WarpTint (sstI As Single)
    Dim sstM As _MEM, sstK As Long, sstN As Long, sstPix As _Unsigned Long, sstA As Long, sstW As Long
    Dim sstS As Single, sstShift As Long, sstR As Long, sstG As Long, sstB As Long, sstScale As Single
    Dim sstF(0 To 1023) As Single
    If slgsWarpReady = 0 Or sstI <= 0.01 Then Exit Sub
    sstShift = slgsT * 26
    sstScale = slgWarpTint * sstI / 255
    For sstK = 0 To 1023
        sstS = 0.5 + 0.5 * slgsSin(sstK)
        sstF(sstK) = sstScale * (0.3 + 0.7 * sstS * sstS)
    Next sstK
    sstN = scrW * scrH
    sstM = _MemImage(backBuffer)
    For sstK = 0 To sstN - 1
        sstW = slgsWW(sstK)
        sstA = sstW * sstF((slgsWPh(sstK) + sstShift) And 1023)
        If sstA > 0 Then
            If sstA > 255 Then sstA = 255
            _MemGet sstM, sstM.OFFSET + sstK * 4, sstPix
            sstR = _Red32(sstPix) : sstG = _Green32(sstPix) : sstB = _Blue32(sstPix)
            sstR = sstR + ((100 + sstW * 100 \ 255 - sstR) * sstA) \ 256
            sstG = sstG + ((30 + sstW * 110 \ 255 - sstG) * sstA) \ 256
            sstB = sstB + ((200 + sstW * 55 \ 255 - sstB) * sstA) \ 256
            sstPix = _RGB32(sstR, sstG, sstB)
            _MemPut sstM, sstM.OFFSET + sstK * 4, sstPix
        End If
    Next sstK
    _MemFree sstM
End Sub
$Checking:On

' Streaks spiralling in toward (cx, cy) from up to rMax away, faster and brighter as they near it.
Sub SLINGSHOT_WarpStreaks (sskI As Single, sskCX As Single, sskCY As Single, sskRMax As Single, sskCount As Integer, sskTime As Long)
    Dim sskK As Integer, sskN As Integer, sskA0 As Single, sskRM As Single, sskSp As Single, sskOff As Single
    Dim sskQ As Single, sskQ2 As Single, sskR As Single, sskR2 As Single, sskAng As Single, sskAng2 As Single
    Dim sskAl As Long, sskC As Single
    If sskI <= 0.01 Then Exit Sub
    sskN = Int(sskCount * (0.25 + 0.75 * sskI))
    For sskK = 1 To sskN
        sskA0 = PGN_Hash!(sskK, 1, 356) * _PI(2)
        sskRM = sskRMax * (0.7 + 0.3 * PGN_Hash!(sskK, 2, 356))
        sskSp = 0.6 + 0.9 * PGN_Hash!(sskK, 3, 356)
        sskOff = PGN_Hash!(sskK, 4, 356)
        sskQ = sskTime * 0.012 * sskSp + sskOff : sskQ = sskQ - Int(sskQ)
        sskQ2 = sskQ - 0.05 * sskSp
        If sskQ2 > 0 Then
            sskR = sskRM * (1 - sskQ) ^ 1.6 + 2
            sskR2 = sskRM * (1 - sskQ2) ^ 1.6 + 2
            sskAng = sskA0 + slgWarpTwist * 0.45 * Log(sskRM / sskR) + sskTime * 0.025
            sskAng2 = sskA0 + slgWarpTwist * 0.45 * Log(sskRM / sskR2) + (sskTime - 2) * 0.025
            sskAl = Int(255 * sskI * (0.35 + 0.65 * sskQ) * (1 - SLG_Smooth!(0.88, 1, sskQ)))
            sskC = sskQ
            If sskAl > 0 Then Line (sskCX + Cos(sskAng2) * sskR2, sskCY + Sin(sskAng2) * sskR2 * 0.85)-(sskCX + Cos(sskAng) * sskR, sskCY + Sin(sskAng) * sskR * 0.85), _RGBA32(150 + Int(60 * sskC), 90 + Int(140 * sskC), 255, sskAl)
        End If
    Next sskK
End Sub

' The stars pulled in: a third of them bend and streak along a spiral toward the middle.
Sub SLINGSHOT_WarpStars (sswI As Single)
    Dim sswK As Integer, sswJ As Integer, sswX As Single, sswY As Single, sswOk As Integer, sswVX As Single, sswVY As Single
    Dim sswP As Single, sswF As Single, sswRot As Single, sswX1 As Single, sswY1 As Single, sswX2 As Single, sswY2 As Single
    Dim sswCX As Single, sswCY As Single
    If sswI <= 0.01 Then Exit Sub
    sswCX = scrW / 2 : sswCY = scrH / 2
    For sswK = 1 To E3D_sfCount
        If sswK Mod 3 = 0 Then
            COMBAT_Project E3D_sfX(sswK), E3D_sfY(sswK), E3D_sfZ(sswK), sswX, sswY, sswOk
            If sswOk Then
                sswVX = sswX - sswCX : sswVY = sswY - sswCY
                sswP = sswI * (0.3 + 0.55 * PGN_Hash!(sswK, 9, 31))
                sswX1 = sswX : sswY1 = sswY
                For sswJ = 1 To 4
                    sswF = sswP * sswJ / 4
                    sswRot = sswF * 1.8
                    sswX2 = sswCX + (sswVX * Cos(sswRot) - sswVY * Sin(sswRot)) * (1 - sswF)
                    sswY2 = sswCY + (sswVX * Sin(sswRot) + sswVY * Cos(sswRot)) * (1 - sswF)
                    Line (sswX1, sswY1)-(sswX2, sswY2), E3D_sfClr(sswK)
                    sswX1 = sswX2 : sswY1 = sswY2
                Next sswJ
            End If
        End If
    Next sswK
End Sub

$Checking:Off
' Drifting to the wormhole: the same pull as the wormhole itself, faint, from just past the screen
' edge on its side (away from the moon): violet arms spiralling in toward a point beyond the edge,
' reaching 2 x slg_warn_band pixels, growing as the ship drifts out, gone once it is back inside.
' Shaded in 2x2 blocks (offsets stay inside the screen, so this runs unchecked), with streaks
' flowing in toward that point.
Sub SLINGSHOT_WarnPull
    Dim sswM As _MEM, sswX As Long, sswY As Long, sswX0 As Long, sswX1 As Long, sswPix As _Unsigned Long, sswQ As Integer
    Dim sswWX As Single, sswWY As Single, sswExt As Single, sswRr As Single, sswHalf As Single, sswDX As Single, sswDY As Single
    Dim sswD As Single, sswT As Single, sswPh As Long, sswA As Long, sswI As Single, sswSn As Single, sswOff As _Offset
    Dim sswR As Long, sswG As Long, sswB As Long, sswPX As Single, sswPY As Single, sswShift As Long
    If gameState <> GS_PLAYING Or slgsPhase <> SLGS_FLY Or slgsWarnI < 0.02 Or slgsWarpReady = 0 Then Exit Sub
    sswI = slgsWarnI
    sswWX = -slgsMoonDX : sswWY = -slgsMoonDY
    sswExt = Abs(sswWX) * scrW / 2 + Abs(sswWY) * scrH / 2
    sswPX = scrW / 2 + sswWX * (sswExt + 24) : sswPY = scrH / 2 + sswWY * (sswExt + 24)
    sswRr = 2 * slgWarnBand
    sswShift = slgsFrame * 20
    sswM = _MemImage(backBuffer)
    For sswY = 0 To scrH - 2 Step 2
        sswDY = sswY + 1 - sswPY
        If Abs(sswDY) < sswRr Then
            sswHalf = Sqr(sswRr * sswRr - sswDY * sswDY)
            sswX0 = Int((sswPX - sswHalf) / 2) * 2 : sswX1 = Int(sswPX + sswHalf)
            If sswX0 < 0 Then sswX0 = 0
            If sswX1 > scrW - 2 Then sswX1 = scrW - 2
            For sswX = sswX0 To sswX1 Step 2
                sswDX = sswX + 1 - sswPX
                sswD = Sqr(sswDX * sswDX + sswDY * sswDY) + 1
                sswT = 1 - sswD / sswRr
                If sswT > 0 Then
                    sswPh = Int((slgWarpArms * _Atan2(sswDY, sswDX) + slgWarpTwist * 2 * Log(sswD)) * 162.97) + sswShift
                    sswSn = 0.5 + 0.5 * slgsSin(sswPh And 1023)
                    sswA = Int(slgWarnTint * sswI * sswT * sswT * (0.3 + 0.7 * sswSn * sswSn))
                    If sswA > 0 Then
                        If sswA > 255 Then sswA = 255
                        For sswQ = 0 To 3
                            sswOff = sswM.OFFSET + ((sswY + sswQ \ 2) * scrW + sswX + (sswQ And 1)) * 4
                            _MemGet sswM, sswOff, sswPix
                            sswR = _Red32(sswPix) : sswG = _Green32(sswPix) : sswB = _Blue32(sswPix)
                            sswR = sswR + ((190 - sswR) * sswA) \ 256
                            sswG = sswG + ((110 - sswG) * sswA) \ 256
                            sswB = sswB + ((255 - sswB) * sswA) \ 256
                            sswPix = _RGB32(sswR, sswG, sswB)
                            _MemPut sswM, sswOff, sswPix
                        Next sswQ
                    End If
                End If
            Next sswX
        End If
    Next sswY
    _MemFree sswM
    SLINGSHOT_WarpStreaks sswI, sswPX, sswPY, sswRr, 60, slgsFrame
End Sub
$Checking:On

Sub SLINGSHOT_DrawBack
    Dim ssbI As Integer, ssbX As Single, ssbY As Single, ssbX2 As Single, ssbY2 As Single, ssbOk As Integer, ssbOk2 As Integer
    Dim ssbL As Single, ssbW As Single
    _DEST backBuffer
    ' streaks: each star drawn back along its motion, longer at the slingshot and in the sweep
    ssbL = 0.4 + slgStarStreak * SLG_Sling!(slgsP)
    ssbW = slgStarSweep * SLG_Round!(slgsP) * 6
    If ssbL > 0.5 Or ssbW > 0.2 Then
        For ssbI = 1 To E3D_sfCount
            COMBAT_Project E3D_sfX(ssbI), E3D_sfY(ssbI), E3D_sfZ(ssbI), ssbX, ssbY, ssbOk
            COMBAT_Project E3D_sfX(ssbI) + ssbL, E3D_sfY(ssbI) + slgMoonY * ssbW, E3D_sfZ(ssbI) + slgMoonZ * ssbW, ssbX2, ssbY2, ssbOk2
            If ssbOk And ssbOk2 Then
                If ssbX >= 0 And ssbX < scrW And ssbY >= 0 And ssbY < scrH Then Line (ssbX, ssbY)-(ssbX2, ssbY2), E3D_sfClr(ssbI)
            End If
        Next ssbI
    End If

    SLINGSHOT_MoonAt
    SLINGSHOT_DrawMoon
    If slgsPhase = SLGS_WARP Then SLINGSHOT_WarpStars SLINGSHOT_WarpI!
    SLINGSHOT_WarnPull
    SLINGSHOT_DrawGates
End Sub

' The pocket's colour: green inside, amber in the grace second, red (moon side) or violet (outer
' side) while the gauge drains.
Function SLINGSHOT_Clr& (sskA As Integer)
    Dim sskAl As Integer
    sskAl = sskA
    If sskAl < 0 Then sskAl = 0
    If sskAl > 255 Then sskAl = 255
    If slgsInside Then
        SLINGSHOT_Clr& = _RGBA32(90, 255, 170, sskAl)
    ElseIf slgOutT <= slgGrace Then
        SLINGSHOT_Clr& = _RGBA32(255, 200, 60, sskAl)
    ElseIf SLG_Side!(player.py, player.pz, slgsP) > 0 Then
        SLINGSHOT_Clr& = _RGBA32(255, 70, 50, sskAl)
    Else
        SLINGSHOT_Clr& = _RGBA32(200, 110, 255, sskAl)
    End If
End Function

' One ring of the pocket ssgD world units ahead along the bent trajectory (progress ssgP), facing
' along the path there, segments from angle a0 to a1. -1 when drawn, 0 when behind the moon's limb.
Function SLINGSHOT_Ring% (ssgD As Single, ssgP As Single, ssgA0 As Single, ssgA1 As Single, ssgClr As Long, ssgSegs As Integer)
    Dim ssgI As Integer, ssgA As Single, ssgR As Single, ssgPY As Single, ssgPZ As Single
    Dim ssgCX As Single, ssgCY As Single, ssgCZ As Single, ssgPhi As Single, ssgNX As Single, ssgNL As Single
    Dim ssgX1 As Single, ssgY1 As Single, ssgX2 As Single, ssgY2 As Single, ssgOk As Integer, ssgOk2 As Integer
    Dim ssgSX As Single, ssgSY As Single, ssgU As Single, ssgV As Single
    ssgPY = SLG_PocketY!(ssgP) : ssgPZ = SLG_PocketZ!(ssgP) : ssgR = SLG_PocketR!(ssgP)
    SLINGSHOT_PathPoint ssgD, ssgPY * slgMoonZ - ssgPZ * slgMoonY, ssgPY * slgMoonY + ssgPZ * slgMoonZ, ssgCX, ssgCY, ssgCZ, ssgPhi
    SLINGSHOT_Ring% = 0
    COMBAT_Project ssgCX, ssgCY, ssgCZ, ssgSX, ssgSY, ssgOk
    If ssgOk = 0 Then Exit Function
    If (ssgSX - slgsMoonX) ^ 2 + (ssgSY - slgsMoonY) ^ 2 < (slgsMoonR - 2) ^ 2 Then Exit Function
    SLINGSHOT_Ring% = -1
    ' the ring's plane: across the moon direction (c), and the bent normal n = (-sin phi, cos phi along m)
    ssgNX = -Sin(ssgPhi) : ssgNL = Cos(ssgPhi)
    For ssgI = 0 To ssgSegs
        ssgA = ssgA0 + (ssgA1 - ssgA0) * ssgI / ssgSegs
        ssgU = Cos(ssgA) * ssgR : ssgV = Sin(ssgA) * ssgR
        COMBAT_Project ssgCX + ssgV * ssgNX, ssgCY + ssgU * slgMoonZ + ssgV * ssgNL * slgMoonY, ssgCZ - ssgU * slgMoonY + ssgV * ssgNL * slgMoonZ, ssgX2, ssgY2, ssgOk2
        If ssgI > 0 And ssgOk And ssgOk2 Then Line (ssgX1, ssgY1)-(ssgX2, ssgY2), ssgClr
        ssgX1 = ssgX2 : ssgY1 = ssgY2 : ssgOk = ssgOk2
    Next ssgI
End Function

' The gates ahead along the bent trajectory, far to near, fading and thinning with distance, guide
' dots joining their centres; then the brackets around the window at the ship's plane. Drawn before
' the 3D scene, so the ship and the debris cover them.
Sub SLINGSHOT_DrawGates
    Dim ssdK As Integer, ssdJ As Integer, ssdD As Single, ssdDD As Single, ssdP As Single, ssdQ As Integer, ssdClr As Long
    Dim ssdOfs As Single, ssdBase As Long, ssdLook As Single, ssdF As Single, ssdA As Integer, ssdOk As Integer, ssdDrawn As Integer
    Dim ssdPY As Single, ssdPZ As Single, ssdX As Single, ssdY As Single, ssdZ As Single, ssdPhi As Single, ssdSX As Single, ssdSY As Single
    If gameState <> GS_PLAYING Or slgsPhase = SLGS_WARP Then Exit Sub
    ssdOfs = slgsScroll - Int(slgsScroll / slgRingGap) * slgRingGap
    ssdBase = Int(slgsScroll / slgRingGap)
    ssdLook = slgRingCount * slgRingGap
    For ssdK = slgRingCount To 1 Step -1
        ssdD = ssdK * slgRingGap - ssdOfs
        ssdP = slgsP + ssdD / SLG_WorldLen!
        If ssdD >= slgRingNear And ssdP <= 1 Then
            ssdF = 1 - (ssdD - slgRingNear) / (ssdLook - slgRingNear)
            If ssdF < 0 Then ssdF = 0
            ssdA = Int(18 + 215 * ssdF ^ slgRingFade)
            ssdClr = SLINGSHOT_Clr&(ssdA)
            ssdDrawn = -1
            If ssdD <= slgRingThin Or ((ssdBase + ssdK) Mod 2) = 0 Then ssdDrawn = SLINGSHOT_Ring%(ssdD, ssdP, 0, _PI(2), ssdClr, 12 + Int(12 * ssdF))
            ' guide dots back toward the next gate in
            If ssdDrawn Then
                For ssdJ = 0 To slgRingDots
                    ssdDD = ssdD - slgRingGap * ssdJ / (slgRingDots + 1)
                    If ssdDD >= slgRingNear Then
                        ssdP = slgsP + ssdDD / SLG_WorldLen!
                        ssdPY = SLG_PocketY!(ssdP) : ssdPZ = SLG_PocketZ!(ssdP)
                        SLINGSHOT_PathPoint ssdDD, ssdPY * slgMoonZ - ssdPZ * slgMoonY, ssdPY * slgMoonY + ssdPZ * slgMoonZ, ssdX, ssdY, ssdZ, ssdPhi
                        COMBAT_Project ssdX, ssdY, ssdZ, ssdSX, ssdSY, ssdOk
                        If ssdOk Then
                            If (ssdSX - slgsMoonX) ^ 2 + (ssdSY - slgsMoonY) ^ 2 >= (slgsMoonR - 2) ^ 2 Then
                                If ssdJ = 0 Then Circle (ssdSX, ssdSY), 1, ssdClr Else PSet (ssdSX, ssdSY), ssdClr
                            End If
                        End If
                    End If
                Next ssdJ
            End If
        End If
    Next ssdK
    ' brackets around the window at the ship
    ssdClr = SLINGSHOT_Clr&(255)
    For ssdQ = 0 To 3
        ssdDrawn = SLINGSHOT_Ring%(0.5, slgsP, ssdQ * _PI / 2 + 0.35, ssdQ * _PI / 2 + 1.22, ssdClr, 8)
    Next ssdQ
End Sub

' Off-centre: an arrow from beside the ship toward the window, starting clear of the ship's body.
Sub SLINGSHOT_DrawPocket
    Dim ssdK As Integer, ssdClr As Long, ssdTX As Single, ssdTY As Single, ssdOk As Integer, ssdOk2 As Integer
    Dim ssdPX As Single, ssdPY As Single, ssdLen As Single, ssdUX As Single, ssdUY As Single, ssdIn As Single
    If gameState <> GS_PLAYING Or slgsPhase = SLGS_WARP Then Exit Sub
    If slgsInside Then Exit Sub
    _DEST backBuffer
    COMBAT_Project player.px, player.py, player.pz, ssdPX, ssdPY, ssdOk
    ssdUX = SLG_PocketY!(slgsP) - player.py : ssdUY = SLG_PocketZ!(slgsP) - player.pz
    ssdLen = Sqr(ssdUX * ssdUX + ssdUY * ssdUY) + 0.0001
    COMBAT_Project player.px, player.py + ssdUX / ssdLen, player.pz + ssdUY / ssdLen, ssdTX, ssdTY, ssdOk2   ' a step toward the window: the window itself can be outside the view
    If ssdOk And ssdOk2 Then
        ssdUX = ssdTX - ssdPX : ssdUY = ssdTY - ssdPY
        ssdLen = Sqr(ssdUX * ssdUX + ssdUY * ssdUY)
        If ssdLen > 4 Then
            ssdUX = ssdUX / ssdLen : ssdUY = ssdUY / ssdLen
            ssdClr = SLINGSHOT_Clr&(150 + Int(100 * (0.5 + 0.5 * Sin(tt * 14))))
            ssdIn = 26 : ssdLen = 54
            For ssdK = -1 To 1
                Line (ssdPX + ssdUX * ssdIn + ssdUY * ssdK, ssdPY + ssdUY * ssdIn - ssdUX * ssdK)-(ssdPX + ssdUX * ssdLen + ssdUY * ssdK, ssdPY + ssdUY * ssdLen - ssdUX * ssdK), ssdClr
                Line (ssdPX + ssdUX * ssdLen, ssdPY + ssdUY * ssdLen + ssdK)-(ssdPX + ssdUX * (ssdLen - 9) + ssdUY * 6, ssdPY + ssdUY * (ssdLen - 9) - ssdUX * 6 + ssdK), ssdClr
                Line (ssdPX + ssdUX * ssdLen, ssdPY + ssdUY * ssdLen + ssdK)-(ssdPX + ssdUX * (ssdLen - 9) - ssdUY * 6, ssdPY + ssdUY * (ssdLen - 9) + ssdUX * 6 + ssdK), ssdClr
            Next ssdK
        End If
    End If
End Sub

Sub SLINGSHOT_DrawHud
    Dim sshFill As Integer, sshClr As Long, sshA As Integer, sshTxt As String, sshPal As Integer, sshU As Single, sshI As Single
    _DEST backBuffer
    ' the wormhole: the swirl and the streaks pulled in over everything, a flash hiding the jump back
    If slgsPhase = SLGS_WARP Then
        sshI = SLINGSHOT_WarpI!
        SLINGSHOT_WarpTint sshI
        SLINGSHOT_WarpStreaks sshI, scrW / 2, scrH / 2, 270, slgWarpStreaks, slgsT
    End If

    ' phase and progress, top centre
    If slgsP < slgRoundA Then
        sshTxt = "APPROACH" : sshPal = 11
    ElseIf slgsP < slgRoundB Then
        sshTxt = "ROUNDING THE MOON" : sshPal = 14
    Else
        sshTxt = "SLINGSHOT!" : sshPal = 15
    End If
    FONT_PrintCenteredAlpha fontPalette(sshPal), backBuffer, sshTxt, 22, scrW, 220
    Line (scrW \ 2 - 50, 35)-(scrW \ 2 + 50, 36), _RGBA(40, 60, 80, 200), BF
    Line (scrW \ 2 - 50, 35)-(scrW \ 2 - 50 + Int(100 * slgsP), 36), _RGBA(140, 210, 255, 230), BF
    Line (scrW \ 2 - 50 + Int(100 * slgRoundA), 33)-(scrW \ 2 - 50 + Int(100 * slgRoundA), 38), _RGBA(255, 220, 120, 200)
    Line (scrW \ 2 - 50 + Int(100 * slgRoundB), 33)-(scrW \ 2 - 50 + Int(100 * slgRoundB), 38), _RGBA(255, 220, 120, 200)
    If slgsLoops > 0 Then FONT_PrintCenteredAlpha fontPalette(5), backBuffer, "WORMHOLE LOOPS" + Str$(slgsLoops), 42, scrW, 200

    ' the gauge, bottom centre
    FONT_PrintAlpha fontPalette(11), backBuffer, "ORBIT", scrW \ 2 - 50, scrH - 16, 255
    sshFill = Int(slgGauge * 50)
    Line (scrW \ 2 + 4, scrH - 14)-(scrW \ 2 + 56, scrH - 5), _RGB(15, 20, 30), BF
    sshClr = SLINGSHOT_Clr&(255)
    If slgsInside = 0 And slgOutT <= slgGrace And (Int(tt * 20) Mod 2) = 0 Then sshClr = _RGBA32(255, 255, 200, 255)
    If sshFill > 0 Then Line (scrW \ 2 + 5, scrH - 13)-(scrW \ 2 + 5 + sshFill, scrH - 6), sshClr, BF
    Line (scrW \ 2 + 4, scrH - 14)-(scrW \ 2 + 56, scrH - 5), _RGB(70, 90, 100), B

    ' warnings
    If slgsPhase = SLGS_FLY And slgsInside = 0 And settingNerf = 0 Then
        sshA = 160 + Int(95 * Sin(tt * 16))
        If slgOutT <= slgGrace Then
            FONT_PrintCenteredAlpha fontPalette(14), backBuffer, "HOLD THE WINDOW", scrH - 30, scrW, sshA
        ElseIf SLG_Side!(player.py, player.pz, slgsP) > 0 Then
            FONT_PrintCenteredAlpha fontPalette(12), backBuffer, "PULLING INTO THE MOON", scrH - 30, scrW, sshA
        Else
            FONT_PrintCenteredAlpha fontPalette(13), backBuffer, "DRIFTING TO THE WORMHOLE", scrH - 30, scrW, sshA
        End If
    End If

    ' the dive: red closing in
    If slgsPhase = SLGS_DIVE Then
        sshU = slgsT / slgDiveFrames
        Line (0, 0)-(scrW - 1, scrH - 1), _RGBA(255, 60, 20, Int(150 * sshU)), BF
        FONT_PrintCenteredAlpha fontPalette(12), backBuffer, "MOON DIVE", scrH \ 2 - 20, scrW, 255
    End If

    If slgsPhase = SLGS_WARP Then
        sshU = slgsT / slgWarpFrames
        sshA = Int(255 * (1 - Abs(sshU - 0.5) * 4.5))
        If sshA > 0 Then Line (0, 0)-(scrW - 1, scrH - 1), _RGBA(225, 200, 255, sshA), BF
        If sshU < 0.5 Then
            FONT_PrintCenteredAlpha fontPalette(5), backBuffer, "WORMHOLE", scrH \ 2 + 30, scrW, 255
        Else
            FONT_PrintCenteredAlpha fontPalette(5), backBuffer, "THROWN BACK - LOOP" + Str$(slgsLoops), scrH \ 2 + 30, scrW, 255
        End If
    End If
End Sub
