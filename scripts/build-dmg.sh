#!/bin/bash
set -euo pipefail

# =====================================================================
# KeyGlow DMG Build Script
# =====================================================================
# 1. Build the release binary
# 2. Create the .app bundle
# 3. Create the .dmg installer (with Applications shortcut)
# =====================================================================

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_DIR"

APP_NAME="KeyGlow"
DMG_NAME="KeyGlow.dmg"
DIST_DIR="$PROJECT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
RELEASE_BIN=".build/$APP_NAME-universal"
VOLUME_NAME="KeyGlow"

echo "========================================="
echo " KeyGlow DMG Build Script"
echo "========================================="
echo "Project dir: $PROJECT_DIR"

# 1. Release build
echo ""
echo "[1/6] Building release..."
# Intel aur Apple silicon dono ke liye ek hi app
BUILD_PIDS=()
for ARCH in x86_64 arm64; do
    swift build -c release --triple "$ARCH-apple-macosx14.0" --scratch-path ".build/$ARCH" &
    BUILD_PIDS+=($!)
done
for PID in "${BUILD_PIDS[@]}"; do wait "$PID"; done
lipo -create ".build/x86_64/release/$APP_NAME" ".build/arm64/release/$APP_NAME" -output "$RELEASE_BIN"

if [ ! -f "$RELEASE_BIN" ]; then
    echo "ERROR: Release binary not found: $RELEASE_BIN"
    exit 1
fi
echo "Build successful: $RELEASE_BIN"

# 2. Create app bundle
echo ""
echo "[2/6] Creating .app bundle..."
rm -rf "$DIST_DIR"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$RELEASE_BIN" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
# Debug jaankari mein is computer ke folder ke naam hote hain, isliye hatao
strip -S "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp THIRD_PARTY_NOTICES.md "$APP_BUNDLE/Contents/Resources/"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# App icon
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ICON_SRC="$SCRIPT_DIR/KeyGlow.icns"
if [ -f "$ICON_SRC" ]; then
    cp "$ICON_SRC" "$APP_BUNDLE/Contents/Resources/KeyGlow.icns"
    echo "App icon copied: KeyGlow.icns"
else
    echo "WARNING: KeyGlow.icns not found at $ICON_SRC"
fi

# Info.plist
cat > "$APP_BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key>
	<string>$APP_NAME</string>
	<key>CFBundleIdentifier</key>
	<string>com.hardik.KeyGlow</string>
	<key>CFBundleName</key>
	<string>KeyGlow</string>
	<key>CFBundleDisplayName</key>
	<string>KeyGlow</string>
	<key>CFBundleVersion</key>
	<string>2.0</string>
	<key>CFBundleShortVersionString</key>
	<string>2.0</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>LSMinimumSystemVersion</key>
	<string>14.0</string>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>LSUIElement</key>
	<false/>
	<key>CFBundleIconFile</key>
	<string>KeyGlow.icns</string>
	<key>NSHumanReadableCopyright</key>
	<string>© Hardik — KeyGlow keyboard backlight controller</string>
</dict>
</plist>
PLIST

# Login item ke liye app par (ad-hoc) signature chahiye
codesign --force --sign - "$APP_BUNDLE"

echo "App bundle created: $APP_BUNDLE"

# 3. Staging folder with app + Applications shortcut
echo ""
echo "[3/6] Preparing DMG staging..."
STAGE_DIR="$DIST_DIR/stage"
rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"
cp -r "$APP_BUNDLE" "$STAGE_DIR/"

# Applications shortcut (symlink)
ln -s /Applications "$STAGE_DIR/Applications"

# 4. Create DMG
echo ""
echo "[4/6] Creating .dmg..."
DMG_PATH="$DIST_DIR/$DMG_NAME"
rm -f "$DMG_PATH"

hdiutil create -volname "$VOLUME_NAME" \
    -srcfolder "$STAGE_DIR" \
    -ov -format UDZO \
    -o "$DMG_PATH"

if [ ! -f "$DMG_PATH" ]; then
    echo "ERROR: DMG not created"
    exit 1
fi

echo "DMG created: $DMG_PATH"

# 5. Cleanup staging
echo ""
echo "[5/6] Cleaning up staging..."
rm -rf "$STAGE_DIR"

# 6. Validation
echo ""
echo "[6/6] Validating bundle..."
/usr/bin/codesign --verify --strict "$APP_BUNDLE"
echo "Signature OK (ad-hoc)."

echo ""
echo "========================================="
echo " Done!"
echo " App:   $APP_BUNDLE"
echo " DMG:   $DMG_PATH"
echo "========================================="
