# Current inspected state — 11 December 2026

Initial Step 0 inventory for the expanded goal. Source inspection proves code
exists; it does not prove complete behavior. This is not an exhaustive audit.
Read assembly/GOAL_AMENDMENT_2026-12-11.md and the dated Mac continuation.

## Build and module boundaries

project.yml defines iOS 18/macOS 15 minimums and Swift language mode 5.9, with
GoogleSignIn and macOS Sparkle dependencies. RoomScanner/ and RoomScannerTests/
feed the app/XCTest targets. No Package.swift was found in the repository file
inventory for independently reusable engine packages. Portable extraction is
remaining work, not an already completed architecture.

Domain/Geometry.swift imports Foundation and simd. Assembly code such as
ProjectLayoutRevision.swift uses Foundation. The app domain is not yet a tested
no-Apple-import SwiftPM boundary. Export/PlanRenderer.swift imports CoreGraphics,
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
preceded the latest delta. See PROGRESS.md for exact log scope. The full expanded
backlog has not passed and the current dirty tree is not a committed release.

Open: original native house/attic replay, general noisy topology/reconstruction,
physical scan/measurement/gesture/transfer gates, reusable packages, common typed
commands, comprehensive cleanup and manual drawing, local AI and genuine DWG
options. No certified/DIN/physical-accuracy claim is established.
