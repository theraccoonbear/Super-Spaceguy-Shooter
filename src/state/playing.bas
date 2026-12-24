Const DIM_FAR        = 55      ' distance dimming far threshold
Const DIM_NEAR       = 28      ' distance dimming near threshold
Const DIM_AMBIENT    = 0.22    ' minimum brightness at far distance
Const SCORE_ASTEROID = 50      ' points per asteroid kill

Sub GS_PLAYING_Update ()
    Dim gspSkipPhysics As Integer
    Dim i As Integer, j As Integer
    Dim gspAstNear As Integer, gspAstI As Integer
    Dim gspTutState As Integer
    Dim spDmg As Integer
    Dim gspCX As Single, gspCY As Single, gspCZ As Single, gspTX As Single, gspTY As Single, gspTZ As Single

    ' ESC confirm dialog: in play and during the planet arrival / cinematic, which it
    ' pauses the same way (nothing below runs while it's open). Input: src/state/pauselogic.bas
    IF gameState = GS_PLAYING OR gameState = GS_PLANET OR gameState = GS_CINEMATIC THEN
        SELECT CASE PAUSE_Input%
            CASE PAUSE_QUIT
                IF tutorialRun THEN TUT_Abandon
                SEQ_QuitRun
                planetTimer = 0 : cinematicFade = 0 : shipCinVX = 0 : cinematicCamX = 0
            CASE PAUSE_CONTROLS
                CONTROLS_Prep gameState : gameState = GS_CONTROLS
            CASE PAUSE_REMAP
                RMP_Open gameState
            CASE PAUSE_SETTINGS
                optSavedImg = _COPYIMAGE(backBuffer)
                OPTS_OpenFromPause gameState
        END SELECT
        IF pauseShown THEN
            PAUSE_Draw
            EXIT SUB
        END IF
    END IF

    ' Camera orbit mode (playing only); sets gspSkipPhysics if active this frame
    gspSkipPhysics = 0
    IF gameState = GS_PLAYING THEN
        IF held(E3D_KEY_TAB) AND tabWas = 0 THEN
            camF.orbitMode = 1 - camF.orbitMode
            IF camF.orbitMode THEN
                camF.orbitR     = SQR((cam.POS.x-player.px)*(cam.POS.x-player.px) + (cam.POS.y-player.py)*(cam.POS.y-player.py) + (cam.POS.z-player.pz)*(cam.POS.z-player.pz))
                camF.orbitTheta = _PI(1.0)
                camF.orbitPhi   = _ATAN2(cam.POS.y - player.py, SQR((cam.POS.x-player.px)*(cam.POS.x-player.px) + (cam.POS.z-player.pz)*(cam.POS.z-player.pz)))
            ELSE
                camF.angleLocked = -1
                SETTINGS_Save
            END IF
        END IF
        tabWas = held(E3D_KEY_TAB)
        IF camF.orbitMode THEN
            IF held(E3D_KEY_R) AND rWas = 0 THEN
                camF.orbitTheta = _PI(1.0)
                camF.orbitPhi   = CAM_DEFAULT_PHI
                camF.orbitR     = CAM_DEFAULT_R
                camF.orbitMode  = 0 : camF.angleLocked = 0
                SETTINGS_Save
            END IF
            rWas = held(E3D_KEY_R)
            IF camF.orbitMode THEN
                IF held(E3D_KEY_UP)   THEN camF.orbitPhi = camF.orbitPhi + 0.008
                IF held(E3D_KEY_DOWN) THEN camF.orbitPhi = camF.orbitPhi - 0.008
                IF camF.orbitPhi >  1.5 THEN camF.orbitPhi =  1.5
                IF camF.orbitPhi < -1.5 THEN camF.orbitPhi = -1.5
                IF (camUpWas AND held(E3D_KEY_UP) = 0) OR (camDnWas AND held(E3D_KEY_DOWN) = 0) THEN
                    camF.angleLocked = -1
                    IF debugMode THEN DBG_Print "[cam] phi=" + LTRIM$(STR$(camF.orbitPhi)) + "  r=" + LTRIM$(STR$(camF.orbitR))
                    SETTINGS_Save
                END IF
                camUpWas = held(E3D_KEY_UP) : camDnWas = held(E3D_KEY_DOWN)
                gspSkipPhysics = -1
            END IF
        END IF
    END IF

    IF gameState = GS_PLAYING THEN XPD_Frame
    IF gameState = GS_PLAYING THEN THR_DevFrame
    IF gameState = GS_PLAYING THEN GS_PLAYING_PupDev
    IF gameState = GS_PLAYING THEN EDV_Frame

    ' --- physics (skipped when camera orbit is active) ---
    IF gspSkipPhysics = 0 THEN
        tt = tt + 0.025
        spawnTimer = spawnTimer + 0.025
        IF slgExitT > 0 THEN slgExitT = slgExitT - 1   ' a slingshot's hand-over: the crosshair fading in (#356)
        IF fireTimer > 0 THEN fireTimer = fireTimer - FIRE_TICK
        IF invTimer > 0 THEN invTimer = invTimer - 1
        IF planetTransitionTimer > 0 THEN
            planetTransitionTimer = planetTransitionTimer - 1
            MUS_FadeTick
            IF planetTransitionTimer = 0 THEN SEQ_Advance
        END IF
        IF laserEnergy < laserMax THEN
            laserEnergy = laserEnergy + laserRegen
            IF laserEnergy > laserMax THEN laserEnergy = laserMax
        END IF
        STAGE_Update

        IF deathTimer > 0 THEN
            deathTimer = deathTimer - 1
            IF deathTimer = 0 THEN
                IF gameOver THEN
                    SEQ_SaveHighScore
                    crawlNextState = GS_GAMEOVER
                    CRAWL_Prep SEQ_CRAWL_DEATH, scrH
                    gameState = GS_CRAWL
                    gameOver = 0
                ELSE
                    invTimer = 240
                END IF
            END IF
            FX_Update
            XP_Update
            E3D_StarfieldUpdate cam.POS.x, cam.POS.y, cam.POS.z
        ELSE
            SLINGSHOT_Pilot : GS_PLAYING_Pilot
            IF SLINGSHOT_InputOff% THEN
                PLAYER_Update 0, 0, 0, 0
            ELSE
                PLAYER_Update held(E3D_KEY_UP) OR held(E3D_KEY_W), held(E3D_KEY_DOWN) OR held(E3D_KEY_S), held(E3D_KEY_LEFT) OR held(E3D_KEY_A), held(E3D_KEY_RIGHT) OR held(E3D_KEY_D)
            END IF

            IF gameState = GS_PLAYING THEN
                IF levelType = LEVEL_SLINGSHOT THEN
                    SLINGSHOT_Fuel
                ELSE
                    fuelLevel = fuelLevel - FUEL_DRAIN * dlvFFuelBurn
                    telemLegFuel = telemLegFuel + FUEL_DRAIN * dlvFFuelBurn : telemLegFrames = telemLegFrames + 1
                    IF isManeuver THEN fuelLevel = fuelLevel - FUEL_DRAIN_BOOST * dlvFFuelBurn : telemLegFuel = telemLegFuel + FUEL_DRAIN_BOOST * dlvFFuelBurn
                    TELEM_PhaseFrame PLAYER_FuelBurn!(isManeuver), isManeuver
                END IF
                IF fuelLevel <= 0 THEN
                    fuelLevel = 0
                    IF fuelStranded = 0 THEN TELEM_FuelExhausted
                    fuelStranded = -1
                END IF
            END IF
            PLAYER_TutorialGuard
            IF godMode THEN
                lives = shieldMax : laserEnergy = laserMax : fuelLevel = fuelMax : fuelStranded = 0
            END IF

            IF isManeuver THEN
                thrusterScale = thrusterScale + (0.88 - thrusterScale) * 0.14
            ELSEIF fuelStranded THEN
                thrusterScale = thrusterScale * 0.92
            ELSE
                thrusterScale = thrusterScale + (0.28 - thrusterScale) * 0.06
            END IF

            ABL_Update
            PLAYER_Fire

            IF (INT(tt * 40)) MOD 2 = 0 THEN
                FX_SpawnTrail player.px - 1.1, player.py, player.pz, 2, 0.005, 24, 10, _RGB(80, 140, 255), -0.035, playerVY * 0.3 - 0.008, playerVZ * 0.3
            END IF

            IF levelType = LEVEL_ASTEROID THEN
                IF isManeuver THEN
                    astIdleTimer = 0
                ELSEIF astIdleTimer < 9999 THEN
                    astIdleTimer = astIdleTimer + 1
                END IF
                IF astIdleTimer > 40 THEN
                    gspAstNear = 0
                    FOR gspAstI = 1 TO MAX_ASTEROIDS
                        IF asteroids(gspAstI).active THEN
                            IF asteroids(gspAstI).px > player.px AND asteroids(gspAstI).px < player.px + 35 THEN
                                IF Abs(asteroids(gspAstI).py - player.py) < 5 AND Abs(asteroids(gspAstI).pz - player.pz) < 5 THEN
                                    gspAstNear = -1
                                END IF
                            END IF
                        END IF
                    NEXT gspAstI
                    IF gspAstNear = 0 THEN astForceTarget = -1
                END IF
            END IF
            IF levelType = LEVEL_SLINGSHOT AND gameState = GS_PLAYING THEN SLINGSHOT_Update
            IF slgLeadF > 0 AND levelType = LEVEL_COMBAT AND gameState = GS_PLAYING THEN SLINGSHOT_Lead
            IF slgLeadF = 0 AND stageBgBody = SEQ_BG_WAYPOINT AND levelType = LEVEL_COMBAT AND gameState = GS_PLAYING THEN SLINGSHOT_MoonPrep
            IF tutorialRun = 0 THEN WAVE_Spawn
            IF cliPup <> "" THEN GAME_DevPups

            FOR i = 1 TO MAX_BULLETS
                IF bullets(i).active THEN
                    bullets(i).px = bullets(i).px + bullets(i).vx
                    bullets(i).py = bullets(i).py + bullets(i).vy
                    bullets(i).pz = bullets(i).pz + bullets(i).vz
                    bullets(i).life = bullets(i).life - 1
                    IF bullets(i).life <= 0 THEN bullets(i).active = 0
                END IF
            NEXT i

            ENEMY_Update

            ASTEROIDS_Update

            FOR i = 1 TO MAX_POWERUPS
                IF powerups(i).active THEN
                    IF stageClearT > 0 THEN
                        powerups(i).vx = -PUP_CLEAR_SPEED
                        powerups(i).py = powerups(i).py + (player.py - powerups(i).py) * PUP_CLEAR_PULL
                        powerups(i).pz = powerups(i).pz + (player.pz - powerups(i).pz) * PUP_CLEAR_PULL
                    END IF
                    powerups(i).px  = powerups(i).px  + powerups(i).vx
                    powerups(i).rx  = powerups(i).rx  + powerups(i).drx
                    powerups(i).ry  = powerups(i).ry  + powerups(i).dry
                    powerups(i).rz  = powerups(i).rz  + powerups(i).drz
                    IF powerups(i).px < -5 THEN
                        powerups(i).active = 0
                        TELEM_PowerupMissed PUP_KindName$(WAVE_PupKind%(powerups(i).meshIdx))
                    ELSE
                        IF tractorR > 0 THEN ABL_Tractor i
                        IF PUP_Grabbed%(powerups(i).px - player.px, powerups(i).py - player.py, powerups(i).pz - player.pz) THEN GS_PLAYING_PupGrab i
                    END IF
                END IF
            NEXT i

            BOSS_Update
            EBULLET_Update
            spDmg = SPORE_Update%(player.px, player.py, player.pz)
            IF spDmg > 0 AND invTimer = 0 THEN telemDeathCause = "spore" : PLAYER_TakeDamage DLV_Dmg%(spDmg), SHAKE_LASER, FLASH_LASER
            spDmg = CUT_Update%(player.px, player.py, player.pz, playerVY, playerVZ)
            IF spDmg > 0 AND invTimer = 0 THEN telemDeathCause = "cut" : PLAYER_TakeDamage DLV_Dmg%(spDmg), SHAKE_LASER, FLASH_LASER
            DEV_Update
            DEV_Pull player.py, player.pz, boss.py, boss.pz
            player.py = player.py + devPullY : player.pz = player.pz + devPullZ
            FX_Update
            XP_Update
            E3D_StarfieldUpdate cam.POS.x, cam.POS.y, cam.POS.z
            IF bltActive THEN BELT_Update scrW, scrH

            ' gameOver with deathTimer>0 is handled at deathTimer expiry above
            IF gameOver AND deathTimer = 0 THEN
                SEQ_SaveHighScore
                gameOverDelay = 90
                gameState = GS_GAMEOVER
                StarfieldReset -CAM_OFFSET_X, CAM_OFFSET_Y, 0
                MUS_SetCue "gameover"
                SPK_Say sSpkGameOver
                gameOver = 0
            END IF
        END IF
    END IF

    gspTutState = gameState
    TUT_Frame
    IF gameState <> gspTutState THEN EXIT SUB   ' the tutorial ended into a New Game or the title: nothing below is for that screen

    BENCH_Lap BENCH_SIM
    ' --- render (always runs, even in orbit mode) ---
    PLAYER_CamUpdate
    PLAYER_CamPose gspCX, gspCY, gspCZ, gspTX, gspTY, gspTZ
    cam.POS.x = gspCX : cam.POS.y = gspCY : cam.POS.z = gspCZ
    cam.target.x = gspTX : cam.target.y = gspTY : cam.target.z = gspTZ
    IF gameState = GS_CINEMATIC THEN
        cam.POS.x = cinematicCamX
        cam.target.x = cinematicCamX + CAM_CHASE_X + CAM_LEAD_X
        cam.target.y = camF.lagY
        cam.target.z = camF.lagZ
    END IF
    IF (camF.orbitMode OR camF.angleLocked) AND gameState <> GS_CINEMATIC THEN
        cam.POS.x = player.px + camF.orbitR * COS(camF.orbitPhi) * COS(camF.orbitTheta)
        cam.POS.y = player.py + camF.orbitR * SIN(camF.orbitPhi)
        cam.POS.z = player.pz + camF.orbitR * COS(camF.orbitPhi) * SIN(camF.orbitTheta)
    END IF
    IF levelType = LEVEL_SLINGSHOT AND gameState = GS_PLAYING THEN
        SLINGSHOT_Camera
    ELSE
        E3D_MatLookAt cam, viewMat
        E3D_MatMul projMat, viewMat, vpMat
    END IF

    _DEST backBuffer
    LINE (0, 0)-(scrW - 1, scrH - 1), _RGBA(0, 0, 5, 185), BF
    E3D_StarfieldDraw vpMat, scrW, scrH
    IF levelType = LEVEL_SLINGSHOT THEN SLINGSHOT_DrawBack
    IF bltActive THEN
        Dim gspBltVpX As Single, gspBltVpY As Single, gspBltVpW As Single, gspBltFwd As Single
        gspBltFwd = cam.POS.x + 500.0
        gspBltVpX = gspBltFwd * vpMat.m(0,0) + cam.POS.y * vpMat.m(0,1) + cam.POS.z * vpMat.m(0,2) + vpMat.m(0,3)
        gspBltVpY = gspBltFwd * vpMat.m(1,0) + cam.POS.y * vpMat.m(1,1) + cam.POS.z * vpMat.m(1,2) + vpMat.m(1,3)
        gspBltVpW = gspBltFwd * vpMat.m(3,0) + cam.POS.y * vpMat.m(3,1) + cam.POS.z * vpMat.m(3,2) + vpMat.m(3,3)
        IF gspBltVpW > 0.00001 THEN
            bltCtrX = (gspBltVpX / gspBltVpW + 1.0) * (scrW * 0.5)
            bltCtrY = (1.0 - gspBltVpY / gspBltVpW) * (scrH * 0.5)
        END IF
        BELT_Draw scrW, scrH
    END IF
    STAGE_DrawPlanetBackground
    IF stageBgBody = SEQ_BG_WAYPOINT AND levelType = LEVEL_COMBAT THEN SLINGSHOT_DrawCombatMoon
    STAGE_DrawPlanet
    BENCH_Lap BENCH_BACKDROP

    E3D_SceneBegin

    pPos.x = player.px : pPos.y = player.py : pPos.z = player.pz
    pRot.x = player.rx : pRot.y = player.ry : pRot.z = player.rz
    E3D_BuildObjectMat pPos, pRot, player.scl, objMat
    IF deathTimer = 0 AND (invTimer = 0 OR (invTimer MOD 6) < 3) THEN
        E3D_SceneAddMeshLit meshLib(MESH_PLAYER), objMat, cam.POS, tt, lightDir
    END IF

    thrusterLight.x = -(0.28 + thrusterScale * 0.85)
    thrusterLight.y = 0.0 : thrusterLight.z = 0.0
    pPos.x = player.px - 0.92 : pPos.y = player.py : pPos.z = player.pz
    E3D_BuildObjectMat pPos, pRot, thrusterScale, objMat
    IF deathTimer = 0 AND (invTimer = 0 OR (invTimer MOD 6) < 3) THEN
        E3D_SceneAddMeshLit meshLib(MESH_THRUSTER), objMat, cam.POS, tt, thrusterLight
    END IF

    COMBAT_SceneDraw

    ASTEROIDS_Draw

    FOR j = 1 TO MAX_POWERUPS
        IF powerups(j).active THEN
            IF powerups(j).px > cam.POS.x AND powerups(j).meshIdx >= 1 THEN   ' the 1UP (MESH_PUP_ONEUP) has no model: GS_PLAYING_PupGlyphs
                pPos.x = powerups(j).px : pPos.y = powerups(j).py + PUP_Bob!(tt, j) : pPos.z = powerups(j).pz
                pRot.x = powerups(j).rx : pRot.y = powerups(j).ry : pRot.z = powerups(j).rz
                E3D_BuildObjectMat pPos, pRot, powerups(j).scl, objMat
                E3D_SceneAddMeshLit meshLib(powerups(j).meshIdx), objMat, cam.POS, tt, pupLight
            END IF
        END IF
    NEXT j

    BENCH_Lap BENCH_BUILD
    GS_PLAYING_PupHalos
    E3D_SceneFlush vpMat, scrW, scrH
    BENCH_Lap BENCH_RASTER
    XPD_Draw
    BENCH_Lap BENCH_PARTICLES

    COMBAT_OverlayDraw
    IF levelType = LEVEL_SLINGSHOT THEN SLINGSHOT_DrawPocket
    GS_PLAYING_PupFrames
    GS_PLAYING_PupGlyphs
    GS_PLAYING_PupMarks
    ABL_Draw

    BENCH_Lap BENCH_OVERLAY
    FX_Draw vpMat, scrW, scrH
    BENCH_Lap BENCH_FX
    HUD_Draw
    IF levelType = LEVEL_SLINGSHOT AND gameState = GS_PLAYING THEN SLINGSHOT_DrawHud
    IF slgLeadF > 0 AND levelType = LEVEL_COMBAT AND gameState = GS_PLAYING THEN SLINGSHOT_DrawLeadCard
    BENCH_Lap BENCH_HUD
    TUT_Draw
    XPD_DevDraw
    THR_DevDraw
    GS_PLAYING_PupDevDraw
    EDV_Draw

    IF camF.orbitMode THEN
        _DEST backBuffer
        FONT_PrintAlpha fontPalette(11), backBuffer, "CAMERA MODE", 4, 4 + FONT_CHAR_H + 2, 160
        FONT_PrintAlpha fontPalette(8),  backBuffer, "TAB:CONFIRM  UP/DN:TILT  R:REVERT", 4, 4 + FONT_CHAR_H * 2 + 3, 120
    END IF

    FX_Flash scrW, scrH

    IF cinematicFade > 0 THEN
        _DEST backBuffer
        LINE (0, 0)-(scrW - 1, scrH - 1), _RGBA(0, 0, 0, cinematicFade), BF
    END IF

    FX_Shake backBuffer

    IF gameState = GS_PLAYING THEN
        THR_Update
        SND_GameFill
    ELSE
        MUS_Fill 0
    END IF
End Sub

' Power-up i is caught: give it (src/gameplay/powerups.bas), then the pop, gauge flash, sound and log.
Sub GS_PLAYING_PupGrab (gpgI As Integer)
    Dim gpgKind As Integer, gpgAmt As Single, gpgN As String
    gpgKind = WAVE_PupKind%(powerups(gpgI).meshIdx)
    powerups(gpgI).active = 0
    gpgAmt = PUP_Apply!(gpgKind, levelNum)
    TUT_NotePickup gpgKind
    gpgN = LTRIM$(STR$(INT(gpgAmt + 0.5)))
    pupPopTimer = 50 : pupPopY = scrH * 0.55
    IF pupOverflowPts > 0 THEN
        pupPopTxt = "FULL +" + LTRIM$(STR$(pupOverflowPts)) : pupPopPal = 14
    ELSE
        SELECT CASE gpgKind
            CASE PUP_SHIELD : pupPopTxt = "+" + gpgN + " SH" : pupPopPal = 10 : hudFlashKind = 1 : hudFlashTimer = 48
            CASE PUP_FUEL   : pupPopTxt = "+" + gpgN + " FU" : pupPopPal = 6  : hudFlashKind = 3 : hudFlashTimer = 48
            CASE PUP_ONEUP  : pupPopTxt = "1UP" : pupPopPal = 15
            CASE ELSE       : pupPopTxt = "+" + gpgN : pupPopPal = 14
        END SELECT
    END IF
    IF pupSfxOld THEN SND_Pup ELSE SND_PupChime gpgKind
    TELEM_PowerupCollected PUP_KindName$(gpgKind), gpgAmt
    ' the 1UP (#378): an easter-egg run from here on; the slingshot counts the new ship as its own
    IF gpgKind = PUP_ONEUP THEN
        CR_EggRun "wormhole_1up", slgsLoops
        IF levelType = LEVEL_SLINGSHOT THEN slgsShips = shipLives
    END IF
End Sub

' The kind's colour (gold points, green shield, orange fuel) at alpha gpcA.
Function GS_PLAYING_PupClr& (gpcKind As Integer, gpcA As Integer)
    Dim gpcAl As Integer
    gpcAl = gpcA
    IF gpcAl < 0 THEN gpcAl = 0
    IF gpcAl > 255 THEN gpcAl = 255
    SELECT CASE gpcKind
        CASE PUP_SHIELD : GS_PLAYING_PupClr& = _RGBA32(80, 255, 140, gpcAl)
        CASE PUP_FUEL   : GS_PLAYING_PupClr& = _RGBA32(255, 140, 30, gpcAl)
        CASE PUP_ONEUP  : GS_PLAYING_PupClr& = _RGBA32(140, 210, 255, gpcAl)
        CASE ELSE       : GS_PLAYING_PupClr& = _RGBA32(255, 215, 40, gpcAl)
    END SELECT
End Function

' A faint pulsing pink halo behind each power-up (#510), drawn before the scene so the model sits on top
' of it: pup_look_glow_layers nested see-through discs, densest at the middle and fading to almost
' nothing at the rim. Radius pup_look_glow_scale times the frame's; pup_look_glow_alpha at the middle.
Sub GS_PLAYING_PupHalos
    Dim gphI As Integer, gphL As Integer, gphRow As Integer, gphOk As Integer, gphOk2 As Integer
    Dim gphSX As Single, gphSY As Single, gphEX As Single, gphEY As Single, gphR As Single, gphP As Single
    Dim gphFade As Single, gphY As Single, gphRL As Single, gphW As Single, gphA As Single, gphLA As Integer
    _DEST backBuffer
    FOR gphI = 1 TO MAX_POWERUPS
        IF powerups(gphI).active THEN
            IF powerups(gphI).px > cam.POS.x + 1 THEN
                gphY = powerups(gphI).py + PUP_Bob!(tt, gphI)
                COMBAT_Project powerups(gphI).px, gphY, powerups(gphI).pz, gphSX, gphSY, gphOk
                COMBAT_Project powerups(gphI).px, gphY + 1.1, powerups(gphI).pz, gphEX, gphEY, gphOk2
                IF gphOk AND gphOk2 THEN
                    gphP = PUP_Pulse!(tt, gphI)
                    gphR = PUP_FrameR!(ABS(gphSY - gphEY), gphP) * pupGlowScale
                    gphFade = PUP_Fade!(powerups(gphI).px - player.px)
                    IF gphR >= 1 AND gphR < 150 AND gphFade > 0 THEN
                        gphA = (pupGlowAlpha / 255) * (0.75 + 0.25 * gphP) * gphFade
                        gphLA = PUP_GlowLayerA%(gphA)
                        FOR gphL = 0 TO pupGlowLayers - 1
                            gphRL = gphR * (1 - gphL / pupGlowLayers)
                            FOR gphRow = -INT(gphRL) TO INT(gphRL)
                                IF gphSY + gphRow >= 0 AND gphSY + gphRow < scrH THEN
                                    gphW = SQR(gphRL * gphRL - gphRow * gphRow)
                                    LINE (gphSX - gphW, gphSY + gphRow)-(gphSX + gphW, gphSY + gphRow), PUP_AuraClr~&(gphLA)
                                END IF
                            NEXT gphRow
                        NEXT gphL
                    END IF
                END IF
            END IF
        END IF
    NEXT gphI
End Sub

' Over the scene (#510): a see-through pink square round each power-up, pup_look_frame_px pixels
' thick at alpha pup_look_frame_alpha_lo..hi, turning once every pup_look_spin_frames and swelling
' and shrinking with its pulse, never smaller than about pup_look_frame_min pixels so a far one
' still reads as a pickup, with a white glint twinkling at one corner. Full strength until it is pup_look_fade_near from the ship. Both run off
' tt, which counts frames, and each slot is out of step. No enemy is drawn with either.
Sub GS_PLAYING_PupFrames
    Dim gpfI As Integer, gpfOk As Integer, gpfOk2 As Integer, gpfA As Integer, gpfW As Integer, gpfK As Integer
    Dim gpfL As Integer, gpfN As Integer, gpfG As Integer
    Dim gpfSX As Single, gpfSY As Single, gpfEX As Single, gpfEY As Single, gpfR As Single, gpfP As Single, gpfFade As Single, gpfY As Single
    Dim gpfAng As Single, gpfRL As Single, gpfCX(0 To 4) As Single, gpfCY(0 To 4) As Single
    _DEST backBuffer
    gpfN = INT(pupFramePx * 2 + 0.5)
    FOR gpfI = 1 TO MAX_POWERUPS
        IF powerups(gpfI).active THEN
            IF powerups(gpfI).px > cam.POS.x + 1 THEN
                gpfY = powerups(gpfI).py + PUP_Bob!(tt, gpfI)
                COMBAT_Project powerups(gpfI).px, gpfY, powerups(gpfI).pz, gpfSX, gpfSY, gpfOk
                COMBAT_Project powerups(gpfI).px, gpfY + 1.1, powerups(gpfI).pz, gpfEX, gpfEY, gpfOk2
                IF gpfOk AND gpfOk2 THEN
                    gpfP = PUP_Pulse!(tt, gpfI)
                    gpfR = PUP_FrameR!(ABS(gpfSY - gpfEY), gpfP)
                    gpfFade = PUP_Fade!(powerups(gpfI).px - player.px)
                    IF gpfR < 120 AND gpfFade > 0 THEN
                        gpfA = PUP_FrameAlpha%(gpfP, gpfFade)
                        gpfAng = PUP_FrameAng!(tt, gpfI)
                        ' corner radius steps of 0.7 px move each edge ~0.5 px, so the lines overlap into a solid band
                        FOR gpfL = 0 TO gpfN
                            gpfRL = gpfR + gpfL * 0.7
                            FOR gpfK = 0 TO 4
                                gpfCX(gpfK) = gpfSX + gpfRL * COS(gpfAng + gpfK * 1.5707963)
                                gpfCY(gpfK) = gpfSY + gpfRL * SIN(gpfAng + gpfK * 1.5707963)
                            NEXT gpfK
                            IF gpfL = gpfN THEN gpfW = gpfA \ 3 ELSE gpfW = gpfA
                            FOR gpfK = 0 TO 3
                                LINE (gpfCX(gpfK), gpfCY(gpfK))-(gpfCX(gpfK + 1), gpfCY(gpfK + 1)), PUP_AuraClr~&(gpfW)
                            NEXT gpfK
                        NEXT gpfL
                        gpfRL = gpfR + (gpfN - 1) * 0.35
                        gpfCX(0) = gpfSX + gpfRL * COS(gpfAng) : gpfCY(0) = gpfSY + gpfRL * SIN(gpfAng)
                        gpfW = INT(255 * gpfP * gpfP * gpfFade)
                        gpfG = 2 + INT(pupFramePx / 2)
                        LINE (gpfCX(0) - gpfG, gpfCY(0))-(gpfCX(0) + gpfG, gpfCY(0)), _RGBA32(255, 255, 255, gpfW)
                        LINE (gpfCX(0), gpfCY(0) - gpfG)-(gpfCX(0), gpfCY(0) + gpfG), _RGBA32(255, 255, 255, gpfW)
                    END IF
                END IF
            END IF
        END IF
    NEXT gpfI
End Sub

' The 1UP's glyph (#378): it has no model, so the HUD's ship icon (UI_ShipIcon) sits where a model
' would, inside the kind's usual halo and frame (GS_PLAYING_PupHalos, GS_PLAYING_PupFrames), once it
' is near enough for the icon to fit.
Sub GS_PLAYING_PupGlyphs
    Dim gpgyI As Integer, gpgyOk As Integer, gpgyOk2 As Integer, gpgyY As Single
    Dim gpgySX As Single, gpgySY As Single, gpgyEX As Single, gpgyEY As Single
    _DEST backBuffer
    FOR gpgyI = 1 TO MAX_POWERUPS
        IF powerups(gpgyI).active AND powerups(gpgyI).meshIdx = MESH_PUP_ONEUP THEN
            IF powerups(gpgyI).px > cam.POS.x + 1 THEN
                gpgyY = powerups(gpgyI).py + PUP_Bob!(tt, gpgyI)
                COMBAT_Project powerups(gpgyI).px, gpgyY, powerups(gpgyI).pz, gpgySX, gpgySY, gpgyOk
                COMBAT_Project powerups(gpgyI).px, gpgyY + 1.1, powerups(gpgyI).pz, gpgyEX, gpgyEY, gpgyOk2
                IF gpgyOk AND gpgyOk2 THEN
                    IF ABS(gpgySY - gpgyEY) >= UI_SHIP_H * 0.6 THEN UI_ShipIcon INT(gpgySX) - UI_SHIP_W \ 2, INT(gpgySY) - UI_SHIP_H \ 2, -1, 255
                END IF
            END IF
        END IF
    NEXT gpgyI
End Sub

' --pup-dev (#510): K switches the pickup sound between the new chime and the old UI chime and
' plays it; Y moves to the next kind and plays it; P puts one of that kind in the ship's path, as
' far ahead as a wave's power-ups start (no RNG draw). P does nothing in play otherwise.
Sub GS_PLAYING_PupDev
    STATIC gpdHeldK AS INTEGER, gpdHeldY AS INTEGER, gpdHeldP AS INTEGER, gpdKind AS INTEGER
    Dim gpdDown As Integer, gpdSlot As Integer, gpdX As Single, gpdY As Single, gpdZ As Single
    IF cliPupDev = 0 THEN EXIT SUB
    IF gpdKind < 1 THEN gpdKind = PUP_SHIELD
    gpdDown = KEY_Down%(107) OR KEY_Down%(75)
    IF gpdDown AND gpdHeldK = 0 THEN
        pupSfxOld = NOT pupSfxOld
        IF pupSfxOld THEN SND_Pup ELSE SND_PupChime gpdKind
    END IF
    gpdHeldK = gpdDown
    gpdDown = KEY_Down%(121) OR KEY_Down%(89)
    IF gpdDown AND gpdHeldY = 0 THEN
        gpdKind = gpdKind MOD PUP_ALL_KINDS + 1
        IF pupSfxOld THEN SND_Pup ELSE SND_PupChime gpdKind
    END IF
    gpdHeldY = gpdDown
    gpdDown = KEY_Down%(112) OR KEY_Down%(80)
    IF gpdDown AND gpdHeldP = 0 THEN
        gpdSlot = WAVE_PupFree%
        IF gpdSlot > 0 THEN
            gpdX = player.px + pupSpawnX : gpdY = player.py : gpdZ = player.pz
            WAVE_PupPlace gpdSlot, gpdKind, gpdX, gpdY, gpdZ
        END IF
    END IF
    gpdHeldP = gpdDown
    pupDevKind = gpdKind
End Sub

Sub GS_PLAYING_PupDevDraw
    Dim gpdTxt As String
    IF cliPupDev = 0 THEN EXIT SUB
    IF pupSfxOld THEN gpdTxt = "SFX OLD" ELSE gpdTxt = "SFX NEW"
    gpdTxt = gpdTxt + " " + UCASE$(PUP_KindName$(pupDevKind)) + " K:A/B Y:KIND P:SPAWN"
    _DEST backBuffer
    FONT_PrintAlpha fontPalette(11), backBuffer, gpdTxt, 4, scrH - 28, 220
End Sub

' Over the scene: a crossing reticle where each power-up will pass the ship (the last
' pup_marker_frames frames, closing in to the grab radius; in the kind's colour tinted toward the
' pink and dimmed by pup_look_reticle_*, so it backs up the power-up's own frame rather than
' outshining it), and an edge arrow in the kind's colour for one off-screen.
Sub GS_PLAYING_PupMarks
    Dim gpmI As Integer, gpmKind As Integer, gpmOk As Integer, gpmOk2 As Integer, gpmA As Integer
    Dim gpmDX As Single, gpmFr As Single, gpmF As Single, gpmR As Single
    Dim gpmSX As Single, gpmSY As Single, gpmEX As Single, gpmEY As Single, gpmPx As Single
    Dim gpmUX As Single, gpmUY As Single, gpmLen As Single, gpmT As Single, gpmT2 As Single
    Dim gpmKC As _Unsigned Long
    IF gameState <> GS_PLAYING THEN EXIT SUB
    _DEST backBuffer
    FOR gpmI = 1 TO MAX_POWERUPS
        IF powerups(gpmI).active THEN
            gpmKind = WAVE_PupKind%(powerups(gpmI).meshIdx)
            gpmKC = GS_PLAYING_PupClr&(gpmKind, 255)
            gpmDX = powerups(gpmI).px - player.px
            gpmFr = gpmDX / pupSpeed
            IF gpmDX > -pupGrabDX AND gpmFr <= pupMarkerFrames AND pupMarkerFrames > 0 THEN
                gpmF = gpmFr / pupMarkerFrames
                IF gpmF < 0 THEN gpmF = 0
                gpmR = pupGrabR * (1 + 0.3 * gpmF)
                COMBAT_Project player.px, powerups(gpmI).py, powerups(gpmI).pz, gpmSX, gpmSY, gpmOk
                COMBAT_Project player.px, powerups(gpmI).py + gpmR, powerups(gpmI).pz, gpmEX, gpmEY, gpmOk2
                IF gpmOk AND gpmOk2 THEN
                    gpmPx = ABS(gpmSY - gpmEY)
                    IF gpmPx >= 2 AND gpmPx < 300 THEN
                        gpmA = 60 + INT(160 * (1 - gpmF))
                        CIRCLE (gpmSX, gpmSY), gpmPx, PUP_RetClr~&(gpmKC, gpmA)
                        CIRCLE (gpmSX, gpmSY), gpmPx + 1, PUP_RetClr~&(gpmKC, gpmA \ 3)
                        LINE (gpmSX - gpmPx - 3, gpmSY)-(gpmSX - gpmPx + 2, gpmSY), PUP_RetClr~&(gpmKC, gpmA)
                        LINE (gpmSX + gpmPx - 2, gpmSY)-(gpmSX + gpmPx + 3, gpmSY), PUP_RetClr~&(gpmKC, gpmA)
                        LINE (gpmSX, gpmSY - gpmPx - 3)-(gpmSX, gpmSY - gpmPx + 2), PUP_RetClr~&(gpmKC, gpmA)
                        LINE (gpmSX, gpmSY + gpmPx - 2)-(gpmSX, gpmSY + gpmPx + 3), PUP_RetClr~&(gpmKC, gpmA)
                    END IF
                END IF
            END IF
            IF gpmDX > -pupGrabDX THEN
                COMBAT_Project powerups(gpmI).px, powerups(gpmI).py, powerups(gpmI).pz, gpmSX, gpmSY, gpmOk
                IF gpmOk THEN
                    IF gpmSX < 0 OR gpmSX >= scrW OR gpmSY < 0 OR gpmSY >= scrH THEN
                        gpmUX = gpmSX - scrW / 2 : gpmUY = gpmSY - scrH / 2
                        gpmLen = SQR(gpmUX * gpmUX + gpmUY * gpmUY)
                        IF gpmLen > 0.001 THEN
                            gpmUX = gpmUX / gpmLen : gpmUY = gpmUY / gpmLen
                            gpmT = 1E+09 : gpmT2 = 1E+09
                            IF ABS(gpmUX) > 0.001 THEN gpmT = (scrW / 2 - 12) / ABS(gpmUX)
                            IF ABS(gpmUY) > 0.001 THEN gpmT2 = (scrH / 2 - 12) / ABS(gpmUY)
                            IF gpmT2 < gpmT THEN gpmT = gpmT2
                            gpmEX = scrW / 2 + gpmUX * gpmT : gpmEY = scrH / 2 + gpmUY * gpmT
                            gpmA = 150 + INT(100 * (0.5 + 0.5 * SIN(tt * 10)))
                            COMBAT_Chevron gpmEX - gpmUX * 8, gpmEY - gpmUY * 8, gpmUX, gpmUY, 0, GS_PLAYING_PupClr&(gpmKind, gpmA)
                            COMBAT_Chevron gpmEX - gpmUX * 8, gpmEY - gpmUY * 8, gpmUX, gpmUY, -4, GS_PLAYING_PupClr&(gpmKind, gpmA \ 2)
                        END IF
                    END IF
                END IF
            END IF
        END IF
    NEXT gpmI
End Sub

' The ABORT MISSION dialog over whatever is on backBuffer: playing, planet, cinematic, the dock and crawls in a run.
' Rows: pauselogic.bas (PAUSE_Input% runs the input).
Sub PAUSE_Draw
    ' prompt column, sized to the widest prompt for the device last used
    Dim gspY0 As Integer, gspPx As Integer, gspKW As Integer, gspKi As Integer, gspRy As Integer, gspDev As Integer, gspPal As Integer
    Dim gspK(0 TO 4) As String, gspL(0 TO 4) As String, gspPals(0 TO 4) As Integer
    gspK(0) = UI_Tok$("Y", 0)
    gspK(1) = UI_Tok$("C", E3D_ACT_ROLL)
    gspK(2) = UI_Tok$("K", E3D_ACT_NOVA)
    gspK(3) = UI_Tok$("S", 0)
    gspK(4) = UI_Tok$("ESC", E3D_ACT_BACK)
    gspL(0) = "CONFIRM RETREAT" : gspL(1) = "CONTROLS" : gspL(2) = "REMAP CONTROLS" : gspL(3) = "SETTINGS" : gspL(4) = "CANCEL"
    gspPals(0) = 14 : gspPals(1) = 9 : gspPals(2) = 9 : gspPals(3) = 9 : gspPals(4) = 8
    gspDev = INP_LastDevice%
    gspKW = 0
    FOR gspKi = 0 TO 4
        IF UI_PromptsW%(gspK(gspKi), gspDev) > gspKW THEN gspKW = UI_PromptsW%(gspK(gspKi), gspDev)
    NEXT gspKi
    gspKW = gspKW + 2 * FONT_CHAR_W
    gspPx = (scrW - gspKW - 15 * FONT_CHAR_W) \ 2
    _DEST backBuffer
    gspY0 = UI_DrawDialog%(UI_DLG_HALF_L, 5, 18, 0, "ABORT MISSION")
    FOR gspKi = 0 TO 4
        gspRy = gspY0 + gspKi * 18
        gspPal = gspPals(gspKi)
        IF gspKi = pauseSel THEN
            UI_MenuRow scrW\2 - 101, scrW\2 + 101, gspRy
            gspPal = 15
        END IF
        UI_PromptsAt gspK(gspKi), gspDev, gspPx, gspRy, gspPal, 255, 0
        FONT_PrintAlpha fontPalette(gspPal), backBuffer, gspL(gspKi), gspPx + gspKW, gspRy, 255
    NEXT gspKi
    _DEST 0
    _PUTIMAGE , backBuffer, 0
End Sub

' --pilot-dev (#539) in open flight: aims at the boss, else the nearest enemy ahead, steering only
' on the profile's steering frames (PLAYER_PilotKeys%); with nothing to aim at (the asteroid field,
' between waves, the approach beat) the input script's keys stand.
Sub GS_PLAYING_Pilot
    Dim gppI As Integer, gppBest As Single, gppDY As Single, gppDZ As Single, gppHave As Integer, gppK As Integer
    If cliPilot = "" Or gameState <> GS_PLAYING Or levelType = LEVEL_SLINGSHOT Or slgLeadF > 0 Then Exit Sub
    If boss.active Then
        gppDY = boss.py - player.py : gppDZ = boss.pz - player.pz : gppHave = -1
        ' a charge (#432): once the profile has reacted, it dodges instead of aiming (PLAYER_PilotDodge%)
        If bossAiNew And (bsnChSt = BSN_CH_WIND Or bsnChSt = BSN_CH_LUNGE) Then
            gppK = PLAYER_PilotDodge%(cliPilot, bsnChF, gppDY)
            If gppK <> 0 Then
                held(E3D_KEY_UP) = ((gppK And 1) <> 0) : held(E3D_KEY_DOWN) = ((gppK And 2) <> 0)
                held(E3D_KEY_LEFT) = 0 : held(E3D_KEY_RIGHT) = 0
                held(E3D_KEY_W) = 0 : held(E3D_KEY_S) = 0 : held(E3D_KEY_A) = 0 : held(E3D_KEY_D) = 0
                Exit Sub
            End If
        End If
    Else
        gppBest = 1E+30
        For gppI = 1 To MAX_ENEMIES
            If enemies(gppI).active Then
                If enemies(gppI).px > player.px + 2 And enemies(gppI).px - player.px < gppBest Then
                    gppBest = enemies(gppI).px - player.px
                    gppDY = enemies(gppI).py - player.py : gppDZ = enemies(gppI).pz - player.pz : gppHave = -1
                End If
            End If
        Next gppI
    End If
    If gppHave = 0 Then Exit Sub
    gppK = PLAYER_PilotKeys%(cliPilot, gameFrame, gppDY, gppDZ)
    held(E3D_KEY_UP) = ((gppK And 1) <> 0) : held(E3D_KEY_DOWN) = ((gppK And 2) <> 0)
    held(E3D_KEY_LEFT) = ((gppK And 4) <> 0) : held(E3D_KEY_RIGHT) = ((gppK And 8) <> 0)
    held(E3D_KEY_W) = 0 : held(E3D_KEY_S) = 0 : held(E3D_KEY_A) = 0 : held(E3D_KEY_D) = 0
End Sub
