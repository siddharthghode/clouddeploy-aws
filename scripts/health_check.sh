#!/usr/bin/env bash
# =============================================================================
# Verify Container Health, Nginx Reverse Proxy, Django API, and EC2 IAM S3
# Usage: ./scripts/health_check.sh [--url https://localhost]
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
BASE_URL="${1:-}"

cd "$PROJECT_ROOT"

if [[ -f ".env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi

echo "[health_check] 1. Checking Docker Compose container states..."
docker compose ps

for svc in db web nginx; do
  cid=$(docker compose ps -q "$svc" || true)
  if [[ -z "$cid" ]]; then
    echo "ERROR: Container for service '$svc' is not running." >&2
    exit 1
  fi
  status=$(docker inspect --format='{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$cid")
  echo "  - Service $svc status: $status"
  if [[ "$status" != "healthy" && "$status" != "running" ]]; then
    echo "ERROR: Service $svc is unhealthy ($status)." >&2
    exit 1
  fi
done

if [[ -z "$BASE_URL" ]]; then
  if curl -kfsS "https://127.0.0.1/nginx-health" >/dev/null 2>&1; then
    BASE_URL="https://127.0.0.1"
  else
    BASE_URL="http://127.0.0.1"
  fi
fi

echo "[health_check] 2. Checking Nginx proxy health at ${BASE_URL}/nginx-health..."
curl -kfsS "${BASE_URL}/nginx-health" >/dev/null
echo "  - Nginx proxy responded OK."

echo "[health_check] 3. Checking Django REST API health at ${BASE_URL}/api/health/..."
API_RESPONSE=$(curl -kfsS "${BASE_URL}/api/health/")
echo "  - API response: ${API_RESPONSE}"

echo "$API_RESPONSE" | python3 -c '
import json, sys
data = json.load(sys.stdin)
assert data.get("status") == "healthy", f"Unexpected API status: {data}"
assert data["checks"]["database"]["status"] == "healthy", f"DB unhealthy: {data}"
'

if [[ -n "${AWS_S3_BUCKET_NAME:-}" ]] && command -v aws >/dev/null 2>&1; then
  echo "[health_check] 4. Verifying S3 access via EC2 IAM role for s3://${AWS_S3_BUCKET_NAME}..."
  aws sts get-caller-identity --output text
  aws s3 ls "s3://${AWS_S3_BUCKET_NAME}" >/dev/null
  echo "  - S3 IAM role access verified."
else
  echo "[health_check] 4. S3 CLI check skipped (AWS_S3_BUCKET_NAME unset or aws CLI not installed)."
fi

echo "[health_check] All checks passed."
