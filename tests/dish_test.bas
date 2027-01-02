' dish_test.bas -- the dishwasher shift (src/gameplay/dishlogic.bas, src/state/cantinalogic.bas, #271)
'
' Plays whole shifts frame by frame with the shipped numbers (assets/config/gigs.ini): the window's
' edges, a wrong button, mashing, an idle shift, the plate count, the same order every run, and never
' two plates in the window. Then plays input scripts through the real input path (ISC_Apply -> held()
' -> CAN_Frame%): keys, stick, d-pad, pad X / A / B, remapped keys, CLOCK OUT?, the in-run menu, the
' payslip and its pay.
'
' Build: ./tools/buildqb tests/dish_test.bas
' Run:   builds/dish_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/gigs.ini':'CFGGIGS'
$EMBED:'assets/payslip_deductions.txt':'SLIPCUTS'
$EMBED:'assets/payslip_smallprint.txt':'SLIPNOTES'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'

Sub DBG_Print (dtDbg As String) : End Sub

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/inputscript.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/sys/gametext.bas'
'$INCLUDE:'../src/sys/menunav.bas'
'$INCLUDE:'../src/state/pauselogic.bas'
'$INCLUDE:'../src/2d/backdrop.bas'
'$INCLUDE:'../src/gameplay/giglogic.bas'
'$INCLUDE:'../src/gameplay/dishlogic.bas'
'$INCLUDE:'../src/gameplay/ridelogic.bas'
'$INCLUDE:'../src/state/venuelogic.bas'
'$INCLUDE:'../src/state/cantinalogic.bas'

Dim Shared dtPassed As Integer, dtFailed As Integer
Dim Shared dtCrowd As Integer, dtOff As Integer   ' DT_Shift: most plates in the window at once; presses that broke one outside it
Dim Shared dtLast As Integer                      ' DT_Play: the last CAN_Frame% result that wasn't CAN_NONE

Const DT_IDLE   = 0
Const DT_PERFECT = 1   ' the right job as soon as the plate is in the window
Const DT_WRONG  = 2
Const DT_MASH   = 3    ' a different job every frame
Const DT_LATE   = 4    ' the right job on the last frame it counts

Sub DT_Assert (dtaCond As Integer, dtaName As String)
    If dtaCond Then
        Print "PASS  " + dtaName
        dtPassed = dtPassed + 1
    Else
        Print "FAIL  " + dtaName
        dtFailed = dtFailed + 1
    End If
End Sub

' A whole shift at a dock, played one way.
Sub DT_Shift (dtsDock As Integer, dtsHow As Integer)
    Dim dtsAct As Integer, dtsEv As Integer, dtsK As Integer, dtsN As Integer, dtsF As Long, dtsX As Single
    dtCrowd = 0 : dtOff = 0
    DISH_Open dtsDock
    Do While dishOver = 0 And dtsF < 20000
        dtsF = dtsF + 1
        dtsAct = 0
        ' where the plate will be once this frame's step has moved the belt
        If dishNext <= dishCount Then
            dtsX = dishFirstX - (dishNext - 1) * dishGap + DISH_Dist#(dishT + 1)
            Select Case dtsHow
                Case DT_PERFECT : If dtsX >= DISH_MID_X - dishWin / 2 And dishT >= 0 Then dtsAct = dishKind(dishNext)
                Case DT_WRONG : If dtsX >= DISH_MID_X - dishWin / 2 And dishT >= 0 Then dtsAct = dishKind(dishNext) Mod 3 + 1
                Case DT_MASH : dtsAct = dtsF Mod 3 + 1
                Case DT_LATE : If dtsX + DISH_Dist#(dishT + 2) - DISH_Dist#(dishT + 1) > DISH_MID_X + dishWin / 2 And dishT >= 0 Then dtsAct = dishKind(dishNext)
            End Select
        End If
        dtsEv = DISH_Step%(dtsAct)
        If dtsEv = DISH_EV_WRONG Or dtsEv = DISH_EV_OK Then
            If Abs(dishAtX(dishNext - 1) - DISH_MID_X) > dishWin / 2 Then dtOff = dtOff + 1
        End If
        dtsN = 0
        For dtsK = 1 To dishCount
            If DISH_InWindow%(dtsK) Then dtsN = dtsN + 1
        Next dtsK
        If dtsN > dtCrowd Then dtCrowd = dtsN
    Loop
End Sub

' A shift whose first plate, a dtoKind one, has its centre at dtoX after the next step.
Sub DT_OneAt (dtoX As Single, dtoKind As Integer)
    DISH_Open 1
    dishT = 0
    dishKind(1) = dtoKind
    dishFirstX = dtoX - DISH_Dist#(1)
End Sub

Sub DT_Script (dtcLines As String)
    Dim dtcP As Integer, dtcQ As Integer, dtcOk As Integer
    ISC_Clear
    iscActive = -1
    For dtcP = 0 To 32767 : held(dtcP) = 0 : Next dtcP
    dtcP = 1
    Do While dtcP <= Len(dtcLines)
        dtcQ = InStr(dtcP, dtcLines, "/")
        If dtcQ = 0 Then dtcQ = Len(dtcLines) + 1
        dtcOk = ISC_ParseLine%(Mid$(dtcLines, dtcP, dtcQ - dtcP))
        If dtcOk = 0 Then Print "bad script line: "; iscError
        dtcP = dtcQ + 1
    Loop
End Sub

' Frames dtpFrom..dtpTo of the script through the real input path; stops when the cantina is left.
Sub DT_Play (dtpFrom As Long, dtpTo As Long)
    Dim dtpF As Long, dtpR As Integer
    dtLast = CAN_NONE
    For dtpF = dtpFrom To dtpTo
        KEY_FrameBegin
        ISC_Apply dtpF, held()
        dtpR = CAN_Frame%
        If dtpR <> CAN_NONE Then dtLast = dtpR
        If dtpR = CAN_OUT Or dtpR = CAN_QUIT Or dtpR = CAN_LEAVE Or dtpR = CAN_AGAIN Then Exit Sub
    Next dtpF
End Sub

' The job a script line gives on its frame 3 (0 = none).
Function DT_Act% (dtkLine As String)
    Dim dtkF As Long
    DT_Script "3 3 " + dtkLine
    For dtkF = 0 To 3
        KEY_FrameBegin
        ISC_Apply dtkF, held()
    Next dtkF
    DT_Act% = CAN_DishAct%
End Function

Dim dtI As Integer, dtJ As Integer, dtOk As Integer, dtOk2 As Integer, dtOk3 As Integer, dtOk4 As Integer, dtN As Integer
Dim dtWas As String, dtNow As String, dtPrev As String, dtRnd As Single, dtFirstX As Single, dtOrders As Integer, dtG As Integer
Dim dtEv As Integer, dtT As Long, dtCounts As Integer, dtHead As Long

Print "=== dish_test ==="
Print ""
cfgDifficulty = CFG_Parse$(_EMBEDDED$("CFGDIFFICULTY"))
cfgGigs = CFG_Parse$(_EMBEDDED$("CFGGIGS"))
DT_Assert DLV_Load% <> 0, "difficulty levels load"
DLV_Use "normal"
DT_Assert GIG_Load% <> 0, "gigs.ini loads (" + gigLoadErr + ")"
GIG_LoadLists _Embedded$("SLIPCUTS"), _Embedded$("SLIPNOTES")
DT_Assert DISH_Load% <> 0, "its dish_* keys load (" + dishLoadErr + ")"
dtG = GIG_Find%("dishes")
dtFirstX = dishFirstX

Print ""
Print "--- the belt ---"
DT_Assert Abs(DISH_Dist#(1000) - 1330) < 0.001 And Abs(DISH_Dist#(2000) - 3180) < 0.001 And Abs(DISH_Dist#(3000) - 5580) < 0.001, "1.33, 1.85 and 2.40 px a frame for 1000 frames each"
DT_Assert DISH_Pace%(999) = 1 And DISH_Pace%(1000) = 2 And DISH_Pace%(2000) = 3 And DISH_Pace%(3000) = 3, "the belt speeds up at frames 1000 and 2000"
DISH_Open 1
dtT = 0 : dtCounts = 0
Do
    dtEv = DISH_Step%(DISH_CRUSTY)
    dtT = dtT + 1
    If dtEv = DISH_EV_COUNT Then dtCounts = dtCounts + 1
Loop While dtEv <> DISH_EV_GO And dtT < 1000
DT_Assert dtCounts = 3 And dtT = dishCountIn And dishBroken = 0 And DISH_X!(1) = dishFirstX, "the count-in: 3, 2, 1, go, with the belt still and presses ignored"

Print ""
Print "--- the window's edges ---"
DT_OneAt 136, DISH_CRUSTY : dtEv = DISH_Step%(DISH_CRUSTY)
DT_Assert dtEv = DISH_EV_OK And dishGood = 1 And dishStreak = 1, "centre at 136: counts"
DT_OneAt 184, DISH_CRUSTY : dtEv = DISH_Step%(DISH_CRUSTY)
DT_Assert dtEv = DISH_EV_OK, "centre at 184: counts"
DT_OneAt 135.9, DISH_CRUSTY : dtEv = DISH_Step%(DISH_CRUSTY)
DT_Assert dtEv = DISH_EV_NONE And dishRes(1) = DISH_WAIT And dishBroken = 0, "centre at 135.9: the press does nothing"
DT_OneAt 135.9, DISH_CRUSTY : dtEv = DISH_Step%(DISH_CLEAN)
DT_Assert dtEv = DISH_EV_NONE And dishRes(1) = DISH_WAIT, "nor does the wrong one there"
DT_OneAt 184.1, DISH_CRUSTY : dtEv = DISH_Step%(DISH_CRUSTY)
DT_Assert dtEv = DISH_EV_LATE And dishBroken = 1 And dishGood = 0, "centre at 184.1: too late, broken"
DT_OneAt 160, DISH_CRUSTY : dtEv = DISH_Step%(0)
DT_Assert dtEv = DISH_EV_NONE And dishRes(1) = DISH_WAIT, "no press at mid-screen: still waiting"

Print ""
Print "--- the three jobs ---"
For dtI = 1 To 3
    For dtJ = 1 To 3
        DT_OneAt 160, dtI
        dtEv = DISH_Step%(dtJ)
        If dtI = dtJ Then
            DT_Assert dtEv = DISH_EV_OK And dishGood = 1 And dishBroken = 0, "job" + Str$(dtJ) + " on a kind" + Str$(dtI) + " plate: done"
        Else
            DT_Assert dtEv = DISH_EV_WRONG And dishGood = 0 And dishBroken = 1 And dishStreak = 0, "job" + Str$(dtJ) + " on a kind" + Str$(dtI) + " plate: broken"
        End If
        dtEv = DISH_Step%(dtI)
        DT_Assert dtEv = DISH_EV_NONE And dishGood + dishBroken = 1, "a second press on it does nothing"
    Next dtJ
Next dtI
dishFirstX = dtFirstX

Print ""
Print "--- whole shifts ---"
dtHead = dishLen
For dtI = 1 To 5
    DT_Shift dtI, DT_PERFECT
    DT_Assert dishGood = dishCount And dishBroken = 0 And dishBest = dishCount, "dock" + Str$(dtI) + ": a perfect shift breaks nothing (" + LTrim$(Str$(dishGood)) + " of" + Str$(dishCount) + ")"
    DT_Assert dtCrowd = 1, "never two plates in the window"
    DT_Shift dtI, DT_LATE
    DT_Assert dishGood = dishCount, "every plate can still be done on its last frame"
    DT_Shift dtI, DT_IDLE
    DT_Assert dishBroken = dishCount And dishGood = 0 And dishT = dtHead, "an idle shift breaks all of them, and still ends"
    DT_Shift dtI, DT_WRONG
    DT_Assert dishBroken = dishCount And dishGood = 0, "so does the wrong button every time"
    DT_Shift dtI, DT_MASH
    DT_Assert dishGood + dishBroken = dishCount And dtOff = 0, "mashing only touches plates in the window"
    DT_Assert dishGood < dishCount * 0.6, "and gets few of them right (" + LTrim$(Str$(dishGood)) + " of" + Str$(dishCount) + ")"
Next dtI
DT_Assert dishCount = 46, "46 plates a shift"
DT_Assert GIG_Pay&(dtG, dishCount, 0) = 75, "an idle shift still pays"

Print ""
Print "--- the order ---"
RNG_Seed 5
dtRnd = RNG!(RNG_FX)
RNG_Seed 5
dtOk = -1 : dtOk2 = -1 : dtOk3 = -1 : dtOk4 = -1
For dtI = 1 To 6
    dtWas = "" : dtNow = ""
    DISH_Open dtI
    For dtJ = 1 To dishCount : dtWas = dtWas + LTrim$(Str$(dishKind(dtJ))) : Next dtJ
    DISH_Open dtI
    For dtJ = 1 To dishCount : dtNow = dtNow + LTrim$(Str$(dishKind(dtJ))) : Next dtJ
    If dtWas <> dtNow Then dtOk = 0
    If InStr(dtWas, "1111") Or InStr(dtWas, "2222") Or InStr(dtWas, "3333") Then dtOk2 = 0
    If InStr(Left$(dtWas, 3), "1") = 0 Or InStr(Left$(dtWas, 3), "2") = 0 Or InStr(Left$(dtWas, 3), "3") = 0 Then dtOk3 = 0
    For dtN = 1 To 3
        dtCounts = 0
        For dtJ = 1 To dishCount
            If dishKind(dtJ) = dtN Then dtCounts = dtCounts + 1
        Next dtJ
        If dtCounts < dishCount \ 6 Then dtOk4 = 0
    Next dtN
    If dtI > 1 Then If dtWas <> dtPrev Then dtOrders = dtOrders + 1
    dtPrev = dtWas
    Print "      dock" + Str$(dtI) + ": " + dtWas
Next dtI
DT_Assert dtOk, "a dock sends the same plates every run"
DT_Assert dtOrders = 5, "docks differ from the one before"
DT_Assert dtOk2, "never four of a kind in a row"
DT_Assert dtOk3, "the first three show one of each"
DT_Assert dtOk4, "every kind turns up at least one time in six"
DT_Assert RNG!(RNG_FX) = dtRnd, "no random stream moved"

Print ""
Print "--- keys and buttons ---"
DT_Assert DT_Act%("LEFT") = DISH_CRUSTY And DT_Act%("DOWN") = DISH_BUBBLY And DT_Act%("RIGHT") = DISH_CLEAN, "arrows: left scrubs, down rinses, right stacks"
DT_Assert DT_Act%("A") = DISH_CRUSTY And DT_Act%("S") = DISH_BUBBLY And DT_Act%("D") = DISH_CLEAN, "A S D"
DT_Assert DT_Act%("PAD_LEFT") = DISH_CRUSTY And DT_Act%("PAD_DOWN") = DISH_BUBBLY And DT_Act%("PAD_RIGHT") = DISH_CLEAN, "the stick"
DT_Assert DT_Act%("PAD_DPAD_LEFT") = DISH_CRUSTY And DT_Act%("PAD_DPAD_DOWN") = DISH_BUBBLY And DT_Act%("PAD_DPAD_RIGHT") = DISH_CLEAN, "the d-pad"
DT_Assert DT_Act%("PAD_X") = DISH_CRUSTY And DT_Act%("PAD_A") = DISH_BUBBLY And DT_Act%("PAD_B") = DISH_CLEAN, "pad X, A and B by where they sit"
DT_Assert DT_Act%("UP") = 0 And DT_Act%("ENTER") = 0 And DT_Act%("FIRE") = 0 And DT_Act%("PAD_Y") = 0, "nothing else does a job"
DT_Assert DT_Act%("LEFT DOWN") = DISH_CRUSTY And DT_Act%("LEFT DOWN RIGHT") = DISH_CRUSTY, "pressed together, only one counts"
padBind(E3D_ACT_ROLL) = 5
DT_Assert DT_Act%("PADBTN5") = DISH_CRUSTY And DT_Act%("PADBTN3") = 0, "a remapped pad button scrubs, its old one doesn't"
E3D_PadDefaults E3D_LAYOUT_XPAD

Print ""
Print "--- CLOCK OUT? ---"
CAN_OpenJob dtG, 1, 0
DT_Script "5 5 L"
DT_Play 0, 40
DT_Assert canAsk <> 0 And canAskSel = 0 And dishT = -dishCountIn + 5, "L opens it on KEEP WORKING and the belt stands still"
CAN_OpenJob dtG, 1, 0
DT_Script "5 5 L/10 10 ENTER"
DT_Play 0, 40
DT_Assert canAsk = 0 And dtLast = CAN_NONE And dishT > -dishCountIn + 5, "ENTER keeps working"
CAN_OpenJob dtG, 1, 0
DT_Script "5 5 PAD_Y/10 10 PAD_B"
DT_Play 0, 40
DT_Assert canAsk = 0 And dtLast = CAN_NONE, "pad Y opens it, pad B closes it"
CAN_OpenJob dtG, 1, 0
DT_Script "5 5 PAD_Y/10 10 PAD_DPAD_DOWN/15 15 PAD_A"
DT_Play 0, 40
DT_Assert dtLast = CAN_OUT And canPay = 0, "the second row clocks out, with no pay"

Print ""
Print "--- the in-run menu ---"
CAN_OpenJob dtG, 1, 0
DT_Script "5 5 ESC"
DT_Play 0, 40
DT_Assert dtLast = CAN_PAUSED And dishT = -dishCountIn + 5, "ESC opens it and the shift waits"
DT_Script "45 45 ENTER"
DT_Play 41, 60
DT_Assert escConfirm = 0 And dishT > -dishCountIn + 5, "CANCEL carries on"
CAN_OpenJob dtG, 1, 0
DT_Script "5 5 PAD_START/10 10 Y"
DT_Play 0, 40
DT_Assert dtLast = CAN_QUIT, "Start opens it too, and Y retreats"
escConfirm = 0

Print ""
Print "--- to the payslip ---"
CAN_OpenJob dtG, 2, 0
DT_Script ""
DT_Play 0, dishCountIn + dishLen + CAN_END_FRAMES + 5
DT_Assert canPhase = CAN_SLIP And canBad = 46 And canTotal = 46 And canPay = 75, "no input at all: the shift ends by itself and pays 75"
DT_Assert CAN_SlipReady% = 0, "the slip fills in line by line"
DT_Script "4000 4000 PAD_A/4020 4020 ENTER/4060 4060 ENTER/4070 4070 ENTER"
DT_Play 4000, 4045
DT_Assert CAN_SlipReady% = 0 And dtLast = CAN_NONE, "a press left over from the job doesn't skip it"
DT_Play 4046, 4065
DT_Assert CAN_SlipReady% <> 0 And dtLast = CAN_NONE, "a later one fills in the rest"
DT_Play 4066, 4075
DT_Assert dtLast = CAN_LEAVE, "and the next one leaves"
CAN_OpenJob dtG, 2, 220
DT_Script "5000 5000 DOWN/5010 5010 ENTER"
DT_Play 0, 5005
DT_Assert canPay = 230 And gigSlipAmt(gigSlipN) = 230, "stranded 220 short, everything broken: 230"
DT_Play 5006, 5020
DT_Assert dtLast = CAN_AGAIN, "the second row takes another shift"

Print ""
Print "=== " + LTrim$(Str$(dtPassed + dtFailed)) + " tests: " + LTrim$(Str$(dtPassed)) + " passed, " + LTrim$(Str$(dtFailed)) + " failed ==="
If dtFailed > 0 Then System 1
System 0
