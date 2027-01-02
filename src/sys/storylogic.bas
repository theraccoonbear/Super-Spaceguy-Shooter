' storylogic.bas -- Story mode progress (#559): one loadout snapshot per cleared dock, the furthest
' dock, the story's locked difficulty, attempt and death counts, and the launch dialog's last mode.
' No file I/O and no screen. It lives in sss_settings.ini as story_* keys: SETTINGS_Parse hands each
' story_* line to STORY_ParseKey% and calls STORY_ParseDone at the end, SETTINGS_Serialize$ appends
' STORY_Lines$. With no story and the last mode on ARCADE, STORY_Lines$ is "" and the file is
' exactly what it was before Story existed.
'
'   story_v=1                                  format version; missing or any other value = no save
'   story_difficulty=normal                    locked at STORY_New; not a difficulty.ini level = no save
'   story_attempts=3  story_deaths=7  story_done=0
'   story_dock2=credits,score,fuel,shields,u1,...,u11   the loadout on arriving at dock 2 (upgrades in UPG_* order)
'   story_shift2=1,150                         the cantina jobs dock 2 has paid, added up: 1 for job1 of
'                                              gigs.ini, 2 for job2, 4 for job3 (#624; before it 1 was "has
'                                              paid", which was always job1), and how many of its credits
'                                              are wages (#611); left out when both are 0
'   story_last_mode=story                      only written for STORY (ARCADE is the default)
'
' Values are clamped on load: credits and score 0 to STORY_MAX_NUM, upgrade levels 0 to upgMax, fuel
' 0 to the tank that snapshot's own fuel upgrade gives, shields 1 to its shield upgrade's maximum. So
' SETTINGS_Parse must run after UPG_Load (sss.bas does). A dock line with fewer than the four loadout
' fields or a non-numeric field is dropped; missing upgrade fields (UPG_COUNT grew) read as level 0.
' Keys are level numbers, never sequence indices: a dock that sequence.txt no longer has is kept in
' the file, and STORY_Furthest% skips it for the highest saved dock that still exists.
'
' Limitation: an older build that re-saves sss_settings.ini drops every story_* key, because
' SETTINGS_Serialize$ writes only the keys it knows. Running an older build after a newer one can
' therefore erase Story progress; nothing guards against that.
'
'   STORY_New d$                start a story locked to difficulty d$: no docks, counts at 0
'   STORY_Clear                 no story (the erase-progress confirm); the last mode is kept
'   STORY_Capture lvl           hold the live loadout as dock lvl's snapshot (on dock entry)
'   ok = STORY_Commit%          write the held snapshot into its dock (on launch from that dock)
'   ok = STORY_KeepShift%(pay)  a paid shift at the held dock: its wages go into the snapshot, which is
'                               written now and stays held, so a resume has the pay and no second shift
'                               of that job (CR_PayShift% has marked it)
'   ok = STORY_Apply%(lvl)      load dock lvl's snapshot into the live loadout (on resume)
'   lvl = STORY_Furthest%       highest saved dock that exists, 0 = none
'   STORY_SetDockExists lvl, f  mark a dock as present in sequence.txt or not (all present until told)
'   STORY_BeginAttempt / STORY_AddDeath / STORY_MarkDone
'   lvl = STORY_NextLevel%      the level the player flies next: furthest dock + 1, 1 with none
'   STORY_LaunchLabel$ / STORY_ContinueLabel$ / STORY_AttemptLine$   the title's and game over's labels
' MODE_ARCADE / MODE_STORY and the run's mode (runMode) are in dims.bas.
' Local variable prefix: sty*

Const STORY_VERSION = 1
Const STORY_MAX_DOCKS = 9
Const STORY_MAX_NUM = 999999999
Const STORY_MAX_COUNT = 999999
Const STORY_MAX_JOBS = 255          ' eight jobs, GIG_MAX

Dim Shared storyActive As Integer        ' -1 = a story exists (NEW STORY was chosen, or a valid save loaded)
Dim Shared storyDifficulty As String
Dim Shared storyAttempts As Long, storyDeaths As Long
Dim Shared storyDone As Integer
Dim Shared storyLastMode As Integer      ' MODE_ARCADE / MODE_STORY: the launch dialog's default row
Dim Shared storyVersionSeen As Integer   ' story_v as read by the current parse

Dim Shared storyHas(1 To STORY_MAX_DOCKS) As Integer
Dim Shared storyCredits(1 To STORY_MAX_DOCKS) As Long
Dim Shared storyScore(1 To STORY_MAX_DOCKS) As Long
Dim Shared storyFuel(1 To STORY_MAX_DOCKS) As Single
Dim Shared storyShields(1 To STORY_MAX_DOCKS) As Integer
Dim Shared storyUpg(1 To STORY_MAX_DOCKS, 1 To UPG_COUNT) As Integer
Dim Shared storyShift(1 To STORY_MAX_DOCKS) As Integer, storyWages(1 To STORY_MAX_DOCKS) As Long
Dim Shared storyDockGone(1 To STORY_MAX_DOCKS) As Integer

Dim Shared storyPendLvl As Integer       ' dock of the held snapshot, 0 = none
Dim Shared storyPendCredits As Long, storyPendScore As Long, storyPendFuel As Single, storyPendShields As Integer
Dim Shared storyPendUpg(1 To UPG_COUNT) As Integer
Dim Shared storyPendShift As Integer, storyPendWages As Long

Sub STORY_ClearDocks
    Dim styI As Integer, styU As Integer
    For styI = 1 To STORY_MAX_DOCKS
        storyHas(styI) = 0 : storyCredits(styI) = 0 : storyScore(styI) = 0
        storyFuel(styI) = 0 : storyShields(styI) = 0
        storyShift(styI) = 0 : storyWages(styI) = 0
        For styU = 1 To UPG_COUNT : storyUpg(styI, styU) = 0 : Next styU
    Next styI
    storyPendLvl = 0
End Sub

Sub STORY_Clear
    STORY_ClearDocks
    storyActive = 0 : storyDifficulty = "" : storyAttempts = 0 : storyDeaths = 0 : storyDone = 0
End Sub

Sub STORY_New (stynDiff As String)
    STORY_Clear
    storyActive = -1
    storyDifficulty = DLV_Valid$(stynDiff)
End Sub

' styV clamped to styLo..styHi and rounded. Pass variables in parentheses (by value): the types differ.
Function STORY_ClampL& (styV As Double, styLo As Long, styHi As Long)
    Dim styX As Double
    styX = styV
    If styX < styLo Then styX = styLo
    If styX > styHi Then styX = styHi
    STORY_ClampL& = CLng(Int(styX + 0.5))
End Function

' Clamps dock styI's values to what the game can produce (see the header).
Sub STORY_ClampDock (styI As Integer)
    Dim styU As Integer, styTank As Single, styShMax As Integer
    storyCredits(styI) = STORY_ClampL&((storyCredits(styI)), 0, STORY_MAX_NUM)
    storyScore(styI) = STORY_ClampL&((storyScore(styI)), 0, STORY_MAX_NUM)
    For styU = 1 To UPG_COUNT
        storyUpg(styI, styU) = STORY_ClampL&((storyUpg(styI, styU)), 0, (upgMax(styU)))
    Next styU
    styTank = upgFxA(UPG_FUEL, storyUpg(styI, UPG_FUEL))
    If storyFuel(styI) > styTank Then storyFuel(styI) = styTank
    If storyFuel(styI) < 0 Then storyFuel(styI) = 0
    styShMax = upgFxA(UPG_SHIELD, storyUpg(styI, UPG_SHIELD))
    If styShMax < 1 Then styShMax = 1
    storyShields(styI) = STORY_ClampL&((storyShields(styI)), 1, (styShMax))
End Sub

' -1 when styS is a plain decimal number as Str$ writes it: optional sign, digits with at most one
' point, optional exponent (E or D, optional sign, digits).
Function STORY_IsNum% (styS As String)
    Dim styP As Integer, styC As String, styDigits As Integer, styDot As Integer, styExpDigits As Integer
    STORY_IsNum% = 0
    styP = 1
    If Len(styS) = 0 Then Exit Function
    styC = Mid$(styS, 1, 1)
    If styC = "-" Or styC = "+" Then styP = 2
    Do While styP <= Len(styS)
        styC = Mid$(styS, styP, 1)
        If styC >= "0" And styC <= "9" Then
            styDigits = styDigits + 1
        ElseIf styC = "." And styDot = 0 Then
            styDot = -1
        Else
            Exit Do
        End If
        styP = styP + 1
    Loop
    If styDigits = 0 Then Exit Function
    If styP <= Len(styS) Then
        styC = UCase$(Mid$(styS, styP, 1))
        If styC <> "E" And styC <> "D" Then Exit Function
        styP = styP + 1
        If styP <= Len(styS) Then
            styC = Mid$(styS, styP, 1)
            If styC = "-" Or styC = "+" Then styP = styP + 1
        End If
        Do While styP <= Len(styS)
            styC = Mid$(styS, styP, 1)
            If styC < "0" Or styC > "9" Then Exit Function
            styExpDigits = styExpDigits + 1
            styP = styP + 1
        Loop
        If styExpDigits = 0 Then Exit Function
    End If
    STORY_IsNum% = -1
End Function

' One story_dockN value into dock styI; a short or non-numeric line leaves the dock empty.
Sub STORY_ParseDock (styI As Integer, styRaw As String)
    Dim styF(1 To 4 + UPG_COUNT) As String, styN As Integer, styStart As Integer, styAt As Integer, styK As Integer
    storyHas(styI) = 0
    styStart = 1
    Do
        styAt = InStr(styStart, styRaw, ",")
        styN = styN + 1
        If styN <= 4 + UPG_COUNT Then
            If styAt = 0 Then styF(styN) = Mid$(styRaw, styStart) Else styF(styN) = Mid$(styRaw, styStart, styAt - styStart)
            If STORY_IsNum%(styF(styN)) = 0 Then Exit Sub
        End If
        If styAt = 0 Then Exit Do
        styStart = styAt + 1
    Loop
    If styN < 4 Then Exit Sub
    storyCredits(styI) = STORY_ClampL&(Val(styF(1)), 0, STORY_MAX_NUM)
    storyScore(styI) = STORY_ClampL&(Val(styF(2)), 0, STORY_MAX_NUM)
    storyFuel(styI) = Val(styF(3))
    storyShields(styI) = STORY_ClampL&(Val(styF(4)), 0, 32767)
    For styK = 1 To UPG_COUNT
        If 4 + styK <= styN Then storyUpg(styI, styK) = STORY_ClampL&(Val(styF(4 + styK)), 0, 32767) Else storyUpg(styI, styK) = 0
    Next styK
    STORY_ClampDock styI
    storyHas(styI) = -1
End Sub

' One story_shiftN value; anything but two numbers reads as no shift and no wages.
Sub STORY_ParseShift (styI As Integer, styRaw As String)
    Dim styAt As Integer
    styAt = InStr(styRaw, ",")
    If styAt = 0 Then Exit Sub
    If STORY_IsNum%(Left$(styRaw, styAt - 1)) = 0 Or STORY_IsNum%(Mid$(styRaw, styAt + 1)) = 0 Then Exit Sub
    storyShift(styI) = STORY_ClampL&(Val(Left$(styRaw, styAt - 1)), 0, STORY_MAX_JOBS)
    storyWages(styI) = STORY_ClampL&(Val(Mid$(styRaw, styAt + 1)), 0, STORY_MAX_NUM)
End Sub

' Called by SETTINGS_Parse before its first line: a story is all or nothing, so the parse starts empty.
Sub STORY_ParseBegin
    STORY_Clear
    storyLastMode = MODE_ARCADE
    storyVersionSeen = 0
End Sub

' One settings line. Returns -1 when the key is a story key (handled or ignored), 0 otherwise.
Function STORY_ParseKey% (stykKey As String, stykRaw As String)
    Dim stykN As Integer
    STORY_ParseKey% = 0
    If Left$(stykKey, 6) <> "story_" Then Exit Function
    STORY_ParseKey% = -1
    Select Case stykKey
        Case "story_v"
            If STORY_IsNum%(stykRaw) Then storyVersionSeen = Int(Val(stykRaw)) Else storyVersionSeen = -1
        Case "story_difficulty"
            storyDifficulty = stykRaw
        Case "story_attempts"
            If STORY_IsNum%(stykRaw) Then storyAttempts = STORY_ClampL&(Val(stykRaw), 0, STORY_MAX_COUNT)
        Case "story_deaths"
            If STORY_IsNum%(stykRaw) Then storyDeaths = STORY_ClampL&(Val(stykRaw), 0, STORY_MAX_COUNT)
        Case "story_done"
            If STORY_IsNum%(stykRaw) Then storyDone = (Val(stykRaw) <> 0)
        Case "story_last_mode"
            If stykRaw = "story" Then storyLastMode = MODE_STORY Else storyLastMode = MODE_ARCADE
        Case Else
            If Left$(stykKey, 10) = "story_dock" And Len(stykKey) = 11 Then
                stykN = Asc(stykKey, 11) - 48
                If stykN >= 1 And stykN <= STORY_MAX_DOCKS Then STORY_ParseDock stykN, stykRaw
            ElseIf Left$(stykKey, 11) = "story_shift" And Len(stykKey) = 12 Then
                stykN = Asc(stykKey, 12) - 48
                If stykN >= 1 And stykN <= STORY_MAX_DOCKS Then STORY_ParseShift stykN, stykRaw
            End If
    End Select
End Function

' Called by SETTINGS_Parse after its last line: no story_v=1 or no valid difficulty means no save.
Sub STORY_ParseDone
    If storyVersionSeen <> STORY_VERSION Or DLV_Index%(storyDifficulty) < 1 Then
        STORY_Clear
    Else
        storyActive = -1
    End If
End Sub

' The story_* lines, LF-terminated; "" with no story and the last mode on ARCADE.
Function STORY_Lines$ ()
    Dim stylOut As String, stylNl As String, stylI As Integer, stylU As Integer, stylLine As String
    stylNl = Chr$(10)
    If storyActive Then
        stylOut = "story_v=" + LTrim$(Str$(STORY_VERSION)) + stylNl
        stylOut = stylOut + "story_difficulty=" + storyDifficulty + stylNl
        stylOut = stylOut + "story_attempts=" + LTrim$(Str$(storyAttempts)) + stylNl
        stylOut = stylOut + "story_deaths=" + LTrim$(Str$(storyDeaths)) + stylNl
        stylOut = stylOut + "story_done=" + LTrim$(Str$(Abs(storyDone <> 0))) + stylNl
        For stylI = 1 To STORY_MAX_DOCKS
            If storyHas(stylI) Then
                stylLine = LTrim$(Str$(storyCredits(stylI))) + "," + LTrim$(Str$(storyScore(stylI)))
                stylLine = stylLine + "," + LTrim$(Str$(storyFuel(stylI))) + "," + LTrim$(Str$(storyShields(stylI)))
                For stylU = 1 To UPG_COUNT
                    stylLine = stylLine + "," + LTrim$(Str$(storyUpg(stylI, stylU)))
                Next stylU
                stylOut = stylOut + "story_dock" + LTrim$(Str$(stylI)) + "=" + stylLine + stylNl
                If storyShift(stylI) Or storyWages(stylI) > 0 Then stylOut = stylOut + "story_shift" + LTrim$(Str$(stylI)) + "=" + LTrim$(Str$(storyShift(stylI))) + "," + LTrim$(Str$(storyWages(stylI))) + stylNl
            End If
        Next stylI
    End If
    If storyLastMode = MODE_STORY Then stylOut = stylOut + "story_last_mode=story" + stylNl
    STORY_Lines$ = stylOut
End Function

Sub STORY_SetDockExists (stydLvl As Integer, stydExists As Integer)
    If stydLvl < 1 Or stydLvl > STORY_MAX_DOCKS Then Exit Sub
    storyDockGone(stydLvl) = (stydExists = 0)
End Sub

Function STORY_Furthest% ()
    Dim styfI As Integer
    STORY_Furthest% = 0
    If storyActive = 0 Then Exit Function
    For styfI = STORY_MAX_DOCKS To 1 Step -1
        If storyHas(styfI) And storyDockGone(styfI) = 0 Then STORY_Furthest% = styfI : Exit Function
    Next styfI
End Function

' Holds the live loadout for dock stycLvl; nothing is saved until STORY_Commit%.
Sub STORY_Capture (stycLvl As Integer)
    Dim stycU As Integer
    If stycLvl < 1 Or stycLvl > STORY_MAX_DOCKS Then storyPendLvl = 0 : Exit Sub
    storyPendLvl = stycLvl
    storyPendCredits = credits : storyPendScore = score
    storyPendFuel = fuelLevel : storyPendShields = lives
    storyPendShift = CR_ShiftJobs%(stycLvl) : storyPendWages = CR_WagesLeft&
    For stycU = 1 To UPG_COUNT : storyPendUpg(stycU) = upgLevel(stycU) : Next stycU
End Sub

' Writes the held snapshot into its dock. -1 when there was one to write. The caller saves the file.
Function STORY_Commit% ()
    Dim stymI As Integer, stymU As Integer
    STORY_Commit% = 0
    If storyActive = 0 Or storyPendLvl = 0 Then Exit Function
    stymI = storyPendLvl
    storyCredits(stymI) = storyPendCredits : storyScore(stymI) = storyPendScore
    storyFuel(stymI) = storyPendFuel : storyShields(stymI) = storyPendShields
    storyShift(stymI) = storyPendShift : storyWages(stymI) = storyPendWages
    For stymU = 1 To UPG_COUNT : storyUpg(stymI, stymU) = storyPendUpg(stymU) : Next stymU
    STORY_ClampDock stymI
    storyHas(stymI) = -1
    storyPendLvl = 0
    STORY_Commit% = -1
End Function

Function STORY_KeepShift% (styksPay As Long)
    Dim styksLvl As Integer
    STORY_KeepShift% = 0
    If storyPendLvl = 0 Then Exit Function
    styksLvl = storyPendLvl
    storyPendCredits = storyPendCredits + styksPay : storyPendWages = storyPendWages + styksPay
    storyPendShift = CR_ShiftJobs%(styksLvl)
    STORY_KeepShift% = STORY_Commit%
    storyPendLvl = styksLvl
End Function

' Loads dock styaLvl's snapshot into credits, score, the upgrade levels (and their effects), fuel and
' shields. Ships are not part of a snapshot. 0 when that dock has no snapshot.
Function STORY_Apply% (styaLvl As Integer)
    Dim styaU As Integer
    STORY_Apply% = 0
    If styaLvl < 1 Or styaLvl > STORY_MAX_DOCKS Then Exit Function
    If storyHas(styaLvl) = 0 Then Exit Function
    credits = storyCredits(styaLvl) : score = storyScore(styaLvl)
    creditsWages = storyWages(styaLvl) : shiftPaidDock = 0 : shiftPaidJobs = storyShift(styaLvl)
    If storyShift(styaLvl) Then shiftPaidDock = styaLvl
    shiftJobsBefore = 0
    For styaU = 1 To styaLvl - 1
        If storyHas(styaU) Then shiftJobsBefore = shiftJobsBefore Or storyShift(styaU)
    Next styaU
    For styaU = 1 To UPG_COUNT : upgLevel(styaU) = storyUpg(styaLvl, styaU) : Next styaU
    UPG_Apply
    fuelLevel = storyFuel(styaLvl)
    If fuelLevel > fuelMax Then fuelLevel = fuelMax
    lives = storyShields(styaLvl)
    If lives > shieldMax Then lives = shieldMax
    STORY_Apply% = -1
End Function

Sub STORY_BeginAttempt
    If storyAttempts < STORY_MAX_COUNT Then storyAttempts = storyAttempts + 1
End Sub

Sub STORY_AddDeath
    If storyDeaths < STORY_MAX_COUNT Then storyDeaths = storyDeaths + 1
End Sub

Sub STORY_MarkDone
    storyDone = -1
End Sub

Function STORY_NextLevel% ()
    STORY_NextLevel% = STORY_Furthest% + 1
End Function

' The launch dialog's STORY row: STORY with no story, STORY - COMPLETE once won, else the next level.
Function STORY_LaunchLabel$ ()
    If storyActive = 0 Then
        STORY_LaunchLabel$ = "STORY"
    ElseIf storyDone Then
        STORY_LaunchLabel$ = "STORY - COMPLETE"
    Else
        STORY_LaunchLabel$ = "STORY - LEVEL " + LTrim$(Str$(STORY_NextLevel%))
    End If
End Function

Function STORY_ContinueLabel$ ()
    STORY_ContinueLabel$ = "CONTINUE - LEVEL " + LTrim$(Str$(STORY_NextLevel%))
End Function

Function STORY_AttemptLine$ ()
    STORY_AttemptLine$ = "ATTEMPT " + LTrim$(Str$(storyAttempts))
End Function

' Dock styuLvl's upgrade levels in UPG_* order, comma-separated (telemetry's story_saved lv=).
Function STORY_UpgStr$ (styuLvl As Integer)
    Dim styuU As Integer, styuOut As String
    If styuLvl < 1 Or styuLvl > STORY_MAX_DOCKS Then Exit Function
    For styuU = 1 To UPG_COUNT
        If styuU > 1 Then styuOut = styuOut + ","
        styuOut = styuOut + LTrim$(Str$(storyUpg(styuLvl, styuU)))
    Next styuU
    STORY_UpgStr$ = styuOut
End Function
