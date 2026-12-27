' asteroid_hit_agree_test.bas -- the intercept rings agree with the real asteroid collision (#569)
'
' Flies the real ship (PLAYER_Update, no input) against one real rock at a time (ASTEROIDS_Update,
' its real collision with the ship) on level 4, over every asteroid shape, rock scales from 0.5 to
' 4.5, a grid of lateral offsets and several rock and ship motions. Before each frame it asks the
' real ring prediction (ASTEROIDS_Intercept) what it would draw. Then it counts:
'   - hits whose ring was never red (the ring said miss, the rock hit);
'   - rocks whose ring was red when it first showed but which never touched the ship;
' by scale. Both must be 0, exactly: the collision and the prediction run the same hit test
' (ICPT_Touch%, the rock's sphere from AST_HitR! against the ship's box) on the same motion.
' Hits must rise with scale (a 4.5 rock is big, a 0.5 one small), and each shape's hit radius
' must lie between its shortest and longest half-extent. It prints the hit volumes.
'
' Build: ./tools/buildqb tests/asteroid_hit_agree_test.bas
' Run:   builds/asteroid_hit_agree_test    (exit 0 = pass, exit 1 = any failure)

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

Dim Shared ahBooms As Long

Sub DBG_Print (ahDbg As String) : End Sub
Sub TELEM_NoteFire (ahnfM As Integer) : End Sub
Sub TELEM_NoteDodge : End Sub
Sub TELEM_NoteArmour (ahnaN As Integer) : End Sub
Sub TELEM_PlayerDamaged : End Sub
Sub TELEM_BossDamage (ahbdD As Integer, ahbdL As Integer) : End Sub
Sub TELEM_PlayerDeath : End Sub
Sub TELEM_SessionEnd : End Sub
Sub TELEM_UpgradeBought (ahuItem As String, ahuLevel As Integer, ahuPrice As Long) : End Sub
Sub TELEM_CreditBonus (ahcC As Long, ahcR As Double, ahcP As Long) : End Sub
Sub TELEM_ShipBonus (ahsbS As Integer, ahsbR As Long, ahsbP As Long) : End Sub
Sub TELEM_RunFlag (ahrfR As String, ahrfL As Integer) : End Sub
Sub SND_Hit : End Sub
Sub SND_Death : End Sub
Sub SND_Shoot : End Sub
Sub SND_Boom : ahBooms = ahBooms + 1 : End Sub
Sub SND_Whoosh (ahwScl As Single) : End Sub
Sub COMBAT_InterceptRing (ahiX As Single, ahiY As Single, ahiZ As Single, ahiR As Single, ahiF As Single, ahiHit As Integer) : End Sub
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
'$INCLUDE:'../src/gameplay/intercept.bas'
'$INCLUDE:'../src/gameplay/asteroidshape.bas'
'$INCLUDE:'../src/state/asteroids.bas'

Const AH_NSCL = 8
Const AH_NMOT = 4

Dim Shared ahPassed As Integer, ahFailed As Integer
Dim Shared ahScl(1 To AH_NSCL) As Single
Dim Shared ahMVX(1 To AH_NMOT) As Single, ahMVY(1 To AH_NMOT) As Single, ahMVZ(1 To AH_NMOT) As Single
Dim Shared ahMSVY(1 To AH_NMOT) As Single, ahMSVZ(1 To AH_NMOT) As Single
Dim Shared ahCases(1 To AH_NSCL) As Long, ahHits(1 To AH_NSCL) As Long, ahRinged(1 To AH_NSCL) As Long
Dim Shared ahMissHit(1 To AH_NSCL) As Long, ahRedMiss(1 To AH_NSCL) As Long

Sub AH_Assert (ahaCond As Integer, ahaName As String)
    If ahaCond Then
        Print "PASS  " + ahaName
        ahPassed = ahPassed + 1
    Else
        Print "FAIL  " + ahaName
        ahFailed = ahFailed + 1
    End If
End Sub

Function AH_F$ (ahfV As Single)
    AH_F$ = LTrim$(Str$(Int(ahfV * 1000 + 0.5) / 1000))
End Function

' One rock of shape ahrSh and scale ahrScl, starting just inside the ring horizon offset (oy, oz)
' from the ship, with motion ahrM. Flies until it hits or has passed. Returns, by reference,
' whether it hit, whether its ring ever showed, was ever red, and was red when it first showed.
Sub AH_Fly (ahrSh As Integer, ahrScl As Single, ahrOY As Single, ahrOZ As Single, ahrM As Integer, ahrHit As Integer, ahrShown As Integer, ahrEverRed As Integer, ahrFirstRed As Integer)
    Dim ahrK As Integer, ahrFr As Single, ahrCY As Single, ahrCZ As Single, ahrRed As Integer, ahrT As Single
    For ahrK = 1 To MAX_ASTEROIDS : asteroids(ahrK).active = 0 : Next ahrK
    For ahrK = 1 To MAX_BULLETS : bullets(ahrK).active = 0 : Next ahrK
    player.px = 0 : player.py = 0 : player.pz = 0
    playerVY = ahMSVY(ahrM) : playerVZ = ahMSVZ(ahrM)
    lives = 100 : shieldMax = 100 : deathTimer = 0 : invTimer = 0 : rollTimer = 0 : fuelStranded = 0
    asteroids(1).active = -1
    asteroids(1).px = -ahMVX(ahrM) * ICPT_Get!(ICPT_K_SECS, levelNum) * 60 * 0.95
    asteroids(1).py = ahrOY : asteroids(1).pz = ahrOZ
    asteroids(1).vx = ahMVX(ahrM) : asteroids(1).vy = ahMVY(ahrM) : asteroids(1).vz = ahMVZ(ahrM)
    asteroids(1).rx = 0 : asteroids(1).ry = 0 : asteroids(1).rz = 0
    asteroids(1).drx = 0.3 : asteroids(1).dry = -0.4 : asteroids(1).drz = 0.5
    asteroids(1).scl = ahrScl : asteroids(1).meshIdx = astShapeMesh(ahrSh)
    asteroids(1).life = 0 : asteroids(1).strafeCool = 0
    ahrHit = 0 : ahrShown = 0 : ahrEverRed = 0 : ahrFirstRed = 0
    ahBooms = 0
    ahrK = 0
    Do
        If ahrK Mod 3 = 0 Then   ' every third frame keeps the run short; a ring red only in between counts as never red
            ASTEROIDS_Intercept 1, ahrFr, ahrCY, ahrCZ, ahrRed, ahrT
            If ahrFr >= 0 Then
                If ahrShown = 0 Then ahrFirstRed = ahrRed
                ahrShown = -1
                If ahrRed Then ahrEverRed = -1
            End If
        End If
        ahrK = ahrK + 1
        PLAYER_Update 0, 0, 0, 0
        ASTEROIDS_Update
        If ahBooms > 0 Then ahrHit = -1 : Exit Do
        If asteroids(1).active = 0 Then Exit Do
        If asteroids(1).px < player.px - 8 Then Exit Do
    Loop
End Sub

Dim ahI As Integer, ahSh As Integer, ahM As Integer, ahYi As Integer, ahZi As Integer
Dim ahHit As Integer, ahShown As Integer, ahEverRed As Integer, ahFirstRed As Integer
Dim ahOY As Single, ahOZ As Single, ahTotMH As Long, ahTotRM As Long, ahLine As String
Dim ahBx As E3D_AABB, ahR As Single, ahLo As Single, ahHi As Single, ahGrow As Integer
ahGrow = -1

Print "=== asteroid_hit_agree_test ==="
Print ""

cfgWaves = CFG_Parse$(_EMBEDDED$("CFGWAVES"))
AH_Assert ICPT_Load% <> 0, "waves.ini icpt_* load " + icptLoadErr

E3D_LoadMesh _EMBEDDED$("MODELS"), "ASTEROID", meshLib(MESH_ASTEROID), boxLib(MESH_ASTEROID)
E3D_LoadMesh _EMBEDDED$("MODELS"), "BULLET", meshLib(MESH_BULLET), boxLib(MESH_BULLET)
E3D_LoadMesh _EMBEDDED$("SHIPMODELS"), "S2_PLAYER", meshLib(MESH_PLAYER), boxLib(MESH_PLAYER)
E3D_LoadMesh _EMBEDDED$("ASTMODELS"), "A2_CHUNK", meshLib(MESH_AST_CHUNK), boxLib(MESH_AST_CHUNK)
E3D_LoadMesh _EMBEDDED$("ASTMODELS"), "A2_SHARD", meshLib(MESH_AST_SHARD), boxLib(MESH_AST_SHARD)
E3D_LoadMesh _EMBEDDED$("ASTMODELS"), "A2_CRATER", meshLib(MESH_AST_CRATER), boxLib(MESH_AST_CRATER)
E3D_LoadMesh _EMBEDDED$("ASTMODELS"), "A2_SPLIT", meshLib(MESH_AST_SPLIT), boxLib(MESH_AST_SPLIT)
astShapeMesh(0) = MESH_AST_CHUNK : astShapeMesh(1) = MESH_AST_SHARD
astShapeMesh(2) = MESH_AST_CRATER : astShapeMesh(3) = MESH_AST_SPLIT

gameState = GS_PLAYING : levelType = LEVEL_ASTEROID : levelNum = 4

Print "--- hit volumes ---"
Print "ship box half-extents  " + AH_F$(boxLib(MESH_PLAYER).hx) + " x " + AH_F$(boxLib(MESH_PLAYER).hy) + " x " + AH_F$(boxLib(MESH_PLAYER).hz)
Print "old asteroid box       " + AH_F$(boxLib(MESH_ASTEROID).hx) + " x " + AH_F$(boxLib(MESH_ASTEROID).hy) + " x " + AH_F$(boxLib(MESH_ASTEROID).hz)
For ahSh = 0 To AST_SHAPES - 1
    ahBx = boxLib(astShapeMesh(ahSh))
    ahR = AST_HitR!(ahBx.hx, ahBx.hy, ahBx.hz, 1)
    Print "shape" + Str$(ahSh) + " box             " + AH_F$(ahBx.hx) + " x " + AH_F$(ahBx.hy) + " x " + AH_F$(ahBx.hz) + "  hit radius per unit of scale " + AH_F$(ahR)
    ahLo = ahBx.hx : If ahBx.hy < ahLo Then ahLo = ahBx.hy
    If ahBx.hz < ahLo Then ahLo = ahBx.hz
    ahHi = ahBx.hx : If ahBx.hy > ahHi Then ahHi = ahBx.hy
    If ahBx.hz > ahHi Then ahHi = ahBx.hz
    AH_Assert ahR >= ahLo And ahR <= ahHi, "  between its shortest and longest half-extent"
    AH_Assert Abs(AST_HitR!(ahBx.hx, ahBx.hy, ahBx.hz, 4.5) - 4.5 * ahR) < 0.0001 And Abs(AST_HitR!(ahBx.hx, ahBx.hy, ahBx.hz, 0.5) - 0.5 * ahR) < 0.0001, "  and in step with the rock's scale (0.5 and 4.5)"
Next ahSh
Print ""

ahScl(1) = 0.5 : ahScl(2) = 0.8 : ahScl(3) = 1.2 : ahScl(4) = 1.6
ahScl(5) = 2.1 : ahScl(6) = 3.0 : ahScl(7) = 3.75 : ahScl(8) = 4.5
' rock vx, vy, vz and the ship's starting velocity: a field rock at rest, a fast drifting one, a
' slow one with the ship gliding, a mid one with the ship gliding the other way
ahMVX(1) = -0.6 : ahMVY(1) = 0 : ahMVZ(1) = 0 : ahMSVY(1) = 0 : ahMSVZ(1) = 0
ahMVX(2) = -1.35 : ahMVY(2) = 0.02 : ahMVZ(2) = -0.025 : ahMSVY(2) = 0 : ahMSVZ(2) = 0
ahMVX(3) = -0.5 : ahMVY(3) = -0.03 : ahMVZ(3) = 0.01 : ahMSVY(3) = 0.1 : ahMSVZ(3) = -0.08
ahMVX(4) = -0.9 : ahMVY(4) = 0 : ahMVZ(4) = 0 : ahMSVY(4) = -0.12 : ahMSVZ(4) = 0.05

For ahI = 1 To AH_NSCL
    For ahSh = 0 To AST_SHAPES - 1
        For ahM = 1 To AH_NMOT
            For ahYi = -10 To 10
                For ahZi = -10 To 10
                    ahOY = ahYi * 0.5 : ahOZ = ahZi * 0.5
                    AH_Fly ahSh, ahScl(ahI), ahOY, ahOZ, ahM, ahHit, ahShown, ahEverRed, ahFirstRed
                    ahCases(ahI) = ahCases(ahI) + 1
                    If ahHit Then ahHits(ahI) = ahHits(ahI) + 1
                    If ahEverRed Then ahRinged(ahI) = ahRinged(ahI) + 1
                    If ahHit And ahEverRed = 0 Then ahMissHit(ahI) = ahMissHit(ahI) + 1
                    If ahHit = 0 And ahFirstRed Then ahRedMiss(ahI) = ahRedMiss(ahI) + 1
                Next ahZi
            Next ahYi
        Next ahM
    Next ahSh
Next ahI

Print "--- ring vs collision, level 4, by rock scale ---"
Print "scale  cases  hits  red  never-red-but-hit  red-but-missed"
For ahI = 1 To AH_NSCL
    ahLine = AH_F$(ahScl(ahI)) + "  " + LTrim$(Str$(ahCases(ahI))) + "  " + LTrim$(Str$(ahHits(ahI))) + "  " + LTrim$(Str$(ahRinged(ahI)))
    ahLine = ahLine + "  " + LTrim$(Str$(ahMissHit(ahI))) + "  " + LTrim$(Str$(ahRedMiss(ahI)))
    Print ahLine
    ahTotMH = ahTotMH + ahMissHit(ahI) : ahTotRM = ahTotRM + ahRedMiss(ahI)
    If ahI > 1 Then
        If ahHits(ahI) <= ahHits(ahI - 1) Then ahGrow = 0
    End If
Next ahI
Print ""
AH_Assert ahGrow, "a bigger rock hits from more places: hits rise with scale"
AH_Assert ahTotMH = 0, "no rock whose ring never went red hits the ship (" + LTrim$(Str$(ahTotMH)) + " did)"
AH_Assert ahTotRM = 0, "no rock whose ring showed red misses the still-gliding ship (" + LTrim$(Str$(ahTotRM)) + " did)"

Print ""
Print LTrim$(Str$(ahPassed)) + " passed, " + LTrim$(Str$(ahFailed)) + " failed"
If ahFailed > 0 Then System 1
System 0
