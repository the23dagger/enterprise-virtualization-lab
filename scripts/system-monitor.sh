#!/usr/bin/env bash
# Short health report for the Proxmox host and its guests.
# Exit code 1 if a storage or the memory is above the limit, or a guest is down.
set -uo pipefail
LIMIT=${LIMIT:-85}
warn=0
alert() { echo "  WARNING: $*"; warn=1; }

echo "== $(hostname) $(date '+%F %T') =="
echo "Load: $(cut -d' ' -f1-3 /proc/loadavg)  CPUs: $(nproc)  $(uptime -p)"

read -r total avail < <(awk '/MemTotal/{t=$2}/MemAvailable/{a=$2}END{print t,a}' /proc/meminfo)
mem=$(( (total-avail)*100/total ))
echo "Memory: ${mem}% of $((total/1024)) MB"
[ "$mem" -ge "$LIMIT" ] && alert "memory at ${mem}%"

echo; echo "Storage:"
while read -r name type status _ _ _ pct; do
  [ "$name" = Name ] && continue
  p=${pct%%.*}; printf '  %-10s %-8s %-8s %s\n' "$name" "$type" "$status" "$pct"
  [ "$status" = active ] || alert "storage $name is $status"
  [[ "$p" =~ ^[0-9]+$ ]] && [ "$p" -ge "$LIMIT" ] && alert "storage $name at $pct"
done < <(pvesm status)

echo; echo "Guests:"
while IFS=$'\t' read -r id name type status mem max onboot; do
  printf '  %-4s %-10s %-5s %-8s %5s / %s MB\n' "$id" "$name" "$type" "$status" "$mem" "$max"
  if [ "$status" != running ] && [ "$onboot" = 1 ]; then alert "$name should be running"; fi
done < <(pvesh get /cluster/resources --type vm --output-format json |
  jq -r 'sort_by(.vmid)[] | [.vmid,.name,.type,.status,((.mem//0)/1048576|floor),(.maxmem/1048576|floor)] | @tsv' |
  while IFS=$'\t' read -r id rest; do
    boot=$( { pct config "$id" 2>/dev/null || qm config "$id"; } | awk '/^onboot:/{print $2}')
    printf '%s\t%s\t%s\n' "$id" "$rest" "${boot:-0}"
  done)

echo; [ $warn = 0 ] && echo "Result: OK" || echo "Result: attention needed"
exit $warn
