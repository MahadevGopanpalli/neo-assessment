#!/usr/bin/env bash
# One-time: install Docker Engine + Compose plugin and let the Jenkins user (ubuntu) run docker.
# Run on the server: sudo bash deploy/docker/install-docker.sh
set -euo pipefail

DEPLOY_USER="${SUDO_USER:-ubuntu}"

if ! command -v docker >/dev/null 2>&1; then
  curl -fsSL https://get.docker.com | sh      # Docker's official convenience script
fi

systemctl enable --now docker
usermod -aG docker "$DEPLOY_USER"
# Jenkins runs as $DEPLOY_USER, so it must restart to pick up the new group.
systemctl restart jenkins

docker --version
docker compose version
echo "Done. Log out and back in so your own shell gets the docker group."
