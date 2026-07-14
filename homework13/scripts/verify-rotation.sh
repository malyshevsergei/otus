#!/usr/bin/env bash
# Verify that Vault is issuing new DB credentials and that the webapp
# picks them up automatically.
#
# Run from your workstation with kubectl access.
# Usage: bash scripts/verify-rotation.sh

set -euo pipefail

NAMESPACE="vault-demo"
VAULT_POD="vault-0"
ROOT_TOKEN="root"

echo "==> Port-forwarding Vault..."
kubectl port-forward -n "$NAMESPACE" "$VAULT_POD" 8200:8200 &
PF_PID=$!
trap "kill $PF_PID 2>/dev/null" EXIT
sleep 2

export VAULT_ADDR="http://127.0.0.1:8200" VAULT_TOKEN="$ROOT_TOKEN"

echo ""
echo "=== Credential rotation test (watch for username change every ~2 min) ==="
echo ""

PREV_USER=""
for i in $(seq 1 6); do
  RESULT=$(vault read -format=json database/creds/webapp)
  USER=$(echo "$RESULT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['data']['username'])")
  PASS=$(echo "$RESULT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['data']['password'])")
  TTL=$(echo  "$RESULT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['lease_duration'])")

  STATUS="new"
  [[ "$USER" == "$PREV_USER" ]] && STATUS="same"
  PREV_USER="$USER"

  printf "[%s] #%d  user=%-28s  ttl=%ds  (%s)\n" \
    "$(date +%H:%M:%S)" "$i" "$USER" "$TTL" "$STATUS"

  [[ $i -lt 6 ]] && sleep 30
done

echo ""
echo "==> Checking webapp pod sees current creds..."
WEBAPP_POD=$(kubectl get pods -n "$NAMESPACE" -l app=webapp \
  -o jsonpath='{.items[0].metadata.name}')

echo "  Pod: $WEBAPP_POD"
echo "  /vault/secrets/db-creds:"
kubectl exec -n "$NAMESPACE" "$WEBAPP_POD" -c webapp -- \
  cat /vault/secrets/db-creds 2>/dev/null || \
  echo "  (file not readable from main container — check vault-agent logs)"

echo ""
echo "==> Vault Agent sidecar logs (last 20 lines):"
kubectl logs -n "$NAMESPACE" "$WEBAPP_POD" -c vault-agent --tail=20
