# Contributing to Strict Review

Thanks for your interest in improving `strict-review`.

## Design Contract

Keep the single-ownership structure across files intact instead of duplicating rules:

- `SKILL.md` — intent-first mode routing, orchestration, subagent/cross-model dispatch, and shared post-approval edit guardrails.
- `agents/openai.yaml` — runtime metadata and explicit-invocation policy (`allow_implicit_invocation: false`).
- `references/review-rubric.md` — mode-agnostic 4-phase, 4-lens rubric, severity definitions, falsification gate, and internal findings schema.
- `references/user-report-format.md` — mandatory plain-language rewrite gate, Chinese/English report templates, and closing prompts.
- `references/feature-review.md`, `references/project-review.md`, `references/change-review.md` — mode-specific discovery, partitioning, and audit focus.
- `references/cross-model.md` — read-only cross-model adversarial review runner configuration and preflight rules.
- `manage.sh` — symlink installer/uninstaller/status manager across supported skill runtimes.
- `tests/validate-skill.py` — strict frontmatter/YAML metadata and relative Markdown link validator (with `--self-test`).

## Guidelines

1. **Preserve manual-only safety**: keep `disable-model-invocation: true` in `SKILL.md` and `allow_implicit_invocation: false` in `agents/openai.yaml`.
2. **Preserve read-only review discipline**: review phases must never mutate tracked files or silently fall back to writable runners.
3. **Keep `manage.sh` portable**: target Bash 3.2+ (macOS default `/bin/bash`) as well as GNU Bash on Linux, with zero `shellcheck` warnings.
4. **Sanitize examples**: never include private repository paths, credentials, internal hostnames, or proprietary product details in examples or tests.

## Verification Before Opening a PR

Run the test suite and lint checks locally:

```bash
# On macOS, use /bin/bash for the first two commands to test stock Bash 3.2 directly
bash -n manage.sh tests/manage.test.sh
bash tests/manage.test.sh
shellcheck manage.sh tests/manage.test.sh
python3 tests/validate-skill.py --self-test
python3 tests/validate-skill.py
```

Ensure all relative Markdown links across `SKILL.md`, `README*.md`, and `references/*.md` resolve within the repository.
