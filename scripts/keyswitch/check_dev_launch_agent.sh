#!/usr/bin/env bash
set -euo pipefail

PLIST="$HOME/Library/LaunchAgents/pro.jarvise.keyswitch.dev.plist"

if [[ -f "$PLIST" ]]; then
  echo "plist=present"
else
  echo "plist=missing"
fi

launchctl print "gui/$(id -u)/pro.jarvise.keyswitch.dev" >/tmp/keyswitch-launch-agent-status.txt 2>&1 && {
  echo "launchctl=loaded"
  grep -E 'state =|program =|path =' /tmp/keyswitch-launch-agent-status.txt || true
  exit 0
}

echo "launchctl=not-loaded"
cat /tmp/keyswitch-launch-agent-status.txt
