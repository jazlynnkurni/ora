#!/bin/zsh
# Builds Ora on this Mac, installs it in ~/Applications and opens it.
# VIBE_URL overrides the website; VIBE_DEST and VIBE_NO_OPEN are for testing.
set -e
HERE="${0:A:h:h}"
[[ "$(uname)" == "Darwin" ]] || { echo "NOT_A_MAC"; exit 1; }
xcode-select -p >/dev/null 2>&1 && command -v swift >/dev/null 2>&1 || { echo "NEEDS_XCODE_TOOLS"; exit 2; }
URL="${VIBE_URL:-$(cat "$HERE/site-url" 2>/dev/null || echo https://ora-aura.vercel.app)}"
DEST="${VIBE_DEST:-$HOME/Applications}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cp -R "$HERE/app/." "$WORK/"
cd "$WORK"
swift build -c release 2>&1 | tail -3

APP="$DEST/Ora.app"
mkdir -p "$DEST"
[[ -n "$VIBE_NO_OPEN" ]] || pkill -f "Ora.app/Contents/MacOS/VibeNotch" 2>/dev/null || true
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/VibeNotch "$APP/Contents/MacOS/VibeNotch"
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null 2>&1

if [[ -z "$VIBE_NO_OPEN" ]]; then
  defaults write com.jazlynnkurni.ora url "$URL"
  open "$APP"
fi
echo "INSTALLED $APP"
