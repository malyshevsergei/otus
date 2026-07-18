# Homework 14: Отказоустойчивый кластер хранения данных на Ceph

Развёртывание Ceph-кластера (Reef 18.x) через **Terraform** (Proxmox) + **ceph-ansible**.  
Фактор репликации **3** (min_size=2). Пулы RBD и CephFS.  
Три OSD-ноды, три блочных тома на клиентах, общий CephFS.

## Архитектура

```
  ┌─────────────────────────────────────────────────────────────────┐
  │                     Ceph Cluster (192.168.1.0/24)              │
  │                                                                 │
  │   ceph-1  (.121)   ceph-2  (.122)   ceph-3  (.123)            │
  │   ┌───────────┐   ┌───────────┐   ┌───────────┐               │
  │   │ mon + mgr │   │ mon + mgr │   │ mon + mgr │  ← quorum 2/3 │
  │   │ mds (act) │   │ mds (stby)│   │           │               │
  │   │ osd.0     │   │ osd.3     │   │ osd.6     │               │
  │   │ osd.1     │   │ osd.4     │   │ osd.7     │               │
  │   │ osd.2     │   │ osd.5     │   │ osd.8     │               │
  │   │ /dev/sdb  │   │ /dev/sdb  │   │ /dev/sdb  │               │
  │   │ /dev/sdc  │   │ /dev/sdc  │   │ /dev/sdc  │               │
  │   │ /dev/sdd  │   │ /dev/sdd  │   │ /dev/sdd  │               │
  │   └───────────┘   └───────────┘   └───────────┘               │
  │                                                                 │
  │          ┌──────────────────────────────────┐                  │
  │          │  Pools                           │                  │
  │          │  rbd-pool     128 PGs  60% share │ ← RBD            │
  │          │  cephfs-data   64 PGs  30% share │ ← CephFS data    │
  │          │  cephfs-meta   32 PGs  10% share │ ← CephFS meta    │
  │          └──────────────────────────────────┘                  │
  └─────────────────────────────────────────────────────────────────┘

  client-1 (.131): rbd-vol-1, rbd-vol-2, rbd-vol-3  + CephFS /mnt/cephfs
  client-2 (.132): CephFS /mnt/cephfs
```

## Расчёт объёма и PG

### Объём хранилища

| Показатель         | Значение                          |
|--------------------|-----------------------------------|
| Нод с OSD          | 3                                 |
| Дисков на ноде     | 3 × 50 GB                         |
| Суммарно Raw       | 9 × 50 GB = **450 GB**            |
| Replica size       | **3** (копия на каждой ноде)      |
| Usable (replica=3) | 450 / 3 = **150 GB**              |
| Usable (replica=2) | 450 / 2 = 225 GB *(если снизить)* |

Пул RBD получает 60 % usable (~90 GB), CephFS — 30 % (~45 GB).  
Лимиты — мягкие (по весу PG), можно усилить `quota_max_bytes` на пуле.

### Расчёт числа PG

Формула (рекомендация Ceph docs):

```
Total_PG_budget = (Total_OSDs × Target_PG_per_OSD) / replica_size
               = (9 × 100) / 3 = 300  →  округляем до степени 2  →  256
```

Проверить автоматически:

```bash
make pg-calc
# или вручную:
python3 scripts/pg-calculator.py --osds 9 --replica 3 \
  --pools rbd-pool:60 cephfs-data:30 cephfs-meta:10
```

Вывод:

```
Pool                  Share    Raw PGs    Assigned
--------------------  ------   --------   --------
rbd-pool               60 %     153.6        128
cephfs-data            30 %      76.8         64
cephfs-meta            10 %      25.6         32
```

**Логика**: мы распределяем суммарный бюджет PG пропорционально планируемой нагрузке.  
PG должно быть степенью 2, и не менее 1 PG на OSD.

## Структура файлов

```
homework14/
├── Makefile
├── README.md
├── terraform/
│   ├── main.tf                    # Ceph nodes (3×3 OSD дисков) + clients
│   ├── variables.tf
│   ├── outputs.tf
│   └── terraform.tfvars.example
├── ansible/
│   ├── inventory/hosts.yml        # mons / osds / mdss / clients
│   ├── group_vars/
│   │   ├── all.yml                # ceph-ansible globals, PG defaults
│   │   └── osds.yml               # disk layout (/dev/sdb,sdc,sdd, bluestore)
│   ├── playbooks/
│   │   ├── deploy-ceph.yml        # Клонирует ceph-ansible, запускает site.yml
│   │   ├── setup-clients.yml      # Пулы, RBD, CephFS, монтирование
│   │   └── scenarios/
│   │       ├── osd-failure.yml    # 3.2: удаление/добавление OSD
│   │       └── expand-cluster.yml # 3.4/3.5: расширение и сжатие кластера
│   └── roles/ceph-post-deploy/    # Роль: create pools, rbd images, cephfs
└── scripts/
    ├── pg-calculator.py           # Калькулятор PG
    └── scenarios/
        ├── split-brain.sh         # 3.1: iptables-партиция монов
        └── dc-failure.sh          # 3.3: poweroff ноды → восстановление
```

## Быстрый старт

### 1. Поднять инфраструктуру

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Заполнить: proxmox_api_url, proxmox_api_token_id, proxmox_api_token_secret

make infra-apply
```

### 2. Развернуть Ceph

```bash
make deploy     # ceph-ansible site.yml — займёт 10-20 мин
make setup      # создать пулы, RBD-тома, CephFS, смонтировать клиентов
make verify     # ceph status
```

### 3. Убедиться в работе клиентов

```bash
# На client-1: проверить RBD-тома
ssh ubuntu@192.168.1.131 "rbd showmapped && lsblk"

# На обоих клиентах: проверить CephFS
ssh ubuntu@192.168.1.131 "df -h /mnt/cephfs && echo hello > /mnt/cephfs/test"
ssh ubuntu@192.168.1.132 "cat /mnt/cephfs/test"   # должно вывести 'hello'
```

## Аварийные сценарии

### 3.1 Split-brain монов

```bash
make scenario-splitbrain-sim      # Блокирует ceph-1 ↔ {ceph-2, ceph-3}

# Наблюдаем: quorum 2/3 держится, кластер доступен
# ceph-1 mon выпадает из quorum, ceph-2/ceph-3 продолжают работу

make scenario-splitbrain-resolve  # Снимаем iptables-правила, mon переизбирается
```

**Механизм**: Ceph использует Paxos-подобный протокол выборов. 2 из 3 монов = кворум → I/O не прерывается. При полном split-brain (нет кворума) кластер переходит в read-only.

### 3.2 Сбой ноды с OSD

```bash
# Вывести osd.6 (на ceph-3)
make scenario-osd-remove OSD_ID=6

# Дождаться HEALTH_OK (данные перебалансируются на osd.0–5)
# Заменить диск, добавить новый OSD
make scenario-osd-add
```

**Важно**: `ceph osd out` → Ceph начинает репликацию данных с других OSD.  
Только после `HEALTH_OK` можно физически изъять диск.

### 3.3 Сбой дата-центра / стойки

```bash
make scenario-dc-fail FAILED_HOST=192.168.1.123
# Нода ceph-3 уходит. Наблюдаем:
#   - Quorum: 2/3 mons держится
#   - PGs: active+degraded (2 из 3 реплик)
#   - I/O: работает (min_size=2)

make scenario-dc-recover FAILED_HOST=192.168.1.123
# После возврата ноды OSD переподключаются, PGs восстанавливаются
```

### 3.4 Расширить кластер на +2 OSD

Добавляем по 1 диску на ceph-1 и ceph-2 (итого 11 OSD):

```bash
make scenario-expand
```

**Перерасчёт PG**:
```
New budget = (11 × 100) / 3 = 367 → 512
rbd-pool: 128 → 256   (60% × 512)
cephfs-data: 64 → 128 (30% × 512)

ceph osd pool set rbd-pool   pg_num 256
ceph osd pool set cephfs-data pg_num 128
```

Увеличение PG делается постепенно — Ceph сам перемещает данные между OSD. Запрещено уменьшать pg_num ниже текущего значения.

### 3.5 Уменьшить кластер на -1 OSD

```bash
make scenario-shrink OSD_ID=8
```

**Перерасчёт PG** (9 → 8 OSD):
```
New budget = (8 × 100) / 3 = 267 → 256  (совпадает, менять не нужно)
При 7 OSD: (7 × 100) / 3 = 233 → 256 (тоже в пределах), no action
```

**Важно**: уменьшать `pg_num` можно только начиная с Ceph Quincy/Reef. До этого pg_num только рос. Перед уменьшением нужно убедиться что `pg_num_target` не превышает `(osds × 200)`.

## Полезные команды

```bash
# Состояние кластера
ceph status
ceph health detail
ceph osd tree

# Пулы и PG
ceph osd pool ls detail
ceph pg stat
ceph pg dump | awk '{print $1, $14}'  # pg → acting osds

# OSD
ceph osd df tree                  # использование дисков
ceph osd perf                     # I/O latency per OSD

# RBD
rbd ls rbd-pool
rbd info rbd-pool/rbd-vol-1
rbd showmapped

# CephFS
ceph fs ls
ceph mds stat
```
