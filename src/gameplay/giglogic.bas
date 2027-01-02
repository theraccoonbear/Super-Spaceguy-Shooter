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
'   GIG_LoadLists cuts$, notes$         the texts of assets/payslip_deductions.txt and payslip_smallprint.txt;
'                                       a line that can't be used is left out and told of in gigListWarn
'   GIG_MakeSlip g, bad, gap            fills gigSlipTxt$() / gigSlipAmt&() 1..gigSlipN: the gross, the
'                                       made-up deductions, the mistakes' real cost, the net; and the
'                                       small print, gigNote$(1 To 2)
'   GIG_NoWhy / GIG_Why txt$, n         before it, for a job with several kinds of mistake: a line for
'                                       n of the mistakes; each kind takes the place of a made-up line
'   s$ = GIG_Grade$(bad, total)         the verdict line
'   s$ = GIG_Part$(list$, sep$, n)      part n (from 1) of a separated list, "" past its end
'   n = GIG_Parts%(list$, sep$)         how many parts
' The deductions and the small print are two decks of cards (#630): each is shuffled, dealt from slip to slip,
' and shuffled again when it is used up, so nothing repeats before that. slipDecks (dims.bas) says where both
' are, seed,dealt,size for each; it is kept in the settings file, so the next session goes on from there. A
' list that has grown or shrunk starts a new deck. All of it draws from RNG_SLIP and nothing else does.
' Local variable prefix: gg*

Const GIG_MAX      = 8
Const GIG_SLIP_MAX = 12
Const GIG_WHY_MAX  = 3
Const GIG_SALT     = 271    ' the BD_Hash! row of the jobs' own draws (dishlogic.bas)
Const GIG_CUT_LEN  = 27     ' characters that leave room for the amount
Const GIG_NOTE_LEN = 37
Const GIG_CUTS     = 1      ' the decks
Const GIG_NOTES    = 2

Dim Shared cfgGigs As String, gigLoadErr As String
Dim Shared gigN As Integer
Dim Shared gigId(1 To GIG_MAX) As String, gigTitle(1 To GIG_MAX) As String, gigCue(1 To GIG_MAX) As String, gigBadWord(1 To GIG_MAX) As String
Dim Shared gigFull(1 To GIG_MAX) As Long, gigLeast(1 To GIG_MAX) As Long, gigPerBad(1 To GIG_MAX) As Long
Dim Shared gigTipFull(1 To GIG_MAX) As Long, gigTipLeast(1 To GIG_MAX) As Long, gigTipPerBad(1 To GIG_MAX) As Long
Dim Shared gigCuts As Integer, gigCutLeast As Long, gigCutMost As Long, gigListWarn As String
Dim Shared gigCutN As Integer, gigNoteN As Integer, gigPairNote As String, gigNote(1 To 2) As String
ReDim Shared gigCutTxt(1 To 1) As String, gigCutLo(1 To 1) As Long, gigCutHi(1 To 1) As Long, gigNoteTxt(1 To 1) As String
Dim Shared gigDeckSeed(1 To 2) As Long, gigDeckAt(1 To 2) As Integer
ReDim Shared gigOrder(1 To 1) As Integer    ' the deck being dealt from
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
    gigLoadErr = "" : gigN = 0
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
    gigCuts = Val(CFG_Get$(cfgGigs, "slip_cuts"))
    If gigCuts < 0 Or gigCuts > GIG_SLIP_MAX - 3 Then gigLoadErr = "config/gigs.ini slip_cuts: 0 to " + LTrim$(Str$(GIG_SLIP_MAX - 3)) : Exit Function
    gigCutLeast = Val(GIG_Part$(CFG_Get$(cfgGigs, "slip_range"), ",", 1))
    gigCutMost = Val(GIG_Part$(CFG_Get$(cfgGigs, "slip_range"), ",", 2))
    If gigCutLeast < 0 Or gigCutMost < gigCutLeast Or gigCutMost > 999 Then gigLoadErr = "config/gigs.ini slip_range: least,most, 0 to 999" : Exit Function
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

' The next line of gglnSrc from gglnAt on that is neither empty nor a comment, and gglnAt past it; "" at the end.
Function GIG_ListLine$ (gglnSrc As String, gglnAt As Long)
    Dim gglnEnd As Long, gglnTxt As String
    GIG_ListLine$ = ""
    Do While gglnAt <= Len(gglnSrc)
        gglnEnd = InStr(gglnAt, gglnSrc, Chr$(10))
        If gglnEnd = 0 Then gglnEnd = Len(gglnSrc) + 1
        gglnTxt = Mid$(gglnSrc, gglnAt, gglnEnd - gglnAt)
        gglnAt = gglnEnd + 1
        If Right$(gglnTxt, 1) = Chr$(13) Then gglnTxt = Left$(gglnTxt, Len(gglnTxt) - 1)
        gglnTxt = _Trim$(gglnTxt)
        If gglnTxt <> "" And Left$(gglnTxt, 1) <> ";" Then GIG_ListLine$ = gglnTxt : Exit Function
    Loop
End Function

' Whether text is 1 to ggftMax characters the font has.
Function GIG_FitsLine% (ggftTxt As String, ggftMax As Integer)
    Dim ggftI As Integer
    GIG_FitsLine% = 0
    If Len(ggftTxt) < 1 Or Len(ggftTxt) > ggftMax Then Exit Function
    For ggftI = 1 To Len(ggftTxt)
        If Asc(ggftTxt, ggftI) < 32 Or Asc(ggftTxt, ggftI) > 126 Then Exit Function
    Next ggftI
    GIG_FitsLine% = -1
End Function

' A whole number of 0 to 999, else -1.
Function GIG_Amount& (ggaTxt As String)
    Dim ggaI As Integer
    GIG_Amount& = -1
    If Len(ggaTxt) < 1 Or Len(ggaTxt) > 3 Then Exit Function
    For ggaI = 1 To Len(ggaTxt)
        If Mid$(ggaTxt, ggaI, 1) < "0" Or Mid$(ggaTxt, ggaI, 1) > "9" Then Exit Function
    Next ggaI
    GIG_Amount& = Val(ggaTxt)
End Function

Sub GIG_ListBad (ggbdLine As String, ggbdWhy As String)
    gigListWarn = gigListWarn + ggbdLine + ": " + ggbdWhy + Chr$(10)
End Sub

Sub GIG_LoadLists (ggllCuts As String, ggllNotes As String)
    Dim ggllAt As Long, ggllN As Integer, ggllLine As String, ggllTxt As String, ggllLo As Long, ggllHi As Long, ggllPair As String, ggllOk As Integer
    gigListWarn = "" : gigCutN = 0 : gigNoteN = 0 : gigPairNote = ""
    ggllAt = 1
    Do While GIG_ListLine$(ggllCuts, ggllAt) <> "" : ggllN = ggllN + 1 : Loop
    ReDim gigCutTxt(1 To ggllN + 1) As String, gigCutLo(1 To ggllN + 1) As Long, gigCutHi(1 To ggllN + 1) As Long
    ggllAt = 1
    Do
        ggllLine = GIG_ListLine$(ggllCuts, ggllAt)
        If ggllLine = "" Then Exit Do
        ggllTxt = _Trim$(GIG_Part$(ggllLine, "|", 1))
        If GIG_FitsLine%(ggllTxt, GIG_CUT_LEN) = 0 Then
            GIG_ListBad ggllLine, "left out, needs 1 to" + Str$(GIG_CUT_LEN) + " plain characters"
        Else
            ggllLo = gigCutLeast : ggllHi = gigCutMost
            If GIG_Parts%(ggllLine, "|") > 1 Then
                ggllLo = GIG_Amount&(_Trim$(GIG_Part$(ggllLine, "|", 2)))
                ggllHi = GIG_Amount&(_Trim$(GIG_Part$(ggllLine, "|", 3)))
                If ggllLo < 0 Or ggllHi < ggllLo Or GIG_Parts%(ggllLine, "|") <> 3 Then
                    GIG_ListBad ggllLine, "TEXT|least|most needs two amounts of 0 to 999; slip_range used"
                    ggllLo = gigCutLeast : ggllHi = gigCutMost
                End If
            End If
            gigCutN = gigCutN + 1
            gigCutTxt(gigCutN) = ggllTxt : gigCutLo(gigCutN) = ggllLo : gigCutHi(gigCutN) = ggllHi
        End If
    Loop
    ggllN = 0 : ggllAt = 1
    Do While GIG_ListLine$(ggllNotes, ggllAt) <> "" : ggllN = ggllN + 1 : Loop
    ReDim gigNoteTxt(1 To ggllN + 1) As String
    ggllPair = GIG_Part$(CFG_Get$(cfgGigs, "slip_pair"), "|", 2)
    ggllAt = 1
    Do
        ggllLine = GIG_ListLine$(ggllNotes, ggllAt)
        If ggllLine = "" Then Exit Do
        ggllOk = GIG_FitsLine%(_Trim$(GIG_Part$(ggllLine, "|", 1)), GIG_NOTE_LEN)
        If GIG_Parts%(ggllLine, "|") > 1 Then ggllOk = ggllOk And GIG_FitsLine%(_Trim$(GIG_Part$(ggllLine, "|", 2)), GIG_NOTE_LEN)
        If ggllOk = 0 Or GIG_Parts%(ggllLine, "|") > 2 Then
            GIG_ListBad ggllLine, "left out, needs one or two lines of 1 to" + Str$(GIG_NOTE_LEN) + " plain characters"
        ElseIf ggllPair <> "" And Left$(ggllLine, Len(ggllPair)) = ggllPair Then
            gigPairNote = ggllLine   ' only with its deduction, so it isn't in the deck
        Else
            gigNoteN = gigNoteN + 1
            gigNoteTxt(gigNoteN) = ggllLine
        End If
    Loop
End Sub

Function GIG_DeckSize% (ggdzDeck As Integer)
    If ggdzDeck = GIG_CUTS Then GIG_DeckSize% = gigCutN Else GIG_DeckSize% = gigNoteN
End Function

Sub GIG_NewDeck (ggdnDeck As Integer)
    gigDeckSeed(ggdnDeck) = Int(RNG!(RNG_SLIP) * 16777216)
    gigDeckAt(ggdnDeck) = 0
End Sub

' Both decks from slipDecks; one that doesn't fit its list starts afresh.
Sub GIG_ReadDecks
    Dim ggdrI As Integer, ggdrSeed As Double, ggdrAt As Double
    For ggdrI = 1 To 2
        ggdrSeed = Val(GIG_Part$(slipDecks, ",", ggdrI * 3 - 2))
        ggdrAt = Val(GIG_Part$(slipDecks, ",", ggdrI * 3 - 1))
        If GIG_Parts%(slipDecks, ",") <> 6 Or Val(GIG_Part$(slipDecks, ",", ggdrI * 3)) <> GIG_DeckSize%(ggdrI) Or ggdrSeed < 0 Or ggdrSeed >= 16777216 Or ggdrAt < 0 Or ggdrAt > GIG_DeckSize%(ggdrI) Then
            GIG_NewDeck ggdrI
        Else
            gigDeckSeed(ggdrI) = Int(ggdrSeed) : gigDeckAt(ggdrI) = Int(ggdrAt)
        End If
    Next ggdrI
End Sub

Sub GIG_KeepDecks
    Dim ggdkI As Integer
    slipDecks = ""
    For ggdkI = 1 To 2
        If ggdkI > 1 Then slipDecks = slipDecks + ","
        slipDecks = slipDecks + LTrim$(Str$(gigDeckSeed(ggdkI))) + "," + LTrim$(Str$(gigDeckAt(ggdkI))) + "," + LTrim$(Str$(GIG_DeckSize%(ggdkI)))
    Next ggdkI
End Sub

' gigOrder() for this deck, from its seed alone; the stream goes on where it was.
Sub GIG_Shuffle (ggshDeck As Integer)
    Dim ggshN As Integer, ggshI As Integer, ggshJ As Integer, ggshWas As _Unsigned Long
    ggshN = GIG_DeckSize%(ggshDeck)
    ReDim gigOrder(1 To ggshN + 1) As Integer
    For ggshI = 1 To ggshN : gigOrder(ggshI) = ggshI : Next ggshI
    ggshWas = rngState(RNG_SLIP)
    RNG_SeedStream RNG_SLIP, (gigDeckSeed(ggshDeck))
    For ggshI = ggshN To 2 Step -1
        ggshJ = Int(RNG!(RNG_SLIP) * ggshI) + 1
        Swap gigOrder(ggshI), gigOrder(ggshJ)
    Next ggshI
    rngState(RNG_SLIP) = ggshWas
End Sub

' The next card of the deck GIG_Shuffle last put in order.
Function GIG_Deal% (ggdlDeck As Integer)
    If gigDeckAt(ggdlDeck) >= GIG_DeckSize%(ggdlDeck) Then GIG_NewDeck ggdlDeck : GIG_Shuffle ggdlDeck
    gigDeckAt(ggdlDeck) = gigDeckAt(ggdlDeck) + 1
    GIG_Deal% = gigOrder(gigDeckAt(ggdlDeck))
End Function

' Built from the net up: gross = net + every deduction. The mistakes' line is what they really cost
' this shift (the same shift without them, less this one), so it stops growing at the least pay.
' With GIG_Why lines, each is what its mistakes add to the ones before it; together they are the same.
Sub GIG_MakeSlip (ggmG As Integer, ggmBad As Integer, ggmGap As Long)
    Dim ggmNet As Long, ggmGross As Long, ggmI As Integer, ggmC As Integer, ggmCuts As Integer, ggmSum As Integer, ggmWas As Integer
    Dim ggmGot As Integer, ggmHas As Integer, ggmFee As String, ggmNote As String, ggmHad(1 To GIG_SLIP_MAX) As Integer
    gigSlipN = 0
    ggmNet = GIG_Pay&(ggmG, ggmBad, ggmGap)
    GIG_SlipLine "GROSS PAY", 0
    ggmCuts = gigCuts
    If gigWhyN > 1 Then ggmCuts = ggmCuts + 1 - gigWhyN
    If ggmCuts > gigCutN Then ggmCuts = gigCutN
    ggmFee = GIG_Part$(CFG_Get$(cfgGigs, "slip_pair"), "|", 1)
    GIG_ReadDecks
    GIG_Shuffle GIG_CUTS
    Do While ggmGot < ggmCuts
        ggmC = GIG_Deal%(GIG_CUTS)
        ggmHas = 0
        For ggmI = 1 To ggmGot
            If ggmHad(ggmI) = ggmC Then ggmHas = -1   ' a new deck began on this slip: it has had this card's turn
        Next ggmI
        If ggmHas = 0 Then
            ggmGot = ggmGot + 1
            ggmHad(ggmGot) = ggmC
            GIG_SlipLine gigCutTxt(ggmC), -(gigCutLo(ggmC) + Int(RNG!(RNG_SLIP) * (gigCutHi(ggmC) - gigCutLo(ggmC) + 1)))
            If gigCutTxt(ggmC) = ggmFee Then ggmNote = gigPairNote
        End If
    Loop
    If ggmNote = "" And gigNoteN > 0 Then
        GIG_Shuffle GIG_NOTES
        ggmNote = gigNoteTxt(GIG_Deal%(GIG_NOTES))
    End If
    gigNote(1) = _Trim$(GIG_Part$(ggmNote, "|", 1)) : gigNote(2) = _Trim$(GIG_Part$(ggmNote, "|", 2))
    GIG_KeepDecks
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
