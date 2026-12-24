#!/usr/bin/env bash
# Fails if the QBooster ref pinned in a workflow's `uses:` line differs from
# tools/qbooster.ref (the one place the pin is bumped; #532 shares it).
#
#   check_qbooster_pin.sh [REF_FILE] [WORKFLOW_FILE]
#
# Defaults: tools/qbooster.ref, .github/workflows/browser-preview.yml
set -euo pipefail

ref_file="${1:-tools/qbooster.ref}"
workflow="${2:-.github/workflows/browser-preview.yml}"

pin="$(tr -d '[:space:]' < "$ref_file")"
if ! printf '%s' "$pin" | grep -Eq '^[0-9a-f]{40}$'; then
  echo "$ref_file must hold one full 40-character commit SHA, got: $pin" >&2
  exit 1
fi

uses="$(grep -E '^[[:space:]]*uses:[[:space:]]*theraccoonbear/QBooster/' "$workflow" || true)"
if [ -z "$uses" ]; then
  echo "No theraccoonbear/QBooster 'uses:' line in $workflow" >&2
  exit 1
fi

status=0
while IFS= read -r line; do
  used="${line##*@}"
  used="$(printf '%s' "$used" | awk '{print $1}')"
  if [ "$used" != "$pin" ]; then
    echo "Pin mismatch in $workflow: uses @$used, $ref_file has $pin" >&2
    status=1
  fi
done <<< "$uses"

[ "$status" -eq 0 ] && echo "QBooster pin $pin matches $workflow"
exit "$status"
