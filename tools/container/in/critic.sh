#!/usr/bin/env bash
# tools/container/in/critic.sh -- `tools/dev critic`, inside the critic image (#440).
#
# Usage (from the repo root, in the critic container): tools/container/in/critic.sh <command> [args]
#   fetch                 download and check the recognizer model (tools/voicecritic/fetch-model.sh)
#   recognize <wav>...    recognized ARPAbet phonemes per file, as JSON
#   gate [lines] [outdir] render the lines (default tools/voicecritic/gate-lines.txt) with
#                         builds/voicerender into outdir (default builds/voicecritic/gate), recognize
#                         them and print the phoneme error rate table
#   score <dir> [--brief] the same table for WAVs and a manifest.tsv already in dir, plus every
#                         reference voice in <dir>/ref/ and human recording in tools/voicecritic/refs/human/
#   render <lines> <outdir> [voicerender options]   build tools/voicerender.bas if stale and render
#   refs <dir> [voice,...]  reference voices (ffmpeg flite) for the lines of a rendered set
#   corpus                write tools/voicecritic/corpus/ (train, holdout, phoneme set) from the game text
#   baseline [voices]     render the corpus sets into builds/voicecritic/<set>, their references, and score each
#   tune [options]        search speech_formants.ini (and the prosody knobs) for a clearer voice, in
#                         resumable chunks (--run NAME, --max-minutes M; see tools/voicecritic/src/tune.ts);
#                         writes builds/voicecritic/tune/<run>/, never assets/
#   eval <outdir> [--refs] [voicerender options]   render train, holdout and phonemes with --timings into
#                         outdir/<set> (--refs: the rms reference too), then diagnose outdir (#447)
#   diagnose <dir>        errors by class, neighbour and posteriors for the sets in dir: dir/diagnosis.md, summary.json
#   compare <base> <dir>... [--phones P,Q]   pooled and per-class PER of evaluated configurations against base
#   test                  typecheck and run the Vitest tests
# Installs tools/voicecritic/node_modules (npm ci) when it is missing or package-lock.json changed.
# The model lives under $VOICECRITIC_CACHE, which tools/dev mounts from the host.
set -euo pipefail

vc=tools/voicecritic
if [ ! -f "$vc/node_modules/.package-lock.json" ] || [ "$vc/package-lock.json" -nt "$vc/node_modules/.package-lock.json" ]; then
    # onnxruntime-node ships its CPU binaries; its postinstall would only fetch CUDA ones.
    (cd "$vc" && ONNXRUNTIME_NODE_INSTALL=skip npm ci --no-audit --no-fund)
fi


build_voicerender() {
    if [ ! -x builds/voicerender ] || [ -n "$(find tools/voicerender.bas src assets/speech_dict.txt \
            assets/config/speech.ini assets/config/speech_formants.ini -type f -newer builds/voicerender -print -quit)" ]; then
        ./tools/buildqb tools/voicerender.bas > /dev/null
    fi
}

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
        build_voicerender
        builds/voicerender "$lines" "$out"
        node "$vc/src/gate.ts" "$out" ;;
    score)
        export VOICECRITIC_MODEL_DIR="$(bash "$vc/fetch-model.sh" --path)"
        node "$vc/src/gate.ts" "$@" ;;
    render)
        [ $# -ge 2 ] || { echo "usage: critic render <lines> <outdir> [--formants <ini>] [--prosody <ini>]" >&2; exit 1; }
        build_voicerender
        lines="$1" out="$2"; shift 2
        builds/voicerender "$@" "$lines" "$out" ;;
    refs)
        node "$vc/src/reference.ts" "$@" ;;
    corpus)
        node "$vc/src/make-corpus.ts" ;;
    baseline)
        export VOICECRITIC_MODEL_DIR="$(bash "$vc/fetch-model.sh" --path)"
        build_voicerender
        for set in train holdout phonemes; do
            rm -rf "builds/voicecritic/$set"
            builds/voicerender "$vc/corpus/$set.txt" "builds/voicecritic/$set" > /dev/null
            node "$vc/src/reference.ts" "builds/voicecritic/$set" "${1:-}" > /dev/null
            echo "=== $set ==="
            node "$vc/src/gate.ts" "builds/voicecritic/$set" --brief
        done ;;
    tune)
        export VOICECRITIC_MODEL_DIR="$(bash "$vc/fetch-model.sh" --path)"
        build_voicerender
        node "$vc/src/tune.ts" "$@" ;;
    eval)
        [ $# -ge 1 ] || { echo "usage: critic eval <outdir> [--refs] [voicerender options]" >&2; exit 1; }
        out="$1"; shift
        refs=0
        if [ "${1:-}" = --refs ]; then refs=1; shift; fi
        export VOICECRITIC_MODEL_DIR="$(bash "$vc/fetch-model.sh" --path)"
        build_voicerender
        for set in train holdout phonemes; do
            rm -rf "$out/$set"
            builds/voicerender --timings "$@" "$vc/corpus/$set.txt" "$out/$set" > /dev/null
            if [ "$refs" = 1 ]; then node "$vc/src/reference.ts" "$out/$set" > /dev/null; fi
        done
        node "$vc/src/diagnose.ts" "$out" ;;
    diagnose)
        export VOICECRITIC_MODEL_DIR="$(bash "$vc/fetch-model.sh" --path)"
        node "$vc/src/diagnose.ts" "$@" ;;
    compare)
        node "$vc/src/compare.ts" "$@" ;;
    test)
        cd "$vc" && npm test ;;
    *)
        sed -n '4,23p' "$0" | sed 's/^# \{0,1\}//' >&2
        exit 1 ;;
esac
