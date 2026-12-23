#!/bin/bash
# Build dist/Notchme.app (ad-hoc signed) from the SwiftPM release build,
# and the two release files that web/public/install.sh downloads.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN="$(swift build -c release --show-bin-path)"

APP=dist/Notchme.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN/Notchme" "$BIN/notch-hook" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources"
cp -R Resources/Fonts Resources/AppIcon.icns "$APP/Contents/Resources/"
codesign --force --deep -s - "$APP"

ditto -c -k --keepParent "$APP" dist/Notchme.zip
(cd dist && shasum -a 256 Notchme.zip > Notchme.zip.sha256)

echo "Built $APP, dist/Notchme.zip and dist/Notchme.zip.sha256"
echo "Run:  open $APP"
echo "Quit: pkill -x Notchme"
