' planetgen.bas -- procedural, sphere-shaded planet bodies, rendered at their on-screen size
'
' First used by the slingshot moon (#356); built along the lines of #316 (procedural planets to
' replace the sprite planets). A body is a latitude/longitude surface generated once from a seed
' by a fixed hash (no RNG stream, no clock): albedo (maria, highland mottling, bright crater rims)
' and slopes from a height field of craters and noise. It is lit once for a turn of the globe
' (lonOff): each texel facing the viewer gets Lambert light on its slope-tilted normal from a fixed
' direction, cut by a hard terminator. A disc is then drawn per pixel at the radius it is shown
' at: lat/long from (x, y, sqrt(1 - x^2 - y^2)), one bilinear lookup of the lit surface, and an
' anti-aliased hard edge (an airless moon has no atmosphere glow). Only the part inside the
' target's clip rectangle is drawn, so a huge disc with its centre off-screen costs its visible
' pixels only.
'   v = PGN_Hash!(a, b, salt)       a fixed number 0 <= v < 1 from three integers
'   PGN_Generate seed, craters, lonOff   build and light the surface; pgnReady = -1
'   PGN_Begin seed, craters, lonOff : ready = PGN_Step%   the same, one slice of work a call
'   PGN_Free                        drop the surface (back to before PGN_Begin); the next PGN_Begin rebuilds it
'   a = PGN_Albedo!(lon, lat)       the surface's albedo at a point (radians), bilinear
'   b = PGN_Shade!(nx, ny, nz, gE, gN, lon, lat)   light on a surface point (view frame), ambient..1
'   PGN_Render dst, cx, cy, r, tr, tg, tb, alpha, blend   draw the disc into image dst, tinted
'                                   (tr, tg, tb) 0..1, at opacity alpha 0..1; blend 0 writes the
'                                   coverage as alpha (a bake into a clear image), -1 blends over
'                                   what is there
'   img& = PGN_BakeDisc&(r, tr, tg, tb)   a (2r+2)-square disc image, transparent outside
' Light comes from PGN_LX/LY/LZ (x right, y up, z toward the viewer). The hot loops run with
' $CHECKING:OFF: their indices are clamped or wrapped by construction. Local variable prefix: pg*

Const PGN_TW = 1024
Const PGN_TH = 512
Const PGN_OCT = 5
Const PGN_LX = -0.62
Const PGN_LY = 0.42
Const PGN_LZ = 0.66
Const PGN_AMBIENT = 0.035
Const PGN_RELIEF = 0.75
Const PGN_GAIN = 330
Const PGN_ASIN_N = 2048

ReDim Shared pgnAlb(0) As Single, pgnGE(0) As Single, pgnGN(0) As Single, pgnLit(0) As Single
ReDim Shared pgnLat(0, 0, 0, 0) As Single
Dim Shared pgnReady As Integer, pgnLonOff As Single, pgnAsin(0 To 2 * PGN_ASIN_N) As Single
Dim Shared pgnStage As Integer, pgnPos As Long, pgnSeed As Long, pgnCraters As Long
Dim Shared pgnPal(0 To 255) As _Unsigned Long
ReDim Shared pgnM2(0) As Single, pgnD2(0) As Single, pgnH(0) As Single

' Exact in doubles: every product stays below 2^53, so it is the same on every platform.
Function PGN_Hash! (pghA As Long, pghB As Long, pghSalt As Long)
    Dim pghH As Double, pghHi As Double, pghLo As Double
    pghH = (pghA And 65535) * 73856093# + (pghB And 65535) * 19349663# + (pghSalt And 65535) * 83492791#
    pghH = pghH - Int(pghH / 4294967296#) * 4294967296#
    pghH = pghH * 1664525# + 1013904223#
    pghH = pghH - Int(pghH / 4294967296#) * 4294967296#
    pghHi = Int(pghH / 65536) : pghLo = pghH - pghHi * 65536
    pghH = pghLo * 65536 + (CLng(pghHi) Xor CLng(pghLo))
    pghH = pghH * 69069# + 1
    pghH = pghH - Int(pghH / 4294967296#) * 4294967296#
    PGN_Hash! = pghH / 4294967296#
End Function

Function PGN_Smooth! (pgsE0 As Single, pgsE1 As Single, pgsX As Single)
    Dim pgsT As Single
    pgsT = (pgsX - pgsE0) / (pgsE1 - pgsE0)
    If pgsT < 0 Then pgsT = 0
    If pgsT > 1 Then pgsT = 1
    PGN_Smooth! = pgsT * pgsT * (3 - 2 * pgsT)
End Function

' Light on the point with sphere normal (nx, ny, nz) (view frame) at view longitude lon and
' latitude lat, whose surface slopes are gE (east) and gN (north): Lambert on the tilted normal,
' cut by a hard terminator from the smooth sphere's normal.
Function PGN_Shade! (pgsNX As Single, pgsNY As Single, pgsNZ As Single, pgsGE As Single, pgsGN As Single, pgsLon As Single, pgsLat As Single)
    Dim pgsSL As Single, pgsCL As Single, pgsSB As Single, pgsCB As Single, pgsLL As Single
    Dim pgsX As Single, pgsY As Single, pgsZ As Single, pgsLen As Single, pgsD0 As Single, pgsD As Single
    pgsSL = Sin(pgsLon) : pgsCL = Cos(pgsLon) : pgsSB = Sin(pgsLat) : pgsCB = Cos(pgsLat)
    ' n - relief * (gE * east + gN * north); east = (cos lon, 0, -sin lon), north = (-sin lat sin lon, cos lat, -sin lat cos lon)
    pgsX = pgsNX - PGN_RELIEF * (pgsGE * pgsCL - pgsGN * pgsSB * pgsSL)
    pgsY = pgsNY - PGN_RELIEF * (pgsGN * pgsCB)
    pgsZ = pgsNZ - PGN_RELIEF * (-pgsGE * pgsSL - pgsGN * pgsSB * pgsCL)
    pgsLen = Sqr(pgsX * pgsX + pgsY * pgsY + pgsZ * pgsZ)
    If pgsLen < 0.0001 Then pgsLen = 0.0001
    pgsLL = Sqr(PGN_LX * PGN_LX + PGN_LY * PGN_LY + PGN_LZ * PGN_LZ)
    pgsD = (pgsX * PGN_LX + pgsY * PGN_LY + pgsZ * PGN_LZ) / pgsLen / pgsLL
    pgsD0 = (pgsNX * PGN_LX + pgsNY * PGN_LY + pgsNZ * PGN_LZ) / pgsLL
    If pgsD < 0 Then pgsD = 0
    PGN_Shade! = PGN_AMBIENT + (1 - PGN_AMBIENT) * pgsD * PGN_Smooth!(-0.02, 0.05, pgsD0)
End Function

$Checking:Off
' Fractal value noise of field pgfF at (u, w), u wrapping around the globe, both 0..1:
' octave o has 4*2^o cells around and half as many pole to pole, amplitude halving.
Function PGN_Fbm! (pgfF As Integer, pgfU As Single, pgfW As Single)
    Dim pgfO As Integer, pgfPx As Long, pgfPy As Long, pgfX As Single, pgfY As Single
    Dim pgfIX As Long, pgfIY As Long, pgfIX2 As Long, pgfSX As Single, pgfSY As Single
    Dim pgfA As Single, pgfSum As Single, pgfNorm As Single, pgfTop As Single, pgfBot As Single
    pgfA = 1 : pgfSum = 0 : pgfNorm = 0 : pgfPx = 4
    For pgfO = 0 To PGN_OCT - 1
        pgfPy = pgfPx \ 2
        pgfX = pgfU * pgfPx : pgfY = pgfW * pgfPy
        pgfIX = Int(pgfX) : pgfIY = Int(pgfY)
        pgfSX = pgfX - pgfIX : pgfSY = pgfY - pgfIY
        pgfIX = pgfIX Mod pgfPx : If pgfIX < 0 Then pgfIX = pgfIX + pgfPx
        pgfIX2 = (pgfIX + 1) Mod pgfPx
        If pgfIY >= pgfPy Then pgfIY = pgfPy - 1 : pgfSY = 1
        If pgfIY < 0 Then pgfIY = 0 : pgfSY = 0
        pgfSX = pgfSX * pgfSX * (3 - 2 * pgfSX) : pgfSY = pgfSY * pgfSY * (3 - 2 * pgfSY)
        pgfTop = pgnLat(pgfF, pgfO, pgfIX, pgfIY) + (pgnLat(pgfF, pgfO, pgfIX2, pgfIY) - pgnLat(pgfF, pgfO, pgfIX, pgfIY)) * pgfSX
        pgfBot = pgnLat(pgfF, pgfO, pgfIX, pgfIY + 1) + (pgnLat(pgfF, pgfO, pgfIX2, pgfIY + 1) - pgnLat(pgfF, pgfO, pgfIX, pgfIY + 1)) * pgfSX
        pgfSum = pgfSum + (pgfTop + (pgfBot - pgfTop) * pgfSY) * pgfA
        pgfNorm = pgfNorm + pgfA
        pgfA = pgfA * 0.5 : pgfPx = pgfPx * 2
    Next pgfO
    PGN_Fbm! = pgfSum / pgfNorm
End Function

' The surface: maria (dark, smooth lowlands) from a broad noise field, brighter highlands with
' fine mottling (both fields evaluated on a half-resolution grid and interpolated), and pgCraters
' craters (sizes from a power law: many small, a few large) stamped into a height field as a bowl
' inside a raised rim, their rims bright. The height field becomes slopes (east, north), and the
' surface is lit for the globe turned by pgLonOff (only the half facing the viewer). PGN_Begin
' starts it; each PGN_Step% does one fixed slice of the work (about 70 in all) and returns
' pgnReady, so a game can spread it over frames; PGN_Generate does it all at once.
Sub PGN_Begin (pgSeed As Long, pgCraters As Long, pgLonOff As Single)
    Dim pgF As Integer, pgO As Integer, pgI As Long, pgJ As Long, pgN As Long
    pgN = PGN_TW * PGN_TH
    pgnSeed = pgSeed : pgnCraters = pgCraters : pgnLonOff = pgLonOff
    pgnReady = 0 : pgnStage = 1 : pgnPos = 0
    ReDim pgnLat(0 To 1, 0 To PGN_OCT - 1, 0 To 4 * 2 ^ (PGN_OCT - 1), 0 To 2 * 2 ^ (PGN_OCT - 1)) As Single
    For pgF = 0 To 1
        For pgO = 0 To PGN_OCT - 1
            For pgI = 0 To 4 * 2 ^ pgO
                For pgJ = 0 To 2 * 2 ^ pgO
                    pgnLat(pgF, pgO, pgI, pgJ) = PGN_Hash!(pgI, pgJ + 4096 * pgO, pgSeed + 7919 * pgF)
                Next pgJ
            Next pgI
        Next pgO
    Next pgF
    For pgI = 0 To 2 * PGN_ASIN_N
        pgnAsin(pgI) = _Asin(pgI / PGN_ASIN_N - 1) / (2 * _Pi) * PGN_TW
    Next pgI
    ReDim pgnM2(0 To (PGN_TW \ 2) * (PGN_TH \ 2) - 1) As Single, pgnD2(0 To (PGN_TW \ 2) * (PGN_TH \ 2) - 1) As Single
    ReDim pgnAlb(0 To pgN - 1) As Single, pgnLit(0 To pgN - 1) As Single
    ReDim pgnGE(0 To pgN - 1) As Single, pgnGN(0 To pgN - 1) As Single
    ReDim pgnH(0 To pgN - 1) As Single
End Sub

' Drops the surface's tables (the slingshot's exit, #356): nothing is ready and the next
' PGN_Begin starts again from stage 1.
Sub PGN_Free
    ReDim pgnAlb(0) As Single, pgnGE(0) As Single, pgnGN(0) As Single, pgnLit(0) As Single
    ReDim pgnLat(0, 0, 0, 0) As Single
    ReDim pgnM2(0) As Single, pgnD2(0) As Single, pgnH(0) As Single
    pgnReady = 0 : pgnStage = 0 : pgnPos = 0
End Sub

Sub PGN_Generate (pgSeed As Long, pgCraters As Long, pgLonOff As Single)
    PGN_Begin pgSeed, pgCraters, pgLonOff
    Do While PGN_Step% = 0
    Loop
End Sub

Function PGN_Step%
    Dim pgI As Long, pgX As Long, pgY As Long, pgY0 As Long, pgY1 As Long, pgX0 As Long, pgX1 As Long
    Dim pgM As Single, pgD As Single, pgK As Long, pgW2 As Long, pgH2 As Long, pgK1 As Long
    Dim pgCL As Single, pgCB As Single, pgRho As Single, pgCos As Single, pgLat As Single, pgLon As Single
    Dim pgDL As Single, pgDB As Single, pgT As Single, pgRim As Single, pgDepth As Single, pgXX As Long, pgAge As Single
    Dim pgHX As Single, pgHY As Single, pgIX As Long, pgIY As Long, pgIX2 As Long, pgSX As Single, pgSY As Single
    Dim pgVL As Single, pgSB As Single, pgCB2 As Single
    pgW2 = PGN_TW \ 2 : pgH2 = PGN_TH \ 2
    Select Case pgnStage
        Case 1 ' the two noise fields, 8 half-resolution rows a slice
            pgY1 = pgnPos + 7 : If pgY1 > pgH2 - 1 Then pgY1 = pgH2 - 1
            For pgY = pgnPos To pgY1
                For pgX = 0 To pgW2 - 1
                    pgnM2(pgY * pgW2 + pgX) = PGN_Smooth!(0.5, 0.6, PGN_Fbm!(0, (pgX + 0.5) / pgW2, (pgY + 0.5) / pgH2))
                    pgnD2(pgY * pgW2 + pgX) = PGN_Fbm!(1, (pgX + 0.5) / pgW2, (pgY + 0.5) / pgH2)
                Next pgX
            Next pgY
            pgnPos = pgY1 + 1
            If pgnPos >= pgH2 Then pgnStage = 2 : pgnPos = 0
        Case 2 ' albedo and height from them, 64 rows a slice
            pgY1 = pgnPos + 63 : If pgY1 > PGN_TH - 1 Then pgY1 = PGN_TH - 1
            For pgY = pgnPos To pgY1
                pgHY = (pgY + 0.5) / 2 - 0.5
                If pgHY < 0 Then pgHY = 0
                If pgHY > pgH2 - 1.001 Then pgHY = pgH2 - 1.001
                pgIY = Int(pgHY) : pgSY = pgHY - pgIY
                For pgX = 0 To PGN_TW - 1
                    pgHX = (pgX + 0.5) / 2 - 0.5
                    If pgHX < 0 Then pgHX = pgHX + pgW2
                    pgIX = Int(pgHX) : pgSX = pgHX - pgIX
                    If pgIX >= pgW2 Then pgIX = pgIX - pgW2
                    pgIX2 = pgIX + 1 : If pgIX2 >= pgW2 Then pgIX2 = 0
                    pgM = (pgnM2(pgIY * pgW2 + pgIX) * (1 - pgSX) + pgnM2(pgIY * pgW2 + pgIX2) * pgSX) * (1 - pgSY) + (pgnM2((pgIY + 1) * pgW2 + pgIX) * (1 - pgSX) + pgnM2((pgIY + 1) * pgW2 + pgIX2) * pgSX) * pgSY
                    pgD = (pgnD2(pgIY * pgW2 + pgIX) * (1 - pgSX) + pgnD2(pgIY * pgW2 + pgIX2) * pgSX) * (1 - pgSY) + (pgnD2((pgIY + 1) * pgW2 + pgIX) * (1 - pgSX) + pgnD2((pgIY + 1) * pgW2 + pgIX2) * pgSX) * pgSY
                    pgnAlb(pgY * PGN_TW + pgX) = 0.68 + 0.24 * (pgD - 0.5) - 0.36 * pgM
                    pgnH(pgY * PGN_TW + pgX) = 0.012 * (pgD - 0.5) * (1 - 0.7 * pgM) - 0.01 * pgM
                Next pgX
            Next pgY
            pgnPos = pgY1 + 1
            If pgnPos >= PGN_TH Then pgnStage = 3 : pgnPos = 1 : Erase pgnM2, pgnD2
        Case 3 ' craters, 100 a slice
            pgK1 = pgnPos + 99 : If pgK1 > pgnCraters Then pgK1 = pgnCraters
            For pgK = pgnPos To pgK1
                pgCL = PGN_Hash!(pgK, 1, pgnSeed) * 2 * _Pi
                pgCB = _Asin(2 * PGN_Hash!(pgK, 2, pgnSeed) - 1) * 0.92
                pgRho = 0.006 * (0.14 / 0.006) ^ (PGN_Hash!(pgK, 3, pgnSeed) ^ 2.6)
                pgAge = PGN_Hash!(pgK, 4, pgnSeed)
                pgDepth = pgRho * (0.15 - 0.08 * pgAge)
                pgCos = Cos(pgCB) : If pgCos < 0.2 Then pgCos = 0.2
                pgY0 = Int((0.5 - (pgCB + pgRho * 1.6) / _Pi) * PGN_TH) : pgY1 = Int((0.5 - (pgCB - pgRho * 1.6) / _Pi) * PGN_TH) + 1
                pgX0 = Int((pgCL - pgRho * 1.6 / pgCos) / (2 * _Pi) * PGN_TW) : pgX1 = Int((pgCL + pgRho * 1.6 / pgCos) / (2 * _Pi) * PGN_TW) + 1
                If pgY0 < 0 Then pgY0 = 0
                If pgY1 > PGN_TH - 1 Then pgY1 = PGN_TH - 1
                For pgY = pgY0 To pgY1
                    pgLat = (0.5 - (pgY + 0.5) / PGN_TH) * _Pi
                    pgDB = pgLat - pgCB : pgSB = Cos(pgLat)
                    For pgXX = pgX0 To pgX1
                        pgX = pgXX Mod PGN_TW : If pgX < 0 Then pgX = pgX + PGN_TW
                        pgLon = (pgXX + 0.5) / PGN_TW * 2 * _Pi
                        pgDL = (pgLon - pgCL) * pgSB
                        pgT = Sqr(pgDL * pgDL + pgDB * pgDB) / pgRho
                        If pgT < 1.6 Then
                            pgI = pgY * PGN_TW + pgX
                            pgRim = Exp(-((pgT - 1) / 0.2) ^ 2)
                            If pgT < 1 Then
                                pgnH(pgI) = pgnH(pgI) + pgDepth * (pgT * pgT - 1) + pgDepth * 0.25 * pgRim
                                pgnAlb(pgI) = pgnAlb(pgI) - 0.05 * (1 - pgAge) * (1 - pgT)
                            Else
                                pgnH(pgI) = pgnH(pgI) + pgDepth * 0.25 * pgRim
                            End If
                            pgnAlb(pgI) = pgnAlb(pgI) + 0.1 * (1 - pgAge) * pgRim
                        End If
                    Next pgXX
                Next pgY
            Next pgK
            pgnPos = pgK1 + 1
            If pgnPos > pgnCraters Then pgnStage = 4 : pgnPos = 0
        Case 4 ' slopes (height per radian east, over cos latitude, and north) and the light, 32 rows a slice
            pgY1 = pgnPos + 31 : If pgY1 > PGN_TH - 1 Then pgY1 = PGN_TH - 1
            For pgY = pgnPos To pgY1
                pgLat = (0.5 - (pgY + 0.5) / PGN_TH) * _Pi
                pgSB = Sin(pgLat) : pgCB2 = Cos(pgLat)
                pgCos = pgCB2 : If pgCos < 0.2 Then pgCos = 0.2
                For pgX = 0 To PGN_TW - 1
                    pgI = pgY * PGN_TW + pgX
                    pgnGE(pgI) = (pgnH(pgY * PGN_TW + (pgX + 1) Mod PGN_TW) - pgnH(pgY * PGN_TW + (pgX + PGN_TW - 1) Mod PGN_TW)) / (2 * 2 * _Pi / PGN_TW) / pgCos
                    If pgY > 0 And pgY < PGN_TH - 1 Then pgnGN(pgI) = (pgnH(pgI - PGN_TW) - pgnH(pgI + PGN_TW)) / (2 * _Pi / PGN_TH) Else pgnGN(pgI) = 0
                    If pgnAlb(pgI) < 0.05 Then pgnAlb(pgI) = 0.05
                    If pgnAlb(pgI) > 1 Then pgnAlb(pgI) = 1
                    pgVL = (pgX + 0.5) / PGN_TW * 2 * _Pi - pgnLonOff
                    pgVL = pgVL - Int((pgVL + _Pi) / (2 * _Pi)) * 2 * _Pi
                    If Abs(pgVL) < _Pi / 2 + 0.05 Then
                        pgnLit(pgI) = pgnAlb(pgI) * PGN_Shade!(pgCB2 * Sin(pgVL), pgSB, pgCB2 * Cos(pgVL), pgnGE(pgI), pgnGN(pgI), pgVL, pgLat)
                    Else
                        pgnLit(pgI) = 0
                    End If
                Next pgX
            Next pgY
            pgnPos = pgY1 + 1
            If pgnPos >= PGN_TH Then pgnStage = 5 : Erase pgnH : pgnReady = -1
    End Select
    PGN_Step% = pgnReady
End Function

Function PGN_Albedo! (pgaLon As Single, pgaLat As Single)
    Dim pgaX As Single, pgaY As Single, pgaIX As Long, pgaIY As Long, pgaIX2 As Long, pgaSX As Single, pgaSY As Single
    pgaX = pgaLon / (2 * _Pi) * PGN_TW - 0.5
    pgaX = pgaX - Int(pgaX / PGN_TW) * PGN_TW
    pgaY = (0.5 - pgaLat / _Pi) * PGN_TH - 0.5
    If pgaY < 0 Then pgaY = 0
    If pgaY > PGN_TH - 1.001 Then pgaY = PGN_TH - 1.001
    pgaIX = Int(pgaX) : pgaIY = Int(pgaY)
    pgaSX = pgaX - pgaIX : pgaSY = pgaY - pgaIY
    If pgaIX >= PGN_TW Then pgaIX = 0
    pgaIX2 = pgaIX + 1 : If pgaIX2 >= PGN_TW Then pgaIX2 = 0
    PGN_Albedo! = (pgnAlb(pgaIY * PGN_TW + pgaIX) * (1 - pgaSX) + pgnAlb(pgaIY * PGN_TW + pgaIX2) * pgaSX) * (1 - pgaSY) + (pgnAlb((pgaIY + 1) * PGN_TW + pgaIX) * (1 - pgaSX) + pgnAlb((pgaIY + 1) * PGN_TW + pgaIX2) * pgaSX) * pgaSY
End Function

' The disc of radius prR centred (prCX, prCY) into image prDst, only within its bounds. Per row:
' the latitude, the row's half-width cos(lat); per pixel: the longitude from the arcsine table.
Sub PGN_Render (prDst As Long, prCX As Single, prCY As Single, prR As Single, prTR As Single, prTG As Single, prTB As Single, prAlpha As Single, prBlend As Integer)
    Dim prM As _MEM, prW As Long, prH As Long, prX As Long, prY As Long, prX0 As Long, prX1 As Long, prY0 As Long, prY1 As Long
    Dim prU As Single, prV As Single, prD2 As Single, prA As Single, prLat As Single, prIn2 As Single, prRho As Single
    Dim prTX As Single, prTY As Single, prIX As Long, prIY As Long, prIX2 As Long, prSX As Single, prSY As Single
    Dim prB As Single, prHalf As Single, prC As Single, prInv As Single, prRow0 As Long, prRow1 As Long, prBase As Single
    Dim prPix As _Unsigned Long, prOld As _Unsigned Long, prOff As _Offset
    Dim prS As Single, prL As Long, prRowOff As _Offset, prDX As Single
    If pgnReady = 0 Or prR < 1 Or prAlpha <= 0 Then Exit Sub
    For prL = 0 To 255
        pgnPal(prL) = _RGB32(prL * prTR, prL * prTG, prL * prTB)
    Next prL
    prW = _Width(prDst) : prH = _Height(prDst)
    prInv = 1 / prR
    prIn2 = (1 - 0.5 * prInv) ^ 2
    prBase = pgnLonOff / (2 * _Pi) * PGN_TW - 0.5
    prBase = prBase - Int(prBase / PGN_TW) * PGN_TW
    prY0 = Int(prCY - prR - 1) : prY1 = Int(prCY + prR + 1)
    If prY0 < 0 Then prY0 = 0
    If prY1 > prH - 1 Then prY1 = prH - 1
    prM = _MemImage(prDst)
    For prY = prY0 To prY1
        prV = (prY + 0.5 - prCY) * prInv
        If Abs(prV) < 1 + prInv Then
            prHalf = 1 - prV * prV : If prHalf < 0 Then prHalf = 0
            prRho = Sqr(prHalf) : If prRho < 0.0001 Then prRho = 0.0001
            prHalf = prRho * prR + 1.5
            prX0 = Int(prCX - prHalf) : prX1 = Int(prCX + prHalf)
            If prX0 < 0 Then prX0 = 0
            If prX1 > prW - 1 Then prX1 = prW - 1
            prC = -prV : If prC > 1 Then prC = 1
            If prC < -1 Then prC = -1
            prLat = _Asin(prC)
            prTY = (0.5 - prLat / _Pi) * PGN_TH - 0.5
            If prTY < 0 Then prTY = 0
            If prTY > PGN_TH - 1.001 Then prTY = PGN_TH - 1.001
            prIY = Int(prTY) : prSY = prTY - prIY
            prRow0 = prIY * PGN_TW : prRow1 = prRow0 + PGN_TW
            prRowOff = prM.OFFSET + prY * prW * 4
            prDX = prInv / prRho * PGN_ASIN_N
            prS = ((prX0 + 0.5 - prCX) * prInv / prRho + 1) * PGN_ASIN_N
            For prX = prX0 To prX1
                prU = (prX + 0.5 - prCX) * prInv
                prD2 = prU * prU + prV * prV
                If prD2 <= prIn2 Then
                    prA = 1
                Else
                    prA = (1 - Sqr(prD2)) * prR + 0.5
                End If
                If prA > 0 Then
                    If prA > 1 Then prA = 1
                    ' longitude: asin(u / cos(lat)), from the table (index 0..2N spans -1..1)
                    If prS < 0 Then
                        prTX = pgnAsin(0)
                    ElseIf prS >= 2 * PGN_ASIN_N Then
                        prTX = pgnAsin(2 * PGN_ASIN_N)
                    Else
                        prL = Int(prS)
                        prTX = pgnAsin(prL) + (pgnAsin(prL + 1) - pgnAsin(prL)) * (prS - prL)
                    End If
                    prTX = prTX + prBase
                    If prTX < 0 Then prTX = prTX + PGN_TW
                    If prTX >= PGN_TW Then prTX = prTX - PGN_TW
                    prIX = Int(prTX) : prSX = prTX - prIX
                    If prIX >= PGN_TW Then prIX = 0
                    prIX2 = prIX + 1 : If prIX2 >= PGN_TW Then prIX2 = 0
                    prB = ((pgnLit(prRow0 + prIX) * (1 - prSX) + pgnLit(prRow0 + prIX2) * prSX) * (1 - prSY) + (pgnLit(prRow1 + prIX) * (1 - prSX) + pgnLit(prRow1 + prIX2) * prSX) * prSY) * PGN_GAIN
                    prL = prB : If prL > 255 Then prL = 255
                    prOff = prRowOff + prX * 4
                    prA = prA * prAlpha
                    If prA >= 1 Then
                        prPix = pgnPal(prL)
                    ElseIf prBlend Then
                        _MemGet prM, prOff, prOld
                        prPix = pgnPal(prL)
                        prPix = _RGB32(_Red32(prOld) + (_Red32(prPix) - _Red32(prOld)) * prA, _Green32(prOld) + (_Green32(prPix) - _Green32(prOld)) * prA, _Blue32(prOld) + (_Blue32(prPix) - _Blue32(prOld)) * prA)
                    Else
                        prPix = pgnPal(prL)
                        prPix = _RGBA32(_Red32(prPix), _Green32(prPix), _Blue32(prPix), prA * 255)
                    End If
                    _MemPut prM, prOff, prPix
                End If
                prS = prS + prDX
            Next prX
        End If
    Next prY
    _MemFree prM
End Sub
$Checking:On

Function PGN_BakeDisc& (pbR As Long, pbTR As Single, pbTG As Single, pbTB As Single)
    Dim pbImg As Long
    If pgnReady = 0 Then Exit Function
    pbImg = _NewImage(2 * pbR + 2, 2 * pbR + 2, 32)
    PGN_Render pbImg, pbR + 1, pbR + 1, pbR, pbTR, pbTG, pbTB, 1, 0
    PGN_BakeDisc& = pbImg
End Function

' A banded giant (#356: level 2's ice giant), the gas-giant counterpart of the cratered bodies above:
' no surface, no craters, only smooth horizontal cloud bands with a little turbulence, a soft
' terminator, limb darkening, a thin haze past the limb, and an optional faint ring.
'   PGN_GiantSetup seed, bands, c1, c2, c3   the band table: c1..c3 (_RGB32) blended by a sum of
'                                   seeded waves down the latitudes, bands of them pole to pole
'   PGN_RenderGiant dst, cx, cy, r, bright, ringIn, ringOut, ringOpen, ringTilt, ringA
'                                   draw it per pixel over dst at radius r, lit at bright 0..1: the disc
'                                   is always opaque (a dim giant is dark, never see-through), its haze
'                                   and ring dimmed with it;
'                                   the ring spans ringIn..ringOut radii, open by ringOpen (minor/major),
'                                   tilted ringTilt degrees, at opacity ringA (0: none); its far half
'                                   is hidden by the disc
Const PGN_GBANDS = 512
Dim Shared pgnGR(0 To PGN_GBANDS - 1) As Single, pgnGG(0 To PGN_GBANDS - 1) As Single, pgnGB(0 To PGN_GBANDS - 1) As Single
Dim Shared pgnGiantOk As Integer

Sub PGN_GiantSetup (pggSeed As Long, pggBands As Single, pggC1 As _Unsigned Long, pggC2 As _Unsigned Long, pggC3 As _Unsigned Long)
    Dim pggI As Long, pggT As Single, pggV As Single, pggK As Single
    Dim pggP1 As Single, pggP2 As Single, pggP3 As Single
    pggP1 = PGN_Hash!(pggSeed, 1, 71) * 2 * _Pi
    pggP2 = PGN_Hash!(pggSeed, 2, 71) * 2 * _Pi
    pggP3 = PGN_Hash!(pggSeed, 3, 71) * 2 * _Pi
    For pggI = 0 To PGN_GBANDS - 1
        pggT = pggI / (PGN_GBANDS - 1)
        pggV = 0.5 + 0.3 * Sin(pggT * pggBands * _Pi + pggP1) + 0.15 * Sin(pggT * pggBands * 2.37 * _Pi + pggP2) + 0.08 * Sin(pggT * pggBands * 5.1 * _Pi + pggP3)
        ' the poles paler and calmer
        pggK = Abs(pggT - 0.5) * 2 : pggK = pggK * pggK * pggK
        pggV = pggV + (0.85 - pggV) * pggK
        If pggV < 0 Then pggV = 0
        If pggV > 1 Then pggV = 1
        If pggV < 0.5 Then
            pggK = pggV * 2
            pgnGR(pggI) = _Red32(pggC1) + (_Red32(pggC2) - _Red32(pggC1)) * pggK
            pgnGG(pggI) = _Green32(pggC1) + (_Green32(pggC2) - _Green32(pggC1)) * pggK
            pgnGB(pggI) = _Blue32(pggC1) + (_Blue32(pggC2) - _Blue32(pggC1)) * pggK
        Else
            pggK = pggV * 2 - 1
            pgnGR(pggI) = _Red32(pggC2) + (_Red32(pggC3) - _Red32(pggC2)) * pggK
            pgnGG(pggI) = _Green32(pggC2) + (_Green32(pggC3) - _Green32(pggC2)) * pggK
            pgnGB(pggI) = _Blue32(pggC2) + (_Blue32(pggC3) - _Blue32(pggC2)) * pggK
        End If
    Next pggI
    pgnGiantOk = -1
End Sub

$Checking:Off
Sub PGN_RenderGiant (pgrDst As Long, pgrCX As Single, pgrCY As Single, pgrR As Single, pgrAlpha As Single, pgrRIn As Single, pgrROut As Single, pgrOpen As Single, pgrTilt As Single, pgrRingA As Single)
    Dim pgrM As _MEM, pgrW As Long, pgrH As Long, pgrX As Long, pgrY As Long, pgrX0 As Long, pgrX1 As Long, pgrY0 As Long, pgrY1 As Long
    Dim pgrU As Single, pgrV As Single, pgrD2 As Single, pgrD As Single, pgrNZ As Single, pgrInv As Single, pgrExt As Single
    Dim pgrCs As Single, pgrSn As Single, pgrRu As Single, pgrRv As Single, pgrRho As Single, pgrRa As Single
    Dim pgrLat As Single, pgrI As Long, pgrDot As Single, pgrSh As Single, pgrA As Single, pgrHz As Single
    Dim pgrCr As Single, pgrCg As Single, pgrCb As Single, pgrOr As Single, pgrOg As Single, pgrOb As Single
    Dim pgrOld As _Unsigned Long, pgrOff As _Offset, pgrRowOff As _Offset, pgrFront As Integer, pgrDisc As Single
    If pgnGiantOk = 0 Or pgrR < 1 Or pgrAlpha < 0 Then Exit Sub
    If pgrOpen < 0.02 Then pgrOpen = 0.02
    pgrW = _Width(pgrDst) : pgrH = _Height(pgrDst)
    pgrInv = 1 / pgrR
    pgrExt = 1.08
    If pgrRingA > 0 And pgrROut > pgrExt Then pgrExt = pgrROut
    pgrX0 = Int(pgrCX - pgrExt * pgrR - 1) : pgrX1 = Int(pgrCX + pgrExt * pgrR + 1)
    pgrY0 = Int(pgrCY - pgrExt * pgrR - 1) : pgrY1 = Int(pgrCY + pgrExt * pgrR + 1)
    If pgrX0 < 0 Then pgrX0 = 0
    If pgrY0 < 0 Then pgrY0 = 0
    If pgrX1 > pgrW - 1 Then pgrX1 = pgrW - 1
    If pgrY1 > pgrH - 1 Then pgrY1 = pgrH - 1
    If pgrX0 > pgrX1 Or pgrY0 > pgrY1 Then Exit Sub
    pgrCs = Cos(pgrTilt * _Pi / 180) : pgrSn = Sin(pgrTilt * _Pi / 180)
    pgrM = _MemImage(pgrDst)
    For pgrY = pgrY0 To pgrY1
        pgrV = (pgrY + 0.5 - pgrCY) * pgrInv
        pgrRowOff = pgrM.OFFSET + pgrY * pgrW * 4
        For pgrX = pgrX0 To pgrX1
            pgrU = (pgrX + 0.5 - pgrCX) * pgrInv
            pgrD2 = pgrU * pgrU + pgrV * pgrV
            ' the ring: its radius in its own plane, and which half (the near half is below the tilted axis)
            pgrRa = 0
            If pgrRingA > 0 Then
                pgrRu = pgrU * pgrCs + pgrV * pgrSn
                pgrRv = -pgrU * pgrSn + pgrV * pgrCs
                pgrRho = Sqr(pgrRu * pgrRu + (pgrRv / pgrOpen) * (pgrRv / pgrOpen))
                If pgrRho > pgrRIn And pgrRho < pgrROut Then
                    pgrRa = (pgrRho - pgrRIn) / (pgrROut - pgrRIn)
                    pgrRa = pgrRingA * (0.55 + 0.45 * Sin(pgrRa * 23.0)) * Sin(pgrRa * _Pi)
                    pgrFront = (pgrRv > 0)
                End If
            End If
            If pgrD2 < 1.1664 Or pgrRa > 0 Then
                pgrOff = pgrRowOff + pgrX * 4
                _MemGet pgrM, pgrOff, pgrOld
                pgrOr = _Red32(pgrOld) : pgrOg = _Green32(pgrOld) : pgrOb = _Blue32(pgrOld)
                pgrDisc = 0
                If pgrD2 < 1.1664 Then
                    pgrD = Sqr(pgrD2)
                    pgrDisc = (1 - pgrD) * pgrR + 0.5
                    If pgrDisc > 1 Then pgrDisc = 1
                    If pgrDisc < 0 Then pgrDisc = 0
                End If
                ' the far half of the ring, behind the disc
                If pgrRa > 0 And pgrFront = 0 Then
                    pgrA = pgrRa * pgrAlpha
                    pgrOr = pgrOr + (215 - pgrOr) * pgrA : pgrOg = pgrOg + (235 - pgrOg) * pgrA : pgrOb = pgrOb + (240 - pgrOb) * pgrA
                End If
                If pgrDisc > 0 Then
                    pgrNZ = 1 - pgrD2 : If pgrNZ < 0 Then pgrNZ = 0
                    pgrNZ = Sqr(pgrNZ)
                    ' latitude from the height, the bands bent a little by a slow swirl
                    pgrLat = -pgrV + 0.025 * Sin(pgrU * 9.0 + pgrV * 23.0) * pgrNZ
                    pgrI = Int((pgrLat * 0.5 + 0.5) * (PGN_GBANDS - 1))
                    If pgrI < 0 Then pgrI = 0
                    If pgrI > PGN_GBANDS - 1 Then pgrI = PGN_GBANDS - 1
                    pgrDot = pgrU * PGN_LX - pgrV * PGN_LY + pgrNZ * PGN_LZ
                    pgrSh = (pgrDot + 0.2) / 0.7 : If pgrSh < 0 Then pgrSh = 0
                    If pgrSh > 1 Then pgrSh = 1
                    pgrSh = pgrSh * pgrSh * (3 - 2 * pgrSh)
                    pgrSh = (0.04 + 0.96 * pgrSh) * (0.6 + 0.4 * pgrNZ)
                    pgrSh = pgrSh * pgrAlpha
                    pgrCr = pgnGR(pgrI) * pgrSh : pgrCg = pgnGG(pgrI) * pgrSh : pgrCb = pgnGB(pgrI) * pgrSh
                    pgrA = pgrDisc
                    pgrOr = pgrOr + (pgrCr - pgrOr) * pgrA : pgrOg = pgrOg + (pgrCg - pgrOg) * pgrA : pgrOb = pgrOb + (pgrCb - pgrOb) * pgrA
                End If
                ' the haze: a thin lit glow past the limb
                If pgrD2 > 0.96 And pgrD2 < 1.1664 Then
                    pgrHz = 1 - Abs(Sqr(pgrD2) - 1) / 0.08 : If pgrHz < 0 Then pgrHz = 0
                    pgrDot = (pgrU * PGN_LX - pgrV * PGN_LY) * 1.4 + 0.3 : If pgrDot < 0 Then pgrDot = 0
                    If pgrDot > 1 Then pgrDot = 1
                    pgrA = 0.35 * pgrHz * pgrDot * pgrAlpha
                    pgrOr = pgrOr + (170 - pgrOr) * pgrA : pgrOg = pgrOg + (230 - pgrOg) * pgrA : pgrOb = pgrOb + (245 - pgrOb) * pgrA
                End If
                If pgrRa > 0 And pgrFront <> 0 Then
                    pgrA = pgrRa * pgrAlpha
                    pgrOr = pgrOr + (215 - pgrOr) * pgrA : pgrOg = pgrOg + (235 - pgrOg) * pgrA : pgrOb = pgrOb + (240 - pgrOb) * pgrA
                End If
                _MemPut pgrM, pgrOff, _RGB32(pgrOr, pgrOg, pgrOb) As _UNSIGNED LONG
            End If
        Next pgrX
    Next pgrY
    _MemFree pgrM
End Sub
$Checking:On
