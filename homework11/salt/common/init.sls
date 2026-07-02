common_packages:
  pkg.installed:
    - pkgs:
      - curl
      - vim
      - htop
      - net-tools
      - ca-certificates

ntp_sync:
  pkg.installed:
    - name: chrony
  service.running:
    - name: chrony
    - enable: true
    - require:
      - pkg: ntp_sync

# Ensure a shared deploy user exists on every node
deploy_user:
  user.present:
    - name: deploy
    - shell: /bin/bash
    - home: /home/deploy
    - createhome: true
    - groups:
      - sudo
