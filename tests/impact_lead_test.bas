' impact_lead_test.bas -- how long before contact the impact warning fires (#568)
'
' Flies the real ship (PLAYER_Update) against real rocks (ASTEROIDS_Update) on level 4 and, each
' frame after the update, makes the game's own alert query (ASTEROIDS_ImpactCount%, ALR_ImpactFrame)
' as GS_PLAYING_Alerts does. Contact is the frame a rock first touches the ship (ICPT_Touch%, the
' test ASTEROIDS_Update makes); the lead is the frames from the warning to contact. Over shapes,
' scales, offsets and speeds, on the asteroid and combat levels (where rocks bend toward the ship),
' every rock that touches the ship must be warned alert_impact_secs ahead, within 2 frames, and so
' must each of two rocks in a row. It also prints how late a held key still clears a rock dead
' ahead at base thrust, and checks the lead leaves at least 0.25 s on top of that to react.
'
' Build: ./tools/buildqb tests/impact_lead_test.bas
' Run:   builds/impact_lead_test    (exit 0 = pass, exit 1 = any failure)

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

Sub DBG_Print (ilDbg As String) : End Sub
Sub TELEM_NoteFire (ilnfM As Integer) : End Sub
Sub TELEM_NoteDodge : End Sub
Sub TELEM_NoteArmour (ilnaN As Integer) : End Sub
Sub TELEM_PlayerDamaged : End Sub
Sub TELEM_BossDamage (ilbdD As Integer, ilbdL As Integer) : End Sub
Sub TELEM_PlayerDeath : End Sub
Sub TELEM_SessionEnd : End Sub
Sub TELEM_UpgradeBought (iluItem As String, iluLevel As Integer, iluPrice As Long) : End Sub
Sub TELEM_CreditBonus (ilcC As Long, ilcR As Double, ilcP As Long) : End Sub
Sub TELEM_ShipBonus (ilsbS As Integer, ilsbR As Long, ilsbP As Long) : End Sub
Sub TELEM_RunFlag (ilrfR As String, ilrfL As Integer) : End Sub
Sub SND_Hit : End Sub
Sub SND_Death : End Sub
Sub SND_Shoot : End Sub
Sub SND_Boom : End Sub
Sub SND_Whoosh (ilwScl As Single) : End Sub
Sub COMBAT_InterceptRing (iliX As Single, iliY As Single, iliZ As Single, iliR As Single, iliF As Single, iliHit As Integer) : End Sub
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
'$INCLUDE:'../src/gameplay/alerts.bas'

Const IL_NR = 3

Dim Shared ilPassed As Integer, ilFailed As Integer
Dim Shared ilTouchAt(1 To IL_NR) As Long, ilFireAt(1 To 64) As Long, ilNFire As Integer
Dim Shared ilSteerAt As Long, ilSteerDir As Integer

Sub IL_Assert (ilaCond As Integer, ilaName As String)
    If ilaCond Then
        Print "PASS  " + ilaName
        ilPassed = ilPassed + 1
    Else
        Print "FAIL  " + ilaName
        ilFailed = ilFailed + 1
    End If
End Sub

Function IL_F$ (ilfV As Single)
    IL_F$ = LTrim$(Str$(Int(ilfV * 1000 + 0.5) / 1000))
End Function

' Clears the field, the ship (at rest at the origin unless svy, svz) and the alert's state.
Sub IL_Reset (ilrSVY As Single, ilrSVZ As Single)
    Dim ilrK As Integer
    For ilrK = 1 To MAX_ASTEROIDS : asteroids(ilrK).active = 0 : Next ilrK
    For ilrK = 1 To MAX_BULLETS : bullets(ilrK).active = 0 : Next ilrK
    player.px = 0 : player.py = 0 : player.pz = 0
    playerVY = ilrSVY : playerVZ = ilrSVZ
    lives = 100 : shieldMax = 100 : deathTimer = 0 : invTimer = 0 : rollTimer = 0 : fuelStranded = 0
    alrImpN = 0 : alrImpCool = 0 : alrEdgeT = 0 : ilSteerAt = 0
End Sub

' Rock i of shape sh and scale scl, crossing the ship's plane in cross frames at (oy, oz), moving vx, vy, vz.
Sub IL_Rock (ilkI As Integer, ilkSh As Integer, ilkScl As Single, ilkCross As Single, ilkOY As Single, ilkOZ As Single, ilkVX As Single, ilkVY As Single, ilkVZ As Single)
    asteroids(ilkI).active = -1
    asteroids(ilkI).px = -ilkVX * ilkCross
    asteroids(ilkI).py = ilkOY - ilkVY * ilkCross : asteroids(ilkI).pz = ilkOZ - ilkVZ * ilkCross
    asteroids(ilkI).vx = ilkVX : asteroids(ilkI).vy = ilkVY : asteroids(ilkI).vz = ilkVZ
    asteroids(ilkI).rx = 0 : asteroids(ilkI).ry = 0 : asteroids(ilkI).rz = 0
    asteroids(ilkI).drx = 0.3 : asteroids(ilkI).dry = -0.4 : asteroids(ilkI).drz = 0.5
    asteroids(ilkI).scl = ilkScl : asteroids(ilkI).meshIdx = astShapeMesh(ilkSh)
    asteroids(ilkI).life = 0 : asteroids(ilkI).strafeCool = 0
End Sub

' Plays n rocks (1..n) for up to maxFr frames: each frame the update, then contact, then the alert
' query, the order a frame plays in. Records each rock's first contact frame (0: none) and every fire.
Sub IL_Play (ilpN As Integer, ilpMax As Long)
    Dim ilpK As Long, ilpI As Integer, ilpFire As Integer
    ilNFire = 0
    For ilpI = 1 To IL_NR : ilTouchAt(ilpI) = 0 : Next ilpI
    For ilpK = 1 To ilpMax
        lives = 100 : invTimer = 0 : deathTimer = 0
        If ilSteerAt > 0 And ilpK >= ilSteerAt Then PLAYER_Update (ilSteerDir = 1), 0, 0, (ilSteerDir = 2) Else PLAYER_Update 0, 0, 0, 0
        ASTEROIDS_Update
        For ilpI = 1 To ilpN
            If ilTouchAt(ilpI) = 0 And asteroids(ilpI).active Then
                If ICPT_Touch%(asteroids(ilpI).px - player.px, asteroids(ilpI).py - player.py, asteroids(ilpI).pz - player.pz, ASTEROIDS_HitR!(ilpI), boxLib(MESH_PLAYER).hx, boxLib(MESH_PLAYER).hy, boxLib(MESH_PLAYER).hz) Then ilTouchAt(ilpI) = ilpK
            End If
        Next ilpI
        lives = 100 : deathTimer = 0
        ALR_ImpactFrame ASTEROIDS_ImpactCount%(alrImpactSecs * 60), -1, ilpFire
        If ilpFire And ilNFire < 64 Then ilNFire = ilNFire + 1 : ilFireAt(ilNFire) = ilpK
    Next ilpK
End Sub

' The lead of the last fire at or before frame t (-1: none).
Function IL_Lead& (illT As Long)
    Dim illI As Integer
    IL_Lead& = -1
    For illI = 1 To ilNFire
        If ilFireAt(illI) <= illT Then IL_Lead& = illT - ilFireAt(illI)
    Next illI
End Function

Dim ilScl(1 To 5) As Single, ilMVX(1 To 4) As Single, ilMVY(1 To 4) As Single, ilMVZ(1 To 4) As Single
Dim ilMSVY(1 To 4) As Single, ilMSVZ(1 To 4) As Single
Dim ilSi As Integer, ilSh As Integer, ilM As Integer, ilYi As Integer, ilZi As Integer, ilLead As Long
Dim ilCases As Long, ilMin As Long, ilMax As Long, ilSum As Double, ilNone As Long, ilLine As String
Dim ilMMin As Long, ilMMax As Long, ilMSum As Double, ilMCases As Long, ilG As Integer, ilGap(1 To 4) As Integer
Dim ilW As Long, ilLv As Integer, ilOk As Integer, ilT As Long, ilS As Long, ilD As Integer, ilEsc As Long, ilEscWorst As Long

Print "=== impact_lead_test ==="
Print ""

cfgWaves = CFG_Parse$(_EMBEDDED$("CFGWAVES"))
IL_Assert ICPT_Load% <> 0, "waves.ini icpt_* load " + icptLoadErr
IL_Assert ALR_Load% <> 0, "waves.ini alert_* load " + alrLoadErr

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

Print "alert_impact_secs " + IL_F$(alrImpactSecs) + " (" + IL_F$(alrImpactSecs * 60) + " frames), alert_impact_cool " + IL_F$(alrImpactCool)
Print ""

ilScl(1) = 0.5 : ilScl(2) = 1.2 : ilScl(3) = 2.1 : ilScl(4) = 3.0 : ilScl(5) = 4.5
' a field rock, a fast drifting one, a slow one with the ship gliding, a mid one with it gliding the other way
ilMVX(1) = -0.6 : ilMVY(1) = 0 : ilMVZ(1) = 0 : ilMSVY(1) = 0 : ilMSVZ(1) = 0
ilMVX(2) = -1.35 : ilMVY(2) = 0.02 : ilMVZ(2) = -0.025 : ilMSVY(2) = 0 : ilMSVZ(2) = 0
ilMVX(3) = -0.45 : ilMVY(3) = -0.03 : ilMVZ(3) = 0.01 : ilMSVY(3) = 0.1 : ilMSVZ(3) = -0.08
ilMVX(4) = -0.9 : ilMVY(4) = 0 : ilMVZ(4) = 0 : ilMSVY(4) = -0.12 : ilMSVZ(4) = 0.05

ilW = CLng(alrImpactSecs * 60) : ilMin = 99999 : ilMax = -1
For ilLv = 1 To 2
    If ilLv = 1 Then levelType = LEVEL_ASTEROID : ilLine = "asteroid level" Else levelType = LEVEL_COMBAT : ilLine = "combat level (rocks bend toward the ship)"
    Print "--- one rock on course, " + ilLine + ": lead in frames by speed (min / mean / max over shapes, scales, offsets) ---"
    For ilM = 1 To 4
        ilMMin = 99999 : ilMMax = -1 : ilMSum = 0 : ilMCases = 0
        For ilSi = 1 To 5
            For ilSh = 0 To AST_SHAPES - 1
                For ilYi = -2 To 2
                    For ilZi = -2 To 2
                        IL_Reset ilMSVY(ilM), ilMSVZ(ilM)
                        IL_Rock 1, ilSh, ilScl(ilSi), ICPT_Get!(ICPT_K_SECS, levelNum) * 60 * 0.95, ilYi * 0.6 * ilLv, ilZi * 0.6 * ilLv, ilMVX(ilM), ilMVY(ilM), ilMVZ(ilM)
                        IL_Play 1, CLng(ICPT_Get!(ICPT_K_SECS, levelNum) * 60)
                        If ilTouchAt(1) > 0 Then
                            ilLead = IL_Lead&(ilTouchAt(1))
                            If ilLead < 0 Then
                                ilNone = ilNone + 1
                            Else
                                ilMCases = ilMCases + 1 : ilMSum = ilMSum + ilLead
                                If ilLead < ilMMin Then ilMMin = ilLead
                                If ilLead > ilMMax Then ilMMax = ilLead
                            End If
                        End If
                    Next ilZi
                Next ilYi
            Next ilSh
        Next ilSi
        ilLine = "rock vx " + IL_F$(ilMVX(ilM)) + ": " + LTrim$(Str$(ilMCases)) + " hits, lead " + LTrim$(Str$(ilMMin)) + " / " + IL_F$(ilMSum / ilMCases) + " / " + LTrim$(Str$(ilMMax))
        ilLine = ilLine + " frames (" + IL_F$(ilMMin / 60) + " / " + IL_F$(ilMSum / ilMCases / 60) + " / " + IL_F$(ilMMax / 60) + " s)"
        Print ilLine
        ilCases = ilCases + ilMCases : ilSum = ilSum + ilMSum
        If ilMMin < ilMin Then ilMin = ilMMin
        If ilMMax > ilMax Then ilMax = ilMMax
    Next ilM
    Print ""
Next ilLv
levelType = LEVEL_ASTEROID
Print "all: " + LTrim$(Str$(ilCases)) + " hits warned, " + LTrim$(Str$(ilNone)) + " unwarned, lead " + LTrim$(Str$(ilMin)) + " / " + IL_F$(ilSum / ilCases) + " / " + LTrim$(Str$(ilMax)) + " frames"
IL_Assert ilCases > 0 And ilNone = 0, "every rock that touches the ship was warned first"
IL_Assert ilMin >= ilW - 2 And ilMax <= ilW + 2, "  each " + LTrim$(Str$(ilW)) + " frames (alert_impact_secs) before contact, within 2 (" + LTrim$(Str$(ilMin)) + " to " + LTrim$(Str$(ilMax)) + ")"
Print ""

Print "--- two rocks on the same line, the second gap frames behind (vx -0.6, scale 1.2) ---"
ilGap(1) = 20 : ilGap(2) = 45 : ilGap(3) = 70 : ilGap(4) = 100
ilOk = -1
For ilG = 1 To 4
    IL_Reset 0, 0
    IL_Rock 1, 0, 1.2, 100, 0, 0, -0.6, 0, 0
    IL_Rock 2, 0, 1.2, 100 + ilGap(ilG), 0.3, 0, -0.6, 0, 0
    IL_Play 2, 100 + ilGap(ilG) + 20
    ilLine = "gap " + LTrim$(Str$(ilGap(ilG))) + ": fires at"
    For ilSi = 1 To ilNFire : ilLine = ilLine + Str$(ilFireAt(ilSi)) : Next ilSi
    ilLine = ilLine + "; contacts at" + Str$(ilTouchAt(1)) + Str$(ilTouchAt(2)) + "; leads "
    ilLead = -1 : If ilNFire >= 2 Then ilLead = ilTouchAt(2) - ilFireAt(2)
    ilLine = ilLine + LTrim$(Str$(ilTouchAt(1) - ilFireAt(1))) + " and "
    If ilLead >= 0 Then ilLine = ilLine + LTrim$(Str$(ilLead)) Else ilLine = ilLine + "none for the second"
    Print ilLine
    If ilNFire <> 2 Or ilTouchAt(1) = 0 Or ilTouchAt(2) = 0 Or Abs(ilTouchAt(1) - ilFireAt(1) - ilW) > 2 Or Abs(ilLead - ilW) > 2 Then ilOk = 0
Next ilG
IL_Assert ilOk, "each of two rocks in a row gets its own warning, " + LTrim$(Str$(ilW)) + " frames ahead within 2, even 20 frames apart"
Print ""

' How late a warning can come and still be acted on: a rock dead ahead of a ship at rest, base
' thrust (shipMaxVel), held straight up or right from s frames before contact; the fewest s that
' clears it. The warning's lead is this plus the time to notice it and press a key.
Print "--- the escape: frames before contact a held key still clears a rock dead ahead (vx -0.6, ship at rest, shipMaxVel " + IL_F$(shipMaxVel) + ") ---"
ilEscWorst = 0
For ilSi = 1 To 5
    IL_Reset 0, 0
    IL_Rock 1, 0, ilScl(ilSi), 110, 0, 0, -0.6, 0, 0
    IL_Play 1, 130
    ilT = ilTouchAt(1)
    ilEsc = -1
    For ilS = 1 To ilT - 1
        For ilD = 1 To 2
            If ilEsc < 0 Then
                IL_Reset 0, 0
                IL_Rock 1, 0, ilScl(ilSi), 110, 0, 0, -0.6, 0, 0
                ilSteerAt = ilT - ilS : ilSteerDir = ilD
                IL_Play 1, 130
                If ilTouchAt(1) = 0 Then ilEsc = ilS
            End If
        Next ilD
    Next ilS
    Print "scale " + IL_F$(ilScl(ilSi)) + ": contact on frame" + Str$(ilT) + ", cleared when the key goes down" + Str$(ilEsc) + " frames before (" + IL_F$(ilEsc / 60) + " s)"
    If ilEsc > ilEscWorst Then ilEscWorst = ilEsc
Next ilSi
Print "worst escape" + Str$(ilEscWorst) + " frames (" + IL_F$(ilEscWorst / 60) + " s); lead" + Str$(ilW) + " frames leaves" + Str$(ilW - ilEscWorst) + " frames (" + IL_F$((ilW - ilEscWorst) / 60) + " s) to notice and react"
IL_Assert ilW - ilEscWorst >= 15, "the lead leaves at least 0.25 s to react before the worst escape must start"
Print ""

Print LTrim$(Str$(ilPassed)) + " passed, " + LTrim$(Str$(ilFailed)) + " failed"
If ilFailed > 0 Then System 1
System 0
