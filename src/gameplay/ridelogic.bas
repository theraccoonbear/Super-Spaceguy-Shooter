' ridelogic.bas -- the food delivery ride's route, hazards, bag and score (#624)
'
' A cargo bike seen from above rides up the dock from the cantina to a customer. Places are px along the
' route (rideD, 0 at the start, rideLength at the customer) and px across the screen (RIDE_LEFT to
' RIDE_RIGHT). Hazards come in rows. Each row leaves one clear way (rideRowX, rideRowGap wide) that no
' hazard of it ever enters, near enough to the last row's to be reached. A forklift stays in its marked
' zone, and a baggage train rolls ahead only as the bike comes on (RIDE_HazD!), so a row's reach is known
' when the route is made.
' Numbers come from the ride_* keys in assets/config/gigs.ini. The route is drawn from RNG_RIDE, seeded
' with the dock at each start, so a dock always has the same one and no other stream moves. No drawing,
' sound or input:
'   ok = RIDE_Load%          read ride_* (cfgGigs parsed first); 0 + rideLoadErr
'   RIDE_Open dock           a new ride, at the start of its count-in
'   ev = RIDE_Step%(act)     one frame with the RIDE_GO_* bits held; returns RIDE_EV_*
'   x = RIDE_HazX!(h)        hazard h's centre across, now (a picket line's is its gap's)
'   d = RIDE_HazD!(h)        its centre along the route, now
'   hit = RIDE_Touch%(h, x, d)  a bike at x, d is on hazard h, where that is now
'   w = RIDE_Warm!           the food's warmth, 100 to 0
'   n = RIDE_Bad%            mistakes for the pay (giglogic.bas): lost items, coldness, or being late
'   n = RIDE_Cold%           the part of them that is coldness
'   s = RIDE_Stars%          the customer's rating, 1 to 5
'   p = RIDE_Pace%           which speed of the song the clock asks for, from 1
' Local variable prefix: rl*

Const RIDE_LEFT  = 44     ' the road's edges
Const RIDE_RIGHT = 276
Const RIDE_SIGHT = 172    ' px of road in view ahead of the bike's centre
Const RIDE_HALF_W = 5     ' the bike, half its width and length
Const RIDE_HALF_H = 10

Const RIDE_GO_LEFT  = 1
Const RIDE_GO_RIGHT = 2
Const RIDE_GO_FAST  = 4
Const RIDE_GO_BRAKE = 8

Const RIDE_FORK   = 1
Const RIDE_TRAIN  = 2     ' a tug and two carts
Const RIDE_SLICK  = 3
Const RIDE_PICKET = 4     ' the whole road but for its gap

Const RIDE_EV_NONE   = 0
Const RIDE_EV_COUNT  = 1  ' the count-in reached 3, 2 or 1
Const RIDE_EV_GO     = 2
Const RIDE_EV_CRASH  = 3
Const RIDE_EV_SKID   = 4
Const RIDE_EV_TICK   = 5  ' a second of the last ten
Const RIDE_EV_FASTER = 6  ' the song speeds up
Const RIDE_EV_DONE   = 7
Const RIDE_EV_LATE   = 8  ' the clock ran out: delivered all the same

Const RIDE_STRETCHES  = 3
Const RIDE_HAZ_MAX    = 200
Const RIDE_ROW_MAX    = 80
Const RIDE_ARROWS     = 130  ' a picket line's floor arrows start this far before it
Const RIDE_TRAIN_LEAD = 0.25 ' px a train rolls on for each px the bike comes nearer

Dim Shared rideLoadErr As String
Dim Shared rideLength As Single, rideLimit As Long, rideCountIn As Integer, rideFirst As Single
Dim Shared rideSlow As Single, rideCruise As Single, rideFast As Single, rideGain As Single, rideBrake As Single
Dim Shared rideSteer As Single, rideSteerGain As Single
Dim Shared rideSpacing(1 To RIDE_STRETCHES) As Single, rideWay(1 To RIDE_STRETCHES) As Single, rideMost(1 To RIDE_STRETCHES) As Integer
Dim Shared rideShiftLo As Single, rideShiftHi As Single, rideForkRate As Single
Dim Shared rideItems As Integer, rideCrash As Integer, rideSafeFor As Integer, rideSkidFor As Integer, rideSkidV As Single, rideSpillV As Single
Dim Shared rideCool As Single, rideHot As Single, rideColdStep As Single, rideItemBad As Integer, rideLateBad As Integer
Dim Shared rideStar(2 To 5) As Integer, rideHurry(1 To 2) As Long

Dim Shared rideT As Long, rideOver As Integer, rideLate As Integer, rideDock As Integer
Dim Shared rideD As Single, rideX As Single, rideV As Single, rideVX As Single
Dim Shared rideDown As Integer, rideSafe As Integer, rideSkid As Integer, rideSkidDir As Integer
Dim Shared rideLost As Integer, rideCrashes As Integer, rideSkids As Integer
Dim Shared rideSpillT As Long, rideSpillN As Integer, rideBumpT As Long   ' the last spill's frame and items, the last crash's frame
Dim Shared rideHazN As Integer, rideHazKind(1 To RIDE_HAZ_MAX) As Integer
Dim Shared rideHazX0(1 To RIDE_HAZ_MAX) As Single, rideHazD0(1 To RIDE_HAZ_MAX) As Single
Dim Shared rideHazHW(1 To RIDE_HAZ_MAX) As Single, rideHazHH(1 To RIDE_HAZ_MAX) As Single
Dim Shared rideHazSwing(1 To RIDE_HAZ_MAX) As Single, rideHazPhase(1 To RIDE_HAZ_MAX) As Single
Dim Shared rideHazRow(1 To RIDE_HAZ_MAX) As Integer, rideHazHit(1 To RIDE_HAZ_MAX) As Integer
Dim Shared rideRowN As Integer, rideRowD(1 To RIDE_ROW_MAX) As Single, rideRowX(1 To RIDE_ROW_MAX) As Single, rideRowGap(1 To RIDE_ROW_MAX) As Single

Function RIDE_Num! (rlnKey As String, rlnI As Integer)
    RIDE_Num! = Val(GIG_Part$(CFG_Get$(cfgGigs, rlnKey), ",", rlnI))
End Function

Function RIDE_Load%
    Dim rllI As Integer, rllJob As Integer
    RIDE_Load% = 0
    rideLoadErr = ""
    rideLength = RIDE_Num!("ride_length", 1)
    rideLimit = RIDE_Num!("ride_limit", 1)
    rideCountIn = RIDE_Num!("ride_countin", 1)
    rideFirst = RIDE_Num!("ride_first", 1)
    rideSlow = RIDE_Num!("ride_speeds", 1) : rideCruise = RIDE_Num!("ride_speeds", 2) : rideFast = RIDE_Num!("ride_speeds", 3)
    rideGain = RIDE_Num!("ride_gain", 1) : rideBrake = RIDE_Num!("ride_gain", 2)
    rideSteer = RIDE_Num!("ride_steer", 1) : rideSteerGain = RIDE_Num!("ride_steer", 2)
    rideShiftLo = RIDE_Num!("ride_shift", 1) : rideShiftHi = RIDE_Num!("ride_shift", 2)
    rideForkRate = RIDE_Num!("ride_fork_rate", 1)
    rideItems = RIDE_Num!("ride_items", 1)
    rideCrash = RIDE_Num!("ride_crash", 1) : rideSafeFor = RIDE_Num!("ride_crash", 2)
    rideSkidFor = RIDE_Num!("ride_skid", 1) : rideSkidV = RIDE_Num!("ride_skid", 2)
    rideSpillV = RIDE_Num!("ride_spill_speed", 1)
    rideCool = RIDE_Num!("ride_cool", 1) : rideHot = RIDE_Num!("ride_cool", 2) : rideColdStep = RIDE_Num!("ride_cool", 3)
    rideItemBad = RIDE_Num!("ride_item_cost", 1)
    For rllI = 1 To RIDE_STRETCHES
        rideSpacing(rllI) = RIDE_Num!("ride_spacing", rllI)
        rideWay(rllI) = RIDE_Num!("ride_ways", rllI)
        rideMost(rllI) = RIDE_Num!("ride_most", rllI)
        If rideSpacing(rllI) < 120 Or rideWay(rllI) < 6 * RIDE_HALF_W Or rideWay(rllI) > 120 Or rideMost(rllI) < 1 Then rideLoadErr = "config/gigs.ini ride_spacing, ride_ways, ride_most: three each, spacing 120 or more, ways 30 to 120, 1 hazard or more" : Exit Function
    Next rllI
    For rllI = 2 To 5
        rideStar(rllI) = RIDE_Num!("ride_stars", 6 - rllI)
        If rllI > 2 Then If rideStar(rllI) > rideStar(rllI - 1) Then rideLoadErr = "config/gigs.ini ride_stars: most mistakes for 5, 4, 3 and 2 stars, none less than the one before" : Exit Function
    Next rllI
    rideHurry(1) = RIDE_Num!("ride_hurry", 1) : rideHurry(2) = RIDE_Num!("ride_hurry", 2)
    If rideSlow <= 0 Or rideCruise < rideSlow Or rideFast < rideCruise Or rideGain <= 0 Or rideBrake <= 0 Then rideLoadErr = "config/gigs.ini ride_speeds, ride_gain: speeds above 0 in rising order, gains above 0" : Exit Function
    If rideLength < 600 Or rideLimit < 600 Or rideFirst < RIDE_SIGHT Or rideCountIn < 4 Then rideLoadErr = "config/gigs.ini needs ride_length and ride_limit 600 or more, ride_first at least the road in view, ride_countin 4 or more" : Exit Function
    If rideSteer <= 0 Or rideSteerGain <= 0 Or rideShiftLo < 0 Or rideShiftHi < rideShiftLo Then rideLoadErr = "config/gigs.ini ride_steer above 0, ride_shift least,most" : Exit Function
    If rideItems < 1 Or rideItems > 8 Or rideItemBad < 0 Or rideColdStep <= 0 Or rideCrash < 1 Or rideSafeFor < 1 Or rideSkidFor < 1 Then rideLoadErr = "config/gigs.ini needs ride_items 1 to 8, ride_crash and ride_skid above 0, the third ride_cool above 0" : Exit Function
    rllJob = GIG_Find%("ride")
    If rllJob = 0 Then rideLoadErr = "config/gigs.ini has no ride job" : Exit Function
    rideLateBad = 0
    If gigPerBad(rllJob) > 0 Then rideLateBad = -Int(-(gigFull(rllJob) - gigLeast(rllJob)) / gigPerBad(rllJob))
    RIDE_Load% = -1
End Function

Function RIDE_Stretch% (rlsD As Single)
    Dim rlsS As Integer
    rlsS = Int(rlsD * RIDE_STRETCHES / rideLength) + 1
    If rlsS < 1 Then rlsS = 1
    If rlsS > RIDE_STRETCHES Then rlsS = RIDE_STRETCHES
    RIDE_Stretch% = rlsS
End Function

' One hazard of row rlpRow beside its clear way: rlpSide -1 left of it, 1 right, its centre as near rlpWant
' as fits. 0 when there is no room.
Function RIDE_Put% (rlpKind As Integer, rlpHW As Single, rlpHH As Single, rlpSide As Integer, rlpWant As Single, rlpRow As Integer)
    Dim rlpLo As Single, rlpHi As Single, rlpX As Single, rlpI As Integer
    RIDE_Put% = 0
    If rideHazN >= RIDE_HAZ_MAX Then Exit Function
    If rlpSide < 0 Then
        rlpLo = RIDE_LEFT + rlpHW : rlpHi = rideRowX(rlpRow) - rideRowGap(rlpRow) / 2 - rlpHW
    Else
        rlpLo = rideRowX(rlpRow) + rideRowGap(rlpRow) / 2 + rlpHW : rlpHi = RIDE_RIGHT - rlpHW
    End If
    If rlpLo > rlpHi + 0.01 Then Exit Function
    rlpX = rlpWant
    If rlpX < rlpLo Then rlpX = rlpLo
    If rlpX > rlpHi Then rlpX = rlpHi
    For rlpI = 1 To rideHazN
        If rideHazRow(rlpI) = rlpRow Then If Abs(rideHazX0(rlpI) - rlpX) < rideHazHW(rlpI) + rideHazSwing(rlpI) + rlpHW + 4 Then Exit Function
    Next rlpI
    rideHazN = rideHazN + 1
    rideHazKind(rideHazN) = rlpKind : rideHazRow(rideHazN) = rlpRow : rideHazHit(rideHazN) = 0
    rideHazX0(rideHazN) = rlpX : rideHazD0(rideHazN) = rideRowD(rlpRow)
    rideHazHW(rideHazN) = rlpHW : rideHazHH(rideHazN) = rlpHH
    rideHazSwing(rideHazN) = 0 : rideHazPhase(rideHazN) = 0
    RIDE_Put% = -1
End Function

' A forklift and the zone it drives to and fro in: from the clear way toward the wall.
Function RIDE_PutFork% (rlfSide As Integer, rlfRow As Integer)
    Dim rlfRoom As Single, rlfEdge As Single
    RIDE_PutFork% = 0
    rlfEdge = rideRowX(rlfRow) + rlfSide * rideRowGap(rlfRow) / 2
    If rlfSide < 0 Then rlfRoom = rlfEdge - RIDE_LEFT Else rlfRoom = RIDE_RIGHT - rlfEdge
    If rlfRoom > 130 Then rlfRoom = 130
    If rlfRoom < 60 Then Exit Function
    If RIDE_Put%(RIDE_FORK, rlfRoom / 2, 12, rlfSide, rlfEdge + rlfSide * rlfRoom / 2, rlfRow) = 0 Then Exit Function
    rideHazHW(rideHazN) = 13
    rideHazSwing(rideHazN) = rlfRoom / 2 - 13
    rideHazPhase(rideHazN) = RNG!(RNG_RIDE) * 6.2831853
    RIDE_PutFork% = -1
End Function

Sub RIDE_Route
    Dim rlrD As Single, rlrX As Single, rlrWas As Single, rlrS As Integer, rlrStep As Single, rlrKind As Integer, rlrWasKind As Integer
    Dim rlrSide As Integer, rlrLo As Single, rlrHi As Single, rlrI As Integer, rlrOk As Integer, rlrTrain As Integer, rlrPicketS As Integer
    rideHazN = 0 : rideRowN = 0
    rlrD = rideFirst : rlrX = (RIDE_LEFT + RIDE_RIGHT) / 2 : rlrPicketS = 1
    Do While rlrD < rideLength - 220 And rideRowN < RIDE_ROW_MAX And rideHazN < RIDE_HAZ_MAX - 4
        rlrS = RIDE_Stretch%(rlrD)
        rlrTrain = 0
        ' each stretch after the first has one picket line, once a third of it is ridden
        If rlrS > rlrPicketS And rlrD > (rlrS - 0.67) * rideLength / RIDE_STRETCHES Then
            rlrKind = RIDE_PICKET : rlrPicketS = rlrS : rlrD = rlrD + RIDE_ARROWS
        Else
            rlrKind = 1 + Int(RNG!(RNG_RIDE) * 3)
            If rlrKind = rlrWasKind Then rlrKind = rlrKind Mod 3 + 1
        End If
        rlrWasKind = rlrKind
        rideRowN = rideRowN + 1
        rideRowD(rideRowN) = rlrD : rideRowGap(rideRowN) = rideWay(rlrS)
        rlrWas = rlrX
        rlrLo = RIDE_LEFT + rideWay(rlrS) / 2 : rlrHi = RIDE_RIGHT - rideWay(rlrS) / 2
        rlrStep = rideShiftLo + RNG!(RNG_RIDE) * (rideShiftHi - rideShiftLo)
        If RNG!(RNG_RIDE) < 0.5 Then rlrStep = -rlrStep
        If rlrX + rlrStep < rlrLo Or rlrX + rlrStep > rlrHi Then rlrStep = -rlrStep
        rlrX = rlrX + rlrStep
        If rlrX < rlrLo Then rlrX = rlrLo
        If rlrX > rlrHi Then rlrX = rlrHi
        rideRowX(rideRowN) = rlrX
        If rlrWas < rlrX Then rlrSide = -1 Else rlrSide = 1   ' the first hazard stands where the last way was
        rlrOk = 0
        Select Case rlrKind
            Case RIDE_PICKET
                rideHazN = rideHazN + 1
                rideHazKind(rideHazN) = RIDE_PICKET : rideHazRow(rideHazN) = rideRowN : rideHazHit(rideHazN) = 0
                rideHazX0(rideHazN) = rlrX : rideHazD0(rideHazN) = rlrD
                rideHazHW(rideHazN) = rideWay(rlrS) / 2 : rideHazHH(rideHazN) = 9
                rideHazSwing(rideHazN) = 0 : rideHazPhase(rideHazN) = 0
            Case RIDE_FORK
                rlrOk = RIDE_PutFork%(rlrSide, rideRowN)
                If rlrOk = 0 Then rlrOk = RIDE_PutFork%(-rlrSide, rideRowN)
        End Select
        If rlrKind <> RIDE_PICKET Then
            If rlrOk = 0 Then rlrOk = RIDE_PutPlain%(rlrKind, rlrSide, rlrWas, rideRowN)
            For rlrI = 2 To rideMost(rlrS)
                If RNG!(RNG_RIDE) < 0.5 Then rlrSide = -1 Else rlrSide = 1
                rlrOk = RIDE_PutPlain%(RIDE_TRAIN + Int(RNG!(RNG_RIDE) * 2), rlrSide, RIDE_LEFT + RNG!(RNG_RIDE) * (RIDE_RIGHT - RIDE_LEFT), rideRowN)
            Next rlrI
            For rlrI = 1 To rideHazN
                If rideHazRow(rlrI) = rideRowN And rideHazKind(rlrI) = RIDE_TRAIN Then rlrTrain = -1
            Next rlrI
        End If
        rlrD = rlrD + rideSpacing(rlrS)
        If rlrTrain Then rlrD = rlrD + 100   ' how far one has rolled on, with its length, when it is passed
    Loop
End Sub

Function RIDE_PutPlain% (rliKind As Integer, rliSide As Integer, rliWant As Single, rliRow As Integer)
    If rliKind = RIDE_TRAIN Then
        RIDE_PutPlain% = RIDE_Put%(RIDE_TRAIN, 10, 38, rliSide, rliWant, rliRow)
    Else
        RIDE_PutPlain% = RIDE_Put%(RIDE_SLICK, 20, 7, rliSide, rliWant, rliRow)
    End If
End Function

Sub RIDE_Open (rloDock As Integer)
    rideDock = rloDock
    RNG_SeedStream RNG_RIDE, (rloDock)
    RIDE_Route
    rideT = -rideCountIn : rideOver = 0 : rideLate = 0
    rideD = 0 : rideX = (RIDE_LEFT + RIDE_RIGHT) / 2 : rideV = 0 : rideVX = 0
    rideDown = 0 : rideSafe = 0 : rideSkid = 0 : rideSkidDir = 0
    rideLost = 0 : rideCrashes = 0 : rideSkids = 0
    rideSpillT = -1000 : rideSpillN = 0 : rideBumpT = -1000
End Sub

Function RIDE_HazX! (rlhH As Integer)
    RIDE_HazX! = rideHazX0(rlhH) + rideHazSwing(rlhH) * Sin(rideHazPhase(rlhH) + rideT * rideForkRate)
End Function

Function RIDE_HazD! (rldH As Integer)
    Dim rldOn As Single
    RIDE_HazD! = rideHazD0(rldH)
    If rideHazKind(rldH) <> RIDE_TRAIN Then Exit Function
    rldOn = rideD - (rideHazD0(rldH) - RIDE_SIGHT)
    If rldOn > 0 Then RIDE_HazD! = rideHazD0(rldH) + rldOn * RIDE_TRAIN_LEAD
End Function

Function RIDE_Touch% (rltH As Integer, rltX As Single, rltD As Single)
    RIDE_Touch% = 0
    If Abs(rltD - RIDE_HazD!(rltH)) >= rideHazHH(rltH) + RIDE_HALF_H Then Exit Function
    If rideHazKind(rltH) = RIDE_PICKET Then
        RIDE_Touch% = (Abs(rltX - rideHazX0(rltH)) > rideHazHW(rltH) - RIDE_HALF_W)
    Else
        RIDE_Touch% = (Abs(rltX - RIDE_HazX!(rltH)) < rideHazHW(rltH) + RIDE_HALF_W)
    End If
End Function

Function RIDE_Toward! (rlaV As Single, rlaTo As Single, rlaUp As Single, rlaDn As Single)
    Dim rlaR As Single
    rlaR = rlaV
    If rlaR < rlaTo Then
        rlaR = rlaR + rlaUp : If rlaR > rlaTo Then rlaR = rlaTo
    ElseIf rlaR > rlaTo Then
        rlaR = rlaR - rlaDn : If rlaR < rlaTo Then rlaR = rlaTo
    End If
    RIDE_Toward! = rlaR
End Function

Sub RIDE_Spill (rlqN As Integer)
    Dim rlqLeft As Integer
    rlqLeft = rideItems - rideLost
    rideSpillN = rlqN
    If rideSpillN > rlqLeft Then rideSpillN = rlqLeft
    rideLost = rideLost + rideSpillN
    If rideSpillN > 0 Then rideSpillT = rideT
End Sub

Function RIDE_Step% (rlvAct As Integer)
    Dim rlvTo As Single, rlvH As Integer, rlvEv As Integer, rlvPace As Integer
    RIDE_Step% = RIDE_EV_NONE
    If rideOver Then Exit Function
    rideT = rideT + 1
    If rideT <= 0 Then
        If rideT = 0 Then
            RIDE_Step% = RIDE_EV_GO
        ElseIf rideT Mod (rideCountIn \ 4) = 0 And -rideT \ (rideCountIn \ 4) <= 3 Then
            RIDE_Step% = RIDE_EV_COUNT
        End If
        Exit Function
    End If
    If rideSafe > 0 Then rideSafe = rideSafe - 1
    If rideDown > 0 Then
        rideDown = rideDown - 1
    Else
        rlvTo = rideCruise
        If rlvAct And RIDE_GO_FAST Then rlvTo = rideFast
        If rlvAct And RIDE_GO_BRAKE Then rlvTo = rideSlow
        rideV = RIDE_Toward!(rideV, rlvTo, rideGain, rideBrake)
        If rideSkid > 0 Then
            rideSkid = rideSkid - 1
            rideVX = rideSkidDir * rideSkidV
        Else
            rlvTo = 0
            If rlvAct And RIDE_GO_LEFT Then rlvTo = rlvTo - rideSteer
            If rlvAct And RIDE_GO_RIGHT Then rlvTo = rlvTo + rideSteer
            rideVX = RIDE_Toward!(rideVX, rlvTo, rideSteerGain, rideSteerGain)
        End If
        rideX = rideX + rideVX
        If rideX < RIDE_LEFT + RIDE_HALF_W Then rideX = RIDE_LEFT + RIDE_HALF_W : rideVX = 0
        If rideX > RIDE_RIGHT - RIDE_HALF_W Then rideX = RIDE_RIGHT - RIDE_HALF_W : rideVX = 0
        rideD = rideD + rideV
        If rideSafe = 0 Then
            For rlvH = 1 To rideHazN
                If rideHazHit(rlvH) = 0 Then
                    If RIDE_Touch%(rlvH, rideX, rideD) Then rlvEv = RIDE_Bump%(rlvH) : Exit For
                End If
            Next rlvH
        End If
    End If
    If rideD >= rideLength Then
        rideD = rideLength : rideOver = -1
        rlvEv = RIDE_EV_DONE
    ElseIf rideT >= rideLimit Then
        rideOver = -1 : rideLate = -1
        rlvEv = RIDE_EV_LATE
    ElseIf rlvEv = RIDE_EV_NONE Then
        rlvPace = RIDE_PaceAt%(rideT)
        If rlvPace > RIDE_PaceAt%(rideT - 1) Then
            rlvEv = RIDE_EV_FASTER
        ElseIf rideLimit - rideT <= 600 And (rideLimit - rideT) Mod 60 = 0 Then
            rlvEv = RIDE_EV_TICK
        End If
    End If
    RIDE_Step% = rlvEv
End Function

' A slick only takes the steering away for a moment; anything else throws the rider. Faster than
' ride_spill_speed, more of the food goes.
Function RIDE_Bump% (rlbH As Integer)
    rideHazHit(rlbH) = -1
    If rideHazKind(rlbH) = RIDE_SLICK Then
        rideSkids = rideSkids + 1
        rideSkid = rideSkidFor
        If Abs(rideVX) > 0.2 Then
            rideSkidDir = Sgn(rideVX)
        ElseIf rideX < (RIDE_LEFT + RIDE_RIGHT) / 2 Then
            rideSkidDir = 1
        Else
            rideSkidDir = -1
        End If
        If rideV > rideSpillV Then RIDE_Spill 1
        RIDE_Bump% = RIDE_EV_SKID
        Exit Function
    End If
    rideCrashes = rideCrashes + 1
    rideBumpT = rideT
    If rideV > rideSpillV Then RIDE_Spill 2 Else RIDE_Spill 1
    rideV = 0 : rideVX = 0 : rideSkid = 0
    rideDown = rideCrash : rideSafe = rideCrash + rideSafeFor
    RIDE_Bump% = RIDE_EV_CRASH
End Function

Function RIDE_Warm!
    Dim rlwW As Single
    rlwW = 100
    If rideT > 0 Then rlwW = 100 - rideT * rideCool / 60
    If rlwW < 0 Then rlwW = 0
    RIDE_Warm! = rlwW
End Function

Function RIDE_Cold%
    RIDE_Cold% = 0
    If RIDE_Warm! < rideHot Then RIDE_Cold% = Int((rideHot - RIDE_Warm!) / rideColdStep)
End Function

Function RIDE_Bad%
    Dim rlgN As Integer
    rlgN = rideLost * rideItemBad + RIDE_Cold%
    If rideLate And rlgN < rideLateBad Then rlgN = rideLateBad
    RIDE_Bad% = rlgN
End Function

Function RIDE_Stars%
    Dim rlkS As Integer
    RIDE_Stars% = 1
    If rideLate Then Exit Function
    For rlkS = 5 To 2 Step -1
        If RIDE_Bad% <= rideStar(rlkS) Then RIDE_Stars% = rlkS : Exit Function
    Next rlkS
End Function

Function RIDE_PaceAt% (rlcT As Long)
    Dim rlcI As Integer, rlcP As Integer
    rlcP = 1
    For rlcI = 1 To 2
        If rlcT > 0 And rideLimit - rlcT <= rideHurry(rlcI) Then rlcP = rlcI + 1
    Next rlcI
    RIDE_PaceAt% = rlcP
End Function

Function RIDE_Pace%
    RIDE_Pace% = RIDE_PaceAt%(rideT)
End Function
