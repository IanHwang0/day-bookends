#!/bin/sh
# Prints the app's display name from AppIdentity.swift.
set -e
NAME="$(sed -n 's/.*static let name = "\(.*\)".*/\1/p' "$(dirname "$0")/../Sources/NotchShell/AppIdentity.swift")"
[ -n "$NAME" ] || { echo "No app name found in AppIdentity.swift" >&2; exit 1; }
echo "$NAME"
