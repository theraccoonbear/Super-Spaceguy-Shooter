' wave.bas — per-frame difficulty scaling and enemy/asteroid/powerup spawning
'
' Call WAVE_Spawn once per frame from the main game loop.
' It handles the difficulty ramp, formation wave selection, and all object placement.
' All persistent state is DIM SHARED in sss.bas.
'
' Local variable prefix: wv*  (QB64-PE hoists Sub locals to module scope;
' all names must be unique across the compilation unit.)

Const SPAWN_SPREAD_Y      = 18     ' ±Y spawn spread
Const SPAWN_SPREAD_Z      = 22     ' ±Z spawn spread
Const DIFF_SPEED_SCALE    = 0.6    ' how much difficulty boosts enemy speed
Const EFIRE_INIT_MIN      = 2.5    ' enemy initial fire timer min (seconds)
Const EFIRE_INIT_VAR      = 2.0    ' enemy initial fire timer variance
Const ASTFIELD_INTERVAL   = 1.8    ' tt-ticks between asteroid patterns
Const ASTFIELD_LIFE       = 220    ' frames each asteroid lives; long enough to cross from far spawn

Sub WAVE_Spawn
    Dim wvOK       As Integer
    Dim wvCount    As Integer, wvMember As Integer
    Dim wvType     As Integer
    Dim wvRoll       As Single
    Dim wvCX As Single, wvCY As Single, wvCZ As Single, wvVX As Single
    Dim wvDX(0 To 4) As Single, wvDY(0 To 4) As Single, wvDZ(0 To 4) As Single
    Dim wvI As Integer
    Dim wvPK As Integer, wvPX As Single, wvPY As Single, wvPZ As Single
    Dim wvTypeName As String
    Dim wvAstProg As Single, wvAstInterval As Single, wvAstElapsed As Single

    diffTime  = diffTime + 0.025
    diffScale = diffTime / DIFF_RAMP_DURATION
    If diffScale > 1.0 Then diffScale = 1.0

    If levelType = LEVEL_SLINGSHOT Then SLINGSHOT_Spawn : Exit Sub   ' the moon slingshot: its own debris, no enemies (#356)

    ' --- asteroid field level: pattern-based spawning, no enemies ---
    If levelType = LEVEL_ASTEROID Then
        Dim wvAstDur As Single
        If settingNerf Then wvAstDur = ASTFIELD_DURATION * NERF_FACTOR Else wvAstDur = ASTFIELD_DURATION
        If tt - astFieldStart >= wvAstDur And gameState = GS_PLAYING Then
            Dim wvFuelBonus As Long
            wvFuelBonus = INT(fuelLevel * 5)
            If wvFuelBonus > 0 Then
                score = score + wvFuelBonus
                scorePopVal = wvFuelBonus
                scorePopTimer = 45
                scorePopY = scrH * 0.4
            End If
            CR_Add crAstSurvive
            SEQ_Advance   ' -> SEQ_ARRIVE: sets GS_PLANET, planet indices, music
        End If
        wvAstElapsed = tt - astFieldStart
        If wvAstElapsed < 3.0 And settingNerf = 0 Then
            spawnTimer = 0  ' hold — empty space (normal mode only)
        ElseIf wvAstElapsed < 12.0 And settingNerf = 0 Then
            ' approach phase (normal): spawn far so asteroids appear as distant 2D blobs
            If spawnTimer > 3.5 * dlvFAstInterval And gameState = GS_PLAYING Then
                spawnTimer = 0
                astSpawnXBias = 200.0 * (1.0 - (wvAstElapsed - 3.0) / 9.0)
                WAVE_SpawnAsteroidField
                astSpawnXBias = 0.0
            End If
        ElseIf wvAstElapsed < 0.9 And settingNerf Then
            ' approach phase (nerf): brief blob lead-in at compressed interval
            If spawnTimer > 0.35 * dlvFAstInterval And gameState = GS_PLAYING Then
                spawnTimer = 0
                astSpawnXBias = 200.0 * (1.0 - wvAstElapsed / 0.9)
                WAVE_SpawnAsteroidField
                astSpawnXBias = 0.0
            End If
        Else
            ' main progressive density
            wvAstProg = WAVE_AstProg!
            wvAstInterval = 3.0
            If wvAstProg > 0.67 And wvAstProg <= 0.82 Then
                wvAstInterval = 3.0 - ((wvAstProg - 0.67) / 0.15) * 2.0
            ElseIf wvAstProg > 0.82 Then
                wvAstInterval = 1.0 + ((wvAstProg - 0.82) / 0.18) * 3.0
            End If
            If spawnTimer > wvAstInterval * dlvFAstInterval And gameState = GS_PLAYING Then
                spawnTimer = 0
                WAVE_SpawnAsteroidField
            End If
        End If
        Exit Sub
    End If

    wvOK = (gameState = GS_PLAYING And boss.active = 0 And boss.warnTimer = 0 And WVT_CanSpawn%(SEQ_StageCleared%))
    If spawnTimer > WVT_GapTicks!(waveStageN, diffScale, levelNum) And wvOK Then
        spawnTimer = 0

        TELEM_SafePoint  ' a wave spawn is a quiet moment to send pending telemetry (#561)
        If waveStageN = 0 Then ROS_Enter seqRoster, seqPrevRoster

        ' each wave is one formation type of the level's roster, never the previous wave's
        ' while another is left; the first wave of a level that introduces a type is that type
        If waveCount <= 0 Then
            If waveStageN = 0 And ROS_FirstDebut% >= 0 Then
                waveType = ROS_FirstDebut%
            Else
                wvRoll = RNG!(RNG_GAME)
                waveType = ROS_Pick%(wavePrev, eatDebutW, wvRoll)
            End If
            wavePrev  = waveType
            waveCount = 1
        End If

        wvType    = waveType
        waveCount = waveCount - 1

        ' per-type size and level threshold for 3rd member
        Select Case wvType
        Case 0 : wvCount = 1 : wvTypeName = "solo"
        Case 1 : wvCount = 2 : wvTypeName = "arrow"  : If levelNum >= 3 Then wvCount = 3
        Case 2 : wvCount = 2 : wvTypeName = "hline"  : If levelNum >= 2 Then wvCount = 3
        Case 3 : wvCount = 2 : wvTypeName = "vcol"   : If levelNum >= 3 Then wvCount = 3
        Case 4 : wvCount = 2 : wvTypeName = "pincer" : If levelNum >= 5 Then wvCount = 3 : wvDX(2) = 0 : wvDY(2) = 0 : wvDZ(2) = 0
        Case Else : wvCount = 2 : wvTypeName = "vwedge" : If levelNum >= 4 Then wvCount = 3
        End Select
        wvCount = WVT_WaveSize%(waveStageN, levelNum, wvCount)
        If debugMode Then DBG_Print "[wave] " + wvTypeName + "  n=" + LTrim$(Str$(wvCount)) + "  score=" + LTrim$(Str$(score))

        wvCX = player.px + WVT_DistMin!(waveStageN) + RNG!(RNG_GAME) * WVT_DistVar!(waveStageN)
        waveStageN = waveStageN + 1
        wvCY = player.py + (RNG!(RNG_GAME) * (SPAWN_SPREAD_Y * 2)) - SPAWN_SPREAD_Y
        wvCZ = player.pz + (RNG!(RNG_GAME) * (SPAWN_SPREAD_Z * 2)) - SPAWN_SPREAD_Z
        ' per-type speed: solo=slow, pincer/vwedge=fast
        Select Case wvType
        Case 0    : wvVX = -(0.06 + RNG!(RNG_GAME) * 0.04)
        Case 1    : wvVX = -(0.09 + RNG!(RNG_GAME) * 0.05)
        Case 2    : wvVX = -(0.07 + RNG!(RNG_GAME) * 0.04)
        Case 3    : wvVX = -(0.09 + RNG!(RNG_GAME) * 0.04)
        Case 4    : wvVX = -(0.13 + RNG!(RNG_GAME) * 0.05)
        Case Else : wvVX = -(0.14 + RNG!(RNG_GAME) * 0.06)
        End Select
        wvVX = wvVX * (1.0 + diffScale * DIFF_SPEED_SCALE) * dlvFEnemySpeed
        spawnFlashPX = wvCX : spawnFlashPY = wvCY : spawnFlashPZ = wvCZ
        spawnFlashTimer = 9

        Select Case wvType
        Case 0  ' solo
            wvDX(0) = 0 : wvDY(0) =  0 : wvDZ(0) =   0
        Case 1  ' arrow — tip leads, wings stagger back
            wvDX(0) = 0 : wvDY(0) =  0 : wvDZ(0) =   0
            wvDX(1) = 6 : wvDY(1) =  4 : wvDZ(1) =   7
            wvDX(2) = 6 : wvDY(2) = -4 : wvDZ(2) =  -7
        Case 2  ' horizontal line — sweeps across Z
            wvDX(0) = 0 : wvDY(0) =  0 : wvDZ(0) =  -8
            wvDX(1) = 0 : wvDY(1) =  0 : wvDZ(1) =   0
            wvDX(2) = 0 : wvDY(2) =  0 : wvDZ(2) =   8
        Case 3  ' vertical column — stacked in Y
            wvDX(0) = 0 : wvDY(0) = -9 : wvDZ(0) =   0
            wvDX(1) = 0 : wvDY(1) =  0 : wvDZ(1) =   0
            wvDX(2) = 0 : wvDY(2) =  9 : wvDZ(2) =   0
        Case 4  ' pincer — cross paths from opposite corners
            wvDX(0) = 0 : wvDY(0) =  12 : wvDZ(0) = -16
            wvDX(1) = 0 : wvDY(1) = -12 : wvDZ(1) =  16
        Case 5  ' V-wedge — tip arrives first, wings stagger back
            wvDX(0) = 0 : wvDY(0) =  0 : wvDZ(0) =   0
            wvDX(1) = 6 : wvDY(1) =  5 : wvDZ(1) =   9
            wvDX(2) = 6 : wvDY(2) = -5 : wvDZ(2) =  -9
        End Select

        For wvMember = 0 To wvCount - 1
            For wvI = 1 To MAX_ENEMIES
                If enemies(wvI).active = 0 Then
                    enemies(wvI).active  = -1
                    enemies(wvI).meshIdx = fTypeToMesh(wvType)
                    enemies(wvI).px = wvCX + wvDX(wvMember)
                    enemies(wvI).py = wvCY + wvDY(wvMember)
                    enemies(wvI).pz = wvCZ + wvDZ(wvMember)
                    enemies(wvI).vx = wvVX
                    enemies(wvI).vy = 0
                    enemies(wvI).vz = 0
                    enemies(wvI).dry = 0
                    enemies(wvI).scl = 0.9 + RNG!(RNG_GAME) * 0.4
                    enemies(wvI).strafeCool = ENEMY_STRAFE_COOL + Int(RNG!(RNG_GAME) * 60)
                    enemyFireTimer(wvI) = (EFIRE_INIT_MIN + RNG!(RNG_GAME) * EFIRE_INIT_VAR) * WVT_FireScale!(levelNum) * dlvFEnemyFire
                    Exit For
                End If
            Next wvI
        Next wvMember

        ' one asteroid per combat wave
        For wvI = 1 To MAX_ASTEROIDS
            If asteroids(wvI).active = 0 Then
                asteroids(wvI).active  = -1
                asteroids(wvI).px  = player.px + 45 + RNG!(RNG_GAME) * 20
                asteroids(wvI).py  = player.py + (RNG!(RNG_GAME) * 140) - 70
                asteroids(wvI).pz  = player.pz + (RNG!(RNG_GAME) * 180) - 90
                asteroids(wvI).vx         = -(0.04 + RNG!(RNG_GAME) * 0.05)
                asteroids(wvI).vy         = 0
                asteroids(wvI).vz         = 0
                asteroids(wvI).drx        = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(wvI).dry        = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(wvI).meshIdx = astShapeMesh(AST_ShapeFor%(asteroids(wvI).dry))
                asteroids(wvI).drz        = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(wvI).scl        = 0.7 + RNG!(RNG_GAME) * 0.9
                asteroids(wvI).life       = 0  ' combat: expire by px < -5 only
                asteroids(wvI).strafeCool = Int(RNG!(RNG_GAME) * 6)
                Exit For
            End If
        Next wvI

        ' power-up: pup_chance per wave, kind by pup_weights, in a lane the player can see and reach
        If RNG!(RNG_GAME) < pupChance Then
            wvI = WAVE_PupFree%
            If wvI > 0 Then
                wvPK = PUP_PickKind%(RNG!(RNG_GAME))
                wvPX = player.px + pupSpawnX + RNG!(RNG_GAME) * pupSpawnXVar
                wvPY = player.py + (RNG!(RNG_GAME) * 2 - 1) * pupSpreadY
                wvPZ = player.pz + (RNG!(RNG_GAME) * 2 - 1) * pupSpreadZ
                WAVE_PupPlace wvI, wvPK, wvPX, wvPY, wvPZ
            End If
        End If
    End If
End Sub

' The first free power-up slot, 0 when all MAX_POWERUPS are in play.
Function WAVE_PupFree%
    Dim wvpfI As Integer
    WAVE_PupFree% = 0
    For wvpfI = 1 To MAX_POWERUPS
        If powerups(wvpfI).active = 0 Then WAVE_PupFree% = wvpfI : Exit Function
    Next wvpfI
End Function

' Put a power-up of kind wvppKind in slot wvppI at (x, y, z), drifting toward the ship and spinning
' as its kind does. Draws nothing from an RNG: the caller picks kind and place.
Sub WAVE_PupPlace (wvppI As Integer, wvppKind As Integer, wvppX As Single, wvppY As Single, wvppZ As Single)
    powerups(wvppI).active  = -1
    powerups(wvppI).meshIdx = WAVE_PupMesh%(wvppKind)
    powerups(wvppI).px  = wvppX
    powerups(wvppI).py  = wvppY
    powerups(wvppI).pz  = wvppZ
    powerups(wvppI).vx  = -pupSpeed
    powerups(wvppI).rx  = 0 : powerups(wvppI).ry = 0 : powerups(wvppI).rz = 0
    powerups(wvppI).drx = 0 : powerups(wvppI).dry = 0 : powerups(wvppI).drz = 0
    If powerups(wvppI).meshIdx = MESH_PUP_POINTS Then
        powerups(wvppI).drx = 3.0
    Else
        powerups(wvppI).dry = 2.0
        powerups(wvppI).rz  = 15
    End If
    powerups(wvppI).scl = 1.0
End Sub

Function WAVE_PupMesh% (wvpmKind As Integer)
    Select Case wvpmKind
        Case PUP_SHIELD : WAVE_PupMesh% = MESH_PUP_SHIELD
        Case PUP_FUEL   : WAVE_PupMesh% = MESH_PUP_FUEL
        Case PUP_ONEUP  : WAVE_PupMesh% = MESH_PUP_ONEUP
        Case Else       : WAVE_PupMesh% = MESH_PUP_POINTS
    End Select
End Function

Function WAVE_PupKind% (wvpkMesh As Integer)
    Select Case wvpkMesh
        Case MESH_PUP_SHIELD : WAVE_PupKind% = PUP_SHIELD
        Case MESH_PUP_FUEL   : WAVE_PupKind% = PUP_FUEL
        Case MESH_PUP_ONEUP  : WAVE_PupKind% = PUP_ONEUP
        Case Else            : WAVE_PupKind% = PUP_POINTS
    End Select
End Function

' The asteroid field's progress through its main phase, 0 to 1: drives the spawn-rate ramp and the
' share of aimed rocks (#578).
Function WAVE_AstProg!
    Dim wvapDur As Single, wvapStart As Single, wvapP As Single
    If settingNerf Then
        wvapDur = ASTFIELD_DURATION * NERF_FACTOR : wvapStart = 0.9
    Else
        wvapDur = ASTFIELD_DURATION : wvapStart = 12.0
    End If
    wvapP = (tt - astFieldStart - wvapStart) / (wvapDur - wvapStart)
    If wvapP < 0.0 Then wvapP = 0.0
    If wvapP > 1.0 Then wvapP = 1.0
    WAVE_AstProg! = wvapP
End Function

' Spawn one asteroid field pattern (called every ASTFIELD_INTERVAL seconds).
' Cycles through 4 patterns: dense cloud, Y-corridor, staggered wave, cluster pack.
' Local prefix: wvaf* (names must be unique across the compilation unit)
Sub WAVE_SpawnAsteroidField
    Static wvafPat As Integer
    Dim wvafI As Integer, wvafJ As Integer, wvafN As Integer
    Dim wvafCX As Single, wvafCY As Single, wvafCZ As Single
    Dim wvafGap As Single
    Dim wvafXO(0 To 7) As Single, wvafYO(0 To 7) As Single, wvafZO(0 To 7) As Single
    Dim wvafVY As Single, wvafVZ As Single, wvafScl As Single, wvafTint As Integer, wvafErratic As Integer
    Dim wvafAim As Single, wvafAimPct As Single

    wvafAimPct = ICPT_AimPct!(WAVE_AstProg!)

    wvafCX = player.px + 150 + RNG!(RNG_GAME) * 30 + astSpawnXBias
    If astForceTarget Then
        wvafCY    = player.py + (RNG!(RNG_GAME) * 3) - 1.5
        wvafCZ    = player.pz + (RNG!(RNG_GAME) * 3) - 1.5
        astForceTarget = 0
        astIdleTimer   = 0
    Else
        wvafCY = player.py + (RNG!(RNG_GAME) * 5) - 2.5
        wvafCZ = player.pz + (RNG!(RNG_GAME) * 5) - 2.5
    End If
    wvafN  = 0

    Select Case wvafPat
    Case 0  ' dense cloud: asteroids huddled close to the flight corridor
        wvafXO(0) =  0 : wvafYO(0) =  0 : wvafZO(0) =  0
        wvafXO(1) =  5 : wvafYO(1) =  4 : wvafZO(1) =  3
        wvafXO(2) =  5 : wvafYO(2) = -4 : wvafZO(2) = -3
        wvafXO(3) = 10 : wvafYO(3) =  2 : wvafZO(3) = -4
        wvafXO(4) = 10 : wvafYO(4) = -2 : wvafZO(4) =  4
        wvafXO(5) = 15 : wvafYO(5) = -1 : wvafZO(5) =  5
        wvafXO(6) =  3 : wvafYO(6) =  3 : wvafZO(6) = -5
        wvafXO(7) =  8 : wvafYO(7) = -3 : wvafZO(7) =  2
        wvafN = 8

    Case 1  ' Y corridor: tighter walls above/below, 2 stragglers threading the gap
        wvafGap = player.py + (RNG!(RNG_GAME) * 10) - 5
        wvafCY  = wvafGap
        ' upper wall
        wvafXO(0) =  0 : wvafYO(0) =  7 : wvafZO(0) = -8
        wvafXO(1) =  7 : wvafYO(1) =  9 : wvafZO(1) =  0
        wvafXO(2) = 14 : wvafYO(2) =  7 : wvafZO(2) =  8
        ' lower wall
        wvafXO(3) =  0 : wvafYO(3) = -7 : wvafZO(3) = -8
        wvafXO(4) =  7 : wvafYO(4) = -9 : wvafZO(4) =  0
        wvafXO(5) = 14 : wvafYO(5) = -7 : wvafZO(5) =  8
        ' gap stragglers
        wvafXO(6) = 18 : wvafYO(6) =  2 : wvafZO(6) =  4
        wvafXO(7) =  4 : wvafYO(7) = -2 : wvafZO(7) = -4
        wvafN = 8

    Case 2  ' staggered wave: alternating Y through the tunnel, moderate Z spread
        wvafXO(0) =  0 : wvafYO(0) =  7 : wvafZO(0) = -12
        wvafXO(1) =  7 : wvafYO(1) = -7 : wvafZO(1) = -6
        wvafXO(2) = 14 : wvafYO(2) =  7 : wvafZO(2) =  0
        wvafXO(3) = 21 : wvafYO(3) = -7 : wvafZO(3) =  6
        wvafXO(4) = 28 : wvafYO(4) =  7 : wvafZO(4) =  12
        wvafXO(5) = 35 : wvafYO(5) = -7 : wvafZO(5) = -12
        wvafXO(6) = 42 : wvafYO(6) =  7 : wvafZO(6) =  6
        wvafXO(7) = 14 : wvafYO(7) =  7 : wvafZO(7) = -6
        wvafN = 8

    Case 3  ' cluster pack: 4 pairs threading through Z, tight Y
        wvafXO(0) =  0 : wvafYO(0) =  4 : wvafZO(0) = -12
        wvafXO(1) =  8 : wvafYO(1) = -4 : wvafZO(1) = -10
        wvafXO(2) =  0 : wvafYO(2) =  4 : wvafZO(2) =   0
        wvafXO(3) =  8 : wvafYO(3) = -4 : wvafZO(3) =   2
        wvafXO(4) =  0 : wvafYO(4) =  4 : wvafZO(4) =  12
        wvafXO(5) =  8 : wvafYO(5) = -4 : wvafZO(5) =  10
        wvafXO(6) = 16 : wvafYO(6) =  4 : wvafZO(6) = -6
        wvafXO(7) = 20 : wvafYO(7) = -4 : wvafZO(7) =   9
        wvafN = 8
    End Select

    For wvafJ = 0 To wvafN - 1
        ' per-asteroid trajectory: most drift slightly, 1-in-10 are erratic cross-cutters
        ' erratic ones are non-lethal (visual thrill only); strafeCool >= 10 is the flag
        Dim wvafErraticChance As Integer
        If settingNerf Then wvafErraticChance = 20 Else wvafErraticChance = 10
        If Int(RNG!(RNG_GAME) * wvafErraticChance) = 0 Then
            wvafVY = (RNG!(RNG_GAME) - 0.5) * 0.35
            wvafVZ = (RNG!(RNG_GAME) - 0.5) * 0.35
            wvafErratic = -1
        Else
            wvafVY = (RNG!(RNG_GAME) - 0.5) * 0.06
            wvafVZ = (RNG!(RNG_GAME) - 0.5) * 0.06
            wvafErratic = 0
        End If
        If Int(RNG!(RNG_GAME) * 5) = 0 Then
            wvafScl = 3.0 + RNG!(RNG_GAME) * 1.5
        Else
            wvafScl = 0.5 + RNG!(RNG_GAME) * 1.6
        End If
        wvafTint = Int(RNG!(RNG_GAME) * 6)
        wvafAim = RNG!(RNG_AIM)   ' one draw per rock, aimed or not
        For wvafI = 1 To MAX_ASTEROIDS
            If asteroids(wvafI).active = 0 Then
                asteroids(wvafI).active     = -1
                asteroids(wvafI).px         = wvafCX + wvafXO(wvafJ)
                If wvafErratic Then asteroids(wvafI).px = asteroids(wvafI).px + 50
                asteroids(wvafI).py         = wvafCY + wvafYO(wvafJ)
                asteroids(wvafI).pz         = wvafCZ + wvafZO(wvafJ)
                If Int(RNG!(RNG_GAME) * 6) = 0 Then
                    asteroids(wvafI).vx = -(1.2 + RNG!(RNG_GAME) * 0.3)
                Else
                    asteroids(wvafI).vx = -(0.45 + RNG!(RNG_GAME) * 0.25)
                End If
                asteroids(wvafI).vy         = wvafVY
                asteroids(wvafI).vz         = wvafVZ
                asteroids(wvafI).drx        = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(wvafI).dry        = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(wvafI).meshIdx    = astShapeMesh(AST_ShapeFor%(asteroids(wvafI).dry))
                asteroids(wvafI).drz        = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(wvafI).scl        = wvafScl
                asteroids(wvafI).life = 0  ' expire by position (px < player.px-20), not timer
                ' strafeCool >= 10 marks erratic (non-lethal); Mod 10 gives tint index
                If wvafErratic Then
                    asteroids(wvafI).strafeCool = wvafTint + 10
                Else
                    asteroids(wvafI).strafeCool = wvafTint
                End If
                If wvafErratic = 0 And wvafAim * 100 < wvafAimPct Then ASTEROIDS_Aim wvafI
                Exit For
            End If
        Next wvafI
    Next wvafJ

    If debugMode Then DBG_Print "[astfield] pat=" + LTrim$(Str$(wvafPat)) + "  n=" + LTrim$(Str$(wvafN)) + "  t=" + LTrim$(Str$(tt - astFieldStart))
    wvafPat = (wvafPat + 1) Mod 4
End Sub
