---
name: aod-define
description: "Internal skill invoked by /aod.define to research a feature and draft its PRD and spec.md. Do NOT invoke directly — use /aod.define instead, which routes the run and handles review, sign-offs and owner acceptance."
user-invocable: false
---

# Define: Research and Drafting

Research a feature, then write its PRD (what and why, for the owner) and its spec.md (testable requirements, for the builders) from the same findings.

`/aod.define` calls this skill in the main session and passes the path it chose, the issue number, the topic, the specs directory, the PRD path when a PRD exists, the feedback to apply when there is any, and whether `--autonomous` and `--full` were given. It also owns the review, the `triad:` sign-offs, `owner_acceptance`, INDEX.md and BACKLOG.md. Leave those to it.

In this file `{number}` is the issue number, `{NNN}` is the same number padded to three digits, and `{topic}` is the kebab-case topic. `{specs_dir}` is the specs directory the command passed, relative to the repo root. It is usually `specs/{NNN}-{topic}`; when it has another name, use that name wherever a template writes `specs/{NNN}-{topic}`. Create the directory if it does not exist.

## What each path does

Find the path in this table, then work through Steps 1 to 6 in order. Skip a step when its column says "no".

| Path | Step 1: type | Step 2: baseline (Infrastructure only) | Step 3: research | Step 4: PRD | Step 5: spec.md | Step 6: checks |
|---|---|---|---|---|---|---|
| Full Define | infer | produce | yes | draft | draft | yes |
| Spec only | read | no | yes | no; leave the file unchanged | draft from the PRD | yes |
| Resume an unreviewed or rejected PRD | read | produce when missing | yes | keep it as the draft; apply the feedback if any; add the research.md link when missing | draft from the PRD | yes |
| Review the pair as it stands | read | produce when missing | no | apply the feedback if any | apply the feedback if any | yes |
| Revision, or the owner's requested change | read; correct it when the feedback says so | produce when missing | no | apply the feedback | apply the feedback | yes |

**Applying feedback.** Leave out a reviewer's feedback that the text already answers, or that a line starting with `Owner decision:` settles. Only the owner writes such a line. In a file that this path drafts, work the feedback into the draft. In a file that exists, change only the parts the feedback flags and keep everything else as it is, the PRD's template included. Keep the two files in agreement: a change to scope, a user story or a metric goes into both. When the feedback corrects the type to Infrastructure, set `prd.type`, produce the baseline, then revise both files against it.

## Step 1: Infer the PRD type

Do not ask for the type.

- **The PRD records one** (`prd.type`): use it.
- **Otherwise**: read the Auto-Detection Criteria in `.aod/memory/constitution.md`. The type is `infrastructure` when one of those keywords, in the topic, the issue title or the issue's description of the work, names what the feature delivers. A keyword mentioned in passing, such as "users see this in production", does not count. In every other case, or when there is no constitution, the type is `feature`. Write it to `prd.type`, except on the spec-only path.

Print one line: `PRD type: {Infrastructure | Feature} ({matched keyword | no infrastructure keyword | recorded in the PRD})`.

## Step 2: Infrastructure baseline

The baseline records what exists today, so that the PRD's claims about current infrastructure start from evidence. The constitution's Document Storage Standards scope it to deployment PRDs. Do NOT emit for plain Feature defines.

When `{specs_dir}/architect-baseline.md` exists, read it and go on. When it does not, launch the architect agent under the command's Reviewer Contract with this prompt:

```
Write the architecture baseline for {topic} (issue #{number}).

Describe the current state of the infrastructure this feature touches: what exists, in which
environment, how it is configured, and what is missing. Take it from docs/architecture/ and the
code, and cite the file behind each statement. Do not propose a design.

Write one revision block to .aod/results/architect-{NNN}-define-baseline.revision.md, targeting
{specs_dir}/architect-baseline.md. The block holds the whole file, starting with this frontmatter:

---
artifact: architect-baseline
feature_id: {NNN}
owner: architect
date: {YYYY-MM-DD}
prd_number: {NNN}
status: draft
---

Return a summary of up to 10 lines, then this line:
DETAILS: .aod/results/architect-{NNN}-define-baseline.revision.md
```

Check that `feature_id` equals `prd_number` and that `owner` is `architect`. Apply the block with the Reviewer Contract's `apply-revision.sh` steps and `--allow "specs/{NNN}-*/architect-baseline.md"`, then read the applied file.

The architect can work while Step 3 runs. Drafting waits for both.

## Step 3: Research

First read the input: the full issue (`gh issue view {number} --json title,body,comments`), any text the owner typed after the topic, and the PRD when one exists. Without `gh`, work from the owner's text and the PRD.

Then cover four areas in parallel. Subagents return their findings and write no files.

| Area | How | Find |
|---|---|---|
| Knowledge base | `kb-query` skill | Similar features, lessons learned, past bug fixes |
| Codebase | Explore subagent | Similar features, utilities to reuse, naming conventions, code this feature extends or changes |
| Architecture and product | Read directly | Constraints, current state, and each dependency marked satisfied or pending |
| Web | web-researcher subagent | Current best practice, existing solutions, common patterns, with links |

For architecture and product, read `docs/architecture/README.md` and `docs/product/01_Product_Vision/product-vision.md`. Read these when present and relevant: `docs/architecture/04_deployment_environments/`, `docs/product/01_Product_Vision/target-users.md`, the current quarter in `docs/product/06_OKRs/`, `docs/product/STATUS.md`. Use the git log to see which related features have shipped.

Write the findings to `{specs_dir}/research.md`:

```markdown
# Research Summary: {feature name}

**Date**: {YYYY-MM-DD} | **Issue**: #{number}

## Knowledge Base Findings
[Entries that apply, with links, and the lesson from each]

## Codebase Analysis
[Similar features, patterns to follow and utilities to reuse, with file paths]

## Architecture Constraints
[Constraints with links to the docs, current state, dependencies: satisfied or pending]

## Industry Research
[Best practices and existing solutions, with links]

## Recommendations for Spec
[What to include or avoid, and which finding says so]
```

When an area turns up nothing, say so in its section.

When `research.md` already exists, read it, research only the areas it does not cover, and add their sections. Leave the existing text unchanged.

## Step 4: Draft the PRD

### Template Selection

| Condition | Template |
|-----------|----------|
| **Feature** type, no `--full` (**default**) | [Quick-Start PRD Template](#quick-start-prd-template) (lean); skip sections that do not apply to the feature |
| **Infrastructure** type **OR** `--full` | The [full template](#full-template-infrastructure----full) |

A simple feature does not pay for the full template (FR-013/AC-013a).

### Full Template (Infrastructure / `--full`)

Read [references/full-prd-template.md](references/full-prd-template.md) and write the PRD from it. Write the Executive Summary last.

> **Type-conditional (FR-013/AC-013c)**: include a non-functional subsection only when it applies to the feature, and leave the others out.
> - **Accessibility Requirements**: only when the feature has a **UI surface** (screens, components, visual output).
> - **Performance / Reliability / Security Requirements**: only when the feature has a **runtime surface** (a service, endpoint, job or deployed code).

### Quick-Start PRD Template

```markdown
# [Feature] PRD

**Issue**: #{number} | **Research**: [research.md](../../../specs/{NNN}-{topic}/research.md)

## Problem
[2-3 sentences: What problem? Who has it? How painful?]

## Solution
[2-3 sentences: High-level approach]

## User Stories

### US-1: [Title] (P0)
When [situation], I want to [action], so I can [outcome].
- AC-1.1: Given [context], when [action], then [outcome]

## Success Metrics
- [Metric 1]: [Baseline → Target]
- [Metric 2]: [Baseline → Target]

## Scope
**In**: [P0 features]
**Out**: [Explicitly excluded]

## Timeline
Sized at Plan: see `specs/{NNN}-{topic}/feasibility-check.md`

## Risks
- [Risk 1]: [Mitigation]

## Open Questions
- [Question or unvalidated assumption]: [who can answer it]
```

### File and frontmatter

Save the PRD as `docs/product/02_PRD/{NNN}-{topic}-{YYYY-MM-DD}.md`, starting with this frontmatter. The command updates `status` and adds `triad:` after the review.

```yaml
---
prd:
  number: {number}
  topic: {topic}
  created: {YYYY-MM-DD}
  status: Draft
  type: {infrastructure | feature}
source:
  idea_id: {number}
---
```

### Drafting rules

**Start from the issue.** What the owner wrote there is the primary input. Keep it word for word or refine it, and never drop detail:

| In the issue | Goes to |
|---|---|
| Stories | User Stories, in Job Story form |
| Acceptance criteria | The criteria of the matching story |
| Interface contract | Functional or Integration Requirements; under Solution in the Quick-Start template |
| Definition of Done | Success Metrics and Scope |
| Anything else (constraints, examples, exclusions, dates) | The section it fits; Open Questions when none does |

**Make each part specific.**

| Part | Too weak | Good |
|---|---|---|
| Problem | "Users have trouble with authentication" | "40% of users abandon sign-up at the password step, because the rules do not match what they expect" |
| User story | "As a user, I want a JWT refresh mechanism" | "When my session is about to expire, I want to stay logged in, so I don't lose my work" |
| Metric | "Users will be happier" | "CSAT for the login flow rises from 6.2 to 8.5" |
| Acceptance criterion | "User can search" | "Given 1,000 indexed documents, when the user searches 'postgres connection', then results return in under 2 s, most relevant first" |

- Give every story an ID (`US-1`) and a priority (P0, P1, P2). The spec and the owner's summary refer to them.
- Take statements about the existing system from research.md or, for Infrastructure, from the baseline. Mark each dependency satisfied or pending.
- Put assumptions nobody has validated under Open Questions.
- Keep the Timeline sentence as the template has it. Fill in a date only when the owner gave it, and add no estimate.
- Link research.md.

## Step 5: Draft spec.md

Copy `.aod/templates/spec-template.md` to `{specs_dir}/spec.md`. Fill it in, keeping its headings and their order, and remove its comments and placeholder text.

Start the file with this frontmatter. The command adds `triad:` after the review.

```yaml
---
prd_reference: docs/product/02_PRD/{PRD filename}
---
```

In the header, set **Feature Branch** to the name of the specs directory and **Input** to a link to the PRD and the issue number. Add a **Research** line that links research.md.

### What comes from where

| PRD | spec.md |
|---|---|
| Problem, Solution | A short summary under the header |
| User Stories | User Scenarios & Testing; P0, P1 and P2 become P1, P2 and P3 |
| Acceptance criteria | Acceptance Scenarios |
| Solution, functional and non-functional requirements | Functional Requirements |
| Success Metrics | Success Criteria |
| Scope | Scope, In and Out |
| Risks, dependencies, assumptions | Edge Cases, and `## Assumptions` and `## Dependencies` after Scope when there are any |

Use research.md for edge cases, for constraints that become requirements, and for what already exists and must keep working.

### Drafting rules

- Describe what users need and why. Leave languages, frameworks and code structure to the plan, unless the PRD makes one of them a requirement.
- Group the requirements and name the PRD story each group serves, for example `**Search (US-1)**`. Every PRD story has at least one group, and every group has a story.
- Write each requirement so that a tester can tell whether it is met.
- State success criteria as outcomes that can be measured without knowing the implementation.
- Give every user story acceptance scenarios and an independent test. Cover failures and boundaries under Edge Cases.
- Add no scope that the PRD does not have. When the drafting shows that the PRD is wrong or incomplete, correct the PRD in the same pass. On the spec-only path, record the difference under Assumptions instead.

### Open points

When something is unclear, choose the default that the PRD, the issue and the research support, and record it under Assumptions. Mark it `[NEEDS CLARIFICATION: question]` only when the answer changes scope or user experience, the reasonable answers lead to different results, and no default stands out. Use at most three markers. When there are more candidates, keep them in this order: scope, security and privacy, user experience, technical detail.

## Step 6: Check spec.md

Run these checks before every review. Fix what fails and check again, with at most three fix attempts.

1. Every section marked *(mandatory)* in the template is present and filled in.
2. Every requirement is testable, and every user story has acceptance scenarios.
3. Every success criterion is measurable.
4. Scope lists what is in and what is out.
5. At most three `[NEEDS CLARIFICATION]` markers are left.

If a check still fails after the third attempt, stop, report it with the reason, and do not go on to review.

Then resolve the remaining markers, so that none is left at review:

- **Interactive**: ask with AskUserQuestion, one question per marker, with the likely answers and the one you recommend.
- **`--autonomous`**: choose the best answer from the PRD and the issue, and record it under Assumptions. Display: `Auto-resolved: {count} NEEDS CLARIFICATION markers from PRD context (autonomous mode)`.

Write each answer into spec.md in place of its marker. When an answer changes scope, change the PRD as well, except on the spec-only path.

Report the result of the checks in one line, then continue with the command's next step.
