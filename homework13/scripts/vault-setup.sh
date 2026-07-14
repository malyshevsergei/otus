#!/usr/bin/env bash
# Configure Vault after it is running in k8s:
#   1. Enable the Kubernetes auth method
#   2. Enable the database secrets engine
#   3. Configure a MySQL connection
#   4. Create a role with TTL=2m (dynamic password rotation)
#
# Run from your workstation with kubectl access to the cluster.
# Usage: bash scripts/vault-setup.sh

set -euo pipefail

NAMESPACE="vault-demo"
VAULT_POD="vault-0"
VAULT_ADDR="http://127.0.0.1:8200"
ROOT_TOKEN="root"   # dev-mode root token
DB_ROOT_PASS="VaultRootPass1!"
MYSQL_HOST="mysql.vault-demo.svc.cluster.local"

echo "==> Port-forwarding Vault (background)..."
kubectl port-forward -n "$NAMESPACE" "$VAULT_POD" 8200:8200 &
PF_PID=$!
trap "kill $PF_PID 2>/dev/null" EXIT
sleep 3

export VAULT_ADDR VAULT_TOKEN="$ROOT_TOKEN"

echo "==> Checking Vault status..."
vault status

# ── Kubernetes auth ──────────────────────────────────────────────────────────

echo "==> Enabling Kubernetes auth method..."
vault auth enable kubernetes 2>/dev/null || echo "  (already enabled)"

K8S_HOST="https://kubernetes.default.svc"
SA_JWT=$(kubectl exec -n "$NAMESPACE" "$VAULT_POD" -- \
  cat /var/run/secrets/kubernetes.io/serviceaccount/token)
SA_CACERT=$(kubectl exec -n "$NAMESPACE" "$VAULT_POD" -- \
  cat /var/run/secrets/kubernetes.io/serviceaccount/ca.crt)

vault write auth/kubernetes/config \
  token_reviewer_jwt="$SA_JWT" \
  kubernetes_host="$K8S_HOST" \
  kubernetes_ca_cert="$SA_CACERT" \
  issuer="https://kubernetes.default.svc.cluster.local"

echo "==> Creating Vault policy for webapp..."
vault policy write webapp - <<'EOF'
path "database/creds/webapp" {
  capabilities = ["read"]
}
EOF

echo "==> Binding Kubernetes ServiceAccount 'webapp' to policy 'webapp'..."
vault write auth/kubernetes/role/webapp \
  bound_service_account_names=webapp \
  bound_service_account_namespaces="$NAMESPACE" \
  policies=webapp \
  ttl=2m

# ── Database secrets engine ──────────────────────────────────────────────────

echo "==> Enabling database secrets engine..."
vault secrets enable database 2>/dev/null || echo "  (already enabled)"

echo "==> Configuring MySQL connection in Vault..."
vault write database/config/mysql \
  plugin_name=mysql-database-plugin \
  connection_url="{{username}}:{{password}}@tcp(${MYSQL_HOST}:3306)/" \
  allowed_roles="webapp" \
  username="vault" \
  password="$DB_ROOT_PASS"

echo "==> Creating 'webapp' database role (TTL = 2 minutes)..."
vault write database/roles/webapp \
  db_name=mysql \
  creation_statements="CREATE USER '{{name}}'@'%' IDENTIFIED BY '{{password}}';
    GRANT SELECT, INSERT, UPDATE, DELETE ON webapp.* TO '{{name}}'@'%';" \
  revocation_statements="DROP USER IF EXISTS '{{name}}'@'%';" \
  default_ttl="2m" \
  max_ttl="2m"

echo ""
echo "==> Vault configuration complete. Test with:"
echo "    VAULT_TOKEN=$ROOT_TOKEN vault read database/creds/webapp"
echo ""
echo "    Expected output: a username/password pair that expires in 2 minutes."
