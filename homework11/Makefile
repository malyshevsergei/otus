.PHONY: sync apply apply-nginx apply-iptables apply-common test-ping help

MASTER_IP ?= $(shell hostname -I | awk '{print $$1}')
TARGET    ?= '*'

# --- Deploy ---

sync:
	rsync -av --delete salt/   /srv/salt/
	rsync -av --delete pillar/ /srv/pillar/
	salt $(TARGET) saltutil.refresh_pillar
	salt $(TARGET) saltutil.sync_all

apply: sync
	salt $(TARGET) state.apply --state-verbose=False

apply-nginx: sync
	salt -G 'role:web' state.apply nginx --state-verbose=False

apply-iptables: sync
	salt $(TARGET) state.apply iptables --state-verbose=False

apply-common: sync
	salt $(TARGET) state.apply common --state-verbose=False

# --- Verify ---

test-ping:
	salt $(TARGET) test.ping

keys:
	salt-key -L

keys-accept:
	salt-key -A

help:
	@echo "Targets:"
	@echo "  sync            - Rsync salt/ and pillar/ to /srv/, refresh minions"
	@echo "  apply           - Apply full highstate to all minions"
	@echo "  apply-nginx     - Apply nginx state to web-role minions"
	@echo "  apply-iptables  - Apply iptables state to all minions"
	@echo "  apply-common    - Apply common state to all minions"
	@echo "  test-ping       - Ping all minions"
	@echo "  keys            - List pending/accepted minion keys"
	@echo "  keys-accept     - Accept all pending keys"
	@echo ""
	@echo "Overrides: make apply TARGET='web-*'"
