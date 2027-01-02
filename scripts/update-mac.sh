#!/usr/bin/env bash
# Updates MockingJay on this Mac: gets the newest code, builds it, swaps the app and opens it again.
# The app's "Update MockingJay" menu item runs this. It also works on its own, from any folder.
# Usage: update-mac.sh [prepare|install]
#   prepare   build the newest version, and leave the installed app alone. Exits 3 if it is current
#             and 4 if another update is running
#   install   swap in the version that prepare built
#   neither   do both
# Options, as environment variables:
#   MOCKINGJAY_APP=...      the app to replace (default /Applications/MockingJay.app)
#   MOCKINGJAY_BRANCH=...   the branch to follow. It becomes main once that holds all of the branch
#   ALLOW_NEW_SIGNATURE=1   go ahead even though macOS will forget the app's permissions
set -uo pipefail

app="${MOCKINGJAY_APP:-/Applications/MockingJay.app}"
branch="${MOCKINGJAY_BRANCH:-claude/bold-einstein-9h8bif}"
repo="${MOCKINGJAY_REPO:-https://github.com/jay31300/ChatterBox.git}"
# Its own copy of the code, so work in progress elsewhere on the Mac is never touched or included.
work="$HOME/Library/Caches/mockingjay.updater"
source="$work/source"
built="$source/dist/MockingJay.app"
previous="$work/previous/MockingJay.app"
log="$HOME/Library/Logs/MockingJay Update.log"

# The app reads these two kinds of line from the log.
step() { echo "== $1" | tee -a "$log"; }
fail() {
  echo "!! $1" >>"$log"
  echo "$1" >&2
  echo "Details: $log" >&2
  exit 1
}

plist_value() { plutil -extract "$2" raw -o - "$1/Contents/Info.plist" 2>/dev/null; }
# -a counts the processes that started this one, which pgrep otherwise leaves out. The app is one of them.
is_running() { pgrep -a -f "^$app/Contents/MacOS/" >/dev/null; }
requirement() { codesign -d -r- "$1" 2>/dev/null | sed -n 's/^\(# \)\{0,1\}designated => //p'; }

get_code() {
  if [ ! -d "$source/.git" ]; then
    mkdir -p "$source" && git init -q "$source" || return 1
  fi
  cd "$source" || return 1
  git fetch -q --prune "$repo" '+refs/heads/*:refs/remotes/updater/*' || return 1
  local from="refs/remotes/updater/$branch" main=refs/remotes/updater/main
  if ! git rev-parse -q --verify "$from" >/dev/null || git merge-base --is-ancestor "$from" "$main" 2>/dev/null; then
    from="$main"
  fi
  git checkout -q --force --detach "$from"
}

# The same certificate as last time, in case the Mac has several.
installed_identity() {
  local name
  name="$(codesign -dvv "$app" 2>&1 | sed -n 's/^Authority=//p' | head -1)"
  [ -n "$name" ] || return 0
  security find-identity -v -p codesigning 2>/dev/null | awk -v name="\"$name\"" 'index($0, name) { print $2; exit }'
}

prepare() {
  xcrun --find swift >/dev/null 2>&1 || fail "Xcode is not ready. Open Xcode once, then try again."
  step "Getting the newest version"
  get_code >>"$log" 2>&1 || fail "The newest version could not be downloaded. Check the internet and try again."
  local commit id
  commit="$(git rev-parse HEAD)"
  if [ "$(plist_value "$app" MockingJayCommit)" = "$commit" ]; then
    step "Already up to date"
    exit 3
  fi

  step "Building it. The first time takes several minutes"
  # Keeping the bundle ID keeps the history, settings and models, which are stored under it.
  id="$(plist_value "$app" CFBundleIdentifier)" || id=mockingjay.app
  LSUIELEMENT=1 SIGN_IDENTITY="$(installed_identity)" \
    "$source/scripts/make-app.sh" MockingJay "$id" MockingJay >>"$log" 2>&1 \
    || fail "The newest version could not be built. Your installed app has not been changed."
  check_signature
}

# macOS ties permissions to this requirement. An app that does not meet it has to be allowed again.
check_signature() {
  local old
  old="$(requirement "$app")"
  if [ "${ALLOW_NEW_SIGNATURE:-0}" = 1 ] || [ ! -d "$app" ]; then return; fi
  case "$old" in
    ""|cdhash*)
      # The installed app has no certificate, so moving to one costs its permissions once and then never again.
      case "$(requirement "$built")" in
        ""|cdhash*) fail "There is no signing certificate on this Mac, so macOS would forget the app's permissions. In Xcode, open Settings > Accounts > Manage Certificates and add Apple Development. Then try again." ;;
      esac
      step "This version has a certificate and the installed one does not, so allow its permissions once more" ;;
    *)
      codesign --verify -R "=$old" "$built" >>"$log" 2>&1 \
        || fail "The new version is signed with a different certificate, so macOS would forget the app's permissions. Your installed app has not been changed." ;;
  esac
}

# Asks politely, so that the app saves its work and shuts its models down properly.
ask_to_quit() {
  osascript -l JavaScript - "$(plist_value "$app" CFBundleIdentifier)" >>"$log" 2>&1 <<'JS'
ObjC.import("AppKit")
function run(argv) {
  const apps = $.NSRunningApplication.runningApplicationsWithBundleIdentifier(argv[0])
  for (let i = 0; i < apps.count; i++) apps.objectAtIndex(i).terminate
}
JS
}

open_app() { open "$app" --args "$@" >>"$log" 2>&1; }

# macOS checks a new app before its first start, which can take a while, so only closing counts as
# a fault straight away.
stays_open() {
  local waited=0 second
  until is_running; do
    waited=$((waited + 1))
    if [ $waited -gt 60 ]; then echo "It did not start within a minute." >>"$log"; return 1; fi
    sleep 1
  done
  echo "It started after about $waited seconds." >>"$log"
  for second in 1 2 3 4 5 6 7 8; do
    sleep 1
    if ! is_running; then echo "It closed after about $second seconds." >>"$log"; return 1; fi
  done
}

install() {
  [ -d "$built" ] || fail "There is no new version ready. Run the update again."
  step "Swapping the app"
  if is_running; then
    ask_to_quit
    local tries=0
    while is_running; do
      tries=$((tries + 1))
      [ $tries -le 60 ] || fail "MockingJay did not close, so it was not changed. Quit it and try again."
      sleep 0.5
    done
  fi

  rm -rf "$work/previous" && mkdir -p "$work/previous"
  if [ -d "$app" ] && ! mv "$app" "$previous" 2>>"$log"; then
    open_app
    fail "macOS did not allow the app to be replaced. In System Settings > Privacy & Security > App Management, allow the app you ran this from. Then try again."
  fi
  if ! mv "$built" "$app" 2>>"$log"; then
    put_back "The new version could not be put in Applications."
  fi

  step "Opening the new version"
  open_app
  stays_open || put_back "The new version did not open properly."
  step "Updated"
}

put_back() {
  if [ ! -d "$previous" ]; then fail "$1"; fi
  rm -rf "$app"
  mv "$previous" "$app" 2>>"$log" || fail "$1 The previous version is in $work/previous."
  # Written first, because the app shows it as soon as it opens.
  echo "!! $1 The previous version is back." >>"$log"
  open_app --update-failed
  echo "$1 The previous version is back." >&2
  echo "Details: $log" >&2
  exit 1
}

# Everything is inside functions, so the script is read in full before the app that holds it is moved.
main() {
  if [ "$(uname)" != Darwin ]; then echo "This script only works on a Mac." >&2; exit 1; fi
  mkdir -p "$work" "$(dirname "$log")"
  # Kept out of the log, which belongs to the update that is running.
  if ! shlock -f "$work/lock" -p $$; then echo "An update is already running. Try again in a few minutes." >&2; exit 4; fi
  trap 'rm -f "$work/lock"' EXIT
  case "${1:-all}" in
    prepare) : >"$log"; prepare ;;
    install) install ;;
    all) : >"$log"; prepare && install ;;
    *) echo "Use prepare, install or nothing." >&2; exit 64 ;;
  esac
}
main "$@"; exit
