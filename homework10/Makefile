.PHONY: init plan apply destroy verify help

# --- Terraform ---

init:
	cd terraform && terraform init

plan:
	cd terraform && terraform plan

apply:
	cd terraform && terraform apply -auto-approve
	@echo ""
	cd terraform && terraform output

destroy:
	cd terraform && terraform destroy -auto-approve

# --- Verification ---

verify:
	bash scripts/verify-vms.sh

help:
	@echo "Targets:"
	@echo "  init     - Initialize Terraform providers"
	@echo "  plan     - Show execution plan"
	@echo "  apply    - Create/update VMs"
	@echo "  destroy  - Destroy all VMs"
	@echo "  verify   - SSH connectivity check for all VMs"
	@echo ""
	@echo "Before first run:"
	@echo "  1. Run scripts/prepare-template.sh ON the Proxmox host"
	@echo "  2. cp terraform/terraform.tfvars.example terraform/terraform.tfvars"
	@echo "  3. Edit terraform/terraform.tfvars with your Proxmox credentials and network"
