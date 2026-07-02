.PHONY: deploy delete status ingress backup-etcd backup-cluster help

# --- Развёртывание портала ---

deploy:
	kubectl apply -k manifests/
	@echo ""
	@echo "Дождитесь готовности подов: make status"

delete:
	kubectl delete -k manifests/

status:
	kubectl get pods,svc,ingress,pvc -n webportal

# --- Инфраструктура кластера ---

ingress:
	bash scripts/install-ingress.sh

# --- Бэкапы ---

backup-etcd:
	sudo bash scripts/backup-etcd.sh

backup-cluster:
	bash scripts/backup-cluster.sh

help:
	@echo "Targets:"
	@echo "  deploy         - Развернуть портал (kubectl apply -k manifests/)"
	@echo "  delete         - Удалить портал"
	@echo "  status         - Показать поды/сервисы/ingress/pvc портала"
	@echo "  ingress        - Установить ingress-nginx контроллер"
	@echo "  backup-etcd    - Снимок etcd (запускать на master)"
	@echo "  backup-cluster - Логический бэкап всех ресурсов в YAML"
	@echo ""
	@echo "Развёртывание кластера — см. README.md (scripts/install-prerequisites.sh,"
	@echo "init-control-plane.sh, join-worker.sh)."
