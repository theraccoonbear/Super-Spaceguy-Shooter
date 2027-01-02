' cantinamouth.bas -- the singer's mouth in the cantina's room: it follows his speech (#613)
'
' A strip of square cells in the narrator faces' order (IDLE CLOSED NARROW OPEN ROUND, then the optional
' FV and L), drawn over the singer's sprite, which has no mouth of its own. The art is his venue's
' mouth.png; its cell size and its place on the sprite are mouth= in assets/config/venues.ini. See
' docs/narrator.md, "The singer's mouth".
'   CAN_LoadMouth data$           the strip from its bytes, for the venue in use; with no strip, or one
'                                 that doesn't fit the settings, built-in mouths
'   i& = CAN_MouthStrip&(data$, file$, c, n)  the same for cells of c px, for CAN_LoadMouth and the
'                                 close-up's mouth (cantinaclose.bas): the picture, and n, its cells
'   w$ = CAN_MouthCheck$(w, h, c) "" when a w x h strip fits cells of c px, else why not
'   CAN_Speak                     say the line up now, in its speaker's voice
'   m = CAN_MouthNow%(s, n)       the cell of an n-cell strip for speaker s (CAN_Speaker%; 1 is the singer) to draw this frame: IDLE unless he is the one speaking
'   m = CAN_LeaderMouth%          the same for the room's strip
'   CAN_DrawMouth dest, x, y      that cell over his sprite at (x, y)
' Local variable prefix: cv*

Const CAN_MOUTH_CELL = VEN_CAST_MIN   ' the built-in mouths' size

Dim Shared canMouthImg As Long, canMouthN As Integer
Dim Shared canVoiceN As Integer   ' sounds in the last line said here

Sub CAN_FreeOne (czoImg As Long)
    If czoImg < -1 Then _FreeImage czoImg
    czoImg = 0
End Sub

Function CAN_MouthCheck$ (cvcW As Integer, cvcH As Integer, cvcCell As Integer)
    CAN_MouthCheck$ = ""
    If cvcH < 1 Then CAN_MouthCheck$ = "is missing or not a readable image" : Exit Function
    If cvcH <> cvcCell Then CAN_MouthCheck$ = "is" + Str$(cvcH) + " px tall but the cells in venues.ini are" + Str$(cvcCell) : Exit Function
    If NAR_SheetCells%(cvcW, cvcH) < NAR_MIN_CELLS Then CAN_MouthCheck$ = "needs at least" + Str$(NAR_MIN_CELLS) + " cells, found" + Str$(NAR_SheetCells%(cvcW, cvcH))
End Function

Sub CAN_LoadMouth (cvlData As String)
    CAN_FreeOne canMouthImg
    canMouthImg = CAN_MouthStrip&(cvlData, venId + "/mouth", venMouthPx, canMouthN)
End Sub

Function CAN_MouthStrip& (cvsData As String, cvsFile As String, cvsPx As Integer, cvsN As Integer)
    Dim cvsImg As Long, cvsW As Integer, cvsH As Integer, cvsWhy As String
    If Len(cvsData) > 0 Then
        cvsImg = NAR_LoadLayer&(cvsData, cvsW, cvsH)
        cvsWhy = CAN_MouthCheck$(cvsW, cvsH, cvsPx)
        If cvsWhy = "" Then cvsN = NAR_SheetCells%(cvsW, cvsH) : CAN_MouthStrip& = cvsImg : Exit Function
        DBG_Print "CANTINA WARNING: assets/cantina/" + cvsFile + ".png " + cvsWhy + "; drawing the built-in mouths"
        CAN_FreeOne cvsImg
    End If
    cvsN = NAR_MIN_CELLS
    cvsImg = _NewImage(cvsPx * cvsN, cvsPx, 32)
    CAN_ArtMouths cvsImg, cvsPx
    CAN_MouthStrip& = cvsImg
End Function

' The built-in mouths, 12 px each, centred in cells of cvaCell px.
Sub CAN_ArtMouths (cvaImg As Long, cvaCell As Integer)
    Dim cvaI As Integer, cvaX As Integer, cvaY As Integer, cvaWas As Long
    cvaWas = _Dest
    _Dest cvaImg
    cvaY = (cvaCell - CAN_MOUTH_CELL) \ 2
    For cvaI = 0 To NAR_MIN_CELLS - 1
        cvaX = cvaI * cvaCell + cvaY
        Select Case cvaI
            Case NAR_IDLE
                Line (cvaX + 3, cvaY + 6)-(cvaX + 9, cvaY + 6), _RGB(90, 40, 50)
            Case NAR_CLOSED
                Line (cvaX + 3, cvaY + 6)-(cvaX + 9, cvaY + 7), _RGB(90, 40, 50), BF
            Case NAR_NARROW
                Line (cvaX + 3, cvaY + 5)-(cvaX + 9, cvaY + 7), _RGB(120, 20, 40), BF
                Line (cvaX + 4, cvaY + 5)-(cvaX + 8, cvaY + 5), _RGB(250, 250, 250)
            Case NAR_OPEN
                Line (cvaX + 4, cvaY + 4)-(cvaX + 8, cvaY + 9), _RGB(120, 20, 40), BF
                Line (cvaX + 3, cvaY + 5)-(cvaX + 9, cvaY + 8), _RGB(120, 20, 40), BF
            Case NAR_ROUND
                Line (cvaX + 4, cvaY + 5)-(cvaX + 8, cvaY + 8), _RGB(120, 20, 40), BF
                Line (cvaX + 5, cvaY + 4)-(cvaX + 7, cvaY + 9), _RGB(120, 20, 40), BF
                Line (cvaX + 5, cvaY + 6)-(cvaX + 7, cvaY + 7), _RGB(40, 8, 20), BF
        End Select
    Next cvaI
    _Dest cvaWas
End Sub

' Whether the line up now is being spoken; another caller's speech doesn't count.
Function CAN_Saying%
    CAN_Saying% = 0
    If canSayKey <> "" And spkPhoneCount = canVoiceN Then CAN_Saying% = SPK_IsPlaying%
End Function

Sub CAN_Speak
    SPK_Say CAN_SayText$ : SPK_SetVoice VEN_SpeakerVoice$(CAN_Speaker%)
    canVoiceN = spkPhoneCount
End Sub

' The speech clock stands still at a sound while the pause menu is up (spkHold), and Settings, opened
' from that menu, can put its own sample line in the queue while his line is still on the panel.
Function CAN_MouthNow% (cvmWho As Integer, cvmCells As Integer)
    Dim cvmOn As Integer
    cvmOn = (canSayKey <> "" And spkHold = 0 And spkPhoneCount = canVoiceN And CAN_Speaker% = cvmWho)
    CAN_MouthNow% = NAR_MouthCell%(cvmOn And SPK_IsPlaying%, SPK_CurPhone%, cvmCells)
End Function

Function CAN_LeaderMouth%
    CAN_LeaderMouth% = CAN_MouthNow%(1, canMouthN)
End Function

Sub CAN_DrawMouth (cvdDest As Long, cvdX As Integer, cvdY As Integer)
    Dim cvdC As Integer
    cvdC = CAN_LeaderMouth% * venMouthPx
    _PutImage (cvdX + venMouthX, cvdY + venMouthY), canMouthImg, cvdDest, (cvdC, 0)-(cvdC + venMouthPx - 1, venMouthPx - 1)
End Sub
