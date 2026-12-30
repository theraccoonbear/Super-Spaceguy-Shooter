' cantinalogic.bas -- the planet cantina's phases and input, without drawing (GS_CANTINA, #271)
'
' The room (#538), an odd job and its payslip. A job's own rules live in its module (dishlogic.bas) and
' its pay in giglogic.bas; cantina.bas and cantinaroom.bas draw and play the sounds.
'   CAN_OpenRoom g, dock, gap  the room, with job g on its board and the band leader's greeting
'   CAN_OpenJob g, dock, gap   start job g (GIG_Find%) at a dock; gap = credits short of the next
'                              jump when stranded, else 0
'   r = CAN_Frame%             one frame: the in-run menu first (ESC / pad Start, pauselogic.bas), then
'                              the phase. Returns CAN_NONE, CAN_PAUSED, the menu's picks (CAN_QUIT,
'                              CAN_CONTROLS, CAN_REMAP, CAN_SETTINGS), CAN_OUT (clocked out early: an
'                              unfinished shift pays nothing), CAN_SLIPPED (the payslip is up),
'                              CAN_LEAVE (its LEAVE) or CAN_AGAIN (its ANOTHER SHIFT). In the room:
'                              CAN_TALKED (somebody has a new line), CAN_STARTED (the board's job
'                              begins), CAN_LEAVE (the exit or pad B). A job started from the list
'                              returns CAN_BACK instead of CAN_OUT and CAN_LEAVE: the room is up again
'   c$ = CAN_CueWanted$        the music cue for this moment: the room's, or the job's at its pace
' The room is a menu of four spots, left to right CAN_SPOT_*: LEFT / RIGHT move, ENTER / pad A acts. The
' cook and the board lead to one list of the jobs (canList, #624): a row for each of gigs.ini's, JUST TALK
' (the cook's lines) and NOT NOW. A finished shift is done here (canDoneJobs, CAN_SetDone); one clocked
' out of early is not. With none left (canDone) there is no list, only the cook's lines.
' ENTER at the stage of a venue with a close-up of its band (canHasClose, set by CAN_LoadClose) goes to it,
' still in the room's phase (canClose), so the song plays on. The logo is up for canSplash frames, then
' the singer has his next line; ENTER says the next, and after the last one goes back to the room, as ESC
' and pad B do at any time. ESC opens no menu there. A line still up stays up in the room.
' ENTER at the bar goes to the cook's close-up (canHasBar, #627) in the same way: he greets, and ENTER opens
' the list of jobs over the picture, whose NOT NOW leads back to him; with no job left ENTER says his next line.
' The dock's planet has a venue (venuelogic.bas): who is there, the song and the lines. What people say
' is the blocks of gametext.txt it names (singer_lines; and in [bar], the same in every venue, cook_lines, done_lines: the
' cook after a shift, quit_lines: after clocking out, and more), in turn; canSayKey is the line up now, "" for none.
' canEv is what the job did this frame (its own DISH_EV_* code), 0 while it stands still. The pay is
' canPay: cantinadock.bas credits it when the cantina was entered from a dock (canAtDock).
' The dishwasher's keys: LEFT / DOWN / RIGHT (arrows, stick, d-pad), the bound MOVE LEFT / DOWN /
' RIGHT keys (A S D), and pad X / A / B, which sit left, bottom and right, through their bound
' actions, so remapping holds. L or pad Y opens CLOCK OUT?.
' The delivery ride's (#624): LEFT / RIGHT steer, UP / DOWN speed up and brake (arrows, stick, d-pad, the
' bound MOVE keys), and pad A / B speed up and brake too. The customer's word at its end stays up for
' CAN_RIDE_END frames, or until a press.
' Local variable prefix: cn*

Const CAN_JOB  = 1
Const CAN_SLIP = 2
Const CAN_ROOM = 3

Const CAN_SPOT_EXIT  = 0
Const CAN_SPOT_STAGE = 1
Const CAN_SPOT_BAR   = 2
Const CAN_SPOT_BOARD = 3
Const CAN_SPOTS      = 4

Const CAN_SAY_LEADER = 1
Const CAN_SAY_COOK   = 2
Const CAN_SAY_DONE   = 3
Const CAN_SAY_QUIT   = 4
Const CAN_SAY_GO       = 5   ' the cook hands over the bag
Const CAN_SAY_BACK     = 6   ' after a ride
Const CAN_SAY_RETURNED = 7   ' after a ride given up
Const CAN_SAY_CUSTOMER = 8
Const CAN_SAY_DONE_LAST = 9
Const CAN_SAYS         = 9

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
Const CAN_TALKED   = 10
Const CAN_STARTED  = 11
Const CAN_BACK     = 12

Const CAN_END_FRAMES  = 90   ' the finished shift stays up this long before the payslip
Const CAN_RIDE_END    = 260
Const CAN_SLIP_LOCK   = 30   ' the payslip ignores presses at first: the job's last ones are still coming
Const CAN_SLIP_STEP   = 14   ' frames between two payslip lines
Const CAN_SPLASH      = 100  ' frames the close-up's logo takes to come and go

Dim Shared canPhase As Integer, canGig As Integer, canDock As Integer, canGap As Long
Dim Shared canEv As Integer, canEndT As Integer
Dim Shared canAsk As Integer, canAskSel As Integer, canLWas As Integer
Dim Shared canSlipT As Integer, canSlipSel As Integer
Dim Shared canBad As Integer, canTotal As Integer, canPay As Long
Dim Shared canJobT As Long              ' frames in the shift
Dim Shared canAtDock As Integer         ' -1 = entered from a dock of the run: real pay, and leaving goes back there (#611)
Dim Shared canSpot As Integer, canDone As Integer, canFromRoom As Integer
Dim Shared canDoneJobs As Integer       ' the jobs done at this dock, a GIG_Bit% each
Dim Shared canList As Integer, canListSel As Integer, canListTalk As Integer   ' canListTalk: its last pick was JUST TALK
' The pulse of the spot's brackets and arrows (#617): frames since the spot was taken, the settings
' (gigs.ini), and what CAN_SpotShape left to draw.
Dim Shared canSpotT As Long, canSpotFrames As Integer, canSpotBreathe As Integer, canSpotNudge As Integer
Dim Shared canSpotGlow As Single, canSpotX1 As Integer, canSpotY1 As Integer, canSpotX2 As Integer, canSpotY2 As Integer
Dim Shared canSpotTipL As Integer, canSpotTipR As Integer, canSpotArrowY As Integer
Dim Shared canSayKey As String, canSaySet As Integer, canSayNew As Integer, canSayT As Long
Dim Shared canActWas As Integer         ' the ride's keys last frame
Dim Shared canSaid(1 To CAN_SAYS) As Integer   ' the line each CAN_SAY_* is at
Dim Shared canHasClose As Integer, canClose As Integer, canCloseT As Long, canSplash As Integer
Dim Shared canCloseSet As Integer       ' whose lines are said in it, CAN_SAY_*
Dim Shared canHasBar As Integer, canClosePlace As String   ' the pictures it shows: the venue's id, or VEN_BAR_SIDE

Sub CAN_OpenRoom (cnrG As Integer, cnrDock As Integer, cnrGap As Long)
    Dim cnrI As Integer
    canGig = cnrG : canDock = cnrDock : canGap = cnrGap
    VEN_Pick canDock
    canPhase = CAN_ROOM : canSpot = CAN_SPOT_STAGE
    canEv = 0 : canAsk = 0 : canFromRoom = 0 : canClose = 0
    canList = 0 : canListTalk = 0
    CAN_SetDone 0
    canSpotT = 0
    canSpotFrames = Val(CFG_Get$(cfgGigs, "spot_frames"))
    canSpotBreathe = Val(CFG_Get$(cfgGigs, "spot_breathe"))
    canSpotNudge = Val(CFG_Get$(cfgGigs, "spot_nudge"))
    For cnrI = 1 To CAN_SAYS : canSaid(cnrI) = 0 : Next cnrI
    CAN_Say CAN_SAY_LEADER
End Sub

Sub CAN_SetDone (cneJobs As Integer)
    canDoneJobs = cneJobs
    canDone = (CAN_NextJob% = 0)
End Sub

Function CAN_JobOpen% (cnwG As Integer)
    CAN_JobOpen% = ((canDoneJobs And GIG_Bit%(cnwG)) = 0)
End Function

' The first job still open here, 0 for none.
Function CAN_NextJob%
    Dim cnnG As Integer
    CAN_NextJob% = 0
    For cnnG = gigN To 1 Step -1
        If CAN_JobOpen%(cnnG) Then CAN_NextJob% = cnnG
    Next cnnG
End Function

' The most a job outside the set cnyDone pays, cnyGap credits short of the next jump.
Function CAN_BestPay& (cnyDone As Integer, cnyGap As Long)
    Dim cnyG As Integer, cnyBest As Long
    For cnyG = 1 To gigN
        If (cnyDone And GIG_Bit%(cnyG)) = 0 Then If GIG_Pay&(cnyG, 0, cnyGap) > cnyBest Then cnyBest = GIG_Pay&(cnyG, 0, cnyGap)
    Next cnyG
    CAN_BestPay& = cnyBest
End Function

Function CAN_SayBlock$ (cnbSet As Integer)
    Select Case cnbSet
        Case CAN_SAY_LEADER : If venSinger > 0 Then CAN_SayBlock$ = VEN_Key$("singer_lines") Else CAN_SayBlock$ = "none"
        Case CAN_SAY_COOK : CAN_SayBlock$ = VEN_BarKey$("cook_lines")
        Case CAN_SAY_DONE : CAN_SayBlock$ = VEN_BarKey$("done_lines")
        Case CAN_SAY_QUIT : CAN_SayBlock$ = VEN_BarKey$("quit_lines")
        Case CAN_SAY_GO : CAN_SayBlock$ = VEN_BarKey$("go_lines")
        Case CAN_SAY_BACK : CAN_SayBlock$ = VEN_BarKey$("back_lines")
        Case CAN_SAY_RETURNED : CAN_SayBlock$ = VEN_BarKey$("returned_lines")
        Case CAN_SAY_DONE_LAST : CAN_SayBlock$ = VEN_BarKey$("done_last_lines")
        Case CAN_SAY_CUSTOMER : If rideLate Then CAN_SayBlock$ = VEN_Key$("star_late_lines") Else CAN_SayBlock$ = VEN_Key$("star_lines")
    End Select
End Function

Sub CAN_Say (cnsSet As Integer)
    If GTEXT_Get$(CAN_SayBlock$(cnsSet) + "1") = "" Then CAN_Hush : Exit Sub
    canSaid(cnsSet) = canSaid(cnsSet) + 1
    If GTEXT_Get$(CAN_SayBlock$(cnsSet) + LTrim$(Str$(canSaid(cnsSet)))) = "" Then canSaid(cnsSet) = 1
    canSaySet = cnsSet
    canSayKey = CAN_SayBlock$(cnsSet) + LTrim$(Str$(canSaid(cnsSet)))
    canSayT = 0 : canSayNew = -1
End Sub

Sub CAN_Hush
    If canSayKey = "" Then Exit Sub
    canSayKey = "" : canSayT = 0 : canSayNew = -1
End Sub

' The line up now; "" for none.
Function CAN_SayText$
    CAN_SayText$ = ""
    If canSayKey <> "" Then CAN_SayText$ = CAN_Line$(canSayKey)
End Function

' Row cnkN (from 1) of the line up now, as the panel shows it: a block of gametext.txt may have two.
Function CAN_SayRow$ (cnkN As Integer)
    CAN_SayRow$ = ""
    If canSayKey <> "" Then CAN_SayRow$ = LTrim$(RTrim$(GIG_Part$(GTEXT_Get$(canSayKey), Chr$(10), cnkN)))
End Function

' A block of gametext.txt as one line of text.
Function CAN_Line$ (cntKey As String)
    Dim cntT As String, cntI As Integer
    cntT = GTEXT_Get$(cntKey)
    For cntI = 1 To Len(cntT)
        If Asc(cntT, cntI) < 32 Then Mid$(cntT, cntI, 1) = " "
    Next cntI
    CAN_Line$ = LTrim$(RTrim$(cntT))
End Function

' What the panel says about the spot while nobody speaks (the venue's, and gigs.ini's
' room_board*; # is the best pay of the jobs left).
Function CAN_SpotText$
    Dim cnxT As String, cnxP As Integer
    Select Case canSpot
        Case CAN_SPOT_EXIT : cnxT = VEN_Key$("exit_text")
        Case CAN_SPOT_STAGE : cnxT = VEN_Key$("stage_text")
        Case CAN_SPOT_BAR : cnxT = VEN_Key$("bar_text")
        Case CAN_SPOT_BOARD
            If canDone Then cnxT = CFG_Get$(cfgGigs, "room_board_done") Else cnxT = CFG_Get$(cfgGigs, "room_board")
    End Select
    cnxP = InStr(cnxT, "#")
    If cnxP > 0 Then cnxT = Left$(cnxT, cnxP - 1) + LTrim$(Str$(CAN_BestPay&(canDoneJobs, canGap))) + Mid$(cnxT, cnxP + 1)
    CAN_SpotText$ = GTEXT_Render$(cnxT)
End Function

' Where in the pulse frame cwvT is: 0 at the start of a cycle of cwvFrames, 1 half way, back to 0.
Function CAN_Wave! (cwvT As Long, cwvFrames As Integer)
    If cwvFrames <= 0 Then CAN_Wave! = 0 : Exit Function
    CAN_Wave! = 0.5 - 0.5 * Cos((cwvT Mod cwvFrames) * 6.2831853 / cwvFrames)
End Function

Function CAN_Least% (clsA As Integer, clsB As Integer)
    If clsA < clsB Then CAN_Least% = clsA Else CAN_Least% = clsB
End Function

' The brackets and arrows of spot cssS, cssT frames after it was taken. The brackets start drawn in
' and breathe about the venue's rectangle; the arrows start at rest and move out. A spot near the
' screen's edge moves less, so neither leaves the screen.
Sub CAN_SpotShape (cssS As Integer, cssT As Long)
    Dim cssA As Integer, cssB As Integer, cssL As Integer, cssR As Integer
    canSpotGlow = CAN_Wave!(cssT, canSpotFrames)
    cssA = CAN_Least%(canSpotBreathe, CAN_Least%(venSpot(cssS, 1), venSpot(cssS, 2)))
    cssA = CAN_Least%(cssA, CAN_Least%(VEN_W - 1 - venSpot(cssS, 3), VEN_H - 1 - venSpot(cssS, 4)))
    If cssA < 0 Then cssA = 0
    cssB = Int((2 * canSpotGlow - 1) * cssA + 0.5)
    canSpotX1 = venSpot(cssS, 1) - cssB : canSpotY1 = venSpot(cssS, 2) - cssB
    canSpotX2 = venSpot(cssS, 3) + cssB : canSpotY2 = venSpot(cssS, 4) + cssB
    cssL = CAN_Least%(canSpotNudge, venSpot(cssS, 1) - 5)
    cssR = CAN_Least%(canSpotNudge, VEN_W - 6 - venSpot(cssS, 3))
    If cssL < 0 Then cssL = 0
    If cssR < 0 Then cssR = 0
    canSpotTipL = venSpot(cssS, 1) - 5 - Int(canSpotGlow * cssL + 0.5)
    canSpotTipR = venSpot(cssS, 3) + 5 + Int(canSpotGlow * cssR + 0.5)
    canSpotArrowY = (venSpot(cssS, 2) + venSpot(cssS, 4)) \ 2
End Sub

' The list of jobs, on the first one open, or on JUST TALK again while the talk goes on.
Sub CAN_OpenList
    canList = -1
    canListSel = CAN_NextJob% - 1
    If canListTalk And canSpot = CAN_SPOT_BAR Then canListSel = gigN
    canListTalk = 0
End Sub

Function CAN_ListRows%
    CAN_ListRows% = gigN + 2
End Function

Function CAN_ListFrame%
    Dim cniPick As Integer
    CAN_ListFrame% = CAN_NONE
    If KEY_Pressed%(E3D_KEY_PAD_B) Then canList = 0 : uiSfx = SND_UI_BACK : Exit Function
    cniPick = MENU_Input%(canListSel, CAN_ListRows%)
    If cniPick < 0 Then Exit Function
    canList = 0
    If cniPick = gigN + 1 Then uiSfx = SND_UI_BACK : Exit Function
    If cniPick = gigN Then
        canListTalk = -1
        CAN_Say CAN_SAY_COOK
        CAN_ListFrame% = CAN_TALKED
    ElseIf CAN_JobOpen%(cniPick + 1) = 0 Then
        CAN_Say CAN_SAY_DONE
        CAN_ListFrame% = CAN_TALKED
    Else
        CAN_Hush
        CAN_OpenJob cniPick + 1, canDock, canGap
        canFromRoom = -1
        CAN_ListFrame% = CAN_STARTED
    End If
End Function

Function CAN_RoomFrame%
    Dim cnmWas As Integer, cnmPick As Integer
    CAN_RoomFrame% = CAN_NONE
    canSayT = canSayT + 1
    canSpotT = canSpotT + 1
    If canList Then CAN_RoomFrame% = CAN_ListFrame% : Exit Function
    If KEY_Pressed%(E3D_KEY_PAD_B) Then
        uiSfx = SND_UI_BACK
        CAN_RoomFrame% = CAN_LEAVE
        Exit Function
    End If
    cnmWas = canSpot
    cnmPick = MENU_Nav%(canSpot, CAN_SPOTS, KEY_Pressed%(E3D_KEY_LEFT), KEY_Pressed%(E3D_KEY_RIGHT), KEY_Confirm%)
    If canSpot <> cnmWas Then CAN_Hush : canSpotT = 0 : canListTalk = 0
    Select Case cnmPick
        Case CAN_SPOT_EXIT
            CAN_RoomFrame% = CAN_LEAVE
        Case CAN_SPOT_STAGE
            If canHasClose Then
                CAN_OpenClose CAN_SAY_LEADER
            Else
                CAN_Say CAN_SAY_LEADER
                CAN_RoomFrame% = CAN_TALKED
            End If
        Case CAN_SPOT_BAR
            If canHasBar Then
                canSaid(CAN_SAY_COOK) = 0
                CAN_OpenClose CAN_SAY_COOK
            ElseIf canDone Then
                CAN_Say CAN_SAY_COOK
                CAN_RoomFrame% = CAN_TALKED
            Else
                CAN_OpenList
            End If
        Case CAN_SPOT_BOARD
            If canDone Then
                CAN_Say CAN_SAY_DONE
                CAN_RoomFrame% = CAN_TALKED
            Else
                CAN_OpenList
            End If
    End Select
End Function

Sub CAN_OpenClose (cnvSet As Integer)
    CAN_Hush
    canCloseSet = cnvSet
    If cnvSet = CAN_SAY_LEADER Then canClosePlace = venId Else canClosePlace = VEN_BAR_SIDE
    canClose = -1 : canCloseT = 0 : canListTalk = 0
End Sub

' Who has the line up now: 1 to VEN_SPEAKERS in the band, who can take turns (VEN_Speaker%), the cook after
' them, 0 for the customer.
Function CAN_Speaker%
    Select Case canSaySet
        Case CAN_SAY_LEADER : CAN_Speaker% = VEN_Speaker%(canSaid(CAN_SAY_LEADER))
        Case CAN_SAY_CUSTOMER : CAN_Speaker% = 0
        Case Else : CAN_Speaker% = VEN_SPEAKERS + 1
    End Select
End Function

Function CAN_DishWord%
    CAN_DishWord% = CAN_SAY_DONE
    If canAtDock And canDock = PLANET_COUNT - 1 And (shiftJobsBefore And GIG_Bit%(canGig)) <> 0 Then CAN_DishWord% = CAN_SAY_DONE_LAST
End Function

' Whether ENTER in the close-up asks for work: at the bar, while there is some.
Function CAN_CanAsk%
    CAN_CanAsk% = (canClosePlace = VEN_BAR_SIDE And canDone = 0)
End Function

' Whether there is no line after this one in the close-up before the first comes round again.
Function CAN_LastLine%
    CAN_LastLine% = (canSayKey = "" Or GTEXT_Get$(CAN_SayBlock$(canCloseSet) + LTrim$(Str$(canSaid(canCloseSet) + 1))) = "")
End Function

Function CAN_CloseFrame%
    Dim cnuOk As Integer
    CAN_CloseFrame% = CAN_NONE
    canSayT = canSayT + 1
    canCloseT = canCloseT + 1
    escWas = held(E3D_KEY_ESCAPE)   ' or the ESC that goes back would open the room's menu
    If canList Then
        If KEY_Back% Then canList = 0 : uiSfx = SND_UI_BACK Else CAN_CloseFrame% = CAN_ListFrame%
        Exit Function
    End If
    cnuOk = KEY_Confirm%
    If KEY_Back% Or (cnuOk And canCloseT > canSplash And CAN_LastLine% And CAN_CanAsk% = 0) Then
        uiSfx = SND_UI_BACK
        canClose = 0 : canSpotT = 0
        If InStr(CAN_SayText$, GTEXT_Var$(VEN_Key$("band"))) > 0 Then CAN_Hush   ' the room doesn't name the band
        Exit Function
    End If
    If cnuOk Then uiSfx = SND_UI_OK
    If cnuOk And canCloseT > canSplash And CAN_CanAsk% Then CAN_OpenList : Exit Function
    If cnuOk And canCloseT < canSplash Then canCloseT = canSplash
    If cnuOk Or canCloseT = canSplash Then CAN_Say canCloseSet : CAN_CloseFrame% = CAN_TALKED
End Function

' Back from a job, where it was asked for, with what the cook makes of it.
Sub CAN_ToRoom (cnzSet As Integer)
    canPhase = CAN_ROOM
    canFromRoom = 0 : canAsk = 0 : canSpotT = 0
    CAN_Say cnzSet
End Sub

' The versions of the song the job plays, slow to fast: the venue's own, else the job's when the room's
' song is one of them, else the room's song alone.
Function CAN_JobCues$
    Dim cncCue As String
    CAN_JobCues$ = VEN_Key$("shift_cues")
    If VEN_Key$("shift_cues") <> "" Then Exit Function
    cncCue = VEN_Key$("cue")
    If cncCue = "" Or InStr("," + gigCue(canGig) + ",", "," + cncCue + ",") > 0 Then CAN_JobCues$ = gigCue(canGig) Else CAN_JobCues$ = cncCue
End Function

Function CAN_CueWanted$
    Dim cnqN As Integer
    If canPhase = CAN_ROOM Then CAN_CueWanted$ = VEN_Key$("cue") : Exit Function
    cnqN = 1
    Select Case gigId(canGig)
        Case "dishes" : cnqN = DISH_Pace%(dishT)
        Case "ride" : cnqN = RIDE_Pace%
    End Select
    If cnqN > GIG_Parts%(CAN_JobCues$, ",") Then cnqN = GIG_Parts%(CAN_JobCues$, ",")
    CAN_CueWanted$ = GIG_Part$(CAN_JobCues$, ",", cnqN)
End Function

Sub CAN_OpenJob (cnoG As Integer, cnoDock As Integer, cnoGap As Long)
    canGig = cnoG : canDock = cnoDock : canGap = cnoGap
    VEN_Pick canDock
    canClose = 0
    canPhase = CAN_JOB : canClose = 0
    canEv = 0 : canEndT = 0 : canJobT = 0
    canAsk = 0 : canAskSel = 0 : canLWas = -1
    canSlipT = 0 : canSlipSel = 0
    canBad = 0 : canTotal = 0 : canPay = 0
    Select Case gigId(canGig)
        Case "dishes" : DISH_Open cnoDock
        Case "ride"
            RIDE_Open cnoDock
            canActWas = 0
            canSaid(CAN_SAY_GO) = cnoDock - 1   ' a line per dock
            CAN_Say CAN_SAY_GO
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

Function CAN_RideAct%
    Dim cngA As Integer
    If held(E3D_KEY_LEFT) Or held(E3D_KEY_A) Then cngA = cngA Or RIDE_GO_LEFT
    If held(E3D_KEY_RIGHT) Or held(E3D_KEY_D) Then cngA = cngA Or RIDE_GO_RIGHT
    If held(E3D_KEY_UP) Or held(E3D_KEY_W) Or held(E3D_KEY_PAD_A) Then cngA = cngA Or RIDE_GO_FAST
    If held(E3D_KEY_DOWN) Or held(E3D_KEY_S) Or held(E3D_KEY_PAD_B) Then cngA = cngA Or RIDE_GO_BRAKE
    CAN_RideAct% = cngA
End Function

' The ride is over: the customer has a word, the line of his rating.
Sub CAN_Greet
    canSaid(CAN_SAY_CUSTOMER) = 0
    If rideLate = 0 Then canSaid(CAN_SAY_CUSTOMER) = RIDE_Stars% - 1
    CAN_Say CAN_SAY_CUSTOMER
End Sub

' One frame of the job; -1 once its shift is over. Leaves what happened in canEv, and the mistakes
' and the number of things handled in canBad and canTotal.
Function CAN_JobStep% (cnjAct As Integer)
    CAN_JobStep% = 0
    Select Case gigId(canGig)
        Case "dishes"
            canEv = DISH_Step%(cnjAct)
            canBad = dishBroken : canTotal = dishCount
            CAN_JobStep% = dishOver
        Case "ride"
            If rideT = -1 Then CAN_Hush
            canEv = RIDE_Step%(cnjAct)
            canBad = RIDE_Bad% : canTotal = rideItems
            CAN_JobStep% = rideOver
            If rideOver Then CAN_Greet
    End Select
End Function

Function CAN_JobAct%
    CAN_JobAct% = 0
    Select Case gigId(canGig)
        Case "dishes" : CAN_JobAct% = CAN_DishAct%
        Case "ride" : CAN_JobAct% = CAN_RideAct%
    End Select
End Function

' The end of a job stays up for its frames; the ride's also ends on a press, once the last ones are over.
Function CAN_EndOver%
    If gigId(canGig) <> "ride" Then CAN_EndOver% = (canEndT > CAN_END_FRAMES) : Exit Function
    CAN_EndOver% = (canEndT > CAN_RIDE_END) Or (canEndT > CAN_END_FRAMES And KEY_Confirm%)
End Function

' The payslip's lines for the kinds of mistake a ride has.
Sub CAN_SetWhy
    GIG_NoWhy
    If gigId(canGig) <> "ride" Then Exit Sub
    GIG_Why gigBadWord(canGig) + " x" + LTrim$(Str$(rideLost)), rideLost * rideItemBad
    If rideLate Then GIG_Why CFG_Get$(cfgGigs, "ride_late"), rideLateBad Else GIG_Why CFG_Get$(cfgGigs, "ride_cold"), RIDE_Cold%
End Sub

Function CAN_JobFrame%
    Dim cnfL As Integer, cnfGo As Integer, cnfPick As Integer, cnfAct As Integer, cnfMoved As Integer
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
        If CAN_EndOver% Then
            canPay = GIG_Pay&(canGig, canBad, canGap)
            CAN_SetWhy
            GIG_MakeSlip canGig, canDock, canBad, canGap
            canPhase = CAN_SLIP : canSlipT = 0 : canSlipSel = 0
            CAN_JobFrame% = CAN_SLIPPED
        End If
        Exit Function
    End If
    canJobT = canJobT + 1
    cnfAct = CAN_JobAct%
    cnfMoved = cnfAct
    If gigId(canGig) = "ride" Then cnfMoved = (cnfAct And Not canActWas) : canActWas = cnfAct   ' keys held for a while don't stand in its way
    If cnfGo And cnfMoved = 0 Then   ' a movement key bound to L keeps its job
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
    If canFromRoom Then
        If KEY_Confirm% Then uiSfx = SND_UI_OK : CAN_SlipFrame% = CAN_LEAVE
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
    Dim cnWasOpen As Integer, cnRes As Integer
    cnWasOpen = escConfirm
    canEv = 0
    If canClose Then
        pauseShown = 0 : spkHold = 0
        CAN_Frame% = CAN_CloseFrame%
        Exit Function
    End If
    Select Case PAUSE_Input%
        Case PAUSE_QUIT : CAN_Frame% = CAN_QUIT : Exit Function
        Case PAUSE_CONTROLS : CAN_Frame% = CAN_CONTROLS : Exit Function
        Case PAUSE_REMAP : CAN_Frame% = CAN_REMAP : Exit Function
        Case PAUSE_SETTINGS : CAN_Frame% = CAN_SETTINGS : Exit Function
    End Select
    If pauseShown Then CAN_Frame% = CAN_PAUSED : Exit Function
    If cnWasOpen Then CAN_Frame% = CAN_NONE : Exit Function
    Select Case canPhase
        Case CAN_ROOM : cnRes = CAN_RoomFrame%
        Case CAN_SLIP : cnRes = CAN_SlipFrame%
        Case Else : cnRes = CAN_JobFrame%
    End Select
    If canFromRoom Then
        Select Case cnRes
            Case CAN_SLIPPED : CAN_SetDone canDoneJobs Or GIG_Bit%(canGig)
            Case CAN_OUT
                If gigId(canGig) = "ride" Then CAN_ToRoom CAN_SAY_RETURNED Else CAN_ToRoom CAN_SAY_QUIT
                cnRes = CAN_BACK
            Case CAN_LEAVE
                If gigId(canGig) = "ride" Then CAN_ToRoom CAN_SAY_BACK Else CAN_ToRoom CAN_DishWord%
                cnRes = CAN_BACK
        End Select
    End If
    CAN_Frame% = cnRes
End Function
