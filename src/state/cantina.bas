' cantina.bas -- draws the planet cantina (GS_CANTINA, #271): an odd job, then its payslip; the room they
' are reached from is in cantinaroom.bas (#538)
'
' Phases and input are in cantinalogic.bas, the dishwasher's rules in dishlogic.bas, pay in
' giglogic.bas. The pictures are pieces of the planet's venue (venuelogic.bas), loaded by cantinaart.bas
' from files or drawn by the CAN_Art* Subs here and in cantinaroom.bas: simple shapes that stand in until
' final art arrives (docs/narrator.md, "The cantinas").
' Moving things are worked out from the shift's frame (dishT) and BD_Hash!, so nothing here keeps
' state or draws from an RNG stream.
' From a dock (cantinadock.bas, #611) the pay is real and leaving goes back to that dock.
' Local variable prefix: cd*

Const CAN_BELT_Y  = 162      ' the belt's top; plates stand on it
Const CAN_BELT_X2 = 204      ' where it ends
Const CAN_PLATE_Y = 147      ' plate centres
Const CAN_RACK_X  = 234      ' the first of three piles of clean plates
Const CAN_RACK_Y  = 178
Const CAN_FLY     = 18       ' frames a stacked plate takes to its pile
Const CAN_DROP    = 12       ' frames a missed plate takes to the floor
Const CAN_SHARDS  = 26       ' frames the pieces fly
Const CAN_POP     = 34       ' frames the verdict on a plate shows
Const CAN_KEY_Y   = 184      ' the three jobs' boxes

Dim Shared canSheet(1 To VEN_PIECE_MAX) As Long   ' the venue's pictures (cantinaart.bas)
Dim Shared canArtVenue As String                   ' the venue they are of, "" when none are loaded
Dim Shared canBeat As Double   ' the band's place in the song, in beats (cantinaroom.bas)
Dim Shared canRoomT As Long    ' frames in the room
Dim Shared canDockCue As String   ' the dock's music, back on when the cantina is left for it

' ---- the frame ----

' A job on its own, without the room.
Sub CAN_Enter (cdeGig As Integer, cdeDock As Integer, cdeGap As Long)
    CAN_OpenJob cdeGig, cdeDock, cdeGap
    canFromRoom = 0 : canAtDock = 0
    CAN_Begin
End Sub

Sub CAN_EnterRoom (cdoGig As Integer, cdoDock As Integer, cdoGap As Long)
    CAN_OpenRoom cdoGig, cdoDock, cdoGap
    canAtDock = 0
    canBeat = 0 : canRoomT = 0
    CAN_Begin
End Sub

Sub CAN_EnterFromDock (cdfShift As Integer)
    canDockCue = ""
    If musCurCue >= 0 Then canDockCue = musCueN$(musCurCue)
    CAN_OpenAtDock cdfShift
    canBeat = 0 : canRoomT = 0
    CAN_Begin
End Sub

Sub CAN_Begin
    ' effects cut off when flight ended must not finish here
    sndShootPos = -1 : sndBoomPos = -1 : sndHitPos = -1 : sndTinkPos = -1 : sndTinkOldPos = -1
    sndAlertPos = -1 : sndAlertOldPos = -1 : sndWhooshPos = -1 : sndWhooshMdPos = -1 : sndWhooshLgPos = -1
    escConfirm = 0
    CAN_Music
    gameState = GS_CANTINA
End Sub

' The song the job's cues are versions of changes speed at a bar line; any other cue gives way at once.
Sub CAN_Music
    Dim cdqWant As String
    cdqWant = CAN_CueWanted$
    If musCurCue >= 0 Then
        If InStr("," + CAN_JobCues$ + ",", "," + musCueN$(musCurCue) + ",") > 0 Then MUS_NextBar cdqWant : Exit Sub
    End If
    MUS_SetCue cdqWant
End Sub

Sub CAN_Update
    Dim cduRes As Integer
    cduRes = CAN_Frame%
    CAN_DockResult cduRes
    Select Case cduRes
        Case CAN_QUIT
            CAN_FreeArt
            musQuiet = 0
            SEQ_QuitRun
            Exit Sub
        Case CAN_CONTROLS
            CONTROLS_Prep gameState : gameState = GS_CONTROLS
            Exit Sub
        Case CAN_SETTINGS
            optSavedImg = _COPYIMAGE(backBuffer)
            OPTS_OpenFromPause gameState
            Exit Sub
        Case CAN_REMAP
            RMP_Open gameState
            Exit Sub
        Case CAN_OUT, CAN_LEAVE
            SPK_Say ""
            CAN_FreeArt
            musQuiet = 0
            If canAtDock Then
                CAN_CloseAtDock
                If canDockCue <> "" Then MUS_SetCue canDockCue
            Else
                SEQ_QuitRun   ' --scene cantina or dishes: back to the title
            End If
            Exit Sub
        Case CAN_AGAIN
            CAN_Enter canGig, canDock, canGap
        Case CAN_NONE
            If canPhase = CAN_JOB Then CAN_JobSounds
            If canPhase = CAN_SLIP Then CAN_SlipSounds
    End Select
    If canSayNew Then canSayNew = 0 : CAN_Speak
    musQuiet = (canSaySet = CAN_SAY_DONE_LAST And CAN_Saying%)
    CAN_Music
    If canPhase = CAN_ROOM And cduRes <> CAN_PAUSED Then CAN_BandTick
    CAN_Draw
    If cduRes = CAN_PAUSED Then PAUSE_Draw
End Sub

Sub CAN_JobSounds
    Dim cdsT As Integer
    Select Case gigId(canGig)
        Case "dishes"
            Select Case canEv
                Case DISH_EV_OK
                    ' the tick climbs with the streak; every tenth in a row rings
                    cdsT = dishStreak * 2
                    If cdsT > SND_UI_SPIN_N - 1 Then cdsT = SND_UI_SPIN_N - 1
                    If dishStreak Mod 10 = 0 Then SND_PupChime 1 Else SND_UiPlay SND_UI_SPIN + cdsT
                Case DISH_EV_WRONG : SND_Hit : SND_Tink : SND_UiDeny
                Case DISH_EV_LATE : SND_Hit : SND_Tink
                Case DISH_EV_COUNT : SND_UiMove
                Case DISH_EV_GO : SND_Pup
                Case DISH_EV_FASTER : SND_PupChime 3
                Case DISH_EV_DONE : SND_PupChime 2
            End Select
        Case "ride" : RIDE_Sounds canEv
    End Select
End Sub

Sub CAN_SlipSounds
    If canSlipT Mod CAN_SLIP_STEP <> 0 Or CAN_SlipReady% Then Exit Sub
    If CAN_SlipLines% = gigSlipN Then SND_Pup Else SND_UiMove
End Sub

Sub CAN_Draw
    Dim cddShake As Integer
    If canArtVenue <> venId Then CAN_LoadArt
    _Dest backBuffer
    _Blend backBuffer
    If canClose Then
        CAN_DrawClose
    ElseIf canPhase = CAN_ROOM Then
        CAN_DrawRoom
    Else
        CAN_DrawJob
    End If
    If canPhase = CAN_SLIP Then CAN_DrawSlip
    If canAsk Then CAN_DrawAsk
    If canPhase = CAN_ROOM And canList Then CAN_DrawList
    If canPhase = CAN_JOB Then cddShake = CAN_ShakeX%
    _Dest 0
    If cddShake <> 0 Then Line (0, 0)-(scrW - 1, scrH - 1), _RGB(0, 0, 5), BF
    _PutImage (cddShake, 0), backBuffer, 0
End Sub

Sub CAN_DrawJob
    Select Case gigId(canGig)
        Case "dishes" : CAN_DrawDishes
        Case "ride" : RIDE_Draw
    End Select
End Sub

' ---- the dishwasher ----

' Frames since the last plate broke (a missed one breaks when it lands), a large number if none did.
Function CAN_SmashAge&
    Dim cdgAge As Long
    CAN_SmashAge& = 9999
    If dishNext < 2 Then Exit Function
    If dishRes(dishNext - 1) = DISH_OK Then Exit Function
    cdgAge = CAN_Clock& - dishAt(dishNext - 1)
    If dishRes(dishNext - 1) = DISH_LATE Then cdgAge = cdgAge - CAN_DROP
    If cdgAge >= 0 Then CAN_SmashAge& = cdgAge
End Function

' The drawing's clock: the shift's frame, running on through the moment after it ends.
Function CAN_Clock&
    CAN_Clock& = dishT + canEndT
End Function

Function CAN_ShakeX%
    Dim cdkAge As Long
    CAN_ShakeX% = 0
    If gigId(canGig) = "ride" Then CAN_ShakeX% = RIDE_ShakeX%
    If gigId(canGig) <> "dishes" Then Exit Function
    cdkAge = CAN_SmashAge&
    If cdkAge < 6 Then CAN_ShakeX% = (1 - 2 * (cdkAge Mod 2)) * (3 - cdkAge \ 2)
End Function

Sub CAN_DrawDishes
    Dim cddK As Integer, cddX As Single, cddT As Long, cddLive As Integer, cddI As Integer
    cddT = CAN_Clock&
    CAN_DrawPiece VEN_KITCHEN, 0, 0, 0
    CAN_DrawCook cddT
    CAN_DrawBelt
    If dishNext <= dishCount Then cddLive = (dishT > 0 And DISH_InWindow%(dishNext))
    CAN_DrawWindow cddLive
    CAN_DrawRack cddT
    ' plates still coming, the nearest last so its arrow is on top
    For cddI = 4 To 0 Step -1
        cddK = dishNext + cddI
        If cddK <= dishCount Then
            cddX = DISH_X!(cddK)
            If cddX > -16 Then
                CAN_DrawPlate dishKind(cddK), Int(cddX + 0.5), CAN_PLATE_Y
                If cddI = 0 And cddLive Then CAN_Ring Int(cddX + 0.5), CAN_PLATE_Y, 17, _RGB(120, 255, 140)
                If cddK <= dishHints Then CAN_DrawHint dishKind(cddK), Int(cddX + 0.5), CAN_PLATE_Y - 31 + Abs((dishT \ 6) Mod 4 - 2), (cddI = 0 And cddLive)
            End If
        End If
    Next cddI
    For cddK = 1 To dishNext - 1
        If cddT - dishAt(cddK) < CAN_DROP + CAN_SHARDS Then CAN_DrawDone cddK, cddT - dishAt(cddK)
    Next cddK
    CAN_DrawJobKeys
    CAN_DrawTally
    CAN_DrawVerdict cddT
    CAN_DrawTalk cddT
    UI_PromptsAt UI_Tok$("L", E3D_ACT_NOVA) + " CLOCK OUT   " + UI_Tok$("ESC", E3D_ACT_PAUSE) + " MENU", INP_LastDevice%, 8, 222, 8, 255, -1
End Sub

' A handled plate: a good one hops to its pile, a wrong one bursts where it was, a missed one runs
' off the belt and bursts on the floor.
Sub CAN_DrawDone (cdnK As Integer, cdnAge As Long)
    Dim cdnF As Single, cdnX As Single, cdnY As Single, cdnOrd As Integer, cdnJ As Integer
    If dishRes(cdnK) = DISH_OK Then
        If cdnAge >= CAN_FLY Then Exit Sub
        For cdnJ = 1 To cdnK
            If dishRes(cdnJ) = DISH_OK Then cdnOrd = cdnOrd + 1
        Next cdnJ
        cdnF = cdnAge / CAN_FLY
        cdnX = dishAtX(cdnK) + (CAN_RackX%(cdnOrd) - dishAtX(cdnK)) * cdnF
        cdnY = CAN_PLATE_Y + (CAN_RackY%(cdnOrd) - CAN_PLATE_Y) * cdnF - 44 * 4 * cdnF * (1 - cdnF)
        CAN_DrawPlate DISH_CLEAN, Int(cdnX), Int(cdnY)
        If cdnAge < 12 Then
            For cdnJ = 0 To 5
                PSet (dishAtX(cdnK) + Cos(cdnJ * 1.047) * (8 + cdnAge * 2), CAN_PLATE_Y + Sin(cdnJ * 1.047) * (8 + cdnAge * 2)), _RGB(255, 255, 200)
            Next cdnJ
        End If
    ElseIf dishRes(cdnK) = DISH_WRONG Then
        CAN_DrawSmash cdnK, dishAtX(cdnK), CAN_PLATE_Y, cdnAge
    ElseIf cdnAge < CAN_DROP Then
        cdnF = cdnAge / CAN_DROP
        CAN_DrawPlate dishKind(cdnK), Int(dishAtX(cdnK) + 26 * cdnF), Int(CAN_PLATE_Y + 22 * cdnF * cdnF)
    Else
        CAN_DrawSmash cdnK, dishAtX(cdnK) + 26, CAN_PLATE_Y + 22, cdnAge - CAN_DROP
    End If
End Sub

Sub CAN_DrawSmash (cdmK As Integer, cdmX As Single, cdmY As Single, cdmAge As Long)
    Dim cdmI As Integer, cdmA As Single, cdmV As Single, cdmPX As Integer, cdmPY As Integer, cdmC As Long
    If cdmAge >= CAN_SHARDS Then Exit Sub
    If cdmAge < 5 Then CAN_DrawPiece VEN_PLATES, 3, Int(cdmX) - 16, Int(cdmY) - 16
    For cdmI = 0 To 11
        cdmA = 3.6 + BD_Hash!(cdmK, cdmI, 1) * 2.2   ' upward, either side
        cdmV = 1.2 + BD_Hash!(cdmK, cdmI, 2) * 2.2
        cdmPX = cdmX + Cos(cdmA) * cdmV * cdmAge
        cdmPY = cdmY + Sin(cdmA) * cdmV * cdmAge + 0.13 * cdmAge * cdmAge
        If cdmI Mod 3 = 0 Then cdmC = _RGB(150, 170, 200) Else cdmC = _RGB(235, 240, 250)
        If cdmPY < CAN_KEY_Y - 2 Then
            Line (cdmPX - 2, cdmPY + 1)-(cdmPX + 2, cdmPY + 1), cdmC
            Line (cdmPX - 1, cdmPY)-(cdmPX + 1, cdmPY), cdmC
            PSet (cdmPX + (cdmI Mod 3) - 1, cdmPY - 1), cdmC
        End If
    Next cdmI
End Sub

Sub CAN_DrawPlate (cdpKind As Integer, cdpX As Integer, cdpY As Integer)
    CAN_DrawPiece VEN_PLATES, cdpKind - 1, cdpX - 16, cdpY - 16
End Sub

' The arrow a plate needs, over it, brighter while it can be handled.
Sub CAN_DrawHint (cdhKind As Integer, cdhX As Integer, cdhY As Integer, cdhLive As Integer)
    Dim cdhC As Long
    If cdhLive Then cdhC = _RGB(120, 255, 140) Else cdhC = _RGB(255, 220, 90)
    CAN_Disc cdhX, cdhY, 9, _RGB(8, 12, 34)
    CAN_Ring cdhX, cdhY, 9, cdhC
    CAN_Arrow cdhKind, cdhX, cdhY, cdhC
End Sub

' An 11 px arrow: left for scrub, down for rinse, right for stack.
Sub CAN_Arrow (cdaKind As Integer, cdaX As Integer, cdaY As Integer, cdaC As Long)
    Dim cdaI As Integer
    For cdaI = 0 To 4
        Select Case cdaKind
            Case DISH_CRUSTY : Line (cdaX - 5 + cdaI, cdaY - cdaI)-(cdaX - 5 + cdaI, cdaY + cdaI), cdaC
            Case DISH_BUBBLY : Line (cdaX - cdaI, cdaY + 5 - cdaI)-(cdaX + cdaI, cdaY + 5 - cdaI), cdaC
            Case DISH_CLEAN : Line (cdaX + 5 - cdaI, cdaY - cdaI)-(cdaX + 5 - cdaI, cdaY + cdaI), cdaC
        End Select
    Next cdaI
    Select Case cdaKind
        Case DISH_CRUSTY : Line (cdaX, cdaY - 1)-(cdaX + 5, cdaY + 1), cdaC, BF
        Case DISH_BUBBLY : Line (cdaX - 1, cdaY - 5)-(cdaX + 1, cdaY), cdaC, BF
        Case DISH_CLEAN : Line (cdaX - 5, cdaY - 1)-(cdaX, cdaY + 1), cdaC, BF
    End Select
End Sub

' The treads move with the belt, so its speed shows even between plates.
Sub CAN_DrawBelt
    Dim cdbX As Integer, cdbOff As Integer
    Line (0, CAN_BELT_Y)-(CAN_BELT_X2, CAN_BELT_Y + 13), _RGB(34, 38, 56), BF
    Line (0, CAN_BELT_Y)-(CAN_BELT_X2, CAN_BELT_Y), _RGB(120, 130, 160)
    cdbOff = Int(DISH_Dist#(dishT)) Mod 16
    For cdbX = -16 + cdbOff To CAN_BELT_X2 - 3 Step 16
        If cdbX >= 0 Then Line (cdbX, CAN_BELT_Y + 2)-(cdbX + 2, CAN_BELT_Y + 6), _RGB(74, 82, 112), BF
    Next cdbX
    Line (0, CAN_BELT_Y + 9)-(CAN_BELT_X2, CAN_BELT_Y + 13), _RGB(20, 22, 36), BF
    CAN_Disc CAN_BELT_X2, CAN_BELT_Y + 7, 6, _RGB(74, 82, 112)
    CAN_Disc CAN_BELT_X2, CAN_BELT_Y + 7, 2, _RGB(20, 22, 36)
End Sub

' The window: a plate counts while its centre is between the two posts.
Sub CAN_DrawWindow (cdwLive As Integer)
    Dim cdwX1 As Integer, cdwX2 As Integer, cdwC As Long, cdwAge As Long, cdwI As Integer
    cdwX1 = DISH_MID_X - dishWin / 2 : cdwX2 = DISH_MID_X + dishWin / 2
    If cdwLive Then
        cdwC = _RGB(120, 255, 140)
        Line (cdwX1, 124)-(cdwX2, CAN_BELT_Y - 1), _RGBA(90, 255, 130, 46), BF
    Else
        cdwC = _RGB(0, 170, 220)
        Line (cdwX1, 124)-(cdwX2, CAN_BELT_Y - 1), _RGBA(0, 160, 230, 26), BF
    End If
    Line (cdwX1, 124)-(cdwX1, CAN_BELT_Y + 8), cdwC : Line (cdwX2, 124)-(cdwX2, CAN_BELT_Y + 8), cdwC
    Line (cdwX1, 124)-(cdwX1 + 6, 124), cdwC : Line (cdwX2 - 6, 124)-(cdwX2, 124), cdwC
    Line (cdwX1, CAN_BELT_Y + 7)-(cdwX2, CAN_BELT_Y + 8), cdwC, BF
    ' the job just pressed: a sponge, the tap or a lift, plate or not
    cdwAge = dishT - dishPressAt
    If cdwAge < 0 Or cdwAge >= 9 Then Exit Sub
    Select Case dishPress
        Case DISH_CRUSTY
            cdwI = Abs(cdwAge Mod 6 - 3) * 4
            Line (cdwX1 + 12 + cdwI, 136)-(cdwX1 + 24 + cdwI, 144), _RGB(240, 200, 60), BF
            Line (cdwX1 + 12 + cdwI, 143)-(cdwX1 + 24 + cdwI, 145), _RGB(60, 160, 80), BF
        Case DISH_BUBBLY
            For cdwI = -3 To 3 Step 2
                Line (DISH_MID_X + cdwI, 116)-(DISH_MID_X + cdwI * 2, 116 + cdwAge * 5), _RGB(120, 210, 255)
            Next cdwI
        Case DISH_CLEAN
            For cdwI = 0 To 2
                Line (cdwX1 + 8 + cdwI * 14, 150 - cdwAge * 2)-(cdwX1 + 8 + cdwI * 14, 157 - cdwAge), _RGB(255, 255, 255)
            Next cdwI
    End Select
End Sub

' Where the nth stacked plate rests: three piles, filled in turn.
Function CAN_RackX% (cdxN As Integer)
    CAN_RackX% = CAN_RACK_X + ((cdxN - 1) Mod 3) * 32
End Function

Function CAN_RackY% (cdyN As Integer)
    Dim cdyRow As Integer
    cdyRow = (cdyN - 1) \ 3
    If cdyRow > 24 Then cdyRow = 24
    CAN_RackY% = CAN_RACK_Y - 3 - cdyRow * 3
End Function

Sub CAN_DrawRack (cdrT As Long)
    Dim cdrK As Integer, cdrN As Integer, cdrX As Integer, cdrY As Integer
    For cdrK = 1 To dishNext - 1
        If dishRes(cdrK) = DISH_OK Then
            cdrN = cdrN + 1
            If cdrT - dishAt(cdrK) >= CAN_FLY Then
                cdrX = CAN_RackX%(cdrN) : cdrY = CAN_RackY%(cdrN)
                Line (cdrX - 14, cdrY)-(cdrX + 14, cdrY), _RGB(245, 248, 255)
                Line (cdrX - 12, cdrY + 1)-(cdrX + 12, cdrY + 1), _RGB(170, 185, 215)
                Line (cdrX - 7, cdrY + 2)-(cdrX + 7, cdrY + 2), _RGB(90, 105, 140)
            End If
        End If
    Next cdrK
End Sub

' Calm, pleased for a moment after a good plate in a streak, cross after a broken one; he bobs.
Sub CAN_DrawCook (cdcT As Long)
    Dim cdcMood As Integer, cdcAge As Long
    If dishNext > 1 Then
        cdcAge = cdcT - dishAt(dishNext - 1)
        If dishRes(dishNext - 1) = DISH_OK Then
            If cdcAge < 45 And dishStreak >= 3 Then cdcMood = 1
        ElseIf cdcAge < 80 Then
            cdcMood = 2
        End If
    End If
    If cdcMood = 2 Then cdcAge = (cdcT \ 3) Mod 2 Else cdcAge = (cdcT \ 24) And 1
    CAN_DrawPiece VEN_COOK, cdcMood, venShiftX, venShiftY + cdcAge
End Sub

' The three jobs, always on screen: the plate, its arrow, the word, and its other key or button.
Sub CAN_DrawJobKeys
    Dim cdjK As Integer, cdjX As Integer, cdjLit As Integer, cdjW As String, cdjAct As Integer, cdjPad As Integer, cdjC As Long
    For cdjK = 1 To 3
        cdjX = 6 + (cdjK - 1) * 104
        cdjLit = (dishPress = cdjK And dishT - dishPressAt < 9)
        If cdjLit Then cdjC = _RGB(0, 70, 130) Else cdjC = _RGB(6, 12, 36)
        Line (cdjX, CAN_KEY_Y)-(cdjX + 99, CAN_KEY_Y + 35), cdjC, BF
        If cdjLit Then cdjC = _RGB(255, 255, 255) Else cdjC = _RGB(0, 130, 210)
        Line (cdjX, CAN_KEY_Y)-(cdjX + 99, CAN_KEY_Y + 35), cdjC, B
        CAN_DrawPiece VEN_PLATES, cdjK - 1, cdjX + 2, CAN_KEY_Y + 2
        CAN_Arrow cdjK, cdjX + 43, CAN_KEY_Y + 9, _RGB(255, 220, 90)
        Select Case cdjK
            Case DISH_CRUSTY : cdjW = "SCRUB" : cdjAct = E3D_ACT_LEFT : cdjPad = E3D_ACT_ROLL
            Case DISH_BUBBLY : cdjW = "RINSE" : cdjAct = E3D_ACT_DOWN : cdjPad = E3D_ACT_CONFIRM
            Case DISH_CLEAN : cdjW = "STACK" : cdjAct = E3D_ACT_RIGHT : cdjPad = E3D_ACT_BACK
        End Select
        UI_Text 15, cdjW, cdjX + 54, CAN_KEY_Y + 2, 255
        If INP_LastDevice% = INP_DEV_PAD Then
            UI_Text 8, "OR", cdjX + 38, CAN_KEY_Y + 18, 255
            UI_PadBadge padBind(cdjPad), cdjX + 60, CAN_KEY_Y + 19, 255
        Else
            cdjW = "OR " + E3D_KeyName$(keyBind(cdjAct))
            If Len(cdjW) > 7 Then cdjW = Left$(E3D_KeyName$(keyBind(cdjAct)), 7)
            UI_Text 8, cdjW, cdjX + 38, CAN_KEY_Y + 18, 255
        End If
    Next cdjK
End Sub

' Along the top: plates done and broken, and how much of the shift is left. On the wall sign: the
' streak.
Sub CAN_DrawTally
    Dim cdtF As Single, cdtS As String, cdtP As Integer
    UI_Text 10, "CLEAN" + Str$(dishGood), 6, 1, 255
    UI_Text 12, "BROKEN" + Str$(dishBroken), 84, 1, 255
    UI_Text 11, "SHIFT", 176, 1, 255
    Line (220, 4)-(313, 12), _RGB(10, 16, 40), BF
    cdtF = dishT / dishLen
    If cdtF < 0 Then cdtF = 0
    Line (221, 5)-(221 + Int(91 * cdtF), 11), _RGB(0, 190, 230), BF
    Line (220, 4)-(313, 12), _RGB(0, 130, 210), B
    For cdtP = 1 To dishPaces - 1
        Line (221 + 91 * cdtP \ dishPaces, 5)-(221 + 91 * cdtP \ dishPaces, 11), _RGB(255, 220, 90)
    Next cdtP
    cdtS = LTrim$(Str$(dishStreak))
    If dishStreak >= 10 Then cdtP = 14 Else cdtP = 15
    UI_Text 11, "SMASH-FREE", 226, 30, 255
    UI_Text cdtP, cdtS + " IN A ROW", 266 - (Len(cdtS) + 9) * 4, 46, 255
End Sub

' The last plate's verdict over the window, a tick or a cross and a word; the count-in and the
' end of the shift use the same place.
Sub CAN_DrawVerdict (cdvT As Long)
    Dim cdvW As String, cdvAge As Long, cdvY As Integer, cdvX As Integer, cdvA As Integer, cdvN As Integer, cdvPal As Integer
    If dishT < 0 Then
        cdvN = -dishT
        cdvN = (cdvN - 1) \ (dishCountIn \ 4) + 1
        If cdvN > 3 Then cdvW = "GET READY" Else cdvW = LTrim$(Str$(cdvN))
        CAN_Banner cdvW, 98, 15
        CAN_Banner "PRESS THE ARROW IN THE BLUE WINDOW", 71, 11
        Exit Sub
    End If
    If canEndT > 0 Then CAN_Banner "SHIFT OVER!", 98, 14 : Exit Sub
    If dishNext > 1 Then
        cdvAge = cdvT - dishAt(dishNext - 1)
        If cdvAge < CAN_POP Then
            Select Case dishRes(dishNext - 1)
                Case DISH_OK
                    cdvPal = 10
                    Select Case dishKind(dishNext - 1)
                        Case DISH_CRUSTY : cdvW = "SCRUBBED"
                        Case DISH_BUBBLY : cdvW = "RINSED"
                        Case DISH_CLEAN : cdvW = "STACKED"
                    End Select
                Case DISH_WRONG : cdvPal = 12 : cdvW = "WRONG JOB"
                Case DISH_LATE : cdvPal = 12 : cdvW = "TOO LATE"
            End Select
            cdvY = cdvAge : If cdvY > 10 Then cdvY = 10
            cdvY = 106 - cdvY
            cdvA = 255 : If cdvAge > CAN_POP - 10 Then cdvA = (CAN_POP - cdvAge) * 25
            cdvX = DISH_MID_X - (Len(cdvW) * 8 + 14) \ 2
            Line (cdvX - 5, cdvY)-(cdvX + Len(cdvW) * 8 + 18, cdvY + 14), _RGBA(4, 8, 26, cdvA * 3 \ 4), BF
            If cdvPal = 10 Then CAN_Tick cdvX, cdvY + 3, _RGBA(120, 255, 140, cdvA) Else CAN_Cross cdvX, cdvY + 3, _RGBA(255, 90, 80, cdvA)
            UI_Text cdvPal, cdvW, cdvX + 14, cdvY, cdvA
            Exit Sub
        End If
    End If
    If dishT < 30 Then CAN_Banner "GO!", 98, 10
End Sub

Sub CAN_Tick (cdkX As Integer, cdkY As Integer, cdkC As Long)
    Dim cdkI As Integer
    For cdkI = 0 To 2
        Line (cdkX, cdkY + 3 + cdkI)-(cdkX + 3, cdkY + 6 + cdkI), cdkC
        Line (cdkX + 4, cdkY + 5 + cdkI)-(cdkX + 9, cdkY + cdkI), cdkC
    Next cdkI
End Sub

Sub CAN_Cross (cdrX As Integer, cdrY As Integer, cdrC As Long)
    Dim cdrI As Integer
    For cdrI = 0 To 1
        Line (cdrX + cdrI, cdrY)-(cdrX + 8 + cdrI, cdrY + 8), cdrC
        Line (cdrX + 8 + cdrI, cdrY)-(cdrX + cdrI, cdrY + 8), cdrC
    Next cdrI
End Sub

Sub CAN_Banner (cdbTxt As String, cdbY As Integer, cdbPal As Integer)
    Dim cdbW As Integer
    cdbW = Len(cdbTxt) * 4 + 6
    Line (DISH_MID_X - cdbW, cdbY - 2)-(DISH_MID_X + cdbW, cdbY + 15), _RGBA(4, 8, 26, 210), BF
    Line (DISH_MID_X - cdbW, cdbY - 2)-(DISH_MID_X + cdbW, cdbY + 15), _RGB(0, 130, 210), B
    UI_TextCentered cdbPal, cdbTxt, cdbY, 255
End Sub

' The cook has something to say about a broken plate, every fifth clean one in a row, and a faster
' belt.
Sub CAN_DrawTalk (cdtT As Long)
    Dim cdtKey As String, cdtAge As Long, cdtN As Integer, cdtLine As String, cdtList As String, cdtW As Integer, cdtP As Integer
    If dishT <= 0 Or canEndT > 0 Then Exit Sub
    cdtP = DISH_Pace%(dishT)
    If cdtP > 1 And dishT - (dishLen \ dishPaces) * (cdtP - 1) < 80 Then
        cdtList = CAN_CookSays$("dish_say_fast")
        cdtN = (cdtP - 2) Mod GIG_Parts%(cdtList, "|") + 1
    ElseIf dishNext > 1 Then
        cdtAge = cdtT - dishAt(dishNext - 1)
        If cdtAge >= 80 Then Exit Sub
        If dishRes(dishNext - 1) = DISH_OK Then
            If dishStreak = 0 Or dishStreak Mod 5 <> 0 Then Exit Sub
            cdtKey = "dish_say_ok" : cdtN = dishStreak \ 5
        Else
            cdtKey = "dish_say_bad" : cdtN = dishBroken
        End If
        cdtList = CAN_CookSays$(cdtKey)
        cdtN = (cdtN - 1) Mod GIG_Parts%(cdtList, "|") + 1
    Else
        Exit Sub
    End If
    cdtLine = GIG_Part$(cdtList, "|", cdtN)
    cdtW = Len(cdtLine) * 8 + 9
    Line (62, 72)-(62 + cdtW, 90), _RGB(240, 244, 255), BF
    Line (61, 73)-(61, 89), _RGB(240, 244, 255) : Line (63 + cdtW, 73)-(63 + cdtW, 89), _RGB(240, 244, 255)
    For cdtN = 0 To 7
        Line (64, 90 + cdtN)-(72 - cdtN, 90 + cdtN), _RGB(240, 244, 255)
    Next cdtN
    FONT_PrintAlpha fontPalette(0), backBuffer, cdtLine, 67, 74, 255
End Sub

Function CAN_CookSays$ (cdyKey As String)
    CAN_CookSays$ = VEN_Key$(cdyKey)
    If VEN_Key$(cdyKey) = "" Then CAN_CookSays$ = CFG_Get$(cfgGigs, cdyKey)
End Function

' ---- the payslip and CLOCK OUT? ----

Sub CAN_DrawSlip
    Dim cdsI As Integer, cdsY As Integer, cdsPal As Integer, cdsAmt As String, cdsTxt As String
    Line (0, 0)-(scrW - 1, scrH - 1), _RGBA(0, 0, 8, 150), BF
    UI_DrawPanel 12, 4, 307, 235, "PAYSLIP: " + gigTitle(canGig)
    If gigId(canGig) = "ride" Then RIDE_DrawTotals 24 Else UI_TextCentered 8, LTrim$(Str$(canTotal)) + " PLATES  " + LTrim$(Str$(canTotal - canBad)) + " CLEAN  " + LTrim$(Str$(canBad)) + " BROKEN", 24, 255
    cdsY = 40
    For cdsI = 1 To CAN_SlipLines%
        cdsPal = 9
        If cdsI = 1 Then cdsPal = 15
        If cdsI = gigSlipN - 1 And canBad > 0 Then cdsPal = 12
        If gigWhyN > 0 And cdsI < gigSlipN And cdsI >= gigSlipN - gigWhyN Then If gigSlipAmt(cdsI) < 0 Then cdsPal = 12 Else cdsPal = 9
        If cdsI = gigSlipN Then
            cdsPal = 14 : cdsY = cdsY + 4
            Line (22, cdsY - 2)-(297, cdsY - 2), _RGB(0, 130, 210)
        End If
        If gigSlipAmt(cdsI) < 0 Then cdsAmt = "-$" Else cdsAmt = "$"
        cdsAmt = cdsAmt + LTrim$(Str$(Abs(gigSlipAmt(cdsI))))
        cdsTxt = gigSlipTxt(cdsI)
        UI_Text cdsPal, cdsTxt, 22, cdsY, 255
        UI_Text cdsPal, cdsAmt, 298 - Len(cdsAmt) * 8, cdsY, 255
        cdsY = cdsY + 12
    Next cdsI
    If CAN_SlipReady% = 0 Then Exit Sub
    If gigId(canGig) = "ride" Then RIDE_DrawRating 132 Else UI_TextCentered 11, GTEXT_Render$(GIG_Grade$(canBad, canTotal)), 132, 255
    If canPay > GIG_NormalPay&(canGig, canBad) Then UI_TextCentered 10, "FUEL GAP COVERED, PLUS A TIP", 146, 255
    UI_TextCentered 8, gigNote(1), 163, 255
    UI_TextCentered 8, gigNote(2), 175, 255
    If canFromRoom Then
        UI_MenuRow 78, 241, 204
        UI_TextCentered 15, "BACK TO THE CANTINA", 204, 255
        Exit Sub
    End If
    UI_MenuRow 90, 229, 195 + canSlipSel * 18
    For cdsI = 0 To 1
        If cdsI = canSlipSel Then cdsPal = 15 Else cdsPal = 9
        If cdsI = 0 Then cdsTxt = "LEAVE" Else cdsTxt = "ANOTHER SHIFT"
        UI_TextCentered cdsPal, cdsTxt, 195 + cdsI * 18, 255
    Next cdsI
End Sub

' The jobs with their best pay here, or that they are done.
Sub CAN_DrawList
    Dim cdlY As Integer, cdlRow As Integer, cdlI As Integer, cdlPal As Integer, cdlTxt As String, cdlPay As String
    cdlRow = 18
    If canClose Then
        cdlRow = 16 : cdlY = 236 - 4 - CAN_ListRows% * cdlRow
        UI_Panel 48, cdlY - 20, 271, 236
        UI_Text 11, CFG_Get$(cfgGigs, "list_title"), scrW \ 2 - 94, cdlY - 17, 255
    Else
        cdlY = UI_DrawDialog%(112, CAN_ListRows%, cdlRow, 0, CFG_Get$(cfgGigs, "list_title"))
    End If
    UI_MenuRow scrW \ 2 - 102, scrW \ 2 + 101, cdlY + canListSel * cdlRow
    For cdlI = 0 To CAN_ListRows% - 1
        If cdlI = canListSel Then cdlPal = 15 Else cdlPal = 9
        cdlPay = ""
        If cdlI < gigN Then
            cdlTxt = gigTitle(cdlI + 1)
            If CAN_JobOpen%(cdlI + 1) Then
                cdlPay = "$" + LTrim$(Str$(GIG_Pay&(cdlI + 1, 0, canGap)))
            Else
                cdlPay = CFG_Get$(cfgGigs, "list_done")
                If cdlI <> canListSel Then cdlPal = 8
            End If
        ElseIf cdlI = gigN Then
            cdlTxt = CFG_Get$(cfgGigs, "list_talk")
        Else
            cdlTxt = CFG_Get$(cfgGigs, "list_back")
        End If
        UI_Text cdlPal, cdlTxt, scrW \ 2 - 94, cdlY + cdlI * cdlRow, 255
        If Left$(cdlPay, 1) = "$" And cdlPal = 9 Then cdlPal = 14
        UI_Text cdlPal, cdlPay, scrW \ 2 + 94 - Len(cdlPay) * 8, cdlY + cdlI * cdlRow, 255
    Next cdlI
End Sub

Sub CAN_DrawAsk
    Dim cdaY As Integer, cdaI As Integer, cdaPal As Integer, cdaTxt As String
    cdaY = UI_DrawDialog%(UI_DLG_HALF_L, 2, 18, 20, "CLOCK OUT?")
    UI_MenuRow scrW \ 2 - 70, scrW \ 2 + 69, cdaY + canAskSel * 18
    For cdaI = 0 To 1
        If cdaI = canAskSel Then cdaPal = 15 Else cdaPal = 9
        If cdaI = 0 Then cdaTxt = "KEEP WORKING" Else cdaTxt = "CLOCK OUT"
        UI_TextCentered cdaPal, cdaTxt, cdaY + cdaI * 18, 255
    Next cdaI
    UI_TextCentered 12, "HALF A SHIFT PAYS NOTHING", cdaY + 38, 255
End Sub

' ---- placeholder art ----

Sub CAN_Disc (cdiX As Integer, cdiY As Integer, cdiR As Integer, cdiC As Long)
    Dim cdiD As Integer, cdiH As Integer
    For cdiD = -cdiR To cdiR
        cdiH = Int(Sqr(cdiR * cdiR - cdiD * cdiD) + 0.5)
        Line (cdiX - cdiH, cdiY + cdiD)-(cdiX + cdiH, cdiY + cdiD), cdiC
    Next cdiD
End Sub

Sub CAN_Ring (cdgX As Integer, cdgY As Integer, cdgR As Integer, cdgC As Long)
    Circle (cdgX, cdgY), cdgR, cdgC
End Sub

Sub CAN_ArtKitchen (cakImg As Long)
    Dim cakX As Integer, cakY As Integer, cakI As Integer
    _Dest cakImg
    Line (0, 0)-(319, 239), _RGB(10, 12, 30), BF
    ' tiled wall
    For cakY = 18 To 161 Step 12
        For cakX = -((cakY \ 12) Mod 2) * 10 To 319 Step 20
            Line (cakX, cakY)-(cakX + 18, cakY + 10), _RGB(22 + cakY \ 12, 38 + cakY \ 9, 66 + cakY \ 6), BF
        Next cakX
    Next cakY
    ' porthole
    CAN_Disc 34, 58, 25, _RGB(96, 106, 136)
    CAN_Disc 34, 58, 21, _RGB(2, 2, 12)
    CAN_Disc 42, 68, 9, _RGB(200, 96, 40)
    CAN_Disc 40, 66, 5, _RGB(236, 140, 70)
    For cakI = 0 To 11
        PSet (20 + BD_Hash!(cakI, 5, GIG_SALT) * 26, 44 + BD_Hash!(cakI, 6, GIG_SALT) * 16), _RGB(220, 230, 255)
    Next cakI
    ' shelf with pans
    Line (72, 50)-(208, 53), _RGB(130, 92, 50), BF
    Line (72, 54)-(208, 55), _RGB(70, 48, 26), BF
    For cakI = 0 To 2
        Line (82 + cakI * 24, 36 - cakI * 3)-(98 + cakI * 24, 49), _RGB(110 + cakI * 20, 118 + cakI * 20, 140 + cakI * 20), BF
        Line (80 + cakI * 24, 35 - cakI * 3)-(100 + cakI * 24, 36 - cakI * 3), _RGB(210, 216, 235), BF
    Next cakI
    CAN_Disc 170, 41, 8, _RGB(170, 60, 50)
    CAN_Disc 192, 41, 8, _RGB(60, 130, 90)
    ' streak sign
    Line (220, 26)-(312, 64), _RGB(4, 10, 30), BF
    Line (220, 26)-(312, 64), _RGB(190, 140, 40), B
    Line (232, 18)-(232, 25), _RGB(120, 130, 160) : Line (300, 18)-(300, 25), _RGB(120, 130, 160)
    ' tap over the window
    Line (157, 94)-(163, 104), _RGB(150, 160, 186), BF
    Line (157, 94)-(163, 95), _RGB(230, 236, 250), BF
    Line (152, 104)-(168, 108), _RGB(180, 190, 214), BF
    Line (156, 109)-(164, 115), _RGB(120, 130, 160), BF
    ' floor, and the counter the clean plates pile up on
    Line (0, 162)-(319, 239), _RGB(16, 16, 32), BF
    Line (216, 178)-(319, 181), _RGB(170, 180, 206), BF
    Line (220, 182)-(319, 239), _RGB(44, 50, 74), BF
    Line (0, 0)-(319, 16), _RGB(4, 6, 20), BF
    Line (0, 17)-(319, 17), _RGB(0, 100, 180)
End Sub

' Told apart by outline as well as colour: crusty is jagged, bubbly is lumpy, clean is round.
Sub CAN_ArtPlate (capImg As Long, capKind As Integer)
    Dim capA As Integer, capR As Single, capI As Integer
    _Dest capImg
    Select Case capKind
        Case DISH_CRUSTY
            CAN_Disc 16, 16, 12, _RGB(150, 146, 140)
            For capA = 0 To 359
                capR = 15.5 - 7 * Abs((capA Mod 40) - 20) / 20
                Line (16, 16)-(16 + Cos(capA * 0.0174533) * capR, 16 + Sin(capA * 0.0174533) * capR), _RGB(112, 62, 22)
            Next capA
            CAN_Disc 13, 13, 4, _RGB(176, 104, 36)
            CAN_Disc 20, 19, 3, _RGB(176, 104, 36)
            CAN_Disc 19, 11, 1, _RGB(120, 170, 50)
            CAN_Disc 11, 20, 1, _RGB(120, 170, 50)
        Case DISH_BUBBLY
            For capI = 0 To 6
                CAN_Disc 16 + Cos(capI * 0.8976) * 10.5, 16 + Sin(capI * 0.8976) * 10.5, 5, _RGB(40, 150, 220)
                CAN_Disc 16 + Cos(capI * 0.8976) * 10.5, 16 + Sin(capI * 0.8976) * 10.5, 4, _RGB(130, 214, 255)
                CAN_Disc 15 + Cos(capI * 0.8976) * 10.5, 15 + Sin(capI * 0.8976) * 10.5, 1, _RGB(255, 255, 255)
            Next capI
            CAN_Disc 16, 16, 8, _RGB(196, 226, 246)
            Circle (13, 17), 3, _RGB(40, 150, 220)
            Circle (19, 14), 2, _RGB(40, 150, 220)
        Case DISH_CLEAN
            CAN_Disc 16, 16, 14, _RGB(120, 134, 170)
            CAN_Disc 16, 16, 13, _RGB(246, 249, 255)
            Circle (16, 16), 8, _RGB(176, 190, 220)
            Line (22, 4)-(22, 12), _RGB(255, 226, 90) : Line (18, 8)-(26, 8), _RGB(255, 226, 90)
            PSet (22, 8), _RGB(255, 255, 255)
    End Select
End Sub

Sub CAN_ArtBroken (cabImg As Long)
    Dim cabY As Integer, cabX As Integer, cabH As Integer
    _Dest cabImg
    ' two halves pulled apart along a zigzag
    For cabY = -12 To 12
        cabH = Int(Sqr(148 - cabY * cabY))
        cabX = Abs((cabY + 12) Mod 8 - 4) - 2
        If cabX - 3 >= -cabH - 2 Then Line (14 - cabH, 16 + cabY)-(13 + cabX, 15 + cabY), _RGB(240, 244, 252)
        If cabX + 3 <= cabH + 2 Then Line (19 + cabX, 16 + cabY)-(18 + cabH, 17 + cabY), _RGB(214, 222, 240)
    Next cabY
End Sub

Sub CAN_ArtCook (cacImg As Long, cacMood As Integer)
    Dim cacSkin As Long, cacCoat As Long, cacDark As Long, cacI As Integer, cacX As Integer, cacY As Integer
    _Dest cacImg
    cacSkin = _RGB(110, 192, 116) : cacCoat = _RGB(226, 232, 244) : cacDark = _RGB(31, 77, 65)
    ' jacket and apron, arms folded or up
    Line (10, 44)-(37, 63), cacCoat, BF
    Line (16, 48)-(31, 63), _RGB(236, 224, 198), BF
    Line (16, 44)-(17, 48), _RGB(214, 198, 166), BF : Line (30, 44)-(31, 48), _RGB(214, 198, 166), BF
    Line (19, 40)-(28, 44), _RGB(62, 140, 104), BF
    Line (18, 43)-(29, 45), _RGB(92, 108, 150), BF
    If cacMood = 0 Then
        Line (6, 50)-(41, 55), cacCoat, BF
        Line (6, 55)-(41, 55), _RGB(150, 162, 196)
        CAN_Disc 8, 53, 3, cacSkin : CAN_Disc 39, 53, 3, cacSkin
    Else
        For cacI = 0 To 4
            Line (10 + cacI, 48)-(2 + cacI, 34), cacCoat
            Line (37 - cacI, 48)-(45 - cacI, 34), cacCoat
        Next cacI
        CAN_Disc 4, 32, 3, cacSkin : CAN_Disc 43, 32, 3, cacSkin
    End If
    CAN_Disc 24, 29, 13, cacDark
    CAN_Disc 24, 29, 12, cacSkin
    ' hat
    CAN_Disc 15, 9, 7, _RGB(226, 232, 244)
    CAN_Disc 33, 9, 7, _RGB(226, 232, 244)
    CAN_Disc 24, 7, 7, _RGB(250, 252, 255)
    Line (14, 12)-(34, 18), _RGB(238, 242, 250), BF
    Line (14, 18)-(34, 18), _RGB(150, 162, 196)
    ' three eyes, the middle one higher, with a plus for a pupil
    For cacI = 0 To 2
        cacX = 16 + cacI * 8 : cacY = 26 - (cacI And 1) * 2
        CAN_Disc cacX, cacY, 3, _RGB(255, 255, 255)
        If cacMood = 1 Then
            Line (cacX - 3, cacY)-(cacX + 3, cacY + 3), cacSkin, BF
            Line (cacX - 2, cacY - 1)-(cacX + 2, cacY - 1), _RGB(20, 24, 40)
        Else
            Line (cacX - 1, cacY)-(cacX + 1, cacY), _RGB(20, 24, 40)
            Line (cacX, cacY - 1)-(cacX, cacY + 1), _RGB(20, 24, 40)
        End If
    Next cacI
    If cacMood = 2 Then
        Line (12, 20)-(21, 24), cacDark, BF : Line (12, 18)-(21, 21), cacSkin, BF
        Line (36, 20)-(27, 24), cacDark, BF : Line (36, 18)-(27, 21), cacSkin, BF
        Line (20, 36)-(28, 39), _RGB(50, 14, 14), BF
    ElseIf cacMood = 1 Then
        Line (20, 36)-(28, 38), _RGB(255, 255, 255), BF
    Else
        Line (22, 37)-(26, 37), cacDark
    End If
    ' the mustache: two lobes and turned-up tips
    For cacI = -1 To 1 Step 2
        CAN_Disc 24 + cacI * 4, 32, 3, _RGB(104, 60, 34)
        Line (24 + cacI * 7, 31)-(24 + cacI * 10, 34), _RGB(104, 60, 34), BF
        Line (24 + cacI * 11, 30)-(24 + cacI * 12, 32), _RGB(104, 60, 34), BF
        Line (24 + cacI * 2, 31)-(24 + cacI * 6, 31), _RGB(140, 86, 50)
    Next cacI
End Sub
