#!/usr/bin/env bash
# delivery-cost.sh - cost block (tokens, USD, coverage) for one feature branch, from the
# local Claude Code transcripts. Read-only and content-blind: only counts, token totals,
# model ids and dates are ever printed; never a path, session id, cwd or message text.
#
# Usage:
#   delivery-cost.sh --branch NNN-slug [--until YYYY-MM-DD|YYYY-MM-DDTHH:MM:SSZ] [--at-deliver]
#                    [--section all|cost|rounds|settings] [--repo DIR]
#
#   --branch      required; must match ^[0-9]+-[A-Za-z0-9._/-]+$ (it is embedded in a grep pattern)
#   --until       hand-run cut-off (UTC); a bare date means the end of that day
#   --at-deliver  cut-off is now; never prompts; exits 0 once the arguments validate
#   --section     print only part of the block (tests and debugging); default all
#   --repo        repo root (default: git rev-parse --show-toplevel); not canonicalized
#
# Transcript root: ${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects
#
# Exit codes:
#   0  block printed (it may hold "not captured" rows); under --at-deliver always 0 once the
#      arguments validate (a usage error still exits 2; a HUP/INT/TERM exits 1)
#   2  usage error: missing or malformed --branch, bad --until, both cut-off flags, bad
#      --section, unknown flag
#   3  hand run only: jq not found, or the repo is not found
#
# Contract: specs/215-delivery-cost-row/contracts/delivery-cost-cli.md (and cost-block.md).
# All transcript-format knowledge lives in one jq function, line_view (written to a scratch
# file below); nothing else touches raw lines. Every jq/find/grep/xargs call that touches
# transcripts sends stderr to /dev/null, and the only warnings are the fixed closed list
# in warn(). Writes nothing but mktemp scratch files, removed by a trap.
#
# Stages (later tasks plug in where marked; --section rounds skips all but resolve_repo):
#   parse_args -> validate -> resolve_repo -> resolve_prd -> resolve_cutoff -> floor_days
#   -> list_files -> prefilter (two concurrent scans) -> close_families -> map_stage
#   -> reduce_records (T009 reduce + T010 pricing: one jq program, reduce.jq)
#
# Bash 3.2 compatible (macOS /bin/bash): no declare -A, mapfile/readarray, ${x,,}, |&.
# busybox find/xargs compatible: short options only; xargs status is never consulted.

LC_ALL=C
export LC_ALL
set -u

# ---- constants ---------------------------------------------------------------
SELF_DIR=$(cd -- "$(dirname -- "$0")" 2>/dev/null && pwd)
BRANCH_RE='^[0-9]+-[A-Za-z0-9._/-]+$'
UNTIL_RE='^[0-9]{4}-[0-9]{2}-[0-9]{2}(T[0-9]{2}:[0-9]{2}:[0-9]{2}Z)?$'

# Fixed batch texts for xargs ... sh -c. Pattern, paths and dirs arrive as positional
# arguments, never interpolated into this text. Each batch writes its own mktemp file
# (parallel children sharing a stdout splice paths); the exit status is always 0.
#   $0 = output dir, $1 = fixed-string pattern, $2.. = files
BATCH='[ $# -gt 1 ] || exit 0; o=$(mktemp "$0/p.XXXXXX") || exit 0; p=$1; shift; grep -lF -- "$p" "$@" > "$o" 2>/dev/null; exit 0'
#   $0 = map dir, $1 = scratch dir (roots.json, cwd_ok.jq, line_view.jq), $2 = PRD reference, $3.. = files
MAPBATCH='[ $# -gt 2 ] || exit 0; o=$(mktemp "$0/m.XXXXXX") || exit 0; w=$1; prd=$2; shift 2
for f in "$@"; do
  c=$(jq -n -R --slurpfile roots "$w/roots.json" -f "$w/cwd_ok.jq" -- "$f" 2>/dev/null) || : > "$0/jqerr"
  [ "$c" = true ] || c=false
  grep -hF -- "\"type\":\"assistant\"" "$f" 2>/dev/null | jq -c -R --argjson cwd_ok "$c" --arg prd "$prd" -f "$w/line_view.jq" >> "$o" 2>/dev/null || : > "$0/jqerr"
done
exit 0'

# ---- helpers -----------------------------------------------------------------
# The closed warning list (contract, Output). Nothing else is ever written to stderr
# by this script except the usage line.
warn() {
    case "$1" in
        unparsable) printf 'warn: %s unparsable lines\n' "$2" >&2 ;;
        incomplete) printf 'warn: transcript scan incomplete\n' >&2 ;;
        serial)     printf 'warn: xargs -P unsupported; scanning serially\n' >&2 ;;
        gh)         printf 'warn: gh unavailable; close commit not looked up on GitHub\n' >&2 ;;
    esac
}

usage_error() {
    printf 'usage: delivery-cost.sh --branch NNN-slug [--until DATE|DATETIME] [--at-deliver] [--section all|cost|rounds|settings] [--repo DIR]\n' >&2
    exit 2
}

# fm_get FILE KEY: first value of KEY in the file's leading frontmatter (indentation allowed,
# quotes and CR stripped). Prints nothing when absent.
fm_get() {
    awk -v k="$2" '
        NR == 1 { if ($0 !~ /^---[[:space:]]*$/) exit; next }
        /^---[[:space:]]*$/ { exit }
        { s = $0; sub(/^[[:space:]]+/, "", s)
          if (index(s, k ":") == 1) { v = substr(s, length(k) + 2); sub(/^[[:space:]]+/, "", v); print v; exit } }
    ' "$1" 2>/dev/null | tr -d "\"'\r" | sed 's/[[:space:]]*$//'
}

# ---- review rounds drafter (--section rounds; contracts/round-pattern.md) ----------------
# Reads only the YAML frontmatter *_signoff keys of the PRD and specs/<branch>/*.md; prints
# counts and verdict marks, never note text. POSIX ERE in POSIX awk (no \b, \s, \d; busybox
# awk compatible). Two awk programs: PARSE (one file -> one record per sign-off:
# artifact, reviewer, STATUS, count) and TOTAL (records -> the row value).
ENDASH=$(printf '\342\200\223')
IFS= read -r -d '' AWK_PARSE <<'AWK' || :
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function lastq(v, q,   i) { for (i = length(v); i > 0; i--) if (substr(v, i, 1) == q) return i; return 0 }
function setnote(v,   q, i) {
    hasnote = 1; unread = 0; note = ""
    v = trim(v)
    if (v ~ /^[>|][-+]?[ \t]*(#.*)?$/) { infold = 1; return }
    q = substr(v, 1, 1)
    if (q == "\"" || q == "'") {
        i = lastq(v, q)
        if (i < 2) { unread = 1; note = substr(v, 2) } else note = substr(v, 2, i - 2)
    } else note = v
}
# count(note, status): rules R1 to R6 of round-pattern.md, first match wins.
function count(n, st,   n2, s, tok, rest, after, num, hi, ncr, seen, r3, i, sent, t, nums, r) {
    if (hasnote == 0 || unread || n == "") return "?"
    n = tolower(n); st = tolower(st)
    n2 = n; gsub(EN, "-", n2)
    if (match(n2, RANGE)) {
        tok = substr(n2, RSTART, RLENGTH); after = substr(n2, RSTART + RLENGTH)
        gsub(/[^0-9]+/, " ", tok); split(trim(tok), nums, " ")
        i = index(after, ". "); sent = (i > 0 ? substr(after, 1, i - 1) : after)
        if (match(sent, "changes_requested")) {
            t = substr(sent, RSTART + RLENGTH)
            if (match(t, THEN)) {
                t = substr(t, RSTART + RLENGTH)
                if (index(t, "approved") > 0 || index(t, "blocked_overridden") > 0) {
                    r = nums[2] - 1; return (r < 0 ? 0 : r)
                }
            }
        }
        return "?"
    }
    s = n; hi = -1; ncr = 0; r3 = 0
    while (match(s, RN)) {
        tok = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
        sub(/^.*round /, "", tok); num = tok + 0
        if (num > hi) hi = num
        if (rest ~ /^:? changes_requested/ && !(num in seen)) { seen[num] = 1; ncr++ }
        if (num >= 2 && substr(rest, 1, 2) == " (") {
            i = index(rest, ")"); t = (i > 0 ? substr(rest, 1, i) : rest)
            if (index(t, "amendment") > 0) r3 = 1
        }
        s = rest
    }
    if (hi >= 0) {
        if (r3) return ncr
        r = hi - 1; if (ncr > r) r = ncr
        return (r < 0 ? 0 : r)
    }
    if (st == "approved" || st == "approved_with_concerns" || st == "blocked_overridden") return 0
    return "?"
}
function emit(   k, lb, st) {
    if (key == "") return
    lb = key; sub(/_signoff$/, "", lb)
    if (lb == "pm") lb = "PM"; else if (lb == "architect") lb = "Arch"; else if (lb == "techlead") lb = "TL"
    st = (status == "" ? "?" : toupper(status))
    printf "%s\t%s\t%s\t%s\n", art, lb, st, count(note, status)
    key = ""; infold = 0
}
# inline map: status is the token after "status:" outside the quoted notes; notes runs from
# the first quote after "notes:" to the last matching quote on the line.
function inline(r,   ni, v, q, h, tl, tok, s2) {
    hasnote = 0; unread = 0; note = ""; h = r; tl = ""
    ni = index(r, "notes:")
    if (ni > 0) {
        h = substr(r, 1, ni - 1)
        v = trim(substr(r, ni + 6)); q = substr(v, 1, 1)
        if (q == "\"" || q == "'") tl = substr(v, lastq(v, q) + 1)
        else sub(/}[ \t]*(#.*)?$/, "", v)
        setnote(v)
    }
    s2 = h " " tl
    if (match(s2, /status:[ \t]*["']?[A-Za-z_]+/)) {
        tok = substr(s2, RSTART, RLENGTH); sub(/^status:[ \t]*["']?/, "", tok); status = tok
    }
}
function handle(L,   nb, ind, s, k, rest, v) {
    nb = (L !~ /^[ \t]*$/)
    ind = (match(L, /[^ ]/) ? RSTART - 1 : 0)
    if (infold) {
        if (!nb) return
        if (ind > notesind) { note = note (note == "" ? "" : " ") trim(L); return }
        infold = 0
    }
    if (!nb || L ~ /^[ \t]*#/) return
    if (key != "" && ind <= keyind) emit()
    if (key != "") {
        s = trim(L)
        if (s ~ /^status:/) { v = substr(s, 8); if (match(v, /[A-Za-z_]+/)) status = substr(v, RSTART, RLENGTH) }
        else if (s ~ /^notes:/) { notesind = ind; setnote(substr(s, 7)) }
        return
    }
    if (L ~ /^[ ]*[A-Za-z0-9_]+_signoff:/) {
        s = trim(L); k = s; sub(/:.*/, "", k)
        rest = trim(substr(s, length(k) + 2))
        key = k; keyind = ind; status = ""; note = ""; hasnote = 0; unread = 0; infold = 0
        if (rest == "" || rest ~ /^#/) return
        if (substr(rest, 1, 1) == "{") { inline(rest); emit(); return }
        key = ""
    }
}
BEGIN { EN = en; RN = "(^|[^a-z0-9-])round [0-9]+"; RANGE = "(^|[^a-z0-9-])rounds [0-9]+ ?- ?[0-9]+"; THEN = "(^|[^a-z])then([^a-z]|$)" }
{ sub(/\r$/, "") }
NR == 1 { if ($0 !~ /^---[ \t]*$/) exit; next }
/^---[ \t]*$/ { emit(); exit }
{ handle($0) }
END { emit() }
AWK
IFS= read -r -d '' AWK_TOTAL <<'AWK' || :
BEGIN { FS = "\t"; split("PRD spec plan tasks", rk, " ") }
$1 == "#prd" { prdn = $2 + 0; next }
{
    a = $1
    if (!(a in seen)) { seen[a] = 1; order[++na] = a }
    nv++; st = $3; m = "?"
    if (st == "APPROVED") m = "✓"
    else if (st == "APPROVED_WITH_CONCERNS") m = "⚠"
    else if (st == "BLOCKED_OVERRIDDEN") m = "↺"
    else if (st == "CHANGES_REQUESTED" || st == "BLOCKED") m = "✗"
    fin[a] = fin[a] (fin[a] == "" ? "" : " ") $2 " " m
    if ($4 != "?") { v = $4 + 0; if (!(a in best) || v > best[a]) best[a] = v }
}
function pl(n, w) { return n " " w (n == 1 ? "" : "s") }
function add(a,   c) {
    if (a in best) { c = best[a]; sum += c } else { c = "?"; unk = 1 }
    s1 = s1 (s1 == "" ? "" : " · ") a " " c
    s2 = s2 (s2 == "" ? "" : "; ") a " " fin[a]
    done[a] = 1
}
END {
    if (na == 0) { print "no sign-offs found — totals: 0 artifacts, 0 verdicts, 0 rounds; " ckpt " [derived]"; exit }
    for (i = 1; i <= 4; i++) if (rk[i] in seen) add(rk[i])
    for (i = 1; i <= na; i++) if (!(order[i] in done)) add(order[i])
    print s1 " — final: " s2 " — totals: " pl(na, "artifact") ", " pl(nv, "verdict") ", " pl(sum + 0, "round") (unk ? " +?" : "") \
        (prdn > 1 ? "; PRD files read: " prdn : "") "; " ckpt " [derived]"
}
AWK

# rounds_parse ART FILE: records of one file (stderr dropped: the warning list is closed).
# The label is cut to a safe charset: a file name must not break the row or carry a mention.
rounds_parse() { awk -v art="$(printf '%s' "$1" | LC_ALL=C tr -cd 'A-Za-z0-9._-')" -v en="$ENDASH" "$AWK_PARSE" "$2" 2>/dev/null; }

# rounds_records: every sign-off record for the branch, then the "#prd<TAB>N" count line.
# PRD: prd_reference of the first spec.md when it names an existing repo-relative file, else
# every docs/product/02_PRD/NNN-*.md. Specs: specs/<branch>/*.md, else specs/NNN-*/*.md.
rounds_records() {
    local nnn=${BRANCH%%-*} f d a ref="" prdn=0 specdirs="" any=0 base
    for f in "$REPO/specs/$BRANCH"/*.md; do [ -f "$f" ] && { any=1; break; }; done
    if [ "$any" -eq 1 ]; then
        specdirs="$REPO/specs/$BRANCH"
    else
        for d in "$REPO"/specs/"$nnn"-*; do [ -d "$d" ] && specdirs="$specdirs$d"$'\n'; done
    fi
    while IFS= read -r d; do
        [ -n "$d" ] && [ -f "$d/spec.md" ] && { ref=$(fm_get "$d/spec.md" prd_reference); break; }
    done <<< "$specdirs"
    case "$ref" in /*|*..*) ref="" ;; esac
    if [ -n "$ref" ] && [ -f "$REPO/$ref" ]; then
        prdn=1; rounds_parse PRD "$REPO/$ref"
    else
        for f in "$REPO"/docs/product/02_PRD/"$nnn"-*.md; do
            [ -f "$f" ] && { prdn=$((prdn + 1)); rounds_parse PRD "$f"; }
        done
    fi
    while IFS= read -r d; do
        [ -n "$d" ] || continue
        for f in "$d"/*.md; do
            [ -f "$f" ] || continue
            base=${f##*/}; a=${base%.md}
            rounds_parse "$a" "$f"
        done
    done <<< "$specdirs"
    printf '#prd\t%s\n' "$prdn"
}

# rounds_ckpts: AC-2.3. The final verdict of each local checkpoint results file for this
# feature, read from the file CONTENTS: the last STATUS:/Status:/Verdict: line (markdown
# emphasis and heading marks tolerated) whose token is a known verdict. A file name only
# selects the candidate (feature number and a cp/cpw<N>/checkpoint segment); it is never read for
# a verdict or a round count. Content-blind: prints only "<file base name> <verdict token>".
# No candidate, or none with a readable verdict: "checkpoints: not captured".
rounds_ckpts() {
    local nnn=${BRANCH%%-*} f base v out=""
    for f in "$REPO"/.aod/results/*.md; do
        [ -f "$f" ] || continue
        base=${f##*/}; base=${base%.md}
        case "-$base-" in *-"$nnn"-*) ;; *) continue ;; esac
        case "-$base-" in *-cp-*|*-cpw[0-9]*|*-checkpoint-*) ;; *) continue ;; esac
        v=$(awk '{
            l = toupper($0); sub(/^[ \t#*>-]+/, "", l)
            if (!match(l, /^(STATUS|VERDICT)[*_ \t]*:[*_ \t]*/)) next
            l = substr(l, RLENGTH + 1)
            if (!match(l, /^[A-Z_]+/)) next
            l = substr(l, 1, RLENGTH)
            if (l == "APPROVED" || l == "APPROVED_WITH_CONCERNS" || l == "CHANGES_REQUESTED" || l == "BLOCKED" || l == "BLOCKED_OVERRIDDEN") v = l
        } END { print v }' "$f" 2>/dev/null)
        [ -n "$v" ] || continue
        base=$(printf '%s' "$base" | LC_ALL=C tr -cd 'A-Za-z0-9._-')
        out="$out${out:+, }$base $v"
    done
    if [ -n "$out" ]; then printf 'checkpoints: %s' "$out"; else printf 'checkpoints: not captured'; fi
}

# settings_cfg: the configured settings, one line: the table of the real models-sync.sh
# (header to the first blank line, ` *` template markers stripped) grouped into
# "model/effort: agents", groups and agents sorted. Any failure is the AC-3.2 fallback. Its
# stderr and its notes (after the blank line) are never passed through.
settings_cfg() {
    local nc='settings not captured: aod.models.yaml missing or invalid' t
    [ -n "$REPO" ] && [ -f "$SELF_DIR/models-sync.sh" ] || { printf '%s' "$nc"; return 0; }
    t=$(bash "$SELF_DIR/models-sync.sh" --show --root "$REPO" 2>/dev/null </dev/null) || { printf '%s' "$nc"; return 0; }
    t=$(printf '%s\n' "$t" | awk '
        NR == 1 { if ($1 != "Agent") exit; next }
        /^[ \t]*$/ { exit }
        { gsub(/ \*/, ""); for (i = 1; i <= 3; i++) gsub(/[^A-Za-z0-9._-]/, "", $i); print $2 "/" $3 "\t" $1 }' | LC_ALL=C sort | awk -F'\t' '
        $1 != k { out = out (out == "" ? "" : "; ") $1 ": " $2; k = $1; next }
        { out = out ", " $2 }
        END { print out }')
    if [ -n "$t" ]; then printf '%s' "$t"; else printf '%s' "$nc"; fi
}
# settings_row MODELS_SEEN EFFORT_SEEN: the Settings row. "effort seen" is labelled apart and
# omitted quietly when empty (FR-028).
settings_row() {
    local v; v=$(settings_cfg)
    if [ -n "$1" ]; then v="$v — models seen: $1"; fi
    if [ -n "$2" ]; then v="$v — effort seen: $2"; fi
    row "Settings" "$v"
}

# rounds_row: the Review rounds row. Needs no jq and no transcripts.
rounds_row() {
    if [ -z "$REPO" ] || [ ! -d "$REPO" ]; then
        row "Review rounds" "not captured: repo not found"; return 0
    fi
    row "Review rounds" "$(rounds_records | awk -v ckpt="$(rounds_ckpts)" "$AWK_TOTAL")"
}

# ---- 1. parse_args -----------------------------------------------------------
BRANCH=""; UNTIL=""; AT_DELIVER=0; SECTION="all"; REPO=""
while [ $# -gt 0 ]; do
    case "$1" in
        --branch)     [ $# -ge 2 ] || usage_error; BRANCH=$2; shift 2 ;;
        --until)      [ $# -ge 2 ] || usage_error; UNTIL=$2; shift 2 ;;
        --section)    [ $# -ge 2 ] || usage_error; SECTION=$2; shift 2 ;;
        --repo)       [ $# -ge 2 ] || usage_error; REPO=$2; shift 2 ;;
        --at-deliver) AT_DELIVER=1; shift ;;
        *)            usage_error ;;
    esac
done

# ---- 2. validate (exit 2) ----------------------------------------------------
[[ $BRANCH =~ $BRANCH_RE ]] || usage_error
case $BRANCH in *..*|*//*|*/) usage_error ;; esac
if [ -n "$UNTIL" ]; then
    [ "$AT_DELIVER" -eq 0 ] || usage_error
    [[ $UNTIL =~ $UNTIL_RE ]] || usage_error
    case "$UNTIL" in *T*) ;; *) UNTIL="${UNTIL}T23:59:59Z" ;; esac
    # Calendar check in bash (runs before the jq check): month 1-12, day within the month
    # (leap years), hour 0-23, minute and second 0-59.
    _y=$((10#${UNTIL:0:4})); _m=$((10#${UNTIL:5:2})); _d=$((10#${UNTIL:8:2}))
    case $_m in 1|3|5|7|8|10|12) _dim=31 ;; 4|6|9|11) _dim=30 ;;
        2) if [ $((_y % 4)) -eq 0 ] && { [ $((_y % 100)) -ne 0 ] || [ $((_y % 400)) -eq 0 ]; }; then _dim=29; else _dim=28; fi ;;
        *) usage_error ;; esac
    [ "$_d" -ge 1 ] && [ "$_d" -le "$_dim" ] || usage_error
    [ $((10#${UNTIL:11:2})) -le 23 ] && [ $((10#${UNTIL:14:2})) -le 59 ] && [ $((10#${UNTIL:17:2})) -le 59 ] || usage_error
fi
case "$SECTION" in all|cost|rounds|settings) ;; *) usage_error ;; esac

# ---- 3. resolve repo and dependencies (exit 3 by hand, fail-soft at deliver) --
# row LABEL VALUE: one markdown table row of the cost block.
row() { printf '| %s | %s |\n' "$1" "$2"; }
# The transcript rows (Tokens, Cost, Cost coverage) belong to --section all and cost; the
# Review rounds row to all and rounds.
want_cost() { [ "$SECTION" = all ] || [ "$SECTION" = cost ]; }
want_rounds() { [ "$SECTION" = all ] || [ "$SECTION" = rounds ]; }
want_settings() { [ "$SECTION" = all ] || [ "$SECTION" = settings ]; }
# not_captured REASON: the transcript rows in their not-captured form (cost-block.md); the
# Review rounds row still prints between Cost and Cost coverage, as it needs no transcripts.
not_captured() {
    if want_cost; then
        row "Tokens" "not captured: $1"
        row "Cost (API list-price equivalent)" "not captured: $1"
    fi
    if want_rounds; then rounds_row; fi
    if want_settings; then settings_row "" ""; fi
    if want_cost; then row "Cost coverage" "not captured: $1"; fi
}
soft_exit() { # reason; at-deliver never fails, a hand run exits 3
    if [ "$AT_DELIVER" -eq 1 ]; then
        not_captured "$1"
        exit 0
    fi
    exit 3
}
if [ -z "$REPO" ]; then
    REPO=$(git rev-parse --show-toplevel 2>/dev/null) || REPO=""
fi
[ -n "$REPO" ] && [ -d "$REPO" ] || soft_exit "repo not found"
# Rounds only: no jq, transcript scan, cut-off or git/gh lookups are needed.
if [ "$SECTION" = rounds ]; then rounds_row; exit 0; fi
command -v jq >/dev/null 2>&1 || soft_exit "jq not found"

ROOT="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"
case "$ROOT" in /*) ;; *) ROOT="$PWD/$ROOT" ;; esac   # every path is absolute (project dirs start with -)

W=$(mktemp -d "${TMPDIR:-/tmp}/delivery-cost.XXXXXX") || soft_exit "scratch dir unavailable"
trap 'rm -rf "$W"' EXIT
trap 'exit 1' HUP INT TERM

# ---- scratch files: the jq programs, read with -f, never interpolated into sh -c ----
# line_view: the only code that reads raw transcript lines. FR-009 fields only; the single
# content-adjacent field is the boolean prd_hit (Write/Edit/MultiEdit file_path ends with
# "/<prd reference>", from .input.file_path, else wireToolInputs[<block id>].file_path).
# It never raises: every field is type-guarded. The caller's grep is a coarse filter, so
# the top-level select(.type == "assistant") stays. Globals: $cwd_ok (bool), $prd (string).
cat > "$W/line_view.jq" <<'JQ'
def s: strings // null;
def num: if type == "number" then . else 0 end;
def numnull: if type == "number" then . else null end;
def prd_hit($m; $w):
  $prd != "" and
  ([ ($m.content | arrays | .[] | objects)
     | select(.type == "tool_use" and (.name == "Write" or .name == "Edit" or .name == "MultiEdit"))
     | (.id | strings) as $id
     | first(((.input | objects | .file_path | strings),
              (if ($w | type) == "object" then ($w[$id] | objects | .file_path | strings) else empty end)),
             empty)
     | select(endswith("/" + $prd)) ] | length > 0);
def line_view:
  select(.type == "assistant")
  | (.message | objects) as $m
  | (($m.usage | objects) // {}) as $u
  | (($u.cache_creation | objects) // {}) as $cc
  | {
      type: "assistant",
      branch: (.gitBranch | s),
      session: (.sessionId | s),
      side: (.isSidechain == true),
      ts: ((.timestamp | strings | .[0:19] + "Z") // null),
      key: ((($m.id | strings | select(length > 0)) // (.requestId | strings | select(length > 0))) // null),
      model: (($m.model | strings | select(. == "<synthetic>" or test("\\A[A-Za-z0-9][A-Za-z0-9._:-]{0,63}(@[0-9]{8})?\\z"))) // null),
      in: ($u.input_tokens | num),
      out: ($u.output_tokens | num),
      cr: ($u.cache_read_input_tokens | num),
      cw: ($u.cache_creation_input_tokens | num),
      cw5: ($cc.ephemeral_5m_input_tokens | numnull),
      cw1h: ($cc.ephemeral_1h_input_tokens | numnull),
      fast: ($u.speed != null and $u.speed != "standard"),
      web: ((($u.server_tool_use | objects | .web_search_requests | numbers) // 0) > 0),
      iter_other: ([ $u.iterations | arrays | .[] | objects | select(.type != "message") ] | length > 0),
      effort: (.effort | s),
      cwd_ok: $cwd_ok,
      prd_hit: prd_hit($m; .wireToolInputs)
    };
try (fromjson | line_view) catch {bad: true}
JQ

# cwd_ok: first top-level string .cwd of the raw file (any line type; a nested cwd never
# counts), true when equal to a root or under it (root + "/"). No string cwd at all prints
# nothing (the batch turns that into false). The value never leaves jq. Run as:
#   jq -n -R --slurpfile roots roots.json -f cwd_ok.jq -- FILE
cat > "$W/cwd_ok.jq" <<'JQ'
first(inputs | (try fromjson catch null) | objects | .cwd | strings) as $c
| any($roots[0][]; . as $r | $c == $r or ($c | startswith($r + "/")))
JQ

# ---- cwd guard roots: --repo, then every worktree (the first is the main worktree) ----
{ printf '%s\n' "$REPO"; git -C "$REPO" worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p'; } \
    | jq -R -s -c 'split("\n") | map(select(length > 0) | sub("/+$"; "")) | unique' > "$W/roots.json" 2>/dev/null

# ---- 4. resolve PRD reference (spec.md prd_reference, else docs/product/02_PRD/NNN-*.md) ----
NNN=${BRANCH%%-*}
SPEC="$REPO/specs/$BRANCH/spec.md"
if [ ! -f "$SPEC" ]; then
    SPEC=""
    for _f in "$REPO"/specs/"$NNN"-*/spec.md; do [ -f "$_f" ] && { SPEC=$_f; break; }; done
fi
PRD_REF=""
[ -n "$SPEC" ] && PRD_REF=$(fm_get "$SPEC" prd_reference)
case "$PRD_REF" in /*|*..*) PRD_REF="" ;; esac   # repo-relative only (same guard as the rounds drafter)
if [ -z "$PRD_REF" ]; then
    for _f in "$REPO"/docs/product/02_PRD/"$NNN"-*.md; do
        [ -f "$_f" ] && { PRD_REF="docs/product/02_PRD/${_f##*/}"; break; }
    done
fi
PRD_BASE=${PRD_REF##*/}

# ---- 5. resolve_cutoff -------------------------------------------------------
# --at-deliver: now. --until: the given time. Hand run without --until: the deliver close
# commit, matched on the subject only (never --grep: the squash commit body repeats the
# subject). Sources in order, first with a match wins, newest committer time within one:
# B, origin/B, git log --all, then GitHub (merged PRs for B, their commit headlines).
NOW=$(date -u +%Y-%m-%dT%H:%M:%SZ)
CLOSE_RE="^docs: close Feature 0*$((10#$NNN)) - update all documentation"
# local_close REF...: newest committer time (UTC) of a close-subject commit, or nothing.
local_close() {
    TZ=UTC git -C "$REPO" log --format='%cd|%s' --date=format-local:%Y-%m-%dT%H:%M:%SZ "$@" -- 2>/dev/null \
        | grep -E "^[^|]*[|]${CLOSE_RE#^}" | cut -d'|' -f1 | sort | tail -n 1
}
# gh_close: sets CLOSE_T and CLOSE_PR from merged PRs (newest mergedAt first), or warns once.
gh_close() {
    local prs n out raw
    command -v gh >/dev/null 2>&1 || { warn gh; return; }
    # A failing gh, empty output or non-JSON all end here as the one fixed warning.
    raw=$(cd "$REPO" && gh pr list --head "$BRANCH" --state merged --json number,mergedAt 2>/dev/null) && [ -n "$raw" ] \
        && prs=$(printf '%s' "$raw" | jq -r 'sort_by(.mergedAt) | reverse | .[].number' 2>/dev/null) || { warn gh; return; }
    for n in $prs; do
        case $n in ''|*[!0-9]*) continue ;; esac
        raw=$(cd "$REPO" && gh pr view "$n" --json commits 2>/dev/null) && [ -n "$raw" ] \
            && out=$(printf '%s' "$raw" | jq -r --arg re "$CLOSE_RE" '[.commits[] | select((.messageHeadline | type) == "string" and (.messageHeadline | test($re)))
                | .committedDate | select(type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$"))] | sort | last // empty' 2>/dev/null) \
            || { warn gh; return; }
        [ -n "$out" ] && { CLOSE_T=$out; CLOSE_PR=$n; return; }
    done
}
if [ "$AT_DELIVER" -eq 1 ]; then
    CUTOFF=$NOW; CUTOFF_LABEL="through deliver metrics capture ($NOW)"
elif [ -n "$UNTIL" ]; then
    CUTOFF=$UNTIL; CUTOFF_LABEL="cut-off $UNTIL (given)"
else
    CLOSE_T=""; CLOSE_PR=""
    for _src in "$BRANCH" "origin/$BRANCH" --all; do
        CLOSE_T=$(local_close "$_src"); [ -n "$CLOSE_T" ] && break
    done
    [ -n "$CLOSE_T" ] || gh_close
    if [ -n "$CLOSE_T" ]; then
        CUTOFF=$CLOSE_T
        CUTOFF_LABEL="cut-off $CLOSE_T (deliver close commit${CLOSE_PR:+, from PR #$CLOSE_PR})"
    else
        CUTOFF=$NOW; CUTOFF_LABEL="cut-off unknown; may include Document"
    fi
fi

# ---- 6. date floor: N for find -mtime -N, computed in jq ---------------------
# floor = PRD created: - 1 day, else the branch's first commit - 1 day, else none.
# N = floor(age_seconds / 86400) + 2, minimum 2 (BSD rounds a file's age up, busybox
# truncates, -mtime -0 matches nothing; over-inclusion only widens the prefilter).
FLOOR=""
[ -n "$PRD_REF" ] && [ -f "$REPO/$PRD_REF" ] && FLOOR=$(fm_get "$REPO/$PRD_REF" created)
if [ -z "$FLOOR" ]; then
    FLOOR=$(TZ=UTC git -C "$REPO" log --format=%cd --date=format-local:%Y-%m-%dT%H:%M:%SZ "main..$BRANCH" -- 2>/dev/null | tail -n 1)
fi
MTIME_N=""
if [ -n "$FLOOR" ]; then
    MTIME_N=$(jq -n -r --arg d "$FLOOR" '
        ($d | if test("^[0-9]{4}-[0-9]{2}-[0-9]{2}$") then . + "T00:00:00Z" else sub("\\.[0-9]+Z$"; "Z") end
            | fromdateiso8601 - 86400) as $f
        | ((now - $f) / 86400 | floor) + 2 | if . < 2 then 2 else . end' 2>/dev/null) || MTIME_N=""
    case "$MTIME_N" in ''|*[!0-9]*) MTIME_N="" ;; esac
fi

# ---- 7. list_files: every candidate transcript, NUL-separated, once ----------
if [ -n "$MTIME_N" ]; then
    find "$ROOT" -type f -name '*.jsonl' -mtime "-$MTIME_N" -print0 > "$W/all.0" 2>/dev/null
else
    find "$ROOT" -type f -name '*.jsonl' -print0 > "$W/all.0" 2>/dev/null
fi

# ---- 8. xargs capability and worker count ------------------------------------
NCPU=$(getconf _NPROCESSORS_ONLN 2>/dev/null)
case "$NCPU" in ''|*[!0-9]*) NCPU=4 ;; esac
[ "$NCPU" -ge 1 ] || NCPU=4
[ "$NCPU" -le 8 ] || NCPU=8
P_OPTS="-P $NCPU"
if ! printf 'x\0' | xargs -0 -r -P 2 -n 1 true >/dev/null 2>&1; then
    P_OPTS=""
    warn serial
fi

# ---- 9. prefilter: two concurrent scans, one output file per batch -----------
# scan DIR PATTERN: fixed-string grep -l over the shared file list, 10 files per batch.
scan() {
    [ -s "$W/all.0" ] || return 0
    # $P_OPTS is "-P <digits>" or empty: intentionally unquoted.
    xargs -0 -r -n 10 $P_OPTS sh -c "$BATCH" "$1" "$2" < "$W/all.0" >/dev/null 2>&1 || :
}
mkdir -p "$W/b1" "$W/b2" "$W/m"
( scan "$W/b1" "\"gitBranch\":\"$BRANCH\"" ) >/dev/null 2>&1 &
if [ -n "$PRD_BASE" ]; then
    ( scan "$W/b2" "$PRD_BASE" ) >/dev/null 2>&1 &
fi
wait || :
cat "$W"/b1/p.* "$W"/b2/p.* 2>/dev/null | sort -u > "$W/cand0.txt"

# ---- 10. family closure, both directions -------------------------------------
# A file is replaced by its whole family: the parent <dir>/<sid>.jsonl and every
# <dir>/<sid>/subagents/*.jsonl. A subagent hit adds the parent and its siblings; a parent
# hit adds its subagents. Only paths that exist are kept.
{
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        case "$f" in
            */subagents/*.jsonl) fam=${f%/subagents/*} ;;
            *)                   fam=${f%.jsonl} ;;
        esac
        [ -f "$fam.jsonl" ] && printf '%s\n' "$fam.jsonl"
        for s in "$fam"/subagents/*.jsonl; do [ -f "$s" ] && printf '%s\n' "$s"; done
    done < "$W/cand0.txt"
} | sort -u > "$W/cand.txt"
tr '\n' '\0' < "$W/cand.txt" > "$W/cand.0"

# ---- 11. map stage: per file cwd_ok, then assistant lines through line_view ----
# Per-batch output files m/m.*; a jq failure in any batch drops m/jqerr.
if [ -s "$W/cand.0" ]; then
    # shellcheck disable=SC2086
    xargs -0 -r -n 20 $P_OPTS sh -c "$MAPBATCH" "$W/m" "$W" "$PRD_REF" < "$W/cand.0" >/dev/null 2>&1 || :
fi
INCOMPLETE=0
[ -f "$W/m/jqerr" ] && INCOMPLETE=1   # warned once, after the reduce
cat "$W"/m/m.* 2>/dev/null > "$W/records.jsonl"

# ---- 12. reduce_records: one jq -s over the merged line_view records ---------
# T009 (attribution, dedupe, coverage, Tokens and Cost coverage rows) and T010 (pricing,
# Cost row) in one program, because the long-context tier prices each deduped request, not
# a per-model total. Jq 1.6 builtins only (every `if` has an `else`; no 1.7 additions).
# Inputs: --arg branch, cutoff, label; --argjson incomplete (0 or 1: a map batch failed);
# $prices (the validated table in a one-element array,
# or null); the slurped records. Output (-r), six lines: Tokens value, Cost value,
# Cost coverage value, bad-line count, models seen (the Tokens row's per-model shares, or
# empty), effort seen (shares of the tokens on lines that carry a plain-token `effort`, or empty).
#   attribution: feature lines (cwd_ok, branch == B, ts <= cutoff); Define lines (cwd_ok,
#     main, session has a main prd_hit line, ts before that session's first feature line,
#     ts <= cutoff). A line with no usable ts is never attributed.
#   dedupe: after attribution, by key (message.id // requestId), field-wise max; a message is
#     feature when any copy is a feature line; lines without a key count once each.
cat > "$W/reduce.jq" <<'JQ'
def sk: .session // "";
def pct($n; $d): if $d > 0 then ($n * 100 / $d | round) else 0 end;
def tok: (. // 0) |
  if . >= 999950 then (. / 1e5 | round) as $r | "\($r / 10 | floor).\($r % 10)M"
  elif . >= 1000 then (. / 100 | round) as $r | "\($r / 10 | floor).\($r % 10)K"
  else "\(. | round)" end;
def usd: (. * 100 | round) as $r
  | "$\($r / 100 | floor).\($r % 100 | if . < 10 then "0\(.)" else "\(.)" end)";
def nm: ltrimstr("claude-");
def mx(f): [.[] | f | select(. != null)] | max;
def red:
  { model: (([.[] | .model | select(. != null)] | first) // "unknown"),
    in: mx(.in), out: mx(.out), cr: mx(.cr), cw: mx(.cw), cw5: mx(.cw5), cw1h: mx(.cw1h),
    fast: any(.[]; .fast == true), web: any(.[]; .web == true), iter: any(.[]; .iter_other == true),
    ts: ([.[].ts] | min),
    eff: ([.[] | .effort | strings | select(IN("low", "medium", "high", "xhigh", "max"))] | first),
    cls: (if any(.[]; .cls == "f") then "f" else "d" end) }
  | . + { known: (.cw5 != null or .cw1h != null) }
  | . + { w5: (if .known then (.cw5 // 0) else .cw end), w1h: (if .known then (.cw1h // 0) else 0 end) }
  | . + { ttl_missing: ((.known | not) and (.cw > 0)) };
def strip_date:
  if length > 9 and .[-9:-8] == "-" and (.[-8:] | explode | all(. >= 48 and . <= 57))
  then .[0:-9] else . end;
def zero($p): . as $m | any(($p.zero_cost // [])[]; . == $m);
def pentry($p): . as $m | ($p.models[$m] // $p.models[$m | strip_date]);
def msg_usd($p):
  . as $g
  | if ($g.model | zero($p)) then 0
    else ($g.model | pentry($p)) as $e
    | if $e == null then null
      else (if ($e.long_context != null and ($g.in + $g.cr + $g.w5 + $g.w1h) > $e.long_context.threshold_tokens)
            then $e.long_context else $e end) as $r
        | ($g.in * $r.input + $g.out * $r.output + $g.cr * $r.cache_read
           + $g.w5 * $r.cache_write_5m + $g.w1h * $r.cache_write_1h) / 1e6
      end
    end;

. as $R
| ($prices | if type == "array" then .[0] else . end) as $p
| ($R | map(select(.bad == true)) | length) as $bad
| ($R | map(select(.bad != true))) as $L
| ([ $L[] | select(.cwd_ok != true and .branch == $branch) | sk ] | unique | length) as $excluded
| ($L | map(select(.cwd_ok == true and .ts != null))) as $ok
| ([ $ok[] | select(.branch == $branch) ] | group_by(sk)
   | map({key: (.[0] | sk), value: ([.[].ts] | min)}) | from_entries) as $first
| ([ $ok[] | select(.branch == "main" and .prd_hit == true) | sk ] | unique) as $defs
| ($defs | map({key: ., value: true}) | from_entries) as $defset
| [ $ok[] | select(.ts <= $cutoff)
    | if .branch == $branch then . + {cls: "f"}
      elif (.branch == "main" and ($defset[sk] == true)
            and (($first[sk]) as $ft | $ft == null or .ts < $ft))
      then . + {cls: "d"}
      else empty end ] as $C
| ($C | map(sk) | unique | map({key: ., value: true}) | from_entries) as $attset
| ([ $ok[] | select(.side == true and .ts <= $cutoff and .branch != $branch and .branch != "main"
                    and ($attset[sk] == true)) ] | length) as $unattr
| ([ $C[] | select(.key == null) ] | length) as $noid
| (([ $C[] | select(.key != null) ] | group_by(.key) | map(red))
   + [ $C[] | select(.key == null) | [.] | red ]) as $M
| ($M | map(. + {usd: (if $p == null then null else msg_usd($p) end)})) as $MP
| ($MP | group_by(.model)
   | map({ model: .[0].model,
           in: (map(.in) | add), out: (map(.out) | add), cr: (map(.cr) | add),
           w5: (map(.w5) | add), w1h: (map(.w1h) | add),
           priced: (.[0].usd != null), usd: (map(.usd // 0) | add) }
         | . + { tot: (.in + .out + .cr + .w5 + .w1h) })
   | map(select(.tot > 0)) | sort_by([-.tot, .model])) as $models
| ($models | map(.tot) | add // 0) as $total
| (if ($models | length) == 0 then "none" else ($models | map("\(.model | nm) \(pct(.tot; $total))%") | join(", ")) end) as $mshare
| ($M | map(select(.cls == "d") | .in + .out + .cr + .w5 + .w1h) | add // 0) as $dtok
| (if ($C | length) == 0 and $incomplete == 1 then "not captured: transcript scan incomplete"
   elif ($C | length) == 0 then "not captured: no transcripts for \($branch) on this machine"
   else null end) as $none
| (if $none != null then $none
   else "total \($total | tok) · in \($models | map(.in) | add | tok) · cache-write 5m \($models | map(.w5) | add | tok)"
        + " · cache-write 1h \($models | map(.w1h) | add | tok) · cache-read \($models | map(.cr) | add | tok)"
        + " · out \($models | map(.out) | add | tok) — "
        + $mshare
   end) as $tokens_row
| (if $none != null then $none
   elif $p == null then "not captured: price table invalid"
   else
     ($MP | map(select(.model | zero($p) | not))) as $nz
     | ([ $models[] | select(.priced | not) | "no price for \(.model)" ]
        + (if any($nz[]; .fast) then ["non-standard speed"] else [] end)
        + (if any($nz[]; .web) then ["web search requests"] else [] end)
        + (if any($nz[]; .iter) then ["non-message iterations"] else [] end)
        + (if $incomplete == 1 then ["scan incomplete"] else [] end)) as $causes
     | (($models | map(select(.priced) | .usd) | add) // 0) as $sum
     | ((if ($causes | length) > 0 then "≥ " else "" end) + ($sum | usd)
        + " — " + (if ($models | length) == 0 then "none" else ($models | map("\(.model | nm) \(if .priced then (.usd | usd) else "n/a" end)") | join(", ")) end)
        + " (prices as of \($p.as_of)"
        + (if ($causes | length) > 0 then "; incomplete: " + ($causes | join(", ")) else "" end)
        + (if any($M[]; .ttl_missing) then "; cache writes without TTL detail priced at 5m" else "" end)
        + ")")
   end) as $cost_row
| ($C | map(.ts) | min) as $t0 | ($C | map(.ts) | max) as $t1
| ("\($attset | length) sessions, "
   + (if $none != null then "" else "\($t0[0:10]) to \($t1[0:10]), " end)
   + "this machine only, from Define " + (if ($label | startswith("cut-off unknown")) then "(" + $label + ")" elif ($label | startswith("cut-off")) then "through " + $label else $label end)
   + "; Define sessions matched: \($defs | length)"
   + (if ($defs | length) == 0 then " (no Define session found)" else " (Define \(pct($dtok; $total))% of tokens)" end)
   + "; excluded: \($excluded); unattributed subagent lines: \($unattr); bad lines: \($bad)"
   + (if $noid > 0 then "; no-id lines: \($noid)" else "" end)
   + (if $incomplete == 1 then "; scan incomplete" else "" end)) as $cov_row
| ($M | map(select(.eff != null) | {eff: .eff, t: (.in + .out + .cr + .w5 + .w1h)})
   | group_by(.eff) | map({eff: .[0].eff, t: (map(.t) | add)})) as $E
| ($E | map(.t) | add // 0) as $etot
| $tokens_row, $cost_row, $cov_row, ($bad | tostring),
  (if $none != null or ($models | length) == 0 then "" else $mshare end),
  (if $etot > 0 then ($E | sort_by([-.t, .eff]) | map("\(.eff) \(pct(.t; $etot))%") | join(", ")) else "" end)
JQ

# prices_ok: exit 0 only for a table with an as_of date (YYYY-MM-DD, nothing else: it is printed), a models object whose every entry
# has the five numeric rates and, when long_context is present, a numeric threshold_tokens
# plus the same five rates, and (when present) a zero_cost array of strings. Run: jq -e -f.
cat > "$W/prices_ok.jq" <<'JQ'
def num: type == "number";
def rates: type == "object" and (.input | num) and (.output | num) and (.cache_read | num)
  and (.cache_write_5m | num) and (.cache_write_1h | num);
type == "object" and (.as_of | type == "string" and length == 10 and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")) and (.models | type == "object")
and ((.zero_cost // []) | type == "array" and all(type == "string"))
and ([.models[] | rates and ((has("long_context") | not) or (.long_context | rates and (.threshold_tokens | num)))] | all)
JQ

reduce_records() {
    local pf="$REPO/.aod/model-prices.json" parg="--argjson" pval="null"
    if jq -e -f "$W/prices_ok.jq" "$pf" >/dev/null 2>&1; then parg="--slurpfile"; pval=$pf; fi
    # $parg is one of two fixed words: intentionally unquoted.
    if ! jq -s -r $parg prices "$pval" --argjson incomplete "$INCOMPLETE" --arg branch "$BRANCH" --arg cutoff "$CUTOFF" --arg label "$CUTOFF_LABEL" \
            -f "$W/reduce.jq" "$W/records.jsonl" > "$W/rows.txt" 2>/dev/null; then
        INCOMPLETE=1
        not_captured "transcript scan incomplete"
        return 0
    fi
    local bad
    bad=$(sed -n 4p "$W/rows.txt")
    case "$bad" in ''|*[!0-9]*) bad=0 ;; esac
    [ "$bad" -gt 0 ] && warn unparsable "$bad"
    if want_cost; then
        row "Tokens" "$(sed -n 1p "$W/rows.txt")"
        row "Cost (API list-price equivalent)" "$(sed -n 2p "$W/rows.txt")"
    fi
    if want_rounds; then rounds_row; fi
    if want_settings; then settings_row "$(sed -n 5p "$W/rows.txt")" "$(sed -n 6p "$W/rows.txt")"; fi
    if want_cost; then row "Cost coverage" "$(sed -n 3p "$W/rows.txt")"; fi
}
reduce_records
[ "$INCOMPLETE" -eq 1 ] && warn incomplete
exit 0
