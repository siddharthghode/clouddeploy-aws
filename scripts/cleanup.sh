#!/usr/bin/env bash
# =============================================================================
# Cleanup Local Docker Stack or Destroy Provisioned AWS Infrastructure
# Usage:
#   ./scripts/cleanup.sh --target local [--volumes]
#   ./scripts/cleanup.sh --target aws
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

TARGET=""
REMOVE_VOLUMES=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target)
      TARGET="$2"
      shift 2
      ;;
    --volumes)
      REMOVE_VOLUMES=true
      shift
      ;;
    -h|--help)
      echo "Usage: $0 --target <local|aws> [--volumes]"
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

if [[ -z "$TARGET" ]]; then
  echo "ERROR: --target <local|aws> is required." >&2
  exit 1
fi

if [[ "$TARGET" == "local" ]]; then
  cd "$PROJECT_ROOT"
  echo "[cleanup] Stopping local Docker Compose stack..."
  if [[ "$REMOVE_VOLUMES" == "true" ]]; then
    docker compose down -v --remove-orphans
  else
    docker compose down --remove-orphans
  fi
  echo "[cleanup] Local Docker cleanup completed."

elif [[ "$TARGET" == "aws" ]]; then
  TF_DIR="${PROJECT_ROOT}/terraform"
  if ! command -v terraform >/dev/null 2>&1; then
    echo "ERROR: terraform is not installed." >&2
    exit 1
  fi
  cd "$TF_DIR"
  echo "[cleanup] WARNING: This will destroy all Terraform-managed AWS resources."
  echo "[cleanup] Note: Non-empty S3 buckets fail deletion unless s3_force_destroy=true or emptied first."
  read -r -p "Type 'destroy' to confirm AWS teardown: " confirm
  if [[ "$confirm" == "destroy" ]]; then
    terraform destroy
    echo "[cleanup] AWS resources destroyed."
  else
    echo "[cleanup] AWS teardown cancelled."
  fi
else
  echo "ERROR: Invalid target '$TARGET'. Use 'local' or 'aws'." >&2
  exit 1
fi
