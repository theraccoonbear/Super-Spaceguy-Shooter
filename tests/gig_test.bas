' gig_test.bas -- odd jobs: pay, the stranded tip and the payslip (src/gameplay/giglogic.bas, #271)
'
' Drives the real job table and text (assets/config/gigs.ini) with plain numbers, at every level in
' assets/config/difficulty.ini: the least pay, the cost of mistakes, a stranded worker always
' getting the gap and a tip, a payslip that adds up, and text that fits the screen.
'
' Build: ./tools/buildqb tests/gig_test.bas
' Run:   builds/gig_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/gigs.ini':'CFGGIGS'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/config/venues.ini':'CFGVENUES'

'$INCLUDE:'../src/gameplay/difficulty.bas'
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

Dim gtG As Integer, gtL As Integer, gtB As Integer, gtI As Integer, gtD As Integer, gtGi As Integer
Dim gtOk As Integer, gtOk2 As Integer, gtOk3 As Integer, gtOk4 As Integer, gtSum As Long, gtWas As Long, gtGap(1 To 4) As Long
Dim gtVenues As String
gtVenues = CFG_Parse$(CFG_Sectioned$(_Embedded$("CFGVENUES"), "planets"))
Dim gtSlip As String, gtFirst As String, gtSame As Integer, gtName As String

Print "=== gig_test ==="
Print ""
cfgDifficulty = CFG_Parse$(_EMBEDDED$("CFGDIFFICULTY"))
cfgGigs = CFG_Parse$(_EMBEDDED$("CFGGIGS"))
GT_Assert DLV_Load% <> 0, "difficulty levels load"
GT_Assert GIG_Load% <> 0, "gigs.ini loads (" + gigLoadErr + ")"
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
                GIG_MakeSlip gtG, gtD, gtB, gtGap(gtGi)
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
For gtD = 1 To 5
    GIG_MakeSlip gtG, gtD, 6, 0
    gtSlip = ""
    For gtI = 1 To gigSlipN
        gtSlip = gtSlip + gigSlipTxt(gtI) + Str$(gigSlipAmt(gtI)) + "/"
    Next gtI
    If gtD = 1 Then gtFirst = gtSlip Else If gtSlip = gtFirst Then gtSame = gtSame + 1
    Print "      dock" + Str$(gtD) + ": " + gtSlip
Next gtD
GT_Assert gtSame < 4, "not every dock invents the same deductions"
GIG_MakeSlip gtG, 1, 6, 0
gtSlip = ""
For gtI = 1 To gigSlipN : gtSlip = gtSlip + gigSlipTxt(gtI) + Str$(gigSlipAmt(gtI)) + "/" : Next gtI
GT_Assert gtSlip = gtFirst, "the same dock and shift give the same slip"
GT_Assert gigSlipN = 7 And gigSlipTxt(1) = "GROSS PAY" And gigSlipTxt(6) = "BREAKAGES x6" And gigSlipAmt(6) = -30 And gigSlipTxt(7) = "NET PAY" And gigSlipAmt(7) = 120, "gross, four deductions, 6 breakages at 5, net 120"
GT_Assert GIG_Grade$(0, 46) <> GIG_Grade$(1, 46) And GIG_Grade$(46, 46) <> GIG_Grade$(45, 46), "a perfect shift and an idle one have verdicts of their own"

Print ""
Print "--- the text fits ---"
gtOk = -1 : gtOk2 = -1
For gtI = 1 To gigCutN
    If Len(gigCutTxt(gtI)) > 27 Then gtOk = 0
Next gtI
For gtI = 1 To 5
    If GT_Fits%("grade" + LTrim$(Str$(gtI)), 34) = 0 Then gtOk2 = 0
Next gtI
GT_Assert gtOk, "every deduction leaves room for its amount"
GT_Assert gtOk2, "every verdict fits the payslip"
GT_Assert GT_Fits%("dish_say_ok", 17) And GT_Fits%("dish_say_bad", 17) And GT_Fits%("dish_say_fast", 17), "the cook's lines fit the bubble"
gtOk = -1
For gtI = 1 To gigN
    If InStr("," + gigCue(gtI) + ",", "," + CFG_Get$(gtVenues, CFG_Get$(gtVenues, "planets.default") + ".cue") + ",") = 0 Then gtOk = 0
Next gtI
GT_Assert gtOk, "every job plays versions of the default venue's song"

Print ""
Print "=== " + LTrim$(Str$(gtPassed + gtFailed)) + " tests: " + LTrim$(Str$(gtPassed)) + " passed, " + LTrim$(Str$(gtFailed)) + " failed ==="
If gtFailed > 0 Then System 1
System 0
