# Scene sequencer (`src/sys/sequence.bas`)

## What problem it solves

The game's entire flow (intro crawl, cutscene cards, title screen, six combat/boss/asteroid stages, outro) is a graph of named blocks, each naming the block that follows it, defined in a plain-text data file (`assets/sequence.txt`) rather than hardcoded as a state machine in QBasic. Adding, reordering, or rebalancing stages is a data edit, not a code change, and `--scene <name>` (see the [root README](../../docs/cli.md)) can jump straight to any waypoint for testing without playing through everything before it.

## `sequence.txt` format

```
label:id [secret]      block header; id is optional, becomes part of --scene names
    TASK key=val ...    task line, must be indented (spaces or a tab)
    NEXT <target>       the block's last line: the successor
```

A block is a header, its tasks (which run in order) and one `NEXT <target>` as its last line. `NEXT` is required and is a block exit, not a task: it adds no table entry, so `seqCount` and the milestone `seqIdx`/labels are unaffected. The target is `level:2` (the same `label:id` spelling as the header) or `end`, the deliberate terminal (the run is over; the outro uses it). File order means nothing. `secret` (a bare word on the header) marks a block no `NEXT` reaches, entered only by an explicit jump (`--scene`); it still needs a `NEXT`. A task after `NEXT`, a second `NEXT`, a `NEXT` with no target, or the old `next=` on a header are load errors. Docks and arrivals are ordinary tasks, so a block with no dock simply has none (stage 6). Example:

```
title:
    TITLE mus=title
    NEXT level:1

level:6
    ...
    ARRIVE mus=planet
    NEXT outro

outro:
    CRAWL txt=outro mus=crawl
    CRAWL txt=credits mus=crawl voice=0
    TITLE mus=title
    NEXT end

egg: secret
    CRAWL txt=hidden
    NEXT title
```

Conditional exits (`IF <flag> NEXT <target>`, choosing between successors) are not implemented yet; see #354, #315 and #271.

Five task types:

| Task | Fields | Effect |
|---|---|---|
| `CRAWL` | `txt=<gtext-key>` `mus=<cue>` `[voice=0]` | Shows the scrolling narrative crawl (text pulled from `assets/gametext.txt` via the given key). `voice=0` makes it an unvoiced crawl, see below |
| `CARD` (alias `EMPEROR`, kept for backward compatibility) | `img=<image-key>` `mus=<cue>` | Shows a full-screen cutscene card |
| `TITLE` | `mus=<cue>` | Shows the title screen |
| `PLAY` | `type=combat\|boss\|asteroid` `mus=<cue>` `[trigger=<n>]` `[roster=<types>]` `[bg=planet\|waypoint]` | Enters gameplay. `trigger` is a score/distance threshold, see below |
| `ARRIVE` | `mus=<cue>` | Shows the planet-arrival screen for the stage just completed |
| `DOCK` | `[mus=<cue>]` | Opens the upgrade dock (`src/state/dock.bas`); an explicit task in each block that has one (none after the last stage). `--scene dockN` jumps to it |

Example (`assets/sequence.txt`, stage 3, a combat phase followed by a boss fight):

```
level:3
    CRAWL txt=stage3 mus=crawl
    PLAY type=combat mus=game trigger=10
    PLAY type=boss mus=boss
    ARRIVE mus=planet
    DOCK
    NEXT level:4
```

`trigger` means different things per `PLAY` type: for `combat`, the enemy kills that end the phase (scaled by `NERF_FACTOR` in `--nerf` mode, at least 1; points from power-ups and bonuses don't count, #312); for `asteroid`, distance in parsecs; `boss` ignores it (a boss fight ends when the boss dies, not on a kill count).
Combat `PLAY` lines also take `roster=` (#136): a comma list of the enemy formation types the level's waves draw from, using the type names of `assets/config/enemies.ini` (`solo`, `arrow`, `hline`, `vcol`, `pincer`, `vwedge`). Level 1 sends `solo,vcol`; each later combat level adds one type (level 2 `arrow`, level 3 `hline`, level 5 `pincer`, level 6 `vwedge`). A type missing from the previous combat `PLAY`'s roster (`SEQ_PrevRoster$`, which skips boss, asteroid and scripted lines) is that level's debut: its first wave is that type and it is picked `debut_weight` times as often (`assets/config/enemies.ini`, live-tunable in `--enemy-dev`) for the rest of the level; later levels treat it as an ordinary member. No two waves in a row are the same type while the roster has another, so the debut share is `w / (w + others)` after a non-debut wave and zero right after a debut wave. A missing `roster=`, an empty one or a misspelt name means every type with no debut, and the first combat `PLAY` has no previous roster so no debut. The dispatch only stores the two strings (`seqRoster`, `seqPrevRoster`); `WAVE_Spawn` turns them into `rosMask` / `rosDebut` on a stage's first wave (`src/gameplay/roster.bas`, tested by `tests/roster_test.bas`).



**Unvoiced crawls (`voice=0`, #386).** A `CRAWL` is narrated whenever the player's narration setting is on. `voice=0` on the task turns that off for this crawl alone: it scrolls at the normal crawl speed (the narration-off reading pace), never hands a paragraph to the speech queue whatever `settingNarration` says, and fast-forward (SPACE) and skip (SPACE then ESC) work as in any crawl. Without the key the crawl is voiced, so existing crawls are unchanged. `SEQ_CrawlVoiced%(key)` answers for a gametext key (0 when a `CRAWL` task with that `txt=` has `voice=0`; code-started crawls such as `death_final` have no task and stay voiced); `CRAWL_Prep` multiplies the narration level by it, and `crawlVoiced` carries it to the per-frame `CRAWL_Step%` call. `tools/bake_speech_dict` skips the gametext blocks of unvoiced crawls, so names and credits never enter the speech dict (and need no pronunciations). The credits roll (`txt=credits`) uses it: it plays right after the outro, before the final `TITLE`. Edit its names in `[BLOCK:credits]` of `assets/gametext.txt`; a `[NAME]` line is a placeholder for a name not yet filled in. The crawl is capped at `CRAWL_MAX_LINES` (64) wrapped lines, blank lines included. `tests/crawl_step_test.bas` proves an unvoiced crawl never speaks, with and without fast-forward; `tests/seq_graph_test.bas` checks the shipped flags.
Boss `PLAY` lines take `model=` (`bastion`, `hydra` or `orbiter`; none or an unknown name means bastion), the fight's 3D model (`S2_BOSS_*` in `assets/models_ships_v2.e3d`, #415): level 3 `model=bastion`, level 5 `model=hydra`, level 6 `model=orbiter`. The boss hitbox is the model's own extents (Bastion keeps the old boss box); attacks, hit points and timing do not depend on it (`BHP_ModelMesh%` in `src/gameplay/bosshp.bas`). They also take per-phase lists, one comma-separated entry per HP phase: `mus=` (music cues), `speech=` (gametext keys; an empty entry means no line), and `attack=`. `seek=` is a single number, the bullet homing strength; the shipped lines leave it out, so each boss uses its own `<model>_seek` in `assets/config/bosses.ini` (#432). `attack=` is not per phase: it is the boss's attack pool (#26), any of `laser`, `spore` (spore bloom), `cut` (the cut) and `devour` (a pull toward the boss). Each volley the boss picks ONE pool entry at random, never two at once (the one exception: during devour's pull the boss keeps firing lasers, by design); a special that just fired cools down for 4 s, and picking it again in that time fires lasers instead (see `src/gameplay/attacks.bas`). Pools stack across bosses: level 3 is `attack=laser,spore`, level 5 `attack=laser,spore,cut`, level 6 `attack=laser,spore,cut,devour`. HP phases still escalate every attack: bigger, faster laser patterns, one spore cloud per phase reached (`src/gameplay/spores.bas`), one cut per phase reached in a chain (`src/gameplay/cuts.bas`), a stronger devour pull per phase (`src/gameplay/devour.bas`). The boss's hit points are its `<model>_hp` in `assets/config/bosses.ini` (#90, #432: bastion 30, hydra 90, orbiter 130; x 0.1 under `--nerf`, at least 3); an `hp=` on the line overrides them for that fight. The rest of each boss's tuning (fire periods, bullet speeds, movement, the charge) is its block in the same file (`src/gameplay/bosscfg.bas`). Phase 2 and 3 start at 66% and 33% of it, a hit never carries past the next phase's start, and the boss is shielded while each phase callout plays (`src/gameplay/bosshp.bas`). `secs=` (#90) is how long the fight is expected to take, for the dock's NEXT JUMP NEEDS (level 3 `secs=22`, level 5 `secs=25`, level 6 `secs=32`; missing = `fuel_boss_secs` in `assets/config/economy.ini`).

## Runtime API

```basic
SEQ_Load seqText$        ' parse sequence.txt (or any string in the same format) into the block and task tables; call once at startup
SEQ_Validate$()           ' "" when sound, else one problem per line: load errors, no NEXT, dangling NEXT, unreachable non-secret blocks
SEQ_NextIdx%(i)           ' the task after task i, following NEXT across blocks; -1 = the sequence ends
SEQ_Advance               ' step forward one waypoint and execute it (sets gameState, triggers music, etc.)
SEQ_RewindToTitle         ' jump seqIdx back to the first TITLE waypoint, without executing anything
SEQ_QuitRun               ' pause-menu quit: session end with exit=quit, run over, park at the title
SEQ_QuitProcess           ' window close / title QUIT: a run in progress ends once as exit=quit (no run, nothing)
SEQ_JumpToScene%(spec$)   ' resolve a --scene spec to a table index; returns -1 + seqLastError on failure
SEQ_GetKV$(sval$, key$)   ' extract "key=val" from a task's key=val... string
SEQ_BlockPlay$(i, dir)    ' the type= of the PLAY before (dir -1) or after (+1) task i in its own block, "" if none (#356)
SEQ_CountsLevel%(i)       ' -1 when PLAY task i counts the level: its block's first PLAY, never a boss
SEQ_LevelOf%(i)           ' N for a task in block "levelN", else 0
SEQ_KillTarget&(i)        ' a combat PLAY's kill target (trigger=, x NERF_FACTOR under --nerf, at least 1)
SEQ_StageProgress!        ' 0..1: this combat's kills over its target (the body ahead's size; each combat from 0)
SEQ_BgBodyOf%(v$)         ' a combat PLAY's bg= value: SEQ_BG_PLANET ("" or planet), SEQ_BG_WAYPOINT (waypoint), else -1
SEQ_HasDock%(n)           ' -1 when block "levelN" has a DOCK task (Story saves one snapshot per dock, #559); no jump
SEQ_LevelName$(n)         ' level N's destination, planetN in gamevalues.ini; "" when there is no block "levelN"
SEQ_PrintScenes fh        ' print all valid --scene names, for --help
```

`SEQ_Advance` is the workhorse: it moves `seqIdx` to the next task (the next one in the block, else the first task of the block its `NEXT` names; `SEQ_NextIdx%`), looks at `seqKind(seqIdx)`, and does whatever that waypoint means. It sets `gameState`, sets the music cue, and for `PLAY` specifically, resets the appropriate stage state (`levelNum`, `stageKills`, `stageKillTarget`, `levelType`, fuel for asteroid fields, `boss.warnTimer` for boss fights, and so on). The chain ending (a `NEXT end` block running out of tasks), or landing on the outro's `TITLE` task, both mean "the run is over" (`SEQ_EndRunWin`): leftover credits are cashed in, `highScore` is saved if beaten, and `TELEM_SessionEnd` fires with `exit=win`. That only happens while `seqRunActive` is set: the first `PLAY` of a run sets it (not in a tutorial run, see below), and every run end (win, death, stranded, `SEQ_QuitRun`) clears it. Any other landing on a `TITLE` task, such as SPACE on the intro emperor card or `--scene title`, just shows the title, the same as ESC (#331). Either way `SEQ_RewindToTitle` parks `seqIdx` at the first title waypoint.

### The title screen is a waypoint, not a mode

This is the sequencer's central design choice: `GS_TITLE` isn't a state the game falls back to and later leaves via a special "start game" transition, it's just another `SEQ_TITLE` task in the table. `SEQ_RewindToTitle` always parks at the *first* title waypoint (right after the intro crawl/card), so "New Game" from the title is really just "advance from here," which naturally lands on chapter 1's crawl. The prologue crawl and emperor card, at the very front of the table, are only ever visited once per process lifetime: the game boots directly into them and nothing ever rewinds `seqIdx` that far back.

### Story resume (#559)

A Story attempt (`GAME_NewStory`, `src/sys/game.bas`) starts like a New Game when the story has no dock saved: `SEQ_RewindToTitle`, then `SEQ_Advance` from the title waypoint into level 1. With a saved dock N (`STORY_Furthest%`, which skips docks `SEQ_HasDock%` says `sequence.txt` no longer has) it resolves `dockN` with `SEQ_JumpToScene%`, seeds `levelNum`, `planetCurrent` and `planetNameIdx` to N as `--scene dockN` does, sets `seqRunActive` (the run is in progress, though no `PLAY` has run yet, so a window close at that dock still ends the session), and calls `SEQ_Advance`, which runs that `DOCK` task. Leaving the dock advances into level N+1 as in a played run. `SEQ_EndRunWin`, `SEQ_QuitRun` and `SEQ_QuitProcess` call `GAME_StoryRunEnd`, which writes the attempt's deaths (and on a win marks the story complete) to `sss_settings.ini`; `SEQ_SaveHighScore` skips Story. Level numbers and names for the Story menus come from the sequence (`SEQ_HasDock%`, `SEQ_LevelName$`), not fixed counts.

### `--scene` resolution (`SEQ_JumpToScene%`)

```
crawl0     -> the CRAWL task in label "crawl0"          (intro crawl)
crawlN     -> the CRAWL task in label "levelN"           (N >= 1)
playingN   -> the first PLAY type=combat|asteroid task in label "levelN"
bossN      -> the first PLAY type=boss task in label "levelN"
title      -> the first SEQ_TITLE entry
emperor    -> the first SEQ_EMPEROR entry
tutorial   -> the first task of the secret block "tutorial" (SEQ_JumpToLabel%), entered by GAME_StartTutorial (which also starts the step runner), not by SEQ_Advance alone
slingshot  -> the first PLAY type=slingshot in any "levelN" block (#356: level 2's)
slingshotN -> the first PLAY type=slingshot in label "levelN"
```

It sets `seqIdx` to one *before* the resolved index and returns the resolved index; the caller (`sss.bas`'s startup block) then calls `SEQ_Advance` once to actually land on it, same as normal flow, just seeded to start somewhere other than the very beginning. For `playingN`/`slingshotN`, `sss.bas` also pre-seeds `levelNum` from the target task's block (`SEQ_LevelOf%`: N for `levelN`), less 1 when that task is its block's first PLAY (`SEQ_CountsLevel%`), since `SEQ_Advance` counts the level only there: `playing2` → 1 (its first combat counts 2), `slingshot2` → 2 (mid-level, counts nothing). `bossN` → `levelNum = N` from the scene name's digits, since a boss never counts, so per-level kill targets and planet indices come out the same as if you'd played through normally.

### The tutorial run (#240)

`tutorial` is a `secret` block: one `PLAY type=combat script=tutorial` task, then `TITLE`, `NEXT end`. The task is the whole hand-off: `script=tutorial` names the step script `assets/tutorial.txt` (embedded as `TUTSCRIPT`), and `TUT_Begin%` (`src/state/tutorialplay.bas`) loads it, validates it, and takes over the flight. The combat `trigger=` is not used: the run ends when the script does. The block is entered by a label jump, `SEQ_JumpToLabel%(name)`: `seqIdx` is parked one before the block's first task and `seqJumpTo` set, so the next `SEQ_Advance` lands on it whatever precedes. `GAME_StartTutorial%` (`game.bas`) is the entry routine next to `GAME_NewGame`: `GAME_ResetState`, no `TELEM_SessionStart`, the jump, `tutorialRun = -1`, `SEQ_Advance`, then `TUT_Begin%`. Three things call it: `--scene tutorial` (`sss.bas`), the title command console's TUTORIAL row, and the first-play gate.

**The step runner** (`src/sys/tutorial.bas`; its header has the grammar) runs a linear script one frame at a time and knows nothing about the game: the glue fills a snapshot (`tutIn*`: distance flown, shots, hits, kills, dodged bolts, canisters caught, whatever is in flight, whether the instructor is still speaking) before each `TUT_Tick` and acts on the requests it leaves (`tutOut*`: speak a block, cut the line, spawn something, feed a bolt or canister, flush the world). Script lines:

| Step | Meaning |
|---|---|
| `LESSON <key>` | start of a lesson; `<key>` is a gametext block holding its title. The lesson skip jumps to the next one |
| `SAY <key>` | the instructor speaks gametext block `<key>` (`SPK_Say`) and shows it; the step ends when the speech has finished (the speech clock counts frames, #329) or is skipped. The line stays on screen through the WAITs that follow |
| `HIGHLIGHT <element>` | outline a HUD element: `sh la fu score hi lives reticle`; `off` clears it |
| `SPAWN <type> [count=n]` | place objects ahead of the ship now: `ship bolt asteroid shield fuel points` |
| `STREAM ship [kills=n] [fire]` | keep drones coming (at most two, and no more than the kills still needed) until n have been shot down; `fire` makes them shoot back. `STREAM off` stops it |
| `WAIT <condition> [arg]` | hold until the player has: `move [dist]`, `camera` (entered camera mode and left it), `shoot [n]`, `hit [n]`, `kills <n>`, `dodge [n]` (enemy bolts that passed without a hit), `pickup shield\|fuel\|points`, `clear` (no asteroid in flight). `dodge` and `pickup` feed a bolt or canister while none is in flight, so a miss never stalls the script |

Nothing advances on a timer: there is no timing step, a WAIT never expires, and a SAY ends on speech or a skip. `TUT_Parse%` collects every error as `line N: message`; `TUT_Validate$` also checks that the script opens with a `LESSON`, that every key is a gametext block, that no spoken line is longer than the two rows of the panel, and that a `WAIT kills` or `WAIT hit` has ships coming from a `STREAM` or `SPAWN` in the same lesson. `tests/tutorial_script_test.bas` runs those checks against the real file and every failure case.

**The lessons** (one flight, about 4 minutes): flying and camera; shooting and aim assist; reading incoming fire and dodging (drones keep coming until 3 are down); the HUD bars and fuel (SH, LA, FU, SCORE, HI, the ship squares; PSC is mentioned, there is no asteroid field to show it); pickups and hazards. Boss attacks are not covered. The narration is the `tut_*` blocks of `assets/gametext.txt`, spoken by the Orientation Unit (a bored, officious training program filling in a form), at the player's narration speed; run `bash tools/bake_speech_dict` after editing it.

**Skipping** (`TUT_SkipTick%`, one frame at a time, frames not seconds): the narration skip key (ENTER; the nova button on a pad) released within 30 frames is a tap and skips the line being spoken; held for 120 frames (2 s) it files a waiver: the instructor speaks the waiver line and the tutorial ends. A press between the two does nothing, and a key still down from the menu that started the tutorial is ignored until it is let go, so leaving by accident is not possible. N (the roll button on a pad) skips to the next lesson; skipping the last one ends the script.

**Ending** (`TUT_Finish`): `settingTutorialDone` is saved (`tutorial_done=1` in `sss_settings.ini`), then `SEQ_RewindToTitle` (which clears `tutorialRun`) and either `GAME_NewGame` (the gate started it, `tutGated`) or the title (a replay). The rewind comes first so the New Game starts from the title waypoint and lands on stage 1's crawl, not on the intro. The pause menu's retreat (`TUT_Abandon`) counts as skipped. `settingTutorialDone` lives in `settingsio.bas`: a settings file with no `tutorial_done` line counts as done, and only a first run, with no file at all, starts at 0. `TUT_GateDue%` decides whether the title's start (`TUT_StartFromTitle`) runs the tutorial first: not done, not scripted (`iscActive`), no `--scene`, and a session that can save the answer. Scripted and `--scene` runs bypass the gate, so `tests/playthrough/expected.txt` is unchanged.

`tutorialRun` (`dims.bas`) is the run flag. It is cleared by `GAME_ResetState` (every New Game) and by `SEQ_RewindToTitle` (pause quit, finishing, the game-over card, ESC on the intro; every way back to the title). While it is set:

- `PLAY` does not set `seqRunActive`, so `SEQ_EndRunWin` (the block's `TITLE`) and `SEQ_QuitProcess` do nothing: no cash-out, no `exit=win`.
- `TELEM_Row`, `TELEM_SessionStart` and `TELEM_SessionEnd` return at once: no CSV row, no queued row, no score POST.
- Every `highScore` update (`playing.bas` at the death and game-over steps, `DOCK_Strand`) is skipped.
- `PLAYER_TutorialGuard` (each frame, `playing.bas`) and `PLAYER_TakeDamage` keep shields and fuel full and clear `fuelStranded`; `SUP_Stranded%` is never true. `--god` (`godMode`) is separate and unchanged; it also refills the laser, the tutorial protection does not.
- `WAVE_Spawn` does not run: the script places everything (`TUT_Place*`), so the lessons are the same every time.
- The difficulty is the player's chosen one (`DLV_Begin` reads `settingDifficulty`, which nothing here writes).

The block has no `ARRIVE` or `DOCK` (`planetNames` is `1 TO PLANET_COUNT`). Its combat `PLAY` increments `levelNum` to 1, so fire scale and fuel prices read the stage-1 rows; the next `GAME_ResetState` sets it back to 0. `tests/tutorial_run_test.bas` covers the isolation and the gated hand-over to a normal run; `tests/tutorial/run.sh` plays the whole tutorial from a script.

### The moon slingshot (#356): mid-level 2

`PLAY type=slingshot` is the moon slingshot stage (`src/gameplay/slingshot.bas`, `src/state/slingshot.bas`, tuned in `assets/config/slingshot.ini`). It plays in the main flow as level 2's mid-level event, like a mini-boss between two combats:

```
level:2
    CRAWL txt=stage2 mus=crawl
    PLAY type=combat mus=lvl2 trigger=8 roster=solo,vcol,arrow bg=waypoint
    PLAY type=slingshot mus=lvl2
    PLAY type=combat mus=lvl2 trigger=5 roster=solo,vcol,arrow
    ARRIVE mus=planet
    DOCK mus=dock
    NEXT level:3
```

The two combats split the level's 13 kills, 8 and 5: the slingshot is the shortcut, so the second is the short last stretch to the planet (arrow debuts in the first; the second reads the first's roster, so no second debut). The `stage2` crawl sets the slingshot up: the enforcers' drones watch the direct lanes and the tanks are too small to burn straight in, so the route bends past the ice giant Sormustin (`waypoint2` in `assets/gamevalues.ini`) and dives its moon Neula (`moon2`) to be flung on toward Velunis.

**Level counting.** Only a level block's first `PLAY` counts the level (`SEQ_CountsLevel%`): level 2's first combat sets `levelNum` to 2, and neither the slingshot nor the second combat adds to it. A boss never counts. The rule holds for any mix of `PLAY` lines, so a slingshot may open a level or sit anywhere in it. `--scene playing2` lands on the first combat (seeded `levelNum = 1`), `--scene slingshot` / `slingshot2` on the slingshot (seeded 2, which it keeps).

**The body ahead.** Each combat grows its own body ahead from small to full size over its own kills (`SEQ_StageProgress!`), and names it with `bg=` (`SEQ_BgBodyOf%`, kept in `stageBgBody`): `planet`, the default, is the level's planet; `waypoint` is the giant the leg passes, drawn by `PGN_RenderGiant` (`src/2d/planetgen.bas`: smooth cloud bands, a soft limb, a faint ring, no craters) and tuned by `slg_giant_*` in `slingshot.ini`. Level 2's first combat passes the ice giant (`bg=waypoint`), its second closes on Velunis from small. All the bodies are flat 2D discs: depth and motion are faked with size and parallax.

**The approach beat.** A combat whose next `PLAY` in the block is a slingshot (`SEQ_BlockPlay$`) does not cut to it. Once its kill target is met and the clear-out is done (the fighters break off, no more waves), `boss.bas` starts the beat (`slgLeadF`) and `planetTransitionTimer` runs `slg_lead_frames` (4 s) before `SEQ_Advance`. The moon is already there: from the combat's start (`bg=waypoint`) `SLINGSHOT_MoonPrep` builds its surface a slice a frame and `SLINGSHOT_DrawCombatMoon` shows it in front of the giant (`SLG_CombatMoonAt`, `slg_neula_*`: off the giant's centre, growing faster than it), lit as dimly as the giant (both bodies are opaque discs, dark rather than see-through, so the stars never show through them). Each beat frame `SLINGSHOT_Lead` shrinks away the rocks still out (`SLG_LeadRocks!`, gone by `slg_lead_rock_end`, so nothing is on screen to jump at the hand-over); the ship flies as in combat, and the moon moves to where the stage's approach places it, the approach anchored on the ship (`slgsAnchorY`/`Z`). At the hand-over the stage's frame is rebased onto the ship (`REBASE_Ship`: the ship lands on the pocket's start with the camera, stars and particles moved by the same amount), so nothing on screen jumps, re-centres or swings, wherever the ship was; the slingshot camera's bank eases in with its gates. The giant stays as the backdrop. `SLINGSHOT_DrawLeadCard` shows SLINGSHOT AHEAD / FIND THE Q ZONE. The slingshot `PLAY` then sees `slgFromLead`: it keeps the stars, holds the moon at the strength the beat left it until its own emergence passes it, and fades its gates, brackets and HUD in over `slg_enter_frames`. The giant is drawn behind the moon from where the beat left it (`SLINGSHOT_DrawGiant`; a `--scene slingshot` start places it by `slg_giant_x`, `_y`, `_r` and `_alpha`) and on the sky from there (`CAM_SkyAt`, #541: it turns and rolls with the stars, as the moon does), looms a little larger over the approach, then slides off screen as the stage runs on, slowly and then faster (`SLG_GiantSlide!`, `SLG_GiantAt`), gone by `slg_giant_slide_end`, before the exit's limb wipe. `--slingshot-dev` **D** hides and shows it. The first stage frame is the beat's last view. Every knob is `slg_lead_*` in `slingshot.ini`, and the curves are pure `SLG_` functions tested in `tests/slingshot_test.bas`.

**The exit.** Holding the Q Zone to the end of the stage is the success: +1000, then `SLGS_EXIT` hands over to the second combat over `slg_exit_frames` (3.5 s) instead of a cut. The launch out of the well (a share of the FOV kick and star streaks, eased out) and a camera whip; the moon is already gone: the launch swung it out of frame (`SLG_MoonOut!`, `slg_moon_out_*`, by the launch's peak); any heat left peels off and the wormhole tendrils withdraw; the roll and lift ease to 0; the ship takes no input (`SLINGSHOT_InputOff%`) and slows as in flight with the keys let go, the camera following it as combat's does; the slingshot HUD (Q Zone gauge, phase bar, brackets) fades, and a card shows `SLINGSHOT +1000` and the wormhole loops. Then `SLINGSHOT_Handover` frees the moon's surface (`PGN_Free`) and the wormhole's tables, rebases the frame onto combat's centre (`REBASE_Ship`: the ship, its trail and the view stay put on screen) and calls `SEQ_Advance`. A combat `PLAY` that follows a slingshot in its block (`SEQ_BlockPlay$`) keeps the stars instead of `StarfieldReset`; the hand-over then sets `spawnTimer` to hold the first wave back `slg_exit_grace` seconds and `slgExitT` to fade the crosshair in over `slg_exit_cross_frames` (`hud.bas`). Nothing else in combat changes: every exit knob is in `slingshot.ini`, the easing curves are pure `SLG_` functions tested in `tests/slingshot_test.bas`.

**The 1UP easter egg (#378).** Every `slg_1up_every`-th time the wormhole throws the ship back (loops 5, 10, 15, ...) the restarted stage puts a 1UP power-up (`PUP_ONEUP`, an extra ship, drawn as the HUD's ship icon in the power-up frame) on the approach line, `slg_1up_x` ahead at the Q Zone's centre; a moon dive's restart never does (`SLG_OneUpDue%`). Catching it gives a ship (no cap) and makes the run an easter-egg run (`runEgg`, `CR_EggRun`, cleared per run by `CR_ResetRun`): a `run_flag` telemetry row, no local high score (`SEQ_SaveHighScore`, on a win, a game over or stranded), the win tally's `EGG RUN - NO HIGH SCORE` line, and a score post with `egg` = 1, which the server stores and keeps off the leaderboard. `--slingshot-dev` **L** sets the loops to one short of the next 1UP; `--pup oneup` places one anywhere.

**Fuel.** The dock before level 2 quotes both combats, the approach beat and the slingshot (`SEQ_NextLeg`, `SUP_LegNeed!`; `economy.ini`): 8 + 5 kills x 3.9 s = 50.7 s, + the second combat's own opening and clear-out (`fuel_combat_secs` 7.5 s) + the beat (`fuel_lead_secs` 4 s) = 62.2 s x 1.32 = 82.1 fuel, + one slingshot pass at its own burn (`fuel_slingshot_pass` 29 fuel, a safe upper bound: the measured sloppy pilot with one wormhole loop; clean 24.3, average 26.1) = 111.1, x 1.15 = 127.8 fuel (the dock shows 128 FU): more than the base tank (100), inside the first tank upgrade (130). The quote slightly overestimates: an average pilot burns about 62.2 s x 1.32 + 26.1 = 108.

Ember and briefing lines for the slingshot are #518's. The credits already thank $teve for the idea.

## How to add a new task type

1. Add a `Const SEQ_YOURTYPE = <next number>` alongside the existing `SEQ_CRAWL`/`SEQ_EMPEROR`/`SEQ_PLAY`/`SEQ_TITLE`/`SEQ_ARRIVE` constants.
2. Add a `Case "YOURTYPE" : SEQ_Add SEQ_YOURTYPE, seqlSval` branch in `SEQ_Load`'s task-line `Select Case`.
3. Add a `Case SEQ_YOURTYPE` branch in `SEQ_Advance`'s dispatch `Select Case` that does whatever entering this waypoint should do (set `gameState`, set a music cue, reset whatever state the new mode needs).
4. If it should be reachable via `--scene`, add its name to `SEQ_SCENE_TYPES` (the one list `CLI_Parse` accepts and `--help` walks), a case to `SEQ_JumpToScene%`'s type dispatch, and a case to `SEQ_SceneList$` if it should only be listed when `sequence.txt` has one. `scene_jump_planet_test` jumps to every scene `--help` lists.
5. Add task lines using it to `assets/sequence.txt`.

## Known limitations and gotchas

- **`SEQ_MAX = 64` tasks and `SEQ_BLK_MAX = 32` blocks are fixed caps.** Going past either sets `seqLoadErr` (the extra entry is dropped) and `SEQ_Validate$` reports it; `tests/seq_graph_test.bas` asserts the shipped file loads clean with headroom.
- **`SEQ_GetKV$` is a linear string scan, not a real parser.** Values can't contain spaces (a space always ends the value), and there's no escaping.
- **Single global `seqIdx`, no history, no conditional branching.** Each block has exactly one successor. There is no "go back" and no choosing between successors based on player choices (#315, #271); `SEQ_RewindToTitle`, `--scene` and a Story resume (`seqJumpTo`, so a jump may land on any block's first task whatever precedes it) are the only jumps.
- **`--scene playingN`/`bossN`'s `levelNum` seeding is convention-based**, parsed from the scene name's digits rather than derived from the sequence table itself. If the `levelN` label-naming convention in `sequence.txt` ever changes, this logic (in `sss.bas`'s startup block, not in `sequence.bas` itself) needs to change with it.

## Testing in isolation

These test files cover this thoroughly with stubbed game state, no full game boot required:

```bash
tools/buildqb tests/seq_trace_test.bas         && builds/seq_trace_test          # boot flow, NewGame, ESC-at-emperor regressions, highScore
tools/buildqb tests/tutorial_run_test.bas      && builds/tutorial_run_test      # the tutorial run: no record, cannot be failed (#240)
tools/buildqb tests/tutorial_script_test.bas   && builds/tutorial_script_test   # the step runner and tutorial.txt: parser, validation, a simulated pilot, the skip key (#240)
tools/buildqb tests/tutorial_gate_test.bas     && builds/tutorial_gate_test     # the first-play gate and tutorial_done in the settings file (#240)
tools/buildqb tests/seq_dispatch_test.bas      && builds/seq_dispatch_test       # parser, SEQ_GetKV$, SEQ_JumpToScene% valid/invalid, SEQ_Advance dispatch per task type
tools/buildqb tests/scene_jump_planet_test.bas && builds/scene_jump_planet_test  # --scene playingN -> correct planet/stage index for every level
tools/dev test                                                      # (runs seq_graph_test, among all tests) shipped file validates (no dangling NEXT, dead end, unreachable block, overflow); each failure detected; Advance/NextLeg follow NEXT; secret blocks
```

For an end-to-end check against the real game binary, `--scene <name>` is itself the fastest manual test: `builds/sss --scene boss3` drops straight into stage 3's boss fight.
