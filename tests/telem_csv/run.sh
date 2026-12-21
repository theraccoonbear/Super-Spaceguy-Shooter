#!/usr/bin/env bash
# tests/telem_csv/run.sh -- the telemetry CSV of --scene runs (#548).
#
# Starts the game in each scene below with --telem and --frames, off screen, and checks the
# sss_telemetry.csv it leaves in its own launch folder:
#   1. the game exited cleanly (exit 0) when --frames ran out, within the time limit;
#   2. every row has a non-empty session column, and all of them share one id;
#   3. the first row is session_start, with scene=<the scene> and start=scene;
#   4. the last row is session_end with exit=frames.
#
# Usage (needs an X display, or xvfb-run when DISPLAY is unset; in the container:
#   tools/dev shell tests/telem_csv/run.sh [scene ...]     (default: boss3 dock2 playing1)
# Env:
#   SSS_BIN             binary to test (default: builds/sss)
#   TELEM_CSV_OUT       parent of the launch folders, wiped first (default: builds/telem_csv)
#   TELEM_CSV_FRAMES    frames per run (default: 600)
#   TELEM_CSV_TIMEOUT   wall-clock limit per run in seconds (default: 120)
#
# The binary must be built without telemetry credentials (empty assets/.env).
set -uo pipefail

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
BIN="${SSS_BIN:-$REPO/builds/sss}"
OUT="${TELEM_CSV_OUT:-$REPO/builds/telem_csv}"
FRAMES="${TELEM_CSV_FRAMES:-600}"
TIME_LIMIT="${TELEM_CSV_TIMEOUT:-120}"
SCENES=("$@")
[ ${#SCENES[@]} -gt 0 ] || SCENES=(boss3 dock2 playing1)

fail() {
    echo "TELEMETRY CSV CHECK FAILED: $*" >&2
    exit 1
}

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

rm -rf "$OUT"
for scene in "${SCENES[@]}"; do
    dir="$OUT/$scene"
    mkdir -p "$dir"
    cd "$dir" || fail "can't enter $dir"
    timeout "$TIME_LIMIT" "${XVFB[@]}" "$BIN" --settings-dir . --scene "$scene" --telem --seed 1 \
        --frames "$FRAMES" < /dev/null > game.out 2>&1
    rc=$?
    if grep -q -E 'Runtime error|Continue\?' game.out; then fail "$scene: runtime error, see $dir/game.out"; fi
    [ "$rc" -ne 124 ] || fail "$scene: timed out after ${TIME_LIMIT}s, see $dir/game.out"
    [ "$rc" -eq 0 ] || fail "$scene: the game exited with status $rc, see $dir/game.out"
    [ -s sss_telemetry.csv ] || fail "$scene: no sss_telemetry.csv written"

    mapfile -t rows < <(tr -d '\r' < sss_telemetry.csv | tail -n +2)
    [ ${#rows[@]} -ge 2 ] || fail "$scene: ${#rows[@]} rows, expected at least session_start and session_end"
    blank=$(printf '%s\n' "${rows[@]}" | awk -F, '$2 == ""' | wc -l)
    [ "$blank" -eq 0 ] || fail "$scene: $blank rows with an empty session, e.g. $(printf '%s\n' "${rows[@]}" | awk -F, '$2 == ""' | head -1 | cut -c1-120)"
    ids=$(printf '%s\n' "${rows[@]}" | cut -d, -f2 | sort -u | wc -l)
    [ "$ids" -eq 1 ] || fail "$scene: $ids session ids in one run, expected 1"
    first="${rows[0]}"
    last="${rows[-1]}"
    [ "$(cut -d, -f3 <<< "$first")" = session_start ] || fail "$scene: the first row is not session_start: ${first:0:120}"
    [[ "$first" == *"|scene=$scene|start=scene|"* ]] || fail "$scene: session_start does not say scene=$scene|start=scene: ${first:0:200}"
    [[ "$last" == *",session_end,exit=frames|"* ]] || fail "$scene: the last row is not session_end with exit=frames: ${last:0:120}"
    echo "  $scene: ${#rows[@]} rows, one session $(cut -d, -f2 <<< "$first"), session_start first, session_end exit=frames last"
done
echo "TELEMETRY CSV CHECK PASSED: ${SCENES[*]}"
