#!/usr/bin/env bash
set -euo pipefail

APP="/Applications/KeySwitch.app"
EXECUTABLE="$APP/Contents/MacOS/KeySwitch"
PLIST="$APP/Contents/Info.plist"

test -d "$APP"
test -x "$EXECUTABLE"
test -f "$PLIST"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST")" = "pro.jarvise.keyswitch"
codesign --verify --deep --strict "$APP"

PID="$(pgrep -f '/Applications/KeySwitch.app/Contents/MacOS/KeySwitch' | head -1)"
test -n "$PID"
LAUNCH_STATUS="$("$EXECUTABLE" --launch-at-login-status)"
grep -q '^granted$' <<<"$LAUNCH_STATUS"

printf 'installed_app=%s\n' "$APP"
printf 'pid=%s\n' "$PID"
printf 'version=%s\n' "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")"
printf 'launch_at_login=enabled\n'
