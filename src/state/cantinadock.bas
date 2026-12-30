' cantinadock.bas -- the cantina as part of a run: in from a dock, real pay, back out (#611)
'
' The dock's CANTINA row and the stranded dialog's WORK A SHIFT come here (dock.bas); cantina.bas
' reports each frame's result. No drawing or sound, so tests/cantina_dock_test.bas drives the round trip.
'   CAN_OpenAtDock shift%      the room at this dock, its planet's venue (VEN_Pick), or with shift% straight into its job; the pay
'                              covers SUP_GapCredits& and the board is empty once this dock has paid
'   CAN_DockResult r           after CAN_Frame%: a shift that reached its payslip is paid, once, and a
'                              Story dock saved; either end of a shift is logged
'   CAN_CloseAtDock            the dock's visit goes on
'   t$ = CAN_DockText$         the dock's info line: the job and its best pay, or that it is done
' Local variable prefix: ck*

Dim Shared canPaid As Long             ' what this visit to the cantina has paid
Dim Shared canFromAsk As Integer       ' -1 = came from the stranded dialog

Sub CAN_OpenAtDock (ckoShift As Integer)
    venForce = ""   ' --scene cantina:<venue> was for that scene; a dock has its planet's
    CAN_OpenRoom GIG_Find%("dishes"), levelNum, SUP_GapCredits&
    canAtDock = -1 : canPaid = 0 : canFromAsk = ckoShift
    canDone = (shiftPaidDock = levelNum)
    If ckoShift = 0 Or canDone Then Exit Sub
    CAN_Hush
    CAN_OpenJob canGig, canDock, canGap
    canFromRoom = -1
End Sub

Sub CAN_DockResult (ckrRes As Integer)
    If canAtDock = 0 Then Exit Sub
    If ckrRes = CAN_SLIPPED Then
        If CR_PayShift%(canPay, canDock) = 0 Then Exit Sub
        canPaid = canPay
        CAN_LogShift "done", canPay
        GAME_StoryShiftPaid canPay
    ElseIf ckrRes = CAN_BACK And canDone = 0 Then
        CAN_LogShift "quit", 0
    End If
End Sub

Sub CAN_LogShift (cklEnd As String, cklPay As Long)
    Dim cklFrom As String
    If canFromAsk Then cklFrom = "stranded" Else cklFrom = "board"
    TELEM_ShiftEnd cklEnd, gigId(canGig), cklFrom, canJobT, canTotal, canBad, canGap, cklPay
End Sub

Sub CAN_CloseAtDock
    canAtDock = 0
    DOCK_Resume canPaid
    gameState = GS_DOCK
End Sub

Function CAN_DockText$
    Dim ckdT As String, ckdP As Integer
    If shiftPaidDock = levelNum Then CAN_DockText$ = CFG_Get$(cfgGigs, "dock_done") : Exit Function
    ckdT = CFG_Get$(cfgGigs, "dock_work")
    ckdP = InStr(ckdT, "#")
    If ckdP > 0 Then ckdT = Left$(ckdT, ckdP - 1) + LTrim$(Str$(GIG_Pay&(GIG_Find%("dishes"), 0, SUP_GapCredits&))) + Mid$(ckdT, ckdP + 1)
    CAN_DockText$ = ckdT
End Function
