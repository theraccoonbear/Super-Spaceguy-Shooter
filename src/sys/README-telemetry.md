# Telemetry and leaderboard (`src/sys/telemetry.bas`, `src/sys/lbrd.bas`)

## What problem it solves

The author wants aggregate, anonymous gameplay data (where do players die, how far do they get, does the difficulty ramp feel right) without collecting anything personally identifying, and an optional online leaderboard. `telemetry.bas` always logs events locally to CSV, and if a backend is configured and the player has consented, also batches them and POSTs them to the project's [Cloudflare Worker backend](../../server/) via [`http.bas`](README-http.md). `lbrd.bas` is the read side: it polls and parses the top-scores leaderboard for display on the title screen.

## Consent and configuration flow

1. **Backend configuration** (developer-side, not player-side): `assets/.env` (gitignored, one `KEY=value` per line) provides `DB_URL` and `DB_KEY`, embedded into the binary at build time via `$EMBED:'assets/.env':'ENVCONFIG'` and loaded by `TELEM_LoadCredentials` at startup. Empty or absent `assets/.env` means `DB_URL`/`DB_KEY` stay empty strings and **all network telemetry is compiled-in but inert**: events still get written to the local CSV, nothing goes over the network. CI writes its own `assets/.env` from repository secrets at build time. A QBooster build also writes the non-secret `BUILD_OS`, `BUILD_ARCH`, `BUILD_TARGET` and `BUILD_CC` lines there for `system_info` (see [System info](#system-info-and-frame-time-550)); unknown keys are ignored.
2. **Player consent** (runtime, per-install): on first launch (if telemetry isn't disabled via `--no-telem`), `src/state/consent.bas` shows a one-screen disclosure (`GS_CONSENT`) saying the game sends anonymous gameplay and system data (OS, screen, FPS), with no personal info, files or IP addresses, before anything is sent. SPACE consents for this session only; `S` saves `telem_consent=1` to `sss_settings.ini` so it never asks again; ESC disables telemetry for the session (`telemOn = 0`).
3. **Player identity**: a random UUID (`telemPlayerID`, `TELEM_NewUUID$` in `telemetry.bas`) is generated once and persisted in `sss_settings.ini`. This is the only per-player identifier, and it isn't tied to anything outside the local settings file. A player-chosen callsign (`telemPlayerName`, `src/state/username.bas`) is also collected, but only for on-screen leaderboard display, not as an analytics ID.
4. **CLI override**: `--no-telem` disables telemetry (and skips the consent prompt) for a single session regardless of saved consent. Nothing else turns it off (#550): dev, cheat and test flags (every `--...-dev` flag, `--god`, `--nerf`, `--scene`, `--bench`, `--input-script`, `--explode`, `--seed`, `--frames`, `--credits`, `--ships`, `--shields`, `--fuel`, `--pup`, `--screenshot-at`, `--leaderboard-file`; `CLI_DevFlags$` in `src/sys/cliflags.bas`, listed in [docs/cli.md](../../docs/cli.md)) leave it on and are named in `session_start`'s `flags=`, so those sessions can be left out of an analysis. Their rows are sent like any other's, but only with consent: `TELEM_Row` adds a row to the network batch only when `telemConsent` is set (the data notice OKed this launch, or saved), so a `--scene` run, which skips the notice, on an install that never OKed it keeps its rows in the local CSV. `--telem` is accepted and changes nothing; `--no-telem` wins over it. With `--debug` a line says which rule decided. Automated runs pass `--no-telem` (render tests, `tools/dev bench`, `record`, `headless` without `--telem`) or refuse a binary built with `DB_URL` (playthrough, tutorial runs, `tests/telem_csv`).

## Event schema

Every event goes through `TELEM_Row(event$, data$)`, which:
- Buffers a CSV row in memory (`telemCsvBuf`); `TELEM_FlushCsv` writes the buffer to `sss_telemetry.csv` in the launch folder (`telemCsvDir`; no CSV when it is not writable or under `--no-telem`) at every mid-session flush (see [Mid-session flushes](#mid-session-flushes-561): the periodic one, a phase start, planet arrival (`stage_clear`), dock (`dock_visit`), a wave spawn and the page being hidden), from `TELEM_SessionEnd` (the same moment the network batch goes out, so also on window close or title QUIT via `GAME_Quit`) and on a `--frames` exit, so a crash or kill loses only the rows since the last of those. Row format: `time,session,event,data` (`time` = seconds since local midnight (`Int(Timer)`, wall clock, local file only; not a frame count, so a run after midnight starts near 0), `session` = the `YYYYMMDDHHMMSS` time the session began, never empty (see [Sessions](#sessions-548)), `data` = pipe-separated `key=value` pairs).
- If `DB_URL` is set, also appends a JSON object to an in-memory batch (`telemBatch`) via [`json.bas`](../sys/json.bas)'s minimal encoder, sent as POSTs of at most 1000 rows (and about 100 KB) each: a full chunk goes out as soon as it fills, what is pending at each mid-session flush (when the rate gate allows), and the rest when the session ends. In the JSON, `ev_time` is whole seconds since the session started, counted in frames at 60 a second so a scripted run agrees at any speed (`session_start` is 0, never the time of day), which is the integer the Worker requires.

Where it happened: `enemy_killed`, `powerup_collected`, `powerup_missed`, `enemy_escaped`, `fuel_exhausted`, `player_damaged`, `player_death`, `boss_reached`, `boss_phase`, `boss_defeated`, `boss_end` and `session_end` end with `chapter=N|stage_kills=K|stage_target=T` (`TELEM_At$`: `levelNum`, and the kills made of the kills the stage needs); `upgrade_bought` carries `chapter`, and the dock purchases and `stage_clear` already had their own.

Events fired today (see call sites in `gameplay/`, `state/`, `sys/sequence.bas`): `session_start` (followed by `system_info`, see [System info and frame time](#system-info-and-frame-time-550); player_id, version, build, nerf, difficulty: the run's difficulty level from `assets/config/difficulty.ini`, e.g. `easy`, `normal`, `hard`; flags: the dev flags in use, comma-separated from `god`, `nerf`, `scene`, `credits`, `ships`, `shields`, `fuel`, `pup`, `pilot` for `--pilot-dev`, `boss` for `--boss-dev`, `seed`, `script` for `--input-script`, so test and cheat sessions can be told apart; empty in a normal session, and always empty in a release build, where those flags are compiled out; scene: the `--scene` name for a session started by one, else empty; start: how the session began, `new`, `scene` or `lazy`, see [Sessions](#sessions-548); mode: `arcade` or `story` (#559); attempt: the Story attempt number, `story_attempts` after it began, 0 in Arcade; resumed_from: the dock a Story attempt resumed from, 0 for level 1 and in Arcade), `enemy_killed`, `powerup_collected` (kind: points, shield or fuel; amount applied, 0 when the gauge was full and it paid score instead; score, shield, fuel, wave), `powerup_missed` (kind, wave: a power-up drifted past uncaught), `enemy_escaped`, `fuel_exhausted` (also `phase`, the phase it happened in, `frames_into_phase` and that phase's `boost_frames`; see below), `player_damaged`, `player_death`, `boss_reached`, `boss_phase`, `boss_defeated`, `boss_end` (see "Boss fights" below), `upgrade_bought` (item, level, price, credits_left; one per dock purchase), `fuel_bought` (amount, price, unit, mult, chapter, credits_left: fuel bought by the amount at a dock, `unit` the price per unit after the chapter's surcharge `mult`), `shield_bought` (amount, price, chapter, credits_left), `stage_clear` (chapter, fuel_used, seconds, fuel_left, credits, quote: once per planet arrival; `quote` is the fuel the dock quoted for the leg (see below); `fuel_used` and `seconds` cover the leg since the last dock or the start, and `fuel_used` counts what the leg burned even after the tank ran dry, for fitting the fuel need in `assets/config/economy.ini`), `credits_earned` (earned, spent, left: the credits unspent at the end, before any cash-out, cantina wages included in all three (#611); logged just before `session_end`), `dock_visit` (see below), `credit_bonus` (credits, rate, points, score; once per run that ends in a win, a death or stranded, when leftover credits become score; `credits` leaves out unspent cantina wages, which earn no points, #611), `ship_bonus` (ships, rate, points, score; once per run that ends in a win, right after `credit_bonus`: every ship left, the one flying included, becomes `rate` points (`ship_bonus` in `assets/config/economy.ini`), and `score` includes them; #494), `run_stranded` (chapter, fuel, need, credits, fuel_price: the run ended at a dock where the tank plus every unit the credits buy falls short of the launch minimum, `need` (`SUP_LegGate!`, #592; the full quote in older rows); logged before the cash-out, and `session_end` then has `exit=stranded`), `ship_burned` (chapter, fuel, need, credits, ships_left: stranded at a dock with a spare ship, the player answered BURN and gave one ship up for a fresh one with a full tank; `fuel` is what the burned ship had, `ships_left` the ship count after the burn as the HUD shows it, the ship flying included; the run goes on, so no cash-out or `session_end`, #497), `shift_end` (a cantina shift at a dock ended, #611: chapter; job, `dishes` or `ride`; from: `board` (from the room, by the board or the cook) or `stranded`, the whole visit when it came from the stranded dialog's WORK A SHIFT; end: `done` or `quit`, clocked out of; secs worked, counted in frames; handled, the plates in the whole shift or the items in the delivery bag, and broken, or spilled; gap: the credits missing for the launch minimum when it began, 0 when not stranded; pay, 0 for `quit`; credits after it; the ride (#624) adds warm, the food's warmth of 100, crashes, skids, late, 1 when the clock ran out, and stars, 0 for `quit`. `--scene cantina`, `--scene ride` and `--scene dishes` pay nothing and log none), `perf` (frame-time stats, just before `session_end`, see below), `story_saved` (chapter, credits, score, fuel, shields, lv: a Story dock was launched, or paid a cantina shift (#611), and its arrival snapshot, plus any wages, became that dock's save, the loadout the next attempt resumes with; lv its upgrade levels in UPG_* order, #559), `session_end` (exit: `death`, `quit`, `win`, `stranded`, or for a session nobody ended `frames` (a `--frames` exit) or `restart` (a New Game or the tutorial began while it was open); score, kills, wave, boss, shots, hits, misses, escapes; secs: seconds since the session started, counted the same way as `ev_time`, pauses included; the chapter and stage progress, and for `exit=quit` also `state`, the `GS_*` screen it happened in; last, `egg`: 1 for an easter-egg run, else 0). `TELEM_SessionEnd` is idempotent (guarded on `telemSession` being non-empty) since it can be reached from more than one exit path.

### Sessions (#548)

Every row carries a session id, and every session opens with `session_start` and closes with `session_end`:

- **New Game** (`GAME_NewGame`) and a **Story attempt** (`GAME_NewStory`, #559) call `TELEM_SessionStart`: `start=new`, `scene` empty; a Story attempt says `mode=story`, its `attempt` and `resumed_from`.
- **`--scene playingN`, `slingshotN`, `bossN`, `dockN`** (`sss.bas`) call `TELEM_SceneStart` before the scene's first `SEQ_Advance`: `start=scene`, `scene=<name>`. Other scenes (title, crawls, the emperor card) start no session; if play follows, the guard below opens one.
- **The guard:** `TELEM_Row` opens a session itself (`TELEM_SessionOpen "lazy"`) when it finds none, so no path can log a row with an empty id. `start=lazy` marks a start path that forgot to begin one, or a row logged after its session ended. A lazy session does not reset the run's counters; its `secs` count from the row that opened it.
- **The tutorial** logs nothing and opens no session (`tutorialRun`).
- **Ends:** death, a win, stranded and a pause-menu quit end the session as before. A session still open when the window closes or the title quits (`GAME_Quit`), when `--frames` runs out, or when a New Game or the tutorial begins, ends there through `TELEM_EndOpen` as `exit=quit`, `exit=frames` or `exit=restart`.
- **No score post** for a session that did not start as `new`, or that ended as `frames` or `restart`: a scene run never reaches the leaderboard. Its rows still go into the network batch when `DB_URL` is set, telemetry is on and the player has consented, marked by `flags` and `start`.
- **No score post from dev-flag launches** (#619): when the launch line holds a flag that can affect play (`CLI_ScoreBlock$`, kept in `cliScoreBlock` for the whole process), no run of that process posts to `/scores`. Its telemetry rows are sent as usual.
- **No score post in Story** (#559): a Story attempt (`mode=story`) never posts to `/scores`, and never sets the local best (`SEQ_SaveHighScore`); Arcade stays the only competitive mode. `TELEM_ScoreSkip$` decides every skip and returns the reason the `--debug` line names (`story` first).

Before #548 the `--scene` starts logged their rows with an empty session column and no `session_start` or `session_end`.

### Per-leg counters and schema version (#387)

`session_start` ends with `tv=9` (the telemetry schema version; 9 added the ride's keys to `shift_end`, #624; 8 added `boss_end` and the `boss` flag, and made `player_death`'s `boss` mean a death in a boss fight, #432; 7 added `shift_end` and `cantina` in `dock_visit`'s `seen`, and took wages out of `credit_bonus`, #611; 6 added `mode`, `attempt` and `resumed_from`, #559; 3 added `scene` and `start`, #548; 4 added the `system_info` and `perf` rows, #550; 5 added `system_info`'s `arch` and `target` and its build-time `.env` overrides, #555). A leg runs from the run start or a dock to the next planet arrival; its counters are appended to `stage_clear` and, for the unfinished last leg, to `session_end`, then reset. Everything is counted in frames and events, never wall time, so the determinism check can diff the CSV. The counters live in `telemetry.bas` and the game reaches them through `TELEM_NoteFire`, `TELEM_NoteRoll`, `TELEM_NoteNova`, `TELEM_NoteDodge`, `TELEM_NoteRegen`, `TELEM_NoteArmour` and `TELEM_NovaKill`.

| Field | Meaning |
|---|---|
| `fire_f` | frames with fire held in play |
| `starve_f` | of those, frames with the gun ready but the laser below its shot cost |
| `starve_n` | starved episodes (consecutive starved frames; ends on release or a shot) |
| `lshots`, `lhits` | shots fired and hit this leg |
| `roll_have` | 1 when the evasive roll is owned |
| `roll_n` | rolls started |
| `roll_lock` | roll presses with the upgrade not owned |
| `roll_cool` | roll presses refused while rolling or cooling |
| `dodge` | hits the roll avoided; frames in a row from a per-frame source (spore, cut) count once |
| `nova_max` | nova charges the upgrade holds (0 = not owned) |
| `nova_n` | novas fired |
| `nova_dry` | presses with the upgrade owned and no charge left |
| `nova_kills` | ships downed by a nova; their `enemy_killed` rows end with `src=nova` |
| `regen` | shield points restored by shield regen |
| `armour_saved` | collision damage absorbed by hull armour |

`player_death` also carries `nova_left` (charges left) and `roll_ready` (1 when the roll is owned and cooled down). The longest payloads (every counter at its maximum) are about 480 characters for the leg-summary rows and 620 for `dock_visit`, checked by `death_telem_test` against the Worker's 1024-character cap. The expected key lists of the payloads are in `tests/input/telemetry_rows.txt`, which `death_telem_test` checks the builders against.

### Boss fights (#432)

A boss fight opens at `boss_reached` and closes with one `boss_end` row: when the boss is beaten (`result=kill`, right after `boss_defeated`), or when the run ends during it (`result=death` when the last ship is lost in it, `result=quit` otherwise, logged by `TELEM_SessionEnd` before `credits_earned`, `perf` and `session_end`). Everything is counted in frames and events, never wall time.

| Field | Meaning |
|---|---|
| `boss` | the fight's model: `bastion` (level 3), `hydra` (level 5) or `orbiter` (level 6) |
| `result` | `kill`, `death` or `quit` |
| `frames` | frames of the fight, from the boss appearing to its end (pauses excluded) |
| `hits_taken`, `shield_lost` | hits on the ship and the shield they cost (after hull armour; counted under `--god` too) |
| `ships_lost` | ships lost during the fight |
| `hits_landed` | player shots that hit the boss outside its phase shield |
| `charges`, `charge_hits`, `charges_dodged` | charges the boss started, the ones that hit the ship and the ones it dodged |
| `phase` | the phase reached |
| `ai` | `new` (the behaviour since #432), or `old` under `--boss-dev` (the A/B) |

It ends with `chapter`, `stage_kills` and `stage_target` like the other in-flight rows. `player_death`'s `boss` field is `1` when the death came during a boss fight and `0` otherwise; before #432 it stayed `-1` for the rest of the run once a boss had been reached (`session_end`'s `boss` still means "a boss was reached in this run"). A `player_death` with `cause=boss_charge` was a boss's charge. `tools/dev boss` reads `boss_end` rows to compare the NEW and OLD behaviour (see [docs/testing.md](../../docs/testing.md#boss-fights)).

### Dock visits and the unspent-credit fix (#387)

`dock_visit` is logged once per dock as the visit ends: `exit=launch` when the player leaves, `exit=stranded` when the stranded dialog is answered (credits_out is then the credits before the cash-out). A run quit from the pause menu while docked ends with `session_end exit=quit state=GS_DOCK` and no `dock_visit` (`state=GS_CANTINA` in the cantina). A cantina visit is part of the dock visit: `secs` leaves out the time in there, and `credits_out` includes the wages, which are in `shift_end`. The tallies are `Dim Shared` values in `src/state/docklogic.bas` (no TELEM calls there, so `dock_test` checks them); `dock.bas` passes them to `TELEM_DockVisit`.

| Field | Meaning |
|---|---|
| `chapter` | the chapter whose dock it is |
| `credits_in`, `credits_out` | credits on arrival and on leaving |
| `spent_upg`, `spent_fuel`, `spent_shield` | credits actually taken for upgrades, fuel and shield repairs |
| `secs` | seconds in the dock, counted in frames |
| `exit` | `launch` or `stranded` |
| `bought` | `key:count` list of purchases: `refuel`, `repair`, then the upgrade keys (`laser`, `cannon`, ...) |
| `denied` | the same, for purchases refused for lack of credits |
| `afford` | upgrade keys whose next level costs no more than `credits_out` and which were not bought this visit |
| `seen` | rows the cursor visited, in list order (`cantina` for the CANTINA row) |
| `lv` | the upgrade levels leaving the dock, comma-separated in `UPG_*` order (`UPG_LevelsStr$`) |
| `quote` | the fuel the dock quotes for the next leg (`SUP_LegNeed!`, the NEXT JUMP: ABOUT figure), one decimal; the next `stage_clear` repeats it (#539) |

Counts in `bought` and `denied` top out at 99. `credits_earned.left` is the unspent amount: `CR_CashOut` zeroes `credits` before `session_end`, so `TELEM_CreditBonus` records what was held and `credits_earned` reports that.

### Fuel per phase (#539)

A leg's fuel is split by phase, so the fuel economy (the dock's quote, `fuel_margin`, the tank sizes) can be set from what each part of a level burns. A phase is one `PLAY` task (`combat`, `slingshot`, `boss`, `asteroid`), and the approach beat that ends a combat before the moon slingshot is a phase of its own, `lead`. `SEQ_Advance` ends the open phase and starts the next `PLAY`'s; `boss.bas` ends the combat and starts `lead` when the beat begins; a run that ends in flight (death, quit) ends its phase in `TELEM_SessionEnd`. Every frame of flight in the phase (the ship alive, `GS_PLAYING`) reports its burn through `TELEM_PhaseFrame`: open flight from `playing.bas` (`PLAYER_FuelBurn!`: `FUEL_DRAIN`, plus `FUEL_DRAIN_BOOST` while `isManeuver`), the slingshot from `SLINGSHOT_Fuel` (its wormhole, dive and exit frames burn nothing but still count as frames). Fuel is counted under god mode and past an empty tank, as `stage_clear`'s `fuel_used` is. A tutorial run has no phases.

`phase_end`, one row per phase as it ends:

| Field | Meaning |
|---|---|
| `chapter` | the level (`levelNum`) the phase is in |
| `phase` | `combat`, `lead`, `slingshot`, `boss` or `asteroid` |
| `seq` | the `PLAY` task's index in the sequence (the beat has its combat's) |
| `end` | why it ended: `next` (the sequence moved on: the next `PLAY` or the arrival), `lead` (the combat's approach beat began), `run_end` (the run ended inside it) |
| `fuel_start`, `fuel_end` | the tank at the phase's start and end, one decimal (god mode keeps it full) |
| `fuel_used` | the fuel the phase burnt, one decimal |
| `frames` | frames of flight in it (60 a second) |
| `boost_frames` | of those, frames manoeuvring (`isManeuver`: the ship still moving, so a tap counts for the frames it drifts after) |
| `kills` | ships downed in it |
| `loops`, `dives`, `steer_frames`, `outcome` | slingshot only: wormhole loops, moon dives, frames steering in the well (its `boost_frames`) and the last outcome (`success`, `dive`, `wormhole` or `none`) |

`fuel_exhausted` names the phase (`none` outside one), `frames_into_phase` and the phase's `boost_frames` so far. The quote: `dock_visit` carries `quote`, the fuel the dock quoted for the next leg (`SUP_LegNeed!`), and that leg's `stage_clear` repeats it, so quote and burn sit in one row. The first leg of a run has no dock; it gets what a dock would quote for it at the run's start (and a `--scene playingN` or `slingshot` start gets its whole level's). Dev builds also write one line per phase to the milestone log (`SSS_MILESTONE_LOG`, `src/sys/debug.bas`): `<frame> FUEL phase=<phase> chapter=<n> used=<fuel> frames=<n> boost=<n> kills=<n>`, plus `loops=<n> dives=<n>` for the slingshot; the playthrough and tutorial runners skip these lines. `tools/dev fuel` reads them (see [Fuel profiles](../../docs/testing.md#fuel-profiles)), and `tests/fuel_phase_test.bas` checks the accounting.

### System info and frame time (#550)

Two rows describe the machine, so a report of slow play or a crash can be tied to a platform, and frame time can be tuned on slow machines. Neither carries a hostname, user name, path, IP or MAC address, serial number, locale, or device name: every value is a number or a word from the fixed lists below, and `SYS_Clean$` (`src/sys/sysinfo.bas`) keeps only letters, digits and `. _ -` in the free-form ones (`container`, `commit`, `cc`, and `os`, `arch` and `target` when they come from the `.env`), at most 32 characters.

`system_info` follows every `session_start`. Its first part is built once at startup by `SYS_Info$` (`src/sys/sysinfo.bas`, after the screen, audio and controllers are up) and handed to `TELEM_SetSystem`; the settings part is read when the session opens.

Build keys (#555): QBooster's `_OS$` says `[LINUX][64BIT]` on every non-Windows target, so a QBooster build also writes four non-secret lines into the embedded `.env`: `BUILD_OS`, `BUILD_ARCH`, `BUILD_TARGET` and `BUILD_CC`. `TELEM_LoadCredentials` reads them into `envBuildOs`, `envBuildArch`, `envBuildTarget` and `envBuildCc`, and each one that is set replaces the field below it would otherwise come from. A build without them (any qb64pe build) logs exactly the fields it did before: `arch` and `target` are left out rather than logged empty, because every other value in the row is non-empty and an absent key already says "not set".

| Field | Meaning |
|---|---|
| `os` | `windows`, `linux`, `macos` or `other`, from `_OS$`; in a build whose `.env` sets `BUILD_OS`, that value (QBooster: `windows`, `linux`, `macos`, `ios`, `android`, `web`, `switch`, `vita`, `wiiu`, `steamdeck`) |
| `bits` | `32` or `64`, from `_OS$`; with `BUILD_ARCH` set, 32 for `x86`, `armv7`, `wasm32` and `ppc` (the Wii U's 32-bit PowerPC) and 64 for anything else (`x86_64`, `arm64`, an unlisted name) |
| `arm` | 1 on an ARM build (`_OS$` says ARM; with `BUILD_ARCH` set, a name starting `arm` or `aarch`) |
| `arch` | `BUILD_ARCH` (`x86_64`, `arm64`, `x86`, `armv7`, `ppc`, `wasm32`); left out when the key is absent |
| `container` | `dev` in the `tools/dev` container (it sets `SSS_DEV_CONTAINER=1`), `other` in another Podman or Docker container (`/run/.containerenv`, `/.dockerenv`), else `none` |
| `ci` | 1 when the `CI` environment variable is set (and not `false` or `0`) |
| `commit` | `BUILD_COMMIT$`, the short commit the binary was built from |
| `cc` | the toolchain: `BUILD_CC` from the `.env` when set (QBooster writes `qbooster-<12-char commit>`, optionally `-dirty`), else `BUILD_CC$`: `qb64pe-<version>` (from the QB64-PE install, `unknown` when it can't be read), or whatever `SSS_TOOLCHAIN` names at build time; `tools/make-version.sh` writes it |
| `target` | `BUILD_TARGET`, the artifact flavour (`sss-macos`, `sss-linux-x86_64`, `sss-apk`, `web-jspi`, `libretro`, `host`, ...); left out when the key is absent |
| `net` | 1 when the build has telemetry credentials (`DB_URL`), 0 for a no-credentials build (local, CI) |
| `desk` | the desktop resolution, `WxH` (`_DESKTOPWIDTH`, `_DESKTOPHEIGHT`) |
| `scr` | the game's screen, `WxH` (320x240; the window or fullscreen scales it) |
| `snd_rate` | the audio device's sample rate (`_SNDRATE`); 0 when no audio device opened |
| `devices` | input devices `_DEVICES` reports (keyboard and mouse included) |
| `pad` | 1 when a gamepad was picked at startup |
| `pad_layout` | its button layout: `xpad`, `bt`, `web` (a browser's standard numbering), `unknown`, or `none` with no pad |
| `fs` | the fullscreen setting (1 on, 0 windowed) |
| `vol_music`, `vol_sfx`, `vol_speech` | the volumes, in percent |
| `narr`, `narr_speed` | the narration setting and its speed (1 slow, 2 normal, 3 fast) |

The difficulty and the dev flags are already in `session_start`. The frame rate is fixed: `_LIMIT 60`, no vsync setting.

`perf` is logged once per session, just before `session_end`, when the session measured any frame. The main loop reads `Timer(0.001)` twice a frame (`TELEM_PerfFrameStart` at its top, `TELEM_PerfFrameWorked` before `_LIMIT`); `TELEM_PerfAdd` adds each frame to a few sums and a 101-bucket histogram, so the cost per frame is a handful of additions. Every frame while the session is open counts, menus and the dock included. These are wall-clock figures, so the determinism check (`tests/playthrough/determinism.sh`) leaves `perf` and `system_info` out of its diff.

| Field | Meaning |
|---|---|
| `frames` | frames measured |
| `fps` | frames per second over the measured gaps between frame starts, one decimal |
| `busy_avg` | the average work per frame in ms (loop top to the frame limiter, so sleep and `_DISPLAY` are not in it), one decimal |
| `busy_p95` | the 95th percentile of that, in whole ms rounded up (the upper edge of its 1 ms bucket; 100 = 100 ms or more) |
| `busy_max` | the worst frame's work, ms |
| `over` | frames whose work took more than 16.7 ms, the 60 fps budget |
| `gap_max` | the longest gap between two frame starts, ms |
| `late` | gaps over 25 ms: frames that missed a 60 Hz tick |
| `paced` | 1 when `_LIMIT 60` held the rate, 0 in a scripted run going flat out (its `fps` is then not a frame rate) |

The consent screen (`src/state/consent.bas`) speaks of anonymous gameplay data; these two rows describe the machine and its performance as well.

### Mid-session flushes (#561)

A browser tab or phone page closed mid-level never reaches session end, so the rows logged so far go out during play too. `TELEM_FlushPoint` writes the CSV buffer and, when the network gate allows, posts the pending batch; rows the gate holds back stay in the batch for the next flush, so nothing is lost or sent twice, and the one FIFO HTTP queue (one transfer in flight) keeps the order. Every row keeps the session id.

| When | Where |
|---|---|
| every `TELEM_FLUSH_SECS` (45) seconds of the session, counted in frames | `TELEM_Tick`, once a frame from the main loop (`sss.bas`) |
| a phase starts (each `PLAY` task, and the approach beat) | `TELEM_PhaseStart` |
| planet arrival, a dock visit ends | `TELEM_StageClear`, `TELEM_DockVisit` |
| a wave spawns `TELEM_SAFE_SECS` (15) or more after the last flush | `TELEM_SafePoint` (`wave.bas`) |
| the page is hidden (browser build) | `TELEM_Tick`'s hide check, below |

The network gate (`TELEM_NetOk%`): a mid-session POST waits while `TELEM_NET_BUSY_MAX` (3) requests are queued or in flight (so the session-end chunks always find room in the 8-slot queue), and keeps `TELEM_NET_GAP_SECS` (15) wall-clock seconds after the previous mid-session POST (`TELEM_HIDE_GAP_SECS`, 3, for a page-hide flush). That makes at most 4 mid-session POSTs a minute from the cadence and safe points, plus the final one, against the Worker's 30 telemetry POSTs a minute per IP; in a normal level the periodic one alone is about 1.3 a minute. A 45-second batch is a few hundred rows at most, under the Worker's 1000 rows and 256 KB, and the full-chunk rule (1000 rows, 100 KB) still applies. The session-end flush is not gated. Consent, `--no-telem` (and the implied off for automated runs) and the tutorial gate apply as everywhere: without consent no row reaches the batch, and with `telemOn = 0` nothing is logged or flushed. `telemFlushFrames` sets the period in frames (0: the default; below 0 turns mid-session flushes off, which `fuel_phase_test` uses to read rows back from the CSV buffer).

Cost: measured in the dev container against the local mock server (plain HTTP on localhost, `Timer(0.001)` resolution), `HTTP_Post` of a 49 KB or 98 KB batch and every `HTTP_Pump` until it finished took at most 1 ms, and appending 38 KB to the CSV at most 1 ms. DNS and the TLS handshake of the real HTTPS backend were not part of that measurement; they run inside curl's multi interface across frames.

**Page hidden (browser build).** The QBooster browser runtime creates `TELEM_HIDE_FILE$` (`/tmp/qbrt_hidden`) when the page is hidden or closing and deletes it when the page shows again; it keeps the program stepping while hidden, for a short time that is not guaranteed on iOS. `TELEM_Tick` checks for the file every `TELEM_HIDE_CHECK_FRAMES` (10) frames (`_FileExists` on an absent file measured about 2.4 microseconds) and flushes on the first check that sees it (`TELEM_HideCheck%`: the rising edge only, no repeat while it stays, re-armed once it is gone). Natively the file never exists, so nothing changes there.

### Backend schema

The tables are defined in [`server/migrations/`](../../server/migrations/) and the routes and validation in [`server/src/index.ts`](../../server/src/index.ts), with tests in `server/test/`:

- **`sss_telemetry`** (POST target for the batched event array): `session` (text, max 64 chars), `ev_time` (non-negative integer), `event` (text, max 64), `player_id` (text, max 64), `data` (text, max 1024), one row per event.
- **`scores`** (POST target for score submission, only sent if telemetry is on (`telemOn`, so never under `--no-telem` or a declined consent prompt), `DB_URL`/`DB_KEY` are set, consent was given, and `score > 0`): `player_id` (max 64), `player_name` (max 32), `score`, `wave` (non-negative integers), `session` (max 64), and optionally `difficulty` (lowercase slug, max 16, stored as `normal` when absent). An easter-egg run (#378) adds `egg` = 1 (sent only then; stored as 0 when absent), and `top_scores` never lists those rows. The game sends the run's level (`runDifficulty`, a `levels` name from `assets/config/difficulty.ini`).
- **`top_scores`** (GET target for the leaderboard poll, `?order=score.desc&limit=N&select=player_name,score,difficulty`): a read-only route over `scores`, highest score first, ties broken by earlier submission. `select` may also name `wave`, and `difficulty=eq.<slug>` limits it to one difficulty. It's public; the two POSTs need `DB_KEY`.

The Worker rejects anything outside these shapes with a 400, so a payload change in `telemetry.bas` needs a matching change (and test) in `server/`.

## Leaderboard (`lbrd.bas`)

```basic
LBRD_Poll               ' enqueue a GET for the top N scores; call once per title-screen entry
LBRD_Parse body$         ' parse the backend's JSON array response into lbrdName$()/lbrdScore()/lbrdDiff$()
LBRD_DisplayName$(rank, name$, level$)  ' the board's name text: rank color, name, the level's tag
LBRD_Rank%(score)        ' 1-based rank a given score would have on the current board, or 0
```

The board ranks every difficulty together and marks each row with its level's `<level>_tag` from `difficulty.ini` (`DLV_Tag$`), in gray after the name; a level with an empty tag (Normal) shows none. A row without a `difficulty` counts as the default level; a level this build doesn't know shows no tag.

`LBRD_Parse` is a linear string scan tailored to the exact flat-object array shape the backend returns for this query (`server/test/top_scores.test.ts` checks the Worker returns `tests/input/leaderboard.json`, the saved response `--leaderboard-file` loads, byte for byte), not a general JSON parser. If the query's `select=` list ever changes, this parser needs to change with it.

## How to query the data locally

Without a configured backend, `sss_telemetry.csv` in the launch folder is the only telemetry output. It's plain CSV, so any spreadsheet tool or `awk`/`csvkit`/pandas works directly. With a backend configured, the same events also land in the D1 database, queryable with `npx wrangler d1 execute sss --remote --command "SELECT ..."` from `server/` or in the Cloudflare dashboard.

## Known limitations and gotchas

- **No delivery guarantee.** Each chunk is queued with `HTTP_Post` and sent in the background. If one fails, the batch is just dropped (a mid-session flush narrows a lost tab to the rows since the last flush, it does not retry) (see [`http.bas`](README-http.md)'s "no retry logic" note); the local CSV is the only durable record.
- **Quitting.** `GAME_Quit` (title QUIT, and the window close button via `_EXIT` in the main loop) ends a run in progress as `exit=quit` through `SEQ_QuitProcess` (once, and only while `seqRunActive` is set), then ends any other open session as `exit=quit` (`TELEM_EndOpen`, e.g. a `--scene` run back at the title), then `HTTP_Flush`es for at most 1.5 seconds so the last chunks leave before the process does. Anything still unsent after that is dropped. Telemetry never gates game state: nothing in the frame loop waits on it.
- **`LBRD_Parse`'s hand-rolled scan breaks silently on unexpected response shapes.** A backend or query change that alters the JSON structure won't raise an error, it'll just parse zero or garbled entries.

## Testing in isolation

`tests/telem_creds_test.bas` covers `.env` parsing (`TELEM_LoadCredentials`): normal values, comments/blank lines, rejecting stale key names, missing keys, empty content, and values containing `=`. It also covers the `BUILD_*` keys, and `tests/sysinfo_test.bas` how `system_info` uses them. It doesn't exercise the network path; that's covered indirectly by [`http_queue_test`](README-http.md#testing-in-isolation), which tests the underlying HTTP layer telemetry POSTs through.

```bash
tools/buildqb tests/telem_creds_test.bas && builds/telem_creds_test
```

`tests/death_telem_test.bas` covers the batch contents (flags, chapter and progress, quit state, duration, `ev_time`, chunking at 1000 rows) and the `system_info` and `perf` rows with the frame-time aggregation on synthetic frames, `tests/sysinfo_test.bas` the `system_info` text (`SYS_InfoOf$`), `tests/telem_flush_test.bas` the mid-session flushes (cadence, the network gate, the page-hide edge, partial batches then the final one, consent and `--no-telem`), `tests/telem_csv/run.sh` the rows a real `--scene` run writes and the rows a run killed mid-level keeps, and `tests/run_end_test.bas` the one-session-end rule for window close. `tests/settings_dir_test.bas` checks the CSV file: nothing is written while rows are logged, and one write at session end or on quit (when no mid-session flush comes between). The backend side of the payloads is tested in `server/` (`npm test`) against copies of the JSON the game builds; if you change the event schema, update those tests too.
