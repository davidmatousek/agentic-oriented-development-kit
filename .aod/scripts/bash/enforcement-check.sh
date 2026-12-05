#!/usr/bin/env bash
# enforcement-check.sh - report whether native enforcement can run in this workspace.
#
# Usage:
#   enforcement-check.sh [--notice | --json]      (default: --notice; ALWAYS exits 0)
#
# Checks (contract: specs/209-native-enforcement/contracts/hook-io.md section 5):
#   version   `claude --version` first field vs 2.1.331        ok | old | unknown
#   trust     ~/.claude.json projects[<root>].hasTrustDialogAccepted   yes | no | unknown
#             Only that one value is read; nothing else from the file is ever printed.
#   settings  .claude/settings.json + .claude/settings.local.json (merged): deploy-guard and
#             heal-merge-guard as hooks.PreToolUse[].hooks[].command entries (a mention in a
#             comment or another event does not count), and worktree.baseRef == "head"
#             ok | missing:<items> | unknown (neither file present)
#
# Project root: $CLAUDE_PROJECT_DIR when it names a directory, else the git toplevel of the
# current directory, else the current directory. Canonicalized with cd -P.
# AOD never edits settings.json; --notice prints the snippet to add when anything is missing.
#
# Bash 3.2 compatible: no declare -A, readarray, ${x,,}, |&; no eval; printf, not echo.

LC_ALL=C
export LC_ALL
set -u

MIN_VERSION="2.1.331"
MODE="notice"
case "${1:-}" in
    --json) MODE="json" ;;
    --notice|"") MODE="notice" ;;
    *) printf 'enforcement-check: unknown option %s (using --notice)\n' "$1" >&2 ;;
esac

SCRIPT_DIR="$(cd -P -- "$(dirname -- "$0")" 2>/dev/null && pwd -P)" || SCRIPT_DIR=""

# ---------------------------------------------------------------------------
# Project root
# ---------------------------------------------------------------------------
ROOT=""
if [ -n "${CLAUDE_PROJECT_DIR:-}" ] && [ -d "${CLAUDE_PROJECT_DIR}" ]; then
    ROOT="$(cd -P -- "$CLAUDE_PROJECT_DIR" 2>/dev/null && pwd -P)" || ROOT=""
fi
if [ -z "$ROOT" ]; then
    TOP=""
    if command -v git >/dev/null 2>&1; then
        if TOP="$(git rev-parse --show-toplevel 2>/dev/null)"; then
            :
        else
            TOP=""
        fi
    fi
    if [ -n "$TOP" ]; then
        ROOT="$(cd -P -- "$TOP" 2>/dev/null && pwd -P)" || ROOT=""
    fi
fi
if [ -z "$ROOT" ]; then
    ROOT="$(pwd -P)"
fi

HAVE_JQ=0
if command -v jq >/dev/null 2>&1; then
    HAVE_JQ=1
fi

# ---------------------------------------------------------------------------
# Version
# ---------------------------------------------------------------------------
VER_STATUS="unknown"
VER_VALUE=""

# Prints 0 when $1 >= $2 (dotted numeric), 1 otherwise. Both must be N.N.N.
version_ge() {
    local a="$1" b="$2" a1 a2 a3 b1 b2 b3
    a1="${a%%.*}"; a="${a#*.}"; a2="${a%%.*}"; a3="${a#*.}"
    b1="${b%%.*}"; b="${b#*.}"; b2="${b%%.*}"; b3="${b#*.}"
    [ "$((10#$a1))" -gt "$((10#$b1))" ] && return 0
    [ "$((10#$a1))" -lt "$((10#$b1))" ] && return 1
    [ "$((10#$a2))" -gt "$((10#$b2))" ] && return 0
    [ "$((10#$a2))" -lt "$((10#$b2))" ] && return 1
    [ "$((10#$a3))" -ge "$((10#$b3))" ] && return 0
    return 1
}

if command -v claude >/dev/null 2>&1; then
    RAW_VER="$(claude --version 2>/dev/null </dev/null | head -n 1)" || RAW_VER=""
    FIRST=""
    if [ -n "$RAW_VER" ]; then
        read -r FIRST _REST <<EOF
$RAW_VER
EOF
    fi
    FIRST="${FIRST#v}"
    case "$FIRST" in
        ""|*[!0-9.]*|.*|*.|*..*) ;;
        *.*.*)
            # exactly three numeric components
            REST="${FIRST#*.}"
            case "${REST#*.}" in
                *.*) ;;
                *)
                    VER_VALUE="$FIRST"
                    if version_ge "$FIRST" "$MIN_VERSION"; then
                        VER_STATUS="ok"
                    else
                        VER_STATUS="old"
                    fi
                    ;;
            esac
            ;;
    esac
fi

# ---------------------------------------------------------------------------
# Trust (one value only; jq is required)
# ---------------------------------------------------------------------------
TRUST="unknown"
CLAUDE_JSON="${HOME:-}/.claude.json"
if [ "$HAVE_JQ" = "1" ] && [ -n "${HOME:-}" ] && [ -f "$CLAUDE_JSON" ]; then
    T_RAW="$(jq -r --arg r "$ROOT" '(.projects[$r] | if type == "object" and has("hasTrustDialogAccepted") then .hasTrustDialogAccepted else "absent" end) | tostring' "$CLAUDE_JSON" 2>/dev/null)" || T_RAW=""
    case "$T_RAW" in
        true) TRUST="yes" ;;
        false) TRUST="no" ;;
        *) TRUST="unknown" ;;
    esac
fi

# ---------------------------------------------------------------------------
# Settings (settings.json + settings.local.json, merged by OR)
# ---------------------------------------------------------------------------
S_FILES=""
for f in "$ROOT/.claude/settings.json" "$ROOT/.claude/settings.local.json"; do
    if [ -f "$f" ]; then
        S_FILES="$S_FILES
$f"
    fi
done

HAS_DEPLOY=0
HAS_HEAL=0
HAS_BASEREF=0
SET_STATUS="unknown"
SET_ITEMS=""

if [ -n "$S_FILES" ]; then
    OLD_IFS="$IFS"
    IFS='
'
    set -f
    for f in $S_FILES; do
        if [ "$HAVE_JQ" = "1" ]; then
            J_OUT="$(jq -r '[
                ([.hooks | objects | .PreToolUse | arrays | .[] | objects | .hooks | arrays | .[] | objects | .command | strings | select(contains("deploy-guard.sh"))] | length > 0),
                ([.hooks | objects | .PreToolUse | arrays | .[] | objects | .hooks | arrays | .[] | objects | .command | strings | select(contains("heal-merge-guard.sh"))] | length > 0),
                ([.worktree | objects | .baseRef] | any(. == "head"))
              ] | map(tostring) | join(" ")' "$f" 2>/dev/null)" || J_OUT=""
            J_A=""; J_B=""; J_C=""
            IFS=' ' read -r J_A J_B J_C <<EOJ
$J_OUT
EOJ
            if [ "$J_A" = "true" ]; then HAS_DEPLOY=1; fi
            if [ "$J_B" = "true" ]; then HAS_HEAL=1; fi
            if [ "$J_C" = "true" ]; then HAS_BASEREF=1; fi
        else
            # Without jq: the script name must sit on a "command" line, in a file that has PreToolUse.
            if grep -F -q '"PreToolUse"' "$f" 2>/dev/null; then
                if grep -E -q '"command"[[:space:]]*:.*deploy-guard\.sh' "$f" 2>/dev/null; then HAS_DEPLOY=1; fi
                if grep -E -q '"command"[[:space:]]*:.*heal-merge-guard\.sh' "$f" 2>/dev/null; then HAS_HEAL=1; fi
            fi
            if grep -E -q '"baseRef"[[:space:]]*:[[:space:]]*"head"' "$f" 2>/dev/null; then HAS_BASEREF=1; fi
        fi
    done
    set +f
    IFS="$OLD_IFS"

    if [ "$HAS_DEPLOY" = "0" ]; then SET_ITEMS="deploy-guard"; fi
    if [ "$HAS_HEAL" = "0" ]; then
        if [ -n "$SET_ITEMS" ]; then SET_ITEMS="$SET_ITEMS,heal-merge-guard"; else SET_ITEMS="heal-merge-guard"; fi
    fi
    if [ "$HAS_BASEREF" = "0" ]; then
        if [ -n "$SET_ITEMS" ]; then SET_ITEMS="$SET_ITEMS,baseRef"; else SET_ITEMS="baseRef"; fi
    fi
    if [ -z "$SET_ITEMS" ]; then
        SET_STATUS="ok"
    else
        SET_STATUS="missing"
    fi
fi

# ---------------------------------------------------------------------------
# Output
# ---------------------------------------------------------------------------
if [ "$MODE" = "json" ]; then
    if [ "$VER_STATUS" = "unknown" ]; then
        V_JSON='{"status":"unknown","value":null}'
    else
        V_JSON="{\"status\":\"$VER_STATUS\",\"value\":\"$VER_VALUE\"}"
    fi
    ITEMS_JSON=""
    if [ -n "$SET_ITEMS" ]; then
        OLD_IFS="$IFS"
        IFS=','
        set -f
        for it in $SET_ITEMS; do
            if [ -z "$ITEMS_JSON" ]; then ITEMS_JSON="\"$it\""; else ITEMS_JSON="$ITEMS_JSON,\"$it\""; fi
        done
        set +f
        IFS="$OLD_IFS"
    fi
    printf '{"version":%s,"trust":"%s","settings":{"status":"%s","items":[%s]}}\n' \
        "$V_JSON" "$TRUST" "$SET_STATUS" "$ITEMS_JSON"
    exit 0
fi

case "$VER_STATUS" in
    ok) V_TXT="version=$VER_VALUE ok" ;;
    old) V_TXT="version=$VER_VALUE old" ;;
    *) V_TXT="version=unknown" ;;
esac
case "$SET_STATUS" in
    ok) S_TXT="settings=ok" ;;
    missing) S_TXT="settings=missing:$SET_ITEMS" ;;
    *) S_TXT="settings=unknown" ;;
esac
printf '[aod] enforcement: %s \302\267 trust=%s \302\267 %s\n' "$V_TXT" "$TRUST" "$S_TXT"

if [ "$VER_STATUS" = "old" ]; then
    printf '[aod]   version: Claude Code %s is older than %s; the native hooks and worktree isolation need %s or newer. Upgrade Claude Code.\n' \
        "$VER_VALUE" "$MIN_VERSION" "$MIN_VERSION"
fi
if [ "$TRUST" = "no" ]; then
    printf '[aod]   trust: reviewer guard and return check are OFF in an untrusted workspace. Open this folder interactively once and accept the trust dialog.\n'
fi
if [ "$SET_STATUS" != "ok" ]; then
    printf '[aod]   settings: add this to .claude/settings.json (AOD never edits it):\n'
    SNIPPET=""
    for c in "$ROOT/.claude/hooks/settings-snippet.json" "$SCRIPT_DIR/../../../.claude/hooks/settings-snippet.json"; do
        if [ -f "$c" ]; then
            SNIPPET="$c"
            break
        fi
    done
    if [ -n "$SNIPPET" ]; then
        cat "$SNIPPET"
    else
        printf '[aod]   (snippet file .claude/hooks/settings-snippet.json not found)\n'
    fi
fi
exit 0
