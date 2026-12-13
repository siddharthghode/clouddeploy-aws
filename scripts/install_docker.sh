#!/usr/bin/env bash
# =============================================================================
# Install Docker Engine, Docker Compose v2, Git, and AWS CLI v2 on Ubuntu LTS
# =============================================================================
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Please run as root (e.g., sudo ./scripts/install_docker.sh)" >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

echo "[install_docker] Installing system prerequisites..."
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

if ! command -v docker >/dev/null 2>&1; then
  echo "[install_docker] Adding official Docker APT repository..."
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc

  # shellcheck disable=SC1091
  . /etc/os-release
  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" \
    > /etc/apt/sources.list.d/docker.list

  apt-get update -y
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
else
  echo "[install_docker] Docker is already installed: $(docker --version)"
fi

systemctl enable docker
systemctl start docker

TARGET_USER="${SUDO_USER:-ubuntu}"
if id -u "$TARGET_USER" >/dev/null 2>&1; then
  usermod -aG docker "$TARGET_USER"
  echo "[install_docker] Added $TARGET_USER to docker group."
fi

if ! command -v aws >/dev/null 2>&1; then
  echo "[install_docker] Installing AWS CLI v2..."
  curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o /tmp/awscliv2.zip
  unzip -q /tmp/awscliv2.zip -d /tmp
  /tmp/aws/install
  rm -rf /tmp/aws /tmp/awscliv2.zip
fi

echo "[install_docker] Installation complete."
docker --version
docker compose version
aws --version
