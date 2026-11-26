#!/bin/bash
# Builds dist/ZikrBreak.app from the Swift package and ad-hoc signs it.
#
#   ./Scripts/build_app.sh              # native (Apple Silicon) build
#   UNIVERSAL=1 ./Scripts/build_app.sh  # arm64 + x86_64 universal build
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

APP_NAME="ZikrBreak"
VERSION="1.0.0"
DIST="$ROOT/dist"
APP="$DIST/$APP_NAME.app"
ICON="$ROOT/Support/AppIcon.icns"
UNIVERSAL="${UNIVERSAL:-0}"

echo "▸ Building release binary…"
swift build -c release

if [[ "$UNIVERSAL" == "1" ]]; then
  echo "▸ Building Intel slice…"
  swift build -c release --scratch-path .build-x86 \
    -Xswiftc -target -Xswiftc x86_64-apple-macosx13.0
fi

echo "▸ Assembling app bundle…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

if [[ "$UNIVERSAL" == "1" ]]; then
  lipo -create \
    ".build/release/$APP_NAME" \
    ".build-x86/release/$APP_NAME" \
    -output "$APP/Contents/MacOS/$APP_NAME"
else
  cp ".build/release/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
fi

cp "$ROOT/Support/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
cp "$ROOT/Sources/ZikrBreak/Resources/"*.json "$APP/Contents/Resources/"

if [[ ! -f "$ICON" ]]; then
  echo "▸ Generating app icon…"
  "$ROOT/Scripts/make_icon.sh"
fi
if [[ -f "$ICON" ]]; then
  cp "$ICON" "$APP/Contents/Resources/AppIcon.icns"
fi

echo "▸ Signing (ad-hoc)…"
codesign --force --deep --sign - "$APP" >/dev/null

if [[ "$UNIVERSAL" == "1" ]]; then
  ZIP="$DIST/$APP_NAME-$VERSION-universal.zip"
else
  ZIP="$DIST/$APP_NAME-$VERSION-$(uname -m).zip"
fi

echo "▸ Packaging zip…"
rm -f "$ZIP"
ditto -c -k --norsrc --keepParent "$APP" "$ZIP" >/dev/null

echo "✅ $APP"
echo "   $ZIP"
