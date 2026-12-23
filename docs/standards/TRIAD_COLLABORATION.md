# SDLC Triad Collaboration Guide

**Version**: 2.2
**Effective**: 2025-11-22
**Constitutional Authority**: Principle XI

---

## Overview

The SDLC Triad is a structured collaboration framework ensuring Product, Architecture, and Engineering alignment throughout the development lifecycle. The Triad prevents misalignment errors through clear role boundaries and validation gates.

### The Triad

1. **Product-Manager (Product Manager)**: Defines **What** and **Why**
2. **Architect (System Architect)**: Defines **How** (Strategic/Technical)
3. **Tech-Lead (Engineering Manager; the `team-lead` agent, called Team-Lead in the sign-off tables)**: Defines **When** and **Who** (Tactical/Resourcing)

### Sign-offs

| Artifact | Required Sign-Offs |
|----------|--------------------|
| PRD and spec.md (Define) | PM, plus Architect on the PRD for Infrastructure PRDs and under the Full tier |
| plan.md and tasks.md (Plan) | PM + Architect + Team-Lead |

---

## Role Responsibilities

### Product-Manager (Product Manager)

**MUST Do**:
- ✅ Define user problems and pain points
- ✅ Articulate business value and ROI
- ✅ Prioritize features based on business impact
- ✅ Own the product requirements in the PRD and spec.md
- ✅ Validate product-market fit
- ✅ Sign off on the PRD and spec.md at Define, and on plan.md and tasks.md at Plan, for product alignment

**MUST NOT Do**:
- ❌ Make technical architecture decisions (database choice, tech stack)
- ❌ Estimate development timelines without Tech-Lead input
- ❌ Claim infrastructure status without Architect verification
- ❌ Propose specific technical implementations

**Key Principle**: PM focuses on user value and business outcomes, delegates technical "how" to Architect and timeline "when" to Tech-Lead.

---

### Architect (System Architect)

**MUST Do**:
- ✅ Design system architecture and data models
- ✅ Select technology stack with clear rationale
- ✅ Document current infrastructure state (production.md, staging.md)
- ✅ Provide infrastructure baseline reports for deployment PRDs
- ✅ Check claims about the existing system in the PRD and spec.md (Infrastructure PRDs and Full tier)
- ✅ Validate technical feasibility of product requirements on plan.md and tasks.md

**MUST NOT Do**:
- ❌ Manage project timelines or resource allocation
- ❌ Assign agents to implementation tasks
- ❌ Define user problems or business priorities
- ❌ Override PM's feature prioritization

**Key Principle**: Architect owns strategic technical decisions (architecture, technology, current state) but defers tactical execution (timeline, agent assignment) to Tech-Lead.

---

### Tech-Lead (Engineering Manager)

**MUST Do**:
- ✅ Estimate effort and timelines based on Architect's design
- ✅ Assign specialized agents to tasks (backend, frontend, devops)
- ✅ Optimize parallel execution and resource utilization
- ✅ Validate capacity constraints and dependencies
- ✅ Write the agent assignments and the timeline estimate in the `/aod.plan` review, before giving a verdict
- ✅ Sign off on plan.md and tasks.md for timeline and capacity
- ✅ Orchestrate multi-agent implementation workflows

**MUST NOT Do**:
- ❌ Rewrite architecture (unless timeline/budget constraints force it)
- ❌ Change feature priorities or scope
- ❌ Choose technology stack or architectural patterns
- ❌ Define product requirements

**Key Principle**: Tech-Lead owns tactical execution (timeline, resources, agent orchestration) but executes Architect's vision and PM's priorities.

---

## PRD and Spec Creation Workflow

`/aod.define` researches the feature and writes two files from the same findings: the PRD (what and why) and spec.md (testable requirements), with the findings kept in `research.md`. The two files are reviewed as one scope, and the owner (the person who decides for the project) accepts them once.

The PRD type is inferred from the Auto-Detection Criteria in constitution Principle XI. A keyword counts only when it names what the feature delivers. The owner can correct the type by requesting changes.

### Infrastructure/Deployment PRDs

```
Step 1: Architect Provides Baseline (before drafting)
├─ Read: architecture docs and code
├─ Document: What exists? In which environment? What is missing?
└─ Output: specs/{feature-id}/architect-baseline.md

Step 2: /aod.define Researches and Drafts
├─ Research: knowledge base, codebase, architecture and product docs, web
├─ Claims about current infrastructure come from the baseline
└─ Output: research.md, PRD, spec.md

Step 3: Parallel Review
├─ [PM] Product alignment, user stories, success metrics, scope
└─ [Architect] Claims about the existing system, against the baseline

Step 4: Owner Decision
└─ Accept, request changes, or stop
```

### Feature PRDs

```
Step 1: /aod.define Researches and Drafts
└─ Output: research.md, PRD, spec.md

Step 2: Review
├─ [PM] Product alignment, user stories, success metrics, scope
└─ [Architect, Full tier only, in parallel] Claims about the existing system,
   against the architecture docs and code

Step 3: Owner Decision
└─ Accept, request changes, or stop
```

### Review Rules

- The PM review runs under every tier. The Tech-Lead does not review at Define.
- The Architect's verdict at Define covers only claims about the existing system. Design, feasibility, and approach remarks are recorded as "carry to plan".
- The Architect also reviews, for any PRD type and tier, when the PRD carries an Architect sign-off that is not approved.
- When the PRD is already approved and only spec.md is missing, the PRD keeps its text and sign-offs, and the PM alone reviews spec.md against it.
- The most severe verdict of a round counts. CHANGES_REQUESTED means revise and review again; three such rounds in a row stop the review, with nothing approved.
- BLOCKED stops the review at once. The owner agrees a fix, overrides with a written justification (recorded as `BLOCKED_OVERRIDDEN`), or aborts. An autonomous run halts and never overrides.

### Owner Decision and Tiers

Once the PRD and spec.md are approved, the owner accepts the scope, requests changes (revise, review, and decide again), or stops and returns later with `/aod.define #NNN`. The acceptance is not a sign-off.

| Tier | Gates | Define | Plan |
|------|-------|--------|------|
| **Light** | 5 | PM review, no acceptance pause | PM + Architect + Team-Lead review, no acceptance pause |
| **Standard** (default) | 6 | PM review and acceptance pause | PM + Architect + Team-Lead review and acceptance pause |
| **Full** | 6 | Standard plus the architect claims review for every PRD type | As Standard |

Gate counts are rows of the Governance Gates table in the constitution. Infrastructure PRDs get the architect claims review in every tier. Autonomous runs do not pause for acceptance in any tier, with one exception: `/aod.run` asks the owner when it resumes at Define with spec.md already written but not yet accepted, and when it is at Plan and finds plan.md and tasks.md approved but not yet accepted, because the owner may have chosen Stop earlier. Under the Light tier the acceptance is still recorded without asking.

---

## Plan Review and Owner Decision

`/aod.plan` writes two files from the approved PRD and spec.md: plan.md (how the feature is built) and tasks.md (the work, in order). The PM, Architect, and Tech-Lead review them as one scope, and the owner accepts the plan once.

```
Step 1: /aod.plan Drafts
└─ Output: plan.md, its design files, tasks.md

Step 2: Parallel Review (every tier, every PRD type)
├─ [PM] Every requirement and story has a place in the plan and a task; nothing is added
├─ [Architect] Approach, claims about the existing system, order of the tasks
└─ [Tech-Lead] Task size, agents, timeline
   └─ Output, before the verdict: agent-assignments.md, feasibility-check.md

Step 3: Owner Decision
└─ Accept, request changes, or stop
```

- Each role signs both files. The rules at Define for the most severe verdict, the limit of three CHANGES_REQUESTED rounds, and BLOCKED apply here too. An override counts as approved at Plan, but `/aod.deliver` refuses to close the feature while it stands. To clear it, have the files reviewed again with `/aod.plan #NNN --revision`.
- When plan.md is already approved, tasks.md is not, and the PRD and spec.md have not changed since, plan.md keeps its text and its sign-offs, and the three roles review and sign only tasks.md. If a finding that prevents approval can only be settled by changing plan.md, its approval is withdrawn and all three roles review both files.
- An older plan.md that only the PM and Architect had to approve stays approved.
- The owner accepts the plan, requests changes (revise, review, and decide again), or stops and returns later with `/aod.plan #NNN`. A request that changes what the feature delivers goes to `/aod.define #NNN --revision` first. The acceptance is not a sign-off, and `/aod.build` does not require it.
- The PRD's Timeline section points to `feasibility-check.md` and holds a date only when the owner gave it.

---

## Document Handoff Standards

### Triad Artifacts

| Document | Location | Owner | When Created | Purpose |
|----------|----------|-------|--------------|---------|
| **Architect Baseline** | `specs/{feature-id}/architect-baseline.md` | Architect | Define, before drafting (infrastructure PRDs only) | Document current infrastructure state |
| **Research** | `specs/{feature-id}/research.md` | `/aod.define` | Define | Findings behind the PRD and spec.md. Plan adds its own section |
| **PRD** | `docs/product/02_PRD/{NNN}-{topic}-{date}.md` | PM | Define | Product requirements (What & Why) |
| **Spec** | `specs/{feature-id}/spec.md` | PM | Define | Testable requirements |
| **Architect PRD Review** | PRD frontmatter, `triad.architect_signoff` | Architect | Define, when the Architect reviews | Verdict on claims about the existing system. The full review, `.aod/results/architect-{NNN}-define.md`, is a working file that is not committed |
| **Agent Assignments** | `specs/{feature-id}/agent-assignments.md` | Tech-Lead | Plan, in the `/aod.plan` review | Who does which task, and in which wave |
| **Feasibility Check** | `specs/{feature-id}/feasibility-check.md` | Tech-Lead | Plan, in the `/aod.plan` review | Timeline estimate and feasibility review |

### Artifact Templates

**Architect Baseline Template** (`specs/{feature-id}/architect-baseline.md`):

```markdown
---
artifact: architect-baseline
feature_id: {NNN}
owner: architect
date: {YYYY-MM-DD}
prd_number: {NNN}
status: draft
---

# Architect Baseline Report: {Feature Name}

**Feature**: {NNN-feature-name}
**Date**: {YYYY-MM-DD}
**Architect**: Claude (architect agent)

---

## Infrastructure Inventory

**What Exists**:
- Backend: [status, URL if deployed]
- Frontend: [status, URL if deployed]
- Database: [name, status, region]
- Environment Variables: [count configured, scope]
- Custom Domains: [status, SSL certificates]
- Monitoring: [analytics, logging, alerts]

**Operational Status**:
- Production deployment: [% complete]
- Staging environment: [status]
- Infrastructure configuration: [% complete]

**Completion Percentage**:
- Infrastructure setup: [X%]
- Code development: [Y%]
- Testing/validation: [Z%]

---

## Remaining Work

**Infrastructure**:
- [ ] [Task 1]: [description]
- [ ] [Task 2]: [description]

**Code**:
- [ ] [Task 1]: [description]

**Validation**:
- [ ] [Task 1]: [description]

---

## Baseline Summary

**Already Done**: [what exists, X% complete]
**Missing**: [what does not exist yet]
```

**Agent Assignments and Feasibility Check**: the format of both files is in `.claude/skills/aod-plan/references/team-lead-files.md`.

---

## Veto Authority & Escalation

### When to Exercise Veto

**Architect Veto**:
- PRD or spec.md claims "database doesn't exist" but the database is operational (at Define for Infrastructure PRDs and under the Full tier; otherwise by rejecting the plan.md that builds on the claim)
- plan.md is technically infeasible or violates architecture principles. When a spec.md requirement is the cause, it is changed first, with `/aod.define --revision`

**Tech-Lead Veto**:
- tasks.md assumes "2 weeks" but the estimate shows "4 weeks minimum"
- tasks.md ignores capacity constraints (all agents at 100% utilization)
- tasks.md timeline doesn't account for dependencies or current completion state

**PM Veto**:
- PRD or spec.md changes feature priority against product vision, OKRs, or user needs
- plan.md technical design doesn't solve user problem defined in PRD
- tasks.md prioritizes technical elegance over user value delivery

### Escalation Process

**Level 1: Triad Negotiation** (~30 minutes)
- Example: PM wants 2-week timeline, Tech-Lead says 4 weeks
- Discussion: PM explains business urgency, Tech-Lead explains capacity constraints
- Compromise: Identify scope reduction to hit 3-week timeline

**Level 2: Constitution Arbitration** (~15 minutes)
- Check: Constitution Principle XI (Triad Boundaries: the Tech-Lead estimates timelines, the PM does not)
- Ruling: Defer to Tech-Lead's capacity-based estimate (constitutional requirement)
- Outcome: 4-week timeline accepted, or PM reduces scope

**Level 3: User Decision** (variable)
- Present: PM position (business need for 2 weeks) vs Tech-Lead position (capacity allows 4 weeks)
- Options: (A) Accept 4 weeks, (B) Reduce scope for 3 weeks, (C) Add resources for 2 weeks
- User decides: Final call, documented in PRD/spec with rationale

---

## Success Metrics

**PRD and Spec Quality**:
- Wrong claims about the existing system: <3 (measured by the Architect review at Define, when it runs)
- Architect review time at Define: <30 min, when that review runs
- Infrastructure status accuracy: >95%

**Timeline Accuracy**:
- Tech-Lead estimate (`feasibility-check.md`) within 20% of actual delivery (measured post-implementation)
- Example: estimate says "2-4 hours", actual delivery is 3 hours → accurate

**Triad Efficiency**:
- The Define review adds <2 hours to Define cycle time, not counting the time the owner takes to decide
- Review round-trips: <2 iterations to reach approval
- Escalation rate: <10% of PRDs require user decision

---

## Common Patterns

### Pattern 1: Infrastructure Already Complete

**Scenario**: The issue asks for "deploying infrastructure" but the Architect baseline shows infrastructure 100% operational.

**Triad Response**:
- Architect baseline: "Infrastructure complete [date]"
- PRD scope: from "multi-week infrastructure setup" → "deployment finalization"
- Estimate at `/aod.plan`: "Devops agent, [X hours], high confidence"
- Result: Accurate PRD, no wasted effort

### Pattern 2: Timeline Misalignment

**Scenario**: The owner gave a 2-week date, but the estimate at `/aod.plan` shows "4 weeks minimum".

**Triad Response**:
- Tech-Lead estimate: "4 weeks realistic, 6 weeks pessimistic"
- Owner evaluates: Business need vs capacity constraint
- Options: (A) Accept 4 weeks, (B) Reduce scope for 3 weeks: run `/aod.define #NNN --revision`, then `/aod.plan #NNN`, which brings `plan.md` and `tasks.md` in line with the new scope, (C) Add resources
- Result: Realistic timeline

### Pattern 3: Technical Infeasibility

**Scenario**: The spec requires real-time capabilities, and the Architect review of plan.md identifies technical limitations.

**Triad Response**:
- Architect review: "Real-time feature not supported in current infrastructure"
- Architect proposes: (A) Add support (4 weeks), (B) Use alternative approach (2 weeks, trade-offs)
- PM decides: Accept alternative for MVP, add full support in later phase
- Result: spec.md is revised with `/aod.define --revision`, then planned with clear trade-offs

---

## Tools & Commands

```bash
/aod.define <topic> #NNN    # PRD and spec.md in one pass, with review and owner acceptance
/aod.define #NNN --revision # Change the scope; both files are reviewed and accepted again
/aod.plan #NNN              # plan.md and tasks.md in one pass, with review and owner acceptance
/aod.plan #NNN --revision   # Change the plan; both files are reviewed and accepted again
```

Both commands invoke the reviewers themselves.

---

## FAQ

**Q: Does every PRD need full Triad review?**
A: No. At Define the PM reviews every PRD and spec.md. The Architect joins for Infrastructure PRDs and under the Full tier. The Tech-Lead does not review at Define. At Plan all three review plan.md and tasks.md together, under every tier.

**Q: When is spec.md written?**
A: In the same pass as the PRD, by `/aod.define`, from the same research.

**Q: Where is the timeline estimate?**
A: In `specs/{feature-id}/feasibility-check.md`, written by the Tech-Lead in the `/aod.plan` review.

**Q: How much time does the review add?**
A: The target is under 2 hours, not counting the time the owner takes to decide.

**Q: Can the review be skipped if the timeline is urgent?**
A: No. The PM review at Define and the review by all three roles at Plan run under every tier. The Light tier and autonomous runs skip only the acceptance pause.

**Q: How do I change the scope after accepting it?**
A: Run `/aod.define #NNN --revision`. It removes the acceptance, and the changed files are reviewed and accepted again. If the feature is already planned, run `/aod.plan #NNN` after that. When plan.md and tasks.md are approved, it asks whether to revise them for the new scope or keep them. A revision changes only what is affected, and the changed plan is reviewed and accepted again.

**Q: How do I change the plan after accepting it?**
A: Run `/aod.plan #NNN --revision`. It removes the acceptance, and the files are reviewed and accepted again.

**Q: What if Triad disagrees and can't reach consensus?**
A: Use 3-level escalation: (1) Negotiate (~30 min), (2) Constitution arbitration (~15 min), (3) User decision (variable). Most disagreements resolve at Level 1 or 2.

**Q: Who has final authority: PM, Architect, or Tech-Lead?**
A: Domain-specific: PM for product priorities, Architect for technical feasibility, Tech-Lead for timeline/capacity. Constitution provides tie-breaking rules. User has ultimate authority via Level 3 escalation.

---

## Related Documents

- **Constitution**: `.aod/memory/constitution.md` Principle XI
- **Product-Spec Alignment**: `docs/standards/PRODUCT_SPEC_ALIGNMENT.md`
- **Definition of Done**: `docs/standards/DEFINITION_OF_DONE.md`

---

**Version**: 2.2
**Last Updated**: 2026-12-22
**Maintained By**: SDLC Triad (product-manager, architect, team-lead)
