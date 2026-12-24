' telem_flush_test.bas -- mid-session telemetry flushes (#561)
'
' Drives the real flush scheduler in telemetry.bas (TELEM_Tick, TELEM_FlushPoint, TELEM_SafePoint,
' TELEM_PhaseStart, TELEM_SessionEnd) with the HTTP layer stubbed, and checks:
'   1. the cadence: a periodic flush every TELEM_FLUSH_SECS of the session, not before
'   2. the network gate: the wall-clock gap between mid-session POSTs, midnight wrap, a busy queue
'   3. the page-hide check: a flush on the rising edge only, none while it stays, again after it clears
'   4. partial batches then the final one: every row sent once, in order, under one session id
'   5. a busy queue or the gap holds rows back without losing them
'   6. no network without consent, nothing at all under --no-telem (telemOn = 0) or in a tutorial
'   7. a phase start and a wave spawn are flush points; the server's batch limits hold
'
' ioReadOnly stays set and telemCsvDir empty, so no sss_telemetry.csv is written.
'
' Build: ./tools/buildqb tests/telem_flush_test.bas
' Run:   builds/telem_flush_test   (exit 0 = all pass)

$CONSOLE:ONLY
OPTION _EXPLICIT
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

Const VERSION$ = "0.0.0-test"
Const BUILD_KIND$ = "dev"

Dim Shared DB_URL As String
Dim Shared DB_KEY As String
Function DBG_StateName$ (s As Integer) : DBG_StateName$ = "GS_TEST" : End Function
Dim Shared seqRunActive As Integer

Dim Shared tfPosts As Integer, tfAll As String, tfLast As String, tfScore As Integer
Sub DBG_MilestoneWrite (dbgMwLine As String) : End Sub
Sub DBG_Print (msg As String) : End Sub
Sub HTTP_Post (u As String, k As String, b As String, t As String)
    If t = "telem_batch" Then tfPosts = tfPosts + 1 : tfLast = b : tfAll = tfAll + b
    If t = "score_post" Then tfScore = tfScore + 1
End Sub
Function JSON_Obj$ (s As String) : JSON_Obj$ = "{" + s + "}" : End Function
Function JSON_S$   (k As String, v As String) : JSON_S$ = k + ":" + v : End Function
Function JSON_N$   (k As String, v As String) : JSON_N$ = k + ":" + v : End Function

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/telemetry.bas'
'$INCLUDE:'../src/gameplay/credits.bas'

Dim Shared tcPass As Integer, tcFail As Integer

Sub TC_Assert (condition As Integer, label As String)
    If condition Then
        Print "PASS  " + label
        tcPass = tcPass + 1
    Else
        Print "FAIL  " + label
        tcFail = tcFail + 1
    End If
End Sub

Function TF_Count& (tfcHay As String, tfcNeedle As String)
    Dim tfcP As Long, tfcN As Long
    tfcP = InStr(tfcHay, tfcNeedle)
    Do While tfcP > 0
        tfcN = tfcN + 1
        tfcP = InStr(tfcP + 1, tfcHay, tfcNeedle)
    Loop
    TF_Count& = tfcN
End Function

' Rows n=tfoA..tfoB appear once each, in order (the "|" after the number keeps n=1 from matching n=10).
Function TF_InOrder% (tfoHay As String, tfoA As Long, tfoB As Long)
    Dim tfoI As Long, tfoP As Long, tfoQ As Long, tfoKey As String
    TF_InOrder% = 0
    For tfoI = tfoA To tfoB
        tfoKey = "data:n=" + LTrim$(Str$(tfoI)) + "|"
        If TF_Count&(tfoHay, tfoKey) <> 1 Then Exit Function
        tfoQ = InStr(tfoHay, tfoKey)
        If tfoQ < tfoP Then Exit Function
        tfoP = tfoQ
    Next tfoI
    TF_InOrder% = -1
End Function

Sub TF_Rows (tfrA As Long, tfrB As Long)
    Dim tfrI As Long
    For tfrI = tfrA To tfrB
        TELEM_Row "enemy_killed", "n=" + LTrim$(Str$(tfrI)) + "|"
    Next tfrI
End Sub

' Step the main loop's TELEM_Tick from the current frame up to tfuTo (not including it).
Sub TF_RunTo (tfuTo As Long, tfuBusy As Integer)
    Do While gameFrame < tfuTo
        TELEM_Tick tfuBusy
        gameFrame = gameFrame + 1
    Loop
End Sub

Sub TF_NewSession
    telemOn = -1 : telemConsent = -1 : tutorialRun = 0 : ioReadOnly = -1 : telemCsvDir = ""
    DB_URL = "http://test" : DB_KEY = "k" : telemPlayerID = "p1"
    telemNetPosted = 0 : telemHideWas = 0 : telemFlushFrames = 0 : telemNetBusy = 0
    tfPosts = 0 : tfAll = "" : tfLast = "" : tfScore = 0
    gameFrame = 1
    TELEM_SessionStart
End Sub

Dim tfP As Integer, tfPer As Long, tfSess As String
tfPer = TELEM_FLUSH_SECS * 60

Print "=== telem_flush_test ==="

Print "--- 1. cadence ---"
TC_Assert TELEM_FLUSH_SECS >= 30 And TELEM_FLUSH_SECS <= 60, "1.01  the period is about 45 s"
TC_Assert TELEM_FlushDue%(tfPer - 1, 0, tfPer) = 0, "1.02  not due one frame early"
TC_Assert TELEM_FlushDue%(tfPer, 0, tfPer) <> 0, "1.03  due at the period"
TF_NewSession
tfSess = telemSession
tfP = tfPosts
TF_Rows 1, 5
TF_RunTo 1 + tfPer, 0
TC_Assert tfPosts = tfP, "1.04  no POST before the period has passed"
TF_RunTo 2 + tfPer, 0
TC_Assert tfPosts = tfP + 1, "1.05  one POST when the period is reached"
TC_Assert TF_InOrder%(tfLast, 1, 5), "1.06  it carries the rows logged so far, in order"
TC_Assert telemBatch = "" And telemBatchRows = 0, "1.07  the batch is empty after it"
TF_RunTo 3 + tfPer, 0
TC_Assert tfPosts = tfP + 1, "1.08  the next frame sends nothing"

Print "--- 2. network gate ---"
TC_Assert TELEM_NetOk%(0, 100, 0, 0, 15) <> 0, "2.01  the first mid-session POST may go"
TC_Assert TELEM_NetOk%(0, 114.9, 100, -1, 15) = 0, "2.02  not within the gap"
TC_Assert TELEM_NetOk%(0, 115, 100, -1, 15) <> 0, "2.03  at the gap"
TC_Assert TELEM_NetOk%(0, 5, 86395, -1, 15) = 0, "2.04  10 s across midnight is within the gap"
TC_Assert TELEM_NetOk%(0, 10, 86395, -1, 15) <> 0, "2.05  15 s across midnight is not"
TC_Assert TELEM_NetOk%(TELEM_NET_BUSY_MAX, 1000, 0, -1, 15) = 0, "2.06  not while the HTTP queue is busy"
TC_Assert TELEM_NetOk%(TELEM_NET_BUSY_MAX - 1, 1000, 0, -1, 15) <> 0, "2.07  with room in the queue"
' worst case against the Worker's 30 telemetry POSTs a minute per IP: mid-session at most one per
' TELEM_NET_GAP_SECS, page-hide ones at most one per TELEM_HIDE_GAP_SECS (both human-paced)
TC_Assert 60 \ TELEM_NET_GAP_SECS <= 6, "2.08  at most 6 mid-session POSTs a minute from the cadence and safe points"
TC_Assert TELEM_HIDE_GAP_SECS >= 2, "2.09  page-hide POSTs keep a gap too"

Print "--- 3. page-hide check ---"
telemHideWas = 0
TC_Assert TELEM_HideCheck%(0) = 0, "3.01  absent: no flush"
TC_Assert TELEM_HideCheck%(-1) <> 0, "3.02  first check that sees it: flush"
TC_Assert TELEM_HideCheck%(-1) = 0, "3.03  still present: no second flush"
TC_Assert TELEM_HideCheck%(1) = 0, "3.04  still present (any non-zero): no flush"
TC_Assert TELEM_HideCheck%(0) = 0, "3.05  removed: no flush"
TC_Assert TELEM_HideCheck%(-1) <> 0, "3.06  present again: flush again"
TC_Assert TELEM_HIDE_CHECK_FRAMES <= 10, "3.07  checked at least every 10 frames"
TC_Assert TELEM_HIDE_FILE$ = "/tmp/qbrt_hidden", "3.08  the sentinel path"
TC_Assert TELEM_HideEvery%("web", "") = 1, "3.09  BUILD_OS web: checked every frame"
TC_Assert TELEM_HideEvery%("", "web-jspi") = 1, "3.10  a web-* BUILD_TARGET: checked every frame"
TC_Assert TELEM_HideEvery%("linux", "sss-linux-x86_64") = TELEM_HIDE_CHECK_FRAMES, "3.11  native: every TELEM_HIDE_CHECK_FRAMES frames"
TC_Assert TELEM_HideEvery%("", "") = TELEM_HIDE_CHECK_FRAMES, "3.12  no build info: the native cadence"

Print "--- 4. partial batches, then the final one ---"
TF_Rows 6, 10
telemNetLastT = Timer - 100   ' the last mid-session POST was long ago
TF_RunTo 2 + 2 * tfPer, 0
TC_Assert tfPosts = tfP + 2, "4.01  the second period sends a second partial batch"
TF_Rows 11, 13
telemExitReason = "death" : score = 0
TELEM_SessionEnd
TC_Assert tfPosts = tfP + 3, "4.02  session end sends the rest"
TC_Assert InStr(tfLast, "event:session_end") > 0, "4.03  the final batch holds session_end"
TC_Assert TF_InOrder%(tfAll, 1, 13), "4.04  every row went out once, in order"
TC_Assert TF_Count&(tfAll, "event:session_start") = 1, "4.05  session_start went out once"
TC_Assert TF_Count&(tfAll, "session:" + tfSess) = TF_Count&(tfAll, "{"), "4.06  every row carries the one session id"
TC_Assert InStr(tfAll, "event:session_start") < InStr(tfAll, "data:n=1|"), "4.07  session_start first"

Print "--- 5. rows held back are kept ---"
TF_NewSession
TF_Rows 1, 3
TF_RunTo 2 + tfPer, TELEM_NET_BUSY_MAX
TC_Assert tfPosts = 0, "5.01  a busy queue holds the periodic POST back"
TC_Assert telemBatchRows > 0, "5.02  the rows stay in the batch"
telemNetBusy = 0
TELEM_FlushPoint TELEM_NET_GAP_SECS
TC_Assert tfPosts = 1 And TF_InOrder%(tfAll, 1, 3), "5.03  the next flush point sends them"
TF_Rows 4, 6
TELEM_FlushPoint TELEM_NET_GAP_SECS
TC_Assert tfPosts = 1 And telemBatchRows > 0, "5.04  within the gap the rows wait"
TELEM_FlushPoint TELEM_HIDE_GAP_SECS
TC_Assert tfPosts = 1, "5.05  a page-hide flush right after a POST waits too"
telemNetLastT = Timer - TELEM_HIDE_GAP_SECS - 1
TELEM_FlushPoint TELEM_HIDE_GAP_SECS
TC_Assert tfPosts = 2 And TF_InOrder%(tfAll, 1, 6), "5.06  after its own short gap it sends them"
telemExitReason = "quit"
TELEM_SessionEnd

Print "--- 6. consent, --no-telem, tutorial ---"
TF_NewSession
telemConsent = 0
TF_Rows 1, 3
telemNetLastT = Timer - 100
TF_RunTo 2 + tfPer, 0
TC_Assert tfPosts = 0 And InStr(telemBatch, "n=1|") = 0, "6.01  no consent: no rows batched, nothing sent"
telemExitReason = "quit"
TELEM_SessionEnd
TC_Assert tfPosts = 0, "6.02  no consent: nothing at session end either"
TF_NewSession
tfP = tfPosts
TF_Rows 1, 2
telemOn = 0
telemNetLastT = Timer - 100
TF_RunTo 2 + tfPer, 0
TELEM_FlushPoint TELEM_NET_GAP_SECS
TC_Assert tfPosts = tfP, "6.03  telemOn = 0: no mid-session POST"
telemOn = -1 : telemExitReason = "quit" : TELEM_SessionEnd
TF_NewSession
tfP = tfPosts
TF_Rows 1, 2
telemNetLastT = Timer - 100
tutorialRun = -1
TELEM_FlushPoint TELEM_NET_GAP_SECS
TC_Assert tfPosts = tfP, "6.04  a tutorial run: no mid-session POST"
tutorialRun = 0 : telemExitReason = "quit" : TELEM_SessionEnd
DB_URL = ""
TF_NewSession
DB_URL = ""
TELEM_FlushPoint TELEM_NET_GAP_SECS
TC_Assert tfPosts = 0, "6.05  no DB_URL: nothing sent"
telemExitReason = "quit" : TELEM_SessionEnd

TF_NewSession
telemFlushFrames = -1
TF_Rows 1, 2
telemNetLastT = Timer - 100
TF_RunTo 2 + tfPer, 0
TELEM_PhaseStart "combat", 1
TC_Assert tfPosts = 0 And telemBatchRows > 0, "6.06  telemFlushFrames below 0: no mid-session flush"
telemFlushFrames = 0 : telemExitReason = "quit" : TELEM_SessionEnd
TC_Assert tfPosts = 1, "6.07  the session end still sends"

Print "--- 7. flush points and batch limits ---"
TF_NewSession
telemNetLastT = Timer - 100
TF_Rows 1, 4
gameFrame = 600
TELEM_PhaseStart "combat", 3
TC_Assert tfPosts = 1 And TF_InOrder%(tfAll, 1, 4), "7.01  a phase start sends what is pending"
TC_Assert telemFlushLast = 600, "7.02  and restarts the periodic count"
TF_Rows 5, 6
telemNetLastT = Timer - 100
gameFrame = 600 + TELEM_SAFE_SECS * 60 - 1
TELEM_SafePoint
TC_Assert tfPosts = 1, "7.03  a wave spawn soon after a flush sends nothing"
gameFrame = 600 + TELEM_SAFE_SECS * 60
TELEM_SafePoint
TC_Assert tfPosts = 2 And TF_InOrder%(tfAll, 1, 6), "7.04  a wave spawn TELEM_SAFE_SECS after it does"
TC_Assert TELEM_MAX_ROWS <= 1000 And TELEM_MAX_BYTES <= 256& * 1024, "7.05  chunks stay within the Worker's 1000 rows and 256 KB"
telemExitReason = "quit" : TELEM_SessionEnd
TC_Assert TF_InOrder%(tfAll, 1, 6) And TF_Count&(tfAll, "event:session_end") = 1, "7.06  the final batch after mid-session ones repeats nothing"

Print ""
Print "Results: " + LTrim$(Str$(tcPass)) + " passed, " + LTrim$(Str$(tcFail)) + " failed"
If tcFail > 0 Then System 1
System 0
