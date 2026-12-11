# Active product and assembly goal progress

Updated 11 December 2026. Read docs/assembly/CONTINUE_ON_OTHER_DEVICE.md,
GOAL_AMENDMENT_2026-12-11.md and the dated Mac continuation before historic notes.
The full goal is unfinished. The latest user request authorizes an in-place iPhone
installation; pushing remains unauthorized.

## Latest user fixes and installed build 3194

User reported thickness and photo swipe problems. Saved-house Adjust Plan now
retains thickness/locks and stale-revision protection; House view/Studio/export
use the accepted architectural overlay. Native iOS photo paging owns page swipes
and yields to zoomed image panning. A missing scene manifest uncovered by the
full iOS suite is fixed in project.yml; the failed checks were not skipped.
76 hosted-scene checks and 40 final targeted photo/thickness checks passed.
Full iOS rerun is /tmp/dwalk-20261211-photo-thickness-full-ios.log (result pending
at this entry). Hardware build 3194 installed; app inventory confirms 3194 and
preserved v1. Launch again refused by locked phone. Physical feel/accuracy unproven.

## Installation confirmed — later 11 December retry

CoreDevice successfully installed build 3193 in place. A fresh installed-app
inventory confirms t1 at 3193 and separate localtest/v1 still at version 1.
Installation log: /tmp/dwalk-20261211-geometrykit-install-retry.log;
confirmation: /tmp/dwalk-20261211-iphone-apps-confirmed.json. Automatic launch was
refused because the phone was locked; app startup/field behavior is not verified.
No uninstall, reset or push. Earlier timeout below remains historical evidence.

## Latest geometry extraction and install attempt

GeometryKit now supplies the app's geometry and rigid transforms through a local
SwiftPM product: 22 standalone tests passed; the full Mac suite passed 932 tests,
2 skipped, zero failures. Signed iPhone build 3193 succeeded with the existing
io.github.itsmebablu.dwalkscan.t1 identity. Logs:
/tmp/dwalk-20261211-geometrykit-final-swift-test.log,
/tmp/dwalk-20261211-geometrykit-full-mac-fixed.log,
/tmp/dwalk-20261211-geometrykit-iphone-signed.log.

Installation was attempted at the user's request but timed out after the device
connection dropped. A fresh inventory reports the phone unavailable; installed
version could not be rechecked. Do not claim build 3193 installed. No uninstall,
data reset, v1 modification or push was performed. Full iOS simulator regression
for the geometry extraction is still pending. Linux/old-toolchain tests remain
unverified. Initial sandbox module-cache failure, independent-fixture compile
failure and app operator-import compile failure were fixed; failed logs retained.

## Done and checked within the stated scope

- Product prompt retained verbatim; new requirements/conflicts adopted in the
  goal amendment and linked from the existing goal entry point.
- Close-corner picker display math, conservative matching, joint placement,
  floor assembly, deterministic endpoint repairs, boundary and opening-host
  checks: 35 focused Mac checks (26 + 9) and 35 combined iOS checks passed.
  Logs: /tmp/dwalk-20261211-close-corners-mac.log,
  /tmp/dwalk-20261211-stable-adjustment-mac.log,
  /tmp/dwalk-20261211-picker-adjustment-ios.log.
- Earlier full suites: Mac 924 / iOS 945 tests, two skipped in each, no failures.
  These preceded the latest picker/endpoint delta; not final full-goal proof.
- Hardware build passed before the last Foundation-only endpoint refinement:
  /tmp/dwalk-20261211-close-corners-iphone-build.log. No phone installation.
- Locale audit: 2266 keys, no missing German/unextracted literals; diff check
  passed at the code checkpoint. These are not physical gesture verification.

## Implemented but device acceptance remains open

- Native capture/loop display/double-tap and save recovery; actual outline tint
  capability remains unproven, not merely a missing test result.
- Assembly/Adjust Plan/measurement companions and accepted-revision exporters,
  as scoped in docs/assembly/MAC_CONTINUATION_2026-12-09.md. Synthetic reader
  results do not prove arbitrary actual house/attic reconstruction.
- Picker pinch/pan/scroll ownership, photos, interrupted measurement sessions,
  field comparison and cross-device transfer need physical checks.

## Remaining

- Step 0 is an initial inspected inventory, not an exhaustive audit. Complete
  docs/GAP_ANALYSIS.md with stronger implementation and acceptance evidence.
- Real native house/attic replay, general noisy topology/dormers/stairs and all
  original gates; source-package folder path remains unavailable.
- Finish remaining SwiftPM engines/consumer integration and shared typed command
  layer; GeometryKit is the first extracted product, not the whole architecture.
- Full configurable cleanup/reference-mode thickness/junction/property corpus.
- Supported stair/beam detection metadata and measured fixture precision/recall.
- Configurable headroom zones/sections, expanded constraints/undo/redo, export
  independent-reader/CI acceptance and every discovered schema migration.
- Complete non-LiDAR manual drawing workflow and optional local AI assistant.
- DWG options verification/hook, exact README verification inventory, scoped
  review/local commits of accumulated code, then remaining physical gates.

Details and file evidence: docs/CURRENT_STATE.md, docs/GAP_ANALYSIS.md,
docs/ENGINE_ARCHITECTURE.md, docs/DEVICE_TESTS.md and BLOCKERS.md.


Final iOS rerun for build 3194: 956 tests, 2 skipped, zero failures,
TEST SUCCEEDED, exit 0, /tmp/dwalk-20261211-photo-thickness-full-ios.log.
This supersedes the earlier missing-scene failure, not its retained failure log.
Installed-app confirmation: /tmp/dwalk-20261211-photo-thickness-apps.json.
Launch was refused because the phone was locked; physical feel/accuracy unverified.


Final Mac shared-path verification passed 52 tests, zero failures,
/tmp/dwalk-20261211-photo-thickness-mac.log. All Xcode jobs are terminal.
Local code checkpoints: f9fd570 (GeometryKit + generated scene support) and
87d1ff0 (native paging + saved thickness). Tests used the complete existing dirty
worktree; these are not claims of a clean-checkout full-goal release at either SHA.
Earlier unrelated goal changes remain preserved/uncommitted; no push. Build 3194
contains the tested worktree, not just these two scoped commits. Physical swipe
feel, scanner accuracy and original house/attic replay remain acceptance gaps.
