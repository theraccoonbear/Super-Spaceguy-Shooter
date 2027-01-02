' ridelogic.bas -- the food delivery ride's route, hazards, bag and score (#624)
'
' A cargo bike seen from above rides up the dock from the cantina to a customer. Places are px along the
' route (rideD, 0 at the start, rideLength at the customer) and px across the screen (RIDE_LEFT to
' RIDE_RIGHT). Hazards come in rows. Each row leaves one clear way (rideRowX, rideRowGap wide) that no
' hazard of it ever enters. A forklift stays in its marked zone, and a baggage train rolls ahead only as
' the bike comes on (RIDE_HazD!), so a row's reach is known when it is made.
' A row is made as the bike comes up to the one before it, because some are aimed: their first hazard is
' where the bike is about to be. Its distance is the road the bike needs, at full speed, from anywhere in
' the last clear way to the new one (RIDE_Room!), times the stretch's ride_room, which is never under 1.
' Numbers come from the ride_* keys in assets/config/gigs.ini. The rows are drawn from RNG_RIDE, seeded
' with the dock at each start, so the same riding always meets the same road and no other stream moves.
' No drawing, sound or input:
'   ok = RIDE_Load%          read ride_* (cfgGigs parsed first); 0 + rideLoadErr
'   RIDE_Open dock           a new ride, at the start of its count-in
'   RIDE_OpenSeed dock, n    the same with another route (tests)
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
Const RIDE_HAZ_MAX    = 300
Const RIDE_ROW_MAX    = 100
Const RIDE_WARN       = 300  ' px ahead a hazard is told of at the top of the road, before it is in view
Const RIDE_SLIDE      = 66   ' px between a slick's centre and what stands beyond it
Const RIDE_LEAD       = 190  ' the next row is made this far before the last one: aimed late, told of in time
Const RIDE_REACT      = 20   ' frames allowed for seeing what has happened
Const RIDE_ARROWS     = 130  ' a picket line's floor arrows start this far before it
Const RIDE_TRAIN_LEAD = 0.06 ' px a train rolls on for each px the bike comes nearer

Dim Shared rideLoadErr As String
Dim Shared rideLength As Single, rideLimit As Long, rideCountIn As Integer, rideFirst As Single
Dim Shared rideSlow As Single, rideCruise As Single, rideFast As Single, rideGain As Single, rideBrake As Single
Dim Shared rideSteer As Single, rideSteerGain As Single
Dim Shared rideFrom(1 To RIDE_STRETCHES) As Single, rideRoom(1 To RIDE_STRETCHES) As Single, rideAim(1 To RIDE_STRETCHES) As Single, ridePicket(1 To RIDE_STRETCHES) As Integer
Dim Shared rideDockRoom As Single, rideDockWay As Single, rideDockAim As Single
Dim Shared rideWay(1 To RIDE_STRETCHES) As Single, rideMost(1 To RIDE_STRETCHES) As Integer
Dim Shared rideShiftLo As Single, rideShiftHi As Single, rideForkRate As Single
Dim Shared rideItems As Integer, rideCrash As Integer, rideSafeFor As Integer, rideSkidFor As Integer, rideSkidV As Single, rideSkidHold As Single, rideSpillV As Single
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
Dim Shared rideRowEnd(1 To RIDE_ROW_MAX) As Single, rideRowAim(1 To RIDE_ROW_MAX) As Integer   ' where the bike is past it; whether it was aimed
Dim Shared rideRouteEnd As Single, rideKindWas As Integer, rideKinds As Integer   ' no row from here on; the last row's kind; rows since a picket line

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
    rideSkidFor = RIDE_Num!("ride_skid", 1) : rideSkidV = RIDE_Num!("ride_skid", 2) : rideSkidHold = RIDE_Num!("ride_skid", 3)
    rideDockRoom = RIDE_Num!("ride_dock", 1) : rideDockWay = RIDE_Num!("ride_dock", 2) : rideDockAim = RIDE_Num!("ride_dock", 3)
    rideSpillV = RIDE_Num!("ride_spill_speed", 1)
    rideCool = RIDE_Num!("ride_cool", 1) : rideHot = RIDE_Num!("ride_cool", 2) : rideColdStep = RIDE_Num!("ride_cool", 3)
    rideItemBad = RIDE_Num!("ride_item_cost", 1)
    For rllI = 1 To RIDE_STRETCHES
        If rllI > 1 Then rideFrom(rllI) = RIDE_Num!("ride_from", rllI - 1)
        rideRoom(rllI) = RIDE_Num!("ride_room", rllI)
        rideWay(rllI) = RIDE_Num!("ride_ways", rllI)
        rideMost(rllI) = RIDE_Num!("ride_most", rllI)
        rideAim(rllI) = RIDE_Num!("ride_aim", rllI)
        ridePicket(rllI) = RIDE_Num!("ride_picket", rllI)
        If rideRoom(rllI) < 1 Or rideWay(rllI) < 4 * RIDE_HALF_W Or rideWay(rllI) > 80 Or rideMost(rllI) < 1 Or ridePicket(rllI) = 1 Then rideLoadErr = "config/gigs.ini ride_room, ride_ways, ride_most, ride_picket: three each, room 1 or more, ways 20 to 80, 1 hazard or more, a picket line every 2 rows or more or 0 for none" : Exit Function
    Next rllI
    For rllI = 2 To 5
        rideStar(rllI) = RIDE_Num!("ride_stars", 6 - rllI)
        If rllI > 2 Then If rideStar(rllI) > rideStar(rllI - 1) Then rideLoadErr = "config/gigs.ini ride_stars: most mistakes for 5, 4, 3 and 2 stars, none less than the one before" : Exit Function
    Next rllI
    rideHurry(1) = RIDE_Num!("ride_hurry", 1) : rideHurry(2) = RIDE_Num!("ride_hurry", 2)
    If rideSlow <= 0 Or rideCruise < rideSlow Or rideFast < rideCruise Or rideGain <= 0 Or rideBrake <= 0 Then rideLoadErr = "config/gigs.ini ride_speeds, ride_gain: speeds above 0 in rising order, gains above 0" : Exit Function
    If rideLength < 600 Or rideLimit < 600 Or rideFirst < RIDE_SIGHT Or rideCountIn < 4 Then rideLoadErr = "config/gigs.ini needs ride_length and ride_limit 600 or more, ride_first at least the road in view, ride_countin 4 or more" : Exit Function
    If rideSteer <= 0 Or rideSteerGain <= 0 Or rideShiftLo < 0 Or rideShiftHi < rideShiftLo Or rideShiftHi > 85 Then rideLoadErr = "config/gigs.ini ride_steer above 0, ride_shift least,most, 85 at most" : Exit Function
    If rideItems < 1 Or rideItems > 8 Or rideItemBad < 0 Or rideColdStep <= 0 Or rideCrash < 1 Or rideSafeFor < 1 Or rideSkidFor < 1 Then rideLoadErr = "config/gigs.ini needs ride_items 1 to 8, ride_crash and ride_skid above 0, the third ride_cool above 0" : Exit Function
    rllJob = GIG_Find%("ride")
    If rllJob = 0 Then rideLoadErr = "config/gigs.ini has no ride job" : Exit Function
    rideLateBad = 0
    If gigPerBad(rllJob) > 0 Then rideLateBad = -Int(-(gigFull(rllJob) - gigLeast(rllJob)) / gigPerBad(rllJob))
    RIDE_Load% = -1
End Function

Function RIDE_Stretch% (rlsD As Single)
    Dim rlsS As Integer
    RIDE_Stretch% = 1
    For rlsS = 2 To RIDE_STRETCHES
        If rlsD >= rideFrom(rlsS) Then RIDE_Stretch% = rlsS
    Next rlsS
End Function

' One hazard of row rlpRow beside its clear way: rlpSide -1 left of it, 1 right, its centre as near rlpWant
' as fits. 0 when there is no room.
Function RIDE_Put% (rlpKind As Integer, rlpHW As Single, rlpHH As Single, rlpSide As Integer, rlpWant As Single, rlpRow As Integer)
    Dim rlpLo As Single, rlpHi As Single, rlpX As Single, rlpI As Integer, rlpGap As Single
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
        If rideHazRow(rlpI) = rlpRow Then
            If Abs(rideHazX0(rlpI) - rlpX) < rideHazHW(rlpI) + rideHazSwing(rlpI) + rlpHW + 4 Then Exit Function
            ' a slick slides the bike toward the clear way unless it steers off: nothing stands between them, and what is beyond leaves time to steer back
            If (rideHazKind(rlpI) = RIDE_SLICK) <> (rlpKind = RIDE_SLICK) And Sgn(rideHazX0(rlpI) - rideRowX(rlpRow)) = Sgn(rlpX - rideRowX(rlpRow)) Then
                rlpGap = Abs(rlpX - rideRowX(rlpRow)) - Abs(rideHazX0(rlpI) - rideRowX(rlpRow))   ' how much farther out the new one is
                If rlpKind = RIDE_SLICK Then rlpGap = -rlpGap
                If rlpGap < RIDE_SLIDE Then Exit Function
            End If
        End If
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

' The road the bike covers at full speed while it moves rlyPx sideways.
Function RIDE_Room! (rlyPx As Single)
    RIDE_Room! = (rlyPx / rideSteer + rideSteer / rideSteerGain) * rideFast
End Function

' The road from a slick to the next row for a bike that hit it at full speed: it slides, whichever way is
' worse, and after RIDE_REACT frames brakes, steers against the slide and then to that row's clear way.
Function RIDE_SlideRoom! (rlxFrom As Single, rlxTo As Single, rlxGap As Single)
    Dim rlxT As Single, rlxPx As Single, rlxHeld As Single, rlxSlow As Single, rlxX As Single, rlxI As Integer, rlxMost As Single
    rlxHeld = rideSkidV * (RIDE_REACT + (rideSkidFor - RIDE_REACT) * rideSkidHold)
    For rlxI = -1 To 1 Step 2
        rlxX = rlxFrom + rlxI * rlxHeld
        If (rlxTo - rlxX) * rlxI > 0 Then
            rlxX = rlxFrom + rlxI * rideSkidV * rideSkidFor   ' it slides the right way: let it
            If (rlxTo - rlxX) * rlxI < 0 Then rlxX = rlxTo
        End If
        If rlxX < RIDE_LEFT + RIDE_HALF_W Then rlxX = RIDE_LEFT + RIDE_HALF_W
        If rlxX > RIDE_RIGHT - RIDE_HALF_W Then rlxX = RIDE_RIGHT - RIDE_HALF_W
        rlxPx = Abs(rlxTo - rlxX) - rlxGap / 2 + RIDE_HALF_W + 8
        If rlxPx < 0 Then rlxPx = 0
        rlxT = rideSkidFor + rlxPx / rideSteer + rideSteer / rideSteerGain
        If rlxT > rlxMost Then rlxMost = rlxT
    Next rlxI
    rlxT = rlxMost - RIDE_REACT
    rlxSlow = (rideFast - rideSlow) / rideBrake
    If rlxSlow > rlxT Then
        RIDE_SlideRoom! = RIDE_REACT * rideFast + rlxT * rideFast - rlxT * rlxT * rideBrake / 2
    Else
        RIDE_SlideRoom! = RIDE_REACT * rideFast + rlxSlow * (rideFast + rideSlow) / 2 + (rlxT - rlxSlow) * rideSlow
    End If
End Function

' How narrow the clear way is, how much room there is for it, and how many rows are aimed: later docks are harder.
Function RIDE_WayNow! (rlwS As Integer)
    Dim rlwG As Single
    rlwG = rideWay(rlwS) - (rideDock - 1) * rideDockWay
    If rlwG < 4 * RIDE_HALF_W Then rlwG = 4 * RIDE_HALF_W
    RIDE_WayNow! = rlwG
End Function

Function RIDE_RoomNow! (rlnS As Integer)
    Dim rlnR As Single
    rlnR = rideRoom(rlnS) - (rideDock - 1) * rideDockRoom
    If rlnR < 1 Then rlnR = 1
    RIDE_RoomNow! = rlnR
End Function

Function RIDE_KindNext% (rlkS As Integer)
    Dim rlkK As Integer
    rideKinds = rideKinds + 1
    If ridePicket(rlkS) > 0 And rideKinds >= ridePicket(rlkS) Then
        rlkK = RIDE_PICKET : rideKinds = 0
    ElseIf ridePicket(rlkS) > 0 And rideKinds = ridePicket(rlkS) - 1 Then
        rlkK = RIDE_SLICK   ' its slide ends at the line
    Else
        rlkK = 1 + Int(RNG!(RNG_RIDE) * 3)
        If rlkK = rideKindWas Then rlkK = rlkK Mod 3 + 1
    End If
    rideKindWas = rlkK
    RIDE_KindNext% = rlkK
End Function

' One more hazard in the middle of the widest open road beside row rlqRow's clear way.
Sub RIDE_Fill (rlqRow As Integer)
    Dim rlqX As Single, rlqH As Integer, rlqRun As Single, rlqBest As Single, rlqAt As Single, rlqTaken As Integer, rlqKind As Integer
    For rlqX = RIDE_LEFT To RIDE_RIGHT + 2 Step 2
        rlqTaken = (rlqX > RIDE_RIGHT Or Abs(rlqX - rideRowX(rlqRow)) < rideRowGap(rlqRow) / 2)
        For rlqH = 1 To rideHazN
            If rideHazRow(rlqH) = rlqRow Then If Abs(rlqX - rideHazX0(rlqH)) < rideHazHW(rlqH) + rideHazSwing(rlqH) Then rlqTaken = -1
        Next rlqH
        If rlqTaken = 0 Then
            rlqRun = rlqRun + 2
            If rlqRun > rlqBest Then rlqBest = rlqRun : rlqAt = rlqX - rlqRun / 2 + 1
        Else
            rlqRun = 0
        End If
    Next rlqX
    If RNG!(RNG_RIDE) < 0.4 Then rlqKind = RIDE_SLICK Else rlqKind = RIDE_TRAIN
    If rlqBest < 30 Then Exit Sub
    If rlqKind = RIDE_SLICK Then If RIDE_PutPlain%(RIDE_SLICK, Sgn(rlqAt - rideRowX(rlqRow)), rlqAt, rlqRow) Then Exit Sub
    rlqTaken = RIDE_PutPlain%(RIDE_TRAIN, Sgn(rlqAt - rideRowX(rlqRow)), rlqAt, rlqRow)
End Sub

Sub RIDE_NextRow
    Dim rlrD As Single, rlrX As Single, rlrWas As Single, rlrS As Integer, rlrStep As Single, rlrKind As Integer, rlrGap As Single
    Dim rlrSide As Integer, rlrLo As Single, rlrHi As Single, rlrI As Integer, rlrOk As Integer, rlrFrom As Single, rlrFar As Single, rlrEnd As Single, rlrRow As Integer, rlrFront As Single
    rlrWas = (RIDE_LEFT + RIDE_RIGHT) / 2 : rlrFrom = rideFirst
    If rideRowN > 0 Then rlrWas = rideRowX(rideRowN) : rlrFrom = rideRowEnd(rideRowN)
    rlrS = RIDE_Stretch%(rlrFrom)
    rlrGap = RIDE_WayNow!(rlrS)
    rlrFront = 38 + RIDE_HALF_H   ' how far before a row the bike first touches it: a train is the longest
    rlrKind = RIDE_KindNext%(rlrS)
    If rlrKind = RIDE_PICKET Then rlrFront = 9 + RIDE_HALF_H
    rlrRow = rideRowN + 1
    ' sideways from the last clear way, or from where the bike will be in it
    rlrX = rlrWas
    rlrStep = rideShiftLo + RNG!(RNG_RIDE) * (rideShiftHi - rideShiftLo)
    rlrOk = (RNG!(RNG_RIDE) < rideAim(rlrS) + (rideDock - 1) * rideDockAim)
    rideRowAim(rlrRow) = 0
    If rlrOk And rideRowN > 0 And rlrKind <> RIDE_PICKET Then
        rideRowAim(rlrRow) = -1
        If rlrKind = RIDE_FORK Then rlrKind = RIDE_TRAIN : rideKindWas = RIDE_TRAIN   ' a forklift may be at the other end of its zone
        rlrHi = rideRowGap(rideRowN) / 2 - RIDE_HALF_W
        rlrX = rideX
        If rlrX < rlrWas - rlrHi Then rlrX = rlrWas - rlrHi
        If rlrX > rlrWas + rlrHi Then rlrX = rlrWas + rlrHi
        rlrWas = rlrX
        If rlrStep < rlrGap / 2 Then rlrStep = rlrGap / 2
    End If
    rlrLo = RIDE_LEFT + rlrGap / 2 : rlrHi = RIDE_RIGHT - rlrGap / 2
    If RNG!(RNG_RIDE) < 0.5 Then rlrStep = -rlrStep
    If rlrX + rlrStep < rlrLo Or rlrX + rlrStep > rlrHi Then rlrStep = -rlrStep
    rlrX = rlrX + rlrStep
    If rlrX < rlrLo Then rlrX = rlrLo
    If rlrX > rlrHi Then rlrX = rlrHi
    ' from the far side of the last clear way to the near side of this one
    rlrFar = 0
    If rideRowN > 0 Then
        rlrFar = Abs(rlrX - rideRowX(rideRowN)) + (rideRowGap(rideRowN) - rlrGap) / 2
        rlrFrom = rlrFrom + RIDE_RoomNow!(rlrS) * RIDE_Room!(rlrFar) + rlrFront
    End If
    rlrD = rlrFrom
    For rlrI = 1 To rideHazN
        If rideHazRow(rlrI) = rideRowN And rideHazKind(rlrI) = RIDE_SLICK Then
            rlrFar = rideHazD0(rlrI) + RIDE_SlideRoom!(rideHazX0(rlrI), rlrX, rlrGap) + rlrFront
            If rlrFar > rlrD Then rlrD = rlrFar
        End If
    Next rlrI
    If rlrD >= rideRouteEnd Or rlrRow > RIDE_ROW_MAX - 1 Or rideHazN > RIDE_HAZ_MAX - 8 Then rideRouteEnd = 0 : Exit Sub
    rideRowN = rlrRow
    rideRowD(rlrRow) = rlrD : rideRowX(rlrRow) = rlrX : rideRowGap(rlrRow) = rlrGap
    If rlrWas < rlrX Then rlrSide = -1 Else rlrSide = 1   ' the first hazard stands where the bike comes from
    rlrOk = 0
    Select Case rlrKind
        Case RIDE_PICKET
            rideHazN = rideHazN + 1
            rideHazKind(rideHazN) = RIDE_PICKET : rideHazRow(rideHazN) = rlrRow : rideHazHit(rideHazN) = 0
            rideHazX0(rideHazN) = rlrX : rideHazD0(rideHazN) = rlrD
            rideHazHW(rideHazN) = rlrGap / 2 : rideHazHH(rideHazN) = 9
            rideHazSwing(rideHazN) = 0 : rideHazPhase(rideHazN) = 0
        Case RIDE_FORK
            rlrOk = RIDE_PutFork%(rlrSide, rlrRow)
            If rlrOk = 0 Then rlrOk = RIDE_PutFork%(-rlrSide, rlrRow)
    End Select
    If rlrKind <> RIDE_PICKET Then
        If rlrOk = 0 Then rlrOk = RIDE_PutPlain%(rlrKind, rlrSide, rlrWas, rlrRow)
        ' a train beside a slick, with road enough between them to steer against the slide
        If rlrOk And rlrKind = RIDE_SLICK And rideMost(rlrS) > 1 Then rlrOk = RIDE_PutPlain%(RIDE_TRAIN, rlrSide, rideHazX0(rideHazN) + rlrSide * RIDE_SLIDE, rlrRow)
        For rlrI = 2 To rideMost(rlrS)
            RIDE_Fill rlrRow
        Next rlrI
    End If
    rlrEnd = 0
    For rlrI = 1 To rideHazN
        If rideHazRow(rlrI) = rlrRow Then
            rlrFar = rideHazD0(rlrI) + rideHazHH(rlrI) + RIDE_HALF_H
            If rideHazKind(rlrI) = RIDE_TRAIN Then rlrFar = rlrFar + (RIDE_SIGHT + rideHazHH(rlrI) + RIDE_HALF_H) * RIDE_TRAIN_LEAD / (1 - RIDE_TRAIN_LEAD)
            If rlrFar > rlrEnd Then rlrEnd = rlrFar
        End If
    Next rlrI
    rideRowEnd(rlrRow) = rlrEnd
End Sub

' Rows as they are needed: each is made in time to be told of RIDE_WARN px ahead.
Sub RIDE_Ahead
    Do While rideRouteEnd > 0 And rideRowN = 0
        RIDE_NextRow
    Loop
    If rideRouteEnd > 0 Then If rideD >= rideRowD(rideRowN) - RIDE_LEAD Then RIDE_NextRow
End Sub

Function RIDE_PutPlain% (rliKind As Integer, rliSide As Integer, rliWant As Single, rliRow As Integer)
    If rliKind = RIDE_TRAIN Then
        RIDE_PutPlain% = RIDE_Put%(RIDE_TRAIN, 10, 38, rliSide, rliWant, rliRow)
    Else
        RIDE_PutPlain% = RIDE_Put%(RIDE_SLICK, 20, 7, rliSide, rliWant, rliRow)
    End If
End Function

Sub RIDE_Open (rloDock As Integer)
    RIDE_OpenSeed rloDock, (rloDock)
End Sub

Sub RIDE_OpenSeed (rlodDock As Integer, rlodSeed As Long)
    rideDock = rlodDock
    RNG_SeedStream RNG_RIDE, (rlodSeed)
    rideHazN = 0 : rideRowN = 0 : rideKindWas = 0 : rideKinds = 0
    rideRouteEnd = rideLength - 180
    rideT = -rideCountIn : rideOver = 0 : rideLate = 0
    rideD = 0 : rideX = (RIDE_LEFT + RIDE_RIGHT) / 2 : rideV = 0 : rideVX = 0
    rideDown = 0 : rideSafe = 0 : rideSkid = 0 : rideSkidDir = 0
    rideLost = 0 : rideCrashes = 0 : rideSkids = 0
    rideSpillT = -1000 : rideSpillN = 0 : rideBumpT = -1000
    RIDE_Ahead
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
            rlvTo = 0
            If rlvAct And RIDE_GO_LEFT Then rlvTo = rlvTo - 1
            If rlvAct And RIDE_GO_RIGHT Then rlvTo = rlvTo + 1
            If rlvTo = -rideSkidDir Then rideVX = rideVX * rideSkidHold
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
        RIDE_Ahead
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

' A slick always spills one item and carries the bike on sideways, the way it was steering, else toward its
' row's clear way; steering against it holds it back. Anything else throws the rider, and faster than
' ride_spill_speed more of the food goes.
Function RIDE_Bump% (rlbH As Integer)
    rideHazHit(rlbH) = -1
    If rideHazKind(rlbH) = RIDE_SLICK Then
        rideSkids = rideSkids + 1
        rideSkid = rideSkidFor
        If Abs(rideVX) > 0.2 Then
            rideSkidDir = Sgn(rideVX)
        ElseIf rideX < rideRowX(rideHazRow(rlbH)) Then
            rideSkidDir = 1
        Else
            rideSkidDir = -1
        End If
        RIDE_Spill 1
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
