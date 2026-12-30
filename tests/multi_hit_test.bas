' multi_hit_test.bas -- one enemy is one kill, however many shots land on it in a frame (#590)
'
' Drives the real ENEMY_Update (src/gameplay/enemy.bas) with the real hitboxes, the real shared
' state and the real gun (PLAYER_Fire). An enemy dies on its first hit; the shots after it in the
' same frame must not pay again (score, credits, stage kills, telemetry, explosion, sound), and
' must fly on, free to hit another enemy. A dead enemy must not ram the ship either.
'
' Build: ./tools/buildqb tests/multi_hit_test.bas
' Run:   builds/multi_hit_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/economy.ini':'CFGECONOMY'
$EMBED:'assets/config/upgrades.ini':'CFGUPGRADES'
$EMBED:'assets/config/abilities.ini':'CFGABILITIES'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/models.e3d':'MODELS'
$EMBED:'assets/models_ships_v2.e3d':'SHIPMODELS'
$EMBED:'assets/models_enemies_v2.e3d':'ENEMYMODELS'

Dim Shared mhBooms As Long, mhBlasts As Long, mhKillRows As Long, mhHurt As Long, mhBossTally As Long

Sub DBG_Print (mhDbg As String) : End Sub
Sub TELEM_EnemyKilled : mhKillRows = mhKillRows + 1 : End Sub
Sub TELEM_EnemyEscaped : End Sub
Sub TELEM_NoteFire (mhnfM As Integer) : End Sub
Sub TELEM_NoteDodge : End Sub
Sub TELEM_NoteArmour (mhnaN As Integer) : End Sub
Sub TELEM_PlayerDamaged : mhHurt = mhHurt + 1 : End Sub
Sub TELEM_PlayerDeath : End Sub
Sub TELEM_BossDamage (mhbdD As Integer, mhbdL As Integer) : mhBossTally = mhBossTally + 1 : End Sub
Sub TELEM_SessionEnd : End Sub
Sub TELEM_UpgradeBought (mhuItem As String, mhuLevel As Integer, mhuPrice As Long) : End Sub
Sub TELEM_CreditBonus (mhcC As Long, mhcR As Double, mhcP As Long) : End Sub
Sub TELEM_ShipBonus (mhsbS As Integer, mhsbR As Long, mhsbP As Long) : End Sub
Sub TELEM_RunFlag (mhrfR As String, mhrfL As Integer) : End Sub
Sub SND_Hit : End Sub
Sub SND_Death : End Sub
Sub SND_Shoot : End Sub
Sub SND_Boom : mhBooms = mhBooms + 1 : End Sub
Sub SND_Whoosh (mhwScl As Single) : End Sub
Dim Shared seqRunActive As Integer
Dim Shared devPullY As Single, devPullZ As Single
Dim Shared xpIdPlayer As Integer, xpIdEnemy As Integer, xpIdEnemyCol As Integer
Sub XP_Spawn (mhxI As Integer, mhxX As Single, mhxY As Single, mhxZ As Single, mhxVX As Single, mhxVY As Single, mhxVZ As Single, mhxS As Single)
    mhBlasts = mhBlasts + 1
End Sub

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/gameplay/credits.bas'
'$INCLUDE:'../src/gameplay/upgrades.bas'
'$INCLUDE:'../src/gameplay/powerups.bas'
'$INCLUDE:'../src/gameplay/wavetiming.bas'
'$INCLUDE:'../src/2d/effects.bas'
'$INCLUDE:'../src/3d/camrig.bas'
'$INCLUDE:'../src/gameplay/impact.bas'
'$INCLUDE:'../src/gameplay/player.bas'
'$INCLUDE:'../src/gameplay/enemyatk.bas'
'$INCLUDE:'../src/gameplay/enemy.bas'

Dim Shared mhPassed As Integer, mhFailed As Integer

Sub MH_Assert (mhaCond As Integer, mhaName As String)
    If mhaCond Then
        Print "PASS  " + mhaName
        mhPassed = mhPassed + 1
    Else
        Print "FAIL  " + mhaName
        mhFailed = mhFailed + 1
    End If
End Sub

Sub MH_AssertN (mhnGot As Long, mhnWant As Long, mhnName As String)
    MH_Assert mhnGot = mhnWant, mhnName + ": " + LTrim$(Str$(mhnGot)) + " (want " + LTrim$(Str$(mhnWant)) + ")"
End Sub

' An empty playfield with the ship at the origin, on a fresh stage.
Sub MH_Clear
    Dim mhcI As Integer
    For mhcI = 1 To MAX_ENEMIES : enemies(mhcI).active = 0 : enemyFireTimer(mhcI) = 1000 : Next mhcI
    For mhcI = 1 To MAX_BULLETS : bullets(mhcI).active = 0 : Next mhcI
    For mhcI = 1 To MAX_POWERUPS : powerups(mhcI).active = 0 : Next mhcI
    player.px = 0 : player.py = 0 : player.pz = 0 : player.rx = 0 : player.ry = 0 : player.rz = 0
    playerVY = 0 : playerVZ = 0
    gameState = GS_PLAYING : levelType = LEVEL_COMBAT : levelNum = 1 : stageClearT = 0
    lives = shieldMax : deathTimer = 0 : invTimer = 0 : rollTimer = 0 : diffScale = 0 : tt = 0
    score = 0 : credits = 0 : creditsEarned = 0 : stageKills = 0 : telemShotsHit = 0
    mhBooms = 0 : mhBlasts = 0 : mhKillRows = 0 : mhHurt = 0 : mhBossTally = 0
End Sub

Sub MH_Enemy (mheI As Integer, mheMesh As Integer, mheX As Single, mheY As Single, mheZ As Single)
    enemies(mheI).active = -1 : enemies(mheI).meshIdx = mheMesh : enemies(mheI).scl = 1
    enemies(mheI).px = mheX : enemies(mheI).py = mheY : enemies(mheI).pz = mheZ
    enemies(mheI).vx = 0 : enemies(mheI).vy = 0 : enemies(mheI).vz = 0
End Sub

Sub MH_Bullet (mhbI As Integer, mhbX As Single, mhbY As Single, mhbZ As Single)
    bullets(mhbI).active = -1 : bullets(mhbI).meshIdx = MESH_BULLET : bullets(mhbI).scl = 1
    bullets(mhbI).px = mhbX : bullets(mhbI).py = mhbY : bullets(mhbI).pz = mhbZ
    bullets(mhbI).vx = BULLET_SPEED : bullets(mhbI).vy = 0 : bullets(mhbI).vz = 0
    bullets(mhbI).life = 100
End Sub

Function MH_BulletsLeft&
    Dim mhlI As Integer, mhlN As Long
    For mhlI = 1 To MAX_BULLETS
        If bullets(mhlI).active Then mhlN = mhlN + 1
    Next mhlI
    MH_BulletsLeft& = mhlN
End Function

Function MH_Drops&
    Dim mhdI As Integer, mhdN As Long
    For mhdI = 1 To MAX_POWERUPS
        If powerups(mhdI).active Then mhdN = mhdN + 1
    Next mhdI
    MH_Drops& = mhdN
End Function

' Everything a kill pays, for mhpN kills.
Sub MH_Paid (mhpN As Long, mhpWhat As String)
    MH_AssertN stageKills, mhpN, mhpWhat + ": stage kills (wave progress)"
    MH_AssertN score, mhpN * SCORE_ENEMY, mhpWhat + ": score"
    MH_AssertN credits, mhpN * crKill, mhpWhat + ": credits"
    MH_AssertN creditsEarned, mhpN * crKill, mhpWhat + ": credits earned"
    MH_AssertN mhKillRows, mhpN, mhpWhat + ": enemy_killed rows"
    MH_AssertN telemShotsHit, mhpN, mhpWhat + ": shots counted as hits"
    MH_AssertN mhBlasts, mhpN, mhpWhat + ": explosions"
    MH_AssertN mhBooms, mhpN, mhpWhat + ": explosion sounds"
    MH_AssertN MH_Drops&, 0, mhpWhat + ": drops"
End Sub

' One trigger pull of a gun with mhvShots shots at one enemy mhvX ahead, flown as playing.bas
' does (move the bullets, then ENEMY_Update) until it is hit or the shots are past it.
Sub MH_Volley (mhvShots As Integer, mhvSpread As Single, mhvMesh As Integer, mhvX As Single)
    Dim mhvF As Integer, mhvI As Integer
    MH_Clear
    MH_Enemy 1, mhvMesh, mhvX, 0, 0
    gunShots = mhvShots : gunSpread = mhvSpread : fireTimer = 0 : laserEnergy = 100
    held(E3D_KEY_SPACE) = -1
    PLAYER_Fire
    held(E3D_KEY_SPACE) = 0
    For mhvF = 1 To 200
        For mhvI = 1 To MAX_BULLETS
            If bullets(mhvI).active Then
                bullets(mhvI).px = bullets(mhvI).px + bullets(mhvI).vx
                bullets(mhvI).py = bullets(mhvI).py + bullets(mhvI).vy
                bullets(mhvI).pz = bullets(mhvI).pz + bullets(mhvI).vz
            End If
        Next mhvI
        ENEMY_Update
        If enemies(1).active = 0 Then Exit Sub
    Next mhvF
End Sub

Dim mhI As Integer, mhMesh(1 To 6) As Integer, mhName(1 To 6) As String

Print "=== multi_hit_test ==="
Print ""
cfgEconomy = CFG_Parse$(_EMBEDDED$("CFGECONOMY"))
cfgUpgrades = CFG_Parse$(_EMBEDDED$("CFGUPGRADES"))
cfgAbilities = CFG_Parse$(_EMBEDDED$("CFGABILITIES"))
MH_Assert UPG_Load% <> 0, "upgrades and credit amounts load"
UPG_Reset
mhMesh(1) = MESH_ENEMY : mhName(1) = "E2_SOLO"
mhMesh(2) = MESH_ENEMY_ARROW : mhName(2) = "E2_ARROW"
mhMesh(3) = MESH_ENEMY_HLINE : mhName(3) = "E2_HLINE"
mhMesh(4) = MESH_ENEMY_VCOL : mhName(4) = "E2_VCOL"
mhMesh(5) = MESH_ENEMY_PINCER : mhName(5) = "E2_PINCER"
mhMesh(6) = MESH_ENEMY_VWEDGE : mhName(6) = "E2_VWEDGE"
For mhI = 1 To 6
    E3D_LoadMesh _EMBEDDED$("ENEMYMODELS"), mhName(mhI), meshLib(mhMesh(mhI)), boxLib(mhMesh(mhI))
    boxLib(mhMesh(mhI)).hx = boxLib(mhMesh(mhI)).hx * HIT_SCALE   ' as GAME_InitMeshes does
    boxLib(mhMesh(mhI)).hy = boxLib(mhMesh(mhI)).hy * HIT_SCALE
    boxLib(mhMesh(mhI)).hz = boxLib(mhMesh(mhI)).hz * HIT_SCALE
Next mhI
E3D_LoadMesh _EMBEDDED$("MODELS"), "BULLET", meshLib(MESH_BULLET), boxLib(MESH_BULLET)
E3D_LoadMesh _EMBEDDED$("SHIPMODELS"), "S2_PLAYER", meshLib(MESH_PLAYER), boxLib(MESH_PLAYER)
MH_Assert boxLib(MESH_ENEMY).hz > 0.9 And boxLib(MESH_BULLET).hx > 0.2 And boxLib(MESH_PLAYER).hx > 0.8, "the real hitboxes load, enemies at the game's hit scale"

Print ""
Print "--- one shot, one enemy ---"
MH_Clear
MH_Enemy 1, MESH_ENEMY, 20, 0, 0
MH_Bullet 1, 20, 0, 0
ENEMY_Update
MH_Paid 1, "one shot"
MH_AssertN MH_BulletsLeft&, 0, "one shot: used up"

Print ""
Print "--- two shots on one enemy in the same frame ---"
MH_Clear
MH_Enemy 1, MESH_ENEMY, 20, 0, 0
MH_Bullet 1, 20, 0, -TWIN_GAP
MH_Bullet 2, 20, 0, TWIN_GAP
ENEMY_Update
MH_Paid 1, "two shots"
MH_AssertN MH_BulletsLeft&, 1, "two shots: the second flies on"

Print ""
Print "--- the shot that flies on can hit another enemy ---"
MH_Enemy 2, MESH_ENEMY, 21.5, 0, 0
For mhI = 1 To 5
    bullets(2).px = bullets(2).px + bullets(2).vx
    ENEMY_Update
Next mhI
MH_Paid 2, "second enemy behind the first"
MH_AssertN MH_BulletsLeft&, 0, "second enemy behind the first: both shots used"
MH_Clear
MH_Enemy 1, MESH_ENEMY, 20, 0, 0
MH_Enemy 2, MESH_ENEMY, 20, 0, 0
MH_Bullet 1, 20, 0, -TWIN_GAP
MH_Bullet 2, 20, 0, TWIN_GAP
ENEMY_Update
MH_Paid 2, "two shots on two overlapping enemies"
MH_AssertN MH_BulletsLeft&, 0, "two shots on two overlapping enemies: both used"

Print ""
Print "--- the real gun: one trigger pull at one enemy of each type ---"
For mhI = 1 To 6
    MH_Volley 1, 0, mhMesh(mhI), 20
    MH_AssertN stageKills, 1, "single shot, " + mhName(mhI) + ": kills"
    MH_Volley 2, 0, mhMesh(mhI), 20
    MH_AssertN stageKills, 1, "twin cannons, " + mhName(mhI) + ": kills"
    MH_AssertN MH_BulletsLeft&, 1, "twin cannons, " + mhName(mhI) + ": shots flying on"
    MH_Volley 3, 0.08, mhMesh(mhI), 6
    MH_AssertN stageKills, 1, "spread shot up close, " + mhName(mhI) + ": kills"
    MH_AssertN MH_BulletsLeft&, 2, "spread shot up close, " + mhName(mhI) + ": shots flying on"
Next mhI

Print ""
Print "--- an enemy shot down as it reaches the ship does not ram it ---"
MH_Clear
MH_Enemy 1, MESH_ENEMY, 1, 0, 0
ENEMY_Update
MH_AssertN mhHurt, 1, "not shot: it rams the ship"
MH_AssertN mhBossTally, 1, "not shot: one hit in a boss fight's tally"
MH_AssertN stageKills, 0, "not shot: ramming is not a kill"
MH_Clear
MH_Enemy 1, MESH_ENEMY, 1, 0, 0
MH_Bullet 1, 1, 0, 0
ENEMY_Update
MH_AssertN mhHurt, 0, "shot down: no damage to the ship"
MH_AssertN mhBossTally, 0, "shot down: no hit in a boss fight's tally"
MH_Paid 1, "shot down at the ship"

Print ""
Print LTrim$(Str$(mhPassed)) + " passed, " + LTrim$(Str$(mhFailed)) + " failed"
If mhFailed > 0 Then System 1
System 0
