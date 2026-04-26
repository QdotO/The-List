#!/usr/bin/env bash
# Stop and remove the thelist-agent LaunchAgent.
set -euo pipefail

PLIST_DEST="${HOME}/Library/LaunchAgents/com.quincy.thelist-agent.plist"

if launchctl print "gui/$(id -u)/com.quincy.thelist-agent" >/dev/null 2>&1; then
  echo "==> Unloading service"
  launchctl bootout "gui/$(id -u)" "$PLIST_DEST" || true
fi

if [[ -f "$PLIST_DEST" ]]; then
  echo "==> Removing $PLIST_DEST"
  rm -f "$PLIST_DEST"
fi

echo "Done."
