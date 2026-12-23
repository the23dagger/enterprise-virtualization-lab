#!/usr/bin/env bash
# Stage 5: software inside the containers. The three installs run side by side.
set -euo pipefail
cd "$(dirname "$0")"; . ./lab.env
CONF=$(cd ../../configurations && pwd)
export DEBIAN_FRONTEND=noninteractive

wait_net() { for _ in $(seq 60); do pct exec "$1" -- getent hosts deb.debian.org >/dev/null 2>&1 && return; sleep 1; done; echo "CT $1 has no network"; return 1; }

web() {
  wait_net $CT_WEB
  pct exec $CT_WEB -- bash -c 'apt-get update -q && DEBIAN_FRONTEND=noninteractive apt-get install -yq nginx'
  pct push $CT_WEB "$CONF/network/web01-index.html" /var/www/html/index.html
  pct exec $CT_WEB -- systemctl enable --now nginx
}

docker() {
  wait_net $CT_DOCKER
  pct exec $CT_DOCKER -- bash -c '
    set -e
    apt-get update -q; DEBIAN_FRONTEND=noninteractive apt-get install -yq ca-certificates curl
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
    . /etc/os-release
    printf "Types: deb\nURIs: https://download.docker.com/linux/ubuntu\nSuites: %s\nComponents: stable\nSigned-By: /etc/apt/keyrings/docker.asc\n" "$VERSION_CODENAME" > /etc/apt/sources.list.d/docker.sources
    apt-get update -q; DEBIAN_FRONTEND=noninteractive apt-get install -yq docker-ce docker-ce-cli containerd.io docker-compose-plugin
    mkdir -p /opt/lab/site'
  pct push $CT_DOCKER "$CONF/docker/compose.yaml" /opt/lab/compose.yaml
  pct push $CT_DOCKER "$CONF/docker/index.html" /opt/lab/site/index.html
  pct exec $CT_DOCKER -- docker compose -f /opt/lab/compose.yaml up -d --wait
}

pbs() {
  wait_net $CT_PBS
  pct push $CT_PBS /usr/share/keyrings/proxmox-archive-keyring.gpg /usr/share/keyrings/proxmox-archive-keyring.gpg
  pct push $CT_PBS "$CONF/storage/pbs-no-subscription.sources" /etc/apt/sources.list.d/pbs-no-subscription.sources
  pct exec $CT_PBS -- bash -c '
    set -e
    # The package adds the paid repository, which breaks apt without a subscription.
    ent=/etc/apt/sources.list.d/pbs-enterprise.sources
    rm -f $ent
    apt-get update -q
    DEBIAN_FRONTEND=noninteractive apt-get install -yq --no-install-recommends proxmox-backup-server
    rm -f $ent
    systemctl enable --now proxmox-backup proxmox-backup-proxy'
}

web    > /tmp/lab-web.log 2>&1    & p1=$!
docker > /tmp/lab-docker.log 2>&1 & p2=$!
pbs    > /tmp/lab-pbs.log 2>&1    & p3=$!
rc=0
wait $p1 && echo "web01 ready"    || { rc=1; echo "web01 FAILED";    tail -15 /tmp/lab-web.log; }
wait $p2 && echo "docker01 ready" || { rc=1; echo "docker01 FAILED"; tail -15 /tmp/lab-docker.log; }
wait $p3 && echo "pbs01 ready"    || { rc=1; echo "pbs01 FAILED";    tail -15 /tmp/lab-pbs.log; }
exit $rc
