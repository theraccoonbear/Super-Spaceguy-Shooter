' spk_voice_test.bas -- named voices of the speech synth: a pitch shift per line (#623)
'
' voice.<id>=<semitones> keys of speech.ini, selected with SPK_SetVoice right after SPK_Say. Each voice
' plays the default voice's pitches shifted by its setting (measured from the samples too), with the same
' phonemes, lengths and mouth cues. A voice ends with its line: the next SPK_Say, an emptied queue, the
' Settings sample and SPK_TextSamples& never hand it on, and a pause keeps it. An unknown name is the
' default voice with a warning, a shift out of range is clamped, and every device rate gives the same pitch.
' The default voice itself is pinned by speechShipped in tests/audio_rate_test.bas.
'
' Build: ./tools/buildqb tests/spk_voice_test.bas
' Run:   ./builds/spk_voice_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

$EMBED:'assets/speech_dict.txt':'SPEECHDICT'
$EMBED:'assets/config/speech_formants.ini':'SPKFORMANTS'
$EMBED:'assets/gametext.txt':'GAMETEXT'
$EMBED:'assets/gamevalues.ini':'GAMEVALUES'
$EMBED:'assets/config/speech.ini':'CFGSPEECH'

Dim Shared vtLastMsg As String
Sub DBG_Print (vtDbgMsg As String) : vtLastMsg = vtDbgMsg : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'
'$INCLUDE:'../src/sys/gametext.bas'
'$INCLUDE:'../src/2d/crawllayout.bas'
'$INCLUDE:'../src/audio/speechrender.bas'

Dim Shared vtPassed As Integer, vtFailed As Integer
Dim Shared vtStep(0 To SPK_PHONE_MAX - 1) As Single, vtStepN As Integer
Dim Shared vtLen As Long, vtHash As Double

Const VT_LINE = "Shields are holding, but the cruiser is closing. All systems critical?"

Sub VT_Assert (vaCond As Integer, vaName As String)
    If vaCond Then
        Print "PASS  " + vaName : vtPassed = vtPassed + 1
    Else
        Print "FAIL  " + vaName : vtFailed = vtFailed + 1
    End If
End Sub

' The queued line from its start: length, hash, and the wavetable step at every phoneme's first sample.
Sub VT_Play
    Dim vpAt As Integer
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    vtLen = 0 : vtHash = 0 : vtStepN = spkPhoneCount : vpAt = -1
    Do While spkPhoneIdx < spkPhoneCount
        If spkPhoneIdx <> vpAt Then
            vpAt = spkPhoneIdx
            SPK_Advance
            vtStep(vpAt) = spkWaveStep
        Else
            SPK_Advance
        End If
        vtHash = vtHash + spkSampleOut * ((vtLen Mod 1009) + 1)
        vtLen = vtLen + 1
    Loop
End Sub

' SPK_CurPhone% at every game frame of the queued line, as text.
Function VT_Mouth$ ()
    Dim vmOut As String
    Do While SPK_IsPlaying%
        vmOut = vmOut + Chr$(65 + SPK_CurPhone%)
        SPK_Tick
    Loop
    VT_Mouth$ = vmOut
End Function

' The pitch in Hz of a held AA in voice vhName, from the samples (the lag of the best autocorrelation).
Function VT_Heard! (vhName As String)
    Dim vhLag As Long, vhI As Long, vhS As Double, vhBest As Double, vhAt As Long, vhFrom As Long, vhN As Long
    TUNE_Render "@" + vhName + " /AA1 AA1 AA1", 1
    vhFrom = tnLen \ 3 : vhN = SAMPLE_RATE \ 20
    vhBest = -1
    For vhLag = SAMPLE_RATE \ 330 To SAMPLE_RATE \ 65
        vhS = 0
        For vhI = vhFrom To vhFrom + vhN - 1
            vhS = vhS + tnBuf(vhI) * tnBuf(vhI + vhLag)
        Next vhI
        ' a longer lag must win clearly, or a multiple of the period could
        If vhS > vhBest * 1.02 Or vhBest < 0 Then vhBest = vhS : vhAt = vhLag
    Next vhLag
    VT_Heard! = SAMPLE_RATE / vhAt
End Function

Print "=== spk_voice_test ==="
Dim vtI As Integer, vtJ As Integer, vtOk As Integer, vtT As String, vtV As Single, vtR As Single, vtWorst As Single
Dim vtDefHash As Double, vtDefLen As Long, vtDefMouth As String, vtDefStep(0 To SPK_PHONE_MAX - 1) As Single
Dim vtN As Long, vtA As Double, vtB As Double, vtK As Long, vtOut As String, vtRt As Integer
Dim vtRates(0 To 3) As Long, vtSec As Double, vtHz As Single, vtRef As Single

SPK_Init
GTEXT_LoadVars _EMBEDDED$("GAMEVALUES")
GTEXT_Load _EMBEDDED$("GAMETEXT")

Print "--- speech.ini ---"
VT_Assert SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH")), "the shipped speech.ini loads (" + spkCfgErr + ")"
VT_Assert SPK_VoiceIdx%("stan") >= 0 And SPK_VoiceIdx%("sansan") >= 0 And SPK_VoiceIdx%("oilspell") >= 0, "it has the voices stan, sansan and oilspell"
VT_Assert SPK_VoiceIdx%("STAN") = SPK_VoiceIdx%("stan"), "a voice is found in any case"
VT_Assert spkVoiceSemi(SPK_VoiceIdx%("stan")) <= -2 And spkVoiceSemi(SPK_VoiceIdx%("sansan")) >= 2, "stan is at least 2 semitones below the default voice, sansan at least 2 above"
VT_Assert spkVoiceSemi(SPK_VoiceIdx%("oilspell")) < spkVoiceSemi(SPK_VoiceIdx%("stan")), "oilspell is below stan"

Print "--- the default voice ---"
SPK_Say VT_LINE : VT_Play
vtDefHash = vtHash : vtDefLen = vtLen
For vtI = 0 To vtStepN - 1 : vtDefStep(vtI) = vtStep(vtI) : Next vtI
SPK_Say VT_LINE : vtDefMouth = VT_Mouth$
SPK_Say VT_LINE : SPK_SetVoice "" : VT_Play
VT_Assert vtHash = vtDefHash, "SPK_SetVoice with no name leaves every sample as it was"
SPK_Say VT_LINE : SPK_SetVoice "stan" : SPK_SetVoice "default" : VT_Play
VT_Assert vtHash = vtDefHash, "and default undoes a voice chosen for the line"
vtLastMsg = ""
SPK_Say VT_LINE : SPK_SetVoice "nobody" : VT_Play
VT_Assert vtHash = vtDefHash, "an unknown voice name speaks in the default voice"
VT_Assert InStr(vtLastMsg, "WARNING") > 0 And InStr(vtLastMsg, "nobody") > 0, "with a warning that names it (" + vtLastMsg + ")"

Print "--- each voice ---"
VT_Assert SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH") + "voice.low=-8" + Chr$(10) + "voice.high=8" + Chr$(10)), "two more voices at the ends of the range load"
For vtI = 0 To spkVoiceN - 1
    vtT = spkVoiceId(vtI) + " (" + SPK_Num$(spkVoiceSemi(vtI)) + "): "
    vtR = 2 ^ (spkVoiceSemi(vtI) / 12)
    SPK_Say VT_LINE : SPK_SetVoice spkVoiceId(vtI) : VT_Play
    VT_Assert vtHash <> vtDefHash And vtLen = vtDefLen, vtT + "different samples, the same length (" + LTrim$(Str$(vtLen)) + ")"
    vtWorst = 0
    For vtJ = 0 To vtStepN - 1
        vtV = Abs(vtStep(vtJ) / (vtDefStep(vtJ) * vtR) - 1) : If vtV > vtWorst Then vtWorst = vtV
    Next vtJ
    VT_Assert vtWorst < 0.0001, vtT + "every phoneme's pitch is the default's times" + Str$(vtR) + ", so the contour keeps its shape"
    SPK_Say VT_LINE : SPK_SetVoice spkVoiceId(vtI)
    VT_Assert VT_Mouth$ = vtDefMouth, vtT + "the mouth cue is the same on every frame (" + LTrim$(Str$(Len(vtDefMouth))) + " frames)"
    vtRef = VT_Heard!("default") : vtHz = VT_Heard!(spkVoiceId(vtI))
    VT_Assert Abs(vtHz / (vtRef * vtR) - 1) < 0.01, vtT + "a held vowel is heard at" + Str$(vtHz) + " Hz (default" + Str$(vtRef) + ")"
    VT_Assert VT_PeakOk%, vtT + "the samples do not clip"
Next vtI
VT_Assert SPK_VoiceTract!(-3) > 0.99 And SPK_VoiceTract!(2) < 1.001, "within the tables' range the formants stay"
VT_Assert SPK_VoiceTract!(5) > 1.1 And SPK_VoiceTract!(5) < 2 ^ (5 / 12) And SPK_VoiceTract!(-5) < 0.95 And SPK_VoiceTract!(-5) > 2 ^ (-5 / 12), "beyond it they move, by less than the pitch"
vtOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))

Print "--- a voice ends with its line ---"
SPK_Say VT_LINE : SPK_SetVoice "stan"
SPK_Say VT_LINE : VT_Play
VT_Assert vtHash = vtDefHash, "the next line is in the default voice, though the one before was cut off"
SPK_Say VT_LINE : SPK_SetVoice "stan" : SPK_Say "" : SPK_Say VT_LINE : VT_Play
VT_Assert vtHash = vtDefHash, "and after the queue is emptied, as a screen does when it closes"
SPK_Say VT_LINE : SPK_SetVoice "stan" : SPK_SayPhones "AA1"
VT_Assert spkVoiceShift = 0, "and for a phoneme line"
SPK_Say VT_LINE : SPK_SetVoice "stan" : SPK_Say GTEXT_Get$("speech_title") : SPK_SetPreset 3
VT_Assert spkVoiceShift = 0, "the Settings sample is in the default voice"
SPK_Say VT_LINE : SPK_SetVoice "stan" : SPK_Init
VT_Assert spkVoiceShift = 0, "and SPK_Init starts in it"
vtOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))

SPK_Say VT_LINE : SPK_SetVoice "stan" : VT_Play : vtA = vtHash
SPK_Say VT_LINE : SPK_SetVoice "stan"
RNG_Seed 4242 : spkWaveStep = 0 : spkGainB = 0
vtB = 0
For vtK = 0 To vtLen - 1
    If vtK = vtLen \ 2 Then
        spkHold = -1
        For vtN = 1 To 5000 : SPK_Advance : Next vtN
        spkHold = 0
        vtN = SPK_TextSamples&("Shields failing.", 3)
    End If
    SPK_Advance
    vtB = vtB + spkSampleOut * ((vtK Mod 1009) + 1)
Next vtK
VT_Assert vtB = vtA, "a pause and SPK_TextSamples& in mid line change nothing: the line goes on in its voice"
SPK_Say VT_LINE
vtN = SPK_TextSamples&("Shields failing.", 3)
VT_Assert spkVoiceShift = 0, "SPK_TextSamples& leaves a default line in the default voice"

Print "--- settings ---"
vtLastMsg = ""
VT_Assert SPK_ProsodyLoad%("voice.a=99" + Chr$(10) + "voice.b=-99" + Chr$(10)), "a shift out of range loads"
VT_Assert spkVoiceSemi(0) = SPK_VOICE_HI And spkVoiceSemi(1) = SPK_VOICE_LO, "clamped to" + Str$(SPK_VOICE_LO) + " .." + Str$(SPK_VOICE_HI)
VT_Assert InStr(vtLastMsg, "voice.b") > 0 And InStr(vtLastMsg, "clamped") > 0, "with a warning (" + vtLastMsg + ")"
vtOk = SPK_ProsodyLoad%("voice.c=high")
VT_Assert vtOk = 0 And InStr(spkCfgErr, "voice.c") > 0, "a shift that is not a number is refused (" + spkCfgErr + ")"
VT_Assert spkVoiceN = 2 And spkVoiceId(0) = "a", "and the voices from before stay"
VT_Assert SPK_ProsodyLoad%("voice.default=3") = 0, "the default voice cannot be given a shift"
vtOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
VT_Assert SPK_ProsodySave$(_EMBEDDED$("CFGSPEECH")) = _EMBEDDED$("CFGSPEECH"), "saving the shipped file changes nothing in it"
vtT = Chr$(10) + "voice.stan=" + SPK_Num$(spkVoiceSemi(SPK_VoiceIdx%("stan")))
vtK = InStr(_EMBEDDED$("CFGSPEECH"), vtT)
SPK_VoiceSet SPK_VoiceIdx%("stan"), -2.5
vtOut = SPK_ProsodySave$(_EMBEDDED$("CFGSPEECH"))
VT_Assert vtK > 0 And vtOut = Left$(_EMBEDDED$("CFGSPEECH"), vtK) + "voice.stan=-2.5" + Mid$(_EMBEDDED$("CFGSPEECH"), vtK + Len(vtT)), "a changed shift is saved in place, and nothing else changes"
vtOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
VT_Assert SPK_ProsodyLoad%(vtOut) And spkVoiceSemi(SPK_VoiceIdx%("stan")) = -2.5, "and read back"
vtOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))

Print "--- lines that name a voice (speechtune, voicerender) ---"
VT_Assert TUNE_Voice$("@stan IT IS") = "stan" And TUNE_Body$("@stan IT IS") = "IT IS", "@stan IT IS is IT IS in voice stan"
VT_Assert TUNE_Voice$("IT IS") = "" And TUNE_Body$("IT IS") = "IT IS", "a line without @ names none"
tnVoice = "sansan"
VT_Assert TUNE_Voice$("IT IS") = "sansan" And TUNE_Voice$("@stan IT IS") = "stan", "--voice covers the lines that name none"
tnVoice = ""
VT_Assert TUNE_Unknown$("@stan the shields") = "", "the name is not looked up as a word"
TUNE_Render "@stan the shields", 2 : vtV = spkVoiceShift
tnVoiceOff = -1 : TUNE_Render "@stan the shields", 2 : tnVoiceOff = 0
VT_Assert vtV = spkVoiceSemi(SPK_VoiceIdx%("stan")) And spkVoiceShift = 0, "tnVoiceOff renders it in the default voice"

Print "--- device rates ---"
vtRates(0) = 48000 : vtRates(1) = 44100 : vtRates(2) = 96000 : vtRates(3) = 192000
For vtRt = 0 To 3
    AUD_SetRate vtRates(vtRt)
    SPK_Init
    vtOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
    For vtI = 0 To spkVoiceN - 1
        SPK_Say VT_LINE : SPK_SetVoice spkVoiceId(vtI) : VT_Play
        vtT = Str$(vtRates(vtRt)) + " Hz, " + spkVoiceId(vtI) + ": "
        VT_Assert Abs(vtLen - vtDefLen * (vtRates(vtRt) / 48000#)) <= vtStepN + 1, vtT + "the line lasts as long"
        vtWorst = 0
        For vtJ = 0 To vtStepN - 1
            vtSec = vtStep(vtJ) * CDbl(vtRates(vtRt)) / (vtDefStep(vtJ) * 48000# * 2 ^ (spkVoiceSemi(vtI) / 12))
            If Abs(vtSec - 1) > vtWorst Then vtWorst = Abs(vtSec - 1)
        Next vtJ
        VT_Assert vtWorst < 0.0001, vtT + "at the same pitch"
    Next vtI
Next vtRt

Print ""
Print "spk_voice_test:"; vtPassed; "passed,"; vtFailed; "failed"
If vtFailed > 0 Then System 1
System 0

' The last render's peak is under full scale.
Function VT_PeakOk% ()
    Dim poI As Long
    VT_PeakOk% = -1
    For poI = 0 To tnLen - 1
        If Abs(tnBuf(poI)) >= 1 Then VT_PeakOk% = 0 : Exit Function
    Next poI
End Function
