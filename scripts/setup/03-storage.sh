#!/usr/bin/env bash
# Stage 3: separate backup disk, storage content types and guest images.
# Usage: 03-storage.sh <empty-backup-disk>, for example /dev/sdb
set -euo pipefail
cd "$(dirname "$0")"; . ./lab.env
DISK=${1:?backup disk, see: lsblk}

if ! mountpoint -q "$BACKUP_MOUNT"; then
  # Never format a disk that already holds something.
  if [ -n "$(lsblk -no FSTYPE,PARTTYPE "$DISK" | tr -d ' \n')" ]; then
    echo "$DISK is not empty, stopping"; exit 1
  fi
  mkfs.ext4 -q -L lab-backup "$DISK"
  mkdir -p "$BACKUP_MOUNT"
  grep -q 'LABEL=lab-backup' /etc/fstab ||
    echo "LABEL=lab-backup $BACKUP_MOUNT ext4 defaults,nofail 0 2" >> /etc/fstab
  systemctl daemon-reload
  mount "$BACKUP_MOUNT"
fi

pvesm set local --content iso,vztmpl,backup,snippets,import

mkdir -p "$TEMPLATE_DIR/cache" /var/lib/vz/import
pveam update >/dev/null
fetch_template() {
  local name; name=$(pveam available --section system | awk '{print $2}' | grep "^$1.*_amd64" | sort -V | tail -1)
  [ -f "$TEMPLATE_DIR/cache/$name" ] || pveam download local "$name"
}
fetch_image() {
  local base=https://cloud.debian.org/images/cloud/trixie/latest f=debian-13-genericcloud-amd64.qcow2
  cd /var/lib/vz/import
  [ -f "$f" ] && return
  curl -fsSL -o "$f.part" "$base/$f"
  local want; want=$(curl -fsSL "$base/SHA512SUMS" | awk -v f="$f" '$2==f{print $1}')
  echo "$want  $f.part" | sha512sum -c -
  mv "$f.part" "$f"
}
# The three downloads are independent, so run them side by side.
fetch_template ubuntu-24.04-standard & p1=$!
fetch_template debian-13-standard & p2=$!
( fetch_image ) & p3=$!
wait $p1; wait $p2; wait $p3
pvesm status; df -h "$BACKUP_MOUNT"
