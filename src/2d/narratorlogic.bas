' narratorlogic.bas -- the narrator sprite's state: where it shows, its fade, and which cell (#501, #500)
'
' The narrator is a small face (32x32 cells) drawn over a screen while the voice speaks. This file knows nothing
' about images or the speech engine: the caller hands NAR_Step whether the voice is speaking, and
' NAR_MouthOf% / NAR_CellFor% turn a phoneme ID (SPK_* in src/audio/speech.bas) into a sheet cell.
' src/2d/narrator.bas loads the sheet and draws. Tests drive this with plain numbers.
'
' The sheet (assets/narrator.png, see docs/narrator.md) is a strip of square cells, left to right:
'   0 IDLE    not speaking                 4 ROUND   OW UW UH AO OY W
'   1 CLOSED  M B P, silence inside speech 5 FV      F V            (optional: else NARROW)
'   2 NARROW  most consonants, IY IH EY    6 L       L R            (optional: else L NARROW, R ROUND)
'   3 OPEN    AA AE AH AY AW EH ER         7 BLINK   now and then while idle (optional: else never)
' Cells 0-4 are required. The cell size is the sheet's height (32 documented); NAR_SheetCells% counts them.
'
' Timing is the narrator's own frame counter (narFrame, from NAR_Show), never TIMER or an RNG_*
' stream, so render goldens and the determinism check see the same picture every run.
'
' NAR_Show ctx         start showing in a context (NAR_CTX_*): resets the fade and the frame counter
' NAR_Hide             stop: fades out over the next NAR_Step calls, then the context is cleared
' NAR_Step speaking    one frame: fade toward visible while speaking (plus NAR_TAIL frames after)
' NAR_Alpha%           0..255 opacity for this frame (0 = draw nothing)
' NAR_MouthOf%(ph, n)  the cell for phoneme ph on a sheet of n cells, fallbacks applied
' NAR_CellFor%(speaking, ph, n, frame)  the cell to draw: the mouth while speaking, else IDLE or BLINK
' NAR_SheetCells%(w, h)  usable cells on a w x h sheet: square cells of h px, at most NAR_MAX_CELLS
' NAR_CtxX% / NAR_CtxY%(ctx, size)  top-left corner of a size x size cell in a context (the position table)
' Shared state is nar*

Const NAR_CELL = 32          ' the documented cell size, and the built-in face's size when no sheet loads
Const NAR_SCR_W = 320
Const NAR_SCR_H = 240
Const NAR_EDGE = 4           ' screen edge to cell: the 2 px panel frame plus a 2 px gap
Const NAR_IDLE = 0
Const NAR_CLOSED = 1
Const NAR_NARROW = 2
Const NAR_OPEN = 3
Const NAR_ROUND = 4
Const NAR_FV = 5
Const NAR_L = 6
Const NAR_BLINK = 7
Const NAR_MIN_CELLS = 5      ' cells 0-4 are required
Const NAR_MAX_CELLS = 8

Const NAR_FADE = 10          ' frames to fade fully in or out
Const NAR_TAIL = 90          ' frames it stays after the voice stops (covers the gap between crawl paragraphs)
Const NAR_BLINK_EVERY = 80   ' idle blink: one every this many frames...
Const NAR_BLINK_LEN = 5      ' ...lasting this many

Const NAR_CTX_NONE = 0
Const NAR_CTX_CRAWL = 1

Dim Shared narCtx As Integer      ' the context shown (NAR_CTX_NONE = hidden)
Dim Shared narOn As Integer       ' -1 between NAR_Show and NAR_Hide
Dim Shared narFadeLv As Integer   ' 0 (hidden) .. NAR_FADE (opaque)
Dim Shared narTailLeft As Integer ' frames left before an idle narrator fades out
Dim Shared narFrame As Long       ' frames since NAR_Show (idle blink timing)

' Where a size x size cell goes in each context. Crawl: the bottom right corner, NAR_EDGE px in from
' both edges (32 px: x 284-315, y 204-235). The centred text column ends at x 295, so the cell covers
' the last 12 px (1.5 chars) of a full 34-char line; shorter lines (under 32 chars) clear it. The top
' left holds the --speech-dev readout, the bottom left the dev word overlay, and the bottom centre the
' fast-forward hint (x 83-236), all clear of it.
Function NAR_CtxX% (ncxCtx As Integer, ncxSize As Integer)
    Select Case ncxCtx
        Case NAR_CTX_CRAWL : NAR_CtxX% = NAR_SCR_W - NAR_EDGE - ncxSize
    End Select
End Function

Function NAR_CtxY% (ncyCtx As Integer, ncySize As Integer)
    Select Case ncyCtx
        Case NAR_CTX_CRAWL : NAR_CtxY% = NAR_SCR_H - NAR_EDGE - ncySize
    End Select
End Function

' Square cells as tall as the sheet, counted from the width and capped at NAR_MAX_CELLS.
Function NAR_SheetCells% (nscW As Integer, nscH As Integer)
    Dim nscN As Integer
    If nscH < 1 Then Exit Function
    nscN = nscW \ nscH
    If nscN > NAR_MAX_CELLS Then nscN = NAR_MAX_CELLS
    NAR_SheetCells% = nscN
End Function

Sub NAR_Show (nsCtx As Integer)
    narCtx = nsCtx
    narOn = -1
    narFadeLv = 0
    narTailLeft = 0
    narFrame = 0
End Sub

Sub NAR_Hide
    narOn = 0
    narTailLeft = 0
End Sub

Sub NAR_Step (nstSpeaking As Integer)
    If narCtx = NAR_CTX_NONE Then Exit Sub
    narFrame = narFrame + 1
    If narOn And nstSpeaking <> 0 Then
        narTailLeft = NAR_TAIL
    ElseIf narTailLeft > 0 Then
        narTailLeft = narTailLeft - 1
    End If
    If narOn And (nstSpeaking <> 0 Or narTailLeft > 0) Then
        If narFadeLv < NAR_FADE Then narFadeLv = narFadeLv + 1
    Else
        If narFadeLv > 0 Then narFadeLv = narFadeLv - 1
        If narFadeLv = 0 And narOn = 0 Then narCtx = NAR_CTX_NONE
    End If
End Sub

Function NAR_Alpha%
    If narCtx = NAR_CTX_NONE Then NAR_Alpha% = 0 : Exit Function
    NAR_Alpha% = narFadeLv * 255 \ NAR_FADE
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

Function NAR_CellFor% (ncSpeaking As Integer, ncPh As Integer, ncCells As Integer, ncFrame As Long)
    If ncSpeaking Then NAR_CellFor% = NAR_MouthOf%(ncPh, ncCells) : Exit Function
    NAR_CellFor% = NAR_IDLE
    If ncCells > NAR_BLINK Then
        If ncFrame Mod NAR_BLINK_EVERY >= NAR_BLINK_EVERY - NAR_BLINK_LEN Then NAR_CellFor% = NAR_BLINK
    End If
End Function
