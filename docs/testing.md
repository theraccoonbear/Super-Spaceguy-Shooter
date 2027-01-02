# Testing

```bash
# full suite, in parallel -- the same script CI runs on Linux, macOS, and Windows
tools/dev test              # in the container (how the owner runs it)
tools/test                  # native (uses the qb64pe on your PATH)
QB64_TEST_JOBS=4 tools/test # pick the worker count (default: half your logical CPUs, at least 2; tools/dev test uses 3, SSS_DEV_JOBS)

# a subset by name: shell globs over the names in tests/list.txt (quote them)
tools/dev test narrator_test           # one test, no tools or HTTP test, no failfast_test.sh
tools/dev test narrator 'audio*' musictune  # several; a tool matches by base name (musictune, tools/speechtune)
tools/test 'speech*'                   # the same filter natively

# one test on its own, the long way (native; in the container wrap it, e.g.
#   tools/dev shell bash -c "tools/buildqb tests/spore_test.bas && builds/spore_test")
tools/buildqb tests/spore_test.bas && builds/spore_test
tools/http_queue_test   # builds http_queue_test.bas and the QB64-PE mock server (tools/http_mock_server.bas), starts the mock on a local port, runs the test against it
bash tests/tools_dev_test.sh  # checks the container commands `tools/dev run` and `record` build (display, GPU, controllers; options, DB_URL refusal) and its tab completion
bash tests/build_stale_test.sh  # checks `tools/buildqb --check` (is builds/sss current with its inputs?) against a throwaway repo
bash tests/failfast_test.sh  # QB64_BIN_DIR=<qb64pe dir>: a runtime error exits 1 at once instead of waiting on QB64-PE's "Continue? y/n" prompt, and every program includes src/sys/failfast.bi
```

The runner builds and runs each test in `tests/` on one of several workers, then prints every test's output in order and a summary with build and run times. On Linux and macOS each worker compiles with its own copy of QB64-PE. Two compiles on one install can silently swap their output binaries, so never run two native builds at once on the same QB64-PE (#239). Each test prints `=== <name> ===` first, and the runner fails any binary that doesn't print its own banner. To add a test, put its name on a new line in `tests/list.txt`. That file, `tests/dev_flags.txt` (dev-only flags a release build must reject) and `tools/game_flags.txt` (game options for `tools/dev` tab completion) are one entry per line and marked `merge=union` in `.gitattributes`, so two PRs that each add a line merge without a conflict. `qb64test.sh` fails, naming the file and line, if any of the three has a repeated entry.

**Running a subset.** `qb64test.sh`, `tools/test` and `tools/dev test` take optional name patterns (shell globs, quoted so the shell leaves them alone), each matched against the names in `tests/list.txt`. `--tools` adds every dev tool. A filtered run builds and runs only the matching tests, with the per-test checks unchanged (banner, `Runtime error` grep, timeout, stdin closed) and the worker count capped by the number selected. It skips the 8 compile-only tools and `http_queue_test` unless a pattern names them (`musictune`, `tools/speechtune`, `http_queue_test`) or `--tools` is given. A pattern that matches nothing is an error (it lists the unmatched patterns and exits 1), so a typo never runs zero tests. `tools/check_test_dims` still runs first (it takes seconds) and checks every test, and `tools/dev test <patterns>` skips `tests/failfast_test.sh`, which only runs on a full `tools/dev test`. Patterns cannot be combined with `QB64_TEST_SHARD`. With no arguments the behaviour is unchanged, which is what CI runs. `tools/dev` tab completion offers the test and tool names. Before a push, run the affected tests this way ([`CLAUDE.md`](../CLAUDE.md), checklist step 3, says which those are); the full run (`tools/dev test` with no arguments) is what CI does on all platforms, and is needed locally only when shared state changes.

**Runtime errors fail fast (#427).** QB64-PE has no switch to stop its unhandled-error prompt: with no display it prints `Continue? y/n` and re-reads stdin, which loops forever when stdin is at EOF (it once ran for hours inside a container). So every program (the game, each test, each tool the suite builds) has `'$INCLUDE:'src/sys/failfast.bi'` right after `Option _Explicit` and `$CONSOLE`, `../src/sys/failfast.bi` from `tests/` and `tools/`. It installs an `ON ERROR` handler that prints `Runtime error N: message (line L)` to stderr and exits 1. A local `ON ERROR GOTO label` probe must end with `ON ERROR GOTO SSS_FailFast`, not `ON ERROR GOTO 0`. `tests/failfast_test.sh` fails if a program lacks the include or a probe resets to 0, and compiles a deliberate error to check it exits 1 within seconds. The runner also runs each test with stdin closed under a wall-clock limit (`QB64_TEST_RUN_TIMEOUT`, default 600 s, where `timeout` exists) and fails a test whose output has a `Runtime error` line, because QB64-PE exits 0 after its critical errors (division by zero, out of memory).

**A new controller:** record it once, commit the file, and it's tested. `tools/padrecord.bas` opens a small window that asks you to hold each control in turn (stick and d-pad directions, A, B, X, Y, Start, Back, and nothing at all) and press ENTER, then writes the pad's raw buttons and axes to `tests/input/pads/<name>.txt`. Build it and run it from the repo root with the pad plugged in: `tools/buildqb tools/padrecord.bas && builds/padrecord <name>`. `tests/pad_map_test` loads every file there and checks each control reaches the right game action, so a control the mapping drops fails CI by pad and control name (e.g. `xbox360_xpad: DPAD_UP produced nothing`).

**Full playthrough** (`tests/playthrough/`, #100): one scripted, seeded run (`--god --nerf --seed 1 --frames 20000`, input `tests/playthrough/playthrough.txt`) plays the whole game the way a fresh install sees it, from a launch folder with no `sss_settings.ini`: data notice, callsign, lead-in cards, intro crawl, emperor card, title, all six stages (crawls, combat, the three bosses, the asteroid field, planet arrivals and cinematics), the outro and back to the title.

CI runs the playthrough as its own non-blocking job (`playthrough`), so there is normally no need to run it by hand. Run it locally only to debug a playthrough failure:

```bash
tools/dev build                                  # the run needs builds/sss
tools/dev shell tests/playthrough/run.sh         # about 2.5 minutes; extra args go to sss, e.g. --screenshot-at 3000,9000
```

The game writes a milestone log when the `SSS_MILESTONE_LOG` env var names a file (off otherwise): one line per frame on which the game state or the sequence step changed (`<frame> <state> <seqIdx> <label> <TASK> <args>`), plus `<frame> NARR <label> <paragraph>` when a crawl paragraph starts speaking, `<frame> FUEL phase=... used=...` when a fuel phase ends (#539, see [Fuel profiles](#fuel-profiles)) and `<frame> EXIT` when `--frames` ends the run (`run.sh` skips the NARR and FUEL lines). `run.sh` checks that the game exited cleanly at `--frames`, that the log matches `tests/playthrough/expected.txt` in order with nothing missing or extra (so it reaches the final title inside the frame budget), and that the local telemetry CSV has one `boss_defeated` per boss and a winning `session_end`. A failure names the milestone where the run went wrong or stalled; the log, the game's output and the CSV stay in `builds/playthrough/` (CI uploads them as the `playthrough-logs` artifact). The binary must be built with an empty `assets/.env`, because the run OKs the data notice and would otherwise send its telemetry and leaderboard score. CI runs it on Linux as its own step. When the game flow changes on purpose (a stage added or reordered), update `expected.txt`, and `playthrough.txt` and `FRAMES` in `run.sh` if the run gets longer.

`tests/playthrough/determinism.sh` runs the playthrough twice, flat out and with `--realtime` (60 fps), and checks that the two milestone logs (NARR lines included) and the telemetry CSVs (without time, session and player_id) are identical (#329). The 60 fps run takes about five minutes, so the Determinism workflow runs it nightly, on demand, and on PRs touching audio, the crawl, the input script or `sss.bas`, building once and running the two playthroughs in parallel jobs before a compare job (`determinism.sh run <mode> <outdir>` and `determinism.sh compare <dirA> <dirB>`, #341); it doesn't gate merging.

**Tutorial run (#240).** `tests/tutorial/run.sh` plays the real tutorial through `sss --scene tutorial` (so through `GAME_StartTutorial%`) with `tests/tutorial/tutorial.txt`, a pilot that never presses a skip key, flies, holds fire and toggles camera mode, so every WAIT in `assets/tutorial.txt` is met by doing what it asks. It checks the milestone log (the tutorial block, each of the five lessons, the end of the script, the title), that the script finishes by `DONE_FRAME_MAX`, and that nothing was recorded; a script that stalls names the step it stopped at. `run.sh waiver` plays `tests/tutorial/waiver.txt`: a tap of the skip key skips a line, N skips a lesson, holding the key 2 seconds files the waiver. `run.sh gated` plays `tests/tutorial/gated.txt` with `--gate-tutorial`, which keeps the first-play gate on under a script: the title's start runs the tutorial on the fresh launch folder, and its end flows into a normal New Game (stage 1's crawl and PLAY, one `session_start` in the telemetry CSV). Run it in the container (`tools/dev shell tests/tutorial/run.sh`); CI runs all three in the playthrough job. When the tutorial gets longer on purpose, raise `DONE_FRAME_MAX` and the `#! frames` of `tutorial.txt`, and say so in the PR. The runner and the script are unit-tested in `tests/tutorial_script_test.bas`, the first-play gate in `tests/tutorial_gate_test.bas`, the run's isolation in `tests/tutorial_run_test.bas`.

**Story runs (#559).** `tests/story/run.sh` plays Story attempts through the real title: `new` starts a story on a fresh launch folder, launches dock 1 and retreats from the pause menu (checks `story_dock1`, `story_attempts=1`, `story_last_mode=story`, `session_start`'s `mode=story|attempt=1|resumed_from=0`, a `story_saved` row); `resume` copies `tests/story/dock2.ini` in as `sss_settings.ini`, continues into dock 2, dies in level 3 and takes the game-over card's CONTINUE back to dock 2 (two dock 2 arrivals, `story_attempts=3`, `story_deaths=1`, highscore kept, the saved credits at the resumed dock). `shift` (#611) resumes `dock2.ini`, works a cantina shift at dock 2, retreats without launching and continues: the dock opens with the wages (852 credits), its board gives no second shift, and there is one `shift_end` row, while the delivery stays open (`story_shift2=1,...`). Run it in the container (`tools/dev shell tests/story/run.sh [new|resume|shift]`); CI runs it in the playthrough job. The dialogs are unit-tested in `tests/launch_test.bas`, the labels in `tests/story_save_test.bas`.

**Telemetry CSV of scene runs (#548).** `tests/telem_csv/run.sh [scene ...]` starts the game in each scene (default `boss3 dock2 playing1`) with `--telem --seed 1 --frames 600`, each in its own launch folder under `builds/telem_csv/`, and checks the `sss_telemetry.csv` it leaves: no row with an empty session column, one session id, `session_start` first with `scene=<scene>|start=scene`, and `session_end exit=frames` last. It then runs `playing1` flat out and kills it with SIGKILL once the CSV has been written twice (the phase start, then a mid-session flush, #561): the file must hold `session_start` first, one session id and no `session_end` (`TELEM_CSV_KILL=0` skips this). Run it in the container (`tools/dev shell tests/telem_csv/run.sh`); CI runs it in the playthrough job. `death_telem_test` section 22 checks the same rules on the batch and the CSV buffer, plus the lazy start.

Each subsystem doc listed in the [README's Documentation table](../README.md#documentation) has its own "Testing in isolation" section with more detail.

## Camera checks

The camera (#541, `src/3d/camrig.bas`) is judged by numbers from seeded scripted runs, not by feel. With `SSS_MILESTONE_LOG` set the game writes one `CAM` line per camera phase (combat, boss, asteroid, lead, the slingshot's `slg_fly` / `slg_warp` / `slg_dive` / `slg_exit`, arrival, cinematic, tutorial; `src/3d/cammetric.bas` lists the fields): the view's largest and 95th-percentile yaw off the rail, its largest pitch and roll, the largest one-frame change of view direction (`jump_deg`), camera position (`jump_pos`, with `REBASE_Ship` frame moves left out) and the ship on screen (`jump_px`), the same three on the phase's first frame (`hand_*`, the hand-over from the phase before), the ship's distance from where a still ship sits on screen, and the frames on which a held key moves the ship the other way on screen by more than a quarter pixel (`wrong_way`) or leaves it on the other side of where a still ship sits (`wrong_side`), both resting while the devourer's pull or an evasive roll moves the ship and for a second after. `--cam-dev` shows the same numbers live.

```bash
tools/dev build
tools/dev shell tests/camcheck/run.sh             # the scripts in tests/camcheck/*.txt, checked against tests/camcheck/limits.txt
tools/dev shell tests/camcheck/run.sh --report    # print the table, never fail
tests/camcheck/check.sh builds/playthrough/milestones.log   # any milestone log, e.g. the playthrough's
```

The `arrival_*` scripts fly the level 1 arrival held off the lane's centre each way into the cinematic, whose frame move back to the centre (`REBASE_Ship`) must not show as a view jump; render scene `arrival1` shows the same arrival.

`slingshot.txt` flies the moon slingshot from a `--scene` start and `slingshot_lead.txt` from level 2's first combat through the approach beat into it (the giant and moon carried over from combat). Their `sky_px` is the most any scenery body (the giant, the moons) is drawn off where the sky rule (`CAM_SkyAt`) puts its direction, and `sky_pop` counts the times the giant vanishes while it still showed on screen (not faded out); `tests/sky_test.bas` checks the rule itself: a body on the sky shows on the pixel of a far star along its direction, drawn by the real starfield, in rolled and unrolled views at two FOVs and after the camera moves across.

`run.sh` plays each script off screen in its own launch folder under `builds/camcheck/` and hands the logs to `check.sh`, which prints the CAM lines as a table and fails naming every phase and number over its limit (`<phase> <key> <max>` lines; `*` is the default, a phase's own line overrides it). The playthrough and tutorial runners skip `CAM` lines; the determinism check compares them like the rest of the log. CI runs `run.sh` with the playthrough's log in the playthrough job.

Two unit tests check the rig without the game: `tests/camrig_test.bas` (the ini, the rig's pose and follow, and that the `[legacy]` tuning is exactly the camera before #541) and `tests/cam_feel_test.bas`, which flies the real ship and camera at every thrust level in `upgrades.ini` and fails if the view turns past `turn_max` / `pitch_max` (or 8 degrees) or more than 0.3 degrees a frame, if a held key moves the ship the wrong way or leaves it on the wrong side, or if the ship crosses its rest point or fails to settle after the key is let go. Its starfield section checks that a reset at a stage's pose moves no star on screen, that a strafe slides a near star by 1 / depth and a camera-locked star not at all, and that on a long strafe every star wraps off screen and the field keeps at least half its stars on screen (three quarters on average). It prints the `[legacy]` numbers beside the rig's for the before and after.

## Render tests

Golden-screenshot tests catch rendering regressions (blend state, font alpha, overlays) that the headless tests can't see. Each scene in `tests/render/scenes/` is a short seeded [scripted playtest](cli.md): an input script whose `#!` lines give its seed and `sss` options (read by the game itself, see the input-script header above), the frames to screenshot, and any rectangles to leave out of the comparison. The runner plays each one under Xvfb and compares every screenshot with `tests/render/golden/<scene>-<frame>.png` using `tools/imgdiff.bas`, a small QB64 compare tool. The font compositing rules themselves (glyph holes stay transparent, font calls leave blending on, partial opacity, rich colour codes) are pixel-checked off-screen by `tests/font_render_test.bas` in the regular suite, on every OS.

| Scene | Shows |
|---|---|
| `title` | title screen (the version string is masked: it changes every commit), then the ESC command console (ABOUT, CONTROLS, SETTINGS, LEADERBOARD, TUTORIAL, QUIT GAME) |
| `about` | About screen scrolled to the credits: panel UI, bitmap font, rich colour codes |
| `playing2` | level 2 combat: enemies, lock-on bracket, enemy bolts and impact rings, HUD |
| `pup_gallery` | one of every power-up kind in a row ahead (`--pup gallery`), each in its pink glow and bold turning frame at full strength, at three points of the pulse (ui group: the power-up look gates, #510) |
| `boss3` | lead-aimed bolts with closing impact rings, then spore clouds |
| `boss5` | a cut's warning lines, then its beam |
| `boss6` | devour's pull streaks and chevrons |
| `win_tally` | the last boss beaten under `--god --nerf` with `--credits 300 --ships 2`, the outro and credits skipped, then the title's win tally: credits bonus, a ship icon per ship left lighting up as `x 2000` counts up, final score (the version string is masked; gameplay group: the boss fight sets the frame the title comes up) |
| `title_story`, `title_story_erase` | a saved Story (`#! settings: story_dock2.ini`): LAUNCH NOW? on `STORY - LEVEL 3`, the STORY dialog (CONTINUE - LEVEL 3, NEW STORY, BACK, the next level's destination), and the ERASE STORY PROGRESS? confirm on NO (#559) |
| `gameover_story`, `win_tally_story` | the Story game-over card (attempt and deaths in place of BEST and RANK, CONTINUE - LEVEL 3 over TITLE) after a resume and a death, and the win tally of a Story won from a saved dock 5 with ATTEMPTS and DEATHS (gameplay group) |
| `dishes`, `dishes_idle` | the dishwasher shift (#271): count-in, arrows, a stacked plate, a wrong job, a missed plate, the faster belt, what the cook says to them (#632), the payslip filling in and complete; and on a pad, CLOCK OUT?, then an untouched shift's payslip with the stranded gap (`--gig-gap 220`) |
| `dock_cantina`, `dock_shift` | the cantina from the dock (#611): the CANTINA row, the room, and the same dock again; and stranded on the last ship, WORK A SHIFT, the payslip covering the gap, the wages at the dock, then the dialog without a shift to offer |
| `ride`, `ride_idle` | the delivery ride (#624): the hand-over, each hazard, the signs of what is coming, a slide, a crash, the customer, the payslip; and on a pad, CLOCK OUT?, the clock run out, the least pay with the stranded gap |
| `cantina`, `cantina_shift` | the cantina's room (#538): the singer's greeting, the lights later on, the bar, the job board and the exit; and on a pad, a shift from the board, its payslip and SHIFT DONE |
| `closeup`, `cantina_closeup` | the close-up of the band (#622): the logo, the singer in mid-word, his mouth at rest; and from the room to it and back |
| `closeup_sansan` | the close-up of San-San's band (#637): the logo, the band at rest, San-San in mid-word, Stan in mid-word |
| `closeup_bar`, `cantina_bar` | the cook's close-up (#627): in mid-word, at rest, the sign's dip; and from the room, on a pad, the greeting, the list of jobs over the picture, JUST TALK, and the room again |
| `crawl` | the chapter 1 crawl as shipped, with no narrator face (they ship off; the faces are covered by `narrator_dialogue`), the text scrolling (gameplay group: the speech timing moves it) |
| `narrator_dialogue` | the same crawl with `--narrator-dev`: the pilot (bottom left) reads a paragraph, then crossfades to the narrator (bottom right) for the next: a speaker switch (gameplay group) |

A scene can start from saved settings: `#! settings: <file>` copies `tests/render/fixtures/<file>` into its launch folder as `sss_settings.ini` before the run (the Story scenes use a saved story).

Each scene is in one of two groups, set by a `#! group:` line in its file (`ui` if there is none). **ui** scenes (title, About, consent, callsign, dock) gate: a mismatch fails the run and CI. **gameplay** scenes (bosses, `playing2`, `pickups`, and the pause dialogs over live play) move with every tuning tweak before v0.1 (#319), so for now a mismatch is reported (per-group summary, a CI `::warning::` per scene, diffs uploaded) but doesn't fail the run. A PR that intentionally changes what's on screen still re-blesses the gameplay goldens it affects and lists them in the PR: they are a review record that shows the visual change, not a gate, until v0.1. A mismatch in a gameplay scene the PR did not intend to change is investigated, not blindly re-blessed. The switch is `GAMEPLAY_GATING=0` near the top of `tests/render/run.sh`. **At v0.1** (release checklist): re-bless the gameplay goldens once from the final build (`tools/dev render --update gameplay`), then flip it to `1`.

```bash
tools/dev render                # in the container: build sss, run every scene, compare (~2 min, mostly the build)
tools/dev render boss5 title    # just these scenes
tools/dev render --no-build     # reuse builds/sss
tools/dev render --update       # re-bless: run each scene 3 times, check the runs are byte-identical, save as goldens
tools/dev render --update ui    # re-bless one group only (ui, gameplay or all)
tests/render/run.sh             # natively on Linux (needs qb64pe on PATH and xvfb-run); tools/dev render is the usual way
```

The comparison is exact by default (`RENDER_TOL=N` allows a per-channel difference of N, `RENDER_MAX_FRAC=F` lets a fraction F of pixels differ beyond it). Seeded scripted runs are byte-repeatable and the container matches CI's Linux runner, so nothing needs a tolerance today. On a mismatch the actual screenshots and a `diff-<frame>.png` (red = differs, yellow = within tolerance, blue = masked) are left in `tests/render/out/<scene>/`; CI uploads that folder as the `render-test-results` artifact. CI runs the suite on the Linux job only.

**When to update goldens:** only when a change is meant to change what's on screen (a new effect, a HUD tweak, different fonts or colours, changed gameplay timing that moves things). Run `tools/dev render --update`, look at every changed PNG in `git diff` before committing it, and say in the PR which goldens changed and why. If a golden changes and you didn't mean to change rendering, that's the bug the suite is for. Re-bless from the container, not a native build on another distro, so the goldens keep matching CI. To add a scene, write `tests/render/scenes/<name>.txt` (copy an existing one) and run `tools/dev render --update <name>`.

## Frame-time bench

`tools/dev bench` measures how long a frame takes, so a slowdown can be found by comparing commits instead of by feel. It plays `tests/bench/bench.txt` (level 2 under fire with `--god --seed 1`, 1800 frames, a boss explosion every 100 frames, so many enemies, bolts and particles on screen) on an off-screen X server with frame pacing off, and the game itself times each frame in phases with `--bench <file>` (`src/sys/bench.bas`; without the flag the timing calls do nothing).

```bash
tools/dev bench                 # 5 runs
tools/dev bench --repeat 10     # more runs, for a tighter spread
tools/dev bench --script tests/bench/level1.txt   # level 1 instead of level 2
tools/dev bench --no-telem      # extra args go to sss
```

`--script <file>` picks another input script; `tests/bench/level1.txt` plays level 1 (`--scene playing1`, same movement and fire, no explosions).

Each run prints a table of average, 95th-percentile and worst milliseconds per frame for each phase: `sim` (everything before drawing), `backdrop` (starfield, planet), `scene_build` (queueing the 3D meshes), `raster` (`E3D_SceneFlush`), `particles` (`XPD_Draw`), `overlay` (combat overlays, ability effects), `fx` (`FX_Draw`), `hud` (`HUD_Draw`), `rest` (the remaining draw, audio fill and the display call) and `total`. Frames that never reach the renderer (menus, crawls) are left out. After the runs, the spread of each phase's average across runs is printed (min, median, max, max-min).

The clock has 1 ms resolution, so averages are good to a small fraction of a millisecond over 1800 frames while single-frame values (p95, worst) are whole milliseconds. Timings depend on the machine and on what else is running (other containers, builds), so compare numbers from the same machine in the same sitting, and look at the spread before believing a small difference. The bench is not part of `tools/dev test` or CI.

## Fuel profiles

`tools/dev fuel` measures what each part of a level burns, so the fuel economy (the dock's quote from `src/gameplay/levelcost.bas`, `lvc_*` and `fuel_margin` in `assets/config/economy.ini`, the tank sizes) can be set from measurements (#539). It plays each level's leg (`--scene playingN`, from its first `PLAY` to the planet arrival) with each scripted pilot profile in `tests/fuel/`, headless and unthrottled, at normal difficulty with `--god --telem` and a fixed seed (no `--nerf`), then prints a markdown table per profile from the milestone log's `FUEL` lines (see "Fuel per phase" in [the telemetry README](../src/sys/README-telemetry.md)): per level and phase the fuel, frames, seconds, fuel per second, the share manoeuvring (steering in the slingshot), kills and wormhole loops; then per level the leg's `stage_clear` fuel, the dock's quote for it and the quote's ratio to the burn.

| Profile | Open flight (`--pilot-dev`, else the input script) | Moon slingshot (`--pilot-dev`) |
|---|---|---|
| `clean` | steers at its target 4 of every 200 frames; with no target, a short tap left, then right, every 400 frames: about 10% manoeuvring | a wide band and a long lead: steers only when well off the Q Zone's centre; no loop |
| `average` | 12 of every 100 frames; with no target, 12-frame holds in each direction in turn, one every 100 frames: about 30% | a narrower band and a shorter lead |
| `sloppy` | 15 of every 60 frames; with no target, 15-frame holds in each direction in turn, one every 60 frames: about 60% | a tight band and no lead, so it overshoots and corrects; it lets the wormhole take it once first |

The scripts hold fire, skip the screens and quit after the arrival; the flying is `--pilot-dev <profile>` (dev builds only). In open flight it aims at the boss, else the nearest enemy ahead, but steers only on the profile's steering frames (`PLAYER_PilotKeys%` in `src/gameplay/player.bas`), so its manoeuvring share follows the profile (the tables give the measured share: `isManeuver` stays on while the ship still drifts after a tap); with nothing to aim at (the asteroid field, between waves) the script's pattern flies. The moon slingshot moves its Q Zone and pulls toward the moon, so a fixed key pattern cannot hold it: the pilot flies the well from the ship's position (`SLG_PilotKeys%` in `src/gameplay/slingshot.bas`), and its steering share comes out of the physics, not a set figure.


```bash
tools/dev fuel                         # every profile on levels 1-6, seed 1 (runs 3 at a time)
tools/dev fuel --levels 2              # level 2 only
tools/dev fuel --profiles clean --levels 2,3 --seed 7
```

Each run quits by itself after the arrival (it gives up the run at the dock, then quits from the title); `--frames` (default 80000) is the cap, and a leg that does not arrive within it shows `(no arrival)`. The runs' launch folders (`milestones.log`, `sss_telemetry.csv`, `game.out`) are kept in `builds/fuel/<profile>-<level>/`. **Combat phases end on a kill count, so their length here is the script's kill rate, not a person's:** read the combat rows as fuel per second of combat, and take the combat's length from real playtests. The beat, the slingshot, the asteroid field and the fuel per second do not depend on the kill rate.

**Real playtests.** For the fuel economy the scripted figures are the floor and the spread; real runs give the combat lengths and how players fly. Protocol for a level (level 2 first, as it has the slingshot):

1. Play the level at least 5 times, as a player would, with telemetry on. A plain run keeps it on; any dev flag (`--scene`, `--god`, `--seed`, ...) turns it off unless `--telem` is added, e.g. `tools/dev run --scene playing2 --telem`. `--god` keeps the tank full but still counts the burn, so a run that would run dry still measures the whole leg.
2. Each run appends to `sss_telemetry.csv` in the launch folder at each planet arrival and dock, so a run quit afterwards keeps its rows. Collect the `phase_end` rows (fuel, frames and manoeuvring per phase), the `stage_clear` rows (the leg's fuel and the quote) and any `fuel_exhausted` rows (which phase ran dry, and how far in), e.g. `grep -E ',(phase_end|stage_clear|fuel_exhausted),' sss_telemetry.csv`.
3. Run `tools/dev fuel --levels 2` on the same commit for the scripted floor and spread.

**Setting the numbers.** Per level, take the median and the worst of the real runs' leg fuel (`stage_clear`'s `fuel_used`) against the dock's `quote`: the quote should cover the median with the margin the design wants and the worst within the tank plus what a dock sells. Per phase, the beat and the slingshot are near-fixed costs (set the slingshot's from the `sloppy` row and the real runs' `loops`), and a combat's cost is its fuel per second times the real runs' combat seconds. Change `economy.ini` (and the tank sizes) in a separate PR that cites the tables and the playtest rows.

## Boss fights

`tools/dev boss` measures how hard each boss fight is, so the boss knobs in `assets/config/bosses.ini` can be set from numbers and the NEW boss behaviour compared with the OLD one (#432). It plays each boss scene (`--scene boss3`, `boss5`, `boss6`) with each `--pilot-dev` pilot (see [Fuel profiles](#fuel-profiles)), with the NEW behaviour and with the OLD one (`--boss-dev old`), once per seed, headless and unthrottled at normal difficulty with `--telem`. The pilot holds fire throughout and aims at the boss on its steering frames; `clean` and `average` dodge a charge once they have reacted to its wind-up (`PLAYER_PilotDodge%`), `sloppy` never does. It then prints a markdown table from each run's `boss_end` row (see "Boss fights" in [the telemetry README](../src/sys/README-telemetry.md)): per boss, pilot and behaviour the kills and deaths, the mean fight length over the kills, hits taken, shield lost, ships lost, the pilot's damaging hits and the charges (hit / dodged).

```bash
tools/dev boss                                   # bosses 3,5,6 x clean,average,sloppy x new,old x seeds 1-5, under --god
tools/dev boss --bosses 3 --profiles average --seeds 1,2,3
tools/dev boss --mortal                          # one ship and no --god: a fight can end in a death
```

By default the ship is `--god`, so every fight runs to the kill and the shield the boss took is counted in full (compare it with the ship's shield, 100 with no upgrades). `--mortal` plays one ship (`--ships 1`) without `--god`, so the deaths column counts real deaths. Each run quits by itself after the fight; `--frames` (default 9000) is the cap. The runs' launch folders are kept in `builds/boss/<boss>-<pilot>-<ai>-<seed>/`. The scripted pilots fire non-stop and never dodge bullets, so read the figures as a comparison between behaviours and between bosses, not as a player's numbers; real playtests give those (the `boss_end` rows of `sss_telemetry.csv`). The runs keep telemetry on for the CSV, so `tools/dev boss` refuses a binary built with `DB_URL` set: build it with an empty `assets/.env`.

## CI scripts

The workflows in `.github/workflows/` hold no long inline shell: each non-trivial step is one call to a script in `.github/scripts/`, so it can be run and read outside CI. Every script has a usage header (`--help` prints it) and takes its inputs as arguments or documented env vars (`GITHUB_OUTPUT`, `GH_TOKEN`, `RUNNER_OS` and so on).

| Script | What it does |
| --- | --- |
| `detect_changes.sh` | Which halves of CI a change needs (`game`, `server`) and the Build matrix, written to `GITHUB_OUTPUT` |
| `check_speech_dict_fresh.sh` | Fails if `assets/speech_dict.txt` is stale after `tools/bake_speech_dict` |
| `version_smoke_test.sh` | `<binary> --version` output matches `VERSION` (or the tag, on a tag build) |
| `curl_symver_check.sh`, `glibc_floor_check.sh`, `macos_minos_check.sh` | Binary checks; run them against a local `builds/sss` |
| `ci_gate.sh` | The "All checks pass" gate over the needed jobs' results |
| `detect_server_changes.sh`, `require_secret.sh` | Deploy job: did `server/` change, is the Cloudflare token set |
| `check_release_assets.sh`, `create_github_release.sh` | Tag-only release steps; `create_github_release.sh --dry-run <tag>` prints the `gh` command without running it |
| `publish-gh-pages.sh` | Browser preview: publish to or remove from `gh-pages` |

## Browser preview

`.github/workflows/browser-preview.yml` builds the game for the browser with QBooster and publishes it to the `gh-pages` branch. It is separate from `build.yml`, is not part of `gate` and never blocks a PR.

- **Label:** add `playtest` to a PR that needs hand play-testing. Adding the label, or pushing to a labelled PR, builds and deploys; an unlabelled PR gets no build. A bot comment on the PR carries the URL, `https://theraccoonbear.github.io/Super-Spaceguy-Shooter/pr-<N>/`, and is rewritten when the PR closes (the `pr-<N>/` directory is removed). Fork PRs are never published.
- **Master:** every push to master publishes to the root, `https://theraccoonbear.github.io/Super-Spaceguy-Shooter/`.
- **Pin:** the QBooster commit lives only in the `uses: theraccoonbear/QBooster/.github/workflows/sss-web.yml@<sha>` line of `.github/workflows/browser-preview.yml`. To bump it, change that SHA. Anything else that needs the pin reads it from that line: `grep -o 'sss-web.yml@[0-9a-f]*' .github/workflows/browser-preview.yml | cut -d@ -f2`.
- **Telemetry and scores:** the master build gets the same `DB_URL`/`DB_KEY` as the desktop builds, so it sends telemetry (with consent), posts scores and shows the online leaderboard (#619). PR previews, and manual runs from any other branch, get empty values and send nothing. The key can be read from the public page: it allows rate-limited fake scores and telemetry, but no reading of telemetry, deletion or deployment.
- **Setup:** Settings -> Pages -> Source is "Deploy from a branch", `gh-pages`, `/ (root)`.

### Passing flags

- **`?args=`** replaces the page's default arguments. The value is split on spaces, written as `+` or `%20`. There is no quoting, so an argument cannot contain a space. A literal `+` is `%2B` and a literal `&` is `%26`.
- **Other page params** combine with `&`: `touch=1|0`, `console=1` (shows printed output, e.g. for `--help`), `scale=N`, `wasm=jspi|asyncify`.
- **Dev flags work.** Previews and the master page are dev builds (QBooster does not set `SSS_RELEASE`): `--scene`, `--god`, `--nerf`, `--difficulty`, `--credits`, `--ships`, `--shields`, `--fuel`, `--pup`, `--seed`, `--frames`, `--crawls`, `--explode` and the `--*-dev` viewers such as `--cam-dev`. A page opened with a flag that can affect play posts no score, on master too (see [Command-line options](cli.md)).
- **Not useful in the browser:** `--input-script` and `--leaderboard-file` (files under `tests/` are not embedded, only `assets/`), `--screenshot-at` and `--bench` (they write to an in-memory filesystem nobody can reach), and `--settings-dir`.
- **Persistence:** settings persist per preview path in browser storage. Args persist only in the URL.

Examples:

- Master: `https://theraccoonbear.github.io/Super-Spaceguy-Shooter/?args=--god+--scene+playing4`
- PR preview: `https://theraccoonbear.github.io/Super-Spaceguy-Shooter/pr-<N>/?args=--cam-dev+--scene+playing4&console=1`

The page parameters come from QBooster's `runtime/backends/browser/page.js` (b165d0f).
