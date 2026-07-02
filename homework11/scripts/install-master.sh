#!/usr/bin/env bash
# Install and configure Salt master.
# Run on the master host as root.
# Usage: bash install-master.sh

set -euo pipefail

SALT_VERSION="3007"
MASTER_CONF_SRC="${1:-/tmp/master.conf}"

echo "==> Installing Salt master (version $SALT_VERSION)..."
curl -fsSL https://github.com/saltstack/salt-install-guide/releases/latest/download/salt.sources \
  | tee /etc/apt/sources.list.d/salt.sources > /dev/null
apt-get update -qq
apt-get install -y salt-master

echo "==> Deploying master configuration..."
if [[ -f "$MASTER_CONF_SRC" ]]; then
  cp "$MASTER_CONF_SRC" /etc/salt/master
else
  echo "  WARNING: $MASTER_CONF_SRC not found — using Salt defaults"
fi

echo "==> Creating Salt file roots..."
mkdir -p /srv/salt /srv/pillar

echo "==> Enabling and starting salt-master..."
systemctl enable --now salt-master

echo "==> Waiting for master to be ready..."
sleep 3
systemctl is-active salt-master

echo ""
echo "Salt master installed. Next steps:"
echo "  1. Copy salt/ → /srv/salt/ and pillar/ → /srv/pillar/ on this host"
echo "  2. Run install-minion.sh on each minion, pointing MASTER_IP here"
echo "  3. Accept keys: salt-key -A"
