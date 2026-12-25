Sub GS_TITLE_Update ()
    Dim gstThrobBright As Integer
    ' a pad with no built-in layout and no saved bindings: first-run setup (#266)
    IF padSetupDue AND ctrlDev > 0 AND iscActive = 0 AND titleEscConfirm = 0 THEN
        padSetupDue = 0 : launchOpen = 0
        RMP_OpenWizard GS_TITLE
        EXIT SUB
    END IF
    tt = tt + 0.025
    _DEST backBuffer
    _PUTIMAGE (0, 0)-(scrW - 1, scrH - 1), titleImg, backBuffer
    BACKDROP_Draw "title", 0, 0, scrW - 1, scrH - 1
    LINE (0, 196)-(scrW - 1, scrH - 1), _RGBA(0, 0, 8, 175), BF
    gstThrobBright = INT(170 + 85 * SIN(tt * 5))
    UI_PromptsCentered "PRESS " + UI_Tok$("ENTER", E3D_ACT_CONFIRM) + " TO PLAY", 200, 15, gstThrobBright
    IF DLV_Chosen$ <> DLV_Default$ AND titleEscConfirm = 0 AND crTallyTimer <= 0 THEN
        Dim gstDiff As String
        gstDiff = "DIFFICULTY: " + DLV_Name$(DLV_Chosen$)
        UI_Panel scrW \ 2 - LEN(gstDiff) * FONT_CHAR_W \ 2 - 6, 172, scrW \ 2 + LEN(gstDiff) * FONT_CHAR_W \ 2 + 5, 193
        UI_TextCentered 14, gstDiff, 175, 255
    END IF
    UI_Prompts UI_Tok$("ESC", E3D_ACT_BACK) + "  MENU", 2, scrH - FONT_CHAR_H, 8, 255
    FONT_PrintAlpha fontPalette(8), backBuffer, "v" + VERSION$, scrW - LEN("v" + VERSION$) * FONT_CHAR_W - 2, scrH - FONT_CHAR_H, 255
    IF titleEscConfirm THEN
        Dim gstKX As Integer, gstSelY As Integer, gstBY As Integer
        gstBY = UI_DrawDialog%(UI_DLG_HALF_S, 7, 18, 0, "COMMAND CONSOLE") + 46   ' gstBY: the ABOUT row is at gstBY - 46
        gstSelY = gstBY - 46 + titleConSel * 18
        UI_MenuRow scrW\2 - 66, scrW\2 + 66, gstSelY
        ' labels, then (keyboard) each hotkey letter overwritten in bright; the pad has only its cancel button
        gstKX = scrW\2 - 44
        FONT_PrintAlpha fontPalette(9),  backBuffer, "ABOUT",       gstKX, gstBY - 46, 255
        FONT_PrintAlpha fontPalette(9),  backBuffer, "CONTROLS",    gstKX, gstBY - 28, 255
        FONT_PrintAlpha fontPalette(9),  backBuffer, "SETTINGS",    gstKX, gstBY - 10, 255
        FONT_PrintAlpha fontPalette(9),  backBuffer, "LEADERBOARD", gstKX, gstBY +  8, 255
        FONT_PrintAlpha fontPalette(9),  backBuffer, "TUTORIAL",    gstKX, gstBY + 26, 255
        FONT_PrintAlpha fontPalette(9),  backBuffer, "QUIT GAME",   gstKX, gstBY + 44, 255
        IF INP_LastDevice% = INP_DEV_PAD THEN
            UI_PromptsAt UI_Tok$("", E3D_ACT_BACK) + " CANCEL", INP_DEV_PAD, gstKX, gstBY + 62, 9, 255, 0
        ELSE
            FONT_PrintAlpha fontPalette(15), backBuffer, "A",            gstKX, gstBY - 46, 255
            FONT_PrintAlpha fontPalette(15), backBuffer, "C",            gstKX, gstBY - 28, 255
            FONT_PrintAlpha fontPalette(15), backBuffer, "S",            gstKX, gstBY - 10, 255
            FONT_PrintAlpha fontPalette(15), backBuffer, "L",            gstKX, gstBY +  8, 255
            FONT_PrintAlpha fontPalette(15), backBuffer, "T",            gstKX, gstBY + 26, 255
            FONT_PrintAlpha fontPalette(15), backBuffer, "Q",            gstKX, gstBY + 44, 255
            FONT_PrintAlpha fontPalette(9),  backBuffer, "N/ESC CANCEL", gstKX, gstBY + 62, 255
            FONT_PrintAlpha fontPalette(15), backBuffer, "N",            gstKX, gstBY + 62, 255
            FONT_PrintAlpha fontPalette(15), backBuffer, "ESC",          gstKX + 2 * FONT_CHAR_W, gstBY + 62, 255
        END IF
    END IF
    IF titleEscConfirm = 0 THEN HUD_RunTally
    IF launchOpen THEN TITLE_DrawLaunch
    _DEST 0
    _PUTIMAGE , backBuffer, 0
    ' Back (ESC, pad B, pad Select) opens the command console and closes it again. Gamepad Start also sets
    ' ESCAPE; on the title it means "play", not "open console".
    Dim gstOpened As Integer
    gstOpened = 0
    IF NAV_TitleToggle%(held(E3D_KEY_ESCAPE) AND escWas = 0, held(E3D_KEY_PAD_START), KEY_Pressed%(E3D_KEY_PAD_SELECT), KEY_Pressed%(E3D_KEY_PAD_B), titleEscConfirm, launchOpen) THEN
        titleEscConfirm = 1 - titleEscConfirm : titleConSel = 0
        gstOpened = titleEscConfirm
        IF titleEscConfirm = 0 THEN uiSfx = SND_UI_BACK
    END IF
    escWas = held(E3D_KEY_ESCAPE)
    IF titleEscConfirm THEN
        Dim gstPick As Integer
        gstPick = MENU_Input%(titleConSel, 7)
        IF KEY_Down%(65) OR KEY_Down%(97) THEN gstPick = 0
        IF KEY_Down%(67) OR KEY_Down%(99) THEN gstPick = 1
        IF KEY_Down%(83) OR KEY_Down%(115) THEN gstPick = 2
        IF KEY_Down%(76) OR KEY_Down%(108) THEN gstPick = 3
        IF KEY_Down%(84) OR KEY_Down%(116) THEN gstPick = 4
        IF KEY_Down%(81) OR KEY_Down%(113) THEN gstPick = 5
        IF KEY_Down%(78) OR KEY_Down%(110) OR (KEY_Pressed%(E3D_KEY_PAD_B) AND gstOpened = 0) THEN gstPick = 6
        IF gstPick >= 0 AND gstPick <= 5 THEN uiSfx = SND_UI_OK
        IF gstPick = 6 THEN uiSfx = SND_UI_BACK
        SELECT CASE gstPick
            CASE 0
                ABOUT_Prep GS_TITLE : gameState = GS_ABOUT : titleEscConfirm = 0
            CASE 1
                CONTROLS_Prep GS_TITLE : gameState = GS_CONTROLS
            CASE 2
                gameState = GS_OPTIONS : titleEscConfirm = 0
                optUpWas = -1 : optDnWas = 0 : optLfWas = 0 : optRtWas = 0 : optEscWas = -1 : optAboutWas = KEY_Down%(65) OR KEY_Down%(97)
            CASE 3
                gameState = GS_LEADERBOARD : titleEscConfirm = 0
            CASE 4
                titleEscConfirm = 0 : tutGated = 0
                IF GAME_StartTutorial% = 0 THEN GAME_Usage(seqLastError)
            CASE 5
                GAME_Quit
            CASE 6
                titleEscConfirm = 0
        END SELECT
        ' keep the start-game debounce current, so a P or Start held while the console closes doesn't start a game
        pWas = held(E3D_KEY_P) OR held(E3D_KEY_PAD_START)
        MUS_Fill 0
        EXIT SUB
    END IF
    MUS_Fill 0
    ' Proceed (ENTER, pad A) or the old P / pad Start opens LAUNCH NOW? (launchlogic.bas); nothing starts a run
    ' until it is confirmed there. Deliberately NOT SPACE: it is mashed through game over and crawls, which
    ' made it too easy to start a new game by accident. ENTER and A count as one press on the frame they go
    ' down (KEY_Confirm%), so a key still down from the screen before never opens it.
    Dim gstGo As Integer
    gstGo = NAV_TitleGo%(held(E3D_KEY_P) OR held(E3D_KEY_PAD_START), KEY_Confirm%, launchOpen)
    launchHasStory = storyActive : launchStoryDone = storyDone : launchLast = storyLastMode
    TITLE_Launch LAUNCH_Input%(gstGo)
End Sub

' The launch dialogs (launchlogic.bas): LAUNCH NOW?, STORY and ERASE STORY PROGRESS?, each with the
' prompt line; STORY adds the next level's destination, the story's difficulty when it isn't the
' default, and a warning when the settings folder is read-only.
Sub TITLE_DrawLaunch
    Dim tdlB As Integer, tdlP As String, tdlRows As Integer, tdlHalf As Integer, tdlI As Integer
    Dim tdlInfo(1 To 3) As String, tdlN As Integer, tdlTitle As String, tdlLbl(0 To 2) As String
    Select Case launchLayer
        Case LAUNCH_LAYER_STORY
            tdlTitle = "STORY" : tdlHalf = UI_DLG_HALF_L : tdlRows = LAUNCH_StoryRows%
            For tdlI = 0 To tdlRows - 1
                Select Case LAUNCH_StoryRowKind%(tdlI)
                    Case LAUNCH_SROW_CONTINUE : tdlLbl(tdlI) = STORY_ContinueLabel$
                    Case LAUNCH_SROW_NEW : tdlLbl(tdlI) = "NEW STORY"
                    Case Else : tdlLbl(tdlI) = "BACK"
                End Select
            Next tdlI
            If storyDone Then
                tdlN = tdlN + 1 : tdlInfo(tdlN) = "STORY COMPLETE"
            Else
                tdlP = SEQ_LevelName$(STORY_NextLevel%)
                If Len(tdlP) > 0 Then tdlN = tdlN + 1 : tdlInfo(tdlN) = "NEXT: " + UCase$(tdlP)
                If DLV_Valid$(storyDifficulty) <> DLV_Default$ Then tdlN = tdlN + 1 : tdlInfo(tdlN) = "DIFFICULTY: " + DLV_Name$(storyDifficulty)
            End If
            If ioReadOnly Then tdlN = tdlN + 1 : tdlInfo(tdlN) = "PROGRESS WON'T BE SAVED"
        Case LAUNCH_LAYER_ERASE
            tdlTitle = "ERASE STORY PROGRESS?" : tdlHalf = UI_DLG_HALF_L : tdlRows = 2
            tdlLbl(0) = "NO" : tdlLbl(1) = "YES"
        Case Else
            tdlTitle = "LAUNCH NOW?" : tdlHalf = UI_DLG_HALF_S : tdlRows = LAUNCH_ROWS
            tdlLbl(0) = "ARCADE" : tdlLbl(1) = STORY_LaunchLabel$ : tdlLbl(2) = "NO"
    End Select
    tdlB = UI_DrawDialog%(tdlHalf, tdlRows, 18, 22 + tdlN * 16, tdlTitle)
    UI_MenuRow scrW \ 2 - tdlHalf + 14, scrW \ 2 + tdlHalf - 14, tdlB + launchSel * 18
    For tdlI = 0 To tdlRows - 1
        UI_TextCentered 9, tdlLbl(tdlI), tdlB + tdlI * 18, 255
    Next tdlI
    For tdlI = 1 To tdlN
        UI_TextCentered 8, tdlInfo(tdlI), tdlB + (tdlRows - 1) * 18 + 22 + (tdlI - 1) * 16, 255
    Next tdlI
    tdlP = UI_Tok$("ENTER", E3D_ACT_CONFIRM) + " GO  " + UI_Tok$("ESC", E3D_ACT_BACK) + " BACK"
    UI_PromptsAt tdlP, INP_LastDevice%, (scrW - UI_PromptsW%(tdlP, INP_LastDevice%)) \ 2, tdlB + (tdlRows - 1) * 18 + 22 + tdlN * 16, 8, 255, 0
End Sub

' A run picked in the launch dialogs: the last mode is saved when it changed (Story attempts save it
' anyway), NEW STORY replaces any story with one locked to today's Settings difficulty.
Sub TITLE_Launch (tlPick As Integer)
    Select Case tlPick
        Case LAUNCH_ARCADE
            IF storyLastMode <> MODE_ARCADE THEN storyLastMode = MODE_ARCADE : SETTINGS_Save
            TUT_StartFromTitle MODE_ARCADE
        Case LAUNCH_STORY_NEW
            STORY_New DLV_Chosen$
            storyLastMode = MODE_STORY
            TUT_StartFromTitle MODE_STORY
        Case LAUNCH_STORY_CONTINUE
            storyLastMode = MODE_STORY
            TUT_StartFromTitle MODE_STORY
    End Select
End Sub
