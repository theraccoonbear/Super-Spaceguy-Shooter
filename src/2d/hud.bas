' hud.bas — in-game HUD rendering
'
' Call HUD_Draw once per frame after the scene is drawn to backBuffer.
' All state it reads/writes is DIM SHARED in sss.bas.
'
' Local variable prefix: hd*  (QB64-PE hoists Sub locals to module scope;
' all names must be unique across the compilation unit.)

Const UI_SHIP_W = 9      ' a ship icon (UI_ShipIcon in ui.bas, #494): 9x10 px
Const UI_SHIP_H = 10
Const UI_SHIP_STEP = 10  ' icon to icon in a row: a 1 px gap

Sub HUD_Draw
    Dim hdI As Integer, hdJ As Integer
    Dim hdTR As Integer
    Dim hdTSX As Single, hdTSY As Single
    Dim hdPjX As Single, hdPjY As Single, hdPjW As Single
    Dim hdBossHPBar As Integer
    Dim hdPartFade As Single
    Dim hdThrobBright As Integer
    Dim hdHiStr As String

    _DEST backBuffer

    ' crosshair and target locks — combat only
    If gameState = GS_PLAYING And levelType <> LEVEL_ASTEROID And levelType <> LEVEL_SLINGSHOT Then
        ' project aim point along ship nose — full E3D rotation Rx*Ry*Rz applied to forward (1,0,0)
        Dim hdRx As Single, hdRy As Single, hdRz As Single
        Dim hdAimPX As Single, hdAimPY As Single, hdAimPZ As Single
        Dim hdCPjX As Single, hdCPjY As Single, hdCPjW As Single
        Dim hdCSX As Single, hdCSY As Single
        hdRx = player.rx * _PI / 180.0
        hdRy = player.ry * _PI / 180.0
        hdRz = player.rz * _PI / 180.0
        hdAimPX = player.px + COS(hdRz)*COS(hdRy) * 20
        hdAimPY = player.py + (COS(hdRx)*SIN(hdRz)*COS(hdRy) + SIN(hdRx)*SIN(hdRy)) * 20
        hdAimPZ = player.pz + (SIN(hdRx)*SIN(hdRz)*COS(hdRy) - COS(hdRx)*SIN(hdRy)) * 20
        hdCPjX = hdAimPX * vpMat.m(0,0) + hdAimPY * vpMat.m(0,1) + hdAimPZ * vpMat.m(0,2) + vpMat.m(0,3)
        hdCPjY = hdAimPX * vpMat.m(1,0) + hdAimPY * vpMat.m(1,1) + hdAimPZ * vpMat.m(1,2) + vpMat.m(1,3)
        hdCPjW = hdAimPX * vpMat.m(3,0) + hdAimPY * vpMat.m(3,1) + hdAimPZ * vpMat.m(3,2) + vpMat.m(3,3)
        If hdCPjW > 0.001 Then
            hdCSX = (hdCPjX / hdCPjW + 1.0) * (scrW * 0.5)
            hdCSY = (1.0 - hdCPjY / hdCPjW) * (scrH * 0.5)
        Else
            hdCSX = scrW * 0.5 : hdCSY = scrH * 0.5
        End If
        hudRetX = hdCSX : hudRetY = hdCSY
        Dim hdXClr As Long
        hdXClr = _RGB(100, 255, 100)
        If slgExitT > 0 Then hdXClr = _RGBA(100, 255, 100, Int(255 * SLG_ExitCross!(slgExitT)))   ' fading in after a slingshot (#356)
        LINE (hdCSX - 7, hdCSY)-(hdCSX - 3, hdCSY), hdXClr
        LINE (hdCSX + 3, hdCSY)-(hdCSX + 7, hdCSY), hdXClr
        LINE (hdCSX, hdCSY - 5)-(hdCSX, hdCSY - 2), hdXClr
        LINE (hdCSX, hdCSY + 2)-(hdCSX, hdCSY + 5), hdXClr

        hdTR = 10
        For hdI = 1 To MAX_ENEMIES
            If enemies(hdI).active And enemies(hdI).px > player.px Then
                If Abs(player.py - enemies(hdI).py) < 3.5 And Abs(player.pz - enemies(hdI).pz) < 3.5 Then
                    hdPjX = enemies(hdI).px * vpMat.m(0,0) + enemies(hdI).py * vpMat.m(0,1) + enemies(hdI).pz * vpMat.m(0,2) + vpMat.m(0,3)
                    hdPjY = enemies(hdI).px * vpMat.m(1,0) + enemies(hdI).py * vpMat.m(1,1) + enemies(hdI).pz * vpMat.m(1,2) + vpMat.m(1,3)
                    hdPjW = enemies(hdI).px * vpMat.m(3,0) + enemies(hdI).py * vpMat.m(3,1) + enemies(hdI).pz * vpMat.m(3,2) + vpMat.m(3,3)
                    If hdPjW > 0.001 Then
                        hdTSX = (hdPjX / hdPjW + 1.0) * (scrW * 0.5)
                        hdTSY = (1.0 - hdPjY / hdPjW) * (scrH * 0.5)
                        If hdTSX >= hdTR And hdTSX < scrW - hdTR And hdTSY >= hdTR And hdTSY < scrH - hdTR Then
                            COLOR _RGB(255, 165, 40)
                            LINE (hdTSX - hdTR, hdTSY - hdTR)-(hdTSX - hdTR\2, hdTSY - hdTR)
                            LINE (hdTSX - hdTR, hdTSY - hdTR)-(hdTSX - hdTR, hdTSY - hdTR\2)
                            LINE (hdTSX + hdTR\2, hdTSY - hdTR)-(hdTSX + hdTR, hdTSY - hdTR)
                            LINE (hdTSX + hdTR, hdTSY - hdTR)-(hdTSX + hdTR, hdTSY - hdTR\2)
                            LINE (hdTSX - hdTR, hdTSY + hdTR\2)-(hdTSX - hdTR, hdTSY + hdTR)
                            LINE (hdTSX - hdTR, hdTSY + hdTR)-(hdTSX - hdTR\2, hdTSY + hdTR)
                            LINE (hdTSX + hdTR, hdTSY + hdTR\2)-(hdTSX + hdTR, hdTSY + hdTR)
                            LINE (hdTSX + hdTR\2, hdTSY + hdTR)-(hdTSX + hdTR, hdTSY + hdTR)
                        End If
                    End If
                End If
            End If
        Next hdI

        ' boss lock bracket (larger)
        If boss.active Then
            If Abs(player.py - boss.py) < 5.0 And Abs(player.pz - boss.pz) < 5.0 Then
                hdPjX = boss.px * vpMat.m(0,0) + boss.py * vpMat.m(0,1) + boss.pz * vpMat.m(0,2) + vpMat.m(0,3)
                hdPjY = boss.px * vpMat.m(1,0) + boss.py * vpMat.m(1,1) + boss.pz * vpMat.m(1,2) + vpMat.m(1,3)
                hdPjW = boss.px * vpMat.m(3,0) + boss.py * vpMat.m(3,1) + boss.pz * vpMat.m(3,2) + vpMat.m(3,3)
                If hdPjW > 0.001 Then
                    hdTSX = (hdPjX / hdPjW + 1.0) * (scrW * 0.5)
                    hdTSY = (1.0 - hdPjY / hdPjW) * (scrH * 0.5)
                    hdTR = 18
                    If hdTSX >= hdTR And hdTSX < scrW - hdTR And hdTSY >= hdTR And hdTSY < scrH - hdTR Then
                        COLOR _RGB(255, 60, 60)
                        LINE (hdTSX - hdTR, hdTSY - hdTR)-(hdTSX - hdTR\2, hdTSY - hdTR)
                        LINE (hdTSX - hdTR, hdTSY - hdTR)-(hdTSX - hdTR, hdTSY - hdTR\2)
                        LINE (hdTSX + hdTR\2, hdTSY - hdTR)-(hdTSX + hdTR, hdTSY - hdTR)
                        LINE (hdTSX + hdTR, hdTSY - hdTR)-(hdTSX + hdTR, hdTSY - hdTR\2)
                        LINE (hdTSX - hdTR, hdTSY + hdTR\2)-(hdTSX - hdTR, hdTSY + hdTR)
                        LINE (hdTSX - hdTR, hdTSY + hdTR)-(hdTSX - hdTR\2, hdTSY + hdTR)
                        LINE (hdTSX + hdTR, hdTSY + hdTR\2)-(hdTSX + hdTR, hdTSY + hdTR)
                        LINE (hdTSX + hdTR\2, hdTSY + hdTR)-(hdTSX + hdTR, hdTSY + hdTR)
                    End If
                End If
            End If
        End If
    End If

    ' score
    hdHiStr = "SCORE: " + LTRIM$(STR$(score))
    FONT_PrintAlpha fontPalette(9), backBuffer, hdHiStr, 4, 4, 255
    ' credits (#268): the dock's currency, separate from score
    FONT_PrintAlpha fontPalette(14), backBuffer, "$" + LTRIM$(STR$(credits)), 4 + (LEN(hdHiStr) + 1) * FONT_CHAR_W, 4, 255
    ' ship icons, bottom-left corner: one per ship, lost ones dim (#494)
    For hdJ = 1 To HUD_ShipSlots%
        UI_ShipIcon 3 + (hdJ - 1) * UI_SHIP_STEP, scrH - 13, (hdJ <= shipLives), 255
    Next hdJ

    ' dock abilities (#268): nova charges and roll readiness, above the ship icons
    Dim hdAbY As Integer, hdAbK As Integer, hdAbFill As Integer
    hdAbY = scrH - 30
    If novaMax > 0 Then
        If novaCharges > 0 Then hdAbK = 11 Else hdAbK = 8
        FONT_PrintAlpha fontPalette(hdAbK), backBuffer, "NOVA", 3, hdAbY, 255
        For hdAbK = 1 To novaMax
            If hdAbK <= novaCharges Then
                LINE (38 + (hdAbK - 1) * 7, hdAbY + 6)-(42 + (hdAbK - 1) * 7, hdAbY + 10), _RGB(150, 235, 255), BF
            Else
                LINE (38 + (hdAbK - 1) * 7, hdAbY + 6)-(42 + (hdAbK - 1) * 7, hdAbY + 10), _RGB(50, 70, 90), B
            End If
        Next hdAbK
        hdAbY = hdAbY - 16
    End If
    If rollCoolMax > 0 Then
        If rollCool = 0 Then hdAbK = 11 Else hdAbK = 8
        FONT_PrintAlpha fontPalette(hdAbK), backBuffer, "ROLL", 3, hdAbY, 255
        hdAbFill = INT(20 * (1 - rollCool / rollCoolMax))
        LINE (38, hdAbY + 6)-(59, hdAbY + 10), _RGB(15, 20, 30), BF
        If hdAbFill > 0 Then LINE (39, hdAbY + 7)-(38 + hdAbFill, hdAbY + 9), _RGB(150, 235, 255), BF
        LINE (38, hdAbY + 6)-(59, hdAbY + 10), _RGB(70, 90, 100), B
    End If

    ' gauges (#268): SH / LA / FU stacked top right, each bar as long as its capacity
    HUD_Gauge "SH", lives, shieldMax, 4, 1, 0
    HUD_Gauge "LA", laserEnergy, laserMax, 15, 2, 0
    HUD_Gauge "FU", fuelLevel, fuelMax, 26, 3, 0
    ' a power-up just filled SH or FU: blink a frame round that bar
    If hudFlashTimer > 0 Then
        If (hudFlashTimer \ 6) Mod 2 = 0 Then
            Dim hdFlY As Integer, hdFlLen As Integer, hdFlX As Integer
            hdFlX = scrW - 6 - UPG_BAR_MAX
            If hudFlashKind = 1 Then
                hdFlY = 4 + 4 : hdFlLen = UPG_BarLen%((shieldMax))
            Else
                hdFlY = 26 + 4 : hdFlLen = UPG_BarLen%(fuelMax)
            End If
            LINE (hdFlX - 1, hdFlY - 1)-(hdFlX + hdFlLen + 3, hdFlY + 7), HUD_GaugeClr&(hudFlashKind, 1, 1, -1), B
        End If
        hudFlashTimer = hudFlashTimer - 1
    End If
    ' low shields (#568): a red frame round SH blinks in time with the alarm
    If alrBlink And gameState = GS_PLAYING Then
        Dim hdLsX As Integer, hdLsLen As Integer
        hdLsX = scrW - 6 - UPG_BAR_MAX : hdLsLen = UPG_BarLen%((shieldMax))
        LINE (hdLsX - 1, 7)-(hdLsX + hdLsLen + 3, 15), HUD_GaugeClr&(1, 0, 1, 0), B
        LINE (hdLsX - 2, 6)-(hdLsX + hdLsLen + 4, 16), HUD_GaugeClr&(1, 0, 1, 0), B
    End If
    ' imminent impact (#568): the screen edge flashes red, fading
    If alrEdgeT > 0 And gameState = GS_PLAYING And deathTimer = 0 Then
        Dim hdEdI As Integer
        For hdEdI = 0 To 5
            LINE (hdEdI, hdEdI)-(scrW - 1 - hdEdI, scrH - 1 - hdEdI), _RGBA(255, 40, 30, Int(170 * alrEdgeT / ALR_EDGE_FRAMES * (6 - hdEdI) / 6)), B
        Next hdEdI
    End If

    ' boss HP bar
    If boss.active Then
        FONT_PrintAlpha fontPalette(14), backBuffer, "BOSS", scrW\2 - 88, scrH - 18, 255
        IF bossMaxHP > 0 THEN hdBossHPBar = INT((boss.hp / bossMaxHP) * 100)
        LINE (scrW/2 - 52, scrH - 14)-(scrW/2 + 52, scrH - 5), _RGB(15, 20, 30), BF
        If hdBossHPBar > 0 And bossShieldT > 0 Then
            LINE (scrW/2 - 51, scrH - 13)-(scrW/2 - 51 + hdBossHPBar, scrH - 6), _RGB(40, 170, 230), BF
            LINE (scrW/2 - 51, scrH - 13)-(scrW/2 - 51 + hdBossHPBar, scrH - 12), _RGB(170, 235, 255), BF
        ElseIf hdBossHPBar > 0 Then
            LINE (scrW/2 - 51, scrH - 13)-(scrW/2 - 51 + hdBossHPBar, scrH - 6), _RGB(220, 40, 40), BF
            LINE (scrW/2 - 51, scrH - 13)-(scrW/2 - 51 + hdBossHPBar, scrH - 12), _RGB(255, 110, 110), BF
        End If
        LINE (scrW/2 - 52, scrH - 14)-(scrW/2 + 52, scrH - 5), _RGB(70, 90, 100), B
    End If

    ' boss warning flash
    If boss.warnTimer > 0 And boss.active = 0 Then
        If (boss.warnTimer Mod 18) < 9 Then
            FONT_PrintCenteredAlpha fontPalette(14), backBuffer, "! WARNING !", scrH\2 - 10, scrW, 255
            FONT_PrintCenteredAlpha fontPalette(14), backBuffer, "BOSS INCOMING", scrH\2 + 8, scrW, 255
        End If
    End If

    ' score pop — floats upward, fades
    If scorePopTimer > 0 Then
        hdPartFade = scorePopTimer / 30.0
        Dim hdPopAlpha As Integer
        hdPopAlpha = INT(hdPartFade * 255)
        If hdPopAlpha > 255 Then hdPopAlpha = 255
        FONT_PrintCenteredAlpha fontPalette(14), backBuffer, "+" + LTRIM$(STR$(scorePopVal)), INT(scorePopY), scrW, hdPopAlpha
        scorePopY = scorePopY - 0.5
        scorePopTimer = scorePopTimer - 1
    End If

    ' power-up pop: its own line and colour, so kill pops don't overwrite it
    If pupPopTimer > 0 Then
        Dim hdPupA As Integer
        hdPupA = INT(pupPopTimer / 30.0 * 255)
        If hdPupA > 255 Then hdPupA = 255
        FONT_PrintCenteredAlpha fontPalette(pupPopPal), backBuffer, pupPopTxt, INT(pupPopY), scrW, hdPupA
        pupPopY = pupPopY - 0.4
        pupPopTimer = pupPopTimer - 1
    End If

    ' hi score — lower-right, always visible during play
    hdHiStr = "HI: " + LTRIM$(STR$(highScore))
    FONT_PrintAlpha fontPalette(8), backBuffer, hdHiStr, scrW - LEN(hdHiStr) * FONT_CHAR_W - 2, scrH - FONT_CHAR_H, 255

    ' parsec-to-destination gauge — asteroid field only
    If levelType = LEVEL_ASTEROID Then
        Dim hdPPct As Single, hdPPSC As Integer, hdPFill As Integer
        Dim hdPClr As Long, hdPStr As String, hdPX As Integer
        Dim hdAstDur As Single
        If settingNerf Then hdAstDur = ASTFIELD_DURATION * NERF_FACTOR Else hdAstDur = ASTFIELD_DURATION
        hdPPct = 1.0 - (tt - astFieldStart) / hdAstDur
        If hdPPct < 0.0 Then hdPPct = 0.0
        If hdPPct > 1.0 Then hdPPct = 1.0
        hdPPSC = INT(hdPPct * astParsecs)
        hdPStr = LTRIM$(STR$(hdPPSC)) + " PSC"
        hdPX = scrW\2 - 56
        FONT_PrintAlpha fontPalette(11), backBuffer, hdPStr, hdPX, scrH - 16, 255
        hdPFill = INT(hdPPct * 50)
        LINE (scrW\2 + 4, scrH - 14)-(scrW\2 + 56, scrH - 5), _RGB(15, 20, 30), BF
        If hdPFill > 0 Then
            hdPClr = _RGB(60, 160, 255)
            LINE (scrW\2 + 5, scrH - 13)-(scrW\2 + 5 + hdPFill, scrH - 6), hdPClr, BF
            LINE (scrW\2 + 5, scrH - 13)-(scrW\2 + 5 + hdPFill, scrH - 12), _RGB(140, 210, 255), BF
        End If
        LINE (scrW\2 + 4, scrH - 14)-(scrW\2 + 56, scrH - 5), _RGB(70, 90, 100), B
    End If

    ' death pause: "SHIP DESTROYED" banner
    If deathTimer > 0 And gameState = GS_PLAYING Then
        hdThrobBright = INT(160 + 95 * SIN(tt * 18))
        FONT_PrintCenteredAlpha fontPalette(4), backBuffer, "SHIP DESTROYED", scrH \ 2, scrW, hdThrobBright
    End If

    ' invincibility lead-in: "GET READY"
    If invTimer > 0 And deathTimer = 0 And gameState = GS_PLAYING Then
        hdThrobBright = INT(160 + 95 * SIN(tt * 10))
        FONT_PrintCenteredAlpha fontPalette(14), backBuffer, "GET READY", scrH * 2 \ 3, scrW, hdThrobBright
    End If

End Sub

' Ship slots in a row of ship icons: the 3 a run starts with, more if --ships gave more.
Function HUD_ShipSlots%
    HUD_ShipSlots% = 3
    If shipLives > 3 Then HUD_ShipSlots% = shipLives
End Function

' Win tally on the title after the outro (#268, #494): the leftover credits, then the ships left
' (an icon per ship, lit as its points count up), counted up into the final score, then fading
' out. CR_CashOutWin and CR_ShipBonusWin set crTallyTimer; a line shows only for a bonus it has.
Sub HUD_RunTally
    Dim hdtE As Integer, hdtCr As Long, hdtSh As Long, hdtA As Integer
    Dim hdtRows As Integer, hdtY As Integer, hdtShStart As Integer, hdtK As Integer
    Dim hdtTxt As String, hdtX As Integer, hdtHW As Integer, hdtEgg As String
    Dim hdtStory As String
    If crTallyTimer <= 0 Then Exit Sub
    crTallyTimer = crTallyTimer - 1
    hdtE = crTallyLen - crTallyTimer
    hdtRows = 2
    If crBonusCredits > 0 Then
        hdtRows = hdtRows + 1 : hdtShStart = CR_TALLY_STEP
        hdtCr = Int(crBonusPts * HUD_TallyFrac!(hdtE))
    End If
    If crShipPts > 0 Then
        hdtRows = hdtRows + 1
        hdtSh = Int(crShipPts * HUD_TallyFrac!(hdtE - hdtShStart))
    End If
    ' an easter-egg run (#378): one more line, under the score, and a panel wide enough for it
    hdtEgg = CR_EggLine$ : hdtHW = 90
    If Len(hdtEgg) > 0 Then hdtRows = hdtRows + 1 : hdtHW = 98
    ' a won Story (#559): the attempts and ships lost it took, on one more line under the score
    If runMode = MODE_STORY Then hdtStory = "ATTEMPTS " + LTrim$(Str$(storyAttempts)) + "   DEATHS " + LTrim$(Str$(storyDeaths))
    If Len(hdtStory) > 0 Then hdtRows = hdtRows + 1 : hdtHW = 98
    hdtA = 255
    If crTallyTimer < 40 Then hdtA = Int(255 * crTallyTimer / 40)
    _Dest backBuffer
    hdtY = 190 - 7 - 17 * hdtRows   ' the bottom stays at 190, above the title's prompt band (y 196)
    UI_PanelFade scrW \ 2 - hdtHW, hdtY, scrW \ 2 + hdtHW, 190, hdtA
    hdtY = hdtY + 4
    UI_TextCentered 11, "MISSION COMPLETE", hdtY, hdtA
    If crBonusCredits > 0 Then
        hdtY = hdtY + 17
        UI_TextCentered 14, "CREDITS BONUS +" + LTrim$(Str$(hdtCr)), hdtY, hdtA
    End If
    If crShipPts > 0 Then
        hdtY = hdtY + 17
        ' centred on its final width, so the line holds still while the total counts up
        hdtTxt = " x " + LTrim$(Str$(crShipRate)) + " +"
        hdtX = (scrW - (crShipCount * UI_SHIP_STEP - 1) - (Len(hdtTxt) + Len(LTrim$(Str$(crShipPts)))) * FONT_CHAR_W) \ 2
        For hdtK = 1 To crShipCount
            UI_ShipIcon hdtX + (hdtK - 1) * UI_SHIP_STEP, hdtY + 2, (hdtSh >= hdtK * crShipRate), hdtA
        Next hdtK
        UI_Text 14, hdtTxt + LTrim$(Str$(hdtSh)), hdtX + crShipCount * UI_SHIP_STEP - 1, hdtY, hdtA
    End If
    UI_TextCentered 9, "FINAL SCORE " + LTrim$(Str$(score - crBonusPts - crShipPts + hdtCr + hdtSh)), hdtY + 17, hdtA
    If Len(hdtEgg) > 0 Then UI_TextCentered 12, hdtEgg, hdtY + 34, hdtA : hdtY = hdtY + 17
    If Len(hdtStory) > 0 Then UI_TextCentered 8, hdtStory, hdtY + 34, hdtA
End Sub

' How far a tally line has counted up, hdtfE frames after it started: 0 to 1 over CR_TALLY_STEP.
Function HUD_TallyFrac! (hdtfE As Integer)
    HUD_TallyFrac! = 0
    If hdtfE <= 0 Then Exit Function
    HUD_TallyFrac! = 1
    If hdtfE < CR_TALLY_STEP Then HUD_TallyFrac! = hdtfE / CR_TALLY_STEP
End Function

' Gauge colour by kind (1 shield, 2 laser, 3 fuel) and how full it is; hgcHi = the 1px top highlight.
' The shield's steps are the alerts' (waves.ini alert_step_hi / alert_step_lo, #568).
Function HUD_GaugeClr& (hgcKind As Integer, hgcVal As Single, hgcCap As Single, hgcHi As Integer)
    Select Case hgcKind
        Case 1
            If hgcHi Then
                HUD_GaugeClr& = _RGB(180, 255, 190)
            ElseIf hgcVal * 100 > hgcCap * alrStepHi Then
                HUD_GaugeClr& = _RGB(50, 210, 60)
            ElseIf hgcVal * 100 > hgcCap * alrStepLo Then
                HUD_GaugeClr& = _RGB(235, 190, 15)
            Else
                HUD_GaugeClr& = _RGB(240, 50, 35)
            End If
        Case 2
            If hgcHi Then
                HUD_GaugeClr& = _RGB(200, 235, 255)
            ElseIf hgcVal > hgcCap * 0.3 Then
                HUD_GaugeClr& = _RGB(60, 180, 255)
            Else
                HUD_GaugeClr& = _RGB(255, 140, 20)
            End If
        Case Else
            If hgcHi Then
                HUD_GaugeClr& = _RGB(255, 230, 130)
            ElseIf hgcVal > hgcCap * 0.4 Then
                HUD_GaugeClr& = _RGB(230, 180, 30)
            Else
                HUD_GaugeClr& = _RGB(255, 80, 20)
            End If
    End Select
End Function

' One capacity bar with its top-left corner at (hbX, hbY), 7px tall, UPG_BarLen% long for
' hbCap; hbGhostCap > hbCap outlines the extra length that capacity would add (dock preview).
Sub HUD_Bar (hbX As Integer, hbY As Integer, hbVal As Single, hbCap As Single, hbKind As Integer, hbGhostCap As Single)
    Dim hbLen As Integer, hbFill As Integer, hbGLen As Integer
    hbLen = UPG_BarLen%(hbCap)
    hbFill = UPG_BarFill%(hbVal, hbCap)
    If hbGhostCap > hbCap Then
        hbGLen = UPG_BarLen%(hbGhostCap)
        If hbGLen > hbLen Then Line (hbX + hbLen + 2, hbY)-(hbX + hbGLen + 2, hbY + 6), _RGB(0, 210, 255), B
    End If
    Line (hbX, hbY)-(hbX + hbLen + 2, hbY + 6), _RGB(15, 20, 30), BF
    If hbFill > 0 Then
        Line (hbX + 1, hbY + 1)-(hbX + 1 + hbFill, hbY + 5), HUD_GaugeClr&(hbKind, hbVal, hbCap, 0), BF
        Line (hbX + 1, hbY + 1)-(hbX + 1 + hbFill, hbY + 2), HUD_GaugeClr&(hbKind, hbVal, hbCap, -1), BF
    End If
    Line (hbX, hbY)-(hbX + hbLen + 2, hbY + 6), _RGB(70, 90, 100), B
End Sub

' A HUD gauge row: label then bar, left-aligned in a column wide enough for the longest bar.
Sub HUD_Gauge (hgLbl As String, hgVal As Single, hgCap As Single, hgY As Integer, hgKind As Integer, hgGhostCap As Single)
    Dim hgBX As Integer
    hgBX = scrW - 6 - UPG_BAR_MAX
    FONT_PrintAlpha fontPalette(9), backBuffer, hgLbl, hgBX - 18, hgY, 255
    HUD_Bar hgBX, hgY + 4, hgVal, hgCap, hgKind, hgGhostCap
End Sub
