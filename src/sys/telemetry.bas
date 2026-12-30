' telemetry.bas — gameplay event logger
'
' Buffers one CSV row per game event (telemCsvBuf) and appends it to sss_telemetry.csv in telemCsvDir at
' each planet arrival and dock (#539), at session end (#284) and at the mid-session flushes (#561).
' telemOn (DIM SHARED in sss.bas) gates all writes; on by default, off only with --no-telem (CLI_TelemDecision%).
' Rows go into the network batch only once the player has consented (telemConsent), so a --scene
' run on an install that never showed the data notice keeps its rows in the local CSV.
'
' Format: time,session,event,data
' time    = seconds since midnight (INT(Timer))
' session = YYYYMMDDHHMMSS startup timestamp
' data    = pipe-separated key=value pairs
'
' Local variable prefix: tl*

Const TELEM_MAX_ROWS = 1000   ' the Worker rejects a batch over 1000 rows
Const TELEM_MAX_BYTES = 100000 ' under the 128 KB POST body cap in curl_qb64.h

' Per-leg counters (#387): a leg runs from the run start or a dock to the next planet arrival.
' The Note subs are called from player.bas, abilities.bas and the dock; everything is counted in frames
' and events, never wall time, so a scripted run agrees at any speed.
Dim Shared telemLegFireF As Long, telemLegStarveF As Long, telemLegStarveN As Long, telemLegStarving As Integer
Dim Shared telemLegShots0 As Long, telemLegHits0 As Long
Dim Shared telemLegRollN As Long, telemLegRollLock As Long, telemLegRollCool As Long
Dim Shared telemLegDodge As Long, telemLegDodgeLast As Long
Dim Shared telemLegNovaN As Long, telemLegNovaDry As Long, telemLegNovaKills As Long
Dim Shared telemLegRegen As Long, telemLegArmour As Long
Dim Shared telemCashedOut As Integer, telemCashedLeft As Long

' Per-phase fuel (#539): a phase is one PLAY task (combat, slingshot, boss, asteroid), and the
' approach beat that ends a combat before a slingshot is a phase of its own, lead. The burn sites
' (playing.bas, SLINGSHOT_Fuel) report each frame of flight through TELEM_PhaseFrame; the amount
' counts under god mode and past an empty tank, so it is the burn the fuel economy has to cover.
Dim Shared telemPhOpen As Integer, telemPhName As String, telemPhCh As Integer, telemPhSeq As Integer
Dim Shared telemPhFuel0 As Single, telemPhUsed As Single, telemPhFrames As Long, telemPhBoost As Long
Dim Shared telemPhKills0 As Long, telemPhLoops As Long, telemPhDives As Long, telemPhOutcome As String
Dim Shared telemPhLine As String  ' the last FUEL milestone line (tests read it)
' The fuel the dock quoted for the leg being flown: SUP_LegNeed! as the dock was left, or as the run started.
Dim Shared telemLegQuote As Single
' The boss fight being flown (#432): opened by TELEM_BossReached, counted each frame by boss.bas and
' player.bas, closed by TELEM_BossEnd (a kill, or the run ending in it) with one boss_end row.
Dim Shared telemBossOpen As Integer, telemBossFrames As Long, telemBossHits As Long, telemBossShield As Long
Dim Shared telemBossLanded As Long, telemBossCharges As Long, telemBossDodged As Long, telemBossChargeHits As Long
Dim Shared telemBossShips As Long

' System info (#550): SYS_Info$ (sysinfo.bas) at startup, logged as system_info after every
' session_start with the settings of the moment. Empty (a test that never sets it): no row.
Dim Shared telemSysInfo As String
' Build facts from the embedded .env (#555), set by TELEM_LoadCredentials: QBooster builds write
' BUILD_OS, BUILD_ARCH, BUILD_TARGET and BUILD_CC there; empty in a qb64pe build. SYS_Info$ reads them.
Dim Shared envBuildOs As String, envBuildArch As String, envBuildTarget As String, envBuildCc As String

' Frame time (#550), for tuning on slow machines: per frame the busy time (loop top to the frame
' limiter) and the gap between frame starts, in ms, aggregated over the session and logged as the
' perf row before session_end. Busy time goes into 1 ms buckets for the p95; the last holds 100+.
Const TELEM_PERF_BUCKETS = 100
Const TELEM_PERF_BUDGET = 16.667  ' ms: one frame at 60 a second
Const TELEM_PERF_LATE = 25        ' ms: a gap this long missed a 60 Hz tick
Dim Shared telemPerfN As Long, telemPerfBusySum As Double, telemPerfBusyMax As Single, telemPerfOver As Long
Dim Shared telemPerfGapN As Long, telemPerfGapSum As Double, telemPerfGapMax As Single, telemPerfLate As Long
Dim Shared telemPerfHist(0 To TELEM_PERF_BUCKETS) As Long
Dim Shared telemPerfPaced As Integer  ' sss.bas: -1 when _LIMIT 60 holds the frame rate (not a flat-out scripted run)
Dim Shared telemPerfTStart As Double, telemPerfTWorked As Double  ' Timer(0.001) at the frame's start and at its limiter

' Mid-session flushes (#561): a tab closed mid-level never reaches session end, so the pending rows
' go out (CSV and network) every TELEM_FLUSH_SECS of the session and at safe points: a phase start,
' planet arrival, a dock, a wave spawn TELEM_SAFE_SECS after the last flush, and the page being hidden.
' Mid-session POSTs keep a wall-clock gap and wait while the HTTP queue is busy (the rows stay in the
' batch), so they stay far under the Worker's 30 telemetry POSTs a minute per IP. The final flush at
' session end is not held back. Frames, not wall time, schedule the CSV, so scripted runs agree.
Const TELEM_FLUSH_SECS = 45      ' periodic flush, in seconds of the session (60 frames each)
Const TELEM_SAFE_SECS = 15       ' a wave spawn flushes once this long has passed since the last flush
Const TELEM_NET_GAP_SECS = 15    ' wall-clock seconds between two mid-session POSTs: 4 a minute at most
Const TELEM_HIDE_GAP_SECS = 3    ' a page-hide flush may post sooner than that, never twice in 3 s
Const TELEM_NET_BUSY_MAX = 3     ' no mid-session POST while this many requests are queued or in flight
' The browser runtime (QBooster) creates this file when the page is hidden or closing and deletes it
' when the page shows again; natively it never exists. Native builds check every TELEM_HIDE_CHECK_FRAMES frames;
' web builds (BUILD_OS web or a web-* BUILD_TARGET) check every frame, since a hidden page steps about once a second.
Const TELEM_HIDE_FILE$ = "/tmp/qbrt_hidden"
Const TELEM_HIDE_CHECK_FRAMES = 10
Dim Shared telemFlushFrames As Long   ' periodic flush period in frames; 0 means TELEM_FLUSH_SECS * 60, below 0 no mid-session flushes
Dim Shared telemFlushLast As Long     ' gameFrame of the last mid-session flush
Dim Shared telemNetLastT As Double    ' Timer at the last mid-session POST
Dim Shared telemNetPosted As Integer  ' -1 once a mid-session POST has gone out (telemNetLastT is valid)
Dim Shared telemNetBusy As Integer    ' HTTP requests queued or in flight, set each frame by TELEM_Tick
Dim Shared telemHideWas As Integer    ' the hide file was present at the last check

Function TELEM_NewUUID$
    Dim uuidStr As String
    Dim uuidByte As Integer
    Dim uuidI As Integer
    For uuidI = 1 To 16
        uuidByte = Int(RNG!(RNG_UNIQUE) * 256)
        If uuidI = 7 Then uuidByte = (uuidByte And &H0F) Or &H40  ' version 4
        If uuidI = 9 Then uuidByte = (uuidByte And &H3F) Or &H80  ' variant 10xx
        uuidStr = uuidStr + Right$("0" + Hex$(uuidByte), 2)
        Select Case uuidI
            Case 4, 6, 8, 10 : uuidStr = uuidStr + "-"
        End Select
    Next uuidI
    TELEM_NewUUID$ = LCase$(uuidStr)
End Function


Sub TELEM_LoadCredentials (tlcContent As String)
    Dim tlcPos As Long : tlcPos = 1
    Dim tlcNl As Long
    Dim tlcLine As String
    Dim tlcEq As Integer
    Do
        tlcNl = InStr(tlcPos, tlcContent, Chr$(10))
        If tlcNl = 0 Then tlcLine = Mid$(tlcContent, tlcPos) _
                       Else tlcLine = Mid$(tlcContent, tlcPos, tlcNl - tlcPos)
        tlcLine = RTrim$(LTrim$(tlcLine))
        If Right$(tlcLine, 1) = Chr$(13) Then tlcLine = Left$(tlcLine, Len(tlcLine) - 1)
        If Left$(tlcLine, 1) <> "#" And Len(tlcLine) > 0 Then
            tlcEq = InStr(tlcLine, "=")
            If tlcEq > 0 Then
                Select Case Left$(tlcLine, tlcEq - 1)
                    Case "DB_URL" : DB_URL = Mid$(tlcLine, tlcEq + 1)
                    Case "DB_KEY" : DB_KEY = Mid$(tlcLine, tlcEq + 1)
                    Case "BUILD_OS" : envBuildOs = Mid$(tlcLine, tlcEq + 1)
                    Case "BUILD_ARCH" : envBuildArch = Mid$(tlcLine, tlcEq + 1)
                    Case "BUILD_TARGET" : envBuildTarget = Mid$(tlcLine, tlcEq + 1)
                    Case "BUILD_CC" : envBuildCc = Mid$(tlcLine, tlcEq + 1)
                End Select
            End If
        End If
        If tlcNl = 0 Then Exit Do
        tlcPos = tlcNl + 1
    Loop
End Sub

Sub TELEM_Init()
    If telemOn = 0 Then Exit Sub
    If Len(DB_URL) > 0 Then
        DBG_Print "TELEM: HTTP telemetry enabled"
    Else
        DBG_Print "TELEM: HTTP telemetry local only (no DB_URL configured)"
    End If
End Sub

' Write the buffered CSV rows (header first when the file is new) in one open/close. Called
' at session end, on a --frames exit and at every mid-session flush (TELEM_FlushPoint, #561).
Sub TELEM_FlushCsv
    Dim tlF As Integer, tlNew As Integer, tlPath As String
    If Len(telemCsvBuf) = 0 Then Exit Sub
    If Len(telemCsvDir) = 0 Then telemCsvBuf = "" : Exit Sub
    tlPath = telemCsvDir + "/sss_telemetry.csv"
    tlNew = (_FileExists(tlPath) = 0)
    tlF = FreeFile
    Open tlPath For Append As #tlF
    If tlNew Then Print #tlF, "time,session,event,data"
    Print #tlF, telemCsvBuf;
    Close #tlF
    telemCsvBuf = ""
End Sub

Sub TELEM_Row(tlEvent As String, tlData As String)
    ' a tutorial run has no session, and a row with a blank session would still reach the CSV
    If tutorialRun Then Exit Sub
    If telemOn = 0 Then Exit Sub
    ' no row without a session id (#548): a path that never started one opens it here
    If Len(telemSession) = 0 Then TELEM_SessionOpen "lazy"
    If Len(telemCsvDir) > 0 Then
        telemCsvBuf = telemCsvBuf + LTrim$(Str$(Int(Timer))) + "," + telemSession + "," + tlEvent + "," + tlData + Chr$(10)
    End If
    ' accumulate for bulk HTTP POST; sent in chunks the Worker accepts
    If Len(DB_URL) > 0 And Len(telemSession) > 0 And telemConsent <> 0 Then
        Dim tlRowJson As String
        tlRowJson = JSON_Obj$(JSON_S$("session", telemSession) _
                 + "," + JSON_N$("ev_time", LTrim$(Str$(TELEM_Elapsed&(gameFrame, telemT0)))) _
                 + "," + JSON_S$("event", tlEvent) _
                 + "," + JSON_S$("player_id", telemPlayerID) _
                 + "," + JSON_S$("data", tlData))
        If Len(telemBatch) > 0 Then telemBatch = telemBatch + ","
        telemBatch = telemBatch + tlRowJson
        telemBatchRows = telemBatchRows + 1
        If telemBatchRows >= TELEM_MAX_ROWS Or Len(telemBatch) >= TELEM_MAX_BYTES Then TELEM_FlushBatch
    End If
End Sub

' Whole seconds from the session's first frame (tleF0) to tleNow, 60 frames to the second. Counted
' in frames, not wall time, so a scripted run reports the same figures at any speed.
Function TELEM_Elapsed& (tleNow As Long, tleF0 As Long)
    TELEM_Elapsed& = (tleNow - tleF0) \ 60
End Function

Function TELEM_N$ (tlnV As Long)
    TELEM_N$ = LTrim$(Str$(tlnV))
End Function

' Start a fresh leg: counters to zero, shots and hits measured from now.
Sub TELEM_LegReset
    telemLegFireF = 0 : telemLegStarveF = 0 : telemLegStarveN = 0 : telemLegStarving = 0
    telemLegShots0 = telemShotsFired : telemLegHits0 = telemShotsHit
    telemLegRollN = 0 : telemLegRollLock = 0 : telemLegRollCool = 0
    telemLegDodge = 0 : telemLegDodgeLast = -10
    telemLegNovaN = 0 : telemLegNovaDry = 0 : telemLegNovaKills = 0
    telemLegRegen = 0 : telemLegArmour = 0
End Sub

' One PLAYER_Fire frame: 0 fire not held, 1 held but the gun is cooling, 2 held and ready but
' the laser is below its cost (starved), 3 fired. A starved episode ends on release or a shot.
Sub TELEM_NoteFire (tlnfMode As Integer)
    If tlnfMode = 0 Then telemLegStarving = 0 : Exit Sub
    telemLegFireF = telemLegFireF + 1
    If tlnfMode = 2 Then
        telemLegStarveF = telemLegStarveF + 1
        If telemLegStarving = 0 Then telemLegStarveN = telemLegStarveN + 1 : telemLegStarving = -1
    ElseIf tlnfMode = 3 Then
        telemLegStarving = 0
    End If
End Sub

' A roll key press: rolled, else refused because the upgrade isn't owned or the roll is cooling.
Sub TELEM_NoteRoll (tlnrOk As Integer)
    If tlnrOk Then
        telemLegRollN = telemLegRollN + 1
    ElseIf rollCoolMax <= 0 Then
        telemLegRollLock = telemLegRollLock + 1
    Else
        telemLegRollCool = telemLegRollCool + 1
    End If
End Sub

' A nova key press: fired, else dry (charges spent) when the upgrade is owned.
Sub TELEM_NoteNova (tlnnOk As Integer)
    If tlnnOk Then
        telemLegNovaN = telemLegNovaN + 1
    ElseIf novaMax > 0 Then
        telemLegNovaDry = telemLegNovaDry + 1
    End If
End Sub

' A hit the roll let through. Spore and cut call every frame, so frames in a row are one dodge.
Sub TELEM_NoteDodge
    If gameFrame - telemLegDodgeLast > 1 Then telemLegDodge = telemLegDodge + 1
    telemLegDodgeLast = gameFrame
End Sub

Sub TELEM_NoteRegen (tlnrgN As Integer)
    If tlnrgN > 0 Then telemLegRegen = telemLegRegen + tlnrgN
End Sub

Sub TELEM_NoteArmour (tlnaN As Integer)
    If tlnaN > 0 Then telemLegArmour = telemLegArmour + tlnaN
End Sub

' The leg's counters as key=value fields, appended to stage_clear and session_end.
Function TELEM_Leg$
    Dim tlgHave As Long
    If rollCoolMax > 0 Then tlgHave = 1
    TELEM_Leg$ = "|fire_f=" + TELEM_N$(telemLegFireF) + "|starve_f=" + TELEM_N$(telemLegStarveF) _
        + "|starve_n=" + TELEM_N$(telemLegStarveN) _
        + "|lshots=" + TELEM_N$(telemShotsFired - telemLegShots0) + "|lhits=" + TELEM_N$(telemShotsHit - telemLegHits0) _
        + "|roll_have=" + TELEM_N$(tlgHave) + "|roll_n=" + TELEM_N$(telemLegRollN) _
        + "|roll_lock=" + TELEM_N$(telemLegRollLock) + "|roll_cool=" + TELEM_N$(telemLegRollCool) _
        + "|dodge=" + TELEM_N$(telemLegDodge) _
        + "|nova_max=" + TELEM_N$((novaMax)) + "|nova_n=" + TELEM_N$(telemLegNovaN) _
        + "|nova_dry=" + TELEM_N$(telemLegNovaDry) + "|nova_kills=" + TELEM_N$(telemLegNovaKills) _
        + "|regen=" + TELEM_N$(telemLegRegen) + "|armour_saved=" + TELEM_N$(telemLegArmour)
End Function

' The chapter and how far into its stage: kills made of the kills the stage needs.
Function TELEM_At$
    TELEM_At$ = "chapter=" + LTrim$(Str$(levelNum)) + "|stage_kills=" + LTrim$(Str$(stageKills)) _
              + "|stage_target=" + LTrim$(Str$(stageKillTarget))
End Function

' Queue the rows gathered so far as one POST; the Worker takes at most 1000 rows per batch and
' the HTTP layer 128 KB per body. Never blocks.
Sub TELEM_FlushBatch
    If Len(telemBatch) = 0 Then Exit Sub
    If Len(DB_URL) = 0 Or Len(DB_KEY) = 0 Then Exit Sub
    If telemConsent = 0 Then telemBatch = "" : telemBatchRows = 0 : Exit Sub
    DBG_Print "TELEM: POST batch " + LTrim$(Str$(telemBatchRows)) + " rows " + LTrim$(Str$(Len(telemBatch) + 2)) + " bytes"
    HTTP_Post DB_URL + "/sss_telemetry", DB_KEY, "[" + telemBatch + "]", "telem_batch"
    telemBatch = "" : telemBatchRows = 0
End Sub

' -1 when a periodic flush is due: tfdPeriod frames or more since the last one.
Function TELEM_FlushDue% (tfdNow As Long, tfdLast As Long, tfdPeriod As Long)
    TELEM_FlushDue% = ((tfdNow - tfdLast) >= tfdPeriod)
End Function

' -1 when a mid-session POST may go out: the HTTP queue has room (tnoBusy requests waiting or in
' flight) and tnoGap wall-clock seconds have passed since the last one (Timer wraps at midnight).
Function TELEM_NetOk% (tnoBusy As Integer, tnoNow As Double, tnoLast As Double, tnoPosted As Integer, tnoGap As Single)
    Dim tnoD As Double
    TELEM_NetOk% = 0
    If tnoBusy >= TELEM_NET_BUSY_MAX Then Exit Function
    If tnoPosted Then
        tnoD = tnoNow - tnoLast
        If tnoD < 0 Then tnoD = tnoD + 86400
        If tnoD < tnoGap Then Exit Function
    End If
    TELEM_NetOk% = -1
End Function

Function TELEM_HideEvery% (tlheOs As String, tlheTarget As String)
    If LCase$(tlheOs) = "web" Or LCase$(Left$(tlheTarget, 4)) = "web-" Then TELEM_HideEvery% = 1 Else TELEM_HideEvery% = TELEM_HIDE_CHECK_FRAMES
End Function

' One check of the hide file (tlhcNow: present now): -1 on its rising edge only, so a flush fires once
' when the page is hidden, not again while it stays hidden, and again after it has shown once more.
Function TELEM_HideCheck% (tlhcNow As Integer)
    TELEM_HideCheck% = (tlhcNow <> 0 And telemHideWas = 0)
    telemHideWas = (tlhcNow <> 0)
End Function

' A mid-session flush: the CSV always, the network batch when TELEM_NetOk% allows (otherwise the
' rows wait for the next flush). tfpGap is the wall-clock gap this kind of flush must keep.
Sub TELEM_FlushPoint (tfpGap As Single)
    Dim tfpNow As Double
    If telemOn = 0 Or tutorialRun Or telemFlushFrames < 0 Then Exit Sub
    telemFlushLast = gameFrame
    TELEM_FlushCsv
    If Len(telemBatch) = 0 Or Len(DB_URL) = 0 Or Len(DB_KEY) = 0 Or telemConsent = 0 Then Exit Sub
    tfpNow = Timer
    If TELEM_NetOk%(telemNetBusy, tfpNow, telemNetLastT, telemNetPosted, tfpGap) = 0 Then Exit Sub
    TELEM_FlushBatch
    telemNetLastT = tfpNow : telemNetPosted = -1
    telemNetBusy = telemNetBusy + 1
End Sub

' A wave spawned: a quiet moment to flush, if TELEM_SAFE_SECS have passed since the last flush.
Sub TELEM_SafePoint
    If Len(telemSession) = 0 Then Exit Sub
    If TELEM_FlushDue%(gameFrame, telemFlushLast, TELEM_SAFE_SECS * 60) Then TELEM_FlushPoint TELEM_NET_GAP_SECS
End Sub

' Once a frame from the main loop; ttBusy is the HTTP requests queued or in flight.
Sub TELEM_Tick (ttBusy As Integer)
    Dim ttPeriod As Long
    telemNetBusy = ttBusy
    If telemOn = 0 Then Exit Sub
    If gameFrame Mod TELEM_HideEvery%(envBuildOs, envBuildTarget) = 0 Then
        If TELEM_HideCheck%(_FileExists(TELEM_HIDE_FILE$)) And Len(telemSession) > 0 Then TELEM_FlushPoint TELEM_HIDE_GAP_SECS
    End If
    If Len(telemSession) = 0 Then Exit Sub
    ttPeriod = telemFlushFrames
    If ttPeriod = 0 Then ttPeriod = TELEM_FLUSH_SECS * 60
    If TELEM_FlushDue%(gameFrame, telemFlushLast, ttPeriod) Then TELEM_FlushPoint TELEM_NET_GAP_SECS
End Sub

' A run started from New Game.
Sub TELEM_SessionStart()
    TELEM_SessionBegin "new"
End Sub

' A run started by --scene (sss.bas): session_start names the scene (#548).
Sub TELEM_SceneStart()
    TELEM_SessionBegin "scene"
End Sub

Sub TELEM_SessionBegin (tlsbStart As String)
    If tutorialRun Then Exit Sub
    telemKills = 0 : telemBossReached = 0 : telemBossPhaseLog = 0 : telemDeathCause = ""
    telemBossOpen = 0
    telemShotsFired = 0 : telemShotsHit = 0 : telemEscapes = 0 : telemBatch = ""
    telemExitReason = "" : telemBatchRows = 0 : telemT0 = gameFrame : telemFlushLast = gameFrame
    telemCashedOut = 0 : telemCashedLeft = 0
    TELEM_PhaseReset
    telemLegQuote = 0
    TELEM_LegReset
    TELEM_SessionOpen tlsbStart
End Sub

' The id and the session_start row. start= says how it began: new, scene, or lazy (TELEM_Row
' found no session: a start path that forgot to begin one, or a row after the session ended).
Sub TELEM_SessionOpen (tlsoStart As String)
    Dim tlsoScene As String
    telemSession = Mid$(Date$, 7, 4) + Mid$(Date$, 1, 2) + Mid$(Date$, 4, 2) _
                  + Left$(Time$, 2) + Mid$(Time$, 4, 2) + Right$(Time$, 2)
    telemStart = tlsoStart
    If tlsoStart = "lazy" Then telemT0 = gameFrame
    If tlsoStart <> "new" Then tlsoScene = cliScene
    TELEM_Row "session_start", "player_id=" + telemPlayerID + "|version=" + VERSION$ + "|build=" + BUILD_KIND$ + "|nerf=" + LTrim$(Str$(settingNerf)) + "|difficulty=" + runDifficulty + "|flags=" + telemFlags + "|scene=" + tlsoScene + "|start=" + tlsoStart + "|mode=" + TELEM_ModeName$(runMode) + "|attempt=" + LTrim$(Str$(runAttempt)) + "|resumed_from=" + LTrim$(Str$(runResumedFrom)) + "|tv=9"
    TELEM_PerfReset
    If Len(telemSysInfo) > 0 Then TELEM_Row "system_info", telemSysInfo + "|" + TELEM_Settings$
End Sub


Sub TELEM_SetSystem (tlssInfo As String)
    telemSysInfo = tlssInfo
End Sub

' The settings at the session's start, for system_info: fullscreen, the volumes in percent, narration.
Function TELEM_Settings$
    TELEM_Settings$ = "fs=" + TELEM_N$(-(settingFullscreen <> 0)) _
        + "|vol_music=" + TELEM_N$(Int(volMusic * 100 + 0.5)) + "|vol_sfx=" + TELEM_N$(Int(volSfx * 100 + 0.5)) _
        + "|vol_speech=" + TELEM_N$(Int(volSpeech * 100 + 0.5)) _
        + "|narr=" + TELEM_N$(settingNarration) + "|narr_speed=" + TELEM_N$(settingNarrSpeed)
End Function

Sub TELEM_PerfReset
    Dim tlprI As Integer
    telemPerfN = 0 : telemPerfBusySum = 0 : telemPerfBusyMax = 0 : telemPerfOver = 0
    telemPerfGapN = 0 : telemPerfGapSum = 0 : telemPerfGapMax = 0 : telemPerfLate = 0
    For tlprI = 0 To TELEM_PERF_BUCKETS
        telemPerfHist(tlprI) = 0
    Next tlprI
End Sub

' One frame: tlpaBusy ms of work, tlpaGap ms since the previous frame started (< 0: not known).
Sub TELEM_PerfAdd (tlpaBusy As Single, tlpaGap As Single)
    Dim tlpaB As Long
    If tlpaBusy < 0 Then Exit Sub
    telemPerfN = telemPerfN + 1
    telemPerfBusySum = telemPerfBusySum + tlpaBusy
    If tlpaBusy > telemPerfBusyMax Then telemPerfBusyMax = tlpaBusy
    If tlpaBusy > TELEM_PERF_BUDGET Then telemPerfOver = telemPerfOver + 1
    tlpaB = Int(tlpaBusy)
    If tlpaB > TELEM_PERF_BUCKETS Then tlpaB = TELEM_PERF_BUCKETS
    telemPerfHist(tlpaB) = telemPerfHist(tlpaB) + 1
    If tlpaGap < 0 Then Exit Sub
    telemPerfGapN = telemPerfGapN + 1
    telemPerfGapSum = telemPerfGapSum + tlpaGap
    If tlpaGap > telemPerfGapMax Then telemPerfGapMax = tlpaGap
    If tlpaGap > TELEM_PERF_LATE Then telemPerfLate = telemPerfLate + 1
End Sub

' The 95th percentile of the busy time, as the upper edge of its 1 ms bucket (100 = 100 ms or more).
Function TELEM_PerfP95&
    Dim tlp9Need As Long, tlp9Acc As Long, tlp9I As Integer
    If telemPerfN = 0 Then Exit Function
    tlp9Need = -Int(-telemPerfN * 95 / 100)
    For tlp9I = 0 To TELEM_PERF_BUCKETS
        tlp9Acc = tlp9Acc + telemPerfHist(tlp9I)
        If tlp9Acc >= tlp9Need Then Exit For
    Next tlp9I
    If tlp9I >= TELEM_PERF_BUCKETS Then TELEM_PerfP95& = TELEM_PERF_BUCKETS Else TELEM_PerfP95& = tlp9I + 1
End Function

' The perf row's data: frames, fps (from the gaps), busy time average/p95/worst, frames over the
' 60 fps budget, the worst gap, gaps that missed a tick, and whether the frame limiter was on.
Function TELEM_Perf$
    Dim tlpfFps As Single, tlpfAvg As Single
    If telemPerfGapSum > 0 Then tlpfFps = telemPerfGapN * 1000 / telemPerfGapSum
    If telemPerfN > 0 Then tlpfAvg = telemPerfBusySum / telemPerfN
    TELEM_Perf$ = "frames=" + TELEM_N$(telemPerfN) + "|fps=" + TELEM_F1$(tlpfFps) _
        + "|busy_avg=" + TELEM_F1$(tlpfAvg) + "|busy_p95=" + TELEM_N$(TELEM_PerfP95&) _
        + "|busy_max=" + TELEM_F1$(telemPerfBusyMax) + "|over=" + TELEM_N$(telemPerfOver) _
        + "|gap_max=" + TELEM_F1$(telemPerfGapMax) + "|late=" + TELEM_N$(telemPerfLate) _
        + "|paced=" + TELEM_N$(-(telemPerfPaced <> 0))
End Function

' Ms from tlpmA to tlpmB, two Timer(0.001) readings; Timer wraps to 0 at midnight.
Function TELEM_PerfMs! (tlpmA As Double, tlpmB As Double)
    Dim tlpmD As Double : tlpmD = tlpmB - tlpmA
    If tlpmD < 0 Then tlpmD = tlpmD + 86400
    TELEM_PerfMs! = tlpmD * 1000
End Function

' The main loop's top: closes the previous frame (its busy time and the gap to this start) into
' the open session's stats. Two Timer reads a frame in all.
Sub TELEM_PerfFrameStart
    Dim tlpsNow As Double : tlpsNow = Timer(0.001)
    If telemPerfTStart > 0 And telemPerfTWorked > 0 And Len(telemSession) > 0 And telemOn <> 0 And tutorialRun = 0 Then
        TELEM_PerfAdd TELEM_PerfMs!(telemPerfTStart, telemPerfTWorked), TELEM_PerfMs!(telemPerfTStart, tlpsNow)
    End If
    telemPerfTStart = tlpsNow : telemPerfTWorked = 0
End Sub

' Just before the frame limiter: the frame's work is done.
Sub TELEM_PerfFrameWorked
    telemPerfTWorked = Timer(0.001)
End Sub
' A session nobody ended (a --scene run, a --frames cap, a lazy one) ends here as exit=<reason>
' when the process exits or a new run begins (#548).
Sub TELEM_EndOpen (tleoReason As String)
    If telemOn = 0 Or tutorialRun Or Len(telemSession) = 0 Then Exit Sub
    telemExitReason = tleoReason
    TELEM_SessionEnd
End Sub

Sub TELEM_EnemyKilled()
    telemKills = telemKills + 1
    TELEM_Row "enemy_killed", "score=" + LTrim$(Str$(score)) + "|kills=" + LTrim$(Str$(telemKills)) + "|wave=" + LTrim$(Str$(waveType)) + "|" + TELEM_At$
End Sub

' A kill made by the nova pulse: the same row, marked src=nova, and counted in the leg.
Sub TELEM_NovaKill()
    telemKills = telemKills + 1
    telemLegNovaKills = telemLegNovaKills + 1
    TELEM_Row "enemy_killed", "score=" + LTrim$(Str$(score)) + "|kills=" + LTrim$(Str$(telemKills)) + "|wave=" + LTrim$(Str$(waveType)) + "|" + TELEM_At$ + "|src=nova"
End Sub

Sub TELEM_PowerupCollected(tlpKind As String, tlpAmt As Single)
    TELEM_Row "powerup_collected", "kind=" + tlpKind + "|amount=" + LTrim$(Str$(Int(tlpAmt + 0.5))) _
            + "|score=" + LTrim$(Str$(score)) + "|shield=" + LTrim$(Str$(lives)) _
            + "|fuel=" + LTrim$(Str$(Int(fuelLevel))) + "|wave=" + LTrim$(Str$(waveType)) + "|" + TELEM_At$
End Sub

Sub TELEM_PowerupMissed(tlpmKind As String)
    TELEM_Row "powerup_missed", "kind=" + tlpmKind + "|wave=" + LTrim$(Str$(waveType)) + "|" + TELEM_At$
End Sub

Sub TELEM_EnemyEscaped()
    telemEscapes = telemEscapes + 1
    TELEM_Row "enemy_escaped", "score=" + LTrim$(Str$(score)) + "|wave=" + LTrim$(Str$(waveType)) _
            + "|escapes=" + LTrim$(Str$(telemEscapes)) + "|" + TELEM_At$
End Sub

Sub TELEM_FuelExhausted()
    Dim tlfePh As String
    tlfePh = "none"
    If telemPhOpen Then tlfePh = telemPhName
    TELEM_Row "fuel_exhausted", "score=" + LTrim$(Str$(score)) + "|shield=" + LTrim$(Str$(lives)) _
            + "|wave=" + LTrim$(Str$(waveType)) + "|" + TELEM_At$ _
            + "|phase=" + tlfePh + "|frames_into_phase=" + TELEM_N$(telemPhFrames) + "|boost_frames=" + TELEM_N$(telemPhBoost)
End Sub

' A fuel amount to one decimal place, never in E notation and with its leading zero (Str$ gives ".5").
Function TELEM_F1$ (tlf1V As Single)
    Dim tlf1T As Long, tlf1S As String
    If Abs(tlf1V) >= 200000000 Then tlf1T = 2000000000 Else tlf1T = Int(Abs(tlf1V) * 10 + 0.5)
    If tlf1V < 0 And tlf1T > 0 Then tlf1S = "-"
    TELEM_F1$ = tlf1S + TELEM_N$(tlf1T \ 10) + "." + TELEM_N$(tlf1T Mod 10)
End Function

' A phase starts (#539): a PLAY task (tlpsName its type=, tlpsSeq its sequence index), or the
' approach beat (lead). An open phase ends first. Nothing in a tutorial run.
Sub TELEM_PhaseStart (tlpsName As String, tlpsSeq As Integer)
    If telemPhOpen Then TELEM_PhaseEnd "next"
    If tutorialRun Then Exit Sub
    telemPhOpen = -1 : telemPhName = tlpsName : telemPhCh = levelNum : telemPhSeq = tlpsSeq
    telemPhFuel0 = fuelLevel : telemPhUsed = 0 : telemPhFrames = 0 : telemPhBoost = 0
    telemPhKills0 = telemKills : telemPhLoops = 0 : telemPhDives = 0 : telemPhOutcome = ""
    TELEM_FlushPoint TELEM_NET_GAP_SECS  ' a phase start is a safe point to send what is pending (#561)
End Sub

' One frame of flight in the phase: the fuel it burnt (0 when nothing burns, such as the slingshot's
' wormhole and dive) and whether the ship was manoeuvring (isManeuver; steering in the slingshot).
Sub TELEM_PhaseFrame (tlpfBurn As Single, tlpfBoost As Integer)
    If telemPhOpen = 0 Then Exit Sub
    telemPhUsed = telemPhUsed + tlpfBurn
    telemPhFrames = telemPhFrames + 1
    If tlpfBoost Then telemPhBoost = telemPhBoost + 1
End Sub

' A slingshot event: "dive" (the moon took the ship), "wormhole" (a loop back to the start) or
' "success". The last one is the phase's outcome.
Sub TELEM_PhaseNote (tlpnWhat As String)
    If telemPhOpen = 0 Then Exit Sub
    If tlpnWhat = "dive" Then telemPhDives = telemPhDives + 1
    If tlpnWhat = "wormhole" Then telemPhLoops = telemPhLoops + 1
    telemPhOutcome = tlpnWhat
End Sub

' The phase ends: a phase_end row and a FUEL milestone line. tlpeEnd is why: next (the sequence
' moved on), lead (the combat's approach beat began) or run_end (the run ended inside it).
Sub TELEM_PhaseEnd (tlpeEnd As String)
    Dim tlpeD As String, tlpeOut As String
    If telemPhOpen = 0 Then Exit Sub
    telemPhOpen = 0
    tlpeD = "chapter=" + TELEM_N$(telemPhCh) + "|phase=" + telemPhName + "|seq=" + TELEM_N$(telemPhSeq) _
          + "|end=" + tlpeEnd + "|fuel_start=" + TELEM_F1$(telemPhFuel0) + "|fuel_end=" + TELEM_F1$(fuelLevel) _
          + "|fuel_used=" + TELEM_F1$(telemPhUsed) + "|frames=" + TELEM_N$(telemPhFrames) _
          + "|boost_frames=" + TELEM_N$(telemPhBoost) + "|kills=" + TELEM_N$(telemKills - telemPhKills0)
    telemPhLine = LTrim$(Str$(gameFrame)) + " FUEL phase=" + telemPhName + " chapter=" + TELEM_N$(telemPhCh) _
                + " used=" + TELEM_F1$(telemPhUsed) + " frames=" + TELEM_N$(telemPhFrames) + " boost=" + TELEM_N$(telemPhBoost) _
                + " kills=" + TELEM_N$(telemKills - telemPhKills0)
    If telemPhName = "slingshot" Then
        tlpeOut = telemPhOutcome
        If tlpeOut = "" Then tlpeOut = "none"
        tlpeD = tlpeD + "|loops=" + TELEM_N$(telemPhLoops) + "|dives=" + TELEM_N$(telemPhDives) _
              + "|steer_frames=" + TELEM_N$(telemPhBoost) + "|outcome=" + tlpeOut
        telemPhLine = telemPhLine + " loops=" + TELEM_N$(telemPhLoops) + " dives=" + TELEM_N$(telemPhDives)
    End If
    TELEM_Row "phase_end", tlpeD
    DBG_MilestoneWrite telemPhLine
End Sub

' Forget an open phase without logging it (a new run or a scene jump starts clean).
Sub TELEM_PhaseReset
    telemPhOpen = 0 : telemPhFrames = 0 : telemPhBoost = 0 : telemPhName = ""
End Sub

Sub TELEM_SetQuote (tlsqNeed As Single)
    telemLegQuote = tlsqNeed
End Sub

Sub TELEM_PlayerDamaged()
    TELEM_Row "player_damaged", "cause=" + telemDeathCause + "|score=" + LTrim$(Str$(score)) _
            + "|shield=" + LTrim$(Str$(lives)) + "|fuel=" + LTrim$(Str$(Int(fuelLevel))) _
            + "|laser=" + LTrim$(Str$(Int(laserEnergy))) + "|" + TELEM_At$
End Sub

' A death in the run. boss= is 1 when it came during a boss fight (#432; it used to stay set for the
' rest of the run once a boss had been reached, which session_end's boss= still does).
Sub TELEM_PlayerDeath()
    Dim tlpdReady As Long, tlpdBoss As Long
    If rollCoolMax > 0 And rollCool <= 0 Then tlpdReady = 1
    If telemBossOpen Then tlpdBoss = 1
    TELEM_Row "player_death", "score=" + LTrim$(Str$(score)) + "|kills=" + LTrim$(Str$(telemKills)) _
            + "|wave=" + LTrim$(Str$(waveType)) + "|boss=" + TELEM_N$(tlpdBoss) _
            + "|cause=" + telemDeathCause + "|" + TELEM_At$ _
            + "|nova_left=" + TELEM_N$((novaCharges)) + "|roll_ready=" + TELEM_N$(tlpdReady)
End Sub

Sub TELEM_BossReached()
    telemBossReached = -1
    telemBossOpen = -1 : telemBossFrames = 0 : telemBossHits = 0 : telemBossShield = 0 : telemBossLanded = 0
    telemBossCharges = 0 : telemBossDodged = 0 : telemBossChargeHits = 0 : telemBossShips = 0
    TELEM_Row "boss_reached", "score=" + LTrim$(Str$(score)) + "|kills=" + LTrim$(Str$(telemKills)) + "|" + TELEM_At$
End Sub

' The boss fight's tallies (#432), each a no-op with no fight open: a frame of the fight, a hit on the
' ship (tlbdDmg shield, after armour) and a ship lost, a player shot that did damage, a charge
' started, one that hit and one dodged.
Sub TELEM_BossFrame
    If telemBossOpen Then telemBossFrames = telemBossFrames + 1
End Sub
Sub TELEM_BossDamage (tlbdDmg As Integer, tlbdLost As Integer)
    If telemBossOpen = 0 Then Exit Sub
    telemBossHits = telemBossHits + 1 : telemBossShield = telemBossShield + tlbdDmg
    If tlbdLost Then telemBossShips = telemBossShips + 1
End Sub
Sub TELEM_BossLanded
    If telemBossOpen Then telemBossLanded = telemBossLanded + 1
End Sub
Sub TELEM_BossCharge
    If telemBossOpen Then telemBossCharges = telemBossCharges + 1
End Sub
Sub TELEM_BossChargeHit
    If telemBossOpen Then telemBossChargeHits = telemBossChargeHits + 1
End Sub
Sub TELEM_BossChargeDodged
    If telemBossOpen Then telemBossDodged = telemBossDodged + 1
End Sub

' The fight ends (#432): kill (the boss beaten), death (the run's last ship lost in it) or quit (the
' run ended otherwise). One boss_end row: which boss, how long in frames, the hits the ship took and
' the shield they cost, the ships lost, the player's shots that did damage, the charges, the phase
' reached and which behaviour flew it (ai=new, or old under --boss-dev).
Sub TELEM_BossEnd (tlbeResult As String)
    Dim tlbeName As String, tlbeAi As String
    If telemBossOpen = 0 Then Exit Sub
    telemBossOpen = 0
    tlbeName = LCase$(bossModel)
    If tlbeName <> "hydra" And tlbeName <> "orbiter" Then tlbeName = "bastion"
    If bossAiNew Then tlbeAi = "new" Else tlbeAi = "old"
    TELEM_Row "boss_end", "boss=" + tlbeName + "|result=" + tlbeResult + "|frames=" + TELEM_N$(telemBossFrames) _
            + "|hits_taken=" + TELEM_N$(telemBossHits) + "|shield_lost=" + TELEM_N$(telemBossShield) _
            + "|ships_lost=" + TELEM_N$(telemBossShips) + "|hits_landed=" + TELEM_N$(telemBossLanded) _
            + "|charges=" + TELEM_N$(telemBossCharges) + "|charge_hits=" + TELEM_N$(telemBossChargeHits) _
            + "|charges_dodged=" + TELEM_N$(telemBossDodged) + "|phase=" + TELEM_N$((boss.phase)) _
            + "|ai=" + tlbeAi + "|" + TELEM_At$
End Sub

Sub TELEM_BossPhase(tlPhase As Integer)
    TELEM_Row "boss_phase", "phase=" + LTrim$(Str$(tlPhase)) + "|score=" + LTrim$(Str$(score)) _
            + "|boss_hp=" + LTrim$(Str$(boss.hp)) + "|" + TELEM_At$
End Sub

Sub TELEM_BossDefeated()
    TELEM_Row "boss_defeated", "score=" + LTrim$(Str$(score)) + "|kills=" + LTrim$(Str$(telemKills)) + "|" + TELEM_At$
End Sub

' A dock purchase (#268): which upgrade, the level it reached, what it cost, what's left.
Sub TELEM_UpgradeBought(tlubItem As String, tlubLevel As Integer, tlubPrice As Long)
    TELEM_Row "upgrade_bought", "item=" + tlubItem + "|level=" + LTrim$(Str$(tlubLevel)) _
            + "|price=" + LTrim$(Str$(tlubPrice)) + "|credits_left=" + LTrim$(Str$(credits)) + "|chapter=" + LTrim$(Str$(levelNum))
End Sub

' Fuel bought at the dock by the amount (#277): units, total price, price per unit, the
' blockade surcharge multiplier and the chapter it applied to.
Sub TELEM_FuelBought(tlfbAmt As Integer, tlfbPrice As Long, tlfbUnit As Single, tlfbMult As Single, tlfbCh As Integer)
    TELEM_Row "fuel_bought", "amount=" + LTrim$(Str$(tlfbAmt)) + "|price=" + LTrim$(Str$(tlfbPrice)) _
            + "|unit=" + LTrim$(Str$(tlfbUnit)) + "|mult=" + LTrim$(Str$(tlfbMult)) _
            + "|chapter=" + LTrim$(Str$(tlfbCh)) + "|credits_left=" + LTrim$(Str$(credits))
End Sub

Sub TELEM_ShieldBought(tlsbAmt As Integer, tlsbPrice As Long, tlsbCh As Integer)
    TELEM_Row "shield_bought", "amount=" + LTrim$(Str$(tlsbAmt)) + "|price=" + LTrim$(Str$(tlsbPrice)) _
            + "|chapter=" + LTrim$(Str$(tlsbCh)) + "|credits_left=" + LTrim$(Str$(credits))
End Sub

' The run ended at a dock without the fuel or the credits for the next jump (#277). Logged
' before the cash-out, so credits is what was left unspent.
Sub TELEM_RunStranded(tlrsCh As Integer, tlrsFuel As Single, tlrsNeed As Single, tlrsCredits As Long, tlrsUnit As Single)
    TELEM_Row "run_stranded", "chapter=" + LTrim$(Str$(tlrsCh)) + "|fuel=" + LTrim$(Str$(Int(tlrsFuel))) _
            + "|need=" + LTrim$(Str$(tlrsNeed)) + "|credits=" + LTrim$(Str$(tlrsCredits)) _
            + "|fuel_price=" + LTrim$(Str$(tlrsUnit))
End Sub

' A ship burned at the dock (#497): stranded with a spare ship, the player gave one up for a
' fresh one (full tank) and stayed docked. fuel is what the burned ship had, ships_left the count after.
Sub TELEM_ShipBurned(tlsbCh As Integer, tlsbFuel As Single, tlsbNeed As Single, tlsbCredits As Long, tlsbShips As Integer)
    TELEM_Row "ship_burned", "chapter=" + LTrim$(Str$(tlsbCh)) + "|fuel=" + LTrim$(Str$(Int(tlsbFuel))) _
            + "|need=" + LTrim$(Str$(tlsbNeed)) + "|credits=" + LTrim$(Str$(tlsbCredits)) _
            + "|ships_left=" + LTrim$(Str$(tlsbShips))
End Sub

' A leg flown (#277): from leaving the last dock (or the start) to the planet arrival, the
' fuel burned and the seconds spent in play, so #274 can fit economy.ini's leg fuel need.
' quote is the fuel the dock quoted for this leg (#539), to set against fuel_used. The CSV is written
' out here, so a run killed later keeps its legs.
Sub TELEM_StageClear(tlscCh As Integer, tlscFuelUsed As Single, tlscSecs As Single, tlscFuelLeft As Single)
    TELEM_Row "stage_clear", "chapter=" + LTrim$(Str$(tlscCh)) + "|fuel_used=" + LTrim$(Str$(Int(tlscFuelUsed + 0.5))) _
            + "|seconds=" + LTrim$(Str$(Int(tlscSecs + 0.5))) + "|fuel_left=" + LTrim$(Str$(Int(tlscFuelLeft))) _
            + "|credits=" + LTrim$(Str$(credits)) + "|quote=" + TELEM_F1$(telemLegQuote) + TELEM_Leg$
    TELEM_LegReset
    TELEM_FlushPoint TELEM_NET_GAP_SECS
End Sub

' A dock visit ends (#387): what the player had, spent and left, how long, and what they looked at.
' The lists are "key:count" (bought, denied) or keys (afford: next level within the credits left but
' not bought; seen: rows the cursor visited), lv the upgrade levels in UPG_* order; quote the fuel
' the dock quotes for the next leg (SUP_LegNeed!, #539), which the next stage_clear repeats.
Sub TELEM_DockVisit (tldvExit As String, tldvIn As Long, tldvUpg As Long, tldvFuel As Long, tldvShield As Long, tldvFrames As Long, tldvBought As String, tldvDenied As String, tldvAfford As String, tldvSeen As String, tldvLv As String, tldvQuote As Single)
    telemLegQuote = tldvQuote
    TELEM_Row "dock_visit", "chapter=" + LTrim$(Str$(levelNum)) + "|credits_in=" + TELEM_N$(tldvIn) _
            + "|spent_upg=" + TELEM_N$(tldvUpg) + "|spent_fuel=" + TELEM_N$(tldvFuel) + "|spent_shield=" + TELEM_N$(tldvShield) _
            + "|credits_out=" + TELEM_N$((credits)) + "|secs=" + TELEM_N$(tldvFrames \ 60) + "|exit=" + tldvExit _
            + "|bought=" + tldvBought + "|denied=" + tldvDenied + "|afford=" + tldvAfford + "|seen=" + tldvSeen + "|lv=" + tldvLv _
            + "|quote=" + TELEM_F1$(tldvQuote)
    TELEM_FlushPoint TELEM_NET_GAP_SECS
End Sub

' A cantina shift ended (#611): paid, or clocked out of (end quit, pay 0).
Sub TELEM_ShiftEnd (tlseEnd As String, tlseJob As String, tlseFrom As String, tlseFrames As Long, tlseTotal As Integer, tlseBroken As Integer, tlseGap As Long, tlsePay As Long, tlseMore As String)
    TELEM_Row "shift_end", "chapter=" + LTrim$(Str$(levelNum)) + "|job=" + tlseJob + "|from=" + tlseFrom + "|end=" + tlseEnd _
            + "|secs=" + TELEM_N$(tlseFrames \ 60) + "|handled=" + LTrim$(Str$(tlseTotal)) + "|broken=" + LTrim$(Str$(tlseBroken)) _
            + "|gap=" + TELEM_N$(tlseGap) + "|pay=" + TELEM_N$(tlsePay) + "|credits=" + TELEM_N$((credits)) + tlseMore
End Sub

' End of a run (#268): leftover credits cashed in for score, logged once per run.
Sub TELEM_CreditBonus(tlcbCredits As Long, tlcbRate As Double, tlcbPts As Long)
    telemCashedOut = -1 : telemCashedLeft = credits   ' wages (#611) are left over too, but earn no points
    TELEM_Row "credit_bonus", "credits=" + LTrim$(Str$(tlcbCredits)) + "|rate=" + LTrim$(Str$(tlcbRate)) _
            + "|points=" + LTrim$(Str$(tlcbPts)) + "|score=" + LTrim$(Str$(score))
End Sub

' The run became an easter-egg run (#378): why (wormhole_1up: the slingshot's 1UP collected) and
' the wormhole loop count it came from. Logged once per run (CR_EggRun).
Sub TELEM_RunFlag(tlrfReason As String, tlrfLoops As Integer)
    TELEM_Row "run_flag", "reason=" + tlrfReason + "|loops=" + LTrim$(Str$(tlrfLoops)) + "|score=" + LTrim$(Str$(score))
End Sub

' A won run (#494): the ships left turned into score, logged once per win.
Sub TELEM_ShipBonus(tlsbShips As Integer, tlsbRate As Long, tlsbPts As Long)
    TELEM_Row "ship_bonus", "ships=" + LTrim$(Str$(tlsbShips)) + "|rate=" + LTrim$(Str$(tlsbRate)) _
            + "|points=" + LTrim$(Str$(tlsbPts)) + "|score=" + LTrim$(Str$(score))
End Sub

Sub TELEM_SessionEnd()
    If tutorialRun Then Exit Sub
    TELEM_PhaseEnd "run_end"  ' a run that ends in flight logs the phase it ended in (#539)
    If telemExitReason = "death" Then TELEM_BossEnd "death" Else TELEM_BossEnd "quit"   ' a run that ends in a boss fight closes it (#432)
    If Len(telemSession) = 0 Then Exit Sub  ' idempotent: already ended or never started
    Dim tlLeft As Long
    tlLeft = credits
    If telemCashedOut Then tlLeft = telemCashedLeft
    TELEM_Row "credits_earned", "earned=" + LTrim$(Str$(creditsEarned)) + "|spent=" + LTrim$(Str$(creditsSpent)) _
            + "|left=" + LTrim$(Str$(tlLeft))
    If telemPerfN > 0 Then TELEM_Row "perf", TELEM_Perf$
    Dim tlMisses As Long : tlMisses = telemShotsFired - telemShotsHit
    Dim tlSkip As String
    Dim tlData As String
    tlData = "exit=" + telemExitReason _
           + "|score=" + LTrim$(Str$(score)) + "|kills=" + LTrim$(Str$(telemKills)) _
           + "|wave=" + LTrim$(Str$(waveType)) _
           + "|boss=" + LTrim$(Str$(telemBossReached)) _
           + "|shots=" + LTrim$(Str$(telemShotsFired)) + "|hits=" + LTrim$(Str$(telemShotsHit)) _
           + "|misses=" + LTrim$(Str$(tlMisses)) + "|escapes=" + LTrim$(Str$(telemEscapes)) _
           + "|secs=" + LTrim$(Str$(TELEM_Elapsed&(gameFrame, telemT0))) + "|" + TELEM_At$
    If telemExitReason = "quit" Then tlData = tlData + "|state=" + DBG_StateName$(gameState)
    tlData = tlData + TELEM_Leg$ + "|egg=" + LTrim$(Str$(-(runEgg <> 0)))
    TELEM_Row "session_end", tlData  ' also appends to telemBatch
    DBG_Print "TELEM: SessionEnd rows=" + LTrim$(Str$(Len(telemBatch))) + " bytes"
    TELEM_FlushBatch
    TELEM_FlushCsv
    tlSkip = TELEM_ScoreSkip$(runMode, telemOn, (Len(DB_URL) > 0 And Len(DB_KEY) > 0), telemConsent, telemStart, telemExitReason, score, cliScoreBlock)
    If Len(tlSkip) > 0 Then
        DBG_Print "LBRD: score POST skipped -- " + tlSkip
    Else
        Dim tlScoreJson As String, tlDiffJson As String
        ' no level (difficulty.ini never loaded) leaves it out: the server stores those as normal
        If Len(runDifficulty) > 0 Then tlDiffJson = "," + JSON_S$("difficulty", runDifficulty) Else tlDiffJson = ""
        ' an easter-egg run (#378) says so; the server stores it and keeps it off the leaderboard
        If runEgg Then tlDiffJson = tlDiffJson + "," + JSON_N$("egg", "1")
        tlScoreJson = JSON_Obj$(JSON_S$("player_id",   leaderboardPlayerID) + "," _
                              + JSON_S$("player_name", telemPlayerName) + "," _
                              + JSON_N$("score",       LTrim$(Str$(score))) + "," _
                              + JSON_N$("wave",        LTrim$(Str$(waveType))) + "," _
                              + JSON_S$("session",     telemSession) _
                              + tlDiffJson)
        DBG_Print "LBRD: POST score=" + LTrim$(Str$(score)) + " player=" + telemPlayerName
        HTTP_Post DB_URL + "/scores", DB_KEY, tlScoreJson, "score_post"
    End If
    telemSession = "" : telemBatch = ""
End Sub

Function TELEM_ModeName$ (tlmnMode As Integer)
    If tlmnMode = MODE_STORY Then TELEM_ModeName$ = "story" Else TELEM_ModeName$ = "arcade"
End Function

' Why a run's score is not posted to /scores, "" to post it. Story runs never post (#559): a resumed
' attempt's score isn't comparable with a one-sitting run, and Arcade stays the competitive mode. Nor
' does any run of a process launched with a flag that can affect play (tlssBlock, CLI_ScoreBlock$, #619).
Function TELEM_ScoreSkip$ (tlssMode As Integer, tlssOn As Integer, tlssCreds As Integer, tlssConsent As Integer, tlssStart As String, tlssExit As String, tlssScore As Long, tlssBlock As String)
    If tlssMode = MODE_STORY Then
        TELEM_ScoreSkip$ = "story"
    ElseIf Len(tlssBlock) > 0 Then
        TELEM_ScoreSkip$ = "launched with " + tlssBlock
    ElseIf tlssOn = 0 Then
        TELEM_ScoreSkip$ = "telemetry off"
    ElseIf tlssCreds = 0 Then
        TELEM_ScoreSkip$ = "DB_URL/DB_KEY not set in .env"
    ElseIf tlssConsent = 0 Then
        TELEM_ScoreSkip$ = "no consent"
    ElseIf tlssStart <> "new" Or tlssExit = "frames" Or tlssExit = "restart" Then
        TELEM_ScoreSkip$ = "not a whole run (start=" + tlssStart + ", exit=" + tlssExit + ")"
    ElseIf tlssScore = 0 Then
        TELEM_ScoreSkip$ = "score=0"
    Else
        TELEM_ScoreSkip$ = ""
    End If
End Function

' A Story dock's snapshot was saved at LAUNCH (#559): the loadout the next attempt resumes with, lv
' its upgrade levels in UPG_* order.
Sub TELEM_StorySaved (tlssvCh As Integer, tlssvCredits As Long, tlssvScore As Long, tlssvFuel As Single, tlssvShields As Integer, tlssvLv As String)
    TELEM_Row "story_saved", "chapter=" + LTrim$(Str$(tlssvCh)) + "|credits=" + LTrim$(Str$(tlssvCredits)) _
            + "|score=" + LTrim$(Str$(tlssvScore)) + "|fuel=" + LTrim$(Str$(Int(tlssvFuel))) _
            + "|shields=" + LTrim$(Str$(tlssvShields)) + "|lv=" + tlssvLv
End Sub
