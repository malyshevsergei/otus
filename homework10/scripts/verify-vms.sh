#!/usr/bin/env bash
# Verify that all VMs from terraform output are reachable via SSH.
# Run from homework10/ directory after terraform apply.
# Usage: bash scripts/verify-vms.sh

set -euo pipefail

TERRAFORM_DIR="$(dirname "$0")/../terraform"

echo "==> Reading Terraform outputs..."
cd "$TERRAFORM_DIR"

VM_IPS=$(terraform output -json vm_ip_addresses | \
  python3 -c "import sys,json,re; d=json.load(sys.stdin); [print(re.search(r'ip=([^/]+)', v).group(1)) for v in d.values()]")

VM_USER=$(terraform output -raw vm_ssh_user 2>/dev/null || echo "ubuntu")

echo ""
echo "==> Checking SSH connectivity for each VM..."
ALL_OK=true

for IP in $VM_IPS; do
  printf "  %-20s " "$IP"
  if ssh -o StrictHostKeyChecking=no \
         -o ConnectTimeout=10 \
         -o BatchMode=yes \
         "${VM_USER}@${IP}" "hostname && uptime" 2>/dev/null; then
    echo "  [OK]"
  else
    echo "  [FAIL]"
    ALL_OK=false
  fi
done

echo ""
if $ALL_OK; then
  echo "All VMs are reachable."
else
  echo "Some VMs failed the connectivity check."
  exit 1
fi
