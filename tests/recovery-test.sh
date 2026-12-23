#!/usr/bin/env bash
# Failure drill. It damages and destroys the lab guest web01 on purpose and
# brings it back, and restores vm01 under a new ID. Lab use only.
#   Part A: snapshot and rollback of web01, then loss and full restore of web01.
#   Part B: restore of vm01 as VM 911 on an isolated network port, then boot.
set -euo pipefail
cd "$(dirname "$0")"; . ../scripts/setup/lab.env
[ "${1:-}" = --yes ] || { echo "This destroys web01 and restores it. Run with --yes."; exit 2; }
newest() { pvesm list pbs01 --vmid "$1" | awk 'NR>1{print $1}' | sort | tail -1; }
page()   { curl -fsS -m 3 "http://$IP_WEB/" 2>/dev/null | grep -q web01; }
until_() { local n=$1; shift; for _ in $(seq "$n"); do "$@" && return 0; sleep 1; done; return 1; }

part_a() {
  echo "[A1] Snapshot, damage, rollback"
  pct delsnapshot $CT_WEB drill >/dev/null 2>&1 || true
  pct snapshot $CT_WEB drill >/dev/null
  pct exec $CT_WEB -- rm -rf /var/www/html /etc/nginx
  pct exec $CT_WEB -- systemctl restart nginx 2>/dev/null || true
  if page; then echo "FAIL  damage was not visible"; return 1; else echo "PASS  website is down after the damage"; fi
  pct stop $CT_WEB; pct rollback $CT_WEB drill >/dev/null; pct start $CT_WEB
  until_ 120 page && echo "PASS  website is back after the rollback"
  pct delsnapshot $CT_WEB drill >/dev/null

  echo "[A2] Backup, total loss, restore"
  vzdump $CT_WEB --storage pbs01 --mode snapshot --quiet 1
  local b t0; b=$(newest $CT_WEB); t0=$(date +%s)
  pct stop $CT_WEB; pct destroy $CT_WEB
  if pct status $CT_WEB >/dev/null 2>&1; then echo "FAIL  web01 still exists"; return 1; fi
  echo "PASS  web01 is gone"
  pct restore $CT_WEB "$b" --storage $GUEST_STORAGE --unprivileged 1 >/dev/null
  pct start $CT_WEB
  until_ 120 page && echo "PASS  web01 restored from $b, website back after $(( $(date +%s)-t0 )) s"
}
part_b() {
  echo "[B] Restore vm01 as VM 911 and boot it"
  local b; b=$(newest $VM_TEST); [ -n "$b" ] || { echo "FAIL  no backup of vm01"; return 1; }
  if qm status 911 >/dev/null 2>&1; then echo "FAIL  VM 911 already exists"; return 1; fi
  qmrestore "$b" 911 --storage $GUEST_STORAGE --unique 1 >/dev/null
  echo "PASS  restored from $b"
  # Same IP as vm01, so the copy boots with its network cable unplugged.
  qm set 911 --name vm01-restored --onboot 0 \
    --net0 "$(qm config 911 | sed -n 's/^net0: //p'),link_down=1" >/dev/null
  qm start 911
  if timeout 420 python3 - <<'PY'
import socket,time
s=socket.socket(socket.AF_UNIX); s.connect('/var/run/qemu-server/911.serial0'); s.settimeout(5)
buf=b''; last=0
while b'login:' not in buf:
    if time.time()-last>15: s.sendall(b'\n'); last=time.time()
    try: buf=(buf+s.recv(4096))[-4096:]
    except socket.timeout: pass
PY
  then echo "PASS  restored VM boots to the login prompt"; else echo "FAIL  no login prompt"; fi
  qm stop 911; qm destroy 911 --purge 1 >/dev/null
}

echo "Recovery drill, $(date '+%F %T')"
O=$(mktemp -d); trap 'rm -rf "$O"' EXIT
part_a > "$O/a" 2>&1 & a=$!; part_b > "$O/b" 2>&1 & b=$!
rc=0; wait $a || rc=1; wait $b || rc=1
cat "$O/a" "$O/b"; if grep -q '^FAIL' "$O"/*; then rc=1; fi
echo; [ $rc = 0 ] && echo "Drill passed" || echo "Drill FAILED"
exit $rc
