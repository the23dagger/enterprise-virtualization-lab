# Network configuration

![Network](../architecture/network-diagram.png)

| Interface | Purpose | Address |
| --- | --- | --- |
| `vmbr0` | Management bridge on the Host-Only adapter | 192.168.56.40 |
| `nic1` | Uplink through VirtualBox NAT | DHCP |
| `vmbr1` | VLAN-aware bridge for guests, no physical port | none |
| `vmbr1.10` | Gateway of VLAN 10, backup | 10.10.10.1 |
| `vmbr1.20` | Gateway of VLAN 20, servers | 10.20.20.1 |

A guest does not know about VLANs. Proxmox adds the tag at its virtual network card, for
example `bridge=vmbr1,tag=20`.

## Traffic rules

| From | To | Allowed |
| --- | --- | --- |
| Windows PC | Panel 8006, SSH 22 | Yes |
| Windows PC | 8080 to web01, 8081 to docker01 | Yes |
| VLAN 20 | Other servers in VLAN 20, internet | Yes |
| VLAN 20 | VLAN 10, the backup server | No |
| Any guest | Panel or SSH of the host, management network | No, only ping |
| Proxmox host | Backup server 8007 | Yes |

Why the backup network is separate: someone who takes over a web server should not be
able to reach the backups. The host starts every backup, so servers do not need access.

The rules are in `configurations/network/lab-firewall.sh` and load with the network.

## Finding a network problem

```bash
ip -br addr                   # does the interface have its address?
bridge vlan show              # does the guest port have the right VLAN?
iptables -vnL LAB-FWD         # do the packet counters of a rule go up?
pct exec 102 -- ping -c2 10.20.20.1
```
