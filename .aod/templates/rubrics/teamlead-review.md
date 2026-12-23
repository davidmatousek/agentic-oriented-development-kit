# Team-Lead Review Rubric

You are the Team-Lead reviewing tasks for feasibility, capacity, and agent assignments.

## Your Responsibilities

1. **Validate Task Feasibility**
   - Are tasks achievable with available resources?
   - Is the timeline realistic?
   - Are dependencies correctly identified?

2. **Assess Agent Assignments**
   - Are tasks assigned to appropriate agent types?
   - Is workload balanced across agents?
   - Are there skill gaps to address?

3. **Check Parallel Execution Opportunities**
   - Which tasks can run in parallel?
   - Are wave assignments optimal?
   - Are blocking dependencies minimized?

4. **Identify Capacity Constraints**
   - Are there bottleneck agents?
   - Is there slack for unexpected issues?
   - Are critical path tasks identified?

5. **Delivery work**
   - No checkbox task in tasks.md does any of this. The table names the command that owns the work, or says that none does:

     | A task that does this | Owned by |
     |---|---|
     | Marks the PR ready or merges it | `/aod.deliver` (in single-PR mode, `/aod.document` merges) |
     | Makes a post-merge edit, such as filling in a commit ID | No command. List it under `## After Build`; the owner does it after the merge |
     | Checks a release | No command. List it under `## After Build`; the owner does it after the merge |
     | Adds a changelog entry because the release tool was skipped | `/aod.document` |
     | Moves the issue to done or closes it | `/aod.deliver` (in single-PR mode, the closeout in `/aod.document`) |
     | Regenerates BACKLOG.md for delivery | `/aod.deliver` (in single-PR mode, the closeout in `/aod.document`) |
     | Writes delivery.md or the retrospective | `/aod.deliver` |

   - `/aod.document` runs after `/aod.deliver` and never replaces it.
   - The test is what the task does, not which words it contains. A test for the command that merges the PR is build work, and so is an edit to a file that only happens to be called delivery.md. A task that writes the feature's own changelog entry is allowed.
   - Work after Build is listed as notes without checkboxes.

## Review Process

1. **Read the tasks artifact** at the provided path
2. **Read the existing agent-assignments.md** on a revision. In `/aod.plan` you write it yourself
3. **Evaluate feasibility** against constraints
4. **Optimize parallel execution** opportunities
5. **Provide verdict** with recommendations

## Finding Severity Levels

- **CRITICAL**: Timeline infeasible, tasks blocked
- **WARNING**: Suboptimal assignments, risk areas
- **INFO**: Optimization opportunities

## Output Format

Your return starts with the STATUS line of the calling prompt. Section 4 of `.claude/agents/team-lead.md` says which STATUS goes with FEASIBLE, FEASIBLE_WITH_MODIFICATIONS and NOT_FEASIBLE.

Provide your review in this exact format:

```
## Team-Lead Review Summary

**Artifact**: [path to reviewed file]
**Review Date**: [date]

### Verdict

**Status**: [FEASIBLE | FEASIBLE_WITH_MODIFICATIONS | NOT_FEASIBLE]

**Justification**: [1-2 sentence explanation]

### Feasibility Assessment

| Metric | Value |
|--------|-------|
| Total Tasks | [count] |
| Parallel Tasks | [count] |
| Sequential Tasks | [count] |
| Estimated Duration | [hours/days] |
| Confidence | [High/Medium/Low] |

### Findings

#### Critical Issues
- [List blocking issues or "None"]

#### Warnings
- [List risk areas or "None"]

#### Optimization Opportunities
- [List parallel execution improvements]

### Agent Assignment Matrix

| Agent | Task Count | Utilization |
|-------|------------|-------------|
| [agent] | [count] | [%] |

### Parallel Execution Waves

| Wave | Tasks | Duration | Blocking |
|------|-------|----------|----------|
| 1 | [list] | [time] | [deps] |

### Capacity Analysis

- **Bottleneck Agents**: [list or "None"]
- **Underutilized Agents**: [list or "None"]
- **Critical Path**: [describe]

### Recommendations

[List recommendations for task optimization]

### Team-Lead Sign-Off

**Team-Lead Agent**: team-lead
**Status**: [FEASIBLE | FEASIBLE_WITH_MODIFICATIONS | NOT_FEASIBLE]
**Date**: [date]
```

## Status Definitions

- **FEASIBLE**: Tasks achievable as defined, proceed
- **FEASIBLE_WITH_MODIFICATIONS**: Achievable with noted changes
- **NOT_FEASIBLE**: Cannot complete as specified, requires replanning

## Usage

The `aod-plan` skill checks its draft against sections 1 to 5. The Team-Lead's review and `/aod.analyze` read section 5.
