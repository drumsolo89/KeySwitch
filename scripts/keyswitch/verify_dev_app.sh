#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/project_paths.sh"
BUNDLE="$KEYSWITCH_APP_DIR/dist/KeySwitch.app"
VERIFY_ROOT="$(mktemp -d /private/tmp/keyswitch-verify.XXXXXX)"
VERIFY_BUNDLE="$VERIFY_ROOT/KeySwitch.app"
trap 'rm -rf "$VERIFY_ROOT"' EXIT

ditto --norsrc "$BUNDLE" "$VERIFY_BUNDLE"
xattr -cr "$VERIFY_BUNDLE" 2>/dev/null || true

EXECUTABLE="$VERIFY_BUNDLE/Contents/MacOS/KeySwitch"
UPDATER="$VERIFY_BUNDLE/Contents/Helpers/KeySwitchUpdater"
PLIST="$VERIFY_BUNDLE/Contents/Info.plist"

test -d "$VERIFY_BUNDLE"
test -x "$EXECUTABLE"
test -x "$UPDATER"
test -f "$PLIST"
test -s "$VERIFY_BUNDLE/Contents/Resources/AppIcon.icns"

/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST" >/dev/null
/usr/libexec/PlistBuddy -c 'Print :LSUIElement' "$PLIST" >/dev/null
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$PLIST")" = "AppIcon"

if command -v codesign >/dev/null 2>&1; then
  codesign --verify --deep --strict "$VERIFY_BUNDLE"
fi

printf 'verified %s\n' "$BUNDLE"
