#!/bin/bash
# The build of pubspec.yaml for TestFlight, on a Mac with Xcode:
#   bash tool/release/ios.sh build   builds the app without a signature (about 10 minutes)
#   bash tool/release/ios.sh pack    signs it, makes the file and looks into it. Nothing leaves the Mac
#   bash tool/release/ios.sh send    uploads the file to Apple. Only after a yes: Apple takes every number once
# FLUTTER names the Flutter 3.50.4 program. pack needs APPLE_TEAM, send needs ASC_KEY_ID and ASC_ISSUER_ID.
# Why each step is needed stands in docs/testflight.md.
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT=build/release APP=build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app
N=$(sed -nE 's/^version: .*\+([0-9]+).*/\1/p' pubspec.yaml)
API=https://rimal-lists.rimal2.workers.dev ROOMS=wss://rimal-rooms.rimal2.workers.dev
WEB=$(grep -oE 'GOOGLE_WEB=[0-9]+-[0-9a-z.-]+' docs/online.md | head -1) IOS=$(grep -oE 'GOOGLE_IOS=[0-9]+-[0-9a-z.-]+' docs/online.md | head -1)
[ -n "$WEB" ] && [ -n "$IOS" ] || { echo "the ids of Google are not in docs/online.md"; exit 1; }
hide() { sed -E "s/${APPLE_TEAM:-no-team}/TEAM/g; s/${ASC_KEY_ID:-no-key}/KEY/g; s/${ASC_ISSUER_ID:-no-issuer}/ISSUER/g"; }
mkdir -p "$OUT"

case "${1:-}" in
build)
  "${FLUTTER:-flutter}" --no-version-check --version | grep -q '3\.50\.4' || { echo "This needs Flutter 3.50.4. Set FLUTTER to its program."; exit 1; }
  "${FLUTTER:-flutter}" --no-version-check build ipa --release --no-codesign --dart-define=API=$API --dart-define=ROOMS=$ROOMS --dart-define=APPLE_LOGIN=true --dart-define="$WEB" --dart-define="$IOS" < /dev/null
  ;;
pack)
  : "${APPLE_TEAM:?the ID of the Apple team, never committed}"
  [ "$(plutil -extract CFBundleVersion raw "$APP/Info.plist")" = "$N" ] || { echo "the archive is another build than $N: build it first"; exit 1; }
  # it was built without a signature and has lost the permission for Apple's login
  codesign -f -s - --entitlements ios/Runner/Runner.entitlements "$APP" 2>&1 | tail -1
  cat > "$OUT/export.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>export</string>
<key>teamID</key><string>$APPLE_TEAM</string>
<key>signingStyle</key><string>manual</string>
<key>signingCertificate</key><string>Apple Distribution</string>
<key>provisioningProfiles</key><dict><key>com.rimal.rimal2</key><string>Rimal2 AppStore Login</string></dict>
<key>manageAppVersionAndBuildNumber</key><false/>
<key>uploadSymbols</key><true/>
</dict></plist>
PLIST
  xcodebuild -exportArchive -archivePath build/ios/archive/Runner.xcarchive -exportOptionsPlist "$OUT/export.plist" -exportPath "$OUT/ios-$N" > "$OUT/export.log" 2>&1 || { tail -5 "$OUT/export.log" | hide; exit 1; }
  FILE=$(ls "$OUT/ios-$N"/*.ipa) && mkdir -p "$OUT/look-$N" && unzip -q -o "$FILE" -d "$OUT/look-$N"
  P="$OUT/look-$N/Payload/Runner.app" && BIN="$P/Frameworks/App.framework/App" && strings -a "$BIN" > "$OUT/strings.txt"
  codesign --verify --deep --strict "$P"
  bad=0; need() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "BAD  $1: $2, not $3"; bad=1; fi; }
  has() { if grep -qF -- "$1" "$OUT/strings.txt"; then echo yes; else echo no; fi; }
  need "build number" "$(plutil -extract CFBundleVersion raw "$P/Info.plist")" "$N"
  codesign -d --entitlements - --xml "$P" 2> /dev/null | plutil -convert json -o "$OUT/rights.json" - 
  need "login with Apple" "$(grep -c 'com.apple.developer.applesignin' "$OUT/rights.json")" 1
  need "server of the lists" "$(has "${API#*//}")" yes
  need "server of the rooms" "$(has "${ROOMS#*//}")" yes
  need "Google, web id" "$(has "${WEB#*=}")" yes
  need "Google, iPhone id" "$(has "${IOS#*=}")" yes
  need "no id of a test" "$(grep -cx pretend "$OUT/strings.txt" || true)" 0
  need "no dev mode" "$(has 'Dev mode')" no
  ls -la "$FILE" | awk '{print "file " $5 " bytes"}'
  exit $bad
  ;;
send)
  : "${ASC_KEY_ID:?}" "${ASC_ISSUER_ID:?}"
  xcrun altool --upload-app -f "$(ls "$OUT/ios-$N"/*.ipa)" -t ios --apiKey "$ASC_KEY_ID" --apiIssuer "$ASC_ISSUER_ID" > "$OUT/upload.log" 2>&1 || { hide < "$OUT/upload.log" | tail -8; exit 1; }
  grep -E 'UPLOAD|No errors' "$OUT/upload.log" | hide
  echo "Apple needs some minutes. Then: node tool/release/testflight.js test"
  ;;
*) sed -n '2,7p' "$0" ;;
esac
