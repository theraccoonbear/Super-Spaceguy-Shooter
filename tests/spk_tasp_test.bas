' spk_tasp_test.bas -- T aspiration switch (#504): proto_t_aspiration
'
' The switch loads from its proto_* key and is saved back, and has its default in SPK_Init and the shipped
' speech.ini. On, T's aspiration before a vowel is weighted toward the vowel's F3 with T's burst resonator
' added, so it is brighter (more of its energy in the sample-to-sample difference). T's burst, how long a
' line lasts, P and K, a T not before a vowel, and anything without stop bursts or aspiration are unchanged.
'
' Build: ./tools/buildqb tests/spk_tasp_test.bas
' Run:   ./builds/spk_tasp_test    (exit 0 = pass, exit 1 = any failure)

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

Sub DBG_Print (taDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'

Dim Shared taPassed As Integer, taFailed As Integer

Sub TA_Assert (taCond As Integer, taName As String)
    If taCond Then
        Print "PASS  " + taName
        taPassed = taPassed + 1
    Else
        Print "FAIL  " + taName
        taFailed = taFailed + 1
    End If
End Sub

' Render an ARPAbet line with a fixed seed: its sample count and a checksum.
Dim Shared taLen As Long, taSum As Double
Sub TA_Render (taPh As String)
    SPK_SayPhones taPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    taLen = 0 : taSum = 0
    Do While spkPhoneIdx < spkPhoneCount
        SPK_Advance
        taLen = taLen + 1
        taSum = taSum + spkSampleOut * (1 + (taLen Mod 97))
        If taLen > 5000000 Then Exit Do
    Loop
End Sub

' Play line taPh through its phoneme number taAt (0-based), a stop: the energy of its burst (taBu), of its
' aspiration (taAs) and of the aspiration's sample-to-sample difference (taDf, a rough high-pass).
Dim Shared taBu As Double, taAs As Double, taDf As Double
Sub TA_Measure (taPh As String, taAt As Integer)
    Dim taPrev As Single, taRel As Long
    taBu = 0 : taAs = 0 : taDf = 0 : taPrev = 0
    SPK_SayPhones taPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    Do While spkPhoneIdx <= taAt And spkPhoneIdx < spkPhoneCount
        SPK_Advance
        If spkPhoneIdx = taAt And spkSamplePos > spkRelAt Then
            taRel = spkSamplePos - spkRelAt - 1
            If taRel < spkBURST Then
                taBu = taBu + spkSampleOut * spkSampleOut
            Else
                taAs = taAs + spkSampleOut * spkSampleOut
                taDf = taDf + (spkSampleOut - taPrev) * (spkSampleOut - taPrev)
            End If
            taPrev = spkSampleOut
        End If
    Loop
End Sub

Print "=== spk_tasp_test ==="
Print ""

SPK_Init
Dim taOk As Integer, taSave As String, taLenOff As Long, taSumOff As Double
Dim taBuOff As Double, taAsOff As Double, taDfOff As Double

Print "--- switch ---"
TA_Assert spkPrDef(SPK_PR_TASP) <> 0, "proto_t_aspiration: on by default"
TA_Assert SPK_PrKey$(SPK_PR_TASP) = "proto_t_aspiration", "its speech.ini key"
taOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
TA_Assert taOk And spkProto(SPK_PR_TASP) <> 0, "the shipped speech.ini has it on"
TA_Assert InStr(_EMBEDDED$("CFGSPEECH"), "proto_t_aspiration=1") > 0, "and says so"
taOk = SPK_ProsodyLoad%("proto_t_aspiration=0")
TA_Assert taOk And spkProto(SPK_PR_TASP) = 0 And spkProto(SPK_PR_HH) = spkPrDef(SPK_PR_HH), "0 switches it off, other switches keep their defaults"
taSave = SPK_ProsodySave$("")
TA_Assert InStr(taSave, "proto_t_aspiration=0") > 0, "saved when not at its default"
taOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
taSave = SPK_ProsodySave$("")
TA_Assert InStr(taSave, "proto_t_aspiration") = 0, "left out of a save while at its default"
TA_Assert SPK_ProsodyLoad%("proto_t_aspiration=2") = 0, "a value other than 0 or 1 is refused"
TA_Assert Len(SPK_PrName$(SPK_PR_TASP)) > 0 And Len(SPK_PrDesc$(SPK_PR_TASP)) > 0, "a speechtune row name and description"
taOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))

Print "--- T before a vowel ---"
spkProto(SPK_PR_TASP) = 0
TA_Measure "AA1 T IY1", 1
taBuOff = taBu : taAsOff = taAs : taDfOff = taDf
spkProto(SPK_PR_TASP) = -1
TA_Measure "AA1 T IY1", 1
TA_Assert taBu = taBuOff, "on: the burst itself is unchanged"
TA_Assert taAs > 0 And taAsOff > 0 And taDf / taAs > 1.2 * (taDfOff / taAsOff), "on: the aspiration is brighter (difference / energy" + Str$(taDf / taAs) + " vs" + Str$(taDfOff / taAsOff) + " off)"
TA_Render "AA1 T IY1 | T UW1"
taLenOff = taLen : taSumOff = taSum
spkProto(SPK_PR_TASP) = 0
TA_Render "AA1 T IY1 | T UW1"
TA_Assert taLen = taLenOff And taSum <> taSumOff, "the line lasts as long and sounds different"

Print "--- other sounds ---"
spkProto(SPK_PR_TASP) = 0
TA_Render "AA1 P IY1 | AA1 K AA1 | AA1 T | AA1 T S"
taLenOff = taLen : taSumOff = taSum
spkProto(SPK_PR_TASP) = -1
TA_Render "AA1 P IY1 | AA1 K AA1 | AA1 T | AA1 T S"
TA_Assert taLen = taLenOff And taSum = taSumOff, "P, K, and T before a pause or a consonant are unchanged"
spkProto(SPK_PR_ASP) = 0
TA_Render "AA1 T IY1 | T UW1"
taLenOff = taLen : taSumOff = taSum
spkProto(SPK_PR_TASP) = 0
TA_Render "AA1 T IY1 | T UW1"
TA_Assert taLen = taLenOff And taSum = taSumOff, "without proto_aspiration_vowel the switch changes nothing"
spkProto(SPK_PR_ASP) = -1 : spkProto(SPK_PR_TASP) = -1
spkFx(SPK_FX_BU) = 0
TA_Render "AA1 T IY1 | T UW1"
taLenOff = taLen : taSumOff = taSum
spkProto(SPK_PR_TASP) = 0
TA_Render "AA1 T IY1 | T UW1"
TA_Assert taLen = taLenOff And taSum = taSumOff, "without stop bursts the switch changes nothing"
spkFx(SPK_FX_BU) = -1

Print ""
Print "=== " + LTrim$(Str$(taPassed + taFailed)) + " tests: " + LTrim$(Str$(taPassed)) + " passed, " + LTrim$(Str$(taFailed)) + " failed ==="
If taFailed > 0 Then System 1 Else System 0
