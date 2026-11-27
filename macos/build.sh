#!/bin/sh
# Builds build/Claudinho.app
set -e
cd "$(dirname "$0")"
APP="build/Claudinho.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
swiftc -O -o "$APP/Contents/MacOS/Claudinho" Sources/*.swift -framework Cocoa
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Claudinho</string>
  <key>CFBundleDisplayName</key><string>Claudinho</string>
  <!-- Kept from the Touchbar Claude days so your data and permissions carry over. -->
  <key>CFBundleIdentifier</key><string>com.touchbarclaude.app</string>
  <key>CFBundleExecutable</key><string>Claudinho</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Para o Claudinho dançar no ritmo da música que está tocando no Spotify ou no Música.</string>
  <key>LSMinimumSystemVersion</key><string>10.15</string>
</dict></plist>
PLIST
# Icon: B (ivory) for light mode, A (night) for dark mode. The app switches the Dock icon itself;
# Finder shows the light one (AppIcon.icns).
mkdir -p "$APP/Contents/Resources"
cp Resources/AppIcon-light.png Resources/AppIcon-dark.png "$APP/Contents/Resources/"
ICONSET="build/AppIcon.iconset"
rm -rf "$ICONSET"; mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s Resources/AppIcon-light.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) Resources/AppIcon-light.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

# Sign with the local "Touchbar Claude Local" certificate when you have it: the signature stays the
# same across builds, so macOS keeps the Accessibility / Automation permissions. Otherwise ad-hoc.
IDENTITY="Touchbar Claude Local"
if security find-identity -p codesigning 2>/dev/null | grep -q "\"$IDENTITY\""; then
  codesign --force --sign "$IDENTITY" "$APP" || { echo "Signing with $IDENTITY failed; using ad-hoc."; codesign --force --sign - "$APP" >/dev/null 2>&1 || true; }
else
  codesign --force --sign - "$APP" >/dev/null 2>&1 || true
fi
echo "Built $APP"
