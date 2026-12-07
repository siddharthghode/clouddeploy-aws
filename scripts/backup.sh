#!/usr/bin/env bash
# =============================================================================
# Automated PostgreSQL Backup Script with Local Retention & S3 Upload (IAM Role)
# Usage: ./scripts/backup.sh
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
BACKUP_DIR="${PROJECT_ROOT}/backups"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"

cd "$PROJECT_ROOT"

if [[ ! -f ".env" ]]; then
  echo "ERROR: .env file not found." >&2
  exit 1
fi

set -a
# shellcheck disable=SC1091
source .env
set +a

mkdir -p "$BACKUP_DIR"

DB_NAME="${POSTGRES_DB:-clouddeploy}"
DB_USER="${POSTGRES_USER:-clouddeploy_user}"
RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-7}"
BACKUP_FILE="${BACKUP_DIR}/${DB_NAME}_${TIMESTAMP}.sql.gz"

echo "[backup] Dumping PostgreSQL database '${DB_NAME}'..."
docker compose exec -T db pg_dump -U "$DB_USER" "$DB_NAME" | gzip -9 > "$BACKUP_FILE"

if [[ ! -s "$BACKUP_FILE" ]]; then
  echo "ERROR: Backup file is empty: ${BACKUP_FILE}" >&2
  exit 1
fi

echo "[backup] Created local backup: ${BACKUP_FILE} ($(du -h "$BACKUP_FILE" | cut -f1))"

if [[ -n "${AWS_S3_BUCKET_NAME:-}" ]]; then
  if ! command -v aws >/dev/null 2>&1; then
    echo "ERROR: AWS_S3_BUCKET_NAME is set but 'aws' CLI is not installed." >&2
    exit 1
  fi
  S3_PREFIX="${AWS_S3_BACKUP_PREFIX:-backups/}"
  S3_URI="s3://${AWS_S3_BUCKET_NAME}/${S3_PREFIX%/}/$(basename "$BACKUP_FILE")"
  echo "[backup] Uploading backup to ${S3_URI} using EC2 IAM Role..."
  aws s3 cp "$BACKUP_FILE" "$S3_URI" --sse AES256 --region "${AWS_REGION:-us-east-1}"
  echo "[backup] S3 upload complete."
else
  echo "[backup] AWS_S3_BUCKET_NAME not configured; skipping S3 upload."
fi

echo "[backup] Pruning local backups older than ${RETENTION_DAYS} days..."
find "$BACKUP_DIR" -type f -name "*.sql.gz" -mtime +"$RETENTION_DAYS" -delete

echo "[backup] Backup workflow completed."
