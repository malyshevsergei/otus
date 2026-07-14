.PHONY: deploy vault-setup verify logs-vault logs-webapp clean help

NS = vault-demo

deploy:
	kubectl apply -k manifests/
	kubectl label namespace $(NS) vault-injection=enabled --overwrite
	@echo ""
	@echo "Waiting for Vault and MySQL to be ready..."
	kubectl rollout status statefulset/vault  -n $(NS) --timeout=120s
	kubectl rollout status statefulset/mysql  -n $(NS) --timeout=120s

vault-setup:
	bash scripts/vault-setup.sh

deploy-all: deploy vault-setup
	kubectl rollout status deployment/webapp -n $(NS) --timeout=120s
	@echo ""
	@echo "Webapp: http://<node-ip>:30500"
	@echo "Vault UI: http://<node-ip>:30820  token=root"

verify:
	bash scripts/verify-rotation.sh

logs-vault:
	kubectl logs -n $(NS) vault-0 -f

logs-webapp:
	kubectl logs -n $(NS) -l app=webapp -c vault-agent --tail=50

logs-webapp-app:
	kubectl logs -n $(NS) -l app=webapp -c webapp --tail=50

clean:
	kubectl delete namespace $(NS) --ignore-not-found
	kubectl delete clusterrolebinding vault-auth-delegator vault-k8s-auth vault-agent-injector --ignore-not-found
	kubectl delete clusterrole vault-k8s-auth vault-agent-injector --ignore-not-found
	kubectl delete mutatingwebhookconfiguration vault-agent-injector-cfg --ignore-not-found

help:
	@echo "Targets:"
	@echo "  deploy        - Apply all k8s manifests, label namespace"
	@echo "  vault-setup   - Configure Vault (k8s auth + DB engine + role TTL=2m)"
	@echo "  deploy-all    - deploy + vault-setup in one shot"
	@echo "  verify        - Watch credential rotation + check webapp"
	@echo "  logs-vault    - Follow Vault pod logs"
	@echo "  logs-webapp   - Follow Vault Agent sidecar logs in webapp pods"
	@echo "  clean         - Delete all resources"
