
' --- game state constants ---
CONST GS_TITLE     = 0
CONST GS_PLAYING   = 1
CONST GS_GAMEOVER  = 2
CONST GS_PLANET    = 3
CONST GS_CINEMATIC = 4
CONST GS_INTRO     = 5
CONST GS_CRAWL     = 6
CONST GS_OPTIONS   = 7
CONST GS_ABOUT     = 8
CONST GS_LEADIN    = 9
CONST GS_CONSENT     = 10
CONST GS_USERNAME    = 11
CONST GS_LEADERBOARD = 12
CONST GS_CONTROLS    = 13
CONST GS_CRAWLS      = 14   ' --crawls dev browser (src/2d/crawlbrowse.bas)
CONST GS_DOCK        = 15   ' upgrade dock between stages (src/state/dock.bas)
CONST GS_REMAP       = 16   ' Controls remap page + pad setup wizard (src/state/remap.bas, #266)
CONST GS_CANTINA     = 17   ' the planet cantina: an odd job and its payslip (src/state/cantina.bas, #271)
CONST UN_MAX_LEN     = 32

' --- UI one-shot sound ids (src/audio/snd.bas SND_UiPlay) ---
' Menu and callsign logic asks for one by setting uiSfx; the main loop plays it and clears it.
CONST SND_UI_MOVE   = 1
CONST SND_UI_DENY   = 2
CONST SND_UI_PUP    = 3
CONST SND_UI_TYPE   = 4
CONST SND_UI_DEL    = 5
CONST SND_UI_COLOR  = 6
CONST SND_UI_SPIN   = 7    ' + i: the callsign spinner's tick for UN_SPIN_SET character i (0-based)
CONST SND_UI_SPIN_N = 39   ' = Len(UN_SPIN_SET); callsign_pad_test checks
CONST SND_UI_CHIME  = SND_UI_SPIN + SND_UI_SPIN_N   ' + kind - 1: the power-up pickup chime for PUP_POINTS, PUP_SHIELD, PUP_FUEL (#510), PUP_ONEUP (#378)
CONST SND_UI_OK     = SND_UI_PUP
CONST SND_UI_BACK   = SND_UI_DEL
DIM SHARED uiSfx AS INTEGER

' --- object pool limits ---
CONST MAX_ENEMIES   = 35
CONST MAX_BULLETS   = 256   ' >= UPG_PeakBullets%, the worst case upgrades.ini allows (upgrade_test checks)
CONST BULLET_SPEED  = 0.35  ' player bullet X velocity
CONST BULLET_RANGE  = 110   ' cull player bullet beyond player.px + this
CONST FIRE_TICK     = 0.025 ' fireTimer drop per frame (fireCool is in these units)
CONST MAX_ASTEROIDS = 25
CONST MAX_POWERUPS  = 5
CONST MAX_EBULLETS  = 24

' --- mesh indices and pool limits ---
CONST MESH_PLAYER       = 1
CONST MESH_ENEMY        = 2
CONST MESH_BULLET       = 3
CONST MESH_PUP_SHIELD   = 4
CONST MESH_ENEMY_ARROW  = 5
CONST MESH_ENEMY_HLINE  = 6
CONST MESH_ENEMY_VCOL   = 7
CONST MESH_ENEMY_PINCER = 8
CONST MESH_ENEMY_VWEDGE = 9
CONST MESH_THRUSTER     = 10
CONST MESH_EBULLET      = 11
CONST MESH_BOSS         = 12
CONST MESH_PUP_FUEL     = 13
CONST MESH_PUP_POINTS   = 14
CONST MESH_BOSS2        = 15
CONST MESH_BOSS3        = 16
CONST MESH_AST_CHUNK   = 17   ' asteroid shapes (#436), in AST_ShapeFor% order
CONST MESH_AST_SHARD   = 18
CONST MESH_AST_CRATER  = 19
CONST MESH_AST_SPLIT   = 20
CONST MESH_COUNT        = 20
CONST MESH_PUP_ONEUP    = 0    ' the 1UP power-up (#378) has no model: playing.bas draws a ship icon (UI_ShipIcon) in its frame
CONST AST_SHAPES        = 4    ' shapes; each rock's hit sphere comes from its own shape (#569)

' --- boss / stage globals ---
CONST NERF_FACTOR       = 0.1                        ' all nerf-mode quantities are this fraction of normal
CONST BOSS_TRIGGER      = 10                         ' enemy kills that end a combat stage (#312)
CONST BOSS_TRIGGER_NERF = BOSS_TRIGGER * NERF_FACTOR ' 1
CONST BOSS_WARN_FRAMES  = 120   ' frames of warning before boss spawns
CONST BOSS_END_FRAMES   = 75    ' frames from a boss's defeat to the arrival
CONST PLANET_COUNT     = 6
CONST HIT_SCALE        = 1.5    ' enemy AABB scale factor for hit detection (visual stays unchanged)

' --- level types ---
CONST LEVEL_COMBAT   = 0
CONST LEVEL_ASTEROID = 1
CONST LEVEL_BOSS     = 2
CONST LEVEL_SLINGSHOT = 3   ' the moon slingshot prototype (#356): src/gameplay/slingshot.bas, src/state/slingshot.bas

' --- camera ---
CONST CAM_OFFSET_X  = 6.5
CONST CAM_OFFSET_Y  = 2.0
CONST CAM_LEAD_X    = 8     ' the title, crawl and game-over pose's aim; in play the camera is src/3d/camrig.bas (assets/config/camera.ini)
' fresh-settings in-play chase offset (#311); CAM_OFFSET_X/Y and CAM_LEAD_X only frame the title, crawl and game-over screens
CONST CAM_DEFAULT_PHI = 0.1545
CONST CAM_DEFAULT_R   = 6.80
CONST CAM_CHASE_X     = CAM_DEFAULT_R * COS(CAM_DEFAULT_PHI)
CONST CAM_CHASE_Y     = CAM_DEFAULT_R * SIN(CAM_DEFAULT_PHI)
CONST GAME_FOV      = 72

' --- difficulty ramp (used by sequence.bas before wave.bas is included) ---
CONST DIFF_RAMP_DURATION = 600.0   ' play-seconds to reach max difficulty
CONST DIFF_STAGE_COUNT   = 6.0     ' number of SEQ_PLAY stages; each opens at its floor

' --- enemy behavior (ENEMY_STRAFE_COOL used by wave.bas before enemy.bas is included) ---
CONST ENEMY_HOMING_SCALE  = 0.016  ' homing lerp rate at diffScale = 1.0
CONST ENEMY_HOMING_REXT   = 20     ' extra homing range at diffScale = 1.0
CONST ENEMY_STRAFE_MAG    = 0.018  ' lateral strafe impulse per unit of diffScale
CONST ENEMY_STRAFE_COOL   = 60     ' base frames between strafe bursts
CONST ENEMY_NEAR_MISS_RAD = 3.5    ' Y/Z radius for near-miss break detection
CONST ENEMY_BREAK_VEL     = 0.032  ' lateral velocity kick magnitude on break

' --- game object types ---
TYPE GameObj
    active  AS INTEGER
    meshIdx AS INTEGER
    px AS SINGLE : py AS SINGLE : pz AS SINGLE
    vx AS SINGLE : vy AS SINGLE : vz AS SINGLE
    rx AS SINGLE : ry AS SINGLE : rz AS SINGLE
    drx AS SINGLE : dry AS SINGLE : drz AS SINGLE
    scl AS SINGLE
    life AS SINGLE
    strafeCool AS INTEGER
END TYPE

TYPE BossObj
    active  AS INTEGER
    meshIdx AS INTEGER
    px AS SINGLE : py AS SINGLE : pz AS SINGLE
    vx AS SINGLE : vy AS SINGLE : vz AS SINGLE
    rx AS SINGLE : ry AS SINGLE : rz AS SINGLE
    drx AS SINGLE : dry AS SINGLE : drz AS SINGLE
    scl AS SINGLE
    life AS SINGLE
    hp        AS INTEGER
    phase     AS INTEGER
    fireTimer AS SINGLE
    moveTimer AS SINGLE
    targetY   AS SINGLE
    targetZ   AS SINGLE
    state     AS INTEGER
    warnTimer AS INTEGER
    chargeTimer AS SINGLE
    arcAngle    AS SINGLE
END TYPE

TYPE HttpResponse
    statusCode AS LONG
    bodyLen    AS LONG
    headerLen  AS LONG
END TYPE

TYPE CamFollow
    lagY        AS SINGLE
    lagZ        AS SINGLE
    fwdY        AS SINGLE
    fwdZ        AS SINGLE
    orbitMode   AS INTEGER
    angleLocked AS INTEGER
    orbitTheta  AS SINGLE
    orbitPhi    AS SINGLE
    orbitR      AS SINGLE
    turnY       AS SINGLE   ' the view's turn toward the look-ahead, pitch and yaw (radians; src/3d/camrig.bas)
    turnZ       AS SINGLE
END TYPE

' --- game objects ---
DIM SHARED player   AS GameObj
DIM SHARED enemies(1 TO MAX_ENEMIES) AS GameObj
DIM SHARED boss     AS BossObj

' --- display ---
DIM SHARED scrW AS SINGLE, scrH AS SINGLE
DIM SHARED backBuffer AS LONG
DIM SHARED fontPalette(0 TO 15) AS LONG
DIM SHARED planetImages(1 TO PLANET_COUNT) AS LONG
DIM SHARED planetNames(1 TO PLANET_COUNT) AS STRING
DIM SHARED planetCurrent AS INTEGER : planetCurrent = PLANET_COUNT
DIM SHARED planetNameIdx AS INTEGER : planetNameIdx = PLANET_COUNT
CONST SEQ_BG_PLANET = 0     ' a combat PLAY's bg=planet (the default): the level's planet ahead (planetN)
CONST SEQ_BG_WAYPOINT = 1   ' bg=waypoint: the giant the leg passes on the way (waypointN; #356, level 2's first combat)
DIM SHARED stageBgBody AS INTEGER   ' the body ahead in this combat (SEQ_BG_*, SEQ_BgBodyOf%)

' --- game object pools ---
DIM SHARED bullets(1 TO MAX_BULLETS)     AS GameObj
DIM SHARED asteroids(1 TO MAX_ASTEROIDS) AS GameObj
DIM SHARED powerups(1 TO MAX_POWERUPS)   AS GameObj
DIM SHARED ebullets(1 TO MAX_EBULLETS)   AS GameObj
DIM SHARED enemyFireTimer(1 TO MAX_ENEMIES) AS SINGLE

' --- game state ---
DIM SHARED score AS LONG
DIM SHARED highScore AS LONG
DIM SHARED stageKillTarget AS LONG : stageKillTarget = BOSS_TRIGGER
DIM SHARED stageKills AS LONG      : stageKills = 0
DIM SHARED lives AS INTEGER : lives = 100
DIM SHARED shipLives AS INTEGER : shipLives = 3
DIM SHARED tt AS SINGLE
DIM SHARED spawnTimer AS SINGLE
DIM SHARED camF AS CamFollow
DIM SHARED playerVY AS SINGLE, playerVZ AS SINGLE
DIM SHARED isManeuver AS INTEGER
DIM SHARED laserEnergy AS SINGLE : laserEnergy = 100.0
DIM SHARED fuelLevel AS SINGLE : fuelLevel = 100.0
DIM SHARED fuelStranded AS INTEGER
DIM SHARED runStranded AS INTEGER   ' -1 = the run ended stranded at a dock (game over says STRANDED, #277)
DIM SHARED runEgg AS INTEGER        ' -1 = an easter-egg run: a 1UP was collected (#378); no local high score, kept off the leaderboard (CR_EggRun, cleared by CR_ResetRun)
DIM SHARED scorePopTimer AS INTEGER, scorePopY AS SINGLE, scorePopVal AS LONG
DIM SHARED pupPopTimer AS INTEGER, pupPopY AS SINGLE, pupPopTxt AS STRING, pupPopPal AS INTEGER   ' power-up pop, apart from the kill pops (#183)
DIM SHARED hudFlashKind AS INTEGER, hudFlashTimer AS INTEGER   ' gauge (1 SH, 3 FU) a pickup just filled
DIM SHARED spawnFlashTimer AS INTEGER
DIM SHARED spawnFlashPX AS SINGLE, spawnFlashPY AS SINGLE, spawnFlashPZ AS SINGLE
DIM SHARED planetTimer AS INTEGER
DIM SHARED planetSeq AS INTEGER
DIM SHARED planetTick AS INTEGER
DIM SHARED planetR AS SINGLE
DIM SHARED planetDefDone AS INTEGER
DIM SHARED planetBgR AS SINGLE     : planetBgR = 3.0
DIM SHARED planetBgAlpha AS SINGLE : planetBgAlpha = 245.0
DIM SHARED planetBgX AS SINGLE, planetBgY AS SINGLE   ' where the body ahead was last drawn (the slingshot's giant starts there; #356)
DIM SHARED giantHidden AS INTEGER   ' --slingshot-dev, G: the waypoint giant not drawn (A/B)
DIM SHARED cinematicCamX AS SINGLE
DIM SHARED shipCinVX AS SINGLE
DIM SHARED cinematicFade AS INTEGER
DIM SHARED cinPhase AS SINGLE
DIM SHARED gameState AS INTEGER
DIM SHARED prevGameState AS INTEGER : prevGameState = -1
DIM SHARED gameOver AS INTEGER

' --- settings ---
DIM SHARED volMusic  AS SINGLE : volMusic  = 0.3
DIM SHARED volSfx    AS SINGLE : volSfx    = 0.9
DIM SHARED volSpeech AS SINGLE : volSpeech = 0.4
DIM SHARED settingNarration  AS INTEGER : settingNarration  = 1
DIM SHARED settingNarrSpeed  AS INTEGER : settingNarrSpeed  = 2   ' 1 SLOW, 2 NORMAL, 3 FAST (SPK_SetPreset)
DIM SHARED settingFullscreen AS INTEGER : settingFullscreen = 1
DIM SHARED settingNerf AS INTEGER
DIM SHARED godMode    AS INTEGER
DIM SHARED tutorialRun AS INTEGER   ' -1 while the isolated tutorial run is playing: no record, cannot be failed (GAME_StartTutorial, cleared by GAME_ResetState and SEQ_RewindToTitle)
DIM SHARED hudRetX AS SINGLE, hudRetY AS SINGLE   ' where HUD_Draw put the aim reticle this frame (the tutorial outlines it)
DIM SHARED debugMode  AS INTEGER

' --- options UI ---
DIM SHARED optSel      AS INTEGER
DIM SHARED optUpWas    AS INTEGER
DIM SHARED optDnWas    AS INTEGER
DIM SHARED optLfWas    AS INTEGER
DIM SHARED optRtWas    AS INTEGER
DIM SHARED optLfRpt    AS INTEGER
DIM SHARED optRtRpt    AS INTEGER
DIM SHARED optEscWas   AS INTEGER
DIM SHARED optAboutWas AS INTEGER
DIM SHARED optReturn   AS INTEGER   ' 0 = Settings opened from the title; else the in-run state (GS_PLAYING, GS_PLANET, GS_CINEMATIC, the dock, a crawl) whose pause dialog opened it
DIM SHARED optSavedImg AS LONG      ' the frame under the pause dialog, put back when Settings closes
DIM SHARED musHold     AS INTEGER   ' -1 while Settings is open mid-run: MUS_Fill makes only UI blips, music and narration stand still
DIM SHARED musHoldVol  AS SINGLE    ' gain of the UI blips under musHold: the volume of the Settings row being adjusted
DIM SHARED spkHold     AS INTEGER   ' -1 while the pause menu is up: SPK_Advance mixes no speech and SPK_Tick stands still, so narration resumes at the sample it stopped on (music keeps playing)

DIM SHARED thrusterScale AS SINGLE

' --- gameplay timers / misc ---
DIM SHARED levelNum      AS INTEGER
DIM SHARED levelType     AS INTEGER
DIM SHARED slgStartReq   AS INTEGER   ' -1: SEQ_Advance entered a slingshot PLAY; its first frame sets the stage up (src/state/slingshot.bas)
DIM SHARED slgLeadF      AS INTEGER   ' frames into the approach beat: a combat PLAY followed by a slingshot cleared, the moon ahead (SLINGSHOT_Lead); 0 = none
DIM SHARED slgFromLead   AS INTEGER   ' -1: the slingshot PLAY was entered from that beat (no starfield reset; it carries the moon and fades its HUD in)
DIM SHARED slgExitT      AS LONG      ' frames left of the crosshair's fade-in after a slingshot hands over to combat (SLG_ExitCross!); 0 = none
DIM SHARED astParsecs        AS INTEGER                          ' parsec display total for the asteroid stage HUD gauge
Const ASTFIELD_DURATION      = 120.0  ' tt-ticks to survive the asteroid stage (≈80s at 60fps)
DIM SHARED astFieldStart AS SINGLE
DIM SHARED astDestName   AS STRING
DIM SHARED astNmSndCool   AS INTEGER
DIM SHARED astIdleTimer   AS INTEGER
DIM SHARED astForceTarget AS INTEGER
DIM SHARED astSpawnXBias  AS SINGLE
DIM SHARED invTimer   AS INTEGER
DIM SHARED deathTimer AS INTEGER
DIM SHARED planetTransitionTimer AS INTEGER
DIM SHARED diffTime AS SINGLE
DIM SHARED diffScale AS SINGLE
DIM SHARED fTypeToMesh(0 TO 5) AS INTEGER
DIM SHARED waveType AS INTEGER, waveCount AS INTEGER, wavePrev AS INTEGER
DIM SHARED waveStageN AS INTEGER   ' waves spawned so far in this combat stage (wavetiming.bas)
DIM SHARED stageClearT AS LONG    ' frames into the clear-out after a combat stage's kill target (0 = not clearing)
DIM SHARED bossCfgHp AS INTEGER, bossMaxHP AS INTEGER, bossShieldT AS LONG
DIM SHARED bossModel AS STRING, bossMeshIdx AS INTEGER   ' the fight model= key (sequence.txt) and the mesh slot it picks (BHP_ModelMesh%)
DIM SHARED bossCfgIdx AS INTEGER   ' the fight's block in assets/config/bosses.ini (BCF_BossIdx%: 1 bastion, 2 hydra, 3 orbiter)
DIM SHARED bossAiNew AS INTEGER : bossAiNew = -1   ' the NEW boss behaviour (#432: station orbit, telegraphed line-up and burst, the charge); 0 = the OLD hunt and darts (--boss-dev B / --boss-dev old)
DIM SHARED held(0 TO 32767) AS INTEGER
DIM SHARED fireTimer AS SINGLE

' --- credits and upgrades (#268): src/gameplay/upgrades.bas owns the table; UPG_Apply
' sets the effect values below from the bought levels. Defaults are the level-0 values.
DIM SHARED credits       AS LONG
DIM SHARED creditsEarned AS LONG
DIM SHARED creditsSpent  AS LONG
DIM SHARED creditsWages  AS LONG       ' cantina wages not yet spent: never cashed in for score (credits.bas, #611)
DIM SHARED shiftPaidDock AS INTEGER    ' the dock (levelNum) that last paid a shift, 0 = none (#611)
DIM SHARED shiftPaidJobs AS INTEGER    ' the jobs it paid, a GIG_Bit% each: one paid shift of each per dock (#624)
DIM SHARED shiftJobsBefore AS INTEGER  ' the jobs paid at the docks before that one in this run, in the same way
DIM SHARED slipDecks     AS STRING     ' which payslip jokes have had their turn, kept in the settings file (giglogic.bas, #630)
DIM SHARED shiftJobsAll AS INTEGER     ' every job there is, the same way
DIM SHARED shieldMax  AS INTEGER : shieldMax  = 100
DIM SHARED laserMax   AS SINGLE  : laserMax   = 100.0
DIM SHARED laserRegen AS SINGLE  : laserRegen = 0.30
DIM SHARED fuelMax    AS SINGLE  : fuelMax    = 100.0
DIM SHARED fireCool   AS SINGLE  : fireCool   = 0.18
DIM SHARED shipMaxVel AS SINGLE  : shipMaxVel = 0.12
DIM SHARED gunShots   AS INTEGER : gunShots   = 1
DIM SHARED gunSpread  AS SINGLE
DIM SHARED armourMul  AS SINGLE  : armourMul  = 1.0
DIM SHARED regenEvery AS INTEGER   ' frames per shield point regained (0 = no regen)
DIM SHARED regenDelay AS INTEGER   ' frames without a hit before regen starts
DIM SHARED regenTick  AS INTEGER
DIM SHARED noHitFrames AS LONG
DIM SHARED tractorR    AS SINGLE, tractorPull AS SINGLE
DIM SHARED novaCharges AS INTEGER, novaMax AS INTEGER
DIM SHARED novaRadius  AS SINGLE, novaBossDmg AS INTEGER
DIM SHARED novaFxTimer AS INTEGER
DIM SHARED ablHintText AS STRING, ablHintTimer AS INTEGER   ' launch hint for a newly bought ability (abilities.bas)
DIM SHARED rollTimer   AS INTEGER, rollCool AS INTEGER, rollCoolMax AS INTEGER, rollDir AS INTEGER
DIM SHARED rollFrames  AS INTEGER : rollFrames = 20
DIM SHARED rollSpeed   AS SINGLE  : rollSpeed  = 0.32
DIM SHARED dockBgImg   AS LONG

' --- telemetry ---
DIM SHARED dbgTtyOK          AS INTEGER
DIM SHARED telemOn           AS INTEGER
DIM SHARED ioReadOnly        AS INTEGER   ' -1: no writable settings location, skip saving settings (#283)
DIM SHARED settingsDir       AS STRING    ' where sss_settings.ini lives; "" when ioReadOnly (#284)
DIM SHARED telemCsvDir       AS STRING    ' where sss_telemetry.csv is written at session end; "" = no local CSV (#284)
DIM SHARED telemCsvBuf       AS STRING    ' CSV rows waiting for the session-end write
DIM SHARED telemKills        AS LONG
DIM SHARED telemBossReached  AS INTEGER
DIM SHARED telemBossPhaseLog AS INTEGER
DIM SHARED telemDeathCause   AS STRING
DIM SHARED telemSession      AS STRING
DIM SHARED telemPlayerID     AS STRING
DIM SHARED leaderboardPlayerID AS STRING
DIM SHARED telemPlayerName   AS STRING
DIM SHARED telemConsent      AS INTEGER
DIM SHARED telemShotsFired   AS LONG
DIM SHARED telemShotsHit     AS LONG
DIM SHARED telemEscapes      AS LONG
DIM SHARED telemBatch        AS STRING  ' accumulates JSON objects for bulk HTTP POST
DIM SHARED telemBatchRows    AS LONG    ' rows in telemBatch, flushed at TELEM_MAX_ROWS
DIM SHARED telemT0           AS LONG    ' gameFrame at session start: ev_time and secs count frames from here, so scripted runs agree
DIM SHARED telemFlags        AS STRING  ' dev flags in use, comma-separated (empty in a release build)
DIM SHARED cliScoreBlock     AS STRING  ' the launch flag that keeps every score of this process off the online leaderboard (#619), "" = none
DIM SHARED telemRule          AS STRING  'the rule that decided telemOn when a flag was involved (#418), else empty
DIM SHARED telemExitReason   AS STRING  ' "death", "quit", "win", "stranded", "frames" or "restart" -- set before TELEM_SessionEnd
DIM SHARED telemStart        AS STRING  ' how the open session began: "new" (New Game), "scene" (--scene) or "lazy" (a row with no session, #548)
DIM SHARED telemLegFuel      AS SINGLE  ' fuel burned this leg (stage_clear telemetry, #277)
DIM SHARED telemLegFrames    AS LONG    ' frames flown this leg

' --- run mode (#559): Arcade or Story; Story progress itself is in src/sys/storylogic.bas ---
CONST MODE_ARCADE = 0
CONST MODE_STORY = 1
DIM SHARED runMode           AS INTEGER ' the mode of the run in progress (or the last one): MODE_ARCADE / MODE_STORY
DIM SHARED pendingMode       AS INTEGER ' the mode the title chose, held while the first-play tutorial gate runs
DIM SHARED runAttempt        AS LONG    ' Story: this attempt's number (story_attempts after it began); 0 in Arcade
DIM SHARED runResumedFrom    AS INTEGER ' Story: the dock this attempt resumed from, 0 = level 1 (and Arcade)
DIM SHARED runDeaths         AS LONG    ' Story: ships lost this attempt not yet added to story_deaths

' --- HTTP response (populated by HTTP_Pump after each transfer) ---
DIM SHARED httpLastResp    AS HttpResponse
DIM SHARED httpLastBody    AS STRING
DIM SHARED httpLastHeaders AS STRING
DIM SHARED httpLastTag     AS STRING

' --- leaderboard ---
Const LBRD_MAX = 10
DIM SHARED lbrdName(1 To LBRD_MAX)  AS STRING
DIM SHARED lbrdScore(1 To LBRD_MAX) AS LONG
DIM SHARED lbrdDiff(1 To LBRD_MAX)  AS STRING   ' the row's difficulty level (#102)
DIM SHARED lbrdCount  AS INTEGER
DIM SHARED lbrdPollDone AS INTEGER

' --- speech cues ---
DIM SHARED sSpkTitle    AS STRING
DIM SHARED sSpkGameOver AS STRING

' --- state-sub vars ---
DIM SHARED titleImg        AS LONG
DIM SHARED emperorImg      AS LONG
DIM SHARED introTimer      AS INTEGER
DIM SHARED emperorName     AS STRING
DIM SHARED empireName      AS STRING
DIM SHARED gameOverDelay   AS INTEGER
DIM SHARED escWas          AS INTEGER
DIM SHARED spaceWas        AS INTEGER
DIM SHARED pWas            AS INTEGER  ' title screen's own "start game" key debounce -- see GS_TITLE_Update
DIM SHARED crawlFFVolSave  AS SINGLE
DIM SHARED titleEscConfirm AS INTEGER
DIM SHARED titleConSel     AS INTEGER  ' COMMAND CONSOLE row the cursor is on (0 ABOUT .. 6 CANCEL)
DIM SHARED escCWas         AS INTEGER  ' ABORT MISSION dialog: C (controls) debounce
DIM SHARED escKWas         AS INTEGER  ' ABORT MISSION dialog: K (remap controls) debounce
DIM SHARED escSWas         AS INTEGER  ' ABORT MISSION dialog: S (settings) debounce
DIM SHARED escConfirm      AS INTEGER
DIM SHARED escYWas         AS INTEGER
DIM SHARED escNWas         AS INTEGER
DIM SHARED tabWas          AS INTEGER
DIM SHARED rWas            AS INTEGER
DIM SHARED camUpWas        AS INTEGER
DIM SHARED camDnWas        AS INTEGER
DIM SHARED cliScene        AS STRING
DIM SHARED cliSceneType    AS STRING
DIM SHARED cliGateTutorial AS INTEGER  ' --gate-tutorial (dev): the first-play tutorial gate stays on under --input-script and --scene
DIM SHARED cliBackdropDev  AS INTEGER  ' --backdrop-dev (dev): painting coordinates under the mouse, R reloads assets/backdrops.txt
DIM SHARED cliExplosionDev AS INTEGER  ' --explosion-dev (dev): Z cycles, X detonates, C reloads assets/explosions.txt, V stress test, in play
DIM SHARED cliThrusterDev AS INTEGER  ' --thruster-dev (dev): [ ] pick a row, , . nudge it, V A/B, F1 knob key, \ reloads and / saves assets/config/thruster.ini, in play
DIM SHARED cliSlingshotDev AS INTEGER  ' --slingshot-dev (dev): in the moon slingshot, K switches its sound between the new and the old (#356); L sets the loops one short of a 1UP; D hides and shows the waypoint giant
DIM SHARED cliPupDev      AS INTEGER  ' --pup-dev (dev): P spawns the selected kind ahead of the ship, Y picks the next kind, K A/B the pickup sound, in play (#510)
DIM SHARED pupSfxOld      AS INTEGER  ' -1 while --pup-dev has pickups play the old UI chime
DIM SHARED pupDevKind     AS INTEGER  ' the kind --pup-dev previews
DIM SHARED cliEnemyDev AS INTEGER  '--enemy-dev (dev): T picks an enemy type, F a value, - and = nudge it, L reloads assets/config/enemies.ini, in play
DIM SHARED cliBossDev AS INTEGER  ' --boss-dev [old] (dev): in a boss fight B switches the NEW/OLD boss behaviour, R reloads assets/config/bosses.ini (#432)
DIM SHARED cliCamDev AS INTEGER    ' --cam-dev (dev): the camera readout in play (view yaw, pitch, roll, FOV, frame jump, the ship's screen offset); L reloads assets/config/camera.ini (#541)
DIM SHARED cliSpeechDev    AS INTEGER  ' --speech-dev (dev): live A/B toggles for the voice (#236), I G B H M O [ toggle, U says the test line, J cycles the preset
DIM SHARED cliNarDialogue  AS INTEGER  ' --narrator-dev (dev): crawl paragraphs alternate between the narrator characters (#501)
DIM SHARED cliExplode      AS STRING   ' --explode name@frame,...: spawn these explosions ahead of the ship on those frames
DIM SHARED cliCrawls       AS INTEGER  ' --crawls: open the crawl browser instead of the game
DIM SHARED cliFrames       AS LONG     ' --frames N: quit after N frames (0 = never)
DIM SHARED benchPath       AS STRING   ' --bench <file> (dev): write the per-phase frame-time table here at the end of a --frames run (src/sys/bench.bas)
DIM SHARED cliRealtime     AS INTEGER  ' --realtime: keep the 60 fps throttle in scripted runs (recordings)
DIM SHARED cliSeed         AS LONG     ' --seed N: fixed RNG seed (when cliSeedSet)
DIM SHARED cliSeedSet      AS INTEGER
DIM SHARED cliSettingsDir  AS STRING    ' --settings-dir <path>: pin the settings location (dev builds only)
DIM SHARED cliCredits      AS LONG     ' --credits N: every run starts with N credits (testing the dock)
DIM SHARED cliShips        AS LONG     ' --ships N: start with N ships (testing: quick game over)
DIM SHARED cliShields      AS LONG     ' --shields N: start with N shield points (testing: damaged shields at the dock)
DIM SHARED cliFuel         AS LONG     ' --fuel N: start with N fuel (testing: a stranded dock)
DIM SHARED cliGigGap       AS LONG     ' --gig-gap N: --scene dishes or cantina pays as if the next jump were N credits short (#271)
DIM SHARED cliPup          AS STRING   ' --pup kinds: place these power-ups once play starts (screenshots, #183)
DIM SHARED cliPilot        AS STRING   ' --pilot-dev profile (clean, average, sloppy): the fuel-profile pilot aims in open flight and flies the slingshot (#539)
DIM SHARED gameFrame       AS LONG     ' frames since the main loop started (input scripts, --frames)
DIM SHARED cliShotAt(1 TO 64) AS LONG    ' --screenshot-at N,N,...: frames to save as shot-<N>.png
DIM SHARED cliShotN        AS INTEGER
DIM SHARED unFromSettings  AS INTEGER  ' -1 = username screen entered from settings (return to GS_OPTIONS)
DIM SHARED unSavedName     AS STRING   ' name saved on entry from settings; restored on cancel
DIM SHARED unCursorPos     AS INTEGER  ' raw-string cursor position (0 = before first char)
DIM SHARED unScrollOff     AS INTEGER  ' raw-string scroll offset for input box display
DIM SHARED unBlinkN        AS LONG     ' frames since the last edit; drives the input-box cursor blink

' --- boss phase tickables (populated by SEQ_Advance from sequence.txt mus=/speech=/attack=/seek= CSV) ---
DIM SHARED bossMusList$(0 To 7)
DIM SHARED bossMusCnt        AS INTEGER
DIM SHARED bossSpeechList$(0 To 7)
DIM SHARED bossSpeechCnt     AS INTEGER
DIM SHARED bossAttackList$(0 To 7)       ' attack= pool (#26): laser / spore / cut / devour; see attacks.bas
DIM SHARED bossAttackCnt     AS INTEGER
DIM SHARED bossSeekStr       AS SINGLE   ' bullet homing strength per frame (0=straight, >0=curves)

' --- debug ---
DIM SHARED dbgOverlay  AS INTEGER
DIM SHARED dbgGraveWas AS INTEGER
DIM SHARED dbgTraj    AS INTEGER
DIM SHARED dbgF9Was   AS INTEGER
DIM SHARED dbgT0       AS DOUBLE
DIM SHARED dbgMlogPath AS STRING    ' SSS_MILESTONE_LOG file ("" = off), see DBG_MilestoneInit
DIM SHARED dbgMlogState AS INTEGER, dbgMlogSeq AS INTEGER
DIM SHARED dbgMlogNarr AS INTEGER   ' crawl paragraphs already logged (crawlSaidCount), see DBG_MilestoneNarr

' --- engine / render ---
DIM SHARED vpMat AS E3D_Matrix4
DIM SHARED boxLib(1 TO MESH_COUNT) AS E3D_AABB
DIM SHARED astShapeMesh(0 TO AST_SHAPES - 1) AS Integer   ' mesh slot of each asteroid shape
DIM SHARED cam          AS E3D_Camera
DIM SHARED projMat      AS E3D_Matrix4
DIM SHARED viewMat      AS E3D_Matrix4
DIM SHARED objMat       AS E3D_Matrix4
DIM SHARED pPos         AS E3D_Coord
DIM SHARED pRot         AS E3D_Coord
DIM SHARED thrusterLight AS E3D_Coord
DIM SHARED pupLight     AS E3D_Coord   ' power-ups are lit from the camera side so each reads at a glance (#183)
DIM SHARED eLitDir      AS E3D_Coord
DIM SHARED lightDir     AS E3D_Coord
DIM SHARED meshLib(1 TO MESH_COUNT) AS E3D_Mesh
