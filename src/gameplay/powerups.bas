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
'   a = PUP_FrameAlpha%(p, fade)      the frame's alpha, pup_look_frame_alpha_lo..hi with the pulse
'   a = PUP_GlowLayerA%(a)            alpha of each of the glow's pup_look_glow_layers discs, so they stack to a (0..1) at the middle
'   c = PUP_AuraClr~&(alpha)          the colour reserved for power-ups (no enemy, shot or boss uses it)
'   f = PUP_Fade!(dx)                 0..1, the strength of the frame and glow of one dx units ahead
'   c = PUP_RetClr~&(kindClr, alpha)  the crossing reticle's colour, tinted toward the pink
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

' How a power-up looks apart from its model (#510): every amount is in powerups.ini (pup_look_*).
' Drawing only: the grab, the tractor beam and the crossing reticle all use the true position, and
' nothing here draws from an RNG.
Const PUP_TT_FRAME = 0.025   ' tt gains this a frame in play (playing.bas)
Dim Shared pupAuraR As Integer, pupAuraG As Integer, pupAuraB As Integer
Dim Shared pupBobAmp As Single, pupBobFrames As Single, pupPulseFrames As Single, pupSpinFrames As Single
Dim Shared pupFrameScale As Single, pupFrameMin As Single, pupFrameSwell As Single, pupFramePx As Single
Dim Shared pupFadeNear As Single, pupGlowScale As Single, pupGlowAlpha As Integer, pupGlowLayers As Integer
Dim Shared pupFrameALo As Integer, pupFrameAHi As Integer
Dim Shared pupRetAlpha As Single, pupRetTint As Single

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

    UPG_Split CFG_Get$(cfgPowerups, "pup_look_color"), ",", puplV(), puplN
    If puplN <> 3 Then pupLoadErr = "config/powerups.ini pup_look_color needs r,g,b" : Exit Function
    pupAuraR = Val(puplV(1)) : pupAuraG = Val(puplV(2)) : pupAuraB = Val(puplV(3))
    If pupAuraR < 0 Or pupAuraR > 255 Or pupAuraG < 0 Or pupAuraG > 255 Or pupAuraB < 0 Or pupAuraB > 255 Then pupLoadErr = "config/powerups.ini pup_look_color: each 0..255" : Exit Function
    pupBobAmp = Val(CFG_Get$(cfgPowerups, "pup_look_bob_amp"))
    pupBobFrames = Val(CFG_Get$(cfgPowerups, "pup_look_bob_frames"))
    pupPulseFrames = Val(CFG_Get$(cfgPowerups, "pup_look_pulse_frames"))
    pupSpinFrames = Val(CFG_Get$(cfgPowerups, "pup_look_spin_frames"))
    pupFrameScale = Val(CFG_Get$(cfgPowerups, "pup_look_frame_scale"))
    pupFrameMin = Val(CFG_Get$(cfgPowerups, "pup_look_frame_min"))
    pupFrameSwell = Val(CFG_Get$(cfgPowerups, "pup_look_frame_swell"))
    pupFramePx = Val(CFG_Get$(cfgPowerups, "pup_look_frame_px"))
    pupFadeNear = Val(CFG_Get$(cfgPowerups, "pup_look_fade_near"))
    pupGlowScale = Val(CFG_Get$(cfgPowerups, "pup_look_glow_scale"))
    pupGlowAlpha = Val(CFG_Get$(cfgPowerups, "pup_look_glow_alpha"))
    pupGlowLayers = Val(CFG_Get$(cfgPowerups, "pup_look_glow_layers"))
    pupFrameALo = Val(CFG_Get$(cfgPowerups, "pup_look_frame_alpha_lo"))
    pupFrameAHi = Val(CFG_Get$(cfgPowerups, "pup_look_frame_alpha_hi"))
    pupRetAlpha = Val(CFG_Get$(cfgPowerups, "pup_look_reticle_alpha"))
    pupRetTint = Val(CFG_Get$(cfgPowerups, "pup_look_reticle_tint"))
    If pupBobAmp < 0 Or pupBobFrames <= 0 Or pupPulseFrames <= 0 Or pupSpinFrames <= 0 Then pupLoadErr = "config/powerups.ini needs pup_look_bob_amp 0 or more and the bob, pulse and spin frames above 0" : Exit Function
    If pupFrameScale <= 0 Or pupFrameMin < 1 Or pupFrameSwell < 0 Or pupFrameSwell >= 1 Or pupFramePx < 1 Or pupFramePx > 8 Then pupLoadErr = "config/powerups.ini pup_look_frame_*: scale above 0, min 1 or more, swell 0..1, px 1..8" : Exit Function
    If pupFadeNear < 0 Or pupGlowScale < 0 Or pupGlowAlpha < 0 Or pupGlowAlpha > 255 Then pupLoadErr = "config/powerups.ini pup_look_fade_near and pup_look_glow_scale 0 or more, pup_look_glow_alpha 0..255" : Exit Function
    If pupRetAlpha < 0 Or pupRetAlpha > 1 Or pupRetTint < 0 Or pupRetTint > 1 Then pupLoadErr = "config/powerups.ini pup_look_reticle_alpha and pup_look_reticle_tint: each 0..1" : Exit Function
    If pupGlowLayers < 1 Or pupGlowLayers > 16 Then pupLoadErr = "config/powerups.ini pup_look_glow_layers: 1..16" : Exit Function
    If pupFrameALo < 0 Or pupFrameAHi > 255 Or pupFrameALo > pupFrameAHi Then pupLoadErr = "config/powerups.ini pup_look_frame_alpha_lo and _hi: 0..255, lo not above hi" : Exit Function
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
    PUP_Bob! = pupBobAmp * Sin(pubT * 6.2831853 / (pupBobFrames * PUP_TT_FRAME) + pubSlot * 2.1)
End Function

Function PUP_Pulse! (puuT As Single, puuSlot As Integer)
    PUP_Pulse! = 0.5 + 0.5 * Sin(puuT * 6.2831853 / (pupPulseFrames * PUP_TT_FRAME) + puuSlot * 1.3)
End Function

' pup_look_frame_scale times the model's height (never under pup_look_frame_min pixels at rest),
' swelling and shrinking pup_look_frame_swell with the pulse.
Function PUP_FrameR! (pufPx As Single, pufP As Single)
    Dim pufR As Single
    pufR = pufPx * pupFrameScale
    If pufR < pupFrameMin Then pufR = pupFrameMin
    PUP_FrameR! = pufR * (1 + pupFrameSwell * (2 * pufP - 1))
End Function

' 0..1, how strongly the frame and glow of a power-up pufdDX units ahead of the ship are drawn:
' full until pup_look_fade_near, then down to nothing as it reaches the ship.
Function PUP_Fade! (pufdDX As Single)
    If pufdDX >= pupFadeNear Then
        PUP_Fade! = 1
    ElseIf pufdDX <= 0 Then
        PUP_Fade! = 0
    Else
        PUP_Fade! = pufdDX / pupFadeNear
    End If
End Function

Function PUP_AuraClr~& (puaA As Integer)
    Dim puaAl As Integer
    puaAl = puaA
    If puaAl < 0 Then puaAl = 0
    If puaAl > 255 Then puaAl = 255
    PUP_AuraClr~& = _RGBA32(pupAuraR, pupAuraG, pupAuraB, puaAl)
End Function

' The crossing reticle's colour: the kind's colour purcK mixed pup_look_reticle_tint of the way to
' the power-up pink, at alpha purcA times pup_look_reticle_alpha, so it hints at the kind without
' outshining the power-up itself.
Function PUP_RetClr~& (purcK As _Unsigned Long, purcA As Integer)
    Dim purcAl As Integer, purcR As Integer, purcG As Integer, purcB As Integer
    purcAl = Int(purcA * pupRetAlpha)
    If purcAl < 0 Then purcAl = 0
    If purcAl > 255 Then purcAl = 255
    purcR = _Red32(purcK) + (pupAuraR - _Red32(purcK)) * pupRetTint
    purcG = _Green32(purcK) + (pupAuraG - _Green32(purcK)) * pupRetTint
    purcB = _Blue32(purcK) + (pupAuraB - _Blue32(purcK)) * pupRetTint
    PUP_RetClr~& = _RGBA32(purcR, purcG, purcB, purcAl)
End Function

' The frame's turn, radians: a fixed function of tt (which counts frames) and the slot, so each
' power-up turns out of step with the others.
Function PUP_FrameAng! (pufaT As Single, pufaSlot As Integer)
    PUP_FrameAng! = pufaT * 6.2831853 / (pupSpinFrames * PUP_TT_FRAME) + pufaSlot * 1.7
End Function

' The frame's alpha: pup_look_frame_alpha_lo at the pulse's trough, _hi at its peak, times the fade.
Function PUP_FrameAlpha% (pufaP As Single, pufaFade As Single)
    PUP_FrameAlpha% = Int((pupFrameALo + (pupFrameAHi - pupFrameALo) * pufaP) * pufaFade)
End Function

' The glow is pup_look_glow_layers nested discs, each smaller than the last, so it is pugA (0..1)
' at the middle and one faint layer at the rim. This is each disc's alpha (0..255).
Function PUP_GlowLayerA% (pugA As Single)
    Dim pugAl As Single
    pugAl = pugA
    If pugAl < 0 Then pugAl = 0
    If pugAl > 0.99 Then pugAl = 0.99
    PUP_GlowLayerA% = Int(255 * (1 - (1 - pugAl) ^ (1 / pupGlowLayers)) + 0.5)
End Function
