' venue_test.bas -- the cantinas' venues: which planet has which, their casts and their pictures (#615)
'
' The shipped venues.ini, then made-up venues with pictures made here, through the real loader, drawing
' and frame (src/state/venuelogic.bas, cantinaart.bas, cantinaroom.bas, cantina.bas):
'   1. planet to venue, the default for the rest, and settings a venue leaves out
'   2. casts smaller, larger and too large; names and numbers that can't be used
'   3. the song in the room and in the shift, and lines a venue does not have
'   4. a picture file for one piece; missing, unreadable and wrong-sized files; a sprite over 48x64
'   5. in and out of venues many times: no image is left behind
'   6. the same from docks (cantinadock.bas, #611), and the dock's music back afterwards
'   7. the band's close-up (#622): opened at the stage of a venue that has one, and back; its lines, voices, mouth,
'      lights and patrons, the song's place, files that don't fit, and no image left behind
'   8. the bar's close-up (#627): the same in every venue; the greeting, the list of jobs over it, and back;
'      the sign's light, and the music while a line is said
'   9. the dish shift's painted kitchen (#632): its pictures, and when the cook speaks and what
' What cantinadock.bas asks of the run is stubbed; tests/cantina_dock_test.bas has the real dock, pay and save.
' VEN_File$ is this test's own (venueart.bas is not included), so no test picture is in the game.
'
' Build: ./tools/buildqb tests/venue_test.bas
' Run:   builds/venue_test    (exit 0 = pass, exit 1 = any failure)

Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'
$EMBED:'assets/config/gigs.ini':'CFGGIGS'
$EMBED:'assets/config/venues.ini':'CFGVENUES'
$EMBED:'assets/config/difficulty.ini':'CFGDIFFICULTY'
$EMBED:'assets/gametext.txt':'GAMETEXT'
$EMBED:'assets/gamevalues.ini':'GAMEVALUES'
$EMBED:'assets/speech_dict.txt':'SPEECHDICT'
$EMBED:'assets/config/speech.ini':'CFGSPEECH'
$EMBED:'assets/config/speech_formants.ini':'SPKFORMANTS'
$EMBED:'assets/music.mus':'MUSICDATA'
$EMBED:'assets/config/narrator.ini':'CFGNARRATOR'
$EMBED:'assets/narrators/narrator/base.png':'NARNARRATORBASE'
$EMBED:'assets/narrators/narrator/eyes.png':'NARNARRATOREYES'
$EMBED:'assets/narrators/narrator/mouth.png':'NARNARRATORMOUTH'
$EMBED:'assets/narrators/narrator/overlay.png':'NARNARRATOROVERLAY'
$EMBED:'assets/narrators/pilot/base.png':'NARPILOTBASE'
$EMBED:'assets/narrators/pilot/eyes.png':'NARPILOTEYES'
$EMBED:'assets/narrators/pilot/mouth.png':'NARPILOTMOUTH'

Dim Shared vtLog As String, vtCue As String, vtQuits As Integer
Sub DBG_Print (vtDbg As String) : vtLog = vtLog + vtDbg + Chr$(10) : End Sub

Const VT_FILES = 8
Dim Shared vtFileName(1 To VT_FILES) As String, vtFileData(1 To VT_FILES) As String
Function VEN_File$ (vtfName As String)
    Dim vtfI As Integer
    VEN_File$ = ""
    For vtfI = 1 To VT_FILES
        If vtFileName(vtfI) = vtfName Then VEN_File$ = vtFileData(vtfI) : Exit Function
    Next vtfI
End Function

'$INCLUDE:'../src/gameplay/difficulty.bas'
'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/snd.bas'
'$INCLUDE:'../src/audio/music.bas'
'$INCLUDE:'../src/sys/inputscript.bas'
'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'
'$INCLUDE:'../src/sys/gametext.bas'
'$INCLUDE:'../src/sys/menunav.bas'
'$INCLUDE:'../src/state/pauselogic.bas'
'$INCLUDE:'../src/2d/font.bas'
'$INCLUDE:'../src/2d/backdrop.bas'
'$INCLUDE:'../src/gameplay/giglogic.bas'
'$INCLUDE:'../src/gameplay/dishlogic.bas'
'$INCLUDE:'../src/gameplay/ridelogic.bas'
'$INCLUDE:'../src/state/venuelogic.bas'
'$INCLUDE:'../src/state/cantinalogic.bas'
Dim Shared vtGap As Long, vtBack As Integer, vtPaid As Long
Function SUP_GapCredits& : SUP_GapCredits& = vtGap : End Function
Function CR_PayShift% (vtpN As Long, vtpDock As Integer, vtpJob As Integer) : shiftPaidDock = vtpDock : CR_PayShift% = -1 : End Function
Function CR_ShiftJobs% (vtjDock As Integer) : CR_ShiftJobs% = 0 : End Function
Function CR_WorkLeft% (vtwDock As Integer) : CR_WorkLeft% = -1 : End Function
Sub TELEM_ShiftEnd (vtsEnd As String, vtsJob As String, vtsFrom As String, vtsFrames As Long, vtsTotal As Integer, vtsBroken As Integer, vtsGap As Long, vtsPay As Long, vtsMore As String) : End Sub
Sub GAME_StoryShiftPaid (vtsPay As Long) : End Sub
Sub DOCK_Resume (vtrPaid As Long) : vtBack = vtBack + 1 : vtPaid = vtrPaid : End Sub
'$INCLUDE:'../src/state/cantinadock.bas'
'$INCLUDE:'../src/2d/narratorlogic.bas'
Const UI_SHIP_W = 9, UI_SHIP_H = 10, UI_SHIP_STEP = 10
'$INCLUDE:'../src/2d/prompttext.bas'
'$INCLUDE:'../src/2d/ui.bas'
'$INCLUDE:'../src/2d/narrator.bas'
Sub SEQ_QuitRun : vtQuits = vtQuits + 1 : gameState = GS_TITLE : End Sub
Sub CONTROLS_Prep (vtS As Integer) : End Sub
Sub OPTS_OpenFromPause (vtS As Integer) : End Sub
Sub RMP_Open (vtS As Integer) : End Sub
Sub PAUSE_Draw : End Sub
'$INCLUDE:'../src/state/cantina.bas'
'$INCLUDE:'../src/state/ride.bas'
'$INCLUDE:'../src/state/cantinamouth.bas'
'$INCLUDE:'../src/state/cantinaroom.bas'
'$INCLUDE:'../src/state/cantinaclose.bas'
'$INCLUDE:'../src/state/kitchencook.bas'
'$INCLUDE:'../src/state/cantinaart.bas'

Dim Shared vtPassed As Integer, vtFailed As Integer, vtFrame As Long

Sub VT_Assert (vtaCond As Integer, vtaName As String)
    _Dest _Console
    If vtaCond Then
        Print "PASS  " + vtaName
        vtPassed = vtPassed + 1
    Else
        Print "FAIL  " + vtaName
        If vtLog <> "" Then Print "      log: " + Left$(vtLog, 600)
        vtFailed = vtFailed + 1
    End If
End Sub

' These lines, then the shipped file with every planet at the default venue (the first of two settings counts); a
' line with its own [section] adds a venue.
Function VT_Load% (vtlMore As String)
    Dim vtlText As String, vtlI As Integer
    For vtlI = 1 To GIG_Parts%(vtlMore, "|")
        vtlText = vtlText + GIG_Part$(vtlMore, "|", vtlI) + Chr$(10)
    Next vtlI
    vtlText = vtlText + "[planets]" + Chr$(10) + "planet2=oilspell" + Chr$(10) + "planet4=oilspell" + Chr$(10) + _Embedded$("CFGVENUES")
    CAN_FreeArt
    VT_Load% = VEN_Load%(vtlText)
    vtLog = ""
End Function

' A PNG, w x h, split into cells across it, each one colour (100 + its number, 50, 200).
Function VT_Png$ (vtpW As Integer, vtpH As Integer, vtpCells As Integer)
    Dim vtpImg As Long, vtpI As Integer, vtpPath As String, vtpC As Integer
    vtpPath = _StartDir$ + "/venue_test_tmp.png"
    vtpImg = _NewImage(vtpW, vtpH, 32)
    vtpC = vtpW \ vtpCells
    _Dest vtpImg
    For vtpI = 0 To vtpCells - 1
        Line (vtpI * vtpC + 1, 1)-(vtpI * vtpC + vtpC - 2, vtpH - 2), _RGB32(100 + vtpI, 50, 200), BF
    Next vtpI
    _Dest _Console
    _SaveImage vtpPath, vtpImg
    _FreeImage vtpImg
    VT_Png$ = _ReadFile$(vtpPath)
    Kill vtpPath
End Function

Sub VT_File (vtdI As Integer, vtdName As String, vtdData As String)
    vtFileName(vtdI) = vtdName : vtFileData(vtdI) = vtdData
End Sub

Sub VT_NoFiles
    Dim vtnI As Integer
    For vtnI = 1 To VT_FILES : VT_File vtnI, "", "" : Next vtnI
End Sub

Function VT_Px~& (vtxImg As Long, vtxX As Integer, vtxY As Integer)
    _Source vtxImg
    VT_Px~& = Point(vtxX, vtxY)
    _Source backBuffer
End Function

' Pixels that differ between two pictures of one size.
Function VT_Diff& (vtyA As Long, vtyB As Long)
    Dim vtyX As Integer, vtyY As Integer, vtyN As Long
    For vtyY = 0 To _Height(vtyA) - 1
        For vtyX = 0 To _Width(vtyA) - 1
            If VT_Px~&(vtyA, vtyX, vtyY) <> VT_Px~&(vtyB, vtyX, vtyY) Then vtyN = vtyN + 1
        Next vtyX
    Next vtyY
    VT_Diff& = vtyN
End Function

' Frames of the cantina as the game runs them, with a key down on the first.
Sub VT_Run (vtrKey As String, vtrN As Integer)
    Dim vtrI As Integer, vtrAt As String
    ISC_Clear
    iscActive = -1
    vtrAt = LTrim$(Str$(vtFrame + 1))
    If vtrKey <> "" Then If ISC_ParseLine%(vtrAt + " " + vtrAt + " " + vtrKey) = 0 Then VT_Assert 0, "script line: " + iscError
    For vtrI = 1 To vtrN
        vtFrame = vtFrame + 1
        KEY_FrameBegin
        ISC_Apply vtFrame, held()
        If gameState = GS_CANTINA Then CAN_Update
    Next vtrI
    _Dest _Console
End Sub

' Grows by one for every image in use: the furthest handle once more images than there can be freed
' handles to reuse are made (a venue has at most 45).
Function VT_Images&
    Dim vthImg(1 To 100) As Long, vthI As Integer, vthMin As Long
    For vthI = 1 To 100
        vthImg(vthI) = _NewImage(8, 8, 32)
        If vthImg(vthI) < vthMin Then vthMin = vthImg(vthI)
    Next vthI
    For vthI = 1 To 100 : _FreeImage vthImg(vthI) : Next vthI
    VT_Images& = -vthMin
End Function

' A dish shift at dock 1, frame by frame to its end: every plate handled, or none. What the cook says is
' counted by group, and what he must not do.
Dim Shared vtSay(1 To CK_GROUPS) As Integer, vtCut As Integer, vtNear As Integer, vtSoon As Integer, vtAgain As Integer, vtMouth As Integer, vtSaid As String
Sub VT_Shift (vtsGood As Integer)
    Dim vtsI As Integer, vtsKey As String, vtsWas As String, vtsBusy As Integer, vtsG As Integer, vtsBroke As Long, vtsP As String
    For vtsI = 1 To CK_GROUPS : vtSay(vtsI) = 0 : Next vtsI
    vtCut = 0 : vtNear = 0 : vtSoon = 0 : vtAgain = 0 : vtMouth = 0 : vtSaid = "," : vtsBroke = -1000
    CAN_Enter GIG_Find%("dishes"), 1, 0
    For vtsI = 1 To 4000
        If canPhase <> CAN_JOB Then Exit For
        vtsKey = ""
        If vtsGood And dishT > 0 And dishNext <= dishCount Then
            If DISH_InWindow%(dishNext) Then vtsKey = GIG_Part$("LEFT,DOWN,RIGHT", ",", dishKind(dishNext))
        End If
        vtsWas = canSayKey : vtsBusy = CAN_Saying%
        VT_Run vtsKey, 1
        If canSayKey <> "" And canSayKey <> vtsWas Then
            For vtsG = 1 To CK_GROUPS
                vtsP = CAN_KitchenPrefix$(vtsG)
                If Left$(canSayKey, Len(vtsP)) = vtsP Then vtSay(vtsG) = vtSay(vtsG) + 1 : Exit For
            Next vtsG
            If vtsBusy And vtsG <> CK_FASTER Then vtCut = vtCut + 1
            If vtsG = CK_BROKEN Then
                If dishT - vtsBroke < CK_BROKEN_GAP Then vtNear = vtNear + 1
                vtsBroke = dishT
            End If
            If CAN_Clock& - dishAt(dishNext - 1) < CK_LEAD - 1 And vtsG = CK_PRAISE Then vtSoon = vtSoon + 1
            If InStr(vtSaid, "," + canSayKey + ",") > 0 Then vtAgain = vtAgain + 1
            vtSaid = vtSaid + canSayKey + ","
        End If
        If CAN_MouthNow%(VEN_SPEAKERS + 1, 7) <> NAR_IDLE Then vtMouth = vtMouth + 1
        SPK_Tick
        If vtsKey <> "" Then VT_Run "", 1 : SPK_Tick
    Next vtsI
    _Dest _Console
End Sub

Print "=== venue_test ==="
Print ""
Dim vtI As Integer, vtG As Integer, vtOk As Integer, vtList As String, vtA As Long, vtB As Long, vtWas As Long, vtLeak As Long, vtHome As String
scrW = 320 : scrH = 240
Screen _NewImage(scrW, scrH, 32)
backBuffer = _NewImage(scrW, scrH, 32)
FONT_BuildPalette fontPalette()
GTEXT_LoadVars _Embedded$("GAMEVALUES")
GTEXT_Load _Embedded$("GAMETEXT")
cfgDifficulty = CFG_Parse$(_Embedded$("CFGDIFFICULTY"))
cfgGigs = CFG_Parse$(_Embedded$("CFGGIGS"))
VT_Assert DLV_Load% <> 0 And GIG_Load% <> 0 And DISH_Load% <> 0, "levels and jobs load"
DLV_Use "normal"
vtG = GIG_Find%("dishes")

VT_Assert VEN_Load%(_Embedded$("CFGVENUES")) <> 0, "venues.ini loads (" + venLoadErr + ")"
Print "--- the shipped venues ---"
vtList = VEN_List$
vtHome = VEN_Default$
For vtI = 1 To GIG_Parts%(vtList, ",")
    vtLog = ""
    VEN_Use GIG_Part$(vtList, ",", vtI)
    VT_Assert vtLog = "", "[" + venId + "] has nothing to warn about"
    VT_Assert GTEXT_Var$(VEN_Key$("band")) <> "", "  its band has a name in gamevalues.ini: " + GTEXT_Var$(VEN_Key$("band"))
    VT_Assert Len(VEN_Key$("exit_text")) <= 37 And Len(VEN_Key$("stage_text")) <= 37 And Len(VEN_Key$("bar_text")) <= 37, "  its panel texts fit"
Next vtI
vtLog = ""
For vtI = 1 To PLANET_COUNT
    If VEN_Exists%(VEN_ForPlanet$(vtI)) = 0 Then vtLog = vtLog + Str$(vtI)
Next vtI
VT_Assert vtLog = "", "every planet has a venue"
VT_Assert VEN_ForPlanet$(1) + VEN_ForPlanet$(3) + VEN_ForPlanet$(5) = "oilspelloilspelloilspell" And VEN_ForPlanet$(2) + VEN_ForPlanet$(4) = "sansansansan", "planets 2 and 4 have San-San's band, the other docks Oil Spell"
VEN_Use "oilspell"
VT_Assert vtHome = "oilspell" And venStageN = 5 And venPatronN = 3 And venPieceId(venSinger) = "leader" And venPieceN = 13 + VEN_RIDE_N, "the default is Oil Spell's: a band of four with a banner, a singer, three patrons"

Print "--- planet to venue ---"
vtOk = VT_Load%("[planets]|planet2=moonbar|planet4=nowhere|[moonbar]|cue=title|stage=banner,sax,drums|sax=10,40,48,64|singer=none|patrons=none|table=none")
VT_Assert vtOk And InStr("," + VEN_List$ + ",", ",moonbar,") > 0 And InStr("," + VEN_List$ + ",", ",oilspell,") > 0, "a second venue joins the file: " + VEN_List$
CAN_OpenRoom vtG, 2, 0
VT_Assert venId = "moonbar", "the room at dock 2 is the one planet 2 names"
CAN_OpenRoom vtG, 1, 0
VT_Assert venId = "oilspell" And vtLog = "", "a planet not listed has the default"
CAN_OpenRoom vtG, 4, 0
VT_Assert venId = "oilspell" And InStr(vtLog, "planet4=nowhere") > 0, "so has one that names no venue, with a warning"
CAN_OpenJob vtG, 2, 0
VT_Assert venId = "moonbar", "a shift on its own is in that planet's kitchen"
venForce = "moonbar"
CAN_OpenRoom vtG, 1, 0
VT_Assert venId = "moonbar", "--scene cantina:<venue> overrides the planet's"
venForce = ""
VT_Assert VEN_Load%("[planets]" + Chr$(10) + "default=gone" + Chr$(10) + "[here]" + Chr$(10) + "cue=x") = 0 And venLoadErr <> "", "a file whose default is no venue does not load"

Print "--- casts ---"
vtOk = VT_Load%("[planets]|planet2=moonbar|[moonbar]|cue=title|stage=banner,sax,drums|sax=10,40,48,64|singer=none|patrons=none|table=none")
VEN_Use "moonbar"
VT_Assert venStageN = 3 And venStage(1) = 0 And venPatronN = 0 And venSinger = 0 And vtLog = "", "a band of two, no singer, no patrons"
VT_Assert venPiece(VEN_Find%("drums")).x = 59 And venPiece(VEN_COOK).w = 48, "what it leaves out is the default venue's"
VT_Assert venPiece(VEN_TABLE).w = 0, "none: no table"
vtOk = VT_Load%("[empty]|stage=none|patrons=none|singer=none|lights=none|bar=none|table=none")
VEN_Use "empty"
VT_Assert venStageN = 0 And venPatronN = 0 And venPieceN = VEN_COOK + VEN_RIDE_N And vtLog = "", "nobody but the cook"
vtOk = VT_Load%("[full]|stage=a1,a2,a3,a4,a5,a6,a7,a8,a9|patrons=b1,b2,b3,b4,b5,b6,b7,b8,b9|singer=a8|a1=0,0,48,64|a2=0,0,48,64|a3=0,0,48,64|a4=0,0,48,64|a5=0,0,48,64|a6=0,0,48,64|a7=0,0,48,64|a8=0,0,48,64|a9=0,0,48,64|b1=0,0,32,52|b2=0,0,32,52|b3=0,0,32,52|b4=0,0,32,52|b5=0,0,32,52|b6=0,0,32,52|b7=0,0,32,52|b8=0,0,32,52|b9=0,0,32,52")
VEN_Use "full"
VT_Assert venStageN = VEN_BAND_MAX And venPatronN = VEN_PATRON_MAX And venPieceN = VEN_PIECE_MAX And venPieceId(venSinger) = "a8", "eight in the band and eight patrons"
VT_Assert InStr(vtLog, "a9 is left out") > 0 And InStr(vtLog, "b9 is left out") > 0, "a ninth of either is left out, with a warning"
vtOk = VT_Load%("[odd]|stage=cook,Big,drums,drums,ghost,sax|singer=ghost|patrons=drums|sax=5,x,4,999,0,1,0")
VEN_Use "odd"
VT_Assert venStageN = 2 And venPatronN = 0 And venSinger = 0, "names that are taken, repeated, badly spelt or have no line are left out"
VT_Assert InStr(vtLog, "'cook'") > 0 And InStr(vtLog, "'Big'") > 0 And InStr(vtLog, "'drums'") > 0 And InStr(vtLog, "ghost needs a line") > 0 And InStr(vtLog, "nobody sings") > 0, "  each with a warning"
vtI = VEN_Find%("sax")
VT_Assert venPiece(vtI).y = 0 And venPiece(vtI).w = VEN_CAST_MIN And venPiece(vtI).h = VEN_H And venPiece(vtI).cells = 1, "numbers out of range are put in it"
vtOk = VT_Load%("[four]|stage=sax|singer=none|sax=5,5,48,64,4,1,0.5")
VEN_Use "four"
vtI = VEN_Find%("sax")
VT_Assert VEN_Pose%(vtI, 0) = 0 And VEN_Pose%(vtI, 0.5) = 1 And VEN_Pose%(vtI, 2.5) = 3 And VEN_Pose%(vtI, 3.5) = 0, "four poses, one a beat, half a beat late"

Print "--- the song and the lines ---"
vtOk = VT_Load%("[planets]|planet2=moonbar|planet3=fast|[moonbar]|cue=title|singer=none|cook_lines=none|[fast]|cue=title|shift_cues=title,dock,boss")
CAN_OpenRoom vtG, 1, 0
VT_Assert CAN_CueWanted$ = "cantina" And CAN_JobCues$ = gigCue(vtG), "the default: its song, and the job's versions of it"
CAN_OpenRoom vtG, 3, 0
VT_Assert CAN_CueWanted$ = "title" And CAN_JobCues$ = "title,dock,boss", "a venue with its own versions plays those in the shift"
CAN_OpenRoom vtG, 2, 0
VT_Assert CAN_CueWanted$ = "title" And CAN_JobCues$ = "title", "a venue with one song keeps it through the shift"
VT_Assert canSayKey = "" And CAN_SayText$ = "", "no singer: nobody greets"
CAN_Say CAN_SAY_COOK
VT_Assert canSayKey = "cantina_cook1", "the cook is the same everywhere: a venue's own cook_lines is not read"
CAN_Say CAN_SAY_DONE
VT_Assert canSayKey = "cantina_done1" And InStr(CAN_SpotText$, "{") = 0 And GTEXT_Var$("cook_name") = "GLARPINI", "nor are his other lines and his name a venue's"

Print "--- pictures ---"
VT_NoFiles
vtOk = VT_Load%("[planets]|planet2=big|[big]|stage=banner,sax,leader|sax=100,20,96,128|singer=leader|leader=20,60,96,128|mouth=30,40,24|cook=200,20,60,80|patrons=none")
CAN_OpenRoom vtG, 1, 0
CAN_LoadArt
VT_Assert vtLog = "" And canArtVenue = "oilspell", "the default venue loads with no picture files, without a warning"
vtOk = -1
For vtI = 1 To venPieceN
    If canSheet(vtI) >= -1 Then vtOk = 0 Else If VEN_SheetWhy$(vtI, _Width(canSheet(vtI)), _Height(canSheet(vtI))) <> "" Then vtOk = 0
Next vtI
VT_Assert vtOk, "every piece has its built-in art at its size"
vtA = _CopyImage(canSheet(VEN_Find%("drums")), 32)
vtB = _CopyImage(canSheet(VEN_Find%("guitar")), 32)
VT_File 1, "oilspell/guitar", VT_Png$(96, 64, 2)
VT_File 2, "oilspell/mouth", VT_Png$(60, 12, 5)
CAN_LoadArt
VT_Assert vtLog = "" And VT_Px~&(canSheet(VEN_Find%("guitar")), 24, 30) = _RGB32(100, 50, 200) And VT_Px~&(canSheet(VEN_Find%("guitar")), 72, 30) = _RGB32(101, 50, 200), "guitar.png is the guitarist, cell by cell"
VT_Assert VT_Px~&(canMouthImg, 30, 6) = _RGB32(102, 50, 200), "mouth.png is the singer's mouth"
VT_Assert VT_Diff&(vtA, canSheet(VEN_Find%("drums"))) = 0, "the drummer, with no file, keeps his built-in art"
canBeat = 1 : canSayKey = "" : canSpot = CAN_SPOT_BAR
_Dest backBuffer
CAN_DrawRoom
VT_Assert VT_Px~&(backBuffer, 5 + 4, 48 + 2 + 60) = _RGB32(101, 50, 200), "  and in the room he is drawn at his place, in the pose of the beat"
VT_File 1, "oilspell/guitar", VT_Png$(100, 64, 2)
CAN_LoadArt
VT_Assert InStr(vtLog, "oilspell/guitar.png is 100x64, not 96x64 (2 of 48x64)") > 0 And VT_Diff&(vtB, canSheet(VEN_Find%("guitar"))) = 0, "a picture of the wrong size: a warning, and the built-in art"
vtLog = ""
VT_File 1, "oilspell/guitar", "not a picture"
VT_File 2, "oilspell/room", VT_Png$(64, 64, 1)
CAN_LoadArt
VT_Assert InStr(vtLog, "guitar.png is not a readable image") > 0 And VT_Diff&(vtB, canSheet(VEN_Find%("guitar"))) = 0, "so does one that is no picture"
VT_Assert InStr(vtLog, "room.png is 64x64, not 320x240") > 0 And _Width(canSheet(VEN_ROOM)) = 320, "and a room of the wrong size"
_FreeImage vtA : _FreeImage vtB
vtLog = ""
VT_NoFiles
VT_File 1, "big/sax", VT_Png$(192, 128, 2)
CAN_OpenRoom vtG, 2, 0
CAN_LoadArt
VT_Assert vtLog = "" And _Width(canSheet(VEN_Find%("sax"))) = 192 And _Height(canSheet(VEN_Find%("sax"))) = 128, "a 96x128 sprite loads"
canBeat = 1 : canSpot = CAN_SPOT_BOARD
_Dest backBuffer
CAN_DrawRoom
VT_Assert VT_Px~&(backBuffer, 180, 140) = _RGB32(101, 50, 200) And VT_Px~&(backBuffer, 112, 30) = _RGB32(101, 50, 200), "  and is drawn whole"
VT_Assert _Width(canSheet(venSinger)) = 192 And _Width(canSheet(VEN_COOK)) = 180 And _Width(canMouthImg) = 120, "the singer, the cook and the mouth without files are stretched to the sizes set"

Print "--- in and out ---"
VT_NoFiles
vtOk = VT_Load%("[planets]|planet2=big|planet3=empty|[big]|stage=banner,sax,leader|sax=100,20,96,128|leader=20,60,96,128|mouth=30,40,24|[empty]|stage=none|patrons=none|singer=none|lights=none|bar=none|table=none")
VT_File 1, "big/sax", VT_Png$(192, 128, 2)
VT_File 2, "oilspell/drums", VT_Png$(20, 20, 1)
VT_File 3, "bar/cook", "not a picture"
vtWas = VT_Images&
vtLeak = _NewImage(8, 8, 32)
VT_Assert VT_Images& = vtWas + 1, "a picture left behind is counted"
_FreeImage vtLeak
' one visit first: the panel makes its font shadow once, for good
CAN_EnterRoom vtG, 1, 0
VT_Run "", 3
VT_Assert canArtVenue = "oilspell" And gameState = GS_CANTINA, "the first frame loads the venue's pictures"
VT_Run "PAD_B", 2
VT_Assert vtQuits = 1 And canArtVenue = "" And canSheet(VEN_ROOM) = 0 And canMouthImg = 0 And canLight = 0, "leaving frees them"
vtWas = VT_Images&
For vtI = 1 To 60
    CAN_EnterRoom vtG, (vtI Mod 3) + 1, 0
    VT_Run "", 3
    If canArtVenue <> VEN_ForPlanet$((vtI Mod 3) + 1) Then vtOk = 0
    ' every fourth visit goes straight on to the next venue, without leaving
    If vtI Mod 4 <> 0 Then VT_Run "PAD_B", 2
Next vtI
VT_Run "PAD_B", 2
VT_Assert vtOk And vtQuits = 47 And canArtVenue = "", "60 visits to three venues, each with its own pictures (" + LTrim$(Str$(vtQuits - 1)) + " left by the door)"
VT_Assert VT_Images& = vtWas, "and no picture is left behind"
CAN_Enter vtG, 2, 0
VT_Run "", 3
VT_Assert canArtVenue = "big" And canPhase = CAN_JOB, "a shift on its own loads its planet's pictures"
CAN_FreeArt
VT_Assert VT_Images& = vtWas, "and they are freed too"

Print "--- from a dock ---"
MUS_Load
vtQuits = 0 : vtOk = -1
MUS_SetCue "dock"
levelNum = 2
CAN_EnterFromDock 0
VT_Run "", 3
VT_Assert canArtVenue = "big" And musCueN$(musCurCue) = "cantina", "the row at dock 2: planet 2's pictures, the cantina's song"
VT_Run "PAD_B", 2
VT_Assert gameState = GS_DOCK And vtBack = 1 And vtQuits = 0 And canArtVenue = "" And canSheet(VEN_ROOM) = 0 And canMouthImg = 0 And canLight = 0, "leaving goes to the dock and frees them"
VT_Assert musCueN$(musCurCue) = "dock", "the dock's music is back"
vtWas = VT_Images&
For vtI = 1 To 60
    levelNum = (vtI Mod 3) + 1
    vtGap = (vtI Mod 2) * 76
    shiftPaidDock = 0
    MUS_SetCue "dock"
    CAN_EnterFromDock (vtGap > 0)
    VT_Run "", 3
    If canArtVenue <> VEN_ForPlanet$(levelNum) Then vtOk = 0
    ' every other visit is a stranded shift, clocked out of
    If vtGap > 0 Then VT_Run "ENTER", 2 : VT_Run "PAD_Y", 2 : VT_Run "DOWN", 2 : VT_Run "ENTER", 2
    VT_Run "PAD_B", 2
    If gameState <> GS_DOCK Or musCueN$(musCurCue) <> "dock" Then vtOk = 0
Next vtI
VT_Assert vtOk And vtBack = 61 And vtQuits = 0 And canArtVenue = "", "60 visits from three docks, by the row and stranded, each with its planet's pictures and back to the dock's music"
VT_Assert VT_Images& = vtWas, "and no picture is left behind"
MUS_SetCue "dock"
levelNum = 1 : vtGap = 76 : shiftPaidDock = 0
CAN_EnterFromDock -1
VT_Run "ENTER", 2
vtI = 0
Do While canPhase = CAN_JOB And vtI < 6000
    vtI = vtI + 1
    VT_Run "", 1
Loop
VT_Assert canPhase = CAN_SLIP And musBarCue >= 0, "a stranded shift worked to its end, with a faster version of the song waiting for its bar"
Do While CAN_SlipReady% = 0 And vtI < 7000
    vtI = vtI + 1
    VT_Run "", 1
Loop
VT_Run "ENTER", 2
VT_Run "PAD_B", 2
VT_Assert gameState = GS_DOCK And vtPaid = canPay And vtPaid >= 76, "paid, and back at the dock"
VT_Assert musCueN$(musCurCue) = "dock" And musBarCue = -1, "its music is back, and nothing waits to replace it"
VT_Assert VT_Images& = vtWas, "with no picture left behind"

Print "--- the band's close-up ---"
Dim vtPos As Double, vtBeat As Double, vtN As Integer, vtMoved As Integer, vtSum As Integer, vtLow As Integer, vtHigh As Integer, vtStep As Integer, vtWho As Integer
SPK_Init
VT_Assert SPK_ProsodyLoad%(_Embedded$("CFGSPEECH")), "speech.ini loads (" + spkCfgErr + ")"
VT_NoFiles
vtOk = VT_Load%("[planets]|planet2=moonbar|planet3=quiet|[moonbar]|cook_name=THE MIXER|[quiet]|stage=none|singer=none|closeup_speaker1=10,10,12")
VT_File 1, "oilspell/closeup", VT_Png$(320, 240, 1)
VT_File 2, "oilspell/closeuplogo", VT_Png$(100, 50, 1)
VT_File 3, "oilspell/closeupmouth1", VT_Png$(60, 12, 5)
VT_File 4, "oilspell/closeuppatrons", VT_Png$(320, 240, 1)
VT_File 5, "quiet/closeup", VT_Png$(320, 240, 1)
CAN_EnterRoom vtG, 1, 0
VT_Run "", 3
VT_Assert canHasClose And canClose = 0 And canSpot = CAN_SPOT_STAGE And vtLog = "", "a venue with the files has a close-up, and opens in its room"
VT_Assert canCloseMouth(1) < -1 And canLogoImg < -1 And canHeadImg < -1 And venLampN = 3 And canBeam(3) < -1, "  with its logo, mouth, patrons and lights"
MUS_SetCue "cantina"
musCuePos = 123456
vtPos = musCuePos : vtBeat = canBeat : vtN = canSaid(CAN_SAY_LEADER)
VT_Run "ENTER", 2
VT_Assert canClose And canSayKey = "" And canPhase = CAN_ROOM, "ENTER at the stage opens it; the room's line stops"
VT_Assert VT_Px~&(backBuffer, 300, 20) <> _RGB32(100, 50, 200), "the logo is up, over a dimmed stage"
VT_Run "", CAN_SPLASH - 2
VT_Assert canSayKey = "", "  and he waits for it"
VT_Assert CAN_MouthNow%(1, canCloseMouthN(1)) = NAR_IDLE, "  with his mouth at rest"
VT_Run "", 1
VT_Assert canSaid(CAN_SAY_LEADER) = vtN + 1 And canSayKey <> "", "the logo gone, he says his next line: " + CAN_SayText$
vtMoved = 0 : vtI = 0
Do While SPK_IsPlaying% And vtI < 3000
    vtI = vtI + 1
    SPK_Tick
    VT_Run "", 1
    If CAN_MouthNow%(1, canCloseMouthN(1)) <> NAR_IDLE Then vtMoved = vtMoved + 1
Loop
VT_Assert vtMoved > 20 And vtI < 3000, "his mouth moves with it (" + LTrim$(Str$(vtMoved)) + " of" + Str$(vtI) + " frames)"
venLampN = 0   ' their light changes the colours under it
VT_Run "", 1
venLampN = 3
VT_Assert CAN_MouthNow%(1, canCloseMouthN(1)) = NAR_IDLE And VT_Px~&(backBuffer, venSpk(1, 1) + 6, venSpk(1, 2) + 6) = VT_Px~&(canCloseMouth(1), 6, 6), "after it the resting mouth is drawn at its place"
vtBeat = canBeat
VT_Run "LEFT", 2
VT_Run "RIGHT", 2
VT_Assert canClose And canSpot = CAN_SPOT_STAGE, "LEFT and RIGHT do nothing there"
VT_Run "ESC", 5
VT_Assert canClose = 0 And canPhase = CAN_ROOM And canSpot = CAN_SPOT_STAGE And pauseShown = 0 And escConfirm = 0 And gameState = GS_CANTINA, "ESC goes back to the room, at the stage, and opens no menu"
VT_Assert Abs(canBeat - vtBeat - 9 * 2 / 60) < 0.0001, "  the band keeps its place in the song"
VT_Run "ENTER", 2
VT_Run "PAD_B", 5
VT_Assert canClose = 0 And canPhase = CAN_ROOM And gameState = GS_CANTINA, "pad B goes back too, while the logo is up, and only to the room"
VT_Assert musCuePos = vtPos And musCueN$(musCurCue) = "cantina" And musBarCue = -1, "the song was never restarted or changed"
VT_Run "ENTER", 2
VT_Run "ENTER", 2
VT_Assert canClose And canSayKey <> "" And canCloseT > CAN_SPLASH, "ENTER at the logo goes to his line"
vtN = 0
Do While canClose And vtN < 50
    vtN = vtN + 1
    vtHome = canSayKey : vtOk = CAN_LastLine%
    VT_Run "ENTER", 2
    If canClose Then If canSayKey = vtHome Or vtOk Then VT_Assert 0, "ENTER says the next line"
Loop
VT_Assert vtN > 1 And vtN < 50 And vtOk And canClose = 0 And canSpot = CAN_SPOT_STAGE, "ENTER goes through his lines (" + LTrim$(Str$(vtN)) + "), and after the last goes back"
VT_Run "ESC", 2
VT_Assert escConfirm = 1, "in the room ESC opens the menu as before"
VT_Run "ESC", 2
VT_Run "PAD_B", 2
VT_Assert canArtVenue = "" And canHasClose = 0 And canCloseImg = 0 And canLogoImg = 0 And canHeadImg = 0 And canCloseMouth(1) = 0 And canBeam(1) = 0, "leaving the cantina frees its pictures"

vtLow = 99 : vtHigh = 0 : vtStep = 0 : vtSum = 0
For vtI = 0 To 239
    vtN = CAN_BeamStep%(1, vtI / 30)
    If vtI > 0 And Abs(vtN - vtMoved) > vtStep Then vtStep = Abs(vtN - vtMoved)
    vtMoved = vtN
    If vtN < vtLow Then vtLow = vtN
    If vtN > vtHigh Then vtHigh = vtN
    If Abs(vtN + CAN_BeamStep%(2, vtI / 30) - CAN_BEAM_STEPS + 1) > vtSum Then vtSum = Abs(vtN + CAN_BeamStep%(2, vtI / 30) - CAN_BEAM_STEPS + 1)
Next vtI
VT_Assert vtLow = 0 And vtHigh = CAN_BEAM_STEPS - 1 And vtStep = 1, "a light swells and fades through every step, one a frame at most"
VT_Assert vtSum <= 1, "and two neighbours together stay as bright"

CAN_EnterRoom vtG, 2, 0
VT_Run "", 3
VT_Assert canArtVenue = "moonbar" And canHasClose = 0 And venLampN = 0 And venSpk(1, 3) = 0, "a venue without a picture has no close-up, and none of the default's settings for it"
vtHome = canSayKey
VT_Run "ENTER", 2
VT_Assert canClose = 0 And canSayKey <> vtHome And canSayKey <> "", "  ENTER at its stage says the singer's next line, in the room"
CAN_EnterRoom vtG, 3, 0
VT_Run "", 3
VT_Assert canHasClose And canCloseMouth(1) = 0 And canLogoImg = 0, "one with the picture alone, and no singer, has one"
VT_Run "ENTER", 3
VT_Assert canClose And canSayKey = "" And CAN_LastLine%, "  it opens, with nobody to speak"
VT_Assert VT_Px~&(backBuffer, 300, 20) = _RGB32(100, 50, 200), "  and no logo"
VT_Run "ENTER", 2
VT_Assert canClose = 0, "  and ENTER goes back"
VT_File 1, "oilspell/closeup", VT_Png$(300, 240, 1)
CAN_EnterRoom vtG, 1, 0
VT_Run "", 3
VT_Assert canHasClose = 0 And canLogoImg = 0 And InStr(vtLog, "oilspell/closeup.png is 300x240, not 320x240") > 0, "a picture of the wrong size: a warning, and no close-up"
VT_File 1, "oilspell/closeup", "not a picture"
vtLog = ""
CAN_LoadArt
VT_Assert canHasClose = 0 And InStr(vtLog, "closeup.png is not a readable image") > 0, "so does one that is no picture"
VT_File 1, "oilspell/closeup", VT_Png$(320, 240, 1)
VT_File 2, "oilspell/closeuplogo", VT_Png$(330, 50, 1)
VT_File 3, "oilspell/closeupmouth1", VT_Png$(60, 20, 3)
VT_File 4, "oilspell/closeuppatrons", VT_Png$(32, 24, 1)
vtLog = ""
CAN_LoadArt
VT_Assert canHasClose And canLogoImg = 0 And canHeadImg = 0 And canCloseMouthN(1) = NAR_MIN_CELLS And _Height(canCloseMouth(1)) = venSpk(1, 3), "a logo, mouth or patrons that don't fit are left out, the mouth for the built-in ones"
VT_Assert InStr(vtLog, "closeuplogo.png is 330x50") > 0 And InStr(vtLog, "closeupmouth1.png is 20 px tall") > 0 And InStr(vtLog, "closeuppatrons.png is 32x24") > 0, "  each with a warning"
VT_Run "ENTER", 3
VT_Assert canClose And canSayKey <> "", "  and with no logo he speaks at once"
vtLog = ""
VT_Assert VEN_Load%("[planets]" + Chr$(10) + "default=odd" + Chr$(10) + "[odd]" + Chr$(10) + "closeup_light1=10,90,10,40,20,1,2,3" + Chr$(10) + "closeup_light2=10,20,10,140,20,1,999,3" + Chr$(10) + "closeup_patron1=300,200,99,99") <> 0, "odd settings load"
CAN_FreeArt
VEN_Use "odd"
VT_Assert venLampN = 1 And venLamp(1, 7) = 255 And InStr(vtLog, "closeup_light1") > 0, "a light upside down is left out, a colour out of range is put in it"
VT_Assert venHead(1, 3) = 20 And venHead(1, 4) = 40, "a patron stays on the picture"

' two who take turns, each with a mouth and a voice of his own
VT_NoFiles
vtOk = VT_Load%("[planets]|planet2=duo|[duo]|closeup_speaker1=100,60,12,ONE,stan|closeup_speaker2=200,60,16,TWO,sansan|closeup_says=1,2|customer_voice=oilspell")
VT_File 1, "duo/closeup", VT_Png$(320, 240, 1)
VT_File 2, "duo/closeupmouth1", VT_Png$(60, 12, 5)
VT_File 3, "duo/closeupmouth2", VT_Png$(112, 16, 7)
CAN_EnterRoom vtG, 2, 0
VT_Run "", 3
VT_Assert vtLog = "" And canCloseMouthN(1) = 5 And canCloseMouthN(2) = 7 And canCloseMouth(3) = 0, "two speakers, each with a strip and a size of his own"
VT_Run "ENTER", 2
For vtN = 2 To 5
    vtWho = 2 - (vtN And 1)
    VT_Assert canSaid(CAN_SAY_LEADER) = vtN And CAN_Speaker% = vtWho And VEN_SpeakerName$(CAN_Speaker%) = GIG_Part$("ONE,TWO", ",", vtWho), "line" + Str$(vtN) + " is " + VEN_SpeakerName$(CAN_Speaker%) + "'s"
    VT_Assert spkVoiceShift <> 0 And spkVoiceShift = spkVoiceSemi(SPK_VoiceIdx%(GIG_Part$("stan,sansan", ",", vtWho))), "  in his own voice"
    vtMoved = 0 : vtSum = 0 : vtI = 0
    Do While SPK_IsPlaying% And vtI < 3000
        vtI = vtI + 1
        SPK_Tick
        If CAN_MouthNow%(vtWho, canCloseMouthN(vtWho)) <> NAR_IDLE Then vtMoved = vtMoved + 1
        If CAN_MouthNow%(3 - vtWho, canCloseMouthN(3 - vtWho)) <> NAR_IDLE Then vtSum = vtSum + 1
    Loop
    VT_Assert vtMoved > 20 And vtSum = 0 And vtI < 3000, "  his mouth moves and the other rests"
    VT_Run "ENTER", 2
Next vtN
VT_Assert VT_Px~&(backBuffer, 206, 68) = VT_Px~&(canCloseMouth(2), CAN_MouthNow%(2, 7) * 16 + 6, 8), "each mouth is drawn at its place"
VT_Assert VEN_Speaker%(1) = 1 And VEN_Speaker%(2) = 2 And VEN_Speaker%(9) = 1, "the list of who speaks goes round again"
VT_Assert VEN_SpeakerVoice$(0) = "oilspell" And VEN_SpeakerVoice$(VEN_SPEAKERS + 1) = "", "a customer can have a voice too; the cook has none of his own"
CAN_Say CAN_SAY_COOK : CAN_Speak
VT_Assert spkPhoneCount > 0 And spkVoiceShift = 0, "  so he speaks in the default voice"
SPK_Say "" : CAN_Hush
VEN_Use "oilspell"
VT_Assert VEN_Speaker%(2) = 1 And VEN_SpeakerName$(1) = VEN_Key$("singer_name"), "with no list every line is the singer's, under his name"

Print "--- what the shipped bands say ---"
VT_Assert VEN_Load%(_Embedded$("CFGVENUES")) <> 0, "the shipped venues"
For vtI = 1 To GIG_Parts%(VEN_List$, ",")
    VEN_Use GIG_Part$(VEN_List$, ",", vtI)
    vtOk = -1 : vtN = 0 : canSaid(CAN_SAY_LEADER) = 0
    Do
        CAN_Say CAN_SAY_LEADER
        If (canSaid(CAN_SAY_LEADER) = 1 And vtN > 0) Or vtN > 50 Then Exit Do
        vtN = vtN + 1
        vtLog = ""
        CAN_Speak
        If Len(CAN_SayRow$(1)) < 1 Or Len(CAN_SayRow$(1)) > 37 Or Len(CAN_SayRow$(2)) > 37 Or CAN_SayRow$(3) <> "" Or InStr(CAN_SayText$, "{") > 0 Then vtOk = 0 : Print "      bad line: " + CAN_SayText$
        If spkSpelled <> "" Or vtLog <> "" Then vtOk = 0 : Print "      spelled out: " + spkSpelled + " " + vtLog
        If vtN = 1 And InStr(CAN_SayText$, GTEXT_Var$(VEN_Key$("band"))) > 0 Then vtOk = 0 : Print "      the room names the band"
        If Len(VEN_SpeakerName$(CAN_Speaker%)) > 15 Or SPK_VoiceIdx%(VEN_SpeakerVoice$(CAN_Speaker%)) < 0 Then vtOk = 0 : Print "      bad name or voice of speaker" + Str$(CAN_Speaker%)
    Loop
    VT_Assert vtOk And vtN > 1 And vtN < 50, "[" + venId + "]" + Str$(vtN) + " lines of one or two rows of 37, every word in the dictionary, each in a voice of speech.ini"
    VT_Assert VEN_OwnKey$("closeup_says") = "" Or GIG_Parts%(VEN_OwnKey$("closeup_says"), ",") = vtN, "  and closeup_says names a speaker for each"
Next vtI
SPK_Say "THE SOUP AND THE PADS"
vtN = spkPhoneCount
SPK_Say "THE SOUP & THE PADS"
VT_Assert spkPhoneCount = vtN And spkSpelled = "", "an & is spoken as AND"
SPK_Say "" : CAN_Hush

Print "--- the bar's close-up ---"
VT_NoFiles
vtOk = VT_Load%("[planets]|planet2=moonbar|[moonbar]|sign=OPEN MIC")
VT_File 1, "oilspell/closeup", VT_Png$(320, 240, 1)
VT_File 2, "bar/closeup", VT_Png$(320, 240, 1)
VT_File 3, "bar/closeupmouth1", VT_Png$(336, 48, 7)
VT_File 4, "bar/closeupeyes", VT_Png$(48, 48, 3)
CAN_EnterRoom vtG, 1, 0
VT_Run "", 3
VT_Assert canHasBar And canHasClose And vtLog = "" And VEN_Key$("sign") = "LIVE MUSIC!", "the bar has one of its own beside the stage's " + vtLog
VT_Assert VEN_Exists%(VEN_BAR_SIDE) = 0 And InStr(" " + VEN_List$, " " + VEN_BAR_SIDE) = 0, "it is no venue"
VT_Run "RIGHT", 2
VT_Run "ENTER", 3
VT_Assert canClose And canCloseArt = VEN_BAR_SIDE And canSayKey = "cantina_cook1" And CAN_SayText$ = "WELCOME. YOU ARE NEW HERE.", "ENTER at the bar opens it, and he greets"
VT_Assert canEyeImg < -1 And venEyeN = 3 And canSignImg < -1 And canCloseMouthN(1) = 7 And canLogoImg = 0, "  with his eyes, mouth and sign"
VT_Assert CAN_Speaker% = VEN_SPEAKERS + 1, "the line is his, not the singer's"
vtMoved = 0 : vtSum = 0 : vtI = 0
Do While SPK_IsPlaying% And vtI < 3000
    vtI = vtI + 1
    SPK_Tick
    VT_Run "", 1
    If CAN_MouthNow%(CAN_Speaker%, 7) <> NAR_IDLE Then vtMoved = vtMoved + 1
    If CAN_MouthNow%(1, 7) <> NAR_IDLE Then vtSum = vtSum + 1
Loop
VT_Assert vtMoved > 20 And vtSum = 0 And vtI < 3000, "  his mouth moves with it, the singer's would not"
VT_Run "ENTER", 2
VT_Assert canClose And canList And canListSel = 0, "ENTER asks for work: the list, over the picture"
VT_Run "PAD_B", 2
VT_Assert canClose And canList = 0 And gameState = GS_CANTINA, "pad B closes the list and stays with him"
VT_Run "ENTER", 2
VT_Run "ESC", 2
VT_Assert canClose And canList = 0 And escConfirm = 0, "so does ESC, and opens no menu"
VT_Run "ENTER", 2 : VT_Run "UP", 2 : VT_Run "ENTER", 2
VT_Assert canClose And canList = 0 And canPhase = CAN_ROOM, "so does NOT NOW"
VT_Run "ENTER", 2 : VT_Run "DOWN", 2 : VT_Run "DOWN", 2 : VT_Run "ENTER", 2
VT_Assert canClose And canList = 0 And canSayKey = "cantina_cook2" And CAN_SayRow$(1) <> "" And CAN_SayRow$(2) <> "", "JUST TALK: his next line, on two rows"
VT_Run "PAD_B", 2
VT_Assert canClose = 0 And canPhase = CAN_ROOM And canSpot = CAN_SPOT_BAR And canSayKey = "cantina_cook2", "pad B goes back to the room, at the bar"
VT_Run "ENTER", 3
VT_Assert canClose And canSayKey = "cantina_cook1", "the next time he greets again"
VT_Run "PAD_B", 2 : VT_Run "LEFT", 2 : VT_Run "ENTER", 3
VT_Assert canClose And canCloseArt = "oilspell" And canSignImg = 0 And canEyeImg = 0, "the stage still opens the band's"
VT_Run "PAD_B", 2 : VT_Run "RIGHT", 2 : VT_Run "ENTER", 3 : VT_Run "ENTER", 2 : VT_Run "ENTER", 2
VT_Assert canPhase = CAN_JOB And canClose = 0 And canGig = 1, "a job from the list starts the shift"
CAN_ToRoom CAN_SAY_BACK
VT_Run "", 2
VT_Assert canPhase = CAN_ROOM And canClose = 0, "  and after it comes the room"
CAN_SetDone 3
VT_Run "ENTER", 3
VT_Assert canClose And canSayKey = "cantina_cook1", "with no work left he still greets"
vtN = 0
Do While canClose And vtN < 50
    vtN = vtN + 1
    VT_Run "ENTER", 2
    If canList Then VT_Assert 0, "no list with nothing on it"
Loop
VT_Assert vtN > 3 And vtN < 50 And canSpot = CAN_SPOT_BAR, "ENTER goes through his lines, and after the last goes back"
CAN_EnterRoom vtG, 2, 0
VT_Run "", 3
VT_Assert canHasBar And canHasClose = 0 And VEN_Key$("sign") = "OPEN MIC", "a venue without a stage close-up has the same bar, and can have its own sign"

vtLow = 99 : vtHigh = 0 : vtStep = 0 : vtSum = 0 : vtMoved = CAN_SignStep%(0)
For vtI = 0 To 6799
    vtN = CAN_SignStep%(vtI)
    If Abs(vtN - vtMoved) > vtStep Then vtStep = Abs(vtN - vtMoved)
    vtMoved = vtN
    If vtN < vtLow Then vtLow = vtN
    If vtN > vtHigh Then vtHigh = vtN
    If vtN > CAN_SIGN_STEPS \ 2 Then vtSum = vtSum + 1
Next vtI
VT_Assert vtLow = 0 And vtHigh = CAN_SIGN_STEPS - 1 And vtStep <= 2, "the sign fades slowly, two steps of" + Str$(CAN_SIGN_STEPS) + " a frame at most:" + Str$(vtStep)
VT_Assert vtSum > 0 And vtSum < 200, "and is low for a moment a few times in two minutes:" + Str$(vtSum) + " frames"

Print "--- the painted kitchen ---"
Dim vtLine As String, vtRow As Integer, vtSeen As String
VT_NoFiles
vtOk = VT_Load%("[planets]|planet2=moonbar|[moonbar]|cue=title")
VT_File 1, "bar/kitchen", VT_Png$(320, 240, 1)
VT_File 2, "bar/kitchencook", VT_Png$(80, 109, 1)
VT_File 3, "bar/kitcheneyes", VT_Png$(48, 48, 3)
VT_File 4, "bar/kitchenmouth", VT_Png$(432, 48, 9)
VT_File 5, "bar/closeup", VT_Png$(320, 240, 1)
VT_File 6, "bar/closeupeyes", VT_Png$(48, 48, 3)
VT_File 7, "bar/closeupmouth1", VT_Png$(336, 48, 7)
CAN_Enter vtG, 2, 0
VT_Run "", 3
VT_Assert vtLog = "" And canPainted And ckImg < -1 And ckEyeImg < -1 And ckMouthImg < -1 And canCloseArt = VEN_BAR_SIDE, "every venue's kitchen is the bar's, with the cook in it " + vtLog
VT_Assert VT_Px~&(backBuffer, venKitX + 40, venKitY + 10) = _RGB32(100, 50, 200) And VT_Px~&(backBuffer, 160, 120) = _RGB32(100, 50, 200), "  drawn at its place"
VT_File 8, "moonbar/kitchen", VT_Png$(64, 64, 1)
CAN_LoadArt
VT_Assert InStr(vtLog, "moonbar/kitchen.png is 64x64") > 0 And canPainted = 0, "a venue can have its own; one that doesn't fit gives the built-in art"
VT_File 8, "", ""
VT_File 2, "bar/kitchencook", "not a picture"
vtLog = ""
CAN_LoadArt
VT_Run "", 2
VT_Assert InStr(vtLog, "kitchencook.png is not a readable image") > 0 And canPainted And ckImg = 0, "without his picture he is the small figure"
VT_File 2, "bar/kitchencook", VT_Png$(80, 109, 1)
CAN_FreeArt
VT_Assert ckImg = 0 And ckEyeImg = 0 And ckMouthImg = 0 And canPainted = 0, "leaving frees them"

Print "--- what the cook says in the shift ---"
For vtN = 1 To CK_GROUPS
    vtOk = -1
    For vtI = 1 To CAN_KitchenLines%(vtN)
        canSayKey = CAN_KitchenPrefix$(vtN) + LTrim$(Str$(vtI))
        For vtRow = 1 To 2
            If Len(CAN_SayRow$(vtRow)) > 22 Or (vtRow = 1 And CAN_SayRow$(1) = "") Then vtOk = 0 : Print "      too long: " + CAN_SayRow$(vtRow)
        Next vtRow
        If CAN_SayRow$(3) <> "" Then vtOk = 0
        SPK_Say CAN_SayText$
        If spkSpelled <> "" Then vtOk = 0 : Print "      spelled out: " + spkSpelled
    Next vtI
    VT_Assert vtOk And vtI > 3, CAN_KitchenPrefix$(vtN) + ":" + Str$(vtI - 1) + " lines of one or two rows of 22, every word in the dictionary"
Next vtN
canSayKey = "" : SPK_Say ""
For vtN = 1 To CK_GROUPS
    ckBag(vtN) = "" : ckWas(vtN) = 0 : vtOk = -1
    For vtStep = 1 To 3
        vtSeen = ","
        For vtI = 1 To CAN_KitchenLines%(vtN) + (vtStep > 1)
            vtHome = LTrim$(Str$(CAN_KitchenPick%(vtN)))
            If InStr(vtSeen, "," + vtHome + ",") > 0 Then vtOk = 0
            If vtI = 1 And vtHome = vtLine Then vtOk = 0
            vtSeen = vtSeen + vtHome + "," : vtLine = vtHome
        Next vtI
    Next vtStep
    VT_Assert vtOk, CAN_KitchenPrefix$(vtN) + ": none comes twice before all have come, nor twice in a row"
Next vtN
Dim vtRng As _Unsigned Long, vtFlow As _Unsigned Long
For vtI = 1 To CK_GROUPS : ckBag(vtI) = "" : ckWas(vtI) = 0 : Next vtI
vtLog = ""
RNG_Seed 7
vtRng = rngState(RNG_GAME) : vtFlow = rngState(RNG_FX)
VT_Shift 0
VT_Assert canPhase = CAN_SLIP And dishGood = 0 And vtSay(CK_PRAISE) = 0 And vtSay(CK_BROKEN) >= 3 And vtSay(CK_BROKEN) <= 9 And vtSay(CK_FASTER) = dishPaces - 1, "every plate broken:" + Str$(vtSay(CK_BROKEN)) + " remarks about" + Str$(dishBroken) + " plates, and one for each faster belt"
VT_Assert vtCut = 0 And vtNear = 0 And vtAgain = 0, "  seconds apart, none cut off but by a faster belt, none said twice"
VT_Assert vtMouth > 100, "  with a moving mouth:" + Str$(vtMouth) + " frames"
VT_Assert canSayKey = "" And musVoice = 1, "  and the payslip hides the last"
VT_Assert rngState(RNG_GAME) = vtRng And rngState(RNG_FX) = vtFlow, "  no gameplay stream moved"
vtSeen = vtSaid
For vtI = 1 To CK_GROUPS : ckBag(vtI) = "" : ckWas(vtI) = 0 : Next vtI
RNG_Seed 7
VT_Shift 0
VT_Assert vtSaid = vtSeen, "the same seed, the same words"
VT_Shift -1
VT_Assert dishBroken = 0 And vtSay(CK_BROKEN) = 0 And vtSay(CK_PRAISE) >= 3 And vtSay(CK_PRAISE) <= 5 And vtSay(CK_FASTER) = dishPaces - 1 And vtSay(CK_WATCH) <= 3, "every plate clean:" + Str$(vtSay(CK_PRAISE)) + " words of praise for" + Str$(dishGood) + " plates," + Str$(vtSay(CK_WATCH)) + " while nothing happens"
VT_Assert vtCut = 0 And vtSoon = 0, "  each after the sound of its plate, none cut off but by a faster belt"
CAN_FreeArt

Print "--- the music under a line ---"
CAN_EnterRoom vtG, 1, 0
VT_Run "", 3
VT_Assert musQuiet = 0, "it plays under the band's"
CAN_Say CAN_SAY_DONE
VT_Run "", 1
VT_Assert musQuiet = 0 And SPK_IsPlaying%, "and under the cook's after a shift"
CAN_Say CAN_SAY_DONE_LAST
VT_Run "", 1
VT_Assert musQuiet And SPK_IsPlaying% And CAN_SayRow$(2) <> "", "it is held for done_last_lines"
vtI = 0
Do While SPK_IsPlaying% And vtI < 3000
    vtI = vtI + 1
    SPK_Tick
    VT_Run "", 1
Loop
VT_Assert musQuiet = 0 And vtI < 3000 And canSayKey <> "", "until the line is said"
CAN_Say CAN_SAY_DONE_LAST
VT_Run "", 1
VT_Run "PAD_B", 2
VT_Assert musQuiet = 0, "or the cantina left"

vtOk = VT_Load%("[planets]|planet2=moonbar")
VT_NoFiles
VT_File 5, "bar/closeup", VT_Png$(320, 240, 1)
VT_File 6, "bar/closeupeyes", VT_Png$(48, 48, 3)
VT_File 1, "oilspell/closeup", VT_Png$(320, 240, 1)
VT_File 2, "oilspell/closeuplogo", VT_Png$(100, 50, 1)
VT_File 3, "oilspell/closeupmouth1", VT_Png$(60, 12, 5)
VT_File 4, "oilspell/closeuppatrons", VT_Png$(320, 240, 1)
vtGap = 0 : vtOk = -1
levelNum = 1
CAN_EnterFromDock 0
VT_Run "", 3 : VT_Run "ENTER", 4 : VT_Run "PAD_B", 2 : VT_Run "PAD_B", 2
vtWas = VT_Images&
For vtI = 1 To 60
    levelNum = (vtI Mod 3) + 1
    shiftPaidDock = 0
    MUS_SetCue "dock"
    If vtI Mod 2 Then CAN_EnterFromDock 0 Else CAN_EnterRoom vtG, levelNum, 0
    VT_Run "", 3
    VT_Run "ENTER", 4
    If canClose = 0 Then vtOk = 0
    If vtI Mod 5 <> 0 Then VT_Run "PAD_B", 2 : VT_Run "PAD_B", 2 Else CAN_FreeArt
Next vtI
CAN_FreeArt
VT_Assert vtOk And VT_Images& = vtWas, "60 visits to the close-up, half of them from docks: no picture is left behind"

_Dest _Console
Print ""
Print "=== " + LTrim$(Str$(vtPassed + vtFailed)) + " tests: " + LTrim$(Str$(vtPassed)) + " passed, " + LTrim$(Str$(vtFailed)) + " failed ==="
If vtFailed > 0 Then System 1
System 0
