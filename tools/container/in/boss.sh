#!/usr/bin/env bash
# tools/container/in/boss.sh -- `tools/dev boss`, inside the dev container (#432).
#
# Usage (from the repo root, in the container):
#   tools/container/in/boss.sh [--bosses N,N] [--profiles P,P] [--ai new,old] [--seeds N,N] [--mortal]
#                              [--frames N] [--jobs N] [--out DIR]
#
# Plays each boss fight (--scene bossN: 3 bastion, 5 hydra, 6 orbiter; default 3,5,6) with each
# --pilot-dev profile (default clean,average,sloppy), with the NEW boss behaviour and the OLD one
# (--boss-dev old), once per seed (default 1,2,3,4,5), headless and unthrottled at normal
# difficulty with --telem. The pilot holds fire throughout and aims at the boss on its profile's
# steering frames; clean and average dodge a charge's wind-up (PLAYER_PilotDodge%), sloppy never.
# By default the ship is --god, so every fight runs to the kill and the shield the boss took is
# counted in full; --mortal plays one ship (--ships 1) with no --god, so a fight can end in a death.
# Each run quits by itself after the fight (it gives up the run at the dock); --frames (default
# 9000) is the cap. It prints a markdown table from the boss_end rows of
# each run's sss_telemetry.csv: per boss, profile and behaviour the kills and deaths, the mean fight
# length (seconds at 60 fps), hits taken, shield lost, ships lost, the player's damaging hits and
# the charges (hit / dodged). Each run's launch folder is kept in DIR (default builds/boss).
set -euo pipefail

BOSSES=3,5,6
PROFILES=clean,average,sloppy
AIS=new,old
SEEDS=1,2,3,4,5
FRAMES=9000
JOBS="${QB64_TEST_JOBS:-3}"
OUT=builds/boss
MORTAL=0
while [ $# -gt 0 ]; do
    case "$1" in
        --bosses) BOSSES="${2:?--bosses needs a list}"; shift ;;
        --profiles) PROFILES="${2:?--profiles needs a list}"; shift ;;
        --ai) AIS="${2:?--ai needs a list}"; shift ;;
        --seeds) SEEDS="${2:?--seeds needs a list}"; shift ;;
        --frames) FRAMES="${2:?--frames needs a number}"; shift ;;
        --jobs) JOBS="${2:?--jobs needs a number}"; shift ;;
        --out) OUT="${2:?--out needs a folder}"; shift ;;
        --mortal) MORTAL=1 ;;
        -h | --help) sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Error: unknown option '$1' (see --help)" >&2; exit 1 ;;
    esac
    shift
done
for v in "$FRAMES" "$JOBS"; do
    [[ "$v" =~ ^[0-9]+$ ]] || { echo "Error: '$v' is not a whole number" >&2; exit 1; }
done

REPO="$(pwd)"
BIN="$REPO/builds/sss"
[ -x "$BIN" ] || { echo "Error: no $BIN (tools/dev build)" >&2; exit 1; }
# The runs keep telemetry on for the CSV, so refuse a binary that could send it (as the playthrough does).
if [ -f "$REPO/assets/.env" ] && grep -Eq '^DB_URL=.+' "$REPO/assets/.env"; then
    echo "Error: assets/.env sets DB_URL, so $BIN may send telemetry; rebuild with an empty assets/.env" >&2
    exit 1
fi
IFS=, read -r -a bosses <<< "$BOSSES"
IFS=, read -r -a profs <<< "$PROFILES"
IFS=, read -r -a ais <<< "$AIS"
IFS=, read -r -a seeds <<< "$SEEDS"
for b in "${bosses[@]}"; do
    case "$b" in 3 | 5 | 6) ;; *) echo "Error: boss '$b' is not 3, 5 or 6" >&2; exit 1 ;; esac
done
for p in "${profs[@]}"; do
    case "$p" in clean | average | sloppy) ;; *) echo "Error: profile '$p' is not clean, average or sloppy" >&2; exit 1 ;; esac
done
for a in "${ais[@]}"; do
    case "$a" in new | old) ;; *) echo "Error: behaviour '$a' is not new or old" >&2; exit 1 ;; esac
done
for s in "${seeds[@]}"; do
    [[ "$s" =~ ^[0-9]+$ ]] || { echo "Error: seed '$s' is not a whole number" >&2; exit 1; }
done
case "$OUT" in /*) ;; *) OUT="$REPO/$OUT" ;; esac
rm -rf "$OUT"
mkdir -p "$OUT"

# The pilot's script: fire held in flight; the rest of the run waits for --frames.
SCRIPT="$OUT/pilot.txt"
if [ "$MORTAL" = 1 ]; then ARGS="--telem --ships 1"; else ARGS="--god --telem"; fi
printf '# tools/dev boss: fire held, the --pilot-dev profile flies; after the fight it gives up the run and quits\n#! args %s\n@GS_PLAYING +0 * FIRE\n@GS_DOCK +2 ESC\n@GS_DOCK +8 Y\n@GS_CRAWL +60 FIRE ENTER\n@GS_TITLE +5 ESC\n@GS_TITLE +12 Q\n' "$ARGS" > "$SCRIPT"

# One run: <boss> <profile> <ai> <seed>. Its own launch folder; stdin closed; a wall-clock limit of its own.
run_one() {
    local b="$1" p="$2" a="$3" s="$4" dir="$OUT/$1-$2-$3-$4" rc=0 extra=""
    mkdir -p "$dir"
    cd "$dir"
    [ "$a" = old ] && extra="--boss-dev old"
    # shellcheck disable=SC2086
    timeout 1200 xvfb-run -a -s "-screen 0 1280x720x24" "$BIN" \
        --settings-dir . --input-script "$SCRIPT" --scene "boss$b" --pilot-dev "$p" $extra \
        --seed "$s" --frames "$FRAMES" < /dev/null > game.out 2>&1 || rc=$?
    echo "$rc" > rc.txt
    if [ "$rc" -ne 0 ] || grep -q -E 'Runtime error|Continue\?' game.out; then
        echo "  boss$b $p $a seed $s: FAILED (exit $rc), see $dir/game.out"
    else
        echo "  boss$b $p $a seed $s: $(grep -o 'result=[a-z]*' sss_telemetry.csv 2> /dev/null | head -1 || true)"
    fi
}
export -f run_one
export OUT REPO BIN FRAMES SCRIPT

echo "=== boss fights: bosses ${BOSSES}, pilots ${PROFILES}, behaviour ${AIS}, seeds ${SEEDS} ($ARGS, normal difficulty), $JOBS at a time ==="
for b in "${bosses[@]}"; do
    for p in "${profs[@]}"; do
        for a in "${ais[@]}"; do
            for s in "${seeds[@]}"; do
                echo "$b $p $a $s"
            done
        done
    done
done | xargs -P "$JOBS" -L 1 bash -c 'run_one "$0" "$1" "$2" "$3"'

failed=0
echo ""
echo "| Boss | Pilot | Behaviour | Runs | Kills | Deaths | Fight (s) | Hits taken | Shield lost | Ships lost | Hits landed | Charges (hit / dodged) |"
echo "|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|"
for b in "${bosses[@]}"; do
    for p in "${profs[@]}"; do
        for a in "${ais[@]}"; do
            for s in "${seeds[@]}"; do
                rc="$(cat "$OUT/$b-$p-$a-$s/rc.txt" 2> /dev/null || echo missing)"
                [ "$rc" = 0 ] || failed=1
                tr -d '\r' < "$OUT/$b-$p-$a-$s/sss_telemetry.csv" 2> /dev/null | awk -F, '$3 == "boss_end" { print $4 }' | head -1
            done | awk -v boss="$b" -v pilot="$p" -v ai="$a" '
                {
                    n = split($0, f, "|")
                    delete kv
                    for (i = 1; i <= n; i++) { split(f[i], x, "="); kv[x[1]] = x[2] }
                    runs++
                    if (kv["result"] == "kill") { kills++; kfr += kv["frames"] }
                    if (kv["result"] == "death") deaths++
                    hits += kv["hits_taken"]; shield += kv["shield_lost"]; ships += kv["ships_lost"]
                    landed += kv["hits_landed"]; ch += kv["charges"]; chh += kv["charge_hits"]; chd += kv["charges_dodged"]
                }
                END {
                    if (runs == 0) { printf "| %s | %s | %s | 0 | | | | | | | | |\n", boss, pilot, ai; exit }
                    secs = (kills > 0) ? sprintf("%.1f", kfr / kills / 60) : "-"
                    printf "| %s | %s | %s | %d | %d | %d | %s | %.1f | %.1f | %.1f | %.1f | %.1f (%.1f / %.1f) |\n", boss, pilot, ai, runs, kills, deaths, secs, hits / runs, shield / runs, ships / runs, landed / runs, ch / runs, chh / runs, chd / runs
                }'
        done
    done
done
echo ""
echo "Means per run; the fight length is over kills only. Runs kept in $OUT (sss_telemetry.csv, game.out per run)."
if [ "$failed" -ne 0 ]; then
    echo "Error: a run failed (above)" >&2
    exit 1
fi
