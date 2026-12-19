#!/bin/bash
# Builds Trip HQ and uploads it to TestFlight. Run from ios/.
set -euo pipefail
out=$(mktemp -d)
xcodebuild archive -quiet -project TripHQ.xcodeproj -scheme TripHQ -destination 'generic/platform=iOS' \
  -archivePath "$out/TripHQ.xcarchive" -allowProvisioningUpdates
xcodebuild -exportArchive -archivePath "$out/TripHQ.xcarchive" -exportPath "$out/export" \
  -exportOptionsPlist tools/ExportOptions.plist -allowProvisioningUpdates
