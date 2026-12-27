#!/usr/bin/env bash

# run-stage-check.sh — is Define or Plan of one feature done? (Feature 214).
#
# ENTRY POINT with subcommands. Read-only: it decides from the frontmatter on
# disk and never writes a file. Bash 3.2 compatible (macOS default); POSIX awk
# only (BSD awk on macOS, busybox awk in CI).
#
# Contract: specs/214-align-aod-run/contracts/stage-check.md
# Approval rules: those of /aod.define (1.2) and /aod.plan (1.3); where they and
# this script could differ, the commands decide.
#
# Usage (run from the repo root):
#   run-stage-check.sh define <NNN>
#   run-stage-check.sh plan   <NNN>
# No result depends on the governance tier: /aod.define approves a PRD without an
# architect_signoff, and an approved PRD is not reopened for the Full tier
# (constitution, Governance Tiers).
#
# owner_acceptance counts only as a map of plain `key: value` pairs with one
# `decision`, exactly `accepted` or `auto-accepted`. No key, null, `~` or empty is
# `none`; anything else is result=unreadable, so it is never taken for the owner's
# acceptance.
#
# Stdout, one key=value line (values contain no spaces; prd= is define only):
#   stage=<define|plan> result=<r> dir=<d|-> [prd=<p|->]
#   acceptance=<accepted|auto-accepted|none> pending=<file:key:status,...|->
# In pending, <file> is the base name (spec.md, the PRD's file name, plan.md,
# tasks.md) and a missing or null status reads `null`.
# Messages for a person go to stderr.
#
# Exit codes:
#   0   result=pass
#   1   not done (every other result but the two below)
#   2   usage error, or result=ambiguous|unreadable

set -u
export LC_ALL=C

_RSC_PRD_DIR="docs/product/02_PRD"
_RSC_NO_FM="no frontmatter that can be read"
_RSC_BAD_ACC="owner_acceptance must read decision: accepted or decision: auto-accepted"

# Frontmatter reader. Prints `ok=1` plus one key=value line per fact, and only
# when line 1 opens a frontmatter block that a second `---` line closes. A
# sign-off is `-` when there is none (no key, or `null` on one line) and `null`
# when it is there without a status.
# shellcheck disable=SC2016  # awk program: nothing in it is for the shell
_RSC_AWK='
function clean(v) {
    sub(/^[ \t]+/, "", v)
    sub(/^#.*$/, "", v)
    sub(/[ \t]+#.*$/, "", v)
    sub(/[ \t]+$/, "", v)
    if (length(v) > 1 && substr(v, 1, 1) == substr(v, length(v)) &&
        (substr(v, 1, 1) == "\"" || substr(v, 1, 1) == "\047"))
        v = substr(v, 2, length(v) - 2)
    return v
}
# One field of an inline map. Quoted strings go first: a note can name any status.
function field(map, name) {
    gsub(/"([^"\\]|\\.)*"/, "", map)
    sub(/".*$/, "", map)
    if (!match(map, "[{,][ \t]*" name ":[ \t]*")) return ""
    map = substr(map, RSTART + RLENGTH)
    sub(/[,}].*$/, "", map)
    return clean(map)
}
# owner_acceptance is read by allowlist. pair() takes one `key: value` off the front
# of `rest`: a bare key, then a bare value or a whole quoted string, so nothing
# inside a value is ever read as syntax.
function pair(    name, val) {
    if (!match(rest, /^[A-Za-z_][A-Za-z0-9_-]*:[ \t]+/)) return 0
    name = substr(rest, 1, index(rest, ":") - 1)
    rest = substr(rest, RLENGTH + 1)
    if (!match(rest, /^"([^"\\]|\\.)*"/) && !match(rest, "^\047[^\047]*\047") &&
        !match(rest, /^[A-Za-z0-9_~.+-]([A-Za-z0-9_~.+ \t-]*[A-Za-z0-9_~.+-])?/)) return 0
    val = substr(rest, 1, RLENGTH)
    rest = substr(rest, RLENGTH + 1)
    if (name == "decision") {
        if (decisions++) bad = 1
        decision = val ~ "^[\"\047]" ? substr(val, 2, length(val) - 2) : val
    }
    return 1
}
# Is the whole line one map of such pairs, closed, with at most a comment after it?
function inline_map(map) {
    rest = map
    sub(/^[{][ \t]*/, "", rest)
    while (pair()) {
        if (rest ~ /^[ \t]*[}]([ \t]+#.*|[ \t]*)$/) return 1
        if (!sub(/^[ \t]*,[ \t]*/, "", rest)) return 0
    }
    return 0
}
{ gsub(/\r/, "") }
NR == 1 { if ($0 !~ /^---[ \t]*$/) exit; next }
/^---[ \t]*$/ { closed = 1; exit }
/^[^ \t#]/ {
    wasblock = block
    block = ""; role = ""
    if ($0 ~ /^triad:/) block = "triad"
    else if ($0 ~ /^prd:/) block = "prd"
    else if ($0 ~ /^prd_reference:/) ref = clean(substr($0, 15))
    else if ($0 ~ "^[\"\047]?owner_acceptance[\"\047]?[ \t]*:") {
        if (keys++) bad = 1
        # A quoted key, or a space before the colon.
        if ($0 !~ /^owner_acceptance:/) { accepted = bad = 1; next }
        v = substr($0, 18)
        sub(/^[ \t]+/, "", v)
        if (v ~ /^[{]/) { accepted = 1; if (!inline_map(v)) bad = 1 }
        else {
            v = clean(v)
            if (v == "") { block = "acceptance"; indent = 0 }
            else if (v !~ /^(~|null|Null|NULL)$/) accepted = 1
        }
    }
    # A list at column one under the key is a value too.
    else if (wasblock == "acceptance" && /^-/) accepted = bad = 1
    next
}
# The block form: every child line is one pair, all at the indentation of the first.
# A deeper line would continue the value above it, so it is not accepted either.
block == "acceptance" && /^[ \t]+[^ \t#]/ {
    accepted = 1
    match($0, /^[ \t]+/)
    if (!indent) indent = RLENGTH
    if (RLENGTH != indent) bad = 1
    rest = substr($0, RLENGTH + 1)
    if (!pair() || rest !~ /^([ \t]+#.*|[ \t]*)$/) bad = 1
    next
}
block == "prd" && /^  type:/ { type = clean(substr($0, 8)) }
block == "triad" && /^  [^ \t#]/ {
    role = ""
    if ($0 !~ /^  (pm|architect|techlead)_signoff:/) next
    role = $0
    sub(/^  /, "", role)
    sub(/_signoff:.*$/, "", role)
    v = $0
    sub(/^  [a-z]+_signoff:[ \t]*/, "", v)
    seen[role] = 0
    if (v ~ /^[{]/) { status[role] = field(v, "status"); seen[role] = 1 }
    else if (clean(v) == "null") { status[role] = "-"; seen[role] = 1 }
    else status[role] = ""
    next
}
block == "triad" && role != "" && !seen[role] && /^    status:/ {
    status[role] = clean(substr($0, 12))
    seen[role] = 1
}
function verdict(r) {
    if (!(r in status)) return "-"
    if (status[r] == "") return "null"
    return status[r]
}
END {
    if (!closed) exit 3
    print "ok=1"
    print "ref=" (ref == "null" ? "" : ref)
    known = !bad && (decision == "accepted" || decision == "auto-accepted")
    print "acceptance=" (!accepted ? "none" : known ? decision : "invalid")
    print "type=" tolower(type)
    print "pm=" verdict("pm")
    print "architect=" verdict("architect")
    print "techlead=" verdict("techlead")
}
'

_rsc_usage() {
    echo "[aod] run-stage-check: $1" >&2
    echo "usage: run-stage-check.sh define <NNN> | plan <NNN>" >&2
    exit 2
}

# Sets FM_* from the frontmatter of $1. Returns 1 when it cannot be read.
_rsc_read() {
    local k v ok=0
    FM_REF="" FM_ACC="none" FM_TYPE="" FM_PM="-" FM_ARCH="-" FM_TL="-"
    [ -f "$1" ] && [ -r "$1" ] || return 1
    while IFS='=' read -r k v; do
        case "$k" in
            ok) ok=1 ;;
            ref) FM_REF="$v" ;;
            acceptance) FM_ACC="$v" ;;
            type) FM_TYPE="$v" ;;
            pm) FM_PM="$v" ;;
            architect) FM_ARCH="$v" ;;
            techlead) FM_TL="$v" ;;
        esac
    done < <(awk "$_RSC_AWK" < "$1")
    [ "$ok" = 1 ]
}

# Prints the result line and exits with the code that belongs to the result.
_rsc_emit() {
    local prd=""
    [ "$STAGE" = define ] && prd=" prd=${PRD//[[:space:]]/_}"
    printf 'stage=%s result=%s dir=%s%s acceptance=%s pending=%s\n' \
        "$STAGE" "$1" "${DIR//[[:space:]]/_}" "$prd" "$ACCEPTANCE" "${PENDING//[[:space:]]/_}"
    case "$1" in
        pass) exit 0 ;;
        ambiguous|unreadable) exit 2 ;;
        *) exit 1 ;;
    esac
}

_rsc_unreadable() {
    echo "[aod] run-stage-check: $1: $2" >&2
    _rsc_emit unreadable
}

_rsc_ambiguous() {
    echo "[aod] run-stage-check: more than one $1 for #$NNN:" >&2
    shift
    printf '  %s\n' "$@" >&2
    _rsc_emit ambiguous
}

# Sets DIR to the one specs/{NNN}-*/ directory, `-` when there is none.
_rsc_find_dir() {
    local d
    local found=()
    for d in specs/"$NNN"-*/; do
        [ -d "$d" ] && found[${#found[@]}]="${d%/}"
    done
    [ "${#found[@]}" -gt 1 ] && _rsc_ambiguous "specs directory" "${found[@]}"
    [ "${#found[@]}" -eq 1 ] && DIR="${found[0]}"
}

# Files one required sign-off. $1 file name, $2 role, $3 status.
_rsc_signoff() {
    local status="$3"
    case "$status" in
        APPROVED|APPROVED_WITH_CONCERNS|BLOCKED_OVERRIDDEN) return ;;
        -) status=null ;;
    esac
    status=${status//[!A-Za-z0-9_-]/_}
    [ "$PENDING" = - ] && PENDING="" || PENDING="$PENDING,"
    PENDING="$PENDING$1:$2_signoff:$status"
    case "$status" in
        BLOCKED) HAS_BLOCKED=1 ;;
        CHANGES_REQUESTED) HAS_REJECTED=1 ;;
        *) HAS_UNREVIEWED=1 ;;
    esac
}

# The results that the sign-offs filed so far decide.
_rsc_verdicts() {
    [ "$HAS_BLOCKED" = 1 ] && _rsc_emit blocked
    [ "$HAS_REJECTED" = 1 ] && _rsc_emit rejected
    [ "$HAS_UNREVIEWED" = 1 ] && _rsc_emit not_reviewed
}

_rsc_define() {
    local spec="" spec_why="" ref="" bad_ref="" name f spec_pm="-"
    local prds=()

    _rsc_find_dir
    if [ "$DIR" != - ] && [ -e "$DIR/spec.md" ]; then
        spec="$DIR/spec.md"
        if _rsc_read "$spec"; then
            ref="$FM_REF" spec_pm="$FM_PM"
            if [ "$FM_ACC" = invalid ]; then spec_why="$_RSC_BAD_ACC"; else ACCEPTANCE="$FM_ACC"; fi
        else
            spec_why="$_RSC_NO_FM"
        fi
    fi

    # The reference is checked before it is used as a path.
    if [ -n "$ref" ]; then
        name=${ref#"$_RSC_PRD_DIR/"}
        case "$name" in
            "$ref"|*[!A-Za-z0-9._-]*) bad_ref="$ref" ;;
            *.md) [ -e "$ref" ] && PRD="$ref" ;;
            *) bad_ref="$ref" ;;
        esac
    fi

    if [ "$PRD" = - ]; then
        for f in "$_RSC_PRD_DIR/$NNN"-*.md; do
            [ -e "$f" ] && prds[${#prds[@]}]="$f"
        done
        [ "${#prds[@]}" -gt 1 ] && _rsc_ambiguous "PRD" "${prds[@]}"
        [ "${#prds[@]}" -eq 1 ] && PRD="${prds[0]}"
    fi

    [ -z "$spec_why" ] || _rsc_unreadable "$spec" "$spec_why"
    [ -z "$bad_ref" ] || _rsc_unreadable "$spec" "prd_reference is not a PRD file name: $bad_ref"
    if [ "$PRD" != - ]; then
        _rsc_read "$PRD" || _rsc_unreadable "$PRD" "$_RSC_NO_FM"
    fi

    [ "$PRD" != - ] || _rsc_emit no_prd
    [ -n "$spec" ] || _rsc_emit no_spec

    name=${PRD##*/}
    _rsc_signoff spec.md pm "$spec_pm"
    _rsc_signoff "$name" pm "$FM_PM"
    case "$FM_ARCH" in
        -|null) ;;
        *) _rsc_signoff "$name" architect "$FM_ARCH" ;;
    esac
    _rsc_verdicts

    case "$FM_ARCH" in
        -|null)
            if [ "$FM_TYPE" = infrastructure ]; then
                _rsc_signoff "$name" architect null
                _rsc_emit missing_signoff
            fi
            ;;
    esac

    [ "$ACCEPTANCE" != none ] || _rsc_emit not_accepted
    _rsc_emit pass
}

_rsc_plan() {
    local plan="" tasks="" plan_pm="-" plan_arch="-" plan_tl="-"

    _rsc_find_dir
    if [ "$DIR" != - ]; then
        [ -e "$DIR/plan.md" ] && plan="$DIR/plan.md"
        [ -e "$DIR/tasks.md" ] && tasks="$DIR/tasks.md"
    fi
    if [ -n "$plan" ]; then
        _rsc_read "$plan" || _rsc_unreadable "$plan" "$_RSC_NO_FM"
        [ "$FM_ACC" != invalid ] || _rsc_unreadable "$plan" "$_RSC_BAD_ACC"
        ACCEPTANCE="$FM_ACC" plan_pm="$FM_PM" plan_arch="$FM_ARCH" plan_tl="$FM_TL"
    fi
    if [ -n "$tasks" ]; then
        _rsc_read "$tasks" || _rsc_unreadable "$tasks" "$_RSC_NO_FM"
    fi

    [ -n "$plan" ] || _rsc_emit no_plan
    [ -n "$tasks" ] || _rsc_emit no_tasks

    _rsc_signoff plan.md pm "$plan_pm"
    _rsc_signoff plan.md architect "$plan_arch"
    # A plan.md from before #212 has no team-lead sign-off.
    [ "$plan_tl" = - ] || _rsc_signoff plan.md techlead "$plan_tl"
    _rsc_signoff tasks.md pm "$FM_PM"
    _rsc_signoff tasks.md architect "$FM_ARCH"
    _rsc_signoff tasks.md techlead "$FM_TL"
    _rsc_verdicts

    [ "$ACCEPTANCE" != none ] || _rsc_emit not_accepted
    _rsc_emit pass
}

STAGE="${1:-}"
NNN="${2:-}"
case "$STAGE" in
    define|plan) ;;
    *) _rsc_usage "unknown subcommand: ${STAGE:-(none)}" ;;
esac
case "$NNN" in
    ''|*[!0-9]*) _rsc_usage "the issue number must be digits only: ${NNN:-(none)}" ;;
esac
[ "$#" -eq 2 ] || _rsc_usage "unexpected arguments"
while [ "${#NNN}" -gt 3 ] && [ "${NNN#0}" != "$NNN" ]; do NNN=${NNN#0}; done
while [ "${#NNN}" -lt 3 ]; do NNN="0$NNN"; done

DIR=- PRD=- ACCEPTANCE=none PENDING=-
HAS_BLOCKED=0 HAS_REJECTED=0 HAS_UNREVIEWED=0

"_rsc_$STAGE"
