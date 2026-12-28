#!/bin/sh
# Lays out an unsigned .app. bundle.sh (this Mac) and release.sh (for sale) both
# use it, so the two builds can't drift apart. Each signs the result itself.
# usage: assemble.sh <app path> <executable> <resource bundle> <version> <build>
set -e
APP="$1"; EXECUTABLE="$2"; RESOURCES="$3"; VERSION="$4"; BUILD="$5"
[ -n "$BUILD" ] || { echo "usage: assemble.sh <app> <executable> <resources> <version> <build>" >&2; exit 2; }
SCRIPTS="$(cd "$(dirname "$0")" && pwd)"
# The display name lives in one place, so renaming the app is a one-line change.
NAME="$("$SCRIPTS/app-name.sh")"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$EXECUTABLE" "$APP/Contents/MacOS/JihuNotch"
cp -R "$RESOURCES" "$APP/Contents/Resources/"
PLIST="$APP/Contents/Info.plist"
cp "$SCRIPTS/../../DayBookends/HostApp/Info-additions.plist" "$PLIST"
add() { /usr/libexec/PlistBuddy -c "Add :$1 string $2" "$PLIST"; }
add CFBundleIdentifier com.jihuian.jihunotch
add CFBundleName "$NAME"
add CFBundleExecutable JihuNotch
add CFBundlePackageType APPL
add CFBundleShortVersionString "$VERSION"
add CFBundleVersion "$BUILD"
add LSMinimumSystemVersion 14.0
add CFBundleDevelopmentRegion ko
