# Change Review Playbook (`change` mode)

Use when auditing staged changes, working-tree changes, a commit, a branch range, or a PR/MR before commit or merge.

## 1. Resolve Target Diff, Tip, Base & Supporting Signals

- **Five explicit target shapes** (always record `Baseline` — resolved `<base>`, `<tip>`, and exact command — under `Coverage`):
  1. **Staged only** (`--staged` or "只审暂存区") -> `git diff --cached` ONLY (exclude unstaged edits and untracked files unless explicitly requested).
  2. **Working tree only** ("只审工作区 / 刚才未提交的改动") -> `git diff HEAD` + `git ls-files --others --exclude-standard` (or `git diff --cached` + untracked if `HEAD` is unborn), excluding prior branch commits.
  3. **Branch** (current feature branch or named branch `<branch>`) -> verify `<branch>` exists (`git rev-parse --verify <branch>`), check whether it is the currently checked-out branch via `git symbolic-ref --short -q HEAD` (never SHA equality against `HEAD`), then resolve `<base>`:
     - Non-checked-out named branch (`<branch>` != active branch, or detached `HEAD`): audit ONLY `git diff <base>...<branch>`—**do NOT mix the current working tree's uncommitted or untracked files** (to review uncommitted edits on another branch, switch to it or inspect its worktree).
     - Active checked-out branch (`<branch>` == active branch):
       - Dirty feature branch -> compute `mb="$(git merge-base <base> HEAD)"` and verify it succeeds (if unrelated history / empty merge-base, ask or diff per-commit instead of running `git diff ""`), then audit `git diff "$mb"` + `git ls-files --others --exclude-standard` (avoids overlapping committed + working-tree hunks).
       - Clean feature branch -> `git diff <base>...HEAD`.
  4. **Commit or range** -> single commit (`git show <sha>`), three-dot range (`git diff <ref>...<tip>`), or two-dot range (`git diff <ref1>..<ref2>`).
  5. **PR / MR ref** -> `gh pr diff <ref>` / `glab mr diff <ref>` (read-only); if falling back to local `git diff <base>...<pr-head>`, first verify `<pr-head>` exists locally (or ask the user to fetch/confirm it) and **never** substitute the local checkout's `HEAD`.
- **Bare `change` default** (when user invokes `change` with no ref/flag, or confirms *"按 `change` 审当前改动"*): dirty default branch -> Shape 2 (`git diff HEAD` + untracked); dirty feature branch -> Shape 3 (`git diff "$mb"` + untracked, stated explicitly in `Baseline`); clean feature branch -> Shape 3 (`git diff <base>...HEAD`); clean default branch -> `git show HEAD` (or ask if ambiguous).
- **Base resolution order** (for branch or PR/MR comparisons):
  1. User-specified base ref/branch
  2. Target branch name's upstream tracking ref (`<branch>@{upstream}`, using the branch name—never a commit SHA) ONLY when it tracks a **different integration branch** (never `origin/<same-branch>`, which would silently drop already-pushed commits on that branch)
  3. Repository default branch (`git symbolic-ref refs/remotes/origin/HEAD`, falling back to `main` then `master`), **never** choosing a `<base>` that resolves to the same branch/ref as the target `<branch>` (if `origin/HEAD` is unset and target is `main`/`master`, check `origin/<branch>` when it differs, else fall through to Step 4 or single-branch fallback `git show HEAD`)
  4. If still ambiguous, ask one short question before diffing.
- **Path scoping**: when explicit paths/modules are provided alongside change intent, scope **both** the resolved diff command (`git diff ... -- <paths>`) **and** untracked listing (`git ls-files --others --exclude-standard -- <paths>`).
- **Non-Git / clean single-branch fallback**: clean single-branch repo -> `git show HEAD`; non-Git -> explicit or recently modified files.
- **Supporting signals** (strictly read-only; no auto-fix, file-mutating, or cache-writing flags like incremental build caches):
  - `git diff --stat`, changed/untracked file list (note UI/view/layout/styling files)
  - Named downstream repos/logs, repo guidelines/design docs/ADRs/build configs
  - Observed check status and a 1–2 line factual goal
- **Truncation guard**: If any diff output truncates, inspect per-file (`git diff ... -- <file>`) or record remaining gaps under `Coverage`.

## 2. Partition & Dispatch

- **Focused / modest change**: spawn **1 read-only subagent** with NO authoring history, passing exact diff/untracked scope, supporting signals, and [review-rubric.md](./review-rubric.md).
- **Large / multi-subsystem change**: partition by **subsystem or file group** (sharing a brief Phase 1 contract summary so neither repeats the whole diff); spawn parallel read-only subagents only when disjoint slices reduce per-agent context.

## 3. Change-Specific Audit Focus

Apply all 4 phases and 4 lenses in [review-rubric.md](./review-rubric.md), with diff-specific discipline:
- **Audited-snapshot reading**: Whenever `<tip>` differs from the active working tree on disk (`--staged` with unstaged edits, non-checked-out `<branch>`, commit/range, or PR/MR), reviewers and parent reconciliation MUST inspect surrounding code and callers from the audited snapshot (`git show <tip>:<path>` / `git grep ... <tip>`, `git show :<path>` for `--staged`, or a temporary read-only `git worktree`)—never silently from mismatched disk files. For remote PR/MR diffs whose `<pr-head>` is not fetched locally, record surrounding-file verification as partial under `Coverage`.
- Formulate the expected contract shape **before judging hunks or diff lines**.
- Check **asymmetric changes**: whenever a diff alters one side of a paired contract or lifecycle, verify the other side—write vs. read/cache invalidation, producer vs. consumer, forward path vs. rollback/replay/jobs, and rolling-deploy coexistence with prior versions.
- Check **unjustified bloat & symptom-patch accretion** introduced by the change (unreferenced compatibility shims, collapsible pass-through wrappers, speculative abstractions, copy-pasted sibling logic that should share an abstraction, or new band-aids/special-case workarounds piled onto an already-flawed core—when the diff itself is patching around a broken design, raise `ARCH` to fix the core instead of merely polishing the workaround).
- In **Phase 3 (Peer Sweep)**: keep only **contract-impacted or newly introduced** siblings in P0/P1; put untouched historical locations into `DEBT` (pre-existing, out-of-scope) so they are never mixed into diff edits.

## 4. Closing Action

Use the `change`-mode closing prompt from [user-report-format.md](./user-report-format.md) whenever findings exist (`P0`, `P1`, `ARCH`, or `SPEC`-only confirmation), and apply approved edits under the shared post-approval guardrails in [SKILL.md](../SKILL.md).
