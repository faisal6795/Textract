#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="Textract"
DIST_DIR="$PROJECT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"

echo "🔨 Building $APP_NAME..."
cd "$PROJECT_DIR"
swift build -c release 2>&1

BINARY_PATH="$PROJECT_DIR/.build/release/$APP_NAME"

if [ ! -f "$BINARY_PATH" ]; then
    echo "❌ Build failed — binary not found at $BINARY_PATH"
    exit 1
fi

echo "📦 Assembling app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BINARY_PATH"                             "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$PROJECT_DIR/Resources/Info.plist"        "$APP_BUNDLE/Contents/Info.plist"

if [ -f "$PROJECT_DIR/Resources/AppIcon.icns" ]; then
    cp "$PROJECT_DIR/Resources/AppIcon.icns"  "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi

# Detect Signing Identity (Developer ID Application, Apple Development, or Ad-Hoc)
SIGN_IDENTITY="${DEVELOPER_ID:-${CODE_SIGN_IDENTITY:-}}"

if [ -z "$SIGN_IDENTITY" ]; then
    # Auto-detect if a Developer ID or Apple Development cert is in the user's keychain
    DETECTED_ID=$(security find-identity -v -p codesigning 2>/dev/null | grep -E "Developer ID Application|Apple Development" | head -n 1 | sed -E 's/.*"([^"]+)".*/\1/' || true)
    if [ -n "$DETECTED_ID" ]; then
        SIGN_IDENTITY="$DETECTED_ID"
    fi
fi

if [ -n "$SIGN_IDENTITY" ]; then
    echo "✍️  Signing app bundle with Developer ID / Certificate: \"$SIGN_IDENTITY\"..."
    codesign --force --deep --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP_BUNDLE"
else
    echo "✍️  Signing app bundle (ad-hoc)..."
    codesign --force --deep --sign - "$APP_BUNDLE"
    echo ""
    echo "ℹ️  Developer ID Signing Tip:"
    echo "   To sign with your Developer ID certificate (which permanently eliminates"
    echo "   the Screen Recording re-prompt across rebuilds), specify your identity:"
    echo "   export DEVELOPER_ID=\"Developer ID Application: Your Name (TEAM_ID)\""
    echo "   ./scripts/build_app.sh"
fi

echo ""
echo "✅ Verifying signature..."
codesign --verify --verbose "$APP_BUNDLE"

APP_SIZE=$(du -sh "$APP_BUNDLE" | cut -f1)
echo ""
echo "🎉 $APP_NAME.app built successfully!"
echo "   Path: $APP_BUNDLE"
echo "   Size: $APP_SIZE"
echo ""
echo "▶️  Launch with:"
echo "   open \"$APP_BUNDLE\""
