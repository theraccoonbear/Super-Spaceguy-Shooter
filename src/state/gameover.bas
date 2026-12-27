Dim Shared gameOverSel As Integer   ' the Story card's cursor: CONTINUE / TITLE (#559)

Sub GS_GAMEOVER_Update ()
    Dim gsgThrobBright As Integer
    tt = tt + 0.025
    cam.POS.x = -CAM_OFFSET_X : cam.POS.y = CAM_OFFSET_Y : cam.POS.z = 0
    cam.target.x = CAM_LEAD_X : cam.target.y = 0 : cam.target.z = 0
    E3D_MatLookAt cam, viewMat
    E3D_MatMul projMat, viewMat, vpMat
    E3D_StarfieldUpdate cam.POS.x, cam.POS.y, cam.POS.z
    _DEST backBuffer
    LINE (0, 0)-(scrW - 1, scrH - 1), _RGB(0, 0, 5), BF
    E3D_StarfieldDraw vpMat, scrW, scrH
    gameOverDelay = gameOverDelay - 1
    ' leftover credits were cashed in at the death (CR_CashOut): count the bonus up into the score
    Dim gsgBonus As Long, gsgFrac As Single
    gsgFrac = (90 - gameOverDelay) / 45
    IF gsgFrac < 0 THEN gsgFrac = 0
    IF gsgFrac > 1 THEN gsgFrac = 1
    gsgBonus = INT(crBonusPts * gsgFrac)
    Dim gsgY As Integer, gsgStep As Integer, gsgTitle As String
    IF runStranded THEN gsgTitle = "STRANDED" ELSE gsgTitle = "GAME OVER"
    IF runMode = MODE_STORY THEN
        GAMEOVER_Story gsgTitle, gsgBonus
        EXIT SUB
    END IF
    IF crBonusCredits > 0 THEN
        gsgY = UI_DrawDialog%(UI_DLG_HALF_L, 5, 18, 0, gsgTitle)
        FONT_PrintCenteredAlpha fontPalette(14), backBuffer, "CREDITS BONUS +" + LTRIM$(STR$(gsgBonus)), gsgY, scrW, 255
        gsgY = gsgY + 18 : gsgStep = 18
    ELSE
        gsgY = UI_DrawDialog%(UI_DLG_HALF_L, 4, 20, 0, gsgTitle)
        gsgStep = 20
    END IF
    FONT_PrintCenteredAlpha fontPalette(9),  backBuffer, "SCORE:  " + LTRIM$(STR$(score - crBonusPts + gsgBonus)), gsgY, scrW, 255
    IF score >= highScore THEN
        FONT_PrintCenteredAlpha fontPalette(14), backBuffer, "BEST:   " + LTRIM$(STR$(highScore)), gsgY + gsgStep, scrW, 255
    ELSE
        FONT_PrintCenteredAlpha fontPalette(8),  backBuffer, "BEST:   " + LTRIM$(STR$(highScore)), gsgY + gsgStep, scrW, 255
    END IF
    Dim gsgRank As Integer : gsgRank = LBRD_Rank%(score)
    IF gsgRank > 0 THEN
        FONT_PrintCenteredAlpha fontPalette(14), backBuffer, "RANK:   #" + LTRIM$(STR$(gsgRank)), gsgY + gsgStep * 2, scrW, 255
    ELSEIF lbrdCount > 0 THEN
        FONT_PrintCenteredAlpha fontPalette(8),  backBuffer, "RANK:   --", gsgY + gsgStep * 2, scrW, 200
    END IF
    IF gameOverDelay <= 0 THEN
        gsgThrobBright = INT(170 + 85 * SIN(tt * 5))
        UI_PromptsCentered UI_Tok$("ENTER", E3D_ACT_CONFIRM) + " CONTINUE", gsgY + gsgStep * 3, 15, gsgThrobBright
        IF KEY_Proceed% OR KEY_Back% THEN gameState = GS_TITLE : SEQ_RewindToTitle : MUS_SetCue "title"
    END IF
    spaceWas = held(E3D_KEY_SPACE)
    _DEST 0
    _PUTIMAGE , backBuffer, 0
    MUS_Fill 0
End Sub

' The Story card (#559): the score, the attempt and the ships lost so far in place of BEST and RANK,
' then CONTINUE (straight back to the saved dock, or level 1 with none, as a new attempt) and TITLE.
' ENTER / pad A take the highlighted row once the bonus has counted up; ESC / pad B go to the title.
Sub GAMEOVER_Story (gosTitle As String, gosBonus As Long)
    Dim gosY As Integer, gosRows As Integer, gosPick As Integer, gosA As Integer
    gosRows = 4
    IF crBonusCredits > 0 THEN gosRows = 5
    gosY = UI_DrawDialog%(UI_DLG_HALF_L, gosRows, 18, 0, gosTitle)
    IF crBonusCredits > 0 THEN
        FONT_PrintCenteredAlpha fontPalette(14), backBuffer, "CREDITS BONUS +" + LTRIM$(STR$(gosBonus)), gosY, scrW, 255
        gosY = gosY + 18
    END IF
    FONT_PrintCenteredAlpha fontPalette(9), backBuffer, "SCORE:  " + LTRIM$(STR$(score - crBonusPts + gosBonus)), gosY, scrW, 255
    FONT_PrintCenteredAlpha fontPalette(8), backBuffer, STORY_AttemptLine$ + "   DEATHS " + LTRIM$(STR$(storyDeaths)), gosY + 18, scrW, 255
    IF gameOverDelay = 0 THEN gameOverSel = 0
    gosA = 120
    IF gameOverDelay <= 0 THEN
        gosA = 255
        UI_MenuRow scrW \ 2 - UI_DLG_HALF_L + 14, scrW \ 2 + UI_DLG_HALF_L - 14, gosY + 36 + gameOverSel * 18
    END IF
    UI_TextCentered 9, STORY_ContinueLabel$, gosY + 36, gosA
    UI_TextCentered 9, "TITLE", gosY + 54, gosA
    _DEST 0
    _PUTIMAGE , backBuffer, 0
    MUS_Fill 0
    spaceWas = held(E3D_KEY_SPACE)
    IF gameOverDelay > 0 THEN EXIT SUB
    gosPick = MENU_Input%(gameOverSel, 2)
    IF KEY_Back% THEN gosPick = 1 : uiSfx = SND_UI_BACK
    IF gosPick = 0 THEN
        GAME_NewStory
    ELSEIF gosPick = 1 THEN
        gameState = GS_TITLE : SEQ_RewindToTitle : MUS_SetCue "title"
    END IF
End Sub
