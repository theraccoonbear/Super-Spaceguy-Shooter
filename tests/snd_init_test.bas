' snd_init_test.bas — verify SND_*_LEN constants fit in Integer and SND_Init runs clean
'
' Regression guard for the Integer overflow bug where SND_WHOOSH_LEN = 44100
' caused "Illegal function call" and "Subscript out of range" at runtime because
' the loop counter (was As Integer, max 32767) and sndWhooshPos (As Integer) both
' overflow when the length exceeds 32767.
'
' Build: ./tools/buildqb tests/snd_init_test.bas
' Run:   ./tests/snd_init_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/music.mus':'MUSICDATA'
$EMBED:'assets/sequence.txt':'SEQTXT'
$EMBED:'assets/config/upgrades.ini':'UPGINI'

Sub DBG_Print (dpMsg As String) : End Sub
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

' UI sound ids (dims.bas in the game)
Const SND_UI_LAST   = SND_UI_SPIN + SND_UI_SPIN_N - 1

' music.bas's mixer reads these (dims.bas / speech.bas in the game)
Dim Shared spkSampleOut As Single
Sub SPK_Advance () : End Sub

'$INCLUDE:'../src/audio/snd.bas'
'$INCLUDE:'../src/audio/music.bas'

Dim Shared stPassed As Integer, stFailed As Integer

Sub ST_Assert(condition As Integer, testName As String)
    If condition Then
        Print "PASS  " + testName
        stPassed = stPassed + 1
    Else
        Print "FAIL  " + testName
        stFailed = stFailed + 1
    End If
End Sub

Function ST_CueIdx% (stCIn As String)
    Dim stCIi As Integer
    ST_CueIdx% = -1
    For stCIi = 0 To musCueCnt - 1
        If musCueN$(stCIi) = stCIn Then ST_CueIdx% = stCIi
    Next stCIi
End Function

' Lines of a text asset whose first token is stCDdir (case-insensitive).
Function ST_CountDirective% (stCDdat As String, stCDdir As String)
    Dim stCDrest As String, stCDln As String, stCDp As Integer, stCDn As Integer
    stCDrest = stCDdat
    Do While Len(stCDrest) > 0
        stCDp = InStr(stCDrest, Chr$(10))
        If stCDp > 0 Then stCDln = Left$(stCDrest, stCDp - 1) : stCDrest = Mid$(stCDrest, stCDp + 1) Else stCDln = stCDrest : stCDrest = ""
        stCDln = UCase$(LTrim$(RTrim$(stCDln))) + " "
        If Left$(stCDln, Len(stCDdir) + 1) = UCase$(stCDdir) + " " Then stCDn = stCDn + 1
    Loop
    ST_CountDirective% = stCDn
End Function

' Renders stCRsec seconds of a cue through the real mixer (music only, before volMusic)
' and returns its RMS, skipping the first 2 s while the pads fade in.
Function ST_CueRms! (stCRn As String, stCRsec As Single, stCRpeak As Single)
    Dim stCRk As Long, stCRs As Single, stCRsum As Double, stCRcnt As Long
    MUS_Reset
    MUS_SetCue stCRn
    stCRpeak = 0
    For stCRk = 0 To CLng(stCRsec * SAMPLE_RATE) - 1
        stCRs = MUS_MusicSample!
        If stCRk >= 2 * SAMPLE_RATE Then
            stCRsum = stCRsum + CDbl(stCRs) * stCRs : stCRcnt = stCRcnt + 1
            If Abs(stCRs) > stCRpeak Then stCRpeak = Abs(stCRs)
        End If
    Next stCRk
    ST_CueRms! = Sqr(stCRsum / stCRcnt)
End Function

Print "=== snd_init_test ==="
Print ""

' All *Pos playback counters are Dim As Integer (max 32767).
' No SND_*_LEN may exceed that or the counter overflows at runtime.
Const SND_INT_MAX = 32767

Print "--- buffer lengths fit in Integer ---"
ST_Assert SND_SHOOT_LEN  <= SND_INT_MAX, "SND_SHOOT_LEN <= 32767"
ST_Assert SND_BOOM_LEN   <= SND_INT_MAX, "SND_BOOM_LEN <= 32767"
ST_Assert SND_HIT_LEN    <= SND_INT_MAX, "SND_HIT_LEN <= 32767"
ST_Assert SND_PUP_LEN    <= SND_INT_MAX, "SND_PUP_LEN <= 32767"
ST_Assert SND_WHOOSH_LEN <= SND_INT_MAX, "SND_WHOOSH_LEN <= 32767"
ST_Assert SND_KICK_LEN   <= SND_INT_MAX, "SND_KICK_LEN <= 32767"
ST_Assert SND_SNARE_LEN  <= SND_INT_MAX, "SND_SNARE_LEN <= 32767"
ST_Assert SND_HIHAT_LEN  <= SND_INT_MAX, "SND_HIHAT_LEN <= 32767"
ST_Assert SND_TOM_LEN    <= SND_INT_MAX, "SND_TOM_LEN <= 32767"
ST_Assert SND_CRASH_LEN  <= SND_INT_MAX, "SND_CRASH_LEN <= 32767"
ST_Assert SND_OHAT_LEN   <= SND_INT_MAX, "SND_OHAT_LEN <= 32767"
ST_Assert SND_DEATH_LEN  <= SND_INT_MAX, "SND_DEATH_LEN <= 32767"

Print ""
Print "--- SND_Init runs without runtime error ---"

' Wrap SND_Init in an error handler so a runtime error (Integer overflow,
' illegal function call from negative fractional exponent, subscript out of
' range, etc.) is caught and reported as a test failure instead of silently
' continuing or crashing the process with a non-zero exit.
Dim sndTRtErr As Integer
ON ERROR GOTO sndTErrHandler
SND_Init
GOTO sndTAfterInit
sndTErrHandler:
    sndTRtErr = -1
    RESUME NEXT
sndTAfterInit:
ON ERROR GOTO SSS_FailFast

ST_Assert sndTRtErr = 0, "SND_Init completed without runtime error"

' Playback positions must remain at their sentinel -1 after init; only
' SND_Whoosh() / SND_Shoot() etc. arm them by setting to 0.
ST_Assert sndWhooshPos   = -1, "sndWhooshPos = -1 after SND_Init (not armed)"
ST_Assert sndWhooshMdPos = -1, "sndWhooshMdPos = -1 after SND_Init"
ST_Assert sndWhooshLgPos = -1, "sndWhooshLgPos = -1 after SND_Init"
ST_Assert sndShootPos    = -1, "sndShootPos = -1 after SND_Init"
ST_Assert sndDeathPos    = -1, "sndDeathPos = -1 after SND_Init"

' Verify array is accessible at both bounds; a subscript error here means the
' buffer was declared with the wrong size constant.
Dim sndTFirst As Single, sndTLast As Single
ON ERROR GOTO sndTBoundsErr
sndTFirst = sndWhoosh(0)
sndTLast  = sndWhoosh(SND_WHOOSH_LEN - 1)
GOTO sndTAfterBounds
sndTBoundsErr:
    sndTFirst = 0 : sndTLast = 0 : sndTRtErr = -1 : RESUME NEXT
sndTAfterBounds:
ON ERROR GOTO SSS_FailFast
ST_Assert sndTRtErr = 0, "sndWhoosh index 0 and SND_WHOOSH_LEN-1 are valid"

' ── UI one-shots (#268, #266): the dock's cursor tick, its "can't" buzz, the power-up chime and the callsign sounds
' (dock purchase, Settings' SFX slider) must start and end at 0, with no DC left at the
' end, and a retrigger must not step the waveform (the click / hiss the dock had).
Print ""
Print "--- UI one-shots end cleanly (#268) ---"
Dim sndTId As Integer, sndTLen As Long, sndTK As Long, sndTEdge As Single, sndTDC As Single
For sndTId = SND_UI_MOVE To SND_UI_LAST
    sndTLen = SND_UiLen&(sndTId)
    sndTEdge = 0 : sndTDC = 0
    For sndTK = 0 To 2
        If Abs(SND_UiSample!(sndTId, sndTK)) > sndTEdge Then sndTEdge = Abs(SND_UiSample!(sndTId, sndTK))
        If Abs(SND_UiSample!(sndTId, sndTLen - 1 - sndTK)) > sndTEdge Then sndTEdge = Abs(SND_UiSample!(sndTId, sndTLen - 1 - sndTK))
    Next sndTK
    For sndTK = sndTLen - 64 To sndTLen - 1 : sndTDC = sndTDC + SND_UiSample!(sndTId, sndTK) : Next sndTK
    ST_Assert sndTEdge < 0.01, "UI sound" + Str$(sndTId) + ": first and last 3 samples within 0.01 of zero (max" + Str$(sndTEdge) + ")"
    ST_Assert Abs(sndTDC / 64) < 0.005, "UI sound" + Str$(sndTId) + ": no DC offset over the last 64 samples"
Next sndTId
ST_Assert SND_UiSample!(SND_UI_PUP, SND_PUP_LEN - 1) = 0, "power-up chime's last sample is exactly 0"

' the callsign sounds (#266): type click, delete / back blip, color shimmer, spinner ticks
Dim sndTPk As Single, sndTZc As Long, sndTZcPrev As Long, sndTRise As Integer, sndTZcA As Long
sndTRise = -1 : sndTZcPrev = 0
For sndTId = SND_UI_TYPE To SND_UI_LAST
    sndTLen = SND_UiLen&(sndTId)
    sndTPk = 0 : sndTZc = 0
    For sndTK = 0 To sndTLen - 1
        If Abs(SND_UiSample!(sndTId, sndTK)) > sndTPk Then sndTPk = Abs(SND_UiSample!(sndTId, sndTK))
        If sndTK > 0 Then
            If (SND_UiSample!(sndTId, sndTK) >= 0) <> (SND_UiSample!(sndTId, sndTK - 1) >= 0) Then sndTZc = sndTZc + 1
        End If
    Next sndTK
    ST_Assert sndTLen > 0 And SND_UiSample!(sndTId, 0) = 0 And SND_UiSample!(sndTId, sndTLen - 1) = 0, "UI sound" + Str$(sndTId) + ": first and last samples exactly 0"
    ST_Assert sndTPk > 0.05 And sndTPk < 0.5, "UI sound" + Str$(sndTId) + ": audible, not loud (peak" + Str$(sndTPk) + ")"
    If sndTId > SND_UI_SPIN And sndTZc < sndTZcPrev Then sndTRise = 0
    If sndTId = SND_UI_SPIN Then sndTZcA = sndTZc
    sndTZcPrev = sndTZc
Next sndTId
ST_Assert sndTRise And sndTZc > sndTZcA * 1.5, "spinner ticks rise in pitch through the set (zero crossings" + Str$(sndTZcA) + " ->" + Str$(sndTZc) + ", never falling)"
ST_Assert SND_UiLen&(SND_UI_SPIN) < SAMPLE_RATE * 5 / 60, "a spinner tick ends before the next at the 12/s hold-repeat (5 frames)"

' worst step between consecutive output samples, retriggering each sound mid-play at
' varying phases, against the sound's own steepest step played once
Dim sndTStep As Single, sndTPrev As Single, sndTCur As Single, sndTN As Integer, sndTBase As Single
For sndTId = SND_UI_MOVE To SND_UI_LAST
    ' baseline: the sound's own steepest step, played once
    sndUiCurPos = -1 : sndUiOldPos = -1 : sndTPrev = 0 : sndTBase = 0
    SND_UiPlay sndTId
    For sndTK = 0 To SND_UiLen&(sndTId) + 10
        sndTCur = SND_UiNext!
        If Abs(sndTCur - sndTPrev) > sndTBase Then sndTBase = Abs(sndTCur - sndTPrev)
        sndTPrev = sndTCur
    Next sndTK
    ' retriggered every frame, and every 10 ms (faster than any key), at every phase
    sndUiCurPos = -1 : sndUiOldPos = -1 : sndTPrev = 0 : sndTStep = 0
    For sndTN = 1 To 12
        SND_UiPlay sndTId
        For sndTK = 1 To 441 + sndTN * 29
            sndTCur = SND_UiNext!
            If Abs(sndTCur - sndTPrev) > sndTStep Then sndTStep = Abs(sndTCur - sndTPrev)
            sndTPrev = sndTCur
        Next sndTK
    Next sndTN
    ST_Assert sndTStep <= sndTBase * 1.5 + 0.01, "UI sound" + Str$(sndTId) + ": retriggering mid-sound adds no step (worst" + Str$(sndTStep) + " vs own" + Str$(sndTBase) + ")"
    ST_Assert sndUiCurPos >= 0 Or sndUiOldPos = -1, "UI sound" + Str$(sndTId) + ": the replaced voice is gone after its fade"
Next sndTId
' and a hard restart would have failed: the sound's level mid-way is far above that bound
Dim sndTPeak As Single
For sndTK = 0 To SND_UIMOVE_LEN - 1
    If Abs(sndUiMove(sndTK)) > sndTPeak Then sndTPeak = Abs(sndUiMove(sndTK))
Next sndTK
ST_Assert sndTPeak > 0.15, "the check means something: a hard cut at the tick's peak would step by" + Str$(sndTPeak)

' ── shield deflection tink (#492): every blocked shot tinks, so it must be short, quiet, vary in
' pitch in a fixed order, and a retrigger must not click ──
Print ""
Print "--- shield deflection tink (#492) ---"
' the fastest fire interval: the lowest RAPID FIRE cooldown in upgrades.ini, counted in frames as
' PLAYER_Fire spends it (fireTimer drops FIRE_TICK a frame)
Dim stUpRest As String, stUpLn As String, stUpP As Integer, stUpMin As Single, stUpV As Single, stFireFr As Integer
stUpRest = _EMBEDDED$("UPGINI") : stUpMin = 1E9
Do While Len(stUpRest) > 0
    stUpP = InStr(stUpRest, Chr$(10))
    If stUpP > 0 Then stUpLn = Left$(stUpRest, stUpP - 1) : stUpRest = Mid$(stUpRest, stUpP + 1) Else stUpLn = stUpRest : stUpRest = ""
    If Left$(stUpLn, 10) = "upg_rapid=" Then
        stUpLn = Mid$(stUpLn, _InStrRev(stUpLn, "|") + 1) + ","
        Do While InStr(stUpLn, ",") > 0
            stUpV = Val(Left$(stUpLn, InStr(stUpLn, ",") - 1))
            If stUpV > 0 And stUpV < stUpMin Then stUpMin = stUpV
            stUpLn = Mid$(stUpLn, InStr(stUpLn, ",") + 1)
        Loop
    End If
Loop
stFireFr = Int(stUpMin / FIRE_TICK + 0.0001)
ST_Assert stUpMin < 1E9 And stFireFr >= 1, "upgrades.ini gives the fastest fire cooldown (" + LTrim$(Str$(stUpMin)) + " =" + Str$(stFireFr) + " frames)"
ST_Assert SND_TINK_LEN < SAMPLE_RATE * stFireFr / 60, "a tink (" + LTrim$(Str$(SND_TINK_LEN)) + " samples) ends before the next volley at the fastest fire rate (" + LTrim$(Str$(SAMPLE_RATE * stFireFr \ 60)) + ")"

' level: quieter than the shot itself, and every variant starts and ends at exactly 0
Dim stTkV As Integer, stTkPk As Single, stTkShPk As Single, stTkEdge As Integer, stTkZc(0 To SND_TINK_N - 1) As Long
stTkEdge = -1
For stTkV = 0 To SND_TINK_N - 1
    If sndTink(stTkV, 0) <> 0 Or sndTink(stTkV, SND_TINK_LEN - 1) <> 0 Then stTkEdge = 0
    For sndTK = 0 To SND_TINK_LEN - 1
        If Abs(sndTink(stTkV, sndTK)) > stTkPk Then stTkPk = Abs(sndTink(stTkV, sndTK))
        If sndTK > 0 Then
            If (sndTink(stTkV, sndTK) >= 0) <> (sndTink(stTkV, sndTK - 1) >= 0) Then stTkZc(stTkV) = stTkZc(stTkV) + 1
        End If
    Next sndTK
Next stTkV
For sndTK = 0 To SND_SHOOT_LEN - 1
    If Abs(sndShoot(sndTK)) > stTkShPk Then stTkShPk = Abs(sndShoot(sndTK))
Next sndTK
ST_Assert stTkEdge, "every tink variant's first and last samples are exactly 0"
ST_Assert stTkPk > 0.05 And stTkPk < stTkShPk, "tink is audible but quieter than the shot (peak" + Str$(stTkPk) + " vs shot" + Str$(stTkShPk) + ")"

' pitch: the variants rise, each within 2 semitones of the centre one, and the outer two differ by over a semitone
Dim stTkRise As Integer, stTkR As Single, stTkIn As Integer
stTkRise = -1 : stTkIn = -1
For stTkV = 0 To SND_TINK_N - 1
    If stTkV > 0 Then
        If stTkZc(stTkV) <= stTkZc(stTkV - 1) Then stTkRise = 0
    End If
    stTkR = stTkZc(stTkV) / stTkZc(SND_TINK_N \ 2)
    If stTkR < 2 ^ (-2 / 12) Or stTkR > 2 ^ (2 / 12) Then stTkIn = 0
    Print "      variant" + Str$(stTkV) + ":" + Str$(stTkZc(stTkV)) + " zero crossings, x" + Str$(stTkR) + " the centre's"
Next stTkV
ST_Assert stTkRise, "tink variants rise in pitch"
ST_Assert stTkIn, "every tink variant is within 2 semitones of the centre"
ST_Assert stTkZc(SND_TINK_N - 1) / stTkZc(0) > 2 ^ (1 / 12), "the outer variants differ by more than a semitone"

' selection: a fixed function of the tink count, in range, every variant once per SND_TINK_N tinks,
' never the same twice running
Dim stTkN As Long, stTkSeen As Integer, stTkOk As Integer, stTkPrevV As Integer, stTkBadRun As Integer
stTkOk = -1 : stTkPrevV = -1
For stTkN = 0 To 199
    stTkV = SND_TinkVariant%(stTkN)
    If stTkV < 0 Or stTkV >= SND_TINK_N Or stTkV <> SND_TinkVariant%(stTkN) Then stTkOk = 0
    If stTkV = stTkPrevV Then stTkBadRun = -1
    stTkPrevV = stTkV
    If stTkN Mod SND_TINK_N = 0 Then stTkSeen = 0
    stTkSeen = stTkSeen Or 2 ^ stTkV
    If stTkN Mod SND_TINK_N = SND_TINK_N - 1 And stTkSeen <> 2 ^ SND_TINK_N - 1 Then stTkOk = 0
Next stTkN
ST_Assert stTkOk, "variant choice is deterministic, in 0.." + LTrim$(Str$(SND_TINK_N - 1)) + ", each once per" + Str$(SND_TINK_N) + " tinks"
ST_Assert stTkBadRun = 0, "no variant plays twice in a row"
Dim stTkCnt0 As Long
sndTinkPos = -1 : sndTinkOldPos = -1 : stTkCnt0 = sndTinkCount
SND_Tink
ST_Assert sndTinkCur = SND_TinkVariant%(stTkCnt0) And sndTinkCount = stTkCnt0 + 1 And sndTinkPos = 0, "SND_Tink plays the counter's variant and advances the counter"

' several shots blocked in one frame make one tink: no second voice, no doubled level
SND_Tink : SND_Tink
ST_Assert sndTinkOldPos = -1 And sndTinkPos = 0, "tinks before the mixer runs replace each other (one voice, no stacking)"

' a retrigger mid-tink at any phase adds no step beyond the tink's own steepest; a hard cut would
sndTinkPos = -1 : sndTinkOldPos = -1 : sndTPrev = 0 : sndTBase = 0
SND_Tink
For sndTK = 0 To SND_TINK_LEN + 10
    sndTCur = SND_TinkNext!
    If Abs(sndTCur - sndTPrev) > sndTBase Then sndTBase = Abs(sndTCur - sndTPrev)
    sndTPrev = sndTCur
Next sndTK
ST_Assert sndTinkPos = -1 And sndTinkOldPos = -1 And sndTCur = 0, "a tink plays out to silence"
sndTPrev = 0 : sndTStep = 0
For sndTN = 1 To 16
    SND_Tink
    For sndTK = 1 To 37 + sndTN * 53
        sndTCur = SND_TinkNext!
        If Abs(sndTCur - sndTPrev) > sndTStep Then sndTStep = Abs(sndTCur - sndTPrev)
        sndTPrev = sndTCur
    Next sndTK
Next sndTN
ST_Assert sndTStep <= sndTBase * 1.5 + 0.01, "retriggering mid-tink adds no step (worst" + Str$(sndTStep) + " vs own" + Str$(sndTBase) + ")"
ST_Assert stTkPk > sndTBase * 1.5 + 0.01, "the check means something: a hard cut at the tink's peak would step by" + Str$(stTkPk)

' a 3-shot volley's bullets blocked on consecutive frames (the angled side shots can land a frame
' apart): each frame tinks, three blocked in one frame still make one, and no retrigger clicks
sndTinkPos = -1 : sndTinkOldPos = -1 : sndTPrev = 0 : sndTStep = 0 : stTkCnt0 = sndTinkCount
Dim stTkF As Integer, stTkFrameOk As Integer
stTkFrameOk = -1
For stTkF = 1 To 4
    SND_Tink : SND_Tink : SND_Tink
    If sndTinkPos <> 0 Then stTkFrameOk = 0
    If stTkF > 1 And sndTinkOldPos < 0 Then stTkFrameOk = 0   ' the previous frame's tink is fading, not cut
    For sndTK = 1 To SAMPLE_RATE \ 60
        sndTCur = SND_TinkNext!
        If Abs(sndTCur - sndTPrev) > sndTStep Then sndTStep = Abs(sndTCur - sndTPrev)
        sndTPrev = sndTCur
    Next sndTK
Next stTkF
ST_Assert stTkFrameOk And sndTinkCount = stTkCnt0 + 12, "3 blocked shots a frame for 4 frames: every hit counted, one tink voice a frame, the last frame's fading out"
ST_Assert sndTStep <= sndTBase * 1.5 + 0.01, "a tink on each of 4 consecutive frames adds no step (worst" + Str$(sndTStep) + " vs own" + Str$(sndTBase) + ")"
sndTinkPos = -1 : sndTinkOldPos = -1

' ── power-up pickup chime (#510): one per kind on the UI voice; it must start and end at exactly 0,
' be audible but under the explosion, rise note by note, differ by kind and not click on a retrigger ──
Print ""
Print "--- power-up pickup chime (#510) ---"
Dim stChK As Integer, stChN As Integer, stChEdge As Integer, stChPk As Single, stChBoomPk As Single, stChRise As Integer
Dim stChZc(0 To 3) As Long, stChSeg As Long, stChAt As Long, stChKinds As Integer
stChEdge = -1 : stChRise = -1 : stChKinds = -1
For sndTK = 0 To SND_BOOM_LEN - 1
    If Abs(sndBoom(sndTK)) > stChBoomPk Then stChBoomPk = Abs(sndBoom(sndTK))
Next sndTK
For stChK = 1 To SND_CHIME_N
    sndTId = SND_UI_CHIME + stChK - 1
    sndTLen = SND_UiLen&(sndTId)
    If sndTLen <> SND_CHIME_LEN Or SND_UiSample!(sndTId, 0) <> 0 Or SND_UiSample!(sndTId, sndTLen - 1) <> 0 Then stChEdge = 0
    stChPk = 0
    For sndTK = 0 To sndTLen - 1
        If Abs(SND_UiSample!(sndTId, sndTK)) > stChPk Then stChPk = Abs(SND_UiSample!(sndTId, sndTK))
    Next sndTK
    ST_Assert stChPk > 0.08 And stChPk < 0.5 And stChPk < stChBoomPk, "chime" + Str$(stChK) + ": audible, under the explosion (peak" + Str$(stChPk) + ", boom" + Str$(stChBoomPk) + ")"
    For stChN = 0 To 3
        If stChN > 0 Then
            If SND_ChimeNote!(stChK, stChN) <= SND_ChimeNote!(stChK, stChN - 1) Then stChRise = 0
        End If
    Next stChN
    If stChK > 1 Then
        If SND_ChimeNote!(stChK, 0) = SND_ChimeNote!(stChK - 1, 0) Then stChKinds = 0
    End If
Next stChK
ST_Assert stChEdge, "every chime is SND_CHIME_LEN long, its first and last samples exactly 0"
ST_Assert stChRise, "each kind's notes rise"
ST_Assert stChKinds, "the four kinds (points, shield, fuel, 1UP) start on different notes"
ST_Assert SND_ChimeNote!(0, 0) = SND_ChimeNote!(1, 0) And SND_ChimeNote!(9, 3) = SND_ChimeNote!(1, 3), "an unknown kind plays the points chime"
' the zero-crossing rate of the newest note's window climbs as each note enters (kind 1)
stChSeg = AUD_N&(2400)
For stChN = 0 To 3
    stChAt = stChN * stChSeg
    For sndTK = stChAt + 1 To stChAt + stChSeg - 1
        If (sndChime(0, sndTK) >= 0) <> (sndChime(0, sndTK - 1) >= 0) Then stChZc(stChN) = stChZc(stChN) + 1
    Next sndTK
Next stChN
ST_Assert stChZc(3) > stChZc(0), "the chime ends higher than it starts (zero crossings" + Str$(stChZc(0)) + " ->" + Str$(stChZc(3)) + " per note window)"
' SND_PupChime plays the kind's chime, an out-of-range kind the points one
sndUiCurPos = -1 : sndUiOldPos = -1
SND_PupChime 3
ST_Assert sndUiCur = SND_UI_CHIME + 2 And sndUiCurPos = 0, "SND_PupChime 3 plays the fuel chime"
SND_PupChime 4
ST_Assert sndUiCur = SND_UI_CHIME + 3 And sndUiCurPos = 0, "SND_PupChime 4 plays the 1UP's extra-ship chime (#378)"
ST_Assert SND_ChimeNote!(4, 3) / SND_ChimeNote!(4, 0) > SND_ChimeNote!(1, 3) / SND_ChimeNote!(1, 0), "  a wider leap than the other kinds' octave"
SND_PupChime 7
ST_Assert sndUiCur = SND_UI_CHIME, "SND_PupChime with an unknown kind plays the points chime"
' a retrigger mid-chime at any phase adds no step beyond the chime's own steepest
For stChK = 1 To SND_CHIME_N
    sndTId = SND_UI_CHIME + stChK - 1
    sndUiCurPos = -1 : sndUiOldPos = -1 : sndTPrev = 0 : sndTBase = 0
    SND_UiPlay sndTId
    For sndTK = 0 To SND_UiLen&(sndTId) + 10
        sndTCur = SND_UiNext!
        If Abs(sndTCur - sndTPrev) > sndTBase Then sndTBase = Abs(sndTCur - sndTPrev)
        sndTPrev = sndTCur
    Next sndTK
    sndUiCurPos = -1 : sndUiOldPos = -1 : sndTPrev = 0 : sndTStep = 0
    For sndTN = 1 To 12
        SND_UiPlay sndTId
        For sndTK = 1 To 441 + sndTN * 29
            sndTCur = SND_UiNext!
            If Abs(sndTCur - sndTPrev) > sndTStep Then sndTStep = Abs(sndTCur - sndTPrev)
            sndTPrev = sndTCur
        Next sndTK
    Next sndTN
    ST_Assert sndTStep <= sndTBase * 1.5 + 0.01, "chime" + Str$(stChK) + ": retriggering mid-sound adds no step (worst" + Str$(sndTStep) + " vs own" + Str$(sndTBase) + ")"
Next stChK
sndUiCurPos = -1 : sndUiOldPos = -1

' ── HUD and audio alerts (#568): their own voice; short, clean at both ends, under the explosion
' and the asteroid whoosh, distinct in pitch, and no click on a retrigger ──
Print ""
Print "--- impact and shield alerts (#568) ---"
Dim stAlI As Integer, stAlLen As Long, stAlPk As Single, stAlWhPk As Single, stAlEdge As Integer, stAlFit As Integer
Dim stAlZc(0 To SND_ALERT_N - 1, 0 To 1) As Long, stAlH As Long, stAlDC As Single
stAlEdge = -1 : stAlFit = -1
ST_Assert sndAlertPos = -1 And sndAlertOldPos = -1, "the alert voice is idle after SND_Init"
For sndTK = 0 To SND_WHOOSH_LEN - 1
    If Abs(sndWhoosh(sndTK)) > stAlWhPk Then stAlWhPk = Abs(sndWhoosh(sndTK))
Next sndTK
For stAlI = 0 To SND_ALERT_N - 1
    stAlLen = sndAlertLen(stAlI)
    If stAlLen < 1 Or stAlLen > SND_INT_MAX Or stAlLen > UBound(sndAlert, 2) + 1 Or stAlLen > SAMPLE_RATE \ 4 Then stAlFit = 0
    If sndAlert(stAlI, 0) <> 0 Or sndAlert(stAlI, stAlLen - 1) <> 0 Then stAlEdge = 0
    stAlPk = 0 : stAlDC = 0 : stAlH = stAlLen \ 2
    For sndTK = 0 To stAlLen - 1
        If Abs(sndAlert(stAlI, sndTK)) > stAlPk Then stAlPk = Abs(sndAlert(stAlI, sndTK))
        If sndTK > 0 Then
            If (sndAlert(stAlI, sndTK) >= 0) <> (sndAlert(stAlI, sndTK - 1) >= 0) Then stAlZc(stAlI, -(sndTK >= stAlH)) = stAlZc(stAlI, -(sndTK >= stAlH)) + 1
        End If
    Next sndTK
    For sndTK = stAlLen - 64 To stAlLen - 1 : stAlDC = stAlDC + sndAlert(stAlI, sndTK) : Next sndTK
    ST_Assert stAlPk > 0.05 And stAlPk < stChBoomPk And stAlPk < stAlWhPk, "alert" + Str$(stAlI) + ": audible, under the explosion and the whoosh (peak" + Str$(stAlPk) + ", boom" + Str$(stChBoomPk) + ", whoosh" + Str$(stAlWhPk) + ")"
    ST_Assert Abs(stAlDC / 64) < 0.005, "alert" + Str$(stAlI) + ": no DC offset over the last 64 samples"
    Print "      alert" + Str$(stAlI) + ":" + Str$(stAlLen) + " samples, zero crossings" + Str$(stAlZc(stAlI, 0)) + " then" + Str$(stAlZc(stAlI, 1))
Next stAlI
ST_Assert stAlFit, "every alert's length fits its buffer and an Integer, and is under a quarter second"
ST_Assert stAlEdge, "every alert's first and last samples are exactly 0"
ST_Assert stAlZc(SND_ALERT_IMPACT, 1) > stAlZc(SND_ALERT_IMPACT, 0) * 1.4, "the impact warning rises in pitch"
ST_Assert stAlZc(SND_ALERT_STEP1, 1) < stAlZc(SND_ALERT_STEP1, 0) And stAlZc(SND_ALERT_STEP2, 1) < stAlZc(SND_ALERT_STEP2, 0), "each shield chirp falls"
ST_Assert stAlZc(SND_ALERT_STEP2, 0) < stAlZc(SND_ALERT_STEP1, 0), "the second step's chirp is lower than the first's"
ST_Assert stAlZc(SND_ALERT_ALARM, 0) < stAlZc(SND_ALERT_STEP2, 1), "the alarm sits below both chirps"
' the voice: plays to silence, leaves the UI voice alone, and a retrigger adds no step
For stAlI = 0 To SND_ALERT_N - 1
    sndAlertPos = -1 : sndAlertOldPos = -1 : sndUiCurPos = -1 : sndTPrev = 0 : sndTBase = 0
    SND_Alert stAlI
    ST_Assert sndAlertCur = stAlI And sndAlertPos = 0 And sndUiCurPos = -1, "SND_Alert" + Str$(stAlI) + " starts the alert voice, not the UI voice"
    For sndTK = 0 To sndAlertLen(stAlI) + 10
        sndTCur = SND_AlertNext!
        If Abs(sndTCur - sndTPrev) > sndTBase Then sndTBase = Abs(sndTCur - sndTPrev)
        sndTPrev = sndTCur
    Next sndTK
    ST_Assert sndAlertPos = -1 And sndAlertOldPos = -1 And sndTCur = 0, "alert" + Str$(stAlI) + " plays out to silence"
    sndTPrev = 0 : sndTStep = 0
    For sndTN = 1 To 12
        SND_Alert stAlI
        For sndTK = 1 To 197 + sndTN * 61
            sndTCur = SND_AlertNext!
            If Abs(sndTCur - sndTPrev) > sndTStep Then sndTStep = Abs(sndTCur - sndTPrev)
            sndTPrev = sndTCur
        Next sndTK
    Next sndTN
    ST_Assert sndTStep <= sndTBase * 1.5 + 0.01, "alert" + Str$(stAlI) + ": retriggering mid-sound adds no step (worst" + Str$(sndTStep) + " vs own" + Str$(sndTBase) + ")"
Next stAlI
sndAlertPos = -1 : sndAlertOldPos = -1

' ── music data (#268): SND_Init above ran the real MUS_Load on assets/music.mus ──
Print ""
Print "--- music.mus loads whole; the dock cue (#268) ---"
Dim stMusDat As String : stMusDat = _EMBEDDED$("MUSICDATA")
ST_Assert musCueCnt = ST_CountDirective%(stMusDat, "CUE"), "every CUE in music.mus loaded (" + LTrim$(Str$(musCueCnt)) + " of max" + Str$(MUS_CUE_MAX) + ")"
ST_Assert musInstCnt = ST_CountDirective%(stMusDat, "INST"), "every INST loaded (" + LTrim$(Str$(musInstCnt)) + " of max" + Str$(MUS_INST_MAX) + ")"
ST_Assert musSeqCnt = ST_CountDirective%(stMusDat, "SEQ"), "every SEQ loaded (" + LTrim$(Str$(musSeqCnt)) + " of max" + Str$(MUS_SEQ_MAX) + ")"
ST_Assert musPadTotal = ST_CountDirective%(stMusDat, "PAD"), "every PAD loaded (" + LTrim$(Str$(musPadTotal)) + " of max" + Str$(MUS_PAD_MAX) + ")"
ST_Assert musDrumCnt = ST_CountDirective%(stMusDat, "DRUM"), "every DRUM loaded (" + LTrim$(Str$(musDrumCnt)) + " of max" + Str$(MUS_DRUM_MAX) + ")"
ST_Assert musNCount < MUS_NOTE_MAX, "note pool not full (" + LTrim$(Str$(musNCount)) + " of" + Str$(MUS_NOTE_MAX) + ")"

Dim stDockCue As Integer : stDockCue = ST_CueIdx%("dock")
ST_Assert stDockCue >= 0, "cue 'dock' exists"
If stDockCue >= 0 Then
    ST_Assert musCueVCnt(stDockCue) >= 3, "dock has voices (" + LTrim$(Str$(musCueVCnt(stDockCue))) + ")"
    ST_Assert musCueBPM(stDockCue) >= 80 And musCueBPM(stDockCue) <= 110, "dock BPM is relaxed mid-tempo (" + LTrim$(Str$(musCueBPM(stDockCue))) + ")"
    ST_Assert musCueDrum(stDockCue) >= 0, "dock has its drum pattern"
    ' loop seam: every sequenced voice spans the same number of steps, a whole number of drum bars
    Dim stDV As Integer, stDN As Integer, stDSteps As Integer, stDFirst As Integer, stDSeam As Integer
    stDFirst = -1 : stDSeam = -1
    For stDV = 0 To musCueVCnt(stDockCue) - 1
        If musCueTmpl(stDockCue, stDV).isPad = 0 Then
            stDSteps = 0
            For stDN = 0 To musCueTmpl(stDockCue, stDV).seqLen - 1
                stDSteps = stDSteps + musND(musCueTmpl(stDockCue, stDV).seqBase + stDN)
            Next stDN
            If stDFirst < 0 Then stDFirst = stDSteps
            If stDSteps <> stDFirst Or stDSteps Mod musDrumLen(musCueDrum(stDockCue)) <> 0 Then stDSeam = 0
        End If
    Next stDV
    ST_Assert stDFirst > 0 And stDSeam, "dock voices loop together (" + LTrim$(Str$(stDFirst)) + " steps each, whole drum bars)"
End If

' every DOCK step in sequence.txt names a cue that exists
Dim stSeqRest As String, stSeqLn As String, stSeqP As Integer, stSeqMus As String, stSeqDocks As Integer, stSeqBad As Integer
stSeqRest = _EMBEDDED$("SEQTXT")
Do While Len(stSeqRest) > 0
    stSeqP = InStr(stSeqRest, Chr$(10))
    If stSeqP > 0 Then stSeqLn = Left$(stSeqRest, stSeqP - 1) : stSeqRest = Mid$(stSeqRest, stSeqP + 1) Else stSeqLn = stSeqRest : stSeqRest = ""
    stSeqLn = LTrim$(RTrim$(stSeqLn))
    If Len(stSeqLn) > 0 And Right$(stSeqLn, 1) = Chr$(13) Then stSeqLn = RTrim$(Left$(stSeqLn, Len(stSeqLn) - 1))
    If UCase$(stSeqLn) = "DOCK" Or UCase$(Left$(stSeqLn, 5)) = "DOCK " Then
        stSeqDocks = stSeqDocks + 1
        stSeqP = InStr(stSeqLn, "mus=")
        stSeqMus = ""
        If stSeqP > 0 Then
            stSeqMus = Mid$(stSeqLn, stSeqP + 4)
            If InStr(stSeqMus, " ") > 0 Then stSeqMus = Left$(stSeqMus, InStr(stSeqMus, " ") - 1)
        End If
        If Len(stSeqMus) = 0 Or ST_CueIdx%(stSeqMus) < 0 Then
            stSeqBad = stSeqBad + 1 : Print "      DOCK step with missing/unknown cue: " + stSeqLn
        End If
    End If
Loop
ST_Assert stSeqDocks > 0, "sequence.txt has DOCK steps (" + LTrim$(Str$(stSeqDocks)) + ")"
ST_Assert stSeqBad = 0, "every DOCK step sets mus= to a cue in music.mus"

' loudness: the dock sits about where the planet cue does, under the dock's UI beeps
Dim stDockPk As Single, stPlnPk As Single, stDockRms As Single, stPlnRms As Single
stDockRms = ST_CueRms!("dock", 12, stDockPk)
stPlnRms = ST_CueRms!("planet", 12, stPlnPk)
Print "      dock   peak" + Str$(stDockPk) + "  rms" + Str$(stDockRms)
Print "      planet peak" + Str$(stPlnPk) + "  rms" + Str$(stPlnRms)
ST_Assert stDockRms > stPlnRms * 0.5 And stDockRms < stPlnRms * 1.5, "dock RMS within 0.5x-1.5x of planet's"
ST_Assert stDockPk < 1.0, "dock peak stays under full scale before volMusic"

Print ""
Print "=== " + LTrim$(Str$(stPassed + stFailed)) + " tests: " + LTrim$(Str$(stPassed)) + " passed, " + LTrim$(Str$(stFailed)) + " failed ==="
If stFailed > 0 Then System 1 Else System 0
