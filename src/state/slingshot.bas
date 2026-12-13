' slingshot.bas (state) -- plays the moon slingshot stage (#356, prototype) inside GS_PLAYING
'
' levelType = LEVEL_SLINGSHOT. The rules live in src/gameplay/slingshot.bas (SLG_), the tuning in
' assets/config/slingshot.ini. Called from src/state/playing.bas (update, fuel, camera, drawing)
' and src/gameplay/wave.bas (debris); everything is frame-stepped, debris uses RNG_GAME only.
'   SLINGSHOT_Update     after PLAYER_Update: progress, gravity, the gauge, the outcome, transitions
'   SLINGSHOT_Fuel       in place of the open-flight fuel burn
'   SLINGSHOT_Spawn      from WAVE_Spawn: sparse debris placed around the pocket
'   SLINGSHOT_Camera     in place of the look-at: offsets, roll, FOV (cam.up and projMat stay untouched)
'   SLINGSHOT_DrawBack   after the starfield: star sweep/streaks, the wormhole, the moon
'   SLINGSHOT_DrawPocket after the scene: the gates ahead, the ship-plane brackets, the steer arrow
'   SLINGSHOT_DrawHud    after the HUD: the gauge, phase, warnings, the wormhole and dive overlays
' Local variable prefix: ss*

Const SLGS_FLY = 0
Const SLGS_WARP = 1
Const SLGS_DIVE = 2
Const SLGS_GATES = 7
Const SLGS_GATE_GAP = 11

Dim Shared slgsFrame As Long, slgsTotal As Long, slgsP As Single
Dim Shared slgsPhase As Integer, slgsT As Integer, slgsLoops As Integer, slgsShips As Integer
Dim Shared slgsScroll As Single, slgsDebrisT As Single, slgsInside As Integer
Dim Shared slgsMoonImg As Long, slgsRoll As Single

' The stage's first frame after SEQ_Advance (slgStartReq) and every restart.
Sub SLINGSHOT_Begin
    slgsLoops = 0
    slgsShips = shipLives
    SLINGSHOT_Restart
    slgsPhase = SLGS_FLY
    If slgsMoonImg = 0 Then SLINGSHOT_MoonImg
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
    slgsInside = -1
    For ssrI = 1 To MAX_ASTEROIDS : asteroids(ssrI).active = 0 : Next ssrI
    For ssrI = 1 To MAX_BULLETS : bullets(ssrI).active = 0 : Next ssrI
End Sub

Sub SLINGSHOT_Update
    Dim ssuG As Single, ssuO As Integer, ssuI As Integer, ssuK As Single, ssuSw As Single

    If slgStartReq Then slgStartReq = 0 : SLINGSHOT_Begin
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
            slgsScroll = slgsScroll + slgSpeed
            ssuG = SLG_Gravity!(slgsP)
            player.py = player.py + ssuG * slgMoonY
            player.pz = player.pz + ssuG * slgMoonZ
            slgsInside = SLG_Inside%(player.py, player.pz, slgsP)
            SLG_GaugeStep slgsInside, SLG_OutDist!(player.py, player.pz, slgsP), settingNerf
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
    sspPa = slgsP + (slgDebrisX / slgSpeed) / slgsTotal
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
                asteroids(sspI).py = SLG_PocketY!(sspPa) + Sin(sspA) * sspRr
                asteroids(sspI).pz = SLG_PocketZ!(sspPa) + Cos(sspA) * sspRr
                asteroids(sspI).vx = -slgSpeed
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

' The chase camera, bent around the moon: pushed out of the turn, looking into it, rolled toward
' the moon (and banked with sideways speed), the FOV widened at the slingshot. A copy of cam takes
' the roll and FOV, so cam.up and projMat are never changed.
Sub SLINGSHOT_Camera
    Dim sscC As E3D_Camera, sscProj As E3D_Matrix4
    Dim sscR As Single, sscS As Single, sscRoll As Single, sscSign As Single
    sscR = SLG_Round!(slgsP)
    If slgsPhase = SLGS_DIVE Then sscR = sscR + (1 - sscR) * slgsT / slgDiveFrames
    sscS = SLG_Sling!(slgsP)
    cam.POS.y = cam.POS.y - slgMoonY * slgCamSwing * sscR
    cam.POS.z = cam.POS.z - slgMoonZ * slgCamSwing * sscR
    cam.target.y = cam.target.y + slgMoonY * slgCamLook * sscR
    cam.target.z = cam.target.z + slgMoonZ * slgCamLook * sscR
    If slgMoonZ >= 0 Then sscSign = -1 Else sscSign = 1
    sscRoll = (sscSign * slgCamRoll * sscR - slgCamBank * playerVZ / shipMaxVel) * _PI / 180
    If slgsPhase = SLGS_WARP Then sscRoll = sscRoll + slgsT * slgsT * 0.0012
    slgsRoll = sscRoll
    sscC = cam
    sscC.up.x = 0 : sscC.up.y = Cos(sscRoll) : sscC.up.z = Sin(sscRoll)
    sscC.fov = GAME_FOV + slgFovKick * sscS
    E3D_MatLookAt sscC, viewMat
    E3D_MatPerspective sscC, scrW / scrH, sscProj
    E3D_MatMul sscProj, viewMat, vpMat
End Sub

' A screen offset (ssoX, ssoY) from the centre, turned by the camera's roll like the 3D world is.
Sub SLINGSHOT_Rot (ssoX As Single, ssoY As Single, ssoOX As Single, ssoOY As Single)
    Dim ssoC As Single, ssoS As Single
    ssoC = Cos(slgsRoll) : ssoS = Sin(slgsRoll)
    ssoOX = scrW / 2 + ssoX * ssoC - ssoY * ssoS
    ssoOY = scrH / 2 + ssoX * ssoS + ssoY * ssoC
End Sub

' The moon's screen centre and radius at progress p: off-centre and growing on the approach, huge
' and sliding past the edge through the rounding, then swept away behind at the slingshot.
Sub SLINGSHOT_MoonAt (ssmX As Single, ssmY As Single, ssmR As Single)
    Dim ssmP As Single, ssmD As Single, ssmA As Single, ssmT As Single, ssmMid As Single
    Dim ssmDX As Single, ssmDY As Single
    ssmP = slgsP
    ssmMid = (slgRoundA + slgRoundB) / 2
    ssmA = _ATAN2(-slgMoonY, slgMoonZ)   ' screen angle of the moon direction (screen y grows down)
    If ssmP < slgRoundA Then
        ssmT = ssmP / slgRoundA
        ssmR = slgMoonR0 + (slgMoonR1 - slgMoonR0) * ssmT * ssmT
        ssmD = 70 + 40 * ssmT
    ElseIf ssmP < ssmMid Then
        ssmT = SLG_Smooth!(slgRoundA, ssmMid, ssmP)
        ssmR = slgMoonR1 + (slgMoonR2 - slgMoonR1) * ssmT
        ssmD = 110 + 120 * ssmT
        ssmA = ssmA + 0.5 * ssmT
    Else
        ssmT = SLG_Smooth!(ssmMid, 1, ssmP)
        ssmR = slgMoonR2 * (1 + 0.5 * ssmT)
        ssmD = 230 + 330 * ssmT
        ssmA = ssmA + 0.5 + 0.9 * ssmT
    End If
    If slgsPhase = SLGS_DIVE Then
        ssmT = slgsT / slgDiveFrames
        ssmR = ssmR * (1 + 2.5 * ssmT)
        ssmD = ssmD * (1 - 0.6 * ssmT)
    End If
    ' a touch of parallax from the ship's own drift
    ssmDX = Cos(ssmA) * ssmD - (player.pz - camF.lagZ) * 3
    ssmDY = Sin(ssmA) * ssmD + (player.py - camF.lagY) * 3
    SLINGSHOT_Rot ssmDX, ssmDY, ssmX, ssmY
End Sub

Sub SLINGSHOT_DrawBack
    Dim ssbI As Integer, ssbX As Single, ssbY As Single, ssbX2 As Single, ssbY2 As Single, ssbOk As Integer, ssbOk2 As Integer
    Dim ssbL As Single, ssbW As Single, ssbR As Single, ssbCX As Single, ssbCY As Single
    Dim ssbSX As Integer, ssbSY As Integer, ssbRi As Integer, ssbA As Single, ssbK As Integer, ssbJ As Integer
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

    ' the wormhole: a small violet swirl on the far side from the moon, brighter as you drift out to it
    ssbA = _ATAN2(slgMoonY, -slgMoonZ)
    SLINGSHOT_Rot Cos(ssbA) * 96, Sin(ssbA) * 70, ssbCX, ssbCY
    ssbR = 9
    If slgsInside = 0 And SLG_Side!(player.py, player.pz, slgsP) < 0 Then ssbR = 9 + 8 * (0.5 + 0.5 * Sin(tt * 12))
    For ssbK = 0 To 2
        For ssbJ = 0 To 14
            ssbA = ssbK * _PI(2) / 3 + ssbJ * 0.42 - tt * 4
            PSet (ssbCX + Cos(ssbA) * ssbJ * ssbR / 14, ssbCY + Sin(ssbA) * ssbJ * ssbR / 14 * 0.7), _RGBA(190 - ssbJ * 6, 110 + ssbJ * 8, 255, 230 - ssbJ * 10)
        Next ssbJ
    Next ssbK
    Circle (ssbCX, ssbCY), ssbR + 1, _RGBA(160, 90, 255, 90), , , 0.7

    ' the moon
    SLINGSHOT_MoonAt ssbCX, ssbCY, ssbR
    If slgsMoonImg <> 0 And ssbR >= 2 Then
        ssbSX = (planetSeq Mod 6) * 161
        ssbSY = (planetSeq \ 6) * 161
        ssbRi = Int(ssbR)
        If ssbCX + ssbRi > 0 And ssbCX - ssbRi < scrW And ssbCY + ssbRi > 0 And ssbCY - ssbRi < scrH Then
            _PutImage (ssbCX - ssbRi, ssbCY - ssbRi)-(ssbCX + ssbRi, ssbCY + ssbRi), slgsMoonImg, backBuffer, (ssbSX, ssbSY)-(ssbSX + 160, ssbSY + 160)
            Circle (ssbCX, ssbCY), ssbRi + 1, _RGBA(150, 190, 255, 70)
            Circle (ssbCX, ssbCY), ssbRi + 3, _RGBA(120, 160, 255, 30)
        End If
    End If
End Sub

' Builds the moon once from planet 4's sheet: grey, cool, lit from the upper left with a hard
' terminator, transparent outside each cell's disc.
Sub SLINGSHOT_MoonImg
    Dim ssiSrc As Long, ssiW As Long, ssiH As Long, ssiX As Long, ssiY As Long
    Dim ssiM As _MEM, ssiOff As _Offset, ssiV As _Unsigned Long
    Dim ssiCX As Single, ssiCY As Single, ssiD2 As Single, ssiNZ As Single, ssiDot As Single, ssiL As Single
    ssiSrc = planetImages(4)
    If ssiSrc = 0 Then Exit Sub
    slgsMoonImg = _CopyImage(ssiSrc, 32)
    ssiW = _Width(slgsMoonImg) : ssiH = _Height(slgsMoonImg)
    ssiM = _MemImage(slgsMoonImg)
    For ssiY = 0 To ssiH - 1
        For ssiX = 0 To ssiW - 1
            ssiOff = ssiM.OFFSET + (ssiY * ssiW + ssiX) * 4
            ssiCX = ((ssiX Mod 161) - 80) / 80
            ssiCY = ((ssiY Mod 161) - 80) / 80
            ssiD2 = ssiCX * ssiCX + ssiCY * ssiCY
            If ssiD2 > 0.985 Then
                ssiV = 0
            Else
                _MemGet ssiM, ssiOff, ssiV
                ssiL = _Red32(ssiV) * 0.3 + _Green32(ssiV) * 0.59 + _Blue32(ssiV) * 0.11
                ssiL = ssiL * 1.1 + 70
                ssiNZ = Sqr(1 - ssiD2)
                ssiDot = -0.55 * ssiCX - 0.5 * ssiCY + 0.67 * ssiNZ
                If ssiDot < 0.06 Then ssiDot = 0.06
                ssiL = ssiL * ssiDot
                If ssiL > 255 Then ssiL = 255
                ssiV = _RGBA32(Int(ssiL * 0.9), Int(ssiL * 0.95), Int(ssiL), 255)
            End If
            _MemPut ssiM, ssiOff, ssiV
        Next ssiX
    Next ssiY
    _MemFree ssiM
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

' One ring of the pocket at world X ssgX (progress ssgP), segments from angle a0 to a1.
Sub SLINGSHOT_Ring (ssgX As Single, ssgP As Single, ssgA0 As Single, ssgA1 As Single, ssgClr As Long)
    Dim ssgI As Integer, ssgA As Single, ssgCY As Single, ssgCZ As Single, ssgR As Single
    Dim ssgX1 As Single, ssgY1 As Single, ssgX2 As Single, ssgY2 As Single, ssgOk As Integer, ssgOk2 As Integer
    ssgCY = SLG_PocketY!(ssgP) : ssgCZ = SLG_PocketZ!(ssgP) : ssgR = SLG_PocketR!(ssgP)
    For ssgI = 0 To 16
        ssgA = ssgA0 + (ssgA1 - ssgA0) * ssgI / 16
        COMBAT_Project ssgX, ssgCY + Sin(ssgA) * ssgR, ssgCZ + Cos(ssgA) * ssgR, ssgX2, ssgY2, ssgOk2
        If ssgI > 0 And ssgOk And ssgOk2 Then Line (ssgX1, ssgY1)-(ssgX2, ssgY2), ssgClr
        ssgX1 = ssgX2 : ssgY1 = ssgY2 : ssgOk = ssgOk2
    Next ssgI
End Sub

Sub SLINGSHOT_DrawPocket
    Dim ssdK As Integer, ssdX As Single, ssdP As Single, ssdA As Integer, ssdQ As Integer, ssdClr As Long
    Dim ssdSX As Single, ssdSY As Single, ssdTX As Single, ssdTY As Single, ssdOk As Integer, ssdOk2 As Integer
    Dim ssdPX As Single, ssdPY As Single, ssdLen As Single, ssdUX As Single, ssdUY As Single, ssdPrevOk As Integer
    If gameState <> GS_PLAYING Or slgsPhase = SLGS_WARP Then Exit Sub
    _DEST backBuffer
    ' gates coming at the ship: the trajectory ahead, a dotted line through their centres
    ssdPrevOk = 0
    For ssdK = SLGS_GATES To 1 Step -1
        ssdX = ssdK * SLGS_GATE_GAP - (slgsScroll - Int(slgsScroll / SLGS_GATE_GAP) * SLGS_GATE_GAP)
        If ssdX > 7 Then
            ssdP = slgsP + ssdX / (slgSpeed * slgsTotal)
            If ssdP <= 1 Then
                ssdA = Int(230 * (1 - ssdX / (SLGS_GATES * SLGS_GATE_GAP + 4)))
                ssdClr = SLINGSHOT_Clr&(ssdA)
                SLINGSHOT_Ring player.px + ssdX, ssdP, 0, _PI(2), ssdClr
                COMBAT_Project player.px + ssdX, SLG_PocketY!(ssdP), SLG_PocketZ!(ssdP), ssdSX, ssdSY, ssdOk
                If ssdOk Then Circle (ssdSX, ssdSY), 1, ssdClr
            End If
        End If
    Next ssdK
    ' brackets around the window at the ship
    ssdClr = SLINGSHOT_Clr&(255)
    For ssdQ = 0 To 3
        SLINGSHOT_Ring player.px + 0.5, slgsP, ssdQ * _PI / 2 + 0.35, ssdQ * _PI / 2 + 1.22, ssdClr
        SLINGSHOT_Ring player.px + 0.5, slgsP, ssdQ * _PI / 2 + 0.35, ssdQ * _PI / 2 + 1.22, ssdClr
    Next ssdQ
    ' off-centre: an arrow from the ship back toward the window
    If slgsInside = 0 Then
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
                ssdLen = 40
                For ssdK = -1 To 1
                    Line (ssdPX + ssdUX * 10 + ssdUY * ssdK, ssdPY + ssdUY * 10 - ssdUX * ssdK)-(ssdPX + ssdUX * ssdLen + ssdUY * ssdK, ssdPY + ssdUY * ssdLen - ssdUX * ssdK), ssdClr
                    Line (ssdPX + ssdUX * ssdLen, ssdPY + ssdUY * ssdLen + ssdK)-(ssdPX + ssdUX * (ssdLen - 9) + ssdUY * 6, ssdPY + ssdUY * (ssdLen - 9) - ssdUX * 6 + ssdK), ssdClr
                    Line (ssdPX + ssdUX * ssdLen, ssdPY + ssdUY * ssdLen + ssdK)-(ssdPX + ssdUX * (ssdLen - 9) - ssdUY * 6, ssdPY + ssdUY * (ssdLen - 9) + ssdUX * 6 + ssdK), ssdClr
                Next ssdK
            End If
        End If
    End If
End Sub

Sub SLINGSHOT_DrawHud
    Dim sshFill As Integer, sshClr As Long, sshA As Integer, sshTxt As String, sshPal As Integer, sshU As Single
    Dim sshK As Integer, sshJ As Integer, sshAng As Single, sshRad As Single, sshCX As Single, sshCY As Single
    _DEST backBuffer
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

    ' the wormhole: a swirl that fills the screen, a flash hiding the jump back, then the swirl unwinds
    If slgsPhase = SLGS_WARP Then
        sshU = slgsT / slgWarpFrames
        sshCX = scrW / 2 : sshCY = scrH / 2
        For sshK = 0 To 5
            For sshJ = 1 To 60
                sshAng = sshK * _PI(2) / 6 + sshJ * (0.16 + sshU * 0.2) + slgsT * 0.22
                sshRad = sshJ * (1 + 5 * Sin(_PI * sshU))
                Line (sshCX + Cos(sshAng) * sshRad, sshCY + Sin(sshAng) * sshRad)-(sshCX + Cos(sshAng + 0.15) * (sshRad + 3), sshCY + Sin(sshAng + 0.15) * (sshRad + 3)), _RGBA(150 + (sshJ * 2) Mod 100, 80 + sshJ * 2, 255, 220 - sshJ * 2)
            Next sshJ
        Next sshK
        For sshK = 0 To 4
            sshRad = ((slgsT * 5 + sshK * 40) Mod 220)
            Circle (sshCX, sshCY), sshRad, _RGBA(120, 220, 255, 150 - sshRad \ 2)
        Next sshK
        sshA = Int(255 * (1 - Abs(sshU - 0.5) * 3.2))
        If sshA > 0 Then Line (0, 0)-(scrW - 1, scrH - 1), _RGBA(235, 215, 255, sshA), BF
        If sshU < 0.5 Then
            FONT_PrintCenteredAlpha fontPalette(5), backBuffer, "WORMHOLE", scrH \ 2 + 30, scrW, 255
        Else
            FONT_PrintCenteredAlpha fontPalette(5), backBuffer, "THROWN BACK - LOOP" + Str$(slgsLoops), scrH \ 2 + 30, scrW, 255
        End If
    End If
End Sub
