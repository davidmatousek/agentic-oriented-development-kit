# Architecture Documentation - {{PROJECT_NAME}}

**Last Updated**: {{CURRENT_DATE}}
**Owner**: Architect
**Status**: Template

---

## Overview

This directory contains all technical architecture documentation for {{PROJECT_NAME}}.

---

## Structure

### 00_Tech_Stack/
Technology choices and justifications
- `README.md` - Tech stack overview with {{TEMPLATE_VARIABLES}}

### 01_system_design/
High-level system design and component diagrams
- `README.md` - System architecture overview (auto-scaffolded from plan.md by `/aod.plan` once the plan is approved)
- `upstream-sync-architecture.md` - Maintainer-side `user → PLSK` extraction pipeline: directory allow-list, five-layer defense, classification snapshot CI gate (Feature 128); retired-path list maintenance and Step 2b shipping (Feature 225)
- `downstream-update-architecture.md` - Adopter-side update flow: manifest model, atomicity contract, concurrency model (Feature 129); personalize phase and model settings preview (Feature 208); retired-path removals, quarantine and case renames (Feature 225)
- Component interaction diagrams
- Data flow diagrams

### 02_ADRs/ (Architecture Decision Records)
Significant technical decisions with context and trade-offs
- `ADR-000-template.md` - ADR template and example
- `ADR-001-atomic-state-persistence.md` - Write-then-rename for orchestrator state (Feature 022)
- `ADR-002-prompt-segmentation.md` - On-demand reference file loading for context efficiency (Feature 030)
- `ADR-005-serialization-trade-off.md` - Serialization trade-off for parallel Triad reviews (Feature 047)
- `ADR-006-non-fatal-observability-operations.md` - Non-fatal error handling for observability and circuit-breaker functions (Feature 054)
- `ADR-007-stack-pack-dual-surface-injection.md` - Dual-surface injection pattern for stack pack context loading (Feature 058)
- `ADR-008-opt-out-flag-for-default-quality-gates.md` - Opt-out flag (`--no-X`) convention for default-on quality gate steps in commands; instances `--no-simplify` (F065), `--no-security` (F080), `--no-design-check` (F097), `--no-economy` (F193); amended Feature 213: Build's checkpoint and final review have no flag, `--no-security` and `--no-economy` have no effect
- `ADR-009-template-variable-expansion-scope.md` - Expanding `{{PROJECT_NAME}}` placeholder to all user-facing template files (Feature 061)
- `ADR-010-minimal-return-architecture.md` - Minimal return architecture for subagent→main token efficiency (Feature 073)
- `ADR-011-multi-flag-opt-out-and-step-insertion-pattern.md` - Multi-flag opt-out pattern and step insertion convention for `/aod.build` (Feature 080; amended Feature 213: the Security Scan step and the Economy Gate are gone)
- `ADR-012-stack-pack-test-contract.md` - Declarative test contract with stable exit-code taxonomy in stack packs (Feature 130)
- `ADR-013-delivery-verification-first.md` - Hard-default delivery gate, deterministic scope guard, three-channel halt protocol, additive exit codes 10/11/12 (Feature 139; note Feature 216: `aod-run` is now the only orchestrator that reads the halt record)
- `ADR-014-per-agent-model-tiering-alias-convention.md` - Per-agent model tiering via alias frontmatter (stable alias over pinned version) (Feature 178; amended Feature 208: `aod.models.yaml` settings file, `effort:`, corrected resolution order)
- `ADR-015-canonical-dod-source.md` - Constitution Principle VII is the canonical Definition of Done; `DEFINITION_OF_DONE.md` is the conforming procedure doc (authority pointer points up) (Feature 180)
- `ADR-016-fingerprint-gated-template-retirement.md` - `/aod.update` removes a retired template file only when it is `owned` and matches a shipped-version SHA-256; quarantine + re-hash, no-clobber restore, versioned list header (Feature 225)
- `ADR-017-native-enforcement.md` - Governance enforced through harness primitives: deny-by-default reviewer guard, Stop-hook return check, deploy and heal-merge settings guards as tripwires, worktree merge-back, the trusted-workspace limit, REPRO REQUEST; `omitClaudeMd` rejected with measurements (Feature 209; amended Feature 213: `build-review.md` is a forbidden path, results files named after a reviewer are copied only from that reviewer, `repro-run.sh` itself refuses an unconfirmed run)
- `ADR-NNN-decision-title.md` - Individual ADRs

### 03_patterns/
Reusable design patterns and best practices
- `README.md` - Pattern catalog
- Pattern documentation by category

### 04_deployment_environments/
Environment-specific configurations and documentation
- `README.md` - Environment overview
- `development.md` - Local development setup
- `staging.md` - Staging environment
- `production.md` - Production environment

---

## Key Principles

1. **Document Decisions**: Use ADRs for significant technical choices
2. **Keep Current**: Update docs alongside code changes
3. **Auto-Scaffold**: `01_system_design/README.md` is auto-generated from plan.md by `/aod.plan` once the plan is approved (Feature 089)
4. **Template Variables**: Use `{{TEMPLATE_VARIABLES}}` for project-specific values
5. **Version Control**: All architecture docs in git

---

## Quick Links

- [Tech Stack](00_Tech_Stack/README.md)
- [System Design](01_system_design/README.md)
- [ADRs](02_ADRs/ADR-000-template.md)
- [Patterns](03_patterns/README.md)
- [Environments](04_deployment_environments/README.md)

---

**Maintained By**: Architect
