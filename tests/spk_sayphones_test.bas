' spk_sayphones_test.bas -- SPK_SayPhones, a raw ARPAbet sequence spoken without the dictionary (#440)
'
' "B IH1 T" queues those phonemes and one word. A sentence written out as the phonemes SPK_Say
' queued for it, with | between words and its punctuation, queues the same phonemes, stresses,
' clause breaks and planned pitches as SPK_Say, so it lasts as long. A token that is not a phoneme
' (or a stress digit on a consonant) is left out and named in spkPhErr.
'
' Build: ./tools/buildqb tests/spk_sayphones_test.bas
' Run:   ./builds/spk_sayphones_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

$EMBED:'assets/speech_dict.txt':'SPEECHDICT'
$EMBED:'assets/config/speech_formants.ini':'SPKFORMANTS'

Sub DBG_Print (shDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'

Dim Shared shPassed As Integer, shFailed As Integer

Sub SH_Assert (shCond As Integer, shName As String)
    If shCond Then
        Print "PASS  " + shName
        shPassed = shPassed + 1
    Else
        Print "FAIL  " + shName
        shFailed = shFailed + 1
    End If
End Sub

' The queue as tokens, silences left out, vowels with their stress digit.
Function SH_Queue$ ()
    Dim shI As Integer, shOut As String
    For shI = 0 To spkPhoneCount - 1
        If spkPhones(shI) <> SPK_SIL Then
            If Len(shOut) > 0 Then shOut = shOut + " "
            shOut = shOut + SPK_PhName$(spkPhones(shI))
            If spkPhones(shI) <= SPK_UW Then shOut = shOut + LTrim$(Str$(spkStress(shI)))
        End If
    Next shI
    SH_Queue$ = shOut
End Function

' The queued utterance written for SPK_SayPhones: each word's phonemes, | between words, and the
' punctuation of each clause break.
Function SH_AsPhones$ ()
    Dim shW As Integer, shI As Integer, shOut As String, shB As Integer
    For shW = 0 To spkWordCount - 1
        If shW > 0 Then shOut = shOut + " | "
        For shI = spkWordStart(shW) To spkWordEnd(shW) - 1
            shOut = shOut + SPK_PhName$(spkPhones(shI))
            If spkPhones(shI) <= SPK_UW Then shOut = shOut + LTrim$(Str$(spkStress(shI)))
            shOut = shOut + " "
        Next shI
        shB = 0
        If spkWordEnd(shW) + 1 < spkPhoneCount Then shB = spkBrk(spkWordEnd(shW) + 1)
        Select Case shB
            Case 1: shOut = shOut + ","
            Case 2: shOut = shOut + "."
            Case 3: shOut = shOut + "?"
        End Select
    Next shW
    SH_AsPhones$ = shOut
End Function

Print "=== spk_sayphones_test ==="
Print ""

SPK_Init

Print "--- one word ---"
SPK_SayPhones "B IH1 T"
SH_Assert SH_Queue$ = "B IH1 T", "B IH1 T queues B IH1 T (" + SH_Queue$ + ")"
SH_Assert spkPhoneCount = 4 And spkPhones(3) = SPK_SIL, "followed by the word's pause"
SH_Assert spkWordCount = 1 And spkWordStart(0) = 0 And spkWordEnd(0) = 3 And spkPhErr = "", "one word record, no error"
SPK_SayPhones "s iy1"
SH_Assert SH_Queue$ = "S IY1", "lower case is read too"

Print "--- the same pitch planning as SPK_Say ---"
Dim shTxt As String, shPh As String, shN As Integer, shI As Integer, shOk As Integer, shQ As Long
Dim shP(0 To SPK_PHONE_MAX - 1) As Integer, shS(0 To SPK_PHONE_MAX - 1) As Integer
Dim shF(0 To SPK_PHONE_MAX - 1) As Single, shK(0 To SPK_PHONE_MAX - 1) As Integer
shTxt = "Shields are holding, but the cruiser is closing. Where are all you pilots?"   ' every word in the dictionary
SPK_Say shTxt
shPh = SH_AsPhones$
shN = spkPhoneCount : shQ = SPK_QueueSamples&
For shI = 0 To shN - 1 : shP(shI) = spkPhones(shI) : shS(shI) = spkStress(shI) : shF(shI) = spkPF0(shI) : shK(shI) = spkBrk(shI) : Next shI
Print "  " + shPh
SPK_SayPhones shPh
SH_Assert spkPhErr = "" And spkPhoneCount = shN, "as many phonemes as SPK_Say queued (" + LTrim$(Str$(spkPhoneCount)) + " vs" + Str$(shN) + ")"
shOk = -1
For shI = 0 To shN - 1
    If spkPhones(shI) <> shP(shI) Or spkStress(shI) <> shS(shI) Or spkBrk(shI) <> shK(shI) Then shOk = 0
Next shI
SH_Assert shOk, "the same phonemes, stresses and clause breaks"
shOk = -1
For shI = 0 To shN - 1
    If spkPF0(shI) <> shF(shI) Then shOk = 0
Next shI
SH_Assert shOk, "the same planned pitch on every phoneme"
SH_Assert SPK_QueueSamples& = shQ And spkWordCount = 13, "the same length, thirteen words"

Print "--- tokens that are not phonemes ---"
SPK_SayPhones "B XX1 T"
SH_Assert spkPhErr = "XX1" And SH_Queue$ = "B T", "XX1 is left out and named (" + spkPhErr + ")"
SPK_SayPhones "B1 IY1"
SH_Assert spkPhErr = "B1" And SH_Queue$ = "IY1", "a stress digit on a consonant is refused"

Print ""
Print "=== " + LTrim$(Str$(shPassed + shFailed)) + " tests: " + LTrim$(Str$(shPassed)) + " passed, " + LTrim$(Str$(shFailed)) + " failed ==="
If shFailed > 0 Then System 1 Else System 0
