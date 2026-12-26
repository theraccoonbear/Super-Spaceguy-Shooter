' intercept_test.bas -- the shared intercept rings' pure logic (src/gameplay/intercept.bas, #433)
'
' Drives the real module against the real assets/config/waves.ini (icpt_*): loading and rejecting
' broken values, per-stage lookup, crossing time, the hit test (a rock's sphere against the ship's box), a rock's
' crossing (erratic, passed, receding and too-far rocks get none; the combat bend toward the ship),
' the ring order (hits before misses, the soonest first, at most N), the ring fraction, and the
' slingshot's equivalence: with no moon pull, the ship's no-input glide is SLG_Predict's.
'
' Build: ./tools/buildqb tests/intercept_test.bas
' Run:   builds/intercept_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/waves.ini':'CFGWAVES'
$EMBED:'assets/config/slingshot.ini':'CFGSLINGSHOT'

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/gameplay/intercept.bas'
'$INCLUDE:'../src/gameplay/slingshot.bas'

Dim Shared itPassed As Integer, itFailed As Integer

Sub IT_Assert (itaCond As Integer, itaName As String)
    If itaCond Then
        Print "PASS  " + itaName
        itPassed = itPassed + 1
    Else
        Print "FAIL  " + itaName
        itFailed = itFailed + 1
    End If
End Sub

Function IT_Near% (itnA As Single, itnB As Single, itnTol As Single)
    IT_Near% = (Abs(itnA - itnB) <= itnTol)
End Function

' Loads a variant of the real waves.ini with one key's value replaced; returns ICPT_Load%.
Function IT_LoadWith% (itlKey As String, itlVal As String)
    Dim itlSrc As String, itlP As Long, itlQ As Long
    itlSrc = _EMBEDDED$("CFGWAVES")
    itlP = InStr(itlSrc, Chr$(10) + itlKey + "=")
    If itlP > 0 Then
        itlQ = InStr(itlP + 1, itlSrc, Chr$(10))
        If itlQ = 0 Then itlQ = Len(itlSrc) + 1
        itlSrc = Left$(itlSrc, itlP) + itlKey + "=" + itlVal + Mid$(itlSrc, itlQ)
    End If
    cfgWaves = CFG_Parse$(itlSrc)
    IT_LoadWith% = ICPT_Load%
End Function

Dim itOk As Integer, itFr As Single, itCY As Single, itCZ As Single, itHit As Integer, itTouch As Single
Dim itSY As Single, itSZ As Single, itAY As Single, itAZ As Single, itGY As Single, itGZ As Single, itGY2 As Single, itGZ2 As Single
Dim itKey(1 To 6) As Single, itI As Integer, itK As Integer, itOrder As String

Print "=== intercept_test ==="
Print ""

Print "--- config: the real waves.ini icpt_* ---"
cfgWaves = CFG_Parse$(_EMBEDDED$("CFGWAVES"))
itOk = ICPT_Load%
IT_Assert itOk <> 0, "waves.ini's intercept keys load " + icptLoadErr
IT_Assert ICPT_Get!(ICPT_K_ON, 4) = 1, "the rings are on in the asteroid field (stage 4)"
IT_Assert ICPT_Get!(ICPT_K_SECS, 1) > 0 And ICPT_Get!(ICPT_K_MAX, 4) >= 1, "  with a horizon and at least one ring"
IT_Assert ICPT_Get!(ICPT_K_RFAR, 4) >= ICPT_Get!(ICPT_K_RNEAR, 4), "  shrinking as the rock closes"
IT_Assert ICPT_Get!(ICPT_K_SECS, 0) = ICPT_Get!(ICPT_K_SECS, 1) And ICPT_Get!(ICPT_K_SECS, 9) = ICPT_Get!(ICPT_K_SECS, 1), "one value covers every stage, before 1 and past the end"
itOk = IT_LoadWith%("icpt_secs", "1,2,3")
IT_Assert itOk <> 0 And ICPT_Get!(ICPT_K_SECS, 2) = 2 And ICPT_Get!(ICPT_K_SECS, 6) = 3, "a per-stage list: stage 2 its second value, a stage past the end the last"
IT_Assert IT_LoadWith%("icpt_on", "0") <> 0 And ICPT_Get!(ICPT_K_ON, 4) = 0, "the rings can be turned off"
IT_Assert IT_LoadWith%("icpt_on", "2") = 0, "rejects icpt_on that is not 0 or 1"
IT_Assert IT_LoadWith%("icpt_secs", "0") = 0, "rejects icpt_secs=0"
IT_Assert IT_LoadWith%("icpt_r_far", "0.5") = 0, "rejects a ring growing as it closes"
IT_Assert IT_LoadWith%("icpt_r_near", "0.5,0") = 0, "rejects a stage's icpt_r_near of 0"
IT_Assert IT_LoadWith%("icpt_max", "0") = 0, "rejects icpt_max=0"
IT_Assert IT_LoadWith%("icpt_miss_r", "") = 0, "rejects a missing key"
IT_Assert IT_LoadWith%("icpt_miss_r", "1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1") = 0, "rejects a list longer than the stages it can hold"
cfgWaves = CFG_Parse$(_EMBEDDED$("CFGWAVES"))
IT_Assert ICPT_Load% <> 0, "  and the real ini loads again"
Print ""

Print "--- crossing and hit ---"
IT_Assert IT_Near%(ICPT_CrossFrames!(30, -0.6), 50, 0.0001), "30 ahead closing at 0.6 a frame crosses in 50 frames"
IT_Assert ICPT_CrossFrames!(-1, -0.6) = -1 And ICPT_CrossFrames!(30, 0) = -1 And ICPT_CrossFrames!(30, 0.2) = -1, "  never, if it has passed or is not closing"
IT_Assert ICPT_Hits%(1, 1, 1.5, 2, 1.2) And ICPT_Hits%(1, 1, 2, 2, 1.2) = 0, "a crossing within range hits, one further off misses"
IT_Assert ICPT_Hits%(0, 0, 1.8, 0, 1.8), "  the edge of the range counts"
IT_Assert ICPT_RingFrac!(120, 60) = 1 And IT_Near%(ICPT_RingFrac!(30, 60), 0.5, 0.0001) And ICPT_RingFrac!(0, 60) = 0, "the ring fraction: open far off, half closed halfway, closed at impact"
Print ""

Print "--- the hit test: a rock's sphere against the ship's box (ICPT_Touch%) ---"
IT_Assert ICPT_Touch%(0, 0, 0, 0.1, 1, 1, 1), "a sphere centred in the box touches it"
IT_Assert ICPT_Touch%(1.5, 0, 0, 0.5, 1, 1, 1) And ICPT_Touch%(0, -1.5, 0, 0.5, 1, 1, 1), "  one just reaching a face does, on either side"
IT_Assert ICPT_Touch%(1.51, 0, 0, 0.5, 1, 1, 1) = 0 And ICPT_Touch%(0, 0, -1.51, 0.5, 1, 1, 1) = 0, "  one just short of a face does not"
IT_Assert ICPT_Touch%(1.3, 1.3, 0, 0.4, 1, 1, 1) = 0 And ICPT_Touch%(1.3, 1.3, 0, 0.43, 1, 1, 1), "  by a corner: 0.424 from the edge, a radius of 0.4 misses and 0.43 touches"
IT_Assert ICPT_Touch%(0, 1.2, 0, 0.6, 0.84, 0.3, 0.75) = 0 And ICPT_Touch%(0, 0, 1.2, 0.6, 0.84, 0.3, 0.75), "  a flat ship: 1.2 above it misses a radius of 0.6, 1.2 beside it hits"
Print ""

Print "--- a rock's crossing (ICPT_Rock) ---"
' a still ship's box 0.84 x 0.3 x 0.75 half-extents; rocks 30 ahead closing at 0.6 a frame
ICPT_Rock 30, -0.6, 1.2, 0, 0, 0, 0.6, 0, 0, 0, 0, 0, 0.14, 0, 25, 120, 0.84, 0.3, 0.75, itFr, itCY, itCZ, itHit, itTouch
IT_Assert IT_Near%(itFr, 50, 0.0001) And IT_Near%(itCY, 1.2, 0.0001) And itHit = 0 And itTouch = -1, "a radius-0.6 rock crossing 1.2 above misses (0.9 from the box): no touch"
ICPT_Rock 30, -0.6, 1.2, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0.14, 0, 25, 120, 0.84, 0.3, 0.75, itFr, itCY, itCZ, itHit, itTouch
IT_Assert itHit And itTouch = 48, "  a radius-1 rock on the same line hits, touching on frame 48 of its 50 (within 1.276 ahead)"
ICPT_Rock 30, -0.6, 0, 1.2, 0, 0, 0.6, 0, 0, 0, 0, 0, 0.14, 0, 25, 120, 0.84, 0.3, 0.75, itFr, itCY, itCZ, itHit, itTouch
IT_Assert itHit, "  and the radius-0.6 one crossing 1.2 beside it hits (the ship is wider than it is tall)"
ICPT_Rock 30, -0.6, 0.8, 1.2, 0, 0, 0.6, 0, 0, 0, 0, 0, 0.14, 0, 25, 120, 0.84, 0.3, 0.75, itFr, itCY, itCZ, itHit, itTouch
IT_Assert itHit = 0, "  past a corner by 0.67 it misses"
ICPT_Rock 30, -0.6, 0, 0, 0, 0, 1, -1, 0, 0, 0, 0, 0.14, 0, 25, 120, 0.84, 0.3, 0.75, itFr, itCY, itCZ, itHit, itTouch
IT_Assert itFr = -1 And itHit = 0, "an erratic rock dead ahead gets nothing (harmless)"
ICPT_Rock -2, -0.6, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0.14, 0, 25, 120, 0.84, 0.3, 0.75, itFr, itCY, itCZ, itHit, itTouch
IT_Assert itFr = -1 And itHit = 0, "a rock that has passed gets nothing"
ICPT_Rock 30, 0.1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0.14, 0, 25, 120, 0.84, 0.3, 0.75, itFr, itCY, itCZ, itHit, itTouch
IT_Assert itFr = -1, "  nor one moving away"
ICPT_Rock 100, -0.6, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0.14, 0, 25, 120, 0.84, 0.3, 0.75, itFr, itCY, itCZ, itHit, itTouch
IT_Assert itFr = -1, "  nor one crossing past the horizon (166 frames of 120)"
ICPT_Rock 30, -0.6, 0, 0, 0.016, -0.006, 0.6, 0, 0, 0, 0, 0, 0.14, 0, 25, 120, 0.84, 0.3, 0.75, itFr, itCY, itCZ, itHit, itTouch
IT_Assert IT_Near%(itCY, 0.8, 0.0001) And IT_Near%(itCZ, -0.3, 0.0001) And itHit, "a drifting rock crosses where its drift takes it (0.8, -0.3), and hits"
' a gliding ship moves out of a rock's way: 0.12 a frame upward eases off to about 0.74 units
ICPT_Rock 30, -0.6, 0, 0, 0, 0, 0.6, 0, 0, 0, 0.12, 0, 0.14, 0, 25, 120, 0.84, 0.3, 0.75, itFr, itCY, itCZ, itHit, itTouch
IT_Assert itHit, "a rock dead ahead of a ship gliding up still hits (it eases to a stop 0.74 up)"
ICPT_Rock 30, -0.6, -0.8, 0, 0, 0, 0.6, 0, 0, 0, 0.12, 0, 0.14, 0, 25, 120, 0.84, 0.3, 0.75, itFr, itCY, itCZ, itHit, itTouch
IT_Assert itHit = 0, "  one 0.8 below it misses: the glide carries the ship 1.54 clear"
Print ""

Print "--- the ship and rock ahead (ICPT_Ahead) ---"
ICPT_Ahead 40, 0.14, 0, 0, 0.12, -0.06, 30, -0.6, 0, 0, 0, 0, 0, 25, itSY, itSZ, itAY, itAZ
IT_Assert IT_Near%(itSY, 0.12 * 0.86 * (1 - 0.86 ^ 40) / 0.14, 0.0005) And IT_Near%(itSZ, -0.06 * 0.86 * (1 - 0.86 ^ 40) / 0.14, 0.0005), "the ship's velocity eases off as the ship's does: v (1-a) (1 - (1-a)^n) / a"
ICPT_Ahead 40, 0.14, 0, 0, 0, 0, 20, -0.4, 4, -2, 0, 0, 0.004, 25, itSY, itSZ, itAY, itAZ
IT_Assert IT_Near%(itAY, 4 * 0.996 ^ 40, 0.001) And IT_Near%(itAZ, -2 * 0.996 ^ 40, 0.001), "inside the bend's reach the rock is drawn toward a still ship, 0.4% a frame"
ICPT_Ahead 40, 0.14, 0, 0, 0, 0, 40, -0.4, 4, -2, 0, 0, 0.004, 25, itSY, itSZ, itAY, itAZ
IT_Assert IT_Near%(itAY, 4 * 0.996 ^ 3, 0.001), "  only once it is less than 25 ahead (the last 3 of 40 frames from 40 ahead at 0.4)"
ICPT_Ahead 40, 0.14, 0, 0, 0, 0, 20, -0.4, 4, -2, 0, 0, 0, 25, itSY, itSZ, itAY, itAZ
IT_Assert itAY = 4 And itAZ = -2, "  and not at all with no bend (every level but combat)"
Print ""

Print "--- the ring order: hits first, the soonest first, at most N ---"
' rocks: 1 miss at 10, 2 hit at 50, 3 nothing, 4 hit at 20, 5 miss not shown, 6 hit at 20 (tie)
itKey(1) = ICPT_RankKey!(10, 0, -1, 120)
itKey(2) = ICPT_RankKey!(50, -1, -1, 120)
itKey(3) = ICPT_RankKey!(-1, 0, -1, 120)
itKey(4) = ICPT_RankKey!(20, -1, 0, 120)
itKey(5) = ICPT_RankKey!(5, 0, 0, 120)
itKey(6) = ICPT_RankKey!(20, -1, -1, 120)
IT_Assert itKey(3) = -1 And itKey(5) = -1, "no crossing, or a miss too far off to show: no ring"
IT_Assert itKey(1) > itKey(2), "a miss soon ranks after a hit later"
For itK = 1 To 4
    itI = ICPT_Soonest%(itKey(), 6)
    If itI = 0 Then Exit For
    itOrder = itOrder + LTrim$(Str$(itI))
    itKey(itI) = -1
Next itK
IT_Assert itOrder = "4621", "picked in order 4 6 2 1 (ties: the lower index), got " + itOrder
itI = ICPT_Soonest%(itKey(), 6)
IT_Assert itI = 0, "  then none is left"
For itI = 1 To 6 : itKey(itI) = 6 - itI : Next itI
itOrder = ""
For itK = 1 To 3
    itI = ICPT_Soonest%(itKey(), 6)
    If itI = 0 Then Exit For
    itOrder = itOrder + LTrim$(Str$(itI))
    itKey(itI) = -1
Next itK
IT_Assert itOrder = "654", "a cap of 3 out of 6 threats shows the 3 soonest, got " + itOrder
Print ""

Print "--- the slingshot's equivalence ---"
cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
itOk = SLG_Load%
IT_Assert itOk <> 0, "slingshot.ini loads " + slgLoadErr
' the moon's pull is the same for every start, so SLG_Predict with a velocity less the same at rest
' is the velocity's glide alone: ICPT_Ahead's ship
SLG_Predict 0.5, 75, 0, 0.14, 1, -1, 0.1, 0.04, itGY, itGZ
SLG_Predict 0.5, 75, 0, 0.14, 0, 0, 0, 0, itGY2, itGZ2
ICPT_Ahead 75, 0.14, 1, -1, 0.1, 0.04, 30, -0.4, 0, 0, 0, 0, 0, 25, itSY, itSZ, itAY, itAZ
IT_Assert IT_Near%(itGY - itGY2, itSY, 0.0005) And IT_Near%(itGZ - itGZ2, itSZ, 0.0005), "the slingshot's ghost less the moon's pull is the ship ICPT_Ahead flies"
IT_Assert ICPT_Hits%(1, 1, 1.5, 2, slgInterceptHit) = (((1 - 1.5) ^ 2 + (1 - 2) ^ 2) <= slgInterceptHit * slgInterceptHit), "the slingshot's hit test is ICPT_Hits% at slg_intercept_hit"

Print ""
Print "Passed:"; itPassed; "  Failed:"; itFailed
If itFailed > 0 Then System 1
System 0
