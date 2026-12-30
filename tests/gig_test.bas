' gig_test.bas -- odd jobs: pay, the stranded tip and the payslip (src/gameplay/giglogic.bas, #271)
'
' Drives the real job table and text (assets/config/gigs.ini) with plain numbers, at every level in
' assets/config/difficulty.ini: the least pay, the cost of mistakes, a stranded worker always
' getting the gap and a tip, a payslip that adds up, and text that fits the screen. Then the lists of
' made-up deductions and small print (#630): the shipped files, nothing twice before all had a turn, from one
' session to the next too, the same seed giving the same slips, and lists that are broken, empty or huge.
'
' Build: ./tools/buildqb tests/gig_test.bas
' Run:   builds/gig_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/gigs.ini':'CFGGIGS'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/config/venues.ini':'CFGVENUES'
$EMBED:'assets/payslip_deductions.txt':'SLIPCUTS'
$EMBED:'assets/payslip_smallprint.txt':'SLIPNOTES'

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

Sub DBG_Print (msg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/2d/backdrop.bas'
'$INCLUDE:'../src/gameplay/giglogic.bas'

Dim Shared gtPassed As Integer, gtFailed As Integer

Sub GT_Assert (gtaCond As Integer, gtaName As String)
    If gtaCond Then
        Print "PASS  " + gtaName
        gtPassed = gtPassed + 1
    Else
        Print "FAIL  " + gtaName
        gtFailed = gtFailed + 1
    End If
End Sub

' Every |-separated part of key's value is 1 to gtmMax characters.
Function GT_Fits% (gtmKey As String, gtmMax As Integer)
    Dim gtmV As String, gtmI As Integer
    gtmV = CFG_Get$(cfgGigs, gtmKey)
    GT_Fits% = (GIG_Parts%(gtmV, "|") > 0)
    For gtmI = 1 To GIG_Parts%(gtmV, "|")
        If Len(GIG_Part$(gtmV, "|", gtmI)) < 1 Or Len(GIG_Part$(gtmV, "|", gtmI)) > gtmMax Then GT_Fits% = 0
    Next gtmI
End Function

' The last slip as text, amounts and small print included.
Function GT_Slip$
    Dim gtsI As Integer, gtsOut As String
    For gtsI = 1 To gigSlipN : gtsOut = gtsOut + gigSlipTxt(gtsI) + Str$(gigSlipAmt(gtsI)) + "/" : Next gtsI
    GT_Slip$ = gtsOut + gigNote(1) + "/" + gigNote(2)
End Function

' Which deduction line gtnI of the slip is, 0 for none.
Function GT_CutNo% (gtnI As Integer)
    Dim gtnC As Integer
    GT_CutNo% = 0
    For gtnC = 1 To gigCutN
        If gigCutTxt(gtnC) = gigSlipTxt(gtnI) Then GT_CutNo% = gtnC : Exit Function
    Next gtnC
End Function

' Whether the last slip adds up to the pay.
Function GT_Balances% (gtbG As Integer, gtbBad As Integer, gtbGap As Long)
    Dim gtbI As Integer, gtbSum As Long
    For gtbI = 1 To gigSlipN - 1 : gtbSum = gtbSum + gigSlipAmt(gtbI) : Next gtbI
    GT_Balances% = (gtbSum = gigSlipAmt(gigSlipN)) And (gigSlipAmt(gigSlipN) = GIG_Pay&(gtbG, gtbBad, gtbGap))
End Function

Dim gtG As Integer, gtL As Integer, gtB As Integer, gtI As Integer, gtD As Integer, gtGi As Integer
Dim gtOk As Integer, gtOk2 As Integer, gtOk3 As Integer, gtOk4 As Integer, gtSum As Long, gtWas As Long, gtGap(1 To 4) As Long
Dim gtVenues As String
gtVenues = CFG_Parse$(CFG_Sectioned$(_Embedded$("CFGVENUES"), "planets"))
Dim gtFirst As String, gtName As String, gtSeen(1 To 4000) As Integer, gtC As Integer, gtN As Integer, gtLo As Long, gtHi As Long
Dim gtFee As Integer, gtFees As Integer, gtTxt As String, gtDecks As String, gtRng(1 To RNG_COUNT) As _Unsigned Long, gtPlain As Integer

Print "=== gig_test ==="
Print ""
cfgDifficulty = CFG_Parse$(_EMBEDDED$("CFGDIFFICULTY"))
cfgGigs = CFG_Parse$(_EMBEDDED$("CFGGIGS"))
GT_Assert DLV_Load% <> 0, "difficulty levels load"
GT_Assert GIG_Load% <> 0, "gigs.ini loads (" + gigLoadErr + ")"
GIG_LoadLists _Embedded$("SLIPCUTS"), _Embedded$("SLIPNOTES")
RNG_Seed 7
gtG = GIG_Find%("dishes")
GT_Assert gtG > 0 And gigTitle(gtG) = "DISHWASHER", "the dishwasher is in the job list"
GT_Assert GIG_Find%("nope") = 0, "an unknown job is not found"
GT_Assert GIG_Part$("a|b||d", "|", 2) = "b" And GIG_Part$("a|b||d", "|", 3) = "" And GIG_Part$("a|b||d", "|", 4) = "d" And GIG_Part$("a|b||d", "|", 5) = "", "list parts"

Print ""
Print "--- normal pay: max(75, 150 - 5 x broken) ---"
DLV_Use "normal"
GT_Assert GIG_NormalPay&(gtG, 0) = 150, "nothing broken: 150"
GT_Assert GIG_NormalPay&(gtG, 1) = 145 And GIG_NormalPay&(gtG, 6) = 120, "each breakage costs 5"
GT_Assert GIG_NormalPay&(gtG, 14) = 80 And GIG_NormalPay&(gtG, 15) = 75, "15 broken reach the least pay"
GT_Assert GIG_NormalPay&(gtG, 16) = 75 And GIG_NormalPay&(gtG, 400) = 75, "it never pays less than 75"
DLV_Use "easy"
GT_Assert GIG_NormalPay&(gtG, 0) = 180 And GIG_NormalPay&(gtG, 400) = 90, "Easy (x1.2): 180 down to 90"
DLV_Use "hard"
GT_Assert GIG_NormalPay&(gtG, 0) = 128 And GIG_NormalPay&(gtG, 400) = 64, "Hard (x0.85): 128 down to 64"

Print ""
Print "--- stranded pay: max(normal, gap + tip) ---"
DLV_Use "normal"
GT_Assert GIG_Tip&(gtG, 0) = 25 And GIG_Tip&(gtG, 6) = 19 And GIG_Tip&(gtG, 15) = 10 And GIG_Tip&(gtG, 400) = 10, "the tip: 25, one less per breakage, at least 10"
GT_Assert GIG_Pay&(gtG, 0, 0) = 150 And GIG_Pay&(gtG, 0, -5) = 150, "no gap: normal pay"
GT_Assert GIG_Pay&(gtG, 0, 100) = 150, "a gap the normal pay covers with the tip: normal pay"
GT_Assert GIG_Pay&(gtG, 0, 220) = 245, "a gap of 220: 245"
GT_Assert GIG_Pay&(gtG, 46, 220) = 230, "a gap of 220, everything broken: 230"
GT_Assert GIG_Pay&(gtG, 46, 70) = 80, "a gap of 70, everything broken: 80, above the least pay"

gtGap(1) = 0 : gtGap(2) = 40 : gtGap(3) = 137 : gtGap(4) = 900
For gtL = 1 To DLV_Count%
    DLV_Use DLV_LevelAt$(gtL)
    gtName = DLV_LevelAt$(gtL)
    gtOk = -1 : gtOk2 = -1 : gtOk3 = -1 : gtOk4 = -1
    For gtGi = 1 To 4
        gtWas = 2000000
        For gtB = 0 To 60
            gtSum = GIG_Pay&(gtG, gtB, gtGap(gtGi))
            If gtSum > gtWas Then gtOk = 0
            gtWas = gtSum
            If gtGap(gtGi) > 0 And gtSum < gtGap(gtGi) + 10 Then gtOk2 = 0
            If gtSum < DLV_Round&(75, DLV_M!("credits")) Then gtOk2 = 0
            For gtD = 1 To 5
                GIG_MakeSlip gtG, gtB, gtGap(gtGi)
                gtSum = 0
                For gtI = 1 To gigSlipN - 1
                    gtSum = gtSum + gigSlipAmt(gtI)
                    If gtI > 1 And gigSlipAmt(gtI) > 0 Then gtOk4 = 0
                Next gtI
                If gtSum <> gigSlipAmt(gigSlipN) Or gigSlipAmt(gigSlipN) <> GIG_Pay&(gtG, gtB, gtGap(gtGi)) Then gtOk3 = 0
                If gigSlipAmt(gigSlipN - 1) <> GIG_Pay&(gtG, gtB, gtGap(gtGi)) - GIG_Pay&(gtG, 0, gtGap(gtGi)) Then gtOk4 = 0
            Next gtD
        Next gtB
    Next gtGi
    GT_Assert gtOk, gtName + ": one more breakage never pays more"
    GT_Assert gtOk2, gtName + ": always the least pay, and stranded always the gap and a tip"
    GT_Assert gtOk3, gtName + ": gross less every deduction is the net, and the net is the pay"
    GT_Assert gtOk4, gtName + ": deductions only take away, and breakages show what they really cost"
Next gtL

Print ""
Print "--- the payslip ---"
DLV_Use "normal"
GIG_MakeSlip gtG, 6, 0
Print "      " + GT_Slip$
GT_Assert gigSlipN = 7 And gigSlipTxt(1) = "GROSS PAY" And gigSlipTxt(6) = "BREAKAGES x6" And gigSlipAmt(6) = -30 And gigSlipTxt(7) = "NET PAY" And gigSlipAmt(7) = 120, "gross, four deductions, 6 breakages at 5, net 120"
GT_Assert GIG_Grade$(0, 46) <> GIG_Grade$(1, 46) And GIG_Grade$(46, 46) <> GIG_Grade$(45, 46), "a perfect shift and an idle one have verdicts of their own"

Print ""
Print "--- the text fits ---"
gtOk = -1 : gtOk2 = -1
For gtI = 1 To gigCutN
    If Len(gigCutTxt(gtI)) > 27 Then gtOk = 0
Next gtI
For gtI = 1 To gigNoteN
    If Len(GIG_Part$(gigNoteTxt(gtI), "|", 1)) > 37 Or Len(GIG_Part$(gigNoteTxt(gtI), "|", 2)) > 37 Then gtOk = 0
Next gtI
For gtI = 1 To 5
    If GT_Fits%("grade" + LTrim$(Str$(gtI)), 34) = 0 Then gtOk2 = 0
Next gtI
GT_Assert gtOk, "every deduction leaves room for its amount, and the small print fits"
GT_Assert gtOk2, "every verdict fits the payslip"
GT_Assert GT_Fits%("dish_say_ok", 17) And GT_Fits%("dish_say_bad", 17) And GT_Fits%("dish_say_fast", 17), "the cook's lines fit the bubble"
gtOk = -1
For gtI = 1 To gigN
    If InStr("," + gigCue(gtI) + ",", "," + CFG_Get$(gtVenues, CFG_Get$(gtVenues, "planets.default") + ".cue") + ",") = 0 Then gtOk = 0
Next gtI
GT_Assert gtOk, "every job plays versions of the default venue's song"

Print ""
Print "--- the shipped lists ---"
GT_Assert gigListWarn = "", "every line can be used " + gigListWarn
GT_Assert gigCutN > 100 And gigNoteN >= 7, LTrim$(Str$(gigCutN)) + " deductions and " + LTrim$(Str$(gigNoteN)) + " entries of small print, and one tied to a deduction"
gtOk = -1
For gtI = 2 To gigCutN
    For gtC = 1 To gtI - 1
        If gigCutTxt(gtI) = gigCutTxt(gtC) Then gtOk = 0 : Print "      twice: " + gigCutTxt(gtI)
    Next gtC
    If gigCutTxt(gtI) = "LIKENESS FEE" Then gtFee = gtI
Next gtI
GT_Assert gtOk, "no deduction is there twice"
GT_Assert gtFee > 0 And gigPairNote <> "", "LIKENESS FEE and its small print are there"

Print ""
Print "--- a whole list before anything comes back ---"
slipDecks = "" : gtOk = -1 : gtOk2 = -1 : gtOk3 = -1 : gtN = 0
For gtB = 1 To gigCutN \ 4
    ' as two sessions would: only slipDecks is kept
    If gtB = 11 Then gtDecks = slipDecks : RNG_Seed 99 : slipDecks = gtDecks
    GIG_NoWhy
    GIG_MakeSlip gtG, gtB Mod 9, 0
    If GT_Balances%(gtG, gtB Mod 9, 0) = 0 Then gtOk3 = 0
    For gtI = 2 To 5
        gtC = GT_CutNo%(gtI)
        If gtC = 0 Then gtOk2 = 0 Else If gtSeen(gtC) Then gtOk = 0 Else gtSeen(gtC) = -1 : gtN = gtN + 1
    Next gtI
Next gtB
GT_Assert gtOk And gtOk2 And gtN = (gigCutN \ 4) * 4, LTrim$(Str$(gigCutN \ 4)) + " slips over two sessions: " + LTrim$(Str$(gtN)) + " different deductions"
GT_Assert gtOk3, "  and each adds up"
GIG_MakeSlip gtG, 0, 0
For gtI = 2 To 5
    gtC = GT_CutNo%(gtI)
    If gtSeen(gtC) = 0 Then gtN = gtN + 1
    gtSeen(gtC) = -1
Next gtI
GT_Assert gtN = gigCutN, "the slip after them has the rest: the whole list was used"

slipDecks = "" : gtOk = -1 : gtOk2 = -1 : gtTxt = ""
For gtB = 1 To gigNoteN
    Do   ' slips with the likeness take nothing from the deck
        GIG_MakeSlip gtG, 0, 0
    Loop While gigNote(1) = GIG_Part$(gigPairNote, "|", 1)
    If gigNote(1) = "" Or InStr(gtTxt, gigNote(1)) > 0 Then gtOk = 0
    gtTxt = gtTxt + gigNote(1) + "/"
Next gtB
GT_Assert gtOk, "every entry of small print comes once before any comes again"

gtOk = -1 : gtOk2 = -1 : gtOk3 = -1 : gtOk4 = -1 : gtLo = 999 : gtHi = 0 : gtFees = 0
For gtB = 1 To 2000
    gtG = 1 + (gtB And 1)
    gtWas = (gtB Mod 3) * 110
    GIG_NoWhy
    If gtG = 2 Then GIG_Why "SPILLED x2", 6 : GIG_Why "GONE COLD", 3
    GIG_MakeSlip gtG, 9, gtWas
    If GT_Balances%(gtG, 9, gtWas) = 0 Then gtOk = 0
    gtPlain = 0
    For gtI = 2 To 6 - gtG
        gtC = GT_CutNo%(gtI)
        If gtC = gtFee Then
            gtPlain = -1 : gtFees = gtFees + 1
            If gigSlipAmt(gtI) <> 0 Then gtOk2 = 0
        ElseIf gtC Then
            If -gigSlipAmt(gtI) < gtLo Then gtLo = -gigSlipAmt(gtI)
            If -gigSlipAmt(gtI) > gtHi Then gtHi = -gigSlipAmt(gtI)
        Else
            gtOk4 = 0
        End If
        For gtL = 2 To gtI - 1
            If gigSlipTxt(gtL) = gigSlipTxt(gtI) Then gtOk4 = 0
        Next gtL
    Next gtI
    If gtPlain <> (gigNote(1) = GIG_Part$(gigPairNote, "|", 1)) Then gtOk3 = 0
Next gtB
GT_Assert gtOk, "2000 slips of both jobs, stranded or not: each adds up to the real pay"
GT_Assert gtOk4, "no slip has a deduction twice, where one deck follows another either"
GT_Assert gtFees > 20 And gtOk2, "LIKENESS FEE is always 0 (" + LTrim$(Str$(gtFees)) + " times)"
GT_Assert gtOk3, "its small print is there whenever it is, and never else"
GT_Assert gtLo = 3 And gtHi = 20, "the other amounts are slip_range's," + Str$(gtLo) + " to" + Str$(gtHi)

Print ""
Print "--- the same seed, the same slips ---"
GIG_NoWhy
gtG = 1
For gtD = 1 To 2
    RNG_Seed 5 : slipDecks = "" : gtTxt = ""
    For gtI = 1 To RNG_COUNT : gtRng(gtI) = rngState(gtI) : Next gtI
    For gtB = 1 To 40 : GIG_MakeSlip gtG, 3, 0 : gtTxt = gtTxt + GT_Slip$ : Next gtB
    If gtD = 1 Then gtFirst = gtTxt
Next gtD
GT_Assert gtTxt = gtFirst And Len(gtTxt) > 4000, "40 slips repeat exactly"
gtOk = -1
For gtI = 1 To RNG_COUNT
    If gtI <> RNG_SLIP And gtRng(gtI) <> rngState(gtI) Then gtOk = 0
Next gtI
GT_Assert gtOk And gtRng(RNG_SLIP) <> rngState(RNG_SLIP), "and only RNG_SLIP has moved"
RNG_Seed 6 : slipDecks = ""
GIG_MakeSlip gtG, 3, 0
GT_Assert Left$(gtFirst, Len(GT_Slip$)) <> GT_Slip$, "another seed gives another slip"

Print ""
Print "--- decks and lists that make no sense ---"
gtOk = -1
For gtI = 1 To 7
    Select Case gtI
        Case 1 : slipDecks = "x"
        Case 2 : slipDecks = "1,2,3"
        Case 3 : slipDecks = "5,9999," + LTrim$(Str$(gigCutN)) + ",5,9999," + LTrim$(Str$(gigNoteN))
        Case 4 : slipDecks = "-5,-1," + LTrim$(Str$(gigCutN)) + ",1e30,1," + LTrim$(Str$(gigNoteN))
        Case 5 : slipDecks = "5,3,40,5,3,40"
        Case 6 : slipDecks = ",,,,,"
        Case 7 : slipDecks = "a,b,c,d,e,f"
    End Select
    GIG_MakeSlip gtG, 2, 0
    If GT_Balances%(gtG, 2, 0) = 0 Or gigSlipN <> 7 Or gigNote(1) = "" Or GIG_Parts%(slipDecks, ",") <> 6 Then gtOk = 0
Next gtI
GT_Assert gtOk, "a kept place that fits no deck: new ones"
GIG_LoadLists "", ""
GIG_MakeSlip gtG, 2, 0
GT_Assert gigSlipN = 3 And GT_Balances%(gtG, 2, 0) And gigNote(1) = "" And gigNote(2) = "" And gigSlipAmt(1) = 150, "empty lists: the gross, the breakages and the net, with no small print"
GIG_Why "A x1", 1 : GIG_Why "B", 1
GIG_MakeSlip gtG, 2, 0
GT_Assert gigSlipN = 4 And GT_Balances%(gtG, 2, 0), "  and with two kinds of mistakes"
GIG_NoWhy
gtTxt = "; only comments" + Chr$(13) + Chr$(10) + Chr$(10) + "  " + Chr$(10)
GIG_LoadLists gtTxt, gtTxt
GT_Assert gigCutN = 0 And gigNoteN = 0 And gigListWarn = "", "comments and blank lines are nothing"
gtTxt = "ONE" + Chr$(13) + Chr$(10) + "  TWO |4| 6 " + Chr$(13) + Chr$(10) + "|3|4" + Chr$(10) + String$(28, "X") + Chr$(10) + "THREE|9|4" + Chr$(10) + "FOUR|x|y" + Chr$(10) + "FIVE|5" + Chr$(10) + "SIX|-3|4" + Chr$(10) + "CAF" + Chr$(200) + Chr$(10) + "SEVEN|1|2|3"
GIG_LoadLists gtTxt, "A LINE" + Chr$(10) + String$(38, "X") + Chr$(10) + "B|" + String$(38, "X") + Chr$(10) + "C|D|E" + Chr$(10) + "F|G"
gtOk = (gigCutN = 7 And gigCutTxt(1) = "ONE" And gigCutTxt(2) = "TWO" And gigCutLo(2) = 4 And gigCutHi(2) = 6)
For gtI = 3 To gigCutN
    If gigCutLo(gtI) <> 3 Or gigCutHi(gtI) <> 20 Then gtOk = 0
Next gtI
GT_Assert gtOk, "a line too long, empty or with characters the font lacks is left out; amounts that make no sense become slip_range"
GT_Assert gigNoteN = 2 And gigNoteTxt(1) = "A LINE" And gigNoteTxt(2) = "F|G", "so is small print too long or of three lines"
gtN = 0
For gtI = 1 To Len(gigListWarn) : gtN = gtN - (Mid$(gigListWarn, gtI, 1) = Chr$(10)) : Next gtI
GT_Assert gtN = 11, "each with a warning (" + LTrim$(Str$(gtN)) + ")"
GIG_LoadLists "ONE" + Chr$(10) + "TWO", "ONLY"
gtOk = -1
For gtB = 1 To 20
    GIG_MakeSlip gtG, 2, 0
    If gigSlipN <> 5 Or gigSlipTxt(2) = gigSlipTxt(3) Or gigNote(1) <> "ONLY" Or GT_Balances%(gtG, 2, 0) = 0 Then gtOk = 0
Next gtB
GT_Assert gtOk, "a list shorter than the slip: all of it, each once"
gtTxt = ""
For gtI = 1 To 3000 : gtTxt = gtTxt + "JOKE" + Str$(gtI) + Chr$(10) : gtSeen(gtI) = 0 : Next gtI
GIG_LoadLists gtTxt, gtTxt
slipDecks = "" : gtOk = -1
For gtB = 1 To 750
    GIG_MakeSlip gtG, 2, 0
    For gtI = 2 To 5
        gtC = Val(Mid$(gigSlipTxt(gtI), 6))
        If gtSeen(gtC) Then gtOk = 0
        gtSeen(gtC) = -1
    Next gtI
Next gtB
GT_Assert gigCutN = 3000 And gigNoteN = 3000 And gtOk, "3000 lines: 750 slips and nothing twice"

Print ""
Print "=== " + LTrim$(Str$(gtPassed + gtFailed)) + " tests: " + LTrim$(Str$(gtPassed)) + " passed, " + LTrim$(Str$(gtFailed)) + " failed ==="
If gtFailed > 0 Then System 1
System 0
