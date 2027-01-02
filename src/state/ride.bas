' ride.bas -- draws the food delivery ride and plays its sounds (GS_CANTINA, #624)
'
' The rules are in ridelogic.bas, the phases and input in cantinalogic.bas; cantina.bas calls this for the
' "ride" job. The pictures are pieces of the planet's venue (VEN_R_* in venuelogic.bas), from files or
' drawn by RIDE_Art: simple shapes that stand in until final art arrives (docs/narrator.md, "The
' cantinas"). Everything moving is worked out from the ride's own state and frame. Nothing flashes.
' Local variable prefix: rv*

Const RIDE_BIKE_Y  = 190                       ' the bike's centre on screen
Const RIDE_TOP     = RIDE_BIKE_Y - RIDE_SIGHT  ' the road shows from here, under the strip

Dim Shared rideDressed As Integer   ' the street is the stand-in, which has more drawn on it

Function RIDE_Y% (rvyD As Single)
    RIDE_Y% = RIDE_BIKE_Y - Int(rvyD - rideD + 0.5)
End Function

Sub RIDE_Sounds (rvsEv As Integer)
    Select Case rvsEv
        Case RIDE_EV_COUNT : SND_UiMove
        Case RIDE_EV_GO : SND_Pup
        Case RIDE_EV_CRASH : SND_Hit : SND_Tink
        Case RIDE_EV_SKID
            SND_Whoosh 1
            If rideSpillT = rideT Then SND_Tink
        Case RIDE_EV_TICK : SND_UiMove
        Case RIDE_EV_FASTER : SND_PupChime 3
        Case RIDE_EV_DONE : SND_PupChime 2
        Case RIDE_EV_LATE : SND_UiDeny
    End Select
End Sub

Function RIDE_ShakeX%
    Dim rvkAge As Long
    RIDE_ShakeX% = 0
    rvkAge = rideT - rideBumpT
    If rvkAge >= 0 And rvkAge < 8 And rideOver = 0 Then RIDE_ShakeX% = (1 - 2 * (rvkAge Mod 2)) * (4 - rvkAge \ 2)
End Function

Sub RIDE_Piece (rvpWhich As Integer, rvpCell As Integer, rvpX As Single, rvpD As Single)
    Dim rvpP As Integer
    rvpP = venRide + rvpWhich
    CAN_DrawPiece rvpP, rvpCell, Int(rvpX + 0.5) - venPiece(rvpP).w \ 2, RIDE_Y%(rvpD) - venPiece(rvpP).h \ 2
End Sub

Sub RIDE_Draw
    Dim rvdH As Integer, rvdPass As Integer, rvdY As Integer, rvdFlip As Integer
    rvdY = Int(rideD + 0.5) Mod VEN_H
    CAN_DrawPiece venRide + VEN_R_STREET, 0, 0, rvdY
    CAN_DrawPiece venRide + VEN_R_STREET, 0, 0, rvdY - VEN_H
    If rideDressed Then RIDE_DrawDressing
    RIDE_DrawEnds
    For rvdH = 1 To rideHazN
        If RIDE_InView%(rvdH) Then RIDE_DrawMarks rvdH
    Next rvdH
    ' what lies on the floor first, then what stands on it
    For rvdPass = 1 To 2
        For rvdH = 1 To rideHazN
            If (rideHazKind(rvdH) = RIDE_SLICK) = (rvdPass = 1) And RIDE_InView%(rvdH) Then
                Select Case rideHazKind(rvdH)
                    Case RIDE_SLICK : RIDE_Piece VEN_R_SLICK, 0, RIDE_HazX!(rvdH), RIDE_HazD!(rvdH)
                    Case RIDE_FORK
                        rvdFlip = (Cos(rideHazPhase(rvdH) + rideT * rideForkRate) > 0) And 1
                        RIDE_Piece VEN_R_FORKLIFT, rvdFlip, RIDE_HazX!(rvdH), RIDE_HazD!(rvdH)
                    Case RIDE_TRAIN
                        RIDE_Piece VEN_R_CART, 0, RIDE_HazX!(rvdH), RIDE_HazD!(rvdH) - 26
                        RIDE_Piece VEN_R_CART, 0, RIDE_HazX!(rvdH), RIDE_HazD!(rvdH)
                        RIDE_Piece VEN_R_TUG, 0, RIDE_HazX!(rvdH), RIDE_HazD!(rvdH) + 26
                    Case RIDE_PICKET : RIDE_DrawPicket rvdH
                End Select
            End If
        Next rvdH
    Next rvdPass
    RIDE_DrawBike
    For rvdH = 1 To rideHazN : RIDE_DrawWarning rvdH : Next rvdH
    RIDE_DrawStrip
    If rideT <= 0 Then RIDE_DrawHandover : Exit Sub
    If rideOver Then RIDE_DrawDoor : Exit Sub
    RIDE_DrawNews
    Line (0, 220)-(VEN_W - 1, VEN_H - 1), _RGB(4, 8, 26), BF
    Line (0, 220)-(VEN_W - 1, 220), _RGB(0, 130, 210)
    UI_PromptsAt UI_Tok$("L", E3D_ACT_NOVA) + " CLOCK OUT   " + UI_Tok$("ESC", E3D_ACT_PAUSE) + " MENU", INP_LastDevice%, 8, 223, 9, 255, -1
End Sub

' A sign at the top of the road over a hazard that is not in view yet; a picket line has its arrows.
Sub RIDE_DrawWarning (rvyH As Integer)
    Dim rvyAway As Single, rvyI As Integer, rvyX As Integer
    rvyAway = RIDE_HazD!(rvyH) - rideD
    If rideHazKind(rvyH) = RIDE_PICKET Or rvyAway > RIDE_WARN Or rvyAway - rideHazHH(rvyH) < RIDE_SIGHT Then Exit Sub
    rvyX = rideHazX0(rvyH)
    For rvyI = 0 To 11
        Line (rvyX - rvyI \ 2 - 2, RIDE_TOP + 1 + rvyI)-(rvyX + rvyI \ 2 + 2, RIDE_TOP + 1 + rvyI), _RGB(20, 16, 10)
        If rvyI > 0 And rvyI < 11 Then Line (rvyX - rvyI \ 2 - 1, RIDE_TOP + 1 + rvyI)-(rvyX + rvyI \ 2 + 1, RIDE_TOP + 1 + rvyI), _RGB(236, 190, 50)
    Next rvyI
    Line (rvyX, RIDE_TOP + 4)-(rvyX, RIDE_TOP + 8), _RGB(20, 16, 10)
    PSet (rvyX, RIDE_TOP + 10), _RGB(20, 16, 10)
End Sub

' A hazard, or the marks on the floor ahead of it.
Function RIDE_InView% (rvvH As Integer)
    Dim rvvY As Integer
    rvvY = RIDE_Y%(RIDE_HazD!(rvvH))
    RIDE_InView% = (rvvY > -60 And rvvY < VEN_H + RIDE_ARROWS + 20)
End Function

' Where a hazard is or will be while the bike passes, one look for all, and the arrows that point to a picket line's gap from before it is in view.
Sub RIDE_DrawMarks (rvmH As Integer)
    Dim rvmX0 As Integer, rvmHalf As Integer, rvmY As Integer, rvmI As Integer, rvmX As Integer, rvmOn As Single
    rvmY = RIDE_Y%(rideHazD0(rvmH))
    rvmX0 = rideHazX0(rvmH)
    rvmHalf = rideHazSwing(rvmH) + rideHazHW(rvmH) + 2
    Select Case rideHazKind(rvmH)
        Case RIDE_FORK : RIDE_Zone rvmX0 - rvmHalf + 2, rvmY - 20, rvmX0 + rvmHalf - 2, rvmY + 20
        Case RIDE_SLICK : RIDE_Zone rvmX0 - rvmHalf - 1, rvmY - 14, rvmX0 + rvmHalf + 1, rvmY + 14
        Case RIDE_TRAIN
            ' as far as it has rolled when the bike has just passed it
            rvmOn = (RIDE_SIGHT + rideHazHH(rvmH) + RIDE_HALF_H) / (1 - RIDE_TRAIN_LEAD) * RIDE_TRAIN_LEAD
            RIDE_Zone rvmX0 - rvmHalf - 1, rvmY - Int(rvmOn) - rideHazHH(rvmH) - 2, rvmX0 + rvmHalf + 1, rvmY + rideHazHH(rvmH) + 2
        Case RIDE_PICKET
            RIDE_Zone RIDE_LEFT, rvmY - 17, rvmX0 - rideHazHW(rvmH), rvmY + 17
            RIDE_Zone rvmX0 + rideHazHW(rvmH), rvmY - 17, RIDE_RIGHT, rvmY + 17
    End Select
    If rideHazKind(rvmH) = RIDE_PICKET Then
        For rvmI = 0 To 2
            rvmY = RIDE_Y%(rideHazD0(rvmH) - RIDE_ARROWS + rvmI * 40)
            For rvmX = RIDE_LEFT + 18 To RIDE_RIGHT - 18 Step 28
                RIDE_Arrow rvmX, rvmY, rvmX - rideHazX0(rvmH), rideHazHW(rvmH)
            Next rvmX
        Next rvmI
    End If
End Sub

Sub RIDE_Zone (rvzX1 As Integer, rvzY1 As Integer, rvzX2 As Integer, rvzY2 As Integer)
    Dim rvzI As Integer, rvzTo As Integer, rvzC As Long
    If rvzX2 - rvzX1 < 6 Then Exit Sub
    rvzC = _RGB(236, 190, 50)
    Line (rvzX1, rvzY1)-(rvzX2, rvzY2), _RGBA(236, 190, 50, 40), BF
    For rvzI = rvzX1 To rvzX2 Step 12
        rvzTo = rvzI + 5 : If rvzTo > rvzX2 Then rvzTo = rvzX2
        Line (rvzI, rvzY1 - 1)-(rvzTo, rvzY1 + 1), rvzC, BF
        Line (rvzI, rvzY2 - 1)-(rvzTo, rvzY2 + 1), rvzC, BF
    Next rvzI
    For rvzI = rvzY1 To rvzY2 Step 12
        rvzTo = rvzI + 5 : If rvzTo > rvzY2 Then rvzTo = rvzY2
        Line (rvzX1, rvzI)-(rvzX1 + 1, rvzTo), rvzC, BF
        Line (rvzX2 - 1, rvzI)-(rvzX2, rvzTo), rvzC, BF
    Next rvzI
End Sub

' Things to pass by, none of them in the way: faint paint on the floor; signs, crates and dock workers only
' on the walkways outside the road's edges.
Sub RIDE_DrawDressing
    Dim rvxK As Integer, rvxH As Integer, rvxY As Integer, rvxX As Integer, rvxI As Integer, rvxC As Long, rvxSide As Integer, rvxSay As String
    rvxC = _RGB(60, 65, 85)
    For rvxI = Int((rideD - 60) / 40) To Int((rideD + RIDE_SIGHT + 20) / 40)
        rvxY = RIDE_Y%(rvxI * 40)
        Line (RIDE_LEFT + 77, rvxY - 15)-(RIDE_LEFT + 78, rvxY), rvxC, BF
        Line (RIDE_RIGHT - 78, rvxY - 15)-(RIDE_RIGHT - 77, rvxY), rvxC, BF
    Next rvxI
    For rvxK = Int((rideD - 60) / 120) To Int((rideD + RIDE_SIGHT + 40) / 120)
        rvxH = Abs(rvxK * 37 + rideDock * 11)
        rvxY = RIDE_Y%(rvxK * 120)
        rvxX = RIDE_LEFT + 39 + (rvxH Mod 3) * 77
        Select Case rvxK And 3
            Case 0
                rvxSay = CFG_Get$(cfgGigs, "ride_floor") + " " + LTrim$(Str$(rvxH Mod 9 + 1))
                If rvxK > 0 Then UI_Text 8, rvxSay, rvxX - Len(rvxSay) * 4, rvxY, 90
            Case 1
                Line (rvxX - 14, rvxY - 8)-(rvxX + 14, rvxY + 8), rvxC, B
                For rvxI = -10 To 10 Step 4 : Line (rvxX + rvxI, rvxY - 5)-(rvxX + rvxI, rvxY + 5), rvxC : Next rvxI
            Case 2
                Circle (rvxX, rvxY), 15, rvxC : Circle (rvxX, rvxY), 14, rvxC
                Line (rvxX - 5, rvxY)-(rvxX + 5, rvxY), rvxC : Line (rvxX, rvxY - 5)-(rvxX, rvxY + 5), rvxC
        End Select
        For rvxSide = 0 To 1
            Select Case (rvxH + rvxSide * 2) And 3
                Case 0
                    If rvxSide Then rvxX = 283 Else rvxX = 7
                    Line (rvxX, rvxY)-(rvxX + 29, rvxY + 17), _RGB(8, 14, 34), BF
                    Line (rvxX, rvxY)-(rvxX + 29, rvxY + 17), _RGB(0, 130, 160), B
                    UI_Text 11, GIG_Part$(CFG_Get$(cfgGigs, "ride_signs"), ",", rvxH Mod 6 + 1), rvxX + 3, rvxY + 1, 255
                Case 1, 3
                    If rvxSide Then rvxX = 283 Else rvxX = 23
                    RIDE_DrawCrate rvxX, rvxY + 20
                    If rvxH Mod 3 = 0 Then RIDE_DrawCrate rvxX, rvxY + 36
                Case 2
                    If rvxSide Then rvxX = 286 Else rvxX = 34
                    RIDE_DrawWorker rvxX, rvxY + Int(Sin(rideT / 50 + rvxK) * 8), rvxH Mod 3
            End Select
        Next rvxSide
    Next rvxK
End Sub

Sub RIDE_DrawCrate (rvjX As Integer, rvjY As Integer)
    Line (rvjX, rvjY)-(rvjX + 14, rvjY + 14), _RGB(104, 80, 56), BF
    Line (rvjX, rvjY)-(rvjX + 14, rvjY + 14), _RGB(52, 38, 28), B
    Line (rvjX + 2, rvjY + 5)-(rvjX + 12, rvjY + 5), _RGB(76, 57, 40)
    Line (rvjX + 2, rvjY + 9)-(rvjX + 12, rvjY + 9), _RGB(76, 57, 40)
End Sub

Sub RIDE_DrawWorker (rvlX As Integer, rvlY As Integer, rvlN As Integer)
    Dim rvlC As Long
    Select Case rvlN
        Case 0 : rvlC = _RGB(70, 110, 130)
        Case 1 : rvlC = _RGB(110, 90, 140)
        Case Else : rvlC = _RGB(90, 120, 90)
    End Select
    Line (rvlX - 6, rvlY - 2)-(rvlX + 6, rvlY + 3), rvlC, BF
    CAN_Disc rvlX, rvlY, 3, _RGB(170, 160, 150)
End Sub

' A chevron on the floor: across toward the gap, or up where it is.
Sub RIDE_Arrow (rvaX As Integer, rvaY As Integer, rvaOff As Single, rvaHalf As Single)
    Dim rvaI As Integer, rvaC As Long, rvaS As Integer
    If Abs(rvaOff) < rvaHalf Then
        rvaC = _RGB(110, 230, 140)
        For rvaI = 0 To 6
            Line (rvaX - rvaI, rvaY - 4 + rvaI)-(rvaX - rvaI, rvaY - 1 + rvaI), rvaC
            Line (rvaX + rvaI, rvaY - 4 + rvaI)-(rvaX + rvaI, rvaY - 1 + rvaI), rvaC
        Next rvaI
        Exit Sub
    End If
    rvaC = _RGB(236, 190, 50)
    rvaS = Sgn(rvaOff)
    For rvaI = 0 To 6
        Line (rvaX - rvaS * (4 - rvaI), rvaY - rvaI)-(rvaX - rvaS * (1 - rvaI), rvaY - rvaI), rvaC
        Line (rvaX - rvaS * (4 - rvaI), rvaY + rvaI)-(rvaX - rvaS * (1 - rvaI), rvaY + rvaI), rvaC
    Next rvaI
End Sub

Sub RIDE_DrawPicket (rvcH As Integer)
    Dim rvcX As Integer, rvcN As Integer, rvcP As Integer
    rvcP = venRide + VEN_R_PICKET
    For rvcX = RIDE_LEFT + 10 To RIDE_RIGHT - 10 Step 19
        rvcN = rvcN + 1
        If Abs(rvcX - rideHazX0(rvcH)) > rideHazHW(rvcH) + 6 Then
            CAN_DrawPiece rvcP, (rideT \ 20 + rvcN + 1000) And 1, rvcX - venPiece(rvcP).w \ 2, RIDE_Y%(rideHazD0(rvcH)) - venPiece(rvcP).h \ 2
        End If
    Next rvcX
    ' the rope between them ends at a post on each side of the gap
    rvcX = RIDE_Y%(rideHazD0(rvcH)) + 6
    If rideHazX0(rvcH) - rideHazHW(rvcH) > RIDE_LEFT + 2 Then
        Line (RIDE_LEFT, rvcX)-(rideHazX0(rvcH) - rideHazHW(rvcH), rvcX + 1), _RGB(220, 60, 60), BF
        Line (rideHazX0(rvcH) - rideHazHW(rvcH) - 3, rvcX - 8)-(rideHazX0(rvcH) - rideHazHW(rvcH), rvcX + 3), _RGB(250, 250, 250), BF
    End If
    If rideHazX0(rvcH) + rideHazHW(rvcH) < RIDE_RIGHT - 2 Then
        Line (rideHazX0(rvcH) + rideHazHW(rvcH), rvcX)-(RIDE_RIGHT, rvcX + 1), _RGB(220, 60, 60), BF
        Line (rideHazX0(rvcH) + rideHazHW(rvcH), rvcX - 8)-(rideHazX0(rvcH) + rideHazHW(rvcH) + 3, rvcX + 3), _RGB(250, 250, 250), BF
    End If
End Sub

' The cantina's door behind the start and the customer's step at the end.
Sub RIDE_DrawEnds
    Dim rveY As Integer, rveX As Integer, rveMood As Integer
    rveY = RIDE_Y%(-24)
    If rveY < VEN_H Then
        Line (RIDE_LEFT, rveY)-(RIDE_RIGHT, rveY + 70), _RGB(58, 34, 40), BF
        Line (RIDE_LEFT, rveY)-(RIDE_RIGHT, rveY + 2), _RGB(0, 170, 190), BF
        UI_Text 11, "CANTINA", 132, rveY + 6, 255
    End If
    rveY = RIDE_Y%(rideLength)
    If rveY > -80 Then
        For rveX = RIDE_LEFT To RIDE_RIGHT - 8 Step 16
            Line (rveX, rveY - 14)-(rveX + 7, rveY - 11), _RGB(230, 236, 250), BF
            Line (rveX + 8, rveY - 10)-(rveX + 15, rveY - 7), _RGB(230, 236, 250), BF
        Next rveX
        If rideOver Then rveMood = RIDE_Mood%
        CAN_DrawPiece venRide + VEN_R_CUSTOMER, rveMood, 160 - venPiece(venRide + VEN_R_CUSTOMER).w \ 2, rveY - 16 - venPiece(venRide + VEN_R_CUSTOMER).h
    End If
End Sub

Function RIDE_Mood%
    Select Case RIDE_Stars%
        Case Is >= 4 : RIDE_Mood% = 1
        Case Is <= 2 : RIDE_Mood% = 2
        Case Else : RIDE_Mood% = 0
    End Select
End Function

Sub RIDE_DrawBike
    Dim rvbCell As Integer, rvbX As Single, rvbI As Integer, rvbAge As Long, rvbA As Single
    rvbX = rideX
    rvbCell = (Int(rideD) \ 14) And 1
    If rideDown > 0 Then
        rvbCell = 4
    ElseIf rideVX < -0.9 Then
        rvbCell = 2
    ElseIf rideVX > 0.9 Then
        rvbCell = 3
    End If
    ' it rattles; a slick makes it weave
    If rideDown = 0 And rideV > 0 Then rvbX = rvbX + ((Int(rideD) \ 9) And 1) * 0.6
    If rideSkid > 0 Then rvbX = rvbX + Sin(rideSkid * 0.8) * 3
    If rideSafe > 0 And rideDown = 0 Then CAN_Ring Int(rideX), RIDE_BIKE_Y, 19, _RGB(130, 200, 255)
    RIDE_Piece VEN_R_BIKE, rvbCell, rvbX, rideD
    rvbAge = rideT - rideSpillT
    If rvbAge < 0 Or rvbAge > 40 Then Exit Sub
    For rvbI = 1 To rideSpillN
        rvbA = 0.9 + rvbI * 1.5
        CAN_DrawPiece venRide + VEN_R_FOOD, 0, Int(rideX + Cos(rvbA) * rvbAge * 1.1) - 6, Int(RIDE_BIKE_Y - 8 - Sin(rvbA) * rvbAge * 1.1 + rvbAge * rvbAge * 0.03) - 6
    Next rvbI
End Sub

' Along the top: the clock, the food's warmth with a mark where it stops being hot, the items; under
' them how far it is.
Sub RIDE_DrawStrip
    Dim rvtS As Integer, rvtPal As Integer, rvtW As Integer, rvtI As Integer, rvtC As Long, rvtTxt As String, rvtP As Integer
    Line (0, 0)-(VEN_W - 1, RIDE_TOP - 1), _RGB(4, 8, 26), BF
    rvtS = rideLimit \ 60
    If rideT > 0 Then rvtS = -Int(-(rideLimit - rideT) / 60)
    If rvtS <= 10 Then
        rvtPal = 12
    ElseIf rvtS <= 20 Then
        rvtPal = 14
    Else
        rvtPal = 15
    End If
    rvtTxt = LTrim$(Str$(rvtS)) : If Len(rvtTxt) < 2 Then rvtTxt = "0" + rvtTxt
    UI_Text 11, "TIME", 6, 0, 255
    UI_Text rvtPal, rvtTxt, 42, 0, 255
    UI_Text 11, "HEAT", 74, 0, 255
    rvtW = Int(RIDE_Warm! * 0.8 + 0.5)
    If RIDE_Warm! >= rideHot Then rvtC = _RGB(255, 150, 50) Else rvtC = _RGB(110, 170, 255)
    Line (109, 3)-(191, 12), _RGB(0, 130, 210), B
    If rvtW > 0 Then Line (110, 4)-(109 + rvtW, 11), rvtC, BF
    Line (110 + rideHot * 0.8, 2)-(110 + rideHot * 0.8, 13), _RGB(255, 255, 255)
    rvtP = venRide + VEN_R_FOOD
    For rvtI = 1 To rideItems
        CAN_DrawPiece rvtP, (rvtI > rideItems - rideLost) And 1, 312 - rideItems * 15 + (rvtI - 1) * 15, 2
    Next rvtI
    Line (0, RIDE_TOP - 3)-(VEN_W - 1, RIDE_TOP - 1), _RGB(20, 34, 66), BF
    Line (0, RIDE_TOP - 3)-(Int((VEN_W - 1) * rideD / rideLength), RIDE_TOP - 1), _RGB(0, 190, 230), BF
End Sub

' The count-in: the cook with the bag, his line, and the keys.
Sub RIDE_DrawHandover
    Dim rvhN As Integer, rvhTxt As String
    RIDE_Panel 50, 162
    CAN_DrawPiece VEN_COOK, 1, 14, 56
    CAN_DrawPiece venRide + VEN_R_FOOD, 0, 58, 90
    UI_Text 11, GTEXT_Var$("cook_name"), 80, 64, 255
    rvhN = (-rideT - 1) \ (rideCountIn \ 4) + 1
    If rvhN > 3 Then rvhTxt = "GET READY" Else rvhTxt = LTrim$(Str$(rvhN))
    If rideT = 0 Then rvhTxt = "GO!"
    UI_Text 14, rvhTxt, 80, 86, 255
    UI_TextCentered 15, CAN_SayText$, 124, 255
    UI_TextCentered 10, CAN_Line$("cantina_ride_how"), 142, 255
End Sub

Sub RIDE_DrawNews
    Dim rvnTxt As String, rvnPal As Integer, rvnWho As Integer
    If rideT < 40 Then CAN_Banner "GO!", 40, 10 : Exit Sub
    rvnPal = 12
    If rideT - rideBumpT < 50 Then
        rvnTxt = "CRASH!" : rvnWho = -1
    ElseIf rideSkid > 0 Then
        rvnTxt = "SLICK!" : rvnPal = 14 : rvnWho = -1
    End If
    If rvnWho And rideSpillN > 0 And rideT - rideSpillT < 50 Then rvnTxt = rvnTxt + " " + LTrim$(Str$(rideSpillN)) + " SPILLED"
    If rvnTxt <> "" Then CAN_Banner rvnTxt, 40, rvnPal
End Sub

Sub RIDE_Panel (rvqY1 As Integer, rvqY2 As Integer)
    Line (4, rvqY1)-(315, rvqY2), _RGBA(4, 8, 26, 200), BF   ' or the road shows through the text
    UI_Panel 4, rvqY1, 315, rvqY2
End Sub

' At the door: the rating and what the customer says, over his head.
Sub RIDE_DrawDoor
    Dim rvoTxt As String
    RIDE_Panel 30, 94
    UI_Text 11, VEN_Key$("customer_name"), 12, 36, 255
    If rideLate Then rvoTxt = "TOO LATE" Else rvoTxt = "DELIVERED"
    UI_Text 14, rvoTxt, 304 - Len(rvoTxt) * 8, 36, 255
    RIDE_DrawStars 160, 60, RIDE_Stars%
    UI_TextCentered 15, CAN_SayText$, 72, 255
End Sub

Sub RIDE_DrawStars (rvrX As Integer, rvrY As Integer, rvrN As Integer)
    Dim rvrI As Integer, rvrJ As Integer, rvrC As Long, rvrX0 As Integer
    For rvrI = 1 To 5
        If rvrI <= rvrN Then rvrC = _RGB(255, 214, 70) Else rvrC = _RGB(52, 60, 92)
        rvrX0 = rvrX + (rvrI - 3) * 18
        For rvrJ = 0 To 5
            Line (rvrX0 - rvrJ \ 2, rvrY - 7 + rvrJ)-(rvrX0 + rvrJ \ 2, rvrY - 7 + rvrJ), rvrC
        Next rvrJ
        For rvrJ = 0 To 3
            Line (rvrX0 - 7 + rvrJ, rvrY - 2 + rvrJ)-(rvrX0 + 7 - rvrJ, rvrY - 2 + rvrJ), rvrC
        Next rvrJ
        For rvrJ = 0 To 4
            Line (rvrX0 - 4 - rvrJ \ 3, rvrY + 2 + rvrJ)-(rvrX0 - 1 - rvrJ, rvrY + 2 + rvrJ), rvrC
            Line (rvrX0 + 1 + rvrJ, rvrY + 2 + rvrJ)-(rvrX0 + 4 + rvrJ \ 3, rvrY + 2 + rvrJ), rvrC
        Next rvrJ
    Next rvrI
End Sub

' The payslip's own lines: what was carried, and the rating in place of the kitchen's verdict.
Sub RIDE_DrawTotals (rvuY As Integer)
    UI_TextCentered 8, LTrim$(Str$(rideItems)) + " ITEMS  " + LTrim$(Str$(rideItems - rideLost)) + " DELIVERED  " + LTrim$(Str$(rideLost)) + " SPILLED", rvuY, 255
End Sub

Sub RIDE_DrawRating (rvwY As Integer)
    UI_Text 11, "RATING", 78, rvwY, 255
    RIDE_DrawStars 184, rvwY + 8, RIDE_Stars%
End Sub

' ---- placeholder art ----

Sub RIDE_Art (rviImg As Long, rviWhich As Integer, rviCell As Integer)
    Dim rviX As Integer, rviY As Integer, rviI As Integer, rviC As Long, rviL As Integer
    _Dest rviImg
    Select Case rviWhich
        Case VEN_R_STREET
            rideDressed = -1
            ' floor plates, walls with shop fronts; its top edge meets its bottom one
            Line (0, 0)-(319, 239), _RGB(46, 50, 66), BF
            For rviY = 0 To 239 Step 40
                Line (RIDE_LEFT, rviY)-(RIDE_RIGHT, rviY), _RGB(38, 42, 56)
                For rviX = RIDE_LEFT + ((rviY \ 40) And 1) * 29 To RIDE_RIGHT Step 58
                    Line (rviX, rviY)-(rviX, rviY + 39), _RGB(38, 42, 56)
                    PSet (rviX + 3, rviY + 3), _RGB(74, 80, 102)
                Next rviX
            Next rviY
            For rviI = 0 To 1
                rviX = rviI * (RIDE_RIGHT + 1)
                Line (rviX, 0)-(rviX + RIDE_LEFT - 1, 239), _RGB(24, 22, 38), BF
                For rviY = 0 To 239 Step 60
                    Select Case (rviY \ 60 + rviI * 2) And 3
                        Case 0 : rviC = _RGB(120, 60, 50)
                        Case 1 : rviC = _RGB(50, 96, 110)
                        Case 2 : rviC = _RGB(98, 82, 44)
                        Case 3 : rviC = _RGB(80, 56, 110)
                    End Select
                    Line (rviX + 6, rviY + 6)-(rviX + 36, rviY + 50), rviC, BF
                    Line (rviX + 6, rviY + 6)-(rviX + 36, rviY + 50), _RGB(14, 12, 24), B
                    Line (rviX + 12, rviY + 14)-(rviX + 30, rviY + 30), _RGB(200, 180, 120), BF
                    Line (rviX + 21, rviY + 14)-(rviX + 21, rviY + 30), _RGB(90, 76, 60)
                    Line (rviX + 12, rviY + 36)-(rviX + 30, rviY + 40), _RGB(14, 12, 24), BF
                Next rviY
            Next rviI
            For rviY = 0 To 239 Step 20
                Line (RIDE_LEFT - 3, rviY)-(RIDE_LEFT - 1, rviY + 9), _RGB(220, 180, 50), BF
                Line (RIDE_RIGHT + 1, rviY)-(RIDE_RIGHT + 3, rviY + 9), _RGB(220, 180, 50), BF
                Line (RIDE_LEFT - 3, rviY + 10)-(RIDE_LEFT - 1, rviY + 19), _RGB(30, 28, 30), BF
                Line (RIDE_RIGHT + 1, rviY + 10)-(RIDE_RIGHT + 3, rviY + 19), _RGB(30, 28, 30), BF
            Next rviY
        Case VEN_R_BIKE
            If rviCell = 4 Then
                Line (2, 20)-(21, 22), _RGB(200, 60, 50), BF
                CAN_Disc 4, 24, 3, _RGB(20, 20, 28) : CAN_Disc 20, 24, 3, _RGB(20, 20, 28)
                Line (8, 6)-(17, 15), _RGB(70, 110, 190), BF
                CAN_Disc 5, 10, 4, _RGB(240, 200, 80)
                Line (15, 23)-(22, 30), _RGB(220, 130, 50), BF
                Exit Sub
            End If
            rviL = 0
            If rviCell = 2 Then rviL = -3
            If rviCell = 3 Then rviL = 3
            Line (11 + rviL, 1)-(13 + rviL, 9), _RGB(20, 20, 28), BF
            Line (11, 24)-(13, 31), _RGB(20, 20, 28), BF
            Line (11 + rviL \ 2, 8)-(13 + rviL \ 2, 26), _RGB(200, 60, 50), BF
            Line (5 + rviL, 7)-(19 + rviL, 8), _RGB(190, 200, 220), BF
            ' the bag on its rack, in front so it stays in sight
            Line (6 + rviL, 9)-(18 + rviL, 15), _RGB(220, 130, 50), BF
            Line (6 + rviL, 9)-(18 + rviL, 15), _RGB(120, 60, 20), B
            Line (8 + rviL \ 2, 16)-(16 + rviL \ 2, 25), _RGB(70, 110, 190), BF
            CAN_Disc 12 + rviL \ 2, 20, 4, _RGB(240, 200, 80)
            If rviCell = 0 Then
                Line (6, 21)-(7, 26), _RGB(40, 60, 110), BF : Line (17, 18)-(18, 22), _RGB(40, 60, 110), BF
            Else
                Line (6, 18)-(7, 22), _RGB(40, 60, 110), BF : Line (17, 21)-(18, 26), _RGB(40, 60, 110), BF
            End If
        Case VEN_R_FORKLIFT
            ' cell 0 drives left, cell 1 right
            Line (8, 4)-(23, 23), _RGB(230, 160, 40), BF
            Line (8, 4)-(23, 23), _RGB(90, 56, 10), B
            Line (12, 8)-(19, 19), _RGB(40, 44, 60), BF
            CAN_Disc 16, 14, 3, _RGB(120, 200, 130)
            For rviI = 0 To 1
                If rviCell = 0 Then rviX = 0 Else rviX = 24
                Line (rviX, 7 + rviI * 11)-(rviX + 7, 9 + rviI * 11), _RGB(200, 206, 220), BF
                Line (10 + rviI * 9, 1)-(13 + rviI * 9, 3), _RGB(20, 20, 28), BF
                Line (10 + rviI * 9, 24)-(13 + rviI * 9, 26), _RGB(20, 20, 28), BF
            Next rviI
        Case VEN_R_TUG
            Line (3, 3)-(20, 23), _RGB(210, 210, 90), BF
            Line (3, 3)-(20, 23), _RGB(90, 90, 20), B
            Line (6, 5)-(17, 10), _RGB(60, 90, 120), BF
            CAN_Disc 12, 16, 4, _RGB(190, 110, 160)
            Line (0, 5)-(2, 10), _RGB(20, 20, 28), BF : Line (21, 5)-(23, 10), _RGB(20, 20, 28), BF
            Line (0, 17)-(2, 22), _RGB(20, 20, 28), BF : Line (21, 17)-(23, 22), _RGB(20, 20, 28), BF
        Case VEN_R_CART
            Line (11, 0)-(12, 23), _RGB(150, 156, 176), BF
            Line (2, 2)-(21, 21), _RGB(110, 116, 140), BF
            Line (2, 2)-(21, 21), _RGB(40, 44, 60), B
            Line (4, 4)-(11, 12), _RGB(150, 80, 50), BF
            Line (13, 4)-(19, 10), _RGB(60, 120, 90), BF
            Line (4, 14)-(9, 19), _RGB(170, 60, 90), BF
            Line (11, 12)-(19, 19), _RGB(80, 90, 170), BF
        Case VEN_R_SLICK
            For rviY = -9 To 9
                rviX = Int(22 * Sqr(1 - rviY * rviY / 90)) + (rviY And 3) - 1
                rviC = 23 + rviX - (rviY And 1) * 3
                Line (24 - rviX, 10 + rviY)-(rviC, 10 + rviY), _RGB(122, 96, 170)   ' a rim, to stand out on the floor
                If Abs(rviY) < 9 Then Line (26 - rviX, 10 + rviY)-(rviC - 2, 10 + rviY), _RGB(14, 12, 26)
            Next rviY
            Line (12, 6)-(26, 7), _RGB(110, 70, 160), BF
            Line (18, 9)-(36, 9), _RGB(60, 140, 160)
            Line (14, 12)-(22, 12), _RGB(90, 160, 110)
        Case VEN_R_PICKET
            rviI = rviCell * 2
            Line (4, 1 + rviI)-(16, 9 + rviI), _RGB(246, 238, 200), BF
            Line (4, 1 + rviI)-(16, 9 + rviI), _RGB(120, 60, 40), B
            Line (7, 4 + rviI)-(13, 4 + rviI), _RGB(200, 40, 40) : Line (7, 6 + rviI)-(11, 6 + rviI), _RGB(200, 40, 40)
            Line (10, 10 + rviI)-(10, 18), _RGB(150, 110, 70)
            Line (4, 16)-(16, 25), _RGB(180, 90, 50), BF
            CAN_Disc 10, 20, 4, _RGB(110, 170, 200)
        Case VEN_R_CUSTOMER
            If rviCell = 2 Then rviC = _RGB(200, 110, 110) Else rviC = _RGB(170, 140, 210)
            Line (12, 38)-(35, 63), _RGB(60, 110, 100), BF
            Line (22, 38)-(25, 63), _RGB(200, 210, 190), BF
            CAN_Disc 24, 24, 14, rviC
            Line (14, 6)-(16, 14), rviC, BF : Line (32, 6)-(34, 14), rviC, BF
            CAN_Disc 15, 5, 3, _RGB(250, 250, 240) : CAN_Disc 33, 5, 3, _RGB(250, 250, 240)
            CAN_Disc 15, 5, 1, _RGB(20, 20, 40) : CAN_Disc 33, 5, 1, _RGB(20, 20, 40)
            Select Case rviCell
                Case 0 : Line (19, 28)-(29, 29), _RGB(60, 30, 60), BF
                Case 1
                    Line (18, 26)-(30, 28), _RGB(60, 30, 60), BF : Line (20, 29)-(28, 30), _RGB(60, 30, 60), BF
                Case 2
                    Line (19, 30)-(29, 31), _RGB(60, 20, 30), BF : Line (18, 31)-(19, 33), _RGB(60, 20, 30), BF : Line (29, 31)-(30, 33), _RGB(60, 20, 30), BF
            End Select
            If rviCell = 1 Then
                Line (6, 34)-(11, 48), _RGB(60, 110, 100), BF : Line (36, 34)-(41, 48), _RGB(60, 110, 100), BF
            Else
                Line (8, 40)-(11, 56), _RGB(60, 110, 100), BF : Line (36, 40)-(39, 56), _RGB(60, 110, 100), BF
            End If
        Case VEN_R_FOOD
            ' a soup tub; the second cell is a lost one
            If rviCell = 0 Then
                Line (2, 3)-(9, 10), _RGB(236, 226, 200), BF
                Line (1, 2)-(10, 3), _RGB(220, 90, 50), BF
                Line (2, 6)-(9, 7), _RGB(220, 90, 50), BF
            Else
                Line (2, 3)-(9, 10), _RGB(60, 66, 92), B
                Line (1, 2)-(10, 2), _RGB(60, 66, 92)
            End If
    End Select
End Sub
