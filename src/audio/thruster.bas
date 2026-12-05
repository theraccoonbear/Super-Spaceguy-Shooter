' thruster.bas -- the player's engine sound: thrust demand and --thruster-dev (#402)
'
' The voice itself (hum, body timbres, smoothing) lives in snd.bas (SND_ThrusterFrame,
' SND_RumbleNext!) so the mixer tests need nothing from the game. This file feeds it; the
' tunables, their steps and assets/config/thruster.ini in and out are in thruster_ini.bas:
'   THR_Update     once per frame of play: the thrust demand from the ship's speed and how fast
'                  that speed is changing, handed to SND_ThrusterFrame
'   THR_DevFrame / THR_DevDraw   --thruster-dev: cursor and nudge keys, reload, save, on-screen readout
'
' --thruster-dev keys (in play), the cursor and nudge keys repeat while held:
'   [ / ]   move the > cursor up / down the rows       , / .   nudge the selected row down / up
'   \       re-read assets/config/thruster.ini from disk (drops unsaved changes)
'   /       write the live values into that file, keeping its comments and other keys
'   A * marks a row changed since the last save or reload. DM is the demand and has no key.
'
' Local variable prefix: thr*

Const THR_DEV_FILE = "assets/config/thruster.ini"
Const THR_NOTE_FRAMES = 240
Const THR_DEV_TOP = 24
Const THR_REPEAT_DELAY = 20
Const THR_REPEAT_EVERY = 3
Const THR_KEYS = 4

Dim Shared cfgThruster As String
Dim Shared thrPrevVY As Single, thrPrevVZ As Single
Dim Shared thrHeld(0 To 5) As Integer
Dim Shared thrMsg As String, thrMsgAt As Long
Dim Shared thrRaw As Single
Dim Shared thrSel As Integer
Dim Shared thrBase(0 To THR_ROWS - 1) As Single
Dim Shared thrBaseSet As Integer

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

' The live values become the baseline the * marks compare against.
Sub THR_DevMark
    Dim thmI As Integer
    For thmI = 0 To THR_ROWS - 1
        thrBase(thmI) = THR_Get!(thmI)
    Next thmI
    thrBaseSet = -1
End Sub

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
        THR_DevMark
        THR_DevNote "reloaded " + thrPath
    End If
End Sub

Sub THR_DevSave
    Dim thsPath As String
    thsPath = THR_DevPath$
    If thsPath = "" Then
        THR_DevNote "/: " + THR_DEV_FILE + " not found (launch from the repository folder)"
    Else
        _WriteFile thsPath, THR_IniRewrite$(_ReadFile$(thsPath))
        THR_DevMark
        THR_DevNote "saved " + thsPath
    End If
End Sub

' Once per frame of play.
Sub THR_DevFrame
    Dim thfI As Integer, thfCode As Integer, thfFire As Integer
    If cliThrusterDev = 0 Then Exit Sub
    If thrBaseSet = 0 Then THR_DevMark
    For thfI = 0 To THR_KEYS + 1
        Select Case thfI
        Case 0: thfCode = 91
        Case 1: thfCode = 93
        Case 2: thfCode = 44
        Case 3: thfCode = 46
        Case 4: thfCode = 92
        Case 5: thfCode = 47
        End Select
        thfFire = 0
        If KEY_Down%(thfCode) Then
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
            Case 2: THR_Nudge thrSel, -1
            Case 3: THR_Nudge thrSel, 1
            Case 4: THR_DevReload
            Case 5: THR_DevSave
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

Sub THR_DevLine (thlRow As Integer, thlTxt As String)
    Dim thlY As Long
    thlY = THR_DEV_TOP + thlRow * FONT_CHAR_H
    Line (0, thlY)-(Len(thlTxt) * FONT_CHAR_W + 1, thlY + FONT_CHAR_H - 1), _RGBA(0, 0, 0, 200), BF
    FONT_PrintAlpha fontPalette(14), backBuffer, thlTxt, 1, thlY, 255
End Sub

Sub THR_DevDraw
    Dim thdI As Integer, thdLine As String, thdTxt As String, thdN As Integer, thdW As Integer
    If cliThrusterDev = 0 Then Exit Sub
    _Dest backBuffer
    THR_DevLine 0, "   DM " + THR_F$(thrDemand, 2)
    For thdI = 0 To THR_ROWS - 1
        thdLine = "  "
        If thdI = thrSel Then Mid$(thdLine, 1, 1) = ">"
        If THR_Get!(thdI) <> thrBase(thdI) Then Mid$(thdLine, 2, 1) = "*"
        thdLine = thdLine + THR_RowLabel$(thdI) + " " + THR_ValueText$(thdI)
        THR_DevLine 1 + thdI, thdLine
    Next thdI
    THR_DevLine THR_ROWS + 1, "[ ] row  , . nudge  / save  \ reload"
    If Len(thrMsg) > 0 And gameFrame - thrMsgAt < THR_NOTE_FRAMES Then
        thdW = (scrW \ FONT_CHAR_W) - 2
        thdTxt = thrMsg
        thdN = 0
        Do While Len(thdTxt) > 0 And thdN < 4
            UI_Text 10, Left$(thdTxt, thdW), 1, THR_DEV_TOP + (THR_ROWS + 2 + thdN) * FONT_CHAR_H, 255
            thdTxt = Mid$(thdTxt, thdW + 1)
            thdN = thdN + 1
        Loop
    End If
End Sub
