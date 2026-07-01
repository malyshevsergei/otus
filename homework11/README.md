# Homework 11: Kubernetes-кластер (kubeadm) + деплой веб-портала + бэкапы

Развёртывание кластера Kubernetes на виртуальных машинах через **kubeadm**,
автоматический деплой веб-портала **WordPress + MySQL** с использованием
ConfigMap, Secret, PVC, Ingress, и настройка бэкапа конфигурации кластера
(снимок etcd + логический дамп ресурсов).

ВМ можно поднять из [homework10](../homework10) (Terraform на Proxmox):
`vm-web-01` → control-plane, `vm-web-02` / `vm-db-01` → worker'ы.

## Архитектура

```
                    ┌───────────────────────────────────────────────┐
   http://          │                Kubernetes cluster             │
   webportal.local  │                                               │
        │           │   ┌─────────────────────────────────────┐     │
        ▼           │   │        ingress-nginx (NodePort)      │     │
  ┌───────────┐     │   └───────────────────┬─────────────────┘     │
  │ /etc/hosts│─────┼──────────────────────►│                       │
  │  → node IP│     │                        ▼                      │
  └───────────┘     │              ┌───────────────────┐            │
                    │              │ Service wordpress  │            │
                    │              │     (ClusterIP)    │            │
                    │              └─────────┬──────────┘            │
                    │                        ▼                       │
                    │        ┌──────────────────────────────┐       │
                    │        │  Deployment wordpress (x2)    │       │
                    │        │  env ← ConfigMap + Secret     │       │
                    │        │  vol ← wordpress-pvc          │       │
                    │        └───────────────┬──────────────┘       │
                    │                        ▼ mysql:3306            │
                    │        ┌──────────────────────────────┐       │
                    │        │  Deployment mysql (x1)        │       │
                    │        │  env ← ConfigMap + Secret     │       │
                    │        │  vol ← mysql-pvc              │       │
                    │        └──────────────────────────────┘       │
                    │                                               │
                    │   control-plane: etcd ──► CronJob snapshot    │
                    └───────────────────────────────────────────────┘
```

Узлы кластера:

| Роль          | Пример ВМ    | Компоненты                                  |
|---------------|--------------|---------------------------------------------|
| control-plane | vm-web-01    | kube-apiserver, etcd, scheduler, controller |
| worker        | vm-web-02    | kubelet, kube-proxy, поды портала           |
| worker        | vm-db-01     | kubelet, kube-proxy, поды портала           |

CNI — **Calico** (pod CIDR `10.244.0.0/16`), Ingress — **ingress-nginx** (baremetal/NodePort).

## Структура файлов

```
homework11/
├── Makefile
├── README.md
├── scripts/
│   ├── install-prerequisites.sh   # containerd + kubeadm/kubelet/kubectl (на каждой ВМ)
│   ├── init-control-plane.sh      # kubeadm init + Calico (на master)
│   ├── join-worker.sh             # kubeadm join (на worker'ах)
│   ├── install-ingress.sh         # ingress-nginx контроллер
│   ├── backup-etcd.sh             # снимок etcd + PKI (на master)
│   └── backup-cluster.sh          # kubectl get all -A -o yaml
└── manifests/
    ├── kustomization.yaml         # apply -k разворачивает всё сразу
    ├── 00-namespace.yaml          # namespace webportal
    ├── 01-secret.yaml             # пароли MySQL (Secret)
    ├── 02-configmap.yaml          # имена БД/пользователя/хост (ConfigMap)
    ├── 03-mysql.yaml              # PVC + Deployment + Service MySQL
    ├── 04-wordpress.yaml          # PVC + Deployment + Service WordPress
    ├── 05-ingress.yaml            # Ingress webportal.local
    └── 06-etcd-backup-cronjob.yaml# ежедневный снимок etcd внутри кластера
```

## Часть 1. Развёртывание кластера (kubeadm)

### 1. Подготовить все ВМ (на КАЖДОМ узле, под root)

```bash
scp scripts/install-prerequisites.sh user@<node-ip>:/tmp/
ssh user@<node-ip> "sudo bash /tmp/install-prerequisites.sh"
```

Скрипт: отключает swap, грузит модули `overlay`/`br_netfilter`, ставит и настраивает
containerd (cgroup driver = systemd), ставит `kubeadm`/`kubelet`/`kubectl` и фиксирует их версию.

### 2. Инициализировать control-plane (на master)

```bash
ssh user@<master-ip>
sudo API_ADVERTISE_IP=<master-ip> bash init-control-plane.sh
```

Скрипт выполняет `kubeadm init`, настраивает kubeconfig, ставит Calico и печатает
команду `kubeadm join ...` (также сохраняет её в `/root/kubeadm-join-command.sh`).

### 3. Присоединить worker'ы (на каждом worker)

```bash
sudo bash join-worker.sh "kubeadm join <master-ip>:6443 --token ... --discovery-token-ca-cert-hash sha256:..."
```

Проверка на master:

```bash
kubectl get nodes -o wide     # все узлы в статусе Ready
```

### 4. Установить Ingress-контроллер (на master)

```bash
make ingress        # или: bash scripts/install-ingress.sh
```

## Часть 2. Деплой веб-портала

### 1. (по желанию) сменить пароли

Отредактируйте `manifests/01-secret.yaml` — пароли заданы как placeholder.

### 2. Развернуть всё одной командой

```bash
make deploy         # kubectl apply -k manifests/
make status         # дождаться, пока mysql и wordpress перейдут в Running/Ready
```

Разворачиваются: `Namespace`, `Secret`, `ConfigMap`, два `PVC`, `Deployment` MySQL и
WordPress, их `Service` и `Ingress`.

**Связь ресурсов:**
- пароли MySQL приходят из **Secret** (`mysql-secret`) через `secretKeyRef`;
- имена БД/пользователя и хост MySQL — из **ConfigMap** (`webportal-config`) через `configMapKeyRef`;
- данные MySQL и контент WordPress лежат на **PVC** (переживают перезапуск подов);
- внешний доступ — через **Ingress** `webportal.local`.

### 3. Открыть портал

Узнать NodePort HTTP:

```bash
kubectl get svc -n ingress-nginx ingress-nginx-controller
```

Прописать хост в `/etc/hosts` (на своей машине), указав IP любого узла:

```
<node-ip>  webportal.local
```

Открыть `http://webportal.local:<HTTP-NodePort>` — откроется установщик WordPress.

> **Про масштабирование WordPress:** обе реплики используют один `ReadWriteOnce` PVC,
> поэтому оба пода должны попасть на один узел (RWO допускает несколько подов лишь на
> одном узле). Для честного multi-node деплоя замените том на `ReadWriteMany`
> (NFS-provisioner / longhorn) либо оставьте `replicas: 1`.

## Часть 3. Бэкап конфигурации кластера

Реализованы два уровня бэкапа.

### A. Снимок etcd (источник истины кластера)

Разовый снимок вручную (на master):

```bash
make backup-etcd     # sudo bash scripts/backup-etcd.sh
```

Сохраняет снимок etcd в `/var/backups/etcd`, проверяет его `snapshot status` и
дополнительно архивирует PKI (`/etc/kubernetes/pki`) и статические манифесты.

Автоматический ежедневный снимок внутри кластера:

```bash
kubectl apply -f manifests/06-etcd-backup-cronjob.yaml
kubectl get cronjob -n kube-system etcd-backup
```

`CronJob` в 02:00 запускается на control-plane, делает `etcdctl snapshot save`
в `/var/backups/etcd` на узле и чистит снимки старше 7 дней.

**Восстановление:**

```bash
ETCDCTL_API=3 etcdctl snapshot restore /var/backups/etcd/etcd-snapshot-<TS>.db \
  --data-dir /var/lib/etcd-restore
# затем указать этот data-dir в /etc/kubernetes/manifests/etcd.yaml
```

### B. Логический дамп ресурсов (`kubectl get ... -o yaml`)

```bash
make backup-cluster  # bash scripts/backup-cluster.sh
```

Сохраняет `kubectl get all --all-namespaces -o yaml`, а также ConfigMap/Secret/PVC/
Ingress/RBAC по каждому namespace и кластерные объекты (PV, StorageClass, ClusterRole…),
и упаковывает всё в `cluster-backup/cluster-backup-<TS>.tar.gz`.

## Проверка (кратко)

```bash
kubectl get nodes                       # узлы Ready
kubectl get pods -n webportal           # mysql + wordpress Running
kubectl get ingress -n webportal        # webportal.local
curl -H 'Host: webportal.local' http://<node-ip>:<HTTP-NodePort>/  # ответ WordPress
```

## Удаление

```bash
make delete          # удалить портал
# сброс кластера (на каждом узле): sudo kubeadm reset -f
```
