# Error Recovery Reference
<!-- Loaded via Read tool — do not inline into core SKILL.md -->

This reference contains error and completion handlers for the AOD lifecycle orchestrator: corrupted state file handling, lifecycle complete detection, lifecycle complete summary/archival, and the Build and Deliver stage halts.

## Corrupted State File Handling

A state file is corrupted when it is 0 bytes, does not parse as JSON, misses a required field or has an unknown schema version. This handler is reached when `aod_state_validate` returns non-zero or `aod_state_normalize` exits 2 (an empty or unparsable file), on any entry that loads the state to run. The dry run and the status display only read, and archive and delete nothing.

**Algorithm**:

1. **Archive the corrupt file** first. No state file is deleted or overwritten before this copy exists. If the copy fails, show the error and STOP.
   ```
   bash -c 'a=".aod/run-state.json.corrupt.$(date +%Y%m%d%H%M%S)" && cp .aod/run-state.json "$a" && echo "$a"'
   ```

2. **Display corruption details**:

   ```
   ERROR: Corrupted state file detected
   ======================================
   File: .aod/run-state.json
   Archive: .aod/run-state.json.corrupt.{timestamp}

   Validation errors:
     {error details from aod_state_validate stderr}

   The corrupted file has been archived for inspection.
   ```

3. **Offer recovery options**: Use AskUserQuestion. This question is asked in every mode, `--autonomous` included: a corrupt file holds no saved mode to read, and both choices remove the old state, so the run never picks one itself.
   - Question: "State file is corrupted. How would you like to recover?"
   - Options:
     - "Start fresh from artifacts" — Build a new state from the feature's files and issue (step 4).
     - "Start completely fresh" — Delete the corrupt state file (step 5).

4. **Handle "Start fresh from artifacts"**:
   1. On a `/aod.run #NNN` entry, the feature ID is that number: first find its branch as Issue Entry step 5 does. Otherwise determine it from the current branch name (extract NNN from the `NNN-feature-name` pattern). If the branch doesn't match the pattern, ask the user for the feature number.
   2. If the issue's label is `stage:done`, the feature is finished. Print `#{n} is already done, so no state was rebuilt. To start another feature, delete .aod/run-state.json (a copy is at {archive}).` and STOP, writing nothing.
   3. Read the governance tier from `.aod/memory/constitution.md` (`governance:` → `tier:`, default `standard`).
   4. Find the position with the whole position step of `references/entry-modes.md`, including its **Found at entry** note for Define and for Plan: the stage checks decide Define and Plan, and a file on disk alone marks neither done. When a check exits 2, print its result and stderr and STOP, writing nothing (there is no readable state to log to).
   5. Run [Artifact Discovery](entry-modes.md#artifact-discovery) with that feature ID.
   6. Build the new state as Issue Entry in `references/entry-modes.md` builds one: `current_stage` is the position, the stages before it are `completed` with their artifacts, `autonomous_mode` comes from the `Autonomous:` flag, and Plan has `"substages": null`.
   7. Write it with `aod_state_write`, which replaces the corrupt file atomically, so nothing is deleted first.
   8. Record the acceptance of Define and of Plan, for each that passed its check (`SKILL.md`, "Recording an Acceptance").
   9. Display: `"Recovery complete. New state created from {N} artifacts found on disk."`
   10. Go on with `SKILL.md` Step 2 (the mode) and the loop.

5. **Handle "Start completely fresh"**:
   1. Delete the state file, only while the copy from step 1 is identical to it (`{archive}` is the name step 1 printed). If this fails, STOP and delete nothing.
      ```
      bash -c 'cmp -s .aod/run-state.json "{archive}" && rm .aod/run-state.json'
      ```
   2. Display: `"Run /aod.run 'idea' or /aod.run #NNN to begin a new orchestration."`
   3. STOP

## Lifecycle Already Complete Detection

Guard clause that prevents restarting an already-completed lifecycle. The entry handlers check it before their other checks: Resume Entry, and Issue Entry on a `stage:done` label. (The loop's own check, `SKILL.md` Step 3 item 2, goes to [Lifecycle Complete](#lifecycle-complete).)

**Algorithm**:

1. **Read stage statuses**: Check the `status` field for all 6 stages (`discover`, `define`, `plan`, `build`, `deliver`, `document`) in the state file. A `stage:done` label needs no statuses.

2. **Check if all completed**: If they are, display the text below, then STOP immediately. Do NOT proceed to the Core Loop, restart any stages, or invoke any skills.

   ```
   AOD ORCHESTRATOR — Lifecycle Already Complete
   ===============================================
   Feature: {feature_name} (#{github_issue})
   Branch: {branch}

   All 6 lifecycle stages have already been completed.

   Stage Map:
     [x] Discover  [x] Define  [x] Plan  [x] Build  [x] Deliver  [x] Document

   To start a new feature from its issue:
     /aod.run #NNN

   To start from a new idea, first move this finished run's state out of the way:
     mv .aod/run-state.json specs/{branch}/run-state.json
     /aod.run "your new idea"

   To view the delivery summary:
     /aod.run --status #{github_issue}
   ```

   With no state file for this issue (a `stage:done` label), take the feature name from the issue title, and leave out the Branch line and the `mv` line.

3. **If not all completed**: Continue with the normal flow (resume validation, core loop, etc.).

## Lifecycle Complete

When all 6 stages show `status: "completed"` (the loop's check, and after Document completes), display the lifecycle completion summary and archive the state file.

**Algorithm**:

1. **Get the figures**. Print them as given; count and calculate nothing yourself.
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_lifecycle_summary'
   ```
   It prints one `key=value` per line, named as the placeholders below. The two gates are Define and Plan; an acceptance is never a gate. On a non-zero exit, show its message and STOP.

2. **Read the names and artifacts**:
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_get_multi ".feature_name" ".github_issue" ".branch" && aod_state_read | jq -r ".stages[].artifacts[]?"'
   ```
   The first line is `{feature_name}|{github_issue}|{branch}`; each further line is one artifact.

3. **Display completion summary**:

```
AOD ORCHESTRATOR — Lifecycle Complete
=====================================
Feature: {feature_name} (#{github_issue})
Branch: {branch}
Duration: {sessions} session(s), {duration_hours} hour(s)
Stages: {stages_completed}/6 complete
Governance Gates: {gates_passed}/{gates_total} passed
Rejections: {rejections} total ({interventions} manual interventions)

Acceptances (not sign-offs):
  Define: {define_acceptance}
  Plan:   {plan_acceptance}

Stage Map:
  [x] Discover  [x] Define  [x] Plan  [x] Build  [x] Deliver  [x] Document

Artifacts:
  - {artifact_path_1}
  - {artifact_path_2}
  - ...
```

When `duration_hours` is `unknown`, print `unknown duration` in place of the hours. When `gates_overridden` is not 0, add `, {gates_overridden} overridden` to the gates line.

<!-- pr_per_cycle:single -->
#### Lifecycle Complete artifacts (single mode)

In single mode Lifecycle Complete is reached only after `pr-closeout.sh outcome` reports `completed`. The Document artifacts include `PR {pr_url}` and `merge {merge_commit}`; list both under Artifacts. An `awaiting_merge` or `failed` outcome never reaches this section. See [`docs/guides/PR_PER_CYCLE.md`](../../../../docs/guides/PR_PER_CYCLE.md).
<!-- /pr_per_cycle:single -->

4. **Archive state file**: Copy the state file to the specs directory for permanent record:
   ```
   bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_archive "specs/{branch}/run-state.json"'
   ```
   Where `{branch}` is `branch` from state, which names the specs directory.

5. **Do NOT delete the active state file**: Keep `.aod/run-state.json` in place so `--status` can still read it and the lifecycle-already-complete detection works on subsequent invocations.

6. **Exit**: The orchestrator's work is complete (6/6 stages). The user can review the archived state.

## Stage halts

The checks that `SKILL.md` runs when `aod.build` or `aod.deliver` returns, before the stage is marked completed.

### After Build completes

1. Read tasks.md from `specs/{NNN}-*/tasks.md`
2. Count total tasks (lines matching `- [ ]` or `- [X]`)
3. Count completed tasks (lines matching `- [X]`)
4. Determine the last completed wave by reading `agent-assignments.md` and cross-referencing completed tasks
5. **If completed < total (session break protocol)**:
   - Parse the `AOD_BUILD_RESULT` comment from build output
   - Log in error_log with type `"build_incomplete"` and message including wave progress
   - Update `build_progress` in state:
     ```
     bash -c 'source .aod/scripts/bash/run-state.sh && s="$(aod_state_read | jq ".build_progress.total_waves = {total} | .build_progress.completed_waves = {N}")" && aod_state_write "$s" && aod_state_append ".build_progress.session_breaks" '"'"'{"session":{session_count},"waves_completed":"{range}","timestamp":"{now}"}'"'"''
     ```
   - Log the session break decision to `autonomous_decisions`:
     ```
     bash -c 'source .aod/scripts/bash/run-state.sh && aod_state_append ".autonomous_decisions" '"'"'{"decision":"session_break","reason":"Build incomplete: {completed}/{total} tasks after wave {N}","timestamp":"{now}"}'"'"''
     ```
   - Display the session break message:
     ```
     AOD ORCHESTRATOR — Session Break
     ==================================
     Feature: {feature_name} (#{github_issue})
     Build: Wave {N}/{total_waves} complete ({completed_tasks}/{total_tasks} tasks)

     Build stopped before all tasks completed: {cause from the AOD_BUILD_RESULT reason, or "unknown"}.
     Resolve the cause shown above, then run `/aod.run --resume`.
     ```
   - **STOP** — Do NOT continue to Deliver. Exit the Core Loop.
6. **If completed == total, but the last `AOD_BUILD_RESULT` of this run does not say `COMPLETE`** (or there is none): Build did not finish. Add an entry of type `build_stopped` with the reason to `error_log`. Leave Build `in_progress`. Show:
   ```
   AOD ORCHESTRATOR — Build stopped
   ================================
   Feature: {feature_name} (#{github_issue})
   All {total} tasks are done, but Build did not finish: {reason in words}.
   {for a review or the design check: Details: specs/{dir}/build-review.md}
   {Next step}, then /aod.run --resume.
   ```

   | Reason | In words | Next step |
   |---|---|---|
   | `checkpoint_rejected`, `final_review_rejected` | the {checkpoint \| final review} rejected it three times | Run /aod.build to decide |
   | `checkpoint_blocked`, `final_review_blocked` | the {checkpoint \| final review} blocked it | Run /aod.build to decide |
   | `design_check_stopped` | you stopped at the design check | Run /aod.build |
   | `plan_changed`, `plan_not_approved` | {the PRD or spec changed after the plan was approved \| the plan is not approved} | Run /aod.plan #{github_issue} |
   | none, or any other | {the reason as it is \| unknown, no result was reported} | Run /aod.build |

   **STOP** — Do NOT continue to Deliver. Exit the Core Loop.
7. **If completed == total and it says `COMPLETE`**: Mark Build as completed, continue to Deliver
8. Record artifacts: Add `"tasks.md (all tasks completed)"` to `stages.build.artifacts`
9. Write updated state atomically


### After Deliver completes

1. The deliver stage produces a delivery summary
2. **Check for halt record** — before marking Deliver as completed, inspect `.aod/state/deliver-{NNN}.halt.json` (where `NNN` is the zero-padded `feature_id` from state). The `/aod.deliver` skill writes this file when it halts for review per the three-channel halt protocol.

   **Exit-code taxonomy**:

   | Code | Meaning | `/aod.run` policy |
   |------|---------|-------------------|
   | 0 | Success | Proceed to Document stage |
   | 10 | Halted for review (E2E fail, AC-coverage fail, or abandoned heal) | Halt lifecycle; emit halt record to operator; do NOT advance to Document |
   | 11 | Lockfile conflict (concurrent `/aod.deliver` live) | Halt lifecycle; log holding PID from lockfile; operator resolves |
   | 12 | Abandoned heal sentinel (crash-recovery) | Halt lifecycle; emit manual-cleanup prompt; do NOT auto-retry |
   | 1-9 | Pre-existing delivery errors | Handle per existing stage_error logic (log, surface to operator) |

   **Inspection algorithm**:

   1. Derive the halt-record path: `halt_record_path = ".aod/state/deliver-{NNN}.halt.json"`
   2. Check existence via Bash: `test -f "$halt_record_path" && echo EXISTS`
   3. If the file does NOT exist: assume Deliver succeeded; proceed to step 3 below (record artifacts, continue to Document).
   4. If the file exists, parse it via `jq`:

      ```bash
      jq -r '[.reason, .recovery_status, (.heal_pr_url // "null"), (.heal_pr_number // "null"), (.failing_scenarios | tostring), .timestamp] | @tsv' "$halt_record_path"
      ```

   5. Extract fields: `reason`, `recovery_status`, `heal_pr_url`, `heal_pr_number`, `failing_scenarios`, `timestamp`.

   6. **Emit human-readable halt summary to the operator** (surfaced in stdout via the skill's output):

      ```
      =====================================================
      LIFECYCLE HALT — Deliver stage halted for review
      =====================================================
      Feature: {feature_id} — {feature_name}
      Reason: {reason}
      Recovery Status: {recovery_status}
      Heal-PR: {heal_pr_url} (#{heal_pr_number})
      Failing Scenarios:
        - {scenario_1}
        - {scenario_2}
        ...
      Halted At: {timestamp}
      =====================================================

      Next steps:
      - Review the heal-PR for failure context and attempted fixes
      - Fix the underlying failure, then merge the heal-PR in GitHub after review (hook-enforced: `.claude/hooks/heal-merge-guard.sh`)
      - Re-run /aod.run --resume to retry Deliver after the fix is merged
      ```

   7. **Mark Deliver as halted** in state:

      ```
      bash -c 'source .aod/scripts/bash/run-state.sh && h="$(jq -c . ".aod/state/deliver-{NNN}.halt.json")" && s="$(aod_state_read | jq --argjson h "$h" ".stages.deliver.status = \"failed\" | .stages.deliver.halt_record = (\$h | {reason, recovery_status, heal_pr_url, heal_pr_number, failing_scenarios, timestamp})")" && aod_state_write "$s"'
      ```

   8. **Append to error_log** (per Error Logging contract) with `type: "stage_error"` and a summary message.

   9. **Autonomous mode policy**: If `autonomous_mode == true`, the halt is non-recoverable within the current run — the lifecycle stops here. Do NOT advance to Document. The operator resolves via manual heal-PR review, then re-runs `/aod.run --resume` to re-invoke the Deliver stage. Emit an additional line:

      ```
      Autonomous mode: lifecycle halted. Manual intervention required before --resume.
      ```

   10. **Interactive mode policy**: If `autonomous_mode == false`, display the halt summary and prompt:

       ```
       Deliver stage halted for review. Options:
         [Pause / Abort]
       ```

       - **Pause**: Save state, exit cleanly. Operator resumes after fix via `/aod.run --resume`.
       - **Abort**: Save state with `aborted` status, exit.

   11. **Exit the Core Loop** — do NOT advance to Document. The halt is terminal for the current session.

3. Record artifacts: Add `"delivery complete"` to `stages.deliver.artifacts` (only when no halt record is present)
4. Write updated state atomically
