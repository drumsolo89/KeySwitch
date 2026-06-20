#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/project_paths.sh"
ROOT="$KEYSWITCH_REPO_ROOT"
APP_DIR="$KEYSWITCH_APP_DIR"
BUNDLE="$APP_DIR/dist/KeySwitch.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_DIR/packaging/Info.plist")"
DMG="$APP_DIR/dist/KeySwitch-$VERSION.dmg"
CHECKSUM="$DMG.sha256"
STAGING="$(mktemp -d /private/tmp/keyswitch-dmg.XXXXXX)"
trap 'rm -rf "$STAGING"' EXIT

if [[ "${KEYSWITCH_SKIP_BUILD:-0}" != "1" ]]; then
  "$KEYSWITCH_SCRIPT_DIR/build_release_app.sh"
fi
"$KEYSWITCH_SCRIPT_DIR/verify_dev_app.sh"

ditto --norsrc "$BUNDLE" "$STAGING/KeySwitch.app"
ln -s /Applications "$STAGING/Applications"
rm -f "$DMG" "$CHECKSUM"
hdiutil create \
  -volname "KeySwitch" \
  -srcfolder "$STAGING" \
  -format UDZO \
  -imagekey zlib-level=9 \
  -ov \
  "$DMG" >/dev/null

if [[ -n "${KEYSWITCH_CODESIGN_IDENTITY:-}" ]]; then
  codesign --force --timestamp --sign "$KEYSWITCH_CODESIGN_IDENTITY" "$DMG"
fi

if [[ -n "${KEYSWITCH_NOTARY_PROFILE:-}" ]]; then
  if [[ -z "${KEYSWITCH_CODESIGN_IDENTITY:-}" ]]; then
    echo "KEYSWITCH_NOTARY_PROFILE requires KEYSWITCH_CODESIGN_IDENTITY." >&2
    exit 1
  fi
  xcrun notarytool submit "$DMG" \
    --keychain-profile "$KEYSWITCH_NOTARY_PROFILE" \
    --wait
  xcrun stapler staple "$DMG"
  xcrun stapler validate "$DMG"
fi

hdiutil verify "$DMG" >/dev/null
shasum -a 256 "$DMG" > "$CHECKSUM"
printf '%s\n' "$DMG"
printf '%s\n' "$CHECKSUM"
