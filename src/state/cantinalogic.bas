' cantinalogic.bas -- the planet cantina's phases and input, without drawing (GS_CANTINA, #271)
'
' Now an odd job and its payslip; the room they are reached from comes later. A job's own rules live
' in its module (dishlogic.bas) and its pay in giglogic.bas; cantina.bas draws and plays the sounds.
'   CAN_OpenJob g, dock, gap   start job g (GIG_Find%) at a dock; gap = credits short of the next
'                              jump when stranded, else 0
'   r = CAN_Frame%             one frame: the in-run menu first (ESC / pad Start, pauselogic.bas), then
'                              the phase. Returns CAN_NONE, CAN_PAUSED, the menu's picks (CAN_QUIT,
'                              CAN_CONTROLS, CAN_REMAP, CAN_SETTINGS), CAN_OUT (clocked out early: an
'                              unfinished shift pays nothing), CAN_SLIPPED (the payslip is up),
'                              CAN_LEAVE (its LEAVE) or CAN_AGAIN (its ANOTHER SHIFT)
' canEv is what the job did this frame (its own DISH_EV_* code), 0 while it stands still. The pay is
' canPay: worked out and shown, not credited yet.
' The dishwasher's keys: LEFT / DOWN / RIGHT (arrows, stick, d-pad), the bound MOVE LEFT / DOWN /
' RIGHT keys (A S D), and pad X / A / B, which sit left, bottom and right, through their bound
' actions, so remapping holds. L or pad Y opens CLOCK OUT?.
' Local variable prefix: cn*

Const CAN_JOB  = 1
Const CAN_SLIP = 2

Const CAN_NONE     = 0
Const CAN_PAUSED   = 1
Const CAN_QUIT     = 2
Const CAN_CONTROLS = 3
Const CAN_REMAP    = 4
Const CAN_SETTINGS = 5
Const CAN_OUT      = 6
Const CAN_SLIPPED  = 7
Const CAN_LEAVE    = 8
Const CAN_AGAIN    = 9

Const CAN_END_FRAMES  = 90   ' the finished shift stays up this long before the payslip
Const CAN_SLIP_LOCK   = 30   ' the payslip ignores presses at first: the job's last ones are still coming
Const CAN_SLIP_STEP   = 14   ' frames between two payslip lines

Dim Shared canPhase As Integer, canGig As Integer, canDock As Integer, canGap As Long
Dim Shared canEv As Integer, canEndT As Integer
Dim Shared canAsk As Integer, canAskSel As Integer, canLWas As Integer
Dim Shared canSlipT As Integer, canSlipSel As Integer
Dim Shared canBad As Integer, canTotal As Integer, canPay As Long

Sub CAN_OpenJob (cnoG As Integer, cnoDock As Integer, cnoGap As Long)
    canGig = cnoG : canDock = cnoDock : canGap = cnoGap
    canPhase = CAN_JOB
    canEv = 0 : canEndT = 0
    canAsk = 0 : canAskSel = 0 : canLWas = -1
    canSlipT = 0 : canSlipSel = 0
    canBad = 0 : canTotal = 0 : canPay = 0
    Select Case gigId(canGig)
        Case "dishes" : DISH_Open cnoDock
    End Select
End Sub

' A diagonal push of the stick is the way it leans further; keys pressed together count as the
' sideways one.
Function CAN_DishAct%
    Dim cndLf As Integer, cndDn As Integer, cndRt As Integer
    cndLf = KEY_Pressed%(E3D_KEY_LEFT) Or KEY_Pressed%(E3D_KEY_A) Or KEY_Pressed%(E3D_KEY_PAD_X)
    cndDn = KEY_Pressed%(E3D_KEY_DOWN) Or KEY_Pressed%(E3D_KEY_S) Or KEY_Pressed%(E3D_KEY_PAD_A)
    cndRt = KEY_Pressed%(E3D_KEY_RIGHT) Or KEY_Pressed%(E3D_KEY_D) Or KEY_Pressed%(E3D_KEY_PAD_B)
    If cndDn And (cndLf Or cndRt) Then
        If Abs(padRawAxis(E3D_CTRL_AXIS_Y)) > Abs(padRawAxis(E3D_CTRL_AXIS_X)) Then cndLf = 0 : cndRt = 0
    End If
    CAN_DishAct% = 0
    If cndLf Then
        CAN_DishAct% = DISH_CRUSTY
    ElseIf cndRt Then
        CAN_DishAct% = DISH_CLEAN
    ElseIf cndDn Then
        CAN_DishAct% = DISH_BUBBLY
    End If
End Function

' One frame of the job; -1 once its shift is over. Leaves what happened in canEv, and the mistakes
' and the number of things handled in canBad and canTotal.
Function CAN_JobStep% (cnjAct As Integer)
    CAN_JobStep% = 0
    Select Case gigId(canGig)
        Case "dishes"
            canEv = DISH_Step%(cnjAct)
            canBad = dishBroken : canTotal = dishCount
            CAN_JobStep% = dishOver
    End Select
End Function

Function CAN_JobAct%
    CAN_JobAct% = 0
    Select Case gigId(canGig)
        Case "dishes" : CAN_JobAct% = CAN_DishAct%
    End Select
End Function

Function CAN_JobFrame%
    Dim cnfL As Integer, cnfGo As Integer, cnfPick As Integer, cnfAct As Integer
    CAN_JobFrame% = CAN_NONE
    cnfL = KEY_Down%(76) Or KEY_Down%(108)
    cnfGo = (cnfL And canLWas = 0) Or KEY_Pressed%(E3D_KEY_PAD_Y)
    canLWas = cnfL
    If canAsk Then
        cnfPick = MENU_Input%(canAskSel, 2)
        If cnfPick = 1 Then
            CAN_JobFrame% = CAN_OUT
        ElseIf cnfPick = 0 Or cnfGo Or KEY_Pressed%(E3D_KEY_PAD_B) Then
            canAsk = 0 : uiSfx = SND_UI_BACK
        End If
        Exit Function
    End If
    If canEndT > 0 Then
        canEndT = canEndT + 1
        If canEndT > CAN_END_FRAMES Then
            canPay = GIG_Pay&(canGig, canBad, canGap)
            GIG_MakeSlip canGig, canDock, canBad, canGap
            canPhase = CAN_SLIP : canSlipT = 0 : canSlipSel = 0
            CAN_JobFrame% = CAN_SLIPPED
        End If
        Exit Function
    End If
    cnfAct = CAN_JobAct%
    If cnfGo And cnfAct = 0 Then   ' a movement key bound to L keeps its job
        canAsk = -1 : canAskSel = 0 : uiSfx = SND_UI_MOVE
        Exit Function
    End If
    If CAN_JobStep%(cnfAct) Then canEndT = 1
End Function

' How many payslip lines show; the verdict and the two choices follow the last one.
Function CAN_SlipLines%
    Dim cnlN As Integer
    cnlN = canSlipT \ CAN_SLIP_STEP
    If cnlN > gigSlipN Then cnlN = gigSlipN
    CAN_SlipLines% = cnlN
End Function

Function CAN_SlipReady%
    CAN_SlipReady% = (canSlipT >= (gigSlipN + 1) * CAN_SLIP_STEP)
End Function

Function CAN_SlipFrame%
    CAN_SlipFrame% = CAN_NONE
    If CAN_SlipReady% = 0 Then
        canSlipT = canSlipT + 1
        If canSlipT > CAN_SLIP_LOCK And KEY_Proceed% Then canSlipT = (gigSlipN + 1) * CAN_SLIP_STEP
        Exit Function
    End If
    Select Case MENU_Input%(canSlipSel, 2)
        Case 0 : CAN_SlipFrame% = CAN_LEAVE
        Case 1 : CAN_SlipFrame% = CAN_AGAIN
    End Select
End Function

' While the in-run menu is up, and on the frame it closes, the cantina gets no input, so the press
' that cancels it can't also scrub a plate.
Function CAN_Frame%
    Dim cnWasOpen As Integer
    cnWasOpen = escConfirm
    canEv = 0
    Select Case PAUSE_Input%
        Case PAUSE_QUIT : CAN_Frame% = CAN_QUIT : Exit Function
        Case PAUSE_CONTROLS : CAN_Frame% = CAN_CONTROLS : Exit Function
        Case PAUSE_REMAP : CAN_Frame% = CAN_REMAP : Exit Function
        Case PAUSE_SETTINGS : CAN_Frame% = CAN_SETTINGS : Exit Function
    End Select
    If pauseShown Then CAN_Frame% = CAN_PAUSED : Exit Function
    If cnWasOpen Then CAN_Frame% = CAN_NONE : Exit Function
    If canPhase = CAN_SLIP Then CAN_Frame% = CAN_SlipFrame% Else CAN_Frame% = CAN_JobFrame%
End Function
