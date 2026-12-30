Sub CLI_Parse()
    Dim cliLine As String : cliLine = Command$
    Dim cliFH As Integer
    Dim cliPos As Integer, cliI As Integer, cliVal As String
    Dim cliNumOk As Integer

    If InStr(cliLine, "--version") > 0 Or cliLine = "-v" Or Left$(cliLine, 3) = "-v " Then
        cliFH = FreeFile
        If InStr(_OS$, "WIN") Then
            _Console On
            _Dest _Console
        Else
            Open "/dev/stdout" For Append As #cliFH
        End If
        CLI_Emit cliFH, "Super Spaceguy Shooter " + VERSION$
        If InStr(_OS$, "WIN") = 0 Then Close #cliFH
        System
    End If

    If InStr(cliLine, "--help") > 0 Or cliLine = "-h" Or Left$(cliLine, 3) = "-h " Then
        GAME_Usage("")
    End If

    ' --input-script <file> (no spaces in the path) first: its header's flags join the line
    $IF RELEASEBUILD = 1 THEN
    $ELSE
    cliVal = CLI_Value$(cliLine, "--input-script ")
    If cliVal <> "" Then
        ' the process runs from the executable's folder; relative paths mean the launch folder
        If Left$(cliVal, 1) <> "/" And Mid$(cliVal, 2, 1) <> ":" Then cliVal = _StartDir$ + "/" + cliVal
        If ISC_Load%(cliVal) = 0 Then GAME_Usage(iscError)
        If ISC_MergeArgs%(Command$, (InStr(cliLine, "--script-override") > 0), cliLine) = 0 Then GAME_Usage(iscError)
    End If
    $END IF

    debugMode   = (InStr(cliLine, "--debug") > 0)
    telemOn     = CLI_TelemDecision%(cliLine, telemRule)

    ' A release build has no dev-only flags at all, not just hidden ones (#275).
    $IF RELEASEBUILD = 1 THEN
        cliVal = LTrim$(cliLine)
        Do While cliVal <> ""
            cliPos = InStr(cliVal, " ")
            If cliPos = 0 Then cliPos = Len(cliVal) + 1
            Select Case Left$(cliVal, cliPos - 1)
                Case "--debug", "--no-telem"
                Case Else
                    GAME_Usage("unknown option '" + Left$(cliVal, cliPos - 1) + "'")
            End Select
            cliVal = LTrim$(Mid$(cliVal, cliPos + 1))
        Loop
    $ELSE
    godMode     = (InStr(cliLine, "--god")   > 0)
    settingNerf = (InStr(cliLine, "--nerf")  > 0)
    cliCrawls   = (InStr(cliLine, "--crawls") > 0)
    cliRealtime = (InStr(cliLine, "--realtime") > 0)
    cliGateTutorial = (InStr(cliLine, "--gate-tutorial") > 0)
    cliBackdropDev = (InStr(cliLine, "--backdrop-dev") > 0)
    cliExplosionDev = (InStr(cliLine, "--explosion-dev") > 0)
    cliThrusterDev = (InStr(cliLine, "--thruster-dev") > 0)
    cliSlingshotDev = (InStr(cliLine, "--slingshot-dev") > 0)
    cliPupDev = (InStr(cliLine, "--pup-dev") > 0)
    cliEnemyDev = (InStr(cliLine, "--enemy-dev") > 0)
    cliBossDev = (InStr(cliLine, "--boss-dev") > 0)
    If cliBossDev And CLI_Value$(cliLine, "--boss-dev ") = "old" Then bossAiNew = 0
    cliCamDev = (InStr(cliLine, "--cam-dev") > 0)
    cliSpeechDev = (InStr(cliLine, "--speech-dev") > 0)
    cliNarDialogue = (InStr(cliLine, "--narrator-dev") > 0)
    cliVal = CLI_Value$(cliLine, "--explode ")
    If cliVal <> "" Or InStr(cliLine, "--explode") > 0 Then
        If XP_ParseExplode%(cliVal) = 0 Then GAME_Usage(XP_ExplodeError$)
        cliExplode = cliVal
    End If

    cliPos = InStr(cliLine, "--scene ")
    If cliPos > 0 Then
        cliScene = Mid$(cliLine, cliPos + 8)
        cliPos = InStr(cliScene, " ")
        If cliPos > 0 Then cliScene = Left$(cliScene, cliPos - 1)
        cliScene = LTrim$(RTrim$(cliScene))
    End If

    ' --leaderboard-file <file>: a canned top_scores response, parsed as if the poll returned it
    cliVal = CLI_Value$(cliLine, "--leaderboard-file ")
    If cliVal <> "" Then
        If Left$(cliVal, 1) <> "/" And Mid$(cliVal, 2, 1) <> ":" Then cliVal = _StartDir$ + "/" + cliVal
        If _FileExists(cliVal) = 0 Then GAME_Usage("leaderboard file not found: " + cliVal)
        LBRD_Parse _ReadFile$(cliVal)
    End If
    cliVal = CLI_Value$(cliLine, "--settings-dir ")
    If cliVal <> "" Then
        If cliVal = "." Then
            cliVal = _StartDir$
        ElseIf Left$(cliVal, 1) <> "/" And Mid$(cliVal, 2, 1) <> ":" Then
            cliVal = _StartDir$ + "/" + cliVal
        End If
        cliSettingsDir = SETTINGS_TrimSlash$(cliVal)
    ElseIf InStr(cliLine, "--settings-dir") > 0 Then
        GAME_Usage("--settings-dir needs a folder")
    End If
    cliVal = CLI_Value$(cliLine, "--frames ")
    If cliVal <> "" Then
        If ISC_IsNum%(cliVal) = 0 Then GAME_Usage("--frames needs a whole number, got '" + cliVal + "'")
        cliFrames = Val(cliVal)
    End If
    cliVal = CLI_Value$(cliLine, "--bench ")
    If cliVal <> "" Then
        If cliFrames < 1 Then GAME_Usage("--bench needs --frames N")
        If Left$(cliVal, 1) <> "/" And Mid$(cliVal, 2, 1) <> ":" Then cliVal = _StartDir$ + "/" + cliVal
        benchPath = cliVal
        BENCH_Init
    ElseIf InStr(cliLine, "--bench") > 0 Then
        GAME_Usage("--bench needs a file")
    End If
    cliVal = CLI_Value$(cliLine, "--credits ")
    If cliVal <> "" Then
        If CR_ParseArg%(cliVal, cliCredits) = 0 Then GAME_Usage("--credits needs a whole number 0 or more, got '" + cliVal + "'")
    End If
    cliVal = CLI_Value$(cliLine, "--ships ")
    If cliVal <> "" Then
        cliNumOk = CR_ParseArg%(cliVal, cliShips)
        If cliNumOk = 0 Or cliShips < 1 Then GAME_Usage("--ships needs a whole number 1 or more, got '" + cliVal + "'")
    End If
    cliVal = CLI_Value$(cliLine, "--shields ")
    If cliVal <> "" Then
        cliNumOk = CR_ParseArg%(cliVal, cliShields)
        If cliNumOk = 0 Or cliShields < 1 Then GAME_Usage("--shields needs a whole number 1 or more, got '" + cliVal + "'")
    End If
    cliVal = CLI_Value$(cliLine, "--fuel ")
    If cliVal <> "" Then
        cliNumOk = CR_ParseArg%(cliVal, cliFuel)
        If cliNumOk = 0 Or cliFuel < 1 Then GAME_Usage("--fuel needs a whole number 1 or more, got '" + cliVal + "'")
    End If
    cliVal = CLI_Value$(cliLine, "--gig-gap ")
    If cliVal <> "" Then
        If CR_ParseArg%(cliVal, cliGigGap) = 0 Then GAME_Usage("--gig-gap needs a whole number 0 or more, got '" + cliVal + "'")
    End If
    cliVal = CLI_Value$(cliLine, "--pup ")
    If cliVal <> "" Then
        cliPup = cliVal
        cliI = 0
        If cliVal = "gallery" Then cliVal = ""
        Do While cliVal <> ""
            cliPos = InStr(cliVal, ",")
            If cliPos = 0 Then cliPos = Len(cliVal) + 1
            If PUP_KindOf%(Left$(cliVal, cliPos - 1)) = 0 Then GAME_Usage("--pup takes shield, fuel or points (or gallery alone), got '" + Left$(cliVal, cliPos - 1) + "'")
            cliI = cliI + 1
            cliVal = Mid$(cliVal, cliPos + 1)
        Loop
        If cliI > 3 Then GAME_Usage("--pup takes at most 3 kinds")
    End If
    cliVal = CLI_Value$(cliLine, "--pilot-dev ")
    If cliVal <> "" Or InStr(cliLine, "--pilot-dev") > 0 Then
        Select Case cliVal
            Case "clean", "average", "sloppy" : cliPilot = cliVal
            Case Else : GAME_Usage("--pilot-dev takes clean, average or sloppy, got '" + cliVal + "'")
        End Select
    End If
    cliVal = CLI_Value$(cliLine, "--difficulty ")
    If cliVal <> "" Or InStr(cliLine, "--difficulty") > 0 Then
        If DLV_Index%(cliVal) = 0 Then GAME_Usage("--difficulty takes " + DLV_List$ + ", got '" + cliVal + "'")
        cliDifficulty = cliVal
    End If
    cliVal = CLI_Value$(cliLine, "--seed ")
    If cliVal <> "" Then
        If ISC_IsNum%(cliVal) = 0 Then GAME_Usage("--seed needs a whole number, got '" + cliVal + "'")
        cliSeed = Val(cliVal) : cliSeedSet = -1
    End If

    cliVal = CLI_Value$(cliLine, "--screenshot-at ")
    Do While cliVal <> ""
        cliPos = InStr(cliVal, ",")
        If cliPos = 0 Then cliPos = Len(cliVal) + 1
        If ISC_IsNum%(Left$(cliVal, cliPos - 1)) = 0 Then GAME_Usage("--screenshot-at needs frame numbers like 300,900, got '" + Left$(cliVal, cliPos - 1) + "'")
        If cliShotN >= UBound(cliShotAt) Then GAME_Usage("--screenshot-at takes at most" + Str$(UBound(cliShotAt)) + " frames")
        cliShotN = cliShotN + 1
        cliShotAt(cliShotN) = Val(Left$(cliVal, cliPos - 1))
        cliVal = Mid$(cliVal, cliPos + 1)
    Loop

    If cliScene <> "" Then
        cliSceneType = SEQ_SceneType$(cliScene)
        If SEQ_SceneTypeOk%(cliSceneType) = 0 Then GAME_Usage("unknown scene type '" + cliSceneType + "'")
    End If
    $END IF

    ' seed every random stream before anything draws (sound tables, the player id)
    If cliSeedSet Then RNG_Seed cliSeed Else RNG_Seed RNG_ClockSeed~&
    telemFlags = CLI_FlagJoin$(CLI_FlagList$, CLI_DevFlags$(cliLine))
    cliScoreBlock = CLI_ScoreBlock$(cliLine)
End Sub

' The word after cvFlag$ (which includes its trailing space) in cvLine$, or "".
Function CLI_Value$(cvLine As String, cvFlag As String)
    Dim cvPos As Integer, cvV As String
    CLI_Value$ = ""
    cvPos = InStr(cvLine, cvFlag)
    If cvPos = 0 Then Exit Function
    cvV = LTrim$(Mid$(cvLine, cvPos + Len(cvFlag)))
    cvPos = InStr(cvV, " ")
    If cvPos > 0 Then cvV = Left$(cvV, cvPos - 1)
    CLI_Value$ = cvV
End Function

' The dev flags in effect, comma-separated, for session_start's flags= field. A release build
' compiles the flags out, so every variable read here stays at its default and this is empty.
Function CLI_FlagList$
    Dim cflOut As String
    If godMode Then cflOut = cflOut + ",god"
    If settingNerf Then cflOut = cflOut + ",nerf"
    If cliScene <> "" Then cflOut = cflOut + ",scene"
    If cliCredits > 0 Then cflOut = cflOut + ",credits"
    If cliShips > 0 Then cflOut = cflOut + ",ships"
    If cliShields > 0 Then cflOut = cflOut + ",shields"
    If cliFuel > 0 Then cflOut = cflOut + ",fuel"
    If cliPup <> "" Then cflOut = cflOut + ",pup"
    If cliPilot <> "" Then cflOut = cflOut + ",pilot"
    If cliBossDev Then cflOut = cflOut + ",boss"
    If cliSeedSet Then cflOut = cflOut + ",seed"
    If iscActive Then cflOut = cflOut + ",script"
    CLI_FlagList$ = Mid$(cflOut, 2)
End Function
