' kitchencook.bas -- the cook behind the belt in the dish shift, and what he says there (#632)
'
' On a painted kitchen (canPainted: kitchen.png is a file) he is kitchencook.png, cut from the bar's
' picture, with the eyes of the bar's close-up (cantinaclose.bas) and a few more in kitcheneyes.png (looking
' left, right, wide open); kitchenmouth.png is its mouths, then the mustache low and high. They are placed
' as on closeup.png, by [bar] kitchen_cook. Without the files he is the small figure of the room.
' He speaks when the belt speeds up, when a plate breaks, at every tenth clean plate in a row and the first
' fifth, and once in a while when nothing has happened. Each group is a set of blocks of gametext.txt, drawn
' at random (RNG_COOK) without repeats until all have been said. A remark waits for the sound of what it is
' about, and is dropped while he still talks, except for a faster belt.
'   CAN_KitchenTalk     once a frame of the shift, after its rules (canEv)
'   CAN_KitchenCook t   draw him, before the belt and the plates
'   CAN_KitchenBubble   draw what he says
' Local variable prefix: ck*

Const CK_PRAISE = 1
Const CK_BROKEN = 2
Const CK_FASTER = 3
Const CK_WATCH  = 4
Const CK_GROUPS = 4

Const CK_LEAD       = 20    ' frames from the event to the remark
Const CK_BROKEN_GAP = 360   ' frames between two remarks about broken plates, at least
Const CK_IDLE       = 540   ' frames without a remark before he says something anyway
Const CK_LEAST      = 90    ' frames a line stays up, at least
Const CK_MOOD       = 80    ' frames he shows what he thinks of a plate

Const CK_BUBBLE_X = 130
Const CK_BUBBLE_Y = 71

Dim Shared ckEyeImg As Long, ckMouthImg As Long
Dim Shared ckBag(1 To CK_GROUPS) As String, ckWas(1 To CK_GROUPS) As Integer   ' the lines still to be said, one character each; the last one said
Dim Shared ckDue As Integer, ckDueAt As Long       ' the group to speak next, 0 for none, and when
Dim Shared ckSaidAt As Long, ckLast As Long        ' when the line up began; the last frame with one up
Dim Shared ckBrokeAt As Long, ckPace As Integer

Function CAN_KitchenPrefix$ (ckpG As Integer)
    Select Case ckpG
        Case CK_PRAISE : CAN_KitchenPrefix$ = VEN_BarKey$("praise_lines")
        Case CK_BROKEN : CAN_KitchenPrefix$ = VEN_BarKey$("broken_lines")
        Case CK_FASTER : CAN_KitchenPrefix$ = VEN_BarKey$("faster_lines")
        Case Else : CAN_KitchenPrefix$ = VEN_BarKey$("watching_lines")
    End Select
End Function

Function CAN_KitchenLines% (cknG As Integer)
    Dim cknN As Integer
    Do While GTEXT_Get$(CAN_KitchenPrefix$(cknG) + LTrim$(Str$(cknN + 1))) <> "" And cknN < 200
        cknN = cknN + 1
    Loop
    CAN_KitchenLines% = cknN
End Function

' The next line's number of a group, 0 when it has none.
Function CAN_KitchenPick% (ckkG As Integer)
    Dim ckkI As Integer, ckkN As Integer
    CAN_KitchenPick% = 0
    ckkN = CAN_KitchenLines%(ckkG)
    If ckkN = 0 Then Exit Function
    If ckBag(ckkG) = "" Then
        For ckkI = 1 To ckkN
            If ckkI <> ckWas(ckkG) Or ckkN = 1 Then ckBag(ckkG) = ckBag(ckkG) + Chr$(ckkI)
        Next ckkI
    End If
    ckkI = Int(RNG!(RNG_COOK) * Len(ckBag(ckkG))) + 1
    ckWas(ckkG) = Asc(ckBag(ckkG), ckkI)
    ckBag(ckkG) = Left$(ckBag(ckkG), ckkI - 1) + Mid$(ckBag(ckkG), ckkI + 1)
    CAN_KitchenPick% = ckWas(ckkG)
End Function

Sub CAN_KitchenTalk
    Dim cktG As Integer, cktN As Integer, cktT As Long
    If canPhase = CAN_SLIP Then canSayKey = "" : Exit Sub   ' the panel is over him; his last word is still heard
    If canPhase <> CAN_JOB Or canAsk Then Exit Sub
    cktT = CAN_Clock&
    If dishT <= 0 Then
        ckDue = 0 : ckLast = 0 : ckPace = 1 : ckBrokeAt = -CK_BROKEN_GAP
        Exit Sub
    End If
    If canSayKey <> "" Then
        ckLast = cktT
        If CAN_Saying% = 0 And cktT - ckSaidAt >= CK_LEAST Then canSayKey = ""
    End If
    If canEndT > 0 Then ckDue = 0 : Exit Sub
    Select Case canEv
        Case DISH_EV_WRONG, DISH_EV_LATE
            If cktT - ckBrokeAt >= CK_BROKEN_GAP Then cktG = CK_BROKEN
        Case DISH_EV_OK
            If dishStreak = 5 Or dishStreak Mod 10 = 0 Then cktG = CK_PRAISE
        Case Else
            If cktT - ckLast >= CK_IDLE Then cktG = CK_WATCH
    End Select
    If canSayKey <> "" Or ckDue > 0 Then cktG = 0
    If DISH_Pace%(dishT) > ckPace Then cktG = CK_FASTER
    ckPace = DISH_Pace%(dishT)
    If cktG > 0 Then
        ckDue = cktG : ckDueAt = cktT + CK_LEAD
        If cktG = CK_BROKEN Then ckBrokeAt = cktT
    End If
    If ckDue = 0 Or cktT < ckDueAt Then Exit Sub
    cktN = CAN_KitchenPick%(ckDue)
    If cktN > 0 Then
        canSaySet = CAN_SAY_COOK
        canSayKey = CAN_KitchenPrefix$(ckDue) + LTrim$(Str$(cktN))
        canSayT = 0 : canSayNew = -1
        ckSaidAt = cktT
    End If
    ckLast = cktT : ckDue = 0
End Sub

' ---- drawing ----

Sub CAN_LoadKitchen
    CAN_FreeKitchen
    ckImg = CAN_KitchenPic&(VEN_KIT_COOK)
    If ckImg = 0 Then Exit Sub
    ckEyeImg = CAN_KitchenPic&(VEN_KIT_EYES)
    ckMouthImg = CAN_KitchenPic&(VEN_KIT_MOUTH)
End Sub

Sub CAN_FreeKitchen
    CAN_FreeOne ckImg
    CAN_FreeOne ckEyeImg
    CAN_FreeOne ckMouthImg
End Sub

Function CAN_KitchenPic& (ckfFile As String)
    Dim ckfData As String, ckfImg As Long, ckfW As Integer, ckfH As Integer, ckfWhy As String
    CAN_KitchenPic& = 0
    ckfData = VEN_File$(VEN_BAR_SIDE + "/" + ckfFile)
    If Len(ckfData) = 0 Then Exit Function
    ckfImg = NAR_LoadLayer&(ckfData, ckfW, ckfH)
    ckfWhy = VEN_KitchenWhy$(ckfFile, ckfW, ckfH)
    If ckfWhy = "" Then CAN_KitchenPic& = ckfImg : Exit Function
    CAN_FreeOne ckfImg
    DBG_Print "CANTINA WARNING: assets/cantina/" + VEN_BAR_SIDE + "/" + ckfFile + ".png " + ckfWhy + "; leaving it out"
End Function

' 1 pleased: a streak's fifth or tenth plate. 2 hurt: a plate broke. 0 calm.
Function CAN_KitchenMood% (ckmT As Long)
    CAN_KitchenMood% = 0
    If dishNext < 2 Then Exit Function
    If dishRes(dishNext - 1) <> DISH_OK Then
        If CAN_SmashAge& < CK_MOOD Then CAN_KitchenMood% = 2
    ElseIf ckmT - dishAt(dishNext - 1) < CK_MOOD And (dishStreak = 5 Or (dishStreak > 0 And dishStreak Mod 10 = 0)) Then
        CAN_KitchenMood% = 1
    End If
End Function

Sub CAN_KitchenCook (ckdT As Long)
    Dim ckdX As Integer, ckdY As Integer, ckdMood As Integer, ckdI As Integer, ckdC As Integer, ckdW As Integer, ckdN As Integer, ckdSheet As Long, ckdG As Long
    If canCloseArt <> VEN_BAR_SIDE Then ckdI = CAN_LoadClose%(VEN_BAR_SIDE) : _Dest backBuffer
    ckdMood = CAN_KitchenMood%(ckdT)
    ckdY = venKitY + ((ckdT \ 40) And 1)
    _PutImage (venKitX, ckdY), ckImg, backBuffer, (0, 0)-(_Width(ckImg) - 1, CAN_Least%(_Height(ckImg), CAN_BELT_Y - ckdY) - 1)
    ckdX = venKitX - venKitCutX : ckdY = ckdY - venKitCutY   ' from here on, places on closeup.png
    ckdG = (ckdT + 60) Mod 420
    For ckdI = 1 To venEyeN
        ckdSheet = canEyeImg
        ckdC = NAR_EyeCell%(ckdT + 600 + venEye(ckdI, 3), 3)
        If ckdMood = 2 And ckdC = NAR_EYE_OPEN Then ckdC = NAR_EYE_HALF
        If ckEyeImg <> 0 And ckdC = NAR_EYE_OPEN Then
            If ckdMood = 1 Then
                ckdSheet = ckEyeImg : ckdC = 2
            ElseIf ckdG >= 320 And ckdG < 400 Then
                ckdSheet = ckEyeImg : ckdC = (ckdG - 320) \ 40
            End If
        End If
        If ckdSheet Then
            ckdW = _Width(ckdSheet) \ 3
            _PutImage (ckdX + venEye(ckdI, 1), ckdY + venEye(ckdI, 2)), ckdSheet, backBuffer, (ckdC * ckdW, (ckdI - 1) * ckdW)-(ckdC * ckdW + ckdW - 1, ckdI * ckdW - 1)
        End If
    Next ckdI
    ckdW = venSpk(1, 3)
    If ckdW = 0 Then Exit Sub
    ckdSheet = canCloseMouth(1)
    ckdN = canCloseMouthN(1)
    If ckMouthImg <> 0 Then ckdSheet = ckMouthImg : ckdN = _Width(ckMouthImg) \ ckdW - 2
    ckdC = CAN_MouthNow%(VEN_SPEAKERS + 1, ckdN)
    If ckdC = NAR_IDLE And ckdMood > 0 And ckMouthImg <> 0 Then ckdC = ckdN + 2 - ckdMood
    If ckdSheet Then _PutImage (ckdX + venSpk(1, 1), ckdY + venSpk(1, 2)), ckdSheet, backBuffer, (ckdC * ckdW, 0)-(ckdC * ckdW + ckdW - 1, ckdW - 1)
End Sub

' The painted belt runs: its links move and the wheels turn with it, over the picture.
Sub CAN_KitchenBelt
    Dim ckbD As Double, ckbX As Integer, ckbI As Integer, ckbJ As Integer, ckbA As Single
    ckbD = DISH_Dist#(dishT)
    Line (0, CAN_BELT_Y + 2)-(CAN_BELT_X2, CAN_BELT_Y + 2), _RGB(36, 45, 56)
    Line (0, CAN_BELT_Y + 18)-(CAN_BELT_X2, CAN_BELT_Y + 18), _RGB(26, 33, 43)
    For ckbX = -8 To CAN_BELT_X2 Step 8
        Line (ckbX + Int(ckbD) Mod 8, CAN_BELT_Y + 2)-(ckbX + Int(ckbD) Mod 8 + 2, CAN_BELT_Y + 2), _RGB(122, 136, 148)
        Line (ckbX + 8 - Int(ckbD) Mod 8, CAN_BELT_Y + 18)-(ckbX + 10 - Int(ckbD) Mod 8, CAN_BELT_Y + 18), _RGB(78, 90, 102)
    Next ckbX
    For ckbI = 0 To 5
        ckbX = 24 + ckbI * 38.3
        If ckbI = 5 Then ckbX = 204
        For ckbJ = 0 To 2
            ckbA = ckbD / 6 + ckbJ * 2.0944
            PSet (ckbX + Cos(ckbA) * 5, CAN_BELT_Y + 10.5 + Sin(ckbA) * 5), _RGB(22, 28, 38)
            PSet (ckbX + Cos(ckbA + .2) * 5, CAN_BELT_Y + 10.5 + Sin(ckbA + .2) * 5), _RGB(22, 28, 38)
        Next ckbJ
    Next ckbI
End Sub

Sub CAN_KitchenBubble
    Dim ckuW As Integer, ckuH As Integer, ckuI As Integer, ckuY As Integer
    If canPhase <> CAN_JOB Or canSayKey = "" Or dishT <= 0 Then Exit Sub
    ckuW = Len(CAN_SayRow$(1))
    If Len(CAN_SayRow$(2)) > ckuW Then ckuW = Len(CAN_SayRow$(2))
    ckuW = ckuW * 8 + 6 : ckuH = 13
    If CAN_SayRow$(2) <> "" Then ckuH = 24
    Line (CK_BUBBLE_X + 1, CK_BUBBLE_Y)-(CK_BUBBLE_X + ckuW - 1, CK_BUBBLE_Y + ckuH), _RGB(240, 244, 255), BF
    Line (CK_BUBBLE_X, CK_BUBBLE_Y + 1)-(CK_BUBBLE_X, CK_BUBBLE_Y + ckuH - 1), _RGB(240, 244, 255)
    Line (CK_BUBBLE_X + ckuW, CK_BUBBLE_Y + 1)-(CK_BUBBLE_X + ckuW, CK_BUBBLE_Y + ckuH - 1), _RGB(240, 244, 255)
    For ckuI = 0 To 5
        Line (CK_BUBBLE_X - ckuI, CK_BUBBLE_Y + 4 + ckuI)-(CK_BUBBLE_X - ckuI, CK_BUBBLE_Y + 10), _RGB(240, 244, 255)
    Next ckuI
    For ckuI = 1 To 2
        ckuY = CK_BUBBLE_Y + (ckuI - 1) * 11
        FONT_PrintAlpha fontPalette(0), backBuffer, CAN_SayRow$(ckuI), CK_BUBBLE_X + 4, ckuY, 255
    Next ckuI
End Sub
