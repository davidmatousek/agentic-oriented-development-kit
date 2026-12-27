# Commands

<!-- Rule file for {{PROJECT_NAME}} -->

## Overview

{{PROJECT_NAME}} provides the **Triad Commands** with automatic governance, PM/Architect/Team-Lead sign-offs, and full SDLC workflow support.

---

## Triad Commands

### SDLC Workflow Commands

```bash
/aod.define <topic>         # Create PRD and spec.md: one review, one owner acceptance (includes optional vision workshop)
/aod.plan #NNN [--autonomous]             # Create plan.md and tasks.md from the approved PRD and spec.md: one review by PM, Architect and Team-Lead, one owner acceptance (on the feature branch, /aod.plan alone is enough)
/aod.plan #NNN --revision [--autonomous]  # Change existing plan files; both are reviewed and accepted again
/aod.build [--no-design-check]  # Execute the approved tasks in waves, with one Architect checkpoint and one final review; --no-design-check skips the design check (it runs only when a UI file changed)
/aod.deliver <NNN>          # Close feature with parallel doc updates and knowledge entries
/aod.document [--autonomous]  # Quality review: code simplification, docstrings, CHANGELOG, API docs (--autonomous for orchestrator-driven runs)
```

`/aod.deliver` owns the knowledge entries in `docs/INSTITUTIONAL_KNOWLEDGE.md`: it writes them. `/aod.document` covers code quality and docs only. It checks the wording of those entries and never replaces `/aod.deliver`.

### Utility Commands

```bash
/aod.clarify             # Ask clarification questions about current feature
/aod.analyze             # Verify spec/plan/task consistency
/aod.checklist           # Run Definition of Done checklist
/aod.constitution        # View or update governance constitution
/aod.foundation          # Guided post-init workshop — establish product vision and design identity
/aod.kickstart           # POC kickstart — generate consumer guide with seed features from a project idea
/aod.blueprint           # Multi-feature story generation from consumer guide
/aod.status              # Regenerate BACKLOG.md and show lifecycle stage summary
/aod.roadmap             # Scaffold quarterly roadmap from completed PRDs with PM sign-off
/aod.okrs                # Scaffold OKR document with standard template and PM sign-off
/aod.models              # See and change each agent's model and effort (aod.models.yaml); sync, set, or ask in plain language
```

### Orchestration & Lifecycle Commands

```bash
/aod.run [--autonomous]  # Full lifecycle orchestrator — chains all 6 stages (Discover, Define, Plan, Build, Deliver, Document) with governance gates; --autonomous runs without pausing for your acceptance
/aod.orchestrate         # Multi-feature wave execution from /aod.blueprint output
/execute                 # Execute ad-hoc tasks with automatic agent assignment
/continue                # Generate session handoff file for seamless work resumption
```

### Stack Pack Commands

```bash
/aod.stack use <pack>        # Activate a stack pack (copies rules, generates persona loader, persists state)
/aod.stack remove            # Deactivate the active pack (removes rules, deletes state)
/aod.stack list              # List available packs with active indicator
/aod.stack scaffold          # Scaffold project from active pack's template files
```

### Maintenance Commands

```bash
/aod.update              # Apply upstream template updates to this adopter project
```

Run it after an upstream template release; `make update` is equivalent. Walkthrough: `docs/guides/DOWNSTREAM_UPDATE.md`.

---

## PDL Commands (Optional Discovery)

Use PDL commands for lightweight product discovery before the Triad workflow. PDL is optional — you can start directly at `/aod.define` if you prefer.

```bash
/aod.discover <idea>            # Full discovery flow: capture → score → backlog
/aod.discover --seed <idea>     # Fast-track pre-vetted ideas (auto ICE, skip prompts/PM)
/aod.score #NNN                 # Re-score an existing idea (NNN = GitHub Issue number)
```
