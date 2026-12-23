# Proxmox installation

Proxmox VE is a type 1 hypervisor: it runs directly on the hardware. VirtualBox is type
2: it runs as a program on Windows. In this lab Proxmox is a guest of VirtualBox and the
host of its own containers and VMs.

## Virtual machine

| Setting | Value |
| --- | --- |
| CPU | 1 vCPU, see [troubleshooting](troubleshooting.md) |
| Memory | 5120 MB |
| Disk 1 | 64 GB, system and guests |
| Disk 2 | 32 GB, backups only |
| Adapter 1 | Host-Only, for management |
| Adapter 2 | NAT, for outbound internet |

Both disks are dynamic and grow as they are used.

## Steps

1. Download the ISO from proxmox.com and compare its SHA256 value with the official
   `SHA256SUMS` file.
2. Start the VM from the ISO and choose **Install Proxmox VE (Terminal UI)**.
3. A warning about missing KVM support is expected here.
   ![Warning](../screenshots/proxmox/02-no-kvm-warning.png)
4. Select the 64 GB disk, the country and the time zone, and set a strong root password.
5. For the management interface choose the **Host-Only** adapter. The installer suggests
   the NAT adapter, which the PC cannot reach.
   ![Management network](../screenshots/proxmox/03-management-network.png)
6. After the restart open `https://192.168.56.40:8006` and sign in as `root` with the
   realm *Linux PAM*. The browser warns about the self-signed certificate.

Install your SSH public key in `/root/.ssh/authorized_keys` before you run the scripts.
The guests get the same key.

## Package repositories

Proxmox enables its paid repository by default, and `apt update` then fails with
`401 Unauthorized`. `02-host.sh` turns it off and adds the free `pve-no-subscription`
repository. Proxmox recommends the paid one for production.
