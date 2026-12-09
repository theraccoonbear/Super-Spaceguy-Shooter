' spk_kburst_test.bas -- K burst switches (#487): proto_k_compact_burst, proto_k_multiple_burst
'
' Each switch loads from its proto_* key and is saved back, has its default in SPK_Init and the shipped
' speech.ini. Compact burst: K's burst is louder and its resonator SPK_KC_BW wide, narrower than K.noise_bw.
' Multiple burst: after the burst K has SPK_KM_N - 1 further transients, SPK_KM_GAP apart, on top of the
' aspiration, which is unchanged around them. Neither changes how long a line lasts, P T and G, or anything
' without stop bursts.
'
' Build: ./tools/buildqb tests/spk_kburst_test.bas
' Run:   ./builds/spk_kburst_test    (exit 0 = pass, exit 1 = any failure)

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

Sub DBG_Print (kbDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'

Dim Shared kbPassed As Integer, kbFailed As Integer

Sub KB_Assert (kbCond As Integer, kbName As String)
    If kbCond Then
        Print "PASS  " + kbName
        kbPassed = kbPassed + 1
    Else
        Print "FAIL  " + kbName
        kbFailed = kbFailed + 1
    End If
End Sub

' Render an ARPAbet line with a fixed seed: its sample count and a checksum.
Dim Shared kbLen As Long, kbSum As Double
Sub KB_Render (kbPh As String)
    SPK_SayPhones kbPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    kbLen = 0 : kbSum = 0
    Do While spkPhoneIdx < spkPhoneCount
        SPK_Advance
        kbLen = kbLen + 1
        kbSum = kbSum + spkSampleOut * (1 + (kbLen Mod 97))
        If kbLen > 5000000 Then Exit Do
    Loop
End Sub

' Play line kbPh through its phoneme number kbAt (0-based), the stop whose release is measured. kbE(j) is
' the energy of the samples j * kbWin to (j + 1) * kbWin - 1 after the release; kbRelAt the release sample, kbRa2 the burst resonator's a2.
Const KB_WINS = 24
Dim Shared kbE(0 To KB_WINS - 1) As Double, kbWin As Long, kbRelAt As Long, kbRa2 As Double
Sub KB_Measure (kbPh As String, kbAt As Integer)
    Dim kbJ As Long, kbI As Integer
    For kbI = 0 To KB_WINS - 1 : kbE(kbI) = 0 : Next kbI
    kbWin = spkKmGap \ 4
    SPK_SayPhones kbPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    Do While spkPhoneIdx <= kbAt And spkPhoneIdx < spkPhoneCount
        SPK_Advance
        If spkPhoneIdx = kbAt Then
            kbRelAt = spkRelAt : kbRa2 = spkRA2   ' set by SPK_BuildWave at the stop's first sample
            If spkSamplePos > kbRelAt Then
                kbJ = (spkSamplePos - kbRelAt - 1) \ kbWin
                If kbJ < KB_WINS Then
                    kbE(kbJ) = kbE(kbJ) + spkSampleOut * spkSampleOut
                End If
            End If
        End If
    Loop
End Sub

' A switch's key, default and load/save round trip.
Sub KB_Switch (kbP As Integer, kbKey As String, kbDef As Integer)
    Dim kbOk As Integer, kbSave As String, kbOther As Integer
    kbOther = SPK_PR_HH
    KB_Assert 0 = 0 And (spkPrDef(kbP) <> 0) = (kbDef <> 0), kbKey + ": default " + Str$(kbDef)
    KB_Assert SPK_PrKey$(kbP) = kbKey, kbKey + ": its speech.ini key"
    kbOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
    KB_Assert kbOk And (spkProto(kbP) <> 0) = (kbDef <> 0), kbKey + ": the shipped speech.ini has its default"
    KB_Assert InStr(_EMBEDDED$("CFGSPEECH"), kbKey + "=" + LTrim$(Str$(Abs(kbDef)))) > 0, kbKey + ": and says so"
    kbOk = SPK_ProsodyLoad%(kbKey + "=" + LTrim$(Str$(1 + kbDef)))
    KB_Assert kbOk And (spkProto(kbP) <> 0) = (kbDef = 0) And spkProto(kbOther) = spkPrDef(kbOther), kbKey + ": the other value switches it, other switches keep their defaults"
    kbSave = SPK_ProsodySave$("")
    KB_Assert InStr(kbSave, kbKey + "=" + LTrim$(Str$(1 + kbDef))) > 0, kbKey + ": saved when not at its default"
    kbOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
    kbSave = SPK_ProsodySave$("")
    KB_Assert InStr(kbSave, kbKey) = 0, kbKey + ": left out of a save while at its default"
    KB_Assert SPK_ProsodyLoad%(kbKey + "=2") = 0, kbKey + ": a value other than 0 or 1 is refused"
    KB_Assert Len(SPK_PrName$(kbP)) > 0 And Len(SPK_PrDesc$(kbP)) > 0, kbKey + ": a speechtune row name and description"
    kbOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
End Sub

Print "=== spk_kburst_test ==="
Print ""

SPK_Init
Dim kbOk As Integer, kbLenOff As Long, kbSumOff As Double, kbBurstOff As Double
Dim kbBurst As Double, kbRa2Off As Double, kbI As Integer, kbHi As Integer
Dim kbEOff(0 To KB_WINS - 1) As Double

Print "--- switches ---"
KB_Switch SPK_PR_KC, "proto_k_compact_burst", -1
KB_Switch SPK_PR_KM, "proto_k_multiple_burst", -1

Print "--- compact burst ---"
kbOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
spkProto(SPK_PR_KM) = 0
spkProto(SPK_PR_KC) = 0
KB_Measure "AA1 K AA1", 1
kbBurstOff = kbE(0) + kbE(1) : kbRa2Off = kbRa2
spkProto(SPK_PR_KC) = -1
KB_Measure "AA1 K AA1", 1
kbBurst = kbE(0) + kbE(1)
KB_Assert kbBurst > kbBurstOff * 1.5, "on: K's burst is louder (energy" + Str$(kbBurst) + " vs" + Str$(kbBurstOff) + " off)"
KB_Assert Abs(kbRa2 - Exp(-2 * 3.141592653589793# * SPK_KC_BW / SAMPLE_RATE)) < 0.000001 And kbRa2 > kbRa2Off, "on: its resonator is" + Str$(SPK_KC_BW) + " Hz wide, narrower than K.noise_bw (pole radius squared" + Str$(kbRa2) + " vs" + Str$(kbRa2Off) + ")"
KB_Render "AA1 K AA1 | K OW1 L D"
kbLenOff = kbLen : kbSumOff = kbSum
spkProto(SPK_PR_KC) = 0
KB_Render "AA1 K AA1 | K OW1 L D"
KB_Assert kbLen = kbLenOff And kbSum <> kbSumOff, "the line lasts as long and sounds different"

Print "--- multiple burst ---"
spkProto(SPK_PR_KC) = 0 : spkProto(SPK_PR_KM) = 0
KB_Measure "AA1 K", 1
For kbI = 0 To KB_WINS - 1 : kbEOff(kbI) = kbE(kbI) : Next kbI
spkProto(SPK_PR_KM) = -1
KB_Measure "AA1 K", 1
KB_Assert kbE(0) = kbEOff(0) And kbE(1) = kbEOff(1), "on: the burst itself is unchanged"
kbHi = 0 : kbOk = -1
For kbI = 2 To KB_WINS - 1
    If kbI Mod 4 = 0 And kbI \ 4 < SPK_KM_N Then
        If kbE(kbI) > kbEOff(kbI) * 1.2 Then kbHi = kbHi + 1
    ElseIf kbE(kbI) <> kbEOff(kbI) Then
        kbOk = 0
    End If
Next kbI
KB_Assert kbHi = SPK_KM_N - 1, "on:" + Str$(SPK_KM_N - 1) + " transients" + Str$(SPK_KM_GAP) + " samples (48 kHz) apart add energy to the aspiration (" + LTrim$(Str$(kbHi)) + " found)"
KB_Assert kbOk, "on: everywhere else after the burst the aspiration is unchanged"
KB_Render "AA1 K AA1 | K OW1 L D"
kbLenOff = kbLen : kbSumOff = kbSum
spkProto(SPK_PR_KM) = 0
KB_Render "AA1 K AA1 | K OW1 L D"
KB_Assert kbLen = kbLenOff And kbSum <> kbSumOff, "the line lasts as long and sounds different"

Print "--- other sounds ---"
spkProto(SPK_PR_KC) = 0 : spkProto(SPK_PR_KM) = 0
KB_Render "AA1 T AA1 | P IY1 | AA1 G AA1 | T"
kbLenOff = kbLen : kbSumOff = kbSum
spkProto(SPK_PR_KC) = -1 : spkProto(SPK_PR_KM) = -1
KB_Render "AA1 T AA1 | P IY1 | AA1 G AA1 | T"
KB_Assert kbLen = kbLenOff And kbSum = kbSumOff, "P T G are unchanged"
spkFx(SPK_FX_BU) = 0
KB_Render "AA1 K AA1 | K OW1 L D"
kbLenOff = kbLen : kbSumOff = kbSum
spkProto(SPK_PR_KC) = 0 : spkProto(SPK_PR_KM) = 0
KB_Render "AA1 K AA1 | K OW1 L D"
KB_Assert kbLen = kbLenOff And kbSum = kbSumOff, "without stop bursts the switches change nothing"
spkFx(SPK_FX_BU) = -1

Print ""
Print "=== " + LTrim$(Str$(kbPassed + kbFailed)) + " tests: " + LTrim$(Str$(kbPassed)) + " passed, " + LTrim$(Str$(kbFailed)) + " failed ==="
If kbFailed > 0 Then System 1 Else System 0
