#!/bin/bash
# Builds the app for sale outside the App Store: Developer ID signature, hardened
# runtime, notarized and stapled DMG. Account setup is in ../RELEASE.md.
#
#   release.sh --check          everything that needs no Apple account (ad hoc signature)
#   release.sh 1.0.0            the real release
#   release.sh --finish <dmg>   staple and verify, if Apple took longer than the wait
#
# Holds no secrets. The certificate and the notary password stay in the keychain:
#   SIGN_IDENTITY    only needed when the keychain has several Developer ID identities
#   NOTARY_PROFILE   notarytool keychain profile (default: jihunotch-notary)
#
# Never touches dist/JihuNotch.app, which the owner may be running.
set -euo pipefail
cd "$(dirname "$0")/.."

NOTARY_PROFILE="${NOTARY_PROFILE:-jihunotch-notary}"
BUNDLE_ID="com.jihuian.jihunotch"
ARCHS="arm64 x86_64"          # macOS 14 still runs on Intel Macs
OUT="$PWD/dist/release"
NAME="$(scripts/app-name.sh)"
TMP="$(mktemp -d)"
MOUNT="$TMP/volume"

cleanup() {
  if [ -d "$MOUNT" ]; then hdiutil detach "$MOUNT" -quiet -force || true; fi
  rm -rf "$TMP"
}
trap cleanup EXIT

die() { echo "release: $1" >&2; exit 1; }
step() { echo "==> $1"; }
ok() { echo "  ok  $*"; }

# MARK: Credentials

find_identity() {
  local all count
  all="$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application: .*\)".*/\1/p' | sort -u)"
  if [ -n "${SIGN_IDENTITY:-}" ]; then
    printf '%s\n' "$all" | grep -Fxq -- "$SIGN_IDENTITY" \
      || die "SIGN_IDENTITY is not a valid Developer ID Application identity in this keychain: $SIGN_IDENTITY"
    return
  fi
  [ -n "$all" ] || die "no \"Developer ID Application\" certificate in the keychain. See RELEASE.md, Apple step 2."
  count="$(printf '%s\n' "$all" | wc -l | tr -d ' ')"
  [ "$count" = 1 ] || die "several Developer ID identities found. Set SIGN_IDENTITY to one of:
$all"
  SIGN_IDENTITY="$all"
}

check_notary() {
  xcrun --find notarytool >/dev/null 2>&1 || die "notarytool not found. Update the Command Line Tools."
  xcrun --find stapler >/dev/null 2>&1 || die "stapler not found. Update the Command Line Tools."
  xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >"$TMP/history" 2>&1 \
    || die "the notary profile \"$NOTARY_PROFILE\" does not work. See RELEASE.md, Apple step 3. Apple said:
$(cat "$TMP/history")"
}

# MARK: Build and sign

build_app() { # <app> <version> <build>
  local arch bin slices=() bundle=""
  for arch in $ARCHS; do
    step "Building for $arch"
    swift build -c release --arch "$arch" --product JihuNotch
    bin="$(swift build -c release --arch "$arch" --show-bin-path)"
    slices+=("$bin/JihuNotch")
    bundle="$bin/DayBookends_DayBookends.bundle"
  done
  lipo -create "${slices[@]}" -output "$TMP/JihuNotch"
  # Drops debug symbols, which name this Mac's folders.
  strip -S "$TMP/JihuNotch"
  scripts/assemble.sh "$1" "$TMP/JihuNotch" "$bundle" "$2" "$3"
}

sign_app() { # <app>; no --deep: the app has one executable and no nested code
  # Apple wants entitlements without comments; plutil drops them.
  plutil -convert xml1 -o "$TMP/entitlements.plist" ../DayBookends/HostApp/NotchApp.entitlements
  codesign --force --sign "$SIGN_IDENTITY" "$TIMESTAMP" --options runtime \
    --entitlements "$TMP/entitlements.plist" "$1"
}

make_dmg() { # <app> <dmg>
  local root="$TMP/root"
  mkdir -p "$root"
  ditto "$1" "$root/$(basename "$1")"
  ln -s /Applications "$root/Applications"
  hdiutil create -quiet -ov -volname "$NAME" -srcfolder "$root" -format UDZO "$2"
  codesign --force --sign "$SIGN_IDENTITY" "$TIMESTAMP" --identifier "$BUNDLE_ID.dmg" "$2"
}

# MARK: Verify what a buyer gets

verify() { # <dmg> <check|release>
  local dmg="$1" app plist info arch key
  hdiutil verify -quiet "$dmg" || die "the disk image is damaged"
  codesign --verify --strict "$dmg" || die "the disk image signature is broken"
  ok "disk image is intact and signed"

  mkdir -p "$MOUNT"
  hdiutil attach "$dmg" -quiet -nobrowse -readonly -mountpoint "$MOUNT"
  app="$MOUNT/$NAME.app"
  [ -d "$app" ] || die "$NAME.app is not in the disk image"
  [ "$(readlink "$MOUNT/Applications")" = /Applications ] || die "the Applications shortcut is missing"
  ok "holds $NAME.app and the Applications shortcut"

  codesign --verify --strict --deep "$app" || die "the app signature is broken"
  codesign -d --verbose=4 "$app" 2>"$TMP/signature"
  grep -Eq 'flags=0x[0-9a-f]+\([a-z,-]*runtime' "$TMP/signature" || die "hardened runtime is off"
  ok "app signature is valid, with hardened runtime"

  codesign -d --entitlements - --xml "$app" >"$TMP/signed.plist" 2>/dev/null
  for key in com.apple.security.device.audio-input com.apple.security.automation.apple-events; do
    [ "$(/usr/libexec/PlistBuddy -c "Print :$key" "$TMP/signed.plist")" = true ] \
      || die "missing entitlement $key"
  done
  if grep -q get-task-allow "$TMP/signed.plist"; then die "get-task-allow is set; Apple rejects it"; fi
  ok "entitlements: microphone and Apple Events, no debugging"

  info="$(lipo -archs "$app/Contents/MacOS/JihuNotch")"
  for arch in $ARCHS; do
    case " $info " in *" $arch "*) ;; *) die "no $arch code (found: $info)" ;; esac
  done
  ok "runs on: $info"

  plist="$app/Contents/Info.plist"
  for key in NSMicrophoneUsageDescription NSSpeechRecognitionUsageDescription NSAppleEventsUsageDescription; do
    /usr/libexec/PlistBuddy -c "Print :$key" "$plist" >/dev/null || die "Info.plist lacks $key"
  done
  [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist")" = "$BUNDLE_ID" ] || die "wrong bundle identifier"
  [ -n "$(find "$app/Contents/Resources" -name Chime.wav)" ] || die "resources are missing"
  ok "version $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")" \
     "($(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist")), permission texts and resources"

  if [ "$2" = release ]; then
    grep -q '^Authority=Developer ID Application: ' "$TMP/signature" || die "not signed with a Developer ID"
    grep -q '^Timestamp=' "$TMP/signature" || die "no secure timestamp"
    xcrun stapler validate -q "$dmg" || die "no notarization ticket is stapled"
    spctl -a -t open --context context:primary-signature "$dmg" || die "Gatekeeper rejects the disk image"
    spctl -a -t exec "$app" || die "Gatekeeper rejects the app"
    ok "Developer ID, timestamp, stapled ticket, accepted by Gatekeeper"
  fi
  hdiutil detach "$MOUNT" -quiet
  rmdir "$MOUNT"
}

# MARK: Notarize

notarize() { # <dmg>
  local status id
  step "Notarizing (usually minutes; a first submission can take much longer)"
  xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" \
    --wait --timeout 1h --output-format json >"$TMP/notary.json" || true
  status="$(plutil -extract status raw -o - "$TMP/notary.json" 2>/dev/null || true)"
  id="$(plutil -extract id raw -o - "$TMP/notary.json" 2>/dev/null || true)"
  if [ "$status" = Accepted ] || [ "$status" = Invalid ]; then
    # Apple says to read the log even on success: it can hold warnings.
    xcrun notarytool log "$id" --keychain-profile "$NOTARY_PROFILE" "$OUT/notary-log.json" >/dev/null || true
  fi
  case "$status" in
    Accepted) ok "accepted; log in $OUT/notary-log.json" ;;
    Invalid) die "Apple rejected the build. Reasons are in $OUT/notary-log.json" ;;
    *) cat "$TMP/notary.json" >&2
       die "no verdict from Apple (still running, or the upload failed). Look with:
  xcrun notarytool history --keychain-profile $NOTARY_PROFILE
If it is listed and says Accepted, run:
  scripts/release.sh --finish \"$1\"" ;;
  esac
}

finish() { # <NAME-VERSION-unnotarized.dmg>
  local final try
  final="${1%-unnotarized.dmg}.dmg"
  step "Stapling"
  # A new ticket can take a moment to reach Apple's servers.
  for try in 1 2 3 4; do
    if xcrun stapler staple -q "$1"; then break; fi
    [ "$try" -lt 4 ] || die "could not staple the ticket. Try again later: scripts/release.sh --finish \"$1\""
    sleep 20
  done
  step "Verifying"
  verify "$1" release
  # Only a verified image ever gets the name that ships.
  mv "$1" "$final"
  (cd "$(dirname "$final")" && shasum -a 256 "$(basename "$final")" >"$(basename "$final").sha256")
  echo "Ready to sell: $final"
  echo "Last step: download it on another Mac and open it there (RELEASE.md)."
}

# MARK: Commands

case "${1:-}" in
  --check)
    SIGN_IDENTITY=- TIMESTAMP=--timestamp=none
    mkdir -p "$OUT"
    build_app "$TMP/$NAME.app" 0.0.1 1
    step "Signing ad hoc and packing"
    sign_app "$TMP/$NAME.app"
    make_dmg "$TMP/$NAME.app" "$OUT/$NAME-check.dmg"
    step "Verifying"
    verify "$OUT/$NAME-check.dmg" check
    echo "check passed. Not covered: Developer ID, timestamp, notarization, stapling, Gatekeeper, opening the app."
    echo "$OUT/$NAME-check.dmg is for testing only."
    ;;
  --finish)
    case "${2:-}" in *-unnotarized.dmg) ;; *) die "usage: release.sh --finish <file>-unnotarized.dmg" ;; esac
    [ -f "$2" ] || die "no such file: $2"
    finish "$2"
    ;;
  [0-9]*)
    VERSION="$1" TIMESTAMP=--timestamp
    [[ "$VERSION" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || die "version must look like 1.0.0"
    # Before the slow build, so a missing account shows up at once.
    find_identity
    check_notary
    [ -z "$(git status --porcelain)" ] || die "commit your changes first, so this release can be rebuilt later"
    [ ! -e "$OUT/$NAME-$VERSION.dmg" ] || die "$NAME $VERSION already exists in dist/release. Use a new version."
    mkdir -p "$OUT"
    DMG="$OUT/$NAME-$VERSION-unnotarized.dmg"
    build_app "$TMP/$NAME.app" "$VERSION" "$(git rev-list --count HEAD)"
    step "Signing as $SIGN_IDENTITY"
    sign_app "$TMP/$NAME.app"
    make_dmg "$TMP/$NAME.app" "$DMG"
    notarize "$DMG"
    finish "$DMG"
    ;;
  *)
    die "usage: release.sh --check | <version> | --finish <dmg>"
    ;;
esac
