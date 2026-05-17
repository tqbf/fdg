#!/bin/sh
# Wrap the SwiftPM ForceGraphLab executable in a real .app bundle.
#
# SwiftPM can't emit a .app, but computer-use / LaunchServices need a bundle
# (with an Info.plist + bundle id) to grant and screenshot the window. Used by
# every Phase Gate's visual test. Output: ./ForceGraphLab.app
#
# Usage:  scripts/make-app.sh [debug|release]   (default: release)
set -eu

CONFIG="${1:-release}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

swift build -c "$CONFIG" >/dev/null
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"
EXE="$BIN_DIR/ForceGraphLab"
RES_BUNDLE="$BIN_DIR/ForceGraph_ForceGraphLab.bundle"

APP="$ROOT/ForceGraphLab.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$EXE" "$APP/Contents/MacOS/ForceGraphLab"
# Bundle.module's generated accessor looks next to the executable and in
# Contents/Resources — provide both so the corpus resource resolves.
if [ -d "$RES_BUNDLE" ]; then
  cp -R "$RES_BUNDLE" "$APP/Contents/MacOS/"
  cp -R "$RES_BUNDLE" "$APP/Contents/Resources/"
fi

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>ForceGraphLab</string>
  <key>CFBundleDisplayName</key><string>ForceGraph Lab</string>
  <key>CFBundleExecutable</key><string>ForceGraphLab</string>
  <key>CFBundleIdentifier</key><string>org.sockpuppet.ForceGraphLab</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

# Register with LaunchServices so it's grantable / openable by bundle id.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP" 2>/dev/null || true

echo "$APP"
