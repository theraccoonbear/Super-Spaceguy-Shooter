' thruster.bas -- the player's engine sound: thrust demand and --thruster-dev (#402)
'
' The voice itself (hum, body timbres, smoothing) lives in snd.bas (SND_ThrusterFrame,
' SND_RumbleNext!) so the mixer tests need nothing from the game. This file feeds it; the
' tunables, their steps, the A/B and assets/config/thruster.ini in and out are in thruster_ini.bas:
'   THR_Update     once per frame of play: the thrust demand from the ship's speed and how fast
'                  that speed is changing, handed to SND_ThrusterFrame
'   THR_DevFrame / THR_DevDraw   --thruster-dev: keys, on-screen readout and legend
'
' --thruster-dev keys (in play), the cursor and nudge keys repeat while held:
'   [ / ]   move the > cursor up / down the rows       , / .   nudge the selected row down / up
'   V       A/B: switch the live sound between the CANDIDATE (the tweaks) and the SAVED set (as
'           last loaded from or saved to thruster.ini); neither is lost. A nudge while SAVED is
'           playing switches back to the CANDIDATE first, then nudges it
'   F1      the key to the knobs (full names and what each does), page 1, page 2, off
'   \       re-read assets/config/thruster.ini from disk (drops unsaved changes; both sets become it)
'   /       write the CANDIDATE into that file, keeping its comments and other keys; it becomes SAVED
'   A * marks a row where the CANDIDATE differs from SAVED. DM is the demand and has no key.
' The readout uses the 8x8 font so every row, the selected row's name and use, and the keys fit
' the 320x240 screen. V and F1 are free in play and in --speech-dev.
'
' Local variable prefix: thr*

Const THR_DEV_FILE = "assets/config/thruster.ini"
Const THR_NOTE_FRAMES = 240
Const THR_DEV_TOP = 24
Const THR_REPEAT_DELAY = 20
Const THR_REPEAT_EVERY = 3
Const THR_KEYS = 4             ' the first THR_KEYS keys repeat while held
Const THR_KEY_N = 8
Const THR_KEY_AB = 86          ' V, either case
Const THR_KEY_LEGEND = 15104   ' F1
Const THR_LH = 8               ' readout line height (the 8x8 font)
Const THR_LEGEND_PER = 8
Const THR_LEGEND_PAGES = 2

Dim Shared cfgThruster As String
Dim Shared thrPrevVY As Single, thrPrevVZ As Single
Dim Shared thrHeld(0 To THR_KEY_N - 1) As Integer
Dim Shared thrMsg As String, thrMsgAt As Long
Dim Shared thrRaw As Single
Dim Shared thrSel As Integer
Dim Shared thrLegend As Integer   ' 0 off, else the legend page shown

' The frame's raw thrust demand (0..1) for a ship moving at (thdVY, thdVZ) that changed by
' (thdDY, thdDZ) since the last frame, and whether that change is a sudden direction change.
' Speed and change are measured against the top speed and the most one frame can change it
' (PLAYER_ACCEL of a full reversal's 2x), so a start from rest reads 1 and a reversal 2.
Function THR_RawDemand! (thdVY As Single, thdDY As Single, thdVZ As Single, thdDZ As Single, thdMax As Single, thdChange As Single)
    Dim thdSpd As Single, thdAcc As Single, thdRaw As Single
    If thdMax < 0.0001 Then thdMax = 0.0001
    thdSpd = Sqr(thdVY * thdVY + thdVZ * thdVZ) / thdMax
    If thdSpd > 1 Then thdSpd = 1
    thdAcc = Sqr(thdDY * thdDY + thdDZ * thdDZ) / (thdMax * PLAYER_ACCEL)
    thdChange = thdAcc
    If thdAcc > 1 Then thdAcc = 1
    thdRaw = thrSpeedW * thdSpd + thrAccelW * thdAcc
    If thdRaw > 1 Then thdRaw = 1
    If thdRaw < 0 Then thdRaw = 0
    THR_RawDemand! = thdRaw
End Function

' Once per frame of play, after PLAYER_Update, before the audio fill.
Sub THR_Update
    Dim thuChange As Single, thuRaw As Single
    thuRaw = THR_RawDemand!(playerVY, playerVY - thrPrevVY, playerVZ, playerVZ - thrPrevVZ, shipMaxVel, thuChange)
    thrPrevVY = playerVY : thrPrevVZ = playerVZ
    If fuelStranded Then thuRaw = 0 : thuChange = 0
    thrRaw = thuRaw
    SND_ThrusterFrame thuRaw
End Sub

' --- --thruster-dev ---

Function THR_DevPath$ ()
    Dim thpA As String
    thpA = _StartDir$ + "/" + THR_DEV_FILE
    If _FileExists(thpA) Then THR_DevPath$ = thpA : Exit Function
    thpA = _Cwd$ + "/../" + THR_DEV_FILE
    If _FileExists(thpA) Then THR_DevPath$ = thpA : Exit Function
    THR_DevPath$ = ""
End Function

Sub THR_DevNote (thnMsg As String)
    thrMsg = thnMsg
    thrMsgAt = gameFrame
End Sub

Sub THR_DevReload
    Dim thrPath As String
    thrPath = THR_DevPath$
    If thrPath = "" Then
        THR_DevNote "\: " + THR_DEV_FILE + " not found (launch from the repository folder)"
    Else
        THR_Load CFG_Parse$(_ReadFile$(thrPath))
        THR_ABMark
        THR_DevNote "reloaded " + thrPath
    End If
End Sub

' Saves the candidate: with the saved set playing it switches back to the candidate first.
Sub THR_DevSave
    Dim thsPath As String
    thsPath = THR_DevPath$
    If thsPath = "" Then
        THR_DevNote "/: " + THR_DEV_FILE + " not found (launch from the repository folder)"
    Else
        _WriteFile thsPath, THR_ABSaveText$(_ReadFile$(thsPath))
        THR_ABMark
        THR_DevNote "saved " + thsPath
    End If
End Sub

Sub THR_DevNudge (thnDir As Integer)
    If THR_ABNudge%(thrSel, thnDir) Then THR_DevNote "nudge: back to CANDIDATE first"
End Sub

' Once per frame of play.
Sub THR_DevFrame
    Dim thfI As Integer, thfDown As Integer, thfFire As Integer
    If cliThrusterDev = 0 Then Exit Sub
    If thrABSet = 0 Then THR_ABMark
    For thfI = 0 To THR_KEY_N - 1
        Select Case thfI
        Case 0: thfDown = KEY_Down%(91)
        Case 1: thfDown = KEY_Down%(93)
        Case 2: thfDown = KEY_Down%(44)
        Case 3: thfDown = KEY_Down%(46)
        Case 4: thfDown = KEY_Down%(92)
        Case 5: thfDown = KEY_Down%(47)
        Case 6: thfDown = KEY_Down%(THR_KEY_AB) Or KEY_Down%(THR_KEY_AB + 32)
        Case 7: thfDown = KEY_Down%(THR_KEY_LEGEND)
        End Select
        thfFire = 0
        If thfDown Then
            thrHeld(thfI) = thrHeld(thfI) + 1
            If thrHeld(thfI) = 1 Then thfFire = -1
            If thfI < THR_KEYS And thrHeld(thfI) > THR_REPEAT_DELAY And (thrHeld(thfI) - THR_REPEAT_DELAY) Mod THR_REPEAT_EVERY = 0 Then thfFire = -1
        Else
            thrHeld(thfI) = 0
        End If
        If thfFire Then
            Select Case thfI
            Case 0: thrSel = (thrSel + THR_ROWS - 1) Mod THR_ROWS
            Case 1: thrSel = (thrSel + 1) Mod THR_ROWS
            Case 2: THR_DevNudge -1
            Case 3: THR_DevNudge 1
            Case 4: THR_DevReload
            Case 5: THR_DevSave
            Case 6: THR_ABToggle
            Case 7: thrLegend = (thrLegend + 1) Mod (THR_LEGEND_PAGES + 1)
            End Select
        End If
    Next thfI
End Sub

Function THR_F$ (thfV As Single, thfPlaces As Integer)
    Dim thfS As String
    thfS = LTrim$(Str$(Int(thfV * 10 ^ thfPlaces + 0.5) / 10 ^ thfPlaces))
    If Left$(thfS, 1) = "." Then thfS = "0" + thfS
    THR_F$ = thfS
End Function

' One line of the readout, on a dark backing, line thlRow below THR_DEV_TOP.
Sub THR_DevLine (thlRow As Integer, thlTxt As String, thlCol As _Unsigned Long)
    Dim thlY As Long
    thlY = THR_DEV_TOP + thlRow * THR_LH
    Line (0, thlY)-(Len(thlTxt) * 8 + 2, thlY + THR_LH - 1), _RGBA(0, 0, 0, 200), BF
    Color thlCol
    _PrintString (1, thlY), thlTxt
End Sub

Function THR_ABName$
    If thrAB Then THR_ABName$ = "SAVED" Else THR_ABName$ = "CANDIDATE"
End Function

Function THR_ABColor~&
    If thrAB Then THR_ABColor~& = _RGB32(110, 220, 255) Else THR_ABColor~& = _RGB32(255, 200, 80)
End Function

' The legend: a full-screen key to the knobs, THR_LEGEND_PER to a page.
Sub THR_DevLegend
    Dim thgE As Integer, thgRow As Integer, thgY As Long, thgLbl As String, thgHead As String
    Line (0, 0)-(scrW - 1, scrH - 1), _RGBA(0, 0, 12, 230), BF
    thgHead = "KNOB KEY  page" + Str$(thrLegend) + " of" + Str$(THR_LEGEND_PAGES) + "  F1: "
    If thrLegend < THR_LEGEND_PAGES Then thgHead = thgHead + "next" Else thgHead = thgHead + "close"
    Color _RGB32(255, 255, 255)
    _PrintString (4, 4), thgHead
    For thgE = (thrLegend - 1) * THR_LEGEND_PER To thrLegend * THR_LEGEND_PER - 1
        If thgE > THR_ROWS Then Exit For
        thgRow = thgE - 1
        If thgRow < 0 Then thgLbl = "DM" Else thgLbl = THR_RowLabel$(thgRow)
        thgY = 20 + (thgE - (thrLegend - 1) * THR_LEGEND_PER) * 25
        Color _RGB32(255, 230, 120)
        _PrintString (4, thgY), Left$(thgLbl + Space$(8), 8) + THR_RowName$(thgRow)
        Color _RGB32(200, 200, 200)
        _PrintString (4, thgY + 10), "  " + THR_RowHelp$(thgRow)
    Next thgE
    Color THR_ABColor~&
    _PrintString (4, scrH - 12), "playing: " + THR_ABName$ + "   V: A/B"
End Sub

Sub THR_DevDraw
    Dim thdI As Integer, thdLine As String, thdTxt As String, thdN As Integer, thdW As Integer
    Dim thdFont As Long, thdMode As Integer, thdFg As _Unsigned Long, thdBg As _Unsigned Long
    If cliThrusterDev = 0 Then Exit Sub
    _Dest backBuffer
    thdFont = _Font(backBuffer) : thdMode = _PrintMode(backBuffer)
    thdFg = _DefaultColor(backBuffer) : thdBg = _BackgroundColor(backBuffer)
    _Font 8
    _PrintMode _KeepBackground
    If thrLegend > 0 Then
        THR_DevLegend
    Else
        If thrAB Then thdTxt = "SAVED  (thruster.ini)" Else thdTxt = "CANDIDATE  (your tweaks)"
        THR_DevLine 0, "A/B: " + thdTxt, THR_ABColor~&
        THR_DevLine 1, "   DM " + THR_F$(thrDemand, 2), _RGB32(255, 230, 120)
        For thdI = 0 To THR_ROWS - 1
            thdLine = "  "
            If thdI = thrSel Then Mid$(thdLine, 1, 1) = ">"
            If THR_RowChanged%(thdI) Then Mid$(thdLine, 2, 1) = "*"
            thdLine = thdLine + THR_RowLabel$(thdI) + " " + THR_ValueText$(thdI)
            THR_DevLine 2 + thdI, thdLine, _RGB32(255, 230, 120)
        Next thdI
        THR_DevLine THR_ROWS + 2, THR_RowLabel$(thrSel) + ": " + THR_RowName$(thrSel), _RGB32(255, 255, 255)
        THR_DevLine THR_ROWS + 3, "  " + THR_RowHelp$(thrSel), _RGB32(200, 200, 200)
        THR_DevLine THR_ROWS + 4, "[ ] row  , . nudge  / save  \ reload", _RGB32(160, 160, 160)
        THR_DevLine THR_ROWS + 5, "V A/B  F1 key to the knobs", _RGB32(160, 160, 160)
        If Len(thrMsg) > 0 And gameFrame - thrMsgAt < THR_NOTE_FRAMES Then
            thdW = (scrW \ 8) - 1
            thdTxt = thrMsg
            thdN = 0
            Do While Len(thdTxt) > 0 And thdN < 3
                THR_DevLine THR_ROWS + 6 + thdN, Left$(thdTxt, thdW), _RGB32(255, 255, 255)
                thdTxt = Mid$(thdTxt, thdW + 1)
                thdN = thdN + 1
            Loop
        End If
    End If
    Select Case thdMode
    Case 1: _PrintMode _KeepBackground
    Case 2: _PrintMode _OnlyBackground
    Case Else: _PrintMode _FillBackground
    End Select
    Color thdFg, thdBg
    _Font thdFont
End Sub
