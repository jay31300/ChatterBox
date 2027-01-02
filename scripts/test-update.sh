#!/usr/bin/env bash
# Tests the updater from end to end. For GitHub's Macs only: it adds a trusted certificate and
# replaces /Applications/MockingJay.app.
set -euo pipefail
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "Only for GitHub's Macs." >&2; exit 1; fi
cd "$(dirname "$0")/.."

app=/Applications/MockingJay.app
log="$HOME/Library/Logs/MockingJay Update.log"
export MOCKINGJAY_REPO="$RUNNER_TEMP/remote" MOCKINGJAY_BRANCH=test

certificate() {
  local folder="$RUNNER_TEMP/$1"; mkdir -p "$folder"
  openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj "/CN=$1" -keyout "$folder/key.pem" -out "$folder/cert.pem" \
    -addext "keyUsage=critical,digitalSignature" -addext "extendedKeyUsage=critical,codeSigning" 2>/dev/null
  security import "$folder/key.pem" -k "$keychain" -T /usr/bin/codesign
  security import "$folder/cert.pem" -k "$keychain" -T /usr/bin/codesign
  sudo security add-trusted-cert -d -r trustRoot -p codeSign -k /Library/Keychains/System.keychain "$folder/cert.pem"
}
commit() { git -C "$MOCKINGJAY_REPO" -c user.name=test -c user.email=test@example.invalid commit -qam "$1"; git -C "$MOCKINGJAY_REPO" rev-parse HEAD; }
installed() { plutil -extract MockingJayCommit raw -o - "$app/Contents/Info.plist"; }
pid() { pgrep -f "^$app/Contents/MacOS/"; }
check() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; exit 1; fi; }

keychain="$RUNNER_TEMP/test.keychain-db"
security create-keychain -p test "$keychain"
security set-keychain-settings "$keychain"
security unlock-keychain -p test "$keychain"
security list-keychains -d user -s "$keychain" login.keychain-db
certificate "MockingJay Test One"
certificate "MockingJay Test Two"
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k test "$keychain" >/dev/null
security find-identity -v -p codesigning

git clone -q . "$MOCKINGJAY_REPO"
git -C "$MOCKINGJAY_REPO" checkout -q -b test
# Two identities, and the installed app uses the second, so picking the first would be noticed.
echo "--- Installing the starting version"
LSUIELEMENT=1 SIGN_IDENTITY="MockingJay Test Two" scripts/make-app.sh MockingJay mockingjay.app.dev MockingJay | tail -5
rm -rf "$app"; ditto dist/MockingJay.app "$app"; open "$app"; sleep 8
check "the starting version is open" 'pid'
before="$(codesign -d -r- "$app" 2>/dev/null)"

echo "--- An update started from the app itself"
echo "// one" >>"$MOCKINGJAY_REPO/Sources/MockingJay/main.swift"; one="$(commit one)"
osascript -e 'tell application id "mockingjay.app.dev" to quit'; sleep 5
open "$app" --env MOCKINGJAY_REPO="$MOCKINGJAY_REPO" --env MOCKINGJAY_BRANCH=test --args --update
sleep 3; old="$(pid)"
for _ in $(seq 120); do grep -qE '^(== Updated|!! )' "$log" 2>/dev/null && break; sleep 10; done
grep -E '^(==|!!) ' "$log"
check "the new version is installed" '[ "$(installed)" = "$one" ]'
check "a new copy is open" '[ -n "$(pid)" ] && [ "$(pid)" != "$old" ]'
check "the signature still fits its permissions" '[ "$(codesign -d -r- "$app" 2>/dev/null)" = "$before" ]'

echo "--- Nothing new"
status=0; scripts/update-mac.sh prepare || status=$?
check "it says so" '[ $status = 3 ]'

echo "--- A version that does not build"
echo "this is not Swift" >>"$MOCKINGJAY_REPO/Sources/MockingJay/main.swift"; commit broken >/dev/null
old="$(pid)"; status=0; scripts/update-mac.sh || status=$?
check "the old app is untouched and open" '[ $status = 1 ] && [ "$(installed)" = "$one" ] && [ "$(pid)" = "$old" ]'

echo "--- A version that closes as soon as it opens"
git -C "$MOCKINGJAY_REPO" checkout -q "$one" -- Sources/MockingJay/main.swift
sed -i '' '1a\
exit(1)
' "$MOCKINGJAY_REPO/Sources/MockingJay/main.swift"; commit crash >/dev/null
status=0; scripts/update-mac.sh || status=$?
sleep 5
check "the previous app is back and open" '[ $status = 1 ] && [ "$(installed)" = "$one" ] && pid'

# It is showing a message about the failure, which has to be answered before it can quit.
kill "$(pid)"; sleep 2; open "$app"; sleep 8

echo "--- An update from Terminal, once the branch is part of main"
git -C "$MOCKINGJAY_REPO" checkout -q "$one" -- Sources/MockingJay/main.swift; commit mended >/dev/null
git -C "$MOCKINGJAY_REPO" checkout -q -B main
echo "// two" >>"$MOCKINGJAY_REPO/Sources/MockingJay/main.swift"; two="$(commit two)"
scripts/update-mac.sh
check "main is installed and open" '[ "$(installed)" = "$two" ] && pid'

echo "--- A different certificate"
plutil -replace MockingJayCommit -string other "$app/Contents/Info.plist"
codesign --force --deep --sign "MockingJay Test One" "$app"
security delete-identity -c "MockingJay Test One" "$keychain" >/dev/null
status=0; scripts/update-mac.sh prepare || status=$?
check "it stops and says why" '[ $status = 1 ] && grep -q "^!! The new version is signed" "$log"'
echo "All passed"
