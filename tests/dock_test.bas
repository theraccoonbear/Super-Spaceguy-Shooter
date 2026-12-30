' dock_test.bas -- the upgrade dock driven by scripted input (src/state/docklogic.bas, #268)
'
' Plays input scripts through the real input path (ISC_Apply -> held() -> KEY_Pressed% /
' KEY_Confirm% / KEY_Back%) into the real DOCK_Input% each frame, as the game does, with
' the real upgrade table from assets/config/: navigating (keys, W/S, stick, d-pad,
' wrap-around, scrolling), buying, a purchase it can't afford, a held ENTER buying once,
' fuel and shields by the amount (LEFT / RIGHT, fill what you can afford, FULL, #277), the
' stranded dialog (on the last ship only YES answers it, #277; with a spare ship BURN or EKE, #497),
' LAUNCH refused while the tank is short of the minimum and the credits cover the rest (#497), the
' low-fuel warning between the minimum and the quote (#592),
' the CANTINA row, LAUNCH, and leaving in one press with L or pad Y (ESC, pad B and pad Start leave nothing here: ESC and Start open the in-run menu, which DOCK_Frame% runs).
'
' Build: ./tools/buildqb tests/dock_test.bas
' Run:   builds/dock_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/economy.ini':'CFGECONOMY'
$EMBED:'assets/config/upgrades.ini':'CFGUPGRADES'
$EMBED:'assets/config/abilities.ini':'CFGABILITIES'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'

Sub DBG_Print (dktDbg As String) : End Sub
Sub TELEM_UpgradeBought (dtuItem As String, dtuLevel As Integer, dtuPrice As Long) : End Sub
Sub TELEM_CreditBonus (dtcC As Long, dtcR As Double, dtcP As Long) : End Sub
Sub TELEM_ShipBonus (tsbS As Integer, tsbR As Long, tsbP As Long) : End Sub
Sub TELEM_RunFlag (trfR As String, trfL As Integer) : End Sub
Sub TELEM_FuelBought (dtfA As Integer, dtfP As Long, dtfU As Single, dtfM As Single, dtfC As Integer) : End Sub
Sub TELEM_ShieldBought (dtsbA As Integer, dtsbP As Long, dtsbC As Integer) : End Sub
' player.bas (PLAYER_NewShip, the burn's fresh ship, #497) and its collaborators
Sub TELEM_NoteFire (dtnfM As Integer) : End Sub
Sub TELEM_NoteDodge : End Sub
Sub TELEM_NoteArmour (dtnaN As Integer) : End Sub
Sub TELEM_PlayerDamaged : End Sub
Sub TELEM_BossDamage (tbdD As Integer, tbdL As Integer) : End Sub
Sub TELEM_PlayerDeath : End Sub
Sub TELEM_SessionEnd : End Sub
Sub SND_Hit : End Sub
Sub SND_Death : End Sub
Sub SND_Shoot : End Sub
Dim Shared fxShakeTimer As Integer, fxFlashTimer As Integer, seqRunActive As Integer, xpIdPlayer As Integer
Sub XP_Spawn (dtxI As Integer, dtxX As Single, dtxY As Single, dtxZ As Single, dtxVX As Single, dtxVY As Single, dtxVZ As Single, dtxS As Single) : End Sub
' The level cost calculator (levelcost.bas) reports these for the next level (tests/levelcost_test.bas
' drives the dock with its real figures). Where a test is not about the warning the two are equal.
Dim Shared dtQuote As Single, dtLeast As Single
Function LVC_Quote! (dtqN As Integer) : LVC_Quote! = dtQuote : End Function
Function LVC_Least! (dtmN As Integer) : LVC_Least! = dtLeast : End Function

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/sys/inputscript.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/gameplay/credits.bas'
'$INCLUDE:'../src/gameplay/upgrades.bas'
'$INCLUDE:'../src/gameplay/supplies.bas'
'$INCLUDE:'../src/3d/camrig.bas'
'$INCLUDE:'../src/gameplay/player.bas'
'$INCLUDE:'../src/sys/menunav.bas'
'$INCLUDE:'../src/state/pauselogic.bas'
'$INCLUDE:'../src/state/docklogic.bas'
'$INCLUDE:'../src/2d/prompttext.bas'

Dim Shared dtPassed As Integer, dtFailed As Integer
Dim Shared dtRes(0 To 199) As Integer   ' DOCK_Input% result per frame of the last run

Sub DT_Assert (dtaCond As Integer, dtaName As String)
    If dtaCond Then
        Print "PASS  " + dtaName
        dtPassed = dtPassed + 1
    Else
        Print "FAIL  " + dtaName
        dtFailed = dtFailed + 1
    End If
End Sub

' Fresh dock with dtsCredits, a full tank and full shields, then the script lines (separated by "/").
Sub DT_Script (dtsCredits As Long, dtsLines As String)
    DT_ScriptAt dtsCredits, -1, -1, dtsLines
End Sub

' The same with dtaFuel fuel and dtaShield shield points (-1 = full) when the dock opens.
Sub DT_ScriptAt (dtaCredits As Long, dtaFuel As Single, dtaShield As Integer, dtaLines As String)
    Dim dtsP As Integer, dtsQ As Integer, dtsOk As Integer
    UPG_Reset
    credits = dtaCredits
    If dtaShield < 0 Then lives = shieldMax Else lives = dtaShield
    If dtaFuel < 0 Then fuelLevel = fuelMax Else fuelLevel = dtaFuel
    DOCK_Open
    ISC_Clear
    iscActive = -1
    For dtsP = 0 To 32767 : held(dtsP) = 0 : Next dtsP
    dtsP = 1
    Do While dtsP <= Len(dtaLines)
        dtsQ = InStr(dtsP, dtaLines, "/")
        If dtsQ = 0 Then dtsQ = Len(dtaLines) + 1
        dtsOk = ISC_ParseLine%(Mid$(dtaLines, dtsP, dtsQ - dtsP))
        If dtsOk = 0 Then Print "bad script line: "; iscError
        dtsP = dtsQ + 1
    Loop
End Sub

' Runs frames 0..dtrLast like the main loop; stops after the frame the dock is left.
' Returns that frame, or -1 if it never left.
Function DT_Run% (dtrLast As Integer)
    Dim dtrF As Integer
    DT_Run% = -1
    For dtrF = 0 To 199 : dtRes(dtrF) = DOCK_NONE : Next dtrF
    For dtrF = 0 To dtrLast
        KEY_FrameBegin
        ISC_Apply dtrF, held()
        dtRes(dtrF) = DOCK_Input%
        If dtRes(dtrF) = DOCK_LEAVE Then DT_Run% = dtrF : Exit Function
    Next dtrF
End Function

' How many frames of the last run gave result dcRes (each one plays one sound in DOCK_Update).
Function DT_Count% (dcRes As Integer)
    Dim dcF As Integer, dcN As Integer
    For dcF = 0 To 199
        If dtRes(dcF) = dcRes Then dcN = dcN + 1
    Next dcF
    DT_Count% = dcN
End Function

Dim dtLeft As Integer, dtI As Integer, dtN As Integer

Print "=== dock_test ==="
Print ""
cfgEconomy = CFG_Parse$(_EMBEDDED$("CFGECONOMY"))
cfgUpgrades = CFG_Parse$(_EMBEDDED$("CFGUPGRADES"))
cfgAbilities = CFG_Parse$(_EMBEDDED$("CFGABILITIES"))
DT_Assert UPG_Load% <> 0, "upgrade table loads"
DT_Assert SUP_Load% <> 0, "supply prices load"
levelNum = 2 : dtQuote = 62.2 : dtLeast = 62.2   ' the dock after chapter 2: fuel $2.80 a unit
shiftPaidDock = 2   ' its cantina shift is worked: the stranded dialog's WORK A SHIFT is cantina_dock_test's
DT_Assert DOCK_REFUEL = 1 And DOCK_SHIELDS = 2 And DOCK_CANTINA = UPG_COUNT + 3 And DOCK_LAUNCH = UPG_COUNT + 4, "rows: REFUEL, SHIELDS, the" + Str$(UPG_COUNT) + " upgrades, CANTINA, LAUNCH"

Print ""
Print "--- navigate and buy ---"
DT_Script 100, "2 2 S/4 4 S/6 6 DOWN/8 8 UP/10 10 ENTER/12 12 ENTER/14 14 PAD_DOWN/16 16 PAD_A/18 18 PAD_DPAD_UP/20 20 W/22 22 UP/24 24 UP/26 26 ENTER"
dtLeft = DT_Run%(40)
DT_Assert dtRes(2) = DOCK_MOVED And dtRes(6) = DOCK_MOVED, "S and DOWN move the cursor"
DT_Assert dtRes(10) = DOCK_BOUGHT, "ENTER on LASER CAPACITOR buys it"
DT_Assert upgLevel(UPG_LASER) = 1 And credits = 20, "laser capacitor 1 installed, 80 spent, 20 left"
DT_Assert dtRes(12) = DOCK_NOFUNDS, "ENTER again: level 2 costs 150, not enough credits"
DT_Assert upgLevel(UPG_LASER) = 1 And credits = 20, "nothing bought, nothing charged"
DT_Assert dockMsg = "NOT ENOUGH CREDITS" And dockMsgBad <> 0, "the dock says so"
DT_Assert dtRes(14) = DOCK_MOVED And dtRes(16) = DOCK_NOFUNDS, "stick down + pad A on TWIN CANNONS ($200): not enough credits"
DT_Assert dtRes(18) = DOCK_MOVED And dtRes(20) = DOCK_MOVED, "d-pad up and W move up"
DT_Assert dtRes(24) = DOCK_MOVED And dockSel = DOCK_LAUNCH, "up from the top row (REFUEL) wraps to LAUNCH"
DT_Assert dtLeft = 26, "ENTER on LAUNCH leaves the dock"

Print ""
Print "--- a held ENTER buys once ---"
DT_Script 1000, "1 1 DOWN/3 3 DOWN/5 40 ENTER"
dtLeft = DT_Run%(50)
dtN = 0
For dtI = 0 To 50
    If dtRes(dtI) = DOCK_BOUGHT Then dtN = dtN + 1
Next dtI
DT_Assert dtN = 1 And upgLevel(UPG_LASER) = 1 And credits = 920, "one purchase for one press"
DT_Assert dtLeft = -1, "and the dock stays open"

Print ""
Print "--- max level ---"
DT_Script 10000, "2 2 DOWN/4 4 DOWN/6 6 ENTER/8 8 ENTER/10 10 ENTER/12 12 ENTER"
dtLeft = DT_Run%(14)
DT_Assert upgLevel(UPG_LASER) = 3 And dtRes(12) = DOCK_MAXED, "fourth ENTER on a 3-level upgrade: already at max"
DT_Assert credits = 10000 - 80 - 150 - 250, "only three levels charged"

Print ""
Print "--- scrolling ---"
DT_Script 0, "2 2 S/4 4 S/6 6 S/8 8 S/10 10 S/12 12 S/14 14 S/16 16 S/18 18 S"
dtLeft = DT_Run%(20)
DT_Assert dockSel = 10 And dockTop = 10 - DOCK_VISIBLE + 1, "9 downs: cursor on row 10, list scrolled to keep it in view"

Print ""
Print "--- one sound per press (no double trigger) ---"
DT_Script 1000, "2 31 DOWN"
dtLeft = DT_Run%(40) : DT_Assert DT_Count%(DOCK_MOVED) = 1, "DOWN held 30 frames: one move"
DT_Script 1000, "2 31 S"
dtLeft = DT_Run%(40) : DT_Assert DT_Count%(DOCK_MOVED) = 1, "S held 30 frames: one move"
DT_Script 1000, "2 31 PAD_DPAD_DOWN"
dtLeft = DT_Run%(40) : DT_Assert DT_Count%(DOCK_MOVED) = 1, "d-pad held 30 frames: one move"
DT_Script 1000, "2 31 PAD_DOWN"
dtLeft = DT_Run%(40) : DT_Assert DT_Count%(DOCK_MOVED) = 1, "stick held 30 frames: one move"
DT_Script 1000, "2 31 DOWN PAD_DOWN S"
dtLeft = DT_Run%(40) : DT_Assert DT_Count%(DOCK_MOVED) = 1 And dockSel = 2, "arrow + stick + S together: still one move, one row"
DT_ScriptAt 1000, 50, -1, "2 31 ENTER PAD_A"
dtLeft = DT_Run%(40) : DT_Assert DT_Count%(DOCK_BOUGHT) = 1 And DT_Count%(DOCK_NOFUNDS) + DT_Count%(DOCK_FULL) = 0, "ENTER + pad A held on REFUEL: one purchase, one sound"
DT_ScriptAt 1000, 0, -1, "2 31 RIGHT PAD_RIGHT D"
dtLeft = DT_Run%(40) : DT_Assert DT_Count%(DOCK_MOVED) = 0 And dockAmt(SUP_FUEL) = 100, "RIGHT + stick + D held on a full amount: nothing to add"
DT_ScriptAt 1000, 0, -1, "2 31 LEFT PAD_LEFT A"
dtLeft = DT_Run%(40) : DT_Assert DT_Count%(DOCK_MOVED) = 1 And dockAmt(SUP_FUEL) = 90, "LEFT + stick + A held 30 frames: one step"

Print ""
Print "--- fuel by the amount (#277) ---"
DT_ScriptAt 1000, 40, -1, ""
DT_Assert dockSel = DOCK_REFUEL And dockAmt(SUP_FUEL) = 60, "the dock opens on REFUEL, set to fill the tank (60 missing, affordable)"
DT_ScriptAt 1000, 40, -1, "2 2 LEFT/4 4 LEFT/6 6 RIGHT/8 8 ENTER"
dtLeft = DT_Run%(10)
DT_Assert dtRes(2) = DOCK_MOVED And dtRes(4) = DOCK_MOVED And dtRes(6) = DOCK_MOVED, "LEFT, LEFT, RIGHT: 60 -> 50 -> 40 -> 50"
DT_Assert dtRes(8) = DOCK_BOUGHT And Int(fuelLevel + 0.5) = 90 And credits = 860, "ENTER buys 50 fuel at $2.80: $140, tank 40 -> 90"
DT_Assert dockMsg = "BOUGHT 50 FUEL" And dockMsgBad = 0, "the dock says BOUGHT 50 FUEL (" + dockMsg + ")"
DT_Assert dockAmt(SUP_FUEL) = 10, "after a buy the amount goes back to filling what's left (10)"
DT_ScriptAt 1000, 95, -1, "2 2 RIGHT/4 4 LEFT"
dtLeft = DT_Run%(6)
DT_Assert dtRes(2) = DOCK_NONE And dtRes(4) = DOCK_MOVED And dockAmt(SUP_FUEL) = 1, "5 missing: RIGHT can't add more; LEFT stops at 1"
DT_ScriptAt 50, 0, -1, "2 2 ENTER/4 4 ENTER"
DT_Assert dockAmt(SUP_FUEL) = 18, "$50 and an empty tank: the amount is what $50 buys (18)"
dtLeft = DT_Run%(6)
DT_Assert dtRes(2) = DOCK_BOUGHT And Int(fuelLevel + 0.5) = 18 And credits = 0, "one ENTER: 18 fuel, every credit spent"
DT_Assert dockAmt(SUP_FUEL) = 82 And dtRes(4) = DOCK_NOFUNDS, "broke: the amount shows the whole gap, and ENTER says not enough credits"
DT_Script 1000, "2 2 ENTER"
dtLeft = DT_Run%(4)
DT_Assert dtRes(2) = DOCK_FULL And credits = 1000 And dockMsg = "TANK ALREADY FULL", "a full tank: refused, nothing charged, TANK ALREADY FULL"

Print ""
Print "--- shields by the amount (#277) ---"
DT_ScriptAt 500, -1, 30, "2 2 DOWN/4 4 ENTER"
dtLeft = DT_Run%(6)
DT_Assert dtRes(4) = DOCK_BOUGHT And lives = shieldMax And credits = 430, "70 shield points at $1: $70, shields 30 -> 100"
DT_Assert dockMsg = "REPAIRED 70 SHIELD", "the dock says REPAIRED 70 SHIELD (" + dockMsg + ")"
DT_Script 500, "2 2 DOWN/4 4 ENTER"
dtLeft = DT_Run%(6)
DT_Assert dtRes(4) = DOCK_FULL And credits = 500 And dockMsg = "SHIELDS ALREADY FULL", "full shields: refused, nothing charged"
DT_Script 500, "2 2 DOWN/4 4 DOWN/6 6 RIGHT/8 8 LEFT"
dtLeft = DT_Run%(10)
DT_Assert dtRes(6) = DOCK_NONE And dtRes(8) = DOCK_NONE And credits = 500, "LEFT / RIGHT on an upgrade row do nothing"

Print ""
Print "--- stranded on the last ship: no fuel, no credits, no way out (#277) ---"
shipLives = 1
DT_ScriptAt 0, 10, -1, "2 2 UP/4 4 ENTER/6 6 ESC/8 8 UP/10 10 DOWN/12 12 LEFT/14 14 PAD_B/16 16 PAD_START/18 18 RIGHT/20 20 ENTER"
dtLeft = DT_Run%(24)
DT_Assert dtRes(4) = DOCK_ASK And dockAsk <> 0, "LAUNCH with 10 fuel, $0 and a 62-fuel jump ahead: the stranded dialog"
DT_Assert dockAskTwo = 0, "on the last ship it has its one answer only, no BURN"
DT_Assert dtRes(6) = DOCK_NONE And dtRes(14) = DOCK_NONE And dtRes(16) = DOCK_NONE, "ESC, pad B and pad Start do nothing there"
DT_Assert dtRes(8) = DOCK_NONE And dtRes(10) = DOCK_NONE And dtRes(12) = DOCK_NONE And dtRes(18) = DOCK_NONE And dockSel = DOCK_LAUNCH, "nor do up, down, left or right"
DT_Assert dtRes(20) = DOCK_STRANDED And dtLeft = -1 And shipLives = 1, "ENTER on [ YES ] ends the run (the dock never just leaves)"
DT_ScriptAt 0, 10, -1, "2 2 PAD_Y/4 4 PAD_A"
dtLeft = DT_Run%(6)
DT_Assert dtRes(2) = DOCK_ASK And dtRes(4) = DOCK_STRANDED, "leaving with pad Y asks too; pad A answers YES"
DT_ScriptAt 147, 10, -1, "2 2 L"
dtLeft = DT_Run%(4)
DT_Assert dtRes(2) = DOCK_ASK And dockAskTwo = 0, "$147 buys only 52: 62 < 62.2, stranded"
DT_ScriptAt 0, 70, -1, "2 2 L"
DT_Assert DT_Run%(4) = 2, "broke but 70 in the tank: leaves"
godMode = -1
DT_ScriptAt 0, 0, -1, "2 2 L"
DT_Assert DT_Run%(4) = 2, "god mode: never stranded"
godMode = 0
dtQuote = 0 : dtLeast = 0
DT_ScriptAt 0, 0, -1, "2 2 L"
DT_Assert DT_Run%(4) = 2, "no jump ahead (the last dock): never stranded"
dtQuote = 62.2 : dtLeast = 62.2
DT_ScriptAt 0, 10, -1, "2 2 L"
dtLeft = DT_Run%(4)
DOCK_Open
DT_Assert dockAsk = 0 And dockAskTwo = 0 And dockAskSel = 0, "the next dock opens without the dialog"
shipLives = 3

Print ""
Print "--- short of the jump with the credits to cover it: LAUNCH points at REFUEL (#497) ---"
DT_ScriptAt 148, 10, -1, "2 2 L/4 4 L"
dtLeft = DT_Run%(6)
DT_Assert dtRes(2) = DOCK_SHORT And dtRes(4) = DOCK_SHORT And dtLeft = -1, "10 fuel + $148 covers the 62.2 jump: L refuses, twice, and never leaves dry"
DT_Assert dockSel = DOCK_REFUEL And dockTop = 1 And dockAmt(SUP_FUEL) = 53, "the cursor goes to REFUEL, its amount the 53 units short (" + Str$(dockAmt(SUP_FUEL)) + ")"
DT_Assert dockMsg = "NEED 53 MORE FU AT LEAST" And dockMsgBad <> 0 And dockMsgTimer > 0, "a red NEED 53 MORE FU AT LEAST (" + dockMsg + ")"
DT_Assert credits = 148 And fuelLevel = 10 And dockAsk = 0, "nothing bought, no dialog"
DT_ScriptAt 148, 10, -1, "2 2 L/4 4 ENTER/6 6 L"
dtLeft = DT_Run%(8)
DT_Assert dtLeft = 6 And dtRes(4) = DOCK_BOUGHT And credits = 0 And fuelLevel = 63, "ENTER buys the 53 for $148, then L leaves (left" + Str$(dtLeft) + ", $" + LTrim$(Str$(credits)) + "," + Str$(fuelLevel) + " fuel)"
DT_ScriptAt 148, 10, -1, "2 2 PAD_Y"
dtLeft = DT_Run%(4)
DT_Assert dtRes(2) = DOCK_SHORT And dtLeft = -1, "pad Y refuses too"
DT_ScriptAt 148, 10, -1, "2 2 UP/4 4 ENTER"
dtLeft = DT_Run%(6)
DT_Assert dtRes(2) = DOCK_MOVED And dtRes(4) = DOCK_SHORT And dtLeft = -1 And dockSel = DOCK_REFUEL, "ENTER on the LAUNCH row refuses and moves the cursor to REFUEL"
DT_ScriptAt 148, 10, -1, "2 2 UP/4 4 PAD_A"
dtLeft = DT_Run%(6)
DT_Assert dtRes(4) = DOCK_SHORT And dtLeft = -1, "pad A on the LAUNCH row refuses too"
DT_ScriptAt 147, 10, -1, "2 2 L"
dtLeft = DT_Run%(4)
DT_Assert dtRes(2) = DOCK_ASK, "one credit less ($147, 52 units): not a refusal but the stranded dialog"
DT_ScriptAt 3, 62, -1, "2 2 L"
dtLeft = DT_Run%(4)
DT_Assert dtRes(2) = DOCK_SHORT And dockAmt(SUP_FUEL) = 1 And dockMsg = "NEED 1 MORE FU AT LEAST", "62 of 62.2: 1 unit short, whole units like REFUEL's"
DT_ScriptAt 0, 62.5, -1, "2 2 L"
DT_Assert DT_Run%(4) = 2, "62.5 of 62.2 in the tank: leaves"
godMode = -1
DT_ScriptAt 500, 10, -1, "2 2 L"
DT_Assert DT_Run%(4) = 2, "god mode: never refused"
godMode = 0
tutorialRun = -1
DT_ScriptAt 500, 10, -1, "2 2 L"
DT_Assert DT_Run%(4) = 2, "the tutorial: never refused"
tutorialRun = 0
dtQuote = 0 : dtLeast = 0
DT_ScriptAt 500, 10, -1, "2 2 L"
DT_Assert DT_Run%(4) = 2, "no jump ahead (the last dock): never refused"
dtQuote = 62.2 : dtLeast = 62.2

Print ""
Print "--- stranded with a spare ship: BURN or EKE (#497) ---"
shipLives = 3
DT_ScriptAt 100, 10, 40, "2 2 L/4 4 DOWN/6 6 UP/8 8 PAD_DPAD_DOWN/10 10 PAD_B/12 12 LEFT/14 14 RIGHT"
dtLeft = DT_Run%(16)
DT_Assert dtRes(2) = DOCK_ASK And dockAskTwo <> 0, "10 fuel + $100 (35 units) can't reach 62.2, 3 ships: the two-answer dialog"
DT_Assert dtRes(4) = DOCK_MOVED And dtRes(6) = DOCK_MOVED And dtRes(8) = DOCK_MOVED And dockAskSel = 1, "DOWN, UP and the d-pad move between [ BURN ] and [ EKE ]"
DT_Assert dtRes(10) = DOCK_NONE And dtRes(12) = DOCK_NONE And dtRes(14) = DOCK_NONE And dockAsk <> 0, "pad B, left and right do nothing there"
DT_ScriptAt 100, 10, 40, "2 2 L/4 4 ENTER/6 6 L"
dtLeft = DT_Run%(8)
DT_Assert dtRes(4) = DOCK_BURNED And shipLives = 2, "ENTER on [ BURN ] (the default): one ship burned, 2 left"
DT_Assert fuelLevel = fuelMax And lives = shieldMax And credits = 100 And dockBurnFuel = 10, "a fresh ship: full tank, full shields, the $100 kept"
DT_Assert dockMsg = "SHIP BURNED: TANK FULL" And dockMsgBad = 0, "the dock says SHIP BURNED: TANK FULL"
DT_Assert dtLeft = 6, "still docked after the burn, then L leaves"
shipLives = 2
DT_ScriptAt 100, 10, 40, "2 2 L/4 4 ENTER"
dtLeft = DT_Run%(6)
DT_Assert dtRes(4) = DOCK_BURNED And dockAsk = 0 And dockSel = DOCK_LAUNCH And dtLeft = -1, "the dialog closes with the cursor on LAUNCH, still docked"
DT_Assert dockAmt(SUP_FUEL) = 0 And shipLives = 1, "the supply amounts reset for the full tank; 2 ships -> 1"
shipLives = 3
DT_ScriptAt 100, 10, 40, "2 2 PAD_Y/4 4 PAD_A"
dtLeft = DT_Run%(6)
DT_Assert dtRes(2) = DOCK_ASK And dtRes(4) = DOCK_BURNED And shipLives = 2, "pad Y asks, pad A on [ BURN ] burns"
shipLives = 3
DT_ScriptAt 100, 10, 40, "2 2 L/4 4 DOWN/6 6 ENTER"
dtLeft = DT_Run%(8)
DT_Assert dtRes(6) = DOCK_STRANDED And shipLives = 3 And fuelLevel = 10, "ENTER on [ EKE ] ends the run, no ship burned"
DT_ScriptAt 100, 10, 40, "2 2 PAD_Y/4 4 PAD_DPAD_DOWN/6 6 PAD_A"
dtLeft = DT_Run%(8)
DT_Assert dtRes(6) = DOCK_STRANDED, "pad: d-pad down to [ EKE ], A ends the run"
DOCK_Open
DT_Assert dockAskSel = 0, "the next dialog starts on [ BURN ] again"

Print ""
Print "--- between the minimum and the quote: LAUNCH warns and launches (#592) ---"
dtQuote = 72.9 : dtLeast = 36.4 : shipLives = 1
DT_ScriptAt 0, 50, -1, "2 2 L/6 6 L"
dtLeft = DT_Run%(8)
DT_Assert dtRes(2) = DOCK_LOW And dtLeft = 6 And dockAsk = 0, "50 fuel, broke, the last ship: L on REFUEL goes to LAUNCH, L again leaves"
DT_Assert dockSel = DOCK_LAUNCH And dockSel <= dockTop + DOCK_VISIBLE - 1 And dockTop + DOCK_VISIBLE - 1 <= DOCK_LAUNCH, "the LAUNCH row is on screen"
DT_Assert dockMsg = "LAUNCH AGAIN TO RISK IT" And dockMsgBad <> 0 And Len(dockMsg) <= 25, "the message: " + dockMsg
DT_Assert DOCK_LaunchText$ = "LOW FUEL: 50 OF 73 FU", "the LAUNCH row: " + DOCK_LaunchText$
DT_ScriptAt 0, 50, -1, "2 2 UP/4 4 ENTER"
DT_Assert DT_Run%(6) = 4, "ENTER on the LAUNCH row, its warning on screen, leaves at once"
DT_ScriptAt 0, 50, -1, "2 2 PAD_Y/4 4 PAD_A"
dtLeft = DT_Run%(6)
DT_Assert dtRes(2) = DOCK_LOW And dtLeft = 4, "pad Y warns the same way, pad A then leaves"
DT_ScriptAt 0, 36, -1, "2 2 L"
dtLeft = DT_Run%(4)
DT_Assert dtRes(2) = DOCK_ASK And dockAskTwo = 0, "36 of the 36.4 minimum, broke, the last ship: stranded"
shipLives = 2
DT_ScriptAt 0, 36, -1, "2 2 L/4 4 ENTER/6 6 L"
dtLeft = DT_Run%(8)
DT_Assert dtRes(2) = DOCK_ASK And dtRes(4) = DOCK_BURNED And shipLives = 1 And dtLeft = 6, "with a spare ship: BURN, and the full tank leaves without a warning"
DT_ScriptAt 0, 73, -1, "2 2 L"
DT_Assert DT_Run%(4) = 2 And DOCK_LaunchText$ = "ON TO THE NEXT STAGE", "73 of 72.9: leaves in one press, no warning"
godMode = -1
DT_ScriptAt 0, 10, -1, "2 2 L"
DT_Assert DT_Run%(4) = 2 And DOCK_LaunchText$ = "ON TO THE NEXT STAGE", "god mode: no warning"
godMode = 0 : tutorialRun = -1
DT_ScriptAt 0, 10, -1, "2 2 L"
DT_Assert DT_Run%(4) = 2 And DOCK_LaunchText$ = "ON TO THE NEXT STAGE", "the tutorial: no warning"
tutorialRun = 0 : shipLives = 3
DT_Assert DOCK_QuoteText$(72.9) = "NEXT JUMP: ABOUT 73 FU" And Len(DOCK_QuoteText$(999)) <= 25, "the quote: " + DOCK_QuoteText$(72.9)

Print ""
Print "--- a quote above the tank (#90, #592) ---"
dtQuote = 194 : dtLeast = 120
DT_ScriptAt 0, -1, -1, "2 2 L/4 4 L"
DT_Assert SUP_OverTank% And SUP_LegNeed! > 160, "a quote of 194, more than any tank holds"
DT_Assert DOCK_TankWarn%(SUP_OverTank%, 0) = 0 And DOCK_TankWarn%(SUP_OverTank%, 89) = 0, "frames 0-89: the line shows the quote"
DT_Assert DOCK_TankWarn%(SUP_OverTank%, 90) <> 0 And DOCK_TankWarn%(SUP_OverTank%, 179) <> 0, "frames 90-179: it shows the tank warning"
DT_Assert DOCK_TankWarn%(SUP_OverTank%, 180) = 0, "then back, taking turns"
DT_Assert DOCK_TankWarnText$(fuelMax) = "TANK 100: UPGRADE TANK", "the warning: " + DOCK_TankWarnText$(fuelMax)
dtLeft = DT_Run%(6)
DT_Assert dtRes(2) = DOCK_LOW And dtLeft = 4, "a full 100 tank, broke: warned, then leaves (the minimum, 120, never asks for more than the tank)"
DT_Assert DOCK_LaunchText$ = "TANK FULL: MAY RUN DRY" And Len(DOCK_LaunchText$) <= 25, "the LAUNCH row: " + DOCK_LaunchText$
DT_ScriptAt 196, 30, -1, "2 2 L/4 4 ENTER/6 6 L/8 8 L"
dtLeft = DT_Run%(10)
DT_Assert dtLeft = 8 And dtRes(2) = DOCK_SHORT And dtRes(4) = DOCK_BOUGHT And dtRes(6) = DOCK_LOW, "30 fuel + $196 can fill the tank to 100: L refuses until it is bought, then warns, then leaves (#497)"
DT_Assert fuelLevel = fuelMax And credits = 0, "the 70 bought fill the tank"
DT_ScriptAt 0, 0, -1, ""
credits = 195 : fuelLevel = 30
DT_Assert SUP_Stranded%, "$195 reaches only 99 of the tank's 100: stranded"
upgLevel(UPG_FUEL) = upgMax(UPG_FUEL) : UPG_Apply : fuelLevel = fuelMax : credits = 0
DT_Assert fuelMax = 160 And DOCK_TankWarnText$(fuelMax) = "TANK 160: MAY RUN DRY" And InStr(DOCK_TankWarnText$(fuelMax), "UPGRADE") = 0, "the largest tank: no upgrade hint (" + DOCK_TankWarnText$(fuelMax) + ")"
dockSel = DOCK_LAUNCH
DT_Assert DOCK_TryLeave% = DOCK_LEAVE And DOCK_LaunchText$ = "TANK FULL: MAY RUN DRY", "a full 160 tank, broke: launches under the warning"
fuelLevel = 130
DT_Assert DOCK_TryLeave% = DOCK_LEAVE And DOCK_LaunchText$ = "LOW FUEL: 130 OF 194 FU", "130 of 160, broke: launches (" + DOCK_LaunchText$ + ")"
UPG_Reset
dtQuote = 62.2 : dtLeast = 62.2
DT_Assert SUP_OverTank% = 0 And DOCK_TankWarn%(SUP_OverTank%, 90) = 0, "a jump the tank holds: never the warning"
DOCK_Open

Print ""
Print "--- launch in one press (L or pad Y), never by ESC, pad B or pad Start ---"
DT_Script 500, "5 5 L"
DT_Assert DT_Run%(20) = 5 And credits = 500, "L launches at once, nothing bought"
DT_Script 500, "5 5 PAD_Y"
DT_Assert DT_Run%(20) = 5, "pad Y launches at once"
DT_Script 500, "5 5 ESC/10 10 PAD_B/15 15 PAD_START/20 20 PAD_X"
DT_Assert DT_Run%(30) = -1 And credits = 500, "ESC, pad B, pad Start and pad X neither launch nor buy"
DT_Script 500, "0 30 L"
DT_Assert DT_Run%(30) = -1, "L held through the dock's opening frame does not launch (the release comes first)"
DT_Script 500, "0 30 FIRE"
DT_Assert DT_Run%(30) = -1 And credits = 500, "FIRE held from the stage (SPACE / pad fire) neither buys nor leaves"

Print ""
Print "--- each visit ---"
UPG_Reset
credits = 1000
DT_Assert UPG_Buy%(UPG_NOVA) = UPG_OK, "nova bought"
novaCharges = 0
DOCK_Open
DT_Assert novaCharges = novaMax And dockSel = 1 And dockTop = 1, "opening the dock refills nova and puts the cursor on the first row"

Print ""
Print "--- info lines name the bound keys (#287) ---"
DT_Assert InStr(UPG_Info$(UPG_NOVA), UI_Tok$("", E3D_ACT_NOVA)) = 1 And InStr(UPG_Info$(UPG_ROLL), UI_Tok$("", E3D_ACT_ROLL)) = 1, "nova and roll info lines open with their action's key token"
E3D_KeyDefaults
keyBind(E3D_ACT_NOVA) = Asc("k")
DT_Assert Left$(UI_PromptsKeyText$(UPG_Info$(UPG_NOVA)), 2) = "K:", "nova rebound to K: the dock's nova line reads K: (" + UI_PromptsKeyText$(UPG_Info$(UPG_NOVA)) + ")"
E3D_KeyDefaults

Print ""
Print "--- difficulty levels: prices at every level (#102) ---"
Dim dtdNormUnit As Single, dtdNormShield As Single, dtdNormMult As Single
Dim dtdLv As Integer, dtdL As String, dtdOk As Integer
levelNum = 2
dtdNormUnit = SUP_UnitPrice!(SUP_FUEL, levelNum) : dtdNormShield = SUP_UnitPrice!(SUP_SHIELD, levelNum) : dtdNormMult = SUP_Mult!(levelNum)
cfgDifficulty = CFG_Parse$(_EMBEDDED$("CFGDIFFICULTY"))
DT_Assert DLV_Load% <> 0, "difficulty.ini loads " + dlvLoadErr
For dtdLv = 1 To DLV_Count%
    dtdL = DLV_LevelAt$(dtdLv)
    DLV_Use dtdL
    DT_Assert SUP_Load% <> 0, dtdL + ": supply prices load"
    DT_Assert Abs(SUP_UnitPrice!(SUP_FUEL, levelNum) - dtdNormUnit * DLV_M!("fuel_price")) < 0.0001, dtdL + ": fuel $" + LTrim$(Str$(SUP_UnitPrice!(SUP_FUEL, levelNum))) + " a unit after chapter 2"
    DT_Assert SUP_Mult!(levelNum) = dtdNormMult, dtdL + ": the per-dock surcharge is the same at every level"
    DT_Assert Abs(SUP_UnitPrice!(SUP_SHIELD, levelNum) - dtdNormShield * DLV_M!("shield_price")) < 0.0001, dtdL + ": shields $" + LTrim$(Str$(SUP_UnitPrice!(SUP_SHIELD, levelNum))) + " a point"
Next dtdLv
DLV_Use "normal"
dtdOk = SUP_Load% : DT_Assert dtdOk <> 0 And SUP_UnitPrice!(SUP_FUEL, levelNum) = dtdNormUnit, "normal: exactly the price without difficulty.ini"
DLV_Use "easy"
dtdOk = SUP_Load% : DT_Assert dtdOk <> 0 And Abs(SUP_UnitPrice!(SUP_FUEL, levelNum) - 2.1) < 0.0001, "easy: fuel 2 x 1.4 x 0.75 = $2.10 a unit"
DLV_Use "hard"
dtdOk = SUP_Load% : DT_Assert dtdOk <> 0 And Abs(SUP_UnitPrice!(SUP_FUEL, levelNum) - 3.5) < 0.0001, "hard: fuel 2 x 1.4 x 1.25 = $3.50 a unit"
DLV_Use "normal"
DT_Assert SUP_Load% <> 0, "back to normal"

Print ""
Print "--- item art: every row maps to a picture, the cannon by level (#364) ---"
Dim dtaRow As Integer, dtaId As Integer, dtaSeen(1 To DOCK_ART_COUNT) As Integer, dtaU As Integer
UPG_Reset
For dtaRow = DOCK_REFUEL To DOCK_CANTINA - 1
    dtaId = DOCK_ArtOf%(dtaRow)
    DT_Assert dtaId >= 1 And dtaId <= DOCK_ART_COUNT, "row" + Str$(dtaRow) + " has a picture"
    If dtaId >= 1 And dtaId <= DOCK_ART_COUNT Then dtaSeen(dtaId) = dtaSeen(dtaId) + 1
Next dtaRow
DT_Assert dtaSeen(DOCK_ART_SPREAD) = 0, "a fresh run shows twin cannons, not spread shot"
dtaSeen(DOCK_ART_SPREAD) = 1
For dtaId = 1 To DOCK_ART_COUNT
    DT_Assert dtaSeen(dtaId) = 1, "picture" + Str$(dtaId) + " is used by exactly one row"
Next dtaId
DT_Assert DOCK_ArtOf%(DOCK_CANTINA) = 0 And DOCK_ArtOf%(DOCK_LAUNCH) = 0, "CANTINA and LAUNCH show no picture"
DT_Assert DOCK_ArtOf%(0) = 0 And DOCK_ArtOf%(DOCK_LAUNCH + 1) = 0, "rows outside the list show no picture"
dtaRow = DOCK_UPG0 + UPG_CANNON
DT_Assert DOCK_ArtOf%(dtaRow) = DOCK_ART_TWIN, "cannon level 0: twin cannons"
upgLevel(UPG_CANNON) = 1
DT_Assert DOCK_ArtOf%(dtaRow) = DOCK_ART_SPREAD, "cannon level 1 (next buys the spread): spread shot"
upgLevel(UPG_CANNON) = upgMax(UPG_CANNON)
DT_Assert DOCK_ArtOf%(dtaRow) = DOCK_ART_SPREAD, "cannon maxed: spread shot"
For dtaU = 1 To UPG_COUNT
    upgLevel(dtaU) = upgMax(dtaU)
    DT_Assert DOCK_ArtOf%(DOCK_UPG0 + dtaU) > 0, "upgrade" + Str$(dtaU) + " maxed still has a picture"
Next dtaU
UPG_Reset

Print ""
Print "--- dock_visit tallies (#387) ---"
DT_Script 140, "2 2 DOWN/4 4 DOWN/6 6 ENTER/8 8 ENTER/10 10 DOWN/12 12 ENTER/14 14 UP/16 16 UP/18 18 UP/20 20 ENTER"
dtLeft = DT_Run%(24)
DT_Assert dockCredIn = 140 And dockSpentUpg = 80 And dockSpentFuel = 0 And dockSpentShield = 0, "credits in 140, 80 spent on upgrades, none on supplies"
DT_Assert DOCK_TallyStr$(0) = "laser:1", "bought: the laser capacitor, once (" + DOCK_TallyStr$(0) + ")"
DT_Assert DOCK_TallyStr$(1) = "laser:1,cannon:1", "denied: laser level 2 and the cannon (" + DOCK_TallyStr$(1) + ")"
DT_Assert DOCK_TallyStr$(2) = "refuel,repair,laser,cannon", "seen: the rows the cursor visited, in list order (" + DOCK_TallyStr$(2) + ")"
DT_Assert DOCK_TallyStr$(3) = "thrust,tractor,fuel", "afford: next level within the 60 left and not bought (" + DOCK_TallyStr$(3) + ")"
DT_Assert dockFrames = 25 And dtLeft = -1, "frames in the dock are counted (25), the visit still open"
DT_Assert dockDeniedN(DOCK_REFUEL) = 0 And dockBoughtN(DOCK_REFUEL) = 0, "ENTER on a full tank is neither a purchase nor a denial"
DT_ScriptAt 1000, 40, 50, "2 2 ENTER/4 4 DOWN/6 6 ENTER"
dtLeft = DT_Run%(8)
DT_Assert dockSpentFuel > 0 And dockSpentShield > 0 And dockSpentUpg = 0, "fuel and shields are tallied apart from upgrades"
DT_Assert dockCredIn - credits = dockSpentFuel + dockSpentShield, "spend equals the credits actually taken"
DT_Assert DOCK_TallyStr$(0) = "refuel:1,repair:1", "bought: refuel and repair (" + DOCK_TallyStr$(0) + ")"
DT_ScriptAt 0, 40, -1, "2 2 ENTER"
dtLeft = DT_Run%(4)
DT_Assert DOCK_TallyStr$(1) = "refuel:1" And dockSpentFuel = 0, "broke on REFUEL: one denial, nothing spent"
dockDeniedN(DOCK_REFUEL) = 150 : dockBoughtN(DOCK_UPG0 + UPG_NOVA) = 3
DT_Assert DOCK_TallyStr$(1) = "refuel:99" And DOCK_TallyStr$(0) = "nova:3", "a count tops out at 99 (" + DOCK_TallyStr$(1) + ")"
credits = 77
DOCK_Open
DT_Assert dockCredIn = 77 And DOCK_TallyStr$(0) = "" And DOCK_TallyStr$(1) = "" And DOCK_TallyStr$(2) = "refuel" And dockFrames = 0, "opening the dock starts a fresh visit"
UPG_Reset
Print ""
Print "=== " + LTrim$(Str$(dtPassed + dtFailed)) + " tests: " + LTrim$(Str$(dtPassed)) + " passed, " + LTrim$(Str$(dtFailed)) + " failed ==="
If dtFailed > 0 Then System 1
System 0
