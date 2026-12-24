' fuel_phase_test.bas -- the per-phase fuel accounting (#539)
'
' Drives the real TELEM_Phase* subs (telemetry.bas) with the real per-frame burns of open flight
' (PLAYER_FuelBurn!, player.bas) and of the moon slingshot (SLG_FuelBurn! against the real
' assets/config/slingshot.ini), the way playing.bas and SLINGSHOT_Fuel report them, through a
' level-2-shaped leg: combat, the approach beat (lead), the slingshot with a wormhole loop and a
' dive, the second combat. Checks each phase_end row's fuel, frames, boost frames and kills, the
' slingshot's loops, dives, steer frames and outcome, that the phases add up to the leg, that the
' burn counts through god mode and past an empty tank, the FUEL milestone line, the run_end close,
' no phases in a tutorial run, the one-decimal format, and the --pilot-dev pilot's keys (the slingshot's
' SLG_PilotKeys%, open flight's PLAYER_PilotKeys%).
'
' Rows are read back from the CSV buffer (telemCsvBuf); nothing is written to disk.
'
' Build: ./tools/buildqb tests/fuel_phase_test.bas
' Run:   builds/fuel_phase_test   (exit 0 = all pass)

$CONSOLE:ONLY
OPTION _EXPLICIT
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/slingshot.ini':'CFGSLINGSHOT'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

Const VERSION$ = "0.0.0-test"
Const BUILD_KIND$ = "dev"

Dim Shared DB_URL As String
Dim Shared DB_KEY As String
Function UPG_ArmourDmg% (d As Integer) : UPG_ArmourDmg% = d : End Function
Dim Shared fxShakeTimer      As Integer
Dim Shared fxFlashTimer      As Integer
Function DBG_StateName$ (s As Integer) : DBG_StateName$ = "GS_TEST" : End Function
Dim Shared seqRunActive        As Integer   ' sequence.bas

Dim Shared fpMlog As String
Sub DBG_MilestoneWrite (dbgMwLine As String) : fpMlog = fpMlog + dbgMwLine + Chr$(10) : End Sub
Sub DBG_Print (msg As String) : End Sub
Dim Shared fpPosted As String
Sub HTTP_Post (u As String, k As String, b As String, t As String) : fpPosted = fpPosted + b : End Sub
Function JSON_Obj$ (s As String) : JSON_Obj$ = "{" + s + "}" : End Function
Function JSON_S$   (k As String, v As String) : JSON_S$ = k + ":" + v : End Function
Function JSON_N$   (k As String, v As String) : JSON_N$ = k + ":" + v : End Function
Sub SND_Hit   : End Sub
Sub SND_Death : End Sub
Sub SND_Shoot : End Sub
Dim Shared xpIdPlayer As Integer
Sub XP_Spawn (xsId As Integer, xsX As Single, xsY As Single, xsZ As Single, xsVX As Single, xsVY As Single, xsVZ As Single, xsScale As Single) : End Sub

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/gameplay/slingshot.bas'
'$INCLUDE:'../src/sys/telemetry.bas'
'$INCLUDE:'../src/gameplay/credits.bas'
'$INCLUDE:'../src/3d/camrig.bas'
'$INCLUDE:'../src/gameplay/player.bas'

Dim Shared tcPass As Integer, tcFail As Integer

Sub TC_Assert (condition As Integer, label As String)
    If condition Then
        Print "PASS  " + label
        tcPass = tcPass + 1
    Else
        Print "FAIL  " + label
        tcFail = tcFail + 1
    End If
End Sub

Function FP_Near% (fpnA As Single, fpnB As Single, fpnTol As Single)
    FP_Near% = (Abs(fpnA - fpnB) <= fpnTol)
End Function

' The data of the nth (1-based) CSV row of an event in telemCsvBuf, "" when there is none.
Function FP_Row$ (fprEvent As String, fprN As Integer)
    Dim fprP As Long, fprE As Long, fprK As Integer, fprLine As String, fprC As Long
    fprP = 1
    Do
        fprE = InStr(fprP, telemCsvBuf, Chr$(10))
        If fprE = 0 Then Exit Do
        fprLine = Mid$(telemCsvBuf, fprP, fprE - fprP)
        fprP = fprE + 1
        fprC = InStr(fprLine, "," + fprEvent + ",")
        If fprC > 0 Then
            fprK = fprK + 1
            If fprK = fprN Then FP_Row$ = Mid$(fprLine, fprC + Len(fprEvent) + 2) : Exit Function
        End If
    Loop
    FP_Row$ = ""
End Function

Function FP_Count% (fpcEvent As String)
    Dim fpcN As Integer
    Do While FP_Row$(fpcEvent, fpcN + 1) <> ""
        fpcN = fpcN + 1
    Loop
    FP_Count% = fpcN
End Function

' The value of key fpvKey in a "k=v|k=v" data string.
Function FP_Val$ (fpvData As String, fpvKey As String)
    Dim fpvP As Long, fpvE As Long, fpvD As String
    fpvD = "|" + fpvData + "|"
    fpvP = InStr(fpvD, "|" + fpvKey + "=")
    If fpvP = 0 Then FP_Val$ = "(none)" : Exit Function
    fpvP = fpvP + Len(fpvKey) + 2
    fpvE = InStr(fpvP, fpvD, "|")
    FP_Val$ = Mid$(fpvD, fpvP, fpvE - fpvP)
End Function

Sub FP_Reset
    telemOn = -1 : tutorialRun = 0 : telemCsvDir = "mem" : telemCsvBuf = "" : telemSession = ""
    telemFlushFrames = -1  ' rows are read back from telemCsvBuf, so no mid-session flush (#561) empties it
    telemKills = 0 : fpMlog = "" : gameFrame = 0
    TELEM_PhaseReset
End Sub

' n frames of open flight, boost on frames where (frame mod every) < on; the god-mode and
' empty-tank cases change fuelLevel the way playing.bas does. Returns the fuel burnt.
Dim Shared fpLeg As Single, fpLegFrames As Long
Function FP_Fly! (fpfN As Long, fpfOn As Integer, fpfEvery As Integer, fpfGod As Integer)
    Dim fpfI As Long, fpfB As Integer, fpfAmt As Single, fpfSum As Single
    For fpfI = 0 To fpfN - 1
        fpfB = 0
        If fpfEvery > 0 Then
            If (fpfI Mod fpfEvery) < fpfOn Then fpfB = -1
        End If
        fpfAmt = PLAYER_FuelBurn!(fpfB)
        fuelLevel = fuelLevel - fpfAmt
        If fuelLevel < 0 Then fuelLevel = 0
        TELEM_PhaseFrame fpfAmt, fpfB
        If fpfGod Then fuelLevel = fuelMax
        fpfSum = fpfSum + fpfAmt : fpLeg = fpLeg + fpfAmt : fpLegFrames = fpLegFrames + 1
        gameFrame = gameFrame + 1
    Next fpfI
    FP_Fly! = fpfSum
End Function

' n frames in the slingshot: FLY frames burn SLG_FuelBurn!(steer) (steering on frames where
' (frame mod every) < on), the others (wormhole, dive, exit) report a frame burning nothing.
Function FP_Well! (fpwN As Long, fpwOn As Integer, fpwEvery As Integer, fpwFly As Integer)
    Dim fpwI As Long, fpwS As Integer, fpwAmt As Single, fpwSum As Single
    For fpwI = 0 To fpwN - 1
        If fpwFly Then
            fpwS = 0
            If fpwEvery > 0 Then
                If (fpwI Mod fpwEvery) < fpwOn Then fpwS = -1
            End If
            fpwAmt = SLG_FuelBurn!(fpwS) * dlvFFuelBurn
            fuelLevel = fuelLevel - fpwAmt
            TELEM_PhaseFrame fpwAmt, fpwS
            fpwSum = fpwSum + fpwAmt : fpLeg = fpLeg + fpwAmt : fpLegFrames = fpLegFrames + 1
        Else
            TELEM_PhaseFrame 0, 0
        End If
        gameFrame = gameFrame + 1
    Next fpwI
    FP_Well! = fpwSum
End Function

Dim fpOk As Integer, fpR As String, fpSum As Single, fpPh(1 To 4) As Single, fpI As Integer
Dim fpT As Single

Print "=== fuel_phase_test ==="
Print ""

cfgSlingshot = CFG_Parse$(_EMBEDDED$("CFGSLINGSHOT"))
fpOk = SLG_Load%
TC_Assert fpOk <> 0, "slingshot.ini loads " + slgLoadErr
fuelMax = 130

Print "--- 1. the per-frame burns ---"
TC_Assert FP_Near%(PLAYER_FuelBurn!(0), 0.0185, 0.00001) And FP_Near%(PLAYER_FuelBurn!(-1), 0.0245, 0.00001), "1.01  open flight: 0.0185 a frame, 0.0245 manoeuvring"
dlvFFuelBurn = 2
TC_Assert FP_Near%(PLAYER_FuelBurn!(-1), 0.049, 0.00001), "1.02  times the difficulty level's fuel_burn"
dlvFFuelBurn = 1
fpT = SLG_FuelBurn!(0) * slgSecs * 60
TC_Assert FP_Near%(fpT, 6.48, 0.01), "1.03  a coasting slingshot pass burns about 6.5 (" + TELEM_F1$(fpT) + ")"
fpT = SLG_FuelBurn!(-1) * slgSecs * 60
TC_Assert FP_Near%(fpT, 28.08, 0.01), "1.04  a pass steering all the way burns about 28 (" + TELEM_F1$(fpT) + ")"
Print ""

Print "--- 2. a level-2-shaped leg, phase by phase ---"
FP_Reset
fpLeg = 0 : fpLegFrames = 0
levelNum = 2 : fuelLevel = 130
TELEM_PhaseStart "combat", 5
telemKills = telemKills + 8
fpPh(1) = FP_Fly!(3000, 30, 100, 0)
' the approach beat, as boss.bas starts it
TELEM_PhaseEnd "lead" : TELEM_PhaseStart "lead", 5
fpPh(2) = FP_Fly!(240, 240, 240, 0)
' SEQ_Advance into the slingshot: the beat closes as the slingshot starts
TELEM_PhaseStart "slingshot", 6
fpPh(3) = FP_Well!(600, 1, 4, -1)
TELEM_PhaseNote "wormhole"
fpPh(3) = fpPh(3) + FP_Well!(110, 0, 0, 0)
fpPh(3) = fpPh(3) + FP_Well!(900, 1, 2, -1)
TELEM_PhaseNote "dive"
fpPh(3) = fpPh(3) + FP_Well!(50, 0, 0, 0)
fpPh(3) = fpPh(3) + FP_Well!(2160, 1, 4, -1)
TELEM_PhaseNote "success"
fpPh(3) = fpPh(3) + FP_Well!(120, 0, 0, 0)
TELEM_PhaseEnd "next"
TELEM_PhaseStart "combat", 7
telemKills = telemKills + 10
fpPh(4) = FP_Fly!(3600, 10, 40, 0)
TELEM_PhaseEnd "next"

TC_Assert FP_Count%("phase_end") = 4, "2.01  four phase_end rows: combat, lead, slingshot, combat"
fpR = FP_Row$("phase_end", 1)
TC_Assert FP_Val$(fpR, "phase") = "combat" And FP_Val$(fpR, "chapter") = "2" And FP_Val$(fpR, "seq") = "5" And FP_Val$(fpR, "end") = "lead", "2.02  the first combat, chapter 2, seq 5, ended by the beat (" + fpR + ")"
TC_Assert FP_Val$(fpR, "fuel_used") = TELEM_F1$(fpPh(1)) And FP_Val$(fpR, "frames") = "3000" And FP_Val$(fpR, "boost_frames") = "900" And FP_Val$(fpR, "kills") = "8", "2.03  its fuel, 3000 frames, 900 boosted, 8 kills"
TC_Assert FP_Val$(fpR, "fuel_start") = "130.0" And FP_Val$(fpR, "fuel_end") = TELEM_F1$(130 - fpPh(1)), "2.04  fuel at its start and end"
TC_Assert FP_Near%(fpPh(1), 3000 * 0.0185 + 900 * 0.006, 0.05), "2.05  (" + TELEM_F1$(fpPh(1)) + " = 3000 x 0.0185 + 900 x 0.006)"
fpR = FP_Row$("phase_end", 2)
TC_Assert FP_Val$(fpR, "phase") = "lead" And FP_Val$(fpR, "end") = "next" And FP_Val$(fpR, "frames") = "240" And FP_Val$(fpR, "boost_frames") = "240" And FP_Val$(fpR, "kills") = "0", "2.06  the beat: 240 frames, all manoeuvring, no kills (" + fpR + ")"
TC_Assert FP_Val$(fpR, "fuel_used") = TELEM_F1$(fpPh(2)) And FP_Near%(fpPh(2), 5.88, 0.01), "2.07  the beat burns about 5.9 (" + FP_Val$(fpR, "fuel_used") + ")"
TC_Assert FP_Val$(fpR, "loops") = "(none)", "2.08  only the slingshot's row has loops and outcome"
fpR = FP_Row$("phase_end", 3)
TC_Assert FP_Val$(fpR, "phase") = "slingshot" And FP_Val$(fpR, "seq") = "6" And FP_Val$(fpR, "frames") = "3940", "2.09  the slingshot counts every frame of it, the wormhole's and the dive's too (" + fpR + ")"
TC_Assert FP_Val$(fpR, "fuel_used") = TELEM_F1$(fpPh(3)) And FP_Val$(fpR, "boost_frames") = "1140" And FP_Val$(fpR, "steer_frames") = "1140", "2.10  its fuel and steer frames (150 + 450 + 540)"
TC_Assert FP_Val$(fpR, "loops") = "1" And FP_Val$(fpR, "dives") = "1" And FP_Val$(fpR, "outcome") = "success", "2.11  one wormhole loop, one dive, the slingshot made"
TC_Assert FP_Near%(fpPh(3), 3660 * 0.003 + 1140 * 0.01, 0.05), "2.12  (" + TELEM_F1$(fpPh(3)) + " = 3660 FLY frames x 0.003 + 1140 steering x 0.010)"
fpR = FP_Row$("phase_end", 4)
TC_Assert FP_Val$(fpR, "phase") = "combat" And FP_Val$(fpR, "seq") = "7" And FP_Val$(fpR, "kills") = "10" And FP_Val$(fpR, "boost_frames") = "900", "2.13  the second combat (" + fpR + ")"
fpSum = 0
For fpI = 1 To 4
    fpSum = fpSum + Val(FP_Val$(FP_Row$("phase_end", fpI), "fuel_used"))
Next fpI
TC_Assert FP_Near%(fpSum, fpLeg, 0.2), "2.14  the phases add up to the leg's burn (" + TELEM_F1$(fpSum) + " of " + TELEM_F1$(fpLeg) + ")"
TC_Assert telemPhOpen = 0, "2.16  no phase left open"
Print ""

Print "--- 3. the FUEL milestone line ---"
TC_Assert InStr(fpMlog, " FUEL phase=lead chapter=2 used=" + TELEM_F1$(fpPh(2)) + " frames=240 boost=240 kills=0" + Chr$(10)) > 0, "3.01  one line per phase: phase, chapter, used, frames, boost, kills"
TC_Assert InStr(fpMlog, " FUEL phase=slingshot chapter=2 used=" + TELEM_F1$(fpPh(3)) + " frames=3940 boost=1140 kills=0 loops=1 dives=1" + Chr$(10)) > 0, "3.02  the slingshot's adds loops and dives"
TC_Assert Left$(telemPhLine, Len(TELEM_N$(gameFrame)) + 1) = TELEM_N$(gameFrame) + " ", "3.03  it starts with the frame it was written on (" + telemPhLine + ")"
Print ""

Print "--- 4. the burn counts through god mode and past an empty tank ---"
FP_Reset
fuelLevel = 130
TELEM_PhaseStart "boss", 12
fpT = FP_Fly!(1200, 0, 0, -1)
TELEM_PhaseEnd "next"
fpR = FP_Row$("phase_end", 1)
TC_Assert FP_Val$(fpR, "fuel_used") = TELEM_F1$(fpT) And FP_Val$(fpR, "fuel_start") = "130.0" And FP_Val$(fpR, "fuel_end") = "130.0", "4.01  god mode refills the tank, the phase still counts " + TELEM_F1$(fpT)
FP_Reset
fuelLevel = 3
TELEM_PhaseStart "asteroid", 20
fpT = FP_Fly!(600, 0, 0, 0)
TELEM_FuelExhausted
TELEM_PhaseEnd "next"
fpR = FP_Row$("phase_end", 1)
TC_Assert FP_Val$(fpR, "fuel_used") = "11.1" And FP_Val$(fpR, "fuel_end") = "0.0", "4.02  600 frames on a 3-unit tank: 11.1 burnt, the tank at 0 (" + fpR + ")"
TC_Assert FP_Val$(FP_Row$("fuel_exhausted", 1), "phase") = "asteroid" And FP_Val$(FP_Row$("fuel_exhausted", 1), "frames_into_phase") = "600", "4.03  fuel_exhausted names the phase and the frames into it"
Print ""

Print "--- 5. opening and closing ---"
FP_Reset
TELEM_PhaseEnd "next"
TC_Assert FP_Count%("phase_end") = 0 And fpMlog = "", "5.01  no phase open: nothing logged"
TELEM_PhaseStart "combat", 3
fpT = FP_Fly!(10, 0, 0, 0)
TELEM_PhaseStart "boss", 4
TC_Assert FP_Count%("phase_end") = 1 And FP_Val$(FP_Row$("phase_end", 1), "end") = "next", "5.02  a new phase closes the open one"
TC_Assert InStr(FP_Row$("session_start", 1), "|start=lazy|") > 0, "5.03b  with no session open, the first row opened one (#548)"
' the session end writes the CSV, so its rows are read from the batch it posts instead (#548)
DB_URL = "https://example.test" : DB_KEY = "k" : telemCsvDir = "" : fpPosted = "" : telemConsent = -1  ' rows reach the batch only with consent (#550)
TELEM_SessionEnd
TC_Assert InStr(fpPosted, "phase=boss|seq=4|end=run_end|") > 0, "5.03  a run that ends in flight logs its phase with end=run_end"
TC_Assert InStr(fpPosted, "session:,") = 0 And InStr(fpPosted, "event:session_end,") > 0, "5.03c  every row has a session id, and the session ends (#548)"
fpPosted = ""
TELEM_SessionEnd
TC_Assert fpPosted = "" And InStr(fpMlog, "FUEL phase=boss") > 0, "5.04  once"
DB_URL = "" : DB_KEY = "" : telemConsent = 0
FP_Reset
TELEM_PhaseStart "combat", 3
TELEM_PhaseReset
TELEM_PhaseEnd "next"
TC_Assert FP_Count%("phase_end") = 0, "5.05  TELEM_PhaseReset forgets an open phase unlogged (a new run)"
FP_Reset
tutorialRun = -1
TELEM_PhaseStart "combat", 30
fpT = FP_Fly!(10, 0, 0, 0)
TELEM_PhaseEnd "next"
tutorialRun = 0
TC_Assert FP_Count%("phase_end") = 0 And fpMlog = "", "5.06  a tutorial run has no phases"
FP_Reset
telemOn = 0
TELEM_PhaseStart "combat", 3
fpT = FP_Fly!(10, 0, 0, 0)
TELEM_PhaseEnd "next"
TC_Assert telemCsvBuf = "" And InStr(fpMlog, " FUEL phase=combat ") > 0, "5.07  telemetry off: no row, but the milestone line still comes"
Print ""

Print "--- 6. one decimal ---"
TC_Assert TELEM_F1$(0) = "0.0" And TELEM_F1$(0.5) = "0.5" And TELEM_F1$(129.33) = "129.3" And TELEM_F1$(12.96) = "13.0", "6.01  0.0, 0.5, 129.3, 13.0"
TC_Assert TELEM_F1$(-2.25) = "-2.3" And TELEM_F1$(-0.01) = "0.0", "6.02  negatives, and no -0.0"
TC_Assert TELEM_F1$(3.4E+38) = "200000000.0", "6.03  a huge value is capped, never E notation"
Print ""

Print "--- 7. the --pilot-dev pilot ---"
Dim fpK As Integer, fpY As Single, fpZ As Single
TC_Assert SLG_PilotKeys%("", 0.1, 0, 0, 0, 0, 0) = 0 And SLG_PilotKeys%("bogus", 0.1, 0, 5, 5, 0, 0) = 0, "7.01  no profile, or an unknown one: no keys"
fpY = SLG_PocketY!(0.3) : fpZ = SLG_PocketZ!(0.3)
fpK = SLG_PilotKeys%("clean", 0.3, 0, fpY + 4, fpZ, 0, 0)
fpOk = (fpK And 2) <> 0 And (fpK And 1) = 0
TC_Assert fpOk, "7.02  well above the zone: down"
fpK = SLG_PilotKeys%("average", 0.3, 0, fpY, fpZ - 4, 0, 0)
fpOk = (fpK And 8) <> 0 And (fpK And 4) = 0
TC_Assert fpOk, "7.03  well left of it: right"
fpK = SLG_PilotKeys%("sloppy", 0.3, 0, fpY, fpZ, 0, 0)
fpOk = (fpK And 1) <> 0 And (fpK And 4) <> 0
TC_Assert fpOk, "7.04  sloppy before its first loop steers away from the moon (up and left; the moon is down and right)"
fpK = SLG_PilotKeys%("sloppy", 0.3, 1, fpY, fpZ, 0, 0)
fpOk = (fpK And 1) = 0 And (fpK And 4) = 0
TC_Assert fpOk, "7.05  after it, at the zone's centre it does not"
TC_Assert PLAYER_PilotKeys%("bogus", 0, 5, 5) = 0, "7.06  open flight: an unknown profile holds nothing"
TC_Assert PLAYER_PilotKeys%("clean", 400, 2, -2) = (1 Or 4), "7.07  on a steering frame it steers toward the target (up and left)"
TC_Assert PLAYER_PilotKeys%("clean", 404, 2, -2) = 0 And PLAYER_PilotKeys%("average", 112, 2, -2) = 0 And PLAYER_PilotKeys%("sloppy", 75, 2, -2) = 0, "7.08  off its steering frames it holds nothing (clean 4 of 200, average 12 of 100, sloppy 15 of 60)"
TC_Assert PLAYER_PilotKeys%("sloppy", 14, 0.2, -0.5) = 4, "7.09  within 0.3 on an axis it leaves that axis alone"
Print ""

Print "=== " + LTrim$(Str$(tcPass + tcFail)) + " tests: " _
    + LTrim$(Str$(tcPass)) + " passed, " + LTrim$(Str$(tcFail)) + " failed ==="
If tcFail > 0 Then System 1 Else System 0
