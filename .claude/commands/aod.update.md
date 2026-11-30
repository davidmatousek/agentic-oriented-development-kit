---
description: Apply upstream template updates to this adopter project
---

## Purpose

Run the downstream template update pipeline: fetch the latest AOD-kit template from the pinned upstream, compute a categorized diff, preview what will change, and apply the approved set of changes atomically.

**Update direction is always**: `upstream → downstream`

## When to Use

- Periodic check for upstream template improvements (new commands, skills, docs).
- After a notable upstream release — confirm whether anything safe-to-adopt has landed.
- Before running `/aod.deliver` on a large feature if you want the latest tooling.

## When NOT to Use

- During an in-flight feature branch if you're worried about merge noise — do it between features.
- On a dirty working tree with uncommitted changes you care about — commit or stash first.

## Input

```
$ARGUMENTS
```

Common flag combinations:
- (no flags) — preview, ask you, then apply on yes. Afterwards, offer any new template defaults for your model settings.
- `--dry-run` — preview only; never writes. Wins over every other flag, `--yes` included.
- `--yes` — apply without asking. New-default offers are printed, not asked.
- `--json` — machine-readable output. Without `--yes` it previews only.
- `--edge` — fetch upstream `main` HEAD instead of latest tag (not recommended for production use).
- `--force-retag` — proceed even if the pinned tag has been retagged upstream (supply-chain override; logs a warning).
- `--upstream-url=<url>` — override the recorded upstream URL (must be `https://`).

## Step 1: Verify Bootstrap State

Check that the adopter project has been bootstrapped:

```bash
test -f .aod/aod-kit-version || { echo "Missing .aod/aod-kit-version — run scripts/init.sh first." ; exit 3; }
test -f .aod/personalization.env || { echo "Missing .aod/personalization.env — run scripts/init.sh first." ; exit 3; }
```

**If either file is missing**: Display setup instructions pointing at `scripts/init.sh` and **stop execution**.

## Step 2: Run the Update Pipeline

Claude Code has no terminal for `update.sh`'s own prompt, so this command previews first, asks you, and only then applies. One rule set decides what runs. "Interactive" means a normal Claude Code session where AskUserQuestion can be answered. A headless run (`claude -p`), a run started by another command or an orchestrator, or a session where AskUserQuestion isn't available is non-interactive.

### 2a: Pick the row

Read the flags in `$ARGUMENTS`. `-n` means `--dry-run` and `-y` means `--yes`.

| Run | What to do | Writes files? | Offer question? |
|-----|------------|---------------|-----------------|
| `--dry-run` given (even with `--yes`) | Run `scripts/update.sh --dry-run [passthrough]`, show the output verbatim, stop | never | never |
| Interactive, no `--yes`, no `--json` | The interactive flow in 2b | only after your yes | yes, only after a successful apply |
| Explicit `--yes`, from you or an orchestrator (interactive or not, with or without `--json`) | Run `scripts/update.sh --yes [passthrough]` once and show the output verbatim. It prints the full preview before it applies. No confirm question | yes: `--yes` is the yes | never. Offers stay printed with the line "To adopt one later: /aod.models set …" |
| Non-interactive or `--json`, no `--yes` | Run `scripts/update.sh --dry-run [passthrough]`, show the output verbatim, stop | never | never |

`--dry-run` always wins. `[passthrough]` is every other flag in `$ARGUMENTS` (`--edge`, `--force-retag`, `--upstream-url=…`, `--json`) unchanged.

### 2b: Interactive flow

1. **Preview.** Run `scripts/update.sh --dry-run [passthrough]`, leaving out `--apply`. Show the output verbatim, including any "Model settings (aod.models.yaml)" section. Keep this output; step 5 compares against it.
2. **Nothing to do?** If the output contains `Already up to date`, stop. Any Model settings rows were already shown in step 1.
3. **Confirm.** Ask with AskUserQuestion: "Apply this update?" with options `Apply` and `Don't apply`. `Don't apply` or a dismissed question stops with nothing written. On `Apply`, run `scripts/update.sh --yes [passthrough]` and show the output verbatim.
4. **Did the apply succeed?** It succeeded only if step 3 exited 0 **and** its output contains `[done ] Update complete`.
   - A non-zero exit: report it using Step 3's exit-code table and stop. Don't ask about offers: the template reference didn't advance, so adopting an offer would write a value the installed template doesn't ship yet.
   - Exit 0 with `[done ] Dry-run complete; no files written.` (for example, `CI` is set in this shell): say nothing was applied, suggest re-running with `--apply`, and stop. No offer question.
   - Exit 0 with `Already up to date`: stop. No offer question.
5. **Find the offers.** Read them from **step 3's** output, not step 1's. An offer is a line matching:

   ```
   ^\s*new default: (\S+) (\S+) (\S+) → (\S+)
   ```

   The groups are agent, key, old value and new value, for example `new default: architect effort high → max (you're on the old default)`. If a step 3 offer line differs from step 1's (a different new value, or an offer only one of them has), say "The template changed between the preview and the apply; these offers come from the update that was applied." No offer lines: you're done.
6. **Ask once.** One single-select AskUserQuestion. List the offers in the question text so "all" is an informed choice:

   "The template now recommends new values for N settings: architect effort high → max; tester model sonnet → opus. Adopt all, none, or pick?"

   Options: `Adopt all` | `None` | `Pick`. With a single offer, leave out `Pick` (`Adopt all` and `None` cover it).
7. **Pick.** Only on `Pick`, ask a follow-up AskUserQuestion with `multiSelect: true` and one option per offer, labelled `<agent> <key> <old> → <new>`. AskUserQuestion needs 2 to 4 options per question, so with more than 4 offers spread them evenly over several questions in the same call (5 → 3 + 2, 9 → 3 + 3 + 3), and make another call only if one call can't hold them. This is still the same decision, not a second ask.
8. **Apply the chosen offers.** For each accepted offer, run one:

   ```bash
   bash .aod/scripts/bash/models-sync.sh --set <agent> <key> <new> 2>&1
   ```

   Show each output verbatim. A failed `--set` is reported with its own text, and the others still run. If any `✓` line printed, end with "Commit aod.models.yaml and the agent files when ready." `None`, a dismissed question or an empty pick writes nothing; then print:

   ```
   To adopt one later: /aod.models set <agent> <key> <value> (after this update, this notice won't appear again).
   ```

`scripts/update.sh` never writes `aod.models.yaml` in any mode. Only offers you accept in step 6 or 7 become `--set` calls.

### Reading the Model settings section

Show the section verbatim; each row explains itself. Two of its footer lines matter for the flow:

- "To keep an agent file's value instead of aod.models.yaml's, answer no and run /aod.models first." appears in the preview when an agent file was edited directly. Answering `Don't apply` in step 3 and running `/aod.models` lets you keep that value.
- "This update applied aod.models.yaml's value. To go back to the agent file's value: /aod.models set <agent> <key> <value>." appears after an apply that overrode a direct agent edit.

## Step 3: Interpret Exit Codes

The pipeline uses a stable exit-code contract (see `specs/129-downstream-template-update/contracts/cli-contract.md`):

| Code | Meaning | What to Report |
|------|---------|----------------|
| 0    | Success (or dry-run completed) | "Update complete" |
| 1    | Generic failure | Display stderr; suggest inspecting `.aod/update-tmp/` |
| 2    | Lock contention (another /aod.update is running) | "Another update in progress — wait or inspect holder PID" |
| 3    | Missing prerequisites | Point at `scripts/init.sh` bootstrap |
| 4    | Cross-filesystem staging | Suggest unsetting `AOD_UPDATE_TMP_DIR` |
| 5    | Manifest coverage violation | Upstream bug — escalate to upstream maintainers |
| 6    | Guard-list violation | Likely malicious manifest; review diff carefully |
| 7    | Retag detected without --force-retag | Review upstream tag history; re-run with --force-retag if intentional |
| 8    | Residual placeholder | Upstream introduced new `{{KEY}}`; escalate or edit personalization.env |
| 9    | Network failure | Suggest retry with network check |
| 10   | User declined preview | "Update cancelled; no changes applied." |

## Step 4: Show Final State (success only)

On exit code 0, show the updated version pin so the user can confirm:

```bash
cat .aod/aod-kit-version
```

## Step 5: Completion Report

Display a brief summary:

```
UPDATE COMPLETE

Direction: upstream → downstream
Mode:      <apply | dry-run>
Outcome:   <success | already up to date | declined | failed>
```

## Error Handling

| Scenario | Action |
|----------|--------|
| Missing `.aod/aod-kit-version` | Display bootstrap instructions, stop |
| Lock contention (exit 2) | Show holder PID from stderr, suggest retry |
| Cross-filesystem (exit 4) | Suggest `unset AOD_UPDATE_TMP_DIR` |
| Retag mismatch (exit 7) | Explain the supply-chain tripwire, offer `--force-retag` |
| Residual placeholder (exit 8) | Preserve staging for forensics; show `.aod/update-tmp/<uuid>/` |
| Network failure (exit 9) | Suggest checking connectivity and retrying |
| User declined (exit 10) | "Update cancelled; no changes applied." |

## References

- Full CLI contract: `specs/129-downstream-template-update/contracts/cli-contract.md`
- Manifest schema: `specs/129-downstream-template-update/contracts/manifest-schema.md`
- Version pin schema: `specs/129-downstream-template-update/contracts/version-schema.md`
- Adopter walkthrough: `docs/guides/DOWNSTREAM_UPDATE.md` (Wave 6)
