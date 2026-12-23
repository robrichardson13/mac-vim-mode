#!/usr/bin/env bash
# Build vim-mode[-<feature>].app from this checkout, install it in ~/Applications and relaunch it
# in the background. Never run it from the checkout: deleting a running app's bundle can freeze input.
# Usage: rebuild.sh [--no-launch]
set -euo pipefail
trap 'echo "rebuild.sh: line $LINENO failed: $BASH_COMMAND" >&2' ERR

if [ $# -gt 1 ] || { [ $# -eq 1 ] && [ "$1" != "--no-launch" ]; }; then
  echo "usage: rebuild.sh [--no-launch]" >&2
  exit 64
fi

cd "$(git rev-parse --show-toplevel)"

feature=$(cat .vim-mode-feature 2>/dev/null || true)
# A leaked suffix in the canonical checkout would give the main build a throwaway identity.
if [ "$(git rev-parse --git-dir)" = "$(git rev-parse --git-common-dir)" ] && [ -n "$feature" ]; then
  echo "canonical checkout: ignoring leaked .vim-mode-feature ($feature)"
  feature=""
fi

# Without a suffix a worktree would take over the main build's name, bundle ID and running app.
if [ "$(git rev-parse --git-dir)" != "$(git rev-parse --git-common-dir)" ] && [ -z "$feature" ]; then
  echo "worktree has no .vim-mode-feature: nib's setup hook writes it, or write a suffix there yourself" >&2
  exit 1
fi

APP="vim-mode${feature:+-$feature}"
BUNDLE_ID="io.robrichardson.vim-mode${feature:+.$feature}"
BUNDLE=".build/staging/$APP.app"
INSTALLED="$HOME/Applications/$APP.app"
RUNNING="/$APP\.app/Contents/MacOS/$APP( |\$)"
LOG=".build/rebuild-$APP.log"
mkdir -p .build

echo "building ${APP}…"
if ! swift build -c release --product vim-mode > "$LOG" 2>&1; then
  grep -E 'error:' "$LOG" | tail -30 || true
  echo "build failed: full log $LOG"
  exit 1
fi

rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/Contents/MacOS"
cp .build/release/vim-mode "$BUNDLE/Contents/MacOS/$APP"
cat > "$BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>$APP</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleName</key><string>$APP</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST
codesign --force --sign - --identifier "$BUNDLE_ID" "$BUNDLE" 2>> "$LOG"

pkill -f "$RUNNING" || true
for _ in $(seq 50); do pgrep -f "$RUNNING" >/dev/null || break; sleep 0.1; done
if pgrep -f "$RUNNING" >/dev/null; then
  echo "$APP won't quit, so $INSTALLED was left alone: quit it and run this again" >&2
  exit 1
fi

mkdir -p "$(dirname "$INSTALLED")"
rm -rf "$INSTALLED"
mv "$BUNDLE" "$INSTALLED"
echo "installed $INSTALLED ($BUNDLE_ID)"

[ "${1:-}" = "--no-launch" ] && exit 0
# Background: agents rebuild to check their work, and a plain open takes Rob's focus.
# Retried because open fails with -600 for a moment after the old process has gone.
for _ in $(seq 10); do open -g "$INSTALLED" 2>/dev/null && break; sleep 0.3; done
pgrep -f "$RUNNING" >/dev/null || open -g "$INSTALLED"
echo "relaunched $APP"
