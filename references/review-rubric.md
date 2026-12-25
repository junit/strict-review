# Strict Review Rubric (Mode-Agnostic 4-Phase, 4-Lens Audit)

Audit ONLY the assigned target scope and its connected architecture. Do NOT modify files.
Verify all file paths, callers, and data flows directly in the repository.
Mode-specific discovery, partitioning, and closing rules live in [feature-review.md](./feature-review.md), [project-review.md](./project-review.md), and [change-review.md](./change-review.md).

**Audit Stance**: Adopt the perspective of **real users** (end users, callers, operators) and **frontline operations**: look past "works on the happy path" illusions to surface defects that break actual correctness, create usage or governance friction, or structurally drag down evolution.

## Phase 1: Architectural & Contract Baseline (Mandatory Before Judging Code)

1. **Callers & Bidirectional Compatibility**: Trace entry points, callers, and producers (`rg` / symbol refs, including named downstream repos). Verify both directions: (a) existing callers and contracts behave safely, and (b) related business paths are handled consistently across flows/views/modes.
2. **Precedent, Specs & Recorded Decisions**: Inspect 1–2 sibling implementations plus relevant repository design docs, PRDs, ADRs, or build/packaging configs if present. Respect intentional trade-offs recorded in ADRs unless real architectural friction justifies reopening them. Formulate a **1–2 sentence expected contract shape** (internal only; never a user-facing section) before judging implementation details.

## Phase 2: Four Orthogonal Audit Lenses (MECE)

### 1. Correctness, State, Resilience & Security
- **Semantic Correctness & Multi-Source Reconciliation**: Look past type-safe happy paths for silent false-success/no-op writes, ignored contract inputs, client-only validation, and **semantic contract drift** across layers or rolling versions (absent vs. `null` vs. empty-clear, zero vs. unlimited, unknown enum fallbacks). Reconcile multi-source derived state (optimistic UI, cache, index, primary store, async aggregates) for definition/consistency drift, live pagination drift, precision/large-ID/unit boundaries, and swallowed errors.
- **State Machines, Ordering & Partial Failure**: Reconstruct implicit state machines across boolean flags and write paths to catch illegal state combinations and invalid/backward transitions. Trace **cross-boundary partial failure** (dual-writes, external I/O inside transactions, missing compensation or monotonic versioning), out-of-order/stale async overwrites, mixed clocks, failure resource leaks, and **idempotency/replay safety**.
- **Failure Amplification, Resilience & Security**: Stress-model stalls, hot-entry expiry, and spikes for **amplification and contention**—multi-layer retry storms, cache stampedes, fan-out or metered cost/quota amplification, and shared pool/lock starvation—plus missing timeouts/bounds and unvalidated external responses. Enforce security & isolation: auth/authz, **cross-user/tenant isolation** (unscoped caches, shared request state, empty-filter bulk ops), safe prod defaults, sensitive-mutation accountability, secrets/PII, injection/traversal/XSS, and untrusted/bloated deps.

### 2. Architecture, Data Models, Algorithms, Operability & Governance
- **Core Integrity & Causal Chains**: Keep domain logic out of UI/controllers; trace **implicit causal chains** (hooks, reactive effects, listeners, shared mutable state, implicit init/call order) for cascading side effects, re-entrancy loops, and action-at-a-distance blast radius. Flag **symptom-patch accretion** (compensating wrappers, piling special cases, post-hoc resync/timing hacks masking a flawed core -> `ARCH`), missing abstractions (copy-pasted sibling flows sharing one evolution axis), speculative or wrong/leaky abstractions, and shared-model coupling across independent lifecycles.
- **Single Source of Truth**: Flag fragmented control surfaces, split sources of truth, and duplicate competing entrypoints where the same rule, setting, or capability behaves inconsistently across paths.
- **Data Models, Algorithms & Scale**: Data-model & algorithm fit (flag poor models/algorithms causing procedural branching bloat—sprawling if/else or nested flag loops replaceable by a clean data structure, lookup/state table, or pipeline—not just slow complexity), hidden `O(N^2)` loops, N+1 or unindexed queries, non-streaming large-payload OOM, unbounded storage/state growth without TTL/cleanup, and unnecessary copies/sorts.
- **Lifecycle, Governance & Diagnostics**: Rolling-deploy/schema/cache evolution, lock-heavy migrations, rollback/draining/checkpoints, operational recoverability (halt, degrade, replay), pre-flight config validation and safe defaults, unwired flags, hardcoded business/env assumptions, build/OS drift (case-sensitivity, unpinned deps, host tools), and frontline diagnosability (root causes, contextual IDs, low-noise severity, no secret/PII logs).

### 3. Necessity, Illusion-of-Working & Verification Quality
- **Reachability & Deletable Code**: Trace outward from live entrypoints for unreachable islands, **test-only subtrees** (zero live prod callers), dead flags, obsolete legacy or unreferenced zombie features, redundant parallel paths, unreachable guards, and dangling references.
- **Indirection Collapse & Illusion-of-Working**: Apply the **indirection collapse test**—flag ceremony layers (1-impl interfaces, pass-through wrappers/facades/mappers, 1-caller generic frameworks) removable without losing a business rule, security boundary, or invariant. Catch production silent fallback stubs (`catch { return dummyData }`, `x ?? HARDCODED_FALLBACK`), unwired/no-op handlers, and doc/help/UI-copy drift.
- **Caller Proof & Contract Guardrail**: For deletion claims, report `Callers found` across naming/serialization/config variants (`snake_case`/`camelCase`, aliases, config keys, migrations); test-only refs do **not** keep dead internal code alive. Never mark public APIs, SDK exports, persisted schemas, or reflection/hook/plugin entrypoints `Safe to delete: YES` from repo search alone—mark `Needs human check (external contract)`.
- **Test Signal Reality**: Verify critical invariants have deterministic negative/failure/boundary tests rather than happy-path-only assertions, flaky order/clock/network-dependent tests, or mocks that mock out the contract seam or unit under test.

### 4. Code Clarity & Real-User Friction (UI, API, CLI & Workflows)
- **Code**: Concise control flow; drop restating *what* comments (keep non-obvious *why*), pointless single-use micro-helpers, redundant intermediates, and duplicated blocks.
- **UI/UX (when UI/view/layout/styling files are in scope)**: Sibling/guideline alignment; low cognitive-load, non-over-engineered workflows; complete states (`loading`/`empty`/`error`/overflow/a11y); end-to-end task continuity (preserve input on failure/refresh, double-submit protection, honest partial-failure feedback); clean hierarchy.
- **Caller, CLI & Operator Experience (public interfaces, APIs, CLIs, configs, skills)**: Actionable errors guiding recovery (no opaque failures or raw dumps), intuitive non-over-engineered params/defaults, guardrails for destructive actions (confirmation/dry-run where warranted), and consistent sibling contracts.

## Phase 3: Peer Sweep (Detect Missed Siblings)

For every systemic defect found (e.g., missing mode adaptation, idempotency gap, hardcoded enum, missing transaction hook, UI drift), search sibling modules/endpoints:
- In `change` mode: keep only **contract-impacted or newly introduced** siblings in P0/P1; put untouched historical locations in `DEBT`.
- In `feature` mode: keep siblings inside the feature boundary in P0/P1; put siblings outside the feature boundary in `DEBT`.
- In `project` mode: subsystem reviewers sweep **within their assigned subsystem** (avoiding N× redundant whole-repo scans); cross-subsystem systemic patterns are elevated by the cross-cutting sweep or during reconciliation.

## Phase 4: Falsification Gate (Eliminate False Positives)

Before outputting any defect, actively try to **disprove** it against upstream guards, callers, specs, or runtime evidence:
- **Execution-point trace**: Trace security/auth claims to the actual enforcement layer (middleware, filter, interceptor), not just input-receiving endpoints.
- **No framework guessing**: Verify framework/ORM/transaction/annotation behavior against repo source, config, or official docs—never rely on memory alone.
- **Scope-fit & signal discipline**: Only flag gaps that genuinely apply to the target's runtime model, users, and deployment context—drop textbook items (e.g., graceful shutdown on a pure library, audit logs on a local script) and distinguish real hardcoding/competing entrypoints from reasonable constants or intentional adapters. Prioritize complex, high-impact defects; never pad reports with surface nitpicks to cover every lens.
- **Spec-ambiguity boundary** (especially in `feature`/`project` modes): Emit `SPEC-<n>` **ONLY** when a business/product rule is unconfirmed by PRD/ADR/comments/tests. Never downgrade clear technical invariant violations (crashes, null dereferences, `NaN`/data corruption, data loss, race conditions, injection/auth bypass) to `SPEC` just because no PRD exists.

Drop disproven guesses. Tag remaining findings:
- `[Verified: static-trace]` — source-proven
- `[Verified: runtime]` — ONLY from observed passing/failing test, command, or live browser output (never from code reading alone)
- `[Needs Runtime Check]` — cannot be proven statically; **cannot be rated `P0`** (cap at `P1` or `SPEC` until verified at runtime)

---

## Severity Key & Internal Findings Schema

- **P0 (Must Fix)**: Confirmed (`[Verified: static-trace]` or `[Verified: runtime]` ONLY) breaks in correctness, state integrity, or isolation (false-success, illegal transitions, partial-failure/dual-write corruption, concurrency/idempotency, fallback stubs, cross-tenant leaks), security/PII, hot-path/amplification scalability, unsafe migrations, or severe ops hazards (production blindness, in-flight loss, outage/exposure).
- **P1 (Should Fix / Simplify)**: Material bloat, deletable dead/zombie code or shims, fragmented/duplicate paths, usage/governance friction (over-engineered workflows, unactionable errors, broken UI/task states, config/env/doc drift, weak diagnosability), missing negative or flaky/tautological tests, or unverified high-impact suspects (`[Needs Runtime Check]`).
- **P2 (Polish)**: Minor naming, readability, or optional micro-improvements.
- **SPEC (Needs Product Confirmation)**: Suspicious or inconsistent existing behavior whose **business rule** is unconfirmed by docs/tests (not clear technical bugs).
- **ARCH (Structural Refactor)**: Flawed cores buried under symptom patches, systemic split sources of truth / multi-headed subsystems, collapsible ceremony layers, or entrenched legacy/duplicate subsystems where decisive core replacement or cut-and-convergence beats more patching.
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
- **Deletion check** (only for deletion/dead-code claims): `Callers found: ...` -> `Safe to delete: YES / Needs human check (external contract)`

### P1-1
- **Severity**: P1
- **Internal headline**: <...>
- **Location**: `path/to/file:45-62`
- **Evidence**: `[Verified: static-trace]` | `[Verified: runtime]` | `[Needs Runtime Check]`
- **What goes wrong**: <...>
- **Impact & peers**: <...>
- **Fix**: <...>
- **Verification**: <...>
- **Deletion check** (only for deletion/dead-code claims): `Callers found: ...` -> `Safe to delete: YES / Needs human check (external contract)`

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

### ARCH-1 (structural flaw: symptom patches, split truth, ceremony layers, or legacy/duplicate subsystems)
- **Internal headline**: <short structural label for reconciliation>
- **Location**: `path/to/file:10-80`
- **Evidence**: `[Verified: static-trace]` | `[Verified: runtime]`
- **Core problem**: <structural failure mode and why patching adds complexity>
- **Cleaner path**: <how to replace the core, collapse layers, or cut and converge>
- **Deletion check** (only for cut/delete subsystems): `Callers found: ...` -> `Safe to delete: YES / Needs human check (external contract)`

### DEBT-1 (pre-existing, out of scope)
- **Location**: `other/file.ext:10`
- **Note**: <untouched sibling issue surfaced by Peer Sweep>

### Feature Map Updates (feature mode only)
- <flow / shared-state / trigger>: `<node> [confirmed|inferred|external|unknown]` (`path/to/file:line`) -> ...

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
