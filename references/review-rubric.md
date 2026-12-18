# Strict Review Rubric (Mode-Agnostic 4-Phase, 4-Lens Audit)

Audit ONLY the assigned target scope and its connected architecture. Do NOT modify files.
Verify all file paths, callers, and data flows directly in the repository.
Mode-specific discovery, partitioning, and closing rules live in [feature-review.md](./feature-review.md), [project-review.md](./project-review.md), and [change-review.md](./change-review.md).

## Phase 1: Architectural & Contract Baseline (Mandatory Before Judging Code)

1. **Callers & Bidirectional Compatibility**: Trace entry points, callers, and producers (`rg` / symbol refs, including named downstream repos). Verify both directions: (a) existing callers and contracts behave safely, and (b) related business paths are handled consistently across flows/views/modes.
2. **Precedent, Specs & Recorded Decisions**: Inspect 1–2 sibling implementations plus relevant repository design docs, PRDs, ADRs, or build/packaging configs if present. Respect intentional trade-offs recorded in ADRs unless real architectural friction justifies reopening them. Formulate a **1–2 sentence expected contract shape** (internal only; never a user-facing section) before judging implementation details.

## Phase 2: Four Orthogonal Audit Lenses (MECE)

### 1. Correctness, State, Resilience & Security
- **Logic & Root Cause**: Functional completeness, root-cause fixes vs. symptom workarounds, contract parameters/flags affecting persisted state (never downgrade ignored contract inputs to style), boundaries (null/empty/zero/off-by-one/timezone/session/encoding), and unhandled/swallowed errors.
- **State, Concurrency & Idempotency**: Async ordering/stale overwrites, mixed clock sources (app vs. DB), cache/credential version desync, cross-view/cross-layer state drift, non-atomic transaction side effects, resource leaks on failures, and **idempotency/replay safety** on mutations, retries, jobs, or consumers.
- **Resilience & Security**: Missing timeouts, unbounded retries/queues/caches/unpaginated loads, untrusted/bloated dependencies, hardcoded secrets/PII leaks, SQL/shell interpolation, path traversal, XSS, and missing auth/authorization.

### 2. Architecture, Data Models, Algorithms & Rollout Safety
- **Design & Responsibility Placement**: Clean module boundaries and appropriate patterns—flag compensating wrapper layers or speculative abstractions (triggering a **structural refactor** recommendation when piled onto flawed cores) **and** missing abstraction (rule duplication scattered across files) or domain logic leaking into UI/controllers.
- **Data Structures & Algorithms**: Container/representation fit for access patterns, time/space complexity, hidden `O(N^2)` loops, N+1 queries, unnecessary full copies/sorts.
- **Rollout, Migration & Observability**: Schema/cache evolution, zero-downtime rolling-deploy compatibility, lock-heavy migrations, rollback safety, hardcoded business enums/thresholds or unwired env/packaging flags, and diagnostic logging on failure paths (contextual IDs present, no silent failures, no secret/PII logging).

### 3. Necessity, Dead Code & Verification Quality
- **Unjustified Bloat & Fallback Stubs**: Unreferenced backward-compatibility shims, unreachable internal edge guards, production silent fallback stubs (`catch { return dummyData }`, `x ?? HARDCODED_FALLBACK`), and pass-through wrappers.
- **Caller Proof & Contract Guardrail**: For deletion/dead-code claims, report `Callers found` across naming/serialization/config variants (`snake_case`/`camelCase`, serialization aliases, config keys, migrations). Never mark public APIs, SDK exports, persisted schemas, or reflection/hook entrypoints `Safe to delete: YES` from repo search alone—mark `Needs human check (external contract)`.
- **Test Signal Reality**: Verify target behavior and critical invariants have tests covering negative/failure/boundary cases rather than happy-path-only assertions or tautological mocks that mock out the unit under test.

### 4. Code Clarity & Human-Centered UI/UX
- **Code**: Concise control flow; remove restating *what* comments (keep non-obvious *why* only), pointless single-use micro-helpers, redundant intermediates, and duplicated blocks.
- **UI/UX (when UI/view/layout/styling files are in scope)**: Alignment with sibling views and project design guidelines; low cognitive-load interaction; complete states (`loading`, `empty`, `error`, overflow, keyboard/focus/contrast accessibility); clean visual hierarchy free of decorative UI clutter.

## Phase 3: Peer Sweep (Detect Missed Siblings)

For every systemic defect found (e.g., missing mode adaptation, idempotency gap, hardcoded enum, missing transaction hook, UI drift), search sibling modules/endpoints:
- In `change` mode: keep only **contract-impacted or newly introduced** siblings in P0/P1; put untouched historical locations in `DEBT`.
- In `feature` mode: keep siblings inside the feature boundary in P0/P1; put siblings outside the feature boundary in `DEBT`.
- In `project` mode: subsystem reviewers sweep **within their assigned subsystem** (avoiding N× redundant whole-repo scans); cross-subsystem systemic patterns are elevated by the cross-cutting sweep or during reconciliation.

## Phase 4: Falsification Gate (Eliminate False Positives)

Before outputting any defect, actively try to **disprove** it against upstream guards, callers, specs, or runtime evidence:
- **Execution-point trace**: Trace security/auth claims to the actual enforcement layer (middleware, filter, interceptor), not just input-receiving endpoints.
- **No framework guessing**: Verify framework/ORM/transaction/annotation behavior against repo source, config, or official docs—never rely on memory alone.
- **Spec-ambiguity boundary** (especially in `feature`/`project` modes): Emit `SPEC-<n>` **ONLY** when a business/product rule is unconfirmed by PRD/ADR/comments/tests. Never downgrade clear technical invariant violations (crashes, null dereferences, `NaN`/data corruption, data loss, race conditions, injection/auth bypass) to `SPEC` just because no PRD exists.

Drop disproven guesses. Tag remaining findings:
- `[Verified: static-trace]` — source-proven
- `[Verified: runtime]` — ONLY from observed passing/failing test, command, or live browser output (never from code reading alone)
- `[Needs Runtime Check]` — cannot be proven statically; **cannot be rated `P0`** (cap at `P1` or `SPEC` until verified at runtime)

---

## Severity Key & Internal Findings Schema

- **P0 (Must Fix)**: Confirmed (`[Verified: static-trace]` or `[Verified: runtime]` ONLY) correctness/logic bugs, ignored contract flags, concurrency/idempotency gaps, missing resilience bounds, unsafe migrations, security/PII issues, `O(N^2)`/N+1 on hot paths, production fallback stubs.
- **P1 (Should Fix / Simplify)**: Structural bloat, unreferenced compat shims, missing failure observability, missing negative/regression tests, tautological test mocks, broken/inconsistent UI states, high-friction UX, or unverified high-impact suspects tagged `[Needs Runtime Check]`.
- **P2 (Polish)**: Minor naming, readability, or optional micro-improvements.
- **SPEC (Needs Product Confirmation)**: Suspicious or inconsistent existing behavior whose **business rule** is unconfirmed by docs/tests (not clear technical bugs).
- **ARCH (Structural Refactor)**: Compensating wrapper layers piling onto a flawed core where targeted patches will only add complexity.
- **DEBT (Pre-Existing, Out of Scope)**: Untouched sibling issues outside the active change/feature boundary surfaced by Peer Sweep.

Return findings as **structured internal evidence** for the parent session. Do **NOT** write the user-facing report here, and do **NOT** paste this schema into the user-facing output. The parent session rewrites it through [user-report-format.md](./user-report-format.md).

```markdown
## Internal Findings (never shown to the user)

### P0-1
- **Severity**: P0
- **Internal headline**: <short technical label for reconciliation>
- **Location**: `path/to/file:12-30`
- **Evidence**: `[Verified: static-trace]` | `[Verified: runtime]` (P0 never uses `[Needs Runtime Check]`)
- **What goes wrong**: <mechanism, trigger conditions, and concrete impact>
- **Impact & peers**: <affected callers/files, or None>
- **Fix**: <direct remediation>
- **Verification**: <command/test/browser check that would prove the fix>
- **Deletion check** (only for deletion/dead-code claims): `Callers found: ...` -> `Safe to delete: YES / Needs human check`

### P1-1
- **Severity**: P1
- **Internal headline**: <...>
- **Location**: `path/to/file:45-62`
- **Evidence**: `[Verified: static-trace]` | `[Verified: runtime]` | `[Needs Runtime Check]`
- **What goes wrong**: <...>
- **Impact & peers**: <...>
- **Fix**: <...>
- **Verification**: <...>

### P2-1
- **Severity**: P2
- **Internal headline**: <...>
- **Location**: `path/to/file:70-75`
- **Evidence**: `[Verified: ...]`
- **What goes wrong**: <...>
- **Fix**: <...>

### SPEC-1 (only when expected business rule is unconfirmed)
- **Location**: `path/to/file:80-95`
- **Observed behavior**: <what code currently does>
- **Question to confirm**: <what product/business expectation needs clarification>

### ARCH-1 (only when compensating layers pile on a flawed core)
- **Core problem**: <why outer patches keep adding complexity around a broken core>
- **Cleaner path**: <which layers to remove and the direct replacement>

### DEBT-1 (pre-existing, out of scope)
- **Location**: `other/file.ext:10`
- **Note**: <untouched sibling issue surfaced by Peer Sweep>

### Feature Map Updates (feature mode only)
- <flow / branch name>: `<node> [confirmed|inferred|external|unknown]` (`path/to/file:line`) -> ...

### Internal Risk Profile (project mode only)
- **Architecture**: `Healthy | Watch | At Risk | Critical | Not Covered` — `<fact + path/to/file:line>`
- **Correctness**: `...` — `<fact + path/to/file:line>`
- **Security**: `...` — `<fact + path/to/file:line>`
- **Data & State**: `...` — `<fact + path/to/file:line>`
- **Performance**: `...` — `<fact + path/to/file:line>`
- **Testing**: `...` — `<fact + path/to/file:line>`
- **Operability/Release**: `...` — `<fact + path/to/file:line>`
- **UI/UX**: `...` (or `Not Covered` if no UI)

### Coverage
- **Baseline** (change mode only): `<base> -> <tip>` + exact resolved diff/PR command
- **Depth** (project mode only): `quick` | `deep` | `degraded quick (journeys skipped)`
- **Journeys** (project mode only): <1–3 end-to-end user journeys audited, or `None (degraded)`>
- **Reviewed**: <files, flows, or subsystems audited>
- **Unreviewed / Excluded**: <unreadable, truncated, out-of-repo, degraded, or out-of-budget items + reason; in `feature` mode, MUST list any unresolved `inferred` / `unknown` / `external` nodes and treat coverage as partial>
```

Rules:
- One block per finding; use globally unique IDs (`P0-1`, `P1-1`, `P2-1`, `SPEC-1`, `ARCH-1`, `DEBT-1`).
- Keep exact paths, line numbers, identifiers, and verification tags in this internal output.
- `[Verified: runtime]` only from observed test/command/browser output, never from code reading alone.
- `P0` requires `[Verified: static-trace]` or `[Verified: runtime]`; cap `[Needs Runtime Check]` at `P1`/`SPEC`.
- Omit empty severity groups; always include `Coverage` plus the mode-required evidence block (`Feature Map Updates` in `feature`; `Internal Risk Profile` in `project`).
- Lens names are internal analysis aids; never include them in the user-facing report.
- The parent session owns the plain-language rewrite; do not pre-write user-facing prose here.
