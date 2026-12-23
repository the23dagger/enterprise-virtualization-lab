# Disaster recovery

`tests/recovery-test.sh --yes` practises these cases and checks the website after each.

| Case | Method | Result on 23 December 2026 |
| --- | --- | --- |
| Bad change inside web01 | Snapshot and rollback | Website back |
| web01 completely lost | Restore from pbs01 | Website back after 24 seconds |
| Check of a VM backup | Restore vm01 as VM 911, without network | Boots to the login prompt |

In the first case the drill deletes the website and the Nginx configuration. In the second
it takes a new backup, then destroys the container.

## Restore by hand

```bash
pvesm list pbs01                          # choose a backup
pct stop 102 && pct destroy 102           # only if the damaged guest still exists
pct restore 102 <backup> --storage local-lvm --unprivileged 1
pct start 102

qmrestore <backup> 110 --storage local-lvm
```

Test a VM backup under a new ID and with `link_down=1` on its network card. Otherwise two
machines use the same address.

## If the whole host is lost

This case is **not tested**. The plan is:

1. Install Proxmox again and run stages 1 and 2.
2. Mount the old backup disk at `/mnt/backup`. Do not run stage 3 on it.
3. Restore pbs01 from its weekly backup, or create it again and add the datastore.
4. Restore the other guests from pbs01.

The weekly backup of pbs01 is on the system disk. For real use, copy it somewhere else.
