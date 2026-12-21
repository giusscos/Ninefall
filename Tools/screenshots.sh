#!/bin/zsh
# Captures App Store screenshots on the simulator, then frames them with captions.
# Usage: Tools/screenshots.sh            (iPhone 6.9" and iPad 13")
# Output: AppStore/screenshots/raw/<device>/N.png and AppStore/screenshots/<device>/N.png
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE=com.giusscos.ninefall
DERIVED=${TMPDIR:-/tmp}/ninefall-screens
typeset -A DEVICES
DEVICES=(iphone-6.9 "iPhone 16 Pro Max" ipad-13 "iPad Pro 13-inch (M5)")

for key name in ${(kv)DEVICES}; do
  udid=$(xcrun simctl list devices available | grep -F "$name (" | head -1 | grep -oE '[0-9A-F-]{36}')
  echo "== $name ($udid)"
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 \
    --cellularMode active --cellularBars 4 --wifiBars 3 || true
  xcodebuild build -quiet -project Ninefall.xcodeproj -scheme Ninefall -configuration Debug \
    -destination "id=$udid" -derivedDataPath "$DERIVED" CODE_SIGNING_ALLOWED=NO
  xcrun simctl install "$udid" "$DERIVED/Build/Products/Debug-iphonesimulator/Ninefall.app"
  mkdir -p "AppStore/screenshots/raw/$key"
  for scene in 1 2 3 4; do
    xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null || true
    xcrun simctl launch "$udid" "$BUNDLE" -screenshot "$scene" -AppleLanguages "(en)" -AppleLocale en_US >/dev/null
    sleep 4
    xcrun simctl io "$udid" screenshot "AppStore/screenshots/raw/$key/$scene.png" >/dev/null
    echo "   scene $scene"
  done
  xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null || true
  xcrun simctl status_bar "$udid" clear || true
  xcrun simctl shutdown "$udid" || true
  swift Tools/frame_screenshots.swift "AppStore/screenshots/raw/$key" "AppStore/screenshots/$key"
done
