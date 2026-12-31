---
name: aod-blueprint
description: >-
  Unified project setup and story generation skill that auto-detects new vs
  existing projects from git and GitHub. Two modes: first-run (asks, then
  creates the GitHub repo) and subsequent-run (adds new stories, skipping
  duplicates). Generates ICE-scored, dependency-ordered stories as GitHub Issues
  and outputs a consumer guide. Use when a developer invokes /aod.blueprint to
  bootstrap or extend a project.
user-invocable: false
---

# /aod.blueprint Skill

## Purpose

Unified project setup and story generation in a single command. The skill auto-detects whether the current project is new or existing, then runs the appropriate workflow:

1. **First-Run** -- Asks before creating the GitHub repo, runs interactive intake, generates stories, creates issues
2. **Subsequent-Run** -- Skips setup, runs interactive intake, adds new stories, skipping duplicates of existing issues

Both modes end with issue creation, consumer guide generation, and a completion report.

---

## Step 0: Prerequisites Check

Run `gh --version`, then `gh auth status`, via Bash tool.

- If both succeed, display "Prerequisites OK" and continue to Step 1.
- If `gh --version` fails, display the following error and STOP:

```
ERROR: GitHub CLI (gh) is not installed or not in PATH.
Install it from https://cli.github.com/ and run `gh auth login` to authenticate.
```

- If `gh auth status` fails, display the following error and STOP:

```
ERROR: GitHub CLI (gh) is not authenticated.
Run `gh auth login` and try again.
```

---

## Step 1: Auto-Detection

Determine the project name and the repository, then set the execution mode. Nothing is changed in this step.

### 1.1: Check for a Git Repository

Run `git rev-parse --show-toplevel`. If it fails, take the first row of the table in Step 1.5 and STOP. Otherwise run all later commands from the printed directory (it holds `.env`).

### 1.2: Derive Project Name

```bash
bash -c 'source .aod/scripts/bash/github-lifecycle.sh && _aod_gh_origin_url'
```

- Success: `origin` exists. The command prints `https://{host}/{owner}/{name}`, whatever form the remote URL has. Store `{owner}/{name}` as `{origin_repo}` and `{name}` as `{project_name}`.
- Failure: no `origin`. Run `basename "$(pwd)"` and store the result as `{project_name}`.

In `{project_name}`, replace any character other than letters, digits, `_`, `.` and `-` with `-`.

### 1.3: Resolve the Repository

The Bash tool runs zsh, so call the resolver exactly like this:

```bash
bash -c 'source .aod/scripts/bash/github-lifecycle.sh && aod_gh_resolve_repo && printf "%s\t%s\n" "$AOD_REPO" "$AOD_REPO_SOURCE"'
```

On success, store the two fields as `{repo}` and `{source}`. On failure, keep the `[aod]` message. If it says a value `is not owner/name`, display it and STOP: a typo is never replaced by a guess.

### 1.4: Check the Repository on GitHub

Only when Step 1.3 succeeded:

```bash
gh repo view {repo} --json nameWithOwner -q .nameWithOwner
```

- Success: the repository exists.
- `gh`'s not-found result (`Could not resolve to a Repository`): it is not on GitHub.
- Any other failure (network, rate limit, no access): display `gh`'s message and STOP.

### 1.5: Set Mode

Compare `{origin_repo}` with `{repo}` case-insensitively.

| Condition | Result |
|---|---|
| Not a git repository | STOP: run `git init` first |
| Resolver fails, `origin` exists | STOP: fix `origin` or set `AOD_REPO=owner/name` |
| Resolver fails, no `origin` | `first-run`; set `{repo}` = `{gh_user}/{project_name}`, with `{gh_user}` from `gh api user -q .login` (if that fails, display `gh`'s message and STOP) |
| `{repo}` exists on GitHub, `origin` exists | `subsequent-run` |
| `{repo}` exists on GitHub, no `origin` | STOP: run `git remote add origin https://github.com/{repo}.git`, then rerun |
| `{repo}` not on GitHub, no `origin` or `{origin_repo}` is `{repo}` | `first-run` |
| `{repo}` not on GitHub, `{origin_repo}` is another repository | STOP: `origin` is not `{repo}`. To create `{repo}`, run `git remote rename origin upstream`, then rerun; if `AOD_REPO` or `GH_REPO` is wrong, correct it instead |

### 1.6: Display Detection Result

```
Mode: {first-run|subsequent-run}
Project: {project_name}
Repository: {repo} (from {source})
```

When the resolver failed, the last line is `Repository: none`. Continue to Step 2.

---

## Step 2: First-Run Setup

**If `mode = subsequent-run`**: Skip this step and continue to Step 3.

### 2.1: Ask Before Creating

Use AskUserQuestion: "Create the GitHub repository {repo}?" with options:
- "Create private (Recommended)"
- "Create public"
- "Stop"

On "Stop", display "Nothing was created." and STOP.

### 2.2: Create the Repository

```bash
gh repo create {repo} --private   # or --public, as chosen
```

When there is no `origin`, add `--source=. --remote=origin`. If the command fails, display `gh`'s message and STOP.

### 2.3: Resolve Again

Run the resolver command from Step 1.3, store `{repo}` and `{source}`, and display `Repository: {repo} (from {source})`. If it fails, display its message and STOP. Continue to Step 3.

---

## Step 3: Story Generation

### 3.1: Capture Idea (Stage 1)

Use AskUserQuestion to capture the project idea:

```
Question: "Describe your project idea (what are you building and why?)"
```

Store as `{idea_description}`. If the idea is too thin to write stories from, ask for more detail:

```
Question: "Your idea description is brief. Add more detail about what the project does, the problem it solves, or key workflows (aim for 2-3 sentences)."
```

Ask at most two times. If it is still thin, accept it as-is with the note: "Note: Idea description is brief. Generated stories may need refinement."

### 3.2: Capture Target User

Use AskUserQuestion:

```
Question: "Who is the target user for this project?"
```

Store as `{target_user}`.

### 3.3: Capture Key Capabilities

Use AskUserQuestion:

```
Question: "List 3-5 key capabilities this project needs (one per line)"
```

Store as `{capabilities}`.

### 3.4: Confirm Summary

Display the captured information:

```
BLUEPRINT INTAKE SUMMARY

Idea: {idea_description}
Target User: {target_user}
Key Capabilities:
  1. {capability_1}
  2. {capability_2}
  ...
```

Use AskUserQuestion: "Does this look right?" with options:
- "Yes, proceed to stack selection"
- "Edit idea"
- "Edit target user"
- "Edit capabilities"

If "Yes": proceed to Step 3.5. Otherwise loop back to the relevant step.

### 3.5: Stack Selection (Stage 2)

Read `.aod/stack-active.json` using the Read tool.

**If file exists with valid JSON and a `pack` field**:
1. Extract `{pack_name}`, read `stacks/{pack_name}/STACK.md` (first 20 lines) for `{stack_description}`
2. Display: "Active pack detected: {pack_name} ({stack_description})"
3. AskUserQuestion: "Use this pack for story generation?" — "Yes" or "Select different stack"
4. If "Yes": store `{selected_pack} = {pack_name}`, proceed to Step 3.6

**If no active pack or user wants different**:
1. Glob `stacks/*/STACK.md`. If packs found, display numbered list and ask user to select, with options for "Help me choose" and "Custom stack"
2. If "Help me choose": ask 4 guided questions (project type, deployment, language, database), recommend best-fit pack
3. If "Custom stack" or no packs exist: AskUserQuestion "Describe your technology stack (languages, frameworks, database, deployment target)". Store as `{custom_stack_description}`, set `{selected_pack}` to empty

### 3.6: Generate Stories (Stage 3)

**If `{selected_pack}` is set**: Read `stacks/{selected_pack}/STACK.md` for full stack context.
**If custom stack**: Use `{custom_stack_description}` as stack context.

Generate 6-10 stories from the captured idea, capabilities, and stack. Each story must include:
- **Title**: Short descriptive name
- **Description**: 1-2 sentence summary
- **User Story**: As a {target_user}, I want {capability}, so that {benefit}
- **ICE Score**: Impact (1-10), Confidence (1-10), Effort (1-10)
- **DoD Checklist**: 3-5 concrete acceptance criteria

Order by dependency tier: **Foundation → Core → User-Facing → Polish**.

Display all stories to the user for confirmation before proceeding. Use AskUserQuestion: "Confirm these stories?" — "Yes, create issues" or "Regenerate stories". If regenerate, re-run generation with user feedback.

Store confirmed stories as `{stories}` list. Continue to Step 4.

---

## Step 4: Issue Creation with Deduplication

`create-issue.sh --skip-existing` skips a story when an issue, open or closed, already has the same title (case-insensitive), including one created earlier in this run. It never edits an existing issue.

For each story in `{stories}`, in order, run:

```bash
bash .aod/scripts/bash/create-issue.sh --skip-existing --title "{story_title}" --body "{formatted_body}" --stage discover
```

The `{formatted_body}` must include: user story, ICE score breakdown, DoD checklist, dependency tier, and description. Keep the shell from expanding `$`, backticks or quotes in the title and body: pass each as a quoted heredoc, `"$(cat <<'EOF' ... EOF)"`.

Read the result of each call:

| Exit code | stdout | Result |
|---|---|---|
| 0 | issue number | Created |
| 3 | issue number | Duplicate of that existing issue, which is unchanged |
| Anything else (1, or 0 with empty stdout) | — | Not created: keep the `[aod]` message as the reason and go on |

Run `sleep 1` between calls (rate limit protection). Build each issue URL as `https://github.com/{repo}/issues/{number}`.

Store the outcome, number and URL or reason of every story as `{issue_results}` for Steps 5 and 6.

---

## Step 5: Consumer Guide Generation

### 5.1: Load Template

Read `BLUEPRINT_TEMPLATE.md` (co-located with this SKILL.md in `.claude/skills/aod-blueprint/`) via the Read tool.

### 5.2: Generate Guide Content

Replace all template placeholders with actual values:
- `{project_name}`: from Step 1.2
- `{idea_description}`, `{target_user}`, `{capabilities_list}`: from Step 3 intake
- `{stack_description}`: from `{selected_pack}` STACK.md description, or `{custom_stack_description}` if custom
- `{date}`: current date (YYYY-MM-DD)
- `{story_*}` fields: from `{stories}` list
- `{issue_number}`, `{issue_url}`: from `{issue_results}` (Step 4); for a story that was not created, write "not created"
- Tier groupings for execution order table

Derive `{PROJECT}` as SCREAMING_SNAKE_CASE from `{project_name}` (e.g., `my-project` → `MY_PROJECT`).

### 5.3: Write Guide (Non-Blocking)

Write the generated guide to `docs/guides/BLUEPRINT_{PROJECT}.md` via Write tool. If the file already exists, Read it, overwrite it (the guide is fully regenerated), and say so in the report.

- If write succeeds: Display "Consumer guide written to docs/guides/BLUEPRINT_{PROJECT}.md"
- If write fails: Display "Warning: Guide generation failed. Issues are created — guide can be regenerated by re-running /aod.blueprint." Continue to Step 6 regardless.

---

## Step 6: Completion Report

Display a summary of everything that was done:

```
BLUEPRINT COMPLETE

Mode: {first-run|subsequent-run}
Repository: {repo}
Stories: {story_count} generated

Created ({created_count}):
  #{number} {title} - {url}
Skipped duplicates ({skipped_count}):
  {title} - existing #{number}
Not created ({failed_count}):
  {title} - {reason}

Guide: docs/guides/BLUEPRINT_{PROJECT}.md {(overwrote the existing guide) | (not written: reason)}

Next step: /aod.run
```

---

## Edge Cases

- **`gh` CLI not installed or not authenticated**: Fast-fail at Step 0, before any change.
- **An issue cannot be created** (rate limit, network, permissions): Report it and continue with the remaining stories. A rerun skips the issues already created and creates the rest.
- **User aborts at any intake step**: Exit gracefully. No issues are created; a repository created in Step 2 remains.
- **Generated story count outside 6-10**: Adjust during generation — merge small stories if >10, expand scope if <6.

---

## Constraints

- **Issue creation script**: All GitHub Issue creation must use `.aod/scripts/bash/create-issue.sh`, not raw `gh issue create`.
- **Bash 3.2 compatibility**: Any inline bash scripts must avoid `declare -A`, `${var^}`, `readarray`, `|&`, `&>`.
- **Non-fatal pattern**: Guide generation (Step 5) must never block the completion report.
