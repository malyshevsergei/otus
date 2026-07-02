# SSH port (change if non-standard)
ssh_port: 22

# nginx tunables
nginx_workers: auto
nginx_worker_connections: 1024
nginx_server_name: webportal.local
nginx_root: /var/www/html

# Uncomment to proxy /app/ to a backend
# nginx_upstream: 127.0.0.1:8080
