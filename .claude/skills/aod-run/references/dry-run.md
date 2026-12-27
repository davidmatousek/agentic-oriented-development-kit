# Dry-Run Entry Reference
<!-- Loaded via Read tool — do not inline into core SKILL.md -->

The `--dry-run` preview of `/aod.run`: what a real run would do first, and what it would run after that.

## Dry-Run Entry

**The preview only reads.** It writes no file and no state: no `aod_state_create`, `aod_state_write`, `aod_state_set`, `aod_state_append`, `aod_state_normalize`, `aod_state_record_acceptance` or `aod_pr_mode`. It runs no `git fetch` or `git checkout`, changes no label, does not run `backlog-regenerate.sh`, and makes no Skill call.

Inputs: `Mode` (`idea`, `issue` or `resume`), `Issue`, `Idea`, `Autonomous`, and `DryRun == true`. `{NNN}` is the issue number padded to three digits, `{n}` the same number unpadded.

### Step (a): State and Run Mode

`bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_exists && echo exists || echo none'`

- **`idea`**: with a state file, a real run stops with `A state file already exists for a previous orchestration.` Show that as the outcome.
- **`resume`, no state file**: print the text below and exit.
  ```
  No active orchestration found.

  No state file exists at .aod/run-state.json.
  There is nothing to resume.

  To start a new orchestration:
    /aod.run "your feature idea"
    /aod.run #NNN  (from existing GitHub Issue)
  ```
- **`resume` or `issue`, with a state file**: run `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_validate'`. When it fails, a 0-byte file included, display this and exit:
  ```
  State file corrupted. In a real run, recovery would be offered.
  {the output of aod_state_validate}
  ```
  Otherwise read it with `aod_state_read`. In `issue` mode it is this feature's state only when its `github_issue` is `{n}`. For another number, note `A state file for #{other} exists. A real run would ask before replacing it.` and use nothing else from it.

**Run mode**, resolved as a real run would:

| State | Line |
|---|---|
| No state for this feature, `Autonomous: true` | `Mode: autonomous (--autonomous)` |
| This feature's state, `autonomous_mode` true | `Mode: autonomous (saved)` |
| This feature's state, `autonomous_mode` false or absent, `Autonomous: true` | `Mode: autonomous (--autonomous)` |
| Otherwise | `Mode: interactive` |

**Staleness** (this feature's state only): `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_is_stale && echo 0 || echo $?'`. `0` is stale: print `WARNING: Orchestration state is {N} days old (last updated: {updated_at}). A real run would ask whether to continue or start fresh.` `1` is fresh. `2` means the age is unknown: print `Staleness could not be checked.`

### Step (b): Tier, Issue and Branch

**Tier**: the `governance:` → `tier:` value in `.aod/memory/constitution.md`, which a real run stores as `governance_tier` when it enters. Without one it is `standard` (default).

**`idea`**, or a state with no `github_issue` (Discover not done): there is no number yet. `feature_name` is the idea in kebab-case (at most 50 characters), the branch is `pending`. Skip the rest of this step.

**`issue`** without this feature's state: `gh issue view {n} --json number,title,labels`.

- `gh` missing or not authenticated: print `GitHub CLI unavailable. Stage detection uses the files only.` `feature_name` is `unknown`, the label `unavailable (gh CLI not found)`.
- No such issue: print `Issue #{NNN} not found on GitHub.` and exit.
- `stage:done`: print `Lifecycle already complete` and exit.
- Otherwise keep the `stage:*` label, and `feature_name` is the title in kebab-case.

**Branch**: this feature's state names it. Otherwise `bash -c 'ls -d specs/{NNN}-*/ 2>/dev/null'`:

- One directory: its name. Two or more: list them and exit. A name with a character outside `A-Z a-z 0-9 . _ / -` is printed, and a real run halts.
- None: `bash -c 'source .aod/scripts/bash/aod-config.sh && aod_feature_branch_candidates {NNN}'` (no fetch, so a branch never fetched is not seen). No name: `{NNN}-{feature_name}`, new. One name: that branch. When its local and `origin` refs differ, a real run halts: name both. Two or more: a real run halts: list them.

When the branch exists and is not the current one, print `A real run switches to {branch} first. Define and Plan below were read from {current branch}; check out {branch} and preview again for exact results.`

### Step (c): Position and Actions

In the order Discover, Define, Plan, Build, Deliver, Document, each stage is `EXECUTE` or `SKIP (done)`.

- **No issue number**: all six are `EXECUTE`. Run no check.
- **Discover**: `SKIP (done)`, because the issue exists.
- **Build, Deliver, Document**: `SKIP (done)` when this feature's state marks the stage `completed` or, without such a state, both checks pass and the label is later than the stage (`stage:deliver` is past Build, `stage:document` past Build and Deliver). Otherwise `EXECUTE`. All six done: print `Lifecycle already complete` and exit.
- **Define and Plan, when this feature's state marks Build `completed`**: `SKIP (done)`, with no check.
- **Define and Plan otherwise**: decided by the check alone, never by a label, a state status or a file being there.

```
bash .aod/scripts/bash/run-stage-check.sh define {NNN}
bash .aod/scripts/bash/run-stage-check.sh plan {NNN}
```

Exit 0 (`pass`) is `SKIP (done)`. Exit 2 is `HALT`: show the result and the check's stderr, because a real run stops there. Exit 1 is `EXECUTE`, with the result in words:

| `result` | In words |
|---|---|
| `no_prd`, `no_spec`, `no_plan`, `no_tasks` | there is no PRD / spec.md / plan.md / tasks.md |
| `not_reviewed` | a sign-off is missing (`{pending}`) |
| `rejected` | a sign-off asks for changes (`{pending}`) |
| `blocked` | a sign-off is blocked (`{pending}`) |
| `missing_signoff` | the PRD needs an Architect sign-off it does not have |
| `not_accepted` | approved, and not yet accepted |

When the state marks that stage `completed`, write `marked done in the run state, but {result in words}`.

**`asks you`** (Define and Plan, when their checks ran). Add it when either line holds; `acceptance` is the check's field:

- This feature's state has `stages.{stage}.acceptance.decision` = `stopped`, and `acceptance` is not `accepted`. This holds in every tier, also on a `SKIP (done)` line.
- There is no such Stop, the tier is Standard or Full, `acceptance` is `none`, and `result` is not `no_prd`, `no_spec` or `no_plan`.

**Starting stage**: the first that is not `SKIP (done)`. Without `gh` and without a state, later stages are assumed from Build; a real interactive run asks you to confirm that or name a later stage.

### Step (d): Gates

A gate shows for an `EXECUTE` stage. Any other stage shows `—`.

| Stage | Light Tier | Standard Tier | Full Tier |
|-------|-----------|---------------|-----------|
| Discover | Optional | Implicit (discover flow) | Check |
| Define | PM review (plus Architect on an Infrastructure PRD); no acceptance pause | PM review (plus Architect on an Infrastructure PRD); acceptance pause | PM review plus Architect on the PRD; acceptance pause |
| Plan | Triple sign-off (PM, Architect, Team-Lead) on plan.md and tasks.md; no acceptance pause | Triple sign-off on both files; acceptance pause | Triple sign-off on both files; acceptance pause |
| Build | Internal (aod.build checkpoints) | Internal (aod.build checkpoints) | Internal (aod.build checkpoints) |
| Deliver | Internal (aod.deliver DoD) | Internal (aod.deliver DoD) | Internal (aod.deliver DoD) |
| Document | Internal (aod.document) | Internal (aod.document) | Internal (aod.document) |

### Step (e): Artifacts

An `EXECUTE` stage lists what it is expected to produce. A `SKIP (done)` stage lists the files found on disk (Glob), if any. Print `{NNN}` as it is while there is no number.

| Stage | Expected artifacts |
|---|---|
| Discover | GitHub Issue (URL) |
| Define | `docs/product/02_PRD/{NNN}-*.md`, `specs/{NNN}-*/spec.md` |
| Plan | `specs/{NNN}-*/plan.md`, `tasks.md`, `agent-assignments.md`, `feasibility-check.md` |
| Build | Implementation files (tracked in tasks.md) |
| Deliver | Delivery summary |
| Document | CHANGELOG and documentation commits, PR URL |

### Step (f): Display and Stop

```
AOD ORCHESTRATOR — Dry-Run Preview
====================================
Entry: {issue | idea | resume}
{context}
Mode: {the line from step (a)}
Governance Tier: {light | standard | full}
Source: {.aod/memory/constitution.md | default}

--- Entry Detection ---
{entry detection}

--- Planned Execution ---

  Stage 1: Discover     {action}
    Gate: {gate | —}
    Artifacts: {expected or found paths}

  Stage 2: Define       {action}
    Gate: ...
    Artifacts: ...

  Stage 3: Plan         {action}
  Stage 4: Build        {action}
  Stage 5: Deliver      {action}
  Stage 6: Document     {action}
  (each with its Gate and Artifacts lines)

--- Summary ---
  Stages to execute: {N} of 6
  Stages to skip: {N} of 6
  Governance gates: {EXECUTE stages among Define and Plan}
  Expected artifacts: {N}

NOTE: This is a preview only. No files were created or modified.
To execute: /aod.run {original args without --dry-run}
```

`{action}` is `SKIP (done)`, `EXECUTE` or `HALT`, then ` - {result in words}` where a check gave one, then `; asks you` where step (c) says so. Example: `EXECUTE - approved, and not yet accepted; asks you`.

| Entry | Context lines | Entry detection |
|---|---|---|
| issue | `Issue: #{NNN} — {title}`, `Branch: {branch}`, `Detected Label: stage:{label}` (or `none`), `Starting Stage: {stage}` | The label, and the stages that are done |
| idea | `Idea: "{idea}"`, `Branch: pending (assigned after Discover)`, `Starting Stage: Discover` | `New idea — no prior state. Full lifecycle will execute.` |
| resume | `Feature: {feature_name} (#{n})`, `Branch: {branch}`, `Session: {session_count} (would become {session_count + 1})`, `Current Stage: {current_stage}`, `Starting Stage: {stage}`, `Last Updated: {updated_at}` | Stages done, current stage, session count |

After the display, stop. Do not enter the loop.
