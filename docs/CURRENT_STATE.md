# Current inspected state — 11 December 2026

Initial Step 0 inventory for the expanded goal. Source inspection proves code
exists; it does not prove complete behavior. This is not an exhaustive audit.
Read assembly/GOAL_AMENDMENT_2026-12-11.md and the dated Mac continuation.

## Build and module boundaries

project.yml defines iOS 18/macOS 15 minimums and Swift language mode 5.9, with
GoogleSignIn and macOS Sparkle dependencies. RoomScanner/ and RoomScannerTests/
feed the app/XCTest targets. Packages/GeometryKit/Package.swift now defines the
first local reusable product and is linked into both app targets. Its 22
standalone geometry/public-API/legacy-wire tests passed on Mac. Full Mac integration regression passed 932 tests (2 skipped, zero failures);
iPhone signed build 3194 passed and installed in place. The final iOS suite
passed 956 tests (2 skipped, zero failures). Linux execution remains unverified;
the broader package architecture remains unfinished.

Domain/Geometry.swift now aliases/re-exports public package geometry/transform
types and retains Apple simd matrix helpers only. GeometryKit uses Foundation
and standard Swift SIMD values without the Apple simd module. Assembly code such
as ProjectLayoutRevision.swift uses Foundation. The whole domain is not yet a
tested portable SwiftPM boundary. Export/PlanRenderer.swift imports CoreGraphics,
CoreText, ImageIO and UniformTypeIdentifiers; it belongs behind a platform adapter,
not unchanged in a portable renderer package.

## Scan pipeline

Scan/RoomCaptureViewRepresentable.swift hosts native RoomCaptureView;
ScanCoordinator.swift constructs it with the coordinator's ARSession, preserves
native final processing and feeds captured rooms into StructureBuilder on Finish.
It uses RoomBuilder for final/recovery processing. Tint assignment exists;
native outline recolouring is unproven. TechnicalRoom capture remains a separate
engine. Neither is to be replaced during non-scanner package extraction.

## Model, derived edits and storage

House/room geometry and transforms feed assembly code, plan views and exporters.
Domain/Assembly/ProjectLayoutRevision.swift is a schemaVersion 1 derived snapshot
with floors, stable identities, retained sources and validation. The layout store
uses layout-revisions.json, accepted revision/history and stale-revision checks;
backup paths are checked. Storage/RoomPackage.swift, HousePackage.swift and
TechnicalRoomPackage.swift remain separate native package implementations.
Review and measurement companions are independent; their approved contracts are
under assembly/. Full schema/migration enumeration remains an audit task.

Domain/Assembly contains supported rigid matching/joint fitting, endpoint repair,
boundary splitting/joining, opening-host repair, wall thickness review, field
constraints, observed envelopes/dormers/stairs and measurement/review data. Source
existence alone does not establish robust arbitrary scan reconstruction. Existing
accepted revision/Undo and separate operations are not yet one portable typed
command layer with full replay/redo.

## Export and UI

Export/Projects contains accepted-layout drawing sets, OBJ, binary native USD,
IFC integration and ZIP/manifest coordination. Export/Revit also serves existing
technical workflows; the new portable architectural IFC boundary must preserve
their separation. The latest strict native USD evidence/older-runtime limitation
is in assembly/USD_EXPORT_CONFORMANCE.md, not the historic architecture overview.

UI/Projects includes floor assembly/review/measurement/share editors;
RoomAlignmentView.swift now contains a display-only zoom/pan corner picker.
The app also has existing house/Technik/Studio/settings/photo and Mac menu flows.
No complete non-LiDAR manual drawing or bounded local assistant workflow was
established by this inspection; their integration remains to be implemented and
verified. Native current styling must be preserved.

## Verification scope and known weaknesses

Latest combined iOS focused log: /tmp/dwalk-20261211-picker-adjustment-ios.log,
35 tests, zero failures, TEST SUCCEEDED. Equivalent Mac groups: 26 + 9 passed.
Earlier full suites passed 924 Mac and 945 iOS tests, two skipped in each; those
preceded the latest delta. See PROGRESS.md for exact log scope. The final full iOS rerun passed 956 tests (2 skipped, zero failures), and final
Mac shared-path checks passed 52. The expanded backlog has not passed; the dirty
worktree is not a committed release. See PROGRESS.md for scoped local commits.

Open: original native house/attic replay, general noisy topology/reconstruction,
physical scan/measurement/gesture/transfer gates, reusable packages, common typed
commands, comprehensive cleanup and manual drawing, local AI and genuine DWG
options. No certified/DIN/physical-accuracy claim is established.


Latest follow-up verified 11 December: public saved-house exports now freeze
accepted geometry/evidence, generate accepted USDZ and stage safe replacement;
paired layout/measurement coordination removes the reproduced nested-coordinator
deadlock. Gallery disposal cancels stale callbacks. Full current-worktree checks:
Mac 940 / iOS 964 tests, two skipped in each, zero failures. Log prefix
/tmp/dwalk-20261211-export-storage-full-. Public-route synthetic USDZ also passed
independent geometry and 30 strict OpenUSD validators. These are not field accuracy
or gesture acceptance. Installed 3194 predates this follow-up; see PROGRESS.md.


## Installation checkpoint — 11 December, build 3195

Signed iPhone build and in-place installation succeeded. App inventory confirms
io.github.itsmebablu.dwalkscan.t1 at 3195 and separate localtest/v1 still at 1.
No uninstall/reset/push. Launch was refused by the locked phone, not observed as
an app crash. Physical launch, gallery feel, scanning and thickness accuracy remain
unverified. Logs: /tmp/dwalk-20261211-export-storage-iphone-build.log,
/tmp/dwalk-20261211-export-storage-install.log,
/tmp/dwalk-20261211-export-storage-apps.json and
/tmp/dwalk-20261211-export-storage-launch.log.

Local follow-up commits: 1f83bc7 gallery lifecycle, 1636abc library accepted thickness.
The full tested worktree contains additional uncommitted approved goal changes;
3195 is not a clean-release claim for either SHA. Mac 940 / iOS 964 tests passed
(two skipped each), and synthetic public-route USDZ passed independent geometry
and 30 strict OpenUSD validators. The full goal remains unfinished.


## 11 December — native evidence recovered and thickness evidence fixes

Read-only phone access now works. Copied 25 house packages / 342 files /
24,504,713 bytes and two Technik packages / 20 files / 17,106,667 bytes into
/tmp/dwalk-20261211-native-replay (0700). No private data entered the repo or was
uploaded. Phone house inventory before/after copying had zero file-size/time
differences. Local baseline-manifest.json and technik-baseline-manifest.json hold
SHA-256 hashes. Source copy commands did not modify the device. Source availability
blocker is resolved for these packages; actual field accuracy is not established.

HousePackageTests.testPrivateNativeHouseReplayPreservesCapturedEvidence uses
DWALK_NATIVE_HOUSE_REPLAY to run the real readers/migrations on disposable copies.
It checks captured/source/companion hashes, original snapshot preservation and
deterministic builder output. No fixture path -> explicit skip, never a native
acceptance pass. The first run exposed a test path-canonicalization error between
/var and /private/var; canonical component-relative paths fixed it without relaxing
the root-derived-file exception. Final real-corpus run passed all 25 packages:
/tmp/dwalk-20261211-native-house-replay-fixed-mac.log. Private report:
/tmp/dwalk-20261211-native-replay/replay-report.json.

Native replay confirms the December combined-area case still rebuilds to two
regions while the November reference scan rebuilds to four. Loading success is
not room-topology acceptance. Next: trace the connected observed divider network
(including doorway thresholds/T-junctions) rather than inventing walls from names
or increasing a gap threshold. Confirm the private Technik archive's actual mesh
contents before claiming attic reconstruction can be replayed.

SharedWallEstimator fixes, all regression-first: symmetric candidate bounds
restore unequal overlapping faces regardless of enumeration; no cross-storey
pairs; accepted overhead/column exclusions share architectural rendering policy;
visible wrong-side/crossing samples invalidate the estimate rather than retaining
the convenient half. Candidate bounds use the existing <2 m model range, not a
50 cm construction preset. Registered synthetic 60 cm cases are rotation tested.
No storage schema, dependency, preset measurement or locked value changed.
33 Mac and 33 iOS focused checks passed, zero failures:
/tmp/dwalk-20261211-thickness-evidence-final-mac.log and
/tmp/dwalk-20261211-thickness-evidence-final-ios.log. Actual failures remain logged
in thickness-evidence-before-mac.log and thickness-crossing-before-mac.log.
These estimates still require independent registration and explicit acceptance;
residuals are not physical accuracy. Latest estimator fixes are not installed.
Phone remains on 3196 for the user's review; no push/reset/reinstall.


## Build 3197 — reject assumed thickness dimensions

User physically reported every wall still showing 100 mm in 3196. Inspection of
the actual saved corpus explains it: 440 stored wall widths all equal 0.1 m with
no provenance; 417 original wall surface depths are zero; accepted journals have
zero thickness records. Private evidence: native-replay/thickness-source-audit.json.
These widths were drawing fallbacks, not measurements. Do not claim automatic
wall-thickness acquisition is fixed or change the default to another guessed size.

RoomMeasurements.supportedThickness now centralizes measurement eligibility.
WallThicknessDimension requires a matching explicitly supported source wall; raw
legacy values, nil/assumed/unknown sources do not produce numeric thickness labels.
Explicit entered/estimated values equal to 100 mm remain valid and are tested.
No raw scan geometry or persisted source value is rewritten by this display policy.
Automatic opposing-face/reveal evidence integration remains unfinished; single
visible wall faces cannot establish physical thickness.

59 focused Mac and 59 iOS checks passed, zero failures:
/tmp/dwalk-20261211-no-assumed-thickness-mac.log and
/tmp/dwalk-20261211-no-assumed-thickness-ios.log. Signed build/install succeeded;
phone inventory confirms t1 at 3197 and v1/localtest still at 1. Launch succeeded
without terminating an existing process. Logs: no-assumed-thickness-iphone-build.log,
no-assumed-thickness-install.log, no-assumed-thickness-apps.json and
no-assumed-thickness-launch.log under /tmp/dwalk-20261211-. No reset/push.
3197 contains the current estimator evidence fixes as well as the numeric filter;
prior statements that those fixes are uninstalled are superseded. User field
accuracy/interaction acceptance and the full goal remain open.

Private native source recovery also includes 15 Studio JSON designs / 491,074
bytes, inventory-checked and hashed in studio-baseline-manifest.json. The project
index has seven projects and 42 unique local references: 25 houses, two Technik,
14 House designs and one Technik design. All these source categories are copied
locally; complete native project/export replay is still to be implemented/verified.
Keep private snapshots outside git; the optional replay test checkpoint is faa15db.
