#!/usr/bin/env bash
# apply-revision.sh - apply a reviewer revision file to the working tree.
#
# Contract: specs/209-native-enforcement/contracts/revision-and-repro.md section A
# (FR-005, D-2). Standalone CLI (not a sourced library).
#
#   apply-revision.sh [--dry-run | --yes] --allow <glob> [--allow <glob> ...] <revision-file>
#
# Exit codes: 0 dry-run OK or all targets applied
#             1 malformed or refused (nothing written)
#             4 write failure midway (applied and unapplied targets reported)
#
# bash 3.2 compatible (plan section 0): no declare -A, readarray, ${x,,}, |&,
# no [[ =~ ]], no eval; printf not echo; every expansion quoted.

set -u
LC_ALL=C
export LC_ALL

PROG="apply-revision"

# ---------------------------------------------------------------- helpers

err() { printf '%s: %s\n' "$PROG" "$*" >&2; }

usage() {
  cat >&2 <<'EOF'
Usage: apply-revision.sh [--dry-run | --yes] --allow <glob> [--allow <glob> ...] <revision-file>

  --dry-run   validate and print a diff per target; write nothing (default)
  --yes       validate, apply the shrink/elision guard, then write each target
  --allow G   required at least once; a target must match one G and no hard-deny
              pattern. '*' does not cross '/', '**' does.
EOF
}

WORK=""
cleanup() {
  if [ -n "$WORK" ] && [ -d "$WORK" ]; then
    rm -rf -- "$WORK"
  fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

# glob_match PATTERN STRING -> 0 on match. fnmatch-style with path semantics:
#   **  any characters including '/'; a following '/' may also match nothing
#       (so '**/x.sh' matches 'x.sh')
#   *   any characters except '/'
#   ?   one character except '/'
#   [..] a character class (never matches '/'); '!' or '^' negates
glob_match() {
  local p=$1 s=$2 c q i n stars neg body inner ch pat
  while [ -n "$p" ]; do
    c=${p:0:1}
    case $c in
      '*')
        stars=1
        q=${p:1}
        while [ "${q:0:1}" = '*' ]; do
          stars=$((stars + 1))
          q=${q:1}
        done
        n=${#s}
        if [ "$stars" -ge 2 ]; then
          if [ "${q:0:1}" = '/' ]; then
            if glob_match "${q:1}" "$s"; then return 0; fi
          fi
          i=0
          while [ "$i" -le "$n" ]; do
            if glob_match "$q" "${s:$i}"; then return 0; fi
            i=$((i + 1))
          done
          return 1
        fi
        i=0
        while [ "$i" -le "$n" ]; do
          if glob_match "$q" "${s:$i}"; then return 0; fi
          if [ "${s:$i:1}" = '/' ]; then return 1; fi
          i=$((i + 1))
        done
        return 1
        ;;
      '?')
        if [ -z "$s" ]; then return 1; fi
        if [ "${s:0:1}" = '/' ]; then return 1; fi
        p=${p:1}
        s=${s:1}
        ;;
      '[')
        q=${p:1}
        neg=""
        case ${q:0:1} in
          '!' | '^')
            neg='!'
            q=${q:1}
            ;;
        esac
        body=""
        if [ "${q:0:1}" = ']' ]; then
          body=']'
          q=${q:1}
        fi
        case $q in
          *']'*)
            inner=${q%%]*}
            q=${q#*]}
            body="$body$inner"
            if [ -z "$s" ]; then return 1; fi
            ch=${s:0:1}
            if [ "$ch" = '/' ]; then return 1; fi
            pat="[$neg$body]"
            # shellcheck disable=SC2254  # intentional: $pat is a built bracket class
            case $ch in
              $pat) ;;
              *) return 1 ;;
            esac
            p=$q
            s=${s:1}
            ;;
          *)
            # no closing bracket: '[' is a literal
            if [ "${s:0:1}" != '[' ]; then return 1; fi
            p=${p:1}
            s=${s:1}
            ;;
        esac
        ;;
      *)
        if [ "${s:0:1}" != "$c" ]; then return 1; fi
        p=${p:1}
        s=${s:1}
        ;;
    esac
  done
  [ -z "$s" ]
}

# Hard-deny list (revision-and-repro.md section A; --allow cannot override).
# Matched case-insensitively (default macOS volumes are case-insensitive).
# CLAUDE.md and Makefile are denied at any depth (decision D3). Revision 2 (T032 L2)
# adds tool-config and test-runner files that execute code (hooks, .env, bats, ...).
is_hard_denied() {
  local lc pat
  lc=$(printf '%s' "$1" | tr 'A-Z' 'a-z')
  for pat in \
    '.claude/**' '.aod/scripts/**' '.github/**' 'scripts/**' \
    '**/*.sh' '.aod/template-manifest.txt' '.aod/retired-paths.txt' \
    '.git/**' '**/claude.md' '**/makefile' \
    '.husky/**' '.githooks/**' '**/.mcp.json' '**/package.json' '**/.env*' \
    '**/.gitattributes' '**/.gitmodules' '**/*.bats' '**/conftest.py' \
    '**/.pre-commit-config.yaml' '**/lefthook.yml' '.vscode/**' '.devcontainer/**'; do
    if glob_match "$pat" "$lc"; then return 0; fi
  done
  return 1
}

# path_syntax_error PATH -> prints a reason and returns 0 when PATH is unusable.
path_syntax_error() {
  local p=$1 rest comp
  if [ -z "$p" ]; then
    printf 'path is empty'
    return 0
  fi
  case $p in
    *[[:cntrl:]]*)
      printf 'path has control characters'
      return 0
      ;;
    *[![:print:]]*)
      # T032 NEW-2: bytes >= 0x80 are refused; case-folding volumes (APFS) alias
      # e.g. U+017F to 's', which would defeat the hard-deny list.
      printf 'path has non-ASCII characters (refused: case-folding filesystems alias them to ASCII names)'
      return 0
      ;;
    *'\'* | *'"'* | *"'"* | *'`'* | *'$'* | *'*'* | *'?'* | *'['* | *']'* | *'{'* | *'}'* | *'<'* | *'>'* | *'|'* | *';'* | *'&'* | *'!'*)
      printf 'path has disallowed characters'
      return 0
      ;;
    /*)
      printf 'path is not relative'
      return 0
      ;;
    */)
      printf 'path ends with /'
      return 0
      ;;
  esac
  rest=$p
  while [ -n "$rest" ]; do
    comp=${rest%%/*}
    if [ "$comp" = "$rest" ]; then rest=""; else rest=${rest#*/}; fi
    case $comp in
      '')
        printf 'path has an empty segment'
        return 0
        ;;
      '..')
        printf 'path has a .. segment'
        return 0
        ;;
      '.')
        printf 'path has a . segment'
        return 0
        ;;
    esac
    case $(printf '%s' "$comp" | tr 'A-Z' 'a-z') in
      '.git')
        printf 'path is inside .git (hard-denied)'
        return 0
        ;;
    esac
  done
  return 1
}

# path_walk_check PATH: no symlink in any existing component, intermediate
# components are directories, an existing target is a regular file, and the
# deepest existing directory resolves (cd -P) inside the root. Sets WALK_ERR.
WALK_ERR=""
WALK_PHYS=""
path_walk_check() {
  local rest=$1 cur=$ROOT comp next last dir phys
  WALK_ERR=""
  while [ -n "$rest" ]; do
    comp=${rest%%/*}
    if [ "$comp" = "$rest" ]; then
      rest=""
      last=1
    else
      rest=${rest#*/}
      last=0
    fi
    next="$cur/$comp"
    if [ -L "$next" ]; then
      WALK_ERR="a path component is a symlink"
      return 1
    fi
    if [ -e "$next" ]; then
      if [ "$last" -eq 0 ]; then
        if [ ! -d "$next" ]; then
          WALK_ERR="a parent component is not a directory"
          return 1
        fi
      else
        if [ ! -f "$next" ]; then
          WALK_ERR="target exists and is not a regular file"
          return 1
        fi
      fi
      cur=$next
    else
      break
    fi
  done
  if [ -d "$cur" ]; then dir=$cur; else dir=${cur%/*}; fi
  phys=$(cd -P -- "$dir" 2>/dev/null && pwd -P) || phys=""
  WALK_PHYS=$phys
  if [ -z "$phys" ]; then
    WALK_ERR="cannot resolve parent directory"
    return 1
  fi
  if [ "$phys" != "$ROOT" ]; then
    case $phys in
      "$ROOT"/*) ;;
      *)
        WALK_ERR="parent resolves outside the repository root"
        return 1
        ;;
    esac
  fi
  return 0
}

line_count() { awk 'END { print NR }' "$1"; }

# ---------------------------------------------------------------- arguments

MODE=""
NALLOW=0
ALLOWS=()
FILE=""
NPOS=0

while [ $# -gt 0 ]; do
  case $1 in
    --dry-run)
      if [ "$MODE" = "yes" ]; then
        err "--dry-run and --yes are mutually exclusive"
        exit 1
      fi
      MODE="dry"
      shift
      ;;
    --yes)
      if [ "$MODE" = "dry" ]; then
        err "--dry-run and --yes are mutually exclusive"
        exit 1
      fi
      MODE="yes"
      shift
      ;;
    --allow)
      if [ $# -lt 2 ]; then
        err "--allow requires a glob argument"
        exit 1
      fi
      ALLOWS[$NALLOW]=$2
      NALLOW=$((NALLOW + 1))
      shift 2
      ;;
    --allow=*)
      ALLOWS[$NALLOW]=${1#--allow=}
      NALLOW=$((NALLOW + 1))
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    --)
      shift
      while [ $# -gt 0 ]; do
        FILE=$1
        NPOS=$((NPOS + 1))
        shift
      done
      ;;
    -*)
      err "unknown option: $1"
      usage
      exit 1
      ;;
    *)
      FILE=$1
      NPOS=$((NPOS + 1))
      shift
      ;;
  esac
done
[ -n "$MODE" ] || MODE="dry"

if [ "$NALLOW" -eq 0 ]; then
  err "--allow is required (at least once)"
  usage
  exit 1
fi
i=0
while [ "$i" -lt "$NALLOW" ]; do
  if [ -z "${ALLOWS[$i]}" ]; then
    err "--allow glob must not be empty"
    exit 1
  fi
  i=$((i + 1))
done
if [ "$NPOS" -ne 1 ]; then
  err "exactly one <revision-file> is required"
  usage
  exit 1
fi
if [ ! -f "$FILE" ] || [ ! -r "$FILE" ]; then
  err "revision file not readable: $FILE"
  exit 1
fi

# Root: git toplevel when inside a work tree, else the physical cwd.
ROOT=""
if command -v git >/dev/null 2>&1; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || ROOT=""
fi
if [ -z "$ROOT" ]; then ROOT=$(pwd -P); fi
ROOT=$(cd -P -- "$ROOT" 2>/dev/null && pwd -P) || {
  err "cannot resolve repository root"
  exit 1
}

WORK=$(mktemp -d "${TMPDIR:-/tmp}/aod-apply-revision.XXXXXX") || {
  err "cannot create a temp directory"
  exit 1
}

# NUL bytes would be silently dropped by bash; refuse instead.
if ! tr -d '\000' <"$FILE" | cmp -s - "$FILE"; then
  err "revision file contains NUL bytes"
  exit 1
fi

# ---------------------------------------------------------------- parse

HDR='<!-- aod:revision v1 -->'
TPFX='<!-- aod:target'
EPFX='<!-- aod:end '

NB=0
BPATH=()
BEND=()
BSHR=()
BNL=()
PARSE_ERRS=0
perr() {
  err "$*"
  PARSE_ERRS=$((PARSE_ERRS + 1))
}

# parse_target_line LINE -> sets T_PATH T_END T_SHRINK; on failure sets T_ERR.
T_PATH=""
T_END=""
T_SHRINK=""
T_ERR=""
parse_target_line() {
  local rest name val
  T_PATH=""
  T_END=""
  T_SHRINK=""
  T_ERR=""
  rest=${1#"$TPFX"}
  case $rest in
    ' '*) ;;
    *)
      T_ERR="malformed aod:target line"
      return 1
      ;;
  esac
  case $rest in
    *' -->') rest=${rest%' -->'} ;;
    *)
      T_ERR="aod:target line does not end with -->"
      return 1
      ;;
  esac
  while :; do
    while [ "${rest# }" != "$rest" ]; do rest=${rest# }; done
    [ -n "$rest" ] || break
    name=${rest%%=*}
    if [ "$name" = "$rest" ]; then
      T_ERR="malformed attribute in aod:target line"
      return 1
    fi
    rest=${rest#*=}
    case $rest in
      '"'*) rest=${rest#'"'} ;;
      *)
        T_ERR="attribute $name is not double-quoted"
        return 1
        ;;
    esac
    case $rest in
      *'"'*) ;;
      *)
        T_ERR="attribute $name has no closing quote"
        return 1
        ;;
    esac
    val=${rest%%'"'*}
    rest=${rest#*'"'}
    case $rest in
      '' | ' '*) ;;
      *)
        T_ERR="attribute $name is not followed by a space"
        return 1
        ;;
    esac
    case $name in
      path)
        if [ -n "$T_PATH" ]; then T_ERR="duplicate path attribute"; return 1; fi
        T_PATH=$val
        ;;
      end)
        if [ -n "$T_END" ]; then T_ERR="duplicate end attribute"; return 1; fi
        T_END=$val
        ;;
      shrink)
        if [ -n "$T_SHRINK" ]; then T_ERR="duplicate shrink attribute"; return 1; fi
        T_SHRINK=$val
        ;;
      *)
        T_ERR="unknown attribute: $name"
        return 1
        ;;
    esac
  done
  return 0
}

HEADER=0
INBLK=0
ENDLINE=""
lineno=0
while IFS= read -r line || [ -n "$line" ]; do
  lineno=$((lineno + 1))
  if [ "$INBLK" -eq 1 ]; then
    if [ "$line" = "$ENDLINE" ]; then
      exec 3>&-
      INBLK=0
      continue
    fi
    printf '%s\n' "$line" >&3
    BNL[$NB]=$((${BNL[$NB]} + 1))
    continue
  fi
  if [ "$HEADER" -eq 0 ]; then
    if [ -z "$line" ]; then continue; fi
    if [ "$line" = "$HDR" ]; then
      HEADER=1
      continue
    fi
    perr "line $lineno: missing '$HDR' header"
    break
  fi
  case $line in
    "$TPFX"*)
      if ! parse_target_line "$line"; then
        perr "line $lineno: $T_ERR"
        break
      fi
      if [ -z "$T_PATH" ]; then
        perr "line $lineno: aod:target is missing path"
        break
      fi
      if [ -z "$T_END" ]; then
        perr "line $lineno: aod:target is missing end"
        break
      fi
      case $T_END in
        *[!A-Za-z0-9]*)
          perr "line $lineno: end nonce must be 4-16 characters of [A-Za-z0-9]"
          break
          ;;
      esac
      if [ "${#T_END}" -lt 4 ] || [ "${#T_END}" -gt 16 ]; then
        perr "line $lineno: end nonce must be 4-16 characters of [A-Za-z0-9]"
        break
      fi
      if [ -n "$T_SHRINK" ] && [ "$T_SHRINK" != "ok" ]; then
        perr "line $lineno: shrink attribute must be \"ok\""
        break
      fi
      j=1
      dupn=0
      while [ "$j" -le "$NB" ]; do
        if [ "${BEND[$j]}" = "$T_END" ]; then dupn=1; fi
        j=$((j + 1))
      done
      if [ "$dupn" -eq 1 ]; then
        perr "line $lineno: duplicate end nonce $T_END"
        break
      fi
      NB=$((NB + 1))
      BPATH[$NB]=$T_PATH
      BEND[$NB]=$T_END
      BSHR[$NB]=$T_SHRINK
      BNL[$NB]=0
      ENDLINE="<!-- aod:end $T_END -->"
      INBLK=1
      exec 3>"$WORK/c$NB"
      ;;
    "$EPFX"*)
      perr "line $lineno: aod:end outside any aod:target block"
      break
      ;;
  esac
done <"$FILE"

if [ "$INBLK" -eq 1 ]; then
  exec 3>&-
  perr "block $NB: unclosed (no '<!-- aod:end ${BEND[$NB]} -->' line)"
fi
if [ "$PARSE_ERRS" -eq 0 ] && [ "$HEADER" -eq 0 ]; then
  perr "missing '$HDR' header"
fi
if [ "$PARSE_ERRS" -eq 0 ] && [ "$NB" -eq 0 ]; then
  perr "no aod:target blocks found"
fi
if [ "$PARSE_ERRS" -gt 0 ]; then
  err "refused: malformed revision file; nothing written"
  exit 1
fi

# ---------------------------------------------------------------- validate

ERRS=0
berr() {
  err "block $1: $2"
  ERRS=$((ERRS + 1))
}

b=1
while [ "$b" -le "$NB" ]; do
  p=${BPATH[$b]}
  if [ "${BNL[$b]}" -eq 0 ]; then
    berr "$b" "empty content (refusing to write an empty file)"
  fi
  # M6 (T032): control characters other than TAB and LF (CR, ESC, BEL, DEL ...)
  # could rewrite the diff the owner confirms; refuse them in block content.
  cc=$(tr -d '\011\012\040-\176\200-\377' <"$WORK/c$b" | head -c 1)
  if [ -n "$cc" ]; then
    berr "$b" "content has control characters other than TAB and LF"
  fi
  # T032 NEW-3: bidi overrides and zero-width characters (U+200B-200F, U+202A-202E,
  # U+2066-2069) can also disguise the displayed diff.
  bidi_rc=0
  LC_ALL=C grep -Eq "$(printf '\342\200[\213-\217\252-\256]|\342\201[\246-\251]')" "$WORK/c$b" || bidi_rc=$?
  if [ "$bidi_rc" -eq 0 ]; then
    berr "$b" "content has bidirectional-control or zero-width characters"
  elif [ "$bidi_rc" -ne 1 ]; then
    berr "$b" "content could not be checked for bidirectional-control characters"
  fi
  reason=$(path_syntax_error "$p") && {
    berr "$b" "$reason"
    b=$((b + 1))
    continue
  }
  reasons=""
  allowed=0
  i=0
  while [ "$i" -lt "$NALLOW" ]; do
    if glob_match "${ALLOWS[$i]}" "$p"; then allowed=1; fi
    i=$((i + 1))
  done
  if [ "$allowed" -eq 0 ]; then reasons="path not in --allow set"; fi
  if is_hard_denied "$p"; then
    if [ -n "$reasons" ]; then reasons="$reasons; "; fi
    reasons="${reasons}path hard-denied (--allow cannot override)"
  fi
  if [ -n "$reasons" ]; then
    berr "$b" "$reasons"
    b=$((b + 1))
    continue
  fi
  if ! path_walk_check "$p"; then
    berr "$b" "$WALK_ERR"
  else
    # S6: writability is a precondition, so refuse the whole file here (exit 1)
    # rather than leave earlier targets written when apply_one hits it (exit 4).
    # Mirrors apply_one: an existing target must be writable unless its content
    # is unchanged (no write); a new target needs its nearest existing parent
    # directory to be writable and searchable (mkdir -p creates the rest).
    wtgt="$ROOT/$p"
    if [ -f "$wtgt" ]; then
      if [ ! -w "$wtgt" ] && ! cmp -s "$wtgt" "$WORK/c$b"; then
        berr "$b" "target is not writable: $p"
      fi
    elif [ ! -e "$wtgt" ]; then
      case $p in
        */*) wdir="$ROOT/${p%/*}" ;;
        *) wdir=$ROOT ;;
      esac
      while [ ! -d "$wdir" ] && [ "$wdir" != "$ROOT" ]; do
        wdir=${wdir%/*}
      done
      if [ ! -w "$wdir" ] || [ ! -x "$wdir" ]; then
        berr "$b" "cannot create target (parent directory is not writable): $p"
      fi
    fi
  fi
  # duplicate path (case-insensitive: default macOS volumes fold case)
  lp=$(printf '%s' "$p" | tr 'A-Z' 'a-z')
  j=1
  while [ "$j" -lt "$b" ]; do
    lq=$(printf '%s' "${BPATH[$j]}" | tr 'A-Z' 'a-z')
    if [ "$lp" = "$lq" ]; then
      berr "$b" "duplicate path (same as block $j)"
      break
    fi
    j=$((j + 1))
  done
  b=$((b + 1))
done
if [ "$ERRS" -gt 0 ]; then
  err "refused: $ERRS validation error(s); nothing written"
  exit 1
fi

# ---------------------------------------------------------------- classify

ELIDE_RE='^[[:space:]]*(\.\.\.|…|<!--)?[[:space:]]*(rest|remainder) (of (the )?(file|document|section) )?(is )?unchanged|^[[:space:]]*\[(unchanged|omitted|truncated)[^]]*\][[:space:]]*$|^[[:space:]]*(\.\.\.|…)[[:space:]]*$'

BSTAT=()
BOLDN=()
BNEWN=()
BWSHR=()
BWELI=()
WARNS=0
b=1
while [ "$b" -le "$NB" ]; do
  p=${BPATH[$b]}
  tgt="$ROOT/$p"
  new="$WORK/c$b"
  BNEWN[$b]=$(line_count "$new")
  BOLDN[$b]=0
  BWSHR[$b]=""
  BWELI[$b]=""
  if [ ! -e "$tgt" ]; then
    BSTAT[$b]="new"
  elif cmp -s "$tgt" "$new"; then
    BSTAT[$b]="unchanged"
    BOLDN[$b]=$(line_count "$tgt")
  else
    BSTAT[$b]="changed"
    BOLDN[$b]=$(line_count "$tgt")
    if [ "${BSHR[$b]}" != "ok" ]; then
      if [ "${BOLDN[$b]}" -ge 40 ] && [ $((${BNEWN[$b]} * 100)) -lt $((${BOLDN[$b]} * 70)) ]; then
        BWSHR[$b]="shrinks ${BOLDN[$b]}→${BNEWN[$b]} lines (add shrink=\"ok\" if intended)"
        WARNS=$((WARNS + 1))
      fi
      if grep -Eiq -- "$ELIDE_RE" "$new"; then
        eln=$(grep -Ein -- "$ELIDE_RE" "$new" | head -n 1 | cut -d: -f1)
        BWELI[$b]="elision marker on content line $eln (add shrink=\"ok\" if intended)"
        WARNS=$((WARNS + 1))
      fi
    fi
  fi
  b=$((b + 1))
done

# ---------------------------------------------------------------- dry-run

if [ "$MODE" = "dry" ]; then
  b=1
  while [ "$b" -le "$NB" ]; do
    p=${BPATH[$b]}
    tgt="$ROOT/$p"
    new="$WORK/c$b"
    dfile="$WORK/d$b"
    : >"$dfile"
    rc=0
    case ${BSTAT[$b]} in
      new) diff -u -L /dev/null -L "b/$p" /dev/null "$new" >"$dfile" || rc=$? ;;
      changed) diff -u -L "a/$p" -L "b/$p" "$tgt" "$new" >"$dfile" || rc=$? ;;
    esac
    if [ "$rc" -gt 1 ]; then
      err "diff failed for $p"
      exit 1
    fi
    counts=$(awk 'NR <= 2 { next } /^@@/ { next } /^\+/ { a++; next } /^-/ { r++; next } END { printf "%d %d", r + 0, a + 0 }' "$dfile")
    rem=${counts% *}
    add=${counts#* }
    printf '=== %s (%s) [−%s/+%s lines] ===\n' "$p" "${BSTAT[$b]}" "$rem" "$add"
    if [ -n "${BWSHR[$b]}" ]; then
      printf 'WARNING: block %s: %s\n' "$b" "${BWSHR[$b]}"
    fi
    if [ -n "${BWELI[$b]}" ]; then
      printf 'WARNING: block %s: %s\n' "$b" "${BWELI[$b]}"
    fi
    cat "$dfile"
    b=$((b + 1))
  done
  printf 'dry-run OK: %s target(s) validated, %s warning(s), nothing written\n' "$NB" "$WARNS"
  exit 0
fi

# ---------------------------------------------------------------- apply

GUARD=0
b=1
while [ "$b" -le "$NB" ]; do
  if [ -n "${BWSHR[$b]}" ]; then
    berr "$b" "${BWSHR[$b]}"
    GUARD=$((GUARD + 1))
  fi
  if [ -n "${BWELI[$b]}" ]; then
    berr "$b" "${BWELI[$b]}"
    GUARD=$((GUARD + 1))
  fi
  b=$((b + 1))
done
if [ "$GUARD" -gt 0 ]; then
  err "refused: shrink/elision guard; nothing written"
  exit 1
fi

APPLIED=()
NAPPLIED=0
write_failed_at=0

apply_one() {
  local b=$1 p tgt new dir name tmp ph1 mode
  p=${BPATH[$b]}
  tgt="$ROOT/$p"
  new="$WORK/c$b"
  if [ "${BSTAT[$b]}" = "unchanged" ]; then
    printf 'unchanged %s\n' "$p"
    return 0
  fi
  case $p in
    */*)
      dir="$ROOT/${p%/*}"
      name=${p##*/}
      ;;
    *)
      dir=$ROOT
      name=$p
      ;;
  esac
  if [ ! -d "$dir" ]; then
    mkdir -p -- "$dir" || {
      err "cannot create directory for $p"
      return 1
    }
  fi
  if ! path_walk_check "$p"; then
    err "$p: $WALK_ERR"
    return 1
  fi
  tmp="$dir/.$name.aodrev.$$"
  if [ -e "$tmp" ] || [ -L "$tmp" ]; then
    err "temp file already exists: $tmp"
    return 1
  fi
  ph1=$WALK_PHYS
  mode=""
  if [ -f "$tgt" ]; then
    if [ ! -w "$tgt" ]; then
      err "target is not writable: $p"
      return 1
    fi
    mode=$(stat -c %a "$tgt" 2>/dev/null || stat -f %Lp "$tgt" 2>/dev/null || true)
    case $mode in
      [0-7][0-7][0-7] | [0-7][0-7][0-7][0-7]) ;;
      *) mode="" ;;
    esac
  fi
  # T032 L1: noclobber makes the temp creation exclusive (O_EXCL), so a planted
  # file or symlink at the predictable temp name is never written through.
  if ! (set -C; cat -- "$new" >"$tmp") 2>/dev/null; then
    err "cannot write temp file for $p"
    return 1
  fi
  if [ -n "$mode" ]; then
    chmod "$mode" "$tmp" 2>/dev/null || true
  fi
  # re-check the path and the physical parent immediately before the rename
  if [ -L "$tmp" ] || [ ! -f "$tmp" ] || ! path_walk_check "$p" || [ "$WALK_PHYS" != "$ph1" ]; then
    rm -f -- "$tmp"
    err "$p: path changed during the write (${WALK_ERR:-parent differs})"
    return 1
  fi
  if ! mv -f -- "$tmp" "$tgt" 2>/dev/null; then
    rm -f -- "$tmp"
    err "cannot move temp file into place for $p"
    return 1
  fi
  printf 'applied %s\n' "$p"
  return 0
}

b=1
while [ "$b" -le "$NB" ]; do
  if apply_one "$b"; then
    APPLIED[$NAPPLIED]=${BPATH[$b]}
    NAPPLIED=$((NAPPLIED + 1))
  else
    write_failed_at=$b
    break
  fi
  b=$((b + 1))
done

if [ "$write_failed_at" -ne 0 ]; then
  err "write failure at block $write_failed_at (${BPATH[$write_failed_at]}); partial apply"
  printf 'applied (%s):\n' "$NAPPLIED" >&2
  i=0
  while [ "$i" -lt "$NAPPLIED" ]; do
    printf '  %s\n' "${APPLIED[$i]}" >&2
    i=$((i + 1))
  done
  printf 'not applied (%s):\n' "$((NB - NAPPLIED))" >&2
  b=$write_failed_at
  while [ "$b" -le "$NB" ]; do
    printf '  %s\n' "${BPATH[$b]}" >&2
    b=$((b + 1))
  done
  exit 4
fi
exit 0
