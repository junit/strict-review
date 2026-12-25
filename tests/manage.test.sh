#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(CDPATH="" cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
MANAGE_SH="${SCRIPT_DIR}/../manage.sh"
BASH_BIN="${BASH:-bash}"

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
out="$("$BASH_BIN" "$MANAGE_SH" --help)"
assert_contains "help shows usage" "Usage:" "$out"
if [[ ! -d "${STRICT_REVIEW_CLAUDE_SKILLS}" ]]; then
  echo "[PASS] help does not create dirs"
  PASS=$((PASS + 1))
else
  echo "[FAIL] help created dirs" >&2
  FAIL=$((FAIL + 1))
fi

# 2. Install, status, idempotent re-install, uninstall (incl. not-installed idempotency)
out="$("$BASH_BIN" "$MANAGE_SH" install --runtime claude)"
assert_contains "install claude succeeds" "[DONE] strict-review installed for: claude" "$out"
out="$("$BASH_BIN" "$MANAGE_SH" status --runtime claude)"
assert_contains "status shows installed" "installed (symlink" "$out"
out="$("$BASH_BIN" "$MANAGE_SH" install --runtime claude)"
assert_contains "re-install is idempotent" "already installed" "$out"
out="$("$BASH_BIN" "$MANAGE_SH" uninstall --runtime claude)"
assert_contains "uninstall claude succeeds" "[DONE] strict-review uninstalled for: claude" "$out"
out="$("$BASH_BIN" "$MANAGE_SH" uninstall --runtime claude)"
assert_contains "uninstall when not installed is idempotent" "[OK] claude: not installed" "$out"

# 3. Real directory refusal on install and uninstall
mkdir -p "${STRICT_REVIEW_PI_SKILLS}/strict-review"
set +e
out="$("$BASH_BIN" "$MANAGE_SH" install --runtime pi 2>&1)"
rc=$?
set -e
assert_eq "install refuses real dir (exit 1)" "1" "$rc"
assert_not_contains "install real dir does not print OK" "[OK]" "$out"

set +e
out="$("$BASH_BIN" "$MANAGE_SH" uninstall --runtime pi 2>&1)"
rc=$?
set -e
assert_eq "uninstall refuses real dir (exit 1)" "1" "$rc"

# 4. Regular file refusal on install/uninstall and accurate status
mkdir -p "${STRICT_REVIEW_FACTORY_SKILLS}"
touch "${STRICT_REVIEW_FACTORY_SKILLS}/strict-review"
set +e
out="$("$BASH_BIN" "$MANAGE_SH" install --runtime factory 2>&1)"
rc=$?
set -e
assert_eq "install refuses regular file (exit 1)" "1" "$rc"
assert_not_contains "install regular file does not print OK" "[OK]" "$out"

out="$("$BASH_BIN" "$MANAGE_SH" status --runtime factory)"
assert_contains "status reports regular file" "regular file, not managed" "$out"

set +e
out="$("$BASH_BIN" "$MANAGE_SH" uninstall --runtime factory 2>&1)"
rc=$?
set -e
assert_eq "uninstall refuses regular file (exit 1)" "1" "$rc"

# 5. Foreign symlink requires --force on install and is skipped on uninstall
mkdir -p "${TMP_DIR}/other-repo" "${STRICT_REVIEW_AGENTS_SKILLS}"
ln -s "${TMP_DIR}/other-repo" "${STRICT_REVIEW_AGENTS_SKILLS}/strict-review"
set +e
out="$("$BASH_BIN" "$MANAGE_SH" install --runtime agents 2>&1)"
rc=$?
set -e
assert_eq "install refuses foreign symlink without --force" "1" "$rc"
assert_contains "install foreign symlink hints --force" "--force" "$out"

out="$("$BASH_BIN" "$MANAGE_SH" uninstall --runtime agents 2>&1)"
assert_contains "uninstall skips foreign symlink" "[SKIP]" "$out"
assert_contains "all-skipped uninstall does not claim uninstalled" "no managed symlinks removed" "$out"
if [[ -L "${STRICT_REVIEW_AGENTS_SKILLS}/strict-review" ]]; then
  echo "[PASS] foreign symlink preserved on uninstall"
  PASS=$((PASS + 1))
else
  echo "[FAIL] foreign symlink deleted" >&2
  FAIL=$((FAIL + 1))
fi

out="$("$BASH_BIN" "$MANAGE_SH" install --runtime agents --force 2>&1)"
assert_contains "install --force replaces foreign symlink" "[DONE] strict-review installed for: agents" "$out"

# 6. Parent store failure propagates (UID-independent blocking file + chmod 555 when non-root)
BLOCKING_FILE="${TMP_DIR}/blocking-file"
touch "$BLOCKING_FILE"
set +e
out="$(STRICT_REVIEW_CLAUDE_SKILLS="${BLOCKING_FILE}/sub" "$BASH_BIN" "$MANAGE_SH" install --runtime claude 2>&1)"
rc=$?
set -e
assert_eq "install under regular file fails (exit 1)" "1" "$rc"
assert_not_contains "install under regular file does not print OK" "[OK]" "$out"

if [[ "$(id -u)" -ne 0 ]]; then
  RO_DIR="${TMP_DIR}/readonly-store"
  mkdir -p "$RO_DIR"
  chmod 555 "$RO_DIR"
  set +e
  out="$(STRICT_REVIEW_CLAUDE_SKILLS="$RO_DIR" "$BASH_BIN" "$MANAGE_SH" install --runtime claude 2>&1)"
  rc=$?
  set -e
  chmod 755 "$RO_DIR"
  assert_eq "install into read-only dir fails (exit 1)" "1" "$rc"
  assert_not_contains "install into read-only dir does not print OK" "[OK]" "$out"
fi

# 7. Invalid --runtime values fail cleanly (no Bash 3.2 unbound variable crash)
for bad in "," "" "claude," ",claude" "claude,,pi" "invalid"; do
  set +e
  out="$("$BASH_BIN" "$MANAGE_SH" status --runtime "$bad" 2>&1)"
  rc=$?
  set -e
  assert_eq "bad --runtime '${bad}' exits 1" "1" "$rc"
  assert_not_contains "bad --runtime '${bad}' has no unbound variable error" "unbound variable" "$out"
done

# 8. Dangling symlink handling across status, install, uninstall, and install --force
DANGLE_STORE="${TMP_DIR}/dangle-store"
mkdir -p "$DANGLE_STORE"
ln -s "${TMP_DIR}/nonexistent-target" "${DANGLE_STORE}/strict-review"

out="$(STRICT_REVIEW_CLAUDE_SKILLS="$DANGLE_STORE" "$BASH_BIN" "$MANAGE_SH" status --runtime claude 2>&1)"
assert_contains "status reports dangling symlink as unmanaged" "symlink, not managed" "$out"

set +e
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$DANGLE_STORE" "$BASH_BIN" "$MANAGE_SH" install --runtime claude 2>&1)"
rc=$?
set -e
assert_eq "install refuses dangling symlink without --force" "1" "$rc"

out="$(STRICT_REVIEW_CLAUDE_SKILLS="$DANGLE_STORE" "$BASH_BIN" "$MANAGE_SH" uninstall --runtime claude 2>&1)"
assert_contains "uninstall skips dangling symlink" "[SKIP]" "$out"
if [[ -L "${DANGLE_STORE}/strict-review" ]]; then
  echo "[PASS] dangling symlink preserved on uninstall"
  PASS=$((PASS + 1))
else
  echo "[FAIL] dangling symlink deleted" >&2
  FAIL=$((FAIL + 1))
fi

out="$(STRICT_REVIEW_CLAUDE_SKILLS="$DANGLE_STORE" "$BASH_BIN" "$MANAGE_SH" install --runtime claude --force 2>&1)"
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
  "$BASH_BIN" "$MANAGE_SH" install 2>&1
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

# 10. CLI argument, short flags, deduplication, and command error exit codes
set +e
"$BASH_BIN" "$MANAGE_SH" >/dev/null 2>&1
rc=$?
set -e
assert_eq "no args exits 2" "2" "$rc"

set +e
out="$("$BASH_BIN" "$MANAGE_SH" bogus 2>&1)"
rc=$?
set -e
assert_eq "unknown command exits 2" "2" "$rc"
assert_contains "unknown command prints stderr error" "[ERROR] Unknown command: bogus" "$out"

set +e
"$BASH_BIN" "$MANAGE_SH" status --runtime >/dev/null 2>&1
rc=$?
set -e
assert_eq "missing --runtime value exits 1" "1" "$rc"

set +e
"$BASH_BIN" "$MANAGE_SH" status --unknown-flag >/dev/null 2>&1
rc=$?
set -e
assert_eq "unknown flag exits 1" "1" "$rc"

set +e
out="$("$BASH_BIN" "$MANAGE_SH" uninstall --force --runtime claude 2>&1)"
rc=$?
set -e
assert_eq "--force on uninstall exits 1" "1" "$rc"
assert_contains "--force on uninstall explains install-only" "only valid with the install command" "$out"

set +e
out="$("$BASH_BIN" "$MANAGE_SH" status --force --runtime claude 2>&1)"
rc=$?
set -e
assert_eq "--force on status exits 1" "1" "$rc"

SHORT_DIR="${TMP_DIR}/short-flags"
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$SHORT_DIR" "$BASH_BIN" "$MANAGE_SH" install -r claude,claude 2>&1)"
assert_contains "duplicate --runtime deduplicated" "[DONE] strict-review installed for: claude" "$out"
assert_not_contains "duplicate --runtime not repeated" "claude claude" "$out"
rm -f "${SHORT_DIR}/strict-review"
ln -s "${TMP_DIR}/other-repo" "${SHORT_DIR}/strict-review"
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$SHORT_DIR" "$BASH_BIN" "$MANAGE_SH" install -r claude -f 2>&1)"
assert_contains "short flags -r and -f replace foreign symlink" "[DONE] strict-review installed for: claude" "$out"

# 11. Repeated --runtime flags accumulate and validate every value (including all + sibling)
REP_DIR="${TMP_DIR}/repeat-rt"
out="$(
  STRICT_REVIEW_CLAUDE_SKILLS="${REP_DIR}/claude" \
  STRICT_REVIEW_PI_SKILLS="${REP_DIR}/pi" \
  "$BASH_BIN" "$MANAGE_SH" install --runtime claude --runtime pi 2>&1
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
out="$("$BASH_BIN" "$MANAGE_SH" status --runtime bogus --runtime claude 2>&1)"
rc=$?
set -e
assert_eq "repeated --runtime rejects invalid earlier value (exit 1)" "1" "$rc"

out="$(
  STRICT_REVIEW_AGENTS_SKILLS="${REP_DIR}/a" \
  STRICT_REVIEW_CLAUDE_SKILLS="${REP_DIR}/c" \
  STRICT_REVIEW_PI_SKILLS="${REP_DIR}/p" \
  STRICT_REVIEW_FACTORY_SKILLS="${REP_DIR}/f" \
  "$BASH_BIN" "$MANAGE_SH" status --runtime claude --runtime all 2>&1
)"
assert_contains "repeated --runtime accepts all combined with runtime" "factory" "$out"

# 12. CDPATH safety without escaping outside TMP_DIR
SKILL_ABS="$(CDPATH="" cd -- "${SCRIPT_DIR}/.." && pwd -P)"
REPO_DIR_NAME="$(basename "${SKILL_ABS}")"
CDPATH_WS="${TMP_DIR}/cdpath-ws"
CDPATH_DUMMY="${TMP_DIR}/cdpath-trap"
mkdir -p "${CDPATH_WS}" "${CDPATH_DUMMY}/${REPO_DIR_NAME}"
ln -s "${SKILL_ABS}" "${CDPATH_WS}/${REPO_DIR_NAME}"
set +e
out="$(
  CDPATH="" cd -- "${CDPATH_WS}" && \
  CDPATH="${CDPATH_DUMMY}" \
  STRICT_REVIEW_CLAUDE_SKILLS="${REP_DIR}/claude" \
  "$BASH_BIN" "${REPO_DIR_NAME}/manage.sh" status --runtime claude 2>&1
)"
rc=$?
set -e
assert_eq "exported CDPATH does not break relative invocation" "0" "$rc"
assert_contains "exported CDPATH still resolves real repo symlink" "installed (symlink" "$out"

# 13. canon_path fallback without python3 or realpath resolves relative & dangling symlinks
NO_PY_BIN="${TMP_DIR}/no-py-bin"
mkdir -p "$NO_PY_BIN"
for cmd in bash dirname ln rm mkdir printf readlink pwd; do
  cmd_path="$(command -v "$cmd" || true)"
  [[ -n "$cmd_path" ]] && ln -sf "$cmd_path" "${NO_PY_BIN}/${cmd}"
done
REL_STORE="${TMP_DIR}/rel-store"
mkdir -p "$REL_STORE"
REL_TARGET="$(python3 -I -c 'import os, sys; print(os.path.relpath(os.path.realpath(sys.argv[1]), os.path.realpath(sys.argv[2])))' "$SKILL_ABS" "$REL_STORE")"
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

ln -s "${TMP_DIR}/missing-no-py" "${REL_STORE}/strict-review"
out="$(PATH="$NO_PY_BIN" STRICT_REVIEW_CLAUDE_SKILLS="$REL_STORE" "$NO_PY_BIN/bash" "$MANAGE_SH" status --runtime claude 2>&1)"
assert_contains "canon_path fallback handles dangling symlink without python3/realpath" "symlink, not managed" "$out"

# 14. Failing python3 shim falls back cleanly
BAD_PY_BIN="${TMP_DIR}/bad-py-bin"
mkdir -p "$BAD_PY_BIN"
printf '#!/usr/bin/env bash\nexit 1\n' > "${BAD_PY_BIN}/python3"
chmod +x "${BAD_PY_BIN}/python3"
BAD_PY_STORE="${TMP_DIR}/bad-py-store"
out="$(PATH="${BAD_PY_BIN}:${PATH}" STRICT_REVIEW_CLAUDE_SKILLS="$BAD_PY_STORE" "$BASH_BIN" "$MANAGE_SH" install --runtime claude 2>&1)"
assert_contains "failing python3 shim still installs" "[DONE] strict-review installed for: claude" "$out"
out="$(PATH="${BAD_PY_BIN}:${PATH}" STRICT_REVIEW_CLAUDE_SKILLS="$BAD_PY_STORE" "$BASH_BIN" "$MANAGE_SH" status --runtime claude 2>&1)"
assert_contains "failing python3 shim still reports status" "installed (symlink" "$out"
out="$(PATH="${BAD_PY_BIN}:${PATH}" STRICT_REVIEW_CLAUDE_SKILLS="$BAD_PY_STORE" "$BASH_BIN" "$MANAGE_SH" uninstall --runtime claude 2>&1)"
assert_contains "failing python3 shim still uninstalls" "[OK] claude: removed" "$out"

# 15. realpath-only PATH (when realpath exists on host)
if command -v realpath >/dev/null 2>&1; then
  RP_BIN="${TMP_DIR}/rp-only-bin"
  mkdir -p "$RP_BIN"
  for cmd in bash dirname ln rm mkdir printf readlink pwd realpath; do
    cmd_path="$(command -v "$cmd" || true)"
    [[ -n "$cmd_path" ]] && ln -sf "$cmd_path" "${RP_BIN}/${cmd}"
  done
  RP_STORE="${TMP_DIR}/rp-store"
  mkdir -p "$RP_STORE"
  RP_REL="$(python3 -I -c 'import os, sys; print(os.path.relpath(os.path.realpath(sys.argv[1]), os.path.realpath(sys.argv[2])))' "$SKILL_ABS" "$RP_STORE")"
  ln -s "$RP_REL" "${RP_STORE}/strict-review"
  out="$(PATH="$RP_BIN" STRICT_REVIEW_CLAUDE_SKILLS="$RP_STORE" "$RP_BIN/bash" "$MANAGE_SH" status --runtime claude 2>&1)"
  assert_contains "realpath-only recognizes relative symlink as installed" "installed (symlink" "$out"
  rm -f "${RP_STORE}/strict-review"
  ln -s "${TMP_DIR}/rp-missing" "${RP_STORE}/strict-review"
  out="$(PATH="$RP_BIN" STRICT_REVIEW_CLAUDE_SKILLS="$RP_STORE" "$RP_BIN/bash" "$MANAGE_SH" status --runtime claude 2>&1)"
  assert_contains "realpath-only handles dangling symlink" "symlink, not managed" "$out"
fi

# 16. HOME unset / empty handling
set +e
out="$(env -u HOME "$BASH_BIN" "$MANAGE_SH" --help 2>&1)"
rc=$?
set -e
assert_eq "unset HOME still allows --help (exit 0)" "0" "$rc"
assert_contains "unset HOME --help prints usage" "Usage:" "$out"

set +e
out="$(env -u HOME STRICT_REVIEW_CLAUDE_SKILLS="${TMP_DIR}/override-only" "$BASH_BIN" "$MANAGE_SH" status --runtime claude 2>&1)"
rc=$?
set -e
assert_eq "unset HOME with explicit override succeeds" "0" "$rc"

set +e
out="$(env -u STRICT_REVIEW_AGENTS_SKILLS HOME="" "$BASH_BIN" "$MANAGE_SH" status --runtime agents 2>&1)"
rc=$?
set -e
assert_eq "empty HOME without override fails (exit 1)" "1" "$rc"
assert_contains "empty HOME prints actionable error" "HOME is not set" "$out"
assert_not_contains "empty HOME never targets /.agents/skills" "/.agents/skills" "$out"

# 17. Paths with spaces
SPACE_STORE="${TMP_DIR}/my skills dir/claude"
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$SPACE_STORE" "$BASH_BIN" "$MANAGE_SH" install --runtime claude 2>&1)"
assert_contains "path with spaces installs cleanly" "[DONE] strict-review installed for: claude" "$out"
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$SPACE_STORE" "$BASH_BIN" "$MANAGE_SH" status --runtime claude 2>&1)"
assert_contains "path with spaces status installed" "installed (symlink" "$out"
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$SPACE_STORE" "$BASH_BIN" "$MANAGE_SH" uninstall --runtime claude 2>&1)"
assert_contains "path with spaces uninstalls cleanly" "[OK] claude: removed" "$out"

# 18. Symlink cycle handling
CYCLE_STORE="${TMP_DIR}/cycle-store"
mkdir -p "$CYCLE_STORE"
ln -s "${CYCLE_STORE}/other" "${CYCLE_STORE}/strict-review"
ln -s "${CYCLE_STORE}/strict-review" "${CYCLE_STORE}/other"
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$CYCLE_STORE" "$BASH_BIN" "$MANAGE_SH" status --runtime claude 2>&1)"
assert_contains "symlink cycle reported as unmanaged" "symlink, not managed" "$out"
set +e
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$CYCLE_STORE" "$BASH_BIN" "$MANAGE_SH" install --runtime claude 2>&1)"
rc=$?
set -e
assert_eq "install refuses symlink cycle without --force" "1" "$rc"
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$CYCLE_STORE" "$BASH_BIN" "$MANAGE_SH" uninstall --runtime claude 2>&1)"
assert_contains "uninstall skips symlink cycle" "[SKIP]" "$out"
out="$(STRICT_REVIEW_CLAUDE_SKILLS="$CYCLE_STORE" "$BASH_BIN" "$MANAGE_SH" install --runtime claude --force 2>&1)"
assert_contains "install --force replaces symlink cycle" "[DONE] strict-review installed for: claude" "$out"

echo ""
echo "Summary: ${PASS} passed, ${FAIL} failed"
[[ "$FAIL" -eq 0 ]]
