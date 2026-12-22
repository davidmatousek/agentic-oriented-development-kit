---
name: aod-plan
description: "Plan stage orchestrator that checks Define's approved spec, then runs the Plan sub-steps (project-plan → tasks) in sequence with governance gates. Stops on rejection, continues through approvals. Use this skill when you need to run the full Plan stage, navigate planning sub-steps, or resume after a rejection."
user-invocable: false
---

# Plan Stage Orchestrator Skill

## Purpose

Orchestrates the full Plan stage: it checks that `/aod.define` left an approved spec, then runs project-plan → tasks in sequence. After each sub-step completes and its governance review passes (APPROVED), the orchestrator automatically advances to the next sub-step. If any review returns CHANGES_REQUESTED or BLOCKED, the orchestrator stops and reports the rejection so the user can fix and re-run `/aod.plan` to resume.

With 1M context, all three artifacts and their reviews fit comfortably in a single session.

## How It Works

### Step 1: Determine Feature Context

0. **Enforcement notice** (non-blocking, always exits 0; skip when the script is absent; skip when `/aod.plan` already printed it this run): `[ -f .aod/scripts/bash/enforcement-check.sh ] && bash .aod/scripts/bash/enforcement-check.sh --notice`. Show its output as is.
1. **Resolve NNN**: get the branch (`git branch --show-current`). On a `{NNN}-*` branch, NNN comes from the branch, and an argument that names another number stops the run. Otherwise take it from the argument: `#NNN`, a bare number, or `PRD: NNN - topic`. Pad it to three digits (`#5` is `005`). With neither, stop and ask for `/aod.plan #NNN`.
2. **Match the specs directory**: list `specs/{NNN}-*/`. `{dir-name}` below is the name of the single match, and the branch takes exactly that name. Feature branches are mandatory, so do not ask before creating one.

   On `main` with one directory, first judge the pair (Step 4, Approval checks). When it is not approved, stop with the message given there; when spec.md is missing, stop as for 0 directories. Both come before any branch, push or label change.

   | On | Directories | Action |
   |----|-------------|--------|
   | `main` | 1 | `git checkout -b {dir-name}`; if that branch already exists, `git checkout {dir-name}` |
   | `main` | 0 | Stop: `No spec for #NNN. Run /aod.define #NNN.` |
   | `main` | 2+ | Stop and list them; create no branch |
   | feature branch | 1, same name | Continue |
   | feature branch | 1, other name | Stop, name both, and print the fix |
   | feature branch | 2+ | Stop and list them |
   | feature branch | 0 | Stop: run `/aod.define #NNN` |

   `main` here is the repository's default branch (`aod_default_branch` in `aod-config.sh`), and a feature branch is `{NNN}-*`. On any other branch or a detached HEAD, stop and create nothing: `Check out {default branch} or the feature's branch, then run /aod.plan #NNN again.`

   Before the `main`, 0 stop, look for an existing `{NNN}-*` branch (`git branch -a --list "{NNN}-*" "*/{NNN}-*"`). When there is one, the message names it first: `Branch <name> exists. Check it out and run /aod.plan again.` A feature whose files are committed on its branch has no directory on `main`, and `/aod.define` there would start it over.

   The fix for a name mismatch is a choice of two commands. Print both and run neither:
   - rename the directory: `git mv specs/<dir> specs/<branch>` (`mv` when it is not committed yet)
   - rename the branch: `git branch -m <dir>`

   When the branch is already pushed, recommend renaming the directory: `git branch -m` renames neither the remote branch nor its PR.
3. **Pin the PR mode, then open Draft PR**: After creating the branch, resolve and pin the `pr_per_cycle` mode (both modes write the pin), then push and open a draft PR so work is visible early:
   ```bash
   source .aod/scripts/bash/aod-config.sh
   PR_MODE=$(aod_pr_mode "{dir-name}")   # single|split; rc 4 = invalid config (interactive: warns and uses split)
   git add ".aod/pr-mode/{NNN}"                  # the pin rides in the branch-opening commit
   git commit --allow-empty -m "chore({NNN}): open feature branch"
   git push -u origin {dir-name}
   gh pr create --draft \
     --title "{NNN}: {Feature Name}" \
     --body "Draft PR for feature {NNN}. Opened automatically at plan stage."
   ```
   If `gh` is unavailable, skip silently (graceful degradation). Store the PR number for later use.
   If you are already on a feature branch (for example a re-run) and `.aod/pr-mode/{NNN}` is missing, resolve and write the pin there and commit it as `chore({NNN}): pin pr_per_cycle=<mode>` with the trailer `Co-Authored-By: Claude <noreply@anthropic.com>`. `aod_pr_mode` writes a pin only when HEAD is the `{NNN}-*` feature branch, never on `main` or an unrelated branch.
<!-- pr_per_cycle:single -->
   #### Draft PR body (single mode)

   When `PR_MODE=single`, create the draft PR with this body instead of the one above. The body appends `Closes #$((10#{NNN}))` (unpadded issue number) and the machine-readable mode marker:
   ```bash
   gh pr create --draft \
     --title "{NNN}: {Feature Name}" \
     --body "Draft PR for feature {NNN}. Opened automatically at plan stage.

   Closes #$((10#{NNN}))

   <!-- aod:pr_per_cycle=single -->"
   ```
   Under `/aod.run` this step is not reached (aod-run invokes the sub-commands directly), so no plan-time PR exists. In single mode the PR is created by `/aod.deliver`.
<!-- /pr_per_cycle:single -->
4. **Move the stage**: read the issue's current label:
   ```bash
   gh issue view "$((10#{NNN}))" --json labels --jq '[.labels[].name | select(startswith("stage:"))][0] // ""'
   ```
   Only when this exits 0 and prints `stage:define`, move the issue to Plan and regenerate BACKLOG.md:
   ```bash
   bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_update_stage "$((10#{NNN}))" plan' && bash .aod/scripts/bash/backlog-regenerate.sh
   ```
   Otherwise leave the issue as it is. Without `gh`, skip silently.

### Step 2: Read Artifact States

For each artifact (spec.md, plan.md, tasks.md), determine its approval status:

1. **Check file existence** — if file cannot be read (missing, permissions, encoding), treat as "does not exist"
2. **Parse YAML frontmatter** — extract the `triad:` block between `---` delimiters
3. **Extract sign-off status** — read `triad.{role}_signoff.status` for the required reviewers

### Step 3: Evaluate Frontmatter (with error handling)

For each artifact file, apply these rules in order:

1. **File does not exist** → status = `missing`
2. **File exists but has no `---` frontmatter delimiters** → status = `not_approved`, emit: "Note: {file} has no frontmatter. Running {sub-step} for review."
3. **File has frontmatter but no `triad:` key** → status = `not_approved`, emit: "Note: {file} frontmatter missing triad block. Running {sub-step} for review."
4. **`triad:` exists but required sign-off field is null or missing** → status = `not_approved`
5. **Sign-off status is not a recognized value** → status = `not_approved`, emit: "Warning: Unexpected status '{value}' in {file}. Re-running {sub-step}."
6. **YAML parse error** → status = `not_approved`, emit: "Warning: Could not parse frontmatter in {file}. Re-running {sub-step}."

For spec.md, these notes end with "Define has to review it." instead of their last sentence.

**Recognized approved statuses**: `APPROVED`, `APPROVED_WITH_CONCERNS`, `BLOCKED_OVERRIDDEN`

An `APPROVED_WITH_CONCERNS` artifact advances the loop, but its concerns must still be addressed before delivery.

### Step 3b: Read Governance Tier

Read `.aod/memory/constitution.md` and extract the governance tier:

1. Look for the `## Governance Tiers` section
2. Find the configuration block: `governance:` → `tier:` value
3. Valid values: `light`, `standard`, `full`
4. If not found or invalid: default to `standard`

**Tier selects the Step 4 table.**

### Step 4: Apply Decision Table

Read the table from top to bottom. The first matching row wins.

**Standard and Full tiers** (default behavior):

| spec.md exists? | spec PM approved? | plan.md exists? | plan dual-approved? | tasks.md exists? | tasks triple-approved? | Action |
|-----------------|-------------------|-----------------|---------------------|------------------|------------------------|--------|
| No | — | — | — | — | — | Stop: run `/aod.define #NNN` |
| Yes | No | — | — | — | — | Stop: run `/aod.define #NNN` |
| Yes | Yes | No | — | — | — | Invoke `/aod.project-plan` |
| Yes | Yes | Yes | No | — | — | Invoke `/aod.project-plan` (needs dual sign-off) |
| Yes | Yes | Yes | Yes | No | — | Invoke `/aod.tasks` |
| Yes | Yes | Yes | Yes | Yes | No | Invoke `/aod.tasks` (needs triple sign-off) |
| Yes | Yes | Yes | Yes | Yes | Yes | Report "Plan stage complete" |

**Light tier** (reduced gates):

| spec.md exists? | plan.md exists? | plan dual-approved? | tasks.md exists? | tasks triple-approved? | Action |
|-----------------|-----------------|---------------------|------------------|------------------------|--------|
| No | — | — | — | — | Stop: run `/aod.define #NNN` |
| Yes, not approved | — | — | — | — | Stop: run `/aod.define #NNN` |
| Yes | No | — | — | — | Invoke `/aod.project-plan` |
| Yes | Yes | No | — | — | Invoke `/aod.project-plan` (needs dual sign-off) |
| Yes | Yes | Yes | No | — | Invoke `/aod.tasks` |
| Yes | Yes | Yes | Yes | No | Invoke `/aod.tasks` (needs triple sign-off) |
| Yes | Yes | Yes | Yes | Yes | Report "Plan stage complete" |

**Full tier** uses the same table as Standard.

**Approval checks per artifact**:
- **spec.md** (all tiers): "spec PM approved?" and the Light table's `not approved` judge the pair, the PRD and spec.md together. `triad.pm_signoff.status` is approved in spec.md and in the PRD, and so is the PRD's `triad.architect_signoff.status` if it has one. The PRD is the file named in spec.md's `prd_reference`; when that key or file is missing, check spec.md alone. A `Stop:` for an unapproved pair says why before the command: `The PRD and spec of #NNN are not approved yet: {reviewer} {asked for changes | blocked it | has not reviewed the current text}. Run /aod.define #NNN, then /aod.plan.`
- **plan.md**: `triad.pm_signoff.status` AND `triad.architect_signoff.status` are both approved
- **tasks.md**: `triad.pm_signoff.status` AND `triad.architect_signoff.status` AND `triad.techlead_signoff.status` are all approved

**Invariant**: Triple sign-off on tasks.md is the governance floor for ALL tiers, including Light.

### Step 5: Execute Orchestration Loop

Based on the decision table, determine the **starting sub-step** (the first one that needs work). Then run sub-steps in sequence, advancing automatically on approval.

**Loop logic**:

1. **Invoke the current sub-step** using the Skill tool (`aod.project-plan` or `aod.tasks`). A `Stop:` action invokes nothing: print it and end.
2. **After the sub-step completes**, check the governance outcome:
   - **APPROVED** (or APPROVED_WITH_CONCERNS): Display a brief progress line, then **re-read artifact states** (Step 2) and **re-apply the decision table** (Step 4) to determine the next sub-step. Continue the loop.
   - **CHANGES_REQUESTED or BLOCKED**: **Stop the loop.** Display the rejection details. When the sub-step printed its own `Next:` and `Then:` lines (the `spec:` stop of `/aod.project-plan`), repeat those; otherwise instruct the user to fix the issues, then re-run `/aod.plan` to resume.
3. **If the decision table returns "Plan stage complete"**: Exit the loop and display:

```
PLAN STAGE COMPLETE

All artifacts approved:
- spec.md: PM sign-off ✓
- plan.md: PM + Architect sign-off ✓
- tasks.md: PM + Architect + Team-Lead sign-off ✓

Next: Run /aod.build to start implementation.
```

**Progress display between sub-steps**:

After each approved sub-step, display a brief status line before advancing:

```
✓ spec.md — PM approved. Advancing to project-plan...
```
```
✓ plan.md — PM + Architect approved. Advancing to tasks...
```

Re-read artifact states after each sub-step. Do NOT assume the next sub-step — the decision table handles edge cases (e.g., plan.md exists but lost dual approval).

## Edge Cases

### No PRD exists
If the feature has neither a PRD (no `docs/product/02_PRD/{NNN}-*.md`) nor a spec.md, warn:
```
No PRD and no spec found for this feature.

The Plan stage requires both as input. Run /aod.define #NNN first to create them,
then return to /aod.plan #NNN.
```

### Direct sub-command invocation
The orchestrator does not block direct invocation of `/aod.project-plan` or `/aod.tasks`. Those commands work independently — the orchestrator is a convenience layer, not a gatekeeper.

### Re-run after rejection
If a governance gate rejects (e.g., PM requests changes to plan.md), the user fixes issues and re-runs `/aod.plan`. The orchestrator detects the missing/rejected sign-off and re-invokes the correct sub-step, then continues the loop from there.

### Mid-stage resume
If the user previously completed spec.md and plan.md (both approved) and runs `/aod.plan`, the orchestrator skips directly to `/aod.tasks` — it only runs what's needed.

## Integration

### Reads
- `specs/{NNN}-*/spec.md` — check existence and PM sign-off
- `specs/{NNN}-*/plan.md` — check existence and dual sign-off
- `specs/{NNN}-*/tasks.md` — check existence and triple sign-off
- `docs/product/02_PRD/{NNN}-*.md` — check PRD existence (edge case)

### Invokes (in sequence, advancing on approval)
- `/aod.project-plan` — when plan needs creation or dual approval
- `/aod.tasks` — when tasks need creation or triple approval

### Updates
- On the first run: the feature branch, `.aod/pr-mode/{NNN}`, the draft PR, the issue's stage label and BACKLOG.md (Step 1). The sub-commands write plan.md and tasks.md.
