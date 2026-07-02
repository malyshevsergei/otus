#!/usr/bin/env bash
# Установка ingress-nginx контроллера.
# Запускать на master (там, где настроен kubectl).
#
# Для bare-metal кластера (kubeadm на ВМ) используется вариант с hostNetwork/NodePort.
set -euo pipefail

INGRESS_VERSION="${INGRESS_VERSION:-controller-v1.11.2}"

echo "==> Устанавливаем ingress-nginx (${INGRESS_VERSION}, baremetal)"
kubectl apply -f "https://raw.githubusercontent.com/kubernetes/ingress-nginx/${INGRESS_VERSION}/deploy/static/provider/baremetal/deploy.yaml"

echo "==> Ждём готовности контроллера"
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=180s

echo "==> NodePort'ы контроллера:"
kubectl get svc -n ingress-nginx ingress-nginx-controller

echo "==> Готово. Портал будет доступен по http://<IP-любого-узла>:<HTTP-NodePort>"
