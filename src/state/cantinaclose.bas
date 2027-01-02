' cantinaclose.bas -- the full-screen close-ups: the band (#622), from ENTER at the stage in the room, and
' the cook at his bar (#627), from ENTER at the bar
'
' The band's belongs to the venue: the pictures closeup.png and, each optional, closeuplogo.png,
' closeuppatrons.png, closeupeyes.png and closeupmouth1.png, closeupmouth2.png, ... for its speakers, in its
' folder, placed by its closeup_* settings in assets/config/venues.ini (docs/narrator.md, "The band's
' close-up"). The bar's is made the same way and shared by every venue: VEN_BAR_SIDE. No closeup.png, or one
' that doesn't fit: no close-up, and ENTER there does what it does in the room. Input and lines are in cantinalogic.bas. The band
' moves with canBeat, the room's band clock; the bar's eyes and sign with canRoomT, its frames. Nothing may flash, for photosensitive players: the lights only swell
' and fade, taking turns, so the whole picture stays about as bright, and the sign fades slowly.
'   ok = CAN_LoadClose%(p$)  the pictures of p$, a venue or VEN_BAR_SIDE, in place of any loaded before
'   CAN_FreeClose            free them
'   CAN_DrawClose            one frame of the one open (canClosePlace)
' Local variable prefix: cx*

Const CAN_BEAM_STEPS = 10    ' brightnesses each light is drawn at, once, from none to CAN_BEAM_PEAK
Const CAN_BEAM_PEAK  = 50    ' opacity, 0-255
Const CAN_LOGO_IN    = 10    ' frames of the splash the logo takes to grow, and to leave
Const CAN_LOGO_OUT   = 20
Const CAN_CLOSE_Y    = 199   ' the panel's top
Const CAN_SIGN_STEPS = 24    ' darknesses the light round the sign is drawn at, once, from none to CAN_SIGN_PEAK
Const CAN_SIGN_PEAK  = 150   ' opacity, 0-255
Const CAN_SIGN_SOFT  = 20    ' px the light reaches out of the sign

Dim Shared canCloseImg As Long, canLogoImg As Long, canHeadImg As Long
Dim Shared canCloseMouth(1 To VEN_SPEAKERS) As Long, canCloseMouthN(1 To VEN_SPEAKERS) As Integer
Dim Shared canBeam(1 To VEN_LAMP_MAX) As Long
Dim Shared canEyeImg As Long, canSignImg As Long
Dim Shared canCloseArt As String   ' whose pictures are loaded

Function CAN_LoadClose% (cxPlace As String)
    Dim cxI As Integer, cxName As String
    CAN_LoadClose% = 0
    CAN_FreeClose
    canCloseArt = cxPlace
    VEN_UseClose cxPlace
    canCloseImg = CAN_ClosePic&(VEN_CLOSE)
    If canCloseImg = 0 Then Exit Function
    CAN_LoadClose% = -1
    canLogoImg = CAN_ClosePic&(VEN_CLOSE_LOGO)
    If canLogoImg Then canSplash = CAN_SPLASH
    canHeadImg = CAN_ClosePic&(VEN_CLOSE_HEADS)
    If venEyeN > 0 Then canEyeImg = CAN_ClosePic&(VEN_CLOSE_EYES)
    If venSign(3) > 0 Then canSignImg = CAN_SignSheet&
    For cxI = 1 To VEN_SPEAKERS
        cxName = cxPlace + "/" + VEN_CLOSE_MOUTH + LTrim$(Str$(cxI))
        If venSpk(cxI, 3) > 0 Then canCloseMouth(cxI) = CAN_MouthStrip&(VEN_File$(cxName), cxName, venSpk(cxI, 3), canCloseMouthN(cxI))
    Next cxI
    For cxI = 1 To venLampN
        canBeam(cxI) = CAN_BeamSheet&(cxI)
    Next cxI
End Function

Sub CAN_FreeClose
    Dim cxfI As Integer
    canCloseArt = "" : canSplash = 1
    CAN_FreeOne canCloseImg
    CAN_FreeOne canLogoImg
    CAN_FreeOne canHeadImg
    CAN_FreeOne canEyeImg
    CAN_FreeOne canSignImg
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
    cxpData = VEN_File$(canCloseArt + "/" + cxpFile)
    If Len(cxpData) = 0 Then Exit Function
    cxpImg = NAR_LoadLayer&(cxpData, cxpW, cxpH)
    cxpWhy = VEN_CloseWhy$(cxpFile, cxpW, cxpH)
    If cxpWhy = "" Then CAN_ClosePic& = cxpImg : Exit Function
    CAN_FreeOne cxpImg
    DBG_Print "CANTINA WARNING: assets/cantina/" + canCloseArt + "/" + cxpFile + ".png " + cxpWhy + "; leaving it out"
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

' The dark that grows over the sign as its light goes down, at each step, side by side, at half size: full on
' the sign, fading out round it.
Function CAN_SignSheet&
    Dim cxqImg As Long, cxqW As Integer, cxqH As Integer, cxqX As Integer, cxqY As Integer, cxqK As Integer
    Dim cxqD As Single, cxqDx As Single, cxqDy As Single, cxqWas As Long
    cxqW = (venSign(3) - venSign(1) + 2 * CAN_SIGN_SOFT) \ 2 : cxqH = (venSign(4) - venSign(2) + 2 * CAN_SIGN_SOFT) \ 2
    cxqImg = _NewImage(cxqW * CAN_SIGN_STEPS, cxqH, 32)
    cxqWas = _Dest
    _Dest cxqImg
    _DontBlend cxqImg
    For cxqY = 0 To cxqH - 1
        cxqDy = Abs(cxqY * 2 + 1 - cxqH) - (cxqH - CAN_SIGN_SOFT)
        If cxqDy < 0 Then cxqDy = 0
        For cxqX = 0 To cxqW - 1
            cxqDx = Abs(cxqX * 2 + 1 - cxqW) - (cxqW - CAN_SIGN_SOFT)
            If cxqDx < 0 Then cxqDx = 0
            cxqD = Sqr(cxqDx * cxqDx + cxqDy * cxqDy) / CAN_SIGN_SOFT
            If cxqD < 1 Then
                cxqD = 0.5 + 0.5 * Cos(cxqD * 3.14159)
                For cxqK = 1 To CAN_SIGN_STEPS - 1
                    PSet (cxqK * cxqW + cxqX, cxqY), _RGBA(4, 6, 20, CAN_SIGN_PEAK * cxqD * cxqK / (CAN_SIGN_STEPS - 1))
                Next cxqK
            End If
        Next cxqX
    Next cxqY
    _Blend cxqImg
    _Dest cxqWas
    CAN_SignSheet& = cxqImg
End Function

' How dark the sign is in frame cxtT, 0 to CAN_SIGN_STEPS - 1: a slow breath of 6 s over the first third, and
' about twice a minute a dip of under a second, eased both ways.
Function CAN_SignStep% (cxtT As Long)
    Dim cxtD As Single, cxtF As Long
    cxtD = 0.33 * CAN_Wave!(cxtT, 360)
    cxtF = (cxtT + 400) Mod 1700
    If cxtF < 50 Then cxtD = cxtD + (1 - cxtD) * CAN_Wave!(cxtF, 50)
    CAN_SignStep% = Int(cxtD * (CAN_SIGN_STEPS - 1) + 0.5)
End Function

Sub CAN_DrawClose
    Dim cxI As Integer, cxC As Integer, cxW As Integer, cxWho As Integer
    If canClosePlace = VEN_BAR_SIDE Then cxWho = VEN_SPEAKERS
    If canCloseArt <> canClosePlace Then cxI = CAN_LoadClose%(canClosePlace) : _Dest backBuffer
    Line (0, 0)-(VEN_W - 1, VEN_H - 1), _RGB(0, 0, 0), BF   ' the picture may be see-through
    _PutImage (0, 0), canCloseImg, backBuffer
    If canSignImg Then
        cxW = _Width(canSignImg) \ CAN_SIGN_STEPS
        cxC = CAN_SignStep%(canRoomT) * cxW
        _PutImage (venSign(1) - CAN_SIGN_SOFT, venSign(2) - CAN_SIGN_SOFT)-(venSign(1) - CAN_SIGN_SOFT + cxW * 2 - 1, venSign(2) - CAN_SIGN_SOFT + _Height(canSignImg) * 2 - 1), canSignImg, backBuffer, (cxC, 0)-(cxC + cxW - 1, _Height(canSignImg) - 1)
    End If
    If canEyeImg Then
        cxW = _Width(canEyeImg) \ 3
        For cxI = 1 To venEyeN
            cxC = NAR_EyeCell%(canRoomT + venEye(cxI, 3), 3) * cxW
            _PutImage (venEye(cxI, 1), venEye(cxI, 2)), canEyeImg, backBuffer, (cxC, (cxI - 1) * cxW)-(cxC + cxW - 1, cxI * cxW - 1)
        Next cxI
    End If
    For cxI = 1 To VEN_SPEAKERS
        If canCloseMouth(cxI) Then
            cxW = venSpk(cxI, 3)
            cxC = CAN_MouthNow%(cxWho + cxI, canCloseMouthN(cxI)) * cxW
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
    If canList = 0 Then CAN_DrawClosePanel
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
    Dim cxnTxt As String, cxnAct As String, cxnPal As Integer, cxnWho As String, cxnY As Integer
    cxnY = CAN_CLOSE_Y
    If CAN_SayRow$(2) <> "" Then cxnY = cxnY - 16
    Line (4, cxnY)-(315, 236), _RGBA(0, 0, 8, 120), BF   ' the tables behind it are busy
    UI_Panel 4, cxnY, 315, 236
    cxnTxt = CAN_SayRow$(1) : cxnPal = 15
    If canCloseSet = CAN_SAY_LEADER Then cxnWho = VEN_SpeakerName$(CAN_Speaker%) Else cxnWho = GTEXT_Var$("cook_name")
    If cxnTxt = "" Then
        cxnTxt = CAN_SpotText$ : cxnPal = 9
        If canCloseSet = CAN_SAY_LEADER Then cxnWho = "THE STAGE"
    End If
    UI_Text 11, cxnWho, 12, cxnY + 2, 255
    UI_Text cxnPal, cxnTxt, 12, cxnY + 19, 255
    UI_Text cxnPal, CAN_SayRow$(2), 12, cxnY + 35, 255
    If CAN_CanAsk% Then
        cxnAct = UI_Tok$("ENTER", E3D_ACT_CONFIRM) + " ASK   " + UI_Tok$("ESC", E3D_ACT_BACK) + " BACK"
    ElseIf canCloseT >= canSplash And CAN_LastLine% Then
        cxnAct = UI_Tok$("ENTER", E3D_ACT_CONFIRM) + " BACK"
    Else
        cxnAct = UI_Tok$("ENTER", E3D_ACT_CONFIRM) + " TALK   " + UI_Tok$("ESC", E3D_ACT_BACK) + " BACK"
    End If
    UI_PromptsAt cxnAct, INP_LastDevice%, 308 - UI_PromptsW%(cxnAct, INP_LastDevice%), cxnY + 2, 8, 255, -1
End Sub
