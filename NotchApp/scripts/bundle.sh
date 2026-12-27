#!/bin/sh
# Builds "JihuNotch.app" in dist/, signed for this Mac only (ad hoc).
# For selling, sign with a Developer ID and notarize instead.
set -e
cd "$(dirname "$0")/.."
swift build -c release --product JihuNotch
BIN="$(swift build -c release --show-bin-path)"
APP="dist/JihuNotch.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/JihuNotch" "$APP/Contents/MacOS/"
cp -R "$BIN/DayBookends_DayBookends.bundle" "$APP/Contents/Resources/"
PLIST="$APP/Contents/Info.plist"
# The display name lives in one place, so renaming the app is a one-line change.
NAME="$(sed -n 's/.*static let name = "\(.*\)".*/\1/p' Sources/NotchShell/AppIdentity.swift)"
[ -n "$NAME" ]
cp ../DayBookends/HostApp/Info-additions.plist "$PLIST"
add() { /usr/libexec/PlistBuddy -c "Add :$1 string $2" "$PLIST"; }
add CFBundleIdentifier com.jihuian.jihunotch
add CFBundleName "$NAME"
add CFBundleExecutable JihuNotch
add CFBundlePackageType APPL
add CFBundleShortVersionString 0.1
add CFBundleVersion 1
add LSMinimumSystemVersion 14.0
add CFBundleDevelopmentRegion ko
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "Built $PWD/$APP"
