' powerup_test.bas -- the three power-up kinds (src/gameplay/powerups.bas, #183)
'
' Drives the real module against the real assets/config/powerups.ini: loading it (and
' rejecting broken values), the kind roll's band edges, the grab zone's boundaries, the
' tractor beam's reach, per-chapter fuel amounts (past the end of the list too), shield and
' fuel capped at the gauge, and the score a full gauge pays instead; and how one is drawn (#510):
' its bob, pulse and frame, and a colour no other model uses.
'
' Build: ./tools/buildqb tests/powerup_test.bas
' Run:   builds/powerup_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/powerups.ini':'CFGPOWERUPS'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/models_enemies_v2.e3d':'PTENEMIES'
$EMBED:'assets/models_ships_v2.e3d':'PTSHIPS'
$EMBED:'assets/models.e3d':'PTMODELS'
$EMBED:'assets/models_asteroids_v2.e3d':'PTASTEROIDS'

Sub DBG_Print (pttDbg As String) : End Sub
Sub TELEM_UpgradeBought (ptuItem As String, ptuLevel As Integer, ptuPrice As Long) : End Sub
Sub TELEM_CreditBonus (ptcC As Long, ptcR As Double, ptcP As Long) : End Sub
Sub TELEM_ShipBonus (tsbS As Integer, tsbR As Long, tsbP As Long) : End Sub
Sub TELEM_RunFlag (trfR As String, trfL As Integer) : End Sub

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/gameplay/credits.bas'
'$INCLUDE:'../src/gameplay/upgrades.bas'
'$INCLUDE:'../src/gameplay/powerups.bas'

Dim Shared ptPassed As Integer, ptFailed As Integer

Sub PT_Assert (ptaCond As Integer, ptaName As String)
    If ptaCond Then
        Print "PASS  " + ptaName
        ptPassed = ptPassed + 1
    Else
        Print "FAIL  " + ptaName
        ptFailed = ptFailed + 1
    End If
End Sub

Function PT_Near% (ptnA As Single, ptnB As Single)
    PT_Near% = (Abs(ptnA - ptnB) < 0.0001)
End Function

' Hue in degrees (0..360) and saturation (0..1) of an RGB colour.
Sub PT_Hue (pthR As Single, pthG As Single, pthB As Single, pthHue As Single, pthSat As Single)
    Dim pthMx As Single, pthMn As Single, pthD As Single
    pthMx = pthR : If pthG > pthMx Then pthMx = pthG
    If pthB > pthMx Then pthMx = pthB
    pthMn = pthR : If pthG < pthMn Then pthMn = pthG
    If pthB < pthMn Then pthMn = pthB
    pthD = pthMx - pthMn
    pthHue = 0 : pthSat = 0
    If pthMx <= 0 Or pthD <= 0 Then Exit Sub
    pthSat = pthD / pthMx
    If pthMx = pthR Then
        pthHue = 60 * ((pthG - pthB) / pthD)
    ElseIf pthMx = pthG Then
        pthHue = 60 * ((pthB - pthR) / pthD) + 120
    Else
        pthHue = 60 * ((pthR - pthG) / pthD) + 240
    End If
    If pthHue < 0 Then pthHue = pthHue + 360
End Sub

' The face colour nearest in hue to the power-up colour among the saturated faces of every mesh in
' the model file ptcSrc (power-up meshes skipped). Returns the hue gap in degrees; ptcWho says which.
Function PT_NearestHue! (ptcSrc As String, ptcHue As Single, ptcWho As String)
    Dim ptcRest As String, ptcLn As String, ptcP As Long, ptcObj As String, ptcBest As Single
    Dim ptcW(1 To 8) As String, ptcN As Integer, ptcI As Integer, ptcH As Single, ptcS As Single, ptcGap As Single
    ptcBest = 360 : ptcRest = ptcSrc
    Do While Len(ptcRest) > 0
        ptcP = InStr(ptcRest, Chr$(10))
        If ptcP > 0 Then ptcLn = Left$(ptcRest, ptcP - 1) : ptcRest = Mid$(ptcRest, ptcP + 1) Else ptcLn = ptcRest : ptcRest = ""
        ptcLn = LTrim$(RTrim$(ptcLn))
        If Len(ptcLn) > 0 And Right$(ptcLn, 1) = Chr$(13) Then ptcLn = RTrim$(Left$(ptcLn, Len(ptcLn) - 1))
        If Left$(ptcLn, 2) = "o " Then ptcObj = Mid$(ptcLn, 3)
        If (Left$(ptcLn, 2) = "f " Or Left$(ptcLn, 2) = "q ") And Left$(ptcObj, 4) <> "PUP_" Then
            ptcN = 0
            ptcLn = ptcLn + " "
            Do While Len(ptcLn) > 0 And ptcN < 8
                ptcP = InStr(ptcLn, " ")
                If ptcP > 1 Then ptcN = ptcN + 1 : ptcW(ptcN) = Left$(ptcLn, ptcP - 1)
                ptcLn = Mid$(ptcLn, ptcP + 1)
            Loop
            If ptcN >= 7 Then
                PT_Hue Val(ptcW(ptcN - 2)), Val(ptcW(ptcN - 1)), Val(ptcW(ptcN)), ptcH, ptcS
                If ptcS >= 0.35 Then
                    ptcGap = Abs(ptcH - ptcHue)
                    If ptcGap > 180 Then ptcGap = 360 - ptcGap
                    If ptcGap < ptcBest Then ptcBest = ptcGap : ptcWho = ptcObj + " " + ptcW(ptcN - 2) + "," + ptcW(ptcN - 1) + "," + ptcW(ptcN)
                End If
            End If
        End If
    Loop
    PT_NearestHue! = ptcBest
End Function

' Loads a variant of the real file with one key's value replaced; returns PUP_Load%.
Function PT_LoadWith% (ptlKey As String, ptlVal As String)
    Dim ptlSrc As String, ptlP As Long, ptlQ As Long
    ptlSrc = _EMBEDDED$("CFGPOWERUPS")
    ptlP = InStr(ptlSrc, Chr$(10) + ptlKey + "=")
    If ptlP > 0 Then
        ptlQ = InStr(ptlP + 1, ptlSrc, Chr$(10))
        If ptlQ = 0 Then ptlQ = Len(ptlSrc) + 1
        ptlSrc = Left$(ptlSrc, ptlP) + ptlKey + "=" + ptlVal + Mid$(ptlSrc, ptlQ)
    End If
    cfgPowerups = CFG_Parse$(ptlSrc)
    PT_LoadWith% = PUP_Load%
End Function

Dim ptOk As Integer, ptAmt As Single, ptScore As Long, ptW1 As Single, ptW2 As Single, ptI As Integer

Print "=== powerup_test ==="
Print ""

Print "--- config: the real powerups.ini ---"
cfgPowerups = CFG_Parse$(_EMBEDDED$("CFGPOWERUPS"))
ptOk = PUP_Load%
PT_Assert ptOk <> 0, "powerups.ini loads " + pupLoadErr
PT_Assert PT_Near%(pupChance, 0.15), "pup_chance 0.15"
PT_Assert PT_Near%(pupW(PUP_POINTS), 45) And PT_Near%(pupW(PUP_SHIELD), 40) And PT_Near%(pupW(PUP_FUEL), 15), "weights points 45, shield 40, fuel 15"
PT_Assert pupPoints = 500 And pupShield = 45 And pupOverflow = 250, "points 500, shield 45, overflow 250"
PT_Assert pupFuelCnt = 5, "fuel amounts for 5 chapters"
PT_Assert PT_Near%(pupSpawnX, 45) And PT_Near%(pupSpawnXVar, 10), "spawn 45..55 ahead"
PT_Assert PT_Near%(pupSpreadY, 10) And PT_Near%(pupSpreadZ, 14), "spread y 10, z 14"
PT_Assert PT_Near%(pupSpeed, 0.08) And PT_Near%(pupGrabR, 1.6) And PT_Near%(pupGrabDX, 1.2) And pupMarkerFrames = 90, "speed, grab zone and marker frames"
PT_Assert pupSpawnX + pupSpawnXVar > PUP_TRACTOR_DX_MAX And pupSpawnX <= PUP_TRACTOR_DX_MAX + pupSpawnXVar, "spawns ahead of the tractor's reach, so every one drifts into it"

Print ""
Print "--- config: broken values are rejected ---"
PT_Assert PT_LoadWith%("pup_weights", "45,40") = 0, "two weights: rejected"
PT_Assert PT_LoadWith%("pup_weights", "0,0,0") = 0, "weights adding up to 0: rejected"
PT_Assert PT_LoadWith%("pup_weights", "45,-1,15") = 0, "a negative weight: rejected"
PT_Assert PT_LoadWith%("pup_chance", "1.5") = 0, "chance above 1: rejected"
PT_Assert PT_LoadWith%("pup_fuel", "10,0,6") = 0, "a fuel amount of 0: rejected"
PT_Assert PT_LoadWith%("pup_grab_r", "0") = 0, "grab radius 0: rejected"
PT_Assert PT_LoadWith%("pup_spawn_x", "45") = 0, "spawn x without a variance: rejected"
PT_Assert PT_LoadWith%("pup_spawn_x", "1,10") = 0, "spawning inside the grab zone: rejected"
PT_Assert PT_LoadWith%("pup_look_color", "255,80") = 0, "a look colour without three values: rejected"
PT_Assert PT_LoadWith%("pup_look_color", "255,80,300") = 0, "a look colour value above 255: rejected"
PT_Assert PT_LoadWith%("pup_look_pulse_frames", "0") = 0, "a pulse of 0 frames: rejected"
PT_Assert PT_LoadWith%("pup_look_frame_px", "0") = 0, "a frame 0 pixels thick: rejected"
PT_Assert PT_LoadWith%("pup_look_glow_alpha", "300") = 0, "a glow alpha above 255: rejected"
PT_Assert PT_LoadWith%("pup_look_glow_layers", "0") = 0, "a glow of 0 layers: rejected"
PT_Assert PT_LoadWith%("pup_look_frame_alpha_hi", "300") = 0, "a frame alpha above 255: rejected"
PT_Assert PT_LoadWith%("pup_look_frame_alpha_lo", "200") = 0, "a frame alpha low end above its high end: rejected"
PT_Assert PT_LoadWith%("pup_look_reticle_tint", "1.5") = 0, "a reticle tint above 1: rejected"
cfgPowerups = CFG_Parse$(_EMBEDDED$("CFGPOWERUPS"))
PT_Assert PUP_Load% <> 0, "the real file loads again"

Print ""
Print "--- kind roll: weight band edges (45 / 40 / 15 of 100) ---"
ptW1 = 45 / 100 : ptW2 = 85 / 100
PT_Assert PUP_PickKind%(0) = PUP_POINTS, "roll 0: points"
PT_Assert PUP_PickKind%(ptW1 - 0.001) = PUP_POINTS, "just under 0.45: points"
PT_Assert PUP_PickKind%(ptW1 + 0.001) = PUP_SHIELD, "just over 0.45: shield"
PT_Assert PUP_PickKind%(ptW2 - 0.001) = PUP_SHIELD, "just under 0.85: shield"
PT_Assert PUP_PickKind%(ptW2 + 0.001) = PUP_FUEL, "just over 0.85: fuel"
PT_Assert PUP_PickKind%(0.9999) = PUP_FUEL, "roll near 1: fuel"
PT_Assert PUP_KindName$(PUP_POINTS) = "points" And PUP_KindName$(PUP_SHIELD) = "shield" And PUP_KindName$(PUP_FUEL) = "fuel", "telemetry kind names"
PT_Assert PUP_KindName$(PUP_ONEUP) = "oneup" And PUP_KindOf%("oneup") = PUP_ONEUP And PUP_KindOf%("ONEUP") = PUP_ONEUP, "the 1UP (#378): its name, and --pup oneup"
ptOk = -1
For ptI = 0 To 1000
    If PUP_PickKind%(ptI / 1001) = PUP_ONEUP Then ptOk = 0
Next ptI
PT_Assert ptOk, "  no wave ever rolls a 1UP"

Print ""
Print "--- grab zone: |dx| <= 1.2 and sqrt(dy^2 + dz^2) <= 1.6 ---"
PT_Assert PUP_Grabbed%(0, 0, 0), "dead centre: caught"
PT_Assert PUP_Grabbed%(1.2, 0, 0), "dx 1.2 (edge): caught"
PT_Assert PUP_Grabbed%(1.21, 0, 0) = 0, "dx 1.21: not yet"
PT_Assert PUP_Grabbed%(-1.2, 0, 0), "dx -1.2 (just past the ship): caught"
PT_Assert PUP_Grabbed%(-1.21, 0, 0) = 0, "dx -1.21: gone by"
PT_Assert PUP_Grabbed%(0, 1.6, 0), "1.6 above: caught"
PT_Assert PUP_Grabbed%(0, 0, -1.61) = 0, "1.61 to the side: missed"
PT_Assert PUP_Grabbed%(0.5, 1.1, 1.1), "1.1 up and 1.1 across (1.56): caught"
PT_Assert PUP_Grabbed%(0.5, 1.2, 1.2) = 0, "1.2 up and 1.2 across (1.70): missed"

Print ""
Print "--- tractor reach: dx -2..45, within r across ---"
PT_Assert PUP_InTractor%(10, 3, 4, 10), "10 ahead, 5 across, reach 10: held"
PT_Assert PUP_InTractor%(10, 6, 8, 10), "exactly 10 across: held"
PT_Assert PUP_InTractor%(10, 6, 8.1, 10) = 0, "just beyond 10 across: not held"
PT_Assert PUP_InTractor%(45, 0, 0, 10), "45 ahead (the far edge): held"
PT_Assert PUP_InTractor%(45.01, 0, 0, 10) = 0, "past 45 ahead: not yet"
PT_Assert PUP_InTractor%(-2, 0, 0, 10), "2 behind (the near edge): held"
PT_Assert PUP_InTractor%(-2.01, 0, 0, 10) = 0, "further behind: let go"
PT_Assert PUP_InTractor%(10, 0, 0, 0) = 0, "no tractor fitted: never held"
PT_Assert PUP_InTractor%(10, 10, 14, 18), "level 2 (reach 18) holds a spawn at the lane's corner (10 up, 14 across)"

Print ""
Print "--- amounts per chapter ---"
PT_Assert PT_Near%(PUP_Amount!(PUP_POINTS, 3), 500), "points: 500"
PT_Assert PT_Near%(PUP_Amount!(PUP_SHIELD, 3), 45), "shield: 45"
PT_Assert PT_Near%(PUP_Amount!(PUP_FUEL, 1), 15), "fuel chapter 1: 15"
PT_Assert PT_Near%(PUP_Amount!(PUP_FUEL, 2), 15), "fuel chapter 2: 15"
PT_Assert PT_Near%(PUP_Amount!(PUP_FUEL, 3), 15), "fuel chapter 3: 15"
PT_Assert PT_Near%(PUP_Amount!(PUP_FUEL, 5), 15), "fuel chapter 5: 15"
PT_Assert PT_Near%(PUP_Amount!(PUP_FUEL, 6), 15), "fuel chapter 6 (past the end): the last value, 15"
PT_Assert PT_Near%(PUP_Amount!(PUP_FUEL, 0), 15), "fuel chapter 0 (before the first): the first value"

Print ""
Print "--- applying: caps and overflow ---"
shieldMax = 100 : fuelMax = 100
score = 1000 : stageKills = 3
ptAmt = PUP_Apply!(PUP_POINTS, 1)
PT_Assert PT_Near%(ptAmt, 500) And score = 1500 And pupOverflowPts = 0, "points: +500 score"
PT_Assert stageKills = 3, "points: the stage's kill count doesn't move (#312)"
lives = 50 : score = 0
ptAmt = PUP_Apply!(PUP_SHIELD, 1)
PT_Assert PT_Near%(ptAmt, 45) And lives = 95 And score = 0, "shield 50 -> 95"
lives = 80
ptAmt = PUP_Apply!(PUP_SHIELD, 1)
PT_Assert PT_Near%(ptAmt, 20) And lives = 100 And score = 0 And pupOverflowPts = 0, "shield 80: tops up to 100 (+20), no points"
ptAmt = PUP_Apply!(PUP_SHIELD, 1)
PT_Assert PT_Near%(ptAmt, 0) And lives = 100 And score = 250 And pupOverflowPts = 250, "shield full: +250 score instead"
PT_Assert stageKills = 3, "overflow bonus: the stage's kill count doesn't move (#312)"
fuelLevel = 50 : score = 0
ptAmt = PUP_Apply!(PUP_FUEL, 2)
PT_Assert PT_Near%(ptAmt, 15) And PT_Near%(fuelLevel, 65) And score = 0, "fuel chapter 2: 50 -> 65"
fuelLevel = 97.5
ptAmt = PUP_Apply!(PUP_FUEL, 1)
PT_Assert PT_Near%(ptAmt, 2.5) And PT_Near%(fuelLevel, 100) And pupOverflowPts = 0, "fuel 97.5: tops up to 100 (+2.5)"
fuelLevel = 99.5 : score = 0
ptAmt = PUP_Apply!(PUP_FUEL, 1)
PT_Assert PT_Near%(ptAmt, 0) And PT_Near%(fuelLevel, 99.5) And score = 250 And pupOverflowPts = 250, "fuel under a unit from full counts as full: +250 score"
fuelMax = 160 : fuelLevel = 100 : score = 0
ptAmt = PUP_Apply!(PUP_FUEL, 4)
PT_Assert PT_Near%(ptAmt, 15) And PT_Near%(fuelLevel, 115) And score = 0, "a bigger tank (160) has room: chapter 4 gives 15"
shieldMax = 150 : lives = 100
ptAmt = PUP_Apply!(PUP_SHIELD, 1)
PT_Assert PT_Near%(ptAmt, 45) And lives = 145, "a bigger shield (150) has room: +45"
shipLives = 3 : score = 700 : lives = 60 : fuelLevel = 40
ptAmt = PUP_Apply!(PUP_ONEUP, 2)
PT_Assert ptAmt = 1 And shipLives = 4 And score = 700 And lives = 60 And PT_Near%(fuelLevel, 40) And pupOverflowPts = 0, "1UP: one more ship, nothing else (#378)"
ptAmt = PUP_Apply!(PUP_ONEUP, 2)
PT_Assert shipLives = 5, "  no cap: a second makes 5"

Print ""
Print "--- difficulty levels (#102): chance and amounts ---"
Dim ptdLv As Integer, ptdAll As Integer, ptdOk As Integer
cfgPowerups = CFG_Parse$(_EMBEDDED$("CFGPOWERUPS"))
cfgDifficulty = CFG_Parse$(_EMBEDDED$("CFGDIFFICULTY"))
PT_Assert DLV_Load% <> 0, "difficulty.ini loads " + dlvLoadErr
ptdAll = -1
For ptdLv = 1 To DLV_Count%
    DLV_Use DLV_LevelAt$(ptdLv)
    ptdOk = PUP_Load%
    If ptdOk = 0 Then ptdAll = 0 : Print "  " + pupLoadErr
    If PT_Near%(pupChance, 0.15 * DLV_M!("pup_chance")) = 0 Or PT_Near%(PUP_Amount!(PUP_FUEL, 3), 15 * DLV_M!("pup_fuel")) = 0 Then ptdAll = 0 : Print "  " + DLV_LevelAt$(ptdLv) + ": chance or fuel off"
    If pupShield <> Int(45 * DLV_M!("pup_shield") + 0.501) Or pupPoints <> 500 Or PT_Near%(pupW(PUP_FUEL), 15) = 0 Then ptdAll = 0 : Print "  " + DLV_LevelAt$(ptdLv) + ": shield, points or weights off"
Next ptdLv
PT_Assert ptdAll, "every level: chance x pup_chance, fuel x pup_fuel, shield x pup_shield; points and the mix as they are"
DLV_Use "normal"
ptdOk = PUP_Load% : PT_Assert ptdOk <> 0 And pupChance = 0.15! And pupShield = 45 And PUP_Amount!(PUP_FUEL, 1) = 15, "normal: 0.15, shield 45, fuel 15 as without difficulty.ini"
DLV_Use "easy"
ptdOk = PUP_Load% : PT_Assert ptdOk <> 0 And PT_Near%(pupChance, 0.195) And pupShield = 60 And PT_Near%(PUP_Amount!(PUP_FUEL, 1), 19.95), "easy: 19.5% a wave, shield 60, fuel 19.95"
DLV_Use "hard"
ptdOk = PUP_Load% : PT_Assert ptdOk <> 0 And PT_Near%(pupChance, 0.1275) And pupShield = 41 And PT_Near%(PUP_Amount!(PUP_FUEL, 1), 15), "hard: 12.75% a wave, shield 41, fuel 15"
DLV_Use "normal"
PT_Assert PUP_Load% <> 0, "back to normal"


' ── how a power-up is drawn (#510): a drawn-only bob, a pulse, a frame that never vanishes, and a
' colour no enemy, enemy shot, boss or asteroid uses ──
Print "--- power-up look (#510) ---"
Dim ptlkI As Integer, ptlkT As Single, ptlkB As Single, ptlkMin As Single, ptlkMax As Single, ptlkP As Single
Dim ptlkPMin As Single, ptlkPMax As Single, ptlkOk As Integer
ptlkMin = 1E9 : ptlkMax = -1E9 : ptlkPMin = 1E9 : ptlkPMax = -1E9 : ptlkOk = -1
For ptlkI = 0 To 400
    ptlkT = ptlkI * 0.025
    ptlkB = PUP_Bob!(ptlkT, 1)
    If ptlkB < ptlkMin Then ptlkMin = ptlkB
    If ptlkB > ptlkMax Then ptlkMax = ptlkB
    ptlkP = PUP_Pulse!(ptlkT, 2)
    If ptlkP < ptlkPMin Then ptlkPMin = ptlkP
    If ptlkP > ptlkPMax Then ptlkPMax = ptlkP
    If PUP_Bob!(ptlkT, 3) <> PUP_Bob!(ptlkT, 3) Or PUP_Pulse!(ptlkT, 4) <> PUP_Pulse!(ptlkT, 4) Then ptlkOk = 0
Next ptlkI
PT_Assert ptlkMax <= pupBobAmp + 0.0001 And ptlkMin >= -pupBobAmp - 0.0001 And ptlkMax - ptlkMin > pupBobAmp * 1.8, "the bob swings +/-" + Str$(pupBobAmp) + " units and no further (" + Str$(ptlkMin) + " .." + Str$(ptlkMax) + ")"
PT_Assert pupBobAmp < pupGrabR / 4, "the bob is under a quarter of the grab radius, so the drawn power-up stays inside its catch zone"
PT_Assert ptlkPMin >= 0 And ptlkPMax <= 1 And ptlkPMax - ptlkPMin > 0.95, "the pulse runs the whole 0..1 range (" + Str$(ptlkPMin) + " .." + Str$(ptlkPMax) + ")"
PT_Assert ptlkOk, "bob and pulse are a fixed function of time and slot (no RNG, no clock)"
PT_Assert PUP_Bob!(1, 1) <> PUP_Bob!(1, 2), "power-ups in different slots bob out of step"
PT_Assert PT_Near%(PUP_FrameR!(0, 0.5), pupFrameMin) And PT_Near%(PUP_FrameR!(1, 0.5), pupFrameMin), "a far power-up's frame rests at" + Str$(pupFrameMin) + " pixels, however small the model"
PT_Assert PUP_FrameR!(20, 0) > 20 And PUP_FrameR!(20, 1) > PUP_FrameR!(20, 0.5), "a near power-up's frame is wider than its model and grows with the pulse"
PT_Assert PT_Near%(PUP_FrameR!(20, 1) / PUP_FrameR!(20, 0.5), 1 + pupFrameSwell) And PT_Near%(PUP_FrameR!(20, 0) / PUP_FrameR!(20, 0.5), 1 - pupFrameSwell) And pupFrameSwell >= 0.1 And pupFrameSwell <= 0.15, "the frame swells and shrinks" + Str$(pupFrameSwell * 100) + "% of its size"
PT_Assert pupPulseFrames = 60 And PT_Near%(PUP_Pulse!(1, 1), PUP_Pulse!(1 + pupPulseFrames * PUP_TT_FRAME, 1)) And Abs(PUP_Pulse!(1, 1) - PUP_Pulse!(1 + pupPulseFrames * PUP_TT_FRAME / 2, 1)) > 0.01, "the pulse repeats every 60 frames, 1 s"
PT_Assert pupSpinFrames >= 120 And pupSpinFrames <= 180 And PT_Near%(PUP_FrameAng!(1 + pupSpinFrames * PUP_TT_FRAME, 1) - PUP_FrameAng!(1, 1), 6.2831853), "the frame turns once every 2 to 3 s (" + Str$(pupSpinFrames) + " frames)"
PT_Assert pupBobFrames > 0 And PT_Near%(PUP_Bob!(1, 1), PUP_Bob!(1 + pupBobFrames * PUP_TT_FRAME, 1)), "the bob repeats every pup_look_bob_frames"
PT_Assert pupFramePx >= 2 And pupFramePx <= 3, "the frame is 2 to 3 pixels thick (" + Str$(pupFramePx) + ")"
PT_Assert PUP_Fade!(40) = 1 And PUP_Fade!(pupFadeNear) = 1 And PUP_Fade!(pupFadeNear / 2) > 0.4 And PUP_Fade!(pupFadeNear / 2) < 0.6 And PUP_Fade!(0) = 0 And PUP_Fade!(-1) = 0, "frame and glow at full strength until pup_look_fade_near, then fading to nothing at the ship"
PT_Assert pupFadeNear > 0 And pupFadeNear <= 3, "the fade starts only when the power-up is nearly on the ship (" + Str$(pupFadeNear) + " units)"
PT_Assert pupGlowAlpha >= 30 And pupGlowAlpha <= 60 And pupGlowScale >= 0.8, "the glow is a faint see-through halo (alpha" + Str$(pupGlowAlpha) + " at the middle) at least as big as most of the frame"
Dim ptlkLA As Integer
ptlkLA = PUP_GlowLayerA%(pupGlowAlpha / 255)
PT_Assert Abs(255 * (1 - (1 - ptlkLA / 255) ^ pupGlowLayers) - pupGlowAlpha) <= pupGlowLayers, "the glow's layers stack to pup_look_glow_alpha at the middle"
PT_Assert pupGlowLayers >= 6 And ptlkLA <= 10, "the glow fades to almost nothing at its rim: one layer of alpha" + Str$(ptlkLA)
PT_Assert PUP_GlowLayerA%(0) = 0 And PUP_GlowLayerA%(2) = PUP_GlowLayerA%(0.99), "the glow layer alpha clamps its input to 0..0.99"
PT_Assert pupFrameALo >= 140 And pupFrameAHi <= 190 And pupFrameALo < pupFrameAHi, "the frame is see-through, alpha" + Str$(pupFrameALo) + " to" + Str$(pupFrameAHi) + " with the pulse"
PT_Assert PUP_FrameAlpha%(0, 1) = pupFrameALo And PUP_FrameAlpha%(1, 1) = pupFrameAHi And PUP_FrameAlpha%(1, 0) = 0 And PUP_FrameAlpha%(1, 0.5) = Int(pupFrameAHi / 2), "the frame alpha follows the pulse and the fade"
PT_Assert pupFrameALo > Int(255 * pupRetAlpha), "the frame at its faintest still beats the brightest dimmed reticle"
Dim ptlkRC As _Unsigned Long
ptlkRC = PUP_RetClr~&(_RGBA32(80, 255, 140, 255), 200)
PT_Assert _Alpha32(ptlkRC) = Int(200 * pupRetAlpha) And _Alpha32(ptlkRC) < 200, "the crossing reticle is dimmed by pup_look_reticle_alpha"
PT_Assert Abs(_Green32(ptlkRC) - (255 + (pupAuraG - 255) * pupRetTint)) <= 1 And Abs(_Red32(ptlkRC) - (80 + (pupAuraR - 80) * pupRetTint)) <= 1 And pupRetTint > 0 And pupRetTint < 1, "the reticle keeps a hint of the kind's colour, tinted toward the pink"
PT_Assert PUP_FrameAng!(4, 1) <> PUP_FrameAng!(4, 2) And PT_Near%(PUP_FrameAng!(4, 3), PUP_FrameAng!(4, 3)) And PUP_FrameAng!(4.025, 1) > PUP_FrameAng!(4, 1), "the frame turns with tt, each slot out of step"
PT_Assert PUP_AuraClr~&(300) = _RGBA32(pupAuraR, pupAuraG, pupAuraB, 255) And PUP_AuraClr~&(-5) = _RGBA32(pupAuraR, pupAuraG, pupAuraB, 0), "the aura colour clamps its alpha to 0..255"

Dim ptlkHue As Single, ptlkSat As Single, ptlkGap As Single, ptlkWho As String
PT_Hue pupAuraR, pupAuraG, pupAuraB, ptlkHue, ptlkSat
PT_Assert ptlkSat > 0.6, "the power-up colour is saturated (" + Str$(ptlkSat) + ")"
ptlkGap = PT_NearestHue!(_EMBEDDED$("PTENEMIES"), ptlkHue, ptlkWho)
PT_Assert ptlkGap >= 30, "no enemy colour is within 30 degrees of the power-up hue (nearest:" + Str$(ptlkGap) + " deg, " + ptlkWho + ")"
ptlkGap = PT_NearestHue!(_EMBEDDED$("PTSHIPS"), ptlkHue, ptlkWho)
PT_Assert ptlkGap >= 30, "no player or boss colour is within 30 degrees of it (nearest:" + Str$(ptlkGap) + " deg, " + ptlkWho + ")"
ptlkGap = PT_NearestHue!(_EMBEDDED$("PTMODELS"), ptlkHue, ptlkWho)
PT_Assert ptlkGap >= 30, "no shot, thruster or asteroid colour in models.e3d is within 30 degrees of it (nearest:" + Str$(ptlkGap) + " deg, " + ptlkWho + ")"
ptlkGap = PT_NearestHue!(_EMBEDDED$("PTASTEROIDS"), ptlkHue, ptlkWho)
PT_Assert ptlkGap >= 30, "no asteroid colour is within 30 degrees of it (nearest:" + Str$(ptlkGap) + " deg, " + ptlkWho + ")"
Print ""
Print "passed:" + Str$(ptPassed) + "  failed:" + Str$(ptFailed)
If ptFailed > 0 Then System 1
System 0
