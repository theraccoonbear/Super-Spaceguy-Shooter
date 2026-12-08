' spk_vowel_test.bas -- vowel switches (#479): proto_vowel_durations, proto_diphthong_onset
'
' Each switch loads from its proto_* key and is saved back, has its default in SPK_Init and the shipped
' speech.ini. Vowel durations: a stressed vowel lasts its spkVdK factor times the table length (IY longer
' than IH, AE than EH), an unstressed one and every consonant keep theirs. Diphthong onset: AY AW OY get a
' formant knot holding their onset formants at SPK_DIH_HOLD of themselves, and without transitions the
' table glide waits as long; EY and OW, and a line without AY AW OY, are unchanged.
'
' Build: ./tools/buildqb tests/spk_vowel_test.bas
' Run:   ./builds/spk_vowel_test    (exit 0 = pass, exit 1 = any failure)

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

Sub DBG_Print (vwDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'

Dim Shared vwPassed As Integer, vwFailed As Integer

Sub VW_Assert (vwCond As Integer, vwName As String)
    If vwCond Then
        Print "PASS  " + vwName
        vwPassed = vwPassed + 1
    Else
        Print "FAIL  " + vwName
        vwFailed = vwFailed + 1
    End If
End Sub

' Render an ARPAbet line with a fixed seed: its sample count and a checksum.
Dim Shared vwLen As Long, vwSum As Double
Sub VW_Render (vwPh As String)
    SPK_SayPhones vwPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    vwLen = 0 : vwSum = 0
    Do While spkPhoneIdx < spkPhoneCount
        SPK_Advance
        vwLen = vwLen + 1
        vwSum = vwSum + spkSampleOut * (1 + (vwLen Mod 97))
        If vwLen > 5000000 Then Exit Do
    Loop
End Sub

' Play line vwPh up to the first sample of its phoneme number vwAt (0-based); its duration in vwDur.
Dim Shared vwDur As Long
Sub VW_Reach (vwPh As String, vwAt As Integer)
    SPK_SayPhones vwPh
    RNG_Seed 4242
    spkWaveStep = 0 : spkGainB = 0
    Do While spkPhoneIdx < vwAt And spkPhoneIdx < spkPhoneCount
        SPK_Advance
    Loop
    SPK_Advance
    vwDur = SPK_PhoneDur&(spkPhones(vwAt), spkStress(vwAt))
End Sub

' The keyframe at sample vwPos of the phoneme being played, or -1.
Function VW_KeyAt% (vwPos As Long)
    Dim vwK As Integer
    VW_KeyAt% = -1
    For vwK = 0 To spkTrN - 1
        If spkTrPos(vwK) = vwPos Then VW_KeyAt% = vwK
    Next vwK
End Function

' A switch's key, default and load/save round trip.
Sub VW_Switch (vwP As Integer, vwKey As String, vwDef As Integer)
    Dim vwOk As Integer, vwSave As String, vwOther As Integer
    vwOther = SPK_PR_HH
    VW_Assert 0 = 0 And (spkPrDef(vwP) <> 0) = (vwDef <> 0), vwKey + ": default " + Str$(vwDef)
    VW_Assert SPK_PrKey$(vwP) = vwKey, vwKey + ": its speech.ini key"
    vwOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
    VW_Assert vwOk And (spkProto(vwP) <> 0) = (vwDef <> 0), vwKey + ": the shipped speech.ini has its default"
    VW_Assert InStr(_EMBEDDED$("CFGSPEECH"), vwKey + "=" + LTrim$(Str$(Abs(vwDef)))) > 0, vwKey + ": and says so"
    vwOk = SPK_ProsodyLoad%(vwKey + "=" + LTrim$(Str$(1 + vwDef)))
    VW_Assert vwOk And (spkProto(vwP) <> 0) = (vwDef = 0) And spkProto(vwOther) = spkPrDef(vwOther), vwKey + ": the other value switches it, other switches keep their defaults"
    vwSave = SPK_ProsodySave$("")
    VW_Assert InStr(vwSave, vwKey + "=" + LTrim$(Str$(1 + vwDef))) > 0, vwKey + ": saved when not at its default"
    vwOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
    vwSave = SPK_ProsodySave$("")
    VW_Assert InStr(vwSave, vwKey) = 0, vwKey + ": left out of a save while at its default"
    VW_Assert SPK_ProsodyLoad%(vwKey + "=2") = 0, vwKey + ": a value other than 0 or 1 is refused"
    vwOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
End Sub

Print "=== spk_vowel_test ==="
Print ""

SPK_Init
Dim vwOk As Integer, vwLenOff As Long, vwSumOff As Double, vwK As Integer, vwHold As Long, vwFound As Integer
Dim vwIy As Long, vwIh As Long, vwAe As Long, vwEh As Long, vwAh0 As Long, vwT As Long

Print "--- switches ---"
VW_Switch SPK_PR_VD, "proto_vowel_durations", -1
VW_Switch SPK_PR_DIH, "proto_diphthong_onset", -1

Print "--- vowel durations ---"
vwOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
spkProto(SPK_PR_VD) = 0
VW_Assert SPK_PhoneDur&(SPK_IY, 1) = SPK_PhoneDur&(SPK_IH, 1) And SPK_PhoneDur&(SPK_AE, 1) = SPK_PhoneDur&(SPK_EH, 1), "off: every stressed vowel lasts the same"
vwAh0 = SPK_PhoneDur&(SPK_AH, 0) : vwT = SPK_PhoneDur&(SPK_T, 1)
spkProto(SPK_PR_VD) = -1
vwIy = SPK_PhoneDur&(SPK_IY, 1) : vwIh = SPK_PhoneDur&(SPK_IH, 1) : vwAe = SPK_PhoneDur&(SPK_AE, 1) : vwEh = SPK_PhoneDur&(SPK_EH, 1)
VW_Assert vwIy > vwIh And vwAe > vwEh, "on: IY longer than IH (" + LTrim$(Str$(vwIy)) + " vs" + Str$(vwIh) + "), AE than EH (" + LTrim$(Str$(vwAe)) + " vs" + Str$(vwEh) + ")"
VW_Assert vwIy = AUD_N&(Int(spkDur(SPK_IY, 1) * spkVdK(SPK_IY) * spkScaleVow)), "on: IY lasts its factor times the table"
VW_Assert SPK_PhoneDur&(SPK_AH, 0) = vwAh0 And SPK_PhoneDur&(SPK_T, 1) = vwT, "on: unstressed vowels and consonants keep their length"
spkProto(SPK_PR_DIH) = 0
VW_Render "T IY1 | S IH1 T"
vwLenOff = vwLen
spkProto(SPK_PR_VD) = 0
VW_Render "T IY1 | S IH1 T"
VW_Assert vwLenOff <> vwLen, "on: a line with stressed vowels changes length"
VW_Render "AH0 T AH0 | S AH0"
vwLenOff = vwLen : vwSumOff = vwSum
spkProto(SPK_PR_VD) = -1
VW_Render "AH0 T AH0 | S AH0"
VW_Assert vwLen = vwLenOff And vwSum = vwSumOff, "a line with only unstressed vowels is unchanged"

Print "--- diphthong onset ---"
vwOk = SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH"))
spkProto(SPK_PR_DIH) = -1
VW_Reach "T AY1 T", 1
vwHold = CLng(vwDur * SPK_DIH_HOLD)
vwK = VW_KeyAt%(vwHold)
VW_Assert vwK > 0 And spkTrF(vwK, 1) = spkF2(SPK_AY) And spkTrF(vwK, 0) = spkF1(SPK_AY), "on: AY holds its onset formants to" + Str$(vwHold) + " of" + Str$(vwDur)
vwFound = 0
For vwK = 1 To spkTrN - 1
    If spkTrPos(vwK) >= spkGlIn And spkTrPos(vwK) <= vwHold And spkTrF(vwK, 1) <> spkF2(SPK_AY) Then vwFound = -1
Next vwK
VW_Assert vwFound = 0 And spkGlIn < vwHold, "on: its F2 does not move from the end of its glide in to there"
spkProto(SPK_PR_DIH) = 0
VW_Reach "T AY1 T", 1
VW_Assert VW_KeyAt%(vwHold) < 0, "off: no knot there"
VW_Render "T AY1 T | AW1 T | OY1 L"
vwLenOff = vwLen : vwSumOff = vwSum
spkProto(SPK_PR_DIH) = -1
VW_Render "T AY1 T | AW1 T | OY1 L"
VW_Assert vwLen = vwLenOff And vwSum <> vwSumOff, "on: AY AW OY sound different, the line lasts as long"
spkProto(SPK_PR_TR) = 0
VW_Render "T AY1 T"
vwLenOff = vwLen : vwSumOff = vwSum
spkProto(SPK_PR_DIH) = 0
VW_Render "T AY1 T"
VW_Assert vwLen = vwLenOff And vwSum <> vwSumOff, "without transitions the table glide is held too"
spkProto(SPK_PR_TR) = -1
VW_Render "T EY1 T | OW1 L | S IY1"
vwLenOff = vwLen : vwSumOff = vwSum
spkProto(SPK_PR_DIH) = -1
VW_Render "T EY1 T | OW1 L | S IY1"
VW_Assert vwLen = vwLenOff And vwSum = vwSumOff, "EY, OW and a line without AY AW OY are unchanged"

Print ""
Print "=== " + LTrim$(Str$(vwPassed + vwFailed)) + " tests: " + LTrim$(Str$(vwPassed)) + " passed, " + LTrim$(Str$(vwFailed)) + " failed ==="
If vwFailed > 0 Then System 1 Else System 0
