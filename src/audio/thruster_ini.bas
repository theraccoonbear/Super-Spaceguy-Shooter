' thruster_ini.bas -- the thruster tunables as a row table, and assets/config/thruster.ini in and out (#402)
'
' No game state: thruster.bas (the game) and tests/thruster_test.bas both include this, after
' config.bas and snd.bas (the thr* values live there).
'   THR_Load          set every thr* value from a parsed thruster.ini (CFG_Parse$ store)
'   THR_Get! / THR_Nudge / THR_ValueText$   one tunable by row number 0..THR_ROWS-1
'   THR_IniRewrite$   thruster.ini text with the live values written in, everything else kept
'   THR_RowName$ / THR_RowHelp$   a row's full name and what it does, for the readout and legend
'   THR_ABMark / THR_ABToggle / THR_ABNudge%   the --thruster-dev A/B between the CANDIDATE (the
'                     tweaks) and the SAVED set (as last loaded from or saved to thruster.ini)
'
' Local variable prefix: thr*

Const THR_ROWS = 15
Const THR_ROW_TIMBRE = 7
Const THR_HELP_MAX = 36

Dim Shared thrSaved(0 To THR_ROWS - 1) As Single
Dim Shared thrCand(0 To THR_ROWS - 1) As Single
Dim Shared thrAB As Integer      ' 0 the candidate is playing, -1 the saved set
Dim Shared thrABSet As Integer   ' THR_ABMark has run

Sub THR_Num (thnStore As String, thnKey As String, thnV As Single)
    Dim thnS As String
    thnS = CFG_Get$(thnStore, thnKey)
    If thnS <> "" Then thnV = Val(thnS)
End Sub

' Set every thr* value from a parsed thruster.ini; a missing key keeps its current value.
Sub THR_Load (thlStore As String)
    Dim thlT As String
    THR_Num thlStore, "attack_ms", thrAttackMs
    THR_Num thlStore, "release_ms", thrReleaseMs
    THR_Num thlStore, "speed_weight", thrSpeedW
    THR_Num thlStore, "accel_weight", thrAccelW
    THR_Num thlStore, "hum_pitch_min", thrHumPitchMin
    THR_Num thlStore, "hum_pitch_max", thrHumPitchMax
    THR_Num thlStore, "hum_amp_idle", thrHumAmpIdle
    THR_Num thlStore, "hum_amp_max", thrHumAmpMax
    THR_Num thlStore, "rumble_level", thrRumbleLevel
    THR_Num thlStore, "rumble_idle", thrRumbleIdle
    THR_Num thlStore, "cutoff_min", thrCutMin
    THR_Num thlStore, "cutoff_max", thrCutMax
    THR_Num thlStore, "speech_duck", thrDuck
    THR_Num thlStore, "smooth_ms", thrSmoothMs
    thlT = LCase$(CFG_Get$(thlStore, "timbre"))
    If thlT = "brn" Then SND_ThrusterTimbre 0
    If thlT = "jet" Then SND_ThrusterTimbre 1
    If thlT = "saw" Then SND_ThrusterTimbre 2
End Sub

Function THR_Clamp! (thcV As Single, thcLo As Single, thcHi As Single)
    If thcV < thcLo Then thcV = thcLo
    If thcV > thcHi Then thcV = thcHi
    THR_Clamp! = thcV
End Function

Function THR_Round! (thdV As Single, thdPlaces As Integer)
    Dim thdM As Double
    thdM = 10 ^ thdPlaces
    THR_Round! = CSng(Int(CDbl(thdV) * thdM + 0.5) / thdM)
End Function

' The ini key of a row, in readout order: the body level, both ends of the filter cutoff and
' of the hum pitch, the smoothing times, the timbre, then the rest.
Function THR_RowKey$ (thkRow As Integer)
    Select Case thkRow
    Case 0: THR_RowKey$ = "rumble_level"
    Case 1: THR_RowKey$ = "cutoff_min"
    Case 2: THR_RowKey$ = "cutoff_max"
    Case 3: THR_RowKey$ = "hum_pitch_min"
    Case 4: THR_RowKey$ = "hum_pitch_max"
    Case 5: THR_RowKey$ = "attack_ms"
    Case 6: THR_RowKey$ = "release_ms"
    Case 7: THR_RowKey$ = "timbre"
    Case 8: THR_RowKey$ = "speed_weight"
    Case 9: THR_RowKey$ = "accel_weight"
    Case 10: THR_RowKey$ = "rumble_idle"
    Case 11: THR_RowKey$ = "hum_amp_idle"
    Case 12: THR_RowKey$ = "hum_amp_max"
    Case 13: THR_RowKey$ = "speech_duck"
    Case 14: THR_RowKey$ = "smooth_ms"
    End Select
End Function

Function THR_RowLabel$ (thbRow As Integer)
    Select Case thbRow
    Case 0: THR_RowLabel$ = "RL"
    Case 1: THR_RowLabel$ = "CO min"
    Case 2: THR_RowLabel$ = "CO max"
    Case 3: THR_RowLabel$ = "HP min"
    Case 4: THR_RowLabel$ = "HP max"
    Case 5: THR_RowLabel$ = "AT"
    Case 6: THR_RowLabel$ = "RE"
    Case 7: THR_RowLabel$ = "TB"
    Case 8: THR_RowLabel$ = "SW"
    Case 9: THR_RowLabel$ = "AW"
    Case 10: THR_RowLabel$ = "RI"
    Case 11: THR_RowLabel$ = "HI"
    Case 12: THR_RowLabel$ = "HM"
    Case 13: THR_RowLabel$ = "SD"
    Case 14: THR_RowLabel$ = "SM"
    End Select
End Function

' The number of a row (the timbre's index for the timbre row).
Function THR_Get! (thgRow As Integer)
    Select Case thgRow
    Case 0: THR_Get! = thrRumbleLevel
    Case 1: THR_Get! = thrCutMin
    Case 2: THR_Get! = thrCutMax
    Case 3: THR_Get! = thrHumPitchMin
    Case 4: THR_Get! = thrHumPitchMax
    Case 5: THR_Get! = thrAttackMs
    Case 6: THR_Get! = thrReleaseMs
    Case 7: THR_Get! = thrTimbre
    Case 8: THR_Get! = thrSpeedW
    Case 9: THR_Get! = thrAccelW
    Case 10: THR_Get! = thrRumbleIdle
    Case 11: THR_Get! = thrHumAmpIdle
    Case 12: THR_Get! = thrHumAmpMax
    Case 13: THR_Get! = thrDuck
    Case 14: THR_Get! = thrSmoothMs
    End Select
End Function

' A row's value as written in the ini and shown on the readout: the timbre's name (brn, jet,
' saw) or the number with as many digits as it has.
Function THR_ValueText$ (thvRow As Integer)
    Dim thvS As String, thvV As Single
    If thvRow = THR_ROW_TIMBRE Then
        THR_ValueText$ = Mid$("brnjetsaw", thrTimbre * 3 + 1, 3)
        Exit Function
    End If
    thvV = THR_Get!(thvRow)
    thvS = LTrim$(Str$(thvV))
    If Left$(thvS, 1) = "." Then thvS = "0" + thvS
    THR_ValueText$ = thvS
End Function

' One nudge (thnDir -1 or +1) of a row: its step and clamp, rounded to the digits it shows so
' the readout is the value. The cutoffs move by 6 percent; each low end stays at or under its
' high end.
Sub THR_Nudge (thnRow As Integer, thnDir As Integer)
    Dim thnT As Integer
    Select Case thnRow
    Case 0: thrRumbleLevel = THR_Round!(THR_Clamp!(thrRumbleLevel + 0.05 * thnDir, 0, 3), 2)
    Case 1: thrCutMin = THR_Round!(THR_Clamp!(thrCutMin * (1 + 0.06 * thnDir), 10, thrCutMax), 1)
    Case 2: thrCutMax = THR_Round!(THR_Clamp!(thrCutMax * (1 + 0.06 * thnDir), thrCutMin, 4000), 1)
    Case 3: thrHumPitchMin = THR_Round!(THR_Clamp!(thrHumPitchMin + 5 * thnDir, 10, thrHumPitchMax), 1)
    Case 4: thrHumPitchMax = THR_Round!(THR_Clamp!(thrHumPitchMax + 5 * thnDir, thrHumPitchMin, 600), 1)
    Case 5: thrAttackMs = THR_Round!(THR_Clamp!(thrAttackMs + 10 * thnDir, 1, 2000), 1)
    Case 6: thrReleaseMs = THR_Round!(THR_Clamp!(thrReleaseMs + 20 * thnDir, 1, 4000), 1)
    Case 7
        thnT = (thrTimbre + thnDir + THR_TIMBRES) Mod THR_TIMBRES
        SND_ThrusterTimbre thnT
    Case 8: thrSpeedW = THR_Round!(THR_Clamp!(thrSpeedW + 0.05 * thnDir, 0, 1), 2)
    Case 9: thrAccelW = THR_Round!(THR_Clamp!(thrAccelW + 0.05 * thnDir, 0, 1), 2)
    Case 10: thrRumbleIdle = THR_Round!(THR_Clamp!(thrRumbleIdle + 0.05 * thnDir, 0, 1), 2)
    Case 11: thrHumAmpIdle = THR_Round!(THR_Clamp!(thrHumAmpIdle + 0.01 * thnDir, 0, 1), 2)
    Case 12: thrHumAmpMax = THR_Round!(THR_Clamp!(thrHumAmpMax + 0.01 * thnDir, 0, 1), 2)
    Case 13: thrDuck = THR_Round!(THR_Clamp!(thrDuck + 0.05 * thnDir, 0, 1), 2)
    Case 14: thrSmoothMs = THR_Round!(THR_Clamp!(thrSmoothMs + 1 * thnDir, 1, 200), 1)
    End Select
End Sub

' A row's full name, and what it does in listening terms (at most THR_HELP_MAX characters, so it
' fits one line of the 8x8 readout font after a 2-column indent). Row -1 is DM, the live demand.
Function THR_RowName$ (thnRow As Integer)
    Select Case thnRow
    Case -1: THR_RowName$ = "Demand"
    Case 0: THR_RowName$ = "Rumble level"
    Case 1: THR_RowName$ = "Cutoff at idle"
    Case 2: THR_RowName$ = "Cutoff at full"
    Case 3: THR_RowName$ = "Hum pitch at idle"
    Case 4: THR_RowName$ = "Hum pitch at full"
    Case 5: THR_RowName$ = "Attack"
    Case 6: THR_RowName$ = "Release"
    Case 7: THR_RowName$ = "Timbre"
    Case 8: THR_RowName$ = "Speed weight"
    Case 9: THR_RowName$ = "Accel weight"
    Case 10: THR_RowName$ = "Rumble at idle"
    Case 11: THR_RowName$ = "Hum level at idle"
    Case 12: THR_RowName$ = "Hum level at full"
    Case 13: THR_RowName$ = "Speech duck"
    Case 14: THR_RowName$ = "Smoothing"
    End Select
End Function

Function THR_RowHelp$ (thhRow As Integer)
    Select Case thhRow
    Case -1: THR_RowHelp$ = "live thrust: 0 idle, 1 full (no key)"
    Case 0: THR_RowHelp$ = "body loudness at full thrust"
    Case 1: THR_RowHelp$ = "idle body darkness; jet: hiss pitch"
    Case 2: THR_RowHelp$ = "how much the body opens up on thrust"
    Case 3: THR_RowHelp$ = "idle hum pitch (brn/saw body too)"
    Case 4: THR_RowHelp$ = "how far the hum revs up at full"
    Case 5: THR_RowHelp$ = "swell: low snappy, high spool-up"
    Case 6: THR_RowHelp$ = "die-away: high gives a long tail"
    Case 7: THR_RowHelp$ = "brn rumble, jet whoosh, saw growl"
    Case 8: THR_RowHelp$ = "how loud steady cruising stays"
    Case 9: THR_RowHelp$ = "punch on starts, stops and turns"
    Case 10: THR_RowHelp$ = "share of body level left at idle"
    Case 11: THR_RowHelp$ = "hum loudness at idle"
    Case 12: THR_RowHelp$ = "hum loudness at full: whine vs body"
    Case 13: THR_RowHelp$ = "body dip while narration speaks"
    Case 14: THR_RowHelp$ = "body glide: low tight, high smooth"
    End Select
End Function

' Set a row to a value as THR_Get! returns it (the timbre's index for the timbre row).
Sub THR_Set (thsRow As Integer, thsV As Single)
    Select Case thsRow
    Case 0: thrRumbleLevel = thsV
    Case 1: thrCutMin = thsV
    Case 2: thrCutMax = thsV
    Case 3: thrHumPitchMin = thsV
    Case 4: thrHumPitchMax = thsV
    Case 5: thrAttackMs = thsV
    Case 6: thrReleaseMs = thsV
    Case 7: If thrTimbre <> CInt(thsV) Then SND_ThrusterTimbre CInt(thsV)
    Case 8: thrSpeedW = thsV
    Case 9: thrAccelW = thsV
    Case 10: thrRumbleIdle = thsV
    Case 11: thrHumAmpIdle = thsV
    Case 12: thrHumAmpMax = thsV
    Case 13: thrDuck = thsV
    Case 14: thrSmoothMs = thsV
    End Select
End Sub

' --- A/B: the live values are either the CANDIDATE (the tweaks) or the SAVED set (as last
' loaded from or saved to thruster.ini). The set not playing is kept in thrCand / thrSaved,
' so switching never loses either. Nudges always change the candidate.

' The live values become both sets, and the candidate plays: after a load or a save.
Sub THR_ABMark
    Dim thaI As Integer
    For thaI = 0 To THR_ROWS - 1
        thrSaved(thaI) = THR_Get!(thaI)
        thrCand(thaI) = thrSaved(thaI)
    Next thaI
    thrAB = 0
    thrABSet = -1
End Sub

' Switch the live sound between the candidate and the saved set.
Sub THR_ABToggle
    Dim thtI As Integer
    If thrAB = 0 Then
        For thtI = 0 To THR_ROWS - 1
            thrCand(thtI) = THR_Get!(thtI)
            THR_Set thtI, thrSaved(thtI)
        Next thtI
        thrAB = -1
    Else
        For thtI = 0 To THR_ROWS - 1
            THR_Set thtI, thrCand(thtI)
        Next thtI
        thrAB = 0
    End If
End Sub

' Make the candidate the live sound; -1 when that meant switching away from the saved set.
Function THR_ABToCandidate%
    THR_ABToCandidate% = 0
    If thrAB Then THR_ABToggle : THR_ABToCandidate% = -1
End Function

' A nudge of the candidate. With the saved set playing it switches back to the candidate first,
' so the nudge is heard; returns -1 when it switched.
Function THR_ABNudge% (thbRow As Integer, thbDir As Integer)
    THR_ABNudge% = THR_ABToCandidate%
    THR_Nudge thbRow, thbDir
End Function

' A row's candidate value.
Function THR_CandGet! (thcRow As Integer)
    If thrAB Then THR_CandGet! = thrCand(thcRow) Else THR_CandGet! = THR_Get!(thcRow)
End Function

' The candidate differs from the saved set on this row.
Function THR_RowChanged% (thrRow As Integer)
    THR_RowChanged% = (THR_CandGet!(thrRow) <> thrSaved(thrRow))
End Function

' The ini text thriSrc with every tunable's value replaced by the live one. Only the text
' after the = changes: comments, blank lines, order, unknown keys and line endings stay. A
' tunable missing from the file is appended as a new line at the end.
Function THR_IniRewrite$ (thriSrc As String)
    Dim thriSeen(0 To THR_ROWS - 1) As Integer
    Dim thriP As Long, thriQ As Long, thriE As Long, thriI As Integer, thriHasLf As Integer
    Dim thriL As String, thriT As String, thriCr As String, thriOut As String, thriKey As String
    thriP = 1
    Do While thriP <= Len(thriSrc)
        thriQ = InStr(thriP, thriSrc, Chr$(10))
        thriHasLf = (thriQ > 0)
        If thriQ = 0 Then thriQ = Len(thriSrc) + 1
        thriL = Mid$(thriSrc, thriP, thriQ - thriP)
        thriP = thriQ + 1
        thriT = LTrim$(RTrim$(thriL))
        If Len(thriT) > 0 And Left$(thriT, 1) <> ";" Then
            thriE = InStr(thriL, "=")
            If thriE > 1 Then
                thriKey = LTrim$(RTrim$(Left$(thriL, thriE - 1)))
                For thriI = 0 To THR_ROWS - 1
                    If thriKey = THR_RowKey$(thriI) Then
                        thriCr = ""
                        If Right$(thriL, 1) = Chr$(13) Then thriCr = Chr$(13)
                        thriL = Left$(thriL, thriE) + THR_ValueText$(thriI) + thriCr
                        thriSeen(thriI) = -1
                        Exit For
                    End If
                Next thriI
            End If
        End If
        thriOut = thriOut + thriL
        If thriHasLf Then thriOut = thriOut + Chr$(10)
    Loop
    For thriI = 0 To THR_ROWS - 1
        If thriSeen(thriI) = 0 Then
            If Len(thriOut) > 0 And Right$(thriOut, 1) <> Chr$(10) Then thriOut = thriOut + Chr$(10)
            thriOut = thriOut + THR_RowKey$(thriI) + "=" + THR_ValueText$(thriI) + Chr$(10)
        End If
    Next thriI
    THR_IniRewrite$ = thriOut
End Function

' The / save: switches back to the candidate if the saved set is playing, and returns thrsSrc
' (the file's text) with the candidate written in. Call THR_ABMark once it is on disk.
Function THR_ABSaveText$ (thrsSrc As String)
    If thrAB Then THR_ABToggle
    THR_ABSaveText$ = THR_IniRewrite$(thrsSrc)
End Function
