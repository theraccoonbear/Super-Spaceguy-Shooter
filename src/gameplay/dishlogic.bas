' dishlogic.bas -- the dishwasher shift's belt, plates and score (#271)
'
' Plates ride a belt from the left. While a plate's centre is in the window at mid-screen, LEFT
' scrubs a crusty one, DOWN rinses a bubbly one and RIGHT stacks a clean one; the wrong button, or
' letting it leave the window, breaks it. A press with no plate in the window does nothing.
' Numbers come from the dish_* keys in assets/config/gigs.ini. Everything is worked out from the
' frame number, never from sound or the clock, and the plates' order is a hash of the dock
' (BD_Hash!), so a dock always sends the same ones and no RNG stream moves. No drawing or input:
'   ok = DISH_Load%          read dish_* (cfgGigs parsed first); 0 + dishLoadErr
'   DISH_Open dock           a new shift, at the start of its count-in
'   ev = DISH_Step%(act)     one frame, with the job pressed this frame (DISH_CRUSTY scrub,
'                            DISH_BUBBLY rinse, DISH_CLEAN stack, 0 none); returns DISH_EV_*
'   x = DISH_X!(k)           plate k's centre now (k = 1..dishCount)
'   in = DISH_InWindow%(k)
'   d = DISH_Dist#(t)        px the belt has moved after t frames
'   p = DISH_Pace%(t)        which dish_speeds entry frame t runs at (from 1)
' dishT is the frame: negative in the count-in, 1..dishLen in the shift. Each plate keeps its
' outcome (dishRes), the frame it came (dishAt) and where it was (dishAtX) for the drawing.
' Local variable prefix: ds*

Const DISH_CRUSTY = 1
Const DISH_BUBBLY = 2
Const DISH_CLEAN  = 3

Const DISH_WAIT  = 0
Const DISH_OK    = 1
Const DISH_WRONG = 2
Const DISH_LATE  = 3

Const DISH_EV_NONE   = 0
Const DISH_EV_OK     = 1
Const DISH_EV_WRONG  = 2
Const DISH_EV_LATE   = 3
Const DISH_EV_COUNT  = 4   ' the count-in reached 3, 2 or 1
Const DISH_EV_GO     = 5
Const DISH_EV_FASTER = 6   ' the belt just sped up
Const DISH_EV_DONE   = 7

Const DISH_MID_X     = 160
Const DISH_PACE_MAX  = 6
Const DISH_PLATE_MAX = 400

Dim Shared dishLoadErr As String
Dim Shared dishLen As Long, dishGap As Single, dishWin As Single, dishFirstX As Single
Dim Shared dishHints As Integer, dishCountIn As Integer
Dim Shared dishSpeed(1 To DISH_PACE_MAX) As Double, dishPaces As Integer
Dim Shared dishT As Long, dishOver As Integer, dishDock As Integer
Dim Shared dishCount As Integer, dishNext As Integer
Dim Shared dishKind(1 To DISH_PLATE_MAX) As Integer, dishRes(1 To DISH_PLATE_MAX) As Integer
Dim Shared dishAt(1 To DISH_PLATE_MAX) As Long, dishAtX(1 To DISH_PLATE_MAX) As Single
Dim Shared dishGood As Integer, dishBroken As Integer, dishStreak As Integer, dishBest As Integer
Dim Shared dishPress As Integer, dishPressAt As Long   ' the last job pressed and when, plate or not

Function DISH_Load%
    Dim dslV As String, dslI As Integer
    DISH_Load% = 0
    dishLoadErr = ""
    dishLen = Val(CFG_Get$(cfgGigs, "dish_length"))
    dishGap = Val(CFG_Get$(cfgGigs, "dish_gap"))
    dishWin = Val(CFG_Get$(cfgGigs, "dish_window"))
    dishFirstX = Val(CFG_Get$(cfgGigs, "dish_first_x"))
    dishHints = Val(CFG_Get$(cfgGigs, "dish_hints"))
    dishCountIn = Val(CFG_Get$(cfgGigs, "dish_countin"))
    dslV = CFG_Get$(cfgGigs, "dish_speeds")
    dishPaces = GIG_Parts%(dslV, ",")
    If dishPaces < 1 Or dishPaces > DISH_PACE_MAX Then dishLoadErr = "config/gigs.ini dish_speeds: 1 to" + Str$(DISH_PACE_MAX) + " speeds" : Exit Function
    If dishWin <= 0 Or dishGap <= dishWin Then dishLoadErr = "config/gigs.ini needs dish_gap above dish_window above 0" : Exit Function
    For dslI = 1 To dishPaces
        dishSpeed(dslI) = Val(GIG_Part$(dslV, ",", dslI))
        If dishSpeed(dslI) <= 0 Or dishSpeed(dslI) >= dishWin Then dishLoadErr = "config/gigs.ini dish_speeds: every speed above 0 and below dish_window" : Exit Function
    Next dslI
    If dishLen < 60 Or dishCountIn < 4 Or dishHints < 0 Then dishLoadErr = "config/gigs.ini needs dish_length 60 or more, dish_countin 4 or more and dish_hints 0 or more" : Exit Function
    If dishFirstX >= DISH_MID_X - dishWin / 2 Then dishLoadErr = "config/gigs.ini dish_first_x must be left of the window" : Exit Function
    DISH_Load% = -1
End Function

Function DISH_Pace% (dspT As Long)
    Dim dspP As Integer
    dspP = 1
    If dspT > 0 Then dspP = dspT \ (dishLen \ dishPaces) + 1
    If dspP > dishPaces Then dspP = dishPaces
    DISH_Pace% = dspP
End Function

Function DISH_Dist# (dsdT As Long)
    Dim dsdEach As Long, dsdLeft As Long, dsdP As Integer, dsdSum As Double
    If dsdT <= 0 Then DISH_Dist# = 0 : Exit Function
    dsdEach = dishLen \ dishPaces
    dsdLeft = dsdT
    For dsdP = 1 To dishPaces
        If dsdLeft <= dsdEach Or dsdP = dishPaces Then dsdSum = dsdSum + dsdLeft * dishSpeed(dsdP) : Exit For
        dsdSum = dsdSum + dsdEach * dishSpeed(dsdP)
        dsdLeft = dsdLeft - dsdEach
    Next dsdP
    DISH_Dist# = dsdSum
End Function

Function DISH_X! (dsxK As Integer)
    DISH_X! = dishFirstX - (dsxK - 1) * dishGap + DISH_Dist#(dishT)
End Function

Function DISH_InWindow% (dswK As Integer)
    DISH_InWindow% = (Abs(DISH_X!(dswK) - DISH_MID_X) <= dishWin / 2)
End Function

' Only plates that are through the window before the end are sent. The first three are one of each
' kind; after that a kind comes at most three times in a row.
Sub DISH_Open (dsoDock As Integer)
    Dim dsoK As Integer, dsoFirst As Integer, dsoStep As Integer
    dishDock = dsoDock
    dishT = -dishCountIn : dishOver = 0 : dishNext = 1
    dishGood = 0 : dishBroken = 0 : dishStreak = 0 : dishBest = 0
    dishPress = 0 : dishPressAt = -1000
    dishCount = -Int(-(dishFirstX + DISH_Dist#(dishLen) - (DISH_MID_X + dishWin / 2)) / dishGap)
    If dishCount < 1 Then dishCount = 1
    If dishCount > DISH_PLATE_MAX Then dishCount = DISH_PLATE_MAX
    dsoFirst = Int(BD_Hash!(0, dsoDock, GIG_SALT) * 3)
    dsoStep = 1 + Int(BD_Hash!(1, dsoDock, GIG_SALT) * 2)
    For dsoK = 1 To dishCount
        dishRes(dsoK) = DISH_WAIT : dishAt(dsoK) = 0 : dishAtX(dsoK) = 0
        If dsoK <= 3 Then
            dishKind(dsoK) = (dsoFirst + (dsoK - 1) * dsoStep) Mod 3 + 1
        Else
            dishKind(dsoK) = Int(BD_Hash!(dsoK, dsoDock, GIG_SALT) * 3) + 1
            If dishKind(dsoK) = dishKind(dsoK - 1) And dishKind(dsoK) = dishKind(dsoK - 2) And dishKind(dsoK) = dishKind(dsoK - 3) Then dishKind(dsoK) = (dishKind(dsoK) Mod 3) + 1
        End If
    Next dsoK
End Sub

Sub DISH_Settle (dssRes As Integer, dssX As Single)
    dishRes(dishNext) = dssRes : dishAt(dishNext) = dishT : dishAtX(dishNext) = dssX
    dishNext = dishNext + 1
    If dssRes = DISH_OK Then
        dishGood = dishGood + 1
        dishStreak = dishStreak + 1
        If dishStreak > dishBest Then dishBest = dishStreak
    Else
        dishBroken = dishBroken + 1
        dishStreak = 0
    End If
End Sub

' Plates reach the window in order and never two at once, so only plate dishNext can be handled.
Function DISH_Step% (dstAct As Integer)
    Dim dstX As Single, dstEv As Integer
    DISH_Step% = DISH_EV_NONE
    If dishOver Then Exit Function
    dishT = dishT + 1
    If dstAct Then dishPress = dstAct : dishPressAt = dishT
    If dishT <= 0 Then
        If dishT = 0 Then
            DISH_Step% = DISH_EV_GO
        ElseIf dishT Mod (dishCountIn \ 4) = 0 And -dishT \ (dishCountIn \ 4) <= 3 Then
            DISH_Step% = DISH_EV_COUNT
        End If
        Exit Function
    End If
    If dishNext <= dishCount Then
        dstX = DISH_X!(dishNext)
        If dstX > DISH_MID_X + dishWin / 2 Then
            DISH_Settle DISH_LATE, dstX
            dstEv = DISH_EV_LATE
        ElseIf dstAct > 0 And DISH_InWindow%(dishNext) Then
            If dstAct = dishKind(dishNext) Then dstEv = DISH_EV_OK Else dstEv = DISH_EV_WRONG
            DISH_Settle dstEv, dstX
        End If
    End If
    If dishT >= dishLen Then
        dishOver = -1
        dstEv = DISH_EV_DONE
    ElseIf dstEv = DISH_EV_NONE Then
        If DISH_Pace%(dishT) > DISH_Pace%(dishT - 1) Then dstEv = DISH_EV_FASTER
    End If
    DISH_Step% = dstEv
End Function
