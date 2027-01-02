#!/usr/bin/env bash
# Build and run the QB64-PE headless test suite, several tests at once.
# Expects QB64_BIN_DIR to point at an already-installed QB64-PE tree
# (same convention as qb64build.sh). Runs on Linux, macOS, and Windows
# (via Git Bash, as GitHub Actions' windows-latest runner provides).
#
#   QB64_TEST_JOBS=N   parallel workers (default: half the logical CPUs, at least 2 --
#                      compiles are CPU-bound and hyperthreads mostly just contend)
#   QB64_TEST_RUN_TIMEOUT=S  wall-clock limit per test run, seconds (default 600; needs `timeout`, absent on macOS)
#   QB64_TEST_SHARD=I/N  run only shard I of N (1-based): every Nth test and tool,
#                      http_queue_test in shard 1. CI runs two shards per platform (#341, #635).
#
# Usage: qb64test.sh [--tools] [name-pattern ...]
#   With no arguments the whole suite runs: every test, the dev tools (compile only) and
#   http_queue_test. Name patterns are shell globs (quote them) that pick a subset:
#   tests by their tests/list.txt name, tools by base name or path (musictune, tools/speechtune),
#   http_queue_test by name. A filtered run skips the tools and the HTTP test unless a pattern
#   matches them or --tools is given. A pattern that matches nothing is an error. Patterns
#   cannot be combined with QB64_TEST_SHARD.
#
# Each test is built and run by one worker; its output is printed in suite order once
# everything has finished, followed by a pass/fail summary with timings.
#
# Why per-worker QB64-PE copies: on Linux and macOS, qb64pe picks its temp folder
# (internal/temp, tempN) without a lock, so two compiles on one install can silently
# swap or clobber each other's output -- a test binary that is really another test
# and still passes (#239). Each worker gets its own copy instead. Windows does lock
# its temp folder, but every compile also builds any missing libqb_make_*.o and
# internal/c/parts objects into the install's shared internal/c, and two compiles
# building or linking the same object at once leave a broken one there that fails
# every later compile on every worker (#270). So Windows workers get their own copy
# too, minus the bundled compiler (too big to copy), which they share read-only
# through a junction. Every test must still print its own "=== <name> ===" banner,
# so a mixed-up binary fails loudly instead.
set -euo pipefail

PATTERNS=(); WITH_TOOLS=0
for arg in "$@"; do
  case "$arg" in
    --tools) WITH_TOOLS=1 ;;
    -*) echo "ERROR: unknown option '$arg' (usage: qb64test.sh [--tools] [name-pattern ...])"; exit 1 ;;
    *) PATTERNS+=("$arg") ;;
  esac
done

REPODIR="$(cd "$(dirname "$0")/../.." && pwd)"

# The append-only lists live one entry per line in their own files, marked merge=union in
# .gitattributes so parallel PRs that each add a line merge without a conflict (#344). Blank
# lines and # comments are skipped; a trailing CR (Windows checkout) is dropped.
list_entries() {
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    case "$line" in ''|'#'*) continue ;; esac
    printf '%s\n' "$line"
  done < "$1"
}

# merge=union can keep the same line from both sides, so fail on any repeated entry.
dup_fail=0
for list in tests/list.txt tests/dev_flags.txt tools/game_flags.txt; do
  dups="$(awk -v f="$list" '
    { sub(/\r$/, ""); gsub(/^[ \t]+|[ \t]+$/, "") }
    $0 == "" || /^#/ { next }
    ($0 in first) { printf "ERROR: %s line %d: duplicate entry \"%s\" (first on line %d)\n", f, NR, $0, first[$0]; next }
    { first[$0] = NR }' "$REPODIR/$list")"
  if [ -n "$dups" ]; then
    echo "$dups"
    dup_fail=1
  fi
done
[ "$dup_fail" -eq 0 ] || exit 1

# A test includes the real src/sys/dims.bas instead of copying its state (#288).
bash "$REPODIR/tools/check_test_dims" "$REPODIR" || exit 1

# The game embeds the cantina pictures that were there when this list was written (#615).
bash "$REPODIR/tools/bake_venue_art" --check || exit 1

if [ -z "${QB64_BIN_DIR:-}" ]; then
  echo "ERROR: QB64_BIN_DIR must be set"
  exit 1
fi
QB64_DIR="$(realpath "$QB64_BIN_DIR")"

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) IS_WIN=1; QB64="$QB64_DIR/qb64pe.exe" ;;
  *)                    IS_WIN=0; QB64="$QB64_DIR/qb64pe" ;;
esac

if [ ! -x "$QB64" ]; then
  echo "ERROR: $QB64 not found or not executable"
  exit 1
fi

# Longest-running first, so it isn't the last thing left. http_queue_test runs on its
# own at the end (it needs the mock server on a fixed port).
TESTS=()
while IFS= read -r name; do TESTS+=("$name"); done < <(list_entries "$REPODIR/tests/list.txt")

# Dev tools (path from the repo root, no .bas): compiled only (they're interactive), so an engine change
# that breaks them fails CI instead of going unnoticed (#224).
TOOLS=(
  viewer
  stress
  obj2e3d
  tools/padrecord
  tools/musictune
  tools/musrender
  tools/speechtune
  tools/gen_asteroid_models
  tools/make_narrator_placeholder
)

RUN_HTTP=1
if [ -n "${QB64_TEST_SHARD:-}" ]; then
  SHARD_I="${QB64_TEST_SHARD%/*}" SHARD_N="${QB64_TEST_SHARD#*/}"
  if ! [[ "$SHARD_I" =~ ^[1-9][0-9]*$ && "$SHARD_N" =~ ^[1-9][0-9]*$ ]] || [ "$SHARD_I" -gt "$SHARD_N" ]; then
    echo "ERROR: QB64_TEST_SHARD must be I/N with 1 <= I <= N, got '$QB64_TEST_SHARD'"
    exit 1
  fi
  # alternate down the longest-first lists so each shard gets a share of the slow tests
  pick_shard() { local i=0 x; for x in "$@"; do [ $((i++ % SHARD_N + 1)) -eq "$SHARD_I" ] && echo "$x"; done; return 0; }
  # no mapfile: macOS bash is 3.2
  ALL_TESTS=("${TESTS[@]}"); ALL_TOOLS=("${TOOLS[@]}"); TESTS=(); TOOLS=()
  while IFS= read -r name; do TESTS+=("$name"); done < <(pick_shard "${ALL_TESTS[@]}")
  while IFS= read -r name; do TOOLS+=("$name"); done < <(pick_shard "${ALL_TOOLS[@]}")
  [ "$SHARD_I" -eq 1 ] || RUN_HTTP=0
  echo "==> Shard $QB64_TEST_SHARD: ${#TESTS[@]} tests, ${#TOOLS[@]} tools$([ "$RUN_HTTP" = 1 ] && echo ', http_queue_test')"
fi

# Name patterns (shell globs) pick a subset: tests by their tests/list.txt name, tools by their
# path or base name (musictune, tools/speechtune), http_queue_test by name. --tools adds every
# tool to a filtered run. A pattern that matches nothing is an error, so a typo never runs zero
# tests. Without patterns the whole suite runs, tools and HTTP test included.
if [ "${#PATTERNS[@]}" -gt 0 ]; then
  if [ -n "${QB64_TEST_SHARD:-}" ]; then
    echo "ERROR: name patterns and QB64_TEST_SHARD cannot be combined"
    exit 1
  fi
  ALL_TESTS=("${TESTS[@]}"); ALL_TOOLS=("${TOOLS[@]}")
  TESTS=(); TOOLS=(); RUN_HTTP=0
  UNMATCHED=()
  for pat in "${PATTERNS[@]}"; do
    hit=0
    for name in "${ALL_TESTS[@]}"; do
      # shellcheck disable=SC2053
      if [[ "$name" == $pat ]]; then TESTS+=("$name"); hit=1; fi
    done
    for name in "${ALL_TOOLS[@]}"; do
      # shellcheck disable=SC2053
      if [[ "$name" == $pat || "${name##*/}" == $pat ]]; then TOOLS+=("$name"); hit=1; fi
    done
    # shellcheck disable=SC2053
    if [[ http_queue_test == $pat ]]; then RUN_HTTP=1; hit=1; fi
    [ "$hit" = 1 ] || UNMATCHED+=("$pat")
  done
  if [ "${#UNMATCHED[@]}" -gt 0 ]; then
    echo "ERROR: no test, tool or http_queue_test matches: ${UNMATCHED[*]}"
    exit 1
  fi
  [ "$WITH_TOOLS" = 1 ] && TOOLS=("${ALL_TOOLS[@]}")
  # a name matched by two patterns builds once, in first-match order
  dedupe() { local x; declare -A seen=(); for x in "$@"; do [ -n "${seen[$x]+y}" ] || { seen[$x]=1; echo "$x"; }; done; }
  if [ "${#TESTS[@]}" -gt 0 ]; then mapfile -t TESTS < <(dedupe "${TESTS[@]}"); fi
  if [ "${#TOOLS[@]}" -gt 0 ]; then mapfile -t TOOLS < <(dedupe "${TOOLS[@]}"); fi
  echo "==> Filtered: ${#TESTS[@]} tests, ${#TOOLS[@]} tools$([ "$RUN_HTTP" = 1 ] && echo ', http_queue_test')"
elif [ "$WITH_TOOLS" = 1 ]; then
  echo "ERROR: --tools needs at least one name pattern (a full run already compiles the tools)"
  exit 1
fi

RUN_LIMIT=""
if command -v timeout &> /dev/null; then RUN_LIMIT="${QB64_TEST_RUN_TIMEOUT:-600}"; fi

CPUS="$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)"
JOBS="${QB64_TEST_JOBS:-$((CPUS / 2))}"
[ "$JOBS" -lt 2 ] && JOBS=2
ITEMS=$((${#TESTS[@]} + ${#TOOLS[@]}))
[ "$JOBS" -gt "$ITEMS" ] && JOBS="$ITEMS"
[ "$JOBS" -lt 1 ] && JOBS=1

WORK="$(mktemp -d)"

# Windows junctions: $1 = link, $2 = target. Removed with rmdir, which drops the
# link only -- a recursive delete could follow it into the shared install.
win_junction() {
  WIN_LINK="$(cygpath -w "$1")" WIN_TARGET="$(cygpath -w "$2")" \
    powershell -Command 'if (Test-Path $env:WIN_LINK) { cmd /c rmdir $env:WIN_LINK }; New-Item -ItemType Junction -Path $env:WIN_LINK -Target $env:WIN_TARGET' > /dev/null
}
cleanup() {
  if [ "$IS_WIN" = 1 ]; then
    local link
    for link in "$WORK"/qb*/assets "$WORK"/qb*/internal/c/c_compiler; do
      [ -e "$link" ] && cmd //c rmdir "$(cygpath -w "$link")"
    done
  fi
  rm -rf "$WORK"
}
trap cleanup EXIT

# QB64-PE resolves $EMBED paths relative to its binary directory.
# Mirror the link that buildqb creates so $EMBED:'assets/...' resolves.
link_assets() {
  local qbdir="$1"
  if [ "$IS_WIN" = 1 ]; then
    win_junction "$qbdir/assets" "$REPODIR/assets"
  else
    ln -sfn "$REPODIR/assets" "$qbdir/assets"
  fi
}
link_assets "$QB64_DIR"

# Worker N compiles with $WORK/qb<N>/qb64pe: a private copy of the parts of the
# install a compile touches. Windows copies run in parallel (many small files are
# slow to copy there).
setup_worker() {
  local w="$1" d="$WORK/qb$1" entry
  mkdir -p "$d/internal"
  cp -a "$QB64" "$QB64_DIR/Makefile" "$d/"
  # settings/ only exists once qb64pe has run; a fresh install (container, CI cache
  # miss) has none, and qb64pe creates its own
  [ -d "$QB64_DIR/settings" ] && cp -a "$QB64_DIR/settings" "$d/"
  cp -a "$QB64_DIR/internal/source" "$QB64_DIR/internal/support" "$d/internal/"
  if [ "$IS_WIN" = 1 ]; then
    mkdir -p "$d/internal/c"
    for entry in "$QB64_DIR/internal/c"/*; do
      [ "$(basename "$entry")" = c_compiler ] || cp -a "$entry" "$d/internal/c/"
    done
    win_junction "$d/internal/c/c_compiler" "$QB64_DIR/internal/c/c_compiler"
  else
    cp -a "$QB64_DIR/internal/c" "$d/internal/"
  fi
  link_assets "$d"
  echo "$d" > "$WORK/qbdir$w"
}
if [ "$IS_WIN" = 1 ]; then
  for ((w = 1; w <= JOBS; w++)); do setup_worker "$w" & done
  wait
  for ((w = 1; w <= JOBS; w++)); do
    [ -f "$WORK/qbdir$w" ] || { echo "ERROR: setting up QB64-PE copy for worker $w failed"; exit 1; }
  done
else
  for ((w = 1; w <= JOBS; w++)); do setup_worker "$w"; done
fi

# Compile a test .bas into an executable. $1 = qb64pe dir, $2 = source, $3 = output
# path (no extension). Prints the runnable path on success.
#
# Windows: QB64-PE's exit code can't be trusted after a successful -x compile
# on this platform (same issue qb64build.sh works around), so run it via
# PowerShell and verify the output file directly instead of checking $?.
build_test() {
  local qbdir="$1" src="$2" out="$3" qb
  rm -f "$out" "${out}.exe"
  if [ "$IS_WIN" = 1 ]; then
    QB64_WIN="$(cygpath -w "$qbdir/qb64pe.exe")" SRC_WIN="$(cygpath -w "$src")" OUT_WIN="$(cygpath -w "${out}.exe")" \
      powershell -Command '& $env:QB64_WIN -x $env:SRC_WIN -o $env:OUT_WIN; exit 0' >&2
    [ -f "${out}.exe" ] || { echo "ERROR: ${out}.exe not produced by QB64-PE" >&2; return 1; }
    echo "${out}.exe"
  else
    qb="$qbdir/qb64pe"
    if command -v xvfb-run &>/dev/null; then
      xvfb-run -a "$qb" -x "$src" -o "$out" >&2 || return 1
    else
      "$qb" -x "$src" -o "$out" >&2 || return 1
    fi
    [ -x "$out" ] || { echo "ERROR: $out not produced by QB64-PE" >&2; return 1; }
    echo "$out"
  fi
}

# Runs a test binary with stdin closed and a wall-clock limit, so one that hangs (or waits on
# a prompt) fails the suite instead of running forever.
run_bin() {
  if [ -n "$RUN_LIMIT" ]; then timeout "$RUN_LIMIT" "$@" < /dev/null; else "$@" < /dev/null; fi
}

# Build and run one test on the first free worker slot (xargs never runs more than
# JOBS of these at once). Writes $WORK/<name>.log, .result ("PASS"/"FAIL <why>"),
# .time ("<build>s build, <run>s run").
test_job() {
  local name="$1" slot qbdir bin t0 t1 t2 log="$WORK/$1.log" src out is_tool=0
  case " $TOOL_NAMES " in *" $name "*) is_tool=1 ;; esac
  mkdir -p "$(dirname "$log")"  # a tool under tools/ keeps its log, result and binary in $WORK/tools/
  if [ "$is_tool" = 1 ]; then
    src="$REPODIR/${name}.bas"; out="$WORK/${name}"
  else
    src="$REPODIR/tests/${name}.bas"; out="$REPODIR/tests/${name}"
  fi
  for ((slot = 1; slot <= JOBS; slot++)); do
    mkdir "$WORK/lock$slot" 2> /dev/null && break
  done
  qbdir="$(cat "$WORK/qbdir$slot")"
  t0=$SECONDS
  if ! bin="$(build_test "$qbdir" "$src" "$out" 2>> "$log")"; then
    cat "$qbdir"/internal/temp*/compilelog.txt >> "$log" 2> /dev/null || true
    rmdir "$WORK/lock$slot"
    echo "FAIL build" > "$WORK/$name.result"
    echo "$((SECONDS - t0))s build" > "$WORK/$name.time"
    return 0
  fi
  rmdir "$WORK/lock$slot"
  t1=$SECONDS
  if [ "$is_tool" = 1 ]; then
    echo "PASS" > "$WORK/$name.result"
    echo "$((t1 - t0))s build (compile only)" > "$WORK/$name.time"
    return 0
  fi
  if run_bin "$bin" >> "$log" 2>&1; then
    if grep -q "^Runtime error" "$log"; then
      # QB64-PE exits 0 after its non-handleable critical errors (division by zero, out of memory)
      echo "FAIL runtime error (see log)" > "$WORK/$name.result"
    elif grep -q "=== ${name} ===" "$log"; then
      echo "PASS" > "$WORK/$name.result"
    else
      echo "FAIL ran a different test's binary (parallel build mix-up?)" > "$WORK/$name.result"
    fi
  else
    echo "FAIL exit $?" > "$WORK/$name.result"
  fi
  t2=$SECONDS
  echo "$((t1 - t0))s build, $((t2 - t1))s run" > "$WORK/$name.time"
}

TOOL_NAMES="${TOOLS[*]}"
export REPODIR QB64_DIR IS_WIN WORK JOBS TOOL_NAMES RUN_LIMIT
export -f build_test run_bin test_job

echo "==> Building and running ${#TESTS[@]} tests and compiling ${#TOOLS[@]} tools, $JOBS at a time..."
touch "$WORK/suite_start"
SUITE_T0=$SECONDS
printf '%s\n' "${TESTS[@]}" "${TOOLS[@]}" | xargs -P "$JOBS" -I{} bash -c 'test_job "$1"' _ {}

# Windows: copy the libqb/parts objects the workers had to build back into the shared
# install (never overwriting), so a QB64-PE cache saved after this run has them and
# later runs' workers start warm instead of each rebuilding them (#270).
if [ "$IS_WIN" = 1 ]; then
  for ((w = 1; w <= JOBS; w++)); do
    (cd "$WORK/qb$w/internal/c" && find . -path ./c_compiler -prune -o -type f \( -name '*.o' -o -name '*.a' \) \
      ! -name 'qbx*.o' -newer "$WORK/suite_start" -print) | while read -r obj; do
      [ -e "$QB64_DIR/internal/c/$obj" ] && continue
      cp "$WORK/qb$w/internal/c/$obj" "$QB64_DIR/internal/c/$obj"
      echo "${obj#./}" >> "$WORK/kept_objects"
    done
  done
  if [ -f "$WORK/kept_objects" ]; then
    echo "==> Kept $(wc -l < "$WORK/kept_objects") QB64-PE objects the workers built in the shared install"
  fi
fi

FAILED=()
for name in "${TESTS[@]}" "${TOOLS[@]}"; do
  echo ""
  echo "==> ${name}"
  cat "$WORK/$name.log" 2> /dev/null || true
  result="$(cat "$WORK/$name.result" 2> /dev/null || echo "FAIL no result")"
  [ "$result" = "PASS" ] || FAILED+=("$name")
done

run_http_test() {
  local name="$1" bin
  echo ""
  echo "==> ${name}"
  local t0=$SECONDS
  if ! bin="$(build_test "$(cat "$WORK/qbdir1")" "$REPODIR/tests/${name}.bas" "$REPODIR/tests/${name}")"; then
    cat "$(cat "$WORK/qbdir1")"/internal/temp*/compilelog.txt 2> /dev/null || true
    echo "FAIL build" > "$WORK/$name.result"
    return 0
  fi

  echo "    Building and starting HTTP mock server..."
  local mock_bin
  if ! mock_bin="$(build_test "$(cat "$WORK/qbdir1")" "$REPODIR/tools/http_mock_server.bas" "$WORK/http_mock_server")"; then
    cat "$(cat "$WORK/qbdir1")"/internal/temp*/compilelog.txt 2> /dev/null || true
    echo "FAIL mock build" > "$WORK/$name.result"
    return 0
  fi
  # Use a fixed port and poll for reachability via curl instead of reading a
  # printed port back from redirected stdout -- that read was silently never
  # satisfied on macOS CI (untested there before this branch; no diagnosis
  # possible, not even stderr, so this sidesteps whatever the cause is).
  local mock_port=18752
  local errfile
  errfile="$(mktemp)"
  "$mock_bin" --port "$mock_port" --max-secs 300 > /dev/null 2> "$errfile" &
  local mock_pid=$!
  local ready=0
  for i in $(seq 1 150); do
    if curl -sf "http://127.0.0.1:${mock_port}/requests" > /dev/null 2>&1; then
      ready=1
      break
    fi
    sleep 0.1
  done

  if [ "$ready" -ne 1 ]; then
    echo "ERROR: mock server not reachable on port $mock_port"
    echo "--- stderr ---"
    cat "$errfile" 2>/dev/null || true
    rm -f "$errfile"
    kill "$mock_pid" 2>/dev/null || true
    echo "FAIL mock server" > "$WORK/$name.result"
    return 0
  fi
  rm -f "$errfile"
  echo "    Mock listening on http://127.0.0.1:${mock_port}"

  if run_bin "$bin" "http://127.0.0.1:$mock_port"; then
    echo "PASS" > "$WORK/$name.result"
  else
    echo "FAIL exit $?" > "$WORK/$name.result"
  fi
  kill "$mock_pid" 2>/dev/null || true
  echo "$((SECONDS - t0))s build+run" > "$WORK/$name.time"
}
HTTP_TESTS=()
if [ "$RUN_HTTP" = 1 ]; then
  HTTP_TESTS=(http_queue_test)
  run_http_test http_queue_test
  [ "$(cat "$WORK/http_queue_test.result")" = "PASS" ] || FAILED+=(http_queue_test)
fi

echo ""
echo "==> Summary ($((SECONDS - SUITE_T0))s, $JOBS workers)"
for name in "${TESTS[@]}" "${TOOLS[@]}" ${HTTP_TESTS[@]+"${HTTP_TESTS[@]}"}; do
  printf '    %-24s %-6s %s\n' "$name" "$(cut -d' ' -f1 < "$WORK/$name.result")" "$(cat "$WORK/$name.time" 2> /dev/null || true)"
done

if [ "${#FAILED[@]}" -gt 0 ]; then
  echo ""
  for name in "${FAILED[@]}"; do
    echo "==> TESTS FAILED — ${name}: $(cat "$WORK/$name.result") — see its output above"
  done
  exit 1
fi
echo "==> All tests passed"
