#!/usr/bin/env python3
"""Validate strict-review skill metadata and relative Markdown links (stdlib only)."""

from __future__ import annotations

import pathlib
import re
import sys
import tempfile
from typing import Dict, List, Optional, Tuple


def parse_frontmatter(text: str) -> Tuple[Optional[Dict[str, str]], List[str]]:
    """Parse a top-of-file YAML frontmatter block strictly (flat scalars + folded blocks)."""
    errors: List[str] = []
    normalized = text.replace("\r\n", "\n")
    if not normalized.startswith("---\n"):
        return None, ["SKILL.md missing leading '---' YAML frontmatter opener"]

    lines = normalized.split("\n")
    end_idx = None
    for idx in range(1, len(lines)):
        if lines[idx] == "---":
            end_idx = idx
            break
    if end_idx is None:
        return None, ["SKILL.md missing closing '---' YAML frontmatter delimiter"]

    data: Dict[str, str] = {}
    current_key: Optional[str] = None
    block_lines: List[str] = []

    def flush_block() -> None:
        nonlocal current_key, block_lines
        if current_key is not None:
            data[current_key] = " ".join(part.strip() for part in block_lines if part.strip())
            current_key = None
            block_lines = []

    for line_no, line in enumerate(lines[1:end_idx], start=2):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if current_key is not None and (line.startswith(" ") or line.startswith("\t")):
            block_lines.append(stripped)
            continue
        flush_block()
        match = re.match(r"^([A-Za-z0-9_-]+):\s*(.*)$", line)
        if not match:
            errors.append(f"SKILL.md frontmatter malformed line {line_no}: {line!r}")
            continue
        key, raw_val = match.group(1), match.group(2).strip()
        if key in data:
            errors.append(f"SKILL.md frontmatter duplicate key: {key!r}")
            continue
        if raw_val in (">", ">-", "|", "|-"):
            current_key = key
            block_lines = []
        else:
            data[key] = raw_val.strip("\"'")

    flush_block()
    return data, errors


def parse_openai_yaml(text: str) -> Tuple[Dict[str, Dict[str, str]], List[str]]:
    """Parse agents/openai.yaml with strict two-level section tracking."""
    errors: List[str] = []
    sections: Dict[str, Dict[str, str]] = {}
    current_section: Optional[str] = None

    for line_no, line in enumerate(text.replace("\r\n", "\n").split("\n"), start=1):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if not line[0].isspace():
            match = re.match(r"^([A-Za-z0-9_-]+):\s*$", line)
            if not match:
                errors.append(f"agents/openai.yaml malformed top-level line {line_no}: {line!r}")
                continue
            sec = match.group(1)
            if sec in sections:
                errors.append(f"agents/openai.yaml duplicate section: {sec!r}")
                current_section = None
                continue
            sections[sec] = {}
            current_section = sec
        else:
            if current_section is None or not line.startswith("  "):
                errors.append(f"agents/openai.yaml malformed indented line {line_no}: {line!r}")
                continue
            match = re.match(r"^  ([A-Za-z0-9_-]+):\s*(.+?)\s*$", line)
            if not match:
                errors.append(f"agents/openai.yaml malformed entry line {line_no}: {line!r}")
                continue
            key, val = match.group(1), match.group(2).strip().strip("\"'")
            if key in sections[current_section]:
                errors.append(f"agents/openai.yaml duplicate key '{current_section}.{key}'")
                continue
            sections[current_section][key] = val

    return sections, errors


def strip_code(text: str) -> str:
    """Strip fenced code blocks (3+ backticks or tildes) and inline code spans."""
    out_lines: List[str] = []
    fence_char: Optional[str] = None
    fence_len = 0

    for line in text.replace("\r\n", "\n").splitlines():
        if fence_char is None:
            opener = re.match(r"^[ ]{0,3}(`{3,}|~{3,})", line)
            if opener:
                fence_char = opener.group(1)[0]
                fence_len = len(opener.group(1))
                continue
            out_lines.append(line)
        else:
            closer = re.match(rf"^[ ]{{0,3}}{re.escape(fence_char)}{{{fence_len},}}\s*$", line)
            if closer:
                fence_char = None
                fence_len = 0

    joined = "\n".join(out_lines)
    # Strip inline backtick code spans (handling single or multiple backticks)
    return re.sub(r"(`+)([^`]|(?<!`)\1(?!`))*?\1", "", joined)


def extract_link_targets(text: str) -> List[str]:
    """Extract Markdown link destinations, including nested image-link badges."""
    cleaned = strip_code(text)
    targets: List[str] = []

    def clean_dest(raw: str) -> str:
        raw = raw.strip()
        if raw.startswith("<"):
            end = raw.find(">")
            if end != -1:
                return raw[1:end].strip()
        # Strip optional title ("..." or '...') after destination
        match = re.match(r"""^(\S+)(?:\s+(?:"[^"]*"|'[^']*'))?$""", raw)
        return match.group(1) if match else raw

    # Nested badge links: [![alt](img-url)](link-target)
    badge_re = re.compile(r"\[!\[[^\]]*\]\([^)]+\)\]\(([^)]+)\)")
    for m in badge_re.finditer(cleaned):
        targets.append(clean_dest(m.group(1)))

    # Standard links (excluding image syntax ![...](...))
    std_re = re.compile(r"(?<!!)\[[^\[\]]+\]\(([^)]+)\)")
    for m in std_re.finditer(cleaned):
        targets.append(clean_dest(m.group(1)))

    return targets


def validate_repo(root: pathlib.Path) -> Tuple[List[str], int]:
    """Validate skill metadata and all relative Markdown links under root."""
    root = root.resolve()
    errors: List[str] = []

    skill_path = root / "SKILL.md"
    if not skill_path.exists():
        return ["Missing SKILL.md"], 0
    frontmatter, fm_errors = parse_frontmatter(skill_path.read_text(encoding="utf-8"))
    errors.extend(fm_errors)
    if frontmatter is not None:
        if frontmatter.get("name") != "strict-review":
            errors.append(f"SKILL.md frontmatter 'name' must be 'strict-review', got {frontmatter.get('name')!r}")
        if frontmatter.get("disable-model-invocation") != "true":
            errors.append("SKILL.md frontmatter 'disable-model-invocation' must be true")
        if not frontmatter.get("description", "").strip():
            errors.append("SKILL.md frontmatter 'description' must be non-empty")

    openai_path = root / "agents" / "openai.yaml"
    if not openai_path.exists():
        errors.append("Missing agents/openai.yaml")
    else:
        sections, yaml_errors = parse_openai_yaml(openai_path.read_text(encoding="utf-8"))
        errors.extend(yaml_errors)
        policy = sections.get("policy", {})
        interface = sections.get("interface", {})
        if policy.get("allow_implicit_invocation") != "false":
            errors.append("agents/openai.yaml must set policy.allow_implicit_invocation: false")
        if not interface.get("display_name", "").strip():
            errors.append("agents/openai.yaml must set non-empty interface.display_name")

    md_files = sorted(list(root.glob("*.md")) + list((root / "references").glob("*.md")))
    for md_file in md_files:
        text = md_file.read_text(encoding="utf-8")
        for target in extract_link_targets(text):
            if not target or target.startswith(("http://", "https://", "mailto:", "#")):
                continue
            target_path = target.split("#", 1)[0]
            if not target_path:
                continue
            if pathlib.PurePosixPath(target_path).is_absolute():
                errors.append(f"Absolute local link in {md_file.relative_to(root)}: {target}")
                continue
            resolved = (md_file.parent / target_path).resolve()
            if not resolved.is_relative_to(root):
                errors.append(f"Repo-escaping link in {md_file.relative_to(root)}: {target}")
                continue
            if not resolved.exists():
                errors.append(f"Broken link in {md_file.relative_to(root)}: {target}")

    return errors, len(md_files)


def run_self_test() -> int:
    """Exercise negative and positive fixtures in memory / temp dir."""
    def make_valid(base: pathlib.Path) -> None:
        (base / "agents").mkdir(parents=True, exist_ok=True)
        (base / "references").mkdir(parents=True, exist_ok=True)
        (base / "LICENSE").write_text("MIT\n", encoding="utf-8")
        (base / "SKILL.md").write_text(
            "---\nname: strict-review\ndisable-model-invocation: true\ndescription: >-\n  Test skill.\n---\n# Body\n",
            encoding="utf-8",
        )
        (base / "agents" / "openai.yaml").write_text(
            'interface:\n  display_name: "Strict Review"\npolicy:\n  allow_implicit_invocation: false\n',
            encoding="utf-8",
        )
        (base / "README.md").write_text(
            '[![Badge](https://img.shields.io/badge/x)](./LICENSE)\n'
            '[Title](./LICENSE "MIT License")\n'
            'Inline `[ignored](./missing-inline.md)`\n'
            '````markdown\n```text\n[ignored](./missing-fenced.md)\n```\n````\n',
            encoding="utf-8",
        )

    failures: List[str] = []

    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        make_valid(root)
        errs, _ = validate_repo(root)
        if errs:
            failures.append(f"valid fixture failed: {errs}")

        # 1. Missing frontmatter fence (body-only match)
        (root / "SKILL.md").write_text(
            "# Body\nname: strict-review\ndisable-model-invocation: true\ndescription: x\n",
            encoding="utf-8",
        )
        errs, _ = validate_repo(root)
        if not errs:
            failures.append("missing frontmatter delimiters should fail")
        make_valid(root)

        # 2. Misplaced allow_implicit_invocation under interface:
        (root / "agents" / "openai.yaml").write_text(
            'interface:\n  display_name: "Strict Review"\n  allow_implicit_invocation: false\npolicy:\n  allow_implicit_invocation: true\n',
            encoding="utf-8",
        )
        errs, _ = validate_repo(root)
        if not errs:
            failures.append("misplaced allow_implicit_invocation should fail")
        make_valid(root)

        # 3. Duplicate key in SKILL.md frontmatter
        (root / "SKILL.md").write_text(
            "---\nname: strict-review\ndisable-model-invocation: true\ndisable-model-invocation: false\ndescription: x\n---\n",
            encoding="utf-8",
        )
        errs, _ = validate_repo(root)
        if not errs:
            failures.append("duplicate frontmatter key should fail")
        make_valid(root)

        # 4. Broken nested badge link
        (root / "README.md").write_text(
            "[![Badge](https://img.shields.io/badge/x)](./NO_SUCH_LICENSE)\n",
            encoding="utf-8",
        )
        errs, _ = validate_repo(root)
        if not any("NO_SUCH_LICENSE" in e for e in errs):
            failures.append(f"broken badge link should fail, got {errs}")
        make_valid(root)

        # 5. Absolute host path link (/etc/hosts)
        (root / "README.md").write_text("[Host](/etc/hosts)\n", encoding="utf-8")
        errs, _ = validate_repo(root)
        if not any("/etc/hosts" in e for e in errs):
            failures.append(f"absolute host path should fail, got {errs}")
        make_valid(root)

        # 6. Repo-escaping relative traversal link
        (root / "README.md").write_text("[Escape](../../outside.md)\n", encoding="utf-8")
        errs, _ = validate_repo(root)
        if not any("outside.md" in e for e in errs):
            failures.append(f"repo-escaping link should fail, got {errs}")

    if failures:
        for f in failures:
            print(f"[SELF-TEST FAIL] {f}", file=sys.stderr)
        return 1

    print("[OK] validate-skill.py self-test passed")
    return 0


def main() -> int:
    if len(sys.argv) == 2 and sys.argv[1] == "--self-test":
        return run_self_test()
    if len(sys.argv) > 1:
        print(f"Usage: {sys.argv[0]} [--self-test]", file=sys.stderr)
        return 2

    root = pathlib.Path(__file__).resolve().parent.parent
    errors, count = validate_repo(root)
    if errors:
        for err in errors:
            print(f"[ERROR] {err}", file=sys.stderr)
        return 1

    print(f"[OK] Validated skill metadata and links across {count} Markdown files")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
