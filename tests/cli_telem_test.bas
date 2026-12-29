' cli_telem_test.bas -- the dev-flag list and the telemetry decision (src/sys/cliflags.bas, #418, #550)
'
' Any --...-dev flag and the cheat/test flags count as dev flags (CLI_DevFlag%, CLI_DevFlags$); a flag's
' value never counts. Telemetry is on unless --no-telem is given; a dev flag only names the session
' in flags= (CLI_FlagJoin$). --telem is accepted and changes nothing; tokens match whole.
'
' Build: ./tools/buildqb tests/cli_telem_test.bas
' Run:   builds/cli_telem_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$Console:Only
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/sys/cliflags.bas'

Dim Shared ctPassed As Integer, ctFailed As Integer

Sub CT_Assert(condition As Integer, testName As String)
    If condition Then
        Print "PASS  " + testName
        ctPassed = ctPassed + 1
    Else
        Print "FAIL  " + testName
        ctFailed = ctFailed + 1
    End If
End Sub

' line$ must be implied (want$ the flag named) or not (want$ = "")
Sub CT_Check(ctLine As String, ctWant As String)
    Dim ctReason As String, ctHit As Integer
    ctHit = CLI_DevFlag%(ctLine, ctReason)
    If ctWant = "" Then
        CT_Assert ctHit = 0 And ctReason = "", "plain run: '" + ctLine + "'"
    Else
        CT_Assert ctHit <> 0 And ctReason = ctWant, "dev flag " + ctWant + ": '" + ctLine + "'"
    End If
End Sub



Sub CT_Decide(ctLine As String, ctOn As Integer, ctWhy As String)
    Dim ctW As String, ctR As Integer
    ctR = CLI_TelemDecision%(ctLine, ctW)
    CT_Assert ctR = ctOn And ctW = ctWhy, "decision " + LTrim$(Str$(ctOn)) + " [" + ctWhy + "]: '" + ctLine + "'"
End Sub

Print "=== cli_telem_test ==="

Print "--- -dev flags ---"
CT_Check "--backdrop-dev", "--backdrop-dev"
CT_Check "--explosion-dev", "--explosion-dev"
CT_Check "--thruster-dev", "--thruster-dev"
CT_Check "--enemy-dev", "--enemy-dev"
CT_Check "--anything-new-dev --debug", "--anything-new-dev"
CT_Check "--debug --backdrop-dev", "--backdrop-dev"
CT_Check "  --debug   --enemy-dev  ", "--enemy-dev"

Print "--- cheat and test flags ---"
CT_Check "--god", "--god"
CT_Check "--nerf", "--nerf"
CT_Check "--scene playing1", "--scene"
CT_Check "--bench out.txt --frames 100", "--bench"
CT_Check "--input-script tests/input/x.txt", "--input-script"
CT_Check "--explode a@10", "--explode"
CT_Check "--seed 1", "--seed"
CT_Check "--frames 60", "--frames"
CT_Check "--credits 5", "--credits"
CT_Check "--ships 3", "--ships"
CT_Check "--shields 4", "--shields"
CT_Check "--fuel 9", "--fuel"
CT_Check "--gig-gap 9", "--gig-gap"
CT_Check "--pup shield", "--pup"
CT_Check "--screenshot-at 5", "--screenshot-at"
CT_Check "--leaderboard-file x.json", "--leaderboard-file"
CT_Check "--debug --god --nerf", "--god"

Print "--- telemetry stays on ---"
CT_Check "", ""
CT_Check "--debug", ""
CT_Check "--difficulty hard", ""
CT_Check "--crawls --realtime --gate-tutorial --script-override", ""
CT_Check "--settings-dir /tmp/sss", ""
CT_Check "--god-mode", ""
CT_Check "--scenery", ""
CT_Check "--dev", ""
CT_Check "-dev", ""
CT_Check "--no-telem", ""

Print "--- a value is not a flag ---"
CT_Check "--settings-dir tests/foo-dev", ""
CT_Check "--settings-dir tests/foo-dev.txt --debug", ""
CT_Check "--input-script tests/foo-dev.txt", "--input-script"
CT_Check "--scene my-dev", "--scene"

Print "--- the telemetry decision ---"
' #550: telemetry is on unless --no-telem; a dev flag only names the session in flags=
CT_Decide "", -1, ""
CT_Decide "--god", -1, "on, with dev flag --god (named in flags=)"
CT_Decide "--scene boss3 --frames 600", -1, "on, with dev flag --scene (named in flags=)"
CT_Decide "--boss-dev --nerf", -1, "on, with dev flag --boss-dev (named in flags=)"
CT_Decide "--god --telem", -1, "on, with dev flag --god (named in flags=)"
CT_Decide "--telem", -1, "on, --telem (the default)"
CT_Decide "--debug --difficulty hard", -1, ""
CT_Decide "--god --no-telem", 0, "off, --no-telem"
CT_Decide "--no-telem", 0, "off, --no-telem"
CT_Decide "--scene boss3 --no-telem --input-script x.txt", 0, "off, --no-telem"
CT_Decide "--god --telem --no-telem", 0, "off, --no-telem wins over --telem"
CT_Decide "--no-telem --telem --god", 0, "off, --no-telem wins over --telem"
' tokens match whole
CT_Decide "--no-telem-x --god", -1, "on, with dev flag --god (named in flags=)"
CT_Decide "--telemetry", -1, ""
CT_Decide "--settings-dir x--no-telem", -1, ""
CT_Decide "--input-script tests/--no-telem.txt", -1, "on, with dev flag --input-script (named in flags=)"

' every dev flag, in order and once each, and session_start's flags= built from them
CT_Assert CLI_DevFlags$("") = "", "no dev flags in an empty line"
CT_Assert CLI_DevFlags$("--debug --difficulty hard --settings-dir a-dev") = "", "no dev flags in a plain run"
CT_Assert CLI_DevFlags$("--god --boss-dev --frames 60 --god --seed 1") = "god,boss-dev,frames,seed", "all of them, once each (" + CLI_DevFlags$("--god --boss-dev --frames 60 --god --seed 1") + ")"
CT_Assert CLI_FlagJoin$("god,scene,script", "god,scene,input-script,bench,frames") = "god,scene,script,bench,frames", "flags= adds the dev flags the base does not name"
CT_Assert CLI_FlagJoin$("pilot", "pilot-dev,bench") = "pilot,bench", "--pilot-dev is already pilot"
CT_Assert CLI_FlagJoin$("boss", "boss-dev,frames") = "boss,frames", "--boss-dev is already boss"
CT_Assert CLI_FlagJoin$("", "frames") = "frames", "an empty base"
CT_Assert CLI_FlagJoin$("", "") = "", "a plain run: empty flags="
CT_Assert CLI_FlagJoin$("god", "explode,screenshot-at,leaderboard-file,bench,frames") = "god,explode,screenshot-at,leaderboard-file,bench,frames", "the test and capture flags are named"

Print ""
Print "=== " + LTrim$(Str$(ctPassed + ctFailed)) + " tests: " + LTrim$(Str$(ctPassed)) + " passed, " + LTrim$(Str$(ctFailed)) + " failed ==="
If ctFailed > 0 Then System 1 Else System 0
