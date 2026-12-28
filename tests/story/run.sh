#!/usr/bin/env bash
# tests/story/run.sh -- scripted Story mode runs (#559): the title's launch dialogs, the dock saves,
# a resume, and the Story game-over card's CONTINUE, through the real game binary.
#
# Cases (all run by default):
#   new      new.txt on a fresh launch folder: STORY starts a new story, dock 1 is launched (saved),
#            then the pause menu's RETREAT ends the attempt. Checks: story_dock1 written,
#            story_attempts=1, story_last_mode=story, session_start says
#            mode=story|attempt=1|resumed_from=0 and a story_saved row.
#   resume   resume.txt with dock2.ini as sss_settings.ini: CONTINUE lands in dock 2 with the saved
#            credits, level 3 is flown until the one ship dies, and the game-over card's CONTINUE
#            lands in dock 2 again. Checks: two dock 2 arrivals, story_attempts=3, story_deaths=1,
#            highscore unchanged, the sessions say attempt=2 and attempt=3 with resumed_from=2, the
#            first dock visit came in with the saved 777 credits.
#   shift    shift.txt with dock2.ini: a cantina shift at dock 2, a retreat before launching, then
#            CONTINUE. Checks: the resumed dock opens with the wages (777 + 75), one shift_end row in
#            all, story_shift2 written (#611).
# That Story never posts a score is unit-tested (death_telem_test, TELEM_ScoreSkip$): these binaries
# have no credentials, so no run here could post one.
#
# Usage (needs an X display, or xvfb-run when DISPLAY is unset; in the container:
#   tools/dev shell tests/story/run.sh [new|resume|shift]
# Env:
#   SSS_BIN         binary to test (default: builds/sss)
#   STORY_OUT       parent of the launch folders, wiped first (default: builds/story)
#   STORY_TIMEOUT   wall-clock limit per case in seconds (default: 300)
#
# The binary must be built without telemetry credentials (empty assets/.env).
set -uo pipefail

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
HERE="$REPO/tests/story"
BIN="${SSS_BIN:-$REPO/builds/sss}"
OUTROOT="${STORY_OUT:-$REPO/builds/story}"
TIME_LIMIT="${STORY_TIMEOUT:-300}"
CASES=(new resume shift)
[ $# -gt 0 ] && CASES=("$@")

fail() {
    echo "STORY RUN FAILED ($CASE): $*" >&2
    echo "  launch folder (sss_settings.ini, sss_telemetry.csv, milestones.log, game.out): $OUT" >&2
    exit 1
}

CASE=setup
[ -x "$BIN" ] || fail "no game binary at $BIN (build it first: tools/dev build)"
case "$BIN" in /*) ;; *) BIN="$(pwd)/$BIN" ;; esac
if [ -f "$REPO/assets/.env" ] && grep -Eq '^DB_URL=.+' "$REPO/assets/.env"; then
    fail "assets/.env sets DB_URL, so $BIN may send telemetry; rebuild with an empty assets/.env"
fi
XVFB=()
if [ -z "${DISPLAY:-}" ]; then
    command -v xvfb-run > /dev/null || fail "no DISPLAY and no xvfb-run"
    XVFB=(xvfb-run -a -s "-screen 0 1280x720x24")
fi

# setting <key>: its value in the launch folder's sss_settings.ini
setting() { tr -d "\r" < sss_settings.ini | sed -n "s/^$1=//p"; }
# rows <event>: that event's CSV rows
rows() { tr -d "\r" < sss_telemetry.csv | grep ",$1,"; }

run_case() {
    local script="$HERE/$CASE.txt" frames rc
    OUT="$OUTROOT/$CASE"
    frames="$(sed -n 's/^#! *frames:\{0,1\} *\([0-9][0-9]*\) *$/\1/p' "$script")"
    [ -n "$frames" ] || fail "no '#! frames N' line in $script"
    rm -rf "$OUT"
    mkdir -p "$OUT"
    cd "$OUT" || fail "can't enter $OUT"
    [ "$CASE" != new ] && cp "$HERE/dock2.ini" sss_settings.ini
    echo "=== story run ($CASE): input $script ==="
    local start=$SECONDS
    SSS_MILESTONE_LOG=milestones.log timeout "$TIME_LIMIT" "${XVFB[@]}" "$BIN" \
        --settings-dir . --input-script "$script" < /dev/null > game.out 2>&1
    rc=$?
    echo "game exited with $rc after $((SECONDS - start))s"
    tr -d "\r" < milestones.log 2> /dev/null | cut -c1-100 | sed 's/^/  /'
    [ "$rc" -eq 124 ] && fail "timed out after ${TIME_LIMIT}s"
    [ "$rc" -eq 0 ] || fail "the game exited with status $rc; see game.out"
    grep -q "Runtime error\|Continue?" game.out && fail "a runtime error in game.out"
    [ "$(tr -d "\r" < milestones.log | tail -1)" = "$frames EXIT" ] || fail "the game quit before --frames $frames"
    [ -s sss_settings.ini ] || fail "no sss_settings.ini written"
    [ -s sss_telemetry.csv ] || fail "no telemetry CSV written"
}

for CASE in "${CASES[@]}"; do
    case "$CASE" in
    new)
        run_case
        [ "$(tr -d "\r" < milestones.log | grep -c " GS_DOCK .* level1 DOCK")" = 1 ] || fail "dock 1 was not reached once"
        [ -n "$(setting story_dock1)" ] || fail "launching dock 1 saved no story_dock1"
        [ -z "$(setting story_dock2)" ] || fail "a dock never launched was saved: story_dock2=$(setting story_dock2)"
        [ "$(setting story_attempts)" = 1 ] || fail "story_attempts=$(setting story_attempts), expected 1"
        [ "$(setting story_last_mode)" = story ] || fail "story_last_mode=$(setting story_last_mode), expected story"
        [ "$(setting story_difficulty)" = normal ] || fail "story_difficulty=$(setting story_difficulty), expected normal"
        rows session_start | grep -q "|start=new|mode=story|attempt=1|resumed_from=0|tv=7" || fail "session_start does not say mode=story|attempt=1|resumed_from=0: $(rows session_start | head -1 | cut -c1-300)"
        rows story_saved | grep -q "chapter=1|" || fail "no story_saved row for dock 1"
        rows session_end | grep -q "exit=quit" || fail "the pause menu's retreat did not end the session as exit=quit"
        echo "STORY RUN PASSED (new): dock 1 saved ($(setting story_dock1)), attempt 1, last mode story"
        ;;
    resume)
        run_case
        docks=$(tr -d "\r" < milestones.log | grep -c " GS_DOCK .* level2 DOCK")
        [ "$docks" = 2 ] || fail "dock 2 was reached $docks times, expected 2 (resume, then the game-over card's CONTINUE)"
        tr -d "\r" < milestones.log | grep -q " GS_GAMEOVER" || fail "the run never reached the game-over card"
        tr -d "\r" < milestones.log | grep -q " level3 PLAY" || fail "level 3 was never flown"
        [ "$(setting story_attempts)" = 3 ] || fail "story_attempts=$(setting story_attempts), expected 3 (1 seeded + 2)"
        [ "$(setting story_deaths)" = 1 ] || fail "story_deaths=$(setting story_deaths), expected 1"
        [ "$(setting highscore)" = 4242 ] || fail "highscore=$(setting highscore): a Story run changed BEST"
        [ "$(setting story_dock2)" = "777,4000,$(setting story_dock2 | cut -d, -f3-)" ] || fail "dock 2's snapshot changed: $(setting story_dock2)"
        [ -z "$(setting story_dock3)" ] || fail "story_dock3 was saved, but dock 3 was never reached"
        rows session_start | grep -q "|mode=story|attempt=2|resumed_from=2|tv=7" || fail "no session_start with attempt=2|resumed_from=2"
        rows session_start | grep -q "|mode=story|attempt=3|resumed_from=2|tv=7" || fail "no session_start with attempt=3|resumed_from=2"
        rows dock_visit | head -1 | grep -q "credits_in=777|" || fail "the resumed dock did not open with the saved 777 credits: $(rows dock_visit | head -1 | cut -c1-200)"
        rows session_end | grep -q "exit=death" || fail "no session ended as exit=death"
        echo "STORY RUN PASSED (resume): dock 2 twice, attempts 3, deaths 1, highscore kept"
        ;;
    shift)
        run_case
        [ "$(setting story_shift2)" = 1,75 ] || fail "story_shift2=$(setting story_shift2), expected 1,75"
        [ "$(setting story_dock2 | cut -d, -f1)" = 852 ] || fail "dock 2 was not saved with 777 + 75 credits: $(setting story_dock2)"
        [ "$(rows shift_end | wc -l)" = 1 ] || fail "$(rows shift_end | wc -l) shift_end rows, expected 1"
        rows shift_end | grep -q "chapter=2|job=dishes|from=board|end=done|.*|gap=0|pay=75|credits=852" || fail "shift_end: $(rows shift_end | cut -c1-200)"
        [ "$(rows session_start | grep -c "|resumed_from=2|")" = 2 ] || fail "dock 2 was not resumed twice"
        rows dock_visit | head -1 | grep -q "credits_in=852|" || fail "the resumed dock did not open with the wages: $(rows dock_visit | head -1 | cut -c1-200)"
        [ "$(setting story_attempts)" = 3 ] || fail "story_attempts=$(setting story_attempts), expected 3 (1 seeded + 2)"
        echo "STORY RUN PASSED (shift): paid once, 852 credits at the resumed dock, no second shift"
        ;;
    *)
        fail "unknown case '$CASE' (new, resume or shift)"
        ;;
    esac
    cd "$REPO" || exit 1
done
