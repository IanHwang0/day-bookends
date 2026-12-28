#!/bin/sh
# Builds "Day Bookends.app" in dist/ with an ad hoc signature.
# UNIVERSAL=1 makes one app for Apple silicon and Intel Macs.
# For selling, sign with a Developer ID and notarize instead.
set -e
cd "$(dirname "$0")/.."
# The display name lives in one place, so renaming the app is a one-line change.
NAME="$(sed -n 's/.*static let name = "\(.*\)".*/\1/p' Sources/NotchShell/AppIdentity.swift)"
[ -n "$NAME" ]
APP="dist/$NAME.app"
if [ "${UNIVERSAL:-0}" = 1 ]; then
  for arch in arm64 x86_64; do
    swift build -c release --product JihuNotch --triple "$arch-apple-macosx14.0"
  done
  BIN="$(swift build -c release --triple arm64-apple-macosx14.0 --show-bin-path)"
  INTEL="$(swift build -c release --triple x86_64-apple-macosx14.0 --show-bin-path)"
else
  swift build -c release --product JihuNotch
  BIN="$(swift build -c release --show-bin-path)"
fi
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
if [ "${UNIVERSAL:-0}" = 1 ]; then
  lipo -create "$BIN/JihuNotch" "$INTEL/JihuNotch" -output "$APP/Contents/MacOS/JihuNotch"
else
  cp "$BIN/JihuNotch" "$APP/Contents/MacOS/"
fi
cp -R "$BIN/DayBookends_DayBookends.bundle" "$APP/Contents/Resources/"
PLIST="$APP/Contents/Info.plist"
cp ../DayBookends/HostApp/Info-additions.plist "$PLIST"
add() { /usr/libexec/PlistBuddy -c "Add :$1 string $2" "$PLIST"; }
add CFBundleIdentifier com.jihuian.jihunotch
add CFBundleName "$NAME"
add CFBundleExecutable JihuNotch
add CFBundlePackageType APPL
add CFBundleShortVersionString 0.1.0
add CFBundleVersion 1
add LSMinimumSystemVersion 14.0
add CFBundleDevelopmentRegion ko
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "Built $PWD/$APP"
