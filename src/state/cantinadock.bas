' cantinadock.bas -- the cantina as part of a run: in from a dock, real pay, back out (#611)
'
' The dock's CANTINA row and the stranded dialog's WORK A SHIFT come here (dock.bas); cantina.bas
' reports each frame's result. No drawing or sound, so tests/cantina_dock_test.bas drives the round trip.
'   CAN_OpenAtDock shift%      the room at this dock, its planet's venue (VEN_Pick), with shift% at the bar with the
'                              list of jobs up; the pay covers SUP_GapCredits&, and the jobs this dock has
'                              paid are done
'   CAN_DockResult r           after CAN_Frame%: a shift that reached its payslip is paid, once, and a
'                              Story dock saved; either end of a shift is logged
'   CAN_CloseAtDock            the dock's visit goes on
'   t$ = CAN_DockText$         the dock's info line: the best pay of the jobs left, or that none are
' Local variable prefix: ck*

Dim Shared canPaid As Long             ' what this visit to the cantina has paid
Dim Shared canFromAsk As Integer       ' -1 = came from the stranded dialog

Sub CAN_OpenAtDock (ckoShift As Integer)
    venForce = ""   ' --scene cantina:<venue> was for that scene; a dock has its planet's
    CAN_OpenRoom GIG_Find%("dishes"), levelNum, SUP_GapCredits&
    canAtDock = -1 : canPaid = 0 : canFromAsk = ckoShift
    CAN_SetDone CR_ShiftJobs%(levelNum)
    If ckoShift = 0 Or canDone Then Exit Sub
    CAN_Hush
    canSpot = CAN_SPOT_BAR
    CAN_OpenList
End Sub

Sub CAN_DockResult (ckrRes As Integer)
    If canAtDock = 0 Then Exit Sub
    If ckrRes = CAN_SLIPPED Then
        If CR_PayShift%(canPay, canDock, GIG_Bit%(canGig)) = 0 Then Exit Sub
        canPaid = canPaid + canPay
        CAN_LogShift "done", canPay
        GAME_StoryShiftPaid canPay
    ElseIf ckrRes = CAN_BACK Then
        If CAN_JobOpen%(canGig) Then CAN_LogShift "quit", 0
        canGap = SUP_GapCredits&   ' a second job covers only what the first left open
    End If
End Sub

Sub CAN_LogShift (cklEnd As String, cklPay As Long)
    Dim cklFrom As String, cklBad As Integer, cklMore As String
    cklBad = canBad
    If gigId(canGig) = "ride" Then
        cklBad = rideLost
        cklMore = "|warm=" + LTrim$(Str$(Int(RIDE_Warm!))) + "|crashes=" + LTrim$(Str$(rideCrashes)) + "|skids=" + LTrim$(Str$(rideSkids)) + "|late=" + LTrim$(Str$(Abs(rideLate)))
        If cklEnd = "done" Then cklMore = cklMore + "|stars=" + LTrim$(Str$(RIDE_Stars%)) Else cklMore = cklMore + "|stars=0"
    End If
    If canFromAsk Then cklFrom = "stranded" Else cklFrom = "board"
    TELEM_ShiftEnd cklEnd, gigId(canGig), cklFrom, canJobT, canTotal, cklBad, canGap, cklPay, cklMore
End Sub

Sub CAN_CloseAtDock
    canAtDock = 0
    DOCK_Resume canPaid
    gameState = GS_DOCK
End Sub

Function CAN_DockText$
    Dim ckdT As String, ckdP As Integer
    If CR_WorkLeft%(levelNum) = 0 Then CAN_DockText$ = CFG_Get$(cfgGigs, "dock_done") : Exit Function
    ckdT = CFG_Get$(cfgGigs, "dock_work")
    ckdP = InStr(ckdT, "#")
    If ckdP > 0 Then ckdT = Left$(ckdT, ckdP - 1) + LTrim$(Str$(CAN_BestPay&(CR_ShiftJobs%(levelNum), SUP_GapCredits&))) + Mid$(ckdT, ckdP + 1)
    CAN_DockText$ = ckdT
End Function
