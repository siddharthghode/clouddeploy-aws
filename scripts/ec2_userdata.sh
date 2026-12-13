#!/usr/bin/env bash
# =============================================================================
# EC2 Cloud-Init Bootstrap Script (rendered by Terraform templatefile)
# Installs Docker, Docker Compose, Git, AWS CLI v2, clones CloudDeploy,
# generates local runtime secrets, and launches the application stack.
# =============================================================================
set -euo pipefail
exec > >(tee /var/log/clouddeploy-bootstrap.log | logger -t clouddeploy-bootstrap -s 2>/dev/console) 2>&1

export DEBIAN_FRONTEND=noninteractive
APP_DIR="/opt/clouddeploy"
# Substituted by Terraform templatefile() in terraform/main.tf.
# shellcheck disable=SC2154
REPO_URL="${github_repo_url}"
# shellcheck disable=SC2154
BRANCH="${github_branch}"
# shellcheck disable=SC2154
S3_BUCKET="${s3_bucket_name}"
# shellcheck disable=SC2154
REGION="${aws_region}"

echo "[bootstrap] Updating OS packages and installing prerequisites..."
apt-get update -y
apt-get install -y --no-install-recommends \
  ca-certificates \
  curl \
  git \
  gnupg \
  jq \
  lsb-release \
  openssl \
  ufw \
  unzip

echo "[bootstrap] Installing Docker Engine and Docker Compose plugin..."
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc

# shellcheck disable=SC1091
CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")
ARCH=$(dpkg --print-architecture)
echo "deb [arch=$ARCH signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $CODENAME stable" \
  > /etc/apt/sources.list.d/docker.list

apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable docker
systemctl start docker

if id -u ubuntu >/dev/null 2>&1; then
  usermod -aG docker ubuntu
fi

echo "[bootstrap] Installing AWS CLI v2..."
if ! command -v aws >/dev/null 2>&1; then
  curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o /tmp/awscliv2.zip
  unzip -q /tmp/awscliv2.zip -d /tmp
  /tmp/aws/install
  rm -rf /tmp/aws /tmp/awscliv2.zip
fi

echo "[bootstrap] Configuring host firewall (UFW)..."
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

echo "[bootstrap] Cloning repository into $APP_DIR..."
if [ ! -d "$APP_DIR/.git" ]; then
  git clone --branch "$BRANCH" "$REPO_URL" "$APP_DIR"
else
  git -C "$APP_DIR" fetch origin
  git -C "$APP_DIR" checkout "$BRANCH"
  git -C "$APP_DIR" pull --ff-only origin "$BRANCH"
fi

cd "$APP_DIR"

if [ ! -f "$APP_DIR/.env" ]; then
  echo "[bootstrap] Generating .env with unique runtime secrets..."
  DJANGO_SECRET=$(openssl rand -hex 32)
  DB_PASSWORD=$(openssl rand -hex 24)
  IMDS_TOKEN=$(curl -sX PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 60" || true)
  PUBLIC_IP=$(curl -s -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" "http://169.254.169.254/latest/meta-data/public-ipv4" || echo "localhost")

  cat > "$APP_DIR/.env" <<EOF
DJANGO_SECRET_KEY=$DJANGO_SECRET
DJANGO_DEBUG=False
DJANGO_ALLOWED_HOSTS=localhost,127.0.0.1,$PUBLIC_IP
APP_ENV=production
APP_VERSION=1.0.0
POSTGRES_DB=clouddeploy
POSTGRES_USER=clouddeploy_user
POSTGRES_PASSWORD=$DB_PASSWORD
POSTGRES_HOST=db
POSTGRES_PORT=5432
AWS_REGION=$REGION
AWS_S3_BUCKET_NAME=$S3_BUCKET
AWS_S3_BACKUP_PREFIX=backups/
AWS_S3_UPLOAD_PREFIX=uploads/
DOMAIN_NAME=$PUBLIC_IP
GITHUB_REPO_URL=$REPO_URL
GITHUB_BRANCH=$BRANCH
BACKUP_RETENTION_DAYS=7
EOF
  chmod 600 "$APP_DIR/.env"
fi

if id -u ubuntu >/dev/null 2>&1; then
  chown -R ubuntu:ubuntu "$APP_DIR"
fi

echo "[bootstrap] Generating initial self-signed TLS certificate and starting stack..."
bash "$APP_DIR/scripts/setup_ssl.sh" --mode self-signed || true
docker compose -f "$APP_DIR/docker-compose.yml" up -d --build

echo "[bootstrap] CloudDeploy EC2 initialization completed."
