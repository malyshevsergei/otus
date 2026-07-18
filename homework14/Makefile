.PHONY: infra-init infra-plan infra-apply infra-destroy \
        deploy setup verify \
        scenario-splitbrain-sim scenario-splitbrain-resolve \
        scenario-osd-remove scenario-osd-add \
        scenario-dc-fail scenario-dc-recover \
        scenario-expand scenario-shrink \
        pg-calc help

# ── Terraform ─────────────────────────────────────────────────────────────────

infra-init:
	cd terraform && terraform init

infra-plan:
	cd terraform && terraform plan

infra-apply:
	cd terraform && terraform apply -auto-approve
	cd terraform && terraform output

infra-destroy:
	cd terraform && terraform destroy -auto-approve

# ── Ansible ───────────────────────────────────────────────────────────────────

deploy:
	cd ansible && ansible-playbook -i inventory/hosts.yml playbooks/deploy-ceph.yml

setup:
	cd ansible && ansible-playbook -i inventory/hosts.yml playbooks/setup-clients.yml

verify:
	cd ansible && ansible ceph-1 -i inventory/hosts.yml -b \
	  -m command -a "ceph status"

# ── Failure scenarios ─────────────────────────────────────────────────────────

MON1 ?= 192.168.1.121
MON2 ?= 192.168.1.122
MON3 ?= 192.168.1.123
FAILED_HOST ?= 192.168.1.123
OSD_ID      ?= 6

scenario-splitbrain-sim:
	MON1=$(MON1) MON2=$(MON2) MON3=$(MON3) \
	  bash scripts/scenarios/split-brain.sh simulate

scenario-splitbrain-resolve:
	MON1=$(MON1) MON2=$(MON2) MON3=$(MON3) \
	  bash scripts/scenarios/split-brain.sh resolve

scenario-osd-remove:
	cd ansible && ansible-playbook -i inventory/hosts.yml \
	  playbooks/scenarios/osd-failure.yml \
	  -e "action=remove osd_id=$(OSD_ID) failed_host=ceph-3"

scenario-osd-add:
	cd ansible && ansible-playbook -i inventory/hosts.yml \
	  playbooks/scenarios/osd-failure.yml \
	  -e "action=add new_device=/dev/sdd new_host=ceph-3"

scenario-dc-fail:
	FAILED_HOST=$(FAILED_HOST) MONITOR_HOST=$(MON1) \
	  bash scripts/scenarios/dc-failure.sh fail

scenario-dc-recover:
	FAILED_HOST=$(FAILED_HOST) MONITOR_HOST=$(MON1) \
	  bash scripts/scenarios/dc-failure.sh recover

scenario-expand:
	cd ansible && ansible-playbook -i inventory/hosts.yml \
	  playbooks/scenarios/expand-cluster.yml \
	  -e 'action=expand new_devices=["/dev/sde","/dev/sde"] target_hosts=["ceph-1","ceph-2"] total_osds_after=11'

scenario-shrink:
	cd ansible && ansible-playbook -i inventory/hosts.yml \
	  playbooks/scenarios/expand-cluster.yml \
	  -e "action=shrink osd_id=$(OSD_ID)"

# ── PG calculator ─────────────────────────────────────────────────────────────

pg-calc:
	python3 scripts/pg-calculator.py \
	  --osds 9 --replica 3 \
	  --pools rbd-pool:60 cephfs-data:30 cephfs-meta:10

help:
	@echo "Targets:"
	@echo "  infra-apply              Provision VMs on Proxmox"
	@echo "  deploy                   Deploy Ceph via ceph-ansible"
	@echo "  setup                    Create pools, RBD images, CephFS, mount clients"
	@echo "  verify                   Show ceph status"
	@echo "  scenario-splitbrain-sim  Block mon-to-mon traffic (split-brain)"
	@echo "  scenario-splitbrain-resolve  Restore mon connectivity"
	@echo "  scenario-osd-remove      Remove failed OSD (OSD_ID=N)"
	@echo "  scenario-osd-add         Add replacement OSD"
	@echo "  scenario-dc-fail         Power off FAILED_HOST (datacenter failure)"
	@echo "  scenario-dc-recover      Restore and rejoin FAILED_HOST"
	@echo "  scenario-expand          Add 2 OSDs, recalculate PGs"
	@echo "  scenario-shrink          Remove 1 OSD, recalculate PGs (OSD_ID=N)"
	@echo "  pg-calc                  Show PG calculation for current cluster"
