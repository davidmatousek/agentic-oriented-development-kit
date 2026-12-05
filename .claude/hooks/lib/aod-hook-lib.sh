#!/usr/bin/env bash
# shellcheck disable=SC2034  # output globals are consumed by the sourcing hooks
# aod-hook-lib.sh - shared library for AOD enforcement hooks (feature 209, T009).
#
# SOURCE this file; do not execute it. bash 3.2 compatible (macOS /bin/bash).
# Contract: specs/209-native-enforcement/contracts/bash-allowlist.md §0-§2 and
#           contracts/hook-io.md (block message format).
#
# Rules this library follows (and expects of callers), plan §0:
#   - LC_ALL=C, no eval, no unquoted expansion of hook input, printf not echo,
#     case instead of [[ =~ ]], no declare -A / readarray / ${x,,} / |&.
#   - Library functions only return nonzero for documented "answers" (3, 4, 5...).
#     Under the fail-closed ERR trap a plain call that returns nonzero would
#     block, so call those as:  if aod_scan_segments "$cmd"; then ...; else rc=$?; ...; fi
#   - Inside $( ) the ERR trap still fires on a failing last command, even when the
#     substitution sits in an `if`. Put the expected-nonzero command in the
#     parentheses behind `|| true`, or start them with `trap - ERR;` (the library
#     does the latter). Example: n=$(grep -c x f || true)
#   - Arithmetic uses i=$((i + 1)), never ((i++)), which returns 1 when the
#     result is 0 and would fire the ERR trap.
#   - Empty arrays are expanded with the 3.2-safe idiom ${a[@]+"${a[@]}"}.
#
# External tools used: cat, jq (field extraction only), mktemp/sleep/kill/rm
# (watchdog). Nothing else.
#
# ---------------------------------------------------------------------------
# API SUMMARY
# ---------------------------------------------------------------------------
#
# Setup / exits
#   aod_hook_init <name> <failclosed:0|1>
#       Sets AOD_HOOK_NAME, LC_ALL=C, `set -E`, the ERR and EXIT traps, and reads
#       all of stdin into AOD_HOOK_INPUT. Call once, first, in the main shell.
#       failclosed=1: an ERR -> block (exit 2, "internal error"); EXIT with a
#                     status other than 0 or 2 -> exit 2.
#       failclosed=0: an ERR or odd EXIT status -> exit 0 (fail-open).
#       A stdin that cannot be read triggers the ERR trap (so exit 2 when
#       fail-closed). Replace the mode later with:  aod_hook_set_failclosed 0|1
#       (deploy-guard flips to 1 after a match). A script that installs its own
#       EXIT trap must call aod_hook__on_exit itself.
#   aod_hook_set_failclosed <0|1>
#   aod_hook_have_jq            return 0 when jq is on PATH, else 1 (use in `if`).
#   aod_hook_need_jq [msg [hint]]
#       Blocks (exit 2) when jq is missing; returns 0 otherwise. Default msg
#       "jq required". Callers choose WHEN to call it (deploy-guard row 2).
#   aod_hook_field <jq-path>
#       Prints the value at the jq path (e.g. .tool_input.command) on stdout, raw
#       (strings unquoted; other types as JSON). Absent or null -> prints nothing
#       and returns 0. Control characters other than \n and \t (decoded, so a JSON
#       \u0000 counts) make the value rejected: fail-closed -> block "control
#       character in hook input" (exit 2); fail-open -> return 4, no output.
#       Invalid JSON: fail-closed -> block "unreadable hook input"; fail-open ->
#       return 5. Use as  x=$(aod_hook_field .tool_name)  : a block raised inside
#       the $( ) exits only the subshell with 2, and the ERR handler of the caller
#       then exits 2 quietly (it does not print a second message when the status
#       is already 2). In fail-open mode guard it:  x=$(aod_hook_field .x) || x=""
#       Trailing newlines of the value are stripped by $( ). The path is a jq
#       filter fragment supplied by the hook author, never by hook input.
#   aod_hook_fields <jq-path>...
#       Several aod_hook_field lookups with ONE jq spawn. Results in
#       AOD_HOOK_FIELDS[0..n-1], argument order; "" for absent/null (a trailing
#       empty field may be unset: read it as ""). Same control-character /
#       bad-JSON behavior (fail-closed blocks; fail-open returns 4 / 5). Call it in
#       the main shell (it sets a global). Fields are \037-separated internally.
#   aod_hook_block <msg> <hint>
#       stderr: "AOD <name>: <msg>" then "→ <hint>" (second line omitted when the
#       hint is empty); exit 2. Must run in the main shell (or accept that inside
#       $( ) it only ends the subshell, see above).
#   aod_hook_die <msg>
#       Internal-error exit: fail-closed -> aod_hook_block with a generic hint;
#       fail-open -> exit 0 silently.
#   aod_hook_root [--env-only]
#       Prints the canonical (cd -P / pwd -P) project root taken from
#       $CLAUDE_PROJECT_DIR and returns 0, or returns 1 and prints nothing (variable
#       unset, empty or invalid; there is no fallback). Arguments are ignored
#       (reviewer-guard passes --env-only). Call as  root=$(aod_hook_root) || root=""
#
# Parsing
#   aod_scan_segments <command-string>
#       Quote-aware byte walk (bash-allowlist §1). Return codes:
#         0  parsed; results in the globals below
#         3  unparseable (a backslash outside single quotes that is not followed by a
#            newline, $(, $' (ANSI-C quoting),
#            backtick, <(, >(, << , <>, ;; or ;&, an unbalanced quote, or an input
#            redirect '<' with no target)
#       Results (globals, valid after rc 0; cleared on rc 3):
#         AOD_SEG_COUNT      number of segments (empty segments are dropped)
#         AOD_SEGS[i]        segment i, ENCODED words (see "Encoding")
#         AOD_SEG_FLAGS[i]   segment i flags: a string of letters (a set; letters
#                            may repeat; test with case "$f" in *W*) ...):
#                              W  an unquoted '>' that is not one of the three
#                                 exact tokens (also '&>')      -> reviewer: block
#                              X  '$' outside single quotes      -> reviewer: block
#                              E  first word is an assignment: NAME=v, NAME+=v, NAME[i]=v -> block
#                              I  an input redirect '<' was present (the '<' and
#                                 its target word are dropped from the words)
#                              B  segment was ended by a single '&' (background)
#                              P  an unquoted '(' or ')' appears in a word (kept in the word)
#                              R  one of >/dev/null, 2>/dev/null, 2>&1 was present
#                                 (dropped from the words; informational)
#                              K  an unquoted '{' or '}' (brace expansion rewrites
#                                 words AFTER any check: sort {-o,} f). Reviewer:
#                                 block. deploy-guard / heal-merge: treat the
#                                 command like an unparseable one (text fallback).
#                              G  an unquoted glob character (* ? or [...] with a
#                                 closing ]) appears in a word
#                              D  a G word whose FIRST character is a glob character
#                                 or '-': it can expand to an option-looking file
#                                 name. Reviewer: block. (./*, docs/*.md, a? are G only.)
#                              (Quoted braces and globs set nothing.)
#       Segment separators: ; && || | |& & and newline (unquoted). '(' and ')' are
#       NOT separators (find ( ... ) needs them); they stay in the word and set
#       flag P, so "(npm run deploy)" yields the first word "(npm": deploy-guard
#       and heal-merge must strip leading '(' themselves. ';;' and ';&' are
#       unparseable (they only exist inside case statements). Flags on an
#       otherwise empty segment carry over to the next real segment.
#       Line continuation and comments (Revision 4), both resolved BEFORE any other rule:
#       - a backslash immediately followed by a newline, outside single quotes (in a word,
#         between words, or inside double quotes), is removed together with the newline,
#         as bash does, so "gh --repo o/r \<nl> pr merge 5" scans as one segment. Not
#         joined: inside single quotes (literal), inside a comment, or for a backslash that
#         is not directly followed by a newline (that one stays and the command is
#         unparseable).
#       - an unquoted '#' at the START of a word (start of input, or after a blank, newline
#         or one of ; | & ( ) < >; not mid-word as in a#b, $#, ${#x}; not inside quotes)
#         begins a comment that runs to the next newline. Its text is dropped entirely (no
#         quote tracking inside it, no flags from it); the newline stays, so the next line
#         is its own segment. Without this, an apostrophe in a comment paired up with a
#         later quote and hid whole lines from every check.
#       Words: whitespace-split, quotes removed. The three redirect tokens are
#       recognized only at the start of a word, as the WHOLE word, followed by
#       end/whitespace/; | & newline, and BEFORE separator splitting.
#   aod_words_of <encoded-segment>
#       Decodes one AOD_SEGS[i] into AOD_WORDS[0..AOD_NWORDS-1] (global).
#   aod_strip_compound <word> <leading-set> <trailing-set>
#       Removes every leading char of <leading-set> and every trailing char of
#       <trailing-set> (literal characters) from <word> -> AOD_STRIPPED. deploy-guard
#       uses '(' and ')'; heal-merge uses '({!' and ');}' (see flag P above).
#   aod_scan_print
#       Debug/test helper: prints each segment as its words each followed by NUL,
#       then a newline ("one segment per line, NUL-separated words").
#   aod_unwrap_command <cmd>    scan + unwrap every segment, in order
#       Strips leading NAME=value assignments and the launchers env, command,
#       exec, nohup, time (any directory prefix, e.g. /usr/bin/env), then re-scans
#       the string of "bash|sh|zsh -c '<str>'" (clusters like -lc/-ec ok) up to
#       depth 3 and unwraps that too. Not handled (documented limit): sudo, nice,
#       timeout, xargs, eval, npx/npm exec etc. (the deploy guard owns its launcher
#       strip). Results (globals, reset on each call):
#         AOD_UW_COUNT       number of effective segments
#         AOD_UW_SEGS[k]     effective command, ENCODED words
#         AOD_UW_FLAGS[k]    outer flags + inner scan flags, same letters as above
#         AOD_UW_ENV[k]      ENCODED words 'NAME=value' stripped for that segment
#                            (outer assignments apply to inner -c commands too)
#       aod_unwrap_command re-runs the scanner, so it OVERWRITES AOD_SEGS /
#       AOD_SEG_FLAGS / AOD_SEG_COUNT. The nesting limit is AOD_UW_MAX_DEPTH
#       (default 3; settable only so tests can reach the limit with plain quoting).
#       Return codes (the arrays are always populated, best effort):
#         0  fully unwrapped (or nothing to unwrap)
#         3  a -c string (or, for aod_unwrap_command, the command) is unparseable;
#            the offending bash -c segment is emitted unchanged
#         4  nesting deeper than 3 levels, or more than 16 launcher words
#         5  a launcher option that is not understood, or -c without a string
#       Callers that fail closed (heal-merge) block on 3/4/5; deploy-guard ignores.
#
# Flag normalization
#   aod_norm_flags <spec> [word ...]
#       Normalizes the words of ONE command (pass the words after the command name,
#       e.g.  aod_norm_flags "$SPEC" "${AOD_WORDS[@]:1}"). The spec is ONE string of
#       space-separated tokens, written by the hook author:
#         -x           short boolean flag x
#         -x:          short flag x with a REQUIRED value (next word, or attached:
#                      -xVALUE, -x VALUE)
#         -[abc]       group of boolean short flags (compact form of -a -b -c)
#         -[ab:c]      group where a letter followed by ':' takes a value
#         --name       long boolean flag (exact name only; =value is rejected)
#         --name:      long flag with a REQUIRED value (--name=V or --name V)
#         --name?      long flag with an OPTIONAL value: takes a value ONLY in the
#                      --name=V form; bare it is boolean and consumes nothing
#         #            allow -<digits> (git log -5, head -5): recorded as flag "-#"
#                      with the digits as its value
#         @stop        stop at the first positional: it and everything after are
#                      positional (git global flags before the subcommand)
#       Rules (bash-allowlist §2): long names must match exactly (no abbreviations);
#       --name=V is split; short clusters are split letter by letter and every
#       letter must be allowed; a value-taking letter ends the cluster and the rest
#       of the word (or the next word) is its value; a separately consumed value
#       that starts with '-' is rejected; '---FILE' is treated as '--config';
#       a lone '-' is positional; '--' ends flags (the rest is positional).
#       Flags may appear after positionals (GNU permutation) unless @stop is used.
#       Example (ls): '-[1aAlhrtSdRFp]'   (grep): '-[rRnilLcwxvEFHhoqsI] -[ABCme]:
#       --include: --color? --count --max-count:' (all long names listed exactly).
#       Results (globals):
#         AOD_NF_N           number of flags recorded
#         AOD_NF_FLAGS[k]    normalized flag: "--name" or "-c" (or "-#")
#         AOD_NF_VALS[k]     its value, "" for booleans and bare optional flags
#         AOD_NF_NPOS, AOD_NF_POS[]  positional words, in order
#         AOD_NF_DD          1 when a '--' marker was seen
#         AOD_NF_ERR, AOD_NF_BAD  on rejection: reason text and the offending word
#       Return: 0 ok; 1 rejected (AOD_NF_ERR set); 2 malformed spec.
#   aod_nf_has <flag>   return 0 if AOD_NF_FLAGS contains the exact flag, else 1.
#
# Watchdog (no timeout(1) on macOS)
#   aod_watchdog_run <secs> <outfile> -- argv...
#       Runs argv in the background with stdout -> <outfile>, stderr -> /dev/null,
#       stdin from /dev/null; polls every 20 ms for the first 0.5 s, then every
#       0.2 s; after <secs> (integer) kills it
#       (TERM, then KILL). <outfile> "" -> a temp file is created with
#       aod_watchdog_mktemp. Returns the command's own status, 124 on timeout
#       (and sets AOD_WATCHDOG_TIMED_OUT=1), 64 on a usage error, 65 when mktemp
#       failed. AOD_WATCHDOG_OUT holds the output path afterwards. Only the
#       process itself is killed, not its children.
#   aod_watchdog_mktemp  creates "$TMPDIR/aod-hook.XXXXXX", registers it for
#       removal by the EXIT trap, sets AOD_WATCHDOG_OUT.
#
# ---------------------------------------------------------------------------
# ENCODING of segments (read this if you consume AOD_SEGS / AOD_UW_SEGS)
# ---------------------------------------------------------------------------
# A segment is ONE bash string: every word is followed by the terminator \001
# (SOH, $AOD__US). \001 can never occur inside a word because every hook rejects
# control characters other than \n and \t before scanning. Terminator style (not
# separator style) keeps empty words and trailing empty words ('' arguments)
# unambiguous. Words may contain spaces, tabs and newlines. Do NOT split with
# IFS/read; use aod_words_of, which loops with parameter expansion.
# NUL cannot live in a bash variable, hence this encoding instead of NUL bytes;
# aod_scan_print emits the NUL form for tests and debugging.
# ---------------------------------------------------------------------------

# Guard against double sourcing resetting state.
AOD__US=$'\001'
AOD_HOOK_NAME="${AOD_HOOK_NAME:-hook}"
AOD_HOOK_FAILCLOSED="${AOD_HOOK_FAILCLOSED:-1}"
AOD_HOOK_INPUT="${AOD_HOOK_INPUT:-}"
AOD_HOOK_TMPFILES=()
AOD_SEGS=(); AOD_SEG_FLAGS=(); AOD_SEG_COUNT=0
AOD_WORDS=(); AOD_NWORDS=0
AOD_HOOK_FIELDS=()
AOD_UW_SEGS=(); AOD_UW_FLAGS=(); AOD_UW_ENV=(); AOD_UW_COUNT=0
AOD_NF_FLAGS=(); AOD_NF_VALS=(); AOD_NF_N=0; AOD_NF_POS=(); AOD_NF_NPOS=0
AOD_NF_ERR=""; AOD_NF_BAD=""; AOD_NF_DD=0
AOD_WATCHDOG_OUT=""; AOD_WATCHDOG_TIMED_OUT=0
# Nesting limit for aod_unwrap_* (-c re-parses). Contract value 3; a variable so tests can probe the limit.
AOD_UW_MAX_DEPTH="${AOD_UW_MAX_DEPTH:-3}"

# ---------------------------------------------------------------------------
# Setup and exits
# ---------------------------------------------------------------------------

aod_hook_set_failclosed() {
    case "$1" in
        0) AOD_HOOK_FAILCLOSED=0 ;;
        *) AOD_HOOK_FAILCLOSED=1 ;;
    esac
    return 0
}

aod_hook_block() {
    printf 'AOD %s: %s\n' "$AOD_HOOK_NAME" "$1" >&2
    if [ -n "${2:-}" ]; then
        printf '→ %s\n' "$2" >&2
    fi
    exit 2
}

aod_hook_die() {
    if [ "$AOD_HOOK_FAILCLOSED" = 1 ]; then
        aod_hook_block "${1:-internal error}" "this is a hook fault, not your command; retry once, then ask the project owner"
    fi
    exit 0
}

aod__cleanup_tmp() {
    local f
    local k=0 n=${#AOD_HOOK_TMPFILES[@]}
    while [ "$k" -lt "$n" ]; do
        f="${AOD_HOOK_TMPFILES[$k]}"
        if [ -n "$f" ]; then
            rm -f -- "$f" 2>/dev/null || true
        fi
        k=$((k + 1))
    done
    AOD_HOOK_TMPFILES=()
    return 0
}

# ERR trap body: $1 = status of the failed command, $2 = line number.
aod_hook__on_err() {
    local rc="$1" ln="${2:-?}"
    if [ "$AOD_HOOK_FAILCLOSED" = 1 ]; then
        if [ "$rc" = 2 ]; then
            # A block message was already printed (for example inside $( )).
            exit 2
        fi
        aod_hook_block "internal error (status $rc, line $ln)" "this is a hook fault, not your command; retry once, then ask the project owner"
    fi
    exit 0
}

# EXIT trap body: $1 = the exit status being returned.
aod_hook__on_exit() {
    local rc="$1"
    aod__cleanup_tmp
    case "$rc" in
        0|2) return 0 ;;
    esac
    if [ "$AOD_HOOK_FAILCLOSED" = 1 ]; then
        printf 'AOD %s: internal error (exit status %s)\n' "$AOD_HOOK_NAME" "$rc" >&2
        printf '→ %s\n' "this is a hook fault, not your command; retry once, then ask the project owner" >&2
        exit 2
    fi
    exit 0
}

aod_hook_init() {
    AOD_HOOK_NAME="${1:-hook}"
    aod_hook_set_failclosed "${2:-1}"
    LC_ALL=C
    export LC_ALL
    set -E
    trap 'aod_hook__on_err $? $LINENO' ERR
    trap 'aod_hook__on_exit $?' EXIT
    # Duplicate stdin to fd 3 first. With fd 0 closed, the pipe of a $( ) would
    # take fd 0 and `cat` would read from itself and hang; a failed dup is an
    # unreadable stdin and trips the ERR trap instead.
    if ! { exec 3<&0; } 2>/dev/null; then
        aod_hook_die "unreadable hook input"
    fi
    if command -v cat >/dev/null 2>&1; then
        AOD_HOOK_INPUT=$(cat <&3)
    else
        # No cat on PATH (minimal PATH shim): read with the builtin so a missing
        # jq is still reported by the hook's own message.
        AOD_HOOK_INPUT=""
        local line
        while IFS= read -r line <&3 || [ -n "$line" ]; do
            AOD_HOOK_INPUT="${AOD_HOOK_INPUT}${line}"$'\n'
        done
    fi
    exec 3<&-
    return 0
}

aod_hook_have_jq() {
    if command -v jq >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

aod_hook_need_jq() {
    if aod_hook_have_jq; then
        return 0
    fi
    aod_hook_block "${1:-jq required}" "${2:-install jq (https://jqlang.github.io/jq/), then retry}"
    return 0
}

aod_hook_field() {
    local path="$1" out rc=0
    # Control characters other than \n (10) and \t (9), and DEL (127), are
    # rejected on the DECODED string, before any bash variable holds it.
    if out=$(trap - ERR; printf '%s' "$AOD_HOOK_INPUT" | jq -r "(try ($path | select(. != null)) catch empty) as \$v | if ((\$v | type) == \"string\") and (\$v | explode | any(. < 32 and . != 9 and . != 10 or . == 127)) then (\"control character\" | halt_error(4)) else \$v end" 2>/dev/null); then
        printf '%s' "$out"
        return 0
    else
        rc=$?
    fi
    case "$rc" in
        4)
            if [ "$AOD_HOOK_FAILCLOSED" = 1 ]; then
                aod_hook_block "control character in hook input" "retry without control characters (only newline and tab are accepted)"
            fi
            return 4
            ;;
        *)
            if [ "$AOD_HOOK_FAILCLOSED" = 1 ]; then
                aod_hook_block "unreadable hook input" "retry; if it persists the hook payload is malformed"
            fi
            return 5
            ;;
    esac
}

# aod_hook_fields <jq-path>...
# Like aod_hook_field for several paths with ONE jq spawn. Results: AOD_HOOK_FIELDS[0..n-1]
# in argument order ("" for absent/null, JSON text for non-strings). Same control-character
# and bad-JSON handling as aod_hook_field (fail-closed blocks; fail-open returns 4 / 5).
aod_hook_fields() {
    local prog p sep="" out rc=0
    prog='def cv: if . == null then "" elif type == "string" then (if (explode | any(. < 32 and . != 9 and . != 10 or . == 127)) then ("control character" | halt_error(4)) else . end) else tojson end; ['
    for p in "$@"; do
        prog="${prog}${sep}([try ($p | select(. != null)) catch empty][0] | cv)"
        sep=","
    done
    prog="${prog}] | map(. + \"\\u001f\") | join(\"\")"
    AOD_HOOK_FIELDS=()
    if out=$(trap - ERR; printf '%s' "$AOD_HOOK_INPUT" | jq -r "$prog" 2>/dev/null); then
        :
    else
        rc=$?
        case "$rc" in
            4)
                if [ "$AOD_HOOK_FAILCLOSED" = 1 ]; then
                    aod_hook_block "control character in hook input" "retry without control characters (only newline and tab are accepted)"
                fi
                return 4
                ;;
            *)
                if [ "$AOD_HOOK_FAILCLOSED" = 1 ]; then
                    aod_hook_block "unreadable hook input" "retry; if it persists the hook payload is malformed"
                fi
                return 5
                ;;
        esac
    fi
    # Split on \037 (US; a \001 in IFS misbehaves in bash 3.2) with read -a: ${x%%pat*} on a 50 KB value is quadratic in bash 3.2.
    # Fields are terminator-style, so a trailing empty field is dropped (read it as "").
    # shellcheck disable=SC2162
    exec 4< <(printf '%s' "$out")
    IFS=$'\037' read -r -d '' -a AOD_HOOK_FIELDS <&4 || true
    exec 4<&-
    return 0
}

aod_hook_root() {
    local d
    if [ -n "${CLAUDE_PROJECT_DIR:-}" ]; then
        if d=$(trap - ERR; cd -P -- "$CLAUDE_PROJECT_DIR" 2>/dev/null && pwd -P); then
            printf '%s\n' "$d"
            return 0
        fi
        return 1
    fi
    return 1
}

# ---------------------------------------------------------------------------
# Scanner
# ---------------------------------------------------------------------------
# aod__scan_core writes AOD__SC_SEGS / AOD__SC_FLAGS / AOD__SC_N (private, so the
# unwrapper can re-scan without clobbering the caller's AOD_SEGS). The helper
# functions below use the core's locals through bash dynamic scoping.
#
# Speed (bash 3.2, ${s:i:1} is O(i) there): the core consumes a shrinking `rest`
# string and jumps over runs of ordinary characters with ${rest%%[specials]*},
# and over single-quoted text in one step, so the cost is about (number of
# special characters) x (length) instead of length x length.

# Bracket-expression bodies (a backslash is doubled; ] comes first).
AOD__SPN=$']  \t\n;|&<>()\'"\\\\`$*?[{}'
AOD__SPD=$'"\\\\`$'

# aod__is_assign <word>: NAME=v, NAME+=v, NAME[sub]=v, NAME[sub]+=v
aod__is_assign() {
    local w="$1" nm rest
    case "$w" in
        [A-Za-z_]*=*) ;;
        *) return 1 ;;
    esac
    nm="${w%%[!A-Za-z0-9_]*}"
    rest="${w#"$nm"}"
    case "$rest" in
        =*|+=*) return 0 ;;
        '['*']='*|'['*']+='*) return 0 ;;
    esac
    return 1
}

# End the current word (if any): store it, or drop it when it was an input-redirect target.
aod__sc_wend() {
    if [ "$inword" = 1 ]; then
        if [ "$wglob" = 1 ]; then
            segf="${segf}G"
            if [ "$wgf" = 1 ] || [ "${word:0:1}" = "-" ]; then
                segf="${segf}D"
            fi
        fi
        if [ "$skip" = 1 ]; then
            skip=0
        else
            if [ -z "$segw" ]; then
                if aod__is_assign "$word"; then
                    segf="${segf}E"
                fi
            fi
            segw="${segw}${word}${AOD__US}"
        fi
        word=""
        inword=0
        wglob=0
        wgf=0
        wbro=0
        wbrf=0
    fi
    return 0
}

# End the current segment: keep it when it has words. Flags of an empty segment carry over.
aod__sc_send() {
    if [ "$skip" = 1 ]; then
        bad=1
        skip=0
    fi
    if [ -n "$segw" ]; then
        AOD__SC_SEGS[$AOD__SC_N]="$segw"
        AOD__SC_FLAGS[$AOD__SC_N]="$segf"
        AOD__SC_N=$((AOD__SC_N + 1))
        segw=""
        segf=""
    fi
    return 0
}

# Sets tl (the core's local) to the length of an exact redirect token at the START
# of rest (>/dev/null, 2>/dev/null, 2>&1) that is a WHOLE word, else 0.
aod__sc_redir_tok() {
    local nx
    tl=0
    case "${rest:0:11}" in
        '2>/dev/null') tl=11 ;;
    esac
    if [ "$tl" = 0 ]; then
        case "${rest:0:10}" in
            '>/dev/null') tl=10 ;;
        esac
    fi
    if [ "$tl" = 0 ]; then
        case "${rest:0:4}" in
            '2>&1') tl=4 ;;
        esac
    fi
    if [ "$tl" != 0 ]; then
        nx="${rest:$tl:1}"
        case "$nx" in
            ''|' '|$'\t'|$'\n'|';'|'|'|'&') ;;
            *) tl=0 ;;
        esac
    fi
    return 0
}

# Line continuation and comments (Revision 4, T032 W1 and the comment desync). Bash removes
# backslash + newline before it tokenizes (except inside single quotes and inside a comment),
# and ends a comment at the newline. This pre-pass makes the core see what bash sees: it joins
# continuation lines and DROPS comment text (the newline stays). Every OTHER backslash is kept,
# so the core still returns 3 for it. The pre-pass tracks only the core's quote rules and the
# word-start rule for '#' (previous character is start, blank, newline or one of ; | & ( ) < >).
# Anything it does not model (a stray backslash, $', $( ), a backtick, a heredoc) makes the
# core return 3, and callers never use the pre-pass text as their fallback text, so a
# mis-modelled comment cannot hide a command. It runs only when the string holds a '#' or a
# backslash-newline pair, so ordinary commands pay nothing. Result in AOD__JC.
AOD__BSNL=$'\\\n'
AOD__JCN=$'\\\\\'"#'
AOD__JCD=$'\\\\"'
AOD__JC=""
aod__join_cont() {
    local rest="$1" out="" st=n run c nx pc="" lit
    while [ -n "$rest" ]; do
        if [ "$st" = n ]; then
            run="${rest%%[$AOD__JCN]*}"
        else
            run="${rest%%[$AOD__JCD]*}"
        fi
        if [ -n "$run" ]; then
            out="${out}${run}"
            pc="${run: -1}"
            rest="${rest:${#run}}"
            continue
        fi
        c="${rest:0:1}"
        nx="${rest:1:1}"
        case "$c" in
            '\')
                if [ "$nx" = $'\n' ]; then
                    rest="${rest:2}"
                else
                    out="${out}\\"
                    pc='\'
                    rest="${rest:1}"
                fi
                ;;
            "'")
                lit="${rest:1}"
                case "$lit" in
                    *\'*)
                        out="${out}'${lit%%\'*}'"
                        rest="${lit#*\'}"
                        pc="'"
                        ;;
                    *)
                        out="${out}${rest}"
                        rest=""
                        ;;
                esac
                ;;
            '"')
                out="${out}\""
                pc='"'
                rest="${rest:1}"
                if [ "$st" = n ]; then st=d; else st=n; fi
                ;;
            '#')
                case "$pc" in
                    ''|' '|$'\t'|$'\n'|';'|'|'|'&'|'('|')'|'<'|'>')
                        # Comment: dropped up to (not including) its newline.
                        case "$rest" in
                            *$'\n'*)
                                rest="${rest#*$'\n'}"
                                out="${out}"$'\n'
                                pc=$'\n'
                                ;;
                            *)
                                rest=""
                                ;;
                        esac
                        ;;
                    *)
                        out="${out}#"
                        pc='#'
                        rest="${rest:1}"
                        ;;
                esac
                ;;
        esac
    done
    AOD__JC="$out"
    return 0
}

aod__scan_core() {
    local LC_ALL=C
    local rest="$1" st=n c nx run tl=0 inner
    local word="" inword=0 skip=0 segw="" segf="" bad=0
    local wglob=0 wgf=0 wbro=0 wbrf=0
    AOD__SC_SEGS=()
    AOD__SC_FLAGS=()
    AOD__SC_N=0
    case "$rest" in
        *'#'*|*"$AOD__BSNL"*)
            aod__join_cont "$rest"
            rest="$AOD__JC"
            ;;
    esac
    while [ -n "$rest" ]; do
        if [ "$st" = n ]; then
            if [ "$inword" = 0 ]; then
                case "${rest:0:1}" in
                    '2'|'>')
                        aod__sc_redir_tok
                        if [ "$tl" != 0 ]; then
                            segf="${segf}R"
                            rest="${rest:$tl}"
                            continue
                        fi
                        ;;
                esac
            fi
            run="${rest%%[$AOD__SPN]*}"
            if [ -n "$run" ]; then
                word="${word}${run}"
                inword=1
                rest="${rest:${#run}}"
                continue
            fi
            c="${rest:0:1}"
            rest="${rest:1}"
            nx="${rest:0:1}"
            case "$c" in
                ' '|$'\t')
                    aod__sc_wend
                    ;;
                $'\n')
                    aod__sc_wend
                    aod__sc_send
                    ;;
                ';')
                    # ;; and ;& only exist inside case statements: unparseable here.
                    if [ "$nx" = ";" ] || [ "$nx" = "&" ]; then
                        return 3
                    fi
                    aod__sc_wend
                    aod__sc_send
                    ;;
                '\')
                    return 3
                    ;;
                "'")
                    # Single quotes: everything up to the next ' is literal.
                    case "$rest" in
                        *\'*) ;;
                        *) return 3 ;;
                    esac
                    inner="${rest%%\'*}"
                    word="${word}${inner}"
                    inword=1
                    rest="${rest#*\'}"
                    ;;
                '"')
                    st=d
                    inword=1
                    ;;
                '`')
                    return 3
                    ;;
                '$')
                    # $( ) substitution; $'...' ANSI-C quoting desyncs the quote scan (T032 H4).
                    if [ "$nx" = "(" ] || [ "$nx" = "'" ]; then
                        return 3
                    fi
                    segf="${segf}X"
                    word="${word}\$"
                    inword=1
                    ;;
                '<')
                    case "$nx" in
                        '('|'<'|'>') return 3 ;;
                    esac
                    aod__sc_wend
                    segf="${segf}I"
                    skip=1
                    ;;
                '>')
                    # The three exact tokens were taken at the top; any other > is a write.
                    if [ "$nx" = "(" ]; then
                        return 3
                    fi
                    segf="${segf}W"
                    word="${word}>"
                    inword=1
                    ;;
                '|')
                    if [ "$nx" = "|" ] || [ "$nx" = "&" ]; then
                        rest="${rest:1}"
                    fi
                    aod__sc_wend
                    aod__sc_send
                    ;;
                '&')
                    if [ "$nx" = ">" ]; then
                        # &> and &>> redirect both streams: a write redirect.
                        segf="${segf}W"
                        word="${word}&"
                        inword=1
                    elif [ "$nx" = "&" ]; then
                        rest="${rest:1}"
                        aod__sc_wend
                        aod__sc_send
                    else
                        aod__sc_wend
                        segf="${segf}B"
                        aod__sc_send
                    fi
                    ;;
                '('|')')
                    # Not a separator (find ( ... ) needs them as words); only flagged.
                    segf="${segf}P"
                    word="${word}${c}"
                    inword=1
                    ;;
                '{'|'}')
                    # Brace expansion rewrites words after the checks (T032 C1).
                    segf="${segf}K"
                    word="${word}${c}"
                    inword=1
                    ;;
                '*'|'?')
                    wglob=1
                    if [ -z "$word" ]; then
                        wgf=1
                    fi
                    word="${word}${c}"
                    inword=1
                    ;;
                '[')
                    if [ -z "$word" ]; then
                        wbrf=1
                    fi
                    wbro=1
                    word="${word}["
                    inword=1
                    ;;
                ']')
                    if [ "$wbro" = 1 ]; then
                        wglob=1
                        if [ "$wbrf" = 1 ]; then
                            wgf=1
                        fi
                    fi
                    word="${word}]"
                    inword=1
                    ;;
                *)
                    word="${word}${c}"
                    inword=1
                    ;;
            esac
        else
            # Inside double quotes.
            run="${rest%%[$AOD__SPD]*}"
            if [ -n "$run" ]; then
                word="${word}${run}"
                rest="${rest:${#run}}"
                continue
            fi
            c="${rest:0:1}"
            rest="${rest:1}"
            nx="${rest:0:1}"
            case "$c" in
                '"')
                    st=n
                    ;;
                '\')
                    return 3
                    ;;
                '`')
                    return 3
                    ;;
                '$')
                    if [ "$nx" = "(" ]; then
                        return 3
                    fi
                    segf="${segf}X"
                    word="${word}\$"
                    ;;
            esac
        fi
    done
    if [ "$st" != n ]; then
        return 3
    fi
    aod__sc_wend
    aod__sc_send
    if [ "$bad" = 1 ]; then
        return 3
    fi
    return 0
}

aod_scan_segments() {
    local rc=0 k=0
    AOD_SEGS=()
    AOD_SEG_FLAGS=()
    AOD_SEG_COUNT=0
    if aod__scan_core "$1"; then
        :
    else
        rc=$?
        AOD__SC_SEGS=()
        AOD__SC_FLAGS=()
        AOD__SC_N=0
        return "$rc"
    fi
    while [ "$k" -lt "$AOD__SC_N" ]; do
        AOD_SEGS[$k]="${AOD__SC_SEGS[$k]}"
        AOD_SEG_FLAGS[$k]="${AOD__SC_FLAGS[$k]}"
        k=$((k + 1))
    done
    AOD_SEG_COUNT=$AOD__SC_N
    return 0
}

aod_words_of() {
    local rest="$1" w
    AOD_WORDS=()
    AOD_NWORDS=0
    while [ -n "$rest" ]; do
        w="${rest%%"$AOD__US"*}"
        rest="${rest#*"$AOD__US"}"
        AOD_WORDS[$AOD_NWORDS]="$w"
        AOD_NWORDS=$((AOD_NWORDS + 1))
    done
    return 0
}

# aod_strip_compound <word> <leading-set> <trailing-set>
# Strips every leading character in <leading-set> and then every trailing character in
# <trailing-set> from <word>; result in AOD_STRIPPED. The sets are literal characters
# (no ']' or '^' and no range dash), e.g. '({!' and ');}'.
aod_strip_compound() {
    local w="$1"
    w="${w#"${w%%[!$2]*}"}"
    w="${w%"${w##*[!$3]}"}"
    AOD_STRIPPED="$w"
    return 0
}

aod_scan_print() {
    local k=0 w
    while [ "$k" -lt "$AOD_SEG_COUNT" ]; do
        aod_words_of "${AOD_SEGS[$k]}"
        local j=0
        while [ "$j" -lt "$AOD_NWORDS" ]; do
            w="${AOD_WORDS[$j]}"
            printf '%s\0' "$w"
            j=$((j + 1))
        done
        printf '\n'
        k=$((k + 1))
    done
    return 0
}

# ---------------------------------------------------------------------------
# Unwrapper
# ---------------------------------------------------------------------------

# aod__uw_enc <encoded-segment> <flags> <env-encoded> <depth>
# Appends effective segments to AOD_UW_*. Returns 0/3/4/5 (first problem wins).
aod__uw_enc() {
    local enc="$1" flags="$2" env="$3" depth="$4"
    local rc=0 idx=0 nw=0 guard=0 base w j k cmdi inner out
    local -a uw
    local -a isegs
    local -a iflags
    local inn=0 sub=0 stopu=0
    aod_words_of "$enc"
    nw=$AOD_NWORDS
    k=0
    while [ "$k" -lt "$nw" ]; do
        uw[$k]="${AOD_WORDS[$k]}"
        k=$((k + 1))
    done

    while :; do
        # Leading NAME=value assignments.
        while [ "$idx" -lt "$nw" ]; do
            if aod__is_assign "${uw[$idx]}"; then
                env="${env}${uw[$idx]}${AOD__US}"
                idx=$((idx + 1))
            else
                break
            fi
        done
        if [ "$idx" -ge "$nw" ]; then
            return "$rc"
        fi
        guard=$((guard + 1))
        if [ "$guard" -gt 16 ]; then
            if [ "$rc" = 0 ]; then rc=4; fi
            break
        fi
        base="${uw[$idx]##*/}"
        cmdi=$idx
        case "$base" in
            env)
                idx=$((idx + 1))
                while [ "$idx" -lt "$nw" ]; do
                    w="${uw[$idx]}"
                    if aod__is_assign "$w"; then
                        env="${env}${w}${AOD__US}"
                        idx=$((idx + 1))
                        continue
                    fi
                    case "$w" in
                        --)
                            idx=$((idx + 1))
                            break
                            ;;
                        -|-i|-0|-v|--ignore-environment|--null)
                            idx=$((idx + 1))
                            ;;
                        -u|-C|--unset|--chdir)
                            idx=$((idx + 2))
                            ;;
                        -*)
                            if [ "$rc" = 0 ]; then rc=5; fi
                            idx=$cmdi
                            stopu=1
                            break
                            ;;
                        *) break ;;
                    esac
                done
                if [ "$stopu" = 1 ]; then
                    break
                fi
                if [ "$idx" -gt "$nw" ]; then idx=$nw; fi
                continue
                ;;
            command)
                idx=$((idx + 1))
                if [ "$idx" -lt "$nw" ] && [ "${uw[$idx]}" = "-p" ]; then
                    idx=$((idx + 1))
                fi
                if [ "$idx" -lt "$nw" ]; then
                    case "${uw[$idx]}" in
                        -*)
                            # command -v / -V only look a name up; nothing runs.
                            idx=$cmdi
                            break
                            ;;
                    esac
                fi
                continue
                ;;
            exec)
                idx=$((idx + 1))
                while [ "$idx" -lt "$nw" ]; do
                    case "${uw[$idx]}" in
                        --) idx=$((idx + 1)); break ;;
                        -c|-l) idx=$((idx + 1)) ;;
                        -a) idx=$((idx + 2)) ;;
                        -*)
                            if [ "$rc" = 0 ]; then rc=5; fi
                            idx=$cmdi
                            stopu=1
                            break
                            ;;
                        *) break ;;
                    esac
                done
                if [ "$stopu" = 1 ]; then
                    break
                fi
                if [ "$idx" -gt "$nw" ]; then idx=$nw; fi
                continue
                ;;
            nohup)
                idx=$((idx + 1))
                if [ "$idx" -lt "$nw" ]; then
                    case "${uw[$idx]}" in
                        --) idx=$((idx + 1)) ;;
                        -*)
                            if [ "$rc" = 0 ]; then rc=5; fi
                            idx=$cmdi
                            stopu=1
                            break
                            ;;
                    esac
                fi
                continue
                ;;
            time)
                idx=$((idx + 1))
                while [ "$idx" -lt "$nw" ]; do
                    case "${uw[$idx]}" in
                        --) idx=$((idx + 1)); break ;;
                        -p|-l|-h) idx=$((idx + 1)) ;;
                        -*)
                            if [ "$rc" = 0 ]; then rc=5; fi
                            idx=$cmdi
                            stopu=1
                            break
                            ;;
                        *) break ;;
                    esac
                done
                if [ "$stopu" = 1 ]; then
                    break
                fi
                continue
                ;;
            bash|sh|zsh)
                # Find -c <string>.
                j=$((idx + 1))
                inner=""
                inn=0
                while [ "$j" -lt "$nw" ]; do
                    w="${uw[$j]}"
                    case "$w" in
                        --) break ;;
                        --rcfile|--init-file)
                            if [ "$rc" = 0 ]; then rc=5; fi
                            j=$((j + 2))
                            ;;
                        --*) j=$((j + 1)) ;;
                        -o|+o|-O|+O) j=$((j + 2)) ;;
                        -*c*)
                            # A cluster containing c: the string is the next non-option word.
                            j=$((j + 1))
                            while [ "$j" -lt "$nw" ]; do
                                case "${uw[$j]}" in
                                    --) j=$((j + 1)); break ;;
                                    -o|+o|-O|+O) j=$((j + 2)) ;;
                                    -*|+*) j=$((j + 1)) ;;
                                    *) break ;;
                                esac
                            done
                            if [ "$j" -lt "$nw" ]; then
                                inner="${uw[$j]}"
                                inn=1
                            else
                                if [ "$rc" = 0 ]; then rc=5; fi
                            fi
                            break
                            ;;
                        -*|+*) j=$((j + 1)) ;;
                        *) break ;;
                    esac
                done
                break
                ;;
            *)
                break
                ;;
        esac
    done

    if [ "$inn" = 1 ]; then
        if [ "$depth" -ge "$AOD_UW_MAX_DEPTH" ]; then
            if [ "$rc" = 0 ]; then rc=4; fi
        else
            if aod__scan_core "$inner"; then
                # Copy before recursing: the core's arrays are shared.
                local ic=$AOD__SC_N
                k=0
                while [ "$k" -lt "$ic" ]; do
                    isegs[$k]="${AOD__SC_SEGS[$k]}"
                    iflags[$k]="${AOD__SC_FLAGS[$k]}"
                    k=$((k + 1))
                done
                k=0
                while [ "$k" -lt "$ic" ]; do
                    if aod__uw_enc "${isegs[$k]}" "${flags}${iflags[$k]}" "$env" $((depth + 1)); then
                        :
                    else
                        sub=$?
                        if [ "$rc" = 0 ]; then rc=$sub; fi
                    fi
                    k=$((k + 1))
                done
                return "$rc"
            else
                if [ "$rc" = 0 ]; then rc=3; fi
            fi
        fi
    fi

    # Emit the remaining words as the effective segment.
    out=""
    k=$idx
    while [ "$k" -lt "$nw" ]; do
        out="${out}${uw[$k]}${AOD__US}"
        k=$((k + 1))
    done
    if [ -n "$out" ]; then
        AOD_UW_SEGS[$AOD_UW_COUNT]="$out"
        AOD_UW_FLAGS[$AOD_UW_COUNT]="$flags"
        AOD_UW_ENV[$AOD_UW_COUNT]="$env"
        AOD_UW_COUNT=$((AOD_UW_COUNT + 1))
    fi
    return "$rc"
}

aod_unwrap_command() {
    local rc=0 sub=0 k=0
    if aod_scan_segments "$1"; then
        :
    else
        rc=$?
        AOD_UW_SEGS=()
        AOD_UW_FLAGS=()
        AOD_UW_ENV=()
        AOD_UW_COUNT=0
        return "$rc"
    fi
    AOD_UW_SEGS=()
    AOD_UW_FLAGS=()
    AOD_UW_ENV=()
    AOD_UW_COUNT=0
    while [ "$k" -lt "$AOD_SEG_COUNT" ]; do
        if aod__uw_enc "${AOD_SEGS[$k]}" "${AOD_SEG_FLAGS[$k]}" "" 0; then
            :
        else
            sub=$?
            if [ "$rc" = 0 ]; then rc=$sub; fi
        fi
        k=$((k + 1))
    done
    return "$rc"
}

# ---------------------------------------------------------------------------
# Flag normalization
# ---------------------------------------------------------------------------

aod__nf_reject() {
    AOD_NF_ERR="$1"
    AOD_NF_BAD="$2"
    return 1
}

aod__nf_rec() {
    AOD_NF_FLAGS[$AOD_NF_N]="$1"
    AOD_NF_VALS[$AOD_NF_N]="$2"
    AOD_NF_N=$((AOD_NF_N + 1))
    return 0
}

aod_nf_has() {
    local k=0
    while [ "$k" -lt "$AOD_NF_N" ]; do
        if [ "${AOD_NF_FLAGS[$k]}" = "$1" ]; then
            return 0
        fi
        k=$((k + 1))
    done
    return 1
}

aod_norm_flags() {
    local spec="$1"
    shift
    local sb="" sv="" lg=" " num=0 stop=0 dd=0
    local rest tok body ch k w name val hasv j len
    AOD_NF_FLAGS=()
    AOD_NF_VALS=()
    AOD_NF_N=0
    AOD_NF_POS=()
    AOD_NF_NPOS=0
    AOD_NF_ERR=""
    AOD_NF_BAD=""
    AOD_NF_DD=0

    # Compile the spec (manual split: no glob expansion of '-[abc]' tokens).
    rest="$spec"
    while :; do
        rest="${rest#"${rest%%[![:space:]]*}"}"
        if [ -z "$rest" ]; then
            break
        fi
        tok="${rest%%[[:space:]]*}"
        rest="${rest#"$tok"}"
        case "$tok" in
            '@stop') stop=1 ;;
            '#') num=1 ;;
            --?*) lg="${lg}${tok} " ;;
            '-['*']')
                body="${tok#-[}"
                body="${body%]}"
                k=0
                len=${#body}
                while [ "$k" -lt "$len" ]; do
                    ch="${body:$k:1}"
                    k=$((k + 1))
                    if [ "${body:$k:1}" = ":" ]; then
                        sv="${sv}${ch}"
                        k=$((k + 1))
                    else
                        sb="${sb}${ch}"
                    fi
                done
                ;;
            -?) sb="${sb}${tok#-}" ;;
            -?:) sv="${sv}${tok:1:1}" ;;
            *)
                AOD_NF_ERR="bad spec token"
                AOD_NF_BAD="$tok"
                return 2
                ;;
        esac
    done

    while [ "$#" -gt 0 ]; do
        w="$1"
        shift
        if [ "$dd" = 1 ]; then
            AOD_NF_POS[$AOD_NF_NPOS]="$w"
            AOD_NF_NPOS=$((AOD_NF_NPOS + 1))
            continue
        fi
        case "$w" in
            --)
                dd=1
                AOD_NF_DD=1
                ;;
            -)
                AOD_NF_POS[$AOD_NF_NPOS]="$w"
                AOD_NF_NPOS=$((AOD_NF_NPOS + 1))
                if [ "$stop" = 1 ]; then dd=1; fi
                ;;
            -*)
                case "$w" in
                    ---*)
                        # ugrep ---FILE is a config file: treat as --config.
                        name="--config"
                        hasv=0
                        val=""
                        ;;
                    --*)
                        name="$w"
                        hasv=0
                        val=""
                        case "$w" in
                            *=*)
                                name="${w%%=*}"
                                val="${w#*=}"
                                hasv=1
                                ;;
                        esac
                        ;;
                    *)
                        name=""
                        ;;
                esac
                if [ -n "$name" ]; then
                    case "$lg" in
                        *" $name: "*)
                            if [ "$hasv" = 0 ]; then
                                if [ "$#" -eq 0 ]; then
                                    aod__nf_reject "flag $name needs a value" "$w"
                                    return 1
                                fi
                                val="$1"
                                shift
                                case "$val" in
                                    -*)
                                        aod__nf_reject "flag value looks like an option" "$val"
                                        return 1
                                        ;;
                                esac
                            fi
                            aod__nf_rec "$name" "$val"
                            ;;
                        *" $name? "*)
                            aod__nf_rec "$name" "$val"
                            ;;
                        *" $name "*)
                            if [ "$hasv" = 1 ]; then
                                aod__nf_reject "flag $name takes no value" "$w"
                                return 1
                            fi
                            aod__nf_rec "$name" ""
                            ;;
                        *)
                            aod__nf_reject "flag $name is not on the allowed list" "$w"
                            return 1
                            ;;
                    esac
                else
                    rest="${w#-}"
                    if [ "$num" = 1 ]; then
                        case "$rest" in
                            *[!0-9]*) ;;
                            *)
                                aod__nf_rec "-#" "$rest"
                                continue
                                ;;
                        esac
                    fi
                    j=0
                    len=${#rest}
                    while [ "$j" -lt "$len" ]; do
                        ch="${rest:$j:1}"
                        j=$((j + 1))
                        case "$sv" in
                            *"$ch"*)
                                val="${rest:$j}"
                                if [ -z "$val" ]; then
                                    if [ "$#" -eq 0 ]; then
                                        aod__nf_reject "flag -$ch needs a value" "$w"
                                        return 1
                                    fi
                                    val="$1"
                                    shift
                                    case "$val" in
                                        -*)
                                            aod__nf_reject "flag value looks like an option" "$val"
                                            return 1
                                            ;;
                                    esac
                                fi
                                aod__nf_rec "-$ch" "$val"
                                j=$len
                                continue
                                ;;
                        esac
                        case "$sb" in
                            *"$ch"*)
                                aod__nf_rec "-$ch" ""
                                ;;
                            *)
                                aod__nf_reject "flag -$ch is not on the allowed list" "$w"
                                return 1
                                ;;
                        esac
                    done
                fi
                ;;
            *)
                AOD_NF_POS[$AOD_NF_NPOS]="$w"
                AOD_NF_NPOS=$((AOD_NF_NPOS + 1))
                if [ "$stop" = 1 ]; then dd=1; fi
                ;;
        esac
    done
    return 0
}

# ---------------------------------------------------------------------------
# Watchdog
# ---------------------------------------------------------------------------

aod_watchdog_mktemp() {
    local f
    if f=$(trap - ERR; mktemp "${TMPDIR:-/tmp}/aod-hook.XXXXXX" 2>/dev/null); then
        AOD_HOOK_TMPFILES[${#AOD_HOOK_TMPFILES[@]}]="$f"
        AOD_WATCHDOG_OUT="$f"
        return 0
    fi
    return 1
}

aod_watchdog_run() {
    local secs="$1" out="$2" pid ms=0 limit
    AOD_WATCHDOG_TIMED_OUT=0
    case "$secs" in
        ''|*[!0-9]*) return 64 ;;
    esac
    if [ "${3:-}" != "--" ] || [ "$#" -lt 4 ]; then
        return 64
    fi
    shift 3
    if [ -z "$out" ]; then
        if aod_watchdog_mktemp; then
            out="$AOD_WATCHDOG_OUT"
        else
            return 65
        fi
    fi
    AOD_WATCHDOG_OUT="$out"
    limit=$((secs * 1000))
    "$@" >"$out" 2>/dev/null </dev/null &
    pid=$!
    while kill -0 "$pid" 2>/dev/null; do
        if [ "$ms" -ge "$limit" ]; then
            # The group's 2>/dev/null also hides bash's "Terminated" job notice.
            {
                kill "$pid" || true
                sleep 0.2
                if kill -0 "$pid"; then
                    kill -9 "$pid" || true
                fi
                wait "$pid" || true
            } 2>/dev/null
            AOD_WATCHDOG_TIMED_OUT=1
            return 124
        fi
        # 20 ms ticks for the first 0.5 s (a quick answer must not wait for a 200 ms tick), then 200 ms.
        if [ "$ms" -lt 500 ]; then
            sleep 0.02
            ms=$((ms + 20))
        else
            sleep 0.2
            ms=$((ms + 200))
        fi
    done
    local rc=0
    if { wait "$pid"; } 2>/dev/null; then
        rc=0
    else
        rc=$?
    fi
    return "$rc"
}
