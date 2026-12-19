' slingshot.bas -- the gravitational slingshot around a moon (#356, prototype): pure logic
'
' The stage is a progress p from 0 to 1 over slg_secs. The Q Zone (the pocket in code: the approach window) is a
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
'   (the launch's FOV kick, star streaks and redshift: SLG_Boost!, below)
'   SLG_GaugeReset / SLG_GaugeStep inside, outDist, nerf     the gauge (slgGauge, slgOutT), one frame
'   o = SLG_Outcome%(p, y, z, nerf)  SLG_NONE / SLG_DIVE / SLG_WORMHOLE / SLG_SUCCESS this frame
'   f = SLG_FuelBurn!(steering)    fuel burnt this frame in the well
'   k = SLG_PilotKeys%(prof, p, loops, y, z, vy, vz)  the --pilot-dev fuel-profile pilot's arrow keys (#539)
'   w = SLG_WorldLen!              the stage's length in world units (the same under --nerf)
'   v = SLG_Speed!(nerf)           world units a frame (--nerf: the same world, fast-forwarded)
'   k = SLG_Bend!(p)               the trajectory's curvature toward the moon, radians per world unit
'   k = SLG_RingShown%(i, d)       -1 when guidance gate i (counted along the world), d units ahead, is drawn:
'                                  every slg_ring_stride-th gate, every other one of those past slg_ring_thin
'   k = SLG_OneUpDue%(loops, wormhole)  -1 when a stage restart puts out a 1UP (#378): a wormhole
'                                  restart on every slg_1up_every-th loop; never a moon-dive restart
'   SLG_PathAt p, d, x, lat, phi   the trajectory d units ahead of progress p, in the frame of the
'                                  ship's heading at p: x ahead, lat toward the moon, phi its turn
'                                  (SLG_PathStep p, s, h, x, lat, phi: one h-unit step of it from s)
'   r = SLG_MoonR!(p)  l = SLG_MoonLimb!(p)   the moon's screen radius, and the gap in pixels from
'                                  the view's vanishing point to its limb (negative: past it)
'   h = SLG_Heat!(p, side)         0..1: atmospheric heating while skimming the limb (side: SLG_Side!)
'   f = SLG_MoonShow!(p)           0..1: the moon emerging from the dark over the early approach
'   SLG_Predict p, n, nerf, accel, y, z, vy, vz, oy, oz   the ship n frames on with no input (ghosts)
'   t = SLG_CrossFrames!(dx, vx)  k = SLG_Hits%(ay, az, sy, sz, r)   debris crossing the ship's plane
' The exit after the slingshot (SLGS_EXIT in the state file), u = SLG_ExitU!(frame) running 0..1:
'   c = SLG_LaunchC!(p, exiting, u)  the launch's one axis: progress p on the stage, then 1 + u in the exit
'   b = SLG_Boost!(c)              the launch: one envelope (no second pulse) that builds from slg_boost_start,
'                                  peaks at slg_boost_height as the ship comes out (c = 1 + slg_boost_peak)
'                                  and recedes by 1 + slg_boost_end (the FOV kick, star streaks and speed)
'   s = SLG_BoostShape!(c)         the same envelope, 0..1 (1 at the peak)
'   k = SLG_Redshift!(c)           0..slg_redshift: the scenery's shift toward red, with the envelope
'   c = SLG_RedshiftClr~&(clr, k)  a colour shifted k of the way toward slg_redshift_r/g/b at its brightness
'   a = SLG_PlaidA!(f)             0..1: the starfield's plaid, f frames after the peak (0 with slg_plaid=0)
'   w = SLG_Whip!(u)               the camera whip: a snap that overshoots once and settles (about -0.1..0.61)
'   k = SLG_ExitOut!(u, e)         1 at u=0 easing to 0 at u=e (roll, lift, HUD, tendrils)
'   k = SLG_MoonOut!(c)            0..1: the moon swung out of frame on the launch axis c (slg_moon_out_*)
'   k = SLG_LeadRocks!(u)          1..0: the rocks left in the approach beat, gone by slg_lead_rock_end
'   SLG_CombatMoonAt gx, gy, gr, x, y, r   the moon in front of the waypoint giant in the combat before
'   SLG_LeadSteer own, last, tgt, w, gain, y, v   the beat's autopilot, one frame on one axis (steered, not slid)
'   SLG_Coast y, v, k              the exit's coast, one frame on one axis
'   a = SLG_ExitCard!(u)           0..1: the SLINGSHOT +1000 card, in after the HUD is out, out by u=1
'   a = SLG_ExitCross!(left)       0..1: the crosshair fading in, left frames of slg_exit_cross_frames to go
' The approach beat (#356): a combat PLAY followed by a slingshot ends in slg_lead_frames of lead-in
' instead of a cut (SLINGSHOT_Lead in the state file); u = SLG_LeadU!(frame) runs 0..1:
'   a = SLG_LeadCard!(u)           0..1: the SLINGSHOT AHEAD card, in by slg_lead_card_in, out from slg_lead_card_out
'   s = SLG_LeadMoon!(u)           0..slg_lead_moon_show: the moon emerging ahead from slg_lead_moon_start
'   w = SLG_LeadPull!(u)           0..1: the autopilot's share steering the ship onto the approach line (slg_lead_pull_start.._end)
'   k = SLG_EnterK!(f)             0..1: the slingshot's gates and HUD fading in f frames after a lead-in
' The waypoint giant behind the moon (slg_giant_*), a 2D body slid off by parallax:
'   s = SLG_GiantSlide!(p, exiting)   0..1: its share of the slide at stage progress p (1 in the exit)
'   SLG_GiantAt p, exiting, x0, y0, r0, w, h, x, y, r   its centre and radius at stage progress p from
'                                   (x0, y0, r0) on a w x h screen: slid along the slide direction, at
'                                   slide 1 a screen diagonal plus its own reach away (off screen from
'                                   any start on it); its radius eased up to r0 x loom by the slide's end
'   e = SLG_GiantReach!            its reach (disc, haze and ring) in its radii
' The stage's sound (slg_snd_* in slingshot.ini; the voice itself is SND_SlgFrame / SND_SlgNext! in snd.bas):
'   w = SLG_SndWind!(p)            0..1: the approach wind, from progress and the limb's closeness, held from
'                                  slg_round_end (k = SLG_SndNear!(p): the closeness alone, 0..1)
'   r = SLG_SndRoar!(heat)         0..1: the hull-deflection roar from the eased heat (side boost included)
'   e = SLG_SndRel!(c)             the release on the launch's axis: 1, a swell with the envelope up to
'                                  1 + slg_snd_swell at the peak, then the cut to slg_snd_tail, eased out
'                                  by 1 + slg_snd_tail_end
'   k = SLG_SndCrack%(c0, c1)      -1 on the frame the launch crosses its peak (the crack)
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
Dim Shared slgCamRoll As Single, slgCamBank As Single, slgCamSwing As Single, slgCamLook As Single, slgFovKick As Single, slgCamLift As Single
Dim Shared slgStarSweep As Single, slgStarStreak As Single
Dim Shared slgMoonR0 As Single, slgMoonR1 As Single, slgMoonR2 As Single, slgMoonR3 As Single
Dim Shared slgLimb0 As Single, slgLimb1 As Single, slgLimb2 As Single, slgLimb3 As Single, slgLimb4 As Single
Dim Shared slgMoonSweep As Single, slgMoonSeed As Long, slgMoonCraters As Long
Dim Shared slgRingCount As Integer, slgRingGap As Single, slgRingNear As Single, slgRingThin As Single
Dim Shared slgRingFade As Single, slgRingDots As Integer, slgBendR As Single, slgBendBase As Single
Dim Shared slgRingStride As Integer, slgRingSat As Single, slgRingBright As Single
Dim Shared slgOneUpEvery As Integer, slgOneUpX As Single
Dim Shared slgLeadFrames As Integer, slgLeadCardIn As Single, slgLeadCardOut As Single, slgLeadMoonStart As Single, slgLeadMoonShow As Single
Dim Shared slgLeadPullStart As Single, slgLeadPullEnd As Single, slgEnterFrames As Integer
Dim Shared slgGiantSeed As Long, slgGiantBands As Single, slgGiantC1 As _Unsigned Long, slgGiantC2 As _Unsigned Long, slgGiantC3 As _Unsigned Long
Dim Shared slgGiantRing As Single, slgGiantRingIn As Single, slgGiantRingOut As Single, slgGiantRingOpen As Single, slgGiantRingTilt As Single
Dim Shared slgGiantX As Single, slgGiantY As Single, slgGiantR As Single, slgGiantAlpha As Single, slgGiantLoom As Single
Dim Shared slgGiantSlideA As Single, slgGiantSlideB As Single, slgGiantCurve As Single, slgGiantDX As Single, slgGiantDY As Single
Dim Shared slgMoonTintR As Single, slgMoonTintG As Single, slgMoonTintB As Single
Dim Shared slgNeulaR0 As Single, slgNeulaR1 As Single, slgNeulaDX As Single, slgNeulaDY As Single, slgLeadRockStart As Single, slgLeadRockEnd As Single
Dim Shared slgWarpTint As Single, slgWarpTwist As Single, slgWarpArms As Integer, slgWarpStreaks As Integer
Dim Shared slgWarnBand As Single, slgWarnTint As Single
Dim Shared slgHeatShimmer As Single, slgHeatLimbFar As Single, slgHeatLimbNear As Single, slgHeatCurve As Single, slgHeatSide As Single
Dim Shared slgHeatEase As Single, slgHeatFace As Single, slgHeatFlicker As Single
Dim Shared slgHeatGlow As Single, slgHeatGlowR As Single, slgHeatGlowOfs As Single, slgHeatBow As Single, slgHeatBowR As Single, slgHeatBowSpan As Single
Dim Shared slgHeatLimbGlow As Single, slgHeatLimbSpan As Single
Dim Shared slgHeatHotR As Single, slgHeatHotG As Single, slgHeatHotB As Single, slgHeatCoreR As Single, slgHeatCoreG As Single, slgHeatCoreB As Single
Dim Shared slgSparkRate As Single, slgSparkLen As Single, slgSparkLife As Single, slgSparkSpeed As Single
Dim Shared slgMoonFadeEnd As Single, slgMoonFadeCurve As Single, slgMoonFadeSize As Single, slgMoonFadeDark As Single, slgMoonReadyFrames As Single
Dim Shared slgTendrils As Integer, slgTendrilReach As Single, slgTendrilReachDrift As Single, slgTendrilAlpha As Single, slgTendrilAlphaDrift As Single
Dim Shared slgTendrilSpread As Single, slgTendrilCurl As Single, slgTendrilSway As Single, slgTendrilDrift As Single
Dim Shared slgRollScenery As Integer, slgRollMoon As Single
Dim Shared slgGhosts As Integer, slgGhostCount As Integer, slgGhostAlpha As Single, slgGhostSize As Single
Dim Shared slgIntercepts As Integer, slgInterceptSecs As Single, slgInterceptHit As Single, slgInterceptRFar As Single, slgInterceptRNear As Single
Dim Shared slgExitFrames As Integer, slgExitWhip As Single, slgExitWhipLook As Single, slgExitWhipEnd As Single
Dim Shared slgExitMoonSwing As Single, slgExitMoonPush As Single, slgExitMoonShrink As Single, slgMoonOutStart As Single, slgMoonOutEnd As Single
Dim Shared slgExitTendrilEnd As Single, slgExitCamEnd As Single, slgExitHudEnd As Single, slgExitCardIn As Single, slgExitCardOut As Single
Dim Shared slgExitCrossFrames As Integer, slgExitGrace As Single
Dim Shared slgSndWind As Single, slgSndWindFloor As Single, slgSndWindCurve As Single, slgSndWindNear As Single, slgSndLimbFar As Single, slgSndLimbNear As Single
Dim Shared slgSndWindLo As Single, slgSndWindHi As Single, slgSndRoar As Single, slgSndRoarCurve As Single, slgSndHiss As Single, slgSndCrackle As Single
Dim Shared slgSndSwell As Single, slgSndTail As Single, slgSndTailEnd As Single, slgSndCrack As Single, slgSndSmoothMs As Single, slgSndThrDuck As Single
Dim Shared slgBoostStart As Single, slgBoostPeak As Single, slgBoostEnd As Single, slgBoostHeight As Single, slgBoostCurve As Single
Dim Shared slgRedshift As Single, slgRedshiftR As Single, slgRedshiftG As Single, slgRedshiftB As Single, slgRedshiftWash As Single
Dim Shared slgPlaid As Integer, slgPlaidSecs As Single, slgPlaidIn As Single, slgPlaidOut As Single, slgPlaidBands As Integer, slgPlaidSett As Single
Dim Shared slgPlaidStretch As Single, slgPlaidAlpha As Single, slgPlaidClr(1 To 4) As _Unsigned Long
Dim Shared slgGauge As Single, slgOutT As Single

Function SLG_Num! (slgnKey As String)
    Dim slgnV As String
    slgnV = CFG_Get$(cfgSlingshot, slgnKey)
    If slgnV = "" And slgLoadErr = "" Then slgLoadErr = "config/slingshot.ini has no " + slgnKey
    SLG_Num! = Val(slgnV)
End Function

Function SLG_Load%
    Dim slglA As Single, slglI As Integer, slglC As Single, slglBad As Integer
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
    slgCamLift = SLG_Num!("slg_cam_lift")
    slgCamLook = SLG_Num!("slg_cam_look")
    slgFovKick = SLG_Num!("slg_cam_fov_kick")
    slgStarSweep = SLG_Num!("slg_star_sweep")
    slgStarStreak = SLG_Num!("slg_star_streak")
    slgMoonR0 = SLG_Num!("slg_moon_r_far")
    slgMoonR1 = SLG_Num!("slg_moon_r_round")
    slgMoonR2 = SLG_Num!("slg_moon_r_peak")
    slgMoonR3 = SLG_Num!("slg_moon_r_exit")
    slgLimb0 = SLG_Num!("slg_limb_far")
    slgLimb1 = SLG_Num!("slg_limb_round")
    slgLimb2 = SLG_Num!("slg_limb_mid")
    slgLimb3 = SLG_Num!("slg_limb_close")
    slgLimb4 = SLG_Num!("slg_limb_exit")
    slgMoonSweep = SLG_Num!("slg_moon_sweep") * _PI / 180
    slgMoonSeed = SLG_Num!("slg_moon_seed")
    slgMoonCraters = SLG_Num!("slg_moon_craters")
    slgRingCount = SLG_Num!("slg_ring_count")
    slgRingGap = SLG_Num!("slg_ring_gap")
    slgRingNear = SLG_Num!("slg_ring_near")
    slgRingThin = SLG_Num!("slg_ring_thin")
    slgRingFade = SLG_Num!("slg_ring_fade")
    slgRingDots = SLG_Num!("slg_ring_dots")
    slgRingStride = SLG_Num!("slg_ring_stride")
    slgRingSat = SLG_Num!("slg_ring_sat")
    slgRingBright = SLG_Num!("slg_ring_bright")
    slgOneUpEvery = SLG_Num!("slg_1up_every")
    slgLeadFrames = SLG_Num!("slg_lead_frames")
    slgLeadCardIn = SLG_Num!("slg_lead_card_in")
    slgLeadCardOut = SLG_Num!("slg_lead_card_out")
    slgLeadMoonStart = SLG_Num!("slg_lead_moon_start")
    slgLeadMoonShow = SLG_Num!("slg_lead_moon_show")
    slgLeadPullStart = SLG_Num!("slg_lead_pull_start")
    slgLeadPullEnd = SLG_Num!("slg_lead_pull_end")
    slgEnterFrames = SLG_Num!("slg_enter_frames")
    slgGiantSeed = SLG_Num!("slg_giant_seed")
    slgGiantBands = SLG_Num!("slg_giant_bands")
    For slglI = 1 To 3
        slglC = SLG_Num!("slg_giant_c" + LTrim$(Str$(slglI)))
        If slglC < 0 Or slglC > 16777215 Or slglC <> Int(slglC) Then
            slglBad = -1
        ElseIf slglI = 1 Then
            slgGiantC1 = _RGB32(slglC \ 65536, (slglC \ 256) And 255, slglC And 255)
        ElseIf slglI = 2 Then
            slgGiantC2 = _RGB32(slglC \ 65536, (slglC \ 256) And 255, slglC And 255)
        Else
            slgGiantC3 = _RGB32(slglC \ 65536, (slglC \ 256) And 255, slglC And 255)
        End If
    Next slglI
    slgGiantRing = SLG_Num!("slg_giant_ring")
    slgGiantRingIn = SLG_Num!("slg_giant_ring_in")
    slgGiantRingOut = SLG_Num!("slg_giant_ring_out")
    slgGiantRingOpen = SLG_Num!("slg_giant_ring_open")
    slgGiantRingTilt = SLG_Num!("slg_giant_ring_tilt")
    slgGiantX = SLG_Num!("slg_giant_x")
    slgGiantY = SLG_Num!("slg_giant_y")
    slgGiantR = SLG_Num!("slg_giant_r")
    slgGiantAlpha = SLG_Num!("slg_giant_alpha")
    slgGiantSlideA = SLG_Num!("slg_giant_slide_start")
    slgGiantSlideB = SLG_Num!("slg_giant_slide_end")
    slgGiantCurve = SLG_Num!("slg_giant_slide_curve")
    slgGiantDX = SLG_Num!("slg_giant_slide_dx")
    slgGiantDY = SLG_Num!("slg_giant_slide_dy")
    slgGiantLoom = SLG_Num!("slg_giant_loom")
    slgMoonTintR = SLG_Num!("slg_moon_tint_r")
    slgMoonTintG = SLG_Num!("slg_moon_tint_g")
    slgMoonTintB = SLG_Num!("slg_moon_tint_b")
    slgNeulaR0 = SLG_Num!("slg_neula_r_start")
    slgNeulaR1 = SLG_Num!("slg_neula_r_end")
    slgNeulaDX = SLG_Num!("slg_neula_dx")
    slgNeulaDY = SLG_Num!("slg_neula_dy")
    slgLeadRockStart = SLG_Num!("slg_lead_rock_start")
    slgLeadRockEnd = SLG_Num!("slg_lead_rock_end")
    If slglBad Then slgLoadErr = "config/slingshot.ini: slg_giant_c1..3 colours &H000000..&HFFFFFF" : Exit Function
    slgOneUpX = SLG_Num!("slg_1up_x")
    slgBendR = SLG_Num!("slg_bend_r")
    slgBendBase = SLG_Num!("slg_bend_base")
    slgWarpTint = SLG_Num!("slg_warp_tint")
    slgWarpTwist = SLG_Num!("slg_warp_twist")
    slgWarpArms = SLG_Num!("slg_warp_arms")
    slgWarpStreaks = SLG_Num!("slg_warp_streaks")
    slgWarnBand = SLG_Num!("slg_warn_band")
    slgWarnTint = SLG_Num!("slg_warn_tint")
    slgHeatShimmer = SLG_Num!("slg_heat_shimmer")
    slgHeatLimbFar = SLG_Num!("slg_heat_limb_far")
    slgHeatLimbNear = SLG_Num!("slg_heat_limb_near")
    slgHeatCurve = SLG_Num!("slg_heat_curve")
    slgHeatSide = SLG_Num!("slg_heat_side")
    slgHeatEase = SLG_Num!("slg_heat_ease")
    slgHeatFace = SLG_Num!("slg_heat_face")
    slgHeatFlicker = SLG_Num!("slg_heat_flicker")
    slgHeatGlow = SLG_Num!("slg_heat_glow")
    slgHeatGlowR = SLG_Num!("slg_heat_glow_r")
    slgHeatGlowOfs = SLG_Num!("slg_heat_glow_ofs")
    slgHeatBow = SLG_Num!("slg_heat_bow")
    slgHeatBowR = SLG_Num!("slg_heat_bow_r")
    slgHeatBowSpan = SLG_Num!("slg_heat_bow_span") * _PI / 180
    slgHeatLimbGlow = SLG_Num!("slg_heat_limb_glow")
    slgHeatLimbSpan = SLG_Num!("slg_heat_limb_span")
    slgHeatHotR = SLG_Num!("slg_heat_hot_r")
    slgHeatHotG = SLG_Num!("slg_heat_hot_g")
    slgHeatHotB = SLG_Num!("slg_heat_hot_b")
    slgHeatCoreR = SLG_Num!("slg_heat_core_r")
    slgHeatCoreG = SLG_Num!("slg_heat_core_g")
    slgHeatCoreB = SLG_Num!("slg_heat_core_b")
    slgSparkRate = SLG_Num!("slg_spark_rate")
    slgSparkLen = SLG_Num!("slg_spark_len")
    slgSparkLife = SLG_Num!("slg_spark_life")
    slgSparkSpeed = SLG_Num!("slg_spark_speed")
    slgMoonFadeEnd = SLG_Num!("slg_moon_fade_end")
    slgMoonFadeCurve = SLG_Num!("slg_moon_fade_curve")
    slgMoonFadeSize = SLG_Num!("slg_moon_fade_size")
    slgMoonFadeDark = SLG_Num!("slg_moon_fade_dark")
    slgMoonReadyFrames = SLG_Num!("slg_moon_ready_frames")
    slgTendrils = SLG_Num!("slg_tendrils")
    slgTendrilReach = SLG_Num!("slg_tendril_reach")
    slgTendrilReachDrift = SLG_Num!("slg_tendril_reach_drift")
    slgTendrilAlpha = SLG_Num!("slg_tendril_alpha")
    slgTendrilAlphaDrift = SLG_Num!("slg_tendril_alpha_drift")
    slgTendrilSpread = SLG_Num!("slg_tendril_spread") * _PI / 180
    slgTendrilCurl = SLG_Num!("slg_tendril_curl")
    slgTendrilSway = SLG_Num!("slg_tendril_sway")
    slgTendrilDrift = SLG_Num!("slg_tendril_drift")
    slgRollScenery = SLG_Num!("slg_roll_scenery_only")
    slgRollMoon = SLG_Num!("slg_roll_moon")
    slgGhosts = SLG_Num!("slg_ghosts")
    slgGhostCount = SLG_Num!("slg_ghost_count")
    slgGhostAlpha = SLG_Num!("slg_ghost_alpha")
    slgGhostSize = SLG_Num!("slg_ghost_size")
    slgIntercepts = SLG_Num!("slg_intercepts")
    slgInterceptSecs = SLG_Num!("slg_intercept_secs")
    slgInterceptHit = SLG_Num!("slg_intercept_hit")
    slgInterceptRFar = SLG_Num!("slg_intercept_r_far")
    slgInterceptRNear = SLG_Num!("slg_intercept_r_near")
    slgExitFrames = SLG_Num!("slg_exit_frames")
    slgExitWhip = SLG_Num!("slg_exit_whip") * _PI / 180
    slgExitWhipLook = SLG_Num!("slg_exit_whip_look")
    slgExitWhipEnd = SLG_Num!("slg_exit_whip_end")
    slgExitMoonSwing = SLG_Num!("slg_exit_moon_swing") * _PI / 180
    slgExitMoonPush = SLG_Num!("slg_exit_moon_push")
    slgExitMoonShrink = SLG_Num!("slg_exit_moon_shrink")
    slgMoonOutStart = SLG_Num!("slg_moon_out_start")
    slgMoonOutEnd = SLG_Num!("slg_moon_out_end")
    slgExitTendrilEnd = SLG_Num!("slg_exit_tendril_end")
    slgExitCamEnd = SLG_Num!("slg_exit_cam_end")
    slgExitHudEnd = SLG_Num!("slg_exit_hud_end")
    slgExitCardIn = SLG_Num!("slg_exit_card_in")
    slgExitCardOut = SLG_Num!("slg_exit_card_out")
    slgExitCrossFrames = SLG_Num!("slg_exit_cross_frames")
    slgExitGrace = SLG_Num!("slg_exit_grace")
    slgSndWind = SLG_Num!("slg_snd_wind")
    slgSndWindFloor = SLG_Num!("slg_snd_wind_floor")
    slgSndWindCurve = SLG_Num!("slg_snd_wind_curve")
    slgSndWindNear = SLG_Num!("slg_snd_wind_near")
    slgSndLimbFar = SLG_Num!("slg_snd_limb_far")
    slgSndLimbNear = SLG_Num!("slg_snd_limb_near")
    slgSndWindLo = SLG_Num!("slg_snd_wind_lo")
    slgSndWindHi = SLG_Num!("slg_snd_wind_hi")
    slgSndRoar = SLG_Num!("slg_snd_roar")
    slgSndRoarCurve = SLG_Num!("slg_snd_roar_curve")
    slgSndHiss = SLG_Num!("slg_snd_hiss")
    slgSndCrackle = SLG_Num!("slg_snd_crackle")
    slgSndSwell = SLG_Num!("slg_snd_swell")
    slgSndTail = SLG_Num!("slg_snd_tail")
    slgSndTailEnd = SLG_Num!("slg_snd_tail_end")
    slgSndCrack = SLG_Num!("slg_snd_crack")
    slgSndSmoothMs = SLG_Num!("slg_snd_smooth_ms")
    slgSndThrDuck = SLG_Num!("slg_snd_thr_duck")
    slgBoostStart = SLG_Num!("slg_boost_start")
    slgBoostPeak = SLG_Num!("slg_boost_peak")
    slgBoostEnd = SLG_Num!("slg_boost_end")
    slgBoostHeight = SLG_Num!("slg_boost_height")
    slgBoostCurve = SLG_Num!("slg_boost_curve")
    slgRedshift = SLG_Num!("slg_redshift")
    slgRedshiftR = SLG_Num!("slg_redshift_r")
    slgRedshiftG = SLG_Num!("slg_redshift_g")
    slgRedshiftB = SLG_Num!("slg_redshift_b")
    slgRedshiftWash = SLG_Num!("slg_redshift_wash")
    slgPlaid = SLG_Num!("slg_plaid")
    slgPlaidSecs = SLG_Num!("slg_plaid_secs")
    slgPlaidIn = SLG_Num!("slg_plaid_in")
    slgPlaidOut = SLG_Num!("slg_plaid_out")
    slgPlaidBands = SLG_Num!("slg_plaid_bands")
    slgPlaidSett = SLG_Num!("slg_plaid_sett")
    slgPlaidStretch = SLG_Num!("slg_plaid_stretch")
    slgPlaidAlpha = SLG_Num!("slg_plaid_alpha")
    For slglI = 1 To 4
        slglC = SLG_Num!("slg_plaid_clr" + LTrim$(Str$(slglI)))
        If slglC < 0 Or slglC > 16777215 Or slglC <> Int(slglC) Then slglBad = -1 Else slgPlaidClr(slglI) = slglC
    Next slglI
    If slgLoadErr <> "" Then Exit Function
    If slgSecs <= 0 Or slgNerfSecs <= 0 Or slgSpeed <= 0 Then slgLoadErr = "config/slingshot.ini needs slg_secs, slg_nerf_secs and slg_speed above 0" : Exit Function
    If slgRoundA <= 0 Or slgRoundB <= slgRoundA Or slgRoundB >= 1 Then slgLoadErr = "config/slingshot.ini needs 0 < slg_round_start < slg_round_end < 1" : Exit Function
    If slgR0 <= 0 Or slgRRound <= 0 Then slgLoadErr = "config/slingshot.ini needs pocket radii above 0" : Exit Function
    If slgGrace < 0 Or slgDrain <= 0 Or slgDrainUnit < 0 Or slgRefill < 0 Then slgLoadErr = "config/slingshot.ini: slg_drain above 0; grace, drain_per_unit and refill not negative" : Exit Function
    If slgCrash <= 0 Then slgLoadErr = "config/slingshot.ini slg_crash_depth must be above 0" : Exit Function
    If slgGravBase < 0 Or slgGravRound < 0 Or slgFuelBase < 0 Or slgFuelSteer < 0 Then slgLoadErr = "config/slingshot.ini: gravity and fuel values can't be negative" : Exit Function
    If slgDebrisSecs <= 0 Or slgDebrisRMax < slgDebrisRMin Then slgLoadErr = "config/slingshot.ini: slg_debris_secs above 0, slg_debris_r_max >= slg_debris_r_min" : Exit Function
    If slgWarpFrames < 2 Or slgDiveFrames < 1 Then slgLoadErr = "config/slingshot.ini: slg_warp_frames at least 2, slg_dive_frames at least 1" : Exit Function
    If slgRingCount < 1 Or slgRingCount > 64 Or slgRingGap <= 0 Or slgRingNear < 0 Or slgRingFade <= 0 Or slgRingDots < 0 Then slgLoadErr = "config/slingshot.ini: slg_ring_count 1..64, slg_ring_gap and slg_ring_fade above 0, slg_ring_near and slg_ring_dots not negative" : Exit Function
    If slgBendR <= 0 Or slgBendBase < 0 Then slgLoadErr = "config/slingshot.ini: slg_bend_r above 0, slg_bend_base not negative" : Exit Function
    If slgRingStride < 1 Or slgRingStride > slgRingCount Or slgRingSat < 0 Or slgRingSat > 1 Or slgRingBright <= 0 Or slgRingBright > 1 Then slgLoadErr = "config/slingshot.ini: slg_ring_stride 1..slg_ring_count, slg_ring_sat 0..1, slg_ring_bright above 0 up to 1" : Exit Function
    If slgOneUpEvery < 1 Or slgOneUpX <= 0 Then slgLoadErr = "config/slingshot.ini: slg_1up_every at least 1, slg_1up_x above 0" : Exit Function
    If slgLeadFrames < 2 Or slgEnterFrames < 1 Then slgLoadErr = "config/slingshot.ini: slg_lead_frames at least 2, slg_enter_frames at least 1" : Exit Function
    If slgLeadCardIn <= 0 Or slgLeadCardOut <= slgLeadCardIn Or slgLeadCardOut >= 1 Then slgLoadErr = "config/slingshot.ini: 0 < slg_lead_card_in < slg_lead_card_out < 1" : Exit Function
    If slgLeadMoonStart < 0 Or slgLeadMoonStart >= 1 Or SLG_Frac%(slgLeadMoonShow) = 0 Then slgLoadErr = "config/slingshot.ini: slg_lead_moon_start 0 up to below 1, slg_lead_moon_show above 0 up to 1" : Exit Function
    If slgLeadPullStart < 0 Or slgLeadPullEnd <= slgLeadPullStart Or slgLeadPullEnd > 1 Then slgLoadErr = "config/slingshot.ini: 0 <= slg_lead_pull_start < slg_lead_pull_end <= 1" : Exit Function
    If slgGiantBands <= 0 Or slgGiantRing < 0 Or slgGiantRing > 1 Or slgGiantRingIn < 1 Or slgGiantRingOut <= slgGiantRingIn Or SLG_Frac%(slgGiantRingOpen) = 0 Then slgLoadErr = "config/slingshot.ini: slg_giant_bands above 0, slg_giant_ring 0..1, 1 <= slg_giant_ring_in < slg_giant_ring_out, slg_giant_ring_open above 0 up to 1" : Exit Function
    If slgGiantX < 0 Or slgGiantX > 1 Or slgGiantY < 0 Or slgGiantY > 1 Or slgGiantR < 1 Or slgGiantAlpha < 0 Or slgGiantAlpha > 1 Or slgGiantLoom < 1 Then slgLoadErr = "config/slingshot.ini: slg_giant_x and _y 0..1, slg_giant_r at least 1, slg_giant_alpha 0..1, slg_giant_loom at least 1" : Exit Function
    If slgGiantSlideA < 0 Or slgGiantSlideB <= slgGiantSlideA Or slgGiantSlideB > 1 Or slgGiantCurve <= 0 Or (slgGiantDX = 0 And slgGiantDY = 0) Then slgLoadErr = "config/slingshot.ini: 0 <= slg_giant_slide_start < slg_giant_slide_end <= 1, slg_giant_slide_curve above 0, slg_giant_slide_dx and _dy not both 0" : Exit Function
    If slgMoonTintR < 0 Or slgMoonTintR > 1 Or slgMoonTintG < 0 Or slgMoonTintG > 1 Or slgMoonTintB < 0 Or slgMoonTintB > 1 Then slgLoadErr = "config/slingshot.ini: slg_moon_tint_r, _g and _b 0..1" : Exit Function
    If slgNeulaR0 <= 0 Or slgNeulaR1 < slgNeulaR0 Or slgNeulaR1 > 1 Then slgLoadErr = "config/slingshot.ini: 0 < slg_neula_r_start <= slg_neula_r_end <= 1" : Exit Function
    If slgLeadRockStart < 0 Or slgLeadRockEnd <= slgLeadRockStart Or slgLeadRockEnd >= 1 Then slgLoadErr = "config/slingshot.ini: 0 <= slg_lead_rock_start < slg_lead_rock_end < 1 (no rock left at the hand-over)" : Exit Function
    If slgMoonR0 <= 0 Or slgMoonR1 <= 0 Or slgMoonR2 <= 0 Or slgMoonR3 <= 0 Or slgMoonCraters < 0 Then slgLoadErr = "config/slingshot.ini: moon radii above 0, slg_moon_craters not negative" : Exit Function
    If slgWarpArms < 1 Or slgWarpStreaks < 0 Or slgWarpTint < 0 Or slgWarnBand <= 0 Or slgWarnTint < 0 Then slgLoadErr = "config/slingshot.ini: slg_warp_arms at least 1, slg_warn_band above 0, tints and streaks not negative" : Exit Function
    If slgHeatShimmer < 0 Or slgHeatShimmer > 1 Or slgHeatLimbFar <= slgHeatLimbNear Or slgHeatCurve <= 0 Or slgHeatSide < 0 Then slgLoadErr = "config/slingshot.ini: slg_heat_shimmer 0..1, slg_heat_limb_far above slg_heat_limb_near, slg_heat_curve above 0, slg_heat_side not negative" : Exit Function
    If slgHeatEase <= 0 Or slgHeatEase > 1 Or slgHeatFace < 0 Or slgHeatFace > 1 Or slgHeatFlicker < 0 Or slgHeatFlicker > 1 Then slgLoadErr = "config/slingshot.ini: slg_heat_ease above 0 up to 1, slg_heat_face and slg_heat_flicker 0..1" : Exit Function
    If SLG_Byte%(slgHeatGlow) = 0 Or SLG_Byte%(slgHeatBow) = 0 Or SLG_Byte%(slgHeatLimbGlow) = 0 Or SLG_Byte%(slgHeatHotR) = 0 Or SLG_Byte%(slgHeatHotG) = 0 Or SLG_Byte%(slgHeatHotB) = 0 Or SLG_Byte%(slgHeatCoreR) = 0 Or SLG_Byte%(slgHeatCoreG) = 0 Or SLG_Byte%(slgHeatCoreB) = 0 Then slgLoadErr = "config/slingshot.ini: heat alphas and colours 0..255" : Exit Function
    If slgHeatGlowR <= 0 Or slgHeatGlowOfs < 0 Or slgHeatBowR <= 0 Or slgHeatBowSpan <= 0 Or slgHeatBowSpan > _PI Or slgHeatLimbSpan <= 0 Then slgLoadErr = "config/slingshot.ini: slg_heat_glow_r, slg_heat_bow_r and slg_heat_limb_span above 0, slg_heat_glow_ofs not negative, slg_heat_bow_span 0..180" : Exit Function
    If slgSparkRate < 0 Or slgSparkLen <= 0 Or slgSparkLife < 1 Or slgSparkSpeed <= 0 Then slgLoadErr = "config/slingshot.ini: slg_spark_rate not negative, slg_spark_len and slg_spark_speed above 0, slg_spark_life at least 1" : Exit Function
    If slgMoonFadeEnd <= 0 Or slgMoonFadeEnd >= slgRoundA Or slgMoonFadeCurve <= 0 Or slgMoonFadeSize <= 0 Or slgMoonFadeSize > 1 Or slgMoonFadeDark < 0 Or slgMoonFadeDark > 1 Or slgMoonReadyFrames < 1 Then slgLoadErr = "config/slingshot.ini: 0 < slg_moon_fade_end < slg_round_start, slg_moon_fade_curve above 0, slg_moon_fade_size above 0 up to 1, slg_moon_fade_dark 0..1, slg_moon_ready_frames at least 1" : Exit Function
    If slgTendrils < 0 Or slgTendrils > 32 Or slgTendrilReach <= 0 Or slgTendrilReachDrift < slgTendrilReach Or SLG_Byte%(slgTendrilAlpha) = 0 Or SLG_Byte%(slgTendrilAlphaDrift) = 0 Or slgTendrilSpread < 0 Or slgTendrilSpread > _PI(2) Or slgTendrilSway < 0 Or slgTendrilDrift < 0 Then slgLoadErr = "config/slingshot.ini: slg_tendrils 0..32, slg_tendril_reach above 0 and up to slg_tendril_reach_drift, tendril alphas 0..255, slg_tendril_spread 0..360, sway and drift not negative" : Exit Function
    If SLG_Switch%(slgRollScenery) = 0 Or SLG_Switch%(slgGhosts) = 0 Or SLG_Switch%(slgIntercepts) = 0 Then slgLoadErr = "config/slingshot.ini: slg_roll_scenery_only, slg_ghosts and slg_intercepts are 0 (off) or 1 (on)" : Exit Function
    If slgRollMoon < 0 Or slgRollMoon > 1 Or slgGhostCount < 1 Or slgGhostCount > 8 Or SLG_Byte%(slgGhostAlpha) = 0 Or slgGhostSize <= 0 Then slgLoadErr = "config/slingshot.ini: slg_roll_moon 0..1, slg_ghost_count 1..8, slg_ghost_alpha 0..255, slg_ghost_size above 0" : Exit Function
    If slgInterceptSecs <= 0 Or slgInterceptHit <= 0 Or slgInterceptRNear <= 0 Or slgInterceptRFar < slgInterceptRNear Then slgLoadErr = "config/slingshot.ini: slg_intercept_secs, slg_intercept_hit and slg_intercept_r_near above 0, slg_intercept_r_far at least slg_intercept_r_near" : Exit Function
    If slgExitFrames < 2 Or slgExitCrossFrames < 1 Or slgExitGrace < 0 Then slgLoadErr = "config/slingshot.ini: slg_exit_frames at least 2, slg_exit_cross_frames at least 1, slg_exit_grace not negative" : Exit Function
    If SLG_Frac%(slgExitWhipEnd) = 0 Or SLG_Frac%(slgExitTendrilEnd) = 0 Or SLG_Frac%(slgExitCamEnd) = 0 Or SLG_Frac%(slgExitHudEnd) = 0 Then slgLoadErr = "config/slingshot.ini: slg_exit_whip_end, _tendril_end, _cam_end and _hud_end above 0 up to 1" : Exit Function
    If slgExitMoonShrink < 0 Or slgExitMoonShrink >= 1 Or slgExitMoonPush < 0 Or slgExitWhipLook < 0 Then slgLoadErr = "config/slingshot.ini: slg_exit_moon_shrink 0 up to below 1, slg_exit_moon_push and slg_exit_whip_look not negative" : Exit Function
    If slgExitCardIn <= slgExitHudEnd Or slgExitCardOut <= slgExitCardIn Or slgExitCardOut >= 1 Then slgLoadErr = "config/slingshot.ini: slg_exit_hud_end < slg_exit_card_in < slg_exit_card_out < 1" : Exit Function
    If slgSndWind < 0 Or slgSndRoar < 0 Or slgSndCrack < 0 Or slgSndSwell < 0 Or slgSndCrackle < 0 Or slgSndHiss < 0 Then slgLoadErr = "config/slingshot.ini: slg_snd_wind, _roar, _crack, _swell, _crackle and _hiss not negative" : Exit Function
    If slgSndWindFloor < 0 Or slgSndWindFloor > 1 Or slgSndWindNear < 0 Or slgSndWindNear > 1 Or slgSndTail < 0 Or slgSndTail > 1 Or slgSndThrDuck < 0 Or slgSndThrDuck > 1 Then slgLoadErr = "config/slingshot.ini: slg_snd_wind_floor, _wind_near, _tail and _thr_duck 0..1" : Exit Function
    If slgMoonR2 <= slgMoonR0 Or slgSndWindCurve <= 0 Or slgSndRoarCurve <= 0 Or slgSndLimbFar <= slgSndLimbNear Or slgSndWindLo < 20 Or slgSndWindHi <= slgSndWindLo Or slgSndSmoothMs < 1 Then slgLoadErr = "config/slingshot.ini: slg_moon_r_peak above slg_moon_r_far, slg_snd_wind_curve and _roar_curve above 0, slg_snd_limb_far above _limb_near, 20 <= slg_snd_wind_lo < _wind_hi, slg_snd_smooth_ms at least 1" : Exit Function
    If SLG_Frac%(slgSndTailEnd) = 0 Or slgSndTailEnd <= slgBoostPeak Then slgLoadErr = "config/slingshot.ini: slg_snd_tail_end above slg_boost_peak, up to 1" : Exit Function
    If slgRollScenery Then slgRollScenery = -1
    If slgGhosts Then slgGhosts = -1
    If slgIntercepts Then slgIntercepts = -1
    If slgBoostStart <= 0 Or slgBoostStart >= 1 Or slgBoostPeak < 0 Or slgBoostEnd <= slgBoostPeak Or slgBoostEnd > 1 Or slgBoostHeight < 0 Or slgBoostHeight > 2 Or slgBoostCurve <= 0 Then slgLoadErr = "config/slingshot.ini: 0 < slg_boost_start < 1, 0 <= slg_boost_peak < slg_boost_end <= 1, slg_boost_height 0..2, slg_boost_curve above 0" : Exit Function
    If slgRedshift < 0 Or slgRedshift > 1 Or SLG_Byte%(slgRedshiftR) = 0 Or SLG_Byte%(slgRedshiftG) = 0 Or SLG_Byte%(slgRedshiftB) = 0 Or SLG_Byte%(slgRedshiftWash) = 0 Then slgLoadErr = "config/slingshot.ini: slg_redshift 0..1, slg_redshift_r/g/b and slg_redshift_wash 0..255" : Exit Function
    If SLG_Switch%(slgPlaid) = 0 Or slgPlaidSecs <= 0 Or slgPlaidSecs > 2 Or slgPlaidIn < 1 Or slgPlaidOut < 1 Or slgPlaidIn + slgPlaidOut > slgPlaidSecs * 60 Then slgLoadErr = "config/slingshot.ini: slg_plaid 0 (off) or 1 (on), slg_plaid_secs above 0 up to 2, slg_plaid_in and _out at least 1 frame and together within slg_plaid_secs" : Exit Function
    If slgPlaidBands < 2 Or slgPlaidBands > 16 Or slgPlaidSett < 8 Or slgPlaidStretch < 0 Or SLG_Byte%(slgPlaidAlpha) = 0 Or slglBad Then slgLoadErr = "config/slingshot.ini: slg_plaid_bands 2..16, slg_plaid_sett at least 8, slg_plaid_stretch not negative, slg_plaid_alpha 0..255, slg_plaid_clr1..4 colours &H000000..&HFFFFFF" : Exit Function
    If slgMoonOutStart <= 0 Or slgMoonOutEnd <= slgMoonOutStart Or slgMoonOutEnd > 1 + slgBoostPeak Then slgLoadErr = "config/slingshot.ini: 0 < slg_moon_out_start < slg_moon_out_end <= 1 + slg_boost_peak (the moon gone by the launch's peak)" : Exit Function
    If slgPlaid Then slgPlaid = -1
    SLG_Load% = -1
End Function

' -1 for a value 0..255 (an alpha or a colour channel)
Function SLG_Byte% (slgyV As Single)
    SLG_Byte% = (slgyV >= 0 And slgyV <= 255)
End Function

' -1 for a share of the exit: above 0, up to 1
Function SLG_Frac% (slgcV As Single)
    SLG_Frac% = (slgcV > 0 And slgcV <= 1)
End Function

' -1 for an on/off switch: 0 or 1
Function SLG_Switch% (slgwV As Single)
    SLG_Switch% = (slgwV = 0 Or slgwV = 1)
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

' The fuel-profile pilot (--pilot-dev, #539): the arrow keys a scripted pilot holds this frame in the
' well, as bits (1 up, 2 down, 4 left, 8 right), from the profile, the stage progress p, the wormhole
' loops so far, and the ship's place (y, z) and velocity (vy, vz). It aims at the Q Zone's centre
' slgpkLead frames on, where gravity and its own drift will have taken it, and steers an axis only
' once that is more than a band (a share of the zone's radius) off. clean: a wide band, a long lead;
' average: a narrower band, a shorter lead; sloppy: a tight band and no lead, so it overshoots
' and corrects, and before its first loop it aims outside the zone away from the moon, so the
' wormhole takes it once. An unknown profile holds nothing.
Function SLG_PilotKeys% (slgpkProf As String, slgpkP As Single, slgpkLoops As Integer, slgpkY As Single, slgpkZ As Single, slgpkVY As Single, slgpkVZ As Single)
    Dim slgpkBand As Single, slgpkLead As Single, slgpkQ As Single, slgpkG As Single
    Dim slgpkTY As Single, slgpkTZ As Single, slgpkEY As Single, slgpkEZ As Single, slgpkK As Integer
    SLG_PilotKeys% = 0
    Select Case slgpkProf
        Case "clean" : slgpkBand = 0.45 : slgpkLead = 24
        Case "average" : slgpkBand = 0.2 : slgpkLead = 10
        Case "sloppy" : slgpkBand = 0.05 : slgpkLead = 0
        Case Else : Exit Function
    End Select
    slgpkQ = slgpkP + slgpkLead / (slgSecs * 60)
    If slgpkQ > 1 Then slgpkQ = 1
    slgpkTY = SLG_PocketY!(slgpkQ) : slgpkTZ = SLG_PocketZ!(slgpkQ)
    If slgpkProf = "sloppy" And slgpkLoops = 0 Then
        slgpkTY = slgpkTY - slgMoonY * (SLG_PocketR!(slgpkQ) + 4)
        slgpkTZ = slgpkTZ - slgMoonZ * (SLG_PocketR!(slgpkQ) + 4)
    End If
    slgpkG = SLG_Gravity!(slgpkP) * slgpkLead
    slgpkEY = slgpkTY - (slgpkY + slgpkVY * slgpkLead + slgpkG * slgMoonY)
    slgpkEZ = slgpkTZ - (slgpkZ + slgpkVZ * slgpkLead + slgpkG * slgMoonZ)
    slgpkBand = slgpkBand * SLG_PocketR!(slgpkP)
    If slgpkEY > slgpkBand Then slgpkK = 1
    If slgpkEY < -slgpkBand Then slgpkK = 2
    If slgpkEZ > slgpkBand Then slgpkK = slgpkK Or 8
    If slgpkEZ < -slgpkBand Then slgpkK = slgpkK Or 4
    SLG_PilotKeys% = slgpkK
End Function

' In the well the ship coasts: a small base burn, and steering thrust costs fuel.
Function SLG_FuelBurn! (slgfSteer As Integer)
    If slgfSteer Then SLG_FuelBurn! = slgFuelBase + slgFuelSteer Else SLG_FuelBurn! = slgFuelBase
End Function

' The world under --nerf is the same length, flown faster: what is on screen at a given progress
' (gates, the bend, debris) is the same in both.
Function SLG_WorldLen!
    SLG_WorldLen! = slgSpeed * slgSecs * 60
End Function

Function SLG_Speed! (slgvNerf As Integer)
    SLG_Speed! = SLG_WorldLen! / (SLG_Secs!(slgvNerf) * 60)
End Function

' The 1UP easter egg (#378): a restart puts one out on the approach line when the wormhole threw the
' ship back and that made a multiple of slg_1up_every loops (5, 10, 15, ...). A moon dive's restart
' (wormhole 0) never does.
Function SLG_OneUpDue% (slgoLoops As Integer, slgoWorm As Integer)
    SLG_OneUpDue% = 0
    If slgoWorm = 0 Or slgoLoops < 1 Then Exit Function
    If slgoLoops Mod slgOneUpEvery = 0 Then SLG_OneUpDue% = -1
End Function

' Which guidance gates are drawn: gate i (world-anchored, so a gate never pops as the view scrolls)
' shows when it is every slg_ring_stride-th one, and past slg_ring_thin only every other of those.
Function SLG_RingShown% (slgiI As Long, slgiD As Single)
    Dim slgiM As Long
    SLG_RingShown% = 0
    slgiM = slgiI Mod slgRingStride
    If slgiM < 0 Then slgiM = slgiM + slgRingStride
    If slgiM <> 0 Then Exit Function
    If slgiD > slgRingThin And ((slgiI - slgiM) \ slgRingStride) Mod 2 <> 0 Then Exit Function
    SLG_RingShown% = -1
End Function

' The moon's pull bends the trajectory toward it: a little over the approach, hardest through the
' rounding (radius slg_bend_r), straight again after the slingshot.
Function SLG_Bend! (slgbP As Single)
    If slgbP <= 0 Or slgbP >= 1 Then SLG_Bend! = 0 : Exit Function
    SLG_Bend! = (slgBendBase * SLG_Smooth!(0, slgRoundA, slgbP) * (1 - SLG_Smooth!(slgRoundB, 1, slgbP)) + SLG_Round!(slgbP)) / slgBendR
End Function

' One step of h world units along the trajectory from s units ahead of progress p (midpoint rule).
Sub SLG_PathStep (slgaP As Single, slgaS As Single, slgaH As Single, slgaX As Single, slgaLat As Single, slgaPhi As Single)
    Dim slgaK As Single, slgaM As Single
    slgaK = SLG_Bend!(slgaP + (slgaS + slgaH * 0.5) / SLG_WorldLen!)
    slgaM = slgaPhi + slgaK * slgaH * 0.5
    slgaX = slgaX + Cos(slgaM) * slgaH
    slgaLat = slgaLat + Sin(slgaM) * slgaH
    slgaPhi = slgaPhi + slgaK * slgaH
End Sub

' Walks the curving trajectory from progress p for d world units in 2-unit steps.
Sub SLG_PathAt (slgaP As Single, slgaD As Single, slgaX As Single, slgaLat As Single, slgaPhi As Single)
    Dim slgaS As Single, slgaH As Single
    slgaX = 0 : slgaLat = 0 : slgaPhi = 0 : slgaS = 0
    Do While slgaS < slgaD
        slgaH = slgaD - slgaS
        If slgaH > 2 Then slgaH = 2
        SLG_PathStep slgaP, slgaS, slgaH, slgaX, slgaLat, slgaPhi
        slgaS = slgaS + slgaH
    Loop
End Sub

' Five knots at 0, the start of the rounding, its middle, its end and 1: eased in up to the
' first, smoothstep between the others.
Function SLG_Knots! (slgkP As Single, slgkV0 As Single, slgkV1 As Single, slgkV2 As Single, slgkV3 As Single, slgkV4 As Single)
    Dim slgkM As Single
    slgkM = (slgRoundA + slgRoundB) / 2
    If slgkP < slgRoundA Then
        SLG_Knots! = slgkV0 + (slgkV1 - slgkV0) * (slgkP / slgRoundA) ^ 2
    ElseIf slgkP < slgkM Then
        SLG_Knots! = slgkV1 + (slgkV2 - slgkV1) * SLG_Smooth!(slgRoundA, slgkM, slgkP)
    ElseIf slgkP < slgRoundB Then
        SLG_Knots! = slgkV2 + (slgkV3 - slgkV2) * SLG_Smooth!(slgkM, slgRoundB, slgkP)
    Else
        SLG_Knots! = slgkV3 + (slgkV4 - slgkV3) * SLG_Smooth!(slgRoundB, 1, slgkP)
    End If
End Function

' The moon grows on the approach and is a horizon through the rounding (peak radius held to its
' end), then shrinks as it falls behind.
Function SLG_MoonR! (slgmP As Single)
    SLG_MoonR! = SLG_Knots!(slgmP, slgMoonR0, slgMoonR1, slgMoonR2, slgMoonR2, slgMoonR3)
End Function

Function SLG_MoonLimb! (slglP As Single)
    SLG_MoonLimb! = SLG_Knots!(slglP, slgLimb0, slgLimb1, slgLimb2, slgLimb3, slgLimb4)
End Function

' Atmospheric heating, 0..1: how deep the ship is in the moon's thin exosphere. Nothing outside
' the rounding, and nothing from its end (the SLINGSHOT! release). Inside it, a faint shimmer
' (slg_heat_shimmer) building with the rounding's progress times the limb's closeness (the gap
' from slg_heat_limb_far down to slg_heat_limb_near pixels), to 1 at the closest pass; plus
' slg_heat_side at the pocket's moon-side edge and beyond (side: SLG_Side!, + = moon side).
Function SLG_Heat! (slgtP As Single, slgtSide As Single)
    Dim slgtU As Single, slgtK As Single, slgtH As Single, slgtS As Single
    SLG_Heat! = 0
    If slgtP <= slgRoundA Or slgtP >= slgRoundB Then Exit Function
    slgtU = (slgtP - slgRoundA) / (slgRoundB - slgRoundA)
    slgtK = (slgHeatLimbFar - SLG_MoonLimb!(slgtP)) / (slgHeatLimbFar - slgHeatLimbNear)
    If slgtK < 0 Then slgtK = 0
    If slgtK > 1 Then slgtK = 1
    slgtH = slgHeatShimmer + (1 - slgHeatShimmer) * (slgtU * slgtK) ^ slgHeatCurve
    slgtS = slgtSide / SLG_PocketR!(slgtP)
    If slgtS < 0 Then slgtS = 0
    If slgtS > 1 Then slgtS = 1
    slgtH = slgtH + slgHeatSide * slgtS
    If slgtH > 1 Then slgtH = 1
    SLG_Heat! = slgtH
End Function

' How far the moon has emerged from the dark on the approach, 0..1: eased in from progress 0 to
' slg_moon_fade_end (smoothstep ^ slg_moon_fade_curve), then fully shown.
Function SLG_MoonShow! (slgfP As Single)
    SLG_MoonShow! = SLG_Smooth!(0, slgMoonFadeEnd, slgfP) ^ slgMoonFadeCurve
End Function

' Where the ship will be frames frames from now with no further input, from (y, z) moving at
' (vy, vz) a frame at progress p: each frame the velocity eases toward 0 by accel (the ship's
' PLAYER_ACCEL), the ship moves by it, then the moon's pull at that frame's progress drifts it, the
' order the game plays a frame in. Returns (outY, outZ).
Sub SLG_Predict (slgqP As Single, slgqFrames As Long, slgqNerf As Integer, slgqAccel As Single, slgqY As Single, slgqZ As Single, slgqVY As Single, slgqVZ As Single, slgqOutY As Single, slgqOutZ As Single)
    Dim slgqK As Long, slgqTotal As Single, slgqVY2 As Single, slgqVZ2 As Single, slgqG As Single, slgqPk As Single
    slgqTotal = SLG_Secs!(slgqNerf) * 60
    slgqOutY = slgqY : slgqOutZ = slgqZ : slgqVY2 = slgqVY : slgqVZ2 = slgqVZ
    For slgqK = 1 To slgqFrames
        slgqVY2 = slgqVY2 * (1 - slgqAccel) : slgqVZ2 = slgqVZ2 * (1 - slgqAccel)
        slgqOutY = slgqOutY + slgqVY2 : slgqOutZ = slgqOutZ + slgqVZ2
        slgqPk = slgqP + slgqK / slgqTotal
        If slgqPk > 1 Then slgqPk = 1
        slgqG = SLG_Gravity!(slgqPk)
        slgqOutY = slgqOutY + slgqG * slgMoonY : slgqOutZ = slgqOutZ + slgqG * slgMoonZ
    Next slgqK
End Sub

' Frames until something dx world units ahead, closing at vx a frame (negative: toward the ship),
' crosses the ship's plane; -1 if it never will.
Function SLG_CrossFrames! (slgxDX As Single, slgxVX As Single)
    If slgxDX < 0 Or slgxVX >= 0 Then SLG_CrossFrames! = -1 : Exit Function
    SLG_CrossFrames! = slgxDX / -slgxVX
End Function

' -1 when a crossing at (ay, az) passes within r of the ship at (sy, sz).
Function SLG_Hits% (slghAY As Single, slghAZ As Single, slghSY As Single, slghSZ As Single, slghR As Single)
    SLG_Hits% = ((slghAY - slghSY) ^ 2 + (slghAZ - slghSZ) ^ 2 <= slghR * slghR)
End Function

' The exit's progress, 0..1, at frame f of it (slg_exit_frames).
Function SLG_ExitU! (slgeF As Long)
    Dim slgeU As Single
    slgeU = slgeF / slgExitFrames
    If slgeU < 0 Then slgeU = 0
    If slgeU > 1 Then slgeU = 1
    SLG_ExitU! = slgeU
End Function

' 1 at the exit's start, easing to 0 by u = e (and after).
Function SLG_ExitOut! (slgeoU As Single, slgeoE As Single)
    SLG_ExitOut! = 1 - SLG_Smooth!(0, slgeoE, slgeoU)
End Function

' The launch's one axis, so the stage and the exit share a single envelope: progress p on the stage,
' 1 + u once exiting (continuous: the stage ends at p = 1, the exit starts at u = 0).
Function SLG_LaunchC! (slglcP As Single, slglcExit As Integer, slglcU As Single)
    If slglcExit Then SLG_LaunchC! = 1 + slglcU Else SLG_LaunchC! = slglcP
End Function

' The launch envelope, 0..1: nothing before slg_boost_start, a build (smoothstep ^ slg_boost_curve:
' higher, a later surge) to 1 at the peak, c = 1 + slg_boost_peak (the ship coming out of the
' slingshot), then a smooth recede to 0 by c = 1 + slg_boost_end. One rise and one fall, nothing else.
Function SLG_BoostShape! (slgbsC As Single)
    Dim slgbsK As Single
    slgbsK = 1 + slgBoostPeak
    If slgbsC <= slgBoostStart Or slgbsC >= 1 + slgBoostEnd Then SLG_BoostShape! = 0 : Exit Function
    If slgbsC <= slgbsK Then
        SLG_BoostShape! = SLG_Smooth!(slgBoostStart, slgbsK, slgbsC) ^ slgBoostCurve
    Else
        SLG_BoostShape! = 1 - SLG_Smooth!(slgbsK, 1 + slgBoostEnd, slgbsC)
    End If
End Function

' The launch's FOV kick, star streaks and star speed: slg_boost_height of slg_cam_fov_kick and slg_star_streak at the peak.
Function SLG_Boost! (slgboC As Single)
    SLG_Boost! = slgBoostHeight * SLG_BoostShape!(slgboC)
End Function

' The scenery's redshift, 0..slg_redshift: building with the launch, strongest at its peak, relaxing with it.
Function SLG_Redshift! (slgrsC As Single)
    SLG_Redshift! = slgRedshift * SLG_BoostShape!(slgrsC)
End Function

' A colour shifted k (0..1) of the way toward the redshift colour (slg_redshift_r/g/b) at the colour's
' own brightness (its brightest channel): a white star turns that colour, a blue one too, dimmer.
Function SLG_RedshiftClr~& (slgrcC As _Unsigned Long, slgrcK As Single)
    Dim slgrcR As Single, slgrcG As Single, slgrcB As Single, slgrcL As Single
    If slgrcK <= 0 Then SLG_RedshiftClr~& = slgrcC : Exit Function
    slgrcR = _Red32(slgrcC) : slgrcG = _Green32(slgrcC) : slgrcB = _Blue32(slgrcC)
    slgrcL = slgrcR
    If slgrcG > slgrcL Then slgrcL = slgrcG
    If slgrcB > slgrcL Then slgrcL = slgrcB
    slgrcL = slgrcL / 255
    slgrcR = slgrcR + (slgRedshiftR * slgrcL - slgrcR) * slgrcK
    slgrcG = slgrcG + (slgRedshiftG * slgrcL - slgrcG) * slgrcK
    slgrcB = slgrcB + (slgRedshiftB * slgrcL - slgrcB) * slgrcK
    SLG_RedshiftClr~& = _RGBA32(Int(slgrcR + 0.5), Int(slgrcG + 0.5), Int(slgrcB + 0.5), _Alpha32(slgrcC))
End Function

' The starfield's plaid at the launch's peak, 0..1, f frames after the peak: off with slg_plaid=0; else
' in over slg_plaid_in frames, held, and dissolved over the last slg_plaid_out of slg_plaid_secs.
Function SLG_PlaidA! (slgpaF As Single)
    Dim slgpaN As Single
    slgpaN = slgPlaidSecs * 60
    If slgPlaid = 0 Or slgpaF <= 0 Or slgpaF >= slgpaN Then SLG_PlaidA! = 0 : Exit Function
    SLG_PlaidA! = SLG_Smooth!(0, slgPlaidIn, slgpaF) * (1 - SLG_Smooth!(slgpaN - slgPlaidOut, slgpaN, slgpaF))
End Function

' The camera whip: sin(2 pi w) (1 - w)^2 over w = u / slg_exit_whip_end, a snap out to about 0.61
' at w ~ 0.18 that swings back past 0 (about -0.1) and settles at 0 by the whip's end.
Function SLG_Whip! (slgwhU As Single)
    Dim slgwhW As Single
    slgwhW = slgwhU / slgExitWhipEnd
    If slgwhW <= 0 Or slgwhW >= 1 Then SLG_Whip! = 0 : Exit Function
    SLG_Whip! = Sin(2 * _PI * slgwhW) * (1 - slgwhW) ^ 2
End Function

' How far the moon has swung out of frame (0..1) on the launch axis c (SLG_LaunchC!): from
' slg_moon_out_start, all the way by slg_moon_out_end, so it is gone by the launch's peak.
Function SLG_MoonOut! (slgmoC As Single)
    SLG_MoonOut! = SLG_Smooth!(slgMoonOutStart, slgMoonOutEnd, slgmoC)
End Function

' The rocks still out in the approach beat, as a share of their size at lead-in u: shrinking away
' from slg_lead_rock_start, none left from slg_lead_rock_end (before the hand-over).
Function SLG_LeadRocks! (slglrU As Single)
    SLG_LeadRocks! = 1 - SLG_Smooth!(slgLeadRockStart, slgLeadRockEnd, slglrU)
End Function

' The moon in front of the waypoint giant in the combat before the slingshot: placed off the
' giant's centre (gx, gy) by slg_neula_dx/_dy of its radius gr, its own radius a share of the
' giant's growing from slg_neula_r_start to _end as the giant grows (gr 3..40), so the nearer
' moon grows faster.
Sub SLG_CombatMoonAt (slgcmGX As Single, slgcmGY As Single, slgcmGR As Single, slgcmX As Single, slgcmY As Single, slgcmR As Single)
    Dim slgcmQ As Single
    slgcmQ = (slgcmGR - 3) / 37
    If slgcmQ < 0 Then slgcmQ = 0
    If slgcmQ > 1 Then slgcmQ = 1
    slgcmR = slgcmGR * (slgNeulaR0 + (slgNeulaR1 - slgNeulaR0) * slgcmQ)
    slgcmX = slgcmGX + slgNeulaDX * slgcmGR
    slgcmY = slgcmGY + slgNeulaDY * slgcmGR
End Sub

' The centred card: fades in from slg_exit_hud_end (the slingshot HUD gone) to slg_exit_card_in,
' holds, fades out from slg_exit_card_out to the end of the exit.
Function SLG_ExitCard! (slgecU As Single)
    SLG_ExitCard! = SLG_Smooth!(slgExitHudEnd, slgExitCardIn, slgecU) * (1 - SLG_Smooth!(slgExitCardOut, 1, slgecU))
End Function

' After the hand-over: the crosshair's opacity with left frames of slg_exit_cross_frames to go.
Function SLG_ExitCross! (slgexLeft As Long)
    SLG_ExitCross! = SLG_Smooth!(0, slgExitCrossFrames, slgExitCrossFrames - slgexLeft)
End Function

' --- the approach beat ---

' 0..1 over slg_lead_frames from frame 1.
Function SLG_LeadU! (slgluF As Long)
    Dim slgluU As Single
    slgluU = slgluF / slgLeadFrames
    If slgluU < 0 Then slgluU = 0
    If slgluU > 1 Then slgluU = 1
    SLG_LeadU! = slgluU
End Function

' The card's opacity: in by slg_lead_card_in, held, out from slg_lead_card_out, gone at the slingshot.
Function SLG_LeadCard! (slglcU As Single)
    SLG_LeadCard! = SLG_Smooth!(0, slgLeadCardIn, slglcU) * (1 - SLG_Smooth!(slgLeadCardOut, 1, slglcU))
End Function

' How much of the moon shows ahead: nothing until slg_lead_moon_start, slg_lead_moon_show at the
' slingshot's first frame, which holds it until its own approach (SLG_MoonShow!) passes it.
Function SLG_LeadMoon! (slglmU As Single)
    SLG_LeadMoon! = slgLeadMoonShow * SLG_Smooth!(slgLeadMoonStart, 1, slglmU)
End Function

' The pull onto the approach line's start: 0 until slg_lead_pull_start, 1 (on the line, still) from
' slg_lead_pull_end, so the camera has settled before the slingshot begins.
Function SLG_LeadPull! (slglpU As Single)
    SLG_LeadPull! = SLG_Smooth!(slgLeadPullStart, slgLeadPullEnd, slglpU)
End Function

' The slingshot's gates and HUD fading in, f frames into a stage entered from the lead-in.
Function SLG_EnterK! (slgekF As Long)
    SLG_EnterK! = SLG_Smooth!(0, slgEnterFrames, slgekF)
End Function

Function SLG_GiantSlide! (slggsP As Single, slggsExit As Integer)
    Dim slggsU As Single
    If slggsExit Then SLG_GiantSlide! = 1 : Exit Function
    slggsU = (slggsP - slgGiantSlideA) / (slgGiantSlideB - slgGiantSlideA)
    If slggsU <= 0 Then SLG_GiantSlide! = 0 : Exit Function
    If slggsU >= 1 Then SLG_GiantSlide! = 1 : Exit Function
    SLG_GiantSlide! = slggsU ^ slgGiantCurve
End Function

Function SLG_GiantReach!
    SLG_GiantReach! = 1.08
    If slgGiantRing > 0 And slgGiantRingOut > 1.08 Then SLG_GiantReach! = slgGiantRingOut
End Function

Sub SLG_GiantAt (slggaP As Single, slggaExit As Integer, slggaX0 As Single, slggaY0 As Single, slggaR0 As Single, slggaW As Single, slggaH As Single, slggaX As Single, slggaY As Single, slggaR As Single)
    Dim slggaL As Single, slggaD As Single, slggaS As Single, slggaQ As Single
    slggaS = SLG_GiantSlide!(slggaP, slggaExit)
    slggaQ = 1
    If slggaExit = 0 Then slggaQ = SLG_Smooth!(0, slgGiantSlideB, slggaP)
    slggaR = slggaR0 * (1 + (slgGiantLoom - 1) * slggaQ)
    slggaL = Sqr(slgGiantDX * slgGiantDX + slgGiantDY * slgGiantDY)
    slggaD = slggaS * (Sqr(slggaW * slggaW + slggaH * slggaH) + slggaR * SLG_GiantReach!)
    slggaX = slggaX0 + slgGiantDX / slggaL * slggaD
    slggaY = slggaY0 + slgGiantDY / slggaL * slggaD
End Sub

' --- the stage's sound ---

' How close the moon is, 0..1: its size (0 at slg_moon_r_far, 1 at slg_moon_r_peak) times the limb's
' gap, from half at slg_snd_limb_far pixels or more to all of it at slg_snd_limb_near or less: 0 at
' the start, about 0.6 mid-rounding, 1 at the closest pass.
Function SLG_SndNear! (slgnnP As Single)
    Dim slgnnK As Single, slgnnS As Single
    slgnnK = (slgSndLimbFar - SLG_MoonLimb!(slgnnP)) / (slgSndLimbFar - slgSndLimbNear)
    If slgnnK < 0 Then slgnnK = 0
    If slgnnK > 1 Then slgnnK = 1
    slgnnS = (SLG_MoonR!(slgnnP) - slgMoonR0) / (slgMoonR2 - slgMoonR0)
    If slgnnS < 0 Then slgnnS = 0
    If slgnnS > 1 Then slgnnS = 1
    SLG_SndNear! = slgnnS * (0.5 + 0.5 * slgnnK)
End Function

' The approach wind, 0..1: slg_snd_wind_floor at the start, building to 1 at slg_round_end from the
' progress there (^ slg_snd_wind_curve) and, slg_snd_wind_near of it, the limb's closeness; held at
' its slg_round_end value after (SLG_SndRel! shapes the release).
Function SLG_SndWind! (slgswP As Single)
    Dim slgswQ As Single, slgswU As Single, slgswW As Single
    slgswQ = slgswP
    If slgswQ > slgRoundB Then slgswQ = slgRoundB
    If slgswQ < 0 Then slgswQ = 0
    slgswU = slgswQ / slgRoundB
    slgswW = slgSndWindFloor + (1 - slgSndWindFloor) * ((1 - slgSndWindNear) * slgswU ^ slgSndWindCurve + slgSndWindNear * SLG_SndNear!(slgswQ))
    If slgswW > 1 Then slgswW = 1
    SLG_SndWind! = slgswW
End Function

' The hull-deflection roar, 0..1, from the eased heat (which already carries the moon-side boost).
Function SLG_SndRoar! (slgsrH As Single)
    If slgsrH <= 0 Then SLG_SndRoar! = 0 : Exit Function
    If slgsrH >= 1 Then SLG_SndRoar! = 1 : Exit Function
    SLG_SndRoar! = slgsrH ^ slgSndRoarCurve
End Function

' The release on the launch's axis (SLG_LaunchC!): 1 until slg_boost_start, then a swell with the
' launch envelope up to 1 + slg_snd_swell at its peak (the crack's frame), then the cut to slg_snd_tail,
' eased out by c = 1 + slg_snd_tail_end.
Function SLG_SndRel! (slgslC As Single)
    Dim slgslK As Single
    slgslK = 1 + slgBoostPeak
    If slgslC < slgslK Then
        SLG_SndRel! = 1 + slgSndSwell * SLG_BoostShape!(slgslC)
    Else
        SLG_SndRel! = slgSndTail * (1 - SLG_Smooth!(slgslK, 1 + slgSndTailEnd, slgslC))
    End If
End Function

' -1 on the frame the launch crosses its peak (from c0 last frame to c1 now): the crack.
Function SLG_SndCrack% (slgsr0 As Single, slgsr1 As Single)
    SLG_SndCrack% = (slgsr0 < 1 + slgBoostPeak And slgsr1 >= 1 + slgBoostPeak)
End Function

' The approach beat's autopilot, one frame on one axis: the ship's own flight this frame (own, from
' where the autopilot left it, last) blended by the pull w toward a step closing gain of the way
' from last to the target; v is the step taken, so the ship's velocity (its bank and its trail) is
' its real motion: it is steered, never slid.
Sub SLG_LeadSteer (slglsOwn As Single, slglsLast As Single, slglsTgt As Single, slglsW As Single, slglsGain As Single, slglsY As Single, slglsV As Single)
    Dim slglsA As Single
    slglsA = slglsLast + (slglsTgt - slglsLast) * slglsGain
    slglsY = slglsOwn + (slglsA - slglsOwn) * slglsW
    slglsV = slglsY - slglsLast
End Sub

' The exit's coast, one frame on one axis: the velocity decays by k and the ship moves by it.
Sub SLG_Coast (slgctY As Single, slgctV As Single, slgctK As Single)
    slgctV = slgctV * slgctK
    slgctY = slgctY + slgctV
End Sub
