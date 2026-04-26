#!/usr/bin/env bash
# Install the wol-relay LaunchAgent so it auto-starts at login.
#
# Run from the mac-wol-relay/ directory:
#   ./launchd/install.sh
#
# Re-running is safe; it will unload+reload the service.

set -euo pipefail

cd "$(dirname "$0")/.."
AGENT_DIR="$(pwd)"

if [[ ! -f .env ]]; then
  echo "error: .env not found in $AGENT_DIR. Run 'npm run init-token' first." >&2
  exit 1
fi

echo "==> Building TypeScript..."
npm run --silent build

NODE_BIN="$(command -v node)"
if [[ -z "${NODE_BIN}" ]]; then
  echo "error: node not found in PATH" >&2
  exit 1
fi

SERVER_JS="${AGENT_DIR}/dist/server.js"
LOG_DIR="${HOME}/Library/Logs"
PLIST_SRC="${AGENT_DIR}/launchd/com.quincy.wol-relay.plist"
PLIST_DEST="${HOME}/Library/LaunchAgents/com.quincy.wol-relay.plist"

mkdir -p "$(dirname "$PLIST_DEST")" "$LOG_DIR"

echo "==> Writing $PLIST_DEST"
sed \
  -e "s|__NODE_BIN__|${NODE_BIN}|g" \
  -e "s|__SERVER_JS__|${SERVER_JS}|g" \
  -e "s|__WORKING_DIR__|${AGENT_DIR}|g" \
  -e "s|__LOG_DIR__|${LOG_DIR}|g" \
  "$PLIST_SRC" > "$PLIST_DEST"

if launchctl print "gui/$(id -u)/com.quincy.wol-relay" >/dev/null 2>&1; then
  echo "==> Unloading existing service"
  launchctl bootout "gui/$(id -u)" "$PLIST_DEST" || true
fi

echo "==> Bootstrapping service"
launchctl bootstrap "gui/$(id -u)" "$PLIST_DEST"
launchctl enable "gui/$(id -u)/com.quincy.wol-relay"
launchctl kickstart -k "gui/$(id -u)/com.quincy.wol-relay"

sleep 1
echo
echo "==> Status:"
launchctl print "gui/$(id -u)/com.quincy.wol-relay" | grep -E '^\s*(state|pid|path)\s' || true
echo
echo "Logs: $LOG_DIR/wol-relay.log"
echo "      $LOG_DIR/wol-relay.err.log"
echo
echo "Health check (give it ~2s to start):"
PORT="$(grep -E '^WOL_RELAY_PORT=' .env | cut -d= -f2 | tr -d ' \r')"
PORT="${PORT:-8788}"
echo "  curl -s http://127.0.0.1:${PORT}/healthz"
