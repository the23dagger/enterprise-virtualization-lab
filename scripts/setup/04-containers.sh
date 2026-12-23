#!/usr/bin/env bash
# Stage 4: the three containers (web, docker, backup server).
set -euo pipefail
cd "$(dirname "$0")"; . ./lab.env
UBUNTU=$(ls "$TEMPLATE_DIR"/cache/ubuntu-24.04-standard*_amd64* | tail -1)
DEBIAN=$(ls "$TEMPLATE_DIR"/cache/debian-13-standard*_amd64* | tail -1)
KEYS=/root/.ssh/authorized_keys

# create <id> <name> <template> <disk GB> <MB RAM> <cores> <vlan> <ip> <gateway> [extra options]
create() {
  local id=$1 name=$2 tpl=$3 disk=$4 mem=$5 cores=$6 vlan=$7 ip=$8 gw=$9; shift 9
  if pct status "$id" >/dev/null 2>&1; then echo "CT $id exists"; else
    pct create "$id" "$tpl" --hostname "$name" --unprivileged 1 --features nesting=1 \
      --rootfs "$GUEST_STORAGE:$disk" --memory "$mem" --swap 256 --cores "$cores" \
      --net0 "name=eth0,bridge=$BRIDGE_LAN,tag=$vlan,ip=$ip/24,gw=$gw" \
      --nameserver "$DNS" --ssh-public-keys "$KEYS" --onboot 1 "$@"
  fi
  pct status "$id" | grep -q running || pct start "$id"
}

create $CT_WEB    web01    "$UBUNTU" 6  512 1 $VLAN_SRV  $IP_WEB    $GW_SRV
create $CT_DOCKER docker01 "$UBUNTU" 12 1024 1 $VLAN_SRV $IP_DOCKER $GW_SRV --features nesting=1,keyctl=1

# The datastore lives on the separate disk. In an unprivileged container the
# "backup" user (34) appears on the host as 100034.
mkdir -p "$BACKUP_MOUNT/pbs"; chown 100034:100034 "$BACKUP_MOUNT/pbs"
create $CT_PBS    pbs01    "$DEBIAN" 8  768 1 $VLAN_MGMT $IP_PBS    $GW_MGMT --mp0 "$BACKUP_MOUNT/pbs,mp=/datastore"

pct list
