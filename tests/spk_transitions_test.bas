' spk_transitions_test.bas -- formant transitions (#452, proto_formant_transitions)
'
' The switch is on by default and in the shipped speech.ini, loads from a proto_formant_transitions key
' and is saved back. With it on (and glides on) a line sounds different but lasts as long; with glides off
' it changes nothing. With it on, glides are half as long except next to P T K (a vowel's glide in after P T
' is halved too, #461). A vowel after T moves its F2
' from the alveolar locus (P T K are not pulled toward the vowel) up to IY's in steps, with F1 at the vowel's
' from voice onset (F1 cutback after P T K, #461; into a closure it still falls), and a
' B D G release from the onset into the vowel. A table half way between two F2s has one peak in the
' middle, where a 50/50 crossfade of the two end tables has two at the ends. A long line never plans
' more keyframes than the arrays hold.
'
' Build: ./tools/buildqb tests/spk_transitions_test.bas
' Run:   ./builds/spk_transitions_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

$EMBED:'assets/speech_dict.txt':'SPEECHDICT'
$EMBED:'assets/config/speech_formants.ini':'SPKFORMANTS'
$EMBED:'assets/config/speech.ini':'CFGSPEECH'

Sub DBG_Print (stDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'

Dim Shared stPassed As Integer, stFailed As Integer

Sub ST_Assert (stCond As Integer, stName As String)
    If stCond Then
        Print "PASS  " + stName
        stPassed = stPassed + 1
    Else
        Print "FAIL  " + stName
        stFailed = stFailed + 1
    End If
End Sub

' Render an ARPAbet line (stPre: 0 natural speed, else a narration preset) with a fixed seed: sample
' count, a checksum, the peak, and the most keyframes any phoneme planned.
Dim Shared stLen As Long, stSum As Double, stPeak As Single, stMaxN As Integer
Sub ST_Render (stPh As String, stPre As Integer)
    SPK_SayPhones stPh
    If stPre > 0 Then SPK_SetPreset stPre
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    stLen = 0 : stSum = 0 : stPeak = 0 : stMaxN = 0
    Do While spkPhoneIdx < spkPhoneCount
        SPK_Advance
        stLen = stLen + 1
        stSum = stSum + spkSampleOut * (1 + (stLen Mod 97))
        If Abs(spkSampleOut) > stPeak Then stPeak = Abs(spkSampleOut)
        If spkTrOn And spkTrN > stMaxN Then stMaxN = spkTrN
        If stLen > 5000000 Then Exit Do
    Loop
End Sub

' Play the queued line until the first phoneme stPh has had its first sample (SPK_BuildWave has run for it).
Sub ST_PlayInto (stPh As Integer)
    Dim stIdx As Integer
    stIdx = 0
    Do While stIdx < spkPhoneCount - 1 And spkPhones(stIdx) <> stPh : stIdx = stIdx + 1 : Loop
    RNG_Seed 4242
    Do While spkPhoneIdx < stIdx Or spkSamplePos = 0
        SPK_Advance
        If spkPhoneIdx >= spkPhoneCount Then Exit Do
    Loop
End Sub
' Amplitude of harmonic stK in table slot stSlot (the tables are sums of sines in phase).
Function ST_Harm! (stSlot As Integer, stK As Integer)
    Dim stI As Integer, stS As Double
    For stI = 0 To SPK_WAVE_LEN - 1
        stS = stS + spkTrTab(stSlot, stI) * Sin(6.283185307179586# * stK * stI / SPK_WAVE_LEN)
    Next stI
    ST_Harm! = Abs(stS) * 2 / SPK_WAVE_LEN
End Function

Print "=== spk_transitions_test ==="
Print ""

SPK_Init
Dim stOk As Integer, stI As Integer, stLenOff As Long, stSumOff As Double, stPeakOff As Single, stSave As String
Dim stK As Integer, stBestK As Integer, stBest As Single, stA(1 To 40) As Single, stB(1 To 40) As Single
Dim stMid(1 To 40) As Single, stX As Single

Print "--- switch ---"
ST_Assert spkPrDef(SPK_PR_TR) <> 0 And spkProto(SPK_PR_TR) <> 0, "on by default (#460)"
ST_Assert SPK_PrKey$(SPK_PR_TR) = "proto_formant_transitions", "its speech.ini key is proto_formant_transitions"
stOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
ST_Assert stOk And spkProto(SPK_PR_TR) <> 0, "the shipped speech.ini has it on"
ST_Assert InStr(_EMBEDDED$("CFGSPEECH"), "proto_formant_transitions=1") > 0, "and says so"
stOk = SPK_ProsodyLoad%("proto_formant_transitions=0")
ST_Assert stOk And spkProto(SPK_PR_TR) = 0 And spkProto(SPK_PR_HH) = spkPrDef(SPK_PR_HH), "proto_formant_transitions=0 turns it off, other switches keep their defaults"
stOk = SPK_ProsodyLoad%("proto_formant_transitions=1")
ST_Assert stOk And spkProto(SPK_PR_TR) <> 0 And spkProto(SPK_PR_HH) = spkPrDef(SPK_PR_HH), "proto_formant_transitions=1 is on, other switches keep their defaults"
stSave = SPK_ProsodySave$("")
ST_Assert InStr(stSave, "proto_formant_transitions") = 0, "left out of a save from an empty file while at its default"
stOk = SPK_ProsodyLoad%("proto_formant_transitions=0")
stSave = SPK_ProsodySave$("")
ST_Assert InStr(stSave, "proto_formant_transitions=0") > 0, "saved as proto_formant_transitions=0 when off"
ST_Assert SPK_ProsodyLoad%("proto_formant_transitions=2") = 0, "a value other than 0 or 1 is refused"

Print "--- rendering ---"
stOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
spkProto(SPK_PR_TR) = 0
ST_Render "D IY1 | B UW1 | N AA1 M | AY1 L | W EH1 L", 0
stLenOff = stLen : stSumOff = stSum : stPeakOff = stPeak
ST_Assert stMaxN = 0, "off: no phoneme plans keyframes"
spkProto(SPK_PR_TR) = -1
ST_Render "D IY1 | B UW1 | N AA1 M | AY1 L | W EH1 L", 0
ST_Assert stLen = stLenOff, "on: the line lasts as long (" + Str$(stLen) + " vs" + Str$(stLenOff) + ")"
ST_Assert stSum <> stSumOff, "on: it sounds different"
ST_Assert stPeak > 0.1 * stPeakOff And stPeak < 1.5 * stPeakOff, "on: about as loud (peak" + Str$(stPeak) + " vs" + Str$(stPeakOff) + ")"
ST_Assert stMaxN > 2, "on: transitions plan keyframes (at most" + Str$(stMaxN) + ")"
spkFx(SPK_FX_GL) = 0
ST_Render "D IY1 | B UW1 | N AA1 M | AY1 L | W EH1 L", 0
stLenOff = stLen : stSumOff = stSum
spkProto(SPK_PR_TR) = 0
ST_Render "D IY1 | B UW1 | N AA1 M | AY1 L | W EH1 L", 0
ST_Assert stLen = stLenOff And stSum = stSumOff, "with glides off the switch changes nothing"
spkFx(SPK_FX_GL) = -1

Print "--- keyframes ---"
spkProto(SPK_PR_TR) = -1
SPK_SayPhones "T IY1"
ST_PlayInto SPK_IY
ST_Assert spkTrOn And spkTrN > 2, "IY after T glides in through keyframes (" + Str$(spkTrN) + ")"
ST_Assert spkGlIn = CLNG(spkGLIDE * SPK_TR_GLIDE), "over the halved glide length after T (#461: " + Str$(spkGlIn) + " samples)"
stOk = -1
For stI = 1 To spkTrN - 1
    If spkTrF(stI, 1) < spkTrF(stI - 1, 1) Or spkTrPos(stI) < spkTrPos(stI - 1) Then stOk = 0
Next stI
ST_Assert stOk, "F2 rises step by step, in time order"
ST_Assert spkTrF(0, 1) = spkF2(SPK_D) And spkTrF(0, 2) = spkF3(SPK_D), "from the alveolar locus itself: a voiceless stop is not pulled toward the vowel (" + Str$(spkTrF(0, 1)) + " Hz)"
ST_Assert spkTrF(0, 0) = spkF1(SPK_IY), "F1 starts at the vowel's, not the locus's low F1 (#461: F1 cutback after an aspirated stop)"
ST_Assert spkTrF(spkTrN - 1, 1) = spkF2(SPK_IY) And spkTrLib(spkTrN - 1) = SPK_IY, "and ends on IY's own table"
ST_Assert SPK_TrPull!(SPK_P) = 0 And SPK_TrPull!(SPK_T) = 0 And SPK_TrPull!(SPK_K) = 0, "P T K are never pulled"

SPK_SayPhones "K AA1"
ST_PlayInto SPK_AA
ST_Assert spkTrOn And spkGlIn = spkGLIDE, "AA after K glides in over the shipped glide length (" + Str$(spkGlIn) + " samples)"
ST_Assert spkTrF(0, 1) = spkF2(SPK_G) And spkTrF(0, 2) = spkF3(SPK_G), "from K's velar locus unmoved (" + Str$(spkTrF(0, 1)) + " Hz)"
ST_Assert spkTrF(0, 0) = spkF1(SPK_AA), "with F1 at AA's from voice onset (#461: a low F1 there was heard as G)"

SPK_SayPhones "AA1 K"
ST_PlayInto SPK_AA
ST_Assert spkTrOn And spkTrF(spkTrN - 1, 0) = spkF1(SPK_G), "into K's closure F1 still falls to the locus's (" + Str$(spkTrF(spkTrN - 1, 0)) + " Hz)"

SPK_SayPhones "S IY1 Z"
ST_PlayInto SPK_IY
ST_Assert spkTrOn And spkGlIn = CLNG(spkGLIDE * SPK_TR_GLIDE) And spkGlOut = spkGlIn, "next to other consonants the glides are" + Str$(SPK_TR_GLIDE) + " of the shipped length (" + Str$(spkGlIn) + " of" + Str$(spkGLIDE) + " samples)"

SPK_SayPhones "IY1 K"
ST_PlayInto SPK_IY
ST_Assert spkTrOn And spkTrF(spkTrN - 1, 1) = spkF2(SPK_G), "IY glides out to K's velar locus unmoved (" + Str$(spkTrF(spkTrN - 1, 1)) + " Hz)"

SPK_SayPhones "D IY1"
ST_PlayInto SPK_D
ST_Assert spkPrRel And spkTrOn, "a D release into IY glides through keyframes"
ST_Assert Abs(spkTrF(0, 1) - (spkF2(SPK_D) + SPK_TrPull!(SPK_D) * (spkF2(SPK_IY) - spkF2(SPK_D)))) < 1, "from the alveolar onset pulled toward IY (" + Str$(spkTrF(0, 1)) + " Hz)"

SPK_SayPhones "B IY1"
ST_PlayInto SPK_B
ST_Assert SPK_TrPull!(SPK_B) < 0.8 And Abs(spkTrF(0, 1) - (spkF2(SPK_B) + SPK_TrPull!(SPK_B) * (spkF2(SPK_IY) - spkF2(SPK_B)))) < 1, "a B onset is pulled" + Str$(SPK_TrPull!(SPK_B)) + " of the way toward IY (" + Str$(spkTrF(0, 1)) + " Hz)"

SPK_SayPhones "G UW1"
ST_PlayInto SPK_G
ST_Assert spkPrRel And spkTrOn, "a G release into UW glides through keyframes"
ST_Assert spkTrF(0, 1) < spkF2(SPK_G) - 500, "from a velar onset backed toward UW (" + Str$(spkTrF(0, 1)) + " Hz, G's locus" + Str$(spkF2(SPK_G)) + ")"
ST_Assert spkTrPos(0) = spkRelAt, "starting at the release"
spkProto(SPK_PR_TR) = 0
SPK_SayPhones "T IY1"
ST_PlayInto SPK_IY
ST_Assert spkTrOn = 0 And spkGlIn = spkGLIDE, "off: the shipped glide length (" + Str$(spkGlIn) + " samples)"

Print "--- one moving peak ---"
spkTrVar = 1 : spkTrLv = 3
SPK_TrTable 0, -1, 500, 1000, 2600, 0
For stK = 1 To 40 : stA(stK) = ST_Harm!(0, stK) : Next stK
SPK_TrTable 0, -1, 500, 2000, 2600, 0
For stK = 1 To 40 : stB(stK) = ST_Harm!(0, stK) : Next stK
SPK_TrTable 0, -1, 500, 1500, 2600, 0
For stK = 1 To 40 : stMid(stK) = ST_Harm!(0, stK) : Next stK
stBest = 0
For stK = 9 To 20
    If stMid(stK) > stBest Then stBest = stMid(stK) : stBestK = stK
Next stK
ST_Assert Abs(stBestK * spkLvF0(3) - 1500) <= spkLvF0(3), "the table half way peaks at 1500 Hz (harmonic" + Str$(stBestK) + ")"
stBest = 0
For stK = 9 To 20
    stX = 0.5 * (stA(stK) + stB(stK))
    If stX > stBest Then stBest = stX : stBestK = stK
Next stK
ST_Assert Abs(stBestK * spkLvF0(3) - 1500) > 3 * spkLvF0(3), "a 50/50 crossfade peaks at an end instead (harmonic" + Str$(stBestK) + ")"
stK = 14
ST_Assert stMid(stK) > 2 * 0.5 * (stA(stK) + stB(stK)), "at 1500 Hz the moved peak is over twice the crossfade's level"
SPK_TrTable 1, SPK_IY, 0, 0, 0, 0
stOk = -1
For stI = 0 To SPK_WAVE_LEN - 1
    If spkTrTab(1, stI) <> spkWaveLib(1, SPK_IY, 3, stI) Then stOk = 0
Next stI
ST_Assert stOk, "a keyframe on a phoneme is its library table"

Print "--- bounds ---"
spkProto(SPK_PR_TR) = -1
ST_Render "AY1 L AW1 R OY1 W | Y UW1 L AY1 | M AY1 N | AW1 N D | G OY1 L | B EY1 Z | AY1 R AY1 L", 0
ST_Assert stMaxN <= SPK_TR_MAX And stMaxN <= 3 * SPK_TR_STEPS + 1, "a phoneme never plans more keyframes than the arrays hold (" + Str$(stMaxN) + ")"

ST_Render "AY1 L AW1 R OY1 W | Y UW1 L AY1 | M AY1 N | AW1 N D | G OY1 L | B EY1 Z | AY1 R AY1 L", 3
ST_Assert stMaxN <= SPK_TR_MAX, "nor at the FAST preset (" + Str$(stMaxN) + ")"

Print ""
Print "=== " + LTrim$(Str$(stPassed + stFailed)) + " tests: " + LTrim$(Str$(stPassed)) + " passed, " + LTrim$(Str$(stFailed)) + " failed ==="
If stFailed > 0 Then System 1 Else System 0
