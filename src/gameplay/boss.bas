' boss.bas -- boss trigger, fire patterns, collision, and death sequence
'
' BOSS_Update : call once per frame in the main game loop (GS_PLAYING).
'               Calls BOSS_UpdateMovement / BOSS_SetEvasion from behavior.bas (OLD movement); each
'               boss's tuning is its block in assets/config/bosses.ini (bosscfg.bas, BOSS_K!).
'
' NEW behaviour (#432, bossAiNew; --boss-dev B switches to the OLD one live): the boss holds a
' station orbiting the ship (bossmove.bas) and hops to a new one after each volley; before an
' aimed burst it lines up with the ship in a telegraphed window (an amber ring and a tone); from
' charge_from on it charges: a wind-up tell (a red ring closing in, a warning tone, a pull back),
' then a lunge along a line fixed at launch toward where the ship was, then a stall on that spot
' after a dodge. The phase-1 fan alternates up/down and sideways.
'
' Game-wide state is DIM SHARED in dims.bas; the NEW behaviour's state is below (bsn*).
' Local variable prefix: bss*

Const BOSS_DIM_FLOOR     = 0.35  ' minimum lighting factor for boss (keeps it visible at range)
Const BOSS_ATTITUDE_LERP = 0.07  ' attitude settle rate (< player 0.09 = heavier feel)
Const BOSS_DEATH_SCALE   = 3    ' world size of the death explosion: the boss is far, so it is drawn big
Const BSN_CH_IDLE = 0, BSN_CH_WIND = 1, BSN_CH_LUNGE = 2, BSN_CH_STALL = 3, BSN_CH_BACK = 4
Const BSN_STALL_EASE = 0.08   ' share of the gap to charge_stall closed each frame after a dodge
Const BSN_BACK_EASE  = 0.04   ' share of the gap back to combat_dist closed each frame after a charge

Dim Shared bsnAncY As Single, bsnAncZ As Single, bsnAng As Single, bsnDir As Single, bsnHop As Single   ' bsnHop: radians of a hop still to sweep
Dim Shared bsnAlignT As Long, bsnAligned As Integer          ' line-up frames left; this volley already lined up
Dim Shared bsnBurstLeft As Integer, bsnBurstT As Integer      ' aimed-burst bullets still to fire, frames to the next
Dim Shared bsnVolleyN As Long, bsnFanN As Long, bsnNextAtk As Integer
Dim Shared bsnChSt As Integer, bsnChT As Long, bsnChWind As Long, bsnChHit As Integer, bsnChF As Long   ' bsnChF: frames since the wind-up began
Dim Shared bsnChX0 As Single, bsnChY0 As Single, bsnChZ0 As Single, bsnChTY As Single, bsnChTZ As Single
Dim Shared bsnDevKWas As Integer, bsnDevRWas As Integer, bsnDevMsg As String

Sub BOSS_Update
    Dim bssDX As Single, bssDY As Single, bssDZ As Single, bssSpd As Single
    Dim bssEJ As Integer, bssJ As Integer
    Dim bssShots As Integer, bssSpr As Single, bssFire As Integer, bssBurst As Integer, bssAxisZ As Integer
    Dim bssHit As Integer
    Dim bssPrevY As Single, bssPrevZ As Single
    Dim bssVY As Single, bssVZ As Single
    Dim bssTgtRx As Single, bssTgtRy As Single, bssTgtRz As Single
    Dim bssOldPhase As Integer
    Dim bssMusCue As String, bssSpeechKey As String
    Dim bssAtk As Integer
    Dim bssLeftE As Integer, bssLeftP As Integer, bssClear As Integer

    ' combat phase complete: clear the field (waves.ini wave_clear), then advance to the boss or planet
    If gameState = GS_PLAYING And boss.active = 0 And boss.warnTimer = 0 And SEQ_StageCleared% And planetTransitionTimer = 0 Then
        stageClearT = stageClearT + 1
        bssLeftE = 0 : bssLeftP = 0
        For bssJ = 1 To MAX_ENEMIES
            If enemies(bssJ).active Then bssLeftE = bssLeftE + 1
        Next bssJ
        For bssJ = 1 To MAX_POWERUPS
            If powerups(bssJ).active Then bssLeftP = bssLeftP + 1
        Next bssJ
        bssClear = WVT_ClearDone%(stageClearT, bssLeftE, bssLeftP, scorePopTimer)
        If bssClear = WVT_CLEAR_FORCE Then
            For bssJ = 1 To MAX_ENEMIES : enemies(bssJ).active = 0 : Next bssJ
            For bssJ = 1 To MAX_POWERUPS : powerups(bssJ).active = 0 : Next bssJ
        End If
        If bssClear <> WVT_CLEAR_WAIT Then
            If debugMode Then DBG_Print "[clear] done after" + Str$(stageClearT) + " frames  forced=" + LTrim$(Str$(bssClear = WVT_CLEAR_FORCE))
            stageClearT = 0
            If SEQ_BlockPlay$(seqIdx, 1) = "slingshot" Then
                ' a slingshot comes next (#356): the approach beat leads in to it (SLINGSHOT_Lead)
                slgLeadF = 1
                planetTransitionTimer = slgLeadFrames
                TELEM_PhaseEnd "lead" : TELEM_PhaseStart "lead", seqIdx   ' the beat is a fuel phase of its own (#539)
            Else
                planetTransitionTimer = 1
            End If
        End If
    End If

    If boss.warnTimer > 0 Then
        boss.warnTimer = boss.warnTimer - 1
        If boss.warnTimer = 0 And gameState = GS_PLAYING Then
            bossMeshIdx = BHP_ModelMesh%(bossModel)
            If debugMode Then DBG_Print "[boss] spawned  score=" + LTrim$(Str$(score)) + "  model=" + bossModel + "  aabb=" + LTrim$(Str$(boxLib(bossMeshIdx).hx)) + "x" + LTrim$(Str$(boxLib(bossMeshIdx).hy)) + "x" + LTrim$(Str$(boxLib(bossMeshIdx).hz)) + "  verts=" + LTrim$(Str$(meshLib(bossMeshIdx).vCount))
            boss.active  = -1
            boss.meshIdx = bossMeshIdx
            bossCfgIdx = BCF_BossIdx%(bossModel)
            boss.px = player.px + BOSS_K!(BCF_SPAWN_DIST)
            boss.py = player.py
            boss.pz = player.pz
            boss.vx = -BOSS_K!(BCF_APPROACH)
            boss.scl = 1.0
            If bossCfgHp > 0 Then bossMaxHP = BHP_MaxHP%(bossCfgHp, settingNerf) Else bossMaxHP = BHP_MaxHP%(BOSS_K!(BCF_HP), settingNerf)
            If bossSeekStr < 0 Then bossSeekStr = BOSS_K!(BCF_SEEK)
            atkCoolLen = BOSS_K!(BCF_SPECIAL_COOL)
            boss.hp = bossMaxHP
            bossShieldT = 0
            boss.phase       = 1
            boss.fireTimer   = BOSS_K!(BCF_FIRE_INIT) * dlvFBossFire
            boss.moveTimer   = 0
            boss.targetY     = player.py
            boss.targetZ     = player.pz
            boss.state       = 0
            boss.chargeTimer = BOSS_K!(BCF_CHARGE_CD)
            boss.arcAngle    = RNG!(RNG_GAME) * 6.28318
            BOSS_NewReset
            If bossMusCnt > 0 And Len(bossMusList$(0)) > 0 Then MUS_SetCue bossMusList$(0)
            telemBossPhaseLog = 0
            TELEM_BossReached
        End If
    End If

    If boss.active = 0 Then Exit Sub

    ' phase thresholds
    bssOldPhase = boss.phase
    boss.phase = BHP_Phase%(boss.hp, bossMaxHP)
    If bossShieldT > 0 Then bossShieldT = bossShieldT - 1

    ' phase transition: music tick and speech; the boss stays shielded until the callout ends
    If boss.phase <> bssOldPhase Then
        TELEM_BossPhase boss.phase
        telemBossPhaseLog = boss.phase
        Dim bssPhaseIdx As Integer : bssPhaseIdx = boss.phase - 1
        If bssPhaseIdx < bossMusCnt Then
            bssMusCue = bossMusList$(bssPhaseIdx)
            If Len(bssMusCue) > 0 Then MUS_SetCue bssMusCue
        End If
        bossShieldT = BHP_ShieldFrames&(0)
        If bssPhaseIdx < bossSpeechCnt Then
            bssSpeechKey = bossSpeechList$(bssPhaseIdx)
            If Len(bssSpeechKey) > 0 Then
                SPK_Say GTEXT_Get$(bssSpeechKey)
                bossShieldT = BHP_ShieldFrames&(SPK_QueueSamples&)
            End If
        End If
    ElseIf boss.phase <> telemBossPhaseLog Then
        TELEM_BossPhase boss.phase
        telemBossPhaseLog = boss.phase
    End If

    ' X approach: close to combat range, speed scales with phase (a charge moves X itself)
    If boss.px > player.px + BOSS_K!(BCF_COMBAT_DIST) And bsnChSt = BSN_CH_IDLE Then
        boss.px = boss.px + boss.vx * (1.0 + (boss.phase - 1) * BOSS_K!(BCF_APPROACH_GAIN))
    End If

    ' lateral movement: the NEW station orbit and charge (BOSS_NewMove), or the OLD hunt and darts (behavior.bas)
    BOSS_DevKeys
    bssPrevY = boss.py : bssPrevZ = boss.pz
    If bossAiNew Then BOSS_NewMove Else BOSS_UpdateMovement
    ' attitude: roll/yaw from Z velocity, pitch from Y velocity
    bssVY = boss.py - bssPrevY
    bssVZ = boss.pz - bssPrevZ
    bssTgtRx = bssVZ * 90 : If bssTgtRx > 70 Then bssTgtRx = 70 : If bssTgtRx < -70 Then bssTgtRx = -70
    bssTgtRy = -bssVZ * 35 : If bssTgtRy > 28 Then bssTgtRy = 28 : If bssTgtRy < -28 Then bssTgtRy = -28
    bssTgtRz = bssVY * 60 : If bssTgtRz > 50 Then bssTgtRz = 50 : If bssTgtRz < -50 Then bssTgtRz = -50
    boss.rx = boss.rx + (bssTgtRx - boss.rx) * BOSS_ATTITUDE_LERP
    boss.ry = boss.ry + (bssTgtRy - boss.ry) * BOSS_ATTITUDE_LERP
    boss.rz = boss.rz + (bssTgtRz - boss.rz) * BOSS_ATTITUDE_LERP

    ' fire patterns: one attack per volley from the boss's attack= pool (attacks.bas);
    ' a running cut chain holds the next volley so attacks never overlap. NEW: no volley during a
    ' charge or an aimed burst; the attack is picked one volley ahead, so a burst can be telegraphed.
    ATK_Tick
    bssFire = -1
    If bossAiNew Then
        If bsnChSt <> BSN_CH_IDLE Then bssFire = 0
        If bsnBurstLeft > 0 Then BOSS_BurstTick : bssFire = 0
    End If
    If bssFire Then
        If CUT_Busy% = 0 Then boss.fireTimer = boss.fireTimer - 0.025
        If bossAiNew Then BOSS_AlignCheck
    End If
    If bssFire And boss.fireTimer <= 0 Then
        bssSpd = BOSS_K!(BCF_SHOT_SPEED)
        bssSpr = BOSS_K!(BCF_FAN_SPREAD)
        IMP_AimLead boss.px, boss.py, boss.pz, player.px, player.py, player.pz, playerVY + devPullY, playerVZ + devPullZ, bssSpd, bssDX, bssDY, bssDZ

        If bossAiNew Then
            bssAtk = bsnNextAtk
            bsnNextAtk = ATK_Pick%(bossAttackList$(), bossAttackCnt, RNG!(RNG_GAME))
            bsnAligned = 0
        Else
            bssAtk = ATK_Pick%(bossAttackList$(), bossAttackCnt, RNG!(RNG_GAME))
        End If
        If DEV_Busy% Then bssAtk = ATK_LASER  ' devour keeps firing lasers, nothing else
        ATK_Fired bssAtk
        boss.fireTimer = BOSS_K!(BCF_FIRE) * dlvFBossFire
        bssBurst = 0
        If bssAtk <> ATK_LASER Then
            If bssAtk = ATK_SPORE Then BOSS_SporeVolley
            If bssAtk = ATK_CUT Then CUT_Start boss.phase, (RNG!(RNG_GAME) < 0.5), player.px, player.py, player.pz, playerVY, playerVZ
            If bssAtk = ATK_DEVOUR Then DEV_Start boss.phase
        ElseIf bossAiNew And BOSS_BurstNext% Then
            ' an aimed burst: the boss holds the ship's line while it fires (BOSS_BurstTick)
            bssBurst = -1
            bsnVolleyN = bsnVolleyN + 1
            bsnBurstLeft = BOSS_K!(BCF_BURST_SHOTS) : bsnBurstT = 0
            bsnAlignT = bsnBurstLeft * BOSS_K!(BCF_BURST_GAP) + 1
            BOSS_BurstTick
        Else
            ' NEW, fan_alternate: every other phase-1 fan spreads sideways instead of up/down
            bssAxisZ = 0
            If bossAiNew Then
                If BOSS_K!(BCF_FAN_ALTERNATE) > 0 And (bsnFanN Mod 2) = 1 Then bssAxisZ = -1
                bsnVolleyN = bsnVolleyN + 1 : bsnFanN = bsnFanN + 1
            End If
            bssShots = 0
            For bssEJ = 1 To MAX_EBULLETS
                If ebullets(bssEJ).active = 0 And bssShots < boss.phase * 2 + 1 Then
                    ebullets(bssEJ).active  = -1
                    ebullets(bssEJ).meshIdx = MESH_BOSS
                    ebullets(bssEJ).px = boss.px : ebullets(bssEJ).py = boss.py : ebullets(bssEJ).pz = boss.pz
                    ebullets(bssEJ).vx = bssDX * bssSpd
                    ebullets(bssEJ).vy = bssDY * bssSpd
                    ebullets(bssEJ).vz = bssDZ * bssSpd
                    Select Case boss.phase
                    Case 1  ' 3-shot Y fan (NEW: or Z)
                        If bssAxisZ Then
                            ebullets(bssEJ).vz = ebullets(bssEJ).vz + (bssShots - 1) * bssSpr
                        Else
                            ebullets(bssEJ).vy = ebullets(bssEJ).vy + (bssShots - 1) * bssSpr
                        End If
                    Case 2  ' 5-shot aimed cross
                        Select Case bssShots
                        Case 1 : ebullets(bssEJ).vy = ebullets(bssEJ).vy - bssSpr
                        Case 2 : ebullets(bssEJ).vy = ebullets(bssEJ).vy + bssSpr
                        Case 3 : ebullets(bssEJ).vz = ebullets(bssEJ).vz - bssSpr
                        Case 4 : ebullets(bssEJ).vz = ebullets(bssEJ).vz + bssSpr
                        End Select
                    Case Else  ' 7-shot diagonal fan, fast
                        ebullets(bssEJ).vy = ebullets(bssEJ).vy + (bssShots - 3) * bssSpr
                        ebullets(bssEJ).vz = ebullets(bssEJ).vz + (bssShots - 3) * bssSpr
                    End Select
                    ebullets(bssEJ).scl = 1.0
                    bssShots = bssShots + 1
                End If
            Next bssEJ
        End If
        If bossAiNew = 0 Then
            BOSS_SetEvasion boss.phase
        ElseIf bssBurst = 0 Then
            BOSS_Hop
        End If
    End If

    ' player vs boss body collision (NEW: the charge's lunge does its own hit, and the boss backing off
    ' after it never touches the ship again)
    bssHit = 0
    If bsnChSt <> BSN_CH_LUNGE And bsnChSt <> BSN_CH_BACK Then
        E3D_AABBOverlap player.px, player.py, player.pz, boxLib(MESH_PLAYER), _
        boss.px, boss.py, boss.pz, boxLib(boss.meshIdx), bssHit
    End If
    If bssHit And invTimer = 0 Then
        telemDeathCause = "boss_col"
        PLAYER_TakeHit DLV_Dmg%(DMG_COLLISION), SHAKE_COLLISION, FLASH_COLLISION
    End If

    TELEM_BossFrame

    ' player bullets vs boss
    For bssJ = 1 To MAX_BULLETS
        If bullets(bssJ).active Then
            E3D_AABBOverlap boss.px, boss.py, boss.pz, boxLib(boss.meshIdx), _
            bullets(bssJ).px, bullets(bssJ).py, bullets(bssJ).pz, boxLib(MESH_BULLET), bssHit
            If bssHit Then
                bullets(bssJ).active = 0
                telemShotsHit = telemShotsHit + 1
                If bossShieldT > 0 Then
                    XP_Spawn xpIdSpark, bullets(bssJ).px, bullets(bssJ).py, bullets(bssJ).pz, 0, 0, 0, 1
                    SND_Tink
                    _Continue
                End If
                TELEM_BossLanded
                BOSS_Hit 1
                fxShakeTimer = 2
                SND_Boom
                If boss.hp <= 0 Then
                    BOSS_Defeat
                    ' the boss is gone: a second bullet landing this same frame must not run
                    ' the defeat (score, telemetry, stage transition) again (#168)
                    Exit For
                End If
            End If
        End If
    Next bssJ
End Sub

' Takes bshDmg hit points off the boss (bosshp.bas: none while shielded, never past the next
' phase's start). Reaching a new phase shields it at once, so the rest of this frame's shots
' bounce off too; BOSS_Update stretches the shield over the phase callout next frame.
Sub BOSS_Hit (bshDmg As Integer)
    Dim bshOld As Integer
    bshOld = boss.hp
    boss.hp = BHP_Damage%(boss.hp, bossMaxHP, bshDmg, bossShieldT)
    If boss.hp > 0 And BHP_Phase%(boss.hp, bossMaxHP) <> BHP_Phase%(bshOld, bossMaxHP) Then bossShieldT = BHP_ShieldFrames&(0)
End Sub

' The boss is beaten (by lasers or a nova pulse): score, credits, telemetry, the stage transition.
Sub BOSS_Defeat
    If debugMode Then DBG_Print "[boss] defeated  score=" + LTrim$(Str$(score))
    TELEM_BossDefeated
    TELEM_BossEnd "kill"
    boss.active  = 0
    planetTransitionTimer = BOSS_END_FRAMES
    SPORE_Clear  ' no lingering clouds or cuts once the boss is dead
    CUT_Clear
    DEV_Clear
    score = score + 2000
    scorePopTimer = 40 : scorePopY = scrH * 0.38 : scorePopVal = 2000
    XPD_Boom xpIdBoss, boss.px, boss.py, boss.pz, boss.vx, boss.vy, boss.vz, BOSS_DEATH_SCALE
    MUS_FadeOut CLng(planetTransitionTimer)   ' the boss cue fades over the transition; ARRIVE then starts its own cue (#493)
    CR_Add crBoss
End Sub

' Attack A, spore bloom (#26): launches spore clouds at where the player is now, one per
' boss phase reached (1, 2, 3).
Sub BOSS_SporeVolley
    Dim bsvN As Integer, bsvSide As Single
    bsvN = boss.phase
    If RNG!(RNG_GAME) < 0.5 Then bsvSide = -1 Else bsvSide = 1
    SPORE_Spawn boss.px, boss.py, boss.pz, player.px, player.py, player.pz
    If bsvN >= 2 Then SPORE_Spawn boss.px, boss.py, boss.pz, player.px, player.py + 3.2 * bsvSide, player.pz
    If bsvN >= 3 Then SPORE_Spawn boss.px, boss.py, boss.pz, player.px, player.py, player.pz + 3.2 * bsvSide
End Sub

' This fight's knob (bosses.ini, bosscfg.bas) for the boss's current phase.
Function BOSS_K! (bskK As Integer)
    BOSS_K! = BCF_Get!(bossCfgIdx, bskK, boss.phase)
End Function

' NEW behaviour's state for a fresh fight, or after --boss-dev switches to it: the orbit's anchor
' on the ship, its angle from the boss's own offset, no line-up, burst or charge, and the first
' volley's attack picked ahead (a draw on RNG_GAME, NEW only).
Sub BOSS_NewReset
    Dim bnrDY As Single, bnrDZ As Single
    bsnAncY = player.py : bsnAncZ = player.pz
    bnrDY = boss.py - player.py : bnrDZ = boss.pz - player.pz
    If Abs(bnrDY) + Abs(bnrDZ) > 0.01 Then bsnAng = _Atan2(bnrDY, bnrDZ) Else bsnAng = boss.arcAngle
    bsnDir = 1 : bsnHop = 0
    bsnAlignT = 0 : bsnAligned = 0 : bsnBurstLeft = 0 : bsnBurstT = 0
    bsnVolleyN = 0 : bsnFanN = 0
    bsnChSt = BSN_CH_IDLE : bsnChT = 0 : bsnChHit = 0
    bsnNextAtk = ATK_LASER
    If bossAiNew Then bsnNextAtk = ATK_Pick%(bossAttackList$(), bossAttackCnt, RNG!(RNG_GAME))
End Sub

' One frame of NEW movement: the station orbit (bossmove.bas), and the charge's wind-up, lunge,
' stall and return. The charge starts from phase charge_from when its cooldown has run out and
' nothing else is going on (no line-up, burst, cut, devour or phase shield).
Sub BOSS_NewMove
    Dim bnmRel As Single, bnmT As Single, bnmF As Single, bnmY As Single, bnmZ As Single, bnmCombat As Single
    boss.chargeTimer = boss.chargeTimer - 1
    If boss.chargeTimer < 0 Then boss.chargeTimer = 0
    bnmCombat = BOSS_K!(BCF_COMBAT_DIST)
    bnmRel = boss.px - player.px
    If bsnChSt = BSN_CH_WIND Or bsnChSt = BSN_CH_LUNGE Then bsnChF = bsnChF + 1
    Select Case bsnChSt
    Case BSN_CH_IDLE, BSN_CH_BACK
        BMV_OrbitStep bsnAncY, bsnAncZ, bsnAng, bsnDir, bsnHop, boss.py, boss.pz, bsnAlignT, player.py, player.pz, _
            BOSS_K!(BCF_ORBIT_RY), BOSS_K!(BCF_ORBIT_RZ), BOSS_K!(BCF_ORBIT_SPEED), BOSS_K!(BCF_HOP_SPEED), BOSS_K!(BCF_ORBIT_EASE), _
            BOSS_K!(BCF_ORBIT_STEP), BOSS_K!(BCF_ANCHOR_FOLLOW), BOSS_K!(BCF_MAX_OFFSET), BOSS_K!(BCF_ALIGN_EASE)
        If bsnChSt = BSN_CH_BACK Then
            bnmRel = bnmRel + (bnmCombat - bnmRel) * BSN_BACK_EASE
            boss.px = player.px + bnmRel
            If bnmCombat - bnmRel < 0.3 Then
                bsnChSt = BSN_CH_IDLE
                boss.chargeTimer = BOSS_K!(BCF_CHARGE_CD)
            End If
        ElseIf boss.phase >= BOSS_K!(BCF_CHARGE_FROM) And boss.chargeTimer <= 0 And bsnAlignT = 0 And bsnBurstLeft = 0 Then
            If CUT_Busy% = 0 And DEV_Busy% = 0 And bossShieldT = 0 And bnmRel <= bnmCombat + 0.5 Then
                bsnChSt = BSN_CH_WIND
                bsnChWind = BOSS_K!(BCF_CHARGE_WINDUP) : bsnChT = bsnChWind : bsnChF = 0
                SND_UiDeny
                TELEM_BossCharge
            End If
        End If
    Case BSN_CH_WIND
        ' the tell: it holds its place and pulls back, sparking, then launches at where the ship is now
        bsnChT = bsnChT - 1
        bnmF = 1 - bsnChT / bsnChWind
        boss.px = player.px + bnmCombat + BOSS_K!(BCF_CHARGE_PULL) * Sin(bnmF * 1.5707963)
        If (bsnChT Mod 8) = 0 Then XP_Spawn xpIdSpark, boss.px - boxLib(boss.meshIdx).hx, boss.py, boss.pz, 0, 0, 0, 1
        If bsnChT <= 0 Then
            bsnChSt = BSN_CH_LUNGE : bsnChHit = 0
            bsnChX0 = boss.px - player.px : bsnChY0 = boss.py : bsnChZ0 = boss.pz
            bsnChTY = player.py : bsnChTZ = player.pz
            SND_Whoosh 3
        End If
    Case BSN_CH_LUNGE
        bnmRel = bnmRel - BOSS_K!(BCF_CHARGE_SPEED)
        If bnmRel < BOSS_K!(BCF_CHARGE_REACH) Then bnmRel = BOSS_K!(BCF_CHARGE_REACH)
        bnmT = BMV_ChargeT!(bsnChX0, BOSS_K!(BCF_CHARGE_REACH), bnmRel)
        BMV_ChargeAt bsnChY0, bsnChZ0, bsnChTY, bsnChTZ, bnmT, bnmY, bnmZ
        boss.px = player.px + bnmRel : boss.py = bnmY : boss.pz = bnmZ
        If bsnChHit = 0 And invTimer = 0 Then
            If BMV_Overlap%(bnmRel, boss.py, boss.pz, boxLib(boss.meshIdx).hx, boxLib(boss.meshIdx).hy, boxLib(boss.meshIdx).hz, player.py, player.pz, boxLib(MESH_PLAYER).hx, boxLib(MESH_PLAYER).hy, boxLib(MESH_PLAYER).hz) Then
                bsnChHit = -1
                telemDeathCause = "boss_charge"
                TELEM_BossChargeHit
                PLAYER_TakeHit DLV_Dmg%(BOSS_K!(BCF_CHARGE_DMG)), SHAKE_COLLISION * 2, FLASH_COLLISION * 2
            End If
        End If
        If bnmT >= 1 Then
            If bsnChHit Then
                bsnChSt = BSN_CH_BACK
            Else
                bsnChSt = BSN_CH_STALL : bsnChT = BOSS_K!(BCF_CHARGE_RECOVER)
                TELEM_BossChargeDodged
            End If
        End If
    Case BSN_CH_STALL
        ' dodged: it hangs on the spot the ship was, not firing, then backs off
        bnmRel = bnmRel + (BOSS_K!(BCF_CHARGE_STALL) - bnmRel) * BSN_STALL_EASE
        boss.px = player.px + bnmRel
        bsnChT = bsnChT - 1
        If bsnChT <= 0 Then
            bsnChSt = BSN_CH_BACK
            bsnAncY = player.py : bsnAncZ = player.pz
            BOSS_Hop
        End If
    End Select
End Sub

' After a volley the station sweeps on round the ellipse (hop degrees, at hop_speed); now and then the orbit turns.
Sub BOSS_Hop
    bsnHop = bsnHop + BMV_HopSweep!(BCF_Get!(bossCfgIdx, BCF_HOP, 1), BCF_Get!(bossCfgIdx, BCF_HOP, 2), RNG!(RNG_GAME))
    If RNG!(RNG_GAME) < 0.3 Then bsnDir = -bsnDir
End Sub

' The next laser volley is an aimed burst: every burst_every-th one in this phase.
Function BOSS_BurstNext%
    Dim bbnE As Long
    bbnE = BOSS_K!(BCF_BURST_EVERY)
    BOSS_BurstNext% = 0
    If bbnE <= 0 Then Exit Function
    If (bsnVolleyN Mod bbnE) = bbnE - 1 Then BOSS_BurstNext% = -1
End Function

' The line-up tell: align_frames before a volley that will be an aimed burst, the boss starts easing
' onto the ship's line (the amber ring in combat.bas) with a tone.
Sub BOSS_AlignCheck
    Dim bacF As Long
    If bsnAligned Or bsnAlignT > 0 Or bsnChSt <> BSN_CH_IDLE Then Exit Sub
    If bsnNextAtk <> ATK_LASER And DEV_Busy% = 0 Then Exit Sub
    If BOSS_BurstNext% = 0 Then Exit Sub
    bacF = BOSS_K!(BCF_ALIGN_FRAMES)
    If bacF <= 0 Or boss.fireTimer > bacF * 0.025 Then Exit Sub
    bsnAlignT = Int(boss.fireTimer / 0.025) + 1
    bsnAligned = -1
    SND_Blip 1320
End Sub

' One frame of an aimed burst: a bullet every burst_gap frames, each lead-aimed at the ship anew;
' the station hops on after the last.
Sub BOSS_BurstTick
    Dim bbtJ As Integer, bbtDX As Single, bbtDY As Single, bbtDZ As Single, bbtSpd As Single
    If bsnBurstLeft <= 0 Then Exit Sub
    If bsnBurstT > 0 Then bsnBurstT = bsnBurstT - 1 : Exit Sub
    bbtSpd = BOSS_K!(BCF_SHOT_SPEED)
    IMP_AimLead boss.px, boss.py, boss.pz, player.px, player.py, player.pz, playerVY + devPullY, playerVZ + devPullZ, bbtSpd, bbtDX, bbtDY, bbtDZ
    For bbtJ = 1 To MAX_EBULLETS
        If ebullets(bbtJ).active = 0 Then
            ebullets(bbtJ).active = -1
            ebullets(bbtJ).meshIdx = MESH_BOSS
            ebullets(bbtJ).px = boss.px : ebullets(bbtJ).py = boss.py : ebullets(bbtJ).pz = boss.pz
            ebullets(bbtJ).vx = bbtDX * bbtSpd : ebullets(bbtJ).vy = bbtDY * bbtSpd : ebullets(bbtJ).vz = bbtDZ * bbtSpd
            ebullets(bbtJ).scl = 1.0
            Exit For
        End If
    Next bbtJ
    bsnBurstLeft = bsnBurstLeft - 1
    bsnBurstT = BOSS_K!(BCF_BURST_GAP) - 1
    If bsnBurstLeft = 0 Then bsnAlignT = 0 : BOSS_Hop
End Sub

' --boss-dev in play: B switches NEW/OLD behaviour live, R reloads assets/config/bosses.ini from disk.
Sub BOSS_DevKeys
    Dim bdkK As Integer, bdkSave As String, bdkPath As String
    If cliBossDev = 0 Then Exit Sub
    bdkK = KEY_Down%(66) Or KEY_Down%(98)
    If bdkK <> 0 And bsnDevKWas = 0 Then
        bossAiNew = Not bossAiNew
        If bossAiNew Then
            BOSS_NewReset
        Else
            ' back to the old hunt: drop any charge where it stands
            If bsnChSt <> BSN_CH_IDLE Then boss.px = player.px + BOSS_K!(BCF_COMBAT_DIST)
            bsnChSt = BSN_CH_IDLE : bsnAlignT = 0 : bsnBurstLeft = 0
            boss.state = 0
        End If
    End If
    bsnDevKWas = bdkK
    bdkK = KEY_Down%(82) Or KEY_Down%(114)
    If bdkK <> 0 And bsnDevRWas = 0 Then
        bdkPath = _StartDir$ + "/assets/config/bosses.ini"
        If _FileExists(bdkPath) = 0 Then bdkPath = _CWD$ + "/../assets/config/bosses.ini"
        If _FileExists(bdkPath) = 0 Then
            bsnDevMsg = "R: bosses.ini not found (run from repo)"
        Else
            bdkSave = cfgBosses
            cfgBosses = CFG_Parse$(_ReadFile$(bdkPath))
            If BHP_Load% Then
                bsnDevMsg = "RELOADED"
            Else
                bsnDevMsg = bhpLoadErr
                cfgBosses = bdkSave
                If BHP_Load% = 0 Then bsnDevMsg = bsnDevMsg + " (and the old one failed)"
            End If
        End If
    End If
    bsnDevRWas = bdkK
End Sub
