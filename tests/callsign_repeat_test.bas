' callsign_repeat_test.bas -- the callsign spinner's up / down repeat on its own
' (UN_RepStep%, UN_RepReset, UN_RepCancel in src/state/usernamelogic.bas), fed synthetic
' per-frame held levels: one press steps once, a hold repeats after UN_REP_DELAY frames and
' then every UN_REP_EVERY, a release stops it, a level already down at reset never repeats,
' and a hold past UN_REP_MAX (3 s) stops until a release (#557).
'
' Build: ./tools/buildqb tests/callsign_repeat_test.bas
' Run:   builds/callsign_repeat_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'

Sub DBG_Print (crDbg As String) : End Sub

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/inputscript.bas'
'$INCLUDE:'../src/2d/textedit.bas'
'$INCLUDE:'../src/state/usernamelogic.bas'

Dim Shared crPassed As Integer, crFailed As Integer
Dim Shared crSteps As Integer, crFirst As Long, crLast As Long, crSum As Integer

Sub CR_Assert (craCond As Integer, craName As String)
    If craCond Then
        Print "PASS  " + craName
        crPassed = crPassed + 1
    Else
        Print "FAIL  " + craName + "   (steps=" + LTrim$(Str$(crSteps)) + " first=" + LTrim$(Str$(crFirst)) + " last=" + LTrim$(Str$(crLast)) + " sum=" + LTrim$(Str$(crSum)) + ")"
        crFailed = crFailed + 1
    End If
End Sub

' Frames crfFrom..crfTo with up / down at these levels; counts steps (crSteps), the frame of
' the first and last (-1 = none) and the sum of directions (crSum).
Sub CR_Feed (crfFrom As Long, crfTo As Long, crfUp As Integer, crfDn As Integer)
    Dim crfF As Long, crfR As Integer
    For crfF = crfFrom To crfTo
        crfR = UN_RepStep%(crfUp, crfDn)
        If crfR <> 0 Then
            crSteps = crSteps + 1 : crSum = crSum + crfR
            If crFirst < 0 Then crFirst = crfF
            crLast = crfF
        End If
    Next crfF
End Sub

' A fresh screen (nothing held at entry unless given) and zeroed counts.
Sub CR_Start (crsUp As Integer, crsDn As Integer)
    UN_RepReset crsUp, crsDn
    crSteps = 0 : crFirst = -1 : crLast = -1 : crSum = 0
End Sub

Print "=== callsign_repeat_test ==="
Print ""

CR_Assert UN_REP_MAX = 180, "repeat cap is 3 s at 60 fps"

CR_Start 0, 0
CR_Feed 0, 9, 0, 0
CR_Feed 10, 10, 1, 0
CR_Feed 11, 400, 0, 0
CR_Assert crSteps = 1 And crFirst = 10 And crSum = 1, "a single press steps once"

CR_Start 0, 0
CR_Feed 0, 0, 0, 1
CR_Feed 1, 300, 0, 0
CR_Assert crSteps = 1 And crSum = -1, "a single press down steps once, down"

CR_Start 0, 0
CR_Feed 0, 59, 1, 0
CR_Assert crSteps = 10 And crFirst = 0 And crLast = 58 And crSum = 10, "held 60 frames: step, then at 18 and every 5 (18 23 .. 58)"

CR_Start 0, 0
CR_Feed 0, 17, 1, 0
CR_Assert crSteps = 1, "held under the delay: one step"
CR_Feed 18, 18, 1, 0
CR_Assert crSteps = 2 And crLast = 18, "the first repeat comes UN_REP_DELAY frames after the press"
CR_Feed 19, 22, 1, 0
CR_Assert crSteps = 2, "no repeat between"
CR_Feed 23, 23, 1, 0
CR_Assert crSteps = 3 And crLast = 23, "then one every UN_REP_EVERY"

CR_Start 0, 0
CR_Feed 0, 30, 1, 0
CR_Feed 31, 400, 0, 0
CR_Assert crLast <= 30 And crSteps = 4, "a release stops the repeat at once"

CR_Start 0, 1
CR_Feed 0, 1000, 0, 1
CR_Assert crSteps = 0, "down already held at entry (a non-zero rest): never steps or repeats"
CR_Feed 1001, 1001, 0, 0
CR_Feed 1002, 1002, 0, 1
CR_Assert crSteps = 1 And crFirst = 1002, "once released, a fresh press steps"

CR_Start 1, 0
CR_Feed 0, 1000, 1, 0
CR_Assert crSteps = 0, "up already held at entry: never steps or repeats"

CR_Start 0, 0
CR_Feed 0, 0, 0, 0
CR_Feed 1, 600, 0, 1
CR_Assert crSteps = 34 And crLast < 1 + UN_REP_MAX, "a hold stuck for 10 s stops repeating after 3 s (34 steps, none after)"
CR_Feed 601, 2000, 0, 1
CR_Assert crSteps = 34, "and stays stopped however long it stays down"
CR_Feed 2001, 2001, 0, 0
CR_Feed 2002, 2002, 0, 1
CR_Assert crSteps = 35 And crLast = 2002, "a release re-arms it: the next press steps"
CR_Feed 2003, 2002 + UN_REP_DELAY, 0, 1
CR_Assert crSteps = 36, "and repeats again after the delay"

CR_Start 0, 0
CR_Feed 0, 9, 1, 0
UN_RepCancel
CR_Feed 10, 300, 1, 0
CR_Assert crSteps = 1, "a confirm / back (UN_RepCancel) while held: no more repeats"
CR_Feed 301, 301, 0, 0
CR_Feed 302, 302, 1, 0
CR_Assert crSteps = 2 And crLast = 302, "until released and pressed again"

CR_Start 0, 0
CR_Feed 0, 30, 1, 0
CR_Feed 31, 31, 1, 1
CR_Feed 32, 32, 0, 1
CR_Assert crLast = 31 And crSum = 4 - 1, "down pressed while up is held: down steps, up stops"

CR_Start 0, 0
CR_Feed 0, 0, 1, 0
CR_Feed 1, 1, 0, 0
CR_Feed 2, 2, 1, 0
CR_Feed 3, 3, 0, 0
CR_Feed 4, 4, 1, 0
CR_Assert crSteps = 3, "taps step once each"

Print ""
Print "=== " + LTrim$(Str$(crPassed + crFailed)) + " tests: " + LTrim$(Str$(crPassed)) + " passed, " + LTrim$(Str$(crFailed)) + " failed ==="
If crFailed > 0 Then System 1
System 0
