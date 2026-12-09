# bau-scan active goal handoff — 9 December 2026

Cross-device checkpoint: read `docs/assembly/CONTINUE_ON_OTHER_DEVICE.md` first.
User requested all current work, including their latest UI changes, pushed to main.

## Current Windows continuation checkpoint

Latest user amendment: Phase 9 is replaced by **Element checks and re-measure**.
Read `PHASE_9_ELEMENT_CHECKS_PROPOSAL.md`. Order: post-room review, bounded live
hints, then Inspect only after device testing. User approved 9.1 implementation.
Saved-snapshot checks, post-final-save review and project-layout measurement links
are now implemented locally, UNBUILT/UNRUN. See status section 24. User subsequently
approved separate review storage/mapping: snapshot-based notes/status, conservative
exact matching and recovery are implemented. Read ELEMENT_REVIEW_STORAGE_V1.md.
Review companion project-transfer staging/localization is also implemented,
unbuilt/unrun; see status section 25 for tests and recipient/device acceptance.
9.1 action set remains partial. Live hints and Inspect have not started.

Latest brief comparison: `V3_COMPARISON_AND_ADOPTION.md` adds the user's v3
quality improvements while retaining this entire goal and Finish-once workflow.
Read its conflict/approval notes before starting a parallel scan-accuracy task.

Read `IMPLEMENTATION_STATUS_2026-12-09.md` before relying on the older next-task
list below. Branch `codex/assembly-completion-20261209` adds direct USD hierarchy,
custom public RoomCaptureSession camera presentation, durable capture drafts,
joint rigid room/source placement, constrained field-length/opening corrections,
observed plane/seam/dormer support, stair surfaces/voids/semantic IFC, optional
source meshes and transfer localization. These changes are **not built on Mac**.
Original native scan formats are unchanged. One Finish is retained, but the new
camera/finalization integration requires a full device regression. The complete
goal remains active and unfinished, with individual gates in the status document.
User authorized a main push for this checkpoint. Check Git remote state to verify
publication; no phone installation has been performed for these changes.

## Status and source of truth

**The full goal is NOT complete. Continue implementation; do not mark it achieved
because the current tests/build pass.** The user requested this checkpoint be
pushed to Git so work can continue on another device. No goal pause or scope
reduction was requested.

Read these files first:

1. `ORIGINAL_GOAL.md`: the complete supplied architectural assembly/export brief.
2. `LIVE_CAPTURE_REQUIREMENT.md`: orange/green live scanning supersedes white.
3. This handoff: later user steering, current implementation and remaining work.
4. Other documents in this directory for focused implementation/verification notes.

The full objective remains: native local whole-house/floor assembly, reversible
Adjust Plan, beam/stair handling, trustworthy thickness provenance, supported attic
and dormer reconstruction, genuine accepted-revision project exports, real
regression/physical acceptance, and iPhone installation. Preserve existing features
and data. Check the actual code and environment before relying on these notes.

## Later user instructions that override the original brief

- Preserve the continuous November 23 v1 workflow: walk through rooms and press
  Finish once. Optional per-room capture is allowed; do not force Next Room.
- Orange means Scanning; green means Room ready for review, all outlines together.
  Require stable tracking, consistent boundary and architectural coverage. No loop,
  timeout or return-to-start shortcut. Furniture cannot establish readiness.
- Guide missing wall/slope/ridge/roof-window edges. Missing a visible roof-window
  edge must keep orange even after walking a loop. Later conflicts revert orange.
  Allow partial Finish and retain unresolved features for Adjust Plan. Coverage
  readiness is separate from measurement accuracy.
- Share screen: ZIPs for all layouts, all PDFs, all JSON + USDZ, and all reports,
  with named folders per floor. Keep genuine DWG unavailable unless verified;
  clearly label DXF. Include existing saved reports without duplicate bytes.
- Adjust Plan preview must be large and usable, with rotation controls. Repeated
  messages must not squeeze the plan into a strip. Original/Adjusted retain view.
- User asked for files/line counts; refresh CHANGE_REPORT.txt at final delivery.
- User most recently explicitly requested push + handoff + iPhone update if
  available. This supersedes the earlier deferral of installation until the goal
  is complete. Future installation timing should follow the user's steering.
- Do not push future work automatically without a new instruction or standing
  authorization in the new chat. This handoff push is explicitly authorized.

## Implemented code paths (partial goal, not completion claims)

- Domain/Assembly: accepted project revisions; stable floor IDs/name/order/elevation;
  atomic revision/Undo journal; rigid 2D feature matching; independent source
  assembly; reviewable doorway+corner proposals; persisted registration matches and
  residuals; user choice of overlapping room observations, retaining alternatives.
- Adjust Plan: selected-story preview, large viewport, grouped explanations,
  highlighted repaired walls, rotation/reset; supported endpoint repairs; optional
  region splitting; derived contour updates; preserved locks; targeted adjacent
  room joins with previews/Undo and retained originals. No gap-filled convex hull.
- Beam review: explicit vertical evidence and space-below confirmation; immediate
  derived plan preview. Original walls remain evidence. Stair void polygons,
  net-area union and floor-linked landings exist, with incomplete semantic stairs.
- Thickness: independently registered opposing-face estimates with overlap/height/
  opening/outlier checks; manual locks and provenance. Derived wall geometry uses
  accepted values. Clear-wall field lengths are separate locked evidence;
  differences stay explicit and do not silently rescale rooms.
- Attics: classified architectural mesh extraction, exact coplanar patch stitching,
  source IDs, 3D outline preview, rigid survey registration, numeric polygon editing
  with shared-corner propagation and retained originals. Supported face area,
  slope, convex interior junction angle, knee/ridge heights and closed volume.
  Subdivided shared edges are recognized for closure. Incomplete/inferred shells
  withhold volume. Classified roof windows produce unconfirmed unique-host
  proposals; users review/edit/confirm corners before real surface cuts.
- Live capture: app-owned orange/green Canvas; per-edge depth/viewpoint coverage;
  bounded classified mesh inventory; partial evidence sidecar; status snapshot per
  drawing frame. It has NOT passed the real missing-roof-window acceptance test.
- Project share: accepted-revision all/selected floor exports; floor-folder ZIP;
  PDF, reports, DXF, OBJ, IFC, USDC, JSON and native USDZ; category ZIP choices;
  historical saved-report snapshots/checksums/deduplication. No fake DWG files.
- PDF: shared actual-PDF preview, standard/fixed scale, clipping rejection, scale
  bar, named/elevated sheets; inspected simple fixture with Poppler.
- IFC: combined project/building/storeys plus individual floors; stable identities,
  room/floor/project/revision properties; semantic observed roof/ceiling/floor
  surfaces; confirmed roof-window host/void/fill relationships; actual host cuts.
- OBJ: stable floor/room/source-element group names; same resolved solid geometry.
- USD: whole floor resolved once (no per-room party-wall duplication); native
  SceneKit USDC and USDZ writer. Independent usdcat verifies metersPerUnit=1 and
  Y-up. Model geometry/elevations/triangle counts have native reimport tests.
- Earlier UI work is also included: neutral glass floor badges inside previews,
  Add Project positioning, per-card list layouts, Studio House/Technik separation,
  visible thumbnail walls, launch storyboard, icon-only animated tab bar behavior.
  These changes also need final on-device/UI review.

## Highest-priority unfinished requirements

1. **USD hierarchy/material conformance — current next task.** No direct scene
   hierarchy refactor has been performed yet. ProjectUSDCExporter still builds a
   Model I/O asset via OBJ then bridges to SceneKit. Native OBJ import collapses
   stable element groups into material subsets, leaving intended room containers
   empty in the inspected fixture. Next step: construct named SceneKit geometry
   nodes directly from TriangleMesh group ranges under floor/room nodes, preserving
   the complete-floor wall resolution. Envelope faces/openings need stable IDs too.
   Compact each element's vertex buffer so bounds exclude unused floor vertices.
   Verify exact triangle count/elevations plus floor/room/element IDs independently.
2. `usdchecker` reports missing MaterialBindingAPI metadata and material-subset
   family metadata from native writers. Do NOT report full USD conformance. The
   manifest currently discloses `usdMaterials`. Find a genuine public writer path
   or accurately retain the limitation. Binary header/geometry tests are weaker
   than schema checks. Do not patch binary strings or rename text files.
3. **Live scan presentation:** native RoomCaptureView white graphics still coexist
   with the custom overlay. Apple documents isModelEnabled as only the miniature
   preview, not native live-outline control. Custom camera/RoomCaptureSession
   presentation remains necessary; preserve capture lifecycle and delegate flow.
   Verify classified mesh availability during RoomPlan on iPhone. No real green
   readiness/missing-roof-window-edge test has been completed.
4. **Capture/assembly:** automatic room settling into the project after capture;
   simultaneous neighboring-room optimization; real saved-scan replay; robust
   stair-floor separation across a continuous walk. Current matching is reviewable
   rigid pair placement, not a complete joint optimization solution.
5. **Topology:** robust duplicate-wall observation reconciliation, general noisy
   T-junction/boundary repair, shared opening consistency/reattachment, automatic
   beam-driven region merging, and noisy/general room joins. Current joins require
   exact supported adjacent contours. Field length conflicts need a constrained
   geometry correction workflow; currently locks and discrepancies are retained.
6. **Attic/dormer:** noisy plane fitting, global shared corners across anchors,
   automatic dormer topology, fragmented/occluded glass/reveal handling, richer
   direct manipulation. Current stitching refuses gaps, overlap and ambiguity.
7. **Stairs/exports:** semantic stair/landing/void geometry across all formats,
   source scan mesh as a separate optional delivery, complete provenance/coordinate
   tracing and independent CAD reader checks. Genuine DWG writer/platform/license
   verification is unresolved; keep clearly labelled DXF fallback.
8. **Acceptance:** original scan packages + November 23 v1 comparison, before/after
   actual plans, physical field measurements, iPhone/iPad UI and German text review,
   complete requirement-by-requirement audit. Synthetic fixtures do not prove these.

## Evidence available and unavailable

The supplied Archive.zip contained screenshots, not original scan packages. The
original package location was asked in chat but no answer was received. Do not
infer real house room count/topology from screenshots alone. Local screenshot
paths and temporary reader environments are not transferable Git artifacts.
Ask for original packages only when needed; continue independent code work.
The November 23 v1 reference was identified as commit `bda846a` in prior work.
Verify it exists before use. Preserve separate v1 app/data if inspecting it.

Latest broad integrated suite before the newest IFC/OBJ/USD/join/lock changes:
724 tests, one skipped, zero failures. Subsequent focused suites passed, including:
semantic roof IFC (3), traceable exports (10), observation choice (8), targeted
joins (9), field length locks (8), mesh/attic (8), subdivided closure (5), and latest
native-metre export suite (10). A fresh full suite is run for this checkpoint;
its final outcome is recorded below after completion. Never treat old green counts
as proof of code changed since those runs.

Independent checks on this Mac:
- Poppler rendered PDF + actual preview fixture inspected for label clipping.
- IfcOpenShell: zero schema errors for generated IFC4/IFC2X3 roof-window fixtures;
  actual world window range 4.2–5.2 m and cut host area 7*sqrt(2) m² verified.
- Combined IFC: named floors -2.8 m and 6 m; tessellated walls at expected heights.
- usdcat: genuine USDC, metres=1, Y-up; floor scope and empty room scope observed.
- usdchecker: material-binding errors remain; NOT a clean validation result.

Ignored fixture directory on old Mac:
`.worktrees/mac-checks/20261208-assembly/reader-fixtures`.
Temporary IfcOpenShell environment: `/tmp/dwalk-ifc-reader` (not committed).
Fixtures can be regenerated with TEST_RUNNER_DWALK_LAYOUT_INSPECTION set to a local
output directory when running ProjectLayoutExporterTests/RevitEnvelopeMapperTests.

## Build and verification on the next Mac

Read applicable AGENTS.md first. Use a clean checkout and keep user changes.
Generate the ignored Xcode project with `xcodegen generate` after new files/config
changes. Xcode + iOS SDK + XcodeGen are required. The repository has SPM dependencies;
first use may require network package resolution. Signing.local.xcconfig and
certificates/provisioning are local and intentionally not transferred.

Run only one Xcode build/test job at a time: shared build.db locks occurred when
several were launched concurrently. Poll a live process handle; do not restart
solely because output is quiet. Do not uninstall/reset app data for verification.

Commands (adjust destination to your environment):

    xcodegen generate
    xcodebuild -project RoomScanner.xcodeproj -scheme RoomScannerMac -configuration Debug -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
    xcodebuild -project RoomScanner.xcodeproj -scheme RoomScanner -configuration Debug -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
    xcrun devicectl list devices

For installation, build SIGNED for the actual connected phone; an unsigned generic
build is not installable. Configure the new Mac's signing team locally and use
`-allowProvisioningUpdates` if appropriate. Locate its own DerivedData app product.

Old Mac's current app: `io.github.itsmebablu.dwalkscan.t1`; local team `9699R6T7U2`.
Old phone UDID: `00008120-000425A92133401E` (iPhone 14 Pro).
Separate Nov23 app: `io.github.itsmebablu.dwalkscan.localtest` — do not overwrite it.
Apple Developer enrollment was previously blocked; do not claim App Store upload
or distribution signing is available based on local development installation.

## Git scope

This checkpoint includes RoomScanner/, RoomScannerTests/, docs/assembly/ and
project.yml changes. Four unrelated pre-existing .agents/skills/sync-upstream-
features edits on the old Mac are intentionally excluded. Do not recreate them or
use their dirty state as evidence that goal code was omitted. No local signing,
DerivedData, archives, original scans, screenshots or temporary readers are pushed.

## Checkpoint final verification

Fresh full macOS suite on the handoff code: **731 tests, one skipped, zero failures** (98.7 seconds). `git diff --check` passed. Signed iPhone build/installation outcome is recorded below after the device step. The goal remains incomplete regardless of these checks.

Signed iPhone device build: **BUILD SUCCEEDED**. Development update installed successfully on the paired iPhone 14 Pro, bundle `io.github.itsmebablu.dwalkscan.t1`, without uninstalling or clearing app data. This installation is a checkpoint, not proof of goal completion.

Post-install launch verification could not complete: CoreDevice failed to mount/read developer disk-image metadata (error 12040/12044/12018). Installation itself succeeded. Do not claim runtime scanning or launch was verified for this checkpoint; the user can open the installed app manually.
