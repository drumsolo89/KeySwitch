#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/project_paths.sh"
ROOT="$KEYSWITCH_REPO_ROOT"
SOURCE_APP="$KEYSWITCH_APP_DIR/dist/KeySwitch.app"
TARGET_APP="/Applications/KeySwitch.app"
BACKUP_ROOT="$ROOT/backups/keyswitch/installations"
TIMESTAMP="$(date +%Y-%m-%d_%H%M%S)"

process_count() {
  local matches
  matches="$(pgrep -f "$1" 2>/dev/null || true)"
  if [[ -z "$matches" ]]; then
    printf '0\n'
  else
    wc -l <<<"$matches" | tr -d ' '
  fi
}

"$KEYSWITCH_SCRIPT_DIR/build_release_app.sh"
"$KEYSWITCH_SCRIPT_DIR/verify_dev_app.sh"

if [[ -d "$TARGET_APP" ]]; then
  mkdir -p "$BACKUP_ROOT"
  ditto "$TARGET_APP" "$BACKUP_ROOT/KeySwitch-$TIMESTAMP.app"
fi

osascript -e 'tell application id "pro.jarvise.keyswitch" to quit' >/dev/null 2>&1 || true
PROCESS_PATTERNS=(
  '/dist/KeySwitch.app/Contents/MacOS/KeySwitch'
  '/Applications/KeySwitch.app/Contents/MacOS/KeySwitch'
)
for pattern in "${PROCESS_PATTERNS[@]}"; do
  pkill -TERM -f "$pattern" >/dev/null 2>&1 || true
done
for _ in {1..20}; do
  if ! pgrep -f '/KeySwitch.app/Contents/MacOS/KeySwitch' >/dev/null 2>&1; then
    break
  fi
  sleep 0.1
done
for pattern in "${PROCESS_PATTERNS[@]}"; do
  pkill -KILL -f "$pattern" >/dev/null 2>&1 || true
done
if pgrep -f '/KeySwitch.app/Contents/MacOS/KeySwitch' >/dev/null 2>&1; then
  echo 'Unable to stop existing KeySwitch processes.' >&2
  exit 1
fi

rm -rf "$TARGET_APP"
ditto --norsrc "$SOURCE_APP" "$TARGET_APP"
xattr -cr "$TARGET_APP" 2>/dev/null || true
codesign --verify --deep --strict "$TARGET_APP"

"$KEYSWITCH_SCRIPT_DIR/uninstall_dev_launch_agent.sh" >/dev/null 2>&1 || true
if ! pgrep -f "$TARGET_APP/Contents/MacOS/KeySwitch" >/dev/null 2>&1; then
  open "$TARGET_APP"
fi
sleep 4

test "$(process_count '/Applications/KeySwitch.app/Contents/MacOS/KeySwitch')" -eq 1
if ! "$TARGET_APP/Contents/MacOS/KeySwitch" --launch-at-login-status >/dev/null 2>&1; then
  "$TARGET_APP/Contents/MacOS/KeySwitch" --enable-launch-at-login >/dev/null 2>&1 || true
fi
if ! "$TARGET_APP/Contents/MacOS/KeySwitch" --launch-at-login-status >/dev/null 2>&1; then
  echo 'KeySwitch installed and running, but Launch at Login needs macOS approval.' >&2
  open 'x-apple.systempreferences:com.apple.LoginItems-Settings.extension' >/dev/null 2>&1 || true
  printf 'launch_at_login=pending_approval\n'
else
  printf 'launch_at_login=enabled\n'
fi
printf 'installed %s\n' "$TARGET_APP"
