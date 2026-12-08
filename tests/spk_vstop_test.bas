' spk_vstop_test.bas -- voiced stop switches (#477): proto_voice_bar, proto_voiced_stop_tail
'
' Each switch loads from its proto_* key and is saved back, has its default in SPK_Init and the shipped
' speech.ini. Voice bar: B D G's closure is low-passed (less energy in the sample-to-sample differences),
' the line lasts as long, and without stop bursts nothing changes. Voiced stop tail: a B D G before a pause
' or a consonant releases at SPK_VST_REL and its voicing after the release is quieter, one before a vowel
' or sonorant keeps release.voiced_stop and sounds the same. A line without B D G is unchanged by either.
'
' Build: ./tools/buildqb tests/spk_vstop_test.bas
' Run:   ./builds/spk_vstop_test    (exit 0 = pass, exit 1 = any failure)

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

Sub DBG_Print (vsDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'

Dim Shared vsPassed As Integer, vsFailed As Integer

Sub VS_Assert (vsCond As Integer, vsName As String)
    If vsCond Then
        Print "PASS  " + vsName
        vsPassed = vsPassed + 1
    Else
        Print "FAIL  " + vsName
        vsFailed = vsFailed + 1
    End If
End Sub

' Render an ARPAbet line with a fixed seed: its sample count and a checksum.
Dim Shared vsLen As Long, vsSum As Double
Sub VS_Render (vsPh As String)
    SPK_SayPhones vsPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    vsLen = 0 : vsSum = 0
    Do While spkPhoneIdx < spkPhoneCount
        SPK_Advance
        vsLen = vsLen + 1
        vsSum = vsSum + spkSampleOut * (1 + (vsLen Mod 97))
        If vsLen > 5000000 Then Exit Do
    Loop
End Sub

' Play line vsPh through its phoneme number vsAt (0-based). Over that phoneme: the closure's energy
' (vsCloE) and its sample-to-sample difference energy (vsCloD), the energy after the release (vsRelE),
' and the release sample, the duration and the tail flag seen at its first sample.
Dim Shared vsCloE As Double, vsCloD As Double, vsRelE As Double, vsRelAt As Long, vsDur As Long, vsTail As Integer
Sub VS_Measure (vsPh As String, vsAt As Integer)
    Dim vsPrev As Single, vsFirst As Integer
    SPK_SayPhones vsPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    vsCloE = 0 : vsCloD = 0 : vsRelE = 0 : vsFirst = -1
    Do While spkPhoneIdx <= vsAt And spkPhoneIdx < spkPhoneCount
        If spkPhoneIdx = vsAt Then
            If vsFirst Then
                SPK_Advance
                vsRelAt = spkRelAt : vsTail = spkVstOn : vsDur = SPK_PhoneDur&(spkPhones(vsAt), spkStress(vsAt))
                vsFirst = 0 : vsPrev = spkSampleOut
            Else
                SPK_Advance
                If spkPhoneIdx = vsAt Then
                    If spkSamplePos <= vsRelAt Then
                        vsCloE = vsCloE + spkSampleOut * spkSampleOut
                        vsCloD = vsCloD + (spkSampleOut - vsPrev) * (spkSampleOut - vsPrev)
                    Else
                        vsRelE = vsRelE + spkSampleOut * spkSampleOut
                    End If
                    vsPrev = spkSampleOut
                End If
            End If
        Else
            SPK_Advance
        End If
    Loop
End Sub

' A switch's key, default and load/save round trip.
Sub VS_Switch (vsP As Integer, vsKey As String, vsDef As Integer)
    Dim vsOk As Integer, vsSave As String, vsOther As Integer
    vsOther = SPK_PR_HH
    VS_Assert 0 = 0 And (spkPrDef(vsP) <> 0) = (vsDef <> 0), vsKey + ": default " + Str$(vsDef)
    VS_Assert SPK_PrKey$(vsP) = vsKey, vsKey + ": its speech.ini key"
    vsOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
    VS_Assert vsOk And (spkProto(vsP) <> 0) = (vsDef <> 0), vsKey + ": the shipped speech.ini has its default"
    VS_Assert InStr(_EMBEDDED$("CFGSPEECH"), vsKey + "=" + LTrim$(Str$(Abs(vsDef)))) > 0, vsKey + ": and says so"
    vsOk = SPK_ProsodyLoad%(vsKey + "=" + LTrim$(Str$(1 + vsDef)))
    VS_Assert vsOk And (spkProto(vsP) <> 0) = (vsDef = 0) And spkProto(vsOther) = spkPrDef(vsOther), vsKey + ": the other value switches it, other switches keep their defaults"
    vsSave = SPK_ProsodySave$("")
    VS_Assert InStr(vsSave, vsKey + "=" + LTrim$(Str$(1 + vsDef))) > 0, vsKey + ": saved when not at its default"
    vsOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
    vsSave = SPK_ProsodySave$("")
    VS_Assert InStr(vsSave, vsKey) = 0, vsKey + ": left out of a save while at its default"
    VS_Assert SPK_ProsodyLoad%(vsKey + "=2") = 0, vsKey + ": a value other than 0 or 1 is refused"
    vsOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
End Sub

Print "=== spk_vstop_test ==="
Print ""

SPK_Init
Dim vsOk As Integer, vsLenOff As Long, vsSumOff As Double, vsRatioOn As Double, vsRatioOff As Double, vsEOff As Double

Print "--- switches ---"
VS_Switch SPK_PR_VB, "proto_voice_bar", -1
VS_Switch SPK_PR_VST, "proto_voiced_stop_tail", -1

Print "--- voice bar ---"
vsOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
spkProto(SPK_PR_VST) = 0
spkProto(SPK_PR_VB) = 0
VS_Measure "AA1 D AA1", 1
vsRatioOff = vsCloD / vsCloE
spkProto(SPK_PR_VB) = -1
VS_Measure "AA1 D AA1", 1
vsRatioOn = vsCloD / vsCloE
VS_Assert vsCloE > 0 And vsRatioOn < vsRatioOff / 2, "on: D's closure is low-passed (difference/energy" + Str$(vsRatioOn) + " vs" + Str$(vsRatioOff) + " off)"
VS_Render "AA1 D AA1 | B IY1 | AA1 G"
vsLenOff = vsLen : vsSumOff = vsSum
spkProto(SPK_PR_VB) = 0
VS_Render "AA1 D AA1 | B IY1 | AA1 G"
VS_Assert vsLen = vsLenOff And vsSum <> vsSumOff, "the line lasts as long and sounds different"
spkFx(SPK_FX_BU) = 0
VS_Render "AA1 D AA1 | B IY1"
vsLenOff = vsLen : vsSumOff = vsSum
spkProto(SPK_PR_VB) = -1
VS_Render "AA1 D AA1 | B IY1"
VS_Assert vsLen = vsLenOff And vsSum = vsSumOff, "without stop bursts the switch changes nothing"
spkFx(SPK_FX_BU) = -1

Print "--- voiced stop tail ---"
spkProto(SPK_PR_VB) = 0 : spkProto(SPK_PR_VST) = 0
VS_Measure "AA1 D", 1
vsEOff = vsRelE
VS_Assert vsTail = 0 And vsRelAt = CLng(vsDur * spkFm(SPK_FM_RELBDG)), "off: a final D releases at release.voiced_stop"
spkProto(SPK_PR_VST) = -1
VS_Measure "AA1 D", 1
VS_Assert vsTail And vsRelAt = CLng(vsDur * SPK_VST_REL), "on: a final D releases at" + Str$(SPK_VST_REL) + " of itself (" + Str$(vsRelAt) + " of" + Str$(vsDur) + ")"
VS_Assert vsRelE < vsEOff / 2, "on: its voicing after the release is quieter (energy" + Str$(vsRelE) + " vs" + Str$(vsEOff) + ")"
VS_Measure "AA1 B Z", 1
VS_Assert vsTail, "on: a B before a consonant has the tail"
VS_Measure "AA1 G AA1", 1
VS_Assert vsTail = 0 And vsRelAt = CLng(vsDur * spkFm(SPK_FM_RELBDG)), "on: a G before a vowel does not"
VS_Render "AA1 D AA1 | B L IY1"
vsLenOff = vsLen : vsSumOff = vsSum
spkProto(SPK_PR_VST) = 0
VS_Render "AA1 D AA1 | B L IY1"
VS_Assert vsLen = vsLenOff And vsSum = vsSumOff, "B D G before a vowel or sonorant are unchanged"
VS_Render "AA1 D | B AA1 G Z"
vsLenOff = vsLen : vsSumOff = vsSum
spkProto(SPK_PR_VST) = -1
VS_Render "AA1 D | B AA1 G Z"
VS_Assert vsLen = vsLenOff And vsSum <> vsSumOff, "on: final B D G sound different, the line lasts as long"

Print "--- other sounds ---"
spkProto(SPK_PR_VB) = 0 : spkProto(SPK_PR_VST) = 0
VS_Render "AA1 T | P IY1 | K AA1 N Z"
vsLenOff = vsLen : vsSumOff = vsSum
spkProto(SPK_PR_VB) = -1 : spkProto(SPK_PR_VST) = -1
VS_Render "AA1 T | P IY1 | K AA1 N Z"
VS_Assert vsLen = vsLenOff And vsSum = vsSumOff, "a line without B D G is unchanged"

Print ""
Print "=== " + LTrim$(Str$(vsPassed + vsFailed)) + " tests: " + LTrim$(Str$(vsPassed)) + " passed, " + LTrim$(Str$(vsFailed)) + " failed ==="
If vsFailed > 0 Then System 1 Else System 0
