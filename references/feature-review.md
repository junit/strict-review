# Feature Review Playbook (`feature` mode)

Use when auditing an existing feature end-to-end (by feature name, behavior description, entrypoint, or feature directory) with or without a Git diff.

## 1. Shallow Discovery (Index-Only & Bounded)

Do **NOT** deep-read every file in the parent session. Build a lightweight index first so subagents do not burn context re-reading files:
- Extract domain keywords, route names, UI copy, API paths, symbol names, feature flags, DB tables/collections, queue/job topics, and test files (`rg` / glob / symbol search).
- Locate any **expected behavior anchors** (PRDs, design docs, ADRs, inline specs, existing tests). Record if none exist so reviewers distinguish confirmed bugs from unconfirmed business rules (`SPEC`).
- **Discovery budget & stop condition**: if a broad name (e.g. `login`, `quote`, `report`) expands beyond **~20 core files or >3 distinct user flows**, stop expanding, ask the user to narrow the target flow/entrypoint, and log excluded branches in `Coverage`.

## 2. Build the Feature Map

Map the feature's actual execution and data flows across present layers. Do **not** force multi-flow features into a single linear chain—use one chain per key flow and note branch/error paths when relevant:

`User Entry -> UI / Client -> API / Transport -> Domain / Service -> Data / Cache -> Async / Jobs -> UI State`

Also record **Shared State & Implicit Triggers** whenever present: canonical state writers/readers across flows plus hooks, reactive effects, event listeners, or async callbacks that mutate or react to the feature's state outside the straight-line path.

Tag every node with one status:
- `confirmed` — verified directly in source code
- `inferred` — referenced or implied; aim to resolve to `confirmed` or `unknown` during audit, and retain `inferred` only when evidence remains indirect
- `unknown` — expected link not yet located
- `external` — lives in another repo or external service (audit local call contract, types, timeout/error handling, and fallback behavior only; do not hallucinate remote internals)

## 3. Confirm Ambiguous Boundaries

If the feature name is ambiguous, maps to multiple distinct user flows, or exceeds the discovery budget, ask **one short clarifying question** listing the concrete candidate scopes before dispatching reviewers. Do not silently guess.

## 4. Partition & Dispatch

- **Default: partition by vertical user/data flow or key invariant** (e.g., "calculation & session-boundary flow" vs. "multi-screen state sync & cache invalidation flow"). Avoid horizontal layer-only splits by default because high-severity feature bugs cluster at cross-layer seams.
- **Exception**: only partition by layer when a single layer is too large for one reviewer—and in that case, run an explicit **cross-layer contract & seam check** during reconciliation.
- Pass every read-only subagent the **same Feature Map**, the **expected behavior anchors** (or explicit "no spec found"), its assigned flow/slice, and [review-rubric.md](./review-rubric.md).

## 5. Feature-Specific Audit Focus

Apply all 4 lenses in [review-rubric.md](./review-rubric.md), paying extra attention to:
- **Cross-layer & multi-state consistency**: frontend/backend contract drift, multi-view or multi-tab sync, stale cache or timezone/session boundary mismatches.
- **State machine & failure degradation**: incomplete states (`loading`/`empty`/`error`/partial data), race conditions, retry/timeout behavior when `external` nodes fail.
- **Invariant test coverage**: whether existing tests actually lock down critical business invariants and failure boundaries (not just happy-path mocks).
- **Real-user & frontline-ops friction**: clear single place to act/configure (no fragmented controls), non-over-engineered task continuity (preserving user input on failure, double-submit protection, actionable errors), frontline diagnosability (root-cause preservation, contextual IDs), and safe recovery/replay on partial failure.
- **Spec ambiguity vs. technical bugs**: emit `SPEC-<n>` ONLY when a business/product rule is unconfirmed; clear technical invariant violations (crashes, `NaN`, data loss, race conditions, security flaws) remain `P0`/`P1` even without a PRD.

## 6. Internal Evidence & User Output Mapping

- Reviewers return the `feature`-mode internal blocks defined in [review-rubric.md](./review-rubric.md): unified findings, `Feature Map Updates`, and `Coverage`.
- The parent session formats all user-facing sections (including `功能地图` and `覆盖情况`) strictly through [user-report-format.md](./user-report-format.md).

## 7. Closing Action

Default to a **read-only report first**. Use the `feature`-mode closing prompt from [user-report-format.md](./user-report-format.md), and apply approved edits only under the shared post-approval guardrails in [SKILL.md](../SKILL.md) (including checking for a clean worktree/branch before editing).
