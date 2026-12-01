# dWalkScan App Store handoff — 1 December 2026

Status: **local preparation only; not ready for submission**. App name remains
dWalkScan. English/German metadata and keywords are staged. No upload, submission,
signing, paid enrollment, public hosting or physical acceptance happened here.

## 1. Membership and identifiers

- Wait for Apple Developer Program membership activation after enrolling. Payment
  alone is not evidence that the account is ready to distribute.
- In Certificates, Identifiers & Profiles, register/verify App ID
  `io.github.itsmebablu.dwalkscan`, enable its iCloud Documents capability and
  register/associate `iCloud.io.github.itsmebablu.dwalkscan` with that team.
- Add the enrolled account in Xcode → Settings → Accounts. Choose its team for
  the production configuration. Keep secrets and signing material out of Git.
- In App Store Connect → My Apps → + → New App, create the iOS app named
  dWalkScan with the production bundle ID, primary language and your chosen SKU.
  Verify that marketing version 1.0.0/build 1 is unused before uploading. If it is
  used, update the version/build in project.yml and submission.json together.

## 2. Mac checks and release build

Install/select full Xcode 26 or later with iOS/iPadOS SDK 26 or later; install
XcodeGen and Node. The deployment target remains iOS/iPadOS 18. Run the existing
full-log harness in runChecks.md: regenerate, then the **full RoomScanner and
RoomScannerMac test schemes**. The latest Bin/transfer/default tests are unrun on
Windows. Fix failures and record the actual commit/working tree, tools and logs.

Portable release checks:

```bash
python3 Scripts/test_app_store_metadata.py
python3 Scripts/test_app_store_archive.py
python3 Scripts/check_app_store_metadata.py
node --test Scripts/test_json_unique_keys.js Scripts/test_ui_phase0.js Scripts/test_design_system.js
node Scripts/audit_localization.js --strict
node Scripts/audit_styles.js
```

Archive to a new directory (preserve previous evidence):

```bash
bash Scripts/app-store-ios.sh --unsigned "$PWD/build/store-unsigned-$(date +%Y%m%d-%H%M%S)"
APP_STORE_TEAM_ID=YOUR_ACTIVATED_TEAM_ID bash Scripts/app-store-ios.sh --signed "$PWD/build/store-signed-$(date +%Y%m%d-%H%M%S)"
```

The unsigned archive is for structural preflight and cannot be submitted or
installed. Signed export needs actual production distribution provisioning. The
script does not upload, create identifiers or approve provisioning. Inspect
generate.log, packages.log, archive.log, Archive.xcresult, archive-check.json,
toolchain.txt and (signed path) export.log. An offline preflight pass is not Apple
validation. Open the signed archive in Xcode Organizer → Validate App, then use
Distribute App → App Store Connect → Upload when you authorize uploading.

The App Store build deliberately keeps Google sign-in/online AI unavailable and
contains no personal service configuration. The core app works without login.
Do not enable those integrations without a separate privacy/backend review.

## 3. Physical acceptance and recovery — device validation pending

- Test the production-signed/TestFlight build on LiDAR iPhone and iPad: Camera
  denial/grant, capture, interruptions, save/reopen, large-room memory, House and
  Technik isolation, photos/audio, Studio back/save/reset and exports.
- Test new icon, iPad landscape/resize, System light/dark/language, Reduce Motion,
  VoiceOver, full-width iPhone cards/grid iPad defaults and preserved preferences.
- Test iCloud with the enrolled team's actual entitlements and provisioned
  production container. Local testing cannot prove cloud provisioning.
- Follow the whole-project AirDrop and Bin checklist in runChecks.md. All native
  packages, photos/audio and editable Studio sources must survive transfer.
- **Release gate:** multi-file transfer publication uses a restart recovery journal.
  The new byte-checked rollback/conflict tests are unrun on Apple platforms; add
  restart/fault evidence before marking airDropAndRecovery verified. Do not ignore
  orphaned assets, remove originals or silently disable sharing to clear a gate.
- Back up the existing `.t1`/local-test app before changing installations. Different
  bundle IDs have separate sandboxes; the store app does not inherit local files.

## 4. Screenshots, public pages and listing

Generate actual UI screenshots on the Mac:

```bash
node Scripts/capture_ui_screenshots.mjs --app-store
```

This uses disposable iPhone Pro Max/iPad Pro 13-inch simulators, synthetic demo
data and the App Store presentation guard. It keeps DEBUG only for the fixture
navigation harness; it is not the final archive or evidence of live LiDAR behavior.
Inspect the images before uploading. Verify current accepted screenshot dimensions
in App Store Connect; provide accurate additional plan/3D screens if desired.
Do not use the earlier illustrative UI mockups as final app screenshots.

Publish legal/privacy.html and legal/support.html at real public HTTPS URLs.
Verify both without signing in; add their URLs to submission.json and App Store
Connect. Staged HTML is not hosted automatically. Review the privacy policy against
the actual signed build/SDK privacy report. Privacy and support links are required.

Copy en-US/ and de-DE/ metadata into their localizations. Keep dWalkScan as the
name; keywords are 89 bytes (English) and 88 bytes (German). Confirm the support
email, review contact telephone, categories, price and territories. Complete the
current age-rating questionnaire, encryption/export compliance, EU trader status
and App Privacy questions using actual behavior. Do not infer “Data Not Collected”
from a blank application manifest; linked SDK declarations also need review.

## 5. TestFlight and manual submission

- Wait for the uploaded build to finish processing in App Store Connect. Resolve
  validation/processing issues, complete beta information and invite testers.
- Check the real TestFlight install and all relevant device cases above. Fill each
  release-gates.json status with verified + a nonempty evidence reference only
  after doing the work. Reset affected gates after further code/metadata changes.
- Run `python3 Scripts/check_app_store_metadata.py --require-ready`; this checks
  local checklist completeness, not remote Apple account state or approval.
- Select the tested build, upload current screenshots, finish the required store
  fields and review-notes.md, and choose manual release. Review all materials before
  Add for Review → Submit to App Review. Apple approval is a separate outcome.

## Mac continuation prompt

> Prepare the current dWalkScan working tree for App Store release. Read
> release/app-store/SUBMISSION_CHECKLIST.md, release-gates.json and runChecks.md.
> Preserve every existing local change, name and native file format. Run XcodeGen,
> both full test schemes, release-tool tests, the production archive preflight and
> App Store screenshot capture. Fix verified failures locally; run and extend the
> interrupted-import journal recovery tests. Record actual logs and device
> evidence; leave unavailable checks pending. Membership/public URLs must be
> verified, not assumed. No new dependencies, secrets in Git, upload or submission
> without my instruction. Give me the remaining exact App Store Connect actions.

Official references checked on 1 December 2026:

- https://developer.apple.com/news/upcoming-requirements/?id=04282026a
- https://developer.apple.com/app-store/review/guidelines/
- https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/
- https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds
