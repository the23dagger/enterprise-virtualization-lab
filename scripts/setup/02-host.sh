#!/usr/bin/env bash
# Stage 2: package repositories and base tools on the Proxmox host.
set -euo pipefail

cd /etc/apt/sources.list.d
# The enterprise repositories need a paid subscription; without one apt fails.
for f in pve-enterprise.sources ceph.sources; do
  if [ -f "$f" ]; then mv "$f" "$f.disabled"; fi
done

cat > pve-no-subscription.sources <<'EOF'
Types: deb
URIs: http://download.proxmox.com/debian/pve
Suites: trixie
Components: pve-no-subscription
Signed-By: /usr/share/keyrings/proxmox-archive-keyring.gpg
EOF

apt-get update -q
DEBIAN_FRONTEND=noninteractive apt-get install -yq jq curl
pveversion
