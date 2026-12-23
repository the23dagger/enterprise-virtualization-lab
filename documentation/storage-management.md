# Storage management

| Storage | Type | Disk | Content |
| --- | --- | --- | --- |
| `local` | Directory | System disk | Templates, images, weekly backup of pbs01 |
| `local-lvm` | LVM-thin | System disk | Guest disks and snapshots |
| `pbs01` | Proxmox Backup Server | Backup disk | Backups |

## Thin provisioning

A thick disk takes its full size at once. A thin disk takes only what the guest has
written. Here the guests have disks of 29 GB in total, in a pool of 22 GB, and use about
6 GB. This saves space but has a risk: if the pool fills up, all guests get write errors.
`system-monitor.sh` therefore warns at 85 %.

## Backup disk

`03-storage.sh` formats the second disk as ext4 and mounts it at `/mnt/backup` by label.
It stops if the disk already has a file system or partitions. The datastore folder belongs
to user 100034, which is the `backup` user inside the unprivileged container pbs01.

```bash
pvesm status                              # all storages
lvs -o lv_name,lv_size,data_percent       # real use of each thin disk
```
