# System Design

Auto-generated from approved plan.md files. Each feature section captures component architecture and data flow at the time of planning approval.

---

## System Overview

The AOD Kit comprises four core component types:

| Component | Count | Location | Purpose |
|-----------|-------|----------|---------|
| Agents | 13 | `.claude/agents/` | Specialized AI personas (PM, Architect, Team-Lead, etc.) |
| Skills | 20 | `.claude/skills/` | Automation capabilities (11 public, 9 internal) |
| Commands | 22 | `.claude/commands/` | User-invocable slash commands |
| Rules | 9 | `.claude/rules/` | Behavioral constraints and standards |

### Agent Tiers
- **Core Team** (7): product-manager, architect, team-lead, orchestrator, senior-backend-engineer, frontend-developer, tester
- **Specialized Support** (6): devops, code-reviewer, debugger, web-researcher, ux-ui-designer, security-analyst

### Skill Types
- **Public** (11): User-invocable via `/skill-name` (e.g., `/aod.foundation`, `/security`)
- **Internal** (9): Hidden from the `/` menu by `user-invocable: false`, invoked by commands or orchestrator (e.g., `aod-run`)

---

<!-- Content is auto-populated by /aod.plan when features are planned. -->

### Feature 097: design-capabilities-enhancement

**Components**: 8 components (C1-C8) covering design quality rules (core + supplements), scaffold font fix, build pipeline gate, design token scaffolds, brand identity pattern, personality archetypes, and Figma MCP guide. All file-based — markdown rules, CSS scaffolds, command modifications.

**Data Flow**: Two-layer enforcement: (1) Prevention — core rules + stack supplements + brand/archetype context loaded into agent context at generation time; (2) Detection — grep-based design quality gate in `/aod.build` catches regressions in changed files before PR. Token scaffolds constrain agent output to defined values. Brand identity overrides archetype defaults, which override scaffold defaults.

**Tech Stack**: Markdown (rules, archetypes, docs), CSS with Tailwind v4 `@theme` (token scaffolds), grep-based inline checks (build gate). Follows ADR-011 multi-flag opt-out pattern (`--no-design-check`). No external dependencies.

**Component Map**:

| Component | Location | Purpose |
|-----------|----------|---------|
| Core Design Rules | `.claude/rules/design-quality.md` | Stack-agnostic design quality standards (typography, spacing, color, shadows, component states). Path-scoped since Feature 209: loads when Claude opens a matching UI file (`*.html`, `*.css`, `*.tsx`, `*.vue` and the other UI globs), and UI-writing agents Read it before their first write. |
| Design Context Loader | `.claude/rules/design-context-loader.md` | 5-step discovery sequence with precedence order: brand identity > archetype > scaffold tokens > core rules. Instructs agents to load context before generating UI code. Path-scoped like the core rules (Feature 209), so writer agents Read it as a first step. |
| Design Archetypes | `.claude/design/archetypes/` | 6 personality-based aesthetic presets (boldness, playful, precision, sophistication, technical, warmth). Define font pairing, color palette, spacing, motion style, shadow depth, border-radius. |
| Brand Identity | `brands/{name}/` | Per-project brand overrides. Contains `brand.md` (mandatory), `tokens.css` (mandatory), `anti-patterns.md` (optional), `reference/` (optional). Highest precedence in design context. |
| Stack Design Supplements | `stacks/{pack}/rules/design-quality-tailwind.md` | Tailwind v4 specific implementations of core design rules. Injected via Dual-Surface Injection when a stack pack is active. |
| Scaffold Token Files | `stacks/{pack}/scaffold/*/globals.css` or `app.css` | CSS files with `@theme` token definitions. Constrain agent output to defined design token values. |
| Build Pipeline Gate | `.claude/commands/aod.build.md` Step 6 | Grep-based design quality gate. Checks font compliance, spacing compliance, shadow count, and reduced-motion support on changed UI files. Opt-out via `--no-design-check`. |
| ADR-011 | `docs/architecture/02_ADRs/ADR-011-...` | Multi-flag opt-out and step insertion pattern. Governs `--no-design-check` flag alongside `--no-security` and `--no-simplify`. |

### Feature 100: project-foundation-workshop

**Components**: 3 components — Workshop Skill File (SKILL.md), Init Script Update (scripts/init.sh), Documentation Updates (getting started guides + commands.md). All file-based — markdown skill, bash script modifications, documentation edits. No application code.

**Data Flow**: Two-part sequential workshop: (1) State Detection — checks product-vision.md for `[To be refined]` markers and brands/ directory for existing identity; (2) Part 1 (Vision) — 5 interactive questions via AskUserQuestion → generates product-vision.md; (3) Part 2 (Design) — archetype browser via AskUserQuestion → token mapping using canonical table → generates brands/{project-name}/brand.md, tokens.css, anti-patterns.md. Show-before-write pattern on all file outputs. Idempotent re-runs detect existing content and offer edit/keep/replace.

**Tech Stack**: Markdown (SKILL.md skill file), AskUserQuestion tool (interactive prompts), CSS custom properties (single-layer `:root {}` block for tokens.css), Bash 3.2 (init.sh modifications). No external dependencies. Token generation via direct field mapping from archetype markdown tables with explicit name translation layer (e.g., `--color-error` → `--color-destructive`).

**Component Map**:

| Component | Location | Purpose |
|-----------|----------|---------|
| Workshop Skill | `.claude/skills/aod-foundation/SKILL.md` | Two-part guided workshop (Vision + Design Identity). Parses `--vision`/`--design` flags, detects state, runs interactive Q&A, generates brand files via canonical token mapping table. |
| Init Script Update | `scripts/init.sh` (lines ~275-300) | Reorders "Next steps" section to list `/aod.foundation` as step 1 (before stack pack activation). |
| Documentation Updates | `docs/guides/GETTING_STARTED_PATH_B.md`, `.claude/rules/commands.md` | Adds workshop mention to getting started guide and registers `/aod.foundation` in the utility commands list. |

### Feature 110: archive-test-artifacts

**Components**: 4 components — Delivery Template Extension (new "Test Evidence" section), Deliver Skill Extension (Collect Test Evidence step), Gitignore Negation Rules, Testing Documentation Update. All file-based — markdown templates, skill instructions, gitignore rules, documentation. No application code.

**Data Flow**: Sequential within `/aod.deliver` workflow: (1) Steps 1-8 execute existing retrospective flow; (2) Collect Test Evidence step auto-detects test artifacts in 4 standard locations (`.aod/test-results/`, `test-results/`, `coverage/`, root-level glob matches); (3) Developer confirms, provides custom paths, or skips; (4) Confirmed files copied to `specs/{NNN}-*/test-results/`; (5) Best-effort metric extraction (JUnit XML via xmllint, LCOV via grep/bc); (6) Generate Delivery Document step re-reads delivery template (including new "Test Evidence" section) and populates from collected data. Non-fatal guard (ADR-006) on entire step.

**Note**: Originally added as Steps 9-10. Renumbered to Steps 10-11 by Feature 113 (E2E Validation Gate inserted as Step 9). Per ADR-011, descriptive stage names used above to reduce renumbering blast radius.

**Tech Stack**: Markdown (skill instructions, templates, docs), xmllint (JUnit XML parsing, ships with macOS), grep/bc (LCOV coverage calculation, standard Unix), Git gitignore negation patterns. No external dependencies.

**Component Map**:

| Component | Location | Purpose |
|-----------|----------|---------|
| Delivery Template Extension | `.aod/templates/delivery-template.md` | New "Test Evidence" section between "Source Artifacts" and "Documentation Updates". Fields: artifact table, test summary metrics, notes. |
| Deliver Skill Extension | `.claude/skills/aod-deliver/SKILL.md` | Collect Test Evidence step (currently Step 10). Auto-detect in 4 locations, confirm/prompt/skip, copy to specs archive, extract metrics. Non-fatal per ADR-006. |
| Gitignore Negation | `.gitignore` (after line 47) | `!specs/*/test-results/` and `!specs/*/test-results/**` negation rules. Allows archived test evidence while keeping project-root `test-results/` ignored. |
| Testing Docs Update | `docs/testing/README.md` | New section documenting `specs/{NNN}-*/test-results/` convention, supported formats, size guidance, and sensitive data warnings. |

### Feature 113: wire-tester-agent-deliver

**Components**: 3 components — E2E Validation Gate Step (new Step 9 in deliver skill), Flag Parsing & Step Coordination (deliver command), Delivery Template Expansion. All file-based — markdown skill instructions, command definitions, and templates. No application code.

**Data Flow**: Sequential within `/aod.deliver` workflow: (1) Step 0 parses `--require-tests` flag alongside `--autonomous`; (2) Steps 1-8 execute existing workflow unchanged; (3) New Step 9 detects Playwright config → invokes tester agent (subagent_type: `tester`) with spec path → parses results (pass/fail/counts) → evaluates gate (soft=warn, hard=block, autonomous=proceed); (4) Step 10 (formerly 9) collects test evidence from `.aod/test-results/` (auto-detected, no modification needed); (5) Step 11 (formerly 10) generates delivery document with expanded E2E validation section.

**Tech Stack**: Markdown (skill/command instructions), Claude Code Agent SDK (tester agent invocation via Agent tool), AskUserQuestion (soft gate prompt), Subagent Return Policy (minimal response contract). No external dependencies added — Playwright is user-installed.

**Component Map**:

| Component | Location | Purpose |
|-----------|----------|---------|
| E2E Validation Gate | `.claude/skills/aod-deliver/SKILL.md` Step 9 | New step with 4 sub-steps: detect Playwright config, invoke tester agent, parse results, evaluate gate decision (soft/hard/autonomous). Non-fatal by default (ADR-006). |
| Flag Parsing Update | `.claude/commands/aod.deliver.md` Step 0 | Adds `--require-tests` flag. Updates Step 6 invocation range to include new Step 9. Updates all downstream SKILL.md step references. |
| Template Expansion | `.aod/templates/delivery-template.md` | Adds "E2E Validation Gate" subsection to Test Evidence: status, gate mode, gate result, test summary, failure details. |

### Feature 109: test-execution-regression-gate

#### Components

| Component | Location | Purpose |
|-----------|----------|---------|
| Flag Parsing | `.claude/commands/aod.build.md` Step 0e-0f | Parse `--no-tests` (opt-out) and `--require-tests` (opt-in hard gate) |
| Test Execution Sub-Step | `.claude/commands/aod.build.md` Step 4.5 | Detect test runner, execute suite, classify failures, gate wave progression |
| Test Generation Sub-Step | `.claude/commands/aod.build.md` Step 4.6 | Invoke tester agent for unit/integration tests on wave code (P1) |
| Coverage Tracking | `.claude/commands/aod.build.md` Step 4.5 | Capture coverage delta per wave when tooling available (P1) |
| Completion Report Extension | `.claude/commands/aod.build.md` Step 8 | Test execution summary in build report |
| Checkpoint Extension | `.claude/commands/aod.build.md` Step 4.5 | Test summary section in architect checkpoint reviews |
| Deliver Extension | `.claude/commands/aod.deliver.md` | Extend test evidence collection to discover build-wave artifacts |
| ADR-011 Amendment | `docs/architecture/02_ADRs/ADR-011-*.md` | Document `--require-tests` as opt-in severity modifier pattern |

#### Data Flow

```
Wave completes → Skip check (--no-tests? no code changes?) → Detect test runner
→ Execute suite (capture to failures.log) → Parse results → Load previous wave results
→ Classify (regression/new/pre-existing) → Store results.json → Gate decision
→ [P1: Generate tests → Track coverage] → Continue to checkpoint review
```

#### Tech Stack

- Prompt engineering (markdown command files)
- JSON test artifacts (results.json, coverage.json, summary.json)
- ADR-011 (multi-flag pattern), ADR-010 (minimal returns)

### Feature 108: autonomous-document-stage

#### Components

6 components extending the AOD lifecycle from 5 stages to 6:

| # | Component | File(s) | Purpose |
|---|-----------|---------|---------|
| 1 | Autonomous Flag | `.claude/commands/aod.document.md` | `--autonomous` flag suppresses interactive prompts |
| 2 | State Machine Extension | `.claude/skills/aod-run/SKILL.md` | Add document stage to core loop, skill mapping, transitions |
| 3 | Stage Map Display | `.claude/skills/aod-run/SKILL.md` | Extend stage map from 5 to 6 positions |
| 4 | GitHub Label Integration | `github-lifecycle.sh`, `backlog-regenerate.sh`, SKILL.md | Add `stage:document` label, update mappings |
| 5 | State Validation | `run-state.sh`, `entry-modes.md` | Validate `document` as valid stage, extend initial state JSON |
| 6 | Lifecycle Complete | `error-recovery.md` | Check 6 stages for completion, update display |

#### Data Flow

```
Deliver completes → State written to run-state.json → GitHub label: stage:document
→ State: document.status = "in_progress" → Invoke aod.document --autonomous
→ Creates {NNN}-document-stage branch → Auto-accept all changes
→ PR squash-merge → State: document.status = "completed"
→ GitHub label: stage:done → Lifecycle Complete (6/6)
```

<!-- pr_per_cycle:single -->
#### Data flow (single mode)

With `pr_per_cycle: single`, Deliver does not hand off to a separate document branch. Document runs on the feature branch, and closeout (`pr-closeout.sh`) sets `stage:done` and merges the one PR. Lifecycle Complete follows only a confirmed merge. Split mode is unchanged. See [docs/guides/PR_PER_CYCLE.md](../../guides/PR_PER_CYCLE.md).
<!-- /pr_per_cycle:single -->

#### Tech Stack

- Markdown (skill/command files), Bash 3.2 (shell scripts), JSON/jq (state management)
- GitHub CLI (`gh`) for label management (non-blocking, graceful degradation)

---

### Feature 121: GitHub Issues Board Sync Fix

#### Components

1. **Skill Instruction Hardening** — `.claude/skills/aod-discover/SKILL.md`: Top-level "Critical Constraints" section prohibiting direct `gh issue create`, with checklist promotion
2. **Board Reconciliation Integration** — `.aod/scripts/bash/backlog-regenerate.sh`: Single `aod_gh_reconcile_board()` call after BACKLOG.md write, guarded by `aod_gh_check_board`
3. **Lifecycle Script Audit** — Read-only verification that `create-issue.sh`, `aod_gh_create_issue()`, and `aod_gh_update_stage()` all include board sync calls (confirmed: no gaps)

#### Data Flow

```
Agent runs /aod.discover
  ├─ [Fix 1] SKILL.md constraint → forces agent to use create-issue.sh
  │   └─ create-issue.sh → aod_gh_create_issue() → aod_gh_add_to_board()
  └─ [If agent bypasses constraint]
      └─ gh issue create directly → issue NOT on board
          └─ [Fix 2] backlog-regenerate.sh → aod_gh_reconcile_board()
              └─ Detects orphan → aod_gh_move_on_board() → board synced
```

#### Tech Stack

- Bash 3.2 (shell scripts), Markdown (SKILL.md), GitHub CLI (`gh`) for Projects v2 API
- Defense-in-depth: prevention (skill constraint) + detection & repair (reconciliation)

### Feature 124: deliver-retro-empty-bodies

#### Components

2 components — Command Definition Fix and Source-of-Truth Reference. Single-file markdown edit. No application code, no script changes.

| Component | Location | Purpose |
|-----------|----------|---------|
| Command Definition Fix | `.claude/commands/aod.deliver.md` line 128 | Add missing `--body "$BODY"` parameter with inline structured template to `create-issue.sh` invocation for retro ideas |
| Source-of-Truth Reference | `.claude/commands/aod.deliver.md` | Comment referencing SKILL.md as canonical source for body template (prevents drift per KB Entry 9) |

#### Data Flow

```
User runs /aod.deliver
  └─> Step 6.3: Feedback Loop
       └─> Agent reads command definition (aod.deliver.md)
            └─> Constructs $BODY from inline template
                 └─> Calls: create-issue.sh --title "..." --body "$BODY" --stage discover --type retro
                      └─> create-issue.sh passes to aod_gh_create_issue()
                           └─> gh issue create --title "..." --body "$BODY" --label "stage:discover" --label "type:retro"
                                └─> GitHub Issue created with populated body
```

#### Tech Stack

| Layer | Technology | Purpose |
|-------|-----------|---------|
| Command Definition | Markdown | Agent instruction file (`.claude/commands/`) |
| Issue Creation | Bash + gh CLI | `create-issue.sh` → `github-lifecycle.sh` |
| Target | GitHub Issues API | Issue body content |

No new technologies introduced.

---

### Feature 129: Downstream Template Update Mechanism

**Components**: 8 components spanning a new adopter-facing CLI (`/aod.update`, `make update`), 5 shared bash libraries (`template-*.sh`), a line-delimited file-ownership manifest (`.aod/template-manifest.txt`), version pin + personalization env (`.aod/aod-kit-version`, `.aod/personalization.env`), hardcoded user-owned guard list (FR-007, embedded in `scripts/update.sh`), and the upstream template's first CI workflow (`.github/workflows/manifest-coverage.yml`). All file-based — markdown commands, bash scripts, YAML workflow, line-delimited manifest. No application code.

**Data Flow**: Nine-phase atomic transaction within `scripts/update.sh`: (1) Preflight acquires `.aod/update.lock` via PID+nonce+timestamp PRIMARY on macOS (flock opportunistic on Linux) and verifies same-filesystem staging via device number (`stat -f %d` BSD / `-c %d` GNU — NOT `%T` which is filesystem type name); (2) Fetch upstream via HTTPS `git clone --depth=1` into `.aod/update-tmp/<uuid>/upstream/`; (3) Fetch fresh manifest + SHA-256 hash; flag `user → owned` transitions against recorded `manifest_sha256`; (4) Plan operations by resolving precedence (`ignore > user-owned guard > user > scaffold > merge > personalized > owned`); (5) Validate (path traversal, symlinks, guard list); (6) Stage processed files with placeholder re-substitution (bash `${str//pattern/replacement}` for `personalized` category — NOT `sed`); (7) Render grouped preview; confirm or `--yes`; (8) Atomic `mv` loop for staged files; version file `mv` LAST as transaction commit; (9) Cleanup staging on success, preserve on failure for inspection.

**Tech Stack**: Bash 3.2 (all scripts verified — no `declare -A`, no `readarray`, no `globstar`; CI runs in `bash:3.2` Docker container to catch regressions), POSIX utilities (`mv`, `stat`, `find`, `mktemp`), Git ≥ 2.30 (HTTPS fetch, tag resolution, SHA computation), GitHub Actions (upstream template's first workflow; `actions/checkout` SHA-pinned, `permissions: contents: read`, concurrency cancel-in-progress), Markdown (command files, docs). Applies ADR-001 (atomic state persistence) at transaction granularity.

**Component Map**:

| Component | Location | Purpose |
|-----------|----------|---------|
| `/aod.update` CLI | `scripts/update.sh`, `.claude/commands/aod.update.md`, `Makefile` `update` target | Adopter-facing entry point. 9-phase atomic transaction: preflight → fetch → manifest load → plan → validate → stage → preview → apply → cleanup. Supports `--dry-run`, `--yes`, `--json`, `--edge`, `--force-retag`, `--upstream-url=<url>`. |
| Template Helpers — Manifest | `.aod/scripts/bash/template-manifest.sh` | Line-delimited parser + category lookup + glob match + precedence resolution (`while read` + `case`). |
| Template Helpers — Validate | `.aod/scripts/bash/template-validate.sh` | Path sanitization (`..`, `~`, absolute reject), symlink rejection, residual placeholder scan. |
| Template Helpers — JSON | `.aod/scripts/bash/template-json.sh` | JSON output helpers, `schema_version: 1.0`. |
| Template Helpers — Git | `.aod/scripts/bash/template-git.sh` | HTTPS upstream fetch (standalone `git clone --depth=1` into temp), diff computation, retag detection, fs-device helper (`aod_template_fs_device`). |
| Template Helpers — Substitute | `.aod/scripts/bash/template-substitute.sh` | 12-placeholder canonical list (single source of truth, refactored from `init.sh:117-161`) + bash `${str//pattern/replacement}` literal-replace + `.aod/personalization.env` loader. |
| File-Ownership Manifest | `.aod/template-manifest.txt` | Line-delimited (NOT YAML — bash 3.2 compatibility). Format: `<category>|<path-or-glob>`. Categories: `owned`, `personalized`, `user`, `scaffold`, `merge`, `ignore`. Fetched fresh each run (FR-013); SHA-256 hash recorded for drift detection. |
| Version Pin | `.aod/aod-kit-version` | KV format (bash-sourceable). 5 fields: `version`, `sha`, `updated_at`, `upstream_url`, `manifest_sha256`. Written atomically as LAST step of transaction (ADR-001 pattern at transaction scale). |
| Personalization Env | `.aod/personalization.env` | KV format. Created by `init.sh`, read by `/aod.update`. 12 canonical placeholders. `RATIFICATION_DATE` + `CURRENT_DATE` are init-only snapshots (never recomputed). Values with newlines or `|` rejected at load. |
| Hardcoded Guard List (FR-007) | Embedded `readonly USER_OWNED_GUARD` array in `scripts/update.sh` (NOT a shared lib — tamper resistance) | Anchored-to-root globs: `docs/product/**`, `docs/architecture/**`, `brands/**`, `.aod/memory/**`, `specs/**`, `roadmap.md`, `okrs.md`, `CHANGELOG.md`. Overrides manifest. Two-layer check (plan + validate). |
| CI Workflow | `.github/workflows/manifest-coverage.yml` + `scripts/check-manifest-coverage.sh` | The upstream template's first CI workflow. Validator runs in `bash:3.2` Docker container to catch bash-4+ regressions (ubuntu-latest ships bash 5.x). `actions/checkout` SHA-pinned, explicit `permissions: contents: read`, concurrency group with `cancel-in-progress`. Pre-commit hook variant documented in CONTRIBUTING.md. |

**Key architectural decisions**:
- **Line-delimited manifest over YAML**: bash 3.2 compatibility; avoids `yq` dependency.
- **Same-filesystem pre-flight via device number**: `stat -f %d` (BSD) / `stat -c %d` (GNU). **NOT `%T`** (returns filesystem type name, false-passes two distinct APFS volumes or NFS mounts).
- **PID+nonce+timestamp PRIMARY on macOS** (not fallback): `flock(1)` is not shipped on macOS by default. `flock` is used opportunistically as a fast-path when available.
- **Bash parameter expansion for substitution** (not `sed`): `sed` interprets `&` and `\1` in RHS even with non-default delimiters; bash `${str//pattern/replacement}` is truly literal.
- **Three independent supply-chain defenses**: commit SHA pinning, retag detection, manifest SHA-256 tracking.
- **Two-layer guard enforcement**: hardcoded array in `scripts/update.sh` + `template-validate.sh::assert_safe_path` check. Both must pass.

See [downstream-update-architecture.md](downstream-update-architecture.md) for topology diagrams and the full atomicity contract.

### Feature 128: directory-based-extraction-manifest

**Components**: Four cleanly-decoupled components built in parallel after Component A's interface locks:
- **Component A (Manifest Engine, `scripts/extract.sh`)** — replaces `MANIFEST_FILES` with `MANIFEST_DIRS` + `MANIFEST_ROOT_FILES`; externalizes content-reset heredocs to `scripts/reset-templates/`; adds new Step 5 post-copy defense gate (residual-placeholder + deny-list scans on sync AND non-sync paths). Owns FR-001/002/006-013, FR-030.
- **Component B (Coverage Validator + CI)** — new `scripts/check-extract-coverage.sh` validator + `scripts/extract-classification.txt` snapshot + `.github/workflows/extract-coverage.yml` (1:1 mirror of `manifest-coverage.yml`) + `make extract-check`/`make extract-classify` targets. Owns FR-014-018, FR-011 Layer (d).
- **Component C (Sync-Upstream Flags)** — adds `--yes`, `--dry-run`, `--strategy={main,branch,manual}` to `.claude/commands/aod.sync-upstream.md`; preserves no-flags interactive default; dirty-tree abort regardless of `--yes` (PM Decision Q2). Owns FR-019-026, FR-032-035.
- **Component D (Docs + BATS Test Suite)** — `docs/guides/PLSK_MAINTAINER_GUIDE.md` migration section; 12 BATS scenarios across `tests/unit/extract-*.bats` and `tests/integration/extract-end-to-end.bats`. Owns FR-027-029, FR-031.

**Data Flow**: Five-step extraction pipeline gated by new Step 5 defense check. Step 0 (preflight + alphabetical lint) → Step 1 (directory copy) → Step 1b (`.extractignore` overlay, Layer 1) → Step 2 (root files copy) → Step 3 (`.gitkeep` seeding) → Step 4 (content-reset, sync-only, fail-loud on missing template = Layer 5) → **Step 5 (residual-placeholder + deny-list scans on sync AND non-sync = Layers 2+3)** → Step 6 (mirror-delete, sync-only) → Step 7 (summary). Independent CI flow (Layer 4): `bash:3.2` Docker runs `check-extract-coverage.sh` → diffs live classification against committed snapshot → blocks PR if diverged. Sync-upstream wrapper flow: `--dry-run` short-circuits to preview-only; `--yes` skips Step 3 confirmation; `--strategy=` skips Step 6 prompt; dirty-tree pre-flight aborts unconditionally.

**Tech Stack**: Bash 3.2 (macOS `/bin/bash` parity, KB Entry 6 binding); GitHub Actions YAML; Markdown for maintainer docs. CI runs in `bash:3.2` Docker for OS parity. BATS 1.x for test framework. **Reusable libraries — zero modification**: `aod_template_scan_residual_placeholders` (Layer 2), `aod_template_glob_match` (validator glob engine), `aod_template_assert_safe_path` (template-path validation), `aod_template_assert_no_symlink` (symlink edge case). **Out of stack**: no new shell library, no YAML/JSON for `.extractignore` (PM Q4), no `--json` mode on sync-upstream (PM Q6).

**Architecture Decisions**:
- **Bundled binary acceptance for 5-layer defense (FR-011)**: any one layer absent → bundle unsatisfied. Architect's strongest recommendation, preserved verbatim from PRD.
- **Stricter forward globs over `!`-negation in `.extractignore`**: `0[1-9][0-9]-*.md` + `[1-9][0-9][0-9]-*.md` patterns exclude numbered PRDs while preserving `000-example`. Avoids extending the bash 3.2 glob engine. PM Decision Q4 — defer negation to v2.
- **Externalized content-reset templates as Layer 5**: missing template → fail-loud exit 1 within 1 second (SC-010), no destination written. Adding a new reset target is a 2-line maintainer change (one template file + one registry entry).
- **CI workflow 1:1 mirror of `manifest-coverage.yml`**: action SHA pinning (`actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683`), `permissions: contents: read`, `concurrency: cancel-in-progress: true`, push+PR-to-main triggers, `bash:3.2` Docker step. New workflow naming pinned in tasks.md (architect concern §6.2).
- **Compiler-diagnostic error format `<file>:<line>: <message>`** across all defense-layer failures (FR-013) — enables GitHub Actions annotator auto-parsing.

See plan.md (`specs/128-directory-based-extraction-manifest/plan.md`) and contracts (`specs/128-directory-based-extraction-manifest/contracts/`) for full schemas, CLI surface, and acceptance scenarios.

### Feature 130: Stack Pack Test Contract

**Delivered**: 2026-04-21 (PR #141)

**Components**: 7 components replacing filesystem-based E2E runner detection in `/aod.deliver` Step 9 with a declarative contract embedded in every stack pack's `STACK.md`, enforced by a bash-3.2 lint with a stable exit-code taxonomy, and protected at PR time by a new CI workflow. All file-based — markdown skill/agent edits, bash script, YAML workflow, fenced YAML in STACK.md files. No application code.

| # | Component | File(s) | Purpose |
|---|-----------|---------|---------|
| 1 | Lint Tool | `.aod/scripts/bash/stack-contract-lint.sh` | Bash-3.2 fenced-YAML parser + schema validator. Single-file + `--all` modes. Stable exit codes 0/1/2/3/4/5. Stderr in `[aod-stack-contract] <file>:<line>: <SEVERITY>: <message>` format. Inline `CONTENT_PACKS=()` allowlist. |
| 2 | STACK.md Contract Block | `stacks/*/STACK.md` Section 7 | Fenced YAML between `<!-- BEGIN/END: aod-test-contract -->` sentinels. 3-key schema: `test_command` (required) + XOR(`e2e_command`, `e2e_opt_out`). Metacharacter warnings nudge authors toward wrapper scripts. |
| 3 | Deliver Step 9 Rewrite | `.claude/skills/aod-deliver/SKILL.md` Steps 9a/9b/11c | Step 9a reads `.aod/stack-active.json` → lint active pack's STACK.md → branch on exit code. Step 9b parameterizes tester prompt with `${E2E_COMMAND}`. Step 11c surfaces `skip_reason` in E2E Gate table. `e2e_validation.command` populated only on pass/fail. |
| 4 | Tester Agent Parameterization | `.claude/agents/tester.md` lines 17, 65, 134 | `playwright-automation` → `e2e-automation` in expertise array; body examples generalized to "declared E2E runner from active pack's STACK.md contract." Pre-rename grep check mandated to catch downstream skill-matching heuristics. |
| 5 | CI Workflow | `.github/workflows/stack-contract.yml` | Runs `stack-contract-lint.sh --all` in `bash:3.2` Alpine Docker. Mirrors `manifest-coverage.yml` shell (SHA-pinned checkout, read-only permissions, cancel-in-progress). Path filters: `stacks/**/STACK.md`, lint script, workflow file. Fetch-depth 1. |
| 6 | Migration Doc | `docs/stacks/TEST_COMMAND_CONTRACT.md` | Pack-author reference: schema, examples, error codes, wrapper-script pattern, nested-comment pathological case callout. |
| 7 | Day-1 Pack Rollout | `stacks/nextjs-supabase`, `stacks/swiftui-cloudkit`, `stacks/fastapi-react`, `stacks/fastapi-react-local`, `stacks/knowledge-system` | nextjs-supabase declares `e2e_command`; the two fastapi variants and swiftui-cloudkit declare `e2e_opt_out` with tracking issues (#138/#140); knowledge-system is allowlisted as content-only. Per-pack tester supplements under tight line caps (FR-021..FR-024). |

**Data Flow**:

```
Author time (local):
  Edit stacks/<pack>/STACK.md Section 7 between sentinels
   └─ Local: bash stack-contract-lint.sh stacks/<pack>/STACK.md → exit 0/1/2/3/4/5
       └─ Pre-commit pass → git commit

PR time (CI):
  PR opened → .github/workflows/stack-contract.yml triggered (path filter match)
   └─ bash:3.2 Docker → stack-contract-lint.sh --all
       └─ Iterate stacks/*/STACK.md (skip CONTENT_PACKS entries)
           └─ Per-pack diagnostics to stderr; exit = min(per-pack codes)
               └─ PR check passes if exit 0; fails with annotated diff otherwise

Delivery time (adopter):
  /aod.deliver Step 9a
   └─ Read .aod/stack-active.json → resolve active pack
       └─ stack-contract-lint.sh stacks/<pack>/STACK.md → parse exit code
           ├─ 0 → Step 9b: tester agent with ${E2E_COMMAND} parameter
           │      └─ tester returns .aod/results/tester.md
           │          └─ e2e_validation.{status, command, total, passed, ...}
           ├─ 1/2/3/4/5 → error branch → e2e_validation.status = "error", error = <stderr>
           │              (Feature 142 removed the former grace-period fallback — Issue #142;
           │               exit 5 now routes through the same error branch as exits 1–4)
           └─ file absent OR malformed → skip contract check (non-stack-pack project)
      └─ Step 11c: render skip_reason / error in E2E Validation Gate table

Distribution:
  Kit → adopter via PRD 129 template-manifest (scripts/sync-upstream.sh → /aod.update)
   └─ Contract files carried: stacks/*/STACK.md, lint script, migration doc, CI workflow
```

> **Note (Feature 142, Issue #142)**: The grace-period branch shown above for exit 5 was removed by Feature 142. In the original Feature 130 shipping release, exit 5 (missing contract block) routed to `e2e_validation.status = "skipped"` with `skip_reason = "no_contract_declared — migrate before next release"` as a one-release backward-compatibility grace period. Exit 5 now routes through the same error branch as exits 1–4, producing `e2e_validation.status = "error"` with the lint stderr diagnostic. This honors the Feature 130 Plan Decision 1 commitment that the grace-period fallback would be removed in the release following PR #141.

**Tech Stack**:

| Layer | Choice | Rationale |
|---|---|---|
| Shell | Bash 3.2 (macOS `/bin/bash`) | KB Entry 6 binding; no runtime deps |
| Parsers | POSIX `awk`, `grep`, `sed` | Ubiquitous; bash-3.2 compatible; zero install cost |
| Contract format | Markdown + fenced YAML in HTML sentinels | Human-editable; sentinels survive prettifier reflow |
| CI | GitHub Actions + `bash:3.2` Docker | Mirrors manifest-coverage.yml; enforces bash-3.2 parity |
| Distribution | PRD 129 template-manifest | Existing adopter-update channel — no new path |
| Backward compat | One-release grace period (FR-031) — *historical, removed by Feature 142 (Issue #142)* | Satisfied Constitution Principle III without indefinite dead code; grace period has since been removed per its one-release commitment |

**Key Architectural Decisions** (from plan.md):

- **Contract surface in STACK.md, not separate file**: Authors already edit STACK.md; co-locating machine-readable contract with human-readable prose prevents drift.
- **HTML sentinel comments as parser anchors**: Markdown prettifiers reflow fenced blocks aggressively but almost never touch HTML comments. `awk` range match on sentinels is reflow-proof.
- **Exit-code taxonomy over structured JSON**: Bash 3.2 cannot emit JSON without `jq`; stderr + exit code matches `manifest-coverage.yml` precedent and GitHub Actions annotator format; no new dependencies.
- **XOR e2e_command / e2e_opt_out**: Makes "no E2E" a first-class state distinguishable from "forgot to declare." Opt-out reason is auditable; `#NNN` warning nudges authors toward tracked issues.
- **Unconditional prose-level grace-period branching** *(historical, removed by Feature 142 — Issue #142)*: No runtime feature flag was used; removal was a trivial one-line diff in a spin-out PR. Kept Step 9a bash-clean. The grace-period branch was removed in the release following PR #141 per its one-release commitment.
- **CI reuses manifest-coverage.yml shell**: Established `bash:3.2` Docker pattern from Feature 129 — SHA-pinned checkout, read-only permissions, concurrency cancel-in-progress, fetch-depth 1.
- **`e2e_validation.command` populated only on pass/fail** (plan Decision 4, option (a)): Payload semantically means "what we ran and got results for" — never "what we would have run." Absent on skipped/error.
- **Content-pack allowlist inline array, not external file**: Day-1 has one entry (`knowledge-system`). If allowlist grows to 3+ entries, future PRD may extract to `.contract-ignore`.
- **Tester agent renamed `playwright-automation` → `e2e-automation`**: Runner-agnostic identifier. Pre-rename repo-wide grep catches downstream skill-matching dependencies.

**Constitutional alignment**:
- **Principle II (API-First)**: The 3-key schema + exit-code taxonomy + stderr format + `e2e_validation.*` payload is a versioned API surface between pack authors and `/aod.deliver`. Codes stable forever; schema extensions additive-only.
- **Principle III (Backward Compatibility, NON-NEGOTIABLE)**: Grace period (FR-031) prevented immediate adopter breakage at Feature 130 ship time. Exit-5 semantic flip was completed by Feature 142 (Issue #142) in the release following PR #141, per the original one-release commitment.
- **Principle VI (Testing Excellence)**: Unit tests on 8 fixtures, 6-scenario manual integration checklist (DoD-cited), contract-snapshot `all-packs-declare` regression guard.
- **Principle VIII (Observability)**: Errors emit `file:line:` format for GitHub Actions annotator; `delivery.md` logs declared command OR opt-out reason OR error (FR-012/13/14).

See [ADR-012](../02_ADRs/ADR-012-stack-pack-test-contract.md) for the decision record, [plan.md](../../../specs/130-e2e-hard-gate/plan.md) for architectural ledger, [contracts/stack-contract-lint.md](../../../specs/130-e2e-hard-gate/contracts/stack-contract-lint.md) for binary CLI contract, and [data-model.md](../../../specs/130-e2e-hard-gate/data-model.md) for schema details.

---

### Feature 138: playwright-e2e-fastapi-stack-packs

**Delivered**: 2026-04-22 (PR #146, merge commit `7569dc5`)

**Source**: [specs/138-playwright-e2e-fastapi-stack-packs/plan.md](../../../specs/138-playwright-e2e-fastapi-stack-packs/plan.md) (approved 2026-04-21, PM + Architect APPROVED_WITH_CONCERNS; all concerns addressed at build time — see `specs/138-playwright-e2e-fastapi-stack-packs/t012-t019-verification-status.md`).

**Feature summary**: Ship Playwright E2E scaffolds to both `fastapi-react` and `fastapi-react-local` stack packs, using Playwright's built-in `webServer` config to manage backend + frontend subprocess lifecycle. Flip both packs' `STACK.md` declarations from `e2e_opt_out` → `e2e_command: "npm --prefix frontend run test:e2e"`. Smoke test is health-check-only (matched to scaffold's minimal surface); adopter template at `_templates/auth-crud.template.ts` shows the canonical growth shape.

**Trigger E correction (post-plan)**: The plan originally declared `npx --prefix frontend playwright test` as the `e2e_command`. Runtime verification surfaced a silent cwd bug — `npx --prefix` changes the binary resolution directory but does NOT change the working directory where Playwright loads `playwright.config.ts`, causing the runner to miss the config. Corrected to `npm --prefix frontend run test:e2e` (scripted npm command preserves package-relative cwd). Applied to both packs' `STACK.md` contract blocks. See Wave 3 commit `83458b3` for the flip.

#### Components

| Component | Location | Purpose |
|---|---|---|
| Playwright config | `scaffold/frontend/playwright.config.ts` (both packs) | `webServer` array (backend + frontend), retries/workers/trace, testIgnore, redaction hook |
| Smoke spec | `scaffold/frontend/e2e/smoke.spec.ts` (both packs) | Health-check-only smoke — page loads + backend `/health` reachable |
| Adopter template | `scaffold/frontend/e2e/_templates/auth-crud.template.ts` (both packs) | Copy-ready auth + CRUD shape for adopter growth |
| Shared fixtures | `scaffold/frontend/e2e/fixtures.ts` (both packs; Postgres guards vs SQLite ephemeral differ per pack) | Redaction hook + DB isolation preconditions |
| Env sample (Postgres only) | `scaffold/frontend/.env.test.example` (fastapi-react only) | Documents `TEST_DATABASE_URL` + test ports |
| Frontend package.json | `scaffold/frontend/package.json` (both packs) | `@playwright/test@^1.58` devDep + `test:e2e` script |
| Tester supplement | `stacks/<pack>/agents/tester.md` (both packs) | E2E Conventions section replacing #130's opt-out paragraph (≤ +25 lines net) |
| STACK.md contract block | `stacks/<pack>/STACK.md` (both packs) | `e2e_command: "npm --prefix frontend run test:e2e"` (post-Trigger-E correction; see note above) |
| Pre-flight lint check | `bash .aod/scripts/bash/stack-contract-lint.sh` (existing, from #130) | Defensive confirmation tool works before flipping declaration |

#### Data Flow

**Adopter-time flow** (`npm --prefix frontend run test:e2e`):

1. npm resolves the `test:e2e` script from `frontend/package.json`, which invokes the Playwright CLI with cwd=`frontend/`. `@playwright/test@^1.58` is in devDeps.
2. Playwright CLI reads `playwright.config.ts`.
3. Playwright spawns backend subprocess: `bash -c "alembic upgrade head && uvicorn app.main:app --host 127.0.0.1 --port <BACKEND_TEST_PORT>"` with test DB env (`TEST_DATABASE_URL` for Postgres, ephemeral SQLite file for local).
4. Playwright spawns frontend subprocess: `npm run dev -- --host 127.0.0.1 --port <FRONTEND_TEST_PORT>`.
5. Playwright polls each `webServer.url` (backend: `/health` → 200; frontend: `/` → 2xx/3xx/400-403) within timeouts (120s backend, 60s frontend).
6. Smoke spec runs: navigate to frontend, assert bootstrap, `page.request.get(/health)` → assert HTTP 200.
7. Teardown: Playwright kills both subprocesses; SQLite temp file deleted for local pack.
8. Exit 0 with one passing test.

**Delivery-time flow** (`/aod.deliver` post-#139 hard-gate):

1. `/aod.deliver` Step 9a reads `stacks/<pack>/STACK.md` `aod-test-contract` block.
2. Parses `e2e_command: "npm --prefix frontend run test:e2e"`.
3. Substitutes into tester agent prompt via `${E2E_COMMAND}`.
4. Tester invokes the command from scaffolded project root.
5. Playwright executes the adopter-time flow (steps 1-8).
6. Exit code + stdout/stderr captured in `e2e_validation` record.
7. Hard gate (post-#139) fails delivery if exit ≠ 0.

**CI-time flow** (lint on the stack pack itself):

1. CI workflow invokes `bash .aod/scripts/bash/stack-contract-lint.sh stacks/fastapi-react/STACK.md`.
2. Lint parses contract block; validates `test_command` present, `e2e_command` XOR `e2e_opt_out`, no metachars (WARN-only).
3. Post-merge: both FastAPI packs pass exit 0, zero WARN.

#### Tech Stack

| Technology | Version | Purpose |
|---|---|---|
| TypeScript | 5.5+ | Playwright spec language |
| @playwright/test | ^1.58 | Test runner + browser automation (matches tiangolo template pin) |
| Chromium | bundled with Playwright | Browser under test (no Firefox/WebKit) |
| Python | 3.11+ | Backend runtime (existing scaffolds) |
| FastAPI | 0.115+ | App under test (existing scaffolds) |
| uvicorn | existing | Subprocess boot target |
| alembic | existing | DB migrations, pre-boot step |
| asyncpg (fastapi-react) | existing | Postgres driver |
| aiosqlite (fastapi-react-local) | existing | SQLite driver |
| Bash | 3.2+ | `stack-contract-lint.sh` (macOS compatibility) |

**Constitutional alignment**:
- **Principle III (Backward Compatibility)**: Adopters opt in via `/aod.update` or `/aod.stack scaffold`; no retroactive mods.
- **Principle IV (Concurrency & Data Integrity)**: `workers: 1` + DB isolation guards (TEST_DATABASE_URL naming-prefix + ephemeral SQLite) prevent test-to-dev contamination.
- **Principle V (Privacy & Data Isolation)**: Playwright trace redaction hook strips `Authorization` and `Cookie` from captured traces.
- **Principle VI (Testing Excellence)**: This feature IS the E2E coverage layer for two stack packs; health-check smoke is honest v1.
- **Principle VII (Definition of Done)**: FR-014 verification is the "Tested" step — both packs scaffold + install + smoke-run before declaration flip.

**webServer pattern notes** (delivered state):
- Backend `webServer` entry: `bash -c "alembic upgrade head && uvicorn app.main:app --host 127.0.0.1 --port <BACKEND_TEST_PORT>"` — migration runs inline before boot.
- Frontend `webServer` entry: `npm run dev -- --host 127.0.0.1 --port <FRONTEND_TEST_PORT>`.
- Config flags: `retries: 2`, `workers: 1`, `trace: 'on-first-retry'`, `testIgnore: /\.template\.ts$/` (excludes adopter template from runner).
- Postgres pack (`fastapi-react`) DB isolation: dual guard — `TEST_DATABASE_URL` naming-prefix (must contain `test_` or `_test`) + equality guard vs `DATABASE_URL`. `SECRET_KEY` propagated via webServer env injection with test-only default.
- SQLite pack (`fastapi-react-local`) DB isolation: per-run ephemeral `/tmp/e2e-<uuid>.db` + `globalTeardown` cleanup.
- Bi-directional trace redaction: `page.route()` with `route.fetch` + `route.fulfill` strips `Authorization` / `Cookie` on requests and `Set-Cookie` on responses.

See [PRD 138](../../product/02_PRD/138-playwright-e2e-fastapi-stack-packs-2026-04-21.md) for product context, [plan.md](../../../specs/138-playwright-e2e-fastapi-stack-packs/plan.md) for full architectural ledger, and [contracts/](../../../specs/138-playwright-e2e-fastapi-stack-packs/contracts/) for fixture/config/smoke contracts.


### Feature 139: Delivery Means Verified, Not Documented

Flip `/aod.deliver` from documentation-first to verification-first. Hard-gate default (soft-gate warn removed), autonomous mode no longer overrides, AC-coverage pre-gate with strict Given/When/Then parser, bounded auto-fix loop with deterministic scope guard and heal-PR escalation, concurrency + crash-recovery (lockfile + sentinel), orchestrator halt signal via three channels, append-only JSONL audit log for opt-outs, stack-pack `test_paths` contract extension.

#### Components

- **Modified**: `.claude/skills/aod-deliver/SKILL.md` (integration point — Steps 0 / 0.5 / 9a.5 / 9c.5 / 9d / 9e / 11); `.claude/agents/tester.md` (`mode: heal`); `.aod/templates/delivery-template.md` (three-section rewrite); `.aod/templates/spec-template.md` (AC format rule); `.aod/scripts/bash/stack-contract-lint.sh` (accept `test_paths`); `stacks/{nextjs-supabase,fastapi-react,fastapi-react-local}/STACK.md` (day-1 `test_paths`).
- **New bash libraries** (7, sourced by SKILL.md): `deliver-lock.sh`, `deliver-flag-parse.sh`, `ac-coverage-parse.sh`, `scope-guard.sh`, `heal-pr.sh`, `halt-signal.sh`, `audit-log.sh`.
- **New state/config**: `.aod/config.json` (schema v1, `deliver.heal_attempts` + `deliver.heal_max_timeout_multiplier`); `.aod/audit/deliver-opt-outs.jsonl` (append-only JSONL); `.aod/state/deliver-{NNN}.halt.json` (halt record); `.aod/state/deliver-{NNN}.state.json` (crash sentinel); `.aod/locks/deliver-{NNN}.lock` (advisory lock).
- **New docs**: `docs/architecture/02_ADRs/ADR-013-delivery-verification-first.md`, `docs/guides/AC_COVERAGE_MIGRATION.md`, `docs/guides/DELIVERY_HARD_GATE_MIGRATION.md`.
- **New tests** (5 per FR-010): `tests/unit/{deliver-flags,ac-coverage-gate,scope-guard}.test.sh`, `tests/integration/{heal-pr-escalation,auto-fix-loop}.test.sh`.

#### Data Flow

Unified gate decision path (interactive + autonomous):

```
/aod.deliver [--no-tests=<reason> | --require-tests (deprecated)]
  → Step 0: Flag parse (deliver-flag-parse.sh)
  → Step 0.5: Acquire lock (deliver-lock.sh) — exit 11 concurrent / exit 12 abandoned
  → Step 9a: Read stack-pack contract (e2e_command + test_paths)
  → Step 9a.5: AC-Coverage (ac-coverage-parse.sh) — strict Given/When/Then parse
  → Step 9b: Tester generates scenarios (tagged @US-NN-AC-N)
  → Step 9c: Run e2e_command
      pass  → Step 10
      fail  → Step 9c.5 Auto-Fix Loop (if heal_attempts > 0)
  → Step 9c.5: For N in 1..heal_attempts:
      tester (mode: heal) → proposed diff
      scope-guard.sh → allowed | rejected+reason
      allowed → apply + commit "e2e-heal(attempt N/M)" + re-run
      rejected OR exhausted → heal-pr.sh
  → Step 9d: Gate decision (unified — no autonomous override)
  → Step 9e: Halt signal if autonomous (halt-signal.sh)
      stdout  "Halted — heal-PR {URL} requires human review"
      file    .aod/state/deliver-{NNN}.halt.json (JSON-Schema draft-07)
      exit    10 (halted for review)
  → Step 10: Render delivery.md (3-section template: Test Scenarios / Execution Evidence / Manual Validation)
  → Step 11: Release lock + remove sentinel
```

Exit-code taxonomy (additive to PRD 130's 0-5): **0** success / **1** runtime error / **10** halted for review / **11** concurrent run / **12** abandoned heal (sentinel present on entry).

Three-channel halt protocol (FR-011): orchestrators can branch on any of stdout line, halt record at `.aod/state/deliver-{NNN}.halt.json`, or exit code 10.

#### Tech Stack

- **bash 3.2+** (macOS GPLv3 constraint, KB Entry 6): no `declare -A`, `readarray`, `yq`, `|&`, `${var^^}`, `${var,,}`.
- **jq** (PRD 130 baseline): compact JSON construction (`jq -c -n`) + parse with graceful defaults (`|| echo DEFAULT` per ADR-006).
- **gh** (GitHub CLI): heal-PR creation, idempotency lookup via `--label e2e-heal --json number,url,body` + local grep (not `--search` — unreliable HTML-comment tokenization).
- **POSIX awk/grep/sed**: scope-guard diff parsing, YAML block extraction (no `yq`), spec.md AC extraction.
- **git**: commit-per-attempt, heal-branch creation, rename/atomicity via write-to-tmp + `mv`.
- **markdown + Mermaid**: delivery-template.md, ADR-013.

No new runtime dependencies beyond PRD 130 baseline.

**Security invariants**: (1) No AOD skill may invoke `gh pr merge` on any PR labeled `e2e-heal` — grep-enforced. (2) Scope-guard authorization path is deterministic (5 static rules + diff file-path check); no LLM judgment. (3) Opt-out reasons bounded 10-500 chars for line-atomic JSONL appends.

See [PRD 139](../../product/02_PRD/139-delivery-verified-not-documented-2026-04-22.md) for product context, [plan.md](../../../specs/139-delivery-verified-not-documented/plan.md) for full architectural ledger, [contracts/](../../../specs/139-delivery-verified-not-documented/contracts/) for config/halt-record/audit-log/heal-PR-body/scope-guard/test_paths schemas.

---

### Feature 132: Fix `scripts/update.sh` Silent Exit 5 on Uncategorized Files

**Status**: Delivered (PR #152, merged 2026-04-23 at commit `47d89567` to `main`)

**Source**: [PRD 132](../../product/02_PRD/132-fix-update-sh-silent-exit-2026-04-23.md) (Rev 1.1, Approved) → [plan.md](../../../specs/132-fix-scripts-update/plan.md) (PM + Architect approved)

#### Components

This is a diagnostic fix; the "component" view is simply the call chain the fix restores.

```
Makefile:15  → scripts/update.sh  → aod_update_discover_phase()  → aod_template_category_for_path()  → (rc=0|rc=5|rc=1)
                     ↑                                                        │
                     │  set -e was aborting here                              │
                     │  on rc=5/rc=1                                          │
                     │                                                        │
                     └── error collector at                                   │
                         scripts/update.sh:929-934                            │
                         (previously unreachable)                             │
                                                                              │
                         Fix: set +e / set -e bracket at line 832             │
                         lets cat_rc=$? capture 5, branch to                  │
                         uncategorized collector, emit error on exit.         │
```

No new components. No data flow changes. No new tech stack entries.

#### Data Flow

No data flow changes. The fix is a control-flow restoration (the `set -e` abort was preventing the collector from running; the bracket restores the intended sequence).

#### Tech Stack

| Layer | Technology | Version | Already Present | Notes |
|-------|------------|---------|-----------------|-------|
| Shell | bash | 3.2.57 (macOS) / 5.x (Linux CI) | Yes | Project-wide compatibility minimum (KB Entry 6). |
| Test | bats-core | existing | Yes | Used for rc=5 + rc=1 fixture tests. |
| JSON | jq | existing | Yes | Indirectly used by harness; no new calls in this feature. |
| VCS | git | existing | Yes | Used by harness fixture seeding; no new usage. |

No new dependencies introduced.

---

### Feature 134: update-bootstrap-placeholder-migration

**Status**: Delivered (2026-04-25, branch `134-update-bootstrap-placeholder-migration`)

#### Components

The feature extends three existing components without adding a new top-level component:

- **`scripts/update.sh`** (adopter CLI) — gains 2 subcommand branches (`--bootstrap`, `--check-placeholders`) in its argument parser. Dispatch delegates to new library modules based on the flag.
- **`.aod/scripts/bash/bootstrap.sh`** (NEW library module) — owns: overwrite-guard (FR-002-a); PLSK-fingerprint guard (FR-002-b); upstream URL resolution (FR-003); shallow-clone orchestration via F129 fetch helper (FR-004/005); auto-discovery heuristics (FR-006); confirmation UX (FR-007); atomic writes via F129 helpers (FR-004, FR-008).
- **`.aod/scripts/bash/check-placeholders.sh`** (NEW library module) — owns: scan scope computation from `git ls-files` minus exclusion list (FR-011); detection pattern match (FR-012); canonical-set filter (FR-013); `LEGACY_MAP` definition + migration-table emitter (FR-015); flag-only enforcement (FR-016).
- **`docs/guides/DOWNSTREAM_UPDATE.md`** (existing doc) — gains a new "Bootstrap (pre-F129 adopters)" second-level section; three TODO pointers at lines 51/115/186 replaced with forward links.
- **`Makefile`** (existing) — gains one new target: `update-bootstrap`.

#### Data Flow

**Bootstrap** (`make update-bootstrap` → `scripts/update.sh --bootstrap` → `bootstrap.sh`):

```
Invocation → guard_check_overwrite → guard_check_plsk_fingerprint → resolve_upstream_url
           → aod_template_fetch_upstream (F129; staging dir + trap EXIT)
           → compute_version_fields (sha, version, updated_at, manifest_sha256)
           → auto_discover_8 + always_prompt_4_or_env → confirm_summary
           → aod_template_init_personalization (F129; writes .aod/personalization.env FIRST)
           → aod_template_write_version_file (F129; writes .aod/aod-kit-version LAST — atomic transaction commit)
```

**Scanner** (`make update --check-placeholders` → `check-placeholders.sh`):

```
Invocation → compute_scan_scope (git ls-files minus exclusions) → scan_files (pattern {{[A-Z_][A-Z0-9_]*}})
           → filter_canonical (subtract AOD_CANONICAL_PLACEHOLDERS) → emit_findings (<path>:<line>: {{<name>}})
           → emit_migration_table (versioned LEGACY_MAP) → exit 0 clean / 13 drift
```

Every helper call site is bracketed with `set +e` / `set -e` (FR-017) per F132 precedent. `trap EXIT` guarantees staging dir cleanup on every terminal path.

#### Tech Stack

| Layer | Technology | Version | Already Present | Notes |
|-------|------------|---------|-----------------|-------|
| Shell | bash | 3.2.57 (macOS) / 5.x (Linux CI) | Yes | Constraint driver (KB Entry 6). Parallel arrays, no `declare -A`. |
| Git | git | ≥ 2.30 | Yes | Reused via F129 `aod_template_fetch_upstream`. No new git invocations outside helper. |
| Hash | shasum | BSD/GNU | Yes | `shasum -a 256` for `manifest_sha256` (local file read). |
| Atomic writes | F129 helpers | existing | Yes | `aod_template_write_version_file` + `aod_template_init_personalization` reused unchanged. |
| Interactive prompt | F129 `aod_update_confirm` | existing | Yes | Reused for FR-007 contract consistency. |
| Test | bats-core | existing | Yes | 1 new BATS file covering SC-001..SC-006 + F132 prevention-rule fixture. |
| Optional CLI | gh | any | Optional | Used in auto-discovery; degrades to prompt when absent. |

No new dependencies introduced. Feature is strictly additive — all infrastructure pre-existed from F129/F132/F139.

#### Architectural Decisions

- **Exit code 13 (placeholder drift) — non-colliding additive allocation**: The scanner's drift-exit code is allocated under the same single-taxonomy principle [ADR-013](../02_ADRs/ADR-013-delivery-verification-first.md) established for F139 — additive, non-repurposing, gap-aware. Pre-existing taxonomy occupants: F129 update transaction (0–5), F139 delivery (10–12). 13 was chosen as the next non-colliding integer past F139's reserved range. Plan-phase verification: `grep -rn "exit 13\|return 13" scripts/ .aod/scripts/` returned zero matches at 2026-04-24, confirming live non-collision. No new ADR was opened: ADR-013 already governs the allocation philosophy for the kit's CLI exit-code namespace, and F134's choice is a direct application rather than a new policy.
- **F132 rc-capture bracket as canonical pattern (FR-017)**: Every helper call site in `bootstrap.sh` and `check-placeholders.sh` is bracketed `set +e ... set -e` so `local rc=$?` captures helper exits before `set -e` can abort the parent. F132 introduced the bracket to fix one site; F134 elevates it to a recurring requirement enforced via FR-017 across two new modules. Documented as a first-class pattern in [03_patterns/README.md](../03_patterns/README.md#pattern-set-e-bracket-for-rc-capture-under-strict-shell). `|| true` is explicitly NOT a substitute on bash 3.2 — it clobbers `$?` to zero before the rc-capture line runs.
- **Two new library modules under `.aod/scripts/bash/`, dispatch inline in `update.sh`**: Mirrors F129's separation between adopter-facing CLI orchestrator (`scripts/update.sh`) and library modules (`.aod/scripts/bash/template-*.sh`). Keeps `update.sh` from exceeding comprehensible size; isolates new logic for BATS unit testing; preserves the single adopter-facing script UX. Inlining everything in `update.sh` was rejected as a violation of the F129 boundary; a second top-level script (`scripts/bootstrap-migration.sh`) was rejected as bad UX (adopters expect one entry point).
- **No global `--accept-all` escape hatch (FR-006)**: Per-field env vars (`AOD_BOOTSTRAP_<FIELD>=<value>`) required for every always-prompt and every low-confidence auto-discovered field. A global override means one typo writes wrong values to 12 placeholders; per-field forces deliberate specification and makes the error message point at the exact missing field. This is the deliberate inverse of the F139 `--no-tests=<reason>` posture: F139's escape applies to a single boolean gate; F134's would apply to 12 independent string values, and the blast radius asymmetry justifies the strictness.
- **`LEGACY_MAP` co-located with consumer (`check-placeholders.sh`)**: Single source of truth for migration guidance; adding a new legacy alias is a parallel-array update beside `AOD_CANONICAL_PLACEHOLDERS`. Externalizing to a separate config file was rejected — bash 3.2 has no native YAML parser and adding `yq` is forbidden by the kit's stack constraints (CI runs `bash:3.2` Docker; KB Entry 6).
- **`PROJECT_URL` remains legacy-only**: Mapped to "no canonical — pending Issue #68" in `LEGACY_MAP`; not promoted to a 13th canonical placeholder. F129 contract locks the canonical set at 12; promotion requires its own PRD + helper update. The scanner surfaces the drift to maintainers; canonical expansion is out-of-scope for F134.

See [plan.md](../../../specs/134-update-bootstrap-placeholder-migration/plan.md) Phase 0 §Decisions Made for the full alternatives-considered ledger and rejection rationales.


---

### Feature 158: anti-rationalization-tables

> **Note**: the tables were removed by #210. The pattern is retired; the text below is the F158 delivery record.

**Status**: Delivered 2026-05-01 (Issue #158, PR #159 squash-merged as `75004cd`). Triple sign-off (PM ✓ APPROVED, Architect ✓ APPROVED rev2, Team-Lead ✓ APPROVED) preceded build; pre-deliver retro at `specs/158-anti-rationalization-tables/retro.md` confirms all 4 POSIX-portable verification audits zero-output across 18 files; bundle metrics 80 Rationalizations + 103 Red Flags total; net diff 341 additions / 0 deletions (strictly additive — SC-008 PASS).

**Spec**: [specs/158-anti-rationalization-tables/spec.md](../../../specs/158-anti-rationalization-tables/spec.md) | **Plan**: [specs/158-anti-rationalization-tables/plan.md](../../../specs/158-anti-rationalization-tables/plan.md) | **Retro**: [specs/158-anti-rationalization-tables/retro.md](../../../specs/158-anti-rationalization-tables/retro.md) | **PRD**: [docs/product/02_PRD/158-anti-rationalization-tables-2026-04-29.md](../../product/02_PRD/158-anti-rationalization-tables-2026-04-29.md)

#### Components

The feature has no runtime components. The work is markdown content additions to 18 existing in-scope files plus auxiliary CHANGELOG / CLAUDE.md updates. Conceptually the work groups into:

1. **Target files (18, owned classification)**: 11 commands at `.claude/commands/aod.{spec,plan,project-plan,tasks,build,deliver,document,clarify,analyze,define,discover}.md` + 7 skills at `.claude/skills/~aod-{spec,plan,project-plan,build,deliver,define,discover}/SKILL.md`. F129 manifest verification (2026-04-29) confirms both trees are `owned` opaque overwrites — clean adopter sync via `make update`. *(Post-F219: `~aod-build` and `~aod-project-plan` were deleted, so 16 files carry the sections today.)*
2. **Section format contracts**: `## Common Rationalizations` (2-column markdown table; ≤15-word first-person Rationalizations; ≤25-word concrete-consequence Realities; banned-phrase list) and `## Red Flags` (markdown bullet list; one-line observable behaviors only). Both H2 headers MUST be followed by exactly one blank line (the empty-line anchor contract — D-002).
3. **Content split rules**: command-vs-skill content domain split (commands host invocation-level rationalizations; skills host execution-level rationalizations); placement default + single exception; voice template; cross-file dedupe rules.
4. **Verification + delivery surface**: 4 POSIX-portable inline grep/awk audits (no `-P`, no `-z`, no PCRE — works on BSD/GNU/BusyBox grep); CHANGELOG `[Unreleased]` entry with adopter-framing format; single-line CLAUDE.md `## Recent Changes` attribution to addyosmani/agent-skills source.

#### Data Flow

The "data" is markdown content; the "flow" is the authorship + verification sequence under one author in a single sequential phase (FR-006 — content cohesion preference, not technical necessity since 18 independent files have zero file-level race conditions):

```
[Author] reads in-scope file N
    ↓
[Author] identifies file-specific gates / markers / steps via grep
    ↓
[Author] runs per-file pre-commit grep self-check on every cited file:line
    ↓ (R-001 defense-in-depth at file boundary)
[Author] drafts Rationalization quotes (≤15 words, first-person, in quotes)
    ↓
[Author] drafts Reality columns citing concrete consequences (≤25 words, no appeal-to-authority)
    ↓
[Author] drafts Red Flag bullets (observable behaviors, one line each)
    ↓
[Author] inserts at FR-005 placement (end-of-file for 17 files; AFTER line 798 / BEFORE line 800 for aod-define/SKILL.md ONLY)
    ↓
[Author] commits file N via Edit tool
    ↓ (sequential — FR-006; no parallel waves; AC-006-1 enforces zero [P] markers in tasks.md)
... repeat for files 1..11 (commands phase)
    ↓
[Architect] (strongly recommended) spot-check on 11 commands' tables
    ↓ (R-001 mitigation at commands→skills boundary; opt-out with recorded reason per AC-009-2)
... repeat for files 12..18 (skills phase)
    ↓
[Author] runs cross-file dedupe pass (sort + uniq -d on extracted Rationalization quotes)
    ↓
[Author] runs voice consistency pass (read all 18 columns end-to-end, verify shared voice properties)
    ↓
[Author] runs 4 POSIX-portable audits inline:
  - grep -L "^## Common Rationalizations$" <files> (coverage-1; expect zero output)
  - grep -L "^## Red Flags$" <files> (coverage-2; expect zero output)
  - awk '/^## Common Rationalizations$/{getline n; if(n!="") print FILENAME}' (anchor-1; expect zero output)
  - awk '/^## Red Flags$/{getline n; if(n!="") print FILENAME}' (anchor-2; expect zero output)
    ↓
[Author] adds CHANGELOG [Unreleased] entry with adopter-framing block
    ↓
[Author] adds CLAUDE.md ## Recent Changes single-line F158 attribution
    ↓
[/aod.deliver] runs AC-coverage check + DoD validation
```

#### Tech Stack

| Concern | Choice | Rationale |
|---------|--------|-----------|
| Content format | Markdown (CommonMark + GFM) | Native to AOD command/skill files. No new format. |
| Citation lookup | POSIX `grep` + POSIX `awk` | Already hard dependencies of AOD scripts. Portable across BSD (macOS) + GNU (Linux/CI) + BusyBox. NO PCRE, NO `-P`, NO `-z`. |
| Edit tool | Anthropic Claude `Edit` (string replacement) | Surgical insertion at end-of-file or after named anchor. Minimizes risk of accidentally rewriting unrelated content. |
| Verification | Inline POSIX one-liners in tasks.md | Per AD-006: no new permanent script. Phase 2 may revisit if a CI gate ships. |
| Voice template | PRD pre-drafted samples (FR-004-A) + plan-phase corrected `aod.spec` Reality (AD-004 second-pass) | Single source of truth for the bundle's prosodic voice. |
| Adopter sync | F129 `make update` (owned opaque overwrite) | Existing template-update mechanism. F129 conflict-resolution path applies for adopters with local edits. |

No new dependencies introduced. Feature is strictly additive markdown — all infrastructure pre-existed.

#### Architectural Decisions

- **AD-001 (sequential single-author execution)**: 18 file edits run sequentially under one author in one `/aod.build` session. Tasks.md MUST encode this as a single phase with zero parallel-wave markers. Rationale is content-cohesion preference (voice consistency across the bundle), not technical necessity — 18 independent files have zero file-level race conditions. Required by Team-Lead PRD review.
- **AD-002 (single placement exception — `aod-define/SKILL.md` only)**: 17 files use end-of-file placement; `aod-define/SKILL.md` uses post-pitfalls placement. Precise insertion: AFTER line 798 (closing `---` separator of existing `## Common PRD Pitfalls` block), BEFORE line 800 (next H2 `## Templates & Examples`). Verified by `grep -n "^## " .claude/skills/aod-define/SKILL.md` at plan-revision time (2026-04-29).
- **AD-003 (POSIX-portable empty-line anchor contract — D-002 plan-revised)**: Both H2 headers MUST be followed by exactly one blank line. Verification path is POSIX-portable: `grep -L "^## <header>$"` for coverage + POSIX awk one-liner for blank-line anchor verification. NO `-P`, NO `-z`, NO PCRE. Original spec-phase draft used `grep -Pzo` which BSD grep on macOS rejects (`-P` not supported); architect plan-review caught the portability defect before tasks.md generation.
- **AD-004 (citation correction propagation — D-001 second-pass)**: PRD's `aod.spec` Reality draft (`"Markers are F139 hard gates — they fail /aod.deliver"`) was twice-corrected. First-pass spec-phase D-001 cited `aod-spec/SKILL.md:77` and "Step 3.4" — architect plan-review found two factual errors (line 77 hosts a checkbox not a gate; "Step 3.4" lives in the command file not the skill). Second-pass plan-revision cites `.claude/commands/aod.spec.md:177` (the actual `### 3.4 Quality Validation` H3 header — verified by `grep -n` at plan-revision time). Aligns with AD-005 layer split.
- **AD-005 (commands-vs-skills layer split)**: Command files host invocation-level rationalizations (flags, modes, routing, arguments); skill files host execution-level rationalizations (steps, gates, sign-offs, artifacts). 5 worked borderline examples included in plan.md AD-005 to scaffold judgment calls. Pattern: "where does this *decision* happen — at invocation time, or partway through the skill executing?"
- **AD-006 (no helper script — inline grep/awk audits)**: The 4 verification audits are documented as one-liner POSIX grep + awk commands inline in tasks.md. No new file in `.aod/scripts/bash/`. Q-003 resolution.
- **AD-007 (architect spot-check at commands→skills boundary — strongly recommended)**: Tasks.md includes an architect spot-check task between command file 11 and skill file 1. Per R-001 likelihood upgrade (Medium → High, based on three drift instances across three governance phases), the spot-check is now strongly recommended; opt-out framing preserved with recorded reason.
- **R-001 likelihood upgrade (Medium → High)**: Three citation drift instances caught across three review phases (PRD review: build-side `--no-tests` syntax mis-attribution; spec phase D-001: `/aod.deliver` mis-attribution; plan-review: D-001's own correction cited wrong file/line). One-per-phase rate suggests base rate is High, not Medium. Mitigation: (a) AD-007 strongly-recommended spot-check; (b) per-file pre-commit grep self-check at file boundary (Audit 5, defense-in-depth); (c) bundle-level grep audits (Sub-phase E).

See [specs/158-anti-rationalization-tables/plan.md](../../../specs/158-anti-rationalization-tables/plan.md) for the full AD-001..AD-007 alternatives-considered ledger and rejection rationales.

#### Delivered Outcomes (2026-05-01)

| Metric | Target | Actual | Status |
|---|---|---|---|
| Coverage (`## Common Rationalizations`) | 18 / 18 files | 18 / 18 | PASS (SC-001) |
| Coverage (`## Red Flags`) | 18 / 18 files | 18 / 18 | PASS (SC-001) |
| Rationalization rows / file | 2–8 (FR-001) | range 3–6, mean 4.4 | PASS (FR-001 / AC-001-2) |
| Red Flag bullets / file | ≥3 (FR-002) | range 4–7, mean 5.7 | PASS (FR-002 / AC-002-2) |
| POSIX-portable forward-CI audits | 4 / 4 zero-output | 4 / 4 zero-output (Wave 7 + Wave 9 re-run) | PASS (SC-003, AD-003) |
| Citation drift instances at retro | 0 residual | 0 residual (40 surfaced + corrected during build) | PASS (SC-002) |
| Layer-split violations (AD-005) | 0 | 0 (architect spot-check T016 + Wave 5 zero-violations on first draft) | PASS (SC-005) |
| Cross-file dedupe (FR-007) | 0 verbatim duplicates | 0 (1 caught + specialized at Wave 6 T025) | PASS (SC-006) |
| Voice consistency (FR-006) | 0 word-count overflows | 35 MINOR caps remediated Wave 4 T017 (Strategy A semicolon-pivot) → 0 residual | PASS (SC-004) |
| Additive-only diff | 0 deletions | +341 / -0 | PASS (SC-008) |
| Architect spot-check (FR-009) | Encoded + executed | Encoded as task; executed at commands→skills boundary | PASS (SC-010) |
| Adopter docs (FR-008, FR-010) | CHANGELOG + CLAUDE.md | Both landed Wave 8 T032 + T033 | PASS (SC-009) |

**Architectural decisions actually applied** (vs. plan):
- AD-001 (sequential single-author): held — zero parallel `[P]` markers across all wave commits.
- AD-003 (POSIX-portable verification): held — 4 audits use only POSIX BRE + `awk` one-liners; no `-P`/`-z`/PCRE flags. Verified working on BSD grep (macOS) at retro time.
- AD-005 (commands-vs-skills layer split): held — every command-file Rationalization cites invocation-level concerns (flags, modes, routing, arguments); every skill-file Rationalization cites execution-level concerns (steps, gates, sign-offs, artifacts). 1 cross-layer verbatim duplicate caught + specialized (Wave 6 T025) preserves the split.
- AD-007 (architect spot-check at commands→skills boundary): executed — Wave 4 T016 invoked architect on the 11 commands; surfaced 35 voice-cap MINOR violations; T017 remediated all 35 via Strategy A semicolon-pivot; D-001 row at `aod.spec.md:338` preserved verbatim (exempt from compression).

**R-001 likelihood validation**: Plan upgraded R-001 (citation drift base rate) from Medium → High. Build confirmed: 3 cited-gate drift instances surfaced during the bundle (1 D-001 cell that shifted line numbers, 1 cross-file Rationalization duplicate, 4 banned-phrase escapes). All 3 caught + corrected by the layered defense (AD-007 spot-check + Audit 5 per-file pre-commit grep + bundle-level grep audits). The High base rate is now validated empirically and should be the assumed default for any future text-content bundle of similar scale.

**Behavioral primer pattern** documented for reuse: see [03_patterns/README.md `Anti-Rationalization Tables — Behavioral Primer for Agent-Loaded Files`](../03_patterns/README.md#pattern-anti-rationalization-tables-behavioral-primer).

### Feature 169: split-readme-marketing-and-scaffold

**Plan**: [specs/169-split-readme-into/plan.md](../../../specs/169-split-readme-into/plan.md) | **Status**: APPROVED_WITH_CONCERNS (PM + Arch)

#### Components

```
+-----------------------------+         +-------------------------------------+
| Root README.md (user|)      |         | .aod/scaffold/README.md (owned|)    |
| Hand-authored marketing.    |         | Token-bearing scaffold.             |
| No {{...}} tokens.          |         | Verbatim copy of pre-change root.   |
| Maintainer edits manually.  |         | Refreshed verbatim by /aod.update.  |
+-----------------------------+         +-------------------------------------+
            |                                            |
            v                                            v
   GitHub landing page                         Used by init.sh
   (visible to public)                         (one-shot bootstrap)
```

| File | Role | Manifest |
|------|------|----------|
| `README.md` | Hand-authored marketing landing page | `user|` (silent skip on `/aod.update`) |
| `.aod/scaffold/README.md` | Token-bearing bootstrap template | `owned|` (verbatim refresh) |
| `scripts/init.sh` | Adds guarded scaffold-copy block before `replace_in_files` | (script) |
| `scripts/extract.sh` | `MANIFEST_DIRS` extended with `.aod/scaffold` | (script) |
| `docs/guides/DOWNSTREAM_UPDATE.md` | New "README Lifecycle" section | (docs) |

#### Data Flow

```
   Maintainer edits     |  Adopter clones    |  Adopter runs           |  Adopter runs
   root README.md       |  AOD Kit           |  make init              |  /aod.update
        |               |        |           |        |                |        |
        v               |        v           |        v                |        v
   /aod.sync-upstream   |   GitHub renders   |   init.sh checks        |   update.sh reads
        |               |   marketing copy   |   .aod/scaffold/        |   manifest:
        v               |   (no tokens)      |   README.md exists      |   - root README user|
   extract.sh --sync    |                    |        |                |     -> silent skip
        |               |                    |        v                |   - scaffold owned|
        v               |                    |   cp scaffold root      |     -> verbatim refresh
   ../agentic-oriented- |                    |        |                |
   development-kit/     |                    |        v                |
   README.md            |                    |   replace_in_files      |
   .aod/scaffold/       |                    |   substitutes tokens    |
   README.md            |                    |        |                |
                        |                    |        v                |
                        |                    |   root README           |
                        |                    |   contains adopter      |
                        |                    |   project name          |
```

#### Tech Stack

- **Bash 3.2** (init.sh, extract.sh — macOS/Linux compatible)
- **Markdown** (README files, DOWNSTREAM_UPDATE.md)
- **Manifest DSL** (`.aod/template-manifest.txt` format: `{category}|{path}` per line)
- **bats-core** v1.x (regression test for post-init substitution)
- **No new dependencies** — all tools already in AOD Kit toolchain.

---

### Feature 172: Adopter-Bootstrap GitHub Fix

*Source: [specs/172-adopter-bootstrap-fix/plan.md](../../../specs/172-adopter-bootstrap-fix/plan.md) — approved 2026-05-04 (PM APPROVED, Architect APPROVED_WITH_CONCERNS, all 4 architect concerns addressed in-plan)*

#### Components

##### `aod_gh_setup_labels()` (NEW — `.aod/scripts/bash/github-lifecycle.sh:284–309`)

- **Purpose**: Idempotently create the 7 `stage:*` labels on the current repository.
- **D-1**: Public/exported helper, callable from `init.sh` via `bash -c 'source <lib> && aod_gh_setup_labels'` subshell pattern (F062 precedent).
- **D-2**: No arguments. Reads from the existing `AOD_STAGE_LABELS` array (line 40 of `github-lifecycle.sh`) — single source of truth, not duplicated inside the function body.
- **Behavior**: For each label in `AOD_STAGE_LABELS`, run `gh label create "$label" --color 1d76db --force --repo "$AOD_REPO"`. The `--force` flag makes this idempotent (refreshes color, no error if label already exists).
- **Precondition guard**: Begins with `if ! aod_gh_check_available; then return 0; fi` — graceful degradation when `gh` is missing/unauthenticated.
- **Error handling**: mktemp-per-iteration stderr capture (`label_stderr=$(mktemp 2>/dev/null || echo "/tmp/aod-label-stderr-$$")`); on per-label failure, emit `[aod] gh error: <captured stderr>` and continue to the next label (a single bad label does not block the rest). Returns 0 always.

##### `aod_gh_create_issue()` (MODIFIED — `.aod/scripts/bash/github-lifecycle.sh:906`)

- Defensive label-existence gate (D-3, refined post-T014): `gh label list --repo "$AOD_REPO" --json name -q '.[] | select(.name == "stage:${stage}") | .name'` — checks the **specific stage label this issue needs** rather than any generic `^stage:` prefix. Handles partial-deletion correctly per FR-003 (e.g., if `stage:plan` is deleted but `stage:done` remains, an issue requesting `stage:plan` still triggers full label restore via `aod_gh_setup_labels`). Avoids 7×N redundant API writes on the happy path; the prior generic `^stage:` check would have missed partial deletions until the last label was removed.
- Stop swallowing `gh issue create` stderr (lines 988–989, 1003–1004): mktemp-based stderr capture, emitted with `[aod] gh error:` prefix on failure.
- Symmetric stderr surfacing for the `gh label create "type:${issue_type}"` call (line 942) is intentionally deferred — rare failure mode, out of scope for AC-4 per architect concern #4.
- Function signature unchanged.

##### `aod_gh_setup_board()` (MODIFIED — `.aod/scripts/bash/github-lifecycle.sh:313–411`)

- Removed greedy `select(.title == "AOD Backlog")` jq fallback (AC-5). Discovery is now strictly title-pinned to `{repo-name}-backlog` via `select(.title == $title)` with `$title = repo_title` (line 380).
- Added explicit `gh project create` path when `{repo-name}-backlog` does not exist on the current owner.
- Added D-5 migration warning at line 230–232 of `aod_gh_validate_cache`: emits one-line warning when cached `board_title == "AOD Backlog"` but discovered repo expects `{repo-name}-backlog` — guides adopters to set `AOD_BOARD=N` for explicit pinning rather than silently re-routing.

##### `create-issue.sh:76–77` (MODIFIED — `.aod/scripts/bash/create-issue.sh`)

- Replaced the misleading "gh unavailable?" warning with explicit `command -v gh` check that fires only when `gh` is genuinely absent from `PATH`: `[aod] gh not found on PATH. Skipping issue creation.`
- Other failures (auth, rate-limit, network, label issues) rely on `aod_gh_create_issue`'s mktemp-based stderr surfacing rather than echoing a misleading umbrella message.

##### `scripts/init.sh:217–218` (MODIFIED)

- Inserted `aod_gh_setup_labels` invocation immediately after the existing `aod_gh_setup_board` subshell call: `labels_output=$(bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_setup_labels' 2>&1) || true`.
- Both bootstrap subshells use the F062 source-and-call subshell pattern with `2>&1 || true` for graceful degradation (init never aborts on optional GitHub-bootstrap failure).
- BOARD_STATUS reporting (lines 369–390 of `init.sh`) extended to cover both board + labels in remediation guidance: when bootstrap fails the user sees `bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_setup_board'` as the recovery command (labels recover lazily via the defensive gate inside `aod_gh_create_issue`).

##### `tests/integration/172-adopter-bootstrap-github-fix.bats` (NEW — D-6)

- 4 BATS tests, ~80 LOC. Pattern: F132 rc-capture + F134 fixture isolation.
- Coverage: AC-1 (labels at bootstrap), AC-2 (issue creation), AC-3 (defensive setup), AC-5 (no greedy fallback).

#### Data Flow

##### Fresh-repo bootstrap

```
make init
   ↓
scripts/init.sh
   ├→ existing GitHub-bootstrap section (line 208–236)
   │     ├→ subshell: bash -c 'source github-lifecycle.sh && aod_gh_setup_board'
   │     │     └→ creates {repo-name}-backlog if missing
   │     └→ NEW subshell: bash -c 'source github-lifecycle.sh && aod_gh_setup_labels'
   │           └→ for each label in AOD_STAGE_LABELS:
   │                 gh label create "$name" --color 1d76db --force --repo <repo>
   └→ Result: 7 stage labels exist + dedicated board exists
```

##### Issue creation on fresh or partially-corrupted repo

```
/aod.discover --seed (or any issue-creating flow)
   ↓
.aod/scripts/bash/create-issue.sh
   ├→ if ! command -v gh; then emit "[aod] gh not found on PATH"; exit 0
   └→ source github-lifecycle.sh && aod_gh_create_issue ...
         ├→ stage-specific existence gate (D-3, refined post-T014):
         │     gh label list --repo "$AOD_REPO" --json name \
         │        -q '.[] | select(.name == "stage:${stage}") | .name'
         │     └→ if missing: aod_gh_setup_labels (full restore — handles partial deletion)
         ├→ gh label create "type:$type" --force  (existing path, stderr deferred)
         └→ gh issue create --label ... 2>$(mktemp)
               ├→ on success: emit issue number
               └→ on failure: emit "[aod] gh error: $captured_stderr" >&2
```

##### Board discovery on existing-adopter machine

```
any kit operation that touches board state
   ↓
aod_gh_setup_board()
   ├→ aod_gh_validate_cache (line 145–234)
   │     └→ NEW: if cached_title == "AOD Backlog" and != "{repo-name}-backlog":
   │            emit one-line migration warning (D-5), continue
   ├→ try {repo-name}-backlog by name (existing)
   │     └→ if found: reuse (FR-006 — no warning)
   └→ if not found:
         (was: greedy "AOD Backlog" select — REMOVED, AC-5)
         create {repo-name}-backlog (NEW — replaces removed fallback)
```

#### Tech Stack

| Layer | Choice | Why |
|---|---|---|
| Shell | bash ≥ 3.2 | macOS default; cross-platform without external installs (KB Entry 6) |
| GitHub interaction | `gh` CLI ≥ 2.40 | Existing kit dependency; `--force` semantics for idempotent label create are stable on this floor |
| JSON parsing | `jq` | Existing kit dependency; already in use for board discovery |
| Tests | BATS | Existing kit pattern (F132, F134); fixture isolation via `$BATS_TEST_TMPDIR` |
| Lifecycle integration | Existing `github-lifecycle.sh` library | Subshell-source pattern from F062 |

**No new dependencies. No new ADR required** (affected files are `owned`-category in `.aod/template-manifest.txt`).

---

### Feature 180: governance-dod-efficiency-deepening

Self-modifying governance hardening (BLP-01 F-2) — 10 fixes across define/plan/tasks/deliver/document. No app runtime; the "system" is the AOD governance machinery.

#### Components
- **Presence-gate helper** (`run-state.sh::aod_state_signoff_present`, net-new) — pure Bash 3.2, 0/1/2 fail-closed contract (mirrors `aod_state_cache_is_fresh`); consumed by `/aod.deliver` to block close on absent role-tagged `APPROVED` + DoD acknowledgment. Presence only — the DoD quality verdict stays human.
- **DoD canonical chain** — `constitution.md VII` (canonical bar) → `DEFINITION_OF_DONE.md` (procedure, step 2 rewritten to match VII.2) → `tasks-template.md` (seeded 3-step block) → Deliver gate (reads it).
- **Cache-clear call graph** — `governance.md` rejection handlers (CHANGES_REQUESTED ✓ already; BLOCKED-resubmit ✗→fixed) → `aod_state_clear_governance_cache` → `run-state.json.governance_cache[$art]` (`del` whole artifact node = all roles). Standalone `--revision` backstopped by mtime-staleness.
- **Rubric-preload** — `.aod/templates/rubrics/{pm,architect,teamlead}-review.md` (source of truth; moved from `.claude/skills/triad/` by Feature 219) → producer self-check (structural/feasibility axes only; veto excluded).
- **Audit machinery** (reused) — `deliver-flag-parse.sh` / `audit-log.sh` → `.aod/audit/deliver-opt-outs.jsonl` (FR-015 present-but-malformed `stack-active.json`).

#### Data Flow
`/aod.tasks` fills `tasks-template.md` (now carrying the DoD) → `tasks.md`. `/aod.deliver` close gate calls `aod_state_signoff_present(spec, plan, tasks)` → 0 proceed / 1 block / 2 fail-closed → human DoD verdict. Any content-changing revision (CHANGES_REQUESTED, BLOCKED-resubmit, or `--revision`) invalidates `governance_cache[$art]` → next gate re-reviews all roles.

#### Tech Stack
| Layer | Choice | Rationale |
|---|---|---|
| Shell | bash ≥ 3.2 | macOS default; gate helpers + audit line (KB Entry 6) |
| State | `run-state.json` via `jq` | Existing F-1 cache surface; FR-018 changes call-sites not shape |
| Audit | append-only JSONL | Existing `--no-tests` machinery reused (FR-015) |
| Tests | bash regression (F-1 pattern), Sonnet-floored | Gate-grade; ≥7 tests |

**New ADR**: canonical-DoD source-of-truth (constitution VII canonical; `DEFINITION_OF_DONE.md` step 2 rewritten to match). No new runtime dependency.

---

### Feature 182: deliver-skill-decomposition (BLP-01 F-3)

**Delivered**: 2026-06-02 (PR #183, squash commit `244d0e8`)

**Tech Stack**: Bash 3.2 (`run-state.sh` gate library, sourced — not executed) · Markdown skills (`aod-deliver/SKILL.md` + new `references/*.md`) · two-framework test corpus (`bats` + raw `.test.sh`). No new dependencies, languages, or services.

**Components** (delivered state):

| Component | File | Change |
|-----------|------|--------|
| Close gate | `run-state.sh::aod_state_signoff_present` | FR-020: deleted 3 of 9 role-check blocks (spec→arch, spec→TL, plan→TL) → per-artifact required roles. Helper, fail-closed guards, `status:.*APPROVED` substring match, `<!-- DOD-ACK -->` grep, and 0/1/2 taxonomy all preserved. |
| Deliver diagnostic | `aod-deliver/SKILL.md` (Exit-1 block) | FR-020: patched over-strict all-three prose → per-artifact required roles |
| Deliver core | `aod-deliver/SKILL.md` (1,574 → **1,183 ln**) | FR-019: offloaded leaf sections — **391 ln (~25%) moved**, meeting SC-004's ≥300-line target. Landed at 1,183 (above the ~1,150 plan aim) because the Step-9 internals correctly stayed inline — per SC-004 a size figure must not force the stretch offload |
| References (new) | `aod-deliver/references/*.md` (5 files) | FR-019: on-demand L3 lazy-load (mirrors `aod-run`) — `delivery-lock.md`, `deliver-flags.md`, `render-tables.md`, `edge-cases.md`, `close-and-document.md` |

**Data Flow**:
- **Gate contract**: `(spec, plan, tasks)` → exit `0` present / `1` missing-required / `2` fail-closed; each role read scoped to its role-tagged block (no blanket grep). Per-artifact required roles: spec→PM; plan→PM+Arch; tasks→PM+Arch+TL + `<!-- DOD-ACK -->`.
- **`e2e_validation.*` payload**: written across Step 9 (9a.5/9c.5/9d) → read by the **always-run** Step 11c.1 render; the FR-019 handoff risk (offload an E2E sub-step only if state-isolated — the intra-Step-9 internals stayed **inline**, only leaf sections moved).
- **Reference lazy-load**: MANDATORY-Read trigger · fail-closed-on-missing · re-read-after-large-output. Loads only when a step is reached (happy path loads none).

See [plan.md](../../../specs/182-deliver-skill-decomposition/plan.md) + [data-model.md](../../../specs/182-deliver-skill-decomposition/data-model.md) (handoff manifests §4). FR-020 refines FR-011/ADR-015 §109 — no new ADR. FR-019 is a second application of the [On-Demand Reference File Segmentation](../03_patterns/README.md#pattern-on-demand-reference-file-segmentation) pattern (ADR-002) — no new pattern.

### Feature 193: code-economy-ruleset

**Planned**: 2026-06-25 (Plan stage; PR #194)

**Tech Stack**: N/A — no runtime stack. Markdown agent/command instructions under `.claude/`, reusing the existing `git diff --name-only main...HEAD` primitive (bash 3.2-compatible). No new dependency, language, or service.

**Components** (planned state):

| Component | File | Change |
|-----------|------|--------|
| Code Economy rule file | `.claude/rules/code-economy.md` (NEW, ~1 page) | The single source of truth: laziness ladder + safety carve-outs (stated first) + `AOD-SIMPLIFICATION:` doc-marker + "When This Applies" footer. Modeled on `design-quality.md`. Originally auto-loaded as a project instruction; since Feature 209 it is path-scoped (code file globs, no `*.md`), so writer agents Read it before their first write. |
| Economy Gate | `.claude/commands/aod.build.md` (EDIT) | New Step 0h `--no-economy`; new gate step cloning Step 6/7 — diff-scoped (`git diff main...HEAD`), content-triggered, judgment sub-agent verdict (mirrors Step 7 security skill, not grep), skip artifact `economy-check.md`, Step 8 report block. |
| Generation salience pointers | `frontend-developer.md`, `senior-backend-engineer.md`, `architect.md` (EDIT, ~2 ln each) | Decision-point nudge to climb the ladder in `code-economy.md`. Salience, not loading; no rule text. |
| Over-engineering review lens | `code-reviewer.md` (EDIT) | Extends the **existing** Code Quality Review step (duplication/single-responsibility) with over-build detection + carve-out-survival check; ~2-line pointer. No new command/section. |
| Flag docs | `CLAUDE.md`, `.claude/rules/commands.md` (EDIT) | List `--no-economy` alongside `--no-security` / `--no-design-check`. |

**Data Flow**:
- **Generation**: agent reads `code-economy.md` (path-scoped since Feature 209: it loads when a matching code file is opened, and writer agents Read it as a first step) → climbs ladder, rung 1 ("does the spec require this?") anchored to `spec.md` (Triad-governed scope) → reuse → stdlib → native → installed dep → one-liner → minimal new code; safety carve-outs framed before the ladder, never traded away.
- **Build gate**: `/aod.build` → Economy Gate diffs `main...HEAD` → no non-doc code files ⇒ skip "no code files changed" (expected on the template); else judgment sub-agent verdict → PASS | FINDINGS (autonomous auto-ack, else Fix/Acknowledge/Abort) → status block in Step 8 report.
- **Review**: `code-reviewer`'s existing Code Quality Review step now also flags over-build + confirms carve-outs survived.

See [plan.md](../../../specs/193-code-economy-ruleset/plan.md) + [spec.md](../../../specs/193-code-economy-ruleset/spec.md). Reuses the `/aod.build` Step 6/7 gate pattern and the `design-quality.md` rule-file model — no new ADR, no new pattern. Single source of truth (ladder/carve-out text lives only in `code-economy.md`); all other surfaces reference it.

### Feature 204: single-pr-per-cycle

**Delivered**: 2026-11-27 (PR #205, squash commit `14c65cb`; 35/35 tasks)

**Tech Stack**: Bash 3.2 (two new sourced libraries) · `git` · `jq` (already required by the halt, lock and run-state libraries) · `gh` ≥ 2.40 (optional; same minimum as the `github-lifecycle.sh` board code) · Markdown command/skill prose · `*.test.sh` corpus with a local bare remote and a dedicated mocked `gh`. No new dependencies, languages, or services.

**Components** (delivered state):

| Component | File | Change |
|-----------|------|--------|
| Config + mode resolver | `.aod/scripts/bash/aod-config.sh` (NEW) | Validated reads (`aod_config_get`: rc 3 on malformed JSON / non-object root / missing `jq`) and tmp+`mv` jq-merge writes that preserve other keys (`aod_config_set_string`). `aod_pr_mode` is the single entry point: pin first, then config via `aod_pr_mode_from_config` (`has()` + `type == "string"`, never jq `//`; invalid → rc 4, prints `split`). gh-free `aod_default_branch`, and `aod_feature_branch_candidates` as the one definition of "the feature branch for NNN" (`NNN-*`, local or `origin/`, excluding `*-heal-*` and `*-document-stage`), shared with `pr-closeout.sh resolve`. |
| Per-feature pin | `.aod/pr-mode/{NNN}` (committed, `user\|` in the manifest, not shipped) | One line, `single` or `split`. Keyed by NNN only, so it never creates or depends on a `specs/` dir. Written by plan Step 1, `aod-run` after Discover, or the first stage that resolves on the feature branch; never on the default branch. Wins over later config changes and lands on main with the squash. |
| Closeout | `.aod/scripts/bash/pr-closeout.sh` (NEW, standalone entry point) | Subcommands `resolve` / `verify` / `prepare` / `merge` / `post-merge` / `outcome` (contract: [pr-closeout-cli.md](../../../specs/204-single-pr-per-cycle/contracts/pr-closeout-cli.md)). One shared diff-based classifier, `_commits_needing_verification` (code-touching, non-merge commits after the newest `docs: close Feature NNN - update all documentation` anchor), feeds both `verify` and the `_prc_gate` verification gate. |
| Document halt record | `halt-signal.sh::write_document_halt_record` (NEW sibling function) | Atomic tmp+`mv` `document-{NNN}.halt.json` under `AOD_HALT_STATE_DIR`; closed reason enum (`head_mismatch`, `conflict`, `checks_failed`, `tests_failed`, `heal_pr_open`, `gh_unavailable`, `not_merged`, `invalid_config`, `precondition_failed`). Deliver's `write_halt_record` is untouched. |
| Tripwire | `check-no-merge-heal.sh` (EDIT) | Adds a `.claude/commands/**/*.md` scan root next to `.claude/skills/`, same pattern and exclusions. |
| Mode-branching prose | `aod-plan`, `aod.deliver.md` + `aod-deliver` references, `aod.document.md`, `aod-run` (EDIT) | Branch on the resolved mode and call the libraries; no merge decision lives in prose. Deliver gains `--orchestrated`. |

**Merge-authorization flow** (single mode, Document Step 5b → Step 6):
- **`verify`** (every entry, including re-entry): no in-scope commit → `skipped`. Otherwise run the active stack pack's `TEST_COMMAND` and commit `specs/{NNN}-*/test-results/post-refactor.json` (`verified_sha`, `result`). No stack pack → `not_reverified` (allowed, reported). A stack pack whose command cannot be resolved → `tests_failed`.
- **`prepare`**: branch == feature ≠ default, clean tree → gh check → PR `OPEN` → preconditions (no `e2e-heal` / `requires-review` label, no open heal PR on the branch, no deliver halt record, `delivery.md` tracked at HEAD) → **verification gate** (every in-scope commit an ancestor of a `pass` `verified_sha`, or `not_reverified` while no command is resolvable) → merge `origin/<default>` (regenerable-only conflicts auto-resolved, else `conflict`) → `gh pr ready` → finalize (`stage:done` on the **issue**, BACKLOG + extract snapshot, push to `refs/heads/<F>`) → head guard (remote ref and `headRefOid` == HEAD) → bounded tri-state required checks + `mergeStateStatus` → prints `pr= sha= checks= verify=`.
- **Ask / auto**: interactive asks in chat with that sha; autonomous proceeds.
- **`merge`** re-asserts prepare's authorization (KB 41: every entry point into the authorization path carries its own full gate): 40-hex `--sha` == local HEAD, clean tree, labels and heal-PR re-check, no Document halt record, deliver preconditions, the same `_prc_gate`, and one non-polling checks + `mergeStateStatus` + `isDraft` read. Calling `merge` without `prepare` cannot bypass the gate. Then `gh pr merge --squash --match-head-commit <sha>` (never `--admin`, `--auto` or `--delete-branch`).
- **Verify the merge**: success is `gh pr view` `state == MERGED`, regardless of gh's rc. Not merged with gh rc 0 → `not_merged detail=queued`.
- **`post-merge`**: close the issue if still open, ff-pull the default branch, delete the remote branch, delete the local branch only if it equals the merged head, prune. Failures here are warnings (`post_merge=partial`), never a halt.
- **`outcome`** (`aod-run` after Document): decides from `gh pr view` facts, never transcript text → `completed` (MERGED) / `failed` (record present, PR closed or missing, or autonomous with no merge and no record) / `awaiting_merge` (interactive, PR open; stage stays `in_progress`, no Lifecycle Complete).

**Fail-closed guarantees**:
- Any `prepare` or `merge` failure before a verified `MERGED` writes a Document halt record, prints the Channel-1 halt line, and exits 10. Nothing writes a record after `MERGED` is verified.
- Invalid config or pin under `--autonomous` → rc 4 → `invalid_config`, before any stage and with no pin written. Interactive warns and uses `split`.
- `gh` missing or below 2.40 or unauthenticated: autonomous halts `gh_unavailable` (in `aod-run`, before any stage). Interactive prints the manual closeout steps.
- Classifier or git errors → `tests_failed`. Ambiguous feature PR (rc 5) → autonomous `precondition_failed`.
- `prepare` deletes a stale Document record and re-evaluates from scratch. The gate reads branch history, not the halt record or the current session.

**Split / single mode boundary**:
- **Default `split`** (this repo runs split): stage flow, PR bodies, deliver auto-merge, `git push origin main` plus its exception note, the `{NNN}-document-stage` branch and the `stage:done` story-export gate are byte-identical to the pre-204 behavior, pinned by `tests/unit/pr-cycle-contracts.test.sh`. The only split-visible additions are the pin file, the mode resolution and its rc 4 halt, and the widened tripwire scope (FR-032 audit in plan.md).
- **`single`**: one PR from `/aod.plan` (or Deliver Step 1 under `/aod.run`) with `Closes #N` and `<!-- aod:pr_per_cycle=single -->`. Deliver pushes to the feature ref, stops at a ready PR and leaves the issue at `stage:deliver`, skipping cleanup and upstream sync. Document runs on the same branch, and `pr-closeout.sh` is the only place that merges. `aod-run` skips the post-Deliver relabel and BACKLOG regen so main stays untouched until the squash.

See [plan.md](../../../specs/204-single-pr-per-cycle/plan.md) (D-1..D-12) + [contracts/](../../../specs/204-single-pr-per-cycle/contracts/) + [docs/guides/PR_PER_CYCLE.md](../../guides/PR_PER_CYCLE.md). The single-mode data-flow note under Feature 108 above describes the Document handoff. No new ADR: ADR-013 (verification before delivery completes) holds, and its appended Feature 204 note records that the merge moves to the end of Document. The tripwire scope note is in [03_patterns](../03_patterns/README.md). No new pattern.

### Feature 219: remove-dead-scaffolding

**Delivered**: 2026-11-28 (PR #226, squash commit `dfd23cc`; 45/45 tasks)

**Tech Stack**: Markdown command/skill/agent/doc prose · Bash 3.2 (one edit to `scripts/sync-upstream.sh`) · `jq` (already required by `run-state.sh`). No new dependencies, languages, or services (FR-032). This feature only removes and reconciles.

**Components** (delivered state):

| Component | Change |
|-----------|--------|
| `.claude/lib/` (dependencies, triad, version libraries; 11 files), `.claude/config/feature-flags.json`, `.claude/mcp-config.json` | **Deleted.** Nothing sourced them. Feature flags, version detection and graceful-degradation shims for the v2.1.16 era are gone; the extraction manifest and `sync-upstream.sh` lost their classification branches. |
| Skills `~aod-build`, `~aod-project-plan`, `code-execution-helper` | **Deleted.** `/aod.build` and `/aod.project-plan` are self-contained commands. Skill count is now 22 (11 public, 11 internal). Agents no longer reference `code-execution-helper` or an `execute_code` tool. |
| Triad rubrics | **Moved** from `.claude/skills/triad/` to `.aod/templates/rubrics/{pm,architect,teamlead}-review.md`. The `triad` skill directory is gone. `/aod.spec` Step 3.6, `/aod.project-plan` Step 2e and `/aod.tasks` Step 2f preload from the new path. |
| `docs/devops/FEATURE_MATRIX.md`, `docs/devops/MIGRATION.md` | **Deleted.** The root `MIGRATION.md` is a different file and stays. |
| `~aod-*/skill.md` (the define skill, before Feature 209 dropped the `~`) | **Renamed** to `SKILL.md` (two-step rename for case-insensitive filesystems). |
| `/aod.build` + `orchestrator` agent | No wave-count stop and no "run `/continue`, STOP" step. Step 0h never prompts. The completion-guard predicate is unchanged; its failure branch routes to a defined incomplete-build stop that still emits the PARTIAL signal under `--orchestrated`. |
| `aod-run` | No context-clearing claims and no `session_strategy` / `estimated_sessions` computation (keys stay null). The two `build_progress` writes are now read-modify-write: `s="$(…)" && aod_state_write "$s"`, so a failed read or `jq` filter leaves `run-state.json` untouched. |

**Rules reconciled to one value each**:
- Subagent return limit: **15 lines / ~200 tokens** (`CLAUDE.md`, agents, 00_Tech_Stack, 03_patterns).
- Revision cap: stop after **3 consecutive CHANGES_REQUESTED** on the same artifact, escalate to the owner, never auto-approve; BLOCKED escalates immediately (`rules/governance.md` and every governed loop).
- Spawn tool: every live instruction names the **Agent tool**. Parallel review is several Agent calls in one message, and the most severe verdict wins.

**Adopter impact**: `/aod.update` does not delete files, so `docs/guides/DOWNSTREAM_UPDATE.md` opens with "Release Notes — v4 cleanup (Feature 219)": files safe to delete, files to review first, and the `skill.md` → `SKILL.md` rename snippet. `docs/architecture/**` is `user`-owned, so edits to these docs fix this repo only.

See [plan.md](../../../specs/219-remove-dead-scaffolding/plan.md) + [spec.md](../../../specs/219-remove-dead-scaffolding/spec.md) + [contracts/canonical-text.md](../../../specs/219-remove-dead-scaffolding/contracts/canonical-text.md). No new ADR and no new pattern. ADR-010 still records the original 10-line cap; ADRs are history under FR-033, so the 15-line value lives in the rule files and in this section.

### Feature 208: model-effort-config

**Delivered**: 2026-11-29 (PR #230, squash commit `a1f3293`; 55/55 tasks)

#### Components

| # | Component | Path | Category | Role |
|---|-----------|------|----------|------|
| C1 | Settings file | `aod.models.yaml` | `scaffold` (new manifest line) + `MANIFEST_ROOT_FILES` | Source of truth for agent settings |
| C2 | Template reference | `.aod/templates/aod.models.template.yaml` | `owned` (existing glob) | Template column; old side of D4 |
| C3 | Sync tool | `.aod/scripts/bash/models-sync.sh` | `owned` (existing glob) | Every parse, validate, read, write and report |
| C4 | `/aod.models` | `.claude/commands/aod.models.md` | `owned` (existing glob) | Conversational front end; calls C3 only |
| C5 | Update hook | `scripts/update.sh` (new function + preview/JSON edits) | `owned` | Pre-plan personalization + Model settings section |
| C6 | `/aod.update` | `.claude/commands/aod.update.md` | `owned` | Preview, `--yes`, offers |
| C7 | Maintainer test | `tests/unit/model_tiers.bats` | not shipped | D8 assertions on temp copies |

#### Data Flow

```mermaid
flowchart LR
  P[Person] -->|"/aod.models request"| C4
  P -->|edits| C1
  C4 -->|"--set / sync / --show --machine"| C3
  C3 -->|validate| C1
  C3 -->|rewrite model:/effort:| AG[".claude/agents/*.md"]
  C3 -->|Template column| C2
  subgraph update["/aod.update (C6) -> scripts/update.sh"]
    F[fetch] --> H["C5 aod_update_personalize_upstream"]
    H -->|"installed C3 --root upstream --skip-invalid --also adopter"| UA["fetched agents"]
    H -->|"stage_substitute"| UR["fetched personalized rules"]
    H -->|"--check / --offers --machine"| EV["UPDATE_MODELS_EVENTS"]
    H --> PL[plan / compare] --> V[validate] --> S[stage] --> PR[preview + Model settings] --> AP[apply]
  end
  EV --> PR
  PR -->|offers| C6Q["C6 asks: all / none / pick"] -->|"--set"| C3
```

#### Tech Stack

bash 3.2 + awk + sed + cmp; bats-core for tests; Markdown slash commands. No new dependencies (code-economy rungs 3 to 5).

#### Delivered State

- **Single writer.** `models-sync.sh` is the only thing that writes the `model:` and `effort:` frontmatter lines. `/aod.models` calls it and never edits `aod.models.yaml` or an agent file itself. The frozen CLI is [contracts/models-sync-cli.md](../../../specs/208-model-effort-config/contracts/models-sync-cli.md): modes `sync [<agent>]`, `--check`, `--show`, `--set <agent> <model|effort> <value>`, `--offers <old> <new>`; options `--root`, `--config`, `--skip-invalid`, `--also`, `--machine`. Exit codes: 0 ok, 1 `--check` found events, 2 usage, 3 settings file refused, 4 agents dir or target agent file refused.
- **Allowed values.** Model: `opus`, `sonnet`, `haiku`, `fable`, `inherit`. Effort: `low`, `medium`, `high`, `xhigh`, `max`. Pinned IDs (`claude-*`) are refused. No tier choice is blocked or warned about (FR-010).
- **Write safety.** Two passes, all-or-nothing: pass 1 validates the settings file, the directories and every target agent; pass 2 writes through `mktemp` + `cp -p` + truncating redirect + `mv`. A symlinked `.claude` or `.claude/agents`, an agents dir whose physical path is outside `--root`, and symlinked leaf files are refused. The parser is one POSIX `awk` program (macOS awk, mawk, busybox awk), never `eval`s or sources input, and shows values read from files or env in `[A-Za-z0-9._-]` capped at 64 characters (security fix F-1, Wave 3).
- **Update hook.** `aod_update_personalize_upstream` runs once between `aod_update_fetch` and `aod_update_plan` and edits only the fetched copy under the run dir, in dry-run too. It pre-fills placeholders in fetched `personalized` files (so an already-substituted adopter compares equal) and runs the adopter's **installed** `models-sync.sh` three times: `--check` on the adopter tree, `sync --skip-invalid` on the fetched agents, and `--offers` between the old and new template references. Every return code becomes a `[models]` event, never an abort. Agent files whose only difference is frontmatter `model:`/`effort:` move from the owned-changes list into a "Model settings" preview section; every differing key gets a row. Events also reach JSON `warnings[]` (`schema_version` stays `1.0`). Routing is frozen in [contracts/update-preview.md](../../../specs/208-model-effort-config/contracts/update-preview.md). Full flow in [downstream-update-architecture.md](downstream-update-architecture.md#personalize-phase-feature-208).
- **Consistency guard.** `scripts/extract.sh` Step 0b refuses to ship (exit 2), in `--dry-run` too, when `aod.models.yaml` is not byte-identical to `.aod/templates/aod.models.template.yaml` or when `models-sync.sh --check` reports any event. `make models-sync` and `make models-check` wrap the tool for maintainers.
- **Manifest.** `aod.models.yaml` is a root-level `scaffold` file (next to `.env.example`, `.extractignore`, `.gitignore`): copied when missing, never overwritten once present (a dangling symlink counts as present). `update.sh` already copied scaffold files only when missing; the manifest header comments that called this "deferred to PRD 129b" were corrected.
- **Side fix.** `aod_template_json_escape` (`template-json.sh` and the `sync-upstream.sh` fallback) now drops control bytes other than TAB and LF, so its output is always a valid JSON string.
- **Tests.** `tests/unit/models_sync.bats` (154 cases), `tests/integration/update-models.bats` (53), rewritten `tests/unit/model_tiers.bats` (9, temp copies only). Final regression set: 1171 pass, 22 fail, 6 skip across 54 suites; all 22 failures match the main baseline.

**Adopter impact**: the first `/aod.update` that carries this feature installs `aod.models.yaml` with template values and adds `effort:` to every agent. From then on, changes made through `/aod.models` survive updates, and a new template default is offered only for a key the person hasn't changed. Walkthrough: [docs/guides/MODEL_EFFORT_CONFIG.md](../../guides/MODEL_EFFORT_CONFIG.md).

See [plan.md](../../../specs/208-model-effort-config/plan.md) (D-A..D-F) + [spec.md](../../../specs/208-model-effort-config/spec.md) + [data-model.md](../../../specs/208-model-effort-config/data-model.md). No new ADR: [ADR-014](../02_ADRs/ADR-014-per-agent-model-tiering-alias-convention.md) carries Amendment 2026-11-29 (settings file, `effort:`, corrected resolution order). No new pattern: one person-owned settings file applied to a fetched tree before compare is a single instance, below the Rule of Three.


### Feature 225: propagate-upstream-deletions

**Delivered**: 2026-11-30 (PR #237, single-PR mode, merged at `/aod.document` closeout; 44/44 tasks; CI green at `52cee75`). Plan signed 2026-11-29 (PM + Architect APPROVED_WITH_CONCERNS); final checkpoint CP-W4 APPROVED_WITH_CONCERNS (0 CRITICAL/HIGH/MEDIUM).

**Components**:

| Component | Location | Category / ships? | Responsibility |
|-----------|----------|-------------------|----------------|
| Retired-path list | `.aod/retired-paths.txt` | owned (new manifest line); shipped by Step 2b | Versioned (D-12), cumulative retirements with fingerprints |
| Retired library | `.aod/scripts/bash/template-retired.sh` (new) | owned (`.aod/scripts/bash/**`); ships | Parse and decide helpers (list below) |
| Updater integration | `scripts/update.sh` | owned; ships | `RETIRED_INTERNAL_DENY` (readonly, beside `USER_OWNED_GUARD`), `aod_update_plan_removals`, the Removals preview section, `_aod_update_apply_removals` / `_case_normalize` / `_prune` (return-based, D-18), the index hint, JSON `removals[]`, write counting, signal traps (D-13), cleanup and GC retention (D-16), restore hint |
| JSON envelope | `.aod/scripts/bash/template-json.sh` | owned; ships | `schema_version` read from the shell variable `AOD_TEMPLATE_JSON_SCHEMA_VERSION`, not exported (default `"1.0"`; D-4) |
| Maintainer helper and CI check | `scripts/retire-paths.sh` (new) | owned manifest line for PLSK coverage; **extract-excluded**, so it is not shipped (D-6) | Append mode (`--commit` or paths, `--kit`) writes the header and entries. `--check` runs parse plus the contradiction check |
| bash 3.2 test runner | `tests/run-225-bash32.sh` (new) | `tests/**`; not shipped | Runs the #225 suites inside `bash:3.2` (Docker). Used by CI and maintainers (W-4) |
| Ship step | `scripts/extract.sh` Step 2b; `.extractignore` | owned / PLSK | `copy_file` for the list beside the manifest. A `scripts/retire-paths.sh` line under "Maintainer-only scripts" |
| CI | `.github/workflows/manifest-coverage.yml` | owned | `--check` step in the existing `bash:3.2` container job. New job `retired-paths-bats` (D-10) |
| Command | `.claude/commands/aod.update.md` | owned; ships | Step 2: removals-only runs reach confirmation; review lists are relayed (FR-028) |

The `template-retired.sh` helpers:

- **Parsing**: `aod_retired_parse` validates the header and every line, then emits records.
- **Presence**: `aod_retired_dir_has_leaf` is the D-14 listing primitive. `aod_retired_present` implements PD-4.
- **Hashing**: `aod_retired_sha256_file` and `aod_retired_sha256_stdin`, both errexit-safe.
- **Decisions**: `aod_retired_fp_match`, `aod_retired_more_protective`, `aod_retired_ancestors_ok` (below-root walk, N5), and `aod_retired_is_guarded` (folded guard/deny/`.git` match, shared by row 3 and the helper's `--check`).
- **Folding**: `aod_retired_fold` (`LC_ALL=C tr 'A-Z' 'a-z'`); `aod_retired_parent` (`.` for a top-level path, R3-1).
- **API gate**: `AOD_RETIRED_API=1`; `update.sh` disables removals with one warning when the library is missing or the API differs (D-2, N-8).

**Data Flow**:

```mermaid
flowchart TD
  F[aod_update_fetch<br/>depth=1 kit clone] --> P[aod_update_plan<br/>copy ops, unchanged]
  P --> R[aod_update_plan_removals<br/>header gate D-12 → N>1: disable + warn<br/>parse → halt exit 1 on bad entry<br/>FR-009 folded flip check → halt exit 1<br/>decide rows 1-9 → UPDATE_REMOVALS]
  R --> V[aod_update_validate<br/>guards see copy ops only]
  V --> S[aod_update_stage]
  S --> W[_aod_update_count_writes<br/>+ remove + case-normalize]
  W -->|writes=0| U[Already up to date<br/>+ review list if any → exit 0]
  W -->|writes>0| PV[preview: categories + Removals + models]
  PV -->|dry-run / non-TTY / CI| D[exit 0, nothing written]
  PV -->|confirm or --yes| A1[apply: copies]
  A1 --> A2[removals: mv → quarantine, type check, re-hash,<br/>ln-restore + -ef check if mismatch, else → kept/]
  A2 --> A3[case normalize: re-read dirent,<br/>two-step mv]
  A3 --> A4[prune: rmdir upward, deepest first]
  A4 --> A5[version pin LAST]
  A5 --> H[git index hint, done]
```


#### Delivered State

- **Decision table.** FR-004's nine rows ship as planned, with two amendments: PD-4 presence (`-e`/`-L` **and** the exact leaf in the parent listing, so an already-normalized alias on APFS is absent) and the row 5 `user`/`ignore` counterpart rule (CP-W3 Ruling 1, PM-acknowledged): a case alias whose live counterpart is `user` or `ignore` is reviewed, not renamed. Only row 8 (`owned`, regular file, fingerprint match, writable parent) removes anything.
- **Quarantine.** Removal is `mv` to `$UPDATE_RUN_DIR/pending/<path>`, type check, re-hash, then `mv` to `removed/` on a match. A mismatch restores with `ln` plus a `[ path -ef q ]` post-check; any restore failure moves the bytes to `kept/`. `removed/` therefore holds only fingerprint-verified kit bytes. Cleanup and GC never delete a run dir whose `kept/` or `pending/` holds an entry.
- **Case rename.** Two steps through `.aod-case.<hex>` in the same directory. Step 4 uses `mv -n` with post-checks; step 5 takes the new name with `ln -n` plus `-ef` and type checks (atomic EEXIST), falling back to `mv -n` only where hard links are unavailable (CP-W3 L-4; this tightens the plan's plain `mv`). An interrupted rename names the temp path on fd 9, in JSON mode too (CP-W3 M-1).
- **Prune.** `rmdir` only, deepest first, stopping at the root, a symlinked dir, a folded prefix of a live upstream path, or the first failure.
- **Return-based apply and signals.** No `exit` inside `aod_update_apply`; the pin-write rc is captured correctly (N-3, a pre-existing bug where a failed pin reported success). `INT`/`TERM`/`HUP`/`PIPE` exit 128+n and preserve the run dir. Hints go to fd 9 (`exec 9>&2`), so they survive JSON apply's redirect. The `git mv` index hint also prints on a pin failure (CP-W3 L-3) and goes to fd 9 in JSON mode (final review).
- **JSON.** `schema_version` `1.1`, `removals[]`, `removed` counts per category bucket, `warnings[]` strings for disabled or skipped removals. No new `action` values, no new exit codes (list errors and the FR-009 flip halt with exit 1).
- **Seed and helper.** `.aod/retired-paths.txt` holds 37 entries (the #219 deletions/renames, seeded with `--commit dfd23cc`; hashes cross-checked against kit `f8bc175` in `tests/fixtures/225/seed-f8bc175.sha256`). `scripts/retire-paths.sh` append mode fails closed if a rewrite would drop an existing entry (economy gate finding 8); `--check` reports `OK: 37 entries` in CI.
- **Untouched.** `template-git.sh`, `template-substitute.sh` (FR-026) and the `Makefile` (W-4) have empty diffs against `main`.
- **Tests.** 8 suites, 250 cases: `tests/unit/template-retired.bats` (81), `tests/unit/retire-paths-helper.bats` (38), `tests/integration/225-apply-safety.bats` (42), `225-decision-table.bats` (46), `225-preview-json.bats` (20), `225-case-rename.bats` (13), `225-pre219-fixture.bats` (8), `225-old-updater-compat.bats` (2). Release evidence on `cf6895d`: macOS `/bin/bash` 3.2 on APFS 242/0 fail/6 skip (all case-sensitive-only) and Linux `bash:3.2` container 242/0 fail/19 skip (locale, root, case-insensitive-only, zsh), both with SC-001 counts asserted in-test (macOS 30 removed / 1 case-normalized / 3 modified / 2 user / 1 scaffold; Linux 31/0/3/2/1). CI `retired-paths-bats` green at `52cee75`.

**Known limits (documented, not fixed)**: filesystems without hard links send raced edits to `kept/`; sticky-bit or `uchg` parents pass the `-w` check, and a failed removal `mv` is fatal (FR-016), so the run retries until cleared; a retired path below a separate mount loses `mv` atomicity; directories emptied by a run that failed part-way are not pruned by the rerun. No CI leg runs on a case-insensitive filesystem, so the macOS run is a manual release gate for changes to the case-handling paths (CP-W4 L-3, follow-up).

**Adopter impact**: the first `/aod.update` that carries #225 installs the new updater and removes nothing; the second applies removals (run twice, FR-031). Only unmodified `owned` kit files are removed, into a recoverable quarantine; everything else is listed under "needs your review". Walkthrough: [DOWNSTREAM_UPDATE.md § Removals](../../guides/DOWNSTREAM_UPDATE.md#removals). Full flow: [downstream-update-architecture.md § Removals Phase](downstream-update-architecture.md#removals-phase-feature-225).

See [plan.md](../../../specs/225-propagate-upstream-deletions/plan.md) (§0-§10, D-1..D-18, deliver errata) + [spec.md](../../../specs/225-propagate-upstream-deletions/spec.md) + [data-model.md](../../../specs/225-propagate-upstream-deletions/data-model.md) + [contracts/](../../../specs/225-propagate-upstream-deletions/contracts/). New ADR: [ADR-016](../02_ADRs/ADR-016-fingerprint-gated-template-retirement.md). No new pattern: quarantine-verify-restore and the fd 9 hint channel each have one instance, below the Rule of Three.

### Feature 209: native-enforcement

**Delivered**: 2026-12-05 (PR #240, single-PR mode, merged at `/aod.document` closeout; 63/63 tasks). New ADR: [ADR-017](../02_ADRs/ADR-017-native-enforcement.md). No new pattern: the fail-closed / fail-open hook split and the reviewer-proposes / main-session-applies revision flow each have one instance, below the Rule of Three.

Source: [specs/209-native-enforcement/plan.md](../../../specs/209-native-enforcement/plan.md) (PM + Architect approved with concerns, 2026-12-04).

#### Components

```mermaid
flowchart LR
  subgraph Frontmatter["Agent frontmatter (owned, ships)"]
    RG[reviewer-guard.sh<br/>PreToolUse, 4 reviewers<br/>onFailure: block]
    RC[return-check.sh<br/>Stop→SubagentStop, 13 agents]
  end
  subgraph Settings["settings.json (user|, via snippet)"]
    DG[deploy-guard.sh<br/>PreToolUse Bash]
    HG[heal-merge-guard.sh<br/>PreToolUse Bash<br/>onFailure: block]
    BR[worktree.baseRef: head]
  end
  LIB[.claude/hooks/lib/aod-hook-lib.sh<br/>scanner · jq gate · trap · watchdog]
  RG --> LIB
  DG --> LIB
  HG --> LIB
  DG --- PAT[deploy-patterns.default owned<br/>deploy-patterns.local user|]
  subgraph Tools[".aod/scripts/bash (owned)"]
    WM[worktree-merge.sh]
    AR[apply-revision.sh]
    RR[repro-run.sh]
    EC[enforcement-check.sh]
  end
  BUILD[/aod.build/] --> WM
  BUILD --> RR
  BUILD --> EC
  PLAN[/aod.plan, /aod.run/] --> EC
  UPD[update.sh] --> EC
  REV[/aod.define, project-plan, tasks, deliver/] --> AR
  RP[scripts/retire-paths.sh --also-hash] --> RPT[.aod/retired-paths.txt]
```

| Component | Path | Kind | Ships | Story |
|---|---|---|---|---|
| Hook library | `.claude/hooks/lib/aod-hook-lib.sh` | sourced bash 3.2 | owned (`.claude/hooks/**`) | US-1, US-6 |
| Reviewer guard | `.claude/hooks/reviewer-guard.sh` | frontmatter PreToolUse | owned | US-1 |
| Return check | `.claude/hooks/return-check.sh` | frontmatter Stop | owned | US-2 |
| Deploy guard | `.claude/hooks/deploy-guard.sh` + `deploy-patterns.default` | settings PreToolUse | owned; `.local` is `user|` | US-6 |
| Heal-merge guard | `.claude/hooks/heal-merge-guard.sh` | settings PreToolUse | owned | US-6 |
| Settings snippet | `.claude/hooks/settings-snippet.json` | data (printed by the notice) | owned | Cross-cutting |
| Merge-back | `.aod/scripts/bash/worktree-merge.sh` | CLI | owned | US-3 |
| Revision helper | `.aod/scripts/bash/apply-revision.sh` | CLI | owned | US-1 (D-2) |
| Repro runner | `.aod/scripts/bash/repro-run.sh` | CLI | owned | US-1 (D-3, FR-043) |
| Enforcement check | `.aod/scripts/bash/enforcement-check.sh` | CLI | owned | Cross-cutting (D-7) |
| Retire helper extension | `scripts/retire-paths.sh --also-hash` | maintainer CLI | PLSK-only | US-5 (D-8) |
| Rename gate | `tests/unit/skill-rename-gate.test.sh` | test | PLSK-only | US-5 |

#### Data Flow

**Reviewer tool call**:
1. Claude Code runs the reviewer guard with JSON on stdin.
2. The guard arms its trap, checks for `jq`, and reads `tool_name` and `agent_type`.
3. It classifies the call:
   - Read-class tools pass.
   - Write must match the agent's own D-1 basename and canonicalize into `<root>/.aod/results/`.
   - Bash runs through the scanner; every segment must match the allowlist.
   - Anything else is blocked.
4. The guard exits 0 to allow, or prints the reason to stderr and exits 2. A crash or timeout blocks too (`onFailure`).

**Agent return**:
1. On `SubagentStop`, the return check reads `last_assistant_message`.
2. It counts the lines (≤ 15) and finds the `DETAILS:` line.
3. It resolves the path against the git root of `cwd`, which is the worktree for isolated writers, and requires an existing file under `.aod/results/`.
4. On a pass it exits 0. Otherwise it exits 2 with a reason, and the agent rewrites its return.

**Concurrent-writer wave (`/aod.build` Step 4)**:
1. **Classify**: decide whether the wave holds two or more writers in one message.
2. **Prepare**:
   - Reroute any untagged reviewer task (U-7).
   - Commit and record `BASE_SHA`.
3. **Spawn**: send each writer with `isolation: "worktree"` and a prompt that holds:
   - the pin as its first action,
   - its per-task results name,
   - "no `tasks.md` / `.aod` state",
   - "one git command per Bash call",
   - the rule Reads.
4. **Merge back**: for each writer that reported success, in task order, run `worktree-merge.sh`:
   1. Verify the pair.
   2. Check for forbidden paths.
   3. Copy the results files out.
   4. Commit in the worktree.
   5. Check ancestry.
   6. `merge --no-ff`.
   7. Remove the worktree and delete the branch.

   Any non-zero exit halts the wave, and the worktree is kept.
5. **Test**: run the wave's tests in the main checkout, then the post-wave tester.
6. **Mark**: the main session marks `[X]`.
7. **Commit**: the wave commit runs classify only if `scripts/check-extract-coverage.sh` exists, then pushes.

**Revision**:
1. The reviewer writes `.aod/results/{agent}[-suffix].revision.md` with target blocks.
2. The main session runs `apply-revision.sh --dry-run` and shows the diffs.
3. After confirmation, or `--yes` under `--autonomous`, it runs `apply-revision.sh --yes`.
4. The reviewer re-reviews.

**REPRO REQUEST**:
1. The reviewer writes the request into its results file.
2. The main session displays the commands and runs `repro-run.sh`. Scratch copy is the default; `--in-place` is opt-in.
3. The script records porcelain and HEAD before and after, and exits non-zero on a mutation.
4. The main session continues the reviewer with the output, one round only. Under `--autonomous` it logs and skips.

**Update notice**:
1. `update.sh` finishes `aod_update_apply` (or takes the no-op path).
2. It calls `enforcement-check.sh --notice`.
3. If any settings item is missing, the check prints the snippet from `.claude/hooks/settings-snippet.json`.
4. JSON mode gets an `enforcement` object.

### Feature 210: prompt-audit

**Delivered**: 2026-12-21 (PR #242, single-PR mode; 48/48 tasks). Prompt and markdown only: no runtime code, no new shipped script, no new component. No new ADR and no new pattern.

- **Anti-rationalization tables removed** from 17 command/skill files; every row has a ledger disposition (`specs/210-prompt-audit/ledger/`). The F158 convention is retired (see Feature 158 above and 03_patterns).
- **Tier A directive emphasis** cut from 143 to 65 by a `claude-api` prompt-audit pass; self-limiting review asks outside `code-reviewer.md` were deferred to follow-ups.
- **Flag parse**: the 12 `--autonomous` / `--revision` parse bodies are one sentence each; the convention lives in `docs/standards/CLAUDE_MD_ORGANIZATION.md`.
- **code-reviewer §5**: one total four-verdict mapping, confidence on every finding. WARNING gives `APPROVED_WITH_CONCERNS`, so the Economy Gate still reports over-build as FINDINGS. `STATUS:` enum and the ADR-010 return shape are unchanged.
- **Always-loaded layer** (CLAUDE.md + the 6 unscoped rules): 21,178 B -> 16,193 B (-23.5%). The unconditional session-start read is gone; Triad guide and constitution reads are conditional in `.claude/rules/context-loading.md`.

See [plan.md](../../../specs/210-prompt-audit/plan.md), [metrics.md](../../../specs/210-prompt-audit/metrics.md) and [contracts/code-reviewer-verdict.md](../../../specs/210-prompt-audit/contracts/code-reviewer-verdict.md).

### Feature 215: delivery-cost-row

#### Components

| Component | Path | Role |
|---|---|---|
| Cost script | `.aod/scripts/bash/delivery-cost.sh` | CLI. Prefilter with family closure, parallel line_view map, one jq reduce, pricing, rounds drafting, settings, then prints the block ([contracts/delivery-cost-cli.md](../../../specs/215-delivery-cost-row/contracts/delivery-cost-cli.md), [contracts/cost-block.md](../../../specs/215-delivery-cost-row/contracts/cost-block.md)). |
| Price table | `.aod/model-prices.json` | Rates per model id plus `as_of`, `source`, `zero_cost` ([contracts/model-prices.md](../../../specs/215-delivery-cost-row/contracts/model-prices.md)). |
| Tracker script | `.aod/scripts/bash/tracker-mark-done.sh` | US-5 Status-cell edit. It prints a unified diff in dry-run and applies with `--apply` ([contracts/tracker-mark-done-cli.md](../../../specs/215-delivery-cost-row/contracts/tracker-mark-done-cli.md)). |
| Template | `.aod/templates/delivery-template.md` | Delivery Metrics gains 5 rows: Tokens, Cost, Review rounds, Settings, Cost coverage. |
| Deliver skill | `.claude/skills/aod-deliver/SKILL.md` | Step 2: run the script and add the D-8 prompt. Step 7: 2 rows. Step 11c item 4: 5 rows. Also edits the 1-line Step 6 summary in `.claude/commands/aod.deliver.md`. |
| Document command | `.claude/commands/aod.document.md` | New `## Step 5a: Mark the Loop Row Done` between Step 5 and the single-mode block marker that opens Step 5b. Step 5's "proceed to Step 6" pointers become "proceed to Step 5a". Both Flow lines and the single-mode IMPORTANT line name Step 5a (C-1). |
| Tests | `tests/unit/delivery-cost.test.sh`, `tests/unit/tracker-mark-done.test.sh`; small committed fixtures under `tests/unit/fixtures/delivery-cost/` (round notes) and `tests/unit/fixtures/tracker-mark-done/` (planning doc); transcript fixtures generated at run time | Unit tests, a canary test and round fixtures. |

#### Data Flow

```mermaid
flowchart LR
  A[deliver skill Step 2] -->|--branch B --at-deliver| S[delivery-cost.sh]
  H[owner, by hand] -->|--branch B [--until T]| S
  S --> PF1[prefilter: branch string, date floor, xargs -P]
  S --> PF2[prefilter: PRD file name, date floor]
  PF1 & PF2 --> FAM[close over session families by path]
  FAM --> MAP[parallel map: assistant lines -> jq line_view records, stderr suppressed]
  MAP --> J[one jq reduce: cwd guard, cut-off, Define match, dedupe by id with field-wise max]
  J --> PR[price: model-prices.json]
  S --> R[rounds: PRD and specs/NNN-*/ frontmatter *_signoff notes]
  S --> M[settings: models-sync.sh --show --root]
  PR & R & M --> OUT[5-row markdown block on stdout]
  OUT --> P[D-8 prompt: confirm or correct]
  P --> C7[Step 7 issue comment: Tokens + Cost rows]
  P --> C11[Step 11c delivery.md: 5 rows]
```

#### Delivered State

**Delivered**: 2026-12-21 (PR #262, single-PR mode; 42/42 tasks). Plan signed 2026-12-21 (PM + Architect APPROVED_WITH_CONCERNS); architect final review APPROVED (round 2). The Components and Data Flow above are the plan-time design, and the architecture landed as planned. No new dependencies.

- **As planned.** Every plan mechanic held at the final review: P-1 to P-9, mechanics 1 to 10, spike-gate revisions RB-1 to RB-15 and checkpoint concerns C-1 to C-8. The cut list went unused: effort seen (P-6), the AC-2.3 checkpoint verdicts and the US-5 tracker step all shipped. Checkpoint verdicts are read from the contents of local `.aod/results/*` checkpoint files, never from their names; when none is readable, the row says `checkpoints: not captured`.
- **Pricing.** Haiku 5.5 is tiered at 100K prompt tokens (T004), so a table entry may carry an optional `long_context` block, which is priced rather than flagged. The USD figure is marked incomplete (`≥`, each cause named once) for unpriced model ids, non-standard speed, web search, non-message iterations and a failed scan batch. The table itself is validated (`as_of` exactly `YYYY-MM-DD`, numeric rates). A bad table gives `not captured: price table invalid`, and the token figures still print.
- **Sanitized values** (final review, security F-1 to F-3). A model id reaches the block only as `<synthetic>` or as a whole-string match of `[A-Za-z0-9][A-Za-z0-9._:-]{0,63}` with an optional `@YYYYMMDD`, so a crafted id cannot add a line. Effort values come from a closed list, artifact labels and settings names are cut to `[A-Za-z0-9._-]`, and `gh` PR numbers must be numeric.
- **Deliver integration.** Skill Step 2 runs the script once with `--at-deliver` and asks one confirm-or-correct question. The prompt count is 1 with transcripts, 2 without, and none under `--autonomous`, where rounds are marked `[derived, unconfirmed]` (SC-004). Step 7 posts the Tokens and Cost rows on the issue, and Step 11c writes all five rows into `delivery.md`. If the script is missing, fails or prints nothing, every row reads `not captured: delivery-cost.sh unavailable` (Settings: `settings not captured: delivery-cost.sh unavailable`), and deliver carries on.
- **Golden re-pin (D-3).** The five `delivery-doc-render` snapshots were regenerated. The new baseline in `specs/215-delivery-cost-row/baseline/delivery-render-golden/` differs from #182's only in the five new rows (W-1), and the pins in `pr-cycle-contracts.test.sh` and `deliver-references.bats` point at it.
- **Tracker step.** `/aod.document` Step 5a runs `tracker-mark-done.sh` as a dry run and shows the diff. It then applies the edit with `--apply --expect-sum`, after confirmation or directly under `--autonomous`, and commits `docs(NNN): mark loop done in <tracker>`. The write goes through `mktemp` in the target directory and then `mv`; symlinked trackers are skipped. Step 5b and Step 6 are unchanged (FR-036).
- **CI and shipping.** Both suites run in the `enforcement-tests-bash32` job of `manifest-coverage.yml`. That job now symlinks `/bin/bash`, because the suites call it by path and the Alpine image keeps bash in `/usr/local/bin`. The manifest gains `owned|.aod/model-prices.json`, and `extract.sh` Step 2b copies the file. The scripts and tests were already covered by existing globs.
- **Measured.**
  - SC-002: the script and an independent hand `jq` count agree to 0.000% on every token class, for #210, #209 and #208.
  - SC-008: 9.0 s end to end at deliver. Hand runs on a heavily loaded machine took 13 to 18 s, almost all of it in the two prefilter scans.
  - Worktree writers are counted, because subagent lines carry the parent session's `gitBranch`: 0 unattributed subagent lines on #208, #209, #210 and #215.
  - SC-006: the cost baselines for #208 to #210 are in `docs/planning/aod-v4-refresh.md`.
  - Tests: `delivery-cost.test.sh` 471/0 and `tracker-mark-done.test.sh` 87/0, on macOS `/bin/bash` 3.2 and in `bash:3.2`; `delivery-doc-render` 30/30; `deliver-references.bats` 8/8; `pr-cycle-contracts` 197/1, and that one failure is also present on `main`.

**Known limits (documented in [AOD_LIFECYCLE.md](../../guides/AOD_LIFECYCLE.md), not fixed)**:
- A PRD written only through Bash is not detected as Define.
- Define sessions are matched on `main` only.
- `gitBranch` is recorded per checkout, so two sessions that share one checkout both count against whichever branch is checked out. Use worktrees for parallel work.
- Transcripts expire after `cleanupPeriodDays`; after that, a figure cannot be recomputed.
- The in-deliver figure stops at deliver's metrics capture, so a later hand run at the close commit gives a larger total.

Deferred follow-up (C-3): for SC-008 headroom, narrow the prefilter `find` to the project dirs encoded from the guard roots, with a full-root fallback.

**Adopter impact**: the script, price table, delivery template, deliver skill and document command are all `owned`. After the `/aod.update` that carries #215, every `delivery.md` gains the five-row cost block. Without `jq` or local transcripts, the rows read `not captured` and deliver carries on. Step 5a does nothing unless `docs/planning/` holds a table with `Issue` and `Status` columns and a `#N` row. `/aod.update` overwrites local edits to `.aod/model-prices.json`. Guides: [AOD_LIFECYCLE.md § Comparing Features](../../guides/AOD_LIFECYCLE.md#comparing-features), [MODEL_EFFORT_CONFIG.md](../../guides/MODEL_EFFORT_CONFIG.md).

See [plan.md](../../../specs/215-delivery-cost-row/plan.md) + [spec.md](../../../specs/215-delivery-cost-row/spec.md) + [data-model.md](../../../specs/215-delivery-cost-row/data-model.md) + [contracts/](../../../specs/215-delivery-cost-row/contracts/). No new ADR: research.md and plan.md (P-1 to P-9, D-2) already record the choice of local transcripts as the data source and the field-wise-max dedupe. The script is read-only and isolated, so a later change of source needs no migration. No new pattern: content-blind reading of Claude Code's local files has two instances (this script and `enforcement-check.sh`), below the Rule of Three.

### Feature 211: consolidate-define

**Delivered**: 2026-12-22 (PR #263, single-PR mode: `/aod.document` does the merge; 43/43 tasks). Plan signed 2026-12-21 (PM + Architect APPROVED_WITH_CONCERNS); architect final review APPROVED_WITH_CONCERNS. A prompt and docs change: no new script, dependency or service.

`/aod.define` now produces the PRD and spec.md in one pass, with one review and one owner acceptance. The separate spec step is retired, and Plan starts from the approved pair.

#### Components

| Component | Path | Role |
|---|---|---|
| Define command | `.claude/commands/aod.define.md` | Rewritten. Issue and state routing (S0 to S8), PM self-check, review loop, sign-offs, owner acceptance, report. |
| Define skill | `.claude/skills/aod-define/SKILL.md` | Rewritten. Type inference, research, drafting of both files, spec quality checks. |
| Full PRD template | `.claude/skills/aod-define/references/full-prd-template.md` | New. Read only for Infrastructure PRDs or `--full`. |
| Plan pickup | `.claude/skills/aod-plan/SKILL.md`, `.claude/commands/aod.{plan,project-plan,tasks}.md` | `/aod.plan #NNN` takes the branch name from `specs/{NNN}-*/` and stops when the pair is not approved. `/aod.project-plan` returns spec defects to Define. `/aod.tasks` writes the timeline estimate. |
| Orchestrator | `.claude/skills/aod-run/SKILL.md` and its `references/` | The `spec` substage is a check of the pair, not a skill call. A return rule covers every way Define can end. *Replaced by Feature 214: there are no substages, and `run-stage-check.sh` checks Define.* |
| Governance text | `.aod/memory/constitution.md` 1.1.0, `.claude/rules/governance.md`, Triad agent files, `docs/standards/TRIAD_COLLABORATION.md` | Sign-offs, vetoes and tiers for the new Define. |
| Retired | `/aod.spec`, the `aod-spec` skill, `create-new-feature.sh` | Removed, and listed in `.aod/retired-paths.txt`. |

#### Data Flow

```mermaid
flowchart TD
  A["/aod.define topic or #NNN"] --> R{state on disk<br/>first match, S0 to S8}
  R -->|new, resume or revision| D[aod-define skill<br/>research, PRD + spec.md, quality checks]
  R -->|approved, not accepted| O
  R -->|accepted| N["Next: /aod.plan #NNN"]
  D --> V[Review of the pair<br/>PM always<br/>Architect: Infrastructure PRD or Full tier]
  V -->|CHANGES_REQUESTED, 3 in a row at most| D
  V -->|approved| O{Owner}
  O -->|accept, or automatic in Light and autonomous runs| N
  O -->|request changes| D
  O -->|stop: nothing recorded| Z[Next run asks again]
  N --> P[aod-plan: approved pair?<br/>branch = specs directory name]
  P -->|no| A
  P -->|yes| PP[project-plan, then tasks]
  PP -->|spec finding from the architect| A
```

#### Delivered State

- **State lives in the files.** Routing reads the PRD and spec.md frontmatter, so a later session can continue from any point. Before an approved pair changes, Define removes `owner_acceptance` and sets spec.md's `pm_signoff` status to `null`; a run that stops early is then reviewed again, not accepted.
- **Frontmatter.** Each Define sign-off carries `rounds`, the number of rejected rounds before the verdict, computed and not judged. `owner_acceptance` is a top-level key in spec.md, and it is a record, not a sign-off: the Plan stage checks the sign-offs, not the acceptance.
- **Vetoes moved, none dropped.** Architect on the technical approach: from the PRD to plan.md. Architect on claims about the existing system: at Define for Infrastructure PRDs and under the Full tier, otherwise on plan.md. Team-Lead on the timeline: from the PRD to tasks.md.
- **Orchestrator reads Define from disk.** `/aod.run` does not use the governance cache for Define and the `spec` substage, because an approval cached before an owner's stop could hide a later rejection. The `spec` substage key and the run-state schema are unchanged. *Replaced by Feature 214: the `spec` substage is gone, and `run-stage-check.sh` checks Define from the files.*
- **Size.** The Define prompts went from 1,887 to 1,079 lines (42.8% fewer). A normal Feature run reads 782 of them.
- **Verified.** Two smoke runs of the real command, one interactive and one interactive plus autonomous, driven by the main session at the owner's request; the second included a live rejection and correction. 91 of 102 suites pass, and the same 11 fail as in the baseline taken before the change.

**Known limits**:
- Checked by reading or paper traces only, not run live: `/aod.plan #NNN`, spec-only from an older approved PRD, `/aod.run`, the return of a spec finding from `/aod.project-plan`, Infrastructure PRDs, BLOCKED, the three-round limit, and the Light and Full tiers. The full list is in [handoff.md](../../../specs/211-consolidate-define/handoff.md).
- `delivery-cost.sh` does not read `rounds` and counts the PRD and spec.md separately, so one rejected Define round shows as two in the total.
- The tier table in `aod-run/references/governance.md` still has the old Define and `spec` cells, with a note that the new gate supersedes them until #214. *Replaced by Feature 214: the tier table is current, without a `spec` substage.*

**Adopter impact**: run `/aod.update`, then use `/aod.define` where `/aod.spec` was used. Features in flight need no migration. The constitution is not updated for adopters, so the release note carries the change to apply by hand: [DOWNSTREAM_UPDATE.md § One-pass Define](../../guides/DOWNSTREAM_UPDATE.md#release-notes--one-pass-define-211).

See [plan.md](../../../specs/211-consolidate-define/plan.md) + [spec.md](../../../specs/211-consolidate-define/spec.md) + [data-model.md](../../../specs/211-consolidate-define/data-model.md) + [contracts/](../../../specs/211-consolidate-define/contracts/). No new ADR: spec D-1 to D-12 and the plan's "Decisions made in this plan" record the design choices, and the constitution's 1.1.0 Sync Impact Report records the governance change. No new pattern: the template file is another use of [On-Demand Reference File Segmentation](../03_patterns/README.md#pattern-on-demand-reference-file-segmentation) (ADR-002).

### Feature 212: consolidate-plan

**Delivered**: 2026-12-22 (PR #273, single-PR mode: `/aod.document` does the merge; 47/47 tasks). Plan signed 2026-12-22 (PM + Architect APPROVED_WITH_CONCERNS), tasks signed the same day by all three roles; architect final review APPROVED_WITH_CONCERNS. Mostly prompts and docs: no new shipped script, dependency or service.

`/aod.plan` now produces plan.md and tasks.md in one pass, with one review by the PM, Architect and Team-Lead and one owner acceptance. `/aod.project-plan` and `/aod.tasks` are retired. Where the sections above name them or describe two Plan reviews (#209, #211), they describe the state at their own delivery.

#### Components

| Component | Path | Role |
|---|---|---|
| Plan command | `.claude/commands/aod.plan.md` | Rewritten. Chooses the path (P0 to P9), runs `/aod.analyze` before the review, and holds the review loop, sign-offs, summary and owner acceptance. |
| Plan skill | `.claude/skills/aod-plan/SKILL.md` | Rewritten. Opens the branch and draft PR, withdraws approvals, drafts and revises plan.md, the design files and tasks.md. |
| Team-Lead format | `.claude/skills/aod-plan/references/team-lead-files.md` | New. Format of agent-assignments.md and feasibility-check.md. Read by the Team-Lead only. |
| Delivery-work check | `.aod/templates/rubrics/teamlead-review.md` section 5, `.claude/commands/aod.analyze.md` pass G | Tasks end where Build ends. A task that does the work of `/aod.deliver` or `/aod.document` is reported as HIGH. |
| Orchestrator | `.claude/skills/aod-run/SKILL.md` and its `references/` | `project_plan` calls `aod.plan`. `tasks` is a check of both files, and calls `aod.plan` only when the check fails. A return rule covers every way Plan can end. *Replaced by Feature 214: Plan is one stage without substages, checked by `run-stage-check.sh`.* |
| Scripts | `.aod/scripts/bash/setup-plan.sh`, `check-prerequisites.sh` | `setup-plan.sh` keeps an existing plan.md; before, it overwrote it. Messages name `/aod.plan`. |
| Reviewer rules | `.claude/hooks/reviewer-guard.sh`, REPRO REQUEST in `.claude/commands/aod.build.md` | The guard allows `SubagentHandback`, which delivers a reviewer's report in auto mode. A test file that a reviewer asks to run needs no confirmation only when it is tracked, unchanged and outside `.aod/results/`, and gets no further arguments. |
| Governance text | `.aod/memory/constitution.md` 1.2.0, `.claude/rules/governance.md`, Triad agent files, `docs/standards/TRIAD_COLLABORATION.md` | One Plan gate, signed by all three roles on both files. Gate counts: Light 5, Standard 6, Full 6. |
| Retired | `/aod.project-plan`, `/aod.tasks` | Removed, and listed in `.aod/retired-paths.txt`. |

#### Data Flow

```mermaid
flowchart TD
  A["/aod.plan #NNN"] --> R{"files on disk<br/>first match, P0 to P9"}
  R -->|"P0 to P2: names differ, no approved spec, tasks without a plan"| X["Stop, nothing changed"]
  R -->|"P3 to P6: revise, new, tasks only, resume"| D["aod-plan skill<br/>branch, plan.md, tasks.md"]
  R -->|"P7: PRD or spec changed"| K{"Owner:<br/>revise or keep"}
  R -->|"P8: approved, not accepted"| O
  R -->|"P9: accepted"| N["Next: /aod.build"]
  K -->|"revise, or automatic in autonomous runs"| D
  K -->|"keep: approvals stay"| O
  D --> G["/aod.analyze"]
  G --> V["One review of both files<br/>PM, Architect, Team-Lead in parallel<br/>Team-Lead also writes assignments and estimate"]
  V -->|"CHANGES_REQUESTED, 3 in a row at most"| D
  V -->|"spec finding"| F["/aod.define #NNN --revision"]
  V -->|"approved"| O{"Owner"}
  O -->|"accept, or automatic in Light and autonomous runs"| N
  O -->|"request changes"| D
  O -->|"stop: nothing recorded"| Z["Next run asks again"]
```

On P5 (plan.md approved, tasks.md not) the review covers tasks.md only, and plan.md keeps its text and sign-offs, unless the PRD or spec.md changed or a finding needs a change to plan.md. On Keep, the owner is asked to accept only when plan.md has no acceptance yet.

#### Delivered State

- **State lives in the files.** The path is chosen from the frontmatter of the PRD, spec.md, plan.md and tasks.md before anything is written. A run stopped at P0 to P2 leaves no commit, branch, PR, label or file change. Before an approved file changes, the `status` of its sign-offs is set to `null` and `owner_acceptance` is removed; a run that stops halfway is then reviewed again, not built.
- **A changed spec is noticed.** `planned_from` in both plan files holds a 12-character `git hash-object` fingerprint of the PRD and of spec.md, taken without their frontmatter. A new sign-off or acceptance does not change it, and an edit on the same day does. A file without the key counts as current, so older features need no migration.
- **Frontmatter.** When both files were reviewed, they carry the same three sign-offs and the same `rounds`. `owner_acceptance` stands in plan.md only. It is a record, not a sign-off: `/aod.build` does not require it.
- **Vetoes kept.** The Team-Lead now signs plan.md too, and writes the estimate before its verdict, so its timeline veto rests on it. Any role can return a spec finding, which goes to Define. An override passes the Plan review, but `/aod.deliver` refuses the feature until a fresh approval replaces it.
- **Orchestrator reads Plan from disk.** No gate of `/aod.run` reads the governance cache any more. The cache is still written and cleared until #214. Substage names and the run-state schema are unchanged. *Replaced by Feature 214: Plan has no substages, `/aod.run` no longer writes the cache, and the schema stays `1.0` with additive keys.*
- **Size.** The Plan prompts went from 1,037 to 850 lines (18.0% fewer) but from 8,200 to 9,799 words (19.5% more). The target of 675 lines is missed. A run without rejections uses 3 reviewer runs instead of 6.
- **Verified.** Live runs on scratch features: new plan, stop and resume, Keep and Revise after a changed spec, tasks only on an old plan.md, autonomous, and the stops. 92 of 103 suites pass, and the same 11 fail on the same assertions as in the baseline taken before the change. New suite: `tests/unit/plan_scope.test.sh`, in the `enforcement-tests-bash32` CI job.

**Known limits**:
- Checked by paper traces only, not run live: `/aod.run` through the new Plan, BLOCKED and overrides, the three-round limit, and a spec finding from a reviewer. The reworded question after a changed spec was read, not run. *Replaced by Feature 214 for `/aod.run`, whose loop it rewrote.*
- `/aod.build` does not notice that the PRD or spec.md changed after planning (suggested for #213).
- `delivery-cost.sh` counts plan.md and tasks.md separately, so one rejected Plan round shows as two in the total (#265).
- The open points for #213, #214 and #265 are in [handover.md](../../../specs/212-consolidate-plan/handover.md).

**Adopter impact**: run `/aod.update`, then use `/aod.plan` where `/aod.project-plan` or `/aod.tasks` was used. A half-planned feature continues with `/aod.plan #NNN`. The constitution and a few other files are not updated for adopters, so the release note carries the changes to apply by hand: [DOWNSTREAM_UPDATE.md § One-pass Plan](../../guides/DOWNSTREAM_UPDATE.md#release-notes--one-pass-plan-212).

See [plan.md](../../../specs/212-consolidate-plan/plan.md) + [spec.md](../../../specs/212-consolidate-plan/spec.md) + [data-model.md](../../../specs/212-consolidate-plan/data-model.md) + [contracts/](../../../specs/212-consolidate-plan/contracts/). No new ADR: the plan's "Decisions made in this plan" and the contracts record the design choices, and the constitution's 1.2.0 Sync Impact Report records the governance change. No new pattern: `planned_from` is the only use so far of a content fingerprint to notice a changed source document.

### Feature 213: streamline-build-gates

**Delivered**: 2026-12-23 (PR #281, single-PR mode: `/aod.document` does the merge; 46/46 tasks in 19 waves). Plan and tasks signed 2026-12-23 by all three roles (APPROVED_WITH_CONCERNS); Architect checkpoint after wave 9 APPROVED_WITH_CONCERNS after 2 reviews; final review by the code-reviewer and the security-analyst APPROVED_WITH_CONCERNS, reopened once at the owner's request and approved again on the fix. Mostly prompts and docs: two shipped scripts change, no new script, dependency or service.

`/aod.build` has one Architect checkpoint and one final review of the branch. Both block, in every tier. Where the sections above name the Security Scan step, the Economy Gate or their flags, they describe the state at their own delivery.

#### Components

| Component | File | Change |
|---|---|---|
| Build command | `.claude/commands/aod.build.md` | Rewritten ([build-gates.md](../../../specs/213-streamline-build-gates/contracts/build-gates.md)) |
| Final reviewer | `.claude/agents/code-reviewer.md` | Section "Final review of a branch": security, fit with spec and plan, code quality. Over-build and shortened safety checks are a WARNING at least |
| Second reviewer | `.claude/agents/security-analyst.md` | Joins the final review when the branch has a security-relevant change (`aod.build.md` defines it). The more severe verdict counts |
| Review record | `specs/{NNN}-*/build-review.md` | New ([review-record.md](../../../specs/213-streamline-build-gates/contracts/review-record.md)) |
| Protection of the record | `.aod/scripts/bash/worktree-merge.sh` | `build-review.md` joins the main-session files that a writer must not change (exit 5). A results file named after a reviewer is copied only from that reviewer |
| Checkpoint place | `aod-plan` skill, `team-lead-files.md`, `aod.plan.md` | One line in tasks.md, one in the assignments ([plan-and-run.md](../../../specs/213-streamline-build-gates/contracts/plan-and-run.md)) |
| Orchestrator stop | `.claude/skills/aod-run/SKILL.md` | "After Build completes" only |
| Reviewer commands | `.aod/scripts/bash/repro-run.sh` | `--confirmed` ([repro-confirmed.md](../../../specs/213-streamline-build-gates/contracts/repro-confirmed.md)) |
| Security skill | `.claude/skills/security/SKILL.md` | On demand only, 8 audit findings |
| Governance text | `.aod/memory/constitution.md` 1.3.0 | Principle IX: a pull request needs a passed security review, no longer a passed scan. The Build gate paragraph, the Build Review row in XI. Sign-offs, vetoes, tiers and gate counts unchanged |

#### Data Flow

```
Start:  sign-offs and planned_from -> resume state -> commit open changes
Waves:  tasks -> merge -> tests -> tester -> wave close
          after the checkpoint wave -> Architect -> verdict -> record
End:    task check -> design check (UI files only) -> audit command (dependency files only)
          -> code-reviewer over the whole branch (+ security-analyst: security-relevant change) -> verdict -> record -> summary
Verdict: rejected -> implementer fixes -> tests -> same reviewers; third time or blocked -> owner decides, or halt
Resume at a rejection: code changed -> review again; unchanged -> fix, or after three rejections or a block: owner decides (autonomous: fix, or halt again when blocked)
```

#### Delivered State

- **One review section, two gates.** `aod.build.md` has one section, "Reviews", for starting a reviewer, acting on its verdict and recording it. The checkpoint and the final review both use it. A rejection goes to an implementer, the tests run, and the same reviewers look again. After three rejections in a row, or a block, the owner decides: fix, override with a reason of at least 20 characters, or stop. An autonomous run halts there and overrides nothing. `/aod.run` goes on only after Build's `COMPLETE` signal, so a session that died at a review does not pass.
- **Checkpoint place.** After wave 2 by default, after the last wave in shorter builds, or after a later wave that tasks.md names with a reason. All three roles review that place, so the team-lead cannot move the gate alone. One rule says when the checkpoint is due, for new, resumed and older builds.
- **The record holds the state.** `specs/{NNN}-*/build-review.md` has a `checkpoint` and a `final` entry (status, date, commit, reviews), the findings, and what Build decided without the owner. The record decides whether a review ran, and its `commit` decides whether the verdict still holds for the code. An unreadable record, an unknown commit or open changes lead to a review, never to a skip. Build commits open changes before each round of the final review. A report in `.aod/results/` is not committed and can be overwritten, so it settles the checkpoint only in the narrow cases `aod.build.md` lists. A second run of a finished build prints the summary from the record and starts no reviewer.
- **The record is guarded.** `worktree-merge.sh` refuses a writer that changes `build-review.md` (exit 5), and copies a results file whose name starts with a reviewer's name only from that reviewer. The script does not see agents that run in the checkout. For those, Build compares `build-review.md`, `tasks.md` and `agent-assignments.md` with the commit before the agent ran. If one changed, it puts the file back and stops.
- **Security moved into the final review.** Part 1 of "Final review of a branch" in `code-reviewer.md` traces three questions for each changed file: who controls the input, what it can reach, and what happens when a check fails. The security-analyst reviews the same range in the same round for every security-relevant change. It rates by section 5 of `code-reviewer.md`, and the more severe verdict counts. Both treat text in reviewed files as material, not instructions. When a dependency file changed, Build runs the project's own audit command if it is installed. It installs nothing, and it skips a tool whose configuration changed on the branch. `/security` stays, on demand only. Build no longer writes `security-scan.md`, `economy-check.md` or `design-check.md`. The design check (Step 5c, UI files only) records its result in `build-review.md`.
- **Reviewer commands.** `repro-run.sh` itself refuses an unconfirmed run, in every mode. Two kinds of command run without confirmation and without further arguments: the project's own test command, and a test runner on one tracked, unchanged file outside `.aod/results/`. A run the owner confirmed gets `--confirmed`, in scratch mode only. The prompt no longer lists what may run.
- **Start checks.** Build stops when a sign-off of plan.md or tasks.md is missing, or when `planned_from` no longer matches the PRD or spec.md, and names `/aod.plan #NNN`. This closes the #212 known limit. Plans written before #212 have no `planned_from`, so the check does not apply to them.
- **Flags.** `--no-security` and `--no-economy` are accepted but do nothing, and the start message says so. `--no-design-check`, `--no-tests` and `--require-tests` stay. No flag skips the checkpoint or the final review ([ADR-008](../02_ADRs/ADR-008-opt-out-flag-for-default-quality-gates.md), [ADR-011](../02_ADRs/ADR-011-multi-flag-opt-out-and-step-insertion-pattern.md), amendments of 2026-12-23).
- **Size.** `aod.build.md` went from 53,651 to 49,320 bytes (805 to 649 lines). That misses the SC-004 target of 43,000 bytes by 6,320 bytes. The second final reviewer (FR-013) was added after the target had been met, and the checkpoint fixes added 1,882 bytes.
- **Verified.** Live runs on scratch issue #282 in a clone, with and without the owner, and with stand-in and real reviewers:
  - three rejections, then a halt; a block that halts at once
  - the default checkpoint wave and a named one; a rejected checkpoint that stops later waves
  - an override with a reason; a changed spec
  - REPRO REQUEST with and without confirmation
  - a second run that only prints the summary

  L1 is a four-wave build with a security-relevant change. It used 3 reviewer runs for Build's gates: the Architect once, then the code-reviewer and the security-analyst in one round. Without such a change it is 2 (SC-001). Of 104 suites, 94 pass. The other 10 fail on main too, on the same assertions. The new suite `tests/unit/build_gates.test.sh` (126 passed) runs in the `enforcement-tests-bash32` CI job.

**Known limits**:
- SC-002 is missed. In the test on #212 and #215, no version of the new instructions found the HIGH of #212. Together the two final reviewers found two of the four known findings, and a third is in doubt. Both old branches would still have been rejected, for other real defects. #214 is the first real use, and its delivery measures the gates (SC-007).
- `/aod.deliver` run by hand does not read the review record, so it does not hold back a feature whose build stopped at a review or was overridden there. This is out of scope for #213 and needs its own issue.
- The security-analyst has no reviewer guard in its frontmatter (final-review finding 3). When a writer changes the record against its prompt and the session ends before the comparison, the next build commits the change and trusts it (finding 8). Both were accepted with the approval.
- In builds with one or two waves, or with the checkpoint in the last wave, the checkpoint and the final review run one after the other on the same code.
- Accepted risks in `.security/` that expire come up only when `/security` runs.

**Adopter impact**: run `/aod.update`. Features in the middle of Build need no migration: `/aod.build` goes on with the open tasks, and runs the checkpoint first when it is missing. A script or CI job that waits for `security-scan.md`, `economy-check.md` or `design-check.md` must change. The constitution and a few other files are not updated for adopters, so the release note carries the edits to apply by hand. In constitution 1.3.0, Principle IX asks for a passed security review instead of a passed scan. Release note: [DOWNSTREAM_UPDATE.md § One checkpoint, one final review in Build](../../guides/DOWNSTREAM_UPDATE.md#release-notes--one-checkpoint-one-final-review-in-build-213).

See [plan.md](../../../specs/213-streamline-build-gates/plan.md) + [spec.md](../../../specs/213-streamline-build-gates/spec.md) + [contracts/](../../../specs/213-streamline-build-gates/contracts/) + [build-review.md](../../../specs/213-streamline-build-gates/build-review.md). No new ADR: the plan's Decisions 1 to 12 and the contracts record the design. [ADR-008](../02_ADRs/ADR-008-opt-out-flag-for-default-quality-gates.md), [ADR-011](../02_ADRs/ADR-011-multi-flag-opt-out-and-step-insertion-pattern.md) and [ADR-017](../02_ADRs/ADR-017-native-enforcement.md) carry amendments of 2026-12-23, and the constitution's 1.3.0 Sync Impact Report records the governance change. No new pattern: a commit that decides whether a review verdict still holds has one instance. With `planned_from` (#212), that makes two uses of a pin that notices stale state, below the Rule of Three.

### Feature 214: align-aod-run

`/aod.run` is a plain chain of the six stage commands: Discover, Define, Plan, Build, Deliver, Document. Plan is one stage without substages: new run states write `"substages": null` for it, an old `substages` object stays as history, and `current_substage` is null after normalization. `--autonomous` sets the top-level `autonomous_mode` key, saved before the first stage, with no consent question. A new run takes its mode from the flag; a resumed run keeps the saved mode, and the flag switches an interactive one on. Define and Plan pass only on what their files say, read by the new `run-stage-check.sh`, which the real run, the entry modes, the dry run and the status display all call. `run-state.sh` gains three functions: `aod_state_normalize` brings an old state file to the current shape (schema stays `1.0`; the dry run and the status display never call it), `aod_state_record_acceptance` records the decision at Define or Plan, and `aod_state_lifecycle_summary` prints the figures of the Lifecycle Complete summary. The owner's Stop is one of the recorded decisions: only the owner's acceptance clears it, and the function refuses to write an automatic acceptance over it.

#### Components

| Component | File | Change |
|---|---|---|
| Stage checks | `.aod/scripts/bash/run-stage-check.sh` (new) | `define` and `plan` checks from frontmatter, one result line ([stage-check.md](../../../specs/214-align-aod-run/contracts/stage-check.md)) |
| State functions | `.aod/scripts/bash/run-state.sh` | `aod_state_normalize`, `aod_state_record_acceptance`, `aod_state_lifecycle_summary` ([run-state.md](../../../specs/214-align-aod-run/contracts/run-state.md)) |
| Orchestrator | `.claude/skills/aod-run/SKILL.md` | Rewritten: loop, stage table, return rules, acceptance, Stop rule, display ([run-loop.md](../../../specs/214-align-aod-run/contracts/run-loop.md)) |
| Entry and status | `references/entry-modes.md` | New idea, issue, resume, status and branch finding through the checks; the new-state JSON with the mode and no Plan substages; no label choices |
| Rejections | `references/governance.md` | Stage-end handling replaces retries and the circuit breaker; current tier table; no cache writes |
| Preview | `references/dry-run.md` | Six stages, the same checks, Document row, read-only |
| Errors and completion | `references/error-recovery.md` | Build and Deliver halts moved here; Lifecycle Complete from the summary function; empty state file |
| Command | `.claude/commands/aod.run.md` | `--autonomous` with every mode; usage and behavior text |
| Stage commands | `aod.define.md` (3 lines), `aod.plan.md` (1 row) | Under `/aod.run`, the run goes on in the same turn |
| Rule text | constitution (1.4.0), `.claude/rules/governance.md`, `docs/AOD_TRIAD.md`, `docs/standards/TRIAD_COLLABORATION.md`, `docs/guides/AOD_LIFECYCLE.md` | One sentence for when `/aod.run` asks (FR-034) |
| Guides | `AOD_LIFECYCLE.md`, `AOD_QUICKSTART.md`, `AOD_INFOGRAPHIC.md`, `AOD_TRIAD.md`, `.claude/rules/commands.md`, `docs/architecture/01_system_design/README.md` | Six stages, `--autonomous`, no Plan substages |
| Architecture docs | `docs/architecture/03_patterns/README.md`, `docs/architecture/00_Tech_Stack/README.md` | The circuit-breaker example no longer names the removed governance circuit breaker; the script table names `run-stage-check.sh` and the three new `run-state.sh` functions; the cache line says "cleared, not written" |
| Release note | `docs/guides/DOWNSTREAM_UPDATE.md` | A section for #214, as #211 to #213 have: runs in flight (old state files are normalized on resume; under Standard and Full, a state at Build asks once at Define when spec.md has no acceptance, from before #211, and once at Plan when plan.md has none, from before #212), `--autonomous` and the saved mode, and the lines to copy by hand: the FR-034 sentence and version 1.4.0 into the constitution, and the `/aod.run` line of `.claude/rules/commands.md`. Both files are `user` in the template manifest, so `/aod.update` never ships them |
| Tests | 2 new suites, `governance_cache_bypass.bats`, `.github/workflows/manifest-coverage.yml` | New suites in the bash 3.2 list; T4a follows the removed handler |

#### Data Flow

```
Entry:  flags -> mode (new state: the flag; loaded state: saved, --autonomous switches on)
        -> state (new, or read + normalized) -> branch -> position
        (dry run, status: read only, no normalize, no write)
Position: discover done when the issue exists; define/plan from run-stage-check.sh;
          build/deliver/document from the state, or without a state file from the label,
          and only when both checks pass;
          note which of spec.md and plan.md exist without an acceptance at entry
Loop:   stage check passes? -> record completed, no call (FR-003)
        else -> args (mode, Stop rule) -> stage command -> return rule -> record
          pass      -> acceptance record -> checkpoint -> label -> next stage, same turn
          stopped   -> record "stopped" -> halt
          cap       -> autonomous: halt | interactive: Address now / Override / Pause
          blocked   -> halt (owner chose Abort, or autonomous)
          spec find -> Define --revision (autonomous: once) -> Plan again
          error     -> halt with the command's message
End:    Document completed -> Lifecycle Complete (summary function) -> archive
```

#### Delivered State

- **The files decide Define and Plan.** A label, a cached verdict or a file that is merely there never completes either stage. `run-stage-check.sh` only reads. Exit 2 (`ambiguous`, `unreadable`) halts the run and never counts as done. Once Build is completed, the run does not check the two stages again.
- **The acceptance is read by allowlist.** `owner_acceptance` counts only as a map of plain `key: value` pairs with one `decision`, exactly `accepted` or `auto-accepted`. No key, or `null`, is `none`. Anything else makes the result `unreadable`. The first version read some malformed values as `accepted`, which could clear the owner's Stop. The final review found it (C1, R2-W1 in [build-review.md](../../../specs/214-align-aod-run/build-review.md)).
- **The owner's Stop holds in code.** `aod_state_record_acceptance` refuses an automatic acceptance over a recorded Stop (exit 3), so the rule does not depend on prompt text. The run then asks the owner, in every tier and also when it is autonomous.
- **One retry layer.** Each stage command owns its review loop. After three rejections in a row an autonomous run halts, and an interactive one asks: address now, override with at least 20 characters, or pause. A blocked review halts both. A spec finding at Plan goes back to Define, in an autonomous run once.
- **Old state files.** `aod_state_normalize` maps the `spec` substage to Define, and `project_plan` and `tasks` to Plan. It keeps every other key, and `version` stays `1.0`. A stage that is marked done but does not pass its check is reopened, and `build_progress` is kept.
- **Size.** `SKILL.md` went from 763 to 409 lines (target: under 500).
- **Verified.** The full comparison ran at wave 5: 106 suites, of which 95 pass, 10 fail on the same assertions as on main, and the docker suite did not run. The new suites `run_stage_check.test.sh` and `run_state_legacy.test.sh` run in the `enforcement-tests-bash32` CI job, which passed again on the last code commit (`0764f32`). The routing rests on 40 paper traces, all passing after two defects were fixed.

**Known limits**:
- No live `/aod.run` was made. Loop 11 (`/aod.run #216 --autonomous`) is the first, and it measures SC-001 and SC-002. If the return of a Skill call ends the turn whatever the prompt says, #53 is still open.
- The traces are older than the prompt fixes of the final review: labels without a state file, the character check on branch names, and hyphens in titles. Those have no automated test.
- Nothing switches a saved autonomous mode back to interactive.
- Under the Light tier a Stop lives only in the run state, so deleting `.aod/run-state.json` drops it.
- Without a state file, a failing check under a `stage:document` label runs Build and Deliver again (R2-S3, accepted with the approval).

**Adopter impact**: run `/aod.update`. Runs in flight need no migration: the next resume brings the state file to the new shape. A new run is interactive unless it gets `--autonomous`; before, the run asked, and the default answer was autonomous. The constitution (1.4.0), `.claude/rules/commands.md` and `.gitignore` are not updated for adopters, so the release note carries the edits to apply by hand: [DOWNSTREAM_UPDATE.md § A plain six-stage run](../../guides/DOWNSTREAM_UPDATE.md#release-notes--a-plain-six-stage-run-214).

See [plan.md](../../../specs/214-align-aod-run/plan.md) + [spec.md](../../../specs/214-align-aod-run/spec.md) + [contracts/](../../../specs/214-align-aod-run/contracts/) + [build-review.md](../../../specs/214-align-aod-run/build-review.md) + [delivery.md](../../../specs/214-align-aod-run/delivery.md). No new ADR: the plan's Decisions 1 to 19 and the contracts record the design, and the constitution's 1.4.0 Sync Impact Report records the governance change. [ADR-001](../02_ADRs/ADR-001-atomic-state-persistence.md) and [ADR-002](../02_ADRs/ADR-002-prompt-segmentation.md) still hold: every state write is atomic, and `SKILL.md` keeps its four references. No new pattern: reading governance frontmatter by allowlist has one instance.

### Feature 216: remove-orchestrator-api-dependency-retire-aod-orch

#### Components

| Component | Change |
|---|---|
| `aod_gh_resolve_repo` (github-lifecycle.sh) | New. Resolves `owner/name`; the first source with a value wins: `AOD_REPO` from the environment, then `.env`, then `GH_REPO`, then the checkout's `origin`. The last source is `gh repo view` given the checkout's `origin` URL (normalised to `https://{host}/{owner}/{name}`), never `gh repo view` with no argument, so a fork never resolves to its `upstream` parent. It counts only when `viewerPermission` is `ADMIN`, `MAINTAIN` or `WRITE`; otherwise the resolver fails and nothing is sent (final review finding 1). Trims whitespace and a trailing carriage return, validates against `^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$` and rejects `.` and `..` segments (build checkpoint finding 2), sets `AOD_REPO`, exports `GH_REPO`, sets `AOD_REPO_SOURCE` (`env`, `.env`, `GH_REPO`, `gh`). Returns 1 with the fix message when nothing resolves. Idempotent: a second call returns at once. Full contract: [contracts/repo-resolution.md](../../../specs/216-remove-orchestrator-api-dependency-retire-aod-orch/contracts/repo-resolution.md) |
| Source-time `.env` read | Unchanged in what it reads; also records `AOD_REPO_SOURCE=.env` when it supplies the value, and `env` when `AOD_REPO` was already set, so the resolver can name the source |
| `aod_gh_check_available` | Calls the resolver after the auth and `origin` checks, so every library caller (create, labels, backlog, board) has a repository or a clear message |
| `aod_gh_find_issue` | Calls the resolver before its title search (not for a numeric argument); on failure it returns 0 with empty output, as it degrades today. `/aod.define` and `/aod.discover` call it on its own, before `create-issue.sh`, so without this the lookup and the creation could target different repositories (FR-010) |
| `aod_gh_find_exact_title` | New. Lists all issues, open and closed, through `gh api --paginate "repos/$AOD_REPO/issues?state=all&per_page=100" --jq '.[] \| select(has("pull_request") \| not) \| "\(.number)\t\(.title)"'` (string interpolation, not `@tsv`, which escapes backslashes and would break matching of titles that hold one), and compares titles in the shell (lower-cased with `tr`, outer whitespace trimmed). The title is never placed inside a `--jq` filter, an `awk` program or a search query. Prints the number of the first match. Fails closed: when the listing fails it returns 2 with a message, and the caller must not create |
| `aod_gh_create_issue` | Takes an optional fifth argument `create_only`. With it, the phrase-search update path is skipped entirely |
| `reconcile-board.sh` (hook) | Calls `aod_gh_resolve_repo` before its `gh issue view`, so the board sync reads the same repository as issue creation; still exits 0 on every path |
| `create-issue.sh` | New flag `--skip-existing`. Resolves the repository after its `gh`-on-`PATH` and `gh auth status` checks (so an unauthenticated `gh` gets the auth message, not the repository message) and prints `[aod] Repository: {owner/name} (from {source})` on stderr before any change. With `--skip-existing` it exits 0 only with an issue number on stdout. Exit codes in [contracts/create-issue-cli.md](../../../specs/216-remove-orchestrator-api-dependency-retire-aod-orch/contracts/create-issue-cli.md) |
| `aod-blueprint` | GitHub-only flow (below). No API, no demo mode, no project ID |
| Orchestrate skill | Deleted (#216); recorded as a retired path |

#### Data Flow

```
/aod.blueprint
  Step 0  gh installed and authenticated? ── no ──> stop, name the fix (FR-006)
  Step 1  mode from the checkout (D4); {repo} is what the resolver prints, checked with gh repo view {repo}:
            not a git repository ................................ stop: run `git init` first
            resolver fails, origin exists ....................... stop: fix origin or set AOD_REPO (also: no write access to origin)
            resolver fails, no origin ........................... first-run, name {gh user}/{project_name}
            {repo} exists on GitHub, origin exists .............. subsequent-run
            {repo} exists on GitHub, no origin .................. stop: add origin for {repo}
            {repo} not on GitHub, no origin, or origin names it . first-run, name {repo} (state after `make init`)
            {repo} not on GitHub, origin names another repo ..... stop: origin is not {repo}; fix one of them
          display: Repository: {repo} (from {source}) | none
          resolver call from the skill (Bash tool is zsh: always through bash -c):
            bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_resolve_repo && printf "%s\t%s\n" "$AOD_REPO" "$AOD_REPO_SOURCE"'
  Step 2  (first-run) ask: create {name} private | public | stop (FR-003)
          gh repo create {name} --private|--public, plus --source=. --remote=origin when there is no origin ; resolve again
  Step 3  intake -> 6-10 stories
  Step 4  per story: create-issue.sh --skip-existing --title ... --stage discover
            exit 0 + number on stdout -> created #N
            exit 3                    -> duplicate #N (unchanged)
            anything else (exit 1, or exit 0 with empty stdout) -> not created: report the [aod] message, go on ; sleep 1
  Step 5  write docs/guides/BLUEPRINT_{PROJECT}.md
  Step 6  report: created, duplicates, stories not created (with the reason), guide path, guide overwritten (FR-007)
```

#### Tech Stack

No change: Bash 3.2, `gh`, `git`, Markdown. The external orchestration service is no longer a dependency.

**Adopter impact**: run `/aod.update`. It removes an unmodified copy of the retired skill through `.aod/retired-paths.txt` ([ADR-016](../02_ADRs/ADR-016-fingerprint-gated-template-retirement.md)); an edited copy is listed for review. `/aod.blueprint` now needs only `git` and an authenticated `gh`. With neither `AOD_REPO` nor `GH_REPO` set, each process that touches GitHub makes one `gh repo view` call; `AOD_REPO=owner/name` in `.env` avoids it. On GitHub Enterprise, set `GH_HOST` and `AOD_REPO`. Two `user` files are edited by hand: [DOWNSTREAM_UPDATE.md § No orchestrator service](../../guides/DOWNSTREAM_UPDATE.md#release-notes--no-orchestrator-service-216).

**Accepted concerns** (final review in build-review.md, open): (1) without `AOD_REPO`, a checkout whose `origin` is the public kit resolves to the kit, so ideas can be filed there without a prompt; (2) the resolver keeps only `owner/name`, so on GitHub Enterprise calls go to github.com unless `GH_HOST` is set; (3) `pr-closeout.sh` and direct `gh issue` calls in prompts do not call the resolver and can reach an `upstream` parent in a fork; (4) board code still calls the bare `gh repo view`. Each is a follow-up candidate, not part of this design.

See [plan.md](../../../specs/216-remove-orchestrator-api-dependency-retire-aod-orch/plan.md) + [spec.md](../../../specs/216-remove-orchestrator-api-dependency-retire-aod-orch/spec.md) + [contracts/](../../../specs/216-remove-orchestrator-api-dependency-retire-aod-orch/contracts/) + [build-review.md](../../../specs/216-remove-orchestrator-api-dependency-retire-aod-orch/build-review.md) + [delivery.md](../../../specs/216-remove-orchestrator-api-dependency-retire-aod-orch/delivery.md). No new ADR: plan decisions D1 to D8 and the two contracts record the design, and [ADR-013](../02_ADRs/ADR-013-delivery-verification-first.md) carries a dated note. No new pattern: repository resolution and the create-only path each have one instance.
