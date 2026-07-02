#!/usr/bin/env bash
# Присоединение worker-узла к кластеру.
# Запускать на КАЖДОМ worker под root, после install-prerequisites.sh.
#
# Использование:
#   ./join-worker.sh "kubeadm join 192.168.1.101:6443 --token ... --discovery-token-ca-cert-hash sha256:..."
#
# Команду join выдаёт init-control-plane.sh (сохранена в /root/kubeadm-join-command.sh на master).
# Пересоздать при необходимости: kubeadm token create --print-join-command
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "ОШИБКА: передайте команду 'kubeadm join ...' первым аргументом (в кавычках)." >&2
  exit 1
fi

echo "==> Присоединяем узел к кластеру"
eval "$*"

echo "==> Готово. На master проверьте: kubectl get nodes"
