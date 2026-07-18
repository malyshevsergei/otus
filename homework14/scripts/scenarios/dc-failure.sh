#!/usr/bin/env bash
# Scenario 3.3 — Simulate datacenter / rack failure.
#
# We shut down one entire Ceph node (mon + osd). With 3 nodes:
#   - 2 of 3 mons still form quorum → cluster stays up
#   - OSDs on the failed node go down, PGs marked degraded
#   - With replica=3, PGs are degraded (2/3 copies) but still ACTIVE
#     → client I/O continues (min_size=2 allows this)
#
# Usage:
#   FAILED_HOST=192.168.1.123 bash scripts/scenarios/dc-failure.sh [fail|recover|status]

set -euo pipefail

FAILED_HOST="${FAILED_HOST:-192.168.1.123}"
MONITOR_HOST="${MONITOR_HOST:-192.168.1.121}"
SSH_USER="${SSH_USER:-ubuntu}"
ACTION="${1:-status}"

case "$ACTION" in

fail)
  echo "=== [$(date)] Simulating DC/rack failure — shutting down $FAILED_HOST ==="

  # Save current status before failure
  echo "==> Pre-failure cluster health:"
  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${MONITOR_HOST}" "sudo ceph status"

  echo ""
  echo "==> Powering off $FAILED_HOST..."
  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${FAILED_HOST}" "sudo poweroff" || true
  sleep 5

  echo ""
  echo "==> Cluster status immediately after shutdown:"
  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${MONITOR_HOST}" "sudo ceph status"

  echo ""
  echo "==> Waiting 60s for OSDs to be marked down..."
  sleep 60
  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${MONITOR_HOST}" "sudo ceph status"

  echo ""
  echo "Key observations:"
  echo "  • Monitor quorum: 2/3 (HEALTHY — quorum maintained)"
  echo "  • OSDs on failed node: down"
  echo "  • PGs: active+degraded (data accessible, 2 of 3 replicas)"
  echo "  • Client I/O: continues (min_size=2 allows degraded writes)"
  echo ""
  echo "Run '$0 recover' after restarting $FAILED_HOST."
  ;;

recover)
  echo "=== [$(date)] Recovering after DC failure ==="

  echo "==> Waiting for $FAILED_HOST to come back online..."
  until ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "${SSH_USER}@${FAILED_HOST}" true 2>/dev/null; do
    echo "  still waiting..."
    sleep 10
  done
  echo "  $FAILED_HOST is reachable."

  echo ""
  echo "==> Starting Ceph services on $FAILED_HOST..."
  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${FAILED_HOST}" \
    "sudo systemctl start ceph.target"

  echo ""
  echo "==> Waiting for OSDs to rejoin and recovery to complete..."
  for i in $(seq 1 12); do
    HEALTH=$(ssh -o StrictHostKeyChecking=no "${SSH_USER}@${MONITOR_HOST}" "sudo ceph health 2>/dev/null")
    echo "  [$(date +%H:%M:%S)] $HEALTH"
    [[ "$HEALTH" == "HEALTH_OK" ]] && break
    sleep 30
  done

  echo ""
  echo "==> Final status:"
  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${MONITOR_HOST}" "sudo ceph status"
  ;;

status)
  ssh -o StrictHostKeyChecking=no "${SSH_USER}@${MONITOR_HOST}" \
    "sudo ceph status && echo '' && sudo ceph osd tree"
  ;;

esac
