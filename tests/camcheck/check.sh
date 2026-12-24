#!/usr/bin/env bash
# tests/camcheck/check.sh -- the camera's numbers from a milestone log, against limits (#541).
#
# Reads the CAM lines a run writes to its SSS_MILESTONE_LOG file (one per camera phase, see
# src/3d/cammetric.bas), prints them as a markdown table, then checks each against
# tests/camcheck/limits.txt and fails naming every phase and number over its limit.
#
# Usage:
#   tests/camcheck/check.sh [--report] [--limits FILE] LOG [LOG ...]
#     --report   print the table and the overs, but always exit 0
#     --limits   another limits file (default tests/camcheck/limits.txt)
# Exit: 0 all within limits (or --report), 1 a number over its limit, 2 bad usage or no CAM lines.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
LIMITS="$HERE/limits.txt"
REPORT=0
LOGS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --report) REPORT=1 ;;
        --limits) shift; LIMITS="${1:-}" ;;
        -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) LOGS+=("$1") ;;
    esac
    shift
done
[ ${#LOGS[@]} -gt 0 ] || { echo "camcheck: no milestone log given" >&2; exit 2; }
[ -f "$LIMITS" ] || { echo "camcheck: no limits file $LIMITS" >&2; exit 2; }

lines=$(for f in "${LOGS[@]}"; do [ -f "$f" ] || { echo "camcheck: no log $f" >&2; exit 2; }; tr -d '\r' < "$f" | awk -v src="$(basename "$(dirname "$f")")/$(basename "$f")" '$2 == "CAM" { print src, $0 }'; done) || exit 2
[ -n "$lines" ] || { echo "camcheck: no CAM lines in ${LOGS[*]} (built with the milestone log, SSS_MILESTONE_LOG set?)" >&2; exit 2; }

printf '%s\n' "$lines" | awk -v limits="$LIMITS" -v report="$REPORT" '
    BEGIN {

        while ((getline l < limits) > 0) {
            sub(/#.*/, "", l); n = split(l, f, /[ \t]+/)
            if (f[1] == "") { for (i = 1; i < n; i++) f[i] = f[i + 1]; n-- }
            if (n < 3) continue
            lim[f[1], f[2]] = f[3] + 0; keys[f[2]] = 1
        }
        print "| Log | Frame | Phase | Level | Frames | yaw max | yaw p95 | pitch max | roll max | jump deg | jump pos | jump px | hand deg | hand pos | hand px | off max | off p95 | wrong way | wrong side | sky px | sky pop |"
        print "|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|"
        over = 0
    }
    {
        delete kv
        src = $1; frame = $2
        for (i = 4; i <= NF; i++) { split($i, a, "="); kv[a[1]] = a[2] }
        printf "| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |\n", src, frame, kv["phase"], kv["level"], kv["frames"], kv["yaw_max"], kv["yaw_p95"], kv["pitch_max"], kv["roll_max"], kv["jump_deg"], kv["jump_pos"], kv["jump_px"], kv["hand_deg"], kv["hand_pos"], kv["hand_px"], kv["off_max"], kv["off_p95"], kv["wrong_way"], kv["wrong_side"], kv["sky_px"], kv["sky_pop"]
        for (k in keys) {
            if (!(k in kv)) continue
            if ((kv["phase"], k) in lim) m = lim[kv["phase"], k]
            else if (("*", k) in lim) m = lim["*", k]
            else continue
            if (kv[k] + 0 > m) { over++; msg[over] = sprintf("%s frame %s: %s level %s %s=%s over %s", src, frame, kv["phase"], kv["level"], k, kv[k], m) }
        }
    }
    END {
        print ""
        if (over == 0) { print "CAMERA CHECK PASSED: every CAM line within " limits; exit 0 }
        for (i = 1; i <= over; i++) print "OVER  " msg[i]
        if (report) { print "CAMERA CHECK (report only): " over " over"; exit 0 }
        print "CAMERA CHECK FAILED: " over " over"; exit 1
    }'
