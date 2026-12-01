# dWalkScan — iPhone and iPad App Store preparation

This folder is a local submission package, not an uploaded/approved release.

## Readiness — 1 December 2026

**Not ready to submit.** Membership is not active/verified yet (the owner plans
to enroll this evening). Current local Swift changes have not been built on this
Windows host. `release-gates.json` records the remaining checks; do not mark a gate
verified without an actual evidence reference. Public policy/support URLs are
still unset. Read `SUBMISSION_CHECKLIST.md` for the Mac/device/Connect steps.

Run the portable listing check:

```
python3 Scripts/check_app_store_metadata.py
python3 Scripts/check_app_store_metadata.py --require-ready
```

The first checks listing content and reports remaining gates. The second exits
nonzero while release gates or public URLs are missing. Neither command builds,
signs, uploads, tests a device, checks live URLs or certifies Apple's approval.

## Production build

`RoomScannerAppStore` archives with `Release-AppStore`, production bundle `io.github.itsmebablu.dwalkscan`, both device families, iOS/iPadOS 18+, release symbols and the iCloud document entitlements. `Config/AppStore.xcconfig` does not import personal signing or Google configuration. Current local/debug and Release-Local identities remain separate. The supplied logo now supplies the opaque 1024×1024 iOS app icon; Settings/About's image is unchanged.

Apple currently requires **Xcode 26+ with the iOS/iPadOS 26+ SDK** for uploads.
This is the build toolchain requirement; the app's minimum deployment target
remains iOS/iPadOS 18. The archive script checks the selected toolchain and
explicitly resolves packages before archiving a fresh generated project.

Run from the repository root:

```
bash Scripts/app-store-ios.sh --unsigned /absolute/path/to/new-output
```

The script builds an unsigned device archive, runs offline structure/privacy/assets/symbol checks and retains logs. It never uploads. An unsigned archive is not an installable IPA and cannot be submitted to App Store Connect.

Once Apple approves paid enrollment, register the production App ID and iCloud container with the enrolled team and create the matching App Store Connect record. Then, with distribution signing available:

```
APP_STORE_TEAM_ID=YOUR_ENROLLED_TEAM_ID bash Scripts/app-store-ios.sh --signed /absolute/path/to/new-output
```

Team IDs are identifiers, not passwords. Do not put Apple passwords, private keys or App Store Connect API keys in the repository. The signed path exports locally; it does not create/update provisioning resources or upload automatically. Use Xcode account/provisioning setup and Organizer validation. Verify an available version/build number in App Store Connect before uploading; the local package currently uses 1.0.0 (1).

## Submission contents

- en-US/, de-DE/: name, subtitle, keywords, promotional text, description and release notes within Apple's length limits.
- legal/: staged privacy and support HTML using the owner's supplied email. Publish them at public HTTPS URLs before submission.
- submission.json: proposed metadata and explicit unresolved owner/account fields.
- review-notes.md: hardware, login-free flow, permissions and review instructions.
- privacy-notes.md: privacy questionnaire review; no automatic legal/data-collection attestation.



## Remaining owner / Apple gates

- Complete enrollment and verify membership is active. If “Unable to Continue” remains, use https://developer.apple.com/contact/ (Membership and Account → Program Enrollment).
- Approved membership, production identifiers/capabilities, signing and App Store Connect validation/TestFlight processing.
- Host and verify public privacy/support URLs; review privacy answers and SDK report.
- Choose price/territories/category, complete Apple's current age-rating, export compliance and applicable trader questionnaires, and provide review contact phone.
- Physical LiDAR capture, save/reopen, Studio Back, microphone permissions/audio, iCloud sync and iPad landscape/resize acceptance. Simulator tests do not prove camera tracking, hardware performance or cloud entitlements.
- Review and approve final listing/screenshots/build before submission. Nothing was published or submitted by this task.

The production app has a different sandbox from the currently installed `.t1` test app. Export/backup needed scans and designs from the test app before changing installations, and import the supported files into the production app. Do not delete the test app expecting its local files to appear automatically in the store app.

Apple references:
https://developer.apple.com/app-store/submitting/
https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/
https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance/
https://developer.apple.com/news/upcoming-requirements/?id=04282026a
