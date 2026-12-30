#!/usr/bin/env bash
#
# Decrypts a SOPS .env file in memory and executes a command with those variables injected.
#
# Usage:
#   scripts/with-secrets.sh <command> [args...]
#
# Environment:
#   HOMELAB_PRIVATE_DIR  Override path to the private config repo (default: ../homelab-private)
#   HOMELAB_ENV_FILE     Override path to the encrypted .sops.env file

set -euo pipefail

err() {
  echo "error: $*" >&2
}

# Quotes a single argument safely for execution under POSIX /bin/sh -c.
quote_posix() {
  local raw="$1"
  local escaped=""

  while [[ "${raw}" == *"'"* ]]; do
    escaped+="${raw%%\'*}'\''"
    raw="${raw#*\'}"
  done

  printf "'%s%s'" "${escaped}" "${raw}"
}

main() {
  if [[ $# -eq 0 ]]; then
    err "usage: scripts/with-secrets.sh <command> [args...]"
    exit 2
  fi

  local repo_root
  repo_root="$(git rev-parse --show-toplevel)"

  local private_dir="${HOMELAB_PRIVATE_DIR:-${repo_root}/../homelab-private}"
  local sops_env_file="${HOMELAB_ENV_FILE:-${private_dir}/env.sops.env}"

  if [[ ! -f "${sops_env_file}" ]]; then
    err "missing ${sops_env_file}"
    echo "Create it from its example template, fill it in, then encrypt it:" >&2
    echo "  (cd \"$(dirname "${sops_env_file}")\" && sops -e -i \"$(basename "${sops_env_file}")\")" >&2
    exit 1
  fi

  local shell_cmd=""
  local arg
  for arg in "$@"; do
    shell_cmd+="$(quote_posix "${arg}") "
  done

  exec sops exec-env "${sops_env_file}" "${shell_cmd}"
}

main "$@"
