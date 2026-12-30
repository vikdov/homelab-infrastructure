#!/usr/bin/env bash
#
# Runs pre-commit across all tracked and untracked (non-ignored) files in the repo.
#
# Usage:
#   scripts/check.sh [pre-commit-args...]
#
# Environment:
#   SKIP  Comma-separated list of pre-commit hook IDs to skip (default: no-commit-to-branch;
#         set SKIP="" to run all hooks)

set -euo pipefail

main() {
  local repo_root
  repo_root="$(git rev-parse --show-toplevel)"
  cd "${repo_root}"

  # Collect tracked and untracked-but-not-ignored files; keep broken symlinks for
  # check-symlinks, while skipping paths deleted from disk.
  local -a target_files=()
  local file_path
  while IFS= read -r -d '' file_path; do
    [[ -e "${file_path}" || -L "${file_path}" ]] && target_files+=("${file_path}")
  done < <(git ls-files -z --cached --others --exclude-standard)

  if [[ ${#target_files[@]} -eq 0 ]]; then
    exit 0
  fi

  exec env SKIP="${SKIP-no-commit-to-branch}" \
    pre-commit run "$@" --files "${target_files[@]}"
}

main "$@"
