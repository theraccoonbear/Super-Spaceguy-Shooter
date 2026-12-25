' launchlogic.bas -- the title's launch dialogs, input only (title.bas draws them)
'
' pick = LAUNCH_Input%(startHeld)   once per frame on the title (not while its console is up);
'                                   startHeld is P or pad Start down this frame. Returns
'                                   LAUNCH_ARCADE, LAUNCH_STORY_NEW or LAUNCH_STORY_CONTINUE when a
'                                   run should start, LAUNCH_NO when the dialogs were closed without
'                                   starting, else LAUNCH_NONE.
' Three layers (launchLayer), all up while launchOpen is set:
'   LAUNCH NOW?             ARCADE / STORY / NO; opens on the last mode launched (launchLast)
'   STORY                   CONTINUE / NEW STORY / BACK (launchHasStory); a won story
'                           (launchStoryDone) offers only NEW STORY / BACK. STORY with no story
'                           starts a new one at once.
'   ERASE STORY PROGRESS?   NO / YES, opened by NEW STORY over an existing story; opens on NO
' The caller sets launchHasStory, launchStoryDone and launchLast (storylogic.bas) before each call.
' The first start press opens LAUNCH NOW?; a later start press, ENTER or pad A takes the highlighted
' row. ESC or pad B step back one layer (closing LAUNCH NOW?), as do NO and BACK. Only an edge counts
' (pWas), so the press that opened it, or a key held through it, never confirms. Pad Start also sets
' ESC, which therefore doesn't step back while Start is down.
' uiSfx: move on open and cursor moves, confirm on a pick, back on stepping back.
' Local variable prefix: ll*

Const LAUNCH_NONE           = 0
Const LAUNCH_ARCADE         = 1
Const LAUNCH_NO             = 2
Const LAUNCH_STORY_NEW      = 3
Const LAUNCH_STORY_CONTINUE = 4

Const LAUNCH_LAYER_MODE  = 0
Const LAUNCH_LAYER_STORY = 1
Const LAUNCH_LAYER_ERASE = 2

Const LAUNCH_ROW_ARCADE = 0   ' LAUNCH NOW?
Const LAUNCH_ROW_STORY  = 1
Const LAUNCH_ROW_NO     = 2
Const LAUNCH_ROWS       = 3

Const LAUNCH_SROW_CONTINUE = 1   ' STORY row kinds (LAUNCH_StoryRowKind%)
Const LAUNCH_SROW_NEW      = 2
Const LAUNCH_SROW_BACK     = 3

Const LAUNCH_EROW_NO  = 0       ' ERASE STORY PROGRESS?
Const LAUNCH_EROW_YES = 1

Dim Shared launchOpen As Integer, launchSel As Integer, launchLayer As Integer
Dim Shared launchHasStory As Integer, launchStoryDone As Integer, launchLast As Integer

' Rows in the STORY layer: CONTINUE / NEW STORY / BACK, or NEW STORY / BACK once the story is won.
Function LAUNCH_StoryRows% ()
    If launchStoryDone Then LAUNCH_StoryRows% = 2 Else LAUNCH_StoryRows% = 3
End Function

Function LAUNCH_StoryRowKind% (llsRow As Integer)
    Dim llsK As Integer
    llsK = llsRow + 1
    If launchStoryDone Then llsK = llsK + 1
    LAUNCH_StoryRowKind% = llsK
End Function

Function LAUNCH_StoryRowOf% (llsoKind As Integer)
    Dim llsoR As Integer
    llsoR = llsoKind - 1
    If launchStoryDone Then llsoR = llsoR - 1
    If llsoR < 0 Then llsoR = 0
    LAUNCH_StoryRowOf% = llsoR
End Function

Function LAUNCH_Input% (llHeld As Integer)
    Dim llEdge As Integer, llPick As Integer, llBack As Integer, llRow As Integer
    LAUNCH_Input% = LAUNCH_NONE
    llEdge = (llHeld <> 0) And (pWas = 0)
    pWas = llHeld
    If launchOpen = 0 Then
        If llEdge Then
            launchOpen = -1 : launchLayer = LAUNCH_LAYER_MODE : uiSfx = SND_UI_MOVE
            If launchLast = MODE_STORY Then launchSel = LAUNCH_ROW_STORY Else launchSel = LAUNCH_ROW_ARCADE
        End If
        Exit Function
    End If
    llBack = KEY_Pressed%(E3D_KEY_PAD_B)
    If KEY_Pressed%(E3D_KEY_ESCAPE) And held(E3D_KEY_PAD_START) = 0 Then llBack = -1
    Select Case launchLayer
        Case LAUNCH_LAYER_STORY
            llPick = MENU_Input%(launchSel, LAUNCH_StoryRows%)
            If llEdge Then llPick = launchSel
            If llPick >= 0 Then
                Select Case LAUNCH_StoryRowKind%(llPick)
                    Case LAUNCH_SROW_CONTINUE
                        launchOpen = 0 : LAUNCH_Input% = LAUNCH_STORY_CONTINUE : uiSfx = SND_UI_OK
                    Case LAUNCH_SROW_NEW
                        launchLayer = LAUNCH_LAYER_ERASE : launchSel = LAUNCH_EROW_NO : uiSfx = SND_UI_OK
                    Case Else
                        llBack = -1
                End Select
            End If
            If llBack And launchLayer = LAUNCH_LAYER_STORY And launchOpen Then
                launchLayer = LAUNCH_LAYER_MODE : launchSel = LAUNCH_ROW_STORY : uiSfx = SND_UI_BACK
            End If
        Case LAUNCH_LAYER_ERASE
            llPick = MENU_Input%(launchSel, 2)
            If llEdge Then llPick = launchSel
            If llPick = LAUNCH_EROW_YES Then
                launchOpen = 0 : LAUNCH_Input% = LAUNCH_STORY_NEW : uiSfx = SND_UI_OK
            ElseIf llPick = LAUNCH_EROW_NO Or llBack Then
                launchLayer = LAUNCH_LAYER_STORY : launchSel = LAUNCH_StoryRowOf%(LAUNCH_SROW_NEW) : uiSfx = SND_UI_BACK
            End If
        Case Else
            llPick = MENU_Input%(launchSel, LAUNCH_ROWS)
            If llEdge Then llPick = launchSel
            llRow = llPick
            If llBack Then llRow = LAUNCH_ROW_NO
            Select Case llRow
                Case LAUNCH_ROW_ARCADE
                    launchOpen = 0 : LAUNCH_Input% = LAUNCH_ARCADE : uiSfx = SND_UI_OK
                Case LAUNCH_ROW_STORY
                    uiSfx = SND_UI_OK
                    If launchHasStory Then
                        launchLayer = LAUNCH_LAYER_STORY : launchSel = 0
                    Else
                        launchOpen = 0 : LAUNCH_Input% = LAUNCH_STORY_NEW
                    End If
                Case LAUNCH_ROW_NO
                    launchOpen = 0 : LAUNCH_Input% = LAUNCH_NO : uiSfx = SND_UI_BACK
            End Select
    End Select
End Function
