#!/bin/sh
# Builds build/Claudinho.app
#   ARCHS="arm64 x86_64" ./build.sh   universal app (Apple silicon + Intel); default: this Mac only
#   ADHOC=1 ./build.sh                 ad-hoc signature (for a package other people download)
set -e
cd "$(dirname "$0")"
VERSION="1.0.0"
MIN_MACOS="13.0"
APP="build/Claudinho.app"
ARCHS="${ARCHS:-$(uname -m)}"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
BINS=""
for arch in $ARCHS; do
  swiftc -O -target "$arch-apple-macos$MIN_MACOS" -o "build/Claudinho-$arch" Sources/*.swift -framework Cocoa
  BINS="$BINS build/Claudinho-$arch"
done
lipo -create $BINS -output "$APP/Contents/MacOS/Claudinho"
rm -f $BINS
# The watcher for "Abrir e fechar com o Claude" (the app installs its LaunchAgent when you turn it on).
BINS=""
for arch in $ARCHS; do
  swiftc -O -target "$arch-apple-macos$MIN_MACOS" -o "build/Watcher-$arch" Watcher/main.swift -framework Cocoa
  BINS="$BINS build/Watcher-$arch"
done
WAPP="$APP/Contents/Library/LoginItems/ClaudinhoWatcher.app"
mkdir -p "$WAPP/Contents/MacOS"
lipo -create $BINS -output "$WAPP/Contents/MacOS/ClaudinhoWatcher"
rm -f $BINS
cat > "$WAPP/Contents/Info.plist" <<WPLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>ClaudinhoWatcher</string>
  <key>CFBundleIdentifier</key><string>com.touchbarclaude.watcher</string>
  <key>CFBundleExecutable</key><string>ClaudinhoWatcher</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>LSBackgroundOnly</key><true/>
  <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
</dict></plist>
WPLIST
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
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>en</string><string>pt-BR</string></array>
  <key>NSHumanReadableCopyright</key><string>MIT License. Not affiliated with Anthropic.</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>So Claudinho can dance to the song playing in Spotify or Apple Music.</string>
  <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
</dict></plist>
PLIST
# Icon: B (ivory) for light mode, A (night) for dark mode. The app switches the Dock icon itself;
# Finder shows the light one (AppIcon.icns).
mkdir -p "$APP/Contents/Resources"
cp Resources/AppIcon-light.png Resources/AppIcon-dark.png "$APP/Contents/Resources/"
# The permission text macOS shows, in English and Portuguese.
mkdir -p "$APP/Contents/Resources/en.lproj" "$APP/Contents/Resources/pt-BR.lproj"
printf '"NSAppleEventsUsageDescription" = "So Claudinho can dance to the song playing in Spotify or Apple Music.";\n' > "$APP/Contents/Resources/en.lproj/InfoPlist.strings"
printf '"NSAppleEventsUsageDescription" = "Para o Claudinho dançar no ritmo da música que está tocando no Spotify ou no Música.";\n' > "$APP/Contents/Resources/pt-BR.lproj/InfoPlist.strings"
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
# Sign the watcher first (inside out), with the same identity as the app.
if [ "$ADHOC" = "1" ]; then
  codesign --force --sign - "$WAPP"
  codesign --force --sign - "$APP"
elif security find-identity -p codesigning 2>/dev/null | grep -q "\"$IDENTITY\""; then
  codesign --force --sign "$IDENTITY" "$WAPP" || true
  codesign --force --sign "$IDENTITY" "$APP" || { echo "Signing with $IDENTITY failed; using ad-hoc."; codesign --force --sign - "$APP" >/dev/null 2>&1 || true; }
else
  codesign --force --sign - "$WAPP" >/dev/null 2>&1 || true
  codesign --force --sign - "$APP" >/dev/null 2>&1 || true
fi
echo "Built $APP"
