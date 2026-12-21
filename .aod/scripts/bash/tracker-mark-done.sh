#!/usr/bin/env bash
# tracker-mark-done.sh - mark a loop's row Done in the planning tracker tables.
#
# Usage:
#   tracker-mark-done.sh --issue N --pr P --date YYYY-MM-DD [--docs-pr Q]
#                        [--followups "#a #b"] [--file PATH]... [--apply --expect-sum SUM]...
#
# Contract: specs/215-delivery-cost-row/contracts/tracker-mark-done-cli.md.
#   - Files: --file list, else `find docs/planning -name '*.md'`.
#   - Table: header row with exact cells `Issue` and `Status`; row matches when the Issue
#     cell equals `#N`. Only the Status cell of that row (and, for `Next`, one other
#     Status cell in the same table) changes.
#   - Dry run (default): per changed file prints a unified diff and `sum <file> <cksum>`;
#     writes nothing. Skip messages (`skip: ...`) go to stdout.
#   - --apply --expect-sum S: re-checksums each changed file; exit 4 when its sum is not
#     among the given sums (nothing is written); else mktemp file in the same directory + mv.
#     --expect-sum is repeatable (one sum per changed file) and requires --apply.
#   - Adopter paths (no docs/planning, or no matching row): exit 0, no output at all.
#   - A file that is a symbolic link is skipped without output (never replaced by a regular file).
#
# Exit: 0 ran (zero or more edits), 1 apply failed on a cp/mv (files before it in the list
#   may already be written; re-run the dry run), 2 usage error (or no scratch dir),
#   3 internal awk failure (nothing written), 4 file changed since the dry run.
#
# Bash 3.2 / POSIX awk / busybox compatible: no declare -A, readarray, ${x,,}, |&,
# gensub, globstar, find -newermt. cksum is change detection, not integrity.

LC_ALL=C
export LC_ALL
set -u

usage() {
    {
        [ -n "${1:-}" ] && printf 'tracker-mark-done: %s\n' "$1"
        printf 'usage: tracker-mark-done.sh --issue N --pr P --date YYYY-MM-DD [--docs-pr Q]\n'
        printf '       [--followups "#a #b"] [--file PATH]... [--apply --expect-sum SUM]...\n'
    } >&2
    exit 2
}

ISSUE=""; PR=""; DATE=""; DOCSPR=""; FOLLOW=""; APPLY=0
FILES=""; SUMS=""
NL='
'

while [ $# -gt 0 ]; do
    case "$1" in
        --apply) APPLY=1; shift ;;
        --issue|--pr|--date|--docs-pr|--followups|--file|--expect-sum)
            [ $# -ge 2 ] || usage "$1 needs a value"
            case "$1" in
                --issue) ISSUE=$2 ;;
                --pr) PR=$2 ;;
                --date) DATE=$2 ;;
                --docs-pr) DOCSPR=$2 ;;
                --followups) FOLLOW=$2 ;;
                --file) FILES="${FILES}${2}${NL}" ;;
                --expect-sum) SUMS="${SUMS}${2}${NL}" ;;
            esac
            shift 2 ;;
        *) usage "unknown argument: $1" ;;
    esac
done

# Validate at the boundary: values reach awk -v and a commit message.
case "$ISSUE" in ''|*[!0-9]*) usage "--issue needs a number" ;; esac
case "$PR" in ''|*[!0-9]*) usage "--pr needs a number" ;; esac
case "$DOCSPR" in *[!0-9]*) usage "--docs-pr needs a number" ;; esac
[[ $DATE =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || usage "--date needs YYYY-MM-DD"
for t in $FOLLOW; do
    [[ $t =~ ^#[0-9]+$ ]] || usage "--followups tokens must look like #123"
done
if [ "$APPLY" -eq 1 ]; then
    [ -n "$SUMS" ] || usage "--apply needs --expect-sum"
else
    [ -z "$SUMS" ] || usage "--expect-sum needs --apply"
fi
for t in $SUMS; do
    case "$t" in *[!0-9]*) usage "--expect-sum needs a number" ;; esac
done

if [ -z "$FILES" ]; then
    [ -d docs/planning ] || exit 0
    FILES=$(find docs/planning -name '*.md' | sort)
    [ -n "$FILES" ] || exit 0
else
    while IFS= read -r f; do
        [ -z "$f" ] || [ -f "$f" ] || usage "no such file: $f"
    done <<EOF
$FILES
EOF
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/tracker-mark-done.XXXXXX") || exit 2
TMPF=""
trap 'rm -rf "$WORK"; [ -z "$TMPF" ] || rm -f "$TMPF"' EXIT

# awk program: rewrites matching tables, writes the new file to `out` only when changed.
AWK_PROG='
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
# parse(line): fill CS[k], CE[k] (content span incl. padding) and NC for unescaped | cells
function parse(line,   i, n, c, nd, D, k, rest) {
    nd = 0; n = length(line)
    for (i = 1; i <= n; i++) {
        c = substr(line, i, 1)
        if (c == "|" && (nd == 0 ? substr(line, 1, i - 1) ~ /^[ \t]*$/ : substr(line, i - 1, 1) != "\\")) D[++nd] = i
    }
    NC = 0
    for (k = 1; k < nd; k++) { NC++; CS[NC] = D[k] + 1; CE[NC] = D[k + 1] - 1 }
    if (nd > 0) {
        rest = substr(line, D[nd] + 1)
        if (trim(rest) != "") { NC++; CS[NC] = D[nd] + 1; CE[NC] = n }
    }
}
function cell(line, k) { return trim(substr(line, CS[k], CE[k] - CS[k] + 1)) }
function isrow(i) { return L[i] ~ /^[ \t]*\|/ }
function isdone(st) { return substr(st, 1, 4) == "Done" || index(st, "\342\234\205 Done") == 1 }
function setstatus(r, txt) {
    parse(L[r])
    L[r] = substr(L[r], 1, CS[SI] - 1) " " txt " " substr(L[r], CE[SI] + 1)
    changed = 1
}
function dotable(s, e,   k, c, ci, r, cnt, row, st, found, marker, paren, x, nf, F, f, fields, txt, mark) {
    if (e - s < 1) return
    parse(L[s]); ci = 0; SI = 0
    for (k = 1; k <= NC; k++) {
        c = cell(L[s], k)
        if (c == "Issue" && !ci) ci = k
        if (c == "Status" && !SI) SI = k
    }
    if (!ci || !SI) return
    parse(L[s + 1])
    if (NC < 1) return
    for (k = 1; k <= NC; k++) if (cell(L[s + 1], k) !~ /^:?-+:?$/) return
    cnt = 0
    for (r = s + 2; r <= e; r++) {
        parse(L[r])
        if (ci <= NC && cell(L[r], ci) == issue) { cnt++; row = r }
    }
    if (cnt == 0) return
    if (cnt > 1) { print "skip: ambiguous (" cnt " rows) in " fname; return }
    parse(L[row])
    if (SI > NC) return
    st = cell(L[row], SI)
    if (isdone(st)) { print "skip: already done in " fname; return }
    found = 0; marker = 0; paren = 0
    for (r = row - 1; r >= s + 2; r--) {
        parse(L[r])
        if (SI > NC) continue
        x = cell(L[r], SI)
        if (isdone(x)) { found = 1; marker = (index(x, "\342\234\205") == 1); paren = (index(x, "(") > 0); break }
    }
    mark = marker ? "\342\234\205 " : ""
    txt = mark "Done " date
    if (!found || paren) {
        fields = "PR #" pr
        if (docs != "") fields = fields "; docs PR #" docs
        nf = split(fol, F, " ")
        if (nf == 1) fields = fields "; follow-up " F[1]
        else if (nf > 1) {
            fields = fields "; follow-ups " F[1]
            for (f = 2; f <= nf; f++) fields = fields ", " F[f]
        }
        txt = txt " (" fields ")"
    }
    if (st == "Next") {
        for (r = row + 1; r <= e; r++) {
            parse(L[r])
            if (SI <= NC && cell(L[r], SI) == "") { setstatus(r, "Next"); break }
        }
    }
    setstatus(row, txt)
}
{ L[NR] = $0 }
END {
    i = 1
    while (i <= NR) {
        if (!isrow(i)) { i++; continue }
        s = i
        while (i <= NR && isrow(i)) i++
        dotable(s, i - 1)
    }
    if (changed) { for (j = 1; j <= NR; j++) print L[j] > out; close(out) }
}'

# Pass 1: compute the new content of every file, report skips.
CHANGED=""
n=0
while IFS= read -r f; do
    [ -n "$f" ] || continue
    # A symbolic link is never replaced by a regular file: skip it quietly (adopter rule).
    [ -L "$f" ] && continue
    n=$((n + 1))
    new="$WORK/new.$n"
    awk -v issue="#$ISSUE" -v pr="$PR" -v docs="$DOCSPR" -v fol="$FOLLOW" -v date="$DATE" \
        -v out="$new" -v fname="$f" "$AWK_PROG" < "$f" || { printf 'tracker-mark-done: awk failed on %s\n' "$f" >&2; exit 3; }
    [ -s "$new" ] || continue
    CHANGED="${CHANGED}${n}	${f}${NL}"
done <<EOF
$FILES
EOF

[ -n "$CHANGED" ] || exit 0

filesum() { cksum < "$1" | awk '{print $1}'; }

if [ "$APPLY" -eq 0 ]; then
    while IFS='	' read -r n f; do
        [ -n "$n" ] || continue
        diff -u -L "$f" -L "$f" -- "$f" "$WORK/new.$n"
        printf 'sum %s %s\n' "$f" "$(filesum "$f")"
    done <<EOF
$CHANGED
EOF
    exit 0
fi

# Apply: verify every changed file first, then write each one.
while IFS='	' read -r n f; do
    [ -n "$n" ] || continue
    cur=$(filesum "$f")
    ok=0
    for s in $SUMS; do [ "$s" = "$cur" ] && ok=1; done
    if [ "$ok" -eq 0 ]; then
        printf 'tracker-mark-done: %s changed since the dry run; nothing written\n' "$f" >&2
        exit 4
    fi
done <<EOF
$CHANGED
EOF

while IFS='	' read -r n f; do
    [ -n "$n" ] || continue
    # mktemp in the target's directory (same filesystem for the mv): an unpredictable name.
    case "$f" in -*) tf="./$f" ;; *) tf=$f ;; esac   # mktemp would read a leading dash as an option
    TMPF=$(mktemp "${tf}.XXXXXX") || { TMPF=""; exit 1; }
    cp -p -- "$f" "$TMPF" && cat "$WORK/new.$n" > "$TMPF" && mv -- "$TMPF" "$f" || exit 1
    TMPF=""
done <<EOF
$CHANGED
EOF
exit 0
