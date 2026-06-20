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

"$KEYSWITCH_SCRIPT_DIR/setup_dev_signing_identity.sh"
test -s "$ICON"

cd "$APP_DIR"
swift build

rm -rf "$BUNDLE"
mkdir -p "$MACOS" "$RESOURCES" "$HELPERS"

cp "$APP_DIR/.build/debug/keyswitch" "$MACOS/KeySwitch"
cp "$APP_DIR/.build/debug/keyswitch-updater" "$HELPERS/KeySwitchUpdater"
cp "$APP_DIR/packaging/Info.plist" "$CONTENTS/Info.plist"
cp "$ICON" "$RESOURCES/AppIcon.icns"
chmod +x "$MACOS/KeySwitch"
chmod +x "$HELPERS/KeySwitchUpdater"

if command -v codesign >/dev/null 2>&1 && [[ -f "$KEYCHAIN" ]]; then
  security unlock-keychain -p '' "$KEYCHAIN"
  xattr -cr "$BUNDLE" 2>/dev/null || true
  xattr -d com.apple.FinderInfo "$BUNDLE" 2>/dev/null || true
  xattr -d 'com.apple.fileprovider.fpfs#P' "$BUNDLE" 2>/dev/null || true
  codesign \
    --force \
    --keychain "$KEYCHAIN" \
    --sign "$IDENTITY" \
    "$HELPERS/KeySwitchUpdater" >/dev/null
  codesign \
    --force \
    --keychain "$KEYCHAIN" \
    --sign "$IDENTITY" \
    --entitlements "$APP_DIR/packaging/KeySwitch.entitlements" \
    "$BUNDLE" >/dev/null
  xattr -cr "$BUNDLE" 2>/dev/null || true
  xattr -d com.apple.FinderInfo "$BUNDLE" 2>/dev/null || true
  xattr -d 'com.apple.fileprovider.fpfs#P' "$BUNDLE" 2>/dev/null || true
elif command -v codesign >/dev/null 2>&1; then
  xattr -cr "$BUNDLE" 2>/dev/null || true
  xattr -d com.apple.FinderInfo "$BUNDLE" 2>/dev/null || true
  xattr -d 'com.apple.fileprovider.fpfs#P' "$BUNDLE" 2>/dev/null || true
  codesign --force --sign - "$HELPERS/KeySwitchUpdater" >/dev/null
  codesign --force --sign - --entitlements "$APP_DIR/packaging/KeySwitch.entitlements" "$BUNDLE" >/dev/null
  xattr -cr "$BUNDLE" 2>/dev/null || true
  xattr -d com.apple.FinderInfo "$BUNDLE" 2>/dev/null || true
  xattr -d 'com.apple.fileprovider.fpfs#P' "$BUNDLE" 2>/dev/null || true
fi

printf '%s\n' "$BUNDLE"
