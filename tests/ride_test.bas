' ride_test.bas -- the food delivery ride (src/gameplay/ridelogic.bas, src/state/cantinalogic.bas, #624)
'
' Rides whole routes with the shipped numbers (assets/config/gigs.ini) and a scripted rider who works
' through RIDE_Step% like a player: he only knows rows in view, starts to act RT_REACT frames after one
' appears, and has only the keys. He completes every dock's route at every difficulty with no hit.
' From either wall there is time to reach each row's clear way, and nothing ever enters it. Then the
' bag, the clock, the pay, the keys through the real input path (ISC_Apply -> held() -> CAN_Frame%),
' CLOCK OUT? and the payslip.
'
' Build: ./tools/buildqb tests/ride_test.bas
' Run:   builds/ride_test    (exit 0 = pass, exit 1 = any failure)
'        builds/ride_test script D    no tests: an input script of a ride at dock D that misses a row
'                                     now and then, for tests/render/scenes/ride.txt (its first frame
'                                     is that of the count-in)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/gigs.ini':'CFGGIGS'
$EMBED:'assets/payslip_deductions.txt':'SLIPCUTS'
$EMBED:'assets/payslip_smallprint.txt':'SLIPNOTES'
$EMBED:'assets/config/venues.ini':'CFGVENUES'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/gametext.txt':'GAMETEXT'
$EMBED:'assets/gamevalues.ini':'GAMEVALUES'

Sub DBG_Print (rtDbg As String) : End Sub

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/inputscript.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/sys/gametext.bas'
'$INCLUDE:'../src/sys/menunav.bas'
'$INCLUDE:'../src/state/pauselogic.bas'
'$INCLUDE:'../src/2d/backdrop.bas'
'$INCLUDE:'../src/gameplay/giglogic.bas'
'$INCLUDE:'../src/gameplay/dishlogic.bas'
'$INCLUDE:'../src/gameplay/ridelogic.bas'
'$INCLUDE:'../src/state/venuelogic.bas'
'$INCLUDE:'../src/state/cantinalogic.bas'

Const RT_REACT = 20      ' a third of a second
Const RT_CRUISE = 0      ' the rider's ways: no speed key, UP all the time, and braking for a far way
Const RT_FAST = 1
Const RT_CAREFUL = 2
Const RT_CARELESS = 3    ' fast, and every ninth row is not looked at

Dim Shared rtPassed As Integer, rtFailed As Integer, rtLast As Integer, rtRow As Integer, rtSaw As Long

Sub RT_Assert (rtaCond As Integer, rtaName As String)
    If rtaCond Then
        Print "PASS  " + rtaName
        rtPassed = rtPassed + 1
    Else
        Print "FAIL  " + rtaName
        rtFailed = rtFailed + 1
    End If
End Sub

' How far past a row's place its last hazard reaches, as the bike passes it.
Function RT_Tail! (rttRow As Integer)
    Dim rttH As Integer, rttMost As Single, rttD As Single
    For rttH = 1 To rideHazN
        If rideHazRow(rttH) = rttRow Then
            rttD = RIDE_HazD!(rttH) + rideHazHH(rttH) + RIDE_HALF_H
            If rttD > rttMost Then rttMost = rttD
        End If
    Next rttH
    RT_Tail! = rttMost
End Function

Function RT_SteerTo% (rtsX As Single)
    Dim rtsOff As Single, rtsStop As Single
    RT_SteerTo% = 0
    rtsStop = rideVX * rideVX / (2 * rideSteerGain) * Sgn(rideVX)
    rtsOff = rtsX - (rideX + rtsStop)
    If rtsOff > 3 Then RT_SteerTo% = RIDE_GO_RIGHT
    If rtsOff < -3 Then RT_SteerTo% = RIDE_GO_LEFT
End Function

' The rider's keys this frame. rtRow is the row he is dealing with, rtSaw the frame he first saw it.
Function RT_Rider% (rtrHow As Integer)
    Dim rtrAct As Integer
    Do While rtRow <= rideRowN
        If rideD <= RT_Tail!(rtRow) Then Exit Do
        rtRow = rtRow + 1 : rtSaw = -1
    Loop
    If rtrHow = RT_FAST Or rtrHow = RT_CARELESS Then rtrAct = RIDE_GO_FAST
    If rtRow <= rideRowN And (rtrHow <> RT_CARELESS Or rtRow Mod 9 <> 5) Then
        If rideRowD(rtRow) - rideD <= RIDE_SIGHT Then
            If rtSaw < 0 Then rtSaw = rideT
            If rideT - rtSaw >= RT_REACT Then
                rtrAct = rtrAct Or RT_SteerTo%(rideRowX(rtRow))
                If rtrHow <> RT_CRUISE And Abs(rideRowX(rtRow) - rideX) > 25 Then rtrAct = (rtrAct And Not RIDE_GO_FAST) Or RIDE_GO_BRAKE
            End If
        End If
    End If
    RT_Rider% = rtrAct
End Function

Sub RT_Ride (rtdDock As Integer, rtdHow As Integer)
    Dim rtdEv As Integer
    RIDE_Open rtdDock
    rtRow = 1 : rtSaw = -1
    Do While rideOver = 0
        rtdEv = RIDE_Step%(RT_Rider%(rtdHow))
    Loop
End Sub

Sub RT_PrintScript (rtqDock As Integer)
    Dim rtqAct As Integer, rtqFrom(0 To 3) As Long, rtqI As Integer, rtqBit As Integer, rtqEv As Integer, rtqF As Long
    RIDE_Open rtqDock
    rtRow = 1 : rtSaw = -1
    Do
        If rideOver Then rtqAct = 0 Else rtqAct = RT_Rider%(RT_CARELESS)
        If rideT < 0 Then rtqAct = 0
        rtqF = rideT + rideCountIn
        For rtqI = 0 To 3
            rtqBit = (rtqAct And (2 ^ rtqI)) <> 0
            If rtqBit And rtqFrom(rtqI) = 0 Then rtqFrom(rtqI) = rtqF
            If rtqBit = 0 And rtqFrom(rtqI) > 0 Then
                Print LTrim$(Str$(rtqFrom(rtqI))); Str$(rtqF - 1); " "; RTrim$(Mid$("LEFT RIGHTUP   DOWN ", rtqI * 5 + 1, 5))
                rtqFrom(rtqI) = 0
            End If
        Next rtqI
        If rideOver Then Exit Do
        rtqEv = RIDE_Step%(rtqAct)
        If rtqEv = RIDE_EV_CRASH Or rtqEv = RIDE_EV_SKID Then Print "# "; LTrim$(Str$(rtqF)); " hits a hazard of kind"; Str$(rideHazKind(RT_LastHit%))
    Loop
    Print "# over at"; Str$(rtqF); ", mistakes"; Str$(RIDE_Bad%)
End Sub

Function RT_LastHit%
    Dim rtlH As Integer
    For rtlH = 1 To rideHazN
        If rideHazHit(rtlH) Then RT_LastHit% = rtlH
    Next rtlH
End Function

Function RT_Route$
    Dim rtoH As Integer, rtoS As String
    For rtoH = 1 To rideHazN
        rtoS = rtoS + Str$(rideHazKind(rtoH)) + Str$(Int(rideHazX0(rtoH) * 10)) + Str$(Int(rideHazD0(rtoH) * 10)) + Str$(Int(rideHazPhase(rtoH) * 100)) + "/"
    Next rtoH
    RT_Route$ = rtoS
End Function

' Count-in over, no hazards but one of a kind, just ahead of the bike.
Sub RT_One (rtnKind As Integer, rtnSpeed As Single)
    RIDE_Open 1
    rideT = 0
    rideHazN = 1 : rideRowN = 1
    rideHazKind(1) = rtnKind : rideHazX0(1) = 160 : rideHazD0(1) = 60 : rideHazHW(1) = 14 : rideHazHH(1) = 10
    rideHazSwing(1) = 0 : rideHazPhase(1) = 0 : rideHazRow(1) = 1 : rideHazHit(1) = 0
    rideRowD(1) = 60 : rideRowX(1) = 160 : rideRowGap(1) = 60
    rideD = 20 : rideV = rtnSpeed
End Sub

' Steps with rtuAct until ev or 600 frames; -1 when it came.
Function RT_Until% (rtuEv As Integer, rtuAct As Integer)
    Dim rtuI As Integer
    RT_Until% = 0
    For rtuI = 1 To 600
        If RIDE_Step%(rtuAct) = rtuEv Then RT_Until% = -1 : Exit Function
    Next rtuI
End Function

Sub RT_Script (rtcLines As String)
    Dim rtcP As Integer, rtcQ As Integer
    ISC_Clear
    iscActive = -1
    For rtcP = 0 To 32767 : held(rtcP) = 0 : Next rtcP
    rtcP = 1
    Do While rtcP <= Len(rtcLines)
        rtcQ = InStr(rtcP, rtcLines, "/")
        If rtcQ = 0 Then rtcQ = Len(rtcLines) + 1
        If ISC_ParseLine%(Mid$(rtcLines, rtcP, rtcQ - rtcP)) = 0 Then RT_Assert 0, "script line: " + iscError
        rtcP = rtcQ + 1
    Loop
End Sub

Sub RT_Play (rtpFrom As Long, rtpTo As Long)
    Dim rtpF As Long, rtpR As Integer
    rtLast = CAN_NONE
    For rtpF = rtpFrom To rtpTo
        KEY_FrameBegin
        ISC_Apply rtpF, held()
        rtpR = CAN_Frame%
        If rtpR <> CAN_NONE Then rtLast = rtpR
        If rtpR = CAN_OUT Or rtpR = CAN_QUIT Or rtpR = CAN_LEAVE Or rtpR = CAN_AGAIN Then Exit Sub
    Next rtpF
End Sub

Function RT_Act% (rtkKeys As String)
    Dim rtkF As Long
    RT_Script "3 9 " + rtkKeys
    For rtkF = 0 To 6
        KEY_FrameBegin
        ISC_Apply rtkF, held()
    Next rtkF
    RT_Act% = CAN_RideAct%
End Function

Dim rtI As Integer, rtJ As Integer, rtL As Integer, rtR As Integer, rtH As Integer, rtG As Integer, rtW As Integer
Dim rtOk As Integer, rtOk2 As Integer, rtOk3 As Integer, rtOk4 As Integer, rtRnd As Single, rtWas As String, rtPrev As String
Dim rtLo As Single, rtHi As Single, rtX As Single, rtN(1 To 4) As Integer, rtMost As Integer, rtLeft As Single, rtEv As Integer
Dim rtF As Long, rtSum As Long, rtTxt As String

Print "=== ride_test ==="
Print ""
GTEXT_LoadVars _Embedded$("GAMEVALUES")
GTEXT_Load _Embedded$("GAMETEXT")
cfgDifficulty = CFG_Parse$(_Embedded$("CFGDIFFICULTY"))
cfgGigs = CFG_Parse$(_Embedded$("CFGGIGS"))
RT_Assert DLV_Load% <> 0, "difficulty levels load"
DLV_Use "normal"
RT_Assert GIG_Load% <> 0, "gigs.ini loads (" + gigLoadErr + ")"
GIG_LoadLists _Embedded$("SLIPCUTS"), _Embedded$("SLIPNOTES")
RT_Assert RIDE_Load% <> 0, "its ride_* keys load (" + rideLoadErr + ")"
RT_Assert VEN_Load%(_Embedded$("CFGVENUES")) <> 0, "venues.ini loads (" + venLoadErr + ")"
If Left$(Command$, 7) = "script " Then RT_PrintScript Val(Mid$(Command$, 8)) : System 0
rtG = GIG_Find%("ride")
RT_Assert rtG = 2 And GIG_Find%("dishes") = 1, "the ride is job 2 and the dishes job 1, the numbers Story saves use"

Print ""
Print "--- the routes ---"
RNG_Seed 5
rtRnd = RNG!(RNG_FX)
RNG_Seed 5
rtOk = -1 : rtOk2 = -1 : rtOk3 = -1 : rtOk4 = -1
For rtI = 1 To PLANET_COUNT - 1
    RIDE_Open rtI : rtWas = RT_Route$
    RIDE_Open rtI
    If RT_Route$ <> rtWas Then rtOk = 0
    If rtI > 1 And rtWas = rtPrev Then rtOk2 = 0
    rtPrev = rtWas
    For rtJ = 1 To 4 : rtN(rtJ) = 0 : Next rtJ
    For rtH = 1 To rideHazN : rtN(rideHazKind(rtH)) = rtN(rideHazKind(rtH)) + 1 : Next rtH
    Print "      dock" + Str$(rtI) + ":" + Str$(rideRowN) + " rows," + Str$(rtN(1)) + " forklifts," + Str$(rtN(2)) + " trains," + Str$(rtN(3)) + " slicks," + Str$(rtN(4)) + " picket lines"
    If rtN(1) < 2 Or rtN(2) < 2 Or rtN(3) < 2 Or rtN(4) <> 2 Then rtOk3 = 0
    ' busier: hazards per px in the last stretch against the first
    rtW = 0 : rtMost = 0
    For rtH = 1 To rideHazN
        If RIDE_Stretch%(rideHazD0(rtH)) = 1 Then rtW = rtW + 1
        If RIDE_Stretch%(rideHazD0(rtH)) = RIDE_STRETCHES Then rtMost = rtMost + 1
    Next rtH
    If rtMost <= rtW Then rtOk4 = 0
Next rtI
RT_Assert rtOk, "a dock has the same route every time"
RT_Assert rtOk2, "docks differ from the one before"
RT_Assert rtOk3, "each has at least two of every hazard, and two picket lines"
RT_Assert rtOk4, "the last stretch has more hazards than the first"
RT_Assert RNG!(RNG_FX) = rtRnd, "no other random stream moved"

Print ""
Print "--- every clear way stays clear ---"
rtOk = -1 : rtOk2 = -1
For rtI = 1 To PLANET_COUNT - 1
    RIDE_Open rtI
    For rtR = 1 To rideRowN
        rtLo = rideRowX(rtR) - rideRowGap(rtR) / 2 + RIDE_HALF_W + 0.1
        rtHi = rideRowX(rtR) + rideRowGap(rtR) / 2 - RIDE_HALF_W - 0.1
        For rtF = 0 To 400
            rideT = rtF
            For rtH = 1 To rideHazN
                If rideHazRow(rtH) = rtR Then
                    If RIDE_Touch%(rtH, rtLo, RIDE_HazD!(rtH)) Or RIDE_Touch%(rtH, rideRowX(rtR), RIDE_HazD!(rtH)) Or RIDE_Touch%(rtH, rtHi, RIDE_HazD!(rtH)) Then rtOk = 0
                    If rideHazKind(rtH) <> RIDE_PICKET Then If RIDE_HazX!(rtH) - rideHazHW(rtH) < RIDE_LEFT - 0.1 Or RIDE_HazX!(rtH) + rideHazHW(rtH) > RIDE_RIGHT + 0.1 Then rtOk2 = 0
                End If
            Next rtH
        Next rtF
    Next rtR
Next rtI
RT_Assert rtOk, "no hazard ever reaches into its row's clear way"
RT_Assert rtOk2, "or leaves the road"

Print ""
Print "--- a hit can always be avoided ---"
' Worst case: at cruising speed against either wall, or steering away from the way at full tilt, when
' the row comes into view; he reacts, brakes and steers.
rtMost = 0 : rtW = 0
For rtI = 1 To PLANET_COUNT - 1
    RIDE_Open rtI
    For rtR = 1 To rideRowN
        For rtJ = 0 To 2
            rideT = 1 : rideOver = 0 : rideLate = 0 : rideDown = 0 : rideSafe = 0 : rideSkid = 0 : rideCrashes = 0 : rideSkids = 0
            For rtH = 1 To rideHazN : rideHazHit(rtH) = (rideHazRow(rtH) <> rtR) : Next rtH
            rideD = rideRowD(rtR) - RIDE_SIGHT : rideV = rideCruise : rideVX = 0
            Select Case rtJ
                Case 0 : rideX = RIDE_LEFT + RIDE_HALF_W
                Case 1 : rideX = RIDE_RIGHT - RIDE_HALF_W
                Case 2 : rideX = 160 : rideVX = -rideSteer * Sgn(rideRowX(rtR) - 160)
            End Select
            For rtF = 1 To 400
                If rideD > RT_Tail!(rtR) Or rideOver Then Exit For
                If rtF > RT_REACT Then rtEv = RIDE_Step%(RIDE_GO_BRAKE Or RT_SteerTo%(rideRowX(rtR))) Else rtEv = RIDE_Step%(0)
            Next rtF
            rtW = rtW + 1
            If rideCrashes + rideSkids > 0 Then rtMost = rtMost + 1 : Print "      dock" + Str$(rtI) + " row" + Str$(rtR) + " start" + Str$(rtJ) + " kind" + Str$(rideHazKind(1)) + " way" + Str$(rideRowX(rtR))
        Next rtJ
    Next rtR
Next rtI
RT_Assert rtMost = 0, LTrim$(Str$(rtW)) + " worst starts, a third of a second to react:" + Str$(rtMost) + " hits"

For rtL = 1 To DLV_Count%
    DLV_Use DLV_LevelAt$(rtL)
    For rtI = 1 To PLANET_COUNT - 1
        rtTxt = ""
        rtOk = -1
        For rtJ = RT_CRUISE To RT_CAREFUL
            If rtJ <> RT_CAREFUL Then
                RT_Ride rtI, rtJ
                rtTxt = rtTxt + "  " + LTrim$(Str$(rideT \ 60)) + " s, warm" + Str$(Int(RIDE_Warm!)) + "," + Str$(RIDE_Stars%) + " stars, pay" + Str$(GIG_Pay&(rtG, RIDE_Bad%, 0))
                If rideCrashes + rideSkids + rideLost > 0 Or rideLate Or rideD < rideLength Then rtOk = 0 : rtTxt = rtTxt + " HIT" + Str$(rideCrashes) + Str$(rideSkids)
            End If
        Next rtJ
        RT_Assert rtOk, DLV_LevelAt$(rtL) + ", dock" + Str$(rtI) + ": ridden with no hit, cruising and fast:" + rtTxt
    Next rtI
Next rtL
DLV_Use "normal"
RT_Ride 1, RT_CRUISE
RT_Assert rideT >= 45 * 60 And rideT <= 60 * 60, "a clean ride at cruising speed takes 45 to 60 seconds"
rtOk = -1
For rtI = 1 To PLANET_COUNT - 1
    RT_Ride rtI, RT_FAST
    If RIDE_Stars% <> 5 Or GIG_Pay&(rtG, RIDE_Bad%, 0) <> 150 Then rtOk = 0
Next rtI
RT_Assert rtOk, "five stars and the full pay can be had at every dock"

Print ""
Print "--- count-in, speeds, edges ---"
RIDE_Open 1
rtI = 0 : rtF = 0
Do
    rtEv = RIDE_Step%(RIDE_GO_FAST Or RIDE_GO_LEFT)
    rtF = rtF + 1
    If rtEv = RIDE_EV_COUNT Then rtI = rtI + 1
Loop While rtEv <> RIDE_EV_GO And rtF < 1000
RT_Assert rtI = 3 And rtF = rideCountIn And rideD = 0 And rideX = 160 And RIDE_Warm! = 100, "3, 2, 1, go: the bike stands still and nothing cools"
rideHazN = 0
For rtI = 1 To 200 : rtEv = RIDE_Step%(0) : Next rtI
RT_Assert Abs(rideV - rideCruise) < 0.001, "no key: cruising speed"
For rtI = 1 To 200 : rtEv = RIDE_Step%(RIDE_GO_FAST Or RIDE_GO_LEFT) : Next rtI
RT_Assert Abs(rideV - rideFast) < 0.001 And rideX = RIDE_LEFT + RIDE_HALF_W, "UP: faster; the wall holds and does no harm"
For rtI = 1 To 200 : rtEv = RIDE_Step%(RIDE_GO_BRAKE Or RIDE_GO_RIGHT) : Next rtI
RT_Assert Abs(rideV - rideSlow) < 0.001 And rideX = RIDE_RIGHT - RIDE_HALF_W And rideCrashes = 0, "DOWN: slower, at the other wall"

Print ""
Print "--- crashes and slicks ---"
RT_One RIDE_FORK, rideFast
rtOk = RT_Until%(RIDE_EV_CRASH, RIDE_GO_FAST)
RT_Assert rtOk And rideLost = 2 And rideCrashes = 1 And rideV = 0, "a crash at speed spills two items and stops the bike"
rtX = rideD
For rtI = 1 To rideCrash : rtEv = RIDE_Step%(RIDE_GO_FAST) : Next rtI
RT_Assert rideD = rtX And rideOver = 0, "it costs a moment, not the ride"
rtOk = RT_Until%(RIDE_EV_CRASH, RIDE_GO_FAST)
RT_Assert rtOk = 0 And rideD > 200 And rideLost = 2, "and the same thing is not hit twice"
RT_One RIDE_FORK, rideCruise
rtOk = RT_Until%(RIDE_EV_CRASH, 0)
RT_Assert rtOk And rideLost = 1, "at cruising speed it spills one"
RT_One RIDE_SLICK, rideFast
rtOk = RT_Until%(RIDE_EV_SKID, RIDE_GO_FAST)
RT_Assert rtOk And rideLost = 1 And rideV > 0 And rideCrashes = 0, "a slick at speed spills one, and the bike rolls on"
rtX = rideX
For rtI = 1 To 10 : rtEv = RIDE_Step%(RIDE_GO_LEFT) : Next rtI
RT_Assert (rideX - rtX) * rideSkidDir > 10, "sliding, whatever is steered"
RT_One RIDE_SLICK, rideCruise
rtOk = RT_Until%(RIDE_EV_SKID, 0)
RT_Assert rtOk And rideLost = 0, "slower, a slick spills nothing"
RT_One RIDE_PICKET, rideCruise
rtOk = RT_Until%(RIDE_EV_CRASH, 0)
RT_Assert rtOk = 0 And rideLost = 0, "through a picket line's gap: nothing"
RT_One RIDE_PICKET, rideCruise
rideX = 220
rtOk = RT_Until%(RIDE_EV_CRASH, 0)
RT_Assert rtOk And rideLost = 1, "into the line: a crash"
RT_One RIDE_FORK, rideFast
rideLost = rideItems - 1
rtOk = RT_Until%(RIDE_EV_CRASH, RIDE_GO_FAST)
RT_Assert rtOk And rideLost = rideItems And rideSpillN = 1, "no more is lost than the bag holds"
rtOk = -1
For rtI = 1 To PLANET_COUNT - 1
    RIDE_Open rtI
    rtF = 0
    Do While rideOver = 0 And rtF < 20000
        rtEv = RIDE_Step%(RIDE_GO_FAST) : rtF = rtF + 1
    Loop
    If rideOver = 0 Or rideLost > rideItems Then rtOk = 0
    Print "      dock" + Str$(rtI) + ", UP held and nothing steered:" + Str$(rideT \ 60) + " s," + Str$(rideCrashes) + " crashes," + Str$(rideLost) + " spilled, late" + Str$(rideLate) + "," + Str$(RIDE_Stars%) + " stars, pay" + Str$(GIG_Pay&(rtG, RIDE_Bad%, 0))
Next rtI
RT_Assert rtOk, "however it is ridden, it ends"

Print ""
Print "--- the clock, the warmth, the pay ---"
RIDE_Open 1 : rideHazN = 0 : rideT = 0
rtF = 0 : rtI = 0
Do While rideOver = 0
    rtEv = RIDE_Step%(RIDE_GO_BRAKE)
    If rtEv = RIDE_EV_FASTER Then rtI = rtI + 1
    If rtEv = RIDE_EV_TICK Then rtF = rtF + 1
Loop
RT_Assert rtEv = RIDE_EV_LATE And rideLate And rideT = rideLimit And rideD < rideLength, "crawling along, the clock runs out: delivered all the same"
RT_Assert GIG_Pay&(rtG, RIDE_Bad%, 0) = 75 And RIDE_Stars% = 1, "late: the least pay, one star"
RT_Assert rtI = 2 And RIDE_Pace% = 3 And rtF >= 8, "the song sped up twice, and the last ten seconds tick"
RIDE_Open 1 : rideT = 60
RT_Assert RIDE_Warm! < 100 And RIDE_Cold% = 0 And RIDE_Bad% = 0, "the food cools from the start; while still hot it costs nothing"
rtOk = -1 : rtSum = 0
For rtF = 0 To rideLimit - 1
    rideT = rtF
    If RIDE_Bad% < rtSum Then rtOk = 0
    rtSum = RIDE_Bad%
Next rtF
RT_Assert rtOk And RIDE_Cold% > 3, "colder never pays more; the coldest in time counts" + Str$(RIDE_Cold%) + " mistakes"
rideT = 60 : rideLost = 1
RT_Assert GIG_Pay&(rtG, RIDE_Bad%, 0) = 135 And RIDE_Stars% = 4, "one item lost: 135, four stars"
rideLost = 6
RT_Assert GIG_Pay&(rtG, RIDE_Bad%, 0) = 75 And RIDE_Stars% = 1, "an empty bag: 75, one star"
RT_Assert GIG_Pay&(rtG, RIDE_Bad%, 220) = 230, "stranded 220 short, an empty bag: 230"
rtOk = -1 : rtOk2 = -1 : rtOk3 = -1
For rtL = 1 To DLV_Count%
    DLV_Use DLV_LevelAt$(rtL)
    For rtI = 0 To rideItems
        For rtJ = 0 To 3
            rideLost = rtI : rideLate = (rtJ = 3)
            If rtJ < 3 Then rideT = 60 + rtJ * 1700 Else rideT = rideLimit
            canGig = rtG : canBad = RIDE_Bad%
            For rtW = 0 To 400 Step 100
                If GIG_Pay&(rtG, canBad, rtW) < DLV_Round&(75, DLV_M!("credits")) Or (rtW = 0 And GIG_Pay&(rtG, canBad, 0) > DLV_Round&(150, DLV_M!("credits"))) Then rtOk = 0
                If rtW > 0 And GIG_Pay&(rtG, canBad, rtW) < rtW + 10 Then rtOk2 = 0
                CAN_SetWhy
                GIG_MakeSlip rtG, canBad, rtW
                rtSum = 0
                For rtH = 1 To gigSlipN - 1 : rtSum = rtSum + gigSlipAmt(rtH) : Next rtH
                If rtSum <> gigSlipAmt(gigSlipN) Or gigSlipAmt(gigSlipN) <> GIG_Pay&(rtG, canBad, rtW) Or gigSlipN <> 7 Then rtOk3 = 0
                If gigSlipAmt(5) > 0 Or gigSlipAmt(6) > 0 Or gigSlipAmt(5) + gigSlipAmt(6) <> GIG_Pay&(rtG, canBad, rtW) - GIG_Pay&(rtG, 0, rtW) Then rtOk3 = 0
            Next rtW
        Next rtJ
    Next rtI
Next rtL
RT_Assert rtOk, "every level: never under the least pay or over the full one"
RT_Assert rtOk2, "stranded: always the gap and a tip"
RT_Assert rtOk3, "the payslip adds up, and its last two deductions are what was spilled and the cold"
DLV_Use "normal"

Print ""
Print "--- keys and buttons ---"
E3D_PadDefaults E3D_LAYOUT_XPAD
RT_Assert RT_Act%("LEFT") = RIDE_GO_LEFT And RT_Act%("RIGHT") = RIDE_GO_RIGHT And RT_Act%("UP") = RIDE_GO_FAST And RT_Act%("DOWN") = RIDE_GO_BRAKE, "arrows"
RT_Assert RT_Act%("A") = RIDE_GO_LEFT And RT_Act%("D") = RIDE_GO_RIGHT And RT_Act%("W") = RIDE_GO_FAST And RT_Act%("S") = RIDE_GO_BRAKE, "W A S D"
RT_Assert RT_Act%("PAD_LEFT") = RIDE_GO_LEFT And RT_Act%("PAD_RIGHT") = RIDE_GO_RIGHT And RT_Act%("PAD_UP") = RIDE_GO_FAST And RT_Act%("PAD_DOWN") = RIDE_GO_BRAKE, "the stick"
RT_Assert RT_Act%("PAD_DPAD_LEFT") = RIDE_GO_LEFT And RT_Act%("PAD_DPAD_RIGHT") = RIDE_GO_RIGHT And RT_Act%("PAD_DPAD_UP") = RIDE_GO_FAST And RT_Act%("PAD_DPAD_DOWN") = RIDE_GO_BRAKE, "the d-pad"
RT_Assert RT_Act%("PAD_A") = RIDE_GO_FAST And RT_Act%("PAD_B") = RIDE_GO_BRAKE, "pad A goes, pad B brakes"
RT_Assert RT_Act%("LEFT UP") = (RIDE_GO_LEFT Or RIDE_GO_FAST), "steering and speed together"

Print ""
Print "--- through the cantina ---"
CAN_OpenJob rtG, 1, 0
RT_Assert canSayKey = "cantina_go1" And CAN_CueWanted$ = GIG_Part$(gigCue(rtG), ",", 1), "the cook hands over the bag, with the slow song"
rideT = rideLimit - 1800
RT_Assert CAN_CueWanted$ = GIG_Part$(gigCue(rtG), ",", 2), "half a minute left: the faster one"
rideT = rideLimit - 900
RT_Assert CAN_CueWanted$ = GIG_Part$(gigCue(rtG), ",", 3), "a quarter left: the fastest"
CAN_OpenJob rtG, 1, 0
RT_Script "250 300 LEFT/270 270 L"
RT_Play 0, 280
RT_Assert canAsk <> 0 And rideX < 160, "L asks to clock out, also while steering"
rtF = rideT
RT_Play 281, 290
RT_Assert rideT = rtF, "and the ride waits"
CAN_OpenJob rtG, 1, 0
RT_Script "250 250 PAD_Y/260 260 PAD_DPAD_DOWN/270 270 PAD_A"
RT_Play 0, 300
RT_Assert rtLast = CAN_OUT And canPay = 0, "clocking out pays nothing"
CAN_OpenJob rtG, 1, 0
RT_Script "250 250 ESC"
RT_Play 0, 260
RT_Assert rtLast = CAN_PAUSED And rideT < 12, "ESC opens the in-run menu and the ride waits"
escConfirm = 0 : pauseShown = 0
CAN_OpenJob rtG, 1, 0
RT_Script "0 9000 DOWN"
RT_Play 0, rideCountIn + rideLimit + 5
RT_Assert canEndT > 0 And rideLate And canSayKey = "cantina_star_late1", "late: the customer says so"
RT_Play rideCountIn + rideLimit + 6, rideCountIn + rideLimit + CAN_RIDE_END + 10
RT_Assert canPhase = CAN_SLIP And canPay = 75, "then the payslip, with no press needed"
RT_Assert gigSlipTxt(5) = "SPILLED x" + LTrim$(Str$(rideLost)) And gigSlipTxt(6) = "LATE" And gigSlipN = 7, "it lists what was spilled, and LATE"
rtOk = -1
For rtI = 1 To 5
    rideLate = 0 : rideT = 60 : rideLost = 0
    ' mistakes for each rating, from ride_stars
    If rtI < 5 Then rideT = 0 : rideLost = 6 - rtI
    CAN_Greet
    If canSayKey <> "cantina_star" + LTrim$(Str$(RIDE_Stars%)) Then rtOk = 0
Next rtI
RT_Assert rtOk, "each rating has a line of its own"
rtOk = -1
For rtI = CAN_SAY_GO To CAN_SAY_CUSTOMER
    canSaid(rtI) = 0
    For rtJ = 1 To 6
        rideLate = 0
        CAN_Say rtI
        If Len(CAN_SayText$) < 1 Or Len(CAN_SayText$) > 37 Then rtOk = 0 : Print "      bad line: " + CAN_SayText$
    Next rtJ
Next rtI
RT_Assert rtOk And Len(CAN_Line$("cantina_ride_how")) <= 37, "every line fits 37 characters"

Print ""
Print "=== " + LTrim$(Str$(rtPassed + rtFailed)) + " tests: " + LTrim$(Str$(rtPassed)) + " passed, " + LTrim$(Str$(rtFailed)) + " failed ==="
If rtFailed > 0 Then System 1
System 0
