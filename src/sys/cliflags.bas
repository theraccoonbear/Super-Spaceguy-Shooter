' Which launch flags make a session a dev, cheat or test run (#418), and whether telemetry runs.
' Telemetry is on unless --no-telem is given; dev flags no longer turn it off, they are named in
' session_start's flags= so analysis can leave those sessions out. Pure: it reads only its arguments.

' 1 when cliLine$ holds a dev, cheat or test flag, with the first such flag in reason$ (else "").
' Whole space-separated tokens are compared, so a flag's value never counts: "--input-script
' tests/foo-dev.txt" is caused by --input-script, and "--settings-dir tests/foo-dev" is a plain
' run. A token counts as a dev flag when it starts with "--" and ends in "-dev", which covers
' flags added later.
Function CLI_DevFlag% (cliLine As String, reason As String)
    Dim cnList As String, cnComma As Integer
    cnList = CLI_DevFlags$(cliLine)
    reason = "" : CLI_DevFlag% = 0
    If cnList = "" Then Exit Function
    cnComma = InStr(cnList, ",")
    If cnComma = 0 Then reason = "--" + cnList Else reason = "--" + Left$(cnList, cnComma - 1)
    CLI_DevFlag% = -1
End Function

' Every dev, cheat or test flag in cliLine$, in order, without the leading "--", comma-separated
' ("god,boss-dev,frames"); a flag given twice is listed once. "" for a plain run.
Function CLI_DevFlags$ (cliLine As String)
    Dim cnRest As String, cnTok As String, cnPos As Integer, cnOut As String, cnHit As Integer
    cnRest = LTrim$(cliLine)
    Do While cnRest <> ""
        cnPos = InStr(cnRest, " ")
        If cnPos = 0 Then cnPos = Len(cnRest) + 1
        cnTok = Left$(cnRest, cnPos - 1)
        cnRest = LTrim$(Mid$(cnRest, cnPos + 1))
        cnHit = 0
        If Left$(cnTok, 2) = "--" Then
            If Len(cnTok) > 6 And Right$(cnTok, 4) = "-dev" Then cnHit = -1
            Select Case cnTok
                Case "--god", "--nerf", "--scene", "--bench", "--input-script", "--explode", _
                     "--seed", "--frames", "--credits", "--ships", "--shields", "--fuel", "--gig-gap", "--pup", _
                     "--screenshot-at", "--leaderboard-file"
                    cnHit = -1
            End Select
        End If
        If cnHit Then
            If InStr("," + cnOut + ",", "," + Mid$(cnTok, 3) + ",") = 0 Then cnOut = cnOut + "," + Mid$(cnTok, 3)
        End If
    Loop
    CLI_DevFlags$ = Mid$(cnOut, 2)
End Function

' The launch option that keeps this process's scores off the online leaderboard (#619), "" when none does.
' Only the options listed here still post: they change logging, display, sound or the player's own
' difficulty choice, never play or the score. Anything else holding "--" blocks, so a new flag blocks
' until it is added here; --settings-dir blocks because a file it names can hold a camera distance no
' player can reach in the game. A "--" anywhere in the word counts, because CLI_Parse finds most
' flags by substring: "--god-mode" and "x--god" turn god mode on too.
Function CLI_ScoreBlock$ (cliLine As String)
    Dim csbRest As String, csbTok As String, csbPos As Integer
    CLI_ScoreBlock$ = ""
    csbRest = LTrim$(cliLine)
    Do While csbRest <> ""
        csbPos = InStr(csbRest, " ")
        If csbPos = 0 Then csbPos = Len(csbRest) + 1
        csbTok = Left$(csbRest, csbPos - 1)
        csbRest = LTrim$(Mid$(csbRest, csbPos + 1))
        Select Case csbTok
            Case "--debug", "--telem", "--no-telem", "--difficulty", "--crawls", _
                 "--realtime", "--gate-tutorial", "--script-override", "--screenshot-at", "--leaderboard-file", _
                 "--backdrop-dev", "--thruster-dev", "--speech-dev", "--narrator-dev"
            Case Else
                If InStr(csbTok, "--") > 0 Then CLI_ScoreBlock$ = csbTok : Exit Function
        End Select
    Loop
End Function

' Whether telemetry runs this session (-1 on, 0 off), with in why$ the rule that decided it
' for the --debug line (empty for a plain run). --no-telem turns it off; nothing else does.
' --telem is accepted and changes nothing (telemetry is on by default). Consent still applies:
' nothing is sent before the player has agreed. Tokens are compared whole, so --telem is never
' found inside --no-telem.
Function CLI_TelemDecision% (cliLine As String, why As String)
    Dim cdRest As String, cdTok As String, cdPos As Integer
    Dim cdNo As Integer, cdYes As Integer, cdFlag As String
    cdRest = LTrim$(cliLine)
    Do While cdRest <> ""
        cdPos = InStr(cdRest, " ")
        If cdPos = 0 Then cdPos = Len(cdRest) + 1
        cdTok = Left$(cdRest, cdPos - 1)
        cdRest = LTrim$(Mid$(cdRest, cdPos + 1))
        If cdTok = "--no-telem" Then cdNo = -1
        If cdTok = "--telem" Then cdYes = -1
    Loop
    why = ""
    If cdNo Then
        CLI_TelemDecision% = 0
        If cdYes Then why = "off, --no-telem wins over --telem" Else why = "off, --no-telem"
        Exit Function
    End If
    CLI_TelemDecision% = -1
    If CLI_DevFlag%(cliLine, cdFlag) Then
        why = "on, with dev flag " + cdFlag + " (named in flags=)"
    ElseIf cdYes Then
        why = "on, --telem (the default)"
    End If
End Function

' session_start's flags=: cfjBase$ (CLI_FlagList$, the flags that changed the run) plus every
' other dev flag in cfjDev$ (CLI_DevFlags$), so a --bench or --frames session is named
' too. The flags the base already names under its own word are not repeated.
Function CLI_FlagJoin$ (cfjBase As String, cfjDev As String)
    Dim cfjOut As String, cfjRest As String, cfjTok As String, cfjPos As Integer
    cfjOut = cfjBase
    cfjRest = cfjDev
    Do While cfjRest <> ""
        cfjPos = InStr(cfjRest, ",")
        If cfjPos = 0 Then cfjPos = Len(cfjRest) + 1
        cfjTok = Left$(cfjRest, cfjPos - 1)
        cfjRest = Mid$(cfjRest, cfjPos + 1)
        Select Case cfjTok
            Case "god", "nerf", "scene", "credits", "ships", "shields", "fuel", "pup", "pilot-dev", "boss-dev", "seed", "input-script"
            Case Else
                If InStr("," + cfjOut + ",", "," + cfjTok + ",") = 0 Then
                    If cfjOut = "" Then cfjOut = cfjTok Else cfjOut = cfjOut + "," + cfjTok
                End If
        End Select
    Loop
    CLI_FlagJoin$ = cfjOut
End Function
