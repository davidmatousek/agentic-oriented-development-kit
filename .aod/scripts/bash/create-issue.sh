#!/usr/bin/env bash

# Standalone entrypoint for creating a GitHub Issue with board sync.
#
# Unlike sourcing github-lifecycle.sh and calling aod_gh_create_issue(),
# this script can be run directly: bash .aod/scripts/bash/create-issue.sh ...
#
# It delegates to the library functions, which handle both issue creation
# and project-board sync. Board sync warnings are visible on stderr.
#
# Usage:
#   bash .aod/scripts/bash/create-issue.sh \
#     --title "Feature title" \
#     --body "Markdown body" \
#     --stage discover \
#     [--type idea] \
#     [--skip-existing]
#
# --skip-existing never updates an issue: when one, open or closed, already has
# exactly this title (case-insensitive), it is reported and left unchanged.
#
# The repository is resolved with aod_gh_resolve_repo (AOD_REPO, .env, GH_REPO,
# then the origin remote) before any change, and printed on stderr:
#   [aod] Repository: owner/name (from env|.env|GH_REPO|gh)
#
# Output (stdout): the created/updated issue number (e.g. "80"), or nothing
# Errors/warnings go to stderr.
#
# Exit codes:
#   0  issue number on stdout: created or updated. Empty stdout (without
#      --skip-existing only): gh missing or not authenticated, or the library
#      degraded after an error it printed
#   1  usage error, or no repository could be resolved (message names the fix);
#      with --skip-existing: gh missing or not authenticated, the issue listing
#      failed, or no issue number came back
#   3  --skip-existing found the title: existing number on stdout, nothing changed

set -euo pipefail

# --- Resolve repo root ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
REPO_ROOT=$(get_repo_root)
cd "$REPO_ROOT"

# Source the library
source ".aod/scripts/bash/github-lifecycle.sh"

# --- Parse arguments ---
TITLE=""
BODY=""
STAGE="discover"
ISSUE_TYPE=""
CREATE_MODE=""
NO_ISSUE_RC=0   # exit code when there is no issue number to print

while [[ $# -gt 0 ]]; do
    case "$1" in
        --title)
            [[ $# -ge 2 ]] || { echo "[aod] Error: --title requires a value" >&2; exit 1; }
            TITLE="$2"; shift 2 ;;
        --body)
            [[ $# -ge 2 ]] || { echo "[aod] Error: --body requires a value" >&2; exit 1; }
            BODY="$2"; shift 2 ;;
        --stage)
            [[ $# -ge 2 ]] || { echo "[aod] Error: --stage requires a value" >&2; exit 1; }
            STAGE="$2"; shift 2 ;;
        --type)
            [[ $# -ge 2 ]] || { echo "[aod] Error: --type requires a value" >&2; exit 1; }
            ISSUE_TYPE="$2"; shift 2 ;;
        --skip-existing)
            CREATE_MODE="create_only"; NO_ISSUE_RC=1; shift ;;
        *)
            echo "[aod] Error: Unknown argument '$1'" >&2
            echo "Usage: bash create-issue.sh --title \"...\" --body \"...\" --stage discover [--type idea] [--skip-existing]" >&2
            exit 1
            ;;
    esac
done

if [[ -z "$TITLE" ]]; then
    echo "[aod] Error: --title is required." >&2
    exit 1
fi

# Validate stage
case "$STAGE" in
    discover|define|plan|build|deliver|done) ;;
    *) echo "[aod] Error: Invalid stage '$STAGE'. Valid: discover, define, plan, build, deliver, done" >&2; exit 1 ;;
esac

# --- Verify gh is available ---
# Gate before the library call so a missing gh emits exactly one wrapper-level
# message (FR-004 / US3 Independent Test). Auth is checked next, here too. Rate
# limit and network failures surface from the library calls below with `gh`'s
# own stderr.
if ! command -v gh >/dev/null 2>&1; then
    echo "[aod] gh not found on PATH. Skipping issue creation." >&2
    exit "$NO_ISSUE_RC"
fi

# Auth comes before the resolver, so a logged-out gh is not reported as a
# missing repository.
if ! gh auth status >/dev/null 2>&1; then
    echo "[aod] Warning: gh CLI not authenticated. Run 'gh auth login'. GitHub operations skipped." >&2
    exit "$NO_ISSUE_RC"
fi

# --- Resolve the repository (before any change) ---
aod_gh_resolve_repo || exit 1
echo "[aod] Repository: ${AOD_REPO} (from ${AOD_REPO_SOURCE})" >&2

# --- With --skip-existing, stop at an issue that already has this title ---
if [[ -n "$CREATE_MODE" ]]; then
    existing_number=$(aod_gh_find_exact_title "$TITLE") || exit 1
    if [[ -n "$existing_number" ]]; then
        echo "[aod] Skipped: Issue #${existing_number} already has this title. Nothing changed." >&2
        echo "$existing_number"
        exit 3
    fi
fi

# --- Create the issue (includes board sync) ---
issue_number=$(aod_gh_create_issue "$TITLE" "$BODY" "$STAGE" "$ISSUE_TYPE" "$CREATE_MODE")

if [[ -z "$issue_number" ]]; then
    # Library already surfaced the real cause via stderr. Exit 0 keeps the
    # broader flow non-blocking; with --skip-existing, 0 means a number.
    exit "$NO_ISSUE_RC"
fi

echo "$issue_number"
