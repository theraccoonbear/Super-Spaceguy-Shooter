#!/usr/bin/env bash
# tests/telem_csv/run.sh -- the telemetry CSV of --scene runs (#548).
#
# Starts the game in each scene below with --telem and --frames, off screen, and checks the
# sss_telemetry.csv it leaves in its own launch folder:
#   1. the game exited cleanly (exit 0) when --frames ran out, within the time limit;
#   2. every row has a non-empty session column, and all of them share one id;
#   3. the first row is session_start, with a version, scene=<the scene> and start=scene, and the
#      second is system_info with the OS, build and machine fields (#550);
#   4. the last row is session_end with exit=frames, after the session's perf row (#550).
#   5. a playing1 run killed with SIGKILL mid-level keeps the rows of its mid-session flushes (#561;
#      TELEM_CSV_KILL=0 skips it).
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
    second="${rows[1]}"
    [ "$(cut -d, -f3 <<< "$second")" = system_info ] || fail "$scene: the second row is not system_info: ${second:0:120}"
    [[ "$first" == *"|version="?*"|build="* ]] || fail "$scene: session_start has no version: ${first:0:200}"
    for key in os bits container commit cc desk scr snd_rate pad fs; do
        [[ "|$(cut -d, -f4- <<< "$second")|" =~ \|$key=[A-Za-z0-9._-]+\| ]] || fail "$scene: system_info has no $key=<value>: ${second:0:300}"
    done
    # os= mirrors SYS_Clean$: letters, digits and . _ - only, 1 to 32 characters (BUILD_OS can name any target)
    [[ "$second" =~ ,system_info,os=[A-Za-z0-9._-]{1,32}\| ]] || fail "$scene: system_info os= is empty or not a cleaned name: ${second:0:120}"
    perf="${rows[-2]}"
    [[ "$perf" == *",perf,frames="* ]] || fail "$scene: the row before session_end is not perf: ${perf:0:120}"
    [ "$(cut -d, -f3 <<< "$first")" = session_start ] || fail "$scene: the first row is not session_start: ${first:0:120}"
    [[ "$first" == *"|scene=$scene|start=scene|"* ]] || fail "$scene: session_start does not say scene=$scene|start=scene: ${first:0:200}"
    [[ "$last" == *",session_end,exit=frames|"* ]] || fail "$scene: the last row is not session_end with exit=frames: ${last:0:120}"
    echo "  $scene: ${#rows[@]} rows, one session $(cut -d, -f2 <<< "$first"), session_start then system_info first, perf then session_end exit=frames last"
    echo "    $(cut -d, -f3- <<< "$second")"
    echo "    $(cut -d, -f3- <<< "$perf")"
done

# A run killed mid-level (#561): the mid-session flushes have already written the rows up to the
# last flush. playing1 runs flat out (an input script with no keys) and is killed with SIGKILL once
# the CSV has been written twice (the phase start, then a wave spawn or the periodic flush), so
# no exit path runs. The CSV must hold session_start first, one session id and no session_end.
if [ "${TELEM_CSV_KILL:-1}" != 0 ]; then
    dir="$OUT/killed"
    mkdir -p "$dir"
    cd "$dir" || fail "can't enter $dir"
    echo "# no keys: fly straight, flat out" > idle.txt
    KILL_FRAMES=900000
    timeout -s KILL "$TIME_LIMIT" "${XVFB[@]}" "$BIN" --settings-dir . --scene playing1 --telem --seed 1 \
        --input-script idle.txt --frames "$KILL_FRAMES" < /dev/null > game.out 2>&1 &
    runner=$!
    sizes=0 last_size=0 waited=0
    while [ "$waited" -lt $((TIME_LIMIT * 5)) ] && kill -0 "$runner" 2> /dev/null; do
        size=$(stat -c %s sss_telemetry.csv 2> /dev/null || echo 0)
        if [ "$size" -gt "$last_size" ]; then sizes=$((sizes + 1)); last_size=$size; fi
        [ "$sizes" -ge 2 ] && break
        sleep 0.2
        waited=$((waited + 1))
    done
    # the game itself only (not timeout or xvfb-run), so xvfb-run still tears its X server down
    pkill -KILL -f -- "^$BIN --settings-dir [.] --scene playing1 .*--frames $KILL_FRAMES" 2> /dev/null
    wait "$runner" 2> /dev/null
    if grep -q -E 'Runtime error|Continue\?' game.out; then fail "killed: runtime error, see $dir/game.out"; fi
    [ "$sizes" -ge 2 ] || fail "killed: the CSV was written $sizes time(s) before the kill, expected 2 (phase start, then a mid-session flush)"
    mapfile -t rows < <(tr -d '\r' < sss_telemetry.csv | tail -n +2)
    [ ${#rows[@]} -ge 2 ] || fail "killed: ${#rows[@]} rows"
    ids=$(printf '%s\n' "${rows[@]}" | cut -d, -f2 | sort -u | wc -l)
    [ "$ids" -eq 1 ] || fail "killed: $ids session ids, expected 1"
    [ "$(cut -d, -f3 <<< "${rows[0]}")" = session_start ] || fail "killed: the first row is not session_start: ${rows[0]:0:120}"
    if printf '%s\n' "${rows[@]}" | cut -d, -f3 | grep -qx session_end; then fail "killed: a session_end row, but the run was killed"; fi
    echo "  killed: ${#rows[@]} rows kept from $sizes mid-session flushes, one session, no session_end"
    echo "    events: $(printf '%s\n' "${rows[@]}" | cut -d, -f3 | sort | uniq -c | tr -s ' ' | tr '\n' ',')"
fi
echo "TELEMETRY CSV CHECK PASSED: ${SCENES[*]}"
