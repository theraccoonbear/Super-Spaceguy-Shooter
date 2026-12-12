' narrator.bas -- loads the narrator sheet and draws the face (#501, #500)
'
' The state (context, fade, which cell) is src/2d/narratorlogic.bas; the sheet format and the
' sound-to-cell table are in docs/narrator.md. The sheet is assets/narrator.png, embedded in sss.bas.
'
' NAR_Load             once at startup: decode the sheet, count its cells (width / 64), build the fades
' NAR_Draw voiced      once per frame into backBuffer while a context is shown. voiced = this screen is
'                      narrated with the current setting (0 hides the face, as with narration off)
'
' The mouth follows SPK_CurPhone% on the game-time speech clock (deterministic in scripted runs;
' crawl fast-forward runs that clock 5x, so the mouth simply follows it).

Dim Shared narImg As Long                       ' the sheet, below -1 when it loaded
Dim Shared narCells As Integer                  ' usable cells; 0 = no usable sheet, draw the built-in face
Dim Shared narFadeImg(1 To NAR_FADE - 1) As Long ' the sheet at each partial fade level (alpha scaled)

Sub NAR_Load
    Dim nlLv As Integer, nlX As Integer, nlY As Integer, nlC As _Unsigned Long, nlW As Integer
    narImg = UI_LoadArt&(_Embedded$("NARRATORPNG"))
    narCells = 0
    If narImg < -1 Then
        If _Height(narImg) >= NAR_CELL Then narCells = _Width(narImg) \ NAR_CELL
    End If
    If narCells > NAR_MAX_CELLS Then narCells = NAR_MAX_CELLS
    If narCells < NAR_MIN_CELLS Then
        DBG_Print "NARRATOR WARNING: assets/narrator.png needs at least" + Str$(NAR_MIN_CELLS) + " cells of" + Str$(NAR_CELL) + "x" + LTrim$(Str$(NAR_CELL)) + " (found" + Str$(narCells) + "); drawing the built-in placeholder face"
        narCells = 0
        Exit Sub
    End If
    nlW = narCells * NAR_CELL
    For nlLv = 1 To NAR_FADE - 1
        narFadeImg(nlLv) = _NewImage(nlW, NAR_CELL, 32)
        _DontBlend narFadeImg(nlLv)
        _Source narImg : _Dest narFadeImg(nlLv)
        For nlY = 0 To NAR_CELL - 1
            For nlX = 0 To nlW - 1
                nlC = Point(nlX, nlY)
                PSet (nlX, nlY), _RGBA32(_Red32(nlC), _Green32(nlC), _Blue32(nlC), _Alpha32(nlC) * nlLv \ NAR_FADE)
            Next nlX
        Next nlY
        _Blend narFadeImg(nlLv)
    Next nlLv
    _Source 0 : _Dest 0
End Sub

Sub NAR_Draw (ndVoiced As Integer)
    Dim ndSpeaking As Integer, ndA As Integer, ndX As Integer, ndY As Integer, ndCell As Integer
    Dim ndSrc As Long, ndSX As Integer
    If narCtx = NAR_CTX_NONE Then Exit Sub
    ndSpeaking = SPK_IsPlaying% And (ndVoiced <> 0)
    NAR_Step ndSpeaking
    ndA = NAR_Alpha%
    If ndA = 0 Then Exit Sub
    ndX = NAR_CtxX%(narCtx) : ndY = NAR_CtxY%(narCtx)
    _Dest backBuffer
    UI_PanelFade ndX - 2, ndY - 2, ndX + NAR_CELL + 1, ndY + NAR_CELL + 1, ndA
    If narCells = 0 Then
        NAR_DrawBuiltin ndX, ndY, NAR_CellFor%(ndSpeaking, SPK_CurPhone%, NAR_MIN_CELLS, narFrame), ndA
        Exit Sub
    End If
    ndCell = NAR_CellFor%(ndSpeaking, SPK_CurPhone%, narCells, narFrame)
    If narFadeLv >= NAR_FADE Then ndSrc = narImg Else ndSrc = narFadeImg(narFadeLv)
    ndSX = ndCell * NAR_CELL
    _PutImage (ndX, ndY)-(ndX + NAR_CELL - 1, ndY + NAR_CELL - 1), ndSrc, backBuffer, (ndSX, 0)-(ndSX + NAR_CELL - 1, NAR_CELL - 1)
End Sub

' Without a usable sheet: a plain screen face with a mouth slot shaped by the cell (IDLE to ROUND).
Sub NAR_DrawBuiltin (nbX As Integer, nbY As Integer, nbCell As Integer, nbA As Integer)
    Dim nbMW As Integer, nbMH As Integer, nbCX As Integer, nbCY As Integer
    Line (nbX + 6, nbY + 6)-(nbX + 57, nbY + 57), _RGBA(10, 30, 50, nbA), BF
    Line (nbX + 6, nbY + 6)-(nbX + 57, nbY + 57), _RGBA(0, 200, 255, nbA), B
    Line (nbX + 18, nbY + 20)-(nbX + 25, nbY + 25), _RGBA(120, 255, 255, nbA), BF
    Line (nbX + 38, nbY + 20)-(nbX + 45, nbY + 25), _RGBA(120, 255, 255, nbA), BF
    Select Case nbCell
        Case NAR_CLOSED : nbMW = 18 : nbMH = 2
        Case NAR_NARROW : nbMW = 22 : nbMH = 4
        Case NAR_OPEN : nbMW = 24 : nbMH = 10
        Case NAR_ROUND : nbMW = 10 : nbMH = 10
        Case Else : nbMW = 22 : nbMH = 1
    End Select
    nbCX = nbX + 32 : nbCY = nbY + 44
    Line (nbCX - nbMW \ 2, nbCY - nbMH \ 2)-(nbCX + (nbMW - 1) \ 2, nbCY + (nbMH - 1) \ 2), _RGBA(120, 255, 255, nbA), BF
End Sub
