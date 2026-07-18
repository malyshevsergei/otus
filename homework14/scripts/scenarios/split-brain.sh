#!/usr/bin/env bash
# Scenario 3.1 — Simulate and resolve a Ceph split-brain.
#
# A split-brain occurs when the monitor quorum is broken: each partition
# of monitors believes the other is dead. With 3 mons (quorum = 2), losing
# network between one mon and the other two causes 1 isolated mon to stop
# serving — the cluster remains available (2 of 3 mons hold quorum).
#
# To truly lose quorum (and simulate split-brain), we block communication
# so that no group of mons can form a 2-of-3 majority.
#
# This script uses iptables on the Ceph nodes to partition the network.
# Run from a host that can SSH into all Ceph nodes.
#
# Usage:
#   MON1=192.168.1.121 MON2=192.168.1.122 MON3=192.168.1.123 \
#     bash scripts/scenarios/split-brain.sh [simulate|resolve|status]

set -euo pipefail

MON1="${MON1:-192.168.1.121}"
MON2="${MON2:-192.168.1.122}"
MON3="${MON3:-192.168.1.123}"
SSH_USER="${SSH_USER:-ubuntu}"
ACTION="${1:-status}"

ssh_mon() { ssh -o StrictHostKeyChecking=no "${SSH_USER}@$1" "sudo bash -s"; }

case "$ACTION" in

simulate)
  echo "=== [$(date)] Simulating split-brain ==="
  echo "Partitioning: {ceph-1} vs {ceph-2, ceph-3}"
  echo ""

  # Block ceph-1 from seeing ceph-2 and ceph-3 (Ceph mon port 6789 + msgr2 3300)
  ssh_mon "$MON1" <<EOF
iptables -I INPUT  -s $MON2 -p tcp -m multiport --dports 6789,3300 -j DROP
iptables -I INPUT  -s $MON3 -p tcp -m multiport --dports 6789,3300 -j DROP
iptables -I OUTPUT -d $MON2 -p tcp -m multiport --dports 6789,3300 -j DROP
iptables -I OUTPUT -d $MON3 -p tcp -m multiport --dports 6789,3300 -j DROP
echo "ceph-1 isolated from ceph-2 and ceph-3"
EOF

  echo ""
  echo "==> Observing cluster behaviour (wait ~30s for election timeout)..."
  sleep 35

  echo ""
  echo "==> Cluster status from ceph-2 (holds quorum):"
  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${MON2}" "sudo ceph status"

  echo ""
  echo "==> Mon dump — look for which mon is out-of-quorum:"
  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${MON2}" "sudo ceph mon dump"

  echo ""
  echo "NOTE: With 2 of 3 mons reachable, quorum is maintained."
  echo "      I/O continues normally. ceph-1's mon is isolated."
  echo "      Run '$0 resolve' to restore connectivity."
  ;;

resolve)
  echo "=== [$(date)] Resolving split-brain — restoring network ==="

  ssh_mon "$MON1" <<EOF
iptables -D INPUT  -s $MON2 -p tcp -m multiport --dports 6789,3300 -j DROP 2>/dev/null || true
iptables -D INPUT  -s $MON3 -p tcp -m multiport --dports 6789,3300 -j DROP 2>/dev/null || true
iptables -D OUTPUT -d $MON2 -p tcp -m multiport --dports 6789,3300 -j DROP 2>/dev/null || true
iptables -D OUTPUT -d $MON3 -p tcp -m multiport --dports 6789,3300 -j DROP 2>/dev/null || true
echo "iptables rules removed on ceph-1"
EOF

  echo ""
  echo "==> Waiting for ceph-1 mon to rejoin quorum (up to 60s)..."
  sleep 15

  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${MON1}" \
    "sudo ceph mon stat && echo '' && sudo ceph health detail"
  ;;

status)
  echo "==> Current cluster status:"
  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${MON1}" "sudo ceph status"
  echo ""
  echo "==> Monitor quorum status:"
  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${MON1}" "sudo ceph quorum_status --format json-pretty"
  ;;

*)
  echo "Usage: $0 [simulate|resolve|status]"
  exit 1
  ;;

esac
