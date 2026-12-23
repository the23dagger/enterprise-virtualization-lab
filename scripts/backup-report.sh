#!/usr/bin/env bash
# Latest backup of every guest. Exit code 1 if one is missing or too old.
# Usage: backup-report.sh [max age in hours, default 26]
set -uo pipefail
MAX=${1:-26}; STORE=${STORE:-pbs01}; SKIP=${SKIP:-104}
now=$(date +%s); rc=0
list=$(pvesh get "/nodes/$(hostname)/storage/$STORE/content" --content backup --output-format json) ||
  { echo "Cannot read storage $STORE"; exit 1; }

printf '%-5s %-10s %-17s %-8s %-9s %s\n' ID NAME LAST-BACKUP AGE SIZE STATE
while IFS=$'\t' read -r id name; do
  [[ " $SKIP " == *" $id "* ]] && continue
  IFS=$'\t' read -r t size < <(jq -r --argjson i "$id" \
    '[.[] | select(.vmid==$i)] | max_by(.ctime) // empty | [.ctime,.size] | @tsv' <<<"$list")
  if [ -z "${t:-}" ]; then
    printf '%-5s %-10s %-17s %-8s %-9s %s\n' "$id" "$name" - - - MISSING; rc=1; continue
  fi
  age=$(( (now-t)/3600 )); state=OK
  [ "$age" -ge "$MAX" ] && { state="TOO OLD"; rc=1; }
  printf '%-5s %-10s %-17s %-8s %-9s %s\n' "$id" "$name" "$(date -d @"$t" '+%F %H:%M')" "${age}h" "$((size/1048576))M" "$state"
  t=
done < <(pvesh get /cluster/resources --type vm --output-format json | jq -r 'sort_by(.vmid)[] | [.vmid,.name] | @tsv')
exit $rc
