#!/usr/bin/env bash
# Подготовка узла кластера (control-plane и worker): containerd, kubeadm, kubelet, kubectl.
# Запускать НА КАЖДОЙ ВМ под root. Проверено на Ubuntu 22.04.
set -euo pipefail

K8S_VERSION="${K8S_VERSION:-1.30}"

echo "==> Отключаем swap (требование kubelet)"
swapoff -a
sed -i.bak '/\bswap\b/s/^/#/' /etc/fstab

echo "==> Загружаем модули ядра для контейнерной сети"
cat >/etc/modules-load.d/k8s.conf <<'EOF'
overlay
br_netfilter
EOF
modprobe overlay
modprobe br_netfilter

echo "==> Параметры sysctl для маршрутизации трафика подов"
cat >/etc/sysctl.d/k8s.conf <<'EOF'
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sysctl --system

echo "==> Устанавливаем containerd"
apt-get update
apt-get install -y ca-certificates curl gnupg apt-transport-https containerd

echo "==> Конфигурируем containerd с cgroup driver systemd"
mkdir -p /etc/containerd
containerd config default >/etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
systemctl enable containerd

echo "==> Добавляем репозиторий Kubernetes ${K8S_VERSION}"
mkdir -p /etc/apt/keyrings
curl -fsSL "https://pkgs.k8s.io/core:/stable:/v${K8S_VERSION}/deb/Release.key" \
  | gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v${K8S_VERSION}/deb/ /" \
  >/etc/apt/sources.list.d/kubernetes.list

echo "==> Устанавливаем kubelet, kubeadm, kubectl и фиксируем версию"
apt-get update
apt-get install -y kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl
systemctl enable kubelet

echo "==> Готово. Узел подготовлен к kubeadm."
