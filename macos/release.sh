#!/bin/sh
# Makes the package people download from GitHub Releases:
#   build/Claudinho-<version>-macOS.zip  =  Claudinho.app (Apple silicon + Intel) + install.sh + hooks
# Run ./install.sh from inside the unzipped folder: it uses the app that is already there.
set -e
cd "$(dirname "$0")"
ARCHS="arm64 x86_64" ADHOC=1 ./build.sh
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" build/Claudinho.app/Contents/Info.plist)
PKG="build/Claudinho-$VERSION-macOS"
rm -rf "$PKG" "$PKG.zip"
mkdir -p "$PKG/hooks"
ditto build/Claudinho.app "$PKG/Claudinho.app"
cp install.sh "$PKG/"
cp hooks/claudebar-hook.sh hooks/claudebar-statusline.sh "$PKG/hooks/"
cp ../LICENSE "$PKG/LICENSE.txt"
cat > "$PKG/README.txt" <<TXT
Claudinho $VERSION for macOS (13 Ventura or newer, Apple silicon and Intel)

Install: open Terminal in this folder and run
    ./install.sh            (or ./install.sh --login to start it at login)

The app isn't notarized by Apple. The first time, macOS may say it can't verify the developer:
open System Settings > Privacy & Security, scroll down and click "Open Anyway".

Uninstall: ./install.sh --uninstall
More: https://github.com/danielferrazs/menubar-claudinho
TXT
ditto -c -k --norsrc --noextattr --keepParent "$PKG" "$PKG.zip"
rm -rf "$PKG"
echo "Package: $PKG.zip"
