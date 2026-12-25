# Project Review Playbook (`project` mode)

Use when auditing an entire repository or major application to assess architectural health, high-risk areas, and a prioritized remediation roadmap. Never attempt to read every file in a large repo superficially—use a risk-weighted coverage budget.

## 1. Depth Tier & Inventory

Resolve depth tier explicitly and state it in the report opening (repos with `> 50` source files or `> 3` major subsystems default to `quick` unless the user asks for `deep`; smaller repos can run `deep` / full coverage):
- **`quick`** = Tier 1 hotspots + 1–2 critical end-to-end user journeys + cross-cutting sweep.
- **`deep`** = Tier 1 + Tier 2 subsystems + 2–3 critical end-to-end user journeys + cross-cutting sweep.

Perform a **shallow inventory** (strictly read-only):
- Languages, frameworks, build/package manifests, live entrypoints, module layout with rough size/file-count distribution, test suites, docs/ADRs, and deploy/CI configs.
- Identify **generated, vendored, and third-party** directories to exclude upfront.
- If inside a Git repo, inspect recent churn hotspots (e.g., `git log --format= --name-only -n 100`) to locate active/fragile areas.

## 2. Architecture & Risk-Hotspot Map

Produce a concise **Architecture Summary** (shared with all subagents):
- Core subsystems and their responsibilities/dependencies.
- **Shared coordinates for downstream sweeps**: live entrypoints (routes, jobs, CLIs, public exports), canonical data/state stores & shared caches/buses, and rough module mass (so reachability and multi-source reconciliation subagents share one repo-wide map).
- High-risk boundaries: external entrypoints, auth/permissions, money/billing/data mutation paths, shared core libraries (high fan-in), and high-churn modules.
- **1–3 critical end-to-end user journeys** (e.g. auth/login, checkout/billing, core read/write pipeline) that cross subsystem boundaries.

## 3. Risk-Weighted Coverage Budget

Define explicit scope before dispatching reviewers (avoid arbitrary percentage sampling):
1. **Tier 1 (Must cover)**: entrypoints, auth/security boundaries, core data-mutation/business paths, and high-churn hotspots.
2. **Tier 2 (Cover in `deep` or within budget)**: secondary subsystems, background jobs, integration adapters, test infrastructure, build/release config.
3. **Explicitly Excluded**: vendor/generated code, archived modules, or out-of-budget subsystems—every exclusion MUST be logged under `Coverage` with its reason. Low-churn/cold areas may be skipped for deep line-by-line review, but MUST still undergo the lightweight reachability & deletability sweep below so dead or bloated cold zones are not blindly hidden.

## 4. Parallel Subsystem, End-to-End Journey & Cross-Cutting Audit

Cap concurrent subagents (default **max 4–5 concurrent reviewers**; batch larger repos if needed):
- **Subsystem reviewers**: one read-only subagent per in-budget subsystem, receiving the shared Architecture Summary, its subsystem scope, and [review-rubric.md](./review-rubric.md). Keep Peer Sweep scoped **within each subsystem** (do not repeat N full-repo scans).
- **End-to-end journey reviewer(s)**: trace the selected 1–3 critical user journeys across subsystem seams so cross-module contract/state bugs are owned explicitly.
- **Cross-cutting sweep** (dedicated subagent, or folded into reconciliation for small repos):
  - Auth & authorization enforcement
  - Configuration, secrets, pre-flight validation & safe defaults
  - Diagnostics, observability, sensitive-action accountability (where applicable) & PII exposure
  - Data consistency, transactions & migrations
  - Error handling, resilience bounds, runtime lifecycle & operational recovery
  - Single source of truth, real-user contract consistency & doc-to-code drift (UI, API, CLI)
  - Reachability, deletability & bloat mass (entrypoint-outward dead/test-only islands, collapsible indirection layers, superseded duplicate capabilities, copy-pasted sibling flows missing shared abstractions, and high-churn symptom-patch magnets)
  - Test health & CI/release safety

## 5. Evidence-Backed Risk Rating Scale

Do **NOT** emit uncalibrated numeric scores (e.g., `7/10`). Rate each applicable dimension using **4 risk levels + 1 coverage state** (one dimension per row; every rated row MUST cite at least one `file:line` anchor):
- **Healthy (`健康`)** — thoroughly covered at the active depth tier with direct `file:line` evidence and no material risks found (if coverage is partial, use `Watch` or `Not Covered`)
- **Watch (`关注`)** — minor gaps, localized debt, or partial coverage; manageable
- **At Risk (`高风险`)** — confirmed P1/structural issues or systemic gaps affecting reliability/maintainability
- **Critical (`阻塞`)** — confirmed P0 correctness, security, or data-integrity risks
- **Coverage state — Not Covered (`未覆盖`)** — mandatory whenever a dimension has no direct `file:line` evidence (never guess a rating)

Dimensions (one row each): Architecture, Correctness, Security, Data & State, Performance, Testing, Operability/Release, and UI/UX (mark `Not Covered` if no UI exists).

- Reviewers return the `project`-mode internal blocks defined in [review-rubric.md](./review-rubric.md): unified findings, `Internal Risk Profile`, and `Coverage` (including `Depth` and `Journeys`).
- The parent session formats all user-facing sections (including `风险总览`, `建议整改路线图`, and `覆盖情况`) strictly through [user-report-format.md](./user-report-format.md).

## 6. Closing Action

The `project` audit itself is **strictly read-only**—never edit files during review and never offer an unrestricted repo-wide `all` bulk-edit shortcut. Use the `project`-mode closing prompt from [user-report-format.md](./user-report-format.md); if the user explicitly approves targeted follow-up fixes by ID or `p0`, apply them strictly under the shared post-approval edit guardrails in [SKILL.md](../SKILL.md) (including dirty-working-tree checks, external-contract deletion protection, and incremental batching for `4+` fixes).
