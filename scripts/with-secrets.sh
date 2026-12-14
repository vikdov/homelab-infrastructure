#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
PRIVATE_DIR="${HOMELAB_PRIVATE_DIR:-${REPO_ROOT}/../homelab-private}"
ENC_FILE="${HOMELAB_ENV_FILE:-${PRIVATE_DIR}/env.sops.env}"

if [[ ! -f "$ENC_FILE" ]]; then
  echo "missing $ENC_FILE" >&2
  echo "Create it from its example template, fill it in, then encrypt it:" >&2
  echo "  (cd $(dirname "$ENC_FILE") && sops -e -i $(basename "$ENC_FILE"))" >&2
  exit 1
fi

if [[ $# -eq 0 ]]; then
  echo "usage: scripts/with-secrets.sh <command> [args...]" >&2
  exit 2
fi

# sops runs the command string through a shell, so quote each argument for POSIX sh
quote_posix() {
  local s="$1" out=""
  while [[ "$s" == *"'"* ]]; do
    out+="${s%%\'*}'\''"
    s="${s#*\'}"
  done
  printf "'%s%s'" "$out" "$s"
}

cmd=""
for arg in "$@"; do
  cmd+="$(quote_posix "$arg") "
done

exec sops exec-env "$ENC_FILE" "$cmd"
