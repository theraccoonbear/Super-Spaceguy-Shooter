' cantinaclose.bas -- the full-screen close-up of the band (#622), from ENTER at the stage in the room
'
' It belongs to the venue: the pictures closeup.png and, each optional, closeuplogo.png, closeuppatrons.png
' and closeupmouth1.png, closeupmouth2.png, ... for its speakers, in its folder, placed by its closeup_* settings in assets/config/venues.ini
' (docs/narrator.md, "The band's close-up"). No closeup.png, or one that doesn't fit: no close-up, and ENTER at the
' stage says the singer's next line in the room. Input and lines are in cantinalogic.bas. Everything moves
' with canBeat, the room's band clock. Nothing may flash, for photosensitive players: the lights only swell
' and fade, taking turns, so the whole picture stays about as bright.
'   CAN_LoadClose   the pictures of the venue in use, called by CAN_LoadArt; sets canHasClose
'   CAN_FreeClose   free them
'   CAN_DrawClose   one frame
' Local variable prefix: cx*

Const CAN_BEAM_STEPS = 10    ' brightnesses each light is drawn at, once, from none to CAN_BEAM_PEAK
Const CAN_BEAM_PEAK  = 72    ' opacity, 0-255
Const CAN_LOGO_IN    = 10    ' frames of the splash the logo takes to grow, and to leave
Const CAN_LOGO_OUT   = 20
Const CAN_CLOSE_Y    = 199   ' the panel's top

Dim Shared canCloseImg As Long, canLogoImg As Long, canHeadImg As Long
Dim Shared canCloseMouth(1 To VEN_SPEAKERS) As Long, canCloseMouthN(1 To VEN_SPEAKERS) As Integer
Dim Shared canBeam(1 To VEN_LAMP_MAX) As Long

Sub CAN_LoadClose
    Dim cxI As Integer, cxName As String
    CAN_FreeClose
    canCloseImg = CAN_ClosePic&(VEN_CLOSE)
    If canCloseImg = 0 Then Exit Sub
    canHasClose = -1
    canLogoImg = CAN_ClosePic&(VEN_CLOSE_LOGO)
    If canLogoImg Then canSplash = CAN_SPLASH
    canHeadImg = CAN_ClosePic&(VEN_CLOSE_HEADS)
    For cxI = 1 To VEN_SPEAKERS
        cxName = VEN_CLOSE_MOUTH + LTrim$(Str$(cxI))
        If venSpk(cxI, 3) > 0 Then canCloseMouth(cxI) = CAN_MouthStrip&(VEN_File$(venId + "/" + cxName), cxName, venSpk(cxI, 3), canCloseMouthN(cxI))
    Next cxI
    For cxI = 1 To venLampN
        canBeam(cxI) = CAN_BeamSheet&(cxI)
    Next cxI
End Sub

Sub CAN_FreeClose
    Dim cxfI As Integer
    canHasClose = 0 : canSplash = 1
    CAN_FreeOne canCloseImg
    CAN_FreeOne canLogoImg
    CAN_FreeOne canHeadImg
    For cxfI = 1 To VEN_SPEAKERS
        CAN_FreeOne canCloseMouth(cxfI)
    Next cxfI
    For cxfI = 1 To VEN_LAMP_MAX
        CAN_FreeOne canBeam(cxfI)
    Next cxfI
End Sub

Function CAN_ClosePic& (cxpFile As String)
    Dim cxpData As String, cxpImg As Long, cxpW As Integer, cxpH As Integer, cxpWhy As String
    CAN_ClosePic& = 0
    cxpData = VEN_File$(venId + "/" + cxpFile)
    If Len(cxpData) = 0 Then Exit Function
    cxpImg = NAR_LoadLayer&(cxpData, cxpW, cxpH)
    cxpWhy = VEN_CloseWhy$(cxpFile, cxpW, cxpH)
    If cxpWhy = "" Then CAN_ClosePic& = cxpImg : Exit Function
    CAN_FreeOne cxpImg
    DBG_Print "CANTINA WARNING: assets/cantina/" + venId + "/" + cxpFile + ".png " + cxpWhy + "; leaving it out"
End Function

' The left and right edges of a light's beam, lamp included.
Function CAN_BeamX1% (cxaI As Integer)
    CAN_BeamX1% = CAN_Least%(venLamp(cxaI, 1) - 6, venLamp(cxaI, 3) - venLamp(cxaI, 5))
End Function

Function CAN_BeamX2% (cxbI As Integer)
    CAN_BeamX2% = -CAN_Least%(-venLamp(cxbI, 1) - 6, -venLamp(cxbI, 3) - venLamp(cxbI, 5))
End Function

' A light's beam at each brightness, side by side, at half size: a soft cone, fading along its length.
Function CAN_BeamSheet& (cxsI As Integer)
    Dim cxsImg As Long, cxsW As Integer, cxsH As Integer, cxsX As Integer, cxsY As Integer, cxsK As Integer
    Dim cxsT As Single, cxsA As Single, cxsD As Single, cxsX1 As Integer, cxsLen As Integer, cxsWas As Long
    cxsX1 = CAN_BeamX1%(cxsI)
    cxsLen = venLamp(cxsI, 4) - venLamp(cxsI, 2)
    cxsW = (CAN_BeamX2%(cxsI) - cxsX1) \ 2 + 1 : cxsH = cxsLen \ 2 + 1
    cxsImg = _NewImage(cxsW * CAN_BEAM_STEPS, cxsH, 32)
    cxsWas = _Dest
    _Dest cxsImg
    _DontBlend cxsImg
    For cxsY = 0 To cxsH - 1
        cxsT = cxsY * 2 / cxsLen
        If cxsT > 1 Then cxsT = 1
        For cxsX = 0 To cxsW - 1
            cxsD = Abs(cxsX1 + cxsX * 2 - venLamp(cxsI, 1) - (venLamp(cxsI, 3) - venLamp(cxsI, 1)) * cxsT) / (6 + (venLamp(cxsI, 5) - 6) * cxsT)
            If cxsD < 1 Then
                cxsA = (0.5 + 0.5 * Cos(cxsD * 3.14159)) * (1 - 0.4 * cxsT)
                If cxsT > 0.8 Then cxsA = cxsA * (1 - cxsT) * 5
                For cxsK = 1 To CAN_BEAM_STEPS - 1
                    PSet (cxsK * cxsW + cxsX, cxsY), _RGBA(venLamp(cxsI, 6), venLamp(cxsI, 7), venLamp(cxsI, 8), CAN_BEAM_PEAK * cxsA * cxsK / (CAN_BEAM_STEPS - 1))
                Next cxsK
            End If
        Next cxsX
    Next cxsY
    _Blend cxsImg
    _Dest cxsWas
    CAN_BeamSheet& = cxsImg
End Function

' How bright light cxlI is now, 0 to CAN_BEAM_STEPS - 1: at its most every second beat, each light a beat
' after the one before it.
Function CAN_BeamStep% (cxlI As Integer, cxlBeat As Double)
    CAN_BeamStep% = Int((0.5 + 0.5 * Cos(3.14159265 * (cxlBeat - cxlI + 1))) * (CAN_BEAM_STEPS - 1) + 0.5)
End Function

Sub CAN_DrawClose
    Dim cxI As Integer, cxC As Integer, cxW As Integer
    Line (0, 0)-(VEN_W - 1, VEN_H - 1), _RGB(0, 0, 0), BF   ' the picture may be see-through
    _PutImage (0, 0), canCloseImg, backBuffer
    For cxI = 1 To VEN_SPEAKERS
        If canCloseMouth(cxI) Then
            cxW = venSpk(cxI, 3)
            cxC = CAN_MouthNow%(cxI, canCloseMouthN(cxI)) * cxW
            _PutImage (venSpk(cxI, 1), venSpk(cxI, 2)), canCloseMouth(cxI), backBuffer, (cxC, 0)-(cxC + cxW - 1, cxW - 1)
        End If
    Next cxI
    For cxI = 1 To venLampN
        cxW = _Width(canBeam(cxI)) \ CAN_BEAM_STEPS
        cxC = CAN_BeamStep%(cxI, canBeat) * cxW
        _PutImage (CAN_BeamX1%(cxI), venLamp(cxI, 2))-(CAN_BeamX1%(cxI) + cxW * 2 - 1, venLamp(cxI, 2) + _Height(canBeam(cxI)) * 2 - 1), canBeam(cxI), backBuffer, (cxC, 0)-(cxC + cxW - 1, _Height(canBeam(cxI)) - 1)
    Next cxI
    If canHeadImg Then
        For cxI = 1 To venHeadN
            _PutImage (venHead(cxI, 1), venHead(cxI, 2) + CAN_Nod%(canBeat - venHeadLag(cxI))), canHeadImg, backBuffer, (venHead(cxI, 1), venHead(cxI, 2))-(venHead(cxI, 1) + venHead(cxI, 3) - 1, venHead(cxI, 2) + venHead(cxI, 4) - 1)
        Next cxI
    End If
    CAN_DrawLogo
    CAN_DrawClosePanel
End Sub

' The logo grows out of the middle of the stage, holds, then leaves by the top; the stage is dimmed
' behind it, eased in and out.
Sub CAN_DrawLogo
    Dim cxgIn As Single, cxgOut As Single, cxgW As Integer, cxgH As Integer, cxgX As Integer, cxgY As Integer
    If canLogoImg = 0 Or canCloseT >= canSplash Then Exit Sub
    cxgIn = canCloseT / CAN_LOGO_IN
    If cxgIn > 1 Then cxgIn = 1
    cxgOut = (canCloseT - canSplash + CAN_LOGO_OUT) / CAN_LOGO_OUT
    If cxgOut < 0 Then cxgOut = 0
    Line (0, 0)-(VEN_W - 1, VEN_H - 1), _RGBA(0, 0, 0, 120 * cxgIn * (1 - cxgOut)), BF
    cxgIn = 1 - 0.7 * (1 - cxgIn) * (1 - cxgIn)
    cxgW = _Width(canLogoImg) * cxgIn : cxgH = _Height(canLogoImg) * cxgIn
    cxgX = (VEN_W - cxgW) \ 2 : cxgY = (CAN_CLOSE_Y - cxgH) \ 2 - cxgOut * cxgOut * VEN_H
    _PutImage (cxgX, cxgY)-(cxgX + cxgW - 1, cxgY + cxgH - 1), canLogoImg, backBuffer
End Sub

' Low and shallow, so the band and the patrons' heads stay in view: the speaker's name and the keys on one
' line, what he says under them.
Sub CAN_DrawClosePanel
    Dim cxnTxt As String, cxnAct As String, cxnPal As Integer, cxnWho As String
    Line (4, CAN_CLOSE_Y)-(315, 236), _RGBA(0, 0, 8, 120), BF   ' the tables behind it are busy
    UI_Panel 4, CAN_CLOSE_Y, 315, 236
    cxnTxt = CAN_SayText$ : cxnPal = 15 : cxnWho = VEN_SpeakerName$(CAN_Speaker%)
    If cxnTxt = "" Then cxnTxt = CAN_SpotText$ : cxnPal = 9 : cxnWho = "THE STAGE"
    UI_Text 11, cxnWho, 12, CAN_CLOSE_Y + 2, 255
    UI_Text cxnPal, cxnTxt, 12, CAN_CLOSE_Y + 19, 255
    If canCloseT >= canSplash And CAN_LastLine% Then
        cxnAct = UI_Tok$("ENTER", E3D_ACT_CONFIRM) + " BACK"
    Else
        cxnAct = UI_Tok$("ENTER", E3D_ACT_CONFIRM) + " TALK   " + UI_Tok$("ESC", E3D_ACT_BACK) + " BACK"
    End If
    UI_PromptsAt cxnAct, INP_LastDevice%, 308 - UI_PromptsW%(cxnAct, INP_LastDevice%), CAN_CLOSE_Y + 2, 8, 255, -1
End Sub
