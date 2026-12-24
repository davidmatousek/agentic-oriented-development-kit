#!/usr/bin/env bash
# repro-run.sh - run a reviewer-requested REPRO command without letting it
# touch the main checkout.
#
# Contract: specs/209-native-enforcement/contracts/revision-and-repro.md section B
# (D-3, FR-043). Standalone CLI.
#
#   repro-run.sh [--confirmed] [--in-place] --scratch <dir> -- <cmd> [args...]
#
# --confirmed says the owner has confirmed this exact command line. Without it, in
# both modes, only these run (without further arguments), else exit 4:
#   - the project's own test command: npm test, make test, pytest, or the
#     test_command of the active stack pack;
#   - a test runner on one file (bats <f>, bash <f>.test.sh, bash <f>.bats,
#     bash -n <f>, pytest <f>) that passes runner_path_ok, has no symlinked parent
#     directory, and is committed and unchanged (HEAD:<f> equals its hash-object).
#
# <dir> must canonicalize OUTSIDE the repository root (exit 4 otherwise).
#   default (scratch): copy `git ls-files -z -co --exclude-standard` into
#       <dir>/repro-<n>/, run `git init`, `git add -A`, `git commit` inside the
#       copy with GIT_CEILING_DIRECTORIES=<dir>, then run <cmd> with the copy as
#       cwd and TMPDIR=<dir>/repro-<n>.tmp.
#   --in-place: runs in the repo root with TMPDIR, BATS_TMPDIR and
#       AOD_TEST_OUTPUT_DIR = <dir>/inplace-<n>. With --confirmed it takes only
#       runner-allowlist commands (bats <path>, bash <p>.test.sh, bash <p>.bats,
#       bash -n <p>, npm test, pytest [path], make test, the stack test_command);
#       anything else exits 4 without running.
# Both modes fence the main checkout (git status --porcelain + HEAD + a checksum
# of every listed file, before and after) and print the last 200 output lines.
#
# Exit: the command's own status (3 -> 254, 4 -> 253; 253/254 unchanged);
#       3 main checkout mutated (changed paths and a recovery hint are printed;
#         nothing is restored); 4 usage error, setup failure or refusal.
#
# bash 3.2 compatible (plan section 0): no declare -A, readarray, ${x,,}, |&,
# no [[ =~ ]], no eval; printf not echo; every expansion quoted. The command
# is run as an argv (never through a shell).

set -u
LC_ALL=C
export LC_ALL
GIT_OPTIONAL_LOCKS=0
export GIT_OPTIONAL_LOCKS

PROG="repro-run"
err() { printf '%s: %s\n' "$PROG" "$*" >&2; }
die4() {
  err "$*"
  exit 4
}

# Environment that could redirect git to another repository.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_PREFIX GIT_NAMESPACE GIT_ALTERNATE_OBJECT_DIRECTORIES

SELF_DIR=$(cd -P -- "$(dirname -- "$0")" 2>/dev/null && pwd -P) || SELF_DIR=""

# ---------------------------------------------------------------- arguments

CONFIRMED=0
INPLACE=0
SCRATCH=""
HAVE_SCRATCH=0
while [ $# -gt 0 ]; do
  case $1 in
    --confirmed)
      CONFIRMED=1
      shift
      ;;
    --in-place)
      INPLACE=1
      shift
      ;;
    --scratch)
      if [ $# -lt 2 ]; then die4 "--scratch requires a directory"; fi
      SCRATCH=$2
      HAVE_SCRATCH=1
      shift 2
      ;;
    --scratch=*)
      SCRATCH=${1#--scratch=}
      HAVE_SCRATCH=1
      shift
      ;;
    --)
      shift
      break
      ;;
    *)
      die4 "usage: repro-run.sh [--confirmed] [--in-place] --scratch <dir> -- <cmd> [args...] (unexpected: $1)"
      ;;
  esac
done
if [ "$HAVE_SCRATCH" -eq 0 ] || [ -z "$SCRATCH" ]; then
  die4 "--scratch <dir> is required"
fi
if [ $# -eq 0 ]; then
  die4 "no command given (usage: ... -- <cmd> [args...])"
fi
if [ -z "$1" ]; then
  die4 "empty command"
fi
case $1 in
  *=* | -*) die4 "the command word must not contain '=' or start with '-'" ;;
esac

# ---------------------------------------------------------------- root

ROOT=""
if command -v git >/dev/null 2>&1; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || ROOT=""
fi
if [ -z "$ROOT" ]; then die4 "not inside a git work tree"; fi
ROOT=$(cd -P -- "$ROOT" 2>/dev/null && pwd -P) || die4 "cannot resolve the repository root"

# ---------------------------------------------------------------- scratch dir

# Canonicalize without requiring the directory to exist: resolve the deepest
# existing ancestor with cd -P and append the remaining (plain) components.
SCRATCH_CANON=""
resolve_scratch() {
  local d=$1 rest="" cur base phys
  while :; do
    case $d in
      */) d=${d%/} ;;
      *) break ;;
    esac
  done
  [ -n "$d" ] || return 1
  case $d in
    /*) ;;
    *) d="$PWD/$d" ;;
  esac
  cur=$d
  while [ ! -e "$cur" ] && [ ! -L "$cur" ]; do
    base=${cur##*/}
    case $base in
      '' | . | ..) return 1 ;;
    esac
    rest="/$base$rest"
    cur=${cur%/*}
    [ -n "$cur" ] || cur=/
  done
  [ -d "$cur" ] || return 1
  phys=$(cd -P -- "$cur" 2>/dev/null && pwd -P) || return 1
  if [ "$phys" = / ]; then phys=""; fi
  SCRATCH_CANON="$phys$rest"
  [ -n "$SCRATCH_CANON" ] || return 1
  return 0
}
if ! resolve_scratch "$SCRATCH"; then
  die4 "cannot resolve --scratch directory"
fi
S=$SCRATCH_CANON
if [ "$S" = "$ROOT" ]; then die4 "--scratch must be outside the repository root"; fi
case $S in
  "$ROOT"/*) die4 "--scratch must be outside the repository root" ;;
esac
case $ROOT in
  "$S"/*) die4 "--scratch must not contain the repository root" ;;
esac
mkdir -p -- "$S" || die4 "cannot create --scratch directory"

# ---------------------------------------------------------------- runner allowlist

# runner_path_ok P: a relative path inside the repo (no leading '-' or '/', no '.'
# or '..' segment, no symlink leaf) that does not live under .aod/results/ (T032 H6:
# reviewers may write there, so nothing in it may ever be executed). The exclusion
# is checked lexically (case-insensitive) and on the physical directory.
runner_path_ok() {
  local p=$1 rest comp lc d
  [ -n "$p" ] || return 1
  case $p in
    -* | /*) return 1 ;;
    */) return 1 ;;
    *[![:print:]]*) return 1 ;; # T032 NEW-2: ASCII only (case-folding volumes alias other bytes)
  esac
  rest=$p
  while [ -n "$rest" ]; do
    comp=${rest%%/*}
    if [ "$comp" = "$rest" ]; then rest=""; else rest=${rest#*/}; fi
    case $comp in
      '' | .. | .) return 1 ;;
    esac
  done
  lc=$(printf '%s' "$p" | tr 'A-Z' 'a-z')
  case $lc in
    .aod/results | .aod/results/*) return 1 ;;
  esac
  if [ -L "$ROOT/$p" ]; then return 1; fi
  if [ -e "$ROOT/$p" ]; then
    if [ -d "$ROOT/$p" ]; then
      d=$(cd -P -- "$ROOT/$p" 2>/dev/null && pwd -P) || return 1
    else
      d=$(cd -P -- "$(dirname -- "$ROOT/$p")" 2>/dev/null && pwd -P) || return 1
    fi
    lc=$(printf '%s' "$d" | tr 'A-Z' 'a-z')
    case $lc in
      "$(printf '%s' "$ROOT" | tr 'A-Z' 'a-z')/.aod/results" | "$(printf '%s' "$ROOT" | tr 'A-Z' 'a-z')/.aod/results"/*) return 1 ;;
    esac
  fi
  return 0
}

# bats_arg_ok P: a .bats file, or a directory at or under tests/ (T032 H6).
bats_arg_ok() {
  local p=$1
  runner_path_ok "$p" || return 1
  case $p in
    *.bats) return 0 ;;
    tests | tests/*)
      [ -d "$ROOT/$p" ] && return 0
      return 1
      ;;
  esac
  return 1
}

# words_equal_argv: after aod_scan_segments, the single segment's words must be
# exactly the argv (so nothing was dropped, split or reinterpreted).
words_equal_argv() {
  local i=0 a
  [ "$AOD_SEG_COUNT" -eq 1 ] || return 1
  [ -z "${AOD_SEG_FLAGS[0]}" ] || return 1
  aod_words_of "${AOD_SEGS[0]}"
  [ "$AOD_NWORDS" -eq "$#" ] || return 1
  for a in "$@"; do
    [ "${AOD_WORDS[$i]}" = "$a" ] || return 1
    i=$((i + 1))
  done
  return 0
}

LIB_LOADED=0
load_lib() {
  local lib="$SELF_DIR/../../../.claude/hooks/lib/aod-hook-lib.sh"
  if [ "$LIB_LOADED" -eq 1 ]; then return 0; fi
  [ -n "$SELF_DIR" ] || return 1
  [ -f "$lib" ] || return 1
  # shellcheck disable=SC1090
  . "$lib" || return 1
  LIB_LOADED=1
  return 0
}

# is_test_command LINE -> 0 when LINE is exactly the project's own test command.
is_test_command() {
  local tc
  case $1 in
    'npm test' | 'make test' | pytest) return 0 ;;
  esac
  [ -f "$ROOT/.aod/stack-active.json" ] && command -v jq >/dev/null 2>&1 || return 1
  tc=$(jq -r '.test_command // empty' "$ROOT/.aod/stack-active.json" 2>/dev/null || true)
  [ -n "$tc" ] && [ "$tc" = "$1" ]
}

# is_runner args... -> 0 when the command is on the runner allowlist.
is_runner() {
  local a joined w0 w1
  for a in "$@"; do
    case $a in
      *[[:cntrl:]]*) return 1 ;;
    esac
  done
  load_lib || return 1
  joined=$*
  if ! aod_scan_segments "$joined"; then return 1; fi
  words_equal_argv "$@" || return 1
  if is_test_command "$joined"; then return 0; fi
  w0=$1
  w1=${2:-}
  case $w0 in
    bats)
      [ "$#" -ge 2 ] || return 1
      for a in "${@:2}"; do bats_arg_ok "$a" || return 1; done
      return 0
      ;;
    bash)
      [ "$#" -ge 2 ] || return 1
      if [ "$w1" = "-n" ]; then
        [ "$#" -eq 3 ] || return 1
        runner_path_ok "$3" || return 1
        return 0
      fi
      case $w1 in
        *.test.sh) ;;
        *.bats)
          [ "$#" -eq 2 ] || return 1
          ;;
        *) return 1 ;;
      esac
      runner_path_ok "$w1" || return 1
      return 0
      ;;
    pytest)
      [ "$#" -le 2 ] || return 1
      if [ "$#" -eq 2 ]; then runner_path_ok "$w1" || return 1; fi
      return 0
      ;;
  esac
  return 1
}

# unconfirmed_ok args... -> 0 when the command runs without the owner's
# confirmation; else 1 with WHY set. Every unclear case refuses.
WHY=""
unconfirmed_ok() {
  local n=2 f rest cur committed now
  WHY="not the project's test command or a test runner on one file"
  is_runner "$@" || return 1
  if is_test_command "$*"; then return 0; fi
  if [ "$1" = bash ] && [ "$2" = -n ]; then n=3; fi
  [ "$#" -eq "$n" ] || return 1
  f=${!n} # is_runner has passed it through runner_path_ok
  WHY="the file is not a committed, unchanged regular file"
  case $1:$f in
    pytest:@* | pytest:*::*) return 1 ;; # pytest would read another file than the one checked
  esac
  [ -f "$ROOT/$f" ] || return 1
  rest=$f
  cur=$ROOT
  while [ -n "$rest" ]; do
    cur="$cur/${rest%%/*}"
    case $rest in
      */*) rest=${rest#*/} ;;
      *) rest="" ;;
    esac
    [ ! -L "$cur" ] || return 1
  done
  committed=$(git -C "$ROOT" rev-parse -q --verify "HEAD:$f" 2>/dev/null) || return 1
  now=$(git -C "$ROOT" hash-object -- "$f" 2>/dev/null) || return 1
  [ -n "$committed" ] && [ "$committed" = "$now" ]
}

# Before the scratch copy is made and before anything runs.
if [ "$CONFIRMED" -eq 0 ]; then
  unconfirmed_ok "$@" ||
    die4 "not run: this needs the owner's confirmation ($WHY). After the owner has confirmed the exact command, add --confirmed."
elif [ "$INPLACE" -eq 1 ]; then
  is_runner "$@" ||
    die4 "in-place allowed only for test runners (bats <path>, bash <path>.test.sh, bash <path>.bats, bash -n <path>, npm test, pytest [path], make test); use scratch mode"
fi

# ---------------------------------------------------------------- fence

BEFORE=$(mktemp "${TMPDIR:-/tmp}/repro-run-before.XXXXXX") || die4 "cannot create a temp file"
AFTER=$(mktemp "${TMPDIR:-/tmp}/repro-run-after.XXXXXX") || die4 "cannot create a temp file"
cleanup() { rm -f -- "$BEFORE" "$AFTER" "$BEFORE.s" "$AFTER.s"; }
trap cleanup EXIT
trap 'exit 4' HUP INT TERM

# snapshot FILE: HEAD, porcelain status (tracked, untracked and, collapsed, ignored),
# a checksum of every listed regular file (capped), and checksums of .git/config,
# .git/hooks/* and .git/info/* (T032 H7: an ignored .env or a planted git hook must
# be reported).
snapshot() {
  local out=$1 head line p sum gd f n=0 xy src ign
  head=$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || true)
  [ -n "$head" ] || head=none
  gd=$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null || true)
  case $gd in
    '') ;;
    /*) ;;
    *) gd="$ROOT/$gd" ;;
  esac
  {
    printf 'HEAD %s\n' "$head"
    # S7: -z output is never C-quoted, so a path with spaces, quotes or non-ASCII
    # characters still gets its checksum line. A rename/copy entry (X or Y is R/C)
    # is followed by one extra NUL-separated token: the source path. After the
    # @@IGNORED@@ marker only the ignored ('!!') entries are kept.
    {
      git -C "$ROOT" status --porcelain=v1 -z -uall 2>/dev/null
      printf '@@IGNORED@@\0'
      git -C "$ROOT" status --porcelain=v1 -z -unormal --ignored 2>/dev/null
    } | {
      ign=0
      while IFS= read -r -d '' line; do
        if [ "$line" = '@@IGNORED@@' ]; then
          ign=1
          continue
        fi
        xy=${line%"${line#??}"}
        p=${line#???}
        src=""
        case $xy in
          *[RC]*) IFS= read -r -d '' src || true ;;
        esac
        if [ "$ign" -eq 1 ] && [ "$xy" != '!!' ]; then
          continue
        fi
        printf 'S %s\n' "$line"
        if [ -n "$src" ]; then
          printf 'S -> %s\n' "$src"
        fi
        if [ -f "$ROOT/$p" ] && [ ! -L "$ROOT/$p" ]; then
          n=$((n + 1))
          if [ "$n" -le 2000 ]; then
            sum=$(cksum <"$ROOT/$p" 2>/dev/null || true)
            printf 'C %s %s\n' "$sum" "$p"
          fi
        fi
      done
    }
    # T032 NEW-3: ignored files inside collapsed directories (first 2000, plus the total).
    git -C "$ROOT" ls-files -z -o -i --exclude-standard 2>/dev/null | {
      n=0
      while IFS= read -r -d '' p; do
        n=$((n + 1))
        if [ "$n" -le 2000 ] && [ -f "$ROOT/$p" ] && [ ! -L "$ROOT/$p" ]; then
          sum=$(cksum <"$ROOT/$p" 2>/dev/null || true)
          printf 'C %s %s\n' "$sum" "$p"
        fi
      done
      printf 'N %s\n' "$n"
    }
    if [ -n "$gd" ] && [ -d "$gd" ]; then
      for f in "$gd/config" "$gd"/hooks/* "$gd"/info/*; do
        if [ -f "$f" ]; then
          sum=$(cksum <"$f" 2>/dev/null || true)
          printf 'G %s .git/%s\n' "$sum" "${f#"$gd"/}"
        fi
      done
    fi
  } >"$out"
}

# changed_paths: read `comm -3` lines of two snapshots, print one path per line.
TAB=$(printf '\t')
changed_paths() {
  local l t
  while IFS= read -r l; do
    while :; do
      case $l in
        "$TAB"*) l=${l#?} ;;
        *) break ;;
      esac
    done
    case $l in
      'HEAD '*) printf 'HEAD changed\n' ;;
      'N '*) printf '(number of ignored files changed)\n' ;;
      'S '*) printf '%s\n' "${l#S ???}" ;;
      'C '* | 'G '*)
        t=${l#* }
        t=${t#* }
        t=${t#* }
        printf '%s\n' "$t"
        ;;
    esac
  done
}

# ---------------------------------------------------------------- set up the run

if [ "$INPLACE" -eq 1 ]; then
  PFX="inplace"
else
  PFX="repro"
fi
N=1
while [ -e "$S/$PFX-$N" ] || [ -e "$S/$PFX-$N.tmp" ] || [ -e "$S/$PFX-$N.output.log" ]; do
  N=$((N + 1))
done
LOG="$S/$PFX-$N.output.log"

if [ "$INPLACE" -eq 1 ]; then
  RUNDIR=$ROOT
  TMPD="$S/inplace-$N"
  mkdir -p -- "$TMPD" || die4 "cannot create $TMPD"
else
  COPY="$S/repro-$N"
  TMPD="$S/repro-$N.tmp"
  RUNDIR=$COPY
  mkdir -p -- "$COPY" "$TMPD" || die4 "cannot create the scratch copy directories"
  if ! (
    set -o pipefail
    cd -- "$ROOT" &&
      git ls-files -z -co --exclude-standard |
      while IFS= read -r -d '' f; do
        if [ -e "$f" ] || [ -L "$f" ]; then printf '%s\0' "$f"; fi
      done |
      tar --null -T - -cf - |
      (cd -- "$COPY" && tar -xf -)
  ) >/dev/null 2>&1; then
    die4 "failed to copy the working tree into $COPY"
  fi
  if ! (
    cd -- "$COPY" || exit 1
    export GIT_CEILING_DIRECTORIES="$S"
    export GIT_CONFIG_NOSYSTEM=1
    git -c init.templateDir= init -q &&
      git add -A &&
      git -c user.name=repro -c user.email=repro@localhost -c commit.gpgsign=false \
        -c core.hooksPath=/dev/null commit -q --allow-empty -m repro
  ) >/dev/null 2>&1; then
    die4 "failed to initialize the scratch git repository"
  fi
fi

snapshot "$BEFORE"

# ---------------------------------------------------------------- run

# T032 H7: the command gets a scrubbed environment, never ours (service-account
# tokens, API keys). Only an allowlist is passed: PATH (absolute entries only),
# HOME (the scratch dir), TMPDIR, LANG/LC_ALL, and the mode-specific variables.
SAFE_PATH=""
OLDIFS=$IFS
IFS=:
set -f
for pe in $PATH; do
  case $pe in
    /*) SAFE_PATH="${SAFE_PATH:+$SAFE_PATH:}$pe" ;;
  esac
done
set +f
IFS=$OLDIFS
[ -n "$SAFE_PATH" ] || SAFE_PATH="/usr/bin:/bin"

rc=0
(
  cd -- "$RUNDIR" || exit 126
  if [ "$INPLACE" -eq 1 ]; then
    exec env -i "PATH=$SAFE_PATH" "HOME=$S" "TMPDIR=$TMPD" LANG=C LC_ALL=C GIT_CONFIG_NOSYSTEM=1 \
      "BATS_TMPDIR=$TMPD" "AOD_TEST_OUTPUT_DIR=$TMPD" "$@"
  fi
  exec env -i "PATH=$SAFE_PATH" "HOME=$S" "TMPDIR=$TMPD" LANG=C LC_ALL=C GIT_CONFIG_NOSYSTEM=1 \
    "GIT_CEILING_DIRECTORIES=$S" "$@"
) </dev/null >"$LOG" 2>&1 || rc=$?

snapshot "$AFTER"

tail -n 200 "$LOG"

# ---------------------------------------------------------------- fence check

if ! cmp -s "$BEFORE" "$AFTER"; then
  LC_ALL=C sort "$BEFORE" >"$BEFORE.s"
  LC_ALL=C sort "$AFTER" >"$AFTER.s"
  printf '%s: MAIN CHECKOUT MUTATED by the command; changed paths:\n' "$PROG"
  comm -3 "$BEFORE.s" "$AFTER.s" | changed_paths | LC_ALL=C sort -u | while IFS= read -r l; do
    printf '  %s\n' "$l"
  done
  printf '%s: nothing was restored. Recovery: run `git status` and `git diff` in the main checkout; for tracked edits `git checkout -- <path>`; remove stray untracked files by hand; if HEAD moved, inspect `git reflog`.\n' "$PROG"
  exit 3
fi

case $rc in
  3) rc=254 ;;
  4) rc=253 ;;
esac
printf '%s: mode=%s exit=%s log=%s\n' "$PROG" "$PFX" "$rc" "$LOG"
exit "$rc"
