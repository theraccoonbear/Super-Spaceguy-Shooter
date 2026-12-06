' spk_formants_test.bas -- the voice's synthesis tables as data (assets/config/speech_formants.ini, #440)
'
' The shipped file holds every key SPK_Init needs. An override loaded at run time changes only the
' keys it holds, rebuilds the wavetables of just the phonemes whose formants changed (the same
' tables a full SPK_BuildAllWaves gives), rebuilds them all when a table.* value changes, and an
' empty override puts the shipped voice back exactly. An unknown key, a value that is not a number
' and an out-of-range value are refused and change nothing. (That the shipped values reproduce the
' voice from before is tests/audio_rate_test.bas's golden hashes.)
'
' Build: ./tools/buildqb tests/spk_formants_test.bas
' Run:   ./builds/spk_formants_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

$EMBED:'assets/speech_dict.txt':'SPEECHDICT'
$EMBED:'assets/config/speech_formants.ini':'SPKFORMANTS'

Sub DBG_Print (sfDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'

Dim Shared sfPassed As Integer, sfFailed As Integer
Dim Shared sfShip(0 To 39) As _Integer64   ' per-phoneme table hash of the shipped voice
Dim Shared sfNow(0 To 39) As _Integer64

Sub SF_Assert (sfCond As Integer, sfName As String)
    If sfCond Then
        Print "PASS  " + sfName
        sfPassed = sfPassed + 1
    Else
        Print "FAIL  " + sfName
        sfFailed = sfFailed + 1
    End If
End Sub

' FNV-1a of the raw Single bits of every wavetable of a phoneme (both variants, every pitch step).
Function SF_Hash&& (sfPh As Integer)
    Dim sfH As _Integer64, sfV As Integer, sfL As Integer, sfI As Integer, sfB As String, sfK As Integer
    sfH = 2166136261
    For sfV = 0 To 1
        For sfL = 0 To SPK_NLV - 1
            For sfI = 0 To SPK_WAVE_LEN - 1
                sfB = MKS$(spkWaveLib(sfV, sfPh, sfL, sfI))
                For sfK = 1 To 4 : sfH = ((sfH Xor Asc(Mid$(sfB, sfK, 1))) * 16777619) And 4294967295 : Next sfK
            Next sfI
        Next sfL
    Next sfV
    SF_Hash&& = sfH
End Function

Sub SF_Snap
    Dim sfP As Integer
    For sfP = 0 To 39 : sfNow(sfP) = SF_Hash&&(sfP) : Next sfP
End Sub

' How many phonemes' tables differ from the shipped ones.
Function SF_Changed%
    Dim sfP As Integer, sfN As Integer
    SF_Snap
    For sfP = 0 To 39
        If sfNow(sfP) <> sfShip(sfP) Then sfN = sfN + 1
    Next sfP
    SF_Changed% = sfN
End Function

' The tables as they are now equal a full rebuild from the current values.
Function SF_SameAsFull%
    Dim sfP As Integer, sfOk As Integer, sfWas(0 To 39) As _Integer64
    SF_Snap
    For sfP = 0 To 39 : sfWas(sfP) = sfNow(sfP) : Next sfP
    SPK_BuildAllWaves
    SF_Snap
    sfOk = -1
    For sfP = 0 To 39
        If sfWas(sfP) <> sfNow(sfP) Then sfOk = 0
    Next sfP
    SF_SameAsFull% = sfOk
End Function

Print "=== spk_formants_test ==="
Print ""

Dim sfP As Integer, sfOk As Integer, sfI As Integer, sfF1 As Single, sfOut As Double

SPK_Init
Print "--- the shipped file ---"
SF_Assert spkFmErr = "", "speech_formants.ini has every key and loads (" + spkFmErr + ")"
sfOk = -1
For sfI = 0 To SPK_FM_N - 1
    If spkFmKey(sfI) = "" Or spkFm(sfI) <> spkFmDef(sfI) Then sfOk = 0
Next sfI
SF_Assert sfOk, "every value has a key, and the current values are the shipped ones"
SF_Assert spkF1(SPK_AA) = 730 And spkF3(SPK_R) = 1830 And spkDur(SPK_AA, 1) = 8820 And spkDur(SPK_SIL, 0) = 5733, "formant and duration tables are filled from it"
SF_Assert spkFmKey(SPK_FM_F1 + SPK_YW) = "Y.f1" And spkFmKey(SPK_FM_NFC + 4) = "K.noise_fc" And spkFmKey(SPK_FM_HP) = "DH.hp", "keys are named by phoneme"
For sfP = 0 To 39 : sfShip(sfP) = SF_Hash&&(sfP) : Next sfP

Print "--- an override changes only what it holds ---"
sfF1 = spkF1(SPK_EH)
SF_Assert SPK_FormantsLoad%("AA.f1=800" + Chr$(10) + "level.output=0.5" + Chr$(10) + "dur.voiced_stop=4000"), "an override loads (" + spkFmErr + ")"
SF_Assert spkF1(SPK_AA) = 800 And spkF1(SPK_EH) = sfF1, "AA.f1 changes, EH.f1 does not"
SF_Assert spkFm(SPK_FM_LOUT) = 0.5 And spkDur(SPK_B, 0) = 4000 And spkDur(SPK_D, 2) = 4000 And spkDur(SPK_P, 0) = spkFmDef(SPK_FM_DUR + 7), "a level and a class duration change; the other classes keep theirs"
sfI = SF_Changed%
SF_Assert sfI = 1 And sfNow(SPK_AA) <> sfShip(SPK_AA), "only AA's wavetables were rebuilt"
SF_Assert SF_SameAsFull%, "and they are what a full rebuild gives"

Print "--- a later override starts from the shipped values ---"
SF_Assert SPK_FormantsLoad%("IY.f2=2400"), "a second override loads"
SF_Assert spkF1(SPK_AA) = 730 And spkF2(SPK_IY) = 2400 And spkFm(SPK_FM_LOUT) = spkFmDef(SPK_FM_LOUT), "AA.f1 and level.output are back to shipped, IY.f2 is set"
sfI = SF_Changed%
SF_Assert sfI = 1 And sfNow(SPK_AA) = sfShip(SPK_AA) And sfNow(SPK_IY) <> sfShip(SPK_IY), "AA's tables are the shipped ones again; IY's changed"
SF_Assert SPK_FormantsLoad%(""), "an empty override loads"
SF_Assert SF_Changed% = 0 And spkDur(SPK_B, 0) = spkFmDef(SPK_FM_DUR + 5), "and puts the shipped voice back, bit for bit"

Print "--- a table value rebuilds every phoneme ---"
SF_Assert SPK_FormantsLoad%("table.q2=14"), "table.q2 loads"
sfI = SF_Changed%
SF_Assert sfI >= 29, "the tables of every voiced phoneme changed (" + LTrim$(Str$(sfI)) + ")"
SF_Assert SF_SameAsFull%, "and they are what a full rebuild gives"
sfOk = SPK_FormantsLoad%("")
SF_Assert sfOk And SF_Changed% = 0, "an empty override restores them"

Print "--- refused ---"
sfOut = spkFm(SPK_FM_LOUT)
sfOk = SPK_FormantsLoad%("level.output=0.3" + Chr$(10) + "XX.f1=500")
SF_Assert sfOk = 0 And Left$(spkFmErr, 11) = "unknown key", "an unknown key is refused (" + spkFmErr + ")"
SF_Assert SPK_FormantsLoad%("AA.f1=10") = 0, "an out-of-range value is refused (" + spkFmErr + ")"
SF_Assert SPK_FormantsLoad%("AA.f1=7a0") = 0, "a value that is not a number is refused (" + spkFmErr + ")"
SF_Assert spkFm(SPK_FM_LOUT) = sfOut And spkF1(SPK_AA) = 730 And SF_Changed% = 0, "and nothing changed"
sfOk = SPK_FormantsLoadFile%("no/such/formants.ini")
SF_Assert sfOk = 0 And Left$(spkFmErr, 7) = "no file", "a missing override file is refused (" + spkFmErr + ")"

Print ""
Print "=== " + LTrim$(Str$(sfPassed + sfFailed)) + " tests: " + LTrim$(Str$(sfPassed)) + " passed, " + LTrim$(Str$(sfFailed)) + " failed ==="
If sfFailed > 0 Then System 1 Else System 0
