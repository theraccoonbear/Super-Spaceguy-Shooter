' enemy.bas — per-frame enemy movement, attitude, trails, fire, and collision
'
' ENEMY_Update : call once per frame in the main game loop (GS_PLAYING).
'
' All persistent state is DIM SHARED in sss.bas.
' Local variable prefix: en*

Const EBULLET_SPEED  = 0.16   ' regular enemy bullet speed
Const EBULLET_CULL   = 8      ' cull when px < player.px - this
Const EFIRE_COOL_MIN = 3.5    ' post-shot cooldown min
Const EFIRE_COOL_VAR = 2.2    ' post-shot cooldown variance
Const EFIRE_RANGE    = 40     ' X-range at which enemies fire
Const EFIRE_LEAD     = 0.65   ' fraction of perfect lead applied to enemy shots (0=dumb, 1=perfect)
Const SCORE_ENEMY         = 100    ' points per enemy kill

Sub ENEMY_Update
    Dim enI As Integer, enJ As Integer, enEJ As Integer
    Dim enOldPY As Single, enOldPZ As Single
    Dim enAttDY As Single, enAttDZ As Single
    Dim enDX As Single, enDY As Single, enDZ As Single, enMag As Single
    Dim enLead As Single
    Dim enType As Integer, enSpeed As Single, enLeadF As Single, enShot As Integer
    Dim enSX As Single, enSY As Single, enSZ As Single
    Dim enTrlR As Integer, enTrlG As Integer, enTrlB As Integer
    Dim enHit As Integer
    Dim enHomingLerp As Single, enHomingRange As Single
    Dim enBDY As Single, enBDZ As Single
    Dim enRVX As Single, enRVY As Single, enRVZ As Single

    For enI = 1 To MAX_ENEMIES
        If enemies(enI).active Then
            ' stage cleared: break off and leave the playfield, no shooting, no collisions, no kill
            If stageClearT > 0 Then
                WVT_Retreat enemies(enI).px - player.px, enemies(enI).py - player.py, enemies(enI).pz - player.pz, enRVX, enRVY, enRVZ
                enemies(enI).vx = enRVX : enemies(enI).vy = enRVY : enemies(enI).vz = enRVZ
                enemies(enI).px = enemies(enI).px + enRVX
                enemies(enI).py = enemies(enI).py + enRVY
                enemies(enI).pz = enemies(enI).pz + enRVZ
                enemies(enI).rx = enemies(enI).rx + ((enRVZ / 0.015) * 2 - enemies(enI).rx) * 0.12
                If WVT_Gone%(enemies(enI).px - player.px, enemies(enI).py - player.py, enemies(enI).pz - player.pz) Then enemies(enI).active = 0
                _Continue
            End If
            enemies(enI).px = enemies(enI).px + enemies(enI).vx
            enemies(enI).ry = enemies(enI).ry + enemies(enI).dry

            ' sinusoidal drift far out; home on player when close
            enOldPY = enemies(enI).py
            enOldPZ = enemies(enI).pz
            enHomingLerp  = (0.008 + diffScale * (ENEMY_HOMING_SCALE - 0.008)) * dlvFEnemyHoming
            enHomingRange = 30 + diffScale * ENEMY_HOMING_REXT
            If enemies(enI).px < player.px + enHomingRange Then
                enemies(enI).py = enemies(enI).py + (player.py - enemies(enI).py) * enHomingLerp + enemies(enI).vy
                enemies(enI).pz = enemies(enI).pz + (player.pz - enemies(enI).pz) * enHomingLerp + enemies(enI).vz
            Else
                enemies(enI).py = enemies(enI).py + Sin(tt * 1.5 + enI * 1.3) * 0.015 + enemies(enI).vy
                enemies(enI).pz = enemies(enI).pz + Cos(tt * 1.1 + enI * 2.1) * 0.015 + enemies(enI).vz
            End If
            enemies(enI).vy = enemies(enI).vy * 0.88
            enemies(enI).vz = enemies(enI).vz * 0.88
            ' strafe burst
            enemies(enI).strafeCool = enemies(enI).strafeCool - 1
            If enemies(enI).strafeCool <= 0 And diffScale > 0.05 Then
                enemies(enI).vy = (RNG!(RNG_GAME) - 0.5) * ENEMY_STRAFE_MAG * 2 * diffScale * dlvFEnemyHoming
                enemies(enI).vz = (RNG!(RNG_GAME) - 0.5) * ENEMY_STRAFE_MAG * 2 * diffScale * dlvFEnemyHoming
                enemies(enI).strafeCool = ENEMY_STRAFE_COOL + Int(RNG!(RNG_GAME) * 60)
            End If

            ' attitude: bank/pitch from frame-to-frame lateral delta
            enAttDY = enemies(enI).py - enOldPY
            enAttDZ = enemies(enI).pz - enOldPZ
            enemies(enI).rx = enemies(enI).rx + ( (enAttDZ / 0.015) * 20 - enemies(enI).rx) * 0.12
            enemies(enI).rz = enemies(enI).rz + (-(enAttDY / 0.015) * 15 - enemies(enI).rz) * 0.12

            ' contrail: staggered by slot so not all ships emit on the same frame
            If (Int(tt * 40) + enI) Mod 3 = 0 Then
                Select Case enemies(enI).meshIdx
                Case MESH_ENEMY        : enTrlR = 160 : enTrlG =  25 : enTrlB =  19
                Case MESH_ENEMY_ARROW  : enTrlR = 160 : enTrlG =  94 : enTrlB =   6
                Case MESH_ENEMY_HLINE  : enTrlR =  25 : enTrlG = 160 : enTrlB =  44
                Case MESH_ENEMY_VCOL   : enTrlR =  13 : enTrlG = 148 : enTrlB = 160
                Case MESH_ENEMY_PINCER : enTrlR = 160 : enTrlG = 150 : enTrlB =  19
                Case Else              : enTrlR = 126 : enTrlG =  57 : enTrlB = 160
                End Select
                FX_SpawnBurst enemies(enI).px + 0.35, enemies(enI).py, enemies(enI).pz, 1, 0.005, 20, 6, _RGB(enTrlR, enTrlG, enTrlB)
            End If

            ' fire: lead-compensated aim (EFIRE_LEAD fraction of perfect intercept), shaped per
            ' enemy type by enemyatk.bas (volley size and spread, speed, cooldown, lead, homing)
            enemyFireTimer(enI) = enemyFireTimer(enI) - 0.025
            If enemyFireTimer(enI) <= 0 And enemies(enI).px > player.px And enemies(enI).px < player.px + EFIRE_RANGE Then
                enType = EAT_Type%(enemies(enI).meshIdx)
                enSpeed = EBULLET_SPEED * EAT_Get!(enType, EAT_P_SPEED)
                enDX = player.px - enemies(enI).px
                enDY = player.py - enemies(enI).py
                enDZ = player.pz - enemies(enI).pz
                enMag = SQR(enDX * enDX + enDY * enDY + enDZ * enDZ)
                If enMag > 0.1 Then
                    enLeadF = EFIRE_LEAD * dlvFEnemyLead * EAT_Get!(enType, EAT_P_LEAD)
                    If enLeadF > 1 Then enLead = enMag / enSpeed Else enLead = (enMag / enSpeed) * enLeadF
                    enDY = (player.py + playerVY * enLead) - enemies(enI).py
                    enDZ = (player.pz + playerVZ * enLead) - enemies(enI).pz
                    enMag = SQR(enDX * enDX + enDY * enDY + enDZ * enDZ)
                    enDX = enDX / enMag : enDY = enDY / enMag : enDZ = enDZ / enMag
                    For enShot = 0 To Int(EAT_Get!(enType, EAT_P_SHOTS)) - 1
                        enSX = enDX : enSY = enDY : enSZ = enDZ
                        EAT_Spread enSX, enSY, enSZ, EAT_ShotAngle!(enType, enShot)
                        For enEJ = 1 To MAX_EBULLETS
                            If ebullets(enEJ).active = 0 Then
                                ebullets(enEJ).active  = -1
                                ebullets(enEJ).meshIdx = enemies(enI).meshIdx
                                ebullets(enEJ).px = enemies(enI).px
                                ebullets(enEJ).py = enemies(enI).py
                                ebullets(enEJ).pz = enemies(enI).pz
                                ebullets(enEJ).vx = enSX * enSpeed
                                ebullets(enEJ).vy = enSY * enSpeed
                                ebullets(enEJ).vz = enSZ * enSpeed
                                ebullets(enEJ).scl = 1.0
                                Exit For
                            End If
                        Next enEJ
                    Next enShot
                End If
                enemyFireTimer(enI) = (EFIRE_COOL_MIN + RNG!(RNG_GAME) * EFIRE_COOL_VAR) * (1.0 - diffScale * 0.4) * WVT_FireScale!(levelNum) * dlvFEnemyFire * EAT_Get!(enType, EAT_P_COOL)
            End If

            If enemies(enI).px < -5 Then enemies(enI).active = 0 : TELEM_EnemyEscaped

            ' bullet vs enemy
            For enJ = 1 To MAX_BULLETS
                If bullets(enJ).active Then
                    E3D_AABBOverlap enemies(enI).px, enemies(enI).py, enemies(enI).pz, boxLib(enemies(enI).meshIdx), _
                    bullets(enJ).px, bullets(enJ).py, bullets(enJ).pz, boxLib(MESH_BULLET), enHit
                    If enHit Then
                        enemies(enI).vy = 0 : enemies(enI).vz = 0
                        enemies(enI).active = 0
                        bullets(enJ).active = 0
                        telemShotsHit = telemShotsHit + 1
                        score = score + SCORE_ENEMY
                        If debugMode Then DBG_Print "[kill] enemy  score=" + LTrim$(Str$(score))
                        stageKills = stageKills + 1
                        TELEM_EnemyKilled
                        CR_Add crKill
                        SND_Boom
                        scorePopTimer = 30 : scorePopY = scrH * 0.45 : scorePopVal = SCORE_ENEMY
                        XP_Spawn xpIdEnemy, enemies(enI).px, enemies(enI).py, enemies(enI).pz, enemies(enI).vx, enemies(enI).vy, enemies(enI).vz, 1
                        ' one enemy is one kill: another bullet landing this same frame flies on (#590)
                        Exit For
                    ElseIf diffScale > 0.1 Then
                        ' near-miss break: bullet passed close without hitting
                        If Abs(bullets(enJ).px - enemies(enI).px) < 3.0 Then
                            enBDY = enemies(enI).py - bullets(enJ).py
                            enBDZ = enemies(enI).pz - bullets(enJ).pz
                            If Abs(enBDY) < ENEMY_NEAR_MISS_RAD And Abs(enBDZ) < ENEMY_NEAR_MISS_RAD Then
                                enemies(enI).vy = enBDY * ENEMY_BREAK_VEL
                                enemies(enI).vz = enBDZ * ENEMY_BREAK_VEL
                            End If
                        End If
                    End If
                End If
            Next enJ
            If enemies(enI).active = 0 Then _Continue

            ' player vs enemy
            E3D_AABBOverlap player.px, player.py, player.pz, boxLib(MESH_PLAYER), _
            enemies(enI).px, enemies(enI).py, enemies(enI).pz, boxLib(enemies(enI).meshIdx), enHit
            If enHit And invTimer = 0 Then
                enemies(enI).active = 0
                SND_Boom
                XP_Spawn xpIdEnemyCol, enemies(enI).px, enemies(enI).py, enemies(enI).pz, enemies(enI).vx, enemies(enI).vy, enemies(enI).vz, 1
                telemDeathCause = "enemy_col"
                PLAYER_TakeHit DLV_Dmg%(DMG_COLLISION), SHAKE_COLLISION, FLASH_COLLISION
            End If
        End If
    Next enI
End Sub

Sub EBULLET_Update
    Dim ebI As Integer
    Dim ebHit As Integer
    Dim ebDY As Single, ebDZ As Single
    Dim ebSeekTY As Single, ebSeekTZ As Single, ebSeekF As Single
    Dim ebHX As Single, ebHY As Single, ebHZ As Single

    For ebI = 1 To MAX_EBULLETS
        If ebullets(ebI).active Then
            ' boss bullets: steer vy/vz toward the player's lead point using lerp so speed
            ' stays bounded (impact.bas; the impact-ring prediction runs the same step)
            If ebullets(ebI).meshIdx = MESH_BOSS Then
                ebSeekF = IMP_FramesLeft!(ebullets(ebI).px, ebullets(ebI).vx, player.px)
                IMP_LeadPoint player.py, player.pz, playerVY + devPullY, playerVZ + devPullZ, ebSeekF, ebSeekTY, ebSeekTZ
                IMP_SeekStep ebullets(ebI).py, ebullets(ebI).pz, ebullets(ebI).vy, ebullets(ebI).vz, ebSeekTY, ebSeekTZ, bossSeekStr, ebSeekF
            End If
            ' vwedge bullets turn toward the ship, a few degrees a frame at most, and fly
            ' straight once inside home_stop of it so a late dodge works (enemyatk.bas)
            If ebullets(ebI).meshIdx = MESH_ENEMY_VWEDGE And ebullets(ebI).px > player.px + EAT_Get!(EAT_VWEDGE, EAT_P_STOP) Then
                ebHX = player.px - ebullets(ebI).px : ebHY = player.py - ebullets(ebI).py : ebHZ = player.pz - ebullets(ebI).pz
                EAT_HomeStep ebullets(ebI).vx, ebullets(ebI).vy, ebullets(ebI).vz, ebHX, ebHY, ebHZ, EAT_Get!(EAT_VWEDGE, EAT_P_HOMING)
            End If
            ebullets(ebI).px = ebullets(ebI).px + ebullets(ebI).vx
            ebullets(ebI).py = ebullets(ebI).py + ebullets(ebI).vy
            ebullets(ebI).pz = ebullets(ebI).pz + ebullets(ebI).vz
            If ebullets(ebI).vx < 0 Then
                If ebullets(ebI).px < player.px - EBULLET_CULL Then ebullets(ebI).active = 0
            Else
                If ebullets(ebI).px > player.px + EBULLET_CULL * 2 Then ebullets(ebI).active = 0
            End If

            E3D_AABBOverlap player.px, player.py, player.pz, boxLib(MESH_PLAYER), _
            ebullets(ebI).px, ebullets(ebI).py, ebullets(ebI).pz, boxLib(MESH_EBULLET), ebHit
            If ebHit And invTimer = 0 Then
                ebullets(ebI).active = 0
                telemDeathCause = "ebullet"
                PLAYER_TakeDamage DLV_Dmg%(DMG_LASER), SHAKE_LASER, FLASH_LASER
            ElseIf Not ebHit Then
                ' near-miss: fired past player's X plane within a tight lateral window
                If ebullets(ebI).px < player.px And ebullets(ebI).px >= player.px - 0.42 Then
                    ebDY = Abs(ebullets(ebI).py - player.py)
                    ebDZ = Abs(ebullets(ebI).pz - player.pz)
                    If ebDY < 5.0 And ebDZ < 5.0 Then SND_Whoosh 0.5
                End If
            End If
        End If
    Next ebI
End Sub
