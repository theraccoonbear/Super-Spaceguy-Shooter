#!/usr/bin/env bash
# tools/container/in/critic.sh -- `tools/dev critic`, inside the critic image (#440).
#
# Usage (from the repo root, in the critic container): tools/container/in/critic.sh <command> [args]
#   fetch                 download and check the recognizer model (tools/voicecritic/fetch-model.sh)
#   recognize <wav>...    recognized ARPAbet phonemes per file, as JSON
#   gate [lines] [outdir] render the lines (default tools/voicecritic/gate-lines.txt) with
#                         builds/voicerender into outdir (default builds/voicecritic/gate), recognize
#                         them and print the phoneme error rate table
#   score <dir>           the same table for WAVs and a manifest.tsv already in dir
#   test                  typecheck and run the Vitest tests
# Installs tools/voicecritic/node_modules (npm ci) when it is missing or package-lock.json changed.
# The model lives under $VOICECRITIC_CACHE, which tools/dev mounts from the host.
set -euo pipefail

vc=tools/voicecritic
if [ ! -f "$vc/node_modules/.package-lock.json" ] || [ "$vc/package-lock.json" -nt "$vc/node_modules/.package-lock.json" ]; then
    # onnxruntime-node ships its CPU binaries; its postinstall would only fetch CUDA ones.
    (cd "$vc" && ONNXRUNTIME_NODE_INSTALL=skip npm ci --no-audit --no-fund)
fi

cmd="${1:-}"
[ $# -gt 0 ] && shift
case "$cmd" in
    fetch)
        bash "$vc/fetch-model.sh" ;;
    recognize)
        export VOICECRITIC_MODEL_DIR="$(bash "$vc/fetch-model.sh" --path)"
        node "$vc/src/recognize.ts" "$@" ;;
    gate)
        lines="${1:-$vc/gate-lines.txt}" out="${2:-builds/voicecritic/gate}"
        export VOICECRITIC_MODEL_DIR="$(bash "$vc/fetch-model.sh" --path)"
        if [ ! -x builds/voicerender ] || [ -n "$(find tools/voicerender.bas src assets/speech_dict.txt \
                assets/config/speech.ini assets/config/speech_formants.ini -type f -newer builds/voicerender -print -quit)" ]; then
            ./tools/buildqb tools/voicerender.bas > /dev/null
        fi
        builds/voicerender "$lines" "$out"
        node "$vc/src/gate.ts" "$out" ;;
    score)
        export VOICECRITIC_MODEL_DIR="$(bash "$vc/fetch-model.sh" --path)"
        node "$vc/src/gate.ts" "$@" ;;
    test)
        cd "$vc" && npm test ;;
    *)
        sed -n '4,11p' "$0" | sed 's/^# \{0,1\}//' >&2
        exit 1 ;;
esac
