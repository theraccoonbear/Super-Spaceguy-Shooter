' cantinaroom.bas -- draws the cantina's room (#538): Oil Spell on the stage, the bar, the job board,
' the door and the text panel. Spots, input and lines are in cantinalogic.bas.
'
' Placeholder art, built once by CAN_BuildRoomArt into the canImg() slots listed in cantina.bas, where
' final art replaces it. The band moves with canBeat, its place in the song; the lights behind it only
' drift and fade slowly: nothing here may flash, for photosensitive players.
' Local variable prefix: cr*

Const CAN_BAND_N   = 4
Const CAN_LIGHT_W  = 117
Const CAN_LIGHT_H  = 78
Const CAN_FLOOR_Y  = 112
Const CAN_PANEL_Y  = 176

Dim Shared canLight As Long, canBlob(0 To 3) As Long
Dim Shared canRoomT As Long   ' frames in the room

' One frame of the band's clock. Interactive, it follows what is heard: the song's position less what
' is still in the sound buffer, eased. A scripted run counts frames, so its pictures always repeat.
Sub CAN_BandTick
    Dim crtAt As Double, crtOff As Double
    canRoomT = canRoomT + 1
    If iscActive Or musCurCue < 0 Then canBeat = canBeat + 2 / 60 : Exit Sub
    crtAt = (musCuePos - _SndRawLen * SAMPLE_RATE) / (CDbl(musStepDur) * musCueDiv(musCurCue))
    If crtAt < 0 Then crtAt = 0
    crtOff = crtAt - canBeat
    If Abs(crtOff) > 2 Then canBeat = crtAt Else canBeat = canBeat + musCueBPM(musCurCue) / 3600 + crtOff * 0.1
End Sub

Sub CAN_DrawRoom
    CAN_DrawLights
    _PutImage (0, 0), canImg(CAN_IMG_ROOM), backBuffer
    CAN_DrawBand
    CAN_DrawBar
    CAN_DrawBoard
    CAN_DrawGuests
    CAN_DrawSpot
    CAN_DrawPanel
End Sub

' The oil show behind the band: four soft blots drifting over each other, each taking 15 s or more to
' come round. The room's picture is clear where it shows.
Sub CAN_DrawLights
    Dim crlI As Integer, crlX As Integer, crlY As Integer, crlR As Integer
    _Dest canLight
    Line (0, 0)-(CAN_LIGHT_W - 1, CAN_LIGHT_H - 1), _RGB(16, 8, 34), BF
    For crlI = 0 To 3
        crlX = CAN_LIGHT_W / 2 + Cos(canRoomT * (0.0043 + crlI * 0.0009) + crlI * 1.7) * 44
        crlY = CAN_LIGHT_H / 2 + Sin(canRoomT * (0.0061 - crlI * 0.0008) + crlI * 2.3) * 24
        crlR = 38 + Sin(canRoomT * 0.0068 + crlI * 1.6) * 9
        _PutImage (crlX - crlR, crlY - crlR)-(crlX + crlR, crlY + crlR), canBlob(crlI), canLight
    Next crlI
    _Dest backBuffer
    _PutImage (10, 26), canLight, backBuffer
End Sub

Sub CAN_DrawBand
    Dim crbName As String, crbW As Integer, crbImg As Integer
    crbName = GTEXT_Var$("band_name")
    CAN_DrawMember 2, 72, 44, Int(canBeat * 2) And 1
    crbW = Len(crbName) * 4 + 6
    Line (68 - crbW, 27)-(68 + crbW, 44), _RGB(20, 8, 24), BF
    Line (68 - crbW, 27)-(68 + crbW, 44), _RGB(200, 60, 90), B
    UI_Text 14, crbName, 69 - Len(crbName) * 4, 28, 255
    CAN_DrawMember 0, 6, 48, Int(canBeat) And 1
    CAN_DrawMember 3, 84, 48, Int(canBeat + 0.5) And 1
    crbImg = CAN_IMG_BAND + 2 + (Int(canBeat) And 1)
    If canSaySet = CAN_SAY_LEADER And canSayKey <> "" And canSayT < Len(CAN_SayText$) * 4 Then
        If (canSayT \ 7) And 1 Then crbImg = CAN_IMG_TALK Else crbImg = CAN_IMG_BAND + 2
    End If
    _PutImage (42, 50), canImg(crbImg), backBuffer
End Sub

' A member sinks up to 2 px just after each beat: a nod that lands on it.
Sub CAN_DrawMember (crmM As Integer, crmX As Integer, crmY As Integer, crmPose As Integer)
    Dim crmF As Double
    crmF = canBeat - Int(canBeat)
    _PutImage (crmX, crmY + Int(2.99 * (1 - crmF) * (1 - crmF))), canImg(CAN_IMG_BAND + crmM * 2 + crmPose), backBuffer
End Sub

Sub CAN_DrawBar
    Dim crkBob As Integer, crkMood As Integer
    crkBob = (canRoomT \ 24) And 1
    If canSaySet <> CAN_SAY_LEADER And canSayKey <> "" Then
        If canSayT < Len(CAN_SayText$) * 4 Then crkBob = (canSayT \ 7) And 1
        If canSaySet = CAN_SAY_DONE Then crkMood = 1
        If canSaySet = CAN_SAY_QUIT Then crkMood = 2
    End If
    _PutImage (200, 38 + crkBob), canImg(CAN_IMG_COOK + crkMood), backBuffer
    _PutImage (136, 88), canImg(CAN_IMG_BAR), backBuffer
End Sub

Sub CAN_DrawBoard
    Dim crjC As Long
    If canDone Then crjC = _RGB(150, 220, 160) Else crjC = _RGB(246, 238, 200)
    Line (222, 127)-(274, 161), crjC, BF
    CAN_Disc 248, 127, 2, _RGB(220, 50, 50)
    If canDone Then
        FONT_PrintAlpha fontPalette(0), backBuffer, "SHIFT", 228, 129, 255
        FONT_PrintAlpha fontPalette(0), backBuffer, "DONE", 232, 144, 255
    Else
        FONT_PrintAlpha fontPalette(0), backBuffer, "HELP", 232, 129, 255
        FONT_PrintAlpha fontPalette(0), backBuffer, "WANTED", 224, 144, 255
    End If
End Sub

' Three heads at a table, seen from behind, nodding along at half time.
Sub CAN_DrawGuests
    Dim crgI As Integer, crgX As Integer, crgY As Integer, crgC As Long
    Line (70, 160)-(200, 175), _RGB(58, 34, 30), BF
    Line (70, 160)-(200, 161), _RGB(120, 76, 50), BF
    For crgI = 0 To 2
        crgX = 92 + crgI * 42
        crgY = 146 + (Int(canBeat / 2 + crgI * 0.34) And 1)
        Select Case crgI
            Case 0
                crgC = _RGB(70, 120, 90)
                Line (crgX - 6, crgY - 8)-(crgX - 9, crgY - 18), crgC : Line (crgX + 6, crgY - 8)-(crgX + 9, crgY - 18), crgC
                CAN_Disc crgX - 9, crgY - 19, 2, _RGB(200, 210, 120) : CAN_Disc crgX + 9, crgY - 19, 2, _RGB(200, 210, 120)
            Case 1
                crgC = _RGB(120, 76, 130)
                CAN_Disc crgX - 11, crgY - 2, 4, crgC : CAN_Disc crgX + 11, crgY - 2, 4, crgC
            Case 2
                crgC = _RGB(150, 100, 60)
                Line (crgX - 9, crgY - 12)-(crgX + 9, crgY - 8), _RGB(50, 60, 90), BF
        End Select
        Line (crgX - 13, crgY + 12)-(crgX + 13, 175), _RGB(34, 40, 66), BF
        CAN_Disc crgX, crgY + 14, 10, _RGB(34, 40, 66)
        CAN_Disc crgX, crgY, 10, crgC
    Next crgI
End Sub

' Corner brackets round the spot that ENTER acts on, with arrows where LEFT and RIGHT go.
Sub CAN_DrawSpot
    Dim crsX1 As Integer, crsY1 As Integer, crsX2 As Integer, crsY2 As Integer, crsC As Long, crsI As Integer
    Select Case canSpot
        Case CAN_SPOT_EXIT : crsX1 = 6 : crsY1 = 118 : crsX2 = 50 : crsY2 = 170
        Case CAN_SPOT_STAGE : crsX1 = 6 : crsY1 = 22 : crsX2 = 130 : crsY2 = 116
        Case CAN_SPOT_BAR : crsX1 = 134 : crsY1 = 46 : crsX2 = 313 : crsY2 = 114
        Case CAN_SPOT_BOARD : crsX1 = 214 : crsY1 = 118 : crsX2 = 282 : crsY2 = 170
    End Select
    crsC = _RGB(255, 226, 90)
    For crsI = 0 To 1
        Line (crsX1, crsY1 + crsI)-(crsX1 + 10, crsY1 + crsI), crsC : Line (crsX2 - 10, crsY1 + crsI)-(crsX2, crsY1 + crsI), crsC
        Line (crsX1, crsY2 - crsI)-(crsX1 + 10, crsY2 - crsI), crsC : Line (crsX2 - 10, crsY2 - crsI)-(crsX2, crsY2 - crsI), crsC
        Line (crsX1 + crsI, crsY1)-(crsX1 + crsI, crsY1 + 10), crsC : Line (crsX2 - crsI, crsY1)-(crsX2 - crsI, crsY1 + 10), crsC
        Line (crsX1 + crsI, crsY2 - 10)-(crsX1 + crsI, crsY2), crsC : Line (crsX2 - crsI, crsY2 - 10)-(crsX2 - crsI, crsY2), crsC
    Next crsI
    For crsI = 0 To 3
        Line (crsX1 - 5 + crsI, (crsY1 + crsY2) \ 2 - crsI)-(crsX1 - 5 + crsI, (crsY1 + crsY2) \ 2 + crsI), crsC
        Line (crsX2 + 5 - crsI, (crsY1 + crsY2) \ 2 - crsI)-(crsX2 + 5 - crsI, (crsY1 + crsY2) \ 2 + crsI), crsC
    Next crsI
End Sub

Sub CAN_DrawPanel
    Dim crpWho As String, crpTxt As String, crpAct As String, crpPal As Integer
    UI_Panel 4, CAN_PANEL_Y, 315, 235
    crpTxt = CAN_SayText$ : crpPal = 15
    If crpTxt = "" Then
        crpTxt = CAN_SpotText$ : crpPal = 9
        Select Case canSpot
            Case CAN_SPOT_EXIT : crpWho = "THE EXIT"
            Case CAN_SPOT_STAGE : crpWho = "THE STAGE"
            Case CAN_SPOT_BAR : crpWho = "THE BAR"
            Case CAN_SPOT_BOARD : crpWho = "THE JOB BOARD"
        End Select
    ElseIf canSaySet = CAN_SAY_LEADER Then
        crpWho = "THE SINGER"
    Else
        crpWho = "THE COOK"
    End If
    Select Case canSpot
        Case CAN_SPOT_EXIT : crpAct = " LEAVE"
        Case CAN_SPOT_BOARD : If canDone Then crpAct = " ASK" Else crpAct = " WORK"
        Case Else : crpAct = " TALK"
    End Select
    UI_Text 11, crpWho, 12, 180, 255
    UI_Text crpPal, crpTxt, 12, 197, 255
    crpAct = UI_Tok$("ENTER", E3D_ACT_CONFIRM) + crpAct
    If INP_LastDevice% = INP_DEV_PAD Then
        crpAct = crpAct + "  " + UI_Tok$("B", E3D_ACT_BACK) + " LEAVE  " + UI_Tok$("ESC", E3D_ACT_PAUSE) + " MENU"
    Else
        crpAct = "LEFT/RIGHT MOVE  " + crpAct + "  " + UI_Tok$("ESC", E3D_ACT_PAUSE) + " MENU"
    End If
    UI_PromptsAt crpAct, INP_LastDevice%, 12, 216, 8, 255, -1
End Sub

' ---- placeholder art ----

Sub CAN_BuildRoomArt
    Dim craM As Integer, craP As Integer
    canImg(CAN_IMG_ROOM) = _NewImage(320, 240, 32)
    CAN_ArtRoom canImg(CAN_IMG_ROOM)
    canImg(CAN_IMG_BAR) = _NewImage(176, 24, 32)
    CAN_ArtBar canImg(CAN_IMG_BAR)
    For craM = 0 To CAN_BAND_N - 1
        For craP = 0 To 1
            canImg(CAN_IMG_BAND + craM * 2 + craP) = _NewImage(48, 64, 32)
            Select Case craM
                Case 0 : CAN_ArtGuitar canImg(CAN_IMG_BAND + craM * 2 + craP), craP
                Case 1 : CAN_ArtLeader canImg(CAN_IMG_BAND + craM * 2 + craP), craP, 0
                Case 2 : CAN_ArtDrums canImg(CAN_IMG_BAND + craM * 2 + craP), craP
                Case 3 : CAN_ArtBass canImg(CAN_IMG_BAND + craM * 2 + craP), craP
            End Select
        Next craP
    Next craM
    canImg(CAN_IMG_TALK) = _NewImage(48, 64, 32)
    CAN_ArtLeader canImg(CAN_IMG_TALK), 0, -1
    canLight = _NewImage(CAN_LIGHT_W, CAN_LIGHT_H, 32)
    For craM = 0 To 3
        canBlob(craM) = _NewImage(64, 64, 32)
    Next craM
    CAN_ArtBlob canBlob(0), 190, 40, 150
    CAN_ArtBlob canBlob(1), 20, 150, 160
    CAN_ArtBlob canBlob(2), 210, 120, 30
    CAN_ArtBlob canBlob(3), 80, 60, 210
End Sub

' A round blot, solid in the middle and clear at its edge.
Sub CAN_ArtBlob (crbImg As Long, crbR As Integer, crbG As Integer, crbB As Integer)
    Dim crbX As Integer, crbY As Integer, crbD As Single
    _Dest crbImg
    _DontBlend crbImg
    For crbY = 0 To 63
        For crbX = 0 To 63
            crbD = Sqr((crbX - 31.5) * (crbX - 31.5) + (crbY - 31.5) * (crbY - 31.5)) / 32
            If crbD < 1 Then PSet (crbX, crbY), _RGBA(crbR, crbG, crbB, 190 * (0.5 + 0.5 * Cos(crbD * 3.14159)))
        Next crbX
    Next crbY
    _Blend crbImg
End Sub

Sub CAN_ArtRoom (crrImg As Long)
    Dim crrI As Integer, crrX As Integer, crrY As Integer, crrC As Long
    _Dest crrImg
    ' wall panels, a lamp-lit band under the ceiling
    Line (0, 0)-(319, 239), _RGB(26, 16, 34), BF
    For crrX = 0 To 319 Step 20
        Line (crrX, 14)-(crrX + 18, CAN_FLOOR_Y - 1), _RGB(40, 25, 46), BF
    Next crrX
    Line (0, 0)-(319, 13), _RGB(14, 9, 22), BF
    Line (0, 13)-(319, 13), _RGB(90, 56, 60)
    ' floor boards
    Line (0, CAN_FLOOR_Y)-(319, 239), _RGB(52, 32, 34), BF
    For crrY = CAN_FLOOR_Y To 239 Step 11
        Line (0, crrY)-(319, crrY), _RGB(34, 20, 26)
        For crrX = (crrY * 7) Mod 64 To 319 Step 64
            Line (crrX, crrY)-(crrX, crrY + 10), _RGB(34, 20, 26)
        Next crrX
    Next crrY
    ' the stage: a hole for the lights, curtains, the boards
    _DontBlend crrImg
    Line (10, 26)-(9 + CAN_LIGHT_W, 25 + CAN_LIGHT_H), _RGBA(0, 0, 0, 0), BF
    _Blend crrImg
    Line (8, 23)-(128, 26), _RGB(120, 30, 50), BF
    For crrX = 0 To 5
        If crrX And 1 Then crrC = _RGB(100, 22, 42) Else crrC = _RGB(140, 34, 56)
        Line (8 + crrX, 26)-(8 + crrX, 103), crrC : Line (128 - crrX, 26)-(128 - crrX, 103), crrC
    Next crrX
    Line (8, 104)-(128, 116), _RGB(96, 62, 44), BF
    Line (8, 104)-(128, 105), _RGB(170, 118, 76), BF
    For crrX = 24 To 120 Step 16
        Line (crrX, 106)-(crrX, 116), _RGB(66, 40, 32)
    Next crrX
    ' the bar's back shelves and bottles
    Line (142, 48)-(306, 100), _RGB(20, 14, 30), BF
    For crrI = 0 To 1
        Line (142, 66 + crrI * 20)-(306, 67 + crrI * 20), _RGB(130, 88, 52), BF
        For crrX = 0 To 17
            crrY = 6 + Int(BD_Hash!(crrX, crrI, GIG_SALT) * 8)
            Select Case Int(BD_Hash!(crrX, crrI, GIG_SALT + 1) * 4)
                Case 0 : crrC = _RGB(60, 150, 110)
                Case 1 : crrC = _RGB(170, 90, 50)
                Case 2 : crrC = _RGB(70, 100, 180)
                Case 3 : crrC = _RGB(150, 60, 120)
            End Select
            Line (146 + crrX * 9, 65 + crrI * 20 - crrY)-(150 + crrX * 9, 65 + crrI * 20), crrC, BF
            Line (147 + crrX * 9, 63 + crrI * 20 - crrY)-(149 + crrX * 9, 65 + crrI * 20 - crrY), crrC, BF
        Next crrX
    Next crrI
    ' the sign over the bar
    Line (188, 18)-(260, 37), _RGB(10, 8, 22), BF
    Line (188, 18)-(260, 37), _RGB(0, 170, 190), B
    FONT_PrintAlpha fontPalette(11), crrImg, "CANTINA", 197, 20, 255
    ' the door
    Line (8, 120)-(48, 170), _RGB(76, 84, 108), BF
    Line (12, 138)-(44, 170), _RGB(30, 36, 56), BF
    Line (28, 138)-(28, 170), _RGB(110, 120, 150)
    Line (11, 121)-(45, 136), _RGB(10, 30, 20), BF
    FONT_PrintAlpha fontPalette(10), crrImg, "EXIT", 12, 121, 255
    ' the board
    Line (216, 120)-(280, 168), _RGB(120, 80, 46), BF
    Line (219, 123)-(277, 165), _RGB(176, 128, 80), BF
End Sub

Sub CAN_ArtBar (crcImg As Long)
    Dim crcX As Integer
    _Dest crcImg
    Line (0, 0)-(175, 4), _RGB(186, 126, 74), BF
    Line (0, 0)-(175, 0), _RGB(236, 186, 120)
    Line (2, 5)-(173, 23), _RGB(92, 54, 40), BF
    For crcX = 6 To 160 Step 24
        Line (crcX, 8)-(crcX + 18, 20), _RGB(68, 38, 32), B
    Next crcX
    ' three cups
    For crcX = 14 To 38 Step 12
        Line (crcX, 0)-(crcX + 5, 3), _RGB(230, 236, 250), BF
    Next crcX
End Sub

' The guitarist: green, one eye, purple hair, a V guitar.
Sub CAN_ArtGuitar (crgImg As Long, crgP As Integer)
    Dim crgI As Integer, crgH As Integer
    _Dest crgImg
    crgH = crgP * 3
    Line (17, 50)-(21, 63), _RGB(24, 24, 40), BF : Line (27, 50)-(31, 63), _RGB(24, 24, 40), BF
    Line (15, 28)-(33, 51), _RGB(30, 28, 50), BF
    For crgI = 0 To 8
        Line (12 + crgI * 3, 8 + crgH)-(9 + crgI * 4 - crgP * 3, 34 + crgH), _RGB(120, 50, 170)
        Line (13 + crgI * 3, 8 + crgH)-(10 + crgI * 4 - crgP * 3, 34 + crgH), _RGB(120, 50, 170)
    Next crgI
    CAN_Disc 24, 18 + crgH, 9, _RGB(90, 180, 80)
    Line (14, 6 + crgH)-(34, 10 + crgH), _RGB(150, 70, 200), BF
    CAN_Disc 24, 17 + crgH, 4, _RGB(250, 250, 240)
    CAN_Disc 25, 18 + crgH, 1, _RGB(120, 20, 30)
    Line (20, 24 + crgH)-(28, 24 + crgH), _RGB(30, 60, 30)
    For crgI = 0 To 3
        Line (20, 40 + crgI)-(6, 50 + crgI), _RGB(220, 40, 60)
        Line (20, 40 + crgI)-(10, 34 + crgI), _RGB(220, 40, 60)
        Line (20, 40 + crgI \ 2)-(46, 30 + crgI \ 2), _RGB(210, 170, 110)
    Next crgI
    Line (15, 31)-(12 + crgP * 3, 43 + crgP * 3), _RGB(90, 180, 80)
    Line (16, 31)-(13 + crgP * 3, 43 + crgP * 3), _RGB(90, 180, 80)
    Line (33, 31)-(38 - crgP * 4, 34 + crgP), _RGB(90, 180, 80) : Line (33, 32)-(38 - crgP * 4, 35 + crgP), _RGB(90, 180, 80)
End Sub

' The leader: a pale horned face, a black robe, a bow tie, a microphone and a cup of tea.
Sub CAN_ArtLeader (creImg As Long, creP As Integer, creTalk As Integer)
    Dim creI As Integer
    _Dest creImg
    For creI = 0 To 33
        Line (16 - creI \ 4, 30 + creI)-(31 + creI \ 4, 30 + creI), _RGB(18, 14, 26)
    Next creI
    Line (24, 38)-(24, 63), _RGB(56, 46, 76)
    For creI = 0 To 2
        Line (15 + creI, 14)-(9 + creI, 2 + creP), _RGB(214, 200, 170)
        Line (30 + creI, 14)-(36 + creI, 2 + creP), _RGB(214, 200, 170)
    Next creI
    CAN_Disc 24, 19, 11, _RGB(232, 232, 226)
    Line (17, 13)-(20, 24), _RGB(26, 20, 34), BF : Line (28, 13)-(31, 24), _RGB(26, 20, 34), BF
    Line (18, 17)-(19, 19), _RGB(255, 210, 80), BF : Line (29, 17)-(30, 19), _RGB(255, 210, 80), BF
    If creTalk Then
        CAN_Disc 24, 26, 2, _RGB(120, 20, 40)
    Else
        Line (21, 26)-(27, 26), _RGB(90, 40, 50)
    End If
    Line (18, 31)-(23, 36), _RGB(220, 40, 60), BF : Line (25, 31)-(30, 36), _RGB(220, 40, 60), BF
    Line (23, 32)-(25, 35), _RGB(255, 120, 130), BF
    ' microphone hand, tea hand with the little finger out
    Line (15, 40)-(10, 33 - creP), _RGB(18, 14, 26) : Line (16, 41)-(11, 34 - creP), _RGB(18, 14, 26)
    CAN_Disc 10, 32 - creP, 2, _RGB(232, 232, 226)
    Line (11, 28 - creP)-(13, 32 - creP), _RGB(120, 126, 150), BF
    CAN_Disc 13, 27 - creP, 2, _RGB(190, 196, 216)
    Line (33, 40)-(38, 44), _RGB(18, 14, 26) : Line (33, 41)-(38, 45), _RGB(18, 14, 26)
    CAN_Disc 39, 43, 2, _RGB(232, 232, 226)
    Line (38, 36 + creP)-(44, 41), _RGB(250, 250, 255), BF
    Line (38, 36 + creP)-(44, 36 + creP), _RGB(150, 90, 40)
End Sub

' The drummer: red, four arms, behind a kit.
Sub CAN_ArtDrums (crdImg As Long, crdP As Integer)
    Dim crdRed As Long, crdA As Integer, crdB As Integer
    _Dest crdImg
    crdRed = _RGB(200, 70, 50)
    crdA = crdP * 12 : crdB = 12 - crdA
    Line (17, 26)-(31, 44), _RGB(40, 34, 60), BF
    CAN_Disc 24, 18, 9, crdRed
    Line (19, 15)-(22, 17), _RGB(255, 240, 160), BF : Line (26, 15)-(29, 17), _RGB(255, 240, 160), BF
    Line (19, 22)-(29, 24), _RGB(250, 250, 250), BF
    Line (24, 22)-(24, 24), _RGB(90, 30, 30)
    Line (18, 28)-(6, 18 + crdA), crdRed : Line (18, 29)-(6, 19 + crdA), crdRed
    Line (30, 28)-(42, 18 + crdB), crdRed : Line (30, 29)-(42, 19 + crdB), crdRed
    Line (18, 34)-(10, 26 + crdB), crdRed : Line (18, 35)-(10, 27 + crdB), crdRed
    Line (30, 34)-(38, 26 + crdA), crdRed : Line (30, 35)-(38, 27 + crdA), crdRed
    Line (6, 18 + crdA)-(1, 12 + crdA), _RGB(240, 220, 170) : Line (42, 18 + crdB)-(47, 12 + crdB), _RGB(240, 220, 170)
    Line (0, 30)-(12, 31), _RGB(230, 190, 80), BF : Line (36, 30)-(47, 31), _RGB(230, 190, 80), BF
    Line (6, 32)-(6, 60), _RGB(130, 136, 160) : Line (42, 32)-(42, 60), _RGB(130, 136, 160)
    Line (8, 40)-(18, 49), _RGB(60, 90, 170), BF : Line (8, 39)-(18, 40), _RGB(230, 230, 240), BF
    Line (30, 40)-(40, 49), _RGB(60, 90, 170), BF : Line (30, 39)-(40, 40), _RGB(230, 230, 240), BF
    CAN_Disc 24, 52, 11, _RGB(60, 90, 170)
    CAN_Disc 24, 52, 9, _RGB(230, 230, 220)
End Sub

' The bassist: blue, a hood of tentacles, a long bass.
Sub CAN_ArtBass (crhImg As Long, crhP As Integer)
    Dim crhI As Integer, crhBlue As Long, crhS As Integer
    _Dest crhImg
    crhBlue = _RGB(70, 120, 210)
    crhS = crhP * 4 - 2
    Line (16, 32)-(32, 63), _RGB(50, 40, 40), BF
    Line (23, 52)-(25, 63), _RGB(24, 18, 24), BF
    CAN_Disc 24, 17, 11, crhBlue
    For crhI = 0 To 4
        CAN_Disc 14 + crhI * 5, 28, 2, crhBlue
        CAN_Disc 14 + crhI * 5 + crhS \ 2, 32, 2, crhBlue
        CAN_Disc 14 + crhI * 5 + crhS, 36, 1, _RGB(120, 170, 240)
    Next crhI
    CAN_Disc 20, 17, 2, _RGB(240, 250, 180) : CAN_Disc 28, 17, 2, _RGB(240, 250, 180)
    Line (19, 17)-(21, 17), _RGB(20, 24, 40) : Line (27, 17)-(29, 17), _RGB(20, 24, 40)
    CAN_Disc 30, 48, 6, _RGB(230, 170, 50) : CAN_Disc 34, 52, 5, _RGB(230, 170, 50)
    For crhI = 0 To 1
        Line (28, 46 + crhI)-(2, 26 + crhI), _RGB(150, 100, 60)
    Next crhI
    Line (1, 23)-(5, 27), _RGB(230, 170, 50), BF
    Line (32, 36)-(37, 42), crhBlue : Line (37, 42)-(31, 47 + crhS), crhBlue
    Line (16, 36)-(11 + crhP * 3, 34 + crhP * 2), crhBlue : Line (16, 37)-(11 + crhP * 3, 35 + crhP * 2), crhBlue
End Sub
