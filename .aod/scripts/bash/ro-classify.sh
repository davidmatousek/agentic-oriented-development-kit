#!/usr/bin/env bash
# ro-classify.sh - classify every task in a tasks.md as read-only, writer or reroute.
#
# Usage:
#   ro-classify.sh [--check] <tasks.md> [<agent-assignments.md>]
#
# Output (one line per task): <id><TAB><agent><TAB><ro|writer|reroute>
#
# Contract: specs/209-native-enforcement/data-model.md section 8.
#   - [RO] on any agent's task                          -> ro
#   - reviewer task, tasks.md uses [RO] (new-style)     -> reroute (authoring, goes to a writer)
#   - reviewer task, legacy file, authoring first verb  -> reroute
#   - reviewer task, legacy file, any other first verb  -> ro
#   - everything else (including an unknown agent)      -> writer
# Reviewers: product-manager, architect, team-lead, code-reviewer.
# New-style file: some task line carries an [RO] marker. Otherwise legacy.
#
# Agent source, in order:
#   1. agent-assignments.md table row containing the task ID and a backticked roster agent.
#      A row whose first cell holds the ID wins over a row that merely mentions it.
#      With no second argument, a sibling agent-assignments.md is used when present.
#   2. an inline "Owner: <agent>" on the task line or its indented continuation lines
#   3. unknown (printed as "unknown"; treated as a writer, never rerouted)
#
# --check: no table; exits 1 (naming the tasks on stderr) when, in a new-style file,
#   a reviewer task lacks [RO] or any task's agent is unknown. Exits 0 otherwise
#   (a legacy file has nothing to check). Usage errors exit 2; an awk failure exits 3.
#
# Bash 3.2 / BSD awk compatible: no declare -A, readarray, ${x,,}, |&, gensub.

LC_ALL=C
export LC_ALL
set -u

CHECK=0
if [ "${1:-}" = "--check" ]; then
    CHECK=1
    shift
fi

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
    printf 'usage: ro-classify.sh [--check] <tasks.md> [<agent-assignments.md>]\n' >&2
    exit 2
fi

TASKS="$1"
if [ ! -f "$TASKS" ]; then
    printf 'ro-classify: no such file: %s\n' "$TASKS" >&2
    exit 2
fi

ASSIGN=""
if [ $# -eq 2 ]; then
    ASSIGN="$2"
    if [ ! -f "$ASSIGN" ]; then
        printf 'ro-classify: no such file: %s\n' "$ASSIGN" >&2
        exit 2
    fi
else
    TASKS_DIR="$(dirname "$TASKS")"
    if [ -f "$TASKS_DIR/agent-assignments.md" ]; then
        ASSIGN="$TASKS_DIR/agent-assignments.md"
    fi
fi

# awk exit code: 0 = ok, 1 = --check violations; any other status (an awk runtime
# error exits 2) is mapped to 3 = internal, so it cannot collide with usage exit 2.
awk -v check="$CHECK" -v af="$ASSIGN" '
function is_id(s) { return (s ~ /^T[0-9][0-9]*[a-z]*$/) }

# First backticked token that is a roster agent, or "".
function roster_agent(line,    s, p, q, tok) {
    s = line
    while ((p = index(s, "`")) > 0) {
        s = substr(s, p + 1)
        q = index(s, "`")
        if (q == 0) break
        tok = substr(s, 1, q - 1)
        s = substr(s, q + 1)
        if (tok in isroster) return tok
    }
    return ""
}

# Record every task ID found in text into map[] (only when not yet set) -> agent.
function note_ids(text, agent, firstonly,    t, n, w, i) {
    t = text
    gsub(/[^A-Za-z0-9]/, " ", t)
    n = split(t, w, " ")
    for (i = 1; i <= n; i++) {
        if (is_id(w[i])) {
            if (firstonly) { if (!(w[i] in firstagent)) firstagent[w[i]] = agent }
            else           { if (!(w[i] in anyagent))   anyagent[w[i]] = agent }
        }
    }
}

function owner_in(text,    p, rest, m) {
    p = index(text, "Owner:")
    while (p > 0) {
        rest = substr(text, p + 6)
        sub(/^[ `*]*/, "", rest)
        if (match(rest, /^[a-z][a-z-]*/)) {
            m = substr(rest, 1, RLENGTH)
            if (m in isroster) return m
        }
        text = rest
        p = index(text, "Owner:")
    }
    return ""
}

BEGIN {
    nr = split("architect code-reviewer debugger devops frontend-developer orchestrator product-manager security-analyst senior-backend-engineer team-lead tester ux-ui-designer web-researcher", rl, " ")
    for (i = 1; i <= nr; i++) isroster[rl[i]] = 1
    split("product-manager architect team-lead code-reviewer", rv, " ")
    for (i = 1; i <= 4; i++) isreviewer[rv[i]] = 1
    na = split("Write Add Update Create Edit Implement Author Post Fix Rename Move Remove Delete Replace Refactor Draft Generate", av, " ")
    for (i = 1; i <= na; i++) isauthoring[av[i]] = 1

    # ---- agent-assignments.md: table rows only
    if (af != "") {
        while ((getline line < af) > 0) {
            if (line !~ /^[ \t]*\|/) continue
            ag = roster_agent(line)
            if (ag == "") continue
            ncell = split(line, cells, "|")
            # cells[1] is the text before the leading pipe; cells[2] is the first cell
            note_ids(cells[2], ag, 1)
            note_ids(line, ag, 0)
        }
        close(af)
    }
    n = 0
    cur = 0
    newstyle = 0
}

# ---- tasks.md
/^- \[[ xX]\] T[0-9][0-9]*[a-z]*([^A-Za-z0-9]|$)/ {
    n++
    cur = n
    line = $0
    sub(/^- \[[ xX]\] /, "", line)
    match(line, /^T[0-9][0-9]*[a-z]*/)
    id[n] = substr(line, 1, RLENGTH)
    rest = substr(line, RLENGTH + 1)
    ro[n] = 0
    # consume markers [..] and parentheticals before the description
    while (1) {
        sub(/^[ \t]+/, "", rest)
        c = substr(rest, 1, 1)
        if (c == "[") {
            q = index(rest, "]")
            if (q == 0) break
            if (substr(rest, 1, q) == "[RO]") ro[n] = 1
            rest = substr(rest, q + 1)
        } else if (c == "(") {
            q = index(rest, ")")
            if (q == 0) break
            rest = substr(rest, q + 1)
        } else break
    }
    if (ro[n]) newstyle = 1
    verb[n] = ""
    if (match(rest, /^[A-Za-z]+/)) verb[n] = substr(rest, 1, RLENGTH)
    blk[n] = $0
    next
}
/^[^ \t]/ { cur = 0; next }
{
    if (cur > 0) blk[cur] = blk[cur] "\n" $0
}

END {
    bad = 0
    for (k = 1; k <= n; k++) {
        i2 = id[k]
        if (i2 in firstagent)      ag = firstagent[i2]
        else if (i2 in anyagent)   ag = anyagent[i2]
        else {
            ag = owner_in(blk[k])
            if (ag == "") ag = "unknown"
        }
        if (ro[k]) cls = "ro"
        else if (ag in isreviewer) {
            if (newstyle) cls = "reroute"
            else if (verb[k] in isauthoring) cls = "reroute"
            else cls = "ro"
        } else cls = "writer"

        if (check) {
            if (newstyle && cls == "reroute") {
                printf "ro-classify: %s (%s) is a reviewer task without [RO] in a new-style tasks.md\n", i2, ag > "/dev/stderr"
                bad++
            }
            if (newstyle && ag == "unknown") {
                printf "ro-classify: %s has an unknown agent (no assignments row with a backticked agent, no Owner:)\n", i2 > "/dev/stderr"
                bad++
            }
        } else {
            printf "%s\t%s\t%s\n", i2, ag, cls
        }
    }
    if (check) {
        printf "ro-classify --check: %d tasks, %s, %d violation(s)\n", n, (newstyle ? "new-style" : "legacy"), bad
        exit (bad > 0 ? 1 : 0)
    }
}
' "$TASKS"
AWK_RC=$?
if [ "$AWK_RC" -gt 1 ]; then
    exit 3
fi
exit "$AWK_RC"
