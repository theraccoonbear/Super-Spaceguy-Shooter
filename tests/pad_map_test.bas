' pad_map_test.bas -- real controllers' recorded raw input -> game actions (src/3d/input.bas)
'
' Loads every fixture in tests/input/pads/ (recorded with tools/padrecord.bas), sets the
' raw pad state from each control's row and runs E3D_PadMap, the same code the game runs
' on a real pad, then checks exactly the expected held() slots are down. A control the
' mapping drops (the d-pad, before #223) fails here by fixture and control name.
' Also: E3D_CtrlPick% on real _DEVICE$ strings, and the late-plug rescan decision.
'
' Build: ./tools/buildqb tests/pad_map_test.bas
' Run:   ./tests/pad_map_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/3d/input.bas'

Dim Shared pmPassed As Integer, pmFailed As Integer
Dim Shared pmHeld(0 To 32767) As Integer

Sub PM_Assert (pmaCond As Integer, pmaName As String)
    If pmaCond Then
        Print "PASS  " + pmaName
        pmPassed = pmPassed + 1
    Else
        Print "FAIL  " + pmaName
        pmFailed = pmFailed + 1
    End If
End Sub

Function PM_SlotName$ (pmsSlot As Long)
    Select Case pmsSlot
        Case E3D_KEY_UP : PM_SlotName$ = "UP"
        Case E3D_KEY_DOWN : PM_SlotName$ = "DOWN"
        Case E3D_KEY_LEFT : PM_SlotName$ = "LEFT"
        Case E3D_KEY_RIGHT : PM_SlotName$ = "RIGHT"
        Case E3D_KEY_SPACE : PM_SlotName$ = "SPACE"
        Case E3D_KEY_ESCAPE : PM_SlotName$ = "ESCAPE"
        Case E3D_KEY_TAB : PM_SlotName$ = "TAB"
        Case E3D_KEY_PAD_A : PM_SlotName$ = "PAD_A"
        Case E3D_KEY_PAD_B : PM_SlotName$ = "PAD_B"
        Case E3D_KEY_PAD_X : PM_SlotName$ = "PAD_X"
        Case E3D_KEY_PAD_Y : PM_SlotName$ = "PAD_Y"
        Case E3D_KEY_PAD_START : PM_SlotName$ = "PAD_START"
        Case E3D_KEY_PAD_SELECT : PM_SlotName$ = "PAD_SELECT"
        Case Else : PM_SlotName$ = "slot" + LTrim$(Str$(pmsSlot))
    End Select
End Function

' The held() slots a control must press, as " slot slot ... " ("" for none).
Function PM_Expected$ (pmeCtl As String)
    Dim pmeS As String
    Select Case pmeCtl
        Case "STICK_UP", "DPAD_UP" : pmeS = Str$(E3D_KEY_UP)
        Case "STICK_DOWN", "DPAD_DOWN" : pmeS = Str$(E3D_KEY_DOWN)
        Case "STICK_LEFT", "DPAD_LEFT" : pmeS = Str$(E3D_KEY_LEFT)
        Case "STICK_RIGHT", "DPAD_RIGHT" : pmeS = Str$(E3D_KEY_RIGHT)
        Case "A" : pmeS = Str$(E3D_KEY_SPACE) + Str$(E3D_KEY_PAD_A)
        Case "B" : pmeS = Str$(E3D_KEY_SPACE) + Str$(E3D_KEY_PAD_B)
        Case "X" : pmeS = Str$(E3D_KEY_PAD_X)
        Case "Y" : pmeS = Str$(E3D_KEY_PAD_Y)
        Case "START" : pmeS = Str$(E3D_KEY_ESCAPE) + Str$(E3D_KEY_PAD_START)
        Case "BACK" : pmeS = Str$(E3D_KEY_TAB) + Str$(E3D_KEY_PAD_SELECT)
        Case "IDLE" : pmeS = ""
        Case Else : pmeS = "?"
    End Select
    If pmeS <> "" And pmeS <> "?" Then pmeS = pmeS + " "
    PM_Expected$ = pmeS
End Function

Function PM_Controls$
    PM_Controls$ = " IDLE STICK_UP STICK_DOWN STICK_LEFT STICK_RIGHT DPAD_UP DPAD_DOWN DPAD_LEFT DPAD_RIGHT A B X Y START BACK "
End Function

' Sets the raw pad state from one fixture row's btn= and axes= fields; returns the
' number of axis values found (-1 if a button number is out of range).
Function PM_SetRaw% (pmrBtns As String, pmrAxes As String)
    Dim pmrI As Integer, pmrP As Integer, pmrT As String, pmrN As Integer, pmrS As String
    For pmrI = 1 To E3D_PAD_MAX_AXES : padRawAxis(pmrI) = 0 : Next pmrI
    For pmrI = 1 To E3D_PAD_MAX_BTNS : padRawBtn(pmrI) = 0 : Next pmrI
    pmrS = pmrBtns + ","
    Do While Len(pmrS) > 0
        pmrP = InStr(pmrS, ",")
        pmrT = LTrim$(RTrim$(Left$(pmrS, pmrP - 1)))
        pmrS = Mid$(pmrS, pmrP + 1)
        If pmrT <> "" Then
            If Val(pmrT) < 1 Or Val(pmrT) > E3D_PAD_MAX_BTNS Then PM_SetRaw% = -1 : Exit Function
            padRawBtn(Val(pmrT)) = 1
        End If
    Loop
    pmrS = LTrim$(RTrim$(pmrAxes)) + " "
    pmrN = 0
    Do While Len(LTrim$(pmrS)) > 0
        pmrS = LTrim$(pmrS)
        pmrP = InStr(pmrS, " ")
        pmrT = Left$(pmrS, pmrP - 1)
        pmrS = Mid$(pmrS, pmrP + 1)
        pmrN = pmrN + 1
        If pmrN <= E3D_PAD_MAX_AXES Then padRawAxis(pmrN) = Val(pmrT)
    Loop
    PM_SetRaw% = pmrN
End Function

' " slot slot ... " for every held() slot that is down ("" for none).
Function PM_Pressed$
    Dim pmpI As Long, pmpS As String
    For pmpI = 0 To 32767
        If pmHeld(pmpI) <> 0 Then pmpS = pmpS + Str$(pmpI)
    Next pmpI
    If pmpS <> "" Then pmpS = pmpS + " "
    PM_Pressed$ = pmpS
End Function

' "UP, SPACE" for a " slot slot " list.
Function PM_Names$ (pmnList As String)
    Dim pmnS As String, pmnT As String, pmnP As Integer, pmnOut As String
    pmnS = LTrim$(pmnList)
    Do While Len(pmnS) > 0
        pmnP = InStr(pmnS, " ")
        pmnT = Left$(pmnS, pmnP - 1)
        pmnS = LTrim$(Mid$(pmnS, pmnP + 1))
        If pmnOut <> "" Then pmnOut = pmnOut + ", "
        pmnOut = pmnOut + PM_SlotName$(Val(pmnT))
    Loop
    PM_Names$ = pmnOut
End Function

' Checks every control row of one fixture file, then its header and device string.
Sub PM_RunFixture (pmfPath As String, pmfFile As String)
    Dim pmfH As Integer, pmfLine As String, pmfName As String, pmfDevice As String
    Dim pmfAxes As Integer, pmfBtnCount As Integer, pmfSeen As String, pmfCtl As String
    Dim pmfBP As Integer, pmfAP As Integer, pmfN As Integer, pmfI As Long
    Dim pmfWant As String, pmfGot As String, pmfP As Integer, pmfTok As String, pmfRest As String
    Dim pmfMissing As String, pmfExtra As String, pmfMsg As String
    Dim pmfSel As Integer

    pmfName = pmfFile
    pmfSel = 0
    pmfH = FreeFile
    Open pmfPath For Input As #pmfH
    Do While Not EOF(pmfH)
        Line Input #pmfH, pmfLine
        pmfP = InStr(pmfLine, Chr$(13))
        If pmfP > 0 Then pmfLine = Left$(pmfLine, pmfP - 1)
        pmfLine = LTrim$(RTrim$(pmfLine))
        If pmfLine = "" Or Left$(pmfLine, 1) = "#" Then _Continue
        pmfP = InStr(pmfLine, " ")
        If pmfP = 0 Then pmfP = Len(pmfLine) + 1
        pmfCtl = Left$(pmfLine, pmfP - 1)
        pmfRest = LTrim$(Mid$(pmfLine, pmfP + 1))
        Select Case pmfCtl
            Case "NAME" : pmfName = pmfRest
            Case "DEVICE" : pmfDevice = pmfRest
            Case "BUTTONS" : pmfBtnCount = Val(pmfRest)
            Case "AXES" : pmfAxes = Val(pmfRest)
            Case Else
                If InStr(PM_Controls$, " " + pmfCtl + " ") = 0 Then
                    PM_Assert 0, pmfName + ": unknown control " + pmfCtl
                    _Continue
                End If
                pmfSeen = pmfSeen + " " + pmfCtl + " "
                pmfBP = InStr(pmfLine, " btn=")
                pmfAP = InStr(pmfLine, " axes=")
                If pmfBP = 0 Or pmfAP < pmfBP Then
                    PM_Assert 0, pmfName + ": " + pmfCtl + " row needs btn= then axes="
                    _Continue
                End If
                ' the pad's built-in layout, chosen from its name and counts as the game does
                If pmfSel = 0 Then padSavedN = 0 : E3D_PadSelect E3D_PadNameOf$(pmfDevice), pmfBtnCount, pmfAxes : pmfSel = -1
                pmfN = PM_SetRaw%(Mid$(pmfLine, pmfBP + 5, pmfAP - pmfBP - 5), Mid$(pmfLine, pmfAP + 6))
                If pmfN <> pmfAxes Then
                    PM_Assert 0, pmfName + ": " + pmfCtl + " has" + Str$(pmfN) + " axis values, header says" + Str$(pmfAxes)
                    _Continue
                End If
                For pmfI = 0 To 32767 : pmHeld(pmfI) = 0 : Next pmfI
                E3D_PadMap pmHeld()
                pmfWant = PM_Expected$(pmfCtl)
                pmfGot = PM_Pressed$
                pmfMissing = "" : pmfExtra = ""
                pmfRest = LTrim$(pmfWant)
                Do While Len(pmfRest) > 0
                    pmfP = InStr(pmfRest, " ")
                    pmfTok = Left$(pmfRest, pmfP - 1)
                    pmfRest = LTrim$(Mid$(pmfRest, pmfP + 1))
                    If InStr(pmfGot, " " + pmfTok + " ") = 0 Then pmfMissing = pmfMissing + " " + pmfTok
                Loop
                pmfRest = LTrim$(pmfGot)
                Do While Len(pmfRest) > 0
                    pmfP = InStr(pmfRest, " ")
                    pmfTok = Left$(pmfRest, pmfP - 1)
                    pmfRest = LTrim$(Mid$(pmfRest, pmfP + 1))
                    If InStr(pmfWant, " " + pmfTok + " ") = 0 Then pmfExtra = pmfExtra + " " + pmfTok
                Loop
                If pmfGot = "" And pmfWant <> "" Then
                    pmfMsg = pmfName + ": " + pmfCtl + " produced nothing (want " + PM_Names$(pmfWant) + ")"
                ElseIf pmfMissing <> "" Or pmfExtra <> "" Then
                    pmfMsg = pmfName + ": " + pmfCtl + " produced " + PM_Names$(pmfGot)
                    pmfMsg = pmfMsg + " (want "
                    If pmfWant = "" Then pmfMsg = pmfMsg + "nothing)" Else pmfMsg = pmfMsg + PM_Names$(pmfWant) + ")"
                ElseIf pmfWant = "" Then
                    pmfMsg = pmfName + ": " + pmfCtl + " -> nothing"
                Else
                    pmfMsg = pmfName + ": " + pmfCtl + " -> " + PM_Names$(pmfGot)
                End If
                PM_Assert pmfMissing = "" And pmfExtra = "", pmfMsg
        End Select
    Loop
    Close #pmfH

    PM_Assert pmfAxes >= 1 And pmfAxes <= E3D_PAD_MAX_AXES, pmfName + ": AXES header (" + LTrim$(Str$(pmfAxes)) + ") in 1.." + LTrim$(Str$(E3D_PAD_MAX_AXES))
    PM_Assert pmfBtnCount >= 1 And pmfBtnCount <= E3D_PAD_MAX_BTNS, pmfName + ": BUTTONS header (" + LTrim$(Str$(pmfBtnCount)) + ") in 1.." + LTrim$(Str$(E3D_PAD_MAX_BTNS))
    pmfRest = LTrim$(PM_Controls$)
    pmfMissing = ""
    Do While Len(pmfRest) > 0
        pmfP = InStr(pmfRest, " ")
        pmfTok = Left$(pmfRest, pmfP - 1)
        pmfRest = LTrim$(Mid$(pmfRest, pmfP + 1))
        If InStr(pmfSeen, " " + pmfTok + " ") = 0 Then pmfMissing = pmfMissing + " " + pmfTok
    Loop
    PM_Assert pmfMissing = "", pmfName + ": has a row for every control" + pmfMissing

    ' the recorded _DEVICE$ string must be picked as the pad, after the keyboard and mouse
    ReDim pmfNames(1 To 3) As String
    pmfNames(1) = "[KEYBOARD][BUTTON]" : pmfNames(2) = "[MOUSE][BUTTON][AXIS][WHEEL]" : pmfNames(3) = pmfDevice
    pmfN = E3D_CtrlPick%(pmfNames(), 3)
    PM_Assert pmfN = 3, pmfName + ": its DEVICE string is picked as a gamepad"
End Sub

' The held() slots pressed by raw buttons pmoBtns and axes pmoAxes on the current pad, by name.
Function PM_Of$ (pmoBtns As String, pmoAxes As String)
    Dim pmoI As Long
    pmoI = PM_SetRaw%(pmoBtns, pmoAxes)
    For pmoI = 0 To 32767 : pmHeld(pmoI) = 0 : Next pmoI
    E3D_PadMap pmHeld()
    PM_Of$ = PM_Names$(PM_Pressed$)
End Function

Sub PM_Is (pmiGot As String, pmiWant As String, pmiName As String)
    PM_Assert pmiGot = pmiWant, pmiName + " (" + pmiGot + ")"
End Sub

' The names of buttons 1 to pmbN of the current pad.
Function PM_BtnNames$ (pmbN As Integer)
    Dim pmbI As Integer, pmbS As String
    For pmbI = 1 To pmbN
        pmbS = pmbS + E3D_PadBtnName$(pmbI, ctrlLayout) + " "
    Next pmbI
    PM_BtnNames$ = RTrim$(pmbS)
End Function

Print "=== pad_map_test ==="
Print ""

' ---- fixtures ----
Dim pmDir As String, pmF As String, pmCount As Integer, pmExe As String, pmSlash As Integer, pmI As Integer
If _DirExists("tests/input/pads") Then
    pmDir = "tests/input/pads/"
ElseIf _DirExists("input/pads") Then
    pmDir = "input/pads/"
Else
    pmExe = Command$(0)
    For pmI = 1 To Len(pmExe)
        If Mid$(pmExe, pmI, 1) = "/" Or Mid$(pmExe, pmI, 1) = "\" Then pmSlash = pmI
    Next pmI
    pmDir = Left$(pmExe, pmSlash) + "input/pads/"
End If
Print "--- fixtures in " + pmDir + " ---"
ReDim pmFiles(1 To 64) As String
pmF = _Files$(pmDir + "*.txt")
Do While pmF <> "" And pmCount < 64
    If Right$(pmF, 1) <> "/" And Right$(pmF, 1) <> "\" Then
        pmCount = pmCount + 1
        pmFiles(pmCount) = pmF
    End If
    pmF = _Files$
Loop
PM_Assert pmCount > 0, "found at least one fixture (" + LTrim$(Str$(pmCount)) + ")"
For pmI = 1 To pmCount
    PM_RunFixture pmDir + pmFiles(pmI), pmFiles(pmI)
Next pmI

' ---- device selection from real _DEVICE$ strings ----
Print ""
Print "--- E3D_CtrlPick% ---"
Dim pmKbd As String, pmMouse As String, pmPad As String, pmPad2 As String, pmPick As Integer
pmKbd = "[KEYBOARD][BUTTON]"
pmMouse = "[MOUSE][BUTTON][AXIS][WHEEL]"
pmPad = "[CONTROLLER][[NAME][Microsoft X-Box 360 pad]][BUTTON][AXIS]"
pmPad2 = "[CONTROLLER][[NAME][Sony Interactive Entertainment Wireless Controller]][BUTTON][AXIS]"
ReDim pmNames(1 To 4) As String
pmNames(1) = pmKbd : pmNames(2) = pmMouse
pmPick = E3D_CtrlPick%(pmNames(), 2)
PM_Assert pmPick = 0, "keyboard + mouse only -> 0 (keyboard-only)"
pmNames(3) = pmPad
pmPick = E3D_CtrlPick%(pmNames(), 3)
PM_Assert pmPick = 3, "keyboard, mouse, pad -> the pad (3)"
pmNames(3) = pmPad + "[DISCONNECTED]"
pmPick = E3D_CtrlPick%(pmNames(), 3)
PM_Assert pmPick = 0, "pad marked [DISCONNECTED] -> 0"
pmNames(3) = pmPad : pmNames(4) = pmPad2
pmPick = E3D_CtrlPick%(pmNames(), 4)
PM_Assert pmPick = 4, "two pads -> the last one (4)"
pmNames(4) = pmPad2 + "[DISCONNECTED]"
pmPick = E3D_CtrlPick%(pmNames(), 4)
PM_Assert pmPick = 3, "two pads, the last unplugged -> the connected one (3)"
pmNames(3) = "[GAMEPAD][BUTTON][AXIS]"
pmPick = E3D_CtrlPick%(pmNames(), 3)
PM_Assert pmPick = 3, "[GAMEPAD] counts as a pad"
pmNames(3) = "[JOYSTICK][BUTTON][AXIS]"
pmPick = E3D_CtrlPick%(pmNames(), 3)
PM_Assert pmPick = 3, "[JOYSTICK] counts as a pad"

' ---- a pad plugged in after startup ----
Print ""
Print "--- late plug rescan ---"
Dim pmDue As Integer, pmSeen As Integer, pmDev As Integer
pmNames(1) = pmKbd : pmNames(2) = pmMouse : pmNames(3) = pmPad
pmDev = E3D_CtrlPick%(pmNames(), 2)
pmSeen = 0
pmDue = E3D_CtrlRescanDue%(E3D_CTRL_RESCAN_TICKS - 1, 2, pmSeen, pmDev)
PM_Assert pmDev = 0 And pmDue = 0, "no pad at startup; no rescan before the tick interval"
pmDue = E3D_CtrlRescanDue%(E3D_CTRL_RESCAN_TICKS, 2, pmSeen, pmDev)
PM_Assert pmDue <> 0, "first look at the device count rescans"
If pmDue Then pmSeen = 2 : pmDev = E3D_CtrlPick%(pmNames(), 2)
pmDue = E3D_CtrlRescanDue%(E3D_CTRL_RESCAN_TICKS, 2, pmSeen, pmDev)
PM_Assert pmDev = 0 And pmDue = 0, "same device count -> no rescan"
pmDue = E3D_CtrlRescanDue%(E3D_CTRL_RESCAN_TICKS, 3, pmSeen, pmDev)
PM_Assert pmDue <> 0, "pad plugged in (count 2 -> 3) -> rescan"
If pmDue Then pmSeen = 3 : pmDev = E3D_CtrlPick%(pmNames(), 3)
PM_Assert pmDev = 3, "the rescan picks up the new pad (3)"
pmDue = E3D_CtrlRescanDue%(E3D_CTRL_RESCAN_TICKS, 4, pmSeen, pmDev)
PM_Assert pmDue = 0, "with a pad in use, no more rescans"

' ---- layouts and remapped buttons (#266) ----
Print ""
Print "--- layouts and bindings ---"
PM_Assert E3D_PadNameOf$(pmPad) = "Microsoft X-Box 360 pad", "the pad name is the [NAME] part of _DEVICE$"
PM_Assert E3D_PadLayoutFor%("Microsoft X-Box 360 pad", 11, 8) = E3D_LAYOUT_XPAD, "Xbox 360 pad, 11 buttons, 8 axes -> xpad layout"
PM_Assert E3D_PadLayoutFor%("Gamepad", 16, 8) = E3D_LAYOUT_BT, "Bluetooth 'Gamepad', 16 buttons -> its built-in layout"
PM_Assert E3D_PadLayoutFor%("Gamepad", 11, 8) = E3D_LAYOUT_UNKNOWN, "'Gamepad' with other counts -> unknown"
PM_Assert E3D_PadLayoutFor%("Sony Interactive Entertainment Wireless Controller", 13, 8) = E3D_LAYOUT_UNKNOWN, "any other pad -> unknown"

' the Bluetooth pad: right stick (axes 3/4) and triggers (5/6) press nothing
padSavedN = 0
E3D_PadSelect "Gamepad", 16, 8
Dim pmGot As String
pmI = PM_SetRaw%("", "0 0 1 -1 1 1 0 0")
For pmI = 0 To 32767 : pmHeld(pmI) = 0 : Next pmI
E3D_PadMap pmHeld()
pmGot = PM_Pressed$
PM_Assert pmGot = "", "Bluetooth pad: right stick and triggers press nothing (" + PM_Names$(pmGot) + ")"
pmI = PM_SetRaw%("13", "0 0 0 0 0 0 0 0")
For pmI = 0 To 32767 : pmHeld(pmI) = 0 : Next pmI
E3D_PadMap pmHeld()
PM_Assert PM_Pressed$ = "", "Bluetooth pad: Home presses nothing"

' custom bindings: FIRE on RB (6), MENU BACK on LB (5); A (1) stays MENU OK only
padSavedN = 0
E3D_PadSelect "Microsoft X-Box 360 pad", 11, 8
padBind(E3D_ACT_FIRE) = 6 : padBind(E3D_ACT_FIRE2) = 0 : padBind(E3D_ACT_BACK) = 5
pmI = PM_SetRaw%("6", "0 0 0 0 0 0 0 0")
For pmI = 0 To 32767 : pmHeld(pmI) = 0 : Next pmI
E3D_PadMap pmHeld()
pmGot = PM_Pressed$
PM_Assert pmGot = Str$(E3D_KEY_SPACE) + " ", "custom: RB fires (" + PM_Names$(pmGot) + ")"
pmI = PM_SetRaw%("1", "0 0 0 0 0 0 0 0")
For pmI = 0 To 32767 : pmHeld(pmI) = 0 : Next pmI
E3D_PadMap pmHeld()
pmGot = PM_Pressed$
PM_Assert pmGot = Str$(E3D_KEY_PAD_A) + " ", "custom: A only confirms (" + PM_Names$(pmGot) + ")"
pmI = PM_SetRaw%("5", "0 0 0 0 0 0 0 0")
For pmI = 0 To 32767 : pmHeld(pmI) = 0 : Next pmI
E3D_PadMap pmHeld()
pmGot = PM_Pressed$
PM_Assert pmGot = Str$(E3D_KEY_PAD_B) + " ", "custom: LB backs out of menus (" + PM_Names$(pmGot) + ")"
pmI = PM_SetRaw%("2", "0 0 0 0 0 0 0 0")
For pmI = 0 To 32767 : pmHeld(pmI) = 0 : Next pmI
E3D_PadMap pmHeld()
PM_Assert PM_Pressed$ = "", "custom: B, now unbound, presses nothing"
E3D_PadSelect "Microsoft X-Box 360 pad", 11, 8
PM_Assert padBind(E3D_ACT_FIRE) = E3D_CTRL_BTN_FIRE, "re-selecting the pad restores its layout defaults"

' ---- browser pads (#598, #599) ----
Print ""
Print "--- browser pads ---"
Dim pmFox As String, pmCr As String
pmFox = "1949-0402-Gamepad"
pmCr = "Xbox 360 Controller (STANDARD GAMEPAD Vendor: 045e Product: 028e)"
PM_Assert E3D_PadLayoutFor%(pmFox, 20, 8) = E3D_LAYOUT_WEB, "Firefox id, 20 buttons -> browser layout"
PM_Assert E3D_PadLayoutFor%(pmFox, 11, 8) = E3D_LAYOUT_XPAD, "the same id translated to 11 buttons, 8 axes -> xpad layout"
PM_Assert E3D_PadLayoutFor%(pmFox, 12, 8) = E3D_LAYOUT_UNKNOWN, "a browser id with other counts -> unknown"
PM_Assert E3D_PadLayoutFor%(pmCr, 17, 4) = E3D_LAYOUT_WEB And E3D_PadLayoutFor%(pmCr, 16, 4) = E3D_LAYOUT_WEB, "Chrome standard id, with and without a Home button -> browser layout"
PM_Assert E3D_PadLayoutFor%("xinput", 17, 4) = E3D_LAYOUT_WEB, "Firefox on Windows 'xinput' -> browser layout"
PM_Assert E3D_PadLayoutFor%("Microsoft X-Box 360 pad", 20, 8) = E3D_LAYOUT_UNKNOWN, "a native name with 20 buttons -> not a browser pad"
PM_Assert E3D_PadLayoutFor%("Gamepad", 20, 8) = E3D_LAYOUT_UNKNOWN, "native 'Gamepad' with 20 buttons -> not a browser pad"

' the readings of #598, in order: idle twice, then steering right
padSavedN = 0
E3D_PadSelect pmFox, 20, 8
PM_Is PM_Of$("", "0.0039215686274509665 0.0039215686274509665 0 0 0 0 -1 0"), "", "reading 1, idle: no direction"
PM_Is PM_Of$("", "0.0039215686274509665 0.0039215686274509665 0 0 0 0 -1 0"), "", "reading 2, idle: no direction"
PM_Is PM_Of$("", "1 0.0039215686274509665 0 0 0 0 -1 0"), "RIGHT", "reading 3, steering right: right only"
PM_Is PM_Of$("", "0.5 0.0039 0 0 0 0 -1 -1"), "RIGHT", "half right with both triggers released: right"
PM_Is PM_Of$("8", "0 0 0 0 0 0 1 0"), "", "right trigger pulled: no direction"
PM_Is PM_Of$("7", "0 0 0 0 0 0 -1 1"), "", "left trigger pulled: no direction"
PM_Is PM_Of$("", "0 0 0 0 0 0 -1 -1"), "", "both triggers released: no direction"
Dim pmHold As Integer, pmBad As Integer
For pmHold = 1 To 600
    If PM_Of$("15", "0.0039 0.0039 0 0 0 0 -1 -1") <> "LEFT" Then pmBad = pmBad + 1
Next pmHold
PM_Assert pmBad = 0, "d-pad left held for 600 frames stays left"
PM_Is PM_Of$("13,16", "0 0 0 0 0 0 -1 -1"), "UP, RIGHT", "d-pad up and right together"
PM_Is PM_Of$("17", "0 0 0 0 0 0 -1 -1"), "", "Home presses nothing"
PM_Is PM_BtnNames$(18), "A B Y X LB RB LT RT BACK START LS RS UP DOWN LEFT RIGHT HOME BTN18", "1949-0402 button names, X and Y swapped"
inpLastDev = INP_DEV_KEYS
PM_Is PM_Of$("", "0 0 0 0 0 0 -1 0"), "", "a released trigger"
PM_Assert inpLastDev = INP_DEV_KEYS, "doesn't count as using the pad"

' an action on a trigger, however the trigger arrives
padBind(E3D_ACT_FIRE) = 8 : padBind(E3D_ACT_FIRE2) = 0 : padBind(E3D_ACT_NOVA) = 7
PM_Is PM_Of$("8", "0 0 0 0 0 0 0 0"), "SPACE", "right trigger as a button fires"
PM_Is PM_Of$("", "0 0 0 0 0 0 1 0"), "SPACE", "right trigger as an axis fires"
PM_Is PM_Of$("", "0 0 0 0 0 0 0 1"), "PAD_Y", "left trigger as an axis works too"
PM_Is PM_Of$("7,8", "0 0 0 0 0 0 -1 -1"), "", "released axes win over trigger buttons the right stick left down"
E3D_PadSelect pmCr, 17, 4
padBind(E3D_ACT_FIRE) = 8
PM_Is PM_Of$("8", "0 0 0 0"), "SPACE", "Chrome: the trigger button fires"

E3D_PadSelect pmCr, 17, 4
PM_Is PM_BtnNames$(17), "A B X Y LB RB LT RT BACK START LS RS UP DOWN LEFT RIGHT HOME", "Chrome button names in the standard order"
PM_Is PM_Of$("3", "0 0 0 0"), "PAD_X", "Chrome: X rolls"
PM_Is PM_Of$("14", "0 0 0 0"), "DOWN", "Chrome: d-pad down"

' translated to 11 buttons and 8 axes: the d-pad is on axes 7 and 8 again
E3D_PadSelect pmFox, 11, 8
PM_Is PM_Of$("", "0 0 -1 0 0 -1 -1 0"), "LEFT", "11 buttons, 8 axes: axis 7 is the d-pad"
PM_Is PM_Of$("", "0 0 -1 0 0 -1 0 1"), "DOWN", "11 buttons, 8 axes: axis 8 is the d-pad"
PM_Is PM_Of$("8", "0 0 -1 0 0 -1 0 0"), "PAD_START, ESCAPE", "11 buttons, 8 axes: Start is button 8"
PM_Is PM_BtnNames$(11), "A B Y X LB RB BACK START GUIDE LS RS", "11 buttons, 8 axes: the pad's X and Y stay swapped"
PM_Assert padSetupDue = 0, "11 buttons, 8 axes: setup doesn't open"
E3D_PadSelect pmFox, 11, 8
PM_Assert padBind(E3D_ACT_ROLL) = 4 And padBind(E3D_ACT_NOVA) = 3, "11 buttons, 8 axes: roll and nova swapped once, also after selecting again"
PM_Is PM_Of$("", "0 0 1 0 0 -1 0 0"), "", "11 buttons, 8 axes: left trigger pulled steers nothing"
PM_Is PM_Of$("", "0 0 -1 0 0 1 0 0"), "", "11 buttons, 8 axes: right trigger pulled steers nothing"
PM_Is PM_Of$("", "0 0 1 0 0 1 0 0"), "", "11 buttons, 8 axes: both triggers pulled steer nothing"
PM_Is PM_Of$("", "0 0 -1 0 0 -1 0 0"), "", "11 buttons, 8 axes: both triggers released steer nothing"
PM_Is PM_Of$("", "1 0 -1 0 0 -1 0 0"), "RIGHT", "11 buttons, 8 axes: the stick steers with triggers released"

' native pads with many buttons keep their d-pad on axes 7 and 8 and all buttons free
E3D_PadSelect "Acme Mega Pad", 20, 8
PM_Is PM_Of$("", "0 0 0 0 0 0 -1 0"), "LEFT", "native, 20 buttons: axis 7 is the d-pad"
PM_Is PM_Of$("13,14,15,16", "0 0 0 0 0 0 0 0"), "", "native, 20 buttons: buttons 13 to 16 are no d-pad"
PM_Assert E3D_PadBtnFixed%(13) = 0 And E3D_PadBtnFixed%(16) = 0, "native, 20 buttons: and can be bound"
PM_Is PM_BtnNames$(3), "BTN1 BTN2 BTN3", "native, unknown: numbered"
E3D_PadSelect "Microsoft X-Box 360 pad", 11, 8
PM_Is PM_BtnNames$(11), "A B X Y LB RB BACK START GUIDE LS RS", "native xpad names unchanged"
E3D_PadSelect "Gamepad", 16, 8
PM_Is PM_BtnNames$(15), "A B C X Y Z LB RB LT RT BACK START HOME LS RS", "native Bluetooth names unchanged"

' ---- unplugging ----
Print ""
Print "--- unplugged or replaced ---"
E3D_PadSelect pmFox, 20, 8
PM_Is PM_Of$("1,15", "-1 0 0 0 0 0 0 0"), "PAD_A, SPACE, LEFT", "a pad held left with A"
E3D_PadSelect pmFox, 20, 8
PM_Assert padRawBtn(15) = 1, "selecting the same pad again keeps its state"
E3D_PadSelect pmFox, 11, 8
PM_Assert padRawBtn(1) = 0 And padRawBtn(15) = 0 And padRawAxis(1) = 0, "a pad with another identity starts with nothing held"
E3D_PadSelect pmFox, 20, 8
PM_Is PM_Of$("1,15", "-1 0 0 0 0 0 0 0"), "PAD_A, SPACE, LEFT", "held again"
PM_Assert E3D_CtrlGone%("[CONTROLLER][[NAME][" + pmFox + "]][BUTTON][AXIS]") = 0 And E3D_CtrlGone%("[CONTROLLER][[NAME][" + pmFox + "]][BUTTON][AXIS][DISCONNECTED]") <> 0, "[DISCONNECTED] marks the pad as gone"
ctrlDev = 3
E3D_PadDrop
For pmI = 0 To 32767 : pmHeld(pmI) = 0 : Next pmI
E3D_PadMap pmHeld()
PM_Is PM_Names$(PM_Pressed$), "", "nothing stays held after it is unplugged"
PM_Assert ctrlDev = 0 And E3D_CtrlRescanDue%(E3D_CTRL_RESCAN_TICKS, 3, -1, ctrlDev) <> 0, "and the devices are scanned again with their count unchanged"

Print ""
Print "=== " + LTrim$(Str$(pmPassed + pmFailed)) + " tests: " + LTrim$(Str$(pmPassed)) + " passed, " + LTrim$(Str$(pmFailed)) + " failed ==="
If pmFailed > 0 Then System 1 Else System 0

' stub: input.bas logs devices through debug.bas, which this test doesn't include
Sub DBG_Print (pmDbgMsg As String)
End Sub
