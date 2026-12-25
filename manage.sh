#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(CDPATH="" cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SKILL_DIR="${SCRIPT_DIR}"
SKILL_REAL="${SKILL_DIR}"

ALL_RUNTIMES=(agents claude pi factory)
FORCE_REPLACE=0
UNINSTALL_REMOVED=0
UNINSTALL_SKIPPED=0

usage() {
  cat <<'EOF'
Usage:
  bash strict-review/manage.sh <install|uninstall|status> [options]

Commands:
  install      Symlink this skill into the selected runtimes
  uninstall    Remove only symlinks that point to this repository
  status       Show the current state for each runtime

Options:
  --runtime, -r <list>   Comma-separated runtimes: agents,claude,pi,factory
                         Default: all
  --force, -f            On install, replace symlinks pointing to another location
  -h, --help             Show this help message

Runtimes:
  agents    Shared store (default: ~/.agents/skills); Codex and AGY read it natively
  claude    Claude Code (default: ~/.claude/skills)
  pi        Pi (default: ~/.pi/agent/skills)
  factory   Factory (default: ~/.factory/skills)

Environment overrides:
  STRICT_REVIEW_AGENTS_SKILLS
  STRICT_REVIEW_CLAUDE_SKILLS
  STRICT_REVIEW_PI_SKILLS
  STRICT_REVIEW_FACTORY_SKILLS
EOF
}

die() {
  echo "[ERROR] $*" >&2
  exit 1
}

canon_path() {
  local p="$1"
  if [[ -d "$p" ]] && (CDPATH="" cd -- "$p" && pwd -P) 2>/dev/null; then
    return 0
  fi
  if command -v realpath >/dev/null 2>&1; then
    if realpath "$p" 2>/dev/null || realpath -m "$p" 2>/dev/null; then
      return 0
    fi
  fi
  if command -v python3 >/dev/null 2>&1; then
    if python3 -I -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$p" 2>/dev/null; then
      return 0
    fi
  fi
  if [[ -L "$p" ]]; then
    readlink "$p"
    return 0
  fi
  die "Unable to resolve path: $p"
}

runtime_target() {
  local rt="$1"
  local override="" rel="" env_name=""
  case "${rt}" in
    agents)
      env_name="STRICT_REVIEW_AGENTS_SKILLS"
      override="${STRICT_REVIEW_AGENTS_SKILLS:-}"
      rel=".agents/skills"
      ;;
    claude)
      env_name="STRICT_REVIEW_CLAUDE_SKILLS"
      override="${STRICT_REVIEW_CLAUDE_SKILLS:-}"
      rel=".claude/skills"
      ;;
    pi)
      env_name="STRICT_REVIEW_PI_SKILLS"
      override="${STRICT_REVIEW_PI_SKILLS:-}"
      rel=".pi/agent/skills"
      ;;
    factory)
      env_name="STRICT_REVIEW_FACTORY_SKILLS"
      override="${STRICT_REVIEW_FACTORY_SKILLS:-}"
      rel=".factory/skills"
      ;;
    *)
      die "Unknown runtime: ${rt}"
      ;;
  esac

  if [[ -n "${override}" ]]; then
    printf '%s\n' "${override}/strict-review"
    return 0
  fi
  [[ -n "${HOME:-}" ]] || die "HOME is not set; set HOME or ${env_name}"
  printf '%s\n' "${HOME}/${rel}/strict-review"
}

validate_runtimes() {
  local rt
  for rt in "$@"; do
    case "${rt}" in
      agents|claude|pi|factory) ;;
      *) die "Unknown runtime: ${rt}. Supported: ${ALL_RUNTIMES[*]}" ;;
    esac
  done
}

install_one() {
  local runtime="$1"
  local target current
  target="$(runtime_target "${runtime}")" || return 1

  if [[ -d "${target}" && ! -L "${target}" ]]; then
    echo "[ERROR] ${runtime}: refusing to replace real directory ${target}" >&2
    echo "        Move it aside manually if you want this repository to manage this runtime." >&2
    return 1
  fi

  if [[ -e "${target}" && ! -L "${target}" ]]; then
    echo "[ERROR] ${runtime}: refusing to replace regular file ${target}" >&2
    echo "        Move it aside manually if you want this repository to manage this runtime." >&2
    return 1
  fi

  mkdir -p "$(dirname "${target}")" || return 1

  if [[ -L "${target}" ]]; then
    current="$(canon_path "${target}")" || return 1
    if [[ "${current}" == "${SKILL_REAL}" ]]; then
      echo "[OK] ${runtime}: already installed -> ${target}"
      return 0
    fi
    if [[ "${FORCE_REPLACE}" -ne 1 ]]; then
      echo "[ERROR] ${runtime}: refusing to replace foreign symlink ${target} (-> ${current})" >&2
      echo "        Re-run with --force to replace it." >&2
      return 1
    fi
    echo "[WARN] ${runtime}: replacing symlink (was -> ${current})"
    rm -f "${target}" || return 1
  fi

  ln -s "${SKILL_REAL}" "${target}" || return 1
  echo "[OK] ${runtime}: installed -> ${target}"
}

uninstall_one() {
  local runtime="$1"
  local target current
  target="$(runtime_target "${runtime}")" || return 1

  if [[ -L "${target}" ]]; then
    current="$(canon_path "${target}")" || return 1
    if [[ "${current}" == "${SKILL_REAL}" ]]; then
      rm -f "${target}" || return 1
      UNINSTALL_REMOVED=$((UNINSTALL_REMOVED + 1))
      echo "[OK] ${runtime}: removed ${target}"
    else
      UNINSTALL_SKIPPED=$((UNINSTALL_SKIPPED + 1))
      echo "[SKIP] ${runtime}: not managed by this repo (-> ${current})"
    fi
    return 0
  fi

  if [[ -e "${target}" ]]; then
    echo "[ERROR] ${runtime}: refusing to remove non-symlink path ${target}" >&2
    echo "        Remove it manually if you really want to uninstall this runtime." >&2
    return 1
  fi

  echo "[OK] ${runtime}: not installed (${target})"
}

status_one() {
  local runtime="$1"
  local target current
  target="$(runtime_target "${runtime}")" || return 1

  if [[ -L "${target}" ]]; then
    current="$(canon_path "${target}")" || return 1
    if [[ "${current}" == "${SKILL_REAL}" ]]; then
      printf '%-8s installed (symlink %s -> %s)\n' "${runtime}" "${target}" "${current}"
    else
      printf '%-8s symlink, not managed (%s -> %s)\n' "${runtime}" "${target}" "${current}"
    fi
  elif [[ -d "${target}" ]]; then
    printf '%-8s real directory, not managed (%s)\n' "${runtime}" "${target}"
  elif [[ -e "${target}" ]]; then
    printf '%-8s regular file, not managed (%s)\n' "${runtime}" "${target}"
  else
    printf '%-8s not installed (%s)\n' "${runtime}" "${target}"
  fi
}

main() {
  if [[ $# -eq 0 ]]; then
    usage >&2
    exit 2
  fi

  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
  esac

  local command="$1"
  shift

  case "${command}" in
    install|uninstall|status) ;;
    *)
      echo "[ERROR] Unknown command: ${command}" >&2
      usage >&2
      exit 2
      ;;
  esac

  local runtimes_arg="all"
  local runtimes_seen=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --runtime|-r)
        [[ $# -ge 2 ]] || die "Missing value for $1"
        [[ -n "$2" ]] || die "Runtime list cannot be empty"
        if [[ "${runtimes_seen}" -eq 0 ]]; then
          runtimes_arg="$2"
          runtimes_seen=1
        else
          runtimes_arg="${runtimes_arg},$2"
        fi
        shift 2
        ;;
      --force|-f)
        FORCE_REPLACE=1
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        die "Unknown option: $1"
        ;;
    esac
  done

  [[ -n "${runtimes_arg}" ]] || die "Runtime list cannot be empty"

  local raw_runtimes=()
  if [[ "${runtimes_arg}" == "all" ]]; then
    raw_runtimes=("${ALL_RUNTIMES[@]}")
  else
    if [[ "${runtimes_arg}" == ,* || "${runtimes_arg}" == *, || "${runtimes_arg}" == *,,* ]]; then
      die "Invalid runtime list: ${runtimes_arg}"
    fi
    IFS=',' read -r -a raw_runtimes <<< "${runtimes_arg}"
    [[ ${#raw_runtimes[@]} -gt 0 ]] || die "Runtime list cannot be empty"
  fi

  local expanded_runtimes=() rt
  for rt in "${raw_runtimes[@]}"; do
    if [[ "${rt}" == "all" ]]; then
      expanded_runtimes+=("${ALL_RUNTIMES[@]}")
    else
      expanded_runtimes+=("${rt}")
    fi
  done
  validate_runtimes "${expanded_runtimes[@]}"

  local runtimes=() existing seen
  for rt in "${expanded_runtimes[@]}"; do
    seen=0
    if [[ ${#runtimes[@]} -gt 0 ]]; then
      for existing in "${runtimes[@]}"; do
        if [[ "${existing}" == "${rt}" ]]; then
          seen=1
          break
        fi
      done
    fi
    [[ "${seen}" -eq 0 ]] && runtimes+=("${rt}")
  done

  if [[ "${FORCE_REPLACE}" -eq 1 && "${command}" != "install" ]]; then
    die "--force is only valid with the install command"
  fi

  [[ -f "${SKILL_DIR}/SKILL.md" ]] || die "SKILL.md not found in ${SKILL_DIR}"

  case "${command}" in
    install)
      local failed=0
      for rt in "${runtimes[@]}"; do
        install_one "${rt}" || failed=1
      done
      [[ "${failed}" -eq 0 ]] || exit 1
      echo "[DONE] strict-review installed for: ${runtimes[*]}"
      ;;
    uninstall)
      local failed=0
      for rt in "${runtimes[@]}"; do
        uninstall_one "${rt}" || failed=1
      done
      [[ "${failed}" -eq 0 ]] || exit 1
      if [[ "${UNINSTALL_REMOVED}" -eq 0 && "${UNINSTALL_SKIPPED}" -gt 0 ]]; then
        echo "[DONE] no managed symlinks removed (all requested runtimes skipped)"
      else
        echo "[DONE] strict-review uninstalled for: ${runtimes[*]}"
      fi
      ;;
    status)
      local failed=0
      for rt in "${runtimes[@]}"; do
        status_one "${rt}" || failed=1
      done
      [[ "${failed}" -eq 0 ]] || exit 1
      ;;
  esac
}

main "$@"
