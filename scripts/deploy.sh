#!/usr/bin/env bash
# =============================================================================
# Pull latest code from GitHub, build containers, and verify live deployment
# Usage: ./scripts/deploy.sh [--skip-pull]
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SKIP_PULL=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --skip-pull)
      SKIP_PULL=true
      shift
      ;;
    -h|--help)
      echo "Usage: $0 [--skip-pull]"
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

cd "$PROJECT_ROOT"

if [[ ! -f ".env" ]]; then
  echo "ERROR: .env file not found in ${PROJECT_ROOT}." >&2
  echo "Copy .env.example to .env and configure strong secrets first." >&2
  exit 1
fi

# Load non-secret defaults safely
set -a
# shellcheck disable=SC1091
source .env
set +a

BRANCH="${GITHUB_BRANCH:-main}"

if [[ "$SKIP_PULL" == "false" ]] && [[ -d ".git" ]]; then
  if git remote get-url origin >/dev/null 2>&1; then
    echo "[deploy] Pulling latest changes from origin/${BRANCH}..."
    git fetch origin "$BRANCH"
    git pull --ff-only origin "$BRANCH"
  else
    echo "[deploy] No git remote 'origin' configured; skipping git pull."
  fi
fi

echo "[deploy] Validating Docker Compose configuration..."
docker compose config --quiet

echo "[deploy] Building and starting containers..."
docker compose up -d --build --remove-orphans

echo "[deploy] Waiting for services to become healthy..."
sleep 5
"${SCRIPT_DIR}/health_check.sh"

echo "[deploy] Deployment succeeded."
