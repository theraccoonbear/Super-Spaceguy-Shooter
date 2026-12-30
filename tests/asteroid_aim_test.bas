' asteroid_aim_test.bas -- the asteroid field's aimed rocks keep a parked ship under threat (#578)
'
' Flies the real level-4 field: the real spawner (WAVE_Spawn, WAVE_SpawnAsteroidField, the aimed
' share from waves.ini ast_aim_pct), the real idle watch (ASTEROIDS_IdleWatch), the real ship
' (PLAYER_Update) and the real rocks and collision (ASTEROIDS_Update), frame by frame in the order
' playing.bas runs them, over many seeds, for three pilots:
'   parked   no input at all
'   weaver   a blind weave: a fixed up, right, down, left cycle that ignores the rocks
'   dodger   parks, and while a ring is red steers whichever way (or none) a short look-ahead
'            finds touches the fewest rocks
' Before each frame it asks the real ring prediction (ASTEROIDS_Intercept) which rocks are on a
' hit course (a red ring) and counts each such rock once, when its ring first turns red. It
' reports hit-course rocks and contacts per minute in an early window (the first 20 s of the
' field's main phase) and a late one (its last 20 s), and asserts:
'   - parked: hit-course rocks per minute within AA_TOL of the targets, 15 early (one every 4 s)
'     and 30 late (one every 2 s);
'   - dodger: contacts stay rare (aimed rocks can be dodged);
'   - an aimed rock never crosses sooner than icpt_secs, and is on a hit course for a parked ship;
'   - determinism: a seed repeats exactly, and the aimed share draws on its own stream (RNG_AIM),
'     so with ast_aim_pct=0,0 the field draws exactly the same RNG_GAME values.
'
' Build: ./tools/buildqb tests/asteroid_aim_test.bas
' Run:   builds/asteroid_aim_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/camera.ini':'CFGCAMERA'
$EMBED:'assets/config/economy.ini':'CFGECONOMY'
$EMBED:'assets/config/upgrades.ini':'CFGUPGRADES'
$EMBED:'assets/config/abilities.ini':'CFGABILITIES'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/config/waves.ini':'CFGWAVES'
$EMBED:'assets/explosions.txt':'EXPLOSIONS'
$EMBED:'assets/models.e3d':'MODELS'
$EMBED:'assets/models_ships_v2.e3d':'SHIPMODELS'
$EMBED:'assets/models_asteroids_v2.e3d':'ASTMODELS'

Dim Shared aaBooms As Long, aaLastPat As Integer

' The spawner's debug line names the pattern it just laid; the test keeps every run starting at
' pattern 0 (WAVE_SpawnAsteroidField's Static), so runs compare exactly.
Sub DBG_Print (aaDbg As String)
    Dim aadP As Integer
    aadP = InStr(aaDbg, "[astfield] pat=")
    If aadP > 0 Then aaLastPat = Val(Mid$(aaDbg, aadP + 15))
End Sub
Sub TELEM_NoteFire (aanfM As Integer) : End Sub
Sub TELEM_NoteDodge : End Sub
Sub TELEM_NoteArmour (aanaN As Integer) : End Sub
Sub TELEM_PlayerDamaged : End Sub
Sub TELEM_BossDamage (aabdD As Integer, aabdL As Integer) : End Sub
Sub TELEM_PlayerDeath : End Sub
Sub TELEM_SessionEnd : End Sub
Sub TELEM_SafePoint : End Sub
Sub TELEM_UpgradeBought (aauItem As String, aauLevel As Integer, aauPrice As Long) : End Sub
Sub TELEM_CreditBonus (aacC As Long, aacR As Double, aacP As Long) : End Sub
Sub TELEM_ShipBonus (aasbS As Integer, aasbR As Long, aasbP As Long) : End Sub
Sub TELEM_RunFlag (aarfR As String, aarfL As Integer) : End Sub
Sub SND_Hit : End Sub
Sub SND_Death : End Sub
Sub SND_Shoot : End Sub
Sub SND_Boom : aaBooms = aaBooms + 1 : End Sub
Sub SND_Whoosh (aawScl As Single) : End Sub
Sub COMBAT_InterceptRing (aaiX As Single, aaiY As Single, aaiZ As Single, aaiR As Single, aaiF As Single, aaiHit As Integer) : End Sub
Sub SLINGSHOT_Spawn : End Sub
Sub SEQ_Advance : End Sub
Function SEQ_StageCleared% : SEQ_StageCleared% = 0 : End Function
Function SEQ_DiffScale! (aadsT As Single) : SEQ_DiffScale! = 0 : End Function   ' the ramp moves nothing in the field
Function EAT_TypeName$ (aatnT As Integer) : EAT_TypeName$ = "" : End Function
Sub ROS_Enter (aaeR As String, aaeP As String) : End Sub
Function ROS_FirstDebut% : ROS_FirstDebut% = -1 : End Function
Function ROS_Pick% (aapP As Integer, aapW As Single, aapR As Single) : ROS_Pick% = 0 : End Function
Dim Shared seqRunActive As Integer
Dim Shared seqRoster As String, seqPrevRoster As String, eatDebutW As Single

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
'$INCLUDE:'../src/gameplay/intercept.bas'
'$INCLUDE:'../src/gameplay/asteroidshape.bas'
'$INCLUDE:'../src/gameplay/wavetiming.bas'
'$INCLUDE:'../src/gameplay/powerups.bas'
'$INCLUDE:'../src/gameplay/wave.bas'
'$INCLUDE:'../src/state/asteroids.bas'

Const AA_SEEDS = 16
Const AA_PARKED = 1
Const AA_WEAVER = 2
Const AA_DODGER = 3
Const AA_TARGET_EARLY = 15      ' hit-course rocks a minute for a parked ship: one every 4 s
Const AA_TARGET_LATE = 30       ' one every 2 s
Const AA_TOL = 0.25             ' within 25% of the target
Const AA_DODGE_MAX = 1          ' contacts a minute the dodger may take, at most
Const AA_LOOK = 150             ' the dodger looks this many frames ahead
Const AA_HOLD = 30              ' holding a direction this long, then letting go
Const AA_REPLAN = 6             ' and chooses again this often
Const AA_EARLY_LO = 480         ' frames: the main phase starts 12 tt-ticks in (wave.bas)
Const AA_EARLY_HI = 1680        ' its first 20 s
Const AA_LATE_LO = 3600         ' its last 20 s, to the field's end at 4800 (ASTFIELD_DURATION)
Const AA_LATE_HI = 4800

Dim Shared aaPassed As Integer, aaFailed As Integer
' per run: hit-course rocks and contacts in the early and late windows, RNG_GAME at the field's end
Dim Shared aaRedE As Long, aaRedL As Long, aaHitE As Long, aaHitL As Long, aaGameEnd As _Unsigned Long
Dim Shared aaDodgeY As Integer, aaDodgeZ As Integer, aaDodgeT As Integer

Sub AA_Assert (aaaCond As Integer, aaaName As String)
    If aaaCond Then
        Print "PASS  " + aaaName
        aaPassed = aaPassed + 1
    Else
        Print "FAIL  " + aaaName
        aaFailed = aaFailed + 1
    End If
End Sub

Function AA_F$ (aafV As Single)
    AA_F$ = LTrim$(Str$(Int(aafV * 10 + 0.5) / 10))
End Function

' Loads the real waves.ini with ast_aim_pct replaced (an empty value keeps the real one).
Function AA_LoadAim% (aalVal As String)
    Dim aalSrc As String, aalP As Long, aalQ As Long
    aalSrc = _EMBEDDED$("CFGWAVES")
    If Len(aalVal) > 0 Then
        aalP = InStr(aalSrc, Chr$(10) + "ast_aim_pct=")
        If aalP > 0 Then
            aalQ = InStr(aalP + 1, aalSrc, Chr$(10))
            If aalQ = 0 Then aalQ = Len(aalSrc) + 1
            aalSrc = Left$(aalSrc, aalP) + "ast_aim_pct=" + aalVal + Mid$(aalSrc, aalQ)
        End If
    End If
    cfgWaves = CFG_Parse$(aalSrc)
    AA_LoadAim% = ICPT_Load%
End Function

Sub AA_Reset
    Dim aarI As Integer
    For aarI = 1 To MAX_ASTEROIDS : asteroids(aarI).active = 0 : Next aarI
    For aarI = 1 To MAX_BULLETS : bullets(aarI).active = 0 : Next aarI
    player.px = 0 : player.py = 0 : player.pz = 0 : playerVY = 0 : playerVZ = 0
    lives = 100 : shieldMax = 100 : deathTimer = 0 : invTimer = 0 : rollTimer = 0 : fuelStranded = 0
    tt = 0 : spawnTimer = 0 : astFieldStart = 0 : astIdleTimer = 0 : astForceTarget = 0 : astSpawnXBias = 0
End Sub

' The dodger's look-ahead: how many rocks touch the ship (ICPT_Touch%, each rock's ASTEROIDS_HitR!)
' within AA_LOOK frames if it holds direction (ady, adz) for AA_HOLD frames and then lets go. The
' ship eases as PLAYER_Update; the rocks fly straight (the asteroid field has no bend).
Function AA_Hits% (aahDY As Integer, aahDZ As Integer)
    Dim aahK As Integer, aahI As Integer, aahN As Integer, aahSY As Single, aahSZ As Single, aahVY As Single, aahVZ As Single
    Dim aahTY As Single, aahTZ As Single, aahX As Single, aahHit(1 To MAX_ASTEROIDS) As Integer, aahUse(1 To MAX_ASTEROIDS) As Integer
    For aahI = 1 To MAX_ASTEROIDS
        If asteroids(aahI).active And asteroids(aahI).strafeCool < 10 Then
            aahUse(aahI) = (asteroids(aahI).px - player.px + asteroids(aahI).vx * AA_LOOK < 0)
        End If
    Next aahI
    aahSY = player.py : aahSZ = player.pz : aahVY = playerVY : aahVZ = playerVZ
    For aahK = 1 To AA_LOOK
        aahTY = 0 : aahTZ = 0
        If aahK <= AA_HOLD Then aahTY = aahDY * shipMaxVel : aahTZ = aahDZ * shipMaxVel
        aahVY = aahVY + (aahTY - aahVY) * PLAYER_ACCEL : aahVZ = aahVZ + (aahTZ - aahVZ) * PLAYER_ACCEL
        aahSY = aahSY + aahVY : aahSZ = aahSZ + aahVZ
        For aahI = 1 To MAX_ASTEROIDS
            If aahUse(aahI) And aahHit(aahI) = 0 Then
                aahX = asteroids(aahI).px - player.px + asteroids(aahI).vx * aahK
                If aahX > -8 Then
                    If ICPT_Touch%(aahX, asteroids(aahI).py + asteroids(aahI).vy * aahK - aahSY, asteroids(aahI).pz + asteroids(aahI).vz * aahK - aahSZ, ASTEROIDS_HitR!(aahI), boxLib(MESH_PLAYER).hx, boxLib(MESH_PLAYER).hy, boxLib(MESH_PLAYER).hz) Then
                        aahHit(aahI) = -1 : aahN = aahN + 1
                    End If
                End If
            End If
        Next aahI
    Next aahK
    AA_Hits% = aahN
End Function

' The pilot's input this frame: up, down, left, right. The dodger keeps a chosen direction for
' AA_REPLAN frames; when a ring is red it picks, of the nine (each way, or none), the one whose
' look-ahead (AA_Hits%) touches the fewest rocks, preferring to stay put.
Sub AA_Pilot (aapP As Integer, aapF As Long, aapU As Integer, aapD As Integer, aapL As Integer, aapR As Integer)
    Dim aapDY As Integer, aapDZ As Integer, aapN As Integer, aapBest As Integer
    aapU = 0 : aapD = 0 : aapL = 0 : aapR = 0
    Select Case aapP
    Case AA_WEAVER
        Select Case (aapF \ 45) Mod 4
        Case 0 : aapU = -1
        Case 1 : aapR = -1
        Case 2 : aapD = -1
        Case Else : aapL = -1
        End Select
    Case AA_DODGER
        If aaDodgeT > 0 Then
            aaDodgeT = aaDodgeT - 1
        Else
            aaDodgeY = 0 : aaDodgeZ = 0
            If ASTEROIDS_ImpactCount%(1E+6) > 0 Then   ' any rock on course to hit
                aapBest = AA_Hits%(0, 0)
                For aapDY = -1 To 1
                    For aapDZ = -1 To 1
                        If aapBest > 0 And (aapDY <> 0 Or aapDZ <> 0) Then
                            aapN = AA_Hits%(aapDY, aapDZ)
                            If aapN < aapBest Then aapBest = aapN : aaDodgeY = aapDY : aaDodgeZ = aapDZ
                        End If
                    Next aapDZ
                Next aapDY
                aaDodgeT = AA_REPLAN
            End If
        End If
        If aaDodgeY > 0 Then aapU = -1
        If aaDodgeY < 0 Then aapD = -1
        If aaDodgeZ > 0 Then aapR = -1
        If aaDodgeZ < 0 Then aapL = -1
    End Select
End Sub

' One run of the field's 80 s for pilot aarP from seed aarSeed; results in aaRedE..aaGameEnd.
Sub AA_Run (aarP As Integer, aarSeed As Long)
    Dim aarF As Long, aarI As Integer, aarFr As Single, aarY As Single, aarZ As Single, aarHit As Integer, aarT As Single
    Dim aarU As Integer, aarD As Integer, aarL As Integer, aarR As Integer, aarB As Long
    Dim aarPrevB As Integer
    Dim aarSeen(1 To MAX_ASTEROIDS) As Integer, aarPX(1 To MAX_ASTEROIDS) As Single, aarWas(1 To MAX_ASTEROIDS) As Integer
    RNG_Seed aarSeed
    AA_Reset
    aaRedE = 0 : aaRedL = 0 : aaHitE = 0 : aaHitL = 0
    aaDodgeY = 0 : aaDodgeZ = 0 : aaDodgeT = 0
    For aarF = 0 To AA_LATE_HI - 1
        For aarI = 1 To MAX_ASTEROIDS
            If asteroids(aarI).active Then
                If aarWas(aarI) = 0 Or asteroids(aarI).px > aarPX(aarI) Then aarSeen(aarI) = 0   ' a new rock in this slot
                ASTEROIDS_Intercept aarI, aarFr, aarY, aarZ, aarHit, aarT
                If aarHit And aarSeen(aarI) = 0 Then
                    aarSeen(aarI) = -1
                    If aarF >= AA_EARLY_LO And aarF < AA_EARLY_HI Then aaRedE = aaRedE + 1
                    If aarF >= AA_LATE_LO Then aaRedL = aaRedL + 1
                End If
                aarPX(aarI) = asteroids(aarI).px
            End If
            aarWas(aarI) = asteroids(aarI).active
        Next aarI

        tt = tt + 0.025 : spawnTimer = spawnTimer + 0.025
        If invTimer > 0 Then invTimer = invTimer - 1
        AA_Pilot aarP, aarF, aarU, aarD, aarL, aarR
        PLAYER_Update aarU, aarD, aarL, aarR
        ASTEROIDS_IdleWatch
        WAVE_Spawn
        aarB = aaBooms
        ASTEROIDS_Update
        If aaBooms > aarB And aarPrevB = 0 Then   ' a contact: the first frame of a run of hit frames
            If aarF >= AA_EARLY_LO And aarF < AA_EARLY_HI Then aaHitE = aaHitE + 1
            If aarF >= AA_LATE_LO Then aaHitL = aaHitL + 1
        End If
        aarPrevB = (aaBooms > aarB)
        lives = 100
    Next aarF
    aaGameEnd = rngState(RNG_GAME)
    Do While aaLastPat <> 3   ' the next run starts at pattern 0
        WAVE_SpawnAsteroidField
    Loop
End Sub

Function AA_PerMin! (aapmN As Long)
    AA_PerMin! = aapmN / (AA_SEEDS * 20 / 60)
End Function

Dim aaP As Integer, aaS As Long, aaName As String
Dim aaTRedE(1 To 3) As Long, aaTRedL(1 To 3) As Long, aaTHitE(1 To 3) As Long, aaTHitL(1 To 3) As Long
Dim aaR1E As Long, aaR1L As Long, aaH1E As Long, aaH1L As Long, aaG1 As _Unsigned Long
Dim aaFr As Single, aaY As Single, aaZ As Single, aaHit As Integer, aaN As Single, aaOk As Integer, aaT As Single
Dim aaRate As Single, aaK As Integer

Print "=== asteroid_aim_test ==="
Print ""

AA_Assert AA_LoadAim%("") <> 0, "waves.ini icpt_* and ast_aim_pct load " + icptLoadErr
AA_Assert AA_LoadAim%("5") = 0, "ast_aim_pct with one value is rejected"
AA_Assert AA_LoadAim%("5,101") = 0, "ast_aim_pct above 100 is rejected"
AA_Assert AA_LoadAim%("-1,5") = 0, "ast_aim_pct below 0 is rejected"
AA_Assert AA_LoadAim%("") <> 0, "the real waves.ini loads again"
Print "ast_aim_pct start " + AA_F$(ICPT_AimPct!(0)) + "%, end " + AA_F$(ICPT_AimPct!(1)) + "%"
AA_Assert ICPT_AimPct!(-1) = ICPT_AimPct!(0) And ICPT_AimPct!(2) = ICPT_AimPct!(1), "the share holds outside the field's progress 0..1"
cfgWaves = CFG_Parse$(_EMBEDDED$("CFGWAVES"))
AA_Assert WVT_Load% <> 0, "waves.ini wave timing loads " + wvtLoadErr

E3D_LoadMesh _EMBEDDED$("MODELS"), "BULLET", meshLib(MESH_BULLET), boxLib(MESH_BULLET)
E3D_LoadMesh _EMBEDDED$("SHIPMODELS"), "S2_PLAYER", meshLib(MESH_PLAYER), boxLib(MESH_PLAYER)
E3D_LoadMesh _EMBEDDED$("ASTMODELS"), "A2_CHUNK", meshLib(MESH_AST_CHUNK), boxLib(MESH_AST_CHUNK)
E3D_LoadMesh _EMBEDDED$("ASTMODELS"), "A2_SHARD", meshLib(MESH_AST_SHARD), boxLib(MESH_AST_SHARD)
E3D_LoadMesh _EMBEDDED$("ASTMODELS"), "A2_CRATER", meshLib(MESH_AST_CRATER), boxLib(MESH_AST_CRATER)
E3D_LoadMesh _EMBEDDED$("ASTMODELS"), "A2_SPLIT", meshLib(MESH_AST_SPLIT), boxLib(MESH_AST_SPLIT)
astShapeMesh(0) = MESH_AST_CHUNK : astShapeMesh(1) = MESH_AST_SHARD
astShapeMesh(2) = MESH_AST_CRATER : astShapeMesh(3) = MESH_AST_SPLIT

gameState = GS_PLAYING : levelType = LEVEL_ASTEROID : levelNum = 4 : debugMode = -1
dlvFAstInterval = 1

Print ""
Print "--- one aimed rock ---"
' close and fast (it would cross in 40 frames), then far and slow, from a ship parked and one gliding
aaOk = -1
For aaK = 1 To 4
    AA_Reset
    If aaK >= 3 Then playerVY = 0.1 : playerVZ = -0.08
    asteroids(1).active = -1 : asteroids(1).strafeCool = 0 : asteroids(1).life = 0
    asteroids(1).scl = 0.5 : asteroids(1).meshIdx = astShapeMesh(1)
    If aaK Mod 2 = 1 Then
        asteroids(1).px = 60 : asteroids(1).vx = -1.5 : asteroids(1).py = 9 : asteroids(1).pz = -11
    Else
        asteroids(1).px = 170 : asteroids(1).vx = -0.45 : asteroids(1).py = -8 : asteroids(1).pz = 12
    End If
    ASTEROIDS_Aim 1
    aaN = ICPT_CrossFrames!(asteroids(1).px - player.px, asteroids(1).vx)
    If aaN < ICPT_Get!(ICPT_K_SECS, levelNum) * 60 Then aaOk = 0
    ' fly it, the ship with no input, until its ring shows: red, and shown at the full horizon
    Do
        ASTEROIDS_Intercept 1, aaFr, aaY, aaZ, aaHit, aaT
        If aaFr >= 0 Then Exit Do
        PLAYER_Update 0, 0, 0, 0
        asteroids(1).px = asteroids(1).px + asteroids(1).vx
        asteroids(1).py = asteroids(1).py + asteroids(1).vy
        asteroids(1).pz = asteroids(1).pz + asteroids(1).vz
    Loop
    If aaHit = 0 Or aaFr < ICPT_Get!(ICPT_K_SECS, levelNum) * 60 - 2 Then aaOk = 0
    Print "  case" + Str$(aaK) + ": crosses in " + AA_F$(aaN) + " frames, ring first shows " + AA_F$(aaFr) + " frames out, red " + LTrim$(Str$(aaHit <> 0))
Next aaK
AA_Assert aaOk, "an aimed rock crosses no sooner than icpt_secs, and its ring shows red for the whole horizon"

Print ""
Print "--- determinism ---"
aaLastPat = 3
AA_Run AA_PARKED, 1
aaR1E = aaRedE : aaR1L = aaRedL : aaH1E = aaHitE : aaH1L = aaHitL : aaG1 = aaGameEnd
AA_Run AA_PARKED, 1
AA_Assert aaRedE = aaR1E And aaRedL = aaR1L And aaHitE = aaH1E And aaHitL = aaH1L And aaGameEnd = aaG1, "a seed repeats exactly"
aaOk = AA_LoadAim%("0,0")
AA_Run AA_PARKED, 1
AA_Assert aaGameEnd = aaG1, "with ast_aim_pct=0,0 the field draws the same RNG_GAME values"
Print "  with no aimed rocks, parked, seed 1: hit-course rocks early" + Str$(aaRedE) + ", late" + Str$(aaRedL)
aaOk = AA_LoadAim%("")

Print ""
Print "--- rates over" + Str$(AA_SEEDS) + " seeds, a minute (early: main phase's first 20 s; late: its last 20 s) ---"
For aaP = AA_PARKED To AA_DODGER
    For aaS = 1 To AA_SEEDS
        AA_Run aaP, aaS * 7919
        aaTRedE(aaP) = aaTRedE(aaP) + aaRedE : aaTRedL(aaP) = aaTRedL(aaP) + aaRedL
        aaTHitE(aaP) = aaTHitE(aaP) + aaHitE : aaTHitL(aaP) = aaTHitL(aaP) + aaHitL
    Next aaS
    Select Case aaP
    Case AA_PARKED : aaName = "parked "
    Case AA_WEAVER : aaName = "weaver "
    Case Else : aaName = "dodger "
    End Select
    Print aaName + " hit-course rocks early " + AA_F$(AA_PerMin!(aaTRedE(aaP))) + ", late " + AA_F$(AA_PerMin!(aaTRedL(aaP))) + _
          "   contacts early " + AA_F$(AA_PerMin!(aaTHitE(aaP))) + ", late " + AA_F$(AA_PerMin!(aaTHitL(aaP)))
Next aaP
Print ""

aaRate = AA_PerMin!(aaTRedE(AA_PARKED))
AA_Assert Abs(aaRate - AA_TARGET_EARLY) <= AA_TARGET_EARLY * AA_TOL, "parked, early: " + AA_F$(aaRate) + " hit-course rocks a minute, target" + Str$(AA_TARGET_EARLY) + " +/-" + Str$(Int(AA_TOL * 100)) + "%"
aaRate = AA_PerMin!(aaTRedL(AA_PARKED))
AA_Assert Abs(aaRate - AA_TARGET_LATE) <= AA_TARGET_LATE * AA_TOL, "parked, late: " + AA_F$(aaRate) + " hit-course rocks a minute, target" + Str$(AA_TARGET_LATE) + " +/-" + Str$(Int(AA_TOL * 100)) + "%"
aaRate = AA_PerMin!(aaTHitE(AA_DODGER) + aaTHitL(AA_DODGER)) / 2
AA_Assert aaRate <= AA_DODGE_MAX, "dodger: " + AA_F$(aaRate) + " contacts a minute, at most" + Str$(AA_DODGE_MAX)

Print ""
Print "Passed:" + Str$(aaPassed) + "  Failed:" + Str$(aaFailed)
If aaFailed > 0 Then System 1
System 0
