---
name: aod-run
description: Full lifecycle orchestrator that chains all 6 AOD stages (Discover, Define, Plan, Build, Deliver, Document) with disk-persisted state for session resilience and governance gates at every boundary. Use this skill when you need to run the full lifecycle, orchestrate stages, resume orchestration, or check orchestration status.
user-invocable: false
---

# Full Lifecycle Orchestrator Skill

## Purpose

Runs the six AOD stages in order, Discover, Define, Plan, Build, Deliver and Document, by calling each stage command in turn. The stage commands do the work and run their own reviews; the run decides what comes next, records it in the state file, and goes on in the same turn until a halt or Lifecycle Complete. Plan is one stage.

**Entry points**:
- Raw idea: `"description"` → start at Discover
- Issue number: `#NNN` or `NNN` → start where the feature's files and state say
- Resume: `--resume` → continue from the state file
- Status: `--status` / `--status #NNN` → read-only display

**State file**: `.aod/run-state.json` (atomic write-then-rename via `run-state.sh`)

**Notation**: `{NNN}` is the issue number padded to three digits, `{n}` the same number unpadded. "The check" is `.aod/scripts/bash/run-stage-check.sh`.

## Navigation

| Section | Purpose | Location |
|---------|---------|----------|
| [Step 1: Route by Mode](#step-1-route-by-mode) | Entry routing | This file |
| [Step 2: Mode](#step-2-mode) | Interactive or autonomous; startup preflight | This file |
| [Step 3: The Loop](#step-3-the-loop) | Loop, continuation rule, halts | This file |
| [Stage Calls](#stage-calls) | Skill and arguments per stage | This file |
| [Who Asks at Define and Plan](#who-asks-at-define-and-plan) | The Stop rule | This file |
| [Return Rules](#return-rules) | What each stage's end means | This file |
| [Recording an Acceptance](#recording-an-acceptance) | Acceptance records, stage summary line | This file |
| [Stage Map](#stage-map), [Transition Header](#transition-header), [Labels](#labels) | Display and GitHub | This file |
| [Error Logging](#error-logging) | `error_log` entries | This file |
| New Idea, Issue, Resume and Status Entry; position and "Found at entry"; branch finding | Entry handlers | `references/entry-modes.md` |
| A call that ended rejected or blocked; spec findings; tier table; Override | Review ends the run handles | `references/governance.md` |
| Dry-Run Entry | `--dry-run` preview (read-only) | `references/dry-run.md` |
| Stage halts (Build, Deliver); Lifecycle Complete; Corrupted State | Halts and completion | `references/error-recovery.md` |

## Execution

When this skill is invoked, the command file passes a parsed mode and arguments:

```
Mode: {idea | issue | resume | status}
Issue: {number or "none"}
Idea: {text or "none"}
DryRun: {true or false}
Autonomous: {true or false}
```

### Step 1: Route by Mode

First, print the native-enforcement notice once per invocation (non-blocking, always exits 0; skip when the script is absent): `[ -f .aod/scripts/bash/enforcement-check.sh ] && bash .aod/scripts/bash/enforcement-check.sh --notice`.

**DryRun check**: If `DryRun == true`:

Read `references/dry-run.md` with the Read tool before dry-run handling, even if you read it earlier in the session. If it cannot be read, display an error and STOP.

Follow the Dry-Run Entry instructions from that file. It only reads, shows a preview, and exits without entering the loop.

**Mode routing (if DryRun is false)**:

Read `references/entry-modes.md` with the Read tool before any entry mode handler, even if you read it earlier in the session. If it cannot be read, display an error and STOP.

| Mode | Handler | Description |
|------|---------|-------------|
| `idea` | New Idea Entry (in entry-modes.md) | Create the state, start at Discover |
| `issue` | Issue Entry (in entry-modes.md) | Read the issue, find the branch, create or load the state, find the position |
| `resume` | Resume Entry (in entry-modes.md) | Load and normalize the state, find the position |
| `status` | Status Entry (in entry-modes.md) | Read-only display, then exit |

Every mode except `status` then goes through Step 2 and into the loop. The entry handlers also note, for Define and for Plan, whether that stage's spec.md or plan.md was **Found at entry** without `owner_acceptance`. The note holds for the rest of the session; [Who Asks at Define and Plan](#who-asks-at-define-and-plan) reads it.

### Step 2: Mode

There is no consent question.

- **New state** (a new idea, or `#NNN` with no state file): autonomous when `Autonomous: true`, otherwise interactive. The entry handler writes `autonomous_mode` into the JSON it passes to `aod_state_create`.
- **Loaded state of the same feature** (`--resume`, or `#NNN` that finds that feature's state file): the saved `autonomous_mode`. `Autonomous: true` switches a saved interactive mode on. A state without the key is interactive. The entry handler writes it with `aod_state_normalize [--autonomous]` and prints the lines that function prints. Nothing switches a saved autonomous mode off.

Print the mode and its source once, before the first stage:

```
Mode: autonomous (--autonomous)     (the flag set it: a new state, or a saved interactive mode switched on)
Mode: autonomous (saved)
Mode: interactive
```

"The saved mode" below is `autonomous_mode` in the state. It applies to every stage, Build included, also on resume.

#### Startup preflight: mode resolution (both modes)

Run once, after the mode is known and before the loop. This step applies in split and single mode alike, because it is what decides the mode. Full behavior: [`docs/guides/PR_PER_CYCLE.md`](../../../docs/guides/PR_PER_CYCLE.md).

1. Resolve the mode. When the feature is known (resume, or already on its feature branch) run `source .aod/scripts/bash/aod-config.sh && aod_pr_mode "{NNN}" [--autonomous]` (add `--autonomous` when `autonomous_mode == true`). If this wrote `.aod/pr-mode/{NNN}`, commit it as `chore({NNN}): pin pr_per_cycle=<mode>` with the trailer `Co-Authored-By: Claude <noreply@anthropic.com>`. For a new idea with no feature yet run `aod_pr_mode_from_config`.
2. rc 4 (`invalid_config`) with `autonomous_mode == true`: log to `error_log` and halt with `invalid_config` before any stage runs. Interactive: warn and continue in split mode. rc 6 (ambiguous feature branch) halts as `precondition_failed`. These two halts are mode-neutral on purpose: when the config or the branch set cannot be resolved, the mode is unknown, so the halt cannot depend on it. An unattended run must not guess.

<!-- pr_per_cycle:single -->
#### Startup preflight: gh check (single mode)

When step 1 above resolved `single` and `autonomous_mode == true`: check `command -v gh`, `gh --version` is 2.40 or newer, and `gh auth status --hostname <host>` succeeds. On any failure halt with `gh_unavailable` before any stage runs.
<!-- /pr_per_cycle:single -->

### Step 3: The Loop

**Continuation rule**: a stage command's return is not the end of `/aod.run`. When the Skill call returns, read its result and go on with the next step of this loop in the same turn, without waiting for the owner. Lines the stage command printed for a standalone run, such as `Next: /aod.plan #214` or `To change the plan: …`, are not instructions to the run. The run ends only at a halt from the [list below](#halts) or at Lifecycle Complete.

1. **Read the loop context**: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_get_loop_context'` returns `{stage}|{substage}|{stage_status}`; the substage is always null. Do not use `aod_state_read` here.
2. **All six completed?** Check with `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_get_multi ".stages.discover.status" ".stages.define.status" ".stages.plan.status" ".stages.build.status" ".stages.deliver.status" ".stages.document.status"'`. A null `.stages.document.status` (an old five-stage state) counts as `pending`. If all show `completed`: read `references/error-recovery.md` with the Read tool, even if you read it earlier in the session, then follow the Lifecycle Complete instructions. If it cannot be read, display an error and STOP.
3. **Next stage**: the current one if it is not completed, else the following one: `discover` → `define` → `plan` → `build` → `deliver` → `document`. Write it to `current_stage` now, on every pass, because step 4 can go to 8 without step 5: `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_set ".current_stage" "{stage}"'`.
4. **Stage check** (Define and Plan only): run the [check](#the-check). `pass`: apply [Who Asks](#who-asks-at-define-and-plan) (its first two rows, which concern a recorded Stop; without one, go on), [record the acceptance](#recording-an-acceptance) from the file, and [complete the stage](#completing-define-or-plan), with no call. Go to 8. Exit 1: go on to 5. Exit 2: halt.
5. **Pre-stage checkpoint**: set the stage `in_progress` (and its `started_at` when unset) with a read-modify-write through `aod_state_write`. Show the [stage map](#stage-map) and the [transition header](#transition-header).
6. **Call**: build the [arguments](#stage-calls) (for Define and Plan after [Who Asks](#who-asks-at-define-and-plan)), then call the stage command with the Skill tool. Each stage reads its inputs from disk: artifacts with the Read tool, state with `aod_state_get` or `aod_state_get_multi`, never from earlier conversation.
7. **Return rule** of the stage ([Return Rules](#return-rules)). Then the continuation rule.
8. **Post-stage checkpoint**: status `completed`, `completed_at`, the artifacts, and for Define and Plan the sign-off verdicts as the files hold them (`stages.{stage}.governance`), written atomically.
9. **Label** ([Labels](#labels)). Then go to 1 in the same turn.

#### Halts

A halt saves the state, prints why and the command to go on, and ends the run. The run approves and overrides nothing on its own.

| Halt | Where |
|---|---|
| An error end of a stage command (its message, every command it names) | [Define](#define), [Plan](#plan) |
| The owner's Stop at Define or Plan | [Define](#define), [Plan](#plan), [Who Asks](#who-asks-at-define-and-plan) |
| A cap, in an autonomous run, or Pause in an interactive one | `references/governance.md` |
| A call that ended blocked (Abort inside the command, or autonomous) | `references/governance.md` |
| A second spec finding in an autonomous run | `references/governance.md` |
| `missing_signoff`: `Next: /aod.define #{n} --revision` | [Define](#define) |
| Check exit 2 (`ambiguous`, `unreadable`) | [The check](#the-check); position in `references/entry-modes.md` |
| Build `PARTIAL` or stopped; Deliver halt record; Document `failed` or `awaiting_merge` | [Build](#build), [Deliver](#deliver), [Document](#document) |
| Preflight halts (`invalid_config`, `precondition_failed`, `gh_unavailable`), branch halts | [Step 2](#step-2-mode); branch finding in `references/entry-modes.md` |

#### The check

```
bash .aod/scripts/bash/run-stage-check.sh define {NNN}
bash .aod/scripts/bash/run-stage-check.sh plan {NNN}
```

The check reads only and prints one line, for example `stage=plan result=not_accepted dir=specs/214-align-aod-run acceptance=none pending=-`. Use `result`, `acceptance` (`accepted`, `auto-accepted` or `none`; an `owner_acceptance` that is none of these makes the result `unreadable`) and `pending` (the sign-offs that hold it back, `{file}:{key}:{status}`, with `null` for a missing sign-off). Exit 0 is `pass`, exit 1 not done. Exit 2 (`ambiguous`, `unreadable`, a usage error), or any other exit code, is never done: log a `stage_error`, halt with `{Stage} check could not decide: {result}. {the check's stderr, naming the file or directories}` and `Fix that, then resume with: /aod.run --resume`.

### Stage Calls

Each stage maps to a stage command, called with the Skill tool (`skill: "{name}"`, `args: "{arguments}"`). The run delegates all stage work; it never does a stage's work itself.

| Stage | Skill | Interactive | Autonomous |
|---|---|---|---|
| Discover | `aod.discover` | `"{idea}"` | `--autonomous "{idea}"` |
| Define | `aod.define` | `#{n} {title}` | `--autonomous #{n} {title}` |
| Plan | `aod.plan` | `#{n} --orchestrated` | `--autonomous #{n} --orchestrated` |
| Build | `aod.build` | `--orchestrated` | `--orchestrated --autonomous` |
| Deliver | `aod.deliver` | `"FEATURE: {NNN} - {name}" {deliver_flags...}` | `--autonomous "FEATURE: {NNN} - {name}" {deliver_flags...}` |
| Document | `aod.document` | no args | `--autonomous` |

- The column is the saved mode, except where [Who Asks](#who-asks-at-define-and-plan) removes `--autonomous` from Define or Plan.
- A title or idea is never a flag, but the stage commands take a flag from anywhere in their arguments. In `{title}`, `{idea}` and `{name}`, write every run of two or more hyphens as one space before you build the arguments. The only flags are the ones this table and these bullets add.
- Define passes the number before the title, because a title can itself contain `#45`. Plan passes the number so that a wrong branch is noticed.
- After a spec finding, Define gets `--revision` (`references/governance.md`). After "Address now", the stage gets `--revision` (the same file).
- Build on resume follows the saved mode like every other stage; `aod.build` continues from the `[X]` markers in tasks.md.
- `{deliver_flags...}` expands the per-feature flags forwarded from `/aod.orchestrate` via the Task description (e.g. `--no-tests="<reason>"`). When `/aod.run` is invoked standalone (not via `/aod.orchestrate`), `{deliver_flags...}` is empty. See aod-orchestrate SKILL.md Step 4.7 and Step 7.1.1 step 2.5 for the upstream contract.

<!-- pr_per_cycle:single -->
#### Deliver args (single mode)

When the pin is `single`, append `--orchestrated` to the Deliver args in both interactive and autonomous runs, for example `args: "--orchestrated --autonomous FEATURE: {NNN} - {feature_name} {deliver_flags...}"` (autonomous) or `args: "--orchestrated FEATURE: {NNN} - {feature_name} {deliver_flags...}"` (interactive). Deliver then never starts `/aod.document`; Document runs as its own stage and merges once through `pr-closeout.sh`. Split args are unchanged.
<!-- /pr_per_cycle:single -->

### Who Asks at Define and Plan

Apply before each call of Define or Plan, and at loop step 4 when the check passes. Read the stage's record with `bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_get ".stages.{stage}.acceptance.decision"'`. A state without `governance_tier` counts as Standard. "The file's `owner_acceptance`" is the `acceptance` of that stage's latest check, never your own reading of the file. First match wins:

| Found | Action |
|---|---|
| A recorded Stop (`stopped`), and the file's `owner_acceptance` is `accepted` | The owner's acceptance clears the Stop: record `accepted`, actor `owner`, print `You accepted the {scope \| plan} in /aod.{define \| plan} on {date from owner_acceptance}.`, and go on |
| A recorded Stop, and the file's `owner_acceptance` is not `accepted` | [The owner is asked](#the-owner-is-asked), in every tier |
| No recorded Stop; the tier is Standard or Full; and the position step's **Found at entry** note says this stage's spec.md or plan.md existed without `owner_acceptance` when the run was entered | Call the stage without `--autonomous`, for this and every later call of the stage in this session. When the check says `not_accepted`, print `Resuming at your {scope \| plan} decision.` first |
| Otherwise: the Light tier without a recorded Stop included, and a file the run itself wrote in this session (such as plan.md when Plan is called again after a spec finding) | Call in the saved mode |

Row 3 reads only the **Found at entry** note, never the file at call time: a file that the run writes or revises later in the session never sets it.

#### The owner is asked

- **Standard or Full, and the file has no `owner_acceptance`**: call the stage without `--autonomous`. When the check says `not_accepted`, print `Resuming at your {scope | plan} decision.` first. The command asks at its acceptance; its return rule records the answer.
- **Light, or the file already holds `auto-accepted`**: the command will not ask, so the run does. When the check is not `pass` (Light only), call the stage first, in the saved mode, without asking; it writes `auto-accepted`, [recording](#recording-an-acceptance) then meets exit 3 and comes back here. Never record `accepted` before such a call, because the call's automatic acceptance would replace it. Then ask with AskUserQuestion: `You stopped at the {scope | plan} decision on {date}. {It was accepted automatically since. |} Accept it now?`
  - **Accept**: record `accepted`, actor `owner`, and go on: the stage completes.
  - **Stop**: record `stopped`, actor `owner`, and halt with the Stop text of [Define](#define) item 6 or [Plan](#plan) item 5.

### Return Rules

Each applies when the stage's Skill call returns, in order, before anything is marked completed. Then the continuation rule: go on in the same turn.

Rejected and blocked ends, and spec findings, are handled in `references/governance.md`. Before following them, read `references/governance.md` with the Read tool, even if you read it earlier in the session. If it cannot be read, display an error and STOP.

#### Discover

Find the issue number in the output (or `gh issue list --label "stage:discover" --json number,title --limit 5` when `gh` is available). Set `github_issue`, `feature_id` (three digits, e.g. `22` → `"022"`) and `branch` (`{feature_id}-{feature_name}`). Create the feature branch if not already on it (`git checkout -b {branch}`, or confirm the current branch matches). Record the issue URL in `stages.discover.artifacts` and write the state.

#### Mode pin after Discover (both modes)

Right after the branch step (`git checkout -b {branch}`), run `source .aod/scripts/bash/aod-config.sh && aod_pr_mode "{feature_id}" [--autonomous]` to write the pin (a `split` pin for split features, a `single` pin for single), then commit it as `chore({feature_id}): pin pr_per_cycle=<mode>` with the trailer `Co-Authored-By: Claude <noreply@anthropic.com>`. This closes the mode-drift window across Build. Skip the commit when the pin already exists and is tracked.

#### Define

Also after a spec finding, when Define was called with `--revision`.

1. **Error end**: S0, S2, a number conflict, no issue, a spec check that still fails, or a revision that could not be applied. Log a `stage_error` with Define's message, save the state, print the text below, and halt. Do not call again, whatever sign-offs are on disk.
   ```
   Define stopped: {Define's message}
   Fix that, then resume with: /aod.run --resume
   ```
2. Run the [check](#the-check).
3. `blocked`, `rejected`: follow "A call that ended rejected or blocked" in `references/governance.md`.
4. `missing_signoff`: the PRD needs an Architect sign-off it does not have. With `acceptance=none` the owner stopped at the acceptance: run item 6's command first, so that the Stop is recorded. Log a `stage_error` and halt:
   ```
   Define stopped: the PRD needs an Architect sign-off ({prd}).
   Next: /aod.define #{n} --revision, then /aod.run --resume
   ```
5. `not_reviewed`, `no_spec` or `no_prd` after a call: as item 1, with `{sign-off} is missing in {file}` (from `pending`, or the missing file) as the message.
6. `not_accepted`: the owner stopped. (A call with `--autonomous`, or under Light, always leaves the key.) Record `stopped`, actor `owner`; save `current_stage: define`, Define `in_progress`, its `completed_at` null; print the text below; halt.
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_record_acceptance define stopped owner && s="$(aod_state_read | jq ".current_stage = \"define\" | .stages.define.status = \"in_progress\" | .stages.define.completed_at = null")" && aod_state_write "$s"'
   ```
   ```
   Stopped before you accepted the scope. State saved to .aod/run-state.json
   Resume with: /aod.run --resume (it asks for your decision again)
   ```
7. `pass`: [record the acceptance](#recording-an-acceptance) from the file, then [complete Define](#completing-define-or-plan).

#### Plan

1. **Error end**: any end other than these: accepted or already accepted (`Next: /aod.build`), the owner's Stop at the acceptance, the cap message, the blocked message, `SPEC FINDINGS`, or "This changes what the feature delivers". For example: P0 to P2, a number that differs from the branch's, an unreadable or empty PRD or spec.md, a checkout that git refused, `--revision` without feedback in an autonomous run, a draft that stopped before the review, `/aod.analyze` not clean, a revision that could not be applied, or Team-Lead files that still fail. Log a `stage_error`, save the state, print the text below, and halt. Do not call again, whatever sign-offs are on disk.
   ```
   Plan stopped: {aod.plan's message, with every command it names}
   Fix that, then resume with: /aod.run --resume
   ```
   A shrink warning in an autonomous run stops there again on every resume. The way out is in the message: run `/aod.plan #{n}` without `--autonomous`, then resume.
2. `SPEC FINDINGS`, or "This changes what the feature delivers": follow "Spec findings" in `references/governance.md`. This comes before the check, because rejected sign-offs can remain.
3. Run the [check](#the-check). `blocked`, `rejected`: follow "A call that ended rejected or blocked" in `references/governance.md`.
4. `not_reviewed`, `no_plan` or `no_tasks` after a call: as item 1, with `{sign-off} is missing in {file}` (from `pending`, or the missing file) as the message.
5. `not_accepted`: the owner stopped. Record `stopped`, actor `owner`; save `current_stage: plan`, Plan `in_progress`, its `completed_at` null; print the text below; halt.
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_record_acceptance plan stopped owner && s="$(aod_state_read | jq ".current_stage = \"plan\" | .stages.plan.status = \"in_progress\" | .stages.plan.completed_at = null")" && aod_state_write "$s"'
   ```
   ```
   Stopped before you accepted the plan. State saved to .aod/run-state.json
   Resume with: /aod.run --resume (it asks for your decision again)
   ```
6. `pass`: [record the acceptance](#recording-an-acceptance) from the file, then [complete Plan](#completing-define-or-plan).

#### Completing Define or Plan

Used by [Define](#define) item 7, [Plan](#plan) item 6, and loop step 4 when the check passes.

- **Define**: Glob `docs/product/02_PRD/{NNN}-*.md` and `specs/{NNN}-*/spec.md`; record both in `stages.define.artifacts`; mark Define completed.
- **Plan**: Glob `specs/{NNN}-*/plan.md`, `tasks.md` and `agent-assignments.md`; record them in `stages.plan.artifacts`; mark Plan completed. Unless the state already holds a non-null `build_progress` (a reopened Plan keeps it), count the waves in agent-assignments.md (sections labeled "Wave 1", "Wave 2", etc.), initialize `build_progress` (read-modify-write; other keys are kept), and print `Waves: {wave_count}`:
  ```
  bash -c 'source .aod/scripts/bash/run-state.sh && s="$(aod_state_read | jq ".build_progress = {total_waves: {wave_count}, completed_waves: 0, session_breaks: []}")" && aod_state_write "$s"'
  ```
- Print the stage summary line ([Recording an Acceptance](#recording-an-acceptance)).

#### Build

Each time `aod.build` has returned: read `references/error-recovery.md` with the Read tool, even if you read it earlier in the session, then follow "After Build completes" in its Stage halts section. If it cannot be read, display an error and STOP. When it stops there (`PARTIAL`, a Session Break, or Build stopped without `COMPLETE`), mark nothing completed, leave out loop steps 8 and 9, and halt. Only `COMPLETE` with every task done completes Build.

#### Deliver

Each time `aod.deliver` has returned: read `references/error-recovery.md` with the Read tool, even if you read it earlier in the session, then follow "After Deliver completes" in its Stage halts section. If it cannot be read, display an error and STOP. A halt record there ends the run without Document.

#### Document

**After Document completes**:

1. The document stage produces documentation review artifacts (CHANGELOG updates, docstrings, API docs, code simplification commits)
2. Record artifacts: Add PR URL and commit SHAs from the document branch merge to `stages.document.artifacts`
3. Write updated state atomically
4. Go on with loop step 8, which marks Document `completed`. Step 9 sets its label, and step 2 then reaches Lifecycle Complete, whose summary counts only `completed` stages.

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

### Recording an Acceptance

When Define or Plan passes, write the stage's acceptance record from the file's `owner_acceptance` (the check's `acceptance`):

| File `owner_acceptance` | Run state record |
|---|---|
| `accepted` | `accepted`, actor `owner` |
| `auto-accepted`, autonomous run | `auto-accepted`, `autonomous-run`, reason `autonomous run` (or `spec finding`, after a spec finding in an autonomous run) |
| `auto-accepted`, tier Light, interactive run | `auto-accepted`, `autonomous-run`, reason `light tier` |
| none, after the call | `stopped`, `owner` ([Define](#define) item 6, [Plan](#plan) item 5) |

When both an autonomous run and the Light tier apply, the reason is `autonomous run`, as `/aod.define` and `/aod.plan` name it first. A file auto-accepted before this run, met by an interactive run under Standard or Full, is recorded with reason `autonomous run`.

```
bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_record_acceptance {stage} {decision} {actor} "{reason}"'
```

- Read the old record first. When it held a different decision than the file shows, print `Run state said {old}, the file says {new}; the file decides.`, except when a recorded Stop meets `auto-accepted`: the Stop stands (exit 3, below). The frontmatter decides completion; the record is an audit copy.
- Exit 3 (`stop pending at {stage} since {date}`): a Stop is pending, so the record was not written. Apply [Who Asks](#who-asks-at-define-and-plan) before the stage can pass.
- Exit 2 or 1: log a `stage_error` and halt with the message.

**Stage summary line**, printed when Define or Plan passes:

```
Scope: {accepted by you | auto-accepted (autonomous run) | auto-accepted (Light tier) | auto-accepted (spec finding)}
Plan: {accepted by you | auto-accepted (autonomous run) | auto-accepted (Light tier) | auto-accepted (spec finding)}
```

Lifecycle Complete (`references/error-recovery.md`) lists both records under "Acceptances (not sign-offs)", apart from the gate count. An acceptance is never a gate.

### Stage Map

Show the stage map at loop step 5. For each stage in order (`discover`, `define`, `plan`, `build`, `deliver`, `document`), the marker comes from its status: `completed` → `[x]`, `in_progress` → `[>]`, `pending` → `[ ]`, `failed` → `[!]`. Plan is shown as `Plan` only.

```
Stage Map:
  {marker} Discover  {marker} Define  {marker} Plan  {marker} Build  {marker} Deliver  {marker} Document
```

Example, Build in progress:

```
Stage Map:
  [x] Discover  [x] Define  [x] Plan  [>] Build  [ ] Deliver  [ ] Document
```

### Transition Header

Before each stage call, print `--- STAGE {N}: {NAME} ---`:

| Stage | N | NAME |
|---|---|---|
| `discover` | 1 | DISCOVER |
| `define` | 2 | DEFINE |
| `plan` | 3 | PLAN |
| `build` | 4 | BUILD |
| `deliver` | 5 | DELIVER |
| `document` | 6 | DOCUMENT |

### Labels

After each stage completes (loop step 9), set the issue's `stage:*` label to the next stage, so the board follows the run.

1. **Prerequisites**: skip when `github_issue` in the state is null. Skip silently when `gh` is missing (`command -v gh`) or not authenticated (`gh auth status`).
2. **New label**:

   | Completed stage | New label |
   |---|---|
   | discover | `stage:define` |
   | define | `stage:plan` |
   | plan | `stage:build` |
   | build | `stage:deliver` |
   | deliver | `stage:document` |
   | document | `stage:done` |

3. **Update**: `bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_update_stage {github_issue} {new_stage}'`
4. **Failure**: warn and go on, never halt: `"Note: GitHub label update skipped ({reason}). Orchestration continues."`
5. **Backlog refresh**: `bash .aod/scripts/bash/backlog-regenerate.sh 2>/dev/null || true` (fire-and-forget).

A resume whose label differs from the state is handled in `references/entry-modes.md`: the label is set to the state's stage, with both printed, and no question.

<!-- pr_per_cycle:single -->
#### Label and BACKLOG updates (single mode)

When the pin is `single`, skip the post-Deliver relabel (deliver to document) and the BACKLOG regen (Document sets `stage:document` itself and closeout regenerates BACKLOG on the feature branch), and skip the label and BACKLOG update after Document (closeout sets `stage:done`). This keeps the default branch and the Document working tree clean.
<!-- /pr_per_cycle:single -->

### Error Logging

Record stage errors and significant events in the state's `error_log`. The log is append-only: never remove or change an entry.

```
bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_append ".error_log" "$(jq -n --arg m "$(cat)" "{timestamp: (now | todate), stage: \"{current_stage}\", type: \"{type}\", message: \$m, recoverable: true}")"' <<'AOD_MESSAGE'
{message}
AOD_MESSAGE
```

The message goes in on standard input, as it is (no escaping), so a quote in it never reaches the shell. Never put it on the command line.

| Type | When used |
|---|---|
| `stage_error` | A stage command ended on an error, a check exited 2, a record could not be written, or Deliver halted |
| `governance_rejection` | A call ended rejected (also one `gate_rejections` entry), or a spec finding in an interactive run |
| `governance_blocked` | A call ended blocked (also one `gate_rejections` entry) |
| `user_abort` | The owner chose Abort at a Deliver halt |
| `artifact_missing` | An artifact recorded in the state is not on disk (resume) |
| `state_corruption` | The state file failed validation |
| `github_error` | A `gh` operation failed |
| `skill_invocation_error` | A Skill call returned an unexpected result |
| `build_incomplete` | Build ended with tasks left (Session Break) |
| `build_stopped` | All tasks are done, but Build did not report `COMPLETE` |
| `invalid_config`, `precondition_failed`, `gh_unavailable` | Startup preflight halts |

Every entry has `recoverable: true`.
