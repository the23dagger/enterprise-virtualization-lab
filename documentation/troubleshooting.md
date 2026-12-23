# Troubleshooting

## Problems met while building this lab

### The Proxmox host froze under load

**Problem:** With 4 vCPUs the host stopped twice during software installation. It answered
ping, but not SSH, and later restarted by itself.
**Cause:** Virtualization-based security is on in Windows, so VirtualBox runs on the
Windows hypervisor. `VBox.log` shows `Attempting fall back to NEM` and long time gaps. In
an earlier lab on the same PC, VMs with more than one CPU froze as well. The restart fits
the Proxmox watchdog, which resets a host that stalls for 10 seconds. The exact cause
inside VirtualBox was not proven.
**Fix:** 1 vCPU. After that, installation, backups, the drill and a reboot ran without a
freeze.

### No KVM inside the lab

**Problem:** The Proxmox installer warned that there is no hardware virtualization.
**Cause:** Even with nested virtualization on, `VBox.log` says `Can't turn on nested
VT-x/AMD-V when NEM is used`.
**Fix:** The servers are containers, and one VM runs with `kvm: 0`. Turning off the
Windows security features would allow KVM, but was not worth it for a lab.

### The wrong template was downloaded

**Problem:** `pveam` also lists ARM templates, and the script took the last match:
`arm64`.
**Fix:** The script now asks for `amd64`.

### The backup server stage failed on the second run

**Problem:** `apt` stopped with `401 Unauthorized`.
**Cause:** The package adds the paid repository. The script removed that file at the end,
but the first run was interrupted before this step.
**Fix:** The script removes the file before and after the installation.

### Guests could open the Proxmox panel

**Problem:** The gateway address of each VLAN belongs to the host, so guests could reach
port 8006 there.
**Fix:** New rules for traffic *to* the host, and tests that expect the connection to fail.

### The ISO download was slow

**Fix:** The file was downloaded in parts. The SHA256 value of the complete file was then
compared with the official one.
