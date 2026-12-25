---
name: strict-review
disable-model-invocation: true
description: >-
  Manual-only comprehensive engineering & design audit across three first-class modes:
  feature (end-to-end feature audit), project (whole-repo architecture & risk audit),
  and change (diff/commit/branch review). Run ONLY on explicit invocation
  (/strict-review, $strict-review, /skill:strict-review). Never auto-invoke.
---

# Strict Review

Look past "works on the surface" illusions from the perspectives of **real users** (end users, API/CLI callers, operators) and **frontline operations** (on-call engineers, maintainers). Perform a strictly read-only, architecture-first audit to uncover all structural flaws that break **actual correctness**, create **usage or governance friction**, or **drag down system evolution**—across functional logic, state/concurrency/resilience, data structures/algorithms, frontline operability/governance, real-user experience (UI/API/CLI), and unjustified bloat—with explicit coverage accounting and falsification gates. Never judge code in isolation or rubber-stamp reviewer findings.

Single-ownership contract across files:
- `SKILL.md` (this file) — routing, orchestration, dispatch, and shared post-approval edit guardrails.
- [references/review-rubric.md](./references/review-rubric.md) — mode-agnostic audit criteria, severities, and internal findings schema.
- [references/user-report-format.md](./references/user-report-format.md) — user-facing rewrite gate, templates, and bilingual closing prompts.
- `references/cross-model.md` — cross-model preflight, read-only runner isolation, and temp artifact cleanup.
- Mode playbooks (`feature-review.md` / `project-review.md` / `change-review.md`) — discovery, partitioning, and mode-specific focus.

## 1. Resolve Review Mode & Scope

Three first-class review modes (ordered by typical frequency):

| Mode | When to use | Typical input | Playbook |
| --- | --- | --- | --- |
| `feature` | Audit an existing feature end-to-end | Feature name/description, optional path/entrypoint & focus | [references/feature-review.md](./references/feature-review.md) |
| `project` | Audit a whole repo or major application | Project path, optional focus & depth (`quick`/`deep`) | [references/project-review.md](./references/project-review.md) |
| `change` | Audit staged/working-tree changes, commit, branch, or PR | `--staged`, `sha`, `ref...HEAD`, `..`, PR/MR ref, or dirty tree | [references/change-review.md](./references/change-review.md) |

**Intent-first routing** (natural language is first-class; explicit subcommands and flags are optional shortcuts):
- **Flag scoping & parse order**: global flags (`--cross`/`cross`, `--ui`/`ui`, `--terse`/`terse`) apply to any mode; depth flags (`--quick`/`quick`, `--deep`/`deep`) are **`project`-only** (ignored/noted if passed to other modes). First check whether the first token is an explicit leading subcommand (`feature`, `project`, `change`, excluding branch wording such as `feature 分支` / `feature branch`, which routes to `change`). Honor `--`-prefixed flags anywhere; treat bare-word flags (`cross`, `ui`, `terse`, and `project`-only `quick`/`deep`) as flags **ONLY** when they appear as standalone option tokens outside natural-language feature phrases (e.g., leading/trailing option positions, never stripping `quick`/`deep` outside `project` mode or stripping a sole target such as `feature ui` / `审一下 UI`; ask one short question if intent is ambiguous).
- Otherwise, route by **user intent & concrete signals**:
  - Whole-repo / overall-project intent (e.g. "审一下整个项目", "整体架构体检") -> `project`
  - Staged/working-tree/diff/commit/branch/PR intent (e.g. "审一下暂存区", "审一下刚才的改动", "审 dev 分支") or Git ref, SHA, range (`..` / `...`), `--staged`, PR/MR ref -> `change`
  - Specific feature/module/flow intent (e.g. "审一下多屏同看均价", "查查登录和鉴权链路") -> `feature`
  - **Mixed-signal tie-breaker**: when change/diff/branch intent is combined with a specific module/path (e.g. "审一下登录模块刚才的改动"), route to `change` scoped to that module/path unless the user asks for an end-to-end feature audit.
  - **Bare subdirectory/file path with no intent text**: check if that path has uncommitted Git changes. If clean -> `feature`; if dirty -> ask one short question (*"该路径存在未提交改动：按 `change` 只审本次改动，还是按 `feature` 审整个模块？"*).
  - **No arguments, flag-only invocations** (e.g. `/strict-review cross`, `/strict-review ui`, `/strict-review terse`), or a **bare repo root** (`.` / project path with no intent text) -> **do NOT silently default to `git diff`**. Ask one short question to pick the mode (noting uncommitted changes if present, e.g., *"检测到当前有未提交改动：按 `change` 审当前改动，还是指定 `feature <功能>` / `project <路径>`？"*).

Load the selected mode's playbook and run its discovery/scoping steps strictly read-only before dispatching reviewers.

## 2. Dispatch Clean-Context Review

- **Default Runner (lean subagent, no external CLI overhead)**:
  - Partition according to the active mode playbook (vertical flow/invariant slices for `feature`, risk-weighted subsystems + end-to-end journeys + cross-cutting sweep for `project`, single or subsystem slices for `change`).
  - Spawn read-only subagent(s) with NO authoring history, passing the mode's scope packet (`feature`: Feature Map + flow slice; `project`: Architecture Summary + depth tier + selected 1–3 end-to-end journeys + reviewer role [`subsystem owner` / `journey owner` / `cross-cutting`]; `change`: `Baseline` [resolved `<base>` / `<tip>` and exact diff/PR command] + exact diff & untracked list), supporting signals, [references/review-rubric.md](./references/review-rubric.md), and the active mode playbook.
  - Instruct reviewers to return **mode-appropriate internal evidence** using the rubric's schema (`change`: findings + `Coverage`; `feature`: findings + `Feature Map Updates` + `Coverage`; `project`: findings + `Internal Risk Profile` + `Coverage`); the parent session owns the user-facing rewrite.
  - **Fallback when runtime has no subagents**: execute in one read-only pass with explicit scope degradation—`project` degrades to `degraded quick (journeys skipped)` (Tier 1 + cross-cutting sweep only); `feature` degrades to the single highest-risk flow; `change` runs normally—then record the degraded scope explicitly under `Coverage` and rewrite through [references/user-report-format.md](./references/user-report-format.md).
- **Cross-Model Runner (ONLY when user asks for `cross` or names another model/agent)**:
  - Load [references/cross-model.md](./references/cross-model.md) on demand and follow its preflight, read-only runner, temp-file cleanup, and no-silent-fallback rules.

## 3. Optional Visual UI/UX Check

Audit UI files statically by default. Only when the user passes `ui` (or layout cannot be verified from code): check/ask for an already-running local URL (do not leave background daemons running); in `cross` + `ui`, capture screenshots in the parent session first and pass image paths to the reviewer; if no live server or browser tool is available, mark visual checks `[Needs Runtime Check]`.

## 4. Reconcile, Rewrite & Post-Approval Guardrails

1. **Reconcile (strictly read-only)**: Reviewer output is **evidence, not verdict**. Do **NOT** edit files during review. Re-verify each candidate against actual source code (using the **audited snapshot** via `git show <tip>:<path>` / `git show :<path>` whenever a `change` target differs from disk); **synthesize across slices** (promote recurring local `P1` symptoms across subsystems/flows into one unified root-cause `P0` or `ARCH` when they share an architectural failure); resolve multi-reviewer or cross-model disagreements by re-falsifying against source/runtime evidence (never average or blindly defer); merge shared root causes and prune low-signal nitpicks; assign globally unique IDs (`P0-1`, `P1-1`, `P2-1`, `SPEC-1`, `ARCH-1`, `DEBT-1`); and reconcile `Coverage` across all slices.
2. **Rewrite for the user**: Load [references/user-report-format.md](./references/user-report-format.md) and apply its **Mandatory Rewrite Gate**, mode-aware template, Final Checklist, and language-matched **Closing Prompt**. Never paste the internal rubric schema into user-facing output.
3. **Shared post-approval edit guardrails** (applies to ALL modes after explicit user approval — `change`, `feature`, and explicit ID-scoped / `p0` follow-up fixes after a `project` audit):
   - Bulk/severity commands (`all`, `p0`, `p1`, `skip <id>, apply rest`) cover **confirmed `P0` + `P1` ONLY**—never include `P2`, `SPEC`, `ARCH`, or unverified `[Needs Runtime Check]` items (must verify at runtime or confirm explicitly by ID first). `all` applies to `change` and `feature` only (`project` mode never offers an unrestricted repo-wide `all`; follow-up fixes in `project` mode require explicit IDs or `p0`).
   - Apply ONLY explicitly approved, source-confirmed edits.
   - **`confirm SPEC-<n>` handling**: reclassify `SPEC-<n>` against the user's answer (confirmed defect vs. intended behavior/close), and ALWAYS require explicit edit approval before modifying files (in `project` mode, default to updating the assessment/checklist unless the user explicitly approves a targeted edit by ID).
   - **Working-tree & checkout safety**:
     - In `feature` and `project` modes, before applying edits to a dirty working tree, warn the user and suggest a clean worktree/branch or stash so fixes do not mix with unrelated uncommitted changes.
     - In `change` mode, before applying edits for a non-working-tree target (non-checked-out named branch, historical commit/range, or PR/MR), verify BOTH that `git rev-parse HEAD` matches the exact audited `<tip>` SHA **and** that the working tree is clean (refuse or prompt to switch/create a worktree, or confirm follow-up commit intent if mismatched/dirty, rather than editing the wrong revision); when the audited target was `--staged`, warn if unstaged edits exist before editing, and after edits land in the working tree remind the user to re-stage (`git add`) them before committing.
   - Never auto-delete `Needs human check (external contract)` items under ANY bulk/severity command (`all`, `p1`, `skip ..., apply rest`) without explicit per-ID confirmation.
   - **Anti-regression edit discipline**:
     - **Pre-edit baseline**: before editing, confirm or run the baseline status of directly relevant tests/checks so pre-existing failures are never confused with fix-induced regressions.
     - **Minimal diff radius**: keep every edit strictly scoped to the approved finding IDs—never opportunistically refactor unapproved code, widen signatures, or delete unrelated guards. For large batches (`4+` approved fixes), apply and verify incrementally by logical group rather than in one giant unverified sweep.
     - **Post-fix verification & diff self-check**: after applying edits, run directly relevant tests (including neighboring regression suites, not just one isolated new test), typechecks, and linters, then inspect the `git diff` of your own fixes to confirm no unintended changes or fix-induced regressions slipped in.
