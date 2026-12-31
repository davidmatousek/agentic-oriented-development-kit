# Downstream Update Guide

**Purpose**: Step-by-step guide for AOD template adopters to safely pull upstream AOD-kit template updates into their customized projects.

**Script**: `scripts/update.sh`
**Slash command**: `/aod.update`
**Make target**: `make update`

**Direction**: `upstream → your project` — pulling the latest AOD-kit template changes into your local repo.

---

## Release Notes — No orchestrator service (#216)

`/aod.orchestrate` and the external orchestrator service it called are retired. `/aod.blueprint` and issue creation now need only git and GitHub. `/aod.update` brings the change. It does not edit your own files, so [two edits are yours](#files-to-edit-yourself-orchestrator).

If you skipped the previous release, read the note below this one too ([A plain six-stage run](#release-notes--a-plain-six-stage-run-214)).

### `/aod.orchestrate` is gone

The update removes `.claude/skills/aod-orchestrate/SKILL.md`, which is listed in `.aod/retired-paths.txt`. It does so only if you never changed the file, and only after you confirm or pass `--yes`. A copy you edited stays in your project and is listed under "needs your review" as `modified` (see [Removals](#removals)): save anything you want to keep, then `git rm` it. If your installed updater predates Feature 225, run `/aod.update` twice: the first run installs the new updater, the second removes the file.

To build several features, run `/aod.run` for each one.

### What changes in Blueprint

- `/aod.blueprint` no longer needs the orchestrator service.
- `--demo` is gone.
- It decides from GitHub whether this is a first run, and asks before it creates a repository.
- It skips a story whose title already exists as an issue, open or closed. It never edits an existing issue.

### Issue creation works without `AOD_REPO`

The GitHub scripts now find the repository themselves. The first of these that has a value wins:

1. `AOD_REPO` in the environment
2. `AOD_REPO` in `.env`
3. `GH_REPO`
4. The repository of your checkout's `origin`, as `gh` reports it, if you have write access to it. It is never the `upstream` parent of a fork.

Without write access the scripts stop with a message and send nothing. A clone of the public kit has the kit as its `origin`, so your ideas would otherwise be posted there as public issues. Run `make init`, point `origin` at your own repository, or set `AOD_REPO`.

With neither `AOD_REPO` nor `GH_REPO` set, each process that touches GitHub makes one extra `gh repo view` call. To avoid it, set `AOD_REPO=owner/name` in `.env`. `make init` writes that line for you.

**GitHub Enterprise:** `GH_REPO` in `HOST/OWNER/REPO` form is rejected, and the error names the source. Set `GH_HOST` to your host and `AOD_REPO=owner/name` instead.

`create-issue.sh` also changes in two ways:

- It has a new `--skip-existing` flag. When an issue with the same title exists, it changes nothing and exits 3.
- When no repository can be determined, it exits 1 with a message that names the fix. Before, it crashed with "unbound variable".

### Files to edit yourself (Orchestrator)

The preview does not list your `user` files at all, so work from this table.

| File | Category | What to change |
|---|---|---|
| `.claude/rules/commands.md` | `user` | Delete the `/aod.orchestrate` line. |
| `.aod/config.json` | `user` | If it has a `project_id` key, written by the old orchestrate skill, you can delete that key. Nothing reads it. Keep the rest of the file. This is not the GitHub Projects board ID in `.aod/memory/github-project.json`: leave that one. |

---

## Release Notes — A plain six-stage run (#214)

`/aod.run` is now a plain chain of the six stage commands: Discover, Define, Plan, Build, Deliver, Document. `/aod.update` brings the new command. It does not edit your constitution or your other own files, so [some edits are yours](#files-to-edit-yourself-run).

If you skipped the previous release, read the note below this one too ([One checkpoint, one final review in Build](#release-notes--one-checkpoint-one-final-review-in-build-213)).

### What changes in the run

- **Six stages, and Plan is one stage.** The `spec`, `project_plan` and `tasks` substages are gone. Define and Plan count as done only when their files say so, with the sign-offs and the acceptance. A `stage:*` label, or a file that is merely there, no longer counts.
- **No consent question.** Add `--autonomous` to run without pausing for your acceptance. A new run without it is interactive. Before, the run asked, and the default answer was autonomous, so add the flag wherever you relied on that.
- **The mode is saved.** A resumed run keeps it. `--autonomous` switches a saved interactive run to autonomous. Nothing switches it back.
- **One retry layer.** Each stage command runs its own review rounds and stops after three rejections in a row. The run no longer retries by itself, and its circuit breaker is gone. After the third rejection an interactive run asks you: address now, override with a justification of at least 20 characters, or pause. An autonomous run halts. A blocked review halts the run in either mode.
- **A Stop is remembered.** If you stop at the scope or plan decision, the run asks you again until you accept, even when it is autonomous. The exact rule is the sentence you copy into your [constitution](#update-your-constitution-run). Under the Light tier a Stop lives only in the run state, so deleting `.aod/run-state.json` drops it.
- **A spec finding at Plan goes back to Define.** The run calls `/aod.define` with `--revision`. An autonomous run does this once, and halts at the second finding.
- **`.gitignore` covers more `.env` files.** The kit's copy now ignores `.env*` and keeps `.env*.example`, because `/aod.build` requires `.env*` there. The file is `scaffold`, so `/aod.update` never changes yours. Add the two lines, `.env*` and `!.env*.example`, if you want the same.

### Runs in flight

Nothing to migrate by hand. `/aod.run --resume`, or `/aod.run #NNN`, brings an old state file to the new shape and goes on. `--status` and `--dry-run` only read it.

| The run was saved at | It is now at |
|---|---|
| The `spec` substage | Define |
| The `project_plan` or `tasks` substage | Plan |
| Any other stage | The same stage |

- **The files decide Define and Plan.** Until Build is done, the run checks both again. It does not run one that passes. One that is marked done but does not pass is reopened, and the run says why.
- **A state without a saved mode resumes interactively.** To go on unattended, run `/aod.run --autonomous --resume`.
- **Old states can ask you.** In particular, a state at Build whose spec.md or plan.md has no recorded acceptance (spec.md from before #211, plan.md from before #212) asks once at each of those stages under Standard and Full, and keeps its Build progress. An autonomous run asks too. Under the Light tier the acceptance is recorded without asking.

### Files to edit yourself (Run)

The preview does not list your `user` files at all, so work from this table.

| File | Category | What to change |
|---|---|---|
| `.aod/memory/constitution.md` | `user` | **The important one.** See [below](#update-your-constitution-run). |
| `.claude/rules/commands.md` | `user` | Replace the `/aod.run` line with the one under this table. |
| `README.md` | `user` | If you kept the generated text, the `/aod.run` row of the command table says "(stages 1-5)". Change it to "(all six stages)". |
| `docs/architecture/00_Tech_Stack/README.md` | `user` | If you kept the kit's text, its "Governance cache" line says the cache is still written. It is now cleared, not written. |
| `docs/architecture/03_patterns/README.md` | `user` | If you kept the kit's examples, the circuit-breaker pattern describes the governance circuit breaker of `/aod.run`, which is gone. Remove that example. Nothing runs it. |

For `.claude/rules/commands.md`:

```bash
/aod.run [--autonomous]  # Full lifecycle orchestrator — chains all 6 stages (Discover, Define, Plan, Build, Deliver, Document) with governance gates; --autonomous runs without pausing for your acceptance
```

### Update your constitution (Run)

The change takes your constitution from the kit's version 1.3.0 to 1.4.0. One sentence about acceptance changes. Your tier setting, the sign-offs, the gate counts and Principle XI do not change.

1. **Check that you have the previous change.** Run this from your repo root:

   ```bash
   grep -c "The Build gate" .aod/memory/constitution.md
   ```

   If it prints `0`, first [apply the previous change](#update-your-constitution-build). Then come back.

2. **Replace the old rule.** Find the paragraph under the table in **AOD Lifecycle Model, Governance Tiers**. Replace the sentence that starts "Autonomous runs do not pause for acceptance", and the one after it, "Under the Light tier the acceptance is still recorded without asking.", with this one. Copy it whole and keep it on one line:

   ```markdown
   Autonomous runs do not pause for acceptance in any tier, with one exception: `/aod.run` asks the owner at Define or Plan when the owner stopped there and has not accepted since (an automatic acceptance does not count), or when a resumed or restarted run finds that stage's spec.md or plan.md without an acceptance; under the Light tier it asks only after such a stop.
   ```

   The first sentence of that paragraph, about Infrastructure PRDs, stays. Keep your own rules where they differ.

3. **Edit the version line.** Raise your own version by one MINOR step (1.3.0 becomes 1.4.0) and set Last Amended to today. Keep your Ratified date.

4. Read `git diff .aod/memory/constitution.md`, and commit.

If you do not apply it, `/aod.run` still runs in the new way. But your agents read the constitution too, and can report the run's question after a Stop as a violation.

---

## Release Notes — One checkpoint, one final review in Build (#213)

`/aod.build` used to review the same code several times. It now has one Architect checkpoint and one final review of the whole branch. The Security Scan step and the Economy Gate are gone. `/aod.update` brings the new command. It does not edit your constitution or your other own files, so [some edits are yours](#files-to-edit-yourself-build).

If you skipped the previous release, read the note below this one too ([One-pass Plan](#release-notes--one-pass-plan-212)).

### What changes in Build

- **One Architect checkpoint**, after wave 2, or after the last wave if there are fewer. A new plan can name a later wave, with a reason.
- **One final review**, after the last wave, whatever files changed. The code-reviewer checks security, fit with the spec and plan, and code quality. The security-analyst joins for every security-relevant change: code, scripts, hooks, CI files, dependency files, permissions or settings, auth or secrets handling, and prompt files (commands, skills, agents, rules). That is most builds.
- **A rejection now stops the build until it is settled.** An implementer fixes the findings and the same reviewers look again. After three rejections in a row, or when a reviewer blocks, you decide: fix, override with a written reason, or stop.
- **An unattended run halts there and overrides nothing.** `/aod.run` stops with it and shows the reason. Run `/aod.build` to decide, then `/aod.run --resume`.
- **A changed spec stops the build.** If the PRD or `spec.md` changed after the plan was approved, Build stops at the start and names `/aod.plan #NNN`. Plans written before One-pass Plan (#212) do not record their spec, so Build cannot notice it there.

Wait for `IMPLEMENTATION COMPLETE` before you run `/aod.deliver` by hand: it does not check whether Build stopped at a review. If you override a review in Build, `/aod.deliver` still closes the feature. An overridden sign-off on the plan is different: that one still makes it refuse.

### What went, and what replaces it

| Gone from Build | Now |
|---|---|
| Security Scan step | The final review covers security. If a dependency file changed, Build also runs your package manager's audit command, such as `npm audit`, when it is installed. If it could not run, the summary says so. For a full scan, run `/security` yourself. |
| Economy Gate | Part of the final review. |
| Checkpoints P0, P1 and P2 | The one Architect checkpoint. |
| `--no-security`, `--no-economy` | Still accepted, but they do nothing. Build says so and goes on. No flag skips the checkpoint or the final review. |

The design check stays, and so does `--no-design-check`.

**If you accept risks in `.security/`:** an accepted risk that expires now comes up only when you run `/security`, because Build no longer runs the scan. Run it on a schedule or before each release.

### Files Build writes

`specs/{NNN}-*/build-review.md` is new. It holds the verdicts, the findings, the design check and any override with its reason. Your existing `.security/` files, `security-scan.md`, `economy-check.md` and `design-check.md` stay as they are. Build no longer writes them. If a script or CI job of yours waits for one of them, change it.

### Features you are building now

Nothing is migrated. Run `/aod.build`. It goes on with the unfinished tasks.

| Where the build is | What happens |
|---|---|
| Wave 2 is not done yet | The checkpoint runs after wave 2. |
| Wave 2 or later is done, and an Architect checkpoint of wave 2 or later was approved | That checkpoint counts, if its report is still in `.aod/results/` and no later checkpoint was rejected. Git ignores that directory, so a fresh clone does not have the report. |
| Wave 2 or later is done, without such a report | The checkpoint runs first, before the next wave. |
| All waves are done, but Build had not finished | The checkpoint runs if it is still missing, then the final review. |
| Build had finished | Go on with `/aod.deliver`. |

### Files to edit yourself (Build)

The preview does not list your `user` files at all, so work from this table.

| File | Category | What to change |
|---|---|---|
| `.aod/memory/constitution.md` | `user` | **The important one.** See [below](#update-your-constitution-build). |
| `.claude/rules/commands.md` | `user` | Replace the `/aod.build` line with the one under this table. |
| `.gitignore` | `scaffold` | `.aod/results/` has to be in it. Build adds the line if it is missing. Check whether git already tracks a report there (below). |
| `README.md` | `user` | If you kept the generated text, change "Architect checkpoints" to one Architect checkpoint and one final review: in the problem table, the quick start, the command table and the flow diagram. |
| `.security/README.md` | `user` | If you have it, delete the line "(invoked automatically from `/aod.build` Security Scan step)." and end the line before it with a period. |
| `docs/architecture/README.md`, `docs/architecture/03_patterns/README.md` | `user` | The ADR-008 line and an example name the old flags and steps. Nothing runs them. |

For `.claude/rules/commands.md`:

```bash
/aod.build [--no-design-check]  # Execute the approved tasks in waves, with one Architect checkpoint and one final review; --no-design-check skips the design check (it runs only when a UI file changed)
```

**Reports that git tracks.** Run `git ls-files .aod/results`. If it prints nothing, or only `.aod/results/.gitkeep`, you are done. Otherwise a review can overwrite one of the reports listed, and Build then stops with `files changed`. Take them out of git once `.aod/results/` is in `.gitignore`. They stay on your disk:

```bash
git rm -r --cached .aod/results
git commit -m "chore: stop tracking review reports"
```

**If a script of yours calls `.aod/scripts/bash/repro-run.sh`:** without `--confirmed` it now runs only your project's test command, or a test runner on one committed, unchanged file. It refuses anything else with exit 4. Add `--confirmed` before the `--`, but only after the owner has agreed to that exact command.

### Update your constitution (Build)

The change takes your constitution from the kit's version 1.2.0 to 1.3.0. Your tier setting, the sign-offs and the gate counts do not change. These places do:

- **Principle IX, Pull Request Requirements**: "Security scan passes (no vulnerabilities)" becomes a passed security review. **If your own CI runs a security scanner, keep your line and add the new one.**
- **Principle X, Enforcement**: "PRs without PM and Architect approval are blocked from merge" now names the sign-offs it means.
- **Principle XI, Document Storage Standards**: a new row, "Build Review".
- **AOD Lifecycle Model**: the Build row of the Delivery Phase table, the first paragraph and the Build row under Governance Gates, a new paragraph "The Build gate", and the invariant on "Architect build checkpoints".

1. **Check that you have the previous change.** Run this from your repo root, like the other commands here:

   ```bash
   grep -c "Plan Review and Owner Decision" .aod/memory/constitution.md
   ```

   If it prints `0`, first [apply the previous change](#update-your-constitution-one-pass-plan). Then come back.

2. **Commit your work, then apply the change:**

   ```bash
   p=$(mktemp) &&
   awk '/^## Appendix: constitution changes \(#213\)/{a=1} a && /^````diff$/{f=1;next} f && /^````$/{exit} f' docs/guides/DOWNSTREAM_UPDATE.md > "$p" &&
   git apply --include=.aod/memory/constitution.md "$p"
   ```

   No output means that every part was applied. If one part does not fit, `git apply` prints an error and changes nothing. In that case, in the same terminal:

   ```bash
   git apply --reject --include=.aod/memory/constitution.md "$p"
   ```

   This applies the parts that fit and writes the rest to `.aod/memory/constitution.md.rej`. It ends with an error, which is expected. Do the parts in that file by hand: lines with `-` are the old wording, lines with `+` the new. Keep your own rules where they differ. Delete the `.rej` file when you are done.

3. **If your CI runs a security scanner**, put the line "Security scan passes (no vulnerabilities)" back, above the new one.

4. **Edit the version line by hand.** It is not in the patch, because your dates differ. Raise your own version by one MINOR step (1.2.0 becomes 1.3.0) and set Last Amended to today. Keep your Ratified date.

5. Read `git diff .aod/memory/constitution.md`, and commit.

If you do not apply it, `/aod.build` still runs in the new way. But your agents read the constitution too, and can report the missing checkpoints or the missing security scan as a violation.

---

## Release Notes — One-pass Plan (#212)

> **Newer:** the release above changed `/aod.build`. It now checks too whether the PRD or `spec.md` changed after planning, so where this note says that only `/aod.plan` does, or that nothing changes in Build, read [the newer note](#release-notes--one-checkpoint-one-final-review-in-build-213).
>
> **Newer:** the [#214 release](#release-notes--a-plain-six-stage-run-214) changed `/aod.run`. In the table under "Features you are in the middle of", a run saved at Build does not always just go on: under Standard and Full it first asks you when `spec.md` or `plan.md` has no recorded acceptance. See [Runs in flight](#runs-in-flight).

`/aod.plan` now writes `plan.md` and `tasks.md` together, has them reviewed once, and asks you once whether this is the plan to build. `/aod.project-plan` and `/aod.tasks` are retired. `/aod.update` brings the new command. It does not edit your constitution or your other own files, so [some edits are yours](#files-to-edit-yourself-one-pass-plan).

If you skipped the previous release, read the note below this one too ([One-pass Define](#release-notes--one-pass-define-211)).

### What changes in Plan

| You used to run | Run this now |
|---|---|
| `/aod.project-plan` | `/aod.plan #NNN` |
| `/aod.tasks` | `/aod.plan #NNN` |
| either one with `--revision` | `/aod.plan #NNN --revision {what to change}` |

`NNN` is the issue number of your feature. The text after a command says what you want, in your own words.

- **One review.** The product manager, architect and team-lead review both files together. The team-lead now signs `plan.md` too, and writes the task assignments and the timeline estimate during the review.
- **One question for you.** After the review you choose Accept, Request changes or Stop. Under the Light tier and with `--autonomous`, the acceptance is recorded without asking.
- **Plans that are already approved stay approved.** They need no team-lead sign-off on `plan.md`, and `/aod.build` does not ask for your acceptance.

### Features you are in the middle of

Nothing is migrated. Your files are read as they are. Find your feature in the table. "Approved" for `plan.md` means approved by the product manager and the architect. For `tasks.md` it means all three roles. "Approved with concerns" counts as approved.

| What you have | What to run | What happens |
|---|---|---|
| `plan.md` approved, no `tasks.md` | `/aod.plan #NNN` | It writes `tasks.md`, has it reviewed, and asks you once. Your `plan.md` stays, unless a problem that blocks approval can only be solved there. Then both files are reviewed. |
| `plan.md` approved, `tasks.md` not approved | `/aod.plan #NNN` | The same, starting from the `tasks.md` you have. |
| `plan.md` not approved, with or without `tasks.md` | `/aod.plan #NNN` | It keeps your drafts, works in the open review findings, writes what is missing, has both files reviewed, and asks you once. |
| Both approved, not built yet | `/aod.build` | It builds. If you run `/aod.plan #NNN` first, it asks you once to accept the plan. Do that if Build says that `agent-assignments.md` is missing: the team-lead then writes it. |
| Already in Build | `/aod.build` | It goes on with the unfinished tasks. Nothing changes for you. |
| `tasks.md`, but no `plan.md` | See the next column | `/aod.plan` stops, because nothing says what the tasks were planned from. Put `plan.md` back, or move `tasks.md` out of the feature's `specs/` directory to plan again. Then run `/aod.plan #NNN`. |
| An `/aod.run` saved at `tasks` | `/aod.run --resume` | If both files are approved, it asks you once to accept the plan, even when the run is autonomous. Under the Light tier it records the acceptance without asking. If they are not both approved, it runs `/aod.plan` for what is missing. |
| An `/aod.run` saved at Build | `/aod.run --resume` | Nothing changes. It goes on with Build. |

`/aod.run --status` shows where a saved run is.

`/aod.plan` needs an approved PRD and `spec.md`. If they are not approved, it stops and names the command to run. It also stops if the branch and the feature's `specs/` directory have different names, and prints how to fix that.

### If the spec changed after you planned

**From now on**, `/aod.plan` notices when the text of the PRD or `spec.md` changed after planning. If the plan was already approved, it asks whether to revise the plan or keep it. With `--autonomous` it revises. You do not have to delete `plan.md` or `tasks.md`. Only `/aod.plan` checks this. `/aod.build` does not.

**Plans written before this version** do not record which spec they were written for. If you changed the spec before you updated, `/aod.plan` cannot notice it. Tell it yourself, once the changed spec is approved:

- **You have both `plan.md` and `tasks.md`:**

  ```text
  /aod.plan #NNN --revision The spec changed after this plan was written: {what changed}. Update the plan and tasks to match it.
  ```

  Both files are revised and reviewed again, and you decide again. Finished tasks keep their number and check mark. If you are in Build, wait for the new approval before you go on.

- **You have only `plan.md`:** `--revision` has no effect here, so leave it out and say what changed:

  ```text
  /aod.plan #NNN The spec changed after this plan was written: {what changed}.
  ```

  If your `plan.md` is approved, the new tasks take your words into account, but `plan.md` is changed only if the check of the files or a reviewer finds a problem that must be solved there. If the summary at the end lists a change to `plan.md` as an open concern, choose **Request changes** and ask for it. Both files are then revised.

Describe only what is already in the approved spec. To change what the feature delivers, run `/aod.define #NNN --revision` first. `/aod.plan` applies nothing from a request that would change that.

### Two files the update removes

- `.claude/commands/aod.project-plan.md`
- `.claude/commands/aod.tasks.md`

The update removes each one only if you never changed it, and only after you confirm or pass `--yes`. A copy you edited stays in your project and is listed under "needs your review" as `modified` (see [Removals](#removals)). If the preview does not list files that you still have, run `/aod.update` a second time: an old updater first installs the new one, and only the new one removes files.

An edited copy still loads as a command and still runs the old, separate step. Save anything you want to keep in a file you own, then `git rm` the old file. A change you copy into `aod.plan.md` is overwritten by the next update.

### Fixed: reviews that never arrived

In Claude Code's auto mode, the verdicts of the product manager, architect, team-lead and code-reviewer did not arrive. The guard that keeps reviewers read-only also refused the tool that returns their report. If you saw reviewers "finish without delivering a report", that was the cause. The update brings the fix. You do not have to do anything.

### Files to edit yourself (One-pass Plan)

These can still describe the old steps. The preview does not list your `user` files at all, and it shows `merge` files only as skipped, so work from this table.

| File | Category | What to change |
|---|---|---|
| `.aod/memory/constitution.md` | `user` | **The important one.** See [below](#update-your-constitution-one-pass-plan). |
| `.claude/rules/commands.md` | `user` | Replace the `/aod.plan` line with the two under this table, and the `/aod.deliver` line with the one there. Delete the "Individual Plan sub-commands" block, which lists the two retired commands, and put the paragraph under this table in its place. |
| `Makefile` | `merge` | Delete the `tasks` target and take `tasks` out of the `.PHONY` line. Change the `plan` and `review-plan` targets (below). |
| `README.md` | `user` | If you kept the generated text, change four places (below). |
| `CLAUDE.md` | `merge` | "`/aod.plan` (plan → tasks)" under Key Principles is still right. A project set up before Feature 210 also has the line "(`/aod.plan` chains: spec → project-plan → tasks automatically)". Change it to "(`/aod.plan` writes plan.md and tasks.md in one pass)". If your copy lists the two retired commands, delete them. |
| `docs/architecture/README.md` | `user` | Two lines name `/aod.project-plan`. Use the two under this table. |
| `docs/architecture/00_Tech_Stack/README.md` | `user` | If you kept the kit's record of Feature 158, change "The `/aod.build` and `/aod.project-plan` command files keep theirs." to "The `/aod.build` command file and the project-plan command file kept theirs at that time." |
| `docs/architecture/03_patterns/README.md` | `user` | An example names `/aod.project-plan`, and `/aod.tasks` on the next line. Replace both lines with one for `/aod.plan #NNN`. If two more lines further down name `/aod.project-plan` ("refuses to run" and "proceeds to"), change the name to `/aod.plan`. Nothing runs these examples. |

To find what is left, run this from your repo root. It only reads. Leave hits in old PRDs, ADRs, closed features and dated design records as they are: they are history.

```bash
git grep -nE 'aod\.(project-plan|tasks)([^a-z-]|$)|project-plan (→|->) tasks' -- CLAUDE.md Makefile README.md .aod/memory .claude docs/architecture docs/devops docs/product docs/standards/README.md
```

For `.claude/rules/commands.md`:

```bash
/aod.plan #NNN [--autonomous]             # Create plan.md and tasks.md from the approved PRD and spec.md: one review by PM, Architect and Team-Lead, one owner acceptance (on the feature branch, /aod.plan alone is enough)
/aod.plan #NNN --revision [--autonomous]  # Change existing plan files; both are reviewed and accepted again
/aod.deliver <NNN>          # Close feature with parallel doc updates and knowledge entries
```

```markdown
`/aod.deliver` owns the knowledge entries in `docs/INSTITUTIONAL_KNOWLEDGE.md`: it writes them. `/aod.document` covers code quality and docs only. It checks the wording of those entries and never replaces `/aod.deliver`.
```

For `docs/architecture/README.md`:

```markdown
- `README.md` - System architecture overview (auto-scaffolded from plan.md by `/aod.plan` once the plan is approved)
3. **Auto-Scaffold**: `01_system_design/README.md` is auto-generated from plan.md by `/aod.plan` once the plan is approved (Feature 089)
```

For your `Makefile` (recipe lines start with a tab):

```make
plan: ## Run /aod.plan
	@echo "Use /aod.plan in Claude Code (produces plan.md and tasks.md)"

review-plan: ## Review plan.md and tasks.md with PM + Architect + Team-Lead
	@echo "Use product-manager + architect + team-lead agents or /aod.plan for auto-review"
```

For your `README.md`:

1. In the quick start, the comment above `/aod.plan #NNN`:

   ```text
   # 3. Plan — plan.md and tasks.md, one review, one owner acceptance (use the issue number Define prints)
   ```

2. In the command table, the `/aod.plan` row:

   ```markdown
   | `/aod.plan #NNN` | Create plan.md and tasks.md, with one owner acceptance | PM + Architect + Team-Lead |
   ```

3. In the flow diagram, the two lines after `C["/aod.plan"]`:

   ```text
           C --> D["plan.md + tasks.md"]
           D --> E{Review + Owner Acceptance}
   ```

4. In the sign-off table, this row replaces the `plan.md` row and the `tasks.md` row:

   ```markdown
   | `plan.md` and `tasks.md` | PM + Architect + Team-Lead, in one review | Technical soundness and execution readiness |
   ```

### Update your constitution (One-pass Plan)

The change takes your constitution from the kit's version 1.1.0 to 1.2.0:

- `plan.md` and `tasks.md` have one gate, signed by the product manager, architect and team-lead, in every tier.
- One rule goes from Principle X, because both files are now written before the review: "ALWAYS get PM sign-off on plan.md before creating tasks.md".
- Principle XI gets a new section, "Plan Review and Owner Decision".
- The gate counts become 5 (Light), 6 (Standard) and 6 (Full), because the two Plan rows are now one. No tier loses a sign-off.

Your tier setting does not change.

1. **Check that you have the previous change.** Run this from your repo root, like the other commands here:

   ```bash
   grep -c "Owner Decision" .aod/memory/constitution.md
   ```

   If it prints `0`, first [apply the previous change](#update-your-constitution). Then come back.

2. **Commit your work, then apply the change:**

   ```bash
   p=$(mktemp) &&
   awk '/^## Appendix: constitution changes \(#212\)/{a=1} a && /^````diff$/{f=1;next} f && /^````$/{exit} f' docs/guides/DOWNSTREAM_UPDATE.md > "$p" &&
   git apply --include=.aod/memory/constitution.md "$p"
   ```

   No output means that every part was applied. If one part does not fit, for example because you changed that rule yourself, `git apply` prints an error and changes nothing. In that case, in the same terminal:

   ```bash
   git apply --reject --include=.aod/memory/constitution.md "$p"
   ```

   This applies the parts that fit and writes the rest to `.aod/memory/constitution.md.rej`. It ends with an error, which is expected. Do the parts in that file by hand: the [appendix](#appendix-constitution-changes-212) has the old and new wording of every place, ready to paste. Keep your own rules where they differ. Do not replace your file with the kit's copy. Delete the `.rej` file when you are done.

3. **Edit the version line by hand.** It is not in the patch, because your dates differ. Raise your own version by one MINOR step (1.1.0 becomes 1.2.0) and set Last Amended to today. Keep your Ratified date.

4. Read `git diff .aod/memory/constitution.md`, and commit.

If you do not apply it, `/aod.plan` still runs, and it still takes the tier from your constitution. But your agents read the constitution too. Against the old text they can report the new flow as a violation, for example that `tasks.md` was written before `plan.md` was signed.

---

## Release Notes — One-pass Define (#211)

> **Newer:** the release above changed `/aod.plan` again and retired `/aod.project-plan` and `/aod.tasks`. Where this note names them, or gives a line for `/aod.plan` in `commands.md`, `Makefile` or `README.md`, use [the newer note](#files-to-edit-yourself-one-pass-plan).

`/aod.define` now produces the PRD and `spec.md` together, and `/aod.spec` is retired. `/aod.update` brings the new commands. It does not edit your constitution or your other own files, so [some edits are yours](#files-the-update-leaves-alone).

### What changes for you

- **One command for the PRD and spec.** `/aod.define` writes both in one pass, has them reviewed together, and asks you once whether this is the right scope. Under the Light tier and with `--autonomous` it records the acceptance without asking. To change the scope later, run `/aod.define #NNN --revision`. If the feature already has `plan.md` or `tasks.md`, keep them, and bring them in line with `/aod.plan` after that: see [If the spec changed after you planned](#if-the-spec-changed-after-you-planned).
- **`/aod.spec` is retired.** Use `/aod.define`.
- **`/aod.plan #NNN` starts from that spec** and opens the feature branch. `/aod.define` stays on the branch you are on.
- **Reviews at Define changed.** The product manager reviews in every tier, so Light projects now get a review here. The architect joins only for Infrastructure PRDs and under the Full tier, and checks claims about the existing system. The team-lead no longer reviews the PRD. It writes the timeline estimate at Plan, to `specs/{NNN}-*/feasibility-check.md`.

### Features in flight

Nothing is migrated. Existing `spec.md`, `plan.md` and run state files are read as they are.

| Where the feature is | What to run |
|---|---|
| Approved PRD, no `spec.md` | `/aod.define #NNN`. It writes the spec, the product manager reviews it, and the PRD stays as it is. |
| PRD not approved yet, no `spec.md` | `/aod.define #NNN`. It picks up the PRD, writes the spec and reviews both. |
| `spec.md` not approved yet | `/aod.define #NNN`. It applies recorded feedback and reviews the PRD and spec together. |
| Approved PRD and `spec.md` | `/aod.plan #NNN`. No acceptance step is needed first. |

- `/aod.plan` now checks the PRD named in `spec.md` as well as `spec.md`. If the product manager's sign-off, or an architect sign-off on the PRD, is not approved, it stops and names `/aod.define #NNN`.
- The branch must have the same name as the specs directory. If it does not, `/aod.plan` stops and prints both ways to fix it.
- If the feature's files are committed only on its branch, check that branch out before you run `/aod.define` or `/aod.plan`.

### Three files the update removes

- `.claude/commands/aod.spec.md`
- `.claude/skills/aod-spec/SKILL.md`
- `.aod/scripts/bash/create-new-feature.sh`

The update removes each one only if you never changed it, and only after you confirm or pass `--yes`. A copy you edited stays in your project and is listed under "needs your review" as `modified` (see [Removals](#removals)). If your installed updater predates Feature 225, run `/aod.update` twice: the first run installs the new updater, the second removes the files.

If one of them stays:

- An edited `aod.spec.md` or `aod-spec/SKILL.md` still loads. The old `/aod.spec` also calls `create-new-feature.sh`, which is gone if you never edited the script. Save anything you want to keep in a file you own, then `git rm` the old files. A change you copy into `aod.define.md` is overwritten by the next update.
- The kit no longer calls `create-new-feature.sh`. If your own commands or scripts call it, change them before you delete it or let the update remove it.

### Files the update leaves alone

These still describe the old flow. The preview does not list your `user` files at all, and it shows `merge` files only as skipped, so work from this table.

| File | Category | What to change |
|---|---|---|
| `.aod/memory/constitution.md` | `user` | **The important one.** See [below](#update-your-constitution). |
| `.claude/rules/commands.md` | `user` | Delete the `/aod.spec` line. Replace the `/aod.define` and `/aod.plan` lines with the two under this table. |
| `.claude/rules/git-workflow.md` | `user` | In the "Auto-create branches" sentence, delete `/aod.spec`. |
| `CLAUDE.md` | `merge` | Under Key Principles, `/aod.plan` (spec → plan → tasks) becomes (plan → tasks). The spec now comes from `/aod.define`. |
| `Makefile` | `merge` | Change the `spec`, `plan` and `review-spec` targets (below). |
| `README.md` | `user` | If you kept the generated text, update the command table, flow diagram and veto table: `/aod.define` writes the PRD and spec, and `/aod.plan` runs project-plan → tasks. |
| `docs/product/01_Product_Vision/README.md` | `user` | Under "Spec Validation", replace `/aod.spec` with `/aod.define`. |
| `docs/architecture/03_patterns/README.md` | `user` | Examples that name `/aod.spec` or its files. Nothing runs them. |
| `scripts/init.sh` | `user` | Nothing to do. Its closing "next steps" list names `/aod.spec`, and it runs only once. |

If you ran `/aod.stack scaffold` with the `knowledge-system` pack, your `.claude/commands/README.md` may also name `/aod.spec`.

For `.claude/rules/commands.md`:

```bash
/aod.define <topic>         # Create PRD and spec.md: one review, one owner acceptance (includes optional vision workshop)
/aod.plan #NNN              # Plan stage orchestrator: chains project-plan → tasks from the approved spec, with governance gates (on the feature branch, the number is optional)
```

For your `Makefile` (recipe lines start with a tab):

```make
spec: ## Run /aod.define
	@echo "Use /aod.define in Claude Code (produces the PRD and spec.md)"

plan: ## Run /aod.plan
	@echo "Use /aod.plan in Claude Code (router — auto-advances project-plan -> tasks)"

review-spec: ## Review spec.md with PM
	@echo "Use product-manager agent or /aod.define for auto-review"
```

### Update your constitution

The full change is in the [appendix](#appendix-constitution-diff-211). It takes your constitution from the kit's version 1.0.0 to 1.1.0: it restates Principles X and XI, the Define and Plan stages, the governance gates and the tiers table. Your tier setting and the infrastructure keywords do not change.

1. Commit your work, then copy the diff into a patch file and apply what fits. Run from your repo root:

   ```bash
   p=$(mktemp) &&
   awk '/^## Appendix: constitution diff \(#211\)/{a=1} a && /^````diff$/{f=1;next} f && /^````$/{exit} f' docs/guides/DOWNSTREAM_UPDATE.md > "$p" &&
   git apply --reject --include=.aod/memory/constitution.md "$p"
   ```

   Plain `git apply` changes nothing if any one part does not fit. With `--reject`, the parts that fit are applied and the rest go to `.aod/memory/constitution.md.rej`. The command then exits with an error, which is expected.

2. In a project set up with `init.sh`, two rejects are expected even if you never edited the constitution:
   - **The change summary at the top** (the Sync Impact Report comment). `init.sh` removed the comment it attaches to. Skip it, or paste it above the title as a record.
   - **The version line.** Your dates differ. Edit it by hand: raise your own version by one MINOR step (1.0.0 becomes 1.1.0) and set Last Amended to the day you apply the change. Keep your Ratified date.

3. **If you changed your constitution**, more parts may be rejected. Merge each one from the `.rej` file by hand, keeping your own rules where they differ. Do not replace your file with the kit's copy.

4. Delete the `.rej` file, read `git diff .aod/memory/constitution.md`, and commit.

### If you do not apply it

The new flow still runs. `/aod.define`, `/aod.plan`, `/aod.run` and `/aod.discover` take the tier value from the constitution, `/aod.define` also takes the infrastructure keywords, and neither changes in this release. The gates come from the commands, so a Light project gets the Define review whatever your tiers table says.

`/aod.project-plan` and `/aod.analyze` read the whole constitution, and so may your agents. Against the old text they can report the new flow as a violation, for example a PRD with no team-lead review or timeline estimate.

---

## Release Notes — Smaller always-loaded layer (#210)

This release shrinks what Claude Code loads at the start of every session. `/aod.update` applies part of it for you. The rest is yours to trim by hand.

- **Reaches you automatically:** the `personalized` rules `context-loading`, `governance` and `deployment`. In `context-loading` the unconditional "Session Start: read these first" section is gone. `docs/AOD_TRIAD.md` and `.aod/memory/constitution.md` are now read for a Triad workflow or governance change, through the Triad Workflow row of the By Domain table. Your placeholder values are re-applied as usual.
- **Trim by hand:** upstream no longer repeats these in full. Your `CLAUDE.md` is a `merge` file and your `commands.md` and `git-workflow.md` are `user` files, so the update leaves all three as they are. If you want the smaller layer, trim the duplicates yourself. In `CLAUDE.md`, keep a one-line pointer in place of the Commands list, the Git Workflow bullets, the Sign-off Requirements and the Deployment tripwire sentence, and keep the full text in `commands.md`, `git-workflow.md`, `governance.md` and `deployment.md`. Leave the Deployment Policy, the Subagent Return Policy pointer and the `/aod.define` to `/aod.plan` step in the always-loaded files. Your copy of `commands.md` may also still hold the "When to Use" lists that upstream dropped as repeats.
- **Code-reviewer verdicts:** `code-reviewer.md` §5 now maps findings to one of four verdicts, with a row for each. The code-reviewer reports every finding, and each finding carries a confidence of `high`, `medium` or `low`. A CRITICAL finding with high or medium confidence gives `CHANGES_REQUESTED`. A WARNING finding, or a CRITICAL finding with low confidence, gives `APPROVED_WITH_CONCERNS`. A review with no CRITICAL and no WARNING finding gives `APPROVED`, and `BLOCKED` stays for reviews that cannot complete. If you parse code-reviewer verdicts in your own tooling, two outcomes change. A WARNING-only review gives `APPROVED_WITH_CONCERNS`, where the old rule ("0 critical issues") allowed `APPROVED`. A low-confidence CRITICAL gives `APPROVED_WITH_CONCERNS`, not `CHANGES_REQUESTED`, and never `APPROVED`. Expect a confidence field on every finding. The Economy Gate keeps reporting over-build as FINDINGS.
- **Retired pattern:** the "anti-rationalization" table pattern (the `Common Rationalizations` and `Red Flags` tables in commands and skills) is retired. If your architecture docs list it, mark it retired. Nothing reads those docs at run time, so this is housekeeping only.

## Release Notes — Native enforcement (Feature 209)

Run `/aod.update` twice if your installed updater predates Feature 225: the first run installs the new updater, the second applies the skill rename. The enforcement notice described below first appears on the update after the one that installs it.

`/aod.update` runs the `update.sh` already installed in your project, not the one it fetches. If that copy predates Feature 225 (its preview has no Removals section), your first run with this release copies in the new updater and removes nothing, so the old `~aod-*` skill directories stay next to the new `aod-*` ones. The second run removes them. An updater from Feature 225 or later handles the rename in one run.

Rules that lived in prose are now enforced by Claude Code itself: agent tool limits, hooks, path-scoped rules and worktrees. The walkthrough, the settings snippet and the deploy-pattern file format are in [`NATIVE_ENFORCEMENT.md`](NATIVE_ENFORCEMENT.md).

### What changes for you

- **(a) A Stop hook on all 13 AOD agents.** An agent must write its full output to `.aod/results/<agent>.md` and return 15 lines at most, ending in one `DETAILS: <path>` line. A longer return, or a missing file, blocks the stop and the agent rewrites its return. Your own ad-hoc spawns of AOD agents follow the same shape, and AOD agents you modified are checked too. Agents AOD did not ship are not hooked; `_AGENT_BEST_PRACTICES.md` § Return Contract shows how to give them the same contract (this folds in issue #75).
- **(b) Reviewers no longer author build tasks.** The product-manager, architect, team-lead and code-reviewer agents cannot edit files or spawn agents. `/aod.tasks` marks every reviewer task `[RO]` (read-only), and `/aod.build` reroutes an unmarked reviewer task to a writer agent and prints a notice. If your `agent-assignments.md` is in flight, expect a reroute notice. `/execute` also never assigns authoring work to a reviewer.
- **(c) A revision-file flow.** A reviewer that wants a document changed writes a revision file. `/aod.define`, `/aod.project-plan`, `/aod.tasks` and `/aod.deliver` show you the diff and ask for confirmation where a warning appeared, for example when the revision shrinks the file sharply.
- **(d) Merges of heal PRs are blocked, including GraphQL and `curl` merges.** `.claude/hooks/heal-merge-guard.sh` blocks an agent from merging a PR labeled `e2e-heal`. GraphQL merge mutations and `curl` calls to a `/pulls/<n>/merge` URL are blocked whatever the label. A human merges in the GitHub UI or in their own terminal.
- **(e) `jq` is required.** Without it the reviewer guard blocks every reviewer tool call, reads included, so Triad reviews in `/aod.plan` and `/aod.build` stop. The heal-merge guard also blocks any Bash command that mentions `merge`, and once deploy patterns are configured, every Bash command is blocked. Each block says why. Install `jq` before you run `/aod.update`.
- **(f) Headless `/aod.run` needs a trusted workspace for reviewer enforcement.** The reviewer guard and the return check live in agent frontmatter, and Claude Code skips project-subagent hooks in a folder you have never trusted. Open the folder in an interactive session once and accept the trust dialog.
- **(g) New adopters get the settings guards by default; existing adopters get a notice.** The template's `settings.json` registers both guards and `worktree.baseRef: "head"`, so a project started from this release has them. `/aod.update` never edits your `.claude/settings.json`. If a guard is missing it prints the snippet from `.claude/hooks/settings-snippet.json` once per run, one update after the one that installs the notice, and you merge it yourself. Both guards are tripwires, not guarantees, and the deploy guard is opt-in: it blocks nothing until you add patterns to `.claude/hooks/deploy-patterns.local`, a file `/aod.update` never overwrites.
- **(h) The rename.** The 11 `~aod-*` skills are now `aod-*`, and 10 of them are hidden from the `/` menu with `user-invocable: false` (`aod-bugfix` stays invocable). `/aod.update` removes the old directories you never changed. A copy you modified stays, is listed under "needs your review", and loads as a second skill until you remove it. See [Removals](#removals).
- **(i) Reviewers cannot run tests themselves.** Their Bash is a read-only allowlist. A reviewer that wants a test run files a `## REPRO REQUEST` in its results file, and the main session runs it.
- **(j) `/aod.build` now commits and pushes on its own.** Before a wave with two or more writers it commits the tree as a pre-wave base. Each writer works in its own git worktree under `.claude/worktrees/` and is merged back in task order, with a wip commit and a merge commit per writer. After the wave's tests it makes the wave commit and pushes the feature branch. Edits to different parts of the same file merge back cleanly. If two writers' changes overlap, the build halts, names both tasks and the files, keeps the conflicting worktree, and resolves nothing. Add `.claude/worktrees/` to your `.gitignore`.
- **(k) The design and economy rules are path-scoped.** `design-quality.md`, `design-context-loader.md` and `code-economy.md` load only after the session touches a matching file. AOD's own writer agents Read them as their first step. Your own writer agents need the same first-step Read before their first write, or a subagent that has not yet touched a matching file may not have the rule in context.

### The enforcement notice

One script, `.aod/scripts/bash/enforcement-check.sh`, reports three states: whether your Claude Code version supports the new frontmatter, whether the workspace is trusted, and whether your `settings.json` registers the guards. `/aod.update` prints it at the end of a run, including a run with nothing to apply, and `/aod.plan`, `/aod.build` and `/aod.run` print it at the start. It never blocks and never edits a file. The updater that prints it arrives with this release, so you see it on the update after the one that installs it.

### After you update

- Diff each modified `~aod-*` copy listed under "needs your review" against its `aod-*` replacement, port any change you want to keep, then delete the old directory.
- If the notice asks for it, merge the settings snippet, then restart Claude Code. Sessions that were already open do not pick up the new guards.
- To use the deploy guard, add patterns to `.claude/hooks/deploy-patterns.local`, one per line.

---

## Release Notes — Upstream deletions and renames (Feature 225)

Run `/aod.update` twice for this release: the first run installs the new updater, the second applies removals.

`/aod.update` runs the `update.sh` already installed in your project, not the one it fetches. Your first run with this release still uses the old updater: it copies in the new one and removes nothing. The second run uses the new updater and acts on upstream's retired-path list. The same applies if you skip this release and update straight to a later one from an earlier version.

### What changes

- **Upstream retirements now reach your project.** The kit ships `.aod/retired-paths.txt`, a list of template files upstream deleted or renamed. `/aod.update` removes the ones you never changed, fixes case-only renames such as `skill.md` → `SKILL.md`, and lists everything else for your review. See [Removals](#removals).
- **The list starts with #219's 37 retired paths.** If you already did the [v4 cleanup](#release-notes--v4-cleanup-feature-219) by hand, the second run finds nothing to remove. If you did not, it does most of that cleanup for you; files you changed or own still show under "needs your review".
- **JSON output is `schema_version` "1.1".** It adds a top-level `removals` array and fills the `removed` counts. Consumers pinned on the `"1."` prefix keep working; consumers that reject unknown keys must allow `removals`.
- **A signal now stops the run with a failure status** (129, 130, 141 or 143) and keeps the run dir under `.aod/update-tmp/`, like any other failure. That includes Ctrl-C at `scripts/update.sh`'s own confirmation prompt, which used to count as declining. A later run's cleanup reaps the dir.
- **A failed version-pin write now exits non-zero.** It used to report success.

---

## Release Notes — Model and effort settings (Feature 208)

Each agent's model and effort now live in one file you own, `aod.models.yaml` at the repo root, one line per agent: `tester: { model: sonnet, effort: medium }`. `/aod.models` shows and changes them, and `/aod.update` keeps them. The full guide is [`MODEL_EFFORT_CONFIG.md`](MODEL_EFFORT_CONFIG.md).

### Before you update

- **Write down any `model:` or `effort:` line you changed by hand** in `.claude/agents/*.md`. This update replaces the agent files with the template's versions, which now carry the template values. Afterwards, put your values back with `/aod.models set <agent> <model|effort> <value>`; from then on, updates keep them.
- `web-researcher` moves from `haiku` to `sonnet`, and every agent gains an `effort:` line. To keep `haiku`, run `/aod.models set web-researcher model haiku` after the update.

### Your first update with this release

- `aod.models.yaml` is copied in, because your project doesn't have it yet. It's copied only when missing and never overwritten after that.
- This first run still uses your **previous** `update.sh`, which doesn't know about settings. That's harmless: nothing is customized yet, and the incoming agents already match the new file.
- There are no new-default notices on this update. They start with the next one.

### Every later update

- Your settings are applied to the incoming agent files before the comparison. An agent you customized that the template didn't change no longer shows up as changed, and keeps your values.
- The preview adds a "Model settings (aod.models.yaml)" section when there's something to report: a broken line, a setting not applied yet, an agent file edited directly, a new default.
- **An agent file edited directly takes `aod.models.yaml`'s value** (a `differs` row). `/aod.update` lets you answer no and run `/aod.models` first to keep the agent file's value. A direct `scripts/update.sh --yes` doesn't ask: it reverts that edit, then prints `/aod.models set <agent> <key> <value>` as the way back.
- **New defaults are printed once.** `/aod.update` asks "adopt all, none, or pick?" only in an interactive run without `--yes`. `scripts/update.sh` run directly, `--yes`, and non-interactive or `--json` runs print the `new default:` lines and never change `aod.models.yaml`. The next update won't repeat them, so read them in that output, or adopt one later with `/aod.models set <agent> <key> <value>`.
- **"Already up to date" now works.** Before this release, every update reported changes because placeholder files were compared before your values were filled in. Now it prints `Already up to date (N custom settings)` and doesn't prompt.
- **One rare side effect:** if a personalized file in your project still holds raw `{{…}}` placeholders (for example one never filled in at init), the next update shows it as modified once and writes it with your values filled in.

### Commands without Claude

`Makefile` and `CLAUDE.md` are `merge` files, so this update doesn't add the new make targets or the `/aod.models` command line for you. The script works directly:

```bash
bash .aod/scripts/bash/models-sync.sh          # apply aod.models.yaml to the agent files
bash .aod/scripts/bash/models-sync.sh --check  # report mismatches; exits 1 if any
bash .aod/scripts/bash/models-sync.sh --show   # the settings table
```

To add the make targets, paste this into your `Makefile` (recipe lines start with a tab):

```make
models-sync: ## Apply aod.models.yaml model/effort settings to .claude/agents/
	@bash .aod/scripts/bash/models-sync.sh

models-check: ## Check agents match aod.models.yaml (exit 1 on drift)
	@bash .aod/scripts/bash/models-sync.sh --check
```

To list the command in your `CLAUDE.md`, add `- /aod.models — See and change each agent's model and effort` under Supporting commands.

---

## Release Notes — v4 cleanup (Feature 219)

This release removes dead scaffolding and renames one skill file. `/aod.update` does not delete files that upstream removed, so clean up your project with the steps below.

### Safe to delete

Upstream removed these paths and nothing reads them. Run from your repo root:

```bash
git rm -r --ignore-unmatch .claude/lib/
git rm -r --ignore-unmatch .claude/config/feature-flags.json
git rm -r --ignore-unmatch .claude/skills/~aod-build/
git rm -r --ignore-unmatch .claude/skills/~aod-project-plan/
git rm -r --ignore-unmatch .claude/skills/code-execution-helper/
git rm -r --ignore-unmatch .claude/skills/triad/
```

### Review first

You own these files, so `/aod.update` leaves them alone. Check them before you delete anything:

- `docs/devops/FEATURE_MATRIX.md` and `docs/devops/MIGRATION.md`: upstream removed both. Delete them if you have not customized them.
- `.claude/mcp-config.json`: Claude Code does not read this file. If it holds real servers, move them to `.mcp.json`, the file Claude Code reads, then delete it.
- The `AOD_*` feature-flag environment variables are now no-ops. You can unset them.

### Rename skill.md to SKILL.md

`.claude/skills/~aod-define/skill.md` is now `SKILL.md`. This snippet leaves only `SKILL.md` tracked on case-sensitive and case-insensitive checkouts, before or after `/aod.update`:

```bash
d='.claude/skills/~aod-define'; names="$(command ls "$d")"
if printf '%s\n' "$names" | grep -qx 'skill.md' && printf '%s\n' "$names" | grep -qx 'SKILL.md'; then
  git rm -q "$d/skill.md" && git add "$d/SKILL.md"   # case-sensitive FS, after /aod.update added SKILL.md
elif git ls-files --error-unmatch "$d/skill.md" >/dev/null 2>&1; then
  git mv "$d/skill.md" "$d/skill.md.tmp" && git mv "$d/skill.md.tmp" "$d/SKILL.md"
fi
git ls-files "$d"   # expect only .claude/skills/~aod-define/SKILL.md
```

Automated deletion propagation for `/aod.update` is tracked in [#225](https://github.com/davidmatousek/product-led-spec-kit/issues/225).

---

## Release Notes — Stack Pack Test Contract

This release introduces a **stack pack test contract requirement**: every app-stack pack's `STACK.md` must declare a machine-readable contract block under Section 7 (Testing Conventions) so `/aod.deliver` can validate E2E tests deterministically. See [`docs/stacks/TEST_COMMAND_CONTRACT.md`](../stacks/TEST_COMMAND_CONTRACT.md) for the canonical schema, examples, and lint exit codes.

A **one-release grace period** existed in the release prior to this one and has been removed (Feature 142 — Issue #142). Stack packs missing a contract block now fail delivery with an explicit error — migrate per [`docs/stacks/TEST_COMMAND_CONTRACT.md`](../stacks/TEST_COMMAND_CONTRACT.md).

> **Historical note**: The grace-period implicit-opt-out behavior was removed by Feature 142 (Issue #142). The prior release warned adopters that contract blocks would become mandatory; this release enforces that requirement. Adopters without contract blocks will see `e2e_validation.status = "error"` during `/aod.deliver`.

Run `bash .aod/scripts/bash/stack-contract-lint.sh stacks/<pack>/STACK.md` against each active pack to verify compliance before the next upstream update.

---

## What is this?

`/aod.update` applies the latest AOD-kit template updates to your project. It protects your customizations — product docs, architecture, brands, constitution, feature specs — and re-applies your placeholder values to personalized files so nothing leaks.

Running it regularly keeps your project aligned with new commands, skills, agents, governance rules, and security patches from upstream without manual merge work.

---

## When to run it

- **After a new AOD-kit release** — upstream tag changes trigger new `owned` + `personalized` file updates
- **Periodically** — a monthly cadence is typical; catches incremental improvements between major releases
- **Before starting a major new feature** — make sure your commands, skills, and rules reflect the latest best practices

Not required for routine daily development. AOD-kit releases are versioned, so you decide when to adopt.

---

## Prerequisites

- **git** >= 2.30 installed
- **bash** (macOS 3.2+ or Linux 4+)
- `.aod/aod-kit-version` exists (created by `scripts/init.sh` on fresh install)
- `.aod/personalization.env` exists (created by `scripts/init.sh`)
- `flock` is optional — a PID+nonce+timestamp fallback is used on macOS

If you installed AOD-kit before this mechanism shipped, you are a "pre-mechanism adopter" — `.aod/aod-kit-version` and `.aod/personalization.env` will be absent. See the [Bootstrap (pre-F129 adopters)](#bootstrap-pre-f129-adopters) section below for the one-command on-ramp that auto-discovers most values and writes both files atomically.

---

## Quick start

```bash
make update
```

That's it. The script will:

1. Acquire a lock to prevent concurrent runs
2. Verify staging dir is on the same filesystem (atomicity requirement)
3. Fetch the latest upstream tag into a temp dir
4. Download and hash the upstream `.aod/template-manifest.txt`
5. Categorize every file in the upstream repo (owned / personalized / user / scaffold / merge / ignore)
6. Validate operations (guard list, symlinks, path traversal)
7. Stage files, running placeholder substitution on personalized files
8. Show a preview grouped by category
9. Prompt for confirmation (skip with `--yes`)
10. Apply atomically: each file is `mv`'d into place, then retired files are removed and case renames fixed (see [Removals](#removals)), and `.aod/aod-kit-version` is updated last
11. Clean up staging on success; preserve it on failure for inspection

Expect the run to complete in under a minute for typical adopter projects (100-500 tracked files).

---

## Flags

| Flag | Default | Description |
|---|---|---|
| `--dry-run`, `-n` | false | Fetch + preview only. No writes outside the staging dir. Wins over `--apply`. |
| `--yes`, `-y` | false | Skip the confirmation prompt (still applies). |
| `--json` | false | Emit structured JSON (schema_version 1.1; 1.0 before Feature 225). No colors or progress. When `.aod/scripts/bash/enforcement-check.sh` is installed, the envelope also carries an optional top-level `enforcement` object (`version`, `trust`, `settings`); the `[aod] enforcement:` notice text is never printed in this mode. |
| `--edge` | false | Fetch upstream `main` HEAD instead of the latest tag. |
| `--force-retag` | false | Proceed even if the upstream tag SHA changed (supply-chain tripwire override; logs a warning). |
| `--upstream-url=<url>` | read from pin | Override the recorded upstream URL. Must be `https://` unless `--force-retag` is also passed. |
| `--apply` | context-dependent | Explicit apply flag. Default in interactive TTY when `CI` env is unset. `--dry-run` wins if both are passed. |
| `--help`, `-h` | — | Print help and exit. |

### Default behavior (when no explicit `--apply` / `--dry-run`)

- **Interactive TTY, `CI` env unset**: interactive confirm-then-apply (preview, prompt, user approves or declines)
- **`CI` env set**: `--dry-run` (automation safety net — pass `--apply` to override)
- **`--yes` passed**: skip the prompt but still apply (unless `--dry-run` is also passed)
- **stdin is NOT a TTY** (piped, redirected, cron): treat as `--dry-run` (fail-safe)

### Flag precedence

1. `--dry-run` ALWAYS wins: `--dry-run` + `--apply` = dry-run
2. `--yes` is orthogonal: it suppresses the confirmation prompt but does not force apply
3. `CI` env set + no explicit `--apply` / `--dry-run` → treat as `--dry-run`
4. Non-TTY stdin + no `--yes` / `--dry-run` → treat as `--dry-run` (cannot prompt)

---

## Exit codes

| Code | Meaning | What to do |
|---|---|---|
| 0 | Success (or dry-run completed) | Nothing — you're done |
| 1 | Generic failure | Read the error message; re-run with `--dry-run` to investigate. Also raised for a malformed upstream retired-path list, a retired file where upstream now needs a directory (or the reverse), and a failed removal or rename. See [Removals](#removals) |
| 2 | Lock contention | Another `/aod.update` is **actively** running (holder PID alive). Wait and retry. A lock left by a crashed/killed run (dead PID) is reclaimed automatically on the next run — no manual `rm` needed. |
| 3 | Missing prerequisites | `.aod/aod-kit-version` or `.aod/personalization.env` absent. See the [Bootstrap (pre-F129 adopters)](#bootstrap-pre-f129-adopters) section |
| 4 | Cross-filesystem staging | Staging dir is on a different filesystem than project root. Override with `AOD_UPDATE_TMP_DIR=<path-on-same-fs>` |
| 5 | Manifest coverage violation | Upstream has an uncategorized file. stderr lists each uncategorized path under `[aod] ERROR: manifest coverage violation — N upstream file(s) not categorized:` — this is the restored F132 diagnostic, not a new failure. File a bug report against AOD-kit upstream with the listed paths |
| 6 | Guard-list violation | Upstream manifest tried to write a user-owned path (e.g., `docs/product/**`). Supply-chain red flag — inspect upstream before retrying |
| 7 | Retag detected | Upstream tag SHA differs from recorded SHA (possible adversarial retag). Inspect, then retry with `--force-retag` if benign |
| 8 | Residual placeholder | Personalized file has `{{VAR}}` left after substitution. Add the missing placeholder to `.aod/personalization.env` and retry |
| 9 | Network failure | Check your network and upstream URL. Run with `--upstream-url=<url>` to override |
| 10 | User declined preview | Not an error — you said no at the prompt. Nothing written |
| 129, 130, 141, 143 | Stopped by a signal (HUP, INT, PIPE, TERM) | The run dir under `.aod/update-tmp/` is kept, and the pin is not advanced if the run stopped before it. If stderr printed a `cp -Rpn` restore command, see [Removals](#removals). In `--json` mode no final JSON is printed |

---

## Safety guarantees

- **Zero user-owned file writes**: files under `docs/product/**`, `docs/architecture/**`, `brands/**`, `.aod/memory/**`, `specs/**`, and `roadmap.md` / `okrs.md` / `CHANGELOG.md` are protected by a hardcoded guard list embedded directly in `scripts/update.sh`. Even a malicious or buggy upstream manifest cannot override this — the script halts with exit 6 if it tries.
- **Atomic version pin**: `.aod/aod-kit-version` is written last, via temp + `mv` on the same filesystem. Any mid-run failure leaves the pin either pre-update or post-update — never partial.
- **Lock contention safety**: primary concurrency path uses PID + nonce + timestamp (works without `flock`, which is absent on macOS). Nonce re-verify before lock removal prevents zombie-PID-reuse from deleting another runner's lock. A live holder always wins (exit 2); a lock whose holder PID is dead is reclaimed automatically on the next run, so a SIGKILL'd run never leaves you stuck with a manual `rm`.
- **No symlinks**: neither the fetched upstream tree nor the staged tree may contain symlinks. Rejected at validate phase.
- **No path traversal**: `..`, `~`, and absolute paths are rejected in manifest entries at parse time.
- **Retag detection**: upstream tag SHA is recorded in `.aod/aod-kit-version`. If the resolved SHA changes, the run halts (supply-chain defense against adversarial retagging) unless `--force-retag` is passed.
- **Staging preserved on failure, auto-reaped later**: `.aod/update-tmp/<uuid>/` is kept for inspection when any phase after fetch fails, when a signal stops the run, or when a SIGKILL leaves it behind. You don't need to clean it manually — a later run's startup GC sweep reaps stale staging dirs (older than 7 days, or superseded by a newer failure), keeping the directory bounded. The most recent failure is always kept for debugging. Two exceptions protect removed files: a dir whose `removed/` holds a file is not reaped within the 7 days, and a dir whose `kept/` or `pending/` holds anything is never reaped at all (see [Removals](#removals)).
- **Fail-safe automation**: non-TTY stdin or `CI` env set defaults to `--dry-run`. You cannot accidentally write from a cron job or piped script. That covers removals and renames too: they run only after your confirmation or `--yes`.
- **Removals are fingerprint-gated**: a retired file is removed only when its category is `owned` and its bytes match a version the kit actually shipped. Anything else (your edits, your own files, symlinks, files the updater cannot read or move) is listed for review and left alone.
- **Nothing is deleted outright**: a removed file is moved into the run's quarantine (`.aod/update-tmp/<uuid>/removed/`), and a case rename is a two-step `mv` that keeps the bytes. Emptied directories are pruned with `rmdir` only, so a directory that still holds anything stays.
- **Protected paths stay protected in any letter case**: retired-path entries never touch the guard list above, the updater's own files and state (`scripts/update.sh`, `.aod/scripts/bash/template-*.sh`, `.aod/template-manifest.txt`, `.aod/retired-paths.txt`, `.claude/commands/aod.update.md`, the version pin, the lock, `.aod/personalization.env`, `.aod/update-tmp/`), or anything under a `.git` directory. Paths are compared ignoring case, so `Docs/Product/x` is guarded like `docs/product/x`.
- **Your edits during an update are never overwritten**: a file that changes between the check and the removal is put back with a link that refuses to replace an existing file, or, when that is not possible, kept at `.aod/update-tmp/<uuid>/kept/<path>`.
- **The git index is never written**: when a case rename leaves your git index on the old name, the update prints the `git mv` commands and you run them.

---

## Removals

Upstream ships `.aod/retired-paths.txt`, a list of template files it has deleted or renamed. Each entry records the file's category at retirement and a SHA-256 fingerprint of every version the kit shipped. `/aod.update` reads the list from the upstream it just fetched and decides each retired path that is still in your project. An upstream without the list means no removals and no message.

Removals and renames are writes. They run only after your confirmation or `--yes`, never with `--dry-run`, and never in the non-TTY or `CI` default.

**Run `/aod.update` twice for the release that introduces removals** (Feature 225). The first run installs the updater that knows about the list; the second applies the removals. See the [release notes](#release-notes--upstream-deletions-and-renames-feature-225).

### What the preview shows

```
Removals (from upstream's retired-path list)
  will remove (30):
    .claude/lib/version/detect.sh
    ...
  will rename (1):
    .claude/skills/~aod-<name>/skill.md → SKILL.md
  needs your review (6):
    .claude/skills/~aod-build/README.md      modified (differs from every shipped version)
    docs/devops/FEATURE_MATRIX.md            user
    .claude/mcp-config.json                  scaffold
    ...
    Nothing was changed. See docs/guides/DOWNSTREAM_UPDATE.md#removals for what to do.
```

Empty groups are left out, and the whole section is left out when none of the retired paths is in your project. When the only items are reviews or warnings, nothing would be written: the section prints after the `Already up to date` line, and the run exits 0 without asking. When removals or renames are the only changes, there is no `Already up to date` line and you are asked to confirm.

### What is removed

- **will remove**: a retired file whose category is `owned` and whose bytes match a version the kit shipped. Apply moves it into the run's quarantine, `.aod/update-tmp/<run>/removed/<path>`, which is deleted when the run succeeds.
- Directories the removals emptied are then pruned with `rmdir`, deepest first. The repo root, a symlinked directory, and any directory on the path to a file upstream still ships are never pruned. A leftover file such as `.DS_Store` keeps its directory.
- If a run fails part-way, rerunning it is safe: files already removed are simply no longer there. Directories that run emptied are not pruned by the rerun; they are empty, and git does not track empty directories.

### What is renamed

- **will rename**: a case-only rename, where your file differs from the upstream name only in the case of the file name, such as `skill.md` → `SKILL.md`. The file is renamed in two steps through a temporary name; its bytes do not change and it is never deleted.
- The update never writes your git index. If the index still lists the old name, the output prints the two `git mv` commands that record the rename; run them yourself.
- If a rename fails, the output names a `.aod-case.<hex>` file in the same folder (in `--json` mode it is printed on stderr). It holds your original bytes. Compare it with the file now at the new name, keep the one you want (`mv` it into place if the new name is free), and delete the other. Nothing removes it automatically.
- After a failed update that renamed files, check `git ls-files` for the old case: the `git mv` hint may not have printed.

### What needs your review, and why

Nothing is done to these files. Each line shows a reason:

| Reason | Why the update left it alone |
|---|---|
| `modified` | The file differs from every version the kit shipped: you edited it. Files that `init.sh` personalized, such as ones where `{{PROJECT_NAME}}` was replaced with your project name, also show as `modified`, because their bytes are now yours. |
| `user`, `scaffold`, `merge`, `personalized`, `ignore` | The file's category says you own it or it is merged by hand. The update only removes `owned` files. A case-only rename shows `user` or `ignore` when the file with the new name is in that category; the update never renames a file you own. |
| `not-a-file` | The path is a symlink, a directory, or something else that is not a regular file, or it sits under a symlinked directory. If your `.claude/` is a symlink (for example to share config between projects), every retired path under it shows here. That is deliberate: the update fails closed rather than follow the link. |
| `unreadable` | The file could not be read or hashed (permissions, for example). |
| `not-writable` | The folder holding the file is not writable, so it could not be moved. |
| `case-ambiguous` | More than one upstream file matches the name when case is ignored, so the update will not guess which one it is. |
| `case-dir` | The name differs from upstream's in the case of a folder, not just the file name. Only file-name case is fixed automatically; rename the folder yourself. |

**Keeping a review item is fine.** The list is informational. It repeats on each update until the file is gone. If you no longer want a file, `git rm` it yourself.

### Warnings

- `guarded`: the path is protected (the guard list, the updater's own files and state, or anything under `.git`; see [Safety guarantees](#safety-guarantees)). It is never touched, and the run still exits 0.
- `live-upstream`: the path is on the retired list but upstream still ships it. That is a mistake in the list; report it to the template maintainer. Nothing is done.

### When removals do not run

The Removals section can be a single line instead. The rest of the update still runs, and the exit code is 0.

| Message | What to do |
|---|---|
| `Removals: skipped — retired-paths.txt format <N> is newer than this updater; run /aod.update again after this update.` | Upstream's list uses a newer format. This update installs a newer updater; run `/aod.update` again to apply removals. |
| `Removals: disabled — .aod/scripts/bash/template-retired.sh is missing.` | The removals library is missing or could not be loaded. It ships with the kit, so run `/aod.update` again once this update has completed. If the line repeats after an update has completed, restore `.aod/scripts/bash/template-retired.sh` from git or report it. |
| `Removals: disabled — .aod/scripts/bash/template-retired.sh API mismatch (expected 1).` | The removals library and `scripts/update.sh` come from different releases. Run `/aod.update` again once this update has completed. |

These print only when upstream ships a retired-path list. In `--json` output, `removals` is `[]` and `warnings[]` carries `removals: skipped (list format <N> is newer than this updater)`, `removals: disabled (library missing)` or `removals: disabled (library API mismatch)`.

### Restoring a removed file

- **After a successful run**, the quarantine is deleted with the run dir. Restore the file from git: `git checkout <rev> -- <path>`, where `<rev>` is a commit from before the update. If your project is not a git repo, take the file from the kit's history.
- **After a failed run**, the output prints the quarantine path and a restore command:

  ```bash
  cp -Rpn '<run>/removed/.' '<root>/'
  ```

  `-n` never overwrites a file that exists now. A run dir whose `removed/` holds files is kept for at least 7 days; after that, a later run may reap it. Everything in `removed/` matched a shipped version, so it is also recoverable from the kit's history.

### Files moved aside but not checked (`pending/`)

Each removal first moves the file into `.aod/update-tmp/<run>/pending/`, checks it, and only then moves it on to `removed/`. If the run is killed in between (Ctrl-C, a signal, a crash), the file stays in `pending/`: it was moved but never checked. Files in `pending/` are never deleted automatically. The run dir is kept, the output names each path, and later runs remind you. Put them back with:

```bash
cp -Rpn '<run>/pending/.' '<root>/'
```

`-n` never overwrites a file that exists now, and missing parent folders are created. Once you have what you need, delete the run dir.

### Copies kept because a file changed during the update (`kept/`)

If a file changes after the update checked it and before it was moved (you edited it, or something replaced it), your version is never overwritten. Usually the file is put back where it was and reported `changed-since-plan`. When it cannot be put back safely, your copy is kept at `.aod/update-tmp/<run>/kept/<path>`, the output says where, and later runs print:

```
[aod] note: kept or unverified files from an earlier update are in <dir> (see DOWNSTREAM_UPDATE.md#removals)
```

A run dir with anything in `kept/` is never reaped. Move your copy where you want it, then delete the run dir to stop the reminder. If a directory appeared at the file's path during the update, a `[note ]` line may also name a stray link inside that directory; it holds your bytes, so check it before deleting anything. On filesystems without hard links (exFAT, some network or FUSE mounts), every file changed during an update ends up in `kept/`.

### Retired file where upstream now needs a directory

If a retired file in your project sits where upstream now has a directory, or the reverse, the update stops before writing anything (exit 1). Paths are compared ignoring case. The message names the path; move or remove it, then run `/aod.update` again. This only happens when the conflicting file is in your project.

### Upstream can change between preview and apply

`/aod.update` previews with one run and applies with a second, and the apply run fetches upstream again. If upstream published new retirements in between (most likely with `--edge` or an untagged kit), the apply can act on entries your preview did not show. Each one still passes the same checks, so the apply can only remove unchanged `owned` template files, or make case renames, which never delete bytes. To preview and apply from a single fetch, run `scripts/update.sh` in a terminal and answer its own prompt. This needs a TTY and no `CI` variable set; otherwise the run falls back to a dry-run.

---

## FAQ

### Can I roll back an update?

Yes — `.aod/aod-kit-version` records the previous tag + SHA before each update. To roll back:

1. Use `git` to revert the files that were changed (your repo is a git repo, right?)
2. Restore the previous `.aod/aod-kit-version` from git history

Because every update advances the pin atomically, a roll-back is just a git revert of the commits the update produced.

### What if my local changes conflict with upstream?

`/aod.update` NEVER touches files in the user-owned guard list (product docs, architecture, brands, constitution, specs, roadmap/OKRs/CHANGELOG). So your personal customizations are safe by construction.

For `owned` files (commands, skills, agents, scripts), upstream wins — if you've locally customized a file marked `owned`, your changes are overwritten. If you want to keep customizations, fork the file to a different path or discuss with AOD-kit maintainers about marking it `personalized` or `merge`.

For `personalized` files, the upstream template ships with `{{PLACEHOLDER}}` tokens and your `.aod/personalization.env` values are re-applied on each update — so your project-specific content survives intact.

### Where does it download upstream from?

The recorded URL in `.aod/aod-kit-version` is the canonical source. By default, `scripts/init.sh` points it at the public AOD-kit repo on GitHub. Override per-run with `--upstream-url=<url>` (must be `https://`; add `--force-retag` to change the recorded URL).

### How does it know which files are mine vs the template's?

Upstream ships a `.aod/template-manifest.txt` that categorizes every file in the AOD-kit template repo (`owned`, `personalized`, `user`, `scaffold`, `merge`, `ignore`). `/aod.update` fetches this manifest fresh on every run, hashes it, and compares to the hash recorded in `.aod/aod-kit-version`. Any `user → owned|personalized|scaffold|merge` transitions (which would expand what upstream owns) are flagged as security warnings in the preview.

On top of the manifest, the hardcoded guard list in `scripts/update.sh` unconditionally protects your most sensitive paths — the manifest cannot override it.

### Can I run it in CI?

Yes. `CI` env set defaults to `--dry-run`, which is the automation-safe mode. If you want to auto-apply in CI (e.g., a scheduled bot), pass `--apply --yes`. Use `--json` for machine-readable output.

### What's the `merge` category?

Files marked `merge` (e.g., `Makefile`, `.gitignore`) require human judgment when they change — P0 behavior is "warn and skip" (the preview lists the change, the apply phase leaves your local copy alone). A future release will add interactive merge assistance; for now, after each update run, inspect merge-category files with `git diff upstream/main` (via `/aod.sync-upstream`) and apply changes manually.

### How long does a typical run take?

Under 1 minute for 100-500 tracked files (SC-001 target: <5 minutes). Preview renders in under 30 seconds. The staging + apply phase is dominated by filesystem `mv` calls, which are fast on local disks.

---

## README Lifecycle

The root `README.md` and `.aod/scaffold/README.md` have distinct lifecycle roles. Understanding the split helps when customizing your project's README and when running `/aod.update`.

### The two files

| File | Role | Manifest category | Owner |
|---|---|---|---|
| `README.md` (root) | Your project's hand-edited README. Public-facing on your repo's GitHub landing page. | `user|` (silent skip on update) | You — edit freely. |
| `.aod/scaffold/README.md` | Token-bearing seed used by `init.sh` during bootstrap. Never rendered to a public surface; lives buried under `.aod/`. | `owned|` (refreshed verbatim on update) | Upstream — do not hand-edit. |

### What happens at each lifecycle moment

**Clone** — When you `git clone` AOD Kit (or the consumer-facing template repo), GitHub renders the root `README.md` as a polished marketing landing page describing AOD itself. The scaffold under `.aod/scaffold/` is not rendered anywhere — it's just a file waiting for `init.sh`.

**`make init` (one-shot bootstrap)** — `scripts/init.sh` copies `.aod/scaffold/README.md` over the root `README.md`, then `replace_in_files()` substitutes all `{{PROJECT_NAME}}` and other tokens with the values you provided at the prompts. The result: your root `README.md` describes *your* project, with your project name baked in.

> **`make init` is one-shot per project.** Re-running it overwrites your customized root `README.md` with the scaffold (then re-substitutes tokens). If you want to refresh tokens after init, edit `README.md` directly — do not re-run `init.sh`. This matches the existing init.sh behavior; the scaffold copy step (Feature 169) does not change it.

**`/aod.update` (periodic upstream sync)** — Because root `README.md` is classified `user|`, `/aod.update` **silently skips it** — no preview, no warning, no overwrite. Your customizations are safe forever after init. `.aod/scaffold/README.md` is `owned|`, so upstream improvements to the scaffold flow through automatically (you'll see it as `update` or `skip` in the preview).

### Why the scaffold persists after init

After `make init` runs, `.aod/scaffold/README.md` remains in your repo. This is intentional: future `/aod.update` runs may refresh it from upstream so a *fresh re-clone* of the AOD template still has the latest scaffold. The scaffold is never re-substituted on your side (that would defeat its purpose as a seed for re-clone scenarios). You can leave it alone — it is `owned|` and managed by upstream.

If you don't expect to re-init or re-clone, deleting `.aod/scaffold/` is harmless. `init.sh` will still run for fresh installs because it has a defensive existence check on the file. But removing it offers no upside, and `/aod.update` would re-add it on the next run.

---

## Bootstrap (pre-F129 adopters)

If you installed AOD-kit before Feature 129 (the `/aod.update` mechanism) shipped, your repo is missing two prerequisite files that `make update` expects: `.aod/aod-kit-version` and `.aod/personalization.env`. Running `make update` in this state exits with code 3 ("missing prerequisites"). This section walks you end-to-end from "error" to "updated" without external references.

The bootstrap command auto-discovers 8 of the 12 canonical placeholder values from your repo state (manifest files, git config, `gh` metadata) and prompts you for 4 architecture values (database, vector store, auth provider, cloud provider). After a confirmation summary, it writes both prerequisite files atomically using the F129-delivered helpers. You stay in control — no file is touched until you confirm, and the overwrite-guard refuses to clobber an existing bootstrap.

### Dual-repo model

This template spans two repositories: `product-led-spec-kit` (PLSK) is the meta-template repo where the methodology, governance, and helper scripts are authored; `agentic-oriented-development-kit` (AOD-kit) is the downstream-facing upstream that adopters track via `/aod.update`. PLSK syncs its deliverables into AOD-kit; your adopter project pulls from AOD-kit. The bootstrap command always targets AOD-kit as the upstream — never PLSK. A dedicated PLSK-fingerprint guard (FR-002-b) refuses to bootstrap if the working tree looks like PLSK itself, preventing a confused-deputy scenario where you accidentally run bootstrap inside the meta-template.

### Walkthrough

1. **Verify you are a pre-F129 adopter.** From your project root:

   ```bash
   ls -la .aod/aod-kit-version .aod/personalization.env
   # Both files should be absent (ls will report "No such file or directory")
   ```

   If either file exists, you are already bootstrapped — do not run bootstrap; run `make update` directly.

2. **Set the 4 always-prompt env vars** (only required for `--yes` mode; interactive mode will prompt):

   ```bash
   export AOD_BOOTSTRAP_TECH_STACK_DATABASE=Postgres
   export AOD_BOOTSTRAP_TECH_STACK_VECTOR=pgvector
   export AOD_BOOTSTRAP_TECH_STACK_AUTH=JWT
   export AOD_BOOTSTRAP_CLOUD_PROVIDER=Vercel
   ```

   Substitute your own values. See the troubleshooting table below for what happens if any of these are unset in `--yes` mode.

3. **Run the bootstrap**. For interactive mode (recommended for first-time adopters):

   ```bash
   make update-bootstrap
   ```

   For unattended / CI usage:

   ```bash
   make update-bootstrap YES=1
   ```

4. **Review the summary table**. Interactive mode displays all 12 canonical values with confidence markers (`high` / `prompt` / `low`) before writing. Expected format:

   ```
   Resolving upstream URL... https://github.com/davidmatousek/agentic-oriented-development-kit.git
   Fetching upstream (shallow clone)... done
   Computing manifest SHA-256... done
   Auto-discovering 8 canonical values... done

   +------------------------------+-----------------+------------+
   | Field                        | Value           | Confidence |
   +------------------------------+-----------------+------------+
   | PROJECT_NAME                 | my-project      | high       |
   | PROJECT_DESCRIPTION          | (none found)    | low        |
   | GITHUB_ORG                   | my-org          | high       |
   | GITHUB_REPO                  | my-project      | high       |
   | AI_AGENT                     | Claude Code     | prompt     |
   | TECH_STACK                   | Python          | high       |
   | TECH_STACK_DATABASE          | Postgres        | prompt     |
   | TECH_STACK_VECTOR            | pgvector        | prompt     |
   | TECH_STACK_AUTH              | JWT             | prompt     |
   | RATIFICATION_DATE            | 2025-11-01      | high       |
   | CURRENT_DATE                 | 2026-04-24      | high       |
   | CLOUD_PROVIDER               | Vercel          | prompt     |
   +------------------------------+-----------------+------------+

   Confirm and write? [y/N]: y
   Writing .aod/personalization.env... done
   Writing .aod/aod-kit-version... done

   Bootstrap complete. Next: make update --check-placeholders && make update --dry-run
   ```

   Answer `y` to write both files, or `n` to decline cleanly (exit 0, no writes, staging dir cleaned up).

5. **Verify the writes succeeded**:

   ```bash
   cat .aod/aod-kit-version
   cat .aod/personalization.env
   bash -c 'set -e; source .aod/personalization.env; echo "sourced OK, PROJECT_NAME=$PROJECT_NAME"'
   ```

   The `source` command must succeed with zero parse errors — this proves the conditional-quoting contract is intact.

### Conditional-quoting convention

The `aod_template_init_personalization` helper applies a conditional-quoting rule when writing `.aod/personalization.env`: values matching the regex `^[A-Za-z0-9._/:@+=-]+$` are written **bare** (unquoted), and all other values are written **double-quoted**. This rule exists so that routine values (hostnames, project names, semantic versions, simple paths) stay readable while values containing shell metacharacters (spaces, quotes, `$`, `;`, `&`, etc.) stay safe under `source`. An external F129 adopter review (2026-04-19) surfaced this requirement as previously undocumented — adopters hand-crafting the file before bootstrap shipped hit silent shell-injection / source failures because the rule was implicit. If you hand-edit `.aod/personalization.env` after bootstrap, apply the same rule: bare for simple values matching `^[A-Za-z0-9._/:@+=-]+$`, double-quoted otherwise.

### Troubleshooting

| Symptom / exit code | Likely cause | Fix |
|---|---|---|
| Exit 2 immediately, stderr `refusing to overwrite existing .aod/aod-kit-version` | The repo is already bootstrapped (file exists with any content) | This is the overwrite-guard working as designed. Either you are not a pre-F129 adopter (skip bootstrap, run `make update` directly), or you want to re-bootstrap — in which case move the existing file aside first: `mv .aod/aod-kit-version .aod/aod-kit-version.bak` |
| Exit 2 immediately, stderr `refusing to bootstrap from within PLSK itself` | PLSK-fingerprint guard triggered because you are running from inside the `product-led-spec-kit` meta-template, not from a downstream adopter project | Change directory to your actual adopter project (the repo that tracks AOD-kit as upstream) and retry |
| Exit 9 | Upstream URL unreachable (no network, DNS failure, GitHub outage, firewall) | Check connectivity; optionally set `AOD_UPSTREAM_URL=file:///path/to/local/clone` to bootstrap from a local clone for air-gapped testing |
| Error about `gh: command not found` during auto-discovery | `gh` CLI is not installed; auto-discovery for `GITHUB_ORG` / `GITHUB_REPO` / `PROJECT_DESCRIPTION` degrades | In interactive mode, the command prompts for those fields. In `--yes` mode, set `AOD_BOOTSTRAP_GITHUB_ORG` / `AOD_BOOTSTRAP_GITHUB_REPO` / `AOD_BOOTSTRAP_PROJECT_DESCRIPTION` explicitly, OR install `gh` from https://cli.github.com/ |
| `bash: declare: -A: invalid option` or similar | You are running on macOS system bash (3.2), but a newer bash feature slipped into the code path | File a bug report — all code in this project is bash 3.2 compatible per the CLAUDE.md constraint. Meanwhile, install a newer bash (`brew install bash`) and invoke explicitly: `/opt/homebrew/bin/bash scripts/update.sh --bootstrap` |
| Exit 1 in `--yes` mode, stderr names a specific `AOD_BOOTSTRAP_*` variable | `--yes` mode refuses to proceed when any always-prompt field (database / vector / auth / cloud) or low-confidence auto-discovered field lacks an env var override | Export the named variable and retry. There is no global `--accept-all-defaults` escape hatch by design — each field is addressable individually |

### Next steps

Once bootstrap succeeds, run these two follow-up commands in order to clean up any legacy placeholder drift and preview the first real update:

```bash
make update --check-placeholders   # Detect any legacy {{PLACEHOLDER}} names not in the canonical 12 (per FR-010 scanner behavior)
make update --dry-run              # Preview the first upstream update without writing
```

`make update --check-placeholders` is the drift detector. It scans every git-tracked file (excluding documentation-literal paths like PRDs, specs, `.claude/`, and `CHANGELOG.md`) and reports occurrences of legacy names like `{{DATABASE_TYPE}}` or `{{VECTOR_DB}}` with a version-stamped migration table. Exit code 13 signals drift found; exit 0 means clean. `make update --dry-run` then shows you exactly what the first real update would change, with no writes outside the staging directory — safe to run multiple times. Once both commands are clean and the preview looks right, run `make update` to apply.

---

## Troubleshooting

| Problem | Solution |
|---|---|
| "Missing .aod/aod-kit-version" | You're a pre-mechanism adopter. See the [Bootstrap (pre-F129 adopters)](#bootstrap-pre-f129-adopters) section for the one-command on-ramp |
| "Cross-filesystem staging" (exit 4) | Set `AOD_UPDATE_TMP_DIR=<path-on-same-fs-as-project-root>` and retry |
| "Lock contention" (exit 2) | Another run is **actively** running. Check `cat .aod/update.lock` for the holder PID and confirm it's alive (`ps -p <pid>`). A dead-PID lock self-heals on the next run; only remove `.aod/update.lock` by hand if a live holder is genuinely stuck |
| "Manifest coverage violation" (exit 5) | Expected adopter-visible diagnostic restored by Feature 132 (Issue #132, PR #152). stderr header is `[aod] ERROR: manifest coverage violation — N upstream file(s) not categorized:` followed by a hyphen-prefixed list. **This is not a new failure** — it is the safety net becoming visible. Copy the listed paths into a bug report against AOD-kit upstream |
| "Guard-list violation" (exit 6) | Upstream is trying to write a user-owned path. Inspect the manifest, report to AOD-kit upstream, retry once resolved |
| "Retag detected" (exit 7) | Upstream tag SHA changed. Investigate first (`git log` on upstream); retry with `--force-retag` if benign |
| "Residual placeholder" (exit 8) | Upstream introduced a new placeholder. Add it to `.aod/personalization.env` and retry |
| "Network failure" (exit 9) | Check network; verify upstream URL is reachable; retry |
| Preview shows unexpected changes | Run `make update --dry-run --json | jq` for full detail; inspect staging dir under `.aod/update-tmp/<uuid>/` |

---

## Full walkthrough example

```bash
# Fresh adopter, ran init.sh a week ago; new AOD-kit tag released yesterday.
cd my-project
cat .aod/aod-kit-version           # pins v2.0.0

make update --dry-run              # preview v2.0.0 -> v2.1.0
# See 8 changes: 6 owned (new commands), 2 personalized (rule updates).

make update                        # interactive: preview, confirm, apply
# [apply] .claude/commands/aod.foo.md         (copy)
# [apply] .claude/rules/scope.md              (substitute)
# [skip ] CLAUDE.md                           (merge category, P0 defer)
# [apply] .aod/aod-kit-version                (atomic write)
# [done ] Update complete in 23 seconds.

cat .aod/aod-kit-version           # now pins v2.1.0
git diff .claude/commands/         # inspect what changed
git commit -am "chore: update AOD-kit template to v2.1.0"
```

---

## Recommended update cadence

- **Monthly**: Check for upstream changes on the first week of each month (`make update --dry-run`)
- **On-demand**: When upstream releases important bug fixes or new features
- **Before new features**: Update before starting major new feature work

---

## Reference

- **Script source**: `scripts/update.sh`
- **Slash command**: `.claude/commands/aod.update.md`
- **Make target**: `Makefile` (search for `update:`)
- **CLI contract**: [`specs/129-downstream-template-update/contracts/cli-contract.md`](../../specs/129-downstream-template-update/contracts/cli-contract.md)
- **Manifest schema**: [`specs/129-downstream-template-update/contracts/manifest-schema.md`](../../specs/129-downstream-template-update/contracts/manifest-schema.md)
- **Version pin schema**: [`specs/129-downstream-template-update/contracts/version-schema.md`](../../specs/129-downstream-template-update/contracts/version-schema.md)
- **JSON output schema**: [`specs/129-downstream-template-update/contracts/json-output-schema.md`](../../specs/129-downstream-template-update/contracts/json-output-schema.md)
- **Predecessor (archived)**: [`archive/UPSTREAM_SYNC.md`](archive/UPSTREAM_SYNC.md) — the older `scripts/sync-upstream.sh` walkthrough, superseded by this guide

---

## Appendix: constitution diff (#211)

For the [One-pass Define release note](#release-notes--one-pass-define-211), which says how to apply it.

<details>
<summary>Show the diff of <code>.aod/memory/constitution.md</code></summary>

````diff
diff --git a/.aod/memory/constitution.md b/.aod/memory/constitution.md
index caf41db..23f480d 100644
--- a/.aod/memory/constitution.md
+++ b/.aod/memory/constitution.md
@@ -1,3 +1,50 @@
+<!--
+  Sync Impact Report
+  ==================
+  Version change: 1.0.0 -> 1.1.0 (MINOR), 2026-12-21, issue #211
+
+  Reason: /aod.define now produces the PRD and spec.md in one pass, with one review and one owner
+  acceptance. The separate spec command is retired. The Tech-Lead's estimate moved from Define to
+  /aod.tasks.
+
+  What changes in practice:
+  - Define: the PM reviews the PRD and spec.md together, in every tier. The Architect joins for
+    Infrastructure PRDs and under the Full tier, and checks only claims about the existing system.
+    The Tech-Lead no longer reviews at Define.
+  - Owner: accepts the scope once, after the review. Light and autonomous runs record this without
+    asking.
+  - Light tier: the Define gate was "Skip" and is now the PM review.
+  - Full tier: the Architect claims review for every PRD type replaces the separate PM spec sign-off.
+  - PRDs that are already approved keep their text and sign-offs. None has to be reviewed again.
+
+  What only looks like a change:
+  - Gate counts were 2, 6 and all. They are now 6, 7 and 7, because they count the rows of the
+    Governance Gates table. The only gate a tier gains is Light's PM review, named above.
+  - The "Plan: spec" gate is gone as a row. The PM signs spec.md at the Define gate instead.
+  - Light, Plan gates: the PM + Architect sign-off on plan.md was already required by /aod.plan.
+    The table now shows it.
+
+  Vetoes moved, none removed:
+  - Architect, claims about the existing system: at Define for Infrastructure PRDs and under the
+    Full tier, otherwise on plan.md
+  - Architect, technical approach: from the PRD to plan.md, for every PRD type and tier
+  - Tech-Lead, timeline: from the PRD to tasks.md
+
+  Modified:
+  - X. Product-Spec Alignment & Architecture Review: sign-offs per artifact, requirements, veto
+    authority, veto templates, enforcement, tools
+  - XI. SDLC Triad Collaboration: objective, role names, creation workflow, review rules, owner
+    decision, auto-detection note, validation gates, veto matrix, success criteria, non-compliance,
+    document storage
+  - AOD Lifecycle Model: Define and Plan stages, governance gates, invariants, governance tiers
+
+  Added sections: none
+  Removed sections: none
+
+  Applying this by hand to your own constitution: keep your governance tier setting, raise your own
+  version by one MINOR step, and set Last Amended to the day you apply it.
+-->
+
 <!--
   Template Instructions
   =====================
@@ -203,9 +250,17 @@ ALL development work MUST use feature branches. Direct commits to main branch ar
 
 ### X. Product-Spec Alignment & Architecture Review (NON-NEGOTIABLE)
 
-ALL Triad artifacts (spec.md, plan.md, tasks.md) MUST receive dual sign-off before implementation begins:
+Every Triad artifact MUST have its required sign-offs before the next step uses it:
+
+| Artifact | Required Sign-Offs |
+|----------|--------------------|
+| PRD and spec.md (Define) | PM, plus Architect on the PRD for Infrastructure PRDs and under the Full tier |
+| plan.md | PM + Architect |
+| tasks.md | PM + Architect + Team-Lead |
+
 1. **Product Manager (product-manager)** validates product alignment and user value
-2. **Architect** validates technical soundness and architectural consistency
+2. **Architect** validates technical soundness and architectural consistency; at Define, only the claims about the existing system
+3. **Team-Lead (team-lead)** validates timeline, capacity, and agent assignments
 
 Product artifacts in docs/product/ are the strategic foundation, and project architecture in docs/architecture/ is the technical foundation that specifications must serve.
 
@@ -214,20 +269,22 @@ Product artifacts in docs/product/ are the strategic foundation, and project arc
 - **Architecture Review**: Sound product strategy without technical consistency creates fragmented systems. The Architect ensures every technical decision aligns with project architecture, maintains system integrity, and avoids technical debt.
 
 **Non-Negotiable Requirements**:
-- ALWAYS create PRD before spec.md (use `/aod.define`)
+- ALWAYS create the PRD and spec.md with `/aod.define`; NEVER create spec.md without a PRD
 - ALWAYS validate spec.md aligns with product vision, OKRs, and user stories
-- ALWAYS get PM sign-off on spec.md before creating plan.md
+- ALWAYS get PM sign-off on the PRD and spec.md at Define, under every tier, before creating plan.md
+- ALWAYS get Architect sign-off on the PRD at Define for Infrastructure PRDs and under the Full tier
 - ALWAYS get Architect review on plan.md for technical decisions and architecture alignment
 - ALWAYS get PM sign-off on plan.md before creating tasks.md
 - ALWAYS get Architect review on tasks.md for implementation approach
 - ALWAYS get PM sign-off on tasks.md before implementation begins
+- ALWAYS get Team-Lead sign-off on tasks.md for timeline and capacity before implementation begins
 - NEVER implement features without documented product context
 - NEVER implement technical designs that violate project architecture
 
 **Product Manager Authority**:
 
 The Product Manager (product-manager) has **VETO AUTHORITY** over:
-1. **Spec Creation**: Can reject spec.md that doesn't align with product vision
+1. **PRD and Spec Approval**: Can reject a PRD or spec.md that doesn't align with product vision
 2. **Plan Approval**: Can reject plan.md that doesn't fit roadmap or user value
 3. **Task Prioritization**: Can reorder tasks.md to align with product priorities
 
@@ -237,6 +294,7 @@ The Architect has **VETO AUTHORITY** over:
 1. **Plan Approval**: Can reject plan.md that violates project architecture or creates technical debt
 2. **Technical Decisions**: Can require alternative approaches that maintain architectural consistency
 3. **Task Implementation**: Can reject tasks.md that uses inappropriate patterns or technologies
+4. **Claims About the Existing System**: Can reject a PRD or spec.md that gets the existing system wrong, at Define for Infrastructure PRDs and under the Full tier. For other PRDs, can reject the plan.md that builds on the wrong claim; the PRD and spec.md are then corrected with `/aod.define --revision`
 
 **Collaborative Decision-Making**:
 
@@ -321,7 +379,7 @@ When PM exercises veto:
 ```markdown
 ## Product Manager Veto - [Date]
 
-**Artifact**: [spec.md / plan.md / tasks.md]
+**Artifact**: [PRD / spec.md / plan.md / tasks.md]
 **Reason**: [Clear explanation of misalignment]
 
 ### Required Changes:
@@ -343,7 +401,7 @@ When Architect exercises veto:
 ```markdown
 ## Architect Veto - [Date]
 
-**Artifact**: [plan.md / tasks.md]
+**Artifact**: [PRD or spec.md (claims about the existing system) / plan.md / tasks.md]
 **Reason**: [Clear explanation of architectural violation or technical concern]
 
 ### Required Changes:
@@ -413,15 +471,15 @@ Product Manager is responsible for maintaining alignment between:
 
 **Enforcement**:
 - Use `/aod.analyze` to validate product-spec-architecture consistency
-- Triad workflows enforce dual sign-off (PM + Architect) before progression
+- Triad workflows enforce each artifact's required sign-offs before progression
 - PRs without PM and Architect approval are blocked from merge
 - Sign-offs are documented in artifact metadata
 
 **Tools & Skills**:
 - **product-manager agent**: Product Manager with alignment validation expertise
 - **architect agent**: Architect with technical design and review expertise
-- **/aod.define**: Create PRD documents
-- **/aod.plan**: Plan stage orchestrator — chains spec → project-plan → tasks with governance gates
+- **/aod.define**: Create the PRD and spec.md in one pass, with one review and one owner acceptance
+- **/aod.plan**: Plan stage orchestrator — checks Define's approved spec, then chains project-plan → tasks with governance gates
 - **/aod.analyze**: Validate consistency across artifacts
 
 **Reference**: See `.claude/agents/product-manager.md` for PM responsibilities, `.claude/agents/architect.md` for Architect responsibilities, and `docs/standards/PRODUCT_SPEC_ALIGNMENT.md` for comprehensive alignment guide
@@ -430,13 +488,13 @@ Product Manager is responsible for maintaining alignment between:
 
 ### XI. SDLC Triad Collaboration
 
-**Objective**: Ensure Product, Architecture, and Engineering alignment through structured collaboration at PRD creation stage
+**Objective**: Ensure Product, Architecture, and Engineering alignment through structured collaboration across the Define and Plan stages
 
 #### The Triad
 
 1. **Product-Manager (Product Manager)**: Defines **What** and **Why**
 2. **Architect (System Architect)**: Defines **How** (Strategic/Technical)
-3. **Tech-Lead (Engineering Manager)**: Defines **When** and **Who** (Tactical/Resourcing)
+3. **Tech-Lead (Engineering Manager; the `team-lead` agent, called Team-Lead in the sign-off tables)**: Defines **When** and **Who** (Tactical/Resourcing)
 
 #### Triad Boundaries
 
@@ -446,46 +504,67 @@ Product Manager is responsible for maintaining alignment between:
 | **Architect** | Design architecture, select technology, document current state, provide infrastructure baselines | Manage timelines, assign agents to tasks, define user problems or business priorities |
 | **Tech-Lead** | Estimate effort/timelines, assign agents, optimize execution, validate capacity | Rewrite architecture (unless timeline/budget breaks), change feature priorities, choose technology stack |
 
-#### PRD Creation Workflow (Triad Collaboration)
-
-**For Infrastructure/Deployment PRDs**:
+#### PRD and Spec Creation Workflow (Triad Collaboration)
 
-0. **PM**: Analyze product need (What & Why) - read product vision, OKRs, user stories
-0.5. **Architect**: Provide baseline report documenting current infrastructure state
-1. **PM**: Draft PRD via `/aod.define`, incorporating Architect baseline into "Current State" section
-2. **Tech-Lead**: Feasibility review - estimate timeline, identify agents needed, validate capacity
-3. **Architect**: Technical review - validate infrastructure claims match baseline, confirm technical feasibility
-4. **PM**: Finalize PRD incorporating all Triad feedback
+`/aod.define` researches the feature and writes two files from the same findings: the PRD in `docs/product/02_PRD/` (what and why) and `specs/{feature-id}/spec.md` (testable requirements). The findings are kept next to spec.md in `research.md`. The PRD and spec.md are reviewed as one scope, and the owner accepts them once. The owner is the person who decides for the project, called the user in the escalation rules below. The PRD type is inferred from the Auto-Detection Criteria below; the owner can correct it by requesting changes.
 
-**For Feature PRDs** (greenfield work):
+**For Infrastructure/Deployment PRDs**:
 
-0. **PM**: Analyze product need (What & Why)
-1. **PM**: Draft PRD via `/aod.define`
-2. **[Parallel]** Architect + Tech-Lead: Review PRD for technical feasibility and timeline accuracy
-3. **PM**: Finalize PRD incorporating Triad feedback
+1. **Architect**: Provide baseline report documenting current infrastructure state, before drafting starts
+2. **`/aod.define`**: Research the feature (knowledge base, codebase, architecture and product docs, web), then draft the PRD and spec.md, taking claims about current infrastructure from the baseline
+3. **[Parallel]** PM + Architect: PM reviews the PRD and spec.md for product alignment, user stories, success metrics, and scope; Architect checks their claims about the existing system against the baseline
+4. **Owner**: Accept, request changes, or stop (see Owner Decision)
+
+**For Feature PRDs**:
+
+1. **`/aod.define`**: Research the feature, then draft the PRD and spec.md
+2. **PM**: Review the PRD and spec.md for product alignment, user stories, success metrics, and scope. Under the Full tier, Architect checks their claims about the existing system against the architecture docs and code, in parallel
+3. **Owner**: Accept, request changes, or stop (see Owner Decision)
+
+**Review Rules**:
+- The PM review runs under every tier. The Tech-Lead does not review at Define; the timeline is estimated at Plan, by `/aod.tasks`
+- The Architect gives a verdict at Define only on claims about the existing system. Design, feasibility, and approach remarks are recorded as "carry to plan" and do not affect the verdict
+- The Architect also reviews, for any PRD type and tier, when the PRD carries an Architect sign-off that is not approved
+- When the PRD is already approved and only spec.md is missing, the PRD keeps its text and its sign-offs, and the PM alone reviews spec.md against it
+- The most severe verdict of a round counts. After CHANGES_REQUESTED, the PRD and spec.md are revised and reviewed again; after three CHANGES_REQUESTED rounds in a row, the review stops, the open findings go to the owner, and nothing is approved
+- BLOCKED stops the review at once. The owner then agrees a fix, after which the files are reviewed again, or overrides the block with a written justification, or aborts. An override is recorded as `BLOCKED_OVERRIDDEN` and counts as approved. An autonomous run halts and never overrides
+
+**Owner Decision**: once the PRD and spec.md are approved, `/aod.define` shows a summary with the open concerns and asks the owner whether this is the right scope to plan.
+- **Accept**: recorded in spec.md as `owner_acceptance`, with the decision `accepted`. Plan is next
+- **Request changes**: the PRD and spec.md are revised and reviewed again, and the owner decides again
+- **Stop**: the files stay and nothing is recorded. `/aod.define #NNN` returns to this decision later
+- Under the Light tier and in autonomous runs the owner is not asked, and `auto-accepted` is recorded
+- To change the scope before planning, run `/aod.define #NNN --revision`. It removes the acceptance, and the changed files are reviewed and accepted again
+- The acceptance is not a sign-off, and `/aod.plan` does not require it; `/aod.run` stops at Define until it is recorded
 
 **Auto-Detection Criteria**:
 PRD is classified as "Infrastructure/Deployment" if topic/description contains keywords: "deploy", "deployment", "infrastructure", "production", "staging", "vercel", "database provisioning", "environment setup"
 
+A keyword counts only when it names what the feature delivers, not when it is mentioned in passing.
+
 #### Validation Gates
 
-All PRDs MUST have:
-- ✅ Architect baseline report (if infrastructure work)
-- ✅ Tech-Lead feasibility check with timeline estimate
-- ✅ Architect technical review with approval
-- ✅ PRD timeline based on Tech-Lead estimate (not PM guess)
-- ✅ PRD infrastructure claims validated by Architect against baseline
+Before Plan starts, every PRD and spec.md MUST have:
+- ✅ PM sign-off on both files
+- ✅ Architect baseline report, written before drafting (Infrastructure PRDs)
+- ✅ Architect sign-off on the PRD (Infrastructure PRDs, and every PRD under the Full tier): claims about the existing system match the baseline or, without one, the architecture docs and code
+- ✅ No timeline estimate in the PRD: its Timeline section points to `feasibility-check.md`, and holds a date only when the owner gave it
+
+A PRD that is already approved is not reopened just to meet these checks. It keeps its Timeline, and a missing baseline or a Full-tier Architect review is added the next time the PRD and spec.md are reviewed together.
+
+Before Build starts, every feature MUST have:
+- ✅ Every sign-off that Principle X requires on plan.md and tasks.md
+- ✅ Tech-Lead feasibility check with timeline estimate, written and checked by `/aod.tasks`
 
 #### Veto Authority Matrix
 
 | Scenario | Who Can Veto | Veto Grounds |
 |----------|-------------|--------------|
-| PRD claims infrastructure status | **Architect** | Claims contradict architecture baseline documentation |
-| PRD proposes technical approach | **Architect** | Approach is technically infeasible or violates architectural principles |
-| PRD estimates timeline | **Tech-Lead** | Timeline ignores capacity constraints or current completion state |
-| PRD changes feature priority | **PM** | Misaligned with product vision, OKRs, or user needs |
+| PRD or spec.md makes claims about the existing system | **Architect** (at Define for Infrastructure PRDs and under the Full tier, otherwise by rejecting the plan.md that builds on them) | Claims contradict the architecture baseline or, without one, the architecture docs and code |
+| plan.md sets the technical approach, including one taken from the PRD or spec.md | **Architect** | Approach is technically infeasible or violates architectural principles. When a spec.md requirement is the cause, it is changed first, with `/aod.define --revision` |
+| PRD or spec.md changes feature priority | **PM** | Misaligned with product vision, OKRs, or user needs |
 | plan.md violates product requirements | **PM** | Technical design doesn't serve user needs or business goals |
-| tasks.md timeline unrealistic | **Tech-Lead** | Task breakdown doesn't account for dependencies or capacity |
+| tasks.md timeline unrealistic | **Tech-Lead** | Timeline or task breakdown ignores dependencies, capacity constraints, or current completion state |
 
 **Veto Process**:
 1. Agent invokes veto with clear rationale and supporting evidence
@@ -514,25 +593,26 @@ All PRDs MUST have:
 
 #### Success Criteria
 
-- PRDs have <3 technical inaccuracies (measured by Architect review)
-- PRD timelines within 20% of actual delivery (measured post-implementation)
-- Architect review time <30 minutes for technical validation
-- Triad workflow adds <2 hours to PRD creation cycle time (quality over speed)
+- PRD and spec.md have <3 wrong claims about the existing system (measured by the Architect review at Define, for Infrastructure PRDs and under the Full tier)
+- Tech-Lead estimates within 20% of actual delivery (measured post-implementation)
+- Architect review time at Define <30 minutes, when that review runs
+- The Define review adds <2 hours to Define cycle time, not counting the time the owner takes to decide (quality over speed)
 
 #### Non-Compliance
 
-- **PRD finalized without Triad review** → Reject PRD, request revision with proper Triad validation
-- **PM makes technical claims without Architect validation** → Architect exercises veto authority
-- **PM estimates timeline without Tech-Lead input** → Tech-Lead exercises veto authority
+- **PRD or spec.md used without its required Define sign-offs** → Stop, and run `/aod.define` to have both files reviewed
+- **PRD or spec.md makes wrong claims about the existing system** → Architect exercises veto authority, at Define or on plan.md (see Veto Authority Matrix)
+- **Timeline estimated without the Tech-Lead** → Tech-Lead exercises veto authority on tasks.md
 - **Repeated violations** → Escalate to user for governance review
 
 #### Document Storage Standards
 
 | Document | Location | Owner | Purpose |
 |----------|----------|-------|---------|
-| Architect Baseline | `specs/{feature-id}/architect-baseline.md` | Architect | Current infrastructure state for deployment PRDs |
-| Feasibility Check | `specs/{feature-id}/feasibility-check.md` | Tech-Lead | Timeline, agent assignments, capacity validation |
-| Architect PRD Review | `docs/agents/architect/{date}_{feature}_prd-review_ARCH.md` | Architect | Technical validation report |
+| Architect Baseline | `specs/{feature-id}/architect-baseline.md` | Architect | Current infrastructure state for deployment PRDs, written before drafting |
+| Research | `specs/{feature-id}/research.md` | `/aod.define` | Findings behind the PRD and spec.md. Plan adds its own section |
+| Feasibility Check | `specs/{feature-id}/feasibility-check.md` | Tech-Lead | Timeline estimate and feasibility review, written at Plan by `/aod.tasks` |
+| Architect PRD Review | PRD frontmatter, `triad.architect_signoff` | Architect | Verdict and summary of the check of claims about the existing system, whenever the Architect reviews at Define. The full review is in `.aod/results/architect-{NNN}-define.md`, a working file that is not committed and that a later review overwrites |
 
 **Reference**: See `docs/standards/TRIAD_COLLABORATION.md` for comprehensive Triad workflow guide, artifact templates, and practical examples
 
@@ -549,13 +629,13 @@ The AOD Lifecycle is a single, named sequence of **6 stages** organized into **3
 | Stage | Purpose | Primary Command |
 |-------|---------|-----------------|
 | **Discover** | Capture ideas, score with ICE, gather evidence | `/aod.discover` |
-| **Define** | Create PRD with Triad validation | `/aod.define` |
+| **Define** | Research the feature, then create the PRD and spec.md in one pass, with one review and one owner acceptance | `/aod.define` |
 
 **Delivery Phase** (How to build and ship):
 
 | Stage | Purpose | Primary Command |
 |-------|---------|-----------------|
-| **Plan** | Create spec, architecture plan, and task breakdown | `/aod.plan` |
+| **Plan** | Create architecture plan and task breakdown from the approved spec | `/aod.plan` |
 | **Build** | Implement tasks with Architect checkpoints | `/aod.build` |
 | **Deliver** | Validate against DoD, run retrospective, close feature | `/aod.deliver` |
 
@@ -572,15 +652,18 @@ Governance gates are a **separate layer** from lifecycle stages. Gates are Triad
 | Gate Location | Checkpoint | Approvers |
 |---------------|------------|-----------|
 | Discover exit | ICE score + PM validation | PM |
-| Define exit | PRD Triad review | PM + Architect + Team-Lead |
-| Plan: spec | Spec sign-off | PM |
+| Define exit | PRD and spec sign-off | PM, plus Architect on the PRD for Infrastructure PRDs and under the Full tier |
 | Plan: project-plan | Plan sign-off | PM + Architect |
 | Plan: tasks | Triple sign-off | PM + Architect + Team-Lead |
 | Build (continuous) | Architect checkpoints | Architect |
 | Deliver exit | Definition of Done check | PM + Architect + Team-Lead |
 | Document (per step) | Human approval | Human (accept/reject/skip per step) |
 
+After the Define sign-off comes the owner's acceptance of the scope (see Owner Decision in Principle XI). It is a recorded decision, not a gate, so the gate counts below leave it out. The tiers table shows it because the tier decides whether Define pauses to ask the owner or records the acceptance without asking.
+
 **Invariants**:
+- PM review of the PRD and spec.md applies to **all tiers**
+- PM + Architect sign-off on plan.md applies to **all tiers**
 - Triple sign-off (PM + Architect + Team-Lead on tasks.md) is the **minimum governance floor** for all tiers
 - DoD check applies to **all tiers**
 - Architect build checkpoints apply to **all tiers**
@@ -588,19 +671,21 @@ Governance gates are a **separate layer** from lifecycle stages. Gates are Triad
 
 ### Governance Tiers
 
-Three tiers determine which gates are active. Tiers affect only the Discover, Define, and Plan stage gates.
+Three tiers determine which gates are active. Tiers affect only the Discover and Define stages; all other gates are the same in every tier.
 
 | Tier | Discover Gate | Define Gate | Plan Gates | Build Gate | Deliver Gate | Document Gate |
 |------|---------------|-------------|------------|------------|--------------|---------------|
-| **Light** | Optional | Skip | Triple sign-off only | On | DoD | Human approval |
-| **Standard** (default) | On | On | PM+Arch + Triple | On | DoD | Human approval |
-| **Full** | On | On | PM spec + PM+Arch plan + Triple | On | DoD | Human approval |
+| **Light** | Optional | PM review, no acceptance pause | PM+Arch plan + Triple | On | DoD | Human approval |
+| **Standard** (default) | On | PM review and acceptance pause | PM+Arch plan + Triple | On | DoD | Human approval |
+| **Full** | On | PM review, Architect claims review for every PRD type, and acceptance pause | PM+Arch plan + Triple | On | DoD | Human approval |
+
+For Infrastructure PRDs, the Architect claims review runs in every tier. Autonomous runs do not pause for acceptance in any tier.
 
-**When to use each tier**:
+**When to use each tier** (gate counts are rows of the Governance Gates table):
 
-- **Light** (2 gates): Solo developers, prototypes, internal tools. Minimizes ceremony while preserving the governance floor (Triple sign-off + DoD).
-- **Standard** (6 gates, default): Team projects and production features. All Discover, Define, and Plan gates active with Architect checkpoints in Build.
-- **Full** (all gates): Regulated industries, critical systems, high-risk deployments. Adds a separate PM spec sign-off in the Plan stage for maximum traceability.
+- **Light** (6 gates): Solo developers, prototypes, internal tools. Makes the Discover gate optional and drops the acceptance pause at Define. Every other gate stays on, including the PM review of the PRD and spec.md and the governance floor (Triple sign-off + DoD).
+- **Standard** (7 gates, default): Team projects and production features. All gates active, with an acceptance pause at Define.
+- **Full** (7 gates): Regulated industries, critical systems, high-risk deployments. Adds the Architect claims review at the Define gate for every PRD type.
 
 ### Governance Configuration
 
@@ -710,7 +795,7 @@ The tier is configured **per project**, not per feature. The default tier is `st
 
 This constitution is a living document that evolves with the project. When principles conflict with practical needs, the constitution should be amended rather than ignored.
 
-**Version**: 1.0.0 | **Ratified**: {{RATIFICATION_DATE}} | **Last Amended**: {{RATIFICATION_DATE}}
+**Version**: 1.1.0 | **Ratified**: {{RATIFICATION_DATE}} | **Last Amended**: {{RATIFICATION_DATE}}
 
 ---
 
````

</details>

---

## Appendix: constitution changes (#212)

For the [One-pass Plan release note](#release-notes--one-pass-plan-212), which says how to apply them.

<details>
<summary>The patch: all changes, for <code>git apply</code></summary>

````diff
--- a/.aod/memory/constitution.md
+++ b/.aod/memory/constitution.md
@@ -255,8 +255,9 @@
 | Artifact | Required Sign-Offs |
 |----------|--------------------|
 | PRD and spec.md (Define) | PM, plus Architect on the PRD for Infrastructure PRDs and under the Full tier |
-| plan.md | PM + Architect |
-| tasks.md | PM + Architect + Team-Lead |
+| plan.md and tasks.md (Plan) | PM + Architect + Team-Lead |
+
+One exception: an older plan.md that only the PM and Architect had to approve stays approved (see Validation Gates in Principle XI).
 
 1. **Product Manager (product-manager)** validates product alignment and user value
 2. **Architect** validates technical soundness and architectural consistency; at Define, only the claims about the existing system
@@ -273,11 +274,9 @@
 - ALWAYS validate spec.md aligns with product vision, OKRs, and user stories
 - ALWAYS get PM sign-off on the PRD and spec.md at Define, under every tier, before creating plan.md
 - ALWAYS get Architect sign-off on the PRD at Define for Infrastructure PRDs and under the Full tier
-- ALWAYS get Architect review on plan.md for technical decisions and architecture alignment
-- ALWAYS get PM sign-off on plan.md before creating tasks.md
-- ALWAYS get Architect review on tasks.md for implementation approach
-- ALWAYS get PM sign-off on tasks.md before implementation begins
-- ALWAYS get Team-Lead sign-off on tasks.md for timeline and capacity before implementation begins
+- ALWAYS get PM sign-off on plan.md and tasks.md before implementation begins
+- ALWAYS get Architect sign-off on plan.md and tasks.md, for technical decisions, architecture alignment, and implementation approach, before implementation begins
+- ALWAYS get Team-Lead sign-off on plan.md and tasks.md, for timeline and capacity, before implementation begins (one exception for an older plan.md: see Validation Gates in Principle XI)
 - NEVER implement features without documented product context
 - NEVER implement technical designs that violate project architecture
 
@@ -479,7 +478,7 @@
 - **product-manager agent**: Product Manager with alignment validation expertise
 - **architect agent**: Architect with technical design and review expertise
 - **/aod.define**: Create the PRD and spec.md in one pass, with one review and one owner acceptance
-- **/aod.plan**: Plan stage orchestrator — checks Define's approved spec, then chains project-plan → tasks with governance gates
+- **/aod.plan**: Create plan.md and tasks.md in one pass from the approved PRD and spec.md, with one review by PM, Architect, and Team-Lead and one owner acceptance
 - **/aod.analyze**: Validate consistency across artifacts
 
 **Reference**: See `.claude/agents/product-manager.md` for PM responsibilities, `.claude/agents/architect.md` for Architect responsibilities, and `docs/standards/PRODUCT_SPEC_ALIGNMENT.md` for comprehensive alignment guide
@@ -513,27 +512,27 @@
 1. **Architect**: Provide baseline report documenting current infrastructure state, before drafting starts
 2. **`/aod.define`**: Research the feature (knowledge base, codebase, architecture and product docs, web), then draft the PRD and spec.md, taking claims about current infrastructure from the baseline
 3. **[Parallel]** PM + Architect: PM reviews the PRD and spec.md for product alignment, user stories, success metrics, and scope; Architect checks their claims about the existing system against the baseline
-4. **Owner**: Accept, request changes, or stop (see Owner Decision)
+4. **Owner**: Accept, request changes, or stop (see Owner Decision at Define)
 
 **For Feature PRDs**:
 
 1. **`/aod.define`**: Research the feature, then draft the PRD and spec.md
 2. **PM**: Review the PRD and spec.md for product alignment, user stories, success metrics, and scope. Under the Full tier, Architect checks their claims about the existing system against the architecture docs and code, in parallel
-3. **Owner**: Accept, request changes, or stop (see Owner Decision)
+3. **Owner**: Accept, request changes, or stop (see Owner Decision at Define)
 
 **Review Rules**:
-- The PM review runs under every tier. The Tech-Lead does not review at Define; the timeline is estimated at Plan, by `/aod.tasks`
+- The PM review runs under every tier. The Tech-Lead does not review at Define; it writes the timeline estimate at Plan, in the `/aod.plan` review
 - The Architect gives a verdict at Define only on claims about the existing system. Design, feasibility, and approach remarks are recorded as "carry to plan" and do not affect the verdict
 - The Architect also reviews, for any PRD type and tier, when the PRD carries an Architect sign-off that is not approved
 - When the PRD is already approved and only spec.md is missing, the PRD keeps its text and its sign-offs, and the PM alone reviews spec.md against it
 - The most severe verdict of a round counts. After CHANGES_REQUESTED, the PRD and spec.md are revised and reviewed again; after three CHANGES_REQUESTED rounds in a row, the review stops, the open findings go to the owner, and nothing is approved
 - BLOCKED stops the review at once. The owner then agrees a fix, after which the files are reviewed again, or overrides the block with a written justification, or aborts. An override is recorded as `BLOCKED_OVERRIDDEN` and counts as approved. An autonomous run halts and never overrides
 
-**Owner Decision**: once the PRD and spec.md are approved, `/aod.define` shows a summary with the open concerns and asks the owner whether this is the right scope to plan.
+**Owner Decision at Define**: once the PRD and spec.md are approved, `/aod.define` shows a summary with the open concerns and asks the owner whether this is the right scope to plan.
 - **Accept**: recorded in spec.md as `owner_acceptance`, with the decision `accepted`. Plan is next
 - **Request changes**: the PRD and spec.md are revised and reviewed again, and the owner decides again
 - **Stop**: the files stay and nothing is recorded. `/aod.define #NNN` returns to this decision later
-- Under the Light tier and in autonomous runs the owner is not asked, and `auto-accepted` is recorded
+- Under the Light tier and in autonomous runs the owner is not asked, and `auto-accepted` is recorded (one exception, for `/aod.run`: see Governance Tiers)
 - To change the scope before planning, run `/aod.define #NNN --revision`. It removes the acceptance, and the changed files are reviewed and accepted again
 - The acceptance is not a sign-off, and `/aod.plan` does not require it; `/aod.run` stops at Define until it is recorded
 
@@ -541,6 +540,24 @@
 PRD is classified as "Infrastructure/Deployment" if topic/description contains keywords: "deploy", "deployment", "infrastructure", "production", "staging", "vercel", "database provisioning", "environment setup"
 
 A keyword counts only when it names what the feature delivers, not when it is mentioned in passing.
+
+#### Plan Review and Owner Decision
+
+`/aod.plan` writes two files from the approved PRD and spec.md: plan.md (how the feature is built) and tasks.md (the work, in order). The PM, Architect, and Tech-Lead review them as one scope, and the owner accepts the plan once.
+
+**Review Rules**:
+- All three roles review under every tier and for every PRD type, and each signs both files
+- The Tech-Lead writes the agent assignments (`agent-assignments.md`) and the timeline estimate (`feasibility-check.md`) during the review, before giving a verdict
+- When plan.md is already approved, tasks.md is not, and the PRD and spec.md have not changed since, plan.md keeps its text and its sign-offs, and the three roles review and sign only tasks.md, against that plan.md. If a finding that prevents approval can only be settled by changing plan.md, its approval is withdrawn and all three roles review both files
+- The rules at Define for the most severe verdict, the limit of three CHANGES_REQUESTED rounds, and BLOCKED apply here too, to plan.md and tasks.md. An override counts as approved at Plan, but `/aod.deliver` refuses to close the feature while it stands. To clear it, have the files reviewed again with `/aod.plan #NNN --revision`
+
+**Owner Decision at Plan**: once plan.md and tasks.md are approved, `/aod.plan` shows a summary with the estimate and the open concerns and asks the owner whether this is the plan to build.
+- **Accept**: recorded in plan.md as `owner_acceptance`, with the decision `accepted`. Build is next
+- **Request changes**: plan.md and tasks.md are revised and reviewed again, and the owner decides again. A request that changes what the feature delivers goes to `/aod.define #NNN --revision` first
+- **Stop**: the files stay and nothing is recorded. `/aod.plan #NNN` returns to this decision later
+- Under the Light tier and in autonomous runs the owner is not asked, and `auto-accepted` is recorded (one exception, for `/aod.run`: see Governance Tiers)
+- To change the plan later, run `/aod.plan #NNN --revision`. It removes the acceptance, and the files are reviewed and accepted again
+- The acceptance is not a sign-off, and `/aod.build` does not require it; `/aod.run` stops at Plan until it is recorded
 
 #### Validation Gates
 
@@ -554,7 +571,9 @@
 
 Before Build starts, every feature MUST have:
 - ✅ Every sign-off that Principle X requires on plan.md and tasks.md
-- ✅ Tech-Lead feasibility check with timeline estimate, written and checked by `/aod.tasks`
+- ✅ Tech-Lead feasibility check with timeline estimate. The Tech-Lead writes it in the `/aod.plan` review; one written before Plan had a single review stays valid
+
+A plan.md that has PM and Architect approval but no Tech-Lead sign-off, because it was reviewed when plan.md needed only those two, stays approved. It is not reopened just to add the third sign-off. A Tech-Lead sign-off that is there must be approved, and tasks.md always needs all three.
 
 #### Veto Authority Matrix
 
@@ -564,7 +583,7 @@
 | plan.md sets the technical approach, including one taken from the PRD or spec.md | **Architect** | Approach is technically infeasible or violates architectural principles. When a spec.md requirement is the cause, it is changed first, with `/aod.define --revision` |
 | PRD or spec.md changes feature priority | **PM** | Misaligned with product vision, OKRs, or user needs |
 | plan.md violates product requirements | **PM** | Technical design doesn't serve user needs or business goals |
-| tasks.md timeline unrealistic | **Tech-Lead** | Timeline or task breakdown ignores dependencies, capacity constraints, or current completion state |
+| tasks.md timeline unrealistic | **Tech-Lead** (in the `/aod.plan` review, based on the estimate it writes there) | Timeline or task breakdown ignores dependencies, capacity constraints, or current completion state |
 
 **Veto Process**:
 1. Agent invokes veto with clear rationale and supporting evidence
@@ -583,7 +602,7 @@
 **Level 2: Constitution Arbitration** (<15 minutes)
 - If no consensus, check Constitution for governing principle
 - Apply constitutional principle to resolve disagreement
-- Example: PM wants 2-week timeline, Tech-Lead says 4 weeks → Apply Principle IX (realistic timelines), defer to Tech-Lead's capacity-based estimate
+- Example: PM wants 2-week timeline, Tech-Lead says 4 weeks → Apply Principle XI (Triad Boundaries: the Tech-Lead estimates timelines, the PM does not), defer to Tech-Lead's capacity-based estimate
 
 **Level 3: User Decision** (variable time)
 - If Constitution doesn't resolve, escalate to user
@@ -611,7 +630,7 @@
 |----------|----------|-------|---------|
 | Architect Baseline | `specs/{feature-id}/architect-baseline.md` | Architect | Current infrastructure state for deployment PRDs, written before drafting |
 | Research | `specs/{feature-id}/research.md` | `/aod.define` | Findings behind the PRD and spec.md. Plan adds its own section |
-| Feasibility Check | `specs/{feature-id}/feasibility-check.md` | Tech-Lead | Timeline estimate and feasibility review, written at Plan by `/aod.tasks` |
+| Feasibility Check | `specs/{feature-id}/feasibility-check.md` | Tech-Lead | Timeline estimate and feasibility review, written in the `/aod.plan` review |
 | Architect PRD Review | PRD frontmatter, `triad.architect_signoff` | Architect | Verdict and summary of the check of claims about the existing system, whenever the Architect reviews at Define. The full review is in `.aod/results/architect-{NNN}-define.md`, a working file that is not committed and that a later review overwrites |
 
 **Reference**: See `docs/standards/TRIAD_COLLABORATION.md` for comprehensive Triad workflow guide, artifact templates, and practical examples
@@ -635,7 +654,7 @@
 
 | Stage | Purpose | Primary Command |
 |-------|---------|-----------------|
-| **Plan** | Create architecture plan and task breakdown from the approved spec | `/aod.plan` |
+| **Plan** | Create plan.md and tasks.md in one pass from the approved PRD and spec.md, with one review and one owner acceptance | `/aod.plan` |
 | **Build** | Implement tasks with Architect checkpoints | `/aod.build` |
 | **Deliver** | Validate against DoD, run retrospective, close feature | `/aod.deliver` |
 
@@ -653,39 +672,37 @@
 |---------------|------------|-----------|
 | Discover exit | ICE score + PM validation | PM |
 | Define exit | PRD and spec sign-off | PM, plus Architect on the PRD for Infrastructure PRDs and under the Full tier |
-| Plan: project-plan | Plan sign-off | PM + Architect |
-| Plan: tasks | Triple sign-off | PM + Architect + Team-Lead |
+| Plan exit | Plan and tasks sign-off | PM + Architect + Team-Lead on plan.md and tasks.md |
 | Build (continuous) | Architect checkpoints | Architect |
 | Deliver exit | Definition of Done check | PM + Architect + Team-Lead |
 | Document (per step) | Human approval | Human (accept/reject/skip per step) |
 
-After the Define sign-off comes the owner's acceptance of the scope (see Owner Decision in Principle XI). It is a recorded decision, not a gate, so the gate counts below leave it out. The tiers table shows it because the tier decides whether Define pauses to ask the owner or records the acceptance without asking.
+After the Define sign-off comes the owner's acceptance of the scope, and after the Plan sign-off the owner's acceptance of the plan (see Owner Decision at Define and Owner Decision at Plan in Principle XI). Both are recorded decisions, not gates, so the gate counts below leave them out. The tiers table shows them because the tier decides whether Define and Plan pause to ask the owner or record the acceptance without asking.
 
 **Invariants**:
 - PM review of the PRD and spec.md applies to **all tiers**
-- PM + Architect sign-off on plan.md applies to **all tiers**
-- Triple sign-off (PM + Architect + Team-Lead on tasks.md) is the **minimum governance floor** for all tiers
+- The Plan gate (PM + Architect + Team-Lead sign-off on plan.md and tasks.md) is the **minimum governance floor** for all tiers
 - DoD check applies to **all tiers**
 - Architect build checkpoints apply to **all tiers**
 - Document stage (human approval per step) applies to **all tiers**
 
 ### Governance Tiers
 
-Three tiers determine which gates are active. Tiers affect only the Discover and Define stages; all other gates are the same in every tier.
-
-| Tier | Discover Gate | Define Gate | Plan Gates | Build Gate | Deliver Gate | Document Gate |
+Three tiers determine which gates are active. Tiers affect only the Discover and Define gates and the owner's acceptance pauses at Define and Plan; all other gates are the same in every tier.
+
+| Tier | Discover Gate | Define Gate | Plan Gate | Build Gate | Deliver Gate | Document Gate |
 |------|---------------|-------------|------------|------------|--------------|---------------|
-| **Light** | Optional | PM review, no acceptance pause | PM+Arch plan + Triple | On | DoD | Human approval |
-| **Standard** (default) | On | PM review and acceptance pause | PM+Arch plan + Triple | On | DoD | Human approval |
-| **Full** | On | PM review, Architect claims review for every PRD type, and acceptance pause | PM+Arch plan + Triple | On | DoD | Human approval |
-
-For Infrastructure PRDs, the Architect claims review runs in every tier. Autonomous runs do not pause for acceptance in any tier.
+| **Light** | Optional | PM review, no acceptance pause | PM + Architect + Team-Lead review, no acceptance pause | On | DoD | Human approval |
+| **Standard** (default) | On | PM review and acceptance pause | PM + Architect + Team-Lead review and acceptance pause | On | DoD | Human approval |
+| **Full** | On | PM review, Architect claims review for every PRD type, and acceptance pause | PM + Architect + Team-Lead review and acceptance pause | On | DoD | Human approval |
+
+For Infrastructure PRDs, the Architect claims review runs in every tier. Autonomous runs do not pause for acceptance in any tier, with one exception: `/aod.run` asks the owner when it resumes at Define with spec.md already written but not yet accepted, and when it is at Plan and finds plan.md and tasks.md approved but not yet accepted, because the owner may have chosen Stop earlier. Under the Light tier the acceptance is still recorded without asking.
 
 **When to use each tier** (gate counts are rows of the Governance Gates table):
 
-- **Light** (6 gates): Solo developers, prototypes, internal tools. Makes the Discover gate optional and drops the acceptance pause at Define. Every other gate stays on, including the PM review of the PRD and spec.md and the governance floor (Triple sign-off + DoD).
-- **Standard** (7 gates, default): Team projects and production features. All gates active, with an acceptance pause at Define.
-- **Full** (7 gates): Regulated industries, critical systems, high-risk deployments. Adds the Architect claims review at the Define gate for every PRD type.
+- **Light** (5 gates): Solo developers, prototypes, internal tools. Makes the Discover gate optional and drops the acceptance pauses at Define and Plan. Every other gate stays on, including the PM review of the PRD and spec.md and the governance floor (Plan gate + DoD).
+- **Standard** (6 gates, default): Team projects and production features. All gates active, with an acceptance pause at Define and at Plan.
+- **Full** (6 gates): Regulated industries, critical systems, high-risk deployments. Everything in Standard, plus the Architect claims review at the Define gate for every PRD type.
 
 ### Governance Configuration
 
````

</details>

<details>
<summary>The same 19 places one by one, old and new wording, to paste by hand</summary>

**1. Principle X. Product-Spec Alignment & Architecture Review**

Old:

````text
| plan.md | PM + Architect |
| tasks.md | PM + Architect + Team-Lead |
````

New:

````text
| plan.md and tasks.md (Plan) | PM + Architect + Team-Lead |

One exception: an older plan.md that only the PM and Architect had to approve stays approved (see Validation Gates in Principle XI).
````

**2. Principle X. Product-Spec Alignment & Architecture Review**

Old:

````text
- ALWAYS get Architect review on plan.md for technical decisions and architecture alignment
- ALWAYS get PM sign-off on plan.md before creating tasks.md
- ALWAYS get Architect review on tasks.md for implementation approach
- ALWAYS get PM sign-off on tasks.md before implementation begins
- ALWAYS get Team-Lead sign-off on tasks.md for timeline and capacity before implementation begins
````

New:

````text
- ALWAYS get PM sign-off on plan.md and tasks.md before implementation begins
- ALWAYS get Architect sign-off on plan.md and tasks.md, for technical decisions, architecture alignment, and implementation approach, before implementation begins
- ALWAYS get Team-Lead sign-off on plan.md and tasks.md, for timeline and capacity, before implementation begins (one exception for an older plan.md: see Validation Gates in Principle XI)
````

**3. Principle X. Product-Spec Alignment & Architecture Review**

Old:

````text
- **/aod.plan**: Plan stage orchestrator — checks Define's approved spec, then chains project-plan → tasks with governance gates
````

New:

````text
- **/aod.plan**: Create plan.md and tasks.md in one pass from the approved PRD and spec.md, with one review by PM, Architect, and Team-Lead and one owner acceptance
````

**4. Principle XI. SDLC Triad Collaboration, "PRD and Spec Creation Workflow (Triad Collaboration)"**

Old:

````text
4. **Owner**: Accept, request changes, or stop (see Owner Decision)
````

New:

````text
4. **Owner**: Accept, request changes, or stop (see Owner Decision at Define)
````

**5. Principle XI. SDLC Triad Collaboration, "PRD and Spec Creation Workflow (Triad Collaboration)"**

Old:

````text
3. **Owner**: Accept, request changes, or stop (see Owner Decision)
````

New:

````text
3. **Owner**: Accept, request changes, or stop (see Owner Decision at Define)
````

**6. Principle XI. SDLC Triad Collaboration, "PRD and Spec Creation Workflow (Triad Collaboration)"**

Old:

````text
- The PM review runs under every tier. The Tech-Lead does not review at Define; the timeline is estimated at Plan, by `/aod.tasks`
````

New:

````text
- The PM review runs under every tier. The Tech-Lead does not review at Define; it writes the timeline estimate at Plan, in the `/aod.plan` review
````

**7. Principle XI. SDLC Triad Collaboration, "PRD and Spec Creation Workflow (Triad Collaboration)"**

Old:

````text
**Owner Decision**: once the PRD and spec.md are approved, `/aod.define` shows a summary with the open concerns and asks the owner whether this is the right scope to plan.
````

New:

````text
**Owner Decision at Define**: once the PRD and spec.md are approved, `/aod.define` shows a summary with the open concerns and asks the owner whether this is the right scope to plan.
````

**8. Principle XI. SDLC Triad Collaboration, "PRD and Spec Creation Workflow (Triad Collaboration)"**

Old:

````text
- Under the Light tier and in autonomous runs the owner is not asked, and `auto-accepted` is recorded
````

New:

````text
- Under the Light tier and in autonomous runs the owner is not asked, and `auto-accepted` is recorded (one exception, for `/aod.run`: see Governance Tiers)
````

**9. Principle XI. SDLC Triad Collaboration, "PRD and Spec Creation Workflow (Triad Collaboration)"**

Nothing is replaced here. Add this new part above the heading `#### Validation Gates`:

````text
#### Plan Review and Owner Decision

`/aod.plan` writes two files from the approved PRD and spec.md: plan.md (how the feature is built) and tasks.md (the work, in order). The PM, Architect, and Tech-Lead review them as one scope, and the owner accepts the plan once.

**Review Rules**:
- All three roles review under every tier and for every PRD type, and each signs both files
- The Tech-Lead writes the agent assignments (`agent-assignments.md`) and the timeline estimate (`feasibility-check.md`) during the review, before giving a verdict
- When plan.md is already approved, tasks.md is not, and the PRD and spec.md have not changed since, plan.md keeps its text and its sign-offs, and the three roles review and sign only tasks.md, against that plan.md. If a finding that prevents approval can only be settled by changing plan.md, its approval is withdrawn and all three roles review both files
- The rules at Define for the most severe verdict, the limit of three CHANGES_REQUESTED rounds, and BLOCKED apply here too, to plan.md and tasks.md. An override counts as approved at Plan, but `/aod.deliver` refuses to close the feature while it stands. To clear it, have the files reviewed again with `/aod.plan #NNN --revision`

**Owner Decision at Plan**: once plan.md and tasks.md are approved, `/aod.plan` shows a summary with the estimate and the open concerns and asks the owner whether this is the plan to build.
- **Accept**: recorded in plan.md as `owner_acceptance`, with the decision `accepted`. Build is next
- **Request changes**: plan.md and tasks.md are revised and reviewed again, and the owner decides again. A request that changes what the feature delivers goes to `/aod.define #NNN --revision` first
- **Stop**: the files stay and nothing is recorded. `/aod.plan #NNN` returns to this decision later
- Under the Light tier and in autonomous runs the owner is not asked, and `auto-accepted` is recorded (one exception, for `/aod.run`: see Governance Tiers)
- To change the plan later, run `/aod.plan #NNN --revision`. It removes the acceptance, and the files are reviewed and accepted again
- The acceptance is not a sign-off, and `/aod.build` does not require it; `/aod.run` stops at Plan until it is recorded
````

**10. Principle XI. SDLC Triad Collaboration, "Validation Gates"**

Old:

````text
- ✅ Tech-Lead feasibility check with timeline estimate, written and checked by `/aod.tasks`
````

New:

````text
- ✅ Tech-Lead feasibility check with timeline estimate. The Tech-Lead writes it in the `/aod.plan` review; one written before Plan had a single review stays valid

A plan.md that has PM and Architect approval but no Tech-Lead sign-off, because it was reviewed when plan.md needed only those two, stays approved. It is not reopened just to add the third sign-off. A Tech-Lead sign-off that is there must be approved, and tasks.md always needs all three.
````

**11. Principle XI. SDLC Triad Collaboration, "Veto Authority Matrix"**

Old:

````text
| tasks.md timeline unrealistic | **Tech-Lead** | Timeline or task breakdown ignores dependencies, capacity constraints, or current completion state |
````

New:

````text
| tasks.md timeline unrealistic | **Tech-Lead** (in the `/aod.plan` review, based on the estimate it writes there) | Timeline or task breakdown ignores dependencies, capacity constraints, or current completion state |
````

**12. Principle XI. SDLC Triad Collaboration, "Triad Disagreement Escalation"**

Old:

````text
- Example: PM wants 2-week timeline, Tech-Lead says 4 weeks → Apply Principle IX (realistic timelines), defer to Tech-Lead's capacity-based estimate
````

New:

````text
- Example: PM wants 2-week timeline, Tech-Lead says 4 weeks → Apply Principle XI (Triad Boundaries: the Tech-Lead estimates timelines, the PM does not), defer to Tech-Lead's capacity-based estimate
````

**13. Principle XI. SDLC Triad Collaboration, "Document Storage Standards"**

Old:

````text
| Feasibility Check | `specs/{feature-id}/feasibility-check.md` | Tech-Lead | Timeline estimate and feasibility review, written at Plan by `/aod.tasks` |
````

New:

````text
| Feasibility Check | `specs/{feature-id}/feasibility-check.md` | Tech-Lead | Timeline estimate and feasibility review, written in the `/aod.plan` review |
````

**14. Lifecycle Stages**

Old:

````text
| **Plan** | Create architecture plan and task breakdown from the approved spec | `/aod.plan` |
````

New:

````text
| **Plan** | Create plan.md and tasks.md in one pass from the approved PRD and spec.md, with one review and one owner acceptance | `/aod.plan` |
````

**15. Governance Gates**

Old:

````text
| Plan: project-plan | Plan sign-off | PM + Architect |
| Plan: tasks | Triple sign-off | PM + Architect + Team-Lead |
````

New:

````text
| Plan exit | Plan and tasks sign-off | PM + Architect + Team-Lead on plan.md and tasks.md |
````

**16. Governance Gates**

Old:

````text
After the Define sign-off comes the owner's acceptance of the scope (see Owner Decision in Principle XI). It is a recorded decision, not a gate, so the gate counts below leave it out. The tiers table shows it because the tier decides whether Define pauses to ask the owner or records the acceptance without asking.
````

New:

````text
After the Define sign-off comes the owner's acceptance of the scope, and after the Plan sign-off the owner's acceptance of the plan (see Owner Decision at Define and Owner Decision at Plan in Principle XI). Both are recorded decisions, not gates, so the gate counts below leave them out. The tiers table shows them because the tier decides whether Define and Plan pause to ask the owner or record the acceptance without asking.
````

**17. Governance Gates**

Old:

````text
- PM + Architect sign-off on plan.md applies to **all tiers**
- Triple sign-off (PM + Architect + Team-Lead on tasks.md) is the **minimum governance floor** for all tiers
````

New:

````text
- The Plan gate (PM + Architect + Team-Lead sign-off on plan.md and tasks.md) is the **minimum governance floor** for all tiers
````

**18. Governance Tiers**

Old:

````text
Three tiers determine which gates are active. Tiers affect only the Discover and Define stages; all other gates are the same in every tier.

| Tier | Discover Gate | Define Gate | Plan Gates | Build Gate | Deliver Gate | Document Gate |
|------|---------------|-------------|------------|------------|--------------|---------------|
| **Light** | Optional | PM review, no acceptance pause | PM+Arch plan + Triple | On | DoD | Human approval |
| **Standard** (default) | On | PM review and acceptance pause | PM+Arch plan + Triple | On | DoD | Human approval |
| **Full** | On | PM review, Architect claims review for every PRD type, and acceptance pause | PM+Arch plan + Triple | On | DoD | Human approval |

For Infrastructure PRDs, the Architect claims review runs in every tier. Autonomous runs do not pause for acceptance in any tier.
````

New:

````text
Three tiers determine which gates are active. Tiers affect only the Discover and Define gates and the owner's acceptance pauses at Define and Plan; all other gates are the same in every tier.

| Tier | Discover Gate | Define Gate | Plan Gate | Build Gate | Deliver Gate | Document Gate |
|------|---------------|-------------|------------|------------|--------------|---------------|
| **Light** | Optional | PM review, no acceptance pause | PM + Architect + Team-Lead review, no acceptance pause | On | DoD | Human approval |
| **Standard** (default) | On | PM review and acceptance pause | PM + Architect + Team-Lead review and acceptance pause | On | DoD | Human approval |
| **Full** | On | PM review, Architect claims review for every PRD type, and acceptance pause | PM + Architect + Team-Lead review and acceptance pause | On | DoD | Human approval |

For Infrastructure PRDs, the Architect claims review runs in every tier. Autonomous runs do not pause for acceptance in any tier, with one exception: `/aod.run` asks the owner when it resumes at Define with spec.md already written but not yet accepted, and when it is at Plan and finds plan.md and tasks.md approved but not yet accepted, because the owner may have chosen Stop earlier. Under the Light tier the acceptance is still recorded without asking.
````

**19. Governance Tiers**

Old:

````text
- **Light** (6 gates): Solo developers, prototypes, internal tools. Makes the Discover gate optional and drops the acceptance pause at Define. Every other gate stays on, including the PM review of the PRD and spec.md and the governance floor (Triple sign-off + DoD).
- **Standard** (7 gates, default): Team projects and production features. All gates active, with an acceptance pause at Define.
- **Full** (7 gates): Regulated industries, critical systems, high-risk deployments. Adds the Architect claims review at the Define gate for every PRD type.
````

New:

````text
- **Light** (5 gates): Solo developers, prototypes, internal tools. Makes the Discover gate optional and drops the acceptance pauses at Define and Plan. Every other gate stays on, including the PM review of the PRD and spec.md and the governance floor (Plan gate + DoD).
- **Standard** (6 gates, default): Team projects and production features. All gates active, with an acceptance pause at Define and at Plan.
- **Full** (6 gates): Regulated industries, critical systems, high-risk deployments. Everything in Standard, plus the Architect claims review at the Define gate for every PRD type.
````

</details>

---

## Appendix: constitution changes (#213)

For the [Build release note](#update-your-constitution-build), which says how to apply them.

<details>
<summary>The patch: all changes, for <code>git apply</code></summary>

````diff
--- a/.aod/memory/constitution.md
+++ b/.aod/memory/constitution.md
@@ -249,7 +249,7 @@
 - All automated tests pass (CI/CD pipeline)
 - Code review approval required (minimum 1 reviewer)
 - Constitution compliance verified
-- Security scan passes (no vulnerabilities)
+- Security review passed. For a feature, this is the final review in `/aod.build` by the code-reviewer and, for a security-relevant change, the security-analyst: approved, or overridden by the owner with a written reason. For any other pull request, the code review covers security
 - Documentation updated if applicable
 
 **Branch Protection**:
@@ -483,7 +483,7 @@
 **Enforcement**:
 - Use `/aod.analyze` to validate product-spec-architecture consistency
 - Triad workflows enforce each artifact's required sign-offs before progression
-- PRs without PM and Architect approval are blocked from merge
+- PRs without the PM, Architect, and Team-Lead sign-offs that this principle requires on the PRD, spec.md, plan.md, and tasks.md are blocked from merge
 - Sign-offs are documented in artifact metadata
 
 **Tools & Skills**:
@@ -644,6 +644,7 @@
 | Research | `specs/{feature-id}/research.md` | `/aod.define` | Findings behind the PRD and spec.md. Plan adds its own section |
 | Feasibility Check | `specs/{feature-id}/feasibility-check.md` | Tech-Lead | Timeline estimate and feasibility review, written in the `/aod.plan` review |
 | Architect PRD Review | PRD frontmatter, `triad.architect_signoff` | Architect | Verdict and summary of the check of claims about the existing system, whenever the Architect reviews at Define. The full review is in `.aod/results/architect-{NNN}-define.md`, a working file that is not committed and that a later review overwrites |
+| Build Review | `specs/{feature-id}/build-review.md` | `/aod.build` | Verdicts and findings of the Architect checkpoint and the final review, and any override with its reason |
 
 **Reference**: See `docs/standards/TRIAD_COLLABORATION.md` for comprehensive Triad workflow guide, artifact templates, and practical examples
 
@@ -667,7 +668,7 @@
 | Stage | Purpose | Primary Command |
 |-------|---------|-----------------|
 | **Plan** | Create plan.md and tasks.md in one pass from the approved PRD and spec.md, with one review and one owner acceptance | `/aod.plan` |
-| **Build** | Implement tasks with Architect checkpoints | `/aod.build` |
+| **Build** | Implement the tasks in waves, with one Architect checkpoint and one final review of the branch | `/aod.build` |
 | **Deliver** | Validate against DoD, run retrospective, close feature | `/aod.deliver` |
 
 **Quality Phase** (Is the quality where it needs to be):
@@ -678,24 +679,30 @@
 
 ### Governance Gates
 
-Governance gates are a **separate layer** from lifecycle stages. Gates are Triad approval checkpoints that operate **at stage boundaries** -- they determine who approves, not what work is done.
+Governance gates are a **separate layer** from lifecycle stages. Gates are approval checkpoints, most of them **at stage boundaries** -- they determine who approves, not what work is done.
 
 | Gate Location | Checkpoint | Approvers |
 |---------------|------------|-----------|
 | Discover exit | ICE score + PM validation | PM |
 | Define exit | PRD and spec sign-off | PM, plus Architect on the PRD for Infrastructure PRDs and under the Full tier |
 | Plan exit | Plan and tasks sign-off | PM + Architect + Team-Lead on plan.md and tasks.md |
-| Build (continuous) | Architect checkpoints | Architect |
+| Build (during, and at the end) | One Architect checkpoint, then one final review of the branch | Architect at the checkpoint; code-reviewer at the final review, plus security-analyst when the branch has a security-relevant change |
 | Deliver exit | Definition of Done check | PM + Architect + Team-Lead |
 | Document (per step) | Human approval | Human (accept/reject/skip per step) |
 
 After the Define sign-off comes the owner's acceptance of the scope, and after the Plan sign-off the owner's acceptance of the plan (see Owner Decision at Define and Owner Decision at Plan in Principle XI). Both are recorded decisions, not gates, so the gate counts below leave them out. The tiers table shows them because the tier decides whether Define and Plan pause to ask the owner or record the acceptance without asking.
 
+**The Build gate** has two reviews. Both block, in every tier:
+- **Architect checkpoint**: after wave 2, or after a later wave that the plan names with a reason. A build with fewer waves has it after the last one. A plan cannot drop it
+- **Final review**: after the last wave, the code-reviewer reviews the whole branch, whatever files changed: security, fit with spec.md and plan.md, and code quality, including code that is more than the task needs. When the branch has a security-relevant change (`/aod.build` defines it), the security-analyst reviews in the same round, and the more severe verdict counts
+- **After a rejection**: an implementer fixes the findings, and the same reviewers review again. After three CHANGES_REQUESTED verdicts in a row, or a BLOCKED, the owner decides: fix, override with a written reason of at least 20 characters, or stop. An override counts as approved and is recorded with its reason. An autonomous run halts and never overrides
+- **Completion**: Build is complete only when all tasks are done, the checkpoint is approved or overridden, and the final review of the current code is approved or overridden
+
 **Invariants**:
 - PM review of the PRD and spec.md applies to **all tiers**
 - The Plan gate (PM + Architect + Team-Lead sign-off on plan.md and tasks.md) is the **minimum governance floor** for all tiers
 - DoD check applies to **all tiers**
-- Architect build checkpoints apply to **all tiers**
+- The Build gate (one Architect checkpoint and one final review of the branch) applies to **all tiers**
 - Document stage (human approval per step) applies to **all tiers**
 
 ### Governance Tiers
````

</details>
