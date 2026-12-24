# The Team-Lead's two files

For the Team-Lead reviewer in `/aod.plan`. This file gives the format of agent-assignments.md and feasibility-check.md. The review prompt says where to write them. Each revision block holds the whole file.

## Who can take a task

Read `.claude/agents/_README.md` first. Use only the agent names in its roster, spelled exactly as there. Build passes the name on as the agent type, so an invented name such as `doc-agent` cannot start.

1. **Reviewers take only `[RO]` tasks.** Reviewers are product-manager, architect, team-lead and code-reviewer.
2. **Docs and other files go to `senior-backend-engineer`** when no specialist fits, also when a reviewer would know the content best. The reviewer can get its own `[RO]` task to check the result.
3. **Every task has one row in the matrix**, in the format below.

## agent-assignments.md

```markdown
# Agent Assignments: {Feature Name} (Feature {NNN})

**Source**: `specs/{dir}/tasks.md` ({n} tasks) | **Author**: team-lead | **Date**: {YYYY-MM-DD}
**Estimate**: [feasibility-check.md](feasibility-check.md)

## Agent Assignment Matrix

| Task | Agent | Wave | Notes |
|---|---|---|---|
| T001 | `senior-backend-engineer` | 1 | {what the agent needs to know, or empty} |
| T002 | `tester` | 1 | |
| T003 | `architect` | 2 | Reviews the result of T001 |

## Parallel Execution Waves

### Wave 1: {name}, {time, for example 20 to 30 min}

- **Run**: T001; T002
- **Gate**: {what must be true before the next wave starts}

### Wave 2: {name}, {time}

(the same two lines)

**Critical path**: T001, T003

**Checkpoint wave**: 5, after T018. {the reason given in tasks.md}
```

**Matrix.** `ro-classify.sh` reads it, and Build starts agents from its output.

- It is the first table in the file. One task ID in the first cell of each row: a range such as `T001-T004` leaves out the tasks in between.
- The first agent name in backticks on a row is the task's agent. Later tables name agents without backticks.
- Notes name only tasks from earlier rows. Compare the IDs with tasks.md yourself: a task without a row silently gets the agent of a row that mentions it, and nothing is checked when tasks.md has no `[RO]` task.

**Waves.** Build runs them in order, and skips a wave when all its tasks are checked off.

- One `### Wave {n}` heading for each wave, numbered from 1: `/aod.run` counts them. Every task is in exactly one wave, the one in its matrix row.
- Agents in one wave work at the same time, writers each on a copy of the repository. A task that depends on another one, or changes the same file, goes in a later wave, or to the same agent after it: `(T004, T005)`.
- A gate is something that can be checked: a suite that passes, a verdict, a file that exists.
- **On a revision**, start from the existing files. A finished task (`[X]`) keeps its row, agent and wave. A finished task without an earlier row goes in Wave 1, with the agent that fits; without `[RO]` that is never a reviewer. New tasks go in a wave that is not finished, or in a new one at the end. A task that was removed from tasks.md loses its row.

**Checkpoint.** Build runs the Architect checkpoint when wave 2 closes. The `**Checkpoint wave**:` line is there only when tasks.md has a `**Checkpoint after**:` line and its task is in wave 3 or later.

- The number is the wave of that task in the matrix.
- When the task is in wave 1 or 2, the default is as good: leave the line out and say so in your review. That is no reason to ask for changes, because Build then uses wave 2.
- When you want the checkpoint elsewhere, ask for a change to tasks.md, never only in the assignments.

## feasibility-check.md

```markdown
---
artifact: feasibility-check
feature_id: {NNN}
owner: team-lead
date: {YYYY-MM-DD}
prd_number: {NNN}
status: draft
estimate:
  planning_days: {number}
  floor_days: {number}
  ceiling_days: {number}
---

# Feasibility Check: {Feature Name}

{your timeline and feasibility review}
```

- `{NNN}` has three digits. The three values are plain numbers, such as `1.5`, with `floor_days ≤ planning_days ≤ ceiling_days`. `planning_days` is the most likely case.
- Count calendar days, weekends included, from the opening of the feature branch to delivery, also on a revision. `/aod.deliver` measures the actual duration that way. The opening date is the first line of `git log main..HEAD --reverse --format=%ai`, with the name of the default branch for `main`.
- The body says what each of the three cases assumes, what the estimate is based on, how sure you are, where the bottleneck is, and which risks could change the numbers. When the owner gave a date, say whether it can be met.
