' thruster_test.bas -- the engine voice of #402: demand smoothing, the rumble's de-zippering,
' its level at different device rates and under narration; the moon slingshot's voice (#356): silent
' when unasked, bounded, de-zippered, its own noise (no RNG stream moves), the crack, the engine's duck,
' the same level at 48000 and 96000 Hz.
'
' Build: ./tools/buildqb tests/thruster_test.bas
' Run:   ./tests/thruster_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/music.mus':'MUSICDATA'
$EMBED:'assets/sequence.txt':'SEQTXT'
$EMBED:'assets/config/thruster.ini':'THRINI'

Sub DBG_Print (dpMsg As String) : End Sub
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

Const SND_UI_LAST   = SND_UI_SPIN + SND_UI_SPIN_N - 1

Dim Shared spkSampleOut As Single
Sub SPK_Advance () : End Sub

'$INCLUDE:'../src/audio/snd.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/thruster_ini.bas'
'$INCLUDE:'../src/audio/music.bas'

Dim Shared ttPassed As Integer, ttFailed As Integer
Dim Shared ttPrev As Single

Sub TT_Assert (ttCond As Integer, ttName As String)
    If ttCond Then
        Print "PASS  " + ttName
        ttPassed = ttPassed + 1
    Else
        Print "FAIL  " + ttName
        ttFailed = ttFailed + 1
    End If
End Sub

Sub TT_Reset
    thrNoise = 12345 : thrSubPh = 0 : thrPh(0) = 0 : thrPh(1) = 0 : thrPh(2) = 0 : thrPh(3) = 0
    ttPrev = 0 : thrDemand = 0 : thrLevel = 0 : thrCoef = 0 : thrFreq = 0 : thrSpk = 0
    SND_ThrusterTimbre thrTimbre
    spkSampleOut = 0
End Sub

' Rumble samples for ttMs milliseconds; returns the rms, and the largest sample-to-sample step in ttStep.
Function TT_Run! (ttMs As Long, ttStep As Single)
    Dim ttI As Long, ttN As Long, ttS As Single, ttSum As Double
    ttN = CLng(ttMs * SAMPLE_RATE / 1000)
    ttStep = 0
    For ttI = 1 To ttN
        ttS = SND_RumbleNext!
        If Abs(ttS - ttPrev) > ttStep Then ttStep = Abs(ttS - ttPrev)
        ttPrev = ttS
        ttSum = ttSum + ttS * ttS
    Next ttI
    TT_Run! = CSng(Sqr(ttSum / ttN))
End Function

' The slingshot voice for ttMs milliseconds: its rms, and its largest sample in ttPk.
Function TT_SlgRun! (ttMs As Long, ttPk As Single)
    Dim ttI As Long, ttN As Long, ttS As Single, ttSum As Double
    ttN = CLng(ttMs * SAMPLE_RATE / 1000)
    ttPk = 0
    For ttI = 1 To ttN
        ttS = SND_SlgNext!
        If Abs(ttS) > ttPk Then ttPk = Abs(ttS)
        ttSum = ttSum + ttS * ttS
    Next ttI
    TT_SlgRun! = CSng(Sqr(ttSum / ttN))
End Function

Dim ttRun As Integer
Dim ttI As Integer, ttStepA As Single, ttStepB As Single, ttRms As Single, ttRmsLo As Single, ttRmsHi As Single
Dim ttD1 As Single, ttD2 As Single, ttFq As Single
Dim ttSlA As Single, ttSlB As Single, ttSlPk As Single, ttSlR As Long, ttSlT As Double, ttSlL As Single

Print "=== thruster_test ==="

' attack and release: demand climbs toward full thrust and eases back
TT_Reset
For ttI = 1 To 12 : SND_ThrusterFrame 1 : Next ttI
ttD1 = thrDemand
TT_Assert ttD1 > 0.6 And ttD1 < 1, "demand rises toward 1 within 200 ms of full thrust (" + Str$(ttD1) + ")"
For ttI = 1 To 12 : SND_ThrusterFrame 0 : Next ttI
ttD2 = thrDemand
TT_Assert ttD2 > 0.05 And ttD2 < ttD1, "demand falls back toward idle after the thrust stops (" + Str$(ttD2) + ")"
For ttI = 1 To 120 : SND_ThrusterFrame 1 : Next ttI
ttFq = sndEngineFreq
TT_Assert Abs(ttFq - thrHumPitchMax) < 1 And Abs(sndEngineAmp - thrHumAmpMax) < 0.005, "full demand: hum at the top pitch and level"
For ttI = 1 To 400 : SND_ThrusterFrame 0 : Next ttI
TT_Assert Abs(sndEngineFreq - thrHumPitchMin) < 1 And Abs(sndEngineAmp - thrHumAmpIdle) < 0.005, "released: hum back at idle pitch and level"

' rumble level follows demand
TT_Reset
For ttI = 1 To 200 : SND_ThrusterFrame 0 : Next ttI
ttRmsLo = TT_Run!(300, ttStepA)
For ttI = 1 To 200 : SND_ThrusterFrame 1 : Next ttI
ttRmsHi = TT_Run!(300, ttStepA)
TT_Assert ttRmsHi > ttRmsLo * 2 And ttRmsLo > 0.0005, "rumble is audible at idle and louder at full demand (" + Str$(ttRmsLo) + " -> " + Str$(ttRmsHi) + ")"
TT_Assert ttRmsHi < 0.2, "rumble stays well under full scale (" + Str$(ttRmsHi) + ")"

' quick taps: the largest step between samples stays near the steady-state step
TT_Reset
For ttI = 1 To 200 : SND_ThrusterFrame 1 : Next ttI
ttRms = TT_Run!(200, ttStepA)
For ttI = 1 To 30
    SND_ThrusterFrame 0 : ttRms = TT_Run!(16, ttStepB)
    If ttStepB > ttStepA Then ttStepA = ttStepB
    SND_ThrusterFrame 1 : ttRms = TT_Run!(16, ttStepB)
    If ttStepB > ttStepA Then ttStepA = ttStepB
Next ttI
TT_Assert ttStepA < 0.05, "30 stick taps in half a second: no sample step above 0.05 (" + Str$(ttStepA) + ")"

' every timbre: audible, bounded, level matches across device rates, and the same twice
Dim ttT As Integer, ttH1 As Double, ttH2 As Double, ttPk As Single
For ttT = 0 To THR_TIMBRES - 1
    thrTimbre = ttT
    ttH1 = 0
    For ttRun = 1 To 2
        AUD_SetRate 48000 : TT_Reset
        For ttI = 1 To 200 : SND_ThrusterFrame 1 : Next ttI
        ttRmsLo = TT_Run!(400, ttStepA)
        ttPk = ttStepA
        If ttRun = 1 Then ttH1 = ttRmsLo Else ttH2 = ttRmsLo
    Next ttRun
    TT_Assert ttH1 = ttH2, "timbre" + Str$(ttT) + ": two runs give the same samples"
    TT_Assert ttRmsLo > 0.01 And ttRmsLo < 0.2, "timbre" + Str$(ttT) + ": audible and under full scale at full demand (" + Str$(ttRmsLo) + ")"
    TT_Assert ttPk < 0.06, "timbre" + Str$(ttT) + ": no sample step above 0.06, so no crackle (" + Str$(ttPk) + ")"
    AUD_SetRate 96000 : TT_Reset
    For ttI = 1 To 200 : SND_ThrusterFrame 1 : Next ttI
    ttRmsHi = TT_Run!(400, ttStepA)
    TT_Assert ttRmsHi > ttRmsLo * 0.7 And ttRmsHi < ttRmsLo * 1.4, "timbre" + Str$(ttT) + ": level matches at 48000 and 96000 Hz (" + Str$(ttRmsLo) + " vs " + Str$(ttRmsHi) + ")"
Next ttT
AUD_SetRate 48000 : thrTimbre = 1

' device rate: the same level at 48000 and 96000 Hz
AUD_SetRate 48000 : TT_Reset
For ttI = 1 To 200 : SND_ThrusterFrame 1 : Next ttI
ttRmsLo = TT_Run!(500, ttStepA)
AUD_SetRate 96000 : TT_Reset
For ttI = 1 To 200 : SND_ThrusterFrame 1 : Next ttI
ttRmsHi = TT_Run!(500, ttStepA)
TT_Assert ttRmsHi > ttRmsLo * 0.8 And ttRmsHi < ttRmsLo * 1.25, "rumble level matches at 48000 and 96000 Hz (" + Str$(ttRmsLo) + " vs " + Str$(ttRmsHi) + ")"
AUD_SetRate 48000

' narration ducks the rumble
TT_Reset
For ttI = 1 To 200 : SND_ThrusterFrame 1 : Next ttI
ttRmsLo = TT_Run!(200, ttStepA)
spkSampleOut = 0.3
ttRmsHi = TT_Run!(200, ttStepA)
TT_Assert ttRmsHi < ttRmsLo * 0.6, "the rumble is ducked while narration speaks (" + Str$(ttRmsLo) + " -> " + Str$(ttRmsHi) + ")"

' thruster.ini rewrite (the --thruster-dev save) and the row table
Dim ttNl As String, ttSrc As String, ttOut As String, ttRow As Integer, ttGot As Single
Dim ttWant(0 To THR_ROWS - 1) As Single, ttStore As String
ttNl = Chr$(10)
thrAttackMs = 150 : thrReleaseMs = 90 : thrSpeedW = 0.4 : thrAccelW = 0.65
thrHumPitchMin = 60.5 : thrHumPitchMax = 410 : thrHumAmpIdle = 0.05 : thrHumAmpMax = 0.18
thrRumbleLevel = 0.45 : thrRumbleIdle = 0.15 : thrCutMin = 140.3 : thrCutMax = 880.7
thrDuck = 0.55 : thrSmoothMs = 9 : SND_ThrusterTimbre 2
ttSrc = "; header comment" + ttNl + "attack_ms=121" + ttNl + ttNl + "mystery=keep me" + ttNl + "; timbre note" + ttNl + "timbre=jet" + ttNl + "release_ms=120"
ttOut = THR_IniRewrite$(ttSrc)
TT_Assert InStr(ttOut, "; header comment" + ttNl + "attack_ms=150" + ttNl + ttNl + "mystery=keep me" + ttNl + "; timbre note" + ttNl + "timbre=saw" + ttNl + "release_ms=90" + ttNl) = 1, "ini rewrite: values replaced in place, comments, blank lines, unknown keys and order kept"
TT_Assert InStr(ttOut, "rumble_level=0.45" + ttNl) > 0 And InStr(ttOut, "smooth_ms=9" + ttNl) > 0 And InStr(ttOut, "cutoff_min=140.3" + ttNl) > 0, "ini rewrite: a tunable missing from the file is appended"
TT_Assert Right$(Left$(ttOut, InStr(ttOut, "rumble_level") - 1), 1) = ttNl, "ini rewrite: an appended key starts on its own line when the file had no final newline"
TT_Assert THR_IniRewrite$(ttOut) = ttOut, "ini rewrite: a second save of the same values changes nothing"
ttOut = THR_IniRewrite$("attack_ms=1" + Chr$(13) + ttNl + "  hum_amp_max = 9" + Chr$(13) + ttNl)
TT_Assert Left$(ttOut, 15) = "attack_ms=150" + Chr$(13) + ttNl, "ini rewrite: CRLF line endings kept"
TT_Assert InStr(ttOut, "  hum_amp_max =0.18" + Chr$(13) + ttNl) > 0, "ini rewrite: only the text after = is replaced"
TT_Assert Left$(THR_IniRewrite$(""), 13) = "rumble_level=" And InStr(THR_IniRewrite$(""), "smooth_ms=9" + ttNl) > 0, "ini rewrite: an empty file gets every key"

' save -> parse -> THR_Load restores every row, for the real shipped file as the base
ttSrc = _EMBEDDED$("THRINI")
TT_Assert Len(ttSrc) > 0, "assets/config/thruster.ini is embedded"
For ttRow = 0 To THR_ROWS - 1 : ttWant(ttRow) = THR_Get!(ttRow) : Next ttRow
ttOut = THR_IniRewrite$(ttSrc)
thrAttackMs = 1 : thrReleaseMs = 1 : thrSpeedW = 0 : thrAccelW = 0 : thrHumPitchMin = 1 : thrHumPitchMax = 1
thrHumAmpIdle = 0 : thrHumAmpMax = 0 : thrRumbleLevel = 0 : thrRumbleIdle = 0 : thrCutMin = 1 : thrCutMax = 1
thrDuck = 0 : thrSmoothMs = 1 : SND_ThrusterTimbre 0
ttStore = CFG_Parse$(ttOut)
THR_Load ttStore
For ttRow = 0 To THR_ROWS - 1
    ttGot = THR_Get!(ttRow)
    TT_Assert ttGot = ttWant(ttRow), "ini round trip: " + THR_RowKey$(ttRow) + " = " + THR_ValueText$(ttRow)
Next ttRow
TT_Assert CFG_Count%(ttStore) = THR_ROWS, "ini round trip: the shipped file holds exactly the tunables"

' nudges: step, clamp, order of the low and high ends, and the timbre wrapping both ways
thrCutMin = 100 : thrCutMax = 100.5
THR_Nudge 1, 1
TT_Assert thrCutMin = 100.5, "nudge: CO min stops at CO max (" + Str$(thrCutMin) + ")"
thrCutMin = 100 : thrCutMax = 100
THR_Nudge 2, -1
TT_Assert thrCutMax = 100, "nudge: CO max cannot go under CO min"
thrCutMin = 100 : THR_Nudge 1, 1
TT_Assert thrCutMin = 100 And thrCutMax = 100, "nudge: CO min up is blocked at CO max"
thrCutMax = 900 : thrCutMin = 100 : THR_Nudge 2, 1
TT_Assert thrCutMax = 954 And thrCutMin = 100, "nudge: CO max moves by 6 percent on its own (" + Str$(thrCutMax) + ")"
thrHumPitchMin = 70 : thrHumPitchMax = 75 : THR_Nudge 3, 1 : THR_Nudge 3, 1
TT_Assert thrHumPitchMin = 75, "nudge: HP min stops at HP max (" + Str$(thrHumPitchMin) + ")"
THR_Nudge 4, -1
TT_Assert thrHumPitchMax = 75, "nudge: HP max cannot go under HP min"
thrHumPitchMin = 10 : THR_Nudge 3, -1
TT_Assert thrHumPitchMin = 10, "nudge: HP min stops at 10 Hz"
thrSpeedW = 0.95 : THR_Nudge 8, 1 : THR_Nudge 8, 1
TT_Assert thrSpeedW = 1, "nudge: speed_weight stops at 1"
thrRumbleLevel = 0.3 : THR_Nudge 0, 1 : THR_Nudge 0, 1 : THR_Nudge 0, 1
TT_Assert thrRumbleLevel = 0.45 And THR_ValueText$(0) = "0.45", "nudge: RL steps cleanly (" + THR_ValueText$(0) + ")"
SND_ThrusterTimbre 0 : THR_Nudge THR_ROW_TIMBRE, -1
TT_Assert thrTimbre = THR_TIMBRES - 1 And THR_ValueText$(THR_ROW_TIMBRE) = "saw", "nudge: timbre wraps down to saw"
THR_Nudge THR_ROW_TIMBRE, 1
TT_Assert thrTimbre = 0 And THR_ValueText$(THR_ROW_TIMBRE) = "brn", "nudge: timbre wraps up to brn"
thrSmoothMs = 1 : THR_Nudge 14, -1
TT_Assert thrSmoothMs = 1, "nudge: smooth_ms stops at 1"

' --thruster-dev A/B: the candidate and the saved set, switching, nudging, save and reload
Dim ttSaved(0 To THR_ROWS - 1) As Single, ttCand(0 To THR_ROWS - 1) As Single, ttOk As Integer
ttSrc = _EMBEDDED$("THRINI")
THR_Load CFG_Parse$(ttSrc)
THR_ABMark
TT_Assert thrAB = 0, "A/B: after a load the candidate plays"
For ttRow = 0 To THR_ROWS - 1 : ttSaved(ttRow) = THR_Get!(ttRow) : Next ttRow
TT_Assert THR_ABNudge%(0, 1) = 0 And THR_ABNudge%(0, 1) = 0 And THR_ABNudge%(THR_ROW_TIMBRE, 1) = 0 And THR_ABNudge%(14, -1) = 0, "A/B: nudges on the candidate do not switch"
For ttRow = 0 To THR_ROWS - 1 : ttCand(ttRow) = THR_Get!(ttRow) : Next ttRow
TT_Assert ttCand(0) <> ttSaved(0) And ttCand(THR_ROW_TIMBRE) <> ttSaved(THR_ROW_TIMBRE) And ttCand(14) <> ttSaved(14), "A/B: the nudges changed the live values"
TT_Assert THR_RowChanged%(0) And THR_RowChanged%(THR_ROW_TIMBRE) And THR_RowChanged%(14) And THR_RowChanged%(1) = 0, "A/B: * marks exactly the nudged rows"
THR_ABToggle
ttOk = (thrAB <> 0)
For ttRow = 0 To THR_ROWS - 1
    If THR_Get!(ttRow) <> ttSaved(ttRow) Then ttOk = 0
Next ttRow
TT_Assert ttOk, "A/B: toggling plays the saved set in every row"
TT_Assert THR_RowChanged%(0) And THR_RowChanged%(1) = 0, "A/B: with SAVED playing the * still marks the candidate's changes"
TT_Assert THR_CandGet!(0) = ttCand(0), "A/B: the candidate is kept while SAVED plays"
For ttI = 1 To 9 : THR_ABToggle : Next ttI
ttOk = (thrAB = 0)
For ttRow = 0 To THR_ROWS - 1
    If THR_Get!(ttRow) <> ttCand(ttRow) Then ttOk = 0
    If thrSaved(ttRow) <> ttSaved(ttRow) Then ttOk = 0
Next ttRow
TT_Assert ttOk, "A/B: ten switches end on the candidate with both sets unchanged"
THR_ABToggle
ttOk = THR_ABNudge%(0, 1)
TT_Assert ttOk = -1 And thrAB = 0, "A/B: a nudge while SAVED plays switches back to the candidate"
TT_Assert thrRumbleLevel = THR_Round!(ttCand(0) + 0.05, 2) And thrSaved(0) = ttSaved(0), "A/B: that nudge moves the candidate on from its tweak, the saved set is untouched (" + Str$(thrRumbleLevel) + ")"
ttCand(0) = thrRumbleLevel
THR_ABToggle
ttOut = THR_ABSaveText$(ttSrc)
THR_ABMark
TT_Assert thrAB = 0, "A/B: saving while SAVED plays switches back to the candidate"
ttStore = CFG_Parse$(ttOut)
TT_Assert Val(CFG_Get$(ttStore, "rumble_level")) = ttCand(0) And CFG_Get$(ttStore, "timbre") = THR_ValueText$(THR_ROW_TIMBRE), "A/B: the save writes the candidate, not the saved set"
ttOk = -1
For ttRow = 0 To THR_ROWS - 1
    If THR_RowChanged%(ttRow) Then ttOk = 0
    If thrSaved(ttRow) <> ttCand(ttRow) Then ttOk = 0
Next ttRow
TT_Assert ttOk, "A/B: after a save the candidate is the saved set and no row is marked"
THR_ABToggle
TT_Assert thrRumbleLevel = ttCand(0) And thrAB <> 0, "A/B: after a save SAVED sounds like the candidate"
THR_ABToggle
ttOk = THR_ABNudge%(0, 1) : THR_ABToggle
THR_Load CFG_Parse$(ttSrc)
THR_ABMark
ttOk = (thrAB = 0)
For ttRow = 0 To THR_ROWS - 1
    If THR_Get!(ttRow) <> ttSaved(ttRow) Or THR_RowChanged%(ttRow) Then ttOk = 0
Next ttRow
TT_Assert ttOk, "A/B: a reload while SAVED plays makes the file both sets, the candidate plays"

' the readout's names and help fit the 40-column 8x8 font
ttOk = -1
For ttRow = -1 To THR_ROWS - 1
    If Len(THR_RowName$(ttRow)) = 0 Or Len(THR_RowHelp$(ttRow)) = 0 Then ttOk = 0
    If Len(THR_RowHelp$(ttRow)) > THR_HELP_MAX Or 8 + Len(THR_RowName$(ttRow)) > 39 Then ttOk = 0 : Print "  too long: row" + Str$(ttRow)
Next ttRow
TT_Assert ttOk, "readout: every row has a name and help that fit 40 columns"


' the moon slingshot's voice (#356)
TT_Reset
SND_SlgStop
ttSlR = rngState(RNG_AUDIO) : ttSlT = thrNoise
TT_Assert TT_SlgRun!(100, ttSlPk) = 0 And ttSlPk = 0, "slingshot voice: silent with nothing asked of it"
SND_SlgFrame 0.55, 1900, 0.7, 0.45, 0.6, 35, 0.5
ttSlA = TT_SlgRun!(300, ttSlPk)
TT_Assert ttSlA > 0.02 And ttSlPk < 1, "slingshot voice: wind and roar at full are heard and stay in range (rms" + Str$(ttSlA) + ", peak" + Str$(ttSlPk) + ")"
TT_Assert rngState(RNG_AUDIO) = ttSlR And thrNoise = ttSlT, "slingshot voice: its own noise, no RNG stream or the engine's noise moves"
SND_SlgFrame 0.55, 220, 0, 0, 0, 35, 0
ttSlL = TT_SlgRun!(300, ttSlPk)
SND_SlgFrame 0.55, 1900, 0, 0, 0, 35, 0
ttSlB = TT_SlgRun!(300, ttSlPk)
TT_Assert ttSlL > ttSlB * 0.4 And ttSlL < ttSlB * 2.5, "slingshot voice: a dark wind about as loud as a bright one (rms" + Str$(ttSlL) + " vs" + Str$(ttSlB) + ")"
SND_SlgFrame 0, 1900, 0, 0, 0, 35, 0
ttSlA = TT_SlgRun!(400, ttSlPk)
ttSlA = TT_SlgRun!(50, ttSlPk)
TT_Assert ttSlA < 0.0005 And slwWind = 0, "slingshot voice: eases out to silence when asked for none"
SND_SlgStop
SND_SlgCrack 0.9
ttSlA = TT_SlgRun!(100, ttSlPk)
TT_Assert ttSlA > 0.03 And ttSlPk < 1, "slingshot voice: the release crack (rms" + Str$(ttSlA) + ", peak" + Str$(ttSlPk) + ")"
ttSlA = TT_SlgRun!(900, ttSlPk)
TT_Assert slwCrackPos = -1 And TT_SlgRun!(20, ttSlPk) = 0, "slingshot voice: the crack ends, then silence"
SND_SlgFrame 0, 1900, 0, 0, 0, 35, 0
For ttI = 1 To 200 : SND_ThrusterFrame 1 : Next ttI
ttD1 = thrLevelT
SND_SlgFrame 0.5, 1900, 0, 0, 0, 35, 0.5
SND_ThrusterFrame 1
TT_Assert Abs(thrLevelT - ttD1 * 0.5) < 0.0001, "slingshot voice: the engine ducks under it by the share asked"
SND_SlgStop
SND_ThrusterFrame 1
TT_Assert Abs(thrLevelT - ttD1) < 0.0001, "slingshot voice: stopped, the engine is back to full"
AUD_SetRate 48000 : SND_SlgStop : slwNoise = 424242
SND_SlgFrame 0.4, 1000, 0.55, 0.45, 0.6, 35, 0
ttSlA = TT_SlgRun!(100, ttSlPk) : ttSlA = TT_SlgRun!(400, ttSlPk)
AUD_SetRate 96000 : SND_SlgStop : slwNoise = 424242
SND_SlgFrame 0.4, 1000, 0.55, 0.45, 0.6, 35, 0
ttSlB = TT_SlgRun!(100, ttSlPk) : ttSlB = TT_SlgRun!(400, ttSlPk)
TT_Assert ttSlB > ttSlA * 0.75 And ttSlB < ttSlA * 1.33, "slingshot voice: the same level at 48000 and 96000 Hz (" + Str$(ttSlA) + " vs" + Str$(ttSlB) + ")"
AUD_SetRate 48000 : SND_SlgStop
Print
Print Str$(ttPassed) + " passed," + Str$(ttFailed) + " failed"
If ttFailed > 0 Then System 1
System 0
