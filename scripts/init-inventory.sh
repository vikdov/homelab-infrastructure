#!/usr/bin/env bash
#
# Scaffolds the private Ansible inventory from ansible/inventory.example/*.example
# without overwriting existing files.
#
# Usage:
#   scripts/init-inventory.sh
#
# Environment:
#   HOMELAB_PRIVATE_DIR        Override path to the private config repo (default: ../homelab-private)
#   HOMELAB_PRIVATE_INVENTORY  Override target inventory directory (default: <private_dir>/inventory)

set -euo pipefail

err() {
  echo "error: $*" >&2
}

main() {
  local repo_root
  repo_root="$(git rev-parse --show-toplevel)"

  local private_dir="${HOMELAB_PRIVATE_DIR:-${repo_root}/../homelab-private}"
  local src_dir="${repo_root}/ansible/inventory.example"
  local dst_dir="${HOMELAB_PRIVATE_INVENTORY:-${private_dir}/inventory}"

  if [[ ! -d "${src_dir}" ]]; then
    err "missing template directory: ${src_dir}"
    exit 1
  fi

  local -a new_secret_files=()
  local src_file rel_path dst_file

  while IFS= read -r -d '' src_file; do
    rel_path="${src_file#"${src_dir}"/}"

    # Keep example-restic-host strictly as a reference template in the public repo.
    if [[ "${rel_path}" == host_vars/example-restic-host/* ]]; then
      continue
    fi

    dst_file="${dst_dir}/${rel_path%.example}"
    if [[ ! -e "${dst_file}" && ! -L "${dst_file}" ]]; then
      mkdir -p "$(dirname "${dst_file}")"
      cp -- "${src_file}" "${dst_file}"
      echo "Created: ${dst_file}"
      [[ "${dst_file}" == *.sops.* ]] && new_secret_files+=("${dst_file}")
    else
      echo "Preserved existing: ${dst_file}"
    fi
  done < <(find "${src_dir}" -type f -print0)

  echo
  echo "Templates copied into: ${dst_dir}"
  if [[ ${#new_secret_files[@]} -gt 0 ]]; then
    echo "Fill in placeholders, then encrypt the new SOPS files:"
    echo "  cd \"${private_dir}\""
    local secret_file
    for secret_file in "${new_secret_files[@]}"; do
      echo "  sops -e -i \"${secret_file#"${private_dir}"/}\""
    done
  fi
}

main "$@"
