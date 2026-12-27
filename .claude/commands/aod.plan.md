---
description: Plan a feature in one pass - plan.md and tasks.md, one review by all three roles, one owner acceptance
---

## User Input

```text
$ARGUMENTS
```

## Overview

Turns the approved PRD and spec.md of a feature into plan.md and tasks.md ("the plan files"), has the product-manager, architect and team-lead review them together, and asks the owner to accept once. The `aod-plan` skill opens the branch and does the drafting. This command chooses the path and does the checks, review, sign-offs and acceptance.

```
/aod.plan #NNN [--autonomous]
/aod.plan [#NNN]                          (on the feature's branch)
/aod.plan #NNN --revision [--autonomous]
```

`{number}` is the issue number without leading zeros, and `{NNN}` is the same number padded to three digits.

## Step 0: Notice and flags

First run this and show its output as it is. It never blocks:

```bash
[ -f .aod/scripts/bash/enforcement-check.sh ] && bash .aod/scripts/bash/enforcement-check.sh --notice
```

Then take the flags out of the user input. A flag that is absent is `false`.

| Flag | Sets | Effect |
|---|---|---|
| `--autonomous` | `autonomous = true` | Ask nothing; take the default each step names |
| `--revision` | `revision_mode = true` | Revise plan files that exist. Without both files it has no effect |
| `--orchestrated` | `orchestrated = true` | Set by `/aod.run`. Wherever this command ends, return to the run's loop after the message; the run goes on in the same turn |

## Step 1: Judge

This step only reads. It decides the path before anything is committed, pushed, labeled or written, on every branch.

### 1.1 Issue number

On a `{NNN}-*` branch (`git branch --show-current`) the number is the branch's. There, only the start of the input can name another issue: `#NNN`, the form `PRD: NNN - topic`, or a number with nothing after it. Everything else, such as `2 tasks are too big` or a later `#205`, is the owner's words. On any other branch take the number from the input: the first `#NNN`, else the `PRD:` form, else a number at its start. With neither, stop and ask for `/aod.plan #NNN`. When branch and input give different numbers, stop: `The input names #{number}, but the current branch is {branch}. Switch branches, or run /aod.plan without a number.`

What is left of the user input, without the flags, the number, the `PRD:` form and words that only name the feature (its topic, title or directory name), is **the owner's words**.

### 1.2 Branch and directory

List `specs/{NNN}-*/`, the default branch, and the feature's branches, local and remote:

```bash
bash -c 'git fetch --quiet --no-tags --prune origin "+refs/heads/{NNN}-*:refs/remotes/origin/{NNN}-*"; source .aod/scripts/bash/aod-config.sh; echo "default: $(aod_default_branch)"; aod_feature_branch_candidates {NNN}'
```

When the fetch fails (offline, no remote), go on with what the rest prints. `main` below is the default branch, and `{dir}` is the name of the one specs directory. The first row that matches wins, and every row but the last stops the run (P0; without a spec, P1):

| On | Found | Message |
|---|---|---|
| neither `main` nor a `{NNN}-*` branch, or a detached HEAD | | `Check out {default branch} or the feature's branch, then run /aod.plan #{number} again.` |
| any | two or more directories | List them. `Keep one, rename or remove the others, then run /aod.plan #{number}.` |
| `main` | no directory, a branch | `Branch {name} exists. Check it out and run /aod.plan again.` List all when there are several |
| any | no directory | `No spec for #{number}. Run /aod.define #{number}, then /aod.plan #{number}.` |
| `main` | one directory, and a branch with another name | The name mismatch below |
| the feature's branch | one directory with another name | The name mismatch below |
| any | one directory | Go on |

Name mismatch. Print the message, run nothing:

```
Issue #{number} has two names: branch {branch} and directory specs/{dir}.
{Run one of these | when the branch is on the remote: Run this}, then /aod.plan #{number}:
- rename the directory: git mv specs/{dir} specs/{branch}     (mv when it is not committed yet)
{leave out when the branch is on the remote, because it renames neither the remote branch nor its PR:}
- rename the branch: git branch -m {branch} {dir}
```

When a branch `{dir}` exists as well, neither command helps. Print this instead:

```
Two branches belong to #{number}: {branch} and {dir}. The specs directory matches {dir}.
To go on there: git checkout {dir}, then /aod.plan #{number}. Look at {branch} before you remove it.
```

### 1.3 The four files

Read the frontmatter of spec.md, plan.md, tasks.md and the PRD. The PRD is the file that spec.md names in `prd_reference`; without that key or file, go on without a PRD. The key counts only as `docs/product/02_PRD/` and a name of `A-Z a-z 0-9 . _ -` that ends in `.md`. With any other value stop, as for a file that is not readable: name the value, and never put it into a command.

**Which copy counts.** On the feature's branch, and when no branch `{dir}` exists: the file on disk. On `main` with a branch `{dir}`: the file as it will be after the checkout. A path that `git status --porcelain -- {path}` lists is the one on disk, because Define and Plan do not commit their files. For any other path it is the one on the branch, `git show "{ref}:{path}"`, where `{ref}` is what `aod_feature_branch_ref {dir}` (also in `aod-config.sh`) prints. A path the branch does not have is missing.

**Approved** means a status of `APPROVED`, `APPROVED_WITH_CONCERNS` or `BLOCKED_OVERRIDDEN`:

- **The PRD and spec.md** are approved when `pm_signoff` is approved in both, and so is the PRD's `architect_signoff` if it has one. Without a PRD, spec.md's `pm_signoff` alone decides.
- **plan.md** is approved when `pm_signoff` and `architect_signoff` are, and so is `techlead_signoff` if it has one. `techlead_signoff: null` on one line means that it has none.
- **tasks.md** needs all three.

**Not readable.** When the PRD or spec.md is there but cannot be read or parsed, stop: `{file}: {problem}. Fix it, then run /aod.plan #{number}.` A plan.md or tasks.md that is there without readable sign-offs is not missing: it counts as not approved, and is never drafted over. When its frontmatter cannot be read, print one line that names the file and the problem.

**Keep the start values.** Note the status, `rounds` and note of every sign-off in plan.md and tasks.md as they are now. Steps 5 and 6 use these values for the whole run. A sign-off without `rounds` comes from the time before this command wrote them.

### 1.4 Changed scope

The fingerprint of the PRD and of spec.md is their text without the frontmatter:

```bash
tr -d '\r' < "{file}" | sed '1,/^---$/d' | git hash-object --stdin | cut -c1-12
```

For a copy on the branch, put `git show "{ref}:{path}" |` in front and leave out `< "{file}"`. Without a PRD its value is `none`. `e69de29bb2d1` for an approved file means that it has no text: stop and name it.

Compare both values with `planned_from` in plan.md and in tasks.md. The PRD or spec.md **has changed** when its value differs in either file: an interrupted revision can leave one of them behind. A plan file without the key is older than this check and counts as current.

### 1.5 The path

The first row that matches wins. P1 and P2 stop here, like P0 in 1.2.

| # | Found | Path for the skill |
|---|---|---|
| P1 | No spec.md, or the PRD and spec.md are not approved | Stop with the P1 message |
| P2 | tasks.md without plan.md | Stop with the P2 message |
| P3 | `revision_mode`, and both plan files exist | Revise |
| P4 | No plan.md | Full plan |
| P5 | plan.md approved, tasks.md missing or not approved | Tasks only |
| P6 | plan.md not approved | Resume |
| P7 | Both approved, and the PRD or spec.md has changed | Ask: Revise or Keep |
| P8 | Both approved, no `owner_acceptance` in plan.md | Branch only; with owner's words, Revise |
| P9 | Both approved, `owner_acceptance` present | Branch only |

- **P1 message**: without spec.md, as in 1.2. Otherwise `The PRD and spec of #{number} are not approved yet: {reviewer} {asked for changes | blocked it | has not reviewed the current text}. Run /aod.define #{number}, then /aod.plan #{number}.`
- **P2 message**: `specs/{dir}/tasks.md has no plan.md, so nothing says what the tasks were planned from. Put plan.md back, or move tasks.md away to plan again. Then run /aod.plan #{number}.`

**P7 question** (AskUserQuestion): `{file} changed after the plan was approved.` Say what changed only when you can see it: the fingerprint shows that a text changed, not what, and a difference between the spec and the plan can be older than this change.

- **Revise** (Recommended): the plan and tasks are updated and reviewed, and you decide again.
- **Keep**: the approvals stay, and Build follows the plan as it is.

When `autonomous == true`, take Revise and say so in one line.

### 1.6 Feedback and the owner's words

`.aod/revision-context.md` is one file for the whole repo. It counts only when its `artifact` is plan.md or tasks.md in a path with `/{NNN}-`. Leave any other alone: one that names spec.md waits for `/aod.define`.

| Path | Feedback |
|---|---|
| P3 | The revision context, and the open findings: for each `CHANGES_REQUESTED`, `BLOCKED` or `BLOCKED_OVERRIDDEN` sign-off in the two files, its note and its results file when present |
| P5, P6 | The same, without `BLOCKED_OVERRIDDEN` |
| Others | None |

The results file is `.aod/results/{agent}-{NNN}-plan.md`. For a sign-off without `rounds` in tasks.md it is `.aod/results/{agent}-{NNN}-tasks.md`.

**The owner's words** are never dropped without a message:

- **They alter what the feature delivers**, in any part and on any path: apply none of them, write nothing, and end the run with this message. The same goes for the answer to the question below and for a request in 6.3.
  ```
  This changes what the feature delivers: {the part of the request}. The PRD and spec have to change first, so nothing in your request was applied.
  Next: /aod.define #{number} --revision   (tell it what you want; your request is not passed on)
  Then: /aod.plan #{number}
  {when other parts could be done here: Only the approach or tasks: {those parts}. You can ask for them with /aod.plan #{number} --revision.}
  ```
- **P3 to P6, and Revise on P7**: they go to the skill with the feedback.
- **P8**: they are a request for changes, as in 6.3. The path is Revise.
- **P9, and Keep on P7**: the plan stays as it is. Print `Your request was not applied, because {this plan is already accepted | you kept the plan as it is}. To change the plan: /aod.plan #{number} --revision {the owner's words}`, and go on.

On P3 with no feedback and no owner's words: when the PRD or spec.md has changed, name the file and go on. Otherwise ask the owner what to change, and take the answer as the owner's words. When `autonomous == true`, stop: `Nothing to revise for #{number}: no review has open findings, and you did not say what to change. Run /aod.plan #{number} --revision {what to change}.` When the revision context belongs to another feature, add: `The feedback in .aod/revision-context.md is for {artifact}.`

## Step 2: Open the branch and draft

Invoke the `aod-plan` skill with the Skill tool and pass:

```
Path: {path for the skill}
Issue: #{number}
Specs directory: specs/{dir}
PRD: {path | none}
Changed since the plan: {PRD | spec.md | both | nothing}
Fingerprints: {prd: {value | none}, spec: {value}}
Feedback: {text | none}
Owner's words: {text | none}
Autonomous: {true | false}
Orchestrated: {true | false}
```

When the skill stops, end the run with its message. When it returns spec findings, take the "Spec finding" end in 4.6. After Keep and Branch only, go to Step 6. After any other path, go to Step 3.

## Step 3: PLAN-Exit Gate: `/aod.analyze`

Runs before the first review round and again after every revision, before the next round. Skip it only when no plan file has changed in this run and the path is not Tasks only or Resume.

Print `Checking the plan files against each other before the review. This run fixes what the check finds.` Then invoke `aod.analyze` with the Skill tool and `--gate`. Its report does not end this run: go on in the same turn with the result. The result is its last line, `ANALYZE_STATUS: <clean|non-clean> (CRITICAL=<n> HIGH=<n> MEDIUM=<n> LOW=<n>)`. It is clean only when the line is there, says `clean`, and counts no CRITICAL and no HIGH. When 1.3 found no PRD, leave out a finding that says only this: the result is then clean when no other CRITICAL or HIGH finding is left.

- **Clean**: remove `analyze_gate_override` from the frontmatter of tasks.md if it is there, and go on. Fix MEDIUM and LOW findings that are small, on Tasks only within the limit of Step 4, and leave the others to the reviewers.
- **Not clean**: fix the CRITICAL and HIGH findings by the rules of the skill's Step 5 and run the check again, at most three times for each review round. Do not try to fix a finding that only a change to the PRD or spec.md can settle.

The check must not hard-block and must not pass on its own: a person decides. If findings remain, show them with their counts and use AskUserQuestion:

- **Fix**: the owner says how. Make the change and run the check again. When it changes what the feature delivers, do not make it: take the "Spec finding" end in 4.6, with the finding and the owner's words.
- **Proceed** (`Go on to the review with these findings open. They are shown again before you accept.`): write `analyze_gate_override: true` as a top-level key in the frontmatter of tasks.md. The findings are open concerns in Step 6.
- **Stop**: the "Stopped" end in 4.6. When only a change to the PRD or spec.md can settle one of the findings, take the "Spec finding" end instead, with those findings.

When `autonomous == true`, take Stop.

## Step 4: Review loop

A loop is one or more rounds, and it ends in one of the ways in 4.6. At its start, clear the cached verdicts:

```bash
if [ -f .aod/run-state.json ]; then bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_clear_governance_cache plan && aod_state_clear_governance_cache tasks'; fi
```

**What is reviewed**: both plan files, on every path except Tasks only without a changed scope. There it is tasks.md, judged against plan.md. On this path, any change to plan.md or a design file, by a block or an edit, widens the review: first withdraw plan.md's approval (the skill's Step 2). The next round then has all three roles and covers both files, and 4.5 decides after that. Widen only for a finding behind `CHANGES_REQUESTED` or `BLOCKED`, or a CRITICAL or HIGH finding of Step 3. Anything else that needs such a change is not made and becomes an open concern.

### 4.1 Run a round

Before every round, the first one included, delete the revision files of earlier rounds and runs. A block replaces a whole file, so an old one would undo later edits:

```bash
mkdir -p .aod/results && rm -f .aod/results/product-manager-{NNN}-plan.revision.md .aod/results/architect-{NNN}-plan.revision.md .aod/results/team-lead-{NNN}-plan.revision.md
```

The first round of a loop has product-manager, architect and team-lead, once each. 4.5 says who joins a later one. Launch the reviewers of a round in one message, each with this prompt:

```
Review the plan of {feature} (issue #{number}): {plan.md and tasks.md together, as one scope | tasks.md, against the approved plan.md. If only a change to plan.md can settle a finding, say so}.

Plan: {path}   Tasks: {path}   Spec: {path}   PRD: {path | none}
Assignments and estimate: {paths | none yet}
Research and design files: {the paths that exist}
{when this run had feedback or the PRD or spec.md has changed, and on every later round: the earlier findings of this reviewer, or the owner's request in the owner's words; what changed since and what did not; and every `Owner decision:` line, which settles that point unless it misstates the existing system. Add: "In your summary, state each earlier concern that still stands in full: the summary replaces the earlier note."}

{checklist}

If a requirement in spec.md cannot be built, is scoped wrongly, or is wrong about the existing system, list it under "## Spec findings" as "- spec: FR-NNN: reason" and return CHANGES_REQUESTED. Never propose text for spec.md or the PRD.
To have a command run, add a "## REPRO REQUEST" section to your review instead of running it: up to 10 entries "- cmd: `<command>`", "  expect: <result>".

Write only the files named here, and do not read another reviewer's results. Write your full review to .aod/results/{agent}-{NNN}-plan.md, then return:
STATUS: [APPROVED | APPROVED_WITH_CONCERNS | CHANGES_REQUESTED | BLOCKED]
<summary, up to 13 lines, suitable for the sign-off notes field>
DETAILS: .aod/results/{agent}-{NNN}-plan.md
```

`{checklist}` for the product-manager:

> Check that every requirement and story of spec.md has a place in plan.md and a task, and that nothing is added. List each change you want with its text. Do not write revision blocks.

For the architect, the author of plan.md:

> Check the approach, security and scale included, the claims about the existing system (against the code and the architecture docs), and the order and dependencies of the tasks. When tasks.md has a `**Checkpoint after**:` line, check that the core is finished there and no part of it is built on unreviewed work without need. With CHANGES_REQUESTED or BLOCKED, also write your changes to plan.md, research.md, data-model.md, quickstart.md and contracts/ to .aod/results/architect-{NNN}-plan.revision.md. In research.md change only the section "## Plan research". List changes to tasks.md in your review. {block format}

For the team-lead, the author of tasks.md:

> Check the size of the tasks, the agents, the parallel work, the estimate, and delivery work (.aod/templates/rubrics/teamlead-review.md, section 5). When tasks.md has a `**Checkpoint after**:` line, check that the checkpoint wave is right. Before you decide on a verdict, read .claude/skills/aod-plan/references/team-lead-files.md and write {specs directory}/agent-assignments.md and {specs directory}/feasibility-check.md to .aod/results/team-lead-{NNN}-plan.revision.md, whatever the verdict. They are for tasks.md as your verdict leaves it: with your own changes when you ask for changes. With CHANGES_REQUESTED or BLOCKED, add a block with the changed tasks.md, in which every finished task (`[X]`) keeps its ID, check mark and text, and list these changes in your review as well. With an approval, write no block for tasks.md: the whole file would be refused. When you want a reviewer on a task without `[RO]`, either ask for changes, or approve and ask for the tag in your summary ("[RO] for T012"). Give the task its reviewer in the matrix either way. {block format}

`{block format}`:

```
The revision file starts with the line <!-- aod:revision v1 -->. Then one block per file, with its path from the repository root and an end code of 4 to 16 letters and digits, a different one for each block:
<!-- aod:target path="specs/{dir}/{file}" end="REV01" -->
{the whole file, with no line such as "..." or "rest unchanged"}
<!-- aod:end REV01 -->
Keep the frontmatter of plan.md and tasks.md as it is on disk.
```

**Reading a return.** The verdict is the `STATUS:` line. When there is none, ask once with `SendMessage`; without an answer it counts as `BLOCKED`. The team-lead's return also needs its revision file with both of its files. When it is missing, ask once with `SendMessage`. Without it, an approval of the team-lead counts as `CHANGES_REQUESTED`. The sign-off note is the summary lines joined with spaces, quotes escaped, in the wording Step 5 sets. Read the results file for findings.

**Commands for a reviewer.** When a results file has a `## REPRO REQUEST` section, read "REPRO REQUEST" under Review spawn rules in `.claude/commands/aod.build.md` and follow it, here for all three roles. No test command is detected at Plan, so only what `repro-run.sh` accepts without `--confirmed` runs without the owner's confirmation. The verdict that counts is the one after the request is settled.

### 4.2 Apply a revision file

The author of plan.md is the architect, and the author of tasks.md is the team-lead. They propose, and the main session applies: a reviewer never edits a plan file.

| File | Allow flags |
|---|---|
| `team-lead-{NNN}-plan.revision.md` | `--allow "specs/{NNN}-*/tasks.md" --allow "specs/{NNN}-*/agent-assignments.md" --allow "specs/{NNN}-*/feasibility-check.md"` |
| `architect-{NNN}-plan.revision.md` | `--allow "specs/{NNN}-*/plan.md" --allow "specs/{NNN}-*/research.md" --allow "specs/{NNN}-*/data-model.md" --allow "specs/{NNN}-*/quickstart.md" --allow "specs/{NNN}-*/contracts/**"` |

The team-lead's file always holds the assignments and the team-lead's estimate for the feature, targeting `specs/{NNN}-*/feasibility-check.md`.

1. When a block for plan.md or tasks.md has other frontmatter than the file on disk, first put the file's current frontmatter into the block. Then run `bash .aod/scripts/bash/apply-revision.sh --dry-run <allow flags> <revision-file>` and show the diffs. Have the author correct its file once with `SendMessage` when the dry run fails, when the diff of research.md touches text outside `## Plan research`, or when the diff of tasks.md changes or removes a finished task (`[X]`).
2. On a warning, ask the owner whether each cut is intended. If so, add `shrink="ok"` to the target line of that block. If not, the file is not applied, and the message says: `The plan is reviewed again in the next run. If a reviewer proposes the cut again, you are asked.` When `autonomous == true`, do not add it: the file is not applied, and the message starts with `An autonomous run does not confirm a cut. Run /aod.plan #{number} without --autonomous.`
3. `bash .aod/scripts/bash/apply-revision.sh --yes <allow flags> <revision-file>`. With any non-zero exit the file is not applied. Exit 4 means that part of it was written: name those files in the message.
4. The frontmatter of plan.md and tasks.md stays as it was before the block, a withdrawn approval included. Check it, and put it back if the block changed it.

A file that is not applied ends the loop, stopped (4.6).

**A message to an author** gives the error or the check's output, and says: read tasks.md again; write the whole revision file again, with {the blocks}; leave your review file as it is; return the same three parts. In 4.4 the blocks are agent-assignments.md and feasibility-check.md, never tasks.md.

### 4.3 After each round

Take the first case that fits:

1. **Spec finding**: a results file of this round has a line that matches `^- spec:`. Apply nothing, and end the loop (4.6). This comes before every other verdict, `BLOCKED` included. When that reviewer returned an approval, its verdict becomes `CHANGES_REQUESTED`.
2. Otherwise **the round's verdict** is the most severe one returned: `BLOCKED`, then `CHANGES_REQUESTED`, then `APPROVED_WITH_CONCERNS`, then `APPROVED`.
   - **An approval**: 4.4, then the loop ends approved.
   - **`CHANGES_REQUESTED`**: show one line for each role that asked for changes. When this makes 3 consecutive CHANGES_REQUESTED rounds in this run, the loop ends at the cap. A `BLOCKED` round does not count toward the cap and does not restart the count; an approved round restarts it. Otherwise revise (below).
   - **`BLOCKED`**: below.

**Revise**, in this order, because a block replaces a whole file:

1. Apply the revision files written in this round, the team-lead's first, then the architect's (4.2). A role that wrote none is skipped. Leave out the file and the requests of an overridden role.
2. As targeted edits: what the product-manager asked for, what the others asked for that is in no block, and an `[RO]` tag that the team-lead asked for with an approval.
3. Make plan.md and tasks.md agree, and run the checks of the skill's Step 5. A check that still fails ends the loop stopped, or with the "Spec finding" end when only the PRD or spec.md can settle it (4.6). Never make a change that undoes the owner's request or an `Owner decision:` line: it becomes an open concern.
4. Step 3, then the next round (4.5).

**`BLOCKED`**: when `autonomous == true`, override nothing: the loop ends blocked. Otherwise show every blocker and what the other roles asked for, in one question (AskUserQuestion):

- **Resolve** (`Say how to fix it. The plan is revised and reviewed again.`): agree the changes with the owner. Revise as above, with the agreed changes made in item 2, after the blocks of this round. When the answer changes what the feature delivers, treat it as a spec finding (case 1), with the owner's words in the revision context.
- **Override**: the owner names the roles and gives a justification of at least 20 characters for each. Say in the option: `/aod.deliver refuses to close a feature with an override. Clear it before then with /aod.plan #{number} --revision.` The verdict of each named role becomes `BLOCKED_OVERRIDDEN` and stands until that role joins another round. Then:
  - a role is still `BLOCKED`: the loop ends blocked
  - a role is still at `CHANGES_REQUESTED`: revise as above
  - neither: 4.4, then the loop ends approved
- **Abort** (`End here. The files are kept and the plan is not approved.`): the loop ends blocked.

### 4.4 Before the loop ends approved

1. When the team-lead is overridden, first have it write both of its files for tasks.md as it stands, with no block for tasks.md (`SendMessage`).
2. Make the small edits that a reviewer asked for in its approval, but only those that no other reviewer's checklist covers, and none in plan.md or a design file on Tasks only. Any other is not made and becomes an open concern. In tasks.md, the only change allowed here is an `[RO]` tag that the team-lead asked for.
3. When the team-lead wrote its files in this round or in item 1, apply them (4.2) without the flag for tasks.md. Otherwise they are applied already. A file that is not applied ends the loop stopped.
4. Run `bash .aod/scripts/bash/ro-classify.sh --check specs/{dir}/tasks.md specs/{dir}/agent-assignments.md`. Exit 0 is good. Exit 1 names the tasks to correct. Exit 2 or 3 is a fault of the call or the script: report it, and the loop ends stopped.
5. Compare the task IDs in the matrix with tasks.md, and the agent names with the roster in `.claude/agents/_README.md`. The script does not notice every difference. Check the checkpoint lines too: a `**Checkpoint wave**:` line in the assignments has a `**Checkpoint after**:` line in tasks.md, names the same task, and its number is that task's wave. A line in tasks.md has one in the assignments, unless its task is in wave 1 or 2.
6. Check that `feasibility-check.md` exists with `floor_days ≤ planning_days ≤ ceiling_days`.

What fails in items 4 to 6 goes back to the team-lead with `SendMessage`, to correct its own file or to ask for an `[RO]` tag. Apply the file and check again. When two corrections did not help, the loop ends stopped.

### 4.5 Who joins the next round

Each reviewer that asked for changes or blocked, unless it is overridden, and each reviewer whose checklist covers a part that changed since it last read the files, changes from Step 3 included. In doubt, include it.

| Changed | Joins |
|---|---|
| a task added, removed or given other work | all three |
| a requirement or story mapped differently; something cut or added in plan.md | product-manager, architect |
| approach, design files, a claim about the existing system | architect |
| task order, or a dependency between tasks | architect, team-lead |
| task size, agent, wave, `[P]` or `[RO]` | team-lead |
| the checkpoint line | all three |

### 4.6 How the loop ends

Every end goes through Step 5, which records the verdicts. When the skill or Step 3 ends the run before the first round of the loop, there are none: skip Step 5, leave the sign-offs as they are, and do what the table says for that end.

| End | After Step 5 |
|---|---|
| Approved, or approved with an override | Step 6 |
| Cap | The plan files stay **In Review**; never auto-Approve them. Print the cap message |
| Blocked: aborted, halted or not overridden | Print the blocked message |
| Spec finding | When plan.md has no `planned_from` and is not the empty template, first write the values of 1.4 into it, above `triad:`, and change nothing else: the next run then sees the changed spec. Write the revision context, then print the spec message |
| Stopped before 4.4: before the first round, or after a round that asked for changes or blocked | Print the "Stopped" message |
| Stopped in 4.4, also after an override | The team-lead's sign-off is recorded as `CHANGES_REQUESTED`, with the reason in its note, because no plan is approved without valid assignments. Print the "Stopped" message |

```
Review did not converge after three rounds. The plan is not approved.
Open findings:
- {finding, reviewer, results file}
To try again: /aod.plan #{number}
To settle a finding yourself, add a line to plan.md that starts with "Owner decision:", then run the same command.
```

```
Blocked by the {role}: {blocker, in one sentence}. {one such sentence for each role that is still blocking} The plan is not approved.
Change plan.md or tasks.md to remove it, then run /aod.plan #{number}.
{in an autonomous run: To decide yourself, run it without --autonomous.}
```

```
Stopped before approval: {what}. {Fix it in {file}, or run | after a cut that was not confirmed: Run} /aod.plan #{number} to go on from here.
```

```
SPEC FINDINGS: the plan is not approved
The spec itself has to change; the plan cannot fix this. /aod.define starts from these findings.
{role | "You" for the owner's words | "Found while planning" for the skill or Step 3}: {finding}
{for each role that blocked: {role} also blocked the plan: {blocker}}
{when reviewers had other findings: Other findings are kept for the next plan run: {results files}}
Next: /aod.define #{number} --revision
Then: /aod.plan #{number}
```

The revision context for a spec finding, `.aod/revision-context.md`. It holds the spec findings only. `/aod.define` ignores the file when `artifact` is not the full path:

```markdown
---
reviewer: {each role with a spec finding, or whose blocker the owner's words settle, separated by commas; "planning" when the skill or Step 3 found it}
attempt: 1
artifact: specs/{dir}/spec.md
stage: define
substage: null
---

## Reviewer Feedback

{the spec findings, each with its role, "owner" or "planning"}
```

## Step 5: Record

Runs each time a loop ends, for every kind of end, and writes the result of the loop once.

### 5.1 `rounds`

`rounds` = A + B + C. The same value goes into every sign-off written now. A and B come from the start values of 1.3 and stay the same for the whole run, also after this step has written new sign-offs.

- **A**: the highest `rounds` found at the start, 0 without the field.
- **B**: 1 when a sign-off found at the start, with a `rounds` field, was `CHANGES_REQUESTED`, `BLOCKED` or `BLOCKED_OVERRIDDEN`, or was withdrawn (`status: null`) with a note that begins `Round {n}: BLOCKED_OVERRIDDEN`. Else 0.
- **C**: the rounds of this run, before its last one, that returned `CHANGES_REQUESTED` or `BLOCKED`. It counts every loop of the run, an overridden `BLOCKED` included, and never starts again. The count for the cap in 4.3 is a different one.

**Which files count for A and B** is decided now: only tasks.md when no round of this run has covered plan.md, otherwise both.

### 5.2 Verdicts and notes

Each role has its last verdict and summary of this run, also when it did not join the last round. `rounds` and the number in the note are those of the review, not of the role. The first round of every loop has all three roles, so there is always a verdict for each.

Every note is one line in double quotes, with quotes and backslashes escaped: `Round {rounds+1}: {STATUS}. {summary}`. Some verdicts change on the way:

| Case | `status` | `{summary}` |
|---|---|---|
| overridden in 4.3 | `BLOCKED_OVERRIDDEN` | `User override: {justification}. Objection: {the role's summary}` |
| an approval with a spec finding (4.3) | `CHANGES_REQUESTED` | `Spec finding: {finding}. {the role's summary}` |
| team-lead, stopped in 4.4, also when it was overridden | `CHANGES_REQUESTED` | `The assignments or the estimate are not valid: {reason}. {after an override: User override: {justification}.} {the role's summary}` |
| team-lead, an approval without its files (4.1) | `CHANGES_REQUESTED` | `The assignments and the estimate are missing. {the role's summary}` |

Scripts read the notes, so reword two things in the summary, the justification and the objection:

- `round <number>` and `rounds <number>-<number>`, in any case and with any dash: write "pass 4", "passes 1 to 2".
- `status:` with the colon: write "status".

### 5.3 Write the files

Write to every file that a round of this run has covered: first plan.md, then tasks.md, with the same three sign-offs in both. When only tasks.md was reviewed, plan.md gets no sign-offs and no `planned_from`. In both cases remove `owner_acceptance` from plan.md if it is still there: the owner has not accepted this text. In the frontmatter of the files you write, set `planned_from` to the values of 1.4, replace the sign-offs, and keep every other key, `analyze_gate_override` included. Use this form, with exactly two spaces for each level, and never put a sign-off on one line. The scripts that close the feature read it line by line:

```yaml
---
planned_from: {prd: f2d1a9f9e7ce, spec: aeffc05fa006}   # from 1.4; "prd: none" without a PRD
triad:
  pm_signoff:
    agent: product-manager
    date: 2026-12-23
    status: APPROVED
    rounds: 1
    notes: "Round 2: APPROVED. Every story has a task. No scope added."
  architect_signoff:
    agent: architect
    date: 2026-12-23
    status: APPROVED_WITH_CONCERNS
    rounds: 1
    notes: "Round 2: APPROVED_WITH_CONCERNS. The approach fits. Concern: the import has no size limit."
  techlead_signoff:
    agent: team-lead
    date: 2026-12-23
    status: APPROVED
    rounds: 1
    notes: "Round 2: APPROVED. The estimate holds. The parser tasks are the \"critical path\"."
---
```

When a run ends before the first round of a loop (4.6), this step does not run. A withdrawn sign-off then keeps `status: null` and the `rounds` and note it had, and the next run counts from those.

### 5.4 After an approval

Only when the loop ended approved, with or without an override:

1. **System design**: copy the sections `## Components`, `## Data Flow` and `## Tech Stack` that plan.md has, diagrams included and word for word, to the end of `docs/architecture/01_system_design/README.md`, under `### Feature {NNN}: {the directory name without the number}`. Create the file and its directory when they are missing. Do nothing when plan.md has none of the three, or when that heading is there already. A failure is reported and does not stop the run.
2. **Revision context**: delete `.aod/revision-context.md` when this run used it as feedback (1.6). After any other end it stays for the next run.

## Step 6: Summary and owner acceptance

The plan is approved. The owner now decides whether to build it.

### 6.1 Assignments and estimate

When a review of this run approved the plan, both files are in order: go on. After Keep and Branch only, run the checks of 4.4, items 4 to 6. On P8, also do 5.4 item 1: an override in `/aod.run` or an interrupted run may have skipped it.

The team-lead writes agent-assignments.md and feasibility-check.md now only when

- one of them is missing or a check fails, or
- a sign-off is `BLOCKED_OVERRIDDEN` and plan.md has no `owner_acceptance`.

In these two cases, run the delete command of 4.1, then launch the team-lead with this prompt:

```
Write the assignments and the estimate for {feature} (issue #{number}), for tasks.md as it stands. It is approved: do not change it. A task without [RO] goes to an agent that is not a reviewer.

Plan: {path}   Tasks: {path}   Spec: {path}
Assignments and estimate: {paths | none yet}
Read .claude/skills/aod-plan/references/team-lead-files.md, then write {specs directory}/agent-assignments.md and {specs directory}/feasibility-check.md to .aod/results/team-lead-{NNN}-plan.revision.md. {block format}

Write only the files named here. Write what you noticed to .aod/results/team-lead-{NNN}-assignments.md, then return:
{the return lines of 4.1, with DETAILS: .aod/results/team-lead-{NNN}-assignments.md}
STATUS says whether the tasks can be done with these assignments and this estimate. It is not a sign-off.
```

Apply the file (4.2) without the flag for tasks.md, and check it, with up to two corrections as in 4.4, without the `[RO]` tag. This is not a review round: write no sign-off, and show a verdict other than an approval as an open concern. After a cut the owner refused, the message below also says `The team-lead writes these files again in the next run. If it proposes the cut again, you are asked.`, instead of the sentence of 4.2 about a new review. In an autonomous run it starts as 4.2 says. When a file is not applied or still fails, leave the sign-offs as they are and stop:

```
Stopped: {what is missing or wrong in the assignments or the estimate}.
Fix it in {file}, or run /aod.plan #{number} to have the team-lead write it again.
```

**Already accepted** (P9, and Keep on P7 when plan.md has `owner_acceptance`): go to 6.4.

### 6.2 Summary

Write for someone who has not followed the run: plain words, no path labels, no field names, no status codes, at most one screen. Read the reviewers' results files when a note is too short to explain a concern.

```
{Feature}: the plan is ready (issue #{number})

What gets built: {two or three lines}
How: {the main technical choices, one line each}
Hard to reverse: {those choices that are; leave out when there are none}
Work: {n} tasks{, {k} of them done,} in {m} waves (groups of tasks that run one after another)
{only when the assignments have a checkpoint line: Architect checkpoint: after wave {n}, because {reason}}
Estimate: {planning} calendar days from {now | when the branch is older: the start of the branch} to delivery, between {floor} and {ceiling}
Changed in this run: {one line per change; leave out when both files are new or nothing changed}
Reviews:
- Product manager: {Approved | Approved with concerns | Did not approve; overridden by you: "{justification}"}
- Architect: {the same}
- Team-lead: {the same}
{after an override: This feature cannot be closed while the override stands. To clear it: /aod.plan #{number} --revision}
Open concerns (accepting the plan accepts these{when the owner is asked: ; to have one settled first, choose Request changes}):
- {concern, and who raised it} {or "None"}
After Build (no command does this or reminds you of it): {the notes under that heading in tasks.md, without any that name the work of a command; leave out when there are none}
Files: {plan.md} · {tasks.md} · {agent-assignments.md} · {feasibility-check.md}
```

**Reviews**: when plan.md and tasks.md hold different verdicts for a role, show the more severe one, and take the concerns from both files.

**Open concerns** are:

- what a reviewer raised with an approval, and what an overridden reviewer objected to (from its note, else from its results file)
- requested changes that were not made (4.3, 4.4), and feedback the skill could not work in
- the findings the owner accepted with Proceed in Step 3. When only `analyze_gate_override` is left of them from an earlier run, say that the consistency check of the files had open findings

**Changed in this run**: after a request from the owner, start with what they asked for and whether it is in. When a sign-off was already withdrawn at the start of the run (1.3), start with: `May include changes from an earlier run that stopped before its review. Check that what you asked for is in.`

### 6.3 Decision

Read the tier in `.aod/memory/constitution.md`, under `## Governance Tiers`: `governance:` → `tier:`, one of `light`, `standard` and `full`. When the file or a valid value is missing, it is `standard`.

**If `autonomous == true` or the tier is `light`**: do not ask. Record `auto-accepted`, and end the summary with the reason that applies, the first one when both do:

- `Accepted automatically, because this is an autonomous run.`
- `Accepted automatically, because this project uses the Light tier, which has no acceptance step.`

**Otherwise** ask with AskUserQuestion: "Is this the plan to build?"

- **Accept**: Your acceptance is recorded, and building is the next step.
- **Request changes**: Say what to change in the approach or the tasks. The plan is revised and reviewed again, and you decide again. Until then it is not approved.
- **Stop**: Keep the files and decide later. Nothing is recorded.

On **Accept**, print `Accepted.` and record `accepted`.

On **Request changes**, ask what to change, unless the owner has already said it.

- When it alters what the feature delivers, end the run as 1.6 says. Record nothing.
- Otherwise go back to Step 2 with the path Revise and the request as the owner's words, and through Steps 3 to 5 to a new summary. The path is Revise from here on, so both files are reviewed, by all three roles, in a new loop. The request itself is not a review round.

On **Stop**, write nothing and end the run:

```
Stopped. The files are saved, and the plan is not accepted yet.
To decide later: /aod.plan #{number}
```

**Record**: add the decision to the frontmatter of plan.md as a top-level key above `triad:`, on one line. Change nothing else, and do not write it to tasks.md:

```yaml
owner_acceptance: {decision: {accepted | auto-accepted}, date: {YYYY-MM-DD}}
```

### 6.4 Close

When the plan was accepted before this run, print this first, and leave the recorded acceptance as it is:

```
{Feature} (issue #{number}) is already planned. {Accepted by you | Accepted automatically} on {date}.
{when the team-lead wrote its files in 6.1: The assignments and the estimate were missing or out of date and have been written again.}
{after Keep: The plan stays as it is. {file} changed after it was approved, and you will not be asked about this text again.}
Plan: {path}
Tasks: {path}
```

Then, and after Accept and an automatic acceptance, end with these lines, exactly as written and with nothing after them:

```
To change the plan: /aod.plan #{number} --revision
Next: /aod.build
```
