# Homework 10: Автоматизация развёртывания ВМ в Proxmox через Terraform

Развёртывание виртуальных машин в Proxmox VE с помощью Terraform (провайдер `telmate/proxmox`).
Параметры каждой ВМ задаются в `terraform.tfvars`: имя, CPU, RAM, диск, сеть.

## Архитектура

```
  terraform apply
       │
       ▼ Proxmox API (HTTPS :8006)
┌──────────────────────────────────────────┐
│              Proxmox VE Host             │
│                                          │
│   ┌──────────────┐  ┌──────────────┐    │
│   │  vm-web-01   │  │  vm-web-02   │    │
│   │  2 vCPU      │  │  2 vCPU      │    │
│   │  2 GB RAM    │  │  2 GB RAM    │    │
│   │  20 GB disk  │  │  20 GB disk  │    │
│   │ .101         │  │ .102         │    │
│   └──────────────┘  └──────────────┘    │
│                                          │
│   ┌──────────────┐                       │
│   │  vm-db-01    │                       │
│   │  4 vCPU      │                       │
│   │  4 GB RAM    │                       │
│   │  40 GB disk  │                       │
│   │ .111         │                       │
│   └──────────────┘                       │
│          vmbr0 (192.168.1.0/24)          │
└──────────────────────────────────────────┘
```

- **Cloud-init** — автоматическая инициализация: пользователь, SSH-ключ, сеть
- **Клонирование шаблона** — все ВМ создаются клонированием Ubuntu 22.04 cloud-image
- **`for_each`** — одним блоком `resource` создаётся произвольное количество ВМ

## Быстрый старт

### 1. Подготовить Proxmox API Token

На хосте Proxmox (или через веб-интерфейс):

```bash
# Создать роль с нужными правами
pveum role add TerraformRole -privs "VM.Allocate VM.Clone VM.Config.CDROM VM.Config.CPU VM.Config.Cloudinit VM.Config.Disk VM.Config.HWType VM.Config.Memory VM.Config.Network VM.Config.Options VM.Monitor VM.Audit VM.PowerMgmt Datastore.AllocateSpace Datastore.Audit"

# Создать пользователя
pveum user add terraform@pam

# Назначить роль
pveum aclmod / -user terraform@pam -role TerraformRole

# Создать API-токен (вывод содержит secret — сохранить!)
pveum user token add terraform@pam terraform-token --privsep=0
```

### 2. Подготовить шаблон ВМ

Скопировать скрипт на Proxmox-хост и выполнить:

```bash
scp scripts/prepare-template.sh root@<proxmox-ip>:/tmp/
ssh root@<proxmox-ip> "bash /tmp/prepare-template.sh 9000 local-lvm"
```

### 3. Настроить переменные

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Заполнить: proxmox_api_url, proxmox_api_token_id, proxmox_api_token_secret
# При необходимости изменить: gateway, network_prefix, vms
```

### 4. Создать инфраструктуру

```bash
make init     # Инициализация провайдера
make plan     # Предпросмотр изменений
make apply    # Создание ВМ
```

Пример вывода после `apply`:

```
Apply complete! Resources: 3 added, 0 changed, 0 destroyed.

Outputs:

ssh_connection = {
  "vm-db-01"  = "ssh ubuntu@192.168.1.111"
  "vm-web-01" = "ssh ubuntu@192.168.1.101"
  "vm-web-02" = "ssh ubuntu@192.168.1.102"
}
vm_ip_addresses = {
  "vm-db-01"  = "ip=192.168.1.111/24,gw=192.168.1.1"
  "vm-web-01" = "ip=192.168.1.101/24,gw=192.168.1.1"
  "vm-web-02" = "ip=192.168.1.102/24,gw=192.168.1.1"
}
vm_names = ["vm-db-01", "vm-web-01", "vm-web-02"]
```

### 5. Проверить доступность ВМ

```bash
make verify
```

## Структура файлов

```
homework10/
├── Makefile
├── README.md
├── scripts/
│   ├── prepare-template.sh   # Создание Ubuntu cloud-init шаблона на Proxmox
│   └── verify-vms.sh         # SSH проверка доступности всех ВМ
└── terraform/
    ├── main.tf               # Ресурс proxmox_vm_qemu с for_each
    ├── variables.tf          # Все параметры с описанием и defaults
    ├── outputs.tf            # Имена, IP и SSH-команды для ВМ
    └── terraform.tfvars.example
```

## Параметры ВМ

| Параметр    | Переменная               | Описание                        |
|-------------|---------------------------|---------------------------------|
| Имя         | `vms` (ключ map)          | Имя ВМ в Proxmox и hostname     |
| CPU         | `vms[].cores`             | Количество виртуальных CPU      |
| RAM         | `vms[].memory`            | Объём памяти в МБ               |
| Диск        | `vms[].disk_size`         | Размер диска, например `"20G"`  |
| Сеть        | `network_bridge`          | Бридж Proxmox (по умолчанию vmbr0) |
| IP          | `vms[].ip_address`        | Статический IP (cloud-init)     |
| Gateway     | `gateway`                 | Шлюз по умолчанию               |

## Уничтожение инфраструктуры

```bash
make destroy
```
