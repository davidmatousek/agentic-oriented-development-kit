# Governance Gate Reference
<!-- Loaded via Read tool — do not inline into core SKILL.md -->

What the run does about reviews: how it reads a gate, what the tier changes, and how it handles a Define or Plan call that ended rejected or blocked, or with spec findings. The stage commands run the reviews and write the sign-offs. The run does not re-implement them.

`{NNN}`, `{n}`, "the check" and "the saved mode" mean what they mean in `SKILL.md`.

## Governance Gate Detection

Every verdict is read from the files. The run neither reads nor writes cached verdicts.

| Stage | How the run reads its gate |
|---|---|
| Define, Plan | The check (`SKILL.md`, "The check"), then the stage's Return Rules |
| Discover, Build, Deliver, Document | Inside the stage command; there is no sign-off for the run to read |

| Check result | Gate |
|---|---|
| `pass` | Passed: every required sign-off is `APPROVED`, `APPROVED_WITH_CONCERNS` or `BLOCKED_OVERRIDDEN`, and the file has `owner_acceptance` |
| `not_accepted` | The sign-offs passed; the owner's acceptance is missing. An acceptance is not a gate |
| `rejected` | A sign-off is `CHANGES_REQUESTED` |
| `blocked` | A sign-off is `BLOCKED` |
| any other | Not done: the stage's Return Rules say what follows |

## Governance Tier

The tier is `governance:` → `tier:` in the Governance Tiers section of `.aod/memory/constitution.md`: `light`, `standard` or `full`. A missing or unknown value means `standard`. The state holds it as `governance_tier`; the entry handlers (`entry-modes.md`) write it, read it again on every resume and print a change.

| Tier | Discover gate | Define gate | Plan gate | Build, Deliver, Document |
|---|---|---|---|---|
| **Light** | Optional | PM review; no acceptance pause | PM, Architect and Team-Lead on plan.md and tasks.md; no acceptance pause | Inside each command |
| **Standard** | On | PM review; acceptance pause | PM, Architect and Team-Lead on plan.md and tasks.md; acceptance pause | Inside each command |
| **Full** | On | PM review and the Architect on the PRD; acceptance pause | PM, Architect and Team-Lead on plan.md and tasks.md; acceptance pause | Inside each command |

- The Architect also signs an Infrastructure PRD, in every tier.
- Discover's gate is inside `aod.discover`.
- The Plan gate is the floor: no tier lowers it.
- A changed tier applies going forward. A Define whose PRD and spec.md are already approved is not reviewed again because the tier became `full`.

## A call that ended rejected or blocked

For a Define or Plan call whose end was not an error, when the check then says `rejected` or `blocked` (`SKILL.md`, Return Rules). A rejected or blocked sign-off that the run finds before any call is never acted on: the stage is called, and its command reviews the files again.

The stage command owns its review loop. Both commands leave a `CHANGES_REQUESTED` sign-off only at their three-round cap, so `rejected` means the cap. Do not call the stage again on your own.

### Record it

Once per call, however many reviewers rejected or blocked:

1. Get the attempt number:
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_get "[.gate_rejections[]? | select(.stage == \"{stage}\")] | length + 1"'
   ```
2. Append one `gate_rejections` entry. The quoted heredoc keeps apostrophes in the feedback from breaking the command:
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_append ".gate_rejections" "$(cat)"' <<'JSON'
   {"timestamp":"{now, ISO 8601}","stage":"{define|plan}","substage":null,"reviewer":"{roles}","status":"{CHANGES_REQUESTED|BLOCKED}","attempt":{attempt},"feedback":"{the command's cap or blocked message, with its open findings}"}
   JSON
   ```
   `{roles}` lists every role whose sign-off is `CHANGES_REQUESTED` or `BLOCKED` (from `pending` and the files), joined with `, `. `status` is `BLOCKED` when the check says `blocked`.
3. Write each sign-off's status and date, as the files hold them, to `stages.{stage}.governance`.
4. Log `governance_rejection` or `governance_blocked` to `error_log` (`SKILL.md`, Error Logging).

The stage stays `in_progress`, and nothing is marked completed.

### Then

| End | Autonomous (saved mode) | Interactive |
|---|---|---|
| Cap (`rejected`) | Halt | Ask (below) |
| Blocked (`blocked`) | Halt | Halt without a question: the owner already chose inside the command |

The halt messages:

```
CAP in autonomous mode — halting. {stage} did not converge after three review rounds. Fix the findings, then /aod.run --resume.
```

```
BLOCKED in autonomous mode — halting. {stage} is blocked ({role}: {blocker}). Remove the blocker, then /aod.run --resume.
```

```
You ended the review at the block ({role}: {blocker}). Nothing is approved. Remove the blocker, then /aod.run --resume.
```

### The question at a cap

Ask with AskUserQuestion: "How would you like to proceed?"

- **"Address now"**: you say what to change, and the stage is revised and reviewed again.
- **"Override with justification"**: accept the open findings. `/aod.deliver` refuses to close the feature while the override stands.
- **"Pause orchestration"**: save and exit; resume later.

**"Address now"**:

1. Take the owner's words on what to change.
2. Count the intervention:
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && s="$(aod_state_read | jq ".intervention_count = ((.intervention_count // 0 | tonumber) + 1)")" && aod_state_write "$s"'
   ```
3. Clear the cached verdicts of the stage's two files (Define: `prd` and `spec`; Plan: `plan` and `tasks`), once for each:
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_clear_governance_cache "{artifact}"'
   ```
4. Write `.aod/revision-context.md`. The commands use it only when `artifact` names this feature: `specs/{dir}/spec.md` for Define; `specs/{dir}/plan.md` for Plan, or `tasks.md` when only tasks.md holds the open sign-offs.
   ```markdown
   ---
   reviewer: {roles}
   attempt: {attempt}
   artifact: specs/{dir}/{file}
   stage: {define|plan}
   substage: null
   ---

   ## Reviewer Feedback

   {the findings, then the owner's words}
   ```
5. Call the stage: `aod.define` with `#{n} --revision`, or `aod.plan` with `#{n} --revision --orchestrated`.
6. Apply the stage's Return Rules. Another cap comes back here and overwrites the revision context. When the stage passes, delete that file if the command left it.

**"Override with justification"**:

1. Ask for the justification. Refuse one under 20 characters and ask again.
2. Count the intervention (as in "Address now", item 2).
3. Follow [Override](#override).

**"Pause orchestration"**: the rejection is already recorded. Print this and STOP:

```
Orchestration paused. State saved to .aod/run-state.json
Resume with: /aod.run --resume
```

## Spec findings

For a Plan call that ended with `SPEC FINDINGS`, or with "This changes what the feature delivers: {part}".

1. For the second form, write `.aod/revision-context.md`: `reviewer: owner`, `attempt: 1`, `artifact: specs/{dir}/spec.md`, `stage: define`, `substage: null`, and under `## Reviewer Feedback` the part of the request. For the first form, `aod.plan` wrote it already.
2. In an autonomous run (saved mode), count the earlier returns:
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_get "[.autonomous_decisions[]? | select(.decision == \"spec_finding_return\")] | length"'
   ```
   When it is not 0, halt:
   ```
   Plan found a second spec finding. Next: /aod.define #{n} --revision, then /aod.run --resume.
   ```
3. Autonomous: record the return.
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_append ".autonomous_decisions" "$(cat)"' <<'JSON'
   {"decision":"spec_finding_return","stage":"plan","reason":"{SPEC FINDINGS or the changed part, in one line}","timestamp":"{now, ISO 8601}"}
   JSON
   ```
   Interactive: log `governance_rejection` to `error_log` (`SKILL.md`, Error Logging).
4. Go back to Define:
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && s="$(aod_state_read | jq ".current_stage = \"define\" | .stages.define.status = \"in_progress\" | .stages.define.completed_at = null | .stages.plan.status = \"pending\"")" && aod_state_write "$s"'
   ```
5. Call `aod.define` with `#{n} --revision`; in an autonomous run put `--autonomous` first, unless [Who Asks](../SKILL.md#who-asks-at-define-and-plan) removes it.
6. Apply Define's Return Rules. When an autonomous call passes, record `auto-accepted` with the reason `spec finding`. The loop then goes on to Plan, which runs again in the saved mode: the plan.md that this run wrote has no acceptance, and that does not make Who Asks remove `--autonomous`.

## Override

An override must change the files: the check, `aod.define` and `aod.plan` read them, so a state-only override is rejected again at the next step.

1. In the gate's two files (Define: the PRD and spec.md; Plan: plan.md and tasks.md), edit each sign-off that has a verdict and is not approved. A `null` entry has no verdict (an old plan.md has an inline one for the Team-Lead), and a legacy `techlead_signoff` on a PRD is not a Define sign-off.
   - `status: BLOCKED_OVERRIDDEN`
   - `rounds`: unchanged
   - `notes`: `Round {rounds+1}: BLOCKED_OVERRIDDEN. User override: {justification}`. In plan.md and tasks.md, go on with `. Objection: {the reviewer's summary}`, and drop the summary's old `Round {n}: {STATUS}.` prefix, which `delivery-cost.sh` would count. `{rounds}` is 0 when the sign-off has no `rounds` field. In the justification and the objection, write `pass <n>` for `round <n>` (`passes <a> to <b>` for `rounds <a>-<b>`), and never `status` followed by a colon.

   For Define, also set `prd.status: Approved` and update the PRD's INDEX.md row (`aod.define.md` 7.4). Delete `.aod/revision-context.md` when it names this feature.
2. Invoke `aod.define` or `aod.plan` (arguments as in `SKILL.md`, Stage Calls, without `--revision`), then apply its Return Rules. Nothing is marked completed before that.
   - `aod.define` opens at the acceptance step (S7).
   - `aod.plan` opens at the acceptance (P8). It first has the Team-Lead write `agent-assignments.md` and `feasibility-check.md` again, also when the Team-Lead is the overridden role.

Outside `aod.define.md` and `aod.plan.md`, this is the only place that writes a Define or Plan sign-off.
