' music_test.bas — the music engine and assets/music.mus (#207): every cue loads and renders
' cleanly offline through the real mixer (no NaN, no clipping, notes start and end at zero,
' cue switches and drum retriggers don't step), and the data stays within the engine's limits.
'
' Build: ./tools/buildqb tests/music_test.bas
' Run:   ./builds/music_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/music.mus':'MUSICDATA'
$EMBED:'assets/sequence.txt':'SEQTXT'
$EMBED:'assets/music/theme1.mus':'MTTHEME1'
$EMBED:'assets/music/theme2.mus':'MTTHEME2'
$EMBED:'assets/music/theme3.mus':'MTTHEME3'
$EMBED:'assets/music/previous-levels.mus':'MTPREVLV'
$EMBED:'assets/music/previous-asteroid.mus':'MTPREVAST'
$EMBED:'assets/music/asteroid-dread2.mus':'MTASTDR2'

Sub DBG_Print (dpMsg As String) : End Sub
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'


Dim Shared spkSampleOut As Single
Sub SPK_Advance () : End Sub

'$INCLUDE:'../src/audio/snd.bas'
'$INCLUDE:'../src/audio/music.bas'

Dim Shared mtPassed As Integer, mtFailed As Integer
Dim Shared mtCheckRms As Single    ' the RMS MT_CheckCue measured last

Sub MT_Assert (mtCond As Integer, mtName As String)
    If mtCond Then
        Print "PASS  " + mtName
        mtPassed = mtPassed + 1
    Else
        Print "FAIL  " + mtName
        mtFailed = mtFailed + 1
    End If
End Sub

Function MT_CueIdx% (mtCIn As String)
    Dim mtCIi As Integer
    MT_CueIdx% = -1
    For mtCIi = 0 To musCueCnt - 1
        If musCueN$(mtCIi) = mtCIn Then MT_CueIdx% = mtCIi
    Next mtCIi
End Function

' Steps one pass of a sequenced voice template takes.
Function MT_VoiceSteps& (mtVSc As Integer, mtVSv As Integer)
    Dim mtVSn As Integer, mtVSt As Long
    For mtVSn = 0 To musCueTmpl(mtVSc, mtVSv).seqLen - 1
        mtVSt = mtVSt + musND(musCueTmpl(mtVSc, mtVSv).seqBase + mtVSn)
    Next mtVSn
    MT_VoiceSteps& = mtVSt
End Function

' Steps of the cue's whole loop: its longest voice (or drum pattern).
Function MT_LoopSteps& (mtLSc As Integer)
    Dim mtLSv As Integer, mtLSt As Long, mtLSm As Long
    For mtLSv = 0 To musCueVCnt(mtLSc) - 1
        If musCueTmpl(mtLSc, mtLSv).isPad = 0 Then
            mtLSt = MT_VoiceSteps&(mtLSc, mtLSv)
            If mtLSt > mtLSm Then mtLSm = mtLSt
        End If
    Next mtLSv
    If musCueDrum(mtLSc) >= 0 Then
        If musDrumLen(musCueDrum(mtLSc)) > mtLSm Then mtLSm = musDrumLen(musCueDrum(mtLSc))
    End If
    MT_LoopSteps& = mtLSm
End Function

Sub MT_Silence
    MUS_Reset
End Sub

Print "=== music_test ==="
Print ""

Dim mtErr As Integer
On Error GoTo mtInitErr
SND_Init
GoTo mtAfterInit
mtInitErr:
mtErr = -1
Resume Next
mtAfterInit:
ON ERROR GOTO SSS_FailFast
MT_Assert mtErr = 0, "SND_Init (and MUS_Load) completed without runtime error"

Print "--- parser ---"
If musLoadErrs > 0 Then Print "      first problem: " + musLoadErrMsg$
MT_Assert musLoadErrs = 0, "music.mus loads with no skipped or bad data (" + LTrim$(Str$(musLoadErrs)) + " problems)"
MT_Assert Abs(MUS_NoteFreq!("A4") - 440) < 0.01, "A4 = 440 Hz"
MT_Assert Abs(MUS_NoteFreq!("C#5") - 554.365) < 0.05 And Abs(MUS_NoteFreq!("Db5") - 554.365) < 0.05, "C#5 = Db5 = 554.37 Hz"
MT_Assert MUS_NoteFreq!("R") = 0, "R is a rest"
MT_Assert MUS_NoteFreq!("H4") < 0 And MUS_NoteFreq!("C") < 0 And MUS_NoteFreq!("C#45") < 0, "malformed notes are rejected"
MT_Assert MUS_DrumBits%("KX") < 0, "an unknown drum letter is rejected"
MT_Assert MUS_DrumBits%("KH") = 5 And MUS_DrumBits%(".") = 0, "K and H set their bits, . is a rest"
MT_Assert MUS_DrumBits%("t") = (8 Or 2048), "lowercase is the soft hit of the same drum"
MT_Assert musCueCnt >= 11, "all cues loaded (" + LTrim$(Str$(musCueCnt)) + " of max" + Str$(MUS_CUE_MAX) + ")"

' every cue the code or sequence.txt asks for exists
Print "--- every referenced cue exists ---"
Dim mtNeed As String, mtNeedP As Integer, mtOne As String, mtMissing As Integer
mtNeed = "title,gameover,crawl,emperor,planet,game,dock,cantina,cantina2,cantina3,"
Dim mtSeqRest As String, mtSeqLn As String, mtSeqP As Integer, mtSeqMus As String
mtSeqRest = _EMBEDDED$("SEQTXT")
Do While Len(mtSeqRest) > 0
    mtSeqP = InStr(mtSeqRest, Chr$(10))
    If mtSeqP > 0 Then mtSeqLn = Left$(mtSeqRest, mtSeqP - 1) : mtSeqRest = Mid$(mtSeqRest, mtSeqP + 1) Else mtSeqLn = mtSeqRest : mtSeqRest = ""
    mtSeqLn = LTrim$(RTrim$(mtSeqLn))
    If Left$(mtSeqLn, 1) <> ";" Then
        mtSeqP = InStr(mtSeqLn, "mus=")
        If mtSeqP > 0 Then
            mtSeqMus = Mid$(mtSeqLn, mtSeqP + 4)
            If InStr(mtSeqMus, " ") > 0 Then mtSeqMus = Left$(mtSeqMus, InStr(mtSeqMus, " ") - 1)
            If Right$(mtSeqMus, 1) = Chr$(13) Then mtSeqMus = Left$(mtSeqMus, Len(mtSeqMus) - 1)
            mtNeed = mtNeed + mtSeqMus + ","
        End If
    End If
Loop
Do While Len(mtNeed) > 0
    mtNeedP = InStr(mtNeed, ",")
    mtOne = Left$(mtNeed, mtNeedP - 1) : mtNeed = Mid$(mtNeed, mtNeedP + 1)
    If Len(mtOne) > 0 And MT_CueIdx%(mtOne) < 0 Then mtMissing = mtMissing + 1 : Print "      missing cue: " + mtOne
Loop
MT_Assert mtMissing = 0, "every cue named in sequence.txt and the code is in music.mus"

' ── static checks per cue ──
Print "--- cue data within limits ---"
Dim mtC As Integer, mtV As Integer, mtN As Integer, mtF As Single, mtBadNote As Integer
Dim mtLoop As Long, mtSteps As Long, mtSeam As Integer, mtStepSec As Single, mtLoopS As Single
For mtC = 0 To musCueCnt - 1
    mtBadNote = 0 : mtSeam = -1
    mtLoop = MT_LoopSteps&(mtC)
    For mtV = 0 To musCueVCnt(mtC) - 1
        If musCueTmpl(mtC, mtV).isPad = 0 Then
            For mtN = 0 To musCueTmpl(mtC, mtV).seqLen - 1
                mtF = musNF(musCueTmpl(mtC, mtV).seqBase + mtN)
                If mtF <> 0 And (mtF < 27.5 Or mtF > 4200) Then mtBadNote = mtBadNote + 1
                If musNV(musCueTmpl(mtC, mtV).seqBase + mtN) <= 0 Or musNV(musCueTmpl(mtC, mtV).seqBase + mtN) > 1.5 Then mtBadNote = mtBadNote + 1
            Next mtN
            mtSteps = MT_VoiceSteps&(mtC, mtV)
            If mtLoop Mod mtSteps <> 0 Then mtSeam = 0
        ElseIf musCueTmpl(mtC, mtV).freq < 27.5 Or musCueTmpl(mtC, mtV).freq > 4200 Then
            mtBadNote = mtBadNote + 1
        End If
    Next mtV
    If musCueDrum(mtC) >= 0 Then
        If mtLoop Mod musDrumLen(musCueDrum(mtC)) <> 0 Then mtSeam = 0
    End If
    mtStepSec = 60 / (musCueBPM(mtC) * musCueDiv(mtC))
    mtLoopS = mtLoop * mtStepSec
    MT_Assert musCueVCnt(mtC) >= 1 And musCueVCnt(mtC) <= MUS_CUE_VMAX And musCueVCnt(mtC) <= MUS_VOICE_MAX, musCueN$(mtC) + ": 1.." + LTrim$(Str$(MUS_CUE_VMAX)) + " voices (" + LTrim$(Str$(musCueVCnt(mtC))) + ")"
    MT_Assert mtBadNote = 0, musCueN$(mtC) + ": every note between A0 and C8, velocity in range"
    MT_Assert mtSeam, musCueN$(mtC) + ": every voice and the drums loop a whole number of times per " + LTrim$(Str$(mtLoop)) + "-step loop"
    MT_Assert mtStepSec >= 0.04 And mtStepSec <= 1.5, musCueN$(mtC) + ": step length sane (" + LTrim$(Str$(Int(mtStepSec * 1000))) + " ms)"
    MT_Assert mtLoopS >= 1 And mtLoopS <= 90, musCueN$(mtC) + ": loop length 1..90 s (" + LTrim$(Str$(Int(mtLoopS))) + " s)"
Next mtC

' ── offline render of every cue through the real mixer ──
' Each sequenced voice's last 3 samples before it falls silent, and first 3 of a new note,
' must be within 0.003 of zero: the envelope closed, so no note starts or stops with a click.
Print "--- every cue renders cleanly ---"
Dim mtK As Long, mtLen As Long, mtS As Single, mtPk As Single, mtSum As Double, mtNaN As Long
Dim mtRms(0 To MUS_CUE_MAX - 1) As Single
Dim mtPrevSnd(0 To MUS_VOICE_MAX - 1) As Integer, mtPrevIdx(0 To MUS_VOICE_MAX - 1) As Integer
Dim mtH1(0 To MUS_VOICE_MAX - 1) As Single, mtH2(0 To MUS_VOICE_MAX - 1) As Single
Dim mtSince(0 To MUS_VOICE_MAX - 1) As Long
Dim mtSnd As Integer, mtEdgeBad As Long, mtEdgeWorst As Single, mtEdges As Long, mtO As Single
Dim mtRngBefore As _Unsigned Long
mtRngBefore = rngState(RNG_AUDIO)
For mtC = 0 To musCueCnt - 1
    MT_Silence
    MUS_SetCue musCueN$(mtC)
    mtLoopS = MT_LoopSteps&(mtC) * musStepDur / SAMPLE_RATE
    mtLen = CLng((mtLoopS + 1) * SAMPLE_RATE)
    If mtLen > 70 * SAMPLE_RATE Then mtLen = 70 * SAMPLE_RATE
    mtPk = 0 : mtSum = 0 : mtNaN = 0 : mtEdgeBad = 0 : mtEdgeWorst = 0 : mtEdges = 0
    For mtV = 0 To musVoiceCnt - 1
        mtPrevSnd(mtV) = 0 : mtPrevIdx(mtV) = musVoice(mtV).noteIdx : mtH1(mtV) = 0 : mtH2(mtV) = 0 : mtSince(mtV) = 99
    Next mtV
    For mtK = 0 To mtLen - 1
        mtS = MUS_MusicSample!
        If (Abs(mtS) <= 10) = 0 Then mtNaN = mtNaN + 1
        If Abs(mtS) > mtPk Then mtPk = Abs(mtS)
        If mtK >= SAMPLE_RATE Then mtSum = mtSum + CDbl(mtS) * mtS
        For mtV = 0 To musVoiceCnt - 1
            If musVoice(mtV).isPad = 0 Then
                mtO = musVoice(mtV).lastOut
                mtSnd = (musVoice(mtV).count > musVoice(mtV).gateOff And musVoice(mtV).freq > 0)
                If musVoice(mtV).noteIdx <> mtPrevIdx(mtV) Or (mtPrevSnd(mtV) <> 0 And mtSnd = 0) Then
                    ' a note just ended (gate-off or the next note started): its last samples
                    mtEdges = mtEdges + 1
                    If Abs(mtH1(mtV)) > mtEdgeWorst Then mtEdgeWorst = Abs(mtH1(mtV))
                    If Abs(mtH2(mtV)) > mtEdgeWorst Then mtEdgeWorst = Abs(mtH2(mtV))
                    If Abs(mtH1(mtV)) > 0.003 Or Abs(mtH2(mtV)) > 0.003 Then mtEdgeBad = mtEdgeBad + 1
                End If
                If musVoice(mtV).noteIdx <> mtPrevIdx(mtV) Then mtSince(mtV) = 0
                If mtSince(mtV) < 3 Then
                    If Abs(mtO) > mtEdgeWorst Then mtEdgeWorst = Abs(mtO)
                    If Abs(mtO) > 0.003 Then mtEdgeBad = mtEdgeBad + 1
                End If
                mtSince(mtV) = mtSince(mtV) + 1
                mtH2(mtV) = mtH1(mtV) : mtH1(mtV) = mtO
                mtPrevSnd(mtV) = mtSnd : mtPrevIdx(mtV) = musVoice(mtV).noteIdx
            End If
        Next mtV
    Next mtK
    mtRms(mtC) = Sqr(mtSum / (mtLen - SAMPLE_RATE))
    Print "      " + musCueN$(mtC) + String$(10 - Len(musCueN$(mtC)), " ") + Str$(musCueBPM(mtC)) + " bpm  " + LTrim$(Str$(musCueVCnt(mtC))) + " voices  peak" + Str$(mtPk) + "  rms" + Str$(mtRms(mtC)) + "  loop" + Str$(Int(mtLoopS * 10) / 10) + " s  note edges" + Str$(mtEdges)
    MT_Assert mtNaN = 0, musCueN$(mtC) + ": no NaN or runaway samples"
    MT_Assert mtPk < 1.0, musCueN$(mtC) + ": peak under full scale before volMusic (" + LTrim$(Str$(mtPk)) + ")"
    MT_Assert mtRms(mtC) > 0.025 And mtRms(mtC) < 0.12, musCueN$(mtC) + ": loudness in the old mix's range, RMS 0.025..0.12 (" + LTrim$(Str$(mtRms(mtC))) + ")"
    MT_Assert mtEdgeBad = 0, musCueN$(mtC) + ": every note starts and ends at zero (worst edge sample" + Str$(mtEdgeWorst) + ")"
Next mtC
MT_Assert rngState(RNG_AUDIO) = mtRngBefore, "rendering music draws nothing from RNG_AUDIO (speech/blip randomness untouched)"

' the same cue rendered twice is the same audio
Dim mtA As Single, mtSame As Integer
mtSame = -1
MT_Silence : MUS_SetCue "boss3"
Dim mtFirst(0 To 9999) As Single
For mtK = 0 To 9999 : mtFirst(mtK) = MUS_MusicSample! : Next mtK
MT_Silence : MUS_SetCue "boss3"
For mtK = 0 To 9999
    mtA = MUS_MusicSample!
    If mtA <> mtFirst(mtK) Then mtSame = 0
Next mtK
MT_Assert mtSame, "a cue renders identically every time (deterministic)"

' ── context: tension matches where the cue plays ──
Print "--- the cues fit their scenes ---"
Dim mtB1 As Integer, mtB2 As Integer, mtB3 As Integer, mtGo As Integer, mtDock As Integer, mtGame As Integer
mtB1 = MT_CueIdx%("boss") : mtB2 = MT_CueIdx%("boss2") : mtB3 = MT_CueIdx%("boss3")
mtGo = MT_CueIdx%("gameover") : mtDock = MT_CueIdx%("dock") : mtGame = MT_CueIdx%("game")
If mtB1 >= 0 And mtB2 >= 0 And mtB3 >= 0 And mtGo >= 0 And mtDock >= 0 And mtGame >= 0 Then
    MT_Assert musCueBPM(mtB1) < musCueBPM(mtB2) And musCueBPM(mtB2) < musCueBPM(mtB3), "boss phases speed up (" + LTrim$(Str$(musCueBPM(mtB1))) + "," + Str$(musCueBPM(mtB2)) + "," + Str$(musCueBPM(mtB3)) + " bpm)"
    MT_Assert mtRms(mtB1) < mtRms(mtB2) And mtRms(mtB2) < mtRms(mtB3), "boss phases get louder"
    MT_Assert mtRms(mtB3) > mtRms(mtDock) And mtRms(mtGame) > mtRms(mtDock), "the dock is calmer than combat and the boss"
    MT_Assert musCueBPM(mtGo) <= 80 And mtRms(mtGo) < mtRms(mtGame), "game over is slow and quieter than combat"
    MT_Assert mtRms(MT_CueIdx%("crawl")) <= 0.048, "the crawl, under the narration, is no louder than it was before #207 (RMS" + Str$(mtRms(MT_CueIdx%("crawl"))) + " <= 0.048)"
Else
    MT_Assert 0, "boss, boss2, boss3, gameover, dock and game cues exist"
End If

' ── #481: each combat level's own cue: wired in sequence.txt, as full and as loud as game, built
' on the theme, and no bass or counter-line note against the lead on a beat ──
Print "--- level cues (#481) ---"
Dim mtLv As Integer, mtLvN As String, mtBars As Single, mtCl As Integer, mtClAt As String, mtHead As Integer
Dim mtLvC(1 To 6) As Integer, mtLv2 As Integer, mtSameKit As Integer
mtHead = MUS_FindSeq%("sig_head")
MT_Assert mtHead >= 0 And musSeqLen(mtHead) = 6, "sig_head, Signal's head motif, is defined (6 notes)"
MT_Assert MT_LevelCue$(0) = "lvl1", "the tutorial plays lvl1 (" + MT_LevelCue$(0) + ")"
For mtLv = 1 To 6
    mtLvC(mtLv) = -1
    If mtLv <> 4 Then
        mtLvN = "lvl" + LTrim$(Str$(mtLv))
        MT_Assert MT_LevelCue$(mtLv) = mtLvN, "level" + Str$(mtLv) + "'s combat PLAY plays " + mtLvN + " (" + MT_LevelCue$(mtLv) + ")"
        mtC = MT_CueIdx%(mtLvN) : mtLvC(mtLv) = mtC
        If mtC < 0 Then
            MT_Assert 0, mtLvN + ": the cue exists"
        Else
            mtBars = MT_LoopSteps&(mtC) / (musCueDiv(mtC) * 4)
            MT_Assert mtBars >= 8 And mtBars <= 32 And mtBars = Int(mtBars), mtLvN + ": loops in 8..32 whole bars (" + LTrim$(Str$(mtBars)) + ")"
            MT_Assert mtRms(mtC) >= mtRms(mtGame) * 0.8 And mtRms(mtC) <= mtRms(mtGame) * 1.25, mtLvN + ": as loud as game, RMS within 0.8..1.25 x (" + LTrim$(Str$(mtRms(mtC))) + " vs" + Str$(mtRms(mtGame)) + ")"
            MT_Assert musCueVCnt(mtC) = 5 And musCueDrum(mtC) >= 0 And musCueTmpl(mtC, 0).isPad = 0 And musCueTmpl(mtC, 1).isPad = 0 And musCueTmpl(mtC, 2).isPad = 0, mtLvN + ": the game cue's arrangement, bass, lead, counter-line, two pads and drums"
            MT_Assert MT_HasMotif%(mtC, mtHead, 6, 0), mtLvN + ": a voice states sig_head's intervals (Signal's head, in any key, tempo or rhythm)"
            mtClAt = "" : mtCl = MT_Clashes%(mtC, 1, 0, mtClAt)
            MT_Assert mtCl = 0, mtLvN + ": the bass makes no 2nd, 7th or tritone with the lead on any beat (" + LTrim$(Str$(mtCl)) + " at steps" + mtClAt + ")"
            mtClAt = "" : mtCl = MT_Clashes%(mtC, 1, 2, mtClAt)
            MT_Assert mtCl = 0, mtLvN + ": the counter-line makes none with the lead (" + LTrim$(Str$(mtCl)) + " at steps" + mtClAt + ")"
            mtClAt = "" : mtCl = MT_Clashes%(mtC, 2, 0, mtClAt)
            MT_Assert mtCl = 0, mtLvN + ": the bass makes none with the counter-line (" + LTrim$(Str$(mtCl)) + " at steps" + mtClAt + ")"
        End If
    End If
Next mtLv
mtSameKit = 0
For mtLv = 1 To 6
    If mtLvC(mtLv) >= 0 Then
        If musCueDrum(mtLvC(mtLv)) = musCueDrum(mtGame) Then mtSameKit = mtSameKit + 1
        For mtLv2 = mtLv + 1 To 6
            If mtLvC(mtLv2) >= 0 Then
                If musCueDrum(mtLvC(mtLv)) = musCueDrum(mtLvC(mtLv2)) Then mtSameKit = mtSameKit + 1
                If musCueInst(mtLvC(mtLv), 0) = musCueInst(mtLvC(mtLv2), 0) And musCueInst(mtLvC(mtLv), 1) = musCueInst(mtLvC(mtLv2), 1) Then mtSameKit = mtSameKit + 1
            End If
        Next mtLv2
    End If
Next mtLv
MT_Assert mtSameKit = 0, "each level cue has its own drum pattern (not game's) and its own bass and lead pair (" + LTrim$(Str$(mtSameKit)) + " shared)"

' ── a cue switch mid-note doesn't step the output (voices only: a drum hit's onset is its own transient) ──
Print "--- cue switches and drum retriggers don't click ---"
Dim mtFrom As Integer, mtTo As Integer, mtPrevS As Single, mtWorstNear As Single, mtJump As Single, mtSwBad As Integer
Dim mtSwWorst As Single
For mtFrom = 0 To musCueCnt - 1
    mtTo = (mtFrom + 3) Mod musCueCnt
    MT_Silence : MUS_SetCue musCueN$(mtFrom)
    mtWorstNear = 0
    For mtK = 0 To CLng(SAMPLE_RATE * 1.37)
        mtS = MUS_MusicSample! : mtS = musLastVox + musTail
        If mtK > SAMPLE_RATE * 1.37 - 2000 And Abs(mtS - mtPrevS) > mtWorstNear Then mtWorstNear = Abs(mtS - mtPrevS)
        mtPrevS = mtS
    Next mtK
    MUS_SetCue musCueN$(mtTo)
    mtS = MUS_MusicSample! : mtS = musLastVox + musTail
    mtJump = Abs(mtS - mtPrevS)
    If mtJump > mtSwWorst Then mtSwWorst = mtJump
    If mtJump > mtWorstNear * 1.5 + 0.005 Then mtSwBad = mtSwBad + 1 : Print "      " + musCueN$(mtFrom) + " -> " + musCueN$(mtTo) + " steps" + Str$(mtJump) + " (signal's own worst" + Str$(mtWorstNear) + ")"
Next mtFrom
MT_Assert mtSwBad = 0, "switching cues mid-play never steps the output (worst" + Str$(mtSwWorst) + ")"
MT_Silence

' each drum: retriggered every ~10 ms at shifting offsets, never steps more than its own hit does
Dim mtDk As Integer, mtBase As Single, mtStep As Single, mtHit As Integer, mtD As Long
musVoiceCnt = 0 : musDrumIdx = -1
For mtDk = 0 To MUS_DK_N - 1
    MT_Silence : mtPrevS = 0 : mtBase = 0
    MUS_DrumHit mtDk, 1
    For mtK = 0 To MUS_DkLen&(mtDk) + 10
        mtS = MUS_MusicSample!
        If Abs(mtS - mtPrevS) > mtBase Then mtBase = Abs(mtS - mtPrevS)
        mtPrevS = mtS
    Next mtK
    MT_Silence : mtPrevS = 0 : mtStep = 0
    For mtHit = 1 To 12
        MUS_DrumHit mtDk, 1
        For mtD = 1 To 441 + mtHit * 37
            mtS = MUS_MusicSample!
            If Abs(mtS - mtPrevS) > mtStep Then mtStep = Abs(mtS - mtPrevS)
            mtPrevS = mtS
        Next mtD
    Next mtHit
    MT_Assert mtStep <= mtBase * 1.5 + 0.01, "drum" + Str$(mtDk) + ": retriggering mid-hit adds no step (worst" + Str$(mtStep) + " vs own" + Str$(mtBase) + ")"
Next mtDk
MT_Assert sndTom(0) = 0 And sndTom(SND_TOM_LEN - 1) = 0 And sndCrash(0) = 0 And sndCrash(SND_CRASH_LEN - 1) = 0 And sndOHat(0) = 0 And sndOHat(SND_OHAT_LEN - 1) = 0, "tom, crash and open hat start and end at exactly 0"

' ── the launch flow at the mixer: sss.bas starts "crawl" at launch (consent, callsign, lead-in
' cards), the sequencer's intro CRAWL step and crawl.bas set it again, then the emperor card,
' the title, a return from About, and P into the stage 1 crawl. No silent gap, no restart of
' the playing cue, no step at any switch.
Print "--- launch -> title -> crawl plays through ---"
Dim mtLCue(0 To 6) As String, mtLSec(0 To 6) As Single, mtLI As Integer, mtLWin As Double, mtLWinN As Long
Dim mtLGap As Long, mtLGapMax As Long, mtLSame As Integer, mtLIdx As Integer, mtLCnt As Long, mtLStepBad As Integer
mtLCue(0) = "crawl" : mtLSec(0) = 6
mtLCue(1) = "crawl" : mtLSec(1) = 0.02
mtLCue(2) = "crawl" : mtLSec(2) = 8
mtLCue(3) = "emperor" : mtLSec(3) = 6
mtLCue(4) = "title" : mtLSec(4) = 6
mtLCue(5) = "title" : mtLSec(5) = 4
mtLCue(6) = "crawl" : mtLSec(6) = 8
MT_Silence
mtLSame = -1 : mtPrevS = 0
For mtLI = 0 To 6
    If mtLI > 0 Then
        mtLIdx = musVoice(0).noteIdx : mtLCnt = musVoice(0).count
    End If
    MUS_SetCue mtLCue(mtLI)
    If mtLI > 0 Then
        If mtLCue(mtLI) = mtLCue(mtLI - 1) And (musVoice(0).noteIdx <> mtLIdx Or musVoice(0).count <> mtLCnt Or musXfT < musXfN) Then mtLSame = 0
    End If
    For mtK = 0 To CLng(mtLSec(mtLI) * SAMPLE_RATE) - 1
        mtS = MUS_MusicSample!
        mtA = musLastVox + musTail
        If mtK = 0 And mtLI > 0 Then
            If Abs(mtA - mtPrevS) > mtWorstNear * 1.5 + 0.005 Then mtLStepBad = mtLStepBad + 1 : Print "      step at the switch to " + mtLCue(mtLI) + ":" + Str$(Abs(mtA - mtPrevS))
        End If
        mtPrevS = mtA
        mtLWin = mtLWin + CDbl(mtS) * mtS : mtLWinN = mtLWinN + 1
        If mtLWinN = 2205 Then
            ' (the first second is the launch fade-in from nothing)
            If Sqr(mtLWin / mtLWinN) < 0.002 And (mtLI > 0 Or mtK > SAMPLE_RATE) Then mtLGap = mtLGap + 1 Else mtLGap = 0
            If mtLGap > mtLGapMax Then mtLGapMax = mtLGap
            mtLWin = 0 : mtLWinN = 0
        End If
    Next mtK
    ' the worst step the music makes by itself just before the next switch
    mtWorstNear = 0
    For mtK = 0 To 1999
        mtS = MUS_MusicSample!
        mtA = musLastVox + musTail
        If Abs(mtA - mtPrevS) > mtWorstNear Then mtWorstNear = Abs(mtA - mtPrevS)
        mtPrevS = mtA
    Next mtK
Next mtLI
MT_Assert mtLGapMax <= 1, "no silence over 50 ms anywhere from launch to the stage crawl (longest" + Str$(mtLGapMax * 50) + " ms)"
MT_Assert mtLSame, "setting the cue already playing (intro crawl, back from About) doesn't restart it"
MT_Assert mtLStepBad = 0, "no step at any switch on the way"
MT_Assert musCueXf(MT_CueIdx%("crawl")) >= 500 And musCueXf(MT_CueIdx%("emperor")) >= 500 And musCueXf(MT_CueIdx%("title")) >= 500, "the launch-flow cues (crawl, emperor, title) crossfade over at least 0.5 s"

' ── cost: the mixer runs this every sample, so the heaviest cue must render far faster than real time ──
' ── #481: SEQ changes (^ * / @), candidate scores over music.mus, MUS_JumpCue, mute ──
Print "--- SEQ changes and candidate scores (#481) ---"
Dim mtShipCues As Integer, mtShipSeqs As Integer, mtLF As String, mtOk As Integer, mtSq As Integer, mtB As Integer
mtShipCues = musCueCnt : mtShipSeqs = musSeqCnt : mtLF = Chr$(10)
mtOk = MUS_LoadOverlay%("SEQ mt_a C4 2  E4@50 4" + mtLF + "SEQ mt_b +mt_a^12*2@50" + mtLF + "SEQ mt_c +mt_a/2^-12")
MT_Assert mtOk, "a candidate score with ^ * / @ changes loads (" + musLoadErrMsg$ + ")"
mtSq = MUS_FindSeq%("mt_b") : mtB = musSeqBase(mtSq)
MT_Assert musSeqLen(mtSq) = 2 And Abs(musNF(mtB) - 523.25) < 0.05 And Abs(musNF(mtB + 1) - 659.26) < 0.05, "+mt_a^12 is an octave up"
MT_Assert musND(mtB) = 4 And musND(mtB + 1) = 8, "*2 doubles every duration"
MT_Assert Abs(musNV(mtB) - 0.5) < 0.001 And Abs(musNV(mtB + 1) - 0.25) < 0.001, "@50 halves every velocity"
mtSq = MUS_FindSeq%("mt_c") : mtB = musSeqBase(mtSq)
MT_Assert musND(mtB) = 1 And musND(mtB + 1) = 2 And Abs(musNF(mtB) - 130.81) < 0.05, "/2 halves every duration, in any order with ^"
MT_Assert MUS_LoadOverlay%("SEQ mt_a C4 2  E4 3" + mtLF + "SEQ mt_d +mt_a/2") = 0, "/2 of an odd duration is refused"
MT_Assert MUS_LoadOverlay%("SEQ mt_a C4 2" + mtLF + "SEQ mt_d +mt_a*0") = 0, "*0 is refused"
MT_Assert MUS_LoadOverlay%("SEQ mt_a C4 2" + mtLF + "SEQ mt_d +mt_a@200") = 0, "@200 is refused"
MT_Assert MUS_LoadOverlay%("SEQ mt_a C4@120 2" + mtLF + "SEQ mt_d +mt_a@130") = 0, "a velocity raised over 150 is refused"
MT_Assert MUS_LoadOverlay%("SEQ mt_a C4 2" + mtLF + "SEQ mt_d +mt_a^x") = 0, "a change that isn't a number is refused"
mtOk = MUS_LoadOverlay%("CUE dock 100" + mtLF + "VOICE dlead dock_lead" + mtLF + "SEQ dock_arp +dock_arp^12")
MT_Assert mtOk And musCueCnt = mtShipCues And musCueBPM(MT_CueIdx%("dock")) = 100 And musCueVCnt(MT_CueIdx%("dock")) = 1, "a candidate CUE replaces the shipped one of that name"
MT_Assert musSeqCnt = mtShipSeqs + 0 And Abs(musNF(musSeqBase(MUS_FindSeq%("dock_arp"))) - MUS_NoteFreq!("F6")) < 0.1, "a candidate SEQ replaces the shipped one, reading it while it does"
MT_Assert MUS_LoadOverlayFile%("no/such/file.mus") = 0, "a missing candidate file is refused"
mtOk = MUS_LoadOverlay%("")
musLOverlay = 0 : MUS_Parse "SEQ theme1 C4 1" + mtLF + "INST dlead 0.01 0 0 0.5"
MT_Assert musLoadErrs = 2, "music.mus itself may not define a name twice (" + LTrim$(Str$(musLoadErrs)) + " errors)"
mtOk = MUS_LoadOverlay%("")
MT_Assert mtOk And musCueCnt = mtShipCues And musSeqCnt = mtShipSeqs, "back to the shipped score: the same cues and SEQs"
mtSame = -1
MT_Silence : MUS_SetCue "boss3"
For mtK = 0 To 9999
    If MUS_MusicSample! <> mtFirst(mtK) Then mtSame = 0
Next mtK
MT_Assert mtSame, "the shipped score renders the same after a candidate was loaded and dropped"

' the shipped combat cue's voices: each candidate's combat cue keeps the same arrangement
Dim mtGameC As Integer, mtGameN As Integer, mtGInst(0 To MUS_CUE_VMAX - 1) As Integer, mtGSeq(0 To MUS_CUE_VMAX - 1) As Integer
Dim mtGDrum As Integer, mtGDrumGain As Single, mtArr As Integer, mtLeadV As Integer, mtCountV As Integer
Dim mtClash As Integer, mtClashAt As String
mtGameC = MT_CueIdx%("game") : mtGameN = musCueVCnt(mtGameC)
mtGDrum = musCueDrum(mtGameC) : mtGDrumGain = musCueDrumGain(mtGameC)
For mtV = 0 To mtGameN - 1
    mtGInst(mtV) = musCueInst(mtGameC, mtV) : mtGSeq(mtV) = musCueSeq(mtGameC, mtV)
Next mtV

' each theme candidate: loads, its cues fit the limits, and the combat cue carries the theme
Dim mtTi As Integer, mtTxt As String, mtTc As Integer, mtTn As String
For mtTi = 1 To 3
    Select Case mtTi
        Case 1 : mtTxt = _EMBEDDED$("MTTHEME1")
        Case 2 : mtTxt = _EMBEDDED$("MTTHEME2")
        Case 3 : mtTxt = _EMBEDDED$("MTTHEME3")
    End Select
    mtTn = "theme" + LTrim$(Str$(mtTi))
    mtOk = MUS_LoadOverlay%(mtTxt)
    MT_Assert mtOk, "assets/music/" + mtTn + ".mus loads over music.mus (" + musLoadErrMsg$ + ")"
    For mtTc = 0 To 1
        If mtTc = 0 Then mtC = MT_CueIdx%("game") Else mtC = MT_CueIdx%("theme")
        If mtC < 0 Then
            MT_Assert 0, mtTn + ": has its game and theme cues"
        Else
            MT_CheckCue mtC, mtTn + " " + musCueN$(mtC)
            MT_Assert MT_HasMotif%(mtC, MUS_FindSeq%(mtTn), 6, -1), mtTn + " " + musCueN$(mtC) + ": a voice states the theme's head (its first 6 notes, any key or speed)"
            If mtTc = 0 Then
                mtArr = (musCueVCnt(mtC) = mtGameN And musCueDrum(mtC) = mtGDrum And musCueDrumGain(mtC) = mtGDrumGain)
                mtLeadV = -1 : mtCountV = -1
                If mtArr Then
                    For mtV = 0 To mtGameN - 1
                        If musCueInst(mtC, mtV) <> mtGInst(mtV) Then mtArr = 0
                        If mtGSeq(mtV) <> MUS_FindSeq%("game_lead") And mtGSeq(mtV) <> MUS_FindSeq%("game_count") And musCueSeq(mtC, mtV) <> mtGSeq(mtV) Then mtArr = 0
                        If musCueInst(mtC, mtV) = MUS_FindInst%("glead") Then mtLeadV = mtV
                        If musCueInst(mtC, mtV) = MUS_FindInst%("gcount") Then mtCountV = mtV
                    Next mtV
                End If
                MT_Assert mtArr, mtTn + " game: the shipped " + LTrim$(Str$(mtGameN)) + " voices and drums, on the same instruments (" + LTrim$(Str$(musCueVCnt(mtC))) + "), bass, pads and drums unchanged"
                mtClashAt = ""
                If mtLeadV >= 0 And mtCountV >= 0 Then mtClash = MT_Clashes%(mtC, mtLeadV, mtCountV, mtClashAt) Else mtClash = -1
                MT_Assert mtClash = 0, mtTn + " game: the counter-line makes no 2nd, 7th or tritone with the lead on any beat (" + LTrim$(Str$(mtClash)) + " at steps" + mtClashAt + ")"
            End If
        End If
    Next mtTc
Next mtTi

' the A/B score: assets/music/previous-levels.mus makes every level cue play the game cue
mtOk = MUS_LoadOverlay%(_EMBEDDED$("MTPREVLV"))
MT_Assert mtOk, "assets/music/previous-levels.mus loads over music.mus (" + musLoadErrMsg$ + ")"
mtGameC = MT_CueIdx%("game")
For mtLv = 1 To 6
    If mtLv <> 4 Then
        mtC = MT_CueIdx%("lvl" + LTrim$(Str$(mtLv)))
        mtArr = (mtC >= 0)
        If mtArr Then
            mtArr = (musCueBPM(mtC) = musCueBPM(mtGameC) And musCueDiv(mtC) = musCueDiv(mtGameC) And musCueVCnt(mtC) = musCueVCnt(mtGameC) And musCueDrum(mtC) = musCueDrum(mtGameC) And musCueDrumGain(mtC) = musCueDrumGain(mtGameC))
            If mtArr Then
                For mtV = 0 To musCueVCnt(mtC) - 1
                    If musCueInst(mtC, mtV) <> musCueInst(mtGameC, mtV) Or musCueSeq(mtC, mtV) <> musCueSeq(mtGameC, mtV) Then mtArr = 0
                Next mtV
            End If
        End If
        MT_Assert mtArr, "previous-levels.mus: lvl" + LTrim$(Str$(mtLv)) + " plays exactly the game cue"
    End If
Next mtLv
' the level checks can fail: Pursuit's opening is not Signal's head, and the shipped game bass
' under Signal clashes with it
MT_Assert MT_HasMotif%(mtGameC, MUS_FindSeq%("sig_head"), 6, 0) = 0, "the motif check tells themes apart: game (Pursuit) does not state sig_head"
mtOk = MUS_LoadOverlay%("CUE mt_clash 140" + mtLF + "VOICE gbass game_bass" + mtLF + "VOICE glead theme1")
mtClashAt = ""
mtCl = 0 : If mtOk Then mtCl = MT_Clashes%(MT_CueIdx%("mt_clash"), 1, 0, mtClashAt)
MT_Assert mtCl > 0, "the clash check finds the shipped game bass under Signal (steps" + mtClashAt + ")"
mtOk = MUS_LoadOverlay%("")

' ── #481: level 4. asteroid keeps its drone as it was and sets Signal's head over it, slow, low and
' dark, with a heartbeat pulse and one voice that is allowed to clash. assets/music/asteroid-dread2.mus
' is the second dread candidate and previous-asteroid.mus the cue before #481. Every added voice has a
' role named by its INST: ahead* states the head, apulse* is the pulse, atense* is the tension voice. ──
Print "--- level 4: asteroid (#481) ---"
Dim mtAst As Integer, mtAstSig As String, mtAstPrev As Single, mtAstQuiet As Single
mtOk = MUS_LoadOverlay%(_EMBEDDED$("MTPREVAST"))
MT_Assert mtOk, "assets/music/previous-asteroid.mus loads over music.mus (" + musLoadErrMsg$ + ")"
mtC = MT_CueIdx%("asteroid")
mtAstSig = MT_CueSig$(mtC, 5)
MT_Assert musCueVCnt(mtC) = 5, "previous-asteroid.mus: the drone's bass, four pad notes and the hi-hat (" + LTrim$(Str$(musCueVCnt(mtC))) + " voices)"
MT_CheckCue mtC, "previous-asteroid asteroid"
mtAstPrev = mtCheckRms
mtOk = MUS_LoadOverlay%("")
mtAstQuiet = 1
For mtLv = 1 To 6
    If mtLv <> 4 Then
        mtC = MT_CueIdx%("lvl" + LTrim$(Str$(mtLv)))
        If mtC >= 0 Then
            If mtRms(mtC) < mtAstQuiet Then mtAstQuiet = mtRms(mtC)
        End If
    End If
Next mtLv
mtAst = MT_CueIdx%("asteroid")
MT_CheckDread mtAst, "asteroid", mtAstSig, mtAstPrev, mtAstQuiet, -1
mtOk = MUS_LoadOverlay%(_EMBEDDED$("MTASTDR2"))
MT_Assert mtOk, "assets/music/asteroid-dread2.mus loads over music.mus (" + musLoadErrMsg$ + ")"
MT_CheckDread MT_CueIdx%("asteroid"), "asteroid-dread2.mus", mtAstSig, mtAstPrev, mtAstQuiet, 0
mtOk = MUS_LoadOverlay%("")

' the role checks can fail: the shape check tells themes apart, Signal's head untransposed is off
' the Am drone's key and off its chord on the downbeat, and a pulse on A1 clashes with the bass's G2
MT_Assert MT_ShapeIn%(MT_CueIdx%("game"), mtHead, 6) = 0, "the head-shape check tells themes apart: game (Pursuit) has no statement of sig_head's contour and rhythm"
mtOk = MUS_LoadOverlay%("CUE mt_padclash 70" + mtLF + "VOICE abass ast_bass" + mtLF + "CHORD am_belt" + mtLF + "VOICE ahead sig_head")
mtC = MT_CueIdx%("mt_padclash")
mtClAt = "" : mtCl = 0 : If mtOk Then mtCl = MT_OffScale%(mtC, 4, mtClAt)
MT_Assert mtCl > 0, "the key check finds sig_head untransposed off A minor over the Am pad (steps" + mtClAt + ")"
mtClAt = "" : mtCl = 0 : If mtOk Then mtCl = MT_StrongOffChord%(mtC, 4, mtClAt)
MT_Assert mtCl > 0, "the strong-beat check finds it off the pad's chord on beats 1 and 3 (steps" + mtClAt + ")"
mtOk = MUS_LoadOverlay%("SEQ mt_pulse  A1 3  R 5" + mtLF + "CUE mt_pulseclash 70" + mtLF + "VOICE abass ast_bass" + mtLF + "VOICE apulse mt_pulse")
mtClAt = "" : mtCl = 0 : If mtOk Then mtCl = MT_Clashes%(MT_CueIdx%("mt_pulseclash"), 1, 0, mtClAt)
MT_Assert mtCl > 0, "the pulse clash check finds a pulse on A1 against the bass's G2 (steps" + mtClAt + ")"
mtOk = MUS_LoadOverlay%("")

' MUS_JumpCue lands every voice and the drums where playing from the start would have them
Dim mtJs As Long, mtJBad As Integer, mtJIdx(0 To MUS_VOICE_MAX - 1) As Integer, mtJCnt(0 To MUS_VOICE_MAX - 1) As Long
Dim mtJDs As Integer, mtJDt As Long
For mtJs = 1 To 270 Step 53
    MT_Silence : MUS_SetCue "game"
    For mtK = 1 To mtJs * musStepDur : mtS = MUS_MusicSample! : Next mtK
    For mtV = 0 To musVoiceCnt - 1 : mtJIdx(mtV) = musVoice(mtV).noteIdx : mtJCnt(mtV) = musVoice(mtV).count : Next mtV
    mtJDs = musDrumStep : mtJDt = musDrumTick
    MT_Silence : MUS_JumpCue "game", mtJs, 40
    For mtV = 0 To musVoiceCnt - 1
        If musVoice(mtV).noteIdx <> mtJIdx(mtV) Or musVoice(mtV).count <> mtJCnt(mtV) Then mtJBad = mtJBad + 1
    Next mtV
    If musDrumStep <> mtJDs Or musDrumTick <> mtJDt Or musCuePos <> mtJs * musStepDur Then mtJBad = mtJBad + 1
Next mtJs
MT_Assert mtJBad = 0, "MUS_JumpCue to step n matches n steps played from the start (" + LTrim$(Str$(mtJBad)) + " mismatches)"
MT_Silence : MUS_SetCue "game" : mtLen = musCurCue
MUS_JumpCue "game", 0, 40
MT_Assert musCurCue = mtLen And musXfT = 0 And musCuePos = 0, "MUS_JumpCue restarts the cue that is playing"

' ── #538: the cantina's song in three speeds, switched at a bar line by MUS_NextBar ──
Print "--- the cantina's song (#538) ---"
Dim mtCa(1 To 3) As Integer, mtCaI As Integer, mtCaBad As Integer, mtCaCross As Integer, mtCaAt As Long, mtCaWait As Long
Dim mtCaStep As Long, mtCaBar As Long, mtCaWorst As Single, mtCaKick As Single
For mtCaI = 1 To 3
    mtCa(mtCaI) = MT_CueIdx%("cantina" + Mid$("123", mtCaI, -(mtCaI > 1)))
Next mtCaI
MT_Assert musCueBPM(mtCa(1)) = 120 And musCueBPM(mtCa(2)) = 138 And musCueBPM(mtCa(3)) = 156, "cantina, cantina2 and cantina3 play at 120, 138 and 156 BPM"
MT_Assert mtRms(mtCa(1)) < mtRms(mtCa(2)) And mtRms(mtCa(2)) < mtRms(mtCa(3)), "they get fuller as they speed up"
For mtCaI = 1 To 3
    If musCueVCnt(mtCa(mtCaI)) > 8 Or musCueDrum(mtCa(mtCaI)) <> musCueDrum(mtCa(1)) Or musCueDiv(mtCa(mtCaI)) <> 4 Then mtCaBad = mtCaBad + 1
    If MT_LoopSteps&(mtCa(mtCaI)) <> MT_LoopSteps&(mtCa(1)) Then mtCaBad = mtCaBad + 1
    For mtV = 0 To musCueVCnt(mtCa(mtCaI)) - 1
        If musCueTmpl(mtCa(mtCaI), mtV).isPad Then
            mtCaBad = mtCaBad + 1
        Else
            If mtV < musCueVCnt(mtCa(1)) Then If musCueSeq(mtCa(mtCaI), mtV) <> musCueSeq(mtCa(1), mtV) Then mtCaBad = mtCaBad + 1
            mtCaAt = 0
            For mtN = 0 To musCueTmpl(mtCa(mtCaI), mtV).seqLen - 1
                mtB = musCueTmpl(mtCa(mtCaI), mtV).seqBase + mtN
                If musNF(mtB) > 0 And mtCaAt \ 16 <> (mtCaAt + musND(mtB) - 1) \ 16 Then mtCaCross = mtCaCross + 1
                mtCaAt = mtCaAt + musND(mtB)
            Next mtN
        End If
    Next mtV
Next mtCaI
MT_Assert mtCaBad = 0, "they share their SEQs, drums and loop length, with at most 8 voices and no CHORD"
MT_Assert mtCaCross = 0, "no note sounds across a bar line, so the switch cuts none (" + LTrim$(Str$(mtCaCross)) + ")"
For mtCaI = 1 To 2
    mtCaStep = 37 + 300 * (mtCaI - 1)
    MT_Silence : MUS_SetCue musCueN$(mtCa(mtCaI))
    For mtK = 1 To mtCaStep * musStepDur : mtS = MUS_MusicSample! : Next mtK
    mtCaBar = 16 * musStepDur
    mtCaWait = mtCaBar - musCuePos Mod mtCaBar
    MUS_NextBar musCueN$(mtCa(mtCaI + 1))
    MT_Assert musCurCue = mtCa(mtCaI), musCueN$(mtCa(mtCaI)) + ": asked mid-bar, it plays on"
    mtPrevS = musLastVox + musTail
    For mtK = 1 To mtCaWait : mtS = MUS_MusicSample! : mtPrevS = musLastVox + musTail : Next mtK
    MT_Assert musCurCue = mtCa(mtCaI), "to the end of the bar"
    mtS = MUS_MusicSample!
    mtCaWorst = Abs(musLastVox + musTail - mtPrevS)
    MT_Assert musCurCue = mtCa(mtCaI + 1) And (musCuePos - 1) \ musStepDur = (mtCaStep \ 16 + 1) * 16, "then " + musCueN$(mtCa(mtCaI + 1)) + " takes over on the bar line at the same step (" + LTrim$(Str$((musCuePos - 1) \ musStepDur)) + ")"
    MT_Assert musDrumStep = (musCuePos - 1) \ musStepDur And musBarCue = -1, "its drums are at that step too, and the switch is done"
    MT_Assert mtCaWorst < 0.01, "without a click (step" + Str$(mtCaWorst) + ")"
    mtCaKick = musDkGain(0)
    MT_Assert musDkPos(0) = 1 And Abs(mtCaKick - musDrumGain) < 0.001, "the bar line's kick hits in full"
Next mtCaI
MUS_NextBar "cantina" : MUS_NextBar "cantina3"
MT_Assert musBarCue = -1, "asking for the playing cue calls the switch off"
MT_Silence : MUS_NextBar "cantina2"
MT_Assert musCurCue = mtCa(2), "with nothing playing it starts at once"

' a muted voice is silent; nothing is muted unless a tool asks
MT_Silence : MUS_SetCue "emperor"
For mtV = 0 To musVoiceCnt - 1 : musMute(mtV) = -1 : Next mtV
mtPk = 0
For mtK = 0 To 20000 : mtS = MUS_MusicSample! : If Abs(mtS) > mtPk Then mtPk = Abs(mtS)
Next mtK
For mtV = 0 To musVoiceCnt - 1 : musMute(mtV) = 0 : Next mtV
MT_Assert mtPk = 0, "every voice muted: silence"

' ── #493: a boss's death fades its cue out over the 75-frame transition (MUS_FadeOut, one
' MUS_FadeTick a game frame), the cue never switches meanwhile, and the arrival cue plays at full gain ──
Print "--- boss defeat fade-out (#493) ---"
Dim mtFfr As Integer, mtFk As Long, mtFspf As Long, mtFs As Single, mtFacc As Double, mtFfull As Double, mtFlast As Double
Dim mtFprev As Single, mtFmono As Integer, mtFcue As Integer, mtFstay As Integer, mtFpl As Double, mtFref As Double
mtFspf = SAMPLE_RATE \ 60
MT_Silence : MUS_FadeTick
MT_Assert musFadeGain = 1 And musFadeCur = 1, "no fade running: MUS_FadeTick leaves the gain at 1"
MUS_SetCue "boss3" : mtFcue = musCurCue
For mtFk = 1 To SAMPLE_RATE : mtFs = MUS_MusicSample! : Next mtFk
mtFacc = 0
For mtFk = 1 To SAMPLE_RATE : mtFs = MUS_MusicSample! : mtFacc = mtFacc + CDbl(mtFs) * mtFs : Next mtFk
mtFfull = Sqr(mtFacc / SAMPLE_RATE)
MUS_FadeOut 75
mtFprev = 1 : mtFmono = -1 : mtFstay = -1
For mtFfr = 1 To 75
    MUS_FadeTick
    If musFadeGain > mtFprev Or musFadeGain < 0 Then mtFmono = 0
    mtFprev = musFadeGain
    If mtFfr = 37 And (musFadeGain < 0.45 Or musFadeGain > 0.55) Then mtFmono = 0
    If musCurCue <> mtFcue Then mtFstay = 0
    mtFacc = 0
    For mtFk = 1 To mtFspf : mtFs = MUS_MusicSample! : mtFacc = mtFacc + CDbl(mtFs) * mtFs : Next mtFk
    If mtFfr = 75 Then mtFlast = Sqr(mtFacc / mtFspf)
Next mtFfr
MT_Assert mtFmono, "the fade's gain falls from 1 every frame, through about half at frame 37"
MT_Assert musFadeGain = 0 And musFadeCur < 0.01, "after 75 frames the gain is 0 (applied" + Str$(musFadeCur) + ")"
MT_Assert mtFstay, "the boss cue plays (fading) through the whole transition: no switch to another cue"
MT_Assert mtFfull > 0.01 And mtFlast < mtFfull * 0.02, "the last frame of the transition is near silent (rms" + Str$(mtFlast) + " vs" + Str$(mtFfull) + " at full)"
MUS_SetCue "planet"
MT_Assert musFadeGain = 1 And musFadeCur = 1 And musCueN$(musCurCue) = "planet", "the arrival cue starts at full gain"
For mtFk = 1 To SAMPLE_RATE \ 2 : mtFs = MUS_MusicSample! : Next mtFk
mtFacc = 0
For mtFk = 1 To SAMPLE_RATE : mtFs = MUS_MusicSample! : mtFacc = mtFacc + CDbl(mtFs) * mtFs : Next mtFk
mtFpl = Sqr(mtFacc / SAMPLE_RATE)
MT_Silence : MUS_SetCue "planet"
For mtFk = 1 To SAMPLE_RATE \ 2 : mtFs = MUS_MusicSample! : Next mtFk
mtFacc = 0
For mtFk = 1 To SAMPLE_RATE : mtFs = MUS_MusicSample! : mtFacc = mtFacc + CDbl(mtFs) * mtFs : Next mtFk
mtFref = Sqr(mtFacc / SAMPLE_RATE)
MT_Assert mtFref > 0.01 And Abs(mtFpl - mtFref) < mtFref * 0.01, "after the fade the arrival cue is as loud as it starts from silence (rms" + Str$(mtFpl) + " vs" + Str$(mtFref) + ")"
MT_Silence

Print "--- the music held quiet ---"
Dim mtQpos As Long, mtQstep As Single, mtQwas As Single, mtQs As Single, mtQbig As Single, mtQfull As Single
MT_Silence : MUS_SetCue "planet"
For mtFk = 1 To 3 * SAMPLE_RATE
    mtQs = MUS_MusicSample!
    If mtFk > 1 And Abs(mtQs - mtQwas) > mtQfull Then mtQfull = Abs(mtQs - mtQwas)
    mtQwas = mtQs
Next mtFk
MT_Silence : MUS_SetCue "planet"
For mtFk = 1 To SAMPLE_RATE : mtQwas = MUS_QuietSample! : Next mtFk
MT_Assert musCuePos = SAMPLE_RATE And musQuietAt = 0, "music that isn't quiet plays as it is"
musQuiet = -1
For mtFk = 1 To MUS_QUIET_SEC * SAMPLE_RATE + 2
    mtQs = MUS_QuietSample!
    If Abs(mtQs - mtQwas) > mtQbig Then mtQbig = Abs(mtQs - mtQwas)
    mtQwas = mtQs
Next mtFk
mtQpos = musCuePos : mtQstep = 0
For mtFk = 1 To SAMPLE_RATE : mtQstep = mtQstep + Abs(MUS_QuietSample!) : Next mtFk
MT_Assert mtQwas = 0 And mtQstep = 0 And musCuePos = mtQpos, "quiet: it fades out and holds its place in the song"
musQuiet = 0
For mtFk = 1 To SAMPLE_RATE
    mtQs = MUS_QuietSample!
    If Abs(mtQs - mtQwas) > mtQbig Then mtQbig = Abs(mtQs - mtQwas)
    mtQwas = mtQs
Next mtFk
MT_Assert musQuietAt = 0 And Abs(musCuePos - mtQpos - SAMPLE_RATE) <= 1 And musCueN$(musCurCue) = "planet", "and goes on from there"
MT_Assert mtQbig < mtQfull * 1.5, "with no click on the way (" + LTrim$(Str$(mtQbig)) + " against " + LTrim$(Str$(mtQfull)) + ")"
MT_Silence

Print "--- cost ---"
Dim mtT0 As Double, mtT1 As Double, mtHeavy As Integer, mtMost As Integer
For mtC = 0 To musCueCnt - 1
    If musCueVCnt(mtC) > mtMost Then mtMost = musCueVCnt(mtC) : mtHeavy = mtC
Next mtC
MT_Silence : MUS_SetCue musCueN$(mtHeavy)
mtT0 = Timer(0.001)
For mtK = 0 To 10 * SAMPLE_RATE - 1 : mtS = MUS_MusicSample! : Next mtK
mtT1 = Timer(0.001)
If mtT1 < mtT0 Then mtT1 = mtT1 + 86400
Print "      10 s of '" + musCueN$(mtHeavy) + "' (" + LTrim$(Str$(mtMost)) + " voices) rendered in" + Str$(Int((mtT1 - mtT0) * 1000)) + " ms"
MT_Assert mtT1 - mtT0 < 5, "the heaviest cue renders at least 2x faster than real time"

Print ""
Print "=== " + LTrim$(Str$(mtPassed + mtFailed)) + " tests: " + LTrim$(Str$(mtPassed)) + " passed, " + LTrim$(Str$(mtFailed)) + " failed ==="
If mtFailed > 0 Then System 1 Else System 0

' Static and rendered checks of one cue loaded from a candidate score: seams, step and loop
' length, the same loudness and peak limits as the shipped cues, and every note starting and ending
' at zero (no clicks), as the shipped cues are checked.
Sub MT_CheckCue (mccC As Integer, mccName As String)
    Dim mccLoop As Long, mccV As Integer, mccSeam As Integer, mccK As Long, mccS As Single, mccPk As Single
    Dim mccSum As Double, mccLen As Long, mccNaN As Long, mccRms As Single
    Dim mccPrevSnd(0 To MUS_VOICE_MAX - 1) As Integer, mccPrevIdx(0 To MUS_VOICE_MAX - 1) As Integer, mccSince(0 To MUS_VOICE_MAX - 1) As Long
    Dim mccH1(0 To MUS_VOICE_MAX - 1) As Single, mccH2(0 To MUS_VOICE_MAX - 1) As Single, mccO As Single, mccSnd As Integer
    Dim mccEdgeBad As Long, mccEdgeWorst As Single, mccEdges As Long
    mccSeam = -1
    mccLoop = MT_LoopSteps&(mccC)
    For mccV = 0 To musCueVCnt(mccC) - 1
        If musCueTmpl(mccC, mccV).isPad = 0 Then
            If mccLoop Mod MT_VoiceSteps&(mccC, mccV) <> 0 Then mccSeam = 0
        End If
    Next mccV
    If musCueDrum(mccC) >= 0 Then
        If mccLoop Mod musDrumLen(musCueDrum(mccC)) <> 0 Then mccSeam = 0
    End If
    MT_Assert mccSeam, mccName + ": every voice and the drums loop a whole number of times per " + LTrim$(Str$(mccLoop)) + "-step loop"
    MUS_Reset
    MUS_SetCue musCueN$(mccC)
    mccLen = CLng((mccLoop * musStepDur / SAMPLE_RATE + 1) * SAMPLE_RATE)
    If mccLen > 70 * SAMPLE_RATE Then mccLen = 70 * SAMPLE_RATE
    For mccV = 0 To musVoiceCnt - 1
        mccPrevIdx(mccV) = musVoice(mccV).noteIdx : mccSince(mccV) = 99
    Next mccV
    For mccK = 0 To mccLen - 1
        mccS = MUS_MusicSample!
        If (Abs(mccS) <= 10) = 0 Then mccNaN = mccNaN + 1
        If Abs(mccS) > mccPk Then mccPk = Abs(mccS)
        If mccK >= SAMPLE_RATE Then mccSum = mccSum + CDbl(mccS) * mccS
        For mccV = 0 To musVoiceCnt - 1
            If musVoice(mccV).isPad = 0 Then
                mccO = musVoice(mccV).lastOut
                mccSnd = (musVoice(mccV).count > musVoice(mccV).gateOff And musVoice(mccV).freq > 0)
                If musVoice(mccV).noteIdx <> mccPrevIdx(mccV) Or (mccPrevSnd(mccV) <> 0 And mccSnd = 0) Then
                    mccEdges = mccEdges + 1
                    If Abs(mccH1(mccV)) > mccEdgeWorst Then mccEdgeWorst = Abs(mccH1(mccV))
                    If Abs(mccH2(mccV)) > mccEdgeWorst Then mccEdgeWorst = Abs(mccH2(mccV))
                    If Abs(mccH1(mccV)) > 0.003 Or Abs(mccH2(mccV)) > 0.003 Then mccEdgeBad = mccEdgeBad + 1
                End If
                If musVoice(mccV).noteIdx <> mccPrevIdx(mccV) Then mccSince(mccV) = 0
                If mccSince(mccV) < 3 Then
                    If Abs(mccO) > mccEdgeWorst Then mccEdgeWorst = Abs(mccO)
                    If Abs(mccO) > 0.003 Then mccEdgeBad = mccEdgeBad + 1
                End If
                mccSince(mccV) = mccSince(mccV) + 1
                mccH2(mccV) = mccH1(mccV) : mccH1(mccV) = mccO
                mccPrevSnd(mccV) = mccSnd : mccPrevIdx(mccV) = musVoice(mccV).noteIdx
            End If
        Next mccV
    Next mccK
    mccRms = Sqr(mccSum / (mccLen - SAMPLE_RATE))
    mtCheckRms = mccRms
    Print "      " + mccName + Str$(musCueBPM(mccC)) + " bpm  " + LTrim$(Str$(musCueVCnt(mccC))) + " voices  peak" + Str$(mccPk) + "  rms" + Str$(mccRms) + "  note edges" + Str$(mccEdges)
    MT_Assert mccNaN = 0 And mccPk < 1.0, mccName + ": no NaN, peak under full scale (" + LTrim$(Str$(mccPk)) + ")"
    MT_Assert mccRms > 0.025 And mccRms < 0.12, mccName + ": RMS 0.025..0.12 (" + LTrim$(Str$(mccRms)) + ")"
    MT_Assert mccEdgeBad = 0 And mccEdges > 0, mccName + ": every note of every voice starts and ends at zero (worst edge sample" + Str$(mccEdgeWorst) + ")"
End Sub

' The frequency voice mfV of cue mfC plays at step mfStep of the cue (0 for a rest).
Function MT_FreqAt! (mfC As Integer, mfV As Integer, mfStep As Long)
    Dim mfN As Integer, mfT As Long, mfS As Long
    mfS = mfStep Mod MT_VoiceSteps&(mfC, mfV)
    For mfN = 0 To musCueTmpl(mfC, mfV).seqLen - 1
        mfT = mfT + musND(musCueTmpl(mfC, mfV).seqBase + mfN)
        If mfS < mfT Then MT_FreqAt! = musNF(musCueTmpl(mfC, mfV).seqBase + mfN) : Exit Function
    Next mfN
End Function

' -1 if some sequenced voice of cue mhC plays the first mhK notes of SEQ mhS with the same
' intervals, and with mhRhythm also the same duration ratios: the motif in any key, at any speed
' (with mhRhythm = 0 in any rhythm too). Rests break a match.
Function MT_HasMotif% (mhC As Integer, mhS As Integer, mhK As Integer, mhRhythm As Integer)
    Dim mhV As Integer, mhB As Integer, mhN As Integer, mhI As Integer, mhJ As Integer, mhOk As Integer
    Dim mhR As Single, mhD As Single, mhSb As Integer
    If mhS < 0 Then Exit Function
    If musSeqLen(mhS) < mhK Then Exit Function
    mhSb = musSeqBase(mhS)
    For mhV = 0 To musCueVCnt(mhC) - 1
        If musCueTmpl(mhC, mhV).isPad = 0 Then
            mhB = musCueTmpl(mhC, mhV).seqBase : mhN = musCueTmpl(mhC, mhV).seqLen
            For mhI = 0 To mhN - mhK
                mhOk = -1
                If musNF(mhB + mhI) <= 0 Then mhOk = 0
                If mhOk Then
                    mhR = musNF(mhB + mhI) / musNF(mhSb)
                    mhD = musND(mhB + mhI) / musND(mhSb)
                    For mhJ = 1 To mhK - 1
                        If musNF(mhB + mhI + mhJ) <= 0 Or musNF(mhSb + mhJ) <= 0 Then mhOk = 0 : Exit For
                        If Abs(musNF(mhB + mhI + mhJ) / musNF(mhSb + mhJ) - mhR) > 0.002 * mhR Then mhOk = 0 : Exit For
                        If mhRhythm And Abs(musND(mhB + mhI + mhJ) / musND(mhSb + mhJ) - mhD) > 0.0001 Then mhOk = 0 : Exit For
                    Next mhJ
                End If
                If mhOk Then MT_HasMotif% = -1 : Exit Function
            Next mhI
        End If
    Next mhV
End Function

' The beats of cue mcC (every musCueDiv steps) on which voices mcA and mcB both sound and make a
' 2nd, 7th or tritone, in any octave; each such step is appended to mcAt.
Function MT_Clashes% (mcC As Integer, mcA As Integer, mcB As Integer, mcAt As String)
    Dim mcBeat As Long, mcFa As Single, mcFb As Single, mcIv As Integer, mcN As Integer
    For mcBeat = 0 To MT_LoopSteps&(mcC) - 1 Step musCueDiv(mcC)
        mcFa = MT_FreqAt!(mcC, mcA, mcBeat) : mcFb = MT_FreqAt!(mcC, mcB, mcBeat)
        If mcFa > 0 And mcFb > 0 Then
            mcIv = Abs(CInt(12 * Log(mcFa / mcFb) / Log(2))) Mod 12
            If mcIv = 1 Or mcIv = 2 Or mcIv = 6 Or mcIv = 10 Or mcIv = 11 Then mcN = mcN + 1 : mcAt = mcAt + Str$(mcBeat)
        End If
    Next mcBeat
    MT_Clashes% = mcN
End Function

' The beats of cue mpC on which voice mpV sounds a 2nd, 7th or tritone against any of the cue's pad
' notes, in any octave; each such step is appended to mpAt.
Function MT_PadClashes% (mpC As Integer, mpV As Integer, mpAt As String)
    Dim mpBeat As Long, mpF As Single, mpP As Integer, mpIv As Integer, mpN As Integer
    For mpBeat = 0 To MT_LoopSteps&(mpC) - 1 Step musCueDiv(mpC)
        mpF = MT_FreqAt!(mpC, mpV, mpBeat)
        If mpF > 0 Then
            For mpP = 0 To musCueVCnt(mpC) - 1
                If musCueTmpl(mpC, mpP).isPad Then
                    mpIv = Abs(CInt(12 * Log(mpF / musCueTmpl(mpC, mpP).freq) / Log(2))) Mod 12
                    If mpIv = 1 Or mpIv = 2 Or mpIv = 6 Or mpIv = 10 Or mpIv = 11 Then mpN = mpN + 1 : mpAt = mpAt + Str$(mpBeat) : Exit For
                End If
            Next mpP
        End If
    Next mpBeat
    MT_PadClashes% = mpN
End Function

' Everything that makes the first msN voices of cue msC sound as they do: tempo, crossfade, the drum
' pattern and gain, and each voice's instrument settings and notes (or pad note and level).
Function MT_CueSig$ (msC As Integer, msN As Integer)
    Dim msS As String, msV As Integer, msI As Integer, msD As Integer, msB As Integer
    msS = Str$(musCueBPM(msC)) + Str$(musCueDiv(msC)) + Str$(musCueXf(msC)) + Str$(musCueDrumGain(msC)) + " drums"
    msD = musCueDrum(msC)
    If msD >= 0 Then
        For msI = 0 To musDrumLen(msD) - 1 : msS = msS + Str$(musDrumPat(msD, msI)) : Next msI
    End If
    For msV = 0 To msN - 1
        If msV >= musCueVCnt(msC) Then Exit For
        msS = msS + " |" + Str$(musCueTmpl(msC, msV).isPad) + Str$(musCueTmpl(msC, msV).vol) + Str$(musCueTmpl(msC, msV).atk)
        If musCueTmpl(msC, msV).isPad Then
            msS = msS + Str$(musCueTmpl(msC, msV).freq)
        Else
            msS = msS + Str$(musCueTmpl(msC, msV).h2) + Str$(musCueTmpl(msC, msV).h3) + Str$(musCueTmpl(msC, msV).gate) + Str$(musCueTmpl(msC, msV).wave)
            msS = msS + Str$(musCueTmpl(msC, msV).atkN) + Str$(musCueTmpl(msC, msV).relN) + Str$(musCueTmpl(msC, msV).sus) + Str$(musCueTmpl(msC, msV).dk) + " notes"
            msB = musCueTmpl(msC, msV).seqBase
            For msI = 0 To musCueTmpl(msC, msV).seqLen - 1
                msS = msS + Str$(musNF(msB + msI)) + Str$(musND(msB + msI)) + Str$(musNV(msB + msI))
            Next msI
        End If
    Next msV
    MT_CueSig$ = msS
End Function

' The mus= of level mlN's first combat PLAY in sequence.txt (mlN = 0: the tutorial's); "" if none.
Function MT_LevelCue$ (mlN As Integer)
    Dim mlRest As String, mlLn As String, mlP As Integer, mlLvl As Integer, mlMus As String
    mlLvl = -1
    mlRest = _EMBEDDED$("SEQTXT")
    Do While Len(mlRest) > 0
        mlP = InStr(mlRest, Chr$(10))
        If mlP > 0 Then mlLn = Left$(mlRest, mlP - 1) : mlRest = Mid$(mlRest, mlP + 1) Else mlLn = mlRest : mlRest = ""
        mlLn = LTrim$(RTrim$(mlLn))
        If Right$(mlLn, 1) = Chr$(13) Then mlLn = RTrim$(Left$(mlLn, Len(mlLn) - 1))
        If Left$(mlLn, 6) = "level:" Then
            mlLvl = Val(Mid$(mlLn, 7))
        ElseIf Left$(mlLn, 5) = "NEXT " Then
            mlLvl = -1
        ElseIf Left$(mlLn, 5) = "PLAY " And InStr(mlLn, "type=combat") > 0 And InStr(mlLn, "mus=") > 0 Then
            If (mlN > 0 And mlLvl = mlN) Or (mlN = 0 And InStr(mlLn, "script=tutorial") > 0) Then
                mlMus = Mid$(mlLn, InStr(mlLn, "mus=") + 4) + " "
                MT_LevelCue$ = Left$(mlMus, InStr(mlMus, " ") - 1)
                Exit Function
            End If
        End If
    Loop
End Function

' Level 4's rules (#481) for cue mdC: the drone is exactly the cue before #481 (mdSig), and each voice
' added after it has a role named by its INST.
'   ahead*  (one voice) the statement: Signal's head in its contour and rhythm at least 3 times a
'           loop, the first within 20 s; with mdExact its exact intervals too. Every note in A minor
'           or its Phrygian Bb; on beats 1 and 3 only the pad's notes. Not checked against the bass:
'           the drone's own pad A sits a 2nd over the bass's G2.
'   apulse* no 2nd, 7th or tritone with the bass, the pad or the statement on any beat.
'   atense* the only voice allowed to clash, and it must: at least one 2nd, 7th or tritone. It
'           creeps in and out (attack and release >= 1 s, silent in at least a third of the bars)
'           and stays under the statement (INST volume <= 0.6 x).
' Then the candidate checks (seamless loop, no clicks, peak) and loudness: 0.98..1.35 x the cue before
' #481 (mdPrev) and no louder than the quietest other level cue (mdQuiet).
Sub MT_CheckDread (mdC As Integer, mdName As String, mdSig As String, mdPrev As Single, mdQuiet As Single, mdExact As Integer)
    Dim mdV As Integer, mdW As Integer, mdHead As Integer, mdStmt As Integer, mdPulse As Integer, mdTense As Integer
    Dim mdRole As String, mdNoRole As Integer, mdCnt As Integer, mdFirst As Long, mdStepSec As Single
    Dim mdN As Integer, mdAt As String, mdDiss As Integer, mdBars As Long, mdBar As Long, mdSt As Long, mdOn As Integer
    Dim mdQuietBars As Long, mdSlow As Integer, mdLoud As Integer, mdInst As Integer
    If mdC < 0 Then MT_Assert 0, mdName + ": has the asteroid cue" : Exit Sub
    mdHead = MUS_FindSeq%("sig_head")
    mdStmt = -1
    MT_Assert musCueVCnt(mdC) > 5 And MT_CueSig$(mdC, 5) = mdSig, mdName + ": the drone's bass, pads, drums and tempo are exactly previous-asteroid.mus's, the cue before #481"
    For mdV = 5 To musCueVCnt(mdC) - 1
        mdRole = MT_Role$(mdC, mdV)
        If mdRole = "statement" Then
            If mdStmt < 0 Then mdStmt = mdV Else mdNoRole = mdNoRole + 1
        ElseIf mdRole = "pulse" Then
            mdPulse = mdPulse + 1
        ElseIf mdRole = "tension" Then
            mdTense = mdTense + 1
        Else
            mdNoRole = mdNoRole + 1
        End If
    Next mdV
    MT_Assert mdNoRole = 0 And mdStmt >= 0 And mdPulse > 0 And mdTense > 0, mdName + ": the added voices are one statement (ahead*), a pulse (apulse*) and tension (atense*) voices (" + LTrim$(Str$(mdPulse)) + " pulse," + Str$(mdTense) + " tension," + Str$(mdNoRole) + " without a role)"
    If mdStmt < 0 Then Exit Sub

    mdCnt = MT_ShapeCount%(mdC, mdStmt, mdHead, 6, mdFirst)
    mdStepSec = 60 / musCueBPM(mdC) / musCueDiv(mdC)
    MT_Assert mdCnt >= 3 And mdFirst >= 0 And mdFirst * mdStepSec <= 20, mdName + ": the statement plays Signal's head (sig_head's contour and rhythm, any key or speed) at least 3 times a loop, the first within 20 s (" + LTrim$(Str$(mdCnt)) + " times, first at" + Str$(Int(mdFirst * mdStepSec * 10) / 10) + " s)"
    If mdExact Then MT_Assert MT_HasMotif%(mdC, mdHead, 6, -1), mdName + ": the statement keeps sig_head's exact intervals and rhythm"
    mdAt = "" : mdN = MT_OffScale%(mdC, mdStmt, mdAt)
    MT_Assert mdN = 0, mdName + ": every statement note is in A minor or its Phrygian Bb (" + LTrim$(Str$(mdN)) + " off at steps" + mdAt + ")"
    mdAt = "" : mdN = MT_StrongOffChord%(mdC, mdStmt, mdAt)
    MT_Assert mdN = 0, mdName + ": on beats 1 and 3 the statement plays only the pad's notes, A, C or E (" + LTrim$(Str$(mdN)) + " off at steps" + mdAt + ")"

    For mdV = 5 To musCueVCnt(mdC) - 1
        mdRole = MT_Role$(mdC, mdV)
        If mdRole = "pulse" Then
            mdAt = "" : mdN = MT_Clashes%(mdC, mdV, 0, mdAt)
            mdN = mdN + MT_PadClashes%(mdC, mdV, mdAt)
            MT_Assert mdN = 0, mdName + ": " + musSeqN$(musCueSeq(mdC, mdV)) + " makes no 2nd, 7th or tritone with the bass or the pad on any beat (" + LTrim$(Str$(mdN)) + " at steps" + mdAt + ")"
            mdAt = "" : mdN = MT_Clashes%(mdC, mdV, mdStmt, mdAt)
            MT_Assert mdN = 0, mdName + ": " + musSeqN$(musCueSeq(mdC, mdV)) + " makes none with the statement (" + LTrim$(Str$(mdN)) + " at steps" + mdAt + ")"
        ElseIf mdRole = "tension" Then
            mdAt = "" : mdDiss = mdDiss + MT_Clashes%(mdC, mdV, 0, mdAt) + MT_PadClashes%(mdC, mdV, mdAt)
            For mdW = mdV + 1 To musCueVCnt(mdC) - 1
                If MT_Role$(mdC, mdW) = "tension" Then mdDiss = mdDiss + MT_Clashes%(mdC, mdV, mdW, mdAt)
            Next mdW
            mdInst = musCueInst(mdC, mdV)
            If musInstAMs(mdInst) < 1000 Or musInstRMs(mdInst) < 1000 Then mdSlow = mdSlow + 1
            If musInstVol(mdInst) > 0.6 * musInstVol(musCueInst(mdC, mdStmt)) Then mdLoud = mdLoud + 1
        End If
    Next mdV
    mdBars = MT_LoopSteps&(mdC) \ (musCueDiv(mdC) * 4)
    For mdBar = 0 To mdBars - 1
        mdOn = 0
        For mdSt = mdBar * musCueDiv(mdC) * 4 To (mdBar + 1) * musCueDiv(mdC) * 4 - 1
            For mdV = 5 To musCueVCnt(mdC) - 1
                If MT_Role$(mdC, mdV) = "tension" And MT_FreqAt!(mdC, mdV, mdSt) > 0 Then mdOn = -1
            Next mdV
        Next mdSt
        If mdOn = 0 Then mdQuietBars = mdQuietBars + 1
    Next mdBar
    MT_Assert mdDiss > 0, mdName + ": the tension voice does clash: 2nds, 7ths or tritones with the bass, the pad or each other on" + Str$(mdDiss) + " beats"
    MT_Assert mdSlow = 0 And mdQuietBars * 3 >= mdBars, mdName + ": the tension voice creeps in and out: attack and release >= 1 s, silent in" + Str$(mdQuietBars) + " of" + Str$(mdBars) + " bars (at least a third)"
    MT_Assert mdLoud = 0, mdName + ": the tension voice stays under the statement, INST volume <= 0.6 x"

    MT_CheckCue mdC, mdName
    Print "      " + mdName + " RMS" + Str$(mtCheckRms) + " (before #481" + Str$(mdPrev) + ", x" + Str$(Int(mtCheckRms / mdPrev * 1000) / 1000) + "; quietest other level" + Str$(mdQuiet) + ")"
    MT_Assert mtCheckRms >= mdPrev * 0.98 And mtCheckRms <= mdPrev * 1.35 And mtCheckRms <= mdQuiet, mdName + ": RMS within 0.98..1.35 x the cue before #481 and no louder than the other levels (" + LTrim$(Str$(mtCheckRms)) + " vs" + Str$(mdPrev) + " and" + Str$(mdQuiet) + ")"
End Sub

' Level 4's role of voice mrV in cue mrC, from its INST name: "statement" (ahead*), "pulse" (apulse*),
' "tension" (atense*), or "".
Function MT_Role$ (mrC As Integer, mrV As Integer)
    Dim mrN As String
    mrN = musInstN$(musCueInst(mrC, mrV))
    If Left$(mrN, 5) = "ahead" Then MT_Role$ = "statement"
    If Left$(mrN, 6) = "apulse" Then MT_Role$ = "pulse"
    If Left$(mrN, 6) = "atense" Then MT_Role$ = "tension"
End Function

' How many times voice mkV of cue mkC plays the first mkK notes of SEQ mkS in their contour (each
' step up, down or the same) and duration ratios, in any key or at any speed; mkFirst gets the cue
' step the first one starts on (-1 if none). Rests break a match.
Function MT_ShapeCount% (mkC As Integer, mkV As Integer, mkS As Integer, mkK As Integer, mkFirst As Long)
    Dim mkB As Integer, mkN As Integer, mkSb As Integer, mkI As Integer, mkJ As Integer, mkOk As Integer
    Dim mkD As Single, mkAt As Long, mkCnt As Integer, mkUp As Integer, mkRef As Integer
    mkFirst = -1
    If mkS < 0 Or musCueTmpl(mkC, mkV).isPad Then Exit Function
    If musSeqLen(mkS) < mkK Then Exit Function
    mkSb = musSeqBase(mkS)
    mkB = musCueTmpl(mkC, mkV).seqBase : mkN = musCueTmpl(mkC, mkV).seqLen
    For mkI = 0 To mkN - 1
        If mkI <= mkN - mkK And musNF(mkB + mkI) > 0 Then
            mkOk = -1
            mkD = musND(mkB + mkI) / musND(mkSb)
            For mkJ = 1 To mkK - 1
                If musNF(mkB + mkI + mkJ) <= 0 Then mkOk = 0 : Exit For
                mkUp = Sgn(CInt(12 * Log(musNF(mkB + mkI + mkJ) / musNF(mkB + mkI + mkJ - 1)) / Log(2)))
                mkRef = Sgn(CInt(12 * Log(musNF(mkSb + mkJ) / musNF(mkSb + mkJ - 1)) / Log(2)))
                If mkUp <> mkRef Then mkOk = 0 : Exit For
                If Abs(musND(mkB + mkI + mkJ) / musND(mkSb + mkJ) - mkD) > 0.0001 Then mkOk = 0 : Exit For
            Next mkJ
            If mkOk Then
                mkCnt = mkCnt + 1
                If mkFirst < 0 Then mkFirst = mkAt
            End If
        End If
        mkAt = mkAt + musND(mkB + mkI)
    Next mkI
    MT_ShapeCount% = mkCnt
End Function

' The statements of SEQ msS's first msK notes (MT_ShapeCount) in all the sequenced voices of cue msC.
Function MT_ShapeIn% (msC As Integer, msS As Integer, msK As Integer)
    Dim msV As Integer, msT As Integer, msF As Long
    If msC < 0 Then Exit Function
    For msV = 0 To musCueVCnt(msC) - 1
        msT = msT + MT_ShapeCount%(msC, msV, msS, msK, msF)
    Next msV
    MT_ShapeIn% = msT
End Function

' The notes of voice moV of cue moC outside A natural minor plus its Phrygian Bb (A Bb B C D E F G);
' each one's starting step is appended to moAt.
Function MT_OffScale% (moC As Integer, moV As Integer, moAt As String)
    Dim moB As Integer, moI As Integer, moPc As Integer, moT As Long, moN As Integer
    moB = musCueTmpl(moC, moV).seqBase
    For moI = 0 To musCueTmpl(moC, moV).seqLen - 1
        If musNF(moB + moI) > 0 Then
            moPc = (CInt(12 * Log(musNF(moB + moI) / 440) / Log(2)) + 1200) Mod 12
            If moPc = 4 Or moPc = 6 Or moPc = 9 Or moPc = 11 Then moN = moN + 1 : moAt = moAt + Str$(moT)
        End If
        moT = moT + musND(moB + moI)
    Next moI
    MT_OffScale% = moN
End Function

' The steps on beats 1 and 3 of each bar of cue mgC on which voice mgV sounds a note that is not one of
' the cue's pad notes (in any octave); each is appended to mgAt.
Function MT_StrongOffChord% (mgC As Integer, mgV As Integer, mgAt As String)
    Dim mgSt As Long, mgF As Single, mgP As Integer, mgIn As Integer, mgN As Integer
    For mgSt = 0 To MT_LoopSteps&(mgC) - 1 Step musCueDiv(mgC) * 2
        mgF = MT_FreqAt!(mgC, mgV, mgSt)
        If mgF > 0 Then
            mgIn = 0
            For mgP = 0 To musCueVCnt(mgC) - 1
                If musCueTmpl(mgC, mgP).isPad Then
                    If Abs(CInt(12 * Log(mgF / musCueTmpl(mgC, mgP).freq) / Log(2))) Mod 12 = 0 Then mgIn = -1
                End If
            Next mgP
            If mgIn = 0 Then mgN = mgN + 1 : mgAt = mgAt + Str$(mgSt)
        End If
    Next mgSt
    MT_StrongOffChord% = mgN
End Function
