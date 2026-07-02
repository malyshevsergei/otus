#!/usr/bin/env bash
# Install Salt minion and point it at the master.
# Run on each minion host as root.
# Usage: bash install-minion.sh <MASTER_IP> <MINION_ID> <ROLE>
#   ROLE: web | db | master (sets the 'role' grain used in states and iptables)

set -euo pipefail

MASTER_IP="${1:?Usage: $0 <MASTER_IP> <MINION_ID> <ROLE>}"
MINION_ID="${2:?Usage: $0 <MASTER_IP> <MINION_ID> <ROLE>}"
ROLE="${3:-web}"

echo "==> Installing Salt minion..."
curl -fsSL https://github.com/saltstack/salt-install-guide/releases/latest/download/salt.sources \
  | tee /etc/apt/sources.list.d/salt.sources > /dev/null
apt-get update -qq
apt-get install -y salt-minion

echo "==> Configuring minion (master=$MASTER_IP, id=$MINION_ID, role=$ROLE)..."
cat > /etc/salt/minion <<EOF
master: ${MASTER_IP}
id: ${MINION_ID}
log_level: info

# Set role grain for state targeting
grains:
  role: ${ROLE}
EOF

echo "==> Enabling and starting salt-minion..."
systemctl enable --now salt-minion

echo ""
echo "Minion '$MINION_ID' (role=$ROLE) is running and connecting to $MASTER_IP."
echo "On the master, accept the key with:"
echo "  salt-key -a $MINION_ID"
