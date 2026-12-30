#!/usr/bin/env bash
#
# Runs the multi-stage Terraform and Ansible bring-up sequence in dependency order,
# with support for listing steps and resuming from a failed step.
#
# Usage:
#   scripts/up.sh [--list] [--from N] [--yes]
#
# Options:
#   --list    Print the ordered steps and exit
#   --from N  Start at 1-based step N to resume after a failure
#   --yes     Pass -auto-approve to terraform apply (default: Terraform prompts per stage)
#
# Environment:
#   HOMELAB_PRIVATE_DIR  Override path to the private config repo (default: ../homelab-private)

set -euo pipefail

# EDIT THIS LIST. Order matters.
#   tf <stage>                      terraform init + apply for terraform/<stage>
#   play <playbook> [ansible args]  playbook path relative to ansible/
STEPS=(
  "tf 00-bootstrap"
  "tf 01-platform"
  "tf 02-workloads"
  "play playbooks/site.yml"
  "tf 03-backups"
)

from=1
auto=""
while [[ $# -gt 0 ]]; do
  case "$1" in
  --list)
    for i in "${!STEPS[@]}"; do echo "$((i + 1)). ${STEPS[$i]}"; done
    exit 0
    ;;
  --from)
    from="${2:?--from needs a number}"
    shift 2
    ;;
  --yes)
    auto="-auto-approve"
    shift
    ;;
  *)
    echo "unknown argument: $1" >&2
    exit 2
    ;;
  esac
done

root="$(git rev-parse --show-toplevel)"
cd "$root"
total=${#STEPS[@]}

if ! [[ "$from" =~ ^[1-9][0-9]*$ ]] || ((from > total)); then
  echo "error: --from must be an integer between 1 and $total (got: $from)" >&2
  exit 2
fi

current=0
trap 'echo >&2; echo "Step $current failed. Fix it, then resume with: scripts/up.sh --from $current" >&2' ERR

for ((n = from; n <= total; n++)); do
  current=$n
  read -ra step <<<"${STEPS[$((n - 1))]}"
  kind="${step[0]}"
  echo "==> [$n/$total] ${STEPS[$((n - 1))]}"
  case "$kind" in
  tf)
    scripts/tf "${step[1]}" init -input=false
    scripts/tf "${step[1]}" apply ${auto:+"$auto"}
    ;;
  play)
    (cd ansible && ../scripts/with-secrets.sh ansible-playbook "${step[@]:1}")
    ;;
  *)
    echo "unknown step type: $kind" >&2
    exit 2
    ;;
  esac
done
echo "All $total steps completed."
