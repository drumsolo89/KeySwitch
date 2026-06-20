#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/project_paths.sh"
ROOT="$KEYSWITCH_REPO_ROOT"
APP="$KEYSWITCH_APP_DIR/dist/KeySwitch.app"
PLIST="$APP/Contents/Info.plist"
ICON="$APP/Contents/Resources/AppIcon.icns"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")"
DMG="${1:-$KEYSWITCH_APP_DIR/dist/KeySwitch-$VERSION.dmg}"
ZIP="$KEYSWITCH_APP_DIR/dist/KeySwitch-$VERSION.zip"

"$KEYSWITCH_SCRIPT_DIR/verify_dev_app.sh"
test -s "$ICON"
test -x "$APP/Contents/Helpers/KeySwitchUpdater"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$PLIST")" = "AppIcon"

if [[ -f "$DMG" ]]; then
  hdiutil verify "$DMG" >/dev/null
  test -s "$DMG.sha256"
  (cd "$(dirname "$DMG")" && shasum -a 256 -c "$(basename "$DMG").sha256")
fi

if [[ -f "$ZIP" ]]; then
  test -s "$ZIP.sha256"
  (cd "$(dirname "$ZIP")" && shasum -a 256 -c "$(basename "$ZIP").sha256")
fi

printf 'release_artifacts=verified\n'
