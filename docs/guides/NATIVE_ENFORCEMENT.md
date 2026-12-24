# Native Enforcement Guide

Feature 209 moves AOD's governance rules from prose onto Claude Code's own mechanisms: agent tool limits, frontmatter hooks, settings hooks, worktree isolation and path-scoped rules. This guide is for adopters. It says what changes for you, what you need to set up, and where the limits are.

**Requirements**: Claude Code 2.1.331 or later, and `jq` on your `PATH` (the reviewer guard needs it; the deploy guard needs it once you configure patterns). Design record: [ADR-017](../architecture/02_ADRs/ADR-017-native-enforcement.md).

---

## What changes for you

Read this list first. Each item is a change you may notice in a project that already runs AOD.

- **(a) A Stop hook on all 13 AOD agents.** An agent must write its full output to `.aod/results/<agent>.md` and return 15 lines at most, ending in one `DETAILS: <path>` line. If the return is longer, or the file is missing, the hook blocks and the agent rewrites its return. Your own ad-hoc spawns of AOD agents must follow the same shape. AOD agents you have modified are checked too. Agents AOD did not ship are not hooked; copy the "Return Contract" section of `.claude/agents/_AGENT_BEST_PRACTICES.md` into them if you want the same shape.
- **(b) Reviewers no longer author build tasks.** The four reviewers (product-manager, architect, team-lead, code-reviewer) cannot edit files. `/aod.plan` marks every reviewer task `[RO]` (read-only). In a tasks file with `[RO]` markers, `/aod.build` reroutes an unmarked reviewer task to a writer agent and prints a notice. In an older file with no markers, a reviewer task stays with the reviewer unless its first verb is an authoring verb such as Write, Add, Update or Create. If your `agent-assignments.md` is in flight, expect a reroute notice. `/execute` also never assigns authoring work to a reviewer.
- **(c) The revision-file flow.** When a reviewer wants a document changed, it writes a revision file instead of editing. The main session shows you the diff and applies it only after your confirmation where a warning appeared. This affects `/aod.define`, `/aod.plan` and `/aod.deliver`. See [The revision-diff flow](#the-revision-diff-flow).
- **(d) Unconditional blocks on GraphQL and `curl` merges.** The heal-merge guard blocks a GraphQL `mergePullRequest` or `enablePullRequestAutoMerge` mutation, and a `curl` to a `/pulls/<n>/merge` URL, whatever the PR's labels. AOD never uses these forms. A human merges in the GitHub UI or in their own terminal.
- **(e) `jq` is required.** Without it the reviewer guard blocks every reviewer tool call, reads included, so Triad reviews in `/aod.plan` and `/aod.build` stop. The heal-merge guard also blocks any Bash command that mentions `merge`, and once deploy patterns are configured, every Bash command is blocked. Each block says why. Install `jq` before you run `/aod.update`.
- **(f) Headless `/aod.run` needs a trusted workspace for reviewer enforcement.** The reviewer guard and the return check live in agent frontmatter, and Claude Code skips project-subagent hooks in a folder you have never trusted. See [Trust and headless runs](#trust-and-headless-runs).
- **(g) New adopters get the settings guards by default; existing adopters get a notice.** The template's `settings.json` registers both guards, so a project started from this release has them. If you already have a `settings.json`, AOD never edits it. You see the snippet in a notice, one update later. See [New and existing adopters](#new-and-existing-adopters).
- **(h) The rename.** The internal `~aod-*` skills are now `aod-*` and are not user-invocable. If you modified one of the old copies, `/aod.update` keeps it and lists it for your review instead of deleting it.
- **(i) Reviewers cannot run tests themselves.** Their Bash is a read-only allowlist. A reviewer that wants a test run files a `## REPRO REQUEST` in its results file, and the main session runs it. See [REPRO REQUEST](#repro-request).
- **(j) `/aod.build` now commits and pushes on its own.** Before a wave with two or more writers it commits the tree as `chore(NNN): pre-wave {N} base`. Each isolated writer's work is committed in its worktree as a wip commit and merged back with a `merge <task> (<agent>)` commit. After the wave's tests it makes the wave commit `feat(NNN): wave {N}` and pushes under the draft-PR policy. If two writers' changes conflict, the build **halts**, names **both** tasks and the files, keeps the conflicting writer's worktree, and resolves nothing. `/aod.build` also adds `.claude/worktrees/` to its ignore list, and you should add the same line to your `.gitignore`. See [Worktree isolation](#worktree-isolation).
- **(k) The design and economy rules are path-scoped.** `design-quality.md`, `design-context-loader.md` and `code-economy.md` load only after the session touches a matching file, no longer in every session. AOD's own writer agents Read them as their first step, so nothing is missed. **Your own writer agents need the same first-step Read**: add a line telling them to Read `.claude/rules/code-economy.md` (and both design rules when the task touches HTML, CSS or a UI framework file) before their first write. Without it, a subagent that has not yet touched a matching file may not have the rule in context.

---

## The settings snippet and how to apply it

Two guards run from `settings.json` (they are not agent frontmatter). The snippet is `.claude/hooks/settings-snippet.json`:

```json
{
  "worktree": { "baseRef": "head" },
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          { "type": "command", "command": "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/deploy-guard.sh", "timeout": 10 },
          { "type": "command", "command": "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/heal-merge-guard.sh", "timeout": 20, "onFailure": "block" }
        ]
      }
    ]
  }
}
```

To apply it, merge these keys into your `.claude/settings.json` (or `.claude/settings.local.json` for a personal setup):

- `worktree.baseRef: "head"` makes isolated writers start from your current commit instead of the remote default branch. Without it `/aod.build` still works, because each writer pins its own base, but a wave falls back to running sequentially if the pin fails.
- If you already have a `hooks.PreToolUse` entry with `"matcher": "Bash"`, add the two command objects to its `hooks` array instead of adding a second entry.
- AOD never edits your `settings.json`. `/aod.update` only reports what is missing.

Run [the enforcement check](#the-enforcement-check) afterwards. It should report `settings=ok`.

---

## New and existing adopters

`.claude/settings.json` ships with the template. What you get depends on when you started.

| You are | What you get |
|---|---|
| A **new adopter** (project started from this release) | Both guards and `baseRef: "head"` registered by default. Nothing to apply. |
| An **existing adopter** | Your own `settings.json` stays as it is. The enforcement notice shows the snippet; you apply it by hand. |

The reviewer guard and the return check ship in agent frontmatter, so both groups get them through `/aod.update` with no setup. Only the two settings guards and `baseRef` need the snippet.

---

## Trust and headless runs

Claude Code runs a project subagent's frontmatter hooks **only in a trusted workspace**. In a folder you have never opened interactively and accepted the trust dialog for, those hooks are skipped silently, in interactive and `claude -p` runs alike. A parent folder's trust does not count. Settings hooks (the two guards above) run either way.

For AOD this means the reviewer guard and the return check are off in an untrusted workspace. Typical cases:

- a fresh clone that you run headless, for example `/aod.run` in CI or a scheduled job;
- a git worktree or a copied directory you never opened.

To enable them, open the folder in an interactive Claude Code session once and accept the trust dialog. AOD does not add a second, settings-level reviewer guard, because that would need two copies of one rule. Instead the enforcement check tells you the state. It is a notice, never a gate: work proceeds either way.

---

## The enforcement check

`bash .aod/scripts/bash/enforcement-check.sh` reports three things and always exits 0.

| Item | What it checks | Values |
|---|---|---|
| `version` | `claude --version` against the 2.1.331 minimum | `ok`, `old`, `unknown` |
| `trust` | the trust record for this folder in `~/.claude.json` | `yes`, `no`, `unknown` (file, `jq` or the project key is missing) |
| `settings` | that `settings.json` or `settings.local.json` registers `deploy-guard.sh` and `heal-merge-guard.sh` under `PreToolUse` and sets `worktree.baseRef` to `"head"` | `ok`, `missing:<list>`, `unknown` |

Modes: `--notice` prints one `[aod] enforcement:` line plus guidance for each item that is not ok (and the snippet when settings are missing); `--json` prints the same data for scripts.

It runs automatically as a non-blocking notice at the start of `/aod.plan`, `/aod.build` and `/aod.run`, and at the end of `/aod.update`, including an update that finds nothing to do. `unknown` is not an error. It means the check could not read the source, for example when `jq` is absent.

---

## The reviewer guard

Each reviewer agent runs a guard on every tool call. It allows reading, and it allows writing only the reviewer's own results files (`.aod/results/<agent>[-<suffix>].md` and `.revision.md`). It also allows `SubagentHandback`, the tool that returns the reviewer's report in auto mode. Bash goes through a read-only allowlist of commands and flags (`git log`, `git diff`, `grep`, `ls`, `jq`, `gh pr view` and similar). An unknown command or flag is blocked, and the message says what to do instead.

Costs you will see in reviewer output:

- **Quote patterns and globs.** `grep -E 'a\|b'`, not an unquoted pattern. A glob must start with a literal non-dash character, so write `./*.md` and not `*.md`. An unquoted `--include=*.md` is blocked.
- **No substitution or brace expansion.** `$(...)`, backticks, heredocs, `$'...'`, unquoted `{a,b}` and variable expansion are blocked.
- **8 KB command cap.** Longer commands are blocked.
- **Some tools are off.** `yq eval` and `jq` filters that name the environment (`env`, `$ENV`, `.env`) are blocked.
- **To run something, use a REPRO REQUEST.** That is the sanctioned route (see below).

**MCP tools.** A reviewer may call an MCP tool only when its name starts with `get`, `list`, `read`, `search`, `view` or `describe` and contains no mutating word. Browser and device tools (server or tool names containing `browser`, `chrome`, `playwright`, `devtools`, `computer`, `devices` and similar) are blocked for reviewers, because they act in your signed-in browser and can surface tokens. `WebFetch` and `WebSearch` stay allowed. This rule limits MCP **by name, for repository integrity**. It is not a confidentiality control: a read-named tool on a connector that holds personal data (mail, documents) still passes. If that matters to you, scope those connectors per agent in your own configuration.

---

## Both guards are tripwires, not guarantees

The deploy guard and the heal-merge guard catch accidents. They do not stop an agent, or a person, that deliberately works around them. Treat them as a reminder at the moment a mistake would happen, with your permissions and PR review as the real barrier.

**Deploy guard.** Blocks a Bash command that matches a pattern you configured, unless the calling agent is `devops`. With no pattern configured it does nothing. It matches any word offset, so it also catches `sudo vercel deploy`, `( vercel deploy )` and `if ok; then vercel deploy; fi`.

**Heal-merge guard.** Blocks merging a PR labelled `e2e-heal` through `gh pr merge`, `gh api .../pulls/<n>/merge`, a GraphQL merge mutation, or `curl` to a merge URL. It looks up the PR's labels before deciding, and blocks when it cannot verify them (a lookup failure, a timeout, a `cd` or `GH_REPO` that makes the target repository unclear, or an unknown flag). `bash .aod/scripts/bash/pr-closeout.sh` is not inspected, because the script filters `e2e-heal` PRs itself.

**Known false positives.**

- *Deploy guard*: `echo vercel deploy`, and any command the guard cannot parse that merely mentions a configured pattern (for example a commit message passed through `$(cat <<EOF ...)`). Opt-in tripwire, rare, one retry. If the command is not a deploy, write the text to a file and pass it with `-F`/`--file` (for example `git commit -F <file>`); the block message says so.
- *Heal-merge guard*: a heredoc commit or PR body that mentions `gh pr merge` blocks as "unparseable command that looks like a PR merge". Write the text to a file and use `git commit -F <file>` or `gh pr create --body-file <file>`. A plain quoted `-m "... gh pr merge ..."` passes.

**Known limits (not detected).** Multi-step indirection (`$X$Y pr m${Z}erge`, `$(printf ...)`), aliases defined earlier in the session, shell functions, brace expansion in a deploy command, and scripts or wrappers that deploy or merge internally. Deploy patterns match contiguous words only. A few low-severity forms are also known: on Linux or WSL a reviewer's recursive `grep`, `rg` or `find` rooted at `/` or `/proc` can read process environments, and indirection hidden in a heal-merge command larger than 8 KB passes.

**What happens when a guard fails.** Claude Code treats a hook that crashes, times out or cannot start as non-blocking unless the registration says `onFailure: block`. AOD sets it on the reviewer guard and the heal-merge guard, so they fail **closed**. The deploy guard and the return check are **fail-open by design**: a bug in them must never block ordinary work in a project that did not opt in. Inside the deploy guard, once a command has matched a pattern, any error blocks.

---

## Turning enforcement off

Use this when a guard blocks legitimate work and a fix has not shipped yet, for example during a `jq` outage, after a Claude Code regression, or on a wrong block.

- **Reviewer guard or return check (agent frontmatter).** Delete the `hooks:` entry, and for a reviewer the `disallowedTools:` line, from the agent file in `.claude/agents/`. The change takes effect in new sessions. The agent then counts as modified: `/aod.update` keeps your copy and lists it for review instead of overwriting it, so restore the shipped file when you want enforcement back.
- **Deploy guard or heal-merge guard (settings).** Remove the registration from `.claude/settings.json`. For a deploy guard you configured, emptying `deploy-patterns.local` is enough, because with no active pattern it does nothing.
- **All settings hooks for one session or one machine.** `"disableAllHooks": true` in `.claude/settings.local.json`, or `--settings '{"disableAllHooks": true}'` for a single run, turns off every settings-level hook. That includes AOD's board-sync hook (`reconcile-board.sh`) and any hooks of your own. Claude Code's documentation does not say whether it also covers agent-frontmatter hooks, so use the agent-file route above for those.

To undo the whole feature after you have updated, see the rollback steps in [ADR-017](../architecture/02_ADRs/ADR-017-native-enforcement.md) (Consequences, Mitigation).

---

## Deploy patterns

Patterns live in two files:

- `.claude/hooks/deploy-patterns.default` ships with comments only (examples per stack pack). AOD may overwrite it on update.
- `.claude/hooks/deploy-patterns.local` is yours. AOD never overwrites it. Create it and add the patterns you want.

**Format**: one pattern per line, 1 to 6 space-separated words. Lines starting with `#` and blank lines are ignored. Patterns are data and are never executed. There is no regex.

**Matching**:

- The pattern's words must appear next to each other, in order, starting at **any word** of any command segment. `vercel deploy` also matches `npx -y vercel deploy` and `( vercel deploy )`.
- A `*` word matches exactly one word. A flag and its value are two words, so `vercel * * deploy` matches `vercel --token T deploy`.
- Words must be contiguous. A flag between your words breaks the match unless you add a `*` for it. Write one pattern per variant you use: `npm run deploy` and `npm run deploy:prod` are separate, and `make deploy` and `make * deploy` (for `make -C x deploy`) are separate.
- A command the guard cannot parse (a `$( )`, backticks, a heredoc, a control character, or over 8 KB) is matched as plain text with punctuation turned into spaces. This is where false positives come from.

Example `deploy-patterns.local`:

```
vercel deploy
vercel --prod
vercel * * deploy
prisma migrate deploy
supabase db push
npm run deploy
npm run deploy:prod
```

**`jq` is required once any pattern is active.** Without it the guard blocks every Bash command and says so.

---

## Worktree isolation

When `/aod.build` finds two or more writer tasks in one wave message, it gives each writer its own git worktree under `.claude/worktrees/` and merges them back one at a time, in task order.

1. The pre-wave commit records the base (`BASE_SHA`).
2. Each writer pins its worktree to that base as its first action, works, and writes its results file inside the worktree.
3. `worktree-merge.sh` copies the results out, makes a wip commit, and merges with `--no-ff`.
4. The wave's tests run in your main checkout, then the tester, then `/aod.build` marks tasks done, makes the wave commit and pushes.

What you will see:

- **Same-file edits merge when the hunks differ.** Two writers editing different parts of one file merge cleanly.
- **A conflict halts the build.** The message names both tasks and the files. The earlier writer stays merged, the conflicting writer's worktree is kept for you, and nothing is resolved automatically. Re-run the failed task sequentially on top, or resolve by hand.
- **A base drift falls back to sequencing.** If a worktree does not descend from the base, that task re-runs in the checkout after the other writers merge.
- **A writer that touches `tasks.md`, `agent-assignments.md`, `build-review.md`, `.aod/run-state.json` or `.aod/pr-mode/` is refused.** The main session owns those files.
- **The script refuses to run on `main`, `master` or a detached HEAD.**

If you run several checkouts of one repository (linked worktrees), the agent worktrees still land in the **main** checkout's `.claude/worktrees/`. Merge-back works anyway, because it matches on the shared `git worktree list`.

Add `.claude/worktrees/` to your `.gitignore`. Writers do not run your project's tests inside a worktree, because it has no `node_modules` or `.env`; tests run in the main checkout after merge-back.

### `.worktreeinclude` (documented, not shipped)

A fresh worktree contains only tracked files. Claude Code can copy chosen git-ignored files into new worktrees if you list them in a `.worktreeinclude` file at the repository root. AOD does **not** ship this file, because what to copy (a `.env`, a local config) is a decision about your secrets. If your writers genuinely need an ignored file, create one yourself and list only what is required. Keep credentials out of it where you can; AOD's own flow does not need them in a worktree.

---

## REPRO REQUEST

A reviewer cannot run tests. When it needs evidence, it adds a section to its results file:

```markdown
## REPRO REQUEST
- cmd: `bats tests/unit/models_sync.bats`
  expect: all pass
- cmd: `bash tests/unit/reviewer-guard.test.sh`
  expect: 0 FAIL
  mode: in-place
```

Rules:

- Up to 10 commands, one round per review.
- Honored in `/aod.build` (the architect checkpoint and the final review) and `/aod.plan`. Elsewhere the main session replies "REPRO REQUEST not honored".
- The main session shows you every command. `repro-run.sh` decides what runs without your confirmation:
  - your project's own test command (`npm test`, `make test`, `pytest`, or the `test_command` of the active stack pack), with no further argument;
  - a test runner on one file (`bats <file>`, `bash <file>.test.sh`, `bash <file>.bats`, `bash -n <file>`, `pytest <file>`), when git tracks the file and it has no uncommitted changes. A file under `.aod/results/` never runs that way, because a reviewer can write there.
- Anything else the script refuses (exit 4, nothing runs). The main session then asks you about the exact command line, and only after your yes runs it with `--confirmed`, in scratch mode. It also asks you first about a command that has anything but letters, digits, spaces and `_ . / : = @ -`, because the shell reads the line before the script does.
- Under `--autonomous` nothing runs. The request is logged and the reviewer's verdict stands.
- The main session then continues the same reviewer with each command's exit code and output tail.

**`repro-run.sh` is not a sandbox.** It scrubs the environment (tokens and API keys in your shell do not reach the command), runs in a scratch copy outside your repository by default, and compares your checkout, its ignored files and its git hooks and config before and after. That comparison **detects** a change (exit 3) and does not prevent one. A hostile command could still write outside the scratch directory or reach the network. This is why the main session vets every command before it runs. If a run mutates your checkout, the build halts and prints the changed paths and recovery hints; nothing is restored automatically.

**`[RO]` on a non-reviewer task** only turns off worktree isolation for that task. Nothing enforces read-only for tester, debugger or other agents. If you hand-edit `tasks.md`, tag reviewer tasks `[RO]` and leave the marker off tasks that write.

---

## The revision-diff flow

Reviewers cannot edit your documents. To propose a change, a reviewer writes `.aod/results/<agent>-<NNN>-<stage>.revision.md` with the full replacement content for each target file. The main session then:

1. Runs `apply-revision.sh --dry-run --allow <globs> <file>` and shows you the diff for each target.
2. Warns you, and in an interactive run asks you to confirm, if a target would shrink sharply or contains an elision marker such as "rest unchanged".
3. Runs `apply-revision.sh --yes` to write the files.
4. Re-runs the review that asked for the change.

The calling command fixes which files may change. For example, `/aod.plan` lets the Team-Lead's revision file change only `tasks.md`, `agent-assignments.md` and `feasibility-check.md` for the feature, and the Architect's only `plan.md` and the design files beside it. Some paths can never be targets whatever the command asks for: `.claude/**`, `scripts/**`, any `*.sh`, `.github/**`, `CLAUDE.md`, `Makefile`, `.env*` and similar. Paths with non-ASCII characters are refused, and so is content with hidden control or bidirectional characters. In `/aod.deliver` a failed apply is reported as a failure even under `--autonomous`.

---

## Notice timing

You adopt the enforcement notice one update later than the code that prints it. Adopters run their **installed** `update.sh`, which does not yet know about the new check when it applies the update that installs it. So:

1. The first `/aod.update` installs the new scripts, hooks and snippet. It prints no enforcement notice.
2. The next `/aod.update`, including one that finds nothing to do, prints the `[aod] enforcement:` lines, with the snippet if your `settings.json` lacks it.

The notice also appears at the start of `/aod.plan`, `/aod.build` and `/aod.run` as soon as the check script is present, without waiting for a second update.

---

## Related

- Design and decisions: [ADR-017](../architecture/02_ADRs/ADR-017-native-enforcement.md)
- Updating a project: [DOWNSTREAM_UPDATE.md](DOWNSTREAM_UPDATE.md)
- Hook files: `.claude/hooks/` (`reviewer-guard.sh`, `return-check.sh`, `deploy-guard.sh`, `heal-merge-guard.sh`, `settings-snippet.json`, `deploy-patterns.default`)
- Tools: `.aod/scripts/bash/` (`enforcement-check.sh`, `worktree-merge.sh`, `apply-revision.sh`, `repro-run.sh`)
