#!/usr/bin/env bash
set -euo pipefail

PLIST="$HOME/Library/LaunchAgents/pro.jarvise.keyswitch.dev.plist"

launchctl bootout "gui/$(id -u)" "$PLIST" >/dev/null 2>&1 || true
launchctl disable "gui/$(id -u)/pro.jarvise.keyswitch.dev" >/dev/null 2>&1 || true
rm -f "$PLIST"

printf 'uninstalled %s\n' "$PLIST"
