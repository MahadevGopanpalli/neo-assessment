#!/usr/bin/env bash
# Makes MongoDB and the pm2 backend start automatically on every boot.
# Run from the repo/deploy copy on the server: sudo bash deploy/install-startup.sh
set -euo pipefail
cd "$(dirname "$0")"

# 1. MongoDB: fix ownership left by any manual `sudo mongod` run, then enable at boot.
if systemctl list-unit-files mongod.service >/dev/null 2>&1; then
  chown -R mongodb:mongodb /var/lib/mongodb /var/log/mongodb 2>/dev/null || true
  rm -f /tmp/mongodb-27017.sock
  systemctl enable --now mongod
else
  echo "mongod.service not found. Install MongoDB from the official apt repo first." >&2
  exit 1
fi

# 2. Remove the older pm2-<user> resurrect service so only one mechanism starts pm2.
systemctl disable --now pm2-ubuntu 2>/dev/null || true

# 3. Install and enable our ordered startup service.
cp neo-startup.service /etc/systemd/system/neo-startup.service
systemctl daemon-reload
systemctl enable --now neo-startup

systemctl --no-pager --lines=0 status mongod neo-startup
sudo -u ubuntu PM2_HOME=/home/ubuntu/.pm2 /usr/local/bin/pm2 status
