' spk_fricatives_test.bas -- voiced fricative and affricate sources (#455, proto_voiced_fricatives,
' proto_affricates)
'
' Voiced fricatives (#465) and affricates (#469) are on by default and in the shipped speech.ini; both load from their proto_* keys and are
' saved back (a default is left out of a save, a non-default is written). Voiced fricatives on: a line with Z sounds different but lasts as long, Z has more of its
' energy below about 500 Hz, and a line without DH V Z ZH is unchanged. Affricates on: CH releases
' earlier, JH is voiced through its closure, a line without CH JH is unchanged, and with fricatives off
' the switch changes nothing.
'
' Build: ./tools/buildqb tests/spk_fricatives_test.bas
' Run:   ./builds/spk_fricatives_test    (exit 0 = pass, exit 1 = any failure)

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

Sub DBG_Print (sfDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'

Dim Shared sfPassed As Integer, sfFailed As Integer

Sub SF_Assert (sfCond As Integer, sfName As String)
    If sfCond Then
        Print "PASS  " + sfName
        sfPassed = sfPassed + 1
    Else
        Print "FAIL  " + sfName
        sfFailed = sfFailed + 1
    End If
End Sub

' Render an ARPAbet line with a fixed seed: sample count, a checksum, and over the samples of phoneme
' sfSeg: the energy, the energy of a one-pole low-pass at about 500 Hz, and where its first sample
' louder than 0.001 is (from the phoneme's start; -1 if none).
Dim Shared sfLen As Long, sfSum As Double, sfSegE As Double, sfSegLo As Double, sfFirst As Long
Sub SF_Render (sfPh As String, sfSeg As Integer)
    Dim sfLp As Single, sfAt As Long
    SPK_SayPhones sfPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    sfLen = 0 : sfSum = 0 : sfSegE = 0 : sfSegLo = 0 : sfFirst = -1 : sfLp = 0
    Do While spkPhoneIdx < spkPhoneCount
        sfAt = spkSamplePos
        If spkPhones(spkPhoneIdx) = sfSeg Then
            SPK_Advance
            sfLp = sfLp + AUD_Smooth!(0.06) * (spkSampleOut - sfLp)
            sfSegE = sfSegE + spkSampleOut * spkSampleOut
            sfSegLo = sfSegLo + sfLp * sfLp
            If sfFirst < 0 And Abs(spkSampleOut) > 0.001 Then sfFirst = sfAt
        Else
            SPK_Advance
        End If
        sfLen = sfLen + 1
        sfSum = sfSum + spkSampleOut * (1 + (sfLen Mod 97))
        If sfLen > 5000000 Then Exit Do
    Loop
End Sub

Print "=== spk_fricatives_test ==="
Print ""

SPK_Init
Dim sfOk As Integer, sfSave As String, sfLenOff As Long, sfSumOff As Double, sfShare As Double, sfFirstOff As Long

Print "--- switches ---"
SF_Assert spkPrDef(SPK_PR_VF) <> 0 And spkProto(SPK_PR_VF) <> 0 And spkPrDef(SPK_PR_AF) <> 0 And spkProto(SPK_PR_AF) <> 0, "voiced fricatives (#465) and affricates (#469) on by default"
SF_Assert SPK_PrKey$(SPK_PR_VF) = "proto_voiced_fricatives" And SPK_PrKey$(SPK_PR_AF) = "proto_affricates", "their speech.ini keys"
sfOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
SF_Assert sfOk And spkProto(SPK_PR_VF) <> 0 And spkProto(SPK_PR_AF) <> 0, "the shipped speech.ini has voiced fricatives and affricates on"
SF_Assert InStr(_EMBEDDED$("CFGSPEECH"), "proto_voiced_fricatives=1") > 0 And InStr(_EMBEDDED$("CFGSPEECH"), "proto_affricates=1") > 0, "and says so"
sfOk = SPK_ProsodyLoad%("proto_voiced_fricatives=0")
SF_Assert sfOk And spkProto(SPK_PR_VF) = 0 And spkProto(SPK_PR_AF) <> 0 And spkProto(SPK_PR_HH) = spkPrDef(SPK_PR_HH), "proto_voiced_fricatives=0 turns it off, other switches keep their defaults"
sfOk = SPK_ProsodyLoad%("proto_affricates=0")
SF_Assert sfOk And spkProto(SPK_PR_AF) = 0 And spkProto(SPK_PR_VF) <> 0, "proto_affricates=0 turns it off"
sfOk = SPK_ProsodyLoad%("proto_voiced_fricatives=1" + Chr$(10) + "proto_affricates=1")
SF_Assert sfOk And spkProto(SPK_PR_VF) <> 0 And spkProto(SPK_PR_AF) <> 0 And spkProto(SPK_PR_HH) = spkPrDef(SPK_PR_HH), "=1 turns them on, other switches keep their defaults"
sfSave = SPK_ProsodySave$("")
SF_Assert InStr(sfSave, "proto_voiced_fricatives") = 0 And InStr(sfSave, "proto_affricates") = 0, "both are left out of a save while at their default"
sfOk = SPK_ProsodyLoad%("proto_voiced_fricatives=0")
sfSave = SPK_ProsodySave$("")
SF_Assert InStr(sfSave, "proto_voiced_fricatives=0") > 0 And InStr(sfSave, "proto_affricates") = 0, "saved as proto_voiced_fricatives=0 when off"
sfOk = SPK_ProsodyLoad%("proto_affricates=0")
sfSave = SPK_ProsodySave$("")
SF_Assert InStr(sfSave, "proto_affricates=0") > 0, "saved as proto_affricates=0 when off"
SF_Assert SPK_ProsodyLoad%("proto_affricates=2") = 0, "a value other than 0 or 1 is refused"

Print "--- voiced fricatives ---"
sfOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
spkProto(SPK_PR_VF) = 0
spkProto(SPK_PR_AF) = 0 : spkProto(SPK_PR_SB) = 0
SF_Render "AA1 Z AA1 | IY1 V IY1 | AH0 DH AH1 | AY1 ZH AH0", SPK_Z
sfLenOff = sfLen : sfSumOff = sfSum : sfShare = sfSegLo / sfSegE
spkProto(SPK_PR_VF) = -1
SF_Render "AA1 Z AA1 | IY1 V IY1 | AH0 DH AH1 | AY1 ZH AH0", SPK_Z
SF_Assert sfLen = sfLenOff, "on: the line lasts as long (" + Str$(sfLen) + " vs" + Str$(sfLenOff) + ")"
SF_Assert sfSum <> sfSumOff, "on: it sounds different"
SF_Assert sfSegLo / sfSegE > sfShare, "on: Z has more of its energy below about 500 Hz (" + Str$(sfSegLo / sfSegE) + " vs" + Str$(sfShare) + ")"
SF_Render "S IY1 | F AY1 V | TH IH1 NG | SH UW1", SPK_S
sfLenOff = sfLen : sfSumOff = sfSum
spkProto(SPK_PR_VF) = 0
SF_Render "S IY1 | F AY1 V | TH IH1 NG | SH UW1", SPK_S
SF_Assert sfLen = sfLenOff And sfSum <> sfSumOff, "a line with V changes"
SF_Render "S IY1 | F AY1 T | TH IH1 NG | SH UW1", SPK_S
sfLenOff = sfLen : sfSumOff = sfSum
spkProto(SPK_PR_VF) = -1
SF_Render "S IY1 | F AY1 T | TH IH1 NG | SH UW1", SPK_S
SF_Assert sfLen = sfLenOff And sfSum = sfSumOff, "a line without DH V Z ZH is unchanged"
spkProto(SPK_PR_VF) = 0

Print "--- affricates ---"
spkProto(SPK_PR_AF) = 0 : spkProto(SPK_PR_SB) = 0
SF_Render "CH AA1 | AA1 CH AA1", SPK_CH
sfLenOff = sfLen : sfSumOff = sfSum : sfFirstOff = sfFirst
spkProto(SPK_PR_AF) = -1
SF_Render "CH AA1 | AA1 CH AA1", SPK_CH
SF_Assert sfLen = sfLenOff And sfSum <> sfSumOff, "on: CH sounds different, the line lasts as long"
SF_Assert sfFirst > 0 And sfFirst < sfFirstOff, "on: CH releases earlier (sample" + Str$(sfFirst) + " vs" + Str$(sfFirstOff) + ")"
SF_Render "JH AA1", SPK_JH
SF_Assert sfFirst >= 0 And sfFirst < SPK_PhoneDur&(SPK_JH, 0) * SPK_AF_REL, "on: JH is voiced in its closure (first sound at" + Str$(sfFirst) + ")"
spkProto(SPK_PR_AF) = 0
SF_Render "JH AA1", SPK_JH
SF_Assert sfFirst >= SPK_PhoneDur&(SPK_JH, 0) * spkFm(SPK_FM_RELAFF) - 1, "off: JH's closure is silent (first sound at" + Str$(sfFirst) + ")"
spkProto(SPK_PR_AF) = -1
SF_Render "S IY1 | Z UW1 | SH AA1 P", SPK_S
sfLenOff = sfLen : sfSumOff = sfSum
spkProto(SPK_PR_AF) = 0
SF_Render "S IY1 | Z UW1 | SH AA1 P", SPK_S
SF_Assert sfLen = sfLenOff And sfSum = sfSumOff, "a line without CH JH is unchanged"
spkFx(SPK_FX_FR) = 0
SF_Render "CH AA1 | JH AA1", SPK_CH
sfLenOff = sfLen : sfSumOff = sfSum
spkProto(SPK_PR_AF) = -1
SF_Render "CH AA1 | JH AA1", SPK_CH
SF_Assert sfLen = sfLenOff And sfSum = sfSumOff, "with fricatives off the switch changes nothing"
spkProto(SPK_PR_AF) = 0
spkFx(SPK_FX_FR) = -1

Print ""
Print "=== " + LTrim$(Str$(sfPassed + sfFailed)) + " tests: " + LTrim$(Str$(sfPassed)) + " passed, " + LTrim$(Str$(sfFailed)) + " failed ==="
If sfFailed > 0 Then System 1 Else System 0
