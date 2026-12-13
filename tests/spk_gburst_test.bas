' spk_gburst_test.bas -- G burst and voice onset switches (#519): proto_g_compact_burst, proto_g_voice_onset
'
' Each switch loads from its proto_* key and is saved back, and has its default in SPK_Init and the shipped
' speech.ini. On, G's release burst is louder (compact burst), and the voicing straight after the burst is
' quieter while it fades in (voice onset). How long a line lasts, K, D, B, and anything without stop bursts
' are unchanged.
'
' Build: ./tools/buildqb tests/spk_gburst_test.bas
' Run:   ./builds/spk_gburst_test    (exit 0 = pass, exit 1 = any failure)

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

Sub DBG_Print (gbDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'

Dim Shared gbPassed As Integer, gbFailed As Integer

Sub GB_Assert (gbCond As Integer, gbName As String)
    If gbCond Then
        Print "PASS  " + gbName
        gbPassed = gbPassed + 1
    Else
        Print "FAIL  " + gbName
        gbFailed = gbFailed + 1
    End If
End Sub

' Render an ARPAbet line with a fixed seed: its sample count and a checksum.
Dim Shared gbLen As Long, gbSum As Double
Sub GB_Render (gbPh As String)
    SPK_SayPhones gbPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    gbLen = 0 : gbSum = 0
    Do While spkPhoneIdx < spkPhoneCount
        SPK_Advance
        gbLen = gbLen + 1
        gbSum = gbSum + spkSampleOut * (1 + (gbLen Mod 97))
        If gbLen > 5000000 Then Exit Do
    Loop
End Sub

' Play line gbPh through its phoneme number gbAt (0-based), a voiced stop: the energy of its burst (gbBu)
' and of the voicing in the next 10 ms after it (gbVo).
Dim Shared gbBu As Double, gbVo As Double
Sub GB_Measure (gbPh As String, gbAt As Integer)
    Dim gbRel As Long
    gbBu = 0 : gbVo = 0
    SPK_SayPhones gbPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    Do While spkPhoneIdx <= gbAt And spkPhoneIdx < spkPhoneCount
        SPK_Advance
        If spkPhoneIdx = gbAt And spkSamplePos > spkRelAt Then
            gbRel = spkSamplePos - spkRelAt - 1
            If gbRel < spkBURSTV Then
                gbBu = gbBu + spkSampleOut * spkSampleOut
            ElseIf gbRel < spkBURSTV + AUD_N&(480) Then
                gbVo = gbVo + spkSampleOut * spkSampleOut
            End If
        End If
    Loop
End Sub

Print "=== spk_gburst_test ==="
Print ""

SPK_Init
Dim gbOk As Integer, gbSave As String, gbLenOff As Long, gbSumOff As Double
Dim gbBuOff As Double, gbVoOff As Double, gbI As Integer, gbP As Integer, gbKey As String

Print "--- switches ---"
For gbI = 0 To 1
    If gbI = 0 Then gbP = SPK_PR_GC : gbKey = "proto_g_compact_burst" Else gbP = SPK_PR_GV : gbKey = "proto_g_voice_onset"
    GB_Assert spkPrDef(gbP) <> 0, gbKey + ": on by default"
    GB_Assert SPK_PrKey$(gbP) = gbKey, gbKey + ": its speech.ini key"
    gbOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
    GB_Assert gbOk And spkProto(gbP) <> 0 And InStr(_EMBEDDED$("CFGSPEECH"), gbKey + "=1") > 0, gbKey + ": on in the shipped speech.ini"
    gbOk = SPK_ProsodyLoad%(gbKey + "=0")
    GB_Assert gbOk And spkProto(gbP) = 0 And spkProto(SPK_PR_KC) = spkPrDef(SPK_PR_KC), gbKey + ": 0 switches it off, other switches keep their defaults"
    gbSave = SPK_ProsodySave$("")
    GB_Assert InStr(gbSave, gbKey + "=0") > 0, gbKey + ": saved when not at its default"
    gbOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
    gbSave = SPK_ProsodySave$("")
    GB_Assert InStr(gbSave, gbKey) = 0, gbKey + ": left out of a save while at its default"
    GB_Assert SPK_ProsodyLoad%(gbKey + "=2") = 0, gbKey + ": a value other than 0 or 1 is refused"
    GB_Assert Len(SPK_PrName$(gbP)) > 0 And Len(SPK_PrDesc$(gbP)) > 0, gbKey + ": a speechtune row name and description"
Next gbI
gbOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))

Print "--- G compact burst ---"
spkProto(SPK_PR_GV) = 0 : spkProto(SPK_PR_GC) = 0
GB_Measure "AA1 G IY1", 1
gbBuOff = gbBu
spkProto(SPK_PR_GC) = -1
GB_Measure "AA1 G IY1", 1
GB_Assert gbBuOff > 0 And gbBu > 2 * gbBuOff, "on: G's burst is louder (" + Str$(gbBu / gbBuOff) + " times the energy)"

Print "--- G voice onset ---"
spkProto(SPK_PR_GC) = 0
GB_Measure "AA1 G IY1", 1
gbBuOff = gbBu : gbVoOff = gbVo
spkProto(SPK_PR_GV) = -1
GB_Measure "AA1 G IY1", 1
GB_Assert gbVoOff > 0 And gbVo < 0.5 * gbVoOff, "on: the voicing just after the burst is quieter (" + Str$(gbVo / gbVoOff) + " times the energy)"
GB_Assert gbBu < gbBuOff, "on: under the burst the voicing has only begun"

Print "--- whole lines ---"
spkProto(SPK_PR_GC) = -1 : spkProto(SPK_PR_GV) = -1
GB_Render "G R OW1 | AA1 G IY1 | R OW1 G"
gbLenOff = gbLen : gbSumOff = gbSum
spkProto(SPK_PR_GC) = 0 : spkProto(SPK_PR_GV) = 0
GB_Render "G R OW1 | AA1 G IY1 | R OW1 G"
GB_Assert gbLen = gbLenOff And gbSum <> gbSumOff, "a line with G lasts as long and sounds different"
GB_Render "AA1 K IY1 | AA1 D AA1 | B AA1 | AA1 D"
gbLenOff = gbLen : gbSumOff = gbSum
spkProto(SPK_PR_GC) = -1 : spkProto(SPK_PR_GV) = -1
GB_Render "AA1 K IY1 | AA1 D AA1 | B AA1 | AA1 D"
GB_Assert gbLen = gbLenOff And gbSum = gbSumOff, "K, D and B are unchanged"
spkFx(SPK_FX_BU) = 0
GB_Render "G R OW1 | AA1 G IY1 | R OW1 G"
gbLenOff = gbLen : gbSumOff = gbSum
spkProto(SPK_PR_GC) = 0 : spkProto(SPK_PR_GV) = 0
GB_Render "G R OW1 | AA1 G IY1 | R OW1 G"
GB_Assert gbLen = gbLenOff And gbSum = gbSumOff, "without stop bursts the switches change nothing"
spkFx(SPK_FX_BU) = -1

Print ""
Print "=== " + LTrim$(Str$(gbPassed + gbFailed)) + " tests: " + LTrim$(Str$(gbPassed)) + " passed, " + LTrim$(Str$(gbFailed)) + " failed ==="
If gbFailed > 0 Then System 1 Else System 0
