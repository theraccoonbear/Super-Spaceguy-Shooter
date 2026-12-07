' spk_sibilants_test.bas -- the sibilant source prototype (#466, proto_sibilants)
'
' The switch is off by default and in the shipped speech.ini, loads from its proto_* key and is saved
' back. On: a line with SH lasts as long but sounds different, SH is louder and has less of its energy
' below about 500 Hz, S stays higher-pitched than SH, SH's peak follows the next vowel's F3 (lower
' before UW than before IY; the previous vowel's when no vowel follows), a line without S Z SH ZH CH JH is unchanged, and with fricatives off the
' switch changes nothing.
'
' Build: ./tools/buildqb tests/spk_sibilants_test.bas
' Run:   ./builds/spk_sibilants_test    (exit 0 = pass, exit 1 = any failure)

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

Sub DBG_Print (sbDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'

Dim Shared sbPassed As Integer, sbFailed As Integer

Sub SB_Assert (sbCond As Integer, sbName As String)
    If sbCond Then
        Print "PASS  " + sbName
        sbPassed = sbPassed + 1
    Else
        Print "FAIL  " + sbName
        sbFailed = sbFailed + 1
    End If
End Sub

' Render an ARPAbet line with a fixed seed: sample count, a checksum, and over the samples of phoneme
' sbSeg: the energy, the energy of a one-pole low-pass at about 500 Hz, and the energy of the first
' difference (more of it means a higher spectrum).
Dim Shared sbLen As Long, sbSum As Double, sbSegE As Double, sbSegLo As Double, sbSegD As Double
Sub SB_Render (sbPh As String, sbSeg As Integer)
    Dim sbLp As Single, sbPrev As Single
    SPK_SayPhones sbPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    sbLen = 0 : sbSum = 0 : sbSegE = 0 : sbSegLo = 0 : sbSegD = 0 : sbLp = 0 : sbPrev = 0
    Do While spkPhoneIdx < spkPhoneCount
        If spkPhones(spkPhoneIdx) = sbSeg Then
            SPK_Advance
            sbLp = sbLp + AUD_Smooth!(0.06) * (spkSampleOut - sbLp)
            sbSegE = sbSegE + spkSampleOut * spkSampleOut
            sbSegLo = sbSegLo + sbLp * sbLp
            sbSegD = sbSegD + (spkSampleOut - sbPrev) * (spkSampleOut - sbPrev)
        Else
            SPK_Advance
        End If
        sbPrev = spkSampleOut
        sbLen = sbLen + 1
        sbSum = sbSum + spkSampleOut * (1 + (sbLen Mod 97))
        If sbLen > 5000000 Then Exit Do
    Loop
End Sub

Print "=== spk_sibilants_test ==="
Print ""

SPK_Init
Dim sbOk As Integer, sbSave As String, sbLenOff As Long, sbSumOff As Double, sbEOff As Double, sbShare As Double
Dim sbHiS As Double, sbHiSH As Double, sbHiUW As Double, sbHiIY As Double

Print "--- switch ---"
SB_Assert spkPrDef(SPK_PR_SB) <> 0 And spkProto(SPK_PR_SB) <> 0, "on by default (#469)"
SB_Assert SPK_PrKey$(SPK_PR_SB) = "proto_sibilants", "its speech.ini key"
sbOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
SB_Assert sbOk And spkProto(SPK_PR_SB) <> 0, "the shipped speech.ini has it on"
SB_Assert InStr(_EMBEDDED$("CFGSPEECH"), "proto_sibilants=1") > 0, "and says so"
sbOk = SPK_ProsodyLoad%("proto_sibilants=0")
SB_Assert sbOk And spkProto(SPK_PR_SB) = 0 And spkProto(SPK_PR_HH) = spkPrDef(SPK_PR_HH), "=0 turns it off, other switches keep their defaults"
sbSave = SPK_ProsodySave$("")
SB_Assert InStr(sbSave, "proto_sibilants=0") > 0, "saved as =0 when off"
sbOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
sbSave = SPK_ProsodySave$("")
SB_Assert InStr(sbSave, "proto_sibilants") = 0, "left out of a save while at its default"
SB_Assert SPK_ProsodyLoad%("proto_sibilants=2") = 0, "a value other than 0 or 1 is refused"

Print "--- SH ---"
sbOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
spkProto(SPK_PR_SB) = 0
SB_Render "AA1 SH AA1 | SH IY1 P", SPK_SH
sbLenOff = sbLen : sbSumOff = sbSum : sbEOff = sbSegE : sbShare = sbSegLo / sbSegE
spkProto(SPK_PR_SB) = -1
SB_Render "AA1 SH AA1 | SH IY1 P", SPK_SH
SB_Assert sbLen = sbLenOff, "on: the line lasts as long (" + Str$(sbLen) + " vs" + Str$(sbLenOff) + ")"
SB_Assert sbSum <> sbSumOff, "on: it sounds different"
SB_Assert sbSegE > sbEOff, "on: SH is louder (" + Str$(sbSegE) + " vs" + Str$(sbEOff) + ")"
SB_Assert sbSegLo / sbSegE < sbShare, "on: SH has less of its energy below about 500 Hz (" + Str$(sbSegLo / sbSegE) + " vs" + Str$(sbShare) + ")"

Print "--- S and SH stay apart ---"
SB_Render "AA1 S AA1", SPK_S
sbHiS = sbSegD / sbSegE
SB_Render "AA1 SH AA1", SPK_SH
sbHiSH = sbSegD / sbSegE
SB_Assert sbHiS > sbHiSH, "on: S's spectrum is higher than SH's (" + Str$(sbHiS) + " vs" + Str$(sbHiSH) + ")"
SPK_SbSetup SPK_SH, SPK_UW, SPK_SIL
sbHiUW = spkRA1
SPK_SbSetup SPK_SH, SPK_IY, SPK_SIL
sbHiIY = spkRA1
SB_Assert sbHiUW > sbHiIY, "on: SH's peak is lower before UW than before IY (resonator a1" + Str$(sbHiUW) + " vs" + Str$(sbHiIY) + ")"
SPK_SbSetup SPK_SH, SPK_SIL, SPK_UW
sbHiSH = spkRA1
SB_Assert sbHiSH = sbHiUW, "on: after a vowel, with none next, it follows that vowel"

Print "--- other sounds ---"
SB_Render "F AY1 T | TH IH1 NG | K AA1 P", SPK_F
sbLenOff = sbLen : sbSumOff = sbSum
spkProto(SPK_PR_SB) = 0
SB_Render "F AY1 T | TH IH1 NG | K AA1 P", SPK_F
SB_Assert sbLen = sbLenOff And sbSum = sbSumOff, "a line without S Z SH ZH CH JH is unchanged"
SB_Render "S IY1 | Z UW1 | CH AA1 | JH AA1", SPK_S
sbLenOff = sbLen : sbSumOff = sbSum
spkProto(SPK_PR_SB) = -1
SB_Render "S IY1 | Z UW1 | CH AA1 | JH AA1", SPK_S
SB_Assert sbLen = sbLenOff And sbSum <> sbSumOff, "S Z CH JH change too, the line lasts as long"
spkFx(SPK_FX_FR) = 0
SB_Render "S IY1 | SH UW1 | CH AA1", SPK_S
sbLenOff = sbLen : sbSumOff = sbSum
spkProto(SPK_PR_SB) = 0
SB_Render "S IY1 | SH UW1 | CH AA1", SPK_S
SB_Assert sbLen = sbLenOff And sbSum = sbSumOff, "with fricatives off the switch changes nothing"
spkFx(SPK_FX_FR) = -1

Print ""
Print "=== " + LTrim$(Str$(sbPassed + sbFailed)) + " tests: " + LTrim$(Str$(sbPassed)) + " passed, " + LTrim$(Str$(sbFailed)) + " failed ==="
If sbFailed > 0 Then System 1 Else System 0
