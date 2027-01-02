' dock.bas -- the upgrade dock screen (GS_DOCK, #268)
'
' The sequence's DOCK task (assets/sequence.txt, after each planet arrival but the last)
' calls DOCK_Enter. The list and its input live in docklogic.bas; this file draws it over
' the dock background (assets/dock_bg.png, 320x240, embedded as DOCKBG in sss.bas) and
' leaves for the next sequence step on LAUNCH (its row, or L / pad Y). ESC and pad Start open the
' in-run menu (the pause dialog) over the frozen dock.
' Local variable prefix: dkd*

Const DOCK_PX1 = 104   ' list panel: the right two-thirds, so the art's planet and ship stay in view
Const DOCK_PY1 = 4
Const DOCK_PX2 = 315
Const DOCK_PY2 = 235
Const DOCK_ROW_Y = 29
Const DOCK_ROW_H = 17
Const DOCK_NEWS_W = 24     ' characters the news ticker shows at once
Const DOCK_NEWS_RATE = 7   ' frames per character it scrolls
Const DOCK_NAME_W = 24     ' characters the header holds: the planet name and the credits share them

Const DOCK_CARD_X = 4      ' the selected item's picture card, top left over the art's sky
Const DOCK_CARD_Y = 4
Const DOCK_CARD_SIZE = 38  ' 32 px picture plus the panel border

Dim Shared dockNews As String, dockNewsTick As Long
Dim Shared dockArtImg(1 To DOCK_ART_COUNT) As Long

' Load the item pictures (assets/32px, embedded as DKART + the name without underscores); after the screen is set.
Sub DOCK_LoadArt
    DOCK_LoadArtOne 1, _Embedded$("DKARTREFUEL")
    DOCK_LoadArtOne 2, _Embedded$("DKARTSHIELDS")
    DOCK_LoadArtOne 3, _Embedded$("DKARTTWINCANNONS")
    DOCK_LoadArtOne 4, _Embedded$("DKARTSPREADSHOT")
    DOCK_LoadArtOne 5, _Embedded$("DKARTLASERCAPACITOR")
    DOCK_LoadArtOne 6, _Embedded$("DKARTRAPIDFIRE")
    DOCK_LoadArtOne 7, _Embedded$("DKARTSHIELDCAPACITY")
    DOCK_LoadArtOne 8, _Embedded$("DKARTSHIELDREGEN")
    DOCK_LoadArtOne 9, _Embedded$("DKARTHULLARMOUR")
    DOCK_LoadArtOne 10, _Embedded$("DKARTNOVAPULSE")
    DOCK_LoadArtOne 11, _Embedded$("DKARTTHRUSTERS")
    DOCK_LoadArtOne 12, _Embedded$("DKARTEVASIVEROLL")
    DOCK_LoadArtOne 13, _Embedded$("DKARTTRACTORBEAM")
    DOCK_LoadArtOne 14, _Embedded$("DKARTFUELTANK")
End Sub

Sub DOCK_LoadArtOne (dlaId As Integer, dlaData As String)
    dockArtImg(dlaId) = UI_LoadArt&(dlaData)
End Sub

' The picture of the selected row in its card; nothing for a row with none (CANTINA, LAUNCH).
Sub DOCK_DrawArt
    Dim ddaId As Integer
    ddaId = DOCK_ArtOf%(dockSel)
    If ddaId = 0 Then Exit Sub
    If dockArtImg(ddaId) >= -1 Then Exit Sub
    UI_Panel DOCK_CARD_X, DOCK_CARD_Y, DOCK_CARD_X + DOCK_CARD_SIZE - 1, DOCK_CARD_Y + DOCK_CARD_SIZE - 1
    _Blend backBuffer
    _PutImage (DOCK_CARD_X + 3, DOCK_CARD_Y + 3), dockArtImg(ddaId), backBuffer
End Sub

' On arrival the dock reads the news once (#277): gametext.txt's dock_news<chapter>, the
' Emperor's blockade of the refinery world and the fuel price it drives up.
Sub DOCK_Enter
    If runMode = MODE_STORY Then STORY_Capture levelNum   ' the arrival loadout: saved for this dock at LAUNCH (#559)
    DOCK_Open
    dockNews = DOCK_NewsLine$(levelNum)
    dockNewsTick = 0
    If Len(dockNews) > 0 Then SPK_Say dockNews
    gameState = GS_DOCK
End Sub

' dock_news<n> as one line; "" when gametext.txt has none for this dock.
Function DOCK_NewsLine$ (dnlN As Integer)
    Dim dnlT As String, dnlI As Integer
    dnlT = GTEXT_Get$("dock_news" + LTrim$(Str$(dnlN)))
    For dnlI = 1 To Len(dnlT)
        If Mid$(dnlT, dnlI, 1) = Chr$(10) Or Mid$(dnlT, dnlI, 1) = Chr$(13) Then Mid$(dnlT, dnlI, 1) = " "
    Next dnlI
    DOCK_NewsLine$ = UCase$(LTrim$(RTrim$(dnlT)))
End Function

' The window of the news the ticker shows now: the whole line when it fits, else a
' character-stepped crawl round a loop of it.
Function DOCK_NewsWindow$ (dnwTick As Long)
    DOCK_NewsWindow$ = UI_Marquee$(dockNews, DOCK_NEWS_W, DOCK_NEWS_RATE, dnwTick, 0)
End Function

Sub DOCK_Update
    Dim dkdRes As Integer
    dkdRes = DOCK_Frame%
    Select Case dkdRes
        Case DOCK_QUIT
            SEQ_QuitRun
            Exit Sub
        Case DOCK_CONTROLS
            CONTROLS_Prep gameState : gameState = GS_CONTROLS
            Exit Sub
        Case DOCK_SETTINGS
            optSavedImg = _COPYIMAGE(backBuffer)
            OPTS_OpenFromPause gameState
            Exit Sub
        Case DOCK_REMAP
            RMP_Open gameState
            Exit Sub
    End Select
    If dkdRes <> DOCK_PAUSED Then dockNewsTick = dockNewsTick + 1
    Select Case dkdRes
        Case DOCK_MOVED : SND_UiMove
        Case DOCK_BOUGHT : SND_Pup
        Case DOCK_NOFUNDS, DOCK_MAXED, DOCK_FULL, DOCK_ASK, DOCK_SHORT, DOCK_LOW : SND_UiDeny
        Case DOCK_BURNED
            SND_Pup
            TELEM_ShipBurned levelNum, dockBurnFuel, SUP_LegGate!, credits, shipLives
        Case DOCK_STRANDED, DOCK_VISIT, DOCK_SHIFT : SND_UiMove
    End Select
    If dkdRes = DOCK_VISIT Or dkdRes = DOCK_SHIFT Then CAN_EnterFromDock (dkdRes = DOCK_SHIFT) : Exit Sub
    DOCK_Draw
    If dkdRes = DOCK_PAUSED Then PAUSE_Draw
    If dkdRes = DOCK_LEAVE Then
        DOCK_LogVisit "launch"
        GAME_StoryDockLaunch
        _Dest backBuffer
        Line (0, 0)-(scrW - 1, scrH - 1), _RGB(0, 0, 5), BF
        SEQ_Advance
    ElseIf dkdRes = DOCK_STRANDED Then
        DOCK_Strand
    End If
End Sub

' The dock_visit row (#387): the tallies from docklogic.bas, as the visit ends.
Sub DOCK_LogVisit (dklvExit As String)
    TELEM_DockVisit dklvExit, dockCredIn, dockSpentUpg, dockSpentFuel, dockSpentShield, dockFrames, _
        DOCK_TallyStr$(0), DOCK_TallyStr$(1), DOCK_TallyStr$(3), DOCK_TallyStr$(2), UPG_LevelsStr$, SUP_LegNeed!
End Sub

' The stranded ending (#277): the run is over, scored like a death (leftover credits cashed
' in, high score, session end), then the stranded crawl and the STRANDED game-over card.
Sub DOCK_Strand
    DOCK_LogVisit "stranded"
    TELEM_RunStranded levelNum, fuelLevel, SUP_LegGate!, credits, SUP_UnitPrice!(SUP_FUEL, levelNum)
    CR_CashOut
    SEQ_SaveHighScore
    telemExitReason = "stranded"
    TELEM_SessionEnd
    seqRunActive = 0
    runStranded = -1
    GAME_StoryRunEnd 0
    crawlNextState = GS_GAMEOVER
    CRAWL_Prep SEQ_CRAWL_STRANDED, scrH
    gameState = GS_CRAWL
    MUS_SetCue "crawl"
End Sub

' The stranded dialog (#277), centred over the dock: why, the question, and its one answer;
' with a spare ship (#497), the ships left and the two answers BURN and EKE. While this dock still has a
' shift to give (#611), WORK A SHIFT comes first and the panel is taller.
Sub DOCK_DrawStrandAsk
    Const DSA_X1 = 44
    Const DSA_Y1 = 64
    Const DSA_X2 = 275
    Const DSA_Y2 = 172
    Const DSA_TWO_Y1 = 44   ' the two-answer dialog is taller: its top and bottom
    Const DSA_TWO_Y2 = 192
    Dim dsaNeed As Single, dsaCan As Long, dsaY As Integer, dsaX As Integer, dsaK As Integer, dsaY2 As Integer, dsaTxt As String
    dsaNeed = SUP_LegGate!
    dsaCan = Int(fuelLevel) + SUP_MaxAffordable%(SUP_FUEL, levelNum)
    If dockAskTwo Then
        dsaY = DSA_TWO_Y1 : dsaY2 = DSA_TWO_Y2
        If dockAskWork Then dsaY = dsaY - 10 : dsaY2 = dsaY2 + 10
        Line (DSA_X1, dsaY)-(DSA_X2, dsaY2), _RGBA(0, 0, 8, 200), BF
        UI_Panel DSA_X1, dsaY, DSA_X2, dsaY2
        UI_TextCentered 12, "NOT ENOUGH FUEL TO JUMP", dsaY + 8, 255
        UI_TextCentered 8, "MINIMUM " + LTrim$(Str$(-Int(-dsaNeed))) + " FU, CAN GET " + LTrim$(Str$(dsaCan)), dsaY + 26, 255
        ' "SHIPS LEFT" and the HUD's ship icons, the row centred (#494)
        dsaX = (scrW - 11 * FONT_CHAR_W - HUD_ShipSlots% * UI_SHIP_STEP + 1) \ 2
        UI_Text 8, "SHIPS LEFT", dsaX, dsaY + 42, 255
        For dsaK = 1 To HUD_ShipSlots%
            UI_ShipIcon dsaX + 11 * FONT_CHAR_W + (dsaK - 1) * UI_SHIP_STEP, dsaY + 44, (dsaK <= shipLives), 255
        Next dsaK
        If dockAskWork Then dsaTxt = "WORK FOR FUEL, BURN A SHIP" Else dsaTxt = "BURN A SHIP FOR A FRESH TANK"
        UI_TextCentered 15, dsaTxt, dsaY + 62, 255
        UI_TextCentered 15, "OR EKE OUT AN EXISTENCE?", dsaY + 78, 255
        If dockAskWork Then DOCK_DrawAnswers dsaY + 100 : Exit Sub
        UI_MenuRow scrW \ 2 - 36, scrW \ 2 + 35, dsaY + 100 + dockAskSel * 20
        UI_TextCentered 15, "[ BURN ]", dsaY + 100, 255
        UI_TextCentered 15, "[ EKE ]", dsaY + 120, 255
        Exit Sub
    End If
    dsaY2 = DSA_Y2
    If dockAskWork Then dsaY2 = dsaY2 + 16
    Line (DSA_X1, DSA_Y1)-(DSA_X2, dsaY2), _RGBA(0, 0, 8, 200), BF
    UI_Panel DSA_X1, DSA_Y1, DSA_X2, dsaY2
    UI_TextCentered 12, "NOT ENOUGH FUEL TO JUMP", DSA_Y1 + 8, 255
    UI_TextCentered 8, "MINIMUM " + LTrim$(Str$(-Int(-dsaNeed))) + " FU, CAN GET " + LTrim$(Str$(dsaCan)), DSA_Y1 + 26, 255
    If dockAskWork Then dsaTxt = "WORK FOR FUEL OR" Else dsaTxt = "ABANDON RUN AND"
    UI_TextCentered 15, dsaTxt, DSA_Y1 + 48, 255
    UI_TextCentered 15, "EKE OUT A LIVING HERE?", DSA_Y1 + 64, 255
    If dockAskWork Then DOCK_DrawAnswers DSA_Y1 + 86 : Exit Sub
    UI_MenuRow scrW \ 2 - 36, scrW \ 2 + 35, DSA_Y1 + 86
    UI_TextCentered 15, "[ YES ]", DSA_Y1 + 86, 255
End Sub

' The answers with WORK A SHIFT among them, one under the other from ddwY.
Sub DOCK_DrawAnswers (ddwY As Integer)
    Dim ddwI As Integer, ddwTxt As String
    UI_MenuRow scrW \ 2 - 72, scrW \ 2 + 71, ddwY + dockAskSel * 18
    For ddwI = 0 To DOCK_AskRows% - 1
        Select Case DOCK_AskAct%(ddwI)
            Case DOCK_ANS_WORK : ddwTxt = "[ WORK A SHIFT ]"
            Case DOCK_ANS_BURN : ddwTxt = "[ BURN ]"
            Case DOCK_ANS_EKE : ddwTxt = "[ EKE ]"
        End Select
        UI_TextCentered 15, ddwTxt, ddwY + ddwI * 18, 255
    Next ddwI
End Sub

Sub DOCK_Draw
    Dim dkdI As Integer, dkdRow As Integer, dkdY As Integer, dkdPal As Integer
    Dim dkdName As String, dkdLv As String, dkdPrice As String, dkdCr As String
    Dim dkdPriceN As Long, dkdCC As Long, dkdX As Integer, dkdU As Integer

    _Dest backBuffer
    If dockBgImg < -1 Then
        _PutImage (0, 0)-(scrW - 1, scrH - 1), dockBgImg, backBuffer
        BACKDROP_Draw "dock", 0, 0, scrW - 1, scrH - 1
    Else
        Line (0, 0)-(scrW - 1, scrH - 1), _RGB(0, 0, 12), BF
    End If

    DOCK_DrawStatus
    DOCK_DrawArt

    UI_Panel DOCK_PX1, DOCK_PY1, DOCK_PX2, DOCK_PY2
    dkdCC = _RGB(0, 210, 255)
    Line (DOCK_PX1 + 2, DOCK_PY1 + 2)-(DOCK_PX2 - 2, DOCK_PY1 + 20), _RGB(0, 28, 68), BF
    Line (DOCK_PX1 + 2, DOCK_PY1 + 20)-(DOCK_PX2 - 2, DOCK_PY1 + 20), _RGB(0, 100, 180)
    dkdCr = "$" + LTrim$(Str$(credits))
    If planetCurrent >= 1 And planetCurrent <= PLANET_COUNT Then
        UI_Text 11, UI_Marquee$(UCase$(planetNames(planetCurrent)), DOCK_NAME_W - Len(dkdCr) - 1, DOCK_NEWS_RATE, dockNewsTick, -1), DOCK_PX1 + 8, DOCK_PY1 + 3, 255
    Else
        UI_Text 11, "UPGRADE DOCK", DOCK_PX1 + 8, DOCK_PY1 + 3, 255
    End If
    UI_Text 14, dkdCr, DOCK_PX2 - 7 - Len(dkdCr) * FONT_CHAR_W, DOCK_PY1 + 3, 255
    For dkdRow = 0 To DOCK_VISIBLE - 1
        dkdI = dockTop + dkdRow
        If dkdI > DOCK_LAUNCH Then Exit For
        dkdY = DOCK_ROW_Y + dkdRow * DOCK_ROW_H
        If dkdI = dockSel Then
            UI_MenuRow DOCK_PX1 + 4, DOCK_PX2 - 4, dkdY
        End If
        If dkdI = DOCK_LAUNCH Then
            If dkdI = dockSel Then dkdPal = 15 Else dkdPal = 10
            UI_Text dkdPal, "LAUNCH >>", DOCK_PX1 + 8, dkdY, 255
        ElseIf dkdI = DOCK_CANTINA Then
            If dkdI = dockSel Then dkdPal = 15 Else dkdPal = 9
            UI_Text dkdPal, "CANTINA", DOCK_PX1 + 8, dkdY, 255
            If CR_WorkLeft%(levelNum) = 0 Then dkdPal = 8 : dkdPrice = "SHIFT DONE" Else dkdPal = 14 : dkdPrice = "HELP WANTED"
            UI_Text dkdPal, dkdPrice, DOCK_PX2 - 7 - Len(dkdPrice) * FONT_CHAR_W, dkdY, 255
        ElseIf DOCK_SupplyOf%(dkdI) > 0 Then
            DOCK_DrawSupplyRow dkdI, dkdY
        Else
            dkdU = dkdI - DOCK_UPG0
            dkdName = UPG_Name$(dkdU)
            dkdPriceN = UPG_Price&(dkdU)
            dkdLv = LTrim$(Str$(upgLevel(dkdU))) + "/" + LTrim$(Str$(upgMax(dkdU)))
            If dkdPriceN = 0 Then dkdPrice = "MAX" Else dkdPrice = "$" + LTrim$(Str$(dkdPriceN))
            If dkdI = dockSel Then
                dkdPal = 15
            ElseIf dkdPriceN = 0 Then
                dkdPal = 8
            Else
                dkdPal = 9
            End If
            UI_Text dkdPal, dkdName, DOCK_PX1 + 8, dkdY, 255
            UI_Text dkdPal, dkdLv, DOCK_PX1 + 136, dkdY, 255
            If dkdPriceN > credits Then
                dkdPal = 12
            ElseIf dkdPriceN > 0 Then
                dkdPal = 14
            End If
            dkdX = DOCK_PX2 - 7 - Len(dkdPrice) * FONT_CHAR_W
            UI_Text dkdPal, dkdPrice, dkdX, dkdY, 255
        End If
    Next dkdRow
    ' scroll hints: small triangles in the right margin of the first and last rows, clear of the prices
    For dkdI = 0 To 2
        If dockTop > 1 Then Line (DOCK_PX2 - 3 - dkdI, DOCK_ROW_Y + 5 + dkdI)-(DOCK_PX2 - 3 + dkdI, DOCK_ROW_Y + 5 + dkdI), dkdCC
        If dockTop + DOCK_VISIBLE - 1 < DOCK_LAUNCH Then Line (DOCK_PX2 - 3 - dkdI, DOCK_ROW_Y + (DOCK_VISIBLE - 1) * DOCK_ROW_H + 10 - dkdI)-(DOCK_PX2 - 3 + dkdI, DOCK_ROW_Y + (DOCK_VISIBLE - 1) * DOCK_ROW_H + 10 - dkdI), dkdCC
    Next dkdI

    dkdY = DOCK_ROW_Y + DOCK_VISIBLE * DOCK_ROW_H + 2
    Line (DOCK_PX1 + 4, dkdY - 2)-(DOCK_PX2 - 4, dkdY - 2), _RGB(0, 100, 180)
    If dockSel = DOCK_LAUNCH Then
        UI_Text 15, "LEAVE THE DOCK", DOCK_PX1 + 8, dkdY, 255
        If SUP_Low% Then dkdPal = 12 Else dkdPal = 14
        UI_Text dkdPal, DOCK_LaunchText$, DOCK_PX1 + 8, dkdY + 16, 255
    ElseIf dockSel = DOCK_CANTINA Then
        UI_Text 15, CFG_Get$(cfgGigs, "dock_info"), DOCK_PX1 + 8, dkdY, 255
        If CR_WorkLeft%(levelNum) = 0 Then dkdPal = 8 Else dkdPal = 14
        UI_Text dkdPal, CAN_DockText$, DOCK_PX1 + 8, dkdY + 16, 255
    ElseIf DOCK_SupplyOf%(dockSel) > 0 Then
        DOCK_DrawSupplyInfo DOCK_SupplyOf%(dockSel), dkdY
    Else
        ' what it does, then what the next level changes
        UI_PromptsAt UPG_Info$(dockSel - DOCK_UPG0), INP_LastDevice%, DOCK_PX1 + 8, dkdY, 15, 255, -1
        dkdName = UPG_Next$(dockSel - DOCK_UPG0)
        If dkdName = "MAXED" Then dkdPal = 8 Else dkdPal = 14
        UI_Text dkdPal, dkdName, DOCK_PX1 + 8, dkdY + 16, 255
    End If
    If dockMsgTimer > 0 Then
        If dockMsgBad Then dkdPal = 12 Else dkdPal = 10
        UI_Text dkdPal, dockMsg, DOCK_PX1 + 8, dkdY + 32, 255
    ElseIf Len(dockNews) > 0 Then
        UI_Text 11, DOCK_NewsWindow$(dockNewsTick), DOCK_PX1 + 8, dkdY + 32, 255
    End If
    UI_PromptsAt UI_Tok$("ENTER", E3D_ACT_CONFIRM) + " BUY  " + UI_Tok$("L", E3D_ACT_NOVA) + " GO  " + UI_Tok$("ESC", E3D_ACT_PAUSE) + " MENU", INP_LastDevice%, DOCK_PX1 + 8, DOCK_PY2 - 18, 8, 255, -1
    If dockAsk Then DOCK_DrawStrandAsk

    _Dest 0
    _PutImage , backBuffer, 0
End Sub

' A supply row (#277): name, then on the selected row the amount between LEFT / RIGHT
' arrows, and its live cost (red when the credits don't cover it); FULL once nothing is missing.
Sub DOCK_DrawSupplyRow (dsrRow As Integer, dsrY As Integer)
    Dim dsrK As Integer, dsrPal As Integer, dsrAmt As String, dsrCost As Long, dsrTxt As String
    Dim dsrX As Integer, dsrI As Integer, dsrCC As Long, dsrSel As Integer
    dsrK = DOCK_SupplyOf%(dsrRow)
    dsrSel = (dsrRow = dockSel)
    If dsrSel Then
        dsrPal = 15
    ElseIf SUP_Missing%(dsrK) = 0 Then
        dsrPal = 8
    Else
        dsrPal = 9
    End If
    If dsrK = SUP_FUEL Then dsrTxt = "REFUEL" Else dsrTxt = "SHIELDS"
    UI_Text dsrPal, dsrTxt, DOCK_PX1 + 8, dsrY, 255
    If SUP_Missing%(dsrK) = 0 Then
        UI_Text 8, "FULL", DOCK_PX2 - 7 - 4 * FONT_CHAR_W, dsrY, 255
        Exit Sub
    End If
    dsrAmt = "+" + LTrim$(Str$(dockAmt(dsrK)))
    dsrX = DOCK_PX1 + 100
    UI_Text dsrPal, dsrAmt, dsrX, dsrY, 255
    If dsrSel Then
        dsrCC = _RGB(0, 210, 255)
        For dsrI = 0 To 3
            Line (dsrX - 8 + dsrI, dsrY + 7 - dsrI)-(dsrX - 8 + dsrI, dsrY + 7 + dsrI), dsrCC
            Line (dsrX + Len(dsrAmt) * FONT_CHAR_W + 5 - dsrI, dsrY + 7 - dsrI)-(dsrX + Len(dsrAmt) * FONT_CHAR_W + 5 - dsrI, dsrY + 7 + dsrI), dsrCC
        Next dsrI
    End If
    dsrCost = SUP_Cost&(dsrK, dockAmt(dsrK), levelNum)
    If dsrCost > credits Then dsrPal = 12 Else dsrPal = 14
    dsrTxt = "$" + LTrim$(Str$(dsrCost))
    UI_Text dsrPal, dsrTxt, DOCK_PX2 - 7 - Len(dsrTxt) * FONT_CHAR_W, dsrY, 255
End Sub

' The two info lines under the list for a supply row: the unit price (fuel's with its rise
' over the base price, e.g. "$2.80/U  ^+40%"), then for fuel the next jump's quote (red
' while the amount shown wouldn't cover it) and for shields the result.
Sub DOCK_DrawSupplyInfo (dsiK As Integer, dsiY As Integer)
    Dim dsiNeed As Single, dsiPal As Integer, dsiTxt As String, dsiAfter As Long
    Dim dsiPct As Integer, dsiX As Integer, dsiI As Integer
    If dsiK = SUP_FUEL Then
        dsiTxt = DOCK_Money$(SUP_UnitPrice!(SUP_FUEL, levelNum)) + "/U"
        UI_Text 15, dsiTxt, DOCK_PX1 + 8, dsiY, 255
        dsiPct = Int((SUP_Mult!(levelNum) - 1) * 100 + 0.5)
        If dsiPct > 0 Then
            dsiX = DOCK_PX1 + 8 + (Len(dsiTxt) + 2) * FONT_CHAR_W
            For dsiI = 0 To 3
                Line (dsiX + 3 - dsiI, dsiY + 5 + dsiI)-(dsiX + 3 + dsiI, dsiY + 5 + dsiI), _RGB(255, 85, 85)
            Next dsiI
            UI_Text 12, "+" + LTrim$(Str$(dsiPct)) + "%", dsiX + 9, dsiY, 255
        End If
        dsiNeed = SUP_LegNeed!
        If dsiNeed <= 0 Then
            UI_Text 8, "NO JUMP AHEAD", DOCK_PX1 + 8, dsiY + 16, 255
        Else
            If fuelLevel + dockAmt(SUP_FUEL) < SUP_LegReach! Then dsiPal = 12 Else dsiPal = 14
            If DOCK_TankWarn%(SUP_OverTank%, dockNewsTick) Then
                UI_Text 12, DOCK_TankWarnText$(fuelMax), DOCK_PX1 + 8, dsiY + 16, 255
            Else
                UI_Text dsiPal, DOCK_QuoteText$(dsiNeed), DOCK_PX1 + 8, dsiY + 16, 255
            End If
        End If
    Else
        UI_Text 15, DOCK_Money$(SUP_UnitPrice!(SUP_SHIELD, levelNum)) + "/U  FLAT RATE", DOCK_PX1 + 8, dsiY, 255
        If SUP_Missing%(SUP_SHIELD) = 0 Then
            UI_Text 8, "SHIELDS FULL", DOCK_PX1 + 8, dsiY + 16, 255
        Else
            dsiAfter = lives + dockAmt(SUP_SHIELD)
            If dsiAfter > shieldMax Then dsiAfter = shieldMax
            dsiTxt = "SHIELD " + LTrim$(Str$(lives)) + " > " + LTrim$(Str$(dsiAfter))
            UI_Text 14, dsiTxt, DOCK_PX1 + 8, dsiY + 16, 255
        End If
    End If
End Sub

' 2.8 -> "$2.80"
Function DOCK_Money$ (dkmV As Single)
    Dim dkmC As Long, dkmF As String
    dkmC = Int(dkmV * 100 + 0.5)
    dkmF = LTrim$(Str$(dkmC Mod 100))
    If Len(dkmF) < 2 Then dkmF = "0" + dkmF
    DOCK_Money$ = "$" + LTrim$(Str$(dkmC \ 100)) + "." + dkmF
End Function

' Ship status over the art, bottom left (#268): shields, laser and fuel as absolute values
' over the HUD's capacity-length bars. With a capacity upgrade highlighted, its bar shows
' a ghost of the length the next level adds; with a supply row highlighted, a ghost of the
' amount being bought (#277). The fuel bar has a tick at the next jump's quote.
Sub DOCK_DrawStatus
    Const DKS_X = 4
    Const DKS_Y = 162
    UI_Panel DKS_X, DKS_Y, DKS_X + 90, DKS_Y + 72
    DOCK_StatusRow "SH", lives, shieldMax, DKS_X + 4, DKS_Y + 2, 1, UPG_SHIELD, SUP_SHIELD
    DOCK_StatusRow "LA", laserEnergy, laserMax, DKS_X + 4, DKS_Y + 25, 2, UPG_LASER, 0
    DOCK_StatusRow "FU", fuelLevel, fuelMax, DKS_X + 4, DKS_Y + 48, 3, UPG_FUEL, SUP_FUEL
End Sub

' One status row: "SH 72/125", then the bar under it (dksKind 1 shield, 2 laser, 3 fuel;
' dksSup the supply it is, 0 for none).
Sub DOCK_StatusRow (dksLbl As String, dksVal As Single, dksMax As Single, dksX As Integer, dksY As Integer, dksKind As Integer, dksUpg As Integer, dksSup As Integer)
    Dim dksGhost As Single, dksF0 As Integer, dksF1 As Integer, dksNeed As Single, dksTx As Integer
    dksGhost = 0
    If dockSel - DOCK_UPG0 = dksUpg Then dksGhost = UPG_CapNext!(dksUpg)
    UI_Text 15, UPG_StatusStr$(dksLbl, dksVal, dksMax), dksX, dksY, 255
    HUD_Bar dksX, dksY + 15, dksVal, dksMax, dksKind, dksGhost
    If dksSup = 0 Then Exit Sub
    If DOCK_SupplyOf%(dockSel) = dksSup And dockAmt(dksSup) > 0 Then
        dksF0 = UPG_BarFill%(dksVal, dksMax)
        dksF1 = UPG_BarFill%(dksVal + dockAmt(dksSup), dksMax)
        If dksF1 > dksF0 Then Line (dksX + 2 + dksF0, dksY + 16)-(dksX + 1 + dksF1, dksY + 20), _RGBA(0, 210, 255, 150), BF
    End If
    If dksSup = SUP_FUEL Then
        dksNeed = SUP_LegNeed!
        If dksNeed > dksMax Then
            ' the jump is longer than the tank: a red arrow off the bar's end
            dksTx = dksX + 3 + UPG_BarLen%(dksMax)
            Line (dksTx, dksY + 14)-(dksTx, dksY + 22), _RGB(255, 85, 85)
            Line (dksTx + 2, dksY + 15)-(dksTx + 5, dksY + 18), _RGB(255, 85, 85)
            Line (dksTx + 5, dksY + 18)-(dksTx + 2, dksY + 21), _RGB(255, 85, 85)
        ElseIf dksNeed > 0 Then
            dksTx = dksX + 1 + UPG_BarFill%(dksNeed, dksMax)
            Line (dksTx, dksY + 14)-(dksTx, dksY + 22), _RGB(255, 255, 255)
        End If
    End If
End Sub
