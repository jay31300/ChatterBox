#!/usr/bin/env bash
# Builds a Swift package product and wraps it as a Mac app in dist/.
# Usage: scripts/make-app.sh <product> <bundle id> <display name>
# Example: scripts/make-app.sh PermissionProbe mockingjay.probe "MockingJay Probe"
# Options, as environment variables:
#   LSUIELEMENT=1     menu bar app with no Dock icon
#   APP_VERSION=1.0   version shown in Finder (default 0.1)
#   SIGN_IDENTITY=... a particular signing certificate
set -euo pipefail

if [ $# -ne 3 ]; then
  sed -n '2,8p' "$0" | sed 's/^# //'
  exit 64
fi
product="$1"; bundle_id="$2"; name="$3"

case "$bundle_id" in
  *[!A-Za-z0-9.-]*|"") echo "The bundle ID may only use letters, numbers, dots and hyphens." >&2; exit 64 ;;
esac
case "$name" in
  */*|.*|"") echo "The display name cannot be empty, start with a dot or contain a slash." >&2; exit 64 ;;
esac

if [ "$(uname)" != "Darwin" ]; then
  echo "This script only works on a Mac." >&2; exit 1
fi
if ! xcrun --find swift >/dev/null 2>&1; then
  echo "Xcode is not ready. Open Xcode once and accept its licence, then run:" >&2
  echo "  sudo xcode-select -s /Applications/Xcode.app" >&2
  exit 1
fi

cd "$(dirname "$0")/.."
xcrun swift build -c release --product "$product"
bin="$(xcrun swift build -c release --show-bin-path)"

app="dist/$name.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
cp "$bin/$product" "$app/Contents/MacOS/$product"
# Resources and libraries that package dependencies bring with them.
for item in "$bin"/*.bundle; do
  [ -e "$item" ] && cp -R "$item" "$app/Contents/Resources/"
done
# The main app reads its model list from here. The probe has no models.
if [ "$product" = MockingJay ]; then
  cp models/catalogue.json "$app/Contents/Resources/catalogue.json"
  cp scripts/update-mac.sh "$app/Contents/Resources/update-mac.sh"
fi
for item in "$bin"/*.framework "$bin"/*.dylib; do
  # Only what this product links to, so the probe does not carry the speech libraries.
  if [ -e "$item" ] && otool -L "$bin/$product" | grep -qF "$(basename "$item")"; then
    cp -R "$item" "$app/Contents/Frameworks/"
  fi
done
if [ -n "$(ls -A "$app/Contents/Frameworks")" ]; then
  install_name_tool -add_rpath "@executable_path/../Frameworks" "$app/Contents/MacOS/$product" 2>/dev/null || true
else
  rmdir "$app/Contents/Frameworks"
fi

cp design/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"

plist="$app/Contents/Info.plist"
set_plist() { plutil -insert "$1" "$2" "$3" "$plist"; }
plutil -create xml1 "$plist"
set_plist CFBundleExecutable -string "$product"
set_plist CFBundleIdentifier -string "$bundle_id"
set_plist CFBundleName -string "$name"
set_plist CFBundleDisplayName -string "$name"
set_plist CFBundleIconFile -string AppIcon
set_plist CFBundlePackageType -string APPL
set_plist CFBundleInfoDictionaryVersion -string 6.0
set_plist CFBundleShortVersionString -string "${APP_VERSION:-0.1}"
set_plist CFBundleVersion -string "$(date +%Y%m%d%H%M)"
# Lets the updater see what is installed. Left out when the code has changes that were never committed.
if commit="$(git rev-parse HEAD 2>/dev/null)" && [ -z "$(git status --porcelain -- Sources models scripts design Package.swift)" ]; then
  set_plist MockingJayCommit -string "$commit"
fi
set_plist LSMinimumSystemVersion -string 15.0
set_plist NSHighResolutionCapable -bool true
set_plist NSPrincipalClass -string NSApplication
set_plist NSMicrophoneUsageDescription -string "$name listens only while you ask it to, so that it can turn your speech into text."
case "${LSUIELEMENT:-0}" in
  1|true|YES) set_plist LSUIElement -bool true ;;
esac

identity="${SIGN_IDENTITY:-}"
if [ -z "$identity" ]; then
  identity="$(security find-identity -v -p codesigning 2>/dev/null | awk '/"Apple Development/ { print $2; exit }')"
fi

xattr -cr "$app"
sign() { codesign --force --timestamp=none --sign "$1" "$2"; }
if [ -d "$app/Contents/Frameworks" ]; then
  for item in "$app/Contents/Frameworks"/*; do sign "${identity:--}" "$item"; done
fi
# No Hardened Runtime here: it is only needed for apps given to other people.
sign "${identity:--}" "$app"
codesign --verify --strict "$app"

echo
echo "Built: $PWD/$app"
if [ -n "$identity" ]; then
  echo "Signed with your Apple Development certificate, so macOS will remember its permissions."
else
  cat <<'NOTE'
Signed without a certificate ("ad-hoc"). It will run, but macOS treats every rebuild as a new
app and forgets its permissions. To fix that, free of charge:
  1. Open Xcode > Settings > Accounts and add your Apple Account.
  2. Choose Manage Certificates, press +, and pick Apple Development.
  3. Run this script again.
After a rebuild without a certificate, remove the old entry in System Settings with the minus
button before adding the app again.
NOTE
fi
