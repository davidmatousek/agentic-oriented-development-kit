#!/usr/bin/env bash
# deploy-guard.sh - PreToolUse(Bash) hook: deploy commands run only through the devops agent.
#
# Contract: specs/209-native-enforcement/contracts/hook-io.md section 3, data-model.md section 5.
#
#   1 no active pattern in deploy-patterns.default + deploy-patterns.local -> 0 (before jq)
#   2 jq missing                                                          -> 2
#   3 the pattern's words occur contiguously at ANY word offset of an effective segment
#     (Revision 2, T032 H3/M5: this covers ( ), { }, then/do bodies, !, sudo, timeout, xargs,
#     npx/pnpm exec/yarn launchers) and agent_type != devops              -> 2
#   4 match and agent_type == devops                                      -> 0
#   5 no match                                                            -> 0
#   - Unparseable command (rc 3), unwrap limits (rc 4/5), control characters or a command over
#     8 KB: NOT allowed (Revision 2, H5/M1). A text fallback replaces everything except
#     [A-Za-z0-9_./:=@%+,*~^-] with spaces, re-splits, and matches the pattern words anywhere.
#   - Genuine internal errors before a match -> 0; any error after a match -> 2
#
# Patterns are DATA: parsed line by line, compared with quoted [ = ], never sourced or eval'd.
# agent_type is read only AFTER a match, in fail-closed mode.
#
# Bash 3.2 compatible.

HOOK_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)" || exit 0
LIB="$HOOK_DIR/lib/aod-hook-lib.sh"
if [ ! -f "$LIB" ]; then
    exit 0
fi
# shellcheck source=lib/aod-hook-lib.sh
. "$LIB"

aod_hook_init deploy-guard 0

# ---------------------------------------------------------------------------
# Row 1: active patterns (before jq)
# ---------------------------------------------------------------------------
PATTERNS=()
NPAT=0
CR=$'\r'
for PFILE in "$HOOK_DIR/deploy-patterns.default" "$HOOK_DIR/deploy-patterns.local"; do
    if [ ! -f "$PFILE" ] || [ ! -r "$PFILE" ]; then
        continue
    fi
    while IFS= read -r LINE || [ -n "$LINE" ]; do
        LINE="${LINE%$CR}"
        LINE="${LINE#"${LINE%%[![:space:]]*}"}"
        LINE="${LINE%"${LINE##*[![:space:]]}"}"
        case "$LINE" in
            ""|"#"*) continue ;;
        esac
        # normalize whitespace and enforce 1-6 words (glob-safe split)
        set -f
        # shellcheck disable=SC2086
        set -- $LINE
        set +f
        if [ "$#" -lt 1 ] || [ "$#" -gt 6 ]; then
            continue
        fi
        NORM="$1"
        shift
        for W in "$@"; do
            NORM="$NORM $W"
        done
        PATTERNS[$NPAT]="$NORM"
        NPAT=$((NPAT + 1))
    done < "$PFILE"
done
if [ "$NPAT" -eq 0 ]; then
    exit 0
fi

# ---------------------------------------------------------------------------
# Row 2: jq
# ---------------------------------------------------------------------------
aod_hook_need_jq "jq required (deploy patterns are configured)" "install jq (https://jqlang.github.io/jq/), then retry"

# ---------------------------------------------------------------------------
# Fields (fail-open: a failure to read the input means allow)
# ---------------------------------------------------------------------------
TOOL="$(aod_hook_field .tool_name)" || exit 0
if [ "$TOOL" != "Bash" ]; then
    exit 0
fi
# The command is read with plain jq (not aod_hook_field): control characters must not turn into
# an allow (H5); they route the command to the text fallback instead.
CMD="$(printf '%s' "$AOD_HOOK_INPUT" | jq -r '.tool_input.command | if type == "string" then . else "" end')" || exit 0
if [ -z "$CMD" ]; then
    exit 0
fi

# ---------------------------------------------------------------------------
# Matching
# ---------------------------------------------------------------------------
PFIRST=()
P=0
while [ "$P" -lt "$NPAT" ]; do
    PFIRST[$P]="${PATTERNS[$P]%% *}"
    P=$((P + 1))
done

MATCHED=""

# matches_at <offset> <pattern>: do the words in AOD_WORDS from <offset> start with the pattern?
# "*" matches exactly one word. The first word also matches by basename of a path-prefixed
# program (./node_modules/.bin/vercel).
matches_at() {
    local off="$1" pat="$2" pw i=0 w
    set -f
    # shellcheck disable=SC2086
    set -- $pat
    set +f
    if [ $((AOD_NWORDS - off)) -lt "$#" ]; then
        return 1
    fi
    for pw in "$@"; do
        w="${AOD_WORDS[$((off + i))]}"
        if [ "$pw" != "*" ] && [ "$pw" != "$w" ]; then
            if [ "$i" -eq 0 ] && [ "$pw" = "${w##*/}" ]; then
                i=$((i + 1))
                continue
            fi
            return 1
        fi
        i=$((i + 1))
    done
    return 0
}

# match_words: try every pattern at every word offset of AOD_WORDS. Sets MATCHED.
match_words() {
    local off=0 p w b
    while [ "$off" -lt "$AOD_NWORDS" ]; do
        w="${AOD_WORDS[$off]}"
        b="${w##*/}"
        p=0
        while [ "$p" -lt "$NPAT" ]; do
            if [ "${PFIRST[$p]}" = "*" ] || [ "${PFIRST[$p]}" = "$w" ] || [ "${PFIRST[$p]}" = "$b" ]; then
                if matches_at "$off" "${PATTERNS[$p]}"; then
                    MATCHED="${PATTERNS[$p]}"
                    return 0
                fi
            fi
            p=$((p + 1))
        done
        off=$((off + 1))
    done
    return 1
}

# strip_parens: the library keeps '(' and ')' inside words (flag P) for the caller to strip.
# Leading '(' and trailing ')' are removed from every word of AOD_WORDS; words that become empty
# are dropped. A pattern word never contains a parenthesis.
strip_parens() {
    local out=() n=0 i=0 w
    while [ "$i" -lt "$AOD_NWORDS" ]; do
        w="${AOD_WORDS[$i]}"
        aod_strip_compound "$w" '(' ')'
        w="$AOD_STRIPPED"
        if [ -n "$w" ]; then
            out[$n]="$w"
            n=$((n + 1))
        fi
        i=$((i + 1))
    done
    AOD_WORDS=(${out[@]+"${out[@]}"})
    AOD_NWORDS=$n
    return 0
}

# text_match <string>: the fallback. Everything outside a safe word alphabet becomes a space.
text_match() {
    local t
    t="$(printf '%s' "$1" | tr -c '[:alnum:]_./:=@%+,*~^-' ' ')"
    set -f
    # shellcheck disable=SC2086
    set -- $t
    set +f
    AOD_WORDS=("$@")
    AOD_NWORDS=$#
    if match_words; then
        return 0
    fi
    return 1
}

NEEDS_FALLBACK=0
CTRL="$(printf '%s' "$CMD" | tr -cd '\001-\010\013-\037\177')"
case "$CMD" in
    *'$'"'"*) NEEDS_FALLBACK=1 ;;   # ANSI-C quoting can desync the scanner (H4); also text-match
esac
if [ -n "$CTRL" ] || [ "${#CMD}" -gt 8192 ]; then
    # Control characters would corrupt the scanner's word encoding; a very large command makes the
    # scanner quadratic (M1). Both go straight to the text fallback.
    NEEDS_FALLBACK=1
else
    UW_RC=0
    if aod_unwrap_command "$CMD"; then
        UW_RC=0
    else
        UW_RC=$?
    fi
    if [ "$UW_RC" -ne 0 ]; then
        # rc 3 unparseable, rc 4/5 limits: still check the best-effort segments, then fall back.
        NEEDS_FALLBACK=1
    fi
    NESTED=()
    NNEST=0
    K=0
    while [ "$K" -lt "$AOD_UW_COUNT" ] && [ -z "$MATCHED" ]; do
        aod_words_of "${AOD_UW_SEGS[$K]}"
        strip_parens
        if match_words; then
            break
        fi
        # Shell strings the library does not unwrap: "<shell> -c STR" (dash, ksh, ...),
        # "env -S STR", and "eval ARGS". They are text-matched after the segment loop.
        SHELLSEEN=0
        ENVSEEN=0
        J=0
        while [ "$J" -lt "$AOD_NWORDS" ]; do
            W="${AOD_WORDS[$J]}"
            case "${W##*/}" in
                sh|bash|zsh|dash|ksh|ash|mksh|fish|csh|tcsh|busybox) SHELLSEEN=1 ;;
                env) ENVSEEN=1 ;;
                eval)
                    NESTED[$NNEST]="${AOD_WORDS[*]:$((J + 1))}"
                    NNEST=$((NNEST + 1))
                    ;;
                -c|-[A-Za-z]*c)
                    if [ "$SHELLSEEN" = 1 ] && [ $((J + 1)) -lt "$AOD_NWORDS" ]; then
                        NESTED[$NNEST]="${AOD_WORDS[$((J + 1))]}"
                        NNEST=$((NNEST + 1))
                    fi
                    ;;
                -S|--split-string)
                    if [ "$ENVSEEN" = 1 ] && [ $((J + 1)) -lt "$AOD_NWORDS" ]; then
                        NESTED[$NNEST]="${AOD_WORDS[$((J + 1))]}"
                        NNEST=$((NNEST + 1))
                    fi
                    ;;
            esac
            J=$((J + 1))
        done
        K=$((K + 1))
    done
    if [ -z "$MATCHED" ]; then
        N=0
        while [ "$N" -lt "$NNEST" ] && [ -z "$MATCHED" ]; do
            if text_match "${NESTED[$N]}"; then
                break
            fi
            N=$((N + 1))
        done
    fi
fi

if [ -z "$MATCHED" ] && [ "$NEEDS_FALLBACK" = 1 ]; then
    text_match "$CMD" || true
fi

if [ -z "$MATCHED" ]; then
    exit 0
fi

# ---------------------------------------------------------------------------
# After a match: errors block. agent_type is read only now.
# ---------------------------------------------------------------------------
aod_hook_set_failclosed 1
AGENT="$(aod_hook_field .agent_type)"
if [ "$AGENT" = "devops" ]; then
    exit 0
fi
aod_hook_block "deploy command '$MATCHED' outside the devops agent" "run deploys through the devops agent; if this is not a deploy (for example a message that mentions one), write the text to a file and pass it with -F/--file"
