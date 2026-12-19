' stage.bas — planet arrival, cinematic fly-in, and stage-complete transition
'
' STAGE_Update              : call once per frame in main game loop (after timers, before movement)
' STAGE_DrawPlanetBackground: call once per frame before E3D_SceneBegin (pre-reveal during combat)
' STAGE_DrawPlanet          : call once per frame in render section (before scene draw)
'
' All persistent state is DIM SHARED in sss.bas.
' Local variable prefix: st*

Sub STAGE_Update
    Dim stI As Integer

    If planetTimer = 0 Then
        ' tick sprite animation during pre-reveal (combat and boss phases)
        ' slower tick rate (8 vs 4) keeps apparent spin subtle while combat is live
        If levelType = LEVEL_COMBAT Or levelType = LEVEL_BOSS Or levelType = LEVEL_ASTEROID Then
            planetTick = planetTick + 1
            If planetTick >= 8 Then
                planetTick = 0
                planetSeq  = (planetSeq + 1) Mod 36
            End If
        End If
        Exit Sub
    End If

    planetTimer = planetTimer + 1
    planetTick  = planetTick + 1
    If planetTick >= 8 Then
        planetTick = 0
        planetSeq  = (planetSeq + 1) Mod 36
    End If
    If planetR < 70.0 Then planetR = planetR + (70.0 - planetR) * 0.006

    ' planetary defenses: wipe remaining enemies at timer 30, no score
    If planetTimer = 30 And planetDefDone = 0 Then
        planetDefDone = -1
        For stI = 1 To MAX_ENEMIES
            If enemies(stI).active Then
                XP_Spawn xpIdNovaKill, enemies(stI).px, enemies(stI).py, enemies(stI).pz, enemies(stI).vx, enemies(stI).vy, enemies(stI).vz, 1
                enemies(stI).active = 0
            End If
        Next stI
    End If

    ' glide ship back to lane center before cinematic starts; velocity decays naturally
    ' camera lag and asteroids shift by the same delta so nothing slides relative to the camera
    If gameState = GS_PLANET Then
        Dim stDY As Single, stDZ As Single
        stDY = (0 - player.py) * 0.04
        stDZ = (0 - player.pz) * 0.04
        player.py  = player.py  + stDY
        player.pz  = player.pz  + stDZ
        camF.lagY  = camF.lagY  + stDY
        camF.lagZ  = camF.lagZ  + stDZ
        For stI = 1 To MAX_ASTEROIDS
            If asteroids(stI).active Then
                asteroids(stI).py = asteroids(stI).py + stDY
                asteroids(stI).pz = asteroids(stI).pz + stDZ
            End If
        Next stI
    End If

    ' cinematic transition: camera freezes, ship rockets toward planet
    If planetTimer = 120 And gameState = GS_PLANET Then
        gameState    = GS_CINEMATIC
        cinematicCamX = player.px - CAM_CHASE_X
        shipCinVX    = 0.06
    End If

    If gameState = GS_CINEMATIC Then
        ' decelerate starfield
        For stI = 1 To E3D_sfCount
            E3D_sfVX(stI) = E3D_sfVX(stI) * 0.97
        Next stI
        ' ship accelerates forward away from frozen camera
        shipCinVX = shipCinVX + 0.009
        player.px = player.px + shipCinVX
        ' pronounced rightward bank — ramp is short so sweep starts immediately
        cinPhase = (player.px - cinematicCamX - CAM_CHASE_X) / 12.0
        If cinPhase > 1.0 Then cinPhase = 1.0
        player.py = player.py + (-3.0 - player.py) * 0.022 * cinPhase
        player.pz = player.pz + (25.0 - player.pz) * 0.035 * cinPhase
        invTimer = 60
        ' fade to black once ship is well ahead of camera
        If player.px > cinematicCamX + CAM_CHASE_X + 40 Then
            cinematicFade = cinematicFade + 3
            If cinematicFade > 255 Then cinematicFade = 255
        End If
        ' fully faded — reset arena and advance to next crawl
        If cinematicFade >= 255 Then
            ' shields and fuel are not refilled here: the dock sells them by the amount (#277)
            invTimer = 180
            laserEnergy = laserMax
            fuelStranded = 0
            TELEM_StageClear levelNum, telemLegFuel, telemLegFrames / 60, fuelLevel
            telemLegFuel = 0 : telemLegFrames = 0
            player.py = player.py * 0.25 : player.pz = player.pz * 0.25
            camF.lagY = 0 : camF.lagZ = 0 : camF.fwdY = 0 : camF.fwdZ = 0
            playerVY = 0 : playerVZ = 0
            For stI = 1 To MAX_ENEMIES   : enemies(stI).active = 0 : enemyFireTimer(stI) = 0 : Next stI
            For stI = 1 To MAX_BULLETS   : bullets(stI).active = 0  : Next stI
            For stI = 1 To MAX_ASTEROIDS : asteroids(stI).active = 0 : Next stI
            For stI = 1 To MAX_EBULLETS  : ebullets(stI).active = 0  : Next stI
            SPORE_Clear
            CUT_Clear
            DEV_Clear
            ATK_Clear
            FX_Clear
            XP_Clear
            spawnTimer = 0
            boss.warnTimer = 0 : boss.active = 0 : boss.hp = 0 : boss.moveTimer = 0 : boss.state = 0
            planetTimer = 0 : planetSeq = 0 : planetTick = 0 : planetR = 3.0 : planetDefDone = 0
            cinematicFade = 0 : shipCinVX = 0 : cinematicCamX = 0
            _DEST backBuffer
            Line (0, 0)-(scrW - 1, scrH - 1), _RGB(0, 0, 5), BF
            SEQ_Advance
        End If
    End If
End Sub

Sub STAGE_DrawPlanet
    Dim stSeqX As Integer, stSeqY As Integer
    Dim stRi As Integer, stMsgAlpha As Integer

    If planetTimer = 0 Then Exit Sub

    ' project the same corridor-centre world point used by pre-reveal so
    ' the planet position is continuous across the handoff
    Dim stFwdX As Single, stVpX As Single, stVpY As Single, stVpW As Single
    Dim stCx As Single, stCy As Single
    stFwdX = cam.POS.x + 5000.0
    stVpX  = stFwdX * vpMat.m(0,0) + vpMat.m(0,3)
    stVpY  = stFwdX * vpMat.m(1,0) + vpMat.m(1,3)
    stVpW  = stFwdX * vpMat.m(3,0) + vpMat.m(3,3)
    If stVpW < 0.00001 Then Exit Sub
    stCx = (stVpX / stVpW + 1.0) * (scrW * 0.5)
    stCy = (1.0 - stVpY / stVpW) * (scrH * 0.5)
    planetBgX = stCx : planetBgY = stCy
    If stageBgBody = SEQ_BG_WAYPOINT Then
        ' the waypoint giant (#356): drawn per pixel, faded by opacity rather than a dark box
        If giantHidden = 0 Then PGN_RenderGiant backBuffer, stCx, stCy, planetBgR, 1 - planetBgAlpha / 255, slgGiantRingIn, slgGiantRingOut, slgGiantRingOpen, slgGiantRingTilt, slgGiantRing
        Exit Sub
    End If

    ' ease any residual overlay to 0 — restores full brightness on arrival
    If planetBgAlpha > 0 Then
        planetBgAlpha = planetBgAlpha - planetBgAlpha * 0.08
        If planetBgAlpha < 1.0 Then planetBgAlpha = 0.0
    End If

    ' planet sprite
    If planetImages(planetCurrent) <> 0 Then
        stSeqX = (planetSeq Mod 6) * 161
        stSeqY = (planetSeq \ 6) * 161
        stRi   = Int(planetR)
        _PUTIMAGE (stCx - stRi, stCy - stRi)-(stCx + stRi, stCy + stRi), _
            planetImages(planetCurrent), backBuffer, (stSeqX, stSeqY)-(stSeqX + 160, stSeqY + 160)
        If planetBgAlpha > 0 Then
            Line (stCx - stRi, stCy - stRi)-(stCx + stRi, stCy + stRi), _RGBA(0, 0, 0, CInt(planetBgAlpha)), BF
        End If
    End If

    ' "Entering [Planet] Airspace" — fades in, holds, fades out
    If planetTimer >= 80 And planetTimer <= 380 Then
        If planetTimer < 120 Then
            stMsgAlpha = Int((planetTimer - 80) / 40.0 * 255)
        ElseIf planetTimer > 320 Then
            stMsgAlpha = Int((380 - planetTimer) / 60.0 * 255)
        Else
            stMsgAlpha = 255
        End If
        If stMsgAlpha > 0 Then
            stRi = Len("Entering " + planetNames(planetNameIdx) + " Airspace") * 4
            Line (scrW\2 - stRi - 4, scrH\2 + 48)-(scrW\2 + stRi + 4, scrH\2 + 66), _RGBA(0, 0, 10, stMsgAlpha * 3 \ 4), BF
            Color _RGBA(140, 210, 255, stMsgAlpha)
            _PrintString (scrW\2 - stRi, scrH\2 + 50), "Entering " + planetNames(planetNameIdx) + " Airspace"
        End If
    End If
End Sub

Sub STAGE_DrawPlanetBackground
    If planetTimer > 0 Then Exit Sub
    Dim stNextPlanet As Integer
    stNextPlanet = levelNum
    If stNextPlanet < 1 Or stNextPlanet > PLANET_COUNT Then Exit Sub
    If stageBgBody = SEQ_BG_PLANET And planetImages(stNextPlanet) = 0 Then Exit Sub

    Dim stProg As Single
    Dim stAstDur As Single
    Select Case levelType
        Case LEVEL_BOSS
            stProg = 1.0
        Case LEVEL_COMBAT
            stProg = SEQ_StageProgress!
        Case LEVEL_ASTEROID
            If settingNerf Then stAstDur = ASTFIELD_DURATION * NERF_FACTOR Else stAstDur = ASTFIELD_DURATION
            If stAstDur <= 0 Then Exit Sub
            stProg = (tt - astFieldStart) / stAstDur
            If stProg < 0.0 Then stProg = 0.0
            If stProg > 1.0 Then stProg = 1.0
        Case Else
            Exit Sub
    End Select

    ' ease smoothed radius and overlay toward score-driven targets
    ' overlay bottoms out at 128 (~50% dim) during combat so the playfield stays legible;
    ' STAGE_DrawPlanet fades it to 0 once the player arrives
    Dim stTargetR As Single, stTargetAlpha As Single
    stTargetR     = 3.0 + stProg * 37.0
    stTargetAlpha = 128.0 + (1.0 - stProg) * 117.0
    planetBgR     = planetBgR     + (stTargetR     - planetBgR)     * 0.03
    planetBgAlpha = planetBgAlpha + (stTargetAlpha - planetBgAlpha) * 0.03

    ' project corridor-centre far-ahead world point to screen
    Dim stFwdX As Single
    Dim stVpX As Single, stVpY As Single, stVpW As Single
    Dim stCx As Single, stCy As Single
    stFwdX = cam.POS.x + 5000.0
    stVpX  = stFwdX * vpMat.m(0,0) + vpMat.m(0,3)
    stVpY  = stFwdX * vpMat.m(1,0) + vpMat.m(1,3)
    stVpW  = stFwdX * vpMat.m(3,0) + vpMat.m(3,3)
    If stVpW < 0.00001 Then Exit Sub
    stCx = (stVpX / stVpW + 1.0) * (scrW * 0.5)
    stCy = (1.0 - stVpY / stVpW) * (scrH * 0.5)
    planetBgX = stCx : planetBgY = stCy
    If stageBgBody = SEQ_BG_WAYPOINT Then
        ' the waypoint giant (#356): drawn per pixel, faded by opacity rather than a dark box
        If giantHidden = 0 Then PGN_RenderGiant backBuffer, stCx, stCy, planetBgR, 1 - planetBgAlpha / 255, slgGiantRingIn, slgGiantRingOut, slgGiantRingOpen, slgGiantRingTilt, slgGiantRing
        Exit Sub
    End If

    If planetBgAlpha >= 250 Then Exit Sub
    Dim stR As Integer, stSeqX As Integer, stSeqY As Integer
    stR    = CInt(planetBgR)
    stSeqX = (planetSeq Mod 6) * 161
    stSeqY = (planetSeq \ 6) * 161
    _PUTIMAGE (stCx - stR, stCy - stR)-(stCx + stR, stCy + stR), _
        planetImages(stNextPlanet), backBuffer, (stSeqX, stSeqY)-(stSeqX + 160, stSeqY + 160)
    ' dimmed over its disc only (the sprite's planet fills its frame), so the stars round it keep their brightness
    Dim stOverlay As Integer, stDy As Integer, stHw As Single
    stOverlay = CInt(planetBgAlpha)
    If stOverlay > 0 Then
        For stDy = -stR To stR
            stHw = Sqr(stR * stR - stDy * stDy)
            Line (stCx - stHw, stCy + stDy)-(stCx + stHw, stCy + stDy), _RGBA(0, 0, 0, stOverlay)
        Next stDy
    End If
End Sub
