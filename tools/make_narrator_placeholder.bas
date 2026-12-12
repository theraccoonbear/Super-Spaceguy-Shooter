' make_narrator_placeholder.bas -- writes assets/narrator.png: the placeholder narrator sheet (#501).
' A plain machine face (a monitor with LED eyes) in all 8 cells, one mouth shape per cell, in the
' order docs/narrator.md gives: IDLE CLOSED NARROW OPEN ROUND FV L BLINK. Transparent around the head.
' The real art replaces the PNG; this only keeps the game showing something until then.
' Regenerate (from the repo root):
'   tools/dev shell bash -c './tools/buildqb tools/make_narrator_placeholder.bas && builds/make_narrator_placeholder'
' An argument writes somewhere else: builds/make_narrator_placeholder builds/try.png
$Console:Only
Option _Explicit
'$INCLUDE:'../src/sys/failfast.bi'

Const MNP_CELL = 64
Const MNP_CELLS = 8

Dim Shared mnpImg As Long
Dim mnpOut As String, mnpI As Integer, mnpChk As Long, mnpBad As Integer

mnpOut = Command$
If mnpOut = "" Then mnpOut = "assets/narrator.png"
' the program runs from its own folder (builds/), so a relative path is taken from where it was launched
If Left$(mnpOut, 1) <> "/" Then mnpOut = _StartDir$ + "/" + mnpOut
mnpImg = _NewImage(MNP_CELL * MNP_CELLS, MNP_CELL, 32)
_Dest mnpImg
_DontBlend mnpImg
Line (0, 0)-(MNP_CELL * MNP_CELLS - 1, MNP_CELL - 1), _RGBA32(0, 0, 0, 0), BF
For mnpI = 0 To MNP_CELLS - 1
    MNP_DrawCell mnpI
Next mnpI
_Dest 0
_SaveImage mnpOut, mnpImg

' read it back: the size, a clear corner and a solid head
mnpChk = _LoadImage(mnpOut, 32)
If mnpChk >= -1 Then Print "make_narrator_placeholder: could not read back " + mnpOut : System 1
If _Width(mnpChk) <> MNP_CELL * MNP_CELLS Or _Height(mnpChk) <> MNP_CELL Then mnpBad = -1
_Source mnpChk
If _Alpha32(Point(0, 0)) <> 0 Then mnpBad = -1
If _Alpha32(Point(8, 30)) <> 255 Then mnpBad = -1
If mnpBad Then Print "make_narrator_placeholder: " + mnpOut + " did not read back as written" : System 1
Print "make_narrator_placeholder: wrote " + mnpOut + " (" + LTrim$(Str$(MNP_CELLS)) + " cells of" + Str$(MNP_CELL) + "x" + LTrim$(Str$(MNP_CELL)) + ")"
System 0

' A filled ellipse centred on (cx, cy) with radii rx, ry.
Sub MNP_Ellipse (meCX As Integer, meCY As Integer, meRX As Integer, meRY As Integer, meCol As _Unsigned Long)
    Dim meX As Integer, meY As Integer
    For meY = -meRY To meRY
        For meX = -meRX To meRX
            If (meX * meX) / (meRX * meRX) + (meY * meY) / (meRY * meRY) <= 1.0001 Then PSet (meCX + meX, meCY + meY), meCol
        Next meX
    Next meY
End Sub

Sub MNP_DrawCell (mcCell As Integer)
    Dim mcX As Integer, mcGlow As _Unsigned Long, mcDark As _Unsigned Long, mcTeeth As _Unsigned Long
    Dim mcTongue As _Unsigned Long
    mcX = mcCell * MNP_CELL
    mcGlow = _RGBA32(90, 240, 255, 255)
    mcDark = _RGBA32(0, 34, 52, 255)
    mcTeeth = _RGBA32(225, 245, 255, 255)
    mcTongue = _RGBA32(230, 90, 120, 255)

    ' antenna, head (corners cut), screen
    Line (mcX + 31, 0)-(mcX + 32, 1), _RGBA32(255, 70, 70, 255), BF
    Line (mcX + 31, 2)-(mcX + 32, 4), _RGBA32(120, 140, 170, 255), BF
    Line (mcX + 6, 5)-(mcX + 57, 60), _RGBA32(60, 74, 98, 255), BF
    Line (mcX + 6, 5)-(mcX + 57, 60), _RGBA32(130, 150, 185, 255), B
    PSet (mcX + 6, 5), _RGBA32(0, 0, 0, 0) : PSet (mcX + 57, 5), _RGBA32(0, 0, 0, 0)
    PSet (mcX + 6, 60), _RGBA32(0, 0, 0, 0) : PSet (mcX + 57, 60), _RGBA32(0, 0, 0, 0)
    Line (mcX + 10, 10)-(mcX + 53, 55), _RGBA32(6, 14, 28, 255), BF
    Line (mcX + 10, 10)-(mcX + 53, 55), _RGBA32(0, 120, 170, 255), B

    ' eyes: LED bars, a line when blinking
    If mcCell = 7 Then
        Line (mcX + 17, 22)-(mcX + 25, 22), mcGlow
        Line (mcX + 38, 22)-(mcX + 46, 22), mcGlow
    Else
        Line (mcX + 17, 19)-(mcX + 25, 24), mcGlow, BF
        Line (mcX + 38, 19)-(mcX + 46, 24), mcGlow, BF
    End If

    Select Case mcCell
        Case 0, 7 ' IDLE, BLINK: a thin neutral line
            Line (mcX + 20, 41)-(mcX + 43, 42), mcGlow, BF
        Case 1 ' CLOSED: lips pressed together, a short thick bar
            Line (mcX + 22, 39)-(mcX + 41, 43), mcGlow, BF
            Line (mcX + 22, 41)-(mcX + 41, 41), mcDark
        Case 2 ' NARROW: a slot showing the teeth
            Line (mcX + 18, 38)-(mcX + 45, 44), mcDark, BF
            Line (mcX + 18, 38)-(mcX + 45, 44), mcGlow, B
            Line (mcX + 19, 39)-(mcX + 44, 40), mcTeeth, BF
        Case 3 ' OPEN: wide, teeth on top, tongue below
            Line (mcX + 19, 34)-(mcX + 44, 51), mcDark, BF
            Line (mcX + 19, 34)-(mcX + 44, 51), mcGlow, B
            Line (mcX + 20, 35)-(mcX + 43, 36), mcTeeth, BF
            Line (mcX + 24, 47)-(mcX + 39, 50), mcTongue, BF
        Case 4 ' ROUND: a small "oo"
            MNP_Ellipse mcX + 32, 42, 7, 7, mcGlow
            MNP_Ellipse mcX + 32, 42, 5, 5, mcDark
        Case 5 ' FV: upper teeth resting on the lower lip
            Line (mcX + 19, 38)-(mcX + 44, 45), mcDark, BF
            Line (mcX + 19, 38)-(mcX + 44, 38), mcGlow
            Line (mcX + 20, 39)-(mcX + 43, 41), mcTeeth, BF
            Line (mcX + 19, 42)-(mcX + 44, 45), mcGlow, BF
        Case 6 ' L: open, the tongue tip up behind the teeth
            Line (mcX + 19, 36)-(mcX + 44, 47), mcDark, BF
            Line (mcX + 19, 36)-(mcX + 44, 47), mcGlow, B
            Line (mcX + 20, 37)-(mcX + 43, 38), mcTeeth, BF
            Line (mcX + 28, 39)-(mcX + 35, 46), mcTongue, BF
    End Select
End Sub
