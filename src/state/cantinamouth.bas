' cantinamouth.bas -- the singer's mouth in the cantina's room: it follows his speech (#613)
'
' A strip of square cells in the narrator faces' order (IDLE CLOSED NARROW OPEN ROUND, then the optional
' FV and L), drawn over the leader's sprite (CAN_IMG_BAND + 2, 3), which has no mouth of its own. The art
' is assets/cantina/leader_mouth.png; its cell size and its place on the sprite are leader_mouth_* in
' assets/config/gigs.ini. See docs/narrator.md, "The cantina singer's mouth".
'   CAN_LoadMouth data$, store$   the strip from its embedded bytes and the settings from a CFG_Parse$
'                                 store; a strip that doesn't fit them is replaced by built-in mouths
'   w$ = CAN_MouthCheck$(w, h, c) "" when a w x h strip fits cells of c px, else why not
'   CAN_Speak                     say the line up now
'   m = CAN_LeaderMouth%          the cell to draw this frame: IDLE unless he is the one speaking
'   CAN_DrawMouth dest, x, y      that cell over his sprite at (x, y)
' Local variable prefix: cv*

Const CAN_MEMBER_W   = 48
Const CAN_MEMBER_H   = 64
Const CAN_MOUTH_CELL = 12    ' the built-in mouths' size, and the defaults for leader_mouth_*
Const CAN_MOUTH_X    = 18
Const CAN_MOUTH_Y    = 20

Dim Shared canMouthImg As Long, canMouthN As Integer
Dim Shared canMouthPx As Integer, canMouthX As Integer, canMouthY As Integer
Dim Shared canVoiceN As Integer   ' sounds in the last line said here

Function CAN_MouthCheck$ (cvcW As Integer, cvcH As Integer, cvcCell As Integer)
    CAN_MouthCheck$ = ""
    If cvcH < 1 Then CAN_MouthCheck$ = "is missing or not a readable image" : Exit Function
    If cvcH <> cvcCell Then CAN_MouthCheck$ = "is" + Str$(cvcH) + " px tall but leader_mouth_cell is" + Str$(cvcCell) : Exit Function
    If NAR_SheetCells%(cvcW, cvcH) < NAR_MIN_CELLS Then CAN_MouthCheck$ = "needs at least" + Str$(NAR_MIN_CELLS) + " cells, found" + Str$(NAR_SheetCells%(cvcW, cvcH))
End Function

Sub CAN_LoadMouth (cvlData As String, cvlStore As String)
    Dim cvlW As Integer, cvlH As Integer, cvlWhy As String
    If canMouthImg < -1 Then _FreeImage canMouthImg
    narCfgWarn = ""
    canMouthPx = NAR_ParseWhole%(CFG_Get$(cvlStore, "leader_mouth_cell"), CAN_MOUTH_CELL, CAN_MOUTH_CELL, CAN_MEMBER_W, "leader_mouth_cell")
    canMouthX = NAR_ParseWhole%(CFG_Get$(cvlStore, "leader_mouth_x"), CAN_MOUTH_X, 0, CAN_MEMBER_W - canMouthPx, "leader_mouth_x")
    canMouthY = NAR_ParseWhole%(CFG_Get$(cvlStore, "leader_mouth_y"), CAN_MOUTH_Y, 0, CAN_MEMBER_H - canMouthPx, "leader_mouth_y")
    If narCfgWarn <> "" Then DBG_Print "CANTINA WARNING: assets/config/gigs.ini: " + narCfgWarn
    narCfgWarn = ""
    canMouthImg = NAR_LoadLayer&(cvlData, cvlW, cvlH)
    cvlWhy = CAN_MouthCheck$(cvlW, cvlH, canMouthPx)
    If cvlWhy = "" Then
        canMouthN = NAR_SheetCells%(cvlW, cvlH)
    Else
        DBG_Print "CANTINA WARNING: assets/cantina/leader_mouth.png " + cvlWhy + "; drawing the built-in mouths"
        If canMouthImg < -1 Then _FreeImage canMouthImg
        canMouthN = NAR_MIN_CELLS
        canMouthImg = _NewImage(canMouthPx * canMouthN, canMouthPx, 32)
        CAN_ArtMouths canMouthImg, canMouthPx
    End If
End Sub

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

Sub CAN_Speak
    SPK_Say CAN_SayText$
    canVoiceN = spkPhoneCount
End Sub

' The speech clock stands still at a sound while the pause menu is up (spkHold), and Settings, opened
' from that menu, can put its own sample line in the queue while his line is still on the panel.
Function CAN_LeaderMouth%
    Dim cvmOn As Integer
    cvmOn = (canSaySet = CAN_SAY_LEADER And canSayKey <> "" And spkHold = 0 And spkPhoneCount = canVoiceN)
    CAN_LeaderMouth% = NAR_MouthCell%(cvmOn And SPK_IsPlaying%, SPK_CurPhone%, canMouthN)
End Function

Sub CAN_DrawMouth (cvdDest As Long, cvdX As Integer, cvdY As Integer)
    Dim cvdC As Integer
    cvdC = CAN_LeaderMouth% * canMouthPx
    _PutImage (cvdX + canMouthX, cvdY + canMouthY), canMouthImg, cvdDest, (cvdC, 0)-(cvdC + canMouthPx - 1, canMouthPx - 1)
End Sub
