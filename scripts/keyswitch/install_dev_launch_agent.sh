#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APP_PATH="$ROOT/apps/keyswitch/dist/KeySwitch.app"
PLIST_DIR="$HOME/Library/LaunchAgents"
PLIST="$PLIST_DIR/pro.jarvise.keyswitch.dev.plist"

if [[ ! -d "$APP_PATH" ]]; then
  echo "KeySwitch.app not found: $APP_PATH" >&2
  echo "Run scripts/keyswitch/build_dev_app.sh first." >&2
  exit 1
fi

mkdir -p "$PLIST_DIR"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>pro.jarvise.keyswitch.dev</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/bin/open</string>
    <string>-a</string>
    <string>$APP_PATH</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>StandardOutPath</key>
  <string>$ROOT/apps/keyswitch/dist/launch-agent.out.log</string>
  <key>StandardErrorPath</key>
  <string>$ROOT/apps/keyswitch/dist/launch-agent.err.log</string>
</dict>
</plist>
EOF

launchctl bootout "gui/$(id -u)" "$PLIST" >/dev/null 2>&1 || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
launchctl enable "gui/$(id -u)/pro.jarvise.keyswitch.dev"

printf 'installed %s\n' "$PLIST"
