iptables_persistent:
  pkg.installed:
    - name: iptables-persistent

# Flush existing rules and apply clean policy
iptables_flush:
  cmd.run:
    - name: iptables -F && iptables -X && iptables -Z
    - onchanges_in:
      - file: iptables_rules_v4

iptables_rules_v4:
  file.managed:
    - name: /etc/iptables/rules.v4
    - source: salt://iptables/files/rules.v4.j2
    - template: jinja
    - user: root
    - group: root
    - mode: '0640'
    - require:
      - pkg: iptables_persistent

# Reload rules whenever the file changes
iptables_restore:
  cmd.wait:
    - name: iptables-restore < /etc/iptables/rules.v4
    - watch:
      - file: iptables_rules_v4
