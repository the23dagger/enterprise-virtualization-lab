# Enterprise Virtualization & Infrastructure Management Lab

One Proxmox VE host that runs a web server, a Docker server, a virtual machine and a
backup server on separate VLANs, with nightly backups and a tested recovery procedure.

![Infrastructure](architecture/infrastructure-diagram.png)

## Project overview

A company wants to run several servers on one physical machine instead of buying a
computer for each. This project builds that platform with Proxmox VE, separates the
servers on the network, backs them up every night, and proves with a drill that a
destroyed server can be brought back.

## What is configured

| Area | Result |
| --- | --- |
| Virtualization | Proxmox VE 9.3 with three LXC containers and one QEMU virtual machine |
| Network | VLAN-aware Linux bridge, two VLANs, NAT, published ports, firewall rules |
| Storage | Thin-provisioned guest disks, separate disk for backups |
| Docker | Nginx with Docker Compose, health check, volume, automatic restart |
| Backup | Proxmox Backup Server, nightly job, retention, daily verification |
| Recovery | Scripted drill: rollback, full loss and restore, restore to a new VM |
| Monitoring | Health report every 15 minutes, backup report every morning |

| Guest | Type | System | Address | VLAN |
| --- | --- | --- | --- | --- |
| web01 (102) | LXC | Ubuntu 24.04, Nginx | 10.20.20.10 | 20 |
| docker01 (103) | LXC | Ubuntu 24.04, Docker | 10.20.20.20 | 20 |
| vm01 (110) | VM | Debian 13, cloud-init | 10.20.20.30 | 20 |
| pbs01 (104) | LXC | Debian 13, Proxmox Backup Server | 10.10.10.10 | 10 |

![Network](architecture/network-diagram.png)

## Requirements

- VirtualBox 7 with a Host-Only network, 192.168.56.0/24 in this lab
- 5 GB of free RAM and about 20 GB of free disk space
- Proxmox VE 9 ISO

## Installation guide

Install Proxmox VE first: [documentation/proxmox-installation.md](documentation/proxmox-installation.md).
Then copy `configurations`, `scripts` and `tests` to the host, for example to `/root/lab`,
and run the stages in order as root. Read each script first, they are short.

| Stage | Command in `scripts/setup` | Guide |
| --- | --- | --- |
| 1 | `bash 01-network.sh nic0 nic1` | [Network](documentation/network-configuration.md) |
| 2 | `bash 02-host.sh` | [Installation](documentation/proxmox-installation.md) |
| 3 | `bash 03-storage.sh /dev/sdb` | [Storage](documentation/storage-management.md) |
| 4 | `bash 04-containers.sh` | [Guests](documentation/vm-management.md) |
| 5 | `bash 05-services.sh` | [Docker](documentation/docker-deployment.md) |
| 6 | `bash 06-vm.sh` | [Guests](documentation/vm-management.md) |
| 7 | `bash 07-backup.sh` | [Backup](documentation/backup-strategy.md) |
| 8 | `bash 08-monitoring.sh` | [Backup](documentation/backup-strategy.md) |

Stage 3 formats the disk you name. It stops if that disk is not empty.

## Testing results

| Test | Result | Output |
| --- | --- | --- |
| Server: platform, guests, network, services, backup | 40 of 40 passed | [lab-test.txt](tests/results/lab-test.txt) |
| Windows client: panel, websites, blocked ports | 7 of 7 passed | [client-test.txt](tests/results/client-test.txt) |
| Recovery drill | Passed, web01 back 24 seconds after it was destroyed | [recovery-test.txt](tests/results/recovery-test.txt) |

Tested on 23 December 2026. The server and client tests ran after a reboot of the host.
They include things that must *fail*, such as a web server opening the backup server.

```bash
bash tests/lab-test.sh                 # on the host, changes nothing
bash tests/recovery-test.sh --yes      # destroys and restores web01
```

```powershell
powershell -ExecutionPolicy Bypass -File tests\client-test.ps1
```

## Screenshots

Console images show real command output on the host's own screen.

| Area | Images |
| --- | --- |
| Installation | [Network](screenshots/proxmox/03-management-network.png), [summary](screenshots/proxmox/04-install-summary.png), [first boot](screenshots/proxmox/05-first-boot.png) |
| Host | [Memory, disks, health report](screenshots/proxmox/06-host-status.png), [web panel](screenshots/proxmox/07-web-panel-login.png) |
| Guests | [Containers and VM](screenshots/virtual-machines/01-guests.png) |
| Network | [VLANs and firewall](screenshots/network/01-vlan-and-firewall.png) |
| Storage | [Pools and thin volumes](screenshots/storage/01-storage.png) |
| Docker | [Container, volume, logs](screenshots/docker/01-containers.png), [website](screenshots/docker/02-website.png) |
| Backup | [Backups and jobs](screenshots/backup/01-backups.png), [recovery drill](screenshots/backup/02-recovery-drill.png) |

## Known limits

- **No hardware virtualization inside the lab.** Windows uses VT-x for its own security
  features, so VirtualBox cannot pass it on. vm01 runs in software emulation, which is
  slow, and the servers are containers. This is also why there is **no Windows Server
  guest**: it is not practical in emulation. On a physical host, `06-vm.sh` detects KVM
  and uses it.
- **One host.** The backup disk is separate, but it is in the same computer. A company
  would keep a second copy at another location.
- **Backups need the lab to be running** at night. Missed jobs start after the next boot.
- The web panel uses the self-signed certificate that Proxmox creates.

## Lessons learned

- **A backup counts only after a restore.** The drill deletes a server and brings it back.
- **Test what must fail.** The first firewall version let guests reach the Proxmox panel.
- **More CPUs are not always faster.** With 4 vCPUs the host froze; with 1 it is stable.
- **Scripts must survive a second run.** An interrupted installation showed which did not.

Details: [documentation/troubleshooting.md](documentation/troubleshooting.md)

## License

[MIT](LICENSE)
