' narrator.bas -- loads the narrator characters' layers, composes each face and draws it (#501, #500)
'
' The state (characters, speaker, fades, which cells, where) is src/2d/narratorlogic.bas; the layer
' format, the sound-to-cell table and how to add a character are in docs/narrator.md.
'
' NAR_LoadChars        the character manifest: one NAR_LoadChar line per character, its layers embedded
'                      in sss.bas as NAR<ID>BASE, NAR<ID>EYES, NAR<ID>MOUTH and (optional) NAR<ID>OVERLAY
' NAR_Load             once at startup: NAR_LoadChars, then assets/config/narrator.ini (NAR_Config)
' NAR_Draw voiced      once per frame into backBuffer while a context is shown. voiced = this screen is
'                      narrated with the current setting (0 hides the faces, as with narration off)
'
' Each frame a shown face is composed into its own scratch cell (base, eyes, mouth, overlay), the
' scratch's alpha is scaled for the fade (only while fading: 1024 pixels at 32 px), and the cell is
' drawn once, scaled by whole numbers (nearest neighbour). Fading the composite, not each layer,
' keeps a see-through overlay from showing the layers under it mid-fade.
' The mouth follows SPK_CurPhone% on the game-time speech clock (deterministic in scripted runs;
' crawl fast-forward runs that clock 5x, so the mouth simply follows it).

Dim Shared narBaseImg(0 To NAR_MAX_CHARS - 1) As Long  ' layers, below -1 when loaded
Dim Shared narEyesImg(0 To NAR_MAX_CHARS - 1) As Long
Dim Shared narMouthImg(0 To NAR_MAX_CHARS - 1) As Long
Dim Shared narOverImg(0 To NAR_MAX_CHARS - 1) As Long  ' 0 = no overlay
Dim Shared narScratch(0 To NAR_MAX_CHARS - 1) As Long  ' the composed face, one cell
Dim Shared narEyeN(0 To NAR_MAX_CHARS - 1) As Integer   ' eye cells; 0 = built-in face
Dim Shared narMouthN(0 To NAR_MAX_CHARS - 1) As Integer ' mouth cells; 0 = built-in face
Dim Shared narCellPx(0 To NAR_MAX_CHARS - 1) As Integer ' cell width and height (the base's height)

Sub NAR_LoadChars
    NAR_LoadChar "narrator", _Embedded$("NARNARRATORBASE"), _Embedded$("NARNARRATOREYES"), _Embedded$("NARNARRATORMOUTH"), _Embedded$("NARNARRATOROVERLAY")
    NAR_LoadChar "pilot", _Embedded$("NARPILOTBASE"), _Embedded$("NARPILOTEYES"), _Embedded$("NARPILOTMOUTH"), ""
End Sub

Sub NAR_Load
    NAR_LoadChars
    NAR_Config CFG_Parse$(_Embedded$("CFGNARRATOR"))
    If narCfgWarn <> "" Then DBG_Print "NARRATOR WARNING: assets/config/narrator.ini: " + narCfgWarn
End Sub

' A layer image from its embedded bytes, with its size (0, 0 when absent or unreadable).
Function NAR_LoadLayer& (nllData As String, nllW As Integer, nllH As Integer)
    Dim nllImg As Long
    nllW = 0 : nllH = 0
    If nllData = "" Then Exit Function
    nllImg = UI_LoadArt&(nllData)
    If nllImg >= -1 Then Exit Function
    nllW = _Width(nllImg) : nllH = _Height(nllImg)
    NAR_LoadLayer& = nllImg
End Function

Sub NAR_LoadChar (nlcId As String, nlcBase As String, nlcEyes As String, nlcMouth As String, nlcOver As String)
    Dim nlcI As Integer, nlcWhy As String
    Dim nlcBW As Integer, nlcBH As Integer, nlcEW As Integer, nlcEH As Integer
    Dim nlcMW As Integer, nlcMH As Integer, nlcOW As Integer, nlcOH As Integer
    nlcI = NAR_AddChar%(nlcId)
    If nlcI < 0 Then DBG_Print "NARRATOR WARNING: more than" + Str$(NAR_MAX_CHARS) + " characters; '" + nlcId + "' is left out" : Exit Sub
    narBaseImg(nlcI) = NAR_LoadLayer&(nlcBase, nlcBW, nlcBH)
    narEyesImg(nlcI) = NAR_LoadLayer&(nlcEyes, nlcEW, nlcEH)
    narMouthImg(nlcI) = NAR_LoadLayer&(nlcMouth, nlcMW, nlcMH)
    narOverImg(nlcI) = NAR_LoadLayer&(nlcOver, nlcOW, nlcOH)
    nlcWhy = NAR_LayerCheck$(nlcBW, nlcBH, nlcEW, nlcEH, nlcMW, nlcMH, nlcOW, nlcOH)
    If nlcWhy = "" Then
        narCellPx(nlcI) = nlcBH
        narEyeN(nlcI) = NAR_SheetCells%(nlcEW, nlcEH)
        narMouthN(nlcI) = NAR_SheetCells%(nlcMW, nlcMH)
    Else
        DBG_Print "NARRATOR WARNING: assets/narrators/" + nlcId + "/: " + nlcWhy + "; drawing the built-in placeholder face"
        If narBaseImg(nlcI) < -1 Then _FreeImage narBaseImg(nlcI)
        If narEyesImg(nlcI) < -1 Then _FreeImage narEyesImg(nlcI)
        If narMouthImg(nlcI) < -1 Then _FreeImage narMouthImg(nlcI)
        If narOverImg(nlcI) < -1 Then _FreeImage narOverImg(nlcI)
        narBaseImg(nlcI) = 0 : narEyesImg(nlcI) = 0 : narMouthImg(nlcI) = 0 : narOverImg(nlcI) = 0
        narCellPx(nlcI) = NAR_CELL
        narEyeN(nlcI) = 0
        narMouthN(nlcI) = 0
    End If
    narScratch(nlcI) = _NewImage(narCellPx(nlcI), narCellPx(nlcI), 32)
End Sub

' Scale every pixel's alpha by lv / NAR_FADE (the fade), in place.
Sub NAR_FadeImg (nfiImg As Long, nfiLv As Integer)
    Dim nfiM As _MEM, nfiO As _Offset, nfiE As _Offset, nfiA As _Unsigned _Byte, nfiV As Long
    nfiM = _MemImage(nfiImg)
    nfiO = nfiM.OFFSET + 3
    nfiE = nfiM.OFFSET + nfiM.SIZE
    Do While nfiO < nfiE
        nfiA = _MemGet(nfiM, nfiO, _Unsigned _Byte)
        nfiV = nfiA
        nfiA = nfiV * nfiLv \ NAR_FADE
        _MemPut nfiM, nfiO, nfiA
        nfiO = nfiO + 4
    Loop
    _MemFree nfiM
End Sub

' Character i's face this frame into its scratch cell: base, eyes, mouth, overlay, then the fade.
Sub NAR_Compose (ncI As Integer, ncSpeaking As Integer)
    Dim ncS As Long, ncC As Integer, ncEye As Integer, ncMouth As Integer, ncEN As Integer, ncMN As Integer
    ncS = narScratch(ncI)
    ncC = narCellPx(ncI)
    ncEN = narEyeN(ncI) : ncMN = narMouthN(ncI)
    If ncMN = 0 Then ncEN = 3 : ncMN = NAR_MIN_CELLS
    ncEye = NAR_EyeCell%(narFrame + ncI * NAR_BLINK_STAGGER, ncEN)
    ncMouth = NAR_MouthCell%(ncSpeaking And (ncI = narSpeaker), SPK_CurPhone%, ncMN)
    _Dest ncS
    _DontBlend ncS
    Line (0, 0)-(ncC - 1, ncC - 1), _RGBA32(0, 0, 0, 0), BF
    _Blend ncS
    If narMouthN(ncI) = 0 Then
        NAR_DrawBuiltin ncEye, ncMouth
    Else
        _PutImage (0, 0), narBaseImg(ncI), ncS, (0, 0)-(ncC - 1, ncC - 1)
        _PutImage (0, 0), narEyesImg(ncI), ncS, (ncEye * ncC, 0)-(ncEye * ncC + ncC - 1, ncC - 1)
        _PutImage (0, 0), narMouthImg(ncI), ncS, (ncMouth * ncC, 0)-(ncMouth * ncC + ncC - 1, ncC - 1)
        If narOverImg(ncI) < -1 Then _PutImage (0, 0), narOverImg(ncI), ncS, (0, 0)-(ncC - 1, ncC - 1)
    End If
    If narCharFade(ncI) < NAR_FADE Then NAR_FadeImg ncS, narCharFade(ncI)
End Sub

Sub NAR_Draw (ndVoiced As Integer)
    Dim ndSpeaking As Integer, ndK As Integer, ndI As Integer
    If narCtx = NAR_CTX_NONE Then Exit Sub
    ndSpeaking = SPK_IsPlaying% And (ndVoiced <> 0)
    NAR_Step ndSpeaking
    ' listeners and a face fading out first, the speaker on top
    For ndK = 0 To narCharN - 1
        If ndK < narSpeaker Then
            ndI = ndK
        ElseIf ndK < narCharN - 1 Then
            ndI = ndK + 1
        Else
            ndI = narSpeaker
        End If
        If NAR_CharAlpha%(ndI) > 0 Then NAR_DrawChar ndI, ndSpeaking
    Next ndK
    _Dest backBuffer
End Sub

Sub NAR_DrawChar (ndcI As Integer, ndcSpeaking As Integer)
    Dim ndcA As Integer, ndcX As Integer, ndcY As Integer, ndcPx As Integer
    ndcA = NAR_CharAlpha%(ndcI)
    ndcPx = narCellPx(ndcI) * narCharScale(ndcI)
    ndcX = NAR_CharX%(ndcI, narCellPx(ndcI)) : ndcY = NAR_CharY%(ndcI, narCellPx(ndcI))
    NAR_Compose ndcI, ndcSpeaking
    _Dest backBuffer
    UI_PanelFade ndcX - NAR_FRAME_PX, ndcY - NAR_FRAME_PX, ndcX + ndcPx - 1 + NAR_FRAME_PX, ndcY + ndcPx - 1 + NAR_FRAME_PX, ndcA
    _PutImage (ndcX, ndcY)-(ndcX + ndcPx - 1, ndcY + ndcPx - 1), narScratch(ndcI), backBuffer
End Sub

' Without usable layers: a plain 32x32 screen face, eyes by eye cell, a mouth slot shaped by the mouth
' cell (IDLE to ROUND), into the current destination at full opacity.
Sub NAR_DrawBuiltin (nbEye As Integer, nbCell As Integer)
    Dim nbMW As Integer, nbMH As Integer, nbEH As Integer, nbC As _Unsigned Long
    nbC = _RGBA32(120, 255, 255, 255)
    Line (3, 3)-(28, 28), _RGBA32(10, 30, 50, 255), BF
    Line (3, 3)-(28, 28), _RGBA32(0, 200, 255, 255), B
    Select Case nbEye
        Case NAR_EYE_HALF : nbEH = 1
        Case NAR_EYE_CLOSED : nbEH = 0
        Case Else : nbEH = 2
    End Select
    Line (9, 12 - nbEH)-(12, 12), nbC, BF
    Line (19, 12 - nbEH)-(22, 12), nbC, BF
    Select Case nbCell
        Case NAR_CLOSED : nbMW = 10 : nbMH = 2
        Case NAR_NARROW : nbMW = 12 : nbMH = 3
        Case NAR_OPEN : nbMW = 12 : nbMH = 6
        Case NAR_ROUND : nbMW = 5 : nbMH = 5
        Case Else : nbMW = 12 : nbMH = 1
    End Select
    Line (16 - nbMW \ 2, 22 - nbMH \ 2)-(16 + (nbMW - 1) \ 2, 22 + (nbMH - 1) \ 2), nbC, BF
End Sub
