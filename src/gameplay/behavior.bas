' Boss movement modes (boss.state), the OLD movement (before #432; --boss-dev B switches to it):
'   0 hunt       -- converge on player Y/Z (boss.bas also closes X to combat_dist)
'   1 evade      -- dart to BOSS_SetEvasion's target until moveTimer expires
' The rates, dart lengths and distances are each boss's knobs in assets/config/bosses.ini
' (bosscfg.bas: hunt, dart_rate, dart_frames, dart_y, dart_z, charge_cd). The NEW movement is
' the station orbit in bossmove.bas, run from boss.bas.

Sub BOSS_UpdateMovement()
    Dim bumR As Single
    boss.chargeTimer = boss.chargeTimer - 1
    If boss.chargeTimer < 0 Then boss.chargeTimer = 0
    boss.moveTimer = boss.moveTimer - 1
    If boss.moveTimer < 0 Then boss.moveTimer = 0

    Select Case boss.state
    Case 0  ' hunting: actively converge on player Y/Z
        bumR = BCF_Get!(bossCfgIdx, BCF_HUNT, boss.phase)
        boss.py = boss.py + (player.py - boss.py) * bumR
        boss.pz = boss.pz + (player.pz - boss.pz) * bumR

    Case 1  ' evading: dart to arena-wide random position
        bumR = BCF_Get!(bossCfgIdx, BCF_DART_RATE, boss.phase)
        boss.py = boss.py + (boss.targetY - boss.py) * bumR
        boss.pz = boss.pz + (boss.targetZ - boss.pz) * bumR
        If boss.moveTimer <= 0 Then boss.state = 0

    End Select
End Sub

Sub BOSS_SetEvasion(phase As Integer)
    ' dart relative to player — keeps boss inside firing cone
    Dim bseMin As Single, bseMax As Single
    bseMin = BCF_Get!(bossCfgIdx, BCF_DART_Y, 1) : bseMax = BCF_Get!(bossCfgIdx, BCF_DART_Y, 2)
    If boss.py >= player.py Then
        boss.targetY = player.py - (bseMin + RNG!(RNG_GAME) * (bseMax - bseMin))
    Else
        boss.targetY = player.py + (bseMin + RNG!(RNG_GAME) * (bseMax - bseMin))
    End If
    bseMin = BCF_Get!(bossCfgIdx, BCF_DART_Z, 1) : bseMax = BCF_Get!(bossCfgIdx, BCF_DART_Z, 2)
    If boss.pz >= player.pz Then
        boss.targetZ = player.pz - (bseMin + RNG!(RNG_GAME) * (bseMax - bseMin))
    Else
        boss.targetZ = player.pz + (bseMin + RNG!(RNG_GAME) * (bseMax - bseMin))
    End If
    boss.moveTimer = BCF_Get!(bossCfgIdx, BCF_DART_FRAMES, phase)
    boss.state = 1
End Sub
