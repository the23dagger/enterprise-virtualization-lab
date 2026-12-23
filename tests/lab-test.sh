#!/usr/bin/env bash
# Read-only checks of the whole lab. Run on the Proxmox host as root.
# The groups do not depend on each other and run side by side.
set -uo pipefail
cd "$(dirname "$0")"; . ../scripts/setup/lab.env
OUT=$(mktemp -d); trap 'rm -rf "$OUT"' EXIT

ok()   { if "${@:2}" >/dev/null 2>&1; then echo "PASS  $1"; else echo "FAIL  $1"; fi; }
deny() { if "${@:2}" >/dev/null 2>&1; then echo "FAIL  $1"; else echo "PASS  $1"; fi; }
sh_()  { bash -o pipefail -c "$1"; }
in_()  { local id=$1; shift; pct exec "$id" -- "$@"; }
tcp()  { in_ "$1" timeout 4 bash -c "exec 3<>/dev/tcp/$2/$3"; }

platform() {
  echo "[Platform]"
  ok "Web panel answers on 8006" curl -fsSk -o /dev/null https://127.0.0.1:8006/
  for s in pveproxy pvedaemon pvestatd pvescheduler; do ok "Service $s is active" systemctl is-active $s; done
  ok "No failed systemd units" sh_ '[ -z "$(systemctl --failed --no-legend)" ]'
  ok "apt works without a subscription" sh_ 'apt-get update 2>&1 | tee /dev/stderr | { ! grep -qE "^(E|Err)"; }'
}
guests() {
  echo "[Guests]"
  for i in $CT_WEB $CT_DOCKER $CT_PBS; do
    ok "CT $i is running" sh_ "pct status $i | grep -q running"
    ok "CT $i is unprivileged" sh_ "pct config $i | grep -q '^unprivileged: 1'"
  done
  ok "VM $VM_TEST is running" sh_ "qm status $VM_TEST | grep -q running"
  # The host's own key was given to the VM by cloud-init.
  ok "VM $VM_TEST accepts a key login and runs a command" sh_ \
    "ssh -o BatchMode=yes -o ConnectTimeout=20 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null labadmin@$IP_VM hostname | grep -qx vm01"
}
network() {
  echo "[Network]"
  ok "vmbr1 is VLAN aware" sh_ '[ "$(cat /sys/class/net/vmbr1/bridge/vlan_filtering)" = 1 ]'
  ok "web01 reaches docker01 in the same VLAN" tcp $CT_WEB $IP_DOCKER 8080
  ok "docker01 reaches web01 in the same VLAN" tcp $CT_DOCKER $IP_WEB 80
  ok "vm01 answers ping from web01" in_ $CT_WEB ping -c2 -W3 $IP_VM
  ok "web01 reaches the internet by name" in_ $CT_WEB getent hosts deb.debian.org
  ok "pbs01 reaches the internet by name" in_ $CT_PBS getent hosts deb.debian.org
  deny "web01 cannot open the backup server" tcp $CT_WEB $IP_PBS 8007
  deny "docker01 cannot open the backup server" tcp $CT_DOCKER $IP_PBS 8007
  for i in $CT_WEB $CT_PBS; do
    gw=$(pct config "$i" | grep -o 'gw=[0-9.]*' | cut -d= -f2)
    ok   "CT $i can ping its gateway" in_ "$i" ping -c1 -W3 "$gw"
    deny "CT $i cannot open the Proxmox panel" tcp "$i" "$gw" 8006
  done
  ok "The host can open the backup server" sh_ "curl -fsSk -o /dev/null https://$IP_PBS:8007/"
}
services() {
  echo "[Services]"
  ok "web01 serves its page" sh_ "curl -fsS http://$IP_WEB/ | grep -q web01"
  ok "docker01 serves its page" sh_ "curl -fsS http://$IP_DOCKER:8080/ | grep -q docker01"
  ok "The Nginx container is healthy" sh_ "pct exec $CT_DOCKER -- docker inspect -f '{{.State.Health.Status}}' lab-nginx | grep -qx healthy"
  ok "The container restarts by itself" sh_ "pct exec $CT_DOCKER -- docker inspect -f '{{.HostConfig.RestartPolicy.Name}}' lab-nginx | grep -qx unless-stopped"
  ok "The Docker volume exists" in_ $CT_DOCKER docker volume inspect lab_nginx-logs
}
backup() {
  echo "[Storage and backup]"
  for s in local local-lvm pbs01; do ok "Storage $s is active" sh_ "pvesm status | awk '\$1==\"$s\"{print \$3}' | grep -qx active"; done
  ok "Backups are on their own disk" sh_ "[ \"\$(findmnt -no SOURCE $BACKUP_MOUNT)\" != \"\$(findmnt -no SOURCE /)\" ]"
  ok "Nightly backup job is enabled" sh_ "pvesh get /cluster/backup/lab-nightly --output-format json | jq -e '.enabled != 0'"
  ok "Every guest has a recent backup" ../scripts/backup-report.sh
  ok "The backup token cannot administer the server" sh_ \
    "pct exec $CT_PBS -- proxmox-backup-manager acl list --output-format json | jq -e '[.[] | select(.ugid|startswith(\"pve@pbs\")) | .roleid] | length > 0 and all(. == \"DatastoreBackup\")'"
}

groups=(platform guests network services backup)
for g in "${groups[@]}"; do $g > "$OUT/$g" 2>&1 & done; wait
echo "Lab test, $(date '+%F %T'), $(pveversion | cut -d' ' -f1)"
for g in "${groups[@]}"; do echo; cat "$OUT/$g"; done
pass=$(cat "$OUT"/* | grep -c '^PASS'); fail=$(cat "$OUT"/* | grep -c '^FAIL')
echo; echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
