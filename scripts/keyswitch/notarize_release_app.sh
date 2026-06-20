#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/project_paths.sh"
APP="$KEYSWITCH_APP_DIR/dist/KeySwitch.app"
PROFILE="${KEYSWITCH_NOTARY_PROFILE:-}"

if [[ -z "$PROFILE" ]]; then
  echo 'KEYSWITCH_NOTARY_PROFILE is required.' >&2
  exit 1
fi
if [[ "${KEYSWITCH_SKIP_BUILD:-0}" != "1" ]]; then
  "$KEYSWITCH_SCRIPT_DIR/build_release_app.sh"
fi

SUBMISSION="$(mktemp /private/tmp/keyswitch-notary.XXXXXX).zip"
trap 'rm -f "$SUBMISSION"' EXIT
ditto -c -k --sequesterRsrc --keepParent "$APP" "$SUBMISSION"
xcrun notarytool submit "$SUBMISSION" --keychain-profile "$PROFILE" --wait
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
codesign --verify --deep --strict "$APP"
