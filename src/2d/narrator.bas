' narrator.bas -- loads the narrator sheet and draws the face (#501, #500)
'
' The state (context, fade, which cell) is src/2d/narratorlogic.bas; the sheet format and the
' sound-to-cell table are in docs/narrator.md. The sheet is assets/narrator.png, embedded in sss.bas.
'
' NAR_Load             once at startup: decode the sheet, take the cell size from its height and count
'                      its cells (width / height), build the fades
' NAR_Draw voiced      once per frame into backBuffer while a context is shown. voiced = this screen is
'                      narrated with the current setting (0 hides the face, as with narration off)
'
' The mouth follows SPK_CurPhone% on the game-time speech clock (deterministic in scripted runs;
' crawl fast-forward runs that clock 5x, so the mouth simply follows it).

Dim Shared narImg As Long                       ' the sheet, below -1 when it loaded
Dim Shared narCells As Integer                  ' usable cells; 0 = no usable sheet, draw the built-in face
Dim Shared narCell As Integer                   ' cell width and height in px (the sheet's height)
Dim Shared narFadeImg(1 To NAR_FADE - 1) As Long ' the sheet at each partial fade level (alpha scaled)

Sub NAR_Load
    Dim nlLv As Integer, nlX As Integer, nlY As Integer, nlC As _Unsigned Long, nlW As Integer
    narImg = UI_LoadArt&(_Embedded$("NARRATORPNG"))
    narCells = 0
    narCell = NAR_CELL
    If narImg < -1 Then
        narCell = _Height(narImg)
        narCells = NAR_SheetCells%(_Width(narImg), narCell)
    End If
    If narCells < NAR_MIN_CELLS Then
        DBG_Print "NARRATOR WARNING: assets/narrator.png needs at least" + Str$(NAR_MIN_CELLS) + " square cells in a row, as wide as the image is tall (found" + Str$(narCells) + "); drawing the built-in placeholder face"
        narCells = 0
        narCell = NAR_CELL
        Exit Sub
    End If
    nlW = narCells * narCell
    For nlLv = 1 To NAR_FADE - 1
        narFadeImg(nlLv) = _NewImage(nlW, narCell, 32)
        _DontBlend narFadeImg(nlLv)
        _Source narImg : _Dest narFadeImg(nlLv)
        For nlY = 0 To narCell - 1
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
    ndX = NAR_CtxX%(narCtx, narCell) : ndY = NAR_CtxY%(narCtx, narCell)
    _Dest backBuffer
    UI_PanelFade ndX - 2, ndY - 2, ndX + narCell + 1, ndY + narCell + 1, ndA
    If narCells = 0 Then
        NAR_DrawBuiltin ndX, ndY, NAR_CellFor%(ndSpeaking, SPK_CurPhone%, NAR_MIN_CELLS, narFrame), ndA
        Exit Sub
    End If
    ndCell = NAR_CellFor%(ndSpeaking, SPK_CurPhone%, narCells, narFrame)
    If narFadeLv >= NAR_FADE Then ndSrc = narImg Else ndSrc = narFadeImg(narFadeLv)
    ndSX = ndCell * narCell
    _PutImage (ndX, ndY)-(ndX + narCell - 1, ndY + narCell - 1), ndSrc, backBuffer, (ndSX, 0)-(ndSX + narCell - 1, narCell - 1)
End Sub

' Without a usable sheet: a plain 32x32 screen face with a mouth slot shaped by the cell (IDLE to ROUND).
Sub NAR_DrawBuiltin (nbX As Integer, nbY As Integer, nbCell As Integer, nbA As Integer)
    Dim nbMW As Integer, nbMH As Integer, nbCX As Integer, nbCY As Integer
    Line (nbX + 3, nbY + 3)-(nbX + 28, nbY + 28), _RGBA(10, 30, 50, nbA), BF
    Line (nbX + 3, nbY + 3)-(nbX + 28, nbY + 28), _RGBA(0, 200, 255, nbA), B
    Line (nbX + 9, nbY + 10)-(nbX + 12, nbY + 12), _RGBA(120, 255, 255, nbA), BF
    Line (nbX + 19, nbY + 10)-(nbX + 22, nbY + 12), _RGBA(120, 255, 255, nbA), BF
    Select Case nbCell
        Case NAR_CLOSED : nbMW = 10 : nbMH = 2
        Case NAR_NARROW : nbMW = 12 : nbMH = 3
        Case NAR_OPEN : nbMW = 12 : nbMH = 6
        Case NAR_ROUND : nbMW = 5 : nbMH = 5
        Case Else : nbMW = 12 : nbMH = 1
    End Select
    nbCX = nbX + 16 : nbCY = nbY + 22
    Line (nbCX - nbMW \ 2, nbCY - nbMH \ 2)-(nbCX + (nbMW - 1) \ 2, nbCY + (nbMH - 1) \ 2), _RGBA(120, 255, 255, nbA), BF
End Sub
