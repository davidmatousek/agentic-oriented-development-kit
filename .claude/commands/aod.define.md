---
description: Define a feature in one pass - PRD and spec.md, one review round, one owner acceptance
---

## User Input

```text
$ARGUMENTS
```

Consider user input before proceeding (if not empty).

## Overview

Produces the PRD and spec.md of one feature together ("the pair"), has them reviewed once, and asks the owner to accept once. The `aod-define` skill does the research and drafting. This command does the routing, review, sign-offs and acceptance.

```
/aod.define <topic> #NNN [--autonomous] [--full]
/aod.define #NNN [--autonomous]
/aod.define #NNN --revision [--autonomous]
```

## Reviewer Contract (applies to every agent spawn)

Reviewers write only under `.aod/results/`; the main session writes every other file. Before the first spawn, run `mkdir -p .aod/results`.

- **Prompt tail**: each review prompt ends with the return block shown in Step 6.
- **Parsing**: `STATUS` comes from the `STATUS:` line. Sign-off `notes:` are the summary lines joined with spaces, quotes escaped, in the wording Step 7 sets. Read the `DETAILS` file when more is needed.
- **Revision blocks**: file content that a reviewer proposes comes back in `.aod/results/{agent}-{NNN}-define[-{stage}].revision.md`, with one `aod:target` block per file that holds the whole new file (header format in `apply-revision.sh`). The step that applies the file names its allow flags. The main session applies it:
  1. `bash .aod/scripts/bash/apply-revision.sh --dry-run <allow flags> <revision-file>`, then display the diffs.
  2. `--yes` refuses a file that has warnings. Interactive runs: ask the user whether each cut is intended. If so, add `shrink="ok"` to the target line of that block; if not, stop. `autonomous == true`: do not add it; step 3 refuses the file and the run stops.
  3. `bash .aod/scripts/bash/apply-revision.sh --yes <allow flags> <revision-file>`. Any non-zero exit: stop with the "Stopped before review" message (Step 4); do not continue with partial artifacts.
- **REPRO REQUEST**: this command does not honor it. If a results file contains `## REPRO REQUEST`, run nothing and reply "REPRO REQUEST not honored in /aod.define" when continuing the reviewer.

## Step 0: Parse flags

For each flag that `$ARGUMENTS` contains, set its value and strip the flag and the surrounding whitespace from `$ARGUMENTS`. A flag that is absent is `false`.

| Flag | Sets | Effect |
|---|---|---|
| `--autonomous` | `autonomous = true` | Ask nothing; take the default each step names |
| `--revision` | `revision_mode = true` | Revise the pair from reviewer feedback, or from what the owner asks for |
| `--full` | `full_template = true` | Use the full PRD template |

## Step 1: Resolve the issue and choose the path

### 1.1 Issue number

Take the number from the first source that gives one:

1. `#NNN` in `$ARGUMENTS`. With more than one, the first is the issue number.
2. `$ARGUMENTS` that is only a number. A number inside a longer topic ("oauth 2 support") is part of the topic.
3. The `{NNN}-` prefix of the current branch (`git branch --show-current`).
4. A search for the topic, then for an `[IDEA-NNN]` or `[RETRO-NNN]` tag when the topic has one:
   ```bash
   AOD_FIND='{topic or [TAG]}' bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_find_issue "$AOD_FIND"'
   ```
   No output means that no issue was found, whatever the exit code is. The search returns any open issue whose title contains the text: read what it found (`gh issue view {number} --json title,body`), and use it only when it describes the same feature. Otherwise treat it as no issue found. Quote the topic for the shell, here and in the title and body below: put it in single quotes, and write a single quote inside it as `'\''`.

What is left of `$ARGUMENTS` after the issue number is the topic. With no number from sources 1 to 3 and no topic, stop: `Usage: /aod.define <topic> #NNN, or /aod.define #NNN`.

**Conflict**: when the arguments and the branch prefix give different numbers, stop: `The arguments name #{number}, but the current branch is {branch}. Switch branches, or run /aod.define with the branch's own number.`

From here on, `{number}` is the issue number without leading zeros and `{NNN}` is the same number padded to three digits. Before you go on, write this line to the user in your reply (a thought or a tool result does not reach them):

`Issue: #{number} (from {the arguments | branch {branch} | a search for "{topic or tag}" | your answer | a new issue})`

**Branch number with an unrelated topic**: when the number came from the branch and the given topic matches neither the issue title nor the existing specs directory or PRD filename, ask with AskUserQuestion whether to go on with #{number} or stop. If `autonomous == true`, go on.

**Searched issue that already has files**: when the number came from a search and that issue already has a PRD or a specs directory, ask the same question. If `autonomous == true`, stop and ask for `#NNN`.

**No issue found** (a PRD needs a backing issue). When `gh` is unavailable, ask the user for the number; without one, or when `autonomous == true`, stop with "The `gh` CLI is not available. Please create a GitHub Issue manually and re-run `/aod.define <topic> #NNN`." Otherwise:

1. **If `autonomous == true`**: Auto-select `"Auto-create Issue"`. Display: `"Auto-selected: Auto-create Issue (autonomous mode)"`.
2. When interactive, use AskUserQuestion:
   - **Auto-create Issue** (Recommended)
   - **Provide Issue number**: the user enters a number. Validate it with `gh issue view {number}`.
   - **Abort**: stop with "PRD creation requires a backing GitHub Issue. Create one at your repo's Issues page and re-run /aod.define."
3. For auto-create:
   - Choose a short title that names the feature in at most 80 characters, and search for it as in source 4, because the script overwrites the text of an open issue whose title contains it. When the search finds an issue for the same feature, ask whether to use it or to choose another title; if `autonomous == true`, use it. When it finds an issue for something else, choose a more specific title. Search again for every new title.
   - When it finds none, run `bash .aod/scripts/bash/create-issue.sh --title '{short title}' --body '{topic as the owner typed it}' --stage define`. It prints the new number.
   - The script also exits 0 when it fails, but then it prints no number. In that case show its warning, stop, and say: `No issue was created. Fix the cause above, or create the issue on GitHub, then run /aod.define <topic> #NNN.`

### 1.2 State

List `specs/{NNN}-*/` and `docs/product/02_PRD/{NNN}-*.md`, and read the frontmatter of the PRD and spec.md. The PRD is the file that spec.md names in `prd_reference`. When there is no such file, it is the one PRD in the list. Keep the sign-offs as you read them here: Step 7 counts rounds from their values before this run writes anything.

- A sign-off is **approved** when its status is `APPROVED`, `APPROVED_WITH_CONCERNS` or `BLOCKED_OVERRIDDEN`.
- The **PRD** is approved when its `pm_signoff` is approved and so is its `architect_signoff`, if it has one. A `techlead_signoff` does not count.
- The **pair** is approved when the PRD is approved and spec.md's `pm_signoff` is approved.

Take the first row that matches. S0 and S2 stop here. For the others, read 1.3 and 1.4, then go to the step the row names.

| # | Condition | Path |
|---|---|---|
| S0 | More than one `specs/{NNN}-*/`, or more than one PRD and no spec.md that names one of them | Stop with the S0 message |
| S1 | `revision_mode`, and the PRD and spec.md both exist | Revision: Step 4 |
| S2 | No PRD, spec.md exists | Stop with the S2 message. Write nothing |
| S3 | No PRD, no spec.md | Full Define: Step 2 |
| S4 | PRD approved, no spec.md | Spec only: Step 4 |
| S5 | PRD not approved, no spec.md | Resume: Step 4 |
| S6 | spec.md exists, and it or the PRD is not approved | Review the pair as it stands: Step 4 |
| S7 | Pair approved, no `owner_acceptance` in spec.md | Acceptance only: Step 8 |
| S8 | Pair approved, `owner_acceptance` present | Done: Step 9 |

S0 message:

```
#{number} has more than one {specs directory | PRD}:
- {path}
Keep one, rename or remove the others, then run /aod.define #{number}.
```

S2 message:

```
{spec path} has no PRD, so Define cannot tell what it was approved against. Nothing was changed.
Put the PRD back in docs/product/02_PRD/, or move the spec file away to start over.
Then run /aod.define #{number}.
```

**Revision context.** `.aod/revision-context.md` holds reviewer feedback and is one file for the whole repo. It belongs to this feature only when its `artifact` path contains `/{NNN}-`. In `revision_mode`, when the row does not stop, check the file first. When it is missing or belongs to another feature, leave it alone and:

- `autonomous == true`: stop, and name the missing file or the artifact it names.
- Interactive, and a `pm_signoff` or `architect_signoff` is `CHANGES_REQUESTED` or `BLOCKED`: print `Working from the reviewer's open findings for #{number}. You can ask for other changes at the end.` and go on with that recorded feedback (Step 4).
- Interactive otherwise: print `No reviewer feedback is waiting for #{number}.`, ask the owner what to change, and use the answer as the feedback, as after Request changes.

### 1.3 Topic

Write the topic in kebab-case, at most 50 characters: when the owner typed a longer description, name the feature in a few words and treat the rest as input for the research and drafts. When none was given, take it from the existing specs directory name, else the PRD filename, else the issue title. If none of these can be read, ask for it, or stop when `autonomous == true`.

### 1.4 Tier

In `.aod/memory/constitution.md`, under `## Governance Tiers`, read `governance:` → `tier:`. Valid values are `light`, `standard` and `full`. When the file, the value or a valid value is missing, use `standard`.

## Step 2: Check the product vision (S3 only)

Look at `docs/product/01_Product_Vision/product-vision.md` and follow the matching case. Then go to Step 3.

### The file does not exist

1. **If `autonomous == true`**: Auto-select `"Skip"`. Display: `"Auto-selected: Skip vision workshop (autonomous mode)"`. Go to Step 3.
2. Otherwise, use AskUserQuestion:
   - **Quick Vision**: Answer 3 questions to create vision docs (recommended for new projects)
   - **Skip**: Proceed directly to PRD creation (for experienced users)
3. For Quick Vision, ask:
   - Q1: What problem are you solving and for whom? (1-2 sentences: the pain point and who experiences it)
   - Q2: What's your solution in one sentence? (How your product solves the problem differently)
   - Q3: What are the 2-3 core features? (Brief list of key capabilities)
4. Write `docs/product/01_Product_Vision/product-vision.md` from the answers: mission statement (Q1 and Q2), problem statement (Q1), solution overview (Q2), core capabilities table (Q3).

### It contains `[To be refined` markers

1. **If `autonomous == true`**: Skip vision refinement. Display: `"Auto-selected: Skip vision refinement (autonomous mode)"`. Go to Step 3.
2. Otherwise, show the current mission statement and ask each question with AskUserQuestion:

   | Question | Replaces |
   |---|---|
   | Q1: What change do you want to create in the world? (Refine or expand your mission, 1-2 sentences) | Mission Statement |
   | Q2: Where will {project_name} be in 3-5 years? (Your aspirational future state) | Vision Statement |
   | Q3: Who is the primary user and what problem do they face? (e.g., "CTOs who need to assess AI security posture") | Target Users |
   | Q4: What makes this different from alternatives? (Your unique value: why you, why now?) | Core Value Proposition |
   | Q5: How will you measure success? (1-2 key metrics, e.g., "Monthly active users", "Conversion rate") | Success Metrics |

3. Write the answers to `product-vision.md`, replacing every `[To be refined during /aod.define]` marker.

### It exists without markers

Scan the files in `docs/product/01_Product_Vision/` for unresolved placeholders: `{{PROJECT_NAME}}`, `{{CURRENT_DATE}}`, `{{TEMPLATE_VARIABLES}}`. When there are any, write this warning to the user in your reply, leave the files as they are, and go on:

```
Template placeholders detected in vision files:
  - {file_path}: {{PLACEHOLDER_NAME}}, {{PLACEHOLDER_NAME}}

These placeholders may propagate into PRDs. Consider resolving them
via /aod.stack scaffold or manual replacement before proceeding.
```

## Step 3: Duplicate topic and issue stage (S3 only)

**Duplicate topic.** When `docs/product/02_PRD/` has a PRD with the same topic that belongs to another issue:

1. **If `autonomous == true`**: Auto-select `"Create with suffix (v2)"`. Display: `"Auto-selected: Create new PRD (autonomous mode)"`.
2. Otherwise, use AskUserQuestion: View existing (show it, then ask again), Create with suffix (v2), Abort.

Create with suffix changes the topic to `{topic}-v2`.

**Issue stage.** Read the current label:

```bash
gh issue view {number} --json labels --jq '[.labels[].name | select(startswith("stage:"))][0] // ""'
```

Only when this exits 0 and prints nothing or `stage:discover`, move the issue and regenerate BACKLOG.md:

```bash
bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_update_stage {number} define' && bash .aod/scripts/bash/backlog-regenerate.sh
```

Otherwise leave the issue as it is. A failed read also prints nothing, and moving the issue then could set it back. Without `gh`, skip silently.

## Step 4: Research and draft

**Specs directory**: the existing `specs/{NNN}-*/`; else `specs/{current branch}` when the branch name starts with `{NNN}-`; else `specs/{NNN}-{topic}`. Stay on the current branch: `/aod.plan` opens the feature branch.

**Path name and files.** Until the run ends, change only the feature files that the path lists here, whichever step makes the change:

| Path | Name for the skill | Files it may change |
|---|---|---|
| S3 | Full Define | PRD, spec.md, research.md |
| S4 | Spec only | spec.md, research.md. The PRD stays as it is, sign-offs included |
| S5 | Resume an unreviewed or rejected PRD | PRD, spec.md, research.md |
| S6 | Review the pair as it stands | PRD, spec.md; research.md only through a reviewer's revision |
| S1 | Revision | As S6 |

For an Infrastructure PRD, every path except S4 also covers `architect-baseline.md`, which the skill has the architect write when it is missing; do NOT emit it for Feature defines.

**Feedback**:
- After Request changes (Step 8): the owner's words, and nothing else.
- In `revision_mode`: the text in `.aod/revision-context.md`, or the owner's answer from Step 1.2. On S4 it guides the new spec.md only.
- On S1, S5 and S6, when a `pm_signoff` or `architect_signoff` is `CHANGES_REQUESTED` or `BLOCKED`: the sign-off's `notes`, its results file `.aod/results/{agent}-{NNN}-define.md` when present, and `.aod/revision-context.md` when it belongs to this feature.
- On S6, when the `pm_signoff` in spec.md has `status: null`: `.aod/revision-context.md` when it belongs to this feature.
- Otherwise: none.

**Withdraw the approval.** Before anything in the pair changes, remove the `owner_acceptance` key from spec.md if it has one. When the pair is approved, also set `status: null` in spec.md's `pm_signoff`, and keep its `rounds` and `notes`. If the run stops before Step 7, the next run then reviews the pair (S6) instead of accepting it.

Invoke the `aod-define` skill with the Skill tool and pass:

```
Path: {name for the skill}
Issue: #{number}
Topic: {topic}
Specs directory: {specs directory}
PRD: {path | none}
Feedback: {text | none}
Autonomous: {true | false}
Full template: {true | false}
```

The skill infers the PRD type, writes or revises the drafts, and ends with the spec quality checks. When it reports a check that still fails, here or later in the run, stop with this message. It is also the message when a revision could not be applied. Name the results files of the last round, when there was one.

```
Stopped before review: {what failed, in one sentence}. The files are saved but not reviewed.
Fix it in {file}, or run /aod.define #{number} to continue from here.
```

## Step 5: PM rubric self-check

Check the pair against `.aod/templates/rubrics/pm-review.md`, sections 1 to 4. On S3, S4 and S5, also compare the drafts with the issue and the owner's own text, and add anything the owner wrote that is in neither file. On S4, record it under Assumptions as a difference from the PRD instead of adding it as a requirement.

**Excluded**: Do NOT apply the PM's strategic-veto authority (BLOCKED status decisions). That belongs to the reviewer.

Fix what falls short before the review. After a change to spec.md, run the skill's Step 6 checks again. Then display:

```
Rubric Self-Check (pm-review.md):
- Vision alignment: [PASS | FIXED: <issue>]
- User stories/AC: [PASS | FIXED: <issue>]
- Success metrics: [PASS | FIXED: <issue>]
- Scope/constraints: [PASS | FIXED: <issue>]
- Owner's detail from the issue: [PASS | FIXED: <issue>] (S3, S4 and S5)
```

## Step 6: Review loop

One loop is one or more rounds, and it ends in one of the ways listed in 6.4. At the start of each loop, clear the cached verdicts:

```bash
if [ -f .aod/run-state.json ]; then bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_clear_governance_cache prd && aod_state_clear_governance_cache spec'; fi
```

### 6.1 Who reviews

**product-manager**: every round, under every tier.

**architect**: never on S4. On the other paths:
- When it has not reviewed in this run, it joins the round if the PRD type is Infrastructure, the tier is `full`, or the PRD had an `architect_signoff` in Step 1.2 that was not approved.
- When it has reviewed in this run, it joins again if its last verdict was `CHANGES_REQUESTED` or `BLOCKED`, if a claim about the existing system has changed since, or if the PRD type has since been corrected to Infrastructure.

### 6.2 Run the round

First delete what earlier rounds and runs left: `rm -f .aod/results/product-manager-{NNN}-define.revision.md .aod/results/architect-{NNN}-define.revision.md`.

Then launch the reviewers of the round in one message, each with this prompt:

```
Review the PRD and spec.md of {topic} (issue #{number}) together, as one scope.

PRD: {prd path}
Spec: {spec path}
Research: {research path, when the file exists}
{when this run had feedback, and on every re-review: the earlier verdict (after a BLOCKED, its notes and "check whether this is resolved") or the owner's request in the owner's words, who gave it, what changed since, and what did not; and every `Owner decision:` line, which settles that point unless it misstates the existing system. Add: "In your summary, state each earlier concern that still stands in full, not by number: the summary replaces the earlier note."}

{reviewer text}

Provide sign-off:
Write your full review to .aod/results/{agent}-{NNN}-define.md, then return:
STATUS: [APPROVED | APPROVED_WITH_CONCERNS | CHANGES_REQUESTED | BLOCKED]
<summary, up to 13 lines, suitable for the sign-off notes field>
DETAILS: .aod/results/{agent}-{NNN}-define.md
```

`{reviewer text}` for the product-manager:

> Check product alignment, user stories and acceptance criteria, success metrics, and scope. Check that spec.md covers every PRD story and adds no scope. With CHANGES_REQUESTED, also write your revision to .aod/results/product-manager-{NNN}-define.revision.md: one block per file you change, holding the whole file with its frontmatter unchanged. Do not undo a change the owner asked for, or a line that starts with "Owner decision:". Disagreement with it is a concern, not a reason for CHANGES_REQUESTED. If it makes the scope unacceptable, return BLOCKED. {On S4: The PRD is already approved. Judge spec.md against it, and change only spec.md and research.md. | Otherwise: You may change the PRD, spec.md and research.md.}

For the architect:

> Check the claims about the existing system against {Infrastructure: architect-baseline.md | otherwise: the architecture docs and the code}. Give a verdict only on claims about the existing system. Put design, feasibility and approach remarks under `## Carry to plan`; they do not affect your verdict. Do not write revision blocks for the PRD or spec.md; list each wrong claim with its correction. {Infrastructure: If the baseline itself is wrong, write the corrected file as a revision block to .aod/results/architect-{NNN}-define.revision.md.}

The round's verdict is the most severe one returned: `BLOCKED`, then `CHANGES_REQUESTED`, then `APPROVED_WITH_CONCERNS`, then `APPROVED`.

### 6.3 Act on the verdict

**APPROVED or APPROVED_WITH_CONCERNS**: the loop ends.

**CHANGES_REQUESTED**: show the findings. If this is the third `CHANGES_REQUESTED` round in a row in this run, the loop ends at the cap. Otherwise revise in this order, then start the next round:

1. If the product-manager asked for changes, apply its revision file with these allow flags. On S4, leave out the PRD flag. When it wrote none, make the changes its review lists as targeted edits. Never apply a change that undoes the owner's request or an `Owner decision:` line (after a whole-file block, put the owner's text back); show it to the owner as an open concern.
   ```
   --allow "docs/product/02_PRD/{NNN}-*.md" --allow "specs/{NNN}-*/spec.md" --allow "specs/{NNN}-*/research.md"
   ```
2. If the architect asked for changes, apply its revision file when it wrote one (Infrastructure only), with `--allow "specs/{NNN}-*/architect-baseline.md"` and nothing else. Then make each correction it listed as a targeted edit in the PRD and spec.md. This comes second because a block replaces the whole file.
3. Run Step 6 of the `aod-define` skill (its spec quality checks).

**BLOCKED**: show the blocker, the reviewer's domain (product-manager: product scope; architect: claims about the existing system), and any changes the other reviewer asked for.

- **If `autonomous == true`**: the loop ends blocked. After Step 7 has written the sign-offs, halt and display: `"BLOCKED in autonomous mode — halting. Manual intervention required."`
- Otherwise, use AskUserQuestion:
  - **Resolve**: agree the changes with the user and make them, run Step 6 of the skill, and start the next round.
  - **Override**: ask for a justification of at least 20 characters. Every `pm_signoff` and `architect_signoff` that is not approved becomes `BLOCKED_OVERRIDDEN`, and the loop ends approved.
  - **Abort**: the loop ends blocked.

### 6.4 How the loop ends

| End | Next |
|---|---|
| Approved or overridden | Step 7, then Step 8 |
| Cap: three `CHANGES_REQUESTED` rounds in a row | Step 7, then stop with the cap message. Never record an approval that no reviewer gave |
| Blocked: aborted or halted | Step 7, then stop with the blocked message |

Cap message:

```
Review did not converge after three rounds. Nothing is approved.
Open findings:
- {finding, reviewer, results file}
To try again: /aod.define #{number}
To settle a finding yourself, edit the PRD or spec and note your decision there, starting with "Owner decision:", under
Open Questions in the PRD or Assumptions in the spec (add the heading if it is missing), then run the same command.
```

Blocked message:

```
Blocked by the {product manager | architect}: {blocker, in one sentence}. Nothing is approved.
Change the PRD or spec to remove the blocker, then run /aod.define #{number} for a new review.
```

Under `/aod.run`, print the message and return to the run's loop; the run goes on in the same turn.

## Step 7: Record the result

Write this step only when a loop ends, for every kind of end.

### 7.1 `rounds`

`rounds` = A + B + C, and the same value goes into every sign-off written now.

- **A**: the `rounds` value found in Step 1.2: spec.md's, else the PRD's, else 0.
- **B**: 1 when any `pm_signoff` or `architect_signoff` found in Step 1.2 was `CHANGES_REQUESTED`, `BLOCKED` or `BLOCKED_OVERRIDDEN`, else 0. Ignore sign-offs without a `rounds` field.
- **C**: the number of rounds in this run, before the last one, that returned `CHANGES_REQUESTED` or `BLOCKED`. Count every loop of the run.

A and B stay fixed for the whole run, also after this step has written new sign-offs.

### 7.2 Notes

Every note reads `Round {rounds+1}: {STATUS}. {summary}`. For an override, `{summary}` starts with `User override: {justification}`. Scripts parse the notes, so reword two things in the summary:

- `round <number>` and `rounds <number>-<number>`, in any case and with any dash: write "pass 4", "passes 1 to 2".
- `status:` with the colon: write "status".

### 7.3 Sign-offs

Each sign-off carries that reviewer's last verdict in this run.

**PRD** (on S4, leave the file unchanged): in the existing frontmatter, set `prd.status` to `Approved`, `In Review` (cap) or `Blocked`, and write `pm_signoff`. Write `architect_signoff` only when the architect reviewed in this run. Keep every other sign-off as it is, an old `techlead_signoff` included, and add no new `techlead_signoff`.

```yaml
triad:
  pm_signoff: {agent: product-manager, date: {YYYY-MM-DD}, status: {STATUS}, rounds: {rounds}, notes: "Round {rounds+1}: {STATUS}. {summary}"}
  architect_signoff: {agent: architect, date: {YYYY-MM-DD}, status: {STATUS}, rounds: {rounds}, notes: "Round {rounds+1}: {STATUS}. {summary}"}
```

**spec.md** (every path): write `pm_signoff` with the same values. Use the block form and keep both `null` lines, which the close gate reads to find the end of the `pm_signoff` block:

```yaml
---
prd_reference: {prd path}
triad:
  pm_signoff:
    agent: product-manager
    date: {YYYY-MM-DD}
    status: {STATUS}
    rounds: {rounds}
    notes: "Round {rounds+1}: {STATUS}. {summary}"
  architect_signoff: null  # Added by /aod.plan
  techlead_signoff: null   # Added by /aod.plan
---
```

### 7.4 INDEX.md and BACKLOG.md

In `docs/product/02_PRD/INDEX.md`, add the PRD's row in ID order or update the one it has, and set "Last Updated". Follow the table's columns. The status cell holds `prd.status` and each reviewer that ran with its symbol, for example `Approved (PM ✓ · Arch ⚠)`. The spec cell links spec.md: `[Spec](../../../{specs directory}/spec.md)`. On S4, change only the spec cell.

Symbols: ✓ APPROVED, ⚠ APPROVED_WITH_CONCERNS, 🔄 CHANGES_REQUESTED, ⛔ BLOCKED, ⚠⚡ BLOCKED_OVERRIDDEN.

Then run `bash .aod/scripts/bash/backlog-regenerate.sh`. Without `gh`, skip silently.

### 7.5 Revision context

When the loop ended approved or overridden and this run used `.aod/revision-context.md` as feedback, delete that file. After any other end, keep it for the next run.

## Step 8: Summary and owner acceptance

The pair is approved. The owner now decides whether this is the right scope.

### 8.1 Summary

Write for someone who has not followed the run: plain words, no path labels, no field names, no status codes. Take the content from the PRD, spec.md and their sign-offs. Read the reviewers' results files when a note is too short to explain a concern.

```
{Feature name}: PRD and spec are ready (issue #{number})

Problem: {one sentence}
Type: {Feature | Infrastructure}
Must-have stories (P0):
- {what the user can do}
Also planned (P1, P2): {one line; leave out when there are none}
Not included: {what the scope leaves out}
Changed in this run: {one line per change, naming the file; "Nothing" when this run changed neither file; leave out when both files are new}
Reviews:
- Product manager: {Approved | Approved with concerns | Did not approve; overridden by you: "{justification}"}
- Architect: {the same; leave the line out when there was no architect review}
Open concerns:
- {concern, and who raised it} {or "None"}
Decided for you:
- {an assumption or open question that affects scope; leave out when there are none}
Files:
- PRD: {path}
- Spec: {path}
- Research: {path}
- Infrastructure baseline: {path; Infrastructure only}
```

After an override, list what the reviewer objected to under Open concerns. When the owner asked for a change, start "Changed in this run" with what they asked for and whether it is in. When spec.md's PM status was `null` at the start of the run, start it with: `Includes changes from an earlier run that stopped before its review. Check that what you asked for is in.` Under "Decided for you", list the assumptions in spec.md and the open questions in the PRD that change what gets built and, on the spec-only path, every difference from the PRD. An `Owner decision:` line does not go there. When the PRD gives no priorities, list all its stories as must-have.

### 8.2 Decision

**If `autonomous == true` or the tier is `light`**: do not ask. Record `auto-accepted` (8.3), and end the summary with the reason that applies, the first one when both do:

- `Accepted automatically, because this is an autonomous run.`
- `Accepted automatically, because this project uses the Light tier, which has no acceptance step.`

**Otherwise**, ask with AskUserQuestion: "Is this the right scope to plan?"

- **Accept**: The scope is right. Your acceptance is recorded, and planning is the next step.
- **Request changes**: Say what to change: scope, stories, or Feature/Infrastructure. The PRD and spec are revised and reviewed again, and you decide again.
- **Stop**: Keep the files and decide later. Nothing is recorded.

On **Accept**, record `accepted` (8.3) and go to Step 9.

On **Request changes**, ask what to change, unless the owner has already said it. Then go back to Step 4 with the owner's words as the feedback, and through Steps 5 to 7 to a new summary. From here on the path is S1, whichever it was before, so what this file says about S4 no longer applies. The request itself is not a review round. A type corrected to Infrastructure also brings in the baseline (Step 4) and the architect (6.1).

On **Stop**, write nothing and end with:

```
Stopped. The files are saved, and nothing is marked as accepted.
To decide later: /aod.define #{number}
```

Under `/aod.run`, print it and return to the run's loop; the run goes on in the same turn.

### 8.3 Record

Add the decision to the frontmatter of spec.md as a top-level key, between `prd_reference` and `triad`:

```yaml
owner_acceptance: {decision: {accepted | auto-accepted}, date: {YYYY-MM-DD}}
```

## Step 9: Report

After Accept, print `Accepted.` After an automatic acceptance, the summary has already said so. When the run found the feature already accepted, print:

```
{Feature name} (issue #{number}) is already defined. {Accepted by you | Accepted automatically} on {date}.
PRD: {path}
Spec: {path}
```

In all three cases, end with these lines, exactly as written and with nothing after them:

```
To change the scope before planning: /aod.define #{number} --revision
Next: /aod.plan #{number}
```

Under `/aod.run`, print them and return to the run's loop; the run goes on in the same turn.
