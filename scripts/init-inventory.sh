#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
PRIVATE_DIR="${HOMELAB_PRIVATE_DIR:-${REPO_ROOT}/../homelab-private}"
SRC_DIR="${REPO_ROOT}/ansible/inventory.example"
DST_DIR="${HOMELAB_PRIVATE_INVENTORY:-${PRIVATE_DIR}/inventory}"

find "$SRC_DIR" -type f -name '*.example' -print0 |
  while IFS= read -r -d '' src; do
    rel="${src#"$SRC_DIR"/}"
    # Keep example-restic-host strictly as a reference template in the public repo.
    if [[ "$rel" == host_vars/example-restic-host/* ]]; then
      continue
    fi
    dst="${DST_DIR}/${rel%.example}"
    if [[ ! -e "$dst" ]]; then
      mkdir -p "$(dirname "$dst")"
      cp -- "$src" "$dst"
      echo "Created: $dst"
    else
      echo "Preserved existing: $dst"
    fi
  done

echo
echo "Templates copied into: $DST_DIR"
echo "Fill in placeholders, then encrypt every secrets.sops.yml from inside homelab-private/:"
echo "  sops -e -i inventory/<path>/secrets.sops.yml"
