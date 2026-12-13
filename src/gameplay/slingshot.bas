' slingshot.bas -- the gravitational slingshot around a moon (#356, prototype): pure logic
'
' The stage is a progress p from 0 to 1 over slg_secs. The pocket (the approach window) is a
' circle in the ship's Y/Z plane whose centre and radius follow p; the moon pulls the ship toward
' its side; a gauge drains once the ship has been outside the pocket for slg_grace seconds. All
' tuning is assets/config/slingshot.ini. No rendering, no game objects, no RNG here, so tests
' drive it with plain numbers (tests/slingshot_test.bas); src/state/slingshot.bas plays it.
'   ok = SLG_Load%                 read cfgSlingshot; 0 + slgLoadErr on a bad value
'   s = SLG_Secs!(nerf)            stage length in seconds
'   y = SLG_PocketY!(p)  z = SLG_PocketZ!(p)  r = SLG_PocketR!(p)   the pocket at progress p
'   k = SLG_Inside%(y, z, p)       -1 when the ship at (y, z) is inside the pocket
'   d = SLG_Side!(y, z, p)         offset along the moon direction from the pocket centre (+ = moon side)
'   d = SLG_OutDist!(y, z, p)      how far outside the pocket edge (0 inside)
'   g = SLG_Gravity!(p)            drift per frame toward the moon
'   r = SLG_Round!(p)              0..1: how hard the ship is rounding the moon (camera, moon)
'   s = SLG_Sling!(p)              0..1: the slingshot burst after the rounding (FOV, streaks)
'   SLG_GaugeReset / SLG_GaugeStep inside, outDist, nerf     the gauge (slgGauge, slgOutT), one frame
'   o = SLG_Outcome%(p, y, z, nerf)  SLG_NONE / SLG_DIVE / SLG_WORMHOLE / SLG_SUCCESS this frame
'   f = SLG_FuelBurn!(steering)    fuel burnt this frame in the well
' Local variable prefix: slg*

Const SLG_NONE = 0
Const SLG_DIVE = 1
Const SLG_WORMHOLE = 2
Const SLG_SUCCESS = 3
Const SLG_DT = 1 / 60

Dim Shared cfgSlingshot As String
Dim Shared slgLoadErr As String
Dim Shared slgSecs As Single, slgNerfSecs As Single, slgSpeed As Single
Dim Shared slgMoonY As Single, slgMoonZ As Single, slgRoundA As Single, slgRoundB As Single
Dim Shared slgDepth As Single, slgSwing As Single, slgCycles As Single, slgR0 As Single, slgRRound As Single
Dim Shared slgGrace As Single, slgDrain As Single, slgDrainUnit As Single, slgRefill As Single, slgCrash As Single
Dim Shared slgGravBase As Single, slgGravRound As Single, slgFuelBase As Single, slgFuelSteer As Single
Dim Shared slgDebrisSecs As Single, slgDebrisX As Single, slgDebrisRMin As Single, slgDebrisRMax As Single
Dim Shared slgWarpFrames As Integer, slgDiveFrames As Integer
Dim Shared slgCamRoll As Single, slgCamBank As Single, slgCamSwing As Single, slgCamLook As Single, slgFovKick As Single
Dim Shared slgStarSweep As Single, slgStarStreak As Single
Dim Shared slgMoonR0 As Single, slgMoonR1 As Single, slgMoonR2 As Single
Dim Shared slgGauge As Single, slgOutT As Single

Function SLG_Num! (slgnKey As String)
    Dim slgnV As String
    slgnV = CFG_Get$(cfgSlingshot, slgnKey)
    If slgnV = "" And slgLoadErr = "" Then slgLoadErr = "config/slingshot.ini has no " + slgnKey
    SLG_Num! = Val(slgnV)
End Function

Function SLG_Load%
    Dim slglA As Single
    SLG_Load% = 0
    slgLoadErr = ""
    slgSecs = SLG_Num!("slg_secs")
    slgNerfSecs = SLG_Num!("slg_nerf_secs")
    slgSpeed = SLG_Num!("slg_speed")
    slglA = SLG_Num!("slg_moon_angle") * _PI / 180
    slgMoonY = Sin(slglA) : slgMoonZ = Cos(slglA)
    slgRoundA = SLG_Num!("slg_round_start")
    slgRoundB = SLG_Num!("slg_round_end")
    slgDepth = SLG_Num!("slg_pocket_depth")
    slgSwing = SLG_Num!("slg_pocket_swing")
    slgCycles = SLG_Num!("slg_pocket_cycles")
    slgR0 = SLG_Num!("slg_pocket_r")
    slgRRound = SLG_Num!("slg_pocket_r_round")
    slgGrace = SLG_Num!("slg_grace")
    slgDrain = SLG_Num!("slg_drain")
    slgDrainUnit = SLG_Num!("slg_drain_per_unit")
    slgRefill = SLG_Num!("slg_refill")
    slgCrash = SLG_Num!("slg_crash_depth")
    slgGravBase = SLG_Num!("slg_grav_base")
    slgGravRound = SLG_Num!("slg_grav_round")
    slgFuelBase = SLG_Num!("slg_fuel_base")
    slgFuelSteer = SLG_Num!("slg_fuel_steer")
    slgDebrisSecs = SLG_Num!("slg_debris_secs")
    slgDebrisX = SLG_Num!("slg_debris_x")
    slgDebrisRMin = SLG_Num!("slg_debris_r_min")
    slgDebrisRMax = SLG_Num!("slg_debris_r_max")
    slgWarpFrames = SLG_Num!("slg_warp_frames")
    slgDiveFrames = SLG_Num!("slg_dive_frames")
    slgCamRoll = SLG_Num!("slg_cam_roll")
    slgCamBank = SLG_Num!("slg_cam_bank")
    slgCamSwing = SLG_Num!("slg_cam_swing")
    slgCamLook = SLG_Num!("slg_cam_look")
    slgFovKick = SLG_Num!("slg_cam_fov_kick")
    slgStarSweep = SLG_Num!("slg_star_sweep")
    slgStarStreak = SLG_Num!("slg_star_streak")
    slgMoonR0 = SLG_Num!("slg_moon_r_far")
    slgMoonR1 = SLG_Num!("slg_moon_r_round")
    slgMoonR2 = SLG_Num!("slg_moon_r_peak")
    If slgLoadErr <> "" Then Exit Function
    If slgSecs <= 0 Or slgNerfSecs <= 0 Or slgSpeed <= 0 Then slgLoadErr = "config/slingshot.ini needs slg_secs, slg_nerf_secs and slg_speed above 0" : Exit Function
    If slgRoundA <= 0 Or slgRoundB <= slgRoundA Or slgRoundB >= 1 Then slgLoadErr = "config/slingshot.ini needs 0 < slg_round_start < slg_round_end < 1" : Exit Function
    If slgR0 <= 0 Or slgRRound <= 0 Then slgLoadErr = "config/slingshot.ini needs pocket radii above 0" : Exit Function
    If slgGrace < 0 Or slgDrain <= 0 Or slgDrainUnit < 0 Or slgRefill < 0 Then slgLoadErr = "config/slingshot.ini: slg_drain above 0; grace, drain_per_unit and refill not negative" : Exit Function
    If slgCrash <= 0 Then slgLoadErr = "config/slingshot.ini slg_crash_depth must be above 0" : Exit Function
    If slgGravBase < 0 Or slgGravRound < 0 Or slgFuelBase < 0 Or slgFuelSteer < 0 Then slgLoadErr = "config/slingshot.ini: gravity and fuel values can't be negative" : Exit Function
    If slgDebrisSecs <= 0 Or slgDebrisRMax < slgDebrisRMin Then slgLoadErr = "config/slingshot.ini: slg_debris_secs above 0, slg_debris_r_max >= slg_debris_r_min" : Exit Function
    If slgWarpFrames < 2 Or slgDiveFrames < 1 Then slgLoadErr = "config/slingshot.ini: slg_warp_frames at least 2, slg_dive_frames at least 1" : Exit Function
    SLG_Load% = -1
End Function

Function SLG_Secs! (slgsNerf As Integer)
    If slgsNerf Then SLG_Secs! = slgNerfSecs Else SLG_Secs! = slgSecs
End Function

' 0 below e0, 1 above e1, smooth in between
Function SLG_Smooth! (slgsE0 As Single, slgsE1 As Single, slgsX As Single)
    Dim slgsT As Single
    slgsT = (slgsX - slgsE0) / (slgsE1 - slgsE0)
    If slgsT < 0 Then slgsT = 0
    If slgsT > 1 Then slgsT = 1
    SLG_Smooth! = slgsT * slgsT * (3 - 2 * slgsT)
End Function

' 0 outside a..b, rising to 1 at the middle
Function SLG_Hump! (slghA As Single, slghB As Single, slghX As Single)
    Dim slghT As Single
    If slghX <= slghA Or slghX >= slghB Then SLG_Hump! = 0 : Exit Function
    slghT = Sin(_PI * (slghX - slghA) / (slghB - slghA))
    SLG_Hump! = slghT * slghT
End Function

Function SLG_Round! (slgrP As Single)
    SLG_Round! = SLG_Hump!(slgRoundA, slgRoundB, slgrP)
End Function

Function SLG_Sling! (slgslP As Single)
    SLG_Sling! = SLG_Hump!(slgRoundB - 0.04, 1.0, slgslP)
End Function

' how far toward the moon the pocket sits, and its weave across the moon direction
Function SLG_DepthAt! (slgdP As Single)
    SLG_DepthAt! = slgDepth * SLG_Smooth!(0, slgRoundA, slgdP) * (1 - 0.5 * SLG_Smooth!(slgRoundB, 1, slgdP))
End Function

Function SLG_SwingAt! (slgwP As Single)
    SLG_SwingAt! = slgSwing * Sin(2 * _PI * slgCycles * slgwP)
End Function

' moon direction (slgMoonY, slgMoonZ); across it (slgMoonZ, -slgMoonY)
Function SLG_PocketY! (slgpyP As Single)
    SLG_PocketY! = slgMoonY * SLG_DepthAt!(slgpyP) + slgMoonZ * SLG_SwingAt!(slgpyP)
End Function

Function SLG_PocketZ! (slgpzP As Single)
    SLG_PocketZ! = slgMoonZ * SLG_DepthAt!(slgpzP) - slgMoonY * SLG_SwingAt!(slgpzP)
End Function

Function SLG_PocketR! (slgprP As Single)
    Dim slgprK As Single
    slgprK = SLG_Smooth!(slgRoundA - 0.1, slgRoundA + 0.05, slgprP) - SLG_Smooth!(slgRoundB, 1, slgprP)
    SLG_PocketR! = slgR0 + (slgRRound - slgR0) * slgprK
End Function

Function SLG_Side! (slgsdY As Single, slgsdZ As Single, slgsdP As Single)
    SLG_Side! = (slgsdY - SLG_PocketY!(slgsdP)) * slgMoonY + (slgsdZ - SLG_PocketZ!(slgsdP)) * slgMoonZ
End Function

Function SLG_OutDist! (slgodY As Single, slgodZ As Single, slgodP As Single)
    Dim slgodDY As Single, slgodDZ As Single, slgodD As Single
    slgodDY = slgodY - SLG_PocketY!(slgodP)
    slgodDZ = slgodZ - SLG_PocketZ!(slgodP)
    slgodD = Sqr(slgodDY * slgodDY + slgodDZ * slgodDZ) - SLG_PocketR!(slgodP)
    If slgodD < 0 Then slgodD = 0
    SLG_OutDist! = slgodD
End Function

Function SLG_Inside% (slgiY As Single, slgiZ As Single, slgiP As Single)
    Dim slgiDY As Single, slgiDZ As Single, slgiR As Single
    slgiDY = slgiY - SLG_PocketY!(slgiP)
    slgiDZ = slgiZ - SLG_PocketZ!(slgiP)
    slgiR = SLG_PocketR!(slgiP)
    SLG_Inside% = (slgiDY * slgiDY + slgiDZ * slgiDZ <= slgiR * slgiR)
End Function

' the moon's pull: building over the approach, strongest through the rounding, released by the slingshot
Function SLG_Gravity! (slggP As Single)
    SLG_Gravity! = slgGravBase * SLG_Smooth!(0, slgRoundA * 0.6, slggP) * (1 - SLG_Smooth!(slgRoundB, 1, slggP)) + slgGravRound * SLG_Round!(slggP)
End Function

Sub SLG_GaugeReset
    slgGauge = 1 : slgOutT = 0
End Sub

' One frame. Inside: the grace timer resets and the gauge refills. Outside: after slg_grace seconds
' the gauge drains, faster the further out. --nerf: it never drains.
Sub SLG_GaugeStep (slggsIn As Integer, slggsOut As Single, slggsNerf As Integer)
    If slggsIn Then
        slgOutT = 0
        slgGauge = slgGauge + slgRefill * SLG_DT
        If slgGauge > 1 Then slgGauge = 1
        Exit Sub
    End If
    slgOutT = slgOutT + SLG_DT
    If slggsNerf Then Exit Sub
    If slgOutT > slgGrace Then
        slgGauge = slgGauge - (slgDrain + slgDrainUnit * slggsOut) * SLG_DT
        If slgGauge < 0 Then slgGauge = 0
    End If
End Sub

' Too deep into the well is a dive at once; an empty gauge fails toward whichever side the ship
' is on (moon side: dive; outer side: the wormhole); the end of the stage is the slingshot.
Function SLG_Outcome% (slgoP As Single, slgoY As Single, slgoZ As Single, slgoNerf As Integer)
    Dim slgoSide As Single
    SLG_Outcome% = SLG_NONE
    If slgoNerf = 0 Then
        slgoSide = SLG_Side!(slgoY, slgoZ, slgoP)
        If slgoSide > SLG_PocketR!(slgoP) + slgCrash Then SLG_Outcome% = SLG_DIVE : Exit Function
        If slgGauge <= 0 Then
            If slgoSide > 0 Then SLG_Outcome% = SLG_DIVE Else SLG_Outcome% = SLG_WORMHOLE
            Exit Function
        End If
    End If
    If slgoP >= 1 Then SLG_Outcome% = SLG_SUCCESS
End Function

' In the well the ship coasts: a small base burn, and steering thrust costs fuel.
Function SLG_FuelBurn! (slgfSteer As Integer)
    If slgfSteer Then SLG_FuelBurn! = slgFuelBase + slgFuelSteer Else SLG_FuelBurn! = slgFuelBase
End Function
