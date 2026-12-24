---
name: aod-run
description: Full lifecycle orchestrator that chains all 6 AOD stages (Discover, Define, Plan, Build, Deliver, Document) with disk-persisted state for session resilience and governance gates at every boundary. Use this skill when you need to run the full lifecycle, orchestrate stages, resume orchestration, or check orchestration status.
user-invocable: false
---

# Full Lifecycle Orchestrator Skill

## Purpose

Single-command lifecycle orchestrator that chains all 6 AOD stages autonomously, pausing at governance gates for Triad sign-offs and persisting state to disk for session resilience. After Deliver completes, Document runs automatically as Stage 6.

**Entry Points**:
- Raw idea: `"description"` → start at Discover
- Issue number: `#NNN` or `NNN` → resume from issue's current stage
- Resume: `--resume` → continue from last state checkpoint
- Status: `--status` / `--status #NNN` → read-only display

**State File**: `.aod/run-state.json` (atomic write-then-rename via `run-state.sh`)

## Navigation

| Section | Purpose | Location |
|---------|---------|----------|
| [Step 1: Route by Mode](#step-1-route-by-mode) | Entry point routing | This file |
| [Step 2: Core State Machine Loop](#step-2-core-state-machine-loop) | Central orchestration logic | This file |
| [Plan Substage Tracking](#plan-substage-tracking) | Spec → project_plan → tasks | This file |
| [Stage Skill Mapping](#stage-skill-mapping) | Stage-to-skill invocation table | This file |
| [Post-Stage Context Extraction](#post-stage-context-extraction) | Artifact discovery after each stage | This file |
| [Stage Map Display](#stage-map-display) | Visual progress indicators | This file |
| [Transition Messages](#transition-messages) | Stage transition headers | This file |
| [GitHub Integration](#github-integration) | Label updates after stage completion | This file |
| [Error Logging](#error-logging) | Error/event capture in state file | This file |
| Governance Gate Detection | Reading approval/rejection from frontmatter | `references/governance.md` |
| Governance Tier | Light/Standard/Full gate rules | `references/governance.md` |
| Rejection / Retry / Circuit Breaker / Blocked | Governance result handling | `references/governance.md` |
| New Idea / Issue / Resume / Status Entry | Mode-specific handlers | `references/entry-modes.md` |
| Dry-Run Entry | `--dry-run` preview handler (read-only) | `references/dry-run.md` |
| Corrupted State / Lifecycle Complete | Error and completion handlers | `references/error-recovery.md` |

## Execution

When this skill is invoked, the command file passes a parsed mode and arguments:

```
Mode: {idea | issue | resume | status}
Issue: {number or "none"}
Idea: {text or "none"}
DryRun: {true or false}
```

### Step 1: Route by Mode

First, print the native-enforcement notice once per invocation (non-blocking, always exits 0; skip when the script is absent): `[ -f .aod/scripts/bash/enforcement-check.sh ] && bash .aod/scripts/bash/enforcement-check.sh --notice`.

Read the mode and DryRun flag from the invocation context. Route to the appropriate handler:

**DryRun + Status check (first)**: If `DryRun == true` AND `Mode == status`, display `"Note: --status is already read-only. --dry-run flag ignored."` and route to Status Entry as normal.

**DryRun check (second)**: If `DryRun == true` (and Mode is NOT `status`):

You MUST use the Read tool to load `references/dry-run.md` before proceeding with dry-run handling. Do NOT rely on memory of prior dry-run content. If the file cannot be read, display an error and STOP.

Follow the Dry-Run Entry instructions from that file. The Dry-Run Entry handler will perform read-only detection and display a preview, then exit without entering the Core Loop.

**Mode routing (if DryRun is false)**:

You MUST use the Read tool to load `references/entry-modes.md` before proceeding with any entry mode handler. Do NOT rely on memory of prior entry mode content. If the file cannot be read, display an error and STOP.

| Mode | Handler | Description |
|------|---------|-------------|
| `idea` | New Idea Entry (in entry-modes.md) | Create initial state, start at Discover |
| `issue` | Issue Entry (in entry-modes.md) | Read GitHub Issue, create/load state, resume |
| `resume` | Resume Entry (in entry-modes.md) | Load state file, validate, continue |
| `status` | Status Entry (in entry-modes.md) | Read-only display, then exit |

After the entry handler sets up state, all modes (except `status`) converge to the **Consent Prompt**, then the **Core Loop**.

### Step 1b: Autonomous Mode Consent

Before entering the Core Loop, display the autonomous mode consent prompt and capture the user's choice. This is the **only** human interaction point in the entire autonomous run, except after a resume at Define or the `spec` substage (Core Loop step 8) and after [an owner's stop in Plan](#after-an-owners-stop-in-plan).

**Display**:

```
AOD ORCHESTRATOR — Autonomous Mode
====================================
This will run the full lifecycle autonomously:

  Discover → Define → Plan → Build → Deliver → Document

Autonomous mode will:
  - Auto-select defaults for all interactive prompts
  - Accept the scope at Define for you (recorded as automatic). After a resume at Define, you are asked instead
  - Accept the plan for you (recorded as automatic), except after a stop at the plan decision, where you are asked
  - Auto-retry governance rejections (up to 3 attempts)
  - Halt on circuit breaker or BLOCKED (requires manual fix + resume)
  - Resume with `/aod.run --resume` if a run is interrupted

All decisions are logged to run-state.json for post-run review.

Proceed? (Y/n)
```

**Handle response**:
- **Yes (or empty/default)**: Set `autonomous_mode = true`. All stage skill invocations will include `--autonomous` in args. Continue to Core Loop.
- **No**: Set `autonomous_mode = false`. Skills are invoked without `--autonomous` (interactive mode). Continue to Core Loop.

**On resume** (`--resume`): If the state file contains `"autonomous_mode": true`, skip the consent prompt and continue in autonomous mode. Do not re-ask.

#### Startup preflight: mode resolution (both modes)

Run once, after the consent prompt and before the Core Loop. This step applies in split and single mode alike, because it is what decides the mode. Full behavior: [`docs/guides/PR_PER_CYCLE.md`](../../../docs/guides/PR_PER_CYCLE.md).

1. Resolve the mode. When the feature is known (resume, or already on its feature branch) run `source .aod/scripts/bash/aod-config.sh && aod_pr_mode "{NNN}" [--autonomous]` (add `--autonomous` when `autonomous_mode == true`). If this wrote `.aod/pr-mode/{NNN}`, commit it as `chore({NNN}): pin pr_per_cycle=<mode>` with the trailer `Co-Authored-By: Claude <noreply@anthropic.com>`. For a new idea with no feature yet run `aod_pr_mode_from_config`.
2. rc 4 (`invalid_config`) with `autonomous_mode == true`: log to `error_log` and halt with `invalid_config` before any stage runs. Interactive: warn and continue in split mode. rc 6 (ambiguous feature branch) halts as `precondition_failed`. These two halts are mode-neutral on purpose: when the config or the branch set cannot be resolved, the mode is unknown, so the halt cannot depend on it. An unattended run must not guess.

<!-- pr_per_cycle:single -->
#### Startup preflight: gh check (single mode)

When step 1 above resolved `single` and `autonomous_mode == true`: check `command -v gh`, `gh --version` is 2.40 or newer, and `gh auth status --hostname <host>` succeeds. On any failure halt with `gh_unavailable` before any stage runs.
<!-- /pr_per_cycle:single -->

### Step 2: Core State Machine Loop

This is the central orchestration logic. It runs after any entry handler has established or loaded state.

**Loop algorithm**:

1. **Read loop context**: Use Bash to read loop context via `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_get_loop_context'` — returns `{stage}|{substage}|{stage_status}` (e.g., `plan|spec|in_progress`). Parse the pipe-delimited result. **Do not use `aod_state_read` here** — the compound helper extracts only the 3 fields needed for routing.
2. **Check completion**: If stage_status from step 1 indicates all stages may be complete, verify by checking all 6 stage statuses via `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_get_multi ".stages.discover.status" ".stages.define.status" ".stages.plan.status" ".stages.build.status" ".stages.deliver.status" ".stages.document.status"'`. If all show `completed`: You MUST use the Read tool to load `references/error-recovery.md`, then follow the Lifecycle Complete instructions. Do NOT rely on memory of prior error-recovery content. If the file cannot be read, display an error and STOP. **Note**: If `.stages.document.status` returns null (legacy 5-stage state file), treat as `pending`.
3. **Determine next stage**: Use the `current_stage` and `stage_status` from step 1. If status is `"completed"`, advance to the next stage in sequence: `discover` → `define` → `plan` → `build` → `deliver` → `document`
4. **Handle Plan substages**: If `current_stage` is `plan`, use the `substage` from step 1 and cycle through `spec` → `project_plan` → `tasks`. Only advance past Plan when all 3 substages complete. When advancing between substages, follow the stage transition rule (step 11a); the next substage reads its artifacts from disk.
5. **Write pre-stage checkpoint**: Update state with `current_stage` status = `"in_progress"` and current timestamp. Write atomically via `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_write '"'"'<json>'"'"''`.
6. **Display stage map**: Show current progress (see [Stage Map Display](#stage-map-display))
7. **Display transition message**: Show formatted header for the stage about to execute (see [Transition Messages](#transition-messages))
7a. **Pre-Build transition**: Follow step 11a. The Build skill reads tasks.md, plan.md and agent-assignments.md from disk.
8. **Invoke stage skill**: Use the Skill tool to invoke the appropriate stage skill (see [Stage Skill Mapping](#stage-skill-mapping)). Pass required context (idea text, issue number, artifact paths from prior stages). For the `spec` substage, run the [pair check](#pair-check-spec-substage) instead: it completes the substage (continue at step 11), follows Rejection or Blocked Handling, or invokes `aod.define` (continue at step 9). For the `project_plan` substage, invoke `aod.plan`. For the `tasks` substage, run the [plan check](#plan-check-tasks-substage) instead: it completes the substage (continue at step 11) or invokes `aod.plan` (continue at step 9). **After an owner's stop**: when a run is resumed at `define` or at the `spec` substage, and spec.md is already on disk, make this and every later `aod.define` call of the run without `--autonomous`, Rejection and Blocked Handling retries included, also when `autonomous_mode == true`. The files cannot show whether the owner had stopped, so the owner is asked. When such a call will open at the acceptance step (the pair is approved with no `owner_acceptance`), print `Resuming at your scope decision.` before it. Plan has [its own rule](#after-an-owners-stop-in-plan); the other stages follow the consent answer.
9. **Detect governance result**: After the skill returns, read the verdicts from the sign-offs in the files on disk (for Plan, `owner_acceptance` too). Do not use the governance cache: the skill may have changed them since a verdict was cached, and a cached approval could hide a withdrawn one. You MUST use the Read tool to load `references/governance.md` before proceeding with governance gate detection. Do NOT rely on memory of prior governance content. If the file cannot be read, display an error and STOP. Follow the Governance Gate Detection and Governance Tier instructions from that file. Apply tier-specific rules.

   **Parallel Triad Reviews**: Never for Define or Plan: those commands run their own reviews, and step 9 only reads the result. When a governance gate requires multiple reviewers, execute reviews **in parallel** using multiple Agent tool calls in a single message:

   1. **Parallel execution**: Run `mkdir -p .aod/results` first. Launch all required reviewers simultaneously via Agent tool calls in one message. Each reviewer runs in its own agent context, preventing cross-contamination. Each review prompt ends with the return shape: `Write your full review to .aod/results/{agent}-{NNN}-{stage}.md, then return: STATUS: [APPROVED | APPROVED_WITH_CONCERNS | CHANGES_REQUESTED | BLOCKED], a summary of up to 13 lines, then DETAILS: .aod/results/{agent}-{NNN}-{stage}.md` (canonical text: `.claude/agents/_AGENT_BEST_PRACTICES.md` § Return Contract). If a reviewer asks for a "REPRO REQUEST", reply "REPRO REQUEST not honored in /aod.run" and continue.
   2. **Cache all verdicts**: After all reviewers return, cache each verdict via `aod_state_cache_governance` before evaluating the aggregate result.
   3. **Aggregate evaluation**: After all reviewers complete, evaluate the combined result. If **any** reviewer returned CHANGES_REQUESTED or BLOCKED, handle per step 10 (use the most severe status).
   4. **Same checklists and criteria**: Parallel execution uses the same reviewers, review prompts, and approval criteria as sequential — only the execution model changes.

   **Context note**: Parallel reviews are safe with 1M context. Each reviewer runs in an isolated agent context, so there is no cross-reviewer drift. Re-grounding (see below) applies **once after all reviewers return**, not between each reviewer.
10. **Handle result**:

    **Return rule (Define and `spec`), before the bullets.** This step marks the stage completed and step 12 moves the label. So each time `aod.define` has returned, whether Define was the current stage or it was called from the `spec` substage, apply these in order before either is marked completed:

    1. Define ended on an error: S0, S2, a number conflict, no issue, a spec check that still fails, or a revision that could not be applied. Log a `stage_error` with Define's message, save the state, print the text below, and exit. Do not re-invoke, whatever sign-offs are on disk.
       ```
       Define stopped: {Define's message}
       Fix that, then resume with: /aod.run --resume
       ```
    2. A sign-off is BLOCKED or CHANGES_REQUESTED: Blocked or Rejection Handling (bullets below).
    3. Approved, no `owner_acceptance` in spec.md: the owner stopped at acceptance. (A call with `--autonomous`, or under Light, always leaves the key.) Save `current_stage: define`, `current_substage: null`, `stages.define.status: in_progress` and `stages.define.completed_at: null`, print the resume text, and exit. This holds for a call from the `spec` substage too, so a resume cannot walk past the stop.
       ```
       bash -c 'source .aod/scripts/bash/run-state.sh && s="$(aod_state_read | jq ".current_stage = \"define\" | .current_substage = null | .stages.define.status = \"in_progress\" | .stages.define.completed_at = null")" && aod_state_write "$s"'
       ```
       ```
       Stopped before you accepted the scope. State saved to .aod/run-state.json
       Resume with: /aod.run --resume (it asks for your decision again)
       ```
    4. A required sign-off ([Define gate](references/governance.md#define-gate)) is missing or its status is `null`: as item 1, with `{sign-off} is missing in {file}` as the message. The rule that a missing sign-off means "still in progress" would loop here. The gate's legacy exception for a missing spec.md does not apply, because a finished `aod.define` run leaves a spec.md.
    5. Otherwise, when Define is the current stage, it completes (APPROVED bullet below). When the call came from the `spec` substage, run the pair check again; it completes the substage.

    **Return rule (`aod.plan`), before the bullets.** Each time `aod.plan` has returned, apply these in order before anything is marked completed. Items 1 and 2 come before 3 because both leave rejected or withdrawn sign-offs behind. "Approved" and the required sign-offs are those of the [plan check](#plan-check-tasks-substage).

    1. It ended in any other way than these: accepted or already accepted (`Next: /aod.build`), the owner's Stop at the acceptance, the cap message, the blocked message, `SPEC FINDINGS`, or a request that changes what the feature delivers. For example: P0 to P2, a number that differs from the branch's, an unreadable or empty PRD or spec.md, a checkout that git refused, `--revision` without feedback in an autonomous run, a draft that stopped before the review on an unjustified constitution violation or a question the owner can answer (one that only the spec can settle is item 2), `/aod.analyze` not clean, a revision that could not be applied, or Team-Lead files that still fail. Log a `stage_error` with its message, save the state, print the text below, and exit. Do not re-invoke, whatever sign-offs are on disk.
       ```
       Plan stopped: {aod.plan's message, with every command it names}
       Fix that, then resume with: /aod.run --resume
       ```
       A shrink warning in an autonomous run stops there again on every resume. The way out is in the message: run `/aod.plan #{feature_id}` without `--autonomous`, then resume.
    2. Spec finding (it printed `SPEC FINDINGS`, and `.aod/revision-context.md` names spec.md): log a `governance_rejection`, save the state with the substage unfinished, print the text below, and exit. No retry: the plan cannot fix the spec.
       ```
       Next: /aod.define #{feature_id} --revision
       Then: /aod.run --resume
       ```
    2a. It printed `This changes what the feature delivers`: save as in item 4, print the text of item 2, and exit. This comes before item 3, because the same end can come while sign-offs are still rejected.
    3. A sign-off in either plan file is BLOCKED or CHANGES_REQUESTED: Blocked or Rejection Handling (bullets below).
    4. Approved, no `owner_acceptance` in plan.md: the owner stopped at acceptance. Save `current_stage: plan`, `current_substage: project_plan`, `stages.plan.status: in_progress`, `stages.plan.completed_at: null` and both substages (`project_plan`, `tasks`) as not completed, print the resume text, and exit.
       ```
       bash -c 'source .aod/scripts/bash/run-state.sh && s="$(aod_state_read | jq ".current_stage = \"plan\" | .current_substage = \"project_plan\" | .stages.plan.status = \"in_progress\" | .stages.plan.completed_at = null | .stages.plan.substages.project_plan.status = \"in_progress\" | .stages.plan.substages.tasks.status = \"pending\"")" && aod_state_write "$s"'
       ```
       ```
       Stopped before you accepted the plan. State saved to .aod/run-state.json
       Resume with: /aod.run --resume (it asks for your decision again)
       ```
    5. A required sign-off is missing or its status is `null`: as item 1, with `{sign-off} is missing in {file}` as the message. The rule that a missing sign-off means "still in progress" would loop here.
    6. Otherwise the substage completes (APPROVED bullet below). After `project_plan`, the plan check completes `tasks` without a call.

    **Return rule (`aod.build`), before the bullets.** Each time `aod.build` has returned, first follow "After Build completes" below. When it stops there, mark nothing completed, leave out steps 11 and 12, and exit.

    - **APPROVED / APPROVED_WITH_CONCERNS**: Mark stage completed in state, record artifacts, write checkpoint, continue loop
    - **CHANGES_REQUESTED**: Follow the Rejection Handling instructions in `references/governance.md` (re-read if not already loaded). This includes Retry Tracking and Max-Retry Circuit Breaker checks.
    - **BLOCKED**: Follow the Blocked Handling instructions in `references/governance.md` (re-read if not already loaded).
    - **No governance gate for this stage/tier**: Mark completed, continue
11. **Write post-stage checkpoint**: Update state with completion status, artifacts, governance results, timestamp. Write atomically via `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_write '"'"'<json>'"'"''`.
11a. **Stage transition** (all stage transitions): The completed stage's results are already in `run-state.json` (status, artifact paths, governance verdicts; step 11). The next stage reads its inputs from disk: artifacts via the Read tool, state via `aod_state_get` / `aod_state_get_multi`. Do not rely on earlier conversation content for artifact text; re-read the file.
12. **Update GitHub Issue label**: If `gh` available, update stage label (see [GitHub Integration](#github-integration))
13. **Loop**: Return to step 1

**Re-grounding policy** (context-thrifty): Re-read reference files only when variable-length output has been injected into context since the last read. This prevents template drift without wasting context on redundant reads.

- **After governance reviews**: If reviewer feedback, rejection details, or override justifications produced significant output (>50 lines), re-read `references/governance.md` before continuing the loop. With parallel reviews, this applies **once after all reviewers return**, since each reviewer runs in an isolated agent context.
- **After rejection/blocked handling**: Re-read `references/governance.md` before re-entering the loop, since user interaction and error display inject variable-length content.
- **After lifecycle complete display**: Re-read `references/error-recovery.md` to ensure the completion template is followed exactly.
- **Skip re-grounding** when: the previous step produced minimal output (stage map display, short status messages, cache hits). Unnecessary re-reads waste ~4-7K tokens each.

**Stage sequence**: `discover` → `define` → `plan` (spec → project_plan → tasks) → `build` → `deliver` → `document`

**Exit conditions**:
- All stages completed → display lifecycle summary (6/6)
- BLOCKED with no resolution → save state, exit
- User chooses to pause → save state, exit
- Session ends → user resumes with `--resume` in new session

### Plan Substage Tracking

The Plan stage contains 3 substages executed in strict sequence. The orchestrator tracks each substage independently and only advances past Plan when all 3 are complete.

**Substage sequence**: `spec` → `project_plan` → `tasks`

**Algorithm** (detailed expansion of Core Loop step 4):

1. **When entering Plan stage**: If `current_substage` is null, set it to `spec` (first substage). Update state: `stages.plan.status = "in_progress"`, `stages.plan.started_at = {now}`, `current_substage = "spec"`.

2. **Determine active substage**: Read `current_substage` from state. Check the substage's status in `stages.plan.substages.{substage}.status`:
   - If `"completed"`: Advance to next substage in sequence
   - If `"pending"` or `"in_progress"`: This is the active substage to execute

3. **Substage advancement logic**:
   - `spec` completed → set `current_substage = "project_plan"`, set `stages.plan.substages.project_plan.status = "in_progress"`. Follow the stage transition rule (step 11a).
   - `project_plan` completed → set `current_substage = "tasks"`, set `stages.plan.substages.tasks.status = "in_progress"`. Follow the stage transition rule (step 11a).
   - `tasks` completed → set `current_substage = null`, mark overall Plan stage as `"completed"`, set `stages.plan.completed_at = {now}`

3a. **Substage transition**: Follow the stage transition rule (step 11a). The substage state (`current_substage` and its status in `stages.plan.substages`) is written by the checkpoint in step 4. The next substage reads its artifacts from disk, using the paths in `stages.plan.substages.{prior_substage}.artifacts`.

4. **Write substage checkpoint**: After each substage transition, write state atomically. This ensures that if the session dies between substages, the orchestrator can resume at the correct substage.

5. **Skill invocation per substage**:
   - `spec` substage → run the [pair check](#pair-check-spec-substage) below (the substage has no skill of its own)
   - `project_plan` substage → invoke the `aod.plan` skill, which drafts and reviews plan.md and tasks.md together, then apply its Return rule (step 10)
   - `tasks` substage → run the [plan check](#plan-check-tasks-substage) below

6. **Governance per substage**: Each substage has its own governance gate, read from disk, never from the governance cache:
   - `spec`: pair approved ([pair check](#pair-check-spec-substage))
   - `project_plan`: the Return rule for `aod.plan` (step 10), which reads both plan files
   - `tasks`: the [plan check](#plan-check-tasks-substage)

7. **Display**: When displaying the stage map during Plan, show the active substage:
   ```
   [>] Plan (spec)       — spec substage in progress
   [>] Plan (plan)       — project_plan substage in progress
   [>] Plan (tasks)      — tasks substage in progress
   ```

#### Pair check (`spec` substage)

This is the substage's action, not a gate, so it runs under every tier, Light included. Read spec.md and the PRD from disk, never from the governance cache. The PRD is the one named in spec.md's `prd_reference`; when that key or file is missing, check spec.md only. With no spec.md, the PRD is `docs/product/02_PRD/{NNN}-*.md`.

The pair's sign-offs are spec.md's `pm_signoff`, the PRD's `pm_signoff` and the PRD's `architect_signoff` (if it has one). No other entry counts: not a legacy `techlead_signoff`, and not spec.md's `architect_signoff` or `techlead_signoff`, which stay `null` at Define. The pair is approved when each of its sign-offs is `APPROVED`, `APPROVED_WITH_CONCERNS` or `BLOCKED_OVERRIDDEN`.

First match wins:

| Found | Action |
|-------|--------|
| The pair is approved | Record spec.md (see After Plan:spec) and complete the substage |
| A sign-off is BLOCKED | Blocked Handling (`references/governance.md`) |
| A sign-off is CHANGES_REQUESTED | Rejection Handling (`references/governance.md`), which writes the revision context and calls `aod.define --revision`; then this check again |
| spec.md is missing, or a sign-off has no verdict (it is missing, or its status is `null`) | Invoke `aod.define` with Define's arguments, then apply the Return rule (step 10) |

When Blocked or Rejection Handling ends in a pause, halt or abort, add to its message: `After fixing the files, run /aod.define #{feature_id} for a new review, then /aod.run --resume.`

#### Plan check (`tasks` substage)

This is the substage's action, so it runs under every tier. Read `specs/{NNN}-*/plan.md` and `tasks.md` from disk.

A sign-off is approved when its status is `APPROVED`, `APPROVED_WITH_CONCERNS` or `BLOCKED_OVERRIDDEN`. plan.md is approved when its `pm_signoff` and `architect_signoff` are approved, and its `techlead_signoff` too if it has one (an inline `null`, as in an old plan.md, is not one). tasks.md needs all three.

- Both plan files are approved and plan.md has `owner_acceptance`: complete the substage and call nothing.
- Otherwise: invoke `aod.plan`, then apply its Return rule (step 10).

#### After an owner's stop in Plan

Before the first `aod.plan` call of a run, read the two plan files. When both are approved and plan.md has no `owner_acceptance`, the plan still waits for the owner: print `Resuming at your plan decision.`, and make this and every later `aod.plan` call of the run without `--autonomous`, retries included, also when `autonomous_mode == true`. The rule looks at the files, not at how the run started, because `/aod.run #NNN` without a saved state is not a resume.

### Stage Skill Mapping

Each lifecycle stage maps to an existing AOD skill invoked via the Skill tool. The orchestrator delegates all stage work — it never re-implements stage logic.

| Stage | Substage | Skill to Invoke | Skill Tool Name | Arguments to Pass |
|-------|----------|----------------|-----------------|-------------------|
| Discover | — | Discovery flow | `aod.discover` | `--autonomous "{idea_text}"` (if autonomous_mode) or idea text only |
| Define | — | PRD and spec creation | `aod.define` | `--autonomous #{feature_id} {feature_title}` (if autonomous_mode, unless Core Loop step 8 "After an owner's stop" applies) or `#{feature_id} {feature_title}` |
| Plan | spec | Pair check | — (check); on a miss `aod.define` | On a miss, the same as Define |
| Plan | project_plan | Plan, tasks and Triad review | `aod.plan` | `--autonomous #{feature_id} --orchestrated` (if autonomous_mode, unless [After an owner's stop in Plan](#after-an-owners-stop-in-plan) applies) or `#{feature_id} --orchestrated`; a retry adds `--revision` |
| Plan | tasks | Plan check | — (check); on a miss `aod.plan` | On a miss, the same as `project_plan` |
| Build | — | Implementation | `aod.build` | `--orchestrated --autonomous` (if autonomous_mode) or `--orchestrated` only |
| Deliver | — | Delivery retrospective | `aod.deliver` | `--autonomous "FEATURE: {NNN} - {name}" {deliver_flags...}` (if autonomous_mode) or `"FEATURE: {NNN} - {name}" {deliver_flags...}` (interactive). `{deliver_flags...}` expands the per-feature flags forwarded from `/aod.orchestrate` via the Task description (e.g. `--no-tests="<reason>"`). When `/aod.run` is invoked standalone (not via `/aod.orchestrate`), `{deliver_flags...}` is empty. See aod-orchestrate SKILL.md Step 4.7 and Step 7.1.1 step 2.5 for the upstream contract. |
| Document | — | Documentation review | `aod.document` | `--autonomous` (if autonomous_mode) or no args |

<!-- pr_per_cycle:single -->
#### Deliver args (single mode)

When the pin is `single`, append `--orchestrated` to the Deliver args in both interactive and autonomous runs, for example `args: "--orchestrated --autonomous FEATURE: {NNN} - {feature_name} {deliver_flags...}"` (autonomous) or `args: "--orchestrated FEATURE: {NNN} - {feature_name} {deliver_flags...}"` (interactive). Deliver then never starts `/aod.document`; Document runs as its own stage and merges once through `pr-closeout.sh`. Split args are unchanged.
<!-- /pr_per_cycle:single -->

**Invocation pattern**: Use the Skill tool with `skill: "{skill_name}"` and pass arguments as `args: "{arguments}"`.

**Context passing between stages** (FR-012):
- After **Discover** completes: extract GitHub Issue number from discovery output; store in state as `github_issue`
- After **Define** completes: PRD path is at `docs/product/02_PRD/{NNN}-*.md` and spec path at `specs/{NNN}-*/spec.md`; store both in state artifacts
- After **Plan:spec** completes: spec path is at `specs/{NNN}-*/spec.md`; store in state artifacts
- After **Plan:project_plan** completes: plan path is at `specs/{NNN}-*/plan.md`; store in state artifacts
- After **Plan:tasks** completes: tasks path is at `specs/{NNN}-*/tasks.md`; store in state artifacts
- After **Build** completes: implementation files tracked via tasks.md `[X]` markers
- After **Deliver** completes: delivery summary and metrics captured

**Argument formatting per stage**:

When `autonomous_mode == true`, prepend `--autonomous` to all skill args:

- **Discover**: `args: "--autonomous {idea_text}"` — pass flag + raw idea description
- **Define**: `args: "--autonomous #{feature_id} {feature_title}"` — flag, issue number, feature title/topic. The number comes before the title because a title can itself contain `#45`
- **Plan stages** (`project_plan`, and `tasks` on a miss): `args: "--autonomous #{feature_id} --orchestrated"` — the number is passed so that a wrong branch is noticed. The `spec` substage, on a miss, passes Define's args
- **Build**: `args: "--orchestrated --autonomous"` — both flags enable orchestrated + autonomous modes
- **Deliver**: `args: "--autonomous FEATURE: {NNN} - {feature_name} {deliver_flags...}"` — flag + feature info + optional per-feature deliver flags forwarded from `/aod.orchestrate` (e.g. `--no-tests="<reason>"`). When `/aod.run` is invoked standalone (not via orchestrator), `{deliver_flags...}` is empty. See `aod-orchestrate` SKILL.md Step 4.7 + 7.1.1 step 2.5 for the upstream contract.
- **Document**: `args: "--autonomous"` — flag only; skill reads context from branch

When `autonomous_mode == false` (interactive), omit `--autonomous`:

- **Discover**: `args: "{idea_text}"`
- **Define**: `args: "#{feature_id} {feature_title}"`
- **Plan stages** (`project_plan`, and `tasks` on a miss): `args: "#{feature_id} --orchestrated"`; the `spec` substage, on a miss, passes Define's args
- **Build**: `args: "--orchestrated"`
- **Deliver**: `args: "FEATURE: {NNN} - {feature_name} {deliver_flags...}"` — `{deliver_flags...}` expansion is empty unless forwarded from `/aod.orchestrate` (see Stage Skill Mapping table note)
- **Document**: no args

### Post-Stage Context Extraction

After each stage skill returns, the orchestrator extracts context from the produced artifacts and updates the state file. This ensures subsequent stages receive the correct inputs.

**After Discover completes**:

1. The Discover skill creates a GitHub Issue and outputs the issue number. Read the orchestration output to find the issue number.
2. Use Bash to scan for new GitHub Issues: `gh issue list --label "stage:discover" --json number,title --limit 5` (if `gh` available)
3. Update state fields:
   - `github_issue`: Set to the issue number
   - `feature_id`: Zero-pad the issue number to 3 digits (e.g., `22` → `"022"`)
   - `branch`: Set to `{feature_id}-{feature_name}` (e.g., `"022-add-dark-mode-toggle"`)
4. Create the feature branch if not already on it: `git checkout -b {branch}` (or confirm current branch matches)
5. Record artifacts: Add the GitHub Issue URL to `stages.discover.artifacts`
6. Write updated state atomically

#### Mode pin after Discover (both modes)

Right after step 4 (`git checkout -b {branch}`), run `source .aod/scripts/bash/aod-config.sh && aod_pr_mode "{feature_id}" [--autonomous]` to write the pin (a `split` pin for split features, a `single` pin for single), then commit it as `chore({feature_id}): pin pr_per_cycle=<mode>` with the trailer `Co-Authored-By: Claude <noreply@anthropic.com>`. This closes the mode-drift window across Build. Skip the commit when the pin already exists and is tracked.

**After Define completes**:

1. Use Glob to find the PRD: `docs/product/02_PRD/{NNN}-*.md` where NNN is `feature_id`
2. Use Glob to find the spec: `specs/{NNN}-*/spec.md`
3. Record artifacts: Add the PRD path and the spec path (when spec.md exists) to `stages.define.artifacts`
4. Write updated state atomically

**After Plan:spec completes**:

1. Use Glob to find the spec: `specs/{NNN}-*/spec.md`
2. Record artifacts: Add the spec path to `stages.plan.substages.spec.artifacts`
3. Write updated state atomically

**After Plan:project_plan completes**:

1. Use Glob to find the plan: `specs/{NNN}-*/plan.md`
2. Record artifacts: Add the plan path to `stages.plan.substages.project_plan.artifacts`
3. Write updated state atomically

**After Plan:tasks completes**:

1. Use Glob to find tasks and assignments: `specs/{NNN}-*/tasks.md`, `specs/{NNN}-*/agent-assignments.md`
2. Record artifacts: Add paths to `stages.plan.substages.tasks.artifacts`
3. Mark overall Plan stage as completed
4. Write updated state atomically

**After Plan:tasks completes (continued) — Build Display**:

After recording Plan:tasks artifacts and before the Core Loop advances to Build:

1. Read `agent-assignments.md` from `specs/{NNN}-*/agent-assignments.md`
2. Count the number of waves (sections labeled "Wave 1", "Wave 2", etc.)
3. Initialize build progress in state (read-modify-write; other keys are kept):
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && s="$(aod_state_read | jq ".build_progress = {total_waves: {wave_count}, completed_waves: 0, session_breaks: []}")" && aod_state_write "$s"'
   ```
4. Display:
   ```
   --- BUILD ---
   Waves: {wave_count}
   ```

**After Build completes**:

1. Read tasks.md from `specs/{NNN}-*/tasks.md`
2. Count total tasks (lines matching `- [ ]` or `- [X]`)
3. Count completed tasks (lines matching `- [X]`)
4. Determine the last completed wave by reading `agent-assignments.md` and cross-referencing completed tasks
5. **If completed < total (session break protocol)**:
   - Parse the `AOD_BUILD_RESULT` comment from build output
   - Log in error_log with type `"build_incomplete"` and message including wave progress
   - Update `build_progress` in state:
     ```
     bash -c 'source .aod/scripts/bash/run-state.sh && s="$(aod_state_read | jq ".build_progress.total_waves = {total} | .build_progress.completed_waves = {N}")" && aod_state_write "$s" && aod_state_append ".build_progress.session_breaks" '"'"'{"session":{session_count},"waves_completed":"{range}","timestamp":"{now}"}'"'"''
     ```
   - Log the session break decision to `autonomous_decisions`:
     ```
     bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_append ".autonomous_decisions" '"'"'{"decision":"session_break","reason":"Build incomplete: {completed}/{total} tasks after wave {N}","timestamp":"{now}"}'"'"''
     ```
   - Display the session break message:
     ```
     AOD ORCHESTRATOR — Session Break
     ==================================
     Feature: {feature_name} (#{github_issue})
     Build: Wave {N}/{total_waves} complete ({completed_tasks}/{total_tasks} tasks)

     Build stopped before all tasks completed: {cause from the AOD_BUILD_RESULT reason, or "unknown"}.
     Resolve the cause shown above, then run `/aod.run --resume`.
     ```
   - **STOP** — Do NOT continue to Deliver. Exit the Core Loop.
6. **If completed == total, but the last `AOD_BUILD_RESULT` of this run does not say `COMPLETE`** (or there is none): Build did not finish. Add an entry of type `build_stopped` with the reason to `error_log`. Leave Build `in_progress`. Show:
   ```
   AOD ORCHESTRATOR — Build stopped
   ================================
   Feature: {feature_name} (#{github_issue})
   All {total} tasks are done, but Build did not finish: {reason in words}.
   {for a review or the design check: Details: specs/{dir}/build-review.md}
   {Next step}, then /aod.run --resume.
   ```

   | Reason | In words | Next step |
   |---|---|---|
   | `checkpoint_rejected`, `final_review_rejected` | the {checkpoint \| final review} rejected it three times | Run /aod.build to decide |
   | `checkpoint_blocked`, `final_review_blocked` | the {checkpoint \| final review} blocked it | Run /aod.build to decide |
   | `design_check_stopped` | you stopped at the design check | Run /aod.build |
   | `plan_changed`, `plan_not_approved` | {the PRD or spec changed after the plan was approved \| the plan is not approved} | Run /aod.plan #{github_issue} |
   | none, or any other | {the reason as it is \| unknown, no result was reported} | Run /aod.build |

   **STOP** — Do NOT continue to Deliver. Exit the Core Loop.
7. **If completed == total and it says `COMPLETE`**: Mark Build as completed, continue to Deliver
8. Record artifacts: Add `"tasks.md (all tasks completed)"` to `stages.build.artifacts`
9. Write updated state atomically

**After Deliver completes**:

1. The deliver stage produces a delivery summary
2. **Check for halt record** — before marking Deliver as completed, inspect `.aod/state/deliver-{NNN}.halt.json` (where `NNN` is the zero-padded `feature_id` from state). The `/aod.deliver` skill writes this file when it halts for review per the three-channel halt protocol.

   **Exit-code taxonomy**:

   | Code | Meaning | `/aod.run` policy |
   |------|---------|-------------------|
   | 0 | Success | Proceed to Document stage |
   | 10 | Halted for review (E2E fail, AC-coverage fail, or abandoned heal) | Halt lifecycle; emit halt record to operator; do NOT advance to Document |
   | 11 | Lockfile conflict (concurrent `/aod.deliver` live) | Halt lifecycle; log holding PID from lockfile; operator resolves |
   | 12 | Abandoned heal sentinel (crash-recovery) | Halt lifecycle; emit manual-cleanup prompt; do NOT auto-retry |
   | 1-9 | Pre-existing delivery errors | Handle per existing stage_error logic (log, surface to operator) |

   **Inspection algorithm**:

   1. Derive the halt-record path: `halt_record_path = ".aod/state/deliver-{NNN}.halt.json"`
   2. Check existence via Bash: `test -f "$halt_record_path" && echo EXISTS`
   3. If the file does NOT exist: assume Deliver succeeded; proceed to step 3 below (record artifacts, continue to Document).
   4. If the file exists, parse it via `jq`:

      ```bash
      jq -r '[.reason, .recovery_status, (.heal_pr_url // "null"), (.heal_pr_number // "null"), (.failing_scenarios | tostring), .timestamp] | @tsv' "$halt_record_path"
      ```

   5. Extract fields: `reason`, `recovery_status`, `heal_pr_url`, `heal_pr_number`, `failing_scenarios`, `timestamp`.

   6. **Emit human-readable halt summary to the operator** (surfaced in stdout via the skill's output):

      ```
      =====================================================
      LIFECYCLE HALT — Deliver stage halted for review
      =====================================================
      Feature: {feature_id} — {feature_name}
      Reason: {reason}
      Recovery Status: {recovery_status}
      Heal-PR: {heal_pr_url} (#{heal_pr_number})
      Failing Scenarios:
        - {scenario_1}
        - {scenario_2}
        ...
      Halted At: {timestamp}
      =====================================================

      Next steps:
      - Review the heal-PR for failure context and attempted fixes
      - Fix the underlying failure, then merge the heal-PR in GitHub after review (hook-enforced: `.claude/hooks/heal-merge-guard.sh`)
      - Re-run /aod.run --resume to retry Deliver after the fix is merged
      ```

   7. **Mark Deliver as halted** in state:

      ```
      bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_write '"'"'{"stages":{"deliver":{"status":"failed","halt_record":{"reason":"{reason}","recovery_status":"{recovery_status}","heal_pr_url":"{heal_pr_url}","heal_pr_number":{heal_pr_number},"failing_scenarios":{failing_scenarios_json},"timestamp":"{timestamp}"}}}}'"'"''
      ```

   8. **Append to error_log** (per Error Logging contract) with `type: "stage_error"` and a summary message.

   9. **Autonomous mode policy**: If `autonomous_mode == true`, the halt is non-recoverable within the current run — the lifecycle stops here. Do NOT advance to Document. The operator resolves via manual heal-PR review, then re-runs `/aod.run --resume` to re-invoke the Deliver stage. Emit an additional line:

      ```
      Autonomous mode: lifecycle halted. Manual intervention required before --resume.
      ```

   10. **Interactive mode policy**: If `autonomous_mode == false`, display the halt summary and prompt:

       ```
       Deliver stage halted for review. Options:
         [Pause / Abort]
       ```

       - **Pause**: Save state, exit cleanly. Operator resumes after fix via `/aod.run --resume`.
       - **Abort**: Save state with `aborted` status, exit.

   11. **Exit the Core Loop** — do NOT advance to Document. The halt is terminal for the current session.

3. Record artifacts: Add `"delivery complete"` to `stages.deliver.artifacts` (only when no halt record is present)
4. Write updated state atomically

**After Document completes**:

1. The document stage produces documentation review artifacts (CHANGELOG updates, docstrings, API docs, code simplification commits)
2. Record artifacts: Add PR URL and commit SHAs from the document branch merge to `stages.document.artifacts`
3. Write updated state atomically
4. You MUST use the Read tool to load `references/error-recovery.md`, then follow the Lifecycle Complete instructions. If the file cannot be read, display an error and STOP.

<!-- pr_per_cycle:single -->
#### After Document completes (single mode)

In single mode, replace steps 2 to 4 above with the following. The decision comes from `gh` state, never from transcript text.

1. Run `bash .aod/scripts/bash/pr-closeout.sh outcome --feature {branch} [--autonomous]` and parse `outcome=<completed|failed|awaiting_merge> pr_url=… merge_commit=… reason=… verify=<pass|not_reverified|skipped|unknown>`.
2. Map the result:
   - `completed`: set `stages.document.status` to `completed`. Record the artifacts `PR {pr_url}` and `merge {merge_commit}` (and `verify {verify}`) in `stages.document.artifacts`. Then follow the Lifecycle Complete instructions in `references/error-recovery.md` (MANDATORY Read; STOP if unreadable).
   - `failed`: set `status` to `failed`, copy the halt record (`.aod/state/document-{NNN}.halt.json`) into `stages.document.halt_record` if present (an interactive CLOSED or missing PR writes none: record the `reason` from the outcome line instead), log it to `error_log`, and stop. No Lifecycle Complete.
   - `awaiting_merge`: set `status` to `in_progress` and `stages.document.outcome` to `awaiting_merge`. Record the artifact `PR {pr_url}`. Print "PR #N is ready and awaiting merge. Merge it or re-run /aod.document, then /aod.run --resume" and stop. No Lifecycle Complete.
3. Write updated state atomically.

**Resume**: `--resume` with Document `failed` or `in_progress` re-invokes Document, which re-enters at closeout, or at post-merge if the PR was merged meanwhile.
<!-- /pr_per_cycle:single -->

### Stage Map Display

Display the stage map after each stage transition to show progress. This is referenced by Core Loop step 6.

**Algorithm**:

1. Read state from `.aod/run-state.json`
2. For each stage in sequence (`discover`, `define`, `plan`, `build`, `deliver`, `document`), determine its display marker:
   - `status == "completed"` → `[x]`
   - `status == "in_progress"` → `[>]`
   - `status == "pending"` → `[ ]`
   - `status == "failed"` → `[!]`
3. For the Plan stage, append the active substage in parentheses if in progress:
   - If `current_substage == "spec"` → `Plan (spec)`
   - If `current_substage == "project_plan"` → `Plan (plan)`
   - If `current_substage == "tasks"` → `Plan (tasks)`
   - If Plan is completed → `Plan`
4. Display the formatted stage map:

```
Stage Map:
  {marker} Discover  {marker} Define  {marker} Plan{substage}  {marker} Build  {marker} Deliver  {marker} Document
```

**Examples**:

Starting a new lifecycle:
```
Stage Map:
  [>] Discover  [ ] Define  [ ] Plan  [ ] Build  [ ] Deliver  [ ] Document
```

After Discover and Define complete, Plan:spec in progress:
```
Stage Map:
  [x] Discover  [x] Define  [>] Plan (spec)  [ ] Build  [ ] Deliver  [ ] Document
```

Mid-lifecycle with Build in progress:
```
Stage Map:
  [x] Discover  [x] Define  [x] Plan  [>] Build  [ ] Deliver  [ ] Document
```

All stages complete:
```
Stage Map:
  [x] Discover  [x] Define  [x] Plan  [x] Build  [x] Deliver  [x] Document
```

### Transition Messages

Display a formatted transition header before each stage begins executing. This is referenced by Core Loop step 7.

**Algorithm** (called by Core Loop step 7, before each stage skill invocation):

1. **Read current state**: Get `current_stage` and `current_substage` from state.

2. **Map stage to number and detail**: Use the lookup table below:

   | `current_stage` | `current_substage` | N | STAGE_NAME | Substage Detail |
   |-----------------|-------------------|---|------------|----------------|
   | `discover` | null | 1 | DISCOVER | — |
   | `define` | null | 2 | DEFINE | — |
   | `plan` | `spec` | 3 | PLAN | sub-stage 1/3: Feature Specification |
   | `plan` | `project_plan` | 3 | PLAN | sub-stage 2/3: Architecture Plan |
   | `plan` | `tasks` | 3 | PLAN | sub-stage 3/3: Task Breakdown |
   | `build` | null | 4 | BUILD | — |
   | `deliver` | null | 5 | DELIVER | — |
   | `document` | null | 6 | DOCUMENT | — |

3. **Format and display**:

   For non-Plan stages:
   ```
   --- STAGE {N}: {STAGE_NAME} ---
   ```

   For Plan substages:
   ```
   --- STAGE 3: PLAN ({substage detail}) ---
   ```

**Examples**:
```
--- STAGE 1: DISCOVER ---
--- STAGE 3: PLAN (sub-stage 1/3: Feature Specification) ---
--- STAGE 4: BUILD ---
```

### GitHub Integration

After each stage completes successfully (governance gate passed), update the GitHub Issue's `stage:*` label to reflect the new current stage. This keeps the GitHub Issue board in sync with the orchestration state (FR-023).

**Algorithm** (called by Core Loop step 12, after post-stage checkpoint):

1. **Check prerequisites**:
   - Read `github_issue` from state. If null (no GitHub Issue for this feature), skip entirely.
   - Check if `gh` CLI is available: `command -v gh >/dev/null 2>&1`. If not, skip silently.
   - Check if `gh` is authenticated: `gh auth status >/dev/null 2>&1`. If not, skip silently.

2. **Determine the new stage label**: Map the newly-completed stage to the next stage in the sequence:

   | Completed Stage | Completed Substage | New Label |
   |-----------------|-------------------|-----------|
   | discover | — | `stage:define` |
   | define | — | `stage:plan` |
   | plan | spec | `stage:plan` (still in Plan) |
   | plan | project_plan | `stage:plan` (still in Plan) |
   | plan | tasks | `stage:build` |
   | build | — | `stage:deliver` |
   | deliver | — | `stage:document` |
   | document | — | `stage:done` |

   **Note**: Plan substage completions (spec, project_plan) do not change the label — the issue stays at `stage:plan` until all 3 substages complete.

3. **Update the label**: Use the `github-lifecycle.sh` function:
   ```
   bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_update_stage {github_issue} {new_stage}'
   ```

4. **Handle failures gracefully**: If the label update fails, log a warning but do not halt orchestration.
   - Display: `"Note: GitHub label update skipped ({reason}). Orchestration continues."`

5. **Backlog refresh**: After updating the label:
   ```
   bash .aod/scripts/bash/backlog-regenerate.sh 2>/dev/null || true
   ```
   This is fire-and-forget — failure does not affect orchestration.

<!-- pr_per_cycle:single -->
#### Label and BACKLOG updates (single mode)

When the pin is `single`, skip the post-Deliver relabel (deliver to document) and the BACKLOG regen (Document sets `stage:document` itself and closeout regenerates BACKLOG on the feature branch), and skip the label and BACKLOG update after Document (closeout sets `stage:done`). This keeps the default branch and the Document working tree clean.
<!-- /pr_per_cycle:single -->

### Error Logging

Capture stage errors and significant events in the state file's `error_log` array for debugging and auditability. Error entries follow Entity 4 schema.

**Algorithm** (called whenever an error or significant event occurs during orchestration):

1. **Build error entry**:

```json
{
  "timestamp": "{current ISO 8601 timestamp}",
  "stage": "{current_stage}",
  "type": "{error_type}",
  "message": "{descriptive error message}",
  "recoverable": true
}
```

2. **Error types** (standardized values for `type` field):

   | Type | When Used | Recoverable |
   |------|-----------|-------------|
   | `stage_error` | A stage skill invocation fails or returns an error | true |
   | `governance_rejection` | A governance gate returns CHANGES_REQUESTED | true |
   | `governance_blocked` | A governance gate returns BLOCKED | true |
   | `circuit_breaker` | Max retries (3) reached on a governance gate | true |
   | `user_abort` | User chose to abort orchestration | true |
   | `artifact_missing` | Artifact recorded in state not found on disk | true |
   | `state_corruption` | State file failed validation | true |
   | `github_error` | GitHub CLI operation failed | true |
   | `skill_invocation_error` | Skill tool invocation returned unexpected result | true |

3. **Append to state**: Use the `aod_state_append` function:
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_append ".error_log" '"'"'{"timestamp":"...","stage":"...","type":"...","message":"...","recoverable":true}'"'"''
   ```

4. **When to log errors**:
   - **Stage skill failure**: When a Skill tool invocation produces an error or unexpected output
   - **Governance gate rejection**: Also tracked in `gate_rejections`, log summary in `error_log`
   - **Circuit breaker activation**: When max retries are reached
   - **User abort**: When the user chooses to abort
   - **Artifact inconsistency**: When resume validation detects missing artifacts
   - **State corruption**: When the state file fails validation
   - **GitHub errors**: When `gh` CLI operations fail

5. **Error entries are append-only**: Never remove or modify existing error log entries. The log provides a chronological audit trail.

   | Type | When Used | Recoverable |
   |------|-----------|-------------|
   | `build_incomplete` | Post-build verification finds incomplete tasks | true |
   | `build_stopped` | All tasks are done, but Build did not report `COMPLETE` | true |

### Adaptive Session Management

Builds run every wave in one invocation. If a build stops before all tasks complete, the orchestrator records a session break and the user resumes with `/aod.run --resume`.

**Session breaks are reactive, not predictive**: Token heuristics don't work — Claude Code doesn't expose token usage to skills. Instead, `aod.build` runs waves until either all complete (`AOD_BUILD_RESULT:COMPLETE`) or stops early (`AOD_BUILD_RESULT:PARTIAL`). Post-build verification in the orchestrator then triggers a session break if tasks remain incomplete.

**State fields for session management**:

| Field | Type | Description |
|-------|------|-------------|
| `session_strategy` | string or null | Legacy; no longer written. Kept null for compatibility |
| `estimated_sessions` | number or null | Legacy; no longer written. Kept null for compatibility |
| `build_progress` | object | `{total_waves, completed_waves, session_breaks[]}` — updated after each build run |
| `autonomous_decisions` | array | Log of automated decisions (session breaks, auto-retries) for post-run review |

**Resume-after-break flow**: When `aod.run --resume` loads a state where Build is `in_progress`, it re-invokes `aod.build --orchestrated --autonomous`. Build's Step 1.6 detects completed waves via `[X]` markers and continues from the next incomplete wave. This repeats (recursive session breaks) until Build reports `COMPLETE`, then the orchestrator advances to Deliver.
