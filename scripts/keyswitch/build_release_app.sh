#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/project_paths.sh"
ROOT="$KEYSWITCH_REPO_ROOT"
APP_DIR="$KEYSWITCH_APP_DIR"
DIST_DIR="$APP_DIR/dist"
BUNDLE="$DIST_DIR/KeySwitch.app"
CONTENTS="$BUNDLE/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"
HELPERS="$CONTENTS/Helpers"
SIGN_DIR="$HOME/Library/Application Support/KeySwitch/DevSigning"
KEYCHAIN="$SIGN_DIR/keyswitch-dev.keychain-db"
IDENTITY="KeySwitch Local Development"
ICON="$APP_DIR/packaging/AppIcon.icns"

if [[ -z "${KEYSWITCH_CODESIGN_IDENTITY:-}" && "${KEYSWITCH_ALLOW_ADHOC:-0}" != "1" ]]; then
  "$KEYSWITCH_SCRIPT_DIR/setup_dev_signing_identity.sh"
fi

test -s "$ICON"

cd "$APP_DIR"
swift build -c release --disable-sandbox -j 1

rm -rf "$BUNDLE"
mkdir -p "$MACOS" "$RESOURCES" "$HELPERS"

cp "$APP_DIR/.build/release/keyswitch" "$MACOS/KeySwitch"
cp "$APP_DIR/.build/release/keyswitch-updater" "$HELPERS/KeySwitchUpdater"
cp "$APP_DIR/packaging/Info.plist" "$CONTENTS/Info.plist"
cp "$ICON" "$RESOURCES/AppIcon.icns"
chmod +x "$MACOS/KeySwitch"
chmod +x "$HELPERS/KeySwitchUpdater"

clean_bundle_metadata() {
  find "$BUNDLE" -print0 | xargs -0 -n 1 xattr -c 2>/dev/null || true
  xattr -d com.apple.FinderInfo "$BUNDLE" 2>/dev/null || true
  xattr -d 'com.apple.fileprovider.fpfs#P' "$BUNDLE" 2>/dev/null || true
}

clean_bundle_metadata
if [[ -n "${KEYSWITCH_CODESIGN_IDENTITY:-}" ]]; then
  codesign \
    --force \
    --deep \
    --options runtime \
    --timestamp \
    --sign "$KEYSWITCH_CODESIGN_IDENTITY" \
    "$HELPERS/KeySwitchUpdater" >/dev/null
  clean_bundle_metadata
  codesign \
    --force \
    --deep \
    --options runtime \
    --timestamp \
    --sign "$KEYSWITCH_CODESIGN_IDENTITY" \
    --entitlements "$APP_DIR/packaging/KeySwitch.entitlements" \
    "$BUNDLE" >/dev/null
elif [[ "${KEYSWITCH_ALLOW_ADHOC:-0}" == "1" ]]; then
  codesign \
    --force \
    --deep \
    --options runtime \
    --sign - \
    "$HELPERS/KeySwitchUpdater" >/dev/null
  clean_bundle_metadata
  codesign \
    --force \
    --deep \
    --options runtime \
    --sign - \
    --entitlements "$APP_DIR/packaging/KeySwitch.entitlements" \
    "$BUNDLE" >/dev/null
else
  security unlock-keychain -p '' "$KEYCHAIN"
  codesign \
    --force \
    --deep \
    --options runtime \
    --keychain "$KEYCHAIN" \
    --sign "$IDENTITY" \
    "$HELPERS/KeySwitchUpdater" >/dev/null
  clean_bundle_metadata
  codesign \
    --force \
    --options runtime \
    --keychain "$KEYCHAIN" \
    --sign "$IDENTITY" \
    --entitlements "$APP_DIR/packaging/KeySwitch.entitlements" \
    "$BUNDLE" >/dev/null
fi
printf '%s\n' "$BUNDLE"
