# Cross-Model Adversarial Review (Cross-Model Runner)

Use ONLY when the user explicitly requests `cross` or names another reviewer agent/model. Works with any review mode (`feature`, `project`, or `change`).

## 1. Select & Pin Different Active Model Family
Select by **active model family**, not wrapper CLI name, or honor the agent/model explicitly named by the user:
- **Default pairing (when unspecified)**: GPT-family -> **Claude runner** (preferring flagship Claude, else Gemini); non-GPT (Claude / Gemini / DeepSeek) -> **Codex runner** (flagship GPT).
- **Explicit pinning**: Inspect the target CLI's active config or model catalog and explicitly pin `--model` / `-m` to the strongest reasoning flagship from the opposite family (avoid lightweight `flash`/`mini`/`lite` variants) so defaults never route back to the same family or a weak model.
- **Sandbox constraint**: Never substitute writable wrappers lacking read-only enforcement (e.g., `agy -p`); use a read-only runner or OS-level read-only sandbox (or gateway-backed `--model` routing via the restricted Claude runner below when targeting Gemini/Claude).

## 2. Build Safe Self-Contained Prompt
Create `SPEC_FILE=$(mktemp "${TMPDIR:-/tmp}/strict-review.XXXXXX")`.
- **Single-shell synchronous runs (Claude / Codex)**: register `trap 'rm -f -- "$SPEC_FILE"; [[ -n "${SCREENSHOT_DIR:-}" ]] && rm -rf -- "$SCREENSHOT_DIR"; [[ -n "${WORKTREE_DIR:-}" ]] && git worktree remove --force "$WORKTREE_DIR" 2>/dev/null || true' EXIT` immediately after `mktemp` so sensitive diffs/code/screenshots/temp worktrees never linger on error, timeout, or interrupt.
- **Multi-tool-call (`cross` + `ui` screenshot capture before shell dispatch) & async runs (Orca)**: do **NOT** put an `EXIT` trap on the `mktemp` step (it would delete `$SCREENSHOT_DIR`/`$SPEC_FILE` before the runner reads them). Instead, explicitly remove `$SPEC_FILE`, `rm -rf -- "$SCREENSHOT_DIR"`, and any temporary `$WORKTREE_DIR` on preflight failure, runner completion, `worker_done`, timeout (`agent_readiness`), or abort.

Include ONLY:
- Read-only reviewer constraint ("Do NOT modify any files.")
- Active review mode (`feature` | `project` | `change`) and its mode-specific scope packet:
  - `feature`: Feature Map (including shared state & implicit triggers when present), expected behavior anchors (or "no spec found"), assigned flow/slice, and focus areas
  - `project`: Architecture Summary (including live entrypoints, canonical stores, and module mass), depth tier (`quick`/`deep`), selected 1–3 end-to-end user journeys, reviewer role (`subsystem owner` / `journey owner` / `cross-cutting sweep`), assigned scope, and explicit exclusions
  - `change`: `Baseline` (resolved `<base>` / `<tip>` and exact diff/PR command), exact diff/stat/log output (pre-injected for runners without Bash access), **explicit untracked file list/contents**, supporting signals, and 1–2 line factual goal (omit authoring justifications). When `<tip>` differs from the working tree on disk (or `--staged` has unstaged edits), either run against a temporary read-only `git worktree` (cleaned up on exit) or pre-inject target-snapshot file/caller slices into `$SPEC_FILE` so Bash-less runners never read mismatched working-tree files.
- Attached screenshot paths (if `ui`)
- Full contents of [review-rubric.md](./review-rubric.md) plus the active mode playbook (`feature-review.md` / `project-review.md` / `change-review.md`)
- A reminder that the reviewer returns **internal findings + Coverage + mode-specific internal additions only** (resolved Feature Map node statuses for `feature`; internal Risk Profile with `file:line` evidence for `project`); the parent session rewrites them through [user-report-format.md](./user-report-format.md)

**Never inline-quote prompts containing diffs or code in shell commands.** Pass via `$SPEC_FILE`/stdin so quotes, `$()`, and backticks stay inert.

## 3. Preflight & Dispatch (No Silent Fallback)
Before invoking, check `which <cli>` and run a token-free readiness check: `--version` plus auth/gateway reachability (`codex login status` for ChatGPT-backed Codex; `claude auth status` or a quick HTTP check on configured `ANTHROPIC_BASE_URL` / `openai_base_url` when custom gateways are set). **If missing, unreachable, unauthenticated, timed out, or errored, report the exact failure and let the user choose**—never fall back silently to single-model review.

Lightest read-only, non-persistent runners:
- **Claude** (strictly read-only tools — do **NOT** grant `Bash(git:*)` or `Bash(rg:*)` under `dontAsk` without an OS-level read-only sandbox, since `git` allows mutating commands / `-c alias` shell execution and `rg --pre` allows arbitrary command execution; pre-inject git diff/stat/log outputs into `$SPEC_FILE` instead. Always pass `--tools "Read,Grep,Glob"` to remove all other built-in tools such as `PowerShell`/`WebFetch`/`Agent`, and `--setting-sources user` so `-p` ignores untrusted audited-repo `.claude/settings*.json`):
  ```bash
  claude -p --no-session-persistence --strict-mcp-config --disable-slash-commands \
    --setting-sources user --settings '{"disableAllHooks":true}' --model <target-model> \
    --tools "Read,Grep,Glob" --permission-mode dontAsk \
    --disallowedTools Bash,Edit,Write,NotebookEdit \
    --allowedTools "Read,Grep,Glob" < "$SPEC_FILE"
  ```
  *(Add `--add-dir <repo>` for named downstream repos outside cwd. For `ui` screenshots, save them into a dedicated `SCREENSHOT_DIR=$(mktemp -d)`, pass `--add-dir "$SCREENSHOT_DIR"`—never `--add-dir /tmp`—and remove `$SCREENSHOT_DIR` with `rm -rf` during cleanup.)*
- **Codex** (`-s read-only` only sandboxes shell commands, NOT MCP servers in trusted repos — isolate MCP via `--ignore-user-config` when env-backed auth suffices, or a dedicated MCP-free `-p <profile>` when custom `openai_base_url` in `config.toml` is required; fail closed and report at preflight if external MCP servers cannot be isolated):
  ```bash
  codex exec -s read-only --ephemeral --web-search disabled \
    --no-read-memories --ignore-rules --no-subagents \
    -m <target-model> - < "$SPEC_FILE"
  ```
  *(Add `--ignore-user-config` or `-p <mcp-free-profile>` per the MCP isolation rule above, `-i <screenshot>...` when attaching `ui` screenshots, and `--skip-git-repo-check` when outside a Git repo.)*
- **Orca (optional fallback only when inside Orca and tracked pane desired)**: Resolve `ORCA` per the `orchestration` skill (`ORCA_CLI_COMMAND` -> `orca`). Because `--worktree current` has **no OS read-only sandbox**, require either an isolated worktree or explicit user confirmation before dispatching against the live working tree; pass `--spec-file "$SPEC_FILE"`, **end your turn** so Orca wakes you with `worker_done` (never poll or auto-retry on `agent_readiness` timeout), and remove `$SPEC_FILE`, any `SCREENSHOT_DIR` (`rm -rf`), and any temporary worktree upon `worker_done` or on timeout/failure cleanup.
