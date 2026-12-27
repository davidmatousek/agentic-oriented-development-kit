# AOD Lifecycle Reference

**Version**: 1.0.0
**Status**: Active
**Spec Reference**: `specs/010-aod-lifecycle-formalization/spec.md` (FR-011)

---

## The AOD Lifecycle

The AOD Lifecycle is a single, linear sequence of **6 stages** organized into **3 phases**. All work passes through these stages from idea to delivered, documented feature.

```
         DISCOVERY                    DELIVERY                                     QUALITY
.-----------------------. .----------------------------------------------. .---------------.
|                       | |                                              | |               |
| [1. Discover]-->[2. Define]-->[3. Plan]-->[4. Build]-->[5. Deliver]----->[ 6. Document] |
|                       | |                                              | |               |
'-----------------------' '----------------------------------------------' '---------------'
                                                                |
                                                         Feedback Loop
                                                                |
                                                    New ideas --> Discover
```

`/aod.run` chains all six stages: Discover, Define, Plan, Build, Deliver, Document. With `--autonomous` it runs without pausing for your acceptance; [Plan](#3-plan-delivery-phase) below names the exception. You can also run Stage 6 by hand with `/aod.document` after delivery.

<!-- pr_per_cycle:single -->
#### Document stage (single mode)

With `pr_per_cycle: single`, Document runs on the same feature branch and PR as Deliver, and merges that PR once at the end. `/aod.run` runs Document as its own stage and reports Lifecycle Complete only after the merge is confirmed. See PR_PER_CYCLE.md.
<!-- /pr_per_cycle:single -->

### Lifecycle with Governance Gates

Governance gates are approval checkpoints, most of them **at stage boundaries**, not stages themselves. Gates determine who approves before work advances.

```
  DISCOVERY PHASE                          DELIVERY PHASE                               QUALITY PHASE
  ================                         ======================================       ==============

  +------------+       +----------+        +---------+       +---------+       +---------+       +----------+
  |            |       |          |        |         |       |         |       |         |       |          |
  | 1.Discover |       | 2.Define |        | 3. Plan |       | 4.Build |       |5.Deliver|       |6.Document|
  |            |       |          |        |         |       |         |       |         |       |          |
  | Capture    |       | Create   |        | Arch    |       | Execute |       | Close   |       | Simplify |
  | ideas +    |       | PRD +    |        | plan +  |       | tasks   |       | feature |       | docstrings|
  | ICE score  |       | spec     |        | tasks   |       | with    |       | + retro |       | CHANGELOG|
  |            |       |          |        |         |       | reviews |       |         |       | API docs |
  +-----+------+       +----+-----+        +----+----+       +----+----+       +----+----+       +----+-----+
        |                    |                   |                 |                 |                 |
        v                    v                   v                 v                 v                 v
   +---------+         +---------+     +------------------+  +---------+       +---------+       +---------+
   |  GATE   |         |  GATE   |     |       GATE       |  |  GATE   |       |  GATE   |       |  GATE   |
   | PM val. |         | PM      |     | PM+Arch+Lead     |  | Arch +  |       | DoD     |       | Human   |
   | (tier-  |         | review  |     | on plan + tasks  |  | final   |       | check   |       | approval|
   | depend.)|         | (+Arch) |     |                  |  | review  |       |         |       | per step|
   +---------+         +---------+     +------------------+  +---------+       +---------+       +---------+
```

(+Arch): the Architect also reviews the PRD for Infrastructure PRDs, and every PRD under the Full tier.

Arch + final review: one Architect checkpoint, then one final review of the branch (see [Build](#4-build-delivery-phase)).

---

## Pre-Lifecycle: Foundation Workshop

Before entering the lifecycle, new projects should run `/aod.foundation` to establish product vision and design identity. This is a one-time setup that populates `product-vision.md` and creates brand files (`brand.md`, `tokens.css`, `anti-patterns.md`) from one of 6 design archetypes.

**Command**: `/aod.foundation` (also supports `--vision` and `--design` flags for partial execution)

---

## Stage Definitions

### 1. Discover (Discovery Phase)

**Purpose**: Capture new feature ideas, score them with ICE, and gather evidence of the problem being solved.

| | |
|---|---|
| **Primary Command** | `/aod.discover` |
| **Key Output** | Scored idea with evidence, GitHub Issue (`stage:discover`) |
| **Governance Gate** | PM validation (tier-dependent) |

### 2. Define (Discovery Phase)

**Purpose**: Research the feature, then write the Product Requirements Document (PRD, the "what" and "why") and `spec.md` (testable requirements) in one pass, with one review and one owner acceptance.

| | |
|---|---|
| **Primary Command** | `/aod.define <topic> #NNN` |
| **Key Output** | Approved PRD in `docs/product/02_PRD/`; approved `spec.md` and `research.md` in `specs/NNN-*/` |
| **Governance Gate** | PM review of the PRD and spec; Architect also reviews the PRD for Infrastructure PRDs and under the Full tier |

**What happens**:

1. The type is inferred, Feature or Infrastructure. For Infrastructure, the Architect writes a baseline of what exists today
2. The knowledge base, codebase, architecture and product docs, and the web are researched
3. `research.md`, the PRD and `spec.md` are written
4. The PRD and spec are reviewed together
5. You see a summary and choose **Accept**, **Request changes**, or **Stop**. The Light tier and autonomous runs record the acceptance without asking

### 3. Plan (Delivery Phase)

**Purpose**: Turn the approved PRD and spec into `plan.md` (how the feature is built) and `tasks.md` (the work, in order) in one pass, with one review and one owner acceptance.

| | |
|---|---|
| **Primary Command** | `/aod.plan #NNN` |
| **Key Output** | Approved `plan.md` and `tasks.md`, with `agent-assignments.md` and `feasibility-check.md`, in `specs/NNN-*/` |
| **Governance Gate** | PM, Architect, and Team-Lead sign-off on `plan.md` and `tasks.md` |

On `main`, give the issue number (`/aod.plan #NNN`): the command checks that the spec is approved and opens the feature branch. On the feature branch, plain `/aod.plan` reads the number from the branch name.

**What happens**:

1. `plan.md`, its design files and `tasks.md` are written
2. The files are checked against each other, and problems found are fixed
3. The PM, Architect, and Team-Lead review `plan.md` and `tasks.md` together. The Team-Lead also writes the agent assignments and the timeline estimate. If a reviewer asks for changes, the files are revised and reviewed again
4. You see a summary with the estimate and the open concerns, and choose **Accept**, **Request changes**, or **Stop**. The Light tier records the acceptance without asking. Autonomous runs do not pause for acceptance in any tier, with one exception: `/aod.run` asks the owner at Define or Plan when the owner stopped there and has not accepted since (an automatic acceptance does not count), or when a resumed or restarted run finds that stage's spec.md or plan.md without an acceptance; under the Light tier it asks only after such a stop.

To change the plan later, run `/aod.plan #NNN --revision`. If what the feature delivers changes, change the spec first with `/aod.define #NNN --revision`, then run `/aod.plan #NNN`: it notices the change and offers to revise or keep the plan.

### 4. Build (Delivery Phase)

**Purpose**: Implement the tasks in waves, with one Architect checkpoint and one final review of the branch.

| | |
|---|---|
| **Primary Command** | `/aod.build` |
| **Key Output** | Implemented feature on feature branch; verdicts and findings in `specs/NNN-*/build-review.md` |
| **Governance Gate** | One Architect checkpoint, then one final review of the branch |

**The Build gate** has two reviews. Both block, in every tier:

- **Architect checkpoint**: after wave 2, or after a later wave that the plan names with a reason. A build with fewer waves has it after the last one. A plan cannot drop it
- **Final review**: after the last wave, the code-reviewer reviews the whole branch, whatever files changed: security, fit with spec.md and plan.md, and code quality, including code that is more than the task needs. When the branch has a security-relevant change ([`/aod.build`](../../.claude/commands/aod.build.md) defines it), the security-analyst reviews in the same round, and the more severe verdict counts
- **After a rejection**: an implementer fixes the findings, and the same reviewers review again. After three CHANGES_REQUESTED verdicts in a row, or a BLOCKED, the owner decides: fix, override with a written reason of at least 20 characters, or stop. An override counts as approved and is recorded with its reason. An autonomous run halts and never overrides
- **Completion**: Build is complete only when all tasks are done, the checkpoint is approved or overridden, and the final review of the current code is approved or overridden

When a UI file changed, a design check runs before the final review. It is not a gate.

### 5. Deliver (Delivery Phase)

**Purpose**: Close the feature with Definition of Done validation and a structured retrospective that feeds learnings back into discovery.

| | |
|---|---|
| **Primary Command** | `/aod.deliver` |
| **Key Output** | Closed feature, retrospective, KB entry, cost row in `delivery.md`, new ideas (feedback loop) |
| **Governance Gate** | DoD check (all tiers) |

#### Delivery cost row

`/aod.deliver` adds five rows to the Delivery Metrics table in `delivery.md`. The issue comment gets two of them, total tokens and cost.

| Row | What it shows |
|-----|---------------|
| Tokens | Input, cache-write, cache-read and output tokens, and the share per model |
| Cost (API list-price equivalent) | What those tokens cost at public list prices, per model, with the price table's date. It is not your bill: a subscription plan is billed differently |
| Review rounds | CHANGES_REQUESTED rounds per artifact (PRD, spec, plan, tasks), read from the sign-off notes, plus architect checkpoint verdicts. In an interactive deliver you confirm the counts; an autonomous run marks them `[derived, unconfirmed]` |
| Settings | The model and effort each agent has in `aod.models.yaml`, plus the effort the transcripts actually show |
| Cost coverage | How many sessions, which dates, the cut-off, and anything missing or excluded |

Figures come from Claude Code's session transcripts on this machine, from Define through the moment deliver captures its metrics. A row that can't be worked out reads `not captured`, and deliver carries on.

**Run it by hand** (needs `jq`; prints the rows and writes nothing):

```bash
bash .aod/scripts/bash/delivery-cost.sh --branch NNN-slug [--until <ISO>]
```

`--until` takes a date (end of that day, UTC) or `YYYY-MM-DDTHH:MM:SSZ`. Without it, the cut-off is the deliver close commit (`docs: close Feature NNN - update all documentation`). The script looks for that commit on the feature branch, its remote copy, any local ref, and finally in the merged PR's commits through `gh`. If it finds none, the cut-off is now and the coverage row says `(cut-off unknown; may include Document)`: Document-stage work may be in the figure.

The in-deliver figure stops earlier than the close commit, because deliver captures it before the retrospective and the rest of its tail. A hand run on a delivered feature includes that tail.

**What it reads and writes.** The script reads token usage, model, effort, branch, session, working directory and timestamp fields from the transcripts of every project on this machine, and keeps only the lines for the feature's branch and this repo. It tests only yes or no whether a Write, Edit or MultiEdit call targets the feature's PRD file, to find the Define session. It never reads or prints message content or file paths. The script itself writes nothing: `/aod.deliver` writes the rows into `delivery.md` and the issue comment, and nowhere else.

**Known limits**

- A PRD written only through Bash (for example `cat > file`) is not detected as Define, so that session is left out of the figure.
- Define sessions are matched on the `main` branch only. In a repository whose default branch has another name, no Define session is found, so Define is left out of the figure and the scan's date floor comes from the PRD's `created:` date.
- Claude Code records the git branch per checkout. Two sessions sharing one checkout are both counted against whichever branch is checked out. Run parallel work in separate worktrees.

### 6. Document (Quality Phase)

**Purpose**: Human-driven post-delivery quality review. Each step presents findings interactively and commits only what the human approves. This is the one stage designed for human judgment rather than agent automation.

| | |
|---|---|
| **Primary Command** | `/aod.document` |
| **Key Output** | Simplified code, docstrings, CHANGELOG entries, API doc sync, KB review |
| **Governance Gate** | Human approval per step (accept/reject/skip) |

**Steps** (each requires human approval):

| Step | What It Does |
|------|-------------|
| Code Simplification | Runs `/simplify` on changed files, presents diff for review |
| Docs-Lint | Flags complex undocumented functions, suggests docstrings |
| CHANGELOG | Generates entries from commits, categorized by conventional commit type |
| API Sync | Compares code endpoints against OpenAPI spec, flags mismatches |
| KB Review | Reviews institutional knowledge entries captured during Build/Deliver |

**Note**: `/aod.run` runs Document after Deliver as its sixth stage. An interactive run asks for your approval at each step, as above. `/aod.run --autonomous` calls `/aod.document --autonomous`, which accepts the simplification, docstring, CHANGELOG and KB changes itself and leaves API sync findings for you to review.

---

## Comparing Features

Use the cost row to judge a change such as a different model or effort setting.

- **Compare features of similar size.** A small fix and a multi-wave feature cost different amounts whatever the settings.
- **Compare cost per completed feature**, not tokens per session. A cheaper setting that needs more review rounds or rework can cost more in total.
- **Read the review rounds alongside the cost.** Fewer tokens with more CHANGES_REQUESTED rounds is not a saving.
- **Change one setting at a time.** See [Try a cheaper or stronger setting](MODEL_EFFORT_CONFIG.md#try-a-cheaper-or-stronger-setting-effort-sweep).
- **Use the same cut-off for every figure you compare.** The in-deliver figure in `delivery.md` stops before the end of deliver. For a comparison, re-run each feature by hand with no `--until`, so every figure ends at its deliver close commit and none includes Document.

**Keep the transcripts long enough.** Claude Code deletes transcripts after 30 days by default (`cleanupPeriodDays` in `~/.claude/settings.json`). If a loop runs longer than that, or you compare features later, raise it, for example to `365`. Don't set it to `0`: it has been reported to stop transcripts from being written at all. AOD never sets this value. Once a transcript is deleted, its figures can't be recomputed.

---

## Governance Tiers

Governance gates are a **separate, configurable layer** on top of the lifecycle. Choose a tier that matches your project's risk level. The lifecycle stages are the same regardless of tier -- only the gates change.

### Tier Overview

| Tier | Gate Count | When to Use |
|------|-----------|-------------|
| **Light** | 5 | Solo developers, prototypes, internal tools, hackathons |
| **Standard** (default) | 6 | Team projects, production features, most work |
| **Full** | 6 | Regulated industries, critical systems, high-stakes launches |

Gate counts are rows of the Governance Gates table in the constitution.

### Tier Descriptions

**Light (5 gates)**: Minimal ceremony. The Discover gate is optional, and Define and Plan have no acceptance pause. The PM still reviews the PRD and spec, and every later gate stays on. For work where speed matters more than risk mitigation.

**Standard (6 gates, default)**: Balanced governance. PM validation at Discover, PM review and an acceptance pause at Define, PM, Architect, and Team-Lead sign-off and an acceptance pause at Plan, one Architect checkpoint and one final review at Build, DoD at Deliver, human approval at Document. Appropriate for most production work.

**Full (6 gates)**: Maximum rigor. Everything in Standard plus the Architect claims review at Define for every PRD type. For environments where audit trails and formal approval at every boundary are required.

For Infrastructure PRDs, the Architect claims review runs in every tier.

### Configuration

Set the governance tier in `.aod/memory/constitution.md`:

```yaml
governance:
  tier: standard  # light | standard | full
```

### Rules

- PM review of the PRD and spec applies to **all tiers**
- PM + Architect + Team-Lead sign-off on `plan.md` and `tasks.md` is the **minimum governance floor** for all tiers
- DoD check applies to **all tiers**
- The Build gate (one Architect checkpoint and one final review of the branch) applies to **all tiers**
- Document stage (human approval per step) applies to **all tiers**
- Tier affects only the Discover and Define gates and the acceptance pauses at Define and Plan
- Tier is configured per project, not per feature

---

## Governance Gate Matrix

Which gates activate at each stage, per tier.

| Tier | Discover | Define | Plan | Build | Deliver | Document |
|------|----------|--------|------|-------|---------|----------|
| **Light** | Optional | PM review, no acceptance pause | PM + Architect + Team-Lead review, no acceptance pause | Architect checkpoint + final review | DoD | Human approval |
| **Standard** | PM validation | PM review and acceptance pause | PM + Architect + Team-Lead review and acceptance pause | Architect checkpoint + final review | DoD | Human approval |
| **Full** | PM validation | PM review, Architect claims review for every PRD type, and acceptance pause | PM + Architect + Team-Lead review and acceptance pause | Architect checkpoint + final review | DoD | Human approval |

**Reading the matrix**: at Plan, all three roles review `plan.md` and `tasks.md` together and sign both. "Acceptance pause" means `/aod.define` asks you to accept the scope before planning, and `/aod.plan` asks you to accept the plan before building. Both are recorded decisions, not gates.

---

## Command Reference

### Primary Lifecycle Commands (1 per stage)

| Command | Stage | Phase | What It Does |
|---------|-------|-------|-------------|
| `/aod.discover` | Discover | Discovery | Capture idea, ICE score, evidence prompt, PM validation |
| `/aod.define` | Define | Discovery | Research, then PRD and spec with one review and your acceptance |
| `/aod.plan` | Plan | Delivery | Opens the branch, then plan and tasks with one review and your acceptance |
| `/aod.build` | Build | Delivery | Execute tasks in waves, with one Architect checkpoint and one final review |
| `/aod.deliver` | Deliver | Delivery | Close feature with DoD check and retrospective |
| `/aod.document` | Document | Quality | Human-driven code simplification, docstrings, CHANGELOG, API sync |

### Utility Commands (no governance gates)

| Command | Purpose |
|---------|---------|
| `/aod.score` | Re-score an existing idea (stays in Discover stage). See [`aod.score.md`](../../.claude/commands/aod.score.md). |
| `/aod.status` | Regenerate BACKLOG.md on demand, show stage summary. See [`aod.status.md`](../../.claude/commands/aod.status.md). |
| `/aod.analyze` | Cross-artifact consistency check. See [`aod.analyze.md`](../../.claude/commands/aod.analyze.md). |
| `/aod.clarify` | Resolve spec ambiguities, once `/aod.plan` has opened the branch. See [`aod.clarify.md`](../../.claude/commands/aod.clarify.md). |
| `/aod.checklist` | Generate quality checklist (Definition of Done). See [`aod.checklist.md`](../../.claude/commands/aod.checklist.md). |
| `/aod.constitution` | View or update governance constitution. See [`aod.constitution.md`](../../.claude/commands/aod.constitution.md). |

### Bootstrap & Orchestration Commands

| Command | Purpose |
|---------|---------|
| `/aod.run` | Full lifecycle orchestrator — chains all six stages (Discover, Define, Plan, Build, Deliver, Document) with session-resilient state and governance gates at every boundary; `--autonomous` runs without pausing for your acceptance. See [`aod.run.md`](../../.claude/commands/aod.run.md). |
| `/aod.orchestrate` | Multi-feature parallel wave execution from `/aod.blueprint` output; groups GitHub Issues into P0/P1/P2 waves and spawns batch sessions. |
| `/aod.kickstart` | POC kickstart — transforms a raw project idea into a sequenced consumer guide with 6-10 seed features. See [`aod.kickstart.md`](../../.claude/commands/aod.kickstart.md). |
| `/aod.blueprint` | Generate ICE-scored, dependency-ordered GitHub Issues from a consumer guide; feeds `/aod.orchestrate`. See [`aod.blueprint.md`](../../.claude/commands/aod.blueprint.md). |

### Scaffolding Commands

| Command | Purpose |
|---------|---------|
| `/aod.roadmap` | Scaffold a quarterly roadmap document from completed PRDs with PM sign-off. See [`aod.roadmap.md`](../../.claude/commands/aod.roadmap.md). |
| `/aod.okrs` | Scaffold an OKR document with standard template and PM sign-off. See [`aod.okrs.md`](../../.claude/commands/aod.okrs.md). |

### Template Maintenance Commands

| Command | Purpose |
|---------|---------|
| `/aod.update` | Apply upstream template updates to this project (F129, shipped 2026-04-19). See [DOWNSTREAM_UPDATE.md](DOWNSTREAM_UPDATE.md) and [`aod.update.md`](../../.claude/commands/aod.update.md). |

### Minimum Feature Sequence

```
/aod.discover --> /aod.define --> /aod.plan --> /aod.build --> /aod.deliver --> /aod.document
```

Six commands. `/aod.define` writes the PRD and spec. `/aod.plan` writes the plan and tasks, has them reviewed together, and asks you to accept the plan; if it stops before that, run it again to go on. On `main`, both take the issue number (`/aod.define <topic> #NNN`, `/aod.plan #NNN`). `/aod.document` runs separately after delivery for human-driven quality review.

<!-- pr_per_cycle:single -->
#### Command flow (single mode)

With `pr_per_cycle: single`, `/aod.deliver` does not merge; `/aod.document` merges the cycle's single PR. See PR_PER_CYCLE.md.
<!-- /pr_per_cycle:single -->

---

## Where Do I Find Things?

Artifacts are organized into 3 zones. Each zone has a distinct purpose.

### `.aod/` Zone -- Governance and Working Files

| File | Purpose |
|------|---------|
| `memory/constitution.md` | Governance principles + tier configuration |
| `results/` | Full review reports (working files, not committed) |

### `specs/NNN-*/` Zone -- Feature Directories

One directory per feature, for the spec, plan, tasks, research and design artifacts.

| File | Purpose |
|------|---------|
| `spec.md` | Feature specification (Define output) |
| `research.md` | Findings behind the PRD and spec (Define), plus Plan research |
| `plan.md` | Architecture plan (Plan output) |
| `tasks.md` | Task breakdown (Plan output) |
| `build-review.md` | Verdicts and findings of the Architect checkpoint and the final review, and any override with its reason (Build output) |
| `data-model.md` | Entity model and state machine design |
| `checklists/` | Quality checklists for the feature |
| `agent-assignments.md` | Task-to-agent mapping (Team-Lead output) |
| `feasibility-check.md` | Timeline estimate (Team-Lead output) |

### `docs/product/` Zone -- Product Documentation

Long-lived product artifacts that span features.

| File/Directory | Purpose |
|----------------|---------|
| `02_PRD/` | Product Requirements Documents (Define stage output) |
| `02_PRD/INDEX.md` | PRD index with status tracking |
| `_backlog/BACKLOG.md` | Auto-generated backlog grouped by lifecycle stage |
| `_backlog/archive/` | Archived legacy backlog files |
| `01_Product_Vision/` | Product vision and strategy |
| `03_Product_Roadmap/` | Roadmap and timeline |
| `05_User_Stories/` | User story library |
| `06_OKRs/` | Objectives and Key Results |

---

## Traceability Model

The complete chain from idea to delivery:

```
GitHub Issue #21 (type:idea label, stage:discover)
  └── US-001 (User Story)
        └── PRD 005 (docs/product/02_PRD/005-*.md)
              └── spec.md (specs/005-*/spec.md)
                    └── plan.md (specs/005-*/plan.md)
                          └── tasks.md (specs/005-*/tasks.md)
                                └── Implementation files
```

Each artifact references its source:

- User Story -> links to GitHub Issue #NNN via Source column
- PRD -> links to GitHub Issue #NNN and US-NNN via `source` frontmatter
- Spec -> links to PRD via `prd_reference` frontmatter
- Plan -> links to Spec via `spec_reference`
- Tasks -> links to Plan via `plan_reference`

---

## Status Flow Diagram

### Idea Status (GitHub Issues)

```
[Capture] -> stage:discover (>= 12) -> stage:define (Define started)
                |
                +-> Deferred (< 12) -> Re-scored (>= 12) -> stage:define
                |
                +-> Rejected (PM rejected)
```

### Feature Lifecycle (GitHub Issue labels)

```
stage:discover -> stage:define -> stage:plan -> stage:build -> stage:deliver -> stage:document
```

---

## End-to-End Example

A dark-mode feature walked through all 6 stages.

### Step 1: Discover

```bash
/aod.discover "Add dark mode support for the dashboard"
```

- GitHub Issue **#21** created with `type:idea` and `stage:discover` labels
- ICE Score: 24 (I:9 C:9 E:6) -- P1 (High)
- Evidence: "Customer feedback -- 12 requests in last quarter"
- PM agent reviews: APPROVED

### Step 2: Define

```bash
/aod.define dark-mode-support #21
```

- GitHub Issue label updated to `stage:define`
- `research.md` and `spec.md` written in `specs/021-dark-mode-support/`
- PRD created with `source.idea_id: 21`
- PM agent reviews both: APPROVED
- You read the summary and choose **Accept**

### Step 3: Plan

```bash
/aod.plan #21    # Opens branch 021-dark-mode-support, then writes plan.md and tasks.md
```

- GitHub Issue label updated to `stage:plan`
- PM, Architect, and Team-Lead review `plan.md` and `tasks.md` together: APPROVED
- The timeline estimate is written to `feasibility-check.md`
- You read the summary and choose **Accept**

### Step 4: Build

```bash
/aod.build
```

- Tasks executed in waves, with one Architect checkpoint
- Final review of the branch: APPROVED
- GitHub Issue label updated to `stage:build`

### Step 5: Deliver

```bash
/aod.deliver
```

- DoD validated, retrospective captured, KB entry created
- GitHub Issue label updated to `stage:deliver`
- New ideas from retrospective -> new GitHub Issues with `stage:discover`

### Step 6: Document

```bash
/aod.document
```

- Code simplification reviewed and approved
- Docstrings added to complex undocumented functions
- CHANGELOG updated with feature entries
- API docs synced (if OpenAPI spec exists)
- KB entries validated

Feature delivered and documented with full traceability from original idea to shipped code.

---

**Last Updated**: 2026-12-23
**Maintained By**: Product Manager (lifecycle governance)
**Source**: Feature 010 -- AOD Lifecycle Formalization (consolidated with former AOD_LIFECYCLE_GUIDE.md on 2026-04-20)
