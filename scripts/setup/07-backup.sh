#!/usr/bin/env bash
# Stage 7: datastore, a backup-only API token, nightly jobs and retention.
set -euo pipefail
cd "$(dirname "$0")"; . ./lab.env
pbs() { pct exec $CT_PBS -- proxmox-backup-manager "$@"; }
has() { pbs "$1" list --output-format json | jq -e --arg v "$3" ".[] | select(.$2==\$v)" >/dev/null; }

has datastore name lab || pbs datastore create lab /datastore
has user userid pve@pbs || pbs user create pve@pbs --comment "Proxmox VE backups"

# The token may write and read its own backups, but not delete them.
if ! pvesm status --storage pbs01 >/dev/null 2>&1; then
  pbs user delete-token pve@pbs pve01 >/dev/null 2>&1 || true
  SECRET=$(pbs user generate-token pve@pbs pve01 | sed 's/^Result: //' | jq -r .value)
  [ -n "$SECRET" ] && [ "$SECRET" != null ]
  pbs acl update /datastore/lab DatastoreBackup --auth-id pve@pbs
  pbs acl update /datastore/lab DatastoreBackup --auth-id 'pve@pbs!pve01'
  FP=$(pbs cert info | awk -F': ' '/Fingerprint/{print $2}')
  pvesm add pbs pbs01 --server $IP_PBS --datastore lab --username 'pve@pbs!pve01' \
    --password "$SECRET" --fingerprint "$FP" --content backup
fi

# Retention and verification run on the backup server itself.
has prune-job id lab-prune || pbs prune-job create lab-prune --store lab --schedule 03:00 \
  --keep-daily 7 --keep-weekly 4 --keep-monthly 3
has verify-job id lab-verify || pbs verify-job create lab-verify --store lab --schedule 04:00
pbs datastore update lab --gc-schedule 05:00

# Nightly backup of every guest except the backup server, which cannot back up
# itself into itself. It gets its own weekly archive on the host's local storage.
job() { pvesh get /cluster/backup --output-format json | jq -e --arg i "$1" '.[] | select(.id==$i)' >/dev/null; }
job lab-nightly || pvesh create /cluster/backup --id lab-nightly --schedule 02:00 --storage pbs01 \
  --all 1 --exclude $CT_PBS --mode snapshot --repeat-missed 1 --enabled 1
job lab-pbs-weekly || pvesh create /cluster/backup --id lab-pbs-weekly --schedule 'sun 01:00' --storage local \
  --vmid $CT_PBS --mode snapshot --compress zstd --prune-backups keep-last=2 --repeat-missed 1 --enabled 1
pvesm status
