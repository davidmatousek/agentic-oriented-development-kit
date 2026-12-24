#!/usr/bin/env bash
# worktree-merge.sh - merge one isolated writer's worktree back into the feature branch.
#
# Usage:
#   worktree-merge.sh --base <sha> --task <id> --agent <name> --path <worktree> --branch <branch>
#
# Run from the repo root on the feature branch (refused on main, master or a detached HEAD),
# once per writer that reported success, in
# task-ID order. The caller stops at the first non-zero exit.
#
# Contract: specs/209-native-enforcement/contracts/worktree-merge.md (steps 0-8, exits below).
#   0 merged and cleaned     1 not clean / git failure / cleanup failure
#   3 ancestry failure       4 conflict (merge aborted)
#   5 forbidden path         6 worktree missing or empty
#
# Bash 3.2 compatible: no declare -A, readarray, ${x,,}, |&; no eval; printf, not echo.

LC_ALL=C
export LC_ALL
set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE 2>/dev/null || true

PROG="worktree-merge"
BASE=""
TASK=""
AGENT=""
WT_ARG=""
BRANCH=""
ROOT=""
WT=""
TMP_FILE=""

cleanup_tmp() {
    if [ -n "$TMP_FILE" ] && [ -f "$TMP_FILE" ]; then
        rm -f "$TMP_FILE" "$TMP_FILE.lc"
    fi
}
trap cleanup_tmp EXIT

msg() {
    printf '%s: %s\n' "$PROG" "$1" >&2
}

# Canonical (physical) form of a directory path; prints nothing and returns 1 when absent.
canon_dir() {
    if [ -d "$1" ]; then
        (cd -P -- "$1" 2>/dev/null && pwd -P)
    else
        return 1
    fi
}

# Does <canonical path> + <branch> appear as a pair in `git worktree list --porcelain`?
# The main checkout is never a valid pair.
pair_ok() {
    local want_path="$1" want_branch="$2" line cur_path="" cur_branch="" cp found=1
    if [ "$want_path" = "$ROOT" ]; then
        return 1
    fi
    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in
            "worktree "*)
                cur_path="${line#worktree }"
                cur_branch=""
                ;;
            "branch "*)
                cur_branch="${line#branch }"
                ;;
            "")
                if [ -n "$cur_path" ] && [ "$cur_branch" = "refs/heads/$want_branch" ]; then
                    cp="$(canon_dir "$cur_path")" || cp=""
                    if [ -n "$cp" ] && [ "$cp" = "$want_path" ]; then
                        found=0
                    fi
                fi
                cur_path=""
                cur_branch=""
                ;;
        esac
    done <<EOF
$(git worktree list --porcelain 2>/dev/null)

EOF
    return "$found"
}

# Leave the worktree "kept, unlocked" on a halt (tolerant: never fails the caller).
try_unlock() {
    if [ -n "$WT" ] && pair_ok "$WT" "$BRANCH"; then
        git worktree unlock "$WT" >/dev/null 2>&1 || true
    fi
}

die() {
    # die <exit-code> <message>
    local code="$1"
    shift
    msg "$*"
    try_unlock
    exit "$code"
}

usage() {
    printf 'usage: %s --base <sha> --task <id> --agent <name> --path <worktree> --branch <branch>\n' "$PROG" >&2
}

# ---------------------------------------------------------------------------
# Arguments
# ---------------------------------------------------------------------------
while [ $# -gt 0 ]; do
    case "$1" in
        --base) [ $# -ge 2 ] || { usage; exit 1; }; BASE="$2"; shift 2 ;;
        --task) [ $# -ge 2 ] || { usage; exit 1; }; TASK="$2"; shift 2 ;;
        --agent) [ $# -ge 2 ] || { usage; exit 1; }; AGENT="$2"; shift 2 ;;
        --path) [ $# -ge 2 ] || { usage; exit 1; }; WT_ARG="$2"; shift 2 ;;
        --branch) [ $# -ge 2 ] || { usage; exit 1; }; BRANCH="$2"; shift 2 ;;
        *) usage; exit 1 ;;
    esac
done

if [ -z "$BASE" ] || [ -z "$TASK" ] || [ -z "$AGENT" ] || [ -z "$WT_ARG" ] || [ -z "$BRANCH" ]; then
    usage
    exit 1
fi

# Values land in commit messages and file names: allow a conservative alphabet only.
case "$TASK" in
    *[!A-Za-z0-9._-]*) msg "invalid --task: $TASK"; exit 1 ;;
esac
case "$AGENT" in
    *[!A-Za-z0-9._-]*) msg "invalid --agent: $AGENT"; exit 1 ;;
esac
case "$BASE" in
    *[!0-9a-fA-F]*) msg "invalid --base (expected a commit sha): $BASE"; exit 1 ;;
esac
case "$BRANCH" in
    -*) msg "invalid --branch: $BRANCH"; exit 1 ;;
esac
if ! git check-ref-format --branch "$BRANCH" >/dev/null 2>&1; then
    msg "invalid --branch: $BRANCH"
    exit 1
fi

TOP="$(git rev-parse --show-toplevel 2>/dev/null)" || TOP=""
if [ -z "$TOP" ]; then
    msg "not inside a git repository"
    exit 1
fi
ROOT="$(canon_dir "$TOP")" || ROOT=""
if [ -z "$ROOT" ]; then
    msg "cannot resolve the repository root"
    exit 1
fi
cd -P -- "$ROOT" || exit 1

if ! git rev-parse --verify -q "$BASE^{commit}" >/dev/null 2>&1; then
    msg "--base does not name a commit in this repository: $BASE"
    exit 1
fi

# Canonical worktree path (may be absent: that is exit 6 at step 1).
if WT="$(canon_dir "$WT_ARG")"; then
    :
else
    WT=""
fi

# Revision 2 (T032 L8): merge only into a feature branch.
CUR_HEAD="$(git symbolic-ref -q --short HEAD 2>/dev/null)" || CUR_HEAD=""
case "$CUR_HEAD" in
    ""|main|master)
        if [ -z "$CUR_HEAD" ]; then
            die 1 "refusing to merge into a detached HEAD: run on the feature branch"
        fi
        die 1 "refusing to merge into $CUR_HEAD: run on the feature branch"
        ;;
esac

# ---------------------------------------------------------------------------
# Step 0: main checkout clean (untracked included, ignored excluded)
# ---------------------------------------------------------------------------
DIRTY="$(git status --porcelain 2>/dev/null)" || DIRTY=""
if [ -n "$DIRTY" ]; then
    DIRTY_LIST="$(printf '%s\n' "$DIRTY" | sed 's/^...//' | tr '\n' ' ')"
    die 1 "main checkout not clean: $DIRTY_LIST"
fi

# ---------------------------------------------------------------------------
# Step 1: path and branch verified as a pair (canonical paths)
# ---------------------------------------------------------------------------
if [ -z "$WT" ] || ! pair_ok "$WT" "$BRANCH"; then
    msg "worktree for $TASK missing (writer reported success; a worktree with no tracked change is auto-removed - U-14)"
    exit 6
fi

# ---------------------------------------------------------------------------
# Step 2: copy results (cmp, never cp -n)
# ---------------------------------------------------------------------------
# reviewer_of <results file name>: prints the reviewer whose name it starts with, else nothing.
# Compared case-insensitively, like the forbidden paths below.
reviewer_of() {
    local lc r
    lc="$(printf '%s' "$1" | tr 'A-Z' 'a-z')"
    for r in architect code-reviewer security-analyst product-manager team-lead; do
        case "$lc" in
            "$r"-*) printf '%s' "$r"; return 0 ;;
        esac
    done
}
# Revision 2 (T032 L3): a symlinked .aod or .aod/results would copy files from anywhere.
if [ -L "$WT/.aod" ] || [ -L "$WT/.aod/results" ]; then
    die 1 "worktree .aod/results is a symlink for $TASK: refusing to copy results from it"
fi
if [ -d "$WT/.aod/results" ]; then
    mkdir -p -- "$ROOT/.aod/results" || die 1 "cannot create .aod/results in the main checkout"
    for src in "$WT/.aod/results"/*; do
        if [ ! -f "$src" ] || [ -L "$src" ]; then
            continue
        fi
        name="${src##*/}"
        dest="$ROOT/.aod/results/$name"
        # A report under a reviewer's name can settle a review: only that agent may leave one.
        reviewer="$(reviewer_of "$name")"
        if [ -n "$reviewer" ] && [ "$reviewer" != "$AGENT" ]; then
            if ! cmp -s "$src" "$dest" 2>/dev/null; then
                printf 'results not copied: %s has the name of a reviewer, and the writer is %s\n' "$name" "$AGENT"
            fi
            continue
        fi
        if [ -L "$dest" ]; then
            die 1 "refusing to copy results over a symlink: .aod/results/$name"
        fi
        if [ ! -e "$dest" ]; then
            cp -- "$src" "$dest" || die 1 "cannot copy results file $name"
        elif cmp -s "$src" "$dest"; then
            :
        else
            alt="$dest.wt-$TASK"
            if [ -L "$alt" ]; then
                die 1 "refusing to copy results over a symlink: .aod/results/$name.wt-$TASK"
            fi
            cp -- "$src" "$alt" || die 1 "cannot copy results file $name"
            printf 'results collision: %s differs; copied as %s.wt-%s\n' "$name" "$name" "$TASK"
        fi
    done
fi

# ---------------------------------------------------------------------------
# Step 3: wip commit inside the worktree (--no-verify: no node_modules there)
# ---------------------------------------------------------------------------
# CUR_HEAD (checked above) is still current: nothing between there and here moves HEAD.
CUR_BRANCH="$CUR_HEAD"
SCOPE=""
case "$CUR_BRANCH" in
    [0-9][0-9][0-9]-*) SCOPE="(${CUR_BRANCH%%-*})" ;;
esac

if ! git -C "$WT" add -A >/dev/null 2>&1; then
    die 1 "git add -A failed in the worktree for $TASK"
fi
if git -C "$WT" diff --cached --quiet >/dev/null 2>&1; then
    :
else
    if ! COMMIT_OUT="$(git -C "$WT" commit -q --no-verify -m "wip$SCOPE: $TASK ($AGENT) in worktree" 2>&1)"; then
        die 1 "wip commit failed for $TASK: $COMMIT_OUT"
    fi
fi

# ---------------------------------------------------------------------------
# Step 4: the writer committed something
# ---------------------------------------------------------------------------
COUNT="$(git rev-list --count "$BASE..$BRANCH" 2>/dev/null)" || COUNT=""
if [ -z "$COUNT" ]; then
    die 1 "cannot count commits in $BASE..$BRANCH for $TASK"
fi
if [ "$COUNT" = "0" ]; then
    die 6 "$TASK reported success but made no tracked changes"
fi

# ---------------------------------------------------------------------------
# Step 5: ancestry (before forbidden paths: a stale base would show tasks.md reverted)
# ---------------------------------------------------------------------------
if ! git merge-base --is-ancestor "$BASE" "$BRANCH" >/dev/null 2>&1; then
    die 3 "$TASK worktree does not descend from BASE_SHA"
fi

# ---------------------------------------------------------------------------
# Step 6: forbidden paths (NUL-separated, no rename detection)
# ---------------------------------------------------------------------------
TMP_FILE="$(mktemp "${TMPDIR:-/tmp}/worktree-merge.XXXXXX")" || die 1 "mktemp failed"
TMP_LC="$TMP_FILE.lc"
if ! git diff --no-renames --name-only -z "$BASE" "$BRANCH" -- >"$TMP_FILE" 2>/dev/null; then
    die 1 "git diff failed for $TASK"
fi
# Also every path touched by ANY commit in BASE..BRANCH (Revision 2): the step 3 wip commit runs
# `git add -A`, which on a case-sensitive volume deletes an index-only `Tasks.md` entry the writer
# committed, so the net diff can hide a forbidden path the writer did touch.
if ! git log -m --no-renames --name-only -z --format= "$BASE..$BRANCH" -- >>"$TMP_FILE" 2>/dev/null; then
    die 1 "git log failed for $TASK"
fi
# Revision 2 (T032 M2): compare case-insensitively (APFS/NTFS fold Tasks.md onto tasks.md).
# A lower-cased copy is read in lockstep with the original so reported paths keep their case.
if ! tr 'A-Z' 'a-z' <"$TMP_FILE" >"$TMP_LC"; then
    die 1 "cannot normalize the changed-path list for $TASK"
fi
FORBIDDEN=""
exec 3<"$TMP_FILE" 4<"$TMP_LC"
while IFS= read -r -d '' p <&3 && IFS= read -r -d '' lp <&4; do
    case "$lp" in
        tasks.md|agent-assignments.md|build-review.md|*/tasks.md|*/agent-assignments.md|*/build-review.md|.aod/run-state.json|.aod/pr-mode/*)
            case ", $FORBIDDEN, " in
                *", $p, "*) ;;
                *)
                    if [ -z "$FORBIDDEN" ]; then
                        FORBIDDEN="$p"
                    else
                        FORBIDDEN="$FORBIDDEN, $p"
                    fi
                    ;;
            esac
            ;;
    esac
done
exec 3<&- 4<&-
if [ -n "$FORBIDDEN" ]; then
    die 5 "$TASK changed a main-session file: $FORBIDDEN"
fi

# ---------------------------------------------------------------------------
# Step 7: merge --no-ff; conflict detection through MERGE_HEAD
# ---------------------------------------------------------------------------
if ! MERGE_OUT="$(git merge --no-ff --no-edit -q -m "merge $TASK ($AGENT)" "$BRANCH" 2>&1)"; then
    if git rev-parse -q --verify MERGE_HEAD >/dev/null 2>&1; then
        CONFLICTS="$(git diff --name-only --diff-filter=U 2>/dev/null)" || CONFLICTS=""
        EARLIER=""
        FILES=""
        OLD_IFS="$IFS"
        IFS='
'
        set -f
        for f in $CONFLICTS; do
            if [ -z "$FILES" ]; then
                FILES="$f"
            else
                FILES="$FILES, $f"
            fi
            SUBJECTS="$(git log --first-parent --merges --format=%s "$BASE..HEAD" -- "$f" 2>/dev/null)" || SUBJECTS=""
            for s in $SUBJECTS; do
                case "$s" in
                    "merge "*)
                        rest="${s#merge }"
                        t="${rest%% *}"
                        case ",$EARLIER," in
                            *",$t,"*) ;;
                            *) if [ -z "$EARLIER" ]; then EARLIER="$t"; else EARLIER="$EARLIER,$t"; fi ;;
                        esac
                        ;;
                esac
            done
        done
        set +f
        IFS="$OLD_IFS"
        git merge --abort >/dev/null 2>&1 || true
        if [ -z "$FILES" ]; then
            die 1 "merge of $TASK failed with no conflicting files (merge aborted): $MERGE_OUT"
        fi
        if [ -z "$EARLIER" ]; then
            EARLIER="an earlier task"
        fi
        die 4 "conflict merging $TASK with $EARLIER: $FILES"
    fi
    die 1 "merge of $TASK failed: $MERGE_OUT"
fi

# ---------------------------------------------------------------------------
# Step 8: unlock (tolerant), remove, delete the branch
# ---------------------------------------------------------------------------
git worktree unlock "$WT" >/dev/null 2>&1 || true
if ! RM_OUT="$(git worktree remove "$WT" 2>&1)"; then
    msg "cleanup failure (merge of $TASK is already done): worktree remove failed: $RM_OUT"
    exit 1
fi
if ! BR_OUT="$(git branch -D "$BRANCH" 2>&1)"; then
    msg "cleanup failure (merge of $TASK is already done): branch delete failed: $BR_OUT"
    exit 1
fi

printf 'merged %s (%s)\n' "$TASK" "$AGENT"
exit 0
