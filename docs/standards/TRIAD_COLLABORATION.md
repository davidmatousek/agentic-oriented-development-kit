# SDLC Triad Collaboration Guide

**Version**: 2.1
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
| plan.md | PM + Architect |
| tasks.md | PM + Architect + Team-Lead |

---

## Role Responsibilities

### Product-Manager (Product Manager)

**MUST Do**:
- ✅ Define user problems and pain points
- ✅ Articulate business value and ROI
- ✅ Prioritize features based on business impact
- ✅ Own the product requirements in the PRD and spec.md
- ✅ Validate product-market fit
- ✅ Sign off on the PRD and spec.md at Define for product alignment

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
- ✅ Validate technical feasibility of product requirements on plan.md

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
- ✅ Write the feasibility check and timeline estimate at Plan (`/aod.tasks`)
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

| Tier | Define |
|------|--------|
| **Light** | PM review, no acceptance pause |
| **Standard** (default) | PM review and acceptance pause |
| **Full** | Standard plus the architect claims review for every PRD type |

Infrastructure PRDs get the architect claims review in every tier. Autonomous runs do not pause for acceptance in any tier.

### After Define

`/aod.plan` starts from the approved PRD and spec.md. The timeline is estimated at Plan: `/aod.tasks` has the team-lead write `feasibility-check.md`. The PRD's Timeline section points to that file and holds a date only when the owner gave it.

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
| **Feasibility Check** | `specs/{feature-id}/feasibility-check.md` | Tech-Lead | Plan (`/aod.tasks`) | Timeline estimate and feasibility review |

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

**Feasibility Check Template** (`specs/{feature-id}/feasibility-check.md`):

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
  floor_days: {number}      # floor_days ≤ planning_days ≤ ceiling_days
  ceiling_days: {number}
---

# Feasibility Check: {Feature Name}

**Feature**: {NNN-feature-name}
**Date**: {YYYY-MM-DD}
**Tech-Lead**: Claude (team-lead agent)

---

## Effort Estimation

**Work Streams**:
1. {Stream 1}: [effort estimate in hours/days]
2. {Stream 2}: [effort estimate]
3. {Stream 3}: [effort estimate]

**Total Effort**: [X hours/days]
**Confidence Level**: [High/Medium/Low]

---

## Agent Assignment Preview

**Agents Required**:
- {Agent 1 (e.g., devops)}: [X hours] - [tasks]
- {Agent 2 (e.g., backend)}: [Y hours] - [tasks]
- {Agent 3 (e.g., frontend)}: [Z hours] - [tasks]

**Workload Distribution**: [Balanced / {Agent} overloaded]

---

## Timeline Estimate

**Critical Path**: {Path description}
**Dependencies**: {Blocking dependencies}
**Parallel Opportunities**: {Tasks that can run concurrently}

**Realistic Timeline**:
- **Optimistic**: [X days] (all parallel, no blockers)
- **Realistic**: [Y days] (some serial, normal blockers)
- **Pessimistic**: [Z days] (dependencies delay, capacity constraints)

**Recommendation**: [Timeline range with confidence level]

---

## Risk Assessment

**Timeline Risks**:
- {Risk 1}: [likelihood/impact/mitigation]

**Capacity Risks**:
- {Risk 1}: [likelihood/impact/mitigation]

**Dependency Risks**:
- {Risk 1}: [likelihood/impact/mitigation]
```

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
- Check: Constitution Principle IX (realistic timelines)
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
- Estimate at `/aod.tasks`: "Devops agent, [X hours], high confidence"
- Result: Accurate PRD, no wasted effort

### Pattern 2: Timeline Misalignment

**Scenario**: The owner gave a 2-week date, but the estimate at `/aod.tasks` shows "4 weeks minimum".

**Triad Response**:
- Tech-Lead estimate: "4 weeks realistic, 6 weeks pessimistic"
- Owner evaluates: Business need vs capacity constraint
- Options: (A) Accept 4 weeks, (B) Reduce scope for 3 weeks: run `/aod.define #NNN --revision`, delete `plan.md` and `tasks.md`, which were approved for the old scope, then run `/aod.plan`, (C) Add resources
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
/aod.plan #NNN              # project-plan → tasks, with governance gates
```

`/aod.define` invokes the reviewers itself, and `/aod.tasks` invokes the team-lead for the estimate.

---

## FAQ

**Q: Does every PRD need full Triad review?**
A: No. At Define the PM reviews every PRD and spec.md. The Architect joins for Infrastructure PRDs and under the Full tier. The Tech-Lead does not review at Define. All three sign off on tasks.md.

**Q: When is spec.md written?**
A: In the same pass as the PRD, by `/aod.define`, from the same research.

**Q: Where is the timeline estimate?**
A: In `specs/{feature-id}/feasibility-check.md`, written at Plan by `/aod.tasks`.

**Q: How much time does the review add?**
A: The target is under 2 hours, not counting the time the owner takes to decide.

**Q: Can the review be skipped if the timeline is urgent?**
A: No. The PM review runs under every tier. The Light tier and autonomous runs skip only the acceptance pause.

**Q: How do I change the scope after accepting it?**
A: Run `/aod.define #NNN --revision`. It removes the acceptance, and the changed files are reviewed and accepted again. If plan.md and tasks.md are already approved, delete them after that and run `/aod.plan #NNN` again: they were approved for the old scope.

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

**Version**: 2.1
**Last Updated**: 2026-12-21
**Maintained By**: SDLC Triad (product-manager, architect, team-lead)
