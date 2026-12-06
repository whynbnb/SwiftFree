#!/bin/sh
# Build SwiftFree.app from the root Swift package.
set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="SwiftFree"
APP_PRODUCT="SwiftFreeApp"
BUILD_DIR="$ROOT/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
INFO_PLIST="$ROOT/Support/Info.plist"

cd "$ROOT"

echo "Building SwiftFree..."
swift build -c release --product "$APP_PRODUCT"

BIN_DIR="$(swift build -c release --show-bin-path)"

echo "Creating app bundle..."
mkdir -p "$BUILD_DIR"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BIN_DIR/$APP_PRODUCT" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$INFO_PLIST" "$APP_BUNDLE/Contents/Info.plist"

# Build an .icns from the Xcode app icon asset catalog for the SwiftPM bundle.
ICON_ASSET_DIR="$ROOT/Sources/SwiftFreeApp/Resources/Assets.xcassets/AppIcon.appiconset"
TMP_DIR=""
cleanup() {
    if [ -n "$TMP_DIR" ]; then
        rm -rf "$TMP_DIR"
    fi
}
trap cleanup EXIT

if [ -d "$ICON_ASSET_DIR" ]; then
    TMP_DIR="$(mktemp -d)"
    ICONSET_DIR="$TMP_DIR/AppIcon.iconset"
    mkdir -p "$ICONSET_DIR"
    cp "$ICON_ASSET_DIR"/icon_*.png "$ICONSET_DIR"/
    iconutil -c icns "$ICONSET_DIR" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
    echo "Icon bundled from Assets.xcassets."
fi

printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"

echo "Done: $APP_BUNDLE"
echo "Run: open $APP_BUNDLE"
