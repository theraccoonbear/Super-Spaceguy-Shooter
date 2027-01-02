' credits.bas -- earning credits, and cashing the leftovers in for score at the end of a run (#268)
'
' The credit amounts and the bonus rate come from assets/config/economy.ini (UPG_Load reads
' them). The balance itself (credits, creditsEarned, creditsSpent) is in dims.bas.
'   CR_Add n                       earn n credits
'   CR_StageClear                  a stage-clear's worth (crStage)
'   ok = CR_PayShift%(n, dock, job)  a cantina shift's wages (#611): n credits, once per job and dock (#624);
'                                  job is its GIG_Bit%
'   j = CR_ShiftJobs%(dock)        the jobs that dock has paid (shiftPaidDock, shiftPaidJobs)
'   ok = CR_WorkLeft%(dock)        it has a job left to pay
'   w = CR_WagesLeft&              the wages still in the balance: other credits are spent first
'   pts = CR_BonusPoints&(c, rate) leftover credits -> score points, rounded down
'   CR_CashOut                     end of a run (win or death): add the bonus to score once, for the credits
'                                  that aren't wages, zero the credits, log credit_bonus; later calls do nothing
'   CR_CashOutWin                  the same, then show the tally on the title (HUD_RunTally)
'   CR_ShipBonusWin                a win only (#494): each ship left (shipLives) adds crShipRate to
'                                  score once, logs ship_bonus and extends the tally; later calls do nothing
'   CR_EggRun reason$, loops       the run became an easter-egg run (#378: the slingshot's 1UP collected):
'                                  runEgg set, run_flag logged once; such a run never updates the local
'                                  high score (SEQ_SaveHighScore) and its score is posted with egg=1, which
'                                  the server keeps off the leaderboard
'   t$ = CR_EggLine$               the win tally's line for an easter-egg run, "" otherwise
'   CR_ResetRun                    new run (GAME_ResetState): the cash-out may happen again
'   ok = CR_ParseArg%(s$, n)       --credits <n> validation
' No rendering here (HUD_RunTally and the game-over screen show crBonusPts).
' Local variable prefix: cr*

Dim Shared crKill As Long, crBoss As Long, crStage As Long
Dim Shared crAstNear As Long, crAstKill As Long, crAstSurvive As Long
Dim Shared crBonusRate As Double : crBonusRate = 1   ' score points per leftover credit (credit_bonus_rate)
Dim Shared crBonusDone As Integer : crBonusDone = -1   ' -1 = cashed out, or no run started yet (boot reaches the title too)
Dim Shared crBonusCredits As Long, crBonusPts As Long
Dim Shared crTallyTimer As Integer                  ' frames the win tally stays on the title
Dim Shared crTallyLen As Integer                    ' crTallyTimer when the tally started (HUD_RunTally counts up from it)
Dim Shared crShipRate As Long : crShipRate = 2000   ' score points per ship left on a win (ship_bonus)
Dim Shared crShipDone As Integer : crShipDone = -1
Dim Shared crShipCount As Integer, crShipPts As Long
Const CR_TALLY_FRAMES = 300   ' the tally with one bonus line counting up
Const CR_TALLY_STEP = 60      ' frames each bonus line counts up for

Sub CR_Add (crN As Long)
    creditsWages = CR_WagesLeft&   ' what spending took from the wages stays taken
    credits = credits + crN
    creditsEarned = creditsEarned + crN
End Sub

Function CR_WagesLeft&
    CR_WagesLeft& = creditsWages
    If creditsWages > credits Then CR_WagesLeft& = credits
End Function

Function CR_ShiftJobs% (crsjDock As Integer)
    CR_ShiftJobs% = 0
    If crsjDock = shiftPaidDock Then CR_ShiftJobs% = shiftPaidJobs
End Function

Function CR_WorkLeft% (crwkDock As Integer)
    CR_WorkLeft% = ((CR_ShiftJobs%(crwkDock) And shiftJobsAll) <> shiftJobsAll)
End Function

Function CR_PayShift% (crpsN As Long, crpsDock As Integer, crpsJob As Integer)
    CR_PayShift% = 0
    If CR_ShiftJobs%(crpsDock) And crpsJob Then Exit Function
    If crpsDock <> shiftPaidDock Then shiftJobsBefore = shiftJobsBefore Or shiftPaidJobs
    shiftPaidJobs = CR_ShiftJobs%(crpsDock) Or crpsJob
    shiftPaidDock = crpsDock
    CR_Add crpsN
    creditsWages = creditsWages + crpsN
    CR_PayShift% = -1
End Function

Sub CR_StageClear
    CR_Add crStage
End Sub

Function CR_BonusPoints& (crbCredits As Long, crbRate As Double)
    If crbCredits <= 0 Or crbRate <= 0 Then CR_BonusPoints& = 0 : Exit Function
    CR_BonusPoints& = Int(crbCredits * crbRate + 0.000001)   ' e.g. 7 x 0.3 is 2.0999...: still 2
End Function

Sub CR_CashOut
    If crBonusDone Then Exit Sub
    crBonusDone = -1
    crBonusCredits = credits - CR_WagesLeft&
    crBonusPts = CR_BonusPoints&(crBonusCredits, crBonusRate)
    score = score + crBonusPts
    TELEM_CreditBonus crBonusCredits, crBonusRate, crBonusPts   ' before the zero: it notes what was left
    credits = 0 : creditsWages = 0
End Sub

' Win path (sequence.bas): cash out and keep the tally up on the title for a few seconds.
Sub CR_CashOutWin
    If crBonusDone Then Exit Sub
    CR_CashOut
    If crBonusCredits > 0 Then crTallyTimer = CR_TALLY_FRAMES : crTallyLen = crTallyTimer
End Sub

' Win path only, after CR_CashOutWin (#494): every ship left, the one flying included, is worth
' crShipRate points. Its tally line counts up after the credits line, or alone if no credits.
Sub CR_ShipBonusWin
    If crShipDone Then Exit Sub
    crShipDone = -1
    crShipCount = shipLives
    If crShipCount < 0 Then crShipCount = 0
    crShipPts = crShipCount * crShipRate
    score = score + crShipPts
    TELEM_ShipBonus crShipCount, crShipRate, crShipPts
    If crShipPts > 0 Then
        If crTallyTimer > 0 Then crTallyTimer = crTallyTimer + CR_TALLY_STEP Else crTallyTimer = CR_TALLY_FRAMES
        crTallyLen = crTallyTimer
    End If
    ' an easter-egg run (#378) shows its tally line even with no bonus to count
    If runEgg And crTallyTimer = 0 Then crTallyTimer = CR_TALLY_FRAMES : crTallyLen = crTallyTimer
End Sub

Sub CR_ResetRun
    crBonusDone = 0 : crBonusCredits = 0 : crBonusPts = 0 : crTallyTimer = 0 : crTallyLen = 0
    crShipDone = 0 : crShipCount = 0 : crShipPts = 0
    runEgg = 0
    creditsWages = 0 : shiftPaidDock = 0 : shiftPaidJobs = 0 : shiftJobsBefore = 0
End Sub

' --credits <n>: a whole number 0..999999999. 0 (and crpN untouched) if it isn't one.
Function CR_ParseArg% (crpS As String, crpN As Long)
    Dim crpI As Integer
    CR_ParseArg% = 0
    If Len(crpS) = 0 Or Len(crpS) > 9 Then Exit Function
    For crpI = 1 To Len(crpS)
        If Mid$(crpS, crpI, 1) < "0" Or Mid$(crpS, crpI, 1) > "9" Then Exit Function
    Next crpI
    crpN = Val(crpS)
    CR_ParseArg% = -1
End Function

' A 1UP was collected (#378): from now on this run is an easter-egg run. Flagged on the first one
' only; loops is the wormhole loop count it came from (telemetry).
Sub CR_EggRun (crerReason As String, crerLoops As Integer)
    If runEgg Then Exit Sub
    runEgg = -1
    TELEM_RunFlag crerReason, crerLoops
End Sub

Function CR_EggLine$
    CR_EggLine$ = ""
    If runEgg Then CR_EggLine$ = "EGG RUN - NO HIGH SCORE"
End Function
