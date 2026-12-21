# CLAUDE.md - {{PROJECT_NAME}}

<!-- Context Budget: Target <100 lines (justified: return policy of 15 lines / ~200 tokens saves 9K-36K tokens/session) -->

## Core Constraints
- **Product-Led**: Start with product vision, PRDs, and user stories
- **Source of Truth**: `.aod/spec.md`
- **Validation Required**: Run `/aod.analyze` before PRs
- **Local-First**: Always supports local `.aod/` file workflows

## Git Workflow
Always use feature branches (`NNN-descriptive-name`); never commit to main directly. Full rules: `.claude/rules/git-workflow.md`.

## Project Structure
```
{{PROJECT_NAME}}/
├── .claude/           → Agents, skills, commands, design archetypes
├── .aod/              → Active feature workspace (spec.md, plan.md, tasks.md)
├── brands/            → Brand identity assets (vision + design tokens)
├── specs/             → Archived feature artifacts (per-feature history)
├── docs/              → Product, architecture, devops docs
├── scripts/           → init.sh, check.sh
├── stacks/            → Stack packs (conventions, personas, scaffolds)
└── CLAUDE.md          → AI agent context
```

## Context Discovery
Load docs by task domain via `.claude/rules/context-loading.md`. Product docs: `docs/product/README.md`.

## Commands
Full command list: `.claude/rules/commands.md`.

## SDLC Triad Governance
PM defines What & Why, Architect defines How, Team-Lead defines When & Who. Sign-off requirements: `.claude/rules/governance.md`.

## Deployment Policy
All deployments must go through the devops agent. Never deploy without verification. Details: `.claude/rules/deployment.md`.

## Subagent Return Policy
Subagents return at most 15 lines ending in `DETAILS: <results file>`; full detail goes to
`.aod/results/`. Canonical text: `.claude/agents/_AGENT_BEST_PRACTICES.md` § Return Contract.

## Key Principles
- **Vision First**: `/aod.define` (includes vision) → `/aod.plan` (spec → plan → tasks)
- **Definition of Done**: 3-step validation before marking complete

## Context Boundaries
**EXCLUDE**: `archive/`, `node_modules/`, `.git/`, `*.log`
**FOCUS**: `.aod/`, `docs/`, `.claude/`, current feature branch

## Tips
- Use `make review-spec` or `make review-plan` for manual governance checks

## Recent Changes
See [CHANGELOG.md](CHANGELOG.md) for the full release history.
