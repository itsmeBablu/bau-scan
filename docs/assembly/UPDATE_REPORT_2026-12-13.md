# Updates — 13 December 2026

Latest deployment: build3201 installed in-place; v1 remains installed. Remote launch denied by locked iPhone. User requested publishing this checkpoint to main; verify remote SHA separately. This supersedes historical3200/no-push notes below.

## Changes
- IFC: qualified closed, observed single-room attic envelopes now supply actual shell geometry and derived NetVolume, including subdivided floor faces. Unsupported/multiroom/stair cases remain unqualified; provenance distinguishes surrogate geometry and unknown accuracy.
- PLY: bounded numeric formatting cache retained identical numeric output. Synthetic simulator workload improved from 25.596 s to 0.419 s; this is not physical-device performance evidence.
- OBJ: equivalent bounded cache with formatter equivalence and saturation checks; no timing claim.
- Recovery: loaded sidecars must satisfy generator wall-support checks and cannot duplicate finalized apertures. Original capture files remain retained.
- Tests: corrected multi-pitch attic fixture coordinates; strengthened envelope, mesh and recovery regressions.

## Files and line counts
Today's local commit 6f0e81f: **2 files, +44 / -1** (MeshWriters.swift and MeshWritersTests.swift).

Selected current uncommitted implementation/test scope, relative to HEAD:

| File | Added | Removed |
|---|---:|---:|
| RoomScanner/Domain/CaptureObservationRecovery.swift | 6 | 0 |
| RoomScanner/Export/MeshWriters.swift | 10 | 2 |
| RoomScanner/Export/Revit/RevitEnvelopeMapper.swift | 48 | 5 |
| RoomScanner/Export/Revit/RevitHouseMapper.swift | 7 | 4 |
| RoomScanner/Export/Revit/RevitIFCExporter.swift | 6 | 1 |
| RoomScanner/Export/Revit/RevitResolvedHouseMapper.swift | 7 | 3 |
| RoomScannerTests/CaptureObservationRecoveryTests.swift | 17 | 0 |
| RoomScannerTests/MeshWritersTests.swift | 19 | 0 |
| RoomScannerTests/ProjectUSDHierarchyTests.swift | 104 | 0 |
| RoomScannerTests/RevitEnvelopeMapperTests.swift | 108 | 0 |
| **Total** | **332** | **15** |

These uncommitted counts include earlier accumulated edits. There is no clean midnight snapshot, so they are not an exact today-only count and must not be added to the commit count as a unique daily total. Unrelated existing worktree changes are excluded.

## Verification
- Full accumulated iOS baseline: 1,019 tests, six explicit skips, zero failures; predates final mesh/recovery deltas.
- Subsequent focused iOS mesh, attic and recovery suites passed; latest recovery/persistence suite: 21 tests, zero failures.
- Independent reader validation of latest envelope variants remains pending. Physical wall-thickness accuracy and the full master goal remain unfinished.

## Installation
Build 3200 installed in-place and launched successfully on the paired iPhone 14 Pro. Device app inventory confirms build 3200 and the separate v1 app (build 1) both remain installed. No uninstall/reset or push performed.

## Latest counts and verification — refreshed 13 December

Current selected implementation/test/configuration diff against HEAD. Includes earlier accumulated edits; **not an exact today-only count**. Documentation and other unrelated dirty files excluded.

| File | Added | Removed |
|---|---:|---:|
| RoomScanner/Domain/Assembly/JointRoomPlacement.swift | 230 | 17 |
| RoomScanner/Domain/CaptureObservationRecovery.swift | 6 | 0 |
| RoomScanner/Domain/RoomRegionBuilder.swift | 242 | 4 |
| RoomScanner/Domain/TechnicalRoom/TechnicalDepthSnapshot.swift | 12 | 1 |
| RoomScanner/Export/MeshWriters.swift | 10 | 2 |
| RoomScanner/Export/Revit/RevitEnvelopeMapper.swift | 101 | 5 |
| RoomScanner/Export/Revit/RevitHouseMapper.swift | 7 | 4 |
| RoomScanner/Export/Revit/RevitIFCExporter.swift | 8 | 1 |
| RoomScanner/Export/Revit/RevitResolvedHouseMapper.swift | 7 | 3 |
| RoomScanner/Info-iOS.plist | 27 | 0 |
| RoomScanner/Info-macOS.plist | 20 | 0 |
| RoomScannerTests/CaptureObservationRecoveryTests.swift | 17 | 0 |
| RoomScannerTests/ContinuousRoomTests.swift | 139 | 0 |
| RoomScannerTests/JointRoomPlacementTests.swift | 193 | 0 |
| RoomScannerTests/MeshWritersTests.swift | 19 | 0 |
| RoomScannerTests/ObservedPlaneFitTests.swift | 9 | 0 |
| RoomScannerTests/ProjectUSDHierarchyTests.swift | 104 | 0 |
| RoomScannerTests/RevitEnvelopeMapperTests.swift | 160 | 0 |
| project.yml | 12 | 0 |
| **19 files** | **1323** | **37** |

Today-only committed checkpoint remains 6f0e81f:2 files,+44/-1. Do not combine as a unique daily total; files overlap and uncommitted edits lack a midnight snapshot.

Additional updates after build3200: per-frame depth support, divider interior interval fix (trial disabled; bedroom still merged), separate closed attic-shell IFC spaces, simultaneous rigid30-room loop solver with accepted-pose preservation, and DXF drag metadata (no import UI). Full regression:1002 Mac/1026 iOS tests, six explicit skips each, zero failures. Subsequent metadata check:5 Mac UI tests passed. Strict localization/style and10 Node checks passed. Independent reader/physical accuracy gates remain open. No later installation or push; phone3200.
