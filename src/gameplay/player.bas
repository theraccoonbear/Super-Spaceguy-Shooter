' player.bas — velocity-based flight physics and ship-oriented camera
'
' PLAYER_Update    : call once per frame in the game logic section (before fire/spawning)
' PLAYER_CamUpdate : call once per frame in the render section (before scene draw)
'
' Reads:  held(), gameState, fuelStranded, cinPhase, player, cam, projMat
' Writes: player, playerVY, playerVZ, isManeuver,
'         camF.lagY, camF.lagZ, camF.fwdY, camF.fwdZ, cam, viewMat, vpMat
'
' Local variable prefix: plr* (physics)  plc* (camera)

Const PLAYER_ACCEL     = 0.14    ' velocity lerp rate (controls both accel and drag)
Const PLAYER_MAX_VEL   = 0.12    ' max lateral velocity per frame at level 0 (thrusters raise shipMaxVel)
Const ATTITUDE_LERP    = 0.09    ' ship tilt/roll settle rate
Const LASER_COST       = 5.0     ' laser energy drained per shot (%)
Const AIM_ASSIST       = 0.30    ' fraction of aim error corrected toward nearest enemy in cone
Const FUEL_DRAIN       = 0.0185  ' base drain per frame (~90 sec at 60fps)
Const FUEL_DRAIN_BOOST = 0.006   ' extra drain per frame when thrusting
Const BULLET_TRAIL_LEN = 2.0     ' world-unit length of bolt body (rear to tip along nose)
Const TWIN_GAP         = 0.35    ' sideways offset of the outer shots (twin cannons / spread shot)
Const DMG_COLLISION    = 17      ' shield damage from collision
Const DMG_ASTEROID     = 100     ' asteroid collision: always fatal
Const DMG_LASER        = 5       ' shield damage from enemy bullet
Const SHAKE_COLLISION  = 7       ' shakeTimer on collision
Const FLASH_COLLISION  = 4       ' flashTimer on collision
Const SHAKE_LASER      = 2       ' shakeTimer on laser hit
Const FLASH_LASER      = 1       ' flashTimer on laser hit

' One frame of open flight's fuel burn (the per-phase tally, #539): FUEL_DRAIN, plus FUEL_DRAIN_BOOST while
' manoeuvring, at the difficulty level's fuel_burn. playing.bas burns the same two amounts.
Function PLAYER_FuelBurn! (plfbBoost As Integer)
    If plfbBoost Then PLAYER_FuelBurn! = (FUEL_DRAIN + FUEL_DRAIN_BOOST) * dlvFFuelBurn Else PLAYER_FuelBurn! = FUEL_DRAIN * dlvFFuelBurn
End Function

' The --pilot-dev pilot in open flight (#539): the arrow keys, as bits (1 up, 2 down, 4 left,
' 8 right), that steer the ship toward a target dy, dz away (the enemy it aims at), held only on
' the profile's steering frames (frame mod period < on): clean 4 of every 200, average 12 of
' every 100, sloppy 15 of every 60, so its manoeuvring share follows the profile. Within 0.3 of
' the target on an axis, that axis is left alone. An unknown profile holds nothing.
Function PLAYER_PilotKeys% (plpkProf As String, plpkFrame As Long, plpkDY As Single, plpkDZ As Single)
    Dim plpkOn As Long, plpkPer As Long, plpkK As Integer
    PLAYER_PilotKeys% = 0
    Select Case plpkProf
        Case "clean" : plpkOn = 4 : plpkPer = 200
        Case "average" : plpkOn = 12 : plpkPer = 100
        Case "sloppy" : plpkOn = 15 : plpkPer = 60
        Case Else : Exit Function
    End Select
    If (plpkFrame Mod plpkPer) >= plpkOn Then Exit Function
    If plpkDY > 0.3 Then plpkK = 1
    If plpkDY < -0.3 Then plpkK = 2
    If plpkDZ > 0.3 Then plpkK = plpkK Or 8
    If plpkDZ < -0.3 Then plpkK = plpkK Or 4
    PLAYER_PilotKeys% = plpkK
End Function

' The --pilot-dev pilot against a boss's charge (#432): the arrow keys (bits as above) that dodge it,
' held once the pilot has reacted, plpdSince frames after the wind-up began, until the lunge ends:
' clean reacts after 20 frames, average after 55 (around the launch, so it sometimes is caught),
' sloppy never. It moves off the boss's line up or down, away from the boss (up when level).
Function PLAYER_PilotDodge% (plpdProf As String, plpdSince As Long, plpdDY As Single)
    Dim plpdReact As Long
    PLAYER_PilotDodge% = 0
    Select Case plpdProf
        Case "clean" : plpdReact = 20
        Case "average" : plpdReact = 55
        Case Else : Exit Function
    End Select
    If plpdSince < plpdReact Then Exit Function
    If plpdDY > 0.3 Then PLAYER_PilotDodge% = 2 Else PLAYER_PilotDodge% = 1
End Function

Sub PLAYER_Update(plrUp As Integer, plrDown As Integer, plrLeft As Integer, plrRight As Integer)
    Dim plrTgtVY As Single, plrTgtVZ As Single
    Dim plrTgtRx As Single, plrTgtRy As Single, plrTgtRz As Single
    Dim plrNorm As Single

    ' input -> target velocity
    plrTgtVY = 0 : plrTgtVZ = 0
    If gameState = GS_PLAYING And Not fuelStranded Then
        If plrUp    Then plrTgtVY =  shipMaxVel
        If plrDown  Then plrTgtVY = -shipMaxVel
        If plrLeft  Then plrTgtVZ = -shipMaxVel
        If plrRight Then plrTgtVZ =  shipMaxVel
    End If

    ' lerp velocity toward target (PLAYER_ACCEL drives both accel and drag)
    playerVY = playerVY + (plrTgtVY - playerVY) * PLAYER_ACCEL
    playerVZ = playerVZ + (plrTgtVZ - playerVZ) * PLAYER_ACCEL

    ' update position from velocity
    If gameState = GS_PLAYING And Not fuelStranded Then
        player.py = player.py + playerVY
        player.pz = player.pz + playerVZ
    End If
    ' evasive roll (#268): a sideways dash, untouchable while it lasts
    If rollTimer > 0 And gameState = GS_PLAYING Then player.pz = player.pz + rollDir * rollSpeed

    ' isManeuver: ship is meaningfully in motion (drives fuel drain + thruster FX)
    If Abs(playerVY) > 0.005 Or Abs(playerVZ) > 0.005 Then
        isManeuver = -1
    Else
        isManeuver = 0
    End If

    ' attitude: derived from velocity direction, not raw key state
    plrTgtRx = 0 : plrTgtRy = 0 : plrTgtRz = 0
    If gameState = GS_CINEMATIC Then
        plrTgtRx =  32 * cinPhase
        plrTgtRy = -12 * cinPhase
    ElseIf Not fuelStranded Then
        plrNorm = shipMaxVel
        plrTgtRx =  (playerVZ / plrNorm) * 22   ' bank into left/right
        plrTgtRy = -(playerVZ / plrNorm) * 7    ' yaw nudge
        plrTgtRz =  (playerVY / plrNorm) * 15   ' pitch up/down
    End If
    player.rx = player.rx + (plrTgtRx - player.rx) * ATTITUDE_LERP
    player.ry = player.ry + (plrTgtRy - player.ry) * ATTITUDE_LERP
    player.rz = player.rz + (plrTgtRz - player.rz) * ATTITUDE_LERP
    If rollTimer > 0 Then
        player.rx = plrTgtRx + rollDir * 360.0 * (rollFrames - rollTimer) / rollFrames
    ElseIf player.rx > 180 Then
        player.rx = player.rx - 360
    ElseIf player.rx < -180 Then
        player.rx = player.rx + 360
    End If
End Sub

Sub PLAYER_Fire
    Dim plfI As Integer, plfAaI As Integer, plfK As Integer, plfFired As Integer
    Dim plfRx As Single, plfRy As Single, plfRz As Single
    Dim plfNx As Single, plfNy As Single, plfNz As Single
    Dim plfPX As Single, plfPY As Single, plfPZ As Single
    Dim plfOff As Single, plfSp As Single, plfSide As Integer
    Dim plfAaDX As Single, plfAaDY As Single, plfAaDZ As Single, plfAaDist As Single
    Dim plfAaBest As Single, plfAaNY As Single, plfAaNZ As Single

    If gameState <> GS_PLAYING Then Exit Sub
    If held(E3D_KEY_SPACE) = 0 Then TELEM_NoteFire 0 : Exit Sub
    If fireTimer > 0 Then TELEM_NoteFire 1 : Exit Sub
    If laserEnergy < LASER_COST Then TELEM_NoteFire 2 : Exit Sub
    TELEM_NoteFire 3

    plfRx = player.rx * _PI / 180.0
    plfRy = player.ry * _PI / 180.0
    plfRz = player.rz * _PI / 180.0
    plfNx = COS(plfRz) * COS(plfRy)
    plfNy = COS(plfRx)*SIN(plfRz)*COS(plfRy) + SIN(plfRx)*SIN(plfRy)
    plfNz = SIN(plfRx)*SIN(plfRz)*COS(plfRy) - COS(plfRx)*SIN(plfRy)
    plfPX = player.px + plfNx * (BULLET_TRAIL_LEN + 1.0)
    plfPY = player.py + plfNy * (BULLET_TRAIL_LEN + 1.0)
    plfPZ = player.pz + plfNz * (BULLET_TRAIL_LEN + 1.0)
    ' aim assist: nudge toward nearest enemy OR the boss within ~20 deg forward cone.
    ' The boss is a separate BossObj, not a member of enemies() -- checked here the
    ' same way so it isn't silently exempt from the only mechanism that makes shots
    ' land reliably (bullet direction otherwise comes from player.rx/ry/rz, a small,
    ' velocity-derived cosmetic tilt that decays to zero the moment you stop
    ' accelerating, not a real aim direction).
    plfAaBest = 1e9
    For plfAaI = 1 To MAX_ENEMIES
        If enemies(plfAaI).active Then
            plfAaDX = enemies(plfAaI).px - player.px
            plfAaDY = enemies(plfAaI).py - player.py
            plfAaDZ = enemies(plfAaI).pz - player.pz
            plfAaDist = SQR(plfAaDX*plfAaDX + plfAaDY*plfAaDY + plfAaDZ*plfAaDZ)
            If plfAaDist > 0.1 And plfAaDX > 0 Then
                If (plfAaDX / plfAaDist) > 0.94 Then  ' cos(20°) ≈ 0.94
                    If plfAaDist < plfAaBest Then
                        plfAaBest = plfAaDist
                        plfAaNY = plfAaDY / plfAaDist
                        plfAaNZ = plfAaDZ / plfAaDist
                    End If
                End If
            End If
        End If
    Next plfAaI
    If boss.active Then
        plfAaDX = boss.px - player.px
        plfAaDY = boss.py - player.py
        plfAaDZ = boss.pz - player.pz
        plfAaDist = SQR(plfAaDX*plfAaDX + plfAaDY*plfAaDY + plfAaDZ*plfAaDZ)
        If plfAaDist > 0.1 And plfAaDX > 0 Then
            If (plfAaDX / plfAaDist) > 0.94 Then  ' cos(20°) ≈ 0.94
                If plfAaDist < plfAaBest Then
                    plfAaBest = plfAaDist
                    plfAaNY = plfAaDY / plfAaDist
                    plfAaNZ = plfAaDZ / plfAaDist
                End If
            End If
        End If
    End If
    If plfAaBest < 1e9 Then
        plfNy = plfNy + (plfAaNY - plfNy) * AIM_ASSIST
        plfNz = plfNz + (plfAaNZ - plfNz) * AIM_ASSIST
    End If

    plfFired = 0
    ' gunShots (#268): 1 = one shot, 2 = a parallel pair, 3 = centre plus two angled out by gunSpread
    For plfK = 1 To gunShots
        plfSide = 0
        If gunShots = 2 Then plfSide = plfK * 2 - 3
        If gunShots >= 3 Then
            If plfK = 2 Then plfSide = -1
            If plfK = 3 Then plfSide = 1
        End If
        plfOff = plfSide * TWIN_GAP
        plfSp = 0
        If gunShots >= 3 Then plfSp = plfSide * gunSpread
        plfI = PLAYER_BulletSlot%
        bullets(plfI).active  = -1
        bullets(plfI).meshIdx = MESH_BULLET
        bullets(plfI).px = plfPX
        bullets(plfI).py = plfPY
        bullets(plfI).pz = plfPZ + plfOff
        bullets(plfI).vx   = plfNx * BULLET_SPEED
        bullets(plfI).vy   = plfNy * BULLET_SPEED
        bullets(plfI).vz   = (plfNz + plfSp) * BULLET_SPEED
        bullets(plfI).life = BULLET_RANGE / BULLET_SPEED
        bullets(plfI).scl  = 1.0
        telemShotsFired = telemShotsFired + 1
        plfFired = -1
    Next plfK
    If plfFired Then
        fireTimer   = fireCool
        laserEnergy = laserEnergy - LASER_COST
        SND_Shoot
    End If
End Sub

' A bullet slot for a new shot: the first free one, else the one with the least life left,
' so a full pool recycles the oldest shot instead of the gun going silent.
Function PLAYER_BulletSlot%
    Dim plbI As Integer, plbBest As Integer
    plbBest = 1
    For plbI = 1 To MAX_BULLETS
        If bullets(plbI).active = 0 Then PLAYER_BulletSlot% = plbI : Exit Function
        If bullets(plbI).life < bullets(plbBest).life Then plbBest = plbI
    Next plbI
    PLAYER_BulletSlot% = plbBest
End Function


Sub PLAYER_CamUpdate
    Dim plcFwdTgtY As Single, plcFwdTgtZ As Single

    ' positional lag: camera position tracks player Y/Z with smoothing
    If gameState <> GS_CINEMATIC Then
        camF.lagY = camF.lagY + (player.py - camF.lagY) * CAM_LAG_RATE
        camF.lagZ = camF.lagZ + (player.pz - camF.lagZ) * CAM_LAG_RATE
    End If

    ' orientation lag: smooth forward direction from velocity (slower than position lag)
    plcFwdTgtY = playerVY / PLAYER_MAX_VEL
    plcFwdTgtZ = playerVZ / PLAYER_MAX_VEL
    camF.fwdY = camF.fwdY + (plcFwdTgtY - camF.fwdY) * CAM_FWD_RATE
    camF.fwdZ = camF.fwdZ + (plcFwdTgtZ - camF.fwdZ) * CAM_FWD_RATE

    ' cam.POS and cam.target are set in sss.bas after this call — nested UDT field
    ' writes from included-file Subs don't update the global, same as UDT array gotcha.
End Sub

' The chase camera's position and target from the follow state (camF) and the ship, outside the
' cinematic and the orbit view.
Sub PLAYER_CamPose (plpX As Single, plpY As Single, plpZ As Single, plpTX As Single, plpTY As Single, plpTZ As Single)
    plpX = player.px - CAM_CHASE_X
    plpY = camF.lagY + CAM_CHASE_Y - camF.fwdY * CAM_FWD_SCALE
    plpZ = camF.lagZ - camF.fwdZ * CAM_FWD_SCALE
    plpTX = player.px + CAM_LEAD_X
    plpTY = player.py + camF.fwdY * CAM_LEAD_X
    plpTZ = player.pz + camF.fwdZ * CAM_LEAD_X
End Sub

' The tutorial run cannot be failed: shields and fuel stay full, and it is never stranded.
' Separate from --god (godMode), which also refills the laser and must keep working unchanged.
Sub PLAYER_TutorialGuard
    If tutorialRun = 0 Then Exit Sub
    lives = shieldMax : fuelLevel = fuelMax : fuelStranded = 0
End Sub

Sub PLAYER_TakeDamage(ptDmg As Integer, ptShake As Integer, ptFlash As Integer)
    If gameState <> GS_PLAYING Then Exit Sub
    If deathTimer > 0 Then Exit Sub  ' a second lethal hit in the same frame would cost another ship and re-run the death path
    If rollTimer > 0 Then TELEM_NoteDodge : Exit Sub   ' evasive roll: untouchable for its length (#268)
    noHitFrames = 0
    lives = lives - ptDmg
    fxShakeTimer = ptShake : fxFlashTimer = ptFlash
    SND_Hit
    TELEM_PlayerDamaged
    ' --god refills shields once per frame in playing.bas, which a big hit (an asteroid)
    ' or a burst of hits within one frame could still outrun
    If godMode Or tutorialRun Then lives = shieldMax
    TELEM_BossDamage ptDmg, (lives <= 0)
    If lives <= 0 Then
        shipLives = shipLives - 1
        SND_Death
        fxShakeTimer = 20 : fxFlashTimer = 14
        XP_Spawn xpIdPlayer, player.px, player.py, player.pz, 0, playerVY, playerVZ, 1
        deathTimer = 120
        If shipLives <= 0 Then
            gameOver = -1
            TELEM_PlayerDeath
            CR_CashOut   ' leftover credits become score before the high score and the score POST
            telemExitReason = "death"
            TELEM_SessionEnd
            seqRunActive = 0
        Else
            PLAYER_NewShip
        End If
    End If
End Sub

' The next ship (#497): full shields and a full tank; credits, upgrades, score, laser and nova
' carry over. A death in flight and a ship burned at the dock both call it.
Sub PLAYER_NewShip
    lives = shieldMax : fuelLevel = fuelMax : fuelStranded = 0
End Sub

' Collisions (ships, the boss, asteroids): hull armour cuts the damage (#268)
Sub PLAYER_TakeHit(pthDmg As Integer, pthShake As Integer, pthFlash As Integer)
    Dim pthLeft As Integer
    pthLeft = UPG_ArmourDmg%(pthDmg)
    If gameState = GS_PLAYING And deathTimer = 0 And rollTimer = 0 Then TELEM_NoteArmour pthDmg - pthLeft
    PLAYER_TakeDamage pthLeft, pthShake, pthFlash
End Sub
