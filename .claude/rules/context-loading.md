# Context Loading

<!-- Rule file for {{PROJECT_NAME}} -->
<!-- Loaded automatically: rules without a `paths:` frontmatter load every session -->

## Overview

Load context by task domain, using the table below.

---

## By Domain

| Domain | Read This | When Needed |
|--------|-----------|-------------|
| **Triad Workflow** | `docs/standards/TRIAD_COLLABORATION.md`; for a Triad workflow or governance change also `docs/AOD_TRIAD.md`, `.aod/memory/constitution.md` | Creating specs, plans, tasks |
| **Product/PRDs** | `docs/product/02_PRD/INDEX.md` | PRD work, product decisions |
| **Architecture** | `docs/architecture/README.md` | Technical design, system decisions |
| **DevOps/Deploy** | `docs/devops/README.md` | Any deployment task |
| **Agents/Skills** | `.claude/README.md` | Using agents or skills |
| **Standards** | `docs/standards/DEFINITION_OF_DONE.md` | DoD, naming, git workflow |
| **Thinking Lenses** | `docs/core_principles/README.md` | 5 Whys, Pre-Mortem, etc. |
| **KB/Memory** | `docs/INSTITUTIONAL_KNOWLEDGE.md` | Project history, lessons learned |

---

## Feature Context

Load current feature context when working on active features:
```bash
cat .aod/spec.md      # Requirements
cat .aod/plan.md      # Technical design
cat .aod/tasks.md     # Work items
```
