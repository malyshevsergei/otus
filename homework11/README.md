# Homework 11: Salt — централизованное управление конфигурацией nginx и iptables

Развёртывание Salt master + minion на серверах проекта. Управление конфигурацией
**nginx** (установка, vhost, reload при изменениях) и **iptables** (правила по роли ноды)
через Salt states с Jinja-шаблонами и pillar-данными.

Узлы взяты из [homework10](../homework10) (Terraform на Proxmox):
`vm-web-01` — Salt master + web-minion, `vm-web-02` / `vm-db-01` — minion'ы.

## Архитектура

```
  salt-master (vm-web-01)
  /srv/salt/          /srv/pillar/
       │                   │
       │  ZeroMQ :4505/:4506
       ├──────────────────►│ vm-web-01 (role=web, role=master)
       ├──────────────────►│ vm-web-02 (role=web)
       └──────────────────►│ vm-db-01  (role=db)

State mapping (top.sls):
  '*'        → common    (packages, chrony, deploy user)
  role:web   → nginx     (install, nginx.conf, vhost, service)
  '*'        → iptables  (rules.v4 — порты открываются по grains[role])
```

## Структура файлов

```
homework11/
├── Makefile
├── README.md
├── salt/
│   ├── master.conf              # Конфиг Salt master (/etc/salt/master)
│   ├── top.sls                  # Маппинг minion → states
│   ├── common/
│   │   └── init.sls             # Общие пакеты, chrony, пользователь deploy
│   ├── nginx/
│   │   ├── init.sls             # Установка, конфиг, vhost, сервис
│   │   └── files/
│   │       ├── nginx.conf.j2    # Основной конфиг (Jinja + pillar)
│   │       └── vhost.conf.j2    # Virtual host (Jinja + pillar)
│   └── iptables/
│       ├── init.sls             # Правила, iptables-restore
│       └── files/
│           └── rules.v4.j2     # Шаблон правил (Jinja + grains[role])
├── pillar/
│   ├── top.sls                  # Pillar маппинг
│   └── common.sls               # Переменные: ssh_port, nginx_*
└── scripts/
    ├── install-master.sh        # Установка Salt master
    ├── install-minion.sh        # Установка Salt minion с ролью
    └── apply-states.sh          # Rsync + highstate
```

## Быстрый старт

### 1. Установить Salt master

```bash
# На vm-web-01 (будущий master)
scp salt/master.conf ubuntu@<master-ip>:/tmp/
ssh ubuntu@<master-ip> "sudo bash -s" < scripts/install-master.sh

# Скопировать states и pillar на master
rsync -av salt/   ubuntu@<master-ip>:/tmp/salt/
rsync -av pillar/ ubuntu@<master-ip>:/tmp/pillar/
ssh ubuntu@<master-ip> "sudo cp -r /tmp/salt /srv/ && sudo cp -r /tmp/pillar /srv/"
```

### 2. Установить Salt minion на каждый сервер

```bash
# vm-web-01 (сам master тоже является minion'ом)
ssh ubuntu@<vm-web-01-ip> "sudo bash -s" < scripts/install-minion.sh <<< "<master-ip> vm-web-01 web"

# vm-web-02
ssh ubuntu@<vm-web-02-ip> "sudo bash -s" < scripts/install-minion.sh <<< "<master-ip> vm-web-02 web"

# vm-db-01
ssh ubuntu@<vm-db-01-ip>  "sudo bash -s" < scripts/install-minion.sh <<< "<master-ip> vm-db-01 db"
```

Или через скрипт напрямую:

```bash
# Аргументы: MASTER_IP  MINION_ID   ROLE
sudo bash scripts/install-minion.sh 192.168.1.101 vm-web-02 web
```

### 3. Принять ключи minion'ов

```bash
# На master
salt-key -L          # Посмотреть pending
salt-key -A          # Принять все
# или make keys-accept
```

### 4. Применить состояния

```bash
# На master (или через make)
make apply                  # Полный highstate на все minion'ы
make apply-nginx            # Только nginx (role:web)
make apply-iptables         # Только iptables (все)

# Вручную:
salt '*' state.apply                    # полный highstate
salt '*' state.apply iptables           # только iptables
salt -G 'role:web' state.apply nginx    # nginx на web-нодах
```

### 5. Проверить результат

```bash
# Пинг всех minion'ов
salt '*' test.ping

# Статус nginx
salt -G 'role:web' service.status nginx

# Проверить правила iptables на ноде
salt 'vm-web-02' cmd.run 'iptables -L INPUT -n -v'

# Проверить открытый порт
curl http://<vm-web-01-ip>/health
```

## Как работают правила iptables

Шаблон `rules.v4.j2` открывает порты в зависимости от `grains[role]`:

| Роль     | Открытые порты                              |
|----------|---------------------------------------------|
| `web`    | 22 (SSH), 80 (HTTP), 443 (HTTPS), ICMP      |
| `db`     | 22 (SSH), ICMP                              |
| `master` | 22 (SSH), 4505–4506 (Salt), ICMP            |

По умолчанию политика INPUT = DROP.

## Обновление конфигурации

Изменить параметры в `pillar/common.sls` (например, `nginx_server_name`) и применить:

```bash
make apply-nginx
# или
salt -G 'role:web' state.apply nginx
```

Salt автоматически перезапустит nginx только если файл изменился (`watch_in`).
