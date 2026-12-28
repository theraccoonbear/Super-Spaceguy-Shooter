' cantina_mouth_test.bas -- the cantina singer's mouth (src/state/cantinamouth.bas, #613)
'
' The real speech, narrator table, lines and settings:
'   1. the shipped strip and settings load; a missing, unreadable, wrong-sized or short strip falls back
'      to the built-in mouths; bad settings are clamped
'   2. the mouth for silence, closed, open and round sounds, and over a whole line
'   3. it rests while the cook speaks, for a line that is not his, in a pause, and after the line
'   4. the cell is drawn at its place on the sprite
'
' Build: ./tools/buildqb tests/cantina_mouth_test.bas
' Run:   builds/cantina_mouth_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/gigs.ini':'CFGGIGS'
$EMBED:'assets/gametext.txt':'GAMETEXT'
$EMBED:'assets/gamevalues.ini':'GAMEVALUES'
$EMBED:'assets/speech_dict.txt':'SPEECHDICT'
$EMBED:'assets/config/speech_formants.ini':'SPKFORMANTS'
$EMBED:'assets/config/narrator.ini':'CFGNARRATOR'
$EMBED:'assets/cantina/leader_mouth.png':'CANLEADERMOUTH'
$EMBED:'assets/narrators/narrator/base.png':'NARNARRATORBASE'
$EMBED:'assets/narrators/narrator/eyes.png':'NARNARRATOREYES'
$EMBED:'assets/narrators/narrator/mouth.png':'NARNARRATORMOUTH'
$EMBED:'assets/narrators/narrator/overlay.png':'NARNARRATOROVERLAY'
$EMBED:'assets/narrators/pilot/base.png':'NARPILOTBASE'
$EMBED:'assets/narrators/pilot/eyes.png':'NARPILOTEYES'
$EMBED:'assets/narrators/pilot/mouth.png':'NARPILOTMOUTH'

Dim Shared cmLog As String
Sub DBG_Print (cmDbg As String) : cmLog = cmLog + cmDbg : End Sub
Function UI_LoadArt& (cmArt As String) : UI_LoadArt& = _LoadImage(cmArt, 32, "memory") : End Function
Sub UI_PanelFade (cmX1 As Integer, cmY1 As Integer, cmX2 As Integer, cmY2 As Integer, cmA As Integer) : End Sub

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/sys/inputscript.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/sys/gametext.bas'
'$INCLUDE:'../src/sys/menunav.bas'
'$INCLUDE:'../src/state/pauselogic.bas'
'$INCLUDE:'../src/2d/backdrop.bas'
'$INCLUDE:'../src/gameplay/giglogic.bas'
'$INCLUDE:'../src/gameplay/dishlogic.bas'
'$INCLUDE:'../src/state/cantinalogic.bas'
'$INCLUDE:'../src/2d/narratorlogic.bas'
'$INCLUDE:'../src/2d/narrator.bas'
'$INCLUDE:'../src/state/cantinamouth.bas'

Dim Shared cmPassed As Integer, cmFailed As Integer

Sub CM_Assert (cmaCond As Integer, cmaName As String)
    If cmaCond Then
        Print "PASS  " + cmaName
        cmPassed = cmPassed + 1
    Else
        Print "FAIL  " + cmaName
        cmFailed = cmFailed + 1
    End If
End Sub

Function CM_Ini$ (cmiCell As Integer, cmiX As Integer, cmiY As Integer)
    CM_Ini$ = CFG_Parse$("leader_mouth_cell=" + LTrim$(Str$(cmiCell)) + Chr$(10) + "leader_mouth_x=" + LTrim$(Str$(cmiX)) + Chr$(10) + "leader_mouth_y=" + LTrim$(Str$(cmiY)) + Chr$(10))
End Function

' The leader, first sound cmmPh of a line of ARPAbet sounds: his mouth cell.
Function CM_Sound% (cmmPh As String)
    canSaySet = CAN_SAY_LEADER : canSayKey = "cantina_leader1"
    SPK_SayPhones cmmPh
    canVoiceN = spkPhoneCount
    CM_Sound% = CAN_LeaderMouth%
End Function

Sub CM_Fallback (cmfData As String, cmfStore As String, cmfWhy As String, cmfName As String)
    cmLog = ""
    CAN_LoadMouth cmfData, cmfStore
    CM_Assert canMouthN = NAR_MIN_CELLS And canMouthImg < -1 And InStr(cmLog, cmfWhy) > 0 And InStr(cmLog, "built-in mouths") > 0, cmfName + ": built-in mouths, and a warning"
    CM_Assert _Width(canMouthImg) = canMouthPx * NAR_MIN_CELLS And _Height(canMouthImg) = canMouthPx, "  the strip fits the settings"
End Sub

Print "=== cantina_mouth_test ==="
Print ""
Dim cmI As Integer, cmJ As Integer, cmN As Integer, cmBad As Integer, cmOther As Integer, cmLast As Integer
Dim cmSeen(0 To NAR_MAX_CELLS) As Integer
Dim cmImg As Long, cmWant As _Unsigned Long
GTEXT_LoadVars _Embedded$("GAMEVALUES")
GTEXT_Load _Embedded$("GAMETEXT")
cfgGigs = CFG_Parse$(_Embedded$("CFGGIGS"))
SPK_Init

Print "--- the strip ---"
cmLog = ""
CAN_LoadMouth _Embedded$("CANLEADERMOUTH"), cfgGigs
CM_Assert cmLog = "", "the shipped strip fits the shipped settings " + cmLog
CM_Assert canMouthN >= NAR_MIN_CELLS And _Height(canMouthImg) = canMouthPx, "it has the required cells:" + Str$(canMouthN)
CM_Fallback "", CM_Ini$(12, 18, 20), "missing", "no file"
CM_Fallback "not a picture", CM_Ini$(12, 18, 20), "missing", "a file that is no image"
CM_Fallback _Embedded$("NARNARRATORMOUTH"), CM_Ini$(12, 18, 20), "32 px tall", "a 32 px strip for 12 px cells"
CM_Fallback _Embedded$("NARNARRATOREYES"), CM_Ini$(32, 8, 8), "found 3", "a strip of 3 cells"
cmLog = ""
CAN_LoadMouth _Embedded$("NARNARRATORMOUTH"), CM_Ini$(32, 8, 9)
CM_Assert cmLog = "" And canMouthN = 7 And canMouthPx = 32 And canMouthX = 8 And canMouthY = 9, "the same strip loads with 32 px cells in the settings, all 7 cells"
CM_Assert CM_Sound%("F AA1") = NAR_FV And CM_Sound%("L AA1") = NAR_L, "with 7 cells F and L have their own mouths"
cmLog = ""
CAN_LoadMouth "", CM_Ini$(99, 40, 60)
CM_Assert canMouthPx = CAN_MEMBER_W And canMouthX = 0 And canMouthY = CAN_MEMBER_H - CAN_MEMBER_W And InStr(cmLog, "leader_mouth_cell") > 0, "settings that leave the sprite are clamped, with a warning"
CAN_LoadMouth "", CFG_Parse$("")
CM_Assert canMouthPx = CAN_MOUTH_CELL And canMouthX = CAN_MOUTH_X And canMouthY = CAN_MOUTH_Y, "no settings: the defaults"

Print "--- sounds ---"
CM_Assert CM_Sound%("M AA1") = NAR_CLOSED And CM_Sound%("B AA1") = NAR_CLOSED, "M B: closed"
CM_Assert CM_Sound%("AA1 M") = NAR_OPEN And CM_Sound%("EH1 M") = NAR_OPEN, "AA EH: open"
CM_Assert CM_Sound%("OW1 M") = NAR_ROUND And CM_Sound%("W AA1") = NAR_ROUND, "OW W: round"
CM_Assert CM_Sound%("S AA1") = NAR_NARROW And CM_Sound%("F AA1") = NAR_NARROW And CM_Sound%("L AA1") = NAR_NARROW, "S: narrow; F and L too on 5 cells"
CAN_Say CAN_SAY_LEADER
CAN_Speak
CM_Assert SPK_IsPlaying% <> 0, "his line plays: " + CAN_SayText$
Do While SPK_IsPlaying% And cmN < 3000
    cmI = CAN_LeaderMouth%
    If cmI <> NAR_MouthOf%(SPK_CurPhone%, canMouthN) Then cmBad = cmBad + 1
    cmSeen(cmI) = cmSeen(cmI) + 1
    cmLast = cmI
    SPK_Tick
    cmN = cmN + 1
Loop
Print "      frames:" + Str$(cmN) + "  closed" + Str$(cmSeen(NAR_CLOSED)) + "  narrow" + Str$(cmSeen(NAR_NARROW)) + "  open" + Str$(cmSeen(NAR_OPEN)) + "  round" + Str$(cmSeen(NAR_ROUND))
CM_Assert cmBad = 0 And cmN < 3000, "every frame of it shows the mouth of the sound being spoken"
CM_Assert cmSeen(NAR_CLOSED) > 0 And cmSeen(NAR_NARROW) > 0 And cmSeen(NAR_OPEN) > 0 And cmSeen(NAR_ROUND) > 0 And cmSeen(NAR_IDLE) = 0, "with all four speaking mouths"
CM_Assert cmLast = NAR_CLOSED And CAN_LeaderMouth% = NAR_IDLE, "it closes at the end and rests, though the line stays on the panel (no audio is running here)"

Print "--- not speaking ---"
CM_Assert CM_Sound%("AA1 M") = NAR_OPEN, "an open mouth"
spkHold = -1
CM_Assert CAN_LeaderMouth% = NAR_IDLE, "  rests while the menu holds the speech"
spkHold = 0
CM_Assert CAN_LeaderMouth% = NAR_OPEN, "  and carries on after it"
CAN_Speak
SPK_Say GTEXT_Get$("speech_title")
For cmI = 1 To 60
    If CAN_LeaderMouth% <> NAR_IDLE Then cmOther = cmOther + 1
    SPK_Tick
Next cmI
CM_Assert SPK_IsPlaying% <> 0 And cmOther = 0, "the Settings sample line leaves his mouth at rest"
cmOther = 0 : cmN = 0
For cmI = CAN_SAY_COOK To CAN_SAY_QUIT
    CAN_Say cmI
    CAN_Speak
    Do While SPK_IsPlaying% And cmN < 9000
        If CAN_LeaderMouth% <> NAR_IDLE Then cmOther = cmOther + 1
        SPK_Tick
        cmN = cmN + 1
    Loop
Next cmI
CM_Assert cmN > 60 And cmN < 9000 And cmOther = 0, "so do the cook's lines"
CAN_Say CAN_SAY_LEADER
CAN_Speak
CAN_Hush
CAN_Speak
CM_Assert CAN_LeaderMouth% = NAR_IDLE, "walking away cuts the line and rests the mouth"

Print "--- drawing ---"
CAN_LoadMouth "", CM_Ini$(16, 10, 30)
cmImg = _NewImage(80, 100, 32)
cmBad = 0
CM_Assert CM_Sound%("AA1 M") = NAR_OPEN, "an open mouth"
_Dest cmImg : Cls , _RGB32(1, 2, 3) : _Dest _Console
CAN_DrawMouth cmImg, 20, 5
For cmJ = 0 To 99
    For cmI = 0 To 79
        cmWant = _RGB32(1, 2, 3)
        If cmI >= 30 And cmI < 46 And cmJ >= 35 And cmJ < 51 Then
            _Source canMouthImg
            If _Alpha32(Point(cmI - 30 + NAR_OPEN * 16, cmJ - 35)) > 0 Then cmWant = Point(cmI - 30 + NAR_OPEN * 16, cmJ - 35)
        End If
        _Source cmImg
        If Point(cmI, cmJ) <> cmWant Then cmBad = cmBad + 1
    Next cmI
Next cmJ
_Source cmImg
CM_Assert Point(38, 43) = _RGB32(120, 20, 40), "the open cell is at sprite + leader_mouth_x, leader_mouth_y"
CM_Assert cmBad = 0, "and its clear pixels leave what is under it"

Print ""
Print "=== " + LTrim$(Str$(cmPassed + cmFailed)) + " tests: " + LTrim$(Str$(cmPassed)) + " passed, " + LTrim$(Str$(cmFailed)) + " failed ==="
If cmFailed > 0 Then System 1
System 0
