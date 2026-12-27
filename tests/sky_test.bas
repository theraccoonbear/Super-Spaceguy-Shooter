' sky_test.bas -- the sky rule (CAM_SkyAt, src/3d/camrig.bas, #541)
'
' A body placed on the sky at a direction shows on the same pixel as a far star straight along
' it, drawn by the real starfield (E3D_StarfieldDraw), within a pixel: over views turned in yaw
' and pitch, rolled (the slingshot's scenery view) and not (its play layer), at two FOVs, and
' still after the camera moves across with the far layer following it. CAM_SkyTan! turns a
' screen offset at the rest view into the direction that shows there, and a direction behind the
' view is refused. A rolled view turns the sky about the rail's point by minus the roll, the belt's rule.
'
' Build: ./tools/buildqb tests/sky_test.bas
' Run:   builds/sky_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'

Sub DBG_Print (skDbg As String) : End Sub

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/3d/camrig.bas'

Dim Shared skPassed As Integer, skFailed As Integer, skImg As Long

Sub SK_Assert (skaCond As Integer, skaName As String)
    If skaCond Then
        skPassed = skPassed + 1
    Else
        Print "FAIL  " + skaName
        skFailed = skFailed + 1
    End If
End Sub

' The view from (px, py, pz) toward (tx, ty, tz), rolled by roll radians, at fov.
Sub SK_View (skvPX As Single, skvPY As Single, skvPZ As Single, skvTX As Single, skvTY As Single, skvTZ As Single, skvRoll As Single, skvFov As Single, skvVp As E3D_Matrix4)
    Dim skvC As E3D_Camera, skvProj As E3D_Matrix4, skvView As E3D_Matrix4
    skvC.POS.x = skvPX : skvC.POS.y = skvPY : skvC.POS.z = skvPZ
    skvC.target.x = skvTX : skvC.target.y = skvTY : skvC.target.z = skvTZ
    skvC.up.x = 0 : skvC.up.y = Cos(skvRoll) : skvC.up.z = Sin(skvRoll)
    skvC.fov = skvFov : skvC.nearZ = 0.1 : skvC.farZ = 100
    E3D_MatPerspective skvC, scrW / scrH, skvProj
    E3D_MatLookAt skvC, skvView
    E3D_MatMul skvProj, skvView, skvVp
End Sub

' Draws the starfield through vp and finds its one lit pixel; found 0 when none is on screen.
Sub SK_StarPixel (skpVp As E3D_Matrix4, skpX As Integer, skpY As Integer, skpFound As Integer)
    Dim skpI As Integer, skpJ As Integer
    _Dest skImg : Cls , _RGB32(0, 0, 0)
    E3D_StarfieldDraw skpVp, scrW, scrH
    _Dest _Console
    _Source skImg
    skpFound = 0
    For skpJ = 0 To scrH - 1
        For skpI = 0 To scrW - 1
            If Point(skpI, skpJ) <> _RGB32(0, 0, 0) Then skpX = skpI : skpY = skpJ : skpFound = skpFound + 1
        Next skpI
    Next skpJ
    _Source 0
End Sub

Dim skRoll(0 To 2) As Single, skFov(0 To 1) As Single, skTY(0 To 1) As Single, skTZ(0 To 1) As Single
Dim skDY(0 To 3) As Single, skDZ(0 To 3) As Single
Dim skR As Integer, skF As Integer, skT As Integer, skD As Integer, skMove As Integer, skCases As Integer
Dim skPY As Single, skPZ As Single, skVp As E3D_Matrix4, skSX As Single, skSY As Single, skOk As Integer
Dim skX As Integer, skY As Integer, skFound As Integer, skWorst As Single, skName As String

Print "=== sky_test ==="
scrW = 320 : scrH = 240
skImg = _NewImage(scrW, scrH, 32)
skRoll(0) = 0 : skRoll(1) = 0.5 : skRoll(2) = -1.2
skFov(0) = GAME_FOV : skFov(1) = 90
skTY(0) = 1.047 : skTZ(0) = 0.4 : skTY(1) = -1.5 : skTZ(1) = 3.6
skDY(0) = 0 : skDZ(0) = 0
skDY(1) = 0.25 : skDZ(1) = -0.4
skDY(2) = -0.3 : skDZ(2) = 0.55
skDY(3) = 0.1 : skDZ(3) = 0.7

E3D_StarfieldInit 0, 0
E3D_sfCount = 1 : E3D_sfClr(1) = _RGB32(255, 255, 255) : E3D_sfVX(1) = 0 : E3D_sfF(1) = 1 : E3D_sfLocked = 0
For skR = 0 To 2
    For skF = 0 To 1
        For skT = 0 To 1
            For skD = 0 To 3
                For skMove = 0 To 1
                    ' a far star 30 units along the direction from the camera
                    skPY = 1.047 : skPZ = 0.4
                    E3D_sfX(1) = 30 : E3D_sfY(1) = skPY + 30 * skDY(skD) : E3D_sfZ(1) = skPZ + 30 * skDZ(skD)
                    E3D_sfLastCamY = skPY : E3D_sfLastCamZ = skPZ
                    If skMove Then
                        ' the camera moves across; the far layer follows it
                        skPY = skPY + 0.8 : skPZ = skPZ - 1.3
                        E3D_StarfieldUpdate 0, skPY, skPZ
                    End If
                    SK_View 0, skPY, skPZ, 14.7, skPY + skTY(skT) - 1.047, skPZ + skTZ(skT) - 0.4, skRoll(skR), skFov(skF), skVp
                    CAM_SkyAt skVp, 1, skDY(skD), skDZ(skD), skSX, skSY, skOk
                    SK_StarPixel skVp, skX, skY, skFound
                    skName = "roll" + Str$(skRoll(skR)) + " fov" + Str$(skFov(skF)) + " view" + Str$(skT) + " dir" + Str$(skD) + " moved" + Str$(skMove)
                    If skOk And skSX >= 1 And skSX < scrW - 1 And skSY >= 1 And skSY < scrH - 1 Then
                        SK_Assert skFound = 1, skName + ": the star shows (" + Str$(skFound) + " lit)"
                        If skFound = 1 Then
                            SK_Assert Abs(skX - skSX) <= 1 And Abs(skY - skSY) <= 1, skName + ": sky" + Str$(skSX) + Str$(skSY) + " star" + Str$(skX) + Str$(skY)
                            If Abs(skX - skSX) > skWorst Then skWorst = Abs(skX - skSX)
                            If Abs(skY - skSY) > skWorst Then skWorst = Abs(skY - skSY)
                            skCases = skCases + 1
                        End If
                    Else
                        SK_Assert skFound = 0, skName + ": off screen, as the star is"
                    End If
                Next skMove
            Next skD
        Next skT
    Next skF
Next skR
If skFailed = 0 Then Print "PASS  a body on the sky shows where a far star along its direction does:" + Str$(skCases) + " views on screen, worst" + Str$(skWorst) + " px"
SK_Assert skCases >= 60, "most cases are on screen (" + Str$(skCases) + ")"

' the rest view straight down +X: a screen offset as CAM_SkyTan! gives shows at that offset
Dim skOX(0 To 3) As Single, skOY(0 To 3) As Single, skI As Integer, skE As Single
skOX(0) = -200 : skOY(0) = -60 : skOX(1) = 90 : skOY(1) = 40 : skOX(2) = 0 : skOY(2) = -110 : skOX(3) = 155 : skOY(3) = 118
SK_View 0, 0, 0, 10, 0, 0, 0, GAME_FOV, skVp
skE = 0
For skI = 0 To 3
    CAM_SkyAt skVp, 1, -CAM_SkyTan!(skOY(skI)), CAM_SkyTan!(skOX(skI)), skSX, skSY, skOk
    SK_Assert skOk, "offset" + Str$(skI) + " in front"
    If Abs(skSX - (scrW / 2 + skOX(skI))) > skE Then skE = Abs(skSX - (scrW / 2 + skOX(skI)))
    If Abs(skSY - (scrH / 2 + skOY(skI))) > skE Then skE = Abs(skSY - (scrH / 2 + skOY(skI)))
Next skI
SK_Assert skE < 0.01, "CAM_SkyTan!: a screen offset at the rest view comes back within 0.01 px (" + Str$(skE) + ")"
If skE < 0.01 Then Print "PASS  CAM_SkyTan!: screen offsets at the rest view come back within 0.01 px"

' the belt's rule (BELT_Draw turns each pebble's angle by -bltRoll about the rail's vanishing point):
' a direction's angle about that point under a rolled view is its unrolled angle minus the roll
Dim skCX As Single, skCY As Single, skA0 As Single, skA1 As Single, skDA As Single
SK_View 0, 0, 0, 10, 0, 0, 0, GAME_FOV, skVp
CAM_SkyAt skVp, 1, 0, 0, skCX, skCY, skOk
CAM_SkyAt skVp, 1, 0.2, 0.3, skSX, skSY, skOk
skA0 = _Atan2(skSY - skCY, skSX - skCX)
SK_View 0, 0, 0, 10, 0, 0, 0.5, GAME_FOV, skVp
CAM_SkyAt skVp, 1, 0, 0, skCX, skCY, skOk
CAM_SkyAt skVp, 1, 0.2, 0.3, skSX, skSY, skOk
skA1 = _Atan2(skSY - skCY, skSX - skCX)
skDA = skA1 - (skA0 - 0.5)
If skDA > _Pi Then skDA = skDA - 2 * _Pi
If skDA < -_Pi Then skDA = skDA + 2 * _Pi
SK_Assert Abs(skDA) < 0.001, "a rolled view turns the sky about the rail's point by minus the roll, as the belt does (off by" + Str$(skDA) + " rad)"
If Abs(skDA) < 0.001 Then Print "PASS  a rolled view turns the sky by minus the roll about the rail's point, as BELT_Draw turns the pebbles"

CAM_SkyAt skVp, -1, 0.2, 0.1, skSX, skSY, skOk
SK_Assert skOk = 0, "a direction behind the view is refused"
If skOk = 0 Then Print "PASS  a direction behind the view is refused"

Print ""
Print "Results:" + Str$(skPassed) + " passed," + Str$(skFailed) + " failed"
If skFailed > 0 Then System 1
System 0
