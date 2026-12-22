---
description: Run the full Plan stage — project-plan → tasks from Define's approved spec — advancing automatically on approval, stopping on rejection
---

## User Input

```text
$ARGUMENTS
```

Consider user input before proceeding (if not empty).

## Overview

Orchestrates the Plan sub-steps in sequence, starting from the spec that `/aod.define` produced. Advances automatically when governance reviews pass (APPROVED). Stops if any review returns CHANGES_REQUESTED or BLOCKED, so the user can fix and re-run `/aod.plan` to resume from where it stopped.

**Flow**: Resolve the issue and branch → Read artifact states → Run sub-steps in sequence (project-plan → tasks) → Stop on rejection or report completion

## Execution

First, print the native-enforcement notice (non-blocking, always exits 0; skip it when the script is absent): `[ -f .aod/scripts/bash/enforcement-check.sh ] && bash .aod/scripts/bash/enforcement-check.sh --notice`.

Then invoke the `aod-plan` skill to perform orchestration. Pass any user arguments through to the skill, which reads `#NNN` from them, and to the sub-commands.

The skill will:
1. Take the issue number from the git branch, or on `main` from `/aod.plan #NNN`
2. Check the PRD and spec.md pair, and stop and name `/aod.define #NNN` when spec.md is missing or the pair is not approved
3. On `main`, open the branch named after the specs directory, then check plan.md and tasks.md for existence and approval status
4. Start from the first sub-step that needs work (skips already-approved artifacts)
5. After each sub-step is approved, automatically advance to the next
6. Stop on CHANGES_REQUESTED or BLOCKED — report what needs fixing, repeating the sub-step's own `Next:` and `Then:` lines when it printed them
7. Report "Plan stage complete" when all three artifacts are approved
