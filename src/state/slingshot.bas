' slingshot.bas (state) -- plays the moon slingshot stage (#356, prototype) inside GS_PLAYING
'
' levelType = LEVEL_SLINGSHOT. The rules live in src/gameplay/slingshot.bas (SLG_), the tuning in
' assets/config/slingshot.ini, the moon's surface in src/2d/planetgen.bas (PGN_). Called from
' src/state/playing.bas (update, fuel, camera, drawing) and src/gameplay/wave.bas (debris);
' everything is frame-stepped, debris uses RNG_GAME only, the effects fixed hashes (PGN_Hash!).
'   SLINGSHOT_Update     after PLAYER_Update: progress, gravity, the gauge, the outcome, transitions, the
'                        exit after the success (SLGS_EXIT: no input; the view, the HUD and the moon eased
'                        back over slg_exit_frames, then SLINGSHOT_Handover frees the moon and starts combat),
'                        the trajectory ahead (slgsPathX/Lat/Phi) and the debris bent along it; then
'                        SLINGSHOT_Sound: the wind, roar and the crack at the launch's peak (SND_SlgFrame, snd.bas), and the
'                        --slingshot-dev A/B (K: the new sound or the old)
'   SLINGSHOT_Fuel       in place of the open-flight fuel burn
'   SLINGSHOT_Spawn      from WAVE_Spawn: sparse debris placed around the pocket
'   SLINGSHOT_Camera     in place of the look-at: offsets, roll, FOV (cam.up and projMat stay untouched)
'                        (two views: rolled for the scenery, unrolled for the play layer)
'   SLINGSHOT_DrawBack   after the starfield, before the 3D scene: star sweep/streaks (redshifted with the launch),
'                        the plaid at the launch's peak (SLINGSHOT_DrawPlaid), the stars
'                        pulled into the wormhole, the moon, the wormhole's tendrils and edge pull, the launch's
'                        red wash over that scenery, the gates ahead and the ship-plane brackets (so the ship
'                        and debris draw over them);
'                        while skimming the limb, the atmospheric heating's glow along the limb, and
'                        the plasma glow and bow shock around the ship, under the gates; then the
'                        ghosts. From the limb glow on it projects through the play layer's view
'   SLINGSHOT_DrawPocket after the scene: the heat's sparks, the debris intercept rings, then the
'                        steer arrow, clear of the ship
'   SLINGSHOT_DrawHud    after the HUD: the gauge, phase, warnings, the wormhole and dive overlays,
'                        and under --slingshot-dev the A/B's label
' Local variable prefix: ss*

Const SLGS_FLY = 0
Const SLGS_WARP = 1
Const SLGS_DIVE = 2
Const SLGS_EXIT = 3
Const SLGS_BONUS = 1000
Const SLGS_PATH_STEP = 2
Const SLGS_PATH_MAX = 400
Const SLGS_MOON_TURN = 1.9
Const SLGS_WARP_ROWS = 30

Dim Shared slgsFrame As Long, slgsTotal As Long, slgsP As Single
Dim Shared slgsPhase As Integer, slgsT As Integer, slgsLoops As Integer, slgsShips As Integer
Dim Shared slgsScroll As Single, slgsDebrisT As Single, slgsInside As Integer
Dim Shared slgsRoll As Single, slgsWarnI As Single, slgsLift As Single
' the exit (SLGS_EXIT): its frame and progress u, and what it eases back from (taken at its start)
Dim Shared slgsExF As Long, slgsExU As Single, slgsExRoll0 As Single, slgsExLift0 As Single, slgsExSign As Single
' the sound (SLINGSHOT_Sound): last frame's launch axis (SLG_LaunchC!: the crack at its peak), the roar held from before the
' release, and the --slingshot-dev A/B (-1: the old sound, the one-shot whooshes alone)
Dim Shared slgsSndC As Single, slgsSndRoar As Single, slgsSndOld As Integer, slgsSndKWas As Integer
' the 1UP (#378): one is due once the wormhole's swirl has cleared; --slingshot-dev L (last frame held)
Dim Shared slgsOneUpReq As Integer, slgsLoopKWas As Integer
' the approach beat (#356): the moon's show carried into the stage, and frames since a lead-in's stage began
Dim Shared slgsCarry As Single, slgsEnterF As Long
' where the pocket's start is, from the pocket's own frame: in the approach beat, the ship (the
' stage's frame is rebased onto it at the hand-over, REBASE_Ship), so the moon is placed as the
' stage will place it; 0 in the stage
Dim Shared slgsAnchorY As Single, slgsAnchorZ As Single
' the waypoint giant behind the moon (#356): where it starts (screen), its radius and opacity; --slingshot-dev D (last frame held)
Dim Shared slgsGX0 As Single, slgsGY0 As Single, slgsGR0 As Single, slgsGA0 As Single, slgsGiantKWas As Integer
Dim Shared slgsGTY As Single, slgsGTZ As Single   ' the giant's direction on the sky at the stage's start: (1, tan up, tan right)
Dim Shared slgsGiantShownA As Single   ' the giant's opacity last frame if it showed on screen, else 0 (a drop from above 0.05 is a pop)
' the frame's two views: rolled for the scenery, unrolled for the play layer (slg_roll_scenery_only)
Dim Shared slgsVpRoll As E3D_Matrix4, slgsVpLevel As E3D_Matrix4
' the trajectory ahead, every SLGS_PATH_STEP units (SLINGSHOT_Path), and each debris rock's rail Y/Z
Dim Shared slgsPathN As Integer, slgsPathX(0 To SLGS_PATH_MAX) As Single, slgsPathLat(0 To SLGS_PATH_MAX) As Single, slgsPathPhi(0 To SLGS_PATH_MAX) As Single
Dim Shared slgsAstY(1 To MAX_ASTEROIDS) As Single, slgsAstZ(1 To MAX_ASTEROIDS) As Single
' the moon this frame (screen), and its fade-in once its surface (built a slice a frame) is ready
Dim Shared slgsMoonX As Single, slgsMoonY As Single, slgsMoonR As Single, slgsMoonDX As Single, slgsMoonDY As Single
Dim Shared slgsMoonFade As Single, slgsMoonShow As Single, slgsTick As Long
' the wormhole's per-pixel swirl: phase (0..1023 of a turn) and weight for each screen pixel
ReDim Shared slgsWPh(0) As Integer, slgsWW(0) As Integer
Dim Shared slgsSin(0 To 1023) As Single, slgsWarpReady As Integer, slgsWarpRow As Long
' atmospheric heating: the heat shown (SLG_Heat!, eased) and the hot sparks streaking back, their
' X ahead of the ship, Y/Z in the world, velocity, age and life in frames
Const SLGS_SPARKS = 32
Dim Shared slgsHeat As Single
Dim Shared slgsSkX(1 To SLGS_SPARKS) As Single, slgsSkY(1 To SLGS_SPARKS) As Single, slgsSkZ(1 To SLGS_SPARKS) As Single
Dim Shared slgsSkVX(1 To SLGS_SPARKS) As Single, slgsSkVY(1 To SLGS_SPARKS) As Single, slgsSkVZ(1 To SLGS_SPARKS) As Single
Dim Shared slgsSkAge(1 To SLGS_SPARKS) As Integer, slgsSkLife(1 To SLGS_SPARKS) As Integer

' The stage's first frame after SEQ_Advance (slgStartReq) and every restart.
Sub SLINGSHOT_Begin
    slgsLoops = 0
    slgsShips = shipLives
    SLINGSHOT_Restart slgFromLead
    ' from the approach beat: the moon shows as the lead-in left it, the gates and HUD fade in
    slgsEnterF = slgEnterFrames
    If slgFromLead Then slgsCarry = slgLeadMoonShow : slgsEnterF = 0
    ' the giant: from where the beat left it, or (a --scene start) where slg_giant_* puts it; none without one
    ' and its direction on the sky: straight down the rail, where combat draws it, or the --scene spot's
    If slgFromLead Then
        slgsGA0 = 0 : slgsGTY = 0 : slgsGTZ = 0 : slgsGiantShownA = 0
        If stageBgBody = SEQ_BG_WAYPOINT Then slgsGX0 = planetBgX : slgsGY0 = planetBgY : slgsGR0 = planetBgR : slgsGA0 = 1 - planetBgAlpha / 255
    Else
        slgsGX0 = slgGiantX * scrW : slgsGY0 = slgGiantY * scrH : slgsGR0 = slgGiantR : slgsGA0 = slgGiantAlpha
        slgsGTY = -CAM_SkyTan!(slgsGY0 - scrH / 2) : slgsGTZ = CAM_SkyTan!(slgsGX0 - scrW / 2) : slgsGiantShownA = 0
    End If
    slgsPhase = SLGS_FLY
    If pgnStage = 0 Then PGN_Begin slgMoonSeed, slgMoonCraters, SLGS_MOON_TURN
    SND_SlgStop : slgsSndC = 0 : slgsSndRoar = 0
    SLINGSHOT_WarpTables
End Sub

' Back to the stage start: progress 0, the ship on the pocket's first centre, a full gauge, no debris.
' The ship is put there by moving the frame (REBASE_Ship), so the view does not jump; ssrKeep keeps
' its velocity (entered from the approach beat), else it is stopped (a restart in the stage).
Sub SLINGSHOT_Restart (ssrKeep As Integer)
    Dim ssrI As Integer
    slgsTotal = CLng(SLG_Secs!(settingNerf) * 60)
    slgsFrame = 0 : slgsP = 0 : slgsScroll = 0
    slgsDebrisT = 90
    REBASE_Ship player.px, SLG_PocketY!(0), SLG_PocketZ!(0), ssrKeep
    slgsAnchorY = 0 : slgsAnchorZ = 0
    SLG_GaugeReset
    slgsInside = -1 : slgsWarnI = 0
    SLINGSHOT_HeatOff
    For ssrI = 1 To MAX_ASTEROIDS : asteroids(ssrI).active = 0 : Next ssrI
    For ssrI = 1 To MAX_BULLETS : bullets(ssrI).active = 0 : Next ssrI
    For ssrI = 1 To MAX_POWERUPS : powerups(ssrI).active = 0 : Next ssrI
    slgsCarry = 0
    slgsOneUpReq = 0
    SLINGSHOT_Path
End Sub

' The trajectory ahead of the ship at this frame's progress, out to the farthest gate.
Sub SLINGSHOT_Path
    Dim sspK As Integer, sspX As Single, sspL As Single, sspF As Single
    slgsPathN = Int((slgRingCount * slgRingGap + 4) / SLGS_PATH_STEP) + 1
    If slgsPathN > SLGS_PATH_MAX Then slgsPathN = SLGS_PATH_MAX
    sspX = 0 : sspL = 0 : sspF = 0
    slgsPathX(0) = 0 : slgsPathLat(0) = 0 : slgsPathPhi(0) = 0
    For sspK = 1 To slgsPathN
        SLG_PathStep slgsP, (sspK - 1) * SLGS_PATH_STEP, SLGS_PATH_STEP, sspX, sspL, sspF
        slgsPathX(sspK) = sspX : slgsPathLat(sspK) = sspL : slgsPathPhi(sspK) = sspF
    Next sspK
End Sub

' A point of the bent trajectory: (across, along) the pocket-plane offset from the rail (across and
' along the moon direction) at distance d ahead, to world (x, y, z); phi is the path's turn there.
Sub SLINGSHOT_PathPoint (sspD As Single, sspAcross As Single, sspAlong As Single, sspWX As Single, sspWY As Single, sspWZ As Single, sspPhi As Single)
    Dim sspI As Integer, sspF As Single, sspX As Single, sspL As Single
    sspF = sspD / SLGS_PATH_STEP
    If sspF < 0 Then sspF = 0
    If sspF > slgsPathN - 0.001 Then sspF = slgsPathN - 0.001
    sspI = Int(sspF) : sspF = sspF - sspI
    sspX = slgsPathX(sspI) + (slgsPathX(sspI + 1) - slgsPathX(sspI)) * sspF
    sspL = slgsPathLat(sspI) + (slgsPathLat(sspI + 1) - slgsPathLat(sspI)) * sspF
    sspPhi = slgsPathPhi(sspI) + (slgsPathPhi(sspI + 1) - slgsPathPhi(sspI)) * sspF
    If sspD < 0 Then sspX = sspD
    sspWX = player.px + sspX - sspAlong * Sin(sspPhi)
    sspL = sspL + sspAlong * Cos(sspPhi)
    sspWY = sspAcross * slgMoonZ + sspL * slgMoonY
    sspWZ = -sspAcross * slgMoonY + sspL * slgMoonZ
End Sub

' A debris rock, kept on its rail Y/Z, drawn where the bent trajectory puts it (no bend at the ship,
' so what it hits is unchanged).
Sub SLINGSHOT_BendRock (ssbI As Integer)
    Dim ssbX As Single, ssbY As Single, ssbZ As Single, ssbF As Single
    SLINGSHOT_PathPoint asteroids(ssbI).px - player.px, slgsAstY(ssbI) * slgMoonZ - slgsAstZ(ssbI) * slgMoonY, slgsAstY(ssbI) * slgMoonY + slgsAstZ(ssbI) * slgMoonZ, ssbX, ssbY, ssbZ, ssbF
    If asteroids(ssbI).px - player.px > 0 Then
        asteroids(ssbI).py = ssbY : asteroids(ssbI).pz = ssbZ
    Else
        asteroids(ssbI).py = slgsAstY(ssbI) : asteroids(ssbI).pz = slgsAstZ(ssbI)
    End If
End Sub

Sub SLINGSHOT_Update
    Dim ssuG As Single, ssuO As Integer, ssuI As Integer, ssuK As Single, ssuSw As Single, ssuW As Single

    If slgStartReq Then slgStartReq = 0 : SLINGSHOT_Begin
    slgsTick = slgsTick + 1
    If slgsEnterF < slgEnterFrames Then slgsEnterF = slgsEnterF + 1
    ' the moon's surface, a slice a frame until it is ready; then it may show (slg_moon_ready_frames)
    If pgnStage > 0 And pgnReady = 0 Then ssuO = PGN_Step%
    SLINGSHOT_WarpTables
    If pgnReady And slgsMoonFade < 1 Then slgsMoonFade = slgsMoonFade + 1 / slgMoonReadyFrames
    If slgsMoonFade > 1 Then slgsMoonFade = 1
    ' a ship was lost here (the moon, or debris): this level type restarts the stage
    If shipLives <> slgsShips Then
        slgsShips = shipLives
        SLINGSHOT_Restart 0
        slgsPhase = SLGS_FLY
        Exit Sub
    End If

    ' stars sweep away from the moon as the path curves toward it, and rush past at the slingshot
    ssuSw = slgStarSweep * SLG_Round!(slgsP)
    ssuK = SLINGSHOT_SlingK!
    For ssuI = 1 To E3D_sfCount
        E3D_sfY(ssuI) = E3D_sfY(ssuI) - slgMoonY * ssuSw
        E3D_sfZ(ssuI) = E3D_sfZ(ssuI) - slgMoonZ * ssuSw
        If E3D_sfY(ssuI) - E3D_sfLastCamY > E3D_sfRY(ssuI) * 0.5 Then E3D_sfY(ssuI) = E3D_sfY(ssuI) - E3D_sfRY(ssuI)
        If E3D_sfY(ssuI) - E3D_sfLastCamY < -E3D_sfRY(ssuI) * 0.5 Then E3D_sfY(ssuI) = E3D_sfY(ssuI) + E3D_sfRY(ssuI)
        If E3D_sfZ(ssuI) - E3D_sfLastCamZ > E3D_sfRZ(ssuI) * 0.5 Then E3D_sfZ(ssuI) = E3D_sfZ(ssuI) - E3D_sfRZ(ssuI)
        If E3D_sfZ(ssuI) - E3D_sfLastCamZ < -E3D_sfRZ(ssuI) * 0.5 Then E3D_sfZ(ssuI) = E3D_sfZ(ssuI) + E3D_sfRZ(ssuI)
        E3D_sfX(ssuI) = E3D_sfX(ssuI) + E3D_sfVX(ssuI) * 5 * ssuK
    Next ssuI

    Select Case slgsPhase
        Case SLGS_FLY
            slgsFrame = slgsFrame + 1
            slgsP = slgsFrame / slgsTotal
            If slgsP > 1 Then slgsP = 1
            slgsScroll = slgsScroll + SLG_Speed!(settingNerf)
            ssuG = SLG_Gravity!(slgsP)
            player.py = player.py + ssuG * slgMoonY
            player.pz = player.pz + ssuG * slgMoonZ
            slgsInside = SLG_Inside%(player.py, player.pz, slgsP)
            SLG_GaugeStep slgsInside, SLG_OutDist!(player.py, player.pz, slgsP), settingNerf
            ' the wormhole's pull at the screen edge: strong while drifting out to it
            ssuW = 0
            If slgsInside = 0 And SLG_Side!(player.py, player.pz, slgsP) < 0 Then ssuW = 1
            slgsWarnI = slgsWarnI + (ssuW - slgsWarnI) * 0.06
            ssuO = SLG_Outcome%(slgsP, player.py, player.pz, settingNerf)
            Select Case ssuO
                Case SLG_DIVE
                    slgsPhase = SLGS_DIVE : slgsT = 0
                    TELEM_PhaseNote "dive"
                    SND_Whoosh 3.0
                Case SLG_WORMHOLE
                    slgsPhase = SLGS_WARP : slgsT = 0
                    TELEM_PhaseNote "wormhole"
                    SND_Whoosh 2.0
                Case SLG_SUCCESS
                    TELEM_PhaseNote "success"
                    SLINGSHOT_Success
                    Exit Sub
            End Select
        Case SLGS_WARP
            ' the wormhole takes the ship: pulled outward and spun; the stage restarts at the midpoint
            slgsT = slgsT + 1
            If slgsT < slgWarpFrames \ 2 Then
                player.py = player.py - slgMoonY * 0.12
                player.pz = player.pz - slgMoonZ * 0.12
            End If
            player.rx = player.rx + 18
            If slgsT = slgWarpFrames \ 2 Then
                slgsLoops = slgsLoops + 1
                SLINGSHOT_Restart 0
                slgsOneUpReq = SLG_OneUpDue%(slgsLoops, -1)
                fxFlashTimer = 6
            End If
            If slgsT >= slgWarpFrames Then
                slgsPhase = SLGS_FLY
                If slgsOneUpReq Then slgsOneUpReq = 0 : SLINGSHOT_OneUp
            End If
        Case SLGS_DIVE
            ' an uncontrolled dive: the ship falls toward the moon, then it is lost
            slgsT = slgsT + 1
            player.py = player.py + slgMoonY * 0.06 * (1 + slgsT * 0.1)
            player.pz = player.pz + slgMoonZ * 0.06 * (1 + slgsT * 0.1)
            player.rz = player.rz - 6
            fxShakeTimer = 2 + slgsT \ 10
            If slgsT >= slgDiveFrames Then
                telemDeathCause = "moon"
                rollTimer = 0
                PLAYER_TakeDamage lives, SHAKE_COLLISION, FLASH_COLLISION
                If deathTimer = 0 And gameOver = 0 Then
                    ' --god: no ship is lost, the stage still restarts
                    SLINGSHOT_Restart 0
                    fxFlashTimer = 10
                End If
                slgsPhase = SLGS_FLY
            End If
        Case SLGS_EXIT
            ' out of the well: no input (SLINGSHOT_InputOff%), so the ship slows as in flight with the
            ' keys let go; the hand-over rebases it onto combat's centre
            slgsExF = slgsExF + 1
            slgsExU = SLG_ExitU!(slgsExF)
            If slgsExF >= slgExitFrames Then SLINGSHOT_Handover : Exit Sub
    End Select

    SLINGSHOT_Path
    SLINGSHOT_Heat
    SLINGSHOT_Sound
    For ssuI = 1 To MAX_ASTEROIDS
        If asteroids(ssuI).active Then SLINGSHOT_BendRock ssuI
    Next ssuI
End Sub

' Held the pocket through the rounding: the bonus, then the exit hands the stage over to the rest
' of the level (SLINGSHOT_Handover) over slg_exit_frames, from the roll and lift the view has now.
Sub SLINGSHOT_Success
    Dim sssI As Integer
    For sssI = 1 To MAX_ASTEROIDS : asteroids(sssI).active = 0 : Next sssI
    score = score + SLGS_BONUS
    slgsPhase = SLGS_EXIT
    slgsExF = 0 : slgsExU = 0
    slgsExRoll0 = slgsRoll : slgsExLift0 = slgsLift
    ' the moon swings round toward the bottom of the view the shorter way
    If slgsMoonDX >= 0 Then slgsExSign = 1 Else slgsExSign = -1
    ' the launch peaks on this frame (u = 0): its crack and the swell's top land here
    SLINGSHOT_Sound
End Sub

' The end of the exit: the moon's surface and the wormhole's tables are freed, then the sequence
' moves on (level 2's combat). A combat start after a slingshot keeps the stars (SEQ_Advance), waits
' slg_exit_grace seconds longer for its first wave and fades the crosshair in (slgExitT, hud.bas).
Sub SLINGSHOT_Handover
    SLINGSHOT_Free
    ' combat flies about the lane's centre: the frame moves there, the ship and the view stay put
    REBASE_Ship player.px, 0, 0, -1
    slgsPhase = SLGS_FLY
    SEQ_Advance
    If levelType = LEVEL_COMBAT And gameState = GS_PLAYING Then
        spawnTimer = -slgExitGrace * 60 * WVT_TICK
        slgExitT = slgExitCrossFrames
    End If
End Sub

' The moon's surface in the combat before a slingshot (the moon shows in front of the waypoint
' giant from the start of it, #356): built a slice a frame, then faded in over slg_moon_ready_frames.
Sub SLINGSHOT_MoonPrep
    Dim ssmpO As Integer
    If pgnStage = 0 Then PGN_Begin slgMoonSeed, slgMoonCraters, SLGS_MOON_TURN
    If pgnStage > 0 And pgnReady = 0 Then ssmpO = PGN_Step%
    If pgnReady And slgsMoonFade < 1 Then slgsMoonFade = slgsMoonFade + 1 / slgMoonReadyFrames
    If slgsMoonFade > 1 Then slgsMoonFade = 1
End Sub

' One frame of the approach beat (slgLeadF, from frame 1 at the end of the clear-out of the combat
' before a slingshot; SEQ_Advance enters the slingshot after slg_lead_frames): the rocks still out
' shrink away (SLG_LeadRocks!), none left at the hand-over; the ship flies as in combat, and the
' stage's frame starts wherever it is (the pocket's start anchored on it here, the frame rebased
' onto the pocket at the hand-over), so the stage begins on the same view.
Sub SLINGSHOT_Lead
    Dim sslU As Single, sslI As Integer, sslK0 As Single, sslK As Single
    If slgLeadF = 1 Then
        slgsPhase = SLGS_FLY : slgsP = 0
        slgsEnterF = 0
    End If
    sslK0 = SLG_LeadRocks!(SLG_LeadU!(slgLeadF))
    If slgLeadF < slgLeadFrames Then slgLeadF = slgLeadF + 1
    SLINGSHOT_MoonPrep
    sslU = SLG_LeadU!(slgLeadF)
    ' the rocks: each shrunk by this frame's share of what is left, gone from slg_lead_rock_end
    sslK = SLG_LeadRocks!(sslU)
    For sslI = 1 To MAX_ASTEROIDS
        If asteroids(sslI).active Then
            If sslK <= 0 Or sslK0 <= 0 Then
                asteroids(sslI).active = 0
            ElseIf sslK < sslK0 Then
                asteroids(sslI).scl = asteroids(sslI).scl * sslK / sslK0
            End If
        End If
    Next sslI
    slgsAnchorY = player.py - SLG_PocketY!(0) : slgsAnchorZ = player.pz - SLG_PocketZ!(0)
    slgsCarry = SLG_LeadMoon!(sslU)
End Sub

' The moon in front of the waypoint giant, in the combat before a slingshot and its approach beat
' (#356): drawn from when the giant shows, placed off it (SLG_CombatMoonAt) and lit as the giant
' is; in the beat it moves, from slg_lead_moon_start, to where the stage's approach places it
' (SLINGSHOT_MoonAt at progress 0, through combat's own view) at the brightness it hands over.
Sub SLINGSHOT_DrawCombatMoon
    Dim sscmX As Single, sscmY As Single, sscmR As Single, sscmB As Single, sscmW As Single
    Dim sscmOX As Single, sscmOY As Single, sscmLX As Single, sscmLY As Single, sscmOk As Integer
    If planetTimer > 0 Or planetBgR < 1 Then Exit Sub
    ' on the sky beside the giant (straight down the rail): its offset turned into a direction
    SLG_CombatMoonAt 0, 0, planetBgR, sscmOX, sscmOY, sscmR
    CAM_SkyAt vpMat, 1, -CAM_SkyTan!(sscmOY), CAM_SkyTan!(sscmOX), sscmX, sscmY, sscmOk
    If sscmOk = 0 Then Exit Sub
    If camLegacy Then
        SLG_CombatMoonAt planetBgX, planetBgY, planetBgR, sscmLX, sscmLY, sscmR
        CAM_SkyNote Sqr((sscmLX - sscmX) ^ 2 + (sscmLY - sscmY) ^ 2), 0
        sscmX = sscmLX : sscmY = sscmLY
    End If
    sscmB = (1 - planetBgAlpha / 255) * slgsMoonFade
    If slgLeadF > 0 Then
        slgsVpLevel = vpMat : slgsVpRoll = vpMat
        SLINGSHOT_MoonAt
        sscmW = SLG_Smooth!(slgLeadMoonStart, 1, SLG_LeadU!(slgLeadF))
        sscmX = sscmX + (slgsMoonX - sscmX) * sscmW
        sscmY = sscmY + (slgsMoonY - sscmY) * sscmW
        sscmR = sscmR + (slgsMoonR - sscmR) * sscmW
        sscmB = sscmB + (slgsMoonShow - sscmB) * sscmW
    End If
    slgsMoonX = sscmX : slgsMoonY = sscmY : slgsMoonR = sscmR : slgsMoonShow = sscmB
    SLINGSHOT_DrawMoon
End Sub

' The beat's card, as the exit's: SLINGSHOT AHEAD and FIND THE Q ZONE over a dim band (SLG_LeadCard!).
Sub SLINGSHOT_DrawLeadCard
    Dim sslA As Single, sslAl As Integer
    sslA = SLG_LeadCard!(SLG_LeadU!(slgLeadF))
    sslAl = Int(255 * sslA)
    If sslAl <= 0 Then Exit Sub
    _DEST backBuffer
    Line (0, scrH \ 2 - 62)-(scrW - 1, scrH \ 2 - 22), _RGBA(0, 0, 10, Int(110 * sslA)), BF
    FONT_PrintCenteredAlpha fontPalette(15), backBuffer, "SLINGSHOT AHEAD", scrH \ 2 - 54, scrW, sslAl
    FONT_PrintCenteredAlpha fontPalette(11), backBuffer, "FIND THE Q ZONE", scrH \ 2 - 36, scrW, sslAl
End Sub

' Frees what the stage built for itself; SLINGSHOT_Begin builds it again on the next entry.
Sub SLINGSHOT_Free
    PGN_Free
    SND_SlgStop
    ReDim slgsWPh(0) As Integer, slgsWW(0) As Integer
    slgsWarpReady = 0 : slgsWarpRow = 0
    slgsMoonFade = 0
    SLINGSHOT_HeatOff
End Sub

' One frame of the stage's sound (slg_snd_* in slingshot.ini): the wind from progress and the limb,
' the roar from the eased heat, both swelling with the launch to its peak, cut there (the crack on that frame) and
' fading out through the exit; the wormhole and the moon dive silence it under their whoosh.
' --slingshot-dev: K switches between this and the old sound (the whooshes alone).
Sub SLINGSHOT_Sound
    Dim sssW As Single, sssE As Single, sssK As Integer, sssC As Single
    sssC = SLINGSHOT_LaunchC!
    If cliSlingshotDev Then
        sssK = KEY_Down%(75) Or KEY_Down%(107)
        If sssK <> 0 And slgsSndKWas = 0 Then slgsSndOld = Not slgsSndOld
        slgsSndKWas = sssK
        ' L: the loop count to one short of the next 1UP, so the next wormhole puts one out
        sssK = KEY_Down%(76) Or KEY_Down%(108)
        If sssK <> 0 And slgsLoopKWas = 0 Then slgsLoops = (slgsLoops \ slgOneUpEvery + 1) * slgOneUpEvery - 1
        slgsLoopKWas = sssK
        ' D: the waypoint giant hidden or shown (A/B; G is --speech-dev's)
        sssK = KEY_Down%(68) Or KEY_Down%(100)
        If sssK <> 0 And slgsGiantKWas = 0 Then giantHidden = Not giantHidden
        slgsGiantKWas = sssK
    End If
    If slgsSndOld Then SND_SlgStop : slgsSndC = sssC : Exit Sub
    Select Case slgsPhase
        Case SLGS_FLY, SLGS_EXIT
            If SLG_SndCrack%(slgsSndC, sssC) Then SND_SlgCrack slgSndCrack
            If slgsPhase = SLGS_FLY And slgsP < slgRoundB Then slgsSndRoar = SLG_SndRoar!(slgsHeat)
            sssE = SLG_SndRel!(sssC)
        Case Else
            sssE = 0
    End Select
    sssW = SLG_SndWind!(slgsP)
    SND_SlgFrame slgSndWind * sssW * sssE, slgSndWindLo + (slgSndWindHi - slgSndWindLo) * sssW, slgSndRoar * slgsSndRoar * sssE, slgSndHiss, slgSndCrackle, slgSndSmoothMs, slgSndThrDuck * sssW * sssE
    slgsSndC = sssC
End Sub


' This frame's place on the launch's one axis (SLG_LaunchC!): progress on the stage, 1 + u in the exit.
Function SLINGSHOT_LaunchC!
    SLINGSHOT_LaunchC! = SLG_LaunchC!(slgsP, slgsPhase = SLGS_EXIT, slgsExU)
End Function

' This frame's launch (FOV kick, star streaks and their speed): one envelope through the stage's end
' and the exit, peaking as the ship comes out of the slingshot (SLG_Boost!).
Function SLINGSHOT_SlingK!
    SLINGSHOT_SlingK! = SLG_Boost!(SLINGSHOT_LaunchC!)
End Function

' The exit out of the well takes no steering: the ship slows as in flight with the keys let go.
Function SLINGSHOT_InputOff%
    SLINGSHOT_InputOff% = (levelType = LEVEL_SLINGSHOT And gameState = GS_PLAYING And slgsPhase = SLGS_EXIT)
End Function

' No heat and no sparks: off the rounding, at the release, and in the wormhole and the dive.
Sub SLINGSHOT_HeatOff
    Dim sshI As Integer
    slgsHeat = 0
    For sshI = 1 To SLGS_SPARKS : slgsSkLife(sshI) = 0 : Next sshI
End Sub

' One frame of atmospheric heating: the heat eases toward SLG_Heat! (cut at once when that is 0),
' the sparks move and age, and now and then a burst of them peels off ahead of the ship on the moon
' side. Every choice is a fixed hash of the frame, so it never touches an RNG stream.
Sub SLINGSHOT_Heat
    Dim sshT As Single, sshI As Integer, sshK As Integer, sshN As Integer, sshS As Long
    Dim sshA As Single, sshM As Single, sshC As Single, sshSp As Single, sshVM As Single, sshVC As Single
    If slgsPhase <> SLGS_FLY And slgsPhase <> SLGS_EXIT Then SLINGSHOT_HeatOff : Exit Sub
    If slgsPhase = SLGS_EXIT Then
        ' any heat left peels off: the glow eases out and the sparks fly on to the end of their lives
        If slgsHeat < 0.01 Or slgsExU >= slgExitTendrilEnd Then SLINGSHOT_HeatOff : Exit Sub
        sshT = 0
    Else
        sshT = SLG_Heat!(slgsP, SLG_Side!(player.py, player.pz, slgsP))
        If sshT <= 0 Then SLINGSHOT_HeatOff : Exit Sub
    End If
    slgsHeat = slgsHeat + (sshT - slgsHeat) * slgHeatEase
    For sshI = 1 To SLGS_SPARKS
        If slgsSkLife(sshI) > 0 Then
            slgsSkX(sshI) = slgsSkX(sshI) + slgsSkVX(sshI)
            slgsSkY(sshI) = slgsSkY(sshI) + slgsSkVY(sshI)
            slgsSkZ(sshI) = slgsSkZ(sshI) + slgsSkVZ(sshI)
            slgsSkAge(sshI) = slgsSkAge(sshI) + 1
            If slgsSkAge(sshI) >= slgsSkLife(sshI) Then slgsSkLife(sshI) = 0
        End If
    Next sshI
    If slgsPhase = SLGS_EXIT Then Exit Sub
    If PGN_Hash!(slgsFrame, 1, 1601) >= slgSparkRate / 60 * slgsHeat * slgsHeat Then Exit Sub
    sshN = 1 + Int(PGN_Hash!(slgsFrame, 2, 1601) * (1 + 2 * slgsHeat))
    For sshK = 1 To sshN
        For sshI = 1 To SLGS_SPARKS
            If slgsSkLife(sshI) = 0 Then Exit For
        Next sshI
        If sshI > SLGS_SPARKS Then Exit Sub
        sshS = 16 + sshK * 8
        sshA = 2 + 7 * PGN_Hash!(slgsFrame, sshS, 1601)
        sshM = 0.4 + 1.4 * PGN_Hash!(slgsFrame, sshS + 1, 1601)
        sshC = (PGN_Hash!(slgsFrame, sshS + 2, 1601) - 0.5) * 2.6
        sshSp = slgSparkSpeed * (0.7 + 0.6 * PGN_Hash!(slgsFrame, sshS + 3, 1601))
        sshVM = -(0.01 + 0.04 * PGN_Hash!(slgsFrame, sshS + 4, 1601))
        sshVC = (PGN_Hash!(slgsFrame, sshS + 5, 1601) - 0.5) * 0.05
        slgsSkX(sshI) = sshA
        slgsSkY(sshI) = player.py + slgMoonY * sshM + slgMoonZ * sshC
        slgsSkZ(sshI) = player.pz + slgMoonZ * sshM - slgMoonY * sshC
        slgsSkVX(sshI) = -sshSp
        slgsSkVY(sshI) = slgMoonY * sshVM + slgMoonZ * sshVC
        slgsSkVZ(sshI) = slgMoonZ * sshVM - slgMoonY * sshVC
        slgsSkAge(sshI) = 0
        slgsSkLife(sshI) = 1 + Int(slgSparkLife * (0.6 + 0.4 * PGN_Hash!(slgsFrame, sshS + 6, 1601)))
    Next sshK
End Sub

' The ship on screen and its leading side: a unit screen vector between the direction of travel
' (toward the view's vanishing point) and the moon, slg_heat_face of the way to the moon.
Sub SLINGSHOT_HeatLead (sslX As Single, sslY As Single, sslLX As Single, sslLY As Single, sslOk As Integer)
    Dim sslAX As Single, sslAY As Single, sslOk2 As Integer, sslL As Single
    COMBAT_Project player.px, player.py, player.pz, sslX, sslY, sslOk
    COMBAT_Project player.px + 12, player.py, player.pz, sslAX, sslAY, sslOk2
    sslLX = sslAX - sslX : sslLY = sslAY - sslY
    sslL = Sqr(sslLX * sslLX + sslLY * sslLY)
    If sslOk2 = 0 Or sslL < 0.01 Then sslLX = 0 : sslLY = -1 Else sslLX = sslLX / sslL : sslLY = sslLY / sslL
    sslLX = sslLX * (1 - slgHeatFace) + slgsMoonDX * slgHeatFace
    sslLY = sslLY * (1 - slgHeatFace) + slgsMoonDY * slgHeatFace
    sslL = Sqr(sslLX * sslLX + sslLY * sslLY)
    If sslL < 0.01 Then sslLX = 0 : sslLY = -1 Else sslLX = sslLX / sslL : sslLY = sslLY / sslL
End Sub

' This frame's flicker, 1 - slg_heat_flicker .. 1.
Function SLINGSHOT_Flicker! (ssfK As Long)
    SLINGSHOT_Flicker! = 1 - slgHeatFlicker * PGN_Hash!(slgsFrame, ssfK, 1777)
End Function

' A colour between the heat's orange (0) and its white core (1), at alpha a.
Function SLINGSHOT_HeatClr& (sscT As Single, sscA As Single)
    Dim sscAl As Long
    sscAl = Int(sscA)
    If sscAl < 0 Then sscAl = 0
    If sscAl > 255 Then sscAl = 255
    SLINGSHOT_HeatClr& = _RGBA32(slgHeatHotR + (slgHeatCoreR - slgHeatHotR) * sscT, slgHeatHotG + (slgHeatCoreG - slgHeatHotG) * sscT, slgHeatHotB + (slgHeatCoreB - slgHeatHotB) * sscT, sscAl)
End Function

' A faint glow along the moon's limb where the ship passes, before the gates (they stay on top).
Sub SLINGSHOT_DrawLimbHeat
    Dim sslX As Single, sslY As Single, sslLX As Single, sslLY As Single, sslOk As Integer
    Dim sslJ As Integer, sslI As Integer, sslTh As Single, sslSp As Single, sslR As Single, sslPh As Single, sslW As Single
    Dim sslX1 As Single, sslY1 As Single, sslX2 As Single, sslY2 As Single, sslA As Single
    If slgsHeat < 0.01 Or slgsMoonShow <= 0 Or slgsMoonR < 20 Then Exit Sub
    SLINGSHOT_HeatLead sslX, sslY, sslLX, sslLY, sslOk
    If sslOk = 0 Then Exit Sub
    sslTh = _Atan2(sslY - slgsMoonY, sslX - slgsMoonX)
    sslSp = slgHeatLimbSpan / slgsMoonR / 2
    sslA = slgHeatLimbGlow * slgsHeat * slgsMoonShow * SLINGSHOT_Flicker!(5)
    For sslJ = 0 To 3
        sslR = slgsMoonR + 0.5 + sslJ * 1.5
        For sslI = 0 To 24
            sslPh = (sslI / 12 - 1)
            sslX2 = slgsMoonX + Cos(sslTh + sslPh * sslSp) * sslR
            sslY2 = slgsMoonY + Sin(sslTh + sslPh * sslSp) * sslR
            sslW = 1 - sslPh * sslPh
            If sslI > 0 Then Line (sslX1, sslY1)-(sslX2, sslY2), SLINGSHOT_HeatClr&(0.6 - sslJ * 0.2, sslA * sslW * (1 - sslJ / 4))
            sslX1 = sslX2 : sslY1 = sslY2
        Next sslI
    Next sslJ
End Sub

' The plasma glow behind the ship's leading side and the bow-shock arc ahead of it, before the
' 3D scene (the ship covers them) and before the gates (the rings stay on top).
Sub SLINGSHOT_DrawHeat
    Dim sshX As Single, sshY As Single, sshLX As Single, sshLY As Single, sshOk As Integer
    Dim sshJ As Integer, sshI As Integer, sshTh As Single, sshR As Single, sshPh As Single, sshRr As Single
    Dim sshX1 As Single, sshY1 As Single, sshX2 As Single, sshY2 As Single, sshA As Single, sshW As Single
    If slgsHeat < 0.01 Or gameState <> GS_PLAYING Or (slgsPhase <> SLGS_FLY And slgsPhase <> SLGS_EXIT) Then Exit Sub
    SLINGSHOT_HeatLead sshX, sshY, sshLX, sshLY, sshOk
    If sshOk = 0 Then Exit Sub
    SLINGSHOT_HeatGlow sshX + sshLX * slgHeatGlowOfs, sshY + sshLY * slgHeatGlowOfs, slgHeatGlowR * (0.75 + 0.25 * slgsHeat), slgHeatGlow * slgsHeat * SLINGSHOT_Flicker!(3)
    SLINGSHOT_HeatGlow sshX + sshLX * slgHeatGlowOfs * 2, sshY + sshLY * slgHeatGlowOfs * 2, slgHeatGlowR * 0.5, slgHeatGlow * slgsHeat * SLINGSHOT_Flicker!(6) * 0.8
    sshTh = _Atan2(sshLY, sshLX)
    sshR = slgHeatBowR * (0.85 + 0.15 * slgsHeat)
    sshA = slgHeatBow * slgsHeat * SLINGSHOT_Flicker!(4)
    For sshJ = -1 To 1
        sshRr = sshR + sshJ
        For sshI = 0 To 16
            sshPh = sshI / 8 - 1
            sshW = sshRr * (1 + 0.3 * sshPh * sshPh)
            sshX2 = sshX + Cos(sshTh + sshPh * slgHeatBowSpan) * sshW
            sshY2 = sshY + Sin(sshTh + sshPh * slgHeatBowSpan) * sshW
            If sshI > 0 Then Line (sshX1, sshY1)-(sshX2, sshY2), SLINGSHOT_HeatClr&(0.5 - sshJ * 0.5, sshA * (1 - sshPh * sshPh) * (1 - 0.55 * Abs(sshJ)) * (0.7 + 0.3 * PGN_Hash!(slgsFrame, 40 + sshI + 20 * sshJ, 1777)))
            sshX1 = sshX2 : sshY1 = sshY2
        Next sshI
    Next sshJ
End Sub

' The sparks: bright head, fading tail back along their motion, drawn after the scene (they are
' fast and pass in front), gone before they reach the camera.
Sub SLINGSHOT_DrawSparks
    Dim ssdI As Integer, ssdJ As Integer, ssdHX As Single, ssdV As Single, ssdTX As Single, ssdTY As Single, ssdTZ As Single
    Dim ssdX As Single, ssdY As Single, ssdX2 As Single, ssdY2 As Single, ssdOk As Integer, ssdOk2 As Integer
    Dim ssdL As Single, ssdA As Single, ssdF As Single
    If slgsHeat < 0.01 Then Exit Sub
    For ssdI = 1 To SLGS_SPARKS
        If slgsSkLife(ssdI) > 0 Then
            ssdHX = player.px + slgsSkX(ssdI)
            If ssdHX > cam.POS.x + 1 Then
                ssdV = Sqr(slgsSkVX(ssdI) ^ 2 + slgsSkVY(ssdI) ^ 2 + slgsSkVZ(ssdI) ^ 2) + 0.0001
                ssdTX = ssdHX - slgsSkVX(ssdI) / ssdV * slgSparkLen
                ssdTY = slgsSkY(ssdI) - slgsSkVY(ssdI) / ssdV * slgSparkLen
                ssdTZ = slgsSkZ(ssdI) - slgsSkVZ(ssdI) / ssdV * slgSparkLen
                COMBAT_Project ssdHX, slgsSkY(ssdI), slgsSkZ(ssdI), ssdX, ssdY, ssdOk
                COMBAT_Project ssdTX, ssdTY, ssdTZ, ssdX2, ssdY2, ssdOk2
                If ssdOk And ssdOk2 Then
                    ssdL = Sqr((ssdX2 - ssdX) ^ 2 + (ssdY2 - ssdY) ^ 2)
                    If ssdL > 80 Then ssdX2 = ssdX + (ssdX2 - ssdX) * 80 / ssdL : ssdY2 = ssdY + (ssdY2 - ssdY) * 80 / ssdL
                    ssdA = 255 * (1 - slgsSkAge(ssdI) / slgsSkLife(ssdI))
                    If slgsSkAge(ssdI) < 2 Then ssdA = ssdA * (slgsSkAge(ssdI) + 1) / 3
                    ' tail to head in three pieces, dim orange to white
                    For ssdJ = 0 To 2
                        ssdF = ssdJ / 3
                        Line (ssdX2 + (ssdX - ssdX2) * ssdF, ssdY2 + (ssdY - ssdY2) * ssdF)-(ssdX2 + (ssdX - ssdX2) * (ssdF + 1 / 3), ssdY2 + (ssdY - ssdY2) * (ssdF + 1 / 3)), SLINGSHOT_HeatClr&(ssdJ / 2, ssdA * (0.2 + 0.4 * ssdJ))
                    Next ssdJ
                    PSet (ssdX, ssdY), SLINGSHOT_HeatClr&(1, ssdA)
                    PSet (ssdX + 1, ssdY), SLINGSHOT_HeatClr&(1, ssdA * 0.6)
                    PSet (ssdX, ssdY + 1), SLINGSHOT_HeatClr&(1, ssdA * 0.6)
                End If
            End If
        End If
    Next ssdI
End Sub

$Checking:Off
' A soft additive disc at (x, y): orange at its edge, white-hot in the middle, peak alpha a.
' Clipped to the screen, so this runs unchecked.
Sub SLINGSHOT_HeatGlow (ssgX As Single, ssgY As Single, ssgR As Single, ssgA As Single)
    Dim ssgM As _MEM, ssgPX As Long, ssgPY As Long, ssgX0 As Long, ssgX1 As Long, ssgY0 As Long, ssgY1 As Long, ssgW As Long
    Dim ssgDX As Single, ssgDY As Single, ssgD2 As Single, ssgT As Single, ssgK As Single, ssgC As Single, ssgPix As _Unsigned Long
    Dim ssgR2 As Single, ssgRd As Long, ssgGr As Long, ssgBl As Long, ssgOff As _Offset
    If ssgA < 1 Or ssgR < 1 Then Exit Sub
    ssgW = scrW
    ssgX0 = Int(ssgX - ssgR) : ssgX1 = Int(ssgX + ssgR) : ssgY0 = Int(ssgY - ssgR) : ssgY1 = Int(ssgY + ssgR)
    If ssgX0 < 0 Then ssgX0 = 0
    If ssgY0 < 0 Then ssgY0 = 0
    If ssgX1 > scrW - 1 Then ssgX1 = scrW - 1
    If ssgY1 > scrH - 1 Then ssgY1 = scrH - 1
    If ssgX1 < ssgX0 Or ssgY1 < ssgY0 Then Exit Sub
    ssgR2 = ssgR * ssgR
    ssgM = _MemImage(backBuffer)
    For ssgPY = ssgY0 To ssgY1
        ssgDY = ssgPY + 0.5 - ssgY
        For ssgPX = ssgX0 To ssgX1
            ssgDX = ssgPX + 0.5 - ssgX
            ssgD2 = ssgDX * ssgDX + ssgDY * ssgDY
            If ssgD2 < ssgR2 Then
                ssgT = 1 - Sqr(ssgD2) / ssgR
                ssgK = ssgA * ssgT * (0.4 + 0.6 * ssgT) / 255
                ssgC = ssgT * ssgT
                ssgOff = ssgM.OFFSET + (ssgPY * ssgW + ssgPX) * 4
                _MemGet ssgM, ssgOff, ssgPix
                ssgRd = _Red32(ssgPix) + Int((slgHeatHotR + (slgHeatCoreR - slgHeatHotR) * ssgC) * ssgK)
                ssgGr = _Green32(ssgPix) + Int((slgHeatHotG + (slgHeatCoreG - slgHeatHotG) * ssgC) * ssgK)
                ssgBl = _Blue32(ssgPix) + Int((slgHeatHotB + (slgHeatCoreB - slgHeatHotB) * ssgC) * ssgK)
                If ssgRd > 255 Then ssgRd = 255
                If ssgGr > 255 Then ssgGr = 255
                If ssgBl > 255 Then ssgBl = 255
                ssgPix = _RGB32(ssgRd, ssgGr, ssgBl)
                _MemPut ssgM, ssgOff, ssgPix
            End If
        Next ssgPX
    Next ssgPY
    _MemFree ssgM
End Sub
$Checking:On

' The well's fuel model (slingshot.ini): coasting is cheap, steering costs. The wormhole and the
' dive burn nothing.
Sub SLINGSHOT_Fuel
    Dim ssfB As Single
    If slgsPhase <> SLGS_FLY Then TELEM_PhaseFrame 0, 0 : Exit Sub
    ssfB = SLG_FuelBurn!(isManeuver) * dlvFFuelBurn
    fuelLevel = fuelLevel - ssfB
    telemLegFuel = telemLegFuel + ssfB : telemLegFrames = telemLegFrames + 1
    TELEM_PhaseFrame ssfB, isManeuver
End Sub

' --pilot-dev (#539): the fuel-profile pilot holds the arrow keys in the well (SLG_PilotKeys%), in
' place of the script's or the player's, so a scripted run comes through the slingshot.
Sub SLINGSHOT_Pilot
    Dim sspK As Integer
    If cliPilot = "" Or levelType <> LEVEL_SLINGSHOT Or gameState <> GS_PLAYING Or slgsPhase <> SLGS_FLY Then Exit Sub
    sspK = SLG_PilotKeys%(cliPilot, slgsP, slgsLoops, player.py, player.pz, playerVY, playerVZ)
    held(E3D_KEY_UP) = ((sspK And 1) <> 0) : held(E3D_KEY_DOWN) = ((sspK And 2) <> 0)
    held(E3D_KEY_LEFT) = ((sspK And 4) <> 0) : held(E3D_KEY_RIGHT) = ((sspK And 8) <> 0)
    held(E3D_KEY_W) = 0 : held(E3D_KEY_S) = 0 : held(E3D_KEY_A) = 0 : held(E3D_KEY_D) = 0
End Sub

' The 1UP (#378) on the approach line: slg_1up_x ahead at the Q Zone's centre where the ship meets
' it, coming at the world's speed. No RNG draw.
Sub SLINGSHOT_OneUp
    Dim ssoI As Integer, ssoP As Single
    ssoI = WAVE_PupFree%
    If ssoI = 0 Then Exit Sub
    ssoP = slgsP + slgOneUpX / SLG_WorldLen!
    WAVE_PupPlace ssoI, PUP_ONEUP, player.px + slgOneUpX, SLG_PocketY!(ssoP), SLG_PocketZ!(ssoP)
    powerups(ssoI).vx = -SLG_Speed!(settingNerf)
End Sub

' Debris placed around where the pocket will be when it reaches the ship.
Sub SLINGSHOT_Spawn
    Dim sspI As Integer, sspPa As Single, sspA As Single, sspRr As Single, sspN As Integer, sspK As Integer
    If slgsPhase <> SLGS_FLY Or gameState <> GS_PLAYING Then Exit Sub
    slgsDebrisT = slgsDebrisT - 1
    If slgsDebrisT > 0 Then Exit Sub
    slgsDebrisT = slgDebrisSecs * 60 * (0.7 + RNG!(RNG_GAME) * 0.6)
    sspPa = slgsP + slgDebrisX / SLG_WorldLen!
    If sspPa >= 0.97 Then Exit Sub
    sspN = 1
    If RNG!(RNG_GAME) < 0.3 Then sspN = 2
    For sspK = 1 To sspN
        sspA = RNG!(RNG_GAME) * _PI(2)
        sspRr = SLG_PocketR!(sspPa) * (slgDebrisRMin + RNG!(RNG_GAME) * (slgDebrisRMax - slgDebrisRMin))
        For sspI = 1 To MAX_ASTEROIDS
            If asteroids(sspI).active = 0 Then
                asteroids(sspI).active = -1
                asteroids(sspI).px = player.px + slgDebrisX + (sspK - 1) * 6
                slgsAstY(sspI) = SLG_PocketY!(sspPa) + Sin(sspA) * sspRr
                slgsAstZ(sspI) = SLG_PocketZ!(sspPa) + Cos(sspA) * sspRr
                SLINGSHOT_BendRock sspI
                asteroids(sspI).vx = -SLG_Speed!(settingNerf)
                asteroids(sspI).vy = 0 : asteroids(sspI).vz = 0
                asteroids(sspI).drx = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(sspI).dry = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(sspI).drz = (RNG!(RNG_GAME) - 0.5) * 2
                asteroids(sspI).meshIdx = astShapeMesh(AST_ShapeFor%(asteroids(sspI).dry))
                asteroids(sspI).scl = 0.6 + RNG!(RNG_GAME) * 1.0
                asteroids(sspI).life = 0
                asteroids(sspI).strafeCool = 3 + Int(RNG!(RNG_GAME) * 2)
                Exit For
            End If
        Next sspI
    Next sspK
End Sub

' The chase camera, bent around the moon: lifted out of the orbit plane (the plane of the bend, the
' rail and the moon direction), so the trajectory ahead is seen from above it and curves on screen
' instead of running straight from the vanishing point; pushed out of the turn, looking along the
' tangent (a touch into the turn), rolled until the moon lies to the side (plus slg_cam_roll, and
' banked with sideways speed), the FOV widened at the slingshot. A copy of cam takes the roll and
' FOV, so cam.up and projMat are never changed. With slg_roll_scenery_only the roll goes only into
' slgsVpRoll (the scenery); slgsVpLevel and viewMat keep cam.up (the play layer, SLINGSHOT_PlayLayer).
Sub SLINGSHOT_Camera
    Dim sscC As E3D_Camera, sscProj As E3D_Matrix4, sscView As E3D_Matrix4
    Dim sscR As Single, sscS As Single, sscRoll As Single, sscLift As Single, sscK As Single, sscW As Single
    sscR = SLG_Round!(slgsP)
    If slgsPhase = SLGS_DIVE Then sscR = sscR + (1 - sscR) * slgsT / slgDiveFrames
    If slgsPhase = SLGS_EXIT Then sscR = 0
    sscS = SLINGSHOT_SlingK!
    sscLift = slgCamLift * SLG_Smooth!(0, slgRoundA, slgsP) * (1 - 0.6 * SLG_Smooth!(slgRoundB, 1, slgsP))
    If slgsPhase = SLGS_DIVE Then sscLift = sscLift + (slgCamLift - sscLift) * slgsT / slgDiveFrames
    ' the exit: the lift and roll it started from ease to 0; the whip snaps the view away from the moon
    If slgsPhase = SLGS_EXIT Then
        sscK = SLG_ExitOut!(slgsExU, slgExitCamEnd)
        sscW = SLG_Whip!(slgsExU)
        sscLift = slgsExLift0 * sscK
    End If
    slgsLift = sscLift
    ' across the orbit plane: (mZ, -mY)
    cam.POS.y = cam.POS.y - slgMoonY * slgCamSwing * sscR + slgMoonZ * sscLift
    cam.POS.z = cam.POS.z - slgMoonZ * slgCamSwing * sscR - slgMoonY * sscLift
    cam.target.y = cam.target.y + slgMoonY * slgCamLook * sscR
    cam.target.z = cam.target.z + slgMoonZ * slgCamLook * sscR
    sscRoll = sscR * (_Atan2(-slgMoonY, slgMoonZ) + slgCamRoll * _PI / 180) - slgCamBank * playerVZ / shipMaxVel * _PI / 180 * SLG_EnterK!(slgsEnterF)
    If slgsPhase = SLGS_WARP Then sscRoll = sscRoll + slgsT * slgsT * 0.0012
    If slgsPhase = SLGS_EXIT Then
        cam.target.y = cam.target.y - slgMoonY * slgExitWhipLook * sscW
        cam.target.z = cam.target.z - slgMoonZ * slgExitWhipLook * sscW
        sscRoll = slgsExRoll0 * sscK + Sgn(_Atan2(-slgMoonY, slgMoonZ) + slgCamRoll * _PI / 180) * slgExitWhip * sscW
    End If
    slgsRoll = sscRoll
    sscC = cam
    sscC.fov = GAME_FOV + slgFovKick * sscS
    camViewRoll = sscRoll : camViewFov = sscC.fov
    E3D_MatPerspective sscC, scrW / scrH, sscProj
    ' the play layer: unrolled when slg_roll_scenery_only, else the same rolled view
    If slgRollScenery Then
        E3D_MatLookAt sscC, viewMat
        E3D_MatMul sscProj, viewMat, slgsVpLevel
    End If
    sscC.up.x = 0 : sscC.up.y = Cos(sscRoll) : sscC.up.z = Sin(sscRoll)
    E3D_MatLookAt sscC, sscView
    E3D_MatMul sscProj, sscView, slgsVpRoll
    If slgRollScenery = 0 Then viewMat = sscView : slgsVpLevel = slgsVpRoll
    vpMat = slgsVpRoll
End Sub

' From the scenery to the play layer: the rest of the frame (gates, ghosts, the 3D scene, the
' overlays) projects through the unrolled view (slgsVpLevel). Outside play both are the frame's vpMat.
Sub SLINGSHOT_PlayLayer
    vpMat = slgsVpLevel
End Sub

' The moon this frame: off to the moon side of the view's vanishing point (the screen direction the
' trajectory bends, so it follows the camera's roll), its limb slgsMoonLimb pixels from that point;
' a horizon through the rounding, swallowing the view in a dive. Sets slgsMoonX/Y/R and DX/DY.
Sub SLINGSHOT_MoonAt
    Dim ssmAX As Single, ssmAY As Single, ssmBX As Single, ssmBY As Single, ssmOk As Integer, ssmOk2 As Integer
    Dim ssmL As Single, ssmR As Single, ssmT As Single, ssmA As Single, ssmC As Single, ssmS As Single, ssmDX As Single
    Dim ssmPY As Single, ssmPZ As Single, ssmRX As Single, ssmRY As Single, ssmRX2 As Single, ssmRY2 As Single, ssmRoll As Single, ssmOkR As Integer, ssmOkR2 As Integer
    ssmPY = SLG_PocketY!(slgsP) + slgsAnchorY : ssmPZ = SLG_PocketZ!(slgsP) + slgsAnchorZ
    ' placed in the play layer's view (the gates bend toward it there), turned slg_roll_moon of the
    ' way to where the rolled scenery view puts it (none in the --cam-dev O A/B: the camera before #541)
    ssmRoll = slgRollMoon
    If camLegacy Then ssmRoll = 0
    COMBAT_ProjectM slgsVpLevel, scrW, scrH, player.px + 400, ssmPY, ssmPZ, ssmAX, ssmAY, ssmOk
    COMBAT_ProjectM slgsVpLevel, scrW, scrH, player.px + 400, ssmPY + slgMoonY * 40, ssmPZ + slgMoonZ * 40, ssmBX, ssmBY, ssmOk2
    If ssmOk And ssmOk2 Then
        COMBAT_ProjectM slgsVpRoll, scrW, scrH, player.px + 400, ssmPY, ssmPZ, ssmRX, ssmRY, ssmOkR
        COMBAT_ProjectM slgsVpRoll, scrW, scrH, player.px + 400, ssmPY + slgMoonY * 40, ssmPZ + slgMoonZ * 40, ssmRX2, ssmRY2, ssmOkR2
        If ssmOkR And ssmOkR2 Then ssmAX = ssmAX + (ssmRX - ssmAX) * ssmRoll : ssmAY = ssmAY + (ssmRY - ssmAY) * ssmRoll
        If ssmOkR And ssmOkR2 Then ssmBX = ssmBX + (ssmRX2 - ssmBX) * ssmRoll : ssmBY = ssmBY + (ssmRY2 - ssmBY) * ssmRoll
        If ssmOkR Then CAM_SkyNote Sqr((ssmAX - ssmRX) ^ 2 + (ssmAY - ssmRY) ^ 2), 0
    End If
    If ssmOk And ssmOk2 And (Abs(ssmBX - ssmAX) + Abs(ssmBY - ssmAY)) > 0.01 Then
        ssmL = Sqr((ssmBX - ssmAX) ^ 2 + (ssmBY - ssmAY) ^ 2)
        slgsMoonDX = (ssmBX - ssmAX) / ssmL : slgsMoonDY = (ssmBY - ssmAY) / ssmL
    Else
        ssmAX = scrW / 2 : ssmAY = scrH / 2
        slgsMoonDX = slgMoonZ : slgsMoonDY = -slgMoonY
    End If
    ' the sweep across the rounding
    ssmA = slgMoonSweep * (SLG_Smooth!(slgRoundA, slgRoundB, slgsP) - 0.5)
    ssmC = Cos(ssmA) : ssmS = Sin(ssmA)
    ssmDX = slgsMoonDX * ssmC - slgsMoonDY * ssmS
    slgsMoonDY = slgsMoonDX * ssmS + slgsMoonDY * ssmC : slgsMoonDX = ssmDX
    ssmR = SLG_MoonR!(slgsP)
    ssmL = SLG_MoonLimb!(slgsP)
    If slgsPhase = SLGS_DIVE Then
        ssmT = slgsT / slgDiveFrames
        ssmR = ssmR * (1 + 1.5 * ssmT)
        ssmL = ssmL - (ssmL + 150) * ssmT
    End If
    ssmT = SLG_MoonShow!(slgsP)
    If ssmT < slgsCarry Then ssmT = slgsCarry   ' held where the approach beat left it until the approach passes it
    slgsMoonShow = slgsMoonFade * ssmT
    ' the launch: swung round away from the middle of the view, pushed out and shrunk, out of frame by
    ' slg_moon_out_end (the launch's peak), then not drawn (SLG_MoonOut!)
    ssmT = SLG_MoonOut!(SLINGSHOT_LaunchC!)
    If ssmT > 0 Then
        If slgsMoonDX >= 0 Then slgsExSign = 1 Else slgsExSign = -1
        ssmA = slgsExSign * slgExitMoonSwing * ssmT
        ssmC = Cos(ssmA) : ssmS = Sin(ssmA)
        ssmDX = slgsMoonDX * ssmC - slgsMoonDY * ssmS
        slgsMoonDY = slgsMoonDX * ssmS + slgsMoonDY * ssmC : slgsMoonDX = ssmDX
        ssmL = ssmL + slgExitMoonPush * ssmT
        ssmR = ssmR * (1 - slgExitMoonShrink * ssmT)
        If ssmT >= 1 Then slgsMoonShow = 0
    End If
    ssmR = ssmR * (slgMoonFadeSize + (1 - slgMoonFadeSize) * slgsMoonShow)
    slgsMoonR = ssmR
    slgsMoonX = ssmAX + slgsMoonDX * (ssmL + ssmR)
    slgsMoonY = ssmAY + slgsMoonDY * (ssmL + ssmR)
End Sub

' The moon, drawn per pixel at the radius it is shown at (src/2d/planetgen.bas), only the part on
' screen, emerging from the dark over the approach (SLG_MoonShow!: brightness, opacity, size).
Sub SLINGSHOT_DrawMoon
    Dim ssmB As Single
    If slgsMoonShow <= 0 Or slgsMoonR < 1 Then Exit Sub
    ssmB = slgMoonFadeDark + (1 - slgMoonFadeDark) * slgsMoonShow
    PGN_Render backBuffer, slgsMoonX, slgsMoonY, slgsMoonR, slgMoonTintR * ssmB, slgMoonTintG * ssmB, slgMoonTintB * ssmB, 1, -1
End Sub

' The waypoint giant behind the moon (#356; drawn before it, so the moon always covers it): on the sky
' where the stage started it (slgsGTY/Z), through the scenery's view, so it rolls and swings with the
' stars; slid off along slg_giant_slide_dx/_dy (SLG_GiantAt's screen slide at the rest view, turned
' into a turn of its direction) and looming larger as the stage runs on (SLG_GiantSlide!), fading
' from slg_giant_fade of the slide (the turning view can hold it on screen to the end), gone by
' slg_giant_slide_end and not drawn in the exit. The --cam-dev O A/B draws it as before #541, fixed
' on the screen. A frame it stops being drawn while it showed the frame before counts as a pop.
Sub SLINGSHOT_DrawGiant
    Dim ssgS As Single, ssgX As Single, ssgY As Single, ssgR As Single, ssgOX As Single, ssgOY As Single
    Dim ssgSX As Single, ssgSY As Single, ssgOk As Integer, ssgE As Single, ssgA As Single
    If giantHidden Or slgsGA0 <= 0 Then slgsGiantShownA = 0 : Exit Sub
    ssgS = SLG_GiantSlide!(slgsP, slgsPhase = SLGS_EXIT)
    SLG_GiantAt slgsP, slgsPhase = SLGS_EXIT, 0, 0, slgsGR0, scrW, scrH, ssgOX, ssgOY, ssgR
    CAM_SkyAt slgsVpRoll, 1, slgsGTY - CAM_SkyTan!(ssgOY), slgsGTZ + CAM_SkyTan!(ssgOX), ssgSX, ssgSY, ssgOk
    ssgA = slgsGA0
    If camLegacy Then
        SLG_GiantAt slgsP, slgsPhase = SLGS_EXIT, slgsGX0, slgsGY0, slgsGR0, scrW, scrH, ssgX, ssgY, ssgR
        If ssgOk And ssgS < 1 Then CAM_SkyNote Sqr((ssgX - ssgSX) ^ 2 + (ssgY - ssgSY) ^ 2), 0
        ssgOk = -1
    Else
        ssgX = ssgSX : ssgY = ssgSY
        If slgGiantFade < 1 Then ssgA = slgsGA0 * (1 - SLG_Smooth!(slgGiantFade, 1, ssgS))
    End If
    If ssgOk = 0 Or ssgS >= 1 Then
        CAM_SkyNote 0, (slgsGiantShownA > 0.05)
        slgsGiantShownA = 0
        Exit Sub
    End If
    ssgE = ssgR * SLG_GiantReach!
    If ssgX + ssgE > 0 And ssgX - ssgE < scrW And ssgY + ssgE > 0 And ssgY - ssgE < scrH Then slgsGiantShownA = ssgA Else slgsGiantShownA = 0
    PGN_RenderGiant backBuffer, ssgX, ssgY, ssgR, ssgA, slgGiantRingIn, slgGiantRingOut, slgGiantRingOpen, slgGiantRingTilt, slgGiantRing
End Sub

' The wormhole's swirl: each pixel's spiral phase (arms around, twist out) and weight (densest in
' the middle). Built SLGS_WARP_ROWS rows a call, one call a frame from the stage's first frame, so
' no one frame pays for the whole screen; slgsWarpReady once it is done.
Sub SLINGSHOT_WarpTables
    Dim sswX As Long, sswY As Long, sswDX As Single, sswDY As Single, sswR As Single, sswPh As Single, sswI As Long, sswY1 As Long
    If slgsWarpReady Then Exit Sub
    If slgsWarpRow = 0 Then
        ReDim slgsWPh(0 To scrW * scrH - 1) As Integer, slgsWW(0 To scrW * scrH - 1) As Integer
        For sswI = 0 To 1023 : slgsSin(sswI) = Sin(sswI * _PI(2) / 1024) : Next sswI
    End If
    sswY1 = slgsWarpRow + SLGS_WARP_ROWS - 1
    If sswY1 > scrH - 1 Then sswY1 = scrH - 1
    For sswY = slgsWarpRow To sswY1
        For sswX = 0 To scrW - 1
            sswDX = sswX + 0.5 - scrW / 2 : sswDY = sswY + 0.5 - scrH / 2
            sswR = Sqr(sswDX * sswDX + sswDY * sswDY) + 1
            sswPh = (slgWarpArms * _Atan2(sswDY, sswDX) + slgWarpTwist * 2 * Log(sswR)) / _PI(2) * 1024
            sswI = sswY * scrW + sswX
            slgsWPh(sswI) = Int(sswPh) And 1023
            slgsWW(sswI) = Int(255 * (0.3 + 0.7 / (1 + (sswR / 80) ^ 2)))
        Next sswX
    Next sswY
    slgsWarpRow = sswY1 + 1
    If slgsWarpRow >= scrH Then slgsWarpReady = -1
End Sub

' How strongly the wormhole has the ship: up over the first half, held through the flash, gone by the end.
Function SLINGSHOT_WarpI!
    Dim sswU As Single
    sswU = slgsT / slgWarpFrames
    SLINGSHOT_WarpI! = SLG_Smooth!(0, 0.42, sswU) * (1 - SLG_Smooth!(0.58, 1, sswU))
End Function

$Checking:Off
' The swirl tint over the whole view: violet arms turning inward, densest in the middle. Per-pixel
' tables (SLINGSHOT_WarpTables), indices bounded by construction, so this runs unchecked.
Sub SLINGSHOT_WarpTint (sstI As Single)
    Dim sstM As _MEM, sstK As Long, sstN As Long, sstPix As _Unsigned Long, sstA As Long, sstW As Long
    Dim sstS As Single, sstShift As Long, sstR As Long, sstG As Long, sstB As Long, sstScale As Single
    Dim sstF(0 To 1023) As Single
    If slgsWarpReady = 0 Or sstI <= 0.01 Then Exit Sub
    sstShift = slgsT * 26
    sstScale = slgWarpTint * sstI / 255
    For sstK = 0 To 1023
        sstS = 0.5 + 0.5 * slgsSin(sstK)
        sstF(sstK) = sstScale * (0.3 + 0.7 * sstS * sstS)
    Next sstK
    sstN = scrW * scrH
    sstM = _MemImage(backBuffer)
    For sstK = 0 To sstN - 1
        sstW = slgsWW(sstK)
        sstA = sstW * sstF((slgsWPh(sstK) + sstShift) And 1023)
        If sstA > 0 Then
            If sstA > 255 Then sstA = 255
            _MemGet sstM, sstM.OFFSET + sstK * 4, sstPix
            sstR = _Red32(sstPix) : sstG = _Green32(sstPix) : sstB = _Blue32(sstPix)
            sstR = sstR + ((100 + sstW * 100 \ 255 - sstR) * sstA) \ 256
            sstG = sstG + ((30 + sstW * 110 \ 255 - sstG) * sstA) \ 256
            sstB = sstB + ((200 + sstW * 55 \ 255 - sstB) * sstA) \ 256
            sstPix = _RGB32(sstR, sstG, sstB)
            _MemPut sstM, sstM.OFFSET + sstK * 4, sstPix
        End If
    Next sstK
    _MemFree sstM
End Sub
$Checking:On

' Streaks spiralling in toward (cx, cy) from up to rMax away, faster and brighter as they near it.
Sub SLINGSHOT_WarpStreaks (sskI As Single, sskCX As Single, sskCY As Single, sskRMax As Single, sskCount As Integer, sskTime As Long)
    Dim sskK As Integer, sskN As Integer, sskA0 As Single, sskRM As Single, sskSp As Single, sskOff As Single
    Dim sskQ As Single, sskQ2 As Single, sskR As Single, sskR2 As Single, sskAng As Single, sskAng2 As Single
    Dim sskAl As Long, sskC As Single
    If sskI <= 0.01 Then Exit Sub
    sskN = Int(sskCount * (0.25 + 0.75 * sskI))
    For sskK = 1 To sskN
        sskA0 = PGN_Hash!(sskK, 1, 356) * _PI(2)
        sskRM = sskRMax * (0.7 + 0.3 * PGN_Hash!(sskK, 2, 356))
        sskSp = 0.6 + 0.9 * PGN_Hash!(sskK, 3, 356)
        sskOff = PGN_Hash!(sskK, 4, 356)
        sskQ = sskTime * 0.012 * sskSp + sskOff : sskQ = sskQ - Int(sskQ)
        sskQ2 = sskQ - 0.05 * sskSp
        If sskQ2 > 0 Then
            sskR = sskRM * (1 - sskQ) ^ 1.6 + 2
            sskR2 = sskRM * (1 - sskQ2) ^ 1.6 + 2
            sskAng = sskA0 + slgWarpTwist * 0.45 * Log(sskRM / sskR) + sskTime * 0.025
            sskAng2 = sskA0 + slgWarpTwist * 0.45 * Log(sskRM / sskR2) + (sskTime - 2) * 0.025
            sskAl = Int(255 * sskI * (0.35 + 0.65 * sskQ) * (1 - SLG_Smooth!(0.88, 1, sskQ)))
            sskC = sskQ
            If sskAl > 0 Then Line (sskCX + Cos(sskAng2) * sskR2, sskCY + Sin(sskAng2) * sskR2 * 0.85)-(sskCX + Cos(sskAng) * sskR, sskCY + Sin(sskAng) * sskR * 0.85), _RGBA32(150 + Int(60 * sskC), 90 + Int(140 * sskC), 255, sskAl)
        End If
    Next sskK
End Sub

' The stars pulled in: a third of them bend and streak along a spiral toward the middle.
Sub SLINGSHOT_WarpStars (sswI As Single)
    Dim sswK As Integer, sswJ As Integer, sswX As Single, sswY As Single, sswOk As Integer, sswVX As Single, sswVY As Single
    Dim sswP As Single, sswF As Single, sswRot As Single, sswX1 As Single, sswY1 As Single, sswX2 As Single, sswY2 As Single
    Dim sswCX As Single, sswCY As Single
    If sswI <= 0.01 Then Exit Sub
    sswCX = scrW / 2 : sswCY = scrH / 2
    For sswK = 1 To E3D_sfCount
        If sswK Mod 3 = 0 Then
            COMBAT_Project E3D_sfX(sswK), E3D_sfY(sswK), E3D_sfZ(sswK), sswX, sswY, sswOk
            If sswOk Then
                sswVX = sswX - sswCX : sswVY = sswY - sswCY
                sswP = sswI * (0.3 + 0.55 * PGN_Hash!(sswK, 9, 31))
                sswX1 = sswX : sswY1 = sswY
                For sswJ = 1 To 4
                    sswF = sswP * sswJ / 4
                    sswRot = sswF * 1.8
                    sswX2 = sswCX + (sswVX * Cos(sswRot) - sswVY * Sin(sswRot)) * (1 - sswF)
                    sswY2 = sswCY + (sswVX * Sin(sswRot) + sswVY * Cos(sswRot)) * (1 - sswF)
                    Line (sswX1, sswY1)-(sswX2, sswY2), E3D_sfClr(sswK)
                    sswX1 = sswX2 : sswY1 = sswY2
                Next sswJ
            End If
        End If
    Next sswK
End Sub

$Checking:Off
' Drifting to the wormhole: the same pull as the wormhole itself, faint, from just past the screen
' edge on its side (away from the moon): violet arms spiralling in toward a point beyond the edge,
' reaching 2 x slg_warn_band pixels, growing as the ship drifts out, gone once it is back inside.
' Shaded in 2x2 blocks (offsets stay inside the screen, so this runs unchecked), with streaks
' flowing in toward that point.
Sub SLINGSHOT_WarnPull
    Dim sswM As _MEM, sswX As Long, sswY As Long, sswX0 As Long, sswX1 As Long, sswPix As _Unsigned Long, sswQ As Integer
    Dim sswWX As Single, sswWY As Single, sswExt As Single, sswRr As Single, sswHalf As Single, sswDX As Single, sswDY As Single
    Dim sswD As Single, sswT As Single, sswPh As Long, sswA As Long, sswI As Single, sswSn As Single, sswOff As _Offset
    Dim sswR As Long, sswG As Long, sswB As Long, sswPX As Single, sswPY As Single, sswShift As Long
    If gameState <> GS_PLAYING Or slgsPhase <> SLGS_FLY Or slgsWarnI < 0.02 Or slgsWarpReady = 0 Then Exit Sub
    sswI = slgsWarnI
    sswWX = -slgsMoonDX : sswWY = -slgsMoonDY
    sswExt = Abs(sswWX) * scrW / 2 + Abs(sswWY) * scrH / 2
    sswPX = scrW / 2 + sswWX * (sswExt + 24) : sswPY = scrH / 2 + sswWY * (sswExt + 24)
    sswRr = 2 * slgWarnBand
    sswShift = slgsFrame * 20
    sswM = _MemImage(backBuffer)
    For sswY = 0 To scrH - 2 Step 2
        sswDY = sswY + 1 - sswPY
        If Abs(sswDY) < sswRr Then
            sswHalf = Sqr(sswRr * sswRr - sswDY * sswDY)
            sswX0 = Int((sswPX - sswHalf) / 2) * 2 : sswX1 = Int(sswPX + sswHalf)
            If sswX0 < 0 Then sswX0 = 0
            If sswX1 > scrW - 2 Then sswX1 = scrW - 2
            For sswX = sswX0 To sswX1 Step 2
                sswDX = sswX + 1 - sswPX
                sswD = Sqr(sswDX * sswDX + sswDY * sswDY) + 1
                sswT = 1 - sswD / sswRr
                If sswT > 0 Then
                    sswPh = Int((slgWarpArms * _Atan2(sswDY, sswDX) + slgWarpTwist * 2 * Log(sswD)) * 162.97) + sswShift
                    sswSn = 0.5 + 0.5 * slgsSin(sswPh And 1023)
                    sswA = Int(slgWarnTint * sswI * sswT * sswT * (0.3 + 0.7 * sswSn * sswSn))
                    If sswA > 0 Then
                        If sswA > 255 Then sswA = 255
                        For sswQ = 0 To 3
                            sswOff = sswM.OFFSET + ((sswY + sswQ \ 2) * scrW + sswX + (sswQ And 1)) * 4
                            _MemGet sswM, sswOff, sswPix
                            sswR = _Red32(sswPix) : sswG = _Green32(sswPix) : sswB = _Blue32(sswPix)
                            sswR = sswR + ((190 - sswR) * sswA) \ 256
                            sswG = sswG + ((110 - sswG) * sswA) \ 256
                            sswB = sswB + ((255 - sswB) * sswA) \ 256
                            sswPix = _RGB32(sswR, sswG, sswB)
                            _MemPut sswM, sswOff, sswPix
                        Next sswQ
                    End If
                End If
            Next sswX
        End If
    Next sswY
    _MemFree sswM
    SLINGSHOT_WarpStreaks sswI, sswPX, sswPY, sswRr, 60, slgsFrame
End Sub
$Checking:On

' The wormhole's presence all through the stage: violet wisps curling in from just past the screen
' edge on its side (away from the moon), swaying and rippling. Faint and short on target, longer and
' brighter drifting out toward it (slgsWarnI); at the warp they reach in to the middle and wind with
' the swirl. Under the gates, the ship and debris (drawn before them).
Sub SLINGSHOT_DrawTendrils
    Dim sstK As Integer, sstJ As Integer, sstI As Single, sstW As Single, sstExt As Single, sstCX As Single, sstCY As Single
    Dim sstWX As Single, sstWY As Single, sstReach As Single, sstAl As Single, sstTh0 As Single, sstA As Single, sstLen As Single
    Dim sstCurl As Single, sstPh As Single, sstS As Single, sstR As Single, sstTh As Single, sstE As Single
    Dim sstX1 As Single, sstY1 As Single, sstX2 As Single, sstY2 As Single, sstC As Long
    If gameState <> GS_PLAYING Or slgTendrils < 1 Then Exit Sub
    sstI = slgsWarnI : sstW = 0
    If slgsPhase = SLGS_WARP Then sstW = SLINGSHOT_WarpI!
    If sstW > sstI Then sstI = sstW
    sstWX = -slgsMoonDX : sstWY = -slgsMoonDY
    sstExt = Abs(sstWX) * scrW / 2 + Abs(sstWY) * scrH / 2
    sstCX = scrW / 2 + sstWX * (sstExt + 24) : sstCY = scrH / 2 + sstWY * (sstExt + 24)
    sstCX = sstCX + (scrW / 2 - sstCX) * sstW : sstCY = sstCY + (scrH / 2 - sstCY) * sstW
    sstReach = slgTendrilReach + (slgTendrilReachDrift - slgTendrilReach) * sstI + 24 + 160 * sstW
    sstAl = slgTendrilAlpha + (slgTendrilAlphaDrift - slgTendrilAlpha) * sstI
    ' the exit: they withdraw to the edge and fade out by slg_exit_tendril_end
    If slgsPhase = SLGS_EXIT Then
        sstE = SLG_ExitOut!(slgsExU, slgExitTendrilEnd)
        If sstE <= 0 Then Exit Sub
        sstAl = sstAl * sstE : sstReach = sstReach * (0.4 + 0.6 * sstE)
    End If
    sstTh0 = _Atan2(-sstWY, -sstWX)
    For sstK = 1 To slgTendrils
        sstA = sstTh0 + (PGN_Hash!(sstK, 1, 523) - 0.5) * slgTendrilSpread + 0.25 * Sin(slgsTick * slgTendrilSway + sstK * 1.7)
        sstA = sstA + sstW * slgsT * 0.05
        sstLen = sstReach * (0.6 + 0.4 * PGN_Hash!(sstK, 2, 523))
        sstCurl = slgTendrilCurl * (0.6 + 0.8 * PGN_Hash!(sstK, 3, 523)) * (1 + 0.3 * Sin(slgsTick * slgTendrilDrift * 0.3 + sstK)) + sstW * slgWarpTwist
        sstPh = slgsTick * slgTendrilDrift * (0.6 + 0.8 * PGN_Hash!(sstK, 4, 523)) + sstK * 2.3
        For sstJ = 0 To 16
            sstS = sstJ / 16
            sstR = sstS * sstLen
            sstTh = sstA + sstCurl * sstS * sstS + 0.22 * sstS * Sin(sstPh + sstS * 5)
            sstX2 = sstCX + Cos(sstTh) * sstR : sstY2 = sstCY + Sin(sstTh) * sstR
            If sstJ > 0 Then
                sstE = 1 - sstS
                If sstS < 0.25 Then sstE = sstE * sstS * 4
                sstC = _RGBA32(170 + Int(60 * sstS), 90 + Int(80 * sstS), 255, Int(sstAl * sstE))
                Line (sstX1, sstY1)-(sstX2, sstY2), sstC
                If sstS < 0.6 Then Line (sstX1 + 1, sstY1)-(sstX2 + 1, sstY2), _RGBA32(150, 80, 240, Int(sstAl * sstE * 0.5))
            End If
            sstX1 = sstX2 : sstY1 = sstY2
        Next sstJ
    Next sstK
End Sub

' The starfield gone plaid at the launch's peak (slg_plaid; a opacity 0..1, t 0..1 through its window):
' the streaks stretched so far they weave. A tartan centred on the view, its sett of slg_plaid_bands
' bands (widths from fixed hashes) slg_plaid_sett pixels wide and stretching out by slg_plaid_stretch,
' repeated outward both ways in slg_plaid_clr1..4: vertical bands, horizontal ones over them a little
' fainter so the crossings mix, and a light thread along each band's edge. Under the moon and the play layer.
Sub SLINGSHOT_DrawPlaid (ssqA As Single, ssqT As Single)
    Dim ssqI As Integer, ssqK As Integer, ssqPass As Integer, ssqAl As Integer, ssqThA As Integer
    Dim ssqW(1 To 16) As Single, ssqSum As Single, ssqS As Single, ssqD As Single, ssqD1 As Single, ssqC As Single, ssqHalf As Single
    Dim ssqV As _Unsigned Long, ssqClr As _Unsigned Long, ssqTh As _Unsigned Long
    If ssqA < 0.004 Then Exit Sub
    ssqS = slgPlaidSett * (1 + slgPlaidStretch * ssqT)
    ssqSum = 0
    For ssqI = 1 To slgPlaidBands
        ssqW(ssqI) = 0.35 + PGN_Hash!(ssqI, slgPlaidBands, 4242)
        ssqSum = ssqSum + ssqW(ssqI)
    Next ssqI
    For ssqI = 1 To slgPlaidBands : ssqW(ssqI) = ssqW(ssqI) * ssqS / ssqSum : Next ssqI
    ssqThA = Int(slgPlaidAlpha * ssqA * 0.5)
    ssqTh = _RGBA32(255, 240, 220, ssqThA)
    For ssqPass = 0 To 1
        ssqAl = Int(slgPlaidAlpha * ssqA * (1 - 0.25 * ssqPass))
        If ssqPass = 0 Then ssqC = scrW / 2 : ssqHalf = scrW / 2 Else ssqC = scrH / 2 : ssqHalf = scrH / 2
        ssqD = 0 : ssqK = 0
        Do While ssqD < ssqHalf
            ssqI = (ssqK Mod slgPlaidBands) + 1
            ssqV = slgPlaidClr(((ssqK + 2 * ssqPass) Mod 4) + 1)
            ssqClr = _RGBA32((ssqV \ 65536) And 255, (ssqV \ 256) And 255, ssqV And 255, ssqAl)
            ssqD1 = ssqD + ssqW(ssqI)
            If ssqPass = 0 Then
                Line (Int(ssqC + ssqD), 0)-(Int(ssqC + ssqD1) - 1, scrH - 1), ssqClr, BF
                Line (Int(ssqC - ssqD1), 0)-(Int(ssqC - ssqD) - 1, scrH - 1), ssqClr, BF
                Line (Int(ssqC + ssqD1), 0)-(Int(ssqC + ssqD1), scrH - 1), ssqTh
                Line (Int(ssqC - ssqD1), 0)-(Int(ssqC - ssqD1), scrH - 1), ssqTh
            Else
                Line (0, Int(ssqC + ssqD))-(scrW - 1, Int(ssqC + ssqD1) - 1), ssqClr, BF
                Line (0, Int(ssqC - ssqD1))-(scrW - 1, Int(ssqC - ssqD) - 1), ssqClr, BF
                Line (0, Int(ssqC + ssqD1))-(scrW - 1, Int(ssqC + ssqD1)), ssqTh
                Line (0, Int(ssqC - ssqD1))-(scrW - 1, Int(ssqC - ssqD1)), ssqTh
            End If
            ssqD = ssqD1 : ssqK = ssqK + 1
        Loop
    Next ssqPass
End Sub

Sub SLINGSHOT_DrawBack
    Dim ssbI As Integer, ssbX As Single, ssbY As Single, ssbX2 As Single, ssbY2 As Single, ssbOk As Integer, ssbOk2 As Integer
    Dim ssbL As Single, ssbW As Single, ssbS As Single, ssbK As Single, ssbF As Single, ssbC As _Unsigned Long
    _DEST backBuffer
    If gameState <> GS_PLAYING Then slgsVpRoll = vpMat : slgsVpLevel = vpMat
    ' the launch's redshift (SLG_Redshift!): the stars and their streaks shifted toward red, a wash over the scenery
    ssbS = SLG_BoostShape!(SLINGSHOT_LaunchC!)
    ssbK = slgRedshift * ssbS
    ' streaks: each star drawn back along its motion, longer at the slingshot and in the sweep
    ssbL = 0.4 + slgStarStreak * SLINGSHOT_SlingK!
    ssbW = slgStarSweep * SLG_Round!(slgsP) * 6
    If ssbL > 0.5 Or ssbW > 0.2 Or ssbK > 0.01 Then
        For ssbI = 1 To E3D_sfCount
            COMBAT_Project E3D_sfX(ssbI), E3D_sfY(ssbI), E3D_sfZ(ssbI), ssbX, ssbY, ssbOk
            COMBAT_Project E3D_sfX(ssbI) + ssbL, E3D_sfY(ssbI) + slgMoonY * ssbW, E3D_sfZ(ssbI) + slgMoonZ * ssbW, ssbX2, ssbY2, ssbOk2
            If ssbOk And ssbOk2 Then
                If ssbX >= 0 And ssbX < scrW And ssbY >= 0 And ssbY < scrH Then
                    ssbC = E3D_sfClr(ssbI)
                    If ssbK > 0.01 Then ssbC = SLG_RedshiftClr~&(ssbC, ssbK)
                    Line (ssbX, ssbY)-(ssbX2, ssbY2), ssbC
                End If
            End If
        Next ssbI
    End If
    ' the plaid, from the launch's peak (in the exit) for slg_plaid_secs
    If slgsPhase = SLGS_EXIT Then
        ssbF = slgsExF - slgBoostPeak * slgExitFrames
        SLINGSHOT_DrawPlaid SLG_PlaidA!(ssbF), ssbF / (slgPlaidSecs * 60)
    End If

    SLINGSHOT_DrawGiant
    SLINGSHOT_MoonAt
    SLINGSHOT_DrawMoon
    If slgsPhase = SLGS_WARP Then SLINGSHOT_WarpStars SLINGSHOT_WarpI!
    SLINGSHOT_DrawTendrils
    SLINGSHOT_WarnPull
    If ssbS > 0.004 And slgRedshiftWash > 0 Then Line (0, 0)-(scrW - 1, scrH - 1), _RGBA32(slgRedshiftR, slgRedshiftG, slgRedshiftB, Int(slgRedshiftWash * ssbS)), BF
    SLINGSHOT_PlayLayer
    SLINGSHOT_DrawLimbHeat
    SLINGSHOT_DrawHeat
    SLINGSHOT_DrawGates
    SLINGSHOT_DrawGhosts
End Sub

' The pocket's colour: green inside, amber in the grace second, red (moon side) or violet (outer
' side) while the gauge drains.
Function SLINGSHOT_Clr& (sskA As Integer)
    Dim sskAl As Integer
    sskAl = sskA
    If sskAl < 0 Then sskAl = 0
    If sskAl > 255 Then sskAl = 255
    If slgsInside Then
        SLINGSHOT_Clr& = _RGBA32(90, 255, 170, sskAl)
    ElseIf slgOutT <= slgGrace Then
        SLINGSHOT_Clr& = _RGBA32(255, 200, 60, sskAl)
    ElseIf SLG_Side!(player.py, player.pz, slgsP) > 0 Then
        SLINGSHOT_Clr& = _RGBA32(255, 70, 50, sskAl)
    Else
        SLINGSHOT_Clr& = _RGBA32(200, 110, 255, sskAl)
    End If
End Function

' The guidance gates' colour: the pocket's colour (SLINGSHOT_Clr&) eased toward its own grey by
' slg_ring_sat (1: the full colour) and dimmed to slg_ring_bright, so the states stay apart but the
' gates sit back behind the play.
Function SLINGSHOT_RingClr& (ssrA As Integer)
    Dim ssrC As _Unsigned Long, ssrR As Single, ssrG As Single, ssrB As Single, ssrL As Single
    ssrC = SLINGSHOT_Clr&(ssrA)
    ssrR = _Red32(ssrC) : ssrG = _Green32(ssrC) : ssrB = _Blue32(ssrC)
    ssrL = 0.3 * ssrR + 0.59 * ssrG + 0.11 * ssrB
    ssrR = (ssrL + (ssrR - ssrL) * slgRingSat) * slgRingBright
    ssrG = (ssrL + (ssrG - ssrL) * slgRingSat) * slgRingBright
    ssrB = (ssrL + (ssrB - ssrL) * slgRingSat) * slgRingBright
    SLINGSHOT_RingClr& = _RGBA32(ssrR, ssrG, ssrB, _Alpha32(ssrC))
End Function

' One ring of the pocket ssgD world units ahead along the bent trajectory (progress ssgP), facing
' along the path there, segments from angle a0 to a1. -1 when drawn, 0 when behind the moon's limb.
Function SLINGSHOT_Ring% (ssgD As Single, ssgP As Single, ssgA0 As Single, ssgA1 As Single, ssgClr As Long, ssgSegs As Integer)
    Dim ssgI As Integer, ssgA As Single, ssgR As Single, ssgPY As Single, ssgPZ As Single
    Dim ssgCX As Single, ssgCY As Single, ssgCZ As Single, ssgPhi As Single, ssgNX As Single, ssgNL As Single
    Dim ssgX1 As Single, ssgY1 As Single, ssgX2 As Single, ssgY2 As Single, ssgOk As Integer, ssgOk2 As Integer
    Dim ssgSX As Single, ssgSY As Single, ssgU As Single, ssgV As Single
    ssgPY = SLG_PocketY!(ssgP) : ssgPZ = SLG_PocketZ!(ssgP) : ssgR = SLG_PocketR!(ssgP)
    SLINGSHOT_PathPoint ssgD, ssgPY * slgMoonZ - ssgPZ * slgMoonY, ssgPY * slgMoonY + ssgPZ * slgMoonZ, ssgCX, ssgCY, ssgCZ, ssgPhi
    SLINGSHOT_Ring% = 0
    COMBAT_Project ssgCX, ssgCY, ssgCZ, ssgSX, ssgSY, ssgOk
    If ssgOk = 0 Then Exit Function
    If (ssgSX - slgsMoonX) ^ 2 + (ssgSY - slgsMoonY) ^ 2 < (slgsMoonR - 2) ^ 2 Then Exit Function
    SLINGSHOT_Ring% = -1
    ' the ring's plane: across the moon direction (c), and the bent normal n = (-sin phi, cos phi along m)
    ssgNX = -Sin(ssgPhi) : ssgNL = Cos(ssgPhi)
    For ssgI = 0 To ssgSegs
        ssgA = ssgA0 + (ssgA1 - ssgA0) * ssgI / ssgSegs
        ssgU = Cos(ssgA) * ssgR : ssgV = Sin(ssgA) * ssgR
        COMBAT_Project ssgCX + ssgV * ssgNX, ssgCY + ssgU * slgMoonZ + ssgV * ssgNL * slgMoonY, ssgCZ - ssgU * slgMoonY + ssgV * ssgNL * slgMoonZ, ssgX2, ssgY2, ssgOk2
        If ssgI > 0 And ssgOk And ssgOk2 Then Line (ssgX1, ssgY1)-(ssgX2, ssgY2), ssgClr
        ssgX1 = ssgX2 : ssgY1 = ssgY2 : ssgOk = ssgOk2
    Next ssgI
End Function

' The gates ahead along the bent trajectory, far to near, fading and thinning with distance, guide
' dots joining their centres; then the brackets around the window at the ship's plane. Drawn before
' the 3D scene, so the ship and the debris cover them.
Sub SLINGSHOT_DrawGates
    Dim ssdK As Integer, ssdJ As Integer, ssdD As Single, ssdDD As Single, ssdP As Single, ssdQ As Integer, ssdClr As Long
    Dim ssdOfs As Single, ssdBase As Long, ssdLook As Single, ssdF As Single, ssdA As Integer, ssdOk As Integer, ssdDrawn As Integer, ssdShown As Integer
    Dim ssdPY As Single, ssdPZ As Single, ssdX As Single, ssdY As Single, ssdZ As Single, ssdPhi As Single, ssdSX As Single, ssdSY As Single
    If gameState <> GS_PLAYING Or slgsPhase = SLGS_WARP Then Exit Sub
    ssdOfs = slgsScroll - Int(slgsScroll / slgRingGap) * slgRingGap
    ssdBase = Int(slgsScroll / slgRingGap)
    ssdLook = slgRingCount * slgRingGap
    For ssdK = slgRingCount To 1 Step -1
        ssdD = ssdK * slgRingGap - ssdOfs
        ssdP = slgsP + ssdD / SLG_WorldLen!
        If ssdD >= slgRingNear And ssdP <= 1 Then
            ssdF = 1 - (ssdD - slgRingNear) / (ssdLook - slgRingNear)
            If ssdF < 0 Then ssdF = 0
            ssdA = Int((18 + 215 * ssdF ^ slgRingFade) * SLG_EnterK!(slgsEnterF))
            ssdClr = SLINGSHOT_RingClr&(ssdA)
            ssdDrawn = -1 : ssdShown = SLG_RingShown%(ssdBase + ssdK, ssdD)
            If ssdShown Then ssdDrawn = SLINGSHOT_Ring%(ssdD, ssdP, 0, _PI(2), ssdClr, 12 + Int(12 * ssdF))
            ' guide dots back toward the gate before (drawn or not, so the dots run on between the gates shown)
            If ssdDrawn Then
                For ssdJ = 0 To slgRingDots
                    ssdDD = ssdD - slgRingGap * ssdJ / (slgRingDots + 1)
                    If ssdDD >= slgRingNear Then
                        ssdP = slgsP + ssdDD / SLG_WorldLen!
                        ssdPY = SLG_PocketY!(ssdP) : ssdPZ = SLG_PocketZ!(ssdP)
                        SLINGSHOT_PathPoint ssdDD, ssdPY * slgMoonZ - ssdPZ * slgMoonY, ssdPY * slgMoonY + ssdPZ * slgMoonZ, ssdX, ssdY, ssdZ, ssdPhi
                        COMBAT_Project ssdX, ssdY, ssdZ, ssdSX, ssdSY, ssdOk
                        If ssdOk Then
                            If (ssdSX - slgsMoonX) ^ 2 + (ssdSY - slgsMoonY) ^ 2 >= (slgsMoonR - 2) ^ 2 Then
                                If ssdJ = 0 And ssdShown Then Circle (ssdSX, ssdSY), 1, ssdClr Else PSet (ssdSX, ssdSY), ssdClr
                            End If
                        End If
                    End If
                Next ssdJ
            End If
        End If
    Next ssdK
    ' brackets around the window at the ship (fading with the slingshot HUD in the exit)
    ssdA = 255
    If slgsPhase = SLGS_EXIT Then ssdA = Int(255 * SLG_ExitOut!(slgsExU, slgExitHudEnd))
    ssdA = Int(ssdA * SLG_EnterK!(slgsEnterF))
    If ssdA <= 0 Then Exit Sub
    ssdClr = SLINGSHOT_RingClr&(ssdA)
    For ssdQ = 0 To 3
        ssdDrawn = SLINGSHOT_Ring%(0.5, slgsP, ssdQ * _PI / 2 + 0.35, ssdQ * _PI / 2 + 1.22, ssdClr, 8)
    Next ssdQ
End Sub

' Ghosts: where the ship will be at each of the next slg_ghost_count gates' (those drawn) depth with no further
' input (SLG_Predict), a faint ship outline on the bent trajectory, green inside that gate and red
' outside, fading with distance. Play layer, before the 3D scene (the ship covers them).
Sub SLINGSHOT_DrawGhosts
    Dim ssgK As Integer, ssgN As Integer, ssgD As Single, ssgP As Single, ssgY As Single, ssgZ As Single, ssgOfs As Single
    Dim ssgWX As Single, ssgWY As Single, ssgWZ As Single, ssgPhi As Single, ssgSX As Single, ssgSY As Single, ssgEX As Single, ssgEY As Single
    Dim ssgOk As Integer, ssgOk2 As Integer, ssgS As Single, ssgA As Single, ssgClr As Long, ssgBase As Long
    If slgGhosts = 0 Or gameState <> GS_PLAYING Or slgsPhase <> SLGS_FLY Then Exit Sub
    ssgOfs = slgsScroll - Int(slgsScroll / slgRingGap) * slgRingGap
    ssgBase = Int(slgsScroll / slgRingGap)
    ssgK = 0 : ssgN = 0
    Do While ssgN < slgGhostCount And ssgK < slgRingCount
        ssgK = ssgK + 1
        ssgD = ssgK * slgRingGap - ssgOfs
        ssgP = slgsP + ssgD / SLG_WorldLen!
        If ssgP > 1 Then Exit Do
        If ssgD >= slgRingNear And SLG_RingShown%(ssgBase + ssgK, ssgD) Then
            ssgN = ssgN + 1
            SLG_Predict slgsP, CLng(ssgD / SLG_Speed!(settingNerf)), settingNerf, PLAYER_ACCEL, player.py, player.pz, playerVY, playerVZ, ssgY, ssgZ
            SLINGSHOT_PathPoint ssgD, ssgY * slgMoonZ - ssgZ * slgMoonY, ssgY * slgMoonY + ssgZ * slgMoonZ, ssgWX, ssgWY, ssgWZ, ssgPhi
            COMBAT_Project ssgWX, ssgWY, ssgWZ, ssgSX, ssgSY, ssgOk
            COMBAT_Project ssgWX, ssgWY + slgGhostSize * 0.5, ssgWZ, ssgEX, ssgEY, ssgOk2
            If ssgOk And ssgOk2 Then
                If (ssgSX - slgsMoonX) ^ 2 + (ssgSY - slgsMoonY) ^ 2 >= (slgsMoonR - 2) ^ 2 Then
                    ssgS = Sqr((ssgEX - ssgSX) ^ 2 + (ssgEY - ssgSY) ^ 2)
                    If ssgS < 5 Then ssgS = 5
                    If ssgS > 18 Then ssgS = 18
                    ssgA = slgGhostAlpha * (1 - 0.6 * (ssgN - 1) / slgGhostCount)
                    If SLG_Inside%(ssgY, ssgZ, ssgP) Then ssgClr = _RGBA32(210, 245, 255, ssgA) Else ssgClr = _RGBA32(255, 110, 90, ssgA)
                    ' seen from behind: wings, and the hull rising to its fin
                    Line (ssgSX - ssgS * 1.6, ssgSY + ssgS * 0.2)-(ssgSX + ssgS * 1.6, ssgSY + ssgS * 0.2), ssgClr
                    Line (ssgSX - ssgS * 0.5, ssgSY + ssgS * 0.2)-(ssgSX, ssgSY - ssgS * 0.6), ssgClr
                    Line (ssgSX + ssgS * 0.5, ssgSY + ssgS * 0.2)-(ssgSX, ssgSY - ssgS * 0.6), ssgClr
                End If
            End If
        End If
    Loop
End Sub

' Intercepts: each piece of debris crossing the ship's plane within slg_intercept_secs gets a
' ring there (combat's impact ring), shrinking as it closes; red when it will pass within
' slg_intercept_hit of where the ship will be by then with no further input. Play layer, after the
' scene and before the steer arrow.
Sub SLINGSHOT_DrawIntercepts
    Dim ssiI As Integer, ssiT As Single, ssiF As Single, ssiY As Single, ssiZ As Single, ssiR As Single
    If slgIntercepts = 0 Or gameState <> GS_PLAYING Or slgsPhase <> SLGS_FLY Then Exit Sub
    For ssiI = 1 To MAX_ASTEROIDS
        If asteroids(ssiI).active Then
            ssiT = SLG_CrossFrames!(asteroids(ssiI).px - player.px, asteroids(ssiI).vx)
            If ssiT >= 0 And ssiT <= slgInterceptSecs * 60 Then
                ssiF = ssiT / (slgInterceptSecs * 60)
                ssiR = slgInterceptRNear + (slgInterceptRFar - slgInterceptRNear) * ssiF
                SLG_Predict slgsP, CLng(ssiT), settingNerf, PLAYER_ACCEL, player.py, player.pz, playerVY, playerVZ, ssiY, ssiZ
                If SLG_Hits%(slgsAstY(ssiI), slgsAstZ(ssiI), ssiY, ssiZ, slgInterceptHit) Then
                    COMBAT_ImpactRing player.px, slgsAstY(ssiI), slgsAstZ(ssiI), ssiR, ssiF, 255, 90, 60
                Else
                    COMBAT_ImpactRing player.px, slgsAstY(ssiI), slgsAstZ(ssiI), ssiR, 0.6 + 0.4 * ssiF, 120, 220, 255
                End If
            End If
        End If
    Next ssiI
End Sub

' Off-centre: an arrow from beside the ship toward the window, starting clear of the ship's body.
Sub SLINGSHOT_DrawPocket
    Dim ssdK As Integer, ssdClr As Long, ssdTX As Single, ssdTY As Single, ssdOk As Integer, ssdOk2 As Integer
    Dim ssdPX As Single, ssdPY As Single, ssdLen As Single, ssdUX As Single, ssdUY As Single, ssdIn As Single
    If gameState <> GS_PLAYING Or slgsPhase = SLGS_WARP Then Exit Sub
    _DEST backBuffer
    SLINGSHOT_DrawSparks
    SLINGSHOT_DrawIntercepts
    If slgsInside Or slgsPhase = SLGS_EXIT Then Exit Sub
    COMBAT_Project player.px, player.py, player.pz, ssdPX, ssdPY, ssdOk
    ssdUX = SLG_PocketY!(slgsP) - player.py : ssdUY = SLG_PocketZ!(slgsP) - player.pz
    ssdLen = Sqr(ssdUX * ssdUX + ssdUY * ssdUY) + 0.0001
    COMBAT_Project player.px, player.py + ssdUX / ssdLen, player.pz + ssdUY / ssdLen, ssdTX, ssdTY, ssdOk2   ' a step toward the window: the window itself can be outside the view
    If ssdOk And ssdOk2 Then
        ssdUX = ssdTX - ssdPX : ssdUY = ssdTY - ssdPY
        ssdLen = Sqr(ssdUX * ssdUX + ssdUY * ssdUY)
        If ssdLen > 4 Then
            ssdUX = ssdUX / ssdLen : ssdUY = ssdUY / ssdLen
            ssdClr = SLINGSHOT_Clr&(150 + Int(100 * (0.5 + 0.5 * Sin(tt * 14))))
            ssdIn = 26 : ssdLen = 54
            For ssdK = -1 To 1
                Line (ssdPX + ssdUX * ssdIn + ssdUY * ssdK, ssdPY + ssdUY * ssdIn - ssdUX * ssdK)-(ssdPX + ssdUX * ssdLen + ssdUY * ssdK, ssdPY + ssdUY * ssdLen - ssdUX * ssdK), ssdClr
                Line (ssdPX + ssdUX * ssdLen, ssdPY + ssdUY * ssdLen + ssdK)-(ssdPX + ssdUX * (ssdLen - 9) + ssdUY * 6, ssdPY + ssdUY * (ssdLen - 9) - ssdUX * 6 + ssdK), ssdClr
                Line (ssdPX + ssdUX * ssdLen, ssdPY + ssdUY * ssdLen + ssdK)-(ssdPX + ssdUX * (ssdLen - 9) - ssdUY * 6, ssdPY + ssdUY * (ssdLen - 9) + ssdUX * 6 + ssdK), ssdClr
            Next ssdK
        End If
    End If
End Sub

' The exit's card, centred above the ship over a dim band: the bonus and the wormhole loops it took
' (SLG_ExitCard!).
Sub SLINGSHOT_DrawCard
    Dim sscA As Single, sscAl As Integer
    sscA = SLG_ExitCard!(slgsExU)
    sscAl = Int(255 * sscA)
    If sscAl <= 0 Then Exit Sub
    Line (0, scrH \ 2 - 62)-(scrW - 1, scrH \ 2 - 22), _RGBA(0, 0, 10, Int(110 * sscA)), BF
    FONT_PrintCenteredAlpha fontPalette(15), backBuffer, "SLINGSHOT +" + LTrim$(Str$(SLGS_BONUS)), scrH \ 2 - 54, scrW, sscAl
    FONT_PrintCenteredAlpha fontPalette(5), backBuffer, "WORMHOLE LOOPS" + Str$(slgsLoops), scrH \ 2 - 36, scrW, sscAl
End Sub

Sub SLINGSHOT_DrawHud
    Dim sshFill As Integer, sshClr As Long, sshA As Integer, sshTxt As String, sshPal As Integer, sshU As Single, sshI As Single, sshK As Single
    _DEST backBuffer
    ' --slingshot-dev: which sound is playing (K switches), and L (the loops to one short of a 1UP), and the
    ' waypoint giant (D hides and shows it)
    If cliSlingshotDev Then
        If slgsSndOld Then sshTxt = "SOUND: OLD  K: A/B" : sshPal = 5 Else sshTxt = "SOUND: NEW  K: A/B" : sshPal = 11
        FONT_PrintAlpha fontPalette(sshPal), backBuffer, sshTxt, 4, scrH - 30, 230
        FONT_PrintAlpha fontPalette(11), backBuffer, "LOOPS" + Str$(slgsLoops) + "  L: 1UP ON NEXT LOOP", 4, scrH - 44, 230
        If giantHidden Then sshTxt = "GIANT: OFF  D: A/B" : sshPal = 5 Else sshTxt = "GIANT: ON  D: A/B" : sshPal = 11
        FONT_PrintAlpha fontPalette(sshPal), backBuffer, sshTxt, 4, scrH - 58, 230
        sshTxt = ""
    End If
    ' the wormhole: the swirl and the streaks pulled in over everything, a flash hiding the jump back
    If slgsPhase = SLGS_WARP Then
        sshI = SLINGSHOT_WarpI!
        SLINGSHOT_WarpTint sshI
        SLINGSHOT_WarpStreaks sshI, scrW / 2, scrH / 2, 270, slgWarpStreaks, slgsT
    End If

    ' the slingshot HUD, faded out over the start of the exit (sshK: 1 on the stage)
    sshK = 1
    If slgsPhase = SLGS_EXIT Then sshK = SLG_ExitOut!(slgsExU, slgExitHudEnd)
    sshK = sshK * SLG_EnterK!(slgsEnterF)
    If sshK > 0 Then
        ' phase and progress, top centre
        If slgsP < slgRoundA Then
            sshTxt = "APPROACH" : sshPal = 11
        ElseIf slgsP < slgRoundB Then
            sshTxt = "ROUNDING THE MOON" : sshPal = 14
        Else
            sshTxt = "SLINGSHOT!" : sshPal = 15
        End If
        FONT_PrintCenteredAlpha fontPalette(sshPal), backBuffer, sshTxt, 22, scrW, Int(220 * sshK)
        Line (scrW \ 2 - 50, 35)-(scrW \ 2 + 50, 36), _RGBA(40, 60, 80, Int(200 * sshK)), BF
        Line (scrW \ 2 - 50, 35)-(scrW \ 2 - 50 + Int(100 * slgsP), 36), _RGBA(140, 210, 255, Int(230 * sshK)), BF
        Line (scrW \ 2 - 50 + Int(100 * slgRoundA), 33)-(scrW \ 2 - 50 + Int(100 * slgRoundA), 38), _RGBA(255, 220, 120, Int(200 * sshK))
        Line (scrW \ 2 - 50 + Int(100 * slgRoundB), 33)-(scrW \ 2 - 50 + Int(100 * slgRoundB), 38), _RGBA(255, 220, 120, Int(200 * sshK))
        If slgsLoops > 0 Then FONT_PrintCenteredAlpha fontPalette(5), backBuffer, "WORMHOLE LOOPS" + Str$(slgsLoops), 42, scrW, Int(200 * sshK)

        ' the gauge, bottom centre
        FONT_PrintAlpha fontPalette(11), backBuffer, "Q ZONE", scrW \ 2 - 54, scrH - 16, Int(255 * sshK)
        sshFill = Int(slgGauge * 50)
        Line (scrW \ 2 + 4, scrH - 14)-(scrW \ 2 + 56, scrH - 5), _RGBA(15, 20, 30, Int(255 * sshK)), BF
        sshClr = SLINGSHOT_Clr&(Int(255 * sshK))
        If slgsInside = 0 And slgOutT <= slgGrace And (Int(tt * 20) Mod 2) = 0 Then sshClr = _RGBA32(255, 255, 200, Int(255 * sshK))
        If sshFill > 0 Then Line (scrW \ 2 + 5, scrH - 13)-(scrW \ 2 + 5 + sshFill, scrH - 6), sshClr, BF
        Line (scrW \ 2 + 4, scrH - 14)-(scrW \ 2 + 56, scrH - 5), _RGBA(70, 90, 100, Int(255 * sshK)), B
    End If
    If slgsPhase = SLGS_EXIT Then SLINGSHOT_DrawCard

    ' warnings
    If slgsPhase = SLGS_FLY And slgsInside = 0 And settingNerf = 0 Then
        sshA = 160 + Int(95 * Sin(tt * 16))
        If slgOutT <= slgGrace Then
            FONT_PrintCenteredAlpha fontPalette(14), backBuffer, "LEAVING THE Q ZONE", scrH - 30, scrW, sshA
        ElseIf SLG_Side!(player.py, player.pz, slgsP) > 0 Then
            FONT_PrintCenteredAlpha fontPalette(12), backBuffer, "PULLING INTO THE MOON", scrH - 30, scrW, sshA
        Else
            FONT_PrintCenteredAlpha fontPalette(13), backBuffer, "DRIFTING TO THE WORMHOLE", scrH - 30, scrW, sshA
        End If
    End If

    ' the dive: red closing in
    If slgsPhase = SLGS_DIVE Then
        sshU = slgsT / slgDiveFrames
        Line (0, 0)-(scrW - 1, scrH - 1), _RGBA(255, 60, 20, Int(150 * sshU)), BF
        FONT_PrintCenteredAlpha fontPalette(12), backBuffer, "MOON DIVE", scrH \ 2 - 20, scrW, 255
    End If

    If slgsPhase = SLGS_WARP Then
        sshU = slgsT / slgWarpFrames
        sshA = Int(255 * (1 - Abs(sshU - 0.5) * 4.5))
        If sshA > 0 Then Line (0, 0)-(scrW - 1, scrH - 1), _RGBA(225, 200, 255, sshA), BF
        If sshU < 0.5 Then
            FONT_PrintCenteredAlpha fontPalette(5), backBuffer, "WORMHOLE", scrH \ 2 + 30, scrW, 255
        Else
            FONT_PrintCenteredAlpha fontPalette(5), backBuffer, "THROWN BACK - LOOP" + Str$(slgsLoops), scrH \ 2 + 30, scrW, 255
        End If
    End If
End Sub
