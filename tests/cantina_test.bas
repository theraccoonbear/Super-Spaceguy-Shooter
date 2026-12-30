' cantina_test.bas -- the cantina's room (src/state/cantinalogic.bas, #538)
'
' Plays input scripts through the real input path (ISC_Apply -> held() -> CAN_Frame%) with the shipped
' text and numbers: the greeting, moving between the spots by key and pad, talking, the job board before
' and after a shift, clocking out early, the payslip's way back, leaving, and which music cue is wanted.
'
' Build: ./tools/buildqb tests/cantina_test.bas
' Run:   builds/cantina_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/gigs.ini':'CFGGIGS'
$EMBED:'assets/config/venues.ini':'CFGVENUES'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/gametext.txt':'GAMETEXT'
$EMBED:'assets/gamevalues.ini':'GAMEVALUES'

Sub DBG_Print (ctDbg As String) : End Sub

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
'$INCLUDE:'../src/state/venuelogic.bas'
'$INCLUDE:'../src/state/cantinalogic.bas'

Dim Shared ctPassed As Integer, ctFailed As Integer
Dim Shared ctFrame As Long, ctLast As Integer

Sub CT_Assert (ctaCond As Integer, ctaName As String)
    If ctaCond Then
        Print "PASS  " + ctaName
        ctPassed = ctPassed + 1
    Else
        Print "FAIL  " + ctaName
        ctFailed = ctFailed + 1
    End If
End Sub

' The next ctsN frames with a key or button (a script name) down on the first; "" for none. ctLast is
' the last CAN_Frame% result that wasn't CAN_NONE.
Sub CT_Run (ctsKey As String, ctsN As Integer)
    Dim ctsF As Integer, ctsR As Integer, ctsAt As String
    ISC_Clear
    iscActive = -1
    If ctsKey <> "" Then
        ctsAt = LTrim$(Str$(ctFrame + 1))
        If ISC_ParseLine%(ctsAt + " " + ctsAt + " " + ctsKey) = 0 Then CT_Assert 0, "script line for " + ctsKey + ": " + iscError
    End If
    ctLast = CAN_NONE
    For ctsF = 1 To ctsN
        ctFrame = ctFrame + 1
        KEY_FrameBegin
        ISC_Apply ctFrame, held()
        ctsR = CAN_Frame%
        If ctsR <> CAN_NONE Then ctLast = ctsR
    Next ctsF
End Sub

Sub CT_Press (ctpKey As String)
    CT_Run ctpKey, 3
End Sub

Sub CT_Idle (ctiN As Integer)
    CT_Run "", ctiN
End Sub

Print "=== cantina_test ==="
Print ""
GTEXT_LoadVars _Embedded$("GAMEVALUES")
GTEXT_Load _Embedded$("GAMETEXT")
cfgDifficulty = CFG_Parse$(_Embedded$("CFGDIFFICULTY"))
cfgGigs = CFG_Parse$(_Embedded$("CFGGIGS"))
CT_Assert DLV_Load% <> 0, "difficulty levels load"
DLV_Use "normal"
CT_Assert GIG_Load% <> 0, "gigs.ini loads (" + gigLoadErr + ")"
CT_Assert DISH_Load% <> 0, "its dish_* keys load (" + dishLoadErr + ")"
CT_Assert VEN_Load%(_Embedded$("CFGVENUES")) <> 0, "venues.ini loads (" + venLoadErr + ")"
Dim ctG As Integer, ctI As Integer, ctSet As Integer, ctLong As Integer, ctN As Integer, ctFirst As String
ctG = GIG_Find%("dishes")

Print "--- the greeting ---"
CAN_OpenRoom ctG, 1, 0
CT_Assert canPhase = CAN_ROOM And canSpot = CAN_SPOT_STAGE And canSayKey = "cantina_leader1" And canSayNew, "the room opens at the stage and the leader speaks first"
CT_Assert GTEXT_Var$("band_name") <> "" And InStr(CAN_SayText$, GTEXT_Var$("band_name")) > 0, "the first line introduces the band by name: " + CAN_SayText$
CT_Assert CAN_CueWanted$ = CFG_Get$(cfgVenues, "oilspell.cue"), "the room asks for its own cue"
CT_Assert InStr("," + gigCue(ctG) + ",", "," + CAN_CueWanted$ + ",") > 0, "the room's cue is one of the job's, so the song carries on into the shift"

Print "--- moving about ---"
canSayNew = 0
CT_Press "RIGHT"
CT_Assert canSpot = CAN_SPOT_BAR And CAN_SayText$ = "" And canSayNew, "RIGHT: the bar, and the leader's line goes (and its speech stops)"
CT_Press "RIGHT"
CT_Assert canSpot = CAN_SPOT_BOARD, "RIGHT: the board"
CT_Press "RIGHT"
CT_Assert canSpot = CAN_SPOT_EXIT, "RIGHT: round to the exit"
CT_Press "LEFT"
CT_Assert canSpot = CAN_SPOT_BOARD, "LEFT: back round to the board"
CT_Press "PAD_DPAD_LEFT"
CT_Assert canSpot = CAN_SPOT_BAR, "the d-pad moves too"

Print "--- talking ---"
CT_Press "ENTER"
CT_Assert ctLast = CAN_TALKED And canSayKey = "cantina_cook1", "ENTER at the bar: the cook speaks"
CT_Press "PAD_A"
CT_Assert ctLast = CAN_TALKED And canSayKey = "cantina_cook2", "pad A: his next line"
For ctSet = CAN_SAY_LEADER To CAN_SAY_QUIT
    canSaid(ctSet) = 0 : ctN = 0
    Do
        CAN_Say ctSet
        If (canSaid(ctSet) = 1 And ctN > 0) Or ctN > 50 Then Exit Do
        ctN = ctN + 1
        If Len(CAN_SayText$) < 1 Or Len(CAN_SayText$) > 37 Or InStr(CAN_SayText$, "{") > 0 Then ctLong = ctLong + 1 : Print "      bad line: " + CAN_SayText$
    Loop
    Print "      " + CAN_SayBlock$(ctSet) + ":" + Str$(ctN) + " lines"
    CT_Assert ctN >= 1 And ctN < 50, CAN_SayBlock$(ctSet) + ": the lines come round to the first again"
Next ctSet
CT_Assert ctLong = 0, "every line is there and fits 37 characters"

Print "--- the panel's own lines ---"
ctLong = 0
CAN_OpenRoom ctG, 1, 9999
For ctI = 0 To CAN_SPOTS
    If ctI = CAN_SPOTS Then canSpot = CAN_SPOT_BOARD : canDone = -1 Else canSpot = ctI
    If CAN_SpotText$ = "" Or Len(CAN_SpotText$) > 37 Or InStr(CAN_SpotText$, "#") > 0 Then ctLong = ctLong + 1 : Print "      bad line: " + CAN_SpotText$
Next ctI
CT_Assert ctLong = 0, "every spot has a line of at most 37 characters, even with a long price"
CAN_OpenRoom ctG, 1, 0
canSpot = CAN_SPOT_BOARD
CT_Assert InStr(CAN_SpotText$, "$" + LTrim$(Str$(GIG_Pay&(ctG, 0, 0)))) > 0, "the board names the best pay: " + CAN_SpotText$

Print "--- a shift from the board ---"
CT_Press "ENTER"
CT_Assert ctLast = CAN_STARTED And canPhase = CAN_JOB And canFromRoom And CAN_SayText$ = "", "ENTER at the board starts the shift"
CT_Assert CAN_CueWanted$ = GIG_Part$(gigCue(ctG), ",", 1), "it starts on the slow cue"
ctFirst = ""
For ctI = 1 To 6000
    CT_Idle 1
    If InStr(ctFirst, CAN_CueWanted$ + ",") = 0 Then ctFirst = ctFirst + CAN_CueWanted$ + ","
    If canPhase = CAN_SLIP Then Exit For
Next ctI
CT_Assert ctFirst = gigCue(ctG) + ",", "the two speed-ups ask for the faster cues in turn (" + ctFirst + ")"
CT_Assert canPhase = CAN_SLIP And ctLast = CAN_SLIPPED And canDone, "the shift ends in a payslip and the job is done"
Do While CAN_SlipReady% = 0 And ctFrame < 20000 : CT_Idle 1 : Loop
CT_Idle CAN_SLIP_LOCK + 2
CT_Press "DOWN"
CT_Assert canPhase = CAN_SLIP And canSlipSel = 0, "the payslip has one way on, so DOWN does nothing"
CT_Press "ENTER"
CT_Assert ctLast = CAN_BACK And canPhase = CAN_ROOM And canSpot = CAN_SPOT_BOARD And canFromRoom = 0, "ENTER on the payslip: back in the room, at the board"
CT_Assert canSayKey = "cantina_done1" And CAN_CueWanted$ = CFG_Get$(cfgVenues, "oilspell.cue"), "the cook has a word, and the slow cue is wanted again"
CT_Press "ENTER"
CT_Assert ctLast = CAN_TALKED And canPhase = CAN_ROOM And canSayKey = "cantina_done2", "the board gives no second shift, only the cook's next line"

Print "--- clocking out early ---"
CAN_OpenRoom ctG, 1, 0
canSpot = CAN_SPOT_BOARD
CT_Press "ENTER"
CT_Idle 200
CT_Press "PAD_Y"
CT_Press "DOWN"
CT_Press "ENTER"
CT_Assert ctLast = CAN_BACK And canPhase = CAN_ROOM And canDone = 0 And canSayKey = "cantina_quit1", "CLOCK OUT returns to the room and leaves the job on the board"
CT_Press "ENTER"
CT_Assert canPhase = CAN_JOB, "it can be started again"

Print "--- leaving ---"
CAN_OpenRoom ctG, 1, 0
CT_Press "PAD_B"
CT_Assert ctLast = CAN_LEAVE, "pad B leaves from any spot"
CAN_OpenRoom ctG, 1, 0
CT_Press "LEFT"
CT_Press "ENTER"
CT_Assert ctLast = CAN_LEAVE, "ENTER at the exit leaves"

Print "--- the shift on its own ---"
CAN_OpenJob ctG, 1, 0
canFromRoom = 0
For ctI = 1 To 6000
    CT_Idle 1
    If canPhase = CAN_SLIP Then Exit For
Next ctI
Do While CAN_SlipReady% = 0 And ctFrame < 40000 : CT_Idle 1 : Loop
CT_Idle CAN_SLIP_LOCK + 2
CT_Press "ENTER"
CT_Assert ctLast = CAN_LEAVE And canPhase = CAN_SLIP, "without the room, the payslip's LEAVE still leaves"

Print "--- the band's close-up (#622) ---"
CAN_OpenRoom ctG, 1, 0
canHasClose = 0
CT_Press "ENTER"
CT_Assert canClose = 0 And ctLast = CAN_TALKED And canSayKey = "cantina_leader2", "without one, ENTER at the stage says his next line"
canHasClose = -1 : canSplash = CAN_SPLASH
CT_Press "ENTER"
CT_Assert canClose And canSayKey = "" And CAN_CueWanted$ = CFG_Get$(cfgVenues, "oilspell.cue"), "with one, ENTER opens it, on the same song"
CT_Idle CAN_SPLASH
CT_Assert canSayKey = "cantina_leader3", "his next line follows the logo"
CT_Press "PAD_A"
CT_Assert canClose And canSayKey = "cantina_leader4", "pad A: the one after"
CT_Press "ESC"
CT_Idle 5
CT_Assert canClose = 0 And canPhase = CAN_ROOM And canSpot = CAN_SPOT_STAGE And canSayKey = "cantina_leader4" And escConfirm = 0, "ESC: the room, at the stage, his line still up, no menu"
CT_Press "RIGHT"
CT_Press "ENTER"
CT_Assert canClose = 0 And canSayKey = "cantina_cook1", "only the stage opens it"
canHasClose = 0

Print "--- the pulse of the spot (#617) ---"
CAN_OpenRoom ctG, 1, 0
CT_Assert canSpotFrames >= 60 And canSpotFrames <= 90, "a cycle of 1 to 1.5 s:" + Str$(canSpotFrames) + " frames"
CT_Assert canSpotBreathe >= 1 And canSpotBreathe <= 2 And canSpotNudge >= 1 And canSpotNudge <= 2, "it moves 1 to 2 px"
CT_Assert CAN_Wave!(0, 75) = 0 And Abs(CAN_Wave!(50, 100) - 1) < .001 And CAN_Wave!(9, 0) = 0, "the wave starts at 0, peaks half way, and no period holds it still"
CT_Idle 20
CT_Assert canSpotT = 20, "the pulse counts frames"
CT_Press "RIGHT"
CT_Assert canSpotT = 2, "a new spot starts its pulse again"
Dim ctD As Integer, ctT As Long, ctOk As Integer, ctSame As Integer, ctOn As Integer, ctHit As Integer, ctB As Integer, ctW As String
For ctD = 1 To 5
    CAN_OpenRoom ctG, ctD, 0
    ctOk = -1 : ctSame = -1 : ctOn = -1 : ctHit = 0
    For ctI = 0 To CAN_SPOTS - 1
        For ctT = 0 To canSpotFrames - 1
            CAN_SpotShape ctI, ctT
            ctB = venSpot(ctI, 1) - canSpotX1
            If Abs(ctB) > canSpotBreathe Or canSpotX2 - venSpot(ctI, 3) <> ctB Or venSpot(ctI, 2) - canSpotY1 <> ctB Or canSpotY2 - venSpot(ctI, 4) <> ctB Then ctOk = 0
            If venSpot(ctI, 1) - 5 - canSpotTipL < 0 Or venSpot(ctI, 1) - 5 - canSpotTipL > canSpotNudge Then ctOk = 0
            If canSpotTipR - venSpot(ctI, 3) - 5 < 0 Or canSpotTipR - venSpot(ctI, 3) - 5 > canSpotNudge Then ctOk = 0
            If canSpotX1 < 0 Or canSpotTipL < 0 Or canSpotX2 >= VEN_W Or canSpotTipR >= VEN_W Or canSpotY2 >= 176 Then ctOn = 0
            ' the arrow's inner end stays clear of the bracket
            If canSpotTipL + 3 >= canSpotX1 Or canSpotTipR - 3 <= canSpotX2 Then ctHit = ctHit + 1
            ctW = Str$(canSpotX1) + Str$(canSpotTipL) + Str$(canSpotTipR) + Str$(canSpotGlow)
            CAN_SpotShape ctI, ctT + canSpotFrames * 3
            If ctW <> Str$(canSpotX1) + Str$(canSpotTipL) + Str$(canSpotTipR) + Str$(canSpotGlow) Then ctSame = 0
        Next ctT
    Next ctI
    CT_Assert ctOk, "dock" + Str$(ctD) + ": every spot moves within its amplitude"
    CT_Assert ctSame, "dock" + Str$(ctD) + ": the same frame of any cycle gives the same shape"
    CT_Assert ctOn And ctHit = 0, "dock" + Str$(ctD) + ": on screen, above the panel, arrows clear of the brackets"
Next ctD
venSpot(0, 1) = 2 : venSpot(0, 2) = 0 : venSpot(0, 3) = VEN_W - 1 : venSpot(0, 4) = 100
ctOn = -1
For ctT = 0 To canSpotFrames - 1
    CAN_SpotShape 0, ctT
    If canSpotX1 <> 2 Or canSpotY1 <> 0 Or canSpotTipL <> -3 Or canSpotTipR <> VEN_W + 4 Then ctOn = 0
Next ctT
CT_Assert ctOn, "a spot hard against the edges holds still there"

Print ""
Print "=== " + LTrim$(Str$(ctPassed + ctFailed)) + " tests: " + LTrim$(Str$(ctPassed)) + " passed, " + LTrim$(Str$(ctFailed)) + " failed ==="
If ctFailed > 0 Then System 1
System 0
