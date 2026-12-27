' rebase.bas -- "the ship is here now": moving the ship by moving the world's frame (#356)
'
' REBASE_Ship newX, newY, newZ, keepVel puts the ship at (newX, newY, newZ) in one frame, invisibly:
' the same delta goes, at once, to the ship, the follow camera (camF's lag and this frame's
' cam.POS / cam.target; camF's look-ahead is an offset from the ship and stays), the stars, the
' particles (the thruster trail included), the explosions, and the bolts, rocks and power-ups in
' flight. The frames before and after render the same apart from normal motion: nothing slides,
' swings or kinks. keepVel = 0 also stops the ship (its look-ahead then eases out as in flight).
' This is the one way to reposition the ship; never drag it there through its velocity or snap
' the camera after it.
'
' Not moved: enemies, the boss, spores and boss cuts hold their own world-space anchors and
' targets, so rebase only with no fight running (the hand-overs into and out of the slingshot come
' after a clear-out). Screen-space scenery (the planets, the moon, the HUD) needs nothing.
' Local variable prefix: rb*

Sub REBASE_Ship (rbX As Single, rbY As Single, rbZ As Single, rbKeepVel As Integer)
    Dim rbDX As Single, rbDY As Single, rbDZ As Single, rbI As Integer
    rbDX = rbX - player.px : rbDY = rbY - player.py : rbDZ = rbZ - player.pz
    player.px = rbX : player.py = rbY : player.pz = rbZ
    If rbKeepVel = 0 Then playerVY = 0 : playerVZ = 0
    camF.lagY = camF.lagY + rbDY : camF.lagZ = camF.lagZ + rbDZ
    cam.POS.x = cam.POS.x + rbDX : cam.POS.y = cam.POS.y + rbDY : cam.POS.z = cam.POS.z + rbDZ
    cam.target.x = cam.target.x + rbDX : cam.target.y = cam.target.y + rbDY : cam.target.z = cam.target.z + rbDZ
    camShiftX = camShiftX + rbDX : camShiftY = camShiftY + rbDY : camShiftZ = camShiftZ + rbDZ
    E3D_StarfieldShift rbDX, rbDY, rbDZ
    FX_Shift rbDX, rbDY, rbDZ
    XP_Shift rbDX, rbDY, rbDZ
    For rbI = 1 To MAX_BULLETS
        If bullets(rbI).active Then bullets(rbI).px = bullets(rbI).px + rbDX : bullets(rbI).py = bullets(rbI).py + rbDY : bullets(rbI).pz = bullets(rbI).pz + rbDZ
    Next rbI
    For rbI = 1 To MAX_EBULLETS
        If ebullets(rbI).active Then ebullets(rbI).px = ebullets(rbI).px + rbDX : ebullets(rbI).py = ebullets(rbI).py + rbDY : ebullets(rbI).pz = ebullets(rbI).pz + rbDZ
    Next rbI
    For rbI = 1 To MAX_ASTEROIDS
        If asteroids(rbI).active Then asteroids(rbI).px = asteroids(rbI).px + rbDX : asteroids(rbI).py = asteroids(rbI).py + rbDY : asteroids(rbI).pz = asteroids(rbI).pz + rbDZ
    Next rbI
    For rbI = 1 To MAX_POWERUPS
        If powerups(rbI).active Then powerups(rbI).px = powerups(rbI).px + rbDX : powerups(rbI).py = powerups(rbI).py + rbDY : powerups(rbI).pz = powerups(rbI).pz + rbDZ
    Next rbI
End Sub
