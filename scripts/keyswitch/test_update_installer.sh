#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/project_paths.sh"
APP="$KEYSWITCH_APP_DIR/dist/KeySwitch.app"
UPDATER="$KEYSWITCH_APP_DIR/.build/release/keyswitch-updater"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"
TEST_ROOT="$(mktemp -d /private/tmp/keyswitch-update-test.XXXXXX)"
trap 'rm -rf "$TEST_ROOT"' EXIT

test -x "$UPDATER"
mkdir -p "$TEST_ROOT/success/target" "$TEST_ROOT/success/pending"
ditto --norsrc "$APP" "$TEST_ROOT/success/target/KeySwitch.app"
ditto --norsrc "$APP" "$TEST_ROOT/success/pending/KeySwitch.app"
"$UPDATER" \
  --candidate "$TEST_ROOT/success/pending/KeySwitch.app" \
  --target "$TEST_ROOT/success/target/KeySwitch.app" \
  --version "$VERSION" \
  --ready-file "$TEST_ROOT/success/ready" \
  --wait-pid 999999 \
  --no-relaunch
codesign --verify --deep --strict "$TEST_ROOT/success/target/KeySwitch.app"

mkdir -p "$TEST_ROOT/handshake/target" "$TEST_ROOT/handshake/pending"
ditto --norsrc "$APP" "$TEST_ROOT/handshake/target/KeySwitch.app"
ditto --norsrc "$APP" "$TEST_ROOT/handshake/pending/KeySwitch.app"
sleep 20 &
WAIT_PID=$!
"$UPDATER" \
  --candidate "$TEST_ROOT/handshake/pending/KeySwitch.app" \
  --target "$TEST_ROOT/handshake/target/KeySwitch.app" \
  --version "$VERSION" \
  --ready-file "$TEST_ROOT/handshake/ready" \
  --wait-pid "$WAIT_PID" \
  --no-relaunch &
UPDATER_PID=$!
for _ in {1..100}; do
  [[ -f "$TEST_ROOT/handshake/ready" ]] && break
  sleep 0.05
done
test -f "$TEST_ROOT/handshake/ready"
kill "$WAIT_PID"
wait "$WAIT_PID" 2>/dev/null || true
wait "$UPDATER_PID"
codesign --verify --deep --strict "$TEST_ROOT/handshake/target/KeySwitch.app"

sleep 20 &
RELAUNCH_WAIT_PID=$!
"$UPDATER" \
  --relaunch-target "$TEST_ROOT/handshake/target/KeySwitch.app" \
  --wait-pid "$RELAUNCH_WAIT_PID" \
  --no-relaunch &
RELAUNCH_HELPER_PID=$!
sleep 0.2
kill -0 "$RELAUNCH_HELPER_PID"
kill "$RELAUNCH_WAIT_PID"
wait "$RELAUNCH_WAIT_PID" 2>/dev/null || true
wait "$RELAUNCH_HELPER_PID"

mkdir -p "$TEST_ROOT/reject/target" "$TEST_ROOT/reject/pending"
ditto --norsrc "$APP" "$TEST_ROOT/reject/target/KeySwitch.app"
ditto --norsrc "$APP" "$TEST_ROOT/reject/pending/KeySwitch.app"
printf 'tamper' >> "$TEST_ROOT/reject/pending/KeySwitch.app/Contents/MacOS/KeySwitch"
BEFORE="$(shasum -a 256 "$TEST_ROOT/reject/target/KeySwitch.app/Contents/MacOS/KeySwitch" | awk '{print $1}')"
if "$UPDATER" \
  --candidate "$TEST_ROOT/reject/pending/KeySwitch.app" \
  --target "$TEST_ROOT/reject/target/KeySwitch.app" \
  --version "$VERSION" \
  --ready-file "$TEST_ROOT/reject/ready" \
  --wait-pid 999999 \
  --no-relaunch >/dev/null 2>&1; then
  echo 'Tampered update was accepted.' >&2
  exit 1
fi
AFTER="$(shasum -a 256 "$TEST_ROOT/reject/target/KeySwitch.app/Contents/MacOS/KeySwitch" | awk '{print $1}')"
test "$BEFORE" = "$AFTER"
codesign --verify --deep --strict "$TEST_ROOT/reject/target/KeySwitch.app"

printf 'valid_update=installed\n'
printf 'readiness_handshake=passed\n'
printf 'deferred_relaunch=passed\n'
printf 'tampered_update=rejected\n'
printf 'rollback_target=unchanged\n'
