#!/usr/bin/env bash
# reviewer-guard.sh <agent> - PreToolUse guard that keeps reviewer agents read-only (feature 209, FR-001..003, FR-008, FR-009).
#
# Registered in the frontmatter of product-manager, architect, team-lead and code-reviewer
# (each passes its own name as $1; registration lands in W5, this script is inert until then).
# Contract: specs/209-native-enforcement/contracts/hook-io.md §1 (decision table),
#           contracts/bash-allowlist.md (Bash rules), data-model.md §2 (Write target).
#
# stdin : one PreToolUse JSON object (data-model.md §1)
# exit  : 0 allow, 2 block (stderr: "AOD reviewer-guard: <reason>" and "→ <correct path>")
# Fail-closed: any internal error, timeout or unreadable input blocks (ERR/EXIT traps in the library).
#
# Decision order (first match wins), hook-io.md §1:
#   1  jq missing                                   -> 2
#   2  input unreadable / tool_name empty           -> 2
#   3  read-only session tools                      -> 0
#      SubagentHandback too: it only delivers the reviewer's own report (Claude Code auto mode)
#   3a Skill kb-query | aod-lens                    -> 0     3b other Skill -> 2
#   4  mcp__<server>__<get|list|read|search|view|describe>[_-...] (after the LAST "__") -> 0
#   5  Edit | NotebookEdit | Agent                  -> 2
#   6/7 Write: own results file only                (identity, root, name, path, symlink checks)
#   8/9 Bash: scanner + per-command allowlist       (half b)
#   10 anything else                                -> 2
# Identity ($1 authoritative, agent_type must match when present) and "project root unknown"
# apply to Write and Bash only: the earlier rows are harmless reads.

LC_ALL=C
export LC_ALL

RG_AGENT="${1:-}"
case "${BASH_SOURCE[0]}" in
    */*) RG_DIR="${BASH_SOURCE[0]%/*}" ;;
    *) RG_DIR="." ;;
esac

if [ ! -r "$RG_DIR/lib/aod-hook-lib.sh" ]; then
    printf 'AOD reviewer-guard: hook library missing (%s/lib/aod-hook-lib.sh)\n' "$RG_DIR" >&2
    printf '→ %s\n' "restore .claude/hooks/lib/aod-hook-lib.sh (run /aod.update), then retry" >&2
    exit 2
fi
# shellcheck source=lib/aod-hook-lib.sh
. "$RG_DIR/lib/aod-hook-lib.sh"

aod_hook_init reviewer-guard 1

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

rg_agent_label() {
    case "$RG_AGENT" in
        product-manager|architect|team-lead|code-reviewer) printf '%s' "$RG_AGENT" ;;
        *) printf '%s' "<agent>" ;;
    esac
    return 0
}

# Write and Bash: identity ($1 authoritative, agent_type must agree) and project root.
# Sets RG_ROOT.
rg_identity_and_root() {
    local at
    case "$RG_AGENT" in
        product-manager|architect|team-lead|code-reviewer) ;;
        *)
            aod_hook_block "reviewer identity '$RG_AGENT' is missing or invalid; Write and Bash are blocked" \
                "register the guard as reviewer-guard.sh <product-manager|architect|team-lead|code-reviewer>"
            ;;
    esac
    at="$RG_AT"
    if [ -n "$at" ] && [ "$at" != "$RG_AGENT" ]; then
        aod_hook_block "identity mismatch (agent_type '$at', registered '$RG_AGENT')" \
            "the guard registration and the running agent must agree; fix the agent frontmatter"
    fi
    RG_ROOT=""
    RG_ROOT=$(trap - ERR; aod_hook_root --env-only) || RG_ROOT=""
    if [ -z "$RG_ROOT" ]; then
        aod_hook_block "project root unknown (CLAUDE_PROJECT_DIR is unset or invalid); Write and Bash are blocked" \
            "run the agent through Claude Code, which sets CLAUDE_PROJECT_DIR"
    fi
    return 0
}

# MCP name check. The text after the LAST "__" must start with get|list|read|search|view|describe
# as a whole word (end, "_" or "-" follows). The WHOLE tool part after "mcp__<server>__" must
# contain no token (split on "_" and "-") from: and, or, write, delete, create, update, set,
# remove, insert, put, post, patch, replace, merge, exec, run (T032 M7, coordinator decision:
# mcp__s__delete__get and mcp__srv__create__get_x both block). Return 2 = browser/device tool.
rg_mcp_allowed() {
    local rest name part srv t
    rest="${1#mcp__}"
    case "$rest" in
        ?*__*) ;;
        *) return 1 ;;
    esac
    name="${rest##*__}"
    part="${rest#*__}"
    srv="${rest%%__*}"
    # Browser and device tools (architect T033 F-1): blocked whatever their verb. Tokens of the
    # server name or of the whole tool part, case-insensitive, split on _ - and __.
    # The last pass leaves t as the normalized tool part, which the write-verb check below reads.
    for t in "$srv" "$part"; do
        t=$(trap - ERR; printf '%s' "$t" | tr 'A-Z' 'a-z')
        t="_${t//-/_}_"
        t="${t//__/_}"
        case "$t" in
            *_browser_*|*_chrome_*|*_chromium_*|*_playwright_*|*_puppeteer_*|*_selenium_*|*_devtools_*|*_computer_*|*_devices_*)
                return 2
                ;;
        esac
    done
    case "$name" in
        get|get_*|get-*|list|list_*|list-*|read|read_*|read-*|search|search_*|search-*|view|view_*|view-*|describe|describe_*|describe-*)
            ;;
        *) return 1 ;;
    esac
    case "$t" in
        *_and_*|*_or_*|*_write_*|*_delete_*|*_create_*|*_update_*|*_set_*|*_remove_*|*_insert_*|*_put_*|*_post_*|*_patch_*|*_replace_*|*_merge_*|*_exec_*|*_run_*)
            return 1
            ;;
    esac
    return 0
}

# ---------------------------------------------------------------------------
# Write: only <root>/.aod/results/<agent>[-<suffix>][.revision].md
# ---------------------------------------------------------------------------

rg_write_deny() {
    local hint
    hint=".aod/results/$(rg_agent_label)[-<suffix>].md or .aod/results/$(rg_agent_label)[-<suffix>].revision.md"
    if [ ! -d "$RG_ROOT/.aod/results" ]; then
        hint="create .aod/results/ (the calling command should have), then write $hint"
    fi
    aod_hook_block "reviewers write only their own results files" "$hint"
    return 0
}

# Basename rule: ^<agent>(-[A-Za-z0-9._-]+)?(\.revision)?\.md$  (written with case, no regex)
rg_write_name_ok() {
    local base="$1" rest suf
    case "$base" in
        "$RG_AGENT"*) rest="${base#"$RG_AGENT"}" ;;
        *) return 1 ;;
    esac
    case "$rest" in
        .md|.revision.md) return 0 ;;
        -*.md)
            suf="${rest#-}"
            suf="${suf%.md}"
            if [ -z "$suf" ]; then
                return 1
            fi
            case "$suf" in
                *[!A-Za-z0-9._-]*) return 1 ;;
            esac
            return 0
            ;;
    esac
    return 1
}

rg_write() {
    local p dir base pdir want
    p="$RG_FPATH"
    if [ -z "$p" ]; then
        rg_write_deny
    fi
    # The Write tool takes absolute paths; a relative one cannot be tied to a directory here.
    case "$p" in
        /*) ;;
        *) rg_write_deny ;;
    esac
    case "/$p/" in
        */../*) rg_write_deny ;;
    esac
    base="${p##*/}"
    dir="${p%/*}"
    if [ -z "$dir" ]; then
        dir="/"
    fi
    if ! rg_write_name_ok "$base"; then
        rg_write_deny
    fi
    pdir=""
    pdir=$(trap - ERR; cd -P -- "$dir" 2>/dev/null && pwd -P) || pdir=""
    want="$RG_ROOT/.aod/results"
    if [ -z "$pdir" ] || [ "$pdir" != "$want" ]; then
        rg_write_deny
    fi
    if [ -L "$p" ]; then
        rg_write_deny
    fi
    if [ -e "$p" ] && [ ! -f "$p" ]; then
        rg_write_deny
    fi
    return 0
}

# ---------------------------------------------------------------------------
# Bash: scanner, then every segment against the per-command allowlists
# (bash-allowlist.md §1-§4). A segment passes only when its command is listed,
# every normalized flag is on that command's list and the positional bound holds.
# Spec strings use the aod_norm_flags grammar (see lib header):
#   -x bool, -x: value, -[abc] bool group, --n bool, --n: value, --n? optional (=V only),
#   # = -<digits>, @stop = stop at first positional.
# Anything not listed blocks (awk perl python make npx tee cp mv rm xargs env ... included).
# ---------------------------------------------------------------------------

RG_WHY=""
RG_GIT_SUB=""

RG_SPEC_GIT_LOG='-n: -p # --oneline --stat --name-only --name-status --format? --pretty? --graph --decorate? --all --follow --since: --until: --author: --grep: --max-count: --reverse --first-parent --merges --no-merges --date? --abbrev-commit? --patch --no-patch --shortstat --numstat --diff-filter?'
RG_SPEC_GIT_DIFF='-U: -w -b --stat --name-only --name-status --cached --staged --diff-filter? --unified? --word-diff? --no-index --shortstat --numstat --color? --no-color'
RG_SPEC_GIT_SHOW='-s --stat --name-only --name-status --format? --pretty? --oneline --no-patch'
RG_SPEC_GIT_STATUS='-s -b -u --short --branch --porcelain? --untracked-files? --ignored?'
RG_SPEC_GIT_LSFILES='-[comdsz] --cached --others --modified --deleted --stage --exclude-standard --error-unmatch'
RG_SPEC_GIT_REVPARSE='-q --short? --abbrev-ref? --verify --show-toplevel --git-dir --git-common-dir --is-inside-work-tree'
RG_SPEC_GIT_GREP='-[nilcwEFI] -e: --count --files-with-matches --line-number --ignore-case --cached --untracked'
RG_SPEC_GIT_BLAME='-L: -[wse] --porcelain --line-porcelain'
RG_SPEC_GIT_MERGEBASE='--is-ancestor --all --fork-point'
RG_SPEC_GIT_CATFILE='-[tsep]'
RG_SPEC_GIT_BRANCH='-[arv] --list --show-current --contains --merged --no-merged'
RG_SPEC_GH_VIEW='-c -R: --json: --jq: --comments --repo:'
RG_SPEC_GH_LIST='-L: -s: -l: -R: -S: --json: --jq: --limit: --state: --label: --repo: --search: --base: --head: --author:'
RG_SPEC_GH_PRDIFF='-R: --name-only --repo: --color?'
RG_SPEC_GH_CHECKS='-R: --json: --jq: --repo: --required'
RG_SPEC_GH_RUN='-R: -L: -b: --json: --jq: --repo: --limit: --branch: --log --log-failed'
RG_SPEC_GH_API='-H: -q: --jq: --paginate --header: --slurp'
RG_SPEC_GREP='-[rRnilLcwxvEFHhoqsIA:B:C:m:e:] --include: --exclude: --exclude-dir: --color? --count --files-with-matches --line-number --ignore-case --fixed-strings --extended-regexp --max-count:'
RG_SPEC_RG='-[nilcwFSug:t:A:B:C:m:e:] --glob: --type: --files --files-with-matches --count --hidden --no-ignore --max-count: --fixed-strings'

# rg_nf <spec> <from-index>: normalize AOD_WORDS[from..]; on reject set RG_WHY and return 1.
rg_nf() {
    local spec="$1" from="$2"
    local -a rest
    rest=("${AOD_WORDS[@]:$from}")
    if aod_norm_flags "$spec" ${rest[@]+"${rest[@]}"}; then
        return 0
    fi
    RG_WHY="$AOD_NF_ERR: $AOD_NF_BAD"
    return 1
}

# rg_pos <min> <max> (max -1 = unlimited)
rg_pos() {
    if [ "$AOD_NF_NPOS" -lt "$1" ] || { [ "$2" -ge 0 ] && [ "$AOD_NF_NPOS" -gt "$2" ]; }; then
        RG_WHY="wrong number of operands ($AOD_NF_NPOS)"
        return 1
    fi
    return 0
}

# Print-only sed checker -------------------------------------------------------
# rg_sed_addr <string>: consume one address (number, $, /re/, \cREc). Sets RG_SED_REST.
# Returns 0 consumed, 1 no address here, 2 malformed.
rg_sed_addr() {
    local s="$1" c d i n
    c="${s:0:1}"
    case "$c" in
        [0-9])
            RG_SED_REST="${s#"${s%%[!0-9]*}"}"
            return 0
            ;;
        '$')
            RG_SED_REST="${s:1}"
            return 0
            ;;
        '/')
            d="/"
            i=1
            ;;
        '\')
            d="${s:1:1}"
            if [ -z "$d" ]; then
                return 2
            fi
            i=2
            ;;
        *)
            return 1
            ;;
    esac
    n=${#s}
    while [ "$i" -lt "$n" ]; do
        c="${s:$i:1}"
        if [ "$c" = '\' ]; then
            i=$((i + 2))
            continue
        fi
        if [ "$c" = "$d" ]; then
            RG_SED_REST="${s:$((i + 1))}"
            return 0
        fi
        i=$((i + 1))
    done
    return 2
}

# One command: ^\s*(<addr>(,<addr>)?)?\s*!?\s*[p=lq]\s*$
rg_sed_piece_ok() {
    local p="$1" rc
    p="${p#"${p%%[![:space:]]*}"}"
    if [ -z "$p" ]; then
        return 0
    fi
    if rg_sed_addr "$p"; then
        p="${RG_SED_REST#"${RG_SED_REST%%[![:space:]]*}"}"
        if [ "${p:0:1}" = "," ]; then
            p="${p#,}"
            p="${p#"${p%%[![:space:]]*}"}"
            if rg_sed_addr "$p"; then
                p="$RG_SED_REST"
            else
                return 1
            fi
        fi
    else
        rc=$?
        if [ "$rc" = 2 ]; then
            return 1
        fi
    fi
    p="${p#"${p%%[![:space:]]*}"}"
    if [ "${p:0:1}" = "!" ]; then
        p="${p#!}"
        p="${p#"${p%%[![:space:]]*}"}"
    fi
    case "$p" in
        p|=|l|q) return 0 ;;
        [p=lq][[:space:]]*)
            p="${p:1}"
            if [ -z "${p#"${p%%[![:space:]]*}"}" ]; then
                return 0
            fi
            return 1
            ;;
    esac
    return 1
}

rg_sed_script_ok() {
    local scr="$1" piece more=1
    scr="${scr//$'\n'/;}"
    while [ "$more" = 1 ]; do
        case "$scr" in
            *\;*)
                piece="${scr%%;*}"
                scr="${scr#*;}"
                ;;
            *)
                piece="$scr"
                scr=""
                more=0
                ;;
        esac
        if ! rg_sed_piece_ok "$piece"; then
            RG_WHY="sed script is not print-only (only p, =, l, q with optional addresses)"
            return 1
        fi
    done
    return 0
}

# Per-command checkers ---------------------------------------------------------

# Filter strings (jq, yq, gh --jq/-q) that could read the environment or other files (T032 H2).
# Case-insensitive substring match; jq has no dynamic identifiers, yq's eval is listed too.
rg_filter_ok() {
    local f
    f=$(trap - ERR; printf '%s' "$1" | tr 'A-Z' 'a-z')
    case "$f" in
        *env*|*input_filename*|*'$__prog_args'*|*load*|*import*|*include*|*eval*)
            RG_WHY="filter could read the environment or other files"
            return 1
            ;;
    esac
    return 0
}

# Check the first <n> positionals (the filter, plus values of --arg/--argjson that land there).
rg_filter_positionals() {
    local n="$1" k=0
    while [ "$k" -lt "$n" ] && [ "$k" -lt "$AOD_NF_NPOS" ]; do
        rg_filter_ok "${AOD_NF_POS[$k]}" || return 1
        k=$((k + 1))
    done
    return 0
}

# --jq / -q values of the last normalization.
rg_filter_flags() {
    local k=0
    while [ "$k" -lt "$AOD_NF_N" ]; do
        case "${AOD_NF_FLAGS[$k]}" in
            --jq|-q) rg_filter_ok "${AOD_NF_VALS[$k]}" || return 1 ;;
        esac
        k=$((k + 1))
    done
    return 0
}

# Directory containment (T032 L6, Revision 4 W3). Every `cd` operand and every `git -C` value
# must resolve (cd -P, so symlinks count) to an existing directory inside the canonical project
# root. The directory a command runs in is not known statically (cd may sit in a pipeline
# subshell, behind && or ||), so relative values are resolved from EVERY candidate directory:
# RG_DIRS = the input's cwd (else the root) plus every directory a validated `cd` could have
# reached. All results must lie inside the root; at most 8 distinct candidates are kept.
# `git` without -C therefore always runs in a directory already known to be inside the root.
RG_DIRS=()
RG_NEWDIRS=()

# rg_resolve_in_root <value> <candidate>...: sets RG_NEWDIRS to the resolved directories.
# Returns 1 for a value bash would expand or search differently (~, -, CDPATH) or when any
# result is missing or outside the root.
rg_resolve_in_root() {
    local v="$1" p d
    shift
    RG_NEWDIRS=()
    case "$v" in
        ''|-|'~'*) return 1 ;;
        /*|.|./*|..|../*) ;;
        *)
            if [ -n "${CDPATH:-}" ]; then
                return 1
            fi
            ;;
    esac
    for p in "$@"; do
        d=$(trap - ERR; cd -P -- "$p" 2>/dev/null && cd -P -- "$v" 2>/dev/null && pwd -P) || d=""
        case "$d/" in
            "$RG_ROOT"/*) ;;
            *) return 1 ;;
        esac
        RG_NEWDIRS[${#RG_NEWDIRS[@]}]="$d"
    done
    return 0
}

# git -C values apply in order (each relative to the previous one).
rg_git_c_ok() {
    local k=0 v
    local -a cand
    cand=("${RG_DIRS[@]}")
    while [ "$k" -lt "$AOD_NF_N" ]; do
        if [ "${AOD_NF_FLAGS[$k]}" = "-C" ]; then
            v="${AOD_NF_VALS[$k]}"
            if ! rg_resolve_in_root "$v" "${cand[@]}"; then
                RG_WHY="git -C $v is not an existing directory inside the project root"
                return 1
            fi
            cand=("${RG_NEWDIRS[@]}")
        fi
        k=$((k + 1))
    done
    return 0
}

# cd <dir>: the target must satisfy the same containment; it then joins RG_DIRS.
rg_cd_ok() {
    local v="${AOD_NF_POS[0]}" d j dup
    if ! rg_resolve_in_root "$v" "${RG_DIRS[@]}"; then
        RG_WHY="cd $v is not an existing directory inside the project root"
        return 1
    fi
    for d in "${RG_NEWDIRS[@]}"; do
        dup=0
        for j in "${RG_DIRS[@]}"; do
            if [ "$j" = "$d" ]; then
                dup=1
            fi
        done
        if [ "$dup" = 0 ]; then
            if [ "${#RG_DIRS[@]}" -ge 8 ]; then
                RG_WHY="too many different directories in one command (limit 8)"
                return 1
            fi
            RG_DIRS[${#RG_DIRS[@]}]="$d"
        fi
    done
    return 0
}

rg_check_find() {
    local k=1 w
    # leading options
    while [ "$k" -lt "$AOD_NWORDS" ]; do
        case "${AOD_WORDS[$k]}" in
            -L|-H|-P|-E) k=$((k + 1)) ;;
            *) break ;;
        esac
    done
    # paths
    while [ "$k" -lt "$AOD_NWORDS" ]; do
        case "${AOD_WORDS[$k]}" in
            -*|'('|')'|'!') break ;;
            *) k=$((k + 1)) ;;
        esac
    done
    # expression: only listed primaries
    while [ "$k" -lt "$AOD_NWORDS" ]; do
        w="${AOD_WORDS[$k]}"
        case "$w" in
            -name|-iname|-path|-ipath|-type|-maxdepth|-mindepth|-newer|-mtime|-mmin|-size|-perm|-regex|-iregex)
                if [ $((k + 1)) -ge "$AOD_NWORDS" ]; then
                    RG_WHY="find $w needs a value"
                    return 1
                fi
                k=$((k + 2))
                ;;
            -empty|-print|-print0|-prune|-not|'!'|-a|-and|-o|-or|'('|')')
                k=$((k + 1))
                ;;
            *)
                RG_WHY="find expression '$w' is not allowed"
                return 1
                ;;
        esac
    done
    return 0
}

rg_check_git() {
    local sub
    rg_nf '-C: @stop' 1 || return 1
    rg_git_c_ok || return 1
    if [ "$AOD_NF_NPOS" -lt 1 ]; then
        RG_WHY="git needs a subcommand"
        return 1
    fi
    AOD_WORDS=("${AOD_NF_POS[@]:0:$AOD_NF_NPOS}")
    AOD_NWORDS="${#AOD_WORDS[@]}"
    sub="${AOD_WORDS[0]}"
    RG_GIT_SUB="$sub"
    case "$sub" in
        log) rg_nf "$RG_SPEC_GIT_LOG" 1 || return 1 ;;
        diff) rg_nf "$RG_SPEC_GIT_DIFF" 1 || return 1 ;;
        show) rg_nf "$RG_SPEC_GIT_SHOW" 1 || return 1 ;;
        status) rg_nf "$RG_SPEC_GIT_STATUS" 1 || return 1 ;;
        ls-files) rg_nf "$RG_SPEC_GIT_LSFILES" 1 || return 1 ;;
        rev-parse) rg_nf "$RG_SPEC_GIT_REVPARSE" 1 || return 1 ;;
        grep) rg_nf "$RG_SPEC_GIT_GREP" 1 || return 1 ;;
        blame)
            rg_nf "$RG_SPEC_GIT_BLAME" 1 || return 1
            rg_pos 1 2 || return 1
            ;;
        merge-base)
            rg_nf "$RG_SPEC_GIT_MERGEBASE" 1 || return 1
            if aod_nf_has --fork-point; then
                rg_pos 1 2 || return 1
            else
                rg_pos 2 2 || return 1
            fi
            ;;
        cat-file)
            rg_nf "$RG_SPEC_GIT_CATFILE" 1 || return 1
            rg_pos 1 1 || return 1
            ;;
        branch)
            rg_nf "$RG_SPEC_GIT_BRANCH" 1 || return 1
            if aod_nf_has --list; then
                :
            elif aod_nf_has --contains || aod_nf_has --merged || aod_nf_has --no-merged; then
                rg_pos 0 1 || return 1
            else
                rg_pos 0 0 || return 1
            fi
            ;;
        *)
            RG_WHY="git $sub is not on the list"
            return 1
            ;;
    esac
    return 0
}

rg_check_gh() {
    local grp="${AOD_WORDS[1]:-}" sub="${AOD_WORDS[2]:-}" k v
    case "$grp $sub" in
        'issue view'|'pr view')
            rg_nf "$RG_SPEC_GH_VIEW" 3 || return 1
            rg_pos 1 1 || return 1
            ;;
        'issue list'|'pr list')
            rg_nf "$RG_SPEC_GH_LIST" 3 || return 1
            rg_pos 0 0 || return 1
            ;;
        'pr diff')
            rg_nf "$RG_SPEC_GH_PRDIFF" 3 || return 1
            rg_pos 1 1 || return 1
            ;;
        'pr checks')
            rg_nf "$RG_SPEC_GH_CHECKS" 3 || return 1
            rg_pos 1 1 || return 1
            ;;
        'run view'|'run list')
            rg_nf "$RG_SPEC_GH_RUN" 3 || return 1
            rg_pos 0 1 || return 1
            ;;
        'api '*)
            rg_nf "$RG_SPEC_GH_API" 2 || return 1
            rg_pos 1 1 || return 1
            case "${AOD_NF_POS[0]}" in
                graphql*|/graphql*)
                    RG_WHY="gh api graphql is not allowed"
                    return 1
                    ;;
                *://*)
                    RG_WHY="gh api takes a repository path, not a URL"
                    return 1
                    ;;
            esac
            k=0
            while [ "$k" -lt "$AOD_NF_N" ]; do
                case "${AOD_NF_FLAGS[$k]}" in
                    -H|--header)
                        v="${AOD_NF_VALS[$k]}"
                        case "$v" in
                            *$'\n'*)
                                RG_WHY="gh api header contains a newline"
                                return 1
                                ;;
                            Accept:*) ;;
                            *)
                                RG_WHY="gh api header must be an Accept: header"
                                return 1
                                ;;
                        esac
                        ;;
                esac
                k=$((k + 1))
            done
            ;;
        *)
            RG_WHY="gh $grp $sub is not on the list"
            return 1
            ;;
    esac
    rg_filter_flags || return 1
    return 0
}

rg_check_sed() {
    local k=0 have_e=0
    rg_nf '-[nEr] -e:' 1 || return 1
    if ! aod_nf_has -n; then
        RG_WHY="sed needs -n (print-only)"
        return 1
    fi
    while [ "$k" -lt "$AOD_NF_N" ]; do
        if [ "${AOD_NF_FLAGS[$k]}" = "-e" ]; then
            have_e=1
            rg_sed_script_ok "${AOD_NF_VALS[$k]}" || return 1
        fi
        k=$((k + 1))
    done
    if [ "$have_e" = 0 ]; then
        if [ "$AOD_NF_NPOS" -lt 1 ]; then
            RG_WHY="sed needs a script"
            return 1
        fi
        rg_sed_script_ok "${AOD_NF_POS[0]}" || return 1
    fi
    return 0
}

# rg_seg_check: AOD_WORDS holds the segment. Returns 0 pass, 1 fail (RG_WHY set).
rg_seg_check() {
    local cmd="${AOD_WORDS[0]}" k rg_jq_extra
    case "$cmd" in
        git) rg_check_git || return 1 ;;
        gh) rg_check_gh || return 1 ;;
        grep|ugrep) rg_nf "$RG_SPEC_GREP" 1 || return 1 ;;
        rg) rg_nf "$RG_SPEC_RG" 1 || return 1 ;;
        find) rg_check_find || return 1 ;;
        sed) rg_check_sed || return 1 ;;
        sort) rg_nf '-[nrufVhbs] -k: -t: --numeric-sort --reverse --unique --key: --field-separator: --version-sort' 1 || return 1 ;;
        uniq)
            rg_nf '-[cdui] -f: -s: --count --repeated --unique --ignore-case' 1 || return 1
            rg_pos 0 1 || return 1
            ;;
        yq)
            rg_nf '-[reP] -o: --output-format: --exit-status --prettyPrint' 1 || return 1
            rg_filter_positionals 2 || return 1
            ;;
        jq)
            rg_nf '-[rcesnSj] --arg: --argjson: --slurp --raw-output --compact-output --exit-status --null-input --sort-keys' 1 || return 1
            rg_jq_extra=0
            k=0
            while [ "$k" -lt "$AOD_NF_N" ]; do
                case "${AOD_NF_FLAGS[$k]}" in
                    --arg|--argjson) rg_jq_extra=$((rg_jq_extra + 1)) ;;
                esac
                k=$((k + 1))
            done
            rg_filter_positionals $((1 + rg_jq_extra)) || return 1
            ;;
        head) rg_nf '-q # -n: -c: --lines: --bytes:' 1 || return 1 ;;
        tail) rg_nf '-q -r # -n: -c: --lines: --bytes:' 1 || return 1 ;;
        wc) rg_nf '-[lwcm]' 1 || return 1 ;;
        cut) rg_nf '-[sd:f:c:b:] --delimiter: --fields:' 1 || return 1 ;;
        tr)
            rg_nf '-[dscC]' 1 || return 1
            rg_pos 1 2 || return 1
            ;;
        cat) rg_nf '-[nbvets]' 1 || return 1 ;;
        ls) rg_nf '-[1aAlhrtSdRFp]' 1 || return 1 ;;
        diff)
            rg_nf '-[urqwbBN] -U: --unified? --brief --recursive' 1 || return 1
            rg_pos 2 2 || return 1
            ;;
        comm)
            rg_nf '-[123]' 1 || return 1
            rg_pos 2 2 || return 1
            ;;
        shasum) rg_nf '-a: -c --check' 1 || return 1 ;;
        sha256sum) rg_nf '-c --check' 1 || return 1 ;;
        stat) rg_nf '-[Lxf:c:]' 1 || return 1 ;;
        realpath|basename|dirname) rg_nf '' 1 || return 1 ;;
        pwd|true)
            rg_nf '' 1 || return 1
            rg_pos 0 0 || return 1
            ;;
        cd)
            rg_nf '' 1 || return 1
            rg_pos 1 1 || return 1
            rg_cd_ok || return 1
            ;;
        echo) rg_nf '-n @stop' 1 || return 1 ;;
        printf) rg_nf '@stop' 1 || return 1 ;;
        test|'[') ;;
        bash)
            rg_nf '-n' 1 || return 1
            if ! aod_nf_has -n; then
                RG_WHY="bash is allowed only as bash -n <file>"
                return 1
            fi
            rg_pos 1 1 || return 1
            ;;
        *)
            RG_WHY="$cmd is not on the list"
            return 1
            ;;
    esac
    return 0
}

# An unquoted glob can expand to extra operands (T032 NEW-1: uniq ./*.t makes the 2nd operand an
# output file). It is accepted only where the command's positionals are unbounded read-only inputs.
rg_glob_cmd_ok() {
    # rg_check_git rewrites AOD_WORDS to start at the subcommand and sets RG_GIT_SUB.
    if [ -n "$RG_GIT_SUB" ]; then
        case "$RG_GIT_SUB" in
            log|diff|show|status|ls-files|grep|rev-parse) return 0 ;;
        esac
        return 1
    fi
    case "${AOD_WORDS[0]}" in
        cat|grep|ugrep|rg|ls|head|tail|wc|sort|cut|stat|shasum|sha256sum|realpath|basename|dirname|find|echo|printf|test|'[')
            return 0
            ;;
    esac
    return 1
}

# Block with the contract message, naming the failing segment. $3 overrides the hint.
rg_bash_deny() {
    local what="$1" why="$2" hint="${3:-ask for it in a REPRO REQUEST section of your results file}"
    what="${what//$'\n'/ }"
    what="${what//$'\t'/ }"
    if [ "${#what}" -gt 120 ]; then
        what="${what:0:117}..."
    fi
    why="${why//$'\n'/ }"
    aod_hook_block "$what is not on the reviewer read-only list ($why)" "$hint"
    return 0
}

rg_bash() {
    local cmd="$RG_CMD" k=0 fl j seg seg1
    RG_DIRS=("${RG_CWD:-$RG_ROOT}")
    if [ -z "$cmd" ]; then
        rg_bash_deny "(empty command)" "no command given"
    fi
    # Length cap first (T032 M1): the scanner is quadratic in bash 3.2.
    if [ "${#cmd}" -gt 8192 ]; then
        rg_bash_deny "(command of ${#cmd} bytes)" "longer than 8192 bytes" \
            "put the commands in a script file you can read with bash -n, or list them in a REPRO REQUEST section of your results file"
    fi
    if ! aod_scan_segments "$cmd"; then
        rg_bash_deny "$cmd" "unparseable: backslash, \$( ), \$'...', backtick, <<, <( ), >( ), <> or an unbalanced quote"
    fi
    if [ "$AOD_SEG_COUNT" -eq 0 ]; then
        rg_bash_deny "$cmd" "no command found"
    fi
    while [ "$k" -lt "$AOD_SEG_COUNT" ]; do
        fl="${AOD_SEG_FLAGS[$k]}"
        aod_words_of "${AOD_SEGS[$k]}"
        seg=""
        j=0
        while [ "$j" -lt "$AOD_NWORDS" ]; do
            seg="${seg}${seg:+ }${AOD_WORDS[$j]}"
            j=$((j + 1))
        done
        case "$fl" in
            *W*) rg_bash_deny "$seg" "output redirect" ;;
            *X*) rg_bash_deny "$seg" "variable expansion" ;;
            *E*) rg_bash_deny "$seg" "environment prefix" ;;
            *B*) rg_bash_deny "$seg" "background execution" ;;
            *K*) rg_bash_deny "$seg" "brace expansion not allowed" \
                    "quote the braces, for example 'HEAD@{1}'" ;;
            *D*) rg_bash_deny "$seg" "unquoted glob could expand to an option" \
                    "start the word with ./ (for example ./*.md), or quote the pattern" ;;
        esac
        j=0
        while [ "$j" -lt "$AOD_NWORDS" ]; do
            case "${AOD_WORDS[$j]}" in
                /proc|/proc/*|*/proc/*)
                    rg_bash_deny "$seg" "process internals (/proc) can expose the environment"
                    ;;
            esac
            j=$((j + 1))
        done
        RG_WHY=""
        RG_GIT_SUB=""
        if rg_seg_check; then
            :
        else
            rg_bash_deny "$seg" "$RG_WHY"
        fi
        case "$fl" in
            *G*)
                j=0
                while [ "$j" -lt "$AOD_NWORDS" ]; do
                    case "${AOD_WORDS[$j]}" in
                        /*)
                            seg1="${AOD_WORDS[$j]#/}"
                            seg1="${seg1%%/*}"
                            case "$seg1" in
                                *[?*[]*)
                                    rg_bash_deny "$seg" "a glob in the first component of an absolute path could reach /proc"
                                    ;;
                            esac
                            ;;
                    esac
                    j=$((j + 1))
                done
                if ! rg_glob_cmd_ok; then
                    rg_bash_deny "$seg" "an unquoted glob can expand to extra operands" \
                        "name the files explicitly (a glob is accepted only for cat, grep, rg, ls, head, tail, wc, sort, cut, stat, find, echo and the git log/diff/show/status/ls-files/grep/rev-parse reads)"
                fi
                ;;
        esac
        k=$((k + 1))
    done
    return 0
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

if ! aod_hook_have_jq; then
    aod_hook_block "jq required for reviewer enforcement" \
        "install jq (https://jqlang.github.io/jq/); the guard fails closed without it"
fi

# One jq spawn for every field the guard can need (speed, T032 M1 add-on).
aod_hook_fields .tool_name .tool_input.skill .tool_input.file_path .tool_input.command .agent_type .cwd
RG_TOOL="${AOD_HOOK_FIELDS[0]}"
RG_SKILL="${AOD_HOOK_FIELDS[1]}"
RG_FPATH="${AOD_HOOK_FIELDS[2]}"
RG_CMD="${AOD_HOOK_FIELDS[3]}"
RG_AT="${AOD_HOOK_FIELDS[4]}"
RG_CWD="${AOD_HOOK_FIELDS[5]}"
if [ -z "$RG_TOOL" ]; then
    aod_hook_block "unreadable hook input" "retry; if it persists the hook payload is malformed"
fi

case "$RG_TOOL" in
    Read|Glob|Grep|ToolSearch|WebFetch|WebSearch|ListAgents|TodoWrite|TaskCreate|TaskUpdate|TaskList|TaskGet|SubagentHandback)
        exit 0
        ;;
    Skill)
        case "$RG_SKILL" in
            kb-query|aod-lens) exit 0 ;;
        esac
        aod_hook_block "skill $RG_SKILL is not available to reviewers" \
            "reviewers may use only the kb-query and aod-lens skills"
        ;;
    mcp__*)
        RG_MCP_RC=0
        if rg_mcp_allowed "$RG_TOOL"; then
            exit 0
        else
            RG_MCP_RC=$?
        fi
        if [ "$RG_MCP_RC" = 2 ]; then
            aod_hook_block "browser and device tools are not available to reviewers" \
                "ask the main session to save the page text into a file you can Read"
        fi
        aod_hook_block "$RG_TOOL is not available to reviewers" \
            "reviewers may use MCP tools whose name starts with get, list, read, search, view or describe"
        ;;
    Edit|NotebookEdit|Agent)
        aod_hook_block "$RG_TOOL is not available to reviewers" \
            "propose changes in the revision file your prompt names (.aod/results/$(rg_agent_label)[-<suffix>].revision.md)"
        ;;
    Write)
        rg_identity_and_root
        rg_write
        exit 0
        ;;
    Bash)
        rg_identity_and_root
        rg_bash
        exit 0
        ;;
    *)
        aod_hook_block "$RG_TOOL is not available to reviewers" \
            "reviewers have read tools, Write to their own results file, and a read-only Bash list"
        ;;
esac
exit 0
