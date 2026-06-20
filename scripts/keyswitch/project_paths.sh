#!/usr/bin/env bash

KEYSWITCH_REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
if [[ -f "$KEYSWITCH_REPO_ROOT/apps/keyswitch/Package.swift" ]]; then
  KEYSWITCH_APP_DIR="$KEYSWITCH_REPO_ROOT/apps/keyswitch"
elif [[ -f "$KEYSWITCH_REPO_ROOT/Package.swift" ]]; then
  KEYSWITCH_APP_DIR="$KEYSWITCH_REPO_ROOT"
else
  echo "Cannot locate KeySwitch Package.swift." >&2
  return 1
fi

KEYSWITCH_SCRIPT_DIR="$KEYSWITCH_REPO_ROOT/scripts/keyswitch"
KEYSWITCH_BACKUP_ROOT="$KEYSWITCH_REPO_ROOT/backups/keyswitch"
