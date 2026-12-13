# Expanded goal gaps — initial inspected inventory, 11 December 2026

Status means source scope, not final acceptance. No backlog item below is marked
complete merely because files/tests exist. Every remaining requirement in
assembly/ORIGINAL_GOAL.md and GOAL_AMENDMENT_2026-12-11.md remains in scope.

## Architecture and commands — partial; first geometry package extracted

Domain/Geometry.swift, Domain/Assembly/, Export/Projects/ and
Storage/ProjectLayoutStore.swift supply existing reusable concepts. GeometryKit
now exists as a dependency-free local SwiftPM product used by both app targets,
with 22 standalone tests passed on Mac and 932 full Mac app tests (2 skipped,
zero failures). iPhone build 3194 installed; the final full iOS regression passed 956 tests
(2 skipped, zero failures). Full physical acceptance remains pending.
PlanCleanup now has the production pure endpoint-repair slice; it is not the
complete cleanup pipeline. Independent FloorPlanModel/WallSolver/RoomMerge/Exporters/IFC/
PersistenceKit/ManualDrawing packages remain missing. Linux/old-toolchain
execution and actual external consumer integration remain unverified.
Existing proposal/accepted-revision Undo flows do not establish unified typed
commands, command replay or universal redo. Plan in ENGINE_ARCHITECTURE.md.

## P0-1 room units and merging — partial

Scan/ScanCoordinator.swift, Domain/Assembly/ProjectFloorAssembly.swift,
RoomFeatureAlignment.swift, JointRoomPlacement.swift and RegistrationQuality.swift;
UI/Projects/RoomAlignmentView.swift and JointRoomPlacementView.swift.
Supported matching/rigid joint solve/quality review and source preservation exist.
Remaining: robust actual house replay, low-evidence/general cycle cases,
per-room merge quality lifecycle and portable command integration. Keep Finish-once.

## P0-2 cleanup — partial

Domain/Assembly/PlanAdjustmentEngine.swift, AdjustedRoomBoundaries.swift,
ObservedRoomBoundary.swift, OpeningHostRepair.swift; associated XCTest files.
Production supported endpoint repairs now use Packages/PlanCleanup with explicit
1/3/5 cm movement limits and a seeded 64-case synthetic angled corpus. A reproduced
short-return collapse is prevented by assigning a junction only to the nearer end.
Apply/Undo remain in the existing journal; no new native schema was added. Remaining: full
configurable strength/line fitting/optional angle and collinear cleanup pipeline,
uniform command history, corpus/golden results without losing real short features.

## P0-3 thickness — partial

Domain/HouseWallGraph.swift; Domain/Assembly/SharedWallEstimator.swift,
WallThicknessReview.swift, LayoutMeasurementResolution.swift,
ThicknessPlacementProposal.swift; UI/Projects/WallMeasurementEditor.swift.
Independent-face estimates, explicit provenance/unknowns and field locks exist.
Remaining: verified reveal/end evidence, explicit reference modes and editable
type presets, raw/final value contract and comprehensive gross/net propagation.

## P0-4 connections — partial

Domain/HouseWallGraph.swift, Domain/Assembly/PlanAdjustmentEngine.swift,
OpeningHostRepair.swift, SharedOpeningReview.swift and SharedOpeningCorrection.swift.
Remaining: complete L/T/X/free-end mixed-thickness policy, one-tap issue coverage,
seeded randomized/property corpus and rendered regressions for every junction.
Existing deterministic repair tests are a subset, not general topology proof.

## P0-5 beams/stairs — partial

Domain/Assembly/ArchitecturalFeatureRecognition.swift, BeamRegionJoin.swift,
ObservedStairSurface.swift, ProjectStairLink.swift and DormerTopology.swift.
Observed/reviewed feature/void/surface workflows exist. Remaining: actual API
capability audit for target minimums, repeated-step run/rise/going detection,
typed complete supported metadata, accept/edit/reject/manual fallback coverage,
and fixture precision/recall. A stairwell outline is not a measured flight.

## P0-6 saving/transfer — partial

Storage/RoomPackage.swift, HousePackage.swift, TechnicalRoomPackage.swift,
ProjectLayoutStore.swift, ProjectTransferPackage.swift and companion stores.
Backup/stale-write/transfer tests exist. Remaining: exhaustive schema inventory
and discovered-version migration corpus, large-project memory/performance and
autosave/crash acceptance, physical cross-platform/Files/iCloud round trips.

## P1-1 attic/headroom — partial

Domain/Assembly/ArchitecturalMeshFaces.swift, ObservedPlaneFit.swift,
ObservedEnvelopeSeams.swift, ArchitecturalEnvelope.swift, DormerTopology.swift,
InclinedOpening.swift; UI/Projects/EnvelopeFaceDragView.swift and RoofWindowEditor.swift.
Observed polygon planes/edits/metrics and synthetic roof openings exist.
Remaining: robust noisy/missing actual attic/dormer reconstruction, configurable
headroom-zone area summaries and complete section UI/drawings with fixture proof.

## P1-2 manual dimension constraints — partial

Domain/Assembly/FieldLengthCorrection.swift, ElementDimensionOverride.swift,
TapMeasurementAlignment.swift; UI/Projects/ElementDimensionCorrectionView.swift.
Approved typed optional corrections/locks/evidence exist. Remaining: broader
explicit movement modes/constraint graph, common command/redo/history coverage,
conflict UI acceptance and physical alignment/measurement checks.

## P1-3 architectural exports — partial

Export/Projects/ProjectDrawingSet.swift, ProjectLayoutExporter.swift,
ProjectUSDCExporter.swift, ProjectOBJExporter.swift; Export/DXFExporter.swift,
Export/Revit/; Scripts/inspect_project_usd.py and check_project_usd_schema.py.
Same-revision multi-format delivery and scoped independent synthetic readers exist.
Remaining: complete portable IFC separation, every required hierarchy/symbol/
title/north/legend feature and independent DXF/IFC/print/CI corpus, real scan
comparison. Retain all original native USD/OBJ/JSON/report ZIP requirements.

## P1-4 non-LiDAR drawing — missing complete workflow

No complete draw-from-scratch wall/room/opening flow was established by this
inspection. Existing numeric/derived editors are not equivalent. Implement portable
ManualDrawing + shared commands, capability routing, UI and no-scan export corpus.

## P2-1 genuine DWG — missing writer; evaluation/hook remaining

Current export code retains explicit DXF/limitations. docs/DWG_OPTIONS.md still
needs actual licensing/platform research and a chosen replaceable hook. A legal
licensed writer needs independent file validation; do not mark unsupported DXF
conversion as DWG support.

## P2-2 local assistant — missing bounded command workflow

TechnicalRoom/TechnicalGoogleAIAccount.swift is an existing technical/account
feature, not proof of the requested on-device command assistant. Verify official
minimum-OS API/model capability, implement optional provider/query/command
boundary, review/diff/Undo and no-provider fallback. No silent source upload.

## Product UI, artifacts and delivery — partial

Existing UI/ and MacUI/ provide platform flows. Expanded contextual tools, iPad
Studio controls and Mac shortcuts need feature-by-feature audit/acceptance.
Initial state/gap/decision/progress/blocker/architecture/device-test documents now
exist; they explicitly expose incomplete work. README evidence inventory and final
report/ten next tasks still need a full requirement audit. Accumulated code remains
dirty and requires scoped review/commits. No installation or push now.
