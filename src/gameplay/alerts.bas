' alerts.bas -- the imminent-impact and shield alerts (#568): when they fire, from plain numbers.
' No rendering, sound or game state here (the game's glue is GS_PLAYING_Alerts in
' state/playing.bas), so tests drive it directly. Tuning: waves.ini alert_*.
'   b = ALR_Below%(v, cap, pct)        -1 when v is at or under pct % of cap (the gauge's own steps)
'   ALR_Step cond, rep, period, armed, cool, fire
'       the shield alerts' trigger, called once a frame. Once (rep 0): fires when cond holds,
'       it is armed and its cooldown has run out, then disarms until cond clears; cooldown is period
'       frames. Repeating (rep -1): fires every period frames while cond holds, the first a full
'       period after cond starts; a shorter period takes effect at once.
'   b = ALR_Blink%(cool, period)       a repeating alert's light: on for the first half of its period
'   ALR_ImpactFrame n, active, fire    n = rocks that will touch the ship within alert_impact_secs
'       (no further input). Fires when n rises, so each rock is warned alert_impact_secs before
'       contact; a rock that joins inside alert_impact_cool of the last warning shares it
'   ALR_ShieldFrame v, cap, active, chirp, alarm
'       chirp 1 / 2 when v crosses down through alert_step_hi / alert_step_lo (one chirp a frame, the
'       lower step's); alarm -1 on each low-shield alarm, faster at or under alert_crit
'   ok = ALR_Load%                     read waves.ini alert_*; 0 + alrLoadErr
' Inactive frames (death, the tutorial, the stage's fade-out) never fire: the impact count
' resets (a rock still coming warns again), the shield steps keep their state and the alarm waits a
' full period again.
' Local variable prefix: alr*

Const ALR_EDGE_FRAMES = 30   ' the screen-edge flash after an impact warning

Dim Shared alrImpactSecs As Single : alrImpactSecs = 1.2
Dim Shared alrImpactCool As Single : alrImpactCool = 0.25
Dim Shared alrStepHi As Single : alrStepHi = 60
Dim Shared alrStepLo As Single : alrStepLo = 30
Dim Shared alrCrit As Single : alrCrit = 15
Dim Shared alrAlarmSecs As Single : alrAlarmSecs = 1.2
Dim Shared alrCritSecs As Single : alrCritSecs = 0.5
Dim Shared alrLoadErr As String

Dim Shared alrImpN As Integer, alrImpCool As Single, alrEdgeT As Integer
Dim Shared alrHiArmed As Integer, alrHiCool As Single, alrLoArmed As Integer, alrLoCool As Single
Dim Shared alrAlmArmed As Integer, alrAlmCool As Single, alrBlink As Integer

Function ALR_Below% (alrbV As Single, alrbCap As Single, alrbPct As Single)
    ALR_Below% = (alrbV * 100 <= alrbCap * alrbPct)
End Function

Sub ALR_Step (alrsCond As Integer, alrsRep As Integer, alrsPeriod As Single, alrsArmed As Integer, alrsCool As Single, alrsFire As Integer)
    alrsFire = 0
    If alrsRep Then
        If alrsCond = 0 Or alrsArmed = 0 Then alrsCool = alrsPeriod
        alrsArmed = -1
        If alrsCond = 0 Then Exit Sub
        If alrsCool > alrsPeriod Then alrsCool = alrsPeriod
        alrsCool = alrsCool - 1
        If alrsCool <= 0 Then alrsFire = -1 : alrsCool = alrsPeriod
    Else
        If alrsCool > 0 Then alrsCool = alrsCool - 1
        If alrsCond = 0 Then alrsArmed = -1 : Exit Sub
        If alrsArmed And alrsCool <= 0 Then alrsFire = -1 : alrsArmed = 0 : alrsCool = alrsPeriod
    End If
End Sub

Function ALR_Blink% (alrkCool As Single, alrkPeriod As Single)
    ALR_Blink% = (alrkCool * 2 > alrkPeriod)
End Function

Sub ALR_ImpactFrame (alriN As Integer, alriActive As Integer, alriFire As Integer)
    alriFire = 0
    If alrImpCool > 0 Then alrImpCool = alrImpCool - 1
    If alriActive = 0 Or alrImpactSecs <= 0 Then
        alrImpN = 0
    Else
        If alriN > alrImpN And alrImpCool <= 0 Then alriFire = -1 : alrImpCool = alrImpactCool * 60
        alrImpN = alriN
    End If
    If alriActive = 0 Then
        alrEdgeT = 0
    ElseIf alriFire Then
        alrEdgeT = ALR_EDGE_FRAMES
    ElseIf alrEdgeT > 0 Then
        alrEdgeT = alrEdgeT - 1
    End If
End Sub

Sub ALR_ShieldFrame (alrhV As Single, alrhCap As Single, alrhActive As Integer, alrhChirp As Integer, alrhAlarm As Integer)
    Dim alrhHi As Integer, alrhLo As Integer, alrhLow As Integer, alrhPer As Single
    alrhChirp = 0
    alrhPer = alrAlarmSecs * 60
    If alrhActive = 0 Then
        ALR_Step 0, -1, alrhPer, alrAlmArmed, alrAlmCool, alrhAlarm
        alrBlink = 0
        Exit Sub
    End If
    ALR_Step ALR_Below%(alrhV, alrhCap, alrStepHi), 0, 0, alrHiArmed, alrHiCool, alrhHi
    alrhLow = ALR_Below%(alrhV, alrhCap, alrStepLo)
    ALR_Step alrhLow, 0, 0, alrLoArmed, alrLoCool, alrhLo
    If alrhLo Then
        alrhChirp = 2
    ElseIf alrhHi Then
        alrhChirp = 1
    End If
    If ALR_Below%(alrhV, alrhCap, alrCrit) Then alrhPer = alrCritSecs * 60
    ALR_Step alrhLow, -1, alrhPer, alrAlmArmed, alrAlmCool, alrhAlarm
    alrBlink = alrhLow And ALR_Blink%(alrAlmCool, alrhPer)
End Sub

' One number from waves.ini; alrnOk turns 0 if it is missing.
Function ALR_Num! (alrnKey As String, alrnOk As Integer)
    Dim alrnS As String
    alrnS = CFG_Get$(cfgWaves, alrnKey)
    If Len(alrnS) = 0 Then alrnOk = 0
    ALR_Num! = Val(alrnS)
End Function

Function ALR_Load%
    Dim alrlOk As Integer
    ALR_Load% = 0
    alrLoadErr = ""
    alrlOk = -1
    alrImpactSecs = ALR_Num!("alert_impact_secs", alrlOk)
    alrImpactCool = ALR_Num!("alert_impact_cool", alrlOk)
    alrStepHi = ALR_Num!("alert_step_hi", alrlOk)
    alrStepLo = ALR_Num!("alert_step_lo", alrlOk)
    alrCrit = ALR_Num!("alert_crit", alrlOk)
    alrAlarmSecs = ALR_Num!("alert_alarm_secs", alrlOk)
    alrCritSecs = ALR_Num!("alert_crit_secs", alrlOk)
    If alrlOk = 0 Then alrLoadErr = "config/waves.ini alert_*: every key needs a value" : Exit Function
    If alrImpactSecs < 0 Or alrImpactCool < 0 Then alrLoadErr = "config/waves.ini alert_impact_secs and alert_impact_cool: 0 or more" : Exit Function
    If alrStepHi >= 100 Or alrStepLo >= alrStepHi Or alrCrit >= alrStepLo Or alrCrit <= 0 Then alrLoadErr = "config/waves.ini alert_step_hi, alert_step_lo, alert_crit: percentages, 100 > step_hi > step_lo > crit > 0" : Exit Function
    If alrAlarmSecs <= 0 Or alrCritSecs <= 0 Or alrCritSecs > alrAlarmSecs Then alrLoadErr = "config/waves.ini alert_alarm_secs and alert_crit_secs: above 0, crit_secs at most alarm_secs" : Exit Function
    ALR_Load% = -1
End Function
