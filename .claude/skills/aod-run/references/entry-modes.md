# Entry Modes Reference
<!-- Loaded via Read tool — do not inline into core SKILL.md -->

This reference contains the entry mode handlers for the AOD lifecycle orchestrator: New Idea, Issue, Resume and Status, plus what they share (State File Detection, Branch Finding, Position, Artifact Discovery, GitHub Graceful Degradation, Artifact Consistency Validation, Stale State Detection, GitHub Label Validation, Status Fallback).

`{NNN}`, `{n}` and "the check" mean what they mean in `SKILL.md`.

## New Idea Entry

When mode is `idea`, the orchestrator creates a fresh orchestration from a raw idea description.

1. **Check for existing state file**: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_exists && echo "exists" || echo "none"'`
   - If it exists: display `"A state file already exists for a previous orchestration. Use --resume to continue it, or delete .aod/run-state.json to start fresh."` and STOP (do not overwrite).

2. **Read governance tier**: Read `.aod/memory/constitution.md`, extract `governance:` → `tier:`. Default to `standard` if not found.

3. **Generate feature metadata**:
   - `feature_name`: the idea text in kebab-case (lowercase, spaces to hyphens, strip non-alphanumeric except hyphens, truncate to 50 chars)
   - `feature_id`: `"000"` until Discover creates a GitHub Issue
   - `branch`: `"pending"` until Discover determines the branch name
   - `github_issue`: null until Discover assigns it
   - `idea`: the full idea text as the user gave it

4. **Create the initial state JSON**. `autonomous_mode` is `true` when `Autonomous: true`, otherwise `false`.

```json
{
  "version": "1.0",
  "feature_id": "000",
  "feature_name": "{kebab-case-idea}",
  "github_issue": null,
  "idea": "{full idea text}",
  "branch": "pending",
  "started_at": "{current ISO 8601 timestamp}",
  "updated_at": "{current ISO 8601 timestamp}",
  "governance_tier": "{tier from constitution}",
  "autonomous_mode": {true or false},
  "current_stage": "discover",
  "current_substage": null,
  "session_count": 1,
  "intervention_count": 0,
  "stages": {
    "discover": { "status": "pending", "started_at": null, "completed_at": null, "artifacts": [], "governance": null, "substages": null, "error": null },
    "define": { "status": "pending", "started_at": null, "completed_at": null, "artifacts": [], "governance": null, "substages": null, "error": null },
    "plan": { "status": "pending", "started_at": null, "completed_at": null, "artifacts": [], "governance": null, "substages": null, "error": null },
    "build": { "status": "pending", "started_at": null, "completed_at": null, "artifacts": [], "governance": null, "substages": null, "error": null },
    "deliver": { "status": "pending", "started_at": null, "completed_at": null, "artifacts": [], "governance": null, "substages": null, "error": null },
    "document": { "status": "pending", "started_at": null, "completed_at": null, "artifacts": [], "governance": null, "substages": null, "error": null }
  },
  "build_progress": null,
  "autonomous_decisions": [],
  "error_log": [],
  "gate_rejections": []
}
```

5. **Write the state to disk**. The JSON goes in on standard input, so that quotes in the idea or a title never reach the shell:
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_create "$(cat)"' <<'AOD_STATE_JSON'
   {json}
   AOD_STATE_JSON
   ```

6. **Display initial status**:
```
AOD ORCHESTRATOR — New Lifecycle
================================
Idea: {idea text}
Governance Tier: {tier}
Starting Stage: Discover

Stage Map:
  [>] Discover  [ ] Define  [ ] Plan  [ ] Build  [ ] Deliver  [ ] Document
```

7. **Go on** with `SKILL.md` Step 2: Mode, then the loop, at Discover. A new idea has no position step and no **Found at entry** note.

## Issue Entry

When mode is `issue`, the orchestrator finds the feature's branch, loads or creates the state, and finds where the run starts.

1. **Parse the issue number**: digits only (strip a `#` prefix). `{n}` is that number, `{NNN}` the same padded to three digits.

2. **Check for a state file**: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_exists && echo "exists" || echo "none"'`
   - Exists: follow [State File Detection for Existing Features](#state-file-detection-for-existing-features).
   - None: go on to step 3.

3. **Read the GitHub Issue**: `gh issue view {n} --json number,title,labels`. If `gh` is unavailable or fails, follow [GitHub Graceful Degradation](#github-graceful-degradation).

4. **Read the stage label** (`stage:*`). Only a label for a stage after Plan says where the run starts, and only as [Position](#position) item 3 allows: `stage:build`, `stage:deliver`, `stage:document` (→ Document). `stage:done` → follow Lifecycle Already Complete Detection in `references/error-recovery.md`: display it and STOP, writing no state. Any other label, or none, marks nothing as done: the checks decide.

5. **Find the branch**: run `bash -c 'ls -d specs/{NNN}-*/ 2>/dev/null'` on the current branch.
   - A directory name can come from someone else: apply the character rule of [Branch Finding](#branch-finding) item 3 to it before any git command, state write or other use.
   - One directory: `branch` is its name, even when the title gives another slug. If the current branch is another one, `git checkout {branch}` when it exists (local or remote), else `git checkout -b {branch}`.
   - Two or more: list them and STOP, writing no state.
   - None: follow [Branch Finding](#branch-finding).

6. **Read governance tier**: Read `.aod/memory/constitution.md`, extract `governance:` → `tier:`. Default to `standard` if not found.

7. **Generate feature metadata**:
   - `feature_id`: `{NNN}`
   - `feature_name`: the issue title in kebab-case (lowercase, spaces to hyphens, strip non-alphanumeric except hyphens, truncate to 50 chars)
   - `branch`: from step 5
   - `github_issue`: `{n}`
   - `idea`: the issue title
   - Without a title (no `gh`): `feature_name` is what follows `{NNN}-` in the branch name, or `issue-{n}` when there is no such branch yet, and `idea` is the same.

8. **Find the position**: follow [Position](#position).

9. **Create the initial state JSON**: the New Idea Entry JSON (its step 4), with these values:
   - `feature_id`, `feature_name`, `github_issue`, `idea` and `branch` from step 7; `governance_tier` from step 6; `autonomous_mode` `true` when `Autonomous: true`, otherwise `false`.
   - `discover` is `completed`: the issue exists.
   - Position Define, Plan or Build: `current_stage` is `define`, and Define, Plan and the later stages are `pending`. The loop completes each stage that passes its check, without a call, and records its acceptance from the file.
   - Position Deliver or Document (only when both checks pass): `current_stage` is that stage, and the stages before it are `completed`.
   - A completed stage gets `completed_at` set to now (the original times are not available) and `artifacts` from [Artifact Discovery](#artifact-discovery).

10. **Write the state to disk** as New Idea Entry step 5 does. At position Deliver or Document, then record the acceptance of Define and of Plan from the checks (`SKILL.md` [Recording an Acceptance](../SKILL.md#recording-an-acceptance)).

11. **Check the label**: when the issue has a `stage:*` label other than the one for the starting stage, print both and set the label to the starting stage, without a question:
    ```
    Label stage:{label_stage} differs from the run's stage. Setting stage:{starting_stage}.
    ```
    `bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_update_stage {n} {starting_stage}'`

12. **Display initial status**:
```
AOD ORCHESTRATOR — Resume from Issue #{n}
=============================================
Feature: {feature_name} (#{github_issue})
Branch: {branch}
Governance Tier: {tier}
Detected Stage: {stage label, or "none"}
Starting Stage: {position}

Completed: {stages before the starting stage}
Artifacts Found: {count}

Stage Map:
  {markers per stage}
```

13. **Go on** with `SKILL.md` Step 2: Mode, then the loop.

## State File Detection for Existing Features

Used when an issue number is given and a state file exists.

1. **Validate, then read the number**: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_validate >/dev/null && aod_state_get .github_issue'`. A non-zero exit (a 0-byte or unparsable file included) means the file is corrupted, in every mode: follow Corrupted State File Handling in `references/error-recovery.md`, not item 3. `aod_state_get` alone prints nothing and exits 0 on a 0-byte file.

2. **Same issue** as `{n}`: no question. Follow [Resume Entry](#resume-entry). First, when `specs/{NNN}-*/` is not on the current branch, follow [Branch Finding](#branch-finding); a branch it finds is the one Resume Entry uses at its branch step.

3. **Another issue**: use AskUserQuestion: "A state file exists for a different feature (Issue #{existing}). What would you like to do?"
   - "Switch to Issue #{n} (archive current state)": [archive and remove the state file](#archive-and-remove-the-state-file), then go on with Issue Entry step 3.
   - "Cancel": exit.

### Archive and remove the state file

```
bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_archive "{destination}" && rm .aod/run-state.json'
```

`{destination}` is `specs/{that feature's NNN}-*/run-state.json`, or `.aod/state/run-state-{that feature's NNN}.json` (ignored by git) when that directory is not on this branch or its name fails the character rule of [Branch Finding](#branch-finding) item 3. Do not create a specs directory for it.

## Branch Finding

For Issue Entry, when `specs/{NNN}-*/` is not on the current branch: the feature may live on its own branch. The dry run and the status display never fetch or switch branches.

1. Fetch the feature's remote branches (offline: go on with what is there):
   ```
   git fetch origin '+refs/heads/{NNN}-*:refs/remotes/origin/{NNN}-*'
   ```
2. List the candidates, local and remote, one name each:
   ```
   bash -c 'source .aod/scripts/bash/aod-config.sh && aod_feature_branch_candidates {NNN}'
   ```
3. A name can come from someone else: one with a character outside `A-Z a-z 0-9 . _ / -` is not put into a command. Print it and halt.

| Candidates | Action |
|---|---|
| none | With a state file: nothing to do here. Without one, a new feature: `git checkout -b {NNN}-{feature_name}` (`feature_name` as step 7), and `branch` is that name |
| one, and `git rev-parse --verify --quiet refs/heads/{name}` and `git rev-parse --verify --quiet refs/remotes/origin/{name}` both print a commit, and the two differ | Halt: print `refs/heads/{name}` and `refs/remotes/origin/{name}` differ, and `Compare them with git status, then run /aod.run #{n} again.` |
| one | `git checkout {name}` (a remote-only branch gets a tracking branch), `branch` is `{name}`, and go on there |
| two or more | Halt: list them, and `Keep one feature branch, then run /aod.run #{n} again.` |

A halt here writes no new state. When `git checkout` is refused, halt with git's message.

## Position

Where the run starts or resumes. Issue Entry and Resume Entry do this step on the feature's branch, before the loop.

**Discover** is done when the issue exists. With no issue yet (`github_issue` null), the run starts at Discover and the rest of this section is skipped. With an issue and Discover not `completed` in the state, mark Discover `completed` and, when `current_stage` is `discover`, set it to `define`.

**The checks run while the position would be Build or earlier.** After Build has completed (the state's Build is `completed`), they are not run again, and there is no **Found at entry** note. With no state file they always run: a `stage:deliver` or `stage:document` label counts only when both checks pass.

Run both checks, Define first, then Plan, also when Define does not pass:

```
bash .aod/scripts/bash/run-stage-check.sh define {NNN}
bash .aod/scripts/bash/run-stage-check.sh plan {NNN}
```

1. Define's result is not `pass`: start at Define.
2. Otherwise Plan's result is not `pass`: start at Plan.
3. Otherwise: Build, Deliver or Document, from the state (resume) or the label (Issue Entry, `stage:build` and later; `stage:document` maps to Document). Build when neither says more.

No label, guess or file that is present marks Define or Plan done: only these checks do.

**Exit 2** from either check is never done: halt as `SKILL.md` [The check](../SKILL.md#the-check) says. With no state file yet, write none, and name `/aod.run #{n}` as the command to go on.

**Result in words**:

| Result | In words |
|---|---|
| `no_prd`, `no_spec`, `no_plan`, `no_tasks` | there is no {PRD \| spec.md \| plan.md \| tasks.md} |
| `blocked` | a sign-off is BLOCKED |
| `rejected` | a sign-off asks for changes |
| `not_reviewed` | a sign-off is missing |
| `missing_signoff` | the PRD needs an Architect sign-off |
| `not_accepted` | you have not accepted it |

### Found at entry

For Define and for Plan, note **Found at entry** when that stage's check printed `acceptance=none` with a result other than `no_prd`, `no_spec` or `no_plan`: the stage's spec.md or plan.md existed without `owner_acceptance` when the run was entered. The note holds for the rest of the session, and `SKILL.md` [Who Asks at Define and Plan](../SKILL.md#who-asks-at-define-and-plan) reads it. Take it here only: a file that the run writes or revises later in the session never sets it.

### Reopening

With a state file, when the position is Define or Plan and `current_stage` is a later stage, reopen the position's stage: set `current_stage` to it, its status to `in_progress` and its `completed_at` to null. Change nothing else: the later stages keep their statuses and `build_progress` stays, so Build resumes from tasks.md.

```
bash -c 'source .aod/scripts/bash/run-state.sh && s="$(aod_state_read | jq ".current_stage = \"{stage}\" | .stages.{stage}.status = \"in_progress\" | .stages.{stage}.completed_at = null")" && aod_state_write "$s"'
```

When the state had that stage as `completed`, print:

```
{Stage} was marked done in the run state, but {result in words}. Going back to {stage}.
```

## Artifact Discovery

Scans disk for a feature's artifacts, by the padded issue number `{NNN}`. Use the Glob tool for each pattern.

| Artifact | Glob Pattern | Stage |
|----------|-------------|-------|
| PRD | `docs/product/02_PRD/{NNN}-*.md` | define |
| Spec | `specs/{NNN}-*/spec.md` | define |
| Research | `specs/{NNN}-*/research.md` | define |
| Plan | `specs/{NNN}-*/plan.md` | plan |
| Tasks | `specs/{NNN}-*/tasks.md` | plan |
| Agent Assignments | `specs/{NNN}-*/agent-assignments.md` | plan |

Record found paths in the `artifacts` array of each stage the state has as `completed`; the loop records them for Define and Plan when it completes those. A file here never completes a stage.

When a stage is completed on the label's word (position Deliver or Document) and its artifact is not on disk, warn:

```
WARNING: Stage {stage} inferred as complete from GitHub label, but artifact not found: {expected pattern}
```

## GitHub Graceful Degradation

| Level | Condition | Detection | Behavior |
|-------|-----------|-----------|----------|
| 1 | `gh` not installed | `command -v gh` fails | Artifact-only fallback |
| 2 | `gh` not authenticated | `gh auth status` fails | Artifact-only fallback |
| 3 | Issue not found | `gh issue view` returns an error | Warn, ask |

**Artifact-only fallback** (levels 1 and 2):

1. Display `"GitHub CLI unavailable. Falling back to artifact-only detection."`
2. Skip `gh issue view` and every label step.
3. Go on with Issue Entry from step 5. There is no label, so [Position](#position) ends at Build at the latest.
4. In an interactive run, after the position step:
   - Position Define or Plan: that stage's check does not pass, so the run starts there. Print it; no later stage can be named.
   - Position Build: use AskUserQuestion: "Based on the stage checks, the current stage appears to be Build. Is this correct?" Options: "Yes, continue from Build", "No, let me specify". The owner can name Deliver or Document; the stages before it are then completed in step 9.

**Level 3** (issue not found): display `"GitHub Issue #{n} not found."` and use AskUserQuestion: "Issue #{n} was not found on GitHub. What would you like to do?"
- "Scan artifacts and proceed without issue": the artifact-only fallback.
- "Cancel": exit.

## Resume Entry

When mode is `resume`, or Issue Entry found this feature's state file, the orchestrator loads the state and continues from it.

An **autonomous** resume (the saved `autonomous_mode` is true, or `Autonomous: true`) asks no resume confirmation: on a stale state it resumes, on missing artifacts it accepts the current state, on a missing branch it continues on the current one. This does not cover the owner's decision at Define or Plan, which `SKILL.md` [Who Asks](../SKILL.md#who-asks-at-define-and-plan) governs.

1. **Check for a state file**: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_exists && echo "exists" || echo "none"'`. If none, display and STOP:
   ```
   ERROR: No orchestration state file found at .aod/run-state.json

   To start a new orchestration:
     /aod.run "your feature idea"
     /aod.run #NNN  (from existing GitHub Issue)

   A state file is created automatically when you start orchestration.
   ```

2. **Validate**: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_validate'`. A non-zero exit (a 0-byte or unparsable file included) means the file is corrupted: follow Corrupted State File Handling in `references/error-recovery.md`.

3. **Already complete?** `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_get_multi ".stages.discover.status" ".stages.define.status" ".stages.plan.status" ".stages.build.status" ".stages.deliver.status" ".stages.document.status"'`. If all six are `completed`, follow Lifecycle Already Complete Detection in `references/error-recovery.md` and STOP: no write, no loop.

4. **Stale state**: follow [Stale State Detection](#stale-state-detection). It comes before step 5, because every write renews `updated_at`. Keep the `updated_at` read here for step 12.

5. **Normalize** an older state: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_normalize'`, with `--autonomous` added when `Autonomous: true`. Print the lines it prints. Exit 2 (an empty or unparsable file): follow Corrupted State File Handling in `references/error-recovery.md`. Exit 1: halt with its message.

6. **Read the state**: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_read'`. Take `feature_id`, `feature_name`, `github_issue`, `branch`, `current_stage`, `autonomous_mode`, `session_count`, `build_progress` and the stage statuses.

7. **Count the session and re-read the tier**:
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && s="$(aod_state_read | jq ".session_count = ((.session_count | tonumber) + 1)")" && aod_state_write "$s"'
   ```
   Read `governance:` → `tier:` from `.aod/memory/constitution.md` (default `standard`). When it differs from `governance_tier`, or the state has none, write it with `aod_state_set ".governance_tier" "{tier}"`; when it differs, display `"Note: Governance tier changed from {old} to {new}. New tier applied going forward."`

8. **Branch**. Skip when `branch` is `pending`. A branch that [Branch Finding](#branch-finding) found in State File Detection replaces `branch`: write it with `aod_state_set ".branch" "{name}"`. Then, when the current branch is another one:
   - `{branch}` exists (local or remote): `git checkout {branch}`.
   - Otherwise: warn `"Expected branch {branch} not found. Currently on {current_branch}."` and use AskUserQuestion: "Feature branch {branch} not found. Continue on current branch or create it?" Options: "Continue on {current_branch}", "Create {branch}".

9. **Artifact consistency**: follow [Artifact Consistency Validation](#artifact-consistency-validation).

10. **Position**: follow [Position](#position), its **Found at entry** note and reopening included.

11. **GitHub label**: follow [GitHub Label Validation on Resume](#github-label-validation-on-resume).

12. **Display resume status** (read the state again for `current_stage` and the statuses):

```
AOD ORCHESTRATOR — Resuming
============================
Feature: {feature_name} (#{github_issue})
Branch: {branch}
Session: {session_count} (previous: {session_count - 1})
Governance Tier: {tier}
Current Stage: {current_stage}
Last Updated: {updated_at from step 4}

Completed Stages: {list}
Pending Stages: {list}

Stage Map:
  {markers per stage}
```

   When `current_stage` is `build` and `build_progress.session_breaks` is not empty, add:
   ```
   Build Progress: Wave {completed_waves}/{total_waves} ({session_breaks count} prior session break(s))
   Resuming from Wave {completed_waves + 1}...
   ```

13. **Go on** with `SKILL.md` Step 2: Mode, then the loop. An `in_progress` stage runs again from its start; a `completed` one advances to the next. Every stage, Build included, is called in the saved mode (`SKILL.md` [Stage Calls](../SKILL.md#stage-calls)). Build continues from the `[X]` markers in tasks.md, and "After Build completes" in `references/error-recovery.md` judges what it returns.

<!-- pr_per_cycle:single -->
#### Document resume (single mode)

When the pin is `single` and Document is `failed` or `in_progress` (including `outcome="awaiting_merge"`), re-invoke Document. Lifecycle Complete is shown only after `pr-closeout.sh outcome` reports `completed` (see SKILL.md "After Document completes (single mode)").
<!-- /pr_per_cycle:single -->

## Artifact Consistency Validation

Checks that what the state records for finished work is still on disk. It covers Build and later only (`build`, `deliver`, `document`): whether Define and Plan are done comes from the checks in [Position](#position).

1. For each of those stages with status `completed`, check each entry of its `artifacts` array that is a file path, with Glob (resolve wildcards). `tasks.md (all tasks completed)` means `specs/{NNN}-*/tasks.md`. A URL, a `PR …`, `merge …` or `verify …` entry and `delivery complete` are not files.

2. Report:
   ```
   Artifact Consistency Check:
     [OK] specs/022-full-lifecycle-orchestrator/tasks.md
     [MISSING] docs/CHANGELOG.md
   ```

3. **All found**: display `"Artifact consistency check: PASSED ({count} artifacts verified)"` and go on.

4. **Some missing**: use AskUserQuestion: "Some artifacts for completed stages are missing from disk. How would you like to proceed?"
   - "Accept current state (skip missing artifacts)": trust the state. Append an `artifact_missing` entry to `error_log` (`SKILL.md` [Error Logging](../SKILL.md#error-logging)) and go on. Missing artifacts may cause issues later.
   - "Re-run affected stages": set each affected stage to `pending` with `completed_at` null, set `current_stage` to the earliest of them, and write the state atomically with `aod_state_write`. The loop runs them again.

## Stale State Detection

A state not updated for more than 7 days may describe outdated context. The check writes nothing; the "No, start fresh" option archives and deletes the state file.

```
bash -c 'source .aod/scripts/bash/run-state.sh && if aod_state_is_stale; then echo 0; else echo $?; fi'
```

| Output | Meaning | Action |
|---|---|---|
| `1` | Fresh | Go on |
| `2` | No readable timestamp | Display `"WARNING: Could not determine state file age. Continuing without the staleness check."` and go on |
| `0` | Stale. The function prints the age in days on stderr | Warn and ask, below |

```
WARNING: Orchestration state is {N} days old (last updated: {updated_at}).

This may indicate:
  - The feature was paused and context has changed
  - Artifacts may have been modified outside the orchestrator
  - GitHub Issue labels may be out of sync

Current stage: {current_stage}
Feature: {feature_name} (#{github_issue})
```

Use AskUserQuestion: "The orchestration state is {N} days old. Do you want to continue from where you left off?"
- "Yes, resume from {current_stage}": go on.
- "No, start fresh": [archive and remove the state file](#archive-and-remove-the-state-file), display how to start a new orchestration, and STOP.

## GitHub Label Validation on Resume

The state and the files decide the stage; the label follows. There is no question. Resume Entry calls this after the position step.

1. Skip when `github_issue` is null. When `gh` is missing (`command -v gh`) or not authenticated (`gh auth status`), print `"GitHub CLI unavailable. Skipping label validation."` or `"GitHub CLI not authenticated. Skipping label validation."` and go on.

2. Read the label:
   ```
   gh issue view {github_issue} --json labels --jq '.labels[].name'
   ```
   If that fails, print `"Could not read Issue #{github_issue}. Skipping label validation."`. With no `stage:*` line, print `"No stage label found on Issue #{github_issue}. Skipping label validation."`. Go on in both cases.

3. Compare the label with `current_stage`.
   - **Match**: display `"GitHub label validation: PASSED (Issue #{github_issue} label matches state: stage:{current_stage})"`.
   - **Mismatch**: print the difference and set the label to the state's stage:
     ```
     WARNING: GitHub Issue label does not match orchestration state.

       State file: current_stage = {current_stage}
       GitHub Issue #{github_issue}: label = stage:{label_stage}

     Setting the label to stage:{current_stage}.
     ```
     `bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_update_stage {github_issue} {current_stage}'`

## Status Entry

When mode is `status`, display where the orchestration stands, then exit. It only reads: no write to the state (no `aod_state_normalize`), no label update, no branch switch, no stage command, no loop.

1. **Parse the optional issue number** (`--status #NNN`).

2. **Check for a state file**: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_exists && echo "exists" || echo "none"'`
   - Exists: go on to step 3.
   - None, with a number: [Status Fallback (No State File)](#status-fallback-no-state-file).
   - None, without a number: display and STOP:
     ```
     No active orchestration found.

     To check status of a specific issue:
       /aod.run --status #NNN

     To start a new orchestration:
       /aod.run "your feature idea"
       /aod.run #NNN
     ```

3. **Read the state**: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_read'`. If it cannot be read, or prints nothing (a 0-byte file), display `"State file corrupted. Run /aod.run --resume to recover it."` and STOP. Ignore `current_substage`.

4. **Position**: run the checks as [Position](#position) says, without its writes and without its note. They do not run with no issue yet, or once Build is `completed`. When they run and `specs/{NNN}-*/` is not on the current branch, print `Note: specs/{NNN}-*/ is not on this branch; switch to {branch} for an accurate stage.`

5. **Mode**: `autonomous (saved)` when `autonomous_mode` is true, otherwise `interactive`.

6. **Acceptances**: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_lifecycle_summary'`; take `define_acceptance` and `plan_acceptance` as printed (`none` when there is no record).

7. **Stage map**, the six stages with markers as in `SKILL.md` [Stage Map](../SKILL.md#stage-map). Where the checks ran, Define and Plan are `[x]` on `pass`; otherwise `[>]` for the stage the position names and `[ ]` for the other.

8. **Next action**, first match:
   - A check exited 2: `Fix {what its stderr names}: the {stage} check could not decide`
   - Define or Plan has a recorded Stop (`stopped`) and its check does not print `acceptance=accepted`: `Your {scope | plan} decision: /aod.run --resume asks for it`
   - Define or Plan is the position: `{Define | Plan}: {result in words}; /aod.run --resume goes on there`. For `missing_signoff`: `Next: /aod.define #{n} --revision, then /aod.run --resume`
   - All six completed: `Lifecycle complete (6/6)`
   - The current stage (after Define and Plan, the position's) is `failed`: `Retry {stage_name} (resolve blocker first)`
   - `in_progress`: `Continue {stage_name}`
   - Otherwise: `Start {stage_name}`

9. **Display and STOP**:

```
AOD ORCHESTRATOR — Status
==========================
Feature: {feature_name} (#{github_issue})
Branch: {branch}
Governance Tier: {governance_tier}
Mode: {mode}
Session Count: {session_count}
Last Updated: {updated_at}

Stage Map:
  {six stage markers}

Current Stage: {position, or current_stage when the checks did not run}
Next Action: {next_action}

Completed: {list, or "none"}
Pending: {list, or "none"}

Acceptances (not sign-offs):
  Define: {define_acceptance}
  Plan:   {plan_acceptance}

Governance Gates:
  {for each stage with governance: stage — reviewer: status}

Rejections: {gate_rejections count} total ({intervention_count} interventions)
```

## Status Fallback (No State File)

For `--status #NNN` with no state file. It finds the position and writes nothing.

1. **Read the issue**, when `command -v gh && gh auth status` succeeds: `gh issue view {n} --json number,title,labels`. Not found: display `"Issue #{n} not found on GitHub."` and STOP. Without `gh`, display `"GitHub CLI unavailable. Falling back to artifact-only detection."`

2. **Position**: `stage:done` means the lifecycle is complete. Otherwise follow [Position](#position) without a state file, without its writes and without its note. When the checks run and `specs/{NNN}-*/` is not on the current branch, print `Note: specs/{NNN}-*/ is not on this branch; the checks cannot see files that are on the feature branch.`

3. **Artifacts**: run [Artifact Discovery](#artifact-discovery) to list what is on disk.

4. **Display and STOP**:

```
AOD ORCHESTRATOR — Inferred Status (no state file)
====================================================
Issue: #{n} — {title or "unknown"}
Label: {stage:* or "none"}
Detected Stage: {position, or "complete"}
Source: {stage checks | GitHub label}
Mode: none saved (a new run is interactive unless you give --autonomous)

Stage Map:
  {six stage markers: [x] before the detected stage, [>] at it, [ ] after it}

Acceptances (not sign-offs), from the files:
  Define: {acceptance from the Define check, or "not checked"}
  Plan:   {acceptance from the Plan check, or "not checked"}

Next Action: {Define or Plan: result in words; otherwise "Start {stage}"}; /aod.run #{n}

Artifacts Found:
  {list of found paths, or "none"}
```
