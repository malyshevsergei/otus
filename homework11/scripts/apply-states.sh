#!/usr/bin/env bash
# Sync files to /srv/ and apply Salt states.
# Run on the Salt master as root.
# Usage: bash apply-states.sh [--target '*'] [--state state_name]

set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="${TARGET:-'*'}"
STATE="${STATE:-}"

echo "==> Syncing Salt files to /srv/..."
rsync -av --delete "${REPO_DIR}/salt/"   /srv/salt/
rsync -av --delete "${REPO_DIR}/pillar/" /srv/pillar/

echo "==> Refreshing pillar data on all minions..."
salt "$TARGET" saltutil.refresh_pillar

echo "==> Syncing Salt modules..."
salt "$TARGET" saltutil.sync_all

if [[ -n "$STATE" ]]; then
  echo "==> Applying state '$STATE' to $TARGET..."
  salt "$TARGET" state.apply "$STATE" --state-verbose=False
else
  echo "==> Applying highstate to $TARGET..."
  salt "$TARGET" state.apply --state-verbose=False
fi

echo ""
echo "Done. Check for failures above (result: False)."
