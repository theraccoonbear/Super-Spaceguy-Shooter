' bossmove.bas -- the boss's NEW movement and its charge, as pure steps (#432)
'
' Station orbit: the boss holds a station on an ellipse (radii ry up/down, rz sideways) round an
' anchor that trails the ship, circles it, and after each volley hops to a new spot on the
' ellipse. It eases toward the station and never moves more than maxStep a frame, so nothing
' snaps: a hop sweeps the station round the ellipse at hopSpd (it never cuts across the ship's
' line); the station never sits further than maxOff from the ship, so the boss stays on screen.
' Lining up with the ship is a telegraphed window (alignT frames): the station becomes the ship's
' own line. The charge is a ram along a line fixed at launch. No game state here: boss.bas keeps
' the state and passes it in, and tests/boss_ai_test.bas drives these directly.
'
'   BMV_OrbitStep ancY, ancZ, ang, dir, hopLeft, bY, bZ, alignT, plY, plZ, ry, rz, spd, hopSpd, ease, maxStep, follow, maxOff, alignEase
'                                       one frame of the orbit (or of the line-up while alignT > 0)
'   BMV_Station ancY, ancZ, ang, ry, rz, plY, plZ, maxOff, outY, outZ   the station for an angle
'   BMV_Ease y, z, tgtY, tgtZ, rate, maxStep                            an eased, capped move
'   s = BMV_HopSweep!(minDeg, maxDeg, r)                                a volley's hop, radians to sweep
'   t = BMV_ChargeT!(x0, reach, relX)                                   0..1 along the charge line
'   BMV_ChargeAt y0, z0, tY, tZ, t, outY, outZ                          the point at t on the line
'   n = BMV_DodgeFrames&(x0, reach, speed)                              frames from launch to the end
'   hit = BMV_Overlap%(relX, bY, bZ, bhx, bhy, bhz, plY, plZ, phx, phy, phz)  boss box vs ship box
' Local variable prefix: bmv*

Sub BMV_Station (bmvsAY As Single, bmvsAZ As Single, bmvsAng As Single, bmvsRY As Single, bmvsRZ As Single, bmvsPY As Single, bmvsPZ As Single, bmvsMax As Single, bmvsOY As Single, bmvsOZ As Single)
    Dim bmvsDY As Single, bmvsDZ As Single, bmvsD As Single
    bmvsOY = bmvsAY + bmvsRY * Sin(bmvsAng)
    bmvsOZ = bmvsAZ + bmvsRZ * Cos(bmvsAng)
    bmvsDY = bmvsOY - bmvsPY : bmvsDZ = bmvsOZ - bmvsPZ
    bmvsD = Sqr(bmvsDY * bmvsDY + bmvsDZ * bmvsDZ)
    If bmvsD > bmvsMax And bmvsD > 0 Then
        bmvsOY = bmvsPY + bmvsDY * bmvsMax / bmvsD
        bmvsOZ = bmvsPZ + bmvsDZ * bmvsMax / bmvsD
    End If
End Sub

Sub BMV_Ease (bmveY As Single, bmveZ As Single, bmveTY As Single, bmveTZ As Single, bmveRate As Single, bmveMax As Single)
    Dim bmveDY As Single, bmveDZ As Single, bmveD As Single
    bmveDY = (bmveTY - bmveY) * bmveRate
    bmveDZ = (bmveTZ - bmveZ) * bmveRate
    bmveD = Sqr(bmveDY * bmveDY + bmveDZ * bmveDZ)
    If bmveD > bmveMax And bmveD > 0 Then
        bmveDY = bmveDY * bmveMax / bmveD
        bmveDZ = bmveDZ * bmveMax / bmveD
    End If
    bmveY = bmveY + bmveDY
    bmveZ = bmveZ + bmveDZ
End Sub

Sub BMV_OrbitStep (bmvoAY As Single, bmvoAZ As Single, bmvoAng As Single, bmvoDir As Single, bmvoHop As Single, bmvoBY As Single, bmvoBZ As Single, bmvoAlign As Long, bmvoPY As Single, bmvoPZ As Single, bmvoRY As Single, bmvoRZ As Single, bmvoSpd As Single, bmvoHopSpd As Single, bmvoEase As Single, bmvoMax As Single, bmvoFollow As Single, bmvoMaxOff As Single, bmvoAlignEase As Single)
    Dim bmvoTY As Single, bmvoTZ As Single, bmvoS As Single
    bmvoAY = bmvoAY + (bmvoPY - bmvoAY) * bmvoFollow
    bmvoAZ = bmvoAZ + (bmvoPZ - bmvoAZ) * bmvoFollow
    If bmvoAlign > 0 Then
        bmvoAlign = bmvoAlign - 1
        BMV_Ease bmvoBY, bmvoBZ, bmvoPY, bmvoPZ, bmvoAlignEase, bmvoMax
    Else
        bmvoS = bmvoHop : If bmvoS > bmvoHopSpd Then bmvoS = bmvoHopSpd
        bmvoHop = bmvoHop - bmvoS
        bmvoAng = bmvoAng + (bmvoSpd + bmvoS) * bmvoDir
        If bmvoAng > 6.2831853 Then bmvoAng = bmvoAng - 6.2831853
        If bmvoAng < 0 Then bmvoAng = bmvoAng + 6.2831853
        BMV_Station bmvoAY, bmvoAZ, bmvoAng, bmvoRY, bmvoRZ, bmvoPY, bmvoPZ, bmvoMaxOff, bmvoTY, bmvoTZ
        BMV_Ease bmvoBY, bmvoBZ, bmvoTY, bmvoTZ, bmvoEase, bmvoMax
    End If
End Sub

' A volley's hop: minDeg..maxDeg (r in [0,1)) as radians for the station to sweep round the ellipse.
Function BMV_HopSweep! (bmvhMin As Single, bmvhMax As Single, bmvhR As Single)
    BMV_HopSweep! = (bmvhMin + bmvhR * (bmvhMax - bmvhMin)) * 3.14159265 / 180
End Function

Function BMV_ChargeT! (bmvtX0 As Single, bmvtReach As Single, bmvtX As Single)
    Dim bmvtT As Single
    If bmvtX0 <= bmvtReach Then BMV_ChargeT! = 1 : Exit Function
    bmvtT = (bmvtX0 - bmvtX) / (bmvtX0 - bmvtReach)
    If bmvtT < 0 Then bmvtT = 0
    If bmvtT > 1 Then bmvtT = 1
    BMV_ChargeT! = bmvtT
End Function

Sub BMV_ChargeAt (bmvaY0 As Single, bmvaZ0 As Single, bmvaTY As Single, bmvaTZ As Single, bmvaT As Single, bmvaOY As Single, bmvaOZ As Single)
    bmvaOY = bmvaY0 + (bmvaTY - bmvaY0) * bmvaT
    bmvaOZ = bmvaZ0 + (bmvaTZ - bmvaZ0) * bmvaT
End Sub

Function BMV_DodgeFrames& (bmvdX0 As Single, bmvdReach As Single, bmvdSpeed As Single)
    If bmvdSpeed <= 0 Or bmvdX0 <= bmvdReach Then BMV_DodgeFrames& = 0 : Exit Function
    BMV_DodgeFrames& = -Int(-(bmvdX0 - bmvdReach) / bmvdSpeed)
End Function

' The boss box (centre relX ahead of the ship, at bY, bZ) against the ship's box at plY, plZ.
Function BMV_Overlap% (bmvlX As Single, bmvlBY As Single, bmvlBZ As Single, bmvlBHX As Single, bmvlBHY As Single, bmvlBHZ As Single, bmvlPY As Single, bmvlPZ As Single, bmvlPHX As Single, bmvlPHY As Single, bmvlPHZ As Single)
    BMV_Overlap% = (Abs(bmvlX) < bmvlBHX + bmvlPHX) And (Abs(bmvlBY - bmvlPY) < bmvlBHY + bmvlPHY) And (Abs(bmvlBZ - bmvlPZ) < bmvlBHZ + bmvlPHZ)
End Function
