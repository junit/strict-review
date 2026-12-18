#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANAGE_SH="${SCRIPT_DIR}/../manage.sh"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/strict-review-test.XXXXXX")"
trap 'chmod -R u+w "$TMP_DIR" 2>/dev/null || true; rm -rf "$TMP_DIR"' EXIT

export STRICT_REVIEW_AGENTS_SKILLS="${TMP_DIR}/agents"
export STRICT_REVIEW_CLAUDE_SKILLS="${TMP_DIR}/claude"
export STRICT_REVIEW_PI_SKILLS="${TMP_DIR}/pi"
export STRICT_REVIEW_FACTORY_SKILLS="${TMP_DIR}/factory"

PASS=0
FAIL=0

assert_eq() {
  local desc="$1" expected="$2" actual="$3"
  if [[ "$expected" == "$actual" ]]; then
    echo "[PASS] ${desc}"
    PASS=$((PASS + 1))
  else
    printf '[FAIL] %s: expected %s, got %s\n' "${desc}" "'${expected}'" "'${actual}'" >&2
    FAIL=$((FAIL + 1))
  fi
}

assert_contains() {
  local desc="$1" needle="$2" haystack="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    echo "[PASS] ${desc}"
    PASS=$((PASS + 1))
  else
    printf '[FAIL] %s: expected output to contain %s, got:\n%s\n' "${desc}" "'${needle}'" "${haystack}" >&2
    FAIL=$((FAIL + 1))
  fi
}

assert_not_contains() {
  local desc="$1" needle="$2" haystack="$3"
  if [[ "$haystack" != *"$needle"* ]]; then
    echo "[PASS] ${desc}"
    PASS=$((PASS + 1))
  else
    printf '[FAIL] %s: expected output NOT to contain %s, got:\n%s\n' "${desc}" "'${needle}'" "${haystack}" >&2
    FAIL=$((FAIL + 1))
  fi
}

# 1. --help works without mutating filesystem
out="$(bash "$MANAGE_SH" --help)"
assert_contains "help shows usage" "Usage:" "$out"
if [[ ! -d "${STRICT_REVIEW_CLAUDE_SKILLS}" ]]; then
  echo "[PASS] help does not create dirs"
  PASS=$((PASS + 1))
else
  echo "[FAIL] help created dirs" >&2
  FAIL=$((FAIL + 1))
fi

# 2. Install, status, idempotent re-install, uninstall
out="$(bash "$MANAGE_SH" install --runtime claude)"
assert_contains "install claude succeeds" "[DONE] strict-review installed for: claude" "$out"
out="$(bash "$MANAGE_SH" status --runtime claude)"
assert_contains "status shows installed" "installed (symlink" "$out"
out="$(bash "$MANAGE_SH" install --runtime claude)"
assert_contains "re-install is idempotent" "already installed" "$out"
out="$(bash "$MANAGE_SH" uninstall --runtime claude)"
assert_contains "uninstall claude succeeds" "[DONE] strict-review uninstalled for: claude" "$out"

# 3. Real directory refusal on install and uninstall
mkdir -p "${STRICT_REVIEW_PI_SKILLS}/strict-review"
set +e
out="$(bash "$MANAGE_SH" install --runtime pi 2>&1)"
rc=$?
set -e
assert_eq "install refuses real dir (exit 1)" "1" "$rc"
assert_not_contains "install real dir does not print OK" "[OK]" "$out"

set +e
out="$(bash "$MANAGE_SH" uninstall --runtime pi 2>&1)"
rc=$?
set -e
assert_eq "uninstall refuses real dir (exit 1)" "1" "$rc"

# 4. Regular file refusal on install/uninstall and accurate status
mkdir -p "${STRICT_REVIEW_FACTORY_SKILLS}"
touch "${STRICT_REVIEW_FACTORY_SKILLS}/strict-review"
set +e
out="$(bash "$MANAGE_SH" install --runtime factory 2>&1)"
rc=$?
set -e
assert_eq "install refuses regular file (exit 1)" "1" "$rc"
assert_not_contains "install regular file does not print OK" "[OK]" "$out"

out="$(bash "$MANAGE_SH" status --runtime factory)"
assert_contains "status reports regular file" "regular file, not managed" "$out"

set +e
out="$(bash "$MANAGE_SH" uninstall --runtime factory 2>&1)"
rc=$?
set -e
assert_eq "uninstall refuses regular file (exit 1)" "1" "$rc"

# 5. Foreign symlink requires --force on install and is skipped on uninstall
mkdir -p "${TMP_DIR}/other-repo" "${STRICT_REVIEW_AGENTS_SKILLS}"
ln -s "${TMP_DIR}/other-repo" "${STRICT_REVIEW_AGENTS_SKILLS}/strict-review"
set +e
out="$(bash "$MANAGE_SH" install --runtime agents 2>&1)"
rc=$?
set -e
assert_eq "install refuses foreign symlink without --force" "1" "$rc"
assert_contains "install foreign symlink hints --force" "--force" "$out"

out="$(bash "$MANAGE_SH" uninstall --runtime agents 2>&1)"
assert_contains "uninstall skips foreign symlink" "[SKIP]" "$out"
if [[ -L "${STRICT_REVIEW_AGENTS_SKILLS}/strict-review" ]]; then
  echo "[PASS] foreign symlink preserved on uninstall"
  PASS=$((PASS + 1))
else
  echo "[FAIL] foreign symlink deleted" >&2
  FAIL=$((FAIL + 1))
fi

out="$(bash "$MANAGE_SH" install --runtime agents --force 2>&1)"
assert_contains "install --force replaces foreign symlink" "[DONE] strict-review installed for: agents" "$out"

# 6. Read-only parent directory propagates failure (regression for set -e under ||)
RO_DIR="${TMP_DIR}/readonly-store"
mkdir -p "$RO_DIR"
chmod 555 "$RO_DIR"
set +e
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$RO_DIR" bash "$MANAGE_SH" install --runtime claude 2>&1)"
rc=$?
set -e
chmod 755 "$RO_DIR"
assert_eq "install into read-only dir fails (exit 1)" "1" "$rc"
assert_not_contains "install into read-only dir does not print OK" "[OK]" "$out"

# 7. Invalid --runtime values fail cleanly (no Bash 3.2 unbound variable crash)
for bad in "," "" "claude," ",claude" "claude,,pi" "invalid"; do
  set +e
  out="$(bash "$MANAGE_SH" status --runtime "$bad" 2>&1)"
  rc=$?
  set -e
  assert_eq "bad --runtime '${bad}' exits 1" "1" "$rc"
  assert_not_contains "bad --runtime '${bad}' has no unbound variable error" "unbound variable" "$out"
done

# 8. Dangling symlink handling across status, install, uninstall, and install --force
DANGLE_STORE="${TMP_DIR}/dangle-store"
mkdir -p "$DANGLE_STORE"
ln -s "${TMP_DIR}/nonexistent-target" "${DANGLE_STORE}/strict-review"

out="$(STRICT_REVIEW_CLAUDE_SKILLS="$DANGLE_STORE" bash "$MANAGE_SH" status --runtime claude 2>&1)"
assert_contains "status reports dangling symlink as unmanaged" "symlink, not managed" "$out"

set +e
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$DANGLE_STORE" bash "$MANAGE_SH" install --runtime claude 2>&1)"
rc=$?
set -e
assert_eq "install refuses dangling symlink without --force" "1" "$rc"

out="$(STRICT_REVIEW_CLAUDE_SKILLS="$DANGLE_STORE" bash "$MANAGE_SH" uninstall --runtime claude 2>&1)"
assert_contains "uninstall skips dangling symlink" "[SKIP]" "$out"
if [[ -L "${DANGLE_STORE}/strict-review" ]]; then
  echo "[PASS] dangling symlink preserved on uninstall"
  PASS=$((PASS + 1))
else
  echo "[FAIL] dangling symlink deleted" >&2
  FAIL=$((FAIL + 1))
fi

out="$(STRICT_REVIEW_CLAUDE_SKILLS="$DANGLE_STORE" bash "$MANAGE_SH" install --runtime claude --force 2>&1)"
assert_contains "install --force replaces dangling symlink" "[DONE] strict-review installed for: claude" "$out"

# 9. Multi-runtime (default 'all') partial failure aggregation
MULTI_DIR="${TMP_DIR}/multi"
mkdir -p "${MULTI_DIR}/pi/strict-review"
set +e
out="$(
  STRICT_REVIEW_AGENTS_SKILLS="${MULTI_DIR}/agents" \
  STRICT_REVIEW_CLAUDE_SKILLS="${MULTI_DIR}/claude" \
  STRICT_REVIEW_PI_SKILLS="${MULTI_DIR}/pi" \
  STRICT_REVIEW_FACTORY_SKILLS="${MULTI_DIR}/factory" \
  bash "$MANAGE_SH" install 2>&1
)"
rc=$?
set -e
assert_eq "multi-runtime partial failure exits 1" "1" "$rc"
assert_contains "multi-runtime still installs healthy runtimes (claude)" "[OK] claude: installed" "$out"
assert_contains "multi-runtime reports failing runtime (pi)" "[ERROR] pi:" "$out"
if [[ -L "${MULTI_DIR}/claude/strict-review" ]]; then
  echo "[PASS] healthy runtime symlink created despite sibling failure"
  PASS=$((PASS + 1))
else
  echo "[FAIL] healthy runtime symlink missing" >&2
  FAIL=$((FAIL + 1))
fi

# 10. CLI argument & command error exit codes
set +e
bash "$MANAGE_SH" >/dev/null 2>&1
rc=$?
set -e
assert_eq "no args exits 2" "2" "$rc"

set +e
bash "$MANAGE_SH" bogus >/dev/null 2>&1
rc=$?
set -e
assert_eq "unknown command exits 2" "2" "$rc"

set +e
bash "$MANAGE_SH" status --runtime >/dev/null 2>&1
rc=$?
set -e
assert_eq "missing --runtime value exits 1" "1" "$rc"

set +e
bash "$MANAGE_SH" status --unknown-flag >/dev/null 2>&1
rc=$?
set -e
assert_eq "unknown flag exits 1" "1" "$rc"

set +e
out="$(bash "$MANAGE_SH" uninstall --force --runtime claude 2>&1)"
rc=$?
set -e
assert_eq "--force on uninstall exits 1" "1" "$rc"
assert_contains "--force on uninstall explains install-only" "only valid with the install command" "$out"

# 11. Repeated --runtime flags accumulate and validate every value (P1-4)
REP_DIR="${TMP_DIR}/repeat-rt"
out="$(
  STRICT_REVIEW_CLAUDE_SKILLS="${REP_DIR}/claude" \
  STRICT_REVIEW_PI_SKILLS="${REP_DIR}/pi" \
  bash "$MANAGE_SH" install --runtime claude --runtime pi 2>&1
)"
assert_contains "repeated --runtime installs both runtimes" "[DONE] strict-review installed for: claude pi" "$out"
if [[ -L "${REP_DIR}/claude/strict-review" && -L "${REP_DIR}/pi/strict-review" ]]; then
  echo "[PASS] repeated --runtime created both symlinks"
  PASS=$((PASS + 1))
else
  echo "[FAIL] repeated --runtime missed a symlink" >&2
  FAIL=$((FAIL + 1))
fi

set +e
out="$(bash "$MANAGE_SH" status --runtime bogus --runtime claude 2>&1)"
rc=$?
set -e
assert_eq "repeated --runtime rejects invalid earlier value (exit 1)" "1" "$rc"

# 12. CDPATH set in environment does not corrupt relative invocation (P1-5)
REPO_DIR_NAME="$(basename "$(CDPATH="" cd -- "${SCRIPT_DIR}/.." && pwd -P)")"
CDPATH_DUMMY="${TMP_DIR}/cdpath-trap"
mkdir -p "${CDPATH_DUMMY}/${REPO_DIR_NAME}"
set +e
out="$(
  cd "${SCRIPT_DIR}/../.." && \
  CDPATH="${CDPATH_DUMMY}" \
  STRICT_REVIEW_CLAUDE_SKILLS="${REP_DIR}/claude" \
  bash "${REPO_DIR_NAME}/manage.sh" status --runtime claude 2>&1
)"
rc=$?
set -e
assert_eq "exported CDPATH does not break relative invocation" "0" "$rc"
assert_contains "exported CDPATH still resolves real repo symlink" "installed (symlink" "$out"

# 13. canon_path fallback without python3 or realpath resolves relative symlinks (P1-3)
NO_PY_BIN="${TMP_DIR}/no-py-bin"
mkdir -p "$NO_PY_BIN"
for cmd in bash dirname ln rm mkdir printf readlink pwd; do
  cmd_path="$(command -v "$cmd" || true)"
  [[ -n "$cmd_path" ]] && ln -sf "$cmd_path" "${NO_PY_BIN}/${cmd}"
done
REL_STORE="${TMP_DIR}/rel-store"
mkdir -p "$REL_STORE"
SKILL_ABS="$(CDPATH="" cd -- "${SCRIPT_DIR}/.." && pwd -P)"
REL_TARGET="$(python3 -c 'import os, sys; print(os.path.relpath(os.path.realpath(sys.argv[1]), os.path.realpath(sys.argv[2])))' "$SKILL_ABS" "$REL_STORE")"
ln -s "$REL_TARGET" "${REL_STORE}/strict-review"

out="$(PATH="$NO_PY_BIN" STRICT_REVIEW_CLAUDE_SKILLS="$REL_STORE" "$NO_PY_BIN/bash" "$MANAGE_SH" status --runtime claude 2>&1)"
assert_contains "canon_path fallback recognizes relative symlink as installed" "installed (symlink" "$out"

out="$(PATH="$NO_PY_BIN" STRICT_REVIEW_CLAUDE_SKILLS="$REL_STORE" "$NO_PY_BIN/bash" "$MANAGE_SH" uninstall --runtime claude 2>&1)"
assert_contains "canon_path fallback uninstalls managed relative symlink" "[OK] claude: removed" "$out"
if [[ ! -L "${REL_STORE}/strict-review" ]]; then
  echo "[PASS] canon_path fallback actually removed relative symlink"
  PASS=$((PASS + 1))
else
  echo "[FAIL] canon_path fallback left relative symlink behind" >&2
  FAIL=$((FAIL + 1))
fi

echo ""
echo "Summary: ${PASS} passed, ${FAIL} failed"
[[ "$FAIL" -eq 0 ]]
