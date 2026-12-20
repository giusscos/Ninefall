#!/bin/zsh
# Archives Ninefall and uploads it to App Store Connect (TestFlight).
# Needs: the app record in App Store Connect, and an Xcode account signed in for team MA7MBQ947C.
# Usage: Tools/release.sh           archive + upload
#        Tools/release.sh --archive archive only (no upload)
set -euo pipefail
cd "$(dirname "$0")/.."
ARCHIVE=build/Ninefall.xcarchive
rm -rf "$ARCHIVE"
xcodebuild archive -project Ninefall.xcodeproj -scheme Ninefall -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$ARCHIVE" -allowProvisioningUpdates
echo "Archived: $ARCHIVE"
[[ "${1:-}" == "--archive" ]] && exit 0
# Uploads to App Store Connect; Xcode bumps the build number if it's already taken.
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist Tools/ExportOptions.plist \
  -exportPath build/export -allowProvisioningUpdates
echo "Uploaded. The build shows in TestFlight after processing (usually 5–30 minutes)."
