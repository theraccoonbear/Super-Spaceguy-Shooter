#!/usr/bin/env bash
# Pre-builds QB64-PE's runtime objects in the dev image (#442). Run by the Containerfile, once,
# after the QB64-PE install: compiles every warm-up program here with the QB64-PE in $1, so
# the objects land in its internal/c, then deletes the binaries.
#
# A compile builds the libqb_make_<deps>.o variant for its dependency set (one bit each:
# GL, image codecs, $CONSOLE:ONLY, sockets/HTTP, printer, icon, _SCREENIMAGE, device input)
# plus the parts/ objects that set needs: the miniaudio stack, the image codecs, the game
# controller objects, the console-only, HTTP and font stubs. Each program here covers one
# variant the game, a test or a CI-compiled tool uses (the libqb name is in its header).
# A new dependency combination in the repo means a new program here, or every tools/dev
# container builds that variant from scratch again.
#
# The programs are compiled, never run, so they do not include src/sys/failfast.bi: the
# image build sees only tools/container, and the handler adds no dependencies.
set -euo pipefail

QB64_DIR="${1:?usage: build.sh <qb64pe dir>}"
WARM="$(cd "$(dirname "$0")" && pwd)"
OUT="$(mktemp -d)"
STAMP="$OUT/stamp"
touch "$STAMP"
had_settings=0
[ -d "$QB64_DIR/settings" ] && had_settings=1
cp -a "$QB64_DIR/internal/temp" "$OUT/temp"

for src in "$WARM"/*.bas; do
    name="$(basename "$src" .bas)"
    echo ">>> warm-up: $name"
    if ! "$QB64_DIR/qb64pe" -x "$src" -o "$OUT/$name" > "$OUT/$name.log" 2>&1 || [ ! -x "$OUT/$name" ]; then
        cat "$OUT/$name.log"
        echo "Error: warm-up program $name did not compile" >&2
        exit 1
    fi
done

# tools/dev runs as the host user, and every compile writes into internal/c
find "$QB64_DIR" -newer "$STAMP" -exec chmod a+rwX {} +
# Leave internal/temp and settings as setup_lnx.sh left them: root-owned helper scripts the
# warm-up compiles leave in internal/temp make every later compile print chmod errors, and
# qb64pe writes its settings on first use
rm -rf "$QB64_DIR/internal/temp"
cp -a "$OUT/temp" "$QB64_DIR/internal/temp"
[ "$had_settings" = 1 ] || rm -rf "$QB64_DIR/settings"
rm -rf "$OUT"
