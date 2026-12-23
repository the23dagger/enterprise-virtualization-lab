#!/usr/bin/env bash
# Stage 1: management bridge, NAT uplink and a VLAN-aware bridge for guests.
# Usage: 01-network.sh <management-nic> <uplink-nic>
set -euo pipefail
cd "$(dirname "$0")"; . ./lab.env

MGMT_NIC=${1:?management NIC, see: ip -br link}
WAN_NIC=${2:?uplink NIC, see: ip -br link}
MGMT_IP=$(ip -4 -br addr show vmbr0 | awk '{print $3}')
[ -n "$MGMT_IP" ] || { echo "vmbr0 has no address"; exit 1; }

cp -n /etc/network/interfaces /etc/network/interfaces.before-lab
sed -e "s|@MGMT_NIC@|$MGMT_NIC|g" -e "s|@WAN_NIC@|$WAN_NIC|g" -e "s|@MGMT_IP@|$MGMT_IP|g" \
  ../../configurations/network/interfaces.template > /etc/network/interfaces.new
install -m 755 ../../configurations/network/lab-firewall.sh /usr/local/sbin/lab-firewall
echo 'net.ipv4.ip_forward = 1' > /etc/sysctl.d/90-lab-forward.conf
sysctl -q -p /etc/sysctl.d/90-lab-forward.conf

mv /etc/network/interfaces.new /etc/network/interfaces
ifreload -a
ip -br addr; bridge vlan show
