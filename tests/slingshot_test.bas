' slingshot_test.bas -- the slingshot stage's pure logic (src/gameplay/slingshot.bas, #356)
'
' Drives the real module against the real assets/config/slingshot.ini: loading it (and
' rejecting broken values), the pocket path and radius, inside/outside, the gauge's grace,
' drain and refill timing, the outcome rules (dive, wormhole, success, too deep), the fuel
' model, --nerf, and whole stages flown frame by frame: a pilot who holds the pocket succeeds
' with several attempts' worth of fuel in a tank, one who steers outward is thrown into the
' wormhole, and an unsteered ship (out of fuel) is pulled into the moon, which ends a run of loops.
'
' Build: ./tools/buildqb tests/slingshot_test.bas
' Run:   builds/slingshot_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/slingshot.ini':'CFGSLINGSHOT'

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/gameplay/slingshot.bas'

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
ST_Assert SLG_Sling!(0.5) = 0 And SLG_Sling!((slgRoundB - 0.04 + 1) / 2) > 0.99 And SLG_Sling!(1) < 0.001, "slingshot burst after the rounding, gone by the end"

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
