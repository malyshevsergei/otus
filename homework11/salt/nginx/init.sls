nginx_pkg:
  pkg.installed:
    - name: nginx

nginx_conf:
  file.managed:
    - name: /etc/nginx/nginx.conf
    - source: salt://nginx/files/nginx.conf.j2
    - template: jinja
    - user: root
    - group: root
    - mode: '0644'
    - require:
      - pkg: nginx_pkg
    - watch_in:
      - service: nginx_service

nginx_vhost:
  file.managed:
    - name: /etc/nginx/sites-available/webportal.conf
    - source: salt://nginx/files/vhost.conf.j2
    - template: jinja
    - user: root
    - group: root
    - mode: '0644'
    - require:
      - pkg: nginx_pkg
    - watch_in:
      - service: nginx_service

nginx_vhost_enabled:
  file.symlink:
    - name: /etc/nginx/sites-enabled/webportal.conf
    - target: /etc/nginx/sites-available/webportal.conf
    - require:
      - file: nginx_vhost

nginx_default_disabled:
  file.absent:
    - name: /etc/nginx/sites-enabled/default

nginx_service:
  service.running:
    - name: nginx
    - enable: true
    - require:
      - pkg: nginx_pkg
      - file: nginx_conf
      - file: nginx_vhost_enabled
