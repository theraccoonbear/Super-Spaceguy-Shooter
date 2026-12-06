#!/usr/bin/env bash
# fetch-model.sh -- download the voice critic's phoneme recognizer into $VOICECRITIC_CACHE (#440)
# and check its sha256. Pinned to one Hugging Face revision; never committed to the repo.
#
# Model: asingingbird/buddy-pronunciation-onnx en/v1 (Apache-2.0), an int8 ONNX export of
# nrshoudi/speech_ocean_wav2vec_mdd (wav2vec2 XLSR-53 CTC, ARPAbet with stress digits).
#
# Usage: fetch-model.sh           download what is missing, check every file, print progress
#        fetch-model.sh --path    the same, quietly, then print the model directory
set -euo pipefail

REPO_ID=asingingbird/buddy-pronunciation-onnx
REV=bbc37113ff91fdda6b2b1a79f44fbb78bdc4c588
FILES=(
    "en/v1/model.int8.onnx 616794bd723a99e00ed9d1ce5360e7fad9bf66a539ff2d843d4a58c0e5125e70"
    "en/v1/vocab.json f5481b0a50d50e024233be364e5518270ccc5447dea9e0fd01525f0478cab458"
)

cache="${VOICECRITIC_CACHE:?VOICECRITIC_CACHE is not set (tools/dev critic sets it)}"
root="$cache/buddy-pronunciation-onnx/$REV"
quiet=0
[ "${1:-}" = --path ] && quiet=1
say() { [ "$quiet" = 1 ] || echo "$@"; }

for entry in "${FILES[@]}"; do
    file="${entry%% *}" sum="${entry##* }" dest="$root/${entry%% *}"
    mkdir -p "$(dirname "$dest")"
    if [ ! -f "$dest" ]; then
        echo ">>> downloading $REPO_ID@${REV:0:12} $file" >&2
        curl -fSL --retry 3 --max-time 1800 -o "$dest.part" \
            "https://huggingface.co/$REPO_ID/resolve/$REV/$file" >&2
        mv "$dest.part" "$dest"
    fi
    # A checked file gets a stamp, so the 357 MB model is hashed once, not on every run.
    if [ ! -f "$dest.sha256-ok" ] || [ "$dest" -nt "$dest.sha256-ok" ]; then
        if ! echo "$sum  $dest" | sha256sum -c --quiet -; then
            rm -f "$dest" "$dest.sha256-ok"
            echo "Error: $file does not match its pinned sha256; deleted it" >&2
            exit 1
        fi
        touch "$dest.sha256-ok"
    fi
    say "ok: $file"
done
if [ "$quiet" = 1 ]; then echo "$root/en/v1"; fi
