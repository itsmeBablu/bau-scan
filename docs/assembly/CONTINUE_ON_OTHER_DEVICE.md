# Continue bau-scan on another device — 9 December 2026

Repository: https://github.com/itsmeBablu/bau-scan
Destination requested by user: main. Working branch: codex/assembly-completion-20261209.
This checkpoint includes the user's latest UI, naming, photo and export changes
as found in the worktree. Preserve them; do not revert them to earlier screenshots.
No merge/reset/clean is needed to continue. The full assembly goal is UNFINISHED.

## Expanded active goal — 11 December 2026

Read `GOAL_AMENDMENT_2026-12-11.md` and the verbatim
`PRODUCT_BACKLOG_SOURCE_2026-12-11.txt` in this directory before continuing.
The user added the prioritized professional-product backlog to this same running
assembly goal: portable shared engines for future SmartBAU Arch reuse, typed
commands, P0 cleanup/merge/thickness/junctions/structure/storage, P1 attic/manual
constraints/exports/non-LiDAR drawing, P2 DWG options and optional local AI.
Original scope and physical gates remain; no installation or push now. Local
verified-step commits are adopted. Do not replace native scanners or force
room-by-room interruptions. See ../../PROGRESS.md, ../../DECISIONS.md,
../../BLOCKERS.md, ../CURRENT_STATE.md, ../GAP_ANALYSIS.md,
../ENGINE_ARCHITECTURE.md and ../DEVICE_TESTS.md for initial inventory/next work.
Logging a blocker does not mark the full goal complete.


## Get the checkpoint safely

In an existing checkout, inspect `git status --short` first. Preserve any local
changes by committing them on their own branch or making a verified backup.
Do not discard them or force a pull. With a clean main:

```sh
git fetch origin
git switch main
git pull --ff-only origin main
git switch -c codex/assembly-continuation-mac-20261209
```

Verify origin is the user's bau-scan URL above, never the original author's repo.
For a fresh checkout:

```sh
git clone https://github.com/itsmeBablu/bau-scan.git
cd bau-scan
git switch -c codex/assembly-continuation-mac-20261209
```

## Read before editing

1. ARCHITECTURE_EN.md and repository instructions.
2. docs/assembly/ORIGINAL_GOAL.md
3. docs/assembly/LIVE_CAPTURE_REQUIREMENT.md
4. docs/assembly/GOAL_HANDOFF.md
5. docs/assembly/IMPLEMENTATION_STATUS_2026-12-09.md (sections 1–26 and open gates).
6. docs/assembly/V3_COMPARISON_AND_ADOPTION.md
7. docs/assembly/PHASE_9_ELEMENT_CHECKS_PROPOSAL.md
8. docs/assembly/ELEMENT_REVIEW_STORAGE_V1.md
9. docs/assembly/FIELD_PLACEMENT_PROVENANCE_PROPOSAL.md
10. runChecks.md and docs/DEVICE_TEST_CHECKLIST.md

GOAL_HANDOFF contains older checkpoint material below its current section.
Use the dated implementation status and actual files as authoritative. Old Mac
passing totals DO NOT validate this revision. Windows has no Swift/Xcode tools.

## Scope and approvals

Preserve continuous Finish-once RoomPlan capture, original observations, raw scans,
photos/voice/radiators and existing native roomscan/housescan/technicalroom formats.
No global rescaling or automatic application of review geometry. Domain additions
must be Foundation-only; no dependencies without approval. Unknown accuracy stays
nil; capture-derived data is device validation pending. No DIN claim.

Approved separately: optional field-placement provenance in accepted layout
revisions, Phase 9.1 implementation, and independent element-reviews.json storage
and saved-element mapping. These are not blanket approval for unrelated schemas.
Phase 9.1 is partial. Live hints follow later; Inspect requires device testing of
9.1 and 9.2. Do not bypass these gates. Do not mark the overall goal complete when
a build/test subset passes. Verify every requirement independently.

## First work on Mac

Run the full checks in runChecks.md; use installed simulator/device destinations,
one Xcode job at a time, and retain logs/xcresults. Do not reset app data.

```sh
xcodegen generate
mkdir -p .worktrees/verification-20261209
xcodebuild -project RoomScanner.xcodeproj -scheme RoomScannerMac -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO -resultBundlePath .worktrees/verification-20261209/mac.xcresult test > .worktrees/verification-20261209/mac.log 2>&1
xcodebuild -showdestinations -project RoomScanner.xcodeproj -scheme RoomScanner
# Replace <installed simulator> below with an available destination.
xcodebuild -project RoomScanner.xcodeproj -scheme RoomScanner -destination 'platform=iOS Simulator,name=<installed simulator>' CODE_SIGNING_ALLOWED=NO -resultBundlePath .worktrees/verification-20261209/ios.xcresult test > .worktrees/verification-20261209/ios.log 2>&1
xcodebuild -project RoomScanner.xcodeproj -scheme RoomScanner -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build > .worktrees/verification-20261209/ios-build.log 2>&1
```

Check each command's exit code before moving on. Fix actual compiler/test failures,
preserving UI and native formats. Full instructions for optional generated USD
fixtures/OpenUSD and IFC independent readers are in the status document. Those
readers were not run on Windows. Do not add them as app dependencies.

## Remaining implementation and acceptance

- Phase 9.1: tap re-measure/alignment evidence, direct rescan routing, complete
  review action coverage and recovery; current saved-snapshot notes/status/links
  do not measure anything. Live-to-saved mappings remain conservative/unresolved.
- Phase 9.2 bounded hints and 9.3 Inspect remain unstarted/gated.
- General noisy topology, ambiguous room splitting/joining and automatic joint
  matching remain partial; preserve good room dimensions and locked fields.
- Next identified code issue: InclinedOpening.measure checks four corners, but
  not the full rectangular footprint against a concave host notch. Add a pure
  Foundation containment helper and regression tests before claiming supported
  roof-window cuts. This fix was identified but NOT implemented before handoff.
- Noisy/fragmented attic and glass, arbitrary dormers and direct 3D corner dragging
  remain incomplete. Stairs have observed surfaces/voids, not an invented complete
  tread survey. Genuine DWG writer remains unavailable; do not relabel DXF.
- Room labels have bounded collision handling; dimensions/opening/object labels
  and small-room legend still require layout/print review.
- Validate native USDC/USDZ hierarchy, geometry, material/schema, units and world
  bounds using independent OpenUSD; IFC4/IFC2x3 shapes with an independent reader
  and Revit. Text entity counts alone do not prove valid geometry.
- Device: continuous multi-room/stair capture, omitted roof-window-edge readiness,
  later conflict returns orange, partial Finish, interruptions/raw draft recovery,
  big scans, 10-minute FPS/memory/thermal checks and field/laser comparisons.
- Two-device AirDrop: project layouts, notes/audio/photos/radiators and independent
  review companion. Confirm sender bytes unchanged, receiver references local,
  exact or visibly historical/unresolved associations; no silent reassignment.
- User's latest UI changes need native visual/interaction checks on iPhone/iPad/Mac.

Private supplied UG/EG/1OG/2OG scan ZIPs were export-only, not native packages.
They are not committed. See SUPPLIED_EXPORT_REPLAY.md. Ask for originals only if
needed for a specific blocked replay; synthetic tests are not physical evidence.
The two pre-existing dwalkscan-review-8fc16e5 files and Python caches are excluded.

## Current check status

Current Windows checkpoint checks: 10 portable Node tests passed; style audit
found zero findings; strict localization passed with 2,003 keys; diff check passed.
All current Swift additions and tests are UNBUILT/UNRUN on Apple. Re-run portable
checks against this exact checkpoint because user changes followed earlier runs.
Never inherit old test results as evidence for new code. No phone/reader acceptance
has occurred. Full goal remains active, not finished.

## Prompt to paste into Codex

Continue the unfinished bau-scan assembly goal from main. Read
`docs/assembly/CONTINUE_ON_OTHER_DEVICE.md`, then its listed source-of-truth files
and `runChecks.md`. Preserve my latest UI changes and continuous Finish-once
capture; keep original scans/native formats unchanged. First inspect git status
and run XcodeGen, both full Xcode test schemes and the unsigned device build on
this Mac, retaining logs and fixing actual failures. Then continue every remaining
requirement, including partial Phase 9.1, honoring the approval/device gates for
live hints and Inspect. Check requirements individually; passing tests alone is
not goal completion. After each part give a short report of changed files,
verification actually run and remaining Mac/device/independent-reader gates.
Do not push unless I ask.
