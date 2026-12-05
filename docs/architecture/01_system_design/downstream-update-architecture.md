# Downstream Update Architecture

**Owner**: Architect
**Last Updated**: 2026-11-30
**Feature**: 129 — Downstream Template Update Mechanism with File-Ownership Manifest (extended by Feature 208 — personalize phase and model settings; Feature 225 — retired-path removals and case renames)

---

## Overview

Adopters of the AOD methodology pull upstream template improvements via `/aod.update` (or `make update`). The flow fetches the latest template, computes a categorized diff, previews what will change, and applies the approved set of changes atomically.

---

## System Diagram

```mermaid
graph TB
    subgraph UPSTREAM["Upstream (Public Template)"]
        direction TB
        MANIFEST[".aod/template-manifest.txt<br/>Line-delimited ownership map"]
        FILES["Template files<br/>with {{PLACEHOLDERS}}"]
        TAG["Git tag vX.Y.Z<br/>+ commit SHA"]
    end

    subgraph ADOPTER["Adopter Project"]
        direction TB
        VP[".aod/aod-kit-version<br/>version= sha= updated_at=<br/>upstream_url= manifest_sha256="]
        PE[".aod/personalization.env<br/>12 canonical placeholders"]
        GUARDED["docs/product/**<br/>docs/architecture/**<br/>brands/** .aod/memory/**<br/>specs/** roadmap.md<br/>okrs.md CHANGELOG.md"]
        OWNED[".claude/agents skills commands rules<br/>docs/standards/ core_principles/<br/>scripts/ stacks/"]
    end

    subgraph UPDATE["/aod.update flow (scripts/update.sh)"]
        direction TB
        LOCK["Acquire .aod/update.lock<br/>(PID+nonce+timestamp PRIMARY on macOS;<br/>flock opportunistic on Linux)"]
        STAGE[".aod/update-tmp/&lt;uuid&gt;/<br/>upstream/ + staged/"]
        PREVIEW["Grouped preview by category;<br/>show winning manifest entry"]
        APPLY["Atomic mv staged -> target;<br/>version file mv last"]
    end

    TAG -- "git clone --depth=1 HTTPS" --> STAGE
    MANIFEST -- "fetched fresh + SHA-256 hashed" --> STAGE
    PE -- "personalized re-substitution" --> STAGE
    STAGE --> PREVIEW
    PREVIEW -- "confirm or --yes" --> APPLY
    APPLY --> OWNED
    APPLY -- "NEVER touches" --> GUARDED
    APPLY -- "atomic mv last" --> VP

    style UPSTREAM fill:#16213e,stroke:#0f3460,color:#fff
    style ADOPTER fill:#0f3460,stroke:#533483,color:#fff
    style UPDATE fill:#1a1a2e,stroke:#e94560,color:#fff
    style GUARDED fill:#e94560,stroke:#e94560,color:#fff
    style APPLY fill:#533483,stroke:#533483,color:#fff
```

---

## Pull Flow: Upstream → Adopter

Triggered by `make update` or `/aod.update`. Nine sub-phases matching the FR-005 atomicity sequence, plus the Feature 208 personalize phase (2b) between fetch and plan, and the Feature 225 removal plan (4b) and removal apply (8b):

```mermaid
sequenceDiagram
    participant Adopter as Adopter Project
    participant Script as scripts/update.sh
    participant Libs as .aod/scripts/bash/template-*.sh
    participant Upstream as Upstream (HTTPS)

    Adopter->>Script: make update
    Script->>Script: 1. Preflight (parse args, acquire lock)
    Script->>Libs: template-git.sh aod_template_fs_device
    Libs-->>Script: Same-filesystem check (stat -f %d / -c %d)
    Script->>Upstream: 2. Fetch (git clone --depth=1 into temp)
    Upstream-->>Script: .aod/update-tmp/<uuid>/upstream/
    Script->>Script: 2b. Personalize fetched copy (F208: placeholder pre-fill + installed models-sync.sh)
    Script->>Libs: 3. Load manifest + SHA-256 hash
    Libs-->>Script: Flag user→owned transitions
    Script->>Libs: 4. Plan operations (precedence resolution)
    Libs-->>Script: List: (path, category, winning_entry, action)
    Script->>Libs: 4b. Plan removals (F225: template-retired.sh, fetched retired-paths.txt)
    Libs-->>Script: UPDATE_REMOVALS (remove / case-normalize / review / warn / skip)
    Script->>Libs: 5. Validate (guard list, symlinks, path traversal)
    Libs-->>Script: Pass/halt
    Script->>Libs: 6. Stage (substitute placeholders for personalized)
    Libs-->>Script: .aod/update-tmp/<uuid>/staged/
    Script->>Adopter: 7. Preview (grouped by category)
    Adopter->>Script: Confirm (or --yes)
    Script->>Adopter: 8. Apply (atomic mv per file)
    Script->>Adopter: 8b. Removals → case renames → prune (F225); version file last
    Script->>Script: 9. Cleanup (remove staging on success; preserve on failure)
    Script-->>Adopter: Exit 0 / 1-8 on failure
```

---

## Personalize Phase (Feature 208)

`aod_update_personalize_upstream` runs once in `aod_update_main`, after `aod_update_fetch` and before `aod_update_plan`. It edits only files under the fetched copy (`$UPDATE_UPSTREAM_DIR`, inside the run dir), creates and deletes nothing, and runs in dry-run too, so the adopter tree is never touched before confirm. SHA, tag, manifest-hash and retag checks have already run on the pristine fetch; validate's no-symlink scan still runs after.

1. **Placeholder pre-fill** (`_aod_update_prefill_placeholders`): when `.aod/personalization.env` exists, fetched tracked files that contain `{{` and resolve to `personalized` are substituted early, so an adopter whose files are already substituted compares equal and sees "Already up to date". Symlinked files, and files whose `<file>.tmp` side path already exists, are skipped (left to the stage-time path and to validate's diagnostics). A category-lookup failure is skipped silently, so plan stays the single reporter of coverage violations.
2. **Model settings** (`_aod_update_models_hook`): runs only when the adopter's **installed** `.aod/scripts/bash/models-sync.sh` is a regular, non-symlink file; the fetched copy is never executed. Three subprocess runs, each rc captured without tripping `set -e`:

| Run | Invocation (abridged) | Purpose |
|-----|-----------------------|---------|
| 1 | `--check --root <adopter> --config <adopter aod.models.yaml> --also <fetched agents>` | pending / differs / unlisted / notfound / invalid / override / custom events |
| 2 | `sync --root <fetched> --config <adopter aod.models.yaml> --skip-invalid --also <adopter agents>` | Apply the person's settings to the fetched agents (the only write); `changed` events become "yours (template: X)" rows |
| 3 | `--offers <adopter template ref> <fetched template ref>` | New template defaults, offered only for keys the person hasn't changed; skipped on a first update (no adopter template ref) |

Return codes map to `[models] info …` events (`config-missing`, `config-refused`, `check-refused`, `agent-refused`, `models-error <rc>`); none abort `update.sh`, and exit codes are unchanged. Events are deduplicated in first-seen order into `UPDATE_MODELS_EVENTS`. If the sync pass failed, events that claim an apply or a keep are dropped.

**Preview and JSON.** An agent file that differs only in frontmatter `model:`/`effort:` (path-gated to `.claude/agents/[a-z0-9]*.md`, frontmatter-scoped strip) is listed in a "Model settings" section instead of the owned-changes list; its operation stays `copy`, and the category count is annotated (`Modified 3 (1 in Model settings)`). Every differing key gets a row; a key no event explains gets a `reset` row. "Already up to date" gains `(N custom settings)` and still prints any section-triggering row. JSON adds one `models: <kind> …` string per routed event to `warnings[]`; `schema_version` stays `1.0`. Routing, footers and row texts are frozen in [specs/208-model-effort-config/contracts/update-preview.md](../../../specs/208-model-effort-config/contracts/update-preview.md).

**`/aod.update` (Step 2).** Interactive: dry-run preview → confirm → `--yes` → one offer question (Adopt all / None / Pick) parsed from the apply run's output, each accepted offer one `models-sync.sh --set`. An explicit `--yes` applies once with no confirm and no offer question. Non-interactive or `--json` without `--yes` previews and stops. `--dry-run` always wins.

---

## Removals Phase (Feature 225)

The kit ships `.aod/retired-paths.txt`: one entry per retired file, with the file's category at retirement and the SHA-256 of every version the kit shipped. `update.sh` reads it **only from the fetched upstream copy** and decides each retired path that is present on disk. Decision record: [ADR-016](../02_ADRs/ADR-016-fingerprint-gated-template-retirement.md). Format contract: [retired-paths-format.md](../../../specs/225-propagate-upstream-deletions/contracts/retired-paths-format.md).

### Plan (`aod_update_plan_removals`, right after `aod_update_plan`)

1. **Disabled cases**: no fetched list → nothing, silently. Library missing or `AOD_RETIRED_API` ≠ `1` → removals disabled with one warning (stderr and JSON `warnings[]`); the rest of the update runs as before.
2. **Header gate**: line 1 `# aod-retired-paths: 1` continues. A larger all-digit `N` → removals skipped for this run with one warning, update continues (exit 0). Missing or malformed → halt, exit 1 (`bad-header`). Classified with `case`, never an integer test.
3. **Parse**: the whole file is validated before any decision. The first bad line halts with exit 1, before anything is staged.
4. **Decide**: the FR-004 table, first matching row wins:

| Row | Condition | Outcome |
|-----|-----------|---------|
| 1 | Not present (`-e`/`-L` **and** the exact leaf in the parent listing) | no record |
| 2 | Path is live upstream | skip `live-upstream` |
| 3 | Folded path matches `USER_OWNED_GUARD`, `RETIRED_INTERNAL_DENY` or has a `.git` segment | warn `guarded` |
| 4 | Not a regular file, or an ancestor below the root is a symlink | review `not-a-file` |
| 5 | Case alias of a live path (`-ef`, fold-equal) | `case-normalize`, or review `case-ambiguous` / `case-dir` (ancestor differs, every FS) / `user` / `ignore` (live counterpart's category) / `not-writable` |
| 6 | More protective of recorded and fetched category is not `owned` | review with that category |
| 7 | Hash failed | review `unreadable` |
| 8 | Bytes match a fingerprint | `remove` (or review `not-writable`) |
| 9 | Otherwise | review `modified` |

5. **FR-009 flip check**: a present retired file whose folded path became a live directory (or the reverse) halts with exit 1 before validate and stage, naming the manual step.

Records live in a parallel `UPDATE_REMOVALS` array; `UPDATE_OPERATIONS`, validate, stage and the guard exit 6 are untouched. `_aod_update_count_writes` counts `remove` and `case-normalize`, so a removals-only update is not "Already up to date". The Removals preview section prints before the Model settings section, and also on the `writes=0` path when review, warn or skip records exist.

### Apply (inside `aod_update_apply`, after the copy loop, before the pin)

`aod_update_apply` is return-based (no `exit` inside), so JSON mode, where `set -e` is off, still renders a failure envelope with per-record status. Every destructive call is preceded by path assertions (non-empty, relative, no `..`, under `$UPDATE_ADOPTER_ROOT`).

```mermaid
flowchart TD
  R[remove record] --> RC[re-check row 4 + parent writable]
  RC -->|fails| CSP[changed-since-plan]
  RC --> P[mv → run/pending/&lt;path&gt;]
  P --> T{regular file, not symlink?}
  T -->|no| K[mv → run/kept/&lt;path&gt;<br/>kept-in-quarantine]
  T -->|yes| H{re-hash matches?}
  H -->|yes| RM[mv → run/removed/&lt;path&gt;<br/>removed]
  H -->|no| L[ln pending path back<br/>require path -ef pending]
  L -->|ok| CSP2[rm pending link<br/>changed-since-plan]
  L -->|ln fails or -ef fails| K
```

- **`removed/` holds only fingerprint-verified kit bytes**, by construction. A signal or crash between the move and the hash leaves bytes in `pending/`, never in `removed/`.
- **Case normalize** (`_aod_update_apply_case_normalize`): re-read the on-disk leaf, re-confirm `-ef` and the byte-equal parent, then `mv -n` to `.aod-case.<hex>` in the same directory, then `ln -n` the temp name onto the live leaf with `-ef` and type post-checks (atomic EEXIST), falling back to `mv -n` only where hard links are unavailable. Status `renamed` or `no-op`. A failure restores via `ln` + `-ef`, or leaves the temp name and reports it.
- **Prune** (`_aod_update_apply_prune`): for each `removed` record, deepest first, `rmdir` upward; stop at the repo root, a symlinked directory, a directory that is a folded prefix of a live upstream path, or the first `rmdir` failure. Never `rm -r`.
- **Index hint**: after the pin, for `renamed`/`no-op` records tracked in git, prints the two `git mv` lines (read-only `git ls-files -z`; the index is never written). In JSON mode it goes to fd 9.

### Failure, signals and staging GC

- **Signals**: `INT`/`TERM`/`HUP`/`PIPE` traps exit 130/143/129/141; cleanup runs only from the `EXIT` trap. A signal now preserves the run dir like any other failure (previously the combined trap deleted it and the script resumed). Ctrl-C at the confirm prompt therefore also leaves a staging dir, which GC reaps later.
- **fd 9**: `aod_update_main` runs `exec 9>&2` first. Restore hints, kept-path notes and the `.aod-case` temp-path note write to fd 9, so they reach the terminal through JSON apply's `>/dev/null 2>&1`.
- **Cleanup**: the run dir is deleted only on exit 0 or 10 **and** when both `kept/` and `pending/` are empty. On any failure exit with files in `removed/`: `cp -Rpn '<run>/removed/.' '<root>/'` hint. Files in `pending/`: one header with the `cp -Rpn '<run>/pending/.' '<root>/'` command, then one line per affected path. Files in `kept/`: one line per kept path.
- **GC** (`aod_update_gc_staging`): never reaps a dir whose `kept/` or `pending/` holds an entry, at any age, and never picks such a dir as the forensics keeper (later runs print a reminder). A dir whose `removed/` holds a file is spared within the 7-day TTL. Emptiness tests use `[ -n "$(find … | head -n 1)" ]`, which is safe under `pipefail`.

### JSON

`schema_version` is `1.1` (set by `update.sh` as a plain, unexported variable; the library default stays `1.0`). The envelope adds `removals[]` elements `{path, category, outcome, reason, status}`; `summary.counts_by_category.<cat>.removed` counts `remove` records. Disabled or skipped removals give `removals: []` plus one `warnings[]` string. No new `operations[].action` values and no new exit codes. Delta frozen in [update-output-delta.md](../../../specs/225-propagate-upstream-deletions/contracts/update-output-delta.md).

**Optional `enforcement` field (feature 209, FR-035).** When the adopter's installed, non-symlink `.aod/scripts/bash/enforcement-check.sh` exists, `aod_update_render_json` runs it with `--json` (`CLAUDE_PROJECT_DIR` set to the adopter root) and embeds the one-line object it prints as a top-level `enforcement` key, after `errors`: `{"version":{"status":"ok|old|unknown","value":"…"},"trust":"yes|no|unknown","settings":{"status":"ok|missing|unknown","items":[…]}}` (shape per [hook-io.md §5](../../../specs/209-native-enforcement/contracts/hook-io.md)). The key is absent when the script is not installed or prints anything other than a single JSON object. The change is additive, so `schema_version` stays `1.1` (the #208 precedent). The human-mode `--notice` text is printed after the D2 models line on apply and on the "Already up to date" no-op path, and never in JSON mode, where stdout carries the envelope alone. The notice first appears on the update after the one that installs the script (adopters run their installed `update.sh`). Contract test: `tests/integration/json-schema-v1.bats`.

### Upgrade path

The first `/aod.update` that carries #225 runs the adopter's **installed** (old) `update.sh`, which copies the new updater, library and list but removes nothing (the `owned|.aod/retired-paths.txt` manifest line keeps the old updater from exiting 5). The second run applies removals. The release notes lead with "run `/aod.update` twice" (FR-031). The old-updater compatibility suite pins `1acb6bf`'s `scripts/` and libraries via `git archive`.

---

## Manifest Model

### Format

**Line-delimited plain text** — NOT YAML. Rationale: bash 3.2 compatibility (no associative arrays, no `yq` dependency).

```
# .aod/template-manifest.txt
# Precedence (highest wins): ignore > (hardcoded user-owned guard list)
#                          > user > scaffold > merge > personalized > owned
# Policy: no-code-from-upstream — user-owned paths never receive content.

owned|.claude/agents/**
owned|.claude/skills/**
personalized|.claude/rules/scope.md
personalized|CLAUDE.md
user|docs/product/**
user|.aod/memory/**
scaffold|docs/devops/01_Local/**
ignore|tests/**
```

### Categories

| Category | Semantics | P0 Runtime Behavior |
|---|---|---|
| `owned` | Overwritten on update (upstream verbatim) | Full overwrite |
| `personalized` | Overwritten with placeholders re-applied | Overwrite + re-substitute |
| `user` | Never touched, hidden from preview | Skip silently |
| `scaffold` | Template provides a starter; the adopter owns it once present | Copy when missing; never overwrite (a dangling symlink counts as present) |
| `merge` | Previewed with warning; 3-way merge deferred to P1/129b | Warn-and-skip |
| `ignore` | Excluded from coverage check; not touched | Skip silently |

### Precedence

Explicit (not last-match-wins). Resolved by `template-manifest.sh::resolve_category`:

```
ignore > (hardcoded user-owned guard list, FR-007) > user > scaffold > merge > personalized > owned
```

The preview MUST show which entry won for each file. Documented in the manifest header comment AND surfaced in CLI output.

### Parser Implementation

Bash 3.2 compatible `while read` + `case`:

```bash
# .aod/scripts/bash/template-manifest.sh
aod_template_parse_manifest() {
    local manifest_path="$1"
    while IFS='|' read -r category glob_or_path; do
        case "$category" in
            '#'*|'') continue ;;    # skip comments + blanks
            owned|personalized|user|scaffold|merge|ignore)
                echo "${category}|${glob_or_path}"
                ;;
            *)
                echo "ERROR: unknown category '$category'" >&2
                return 1
                ;;
        esac
    done < "$manifest_path"
}
```

---

## Atomicity Contract

Applies [ADR-001 (atomic state persistence)](../02_ADRs/ADR-001-atomic-state-persistence.md) at a transaction-level granularity:

1. **Fetch** upstream → `.aod/update-tmp/<uuid>/upstream/` (via `git clone --depth=1`)
2. **Pre-flight same-filesystem check** via device-number comparison:
   - `stat -f %d` on macOS (BSD)
   - `stat -c %d` on Linux (GNU)
   - **NOT `%T`** (returns filesystem type name, false-passes two distinct APFS volumes or NFS mounts)
3. **Stage** processed files (with `personalized` re-substitution) → `.aod/update-tmp/<uuid>/staged/`
4. **Apply**: `mv` each staged file atomically into target path
5. **Commit**: `mv` `.aod/aod-kit-version.tmp` → `.aod/aod-kit-version` LAST (the transaction's commit point)
6. **Cleanup** on success OR **preserve** staging on failure (for inspection)

**Lock file** (`.aod/update.lock`, KV format): `pid`, `nonce`, `started_at`, `cmdline`.

### Concurrency Model — PID+nonce PRIMARY on macOS

`flock(1)` is Linux-native. **macOS does NOT ship it by default** (`which flock` returns nothing on macOS 25.3.0). Since macOS is the primary adopter dev target, the **PID + random nonce + timestamp scheme is the PRIMARY path**, not a fallback. `flock` is used opportunistically as a fast-path when available.

**Race-window mitigations** (documented in spec data-model.md §Entity 5):
| Window | Mitigation |
|---|---|
| TOCTOU between `kill -0` read and force-acquire write | Nonce re-verification after force-acquire |
| PID reuse (kernel recycles PID to unrelated process) | ">1 hour staleness" + nonce re-verify |
| Long-running legitimate update (`started_at` > 1 hour) | `scripts/update.sh` heartbeat: updates `started_at` every 5 min during long fetches |

---

## Defense-in-Depth — Hardcoded Guard List (FR-007)

A readonly array embedded directly in `scripts/update.sh` (NOT in a shared library — tamper resistance). Overrides the manifest even if upstream maliciously re-categorizes:

```bash
readonly USER_OWNED_GUARD=(
  'docs/product/**'
  'docs/architecture/**'
  'brands/**'
  '.aod/memory/**'
  'specs/**'
  'roadmap.md'
  'okrs.md'
  'CHANGELOG.md'
)
```

**Glob semantics**: patterns are **exact-path matches anchored to repo root**. `roadmap.md` matches ONLY `roadmap.md` at repo root (NOT `docs/roadmap.md` or `project-a/roadmap.md`). Monorepo-style `project/roadmap.md` is out of scope for P0.

Glob match uses `case` statement (bash 3.2 compatible) — no `globstar`.

**Internal deny set (Feature 225)**: `RETIRED_INTERNAL_DENY` is a second readonly array beside `USER_OWNED_GUARD`, used only by removal row 3: `.git/**`, `.aod/update-tmp/**`, `.aod/aod-kit-version`, `.aod/update.lock`, `.aod/personalization.env`, and the self-preservation entries `scripts/update.sh`, `.aod/scripts/bash/template-*.sh`, `.aod/template-manifest.txt`, `.aod/retired-paths.txt`, `.claude/commands/aod.update.md`. For removals, both arrays are matched against the ASCII-folded path, on every filesystem, so a case alias (`.Git/HEAD`, `Docs/Product/…`) cannot bypass them on APFS. `scripts/retire-paths.sh --check` rejects any list entry these arrays would always guard, so such entries never reach adopters.

**Two-layer check**:
1. At plan-operations phase (before staging)
2. In `template-validate.sh::assert_safe_path` (before apply)

---

## Supply-Chain Defenses

Feature 129 establishes three independent supply-chain defenses:

| Defense | Mechanism | File |
|---|---|---|
| **Commit SHA pinning** | Every install/update records the exact upstream commit SHA | `.aod/aod-kit-version` `sha=` field |
| **Retag detection** | If a tag now points to a different SHA than recorded, halt unless `--force-retag` | Computed in `template-git.sh::detect_retag` |
| **Manifest hash tracking** | SHA-256 of the manifest fetched on every install/update; flag transitions | `.aod/aod-kit-version` `manifest_sha256=` field; `user → owned` transitions flagged in preview |

---

## CI Enforcement — `.github/workflows/manifest-coverage.yml`

The upstream template's **first** CI workflow. Catches forgotten manifest categorization before merge.

**Design choices** (retag-defense philosophy applied):
- `actions/checkout` pinned to a specific SHA (not `@v4`) — documented with comment
- Explicit `permissions: contents: read` (least privilege)
- `concurrency: group: manifest-coverage-${{ github.ref }}, cancel-in-progress: true`
- `scripts/check-manifest-coverage.sh` runs in a **`bash:3.2` Docker container** to catch bash-4+ regressions in the validator itself (GitHub's `ubuntu-latest` ships bash 5.x)

**Feature 225 additions**: the `check` job appends `scripts/retire-paths.sh --check` (list parse, guarded-entry and folded flip rejection) inside the same `bash:3.2` container. A second job, `retired-paths-bats`, runs the #225 suites (250 cases across 8 files) twice: `tests/run-225-bash32.sh` in `bash:3.2` (asserts PATH `bash` is 3.2; busybox userland; root, case-sensitive) and natively on `ubuntu-latest` as the non-root runner. Checkout uses `fetch-depth: 0` for the seed and compatibility suites. No CI leg runs on a case-insensitive filesystem; the macOS `/bin/bash` 3.2 run (T035 evidence) is a manual release gate for changes to the case-handling paths until a `macos-latest` leg exists.

**Pre-commit hook variant**: `scripts/check-manifest-coverage.sh` runs via `.git/hooks/pre-commit` on staged files (opt-in; documented in CONTRIBUTING.md).

---

## Shared Library Surface — `.aod/scripts/bash/template-*.sh`

Six bash 3.2 function libraries (all **sourced**, not executed — [Function Library Sourcing pattern](../03_patterns/README.md#pattern-function-library-sourcing)):

| Library | Responsibility |
|---|---|
| `template-manifest.sh` | Line-delimited parser + category lookup + glob match + precedence resolution |
| `template-validate.sh` | Path sanitization (`..`, `~`, absolute reject), symlink rejection, residual placeholder scan |
| `template-json.sh` | JSON output helpers; `schema_version` from `AOD_TEMPLATE_JSON_SCHEMA_VERSION` (default `1.0`, `update.sh` sets `1.1`, F225) |
| `template-git.sh` | HTTPS upstream fetch (standalone `git clone --depth=1`), diff computation, retag detection, fs-device helper |
| `template-substitute.sh` | 12-placeholder canonical list (single source of truth), bash `${str//pattern/replacement}` literal-replace, env file load |
| `template-retired.sh` | Retired-path list parser (header gate, FR-002 rules), presence via `dotglob`/`nullglob` listing, SHA-256 helpers, decision helpers, ASCII fold (F225). Sourced conditionally: absence disables removals only |

Feature 225 left `template-git.sh` and `template-substitute.sh` byte-identical (FR-026).

**Key architectural decision**: Placeholder substitution uses bash `${str//pattern/replacement}` parameter expansion (truly literal, bash 3.2 compatible) — NOT `sed`. Rationale: `sed` interprets `&` and `\1` in the RHS even with non-default delimiters, which would break `PROJECT_NAME="Cats & Dogs"`. Bash parameter expansion has no regex interpretation on the replacement side.

---

## Key Design Decisions

- **Line-delimited manifest over YAML**: bash 3.2 compatibility; avoids `yq` dependency.
- **Explicit category precedence (not last-match-wins)**: surfaces in preview output, documented in manifest header, safer default.
- **Same-filesystem pre-flight for staging**: atomicity is conditional on POSIX `rename(2)` within one filesystem — verified via device number (`stat -f %d` / `-c %d`), not filesystem type name.
- **Tag + SHA dual storage**: supply-chain defense against adversarial retagging.
- **PID+nonce PRIMARY on macOS + flock opportunistic on Linux**: `flock(1)` isn't shipped on macOS; PID+nonce is the mandatory path, not a fallback.
- **Post-write residual placeholder validator**: defense against upstream-introduced unknown placeholders.
- **Fetch fresh manifest each run + hash tracking**: reduces drift, surfaces adversarial re-categorization.
- **Hardcoded guard list embedded in script (not library)**: tamper resistance — overrides manifest regardless of upstream contents.
- **Fingerprint-gated, quarantined removal (Feature 225)**: an updater that cannot see history (`--depth=1`) removes a retired file only when it is `owned`, a regular file, and its bytes match a shipped version; it moves rather than unlinks, re-hashes in quarantine, and restores without clobbering. Everything else is reported, never deleted. See [ADR-016](../02_ADRs/ADR-016-fingerprint-gated-template-retirement.md).
- **Versioned list header read by the installed updater (Feature 225)**: a newer list format makes an older updater skip removals, not halt, so the update that installs the newer parser can still run.
- **Personalize the fetched copy before compare (Feature 208)**: placeholders and the person's model settings are applied to the fetched tree, so preview and apply see only real template changes; only installed code runs, and nothing outside the run dir is written before confirm.

---

## Related

- [ADR-001 Atomic State Persistence](../02_ADRs/ADR-001-atomic-state-persistence.md) — atomicity pattern reused at transaction granularity
- [ADR-009 Template Variable Expansion Scope](../02_ADRs/ADR-009-template-variable-expansion-scope.md) — placeholder canonicalization
- [Function Library Sourcing pattern](../03_patterns/README.md#pattern-function-library-sourcing) — how `template-*.sh` libraries are loaded
- [Atomic File Write pattern](../03_patterns/README.md#pattern-atomic-file-write) — applied at the transaction level for the version pin commit
- [DOWNSTREAM_UPDATE.md](../../guides/DOWNSTREAM_UPDATE.md) — adopter walkthrough
- Feature spec: `specs/129-downstream-template-update/spec.md` (FR-001 through FR-013)
- Feature 225 plan: `specs/225-propagate-upstream-deletions/plan.md` (§0-§10, D-1..D-18); [data-model.md](../../../specs/225-propagate-upstream-deletions/data-model.md); [ADR-016](../02_ADRs/ADR-016-fingerprint-gated-template-retirement.md); [DOWNSTREAM_UPDATE.md § Removals](../../guides/DOWNSTREAM_UPDATE.md)
- Feature 208 plan: `specs/208-model-effort-config/plan.md` (D-B hook, D-C `/aod.update`); [ADR-014](../02_ADRs/ADR-014-per-agent-model-tiering-alias-convention.md) Amendment 2026-11-29; [MODEL_EFFORT_CONFIG.md](../../guides/MODEL_EFFORT_CONFIG.md)
