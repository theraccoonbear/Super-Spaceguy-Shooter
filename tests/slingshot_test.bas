' slingshot_test.bas -- the slingshot stage's pure logic (src/gameplay/slingshot.bas, #356)
'
' Drives the real module against the real assets/config/slingshot.ini: loading it (and
' rejecting broken values), the pocket path and radius, inside/outside, the gauge's grace,
' drain and refill timing, the outcome rules (dive, wormhole, success, too deep), the fuel
' model, --nerf, and whole stages flown frame by frame: a pilot who holds the pocket succeeds
' with several attempts' worth of fuel in a tank, one who steers outward is thrown into the
' wormhole, and an unsteered ship (out of fuel) is pulled into the moon, which ends a run of loops.
' Then the look of it: --nerf flies the same world faster, the trajectory ahead bends toward the
' moon (SLG_Bend!, SLG_PathAt), the moon's art-directed radius and limb gap, and the procedural
' moon (src/2d/planetgen.bas): the hash, a repeatable surface built in slices, the shading's fall
' from the light to the terminator, and a baked disc's clear outside and soft edge.
' The atmospheric heating's curve (SLG_Heat!): none off the rounding, a shimmer building to its
' peak at the closest pass, the moon-side boost, the cut at the release, and bad values rejected;
' the moon's fade from the dark (SLG_MoonShow!) and the wormhole tendrils' ini checks; the play
' layer's ghost prediction (SLG_Predict), debris crossings (SLG_CrossFrames!, SLG_Hits%) and switches.
' The launch: one envelope (SLG_Boost!) from the build through the exit with a single peak, its redshift,
' the plaid's window and switch. The exit after the slingshot: its progress, the whip, the eases (all done by the
' hand-over), the moon swinging off, the card after the HUD, the crosshair fade, bad values; PGN_Free.
' The sound's curves: the wind's floor and build (progress and the moon's closeness), the roar from the
' heat (with the moon-side boost), the swell to the launch's peak, the cut and tail, the crack on the peak.
' The waypoint giant behind the moon (#356): its slide (slow, then faster, gone by slg_giant_slide_end and
' in the exit), its loom, off screen from any start, bad values, and its look (lit, banded, the ring).
'
' Build: ./tools/buildqb tests/slingshot_test.bas
' Run:   builds/slingshot_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/slingshot.ini':'CFGSLINGSHOT'

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/gameplay/slingshot.bas'
'$INCLUDE:'../src/2d/planetgen.bas'

Dim Shared stPassed As Integer, stFailed As Integer

Sub ST_Assert (staCond As Integer, staName As String)
    If staCond Then
        Print "PASS  " + staName
        stPassed = stPassed + 1
    Else
        Print "FAIL  " + staName
        stFailed = stFailed + 1
    End If
End Sub

Function ST_Near% (stnA As Single, stnB As Single, stnTol As Single)
    ST_Near% = (Abs(stnA - stnB) <= stnTol)
End Function

Function ST_LoadWith% (stlKey As String, stlVal As String)
    Dim stlSrc As String, stlP As Long, stlQ As Long
    stlSrc = _EMBEDDED$("CFGSLINGSHOT")
    stlP = InStr(stlSrc, Chr$(10) + stlKey + "=")
    If stlP > 0 Then
        stlQ = InStr(stlP + 1, stlSrc, Chr$(10))
        If stlQ = 0 Then stlQ = Len(stlSrc) + 1
        stlSrc = Left$(stlSrc, stlP) + stlKey + "=" + stlVal + Mid$(stlSrc, stlQ)
    End If
    cfgSlingshot = CFG_Parse$(stlSrc)
    ST_LoadWith% = SLG_Load%
End Function

' Flies one stage frame by frame, the way src/state/slingshot.bas does: gravity, then the pilot,
' then the gauge and the outcome. Pilots: 0 none (out of fuel), 1 holds the pocket centre, 2 steers
' away from the moon. Returns the outcome; stFlFuel is the fuel burnt, stFlMinGauge the lowest gauge.
Dim Shared stFlFuel As Single, stFlMinGauge As Single, stFlFrames As Long, stFlP As Single
Function ST_Fly% (stfPilot As Integer, stfNerf As Integer)
    Dim stfY As Single, stfZ As Single, stfVY As Single, stfVZ As Single, stfTY As Single, stfTZ As Single
    Dim stfF As Long, stfTotal As Long, stfP As Single, stfG As Single, stfO As Integer
    Dim stfDY As Single, stfDZ As Single, stfD As Single, stfSteer As Integer
    stfTotal = CLng(SLG_Secs!(stfNerf) * 60)
    SLG_GaugeReset
    stFlFuel = 0 : stFlMinGauge = 1
    stfO = SLG_NONE
    Do
        stfF = stfF + 1
        stfP = stfF / stfTotal
        stfTY = 0 : stfTZ = 0 : stfSteer = 0
        If stfPilot = 1 Then
            stfDY = SLG_PocketY!(stfP) - stfY : stfDZ = SLG_PocketZ!(stfP) - stfZ
            stfD = Sqr(stfDY * stfDY + stfDZ * stfDZ)
            If stfD > 0.4 Then stfTY = 0.12 * stfDY / stfD : stfTZ = 0.12 * stfDZ / stfD : stfSteer = -1
        ElseIf stfPilot = 2 Then
            stfTY = -0.12 * slgMoonY : stfTZ = -0.12 * slgMoonZ : stfSteer = -1
        End If
        stfVY = stfVY + (stfTY - stfVY) * 0.14
        stfVZ = stfVZ + (stfTZ - stfVZ) * 0.14
        If stfPilot <> 0 Then stfY = stfY + stfVY : stfZ = stfZ + stfVZ
        stfG = SLG_Gravity!(stfP)
        stfY = stfY + stfG * slgMoonY : stfZ = stfZ + stfG * slgMoonZ
        stFlFuel = stFlFuel + SLG_FuelBurn!(stfSteer)
        SLG_GaugeStep SLG_Inside%(stfY, stfZ, stfP), SLG_OutDist!(stfY, stfZ, stfP), stfNerf
        If slgGauge < stFlMinGauge Then stFlMinGauge = slgGauge
        stfO = SLG_Outcome%(stfP, stfY, stfZ, stfNerf)
    Loop While stfO = SLG_NONE And stfF < stfTotal * 2
    stFlFrames = stfF : stFlP = stfP
    ST_Fly% = stfO
End Function

Dim stOk As Integer, stI As Integer, stO As Integer, stY As Single, stZ As Single, stR As Single
Dim stCleanFuel As Single

Print "=== slingshot_test ==="
Print ""

Print "--- config: the real slingshot.ini ---"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
ST_Assert stOk <> 0, "slingshot.ini loads " + slgLoadErr
ST_Assert ST_Near%(SLG_Secs!(0), 36, 0.001) And ST_Near%(SLG_Secs!(-1), 5, 0.001), "36 s, 5 s under --nerf"
ST_Assert ST_Near%(slgMoonY * slgMoonY + slgMoonZ * slgMoonZ, 1, 0.0001), "moon direction is a unit vector"
ST_Assert slgMoonY < 0 And slgMoonZ > 0, "moon below and to the right (angle -35)"
ST_Assert ST_LoadWith%("slg_secs", "0") = 0, "rejects slg_secs=0"
ST_Assert ST_LoadWith%("slg_round_end", "0.3") = 0, "rejects round_end before round_start"
ST_Assert ST_LoadWith%("slg_drain", "0") = 0, "rejects slg_drain=0"
ST_Assert ST_LoadWith%("slg_grav_base", "-1") = 0, "rejects negative gravity"
ST_Assert ST_LoadWith%("slg_crash_depth", "0") = 0, "rejects slg_crash_depth=0"
ST_Assert ST_LoadWith%("slg_ring_count", "0") = 0, "rejects slg_ring_count=0"
ST_Assert ST_LoadWith%("slg_bend_r", "0") = 0, "rejects slg_bend_r=0"
ST_Assert ST_LoadWith%("slg_ring_stride", "0") = 0 And ST_LoadWith%("slg_ring_stride", "21") = 0, "rejects slg_ring_stride outside 1..slg_ring_count"
ST_Assert ST_LoadWith%("slg_ring_sat", "1.5") = 0 And ST_LoadWith%("slg_ring_bright", "0") = 0, "rejects slg_ring_sat past 1 and slg_ring_bright=0"
ST_Assert ST_LoadWith%("slg_moon_r_peak", "0") = 0, "rejects a moon radius of 0"
ST_Assert ST_LoadWith%("slg_warp_arms", "0") = 0, "rejects slg_warp_arms=0"
cfgSlingshot = CFG_Parse$(Left$(_EMBEDDED$("CFGSLINGSHOT"), InStr(_EMBEDDED$("CFGSLINGSHOT"), "slg_warp_frames") - 1))
stOk = SLG_Load%
ST_Assert stOk = 0 And InStr(slgLoadErr, "has no slg_warp_frames") > 0, "a missing key is named"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%

Print ""
Print "--- the pocket path ---"
ST_Assert ST_Near%(SLG_PocketY!(0), 0, 0.0001) And ST_Near%(SLG_PocketZ!(0), 0, 0.0001), "starts on the lane centre"
ST_Assert ST_Near%(SLG_PocketR!(0), 4.5, 0.0001), "approach radius 4.5"
ST_Assert ST_Near%(SLG_PocketR!((slgRoundA + slgRoundB) / 2), 3.2, 0.0001), "rounding radius 3.2"
ST_Assert ST_Near%(SLG_DepthAt!(slgRoundA), 8, 0.0001), "at the rounding the pocket is 8 toward the moon"
stY = SLG_PocketY!(slgRoundA) : stZ = SLG_PocketZ!(slgRoundA)
ST_Assert ST_Near%(stY * slgMoonY + stZ * slgMoonZ, 8, 0.0001), "  (measured along the moon direction)"
ST_Assert ST_Near%(SLG_DepthAt!(1), 4, 0.0001), "the slingshot carries it half way back out"
ST_Assert SLG_Inside%(SLG_PocketY!(0.3), SLG_PocketZ!(0.3), 0.3), "centre is inside"
stR = SLG_PocketR!(0.3)
ST_Assert SLG_Inside%(SLG_PocketY!(0.3) + slgMoonY * (stR - 0.01), SLG_PocketZ!(0.3) + slgMoonZ * (stR - 0.01), 0.3), "just inside the edge"
ST_Assert SLG_Inside%(SLG_PocketY!(0.3) + slgMoonY * (stR + 0.01), SLG_PocketZ!(0.3) + slgMoonZ * (stR + 0.01), 0.3) = 0, "just outside the edge"
ST_Assert ST_Near%(SLG_OutDist!(SLG_PocketY!(0.3) - slgMoonY * (stR + 2), SLG_PocketZ!(0.3) - slgMoonZ * (stR + 2), 0.3), 2, 0.001), "out distance: 2 past the edge"
ST_Assert ST_Near%(SLG_Side!(SLG_PocketY!(0.3) - slgMoonY * 3, SLG_PocketZ!(0.3) - slgMoonZ * 3, 0.3), -3, 0.001), "side: outer is negative"
ST_Assert ST_Near%(SLG_Side!(SLG_PocketY!(0.3) + slgMoonZ * 3, SLG_PocketZ!(0.3) - slgMoonY * 3, 0.3), 0, 0.001), "side: across the moon direction is 0"
ST_Assert SLG_Gravity!(0) = 0 And SLG_Gravity!(0.6) > SLG_Gravity!(0.2) And SLG_Gravity!(0.6) < 0.12, "gravity: none at the start, strongest rounding, under the ship's speed"
ST_Assert SLG_Round!(0.2) = 0 And SLG_Round!((slgRoundA + slgRoundB) / 2) > 0.99, "rounding 0 on the approach, 1 at its middle"

Print ""
Print "--- the gauge: grace, drain, refill ---"
SLG_GaugeReset
For stI = 1 To 60 : SLG_GaugeStep 0, 0, 0 : Next stI
ST_Assert ST_Near%(slgGauge, 1, 0.0001), "full after 1.0 s outside (the grace)"
SLG_GaugeStep 0, 0, 0
ST_Assert slgGauge < 1, "draining on the next frame"
SLG_GaugeReset
For stI = 1 To 120 : SLG_GaugeStep 0, 0, 0 : Next stI
ST_Assert ST_Near%(slgGauge, 1 - 0.45, 0.002), "1 s of drain at 0.45/s after the grace"
SLG_GaugeReset
For stI = 1 To 120 : SLG_GaugeStep 0, 2, 0 : Next stI
ST_Assert ST_Near%(slgGauge, 1 - (0.45 + 0.12 * 2), 0.002), "2 units out drains faster"
stR = slgGauge
SLG_GaugeStep -1, 0, 0
ST_Assert ST_Near%(slgGauge, stR + 0.2 / 60, 0.0001) And slgOutT = 0, "back inside: grace resets, refills at 0.2/s"
For stI = 1 To 60 : SLG_GaugeStep 0, 0, 0 : Next stI
ST_Assert ST_Near%(slgGauge, stR + 0.2 / 60, 0.0001), "  and a fresh grace before draining again"
For stI = 1 To 2000 : SLG_GaugeStep -1, 0, 0 : Next stI
ST_Assert slgGauge = 1, "refill caps at full"
For stI = 1 To 4000 : SLG_GaugeStep 0, 0, 0 : Next stI
ST_Assert slgGauge = 0, "drain stops at empty"
SLG_GaugeReset
For stI = 1 To 4000 : SLG_GaugeStep 0, 10, -1 : Next stI
ST_Assert slgGauge = 1, "--nerf: never drains"

Print ""
Print "--- outcomes ---"
SLG_GaugeReset
ST_Assert SLG_Outcome%(0.5, SLG_PocketY!(0.5), SLG_PocketZ!(0.5), 0) = SLG_NONE, "in the pocket mid-stage: nothing"
ST_Assert SLG_Outcome%(1, SLG_PocketY!(1), SLG_PocketZ!(1), 0) = SLG_SUCCESS, "progress 1 with gauge left: slingshot"
stR = SLG_PocketR!(0.5) + slgCrash + 0.1
ST_Assert SLG_Outcome%(0.5, SLG_PocketY!(0.5) + slgMoonY * stR, SLG_PocketZ!(0.5) + slgMoonZ * stR, 0) = SLG_DIVE, "too deep into the well: dive with a full gauge"
ST_Assert SLG_Outcome%(0.5, SLG_PocketY!(0.5) - slgMoonY * stR, SLG_PocketZ!(0.5) - slgMoonZ * stR, 0) = SLG_NONE, "as far out the other way: not yet (the gauge decides)"
slgGauge = 0
ST_Assert SLG_Outcome%(0.5, SLG_PocketY!(0.5) + slgMoonY * 5, SLG_PocketZ!(0.5) + slgMoonZ * 5, 0) = SLG_DIVE, "empty on the moon side: dive"
ST_Assert SLG_Outcome%(0.5, SLG_PocketY!(0.5) - slgMoonY * 5, SLG_PocketZ!(0.5) - slgMoonZ * 5, 0) = SLG_WORMHOLE, "empty on the outer side: wormhole"
ST_Assert SLG_Outcome%(1, SLG_PocketY!(1) - slgMoonY * 5, SLG_PocketZ!(1) - slgMoonZ * 5, 0) = SLG_WORMHOLE, "empty at the very end still fails"
ST_Assert SLG_Outcome%(0.5, SLG_PocketY!(0.5) + slgMoonY * 50, SLG_PocketZ!(0.5) + slgMoonZ * 50, -1) = SLG_NONE, "--nerf: never fails"
ST_Assert SLG_Outcome%(1, 0, 0, -1) = SLG_SUCCESS, "--nerf: progress 1 is the slingshot"
SLG_GaugeReset

Print ""
Print "--- fuel ---"
ST_Assert ST_Near%(SLG_FuelBurn!(0), 0.003, 0.00001), "coasting: 0.003 a frame (open flight 0.0185)"
ST_Assert ST_Near%(SLG_FuelBurn!(-1), 0.013, 0.00001), "steering: 0.013 a frame"

Print ""
Print "--- the world under --nerf ---"
ST_Assert ST_Near%(SLG_WorldLen!, 0.6 * 36 * 60, 0.01), "the stage is 1296 world units"
ST_Assert ST_Near%(SLG_Speed!(0), 0.6, 0.0001), "0.6 a frame"
ST_Assert ST_Near%(SLG_Speed!(-1) * 300, SLG_WorldLen!, 0.05), "--nerf: the same world in 300 frames"


Print ""
Print "--- the guidance gates: one slot in slg_ring_stride ---"
ST_Assert slgRingStride = 3, "slingshot.ini shows one gate slot in 3"
Dim stRN As Integer
stRN = 0
For stI = 1 To 12
    If SLG_RingShown%(stI, 20) Then stRN = stRN + 1
Next stI
ST_Assert stRN = 4, "near: 4 gates in 12 slots"
ST_Assert SLG_RingShown%(3, 20) And SLG_RingShown%(6, 20) And SLG_RingShown%(4, 20) = 0 And SLG_RingShown%(5, 20) = 0, "  slots 3 and 6, not 4 or 5 (anchored to the world, not the view)"
ST_Assert SLG_RingShown%(0, 20) And SLG_RingShown%(-3, 20) And SLG_RingShown%(-1, 20) = 0, "  slot 0 and negative slots on the same grid"
ST_Assert SLG_RingShown%(6, slgRingThin + 1) And SLG_RingShown%(9, slgRingThin + 1) = 0, "past slg_ring_thin: every other gate shown"
ST_Assert SLG_RingShown%(9, slgRingThin), "  up to slg_ring_thin: all of them"

Print ""
Print "--- the 1UP easter egg (#378): every slg_1up_every-th wormhole loop ---"
Dim stUpN As Integer, stUpOk As Integer
ST_Assert slgOneUpEvery = 5 And slgOneUpX > 0, "slingshot.ini: a 1UP every 5 loops, slg_1up_x ahead"
ST_Assert SLG_OneUpDue%(5, -1) And SLG_OneUpDue%(10, -1) And SLG_OneUpDue%(15, -1), "wormhole loops 5, 10 and 15 put one out"
stUpN = 0
For stI = 0 To 16
    If SLG_OneUpDue%(stI, -1) Then stUpN = stUpN + 1
Next stI
ST_Assert stUpN = 3, "  and no other loop from 0 to 16 (" + LTrim$(Str$(stUpN)) + " of them)"
stUpOk = -1
For stI = 0 To 16
    If SLG_OneUpDue%(stI, 0) Then stUpOk = 0
Next stI
ST_Assert stUpOk, "a moon-dive restart never does, whatever the loop count"
ST_Assert ST_LoadWith%("slg_1up_every", "0") = 0, "rejects slg_1up_every=0"
ST_Assert ST_LoadWith%("slg_1up_x", "0") = 0, "rejects slg_1up_x=0"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
Print ""
Print "--- the approach beat (#356): the combat before the slingshot leads in to it ---"
Dim stLdOk As Integer, stLdPrev As Single
ST_Assert slgLeadFrames = 240 And slgEnterFrames = 60, "slingshot.ini: a 240-frame (4 s) lead-in, the stage's HUD fading in over 60 frames"
ST_Assert SLG_LeadU!(0) = 0 And ST_Near%(SLG_LeadU!(120), 0.5, 0.0001) And SLG_LeadU!(240) = 1 And SLG_LeadU!(999) = 1, "u runs 0..1 over slg_lead_frames and holds at 1"
ST_Assert SLG_LeadCard!(0) = 0 And SLG_LeadCard!(slgLeadCardIn) = 1 And SLG_LeadCard!((slgLeadCardIn + slgLeadCardOut) / 2) = 1 And SLG_LeadCard!(1) = 0, "the card: in by slg_lead_card_in, held, gone by the slingshot"
ST_Assert SLG_LeadMoon!(0) = 0 And SLG_LeadMoon!(slgLeadMoonStart) = 0 And ST_Near%(SLG_LeadMoon!(1), slgLeadMoonShow, 0.0001), "the moon: nothing until slg_lead_moon_start, slg_lead_moon_show at the hand-over"
stLdOk = -1 : stLdPrev = -1
For stI = 0 To 240
    If SLG_LeadMoon!(SLG_LeadU!(stI)) < stLdPrev Then stLdOk = 0
    stLdPrev = SLG_LeadMoon!(SLG_LeadU!(stI))
Next stI
ST_Assert stLdOk, "  and it only ever grows"
ST_Assert SLG_MoonShow!(0) < SLG_LeadMoon!(1) And SLG_MoonShow!(slgMoonFadeEnd) > SLG_LeadMoon!(1), "the stage's own emergence starts below it and passes it, so the carried show hands over without a drop"
ST_Assert SLG_LeadPull!(0) = 0 And SLG_LeadPull!(slgLeadPullStart) = 0 And SLG_LeadPull!(slgLeadPullEnd) = 1 And SLG_LeadPull!(1) = 1, "the pull onto the approach line: none until slg_lead_pull_start, all of it from slg_lead_pull_end"
ST_Assert slgLeadPullEnd < 1 And slgLeadCardOut < 1, "  the ship is on the line, still, before the hand-over"
ST_Assert SLG_EnterK!(0) = 0 And ST_Near%(SLG_EnterK!(30), 0.5, 0.0001) And SLG_EnterK!(60) = 1 And SLG_EnterK!(600) = 1, "the stage's gates and HUD fade in over slg_enter_frames"
ST_Assert ST_LoadWith%("slg_lead_frames", "1") = 0, "rejects slg_lead_frames=1"
ST_Assert ST_LoadWith%("slg_lead_card_out", "0.1") = 0, "rejects slg_lead_card_out before slg_lead_card_in"
ST_Assert ST_LoadWith%("slg_lead_moon_show", "0") = 0, "rejects slg_lead_moon_show=0"
ST_Assert ST_LoadWith%("slg_lead_pull_end", "0.2") = 0, "rejects slg_lead_pull_end before slg_lead_pull_start"
ST_Assert ST_LoadWith%("slg_enter_frames", "0") = 0, "rejects slg_enter_frames=0"
' the rocks still out: shrinking from slg_lead_rock_start, none left before the hand-over (nothing on screen to jump)
ST_Assert SLG_LeadRocks!(0) = 1 And SLG_LeadRocks!(slgLeadRockStart) = 1 And SLG_LeadRocks!(slgLeadRockEnd) = 0 And SLG_LeadRocks!(1) = 0 And slgLeadRockEnd < 1, "the rocks: all there until slg_lead_rock_start, none from slg_lead_rock_end, before the hand-over"
ST_Assert ST_LoadWith%("slg_lead_rock_end", "1") = 0, "rejects slg_lead_rock_end=1 (a rock could still be out at the hand-over)"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
' the autopilot, frame by frame, with the pilot pushing the ship off its line the whole beat
Dim stLdY As Single, stLdLast As Single, stLdOwn As Single, stLdV As Single, stLdVMax As Single, stLdJump As Integer
stLdLast = -3 : stLdV = 0 : stLdVMax = 0 : stLdJump = 0
For stI = 1 To slgLeadFrames
    stLdOwn = stLdLast + stLdV * 0.85 + 0.12 * 0.15   ' the ship's own move: its velocity eased toward a held key
    SLG_LeadSteer stLdOwn, stLdLast, SLG_PocketY!(0), SLG_LeadPull!(SLG_LeadU!(stI)), 0.12, stLdY, stLdV
    If Abs(stLdY - stLdLast - stLdV) > 0.00001 Then stLdJump = -1
    If Abs(stLdV) > stLdVMax Then stLdVMax = Abs(stLdV)
    stLdLast = stLdY
Next stI
ST_Assert stLdJump = 0, "the beat's autopilot: every step is the ship's velocity (it is steered, never slid)"
ST_Assert Abs(stLdY - SLG_PocketY!(0)) < 0.001 And Abs(stLdV) < 0.001, "  and the ship is on the approach line's start, still, at the hand-over (the stage's first frame puts it there: no jump)"
ST_Assert stLdVMax < 0.5, "  never faster than a brisk steer (" + LTrim$(Str$(stLdVMax)) + " a frame)"
' the moon in front of the giant in the combat before: off its centre, growing faster than it
Dim stCmX As Single, stCmY As Single, stCmR As Single, stCmR2 As Single
SLG_CombatMoonAt 160, 120, 3, stCmX, stCmY, stCmR
SLG_CombatMoonAt 160, 120, 40, stCmX, stCmY, stCmR2
ST_Assert ST_Near%(stCmR, 3 * slgNeulaR0, 0.0001) And ST_Near%(stCmR2, 40 * slgNeulaR1, 0.0001), "Neula in combat: a share of the giant's radius, slg_neula_r_start small, slg_neula_r_end at full size"
ST_Assert stCmR2 / stCmR > 40 / 3, "  growing faster than the giant (it is nearer)"
ST_Assert stCmX > 160 + 40 And stCmY > 120 And stCmX - stCmR2 < 160 + 40 * slgGiantRingOut, "  in front of it, off to the lower right, overlapping the ring"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
Print ""
Print "--- the waypoint giant behind the moon (#356): a 2D body slid off by parallax ---"
Dim stGtOk As Integer, stGtPrev As Single, stGtS As Single, stGtX As Single, stGtY As Single, stGtR As Single, stGtE As Single
Dim stGtImg As Long, stGtC As _Unsigned Long, stGtRow As Single, stGtCol As Single, stGtJ As Integer, stGtP As _Unsigned Long
ST_Assert slgGiantSlideA = 0.4 And slgGiantSlideB = 0.92 And slgGiantCurve = 2.4 And slgGiantLoom = 1.5, "slingshot.ini: the slide from 0.4 to 0.92 of the stage, u ^ 2.4, looming to 1.5x"
ST_Assert slgGiantC1 = _RGB32(&H2C, &H7C, &H8C) And slgGiantC3 = _RGB32(&HEE, &HF8, &HFA), "  its band colours read as &HRRGGBB (teal to near-white)"
ST_Assert SLG_GiantSlide!(0, 0) = 0 And SLG_GiantSlide!(slgGiantSlideA, 0) = 0 And SLG_GiantSlide!(slgGiantSlideB, 0) = 1 And SLG_GiantSlide!(1, 0) = 1, "the slide: none until slg_giant_slide_start, all of it by slg_giant_slide_end"
ST_Assert SLG_GiantSlide!(0.1, -1) = 1, "  and all of it in the exit (the limb wipe never shows it)"
stGtS = SLG_GiantSlide!((slgGiantSlideA + slgGiantSlideB) / 2, 0)
ST_Assert stGtS > 0 And stGtS < 0.25, "  slow at first: under a quarter of the way at the window's middle (0.5 ^ 2.4)"
stGtOk = -1 : stGtPrev = 0
For stI = 1 To 100
    stGtS = SLG_GiantSlide!(stI / 100, 0) - SLG_GiantSlide!((stI - 1) / 100, 0)
    If stGtS < stGtPrev - 0.000001 And stI / 100 <= slgGiantSlideB Then stGtOk = 0
    If stI / 100 <= slgGiantSlideB Then stGtPrev = stGtS
Next stI
ST_Assert stGtOk, "  then faster and faster: each step at least as long as the one before, to the end"
SLG_GiantAt 0, 0, 160, 120, 40, 320, 240, stGtX, stGtY, stGtR
ST_Assert stGtX = 160 And stGtY = 120 And stGtR = 40, "at the stage's start it is where the beat left it, as large"
SLG_GiantAt slgGiantSlideA, 0, 160, 120, 40, 320, 240, stGtX, stGtY, stGtR
ST_Assert stGtX = 160 And stGtY = 120 And stGtR > 40 And stGtR < 60, "  it looms larger over the approach before it moves"
SLG_GiantAt 0.7, 0, 160, 120, 40, 320, 240, stGtX, stGtY, stGtR
ST_Assert stGtX < 160 And stGtY < 120, "  mid-slide it has moved along slg_giant_slide_dx/_dy (left and up)"
stGtE = SLG_GiantReach!
ST_Assert ST_Near%(stGtE, slgGiantRingOut, 0.0001), "its reach is the ring's outer edge (a ring is on)"
stGtOk = -1
For stI = 0 To 8
    SLG_GiantAt slgGiantSlideB, 0, (stI Mod 3) * 160, (stI \ 3) * 120, 60, 320, 240, stGtX, stGtY, stGtR
    If stGtX + stGtR * stGtE > 0 And stGtX - stGtR * stGtE < 320 And stGtY + stGtR * stGtE > 0 And stGtY - stGtR * stGtE < 240 Then stGtOk = 0
Next stI
ST_Assert stGtOk, "at slg_giant_slide_end it is wholly off screen from any start on it (corners, edges, centre)"
ST_Assert ST_Near%(stGtR, 60 * slgGiantLoom, 0.001), "  at slg_giant_loom times its start radius"
ST_Assert ST_LoadWith%("slg_giant_slide_end", "1.1") = 0, "rejects slg_giant_slide_end past the stage's end (the exit would show it)"
ST_Assert ST_LoadWith%("slg_giant_slide_start", "0.95") = 0, "rejects slg_giant_slide_start after slg_giant_slide_end"
ST_Assert ST_LoadWith%("slg_giant_slide_curve", "0") = 0, "rejects slg_giant_slide_curve=0"
ST_Assert ST_LoadWith%("slg_giant_loom", "0.5") = 0, "rejects slg_giant_loom below 1"
ST_Assert ST_LoadWith%("slg_giant_c2", "&H1000000") = 0, "rejects a band colour past &HFFFFFF"
ST_Assert ST_LoadWith%("slg_giant_ring_out", "1.2") = 0, "rejects a ring whose outer edge is inside its inner"
ST_Assert ST_LoadWith%("slg_moon_tint_b", "1.5") = 0, "rejects a moon tint above 1"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
' the look: smooth bands (colour changes down the disc, hardly across it), lit, nothing past its reach
PGN_GiantSetup slgGiantSeed, slgGiantBands, slgGiantC1, slgGiantC2, slgGiantC3
stGtImg = _NewImage(200, 200, 32)
_Dest stGtImg : Cls , _RGB32(0, 0, 0) : _Dest 0
PGN_RenderGiant stGtImg, 100, 100, 40, 1, slgGiantRingIn, slgGiantRingOut, slgGiantRingOpen, slgGiantRingTilt, 0
_Source stGtImg
stGtC = Point(90, 95)
ST_Assert _Blue32(stGtC) > 60 And _Blue32(stGtC) >= _Red32(stGtC), "the giant's lit face is drawn, cyan to white (blue at least red)"
ST_Assert Point(2, 2) = _RGB32(0, 0, 0) And Point(100, 150) = _RGB32(0, 0, 0), "  nothing past its limb's haze with the ring off"
stGtRow = 0 : stGtCol = 0
For stGtJ = -20 To 19
    stGtC = Point(95 + stGtJ \ 2, 95) : stGtP = Point(95 + stGtJ \ 2 + 1, 95)
    stGtRow = stGtRow + Abs(_Green32(stGtC) - _Green32(stGtP))
    stGtC = Point(95, 95 + stGtJ) : stGtP = Point(95, 95 + stGtJ + 1)
    stGtCol = stGtCol + Abs(_Green32(stGtC) - _Green32(stGtP))
Next stGtJ
ST_Assert stGtCol > 2 * stGtRow, "  banded: the colour changes far more down the disc than across it (no craters)"
_Dest stGtImg : Cls , _RGB32(0, 0, 0) : _Dest 0
PGN_RenderGiant stGtImg, 100, 100, 40, 1, slgGiantRingIn, slgGiantRingOut, slgGiantRingOpen, 0, 0.5
ST_Assert Point(100 + 70, 100) <> _RGB32(0, 0, 0) And Point(100, 100 + 70) = _RGB32(0, 0, 0), "  with a ring: a faint band out to the side, none above or below (it is seen nearly edge-on)"
_Source 0
_FreeImage stGtImg
Print ""
Print "--- the trajectory bends toward the moon ---"
Dim stX As Single, stL As Single, stF As Single, stX2 As Single, stL2 As Single, stF2 As Single, stK As Single, stMid As Single
stMid = (slgRoundA + slgRoundB) / 2
ST_Assert SLG_Bend!(0) = 0 And SLG_Bend!(1) = 0, "straight at the start and the end"
stK = SLG_Bend!(stMid)
ST_Assert ST_Near%(stK, (slgBendBase + 1) / slgBendR, 0.00001), "hardest mid-rounding: (slg_bend_base + 1) / slg_bend_r"
ST_Assert SLG_Bend!(0.2) > 0 And SLG_Bend!(0.2) < stK * 0.25, "a little on the approach"
SLG_PathAt stMid, 0, stX, stL, stF
ST_Assert stX = 0 And stL = 0 And stF = 0, "0 ahead is the ship"
SLG_PathAt stMid, 10, stX, stL, stF
ST_Assert ST_Near%(stL, stK * 100 / 2, 0.01) And ST_Near%(stF, stK * 10, 0.001), "10 ahead: lateral ~ k d^2 / 2, turned ~ k d"
ST_Assert stX < 10 And stX > 9.9, "  and a little short of 10 along the heading"
SLG_PathAt stMid, 150, stX, stL, stF
SLG_PathAt stMid, 151, stX2, stL2, stF2
ST_Assert stL > 30 And stL2 > stL And stF2 > stF, "150 ahead the bend is plain (" + LTrim$(Str$(Int(stL))) + " units toward the moon) and still growing"
ST_Assert ST_Near%(Sqr(stX * stX + stL * stL), 150, 15), "  the chord stays near the path length"
stX = 0 : stL = 0 : stF = 0
For stI = 0 To 74 : SLG_PathStep stMid, stI * 2, 2, stX, stL, stF : Next stI
SLG_PathAt stMid, 150, stX2, stL2, stF2
ST_Assert ST_Near%(stX, stX2, 0.001) And ST_Near%(stL, stL2, 0.001) And ST_Near%(stF, stF2, 0.0001), "  SLG_PathStep 2 units at a time walks the same path"
SLG_PathAt 0, 150, stX, stL, stF
ST_Assert stL < 1, "at the start the path ahead is all but straight"

Print ""
Print "--- the moon's screen path ---"
ST_Assert ST_Near%(SLG_MoonR!(0), 22, 0.001) And ST_Near%(SLG_MoonR!(slgRoundA), 150, 0.01), "radius 22 far off, 150 at the rounding"
ST_Assert ST_Near%(SLG_MoonR!(stMid), 620, 0.01) And ST_Near%(SLG_MoonR!(slgRoundB), 620, 0.01), "  620 (a horizon) from mid-rounding to its end"
ST_Assert ST_Near%(SLG_MoonR!(1), 420, 0.01), "  420 as it falls behind"
ST_Assert SLG_MoonR!(slgRoundA * 0.5) < 22 + (150 - 22) * 0.5, "  growing late in the approach (eased in)"
ST_Assert ST_Near%(SLG_MoonLimb!(stMid), 86, 0.01) And ST_Near%(SLG_MoonLimb!(slgRoundB), 52, 0.01), "the limb 86 px off mid-rounding, 52 at its closest"
ST_Assert ST_Near%(SLG_MoonLimb!(1), 40, 0.01), "  and still close at the end, so the exit swings it away on screen"

Print ""
Print "--- atmospheric heating while skimming the limb ---"
Dim stHeatMax As Single, stHeatAt As Single, stHeatPrev As Single, stRise As Integer, stQ As Single, stHv As Single
ST_Assert SLG_Heat!(0.2, 0) = 0 And SLG_Heat!(slgRoundA, 0) = 0 And SLG_Heat!(0.95, 0) = 0, "none on the approach or after the rounding"
ST_Assert SLG_Heat!(0.2, 50) = 0 And SLG_Heat!(0.95, 50) = 0, "  not even deep on the moon side"
ST_Assert SLG_Heat!(slgRoundB, 0) = 0 And SLG_Heat!(slgRoundB, 50) = 0, "cut out at the SLINGSHOT! release"
stQ = SLG_Heat!(slgRoundA + 0.002, 0)
ST_Assert stQ > 0 And stQ < 0.2, "a faint shimmer as the rounding starts (" + LTrim$(Str$(stQ)) + ")"
stHeatMax = 0 : stHeatAt = 0 : stHeatPrev = 0 : stRise = -1
For stI = 1 To 399
    stQ = slgRoundA + (slgRoundB - slgRoundA) * stI / 400
    stHv = SLG_Heat!(stQ, 0)
    If stHv > stHeatMax Then stHeatMax = stHv : stHeatAt = stQ
    If stQ > stMid And stHv < stHeatPrev Then stRise = 0
    stHeatPrev = stHv
Next stI
ST_Assert stHeatMax > 0.97 And stHeatAt > slgRoundB - 0.002, "peak at the closest pass, just before the release (" + LTrim$(Str$(stHeatMax)) + ")"
ST_Assert stRise, "  building all through the second half of the rounding"
ST_Assert SLG_Heat!(stMid, 0) < 0.5, "  still well below the peak mid-rounding"
stR = SLG_PocketR!(stMid)
ST_Assert ST_Near%(SLG_Heat!(stMid, stR), SLG_Heat!(stMid, 0) + 0.45, 0.0001), "drifting to the moon-side edge adds slg_heat_side"
ST_Assert SLG_Heat!(stMid, stR * 0.5) > SLG_Heat!(stMid, 0) And SLG_Heat!(stMid, stR * 0.5) < SLG_Heat!(stMid, stR), "  in proportion on the way there"
ST_Assert SLG_Heat!(stMid, stR * 3) = SLG_Heat!(stMid, stR), "  no more past the edge"
ST_Assert SLG_Heat!(stMid, -stR) = SLG_Heat!(stMid, 0), "  and nothing for the outer side"
ST_Assert SLG_Heat!(slgRoundB - 0.002, stR) <= 1, "never above 1"
ST_Assert ST_LoadWith%("slg_heat_limb_near", "95") = 0, "rejects slg_heat_limb_near beyond slg_heat_limb_far"
ST_Assert ST_LoadWith%("slg_heat_shimmer", "1.5") = 0, "rejects slg_heat_shimmer above 1"
ST_Assert ST_LoadWith%("slg_heat_curve", "0") = 0, "rejects slg_heat_curve=0"
ST_Assert ST_LoadWith%("slg_heat_side", "-0.1") = 0, "rejects a negative slg_heat_side"
ST_Assert ST_LoadWith%("slg_heat_ease", "0") = 0, "rejects slg_heat_ease=0"
ST_Assert ST_LoadWith%("slg_heat_glow", "300") = 0, "rejects a glow alpha above 255"
ST_Assert ST_LoadWith%("slg_heat_core_g", "-1") = 0, "rejects a negative colour"
ST_Assert ST_LoadWith%("slg_heat_bow_span", "200") = 0, "rejects a bow-shock span over 180"
ST_Assert ST_LoadWith%("slg_spark_life", "0") = 0, "rejects slg_spark_life=0"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
ST_Assert stOk <> 0, "  and the real ini loads again"

Print ""
Print "--- the moon emerging from the dark, the wormhole's tendrils ---"
ST_Assert SLG_MoonShow!(0) = 0 And SLG_MoonShow!(slgMoonFadeEnd) = 1 And SLG_MoonShow!(slgRoundA) = 1, "the moon: hidden at the start, fully shown by slg_moon_fade_end and through the rounding"
stRise = -1 : stHeatPrev = 0
For stI = 1 To 100
    stHv = SLG_MoonShow!(slgMoonFadeEnd * stI / 100)
    If stHv < stHeatPrev Or stHv - stHeatPrev > 0.03 Then stRise = 0
    stHeatPrev = stHv
Next stI
ST_Assert stRise, "  easing in without a jump (at most 0.03 a step over 100 steps)"
ST_Assert SLG_MoonShow!(slgMoonFadeEnd * 0.1) < 0.05, "  barely there early on"
ST_Assert SLG_Secs!(0) * 60 * slgMoonFadeEnd > 300, "  over several seconds of a normal approach"
ST_Assert ST_LoadWith%("slg_moon_fade_end", "0.5") = 0, "rejects a moon fade lasting into the rounding"
ST_Assert ST_LoadWith%("slg_moon_fade_size", "0") = 0, "rejects slg_moon_fade_size=0"
ST_Assert ST_LoadWith%("slg_moon_ready_frames", "0") = 0, "rejects slg_moon_ready_frames=0"
ST_Assert ST_LoadWith%("slg_tendrils", "40") = 0, "rejects more than 32 tendrils"
ST_Assert ST_LoadWith%("slg_tendril_reach_drift", "10") = 0, "rejects a drifting reach shorter than the calm one"
ST_Assert ST_LoadWith%("slg_tendril_alpha_drift", "256") = 0, "rejects a tendril alpha above 255"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
ST_Assert stOk <> 0, "  and the real ini loads again"

Print ""
Print "--- the procedural moon (src/2d/planetgen.bas) ---"
Dim stH As Single, stHMin As Single, stHMax As Single, stSame As Integer, stImg As Long, stM As _MEM, stPix As _Unsigned Long
Dim stA1 As Single, stA2 As Single, stA3 As Single, stS1 As Single, stS2 As Single, stS3 As Single, stAMin As Single, stAMax As Single
stHMin = 1 : stHMax = 0 : stSame = -1
For stI = 1 To 2000
    stH = PGN_Hash!(stI, stI * 7, 356)
    If stH < stHMin Then stHMin = stH
    If stH > stHMax Then stHMax = stH
    If PGN_Hash!(stI, stI * 7, 356) <> stH Then stSame = 0
Next stI
ST_Assert stHMin >= 0 And stHMax < 1 And stHMin < 0.01 And stHMax > 0.99, "hash: 0 <= v < 1, spread over the range"
ST_Assert stSame And PGN_Hash!(1, 2, 3) <> PGN_Hash!(2, 1, 3) And PGN_Hash!(1, 2, 3) <> PGN_Hash!(1, 2, 4), "  repeatable, and each input matters"
PGN_Begin 356, 800, 1.9
stI = 0
Do While PGN_Step% = 0 : stI = stI + 1 : Loop
ST_Assert stI > 40 And stI < 100, "the surface is built in" + Str$(stI + 1) + " slices"
stA1 = PGN_Albedo!(1.0, 0.2) : stA2 = PGN_Albedo!(2.5, -0.4) : stA3 = PGN_Albedo!(4.0, 0.7)
stAMin = 1 : stAMax = 0
For stI = 0 To 199
    stH = PGN_Albedo!(stI * 0.0314, (stI Mod 20) * 0.1 - 1)
    If stH < stAMin Then stAMin = stH
    If stH > stAMax Then stAMax = stH
Next stI
ST_Assert stAMin >= 0.05 And stAMax <= 1 And stAMax - stAMin > 0.2, "albedo 0.05..1 with maria and highlands (" + LTrim$(Str$(stAMin)) + ".." + LTrim$(Str$(stAMax)) + ")"
PGN_Generate 356, 800, 1.9
ST_Assert PGN_Albedo!(1.0, 0.2) = stA1 And PGN_Albedo!(2.5, -0.4) = stA2 And PGN_Albedo!(4.0, 0.7) = stA3, "the same seed gives the same moon, sliced or at once"
PGN_Generate 357, 800, 1.9
ST_Assert PGN_Albedo!(1.0, 0.2) <> stA1 Or PGN_Albedo!(2.5, -0.4) <> stA2, "another seed, another moon"
PGN_Generate 356, 800, 1.9
' along the great circle from the sub-light point to the terminator, the light falls steadily
stS1 = PGN_Shade!(PGN_LX / Sqr(PGN_LX ^ 2 + PGN_LY ^ 2 + PGN_LZ ^ 2), PGN_LY / Sqr(PGN_LX ^ 2 + PGN_LY ^ 2 + PGN_LZ ^ 2), PGN_LZ / Sqr(PGN_LX ^ 2 + PGN_LY ^ 2 + PGN_LZ ^ 2), 0, 0, 0, 0)
stS2 = PGN_Shade!(0, 0, 1, 0, 0, 0, 0)
stS3 = PGN_Shade!(1, 0, 0, 0, 0, _Pi / 2, 0)
ST_Assert ST_Near%(stS1, 1, 0.001) And stS2 < stS1 And stS2 > stS3, "shading: full facing the light, less at the centre, least on the far limb"
ST_Assert ST_Near%(PGN_Shade!(-PGN_LX, -PGN_LY, -PGN_LZ, 0, 0, 0, 0), PGN_AMBIENT, 0.0001), "  the night side gets only the ambient"
stImg = PGN_BakeDisc&(40, 1, 1, 1)
stM = _MemImage(stImg)
_MemGet stM, stM.OFFSET + (1 * 82 + 1) * 4, stPix
ST_Assert _Alpha32(stPix) = 0, "a disc: clear outside"
_MemGet stM, stM.OFFSET + (41 * 82 + 41) * 4, stPix
ST_Assert _Alpha32(stPix) = 255 And _Red32(stPix) > 20, "  opaque and lit at the centre"
_MemGet stM, stM.OFFSET + (41 * 82 + 1) * 4, stPix
ST_Assert _Alpha32(stPix) > 0 And _Alpha32(stPix) < 255, "  a soft one-pixel edge"
_MemFree stM
_FreeImage stImg
Print ""
Print "--- the play layer: ghosts and debris intercepts ---"
Dim stGY As Single, stGZ As Single, stGY2 As Single, stGZ2 As Single, stLY As Single, stLZ As Single, stA As Single, stN As Long
ST_Assert slgRollScenery = -1 And slgIntercepts = -1, "the unrolled play layer and the intercept rings are on in the shipped ini"
ST_Assert slgGhosts = 0, "  the ghosts are off (a wing bar under a fin read as an artificial horizon)"
SLG_Predict 0.3, 0, 0, 0.14, 1.5, -2, 0.1, 0.05, stGY, stGZ
ST_Assert stGY = 1.5 And stGZ = -2, "ghost 0 frames on: where the ship is"
' with the velocity alone: the difference from a ship at rest is the eased-off glide v (1-a) (1 - (1-a)^n) / a
stA = 0.14 : stN = 40
SLG_Predict 0.3, stN, 0, stA, 0, 0, 0.12, -0.06, stGY, stGZ
SLG_Predict 0.3, stN, 0, stA, 0, 0, 0, 0, stGY2, stGZ2
ST_Assert ST_Near%(stGY - stGY2, 0.12 * (1 - stA) * (1 - (1 - stA) ^ stN) / stA, 0.0005) And ST_Near%(stGZ - stGZ2, -0.06 * (1 - stA) * (1 - (1 - stA) ^ stN) / stA, 0.0005), "  the velocity eases off as the ship's does (" + LTrim$(Str$(stGY - stGY2)) + " units)"
' at rest: exactly the moon's pull, frame by frame, the way the stage plays it
stLY = 0 : stLZ = 0
For stI = 1 To 90
    stLY = stLY + SLG_Gravity!(0.5 + stI / (36 * 60)) * slgMoonY
    stLZ = stLZ + SLG_Gravity!(0.5 + stI / (36 * 60)) * slgMoonZ
Next stI
SLG_Predict 0.5, 90, 0, stA, 0, 0, 0, 0, stGY, stGZ
ST_Assert ST_Near%(stGY, stLY, 0.0001) And ST_Near%(stGZ, stLZ, 0.0001), "  at rest it drifts by the moon's pull (" + LTrim$(Str$(Sqr(stGY ^ 2 + stGZ ^ 2))) + " units in 1.5 s)"
ST_Assert stGY * slgMoonY + stGZ * slgMoonZ > 0, "  toward the moon"
SLG_Predict 0.5, 90, -1, stA, 0, 0, 0, 0, stGY2, stGZ2
ST_Assert Sqr(stGY2 ^ 2 + stGZ2 ^ 2) > Sqr(stGY ^ 2 + stGZ ^ 2), "  --nerf: the same frames cover more of the stage, so the pull differs"
SLG_Predict 0.99, 600, 0, stA, 0, 0, 0, 0, stGY, stGZ
ST_Assert Sqr(stGY ^ 2 + stGZ ^ 2) < 1, "  past the end of the stage the pull stays the end's (released)"
' an unsteered ship drifts out of the pocket in the rounding: the ghost at the gate shows it
stY = SLG_PocketY!(0.55) : stZ = SLG_PocketZ!(0.55)
SLG_Predict 0.55, 60, 0, stA, stY, stZ, 0, 0, stGY, stGZ
ST_Assert SLG_Inside%(stGY, stGZ, 0.55 + 60 / (36 * 60)) = 0, "a ship coasting from the pocket centre mid-rounding is out of the gate a second on"
ST_Assert ST_Near%(SLG_CrossFrames!(30, -0.6), 50, 0.0001), "debris 30 ahead closing at 0.6 a frame crosses in 50 frames"
ST_Assert SLG_CrossFrames!(-1, -0.6) = -1 And SLG_CrossFrames!(30, 0) = -1 And SLG_CrossFrames!(30, 0.2) = -1, "  never, if it has passed or is not closing"
ST_Assert SLG_Hits%(1, 1, 1.5, 2, 1.2) And SLG_Hits%(1, 1, 2, 2, 1.2) = 0, "a crossing within range hits, one further off misses"
ST_Assert SLG_Hits%(0, 0, 1.8, 0, 1.8), "  the edge of the range counts"
ST_Assert ST_LoadWith%("slg_ghosts", "2") = 0, "rejects a switch that is not 0 or 1"
ST_Assert ST_LoadWith%("slg_ghost_count", "0") = 0, "rejects slg_ghost_count=0"
ST_Assert ST_LoadWith%("slg_roll_moon", "1.5") = 0, "rejects slg_roll_moon above 1"
ST_Assert ST_LoadWith%("slg_intercept_r_far", "0.5") = 0, "rejects an intercept ring growing as it closes"
ST_Assert ST_LoadWith%("slg_intercept_secs", "0") = 0, "rejects slg_intercept_secs=0"
stOk = ST_LoadWith%("slg_roll_scenery_only", "0")
ST_Assert stOk <> 0 And slgRollScenery = 0, "every switch can be turned off"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
ST_Assert stOk <> 0, "  and the real ini loads again"

Print ""
Print "--- the exit: from the slingshot back to normal play ---"
Dim stxU As Single, stxK As Single, stxKMax As Single, stxW As Single, stxWMax As Single, stxWMin As Single, stxMono As Integer, stxPrev As Single
Dim stxY As Single, stxV As Single
ST_Assert slgExitFrames = 210 And ST_Near%(slgExitGrace, 2.5, 0.0001) And slgExitCrossFrames = 45, "the shipped exit: 210 frames (3.5 s), a 2.5 s grace before the first wave, the crosshair in over 45 frames"
ST_Assert SLG_ExitU!(0) = 0 And ST_Near%(SLG_ExitU!(105), 0.5, 0.0001) And SLG_ExitU!(210) = 1 And SLG_ExitU!(400) = 1, "u runs 0..1 over slg_exit_frames, held at 1 after"
' the launch: one envelope from the build on the stage through the exit, peaking as the ship comes out
Dim stlC As Single, stlB As Single, stlPrev As Single, stlTurns As Integer, stlRising As Integer, stlPeakC As Single, stlMax As Single
Dim stlF As Long, stlN As Long, stlNerf As Integer, stlLast As Single, stlJump As Single, stlTxt As String
ST_Assert ST_Near%(slgBoostStart, 0.72, 0.0001) And slgBoostPeak = 0 And ST_Near%(slgBoostEnd, 0.55, 0.0001) And ST_Near%(slgBoostHeight, 1, 0.0001), "the shipped launch: builds from 0.72, peaks as the ship comes out (u=0), gone by u=0.55, at full height"
ST_Assert SLG_LaunchC!(0.5, 0, 0.3) = 0.5 And ST_Near%(SLG_LaunchC!(0.5, -1, 0.3), 1.3, 0.00001) And SLG_LaunchC!(1, 0, 0) = SLG_LaunchC!(0.2, -1, 0), "the launch's axis: progress on the stage, 1 + u in the exit, the same at the hand-off"
' frame by frame as the game plays it (the stage's frames, then the exit's from frame 1), normal and --nerf
For stlNerf = 0 To 1
    stlN = CLng(SLG_Secs!(stlNerf) * 60)
    stlTurns = 0 : stlRising = -1 : stlPrev = 0 : stlMax = 0 : stlPeakC = -1 : stlJump = 0
    For stlF = 0 To stlN + slgExitFrames
        If stlF <= stlN Then stlC = SLG_LaunchC!(stlF / stlN, 0, 0) Else stlC = SLG_LaunchC!(1, -1, SLG_ExitU!(stlF - stlN))
        stlB = SLG_Boost!(stlC)
        If stlRising And stlB < stlPrev - 0.000001 Then
            stlRising = 0 : stlTurns = stlTurns + 1
        ElseIf stlRising = 0 And stlB > stlPrev + 0.000001 Then
            stlRising = -1 : stlTurns = stlTurns + 1
        End If
        If stlB > stlMax Then stlMax = stlB : stlPeakC = stlC
        If Abs(stlB - stlPrev) > stlJump Then stlJump = Abs(stlB - stlPrev)
        stlPrev = stlB
    Next stlF
    If stlNerf Then stlTxt = " (--nerf)" Else stlTxt = ""
    ST_Assert stlTurns = 1, "launch" + stlTxt + ": one rise and one fall, no second pulse (" + LTrim$(Str$(stlTurns)) + " turns)"
    ST_Assert ST_Near%(stlMax, slgBoostHeight, 0.0001) And ST_Near%(stlPeakC, 1 + slgBoostPeak, 0.00001), "  peaks at slg_boost_height (" + LTrim$(Str$(stlMax)) + ") on the frame the ship comes out (c=" + LTrim$(Str$(stlPeakC)) + ")"
    ST_Assert stlPrev = 0 And stlJump < 0.06, "  back to nothing by the hand-over, never a jump (largest step" + Str$(stlJump) + ")"
Next stlNerf
ST_Assert SLG_Boost!(slgBoostStart) = 0 And SLG_Boost!(0.5) = 0 And SLG_Boost!(slgRoundB) > 0 And SLG_Boost!(slgRoundB) < SLG_Boost!(0.95), "  nothing before slg_boost_start, still building through the end of the rounding"
ST_Assert SLG_Boost!(1 + slgBoostEnd) = 0 And SLG_Boost!(2) = 0, "  gone by slg_boost_end: the normal starfield"
stOk = ST_LoadWith%("slg_boost_height", "0")
ST_Assert stOk <> 0 And SLG_Boost!(1) = 0 And SLG_BoostShape!(1) = 1, "slg_boost_height=0: no kick or streaks (the redshift and sound still follow the shape)"
ST_Assert ST_LoadWith%("slg_boost_end", "0") = 0, "rejects a launch that ends at its peak"
ST_Assert ST_LoadWith%("slg_boost_start", "1") = 0, "rejects a build starting at the stage's end"
ST_Assert ST_LoadWith%("slg_boost_height", "3") = 0, "rejects slg_boost_height above 2"
ST_Assert ST_LoadWith%("slg_boost_peak", "-0.1") = 0, "rejects a peak before the ship comes out"
' the redshift: with the launch, strongest at its peak
stlMax = 0 : stlRising = -1 : stlTurns = 0 : stlPrev = 0
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
For stI = 0 To 400
    stlC = 0.6 + stI / 400
    stlB = SLG_Redshift!(stlC)
    If stlRising And stlB < stlPrev - 0.000001 Then
        stlRising = 0 : stlTurns = stlTurns + 1
    ElseIf stlRising = 0 And stlB > stlPrev + 0.000001 Then
        stlRising = -1 : stlTurns = stlTurns + 1
    End If
    If stlB > stlMax Then stlMax = stlB
    stlPrev = stlB
Next stI
ST_Assert ST_Near%(slgRedshift, 0.7, 0.0001) And slgRedshiftR = 255 And slgRedshiftG = 70 And slgRedshiftB = 40 And slgRedshiftWash = 40, "the shipped redshift: 0.7 toward (255, 70, 40), a 40 wash"
ST_Assert SLG_Redshift!(0.5) = 0 And SLG_Redshift!(slgBoostStart) = 0 And ST_Near%(SLG_Redshift!(1 + slgBoostPeak), slgRedshift, 0.00001) And SLG_Redshift!(1 + slgBoostEnd) = 0, "redshift: none before the build, slg_redshift at the peak, none once receded"
ST_Assert stlTurns = 1 And ST_Near%(stlMax, slgRedshift, 0.0001), "  builds with the launch and relaxes with it, one peak"
ST_Assert SLG_Redshift!(0.8) > 0 And SLG_Redshift!(0.8) < SLG_Redshift!(0.95) And SLG_Redshift!(1.3) < SLG_Redshift!(1.1), "  rising through the build, falling through the recede"
ST_Assert SLG_RedshiftClr~&(_RGBA32(80, 120, 255, 200), 0) = _RGBA32(80, 120, 255, 200), "redshifted colour: k=0 leaves it alone"
ST_Assert SLG_RedshiftClr~&(_RGB32(255, 255, 255), 1) = _RGB32(255, 70, 40), "  k=1: a white star becomes the redshift colour"
ST_Assert SLG_RedshiftClr~&(_RGB32(128, 128, 128), 1) = _RGB32(128, 35, 20), "  at its own brightness"
stPix = SLG_RedshiftClr~&(_RGBA32(80, 120, 255, 200), 0.5)
ST_Assert _Red32(stPix) > 80 And _Blue32(stPix) < 255 And _Alpha32(stPix) = 200, "  k=0.5: a blue star half way to red, its alpha kept (" + Str$(_Red32(stPix)) + Str$(_Green32(stPix)) + Str$(_Blue32(stPix)) + ")"
ST_Assert ST_LoadWith%("slg_redshift", "2") = 0, "rejects slg_redshift above 1"
ST_Assert ST_LoadWith%("slg_redshift_wash", "300") = 0, "rejects a wash alpha above 255"
' going plaid: a short window from the peak
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
stN = CLng(slgPlaidSecs * 60)
ST_Assert slgPlaid = -1 And slgPlaidSecs >= 0.3 And slgPlaidSecs <= 0.8 And slgPlaidBands = 7, "the shipped plaid: on, for" + Str$(slgPlaidSecs) + " s (" + LTrim$(Str$(stN)) + " frames), 7 bands"
ST_Assert slgPlaidClr(4) = 13673018 And ((slgPlaidClr(1) \ 65536) And 255) = 176 And ((slgPlaidClr(1) \ 256) And 255) = 30 And (slgPlaidClr(1) And 255) = 42, "  colours read as &HRRGGBB"
ST_Assert SLG_PlaidA!(0) = 0 And SLG_PlaidA!(-10) = 0 And SLG_PlaidA!(stN) = 0 And SLG_PlaidA!(stN + 20) = 0, "plaid: nothing before the peak or after its window"
ST_Assert SLG_PlaidA!(1) > 0.2 And SLG_PlaidA!(slgPlaidIn) = 1 And SLG_PlaidA!(stN / 2) = 1, "  snaps in from the peak's first frame, full through its middle"
ST_Assert SLG_PlaidA!(stN - slgPlaidOut / 2) > 0 And SLG_PlaidA!(stN - slgPlaidOut / 2) < 1, "  dissolves over its last slg_plaid_out frames"
ST_Assert SLG_Boost!(1 + slgBoostPeak + stN / slgExitFrames) > 0.5 * slgBoostHeight, "  over by the time the launch has receded halfway (it sits at the peak)"
stOk = ST_LoadWith%("slg_plaid", "0")
ST_Assert stOk <> 0 And slgPlaid = 0 And SLG_PlaidA!(stN / 2) = 0, "slg_plaid=0: no plaid"
ST_Assert ST_LoadWith%("slg_plaid", "2") = 0, "rejects slg_plaid=2"
ST_Assert ST_LoadWith%("slg_plaid_secs", "0") = 0, "rejects slg_plaid_secs=0"
ST_Assert ST_LoadWith%("slg_plaid_in", "25") = 0, "rejects an in and out longer than the plaid"
ST_Assert ST_LoadWith%("slg_plaid_bands", "1") = 0, "rejects a single band"
ST_Assert ST_LoadWith%("slg_plaid_alpha", "300") = 0, "rejects a plaid alpha above 255"
ST_Assert ST_LoadWith%("slg_plaid_clr2", "&H1000000") = 0, "rejects a colour past &HFFFFFF"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
ST_Assert stOk <> 0, "  and the real ini loads again"
' the whip: a snap, one small swing back, settled
stxWMax = -1 : stxWMin = 1
For stI = 0 To 400
    stxW = SLG_Whip!(slgExitWhipEnd * stI / 400)
    If stxW > stxWMax Then stxWMax = stxW : stxU = stI / 400
    If stxW < stxWMin Then stxWMin = stxW
Next stI
ST_Assert SLG_Whip!(0) = 0 And SLG_Whip!(slgExitWhipEnd) = 0 And SLG_Whip!(1) = 0, "whip: none at the start, settled by slg_exit_whip_end"
ST_Assert ST_Near%(stxWMax, 0.61, 0.01) And stxU > 0.1 And stxU < 0.25, "  snaps out to ~0.61 early (w=" + LTrim$(Str$(stxU)) + ")"
ST_Assert stxWMin < -0.05 And stxWMin > -0.15, "  and swings back past centre once, a little (" + LTrim$(Str$(stxWMin)) + ")"
' every step's ease runs 1 -> 0 and is done before the hand-over
ST_Assert SLG_ExitOut!(0, slgExitCamEnd) = 1 And SLG_ExitOut!(slgExitCamEnd, slgExitCamEnd) = 0 And ST_Near%(SLG_ExitOut!(slgExitCamEnd / 2, slgExitCamEnd), 0.5, 0.0001), "an exit ease: 1 at the start, half way at e/2, 0 at e"
ST_Assert SLG_ExitOut!(1, slgExitCamEnd) = 0 And SLG_ExitOut!(1, slgExitHudEnd) = 0 And SLG_ExitOut!(1, slgExitTendrilEnd) = 0, "  roll and lift, the slingshot HUD and the tendrils are all gone at the hand-over"
ST_Assert SLG_MoonOut!(0) = 0 And SLG_MoonOut!(slgMoonOutStart) = 0 And SLG_MoonOut!(slgMoonOutEnd) = 1 And SLG_MoonOut!(1 + slgBoostPeak) = 1 And SLG_MoonOut!(1.5) = 1, "the moon: swung out of frame with the launch, from slg_moon_out_start, gone by the launch's peak (the redshift's top, the plaid)"
ST_Assert slgMoonOutStart > slgRoundB, "  only once the rounding is over (the limb stays a horizon through the closest pass)"
' the exit's coast: the ship moves only by its own decaying velocity, so it never jumps sideways
stxY = 2.5 : stxV = 0.1 : stxMono = -1
For stI = 1 To slgExitFrames
    stxU = stxY : stxW = stxV
    SLG_Coast stxY, stxV, 0.92
    If Abs((stxY - stxU) - stxV) > 0.00001 Or Abs(stxV) > Abs(stxW) Then stxMono = 0
Next stI
ST_Assert stxMono And Abs(stxV) < 0.0001 And stxY > 2.5 And stxY < 2.5 + 0.1 / 0.08 + 0.001, "the exit's coast: each step is the ship's own (decaying) velocity, at rest by the hand-over, never slid back to the centre"
' the card: only once the slingshot HUD is gone, gone again by the hand-over
stxMono = -1
For stI = 0 To 200
    stxU = stI / 200
    If SLG_ExitCard!(stxU) > 0 And SLG_ExitOut!(stxU, slgExitHudEnd) > 0 Then stxMono = 0
Next stI
ST_Assert stxMono, "card: never over the slingshot HUD"
ST_Assert SLG_ExitCard!(slgExitCardIn) = 1 And SLG_ExitCard!((slgExitCardIn + slgExitCardOut) / 2) = 1 And SLG_ExitCard!(1) = 0, "  full from slg_exit_card_in to slg_exit_card_out, gone at the hand-over"
ST_Assert SLG_ExitCross!(slgExitCrossFrames) = 0 And SLG_ExitCross!(0) = 1 And SLG_ExitCross!(slgExitCrossFrames \ 2) > 0.3 And SLG_ExitCross!(slgExitCrossFrames \ 2) < 0.7, "crosshair: from clear at the hand-over to full slg_exit_cross_frames later"
ST_Assert ST_LoadWith%("slg_exit_frames", "1") = 0, "rejects slg_exit_frames=1"
ST_Assert ST_LoadWith%("slg_exit_card_in", "0.1") = 0, "rejects a card that comes in before the slingshot HUD is out"
ST_Assert ST_LoadWith%("slg_exit_card_out", "1") = 0, "rejects a card still full at the hand-over"
ST_Assert ST_LoadWith%("slg_moon_out_end", "1.2") = 0, "rejects a moon still on screen after the launch's peak"
ST_Assert ST_LoadWith%("slg_moon_out_start", "1") = 0, "rejects slg_moon_out_start after slg_moon_out_end"
ST_Assert ST_LoadWith%("slg_exit_cam_end", "0") = 0, "rejects slg_exit_cam_end=0"
ST_Assert ST_LoadWith%("slg_exit_cross_frames", "0") = 0, "rejects slg_exit_cross_frames=0"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
ST_Assert stOk <> 0, "  and the real ini loads again"
' the hand-over frees the moon's surface; the next entry builds the same moon again
PGN_Free
ST_Assert pgnReady = 0 And pgnStage = 0 And UBound(pgnAlb) = 0 And UBound(pgnLit) = 0 And UBound(pgnH) = 0, "PGN_Free: nothing ready, the surface's tables dropped"
ST_Assert PGN_BakeDisc&(8, 1, 1, 1) = 0, "  nothing to draw"
PGN_Begin 356, 800, 1.9
Do While PGN_Step% = 0 : Loop
ST_Assert PGN_Albedo!(1.0, 0.2) = stA1 And PGN_Albedo!(2.5, -0.4) = stA2 And PGN_Albedo!(4.0, 0.7) = stA3, "  built again: the same moon"
Print ""
Print "--- the sound: wind, roar, the release ---"
Dim stsW As Single, stsPrev As Single, stsMono As Integer, stsH0 As Single, stsH1 As Single
ST_Assert ST_Near%(slgSndWind, 0.4, 0.0001) And ST_Near%(slgSndRoar, 0.55, 0.0001) And ST_Near%(slgSndSwell, 0.4, 0.0001) And ST_Near%(slgSndTail, 0.25, 0.0001), "the shipped sound: wind 0.4, roar 0.55, a 0.4 swell to the launch's peak, a 0.25 tail"
ST_Assert SLG_SndNear!(0) = 0 And ST_Near%(SLG_SndNear!(slgRoundB), 1, 0.0001), "closeness: none at the start, full at the closest pass"
ST_Assert ST_Near%(SLG_SndWind!(0), slgSndWindFloor, 0.0001), "wind: a faint floor at the start (" + Str$(SLG_SndWind!(0)) + ")"
ST_Assert SLG_SndWind!(0.2) < 0.3, "  still faint a fifth of the way in (" + Str$(SLG_SndWind!(0.2)) + ")"
stsMono = -1 : stsPrev = -1
For stI = 0 To 170
    stsW = SLG_SndWind!(stI / 200)
    If stsW < stsPrev - 0.0001 Then stsMono = 0
    stsPrev = stsW
Next stI
ST_Assert stsMono, "  only builds up to slg_round_end"
ST_Assert ST_Near%(SLG_SndWind!(slgRoundB), 1, 0.0001) And ST_Near%(SLG_SndWind!(1), 1, 0.0001), "  a roaring rush at slg_round_end, held after (the release shapes it)"
ST_Assert SLG_SndRoar!(0) = 0 And SLG_SndRoar!(1) = 1 And SLG_SndRoar!(0.25) < SLG_SndRoar!(0.5) And SLG_SndRoar!(0.5) < 0.5, "roar: silent with no heat, full at full heat, rising with it"
stsH0 = SLG_Heat!(0.65, 0) : stsH1 = SLG_Heat!(0.65, SLG_PocketR!(0.65))
ST_Assert stsH1 > stsH0 And SLG_SndRoar!(stsH1) > SLG_SndRoar!(stsH0), "  drifting moon-side raises it, as it raises the glow"
ST_Assert SLG_SndRel!(0.5) = 1 And SLG_SndRel!(slgBoostStart) = 1, "release: no change before the launch builds"
stsMono = -1 : stsPrev = 1
For stI = 0 To 200
    stsW = SLG_SndRel!(slgBoostStart + (1 + slgBoostPeak - slgBoostStart) * stI / 201)
    If stsW < stsPrev - 0.000001 Then stsMono = 0
    stsPrev = stsW
Next stI
ST_Assert stsMono And stsPrev > 1 + slgSndSwell * 0.99, "  swells with the launch up to 1 + slg_snd_swell just before its peak (" + LTrim$(Str$(stsPrev)) + ")"
ST_Assert ST_Near%(SLG_SndRel!(1 + slgBoostPeak), slgSndTail, 0.0001), "  cut to slg_snd_tail on the peak"
ST_Assert SLG_SndRel!(1 + slgSndTailEnd) = 0 And SLG_SndRel!(2) = 0 And SLG_SndRel!(1 + slgSndTailEnd / 2) > 0 And SLG_SndRel!(1 + slgSndTailEnd / 2) < slgSndTail, "  the tail eased out through the exit, gone by slg_snd_tail_end"
' the crack and the swell's top on the launch's peak, frame by frame as the game plays it (the
' success frame plays the sound with the exit at u = 0, SLINGSHOT_Success)
stlN = CLng(SLG_Secs!(0) * 60) : stsW = 0 : stlMax = 0 : stlPrev = 0 : stlPeakC = -1 : stlC = 0
For stlF = 0 To stlN + slgExitFrames
    If stlF <= stlN Then stlB = SLG_LaunchC!(stlF / stlN, 0, 0) Else stlB = SLG_LaunchC!(1, -1, SLG_ExitU!(stlF - stlN))
    If SLG_SndCrack%(stlPrev, stlB) Then stsW = stsW + 1 : stlC = stlB
    If SLG_Boost!(stlB) > stlMax Then stlMax = SLG_Boost!(stlB) : stlPeakC = stlB
    stlPrev = stlB
Next stlF
ST_Assert stsW = 1 And stlC = stlPeakC, "the crack: once, on the frame the launch peaks (c=" + LTrim$(Str$(stlC)) + ")"
ST_Assert SLG_SndCrack%(0.9, 0) = 0 And SLG_SndCrack%(0.5, 0.6) = 0 And SLG_SndCrack%(1.1, 1.2) = 0, "  not on a restart, before or after it"
ST_Assert ST_LoadWith%("slg_snd_wind_floor", "1.5") = 0, "rejects slg_snd_wind_floor above 1"
ST_Assert ST_LoadWith%("slg_snd_limb_far", "40") = 0, "rejects slg_snd_limb_far below slg_snd_limb_near"
ST_Assert ST_LoadWith%("slg_snd_wind_hi", "100") = 0, "rejects a wind band whose top is below its bottom"
ST_Assert ST_LoadWith%("slg_snd_smooth_ms", "0") = 0, "rejects slg_snd_smooth_ms=0"
ST_Assert ST_LoadWith%("slg_snd_thr_duck", "2") = 0, "rejects slg_snd_thr_duck above 1"
ST_Assert ST_LoadWith%("slg_snd_roar", "-1") = 0, "rejects a negative roar"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
stOk = SLG_Load%
ST_Assert stOk <> 0, "  and the real ini loads again"
Print ""
Print "--- whole stages, frame by frame ---"
stO = ST_Fly%(1, 0)
stCleanFuel = stFlFuel
ST_Assert stO = SLG_SUCCESS, "a pilot holding the pocket slingshots (frame" + Str$(stFlFrames) + ", lowest gauge" + Str$(stFlMinGauge) + ")"
ST_Assert stFlMinGauge > 0.5, "  without the gauge running low"
ST_Assert stCleanFuel < 34, "  on under a third of a 100 tank (" + LTrim$(Str$(Int(stCleanFuel))) + " fuel), so several loops fit"
ST_Assert stCleanFuel > 6, "  but not for free"
stO = ST_Fly%(2, 0)
ST_Assert stO = SLG_WORMHOLE, "a pilot steering away from the moon is thrown into the wormhole (p=" + LTrim$(Str$(stFlP)) + ")"
ST_Assert stFlFuel < stCleanFuel, "  having burnt less than a full stage"
stO = ST_Fly%(0, 0)
ST_Assert stO = SLG_DIVE, "an unsteered ship (out of fuel) dives into the moon (p=" + LTrim$(Str$(stFlP)) + "): loops end"
stO = ST_Fly%(0, -1)
ST_Assert stO = SLG_SUCCESS And stFlFrames = 300, "--nerf: even unsteered, the slingshot comes at frame 300"

Print ""
Print "Passed:"; stPassed; "  Failed:"; stFailed
If stFailed > 0 Then System 1
System 0
