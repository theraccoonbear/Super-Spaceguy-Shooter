Sub GS_CRAWL_Update ()
    Dim crawlIdx As Integer
    Dim crawlLY As Integer
    Dim crawlFY As Integer
    Dim crawlSpkW As String
    Dim crawlHiVis As String, crawlHiViU As String, crawlHiPos As Integer, crawlHiX As Integer
    Dim crawlSpkOcc As Integer, crawlHiPara As Integer
    Dim crawlScanI As Integer, crawlScanV As String, crawlScanP As Integer
    Dim crawlPriorOcc As Integer, crawlLineOcc As Integer, crawlHiLB As Integer, crawlHiRB As Integer
    Dim crawlFFHint As String
    Dim crawlFFHX As Integer
    Dim crawlPz As Integer, crawlSkip As Integer, crawlWasOpen As Integer

    ' on first frame (crawlTimer=0 set by CRAWL_Prep), reset starfield to crawl camera
    IF crawlTimer = 0 THEN
        StarfieldReset -CAM_OFFSET_X, CAM_OFFSET_Y, 0
        MUS_SetCue "crawl"
        dbgMlogNarr = 0
        IF narEnabled OR cliNarDialogue THEN NAR_Show NAR_CTX_CRAWL
    END IF
    ' In a run, ESC / pad Start open the in-run menu over the frozen crawl (pauselogic.bas)
    crawlWasOpen = escConfirm
    IF CRAWL_InRun% THEN
        crawlPz = PAUSE_Input%
        IF pauseShown OR crawlPz <> PAUSE_NONE THEN
            IF crawlFFActive THEN volMusic = crawlFFVolSave : crawlFFActive = 0
            spkTimeScale = 1 : fxVCRActive = 0
        END IF
        SELECT CASE crawlPz
            CASE PAUSE_QUIT
                SPK_Say "" : crawlNextState = 0
                SEQ_QuitRun
                EXIT SUB
            CASE PAUSE_CONTROLS
                CONTROLS_Prep gameState : gameState = GS_CONTROLS
                EXIT SUB
            CASE PAUSE_SETTINGS
                optSavedImg = _COPYIMAGE(backBuffer)
                OPTS_OpenFromPause gameState
                EXIT SUB
            CASE PAUSE_REMAP
                RMP_Open gameState
                EXIT SUB
        END SELECT
        IF pauseShown THEN
            PAUSE_Draw
            MUS_Fill 0
            EXIT SUB
        END IF
    END IF
    tt = tt + 0.025
    crawlTimer = crawlTimer + 1
    ' scroll + narration (crawllayout.bas); fast-forward runs both 5x, so only music needs handling here
    SELECT CASE CRAWL_Step%(held(E3D_KEY_SPACE) AND crawlTimer > 60, settingNarration * settingNarrSpeed * crawlVoiced)
        CASE 1 : crawlFFVolSave = volMusic : volMusic = 0
        CASE 2 : volMusic = crawlFFVolSave
    END SELECT
    DBG_MilestoneNarr

    cam.POS.x = -CAM_OFFSET_X : cam.POS.y = CAM_OFFSET_Y : cam.POS.z = 0
    cam.target.x = CAM_LEAD_X : cam.target.y = 0 : cam.target.z = 0
    E3D_MatLookAt cam, viewMat
    E3D_MatMul projMat, viewMat, vpMat
    E3D_StarfieldUpdate cam.POS.x, cam.POS.y, cam.POS.z

    _DEST backBuffer
    LINE (0, 0)-(scrW - 1, scrH - 1), _RGB(0, 0, 5), BF
    E3D_StarfieldDraw vpMat, scrW, scrH

    crawlSpkW = SPK_CurWord$
    crawlSpkOcc = SPK_CurWordOcc%
    crawlHiPara = crawlParaIdx - 1 : IF crawlHiPara < 0 THEN crawlHiPara = 0

    FOR crawlIdx = 0 TO crawlLineCount - 1
        crawlLY = INT(crawlScroll + crawlIdx * CRAWL_LINE_H)
        IF crawlLY > -CRAWL_LINE_H AND crawlLY < scrH THEN
            IF LEN(crawlLines$(crawlIdx)) > 0 THEN
                FONT_PrintCenteredRichAlpha fontPalette(), backBuffer, crawlLines$(crawlIdx), crawlLY, scrW, 255
                IF LEN(crawlSpkW) > 0 AND crawlIdx >= crawlParaLine(crawlHiPara) AND crawlIdx <= crawlParaLastLine(crawlHiPara) THEN
                    crawlHiVis = CRAWL_VisText$(crawlLines$(crawlIdx))
                    crawlHiViU = UCASE$(crawlHiVis)
                    crawlPriorOcc = 0
                    FOR crawlScanI = crawlParaLine(crawlHiPara) TO crawlIdx - 1
                        crawlScanV = UCASE$(CRAWL_VisText$(crawlLines$(crawlScanI)))
                        crawlScanP = 1
                        DO
                            crawlScanP = INSTR(crawlScanP, crawlScanV, crawlSpkW)
                            IF crawlScanP = 0 THEN EXIT DO
                            crawlHiLB = 0 : IF crawlScanP > 1 THEN crawlHiLB = ASC(MID$(crawlScanV, crawlScanP - 1, 1))
                            crawlHiRB = 0 : IF crawlScanP + LEN(crawlSpkW) <= LEN(crawlScanV) THEN crawlHiRB = ASC(MID$(crawlScanV, crawlScanP + LEN(crawlSpkW), 1))
                            IF (crawlHiLB < 65 OR crawlHiLB > 90) AND (crawlHiRB < 65 OR crawlHiRB > 90) THEN crawlPriorOcc = crawlPriorOcc + 1
                            crawlScanP = crawlScanP + LEN(crawlSpkW)
                        LOOP
                    NEXT crawlScanI
                    crawlHiPos = 1 : crawlLineOcc = 0
                    DO
                        crawlHiPos = INSTR(crawlHiPos, crawlHiViU, crawlSpkW)
                        IF crawlHiPos = 0 THEN EXIT DO
                        crawlHiLB = 0 : IF crawlHiPos > 1 THEN crawlHiLB = ASC(MID$(crawlHiViU, crawlHiPos - 1, 1))
                        crawlHiRB = 0 : IF crawlHiPos + LEN(crawlSpkW) <= LEN(crawlHiViU) THEN crawlHiRB = ASC(MID$(crawlHiViU, crawlHiPos + LEN(crawlSpkW), 1))
                        IF (crawlHiLB < 65 OR crawlHiLB > 90) AND (crawlHiRB < 65 OR crawlHiRB > 90) THEN
                            IF crawlPriorOcc + crawlLineOcc = crawlSpkOcc THEN
                                crawlHiX = (scrW - CRAWL_VisLen%(crawlLines$(crawlIdx)) * FONT_CHAR_W) \ 2
                                crawlHiX = crawlHiX + (crawlHiPos - 1) * FONT_CHAR_W
                                FONT_PrintAlpha fontPalette(11), backBuffer, MID$(crawlHiVis, crawlHiPos, LEN(crawlSpkW)), crawlHiX, crawlLY, 255
                                EXIT DO
                            END IF
                            crawlLineOcc = crawlLineOcc + 1
                        END IF
                        crawlHiPos = crawlHiPos + LEN(crawlSpkW)
                    LOOP
                END IF
            END IF
        END IF
    NEXT crawlIdx

    FOR crawlFY = 0 TO 47
        LINE (0, crawlFY)-(scrW - 1, crawlFY), _RGBA(0, 0, 5, 255 - crawlFY * 5), BF
    NEXT crawlFY
    FOR crawlFY = 0 TO 31
        LINE (0, scrH - 1 - crawlFY)-(scrW - 1, scrH - 1 - crawlFY), _RGBA(0, 0, 5, 200 - crawlFY * 6), BF
    NEXT crawlFY

    IF cliNarDialogue AND crawlSaidIdx >= 0 AND narCharN > 0 THEN NAR_SpeakerIdx crawlSaidIdx MOD narCharN
    NAR_Draw settingNarration * settingNarrSpeed * crawlVoiced

    IF crawlSpkOverlay AND LEN(crawlSpkW) > 0 THEN
        LINE (0, scrH - FONT_CHAR_H - 3)-(LEN(crawlSpkW) * FONT_CHAR_W + 7, scrH - 1), _RGB(0, 20, 60), BF
        FONT_PrintAlpha fontPalette(10), backBuffer, crawlSpkW, 4, scrH - FONT_CHAR_H - 1, 255
    END IF
    IF crawlTimer > 60 AND held(E3D_KEY_SPACE) THEN
        crawlFFHint = ">> FAST FORWARD <<"
        crawlFFHX = (scrW - LEN(crawlFFHint) * FONT_CHAR_W) \ 2
        LINE (crawlFFHX - 5, scrH - FONT_CHAR_H - 5)-(crawlFFHX + LEN(crawlFFHint) * FONT_CHAR_W + 4, scrH - 1), _RGBA(0, 8, 24, 210), BF
        FONT_PrintAlpha fontPalette(14), backBuffer, crawlFFHint, crawlFFHX, scrH - FONT_CHAR_H - 2, 255
    END IF

    IF crawlScroll + crawlLineCount * CRAWL_LINE_H < -20 THEN
        crawlParaIdx = crawlParaCount : SPK_Say ""
        fxVCRActive = 0 : IF crawlFFActive THEN volMusic = crawlFFVolSave : crawlFFActive = 0
        escWas = held(E3D_KEY_ESCAPE)
        CRAWL_Finish
        EXIT SUB
    END IF
    IF crawlTimer > 60 THEN
        ' skip: ENTER, or pad B (pad A is the fast-forward button); outside a run also ESC / Start (back).
        ' Not on the frame the in-run menu closes, so the press that cancels it can't also skip.
        crawlSkip = NAV_CrawlSkip%(KEY_Pressed%(E3D_KEY_ENTER), KEY_Pressed%(E3D_KEY_PAD_B), KEY_Back%, CRAWL_InRun%, crawlWasOpen)
        IF crawlSkip THEN
            fxVCRActive = 0 : IF crawlFFActive THEN volMusic = crawlFFVolSave : crawlFFActive = 0
            SPK_Say ""
            escWas = -1
            CRAWL_Finish : EXIT SUB
        END IF
        IF held(E3D_KEY_SPACE) THEN fxVCRActive = -1 ELSE fxVCRActive = 0
    END IF
    spaceWas = held(E3D_KEY_SPACE)
    IF KEY_Down%(96) THEN
        IF crawlBtWas = 0 THEN crawlSpkOverlay = 1 - crawlSpkOverlay
        crawlBtWas = -1
    ELSE
        crawlBtWas = 0
    END IF

    _DEST 0 : _PUTIMAGE , backBuffer, 0
    FX_VCRNoise scrW, scrH
    MUS_Fill 0
End Sub

' A crawl inside a run (after the title's launch, before the run ends): ESC / pad Start open the in-run
' menu there. The intro crawl before the title, and the game-over and stranded crawls after a run, are
' not (crawlNextState is set for those two): ESC there backs out.
Function CRAWL_InRun%
    CRAWL_InRun% = (crawlNextState = 0) And SEQ_PastTitle%
End Function
