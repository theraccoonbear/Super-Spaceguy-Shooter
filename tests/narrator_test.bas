' narrator_test.bas -- the narrator sprite's mouth mapping and show/fade state (#501)
'
' Drives src/2d/narratorlogic.bas with plain numbers and the real speech.bas:
'   1. every synth phoneme maps to a mouth cell on sheets of 5, 6, 7 and 8 cells (never IDLE or BLINK)
'   2. the full phoneme -> cell table on an 8-cell sheet, as docs/narrator.md gives it
'   3. the fallbacks: FV -> NARROW, L -> NARROW, R -> ROUND when the sheet lacks those cells
'   4. idle cells: IDLE, BLINK on a fixed frame pattern only when the sheet has a BLINK cell
'   5. show / fade in / tail / fade out / hide over frames, and the per-context position for 32 and 64 px
'   6. SPK_CurPhone% follows the game-time clock through a spoken line and is SPK_SIL when silent
'   7. the cell size and count inferred from the sheet: square cells as tall as the image, at most 8
'
' Build: tools/dev test (builds and runs every test)
' Run:   builds/narrator_test   (exit 0 = all pass)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

$EMBED:'assets/speech_dict.txt':'SPEECHDICT'
$EMBED:'assets/config/speech_formants.ini':'SPKFORMANTS'

Sub DBG_Print (ntDbgMsg As String) : End Sub

'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/2d/narratorlogic.bas'

Dim Shared ntPassed As Integer, ntFailed As Integer

Sub NT_Assert (ntCond As Integer, ntName As String)
    If ntCond Then
        Print "PASS  " + ntName
        ntPassed = ntPassed + 1
    Else
        Print "FAIL  " + ntName
        ntFailed = ntFailed + 1
    End If
End Sub

' The cells of every phoneme ID 0..SPK_SIL on a sheet of n cells, space separated
Function NT_Table$ (nttCells As Integer)
    Dim nttPh As Integer, nttS As String
    For nttPh = 0 To SPK_SIL
        nttS = nttS + LTrim$(Str$(NAR_MouthOf%(nttPh, nttCells)))
        If nttPh < SPK_SIL Then nttS = nttS + " "
    Next nttPh
    NT_Table$ = nttS
End Function

Print "=== narrator_test ==="
Print ""

Dim ntCells As Integer, ntPh As Integer, ntOk As Integer, ntC As Integer, ntF As Long, ntI As Integer
Dim ntBlinks As Integer, ntA As Integer, ntPrevA As Integer, ntMono As Integer

Print "--- 1. every phoneme maps to a mouth cell ---"
NT_Assert SPK_SIL = 39, "the synth has 40 phoneme IDs (0..SPK_SIL = 39)"
For ntCells = NAR_MIN_CELLS To NAR_MAX_CELLS
    ntOk = -1
    For ntPh = 0 To SPK_SIL
        ntC = NAR_MouthOf%(ntPh, ntCells)
        If ntC < NAR_CLOSED Or ntC >= ntCells Or ntC = NAR_BLINK Then ntOk = 0 : Print "      phone"; ntPh; "-> cell"; ntC
    Next ntPh
    NT_Assert ntOk, Str$(ntCells) + " cells: every phoneme maps to a mouth cell inside the sheet"
Next ntCells

Print "--- 2. the full table (8 cells) ---"
' ID order: AA AE AH AO AW AY EH ER EY IH IY OW OY UH UW L M N NG R W Y DH V Z ZH B D G F S SH TH HH P T K CH JH SIL
NT_Assert NT_Table$(8) = "3 3 3 4 3 3 3 3 2 2 2 4 4 4 4 6 1 2 2 6 4 2 2 5 2 2 1 2 2 5 2 2 2 2 1 2 2 2 2 1", "8 cells: " + NT_Table$(8)
NT_Assert NAR_MouthOf%(SPK_SIL, 8) = NAR_CLOSED, "silence inside speech closes the mouth"

Print "--- 3. fallbacks ---"
NT_Assert NT_Table$(7) = NT_Table$(8), "7 cells (no BLINK): the same mouths as 8"
NT_Assert NAR_MouthOf%(SPK_F, 6) = NAR_FV And NAR_MouthOf%(SPK_V, 6) = NAR_FV, "6 cells: F V keep FV"
NT_Assert NAR_MouthOf%(SPK_L, 6) = NAR_NARROW And NAR_MouthOf%(SPK_R, 6) = NAR_ROUND, "6 cells (no L): L -> NARROW, R -> ROUND"
NT_Assert NAR_MouthOf%(SPK_F, 5) = NAR_NARROW And NAR_MouthOf%(SPK_V, 5) = NAR_NARROW, "5 cells (no FV): F V -> NARROW"
NT_Assert NAR_MouthOf%(SPK_L, 5) = NAR_NARROW And NAR_MouthOf%(SPK_R, 5) = NAR_ROUND, "5 cells (no L): L -> NARROW, R -> ROUND"
NT_Assert NT_Table$(5) = "3 3 3 4 3 3 3 3 2 2 2 4 4 4 4 2 1 2 2 4 4 2 2 2 2 2 1 2 2 2 2 2 2 2 1 2 2 2 2 1", "5 cells: " + NT_Table$(5)

Print "--- 4. idle cells ---"
NT_Assert NAR_CellFor%(-1, SPK_AA, 8, 79) = NAR_OPEN, "speaking: the mouth, even on a blink frame"
ntBlinks = 0 : ntOk = -1
For ntF = 0 To NAR_BLINK_EVERY * 4 - 1
    ntC = NAR_CellFor%(0, SPK_AA, 8, ntF)
    If ntC = NAR_BLINK Then ntBlinks = ntBlinks + 1 Else If ntC <> NAR_IDLE Then ntOk = 0
Next ntF
NT_Assert ntOk And ntBlinks = NAR_BLINK_LEN * 4, "8 cells idle: IDLE, BLINK on" + Str$(ntBlinks) + " of" + Str$(NAR_BLINK_EVERY * 4) + " frames"
NT_Assert NAR_CellFor%(0, SPK_AA, 8, NAR_BLINK_EVERY - 1) = NAR_BLINK And NAR_CellFor%(0, SPK_AA, 8, NAR_BLINK_EVERY) = NAR_IDLE, "the blink is the last frames of each period"
ntOk = -1
For ntCells = NAR_MIN_CELLS To 7
    For ntF = 0 To NAR_BLINK_EVERY * 4 - 1
        If NAR_CellFor%(0, SPK_AA, ntCells, ntF) <> NAR_IDLE Then ntOk = 0
    Next ntF
Next ntCells
NT_Assert ntOk, "5 to 7 cells (no BLINK): always IDLE"

Print "--- 5. show, fade, tail, hide ---"
NT_Assert NAR_Alpha% = 0 And narCtx = NAR_CTX_NONE, "hidden before NAR_Show"
NAR_Step -1
NT_Assert NAR_Alpha% = 0, "speech alone shows nothing without a context"
NT_Assert NAR_CtxX%(NAR_CTX_CRAWL, 32) = 284 And NAR_CtxY%(NAR_CTX_CRAWL, 32) = 204, "crawl, 32 px: bottom right, cell at 284,204"
NT_Assert NAR_CtxX%(NAR_CTX_CRAWL, 64) = 252 And NAR_CtxY%(NAR_CTX_CRAWL, 64) = 172, "crawl, 64 px: bottom right, cell at 252,172"
ntOk = -1
For ntCells = 16 To 64 Step 16
    If NAR_CtxX%(NAR_CTX_CRAWL, ntCells) + ntCells - 1 + 2 + 2 <> 319 Or NAR_CtxY%(NAR_CTX_CRAWL, ntCells) + ntCells - 1 + 2 + 2 <> 239 Then ntOk = 0
    If NAR_CtxX%(NAR_CTX_CRAWL, ntCells) - 2 < 0 Or NAR_CtxY%(NAR_CTX_CRAWL, ntCells) - 2 < 0 Then ntOk = 0
Next ntCells
NT_Assert ntOk, "crawl: any size keeps the cell and its 2 px frame 2 px in from the right and bottom edges"
NT_Assert NAR_CtxX%(NAR_CTX_CRAWL, 32) - 2 > 236, "crawl, 32 px: the frame clears the fast-forward hint (x 83-236)"
NT_Assert NAR_CtxX%(NAR_CTX_CRAWL, 32) > (320 + 31 * 8) \ 2 - 1, "crawl, 32 px: a line under 32 chars ends left of the cell"
NAR_Show NAR_CTX_CRAWL
For ntI = 1 To 30 : NAR_Step 0 : Next ntI
NT_Assert NAR_Alpha% = 0, "shown but silent: stays hidden"
ntOk = -1 : ntPrevA = 0
For ntI = 1 To NAR_FADE
    NAR_Step -1
    ntA = NAR_Alpha%
    If ntA <= ntPrevA Then ntOk = 0
    ntPrevA = ntA
Next ntI
NT_Assert ntOk And ntA = 255, "speaking: fades in over" + Str$(NAR_FADE) + " frames to 255"
For ntI = 1 To 200 : NAR_Step -1 : Next ntI
NT_Assert NAR_Alpha% = 255, "stays opaque while speaking"
For ntI = 1 To NAR_TAIL - 1 : NAR_Step 0 : Next ntI
NT_Assert NAR_Alpha% = 255, "the tail: still opaque" + Str$(NAR_TAIL - 1) + " frames after speech ends"
ntMono = -1 : ntPrevA = 255
For ntI = 1 To NAR_FADE
    NAR_Step 0
    ntA = NAR_Alpha%
    If ntA >= ntPrevA Then ntMono = 0
    ntPrevA = ntA
Next ntI
NT_Assert ntMono And ntA = 0, "then fades out over" + Str$(NAR_FADE) + " frames"
NT_Assert narCtx = NAR_CTX_CRAWL, "an idle fade-out keeps the context: the next line shows it again"
For ntI = 1 To 3 : NAR_Step -1 : Next ntI
NT_Assert NAR_Alpha% = 3 * 255 \ NAR_FADE, "the next line fades it back in"
For ntI = 1 To 20 : NAR_Step -1 : Next ntI
For ntI = 1 To 40 : NAR_Step 0 : Next ntI
For ntI = 1 To 5 : NAR_Step -1 : Next ntI
NT_Assert NAR_Alpha% = 255, "a short gap between lines (inside the tail) never fades"

NAR_Hide
For ntI = 1 To NAR_FADE - 1 : NAR_Step -1 : Next ntI
NT_Assert NAR_Alpha% > 0 And narCtx = NAR_CTX_CRAWL, "NAR_Hide fades out, even while speaking"
NAR_Step -1
NT_Assert NAR_Alpha% = 0 And narCtx = NAR_CTX_NONE, "and clears the context once faded"
For ntI = 1 To 10 : NAR_Step -1 : Next ntI
NT_Assert NAR_Alpha% = 0, "hidden stays hidden"

NAR_Show NAR_CTX_CRAWL
NT_Assert narFrame = 0 And NAR_Alpha% = 0, "NAR_Show starts over: frame 0, hidden"
For ntI = 1 To 7 : NAR_Step 0 : Next ntI
NT_Assert narFrame = 7, "the frame counter counts NAR_Step calls"
NAR_Step -1 : NAR_Hide : NAR_Show NAR_CTX_CRAWL
NT_Assert NAR_Alpha% = 0 And narFadeLv = 0, "NAR_Show over a visible face restarts the fade"

Print "--- 6. SPK_CurPhone% ---"
SPK_Init
NT_Assert SPK_CurPhone% = SPK_SIL, "silent: SPK_SIL"
SPK_Say "ABOVE"
NT_Assert SPK_IsPlaying%, "a line is playing"
Dim ntSawM As Integer, ntSawV As Integer, ntFrames As Integer
ntOk = -1
Do While SPK_IsPlaying% And ntFrames < 2000
    If SPK_CurPhone% <> spkPhones(spkClkIdx) Then ntOk = 0
    If SPK_CurPhone% = SPK_B Then ntSawM = -1
    If SPK_CurPhone% = SPK_AH Then ntSawV = -1
    SPK_Tick
    ntFrames = ntFrames + 1
Loop
NT_Assert ntOk, "while playing it is the phoneme at the game-time clock"
NT_Assert ntSawM And ntSawV, "ABOVE (AH B AH V): the clock passes B (CLOSED) and AH (OPEN)"
NT_Assert SPK_IsPlaying% = 0 And SPK_CurPhone% = SPK_SIL, "after the line: SPK_SIL"
SPK_Say "ABOVE" : SPK_Say ""
NT_Assert SPK_CurPhone% = SPK_SIL, "a cut line (SPK_Say empty) is silent at once"

Print "--- 7. cell size and count from the sheet ---"
NT_Assert NAR_CELL = 32, "the documented cell size is 32"
NT_Assert NAR_SheetCells%(256, 32) = 8, "256x32: 8 cells of 32"
NT_Assert NAR_SheetCells%(512, 64) = 8, "512x64: 8 cells of 64"
NT_Assert NAR_SheetCells%(160, 32) = 5 And NAR_SheetCells%(192, 32) = 6 And NAR_SheetCells%(224, 32) = 7, "32 px: 5, 6 and 7 cells"
NT_Assert NAR_SheetCells%(320, 64) = 5, "320x64: 5 cells of 64"
NT_Assert NAR_SheetCells%(128, 32) = 4, "128x32: 4 cells (too few: the built-in face)"
NT_Assert NAR_SheetCells%(512, 32) = NAR_MAX_CELLS And NAR_SheetCells%(300, 32) = NAR_MAX_CELLS, "past 8 cells: capped at 8"
NT_Assert NAR_SheetCells%(250, 32) = 7, "a part cell at the right is ignored"
NT_Assert NAR_SheetCells%(512, 0) = 0, "no height: no cells"

Print ""
Print "=== " + LTrim$(Str$(ntPassed + ntFailed)) + " tests: " + LTrim$(Str$(ntPassed)) + " passed, " + LTrim$(Str$(ntFailed)) + " failed ==="
If ntFailed > 0 Then System 1 Else System 0
