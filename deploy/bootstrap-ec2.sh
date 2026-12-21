#!/usr/bin/env bash
# One-time server setup for Ubuntu 24.04 (or 22.04) on a single EC2 instance.
# Run as: sudo bash bootstrap-ec2.sh
set -euo pipefail

NODE_VERSION="14.21.3"   # matches the README; Angular 10 needs Node <= 14
DEPLOY_USER="${SUDO_USER:-ubuntu}"   # user that runs Jenkins, pm2 and owns /var/www/neo

# 1. Swap: Jenkins + Angular build + app on a small instance will otherwise run out of RAM.
if ! swapon --show | grep -q /swapfile; then
  fallocate -l 2G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

# 2. Base packages
apt-get update
apt-get install -y nginx git rsync curl wget xz-utils fontconfig openjdk-21-jre

# 3. Node 14 (system-wide, so the jenkins user and pm2 share it)
case "$(uname -m)" in
  x86_64)  NODE_ARCH=x64 ;;
  aarch64) NODE_ARCH=arm64 ;;
  *) echo "unsupported arch"; exit 1 ;;
esac
curl -fsSL "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-${NODE_ARCH}.tar.xz" \
  | tar -xJ -C /usr/local --strip-components=1
npm install -g pm2

# 4. Jenkins (LTS)
wget -O /etc/apt/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key
echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
  > /etc/apt/sources.list.d/jenkins.list
apt-get update
apt-get install -y jenkins
systemctl stop jenkins

# Run Jenkins as the normal login user so builds, pm2 and deploy files all belong to it.
mkdir -p /etc/systemd/system/jenkins.service.d
printf '[Service]\nUser=%s\nGroup=%s\n' "$DEPLOY_USER" "$DEPLOY_USER" \
  > /etc/systemd/system/jenkins.service.d/override.conf
chown -R "$DEPLOY_USER:$DEPLOY_USER" /var/lib/jenkins /var/cache/jenkins /var/log/jenkins
systemctl daemon-reload
systemctl enable --now jenkins

# 5. Deploy directories owned by the deploy user; nginx reads the frontend dir
mkdir -p /var/www/neo/backend /var/www/neo/frontend
chown -R "$DEPLOY_USER:$DEPLOY_USER" /var/www/neo
chmod -R o+rX /var/www/neo

# 6. nginx site
cp "$(dirname "$0")/nginx-neo.conf" /etc/nginx/sites-available/neo
ln -sf /etc/nginx/sites-available/neo /etc/nginx/sites-enabled/neo
rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl reload nginx

# 7. Boot-time startup (mongod, then pm2) is installed separately once MongoDB is installed
#    and the first deploy has created /var/www/neo/ecosystem.config.js:
#    sudo bash deploy/install-startup.sh

echo
echo "Done. Initial Jenkins admin password:"
cat /var/lib/jenkins/secrets/initialAdminPassword
echo "Next: create /var/www/neo/backend/.env (see docs/CI-CD-GUIDE.md), then open http://<EC2-IP>:8080"
