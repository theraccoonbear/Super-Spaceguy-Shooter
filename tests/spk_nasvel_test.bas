' spk_nasvel_test.bas -- nasal place and velar locus switches (#475): proto_nasal_glide_out,
' proto_nasal_onset, proto_velar_locus
'
' Each switch loads from its proto_* key and is saved back, has its default in SPK_Init and the shipped
' speech.ini. Glide out: a vowel before N ends at a higher F2 than before M (the D vs B locus), the line
' lasts as long, a line without M N NG is unchanged, and without formant transitions nothing changes.
' Nasal onset: a nasal after a vowel sounds different, one after a pause does not. Velar locus: the
' locus F2 is low before back vowels and high before front ones, G's burst is lower before UW than
' before IY, G's release into a vowel starts at that F2, NG's place follows the vowel, and K is unchanged.
'
' Build: ./tools/buildqb tests/spk_nasvel_test.bas
' Run:   ./builds/spk_nasvel_test    (exit 0 = pass, exit 1 = any failure)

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

Sub DBG_Print (nvDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'

Dim Shared nvPassed As Integer, nvFailed As Integer

Sub NV_Assert (nvCond As Integer, nvName As String)
    If nvCond Then
        Print "PASS  " + nvName
        nvPassed = nvPassed + 1
    Else
        Print "FAIL  " + nvName
        nvFailed = nvFailed + 1
    End If
End Sub

' Render an ARPAbet line with a fixed seed: its sample count and a checksum.
Dim Shared nvLen As Long, nvSum As Double
Sub NV_Render (nvPh As String)
    SPK_SayPhones nvPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    nvLen = 0 : nvSum = 0
    Do While spkPhoneIdx < spkPhoneCount
        SPK_Advance
        nvLen = nvLen + 1
        nvSum = nvSum + spkSampleOut * (1 + (nvLen Mod 97))
        If nvLen > 5000000 Then Exit Do
    Loop
End Sub

' Play line nvPh up to the first sample of its phoneme number nvAt (0-based).
Sub NV_PlayInto (nvPh As String, nvAt As Integer)
    SPK_SayPhones nvPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    Do While spkPhoneIdx < nvAt Or spkSamplePos = 0
        SPK_Advance
        If spkPhoneIdx >= spkPhoneCount Then Exit Do
    Loop
End Sub

' A switch's key, default and load/save round trip.
Sub NV_Switch (nvP As Integer, nvKey As String, nvDef As Integer)
    Dim nvOk As Integer, nvSave As String, nvOther As Integer
    nvOther = SPK_PR_HH
    NV_Assert 0 = 0 And (spkPrDef(nvP) <> 0) = (nvDef <> 0), nvKey + ": default " + Str$(nvDef)
    NV_Assert SPK_PrKey$(nvP) = nvKey, nvKey + ": its speech.ini key"
    nvOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
    NV_Assert nvOk And (spkProto(nvP) <> 0) = (nvDef <> 0), nvKey + ": the shipped speech.ini has its default"
    NV_Assert InStr(_EMBEDDED$("CFGSPEECH"), nvKey + "=" + LTrim$(Str$(Abs(nvDef)))) > 0, nvKey + ": and says so"
    nvOk = SPK_ProsodyLoad%(nvKey + "=" + LTrim$(Str$(1 + nvDef)))
    NV_Assert nvOk And (spkProto(nvP) <> 0) = (nvDef = 0) And spkProto(nvOther) = spkPrDef(nvOther), nvKey + ": the other value switches it, other switches keep their defaults"
    nvSave = SPK_ProsodySave$("")
    NV_Assert InStr(nvSave, nvKey + "=" + LTrim$(Str$(1 + nvDef))) > 0, nvKey + ": saved when not at its default"
    nvOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
    nvSave = SPK_ProsodySave$("")
    NV_Assert InStr(nvSave, nvKey) = 0, nvKey + ": left out of a save while at its default"
    NV_Assert SPK_ProsodyLoad%(nvKey + "=2") = 0, nvKey + ": a value other than 0 or 1 is refused"
    nvOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
End Sub

Print "=== spk_nasvel_test ==="
Print ""

SPK_Init
Dim nvOk As Integer, nvLenOff As Long, nvSumOff As Double, nvN As Single, nvM As Single, nvA As Double, nvB As Double

Print "--- switches ---"
NV_Switch SPK_PR_NGO, "proto_nasal_glide_out", -1
NV_Switch SPK_PR_NLP, "proto_nasal_onset", -1
NV_Switch SPK_PR_VEL, "proto_velar_locus", -1

Print "--- nasal glide out ---"
nvOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
spkProto(SPK_PR_NLP) = 0 : spkProto(SPK_PR_VEL) = 0
spkProto(SPK_PR_NGO) = -1
NV_PlayInto "AA1 N", 0
NV_Assert spkTrOn And spkGlOut > 0, "on: AA before N glides out (" + Str$(spkGlOut) + " samples)"
nvN = spkTrF(spkTrN - 1, 1)
NV_PlayInto "AA1 M", 0
nvM = spkTrF(spkTrN - 1, 1)
NV_Assert nvN > nvM + 300, "on: it ends at a higher F2 before N than before M (" + Str$(nvN) + " vs" + Str$(nvM) + ")"
NV_PlayInto "AA1 N", 1
NV_Assert spkTrOn And Abs(spkTrF(0, 1) - nvN) < 1, "on: N glides in from where the vowel ended (" + Str$(spkTrF(0, 1)) + ")"
NV_Render "AA1 N | IY1 M | AO1 NG"
nvLenOff = nvLen : nvSumOff = nvSum
spkProto(SPK_PR_NGO) = 0
NV_PlayInto "AA1 N", 0
NV_Assert spkGlOut = 0, "off: AA before N does not glide out"
NV_Render "AA1 N | IY1 M | AO1 NG"
NV_Assert nvLen = nvLenOff And nvSum <> nvSumOff, "the line lasts as long and sounds different"
NV_Render "AA1 L | IY1 R"
nvLenOff = nvLen : nvSumOff = nvSum
spkProto(SPK_PR_NGO) = -1
NV_Render "AA1 L | IY1 R"
NV_Assert nvLen = nvLenOff And nvSum = nvSumOff, "a line without M N NG is unchanged"
spkProto(SPK_PR_TR) = 0
NV_Render "AA1 N | IY1 M"
nvLenOff = nvLen : nvSumOff = nvSum
spkProto(SPK_PR_NGO) = 0
NV_Render "AA1 N | IY1 M"
NV_Assert nvLen = nvLenOff And nvSum = nvSumOff, "without formant transitions the switch changes nothing"
spkProto(SPK_PR_TR) = -1

Print "--- nasal onset ---"
spkProto(SPK_PR_NGO) = 0 : spkProto(SPK_PR_NLP) = 0
NV_Render "AA1 N AA1"
nvLenOff = nvLen : nvSumOff = nvSum
spkProto(SPK_PR_NLP) = -1
NV_Render "AA1 N AA1"
NV_Assert nvLen = nvLenOff And nvSum <> nvSumOff, "on: N after a vowel sounds different, the line lasts as long"
NV_Render "N AA1"
nvLenOff = nvLen : nvSumOff = nvSum
spkProto(SPK_PR_NLP) = 0
NV_Render "N AA1"
NV_Assert nvLen = nvLenOff And nvSum = nvSumOff, "a nasal at the start of a line is unchanged"
spkFx(SPK_FX_NL) = 0
NV_Render "AA1 N AA1"
nvLenOff = nvLen : nvSumOff = nvSum
spkProto(SPK_PR_NLP) = -1
NV_Render "AA1 N AA1"
NV_Assert nvLen = nvLenOff And nvSum = nvSumOff, "with nasals and liquids off the switch changes nothing"
spkFx(SPK_FX_NL) = -1

Print "--- velar locus ---"
NV_Assert SPK_VelF2!(spkF2(SPK_UW)) = SPK_VEL_LO And SPK_VelF2!(spkF2(SPK_IY)) = SPK_VEL_HI, "F2" + Str$(SPK_VEL_LO) + " before UW," + Str$(SPK_VEL_HI) + " before IY"
NV_Assert SPK_VelF2!(spkF2(SPK_AH)) > SPK_VEL_LO And SPK_VelF2!(spkF2(SPK_AH)) < SPK_VEL_HI, "in between before AH (" + Str$(SPK_VelF2!(spkF2(SPK_AH))) + ")"
spkProto(SPK_PR_VEL) = -1
SPK_VelBurst SPK_G, SPK_UW
nvA = spkRA1
SPK_VelBurst SPK_G, SPK_IY
nvB = spkRA1
NV_Assert nvA > nvB, "G's burst is lower before UW than before IY (resonator a1" + Str$(nvA) + " vs" + Str$(nvB) + ")"
NV_PlayInto "G UW1", 0
NV_Assert spkTrOn And Abs(spkTrF(0, 1) - SPK_VEL_LO) < 1, "on: G's release into UW starts at the backed locus (" + Str$(spkTrF(0, 1)) + ")"
NV_PlayInto "K UW1", 1
NV_Assert spkTrOn And Abs(spkTrF(0, 1) - spkF2(SPK_G)) < 1, "on: K keeps G's table F2 (" + Str$(spkTrF(0, 1)) + ")"
spkProto(SPK_PR_NGO) = -1
NV_PlayInto "AO1 NG", 0
nvN = spkTrF(spkTrN - 1, 1)
NV_PlayInto "IY1 NG", 0
nvM = spkTrF(spkTrN - 1, 1)
NV_Assert Abs(nvN - SPK_VEL_LO) < 1 And Abs(nvM - SPK_VEL_HI) < 1, "with the nasal glide out, AO glides toward a backed NG, IY a fronted one (" + Str$(nvN) + " vs" + Str$(nvM) + ")"
spkProto(SPK_PR_VEL) = 0
NV_PlayInto "G UW1", 0
NV_Assert spkTrOn And Abs(spkTrF(0, 1) - SPK_VEL_LO) > 50, "off: it starts from G's table F2 pulled toward UW (" + Str$(spkTrF(0, 1)) + ")"
NV_Render "G UW1 | G IY1 | AA1 G | AO1 NG"
nvLenOff = nvLen : nvSumOff = nvSum
spkProto(SPK_PR_VEL) = -1
NV_Render "G UW1 | G IY1 | AA1 G | AO1 NG"
NV_Assert nvLen = nvLenOff And nvSum <> nvSumOff, "on: G and NG sound different, the line lasts as long"
NV_Render "K UW1 | K IY1 | AA1 K | T UW1 | D IY1"
nvLenOff = nvLen : nvSumOff = nvSum
spkProto(SPK_PR_VEL) = 0
NV_Render "K UW1 | K IY1 | AA1 K | T UW1 | D IY1"
NV_Assert nvLen = nvLenOff And nvSum = nvSumOff, "a line without G NG is unchanged (K too)"

Print ""
Print "=== " + LTrim$(Str$(nvPassed + nvFailed)) + " tests: " + LTrim$(Str$(nvPassed)) + " passed, " + LTrim$(Str$(nvFailed)) + " failed ==="
If nvFailed > 0 Then System 1 Else System 0
