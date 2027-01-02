' cantinaroom.bas -- draws the cantina's room (#538): the band on the stage, the bar, the job board,
' the door and the text panel. Spots, input and lines are in cantinalogic.bas.
'
' Who and what is there, and where, is the venue's (venuelogic.bas, #615); its pictures are loaded by
' cantinaart.bas, and the CAN_Art* Subs here draw the ones that have no file. The band moves with canBeat,
' its place in the song; the lights behind it only drift and fade slowly: nothing here may flash, for
' photosensitive players.
' Local variable prefix: cr*

Const CAN_LIGHT_W  = 117
Const CAN_LIGHT_H  = 78
Const CAN_FLOOR_Y  = 112
Const CAN_PANEL_Y  = 176

Dim Shared canLight As Long, canBlob(0 To 3) As Long

' One frame of the band's clock. Interactive, it follows what is heard: the song's position less what
' is still in the sound buffer, eased. A scripted run counts frames, so its pictures always repeat.
Sub CAN_BandTick
    Dim crtAt As Double, crtOff As Double
    canRoomT = canRoomT + 1
    If iscActive Or musCurCue < 0 Then
        If musQuiet = 0 Then canBeat = canBeat + 2 / 60
        Exit Sub
    End If
    crtAt = (musCuePos - _SndRawLen * SAMPLE_RATE) / (CDbl(musStepDur) * musCueDiv(musCurCue))
    If crtAt < 0 Then crtAt = 0
    crtOff = crtAt - canBeat
    If Abs(crtOff) > 2 Then canBeat = crtAt Else canBeat = canBeat + musCueBPM(musCurCue) / 3600 + crtOff * 0.1
End Sub

Sub CAN_DrawRoom
    CAN_DrawLights
    CAN_DrawPiece VEN_ROOM, 0, 0, 0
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
    Line (0, 0)-(VEN_W - 1, VEN_H - 1), _RGB(0, 0, 0), BF   ' the room's picture may be see-through anywhere
    If venLightW = 0 Then Exit Sub
    _Dest canLight
    Line (0, 0)-(CAN_LIGHT_W - 1, CAN_LIGHT_H - 1), _RGB(16, 8, 34), BF
    For crlI = 0 To 3
        crlX = CAN_LIGHT_W / 2 + Cos(canRoomT * (0.0043 + crlI * 0.0009) + crlI * 1.7) * 44
        crlY = CAN_LIGHT_H / 2 + Sin(canRoomT * (0.0061 - crlI * 0.0008) + crlI * 2.3) * 24
        crlR = 38 + Sin(canRoomT * 0.0068 + crlI * 1.6) * 9
        _PutImage (crlX - crlR, crlY - crlR)-(crlX + crlR, crlY + crlR), canBlob(crlI), canLight
    Next crlI
    _Dest backBuffer
    _PutImage (venLightX, venLightY)-(venLightX + venLightW - 1, venLightY + venLightH - 1), canLight, backBuffer
End Sub

Sub CAN_DrawBand
    Dim crbI As Integer, crbP As Integer, crbCell As Integer
    For crbI = 1 To venStageN
        crbP = venStage(crbI)
        If crbP = 0 Then
            CAN_DrawSign
        ElseIf crbP = venSinger Then
            crbCell = VEN_Pose%(crbP, canBeat)
            If canSaySet = CAN_SAY_LEADER And canSayKey <> "" And canSayT < Len(CAN_SayText$) * 4 Then crbCell = 0
            CAN_DrawPiece crbP, crbCell, venPiece(crbP).x, venPiece(crbP).y
            CAN_DrawMouth backBuffer, venPiece(crbP).x, venPiece(crbP).y
        Else
            CAN_DrawMember crbP
        End If
    Next crbI
End Sub

Sub CAN_DrawSign
    Dim crnName As String, crnW As Integer
    crnName = VEN_Key$("sign")
    crnW = Len(crnName) * 4 + 6
    Line (venBannerX - crnW, venBannerY)-(venBannerX + crnW, venBannerY + 17), _RGB(20, 8, 24), BF
    Line (venBannerX - crnW, venBannerY)-(venBannerX + crnW, venBannerY + 17), _RGB(200, 60, 90), B
    UI_Text 14, crnName, venBannerX + 1 - Len(crnName) * 4, venBannerY + 1, 255
End Sub

' Up to 2 px down just after each beat, and back: a nod that lands on it.
Function CAN_Nod% (crnBeat As Double)
    Dim crnF As Double
    crnF = crnBeat - Int(crnBeat)
    CAN_Nod% = Int(2.99 * (1 - crnF) * (1 - crnF))
End Function

Sub CAN_DrawMember (crmP As Integer)
    CAN_DrawPiece crmP, VEN_Pose%(crmP, canBeat), venPiece(crmP).x, venPiece(crmP).y + CAN_Nod%(canBeat)
End Sub

Sub CAN_DrawBar
    Dim crkBob As Integer, crkMood As Integer
    crkBob = (canRoomT \ 24) And 1
    If canSaySet <> CAN_SAY_LEADER And canSayKey <> "" Then
        If canSayT < Len(CAN_SayText$) * 4 Then crkBob = (canSayT \ 7) And 1
        If canSaySet = CAN_SAY_DONE Then crkMood = 1
        If canSaySet = CAN_SAY_QUIT Then crkMood = 2
    End If
    CAN_DrawPiece VEN_COOK, crkMood, venPiece(VEN_COOK).x, venPiece(VEN_COOK).y + crkBob
    CAN_DrawPiece VEN_BAR, 0, venPiece(VEN_BAR).x, venPiece(VEN_BAR).y
End Sub

Sub CAN_DrawBoard
    Dim crjC As Long, crjX As Integer, crjY As Integer
    crjX = venBoardX : crjY = venBoardY
    If canDone Then crjC = _RGB(150, 220, 160) Else crjC = _RGB(246, 238, 200)
    Line (crjX, crjY)-(crjX + 52, crjY + 34), crjC, BF
    CAN_Disc crjX + 26, crjY, 2, _RGB(220, 50, 50)
    If canDone Then
        FONT_PrintAlpha fontPalette(0), backBuffer, "SHIFT", crjX + 6, crjY + 2, 255
        FONT_PrintAlpha fontPalette(0), backBuffer, "DONE", crjX + 10, crjY + 17, 255
    Else
        FONT_PrintAlpha fontPalette(0), backBuffer, "HELP", crjX + 10, crjY + 2, 255
        FONT_PrintAlpha fontPalette(0), backBuffer, "WANTED", crjX + 2, crjY + 17, 255
    End If
End Sub

Sub CAN_DrawGuests
    Dim crgI As Integer, crgP As Integer
    CAN_DrawPiece VEN_TABLE, 0, venPiece(VEN_TABLE).x, venPiece(VEN_TABLE).y
    For crgI = 1 To venPatronN
        crgP = venPatron(crgI)
        CAN_DrawPiece crgP, VEN_Pose%(crgP, canBeat), venPiece(crgP).x, venPiece(crgP).y
    Next crgI
End Sub

' Corner brackets round the spot that ENTER acts on, with arrows where LEFT and RIGHT go, pulsing
' from gold to cream.
Sub CAN_DrawSpot
    Dim crsX1 As Integer, crsY1 As Integer, crsX2 As Integer, crsY2 As Integer, crsC As Long, crsI As Integer
    CAN_SpotShape canSpot, canSpotT
    crsX1 = canSpotX1 : crsY1 = canSpotY1 : crsX2 = canSpotX2 : crsY2 = canSpotY2
    crsC = _RGB(232 + 23 * canSpotGlow, 196 + 56 * canSpotGlow, 66 + 122 * canSpotGlow)
    For crsI = 0 To 1
        Line (crsX1, crsY1 + crsI)-(crsX1 + 10, crsY1 + crsI), crsC : Line (crsX2 - 10, crsY1 + crsI)-(crsX2, crsY1 + crsI), crsC
        Line (crsX1, crsY2 - crsI)-(crsX1 + 10, crsY2 - crsI), crsC : Line (crsX2 - 10, crsY2 - crsI)-(crsX2, crsY2 - crsI), crsC
        Line (crsX1 + crsI, crsY1)-(crsX1 + crsI, crsY1 + 10), crsC : Line (crsX2 - crsI, crsY1)-(crsX2 - crsI, crsY1 + 10), crsC
        Line (crsX1 + crsI, crsY2 - 10)-(crsX1 + crsI, crsY2), crsC : Line (crsX2 - crsI, crsY2 - 10)-(crsX2 - crsI, crsY2), crsC
    Next crsI
    For crsI = 0 To 3
        Line (canSpotTipL + crsI, canSpotArrowY - crsI)-(canSpotTipL + crsI, canSpotArrowY + crsI), crsC
        Line (canSpotTipR - crsI, canSpotArrowY - crsI)-(canSpotTipR - crsI, canSpotArrowY + crsI), crsC
    Next crsI
End Sub

Sub CAN_DrawPanel
    Dim crpWho As String, crpTxt As String, crpAct As String, crpPal As Integer, crpY As Integer
    crpY = CAN_PANEL_Y
    If CAN_SayRow$(2) <> "" Then crpY = crpY - 16
    UI_Panel 4, crpY, 315, 235
    crpTxt = CAN_SayRow$(1) : crpPal = 15
    If crpTxt = "" Then
        crpTxt = CAN_SpotText$ : crpPal = 9
        Select Case canSpot
            Case CAN_SPOT_EXIT : crpWho = "THE EXIT"
            Case CAN_SPOT_STAGE : crpWho = "THE STAGE"
            Case CAN_SPOT_BAR : crpWho = "THE BAR"
            Case CAN_SPOT_BOARD : crpWho = "THE JOB BOARD"
        End Select
    ElseIf canSaySet = CAN_SAY_LEADER Then
        crpWho = VEN_SpeakerName$(CAN_Speaker%)
    Else
        crpWho = GTEXT_Var$("cook_name")
    End If
    Select Case canSpot
        Case CAN_SPOT_EXIT : crpAct = " LEAVE"
        Case CAN_SPOT_BOARD : If canDone Then crpAct = " ASK" Else crpAct = " WORK"
        Case CAN_SPOT_BAR : If canDone Then crpAct = " TALK" Else crpAct = " ASK"
        Case Else : crpAct = " TALK"
    End Select
    UI_Text 11, crpWho, 12, crpY + 4, 255
    UI_Text crpPal, crpTxt, 12, crpY + 21, 255
    UI_Text crpPal, CAN_SayRow$(2), 12, crpY + 37, 255
    crpAct = UI_Tok$("ENTER", E3D_ACT_CONFIRM) + crpAct
    If INP_LastDevice% = INP_DEV_PAD Then
        crpAct = crpAct + "  " + UI_Tok$("B", E3D_ACT_BACK) + " LEAVE  " + UI_Tok$("ESC", E3D_ACT_PAUSE) + " MENU"
    Else
        crpAct = "ARROWS MOVE  " + crpAct + "  " + UI_Tok$("ESC", E3D_ACT_PAUSE) + " MENU"
    End If
    UI_PromptsAt crpAct, INP_LastDevice%, 12, 216, 8, 255, -1
End Sub

' ---- placeholder art ----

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

Sub CAN_ArtTable (crtImg As Long)
    _Dest crtImg
    Line (0, 0)-(130, 15), _RGB(58, 34, 30), BF
    Line (0, 0)-(130, 1), _RGB(120, 76, 50), BF
End Sub

' A patron at the table, seen from behind; the second pose is a nod.
Sub CAN_ArtGuest (crqImg As Long, crqWho As Integer, crqP As Integer)
    Dim crqY As Integer, crqC As Long, crqI As Integer
    _Dest crqImg
    crqY = 22 + crqP
    Select Case crqWho
        Case 0
            crqC = _RGB(70, 120, 90)
            ' dot by dot: Line rounds its halves differently at different places in an image
            For crqI = 0 To 10
                PSet (10 - (crqI * 3 + 5) \ 10, crqY - 8 - crqI), crqC : PSet (22 + (crqI * 3 + 5) \ 10, crqY - 8 - crqI), crqC
            Next crqI
            CAN_Disc 7, crqY - 19, 2, _RGB(200, 210, 120) : CAN_Disc 25, crqY - 19, 2, _RGB(200, 210, 120)
        Case 1
            crqC = _RGB(120, 76, 130)
            CAN_Disc 5, crqY - 2, 4, crqC : CAN_Disc 27, crqY - 2, 4, crqC
        Case 2
            crqC = _RGB(150, 100, 60)
            Line (7, crqY - 12)-(25, crqY - 8), _RGB(50, 60, 90), BF
    End Select
    Line (3, crqY + 12)-(29, 51), _RGB(34, 40, 66), BF
    CAN_Disc 16, crqY + 14, 10, _RGB(34, 40, 66)
    CAN_Disc 16, crqY, 10, crqC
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

' The leader: a pale horned face, a black robe, a bow tie, a microphone and a cup of tea. No mouth:
' CAN_DrawMouth puts it on.
Sub CAN_ArtLeader (creImg As Long, creP As Integer)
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
