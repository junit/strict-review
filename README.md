# Strict Review

[English](./README.md) | [简体中文](./README.zh-CN.md)

[![CI](https://github.com/junit/strict-review/actions/workflows/ci.yml/badge.svg)](https://github.com/junit/strict-review/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)

> **Architecture-first, evidence-backed code and design audits for AI coding agents — with explicit coverage accounting, falsification gates, and plain-language reports.**

`strict-review` is a manual-only [Agent Skill](https://agentskills.io) that turns your coding agent into a disciplined, read-only engineering auditor across three first-class modes: **`feature`**, **`project`**, and **`change`**.

It works across Claude Code, OpenAI Codex, Pi, Factory, Antigravity (AGY), Warp/Oz, and any runtime that reads `~/.agents/skills`.

---

## Why Strict Review?

Generic "review my code" prompts tend to nitpick style, miss cross-layer bugs, hallucinate framework behavior, silently skip large diffs, or start editing files before you agree.

`strict-review` enforces a structured audit pipeline:

- **Manual-only safety**: Configured with `disable-model-invocation: true` (`SKILL.md`) and `allow_implicit_invocation: false` (`agents/openai.yaml`) so it never hijacks regular coding turns.
- **Read-only, real-user & frontline-ops stance**: Looks past "works on the surface" illusions from the perspectives of real users and on-call engineers to uncover defects that break actual correctness, create usage or governance friction, or structurally drag down evolution.
- **Clean-context, read-only review**: Spawns read-only reviewer subagents with no authoring history—or optionally dispatches an opposite model family (`--cross`) in a hardened read-only runner (Claude `--tools` allowlist + `--setting-sources user`; Codex MCP/web-search/memory/rules isolation) with preflight checks, no silent fallback, and audited-snapshot verification for non-working-tree diffs.
- **4-phase, 4-lens MECE rubric**:
  1. **Architectural & Contract Baseline** — trace callers, contracts, ADRs, and sibling precedents before judging lines.
  2. **Four Orthogonal Lenses** — (1) Correctness, State, Resilience & Security (implicit state machines, partial failure, multi-source reconciliation, amplification); (2) Architecture, Data Models, Algorithms, Operability & Governance (causal chains, missing/wrong abstractions, single source of truth); (3) Necessity, Illusion-of-Working & Verification Quality (live-entrypoint reachability, indirection collapse); (4) Code Clarity & Real-User Friction (UI, API, CLI & Workflows).
  3. **Peer Sweep** — search sibling modules for systemic issues (plus asymmetric changes in `change` mode) while keeping untouched pre-existing locations isolated in `DEBT`.
  4. **Falsification Gate** — actively try to disprove every candidate defect with **Scope-fit & signal discipline** (dropping textbook checklist noise irrelevant to the target's runtime model); tag findings as static-trace verified, runtime verified, or needs runtime check (unverified findings can never be rated `P0`); separate unconfirmed business rules (`SPEC`) from clear technical bugs.
- **Mandatory Plain-Language Rewrite Gate**: Internal evidence stays internal (including cross-slice root-cause synthesis and plain-language deletion-safety checks). User-facing reports lead with a conclusion card, a 5-second overview table, concise 3-layer finding blocks, and an honest `Coverage` footer (in Chinese or English, matching your language).
- **Post-Approval Edit Guardrails**: Never edits files during review. After approval, bulk commands (`all`, `p0`, `p1`, `skip ..., apply rest`) apply confirmed `P0` + `P1` only—excluding `P2`, `SPEC`, `ARCH`, `[Needs Runtime Check]` items, and `Needs human check (external contract)` deletions. `change` verifies exact audited `<tip>` SHA + clean tree and reminds you to re-stage `--staged` edits; `project` audits stay read-only with optional explicit ID-scoped / `p0` follow-up fixes under the same guardrails (no repo-wide `all`).

---

## Three First-Class Modes

| Mode | When to use | Typical targets |
| :--- | :--- | :--- |
| **`feature`** | Audit an existing feature end-to-end (with or without a Git diff) | Feature name, behavior description, entrypoint, or module directory |
| **`project`** | Whole-repo architectural health check, risk profile, and remediation roadmap (read-only audit; optional ID-scoped follow-up fixes) | Repo path, optional focus, and depth (`--quick` / `--deep`) |
| **`change`** | Pre-commit / pre-merge audit of concrete diffs | `--staged`, dirty working tree, commit SHA, `ref...HEAD`, `a..b`, named branch, or PR/MR ref |

Natural-language intent routing is first-class; explicit subcommands and flags are optional shortcuts. Empty or ambiguous invocations ask one short clarifying question instead of silently defaulting to `git diff`.

---

## Installation

### Option 1: Clone and link with `manage.sh` (recommended)

```bash
git clone https://github.com/junit/strict-review.git
bash strict-review/manage.sh install
```

Check status or uninstall cleanly:

```bash
bash strict-review/manage.sh status
bash strict-review/manage.sh uninstall
```

Target specific runtimes or replace an existing foreign symlink:

```bash
bash strict-review/manage.sh install --runtime agents,claude
bash strict-review/manage.sh install --runtime claude --force
```

#### Supported Runtimes

| Runtime key | Default target path | Notes |
| :--- | :--- | :--- |
| `agents` | `~/.agents/skills/strict-review` | Shared skill store (Codex, Antigravity/AGY, Warp/Oz, etc.) |
| `claude` | `~/.claude/skills/strict-review` | Claude Code |
| `pi` | `~/.pi/agent/skills/strict-review` | Pi |
| `factory` | `~/.factory/skills/strict-review` | Factory |

`manage.sh` is safe by default: it refuses to overwrite real directories, regular files, or symlinks pointing elsewhere (unless `--force` is passed), and `uninstall` only removes symlinks managed by this repository. Custom paths can be overridden via `STRICT_REVIEW_AGENTS_SKILLS`, `STRICT_REVIEW_CLAUDE_SKILLS`, `STRICT_REVIEW_PI_SKILLS`, and `STRICT_REVIEW_FACTORY_SKILLS`.

### Option 2: Install via `skills` CLI

```bash
npx skills add junit/strict-review
```

---

## Usage

Invoke explicitly with your runtime's skill syntax (`/strict-review`, `$strict-review`, or `/skill:strict-review`):

```text
# Feature mode — end-to-end audit of a feature or module
/strict-review feature auth and session refresh
/strict-review audit the checkout flow in src/checkout

# Project mode — read-only architectural & risk audit
/strict-review project . --quick
/strict-review project . --deep

# Change mode — staged diff, working tree, branch, commit, or PR
/strict-review change --staged
/strict-review change origin/main...HEAD
/strict-review review PR #42
```

### Flags

| Flag | Scope | Effect |
| :--- | :--- | :--- |
| `--cross` / `cross` | Global | Run cross-model adversarial review using an opposite model family (`claude` / `codex` read-only runners) |
| `--ui` / `ui` | Global | Include live visual UI/UX inspection (attaches screenshots in `--cross` + `--ui` mode) |
| `--terse` / `terse` | Global | Output compact report: conclusion card, overview table, one-line coverage, and closing menu |
| `--quick` / `quick` | `project` only | Tier 1 hotspots + 1–2 end-to-end user journeys + cross-cutting sweep |
| `--deep` / `deep` | `project` only | Tier 1 + Tier 2 subsystems + 2–3 end-to-end user journeys + cross-cutting sweep |

### Post-Review Commands

Every report ends with a concise, mode-aware command menu so you control what happens next:

- `all` — apply all confirmed `P0` (blocker) + `P1` (should-fix) items (`change` and `feature` modes only; excludes `P2`, `ARCH`, `SPEC`, `[Needs Runtime Check]` items, and external-contract deletions)
- `fix P0-1, P1-2` / `p0` / `p1` / `skip P1-2, apply rest` — apply targeted fixes by explicit ID or severity (same exclusions apply; `project` mode supports explicit IDs and `p0` only, no repo-wide `all`)
- `apply ARCH-1` — explicitly approve a structural refactor
- `confirm SPEC-1: <expected rule>` — clarify business expectations before any code changes
- `tests` — add missing regression tests only (`feature` mode)
- `checklist` — export an actionable remediation checklist (`feature` and `project` modes)

---

## Repository Structure

Each file owns a single responsibility to prevent prompt drift:

```text
strict-review/
├── SKILL.md                          # Routing, orchestration, dispatch & post-approval edit guardrails
├── agents/
│   └── openai.yaml                   # Explicit-invocation metadata for Codex / OpenAI skill runtimes
├── references/
│   ├── review-rubric.md              # 4-phase, 4-lens MECE rubric, severities & internal evidence schema
│   ├── user-report-format.md         # Plain-language rewrite gate, ZH/EN templates & closing prompts
│   ├── feature-review.md             # Feature mode discovery, Feature Map & vertical flow partitioning
│   ├── project-review.md             # Project mode risk-weighted budget, journeys & Risk Profile
│   ├── change-review.md              # Change mode diff/base resolution & hunk discipline
│   └── cross-model.md                # Cross-model preflight, read-only runners & temp-file cleanup
├── manage.sh                         # Portable Bash 3.2+ symlink installer/uninstaller/status CLI
└── tests/
    ├── manage.test.sh                # Regression test suite for manage.sh
    └── validate-skill.py             # Strict metadata & Markdown link validator
```

---

## Development & Testing

```bash
bash -n manage.sh tests/manage.test.sh
bash tests/manage.test.sh
shellcheck manage.sh tests/manage.test.sh
python3 tests/validate-skill.py --self-test
python3 tests/validate-skill.py
```

See [CONTRIBUTING.md](./CONTRIBUTING.md) for contribution guidelines.

## License

[MIT](./LICENSE)
