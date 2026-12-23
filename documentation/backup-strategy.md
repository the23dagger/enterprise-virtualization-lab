# Backup strategy

| Time | Job |
| --- | --- |
| 02:00 daily | Backup of web01, docker01 and vm01 to pbs01, without stopping them |
| 03:00 daily | Remove old backups: keep 7 daily, 4 weekly, 3 monthly |
| 04:00 daily | Verify the checksums of the stored backups |
| 05:00 daily | Free the space of removed backups |
| 07:00 daily | `backup-report.sh`: warns if a backup is missing or older than 26 hours |
| Sunday 01:00 | Backup of pbs01 itself to `local`, keep the last 2 |

pbs01 is not part of the nightly job because it cannot store its own backup in itself. The
weekly copy holds its configuration, not the datastore.

Proxmox Backup Server stores equal blocks only once. The first backups of the three guests
are 5.4 GB in size but take about 1.3 GB on the disk.

## Access

Proxmox signs in with the API token `pve@pbs!pve01` and the role *DatastoreBackup*. It can
create and read its own backups but not delete them. Removal is done only by the backup
server. The token is created by `07-backup.sh` and is not in this repository.

## Reports

`08-monitoring.sh` writes both reports to `/var/log/lab-monitor.log` and
`/var/log/lab-backup-report.log`. No e-mail is sent.
