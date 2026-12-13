# Portable engine extraction plan — 11 December 2026

This is the adopted target architecture. GeometryKit now exists as the first
local production package. PlanCleanup now supplies the pure production endpoint-
repair slice and configurable movement limit; other cleanup algorithms and the
remaining package boundaries are unfinished.
Keep the current house and Technik engines stable. Existing ARCHITECTURE_EN.md
and ARCHITECTURE.md include historical checkpoints; use CURRENT_STATE.md for this
initial current inventory and dated continuation evidence for tested changes.

## Dependency boundaries

- GeometryKit: standard Swift numeric geometry, tolerances, transforms, polygon
  validation/triangulation and immutable value results. No capture/UI/file access.
- FloorPlanModel: stable UUID-bearing rooms/walls/openings/levels/structural
  elements, units, provenance, source references and versioned serializable data;
  depends only on GeometryKit. Existing native package adapters preserve IDs and
  originals; one authoritative model, not parallel diverging representations.
- WallSolver and RoomMerge: pure constraints/registration/junction outputs,
  residual/quality diagnostics and explicit ambiguity; depend on model/geometry.
- PlanCleanup: local product depending only on GeometryKit. EndpointCleanup now
  takes supported wall/opening segments and locks, validates inputs and returns
  explicit before/after endpoint proposals. Adjust Plan uses it in production with
  1/3/5 cm movement limits. It does not own persistence, mutate native data or
  establish measurement accuracy. Shared typed commands, line fitting, angular
  cleanup and collinear merge remain to be implemented.
- A shared command boundary beside the model: typed operations, expected revision,
  validation, before/after diff, lock/conflict checks, inverse or retained snapshot,
  deterministic replay and Undo/Redo. Capture, manual edits and AI use it.
- ManualDrawing: pure editing/drafting state and typed geometry operations using
  those same commands; scan data is optional, not required to create a project.
- Exporters: portable accepted-revision selection, model-space/vector sheet
  descriptions, naming and exporter protocols. Architectural IFC is a separate
  module with stable identity/placement/semantic contracts. Existing Technik IFC
  and Revit adapters retain their current behavior and independent tests.
- PersistenceKit: schema/migration/validation/checksum/transaction contracts and
  portable codecs. Platform adapters own NSFileCoordinator/iCloud/security-scoped
  access and native asset streaming. Bounded reads, backups and stale writes stay.
- AITools, later: bounded project queries/provider protocol and command proposals;
  no arbitrary model mutation, unrestricted source context or required provider.

Apple capture adapters translate observed data; SwiftUI/platform renderers show
engine results; CoreGraphics PDF, USDKit/SceneKit and other native writers adapt
portable export data. Package tests must not secretly compile through Apple imports.

## Migration order and proof

1. Inventory dependency/public-ID/codec requirements and fixtures. Establish
   portable package tests before moving production code. Do not fork the model.
2. Extract a narrow geometry/model slice with adapter equivalence checks for
   stored IDs, coordinates/units, known versions and unchanged native source bytes.
3. Extract supported cleanup/solver/merge operations and shared command validation,
   then route existing editors through it incrementally with stale/Undo regressions.
4. Add manual drawing through that same model/command path and no-scan fixtures.
5. Separate portable exporter contracts/IFC and platform rendering/storage adapters;
   compare independent-reader geometry and actual PDF drawing results.
6. Document public SwiftPM products, supported Swift versions and a minimal future
   SmartBAU Arch consumer example. Do not modify the other repository implicitly.
7. Add optional local AI only after commands are validated and public target-OS
   capabilities are verified. Preserve full no-AI functionality.

Every step requires swift test for the extracted packages plus relevant app
build/regressions. A package manifest alone is not extraction. The expanded goal
still requires field/device acceptance, independent exports and source preservation.
