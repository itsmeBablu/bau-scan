# Capture and presentation refinements — 2 December 2026

Local branch: `codex/capture-refinements-20261202`; baseline `e49013b`.
**New Swift code is unbuilt/unrun on Windows. Device validation pending.**
No native package or Technical Room v1 format changes, new dependencies, signing
changes, push or claims of DIN compliance/measurement accuracy.

## House baseline comparison

- Last 23 November commit: `bda846a`, 15:28:05 CET.
- Linked d-walk-scan-fork/main checked on 2 December: `c55e015`, 27 November.
- Current pulled baseline: `e49013b`.
- FloorPlanBuilder.swift and WallGeometry.swift have identical Git blobs across
  all three commits. The capture engine remains Apple RoomPlan with continuous
  capture and StructureBuilder beautification.
- Other House code is not identical: checkpoints and persistence/finalization,
  room-region processing, room names/identity and recorded-partition recovery
  were added/changed. e49013b feeds the final processed CapturedRoom directly to
  StructureBuilder; the fork's finalization path differs. See the existing QA
  report's November 23 same-input comparison and private replay evidence. Reverting
  to the old HouseBuilder alone did not recover observations absent from captures.
- This change does not edit ScanCoordinator, CapturedRoomAdapter, HouseBuilder,
  FloorPlanBuilder, WallGeometry or HousePackage. Photos, pins, voice notes,
  radiators and observation recovery remain. The House scan UI only loses the
  rectangular processing background. Identical recognition on a live device is
  not established by source comparisons or existing replay tests.

## 2D windows

PlanWindowSymbol is Foundation-only drawing geometry shared by PDF/PNG, the
interactive plan, SVG and DXF. Window openings clear the wall band; wall hatch
stops at the reveal. A slim outlined frame and end jambs enclose two blue glazing
lines, matching the supplied drawing's intent. Line/frame widths are drawing
conventions, not measured window-product specifications.

ResolvedWallGeometry's explicit `planCut:true` cuts the whole opening for 2D.
Its default remains false: 3D wall sills/lintels and mesh exporters retain their
existing behavior. Clear room area, raw opening width and package geometry are
unchanged. Export wall polyline counts/goldens may change intentionally because
2D parapets no longer cover windows. Review goldens on the Mac; none fabricated.

## Technik observation guidance and measurement picking

- Bounded transient 20cm observation cells, up to 40,000; never persisted as
  accuracy. Sparse raw scene-depth sampling uses its confidence map.
- Red = weak/unverified observation of known mesh, yellow = partial/unknown depth
  confidence, green = repeated high-confidence observations with time and camera
  position diversity. Three high-confidence observations, ≥0.8 seconds and
  ≥0.15m camera displacement are **unvalidated heuristics**, not accuracy bounds.
- Colors apply only to already reconstructed faces. Unseen/occluded space is
  unknown; a green region does not establish full room or pipe capture, small
  diameter accuracy, correct equipment recognition or survey alignment.
- Coverage can be turned off; tracking loss makes displayed faces weak. Recovery
  resets observation guidance. Existing raw mesh/annotation schemas stay intact.
- A confidence-filtered 3x3 depth neighborhood checks annotation raycast agreement
  using ARFrame's orientation-aware display transform. Inconsistent/edge picks are
  refused; missing depth stays estimated. The 8cm disagreement/spread gate rejects
  gross inconsistency and is **not** a claimed measurement error/precision. No
  coordinates are silently corrected or calibrated, and accuracyMm stays null.

## Smoothness and recovery saving

- One in-flight mesh worker, bounded preview, adaptive interval from recent worker
  cost/thermal state. Reuse unchanged mesh nodes and wire materials; no duplicate
  saved-mesh conversion/bounds/color arrays for each live preview patch.
- Tracking visibility changes publish only when the state changes. Frame counters/
  raw timestamps are not observable UI state, and FPS/anchor diagnostics publish
  once per second instead of invalidating SwiftUI at camera frame rate.
- AR anchor revisions select changed geometry; the delta writer skips re-encoding
  known unchanged anchors. New anchors still get their first write. Candidate
  revisions are cleared only after their matching version is successfully queued/
  committed, so updates arriving during processing remain pending.
- Technik-only checkpoint target is roughly 1–3 seconds when updates/I/O allow;
  only changed anchor chunks are written. It is not a guaranteed per-point deadline.
  House keeps its existing 15-second/growth policy. A sensor point is not a separate
  disk transaction; doing that would increase overhead and hurt smoothness.
- Confirmed annotation documents/alignment changes have their own coalesced 300ms
  checkpoint queue. Rapid dragging is coalesced. Unfinished pipe-tool hit arrays
  are still transient until the route is confirmed; do not claim every tap is durable.
- A world-map request is rate-limited to 30 seconds in automatic saving (forced
  flushes can request sooner), one in flight; secure archiving moves off the UI
  thread. The final mesh snapshot marks all its anchors for persistence.
- Pause/finalization drains pending mesh/state work; finalization refuses a failed
  mesh or annotation checkpoint rather than compacting an older recovery snapshot.
  Forced flushes help recovery;
  abrupt termination can still lose the newest queued batch. Disk failures remain
  visible, and the original source formats are preserved.
- Existing preview/full-mesh, evidence, memory and storage budgets remain. Larger
  rooms can hit limits/truncation; neither unlimited detail retention nor a target
  FPS has been verified. A 10-minute iPhone 14 Pro test is required.

## Branding, loading and Studio

Supplied vector artwork now uses Apple's actual iOS 27 template as its reference,
superseding both earlier estimated padding previews. On the 1024px artboard, the
outer circle is centred at (512,512) with radius 410. The logo's original 984px
height fits the circle's 820px height, at scale 5/6 and translation
(85.333333333333,68.666666666667). This is a chosen alignment to Apple's guides,
not an Apple-mandated margin shared by Safari, Music or ChatGPT. Updated iOS icon is opaque RGB 1024px; README points to
that exact PNG. About and Mac icon assets are unchanged. BrandMark is a separate
transparent startup asset. During real initial iOS catalogue loading, logo is
centered and dWalkScan sits near the bottom. There is no forced startup hold.
Ordinary loaders wait 300ms and pause animation until visible; short loads never
flash the animation. The House processing rectangle is removed.

Studio gets floor-number badges from its saved organization or source scan,
without inventing unknown floors. The right-side menu offers Grid/List/Full width.
Fresh iPhone Studio defaults to Grid; explicit saved choices remain. Large Dynamic
Type collapses to one column. No scan/design formats or reference IDs are changed.

## Tests and verification

New XCTest methods: 2 window geometry/cutout tests, 3 coverage tests, 2 depth-pick
tests, 2 candidate-delta/retry/recovery tests. AppDefaultsTests is updated for
Studio Grid. **All new/updated Swift tests are unrun on this Windows host.**
Run both full schemes after XcodeGen, inspect window exports/goldens and perform
the device checklist in runChecks.md. The previous QA report's Mac test counts
apply to its recorded earlier revision, not this new working tree.

Preview PNGs are drawing/asset previews, not screenshots from a built app. No
claims of achieved FPS, improved physical accuracy or identical House recognition.

## Project badges, storage menus and Studio follow-up

Project dashboard Floor plans now shows stored level/story mappings as badges.
Badge ink uses the shared AccentColor token, matching the tab icon tint in light/
dark appearance; it does not invent levels for unassigned plans. The Settings
storage metric expansion keeps Layouts/Floors/Area/Approved/Accepted only. Project
rows have Rename and Move project to Bin context actions; Bin is an icon-labelled
link below the storage list. Native-package deletion/retention rules are unchanged.

Hidden-line uses invisible depth-writing surfaces before visible depth-tested
edges; walls no longer appear as white solid blocks. Wireframe retains visible
through-edges. Furniture outlines use actual rounded box topology instead of
ideal bounding cages, with a bounded 128-part budget and no arbitrary eight-largest
parts filter that removed legs/handles. Device visual/performance review is pending;
this remains an edge drawing of procedural models, not a CAD B-rep silhouette solver.

Furniture front is local +Z, back -Z across the procedural furniture catalogue.
Captured facing cannot always be inferred from RoomPlan's bounding box. Existing
scanned yaw stays unchanged. Explicit Face into room (nearest wall normal) and Turn
furniture around actions use the existing undoable design-edit path, collision
validation and Restore scan position. Orientation-basis equipment/pipe objects
are excluded. No automatic reorientation of saved plans or manufacturing claims.

Additional unrun Swift tests cover hidden-line material/depth flags and facing
independent of wall winding while preserving item position/dimensions/evidence.

Apple reference downloaded on 2 December 2026:
https://devimages-cdn.apple.com/design/resources/download/iOS-27-Icon-Templates-Photoshop-Illustrator.dmg
(SHA256 4498b294bbb364501f71129444207fd30ed7e429f6dcee856ba5bf3cbe50c7f6).
The reference and extracted template stay in ignored .worktrees; no Apple template
artwork is bundled or committed. See https://developer.apple.com/design/resources/
and https://developer.apple.com/design/human-interface-guidelines/app-icons/.
