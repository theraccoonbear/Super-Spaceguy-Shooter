' venuelogic.bas -- which cantina a planet has and what is in it, without drawing (#615)
'
' assets/config/venues.ini holds a [section] per venue and says which planet has which; the art spec is
' docs/narrator.md, "The cantinas". The pictures are loaded by cantinaart.bas.
'   ok = VEN_Load%(text$)       read the file; 0 + venLoadErr when it names no usable default
'   v$ = VEN_ForPlanet$(n)      the venue of planet n (dock n is at planet n); the default for one not listed
'   VEN_Pick n                  use planet n's venue, or venForce when --scene cantina:<venue> set it
'   VEN_Use id$                 use this venue: fills venPiece(), venStage(), venPatron() and the places below
'   v$ = VEN_Key$(key$)         a setting of the venue in use; one it leaves out is the default venue's
'   p = VEN_Find%(id$)          the piece of that name, 0 for none
'   c = VEN_Pose%(p, beat#)     the cell of piece p at this place in the song
'   w$ = VEN_SheetWhy$(p, w, h) "" when a w x h picture fits piece p, else why not
'   VEN_UseClose place$         the places of a close-up (cantinaclose.bas): a venue's, or VEN_BAR_SIDE's
'   w$ = VEN_CloseWhy$(f, w, h) VEN_SheetWhy$ for a picture of that close-up: VEN_CLOSE, VEN_CLOSE_LOGO,
'                               VEN_CLOSE_HEADS or VEN_CLOSE_EYES
'   n = VEN_Speaker%(line)      who of the venue's speakers has the singer's line of that number; 1 is the singer
'   v$ = VEN_SpeakerName$(n)    his name on the panel
'   v$ = VEN_SpeakerVoice$(n)   his voice, a voice.<id> of speech.ini; "" for the default one. n as CAN_Speaker%: after
'                               VEN_SPEAKERS comes the cook, of [bar], and 0 is the customer
'   v$ = VEN_OwnKey$(key$)      a setting of the venue in use, "" when it leaves it out: the close-up's
'                               settings are places on its own picture, so the default venue's don't fit
'   v$ = VEN_BarKey$(key$)      a setting of [bar]: the cook, his lines and his close-up are the same everywhere
' A piece is one picture file: a row of cells of the same size. Pieces VEN_ROOM to VEN_COOK are always
' there (w = 0 for a bar or table of "none"); the band and the patrons follow, then the VEN_RIDE_N pieces
' of the delivery ride (#624), number venRide + VEN_R_*.
' Local variable prefix: ve*

Const VEN_ROOM       = 1
Const VEN_KITCHEN    = 2
Const VEN_PLATES     = 3
Const VEN_BAR        = 4
Const VEN_TABLE      = 5
Const VEN_COOK       = 6
Const VEN_BAND_MAX   = 8     ' fixed tables: more than this is a warning, and the rest are left out
Const VEN_PATRON_MAX = 8
Const VEN_R_STREET   = 0
Const VEN_R_BIKE     = 1
Const VEN_R_FORKLIFT = 2
Const VEN_R_TUG      = 3
Const VEN_R_CART     = 4
Const VEN_R_SLICK    = 5
Const VEN_R_PICKET   = 6
Const VEN_R_CUSTOMER = 7
Const VEN_R_FOOD     = 8
Const VEN_RIDE_N     = 9
Const VEN_PIECE_MAX  = 31    ' VEN_COOK + the band, the patrons and the ride's
Const VEN_CELL_MAX   = 8
Const VEN_CAST_MIN   = 12    ' px: the smallest mouth cell must fit on the singer
Const VEN_W          = 320
Const VEN_H          = 240
Const VEN_CLOSE       = "closeup"           ' the close-up's files
Const VEN_CLOSE_LOGO  = "closeuplogo"
Const VEN_CLOSE_MOUTH = "closeupmouth"      ' and the speaker's number
Const VEN_CLOSE_HEADS = "closeuppatrons"
Const VEN_CLOSE_EYES  = "closeupeyes"
Const VEN_BAR_SIDE    = "bar"               ' the section and folder of the bar's close-up and its cook, the same in every venue; no venue's name
Const VEN_SPEAKERS   = 4
Const VEN_LAMP_MAX   = 4
Const VEN_HEAD_MAX   = 8
Const VEN_EYE_MAX    = 4
Const VEN_KIT_COOK   = "kitchencook"     ' the cook in a painted kitchen, in the bar's folder (kitchencook.bas)
Const VEN_KIT_EYES   = "kitcheneyes"
Const VEN_KIT_MOUTH  = "kitchenmouth"
Const VEN_TAKEN      = " room kitchen plates bar table cook mouth banner none street bike forklift tug cart slick picket customer food "   ' names no character may have, nor one that starts with closeup

Type VEN_PieceT
    x As Integer
    y As Integer
    w As Integer
    h As Integer
    cells As Integer
    rate As Double
    lag As Double
End Type

Dim Shared cfgVenues As String, venLoadErr As String
Dim Shared venId As String, venForce As String
Dim Shared venPieceN As Integer
Dim Shared venPiece(1 To VEN_PIECE_MAX) As VEN_PieceT
Dim Shared venPieceId(1 To VEN_PIECE_MAX) As String
Dim Shared venStageN As Integer, venStage(1 To VEN_BAND_MAX + 1) As Integer   ' back to front; 0 is the banner
Dim Shared venPatronN As Integer, venPatron(1 To VEN_PATRON_MAX) As Integer
Dim Shared venRide As Integer        ' the ride's first piece
Dim Shared venSinger As Integer                                              ' his piece, 0 for none
Dim Shared venMouthX As Integer, venMouthY As Integer, venMouthPx As Integer
Dim Shared venLightX As Integer, venLightY As Integer, venLightW As Integer, venLightH As Integer
Dim Shared venBannerX As Integer, venBannerY As Integer, venBoardX As Integer, venBoardY As Integer
Dim Shared venShiftX As Integer, venShiftY As Integer
Dim Shared venSpot(0 To 3, 1 To 4) As Integer                                ' CAN_SPOT_*: x1, y1, x2, y2
Dim Shared venSpk(1 To VEN_SPEAKERS, 1 To 3) As Integer                      ' the close-up's mouths: x, y, cell's px, 0 for none
Dim Shared venLampN As Integer, venLamp(1 To VEN_LAMP_MAX, 1 To 8) As Integer ' lamp x, y, beam's end x, y, half its width there, r, g, b
Dim Shared venHeadN As Integer, venHead(1 To VEN_HEAD_MAX, 1 To 4) As Integer, venHeadLag(1 To VEN_HEAD_MAX) As Double
Dim Shared venEyeN As Integer, venEye(1 To VEN_EYE_MAX, 1 To 3) As Integer    ' x, y, frames early
Dim Shared venSign(1 To 4) As Integer                                         ' the lit sign: x1, y1, x2, y2; x2 = 0 for none
Dim Shared venKitX As Integer, venKitY As Integer, venKitCutX As Integer, venKitCutY As Integer   ' the cook in the kitchen

Sub VEN_Warn (vewTxt As String)
    DBG_Print "CANTINA WARNING: assets/config/venues.ini: " + vewTxt
End Sub

Function VEN_Load% (velText As String)
    VEN_Load% = 0
    venLoadErr = "" : venId = ""
    cfgVenues = CFG_Parse$(CFG_Sectioned$(velText, "planets"))
    If VEN_Exists%(VEN_Default$) = 0 Then venLoadErr = "config/venues.ini: [planets] default= must name a venue in the file" : Exit Function
    VEN_Load% = -1
End Function

Function VEN_Default$
    VEN_Default$ = LCase$(CFG_Get$(cfgVenues, "planets.default"))
End Function

Function VEN_Exists% (vexId As String)
    VEN_Exists% = 0
    If vexId = "" Or vexId = "planets" Or vexId = VEN_BAR_SIDE Then Exit Function
    VEN_Exists% = (InStr(Chr$(2) + cfgVenues, Chr$(2) + vexId + ".") > 0)
End Function

' Every venue in the file, separated by commas.
Function VEN_List$
    Dim veiAt As Long, veiDot As Long, veiId As String, veiOut As String
    veiAt = 1
    Do While veiAt <= Len(cfgVenues)
        veiDot = InStr(veiAt, cfgVenues, ".")
        If veiDot = 0 Then Exit Do
        veiId = Mid$(cfgVenues, veiAt, veiDot - veiAt)
        If veiId <> "planets" And veiId <> VEN_BAR_SIDE And InStr("," + veiOut + ",", "," + veiId + ",") = 0 Then
            If veiOut <> "" Then veiOut = veiOut + ","
            veiOut = veiOut + veiId
        End If
        veiAt = InStr(veiAt, cfgVenues, Chr$(2)) + 1
        If veiAt = 1 Then Exit Do
    Loop
    VEN_List$ = veiOut
End Function

Function VEN_ForPlanet$ (vepN As Integer)
    Dim vepId As String
    vepId = LCase$(CFG_Get$(cfgVenues, "planets.planet" + LTrim$(Str$(vepN))))
    If vepId <> "" And VEN_Exists%(vepId) = 0 Then
        VEN_Warn "planet" + LTrim$(Str$(vepN)) + "=" + vepId + " is no venue in the file; using the default"
        vepId = ""
    End If
    If vepId = "" Then vepId = VEN_Default$
    VEN_ForPlanet$ = vepId
End Function

Sub VEN_Pick (vekN As Integer)
    Dim vekId As String
    vekId = venForce
    If vekId = "" Then vekId = VEN_ForPlanet$(vekN)
    If vekId <> venId Then VEN_Use vekId
End Sub

Function VEN_Key$ (veyKey As String)
    Dim veyV As String
    If venId = "" Then VEN_Key$ = "" : Exit Function
    veyV = CFG_Get$(cfgVenues, venId + "." + veyKey)
    If veyV = "" Then veyV = CFG_Get$(cfgVenues, VEN_Default$ + "." + veyKey)
    VEN_Key$ = veyV
End Function

Function VEN_OwnKey$ (vnkKey As String)
    VEN_OwnKey$ = CFG_Get$(cfgVenues, venId + "." + vnkKey)
End Function

' A setting of the cook's, who is the same in every venue.
Function VEN_BarKey$ (vbkKey As String)
    VEN_BarKey$ = CFG_Get$(cfgVenues, VEN_BAR_SIDE + "." + vbkKey)
End Function

' Number venI of a comma list: venDflt when it is absent, warned about and put in range when it is not.
Function VEN_Num# (venLine As String, venI As Integer, venDflt As Double, venLo As Double, venHi As Double, venWhat As String)
    Dim venT As String, venV As Double, venC As Integer
    venT = LTrim$(RTrim$(GIG_Part$(venLine, ",", venI)))
    If venT = "" Then VEN_Num# = venDflt : Exit Function
    venV = Val(venT)
    For venC = 1 To Len(venT)
        If InStr("0123456789.-", Mid$(venT, venC, 1)) = 0 Then venV = venDflt
    Next venC
    If venV < venLo Then venV = venLo
    If venV > venHi Then venV = venHi
    If venV <> Val(venT) Or (venV = 0 And InStr(venT, "0") = 0) Then VEN_Warn "[" + venId + "] " + venWhat + "=" + venLine + ": number" + Str$(venI) + " must be from" + Str$(venLo) + " to" + Str$(venHi) + "; using" + Str$(venV)
    VEN_Num# = venV
End Function

' One more piece, from x,y,width,height and, for the band and the patrons (veaCells = 0), poses,poses a
' beat,beats late. Returns its number; 0 when it can't be added.
Function VEN_Add% (veaId As String, veaLine As String, veaCells As Integer)
    Dim veaP As Integer, veaMin As Integer, veaC As Integer
    VEN_Add% = 0
    If veaCells = 0 Then
        For veaC = 1 To Len(veaId)
            If InStr("abcdefghijklmnopqrstuvwxyz0123456789", Mid$(veaId, veaC, 1)) = 0 Then veaMin = -1
        Next veaC
        If veaId = "" Or veaMin Or InStr(VEN_TAKEN, " " + veaId + " ") > 0 Or Left$(veaId, Len(VEN_CLOSE)) = VEN_CLOSE Or VEN_Find%(veaId) > 0 Then
            VEN_Warn "[" + venId + "] '" + veaId + "' can't name a character: small letters and digits, each name once, and none of" + VEN_TAKEN
            Exit Function
        End If
        If GIG_Parts%(veaLine, ",") < 4 Then VEN_Warn "[" + venId + "] " + veaId + " needs a line " + veaId + "=x,y,width,height" : Exit Function
    End If
    If veaCells = 0 Or veaId = "cook" Then veaMin = VEN_CAST_MIN Else veaMin = 1
    veaP = venPieceN + 1
    venPieceN = veaP
    venPieceId(veaP) = veaId
    venPiece(veaP).x = 0 : venPiece(veaP).y = 0 : venPiece(veaP).w = 0 : venPiece(veaP).h = 0
    venPiece(veaP).cells = 1 : venPiece(veaP).rate = 0 : venPiece(veaP).lag = 0
    VEN_Add% = veaP
    If veaLine = "none" Or veaLine = "" Then Exit Function
    venPiece(veaP).x = VEN_Num#(veaLine, 1, 0, -VEN_W, VEN_W, veaId)
    venPiece(veaP).y = VEN_Num#(veaLine, 2, 0, -VEN_H, VEN_H, veaId)
    venPiece(veaP).w = VEN_Num#(veaLine, 3, 48, veaMin, VEN_W, veaId)
    venPiece(veaP).h = VEN_Num#(veaLine, 4, 64, veaMin, VEN_H, veaId)
    If veaCells > 0 Then venPiece(veaP).cells = veaCells : Exit Function
    venPiece(veaP).cells = VEN_Num#(veaLine, 5, 2, 1, VEN_CELL_MAX, veaId)
    venPiece(veaP).rate = VEN_Num#(veaLine, 6, 1, 0, 8, veaId)
    venPiece(veaP).lag = VEN_Num#(veaLine, 7, 0, 0, 64, veaId)
End Function

Function VEN_Find% (vefId As String)
    Dim vefP As Integer
    VEN_Find% = 0
    For vefP = 1 To venPieceN
        If venPieceId(vefP) = vefId Then VEN_Find% = vefP : Exit Function
    Next vefP
End Function

Sub VEN_Use (veuId As String)
    Dim veuP As Integer, veuI As Integer, veuK As Integer, veuList As String, veuName As String, veuMax As Integer
    venId = veuId
    venPieceN = 0 : venStageN = 0 : venPatronN = 0 : venSinger = 0
    veuP = VEN_Add%("room", "0,0,320,240", 1)
    veuP = VEN_Add%("kitchen", "0,0,320,240", 1)
    veuP = VEN_Add%("plates", "0,0,32,32", 4)
    veuP = VEN_Add%("bar", VEN_Key$("bar"), 1)
    veuP = VEN_Add%("table", VEN_Key$("table"), 1)
    veuP = VEN_Add%("cook", VEN_Key$("cook"), 3)

    veuList = VEN_Key$("stage")
    If veuList = "none" Then veuList = ""
    veuK = 0
    For veuI = 1 To GIG_Parts%(veuList, ",")
        veuName = LTrim$(RTrim$(GIG_Part$(veuList, ",", veuI)))
        If veuName = "banner" Then
            If InStr("," + VEN_Behind$(veuList, veuI) + ",", ",banner,") = 0 Then venStageN = venStageN + 1 : venStage(venStageN) = 0
        ElseIf veuK >= VEN_BAND_MAX Then
            VEN_Warn "[" + venId + "] stage: at most" + Str$(VEN_BAND_MAX) + " band members; " + veuName + " is left out"
        Else
            veuP = VEN_Add%(veuName, VEN_Key$(veuName), 0)
            If veuP > 0 Then veuK = veuK + 1 : venStageN = venStageN + 1 : venStage(venStageN) = veuP
        End If
    Next veuI
    veuName = VEN_Key$("singer")
    If veuName <> "none" And veuName <> "" Then
        For veuI = 1 To venStageN
            If venStage(veuI) > 0 Then If venPieceId(venStage(veuI)) = veuName Then venSinger = venStage(veuI)
        Next veuI
        If venSinger = 0 And veuK > 0 Then VEN_Warn "[" + venId + "] singer=" + veuName + " is not on the stage; nobody sings"
    End If

    veuList = VEN_Key$("patrons")
    If veuList = "none" Then veuList = ""
    For veuI = 1 To GIG_Parts%(veuList, ",")
        veuName = LTrim$(RTrim$(GIG_Part$(veuList, ",", veuI)))
        If venPatronN >= VEN_PATRON_MAX Then
            VEN_Warn "[" + venId + "] patrons: at most" + Str$(VEN_PATRON_MAX) + "; " + veuName + " is left out"
        Else
            veuP = VEN_Add%(veuName, VEN_Key$(veuName), 0)
            If veuP > 0 Then venPatronN = venPatronN + 1 : venPatron(venPatronN) = veuP
        End If
    Next veuI

    venRide = venPieceN + 1
    veuP = VEN_Add%("street", "0,0,320,240", 1)
    veuP = VEN_Add%("bike", "0,0,24,32", 5)
    veuP = VEN_Add%("forklift", "0,0,32,28", 2)
    veuP = VEN_Add%("tug", "0,0,24,26", 1)
    veuP = VEN_Add%("cart", "0,0,24,24", 1)
    veuP = VEN_Add%("slick", "0,0,48,20", 1)
    veuP = VEN_Add%("picket", "0,0,20,28", 2)
    veuP = VEN_Add%("customer", "0,0,48,64", 3)
    veuP = VEN_Add%("food", "0,0,12,12", 2)

    venMouthX = 0 : venMouthY = 0 : venMouthPx = VEN_CAST_MIN
    If venSinger > 0 Then
        veuList = VEN_Key$("mouth")
        veuMax = venPiece(venSinger).w
        If venPiece(venSinger).h < veuMax Then veuMax = venPiece(venSinger).h
        venMouthPx = VEN_Num#(veuList, 3, VEN_CAST_MIN, VEN_CAST_MIN, veuMax, "mouth")
        venMouthX = VEN_Num#(veuList, 1, 0, 0, venPiece(venSinger).w - venMouthPx, "mouth")
        venMouthY = VEN_Num#(veuList, 2, 0, 0, venPiece(venSinger).h - venMouthPx, "mouth")
    End If

    venLightW = 0 : venLightH = 0
    veuList = VEN_Key$("lights")
    If veuList <> "none" Then
        venLightX = VEN_Num#(veuList, 1, 0, 0, VEN_W, "lights") : venLightY = VEN_Num#(veuList, 2, 0, 0, VEN_H, "lights")
        venLightW = VEN_Num#(veuList, 3, 0, 1, VEN_W, "lights") : venLightH = VEN_Num#(veuList, 4, 0, 1, VEN_H, "lights")
    End If
    venBannerX = VEN_Num#(VEN_Key$("banner"), 1, 0, 0, VEN_W, "banner") : venBannerY = VEN_Num#(VEN_Key$("banner"), 2, 0, 0, VEN_H, "banner")
    venBoardX = VEN_Num#(VEN_Key$("board"), 1, 0, 0, VEN_W, "board") : venBoardY = VEN_Num#(VEN_Key$("board"), 2, 0, 0, VEN_H, "board")
    venShiftX = VEN_Num#(VEN_Key$("cook_shift"), 1, 0, -VEN_W, VEN_W, "cook_shift") : venShiftY = VEN_Num#(VEN_Key$("cook_shift"), 2, 0, -VEN_H, VEN_H, "cook_shift")
    For veuI = 0 To 3
        veuName = GIG_Part$("exit_spot,stage_spot,bar_spot,board_spot", ",", veuI + 1)
        For veuK = 1 To 4
            venSpot(veuI, veuK) = VEN_Num#(VEN_Key$(veuName), veuK, 0, 0, VEN_W, veuName)
        Next veuK
    Next veuI
    VEN_UseClose venId
End Sub

' The settings of a close-up: velPlace is a venue, for its band's, or VEN_BAR_SIDE.
' What is wrong with one of the kitchen cook's pictures, "" for nothing; the bar's close-up is in use.
Function VEN_KitchenWhy$ (vekFile As String, vekW As Integer, vekH As Integer)
    VEN_KitchenWhy$ = ""
    If vekH < 1 Then VEN_KitchenWhy$ = "is not a readable image" : Exit Function
    Select Case vekFile
        Case VEN_KIT_COOK : If vekW <= VEN_W And vekH <= VEN_H Then Exit Function
        Case VEN_KIT_EYES : If vekW Mod 3 = 0 And vekH * 3 = vekW * venEyeN Then Exit Function
        Case VEN_KIT_MOUTH : If venSpk(1, 3) > 0 And vekH = venSpk(1, 3) Then If vekW Mod vekH = 0 And vekW >= vekH * 3 Then Exit Function
    End Select
    VEN_KitchenWhy$ = "is" + Str$(vekW) + "x" + LTrim$(Str$(vekH)) + ", which doesn't fit"
End Function

Sub VEN_UseClose (velPlace As String)
    Dim velI As Integer, velK As Integer, velName As String, velLine As String, velHi As Integer
    For velI = 1 To VEN_SPEAKERS
        venSpk(velI, 3) = 0
        velName = "closeup_speaker" + LTrim$(Str$(velI))
        velLine = CFG_Get$(cfgVenues, velPlace + "." + velName)
        If velLine <> "" And velLine <> "none" And (venSinger > 0 Or velPlace = VEN_BAR_SIDE) Then
            venSpk(velI, 3) = VEN_Num#(velLine, 3, VEN_CAST_MIN, VEN_CAST_MIN, VEN_H, velName)
            venSpk(velI, 1) = VEN_Num#(velLine, 1, 0, 0, VEN_W - venSpk(velI, 3), velName)
            venSpk(velI, 2) = VEN_Num#(velLine, 2, 0, 0, VEN_H - venSpk(velI, 3), velName)
        End If
    Next velI
    venLampN = 0
    For velI = 1 To VEN_LAMP_MAX
        velName = "closeup_light" + LTrim$(Str$(velI))
        velLine = CFG_Get$(cfgVenues, velPlace + "." + velName)
        If velLine <> "" And velLine <> "none" Then
            venLampN = venLampN + 1
            For velK = 1 To 8
                If velK > 5 Then velHi = 255 Else If velK = 2 Or velK = 4 Then velHi = VEN_H Else velHi = VEN_W
                venLamp(venLampN, velK) = VEN_Num#(velLine, velK, 0, 0, velHi, velName)
            Next velK
            If venLamp(venLampN, 4) <= venLamp(venLampN, 2) Then VEN_Warn "[" + venId + "] " + velName + "=" + velLine + ": the beam must end below its lamp; left out" : venLampN = venLampN - 1
        End If
    Next velI
    venHeadN = 0
    For velI = 1 To VEN_HEAD_MAX
        velName = "closeup_patron" + LTrim$(Str$(velI))
        velLine = CFG_Get$(cfgVenues, velPlace + "." + velName)
        If velLine <> "" And velLine <> "none" Then
            venHeadN = venHeadN + 1
            venHead(venHeadN, 1) = VEN_Num#(velLine, 1, 0, 0, VEN_W - 1, velName)
            venHead(venHeadN, 2) = VEN_Num#(velLine, 2, 0, 0, VEN_H - 1, velName)
            venHead(venHeadN, 3) = VEN_Num#(velLine, 3, 1, 1, VEN_W - venHead(venHeadN, 1), velName)
            venHead(venHeadN, 4) = VEN_Num#(velLine, 4, 1, 1, VEN_H - venHead(venHeadN, 2), velName)
            venHeadLag(venHeadN) = VEN_Num#(velLine, 5, 0, 0, 64, velName)
        End If
    Next velI
    venEyeN = 0
    For velI = 1 To VEN_EYE_MAX
        velName = "closeup_eye" + LTrim$(Str$(velI))
        velLine = CFG_Get$(cfgVenues, velPlace + "." + velName)
        If velLine <> "" And velLine <> "none" Then
            venEyeN = venEyeN + 1
            venEye(venEyeN, 1) = VEN_Num#(velLine, 1, 0, 0, VEN_W - 1, velName)
            venEye(venEyeN, 2) = VEN_Num#(velLine, 2, 0, 0, VEN_H - 1, velName)
            venEye(venEyeN, 3) = VEN_Num#(velLine, 3, 0, 0, 9999, velName)
        End If
    Next velI
    velLine = CFG_Get$(cfgVenues, velPlace + ".closeup_sign")
    For velI = 1 To 4
        venSign(velI) = 0
        If velLine <> "" And velLine <> "none" Then venSign(velI) = VEN_Num#(velLine, velI, 0, 0, VEN_W - 1, "closeup_sign")
    Next velI
    If venSign(3) <= venSign(1) Or venSign(4) <= venSign(2) Then venSign(3) = 0
    velLine = VEN_BarKey$("kitchen_cook")
    venKitX = VEN_Num#(velLine, 1, 0, 0, VEN_W - 1, "kitchen_cook") : venKitY = VEN_Num#(velLine, 2, 0, 0, VEN_H - 1, "kitchen_cook")
    venKitCutX = VEN_Num#(velLine, 3, 0, 0, VEN_W - 1, "kitchen_cook") : venKitCutY = VEN_Num#(velLine, 4, 0, 0, VEN_H - 1, "kitchen_cook")
End Sub

Function VEN_Speaker% (vesLine As Integer)
    Dim vesList As String, vesN As Integer
    VEN_Speaker% = 1
    vesList = VEN_OwnKey$("closeup_says")
    If vesList = "" Or vesLine < 1 Then Exit Function
    vesN = Val(GIG_Part$(vesList, ",", (vesLine - 1) Mod GIG_Parts%(vesList, ",") + 1))
    If vesN >= 1 And vesN <= VEN_SPEAKERS Then VEN_Speaker% = vesN
End Function

Function VEN_SpeakerName$ (venmN As Integer)
    Dim venmT As String
    venmT = LTrim$(RTrim$(GIG_Part$(VEN_OwnKey$("closeup_speaker" + LTrim$(Str$(venmN))), ",", 4)))
    If venmT = "" Then venmT = VEN_Key$("singer_name")
    VEN_SpeakerName$ = venmT
End Function

Function VEN_SpeakerVoice$ (vevN As Integer)
    Dim vevLine As String
    If vevN = 0 Then VEN_SpeakerVoice$ = VEN_Key$("customer_voice") : Exit Function
    If vevN > VEN_SPEAKERS Then vevLine = VEN_BarKey$("closeup_speaker1") Else vevLine = VEN_OwnKey$("closeup_speaker" + LTrim$(Str$(vevN)))
    VEN_SpeakerVoice$ = LTrim$(RTrim$(GIG_Part$(vevLine, ",", 5)))
End Function

Function VEN_CloseWhy$ (vecFile As String, vecW As Integer, vecH As Integer)
    VEN_CloseWhy$ = ""
    If vecH < 1 Then VEN_CloseWhy$ = "is not a readable image" : Exit Function
    If vecFile = VEN_CLOSE_EYES Then
        If vecW Mod 3 <> 0 Or vecH * 3 <> vecW * venEyeN Then VEN_CloseWhy$ = "is" + Str$(vecW) + "x" + LTrim$(Str$(vecH)) + ", not" + Str$(venEyeN) + " rows of three square cells"
        Exit Function
    End If
    If vecW = VEN_W And vecH = VEN_H Then Exit Function
    If vecFile = VEN_CLOSE_LOGO And vecW <= VEN_W And vecH <= VEN_H Then Exit Function
    VEN_CloseWhy$ = "is" + Str$(vecW) + "x" + LTrim$(Str$(vecH)) + ", not 320x240"
    If vecFile = VEN_CLOSE_LOGO Then VEN_CloseWhy$ = "is" + Str$(vecW) + "x" + LTrim$(Str$(vecH)) + ", more than 320x240"
End Function

' The first vebN - 1 names of a list.
Function VEN_Behind$ (vebList As String, vebN As Integer)
    Dim vebI As Integer, vebOut As String
    For vebI = 1 To vebN - 1
        vebOut = vebOut + LTrim$(RTrim$(GIG_Part$(vebList, ",", vebI))) + ","
    Next vebI
    VEN_Behind$ = vebOut
End Function

Function VEN_Pose% (veoP As Integer, veoBeat As Double)
    VEN_Pose% = Int(veoBeat * venPiece(veoP).rate + venPiece(veoP).lag) Mod venPiece(veoP).cells
End Function

Function VEN_SheetWhy$ (vesP As Integer, vesW As Integer, vesH As Integer)
    VEN_SheetWhy$ = ""
    If vesH < 1 Then VEN_SheetWhy$ = "is not a readable image" : Exit Function
    If vesW = venPiece(vesP).w * venPiece(vesP).cells And vesH = venPiece(vesP).h Then Exit Function
    VEN_SheetWhy$ = "is" + Str$(vesW) + "x" + LTrim$(Str$(vesH)) + ", not" + Str$(venPiece(vesP).w * venPiece(vesP).cells) + "x" + LTrim$(Str$(venPiece(vesP).h)) + " (" + LTrim$(Str$(venPiece(vesP).cells)) + " of" + Str$(venPiece(vesP).w) + "x" + LTrim$(Str$(venPiece(vesP).h)) + ")"
End Function
