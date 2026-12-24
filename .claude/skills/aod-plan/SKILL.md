---
name: aod-plan
description: "Internal skill invoked by /aod.plan to open the feature branch and to draft or revise plan.md, its design files and tasks.md. Do NOT invoke directly — use /aod.plan instead, which chooses the path and handles review, sign-offs and owner acceptance."
user-invocable: false
---

# Plan: Branch and Drafting

Open the feature's branch, then write plan.md (how it is built) and tasks.md (the work, in order) from the approved PRD and spec.md.

`/aod.plan` calls this skill in the main session. It has already checked the PRD and spec.md and chosen the path. It also owns the review, the sign-offs and `owner_acceptance`. Leave those to it, except for withdrawing an approval in Step 2.

**What the command passes**: the path, the issue number, the specs directory, the PRD path or `none`, which of the PRD and spec.md changed since the plan was written, their current fingerprints, the feedback, the owner's words, and whether `--autonomous` and `--orchestrated` were given. With `--autonomous`, ask nothing.

In this file `{number}` is the issue number without leading zeros, `{NNN}` is the same number padded to three digits, `{dir-name}` is the name of the specs directory, and `{specs_dir}` is `specs/{dir-name}`.

## What each path does

Every path starts with Step 1. "Scope changed" means that the command named the PRD or spec.md as changed.

| Path | plan.md | tasks.md |
|---|---|---|
| Full plan (P4) | draft | draft |
| Tasks only (P5) | leave unchanged, byte for byte; only an old `owner_acceptance` goes (Step 2), and a spec finding adds `planned_from` (4.6 of the command) | draft; when it exists, keep it and apply the feedback |
| Tasks only (P5), scope changed | bring in line | bring in line; draft when missing |
| Resume (P6) | keep it, apply the feedback, bring it in line when the scope changed; draft when it is still the empty template | the same; draft when missing |
| Revise (P3, P7 Revise, Request changes) | apply the feedback, bring it in line when the scope changed | the same |
| Keep (P7) | Step 1, then write the current `planned_from` to each of the two files that has the key. Change nothing else | |
| Branch only (P8, P9) | Step 1 only | |

Work on plan.md first (Step 3), then on tasks.md (Step 4). A file that exists is revised (Step 5), never drafted over. When it cannot be read, stop, and name the file and the problem.

## Step 1: Open the branch

**With `--orchestrated`**: when on the default branch, check out `{dir-name}`, as in item 1 below. Do nothing else in this step: `/aod.run` has set the PR mode and takes care of the PR and the issue.

**Otherwise**:

1. **Branch**: on the default branch, run `git checkout -b {dir-name}`, or `git checkout {dir-name}` when that branch exists, locally or on the remote. Feature branches are mandatory, so do not ask. When git refuses because of local changes, print its message, then `Commit or move the files git names, then run /aod.plan #{number} again.`, and stop.
2. **PR mode and draft PR**: when this run created the branch, resolve and pin the `pr_per_cycle` mode (both modes write the pin), then push and open a draft PR so that work is visible early:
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
   Without `gh`, leave out the PR.
   When the branch existed already and `.aod/pr-mode/{NNN}` is missing, only resolve the mode as above, and commit the pin as `chore({NNN}): pin pr_per_cycle=<mode>` with the trailer `Co-Authored-By: Claude <noreply@anthropic.com>`. `aod_pr_mode` writes a pin only when HEAD is the `{NNN}-*` feature branch.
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
<!-- /pr_per_cycle:single -->
3. **Move the stage**: read the issue's current label:
   ```bash
   gh issue view "$((10#{NNN}))" --json labels --jq '[.labels[].name | select(startswith("stage:"))][0] // ""'
   ```
   Only when this exits 0 and prints `stage:define`, move the issue to Plan and regenerate BACKLOG.md:
   ```bash
   bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_update_stage "$((10#{NNN}))" plan' && bash .aod/scripts/bash/backlog-regenerate.sh
   ```
   Otherwise leave the issue as it is. Without `gh`, skip silently.

## Step 2: Withdraw the approval

On every path except Keep and Branch only, right after Step 1 and also when nothing will change:

1. Remove the `owner_acceptance` key from plan.md if it has one, also when plan.md will not be reviewed.
2. In each file that will be reviewed, set the status of every approved sign-off (`APPROVED`, `APPROVED_WITH_CONCERNS`, `BLOCKED_OVERRIDDEN`) to `null`. Keep its other keys, `rounds` and `notes` included, and give each key its own line. Leave any other status, and a sign-off that is only `null`, as it is. Do tasks.md first: Build reads its sign-offs.

Both files will be reviewed, except on Tasks only without a changed scope: there it is tasks.md alone. If the run stops halfway, Build then finds the files not approved, and the next run reviews them.

## Step 3: Draft plan.md

1. **Start**: when plan.md does not exist, run `bash .aod/scripts/bash/setup-plan.sh --json`. It copies the template to `IMPL_PLAN`. Never run it for a plan.md that exists.
2. **Frontmatter**: put `planned_from` at the top with the first write ([below](#planned_from)).
3. **Read** spec.md, the PRD, `{specs_dir}/research.md` and `.aod/memory/constitution.md`. Take the owner's words and the feedback into account.
4. **Fill the template**: Technical Context (write `NEEDS CLARIFICATION` for what is open), Constitution Check, project structure with real paths.
5. **Settle the open questions.** Answer small ones directly. Start research agents, in parallel, only for large questions that do not depend on each other. Write each answer as decision, rationale and alternatives considered under `## Plan research` in research.md. Leave the rest of that file unchanged. When the section exists, update only that section.
6. **Write the design files that apply**, in `{specs_dir}`:
   - `data-model.md` when the feature has data: entities, fields, relationships, validation rules, state changes.
   - `contracts/` when the feature has interfaces, in the form that fits them.
   - `quickstart.md`: how to try the finished feature.
7. **Check the constitution again** against the design. Justify a violation in Complexity Tracking.

**Spec findings.** In any step, a question or violation may be one that only the PRD or spec.md can settle: a requirement cannot be built, is scoped wrongly, or is wrong about the existing system. Then keep the drafts, stop, and return these findings to the command as spec findings. It ends the run (its 4.6). When any other violation cannot be justified, or another `NEEDS CLARIFICATION` is still open, stop before the review:

```
Stopped: {what}. The files are saved but not reviewed.
Fix it in {file} and run /aod.plan #{number}, or answer here: /aod.plan #{number} {your answer}
```

**Rubric check.** Check plan.md against `.aod/templates/rubrics/architect-review.md`, sections 1 to 4, and fix what falls short before you draft tasks. Do NOT apply the Architect's strategic-veto authority (BLOCKED status decisions). That belongs to the reviewer.

## Step 4: Draft tasks.md

Read plan.md, spec.md and the design files that exist. Use `.aod/templates/tasks-template.md` as the structure and the owner's words as context. Do not take tasks or structure from the tasks.md of an earlier feature: some of those contain delivery work.

Replace the template's frontmatter with `planned_from` ([below](#planned_from)). Keep the Definition of Done block and the `<!-- DOD-ACK -->` line as they are, and replace every sample task.

### Structure

Organize tasks by user story so each story can be implemented and tested independently. Every requirement and story of spec.md has a task, and no task adds scope.

- **Phases**: Setup, then Foundational (what all stories need), then one phase for each user story in priority order, then Polish.
- **A story phase** has its goal, how to test it on its own, and its tasks in the order tests, models, services, endpoints, integration. An entity or interface that serves several stories goes in the earliest of them, or in Setup or Foundational.
- **Tests** only when the spec or the owner asks for them. Then the test for a contract comes before the code.
- **After the phases**: the dependencies and order of the stories, examples of what can run in parallel, and an implementation strategy that starts with the smallest useful part.

### Task format

Build and its scripts read these lines:

```text
- [ ] {ID} [P] [RO] [US1] {what to do, with the exact file path}
```

- **ID**: `T001`, `T002` and so on, in the order of execution.
- **`[P]`**: only when the task can run in parallel. It changes other files than the tasks beside it and does not depend on an unfinished one.
- **`[RO]`**: on every review, checkpoint, verification, diagnosis and test-run task. Its only output is a results file. Work for product-manager, architect, team-lead or code-reviewer is always `[RO]`. A task that changes any other file never is, and goes to another agent.
- **`[US1]`**: the story, on every task in a story phase and nowhere else.
- **Description**: one piece of work for one agent, clear enough to do without more context.

```text
Right: - [ ] T012 [P] [US1] Create the User model in src/models/user.py
Right: - [ ] T020 [RO] [US1] Architect threat review: input handling in scripts/import.sh
Wrong: - [ ] T012 [US1] Create the model     (no file path)
Wrong: - [ ] [US1] T012 Create the User model in src/models/user.py     (label before the ID)
```

### Checkpoint and reviews

Build runs one Architect checkpoint, by default when the second wave closes (a wave is a group of tasks that run at the same time), and one final review of the branch. So no task is the general checkpoint or the final review of the branch. A review of a narrower subject is allowed, and its task names the subject.

Only when the core of the feature is finished after the second wave, add this line to the section on dependencies and order:

```markdown
**Checkpoint after**: T018. The import and its error handling are only complete here, and the owner tries it by hand from T019 on.
```

- One line, one task, with the reason. The task lies before any task in which the owner runs the feature by hand.
- No line means the default. A plan cannot drop the checkpoint, and no line may say so.

### Where the tasks end

Tasks end where Build ends. `.aod/templates/rubrics/teamlead-review.md`, section 5, lists the delivery work that no task may do and says how to judge it. Work after Build that no command does goes under `## After Build`, as notes without checkboxes. Do not list what a command does anyway, such as merging the PR. Leave the section out when there is nothing to list.

### Checks

1. **Format**: this prints nothing when every checkbox line has the right form:
   ```bash
   grep -nE '^[[:space:]]*- \[[ xX]\]' {specs_dir}/tasks.md | grep -vE '^[0-9]+:- \[[ xX]\] T[0-9]{3,}[a-z]? (\[P\] )?(\[RO\] )?(\[US[0-9]+\] )?[^[ ]'
   ```
   Then read the tasks once for missing file paths and story labels.
2. **Rubric**: check tasks.md against `.aod/templates/rubrics/teamlead-review.md`, sections 1 to 5, and fix what falls short. There are no assignments yet, so for section 2 check that each task fits one agent. Do NOT apply the Team-Lead's strategic-veto authority (NOT_FEASIBLE or BLOCKED status decisions). That belongs to the reviewer.

## Step 5: Revise

This applies to every change to a file that exists, also when the command changes the files after a review round.

- **Change only what is affected** by the feedback, the owner's words or the changed scope. Keep the rest as it is, sign-offs included.
- **Feedback**: leave out what the text already answers, and what a line starting with `Owner decision:` settles. Only the owner writes such a line.
- **Changed scope**: go through the PRD and spec.md requirement by requirement. Work in what is new or different, and take out what is gone.
- **Keep the files in agreement.** A change to the approach, a design file or a requirement is made in plan.md, in the design file and in the tasks. An answer to a technical question goes under `## Plan research`.
- **Finished tasks** (`[X]`) keep their ID, check mark and text. Rework gets a new task with the next free ID. Unfinished tasks that are no longer needed are removed. No ID is used twice, not even that of a removed task.
- **Missing parts** of an unfinished draft are added by the rules of Steps 3 and 4.

Then run the checks again for each file you changed: the constitution and rubric checks of Step 3 for plan.md, the checks of Step 4 for tasks.md. After a review round, the command handles a check that still fails, not the stop of Step 3.

## `planned_from`

Says which text the file was written for:

```yaml
planned_from: {prd: {fingerprint}, spec: {fingerprint}}
```

Take both values from the command. Write the key above `triad:` in each of the two files this run drafts or revises:

- **Draft**: with the first write.
- **Revision**: as the last edit, after you have compared the file with the current PRD and spec.md. If the run stops earlier, the old value shows that the file is behind.

## Report

Check that plan.md and tasks.md both exist. A missing file is an error: stop and name it. Then return to the command with one line for each change, naming the file, and any feedback you could not work in. On Tasks only, that includes feedback that needs a change to plan.md.
