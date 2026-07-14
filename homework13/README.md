# Homework 13: HashiCorp Vault + динамические пароли БД на Kubernetes

Развёртывание **Vault** и веб-приложения в Kubernetes.  
Vault управляет жизненным циклом учётных данных MySQL: каждые **2 минуты** выдаётся новая пара `username/password`, которая автоматически доставляется в приложение через **Vault Agent sidecar**.

## Архитектура

```
  ┌──────────────────────────────────────────────────────────────┐
  │                    namespace: vault-demo                      │
  │                                                              │
  │   ┌─────────────────────────────────────────────────────┐   │
  │   │  Pod: webapp-xxx                                     │   │
  │   │                                                      │   │
  │   │  ┌──────────────────┐  /vault/secrets/db-creds      │   │
  │   │  │  vault-agent     │──────────────────────►         │   │
  │   │  │  (sidecar)       │  (re-rendered every ~2m)       │   │
  │   │  └────────┬─────────┘                                │   │
  │   │           │ k8s auth (SA token)                      │   │
  │   │           │                                          │   │
  │   │  ┌────────▼─────────┐                               │   │
  │   │  │  webapp (Flask)  │ reads DB_USER/DB_PASS from    │   │
  │   │  │  :5000           │ /vault/secrets/db-creds       │   │
  │   │  └──────────────────┘                               │   │
  │   └─────────────────────────────────────────────────────┘   │
  │                                                              │
  │   ┌──────────────┐    database/creds/webapp (TTL=2m)        │
  │   │  Vault :8200 │──────────────────────────────────────►   │
  │   │  (dev mode)  │◄──────── vault write database/config/    │
  │   └──────────────┘                                          │
  │          │                                                   │
  │          ▼ CREATE USER '{{name}}'@'%' ...                   │
  │   ┌──────────────┐                                          │
  │   │  MySQL :3306 │                                          │
  │   │  db: webapp  │                                          │
  │   └──────────────┘                                          │
  └──────────────────────────────────────────────────────────────┘

  MutatingWebhook (vault-agent-injector) патчит Pod при деплое:
    annotations → vault-agent init container + sidecar
```

### Как работает ротация паролей

1. Vault Agent (init container) — получает первые credentials перед стартом приложения
2. Vault Agent (sidecar) — держит токен и lease живыми, пишет новые credentials в файл при обновлении
3. Flask-приложение — при каждом запросе читает `/vault/secrets/db-creds` заново → всегда использует актуальный пароль
4. Vault — TTL роли `webapp` = **2 минуты**; при истечении старый MySQL-пользователь автоматически дропается

## Структура файлов

```
homework13/
├── Makefile
├── README.md
├── manifests/
│   ├── 00-namespace.yaml
│   ├── kustomization.yaml
│   ├── vault/
│   │   ├── 01-vault-rbac.yaml         SA + ClusterRole для k8s auth
│   │   ├── 02-vault.yaml              Vault StatefulSet (dev mode) + Services
│   │   └── 03-vault-agent-injector.yaml  Webhook + Injector Deployment
│   ├── mysql/
│   │   └── 04-mysql.yaml              MySQL StatefulSet + init.sql (vault user)
│   └── webapp/
│       ├── 05-webapp-sa.yaml          ServiceAccount для Vault k8s auth
│       └── 06-webapp.yaml             Flask Deployment с аннотациями + Service
└── scripts/
    ├── vault-setup.sh                 Настройка k8s auth + DB engine + роль TTL=2m
    └── verify-rotation.sh             Проверка ротации + логи Vault Agent
```

## Быстрый старт

### 1. Развернуть инфраструктуру

```bash
make deploy
# Применяет все манифесты, лейблит namespace для webhook
```

### 2. Настроить Vault

Дождаться готовности Vault и MySQL, затем:

```bash
make vault-setup
# - Включает auth/kubernetes
# - Включает secrets/database
# - Создаёт MySQL-соединение через vault-user
# - Создаёт роль webapp с TTL=2m
```

Или одной командой:

```bash
make deploy-all
```

### 3. Проверить ротацию

```bash
make verify
```

Пример вывода:

```
=== Credential rotation test (watch for username change every ~2 min) ===

[12:00:05] #1  user=v-k8s-webapp-AbCdEf1234      ttl=120s  (new)
[12:00:35] #2  user=v-k8s-webapp-AbCdEf1234      ttl=120s  (same)
[12:01:05] #3  user=v-k8s-webapp-GhIjKl5678      ttl=120s  (new)  ← ротация!
[12:01:35] #4  user=v-k8s-webapp-GhIjKl5678      ttl=120s  (same)
```

### 4. Открыть webapp

```bash
# Узнать IP ноды
kubectl get nodes -o wide

# Открыть в браузере
http://<node-ip>:30500

# Vault UI
http://<node-ip>:30820   (token: root)
```

## Шаги применения состояний вручную

```bash
# Деплой манифестов
kubectl apply -k manifests/
kubectl label namespace vault-demo vault-injection=enabled --overwrite

# После готовности vault-0 и mysql-0 — настройка Vault
export VAULT_ADDR=http://127.0.0.1:8200 VAULT_TOKEN=root
kubectl port-forward -n vault-demo vault-0 8200:8200 &

# Включить DB engine и создать роль с TTL=2m
vault secrets enable database
vault write database/config/mysql \
  plugin_name=mysql-database-plugin \
  connection_url="vault:VaultRootPass1!@tcp(mysql.vault-demo.svc.cluster.local:3306)/" \
  allowed_roles="webapp"

vault write database/roles/webapp \
  db_name=mysql \
  creation_statements="CREATE USER '{{name}}'@'%' IDENTIFIED BY '{{password}}'; GRANT SELECT,INSERT,UPDATE,DELETE ON webapp.* TO '{{name}}'@'%';" \
  default_ttl="2m" max_ttl="2m"

# Проверить — каждый вызов возвращает новый пароль
vault read database/creds/webapp
```

## Ключевые аннотации на Pod (доставка секрета)

```yaml
annotations:
  vault.hashicorp.com/agent-inject: "true"
  vault.hashicorp.com/role: "webapp"
  vault.hashicorp.com/agent-inject-secret-db-creds: "database/creds/webapp"
  vault.hashicorp.com/agent-inject-template-db-creds: |
    {{- with secret "database/creds/webapp" -}}
    export DB_USER="{{ .Data.username }}"
    export DB_PASS="{{ .Data.password }}"
    {{- end }}
```

Vault Agent Injector (MutatingWebhook) автоматически добавляет:
- `vault-agent` **init container** — записывает первые credentials до старта приложения
- `vault-agent` **sidecar** — держит lease и обновляет файл при ротации

## Наблюдение за ротацией

```bash
# Логи Vault Agent (видно момент обновления credentials)
make logs-webapp

# Логи самого приложения
make logs-webapp-app

# Прямой запрос Vault API
vault read database/creds/webapp
```
