# Primary scope — 12 December 2026

Read [DWALKSCAN_MASTER_IMPLEMENTATION_PLAN.md](../DWALKSCAN_MASTER_IMPLEMENTATION_PLAN.md) first, then its verbatim master source. The new master has priority; old uncovered acceptance details are retained in the final appendix. The following checkpoints are historical and may be superseded. Current installed build: 3201 (13 December), installed in-place; launch denied because iPhone locked. Separate v1 remains installed. User authorized publishing this checkpoint to main on 13 December; verify remote state and latest PROGRESS.md. No ongoing automatic push authorization. Read latest PROGRESS.md before historical checkpoints below.

## Current P0 evidence acquisition handoff — 13 December

House raw depth is still not retained; Technik already has the reusable calibrated keyframe/depth models. The concrete optional companion contract is [HOUSE_RAW_DEPTH_STORAGE_PROPOSAL.md](HOUSE_RAW_DEPTH_STORAGE_PROPOSAL.md). Approval has been requested and is pending; do not infer approval from auto-continue. No new persistence/live collector implemented. Existing postscan refinement now checks every contributing frame for plane support (12 Mac /12 iOS tests passed). This does not establish automatic thickness or physical accuracy. External-reader restore approval is a separate pending request. Continue unrelated authorized work while either request is unanswered.

# Continue bau-scan on another device — 9 December 2026

## Latest user correction — build 3197 installed and launched

3196 still displayed assumed 100 mm widths as dimensions. Actual saved corpus:
440 widths at 0.1 m with no provenance, 417 native wall depths zero, zero accepted
thickness records. 3197 filters those defaults out of measured dimensions; only
supported accepted/entered values show numeric thickness. This is a presentation
correction, NOT completed automatic thickness acquisition. 59 Mac / 59 iOS checks
passed. Installed and launched successfully; v1 remains at 1. No push/reset.
Read latest PROGRESS.md for logs and the recovered private native corpus (25
houses, two Technik, 15 Studio designs and seven project records with 42 refs).
Next: trace actual connected divider topology and implement qualified native
opposing-face/reveal measurement evidence without treating presets as measured.
Full goal and physical accuracy gates remain open.

## New native-evidence checkpoint — 11 December

Original saved packages are now copied read-only to the private 0700 directory
/tmp/dwalk-20261211-native-replay: 25 houses, two Technik packages. All 25 houses
passed opt-in production-reader/source-preservation replay; the combined-room
topology defect remains unresolved. Native availability statements below are
historical. Read the latest PROGRESS.md / BLOCKERS.md for hashes, logs, scope and
next divider-network investigation. Do not commit or upload private fixtures.
Thickness evidence fixes passed 33 Mac and 33 iOS focused checks, not installed.
Phone remains at 3196 for user review. Full goal and physical gates remain open.

## Latest checkpoint — build 3196 installed

The user requested numeric-only 2D thickness dimensions across the two wall faces.
That supersedes the earlier labelled prototype. Build 3196 is installed in place,
confirmed by phone inventory; v1 remains at 1. Final focused checks passed 48 iOS
and 36 Mac tests; rendered PDF spacing was inspected. These are displayed derived
widths, not proof of automatic field accuracy. Provenance stays in details.
Local PlanCleanup package/controls checkpoint: b774f4f; six standalone tests passed
including the 64-case synthetic corpus. Additional approved goal work remains
dirty. No push/reset. Read the latest PROGRESS.md section for exact logs; the full
goal, general cleanup pipeline and physical gates remain unfinished.

## Latest installation — build 3195 confirmed

Build 3195 is installed in place; app inventory confirms current t1 at 3195 and
separate v1 at 1. Launch was refused by the locked device. Full latest worktree
checks passed 940 Mac / 964 iOS tests (two skipped each, zero failures). Local
commits 1f83bc7 and 1636abc checkpoint gallery/library fixes. Additional approved
goal changes remain dirty; no push/reset. Physical acceptance and the full goal
remain open. See PROGRESS.md for logs and the superseded checkpoints below.

## Newer follow-up checkpoint — 11 December

Accepted-layout export snapshots, safe replacement, paired measurement/layout
coordination and gallery lifecycle fixes passed 940 full Mac tests (two skipped)
and 964 full iOS tests (two skipped), all zero failures / TEST SUCCEEDED.
Logs: /tmp/dwalk-20261211-export-storage-full-mac.log and
/tmp/dwalk-20261211-export-storage-full-ios.log. Both jobs are terminal. Independent OpenUSD geometry and strict schema checks passed
the public-route synthetic USDZ. These follow-ups are uninstalled; build 3194
remains on the phone. See the latest appended PROGRESS.md / Mac continuation.
No push. The full goal and physical gates remain unfinished.

## Final 3194 verification checkpoint

Full iOS rerun: 956 tests, 2 skipped, zero failures. Final Mac shared-path check:
52 tests, zero failures. All Xcode jobs are terminal. Build 3194 is installed;
phone launch was refused by device lock, so physical swipe/measurement acceptance
is not established. Local commits f9fd570 and 87d1ff0 record the scoped engine and
photo/thickness changes; earlier dirty goal work is preserved. Tests used the
complete worktree, not a clean release at those SHAs. No push. Read PROGRESS.md.

## Latest user fixes and install — build 3194

Build 3194 is installed in place, confirmed by app inventory, with v1 preserved.
It fixes missing generated scene support, saved-house thickness/lock retention,
accepted thickness display, and uses native iOS photo paging with zoom ownership.
76 scene checks and 40 photo/thickness checks passed; the full iOS rerun is in
/tmp/dwalk-20261211-photo-thickness-full-ios.log. Check its terminal result.
Earlier full geometry iOS run failed 7 missing-scene tests; do not call it green.
Phone launch remained blocked by device lock; no physical swipe/accuracy acceptance.
No push/reset/uninstall. See the latest Mac continuation for exact files/logs.

## Installation confirmed — latest 11 December retry

Build 3193 installed successfully in place after reconnection. A fresh app
inventory confirms t1 at 3193 and separate v1/localtest still present at 1.
Automatic launch was refused because the phone was locked; startup/physical scan
acceptance remains unverified. No reset or push. The earlier failed attempt below
is historical, not the current installation status. Full iOS simulator regression
for GeometryKit is running in /tmp/dwalk-20261211-geometrykit-full-ios.log.

## Latest installation steering — 11 December 2026

The user now explicitly requests iPhone installation, superseding the earlier
hold below. Do not push. GeometryKit extraction passed 22 standalone tests and
932 Mac tests (2 skipped, zero failures); signed iPhone build 3193 succeeded.
An in-place installation attempt timed out after connection loss; the phone
recheck reported unavailable. Installation/version could not be confirmed.
Reconnect/unlock the phone, inspect its current app version, then update the same
t1 app without resetting data or touching v1. Full iOS simulator regression for
this extraction remains pending. Read PROGRESS.md for exact log paths.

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

## Latest local checkpoint — 11 December, corner picker

User explicitly requested no installation or push. FeatureSelectionPlan now has
pinch/button zoom, bounded pan, Fit, fixed-size markers, individual accessibility
actions and toggle selection. Nearby automatic corner evidence is preserved
rather than merged at 3 cm. Adjust Plan endpoint choices are wall-order stable
and numerical noise does not create repeat repairs. See the latest appended
MAC_CONTINUATION_2026-12-09.md and runChecks.md sections for actual check logs.
The earlier note that this picker has no zoom/pan is superseded; native gesture
acceptance remains pending. Original scan-package paths have been requested for
real house/attic replay. The full assembly goal is still unfinished.

## Latest scanner and building amendment

User rejected the custom live scanner and requested original native spreading
RoomPlan graphics/furniture/coaching, with orange/green and double-tap only.
Native RoomCaptureView is restored. Native tint behavior remains unverified;
custom renderer must not be reintroduced without resolving that user conflict.
Double-tap is explicitly authorized to show detected rectangle/box length, height,
depth and surface/footprint area, read-only/preliminary (not saved re-measurement).
This supersedes the earlier live-Inspect implementation stop only for that action.
The user also explicitly requests observed multi-sided attic/dormer walls/roofs in
Studio, USDC, IFC, OBJ and one whole-building model. Studio Building 3D model now
reads accepted scene geometry, combined OBJ is added beside USDC/IFC; arbitrary
missing/noisy dormer reconstruction and physical/reader acceptance remain open.
See MAC_CONTINUATION_2026-12-09.md for current verification and installation.

## Current Mac continuation

The user resumed this same goal on the Mac and requested that the former paused
goal be treated as this updated continuation, not a separate objective. Scope is
the full unfinished assembly goal below, including approved Phase 9.1 and later
amendments. Preserve the latest UI; run `runChecks.md`, fix actual failures, then
continue authorized assembly work. Live hints/Inspect and new persistence remain
subject to the documented approval/device gates. Report after each part. Do not
push unless asked. The user also requested installation on the available iPhone
to check debug behavior. Installation is not physical acceptance.

Mac branch: `codex/assembly-continuation-mac-20261209`, based on `43e84f7`.
Latest device-review amendment: the user explicitly changed green to a completed
room loop. Read the superseding section of LIVE_CAPTURE_REQUIREMENT.md; do not
restore the old evidence-only green trigger. Unresolved capture evidence and
measurement-accuracy rules remain unchanged. Lower/upper-corner coaching and
bottom-left guidance are requested; native white tinting is not a public API.
Read `MAC_CONTINUATION_2026-12-09.md` for current results; the historical Windows
unbuilt status below describes the incoming checkpoint only.

Repository: https://github.com/itsmeBablu/bau-scan
Destination requested by user: main. Working branch: codex/assembly-completion-20261209.
This checkpoint includes the user's latest UI, naming, photo and export changes
as found in the worktree. Preserve them; do not revert them to earlier screenshots.
No merge/reset/clean is needed to continue. The full assembly goal is UNFINISHED.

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
On 10 December the user explicitly approved implementation of
ELEMENT_MEASUREMENT_STORAGE_PROPOSAL.md as specified: independent measurement
evidence storage, typed optional derived overrides, mapping and transfer. Read
that contract before continuing Phase 9.1. Approval does not waive physical gates.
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

- Phase 9.1: typed entered laser/manual evidence, append-only storage, transfer
  and history are implemented and installed (see current Mac continuation).
  Accepted typed overrides, tap re-measure/alignment workflow and complete
  action/device recovery acceptance remain unfinished. Live-to-saved mappings
  remain conservative/unresolved. Existing notes/status do not become measurements.
- Phase 9.2 bounded hints and 9.3 Inspect remain unstarted/gated.
- General noisy topology, ambiguous room splitting/joining and automatic joint
  matching remain partial; preserve good room dimensions and locked fields.
- Concave roof-window footprint containment is now implemented and regression
  tested. Preserve PolygonFootprintContainment; it checks entire edges against
  concave host notches, rather than only rectangle corners.
- Noisy/fragmented attic and glass and arbitrary dormers remain incomplete.
  Direct 3D axis-constrained corner dragging is now implemented beside the
  existing face-plane editor; physical interaction acceptance remains pending.
  It preserves original vertices and rejects invalid incident faces/openings.
  Stairs have observed surfaces/voids, not an invented complete
  tread survey. Genuine DWG writer remains unavailable; do not relabel DXF.
- Room labels have bounded collision handling; dimensions/opening/object labels
  and small-room legend still require layout/print review.
- Validate native USDC/USDZ hierarchy, geometry, material/schema, units and world
  bounds using independent OpenUSD; IFC4/IFC2x3 shapes with an independent reader
  and Revit. Text entity counts alone do not prove valid geometry.
  Synthetic combined-building geometry has now passed native Model I/O OBJ,
  OpenUSD and IfcOpenShell world-coordinate checks. Observed gables export as
  semantic IFC walls. Strict USD material-binding diagnostics and Revit/device
  acceptance remain outstanding; synthetic fixtures do not certify field scans.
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

### Latest local amendment — 10 December, typed corrections

The approved typed evidence-to-layout corrections are implemented locally and
passed 37 focused Mac + 37 focused iOS tests. Read the last section of
`MAC_CONTINUATION_2026-12-09.md` before treating historical “unimplemented” notes
as current. Preview/Apply modifies a draft; Accept and journal Undo remain explicit.
Clear-height edits require a closed observed flat envelope, never a wall-height
surrogate or a sloped attic. Matching measurement evidence accompanies layout
exports/transfer. Full goal and physical/tap-session gates remain unfinished.

### Latest local amendment — separate unbound tap session

Saved Project layout element review now offers an explicitly started iOS Tap
measurement screen with an independently owned ARSession and detected-plane hits.
Nine focused Mac and nine iOS checks passed. Interrupted incomplete pairs are
invalidated; completed repeats can be saved as unbound evidence only. Physical
camera/interruption/laser checks and explicit saved-room alignment/binding remain
unfinished. See the latest Mac continuation section. No live Inspect gate was
waived; this screen does not run inside RoomPlan capture.

### Latest local amendment — further recognition and export implementation

Read the latest Mac continuation section: conservative pillar/beam proposals,
confirmed pillar solids/IFC columns, explicit irregular polygon windows and vertical
doors, commercial room-use suggestions, German terminology, room-key PDF/PNG
fallback and export dimension lanes are implemented locally. Original scans and
explicit Accept/Undo are preserved. Full Mac baseline: 890 tests, two skipped,
zero failures; subsequent drawing delta: 42 focused passes. iOS checks/install
follow in the current work log. Do not equate these with physical acceptance or
claim general noisy/dormer/room-use recognition is solved. Continue all unfinished
work without stopping at a tested subset. No push unless explicitly requested.

### Latest user instruction and local continuation — 11 December

Do not install now. The user wants coding to continue and installation after the
goal work; latest installed phone sequence is 3192. Local horizontal-paging fixes,
reviewed tap alignment/corrections and opening-aware host extraction are newer.
Read the latest sections of MAC_CONTINUATION_2026-12-09.md for exact logs and
remaining iOS/physical gates. No push is authorized. The full goal stays active.

Current 11 December regression checkpoint: full Mac 902 tests / two skipped /
zero failures; full iOS simulator 923 tests / two skipped / zero failures. Both
Xcode runs ended TEST SUCCEEDED. Latest frame-corner alignment, opening-host and
photo gesture checks are included. These are synthetic/simulator checks, not
physical scanning or measurement-accuracy evidence. Localization has 2241 keys
with no missing German. Read the Mac continuation for exact logs. Installation
stays on hold and the full goal remains unfinished.

Latest model delivery delta: USDC is separately selectable and included in All
formats; native per-floor USDC plus combined USDC/USDZ building files use the
same selected revision. Floor/combined filename collisions and the reserved
accepted-layout JSON filename are protected. Six synthetic native files passed
independent OpenUSD geometry/hierarchy/unit checks; material conformance remains
unresolved. Read the latest Mac continuation for export-specific results after
the full regression baseline above. Installation remains on hold.

Model-only original-mesh deliveries now retain the exact registration snapshot
and reference its real JSON path. Unrelated source meshes reject before replacing
a destination. USDC-only delivery always includes matching layout JSON, as the
original goal requires. Current Mac/iOS evidence and final hardware-build state
are recorded in the latest Mac continuation section. No install or push.

Attic extraction delta: exact repeated vertex coordinates now restore triangle
adjacency without snapping, and bounded small observed patches stitch before
area filtering. Unknown gaps, furniture and rejected tiny panes do not close roof
holes. The original 40 m³ gable case passes from classified triangle input on
Mac; see latest Mac continuation for iOS result and exact logs. Physical iPhone
was unavailable during read-only inventory; no native capture replay or install
occurred. Full goal remains unfinished.

Latest material-conformance amendment: on public USDKit-capable OS 27+, the real
exporter now authors missing MaterialBindingAPI without geometry conversion. Six
production USDC/USDZ fixtures pass strict OpenUSD schema and separate geometry
checks. Older runtime fallback retains the known manifest limitation. Read
USD_EXPORT_CONFORMANCE.md and the latest Mac continuation/runChecks entries for
exact current logs, hardware compile state and independent gate commands. No
external dependency or schema change was added. This supersedes historical
blanket statements that all native USD output fails material binding. Full goal
and physical acceptance remain unfinished; installation stays on hold.

Latest assembly amendment: adding an aligned capture now preserves the existing
Floor metadata instead of rebuilding a field whitelist. Measurement overrides,
locks and scoped joint-placement history survive; old source residuals cannot
revive as independent thickness evidence. Stale draft callbacks/proposals and
local/cloud duplicate capture identities are rejected. Final Mac/iOS targeted
sets each passed 20 checks; physical interaction and general alignment remain
open. See the latest Mac continuation for exact files/logs. No install or push.

Latest proposal amendment: corner support is now mutually unique rather than
greedily assigning one target to the first of several nearby source corners.
Ambiguity is shown for manual physical-feature selection, and distinct supported
placements remain alternatives. Stable feature ordering, bounded spatial lookup
and finite-coordinate checks are covered by 17 passing Mac and 17 iOS checks.
See latest Mac continuation for exact scope/logs. Saved geometry and measurements
are not changed by discovery; physical/native acceptance remains open.
