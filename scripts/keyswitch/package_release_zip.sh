#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/project_paths.sh"
APP_DIR="$KEYSWITCH_APP_DIR"
BUNDLE="$APP_DIR/dist/KeySwitch.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_DIR/packaging/Info.plist")"
ARCHIVE="$APP_DIR/dist/KeySwitch-$VERSION.zip"
CHECKSUM="$ARCHIVE.sha256"

if [[ "${KEYSWITCH_SKIP_BUILD:-0}" != "1" ]]; then
  "$KEYSWITCH_SCRIPT_DIR/build_release_app.sh"
fi
"$KEYSWITCH_SCRIPT_DIR/verify_dev_app.sh"

rm -f "$ARCHIVE" "$CHECKSUM"
ditto -c -k --sequesterRsrc --keepParent "$BUNDLE" "$ARCHIVE"
shasum -a 256 "$ARCHIVE" > "$CHECKSUM"

VERIFY_ROOT="$(mktemp -d /private/tmp/keyswitch-zip-verify.XXXXXX)"
trap 'rm -rf "$VERIFY_ROOT"' EXIT
ditto -x -k "$ARCHIVE" "$VERIFY_ROOT"
codesign --verify --deep --strict "$VERIFY_ROOT/KeySwitch.app"
test -x "$VERIFY_ROOT/KeySwitch.app/Contents/Helpers/KeySwitchUpdater"

printf '%s\n' "$ARCHIVE"
printf '%s\n' "$CHECKSUM"
