' game.bas — new-game initialization
'
' GAME_NewGame  : an Arcade run from the title: resets all game state, then level 1.
' GAME_NewStory : a Story attempt (#559): level 1 or the furthest saved dock.
'
' All persistent state is DIM SHARED in sss.bas.
' Local variable prefix: gr*

Sub GAME_ResetState
    Dim grI As Integer

    tutorialRun = 0 : slgLeadF = 0 : slgFromLead = 0 : slgStartReq = 0 : slgExitT = 0
    SND_SlgStop
    DLV_Begin
    GAME_LoadTuning
    UPG_Reset
    CR_ResetRun
    credits = cliCredits
    ablHintTimer = 0
    score = 0 : stageKills = 0 : IF settingNerf THEN stageKillTarget = BOSS_TRIGGER_NERF ELSE stageKillTarget = BOSS_TRIGGER
    lives = shieldMax : shipLives = 3 : laserEnergy = laserMax : gameOver = 0 : diffTime = 0 : diffScale = 0 : levelNum = 0
    If cliShips > 0 Then shipLives = cliShips
    If cliShields > 0 Then lives = cliShields
    If lives > shieldMax Then lives = shieldMax
    fuelLevel = fuelMax : fuelStranded = 0 : runStranded = 0
    If cliFuel > 0 And cliFuel < fuelMax Then fuelLevel = cliFuel
    telemLegFuel = 0 : telemLegFrames = 0 : TELEM_PhaseReset
    tt = 0 : spawnTimer = 0 : fireTimer = 0 : waveCount = 0 : wavePrev = -1 : stageClearT = 0 : bossShieldT = 0
    scorePopTimer = 0 : fxShakeTimer = 0 : fxFlashTimer = 0 : spawnFlashTimer = 0
    pupPopTimer = 0 : hudFlashTimer = 0
    thrusterScale = 0.30 : invTimer = 120 : deathTimer = 0 : escConfirm = 0 : titleEscConfirm = 0 : launchOpen = 0
    lbrdPollDone = 0
    camF.lagY = 0 : camF.lagZ = 0 : camF.fwdY = 0 : camF.fwdZ = 0 : camF.turnY = 0 : camF.turnZ = 0
    camF.orbitMode = 0 : camOrbitWas = 0 : CAM_BlendClear
    playerVY = 0 : playerVZ = 0
    boss.active = 0 : boss.hp = 0 : boss.warnTimer = 0 : boss.moveTimer = 0 : boss.state = 0
    planetTimer = 0 : planetSeq = 0 : planetTick = 0 : planetR = 3.0 : planetDefDone = 0 : planetCurrent = PLANET_COUNT : planetNameIdx = PLANET_COUNT : stageBgBody = SEQ_BG_PLANET
    cinematicCamX = 0 : shipCinVX = 0 : cinematicFade = 0
    player.px = 0 : player.py = 0 : player.pz = 0
    player.rx = 0 : player.ry = 0 : player.rz = 0
    For grI = 1 To MAX_ENEMIES   : enemies(grI).active = 0   : enemyFireTimer(grI) = 0 : Next grI
    For grI = 1 To MAX_BULLETS   : bullets(grI).active = 0   : Next grI
    For grI = 1 To MAX_ASTEROIDS : asteroids(grI).active = 0 : Next grI
    For grI = 1 To MAX_POWERUPS  : powerups(grI).active = 0  : Next grI
    For grI = 1 To MAX_EBULLETS  : ebullets(grI).active = 0  : Next grI
    SPORE_Clear
    CUT_Clear
    DEV_Clear
    ATK_Clear
    FX_Clear
    XP_Clear
    fxVCRActive = 0
    StarfieldReset -CAM_OFFSET_X, CAM_OFFSET_Y, 0
    _DEST backBuffer
    LINE (0, 0)-(scrW - 1, scrH - 1), _RGB(0, 0, 5), BF
End Sub

' Every config loader, at the difficulty level in use (DLV_Use / DLV_Begin first).
Sub GAME_LoadTuning
    If UPG_Load% = 0 Then GAME_Usage upgLoadErr
    If SUP_Load% = 0 Then GAME_Usage supLoadErr
    If PUP_Load% = 0 Then GAME_Usage pupLoadErr
    If WVT_Load% = 0 Then GAME_Usage wvtLoadErr
    If ICPT_Load% = 0 Then GAME_Usage icptLoadErr
    If ALR_Load% = 0 Then GAME_Usage alrLoadErr
    If BHP_Load% = 0 Then GAME_Usage bhpLoadErr
    If SLG_Load% = 0 Then GAME_Usage slgLoadErr
    If LVC_Load% = 0 Then GAME_Usage lvcLoadErr
    PGN_GiantSetup slgGiantSeed, slgGiantBands, slgGiantC1, slgGiantC2, slgGiantC3
End Sub

Sub GAME_NewGame
    TELEM_EndOpen "restart"   ' a session still open (a --scene run back at the title, #548) ends before the new one
    runMode = MODE_ARCADE : runAttempt = 0 : runResumedFrom = 0 : runDeaths = 0 : dlvRunLevel = ""
    GAME_ResetState
    TELEM_SessionStart
    GAME_FromTitle
End Sub

' From the title waypoint into level 1 (the sequence reloaded when it isn't parked there).
Sub GAME_FromTitle
    If seqIdx >= 0 And seqIdx < seqCount And seqKind(seqIdx) = SEQ_TITLE Then
        SEQ_Advance
    Else
        SEQ_Load _EMBEDDED$("SEQTXT")
        SEQ_Advance
    End If
    TELEM_SetQuote SUP_LegNeed!   ' the first leg has no dock: what a dock would quote for it (#539)
End Sub

' A Story attempt (#559), from the title, the first-play gate or the Story game-over card: a new
' story when there is none, then the attempt counted and saved, the run reset at the story's locked
' difficulty, and either level 1 (no dock saved) or the furthest saved dock with its snapshot (the
' loadout on arriving there) and 3 fresh ships. The dock's news plays as on arrival.
Sub GAME_NewStory
    Dim gnsLvl As Integer
    TELEM_EndOpen "restart"
    If storyActive = 0 Then STORY_New DLV_Chosen$
    STORY_BeginAttempt
    storyLastMode = MODE_STORY
    SETTINGS_Save
    runMode = MODE_STORY : runAttempt = storyAttempts : runDeaths = 0 : dlvRunLevel = storyDifficulty
    GAME_ResetState
    If seqCount = 0 Then SEQ_Load _EMBEDDED$("SEQTXT")
    gnsLvl = STORY_Furthest%
    If gnsLvl > 0 Then
        If STORY_Apply%(gnsLvl) = 0 Or SEQ_JumpToScene%("dock" + LTrim$(Str$(gnsLvl))) < 0 Then gnsLvl = 0 : GAME_ResetState
    End If
    runResumedFrom = gnsLvl
    TELEM_SessionStart
    If gnsLvl = 0 Then
        SEQ_RewindToTitle
        GAME_FromTitle
        Exit Sub
    End If
    ' seeded as a played run has it at this dock (sss.bas's --scene dockN); a run is in progress, so a
    ' window close here still ends the session and saves
    levelNum = gnsLvl : planetCurrent = gnsLvl : planetNameIdx = gnsLvl
    seqRunActive = -1
    SEQ_Advance
End Sub

' The title's choice, after the first-play tutorial gate when it runs.
Sub GAME_StartMode (gsmMode As Integer)
    If gsmMode = MODE_STORY Then GAME_NewStory Else GAME_NewGame
End Sub

' A Story attempt's save points other than a dock launch: its end (death, stranded, quit, window
' close) and a win, which completes the story. Adds the ships lost to story_deaths and saves.
' Nothing in Arcade or the tutorial.
Sub GAME_StoryRunEnd (gseWin As Integer)
    If runMode <> MODE_STORY Or tutorialRun Then Exit Sub
    Do While runDeaths > 0
        STORY_AddDeath
        runDeaths = runDeaths - 1
    Loop
    If gseWin Then STORY_MarkDone
    SETTINGS_Save
End Sub

' Leaving a Story dock by LAUNCH: the arrival snapshot becomes that dock's save.
Sub GAME_StoryDockLaunch
    If runMode <> MODE_STORY Or tutorialRun Then Exit Sub
    If STORY_Commit% Then GAME_StoryDockSaved
End Sub

' A paid cantina shift at a Story dock (#611): the dock is saved right away with the wages in it.
Sub GAME_StoryShiftPaid (gspPay As Long)
    If runMode = MODE_STORY And tutorialRun = 0 Then
        If STORY_KeepShift%(gspPay) Then GAME_StoryDockSaved : Exit Sub
    End If
    SETTINGS_Save   ' the payslip jokes that had their turn (slipDecks)
End Sub

Sub GAME_StoryDockSaved
    Do While runDeaths > 0
        STORY_AddDeath
        runDeaths = runDeaths - 1
    Loop
    SETTINGS_Save
    TELEM_StorySaved levelNum, storyCredits(levelNum), storyScore(levelNum), storyFuel(levelNum), storyShields(levelNum), STORY_UpgStr$(levelNum)
End Sub

' The isolated tutorial run: a normal run's reset, then the tutorial block, with tutorialRun
' set so nothing it does is recorded and it cannot be failed. No TELEM_SessionStart. Returns 0
' (seqLastError set) when sequence.txt has no tutorial block. Ended by SEQ_RewindToTitle.
Function GAME_StartTutorial%
    TELEM_EndOpen "restart"
    runMode = MODE_ARCADE : runAttempt = 0 : runResumedFrom = 0 : runDeaths = 0 : dlvRunLevel = ""
    GAME_ResetState
    If seqCount = 0 Then SEQ_Load _EMBEDDED$("SEQTXT")
    If SEQ_JumpToLabel%(SEQ_TUTORIAL_LABEL) < 0 Then GAME_StartTutorial% = 0 : Exit Function
    tutorialRun = -1
    SEQ_Advance
    If TUT_Begin% = 0 Then SEQ_RewindToTitle : GAME_StartTutorial% = 0 : Exit Function
    GAME_StartTutorial% = -1
End Function

Sub GAME_InitMeshes
    Dim gmiMdl As String
    Dim gmiI   As Integer
    Dim gmiNew As String
    gmiMdl = _EMBEDDED$("MODELS")
    E3D_LoadMesh gmiMdl, "BULLET",       meshLib(MESH_BULLET),       boxLib(MESH_BULLET)
    E3D_LoadMesh gmiMdl, "PUP_SHIELD",   meshLib(MESH_PUP_SHIELD),   boxLib(MESH_PUP_SHIELD)
    E3D_LoadMesh gmiMdl, "THRUSTER",     meshLib(MESH_THRUSTER),     boxLib(MESH_THRUSTER)
    E3D_LoadMesh gmiMdl, "EBULLET",      meshLib(MESH_EBULLET),      boxLib(MESH_EBULLET)
    E3D_LoadMesh gmiMdl, "PUP_FUEL",     meshLib(MESH_PUP_FUEL),     boxLib(MESH_PUP_FUEL)
    E3D_LoadMesh gmiMdl, "PUP_POINTS",   meshLib(MESH_PUP_POINTS),   boxLib(MESH_PUP_POINTS)
    ' enemy meshes (#395): each slot's hitbox is the loaded mesh's own bounds
    gmiNew = _EMBEDDED$("NEWMODELS")
    E3D_LoadMesh gmiNew, "E2_SOLO",    meshLib(MESH_ENEMY),        boxLib(MESH_ENEMY)
    E3D_LoadMesh gmiNew, "E2_ARROW",   meshLib(MESH_ENEMY_ARROW),  boxLib(MESH_ENEMY_ARROW)
    E3D_LoadMesh gmiNew, "E2_HLINE",   meshLib(MESH_ENEMY_HLINE),  boxLib(MESH_ENEMY_HLINE)
    E3D_LoadMesh gmiNew, "E2_VCOL",    meshLib(MESH_ENEMY_VCOL),   boxLib(MESH_ENEMY_VCOL)
    E3D_LoadMesh gmiNew, "E2_PINCER",  meshLib(MESH_ENEMY_PINCER), boxLib(MESH_ENEMY_PINCER)
    E3D_LoadMesh gmiNew, "E2_VWEDGE",  meshLib(MESH_ENEMY_VWEDGE), boxLib(MESH_ENEMY_VWEDGE)
    ' player and boss meshes (#415): hitbox is each mesh's own bounds; each boss (model= in sequence.txt) takes its own extents as AABB
    gmiNew = _EMBEDDED$("SHIPMODELS")
    E3D_LoadMesh gmiNew, "S2_PLAYER",       meshLib(MESH_PLAYER), boxLib(MESH_PLAYER)
    E3D_LoadMesh gmiNew, "S2_BOSS_BASTION", meshLib(MESH_BOSS),   boxLib(MESH_BOSS)
    E3D_LoadMesh gmiNew, "S2_BOSS_HYDRA",   meshLib(MESH_BOSS2),  boxLib(MESH_BOSS2)
    E3D_LoadMesh gmiNew, "S2_BOSS_ORBITER", meshLib(MESH_BOSS3),  boxLib(MESH_BOSS3)
    ' asteroid shapes (#436): spawned by AST_ShapeFor%; each shape's box sizes its rocks' hit sphere (AST_HitR!, #569)
    gmiNew = _EMBEDDED$("ASTMODELS")
    E3D_LoadMesh gmiNew, "A2_CHUNK",  meshLib(MESH_AST_CHUNK),  boxLib(MESH_AST_CHUNK)
    E3D_LoadMesh gmiNew, "A2_SHARD",  meshLib(MESH_AST_SHARD),  boxLib(MESH_AST_SHARD)
    E3D_LoadMesh gmiNew, "A2_CRATER", meshLib(MESH_AST_CRATER), boxLib(MESH_AST_CRATER)
    E3D_LoadMesh gmiNew, "A2_SPLIT",  meshLib(MESH_AST_SPLIT),  boxLib(MESH_AST_SPLIT)
    astShapeMesh(0) = MESH_AST_CHUNK : astShapeMesh(1) = MESH_AST_SHARD
    astShapeMesh(2) = MESH_AST_CRATER : astShapeMesh(3) = MESH_AST_SPLIT
    For gmiI = 1 To MESH_COUNT
        E3D_BakeMeshNormals meshLib(gmiI)
    Next gmiI
    For gmiI = MESH_ENEMY To MESH_ENEMY_VWEDGE
        boxLib(gmiI).hx = boxLib(gmiI).hx * HIT_SCALE
        boxLib(gmiI).hy = boxLib(gmiI).hy * HIT_SCALE
        boxLib(gmiI).hz = boxLib(gmiI).hz * HIT_SCALE
    Next gmiI
    lightDir.x = -0.4 : lightDir.y = 0.7 : lightDir.z = -0.5
    pupLight.x = -0.8 : pupLight.y = 0.55 : pupLight.z = -0.2
    player.active  = -1
    player.meshIdx = MESH_PLAYER
    player.scl     = 1.0
    fTypeToMesh(0) = MESH_ENEMY
    fTypeToMesh(1) = MESH_ENEMY_ARROW
    fTypeToMesh(2) = MESH_ENEMY_HLINE
    fTypeToMesh(3) = MESH_ENEMY_VCOL
    fTypeToMesh(4) = MESH_ENEMY_PINCER
    fTypeToMesh(5) = MESH_ENEMY_VWEDGE
    StarfieldReset -CAM_OFFSET_X, CAM_OFFSET_Y, 0
End Sub

Sub GAME_Usage(guErr As String)
    Dim guFH As Integer : guFH = FreeFile
    If InStr(_OS$, "WIN") Then
        _Console On
        _Dest _Console
    Else
        Open "/dev/stdout" For Append As #guFH
    End If
    If guErr <> "" Then
        CLI_Emit guFH, "Error: " + guErr
        CLI_Emit guFH, ""
    End If
    CLI_Emit guFH, "Super Spaceguy Shooter " + VERSION$
    CLI_Emit guFH, ""
    CLI_Emit guFH, "Usage: sss [options]"
    CLI_Emit guFH, ""
    CLI_Emit guFH, "Options:"
    CLI_Emit guFH, "  -v, --version          Print version and exit"
    CLI_Emit guFH, "  -h, --help             Show this help and exit"
    ' --debug still works in a release build, for bug reports, but isn't advertised (#275)
    $IF RELEASEBUILD = 1 THEN
    CLI_Emit guFH, "  --no-telem             Disable gameplay telemetry for this session"
    $ELSE
    CLI_Emit guFH, "  --scene <name>         Jump to a named scene (skips normal startup); cantina:<venue>, closeup:<venue>, dishes:<venue> and ride:<venue> open a venue of assets/config/venues.ini"
    CLI_Emit guFH, "  --crawls               Crawl browser: list, play and time every named crawl"
    CLI_Emit guFH, "  --god                  God mode: shields, health, and laser never deplete"
    CLI_Emit guFH, "  --nerf                 Nerf mode: 1 kill triggers boss (was 10), boss has 10 HP (was 30), asteroid field 10% length"
    CLI_Emit guFH, "  --difficulty <level>   Play every run at this level (" + DLV_List$ + "), whatever Settings says"
    CLI_Emit guFH, "  --debug                Enable debug overlay and stdout event logging"
    CLI_Emit guFH, "  --no-telem             Disable gameplay telemetry for this session"
    CLI_Emit guFH, "                         Telemetry is on by default, also with dev, cheat and test flags; session_start names those in flags="
    CLI_Emit guFH, "  --telem                Accepted and changes nothing: telemetry is on by default (consent still applies; --no-telem wins)"
    CLI_Emit guFH, "  --input-script <file>  Play from a script instead of the keyboard (see src/sys/inputscript.bas)"
    CLI_Emit guFH, "  --script-override      Let flags here differ from the input script's #! header (this line wins)"
    CLI_Emit guFH, "  --leaderboard-file <file>  Show this saved top_scores JSON on the leaderboard (no network)"
    CLI_Emit guFH, "  --settings-dir <path>  Keep sss_settings.ini in this folder (relative: to the launch folder) instead of the per-user one; --input-script runs use the launch folder"
    CLI_Emit guFH, "  --frames N           Quit after N frames (60 per second)"
    CLI_Emit guFH, "  --bench <file>         Time each frame's phases over a --frames run and write the table to this file (see tools/dev bench)"
    CLI_Emit guFH, "  --realtime             Keep 60 frames per second in --input-script runs (for recordings)"
    CLI_Emit guFH, "  --gate-tutorial        Keep the first-play tutorial gate on under --scene and --input-script (a fresh settings folder starts the tutorial at the first New Game)"
    CLI_Emit guFH, "  --backdrop-dev         Matte paintings: show the painting coordinates under the mouse, and R re-reads assets/backdrops.txt from disk (see docs/backdrops.md)"
    CLI_Emit guFH, "  --explosion-dev        Explosions in play: Z picks a definition, X detonates it ahead of the ship, C re-reads assets/explosions.txt from disk, V stress test (see docs/explosions.md)"
    CLI_Emit guFH, "  --thruster-dev         Engine sound in play: [ ] pick a row, , . nudge it (readout on screen), V A/B candidate and saved, F1 key to the knobs, \ re-reads and / saves assets/config/thruster.ini (see docs/cli.md)"
    CLI_Emit guFH, "  --slingshot-dev        Moon slingshot sound A/B (with --scene slingshot): K switches between the new sound (wind, roar, release crack) and the old (the whooshes alone), a label shows which; L sets the loops to one short of the next 1UP; D hides and shows the waypoint giant behind the moon (see docs/cli.md)"
    CLI_Emit guFH, "  --pup-dev              Power-ups in play: P puts one of the selected kind in the ship's path, Y picks the next kind, the 1UP included (and plays its sound), K A/B the pickup sound, new chime or old UI chime (see docs/cli.md)"
    CLI_Emit guFH, "  --enemy-dev            Enemy attacks in play: T picks an enemy type, F a value, - and = nudge it, L re-reads assets/config/enemies.ini from disk (see docs/cli.md)"
    CLI_Emit guFH, "  --cam-dev              Camera readout in play: view yaw, pitch, roll and FOV, the largest frame jump, the ship's offset from where it rests; O switches to the camera before #541 and back, L re-reads assets/config/camera.ini from disk (see docs/cli.md)"
    CLI_Emit guFH, "  --speech-dev           Voice A/B: I G B H M O toggle each clarity feature, [ all of them, U says the test line, J cycles the narration preset, ; ' pick an intonation knob, , . nudge it, / re-reads assets/config/speech.ini (see docs/cli.md)"
    CLI_Emit guFH, "  --narrator-dev         Crawls alternate the speaking narrator face paragraph by paragraph (narrator, pilot, ...), to see a speaker switch (see docs/narrator.md)"
    CLI_Emit guFH, "  --pilot-dev P          Fuel profiles: the scripted pilot P (clean, average or sloppy) aims in open flight and flies the moon slingshot in place of the arrow keys (see tools/dev fuel)"
    CLI_Emit guFH, "  --boss-dev [old]       Boss behaviour A/B (#432): in a boss fight B switches between the NEW behaviour (station orbit, telegraphed line-up and aimed burst, the charge) and the OLD one (hunt and darts), a label shows which; R reloads assets/config/bosses.ini; --boss-dev old starts with the OLD one (see docs/cli.md)"
    CLI_Emit guFH, "  --explode name@frame,...  Detonate these explosions ahead of the ship on those frames of play (for render scenes)"
    CLI_Emit guFH, "  --seed N               Fixed random seed, so a scripted run repeats exactly"
    CLI_Emit guFH, "  --credits N            Start every run with N credits (whole number, 0 or more; for trying the upgrade dock)"
    CLI_Emit guFH, "  --ships N              Start every run with N ships (testing)"
    CLI_Emit guFH, "  --shields N            Start every run with N shield points (testing)"
    CLI_Emit guFH, "  --fuel N               Start every run with N fuel (testing: a stranded dock)"
    CLI_Emit guFH, "  --gig-gap N            With --scene dishes, ride or cantina: pay as if stranded, N credits short of the next jump (testing)"
    CLI_Emit guFH, "  --pup K,K,K            Place power-ups (shield, fuel, points, oneup) when play starts: in your path, beside it, off-screen; --pup gallery puts one of every kind in a row ahead"
    CLI_Emit guFH, "  --screenshot-at N,N    Save frames N,... as shot-N.png in the launch folder"
    CLI_Emit guFH, ""
    CLI_Emit guFH, "Scene names:"
    SEQ_PrintScenes guFH
    $END IF
    If InStr(_OS$, "WIN") = 0 Then Close #guFH
    If guErr <> "" Then System 1 Else System 0
End Sub

' --screenshot-at: save this frame as shot-<gameFrame>.png in the launch folder when
' it's one of the requested frames.
Sub GAME_MaybeScreenshot
    Dim gmsI As Integer
    For gmsI = 1 To cliShotN
        If cliShotAt(gmsI) = gameFrame Then
            _SaveImage _StartDir$ + "/shot-" + LTrim$(Str$(gameFrame)) + ".png", _Display
            Exit Sub
        End If
    Next gmsI
End Sub

' --pup (dev): on the first frame of play, place the listed kinds -- the first in the ship's
' path, the second just beside it, the third far off to the left (off-screen) -- then forget them.
' --pup gallery puts one of every kind (PUP_ALL_KINDS, the 1UP included) in a row instead (#510).
Sub GAME_DevPups
    $IF RELEASEBUILD = 1 THEN
    $ELSE
    Dim gdpV As String, gdpPos As Integer, gdpN As Integer, gdpK As Integer
    Dim gdpX(1 To 3) As Single, gdpY(1 To 3) As Single, gdpZ(1 To 3) As Single
    If cliPup = "" Or gameState <> GS_PLAYING Then Exit Sub
    gdpX(1) = 6 : gdpY(1) = 0   : gdpZ(1) = 0
    gdpX(2) = 8 : gdpY(2) = 2.5 : gdpZ(2) = -2.5
    gdpX(3) = 20 : gdpY(3) = 2  : gdpZ(3) = 30
    gdpV = cliPup : cliPup = ""
    If gdpV = "gallery" Then
        ' one of every kind in a row across the path, 14 ahead, 6 apart and a little above the ship
        ' (points on the right): on screen and at full strength for the first ~100 frames, before any
        ' reticle shows
        For gdpK = 1 To PUP_ALL_KINDS
            If gdpK <= MAX_POWERUPS Then WAVE_PupPlace gdpK, gdpK, player.px + 14, player.py + 1.5, player.pz + ((PUP_ALL_KINDS + 1) / 2 - gdpK) * 6
        Next gdpK
        Exit Sub
    End If
    Do While gdpV <> "" And gdpN < 3
        gdpPos = InStr(gdpV, ",")
        If gdpPos = 0 Then gdpPos = Len(gdpV) + 1
        gdpN = gdpN + 1
        gdpK = gdpN
        powerups(gdpK).active = -1
        powerups(gdpK).meshIdx = WAVE_PupMesh%(PUP_KindOf%(Left$(gdpV, gdpPos - 1)))
        powerups(gdpK).px = player.px + gdpX(gdpN)
        powerups(gdpK).py = player.py + gdpY(gdpN)
        powerups(gdpK).pz = player.pz + gdpZ(gdpN)
        powerups(gdpK).vx = -pupSpeed
        powerups(gdpK).rx = 0 : powerups(gdpK).ry = 0 : powerups(gdpK).rz = 0
        powerups(gdpK).drx = 0 : powerups(gdpK).dry = 0 : powerups(gdpK).drz = 0
        If powerups(gdpK).meshIdx = MESH_PUP_POINTS Then powerups(gdpK).drx = 3.0 Else powerups(gdpK).dry = 2.0 : powerups(gdpK).rz = 15
        powerups(gdpK).scl = 1.0
        gdpV = Mid$(gdpV, gdpPos + 1)
    Loop
    $END IF
End Sub

' Leave the program from the title's QUIT or the window's close button: a run in progress ends
' as exit=quit, then queued telemetry gets a short, bounded chance to go out.
Sub GAME_Quit
    SEQ_QuitProcess
    TELEM_EndOpen "quit"   ' a session with no run in progress, e.g. a --scene run back at the title (#548)
    TELEM_FlushCsv
    HTTP_Flush 1.5
    System
End Sub
