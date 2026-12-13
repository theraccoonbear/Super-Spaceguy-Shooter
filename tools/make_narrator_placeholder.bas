' make_narrator_placeholder.bas -- writes the placeholder narrator characters' layers (#501), 32x32 cells:
'   assets/narrators/narrator/  a machine face (a grey monitor with cyan LED eyes):
'       base.png (32x32), eyes.png (3 cells), mouth.png (7 cells), overlay.png (scanlines and a glass sheen)
'   assets/narrators/pilot/     a pilot in an orange helmet, skin-toned face, red lips, no overlay:
'       base.png (32x32), eyes.png (3 cells), mouth.png (5 cells: only the required ones)
' Cell orders are docs/narrator.md's: eyes OPEN HALF CLOSED; mouth IDLE CLOSED NARROW OPEN ROUND FV L.
' Every cell is a full 32x32 transparent canvas, drawn in place over the base. At 32 px each mouth is a few
' blocky pixels with its own outline: a thin line, a thick pressed bar, a low slot, a tall box, a ring, a
' bar with a lip below, a box with a raised tongue. The real art replaces the PNGs.
' Regenerate (from the repo root):
'   tools/dev shell bash -c './tools/buildqb tools/make_narrator_placeholder.bas && builds/make_narrator_placeholder </dev/null'
' An argument writes under another folder: builds/make_narrator_placeholder builds/try
$Console:Only
Option _Explicit
'$INCLUDE:'../src/sys/failfast.bi'

Const MNP_CELL = 32
Const MNP_NAR = 0
Const MNP_PIL = 1

Dim Shared mnpRoot As String, mnpBad As Integer
Dim mnpI As Integer, mnpImg As Long

mnpRoot = Command$
If mnpRoot = "" Then mnpRoot = "assets/narrators"
' the program runs from its own folder (builds/), so a relative path is taken from where it was launched
If Left$(mnpRoot, 1) <> "/" Then mnpRoot = _StartDir$ + "/" + mnpRoot
If _DirExists(mnpRoot) = 0 Then MkDir mnpRoot
If _DirExists(mnpRoot + "/narrator") = 0 Then MkDir mnpRoot + "/narrator"
If _DirExists(mnpRoot + "/pilot") = 0 Then MkDir mnpRoot + "/pilot"

' narrator: base, 3 eye cells, 7 mouth cells, overlay
mnpImg = MNP_Begin&(1) : MNP_NarBase : MNP_Save mnpImg, "narrator/base.png", 1, 3, 15
mnpImg = MNP_Begin&(3)
For mnpI = 0 To 2 : MNP_NarEyes mnpI * MNP_CELL, mnpI : Next mnpI
MNP_Save mnpImg, "narrator/eyes.png", 3, 10, 10
mnpImg = MNP_Begin&(7)
For mnpI = 0 To 6 : MNP_NarMouth mnpI * MNP_CELL, mnpI : Next mnpI
MNP_Save mnpImg, "narrator/mouth.png", 7, 15, 21
mnpImg = MNP_Begin&(1) : MNP_NarOverlay : MNP_Save mnpImg, "narrator/overlay.png", 1, 10, 6

' pilot: base, 3 eye cells, 5 mouth cells
mnpImg = MNP_Begin&(1) : MNP_PilBase : MNP_Save mnpImg, "pilot/base.png", 1, 16, 4
mnpImg = MNP_Begin&(3)
For mnpI = 0 To 2 : MNP_PilEyes mnpI * MNP_CELL, mnpI : Next mnpI
MNP_Save mnpImg, "pilot/eyes.png", 3, 11, 16
mnpImg = MNP_Begin&(5)
For mnpI = 0 To 4 : MNP_PilMouth mnpI * MNP_CELL, mnpI : Next mnpI
MNP_Save mnpImg, "pilot/mouth.png", 5, 15, 23

If mnpBad Then System 1
System 0

' A transparent strip of n cells, the drawing destination, blending off so alpha is stored as drawn.
Function MNP_Begin& (mbCells As Integer)
    Dim mbImg As Long
    mbImg = _NewImage(MNP_CELL * mbCells, MNP_CELL, 32)
    _Dest mbImg
    _DontBlend mbImg
    Line (0, 0)-(MNP_CELL * mbCells - 1, MNP_CELL - 1), _RGBA32(0, 0, 0, 0), BF
    MNP_Begin& = mbImg
End Function

' Save, then read back: the size, a clear corner and a drawn pixel (sx, sy) in the first cell.
Sub MNP_Save (msImg As Long, msName As String, msCells As Integer, msX As Integer, msY As Integer)
    Dim msPath As String, msChk As Long, msOk As Integer
    msPath = mnpRoot + "/" + msName
    _Dest 0
    _SaveImage msPath, msImg
    _FreeImage msImg
    msChk = _LoadImage(msPath, 32)
    If msChk >= -1 Then Print "make_narrator_placeholder: could not read back " + msPath : mnpBad = -1 : Exit Sub
    msOk = (_Width(msChk) = MNP_CELL * msCells And _Height(msChk) = MNP_CELL)
    _Source msChk
    If _Alpha32(Point(0, 0)) <> 0 Then msOk = 0
    If _Alpha32(Point(msX, msY)) = 0 Then msOk = 0
    _Source 0
    _FreeImage msChk
    If msOk = 0 Then Print "make_narrator_placeholder: " + msPath + " did not read back as written" : mnpBad = -1 : Exit Sub
    Print "make_narrator_placeholder: wrote " + msPath + " (" + LTrim$(Str$(msCells)) + " cell(s) of" + Str$(MNP_CELL) + "x" + LTrim$(Str$(MNP_CELL)) + ")"
End Sub

' A filled ellipse centred on (cx, cy) with radii rx, ry.
Sub MNP_Ellipse (meCX As Integer, meCY As Integer, meRX As Integer, meRY As Integer, meCol As _Unsigned Long)
    Dim meX As Integer, meY As Integer
    For meY = -meRY To meRY
        For meX = -meRX To meRX
            If (meX * meX) / (meRX * meRX) + (meY * meY) / (meRY * meRY) <= 1.0001 Then PSet (meCX + meX, meCY + meY), meCol
        Next meX
    Next meY
End Sub

' --- narrator: a monitor face ---

Sub MNP_NarBase
    ' antenna, head (corners cut), screen
    PSet (15, 0), _RGBA32(255, 70, 70, 255) : PSet (16, 0), _RGBA32(255, 70, 70, 255)
    Line (15, 1)-(16, 2), _RGBA32(120, 140, 170, 255), BF
    Line (3, 3)-(28, 30), _RGBA32(60, 74, 98, 255), BF
    Line (3, 3)-(28, 30), _RGBA32(130, 150, 185, 255), B
    PSet (3, 3), _RGBA32(0, 0, 0, 0) : PSet (28, 3), _RGBA32(0, 0, 0, 0)
    PSet (3, 30), _RGBA32(0, 0, 0, 0) : PSet (28, 30), _RGBA32(0, 0, 0, 0)
    Line (5, 5)-(26, 28), _RGBA32(6, 14, 28, 255), BF
End Sub

' LED bars: OPEN 4 rows, HALF the lower 2, CLOSED a line along the bottom
Sub MNP_NarEyes (mneX As Integer, mneCell As Integer)
    Dim mneTop As Integer, mneGlow As _Unsigned Long
    mneGlow = _RGBA32(90, 240, 255, 255)
    Select Case mneCell
        Case 0 : mneTop = 9
        Case 1 : mneTop = 11
        Case Else : mneTop = 12
    End Select
    Line (mneX + 8, mneTop)-(mneX + 12, 12), mneGlow, BF
    Line (mneX + 19, mneTop)-(mneX + 23, 12), mneGlow, BF
End Sub

Sub MNP_NarMouth (mcX As Integer, mcCell As Integer)
    Dim mcGlow As _Unsigned Long, mcDark As _Unsigned Long, mcTeeth As _Unsigned Long, mcTongue As _Unsigned Long
    mcGlow = _RGBA32(90, 240, 255, 255)
    mcDark = _RGBA32(0, 34, 52, 255)
    mcTeeth = _RGBA32(225, 245, 255, 255)
    mcTongue = _RGBA32(230, 90, 120, 255)
    Select Case mcCell
        Case 0 ' IDLE: a thin neutral line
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

' The screen's glass: a dark scanline on every other row, and a short sheen at the top right
Sub MNP_NarOverlay
    Dim moY As Integer
    For moY = 6 To 28 Step 2
        Line (5, moY)-(26, moY), _RGBA32(0, 0, 0, 70)
    Next moY
    Line (20, 8)-(23, 5), _RGBA32(255, 255, 255, 90)
    Line (22, 8)-(25, 5), _RGBA32(255, 255, 255, 60)
End Sub

' --- pilot: a round orange helmet around a face ---

Sub MNP_PilBase
    MNP_Ellipse 16, 16, 14, 14, _RGBA32(120, 50, 10, 255)
    MNP_Ellipse 16, 16, 13, 13, _RGBA32(235, 130, 40, 255)
    Line (15, 3)-(16, 7), _RGBA32(250, 240, 220, 255), BF
    Line (1, 14)-(3, 20), _RGBA32(150, 160, 170, 255), BF
    Line (28, 14)-(30, 20), _RGBA32(150, 160, 170, 255), BF
    MNP_Ellipse 16, 18, 10, 10, _RGBA32(240, 190, 150, 255)
    ' brows and nose
    Line (9, 12)-(13, 12), _RGBA32(110, 60, 30, 255)
    Line (18, 12)-(22, 12), _RGBA32(110, 60, 30, 255)
    Line (16, 17)-(16, 19), _RGBA32(205, 145, 110, 255)
    PSet (15, 20), _RGBA32(205, 145, 110, 255)
End Sub

' Round eyes: OPEN white with a dark pupil, HALF a lid over the top, CLOSED a lash line
Sub MNP_PilEyes (mpeX As Integer, mpeCell As Integer)
    Dim mpeSide As Integer, mpeEX As Integer, mpeWhite As _Unsigned Long, mpePupil As _Unsigned Long
    Dim mpeLid As _Unsigned Long, mpeLash As _Unsigned Long
    mpeWhite = _RGBA32(250, 250, 245, 255)
    mpePupil = _RGBA32(40, 80, 50, 255)
    mpeLid = _RGBA32(205, 145, 110, 255)
    mpeLash = _RGBA32(80, 40, 20, 255)
    For mpeSide = 0 To 1
        mpeEX = mpeX + 10 + mpeSide * 9
        Select Case mpeCell
            Case 0
                Line (mpeEX, 14)-(mpeEX + 3, 16), mpeWhite, BF
                Line (mpeEX + 1, 14)-(mpeEX + 2, 16), mpePupil, BF
            Case 1
                Line (mpeEX, 14)-(mpeEX + 3, 15), mpeLid, BF
                Line (mpeEX, 16)-(mpeEX + 3, 16), mpeWhite
                Line (mpeEX + 1, 16)-(mpeEX + 2, 16), mpePupil
                Line (mpeEX, 15)-(mpeEX + 3, 15), mpeLash
            Case Else
                Line (mpeEX, 16)-(mpeEX + 3, 16), mpeLash
                PSet (mpeEX - 1, 15), mpeLash
        End Select
    Next mpeSide
End Sub

Sub MNP_PilMouth (mpmX As Integer, mpmCell As Integer)
    Dim mpmLip As _Unsigned Long, mpmDark As _Unsigned Long, mpmTeeth As _Unsigned Long, mpmTongue As _Unsigned Long
    mpmLip = _RGBA32(200, 45, 60, 255)
    mpmDark = _RGBA32(60, 10, 20, 255)
    mpmTeeth = _RGBA32(250, 250, 245, 255)
    mpmTongue = _RGBA32(240, 110, 130, 255)
    Select Case mpmCell
        Case 0 ' IDLE: a small smile
            Line (mpmX + 13, 23)-(mpmX + 19, 23), mpmLip
            PSet (mpmX + 12, 22), mpmLip : PSet (mpmX + 20, 22), mpmLip
        Case 1 ' CLOSED: full lips pressed, a dark seam
            Line (mpmX + 12, 22)-(mpmX + 20, 24), mpmLip, BF
            Line (mpmX + 12, 23)-(mpmX + 20, 23), mpmDark
        Case 2 ' NARROW: a wide low opening, a row of teeth
            Line (mpmX + 11, 21)-(mpmX + 21, 25), mpmLip, B
            Line (mpmX + 12, 22)-(mpmX + 20, 22), mpmTeeth
            Line (mpmX + 12, 23)-(mpmX + 20, 24), mpmDark, BF
        Case 3 ' OPEN: tall, teeth on top, tongue below
            Line (mpmX + 12, 20)-(mpmX + 20, 27), mpmDark, BF
            Line (mpmX + 12, 20)-(mpmX + 20, 27), mpmLip, B
            Line (mpmX + 13, 21)-(mpmX + 19, 21), mpmTeeth
            Line (mpmX + 14, 25)-(mpmX + 18, 26), mpmTongue, BF
        Case 4 ' ROUND: pursed lips around a small dark "oo"
            MNP_Ellipse mpmX + 16, 24, 3, 3, mpmLip
            MNP_Ellipse mpmX + 16, 24, 1, 1, mpmDark
    End Select
End Sub
