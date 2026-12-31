# Technology Stack - {{PROJECT_NAME}}

**Last Updated**: {{CURRENT_DATE}}
**Owner**: Architect

---

## Overview

This document defines the technology stack for {{PROJECT_NAME}}.

---

## Frontend

**Framework**: {{FRONTEND_FRAMEWORK}}
- Version: {{VERSION}}
- Why: {{RATIONALE}}

**UI Library**: {{UI_LIBRARY}}
- Examples: React, Vue, Svelte, Angular

**Styling**: {{STYLING_APPROACH}}
- Examples: Tailwind CSS, CSS Modules, Styled Components

**State Management**: {{STATE_MANAGEMENT}}
- Examples: Redux, Zustand, Jotai, Context API

**Build Tool**: {{BUILD_TOOL}}
- Examples: Vite, Webpack, Parcel

---

## Backend

**Runtime**: {{BACKEND_RUNTIME}}
- Examples: Node.js, Python, Go, Rust

**Framework**: {{BACKEND_FRAMEWORK}}
- Examples: Fastify, Express, FastAPI, Gin

**Language**: {{BACKEND_LANGUAGE}}
- Version: {{VERSION}}

**API Style**: {{API_STYLE}}
- Examples: REST, GraphQL, gRPC

---

## Database

**Primary Database**: {{DATABASE_TYPE}}
- Examples: PostgreSQL, MySQL, MongoDB

**Version**: {{VERSION}}
**Provider**: {{DATABASE_PROVIDER}}
- Examples: Self-hosted, AWS RDS, Neon, PlanetScale

**ORM/Query Builder**: {{ORM}}
- Examples: Prisma, Drizzle, TypeORM, SQLAlchemy

---

## Infrastructure

**Hosting Platform**: {{HOSTING_PLATFORM}}
- Examples: Vercel, AWS, Google Cloud, Railway

**Container Runtime**: {{CONTAINER_RUNTIME}}
- Examples: Docker, Kubernetes, None (serverless)

**CI/CD**: {{CICD_PLATFORM}}
- Examples: GitHub Actions, GitLab CI, CircleCI

---

## Monitoring & Observability

**Logging**: {{LOGGING_SOLUTION}}
**Metrics**: {{METRICS_SOLUTION}}
**Error Tracking**: {{ERROR_TRACKING}}

---

## Development Tools

**Package Manager**: {{PACKAGE_MANAGER}}
**Code Quality**: {{LINTING_TOOLS}}
**Testing**: {{TESTING_FRAMEWORKS}}

---

## AOD Kit Internal Tooling

These are tools used by the AOD Kit itself (not the adopter's application stack).

### Shell Scripts

**Bash 3.2** (macOS default `/bin/bash`)
- All `.aod/scripts/bash/*.sh` files AND `scripts/*.sh` files must be Bash 3.2 compatible
- Why: macOS ships Bash 3.2.57 due to GPLv3 licensing; portability is mandatory
- Constraints: No associative arrays (`declare -A`), no case modification (`${var^^}`), no `readarray`/`mapfile`, no `globstar` (`shopt -s globstar`), no `&>` / `|&`
- **Permitted**: Parameter expansion `${str//pattern/replacement}` (bash 3.2 supports this — used for placeholder literal-replace in Feature 129)
- **Defensive pattern — `set +e` / `set -e` bracket around command substitutions** (precedent: `scripts/check-manifest-coverage.sh:115-118`; applied: `scripts/update.sh:832` via Feature 132; enforced via FR-017 across both new F134 modules at `.aod/scripts/bash/bootstrap.sh` and `.aod/scripts/bash/check-placeholders.sh`): When a script runs under `set -euo pipefail` and needs to capture a non-zero helper return code via `local rc=$?`, the `set -e` must be temporarily disabled across the command substitution. Otherwise bash exits **before** `$?` is captured and the error-collector branch becomes unreachable. `|| true` is **NOT** a valid substitute on bash 3.2 — it clobbers `$?` to zero. F132 introduced the bracket to fix one site; F134 promoted it to a recurring requirement (FR-017) and documented it as a first-class kit pattern. See Feature 132 PRD/plan, [F134 plan.md](../../../specs/134-update-bootstrap-placeholder-migration/plan.md) §FR-017, and [03_patterns/README.md `set +e` bracket](../03_patterns/README.md#pattern-set-e-bracket-for-rc-capture-under-strict-shell).
- **CI enforcement** (Features 128, 129, 130): Three workflows now mirror the same bash:3.2 Docker pattern — catches bash-4+ regressions in the validators themselves even though GitHub's `ubuntu-latest` runner ships bash 5.x:
  - `.github/workflows/manifest-coverage.yml` — runs `scripts/check-manifest-coverage.sh` (template-file ownership manifest), then `scripts/retire-paths.sh --check` (retired-path list, Feature 225) in the same container. Feature 225 also added a second job, `retired-paths-bats`, that runs the #225 bats suites twice: inside `bash:3.2` via `tests/run-225-bash32.sh` (busybox userland, root, case-sensitive) and natively on `ubuntu-latest` as the non-root runner (GNU, bash 5). `fetch-depth: 0`, because the seed and compatibility suites read `dfd23cc` and `1acb6bf`. Feature 209 added a `check-no-merge-heal.sh` step to the first job and a third job, `enforcement-tests-bash32`, that runs the 11 hook and tool test files (`tests/unit/{hook-lib,reviewer-guard,return-check,deploy-guard,heal-merge-guard,apply-revision,repro-run,enforcement-check,ro-classify,skill-rename-gate}.test.sh`, `tests/integration/worktree-merge.test.sh`) inside `bash:3.2` with `jq git tar grep coreutils` installed; a missing test file fails the job. Feature 215 added `tests/unit/delivery-cost.test.sh` and `tests/unit/tracker-mark-done.test.sh` to that job, plus a `/bin/bash` symlink in the container, because both suites call `/bin/bash` by path and the image keeps bash 3.2 only in `/usr/local/bin`. Feature 212 added `tests/unit/plan_scope.test.sh` and Feature 213 added `tests/unit/build_gates.test.sh` (runs the commands taken from the `/aod.build` prompt) to the same job. Feature 216 added `tests/unit/gh-repo-resolve.test.sh` and `tests/unit/create-issue-skip-existing.test.sh` (stub `gh` first on `PATH`, empty `GH_CONFIG_DIR`, dummy `GH_TOKEN`, so no test reaches the real `gh`)
  - `.github/workflows/extract-coverage.yml` — runs `scripts/check-extract-coverage.sh` (extraction classification snapshot)
  - `.github/workflows/stack-contract.yml` — runs `.aod/scripts/bash/stack-contract-lint.sh --all` (stack pack test contract schema)

  All three workflows SHA-pin `actions/checkout`, use `permissions: contents: read`, and set `concurrency.cancel-in-progress: true`. The `stack-contract.yml` workflow adds path filters (`stacks/**/STACK.md`, the lint script, the workflow file itself) to avoid running on unrelated PRs; fetch-depth stays at 1 because the lint reads only working-tree files.

**Key scripts**:
| Script | Purpose | Added |
|--------|---------|-------|
| `.aod/scripts/bash/logging.sh` | Simple logging utility for timestamped log entries; provides `aod_log` function with configurable output path and graceful error handling | Feature 049 |
| `.aod/scripts/bash/run-state.sh` | Atomic read/write/validate for orchestrator state (`.aod/run-state.json`); includes compound helpers for incremental reads and governance caching; **net-new `aod_state_signoff_present()` (F180)** — role-tagged sign-off + DoD-acknowledgment presence gate consumed by `/aod.deliver` close (0/1/2 fail-closed contract, mirrors `aod_state_cache_is_fresh`; presence only — DoD quality verdict stays human). **F182 relaxed the gate to per-artifact required roles** (spec→PM; plan→PM+Arch; tasks→PM+Arch+TL + DoD-ACK), deleting 3 of 9 role-check blocks so a normally-governed delivery passes; taxonomy, fail-closed guards, and role-scoped reads unchanged. **Feature 214 added** `aod_state_normalize` (brings an old state file to the current shape; schema stays `1.0`), `aod_state_record_acceptance` (the decision at Define or Plan; refuses an automatic acceptance over a recorded Stop, exit 3) and `aod_state_lifecycle_summary` (the figures of the Lifecycle Complete summary). | Feature 022, extended Features 030, 180, 182, extended Feature 214 |
| `.aod/scripts/bash/run-stage-check.sh` | Read-only check of whether Define or Plan of one feature is done, from the frontmatter of the PRD, spec.md, plan.md and tasks.md (`define <NNN>`, `plan <NNN>`). Prints one `key=value` result line; exit 0 pass, 1 not done, 2 usage error, ambiguous or unreadable. Bash 3.2 and POSIX `awk`, no `jq`. Called by the real run, the entry modes, the dry run and the status display of `/aod.run` | Feature 214 |
| `.aod/scripts/bash/github-lifecycle.sh` | GitHub Issue label management for stage transitions; Projects board sync (`aod_gh_reconcile_board`, `aod_gh_add_to_board`, `aod_gh_move_on_board`); `AOD_BOARD` env var support and board cache validation; **public `aod_gh_setup_labels()` for one-shot stage-label bootstrap** (F172, callable via subshell-source pattern from `init.sh`); strict title-pinned board discovery — no greedy "AOD Backlog" fallback (F172). **Feature 216 added** `aod_gh_resolve_repo`: one repository for every `gh` call, the first source with a value wins (`AOD_REPO` from the environment, then `.env`, then `GH_REPO`, then `gh repo view` given the `origin` URL normalised to `https://{host}/{owner}/{name}`, never the bare `gh repo view`, which follows an `upstream` remote on a fork); validates `owner/name` and rejects `.` and `..` segments; sets `AOD_REPO` and `AOD_REPO_SOURCE`, exports `GH_REPO`; lazy (no network call at source time) and idempotent; called from `aod_gh_check_available`, `aod_gh_find_issue` and the `reconcile-board.sh` hook. Also `aod_gh_find_exact_title` (paginated listing of all issues, open and closed, title compared in the shell case-insensitively, never inside a `--jq` filter or search query; fails closed, return 2) and an optional `create_only` fifth argument to `aod_gh_create_issue` that skips the phrase-search update path. Contract: `specs/216-remove-orchestrator-api-dependency-retire-aod-orch/contracts/repo-resolution.md` | Pre-022, extended Features 121, 172, 216 |
| `.aod/scripts/bash/create-issue.sh` | Executed, not sourced: creates one GitHub Issue with stage and type labels (`--title`, `--body`, `--stage`, `--type`). Called by `/aod.blueprint`, `/aod.discover`, `/aod.define` and `/aod.deliver`. **Feature 216 added** repository resolution after its `gh` and auth checks, with `[aod] Repository: {owner/name} (from {source})` on stderr before any change, and `--skip-existing`: create-only, an issue with the same title (any state) is reported and left unchanged, exit 3. With the flag, exit 0 always carries an issue number; a failed listing, a missing or logged-out `gh`, or no number back is exit 1 and nothing counts as created. `/aod.blueprint` always passes it. No repository resolvable: exit 1 with the fix, where it used to crash on an unset `AOD_REPO`. Contract: `specs/216-remove-orchestrator-api-dependency-retire-aod-orch/contracts/create-issue-cli.md` | Feature 080, extended Feature 216 |
| `.aod/scripts/bash/backlog-regenerate.sh` | Regenerate product backlog from GitHub Issues; triggers board reconciliation after BACKLOG.md write (guarded by `aod_gh_check_board`) | Pre-022, extended Feature 121 |
| `.aod/scripts/bash/template-manifest.sh` | Line-delimited manifest parser + category lookup + glob match + precedence resolution (`while read` + `case`, bash 3.2); powers `/aod.update` | Feature 129 |
| `.aod/scripts/bash/template-validate.sh` | Path sanitization (`..`, `~`, absolute-path reject), symlink rejection, residual placeholder scan; assertion helpers used by both update and sync flows | Feature 129 |
| `.aod/scripts/bash/template-json.sh` | JSON output helpers. `schema_version` comes from the plain (not exported) shell variable `AOD_TEMPLATE_JSON_SCHEMA_VERSION`, default `"1.0"`; `update.sh` sets `1.1` (F225, D-4). `aod_template_json_escape` drops control bytes other than TAB/LF so output is always a valid JSON string (F208) | Feature 129, extended Features 208, 225 |
| `.aod/scripts/bash/template-retired.sh` | Retired-path list library (`AOD_RETIRED_API=1`). Strict parser `aod_retired_parse` (header gate `# aod-retired-paths: 1`, FR-002 rules, whole file validated before any decision); presence (`aod_retired_present`, `aod_retired_dir_has_leaf`: a `dotglob`/`nullglob` glob, never `ls`); hashing (`aod_retired_sha256_file`, `aod_retired_sha256_stdin`: `sha256sum` else `shasum -a 256`, output must be 64 hex, regular files only); decisions (`aod_retired_fp_match`, `aod_retired_more_protective`, `aod_retired_ancestors_ok`, `aod_retired_is_guarded`); `aod_retired_fold` (`LC_ALL=C tr 'A-Z' 'a-z'`). Sourced conditionally by `update.sh`: a missing library or API mismatch disables removals with one warning instead of breaking the update. Also sourced by `scripts/retire-paths.sh`, so updater and CI share one validator | Feature 225 |
| `.aod/scripts/bash/template-git.sh` | HTTPS upstream fetch (standalone `git clone --depth=1`), diff computation, retag detection, same-filesystem device-number helper (`stat -f %d` on BSD / `stat -c %d` on GNU) | Feature 129 |
| `.aod/scripts/bash/template-substitute.sh` | 12-placeholder canonical list (single source of truth, refactored from `init.sh:117-161`) + bash parameter-expansion literal-replace + `.aod/personalization.env` loader | Feature 129 |
| `.aod/scripts/bash/stack-contract-lint.sh` | Bash 3.2 fenced-YAML parser + schema validator for stack pack test contracts (3-key schema: `test_command` + XOR(`e2e_command`, `e2e_opt_out`)). Stable exit-code taxonomy (0/1/2/3/4/5); single-file and `--all` repo-wide modes; `awk` range match on HTML sentinel comments for block extraction; compiler-diagnostic stderr format (`[aod-stack-contract] <file>:<line>: <SEVERITY>: <message>`); inline `CONTENT_PACKS=()` allowlist for content-only packs (e.g., knowledge-system) | Feature 130 |
| `.aod/scripts/bash/bootstrap.sh` | Bootstrap subcommand implementation invoked from `scripts/update.sh --bootstrap`. Owns: overwrite-guard (FR-002-a) and PLSK-fingerprint guard (FR-002-b); upstream URL resolution via `CANONICAL_URL` extraction or env (FR-003); shallow-clone orchestration via F129 `aod_template_fetch_upstream`; 8-auto + 4-prompt placeholder discovery (FR-006); confirmation UX via F129 `aod_update_confirm` (FR-007); atomic writes via F129 `aod_template_init_personalization` + `aod_template_write_version_file` (FR-004, FR-008); F132 rc-capture brackets at every helper call site (FR-017) | Feature 134 |
| `.aod/scripts/bash/check-placeholders.sh` | Placeholder drift scanner invoked from `scripts/update.sh --check-placeholders`. Owns: scope computation from `git ls-files` minus exclusion list (FR-011); detection pattern `{{[A-Z_][A-Z0-9_]*}}` (FR-012); canonical-set filter against `AOD_CANONICAL_PLACEHOLDERS` (FR-013); `LEGACY_MAP` definition + version-stamped migration-table emitter (FR-015); flag-only enforcement — zero mutation of adopter files under any circumstance (FR-016); exit code 13 on drift (non-colliding with F129 0–10 and F139 10–12, allocated under [ADR-013](../02_ADRs/ADR-013-delivery-verification-first.md) additive-only philosophy) | Feature 134 |
| `.aod/scripts/bash/models-sync.sh` | Single writer of agent `model:`/`effort:` frontmatter from `aod.models.yaml`. Executed, not sourced; self-contained (sources nothing, never `eval`s input). Modes `sync [<agent>]`, `--check`, `--show`, `--set`, `--offers`; `--machine` prints `[models]` event lines. One POSIX `awk` parser (macOS awk, mawk, busybox awk). Two-pass all-or-nothing writes via `mktemp` + `cp -p` + `mv`; refuses symlinked or out-of-root agent dirs. Exit 0/1/2/3/4. Called by `/aod.models`, `scripts/update.sh` (installed copy only) and `scripts/extract.sh` Step 0b | Feature 208 |
| `.aod/scripts/bash/enforcement-check.sh` | Reports whether native enforcement can run in this workspace: Claude Code version against 2.1.331 (`ok`/`old`/`unknown`), workspace trust from `~/.claude.json` (`yes`/`no`/`unknown`; only that one value is read), and whether `.claude/settings.json` + `settings.local.json` register `deploy-guard.sh` and `heal-merge-guard.sh` as `PreToolUse` commands and set `worktree.baseRef: "head"`. `--notice` (default) prints a non-blocking notice and the snippet to add; `--json` prints one object for `update.sh`. Always exits 0: a notice, never a gate. Called at the start of `/aod.plan`, `/aod.build` and `/aod.run`, and at the end of `/aod.update` | Feature 209 |
| `.aod/scripts/bash/worktree-merge.sh` | Merges one isolated writer's worktree back into the feature branch (`--base --task --agent --path --branch`), once per writer in task order: verifies the pair against `git worktree list`, copies results files out with no clobber (since Feature 213 a file whose name starts with a reviewer's name, in any letter case, is copied only when that reviewer is the writer; otherwise one line says it was not copied), makes a `--no-verify` wip commit, checks ancestry, then forbidden paths (`tasks.md`, `agent-assignments.md`, `build-review.md`, `.aod/run-state.json`, `.aod/pr-mode/`; case-insensitive, every commit in the range), then `merge --no-ff` and cleanup. Refuses `main`, `master` and a detached HEAD. Exit 0 / 1 / 3 ancestry (task re-runs sequentially) / 4 conflict (merge aborted, worktree kept) / 5 forbidden path / 6 worktree missing or empty. Its exec bit is the isolation switch in `/aod.build` Step 4 | Feature 209 |
| `.aod/scripts/bash/apply-revision.sh` | Applies a reviewer's `.aod/results/<agent>[-<suffix>].revision.md` (header `<!-- aod:revision v1 -->`, one `aod:target path=… end=<nonce>` block of full replacement content per file). `--dry-run` (default) prints a diff per target; `--yes` writes each through a temp file + `mv`. At least one `--allow` glob is required; a hard-deny list (`.claude/**`, `.aod/scripts/**`, `.github/**`, `scripts/**`, `**/*.sh`, the manifest, the retired-path list, `.git/**`, `CLAUDE.md`, `Makefile`) cannot be overridden; a shrink (below 70% of 40+ lines) and elision-marker guard refuses truncated replacements unless the block sets `shrink="ok"`. Exit 0/1/4. Contract: `specs/209-native-enforcement/contracts/revision-and-repro.md` §A | Feature 209 |
| `.aod/scripts/bash/repro-run.sh` | Runs one reviewer REPRO REQUEST command as an argv (never through a shell) with a scrubbed environment. Default: a git-backed scratch copy outside the repository root; `--in-place` only for the test-runner allowlist. Without `--confirmed` it runs only the project's own test command or a test runner on one committed, unchanged file outside `.aod/results/`, without further arguments (Feature 213). Fences the main checkout (porcelain, HEAD and a checksum of every listed file, before and after) and exits 3 on a mutation. It detects, it does not prevent: not a sandbox. Exit = the command's status, 3 main checkout mutated, 4 usage, setup failure or refusal. Contract: `revision-and-repro.md` §B | Feature 209 |
| `.aod/scripts/bash/delivery-cost.sh` | Prints the five-row delivery cost block (Tokens, Cost, Review rounds, Settings, Cost coverage) for one feature branch from the local Claude Code transcripts under `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects`. Read-only and content-blind: stdout holds only counts, token totals, model ids and dates; every `jq`/`find`/`grep`/`xargs` stderr goes to `/dev/null`, and stderr carries only a closed list of fixed warnings. Two concurrent date-floored prefilters (`find -mtime -N`, then `xargs -0 -r -n 10 -P` batches that each write their own `mktemp` file), session-family closure, a per-file `cwd` guard against the repo and every worktree, one `line_view` jq function as the only transcript-format knowledge, one reduce with field-wise-max dedupe by `message.id // requestId`, then pricing from `.aod/model-prices.json`. Review rounds are drafted from sign-off notes (POSIX awk, rules R1 to R6); settings come from `models-sync.sh --show`. Flags `--branch` (required), `--until`, `--at-deliver`, `--section`, `--repo`. Exit 0 (always under `--at-deliver` once the arguments validate), 2 usage, 3 hand run without `jq` or repo. Called once by the `/aod.deliver` skill at Step 2. Contract: `specs/215-delivery-cost-row/contracts/delivery-cost-cli.md` | Feature 215 |
| `.aod/scripts/bash/tracker-mark-done.sh` | Marks a loop's row Done in planning-doc tables (`find docs/planning -name '*.md'`, or `--file`): only tables whose header row has `Issue` and `Status` cells, only the row whose Issue cell is exactly `#N`. Keeps the nearest Done row's shape, carries only known fields (PR, docs PR, follow-ups) and moves an exact `Next`. Dry run (default) prints a unified diff and a `cksum` per file; `--apply --expect-sum` refuses (exit 4) when a file changed since the dry run, else writes through `mktemp` in the target directory + `mv`. Re-entry safe (`skip: already done`); symlinked trackers are skipped; silent exit 0 when nothing matches, so adopters see no output. Exit 0/1/2/3/4. Called by `/aod.document` Step 5a. Contract: `specs/215-delivery-cost-row/contracts/tracker-mark-done-cli.md` | Feature 215 |

**Maintainer-facing CLI entry points** (not libraries — executed directly):
| Script | Purpose | Added |
|--------|---------|-------|
| `scripts/update.sh` | Adopter-facing CLI — `make update` / `/aod.update` entry point. Reads manifest, fetches upstream, stages, applies atomically. Embeds hardcoded user-owned guard list (FR-007) for tamper resistance. **Feature 134 added** two additive, mutually-exclusive subcommand branches: `--bootstrap` (delegates to `.aod/scripts/bash/bootstrap.sh`; also reachable via `make update-bootstrap`) and `--check-placeholders` (delegates to `.aod/scripts/bash/check-placeholders.sh`; exit 13 on drift). Default `make update` happy path is unchanged. **Feature 208 added** `aod_update_personalize_upstream` between fetch and plan: pre-fills placeholders in fetched `personalized` files and applies the adopter's `aod.models.yaml` to the fetched agents with the installed `models-sync.sh`; preview gains a Model settings section, JSON gains `models:` warnings. Exit codes unchanged. **Feature 225 added** retirement of template files: `aod_update_plan_removals` (after plan; FR-004 9-row decision table into a parallel `UPDATE_REMOVALS` array, never `UPDATE_OPERATIONS`), a Removals preview section, apply sub-steps `_aod_update_apply_removals` (quarantine under `$UPDATE_RUN_DIR/pending/` → re-hash → `removed/`, or `ln` restore with an `-ef` post-check, else `kept/`), `_aod_update_apply_case_normalize` (two-step rename through `.aod-case.<hex>`), `_aod_update_apply_prune` (`rmdir` only), a read-only `git mv` index hint, JSON `removals[]` with `schema_version` 1.1, the `RETIRED_INTERNAL_DENY` readonly array beside `USER_OWNED_GUARD`, signal traps that exit 128+n and preserve the run dir, and fd 9 (`exec 9>&2`) for restore hints. `aod_update_apply` is return-based. List parse failures and the FR-009 file↔directory flip halt with exit 1; no new exit codes. **Feature 209 added** the enforcement notice: after apply and on the "Already up to date" path, human mode runs the adopter's installed, non-symlink `enforcement-check.sh --notice`; JSON mode embeds its `--json` object as an optional top-level `enforcement` key (additive, `schema_version` stays 1.1). The notice first appears on the update after the one that installs the script. Exit codes unchanged. | Feature 129 (extended Features 134, 208, 209, 225) |
| `scripts/check-manifest-coverage.sh` | Bash 3.2 validator — iterates `git ls-files`, asserts each file is categorized in the manifest. Runs in CI (Docker `bash:3.2` to catch bash-4+ regressions in the validator itself) and optionally as a pre-commit hook | Feature 129 |
| `scripts/extract.sh` | Maintainer-facing `user → PLSK` extraction pipeline. Directory allow-list (`MANIFEST_DIRS` + `MANIFEST_ROOT_FILES`), externalized content-reset templates under `scripts/reset-templates/`, five-layer defense bundle (allow-list / residual scan / deny-list regex / safe-path assert / fail-loud template existence). **Feature 208**: `aod.models.yaml` added to `MANIFEST_ROOT_FILES`; Step 0b model-settings pre-flight (exit 2 on drift). **Feature 225**: Step 2b ships `.aod/retired-paths.txt` beside the template manifest. **Feature 215**: Step 2b also ships `.aod/model-prices.json` | Pre-128 (refactored F128, extended F208, F225, F215) |
| `scripts/retire-paths.sh` | Maintainer helper for `.aod/retired-paths.txt`. Append mode (`--kit <kit-clone> --commit <sha>` or explicit paths) derives each retired path's category and the SHA-256 of every version PLSK and the kit ever shipped, then writes the header and sorted entries; it fails closed (exit 1) if a rewrite would drop an existing entry. `--check` (CI) parses the list, rejects entries row 3 would always guard (folded guard list, `RETIRED_INTERNAL_DENY`, `.git` segment) and folded file↔directory flips against live paths. Reads the guard arrays by sourcing `scripts/update.sh`. Exit 0/1/2. **Extract-excluded** (`.extractignore`): never ships to the kit or adopters, and has no Makefile target because the Makefile ships. **Feature 209 added** `--also-hash <old-path> <path>`: one explicit path whose entry also folds in the history hashes of `<old-path>`, for a rename (such as `skill.md` → `SKILL.md`) whose new path never shipped under its own name; an old path with no history is an error | Feature 225 (extended Feature 209) |
| `scripts/check-extract-coverage.sh` | Bash 3.2 validator — iterates `git ls-files`, classifies each file against `MANIFEST_DIRS` + `MANIFEST_ROOT_FILES` + `.extractignore`, diffs against `scripts/extract-classification.txt` snapshot. Runs in CI (Docker `bash:3.2`) to catch manifest ↔ tracked-file drift at PR time | Feature 128 |
| `scripts/sync-upstream.sh` | Legacy maintainer-only sync helper. Non-interactive flags (`--yes`, `--dry-run`, etc.) added to support CI/automation paths; no-flags default preserves interactive prompts | Pre-128 (extended F128) |

### CLI Dependencies

| Tool | Required By | Purpose | Install |
|------|-------------|---------|---------|
| `jq` | `run-state.sh`; `.claude/hooks/reviewer-guard.sh` and `heal-merge-guard.sh` (Feature 209: a missing `jq` blocks the call); `deploy-guard.sh` once a deploy pattern is active; `return-check.sh` and `enforcement-check.sh` (optional: without `jq` they allow or report `unknown`); `delivery-cost.sh` (Feature 215: without `jq` the transcript rows read `not captured: jq not found` under `--at-deliver`, and a hand run exits 3) | JSON parsing and atomic state manipulation; reading hook input; reading Claude Code transcripts and the price table | `brew install jq` (macOS) / `apt-get install jq` (Linux) |
| `gh` | `github-lifecycle.sh`, `create-issue.sh`, `run-state.sh` (optional), `scripts/init.sh` (optional); `/aod.blueprint` (required since Feature 216: GitHub is its only back end, and it stops with the fix when `gh` is missing or not authenticated); `heal-merge-guard.sh` (label lookup on a PR merge command; a failed or timed-out lookup blocks the merge); `delivery-cost.sh` (optional, Feature 215: a hand run looks for the deliver close commit in the merged PR's commits; absent or failing, it prints a fixed warning and falls through) | GitHub Issue/label management, Projects board sync and reconciliation, board creation during init; repository resolution (`gh repo view` on the `origin` URL when neither `AOD_REPO` nor `GH_REPO` is set, Feature 216); repository creation by `/aod.blueprint` after the owner confirms | `brew install gh` / `gh auth login` |
| Claude Code ≥ 2.1.331 | Agent frontmatter `hooks:` and `disallowedTools`, `onFailure: block`, `isolation: "worktree"`, `worktree.baseRef` (Feature 209) | Runs the native enforcement hooks. Frontmatter hooks also need a **trusted** workspace (P-3); in an untrusted one they are skipped silently. `enforcement-check.sh` reports version, trust and settings | `claude update` |

**Note**: `gh` degrades gracefully -- the orchestrator falls back to artifact-only detection when `gh` is unavailable or unauthenticated. Similarly, `scripts/init.sh` skips GitHub Projects board creation when `gh` is missing, unauthenticated, or lacks the `project` OAuth scope, reporting status in the init summary with remediation guidance. The heal-merge guard is the exception: it fails closed, so a merge command it cannot check is blocked. Create-only issue creation (`create-issue.sh --skip-existing`, Feature 216) also fails closed: a failed issue listing is never read as "no match", so a network or rate-limit error creates nothing instead of a duplicate. Since Feature 216 no AOD command depends on a network service other than GitHub.

### Template Variables

Substitution logic is centralized in `.aod/scripts/bash/template-substitute.sh` (Feature 129 — single source of truth, canonicalized from `init.sh:117-161`). Both `scripts/init.sh` (first install) and `scripts/update.sh` (subsequent updates) source the same library and apply the same 12 canonical placeholders.

**Canonical placeholders** (12 — defined in `template-substitute.sh::CANONICAL_PLACEHOLDERS`):

| Placeholder | Replaced With | Mutability |
|-------------|---------------|------------|
| `{{PROJECT_NAME}}` | Adopter's project name (init prompt) | Immutable after init |
| `{{PROJECT_DESCRIPTION}}` | Short project description (init prompt) | Immutable |
| `{{GITHUB_ORG}}` | GitHub org or user (init prompt) | Immutable |
| `{{GITHUB_REPO}}` | Repo name (init prompt) | Immutable |
| `{{AI_AGENT}}` | Primary AI agent (init prompt, default `claude`) | Immutable |
| `{{TECH_STACK}}` | Primary tech stack label (init prompt) | Immutable |
| `{{TECH_STACK_DATABASE}}` | Database tech (init prompt) | Immutable |
| `{{TECH_STACK_VECTOR}}` | Vector store (init prompt) | Immutable |
| `{{TECH_STACK_AUTH}}` | Auth tech (init prompt) | Immutable |
| `{{RATIFICATION_DATE}}` | Constitution ratification date (init-time snapshot) | **Init-only — never recomputed by `/aod.update`** |
| `{{CURRENT_DATE}}` | Initial install date (init-time snapshot) | **Init-only — never recomputed by `/aod.update`** |
| `{{CLOUD_PROVIDER}}` | Cloud provider (init prompt, default "Not yet defined") | Editable by adopter |

**Substitution strategy** (Feature 129 architectural decision): **bash parameter expansion** `${str//pattern/replacement}` — truly literal, bash 3.2 compatible. `sed`-based substitution was REJECTED because `sed` interprets `&` (matched pattern) and `\1` (backreferences) in the RHS even with non-default delimiters — a `PROJECT_NAME="Cats & Dogs"` would break. Bash parameter expansion has no regex interpretation on the replacement side.

**`{{PROJECT_NAME}}` is a first-class template variable** (Feature 061). All user-facing template files in `.claude/`, `docs/`, `CLAUDE.md`, and `README.md` use this placeholder rather than hardcoding "Agentic Oriented Development Kit". After `make init`, adopters see their own project name throughout.

When adding a new user-facing template file to the kit, use `{{PROJECT_NAME}}` wherever the project name should appear and confirm the file is included in the manifest (`.aod/template-manifest.txt`). Files that carry placeholders MUST be categorized as `personalized` so `/aod.update` re-applies the substitutions on every update.

**Legacy placeholder migration** (Feature 134): `LEGACY_MAP` is a static, version-stamped mapping from observed pre-canonical placeholder names (e.g., `{{DATABASE_TYPE}}`, `{{DATABASE_PROVIDER}}`, `{{VECTOR_DB}}`, `{{AUTH_PROVIDER}}`, `{{PROJECT_URL}}`) to their canonical equivalents (or to documented exceptions). Defined in `.aod/scripts/bash/check-placeholders.sh` and conceptually co-located with `AOD_CANONICAL_PLACEHOLDERS` as a single source of truth — adding a legacy alias is a parallel-array update. The `make update --check-placeholders` subcommand reports each detected drift occurrence and emits the `LEGACY_MAP` migration table (versioned with the date it was last touched). See Feature 134 in [01_system_design/README.md](../01_system_design/README.md#feature-134-update-bootstrap-placeholder-migration) for full data flow.

See [ADR-009](../02_ADRs/ADR-009-template-variable-expansion-scope.md), the [Template Variable Expansion pattern](../03_patterns/README.md#pattern-template-variable-expansion), and [downstream-update-architecture.md](../01_system_design/downstream-update-architecture.md) for the full update flow.

---

### Extraction Manifest & Classification Snapshot (Feature 128)

**Purpose**: The `user → PLSK` extraction pipeline (maintainer-only, `scripts/extract.sh`) must never ship private data (active specs, closed PRDs, security scan artifacts, maintainer credentials) downstream. Feature 128 replaces the hand-curated per-file manifest with a directory-based allow-list plus a committed classification snapshot gated by CI.

**Manifest composition** (inline in `scripts/extract.sh`):

| Component | Type | Role |
|-----------|------|------|
| `MANIFEST_DIRS` | Bash array of top-level directory paths | Allow-list; every file inside auto-ships unless overridden |
| `MANIFEST_ROOT_FILES` | Bash array of root-relative file paths | Allow-list; explicit root-level files that ship |
| `.extractignore` | gitignore-style glob patterns (no negation in v1) | Subtractive overlay; removes files from allow-listed directories |
| `CONTENT_RESET_FILES` | `<dest>:<template-src>` registry | Files shipped then overwritten with a reset template (sync mode only) |
| `scripts/reset-templates/*` | Externalized template bodies | Source-of-truth content for reset targets (replaces former inline heredocs) |

**Classification values** recorded in `scripts/extract-classification.txt`:
- `SHIP` — file is covered by `MANIFEST_DIRS` or `MANIFEST_ROOT_FILES` and not excluded
- `EXCL-by-override` — file would ship, but is removed by `.extractignore`
- `EXCL-by-construction` — file is in a private-by-construction directory (e.g., `specs/`, `.security/`, `.aod/closures/`)

**Five-layer defense bundle** (binary acceptance — all five required):

1. **Allow-list** (`MANIFEST_DIRS` + `MANIFEST_ROOT_FILES`) — additions require explicit maintainer intent
2. **Residual placeholder scan** (`aod_template_scan_residual_placeholders`) — rejects shipped files with leftover `{{[A-Z_]+}}` markers
3. **Deny-list regex scan** — inline `DENY_LIST_PATTERNS` array in `extract.sh` (project markers + maintainer-username pattern, LICENSE excluded)
4. **Safe-path assert** (`aod_template_assert_safe_path` + `aod_template_assert_no_symlink`) — rejects `..`, absolute, `~`, `.`, and symlink entries
5. **Fail-loud template existence** — missing content-reset template path halts within 1 s before any destination write (SC-010)

**CI enforcement**: `.github/workflows/extract-coverage.yml` runs `scripts/check-extract-coverage.sh` in a `bash:3.2` Docker container on every push/PR to main. It computes live classifications from `git ls-files`, diffs against the committed `scripts/extract-classification.txt` snapshot, and emits compiler-diagnostic output (`extract-classification.txt:N: <message>`) on divergence. Maintainer remediation: `make extract-classify` regenerates the snapshot; `git diff` + explicit commit acknowledges the change. Target recovery time: <5 min.

**Makefile targets**:
| Target | Purpose |
|--------|---------|
| `make extract-check` | Run the validator locally without regenerating the snapshot |
| `make extract-classify` | Regenerate `scripts/extract-classification.txt` from the current manifest + `.extractignore` |

**Non-interactive sync flags** (`/aod.sync-upstream`, `scripts/sync-upstream.sh`):
- `--yes` — skip interactive confirmation prompt (dirty-tree abort guard still applies)
- `--dry-run` — print preview without writing
- `--strategy={main,branch,manual}` — select commit strategy non-interactively
- No-flags path preserves pre-128 interactive default (FR-024 backwards compatibility)

See [upstream-sync-architecture.md](../01_system_design/upstream-sync-architecture.md) for the full push-flow topology and five-layer defense diagram.

---

### Template Manifest & Version Pin (Feature 129)

**File**: `.aod/template-manifest.txt` (upstream source of truth; fetched fresh by adopter on each `make update`).

**Format**: Line-delimited plain text — `<category>|<path-or-glob>` per line. Parser uses `while read` + `case` (bash 3.2 compatible). Comments (`#`) and blank lines ignored.

**Categories** (6): `owned`, `personalized`, `user`, `scaffold`, `merge`, `ignore`. Precedence (highest wins): `ignore > (hardcoded user-owned guard list, FR-007) > user > scaffold > merge > personalized > owned`.

**File**: `.aod/aod-kit-version` (adopter-side). Bash-sourceable KV written atomically via temp + `mv` (ADR-001 pattern). 5 required fields: `version`, `sha`, `updated_at`, `upstream_url`, `manifest_sha256`.

**File**: `.aod/personalization.env` (adopter-side). Bash-sourceable KV created by `init.sh`, read by `/aod.update` on every run. Values must not contain newlines or `|` (rejected at load).

**Supply-chain defenses** (three independent mechanisms, all introduced by Feature 129):
1. **Commit SHA pinning** — every install/update records exact upstream SHA.
2. **Retag detection** — if a tag now points to a different SHA than recorded, halt unless `--force-retag`.
3. **Manifest SHA-256 tracking** — fetched fresh each run; `user → owned` transitions flagged in preview.

**CI enforcement**: `.github/workflows/manifest-coverage.yml` (the upstream template's first CI workflow) runs `scripts/check-manifest-coverage.sh` in a `bash:3.2` Docker container on every push/PR. `actions/checkout` SHA-pinned (not `@v4`), `permissions: contents: read`, concurrency group with `cancel-in-progress`.

See [downstream-update-architecture.md](../01_system_design/downstream-update-architecture.md) for the full topology and atomicity contract.

---

### Retired-Path List (Feature 225)

**File**: `.aod/retired-paths.txt` (manifest `owned`; shipped by `extract.sh` Step 2b; read by `update.sh` only from the fetched upstream copy). Line 1 is the frozen header `# aod-retired-paths: <N>`. Each entry is `<path>|<category at retirement>|<sha256>[,<sha256>…]`, one per retired file, append-only. The seed holds 37 entries (the #219 removals, `scripts/retire-paths.sh --kit <kit> --commit dfd23cc`).

**Why fingerprints of every shipped version**: the update fetch is `git clone --depth=1`, so the updater cannot diff against old template versions. Every-version fingerprints carry that history and cover adopters who skipped releases. A file is removed only when it is `owned`, a regular file, and its bytes match a fingerprint; anything else is reported for review. Prior art: dpkg `rm_conffile` (hash-gated removal, move aside before final removal). Rationale and alternatives: [ADR-016](../02_ADRs/ADR-016-fingerprint-gated-template-retirement.md).

**Why a versioned header**: the parser that reads the fetched list is the adopter's **installed** one. A newer format (`N > 1`) makes an older updater skip removals with one warning and finish the update, so it can install the newer parser; a strict parser without the gate would lock every older updater out at the first format change.

**No new dependencies**: bash 3.2, `sha256sum` or `shasum -a 256`, `tr`, `ln`, `mv`, `rmdir`, `find`; bats-core for tests. No network call beyond the existing fetch.

---

### Model & Effort Settings (Feature 208)

**Files**: `aod.models.yaml` (repo root; person-owned, manifest `scaffold`: copied when missing, never overwritten) and `.aod/templates/aod.models.template.yaml` (template reference, `owned`). One line per agent: `<agent>: { model: <m>, effort: <e> }`. Allowed models `opus | sonnet | haiku | fable | inherit`; efforts `low | medium | high | xhigh | max`; pinned `claude-*` IDs refused.

**Why a line-per-agent flow-map subset, not full YAML**: the same bash 3.2 / no-`yq` constraint as the Feature 129 manifest (`yq` rejected as a new dependency, [research R-1](../../../specs/208-model-effort-config/research.md)). One POSIX `awk` program in `models-sync.sh` parses it; nothing else parses it (`extract.sh` only byte-compares it).

**Writer**: `.aod/scripts/bash/models-sync.sh` only. `/aod.models` (conversational front end) and `/aod.update` call it; neither edits the file or agent frontmatter directly.

**Makefile targets**:
| Target | Purpose |
|--------|---------|
| `make models-sync` | Apply `aod.models.yaml` to `.claude/agents/` |
| `make models-check` | Exit 1 when any agent differs from `aod.models.yaml` |

**No new dependencies**: bash 3.2, POSIX `awk`, `sed`, `cmp`, `mktemp`; bats-core for tests. Resolution order and tier guidance: [ADR-014](../02_ADRs/ADR-014-per-agent-model-tiering-alias-convention.md) Amendment 2026-11-29. Adopter guide: [MODEL_EFFORT_CONFIG.md](../../guides/MODEL_EFFORT_CONFIG.md).

---

### Native Enforcement Hooks (Feature 209)

**Directory**: `.claude/hooks/` (manifest `owned` through `owned|.claude/hooks/**`; the narrow `user|.claude/hooks/deploy-patterns.local` entry keeps the adopter's pattern list out of `/aod.update`). Every hook is bash 3.2, reads its JSON input only through `jq`, never `eval`s it, and sources the shared library `.claude/hooks/lib/aod-hook-lib.sh` (shell segment scanner, `jq` gate, `ERR`/`EXIT` trap, watchdog). Decision record: [ADR-017](../02_ADRs/ADR-017-native-enforcement.md).

| Hook | Registered in | Event | Timeout / on failure | Enforces |
|------|---------------|-------|----------------------|----------|
| `reviewer-guard.sh <agent>` | Frontmatter of product-manager, architect, team-lead, code-reviewer (beside `disallowedTools: Edit, NotebookEdit, Agent`) | `PreToolUse`, matcher `*` | 10 s, `onFailure: block` (fails closed) | Deny-by-default: Write only to the reviewer's own `.aod/results/<agent>[-<suffix>].md` / `.revision.md`; Bash only through a read-only command and flag allowlist; MCP by read-verb name, browser and device tools blocked |
| `return-check.sh` | Frontmatter `Stop` of all 13 AOD agents (Claude Code delivers it as `SubagentStop`) | `SubagentStop` | 10 s, no `onFailure` (fails open) | Return Contract: at most 15 lines, exactly one `DETAILS:` line naming a regular file under `.aod/results/` |
| `deploy-guard.sh` | `.claude/settings.json` | `PreToolUse`, matcher `Bash` | 10 s, no `onFailure` (fails open before a match) | Opt-in tripwire: blocks a command matching an active pattern from `deploy-patterns.local` unless `agent_type` is `devops`. `deploy-patterns.default` ships comments only |
| `heal-merge-guard.sh` | `.claude/settings.json` | `PreToolUse`, matcher `Bash` | 20 s, `onFailure: block` (fails closed) | Tripwire: blocks merging a PR labelled `e2e-heal` (`gh pr merge`, REST or GraphQL merge, `curl` to a merge URL) |

**Supporting files**: `.claude/hooks/settings-snippet.json` (the two settings registrations plus `worktree.baseRef: "head"`, printed by `enforcement-check.sh --notice` when any item is missing) and `.claude/hooks/deploy-patterns.default`.

**Settings**: `.claude/settings.json` (manifest `user|`; AOD never edits it in an adopter project) now registers both settings guards and sets `"worktree": { "baseRef": "head" }`. A project started from this release gets them from the template; existing adopters add the snippet by hand.

**Worktrees**: `/aod.build` gives each writer `isolation: "worktree"` when one wave message holds two or more writers and `.aod/scripts/bash/worktree-merge.sh` is executable. Claude Code creates those worktrees under the main checkout's `.claude/worktrees/`, which is gitignored.

**Requirements**: Claude Code ≥ 2.1.331 and a trusted workspace for the frontmatter hooks, `jq` for the integrity guards (see CLI Dependencies). The hook paths `.claude/hooks/{reviewer-guard,return-check,deploy-guard,heal-merge-guard}.sh` are a permanent interface (ADR-017 Consequences): adopter settings and modified agent copies keep registering them, and two of them fail closed.

**No new language or package dependency**: bash 3.2, POSIX userland, `git`, `jq`, `gh`. Tests are plain `.test.sh` files run in the `enforcement-tests-bash32` CI job. Adopter guide: [NATIVE_ENFORCEMENT.md](../../guides/NATIVE_ENFORCEMENT.md).

---

### Model Price Table (Feature 215)

**File**: `.aod/model-prices.json` (manifest `owned` through an explicit line; shipped by `extract.sh` Step 2b, because `.aod/` itself is not a manifest dir). Only `delivery-cost.sh` reads it. Keys: `as_of` (exactly `YYYY-MM-DD`), `source` (Anthropic's public pricing page), `unit` (`USD per million tokens`), `zero_cost` (`["<synthetic>"]`), and `models`: one entry per transcript model id with five rates (`input`, `output`, `cache_read`, `cache_write_5m`, `cache_write_1h`) and an optional `long_context` block (`threshold_tokens` plus the same five rates; Haiku 5.5 is tiered at 100K prompt tokens). Lookup is the exact id, then one retry with a trailing `-YYYYMMDD` stripped. An unpriced id shows `n/a` and marks the USD figure incomplete (`≥`); a malformed table gives `not captured: price table invalid` and the token figures still print. Contract: [model-prices.md](../../../specs/215-delivery-cost-row/contracts/model-prices.md).

**Why full model ids, not aliases**: transcripts record full ids, while `aod.models.yaml` allows only aliases. The table covers every id the `opus`, `sonnet`, `haiku` and `fable` aliases resolved to on `as_of`, plus every id seen in this repo's transcripts on #208 to #215.

**Why JSON**: `jq` already reads the transcripts, so a JSON table adds no parser (code-economy rung 5).

**Maintenance**: change prices, `as_of` and `source` in one commit. The file is `owned`, so `/aod.update` overwrites local edits. The Cost row is an API list-price equivalent, not a bill. Rule: [MODEL_EFFORT_CONFIG.md](../../guides/MODEL_EFFORT_CONFIG.md) Maintainers.

**Data source**: the transcript JSONL under `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/` is Claude Code's internal format, not a published API. All knowledge of it sits in the one `line_view` jq function, every line is parsed under `try`, and a failed scan prints `scan incomplete` instead of a silently low total. Claude Code deletes transcripts after `cleanupPeriodDays` (default 30); AOD never sets it.

**No new dependencies**: bash 3.2, `jq`, `git`, `find`, `xargs`, `grep -F`, `cksum`, POSIX `awk`; `gh` optional. Tests are plain `.test.sh` files run in the `enforcement-tests-bash32` CI job. Adopter guide: [AOD_LIFECYCLE.md § Comparing Features](../../guides/AOD_LIFECYCLE.md#comparing-features).

---

### Anti-Rationalization Tables — Markdown Content Convention (Feature 158)

> **Note**: the tables were removed by #210. The convention is retired; the text below is the F158 delivery record.

**Purpose**: 18 in-scope AOD command/skill files (11 commands at `.claude/commands/aod.{spec,plan,project-plan,tasks,build,deliver,document,clarify,analyze,define,discover}.md` + 7 skills at `.claude/skills/~aod-{spec,plan,project-plan,build,deliver,define,discover}/SKILL.md`) ship two new H2 sections — `## Common Rationalizations` (2-column markdown table) and `## Red Flags` (markdown bullet list) — that prime the loaded command/skill at invocation time with file-specific shortcut narratives, concrete consequences, and observable-behavior reviewer audit checklists.

**Post-F219 scope** (2026-11-28): Feature 219 deleted the dead `~aod-build` and `~aod-project-plan` skills, so 17 files carried the sections: 12 commands plus 5 skill files (4 `SKILL.md` files and `.claude/skills/aod-deliver/references/edge-cases.md`). The `/aod.build` command file and the project-plan command file kept theirs at that time. The original 18-file set above is kept as the F158 delivery record.

**Content-only delta — no new dependencies, no new scripts, no new exit codes**: F158 is strictly additive markdown. Every verification check uses pre-existing POSIX `grep` + `awk` (already hard kit dependencies for AOD scripts). The 4 forward-CI audits documented in [retro.md](../../../specs/158-anti-rationalization-tables/retro.md) use only POSIX BRE + portable `awk` one-liners (NO `-P`, NO `-z`, NO PCRE) — confirmed working on BSD grep (macOS), GNU grep (Linux/CI), and BusyBox per AD-003 / SC-003.

**Format contract** (binding for any future Phase 2 CI gate or content audit):

| Section | H2 header (literal) | Body | Anchor |
|---|---|---|---|
| Rationalizations | `## Common Rationalizations` | 2-col table `\| Rationalization \| Reality \|` — 2–8 rows / file (recommended 3–5); first-person quoted ≤15-word narratives in column 1; concrete-consequence ≤25-word rebuttals in column 2 (no appeal-to-authority phrases) | Exactly one blank line between H2 and table |
| Red Flags | `## Red Flags` | Markdown bullet list — ≥3 bullets (recommended 5–8); one externally-observable behavior per bullet | Exactly one blank line between H2 and first bullet |

**Layer split** (AD-005, validated at delivery): command files host invocation-level rationalizations (flags, modes, routing, arguments); skill files host execution-level rationalizations (steps, gates, sign-offs, artifacts). No same-layer pair MAY host the same Rationalization verbatim — the Wave 6 T025 dedupe pass enforces this.

**Adopter sync**: Both `.claude/commands/` and `.claude/skills/` are `owned` opaque overwrites under the F129 manifest. Clean adopter sync via `make update`; F129 conflict-resolution path applies for adopters with non-trivial local edits to any of the 17 files that carried the sections.

**Pattern source**: Adapted from [addyosmani/agent-skills `docs/skill-anatomy.md`](https://github.com/addyosmani/agent-skills/blob/main/docs/skill-anatomy.md) per FR-010 Q-001 (single-line attribution lives in `CLAUDE.md` `## Recent Changes`, not as a hard dependency).

See [01_system_design/README.md Feature 158](../01_system_design/README.md#feature-158-anti-rationalization-tables) for the full Components / Data Flow / Architectural Decisions ledger, and [03_patterns/README.md `Anti-Rationalization Tables — Behavioral Primer`](../03_patterns/README.md#pattern-anti-rationalization-tables-behavioral-primer) for the reusable pattern documentation.

---

### Subagent Results Directory

**Directory**: `.aod/results/` (ephemeral session artifacts, gitignored)
- Architecture: File-based offloading for minimal subagent returns (Feature 073)
- Convention: Each subagent writes detailed findings to `.aod/results/{agent-name}.md` before returning
- Return policy: Subagents return only a STATUS line, a short summary and the DETAILS path to the main context (max 15 lines / ~200 tokens)
- Enforcement (Feature 209): the `return-check.sh` Stop hook on every AOD agent blocks a return that breaks the shape, so the agent rewrites it; reviewers can write only here (their results file and a `.revision.md` that the main session applies with `apply-revision.sh`)
- Overwrite semantics: Each invocation overwrites the prior results file for the same agent
- Initialization: Subagents create the directory if absent (self-healing, no pre-init required)
- See [ADR-010](../02_ADRs/ADR-010-minimal-return-architecture.md) for the design decision
- See [Minimal-Return Subagent pattern](../03_patterns/README.md#pattern-minimal-return-subagent) for implementation guidance

**Context budget impact**: A full Triad review cycle (3 reviewers) consumes less than 600 tokens in the main context (down from 1,500-6,000 tokens), enabling 90+ minute sustained orchestration sessions.

---

### Stack Packs System

**Directory**: `stacks/` (convention contracts, persona supplements, scaffold templates, rules)
- Architecture: Dual-surface injection pattern (Feature 058)
- Management skill: `.claude/skills/aod-stack/SKILL.md` (`/aod.stack use|remove|list|scaffold`)
- State file: `.aod/stack-active.json` (JSON, tracks active pack name and activation timestamp)
- Runtime rules surface: `.claude/rules/stack/` (copied on activation, cleaned on removal)
- See ADR-007 for the design decision behind dual-surface injection

**Shipped packs**:
| Pack | Status | Purpose |
|------|--------|---------|
| `stacks/nextjs-supabase/` | Full | Next.js + TypeScript + Supabase + Prisma + Vercel conventions |
| `stacks/fastapi-react/` | Full | Python FastAPI + SQLAlchemy 2.0 async + React 19 + TypeScript + Vite + Docker Compose (Feature 078) |
| `stacks/fastapi-react-local/` | Full | Python FastAPI + SQLAlchemy 2.0 async + aiosqlite + React 19 + Vite + Tailwind CSS 4 — zero external dependencies, local-first variant (Feature 085) |
| `stacks/swiftui-cloudkit/` | Skeleton | SwiftUI + CloudKit native iOS conventions |
| `stacks/knowledge-system/` | Full | Markdown + YAML + Claude Code for knowledge-intensive content systems (Feature 064) |

**Pack anatomy** (each pack directory):
| Path | Purpose |
|------|---------|
| `STACK.md` | Convention contract (required, ≤500 lines) |
| `agents/*.md` | Persona supplements for specialized/hybrid agents (≤100 lines each) |
| `rules/*.md` | Stack-specific coding rules (copied to `.claude/rules/stack/` on activation) |
| `scaffold/` | Project template files (optional, used by `/aod.stack scaffold`) |
| `skills/` | Stack-specific skills (optional, reserved for future use) |

**Context budget enforcement**:
| Component | Max Lines | Loaded When |
|-----------|-----------|-------------|
| STACK.md | 500 | Every agent invocation (if pack active) |
| Persona supplement | 100 | Specialized/hybrid agent invocations only |
| Stack rules (all files combined) | 200 | Every agent invocation (via rules discovery) |
| Total pack overhead | 800 | Maximum per invocation |

### Stack Pack Test Contract (Feature 130)

**Purpose**: Replace filesystem-based E2E runner detection in `/aod.deliver` Step 9 with a declarative, per-pack contract. Pack authors declare their unit+integration command and either an E2E command or an explicit opt-out reason; the kit reads the contract at delivery time and CI enforces the schema on every PR.

**Contract surface**: Fenced YAML block inside `STACK.md` Section 7 (Testing Conventions), bracketed by HTML sentinel comments so Markdown prettifiers cannot corrupt the machine-addressable edges.

```
<!-- BEGIN: aod-test-contract -->
```yaml
test_command: "<unit+integration>"
e2e_command: "<e2e runner>"      # XOR with e2e_opt_out
# OR
# e2e_opt_out: "<reason — SHOULD include #NNN issue ref>"
```
<!-- END: aod-test-contract -->
```

**3-key schema** (enforced by `stack-contract-lint.sh`):

| Key | Required | Constraint |
|---|---|---|
| `test_command` | Always | Non-empty shell invocation |
| `e2e_command` | XOR with `e2e_opt_out` | Non-empty shell invocation |
| `e2e_opt_out` | XOR with `e2e_command` | ≥10 chars; SHOULD contain `#NNN` |

Unknown keys trigger a distinct error code (exit 4) so typos (`e2e_comand`) surface immediately. The schema is designed for a steady-state of ~10–20 packs; authors are nudged toward wrapper scripts (`./scripts/run-e2e.sh`) when a command would otherwise contain shell-chaining metacharacters (lint emits WARN but not ERROR for `;`, `&&`, `||`, `$()`, backticks).

**Stable exit-code taxonomy** (`stack-contract-lint.sh`):

| Code | Name | Step 9 Treatment |
|---|---|---|
| `0` | VALID | Proceed to Step 9b with extracted command |
| `1` | RUNTIME_ERROR | `e2e_validation.status = "error"` |
| `2` | MISSING_TEST_COMMAND | `e2e_validation.status = "error"` |
| `3` | XOR_VIOLATION | `e2e_validation.status = "error"` |
| `4` | UNKNOWN_KEY | `e2e_validation.status = "error"` |
| `5` | MISSING_BLOCK | **Grace period (one release, FR-031)**: implicit opt-out with stderr warning. **Post-grace**: `e2e_validation.status = "error"`. |

Codes are **stable forever** — adding new codes is permitted; repurposing existing ones is not. This is a versioned API surface between pack authors, `/aod.deliver` Step 9a, and CI (documented in `specs/130-e2e-hard-gate/contracts/stack-contract-lint.md`).

**Multi-violation resolution**: When a single file violates multiple rules, the lint reports every violation in a single pass and exits with the **numerically lowest** applicable code. Example: a file missing `test_command` AND containing an unknown key exits with code 2 (not code 4) but prints both error lines. Step 9a branches on exit code ranges, not string parsing.

**Stderr format** (compiler-diagnostic, parseable by GitHub Actions annotator):

```
[aod-stack-contract] <file>:<line>: <SEVERITY>: <message>
See: docs/stacks/TEST_COMMAND_CONTRACT.md[#<anchor>]
```

**`/aod.deliver` Step 9 integration** (replaces filesystem detection from Feature 113):

1. **Step 9a** reads `.aod/stack-active.json` (absent OR malformed JSON → skip; backward-compat for non-stack-pack projects and defensive against future PRD-058 schema drift).
2. Resolves active pack → `stacks/<pack>/STACK.md` and invokes `stack-contract-lint.sh <path>`.
3. Branches on exit code: 0 → continue to Step 9b with extracted `TEST_COMMAND` / `E2E_COMMAND` / `E2E_OPT_OUT`; 2/3/4/1 → `e2e_validation.status = "error"`; 5 → error branch with lint stderr diagnostic (Feature 142 removed the former grace-period fallback — Issue #142).
4. **Step 9b** generalizes the tester-agent prompt from hardcoded Playwright to "Execute scenarios via the declared E2E command: `${E2E_COMMAND}`." Timeout and agent-failure branches unchanged.
5. **Step 11c** renders `e2e_validation.skip_reason` in delivery.md's E2E Validation Gate table.

**`e2e_validation.command` population rule**: `command` is populated **only** when `status == "pass"` or `status == "fail"`. For `status == "skipped"` (opt-out or grace-period) and `status == "error"`, `command` is absent — the payload semantically says "this is what we ran and these are the results," never "this is what we would have run."

**Content-pack allowlist**: Inline bash 3.2 indexed array in `stack-contract-lint.sh`: `CONTENT_PACKS=("knowledge-system")`. In `--all` mode the script skips these packs (they ship no runtime and no tests). Single-file mode (`lint <path>`) ignores the allowlist — explicit invocation always validates. If the allowlist grows to 3+ entries, a future PRD may extract it to a file (`.contract-ignore`).

**Historical: Grace-period semantics** (FR-031, removed by Feature 142): The grace-period fallback that let packs without a contract block silently skip E2E validation existed in the release prior to Feature 142 (Issue #142). Exit code 5 now routes through the error branch, producing `e2e_validation.status = "error"` instead of `"skipped"`.

**Tester agent parameterization** (`.claude/agents/tester.md`):
- Expertise array line 17: `playwright-automation` → `e2e-automation` (runner-agnostic identifier)
- Body line 65 and 134: references generalized from Playwright-specific examples to "the declared E2E runner from the active pack's STACK.md contract"
- Pre-rename `grep -r 'playwright-automation' .` check mandated in tasks.md to catch downstream skill-matching dependencies

**Day-1 pack rollout** (declarations at #130 ship; see Feature 138 for fastapi-react flip):
| Pack | Declaration |
|---|---|
| `nextjs-supabase` | `e2e_command: "npx playwright test"` |
| `swiftui-cloudkit` | `e2e_opt_out` with tracking issue `#140` |
| `fastapi-react` | `e2e_opt_out` with tracking issue `#138` → **flipped to `e2e_command: "npm --prefix frontend run test:e2e"` in Feature 138 (PR #146, 2026-04-22)** |
| `fastapi-react-local` | `e2e_opt_out` with tracking issue `#138` → **flipped to `e2e_command: "npm --prefix frontend run test:e2e"` in Feature 138 (PR #146, 2026-04-22)** |
| `knowledge-system` | Allowlisted (content pack, no runtime) |

**CI workflow**: `.github/workflows/stack-contract.yml` runs `stack-contract-lint.sh --all` in `bash:3.2` Alpine Docker — mirrors `manifest-coverage.yml` shell (Feature 129). Path filters scope triggers to `stacks/**/STACK.md`, `.aod/scripts/bash/stack-contract-lint.sh`, `.github/workflows/stack-contract.yml`. `actions/checkout` SHA-pinned, `permissions: contents: read`, `concurrency.cancel-in-progress: true`, fetch-depth 1 (lint reads working-tree only).

**Migration doc**: `docs/stacks/TEST_COMMAND_CONTRACT.md` — schema, examples, error codes, wrapper-script pattern, nested-comment pathological case callout.

See [ADR-012](../02_ADRs/ADR-012-stack-pack-test-contract.md) for the full decision record, [Feature 130 plan](../../../specs/130-e2e-hard-gate/plan.md) for the architectural ledger, and [contracts/stack-contract-lint.md](../../../specs/130-e2e-hard-gate/contracts/stack-contract-lint.md) for the binary CLI contract.

### Stack Pack Scaffold Test Dependencies

Tools that ship via stack pack `scaffold/` directories (adopter-side), not as template-level dependencies:

| Tool | Version | Shipped By | Role |
|---|---|---|---|
| `@playwright/test` | `^1.58` | `stacks/fastapi-react/scaffold/frontend/package.json`, `stacks/fastapi-react-local/scaffold/frontend/package.json` | E2E runner for FastAPI stack packs (Feature 138). Ships as `devDependency` — installed by adopter `npm install`. Matches tiangolo FastAPI template pin. |

**Not a template-level dependency**: Playwright runs in adopter projects after `/aod.stack scaffold fastapi-react` (or `-local`). The template repo itself contains no Playwright install. `nextjs-supabase` pack uses `npx playwright test` and follows the same scaffold-only ship model.

### Kickstart Skill

**Skill file**: `.claude/skills/aod-kickstart/SKILL.md` (`/aod.kickstart`)
- Architecture: Three-stage interactive workflow (Idea Intake → Stack Selection → Guide Generation) (Feature 085)
- Output: `docs/guides/CONSUMER_GUIDE_{PROJECT_NAME}.md` — sequenced consumer guide with 6-10 seed features
- Stack detection: Reads `.aod/stack-active.json` to auto-detect active pack; falls back to manual selection
- Seed features structured for direct copy-paste into `/aod.discover`
- No infrastructure dependencies; pure methodology/template skill

### Orchestrator Skill Architecture

**Skill file**: `.claude/skills/aod-run/SKILL.md` (~410 lines, core execution loop)
- Architecture: Segmented prompt with on-demand reference loading (Feature 030)
- Core file contains routing, state machine loop, and stage mapping
- Reference files loaded via Read tool only when needed:

| Reference File | Purpose | Loaded When |
|----------------|---------|-------------|
| `references/governance.md` | Tier table, rejected and blocked ends, spec findings, override | A Define or Plan call ended rejected or blocked, or Plan ended with a spec finding |
| `references/entry-modes.md` | New-idea, issue, resume, status entry handlers | Mode routing |
| `references/dry-run.md` | Read-only preview handler | `--dry-run` flag |
| `references/error-recovery.md` | Corrupted state, Build and Deliver halts, Lifecycle Complete | After each Build and Deliver call, on a corrupted state, and at completion |

- See ADR-002 for the design decision behind prompt segmentation
- **Second adopter (Feature 182)**: `aod-deliver/SKILL.md` (1,183-line core) applies the same on-demand reference loading, offloading leaf sections to `references/{delivery-lock,deliver-flags,render-tables,edge-cases,close-and-document}.md`. Loaded via MANDATORY-Read with fail-closed-on-missing; the happy-path close loads none.

### Orchestrator State

**State file**: `.aod/run-state.json`
- Format: JSON (managed via `jq`)
- Atomicity: Write-then-rename pattern (`write to .tmp`, then `mv`) for crash safety
- Schema version: `1.0`
- Governance cache: `governance_cache` object (Feature 030). Since Feature 214 it is cleared, not written: `/aod.run` no longer stores verdicts in it. No gate reads it since Feature 212, because sign-offs are read from the files
- Compound helpers: `aod_state_get_multi`, `aod_state_get_loop_context`, `aod_state_get_governance_cache` for incremental reads (Feature 030)
- Sign-off presence gate: `aod_state_signoff_present` verifies role-tagged `APPROVED` + DoD acknowledgment across spec/plan/tasks at Deliver close (0/1/2 fail-closed; Feature 180, [ADR-015](../02_ADRs/ADR-015-canonical-dod-source.md))
- See ADR-001 for the design decision behind atomic state management
- See ADR-006 for the design decision behind non-fatal error handling in observability operations

---

**Template Instructions**: Replace all `{{TEMPLATE_VARIABLES}}` with your actual technology choices. Document the "Why" for each major decision.
