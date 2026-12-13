' make_narrator_placeholder.bas -- writes assets/narrator.png: the placeholder narrator sheet (#501).
' A plain machine face (a monitor with LED eyes) in all 8 cells of 32x32, one mouth shape per cell, in
' the order docs/narrator.md gives: IDLE CLOSED NARROW OPEN ROUND FV L BLINK. Transparent around the
' head. At 32 px each mouth is a few blocky pixels, each with its own outline: a thin line, a thick
' pressed bar, a low slot, a tall box, a ring, a bar with a lip below, a box with a raised tongue.
' The real art replaces the PNG; this only keeps the game showing something until then.
' Regenerate (from the repo root):
'   tools/dev shell bash -c './tools/buildqb tools/make_narrator_placeholder.bas && builds/make_narrator_placeholder'
' An argument writes somewhere else: builds/make_narrator_placeholder builds/try.png
$Console:Only
Option _Explicit
'$INCLUDE:'../src/sys/failfast.bi'

Const MNP_CELL = 32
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
If _Alpha32(Point(3, 15)) <> 255 Then mnpBad = -1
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
    PSet (mcX + 15, 0), _RGBA32(255, 70, 70, 255) : PSet (mcX + 16, 0), _RGBA32(255, 70, 70, 255)
    Line (mcX + 15, 1)-(mcX + 16, 2), _RGBA32(120, 140, 170, 255), BF
    Line (mcX + 3, 3)-(mcX + 28, 30), _RGBA32(60, 74, 98, 255), BF
    Line (mcX + 3, 3)-(mcX + 28, 30), _RGBA32(130, 150, 185, 255), B
    PSet (mcX + 3, 3), _RGBA32(0, 0, 0, 0) : PSet (mcX + 28, 3), _RGBA32(0, 0, 0, 0)
    PSet (mcX + 3, 30), _RGBA32(0, 0, 0, 0) : PSet (mcX + 28, 30), _RGBA32(0, 0, 0, 0)
    Line (mcX + 5, 5)-(mcX + 26, 28), _RGBA32(6, 14, 28, 255), BF

    ' eyes: LED bars, a line when blinking
    If mcCell = 7 Then
        Line (mcX + 8, 11)-(mcX + 12, 11), mcGlow
        Line (mcX + 19, 11)-(mcX + 23, 11), mcGlow
    Else
        Line (mcX + 8, 9)-(mcX + 12, 12), mcGlow, BF
        Line (mcX + 19, 9)-(mcX + 23, 12), mcGlow, BF
    End If

    Select Case mcCell
        Case 0, 7 ' IDLE, BLINK: a thin neutral line
            Line (mcX + 11, 21)-(mcX + 20, 21), mcGlow
        Case 1 ' CLOSED: lips pressed together, a short thick bar with a dark seam
            Line (mcX + 12, 20)-(mcX + 19, 22), mcGlow, BF
            Line (mcX + 12, 21)-(mcX + 19, 21), mcDark
        Case 2 ' NARROW: a wide low slot, the teeth across its top
            Line (mcX + 9, 19)-(mcX + 22, 22), mcGlow, B
            Line (mcX + 10, 20)-(mcX + 21, 20), mcTeeth
            Line (mcX + 10, 21)-(mcX + 21, 21), mcDark
        Case 3 ' OPEN: a tall box, teeth on top, tongue below
            Line (mcX + 10, 16)-(mcX + 21, 26), mcDark, BF
            Line (mcX + 10, 16)-(mcX + 21, 26), mcGlow, B
            Line (mcX + 11, 17)-(mcX + 20, 17), mcTeeth
            Line (mcX + 13, 23)-(mcX + 18, 25), mcTongue, BF
        Case 4 ' ROUND: a small ring, the "oo"
            MNP_Ellipse mcX + 16, 21, 4, 4, mcGlow
            MNP_Ellipse mcX + 16, 21, 2, 2, mcDark
        Case 5 ' FV: upper teeth resting on a thick lower lip
            Line (mcX + 10, 19)-(mcX + 21, 20), mcTeeth, BF
            Line (mcX + 10, 21)-(mcX + 21, 23), mcGlow, BF
        Case 6 ' L: open, the tongue tip raised to the teeth
            Line (mcX + 10, 17)-(mcX + 21, 25), mcDark, BF
            Line (mcX + 10, 17)-(mcX + 21, 25), mcGlow, B
            Line (mcX + 11, 18)-(mcX + 20, 18), mcTeeth
            Line (mcX + 14, 19)-(mcX + 17, 24), mcTongue, BF
    End Select
End Sub
