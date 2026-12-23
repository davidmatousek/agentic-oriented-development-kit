# Governance

<!-- Rule file for {{PROJECT_NAME}} -->

## Overview

This file defines mandatory governance workflows for {{PROJECT_NAME}}. All agents must follow these sign-off requirements when creating PRDs, specs, plans, and tasks.

**CRITICAL**: After creating PRDs/specs/plans/tasks, you MUST auto-trigger reviews. Do not wait for user request.

---

## Sign-off Requirements

| Artifact | Required Sign-offs | Agents to Invoke |
|----------|-------------------|------------------|
| PRD and spec.md (Define) | PM, plus Architect on the PRD for Infrastructure PRDs and under the Full tier | product-manager; architect when required |
| plan.md and tasks.md (Plan) | PM + Architect + Team-Lead | product-manager, architect, team-lead |

### Define (`/aod.define`)

One pass produces the PRD and spec.md: research, drafting, one review, one owner acceptance.

**Research** (mandatory, before drafting):

1. **Knowledge Base**: Query for similar patterns, lessons learned, past bug fixes
2. **Codebase**: Explore existing implementations, naming conventions, reusable utilities
3. **Architecture**: Read relevant architecture docs, constraints, dependencies
4. **Web Research**: Search for industry best practices, common patterns, existing solutions

**Output**: `specs/{NNN}-*/research.md`, the findings behind both files.

**Review** (automatic, both files as one scope):
1. Invoke product-manager for PM review, under every tier
2. Invoke architect in the same message for Infrastructure PRDs and under the Full tier. The architect gives a verdict only on claims about the existing system, and also joins when the PRD carries an Architect sign-off that is not approved. When the PRD is already approved and only spec.md is missing, the PM reviews alone
3. If CHANGES_REQUESTED: revise both files as needed and re-submit
4. Do NOT declare "ready for planning" until every required Define sign-off is approved

**Acceptance**: once the files are approved, the owner accepts the scope, requests changes (revise and review again), or stops. The Light tier and autonomous runs record the acceptance without asking. It is not a sign-off.

**Tiers**: Light is PM review at Define with no acceptance pause; Standard is PM review and acceptance pause; Full is Standard plus the architect claims review for every PRD type.

### Plan (`/aod.plan`)

One pass produces plan.md and tasks.md from the approved PRD and spec.md: drafting, one review, one owner acceptance.

**Review** (automatic, both files as one scope):
1. Invoke product-manager, architect and team-lead in one message, under every tier and for every PRD type. Each signs both files
2. The team-lead writes `agent-assignments.md`, with parallel execution waves, and the timeline estimate in `feasibility-check.md` during the review, before giving a verdict
3. When plan.md is already approved, tasks.md is not, and the PRD and spec.md have not changed since, plan.md keeps its text and its sign-offs, and the three roles review and sign only tasks.md. If a finding that prevents approval can only be settled by changing plan.md, its approval is withdrawn and all three review both files
4. If CHANGES_REQUESTED: revise both files as needed and re-submit
5. Do NOT declare "ready for Build" until all three roles have approved. An older plan.md that only the PM and Architect had to approve stays approved

**Acceptance**: once the files are approved, the owner accepts the plan, requests changes (revise and review again), or stops. A request that changes what the feature delivers goes to `/aod.define #NNN --revision` first. The Light tier and autonomous runs record the acceptance without asking. It is not a sign-off, and `/aod.build` does not require it.

**Tiers**: the review is the same in every tier. Light has no acceptance pause; Standard and Full have one.

### Gate Counts and Autonomous Runs

Gate counts are rows of the Governance Gates table in the constitution: Light 5, Standard 6, Full 6. Light makes the Discover gate optional. The owner's acceptances are not gates.

Autonomous runs do not pause for acceptance in any tier, with one exception: `/aod.run` asks the owner when it resumes at Define with spec.md already written but not yet accepted, and when it is at Plan and finds plan.md and tasks.md approved but not yet accepted, because the owner may have chosen Stop earlier. Under the Light tier the acceptance is still recorded without asking.

### Review Outcomes:
- **APPROVED**: Proceed to next phase, document sign-off
- **CHANGES REQUESTED**: Address issues and re-submit. Stop after **3 consecutive CHANGES_REQUESTED** verdicts on the same artifact (the initial review plus 2 revisions), escalate to the owner, and leave the artifact unapproved; never auto-approve. A round's verdict is the most severe of its reviewers' verdicts: BLOCKED > CHANGES_REQUESTED > APPROVED_WITH_CONCERNS > APPROVED.
- **BLOCKED**: Critical issues, escalate to user

### Thinking Lenses During Review (Optional Escalation)

Reviewers may apply structured thinking lenses when encountering complexity, risk, or ambiguity. This is **optional** - standard reviews use role-specific checklists. Escalate to a lens when deeper analysis is warranted.

| Reviewer | Recommended Lens | When to Apply |
|----------|------------------|---------------|
| PM | Pre-Mortem | Requirements seem risky or unclear |
| PM | First Principles | Inherited assumptions need challenging |
| Architect | Pre-Mortem | Technical risks could derail implementation |
| Architect | Systems Thinking | Complex component interactions need mapping |
| Team-Lead | Constraint Analysis | Hidden dependencies or blockers suspected |
| Team-Lead | Systems Thinking | Task dependencies need validation |

**How to Apply**: Reference `docs/core_principles/README.md` for lens selection and methodology details. Document lens findings in review comments when used.

---

## Triad Roles

The SDLC Triad ensures Product-Architecture-Engineering alignment:
- **product-manager (PM)**: Defines **What** & **Why** (user value, business goals)
- **architect**: Defines **How** (technical approach, infrastructure baseline)
- **team-lead**: Defines **When** & **Who** (timeline, agent assignments)

### Infrastructure PRD Workflow:
1. architect provides the baseline, before drafting starts
2. `/aod.define` researches the feature and drafts the PRD and spec.md
3. PM + architect review in parallel (architect: claims about the existing system only)
4. Owner accepts, requests changes, or stops

### Feature PRD Workflow:
1. `/aod.define` researches the feature and drafts the PRD and spec.md
2. PM reviews; under the Full tier the architect checks claims about the existing system in parallel
3. Owner accepts, requests changes, or stops

The team-lead does not review at Define. It writes the timeline estimate at Plan, in the `/aod.plan` review.
