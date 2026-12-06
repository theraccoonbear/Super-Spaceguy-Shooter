# Command-line options

`sss --help` prints the flags the binary you built accepts and is the authoritative list; the block below is a reference copy. For the input-script syntax the header of `src/sys/inputscript.bas` is authoritative; the Scripted playtests paragraph below is a summary.

```
sss [options]

  -v, --version          Print version and exit
  -h, --help             Show this help and exit
  --scene <name>         Jump to a named scene, skipping normal startup (see ../src/sys/README-sequence.md)
  --crawls               Crawl browser: list every named crawl with its scroll speed, play any of them
  --god                  God mode: shields, health, and laser never deplete
  --nerf                 Nerf mode: shorter stages, weaker bosses (for testing/streaming)
  --difficulty <level>   Play every run at this level (easy, normal or hard; assets/config/difficulty.ini), whatever Settings says
  --debug                Enable the debug HUD overlay and diagnostic console output
  --no-telem             Disable gameplay telemetry for this session (on by default; see [Telemetry and leaderboards](../server/README.md))
                         Dev, cheat and test flags imply it: any `--...-dev` flag, `--god`, `--nerf`, `--scene`, `--bench`, `--input-script`, `--explode`, `--seed`, `--frames`, `--credits`, `--ships`, `--shields`, `--fuel`, `--pup`, `--screenshot-at`, `--leaderboard-file` (see Telemetry below)
  --telem                Keep telemetry on in a session where a dev or test flag would turn it off (consent still applies; --no-telem wins if both are given)
  --input-script <file>  Play from a script instead of the keyboard/gamepad (see Scripted playtests below)
  --script-override      Let flags differ from the input script's `#!` header (the command line wins)
  --leaderboard-file <file>  Show a saved top_scores JSON response on the leaderboard instead of polling (offline testing)
  --frames N             Quit after N frames (60 per second)
  --realtime             Keep 60 frames per second in --input-script runs (for recordings, see tools/dev record)
  --gate-tutorial        Keep the first-play tutorial gate on under --scene and --input-script (a fresh settings folder then starts the tutorial at the first New Game)
  --backdrop-dev         Matte-painting helper on the title, emperor and dock screens: shows the painting coordinates under the mouse, and R reloads `assets/backdrops.txt` from disk, with parse problems shown on screen in small text (see [Backdrops](backdrops.md))
  --explosion-dev        Explosion helper in play: **Z** picks a definition, **X** detonates it ahead of the ship (at the boss when one is out), **C** reloads `assets/explosions.txt` from disk, **V** runs the stress test; a readout shows the name, live particles and drops (see [Explosions](explosions.md))
  --enemy-dev            Enemy-attack tuning in play: **T** picks an enemy type (solo, arrow, hline, vcol, pincer, vwedge) or `mix`, whose one value is `debut_weight` (how many times as often a level's newly introduced type is picked, 1 to 10, step 0.25), **F** picks a value (shots, spread, speed, cool, lead, homing, home_stop), **-** and **=** lower and raise it, **L** reloads `assets/config/enemies.ini` from disk; a readout shows type, value and number (a load problem shows on the line above). Edits last until restart: copy them into the ini
  --speech-dev           Voice A/B helper on every screen: **I G B H M O** switch the clarity features (intonation, glides, stop bursts, fricatives, nasals and liquids, bright tables) on and off live (from the next phoneme), **[** turns them all off (or all on when any is off), **U** says a fixed test line (the two boss callouts `speech_boss_phase2` and `speech_boss_phase3`) at the chosen narration preset, **J** cycles that preset (Slow, Normal, Fast). The intonation knobs of `assets/config/speech.ini` are select-and-nudge: **; '** select one, **, .** nudge it down / up (holding repeats; a nudge re-plans the line being spoken), **/** re-reads the ini from disk. The readout is two short rows in the top-left corner, on an opaque backing in the band the crawl fades out (so it never covers readable crawl text): the selected knob's full name and value, then the speed preset and how many features are on (for a few seconds after **/**, the reload result instead). Copy tuned values back into the ini, or tune with `tools/dev speechtune` (below), which saves them (see [the speech synthesizer](../src/sys/README-speech.md#clarity-features-236))
  --explode name@frame,...  Detonate these explosions ahead of the ship on those frames of play (for render scenes, e.g. `boss@20`)
  --bench <file>         Time each frame's phases over a `--frames` run and write the table to this file (see [Frame-time bench](testing.md#frame-time-bench); `tools/dev bench` drives it)
  --seed N               Fixed random seed, so a scripted run repeats exactly
  --credits N            Start every run with N credits (whole number, 0 or more; for trying the upgrade dock)
  --ships N              Start every run with N ships (testing)
  --shields N            Start every run with N shield points (testing, e.g. damaged shields at the dock)
  --fuel N               Start every run with N fuel (testing, e.g. a nearly empty tank at the dock)
  --pup K,K,K            Place power-ups (shield, fuel, points) when play starts: in your path, beside it, off-screen
  --screenshot-at N,N    Save frames N,... as shot-N.png in the launch folder
  --settings-dir <path>  Keep sss_settings.ini in this folder instead of the per-user one (--input-script runs use the launch folder)
```

**Crawls:** `--scene crawl:<key>` jumps to any named crawl. That covers every `CRAWL` task in `assets/sequence.txt` (including `crawl:credits`, the unvoiced credits roll after the outro: it never speaks, whatever the narration setting) plus crawls the code starts directly (today, `death_final` on game over). `sss --help` prints the full list. A sequence crawl carries on from its place in the sequence; `crawl:death_final` plays and then goes to the title. `crawlN` still works for the sequence crawls. `sss --crawls` opens a browser of the same list: ↑/↓ select, ENTER plays and returns to the list, ←/→ picks the narration setting for the session (your saved setting isn't changed), ESC quits.

**Voice A/B:** `tools/dev run --crawls --speech-dev` opens the crawl browser with the speech helper on: play a crawl with ENTER and switch features with the keys above while it speaks, or press U on any screen for the test line. For careful tuning use the Voice tuning tool below.

**Voice tuning:** `tools/dev speechtune` builds and opens `tools/speechtune.bas` on your display and audio (the same X11 and PulseAudio/PipeWire pass-through as `tools/dev run`; run it from the repo root so it finds `assets/config/speech.ini`). It renders a line the game speaks (every paragraph of `assets/gametext.txt`, split as the crawl splits them) or one you type, with the game's own synthesizer, into a buffer, and plays it from a playhead. Changing a setting re-renders the line and keeps the playhead time, so the same syllable plays again with the new value. The screen shows the line, a timeline (playhead, word ticks, loop region, elapsed and total time), the word under the playhead in large text, and one row per setting with its full name, value, range and a one-line description.

| Key | Action |
| --- | --- |
| Space | play / pause (on every row) |
| Enter | restart from 0 (on every row) |
| `,` / `.` | scrub back / forward 1.0 s (hold repeats); with Shift (`<` / `>`) 0.25 s |
| `[` / `]` | set the loop start / end at the playhead |
| `L` | loop the region on / off |
| PgUp / PgDn | previous / next line |
| `T` | type your own line (Enter speaks it, Esc cancels) |
| Up / Down or Tab | select the previous / next setting row (hold repeats; Shift+Tab goes back) |
| Left / Right | change the selected setting down / up (hold repeats); on an on/off row (the six switches and Glide pitch) off / on; on the preset Slow / Normal / Fast |
| `S` | save the settings and clarity switches to `assets/config/speech.ini`, keeping its comments (rewrites each value in place; check with `git diff assets/config/speech.ini`) |
| `R` | reload the settings from `assets/config/speech.ini` |
| `A` | with `--formants` / `--prosody`: switch between the shipped voice and the candidate, re-rendering the line (the header says which is playing) |
| Esc or `Q` | quit |

A row drawn dim has no effect under the current switches (for example the intonation knobs with Intonation off, or Glide pitch with Glides off); it stays selectable and keeps its value, and when selected it shows the reason in its description column.

`speech.ini` carries the ten knobs and six `feature_*` switches (all on but intonation is the shipped voice); the game reads both at startup. The Slow / Normal / Fast speed preset is a player setting, so it is not saved. `tools/dev speechtune --screenshot <png> [--line N]` draws one frame headless (Xvfb, no audio) into a repo-relative PNG and exits.

**Auditioning a tuning candidate (#440):** `tools/dev speechtune --formants <ini> [--prosody <ini>]` lays a candidate `speech_formants.ini` over the shipped tables (and reads a candidate `speech.ini`), for example a run of the voice tuner (`tools/dev critic tune`, see [the voice critic](../tools/voicecritic/README.md)): `--formants builds/voicecritic/tune/<run>/speech_formants.ini`. Paths are relative to the repo root. The tool starts on the candidate; **A** switches to the shipped voice and back and re-renders the line at the same playhead, so the same syllable can be compared. Without `--prosody`, **A** swaps only the tables and keeps the settings as they are; with it, each side reads its own `speech.ini` (unsaved setting changes are dropped on a switch), and **S** / **R** act on the file of the side that is playing. A refused candidate (an unknown key or a value out of range) leaves the shipped voice playing and says why.

**Tutorial:** `--scene tutorial` starts the tutorial: the pilot orientation, one guided flight in which nothing is recorded and nothing can fail you (see [the tutorial run](../src/sys/README-sequence.md)). It is also in the title screen's command console (**T**), and the first New Game on a fresh install starts it. `--scene` and `--input-script` runs never start it on their own (so scripted playtests, and `tests/playthrough/expected.txt`, are not affected); `--gate-tutorial` keeps the gate on for them, which `tests/tutorial/run.sh gated` uses. `tests/tutorial/run.sh` plays it from a script.

**Scripted playtests:** `--input-script <file>` replaces the keyboard and gamepad with a per-frame script. Each line is `<from> <to> KEY [KEY ...]`: hold those keys on frames from..to (inclusive, 60 per second). The keys are `LEFT RIGHT UP DOWN FIRE` (or `SPACE`) `ESC TAB ENTER BACKSPACE BACKTICK F1`-`F12`, any letter `A`-`Z` (either case counts), any digit `0`-`9`, and `#<code>` for any other `_KEYDOWN` code (e.g. `#21248` for Delete). The gamepad is `PAD_A PAD_B PAD_X PAD_Y PAD_START PAD_SELECT`, the left stick `PAD_LEFT PAD_RIGHT PAD_UP PAD_DOWN` and the d-pad `PAD_DPAD_UP PAD_DPAD_DOWN PAD_DPAD_LEFT PAD_DPAD_RIGHT` (an Xbox 360 layout), or raw: `PADBTN<n>` holds button n and `PADAXIS<n>-` / `PADAXIS<n>+` push axis n fully. These set the pad's raw state and go through the same mapping as a real controller (so `PAD_A` and `PAD_B` fire but are not the SPACE key to a menu that reads the keyboard). Every screen and dialog sees them, so menus can be scripted too: a key press registers once, on the first frame of its range. A line starting with `#` is a comment. A script can say how it must be launched in a `#!` header: `#! seed 1`, `#! args --god --nerf` (launch flags; repeatable) and `#! frames 20000` act as `--seed 1 --god --nerf --frames 20000` (`tests/playthrough/playthrough.txt` has one). Giving the same flag on the command line is fine when the values match; a different value (`--seed 7` against `#! seed 1`) is an error, unless `--script-override` lets the command line win. Scripts without a header run as before. A line can also react to the game instead of the clock: `@<trigger> +<offset> [<len> | *] [every <n>] KEY ...` holds the keys `<offset>` frames after each entry into a game state (`@GS_CRAWL +60 FIRE ENTER` skips every crawl) or a sequence label (`@label:level3 ...`), for `<len>` frames (default 1), for as long as the trigger lasts (`*`), or repeating `every <n>` frames; `@GS_TITLE#1` fires on the first entry only. A held key lets go when its trigger ends. `tests/playthrough/playthrough.txt` is written this way; the full syntax is in the header of `src/sys/inputscript.bas`. Scripted runs skip the 60 fps throttle and go as fast as the machine allows (unless `--realtime` is given). Gameplay steps per frame, so the result doesn't change. With `--seed`, the same script plays the same fight every time. Example (`tests/input/boss-hold-left.txt` holds left and fires for 25 s):

```bash
tools/dev headless --scene boss3 --god --no-telem --seed 1 --frames 1500 --input-script tests/input/boss-hold-left.txt
```

Add `--screenshot-at 200,700,1250` to save those frames as `shot-<frame>.png` (gitignored) to look at afterwards. A relative script path is resolved from the directory you launch from.

`--leaderboard-file <file>` fills the leaderboard from a saved `top_scores` response, so it can be checked without the network: `tools/dev headless --scene title --no-telem --seed 1 --frames 130 --leaderboard-file tests/input/leaderboard.json --input-script tests/input/open-leaderboard.txt --screenshot-at 120`.

**Telemetry and dev flags (#418):** telemetry is off for the whole session when the command line (with an `--input-script` header's `#! args` merged in) holds a dev, cheat or test flag, so such a session sends no events and submits no score. `CLI_ImpliesNoTelem%` (`src/sys/cliflags.bas`) compares whole space-separated tokens: any token that starts with `--` and ends in `-dev` (`--backdrop-dev`, `--explosion-dev` and later ones need no list entry), plus `--god`, `--nerf`, `--scene`, `--bench`, `--input-script`, `--explode`, `--seed`, `--frames`, `--credits`, `--ships`, `--shields`, `--fuel`, `--pup`, `--screenshot-at` and `--leaderboard-file`. These leave it on: `--debug`, `--difficulty`, `--crawls` (no run), `--realtime`, `--gate-tutorial`, `--script-override` (only used with a flag above) and `--settings-dir`. A flag's value never counts, so `--settings-dir tests/foo-dev` is a plain run; a value that itself starts with `--` and ends in `-dev` would be read as a flag. `--telem` cancels the implied off (it does not skip the consent prompt or replace saved consent), and `--no-telem` beats both. With `--debug` the game prints the deciding rule: `TELEM: off, <flag> implies --no-telem`, `TELEM: on, --telem overrides <flag>`, `TELEM: off, --no-telem` or `TELEM: off, --no-telem wins over --telem`. Flags are matched as whole tokens, so `--telem` is never read out of `--no-telem`.

**Where settings live (#284):** `sss_settings.ini` (volumes, fullscreen, difficulty, telemetry consent, callsign, key and gamepad bindings, high score) is kept in a per-user folder, so it doesn't matter where the game is launched from: `$XDG_CONFIG_HOME/sss` (default `~/.config/sss`) on Linux, `%APPDATA%\sss` on Windows, `~/Library/Application Support/sss` on macOS. The game creates the folder if it's missing. On the first run with the new location it copies an existing `sss_settings.ini` from the launch folder, so current players keep their settings; the old file is left where it was and is no longer read. If the per-user folder can't be created or written, the game uses the launch folder, and if that isn't writable either it plays without saving settings (no error dialog). The local telemetry CSV (`sss_telemetry.csv`) stays in the launch folder (skipped if it isn't writable) and is written once, when the session ends or the window is closed, not on every event.

Dev builds only: `--settings-dir <path>` keeps `sss_settings.ini` in that folder (a relative path is from the launch folder; `.` is the launch folder itself), and any `--input-script` run uses the launch folder. So `tools/dev test`, `render`, `record` and the playthrough and determinism runs start from the settings in their own fresh launch folder and never read or write your own. `tools/dev run` mounts your host settings folder (`$XDG_CONFIG_HOME/sss` or `~/.config/sss`, created if missing) into the container, so a containerized run and a native run share settings. A `sss_settings.ini` in the repo root from before is copied into it on the first run.
