#!/bin/bash
# Prepare a universal iPhone/iPad archive. Never upload or submit automatically.
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:---unsigned}"
case "$mode" in --unsigned|--signed) ;; *) echo 'Usage: bash Scripts/app-store-ios.sh [--unsigned|--signed] [output-directory]' >&2; exit 2;; esac
result_dir="${2:-$PWD/build/app-store}"
mkdir -p "$result_dir"
result_dir="$(cd "$result_dir" && pwd)"
archive="$result_dir/dWalkScan.xcarchive"
if [ -e "$archive" ]; then echo 'Archive already exists. Choose a new output directory to preserve it.' >&2; exit 1; fi
xcodegen generate > "$result_dir/generate.log" 2>&1
xcodebuild -version > "$result_dir/toolchain.txt"
xcrun --sdk iphoneos --show-sdk-version >> "$result_dir/toolchain.txt"
git rev-parse HEAD > "$result_dir/commit.txt"
git status --short > "$result_dir/working-tree.txt"
signing=(CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO)
if [ "$mode" = --signed ]; then
  : "${APP_STORE_TEAM_ID:?Set APP_STORE_TEAM_ID to your enrolled Apple Developer team ID.}"
  signing=("DEVELOPMENT_TEAM=$APP_STORE_TEAM_ID")
fi
xcodebuild archive -project RoomScanner.xcodeproj -scheme RoomScannerAppStore \
  -configuration Release-AppStore -destination 'generic/platform=iOS' \
  -archivePath "$archive" -disableAutomaticPackageResolution -skipPackageUpdates \
  "${signing[@]}" > "$result_dir/archive.log" 2>&1
python3 Scripts/check_app_store_archive.py "$archive" > "$result_dir/archive-check.json"
if [ "$mode" = --unsigned ]; then
  echo 'Unsigned archive verified. Not installable or uploadable. Distribution signing still requires approved enrollment.'
else
  python3 - "$APP_STORE_TEAM_ID" "$result_dir/ExportOptions.plist" <<'PY'
import plistlib,sys
with open(sys.argv[2], 'wb') as stream:
    plistlib.dump({'method':'app-store-connect','destination':'export','signingStyle':'automatic',
                  'teamID':sys.argv[1],'manageAppVersionAndBuildNumber':False,'uploadSymbols':True},stream)
PY
  xcodebuild -exportArchive -archivePath "$archive" -exportPath "$result_dir/ipa" \
    -exportOptionsPlist "$result_dir/ExportOptions.plist" > "$result_dir/export.log" 2>&1
  echo 'Distribution export prepared locally. Validate in Xcode Organizer before uploading; nothing was uploaded.'
fi
