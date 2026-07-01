#!/usr/bin/env bash
# Логический бэкап всех ресурсов кластера в YAML.
# Запускать там, где настроен kubectl (master или рабочая станция).
set -euo pipefail

BACKUP_DIR="${BACKUP_DIR:-./cluster-backup}"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
OUT_DIR="${BACKUP_DIR}/${TIMESTAMP}"

mkdir -p "${OUT_DIR}"

echo "==> Дамп всех ресурсов во всех namespace'ах"
kubectl get all --all-namespaces -o yaml >"${OUT_DIR}/all-resources.yaml"

echo "==> Дамп остальных важных объектов по namespace'ам"
for ns in $(kubectl get ns -o jsonpath='{.items[*].metadata.name}'); do
  kubectl get configmap,secret,pvc,ingress,serviceaccount,role,rolebinding \
    -n "${ns}" -o yaml >"${OUT_DIR}/ns-${ns}.yaml" 2>/dev/null || true
done

echo "==> Дамп кластерных объектов"
kubectl get pv,storageclass,clusterrole,clusterrolebinding,namespace \
  -o yaml >"${OUT_DIR}/cluster-scoped.yaml"

echo "==> Упаковываем в архив"
tar czf "${BACKUP_DIR}/cluster-backup-${TIMESTAMP}.tar.gz" -C "${BACKUP_DIR}" "${TIMESTAMP}"
rm -rf "${OUT_DIR}"

echo "==> Готово: ${BACKUP_DIR}/cluster-backup-${TIMESTAMP}.tar.gz"
