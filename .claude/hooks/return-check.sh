#!/usr/bin/env bash
# return-check.sh - SubagentStop hook: a subagent's return must follow the Return Contract.
#
# Contract: specs/209-native-enforcement/contracts/hook-io.md section 2 and return-shape.md.
# Registered as a `Stop` hook in the frontmatter of the AOD-shipped agents (the harness
# delivers it as SubagentStop). FAIL-OPEN: any doubt, error or missing tool exits 0.
#
#   1 hook_event_name != SubagentStop                     -> 0
#   2 stop_hook_active == true                            -> 0
#   3 jq missing or input unreadable                      -> 0
#   4 lines (trailing blank lines stripped) > 15          -> 2
#   5 not exactly one `DETAILS: <path>` line              -> 2
#   6 path is not a regular file under <toplevel(cwd)>/.aod/results/ -> 2
#   7 otherwise                                           -> 0
#
# Bash 3.2 compatible. Reads hook input only through jq; never evals it.

HOOK_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)" || exit 0
LIB="$HOOK_DIR/lib/aod-hook-lib.sh"
if [ ! -f "$LIB" ]; then
    exit 0
fi
# shellcheck source=lib/aod-hook-lib.sh
. "$LIB"

aod_hook_init return-check 0

# Row 3: jq missing -> allow.
if ! aod_hook_have_jq; then
    exit 0
fi

# jq_get <filter>: raw output, empty on any jq failure (fail-open).
jq_get() {
    local out=""
    if out=$(trap - ERR; printf '%s' "$AOD_HOOK_INPUT" | jq -r "$1" 2>/dev/null); then
        printf '%s' "$out"
    fi
    return 0
}

# Rows 1-2.
EVENT="$(jq_get '.hook_event_name // ""')"
if [ "$EVENT" != "SubagentStop" ]; then
    exit 0
fi
ACTIVE="$(jq_get '.stop_hook_active == true')"
if [ "$ACTIVE" = "true" ]; then
    exit 0
fi

# The input must be a JSON object we can read (rows 3): otherwise allow.
KIND="$(jq_get 'type')"
if [ "$KIND" != "object" ]; then
    exit 0
fi

MSG="$(jq_get '.last_assistant_message | if type == "string" then . else "" end')"
CWD="$(jq_get '.cwd | if type == "string" then . else "" end')"

# ---------------------------------------------------------------------------
# Rows 4-5: line count and DETAILS line(s)
# ---------------------------------------------------------------------------
CR=$'\r'
TOTAL=0          # index of the last non-blank line (= line count after stripping trailing blanks)
N=0
DET_COUNT=0
DET_VALUE=""
if [ -n "$MSG" ]; then
    while IFS= read -r LINE || [ -n "$LINE" ]; do
        N=$((N + 1))
        LINE="${LINE%$CR}"
        # blank = empty or whitespace only
        case "$LINE" in
            *[![:space:]]*) TOTAL=$N ;;
        esac
        case "$LINE" in
            DETAILS:*)
                REST="${LINE#DETAILS:}"
                REST="${REST#"${REST%%[![:space:]]*}"}"
                if [ -n "$REST" ]; then
                    DET_COUNT=$((DET_COUNT + 1))
                    DET_VALUE="$REST"
                fi
                ;;
        esac
    done <<EOF
$MSG
EOF
fi

if [ "$TOTAL" -gt 15 ]; then
    aod_hook_block "return is $TOTAL lines; limit 15" "move detail into your DETAILS file"
fi
if [ "$DET_COUNT" -ne 1 ]; then
    aod_hook_block "return needs one DETAILS: <path> line" "end your return with a single line: DETAILS: .aod/results/<your-results-file>.md"
fi

# ---------------------------------------------------------------------------
# Row 6: resolve the path
# ---------------------------------------------------------------------------
# Strip trailing whitespace, then surrounding backticks/quotes/brackets and trailing punctuation.
P="$DET_VALUE"
PREV=""
while [ "$P" != "$PREV" ]; do
    PREV="$P"
    P="${P%"${P##*[![:space:]]}"}"
    case "$P" in
        '`'*|'"'*|"'"*|'('*|'<'*) P="${P#?}" ;;
    esac
    case "$P" in
        *'`'|*'"'|*"'"|*'.'|*','|*';'|*':'|*')'|*'>') P="${P%?}" ;;
    esac
    P="${P#"${P%%[![:space:]]*}"}"
done

fail_path() {
    aod_hook_block "DETAILS path missing or outside .aod/results/" "write your full findings to a file under .aod/results/ and name it on the DETAILS line"
}

if [ -z "$P" ]; then
    fail_path
fi

# Root: git toplevel of cwd (a worktree resolves to its own toplevel); else cwd itself.
ROOT=""
if [ -n "$CWD" ] && [ -d "$CWD" ]; then
    TOP=""
    if command -v git >/dev/null 2>&1; then
        TOP="$(trap - ERR; git -C "$CWD" rev-parse --show-toplevel 2>/dev/null || true)"
    fi
    if [ -n "$TOP" ]; then
        ROOT="$(trap - ERR; cd -P -- "$TOP" 2>/dev/null && pwd -P || true)"
    else
        ROOT="$(trap - ERR; cd -P -- "$CWD" 2>/dev/null && pwd -P || true)"
    fi
fi
if [ -z "$ROOT" ]; then
    # Cannot place the path: an internal limitation, not a bad return -> allow.
    exit 0
fi

RESULTS="$(trap - ERR; cd -P -- "$ROOT/.aod/results" 2>/dev/null && pwd -P || true)"
if [ -z "$RESULTS" ]; then
    fail_path
fi

case "$P" in
    /*) FULL="$P" ;;
    *) FULL="$ROOT/$P" ;;
esac

# A final symlink is never accepted (symlink escape); a regular file is required.
if [ -L "$FULL" ] || [ ! -f "$FULL" ]; then
    fail_path
fi
case "$FULL" in
    */) fail_path ;;
esac
BASE="${FULL##*/}"
DIR="${FULL%/*}"
if [ -z "$DIR" ]; then
    DIR="/"
fi
CDIR="$(trap - ERR; cd -P -- "$DIR" 2>/dev/null && pwd -P || true)"
if [ -z "$CDIR" ] || [ -z "$BASE" ]; then
    fail_path
fi
case "$CDIR" in
    "$RESULTS"|"$RESULTS"/*) ;;
    *) fail_path ;;
esac

exit 0
