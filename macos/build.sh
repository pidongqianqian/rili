#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
APP_BUNDLE="$SCRIPT_DIR/日历.app"

echo "Compiling for Apple Silicon..."
swiftc -O \
  -sdk "$(xcrun --show-sdk-path)" \
  -target arm64-apple-macos12 \
  -framework Cocoa \
  -framework WebKit \
  -framework EventKit \
  "$SCRIPT_DIR/main.swift" \
  -o "$SCRIPT_DIR/Rili"

echo "Creating app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$SCRIPT_DIR/Rili" "$APP_BUNDLE/Contents/MacOS/"
cp "$SCRIPT_DIR/Info.plist" "$APP_BUNDLE/Contents/"
cp "$PROJECT_DIR/index.html" "$APP_BUNDLE/Contents/Resources/"
cp "$SCRIPT_DIR/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/"

rm "$SCRIPT_DIR/Rili"

echo "Codesigning (ad-hoc)..."
codesign --force --deep --sign - --identifier com.rili.calendar "$APP_BUNDLE" 2>&1 | sed 's/^/  /'
codesign --verify --deep --strict "$APP_BUNDLE" && echo "  signature OK"

echo "Done: $APP_BUNDLE"
echo ""
echo "Install to Applications:"
echo "  cp -r \"$APP_BUNDLE\" /Applications/"
echo ""
echo "Or run directly:"
echo "  open \"$APP_BUNDLE\""
