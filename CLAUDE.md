# Super Spaceguy Shooter — Dev Practices

## Branch discipline
- Stay on task. If you discover a bug while working on a feature branch, log it as a GitHub issue and move on. Do NOT fix it on an unrelated branch.
- Exception: if the bug was introduced by your current branch's changes, fix it here.
- Branch naming: **`type/short-description-ISSUENUMBER`** — issue number ALWAYS at the end. Examples: `feat/level-difficulty-120`, `fix/boss-model-82`. NO EXCEPTIONS.
- Before creating or switching to any branch: verify it has an issue number. If it does not, STOP and flag it to the user before touching any code.
- Before writing any plan or code: run `git branch` and confirm the current branch has an issue number in the name.

## Build requirement
The owner builds, tests and plays only through `tools/dev` (Podman/Docker container; see [`docs/container.md`](docs/container.md)). Any command written for a person uses `tools/dev`, never a bare `builds/sss` or `./tools/buildqb`.
- Play: `tools/dev run <game flags>` (rebuilds if stale; display, audio and pads passed through).
- Build: `tools/dev build` (build plus the `--version` smoke test). Must complete with no errors.
- Test: `tools/dev test` (full suite) and `tools/dev render <scenes>` (golden screenshots).
- Browser: https://theraccoonbear.github.io/Super-Spaceguy-Shooter/ and `/pr-N/?args=...` for `playtest` PRs.
- Always do a test build after any code change. Fix all errors before reporting back.
- Speech synth changes: iterate with `tools/dev voicerender` / `tools/dev critic render|eval` (seconds, speech-only build); run the full game build only for the PR checklist below.
- Hosts with QB64-PE installed can build natively instead: `./tools/buildqb sss.bas` (auto-creates the `qb64pe-dir/assets → repo/assets` symlink so `$EMBED:'assets/...'` resolves), then `builds/sss --version` as the smoke test. This is a note for agents on such hosts, not an instruction for the owner.
- After any change to `assets/gametext.txt` or `assets/gamevalues.ini`: run `bash tools/bake_speech_dict` from the repo root and commit the updated `assets/speech_dict.txt`. CI will fail otherwise.

## QB64-PE gotchas
- Plain `Dim x` (non-Shared) at module scope in `$INCLUDE` files is invisible to Subs — use `Dim Shared`. `Dim Shared x As String` works correctly; no `$` suffix needed.
- `_COMMAND$(n)` subscript form is not supported in QB64-PE v4.5.0 — use `COMMAND$` (full string)
- `Dim` inside a Sub or Function is local to it, so the same local name can be reused in different Subs. Never give a local `Dim` the same name as a `Dim Shared` variable
- Short names like `pos`, `val` are built-in keywords — prefix vars with context (e.g. `objPos`, `sndVal`)
- Without `Option _Explicit`, an undefined function or array compiles silently: `RNG!(RNG_FX)` with `rng.bas` missing becomes an implicit array read with `RNG_FX` an implicit 0, and a missing `Dim Shared` or `Const` becomes a 0-valued local. The game, every test and every CI-compiled tool start with `Option _Explicit` (it covers `$INCLUDE`d files too) — keep it in any new program, and include every module a file depends on (e.g. `src/sys/rng.bas` before `src/engine3d.bi`)
- `Not` is bitwise, not logical: `Not 1 = -2` (truthy), so `If Not flag` misbehaves when `flag` is `1` instead of `-1`. Use `If flag = 0` to guard a disabled feature, or define boolean consts as `0`/`-1`

## Running programs safely
A compiled QB64-PE program that hits an unhandled runtime error prints `Continue? y/n:` and re-reads stdin. At EOF that loops forever, and a container's output goes to the host journal (#427). The same loop happened from a scratch tool run in a container with stdin from `/dev/null`, output piped to `head` and a host-side `timeout` around `tools/dev`: `head` closing the pipe and `timeout` killing the wrapper both leave the container running.
- Run every compiled program and test through `tools/dev` (`test`, `shell`, `headless`, ...). Without a terminal it gives stdin `/dev/null`, a wall-clock limit (`SSS_DEV_NOTTY_TIMEOUT`, 600 s; `SSS_DEV_TIMEOUT`, 3600 s for build, test, render, bench) enforced by the client and by podman inside the container, memory, CPU and pid limits (not for `run` and the viewer window, where a CPU quota would stall the game and audio; `SSS_DEV_RUN_LIMITS=1` opts in), and no container log.
- Never start a program in the background, or without a time limit. Raise the limit with the env var rather than removing it.
- Never run a program that might read stdin without stdin from `/dev/null` or a terminal.
- Treat `Continue?`, `y/n`, `Runtime error` or the same line repeating as a failure: stop the process and its container at once (`podman ps`, `podman rm -f <name>`), then fix the cause.
- Keep output bounded (`| head -50`, `| tail -50`, or a log file) and never let container output stream unbounded. Do not rely on `head` or a host-side `timeout` to stop a container: they stop the client, not the container.
- Every program, scratch tools included, starts with `'$INCLUDE:'src/sys/failfast.bi'` so a runtime error exits 1 (see [`docs/testing.md`](docs/testing.md)).

## Worktrees
- Agents reuse or remove the worktrees they create under `.claude/worktrees/`; do not leave finished ones behind.
- After each merge, run `tools/prune-worktrees` (dry run) and then `tools/prune-worktrees --apply`. It removes worktrees whose PR is merged or closed and that are clean and unused, and deletes their local branches.

## Scope of work
- Fix only what was asked. Don't refactor, clean up, or fix adjacent things unless asked.
- No comments unless the WHY is non-obvious.
- No new files unless the task requires them.

## No outside languages for verification
- NEVER write Python (or any language outside this project's own stack) to "verify a hypothesis," even as disposable scratch work you don't intend to commit. This includes re-deriving/re-transcribing formulas from `.bas` or `.ts` code into a throwaway script to sanity-check them numerically.
- Hand-retyping shared math into yet another language to "just check" is the silent-transcription-divergence failure mode (two copies of the same math drifting apart). Doing it as a side-channel scratch tool is not exempt from that risk — it's the same mistake with extra steps.
- Verify TypeScript with TypeScript: write a real Vitest test importing the actual exported functions from the real module (under `server/`) against real project data. Verify QB64 with QB64: a scratch `.bas` harness or an addition to `tests/`, built and run the normal way.
- If a case ever seems to genuinely require an outside language, do not just do it. Stop, explain specifically and concretely why the project's own stack can't answer the question, and get the user's explicit go-ahead for that specific instance before writing a single line.

## Pull requests
- Every PR body must include `Closes #N` (or `Fixes #N`) for each GitHub issue the PR resolves. Without it the issue will not auto-close on merge.
- Every PR branches from master, never from another open PR's branch. If B needs A, merge A first or make them one PR.
- Refresh a branch from master only when it has a real conflict; being behind does not block merging.
- After every commit on a PR branch, push immediately. The user tests from a separate working copy and cannot see local commits.
- When a PR asks the owner to play-test by hand, add the `playtest` label so a browser preview is built (see [`docs/testing.md`](docs/testing.md) "Browser preview").
- Each step in "How to test (by hand)" gives a copy-paste `tools/dev run <flags>` command, e.g. `tools/dev run --scene playing4 --god`, never a bare `builds/sss`: the owner plays through the container, and `tools/dev run` rebuilds if stale. The steps start with `git fetch origin && git checkout <branch>`. When the PR has the `playtest` label, the step also links the PR preview with the same flags, e.g. `https://theraccoonbear.github.io/Super-Spaceguy-Shooter/pr-<N>/?args=--scene+playing4+--god`.

## Commit hygiene
- No AI attribution trailers in commit messages or PR bodies -- no `Co-Authored-By: Claude ...`, no `Claude-Session:`, nothing similar. `.claude/settings.json`'s `attribution` block disables these at the source; `tools/git-hooks/commit-msg` is a backstop that rejects a commit containing one.
- One-time per clone: `git config core.hooksPath tools/git-hooks` (git does not auto-discover a tracked hooks directory).

## Checklist and PR order
The branch goes up as a draft PR as soon as it builds, so it can be pulled and played while CI runs the full suite on all platforms. Before each push the build, the affected tests (step 3) and the affected render scenes must pass locally; CI is the gate.

1. **Build**: `tools/dev build` (natively: `./tools/buildqb sss.bas`) — must complete with no errors
2. **Smoke test**: `tools/dev build` runs `builds/sss --version` itself (natively: run it by hand) — must print the version and exit 0
   - Steps 1 and 2 must pass before every push. Then commit, push, and open the PR as a **draft** (`gh pr create --draft`) with `Closes #N` and its "How to test (by hand)" section.
   - Steps 3 and 4 (below) must pass locally before every push for the affected tests and render scenes only. CI then runs steps 3 to 6 on all platforms on every push. Fix what it finds and push again. Mark the PR ready (`gh pr ready`) as soon as CI is green.
3. **Automated tests (affected tests required before every push)**: `tools/dev test <names>` (natively: `tools/test <names>`) with every new or changed test, plus every test in `tests/` that `$INCLUDE`s a changed source file directly or through another included file (find them with `grep`, not by judgement). If the change touches shared state that most tests include (e.g. `src/sys/dims.bas`, `src/sys/rng.bas`, `src/engine3d.bi`), run the full suite; otherwise the full local run is optional. `tools/dev test` with no arguments is the full suite: it builds and runs every test in `tests/` in parallel, exactly as CI does on Linux, macOS and Windows (`.github/scripts/qb64test.sh`), then prints each test's output and a pass/fail summary. CI runs the full suite on all platforms and is the gate.
   - **Adding a test:** add its name on a new line in `tests/list.txt` (`merge=union`, so parallel PRs adding tests do not conflict; a duplicate line fails `tools/dev test`) and make it print `=== <name> ===` first. The runner rejects a binary that doesn't print its own banner, which is how it catches parallel-build mix-ups.
   - **Never run two native QB64-PE builds at once on one install** (e.g. two agents, or `tools/buildqb` in two terminals). On Linux and macOS qb64pe claims its temp folder without a lock, so concurrent compiles can silently produce each other's binaries (#239). `qb64test.sh` gives each worker its own QB64-PE copy; parallel agents should build through `tools/dev`, which runs each build in its own container.
4. **Render tests (affected scenes required before every push)**: `tools/dev render <scenes>` (natively on Linux: `tests/render/run.sh`) for the scenes the change can affect, plus any scene whose golden is added or re-blessed, must pass before every push. Without arguments it replays all seeded scenes in `tests/render/scenes/` and compares their screenshots with the goldens in `tests/render/golden/`; the full render run is optional locally. CI runs everything on the Linux job.
   - **Golden changes are deliberate.** If your change is meant to alter what's on screen, re-bless with `tools/dev render --update`, look at every changed golden PNG before the PR is marked ready, and list the changed goldens and why in the PR. If a golden fails and you didn't mean to change rendering, fix the code, never the golden. Bless from the container so goldens match CI. See [`docs/testing.md`](docs/testing.md) "Render tests".
5. **Speech dict**: if `assets/gametext.txt` or `assets/gamevalues.ini` changed, run `bash tools/bake_speech_dict` and commit `assets/speech_dict.txt`.
6. **Full playthrough**: runs in CI as its own non-blocking job (`playthrough`); it doesn't gate PRs, a failure shows as its own red check. Don't run it locally before committing. Run it locally (`tools/dev build && tools/dev shell tests/playthrough/run.sh`, needs an empty `assets/.env`) only to debug a playthrough failure. If the game flow changes on purpose (`assets/sequence.txt`, game states, stages, bosses, crawls, input, the boot screens), update `tests/playthrough/expected.txt` (see [`docs/testing.md`](docs/testing.md)).

> **Tests include the real shared state.** A test that needs game state starts with `src/sys/rng.bas`, `src/engine3d.bi` and `src/sys/dims.bas` (see `tests/dock_test.bas`) and stubs only collaborator Subs it cannot include; the sequencer tests share theirs in `tests/seq_stubs.bi`. Never copy a `Dim Shared` or `Const` from `dims.bas` into a test: `tools/check_test_dims` (run first by `qb64test.sh`) fails the suite and names the test and the variable. A new module only needs a stub if a test includes code that calls it.

## Definition of done — a task is NOT complete until ALL of these are true
1. Build and smoke test passed before each push (checklist steps 1 and 2), and the affected tests and render scenes (steps 3 and 4) passed locally before each push; the speech dict is baked when its inputs changed
2. All changes are committed and pushed to the PR branch
3. A PR is open against master with `Closes #N`, and marked ready (no longer a draft)
4. **CI is green** — check with `gh pr checks <number>` and wait for all checks to pass before reporting the task complete to the user

Never tell the user a task is done while CI is still running or red. Silence is better than a premature "done."

## Tackling a task
- Regardless of how enthusiastic the user is to get started, make a plan that is shared first.
- For bugs, features, or any discrete coding task, there should be:
    - "Feature/Bug/Etc" type branches created for the work
    - Before code is written, a plan is formulated
    - The plan includes LOE expressed in Agile "story points", understanding that GenAI LOE is not human, but still, give relative scale.
    - The plan expresses any concerns or pushback if the user is going against best practices or otherwise potentially painting themself in a corner
- Once a plan is approved by the user, you can proceed
- Other bugs or feature ideas that arise during coding should get a GitHub issue created for them

## Agent skills

### Issue tracker

Issues live in GitHub Issues on `theraccoonbear/Super-Spaceguy-Shooter` (`gh` CLI). See `docs/agents/issue-tracker.md`.

### Domain docs

Single-context: `CONTEXT.md` at repo root is the primary orientation document — load it at the start of any session touching game code. ADRs in `docs/adr/`. See `docs/agents/domain.md`.
