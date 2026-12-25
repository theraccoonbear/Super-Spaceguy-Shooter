' launch_test.bas -- the title's launch dialogs with Story mode (src/state/launchlogic.bas, #559),
' driven by scripted input through the real input path (ISC_Apply -> held() / KEY_Pressed% /
' KEY_Confirm%): LAUNCH NOW? opens on the last mode launched, STORY with no story starts one at
' once, with a story it opens the STORY layer (CONTINUE / NEW STORY / BACK, or NEW STORY / BACK once
' won), NEW STORY asks ERASE STORY PROGRESS? (NO by default), and ESC / pad B / BACK / NO step back
' one layer. A start press never erases a story.
'
' Build: ./tools/buildqb tests/launch_test.bas
' Run:   builds/launch_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'

Sub DBG_Print (ltDbg As String) : End Sub

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/inputscript.bas'
'$INCLUDE:'../src/sys/menunav.bas'
'$INCLUDE:'../src/state/launchlogic.bas'

Dim Shared ltPassed As Integer, ltFailed As Integer

Sub LT_Assert (ltaCond As Integer, ltaName As String)
    If ltaCond Then
        Print "PASS  " + ltaName
        ltPassed = ltPassed + 1
    Else
        Print "FAIL  " + ltaName
        ltFailed = ltFailed + 1
    End If
End Sub

Sub LT_Script (ltsLines As String)
    Dim ltsP As Integer, ltsQ As Integer, ltsOk As Integer
    ISC_Clear
    iscActive = -1
    For ltsP = 0 To 32767 : held(ltsP) = 0 : keyPrevHeld(ltsP) = 0 : Next ltsP
    ltsP = 1
    Do While ltsP <= Len(ltsLines)
        ltsQ = InStr(ltsP, ltsLines, "/")
        If ltsQ = 0 Then ltsQ = Len(ltsLines) + 1
        ltsOk = ISC_ParseLine%(Mid$(ltsLines, ltsP, ltsQ - ltsP))
        If ltsOk = 0 Then Print "bad script line: "; iscError
        ltsP = ltsQ + 1
    Loop
End Sub

' From closed dialogs with the given story state: frames 0..ltlLast of the script; returns the first
' result that starts a run or closes the dialogs (LAUNCH_NONE if none), stopping there.
Function LT_Launch% (ltlHas As Integer, ltlDone As Integer, ltlLast As Integer, ltlScript As String, ltlFrames As Long)
    Dim ltlF As Long, ltlR As Integer
    LT_Script ltlScript
    launchOpen = 0 : launchSel = 0 : launchLayer = LAUNCH_LAYER_MODE : pWas = 0
    launchHasStory = ltlHas : launchStoryDone = ltlDone : launchLast = ltlLast
    LT_Launch% = LAUNCH_NONE
    For ltlF = 0 To ltlFrames
        KEY_FrameBegin
        ISC_Apply ltlF, held()
        ltlR = LAUNCH_Input%(held(E3D_KEY_P) Or held(E3D_KEY_PAD_START))
        If ltlR <> LAUNCH_NONE Then LT_Launch% = ltlR : Exit Function
    Next ltlF
End Function

Print "=== launch_test ==="
Print ""

Dim ltR As Integer

E3D_KeyDefaults
E3D_PadSelect "Microsoft X-Box 360 pad", 11, 8

Print "--- LAUNCH NOW? ---"
ltR = LT_Launch%(0, 0, MODE_ARCADE, "2 2 P", 10)
LT_Assert ltR = LAUNCH_NONE And launchOpen <> 0 And launchSel = LAUNCH_ROW_ARCADE, "1.01  a fresh install opens on ARCADE"
ltR = LT_Launch%(0, 0, MODE_ARCADE, "2 2 P/5 5 P", 10)
LT_Assert ltR = LAUNCH_ARCADE, "1.02  P, P launches ARCADE (the playthrough's start)"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P", 10)
LT_Assert ltR = LAUNCH_NONE And launchSel = LAUNCH_ROW_STORY And launchLayer = LAUNCH_LAYER_MODE, "1.03  last mode STORY: opens on STORY"
ltR = LT_Launch%(0, 0, MODE_STORY, "2 2 P/5 5 P", 10)
LT_Assert ltR = LAUNCH_STORY_NEW And launchOpen = 0, "1.04  STORY with no story starts a new one at once"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P", 10)
LT_Assert ltR = LAUNCH_NONE And launchOpen <> 0 And launchLayer = LAUNCH_LAYER_STORY, "1.05  STORY with a story opens the STORY layer"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 UP/7 7 ENTER", 10)
LT_Assert ltR = LAUNCH_ARCADE, "1.06  a Story player can still pick ARCADE"

Print ""
Print "--- STORY ---"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P", 10)
LT_Assert launchSel = 0 And LAUNCH_StoryRowKind%(launchSel) = LAUNCH_SROW_CONTINUE And LAUNCH_StoryRows% = 3, "2.01  opens on CONTINUE (CONTINUE / NEW STORY / BACK)"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P/8 8 P", 12)
LT_Assert ltR = LAUNCH_STORY_CONTINUE And launchOpen = 0, "2.02  P, P, P continues the story"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 ENTER/8 8 ENTER", 12)
LT_Assert ltR = LAUNCH_STORY_CONTINUE, "2.03  ENTER, ENTER, ENTER continues it too"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P/8 8 ESC", 12)
LT_Assert ltR = LAUNCH_NONE And launchOpen <> 0 And launchLayer = LAUNCH_LAYER_MODE And launchSel = LAUNCH_ROW_STORY, "2.04  ESC returns to LAUNCH NOW? with the cursor on STORY"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P/8 8 PAD_B", 12)
LT_Assert ltR = LAUNCH_NONE And launchOpen <> 0 And launchLayer = LAUNCH_LAYER_MODE And launchSel = LAUNCH_ROW_STORY, "2.05  pad B returns to LAUNCH NOW?"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P/8 8 UP/10 10 ENTER", 14)
LT_Assert ltR = LAUNCH_NONE And launchOpen <> 0 And launchLayer = LAUNCH_LAYER_MODE, "2.06  BACK returns to LAUNCH NOW?"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P/8 8 ESC/11 11 ESC", 14)
LT_Assert ltR = LAUNCH_NO And launchOpen = 0, "2.07  a second ESC closes the dialogs"
ltR = LT_Launch%(-1, -1, MODE_STORY, "2 2 P/5 5 P", 10)
LT_Assert launchLayer = LAUNCH_LAYER_STORY And LAUNCH_StoryRows% = 2 And LAUNCH_StoryRowKind%(0) = LAUNCH_SROW_NEW And LAUNCH_StoryRowKind%(1) = LAUNCH_SROW_BACK, "2.08  a won story offers only NEW STORY / BACK"
ltR = LT_Launch%(-1, -1, MODE_STORY, "2 2 P/5 5 P/8 8 P", 12)
LT_Assert ltR = LAUNCH_NONE And launchLayer = LAUNCH_LAYER_ERASE, "2.09  ... and its NEW STORY asks before erasing"

Print ""
Print "--- ERASE STORY PROGRESS? ---"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P/8 8 DOWN/10 10 ENTER", 14)
LT_Assert ltR = LAUNCH_NONE And launchLayer = LAUNCH_LAYER_ERASE And launchSel = LAUNCH_EROW_NO, "3.01  NEW STORY opens the confirm on NO"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P/8 8 DOWN/10 10 ENTER/13 13 P", 16)
LT_Assert ltR = LAUNCH_NONE And launchLayer = LAUNCH_LAYER_STORY And LAUNCH_StoryRowKind%(launchSel) = LAUNCH_SROW_NEW, "3.02  a start press there takes NO: back to STORY on NEW STORY, nothing erased"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P/8 8 DOWN/10 10 ENTER/13 13 ESC", 16)
LT_Assert ltR = LAUNCH_NONE And launchLayer = LAUNCH_LAYER_STORY, "3.03  ESC goes back to STORY"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P/8 8 DOWN/10 10 ENTER/13 13 PAD_B", 16)
LT_Assert ltR = LAUNCH_NONE And launchLayer = LAUNCH_LAYER_STORY, "3.04  pad B goes back to STORY"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P/8 8 DOWN/10 10 ENTER/13 13 DOWN/15 15 ENTER", 18)
LT_Assert ltR = LAUNCH_STORY_NEW And launchOpen = 0, "3.05  YES starts a new story"
ltR = LT_Launch%(-1, 0, MODE_STORY, "2 2 P/5 5 P/8 8 DOWN/10 10 ENTER/13 18 P", 24)
LT_Assert ltR = LAUNCH_NONE And launchLayer = LAUNCH_LAYER_STORY, "3.06  a held start press never erases"

Print ""
Print "=== launch_test: " + LTrim$(Str$(ltPassed)) + " passed, " + LTrim$(Str$(ltFailed)) + " failed ==="
If ltFailed > 0 Then System 1
System 0
