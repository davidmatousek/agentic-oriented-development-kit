#!/usr/bin/env bash
# heal-merge-guard.sh - PreToolUse(Bash) hook: never merge a PR that carries the
# e2e-heal label from an agent session ("merge in GitHub after review").
#
# Contract: specs/209-native-enforcement/contracts/hook-io.md section 4 (authoritative),
#           plan.md section 10, bash-allowlist.md scanner (via aod-hook-lib.sh).
#
#   1   raw stdin, with every " ' and \ deleted, lacks "merge" (any case) -> 0, before jq
#       (extension: raw \u00[4-7]x JSON escapes, which could spell "merge", force the full path;
#       Revision 4: backslash-newline pairs are removed first, and \u000a forces the full path)
#   1a  jq missing                                                         -> 2
#   1b  command unparseable -> 2 when the quote-stripped command matches the fixed merge
#       regex, else 0 (extension: unwrap rc 4/5 get the regex check, then best effort)
#   2   GH_HOST anywhere always blocks; GH_REPO and cd/pushd before the merge segment
#       block unless -R/--repo is given                                    -> 2
#   3   `gh ... pr merge [sel] [flags]`: value/boolean flags enumerated; unknown flag or
#       more than one positional                                           -> 2
#       lookup: gh pr view [sel] [-R repo] --json labels -q '.labels[].name' (10 s watchdog)
#   4   `gh api ... repos/<o>/<r>/pulls/<n>/merge` -> look up PR <n> in <o>/<r>
#   5   `gh api` with mergePullRequest / enablePullRequestAutoMerge        -> 2 unconditionally
#   6   `curl` with .../pulls/<n>/merge in a URL                           -> 2 unconditionally
#   7   e2e-heal among the labels                                          -> 2
#   8   lookup fails / times out                                           -> 2
#   9   lookup OK, no e2e-heal                                             -> 0
#   Revision 2 (T032): a merge segment is found at ANY word offset of every effective
#   segment (so ( gh .. ), { gh ..; }, then/do bodies, ! gh .. are covered; `echo gh pr
#   merge` is an accepted false positive); `gh alias` blocks; with gh + pr/api words and an
#   indirection signal ($, {, eval, source, alias) the full path runs and a first word
#   containing $ or {, or eval/source/., blocks; flag K (unquoted brace) behaves like an
#   unparseable command and blocks when gh+pr/api words are present; the lookup budget is 15 s
#   in total; label compare is case-insensitive.
#   Only "merge segments" (rows 3-6) are inspected. A command without one exits 0
#   (git merge, git merge-base, grep merge, worktree-merge.sh, pr-closeout.sh ...).
#
# Fail-closed after the fast path (ERR trap -> exit 2). Bash 3.2 compatible.

LC_ALL=C
export LC_ALL

HOOK_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)" || HOOK_DIR=""

# ---------------------------------------------------------------------------
# Row 1: fast path (no jq, no library, no traps)
# ---------------------------------------------------------------------------
INPUT=""
INPUT=$(cat) || INPUT=""

# Revision 4 (W1): a backslash-newline outside single quotes is a line join, so "m\<nl>erge" is
# "merge". In the raw JSON that pair is the four bytes \\\n (three backslashes, n); remove it
# first. Then turn the JSON escapes \n and \t into blanks: deleting only the backslash leaves a
# letter glued to the neighbouring word ("echo\ngh" -> "echongh"), which hid "gh" from the M4
# indirection test below. One sed, only when such an escape is present. Over-removal and
# over-conversion are safe: this test only has to over-trigger (no trigger word has an n or a t
# that matters). A newline spelled \u000a is not decoded here: it forces the full path.
RAW="$INPUT"
case "$INPUT" in
    *'\n'*|*'\t'*) RAW=$(printf '%s' "$INPUT" | sed -e 's/\\\\\\n//g' -e 's/\\[nt]/ /g') || RAW="merge" ;;
esac
# Delete " ' \ with one tr (bash 3.2's ${v//x/} is quadratic in the number of matches:
# minutes on a 40 KB command of quoted words) and look for "merge" in any case.
STRIPPED=$(printf '%s' "$RAW" | tr -d '\042\047\134') || STRIPPED="merge"
NEED_FULL=0
case "$STRIPPED" in
    *[mM][eE][rR][gG][eE]*) NEED_FULL=1 ;;
esac
case "$INPUT" in
    *'\u00'[4-7]*|*'\u000'[aA]*) NEED_FULL=1 ;;
esac
# M4 (T032): gh with pr/api/alias as separate words AND an indirection signal
# ($, {, eval, source, alias) could spell a merge without the literal text.
if [ "$NEED_FULL" -eq 0 ]; then
    case "$STRIPPED" in
        gh[!A-Za-z0-9_]*|*[!A-Za-z0-9_]gh[!A-Za-z0-9_]*)
            case "$STRIPPED" in
                *[!A-Za-z0-9_]pr[!A-Za-z0-9_]*|*[!A-Za-z0-9_]api[!A-Za-z0-9_]*|*[!A-Za-z0-9_]alias[!A-Za-z0-9_]*)
                    # the JSON wrapper itself holds two '{'; more means braces in the command
                    BRACES=$(printf '%s' "$STRIPPED" | tr -cd '{') || BRACES="{{{"
                    case "$STRIPPED" in
                        *'$'*|*eval*|*source*|*alias*) NEED_FULL=1 ;;
                    esac
                    if [ "${#BRACES}" -gt 2 ]; then NEED_FULL=1; fi
                    ;;
            esac
            ;;
    esac
fi
if [ "$NEED_FULL" -eq 0 ]; then
    exit 0
fi
GHPR=0
case "$STRIPPED" in
    gh[!A-Za-z0-9_]*|*[!A-Za-z0-9_]gh[!A-Za-z0-9_]*)
        case "$STRIPPED" in
            *[!A-Za-z0-9_]pr[!A-Za-z0-9_]*|*[!A-Za-z0-9_]api[!A-Za-z0-9_]*|*[!A-Za-z0-9_]alias[!A-Za-z0-9_]*) GHPR=1 ;;
        esac
        ;;
esac

# ---------------------------------------------------------------------------
# Full path: fail-closed
# ---------------------------------------------------------------------------
LIB="$HOOK_DIR/lib/aod-hook-lib.sh"
if [ -z "$HOOK_DIR" ] || [ ! -f "$LIB" ]; then
    printf 'AOD heal-merge: hook library missing (%s)\n' "lib/aod-hook-lib.sh" >&2
    printf '→ %s\n' "restore .claude/hooks/lib/aod-hook-lib.sh, or merge in GitHub after review" >&2
    exit 2
fi
# shellcheck source=lib/aod-hook-lib.sh
. "$LIB"

aod_hook_init heal-merge 1
# shellcheck disable=SC2034  # consumed by aod_hook_field
AOD_HOOK_INPUT="$INPUT"

aod_hook_need_jq "jq required to check PR labels" "install jq (https://jqlang.github.io/jq/), or merge in GitHub after review"

CMD=$(aod_hook_field .tool_input.command)
if [ -z "$CMD" ]; then
    exit 0
fi
# Revision 4 (W1): join backslash-newline lines first (grep is line-based, so "gh \<nl>pr merge"
# would otherwise match on neither line). Over-joining (inside single quotes, a comment) only
# widens the regex check. awk is linear; sed's N loop is not.
CMDJ="$CMD"
case "$CMD" in
    *$'\\\n'*)
        CMDJ=$(printf '%s\n' "$CMD" | awk '{ if (sub(/\\$/, "")) printf "%s", $0; else print $0 }') || CMDJ="$CMD"
        ;;
esac
CMDQ=$(printf '%s' "$CMDJ" | tr -d '\042\047\134')

HINT_GH="merge in GitHub after review"
HINT_BODY="merge in GitHub after review; if this is a commit or PR body, write it to a file and use git commit -F / gh pr create --body-file"
HINT_REPO="pass -R owner/repo, or merge in GitHub after review"
HINT_SEL="use gh pr merge <number> with the documented flags, or merge in GitHub after review"
HINT_LOOK="merge in GitHub after review, or retry"
MERGE_RE='gh([[:space:]].*)?[[:space:]]pr[[:space:]].*merge|/pulls/[0-9]+/merge|mergePullRequest|enablePullRequestAutoMerge'

# ---------------------------------------------------------------------------
# Row 1b: scan and unwrap
# ---------------------------------------------------------------------------
# T032 M1: the scanner is quadratic (252 s for 10,000 quoted words in 40 KB). An oversized
# command that got past the fast "merge" test never reaches it: it gets the same
# quote-stripped regex check as an unparseable command (block on a merge form, else allow).
if [ "${#CMD}" -gt 8192 ]; then
    GRC=0
    printf '%s\n' "$CMDQ" | grep -Eiq -- "$MERGE_RE" || GRC=$?
    if [ "$GRC" -eq 0 ]; then
        aod_hook_block "command too large to scan (${#CMD} bytes) and it looks like a PR merge" "$HINT_BODY"
    fi
    if [ "$GRC" -ne 1 ]; then
        aod_hook_die "internal error (merge pattern check failed)"
    fi
    exit 0
fi
UWRC=0
if aod_unwrap_command "$CMD"; then
    UWRC=0
else
    UWRC=$?
fi

# Flag K (an unquoted brace, T032 C1/M4) behaves like an unparseable command.
ANYK=0
k=0
while [ "$k" -lt "$AOD_SEG_COUNT" ]; do
    case "${AOD_SEG_FLAGS[$k]-}" in *K*) ANYK=1 ;; esac
    k=$((k + 1))
done
k=0
while [ "$k" -lt "$AOD_UW_COUNT" ]; do
    case "${AOD_UW_FLAGS[$k]-}" in *K*) ANYK=1 ;; esac
    k=$((k + 1))
done

if [ "$UWRC" -eq 3 ] || [ "$UWRC" -eq 4 ] || [ "$UWRC" -eq 5 ] || [ "$ANYK" -eq 1 ]; then
    GRC=0
    printf '%s\n' "$CMDQ" | grep -Eiq -- "$MERGE_RE" || GRC=$?
    if [ "$GRC" -eq 0 ]; then
        aod_hook_block "unparseable command that looks like a PR merge" "$HINT_BODY"
    fi
    if [ "$GRC" -ne 1 ]; then
        aod_hook_die "internal error (merge pattern check failed)"
    fi
    if [ "$ANYK" -eq 1 ] && [ "$GHPR" -eq 1 ]; then
        aod_hook_block "brace expansion in a command that mentions gh pr/api" "$HINT_GH"
    fi
    if [ "$UWRC" -eq 3 ]; then
        exit 0
    fi
fi

# GH_REPO / GH_HOST mentioned anywhere in the command (assignments, exports, +=,
# array forms; a bare `GH_REPO=x;` segment is dropped by the unwrapper).
HAS_GHREPO=0
HAS_GHHOST=0
case "$CMD" in *GH_REPO*) HAS_GHREPO=1 ;; esac
case "$CMD" in *GH_HOST*) HAS_GHHOST=1 ;; esac

# ---------------------------------------------------------------------------
# Lookup
# ---------------------------------------------------------------------------
CR=$'\r'
US=$'\001'

# lookup_labels <selector|""> <repo|"">: blocks (7 or 8) or returns 0 (row 9).
lookup_labels() {
    local sel="$1" repo="$2" argv_n=0 tmo wrc=0 found=0 l why
    local -a argv
    argv[0]=gh
    argv[1]='pr'
    argv[2]='view'
    argv_n=3
    if [ -n "$sel" ]; then
        argv[$argv_n]="$sel"
        argv_n=$((argv_n + 1))
    fi
    if [ -n "$repo" ]; then
        argv[$argv_n]=-R
        argv[$((argv_n + 1))]="$repo"
        argv_n=$((argv_n + 2))
    fi
    argv[$argv_n]=--json
    argv[$((argv_n + 1))]=labels
    argv[$((argv_n + 2))]=-q
    argv[$((argv_n + 3))]='.labels[].name'
    # 10 s per lookup, 15 s in total (T032 L4), under the snippet's 20 s hook timeout.
    tmo=$((15 - SECONDS))
    if [ "$tmo" -gt 10 ]; then tmo=10; fi
    if [ "$tmo" -lt 1 ]; then
        aod_hook_block "could not check PR labels (time budget exhausted)" "$HINT_LOOK"
    fi
    aod_watchdog_mktemp || aod_hook_die "internal error (temp file)"
    if aod_watchdog_run "$tmo" "$AOD_WATCHDOG_OUT" -- "${argv[@]}"; then
        wrc=0
    else
        wrc=$?
    fi
    if [ "$wrc" -ne 0 ]; then
        case "$wrc" in
            124) why="lookup timed out after ${tmo} s" ;;
            127) why="gh not found" ;;
            *) why="gh exited $wrc" ;;
        esac
        aod_hook_block "could not check PR labels ($why)" "$HINT_LOOK"
    fi
    if [ ! -r "$AOD_WATCHDOG_OUT" ]; then
        aod_hook_block "could not check PR labels (no output)" "$HINT_LOOK"
    fi
    while IFS= read -r l || [ -n "$l" ]; do
        l="${l%$CR}"
        case "$l" in
            [eE]2[eE]-[hH][eE][aA][lL]) found=1 ;;
        esac
    done < "$AOD_WATCHDOG_OUT"
    if [ "$found" -eq 1 ]; then
        aod_hook_block "PR carries e2e-heal" "$HINT_GH"
    fi
    return 0
}

# need_repo_check <explicit repo|"">: row 2.
need_repo_check() {
    local repo="$1"
    if [ "$HAS_GHHOST" -eq 1 ]; then
        aod_hook_block "could not verify the target repository" "$HINT_REPO"
    fi
    if [ -z "$repo" ]; then
        if [ "$SEEN_CD" -eq 1 ] || [ "$HAS_GHREPO" -eq 1 ]; then
            aod_hook_block "could not verify the target repository" "$HINT_REPO"
        fi
    fi
    return 0
}

# parse_merge_path <word>: 0 and MP_OWNER/MP_REPO/MP_NUM when it names .../pulls/<n>/merge.
MP_OWNER=""
MP_REPO=""
MP_NUM=""
parse_merge_path() {
    local w="$1" t n rest pre pre2 r o
    MP_OWNER=""
    MP_REPO=""
    MP_NUM=""
    case "$w" in
        */pulls/*) ;;
        *) return 1 ;;
    esac
    t="${w#*/pulls/}"
    n="${t%%/*}"
    case "$n" in
        ''|*[!0-9]*) return 1 ;;
    esac
    rest="${t#*/}"
    if [ "$rest" = "$t" ]; then
        return 1
    fi
    case "$rest" in
        merge|merge\?*|merge\#*|merge/) ;;
        *) return 1 ;;
    esac
    pre="${w%%/pulls/*}"
    case "$pre" in
        */repos/*|repos/*)
            r="${pre##*/}"
            pre2="${pre%/*}"
            o="${pre2##*/}"
            MP_OWNER="$o"
            MP_REPO="$r"
            ;;
    esac
    MP_NUM="$n"
    return 0
}

# norm_word <word>: strip compound-command punctuation ( { ! ; ) } from both ends -> NW.
NW=""
norm_word() {
    aod_strip_compound "$1" '({!' ');}'
    NW="$AOD_STRIPPED"
}

# handle_gh <index>: classify the gh invocation whose command word is SW[index].
NF_SPEC='-[dmrsb:F:t:A:R:] --body: --body-file: --subject: --author-email: --match-head-commit: --repo: --auto --disable-auto --delete-branch --admin --merge --rebase --squash'
handle_gh() {
    local g="$1" i j W NRW KIND MI SUB REPO UNK NF_RC RSEL RR RR2 JOINED
    local -a RWA
    i=$((g + 1))
    SUB=0
    REPO=""
    UNK=0
    KIND=""
    MI=0
    while [ "$i" -lt "$NSW" ]; do
        W="${SW[$i]}"
        case "$W" in
            -R|--repo)
                if [ $((i + 1)) -lt "$NSW" ]; then
                    REPO="${SW[$((i + 1))]}"
                    i=$((i + 2))
                else
                    UNK=1
                    i=$((i + 1))
                fi
                ;;
            --repo=*)
                REPO="${W#--repo=}"
                i=$((i + 1))
                ;;
            -R?*)
                REPO="${W#-R}"
                i=$((i + 1))
                ;;
            -*)
                UNK=1
                i=$((i + 1))
                ;;
            *)
                SUB=$((SUB + 1))
                if [ "$SUB" -eq 1 ]; then
                    case "$W" in
                        pr) ;;
                        api) KIND="api"; MI=$i; break ;;
                        alias)
                            aod_hook_block "could not verify gh alias definitions (an alias can hide a merge)" "$HINT_GH"
                            ;;
                        *) break ;;
                    esac
                else
                    if [ "$W" = "merge" ]; then
                        KIND="prmerge"
                        MI=$i
                    fi
                    break
                fi
                i=$((i + 1))
                ;;
        esac
    done

    if [ "$KIND" = "api" ]; then
        # rows 4 and 5
        JOINED=""
        j=$((MI + 1))
        while [ "$j" -lt "$NSW" ]; do
            JOINED="${JOINED} ${SW[$j]}"
            j=$((j + 1))
        done
        case "$JOINED" in
            *[mM][eE][rR][gG][eE][pP][uU][lL][lL][rR][eE][qQ][uU][eE][sS][tT]*|*[eE][nN][aA][bB][lL][eE][pP][uU][lL][lL][rR][eE][qQ][uU][eE][sS][tT][aA][uU][tT][oO][mM][eE][rR][gG][eE]*)
                aod_hook_block "GraphQL merge bypasses the e2e-heal check" "$HINT_GH"
                ;;
        esac
        j=$((MI + 1))
        while [ "$j" -lt "$NSW" ]; do
            if parse_merge_path "${SW[$j]}"; then
                RR="$REPO"
                RSEL="$MP_NUM"
                case "$MP_OWNER/$MP_REPO" in
                    /|*[!A-Za-z0-9._/-]*) RR2="" ;;
                    *) RR2="$MP_OWNER/$MP_REPO" ;;
                esac
                if [ -n "$RR2" ]; then RR="$RR2"; fi
                if [ -z "$MP_OWNER" ] || [ -z "$MP_REPO" ]; then
                    need_repo_check "$RR"
                else
                    case "$MP_OWNER/$MP_REPO" in
                        *'{'*) need_repo_check "" ;;
                        *) need_repo_check "$RR" ;;
                    esac
                fi
                case "$RR" in
                    -*) aod_hook_block "could not verify the target repository" "$HINT_REPO" ;;
                esac
                lookup_labels "$RSEL" "$RR"
                break
            fi
            j=$((j + 1))
        done
    elif [ "$KIND" = "prmerge" ]; then
        # row 3
        NRW=0
        j=$((MI + 1))
        while [ "$j" -lt "$NSW" ]; do
            case "${SW[$j]}" in
                ')'|'}'|';') ;;   # closing punctuation of a compound command
                *)
                    RWA[$NRW]="${SW[$j]}"
                    NRW=$((NRW + 1))
                    ;;
            esac
            j=$((j + 1))
        done
        case "$SFLAGS" in
            *X*) UNK=1 ;;
        esac
        RSEL=""
        NF_RC=0
        if [ "$NRW" -gt 0 ]; then
            if aod_norm_flags "$NF_SPEC" "${RWA[@]}"; then
                NF_RC=0
            else
                NF_RC=$?
            fi
        else
            if aod_norm_flags "$NF_SPEC"; then
                NF_RC=0
            else
                NF_RC=$?
            fi
        fi
        if [ "$NF_RC" -eq 2 ]; then
            aod_hook_die "internal error (bad flag spec)"
        fi
        if [ "$NF_RC" -ne 0 ] || [ "$UNK" -eq 1 ] || [ "$AOD_NF_NPOS" -gt 1 ]; then
            aod_hook_block "could not verify the PR selector" "$HINT_SEL"
        fi
        if [ "$AOD_NF_NPOS" -eq 1 ]; then
            RSEL="${AOD_NF_POS[0]}"
            case "$RSEL" in
                -*|*'$'*) aod_hook_block "could not verify the PR selector" "$HINT_SEL" ;;
            esac
        fi
        j=0
        while [ "$j" -lt "$AOD_NF_N" ]; do
            case "${AOD_NF_FLAGS[$j]}" in
                -R|--repo) REPO="${AOD_NF_VALS[$j]}" ;;
            esac
            j=$((j + 1))
        done
        case "$REPO" in
            -*) aod_hook_block "could not verify the target repository" "$HINT_REPO" ;;
        esac
        need_repo_check "$REPO"
        lookup_labels "$RSEL" "$REPO"
    fi
    return 0
}

# ---------------------------------------------------------------------------
# Walk the effective segments; look for gh / curl at ANY word offset
# ---------------------------------------------------------------------------
SEEN_CD=0
k=0
while [ "$k" -lt "$AOD_UW_COUNT" ]; do
    ENC="${AOD_UW_SEGS[$k]}"
    SFLAGS="${AOD_UW_FLAGS[$k]-}"
    # Only decode a segment that can matter (saves a decode for most segments).
    case "$ENC" in
        *gh*|*curl*|*'$'*|*'{'*|eval"$US"*|source"$US"*|."$US"*|cd"$US"*|pushd"$US"*|popd"$US"*|*'('*|*')'*) ;;
        *)
            k=$((k + 1))
            continue
            ;;
    esac
    SW=()
    NSW=0
    aod_words_of "$ENC"
    j=0
    while [ "$j" -lt "$AOD_NWORDS" ]; do
        SW[$j]="${AOD_WORDS[$j]}"
        j=$((j + 1))
    done
    NSW=$AOD_NWORDS

    if [ "$NSW" -gt 0 ]; then
        norm_word "${SW[0]}"
        B0="${NW##*/}"
        # M4: indirection in the command word while gh + pr/api words are present
        if [ "$GHPR" -eq 1 ]; then
            case "$B0" in
                eval|source|.)
                    aod_hook_block "could not verify an indirect command (eval/source) next to gh" "$HINT_GH"
                    ;;
            esac
            case "$NW" in
                *'$'*|*'{'*)
                    aod_hook_block "could not verify a command word with a variable or brace" "$HINT_GH"
                    ;;
            esac
        fi
        j=0
        while [ "$j" -lt "$NSW" ]; do
            norm_word "${SW[$j]}"
            case "${NW##*/}" in
                gh) handle_gh "$j" ;;
                curl)
                    c=$((j + 1))
                    while [ "$c" -lt "$NSW" ]; do
                        if parse_merge_path "${SW[$c]}"; then
                            aod_hook_block "merge via curl bypasses the e2e-heal check" "$HINT_GH"
                        fi
                        c=$((c + 1))
                    done
                    ;;
            esac
            j=$((j + 1))
        done
        case "$B0" in
            cd|pushd|popd) SEEN_CD=1 ;;
        esac
    fi
    k=$((k + 1))
done

exit 0
