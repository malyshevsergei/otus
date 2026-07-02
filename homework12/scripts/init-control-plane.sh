#!/usr/bin/env bash
# Инициализация control-plane узла и установка CNI (Calico).
# Запускать ТОЛЬКО на master-узле под root, после install-prerequisites.sh.
set -euo pipefail

POD_CIDR="${POD_CIDR:-10.244.0.0/16}"
# IP, который worker-узлы будут использовать для подключения к API-серверу.
API_ADVERTISE_IP="${API_ADVERTISE_IP:-$(hostname -I | awk '{print $1}')}"

echo "==> kubeadm init (advertise ${API_ADVERTISE_IP}, pod CIDR ${POD_CIDR})"
kubeadm init \
  --apiserver-advertise-address="${API_ADVERTISE_IP}" \
  --pod-network-cidr="${POD_CIDR}"

echo "==> Настраиваем kubeconfig для root"
mkdir -p "$HOME/.kube"
cp -f /etc/kubernetes/admin.conf "$HOME/.kube/config"
chown "$(id -u):$(id -g)" "$HOME/.kube/config"

echo "==> Устанавливаем CNI Calico"
kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.28.0/manifests/calico.yaml

echo "==> Команда для присоединения worker-узлов (сохраните её):"
kubeadm token create --print-join-command | tee /root/kubeadm-join-command.sh
chmod +x /root/kubeadm-join-command.sh

echo "==> Control-plane готов. Проверьте: kubectl get nodes"
