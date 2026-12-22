# AOD Triad Governance - Quick Reference Guide

**Version**: 3.0.0 (AOD Lifecycle Formalization)
**Status**: Template

---

## What is the AOD Triad?

**The AOD Triad** is the governance layer of the AOD Lifecycle, ensuring Product-Architecture-Engineering alignment at every stage boundary. While the AOD Lifecycle defines six stages across three phases (Discovery: Discover, Define; Delivery: Plan, Build, Deliver; Quality: Document), the Triad provides the approval gates that control progression between them.

**The Three Roles**:
1. **PM (product-manager)**: Defines **What** & **Why** (user value, business goals)
2. **Architect**: Defines **How** (technical approach, infrastructure baseline)
3. **Tech-Lead (team-lead)**: Defines **When** & **Who** (timeline, agent assignments)

**Purpose**: Govern stage transitions through structured review and validation gates, preventing misalignment between product intent and technical execution

---

## Lifecycle Context

The **AOD Lifecycle** defines 6 stages that every feature progresses through:

```
Discover → Define → Plan → Build → Deliver → Document
```

Stages 1-5 are orchestrated by `/aod.run`. Stage 6 (Document) runs separately after delivery -- see [AOD_LIFECYCLE.md](guides/AOD_LIFECYCLE.md) for details.

<!-- pr_per_cycle:single -->
#### PR flow (single mode)

With `pr_per_cycle: single`, Deliver and Document share one feature branch and one PR. `/aod.deliver` marks it ready; `/aod.document` merges it once. Triad sign-offs and stage gates are unchanged. See guides/PR_PER_CYCLE.md.
<!-- /pr_per_cycle:single -->

The **Triad** operates as a governance layer at stage boundaries (gates), not as stages themselves:

```
  Discover    │ G1 │    Define     │ G2 │     Plan      │ G3 │    Build     │ G4 │   Deliver    │    │   Document
              │    │               │    │               │    │              │    │              │    │
  Ideas,      │gate│  PRD,         │gate│  plan.md,     │gate│  Execute    │gate│  Close,      │    │  Simplify,
  scoring     │    │  spec.md,     │    │  tasks.md     │    │  tasks,     │    │  verify,     │    │  docstrings,
              │    │  research     │    │               │    │  review     │    │  retro       │    │  CHANGELOG
```

**Governance Tiers** (configurable per project):

| Tier | Gates | At Define | Best For |
|------|-------|-----------|----------|
| **Light** | 6 | PM review, no acceptance pause | Solo developers, prototypes, internal tools |
| **Standard** (default) | 7 | PM review and acceptance pause | Most production features |
| **Full** | 7 | Standard, plus the Architect claims review for every PRD type | Critical infrastructure, security changes |

Gate counts are rows of the Governance Gates table in the constitution. Light also makes the Discover gate optional.

See `docs/guides/AOD_LIFECYCLE.md` for the full lifecycle reference.

---

## Complete Lifecycle with Triad Governance (Simple)

```
 DISCOVER       │ DEFINE         │       PLAN          │ BUILD          │ DELIVER        │ DOCUMENT
                │                │                     │                │                │
┌─────────────┐ │ ┌─────────────┐ │ ┌────────────────┐ │ ┌─────────────┐ │ ┌─────────────┐ │ ┌──────────────┐
│             │ │ │             │ │ │                │ │ │             │ │ │             │ │ │              │
│/aod.discover│ │ │ /aod.define │ │ │   /aod.plan    │ │ │ /aod.build │ │ │/aod.deliver │ │ │/aod.document │
│  (idea)     │ │ │ (PRD + spec)│ │ │ (plan → tasks) │ │ │  (execute) │ │ │  (close)    │ │ │  (quality    │
│             │ │ │             │ │ │                │ │ │             │ │ │             │ │ │   review)    │
└─────────────┘ │ └─────────────┘ │ └────────────────┘ │ └─────────────┘ │ └─────────────┘ │ └──────────────┘
      ↓         │       ↓         │        ↓           │       ↓         │       ↓         │       ↓
 PM valid.     G1  PM review     G2  PM+Arch plan     G3  Arch checkpts G4  DoD check     G5  Human approval
 (tier-dep.)       (+Arch: infra,    Triple sign-off                         + retro            per step
                   Full tier)
```

**Governance gates (G1-G5) auto-validate before stage transitions** ✅

---

## Quick Start

### Defining a Feature with Triad Governance

```bash
/aod.define <topic> #NNN     # NNN is the GitHub Issue number
/aod.define #NNN             # topic taken from the issue
```

**What happens**:
1. The type is inferred, Infrastructure or Feature. You are not asked
2. Infrastructure only: Architect writes a baseline of what exists today, before drafting
3. The feature is researched, then `research.md`, the PRD and `spec.md` are written
4. PM reviews the PRD and spec.md together. For Infrastructure PRDs and under the Full tier, Architect also checks their claims about the existing system
5. You see a summary with the open concerns and choose: **Accept**, **Request changes**, or **Stop**. Under the Light tier and in autonomous runs you are not asked, and the acceptance is recorded as automatic

Then plan the feature with `/aod.plan #NNN`.

---

## Two Workflows

The type is inferred from what the feature delivers: words such as "deploy", "infrastructure", "production" or "environment setup" count, a passing mention does not. If the type is wrong, choose Request changes and say so.

### Infrastructure PRDs

```
Architect writes the baseline (current infrastructure)
  ↓
/aod.define researches, then drafts the PRD and spec.md
  ↓
PM review ─────────────────────────────────┐
Architect checks claims against baseline ──┤  [in parallel]
  ↓ ───────────────────────────────────────┘
You accept, request changes, or stop
```

### Feature PRDs

```
/aod.define researches, then drafts the PRD and spec.md
  ↓
PM review   (Full tier: Architect checks claims about the existing system, in parallel)
  ↓
You accept, request changes, or stop
```

### Review Rules

- The PM review runs under every tier. Tech-Lead does not review at Define; the timeline is estimated at Plan by `/aod.tasks`
- The Architect's verdict at Define covers only claims about the existing system. Design and feasibility remarks are carried to Plan
- After CHANGES REQUESTED, the PRD and spec.md are revised and reviewed again. After three such rounds in a row, the review stops and nothing is approved
- BLOCKED stops the review at once: you agree a fix, override it with a written justification, or abort. An autonomous run halts
- To change the scope later, run `/aod.define #NNN --revision`. If plan.md and tasks.md are already approved, delete them after that and run `/aod.plan #NNN` again: they were approved for the old scope

---

## Artifacts Created

### At Define

```
specs/{NNN}-{topic}/
├── architect-baseline.md       # Infrastructure PRDs only, written before drafting
├── research.md                 # Findings behind the PRD and spec
└── spec.md                     # Testable requirements, PM sign-off

docs/product/02_PRD/
└── {NNN}-{topic}-{date}.md     # PRD, PM sign-off (plus Architect where reviewed)
```

### At Plan

```
specs/{NNN}-{topic}/
├── plan.md                     # PM + Architect sign-off
├── tasks.md                    # PM + Architect + Team-Lead sign-off
├── agent-assignments.md        # Tech-Lead: who does what
└── feasibility-check.md        # Tech-Lead: timeline estimate, written by /aod.tasks
```

Full review reports are working files in `.aod/results/`. Each verdict and its summary are recorded in the artifact's frontmatter.

---

## Success Criteria

**Per the constitution (Principle XI)**:

| Metric | Target | Description |
|--------|--------|-------------|
| Wrong claims about the existing system | <3 | Measured by the Architect review at Define, when it runs |
| Architect review time at Define | <30 min | When that review runs |
| Time the Define review adds | <2 hours | Not counting the time you take to decide |
| Timeline accuracy | Within 20% | Tech-Lead estimate vs actual delivery time |

---

## Research Phase (Part of Define)

`/aod.define` researches the feature before it drafts anything. The PRD and spec.md are written from the same findings, so they rest on facts rather than assumptions.

### What Gets Researched (in parallel)

| Source | What to Find | Why It Matters |
|--------|--------------|----------------|
| **Knowledge Base** | Similar patterns, lessons learned, past bug fixes | Avoid repeating mistakes |
| **Codebase** | Existing implementations, naming conventions, utilities | Follow established patterns |
| **Architecture and product docs** | Constraints, current state, dependencies | Respect technical boundaries |
| **Web Research** | Industry best practices, common patterns | Learn from broader ecosystem |

### Output

Creates `specs/{NNN}-*/research.md` with:
- KB findings and relevant lessons
- Similar features in codebase (with file paths)
- Architecture constraints and dependencies
- Industry best practices and references
- Recommendations for the spec

`/aod.project-plan` adds its own research to the same file.

---

## Sign-Off Requirements

| Artifact | Required sign-offs |
|----------|--------------------|
| PRD and spec.md (Define) | PM, plus Architect on the PRD for Infrastructure PRDs and under the Full tier |
| plan.md | PM + Architect |
| tasks.md | PM + Architect + Team-Lead |

### For the PRD and spec.md (after `/aod.define`)
- ✅ **Architect baseline** written before drafting (Infrastructure PRDs)
- ✅ **research.md created**: Findings documented
- ✅ **PM sign-off** on the PRD and spec.md
- ✅ **Architect sign-off** on the PRD (Infrastructure PRDs, and every PRD under the Full tier)
- ✅ **Your acceptance** recorded in spec.md. It is not a sign-off: `/aod.plan` does not require it, `/aod.run` does

### For Plan.md (after `/aod.project-plan`)
- ✅ **PM sign-off**: Feasibility validated
- ✅ **Architect sign-off**: Architecture decisions validated
- ✅ **PM approval**: Plan ready for tasks

### For Tasks.md (after `/aod.tasks`)
- ✅ **PM sign-off**: Prioritization validated
- ✅ **Architect sign-off**: Technical approach validated
- ✅ **Team-Lead sign-off**: Agent assignments and parallel execution optimized
- ✅ **PM approval**: Tasks ready for implementation

**Constitution Requirement**: Every required sign-off MUST be present before the next step uses an artifact

---

## AOD Lifecycle Commands (with Triad Governance)

### Automatic Governance (Recommended)

**Complete Production Workflow** (recommended):
```bash
/aod.define <topic> #NNN   # Define stage: PRD and spec.md, one review, your acceptance
/aod.plan #NNN             # Plan stage: opens the feature branch, then project-plan → tasks
/aod.build                 # Build stage: Execute with auto architect checkpoints
/aod.deliver               # Deliver stage: Close the feature
/aod.document              # Document stage: Quality review (supports --autonomous)
```

**Individual Plan sub-commands** (to run a step separately, on the feature branch that `/aod.plan` opens):
```bash
/aod.project-plan          # Create plan.md with auto PM + Architect sign-off
/aod.tasks                 # Create tasks.md with auto PM + Architect + Team-Lead sign-off
```

**Benefits of `/aod.*` Commands**:
- ✅ Lifecycle stages with built-in governance gates
- ✅ Automatic agent sign-off validation (no manual invocation)
- ✅ Frontmatter auto-updated with verdicts
- ✅ Blocking on CHANGES_REQUESTED (prevents proceeding with issues)
- ✅ Constitution compliance enforced automatically
- ✅ Configurable governance tiers (Light, Standard, Full)

---

## Validation

### Check Triad Artifacts Exist
```bash
# List the PRD and the feature directory
ls docs/product/02_PRD/{NNN}-*.md specs/{NNN}-*/

# Verify PRD status
grep {NNN} docs/product/02_PRD/INDEX.md
```

### Run Cross-Artifact Analysis
```bash
/aod.analyze  # Validates PRD-spec-plan-tasks alignment + Triad completeness
```

---

## Troubleshooting

### "The PRD or spec gets the existing system wrong"
- **Cause**: The drafts rested on outdated architecture docs or a wrong baseline
- **Fix**: Run `/aod.define #NNN --revision` and say what is wrong

### "Define review blocked"
- **Cause**: PM found a product scope blocker, or Architect found a wrong claim that blocks the feature
- **Fix**: Change the PRD or spec to remove the blocker, then run `/aod.define #NNN` again

### "Review did not converge after three rounds"
- **Fix**: Settle each open finding in the PRD or spec with a line starting `Owner decision:` (under Open Questions in the PRD or Assumptions in the spec), then run `/aod.define #NNN`

### "`/aod.plan` says the PRD and spec are not approved"
- **Fix**: Run `/aod.define #NNN`, then `/aod.plan #NNN`

### "Timeline estimate unrealistic"
- **Cause**: Tech-Lead didn't account for dependencies
- **Fix**: Re-run `/aod.tasks` after clarifying scope

---

## Examples

### Example 1: Infrastructure PRD
```bash
/aod.define production deployment setup #42
# "production deployment" names what is delivered → Infrastructure PRD
# - Architect writes the baseline from the architecture docs and code
# - research.md, the PRD and spec.md are written
# - PM and Architect review in parallel
# - You accept the scope

/aod.plan #42
```

### Example 2: Feature PRD
```bash
/aod.define user dashboard #43
# No infrastructure keyword → Feature PRD
# - research.md, the PRD and spec.md are written
# - PM reviews the PRD and spec.md
# - You accept the scope

/aod.plan #43
```

---

## Best Practices

### DO ✅
- Use `/aod.define` to create the PRD and spec.md together (recommended)
- Read the open concerns in the summary before you accept
- Take the timeline from the Tech-Lead estimate made by `/aod.tasks`, not a guess
- Run `/aod.define #NNN --revision` when the scope changes before planning

### DON'T ❌
- Write spec.md by hand or without a PRD
- Let PM guess the timeline
- Override a BLOCKED verdict without a real reason
- Rush reviews (quality > speed)

---

## Related Documentation

**Constitutional Authority**:
- [Constitution, Principle XI](../.aod/memory/constitution.md) - AOD Triad Governance

**Detailed Guides**:
- [TRIAD_COLLABORATION.md](standards/TRIAD_COLLABORATION.md) - Comprehensive guide
- [PRODUCT_SPEC_ALIGNMENT.md](standards/PRODUCT_SPEC_ALIGNMENT.md) - Dual sign-off requirements

**Agent Documentation**:
- [product-manager agent](../.claude/agents/product-manager.md) - PM responsibilities
- [architect agent](../.claude/agents/architect.md) - Baseline + review responsibilities
- [team-lead agent](../.claude/agents/team-lead.md) - Feasibility + execution

**Command Reference**:
- [/aod.define](../.claude/commands/aod.define.md) - Define stage: PRD and spec creation with one review
- [/aod.plan](../.claude/commands/aod.plan.md) - Plan stage orchestrator
- [/aod.project-plan](../.claude/commands/aod.project-plan.md) - Plan stage: Plan creation with auto dual sign-off
- [/aod.tasks](../.claude/commands/aod.tasks.md) - Plan stage: Task creation with auto triple sign-off
- [/aod.build](../.claude/commands/aod.build.md) - Build stage: Implementation with auto checkpoints

**Lifecycle Reference**:
- [AOD_LIFECYCLE.md](guides/AOD_LIFECYCLE.md) - Full lifecycle stage reference

---

**Last Updated**: 2026-12-21
**Maintained By**: Team Lead (workflow orchestration)
**Review Trigger**: After every 5 PRDs or major process change
