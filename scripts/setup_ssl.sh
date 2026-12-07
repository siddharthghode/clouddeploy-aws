#!/usr/bin/env bash
# =============================================================================
# Configure HTTPS TLS Certificates for Nginx (Self-Signed or Let's Encrypt)
# Usage:
#   ./scripts/setup_ssl.sh --mode self-signed [--domain localhost]
#   ./scripts/setup_ssl.sh --mode letsencrypt --domain api.example.com --email you@example.com
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

MODE="self-signed"
DOMAIN="localhost"
EMAIL=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode)
      MODE="$2"
      shift 2
      ;;
    --domain)
      DOMAIN="$2"
      shift 2
      ;;
    --email)
      EMAIL="$2"
      shift 2
      ;;
    -h|--help)
      echo "Usage: $0 --mode <self-signed|letsencrypt> [--domain <domain>] [--email <email>]"
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

TEMPLATE="${PROJECT_ROOT}/nginx/conf.d/https.conf.template"
TARGET_CONF="${PROJECT_ROOT}/nginx/conf.d/default.conf"
CERT_DIR="${PROJECT_ROOT}/nginx/certs"

mkdir -p "$CERT_DIR"

if [[ "$MODE" == "self-signed" ]]; then
  echo "[setup_ssl] Generating self-signed TLS certificate for CN=${DOMAIN}..."
  openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
    -keyout "${CERT_DIR}/privkey.pem" \
    -out "${CERT_DIR}/fullchain.pem" \
    -subj "/CN=${DOMAIN}/O=CloudDeploy/C=US" \
    -addext "subjectAltName=DNS:${DOMAIN},DNS:localhost,IP:127.0.0.1" >/dev/null 2>&1

  chmod 600 "${CERT_DIR}/privkey.pem"
  CERT_PATH="/etc/nginx/certs/fullchain.pem"
  KEY_PATH="/etc/nginx/certs/privkey.pem"
  SERVER_NAME="_"

elif [[ "$MODE" == "letsencrypt" ]]; then
  if [[ -z "$DOMAIN" || "$DOMAIN" == "localhost" || -z "$EMAIL" ]]; then
    echo "ERROR: --domain (non-localhost) and --email are required for letsencrypt mode." >&2
    exit 1
  fi

  echo "[setup_ssl] Requesting Let's Encrypt certificate for ${DOMAIN}..."
  PROJECT_NAME="${COMPOSE_PROJECT_NAME:-$(basename "$PROJECT_ROOT" | tr '[:upper:]' '[:lower:]')}"
  CERTBOT_WWW_VOL="${PROJECT_NAME}_certbot_www"
  CERTBOT_CONF_VOL="${PROJECT_NAME}_certbot_conf"

  docker run --rm \
    -v "${CERTBOT_WWW_VOL}:/var/www/certbot" \
    -v "${CERTBOT_CONF_VOL}:/etc/letsencrypt" \
    certbot/certbot certonly \
    --webroot -w /var/www/certbot \
    --non-interactive --agree-tos \
    --email "$EMAIL" \
    -d "$DOMAIN"

  CERT_PATH="/etc/letsencrypt/live/${DOMAIN}/fullchain.pem"
  KEY_PATH="/etc/letsencrypt/live/${DOMAIN}/privkey.pem"
  SERVER_NAME="$DOMAIN"
else
  echo "ERROR: Invalid mode '$MODE'. Use 'self-signed' or 'letsencrypt'." >&2
  exit 1
fi

echo "[setup_ssl] Rendering HTTPS Nginx configuration..."
sed \
  -e "s|__SERVER_NAME__|${SERVER_NAME}|g" \
  -e "s|__SSL_CERT_PATH__|${CERT_PATH}|g" \
  -e "s|__SSL_KEY_PATH__|${KEY_PATH}|g" \
  "$TEMPLATE" > "$TARGET_CONF"

if docker compose -f "${PROJECT_ROOT}/docker-compose.yml" ps -q nginx >/dev/null 2>&1 && \
   [[ -n "$(docker compose -f "${PROJECT_ROOT}/docker-compose.yml" ps -q nginx)" ]]; then
  echo "[setup_ssl] Testing and reloading Nginx configuration..."
  docker compose -f "${PROJECT_ROOT}/docker-compose.yml" exec -T nginx nginx -t
  docker compose -f "${PROJECT_ROOT}/docker-compose.yml" exec -T nginx nginx -s reload
fi

echo "[setup_ssl] HTTPS setup complete (${MODE})."
