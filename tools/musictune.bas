' musictune.bas -- hear music.mus cues and compare them with candidate scores (#481)
'
' Run:   tools/dev musictune [--mus <candidate.mus>]... [--cue <name>]
'        tools/dev musictune --screenshot <png> [--mus ...]   draws one frame headless and exits
' A candidate score (assets/music/*.mus) loads over the embedded assets/music.mus: a cue or SEQ it
' defines again replaces the shipped one. A switches between the shipped score and the candidate,
' C to the next candidate, both at the start of the bar that is playing.
'
' Keys: up/down + enter: play a cue    1-6: the cue level N plays (assets/sequence.txt)
'       A: shipped / candidate    C: next candidate    left/right: a bar back / forward
'       R: from bar 1    tab: next voice    M: mute it    S: solo it    esc or Q: quit
Option _Explicit
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/music.mus':'MUSICDATA'
$EMBED:'assets/sequence.txt':'SEQTXT'

Const SND_UI_MOVE   = 1
Const SND_UI_DENY   = 2
Const SND_UI_PUP    = 3
Const SND_UI_TYPE   = 4
Const SND_UI_DEL    = 5
Const SND_UI_COLOR  = 6
Const SND_UI_SPIN   = 7
Const SND_UI_SPIN_N = 39
Const SND_UI_CHIME  = SND_UI_SPIN + SND_UI_SPIN_N

Dim Shared volMusic As Single, volSfx As Single, volSpeech As Single, spkSampleOut As Single
Dim Shared musHold As Integer, musHoldVol As Single
volMusic = 1 : volSfx = 0.9 : volSpeech = 0

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/audio/snd.bas'
'$INCLUDE:'../src/audio/music.bas'

Const MQ_CAND_MAX = 8
Const MQ_XF_MS    = 40
Dim Shared mqCand(1 To MQ_CAND_MAX) As String, mqCandN As Integer
Dim Shared mqMode As Integer          ' 0 = shipped score, k = candidate k
Dim Shared mqLastCand As Integer      ' the candidate A returns to
Dim Shared mqSel As Integer, mqVoice As Integer, mqSolo As Integer
Dim Shared mqLevelCue(1 To 6) As String
Dim Shared mqMsg As String, mqMsgUntil As Double
Dim Shared mqCue As String            ' the cue playing, by name (indices change with the score)

Sub SPK_Advance () : End Sub

Sub MQ_Say (mqsText As String)
    mqMsg = mqsText : mqMsgUntil = Timer + 6
End Sub

' "--name value" from the command line, the n-th one (1-based); "" if absent.
Function MQ_Arg$ (mqaName As String, mqaNth As Integer)
    Dim mqaRest As String, mqaTok As String, mqaP As Integer, mqaSeen As Integer
    mqaRest = LTrim$(Command$) + " "
    Do While Len(LTrim$(mqaRest)) > 0
        mqaRest = LTrim$(mqaRest)
        mqaP = InStr(mqaRest, " ")
        mqaTok = Left$(mqaRest, mqaP - 1) : mqaRest = Mid$(mqaRest, mqaP + 1)
        If mqaTok = mqaName Then
            mqaRest = LTrim$(mqaRest)
            If Len(mqaRest) = 0 Then Exit Function
            mqaP = InStr(mqaRest, " ")
            mqaSeen = mqaSeen + 1
            If mqaSeen = mqaNth Then MQ_Arg$ = Left$(mqaRest, mqaP - 1) : Exit Function
        End If
    Loop
End Function

' Each level's music: the mus= of the first combat or asteroid PLAY in its "level:N" block.
Sub MQ_FindLevelCues
    Dim mqlRest As String, mqlLn As String, mqlP As Integer, mqlLvl As Integer, mqlMus As String
    mqlRest = _EMBEDDED$("SEQTXT")
    Do While Len(mqlRest) > 0
        mqlP = InStr(mqlRest, Chr$(10))
        If mqlP > 0 Then mqlLn = Left$(mqlRest, mqlP - 1) : mqlRest = Mid$(mqlRest, mqlP + 1) Else mqlLn = mqlRest : mqlRest = ""
        mqlLn = LTrim$(RTrim$(mqlLn))
        If Right$(mqlLn, 1) = Chr$(13) Then mqlLn = RTrim$(Left$(mqlLn, Len(mqlLn) - 1))
        If Left$(mqlLn, 6) = "level:" Then
            mqlLvl = Val(Mid$(mqlLn, 7))
        ElseIf Left$(mqlLn, 5) = "NEXT " Then
            mqlLvl = 0
        ElseIf mqlLvl >= 1 And mqlLvl <= 6 And Left$(mqlLn, 5) = "PLAY " And (InStr(mqlLn, "type=combat") > 0 Or InStr(mqlLn, "type=asteroid") > 0) Then
            mqlP = InStr(mqlLn, "mus=")
            If mqlP > 0 And Len(mqLevelCue(mqlLvl)) = 0 Then
                mqlMus = Mid$(mqlLn, mqlP + 4) + " "
                mqLevelCue(mqlLvl) = Left$(mqlMus, InStr(mqlMus, " ") - 1)
            End If
        End If
    Loop
End Sub

Function MQ_BarSteps& ()
    If musCurCue < 0 Then MQ_BarSteps& = 16 Else MQ_BarSteps& = musCueDiv(musCurCue) * 4
End Function

Function MQ_StepNow& ()
    If musStepDur < 1 Or musCurCue < 0 Then MQ_StepNow& = 0 Else MQ_StepNow& = musCuePos \ musStepDur
End Function

Sub MQ_ClearMutes
    Dim mqcI As Integer
    For mqcI = 0 To 2 * MUS_VOICE_MAX - 1 : musMute(mqcI) = 0 : Next mqcI
    mqSolo = -1 : mqVoice = 0
End Sub

' Play cue mqpName from bar mqpBar (0-based).
Sub MQ_Play (mqpName As String, mqpBar As Long)
    Dim mqpC As Integer
    mqpC = MUS_CueIdx%(mqpName)
    If mqpC < 0 Then MQ_Say "no cue '" + mqpName + "' in this score" : Exit Sub
    If mqpName <> mqCue Then MQ_ClearMutes
    mqCue = mqpName
    MUS_JumpCue mqpName, mqpBar * musCueDiv(mqpC) * 4, MQ_XF_MS
    mqSel = mqpC
End Sub

' Load score mqlMode (0 = shipped, k = candidate k); -1 if it loaded with no problems.
Function MQ_LoadMode% (mqlMode As Integer)
    If mqlMode = 0 Then
        MQ_LoadMode% = MUS_LoadOverlay%("")
    Else
        If Left$(mqCand(mqlMode), 1) = "/" Or Mid$(mqCand(mqlMode), 2, 1) = ":" Then
            MQ_LoadMode% = MUS_LoadOverlayFile%(mqCand(mqlMode))
        Else
            MQ_LoadMode% = MUS_LoadOverlayFile%(_StartDir$ + "/" + mqCand(mqlMode))
        End If
    End If
End Function

' Switch score, keeping the cue and the bar playing.
Sub MQ_SwitchTo (mqsMode As Integer)
    Dim mqsBar As Long, mqsWas As Integer
    mqsBar = MQ_StepNow& \ MQ_BarSteps&
    mqsWas = mqMode
    If MQ_LoadMode%(mqsMode) = 0 Then
        MQ_Say "Refused: " + musLoadErrMsg$
        If MQ_LoadMode%(mqsWas) = 0 Then MQ_Say "Refused, and the previous score no longer loads: " + musLoadErrMsg$
        MQ_Play mqCue, mqsBar
        Exit Sub
    End If
    If MUS_CueIdx%(mqCue) < 0 Then
        MQ_Say "'" + mqCue + "' is not in that score; staying"
        If MQ_LoadMode%(mqsWas) Then MQ_Play mqCue, mqsBar
        Exit Sub
    End If
    mqMode = mqsMode
    If mqMode > 0 Then mqLastCand = mqMode
    MQ_ClearMutes
    MQ_Play mqCue, mqsBar
    MQ_Say MQ_ModeName$ + ", bar" + Str$(mqsBar + 1)
End Sub

Function MQ_ModeName$ ()
    If mqMode = 0 Then
        MQ_ModeName$ = "SHIPPED score"
    Else
        MQ_ModeName$ = "CANDIDATE" + Str$(mqMode) + " of" + Str$(mqCandN) + ": " + mqCand(mqMode)
    End If
End Function

Function MQ_VoiceLabel$ (mqvC As Integer, mqvV As Integer)
    Dim mqvS As String
    If musCueInst(mqvC, mqvV) < 0 Then
        mqvS = "pad   " + musPadN$(musCueSeq(mqvC, mqvV)) + "  " + LTrim$(Str$(Int(musCueTmpl(mqvC, mqvV).freq + 0.5))) + " Hz"
    Else
        mqvS = musInstN$(musCueInst(mqvC, mqvV))
        mqvS = mqvS + Space$(9 - Len(Left$(mqvS, 8))) + musSeqN$(musCueSeq(mqvC, mqvV))
    End If
    MQ_VoiceLabel$ = mqvS
End Function

Sub MQ_Draw
    Dim mqdI As Integer, mqdY As Integer, mqdS As String, mqdStep As Long, mqdBar As Long, mqdLoop As Long
    Cls , _RGB32(12, 14, 22)
    Color _RGB32(0, 200, 255) : _PrintString (12, 10), "SSS MUSIC TUNE"
    If mqMode = 0 Then Color _RGB32(120, 255, 120) Else Color _RGB32(255, 190, 60)
    _PrintString (12, 32), MQ_ModeName$
    Color _RGB32(200, 200, 200)
    mqdStep = MQ_StepNow&
    mqdBar = mqdStep \ MQ_BarSteps&
    If musCurCue >= 0 Then
        mqdS = "Playing: " + mqCue + "   " + LTrim$(Str$(musCueBPM(musCurCue))) + " bpm   bar" + Str$(mqdBar + 1) + "  beat" + Str$((mqdStep Mod MQ_BarSteps&) \ musCueDiv(musCurCue) + 1)
        _PrintString (12, 54), mqdS
    End If
    mqdS = "Levels:"
    For mqdI = 1 To 6
        mqdS = mqdS + "  " + LTrim$(Str$(mqdI)) + " " + mqLevelCue(mqdI)
    Next mqdI
    Color _RGB32(150, 150, 170) : _PrintString (12, 76), mqdS

    Color _RGB32(110, 110, 130) : _PrintString (12, 102), "CUES"
    For mqdI = 0 To musCueCnt - 1
        mqdY = 120 + mqdI * 16
        mqdS = musCueN$(mqdI) + Space$(11 - Len(Left$(musCueN$(mqdI), 10))) + LTrim$(Str$(musCueBPM(mqdI))) + " bpm"
        If mqdI = musCurCue Then
            Color _RGB32(80, 255, 80) : mqdS = "> " + mqdS
        ElseIf mqdI = mqSel Then
            Color _RGB32(255, 240, 80) : mqdS = "* " + mqdS
        Else
            Color _RGB32(160, 160, 160) : mqdS = "  " + mqdS
        End If
        _PrintString (12, mqdY), mqdS
    Next mqdI

    Color _RGB32(110, 110, 130) : _PrintString (260, 102), "VOICES (tab, M mute, S solo)"
    If musCurCue >= 0 Then
        For mqdI = 0 To musCueVCnt(musCurCue) - 1
            mqdY = 120 + mqdI * 16
            mqdS = MQ_VoiceLabel$(musCurCue, mqdI)
            If musMute(mqdI) Then mqdS = mqdS + "   [muted]"
            If mqdI = mqVoice Then Color _RGB32(255, 240, 80) : mqdS = "> " + mqdS Else Color _RGB32(170, 170, 190) : mqdS = "  " + mqdS
            _PrintString (260, mqdY), mqdS
        Next mqdI
        If musCueDrum(musCurCue) >= 0 Then
            mqdLoop = musDrumLen(musCueDrum(musCurCue))
            Color _RGB32(170, 170, 190) : _PrintString (260, 120 + musCueVCnt(musCurCue) * 16), "  drums    " + musDrumN$(musCueDrum(musCurCue)) + "  (" + LTrim$(Str$(mqdLoop)) + " steps)"
        End If
    End If

    Color _RGB32(120, 120, 140)
    _PrintString (12, 652), "up/down + enter: play cue   1-6: level's cue   A: shipped / candidate   C: next candidate"
    _PrintString (12, 670), "left/right: bar back / forward   R: from bar 1   tab: voice   M: mute   S: solo   esc/Q: quit"
    If Len(mqMsg) > 0 And Timer < mqMsgUntil Then Color _RGB32(255, 210, 120) : _PrintString (12, 630), mqMsg
End Sub

Sub MQ_Keys
    Dim mqkK As Long, mqkI As Integer, mqkBar As Long, mqkN As Integer
    mqkK = _KeyHit
    If mqkK <= 0 Then Exit Sub
    Select Case mqkK
        Case 18432 : mqSel = mqSel - 1 : If mqSel < 0 Then mqSel = musCueCnt - 1
        Case 20480 : mqSel = mqSel + 1 : If mqSel >= musCueCnt Then mqSel = 0
        Case 13 : MQ_Play musCueN$(mqSel), 0
        Case 49 To 54
            mqkI = mqkK - 48
            If Len(mqLevelCue(mqkI)) > 0 Then MQ_Play mqLevelCue(mqkI), 0 : MQ_Say "level" + Str$(mqkI) + ": " + mqLevelCue(mqkI)
        Case 65, 97
            If mqCandN = 0 Then
                MQ_Say "No candidate: start with --mus <file.mus>"
            ElseIf mqMode = 0 Then
                MQ_SwitchTo mqLastCand
            Else
                MQ_SwitchTo 0
            End If
        Case 67, 99
            If mqCandN = 0 Then MQ_Say "No candidate: start with --mus <file.mus>" Else MQ_SwitchTo (mqLastCand Mod mqCandN) + 1
        Case 19200, 19712
            mqkBar = MQ_StepNow& \ MQ_BarSteps&
            If mqkK = 19200 Then mqkBar = mqkBar - 1 Else mqkBar = mqkBar + 1
            If mqkBar < 0 Then mqkBar = 0
            MQ_Play mqCue, mqkBar
        Case 82, 114 : MQ_Play mqCue, 0
        Case 9
            If musCurCue >= 0 Then mqVoice = (mqVoice + 1) Mod musCueVCnt(musCurCue)
        Case 77, 109
            mqSolo = -1
            musMute(mqVoice) = Not musMute(mqVoice)
        Case 83, 115
            If musCurCue >= 0 Then
                mqkN = musCueVCnt(musCurCue)
                If mqSolo = mqVoice Then
                    For mqkI = 0 To mqkN - 1 : musMute(mqkI) = 0 : Next mqkI
                    mqSolo = -1
                Else
                    For mqkI = 0 To mqkN - 1 : musMute(mqkI) = (mqkI <> mqVoice) : Next mqkI
                    mqSolo = mqVoice
                End If
            End If
        Case 27, 81, 113 : System 0
    End Select
End Sub

' ---- main ----
Dim mqI As Integer, mqShot As String, mqStart As String
Screen _NewImage(760, 700, 32)
_Title "SSS Music Tune"
_PrintMode _KeepBackground
AUD_SetRate _SndRate
SND_Init
If musLoadErrs > 0 Then Print "music.mus: " + musLoadErrMsg$
MQ_FindLevelCues
For mqI = 1 To MQ_CAND_MAX
    mqCand(mqI) = MQ_Arg$("--mus", mqI)
    If Len(mqCand(mqI)) = 0 Then Exit For
    mqCandN = mqI
Next mqI
mqMode = 0
If mqCandN > 0 Then
    mqLastCand = 1
    If MQ_LoadMode%(1) Then mqMode = 1 Else MQ_Say "Candidate refused: " + musLoadErrMsg$ : mqI = MQ_LoadMode%(0)
End If
mqStart = MQ_Arg$("--cue", 1)
If Len(mqStart) = 0 Then mqStart = "game"
If MUS_CueIdx%(mqStart) < 0 Then mqStart = musCueN$(0)
MQ_ClearMutes
MQ_Play mqStart, 0

mqShot = MQ_Arg$("--screenshot", 1)
If Len(mqShot) > 0 Then
    If Left$(mqShot, 1) <> "/" Then mqShot = _StartDir$ + "/" + mqShot
    MQ_Draw
    _SaveImage mqShot
    System 0
End If

_KeyClear
Do
    _Limit 60
    MQ_Keys
    MQ_Draw
    _Display
    MUS_Fill 0
Loop
