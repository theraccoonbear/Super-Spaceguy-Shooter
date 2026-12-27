#!/usr/bin/env bash
# tests/camcheck/run.sh -- seeded, scripted camera runs checked against limits (#541).
#
# Plays each script in tests/camcheck/*.txt (or the ones named) off screen with the milestone
# log on, each in its own launch folder under builds/camcheck/, then hands their logs (and any
# --log given, e.g. the playthrough's) to tests/camcheck/check.sh, which prints the CAM lines as
# a table and fails on any number over tests/camcheck/limits.txt.
#
# Usage (needs an X display, or xvfb-run when DISPLAY is unset; in the container:
#   tools/dev shell tests/camcheck/run.sh [--report] [--log FILE ...] [script ...]
# Env:
#   SSS_BIN            binary to test (default: builds/sss)
#   CAMCHECK_OUT       parent of the launch folders, wiped first (default: builds/camcheck)
#   CAMCHECK_TIMEOUT   wall-clock limit per run in seconds (default: 300)
set -uo pipefail

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
HERE="$REPO/tests/camcheck"
BIN="${SSS_BIN:-$REPO/builds/sss}"
OUT="${CAMCHECK_OUT:-$REPO/builds/camcheck}"
TIME_LIMIT="${CAMCHECK_TIMEOUT:-300}"
CHECK_ARGS=()
SCRIPTS=()
EXTRA=()
while [ $# -gt 0 ]; do
    case "$1" in
        --report) CHECK_ARGS+=(--report) ;;
        --log) shift; EXTRA+=("$1") ;;
        *) SCRIPTS+=("$1") ;;
    esac
    shift
done
if [ ${#SCRIPTS[@]} -eq 0 ]; then
    for s in "$HERE"/*.txt; do [ "$(basename "$s")" = limits.txt ] || SCRIPTS+=("$s"); done
fi

fail() {
    echo "CAMERA RUN FAILED: $*" >&2
    exit 1
}

[ -x "$BIN" ] || fail "no game binary at $BIN (build it first: tools/dev build)"
case "$BIN" in /*) ;; *) BIN="$(pwd)/$BIN" ;; esac
case "$OUT" in /*) ;; *) OUT="$(pwd)/$OUT" ;; esac
XVFB=()
if [ -z "${DISPLAY:-}" ]; then
    command -v xvfb-run > /dev/null || fail "no DISPLAY and no xvfb-run"
    XVFB=(xvfb-run -a -s "-screen 0 1280x720x24")
fi

rm -rf "$OUT"
LOGS=()
for s in "${SCRIPTS[@]}"; do
    case "$s" in /*) ;; */*) s="$REPO/$s" ;; *) s="$HERE/$s" ;; esac
    [ -f "$s" ] || [ -f "$s.txt" ] || fail "no script $s"
    [ -f "$s" ] || s="$s.txt"
    name="$(basename "$s" .txt)"
    dir="$OUT/$name"
    mkdir -p "$dir"
    cd "$dir" || fail "can't enter $dir"
    SSS_MILESTONE_LOG=milestones.log timeout "$TIME_LIMIT" "${XVFB[@]}" "$BIN" --settings-dir . --input-script "$s" \
        < /dev/null > game.out 2>&1
    rc=$?
    if grep -q -E 'Runtime error|Continue\?' game.out; then fail "$name: runtime error, see $dir/game.out"; fi
    [ "$rc" -ne 124 ] || fail "$name: timed out after ${TIME_LIMIT}s, see $dir/game.out"
    [ "$rc" -eq 0 ] || fail "$name: the game exited with status $rc, see $dir/game.out"
    LOGS+=("$dir/milestones.log")
done
cd "$REPO" || exit 1
"$HERE/check.sh" "${CHECK_ARGS[@]}" "${LOGS[@]}" "${EXTRA[@]}"
