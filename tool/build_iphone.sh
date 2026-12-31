#!/usr/bin/env bash
# Builds the iPhone app on a Mac, without any of Apple's keys, and checks it.
# Usage: tool/build_iphone.sh <build number>
#
# It leaves an archive in build/ios/archive. What the app may do is written into
# a signature by nobody ("-"), because exporting the archive only keeps what it
# finds there. The export then replaces that signature with the real one.
set -euo pipefail

archive=build/ios/archive/Runner.xcarchive
app=$archive/Products/Applications/Runner.app

flutter build ipa --release --no-codesign --build-number="$1"

find "$app/Frameworks" -maxdepth 1 \( -name '*.framework' -o -name '*.dylib' \) -print0 |
  xargs -0 -n 1 codesign --force --sign -
codesign --force --sign - --generate-entitlement-der \
  --entitlements ios/Runner/Runner.entitlements "$app"

fail() {
  echo "::error::$1"
  exit 1
}
info() { /usr/libexec/PlistBuddy -c "Print :$1" "$app/Info.plist"; }

codesign --verify --deep --strict "$app" || fail "The app isn't signed as a whole."
# Into a variable first: a pipe into "grep -q" fails when grep is done early.
allowed=$(codesign -d --entitlements - "$app" 2>/dev/null)
[[ $allowed == *com.apple.developer.applesignin* ]] || fail "Sign in with Apple is missing."
[ "$(info CFBundleIdentifier)" = io.github.prokc.habeat ] || fail "Wrong app ID."
[ "$(info CFBundleVersion)" = "$1" ] || fail "Wrong build number."
[ "$(info UIBackgroundModes:0)" = audio ] || fail "Sound would stop with the screen off."
for file in focus_done.caf break_over.caf PrivacyInfo.xcprivacy; do
  [ -f "$app/$file" ] || fail "$file is missing."
done
echo "The iPhone app is in $archive"
