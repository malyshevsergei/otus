#!/usr/bin/env bash
# Снимок базы etcd control-plane узла.
# Запускать на master под root. Использует etcdctl через контейнер kube-apiserver-сертификаты.
set -euo pipefail

BACKUP_DIR="${BACKUP_DIR:-/var/backups/etcd}"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
SNAPSHOT="${BACKUP_DIR}/etcd-snapshot-${TIMESTAMP}.db"

mkdir -p "${BACKUP_DIR}"

echo "==> Создаём снимок etcd -> ${SNAPSHOT}"
ETCDCTL_API=3 etcdctl \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  snapshot save "${SNAPSHOT}"

echo "==> Проверяем целостность снимка"
ETCDCTL_API=3 etcdctl --write-out=table snapshot status "${SNAPSHOT}"

echo "==> Также сохраняем PKI и статические манифесты control-plane"
tar czf "${BACKUP_DIR}/k8s-pki-${TIMESTAMP}.tar.gz" \
  /etc/kubernetes/pki \
  /etc/kubernetes/manifests

echo "==> Удаляем снимки старше 7 дней"
find "${BACKUP_DIR}" -name 'etcd-snapshot-*.db' -mtime +7 -delete
find "${BACKUP_DIR}" -name 'k8s-pki-*.tar.gz' -mtime +7 -delete

echo "==> Готово. Бэкап: ${SNAPSHOT}"
echo "    Восстановление: etcdctl snapshot restore ${SNAPSHOT} --data-dir /var/lib/etcd-restore"
