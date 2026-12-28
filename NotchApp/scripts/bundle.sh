#!/bin/sh
# Builds "JihuNotch.app" in dist/, signed for this Mac only (ad hoc).
# For selling, use release.sh instead (see ../RELEASE.md).
set -e
cd "$(dirname "$0")/.."
swift build -c release --product JihuNotch
BIN="$(swift build -c release --show-bin-path)"
APP="dist/JihuNotch.app"
scripts/assemble.sh "$APP" "$BIN/JihuNotch" "$BIN/DayBookends_DayBookends.bundle" 0.1 1
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "Built $PWD/$APP"
