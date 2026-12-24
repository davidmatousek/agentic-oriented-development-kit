<!--
  Sync Impact Report
  ==================
  Version change: 1.2.0 -> 1.3.0 (MINOR), 2026-12-23, issue #213

  Reason: /aod.build reviewed the same code several times. It now has one Architect checkpoint and
  one final review of the whole branch.

  What changes in practice:
  - Architect: has one checkpoint during Build, in every tier. Before, checkpoints came at several
    waves, not all of them blocking, and the Architect also took part in the final review.
  - Final review: the code-reviewer reviews the whole branch, whatever files changed. The
    security-analyst joins for every security-relevant change: code, scripts, hooks, CI files,
    dependency files, permissions or settings, auth or secrets handling, or prompt files. That is
    most builds. Before, the code-reviewer came only for code files, and the security-analyst only
    for changes to auth or secrets.
  - Rejections: after three in a row, or when a reviewer blocks, the owner decides: fix, override
    with a written reason, or stop. An autonomous run halts instead. Before, Build had no limit and
    no override for its reviews.
  - Removed from /aod.build: the Security Scan step and the Economy Gate. The final review covers
    security, and code that is more than the task needs. /security stays for use on demand.
  - Pull requests (Principle IX): was a passed security scan, is now a passed security review. For a
    feature, that is the final review: approved, or overridden by the owner.
  - Features in the middle of Build: run /aod.build. An approved Architect checkpoint of wave 2 or
    later counts if its report is still in .aod/results/ and no later checkpoint was rejected.
    Otherwise the checkpoint runs after wave 2, or at once when wave 2 is already done.

  What does not change: the sign-offs, the vetoes, the tiers, and the gate counts (Light 5,
  Standard 6, Full 6). Build is still one gate, and it is on in every tier.

  Modified. Search your own file for the old wording:
  - IX, Pull Request Requirements: "Security scan passes (no vulnerabilities)". If your own CI runs
    a security scanner, keep your line and add the new one
  - X, Enforcement: "PRs without PM and Architect approval are blocked from merge". It now names the
    sign-offs it means. None is added or dropped
  - AOD Lifecycle Model, Delivery Phase table: "Implement tasks with Architect checkpoints"
  - AOD Lifecycle Model, Governance Gates: "Gates are Triad approval checkpoints", and the table
    row that starts with "Build (continuous)"
  - AOD Lifecycle Model, Invariants: "Architect build checkpoints"

  Added: the paragraph "The Build gate", directly above the Invariants, and the row "Build Review" in
  XI, Document Storage Standards
  Removed sections: none

  Applying this by hand to your own constitution: keep your governance tier setting, raise your own
  version by one MINOR step, and set Last Amended to the day you apply it. If you have not applied
  the changes from 1.0.0 to 1.1.0 (issue #211) and from 1.1.0 to 1.2.0 (issue #212) yet, apply those
  first, in this order. The release notes for all three are in docs/guides/DOWNSTREAM_UPDATE.md.
-->

<!--
  Template Instructions
  =====================
  This constitution template is part of the Agentic Oriented Development Kit (AOD Kit).

  To customize for your project:
  1. Replace all {{PROJECT_NAME}} with your project name
  2. Replace {{PROJECT_DESCRIPTION}} with your project description
  3. Replace {{TECH_STACK_*}} placeholders with your technology choices
  4. Review and customize System Architecture Constraints section
  5. Update versioning to 1.0.0 when first deploying

  DO NOT modify:
  - Core Principles (I-XI) - These are universal governance rules
  - Triad Collaboration framework - This is the core workflow
  - Amendment Process - This ensures constitution stability
-->

# {{PROJECT_NAME}} Constitution

## Core Principles

### I. General-Purpose Architecture

{{PROJECT_NAME}} MUST be domain-agnostic and work with any agent-based development workflow. The platform SHALL NOT contain security-specific, domain-specific, or use-case-specific logic in core components.

**Rationale**: As a standalone SaaS platform, {{PROJECT_NAME}} must serve diverse projects across industries. Domain-specific features limit adoption and create maintenance burden.

**Requirements**:
- Core API endpoints are use-case neutral (tasks, knowledge, strategy)
- No hardcoded assumptions about project types or domains
- Extensibility through configuration, not code modifications
- Documentation uses generic examples applicable across domains

### II. API-First Design

All functionality MUST be accessible via RESTful API before any UI or MCP interface is implemented. API contracts are the source of truth for system capabilities.

**Rationale**: API-first ensures consistency across interfaces (web UI, MCP, CLI) and enables programmatic integration. This principle prevents UI-driven design that creates backend retrofitting.

**Requirements**:
- OpenAPI/Swagger specification maintained for all endpoints
- API versioning follows semantic versioning (v1, v2, etc.)
- Breaking changes require new API version, not in-place modifications
- MCP tools and web UI are thin clients over the same API layer
- All state mutations go through API (no direct database access from clients)

### III. Backward Compatibility (NON-NEGOTIABLE)

The system MUST maintain 100% backward compatibility with local Triad `.aod/` file workflows. Agents can always fall back to local files if the cloud service is unavailable.

**Rationale**: Forced migrations create adoption barriers and single points of failure. Local-first fallback ensures developers are never blocked by network issues or service outages.

**Requirements**:
- MCP server detects service availability and falls back gracefully
- Local `.aod/` files remain valid and usable without modification
- Migration from local to cloud is opt-in, never forced
- Import/export tools support bidirectional sync
- No data loss when switching between local and cloud modes

### IV. Concurrency & Data Integrity

All state transitions MUST be atomic with ACID guarantees. Task locking prevents race conditions. Lock expiration prevents deadlocks from crashed agents.

**Rationale**: Multi-agent workflows are the core value proposition. Without robust concurrency control, the platform fails its primary purpose.

**Requirements**:
- Optimistic locking with `locked_until` timestamp for tasks
- Lock timeout defaults to 10 minutes, configurable per project
- Database transactions ensure atomicity of state changes
- Clear error messages when lock conflicts occur (include holder identity)
- Audit logging for all state transitions (debugging and compliance)
- No manual locks - all locks managed by system with automatic expiration

### V. Privacy & Data Isolation

Project data MUST be isolated per user/organization with strict access controls. Vector embeddings and knowledge base content are encrypted at rest.

**Rationale**: SaaS platforms handle sensitive intellectual property. Security breaches destroy trust and violate legal compliance requirements.

**Requirements**:
- Row-level security enforced at database layer
- API authentication required for all endpoints (JWT tokens)
- API keys are rotatable and revocable
- Vector embeddings encrypted at rest (AES-256 or equivalent)
- Rate limiting per user (default: 100 requests/minute)
- No cross-project data leakage in search results or API responses
- Audit logs for access and modifications

### VI. Testing Excellence

Testing is MANDATORY for {{PROJECT_NAME}}. All features MUST have corresponding test coverage before being marked as complete.

**Rationale**: As a SaaS platform managing critical development workflows, reliability and correctness are non-negotiable. Comprehensive testing builds user trust and prevents regressions.

**Requirements**:
- **Unit Tests**: Required for all business logic (minimum 80% coverage)
- **Integration Tests**: Required for API endpoints, MCP tools, and database operations
- **End-to-End Tests**: Required for critical user workflows (task claiming, knowledge search, multi-agent coordination)
- **Performance Tests**: Required for concurrency scenarios, vector search, and API response times
- **Test-First Development**: Tests written BEFORE implementation for core features
- **Contract Testing**: Required for all API endpoints and MCP protocol compliance
- **Continuous Testing**: All tests run in CI/CD pipeline; failing tests block merges

**Testing Framework**:
- Test frameworks appropriate to technology stack (Jest, Pytest, Playwright, etc.)
- Test execution documented in project README
- Test results visible in CI/CD pipeline
- Performance benchmarks tracked over time

### VII. Definition of Done (NON-NEGOTIABLE)

Every feature and deliverable MUST complete all validation steps before being marked as "DELIVERED". This is a constitutional mandate that cannot be bypassed.

**Rationale**: Three-step validation ensures production-ready quality, real-world usability, and actual user value delivery. It prevents premature completion declarations and ensures reliable deployments.

**Non-Negotiable Validation Steps**:
1. **✅ Pushed to Production** - Feature deployed and operational in production environment
2. **✅ Tested** - All automated tests pass (unit, integration, E2E, performance)
3. **✅ User Validated** - Real-world usage confirmed working by actual users or stakeholders

**Quality Gates**:
- No feature marked complete until all DoD steps verified
- Test coverage meets minimum thresholds (80% for unit tests)
- User acceptance required for all customer-facing functionality
- Performance requirements met (API <500ms, search <2s)
- Documentation updated and accurate

**Enforcement**:
- See `docs/standards/DEFINITION_OF_DONE.md` for detailed validation procedures
- Features that skip any step MUST be reverted to in-progress status
- DoD checklist required in all PRs for feature work

**Exceptions**:
- Documentation-only changes may not require production deployment
- Architecture/planning phases validated through implementation phases
- Infrastructure changes validated through smoke tests and monitoring

### VIII. Observability & Root Cause Analysis

All complex work and debugging sessions MUST capture learnings and patterns for institutional knowledge. Root cause analysis prevents surface-level fixes.

**Rationale**: Observability ensures rapid issue resolution, captures organizational learning, and prevents repeated mistakes. Root cause analysis addresses underlying problems rather than symptoms.

**Requirements**:
- **Five Whys Methodology**: ALWAYS use Five Whys Root Cause Analysis for complex issues (see `docs/core_principles/01-FIVE_WHYS_METHODOLOGY.md`)
- **Structured Logging**: Required for all critical operations (API requests, task state changes, lock operations, search queries)
- **Health Checks**: Required for all services (API `/health` endpoint, MCP server status, database connectivity)
- **Performance Monitoring**: Track API response times, search latency, concurrent agent metrics
- **Error Tracking**: Comprehensive error handling with automatic retry mechanisms and graceful degradation
- **Audit Logging**: All state transitions logged for debugging and compliance

**Error Handling Standards**:
- Graceful degradation when services unavailable (fallback to local files)
- Clear, actionable error messages for users and agents
- Rate limiting with appropriate backoff strategies
- Automated alerting for system health issues

**Knowledge Capture**:
- Document root cause analyses in project documentation
- Capture patterns and solutions for future reference
- Share learnings across team through PRs and retrospectives

### IX. Git Workflow & Feature Branching (NON-NEGOTIABLE)

ALL development work MUST use feature branches. Direct commits to main branch are STRICTLY PROHIBITED.

**Rationale**: Feature branch workflow prevents accidental main branch corruption, enables code review, maintains development history for debugging and auditing, and supports multi-agent collaboration.

**Non-Negotiable Rules**:
- ALWAYS use feature branches: `git checkout -b NNN-feature-name`
- NEVER commit directly to main branch
- ALWAYS create PR (Pull Request) for review before merge
- Branch naming: `NNN-descriptive-name` (e.g., `001-task-locking-api`)
- NEVER run destructive git commands (force push, hard reset) without explicit user request
- NEVER skip hooks (--no-verify, --no-gpg-sign) without explicit user request

**Commit Standards**:
- Follow conventional commit format: `type(scope): description`
  - Types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `chore`
  - Scopes: `api`, `mcp`, `database`, `auth`, `ui`, `infra`, `test`
- Include descriptive commit body explaining "why" not "what"
- Reference related issues: `Closes #123` or `Fixes #456`
- Include agent co-authorship: `Co-Authored-By: Agent <agent@{{PROJECT_NAME}}>`
- Run `git status` before and after commits to verify changes

**Pull Request Requirements**:
- Title follows convention: `type(scope): description`
- Description explains objective, changes, testing, and validation
- All automated tests pass (CI/CD pipeline)
- Code review approval required (minimum 1 reviewer)
- Constitution compliance verified
- Security review passed. For a feature, this is the final review in `/aod.build` by the code-reviewer and, for a security-relevant change, the security-analyst: approved, or overridden by the owner with a written reason. For any other pull request, the code review covers security
- Documentation updated if applicable

**Branch Protection**:
- Main branch requires PR reviews before merge
- All CI/CD status checks must pass
- Branches must be up to date before merging
- Enforce code review from CODEOWNERS for critical paths

**Reference**: See `docs/standards/GIT_WORKFLOW.md` for detailed git workflow guidance

### X. Product-Spec Alignment & Architecture Review (NON-NEGOTIABLE)

Every Triad artifact MUST have its required sign-offs before the next step uses it:

| Artifact | Required Sign-Offs |
|----------|--------------------|
| PRD and spec.md (Define) | PM, plus Architect on the PRD for Infrastructure PRDs and under the Full tier |
| plan.md and tasks.md (Plan) | PM + Architect + Team-Lead |

One exception: an older plan.md that only the PM and Architect had to approve stays approved (see Validation Gates in Principle XI).

1. **Product Manager (product-manager)** validates product alignment and user value
2. **Architect** validates technical soundness and architectural consistency; at Define, only the claims about the existing system
3. **Team-Lead (team-lead)** validates timeline, capacity, and agent assignments

Product artifacts in docs/product/ are the strategic foundation, and project architecture in docs/architecture/ is the technical foundation that specifications must serve.

**Rationale**:
- **Product Alignment**: Technical excellence without product alignment wastes resources building the wrong solution. The Product Manager ensures every feature serves user needs, supports strategic objectives, and delivers measurable value.
- **Architecture Review**: Sound product strategy without technical consistency creates fragmented systems. The Architect ensures every technical decision aligns with project architecture, maintains system integrity, and avoids technical debt.

**Non-Negotiable Requirements**:
- ALWAYS create the PRD and spec.md with `/aod.define`; NEVER create spec.md without a PRD
- ALWAYS validate spec.md aligns with product vision, OKRs, and user stories
- ALWAYS get PM sign-off on the PRD and spec.md at Define, under every tier, before creating plan.md
- ALWAYS get Architect sign-off on the PRD at Define for Infrastructure PRDs and under the Full tier
- ALWAYS get PM sign-off on plan.md and tasks.md before implementation begins
- ALWAYS get Architect sign-off on plan.md and tasks.md, for technical decisions, architecture alignment, and implementation approach, before implementation begins
- ALWAYS get Team-Lead sign-off on plan.md and tasks.md, for timeline and capacity, before implementation begins (one exception for an older plan.md: see Validation Gates in Principle XI)
- NEVER implement features without documented product context
- NEVER implement technical designs that violate project architecture

**Product Manager Authority**:

The Product Manager (product-manager) has **VETO AUTHORITY** over:
1. **PRD and Spec Approval**: Can reject a PRD or spec.md that doesn't align with product vision
2. **Plan Approval**: Can reject plan.md that doesn't fit roadmap or user value
3. **Task Prioritization**: Can reorder tasks.md to align with product priorities

**Architect Authority**:

The Architect has **VETO AUTHORITY** over:
1. **Plan Approval**: Can reject plan.md that violates project architecture or creates technical debt
2. **Technical Decisions**: Can require alternative approaches that maintain architectural consistency
3. **Task Implementation**: Can reject tasks.md that uses inappropriate patterns or technologies
4. **Claims About the Existing System**: Can reject a PRD or spec.md that gets the existing system wrong, at Define for Infrastructure PRDs and under the Full tier. For other PRDs, can reject the plan.md that builds on the wrong claim; the PRD and spec.md are then corrected with `/aod.define --revision`

**Collaborative Decision-Making**:

When PM and Architect disagree:
- PM has final authority on **WHAT** to build and **WHY** (product decisions)
- Architect has final authority on **HOW** to build it (technical decisions)
- If conflict persists, escalate to project lead with both perspectives documented

**Required Sign-Off Checklist**:

Before implementation, PM validates:

```markdown
## Product Manager Sign-Off

### Vision Alignment
- [ ] Aligns with product vision (docs/product/01_Product_Vision/product-vision.md)
- [ ] Serves target user needs (docs/product/01_Product_Vision/target-users.md)
- [ ] Fits competitive positioning (docs/product/01_Product_Vision/competitive-landscape.md)

### Strategic Alignment
- [ ] Supports current quarter OKRs (docs/product/06_OKRs/)
- [ ] Fits phase roadmap timeline (docs/product/03_Product_Roadmap/)
- [ ] Delivers on user stories (docs/product/05_User_Stories/)

### Quality Standards
- [ ] Problem statement is clear and user-focused
- [ ] Success metrics are measurable
- [ ] Scope is well-defined with clear boundaries
- [ ] Dependencies are identified and documented
- [ ] Technical constraints are realistic

### Documentation Standards
- [ ] spec.md has clear user value proposition
- [ ] plan.md references relevant product docs
- [ ] tasks.md prioritization aligns with product priorities
- [ ] All artifacts reference source PRD

**PM Approval**: [Name] - [Date]
**Status**: [✅ Approved / 🟡 Approved with Comments / ❌ Rejected]
**Comments**: [Any concerns, recommendations, or context]
```

Before implementation, Architect validates (for plan.md and tasks.md):

```markdown
## Architect Review

### Architecture Alignment
- [ ] Aligns with project architecture (docs/architecture/README.md)
- [ ] Follows established patterns and conventions
- [ ] Maintains system boundaries and interfaces
- [ ] Respects architectural constraints

### Technical Soundness
- [ ] Technical approach is feasible and appropriate
- [ ] Technology choices align with project stack
- [ ] No unnecessary complexity or over-engineering
- [ ] Avoids known anti-patterns

### System Integrity
- [ ] Doesn't introduce technical debt
- [ ] Maintains separation of concerns
- [ ] Preserves API contracts and interfaces
- [ ] Considers backward compatibility

### Implementation Approach
- [ ] Tasks use appropriate design patterns
- [ ] Database schema changes are reversible
- [ ] Performance implications considered
- [ ] Security implications addressed

**Architect Approval**: [Name] - [Date]
**Status**: [✅ Approved / 🟡 Approved with Comments / ❌ Rejected]
**Technical Notes**: [Architecture considerations, alternatives considered, trade-offs]
```

**Veto Process**:

When PM exercises veto:

```markdown
## Product Manager Veto - [Date]

**Artifact**: [PRD / spec.md / plan.md / tasks.md]
**Reason**: [Clear explanation of misalignment]

### Required Changes:
1. [Specific change needed]
2. [Specific change needed]
3. [Specific change needed]

### Rationale:
[Explain how changes restore product alignment]

### References:
- [Link to product vision / OKRs / roadmap / user stories]

**Resubmit After**: [Changes are made]
```

When Architect exercises veto:

```markdown
## Architect Veto - [Date]

**Artifact**: [PRD or spec.md (claims about the existing system) / plan.md / tasks.md]
**Reason**: [Clear explanation of architectural violation or technical concern]

### Required Changes:
1. [Specific technical change needed]
2. [Specific architectural alignment needed]
3. [Specific pattern or approach to use instead]

### Rationale:
[Explain how changes maintain architectural integrity]

**Architecture Violations**:
- [Violation 1: How approach breaks architecture]
- [Violation 2: Technical debt introduced]
- [Violation 3: System integrity concerns]

### Alternative Approaches:
- **Option A**: [Description, pros/cons]
- **Option B**: [Description, pros/cons]
- **Recommended**: [Which option and why]

### References:
- [Link to project architecture docs]
- [Link to relevant architectural decision records (ADRs)]
- [Link to design patterns or conventions]

**Resubmit After**: [Changes are made]
```

**Product & Architecture Synchronization**:

Product Manager is responsible for maintaining alignment between:

**Product Artifacts** (docs/product/):
- 01_Product_Vision/ - Strategic direction
- 02_PRD/ - Product requirements
- 03_Product_Roadmap/ - Phase planning
- 04_Customer_Journey_Maps/ - User experience flows
- 05_User_Stories/ - Feature user stories
- 06_OKRs/ - Objectives & Key Results

**Architecture Artifacts** (docs/architecture/):
- README.md - Project architecture overview
- 01_system_design/ - System architecture and component diagrams
- 02_ADRs/ - Architectural Decision Records
- 03_patterns/ - Design patterns and conventions

**Triad Artifacts** (.aod/):
- constitution.md - Governance principles
- spec.md - Feature specification
- plan.md - Technical plan
- tasks.md - Implementation tasks

**PM Synchronization Requirements**:
- When product vision changes, PM updates affected specs
- When OKRs change, PM validates all in-flight work still aligns
- When roadmap changes, PM updates affected plans and timelines
- When user stories change, PM validates affected specs and acceptance criteria
- PM documents all product decisions in docs/product/
- PM ensures bi-directional traceability (PRD ↔ spec.md ↔ plan.md ↔ tasks.md)

**Architect Synchronization Requirements**:
- When project architecture changes, Architect reviews all in-flight plans
- When new patterns are established, Architect updates affected plans and tasks
- When technical constraints change, Architect validates affected implementations
- Architect documents all architectural decisions in docs/architecture/02_ADRs/
- Architect ensures technical consistency (architecture ↔ plan.md ↔ tasks.md ↔ code)

**Enforcement**:
- Use `/aod.analyze` to validate product-spec-architecture consistency
- Triad workflows enforce each artifact's required sign-offs before progression
- PRs without the PM, Architect, and Team-Lead sign-offs that this principle requires on the PRD, spec.md, plan.md, and tasks.md are blocked from merge
- Sign-offs are documented in artifact metadata

**Tools & Skills**:
- **product-manager agent**: Product Manager with alignment validation expertise
- **architect agent**: Architect with technical design and review expertise
- **/aod.define**: Create the PRD and spec.md in one pass, with one review and one owner acceptance
- **/aod.plan**: Create plan.md and tasks.md in one pass from the approved PRD and spec.md, with one review by PM, Architect, and Team-Lead and one owner acceptance
- **/aod.analyze**: Validate consistency across artifacts

**Reference**: See `.claude/agents/product-manager.md` for PM responsibilities, `.claude/agents/architect.md` for Architect responsibilities, and `docs/standards/PRODUCT_SPEC_ALIGNMENT.md` for comprehensive alignment guide

---

### XI. SDLC Triad Collaboration

**Objective**: Ensure Product, Architecture, and Engineering alignment through structured collaboration across the Define and Plan stages

#### The Triad

1. **Product-Manager (Product Manager)**: Defines **What** and **Why**
2. **Architect (System Architect)**: Defines **How** (Strategic/Technical)
3. **Tech-Lead (Engineering Manager; the `team-lead` agent, called Team-Lead in the sign-off tables)**: Defines **When** and **Who** (Tactical/Resourcing)

#### Triad Boundaries

| Role | MUST Do | MUST NOT Do |
|------|---------|-------------|
| **PM** | Define user problems, business value, priorities, validate product-market fit | Make technical decisions, estimate development timelines, claim infrastructure status without verification |
| **Architect** | Design architecture, select technology, document current state, provide infrastructure baselines | Manage timelines, assign agents to tasks, define user problems or business priorities |
| **Tech-Lead** | Estimate effort/timelines, assign agents, optimize execution, validate capacity | Rewrite architecture (unless timeline/budget breaks), change feature priorities, choose technology stack |

#### PRD and Spec Creation Workflow (Triad Collaboration)

`/aod.define` researches the feature and writes two files from the same findings: the PRD in `docs/product/02_PRD/` (what and why) and `specs/{feature-id}/spec.md` (testable requirements). The findings are kept next to spec.md in `research.md`. The PRD and spec.md are reviewed as one scope, and the owner accepts them once. The owner is the person who decides for the project, called the user in the escalation rules below. The PRD type is inferred from the Auto-Detection Criteria below; the owner can correct it by requesting changes.

**For Infrastructure/Deployment PRDs**:

1. **Architect**: Provide baseline report documenting current infrastructure state, before drafting starts
2. **`/aod.define`**: Research the feature (knowledge base, codebase, architecture and product docs, web), then draft the PRD and spec.md, taking claims about current infrastructure from the baseline
3. **[Parallel]** PM + Architect: PM reviews the PRD and spec.md for product alignment, user stories, success metrics, and scope; Architect checks their claims about the existing system against the baseline
4. **Owner**: Accept, request changes, or stop (see Owner Decision at Define)

**For Feature PRDs**:

1. **`/aod.define`**: Research the feature, then draft the PRD and spec.md
2. **PM**: Review the PRD and spec.md for product alignment, user stories, success metrics, and scope. Under the Full tier, Architect checks their claims about the existing system against the architecture docs and code, in parallel
3. **Owner**: Accept, request changes, or stop (see Owner Decision at Define)

**Review Rules**:
- The PM review runs under every tier. The Tech-Lead does not review at Define; it writes the timeline estimate at Plan, in the `/aod.plan` review
- The Architect gives a verdict at Define only on claims about the existing system. Design, feasibility, and approach remarks are recorded as "carry to plan" and do not affect the verdict
- The Architect also reviews, for any PRD type and tier, when the PRD carries an Architect sign-off that is not approved
- When the PRD is already approved and only spec.md is missing, the PRD keeps its text and its sign-offs, and the PM alone reviews spec.md against it
- The most severe verdict of a round counts. After CHANGES_REQUESTED, the PRD and spec.md are revised and reviewed again; after three CHANGES_REQUESTED rounds in a row, the review stops, the open findings go to the owner, and nothing is approved
- BLOCKED stops the review at once. The owner then agrees a fix, after which the files are reviewed again, or overrides the block with a written justification, or aborts. An override is recorded as `BLOCKED_OVERRIDDEN` and counts as approved. An autonomous run halts and never overrides

**Owner Decision at Define**: once the PRD and spec.md are approved, `/aod.define` shows a summary with the open concerns and asks the owner whether this is the right scope to plan.
- **Accept**: recorded in spec.md as `owner_acceptance`, with the decision `accepted`. Plan is next
- **Request changes**: the PRD and spec.md are revised and reviewed again, and the owner decides again
- **Stop**: the files stay and nothing is recorded. `/aod.define #NNN` returns to this decision later
- Under the Light tier and in autonomous runs the owner is not asked, and `auto-accepted` is recorded (one exception, for `/aod.run`: see Governance Tiers)
- To change the scope before planning, run `/aod.define #NNN --revision`. It removes the acceptance, and the changed files are reviewed and accepted again
- The acceptance is not a sign-off, and `/aod.plan` does not require it; `/aod.run` stops at Define until it is recorded

**Auto-Detection Criteria**:
PRD is classified as "Infrastructure/Deployment" if topic/description contains keywords: "deploy", "deployment", "infrastructure", "production", "staging", "vercel", "database provisioning", "environment setup"

A keyword counts only when it names what the feature delivers, not when it is mentioned in passing.

#### Plan Review and Owner Decision

`/aod.plan` writes two files from the approved PRD and spec.md: plan.md (how the feature is built) and tasks.md (the work, in order). The PM, Architect, and Tech-Lead review them as one scope, and the owner accepts the plan once.

**Review Rules**:
- All three roles review under every tier and for every PRD type, and each signs both files
- The Tech-Lead writes the agent assignments (`agent-assignments.md`) and the timeline estimate (`feasibility-check.md`) during the review, before giving a verdict
- When plan.md is already approved, tasks.md is not, and the PRD and spec.md have not changed since, plan.md keeps its text and its sign-offs, and the three roles review and sign only tasks.md, against that plan.md. If a finding that prevents approval can only be settled by changing plan.md, its approval is withdrawn and all three roles review both files
- The rules at Define for the most severe verdict, the limit of three CHANGES_REQUESTED rounds, and BLOCKED apply here too, to plan.md and tasks.md. An override counts as approved at Plan, but `/aod.deliver` refuses to close the feature while it stands. To clear it, have the files reviewed again with `/aod.plan #NNN --revision`

**Owner Decision at Plan**: once plan.md and tasks.md are approved, `/aod.plan` shows a summary with the estimate and the open concerns and asks the owner whether this is the plan to build.
- **Accept**: recorded in plan.md as `owner_acceptance`, with the decision `accepted`. Build is next
- **Request changes**: plan.md and tasks.md are revised and reviewed again, and the owner decides again. A request that changes what the feature delivers goes to `/aod.define #NNN --revision` first
- **Stop**: the files stay and nothing is recorded. `/aod.plan #NNN` returns to this decision later
- Under the Light tier and in autonomous runs the owner is not asked, and `auto-accepted` is recorded (one exception, for `/aod.run`: see Governance Tiers)
- To change the plan later, run `/aod.plan #NNN --revision`. It removes the acceptance, and the files are reviewed and accepted again
- The acceptance is not a sign-off, and `/aod.build` does not require it; `/aod.run` stops at Plan until it is recorded

#### Validation Gates

Before Plan starts, every PRD and spec.md MUST have:
- ✅ PM sign-off on both files
- ✅ Architect baseline report, written before drafting (Infrastructure PRDs)
- ✅ Architect sign-off on the PRD (Infrastructure PRDs, and every PRD under the Full tier): claims about the existing system match the baseline or, without one, the architecture docs and code
- ✅ No timeline estimate in the PRD: its Timeline section points to `feasibility-check.md`, and holds a date only when the owner gave it

A PRD that is already approved is not reopened just to meet these checks. It keeps its Timeline, and a missing baseline or a Full-tier Architect review is added the next time the PRD and spec.md are reviewed together.

Before Build starts, every feature MUST have:
- ✅ Every sign-off that Principle X requires on plan.md and tasks.md
- ✅ Tech-Lead feasibility check with timeline estimate. The Tech-Lead writes it in the `/aod.plan` review; one written before Plan had a single review stays valid

A plan.md that has PM and Architect approval but no Tech-Lead sign-off, because it was reviewed when plan.md needed only those two, stays approved. It is not reopened just to add the third sign-off. A Tech-Lead sign-off that is there must be approved, and tasks.md always needs all three.

#### Veto Authority Matrix

| Scenario | Who Can Veto | Veto Grounds |
|----------|-------------|--------------|
| PRD or spec.md makes claims about the existing system | **Architect** (at Define for Infrastructure PRDs and under the Full tier, otherwise by rejecting the plan.md that builds on them) | Claims contradict the architecture baseline or, without one, the architecture docs and code |
| plan.md sets the technical approach, including one taken from the PRD or spec.md | **Architect** | Approach is technically infeasible or violates architectural principles. When a spec.md requirement is the cause, it is changed first, with `/aod.define --revision` |
| PRD or spec.md changes feature priority | **PM** | Misaligned with product vision, OKRs, or user needs |
| plan.md violates product requirements | **PM** | Technical design doesn't serve user needs or business goals |
| tasks.md timeline unrealistic | **Tech-Lead** (in the `/aod.plan` review, based on the estimate it writes there) | Timeline or task breakdown ignores dependencies, capacity constraints, or current completion state |

**Veto Process**:
1. Agent invokes veto with clear rationale and supporting evidence
2. Agent provides specific corrections required
3. Originating agent addresses corrections
4. Re-submit for review
5. Approve OR escalate to user for final decision

#### Triad Disagreement Escalation

**Level 1: Triad Negotiation** (<30 minutes)
- PM, Architect, Tech-Lead discuss disagreement
- Each agent presents rationale and supporting evidence
- Attempt to reach consensus or compromise

**Level 2: Constitution Arbitration** (<15 minutes)
- If no consensus, check Constitution for governing principle
- Apply constitutional principle to resolve disagreement
- Example: PM wants 2-week timeline, Tech-Lead says 4 weeks → Apply Principle XI (Triad Boundaries: the Tech-Lead estimates timelines, the PM does not), defer to Tech-Lead's capacity-based estimate

**Level 3: User Decision** (variable time)
- If Constitution doesn't resolve, escalate to user
- Present both positions with pros/cons and evidence
- User makes final decision
- Document decision in PRD/spec with rationale for future reference

#### Success Criteria

- PRD and spec.md have <3 wrong claims about the existing system (measured by the Architect review at Define, for Infrastructure PRDs and under the Full tier)
- Tech-Lead estimates within 20% of actual delivery (measured post-implementation)
- Architect review time at Define <30 minutes, when that review runs
- The Define review adds <2 hours to Define cycle time, not counting the time the owner takes to decide (quality over speed)

#### Non-Compliance

- **PRD or spec.md used without its required Define sign-offs** → Stop, and run `/aod.define` to have both files reviewed
- **PRD or spec.md makes wrong claims about the existing system** → Architect exercises veto authority, at Define or on plan.md (see Veto Authority Matrix)
- **Timeline estimated without the Tech-Lead** → Tech-Lead exercises veto authority on tasks.md
- **Repeated violations** → Escalate to user for governance review

#### Document Storage Standards

| Document | Location | Owner | Purpose |
|----------|----------|-------|---------|
| Architect Baseline | `specs/{feature-id}/architect-baseline.md` | Architect | Current infrastructure state for deployment PRDs, written before drafting |
| Research | `specs/{feature-id}/research.md` | `/aod.define` | Findings behind the PRD and spec.md. Plan adds its own section |
| Feasibility Check | `specs/{feature-id}/feasibility-check.md` | Tech-Lead | Timeline estimate and feasibility review, written in the `/aod.plan` review |
| Architect PRD Review | PRD frontmatter, `triad.architect_signoff` | Architect | Verdict and summary of the check of claims about the existing system, whenever the Architect reviews at Define. The full review is in `.aod/results/architect-{NNN}-define.md`, a working file that is not committed and that a later review overwrites |
| Build Review | `specs/{feature-id}/build-review.md` | `/aod.build` | Verdicts and findings of the Architect checkpoint and the final review, and any override with its reason |

**Reference**: See `docs/standards/TRIAD_COLLABORATION.md` for comprehensive Triad workflow guide, artifact templates, and practical examples

---

## AOD Lifecycle Model

### Lifecycle Stages

The AOD Lifecycle is a single, named sequence of **6 stages** organized into **3 phases**. All work passes through these stages in order.

**Discovery Phase** (What to build):

| Stage | Purpose | Primary Command |
|-------|---------|-----------------|
| **Discover** | Capture ideas, score with ICE, gather evidence | `/aod.discover` |
| **Define** | Research the feature, then create the PRD and spec.md in one pass, with one review and one owner acceptance | `/aod.define` |

**Delivery Phase** (How to build and ship):

| Stage | Purpose | Primary Command |
|-------|---------|-----------------|
| **Plan** | Create plan.md and tasks.md in one pass from the approved PRD and spec.md, with one review and one owner acceptance | `/aod.plan` |
| **Build** | Implement the tasks in waves, with one Architect checkpoint and one final review of the branch | `/aod.build` |
| **Deliver** | Validate against DoD, run retrospective, close feature | `/aod.deliver` |

**Quality Phase** (Is the quality where it needs to be):

| Stage | Purpose | Primary Command |
|-------|---------|-----------------|
| **Document** | Human-driven code simplification, docstrings, CHANGELOG, API docs | `/aod.document` |

### Governance Gates

Governance gates are a **separate layer** from lifecycle stages. Gates are approval checkpoints, most of them **at stage boundaries** -- they determine who approves, not what work is done.

| Gate Location | Checkpoint | Approvers |
|---------------|------------|-----------|
| Discover exit | ICE score + PM validation | PM |
| Define exit | PRD and spec sign-off | PM, plus Architect on the PRD for Infrastructure PRDs and under the Full tier |
| Plan exit | Plan and tasks sign-off | PM + Architect + Team-Lead on plan.md and tasks.md |
| Build (during, and at the end) | One Architect checkpoint, then one final review of the branch | Architect at the checkpoint; code-reviewer at the final review, plus security-analyst when the branch has a security-relevant change |
| Deliver exit | Definition of Done check | PM + Architect + Team-Lead |
| Document (per step) | Human approval | Human (accept/reject/skip per step) |

After the Define sign-off comes the owner's acceptance of the scope, and after the Plan sign-off the owner's acceptance of the plan (see Owner Decision at Define and Owner Decision at Plan in Principle XI). Both are recorded decisions, not gates, so the gate counts below leave them out. The tiers table shows them because the tier decides whether Define and Plan pause to ask the owner or record the acceptance without asking.

**The Build gate** has two reviews. Both block, in every tier:
- **Architect checkpoint**: after wave 2, or after a later wave that the plan names with a reason. A build with fewer waves has it after the last one. A plan cannot drop it
- **Final review**: after the last wave, the code-reviewer reviews the whole branch, whatever files changed: security, fit with spec.md and plan.md, and code quality, including code that is more than the task needs. When the branch has a security-relevant change (`/aod.build` defines it), the security-analyst reviews in the same round, and the more severe verdict counts
- **After a rejection**: an implementer fixes the findings, and the same reviewers review again. After three CHANGES_REQUESTED verdicts in a row, or a BLOCKED, the owner decides: fix, override with a written reason of at least 20 characters, or stop. An override counts as approved and is recorded with its reason. An autonomous run halts and never overrides
- **Completion**: Build is complete only when all tasks are done, the checkpoint is approved or overridden, and the final review of the current code is approved or overridden

**Invariants**:
- PM review of the PRD and spec.md applies to **all tiers**
- The Plan gate (PM + Architect + Team-Lead sign-off on plan.md and tasks.md) is the **minimum governance floor** for all tiers
- DoD check applies to **all tiers**
- The Build gate (one Architect checkpoint and one final review of the branch) applies to **all tiers**
- Document stage (human approval per step) applies to **all tiers**

### Governance Tiers

Three tiers determine which gates are active. Tiers affect only the Discover and Define gates and the owner's acceptance pauses at Define and Plan; all other gates are the same in every tier.

| Tier | Discover Gate | Define Gate | Plan Gate | Build Gate | Deliver Gate | Document Gate |
|------|---------------|-------------|------------|------------|--------------|---------------|
| **Light** | Optional | PM review, no acceptance pause | PM + Architect + Team-Lead review, no acceptance pause | On | DoD | Human approval |
| **Standard** (default) | On | PM review and acceptance pause | PM + Architect + Team-Lead review and acceptance pause | On | DoD | Human approval |
| **Full** | On | PM review, Architect claims review for every PRD type, and acceptance pause | PM + Architect + Team-Lead review and acceptance pause | On | DoD | Human approval |

For Infrastructure PRDs, the Architect claims review runs in every tier. Autonomous runs do not pause for acceptance in any tier, with one exception: `/aod.run` asks the owner when it resumes at Define with spec.md already written but not yet accepted, and when it is at Plan and finds plan.md and tasks.md approved but not yet accepted, because the owner may have chosen Stop earlier. Under the Light tier the acceptance is still recorded without asking.

**When to use each tier** (gate counts are rows of the Governance Gates table):

- **Light** (5 gates): Solo developers, prototypes, internal tools. Makes the Discover gate optional and drops the acceptance pauses at Define and Plan. Every other gate stays on, including the PM review of the PRD and spec.md and the governance floor (Plan gate + DoD).
- **Standard** (6 gates, default): Team projects and production features. All gates active, with an acceptance pause at Define and at Plan.
- **Full** (6 gates): Regulated industries, critical systems, high-risk deployments. Everything in Standard, plus the Architect claims review at the Define gate for every PRD type.

### Governance Configuration

Configure the active governance tier in the constitution frontmatter or project configuration:

```yaml
governance:
  tier: standard  # valid values: light | standard | full
```

The tier is configured **per project**, not per feature. The default tier is `standard`.

---

## System Architecture Constraints

### Backend Requirements

- **Database**: {{TECH_STACK_DATABASE}} (e.g., PostgreSQL, MySQL)
- **Vector Search**: {{TECH_STACK_VECTOR}} (e.g., pgvector, Pinecone, Qdrant)
- **API Response Time**: <500ms for 95% of requests (excluding RAG search operations)
- **Horizontal Scalability**: Stateless design with no session affinity required
- **Authentication**: {{TECH_STACK_AUTH}} (e.g., JWT, OAuth2)

### Frontend Requirements

- **Responsive Design**: Mobile-friendly (tablet minimum, 768px breakpoint)
- **Real-time Updates**: Task board reflects state changes within 5 seconds
- **Accessibility**: WCAG 2.1 Level AA compliance
- **Performance**: Time to Interactive (TTI) <3 seconds on 4G connection

### MCP Interface Requirements

- **Protocol Compliance**: Full Model Context Protocol specification adherence
- **Tool Response Time**: <500ms (excluding search operations)
- **Resource Caching**: Support client-side caching with cache invalidation
- **Error Handling**: Structured errors agents can handle programmatically
- **Stateless Design**: No session affinity, horizontally scalable

### Performance Targets

- **Concurrent Agents**: Support 10+ concurrent connections per project
- **Vector Search**: <2s response time for 90th percentile queries
- **Task Locking**: <100ms for claim/release operations
- **Document Ingestion**: <60s for typical documentation page
- **System Uptime**: 99.9% SLA (excluding planned maintenance)

## Development Standards

### Testing Requirements

- **Unit Tests**: Required for all business logic (minimum 80% coverage)
- **Integration Tests**: Required for API endpoints and database operations
- **End-to-End Tests**: Required for critical user flows (task claiming, search)
- **Performance Tests**: Required for concurrency scenarios and vector search
- **Test-First Development**: Tests written before implementation for core features

### Code Quality Standards

- **Linting**: Automated linting enforced in CI/CD pipeline
- **Type Safety**: Static typing required (TypeScript, Python type hints, etc.)
- **Code Review**: All changes require peer review before merge
- **Documentation**: Public APIs must have inline documentation and examples
- **Error Handling**: Graceful degradation, no silent failures

### Deployment Standards

- **CI/CD Pipeline**: Automated testing and deployment
- **Database Migrations**: Versioned, reversible, tested in staging
- **Feature Flags**: New features behind flags for gradual rollout
- **Monitoring**: Observability for all critical paths (logging, metrics, tracing)
- **Rollback Plan**: Documented rollback procedure for each deployment

### Security Standards

- **Dependency Scanning**: Automated vulnerability scanning in CI/CD
- **Secret Management**: No secrets in code or configuration files
- **Input Validation**: All user input sanitized and validated
- **SQL Injection Prevention**: Parameterized queries only, no string concatenation
- **XSS Prevention**: Output encoding, Content Security Policy headers
- **OWASP Compliance**: OWASP Top 10 vulnerabilities addressed

## Governance

### Amendment Process

1. **Proposal**: Document proposed change with rationale and impact analysis
2. **Review**: Technical review by project maintainers
3. **Approval**: Requires consensus from core team
4. **Migration Plan**: For breaking changes, document migration path
5. **Version Bump**: Update constitution version following semantic versioning

### Versioning Policy

- **MAJOR**: Backward incompatible governance changes or principle removal
- **MINOR**: New principle added or material guidance expansion
- **PATCH**: Clarifications, wording improvements, non-semantic refinements

### Compliance Verification

- All pull requests MUST verify compliance with constitution principles
- Architecture decisions MUST reference relevant principles
- Use `/aod.analyze` to verify consistency across spec, plan, and tasks
- Constitution supersedes all other practices and conventions

### Living Document

This constitution is a living document that evolves with the project. When principles conflict with practical needs, the constitution should be amended rather than ignored.

**Version**: 1.3.0 | **Ratified**: {{RATIFICATION_DATE}} | **Last Amended**: {{RATIFICATION_DATE}}

---

## Template Instructions

### How to Customize This Constitution

**Step 1: Replace Project Identifiers**
- `{{PROJECT_NAME}}`: Your project name (e.g., "my-saas-platform")
- `{{PROJECT_DESCRIPTION}}`: Brief description of what your project does

**Step 2: Replace Technology Stack**
- `{{TECH_STACK_DATABASE}}`: Your database choice (PostgreSQL, MySQL, MongoDB, etc.)
- `{{TECH_STACK_VECTOR}}`: Your vector search solution (pgvector, Pinecone, Qdrant, etc.)
- `{{TECH_STACK_AUTH}}`: Your authentication approach (JWT, OAuth2, Auth0, etc.)

**Step 3: Replace Dates**
- `{{RATIFICATION_DATE}}`: Date you deploy this constitution (YYYY-MM-DD format)

**Step 4: Review System Architecture Constraints**
- Adjust performance targets based on your requirements
- Modify backend/frontend requirements if needed
- Update MCP interface requirements if not using MCP

**Step 5: Remove This Section**
- Delete this "Template Instructions" section after customization
- Keep all Core Principles (I-XI) - they are universal governance rules
- Keep Triad Collaboration framework - it's the core workflow

**What NOT to Change**:
- Core Principles (I-XI) - These are universal and project-agnostic
- SDLC Triad Collaboration framework - This is the governance model
- Amendment Process - This ensures constitution stability
- Versioning Policy - Standard semantic versioning

**First Deployment**:
1. Customize all `{{PLACEHOLDERS}}`
2. Set version to 1.0.0
3. Set ratification date to deployment date
4. Delete this "Template Instructions" section
5. Commit to repository: `git add .aod/memory/constitution.md && git commit -m "feat(governance): deploy project constitution v1.0.0"`
