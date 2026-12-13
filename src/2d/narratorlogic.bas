' narratorlogic.bas -- the narrator faces' state: characters, speaker, fades, blinks, cells and slots (#501, #500)
'
' A face is composed from layers (see docs/narrator.md), each a PNG whose cells are full-size transparent
' canvases as big as the base: base (one cell), eyes (a strip), mouth (a strip), overlay (one cell,
' optional). src/2d/narrator.bas loads them, composes the cells and draws. This file knows nothing about
' images or the speech engine: the caller hands NAR_Step whether the voice is speaking, and the cell
' functions turn a phoneme ID (SPK_* in src/audio/speech.bas) or a frame number into a cell. Tests drive
' this with plain numbers.
'
' Mouth strip, left to right:                  Eyes strip:
'   0 IDLE    not speaking                       0 OPEN    (required)
'   1 CLOSED  M B P, silence inside speech       1 HALF    blinks (optional: else the eyes never blink)
'   2 NARROW  most consonants, IY IH EY          2 CLOSED  blinks (optional: else HALF)
'   3 OPEN    AA AE AH AY AW EH ER               3+        not used yet (room for looks left and right)
'   4 ROUND   OW UW UH AO OY W
'   5 FV      F V        (optional: else NARROW)
'   6 L       L R        (optional: else L NARROW, R ROUND)
'   7         spare, not used
' Mouth cells 0-4 are required. The cell size is the base image's height (32 documented); every layer's
' height must match it (NAR_LayerCheck$), and NAR_SheetCells% counts a strip's cells.
'
' Characters: each has an id (its folder under assets/narrators/), a scale and a corner (its screen slot),
' from assets/config/narrator.ini (NAR_Config). One character speaks at a time (narSpeaker): it gets the
' mouth. On a speaker change the old face fades out while the new one fades in (a crossfade, in place when
' both use the same corner). A listener (a face that has spoken since NAR_Show, in another corner) stays
' up with its mouth at IDLE when listener=show; with listener=hide (the default) only the speaker shows.
'
' Timing is the narrator's own frame counter (narFrame, from NAR_Show), never TIMER or an RNG_*
' stream, so render goldens and the determinism check see the same picture every run.
'
' NAR_AddChar%(id$)      register a character (once, at load): its index, -1 when the table is full
' NAR_CharIndex%(id$)    a character's index, -1 when unknown
' NAR_Config store$      settings from a CFG_Parse$ store (narrator.ini); problems go to narCfgWarn$; enabled=1 sets narEnabled
' NAR_Show ctx           start showing in a context (NAR_CTX_*): the first character speaks, fades reset
' NAR_Speaker id$ / NAR_SpeakerIdx i   who speaks from now on (an unknown id is ignored)
' NAR_Hide               stop: every face fades out over the next NAR_Step calls, then the context clears
' NAR_Step speaking      one frame: fade faces toward their targets (plus NAR_TAIL frames after speech)
' NAR_CharAlpha%(i) / NAR_Alpha%   0..255 opacity of character i / of the speaker this frame
' NAR_MouthOf%(ph, n)    the mouth cell for phoneme ph on a strip of n cells, fallbacks applied
' NAR_MouthCell%(speaking, ph, n)  the mouth to draw: NAR_MouthOf% while speaking, else IDLE
' NAR_EyeCell%(frame, n) the eyes to draw on a strip of n cells: OPEN, or a blink on a fixed schedule
' NAR_SheetCells%(w, h)  usable cells on a w x h strip: square cells of h px, at most NAR_MAX_CELLS
' NAR_LayerCheck$(...)   "" when the layer sizes fit together, else why not (the face then is built in)
' NAR_SlotX% / NAR_SlotY%(corner, margin, px)  top-left corner of a px x px face in a corner
' NAR_CharX% / NAR_CharY%(i, cell)             the same for character i with its scale and corner
' NAR_ParseWhole%(txt$, dflt, lo, hi, key$)    a whole-number setting, rounded and clamped with a warning
' NAR_ParseCorner%(txt$, dflt, key$)           bottom_right, bottom_left, top_right or top_left
' Shared state is nar*

Const NAR_CELL = 32          ' the documented cell size, and the built-in face's size
Const NAR_SCR_W = 320
Const NAR_SCR_H = 240
Const NAR_FRAME_PX = 2       ' the panel frame drawn around a face, outside its cell
Const NAR_IDLE = 0
Const NAR_CLOSED = 1
Const NAR_NARROW = 2
Const NAR_OPEN = 3
Const NAR_ROUND = 4
Const NAR_FV = 5
Const NAR_L = 6
Const NAR_EYE_OPEN = 0
Const NAR_EYE_HALF = 1
Const NAR_EYE_CLOSED = 2
Const NAR_MIN_CELLS = 5      ' mouth cells 0-4 are required
Const NAR_MAX_CELLS = 8      ' cells counted per strip, mouth or eyes

Const NAR_FADE = 10          ' frames to fade fully in or out
Const NAR_TAIL = 90          ' frames a face stays after the voice stops (covers the gap between crawl paragraphs)
Const NAR_BLINK_EVERY = 150  ' a blink every this many frames (2.5 s)...
Const NAR_BLINK_LEN = 4      ' ...lasting this many: HALF, CLOSED, CLOSED, HALF
Const NAR_BLINK_STAGGER = 61 ' frames between one character's blinks and the next one's

Const NAR_MAX_CHARS = 4
Const NAR_MAX_SCALE = 3
Const NAR_DEF_SCALE = 1
Const NAR_DEF_MARGIN = 4     ' screen edge to cell: room for the 2 px panel frame plus a 2 px gap
Const NAR_MIN_MARGIN = 2     ' the frame must stay on screen
Const NAR_MAX_MARGIN = 100
Const NAR_BR = 0             ' corners (screen slots)
Const NAR_BL = 1
Const NAR_TR = 2
Const NAR_TL = 3

Const NAR_CTX_NONE = 0
Const NAR_CTX_CRAWL = 1

Dim Shared narCtx As Integer      ' the context shown (NAR_CTX_NONE = hidden)
Dim Shared narOn As Integer       ' -1 between NAR_Show and NAR_Hide
Dim Shared narTailLeft As Integer ' frames left before an idle narrator fades out
Dim Shared narFrame As Long       ' frames since NAR_Show (blink timing)
Dim Shared narSpeaker As Integer  ' index of the character speaking
Dim Shared narCharN As Integer    ' characters registered
Dim Shared narCharId(0 To NAR_MAX_CHARS - 1) As String
Dim Shared narCharScale(0 To NAR_MAX_CHARS - 1) As Integer
Dim Shared narCharCorner(0 To NAR_MAX_CHARS - 1) As Integer
Dim Shared narCharFade(0 To NAR_MAX_CHARS - 1) As Integer ' 0 (hidden) .. NAR_FADE (opaque)
Dim Shared narCharSeen(0 To NAR_MAX_CHARS - 1) As Integer ' -1 once it has spoken since NAR_Show
Dim Shared narMargin As Integer   ' screen edge to cell, px
Dim Shared narEnabled As Integer  ' -1 = enabled=1 in narrator.ini (the master switch; --narrator-dev also turns the faces on)
Dim Shared narListener As Integer ' -1 = listener=show
Dim Shared narCfgWarn As String   ' NAR_Config's problems, "; " separated ("" = none)

Function NAR_AddChar% (nacId As String)
    Dim nacI As Integer
    nacI = NAR_CharIndex%(nacId)
    If nacI < 0 Then
        If narCharN >= NAR_MAX_CHARS Then NAR_AddChar% = -1 : Exit Function
        nacI = narCharN
        narCharN = narCharN + 1
        narCharId(nacI) = nacId
        narCharScale(nacI) = NAR_DEF_SCALE
        narCharCorner(nacI) = NAR_BR
    End If
    NAR_AddChar% = nacI
End Function

Function NAR_CharIndex% (nciId As String)
    Dim nciI As Integer
    For nciI = 0 To narCharN - 1
        If narCharId(nciI) = nciId Then NAR_CharIndex% = nciI : Exit Function
    Next nciI
    NAR_CharIndex% = -1
End Function

Sub NAR_Warn (nwMsg As String)
    If narCfgWarn <> "" Then narCfgWarn = narCfgWarn + "; "
    narCfgWarn = narCfgWarn + nwMsg
End Sub

' Digits with at most one decimal point, at least one digit.
Function NAR_IsNum% (ninTxt As String)
    Dim ninI As Integer, ninCh As String, ninDots As Integer, ninDigits As Integer
    For ninI = 1 To Len(ninTxt)
        ninCh = Mid$(ninTxt, ninI, 1)
        If ninCh = "." Then
            ninDots = ninDots + 1
        ElseIf ninCh >= "0" And ninCh <= "9" Then
            ninDigits = ninDigits + 1
        Else
            Exit Function
        End If
    Next ninI
    NAR_IsNum% = (ninDots <= 1 And ninDigits > 0)
End Function

' A whole number lo..hi. Empty: dflt. Not a number: dflt, with a warning. A fraction is rounded to the
' nearest whole number and anything outside lo..hi clamped, with a warning.
Function NAR_ParseWhole% (npwTxt As String, npwDflt As Integer, npwLo As Integer, npwHi As Integer, npwKey As String)
    Dim npwT As String, npwV As Double, npwR As Long
    npwT = LTrim$(RTrim$(npwTxt))
    NAR_ParseWhole% = npwDflt
    If npwT = "" Then Exit Function
    If NAR_IsNum%(npwT) = 0 Then
        NAR_Warn npwKey + "=" + npwT + " is not a whole number; using" + Str$(npwDflt)
        Exit Function
    End If
    npwV = Val(npwT)
    npwR = Int(npwV + 0.5)
    If npwR < npwLo Then npwR = npwLo
    If npwR > npwHi Then npwR = npwHi
    If npwR <> npwV Then NAR_Warn npwKey + "=" + npwT + " must be a whole number from" + Str$(npwLo) + " to" + Str$(npwHi) + "; using" + Str$(npwR)
    NAR_ParseWhole% = npwR
End Function

Function NAR_ParseCorner% (npcTxt As String, npcDflt As Integer, npcKey As String)
    Dim npcT As String
    npcT = LCase$(LTrim$(RTrim$(npcTxt)))
    Select Case npcT
        Case "" : NAR_ParseCorner% = npcDflt
        Case "bottom_right" : NAR_ParseCorner% = NAR_BR
        Case "bottom_left" : NAR_ParseCorner% = NAR_BL
        Case "top_right" : NAR_ParseCorner% = NAR_TR
        Case "top_left" : NAR_ParseCorner% = NAR_TL
        Case Else
            NAR_Warn npcKey + "=" + npcT + " is not bottom_right, bottom_left, top_right or top_left; using " + NAR_CornerName$(npcDflt)
            NAR_ParseCorner% = npcDflt
    End Select
End Function

Function NAR_CornerName$ (ncnC As Integer)
    Select Case ncnC
        Case NAR_BL : NAR_CornerName$ = "bottom_left"
        Case NAR_TR : NAR_CornerName$ = "top_right"
        Case NAR_TL : NAR_CornerName$ = "top_left"
        Case Else : NAR_CornerName$ = "bottom_right"
    End Select
End Function

' Settings for every registered character from a CFG_Parse$ store of assets/config/narrator.ini:
' scale, corner, margin and listener, then <id>.scale and <id>.corner per character. An empty store
' gives the defaults: scale 1, bottom right, margin 4, listener hidden.
Sub NAR_Config (ncfStore As String)
    Dim ncfScale As Integer, ncfCorner As Integer, ncfI As Integer, ncfL As String
    narCfgWarn = ""
    narEnabled = (LTrim$(RTrim$(CFG_Get$(ncfStore, "enabled"))) = "1")
    ncfScale = NAR_ParseWhole%(CFG_Get$(ncfStore, "scale"), NAR_DEF_SCALE, 1, NAR_MAX_SCALE, "scale")
    ncfCorner = NAR_ParseCorner%(CFG_Get$(ncfStore, "corner"), NAR_BR, "corner")
    narMargin = NAR_ParseWhole%(CFG_Get$(ncfStore, "margin"), NAR_DEF_MARGIN, NAR_MIN_MARGIN, NAR_MAX_MARGIN, "margin")
    ncfL = LCase$(LTrim$(RTrim$(CFG_Get$(ncfStore, "listener"))))
    Select Case ncfL
        Case "", "hide" : narListener = 0
        Case "show" : narListener = -1
        Case Else
            NAR_Warn "listener=" + ncfL + " is not hide or show; using hide"
            narListener = 0
    End Select
    For ncfI = 0 To narCharN - 1
        narCharScale(ncfI) = NAR_ParseWhole%(CFG_Get$(ncfStore, narCharId(ncfI) + ".scale"), ncfScale, 1, NAR_MAX_SCALE, narCharId(ncfI) + ".scale")
        narCharCorner(ncfI) = NAR_ParseCorner%(CFG_Get$(ncfStore, narCharId(ncfI) + ".corner"), ncfCorner, narCharId(ncfI) + ".corner")
    Next ncfI
End Sub

' Where a px x px face goes: margin px in from the two edges of its corner.
Function NAR_SlotX% (nsxCorner As Integer, nsxMargin As Integer, nsxPx As Integer)
    If nsxCorner = NAR_BL Or nsxCorner = NAR_TL Then NAR_SlotX% = nsxMargin Else NAR_SlotX% = NAR_SCR_W - nsxMargin - nsxPx
End Function

Function NAR_SlotY% (nsyCorner As Integer, nsyMargin As Integer, nsyPx As Integer)
    If nsyCorner = NAR_TR Or nsyCorner = NAR_TL Then NAR_SlotY% = nsyMargin Else NAR_SlotY% = NAR_SCR_H - nsyMargin - nsyPx
End Function

Function NAR_CharX% (ncxI As Integer, ncxCell As Integer)
    NAR_CharX% = NAR_SlotX%(narCharCorner(ncxI), narMargin, ncxCell * narCharScale(ncxI))
End Function

Function NAR_CharY% (ncyI As Integer, ncyCell As Integer)
    NAR_CharY% = NAR_SlotY%(narCharCorner(ncyI), narMargin, ncyCell * narCharScale(ncyI))
End Function

' Square cells as tall as the strip, counted from the width and capped at NAR_MAX_CELLS.
Function NAR_SheetCells% (nscW As Integer, nscH As Integer)
    Dim nscN As Integer
    If nscH < 1 Then Exit Function
    nscN = nscW \ nscH
    If nscN > NAR_MAX_CELLS Then nscN = NAR_MAX_CELLS
    NAR_SheetCells% = nscN
End Function

' The layers' sizes in px (0, 0 for one that is absent or did not load). "" when they fit together:
' base and overlay one square cell, eyes and mouth strips as tall as the base, at least 1 eye cell and
' NAR_MIN_CELLS mouth cells. Otherwise the reason, for the warning.
Function NAR_LayerCheck$ (nlcBW As Integer, nlcBH As Integer, nlcEW As Integer, nlcEH As Integer, nlcMW As Integer, nlcMH As Integer, nlcOW As Integer, nlcOH As Integer)
    Dim nlcSz As String
    nlcSz = LTrim$(Str$(nlcBH)) + " px"
    If nlcBH < 1 Then NAR_LayerCheck$ = "base.png is missing or empty" : Exit Function
    If nlcBW <> nlcBH Then NAR_LayerCheck$ = "base.png must be one square cell, found" + Str$(nlcBW) + "x" + LTrim$(Str$(nlcBH)) : Exit Function
    If nlcEH < 1 Then NAR_LayerCheck$ = "eyes.png is missing or empty" : Exit Function
    If nlcEH <> nlcBH Then NAR_LayerCheck$ = "eyes.png is" + Str$(nlcEH) + " px tall but the base cell is " + nlcSz + ": every layer's cells must be the same size" : Exit Function
    If NAR_SheetCells%(nlcEW, nlcEH) < 1 Then NAR_LayerCheck$ = "eyes.png needs at least 1 cell (OPEN)" : Exit Function
    If nlcMH < 1 Then NAR_LayerCheck$ = "mouth.png is missing or empty" : Exit Function
    If nlcMH <> nlcBH Then NAR_LayerCheck$ = "mouth.png is" + Str$(nlcMH) + " px tall but the base cell is " + nlcSz + ": every layer's cells must be the same size" : Exit Function
    If NAR_SheetCells%(nlcMW, nlcMH) < NAR_MIN_CELLS Then NAR_LayerCheck$ = "mouth.png needs at least" + Str$(NAR_MIN_CELLS) + " cells, found" + Str$(NAR_SheetCells%(nlcMW, nlcMH)) : Exit Function
    If nlcOH > 0 And (nlcOW <> nlcBW Or nlcOH <> nlcBH) Then NAR_LayerCheck$ = "overlay.png must be one cell the size of base.png (" + nlcSz + "), found" + Str$(nlcOW) + "x" + LTrim$(Str$(nlcOH)) : Exit Function
    NAR_LayerCheck$ = ""
End Function

Sub NAR_Show (nsCtx As Integer)
    Dim nsI As Integer
    narCtx = nsCtx
    narOn = -1
    narTailLeft = 0
    narFrame = 0
    narSpeaker = 0
    For nsI = 0 To NAR_MAX_CHARS - 1
        narCharFade(nsI) = 0
        narCharSeen(nsI) = 0
    Next nsI
End Sub

Sub NAR_SpeakerIdx (nsiI As Integer)
    If nsiI >= 0 And nsiI < narCharN Then narSpeaker = nsiI
End Sub

Sub NAR_Speaker (nspId As String)
    NAR_SpeakerIdx NAR_CharIndex%(nspId)
End Sub

Sub NAR_Hide
    narOn = 0
    narTailLeft = 0
End Sub

Sub NAR_Step (nstSpeaking As Integer)
    Dim nstI As Integer, nstVis As Integer, nstWant As Integer, nstAny As Integer
    If narCtx = NAR_CTX_NONE Then Exit Sub
    narFrame = narFrame + 1
    If narOn And nstSpeaking <> 0 Then
        narTailLeft = NAR_TAIL
        narCharSeen(narSpeaker) = -1
    ElseIf narTailLeft > 0 Then
        narTailLeft = narTailLeft - 1
    End If
    nstVis = narOn And (nstSpeaking <> 0 Or narTailLeft > 0)
    For nstI = 0 To narCharN - 1
        nstWant = 0
        If nstVis Then
            If nstI = narSpeaker Then
                nstWant = -1
            ElseIf narListener And narCharSeen(nstI) And narCharCorner(nstI) <> narCharCorner(narSpeaker) Then
                nstWant = -1
            End If
        End If
        If nstWant Then
            If narCharFade(nstI) < NAR_FADE Then narCharFade(nstI) = narCharFade(nstI) + 1
        ElseIf narCharFade(nstI) > 0 Then
            narCharFade(nstI) = narCharFade(nstI) - 1
        End If
        If narCharFade(nstI) > 0 Then nstAny = -1
    Next nstI
    If narOn = 0 And nstAny = 0 Then narCtx = NAR_CTX_NONE
End Sub

Function NAR_CharAlpha% (ncaI As Integer)
    If narCtx = NAR_CTX_NONE Or ncaI < 0 Or ncaI >= narCharN Then Exit Function
    NAR_CharAlpha% = narCharFade(ncaI) * 255 \ NAR_FADE
End Function

Function NAR_Alpha%
    NAR_Alpha% = NAR_CharAlpha%(narSpeaker)
End Function

Function NAR_MouthOf% (nmPh As Integer, nmCells As Integer)
    Dim nmC As Integer
    Select Case nmPh
        Case SPK_M, SPK_B, SPK_P, SPK_SIL
            nmC = NAR_CLOSED
        Case SPK_AA, SPK_AE, SPK_AH, SPK_AY, SPK_AW, SPK_EH, SPK_ER
            nmC = NAR_OPEN
        Case SPK_OW, SPK_UW, SPK_UH, SPK_AO, SPK_OY, SPK_W
            nmC = NAR_ROUND
        Case SPK_F, SPK_V
            nmC = NAR_FV
            If nmCells <= NAR_FV Then nmC = NAR_NARROW
        Case SPK_L
            nmC = NAR_L
            If nmCells <= NAR_L Then nmC = NAR_NARROW
        Case SPK_R
            nmC = NAR_L
            If nmCells <= NAR_L Then nmC = NAR_ROUND
        Case Else
            ' T D N S Z K G NG HH Y CH JH SH ZH TH DH, and IY IH EY
            nmC = NAR_NARROW
    End Select
    NAR_MouthOf% = nmC
End Function

Function NAR_MouthCell% (nmcSpeaking As Integer, nmcPh As Integer, nmcCells As Integer)
    If nmcSpeaking Then NAR_MouthCell% = NAR_MouthOf%(nmcPh, nmcCells) Else NAR_MouthCell% = NAR_IDLE
End Function

' The last NAR_BLINK_LEN frames of every NAR_BLINK_EVERY blink: HALF, CLOSED, CLOSED, HALF. Without a
' CLOSED cell the blink is all HALF; with only OPEN the eyes never blink. Speaking does not stop it.
Function NAR_EyeCell% (necFrame As Long, necCells As Integer)
    Dim necD As Long
    NAR_EyeCell% = NAR_EYE_OPEN
    If necCells < 2 Then Exit Function
    necD = necFrame Mod NAR_BLINK_EVERY - (NAR_BLINK_EVERY - NAR_BLINK_LEN)
    If necD < 0 Then Exit Function
    If (necD = 1 Or necD = 2) And necCells > NAR_EYE_CLOSED Then NAR_EyeCell% = NAR_EYE_CLOSED Else NAR_EyeCell% = NAR_EYE_HALF
End Function
