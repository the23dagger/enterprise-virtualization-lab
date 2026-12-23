#!/usr/bin/env bash
# Stage 6: one full virtual machine from a Debian cloud image.
# Without VT-x in the host the VM uses software emulation, which is slow.
set -euo pipefail
cd "$(dirname "$0")"; . ./lab.env

if [ -e /dev/kvm ]; then KVM=1 CPU=host; else KVM=0 CPU=qemu64; fi
echo "Hardware virtualization: $KVM"

if ! qm status $VM_TEST >/dev/null 2>&1; then
  qm create $VM_TEST --name vm01 --ostype l26 --memory 512 --cores 1 --kvm $KVM --cpu $CPU \
    --scsihw virtio-scsi-single --net0 "virtio,bridge=$BRIDGE_LAN,tag=$VLAN_SRV" \
    --scsi0 "$GUEST_STORAGE:0,import-from=local:import/debian-13-genericcloud-amd64.qcow2,discard=on" \
    --ide2 "$GUEST_STORAGE:cloudinit" --boot order=scsi0 --serial0 socket --vga serial0 \
    --ciuser labadmin --sshkeys /root/.ssh/authorized_keys --ciupgrade 0 --onboot 1 \
    --ipconfig0 "ip=$IP_VM/24,gw=$GW_SRV" --nameserver "$DNS"
fi
qm status $VM_TEST | grep -q running || qm start $VM_TEST
qm config $VM_TEST
