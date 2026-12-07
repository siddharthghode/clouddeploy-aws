#!/usr/bin/env bash
# =============================================================================
# End-to-End Local Docker Stack Verification
# Tests Docker Compose build, PostgreSQL isolation, Django API + migrations,
# Nginx HTTP & HTTPS reverse proxy, health checks, and PostgreSQL backup.
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CREATED_ENV=false
ORIG_NGINX_CONF=""

cleanup() {
  echo "[test_live_stack] Cleaning up test stack and restoring config..."
  if [[ -n "$ORIG_NGINX_CONF" ]]; then
    printf '%s' "$ORIG_NGINX_CONF" > "${PROJECT_ROOT}/nginx/conf.d/default.conf"
  fi
  rm -f "${PROJECT_ROOT}/nginx/certs/privkey.pem" "${PROJECT_ROOT}/nginx/certs/fullchain.pem"
  rm -rf "${PROJECT_ROOT}/backups"
  docker compose -f "${PROJECT_ROOT}/docker-compose.yml" down -v --remove-orphans >/dev/null 2>&1 || true
  if [[ "$CREATED_ENV" == "true" ]]; then
    rm -f "${PROJECT_ROOT}/.env"
  fi
}
trap cleanup EXIT

cd "$PROJECT_ROOT"
ORIG_NGINX_CONF="$(cat "${PROJECT_ROOT}/nginx/conf.d/default.conf")"

if [[ ! -f ".env" ]]; then
  cp .env.example .env
  sed -i 's/change-me-strong-db-password/local-test-pg-pass-987654/' .env
  sed -i 's/change-me-to-a-long-random-50-char-secret-key/local-test-django-secret-key-9876543210/' .env
  CREATED_ENV=true
fi

echo "[test_live_stack] 1. Validating docker-compose.yml..."
docker compose config --quiet

echo "[test_live_stack] 2. Building and starting db, web, nginx..."
docker compose up -d --build

echo "[test_live_stack] 3. Waiting for services to pass healthchecks..."
for i in $(seq 1 30); do
  WEB_HEALTH=$(docker inspect --format='{{.State.Health.Status}}' clouddeploy-web 2>/dev/null || echo "starting")
  NGINX_HEALTH=$(docker inspect --format='{{.State.Health.Status}}' clouddeploy-nginx 2>/dev/null || echo "starting")
  if [[ "$WEB_HEALTH" == "healthy" && "$NGINX_HEALTH" == "healthy" ]]; then
    break
  fi
  sleep 2
done

docker compose ps

echo "[test_live_stack] 4. Running Django unit tests inside container (with SQLite test runner)..."
docker compose exec -T -e USE_SQLITE=true web python manage.py test api --verbosity=2

echo "[test_live_stack] 5. Verifying Nginx + Django /api/health/ over HTTP..."
curl -fsS http://127.0.0.1/nginx-health | grep -q "ok"
HEALTH_JSON=$(curl -fsS http://127.0.0.1/api/health/)
echo "  HTTP /api/health/: $HEALTH_JSON"
echo "$HEALTH_JSON" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["status"] == "healthy"
assert d["checks"]["database"]["status"] == "healthy"
assert d["checks"]["database"]["engine"] == "postgresql"
'

echo "[test_live_stack] 6. Verifying PostgreSQL CRUD persistence via /api/deployments/..."
CREATED=$(curl -fsS -X POST http://127.0.0.1/api/deployments/ \
  -H "Content-Type: application/json" \
  -d '{"service_name":"verify-api","version":"1.0.0","environment":"dev","status":"succeeded"}')
REC_ID=$(echo "$CREATED" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
curl -fsS "http://127.0.0.1/api/deployments/${REC_ID}/" | grep -q "verify-api"
curl -fsS -X DELETE "http://127.0.0.1/api/deployments/${REC_ID}/" >/dev/null

echo "[test_live_stack] 7. Enabling self-signed HTTPS and testing TLS + HTTP->HTTPS redirect..."
./scripts/setup_ssl.sh --mode self-signed --domain localhost
sleep 2
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1/api/health/)
if [[ "$HTTP_CODE" != "301" ]]; then
  echo "ERROR: Expected 301 redirect from HTTP to HTTPS, got ${HTTP_CODE}" >&2
  exit 1
fi
HTTPS_HEALTH=$(curl -kfsS https://127.0.0.1/api/health/)
echo "  HTTPS /api/health/: $HTTPS_HEALTH"

echo "[test_live_stack] 8. Running scripts/health_check.sh..."
./scripts/health_check.sh

echo "[test_live_stack] 9. Running PostgreSQL backup script..."
./scripts/backup.sh
gzip -t backups/*.sql.gz

echo "[test_live_stack] ALL LIVE STACK CHECKS PASSED!"
