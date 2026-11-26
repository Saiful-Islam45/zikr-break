#!/bin/bash
# Generates Support/AppIcon.icns from the drawn master image.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

BUILD_DIR="$ROOT/.build/iconwork"
ICONSET="$BUILD_DIR/AppIcon.iconset"
MASTER="$BUILD_DIR/icon_1024.png"

rm -rf "$BUILD_DIR"
mkdir -p "$ICONSET"

swift "$ROOT/Scripts/make_icon.swift" "$MASTER"

make_icon() {
  local size="$1" name="$2"
  sips -z "$size" "$size" "$MASTER" --out "$ICONSET/$name" >/dev/null
}

make_icon 16   icon_16x16.png
make_icon 32   icon_16x16@2x.png
make_icon 32   icon_32x32.png
make_icon 64   icon_32x32@2x.png
make_icon 128  icon_128x128.png
make_icon 256  icon_128x128@2x.png
make_icon 256  icon_256x256.png
make_icon 512  icon_256x256@2x.png
make_icon 512  icon_512x512.png
make_icon 1024 icon_512x512@2x.png

mkdir -p "$ROOT/Support"
iconutil -c icns "$ICONSET" -o "$ROOT/Support/AppIcon.icns"
rm -rf "$BUILD_DIR"
echo "✅ Support/AppIcon.icns"