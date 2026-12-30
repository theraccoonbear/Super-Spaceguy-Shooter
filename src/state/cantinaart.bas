' cantinaart.bas -- the pictures of the venue in use, from files or drawn here (#615)
'
' Each piece of the venue (venuelogic.bas) is a sheet, one row of cells: assets/cantina/<venue>/<piece>.png,
' or, with no such file or one that doesn't fit, the code-drawn art in cantina.bas and cantinaroom.bas.
' The files are listed by tools/bake_venue_art in venueart.bas.
'   CAN_LoadArt                  the pictures of venue venId, in place of any loaded before
'   CAN_FreeArt                  free them all; CAN_Draw loads them again when it needs them
'   CAN_DrawPiece p, cell, x, y  one cell onto the back buffer
' Local variable prefix: cz*

Sub CAN_LoadArt
    Dim czP As Integer
    CAN_FreeArt
    rideDressed = 0
    For czP = 1 To venPieceN
        If venPiece(czP).w > 0 Then canSheet(czP) = CAN_Sheet&(czP)
    Next czP
    If venSinger > 0 Then CAN_LoadMouth VEN_File$(venId + "/mouth")
    If venLightW > 0 Then
        canLight = _NewImage(CAN_LIGHT_W, CAN_LIGHT_H, 32)
        For czP = 0 To 3
            canBlob(czP) = _NewImage(64, 64, 32)
        Next czP
        CAN_ArtBlob canBlob(0), 190, 40, 150
        CAN_ArtBlob canBlob(1), 20, 150, 160
        CAN_ArtBlob canBlob(2), 210, 120, 30
        CAN_ArtBlob canBlob(3), 80, 60, 210
    End If
    canHasBar = CAN_LoadClose%(VEN_BAR_SIDE)
    CAN_LoadKitchen
    canHasClose = CAN_LoadClose%(venId)
    canArtVenue = venId
    _Dest backBuffer
End Sub

Sub CAN_FreeArt
    Dim czfI As Integer
    For czfI = 1 To VEN_PIECE_MAX
        CAN_FreeOne canSheet(czfI)
    Next czfI
    For czfI = 0 To 3
        CAN_FreeOne canBlob(czfI)
    Next czfI
    CAN_FreeOne canLight
    CAN_FreeOne canMouthImg
    CAN_FreeClose
    CAN_FreeKitchen
    canPainted = 0
    canHasClose = 0 : canHasBar = 0
    canArtVenue = ""
End Sub

Function CAN_Sheet& (czsP As Integer)
    Dim czsImg As Long, czsData As String, czsWhy As String, czsW As Integer, czsH As Integer, czsC As Integer, czsArt As Long, czsDir As String
    czsDir = venId
    If czsP = VEN_COOK Then czsDir = VEN_BAR_SIDE   ' he is the same everywhere
    If czsP = VEN_KITCHEN Then If VEN_File$(venId + "/" + venPieceId(czsP)) = "" Then czsDir = VEN_BAR_SIDE   ' and so is his kitchen, unless a venue has its own
    czsData = VEN_File$(czsDir + "/" + venPieceId(czsP))
    If Len(czsData) > 0 Then
        czsImg = UI_LoadArt&(czsData)
        If czsImg < -1 Then czsW = _Width(czsImg) : czsH = _Height(czsImg)
        czsWhy = VEN_SheetWhy$(czsP, czsW, czsH)
        If czsWhy = "" Then
            If czsP = VEN_KITCHEN Then canPainted = -1
            CAN_Sheet& = czsImg
            Exit Function
        End If
        CAN_FreeOne czsImg
        DBG_Print "CANTINA WARNING: assets/cantina/" + czsDir + "/" + venPieceId(czsP) + ".png " + czsWhy + "; drawing the built-in art"
    End If
    czsW = venPiece(czsP).w : czsH = venPiece(czsP).h
    czsImg = _NewImage(czsW * venPiece(czsP).cells, czsH, 32)
    _DontBlend czsImg
    For czsC = 0 To venPiece(czsP).cells - 1
        czsArt = CAN_StandIn&(czsP, czsC)
        _PutImage (czsC * czsW, 0)-(czsC * czsW + czsW - 1, czsH - 1), czsArt, czsImg
        _Dest czsImg
        _FreeImage czsArt
    Next czsC
    _Blend czsImg
    CAN_Sheet& = czsImg
End Function

' One cell of code-drawn art at its own size; CAN_Sheet& stretches it to the size in venues.ini, so it
' fills the place the final art will have.
Function CAN_StandIn& (cziP As Integer, cziCell As Integer)
    Dim cziW As Integer, cziH As Integer, cziImg As Long, cziI As Integer
    cziW = 48 : cziH = 64
    Select Case cziP
        Case VEN_ROOM, VEN_KITCHEN : cziW = 320 : cziH = 240
        Case VEN_PLATES : cziW = 32 : cziH = 32
        Case VEN_BAR : cziW = 176 : cziH = 24
        Case VEN_TABLE : cziW = 131 : cziH = 16
    End Select
    If cziP >= venRide Then cziW = venPiece(cziP).w : cziH = venPiece(cziP).h
    For cziI = 1 To venPatronN
        If venPatron(cziI) = cziP Then cziW = 32 : cziH = 52 : Exit For
    Next cziI
    cziImg = _NewImage(cziW, cziH, 32)
    CAN_StandIn& = cziImg
    If cziP >= venRide Then RIDE_Art cziImg, cziP - venRide, cziCell : Exit Function
    Select Case cziP
        Case VEN_ROOM : CAN_ArtRoom cziImg
        Case VEN_KITCHEN : CAN_ArtKitchen cziImg
        Case VEN_PLATES : If cziCell = 3 Then CAN_ArtBroken cziImg Else CAN_ArtPlate cziImg, cziCell + 1
        Case VEN_BAR : CAN_ArtBar cziImg
        Case VEN_TABLE : CAN_ArtTable cziImg
        Case VEN_COOK : CAN_ArtCook cziImg, cziCell
        Case Else
            If cziI <= venPatronN Then
                CAN_ArtGuest cziImg, (cziI - 1) Mod 3, cziCell And 1
            ElseIf cziP = venSinger Then
                CAN_ArtLeader cziImg, cziCell And 1
            Else
                Select Case venPieceId(cziP)
                    Case "drums" : cziI = 0
                    Case "guitar" : cziI = 1
                    Case "bass" : cziI = 2
                    Case Else : cziI = cziP Mod 3
                End Select
                Select Case cziI
                    Case 0 : CAN_ArtDrums cziImg, cziCell And 1
                    Case 1 : CAN_ArtGuitar cziImg, cziCell And 1
                    Case 2 : CAN_ArtBass cziImg, cziCell And 1
                End Select
            End If
    End Select
End Function

Sub CAN_DrawPiece (czdP As Integer, czdCell As Integer, czdX As Integer, czdY As Integer)
    Dim czdL As Integer
    If canSheet(czdP) >= -1 Then Exit Sub
    czdL = czdCell * venPiece(czdP).w
    _PutImage (czdX, czdY), canSheet(czdP), backBuffer, (czdL, 0)-(czdL + venPiece(czdP).w - 1, venPiece(czdP).h - 1)
End Sub
