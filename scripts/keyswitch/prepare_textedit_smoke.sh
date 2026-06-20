#!/usr/bin/env bash
set -euo pipefail

SMOKE_FILE="${TMPDIR:-/tmp}/keyswitch-live-smoke.txt"
cat > "$SMOKE_FILE" <<'EOF'
KeySwitch live smoke

Input:

Expected:
руддщ -> hello

Notes:
- Place cursor after "Input:".
- Type руддщ.
- Press and release Ctrl.
EOF

open -a TextEdit "$SMOKE_FILE"
printf 'opened %s\n' "$SMOKE_FILE"
