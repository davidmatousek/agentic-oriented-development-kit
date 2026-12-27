---
description: Run the full AOD lifecycle orchestrator — chains all 6 stages (Discover → Define → Plan → Build → Deliver → Document) with session-resilient state and governance gates at every boundary.
---

## User Input

```text
$ARGUMENTS
```

## Overview

Single-command lifecycle orchestrator. Accepts 4 input modes and 2 combinable flags (`--autonomous`, `--dry-run`), and delegates to the `aod-run` skill.

**Usage**: `/aod.run [--autonomous] [--dry-run] <idea | #NNN | --resume | --status [#NNN]>`

**Entry Points**:

| Command | Mode | What It Does |
|---------|------|-------------|
| `/aod.run "Add dark mode toggle"` | New idea | Starts full lifecycle at Discover stage |
| `/aod.run #22` or `/aod.run 22` | Issue | Reads GitHub Issue, resumes from current stage |
| `/aod.run --resume` | Resume | Continues from last state checkpoint on disk |
| `/aod.run --status` | Status | Read-only display of current orchestration state |
| `/aod.run --status #22` | Status | Inferred status for a specific issue (no state file needed) |
| `/aod.run --autonomous #22` | Issue, autonomous | Runs without pausing for your acceptance, with the exceptions the skill names |
| `/aod.run --dry-run "Add dark mode"` | Dry-run | Preview full lifecycle without executing |
| `/aod.run --dry-run #22` | Dry-run | Preview from issue without executing |
| `/aod.run --dry-run --resume` | Dry-run | Preview resume without executing |

**State File**: `.aod/run-state.json` — persisted after every stage transition for session resilience.

**Skill Reference**: `.claude/skills/aod-run/SKILL.md` — full orchestration logic.

## Step 0: Parse Flags

`--autonomous` and `--dry-run` may come before or after the mode argument, in any order. Each is a flag only as a whole word outside quotes, at the start or the end of the user input. The same words inside quotes, or in the middle of an unquoted idea, are part of the idea.

Set `autonomous` and `dry_run` to whether each flag was given, take the flags out of the user input, and trim the rest. Step 1 reads what is left.

`--status` only reads, so it ignores both flags: set both to false and print `Note: {flag} is ignored with --status.` for each one given.

## Step 1: Parse Input Mode

Read the arguments left after Step 0 and determine the entry mode:

1. **Status mode**: Arguments start with `--status`
   - If followed by `#NNN` or `NNN`: set mode = `status`, issue = NNN
   - If no number: set mode = `status`, issue = null

2. **Resume mode**: Arguments equal `--resume`
   - Set mode = `resume`

3. **Issue mode**: Arguments match `#NNN` or are a bare number `NNN` (1-4 digits)
   - Set mode = `issue`, issue = NNN (strip `#` prefix if present)

4. **New idea mode**: Arguments are a quoted or unquoted text string (anything else)
   - Set mode = `idea`, idea = the full argument text (strip surrounding quotes if present)

5. **No arguments**: Display usage help and exit:
   ```
   Usage: /aod.run [--autonomous] [--dry-run] <idea | #NNN | --resume | --status [#NNN]>

   Examples:
     /aod.run "Add dark mode toggle"     Start new lifecycle from idea
     /aod.run #22                        Resume from GitHub Issue #22
     /aod.run --resume                   Continue from last checkpoint
     /aod.run --status                   View current orchestration state
     /aod.run --status #22               View status for issue #22
     /aod.run --autonomous #22           Run issue #22 in autonomous mode
     /aod.run --dry-run "Add feature"    Preview lifecycle without executing
     /aod.run --dry-run #22              Preview from issue without executing
     /aod.run --dry-run --resume         Preview resume without executing

   Lifecycle stages (six): Discover → Define → Plan → Build → Deliver → Document
   Each stage command runs its own governance reviews.
   State is persisted to .aod/run-state.json for session resilience.

   Flags (before or after the mode argument, ignored with --status):
     --autonomous      Run in autonomous mode
     --dry-run         Read-only preview mode, no modifications
   ```

## Step 2: Invoke Orchestrator Skill

Use the Skill tool to invoke `aod-run` with the parsed mode and arguments:

- Pass the determined mode (`idea`, `issue`, `resume`, `status`) and relevant data (idea text, issue number) as context in the skill invocation
- The skill handles all orchestration logic, state management, and stage delegation

Format the invocation as:
```
Mode: {mode}
Issue: {issue_number or "none"}
Idea: {idea_text or "none"}
DryRun: {true or false}
Autonomous: {true or false}
```

The `aod-run` skill will take over from here.

## Expected Behavior by Mode

The six stages are Discover → Define → Plan → Build → Deliver → Document.

### New Idea (`"text"`)
1. Creates the state file at Discover
2. Chains through: Discover → Define → Plan → Build → Deliver → Document
3. Each stage command runs its own governance reviews
4. On session overflow: state is on disk, resume with `--resume`

### Issue (`#NNN`)
1. Reads the GitHub Issue and the feature's files
2. Counts Define and Plan as done only when their files pass the stage check
3. Starts at the first stage that is not done

### Resume (`--resume`)
1. Reads `.aod/run-state.json` and validates schema
2. Checks Define and Plan from their files again
3. Detects stale state (>7 days) and asks for confirmation (an autonomous run resumes without asking)
4. Continues from the first stage that is not done

### Status (`--status`)
1. Read-only display — never modifies state or artifacts
2. Shows the six-stage map, feature name, governance gate results
3. With `#NNN`: infers status from disk artifacts and the GitHub label if no state file

### Autonomous (`--autonomous`)
1. Combinable with idea, issue, or resume modes; asks no consent question
2. A new run is autonomous only with the flag. A resumed run keeps its saved mode, and the flag switches an interactive one on
3. Stage commands get `--autonomous`. The run approves and overrides nothing on its own; the skill says when it halts or still asks you

### Dry-Run (`--dry-run`)
1. Read-only preview — never modifies state, git, or GitHub
2. Shows the six stages (EXECUTE/SKIP), governance gates, and expected artifacts
3. Combinable with idea, issue, or resume modes
4. Exits immediately after preview display
