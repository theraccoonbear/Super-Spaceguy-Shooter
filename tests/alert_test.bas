' alert_test.bas -- the impact and shield alerts' pure logic (src/gameplay/alerts.bas, #568)
'
' Drives the real module against the real assets/config/waves.ini (alert_*): loading and rejecting
' broken values, the shield alerts' trigger (once per threat, cooldown, re-arm; repeating at a period that
' can shorten), the impact warning (once per rock entering the window; one joining inside the
' cooldown shares it), the shield steps (a chirp only on the way down, the lower step's
' when one hit crosses both, re-armed by a refill without a chirp on the way up), the low-shield
' alarm (first one a period after the drop, faster when critical) and its blink, and silence while
' inactive.
'
' Build: ./tools/buildqb tests/alert_test.bas
' Run:   builds/alert_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/waves.ini':'CFGWAVES'

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/gameplay/alerts.bas'

Dim Shared atPassed As Integer, atFailed As Integer

Sub AT_Assert (ataCond As Integer, ataName As String)
    If ataCond Then
        Print "PASS  " + ataName
        atPassed = atPassed + 1
    Else
        Print "FAIL  " + ataName
        atFailed = atFailed + 1
    End If
End Sub

' Loads a variant of the real waves.ini with one key's value replaced; returns ALR_Load%.
Function AT_LoadWith% (atlKey As String, atlVal As String)
    Dim atlSrc As String, atlP As Long, atlQ As Long
    atlSrc = _EMBEDDED$("CFGWAVES")
    atlP = InStr(atlSrc, Chr$(10) + atlKey + "=")
    If atlP > 0 Then
        atlQ = InStr(atlP + 1, atlSrc, Chr$(10))
        If atlQ = 0 Then atlQ = Len(atlSrc) + 1
        atlSrc = Left$(atlSrc, atlP) + atlKey + "=" + atlVal + Mid$(atlSrc, atlQ)
    End If
    cfgWaves = CFG_Parse$(atlSrc)
    AT_LoadWith% = ALR_Load%
End Function

' Clears every alert's state, as at the start of a run.
Sub AT_Clear
    alrImpN = 0 : alrImpCool = 0 : alrEdgeT = 0
    alrHiArmed = 0 : alrHiCool = 0 : alrLoArmed = 0 : alrLoCool = 0
    alrAlmArmed = 0 : alrAlmCool = 0 : alrBlink = 0
End Sub

Dim atArmed As Integer, atCool As Single, atFire As Integer, atCnt As Integer, atI As Integer, atAt As String
Dim atChirp As Integer, atAlarm As Integer, atChirps As String, atV As Single

Print "=== alert_test ==="
Print ""

Print "--- config: the real waves.ini alert_* ---"
cfgWaves = CFG_Parse$(_EMBEDDED$("CFGWAVES"))
AT_Assert ALR_Load% <> 0, "waves.ini's alert keys load " + alrLoadErr
AT_Assert alrStepHi = 60 And alrStepLo = 30, "the shield steps are the gauge's 60% and 30%"
AT_Assert alrCrit > 0 And alrCrit < alrStepLo, "critical sits under the low step"
AT_Assert alrImpactSecs >= 1 And alrImpactSecs <= 1.5, "the impact warning is on, 1 to 1.5 s before contact"
AT_Assert alrCritSecs < alrAlarmSecs, "the critical alarm repeats faster than the low one"
AT_Assert AT_LoadWith%("alert_impact_secs", "0") <> 0, "alert_impact_secs=0 is allowed (warning off)"
AT_Assert AT_LoadWith%("alert_impact_secs", "-1") = 0, "rejects a negative impact lead"
AT_Assert AT_LoadWith%("alert_impact_cool", "") = 0, "rejects a missing key"
AT_Assert AT_LoadWith%("alert_step_lo", "70") = 0, "rejects a low step above the high one"
AT_Assert AT_LoadWith%("alert_step_hi", "100") = 0, "rejects a step at 100%"
AT_Assert AT_LoadWith%("alert_crit", "30") = 0, "rejects critical at the low step"
AT_Assert AT_LoadWith%("alert_crit", "0") = 0, "rejects critical at 0"
AT_Assert AT_LoadWith%("alert_alarm_secs", "0") = 0, "rejects an alarm period of 0"
AT_Assert AT_LoadWith%("alert_crit_secs", "2") = 0, "rejects a critical period longer than the low one"
cfgWaves = CFG_Parse$(_EMBEDDED$("CFGWAVES"))
AT_Assert ALR_Load% <> 0, "  and the real ini loads again"
Print ""

Print "--- ALR_Below%: the gauge's steps ---"
AT_Assert ALR_Below%(60, 100, 60) And ALR_Below%(61, 100, 60) = 0, "60 of 100 is at the 60% step, 61 above it"
AT_Assert ALR_Below%(30, 100, 30) And ALR_Below%(31, 100, 30) = 0, "30 of 100 at the 30% step, 31 above"
AT_Assert ALR_Below%(45, 150, 30) And ALR_Below%(46, 150, 30) = 0, "a bigger cap scales the step: 45 of 150 is 30%"
Print ""

Print "--- ALR_Step once: one fire per threat, cooldown, re-arm ---"
atArmed = 0 : atCool = 0 : atAt = ""
For atI = 1 To 10
    ALR_Step (atI >= 3), 0, 20, atArmed, atCool, atFire
    If atFire Then atAt = atAt + Str$(atI)
Next atI
AT_Assert atAt = " 3", "fires on the first frame of a threat, once while it lasts (fired at" + atAt + ")"
atArmed = 0 : atCool = 0 : atAt = ""
For atI = 1 To 10
    ALR_Step (-1), 0, 20, atArmed, atCool, atFire
    If atFire Then atAt = atAt + Str$(atI)
Next atI
AT_Assert atAt = "", "starting disarmed (state cleared mid-threat) it waits for the threat to clear first"
' threats at frames 1-3, 6-8 (inside the 20-frame cooldown), 30-32 (after it)
atArmed = -1 : atCool = 0 : atAt = ""
For atI = 1 To 40
    ALR_Step ((atI >= 1 And atI <= 3) Or (atI >= 6 And atI <= 8) Or (atI >= 30 And atI <= 32)), 0, 20, atArmed, atCool, atFire
    If atFire Then atAt = atAt + Str$(atI)
Next atI
AT_Assert atAt = " 1 30", "a second threat inside the cooldown stays quiet, one after it fires (fired at" + atAt + ")"
' a threat that starts during the cooldown and outlasts it fires when the cooldown ends
atArmed = -1 : atCool = 0 : atAt = ""
For atI = 1 To 40
    ALR_Step ((atI >= 1 And atI <= 2) Or (atI >= 10 And atI <= 35)), 0, 20, atArmed, atCool, atFire
    If atFire Then atAt = atAt + Str$(atI)
Next atI
AT_Assert atAt = " 1 21", "a threat still there when the cooldown ends fires then (fired at" + atAt + ")"
Print ""

Print "--- ALR_Step repeating: a period after it starts, then every period ---"
atArmed = 0 : atCool = 0 : atAt = ""
For atI = 1 To 35
    ALR_Step (atI >= 5), -1, 10, atArmed, atCool, atFire
    If atFire Then atAt = atAt + Str$(atI)
Next atI
AT_Assert atAt = " 14 24 34", "starts at 5, period 10: fires at 14, 24, 34 (fired at" + atAt + ")"
atAt = ""
For atI = 1 To 12
    ALR_Step (-1), -1, 4, atArmed, atCool, atFire
    If atFire Then atAt = atAt + Str$(atI)
Next atI
AT_Assert Left$(atAt, 2) = " 4" And atAt = " 4 8 12", "a shorter period takes effect at once (fired at" + atAt + ")"
ALR_Step 0, -1, 10, atArmed, atCool, atFire
AT_Assert atFire = 0 And atCool = 10, "clearing holds it a full period off"
atArmed = 0 : atCool = 0 : atAt = ""
For atI = 1 To 20
    ALR_Step (-1), -1, 10, atArmed, atCool, atFire
    If atFire Then atAt = atAt + Str$(atI)
Next atI
AT_Assert atAt = " 10 20", "fresh state already in the condition (a stage started low): first a full period in (fired at" + atAt + ")"
Print ""

Print "--- ALR_Blink% ---"
AT_Assert ALR_Blink%(10, 10) And ALR_Blink%(6, 10) And ALR_Blink%(5, 10) = 0 And ALR_Blink%(1, 10) = 0, "lit for the first half of each period"
Print ""

cfgWaves = CFG_Parse$(_EMBEDDED$("CFGWAVES"))
atCnt = ALR_Load%

Print "--- ALR_ImpactFrame: a warning per rock entering the window ---"
AT_Clear
ALR_ImpactFrame 0, -1, atFire
AT_Assert atFire = 0 And alrEdgeT = 0, "no rock within alert_impact_secs of contact: quiet"
ALR_ImpactFrame 1, -1, atFire
AT_Assert atFire And alrEdgeT = ALR_EDGE_FRAMES, "a rock enters the window: it fires and starts the edge flash"
ALR_ImpactFrame 1, -1, atFire
AT_Assert atFire = 0 And alrEdgeT = ALR_EDGE_FRAMES - 1, "the same rock closing: no second warning, the flash fades"
' a second rock enters well after the cooldown, while the first is still coming
For atI = 1 To CInt(alrImpactCool * 60) : ALR_ImpactFrame 1, -1, atFire : Next atI
ALR_ImpactFrame 2, -1, atFire
AT_Assert atFire, "a second rock entering while the first is still in the window gets its own warning"
ALR_ImpactFrame 1, -1, atFire
ALR_ImpactFrame 0, -1, atFire
AT_Assert atFire = 0, "  rocks leaving (hit or dodged): quiet"
' a rock entering inside the cooldown shares the last warning, never fires late
AT_Clear : atAt = ""
For atI = 1 To 60
    If atI >= 10 Then atCnt = 1 Else atCnt = 0
    If atI >= 10 + CInt(alrImpactCool * 60) - 2 Then atCnt = 2
    ALR_ImpactFrame atCnt, -1, atFire
    If atFire Then atAt = atAt + Str$(atI)
Next atI
AT_Assert atAt = " 10", "a rock joining inside the cooldown shares the warning, none late for it (fired at" + atAt + ")"
ALR_ImpactFrame 5, 0, atFire
AT_Assert atFire = 0 And alrEdgeT = 0, "inactive (death, tutorial): quiet, the flash cleared"
For atI = 1 To CInt(alrImpactCool * 60) : ALR_ImpactFrame 0, 0, atFire : Next atI
ALR_ImpactFrame 1, -1, atFire
AT_Assert atFire, "  active again with a rock still coming: it warns again"
AT_Clear
alrImpactSecs = 0
ALR_ImpactFrame 0, -1, atFire
ALR_ImpactFrame 1, -1, atFire
AT_Assert atFire = 0, "alert_impact_secs=0: never fires"
atCnt = ALR_Load%
' dense field: a new on-course rock every 30 frames, each in the window for 20 frames, for 10 s
AT_Clear : atCnt = 0
For atI = 0 To 599
    If (atI Mod 30) < 20 Then atV = 1 Else atV = 0
    ALR_ImpactFrame atV, -1, atFire
    If atFire Then atCnt = atCnt + 1
Next atI
AT_Assert atCnt = 20, "a dense field, a rock every half second: each one warned (" + LTrim$(Str$(atCnt)) + " in 10 s)"
Print ""

Print "--- ALR_ShieldFrame: steps, alarm, blink ---"
AT_Clear
' full, then hits down to 61, 60, 45, 31, 30, 20, 10, then refills to 100 and a hit to 25
Dim atSeq(1 To 12) As Single
atSeq(1) = 100 : atSeq(2) = 100 : atSeq(3) = 61 : atSeq(4) = 60 : atSeq(5) = 45 : atSeq(6) = 31
atSeq(7) = 30 : atSeq(8) = 20 : atSeq(9) = 70 : atSeq(10) = 100 : atSeq(11) = 50 : atSeq(12) = 25
atChirps = ""
For atI = 1 To 12
    ALR_ShieldFrame atSeq(atI), 100, -1, atChirp, atAlarm
    atChirps = atChirps + LTrim$(Str$(atChirp))
Next atI
AT_Assert atChirps = "000100200012", "chirps only crossing down through 60% and 30%, none on the refill, re-armed after (" + atChirps + ")"
AT_Clear
ALR_ShieldFrame 100, 100, -1, atChirp, atAlarm
ALR_ShieldFrame 20, 100, -1, atChirp, atAlarm
AT_Assert atChirp = 2, "one hit through both steps: one chirp, the lower step's"
AT_Clear
ALR_ShieldFrame 10, 100, -1, atChirp, atAlarm
AT_Assert atChirp = 0, "starting below the steps (--shields): no chirp, nothing was crossed"
' the alarm: low (30%) then critical
AT_Clear
ALR_ShieldFrame 100, 100, -1, atChirp, atAlarm
atAt = ""
For atI = 1 To CInt(alrAlarmSecs * 60) * 2
    ALR_ShieldFrame 25, 100, -1, atChirp, atAlarm
    If atAlarm Then atAt = atAt + Str$(atI)
    If atI = 1 Then AT_Assert atChirp = 2 And atAlarm = 0 And alrBlink, "dropping to 25%: the step chirp, no alarm on top of it, the gauge lit"
Next atI
AT_Assert atAt = Str$(CInt(alrAlarmSecs * 60)) + Str$(CInt(alrAlarmSecs * 60) * 2), "low: the alarm a period after the drop, then every period (at" + atAt + ")"
atAt = ""
For atI = 1 To CInt(alrCritSecs * 60) * 2
    ALR_ShieldFrame alrCrit, 100, -1, atChirp, atAlarm
    If atAlarm Then atAt = atAt + Str$(atI)
Next atI
AT_Assert atAt = Str$(CInt(alrCritSecs * 60)) + Str$(CInt(alrCritSecs * 60) * 2), "critical: every alert_crit_secs (at" + atAt + ")"
atCnt = 0
For atI = 1 To CInt(alrCritSecs * 60)
    ALR_ShieldFrame alrCrit, 100, -1, atChirp, atAlarm
    If alrBlink Then atCnt = atCnt + 1
Next atI
AT_Assert atCnt = CInt(alrCritSecs * 60) \ 2, "the gauge blinks: lit half of each alarm period (" + LTrim$(Str$(atCnt)) + " frames)"
ALR_ShieldFrame 31, 100, -1, atChirp, atAlarm
AT_Assert atAlarm = 0 And alrBlink = 0, "above the low step: no alarm, no blink"
' inactive: nothing fires, the steps keep their state, the alarm waits a full period
AT_Clear
ALR_ShieldFrame 100, 100, -1, atChirp, atAlarm
atCnt = 0
For atI = 1 To 200
    ALR_ShieldFrame 10, 100, 0, atChirp, atAlarm
    If atChirp Or atAlarm Or alrBlink Then atCnt = atCnt + 1
Next atI
AT_Assert atCnt = 0, "inactive (respawn, tutorial, fade-out): no chirp, alarm or blink"
ALR_ShieldFrame 10, 100, -1, atChirp, atAlarm
AT_Assert atChirp = 2 And atAlarm = 0, "  active again, still below: the crossing it missed chirps, the alarm waits"
AT_Clear
ALR_ShieldFrame 50, 100, -1, atChirp, atAlarm
ALR_ShieldFrame 50, 100, 0, atChirp, atAlarm
ALR_ShieldFrame 100, 100, -1, atChirp, atAlarm
AT_Assert atChirp = 0, "a new ship (full shields) after a death: no chirp on the way up"
ALR_ShieldFrame 55, 100, -1, atChirp, atAlarm
AT_Assert atChirp = 1, "  and the 60% step is armed again"
Print ""

Print "Passed:" + Str$(atPassed) + "  Failed:" + Str$(atFailed)
If atFailed > 0 Then System 1
System 0
