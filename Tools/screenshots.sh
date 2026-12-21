#!/bin/zsh
# App Store screenshots: captures the -screenshot scenes once, in English, on each simulator,
# then frames them with the caption translated into every store language.
# Output: AppStore/screenshots/raw/<device>/N.png and AppStore/screenshots/<device>/<lang>/N.png
# Usage: [FRAME_ONLY=1] Tools/screenshots.sh [device-key ...]   (default: all devices)
# The iPhone Duo must be closed: its outer screen gives the 1398×2034 portrait size.
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE=com.giusscos.ninefall
DERIVED=${TMPDIR:-/tmp}/ninefall-screens
typeset -A DEVICES DISPLAY
DEVICES=(iphone-6.3 "iPhone 16 Pro" ipad-13 "iPad Pro 13-inch (M5)" duo "iPhone Duo")
DISPLAY=(duo "--display=1")
LANGS=(en it de fr es pt-BR ja ko zh-Hans)
keys=(${@:-iphone-6.3 ipad-13 duo})

for key in $keys; do
  raw="AppStore/screenshots/raw/$key"
  if [[ -z ${FRAME_ONLY:-} ]]; then
    name=${DEVICES[$key]}
    udid=$(xcrun simctl list devices available | grep -F "$name (" | head -1 | grep -oE '[0-9A-F-]{36}')
    echo "== $name ($udid)"
    xcrun simctl boot "$udid" 2>/dev/null || true
    xcrun simctl bootstatus "$udid" -b >/dev/null
    xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 \
      --cellularMode active --cellularBars 4 --wifiBars 3 || true
    xcodebuild build -quiet -project Ninefall.xcodeproj -scheme Ninefall -configuration Debug \
      -destination "id=$udid" -derivedDataPath "$DERIVED" CODE_SIGNING_ALLOWED=NO
    xcrun simctl install "$udid" "$DERIVED/Build/Products/Debug-iphonesimulator/Ninefall.app"
    mkdir -p "$raw"
    xcrun simctl launch "$udid" "$BUNDLE" -screenshot 1 >/dev/null; sleep 6   # warm-up: first launch is slow
    for scene in 1 2 3 4; do
      xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null || true
      xcrun simctl launch "$udid" "$BUNDLE" -screenshot "$scene" -AppleLanguages "(en)" -AppleLocale en_US >/dev/null
      sleep 6
      for try in 1 2 3; do   # the Duo's screen capture sometimes times out
        xcrun simctl io "$udid" screenshot ${DISPLAY[$key]:-} "$raw/$scene.png" >/dev/null 2>&1 && break
        sleep 3
      done
    done
    xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null || true
    xcrun simctl status_bar "$udid" clear || true
  fi
  for lang in $LANGS; do
    swift Tools/frame_screenshots.swift "$raw" "AppStore/screenshots/$key/$lang" "$lang" "${key%%-*}" >/dev/null
  done
  echo "   framed $key in ${#LANGS} languages"
done
