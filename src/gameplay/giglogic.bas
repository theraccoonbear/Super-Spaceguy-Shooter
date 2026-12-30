' giglogic.bas -- the odd jobs: the list of them, what a shift pays, and the payslip (#271)
'
' Jobs, pay and text come from assets/config/gigs.ini (see the comments there). No drawing, input
' or credits here: the caller passes the dock, the mistakes and, when the player is stranded, the
' gap in credits to the next jump as plain numbers, so tests drive it directly:
'   ok = GIG_Load%                      read the jobs (cfgGigs parsed first); 0 + gigLoadErr
'   g = GIG_Find%(id$)                  a job's number, 0 when there is none
'   p = GIG_NormalPay&(g, bad)          the pay for a shift with bad mistakes, at the level in use
'   t = GIG_Tip&(g, bad)                what a stranded worker gets over the gap
'   p = GIG_Pay&(g, bad, gap)           the pay: normal, or at least gap + tip when gap > 0
'   GIG_MakeSlip g, dock, bad, gap      fills gigSlipTxt$() / gigSlipAmt&() 1..gigSlipN: the gross,
'                                       the made-up deductions, the mistakes' real cost, the net
'   GIG_NoWhy / GIG_Why txt$, n         before it, for a job with several kinds of mistake: a line for
'                                       n of the mistakes; each kind takes the place of a made-up line
'   s$ = GIG_Grade$(bad, total)         the verdict line
'   s$ = GIG_Part$(list$, sep$, n)      part n (from 1) of a separated list, "" past its end
'   n = GIG_Parts%(list$, sep$)         how many parts
' The same dock always gives the same payslip deductions (BD_Hash!, no random stream).
' Local variable prefix: gg*

Const GIG_MAX      = 8
Const GIG_CUT_MAX  = 16
Const GIG_SLIP_MAX = 12
Const GIG_WHY_MAX  = 3
Const GIG_SALT     = 271

Dim Shared cfgGigs As String, gigLoadErr As String
Dim Shared gigN As Integer
Dim Shared gigId(1 To GIG_MAX) As String, gigTitle(1 To GIG_MAX) As String, gigCue(1 To GIG_MAX) As String, gigBadWord(1 To GIG_MAX) As String
Dim Shared gigFull(1 To GIG_MAX) As Long, gigLeast(1 To GIG_MAX) As Long, gigPerBad(1 To GIG_MAX) As Long
Dim Shared gigTipFull(1 To GIG_MAX) As Long, gigTipLeast(1 To GIG_MAX) As Long, gigTipPerBad(1 To GIG_MAX) As Long
Dim Shared gigCutN As Integer, gigCuts As Integer
Dim Shared gigCutTxt(1 To GIG_CUT_MAX) As String, gigCutLo(1 To GIG_CUT_MAX) As Long, gigCutHi(1 To GIG_CUT_MAX) As Long
Dim Shared gigSlipN As Integer
Dim Shared gigSlipTxt(1 To GIG_SLIP_MAX) As String, gigSlipAmt(1 To GIG_SLIP_MAX) As Long
Dim Shared gigWhyN As Integer, gigWhyTxt(1 To GIG_WHY_MAX) As String, gigWhyBad(1 To GIG_WHY_MAX) As Integer

Function GIG_Part$ (ggpSrc As String, ggpSep As String, ggpN As Integer)
    Dim ggpAt As Integer, ggpTo As Integer, ggpI As Integer
    GIG_Part$ = ""
    ggpAt = 1
    For ggpI = 2 To ggpN
        ggpTo = InStr(ggpAt, ggpSrc, ggpSep)
        If ggpTo = 0 Then Exit Function
        ggpAt = ggpTo + 1
    Next ggpI
    ggpTo = InStr(ggpAt, ggpSrc, ggpSep)
    If ggpTo = 0 Then ggpTo = Len(ggpSrc) + 1
    GIG_Part$ = Mid$(ggpSrc, ggpAt, ggpTo - ggpAt)
End Function

Function GIG_Parts% (ggnSrc As String, ggnSep As String)
    Dim ggnI As Integer, ggnN As Integer
    If Len(ggnSrc) = 0 Then GIG_Parts% = 0 : Exit Function
    ggnN = 1
    For ggnI = 1 To Len(ggnSrc)
        If Mid$(ggnSrc, ggnI, 1) = ggnSep Then ggnN = ggnN + 1
    Next ggnI
    GIG_Parts% = ggnN
End Function

Function GIG_Load%
    Dim gglLine As String, gglI As Integer
    GIG_Load% = 0
    gigLoadErr = "" : gigN = 0 : gigCutN = 0
    For gglI = 1 To GIG_MAX
        gglLine = CFG_Get$(cfgGigs, "job" + LTrim$(Str$(gglI)))
        If gglLine = "" Then Exit For
        If GIG_Parts%(gglLine, "|") <> 10 Then gigLoadErr = "config/gigs.ini job" + LTrim$(Str$(gglI)) + " needs 10 parts" : Exit Function
        gigId(gglI) = GIG_Part$(gglLine, "|", 1)
        gigTitle(gglI) = GIG_Part$(gglLine, "|", 2)
        gigCue(gglI) = GIG_Part$(gglLine, "|", 3)
        gigFull(gglI) = Val(GIG_Part$(gglLine, "|", 4))
        gigLeast(gglI) = Val(GIG_Part$(gglLine, "|", 5))
        gigPerBad(gglI) = Val(GIG_Part$(gglLine, "|", 6))
        gigTipFull(gglI) = Val(GIG_Part$(gglLine, "|", 7))
        gigTipLeast(gglI) = Val(GIG_Part$(gglLine, "|", 8))
        gigTipPerBad(gglI) = Val(GIG_Part$(gglLine, "|", 9))
        gigBadWord(gglI) = GIG_Part$(gglLine, "|", 10)
        If gigLeast(gglI) < 1 Or gigFull(gglI) < gigLeast(gglI) Or gigPerBad(gglI) < 0 Then gigLoadErr = "config/gigs.ini job" + LTrim$(Str$(gglI)) + ": needs full pay >= least pay >= 1" : Exit Function
        If gigTipLeast(gglI) < 0 Or gigTipFull(gglI) < gigTipLeast(gglI) Or gigTipPerBad(gglI) < 0 Then gigLoadErr = "config/gigs.ini job" + LTrim$(Str$(gglI)) + ": needs tip >= least tip >= 0" : Exit Function
        gigN = gglI
    Next gglI
    If gigN = 0 Then gigLoadErr = "config/gigs.ini has no job1" : Exit Function
    For gglI = 1 To GIG_CUT_MAX
        gglLine = CFG_Get$(cfgGigs, "cut" + LTrim$(Str$(gglI)))
        If gglLine = "" Then Exit For
        gigCutTxt(gglI) = GIG_Part$(gglLine, "|", 1)
        gigCutLo(gglI) = Val(GIG_Part$(gglLine, "|", 2))
        gigCutHi(gglI) = Val(GIG_Part$(gglLine, "|", 3))
        If gigCutLo(gglI) < 1 Or gigCutHi(gglI) < gigCutLo(gglI) Then gigLoadErr = "config/gigs.ini cut" + LTrim$(Str$(gglI)) + ": needs most >= least >= 1" : Exit Function
        gigCutN = gglI
    Next gglI
    gigCuts = Val(CFG_Get$(cfgGigs, "slip_cuts"))
    If gigCuts < 0 Or gigCuts > gigCutN Or gigCuts > GIG_SLIP_MAX - 3 Then gigLoadErr = "config/gigs.ini slip_cuts: more than there are cuts" : Exit Function
    GIG_Load% = -1
End Function

Function GIG_Find% (ggfId As String)
    Dim ggfI As Integer
    GIG_Find% = 0
    For ggfI = 1 To gigN
        If gigId(ggfI) = ggfId Then GIG_Find% = ggfI : Exit Function
    Next ggfI
End Function

Function GIG_NormalPay& (ggnpG As Integer, ggnpBad As Integer)
    Dim ggnpP As Long
    ggnpP = gigFull(ggnpG) - gigPerBad(ggnpG) * ggnpBad
    If ggnpP < gigLeast(ggnpG) Then ggnpP = gigLeast(ggnpG)
    GIG_NormalPay& = DLV_Round&(ggnpP, DLV_M!("credits"))
End Function

Function GIG_Tip& (ggtG As Integer, ggtBad As Integer)
    Dim ggtT As Long
    ggtT = gigTipFull(ggtG) - gigTipPerBad(ggtG) * ggtBad
    If ggtT < gigTipLeast(ggtG) Then ggtT = gigTipLeast(ggtG)
    GIG_Tip& = ggtT
End Function

Function GIG_Pay& (ggpyG As Integer, ggpyBad As Integer, ggpyGap As Long)
    Dim ggpyP As Long
    ggpyP = GIG_NormalPay&(ggpyG, ggpyBad)
    If ggpyGap > 0 Then
        If ggpyGap + GIG_Tip&(ggpyG, ggpyBad) > ggpyP Then ggpyP = ggpyGap + GIG_Tip&(ggpyG, ggpyBad)
    End If
    GIG_Pay& = ggpyP
End Function

Sub GIG_SlipLine (ggslTxt As String, ggslAmt As Long)
    gigSlipN = gigSlipN + 1
    gigSlipTxt(gigSlipN) = ggslTxt
    gigSlipAmt(gigSlipN) = ggslAmt
End Sub

' Job ggbG's bit in a set of jobs (shiftPaidJobs, story_shiftN).
Function GIG_Bit% (ggbG As Integer)
    GIG_Bit% = 2 ^ (ggbG - 1)
End Function

Sub GIG_NoWhy
    gigWhyN = 0
End Sub

Sub GIG_Why (ggwTxt As String, ggwBad As Integer)
    If gigWhyN >= GIG_WHY_MAX Then Exit Sub
    gigWhyN = gigWhyN + 1
    gigWhyTxt(gigWhyN) = ggwTxt : gigWhyBad(gigWhyN) = ggwBad
End Sub

' Built from the net up: gross = net + every deduction. The mistakes' line is what they really cost
' this shift (the same shift without them, less this one), so it stops growing at the least pay.
' With GIG_Why lines, each is what its mistakes add to the ones before it; together they are the same.
Sub GIG_MakeSlip (ggmG As Integer, ggmDock As Integer, ggmBad As Integer, ggmGap As Long)
    Dim ggmNet As Long, ggmGross As Long, ggmI As Integer, ggmC As Integer, ggmFirst As Integer, ggmCuts As Integer, ggmSum As Integer, ggmWas As Integer
    gigSlipN = 0
    ggmNet = GIG_Pay&(ggmG, ggmBad, ggmGap)
    GIG_SlipLine "GROSS PAY", 0
    If gigCutN > 0 Then ggmFirst = (ggmDock * 3) Mod gigCutN
    ggmCuts = gigCuts
    If gigWhyN > 1 Then ggmCuts = ggmCuts + 1 - gigWhyN
    For ggmI = 1 To ggmCuts
        ggmC = ((ggmFirst + ggmI - 1) Mod gigCutN) + 1
        GIG_SlipLine gigCutTxt(ggmC), -(gigCutLo(ggmC) + Int(BD_Hash!(ggmDock, GIG_SALT, 1 + ggmI) * (gigCutHi(ggmC) - gigCutLo(ggmC) + 1)))
    Next ggmI
    If gigWhyN = 0 Then GIG_SlipLine gigBadWord(ggmG) + " x" + LTrim$(Str$(ggmBad)), ggmNet - GIG_Pay&(ggmG, 0, ggmGap)
    For ggmI = 1 To gigWhyN
        ggmWas = ggmSum
        ggmSum = ggmSum + gigWhyBad(ggmI)
        If ggmSum > ggmBad Or ggmI = gigWhyN Then ggmSum = ggmBad
        GIG_SlipLine gigWhyTxt(ggmI), GIG_Pay&(ggmG, ggmSum, ggmGap) - GIG_Pay&(ggmG, ggmWas, ggmGap)
    Next ggmI
    ggmGross = ggmNet
    For ggmI = 2 To gigSlipN
        ggmGross = ggmGross - gigSlipAmt(ggmI)
    Next ggmI
    gigSlipAmt(1) = ggmGross
    GIG_SlipLine "NET PAY", ggmNet
End Sub

Function GIG_Grade$ (gggBad As Integer, gggTotal As Integer)
    Dim gggI As Integer, gggLine As String
    GIG_Grade$ = ""
    For gggI = 1 To 9
        gggLine = CFG_Get$(cfgGigs, "grade" + LTrim$(Str$(gggI)))
        If gggLine = "" Then Exit Function
        GIG_Grade$ = GIG_Part$(gggLine, "|", 2)
        If CLng(gggBad) * 100 <= CLng(gggTotal) * Val(GIG_Part$(gggLine, "|", 1)) Then Exit Function
    Next gggI
End Function
