' cantina_dock_test.bas -- the cantina entered from a dock of a run (src/state/cantinadock.bas, #611)
'
' Plays input scripts through the real input path into the real dock (DOCK_Frame%), cantina
' (CAN_Frame%, CAN_DockResult) and dish shift, as DOCK_Update and CAN_Update run them, with the shipped
' numbers: the CANTINA row and the way back with the visit intact, the pay reaching the credits once,
' one paid shift per dock, the next dock's shift, clocking out, WORK A SHIFT in the stranded dialog and
' its pay covering the gap, the venue of the dock's own planet, wages kept out of the score, and a Story save and resume round a shift.
'
' Build: ./tools/buildqb tests/cantina_dock_test.bas
' Run:   builds/cantina_dock_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/economy.ini':'CFGECONOMY'
$EMBED:'assets/config/upgrades.ini':'CFGUPGRADES'
$EMBED:'assets/config/abilities.ini':'CFGABILITIES'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/config/gigs.ini':'CFGGIGS'
$EMBED:'assets/payslip_deductions.txt':'SLIPCUTS'
$EMBED:'assets/payslip_smallprint.txt':'SLIPNOTES'
$EMBED:'assets/config/venues.ini':'CFGVENUES'
$EMBED:'assets/gametext.txt':'GAMETEXT'
$EMBED:'assets/gamevalues.ini':'GAMEVALUES'

Dim Shared cdLogs As Integer, cdLog As String, cdMore As String, cdLeftSeen As Long, cdSaves As Integer
Sub DBG_Print (cdDbg As String) : End Sub
Sub TELEM_UpgradeBought (cduItem As String, cduLevel As Integer, cduPrice As Long) : End Sub
Sub TELEM_ShipBonus (cdsS As Integer, cdsR As Long, cdsP As Long) : End Sub
Sub TELEM_RunFlag (cdrR As String, cdrL As Integer) : End Sub
Sub TELEM_FuelBought (cdfA As Integer, cdfP As Long, cdfU As Single, cdfM As Single, cdfC As Integer) : End Sub
Sub TELEM_ShieldBought (cdbA As Integer, cdbP As Long, cdbC As Integer) : End Sub
Sub TELEM_NoteFire (cdnM As Integer) : End Sub
Sub TELEM_NoteDodge : End Sub
Sub TELEM_NoteArmour (cdnN As Integer) : End Sub
Sub TELEM_PlayerDamaged : End Sub
Sub TELEM_PlayerDeath : End Sub
Sub TELEM_BossDamage (cdbdD As Integer, cdbdL As Integer) : End Sub
Sub TELEM_SessionEnd : End Sub
Sub TELEM_ShiftEnd (cdtEnd As String, cdtJob As String, cdtFrom As String, cdtFrames As Long, cdtTotal As Integer, cdtBroken As Integer, cdtGap As Long, cdtPay As Long, cdtMore As String)
    cdLogs = cdLogs + 1 : cdMore = cdtMore
    cdLog = cdtJob + " " + cdtFrom + " " + cdtEnd + Str$(cdtTotal) + Str$(cdtBroken) + Str$(cdtGap) + Str$(cdtPay)
End Sub
Sub SND_Hit : End Sub
Sub SND_Death : End Sub
Sub SND_Shoot : End Sub
Dim Shared fxShakeTimer As Integer, fxFlashTimer As Integer, seqRunActive As Integer, xpIdPlayer As Integer
Sub XP_Spawn (cdxI As Integer, cdxX As Single, cdxY As Single, cdxZ As Single, cdxVX As Single, cdxVY As Single, cdxVZ As Single, cdxS As Single) : End Sub
Dim Shared cdQuote As Single, cdLeast As Single
Function LVC_Quote! (cdqN As Integer) : LVC_Quote! = cdQuote : End Function
Function LVC_Least! (cdmN As Integer) : LVC_Least! = cdLeast : End Function

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/inputscript.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/sys/gametext.bas'
'$INCLUDE:'../src/gameplay/credits.bas'
'$INCLUDE:'../src/gameplay/upgrades.bas'
'$INCLUDE:'../src/sys/storylogic.bas'
'$INCLUDE:'../src/gameplay/supplies.bas'
'$INCLUDE:'../src/3d/camrig.bas'
'$INCLUDE:'../src/gameplay/player.bas'
'$INCLUDE:'../src/sys/menunav.bas'
'$INCLUDE:'../src/state/pauselogic.bas'
'$INCLUDE:'../src/state/docklogic.bas'
'$INCLUDE:'../src/2d/backdrop.bas'
'$INCLUDE:'../src/gameplay/giglogic.bas'
'$INCLUDE:'../src/gameplay/dishlogic.bas'
'$INCLUDE:'../src/gameplay/ridelogic.bas'
'$INCLUDE:'../src/state/venuelogic.bas'
'$INCLUDE:'../src/state/cantinalogic.bas'
'$INCLUDE:'../src/state/cantinadock.bas'

Sub TELEM_CreditBonus (cdcC As Long, cdcR As Double, cdcP As Long)
    cdLeftSeen = credits
End Sub

' GAME_StoryShiftPaid (game.bas) without the file and the telemetry.
Sub GAME_StoryShiftPaid (cdgPay As Long)
    If runMode <> MODE_STORY Then Exit Sub
    If STORY_KeepShift%(cdgPay) Then cdSaves = cdSaves + 1
End Sub

Dim Shared cdPassed As Integer, cdFailed As Integer
Dim Shared cdFrameN As Long, cdRes As Integer

Sub CD_Assert (cdaCond As Integer, cdaName As String)
    If cdaCond Then
        Print "PASS  " + cdaName
        cdPassed = cdPassed + 1
    Else
        Print "FAIL  " + cdaName
        cdFailed = cdFailed + 1
    End If
End Sub

' One frame of whichever screen is up, with a key down ("" for none). cdRes keeps the last result that
' wasn't nothing.
Sub CD_Frame (cdfKey As String)
    Dim cdfR As Integer, cdfAt As String
    cdFrameN = cdFrameN + 1
    ISC_Clear
    iscActive = -1
    If cdfKey <> "" Then
        cdfAt = LTrim$(Str$(cdFrameN))
        If ISC_ParseLine%(cdfAt + " " + cdfAt + " " + cdfKey) = 0 Then CD_Assert 0, "script line for " + cdfKey + ": " + iscError
    End If
    KEY_FrameBegin
    ISC_Apply cdFrameN, held()
    If gameState = GS_DOCK Then
        cdfR = DOCK_Frame%
        If cdfR <> DOCK_NONE Then cdRes = cdfR
        If cdfR = DOCK_VISIT Or cdfR = DOCK_SHIFT Then CAN_OpenAtDock (cdfR = DOCK_SHIFT) : gameState = GS_CANTINA
    Else
        cdfR = CAN_Frame%
        If cdfR <> CAN_NONE Then cdRes = cdfR
        CAN_DockResult cdfR
        If cdfR = CAN_LEAVE Or cdfR = CAN_OUT Then CAN_CloseAtDock
    End If
End Sub

Sub CD_Press (cdpKeys As String)
    Dim cdpI As Integer
    For cdpI = 1 To GIG_Parts%(cdpKeys, " ")
        CD_Frame GIG_Part$(cdpKeys, " ", cdpI)
        CD_Frame ""
    Next cdpI
End Sub

' A new visit to dock cdoDock with cdoCr credits and cdoFuel fuel, as the sequence opens it.
Sub CD_Dock (cdoDock As Integer, cdoCr As Long, cdoFuel As Single)
    levelNum = cdoDock : credits = cdoCr : fuelLevel = cdoFuel : lives = shieldMax
    If runMode = MODE_STORY Then STORY_Capture levelNum
    DOCK_Open
    gameState = GS_DOCK
    CD_Frame ""
End Sub

Sub CD_NewRun (cdnDiff As String)
    Dim cdnOk As Integer
    DLV_Use cdnDiff
    cdnOk = UPG_Load% : cdnOk = SUP_Load%
    UPG_Reset : CR_ResetRun
    score = 0 : shipLives = 3 : cdLogs = 0 : cdLog = "" : cdSaves = 0
End Sub

' The shift to its payslip; cdwGood handles every plate, else nothing is touched.
Sub CD_Work (cdwGood As Integer)
    Dim cdwI As Integer, cdwKey As String
    For cdwI = 1 To 6000
        If canPhase = CAN_SLIP Then Exit For
        cdwKey = ""
        If cdwGood And dishT > 0 And dishNext <= dishCount Then
            If DISH_InWindow%(dishNext) Then
                Select Case dishKind(dishNext)
                    Case DISH_CRUSTY : cdwKey = "LEFT"
                    Case DISH_BUBBLY : cdwKey = "DOWN"
                    Case DISH_CLEAN : cdwKey = "RIGHT"
                End Select
            End If
        End If
        CD_Frame cdwKey
    Next cdwI
End Sub

' The ride to its payslip with no key pressed: straight on, into whatever is in the way.
Sub CD_Ride
    Dim cdrI As Integer
    For cdrI = 1 To 6000
        If canPhase = CAN_SLIP Then Exit For
        CD_Frame ""
    Next cdrI
End Sub

' The dish shift at the dock, from its CANTINA row, and back in the room: what the cook says.
Function CD_DishWord$
    Dim cddI As Integer
    CD_Press "UP UP ENTER RIGHT RIGHT ENTER"
    canListSel = 0
    CD_Press "ENTER"
    CD_Work 0
    For cddI = 1 To 300
        If CAN_SlipReady% Then Exit For
        CD_Frame ""
    Next cddI
    CD_Press "ENTER"
    CD_DishWord$ = canSayKey
End Function

' From the payslip back to the room and out to the dock.
Sub CD_GoBack
    Dim cdbI As Integer
    For cdbI = 1 To 300
        If CAN_SlipReady% Then Exit For
        CD_Frame ""
    Next cdbI
    CD_Press "ENTER"
    CD_Press "PAD_B"
End Sub

' STORY_Lines$ read back as a fresh launch of the game would.
Sub CD_Reload
    Dim cdlTxt As String, cdlP As Integer, cdlE As Integer, cdlL As String, cdlOk As Integer
    cdlTxt = STORY_Lines$
    STORY_ParseBegin
    cdlP = 1
    Do While cdlP <= Len(cdlTxt)
        cdlE = InStr(cdlP, cdlTxt, Chr$(10))
        cdlL = Mid$(cdlTxt, cdlP, cdlE - cdlP)
        cdlOk = STORY_ParseKey%(Left$(cdlL, InStr(cdlL, "=") - 1), Mid$(cdlL, InStr(cdlL, "=") + 1))
        cdlP = cdlE + 1
    Loop
    STORY_ParseDone
End Sub

Print "=== cantina_dock_test ==="
Print ""
GTEXT_LoadVars _Embedded$("GAMEVALUES")
GTEXT_Load _Embedded$("GAMETEXT")
cfgDifficulty = CFG_Parse$(_Embedded$("CFGDIFFICULTY"))
cfgEconomy = CFG_Parse$(_Embedded$("CFGECONOMY"))
cfgUpgrades = CFG_Parse$(_Embedded$("CFGUPGRADES"))
cfgAbilities = CFG_Parse$(_Embedded$("CFGABILITIES"))
cfgGigs = CFG_Parse$(_Embedded$("CFGGIGS"))
CD_Assert DLV_Load% <> 0, "difficulty levels load"
DLV_Use "normal"
CD_Assert VEN_Load%(_Embedded$("CFGVENUES")) <> 0, "venues.ini loads (" + venLoadErr + ")"
CD_Assert UPG_Load% <> 0 And SUP_Load% <> 0 And GIG_Load% <> 0 And DISH_Load% <> 0 And RIDE_Load% <> 0, "the config files load"
GIG_LoadLists _Embedded$("SLIPCUTS"), _Embedded$("SLIPNOTES")
shiftJobsAll = GIG_Bit%(gigN + 1) - 1
cdQuote = 72.9 : cdLeast = 36.3
Dim cdI As Integer, cdJ As Integer, cdK As Integer, cdG As Integer, cdN As Long, cdBad As Long, cdPay As Long, cdText As String, cdOk As Integer
cdG = GIG_Find%("dishes")

Print "--- in and out of the cantina ---"
CD_NewRun "normal"
CD_Dock 2, 400, 30
CD_Press "LEFT UP UP"
CD_Assert dockSel = DOCK_CANTINA And dockAmt(SUP_FUEL) = 60, "two up from REFUEL: the CANTINA row, above LAUNCH"
cdText = CAN_DockText$
CD_Assert InStr(cdText, "$150") > 0 And Len(cdText) <= 25 And Len(CFG_Get$(cfgGigs, "dock_info")) <= 25 And Len(CFG_Get$(cfgGigs, "dock_info")) > 0, "its info line names the best pay: " + cdText
cdN = dockFrames
CD_Press "ENTER"
CD_Assert gameState = GS_CANTINA And canPhase = CAN_ROOM And canDone = 0 And canDock = 2 And canGap = 0, "ENTER opens the room, with a job on the board and no gap"
CD_Press "PAD_B"
CD_Assert gameState = GS_DOCK And levelNum = 2, "pad B: the same dock again"
CD_Assert dockSel = DOCK_CANTINA And dockAmt(SUP_FUEL) = 60 And credits = 400 And fuelLevel = 30, "its cursor, amount, credits and fuel are untouched"
CD_Assert dockCredIn = 400 And dockFrames >= cdN And InStr(DOCK_TallyStr$(2), "cantina") > 0 And dockMsg = "", "and it is the same visit, with no message"
CD_Assert InStr(DOCK_TallyStr$(3), "cantina") = 0 And cdLogs = 0, "the row is no purchase, and no shift is logged"

Print "--- the pay reaches the credits, once ---"
CD_Press "ENTER RIGHT RIGHT ENTER"
CD_Assert canPhase = CAN_ROOM And canList And canListSel = 0, "the board has the list of jobs, on the first"
CD_Press "ENTER"
CD_Assert canPhase = CAN_JOB And gigId(canGig) = "dishes", "which starts the shift"
CD_Work 0
CD_Assert canPhase = CAN_SLIP And canPay = 75 And credits = 475 And creditsEarned = 75, "every plate broken: the payslip says 75 and the credits go from 400 to 475"
CD_Assert cdLogs = 1 And cdLog = "dishes board done 46 46 0 75", "logged once (" + cdLog + ")"
For cdI = 1 To 300 : CD_Frame "" : Next cdI
CD_Assert credits = 475 And cdLogs = 1, "the payslip staying up pays no more"
CD_Press "ENTER"
CD_Assert canPhase = CAN_ROOM And CAN_JobOpen%(1) = 0 And CAN_JobOpen%(2) And canDone = 0 And credits = 475, "back in the room, the dishes are done and the delivery is open"
CD_Press "ENTER"
CD_Assert canList And canListSel = 1, "the list opens on the job left"
CD_Press "UP ENTER"
CD_Assert canPhase = CAN_ROOM And canList = 0 And Left$(canSayKey, 12) = "cantina_done" And credits = 475, "the dishes give no second shift, only the cook's word"
CD_Press "PAD_B"
CD_Assert gameState = GS_DOCK And credits = 475 And dockMsg = "SHIFT PAID $75" And dockMsgBad = 0, "the dock says " + dockMsg
CD_Assert dockAmt(SUP_FUEL) = 70, "the amounts are reckoned again, as after a purchase"

Print "--- one paid shift of each job per dock ---"
cdOk = CR_PayShift%(75, 2, 1)
CD_Assert cdOk = 0 And credits = 475 And InStr(CAN_DockText$, "$150") > 0, "a second pay for the dishes is refused; the row still has work: " + CAN_DockText$
CD_Press "ENTER"
CD_Assert canPhase = CAN_ROOM And CAN_JobOpen%(1) = 0 And CAN_JobOpen%(2), "coming back in, the dishes are still done"
CD_Press "RIGHT ENTER ENTER"
CD_Assert canPhase = CAN_JOB And gigId(canGig) = "ride" And canSayKey <> "", "the cook at the bar hands over the delivery"
CD_Ride
cdPay = canPay
CD_Assert canPhase = CAN_SLIP And cdPay = GIG_Pay&(2, RIDE_Bad%, 0) And credits = 475 + cdPay, "it pays too: $" + LTrim$(Str$(cdPay))
CD_Assert cdLogs = 2 And cdLog = "ride board done 6" + Str$(rideLost) + " 0" + Str$(cdPay) And InStr(cdMore, "|warm=") = 1 And InStr(cdMore, "|crashes=") > 0 And InStr(cdMore, "|skids=") > 0 And InStr(cdMore, "|late=") > 0 And InStr(cdMore, "|stars=") > 0, "logged with its own keys (" + cdLog + cdMore + ")"
CD_GoBack
CD_Assert gameState = GS_DOCK And dockMsg = "SHIFT PAID $" + LTrim$(Str$(cdPay)), "the dock says " + dockMsg
CD_Assert CAN_DockText$ = CFG_Get$(cfgGigs, "dock_done") And Len(CAN_DockText$) <= 25 And Len(CAN_DockText$) > 0, "and that nothing is left: " + CAN_DockText$
CD_Press "ENTER"
CD_Assert canPhase = CAN_ROOM And canDone, "coming back in, no job is open"
CD_Press "RIGHT RIGHT ENTER"
CD_Assert canPhase = CAN_ROOM And canList = 0 And credits = 475 + cdPay, "and the board starts nothing"
CD_Press "PAD_B"
cdOk = CR_PayShift%(75, 2, 1) Or CR_PayShift%(75, 2, 2)
CD_Assert dockMsg = "" And cdOk = 0 And credits = 475 + cdPay, "a second pay for either is refused"
credits = 475

Print "--- the next dock has a shift again ---"
CD_Dock 3, credits, 30
CD_Press "UP UP ENTER"
CD_Assert gameState = GS_CANTINA And canDoneJobs = 0, "dock 3: both jobs are open"
CD_Press "RIGHT RIGHT ENTER ENTER"
CD_Work -1
CD_Assert canBad = 0 And canPay = 150 And credits = 625, "a perfect shift pays 150"
CD_GoBack
CD_Assert gameState = GS_DOCK And shiftPaidDock = 3, "and dock 3 has paid"
CR_ResetRun
CD_Assert shiftPaidDock = 0 And shiftPaidJobs = 0 And creditsWages = 0, "a new run starts with no shift worked"
CD_NewRun "hard"
CD_Dock 1, 0, 100
CD_Press "UP UP ENTER RIGHT RIGHT ENTER ENTER"
CD_Work 0
CD_Assert credits = DLV_Round&(75, DLV_M!("credits")), "on hard the pay is x the credits multiplier ($" + LTrim$(Str$(credits)) + ")"

Print "--- clocking out ---"
CD_NewRun "normal"
CD_Dock 2, 100, 50
CD_Press "UP UP ENTER RIGHT RIGHT ENTER ENTER"
For cdI = 1 To 200 : CD_Frame "" : Next cdI
CD_Press "PAD_Y DOWN ENTER"
CD_Assert canPhase = CAN_ROOM And canDone = 0 And credits = 100 And shiftPaidDock = 0, "CLOCK OUT pays nothing and leaves the job on the board"
CD_Assert cdLogs = 1 And Left$(cdLog, 17) = "dishes board quit" And Right$(cdLog, 2) = " 0", "logged as quit, pay 0 (" + cdLog + ")"
CD_Press "PAD_B"
CD_Assert gameState = GS_DOCK And dockMsg = "", "the dock has nothing to say"
CD_Press "ENTER RIGHT ENTER DOWN ENTER"
For cdI = 1 To 400 : CD_Frame "" : Next cdI
CD_Press "PAD_Y DOWN ENTER"
CD_Assert canPhase = CAN_ROOM And CAN_JobOpen%(2) And credits = 100 And canSayKey = "cantina_returned1", "a ride given up pays nothing and stays open; the cook gets his bag back"
CD_Assert cdLogs = 2 And Left$(cdLog, 15) = "ride board quit" And Right$(cdLog, 2) = " 0" And Right$(cdMore, 8) = "|stars=0", "and is logged as quit (" + cdLog + cdMore + ")"
CD_Press "RIGHT ENTER ENTER"
CD_Work 0
CD_Assert credits = 175 And cdLogs = 3, "a later shift at the same dock is still paid"

Print "--- stranded: WORK A SHIFT ---"
CD_NewRun "normal"
CD_Dock 2, 0, 10
CD_Press "L"
CD_Assert dockAsk And DOCK_AskRows% = 3 And DOCK_AskAct%(0) = DOCK_ANS_WORK And DOCK_AskAct%(1) = DOCK_ANS_BURN And DOCK_AskAct%(2) = DOCK_ANS_EKE, "with ships to spare: WORK A SHIFT, BURN, EKE"
CD_Press "UP"
CD_Assert dockAskSel = 2, "UP from the first goes round to the last"
CD_Press "DOWN DOWN"
CD_Assert dockAskSel = 1, "DOWN twice: BURN"
CD_Press "UP ENTER"
CD_Assert gameState = GS_CANTINA And canPhase = CAN_ROOM And canList And canListSel = 0, "WORK A SHIFT opens the list of jobs at once"
CD_Press "ENTER"
CD_Assert canPhase = CAN_JOB And canFromRoom And canGap = 76, "the job covers the gap: 27 fuel at $2.80 is a gap of 76 (" + LTrim$(Str$(canGap)) + ")"
CD_Work 0
CD_Assert canPay = 86 And credits = 86 And cdLog = "dishes stranded done 46 46 76 86", "every plate broken still pays the gap and a tip of 10 (" + cdLog + ")"
For cdI = 1 To 200 : CD_Frame "" : Next cdI
CD_Press "ENTER ENTER"
CD_Assert canPhase = CAN_ROOM And canList And canListSel = 1 And canGap = 0, "the gap is covered, so the other job would pay the plain wage"
CD_Press "PAD_B PAD_B"
CD_Assert gameState = GS_DOCK And dockAsk = 0 And SUP_Stranded% = 0, "back at the dock, no longer stranded, the dialog closed"
CD_Press "L"
CD_Assert cdRes = DOCK_SHORT And dockSel = DOCK_REFUEL And dockAmt(SUP_FUEL) = 27, "LAUNCH points at the fuel to buy"
CD_Press "ENTER"
CD_Assert fuelLevel >= cdLeast And credits = 10, "the wages buy it, with the tip left over"
CD_Press "L"
CD_Press "L"
CD_Assert cdRes = DOCK_LEAVE, "and the ship leaves"
CD_Dock 2, 0, 10
CD_Press "L"
CD_Assert dockAsk And dockAskWork, "stranded again with the delivery open: WORK A SHIFT is still there"
CD_Press "ENTER"
CD_Assert canList And canListSel = 1, "and leads to it"
CD_Press "ENTER"
CD_Ride
CD_Assert canPay >= 86 And cdLogs = 2 And InStr(cdLog, "ride stranded done") = 1, "it covers the gap as well: $" + LTrim$(Str$(canPay))
CD_Dock 2, 0, 10
CD_Press "L"
CD_Assert dockAsk And dockAskWork = 0 And DOCK_AskRows% = 2 And DOCK_AskAct%(0) = DOCK_ANS_BURN, "stranded with both jobs worked: BURN and EKE only"
shipLives = 1
CD_Dock 2, 0, 10
CD_Press "L"
CD_Assert DOCK_AskRows% = 1 And DOCK_AskAct%(0) = DOCK_ANS_EKE, "on the last ship then: only the way out"
CD_NewRun "normal"
shipLives = 1
CD_Dock 2, 0, 10
CD_Press "L"
CD_Assert DOCK_AskRows% = 2 And DOCK_AskAct%(0) = DOCK_ANS_WORK And DOCK_AskAct%(1) = DOCK_ANS_EKE, "the last ship with a shift to work: WORK A SHIFT, EKE"
CD_Press "ENTER ENTER"
For cdI = 1 To 200 : CD_Frame "" : Next cdI
CD_Press "PAD_Y DOWN ENTER PAD_B L"
CD_Assert dockAsk And dockAskWork And credits = 0, "clocked out of: the dialog offers the shift again"

Print "--- each dock has its own planet's venue ---"
' a venue of this test's own at planet 2; planet 3 names none and planet 4 one that isn't there (the first of two settings counts)
cdOk = VEN_Load%("[planets]" + Chr$(10) + "planet2=testbar" + Chr$(10) + "planet4=nowhere" + Chr$(10) + "[testbar]" + Chr$(10) + "cue=title" + Chr$(10) + "singer=none" + Chr$(10) + "customer_name=THE TESTER" + Chr$(10) + _Embedded$("CFGVENUES"))
CD_Assert cdOk And VEN_Default$ <> "testbar", "a second venue joins the shipped file"
CD_NewRun "normal"
CD_Dock 2, 400, 50
CD_Press "UP UP ENTER"
CD_Assert canPhase = CAN_ROOM And venId = "testbar" And VEN_Key$("customer_name") = "THE TESTER" And CAN_CueWanted$ = "title" And canSayKey = "", "the CANTINA row at dock 2 opens planet 2's, with its people and song"
CD_Press "PAD_B"
CD_Dock 3, 400, 50
CD_Press "UP UP ENTER"
CD_Assert canPhase = CAN_ROOM And venId = VEN_Default$ And canSayKey <> "" And CAN_CueWanted$ <> "title", "dock 3's planet is not listed: the default venue, nothing left over from dock 2's"
CD_Press "PAD_B"
CD_Dock 4, 400, 50
CD_Press "UP UP ENTER"
CD_Assert venId = VEN_Default$, "so is one that names no venue in the file"
CD_Press "PAD_B"
CD_Dock 2, 0, 10
CD_Press "L ENTER ENTER"
CD_Assert canPhase = CAN_JOB And venId = "testbar" And CAN_CueWanted$ = "title", "a stranded shift at dock 2 is in planet 2's kitchen"
CD_Press "PAD_Y DOWN ENTER"
CD_Assert canPhase = CAN_ROOM And venId = "testbar", "and comes out in its room"
CD_Press "PAD_B"
CD_Dock 3, 0, 10
CD_Press "L ENTER ENTER"
CD_Assert canPhase = CAN_JOB And venId = VEN_Default$, "a stranded shift at dock 3: the default's"
CD_Press "PAD_Y DOWN ENTER PAD_B"
venForce = "testbar"
CD_Dock 3, 400, 50
CD_Press "UP UP ENTER"
CD_Assert venId = VEN_Default$, "a venue forced by --scene cantina:<venue> stays out of a dock's cantina"
CD_Press "PAD_B"
CD_Assert VEN_Load%(_Embedded$("CFGVENUES")) <> 0, "the shipped venues again"

Print "--- fuel money spent on upgrades ---"
CD_NewRun "normal"
CD_Dock 2, 80, 10
CD_Assert SUP_Stranded% = 0, "$80 covers the 27 fuel at first"
CD_Press "DOWN DOWN ENTER L"
CD_Assert upgLevel(UPG_LASER) = 1 And credits = 0 And dockAsk And dockAskWork, "spent on the laser: stranded, and a shift is on offer"
CD_Press "ENTER ENTER"
CD_Work 0
CD_Assert credits = 86, "it pays the gap plus the tip"

Print "--- the stranded pay always covers the gap ---"
Dim cdGates(1 To 3) As Single
cdGates(1) = 36.3 : cdGates(2) = 88.8 : cdGates(3) = 250
cdN = 0 : cdBad = 0
For cdI = 1 To DLV_Count%
    CD_NewRun DLV_LevelAt$(cdI)
    For cdJ = 1 To 5
        For cdK = 0 To 899
            levelNum = cdJ : cdLeast = cdGates(1 + cdK Mod 3)
            fuelLevel = (cdK * 7) Mod 100 + 0.37 : credits = (cdK * 11) Mod 260
            If SUP_Stranded% Then
                cdN = cdN + 1
                cdPay = SUP_GapCredits&
                If cdPay < 1 Then cdBad = cdBad + 1
                credits = credits + GIG_Pay&(cdG, 46, cdPay)
                If SUP_Stranded% Then cdBad = cdBad + 1
            ElseIf SUP_GapCredits& <> 0 Then
                cdBad = cdBad + 1
            End If
        Next cdK
    Next cdJ
Next cdI
CD_Assert cdN > 1000 And cdBad = 0, "after the worst shift no pilot is stranded: " + LTrim$(Str$(cdN)) + " cases, three levels, five docks"
cdLeast = 36.3

Print "--- wages never become score ---"
CD_NewRun "normal"
CR_Add 300
cdOk = CR_PayShift%(75, 2, 1) And CR_PayShift%(75, 2, 2)
CD_Assert cdOk And credits = 450 And CR_WagesLeft& = 150, "300 credits and 150 wages"
CR_CashOut
CD_Assert score = 300 And crBonusCredits = 300 And credits = 0 And creditsWages = 0, "cashed in: +300"
CD_Assert cdLeftSeen = 450, "telemetry sees all 450 left over"
CD_NewRun "normal"
CR_Add 300
cdOk = CR_PayShift%(150, 2, 1)
credits = credits - 200
CD_Assert CR_WagesLeft& = 150, "spending 200 takes other credits first"
credits = credits - 150
CD_Assert CR_WagesLeft& = 100, "then the wages"
CR_Add 500
CD_Assert credits = 600 And CR_WagesLeft& = 100, "later earnings are not wages"
CR_CashOut
CD_Assert score = 500, "cashed in: +500"
CD_NewRun "normal"
cdOk = CR_PayShift%(75, 1, 2)
CR_CashOutWin
CD_Assert score = 0 And crBonusCredits = 0 And crTallyTimer = 0, "nothing but wages left: no points and no tally"

Print "--- Story: a save round a shift ---"
CD_NewRun "normal"
runMode = MODE_STORY
STORY_New "normal"
CD_Dock 2, 100, 40
CD_Assert InStr(STORY_Lines$, "story_dock2") = 0, "arriving saves nothing"
CD_Press "DOWN DOWN ENTER UP UP UP UP ENTER RIGHT RIGHT ENTER ENTER"
CD_Assert credits = 20 And canPhase = CAN_JOB, "80 spent on the laser, then a shift"
CD_Work 0
CD_Assert credits = 95 And cdSaves = 1 And InStr(STORY_Lines$, "story_dock2=175,") > 0 And InStr(STORY_Lines$, "story_shift2=1,75" + Chr$(10)) > 0, "the payslip saves the dock: the 100 on arrival plus 75"
CD_Reload
CD_NewRun "normal"
cdOk = STORY_Apply%(2)
CD_Assert STORY_Furthest% = 2 And cdOk And credits = 175 And CR_WagesLeft& = 75 And upgLevel(UPG_LASER) = 0, "quit before launching and resumed: the wages are there, the shopping undone"
CD_Dock 2, credits, fuelLevel
CD_Press "UP UP ENTER"
CD_Assert CAN_JobOpen%(1) = 0 And CAN_JobOpen%(2), "and dock 2 has no second dish shift, but the delivery"
CD_Press "RIGHT RIGHT ENTER UP ENTER"
CD_Assert credits = 175 And cdLogs = 0 And canPhase = CAN_ROOM, "the dishes start nothing"
CD_Press "ENTER ENTER"
CD_Ride
cdPay = canPay
CD_Assert cdSaves = 1 And InStr(STORY_Lines$, "story_dock2=" + LTrim$(Str$(175 + cdPay)) + ",") > 0 And InStr(STORY_Lines$, "story_shift2=3," + LTrim$(Str$(75 + cdPay)) + Chr$(10)) > 0, "the delivery is saved too: both jobs, both wages"
CD_Reload
CD_NewRun "normal"
cdOk = STORY_Apply%(2)
CD_Assert cdOk And credits = 175 + cdPay And CR_WagesLeft& = 75 + cdPay And CR_WorkLeft%(2) = 0 And CR_WorkLeft%(3), "resumed: all the wages, and nothing left to work at dock 2"
CD_Dock 2, credits, fuelLevel
fuelLevel = 5 : credits = 0
CD_Press "L"
CD_Assert dockAsk And dockAskWork = 0, "nor does the stranded dialog offer anything"
cdText = STORY_Lines$
cdOk = STORY_Commit%
CD_Assert cdOk And STORY_Lines$ = cdText, "launching from there saves the same dock"
STORY_ParseBegin
runMode = MODE_STORY
STORY_New "normal"
CD_NewRun "normal"
CD_Dock 2, 100, 40
CD_Press "UP UP ENTER RIGHT RIGHT ENTER ENTER"
CD_Work 0
cdText = STORY_Lines$
cdOk = STORY_Commit%
CD_Assert cdOk And STORY_Lines$ = cdText, "launching after the shift adds the pay no second time"
CD_Dock 3, credits + 200, 40
cdOk = STORY_Commit%
CD_Assert InStr(STORY_Lines$, "story_dock3=375,") > 0 And InStr(STORY_Lines$, "story_shift3=0,75" + Chr$(10)) > 0, "at dock 3 the unspent wages are still told apart"
CD_Reload
CD_NewRun "normal"
cdOk = STORY_Apply%(3)
CD_Assert cdOk And shiftPaidDock = 0 And CR_ShiftJobs%(3) = 0, "resumed there: dock 3's jobs are still to be had"
CR_CashOut
CD_Assert score = storyScore(3) + 300, "and the 75 still earn no points"
STORY_New "normal"
CD_NewRun "normal"
CD_Dock 1, 50, 40
cdOk = STORY_Commit%
CD_Assert InStr(STORY_Lines$, "story_dock1=50,") > 0 And InStr(STORY_Lines$, "story_shift") = 0, "a dock without a shift is saved as before"
cdOk = STORY_ParseKey%("story_shift1", "x,5") : cdOk = STORY_ParseKey%("story_shift1", "1") : cdOk = STORY_ParseKey%("story_shift0", "1,5") : cdOk = STORY_ParseKey%("story_shift", "1,5")
CD_Assert storyShift(1) = 0 And storyWages(1) = 0, "broken shift lines read as none"

Print "--- Story: a save from before the delivery ---"
CD_NewRun "normal"
STORY_ParseBegin
cdOk = STORY_ParseKey%("story_v", "1") And STORY_ParseKey%("story_difficulty", "normal") And STORY_ParseKey%("story_dock2", "852,4000,40,3") And STORY_ParseKey%("story_shift2", "1,75")
STORY_ParseDone
CD_Assert storyActive And InStr(STORY_Lines$, "story_shift2=1,75" + Chr$(10)) > 0, "1 is kept as it is"
cdOk = STORY_Apply%(2)
CD_Assert cdOk And credits = 852 And CR_WagesLeft& = 75 And CR_ShiftJobs%(2) = 1 And CR_WorkLeft%(2), "a dock marked as worked: dishes done, delivery open, the wages kept"
CD_Dock 2, credits, fuelLevel
CD_Press "UP UP ENTER RIGHT ENTER"
CD_Assert canList And canListSel = 1 And CAN_JobOpen%(1) = 0, "its cook offers the delivery"
CD_Press "PAD_B PAD_B"
cdOk = STORY_ParseKey%("story_shift2", "2,80")
cdOk = STORY_Apply%(2)
CD_Assert CR_ShiftJobs%(2) = 2 And CR_WorkLeft%(2), "2: the delivery done, the dishes open"
cdOk = STORY_ParseKey%("story_shift2", "0,75")
cdOk = STORY_Apply%(2)
CD_Assert CR_ShiftJobs%(2) = 0 And shiftPaidDock = 0 And CR_WagesLeft& = 75, "0 with wages: earned earlier, nothing worked here"
cdOk = STORY_ParseKey%("story_shift2", "-1,75")
cdOk = STORY_ParseKey%("story_shift2", "99999,75")
cdOk = STORY_Apply%(2)
CD_Assert storyShift(2) = STORY_MAX_JOBS And CR_WorkLeft%(2) = 0, "numbers out of range are clamped"

Print "--- the cook's word after the dishes ---"
STORY_New "normal"
CD_NewRun "normal"
CD_Dock 2, 100, 40
CD_Assert CD_DishWord$ = "cantina_done1", "dock 2: " + CAN_SayText$
CD_Press "PAD_B"
cdOk = STORY_Commit%
CD_Dock 4, 200, 40
cdText = CD_DishWord$
CD_Assert cdText = "cantina_done1" And shiftJobsBefore = 1, "dock 4, after the dishes at dock 2: the same (" + cdText + "," + Str$(shiftJobsBefore) + ")"
CD_Press "PAD_B"
cdOk = STORY_Commit%
CD_Dock PLANET_COUNT - 1, 300, 40
CD_Assert CD_DishWord$ = "cantina_done_last1", "the last dock: " + CAN_SayText$
canHasBar = -1 : canSplash = 1
CD_Press "LEFT ENTER"
CD_Assert canClose And canSayKey = "cantina_cook1", "talked to, he greets as always"
canHasBar = 0
CD_Press "PAD_B PAD_B"
CD_NewRun "normal"
STORY_New "normal"
CD_Dock 3, 100, 40
cdText = CD_DishWord$
CD_Press "PAD_B"
cdOk = STORY_Commit%
CD_Dock PLANET_COUNT - 1, 300, 40
cdOk = STORY_Commit%
CD_Reload
CD_NewRun "normal"
CD_Assert shiftJobsBefore = 0, "a new run has none behind it"
cdOk = STORY_Apply%(PLANET_COUNT - 1)
CD_Assert cdOk And shiftJobsBefore = 1, "a story resumed there knows of dock 3's"
CD_Dock PLANET_COUNT - 1, credits, fuelLevel
CD_Assert CD_DishWord$ = "cantina_done_last1", "  the last dock: the same line"
CD_Press "PAD_B"
cdOk = STORY_Apply%(3)
CD_Assert shiftJobsBefore = 0, "resumed at dock 3 itself: none before it"
runMode = MODE_ARCADE
CD_NewRun "normal"
CD_Dock PLANET_COUNT - 1, 300, 40
CD_Assert CD_DishWord$ = "cantina_done1", "the first dishes of the run at the last dock: the usual line"
CD_Press "PAD_B"
CD_NewRun "normal"
cdOk = CR_PayShift%(75, 2, 2)
CD_Dock PLANET_COUNT - 1, 300, 40
CD_Assert CD_DishWord$ = "cantina_done1", "a delivery before it changes nothing"
CD_Press "PAD_B"
CD_NewRun "normal"
cdOk = CR_PayShift%(75, 2, 1)
CD_Dock PLANET_COUNT - 1, 300, 40
CD_Assert CD_DishWord$ = "cantina_done_last1", "arcade: as in a story"
CD_Press "PAD_B"

Print ""
Print "=== " + LTrim$(Str$(cdPassed + cdFailed)) + " tests: " + LTrim$(Str$(cdPassed)) + " passed, " + LTrim$(Str$(cdFailed)) + " failed ==="
If cdFailed > 0 Then System 1
System 0
