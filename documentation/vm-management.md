# Guest management

## Containers and virtual machines

| | LXC container | Virtual machine |
| --- | --- | --- |
| Kernel | Shared with the host | Its own |
| Memory used here | 30 to 90 MB | about 180 MB |
| Isolation | Weaker | Stronger |
| Other systems, such as Windows | No | Yes |

All containers are *unprivileged*: root inside the container is a normal user on the host.

## vm01

`06-vm.sh` creates vm01 from the Debian cloud image. Cloud-init sets the name, address,
user and SSH key at first boot, so no installer is needed. Without KVM it needs about 95
seconds to start; that is the cost of software emulation.

## Resources

| Guest | Memory limit | Disk |
| --- | --- | --- |
| web01 | 512 MB | 6 GB |
| docker01 | 1024 MB | 12 GB |
| pbs01 | 768 MB | 8 GB |
| vm01 | 512 MB | 3 GB |

## Everyday commands

```bash
pct list                      # containers
qm list                       # virtual machines
pct enter 102                 # shell inside a container
pct set 102 --memory 768      # change a limit
pct snapshot 102 before-update
pct rollback 102 before-update
pct delsnapshot 102 before-update
```

## Snapshot or backup?

A snapshot is stored on the same disk as the guest. It is quick and good before a risky
change, but it is lost together with the disk or the guest. A backup is a full copy in
another place. Delete snapshots when they are no longer needed, because they keep growing.
