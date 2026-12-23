# User Stories - {{PROJECT_NAME}}

**Last Updated**: {{CURRENT_DATE}}
**Owner**: Product Manager (product-manager)
**Status**: Template - Complete after MVP launch

---

## When to Create This

**Create detailed user stories AFTER your MVP launches.**

Before MVP:
- High-level features in your PRD are sufficient
- Detailed stories emerge from real usage patterns
- You'll waste time on stories for features that change

**Pre-MVP**: Use PRD feature list → build MVP
**Post-MVP**: Break down backlog items into user stories based on actual needs

**Exception**: You can create user stories for complex MVP features that need detailed acceptance criteria.

> **AOD Lifecycle Note**: User stories generated during `/aod.discover` validation
> are stored in **GitHub Issue bodies**, not in this directory. GitHub Issues with
> `stage:*` labels are the source of truth for user stories. This directory serves
> as a reference for story format and prioritization guidance. See
> `docs/product/_backlog/BACKLOG.md` for the auto-generated backlog index.

---

## Overview

User stories describe features from the user's perspective. They follow the format:
> **As a** [persona], **I want** [capability], **so that** [benefit]

---

## User Story Template

```markdown
## US-NNN: [Story Title]

**As a** [persona from target-users.md],
**I want** [capability or action],
**so that** [business value or user benefit].

### Acceptance Criteria
- [ ] Given [context], when [action], then [expected result]
- [ ] Given [context], when [action], then [expected result]

### Related
- **Persona**: [Link to target-users.md]
- **PRD**: [Link to relevant PRD]
- **Priority**: [P0 Critical | P1 High | P2 Medium | P3 Low]

### Notes
[Additional context or constraints]
```

---

## User Story Prioritization

### P0 - Critical (Must Have)
- Blocks core user workflows
- Required for product to function
- Legal or security requirements

### P1 - High (Should Have)
- High user value
- Significant pain point resolution
- Competitive differentiation

### P2 - Medium (Nice to Have)
- Moderate user value
- Quality of life improvements
- Secondary workflows

### P3 - Low (Future)
- Low user value
- Edge cases
- Deferred for later phases

---

## Integration with PRDs

Each PRD should include relevant user stories:
- PRD functional requirements map to user stories
- User story acceptance criteria become PRD requirements
- User stories validated during spec creation

---

**Template Instructions**: Organize user stories by phase or feature area. Delete this message after creating your first user stories.

---

## Aggregated Feature Stories

> **Auto-populated by `/aod.deliver`**: When a feature is delivered, `/aod.deliver` extracts
> validated user stories from the feature's GitHub Issue body and appends them below under
> a `### Feature NNN: {feature-name}` heading. **GitHub Issues remain the source of truth**
> for user stories — this section provides a consolidated reference across delivered features.

<!-- Stories are appended below this line by /aod.deliver -->

### Feature 089: AOD Lifecycle Documentation Completeness

**PRD**: [089-aod-lifecycle-documentation-completeness](../02_PRD/089-aod-lifecycle-documentation-completeness-2026-03-12.md)
**Delivered**: 2026-03-12 | **PR**: #90 | **Tasks**: 16/16 complete | **Stories**: 7/7 passing

- **US-089-1** (P0): System Design Auto-Scaffolding from Plan - Auto-generate `docs/architecture/01_system_design/README.md` from approved plan.md content
- **US-089-2** (P0): Delivery File Change Validation - Validate that documentation agents produce actual file changes during `/aod.deliver`
- **US-089-3** (P1): User Story Export During Delivery - Extract validated user stories from GitHub Issues and append to `05_User_Stories/README.md`
- **US-089-4** (P1): Vision Placeholder Guard in Define - Warn on unresolved template placeholders in vision files during `/aod.define`
- **US-089-5** (P1): Template Placeholder Resolution in Scaffold - Auto-resolve `{{PROJECT_NAME}}` and `{{CURRENT_DATE}}` in `docs/` after `/aod.stack scaffold`
- **US-089-6** (P1): Closure Summary Relocation - Write closure summaries to `.aod/closures/` instead of `docs/architecture/`
- **US-089-7** (P2): Quarterly Planning Scaffolds - New `/aod.roadmap` and `/aod.okrs` commands for planning document scaffolding

### Feature 091: Delivery Document Generation

**PRD**: [091-delivery-document-generation](../02_PRD/091-delivery-document-generation-2026-03-13.md)
**Delivered**: 2026-03-13 | **PR**: #92 | **Tasks**: 10/10 complete | **Stories**: 3/3 passing

- **US-091-1** (P0): Automatic Delivery Document Generation - Auto-generate `specs/{NNN}-*/delivery.md` during `/aod.deliver` with all retrospective sections populated
- **US-091-2** (P0): Testing Instructions in Delivery Document - Step-by-step "How to See & Test" section with numbered verification steps mapping to acceptance criteria
- **US-091-3** (P1): Delivery Metrics Persistence - Estimated vs actual duration and variance in a consistent format across all delivery documents

### Feature 093: Relocate Governance Results

**PRD**: [093-relocate-governance-results](../02_PRD/093-relocate-governance-results-2026-03-19.md)
**Delivered**: 2026-03-19 | **PR**: #94 | **Tasks**: 16/16 complete | **Stories**: 2/2 passing

- **US-093-1** (P0): Uninterrupted Governance Reviews - Governance review results written to `.aod/results/` without triggering Claude Code permission prompts during `/aod.define`, `/aod.plan`, and `/aod.build`
- **US-093-2** (P0): Consistent Results Directory Convention - All agent/skill documentation references `.aod/results/` as the canonical results path in `_AGENT_BEST_PRACTICES.md` and `CLAUDE.md`

### Feature 100: Project Foundation Workshop

**PRD**: [100-project-foundation-workshop](../02_PRD/100-project-foundation-workshop-2026-03-28.md)
**Delivered**: 2026-03-28 | **PR**: #101 | **Tasks**: 32/32 complete | **Stories**: 6/6 passing

- **US-100-1** (P1): First-Run Vision Establishment - As a new adopter who has just run `make init`, answer guided questions about the product to get a fully populated product vision
- **US-100-2** (P1): Design Identity Selection - As a new adopter with no brand directory, be guided through selecting a visual identity so that all AI agents produce consistent, high-quality design output
- **US-100-3** (P1): Brand Token Generation - As a developer, get complete CSS custom property tokens generated from selected archetype so that UI components reference semantic design tokens
- **US-100-4** (P2): Post-Init Guidance Integration - As a new user, discover `/aod.foundation` naturally after running `make init` to establish project identity early
- **US-100-5** (P2): Idempotent Re-Run - As a returning user, re-run the workshop safely without losing existing content
- **US-100-6** (P2): Partial Workshop Execution - As a user, use `--vision` and `--design` flags to independently run only their respective part

### Feature 110: Archive Test Artifacts

**PRD**: [110-archive-test-artifacts](../02_PRD/110-archive-test-artifacts-2026-03-28.md)
**Delivered**: 2026-03-28 | **PR**: #111 | **Tasks**: 8/8 complete | **Stories**: 3/3 passing

- **US-110-1** (P0): Archive at Delivery - As a developer, have test artifacts automatically detected and archived to `specs/{NNN}-*/test-results/` during `/aod.deliver` so that test evidence is preserved alongside feature specs
- **US-110-2** (P1): Review Past Evidence - As a team member, browse archived test results in `specs/{NNN}-*/test-results/` to review historical test evidence for any delivered feature
- **US-110-3** (P1): Consistent Convention - As a contributor, follow documented testing conventions in `docs/testing/README.md` so that test artifact naming and archival is consistent across features

### Feature 113: Wire Tester Agent into aod.deliver

**PRD**: [113-wire-tester-agent-deliver](../02_PRD/113-wire-tester-agent-deliver-2026-03-28.md)
**Delivered**: 2026-03-28 | **PR**: #114 | **Tasks**: 20/20 complete | **Stories**: 5/5 passing

- **US-113-1** (P1): Automatic E2E Test Execution During Delivery - As a developer running `/aod.deliver`, have Playwright E2E tests automatically executed against acceptance criteria so the feature is validated end-to-end before marked as delivered
- **US-113-2** (P1): Soft Gate — Warn on Test Failure - As a developer, see a warning with failure details when E2E tests fail during delivery and choose whether to proceed or abort
- **US-113-3** (P1): Graceful Skip Without Test Infrastructure - As a developer on a project without Playwright configuration, have the test validation gate skip gracefully with an informational message
- **US-113-4** (P2): Hard Gate via --require-tests Flag - As a technical lead, block delivery on any E2E test failure when `--require-tests` is used, enforcing strict quality gates for critical features
- **US-113-5** (P2): Delivery Document Evidence Integration - As a developer, have tester-produced E2E results automatically feed into the delivery document's Test Evidence section with pass/fail status and gate mode

### Feature 108: Autonomous Document Stage

**PRD**: [108-autonomous-document-stage](../02_PRD/108-autonomous-document-stage-2026-03-28.md)
**Delivered**: 2026-03-28 | **PR**: #118 | **Tasks**: 37/37 complete | **Stories**: 4/4 passing

- **US-108-1** (P0): Autonomous Full Lifecycle Run - Start a feature with `/aod.run` and have all 6 stages including documentation complete autonomously, producing a single PR with code, delivery artifacts, and quality documentation
- **US-108-2** (P0): Session Resilience for Document Stage - Resume with `/aod.run --resume` after a session break during the document stage and pick up where left off without restarting the entire lifecycle
- **US-108-3** (P1): Direct Interactive Mode Preserved - Invoke `/aod.document` directly and retain the current interactive accept/reject prompts for manual human-judgment review
- **US-108-4** (P1): Stage Map Shows 6 Stages - See all 6 stages including Document in the orchestrator stage map to track progress through the complete lifecycle

### Feature 121: GitHub Issues Board Sync Fix

**PRD**: [121-github-issues-board-sync-fix](../02_PRD/121-github-issues-board-sync-fix-2026-04-04.md)
**Delivered**: 2026-04-04 | **PR**: #123 | **Tasks**: 15/15 complete | **Stories**: 3/3 passing

- **US-121-1** (P0): Agent Always Uses create-issue.sh - The `~aod-discover` SKILL.md has a top-level constraint section explicitly prohibiting direct `gh issue create` calls, ensuring every discovered idea appears on the project board automatically
- **US-121-2** (P0): Orphaned Issues Caught and Synced Automatically - Board reconciliation runs automatically during every `backlog-regenerate.sh` execution, detecting issues with `stage:*` labels missing from the project board and syncing them
- **US-121-3** (P1): All Lifecycle Scripts Maintain Board Sync - All lifecycle scripts (`create-issue.sh`, `aod_gh_update_stage`, `aod_gh_create_issue`) audited and confirmed to include board sync calls when adding or changing `stage:*` labels

### Feature 124: Fix /aod.deliver Retro Empty Bodies

**PRD**: [124-deliver-retro-empty-bodies](../02_PRD/124-deliver-retro-empty-bodies-2026-04-04.md)
**Delivered**: 2026-04-04 | **PR**: #126 | **Tasks**: 7/7 complete | **Stories**: 2/2 passing

- **US-124-1** (P1): Populated Retro Issue Body - Retrospective ideas captured during `/aod.deliver` produce GitHub Issues with structured body content (heading, ICE Score placeholders, Evidence, Metadata) instead of empty bodies
- **US-124-2** (P2): Command and Skill Definition Alignment - The `/aod.deliver` command definition includes `--body "$BODY"` in its `create-issue.sh` invocation, matching the skill definition to prevent the documented template from being silently ignored

### Feature 158: Anti-Rationalization Tables for AOD Command/Skill Files

> **Note**: the tables were removed by #210. The stories below are the F158 delivery record.

**PRD**: [158-anti-rationalization-tables](../02_PRD/158-anti-rationalization-tables-2026-04-29.md)
**Delivered**: 2026-05-01 | **PR**: #159 (squash 75004cd) | **Tasks**: 37/37 complete | **Stories**: 3/3 passing
**Retro**: [retro.md](../../../specs/158-anti-rationalization-tables/retro.md)

- **US-158-1** (P1): Behavioral Resistance via Common Rationalizations - 80 Rationalization rows authored across 18 AOD files (per-file 3-6, FR-001 bounds 2-8); agents now have a named rebuttal table to cite when refusing to skip steps
- **US-158-2** (P1): Reviewer Audit via Red Flags - 103 Red Flag bullets authored across 18 AOD files (per-file 4-7, FR-002 bound ≥3); reviewers can audit "Agent ..." pattern bullets to spot drift in agent self-reports
- **US-158-3** (P2): Forward-CI Contract via POSIX-Portable Verification - 4 verification audits (T027-T030) use POSIX BRE + portable awk (no PCRE, no `-P`, no `-z`); BSD/GNU/BusyBox compatible per AD-003 / SC-003; all 4 audits zero-output across 18 files

**Stories source of truth**: GitHub Issue #158 — see retro.md for FR-binding, citation accuracy, and voice consistency attestations.

### Feature 172: Adopter-Bootstrap GitHub Fix

**PRD**: [172-adopter-bootstrap-github-fix](../02_PRD/172-adopter-bootstrap-github-fix-2026-05-04.md)
**Delivered**: 2026-05-04 | **PR**: #173 | **Tasks**: 14/14 complete | **Stories**: 3/3 passing

- **US-172-1** (P1): Fresh adopter bootstrap succeeds end-to-end - As a developer cloning the AOD Kit into a new GitHub repository, run `make init` and immediately create Issues with correct stage and type labels applied — no manual intervention, no missing-label errors, no misleading "gh unavailable?" warnings on the success path. Defensive label setup recovers if labels are later deleted.
- **US-172-2** (P1): New project gets its own dedicated board, never reuses a legacy board - As a developer who has previously used the AOD Kit on another project, bootstrap a new project and have its Issues land on a new `{repo-name}-backlog` board scoped to that repository — never silently routed onto a legacy "AOD Backlog" project on the same account.
- **US-172-3** (P2): Real `gh` errors surface to the adopter when Issue creation fails - As a developer with a misconfigured `gh` CLI (expired auth, missing scope, rate limit, transient network), see the actual `gh` stderr text prefixed with kit context — not a generic "gh unavailable?" warning that misdirects debugging effort.

**Stories source of truth**: GitHub Issue #172 — manual fresh-repo verification (T014) PASSED 6/6 post-fix; BATS regression suite at `tests/integration/172-adopter-bootstrap-github-fix.bats`.

### Feature 182: Deliver-Skill Decomposition (BLP-01 F-3)

**PRD**: [182-deliver-skill-decomposition](../02_PRD/182-deliver-skill-decomposition-2026-06-01.md)
**Delivered**: 2026-06-02 | **PR**: #183 (squash 244d0e8) | **Tasks**: 31/31 complete | **Stories**: 3/3 passing

> **Internal governance/maintainability feature** (dogfoods AOD's own `/aod.deliver` machinery). No new end-user product capability — the "user" in these stories is a maintainer running the AOD lifecycle.

- **US-182-1** (P0): Correctly-governed delivery passes the close gate - As a maintainer who governs a feature to AOD's incremental sign-off convention (spec→PM, plan→PM+Architect, tasks→all three + `<!-- DOD-ACK -->`), have `/aod.deliver` recognize that as complete and close the feature, instead of halting on the spec's empty `architect_signoff` and forcing a manual human-ack override. The over-strict gate was unsatisfiable (0% of real deliveries could pass) and blocked F-2's own delivery on 2026-06-01.
  - **AC**: Given a PM-only `spec.md`, a PM+Architect `plan.md`, and an all-three `tasks.md` with `<!-- DOD-ACK -->`, when the deliver close gate runs, then it returns exit 0 (present) and close proceeds.
  - **AC**: Given a `spec.md` missing PM sign-off, when the gate runs, then it returns exactly exit 1 (block close).
- **US-182-2** (P2): Routine deliver loads only its core lifecycle - As a maintainer running a routine `/aod.deliver` that never hits the E2E heal loop or halt-signal path, have the skill load only its core lifecycle, so I avoid paying context cost for branch-local machinery I don't use.
  - **AC**: Given a happy-path deliver run, when the skill executes, then no `references/*.md` file is loaded.
  - **AC**: Given a run that reaches an offloaded step, when that step is entered, then its reference file is loaded at that point and the section behaves identically to the pre-refactor skill (deliver test corpus stays green).
- **US-182-3** (P2): Maintainer reads the deliver core without branch-local detail - As a maintainer opening `~aod-deliver/SKILL.md` to understand or change the deliver lifecycle, read a materially shorter core (below the 1,574-line baseline) with the heal-loop, halt-signal, and Feature-130/139 machinery in dedicated `references/*.md` files rather than inline.
  - **AC**: Given the post-refactor skill, when `SKILL.md` line count is measured, then it is materially smaller than the 1,574-line baseline and the offloaded sections live in named `references/*.md` files.

**Stories source of truth**: GitHub Issue #182 — FR-020 (P0 close-gate relaxation, pure deletion of 3 over-strict role-check blocks) + FR-019 (P2 progressive-disclosure offload, zero behavioral change). See `specs/182-deliver-skill-decomposition/spec.md`.

### Feature 204: Single PR per AOD Cycle (`pr_per_cycle` setting)

**PRD**: [204-single-pr-per-cycle](../02_PRD/204-single-pr-per-cycle-2026-11-26.md)
**Delivered**: 2026-11-27 | **PR**: #205 (squash 14c65cb) | **Tasks**: 35/35 complete | **Stories**: 6/6 delivered
**Adopter guide**: [`docs/guides/PR_PER_CYCLE.md`](../../guides/PR_PER_CYCLE.md)

> **Opt-in lifecycle setting for adopters.** `pr_per_cycle: "single"` gives one PR per feature, from `/aod.plan` to one verified squash-merge at the end of `/aod.document`. The default stays `split` (missing key = split), so nothing changes for adopters who don't opt in. This repo itself stays on split, so the single path is covered by mocked-`gh` tests and a scripted end-to-end run (`tests/integration/single-pr-cycle-e2e.test.sh`), not by a real cycle here.

- **US-204-1** (P1): Opt in to single mode, safely - As an adopter, set `pr_per_cycle: "single"` in `.aod/config.json` to get the single-PR lifecycle without editing commands, and without a typo quietly sending me back to the flow that pushes to main.
  - **AC**: Given no config or no key, the mode is `split`. Given `single`, `/aod.plan` pins the mode for the feature at `.aod/pr-mode/NNN`, and later config changes don't change that feature's mode.
  - **AC**: Given an invalid value, malformed JSON or missing `jq`, interactive runs warn and use `split`, and `--autonomous` runs halt with `invalid_config`. `/aod.orchestrate` keeps existing config keys when it writes `project_id`.
- **US-204-2** (P1): Deliver stays on the feature branch - As a maintainer running `/aod.deliver` in single mode, have all delivery output committed and pushed to the feature branch and the PR marked ready, with no merge, no branch delete, no push to main and no issue close.
  - **AC**: Given single mode, deliver releases its lock before offering `/aod.document`, never starts Document itself under `/aod.run`, and defers upstream sync until after the final merge.
- **US-204-3** (P1): Document stays on the same branch - As a maintainer running `/aod.document` in single mode, work on the feature branch with no `{NNN}-document-stage` branch and no second PR.
  - **AC**: Given single mode, the CHANGELOG section cites the PR number and a re-run adds no duplicate entries. If simplify or docs-lint committed changes, the feature's tests re-run, and a failure halts autonomous runs or blocks the merge prompt.
- **US-204-4** (P1): Closeout and one verified merge - As a maintainer, have closeout finish the issue on the branch and merge once: after I say yes in interactive runs, on its own in autonomous runs.
  - **AC**: Given a heal label or open heal PR, a deliver halt record, a missing delivery doc, a non-regenerable conflict, failing or timed-out required checks, a head SHA mismatch, or a queued (not merged) PR, closeout does not merge and an autonomous run halts with the matching reason.
  - **AC**: Given a confirmed `MERGED` state, closeout makes sure the issue is closed, updates local main and prunes refs. An interactive "no" leaves the PR ready and reports "done — awaiting merge".
- **US-204-5** (P2): `/aod.run` and `/aod.orchestrate` treat the merge as the last gate - As an operator running autonomous cycles back to back, never have the next cycle start on a stale main.
  - **AC**: Given a Document halt record, `/aod.run` marks the stage failed, fails closed, and never shows Lifecycle Complete. On success it records the PR URL and merge commit SHA. A `gh` that is missing or not signed in is caught in preflight, not at the end.
- **US-204-6** (P1): Split mode is unchanged - As an adopter who hasn't opted in, upgrade without relearning or re-approving my merge flow.
  - **AC**: Given split mode, plan/deliver/document behave as before (no closing keyword in the plan PR body; deliver and document merge, delete, push and close as today), and existing tests stay green (0 regressions).

**Stories source of truth**: GitHub Issue #204. Shipped the mode reader and pin (`aod-config.sh`, `.aod/pr-mode/NNN`), the closeout library (`pr-closeout.sh`), the post-refactor re-verification gate, a fail-closed `/aod.run` outcome, `check-no-merge-heal.sh` extended to scan `.claude/commands`, and 9 new or extended test suites. See `specs/204-single-pr-per-cycle/spec.md`.

### Feature 219: Remove Dead Scaffolding and 2025-Era Session Workarounds

**PRD**: [219-remove-dead-scaffolding](../02_PRD/219-remove-dead-scaffolding-2026-11-28.md)
**Delivered**: 2026-11-28 | **PR**: #226 (squash dfd23cc) | **Tasks**: 45/45 complete | **Stories**: 7/7 delivered (US-219-7 kit half lands with the post-`/aod.document` kit sync)
**Adopter guide**: [`docs/guides/DOWNSTREAM_UPDATE.md`](../../guides/DOWNSTREAM_UPDATE.md) — "Release Notes — v4 cleanup (Feature 219)"

> **Subtraction release, AOD v4 Wave 1 loop 1.** Removes 33 dead files (about 9,700 lines), 3 dead skills from every session's skill list, and the 2025-era 3-wave build stop. One value now holds for each of the return limit (15 lines / ~200 tokens), the revision cap (3) and the spawn tool name (Agent tool). `/aod.update` never deletes upstream-removed files, so adopters get a copy-paste cleanup note. SC-006 (a >3-wave feature finishing in one `/aod.build` run) is lagging and is measured at #208 or #209.

- **US-219-1** (P1): Only live machinery ships - As a maintainer or adopter, open a session whose skill list, agents and file tree name only machinery something uses.
  - **AC**: Given the build, no inventory path is tracked and nothing is tracked under `.claude/config/`; the 11 agent files carry no `code-execution-helper`, `execute_code` or "Code Execution" heading; the binding check prints nothing.
- **US-219-2** (P1): Rubrics live where they are honest - As a producer command running its self-check, load reviewer rubrics from `.aod/templates/rubrics/`, with no skill frontmatter and no "Context Isolation" claim.
  - **AC**: Given the build, the three rubrics exist at the new path, nothing is tracked under `.claude/skills/triad/`, and `producer_rubric_preload.test.sh` passes.
- **US-219-3** (P1): Builds finish in one run - As a developer running `/aod.build` on a feature with more than three waves, keep going until the work is done, without a "start a new conversation" stop.
  - **AC**: Given unfinished tasks at the completion guard, the build lists them, says how to resume, prints no completion banner and, when orchestrated, emits `PARTIAL:…:reason=incomplete_tasks`. Step 0h shows `NEXT-SESSION.md` as context only. `build_guard.bats` passes 11/11 with the guard predicate unchanged.
- **US-219-4** (P2): Orchestrator prose a model can execute - As an operator of `/aod.run`, read stage-transition instructions that describe real actions (state to disk), not context clearing or session-count predictions.
  - **AC**: Given an existing `run-state.json`, the build-progress and session-break writes keep other keys and append to `session_breaks`; old files with `session_strategy` or `estimated_sessions` still validate on `--resume`.
- **US-219-5** (P2): One value per rule - As an agent reading any template file, find one return limit (15 lines / ~200 tokens), one revision cap (3 consecutive CHANGES_REQUESTED, then escalate, never auto-approve) and one spawn tool name ("Agent tool").
  - **AC**: Given the binding check and `revision_iteration_cap.test.sh`, both pass.
- **US-219-6** (P1): No stale version facts - As a maintainer on Linux or writing a sync commit, have `/aod.define` find `SKILL.md` and get a correct, version-free trailer.
  - **AC**: Given the build, no tracked file matches `/skill\.md$`, the sync trailer reads `Co-Authored-By: Claude <noreply@anthropic.com>`, and `rules/governance.md` states the severity order with no version qualifier.
- **US-219-7** (P1): Adopters know what to delete - As an adopter pulling this release with `/aod.update`, get the exact removed and renamed paths and copy-paste commands.
  - **AC**: Given `DOWNSTREAM_UPDATE.md`, its first release-notes section is the Feature 219 note (safe to delete, review first, rename snippet). Given the kit after its sync commit, no removed path is tracked and exactly one `~aod-define/SKILL.md` entry exists. The kit half is verified at the post-`/aod.document` sync.

**Stories source of truth**: GitHub Issue #219. Shipped the 33-file deletion, the rubric move, the case-correct rename (two-step on case-insensitive filesystems), the retired 3-wave stop and Step 0h prompt, merge-safe `run-state.json` writes, D5/D6/D7 value unification, and the adopter cleanup note. Baseline compare: 20 failing unit tests on both `main` and the branch, 0 new; those pre-existing failures are tracked in #227. Follow-up for automatic adopter cleanup: #225. See `specs/219-remove-dead-scaffolding/spec.md`.

### Feature 225: Propagate Upstream Deletions and Renames

**PRD**: [225-propagate-upstream-deletions](../02_PRD/225-propagate-upstream-deletions-2026-11-29.md)
**Delivered**: 2026-11-30 | **PR**: #237 (squash 0e7a685) | **Tasks**: 44/44 complete | **Stories**: 5/5 delivered (US-6 moved out to #238)
**Adopter guide**: [`docs/guides/DOWNSTREAM_UPDATE.md`](../../guides/DOWNSTREAM_UPDATE.md) — "Release Notes — Upstream deletions and renames (Feature 225)"

> **AOD v4 Wave 1, sequenced before #209.** `/aod.update` now removes template files that upstream deleted or renamed, so adopters no longer need a manual `git rm` section in each release. The kit ships `.aod/retired-paths.txt`, a cumulative list fingerprinted with SHA-256 and seeded with #219's 37 paths. A file is removed only if it is `owned` and its bytes match a published fingerprint; everything else goes to a review list. Adopters run `/aod.update` twice the first time, because the first run still uses the old updater. SC-006 (kit sync plus two updates on one dogfood adopter) is the #209 entry gate and is still pending.

- **US-225-1** (P1): Retired template files are removed - As an adopter, have the retired files I never changed removed on update, so dead or duplicate skills stop loading in my sessions.
  - **AC**: Given the pre-#219 adopter fixture (kit `f8bc175` after `init.sh`), after two updates the 37 paths resolve exactly as SC-001 specifies (macOS: 30 removed, 1 case-normalized, 6 review; Linux: 31 removed, 6 review); emptied directories are pruned; a failed removal leaves the old version pin; a run with only removals pending does not print "Already up to date".
- **US-225-2** (P1): My work is never deleted - As an adopter, be told about retired files I own, changed or linked instead of losing them.
  - **AC**: Given a modified, `user`/`scaffold`/`merge`/`personalized`/`ignore`, symlinked, non-file or guarded retired path, it is listed for review with a reason and never touched. A file edited between preview and apply is reported `changed-since-plan`. A malformed list halts before any write. 0 such paths are deleted or changed across the test matrix (SC-002).
- **US-225-3** (P1): I see deletions before they happen - As an adopter, see removals as their own preview group and approve them under the single confirmation.
  - **AC**: Given retired paths present, the preview shows a Removals group ("will remove", "will rename", "needs your review", each with a count). `--dry-run` leaves the tree checksum unchanged (SC-003). `--json` emits `schema_version` `"1.1"` with a top-level `removals[]` array.
- **US-225-4** (P1): Renames land under the new name, including case-only renames - As an adopter on macOS or Linux, end up with only the new name.
  - **AC**: Given `~aod-define/skill.md` → `SKILL.md`, a case-insensitive macOS checkout lists `SKILL.md` and never unlinks the shared file; a case-sensitive checkout removes the fingerprint-matching `skill.md`. `update.sh` never writes the git index; a git adopter whose index still holds the old name gets a two-step `git mv` hint.
- **US-225-5** (P1): The maintainer records retirements without hand-computing hashes - As the maintainer, record deleted or renamed paths with a helper that computes the fingerprints.
  - **AC**: Given removed paths, `scripts/retire-paths.sh` appends one entry per path with its category and the SHA-256 of every version in PLSK and kit history, and fails closed if existing entries would be dropped. `retire-paths.sh --check` (CI-gated in `manifest-coverage.yml`) reports `OK: 37 entries`, and a pre-#225 `update.sh` copies the list as an ordinary `owned` file without exiting 5.

**Stories source of truth**: GitHub Issue #225. Shipped the retired-path list and parser (`template-retired.sh`), the `update.sh` decision table, Removals preview and JSON 1.1 `removals[]`, quarantine-then-re-verify apply with directory pruning, macOS-safe case normalization, the `retire-paths.sh` helper with a CI `--check`, and an `ubuntu-latest` bats job. Evidence: 242 bats cases across 8 new suites, 0 failures on macOS (APFS, case-insensitive) and on Linux bash 3.2 (case-sensitive); the full baseline diff shows no blocking change (only the expected schema 1.1 test updates). SC-004 and SC-005 are lagging, measured at #209 deliver. Follow-ups: #238 (US-6 kit-sync warning, F15) and #239 (R-3/R-8 drift). See `specs/225-propagate-upstream-deletions/spec.md`.

### Feature 209: Native Enforcement

**PRD**: [209-native-enforcement](../02_PRD/209-native-enforcement-2026-12-04.md)
**Delivered**: 2026-12-05 | **PR**: #240 (squash 9caa157) | **Tasks**: 63/63 complete | **Stories**: 7/7 delivered (US-209-5 adopter half pending SC-004)
**Adopter guide**: [`docs/guides/NATIVE_ENFORCEMENT.md`](../../guides/NATIVE_ENFORCEMENT.md); decision record: ADR-017

> **AOD v4 Wave 1, after #225. Folds #75.** Governance rules that lived only in prose now run on Claude Code's own mechanisms: agent frontmatter (`disallowedTools`, `paths:`, `user-invocable: false`), hooks and worktree isolation. The four reviewer agents can no longer change what they review, every AOD agent's return is checked, and the deploy and heal-merge invariants become runtime tripwires. `omitClaudeMd` was measured and rejected (ADR-017). Two measurements are lagging: SC-004 (no `~aod-*` leftovers on a dogfood adopter after kit sync, kit tag and two `/aod.update` runs) is pending, and SC-007 continues with #210's define and plan reviews.

- **US-209-1** (P1): Read-only reviewers - As the maintainer, have product-manager, architect, team-lead and code-reviewer unable to modify source, specs or other artifacts when they run as subagents, so a verdict describes the artifact as its author left it.
  - **AC**: Given a reviewer subagent, Edit, NotebookEdit and Agent are absent (`disallowedTools`), and `reviewer-guard.sh` blocks writes outside its own `.aod/results/` files (including `..` and symlink escapes) and every FR-009 Bash bypass vector, while allowed reads such as `git -C <repo> log` pass. Reviewer edits arrive as a revision file the main session diffs and confirms; test runs arrive as a REPRO REQUEST.
  - **AC**: SC-001 met (100% of the FR-009 matrix's blocked calls blocked, 100% of allowed reads pass) and SC-010 met (0 of 37 reviewer write entries unhandled). SC-007: one wrong-block pattern found during the build final review and deliver (`head`/`tail -N`, 10 hits) and fixed.
- **US-209-2** (P2): Return contract without capitalized prose - As the maintainer, have the results-file-plus-short-return contract hold for every AOD-shipped agent without restating it in capitals in each agent file.
  - **AC**: Given a return over 15 lines, with no `DETAILS:` line, or naming a missing file or one outside `.aod/results/`, the `return-check.sh` Stop hook on all 13 AOD agents blocks it and the agent rewrites its return; `stop_hook_active: true` and `--agent` main sessions exit 0. Agents AOD did not ship are not hooked; the Return Contract section of `_AGENT_BEST_PRACTICES.md` is their guidance (#75).
- **US-209-3** (P1): Worktree isolation for parallel writers - As a developer running `/aod.build`, have each concurrent writer in its own worktree so parallel tasks cannot overwrite each other mid-flight. Kept at the T044 decision (no FR-034 descope).
  - **AC**: Given a wave with two or more concurrent writers, `/aod.build` commits and records `BASE_SHA`, spawns each with `isolation: "worktree"`, and merges back with `worktree-merge.sh`; single writers, sequential tasks and fix spawns run in the main checkout. An overlap, a branch that does not descend from `BASE_SHA`, or a missing or empty worktree halts the wave and names the tasks. SC-006 met: 0 lost writes in the same-file test.
- **US-209-4** (P1): Path-scoped UI and code rules - As the maintainer, leave the UI and code-economy rules out of sessions that touch no UI or code file.
  - **AC**: Given a session that touches no matching file, none of `design-quality.md`, `design-context-loader.md` or `code-economy.md` loads; writer agents Read the rules as their first step, and the Economy Gate Reads `code-economy.md` explicitly. SC-002 met by structure: always-loaded instructions measured at 21,178 B (~5.3K tokens) against the ~5.1K target, down from ~8.9K.
- **US-209-5** (P1): Internal skills without the `~` prefix - As the maintainer or an adopter, see clean skill names, with visibility controlled by frontmatter.
  - **AC**: Given the 11 `~aod-*` skills, each is now `aod-*` with `name:` matching its directory, 10 with `user-invocable: false` (only `aod-bugfix` stays in the `/` menu), retired through #225's fingerprint list; the grep gate finds no live `~aod-` reference. SC-003 met in PLSK (0 `~` directories).
  - **AC**: Adopter half (scenarios 4-5, SC-004) pending: kit sync, kit tag, then two `/aod.update` runs on a dogfood adopter. A modified `~aod-*` copy stays and is listed under "needs your review".
- **US-209-6** (P1): Hooks for the deploy and heal-merge invariants - As the maintainer, have the harness stop a deploy outside the devops agent and a merge of an `e2e-heal` PR, not only prose.
  - **AC**: Given patterns in `.claude/hooks/deploy-patterns.local`, `deploy-guard.sh` blocks a matching command (including `bash -c`, env-prefixed and chained forms) outside the devops agent and passes it from devops; with no pattern configured it passes every call. `heal-merge-guard.sh` blocks every merge form of an `e2e-heal` PR (CLI and `gh api`), blocks when the label lookup fails, blocks GraphQL and `curl` merges unconditionally, and passes unlabeled feature PRs. SC-005 met: 0 invariants left to prose or a static grep.
- **US-209-7** (P2): Measure `omitClaudeMd` for implementers - As the maintainer, know what `omitClaudeMd` saves per implementer spawn and what context it removes before adopting it.
  - **AC**: The measured saving (about 8.0 KB, ~2.0K tokens of CLAUDE.md per spawn), the context it removes (the unconditional rules, including the deployment, git-workflow, governance and code-economy rules and the user's secret-handling rules) and the decision (rejected) are recorded in ADR-017. SC-008 met.

**Stories source of truth**: GitHub Issue #209 (folds #75). Shipped `reviewer-guard.sh` with reviewer `disallowedTools`, the revision-file helper and REPRO REQUEST flow, `return-check.sh` on 13 agents, `deploy-guard.sh` (opt-in) and `heal-merge-guard.sh` in `.claude/hooks/settings-snippet.json`, the `enforcement-check.sh` notice, `worktree-merge.sh` merge-back, `paths:` frontmatter on three rules, and the 11-skill rename. Evidence: SC-009 met (the bats and `.test.sh` baseline diff shows no new failures); enforcement has been active in PLSK since b307d3e. See `specs/209-native-enforcement/spec.md`.

### Feature 210: Prompt Audit

**PRD**: [210-prompt-audit](../02_PRD/210-prompt-audit-2026-12-05.md)
**Delivered**: 2026-12-21 | **PR**: #242 (squash a72bbc6) | **Tasks**: 48/48 complete | **Stories**: 5/5 delivered
**Adopter guide**: [`docs/guides/DOWNSTREAM_UPDATE.md`](../../guides/DOWNSTREAM_UPDATE.md) — "Release Notes — Smaller always-loaded layer (#210)"; author convention for flag parsing: `docs/standards/CLAUDE_MD_ORGANIZATION.md`

> **AOD v4 Wave 1, loop 5 (the last Wave 1 loop), after #209.** AOD's prompts were written for Claude 4 models that had to be pushed not to cut corners. Claude 5 models read that style worse: repeated rules, shouted emphasis and step lists for judgment tasks lower output quality and cost tokens on every spawn. This loop rewrites the prompt surface for current models with a written disposition for every removal. Behavior stays the same, and five mechanical proxies check that (path fence, frontmatter freeze, contract-token freeze, ledger completeness, test baseline). The code-reviewer verdict mapping (US-4) is the one sanctioned contract change. One target was missed and reported without chasing it: `.claude/commands` shrank 8.6% against a 10% target, because size alone never justified a cut (D-6). One measurement is lagging: SC-013, the CHANGES_REQUESTED rounds per artifact in #215, #211 and #212, is measured after those loops.

- **US-210-1** (P1): Remove the anti-rationalization tables - As someone who invokes AOD commands and skills, load them without the Feature 158 "Common Rationalizations" and "Red Flags" tables. Those tables restated rules the step body already gives and carried line references that had drifted.
  - **AC**: Given the 17 table files, the section grep returns nothing (SC-001: 17 → 0). Every removed row has a ledger disposition ("already stated", "moved" as one plain sentence, or "removed: stale"), and 0 rows lack an entry (SC-003). The `aod-deliver` index and the `edge-cases.md` heading no longer name the sections, and the mandatory Read trigger keeps its wording. The five architecture, devops and product docs mark the pattern retired, citing #210 in plain text.
- **US-210-2** (P1): Prompts written the way current models read best - As an agent reading an AOD prompt, get goal-plus-constraints judgment steps, emphasis only where a rule is fragile, and each rule stated once.
  - **AC**: Given `count-directives.sh`, Tier A emphasis directives fell from 143 to 65, a 54.5% drop (SC-002; the target was ≤85). The full total outside Tier C fell from 238 to 138, reported for trend. The audit used the `claude-api` skill's prompt-audit guidance (D-2), and every finding is marked applied, rejected or deferred to the loop that owns it. Every directive on the keep-force list kept its force. 0 test-locked strings were loosened, and the 17 wording-pinning suites are byte-identical to base (SC-004). Shipped pointers into `specs/` were deleted, or inlined where a prompt needs the rule itself.
- **US-210-3** (P2): One stated convention for flag parsing - As a maintainer changing how `--autonomous` or `--revision` behaves, find one documented convention and a one-line parse in each command.
  - **AC**: Given the 8 `--autonomous` and 4 `--revision` multi-line parse blocks, there are now 0 and 0, each replaced by one inline sentence (SC-006). In `aod.spec`, `aod.project-plan` and `aod.tasks`, the `--revision` sentence still clears the governance cache (D-12). The convention is stated once, in `docs/standards/CLAUDE_MD_ORGANIZATION.md`, and no command reads it at runtime. Every `Auto-selected:` line and autonomous branch is unchanged (proxy 3). The FR-021 walkthrough (`/aod.spec --autonomous` and `/aod.project-plan --revision` in a throwaway clone) matched on every item.
- **US-210-4** (P2): The code-reviewer reports everything under one verdict rule - As a developer reading a code review, see every finding with its severity and a confidence, with the verdict as strict as before.
  - **AC**: Given `code-reviewer.md`, every finding carries File, Issue, Impact, Fix and Confidence, and no instruction tells the reviewer to limit what it reports. §5 states one total four-verdict mapping. `CHANGES_REQUESTED` applies only when a CRITICAL finding has high or medium confidence. A low-confidence CRITICAL or any WARNING gives `APPROVED_WITH_CONCERNS`. SUGGESTION-only reviews give `APPROVED`. `BLOCKED` keeps its meaning, and the most severe verdict wins (SC-007). `/aod.build` Step 5 carries a one-line pointer. The Economy Gate's `APPROVED → PASSED` mapping and the stack personas are unchanged, and the build gains no new halt.
  - **AC**: Fixture deviation, accepted by the owner at T041 as a severity judgment rather than a §5 defect: the reviewer rated the seeded WARNING CRITICAL with high confidence, so it returned `CHANGES_REQUESTED`, consistent with §5, where `APPROVED_WITH_CONCERNS` was expected.
- **US-210-5** (P2): A smaller always-loaded layer - As anyone starting a session or subagent in an AOD project, pay less on every spawn without losing context.
  - **AC**: Given CLAUDE.md plus the rules without `paths:`, PLSK went from 21,178 B to 16,193 B, down 23.5% against a 20% target (SC-008). CLAUDE.md went from 106 lines to 55. No unconditional "Session Start" read remains: the Triad guide and constitution reads are now conditional, inside the existing Triad Workflow row (SC-009). `personalized` rules keep their `{{PROJECT_NAME}}` tokens. Existing adopters receive only the `personalized`-rule part. CLAUDE.md is `merge` and `commands.md` and `git-workflow.md` are `user`, so the DOWNSTREAM_UPDATE note lists what they can trim by hand.

**Stories source of truth**: GitHub Issue #210. Shipped the table removal, the Tier A deep audit and Tier B light pass, the one-line flag parses, the §5 rewrite of `code-reviewer.md`, the smaller always-loaded layer, and the AC-1.5 retirement notes. A 505-row disposition ledger backs it, with all rows `final` and 0 sent back at either owner review. Evidence: five proxies, with P1-P4 reporting 0 violations at the W4 and final gates; 103 suites with no new failures against base (the 10 that fail also fail at base, and `ci-coverage-docker-bash3.2.bats` went from FAIL to PASS); 0 extract-coverage divergences at every push (SC-011). Owner time was under 0.75 h across the two review stops. Deferred findings went into 26 follow-up groups: 19 new issues (#243-#261) and 7 comments on the loops that own Tier B files (#211-#214, #216-#218). SC-012 (duration from branch open to closeout merge) is final at closeout. See `specs/210-prompt-audit/spec.md` and `specs/210-prompt-audit/metrics.md`.

### Feature 215: Delivery Cost Row

**PRD**: [215-delivery-cost-row](../02_PRD/215-delivery-cost-row-2026-12-21.md)
**Delivered**: 2026-12-21 | **PR**: #262 (squash b1345ad) | **Tasks**: 42/42 complete | **Stories**: 5/5 delivered (nothing on the cut list was cut)
**Usage guide**: [`docs/guides/AOD_LIFECYCLE.md`](../../guides/AOD_LIFECYCLE.md) — Deliver stage and "Comparing Features"; price-table upkeep: [`docs/guides/MODEL_EFFORT_CONFIG.md`](../../guides/MODEL_EFFORT_CONFIG.md) — "Keeping `.aod/model-prices.json` current"

> **AOD v4 Wave 2, loop 6 (the first Wave 2 loop).** The refresh is judged on cost per completed feature, and nothing recorded it: `/cost` covers one session, and a loop spans many sessions and subagents. `/aod.deliver` now runs one read-only script, `.aod/scripts/bash/delivery-cost.sh`, that totals the feature's tokens from this machine's Claude Code transcripts, prices them from `.aod/model-prices.json`, and writes a five-row cost block into delivery.md's Delivery Metrics: tokens, cost (API list-price equivalent), review rounds, settings in force and cost coverage. Nothing runs between stages, so #56 (no in-process tracking) stands. #215's own run measured $70.57 for 136.4M tokens, at the in-deliver cut-off. `/aod.document` also gains Step 5a, which marks the loop's tracker row Done inside the loop PR. Lagging: SC-001 continues with #211 and #212, and SC-005 (0 direct-to-`main` commits for the row's status) is measured at this loop's closeout.

- **US-215-1** (P1): Feature cost in delivery.md - As the owner closing a feature, see the tokens and cost the whole feature took, across every session and subagent, so I can judge model and effort changes on cost per completed feature.
  - **AC**: Given a feature branch, delivery.md shows input, cache-write 5m, cache-write 1h, cache-read and output tokens and a USD figure, each split by model. Lines count on an exact branch match (a split-mode `NNN-document-stage` branch never counts), plus Define sessions on `main` matched by a Write or Edit of the PRD path. Each message counts once, deduplicated across files by message id, keeping the field-wise maximum. The coverage row states session count, dates, "this machine only", the cut-off, Define sessions matched, sessions excluded as outside the repo, and unattributed subagent lines.
  - **AC**: Given an unpriced model, fast mode or web search, the USD figure is marked incomplete and names the cause; `<synthetic>` lines cost zero. Given no transcripts, interactive runs ask for figures or "skip", `--autonomous` writes "not captured", and deliver never fails. The issue metrics comment carries the token total and USD figure. SC-002 met: the script and an independent jq count agreed exactly (0.000%) on #208, #209 and #210. SC-003 met: a canary in message text, Write content and the repo path appears in neither stdout nor stderr. SC-008 met: 9.0 s at deliver.
- **US-215-2** (P1): Review rounds and verdicts - As the owner, see each governed artifact's CHANGES_REQUESTED rounds and final verdicts in the delivery record, so the gate consolidation in #211, #212 and #213 can be measured without hand counting.
  - **AC**: Given every `*_signoff` block in the PRD and `specs/NNN-*/` frontmatter, found by glob, rounds are drafted from the notes with a documented pattern, and an unreadable note gives `?`, never a guess. SC-007 met: the fixtures give #208 0/1/1, #209 1/1/1 and #210 0/1/1 (spec/plan/tasks), including the two #210 negative cases. A totals line shows artifacts reviewed, verdicts recorded and rounds. Build checkpoints show their final verdict, read from `.aod/results/` file contents, never from file names (AC-2.3 kept).
  - **AC**: Given an interactive run, the owner confirms or corrects cost and rounds in one prompt; `--autonomous` marks the counts "derived, unconfirmed". SC-004 met: 1 added prompt with transcripts, 2 without, 0 autonomous.
- **US-215-3** (P1): Settings in force - As the owner comparing two features' cost, see which model and effort settings produced each figure.
  - **AC**: Given `aod.models.yaml`, the Settings row records each agent's effective model and effort on one line, plus the models seen in the transcripts with their token share, and "effort seen" labelled apart and omitted quietly when lines carry no effort. A missing or invalid `aod.models.yaml` gives "settings not captured" with the reason, and the rest of the block is still written.
- **US-215-4** (P2): How to use the row - As the owner trying a cheaper or stronger setting, follow a repeatable method for comparing features.
  - **AC**: Given `AOD_LIFECYCLE.md`, the Deliver stage lists the cost row and the hand command (`delivery-cost.sh --branch NNN-slug [--until <ISO>]`, default cut-off the deliver close commit), and "Comparing Features" covers same-size features, rounds alongside, one settings change at a time, the same close-commit cut-off for every compared figure, and raising `cleanupPeriodDays` (never `0`). Known limits are listed. One sentence tells adopters what the script reads (usage fields only), never prints (message content, paths) and writes (delivery.md and the issue comment). `MODEL_EFFORT_CONFIG.md` step 3 points to the cost row, and a maintainer note covers updating the price table.
- **US-215-5** (P2): Tracker row marked Done in the loop PR - As the owner closing a loop that a planning doc tracks, have its row marked Done inside the loop's own PR, with no second commit to `main`.
  - **AC**: Given `docs/planning/**/*.md`, `/aod.document` Step 5a (between Step 5 and Step 5b) calls `tracker-mark-done.sh`. It matches only tables with both `Issue` and `Status` columns and rows whose Issue cell is exactly `#NNN`, changes only the Status cell (Done, date, feature PR, follow-ups, no kit fields), moves `Next` to the following empty row, skips ambiguous or changed files, and commits as `docs(NNN): mark loop done in <tracker>`. Interactive runs show the diff and confirm.

**Stories source of truth**: GitHub Issue #215. Shipped `delivery-cost.sh` (content-blind, one parse function, bash 3.2), the `owned` price table `.aod/model-prices.json`, five Delivery Metrics rows in `delivery-template.md`, deliver skill Steps 2, 7 and 11c (one run, reused), `/aod.document` Step 5a with `tracker-mark-done.sh`, the two guide updates, golden render fixtures re-pinned to a #215 baseline, and manifest, extract and CI wiring. Evidence: `delivery-cost.test.sh` 471/0 on macOS and in Docker bash 3.2, `tracker-mark-done.test.sh` 72/0, render 30/30, `deliver-references.bats` 8/8; `pr-cycle-contracts.test.sh` keeps its one failure that also fails on `main`. SC-006 met: the tracker's "Measuring the Refresh" section records the Wave 1 baselines at the close-commit cut-off (#208 $108.97, #209 $180.15, #210 $198.12). Deferred: SC-008 headroom (narrow the transcript scan to this repo's project directories), architect C-3. See `specs/215-delivery-cost-row/spec.md`.

### Feature 211: Consolidate Define

**PRD**: [211-consolidate-define](../02_PRD/211-consolidate-define-2026-12-21.md)
**Delivered**: 2026-12-22 | **PR**: #263 (squash a53f157) | **Tasks**: 43/43 complete | **Stories**: 9/9 delivered
**Usage guide**: [`docs/guides/AOD_LIFECYCLE.md`](../../guides/AOD_LIFECYCLE.md); adopters: [`docs/guides/DOWNSTREAM_UPDATE.md`](../../guides/DOWNSTREAM_UPDATE.md), "Release Notes — One-pass Define (#211)"

> **AOD v4 Wave 2, loop 7.** Scope used to be reviewed four times before planning: three reviews on the PRD, then one on a spec that restated it. `/aod.define` now writes the PRD and spec.md in one pass, with one product manager review and one owner decision. `/aod.spec` is retired. Lagging, measured on #212: SC-001, SC-005, SC-008 and the second half of SC-004.

- **US-211-1** (P1): One Define pass - As the owner, run `/aod.define <topic> #NNN` once and get the research, the PRD and spec.md, so I accept scope once instead of twice.
- **US-211-2** (P1): One review with a round count - As the owner, have one review judge both files together, with the number of rejected rounds stored as a `rounds` field. The architect joins only for Infrastructure PRDs and under the Full tier.
- **US-211-3** (P1): Owner acceptance - As the owner, see a short summary and choose Accept, Request changes or Stop before Plan starts. Light and autonomous runs accept automatically and say why.
- **US-211-4** (P1): Spec for an older PRD - As the owner of a feature with an approved PRD and no spec.md, run `/aod.define #NNN` and get only the spec. Checked on paper traces, not run live.
- **US-211-5** (P1): Retire `/aod.spec` - As an adopter or agent, find no live file that sends me to the old command. SC-003 met: the live-reference search prints nothing (96 lines before), and `/aod.update` removes unchanged copies of the three retired files.
- **US-211-6** (P1): Rules match commands - As an agent or adopter, read a constitution (1.1.0), rules and guides that describe the new Define. The timeline estimate moves to `/aod.tasks`.
- **US-211-7** (P2): Deferred audit findings - As the maintainer, have the 44 deferred prompt-audit findings and 2 remainders settled in the rewrite: 33 resolved, 12 obsolete, 1 declined. SC-006 met: 1,887 to 1,079 lines (42.8% fewer).
- **US-211-8** (P1): Plan picks up Define's output - As the owner, run `/aod.plan #NNN` and get the branch named after the specs directory and the issue at `stage:plan`. Checked on paper traces; #212 is the first live run.
- **US-211-9** (P1): `/aod.run` keeps working - As the owner, run the orchestrator without the retired command until #214 realigns it. SC-009 met on nine paper traces, not run live.

**Stories source of truth**: `specs/211-consolidate-define/spec.md`. Evidence: two smoke runs of the real command, 91 of 102 suites passing with the same 11 failures as before the change (SC-007), and a clean security scan. Follow-ups are written in `specs/211-consolidate-define/handoff.md` and are posted after the merge. See `specs/211-consolidate-define/delivery.md`.

### Feature 212: Consolidate Plan

**PRD**: [212-consolidate-plan](../02_PRD/212-consolidate-plan-2026-12-22.md)
**Delivered**: 2026-12-22 (merge pending at document closeout) | **PR**: #273 (open in single-PR mode; merges at `/aod.document` closeout) | **Tasks**: 47/47 complete | **Stories**: 9/9 delivered
**Usage guide**: [`docs/guides/AOD_LIFECYCLE.md`](../../guides/AOD_LIFECYCLE.md); adopters: [`docs/guides/DOWNSTREAM_UPDATE.md`](../../guides/DOWNSTREAM_UPDATE.md), "Release Notes — One-pass Plan (#212)"

> **AOD v4 Wave 2, loop 8.** Planning used to take two commands and two reviews. `/aod.plan` now writes plan.md and tasks.md in one pass, with one review by the PM, Architect and Team-Lead and one owner decision. `/aod.project-plan` and `/aod.tasks` are retired. Lagging, measured on #213: SC-003 and part of SC-005.

- **US-212-1** (P1): One Plan pass with one Triad review - As the owner, run `/aod.plan #NNN` once and get the plan, the tasks, the assignments and the estimate, so the same technical decisions are not reviewed three times. SC-001 met: 3 reviewer runs instead of 6 when nothing is rejected.
- **US-212-2** (P1): Owner acceptance before Build - As the owner, see a short summary and choose Accept, Request changes or Stop before Build spends effort. Light and autonomous runs accept automatically and say why.
- **US-212-3** (P1): Tasks end where Build ends - As the owner, have delivery work kept out of tasks.md, so `/aod.deliver` runs as its own gate (settles #160). On a prepared list, `/aod.analyze` reported all 7 delivery tasks and none of the 5 that only mention one.
- **US-212-4** (P1): No feature is stranded - As the owner of a partly planned feature, run `/aod.plan #NNN` and continue where it is: a stopped draft, only the missing tasks, or only the decision.
- **US-212-5** (P1): A changed spec reaches the plan - As the owner, have a change to the PRD or spec.md noticed after planning, also on the same day, and choose to revise or keep the plan. Finished tasks keep their ID and check mark.
- **US-212-6** (P1): Plan checks before it writes - As the owner, have a run that cannot go ahead stop before it changes anything. SC-008 met in four live cases.
- **US-212-7** (P1): Retire the two commands everywhere - As an adopter or agent, find no live file that sends me to the old commands, and read a constitution (1.2.0), rules and guides that describe the new Plan. SC-004 met: the live-reference search prints nothing (170 lines before).
- **US-212-8** (P1): `/aod.run` keeps working - As the owner, run the orchestrator without the retired commands until #214 realigns it. Checked on paper traces, not run live.
- **US-212-9** (P2): Settle the deferred prompt-audit findings - As the maintainer, have the 20 findings and 4 remainders of group G-21 settled in the rewrite. SC-006 missed: 1,037 to 850 lines against a target of 675, and 19.5% more words.

**Stories source of truth**: `specs/212-consolidate-plan/spec.md`. Evidence: live runs of the real command, 92 of 103 suites passing with the same 11 failures as before the change (SC-009), and a clean security scan. Open points for #213, #214 and #265 are in `specs/212-consolidate-plan/handover.md`.
