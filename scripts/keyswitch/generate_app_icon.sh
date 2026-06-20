#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/project_paths.sh"
SOURCE="${1:-$KEYSWITCH_APP_DIR/Assets/AppIcon-1024.png}"
OUTPUT="${2:-$KEYSWITCH_APP_DIR/packaging/AppIcon.icns}"
ICONSET="$(mktemp -d /private/tmp/keyswitch-iconset.XXXXXX)/AppIcon.iconset"
trap 'rm -rf "$(dirname "$ICONSET")"' EXIT

test -f "$SOURCE"
WIDTH="$(sips -g pixelWidth "$SOURCE" | awk '/pixelWidth/ {print $2}')"
HEIGHT="$(sips -g pixelHeight "$SOURCE" | awk '/pixelHeight/ {print $2}')"
if [[ "$WIDTH" -lt 1024 || "$HEIGHT" -lt 1024 || "$WIDTH" != "$HEIGHT" ]]; then
  echo "App icon source must be a square image of at least 1024x1024 pixels." >&2
  exit 1
fi

mkdir -p "$ICONSET"
for spec in \
  '16 icon_16x16.png' \
  '32 icon_16x16@2x.png' \
  '32 icon_32x32.png' \
  '64 icon_32x32@2x.png' \
  '128 icon_128x128.png' \
  '256 icon_128x128@2x.png' \
  '256 icon_256x256.png' \
  '512 icon_256x256@2x.png' \
  '512 icon_512x512.png' \
  '1024 icon_512x512@2x.png'; do
  read -r size filename <<<"$spec"
  sips -z "$size" "$size" "$SOURCE" --out "$ICONSET/$filename" >/dev/null
done

mkdir -p "$(dirname "$OUTPUT")"
if ! iconutil -c icns "$ICONSET" -o "$OUTPUT"; then
  PYTHON="${KEYSWITCH_PYTHON:-python3}"
  if ! "$PYTHON" -c 'import PIL' >/dev/null 2>&1; then
    echo "iconutil failed. Set KEYSWITCH_PYTHON to Python with Pillow installed." >&2
    exit 1
  fi
  "$PYTHON" - "$SOURCE" "$OUTPUT" <<'PY'
from pathlib import Path
import sys

from PIL import Image

source = Path(sys.argv[1])
output = Path(sys.argv[2])
image = Image.open(source).convert("RGBA")
image = image.resize((1024, 1024), Image.Resampling.LANCZOS)
image.save(output, format="ICNS")
PY
fi
printf '%s\n' "$OUTPUT"
