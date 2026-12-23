#!/usr/bin/env bash
# NAT, published ports and the rules that keep guests away from the backup
# network, the management network and the Proxmox host itself.
# Runs whenever the guest network comes up. Safe to run again.
set -euo pipefail
WAN=${1:?uplink NIC}

iptables -t nat -N LAB-NAT 2>/dev/null || iptables -t nat -F LAB-NAT
iptables -t nat -N LAB-PUB 2>/dev/null || iptables -t nat -F LAB-PUB
iptables -N LAB-FWD 2>/dev/null || iptables -F LAB-FWD
iptables -N LAB-IN 2>/dev/null || iptables -F LAB-IN
iptables -t nat -C POSTROUTING -j LAB-NAT 2>/dev/null || iptables -t nat -A POSTROUTING -j LAB-NAT
iptables -t nat -C PREROUTING -j LAB-PUB 2>/dev/null || iptables -t nat -A PREROUTING -j LAB-PUB
iptables -C FORWARD -j LAB-FWD 2>/dev/null || iptables -I FORWARD -j LAB-FWD
iptables -C INPUT -j LAB-IN 2>/dev/null || iptables -I INPUT -j LAB-IN

# Outbound internet for guests
iptables -t nat -A LAB-NAT -s 10.10.10.0/24 -o "$WAN" -j MASQUERADE
iptables -t nat -A LAB-NAT -s 10.20.20.0/24 -o "$WAN" -j MASQUERADE

# Published services: host port -> guest
iptables -t nat -A LAB-PUB -i vmbr0 -p tcp --dport 8080 -j DNAT --to-destination 10.20.20.10:80
iptables -t nat -A LAB-PUB -i vmbr0 -p tcp --dport 8081 -j DNAT --to-destination 10.20.20.20:8080

# Servers must not reach the backup network, and no guest may open a
# connection to the management network.
iptables -A LAB-FWD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A LAB-FWD -i vmbr1.20 -o vmbr1.10 -j DROP
iptables -A LAB-FWD -i vmbr1.+ -o vmbr0 -j DROP

# Guests may ping their gateway, but not use the web panel or SSH of the host.
iptables -A LAB-IN -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A LAB-IN -i vmbr1.+ -p icmp -j ACCEPT
iptables -A LAB-IN -i vmbr1.+ -j DROP
