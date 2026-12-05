#!/bin/sh
# Puts the relay and quick match on an Ubuntu or Debian server, or updates it. Run as root in a folder with
# relay.py, vampire-relay.service and Caddyfile, for example after:  scp tools/relay.py tools/server/* root@server:/root/vampire/
set -e
cd "$(dirname "$0")"
id vampire >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin vampire
install -d -m 755 /opt/vampire-relay
install -m 644 relay.py /opt/vampire-relay/relay.py
install -m 644 vampire-relay.service /etc/systemd/system/vampire-relay.service
systemctl daemon-reload
systemctl enable vampire-relay
systemctl restart vampire-relay
command -v caddy >/dev/null || DEBIAN_FRONTEND=noninteractive apt-get install -y -q caddy
install -m 644 Caddyfile /etc/caddy/Caddyfile
systemctl reload-or-restart caddy
systemctl is-active vampire-relay caddy
