' powerups.bas -- the three power-up kinds: odds, amounts, grab and tractor tests (#183)
'
' Tuning comes from assets/config/powerups.ini (see the comments there). No rendering, no
' spawning, no object pool here (wave.bas spawns, playing.bas moves, draws and grabs), so
' tests drive it directly:
'   ok = PUP_Load%                    read the tuning (after CFG_Parse$ of powerups.ini); 0 + pupLoadErr
'   k = PUP_PickKind%(r)              kind for a roll r in 0..1, by pup_weights
'   a = PUP_Amount!(kind, chapter)    what a pickup of that kind gives in that chapter
'   g = PUP_Grabbed%(dx, dy, dz)      -1 when a pickup that far from the ship is caught
'   t = PUP_InTractor%(dx, dy, dz, r) -1 when a tractor beam of reach r holds it
'   a = PUP_Apply!(kind, chapter)     gives it: shield / fuel up to the cap, else score.
'                                     PUP_ONEUP: one more ship (shipLives), no cap; returns 1
'                                     Returns the amount applied; pupOverflowPts says what a full
'                                     gauge paid in score instead (0 when it wasn't full)
'   n$ = PUP_KindName$(kind)          "points" / "shield" / "fuel" / "oneup" (telemetry)
'   k = PUP_KindOf%(name$)            the kind for one of those names, 0 for any other
' and the pure parts of how one is drawn (#510; playing.bas draws):
'   y = PUP_Bob!(t, slot)             the drawn-only bob (world units) of the power-up in that slot
'   p = PUP_Pulse!(t, slot)           0..1, the pulse of its glow and frame
'   r = PUP_FrameR!(px, p)            half-width in pixels of the square frame round a model px pixels high
'   a = PUP_FrameAng!(t, slot)        the frame's turn, radians
'   c = PUP_AuraClr~&(alpha)          the colour reserved for power-ups (no enemy, shot or boss uses it)
' Local variable prefix: pup*

Const PUP_POINTS = 1
Const PUP_SHIELD = 2
Const PUP_FUEL   = 3
Const PUP_KINDS  = 3      ' the kinds a wave rolls for (pup_weights)
Const PUP_ONEUP  = 4      ' the extra ship (#378): never rolled; the slingshot's wormhole puts one out every slg_1up_every loops
Const PUP_ALL_KINDS = 4  ' every kind, the 1UP included (--pup, --pup-dev)
Const PUP_MAX_CH = 16
Const PUP_TRACTOR_DX_MIN = -2   ' the tractor beam reaches from just behind the ship...
Const PUP_TRACTOR_DX_MAX = 45   ' ...to this far ahead
Const PUP_CLEAR_SPEED = 0.5     ' a stage's clear-out (waves.ini) pulls power-ups in: units per frame...
Const PUP_CLEAR_PULL  = 0.1     ' ...and this share of the sideways gap per frame, so each is caught

' How a power-up looks apart from its model (#510). Drawing only: the grab, the tractor beam and the
' crossing reticle all use the true position, and nothing here draws from an RNG.
Const PUP_BOB_AMP   = 0.22   ' world units up and down
Const PUP_BOB_RATE  = 2.1    ' radians per unit of tt (tt gains 1.5 a second): one bob every 2 s
Const PUP_PULSE_RATE = 4.2   ' radians per unit of tt (tt gains 0.025 a frame): a pulse every 60 frames, 1 s
Const PUP_FRAME_MIN = 5      ' pixels: the frame's smallest half-width at rest, so a far power-up still reads as one
Const PUP_FRAME_SWELL = 0.12  ' the frame grows and shrinks this share of its size with the pulse
Const PUP_SPIN_RATE = 1.68    ' radians per unit of tt: the frame turns once every 150 frames, 2.5 s
Const PUP_AURA_R = 255       ' hot pink, hue ~320: between the enemies' purples (~280) and their reds (~0)
Const PUP_AURA_G = 80
Const PUP_AURA_B = 200

Dim Shared pupChance As Single, pupW(1 To PUP_KINDS) As Single, pupWTotal As Single
Dim Shared pupPoints As Long, pupShield As Integer, pupOverflow As Long
Dim Shared pupFuel(1 To PUP_MAX_CH) As Single, pupFuelCnt As Integer
Dim Shared pupSpawnX As Single, pupSpawnXVar As Single, pupSpreadY As Single, pupSpreadZ As Single
Dim Shared pupSpeed As Single, pupGrabR As Single, pupGrabDX As Single, pupMarkerFrames As Integer
Dim Shared pupOverflowPts As Long
Dim Shared pupLoadErr As String

Function PUP_Load%
    Dim puplV(1 To PUP_MAX_CH) As String, puplN As Integer, puplI As Integer
    PUP_Load% = 0
    pupLoadErr = ""
    pupChance = Val(CFG_Get$(cfgPowerups, "pup_chance"))
    pupPoints = Val(CFG_Get$(cfgPowerups, "pup_points"))
    pupShield = Val(CFG_Get$(cfgPowerups, "pup_shield"))
    pupOverflow = Val(CFG_Get$(cfgPowerups, "pup_overflow_pts"))
    pupSpreadY = Val(CFG_Get$(cfgPowerups, "pup_spread_y"))
    pupSpreadZ = Val(CFG_Get$(cfgPowerups, "pup_spread_z"))
    pupSpeed = Val(CFG_Get$(cfgPowerups, "pup_speed"))
    pupGrabR = Val(CFG_Get$(cfgPowerups, "pup_grab_r"))
    pupGrabDX = Val(CFG_Get$(cfgPowerups, "pup_grab_dx"))
    pupMarkerFrames = Val(CFG_Get$(cfgPowerups, "pup_marker_frames"))
    pupChance = pupChance * DLV_M!("pup_chance")
    pupShield = DLV_Round&(CLng(pupShield), DLV_M!("pup_shield"))
    If pupChance < 0 Or pupChance > 1 Then pupLoadErr = "config/powerups.ini pup_chance (x the difficulty's pup_chance) must be 0..1" : Exit Function
    If pupPoints <= 0 Or pupShield <= 0 Or pupOverflow < 0 Then pupLoadErr = "config/powerups.ini needs pup_points and pup_shield above 0" : Exit Function
    If pupSpeed <= 0 Or pupGrabR <= 0 Or pupGrabDX <= 0 Then pupLoadErr = "config/powerups.ini needs pup_speed, pup_grab_r and pup_grab_dx above 0" : Exit Function
    If pupMarkerFrames < 0 Then pupLoadErr = "config/powerups.ini pup_marker_frames can't be negative" : Exit Function

    UPG_Split CFG_Get$(cfgPowerups, "pup_weights"), ",", puplV(), puplN
    If puplN <> PUP_KINDS Then pupLoadErr = "config/powerups.ini pup_weights needs 3 values (points, shield, fuel)" : Exit Function
    pupWTotal = 0
    For puplI = 1 To PUP_KINDS
        pupW(puplI) = Val(puplV(puplI))
        If pupW(puplI) < 0 Then pupLoadErr = "config/powerups.ini pup_weights can't be negative" : Exit Function
        pupWTotal = pupWTotal + pupW(puplI)
    Next puplI
    If pupWTotal <= 0 Then pupLoadErr = "config/powerups.ini pup_weights add up to 0" : Exit Function

    UPG_Split CFG_Get$(cfgPowerups, "pup_fuel"), ",", puplV(), pupFuelCnt
    If pupFuelCnt < 1 Then pupLoadErr = "config/powerups.ini has no pup_fuel" : Exit Function
    For puplI = 1 To pupFuelCnt
        pupFuel(puplI) = Val(puplV(puplI))
        If pupFuel(puplI) <= 0 Then pupLoadErr = "config/powerups.ini pup_fuel: every value above 0" : Exit Function
        pupFuel(puplI) = pupFuel(puplI) * DLV_M!("pup_fuel")
    Next puplI

    UPG_Split CFG_Get$(cfgPowerups, "pup_spawn_x"), ",", puplV(), puplN
    If puplN <> 2 Then pupLoadErr = "config/powerups.ini pup_spawn_x needs min,variance" : Exit Function
    pupSpawnX = Val(puplV(1)) : pupSpawnXVar = Val(puplV(2))
    If pupSpawnX <= pupGrabDX Or pupSpawnXVar < 0 Then pupLoadErr = "config/powerups.ini pup_spawn_x must start ahead of the grab zone" : Exit Function
    PUP_Load% = -1
End Function

Function PUP_PickKind% (pupkR As Single)
    Dim pupkT As Single
    pupkT = pupkR * pupWTotal
    If pupkT < pupW(PUP_POINTS) Then
        PUP_PickKind% = PUP_POINTS
    ElseIf pupkT < pupW(PUP_POINTS) + pupW(PUP_SHIELD) Then
        PUP_PickKind% = PUP_SHIELD
    Else
        PUP_PickKind% = PUP_FUEL
    End If
End Function

Function PUP_Amount! (pupaKind As Integer, pupaCh As Integer)
    Dim pupaI As Integer
    Select Case pupaKind
        Case PUP_POINTS : PUP_Amount! = pupPoints
        Case PUP_SHIELD : PUP_Amount! = pupShield
        Case PUP_FUEL
            pupaI = pupaCh
            If pupaI < 1 Then pupaI = 1
            If pupaI > pupFuelCnt Then pupaI = pupFuelCnt
            PUP_Amount! = pupFuel(pupaI)
        Case Else : PUP_Amount! = 0
    End Select
End Function

Function PUP_Grabbed% (pupgDX As Single, pupgDY As Single, pupgDZ As Single)
    PUP_Grabbed% = 0
    If Abs(pupgDX) > pupGrabDX Then Exit Function
    If pupgDY * pupgDY + pupgDZ * pupgDZ > pupGrabR * pupGrabR Then Exit Function
    PUP_Grabbed% = -1
End Function

Function PUP_InTractor% (puptDX As Single, puptDY As Single, puptDZ As Single, puptR As Single)
    PUP_InTractor% = 0
    If puptR <= 0 Then Exit Function
    If puptDX < PUP_TRACTOR_DX_MIN Or puptDX > PUP_TRACTOR_DX_MAX Then Exit Function
    If puptDY * puptDY + puptDZ * puptDZ > puptR * puptR Then Exit Function
    PUP_InTractor% = -1
End Function

' A gauge with less than one unit of room counts as full: the pickup pays pup_overflow_pts.
Function PUP_Apply! (pupyKind As Integer, pupyCh As Integer)
    Dim pupyAmt As Single, pupyRoom As Single
    pupOverflowPts = 0
    pupyAmt = PUP_Amount!(pupyKind, pupyCh)
    Select Case pupyKind
        Case PUP_POINTS
            score = score + pupPoints
            PUP_Apply! = pupPoints
            Exit Function
        Case PUP_SHIELD : pupyRoom = shieldMax - lives
        Case PUP_FUEL : pupyRoom = fuelMax - fuelLevel
        Case PUP_ONEUP
            shipLives = shipLives + 1
            PUP_Apply! = 1
            Exit Function
        Case Else : PUP_Apply! = 0 : Exit Function
    End Select
    If pupyRoom < 1 Then
        score = score + pupOverflow
        pupOverflowPts = pupOverflow
        PUP_Apply! = 0
        Exit Function
    End If
    If pupyAmt > pupyRoom Then pupyAmt = pupyRoom
    If pupyKind = PUP_SHIELD Then
        pupyAmt = Int(pupyAmt)
        lives = lives + pupyAmt
    Else
        fuelLevel = fuelLevel + pupyAmt
    End If
    PUP_Apply! = pupyAmt
End Function

Function PUP_KindOf% (pupoName As String)
    Select Case LCase$(pupoName)
        Case "points" : PUP_KindOf% = PUP_POINTS
        Case "shield" : PUP_KindOf% = PUP_SHIELD
        Case "fuel" : PUP_KindOf% = PUP_FUEL
        Case "oneup" : PUP_KindOf% = PUP_ONEUP
        Case Else : PUP_KindOf% = 0
    End Select
End Function

Function PUP_KindName$ (pupnKind As Integer)
    Select Case pupnKind
        Case PUP_POINTS : PUP_KindName$ = "points"
        Case PUP_SHIELD : PUP_KindName$ = "shield"
        Case PUP_FUEL : PUP_KindName$ = "fuel"
        Case PUP_ONEUP : PUP_KindName$ = "oneup"
        Case Else : PUP_KindName$ = "unknown"
    End Select
End Function

Function PUP_Bob! (pubT As Single, pubSlot As Integer)
    PUP_Bob! = PUP_BOB_AMP * Sin(pubT * PUP_BOB_RATE + pubSlot * 2.1)
End Function

Function PUP_Pulse! (puuT As Single, puuSlot As Integer)
    PUP_Pulse! = 0.5 + 0.5 * Sin(puuT * PUP_PULSE_RATE + puuSlot * 1.3)
End Function

' A little wider than the model (never under PUP_FRAME_MIN pixels at rest), swelling and shrinking
' PUP_FRAME_SWELL with the pulse.
Function PUP_FrameR! (pufPx As Single, pufP As Single)
    Dim pufR As Single
    pufR = pufPx * 1.55
    If pufR < PUP_FRAME_MIN Then pufR = PUP_FRAME_MIN
    PUP_FrameR! = pufR * (1 + PUP_FRAME_SWELL * (2 * pufP - 1))
End Function

Function PUP_AuraClr~& (puaA As Integer)
    Dim puaAl As Integer
    puaAl = puaA
    If puaAl < 0 Then puaAl = 0
    If puaAl > 255 Then puaAl = 255
    PUP_AuraClr~& = _RGBA32(PUP_AURA_R, PUP_AURA_G, PUP_AURA_B, puaAl)
End Function

' The frame's turn, radians: a fixed function of tt (which counts frames) and the slot, so each
' power-up turns out of step with the others.
Function PUP_FrameAng! (pufaT As Single, pufaSlot As Integer)
    PUP_FrameAng! = pufaT * PUP_SPIN_RATE + pufaSlot * 1.7
End Function
