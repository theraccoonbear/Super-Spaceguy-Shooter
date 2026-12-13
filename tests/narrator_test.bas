' narrator_test.bas -- the narrator faces' cells, blinks, layers, settings, slots and speaker state (#501)
'
' Drives src/2d/narratorlogic.bas with plain numbers, the real speech.bas and the real
' assets/config/narrator.ini:
'   1. every synth phoneme maps to a mouth cell on strips of 5, 6, 7 and 8 cells (never IDLE, never cell 7)
'   2. the full phoneme -> mouth table, as docs/narrator.md gives it, and the mouth's fallbacks
'   3. the eyes: the blink schedule (HALF CLOSED CLOSED HALF), its fallbacks for 2 and 1 eye cells
'   4. layer cell counts and NAR_LayerCheck$: matching sizes pass, mismatched or missing layers fail
'   5. settings: the shipped narrator.ini, whole-number scale parsing, corners, margin, listener
'   6. the slot table: both bottom slots (and the top ones) at scales 1, 2 and 3
'   7. show / fade in / tail / fade out / hide over frames with one speaker
'   8. a speaker switch over frames: crossfade, listener hidden or shown, same-corner listener hidden
'   9. SPK_CurPhone% follows the game-time clock through a spoken line and is SPK_SIL when silent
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
$EMBED:'assets/config/narrator.ini':'CFGNARRATOR'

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

' The mouth cells of every phoneme ID 0..SPK_SIL on a strip of n cells, space separated
Function NT_Table$ (nttCells As Integer)
    Dim nttPh As Integer, nttS As String
    For nttPh = 0 To SPK_SIL
        nttS = nttS + LTrim$(Str$(NAR_MouthOf%(nttPh, nttCells)))
        If nttPh < SPK_SIL Then nttS = nttS + " "
    Next nttPh
    NT_Table$ = nttS
End Function

' The eye cells of frames f0..f0+n-1 on a strip of c cells, as digits
Function NT_Eyes$ (nteF0 As Long, nteN As Integer, nteCells As Integer)
    Dim nteI As Integer, nteS As String
    For nteI = 0 To nteN - 1
        nteS = nteS + LTrim$(Str$(NAR_EyeCell%(nteF0 + nteI, nteCells)))
    Next nteI
    NT_Eyes$ = nteS
End Function

' A CFG store from lines joined by "|"
Function NT_Store$ (ntsTxt As String)
    Dim ntsI As Integer, ntsS As String
    For ntsI = 1 To Len(ntsTxt)
        If Mid$(ntsTxt, ntsI, 1) = "|" Then ntsS = ntsS + Chr$(10) Else ntsS = ntsS + Mid$(ntsTxt, ntsI, 1)
    Next ntsI
    NT_Store$ = CFG_Parse$(ntsS)
End Function

Print "=== narrator_test ==="
Print ""

Dim ntCells As Integer, ntPh As Integer, ntOk As Integer, ntC As Integer, ntF As Long, ntI As Integer
Dim ntA As Integer, ntPrevA As Integer, ntMono As Integer, ntV As Integer, ntS As Integer, ntCo As Integer
Dim ntHalf As Integer, ntClosed As Integer, ntNar As Integer, ntPil As Integer, ntB As Integer
Dim ntPrevB As Integer, ntMono2 As Integer, ntBoth As Integer, ntSame As Integer

Print "--- 1. every phoneme maps to a mouth cell ---"
NT_Assert SPK_SIL = 39, "the synth has 40 phoneme IDs (0..SPK_SIL = 39)"
For ntCells = NAR_MIN_CELLS To NAR_MAX_CELLS
    ntOk = -1
    For ntPh = 0 To SPK_SIL
        ntC = NAR_MouthOf%(ntPh, ntCells)
        If ntC < NAR_CLOSED Or ntC >= ntCells Or ntC > NAR_L Then ntOk = 0 : Print "      phone"; ntPh; "-> cell"; ntC
    Next ntPh
    NT_Assert ntOk, Str$(ntCells) + " mouth cells: every phoneme maps to a mouth cell 1-6 inside the strip"
Next ntCells

Print "--- 2. the mouth table and its fallbacks ---"
' ID order: AA AE AH AO AW AY EH ER EY IH IY OW OY UH UW L M N NG R W Y DH V Z ZH B D G F S SH TH HH P T K CH JH SIL
NT_Assert NT_Table$(7) = "3 3 3 4 3 3 3 3 2 2 2 4 4 4 4 6 1 2 2 6 4 2 2 5 2 2 1 2 2 5 2 2 2 2 1 2 2 2 2 1", "7 cells: " + NT_Table$(7)
NT_Assert NT_Table$(8) = NT_Table$(7), "8 cells: cell 7 is spare, the same mouths as 7"
NT_Assert NAR_MouthOf%(SPK_SIL, 7) = NAR_CLOSED, "silence inside speech closes the mouth"
NT_Assert NAR_MouthOf%(SPK_F, 6) = NAR_FV And NAR_MouthOf%(SPK_V, 6) = NAR_FV, "6 cells: F V keep FV"
NT_Assert NAR_MouthOf%(SPK_L, 6) = NAR_NARROW And NAR_MouthOf%(SPK_R, 6) = NAR_ROUND, "6 cells (no L): L -> NARROW, R -> ROUND"
NT_Assert NAR_MouthOf%(SPK_F, 5) = NAR_NARROW And NAR_MouthOf%(SPK_V, 5) = NAR_NARROW, "5 cells (no FV): F V -> NARROW"
NT_Assert NAR_MouthOf%(SPK_L, 5) = NAR_NARROW And NAR_MouthOf%(SPK_R, 5) = NAR_ROUND, "5 cells (no L): L -> NARROW, R -> ROUND"
NT_Assert NT_Table$(5) = "3 3 3 4 3 3 3 3 2 2 2 4 4 4 4 2 1 2 2 4 4 2 2 2 2 2 1 2 2 2 2 2 2 2 1 2 2 2 2 1", "5 cells: " + NT_Table$(5)
NT_Assert NAR_MouthCell%(-1, SPK_AA, 7) = NAR_OPEN And NAR_MouthCell%(-1, SPK_M, 5) = NAR_CLOSED, "speaking: the phoneme's mouth"
ntOk = -1
For ntPh = 0 To SPK_SIL
    If NAR_MouthCell%(0, ntPh, 7) <> NAR_IDLE Then ntOk = 0
Next ntPh
NT_Assert ntOk, "not speaking (or a listener): IDLE whatever the phoneme"

Print "--- 3. eyes and the blink schedule ---"
NT_Assert NT_Eyes$(NAR_BLINK_EVERY - NAR_BLINK_LEN - 1, NAR_BLINK_LEN + 2, 3) = "012210", "3 eye cells: OPEN, then HALF CLOSED CLOSED HALF at the end of the period, then OPEN: " + NT_Eyes$(NAR_BLINK_EVERY - NAR_BLINK_LEN - 1, NAR_BLINK_LEN + 2, 3)
ntHalf = 0 : ntClosed = 0 : ntOk = -1
For ntF = 0 To NAR_BLINK_EVERY * 4 - 1
    Select Case NAR_EyeCell%(ntF, 3)
        Case NAR_EYE_HALF : ntHalf = ntHalf + 1
        Case NAR_EYE_CLOSED : ntClosed = ntClosed + 1
        Case NAR_EYE_OPEN
        Case Else : ntOk = 0
    End Select
Next ntF
NT_Assert ntOk And ntHalf = 8 And ntClosed = 8, "3 eye cells over 4 periods:" + Str$(ntHalf) + " HALF and" + Str$(ntClosed) + " CLOSED frames, the rest OPEN"
NT_Assert NT_Eyes$(0, 10, 3) = "0000000000", "no blink in the first frames after NAR_Show"
NT_Assert NT_Eyes$(NAR_BLINK_EVERY * 3 - NAR_BLINK_LEN, NAR_BLINK_LEN, 3) = "1221", "the schedule repeats every" + Str$(NAR_BLINK_EVERY) + " frames"
NT_Assert NT_Eyes$(NAR_BLINK_EVERY - NAR_BLINK_LEN - 1, NAR_BLINK_LEN + 2, 2) = "011110", "2 eye cells (no CLOSED): the blink is all HALF"
NT_Assert NT_Eyes$(NAR_BLINK_EVERY - NAR_BLINK_LEN - 1, NAR_BLINK_LEN + 2, 1) = "000000", "1 eye cell (OPEN only): never blinks"
NT_Assert NT_Eyes$(NAR_BLINK_EVERY - NAR_BLINK_LEN - 1, NAR_BLINK_LEN + 2, 8) = "012210", "8 eye cells: cells past CLOSED are not used yet"
ntOk = -1
For ntF = 0 To NAR_BLINK_EVERY * 4 - 1
    If NAR_EyeCell%(ntF, 3) <> NAR_EYE_OPEN And NAR_EyeCell%(ntF + NAR_BLINK_STAGGER, 3) <> NAR_EYE_OPEN Then ntOk = 0
Next ntF
NT_Assert ntOk, "two characters (frames" + Str$(NAR_BLINK_STAGGER) + " apart) never blink together"

Print "--- 4. layer cells and sizes ---"
NT_Assert NAR_CELL = 32, "the documented cell size is 32"
NT_Assert NAR_SheetCells%(96, 32) = 3 And NAR_SheetCells%(64, 32) = 2 And NAR_SheetCells%(32, 32) = 1, "eyes: 96, 64 and 32 px wide strips have 3, 2 and 1 cells"
NT_Assert NAR_SheetCells%(224, 32) = 7 And NAR_SheetCells%(192, 32) = 6 And NAR_SheetCells%(160, 32) = 5, "mouth: 224, 192 and 160 px wide strips have 7, 6 and 5 cells"
NT_Assert NAR_SheetCells%(512, 32) = NAR_MAX_CELLS And NAR_SheetCells%(250, 32) = 7 And NAR_SheetCells%(512, 0) = 0, "capped at 8; a part cell is ignored; no height, no cells"
NT_Assert NAR_LayerCheck$(32, 32, 96, 32, 224, 32, 32, 32) = "", "narrator: base 32x32, eyes 96x32, mouth 224x32, overlay 32x32 fit"
NT_Assert NAR_LayerCheck$(32, 32, 96, 32, 160, 32, 0, 0) = "", "pilot: no overlay, 5 mouth cells fit"
NT_Assert NAR_LayerCheck$(32, 32, 32, 32, 160, 32, 0, 0) = "", "a single eye cell (OPEN) fits"
NT_Assert NAR_LayerCheck$(0, 0, 96, 32, 224, 32, 0, 0) <> "", "no base: fails"
NT_Assert NAR_LayerCheck$(64, 32, 96, 32, 224, 32, 0, 0) <> "", "a base that isn't one square cell: fails"
NT_Assert NAR_LayerCheck$(32, 32, 0, 0, 224, 32, 0, 0) <> "", "no eyes: fails"
NT_Assert NAR_LayerCheck$(32, 32, 192, 64, 224, 32, 0, 0) <> "", "eyes 64 px tall on a 32 px base: fails (" + NAR_LayerCheck$(32, 32, 192, 64, 224, 32, 0, 0) + ")"
NT_Assert NAR_LayerCheck$(32, 32, 16, 32, 224, 32, 0, 0) <> "", "an eyes strip narrower than one cell: fails"
NT_Assert NAR_LayerCheck$(32, 32, 96, 32, 0, 0, 0, 0) <> "", "no mouth: fails"
NT_Assert NAR_LayerCheck$(32, 32, 96, 32, 448, 64, 0, 0) <> "", "mouth 64 px tall on a 32 px base: fails"
NT_Assert NAR_LayerCheck$(32, 32, 96, 32, 128, 32, 0, 0) <> "", "4 mouth cells: fails (" + NAR_LayerCheck$(32, 32, 96, 32, 128, 32, 0, 0) + ")"
NT_Assert NAR_LayerCheck$(32, 32, 96, 32, 224, 32, 64, 64) <> "", "an overlay of another size: fails"
NT_Assert NAR_LayerCheck$(64, 64, 192, 64, 448, 64, 64, 64) = "", "any square cell size passes when every layer agrees"

Print "--- 5. settings ---"
NT_Assert NAR_AddChar%("narrator") = 0 And NAR_AddChar%("pilot") = 1, "characters register in order: narrator 0, pilot 1"
NT_Assert NAR_AddChar%("narrator") = 0 And narCharN = 2, "registering again returns the same index"
NT_Assert NAR_CharIndex%("pilot") = 1 And NAR_CharIndex%("nobody") = -1, "NAR_CharIndex% finds a character, -1 for an unknown one"
NAR_Config CFG_Parse$(_Embedded$("CFGNARRATOR"))
NT_Assert narCfgWarn = "", "the shipped narrator.ini loads without a warning" + narCfgWarn
NT_Assert narEnabled = 0, "shipped: the faces are off (enabled=0)"
NT_Assert narCharScale(0) = 1 And narCharScale(1) = 1, "shipped: scale 1 for both"
NT_Assert narCharCorner(0) = NAR_BR And narCharCorner(1) = NAR_BL, "shipped: narrator bottom right, pilot bottom left"
NT_Assert narMargin = 4 And narListener = 0, "shipped: margin 4, the listener hidden"
NAR_Config ""
NT_Assert narEnabled = 0, "no ini: off"
NT_Assert narCfgWarn = "" And narCharScale(1) = 1 And narCharCorner(1) = NAR_BR And narMargin = 4 And narListener = 0, "no ini: scale 1, bottom right, margin 4, listener hidden"
narCfgWarn = ""
NT_Assert NAR_ParseWhole%("2", 1, 1, 3, "scale") = 2 And narCfgWarn = "", "scale=2: 2"
NT_Assert NAR_ParseWhole%(" 3 ", 1, 1, 3, "scale") = 3 And narCfgWarn = "", "scale= 3 : 3 (spaces trimmed)"
NT_Assert NAR_ParseWhole%("", 2, 1, 3, "scale") = 2 And narCfgWarn = "", "an empty value: the default, no warning"
NT_Assert NAR_ParseWhole%("1.5", 1, 1, 3, "scale") = 2 And narCfgWarn <> "", "scale=1.5: rounded to 2, with a warning (" + narCfgWarn + ")"
narCfgWarn = ""
NT_Assert NAR_ParseWhole%("2.4", 1, 1, 3, "scale") = 2 And narCfgWarn <> "", "scale=2.4: rounded to 2, with a warning"
narCfgWarn = ""
NT_Assert NAR_ParseWhole%("2.0", 1, 1, 3, "scale") = 2 And narCfgWarn = "", "scale=2.0: 2, no warning"
NT_Assert NAR_ParseWhole%("0", 1, 1, 3, "scale") = 1 And narCfgWarn <> "", "scale=0: clamped to 1, with a warning"
narCfgWarn = ""
NT_Assert NAR_ParseWhole%("7", 1, 1, 3, "scale") = 3 And narCfgWarn <> "", "scale=7: clamped to 3, with a warning"
narCfgWarn = ""
NT_Assert NAR_ParseWhole%("big", 1, 1, 3, "scale") = 1 And narCfgWarn <> "", "scale=big: the default, with a warning"
narCfgWarn = ""
NT_Assert NAR_ParseWhole%("-2", 1, 1, 3, "scale") = 1 And narCfgWarn <> "", "scale=-2: the default, with a warning"
narCfgWarn = ""
NT_Assert NAR_ParseCorner%("Top_Left", NAR_BR, "corner") = NAR_TL And narCfgWarn = "", "corner=Top_Left: top left (any case)"
NT_Assert NAR_ParseCorner%("middle", NAR_BL, "corner") = NAR_BL And narCfgWarn <> "", "corner=middle: the default, with a warning"
NAR_Config NT_Store$("scale=2|corner=top_left|margin=10|listener=show|narrator.corner=bottom_right|pilot.scale=3")
NT_Assert narCfgWarn = "", "a full ini: no warning"
NT_Assert narCharScale(0) = 2 And narCharCorner(0) = NAR_BR, "narrator: the global scale 2, its own corner bottom right"
NT_Assert narCharScale(1) = 3 And narCharCorner(1) = NAR_TL, "pilot: its own scale 3, the global corner top left"
NT_Assert narMargin = 10 And narListener = -1, "margin 10, listener=show"
NAR_Config NT_Store$("enabled=1")
NT_Assert narEnabled = -1 And narCfgWarn = "", "enabled=1: on"
NAR_Config NT_Store$("enabled=0")
NT_Assert narEnabled = 0, "enabled=0: off"
NAR_Config NT_Store$("enabled=yes")
NT_Assert narEnabled = 0, "anything but 1: off"
NAR_Config NT_Store$("margin=1|listener=maybe|pilot.scale=1.5|pilot.corner=left")
NT_Assert narMargin = 2 And narListener = 0 And narCharScale(1) = 2 And narCharCorner(1) = NAR_BR, "bad values: margin 1 -> 2, listener -> hide, pilot.scale 1.5 -> 2, pilot.corner -> the default"
NT_Assert InStr(narCfgWarn, "margin") > 0 And InStr(narCfgWarn, "listener") > 0 And InStr(narCfgWarn, "pilot.scale") > 0 And InStr(narCfgWarn, "pilot.corner") > 0, "each bad value is named in the warning"

Print "--- 6. the slot table ---"
NT_Assert NAR_SlotX%(NAR_BR, 4, 32) = 284 And NAR_SlotY%(NAR_BR, 4, 32) = 204, "bottom right, scale 1: 284,204 (the position before layers)"
NT_Assert NAR_SlotX%(NAR_BL, 4, 32) = 4 And NAR_SlotY%(NAR_BL, 4, 32) = 204, "bottom left, scale 1: 4,204"
NT_Assert NAR_SlotX%(NAR_BR, 4, 64) = 252 And NAR_SlotY%(NAR_BR, 4, 64) = 172, "bottom right, scale 2: 252,172"
NT_Assert NAR_SlotX%(NAR_BL, 4, 64) = 4 And NAR_SlotY%(NAR_BL, 4, 64) = 172, "bottom left, scale 2: 4,172"
NT_Assert NAR_SlotX%(NAR_BR, 4, 96) = 220 And NAR_SlotY%(NAR_BR, 4, 96) = 140, "bottom right, scale 3: 220,140"
NT_Assert NAR_SlotX%(NAR_BL, 4, 96) = 4 And NAR_SlotY%(NAR_BL, 4, 96) = 140, "bottom left, scale 3: 4,140"
NT_Assert NAR_SlotX%(NAR_TR, 4, 32) = 284 And NAR_SlotY%(NAR_TR, 4, 32) = 4 And NAR_SlotX%(NAR_TL, 4, 32) = 4 And NAR_SlotY%(NAR_TL, 4, 32) = 4, "top right 284,4 and top left 4,4"
ntOk = -1
For ntCo = NAR_BR To NAR_TL
    For ntS = 1 To NAR_MAX_SCALE
        For ntV = NAR_MIN_MARGIN To 20 Step 2
            If NAR_SlotX%(ntCo, ntV, 32 * ntS) - NAR_FRAME_PX < 0 Or NAR_SlotY%(ntCo, ntV, 32 * ntS) - NAR_FRAME_PX < 0 Then ntOk = 0
            If NAR_SlotX%(ntCo, ntV, 32 * ntS) + 32 * ntS - 1 + NAR_FRAME_PX > 319 Or NAR_SlotY%(ntCo, ntV, 32 * ntS) + 32 * ntS - 1 + NAR_FRAME_PX > 239 Then ntOk = 0
        Next ntV
    Next ntS
Next ntCo
NT_Assert ntOk, "every corner, scale 1-3 and margin 2-20: the face and its frame stay on screen"
NT_Assert NAR_SlotX%(NAR_BR, 4, 32) - NAR_FRAME_PX > 236 And NAR_SlotX%(NAR_BL, 4, 32) + 31 + NAR_FRAME_PX < 83, "scale 1: both bottom frames clear the fast-forward hint (x 83-236)"
NT_Assert NAR_SlotX%(NAR_BR, 4, 32) > (320 + 31 * 8) \ 2 - 1 And NAR_SlotX%(NAR_BL, 4, 32) + 31 < (320 - 31 * 8) \ 2, "scale 1: a crawl line under 32 chars clears both bottom cells"
NAR_Config NT_Store$("pilot.scale=2|pilot.corner=bottom_left")
NT_Assert NAR_CharX%(0, 32) = 284 And NAR_CharY%(0, 32) = 204 And NAR_CharX%(1, 32) = 4 And NAR_CharY%(1, 32) = 172, "NAR_CharX/Y% use each character's scale and corner"

Print "--- 7. show, fade, tail, hide ---"
NAR_Config ""
NT_Assert narEnabled = 0, "no ini: off"
NT_Assert NAR_Alpha% = 0 And narCtx = NAR_CTX_NONE, "hidden before NAR_Show"
NAR_Step -1
NT_Assert NAR_Alpha% = 0, "speech alone shows nothing without a context"
NAR_Show NAR_CTX_CRAWL
NT_Assert narSpeaker = 0, "NAR_Show: the first character (narrator) speaks"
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
NT_Assert NAR_CharAlpha%(1) = 0, "only the speaker shows"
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

Print "--- 8. speaker switch ---"
NAR_Config NT_Store$("pilot.corner=bottom_left")
NAR_Show NAR_CTX_CRAWL
For ntI = 1 To 30 : NAR_Step -1 : Next ntI
NT_Assert NAR_CharAlpha%(0) = 255 And NAR_CharAlpha%(1) = 0, "narrator speaking: narrator 255, pilot 0"
NAR_Speaker "pilot"
NT_Assert narSpeaker = 1 And NAR_Alpha% = 0, "NAR_Speaker pilot: the pilot speaks, not yet visible"
ntMono = -1 : ntMono2 = -1 : ntPrevA = 255 : ntPrevB = 0 : ntBoth = 0
For ntI = 1 To NAR_FADE
    NAR_Step -1
    ntNar = NAR_CharAlpha%(0) : ntPil = NAR_CharAlpha%(1)
    If ntNar >= ntPrevA Then ntMono = 0
    If ntPil <= ntPrevB Then ntMono2 = 0
    If ntNar > 0 And ntPil > 0 Then ntBoth = ntBoth + 1
    ntPrevA = ntNar : ntPrevB = ntPil
    If ntI = NAR_FADE \ 2 Then NT_Assert ntNar = 127 And ntPil = 127, "half way: both at 127 (a crossfade)"
Next ntI
NT_Assert ntMono And ntMono2 And ntNar = 0 And ntPil = 255, "over" + Str$(NAR_FADE) + " frames the narrator fades out while the pilot fades in"
NT_Assert ntBoth = NAR_FADE - 1, "both show during the crossfade (" + LTrim$(Str$(ntBoth)) + " frames)"
NT_Assert NAR_MouthCell%(-1 And (1 = narSpeaker), SPK_AA, 5) = NAR_OPEN And NAR_MouthCell%(-1 And (0 = narSpeaker), SPK_AA, 7) = NAR_IDLE, "the speaker gets the mouth; the other stays IDLE"
NAR_Speaker "nobody"
NT_Assert narSpeaker = 1, "an unknown id leaves the speaker as it was"
For ntI = 1 To 30 : NAR_Step 0 : Next ntI
NAR_Speaker "narrator"
For ntI = 1 To 3 : NAR_Step 0 : Next ntI
NT_Assert NAR_CharAlpha%(0) = 3 * 255 \ NAR_FADE And NAR_CharAlpha%(1) = (NAR_FADE - 3) * 255 \ NAR_FADE, "a switch in the gap between lines (inside the tail) crossfades too"
NAR_Hide
For ntI = 1 To NAR_FADE : NAR_Step 0 : Next ntI
NT_Assert narCtx = NAR_CTX_NONE And NAR_CharAlpha%(0) = 0 And NAR_CharAlpha%(1) = 0, "NAR_Hide fades every face out, then clears the context"

NAR_Config NT_Store$("listener=show|pilot.corner=bottom_left")
NAR_Show NAR_CTX_CRAWL
For ntI = 1 To 30 : NAR_Step -1 : Next ntI
NAR_Speaker "pilot"
For ntI = 1 To NAR_FADE : NAR_Step -1 : Next ntI
NT_Assert NAR_CharAlpha%(0) = 255 And NAR_CharAlpha%(1) = 255, "listener=show: the narrator (has spoken, other corner) stays while the pilot speaks"
NAR_Speaker "narrator"
For ntI = 1 To NAR_FADE : NAR_Step -1 : Next ntI
NT_Assert NAR_CharAlpha%(0) = 255 And NAR_CharAlpha%(1) = 255, "and switching back keeps both up: a swap in place, only the mouth moves over"
NAR_Show NAR_CTX_CRAWL
NT_Assert narSpeaker = 0 And narCharSeen(1) = 0, "NAR_Show resets the speaker and who has spoken"
For ntI = 1 To 30 : NAR_Step -1 : Next ntI
NT_Assert NAR_CharAlpha%(1) = 0, "listener=show: a character that hasn't spoken yet stays hidden"
For ntI = 1 To NAR_TAIL + NAR_FADE : NAR_Step 0 : Next ntI
NT_Assert NAR_CharAlpha%(0) = 0, "listener=show: everyone fades with the tail when the voice stops"

NAR_Config NT_Store$("listener=show")
NAR_Show NAR_CTX_CRAWL
For ntI = 1 To 30 : NAR_Step -1 : Next ntI
NAR_Speaker "pilot"
ntSame = -1
For ntI = 1 To NAR_FADE
    NAR_Step -1
    If NAR_CharAlpha%(0) + NAR_CharAlpha%(1) < 254 Or NAR_CharAlpha%(0) + NAR_CharAlpha%(1) > 255 Then ntSame = 0
Next ntI
NT_Assert NAR_CharAlpha%(0) = 0 And NAR_CharAlpha%(1) = 255, "listener=show, both bottom right: the listener hides (one face per corner)"
NT_Assert ntSame, "same corner: a crossfade in place, the two alphas summing to about 255 each frame"

Print "--- 9. SPK_CurPhone% ---"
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

Print ""
Print "=== " + LTrim$(Str$(ntPassed + ntFailed)) + " tests: " + LTrim$(Str$(ntPassed)) + " passed, " + LTrim$(Str$(ntFailed)) + " failed ==="
If ntFailed > 0 Then System 1 Else System 0
