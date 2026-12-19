#!/usr/bin/env bash
# tools/container/in/fuel.sh -- `tools/dev fuel`, inside the dev container (#539).
#
# Usage (from the repo root, in the container):
#   tools/container/in/fuel.sh [--profiles P,P,...] [--levels N,N,...] [--seed N] [--frames N] [--jobs N] [--out DIR]
#
# Plays each level (--scene playingN: the leg from its first PLAY to the planet arrival) with each
# scripted pilot profile, tests/fuel/<profile>.txt (default clean,average,sloppy), on an off-screen
# X server with frame pacing off, at normal difficulty with --god --telem (no --nerf) and a fixed
# seed (default 1). Each run quits by itself after the arrival; --frames (default 80000) is the cap.
# It prints a markdown table per profile from the milestone log's FUEL lines: per level and phase
# the fuel burnt, the frames (and seconds at 60 fps), the share of them manoeuvring (steering in
# the slingshot), the kills and the wormhole loops; then per level the leg's total, the dock's
# quote for it and the quote's margin over the burn (the stage_clear row). Each run's launch
# folder (milestones.log, sss_telemetry.csv, game.out) is kept in DIR (default builds/fuel).
#
# Combat phases end on a kill count, so their length here is the script's kill rate, not a
# person's: read the combat rows as fuel per second of combat, not as a combat's length.
set -euo pipefail

PROFILES=clean,average,sloppy
LEVELS=1,2,3,4,5,6
SEED=1
FRAMES=80000
JOBS="${QB64_TEST_JOBS:-3}"
OUT=builds/fuel
while [ $# -gt 0 ]; do
    case "$1" in
        --profiles) PROFILES="${2:?--profiles needs a list}" ;;
        --levels) LEVELS="${2:?--levels needs a list}" ;;
        --seed) SEED="${2:?--seed needs a number}" ;;
        --frames) FRAMES="${2:?--frames needs a number}" ;;
        --jobs) JOBS="${2:?--jobs needs a number}" ;;
        --out) OUT="${2:?--out needs a folder}" ;;
        -h | --help) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Error: unknown option '$1' (see --help)" >&2; exit 1 ;;
    esac
    shift 2
done
for v in "$SEED" "$FRAMES" "$JOBS"; do
    [[ "$v" =~ ^[0-9]+$ ]] || { echo "Error: '$v' is not a whole number" >&2; exit 1; }
done

REPO="$(pwd)"
BIN="$REPO/builds/sss"
[ -x "$BIN" ] || { echo "Error: no $BIN (tools/dev build)" >&2; exit 1; }
IFS=, read -r -a profs <<< "$PROFILES"
IFS=, read -r -a levels <<< "$LEVELS"
for p in "${profs[@]}"; do
    [ -f "$REPO/tests/fuel/$p.txt" ] || { echo "Error: no profile tests/fuel/$p.txt" >&2; exit 1; }
done
for l in "${levels[@]}"; do
    [[ "$l" =~ ^[1-9]$ ]] || { echo "Error: level '$l' is not 1-9" >&2; exit 1; }
done
case "$OUT" in /*) ;; *) OUT="$REPO/$OUT" ;; esac
rm -rf "$OUT"
mkdir -p "$OUT"

# One run: <profile> <level>. Its own launch folder; stdin closed; a wall-clock limit of its own.
run_one() {
    local p="$1" l="$2" dir="$OUT/$1-$2" rc=0
    mkdir -p "$dir"
    cd "$dir"
    SSS_MILESTONE_LOG=milestones.log timeout 2400 xvfb-run -a -s "-screen 0 1280x720x24" "$BIN" \
        --settings-dir . --input-script "$REPO/tests/fuel/$p.txt" --scene "playing$l" \
        --seed "$SEED" --frames "$FRAMES" < /dev/null > game.out 2>&1 || rc=$?
    echo "$rc" > rc.txt
    if [ "$rc" -ne 0 ] || grep -q -E 'Runtime error|Continue\?' game.out; then
        echo "  $p level $l: FAILED (exit $rc), see $dir/game.out"
    else
        echo "  $p level $l: done ($(grep -c ' FUEL ' milestones.log 2> /dev/null || true) phases)"
    fi
}
export -f run_one
export OUT REPO BIN SEED FRAMES

echo "=== fuel profiles: ${PROFILES} on levels ${LEVELS} (seed $SEED, --god --telem, normal difficulty), $JOBS at a time ==="
for p in "${profs[@]}"; do
    for l in "${levels[@]}"; do
        echo "$p $l"
    done
done | xargs -P "$JOBS" -L 1 bash -c 'run_one "$0" "$1"'

failed=0
for p in "${profs[@]}"; do
    for l in "${levels[@]}"; do
        rc="$(cat "$OUT/$p-$l/rc.txt" 2> /dev/null || echo missing)"
        [ "$rc" = 0 ] || failed=1
    done
done

for p in "${profs[@]}"; do
    echo ""
    echo "### Profile: $p"
    echo ""
    echo "| Level | Phase | Fuel | Frames | Seconds | Fuel/s | Manoeuvring | Kills | Loops |"
    echo "|---|---|---:|---:|---:|---:|---:|---:|---:|"
    for l in "${levels[@]}"; do
        tr -d '\r' < "$OUT/$p-$l/milestones.log" 2> /dev/null | awk -v want="$l" '
            $2 == "FUEL" {
                delete kv
                for (i = 3; i <= NF; i++) { split($i, a, "="); kv[a[1]] = a[2] }
                if (kv["chapter"] != want) next
                secs = kv["frames"] / 60
                rate = (kv["frames"] > 0) ? kv["used"] / secs : 0
                pct = (kv["frames"] > 0) ? 100 * kv["boost"] / kv["frames"] : 0
                loops = ("loops" in kv) ? kv["loops"] : "-"
                printf "| %s | %s | %s | %d | %.1f | %.3f | %.0f%% | %d | %s |\n", want, kv["phase"], kv["used"], kv["frames"], secs, rate, pct, kv["kills"], loops
            }'
    done
    echo ""
    echo "| Level | Leg fuel (stage_clear) | Dock quote | Quote / burn |"
    echo "|---|---:|---:|---:|"
    for l in "${levels[@]}"; do
        tr -d '\r' < "$OUT/$p-$l/sss_telemetry.csv" 2> /dev/null | awk -F, -v want="$l" '
            $3 == "stage_clear" {
                n = split($4, f, "|")
                delete kv
                for (i = 1; i <= n; i++) { split(f[i], a, "="); kv[a[1]] = a[2] }
                if (kv["chapter"] != want) next
                ratio = (kv["fuel_used"] > 0) ? kv["quote"] / kv["fuel_used"] : 0
                printf "| %s | %s | %s | %.2f |\n", want, kv["fuel_used"], kv["quote"], ratio
                found = 1
            }
            END { if (!found) printf "| %s | (no arrival) | | |\n", want }'
    done
done
echo ""
echo "Runs kept in $OUT (milestones.log, sss_telemetry.csv, game.out per run)."
if [ "$failed" -ne 0 ]; then
    echo "Error: a run failed (above)" >&2
    exit 1
fi
