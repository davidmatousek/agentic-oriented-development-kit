# Git Workflow

<!-- Rule file for {{PROJECT_NAME}} -->

## Overview

All development must use feature branches (`git checkout -b NNN-feature-name`). Never commit to main directly.

**Auto-create branches**: When a workflow command (e.g., `/aod.plan`, `/aod.spec`) detects you are on `main`, create the feature branch and switch to it without asking: feature branches are mandatory.

---

## Branch Naming

**Format**: `NNN-descriptive-name`
- **NNN**: GitHub Issue number, zero-padded to 3 digits (e.g., `001`, `002`, `012`)
- **descriptive-name**: Kebab-case description (e.g., `initial-feature`, `user-auth`)

---

## Commit Standards

- Use conventional commits format when possible (feat:, fix:, docs:, etc.)
- Keep commits atomic and focused on single changes
- Reference GitHub Issue numbers in commit messages (e.g., "feat(021): add dark mode")

---

## PR Policies

- Link PR to feature spec (`specs/NNN-feature-name/spec.md`)
- Ensure CI/CD passes before merge
- Require at least one approval (if team workflow)

### Draft PR Lifecycle

Open a **draft PR early** (at branch creation) and mark it ready at delivery:

1. **Plan stage**: `/aod.plan` creates the branch, pushes it, and opens a draft PR via `gh pr create --draft`
2. **Build stage**: Wave commits are pushed to the branch incrementally — the draft PR shows progress
3. **Deliver stage**: `/aod.deliver` marks the PR ready via `gh pr ready` — this signals "ready for review/merge"

**Why draft-first**: Provides remote backup during long builds, gives visibility into in-progress work, and enables early review comments. The squash-merge at delivery still produces a clean `main` history.

<!-- pr_per_cycle:single -->
#### Draft PR lifecycle (single mode)

With `pr_per_cycle: single`, one PR carries the whole cycle. `/aod.deliver` marks it ready (`gh pr ready`) but does not merge; `/aod.document` then runs on the same feature branch and merges the PR once through `pr-closeout.sh`. No `{NNN}-document-stage` branch or second PR is created. Split mode is unchanged. See ../../docs/guides/PR_PER_CYCLE.md.
<!-- /pr_per_cycle:single -->
