#!/bin/sh
# Builds "Day Bookends Demo.app" in dist/, signed for this Mac only (ad hoc).
# Listening needs a real .app because macOS reads the microphone and speech
# explanations from its Info.plist. For selling, sign with a Developer ID instead.
set -e
cd "$(dirname "$0")/.."
swift build -c release --product DayBookendsDemo
BIN="$(swift build -c release --show-bin-path)"
APP="dist/Day Bookends Demo.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/DayBookendsDemo" "$APP/Contents/MacOS/"
cp -R "$BIN/DayBookends_DayBookends.bundle" "$APP/Contents/Resources/"
PLIST="$APP/Contents/Info.plist"
cp HostApp/Info-additions.plist "$PLIST"
add() { /usr/libexec/PlistBuddy -c "Add :$1 string $2" "$PLIST"; }
add CFBundleIdentifier com.jihuian.daybookends.demo
add CFBundleName "Day Bookends Demo"
add CFBundleExecutable DayBookendsDemo
add CFBundlePackageType APPL
add CFBundleShortVersionString 0.1
add CFBundleVersion 1
add LSMinimumSystemVersion 14.0
add CFBundleDevelopmentRegion ko
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "Built $PWD/$APP"
