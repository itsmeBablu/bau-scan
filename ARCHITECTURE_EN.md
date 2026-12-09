# Architecture — dWalkScan (source of truth)

**Platforms:** iPhone (iOS 18+, LiDAR) scans, views, exports · Mac (macOS 15+) views, measures, exports, prints, auto-updates via Sparkle · iCloud Drive syncs both and exposes files to third-party apps. One shared codebase, two XcodeGen targets (`RoomScanner`, `RoomScannerMac`), one SPM dependency (Sparkle, Mac only). Public repo `BabuReddy/dWalkScan`, landing page on GitHub Pages (`/docs`).

_Mirror: `ARCHITECTURE.md` (French). Edit both in the same change._

9 December local assembly continuation: app-owned ARView presentation now hosts
the same coordinator-owned ARSession with RoomCaptureSession/RoomBuilder, keeping
one Finish and StructureBuilder assembly. Capture lifecycle integration is device
validation pending. Derived capture drafts, joint placement/opening records and
corrections live outside unchanged native scan packages. Project exports use
direct named USD geometry, confirmed stair void cuts and optional source evidence.
See `docs/assembly/IMPLEMENTATION_STATUS_2026-12-09.md` for exact scope and unrun
Apple/reader checks; the full goal is not complete.

2 December local refinements: PlanWindowSymbol and explicit `planCut` wall solids
separate 2D windows from hatches while 3D keeps its original sill/lintel solids.
Technik coverage/depth-agreement helpers are Foundation-only, transient guidance;
incremental anchor candidates, coalesced annotation checkpoints and background map
archiving target smoothness without altering House capture or native formats.
See `docs/CAPTURE_REFINEMENTS_2026-12-02.md`; Apple builds/device results are pending.

Approved 1 December 2026: whole-project AirDrop uses an independent `.dwalkproject`
document package (original native packages, Studio sources, notes and exports).
ProjectTransferPackage/ProjectPayload validate and publish it; ProjectReceiptStore
adds a separate Received receipt. ProjectBinStore journals recoverable project
removal with five-day retention and foreground cleanup. Existing native formats
and capture lifecycles are unchanged. See `docs/PROJECT_TRANSFER_AND_BIN.md` for
the format, conflict/recovery limitations, install defaults and unverified checks.

Build audit correction (Phase 0): `project.yml` currently defines GoogleSignIn on
both targets and Sparkle on macOS, rather than the single dependency described in
the historical overview above. Swift language mode is 5.9. The baseline CI uses
the default toolchain on macos-26; minimum deployment targets remain iOS 18/macOS
15. Newer UI APIs also have compiler/platform guards; old-toolchain compatibility
has not been established by this audit.
Apple builds for the quality-review branch are UNVERIFIED on this Windows host.

## Overview

```
SwiftUI UI ─▶ RoomCaptureView (Apple RoomPlan) ─▶ CapturedRoom
                                                     │
                                          FloorPlanBuilder
                                                     ▼
                          House { Story { [FloorPlan] } }  (pivot, pure Swift; v1 = 1 room)
                                                     │
        ┌──────────────┬──────────────┬──────────────┼──────────────┬──────────────┐
   PlanRenderer     SVGExporter   DXFExporter   USDZExporter   JSONExporter   PlanSceneBuilder
   (PDF / PNG /                                 └▶ ModelIOConverter            └▶ RealityView (SwiftUI)
    floor texture)                                  (OBJ/STL/PLY)                 3D orbit · 2D top-down · AR (iOS)
                                                     │
                                        ExportService ─▶ ShareLink
                                                     │
                RoomStore ─▶ StorageLocation (iCloud ubiquity container │ local fallback)
                  <container>/Documents/Rooms/<uuid>.roomscan  ·  <container>/Documents/Exports/<Room>/
                  UbiquityMonitor (NSMetadataQuery, download, conflicts)  ⇄  iPhone ↔ Mac ↔ Files / Finder
```

## Layers

| Layer | Folder | Responsibility | Depends on |
|---|---|---|---|
| App | `RoomScanner/App` | Entry point, global observable state, dependency injection | UI, Storage |
| Scan (iOS only) | `RoomScanner/Scan` | Wraps `RoomCaptureView`, **owns the injectable `ARSession`** (shared frame for multi-room v2), delegate → `CapturedRoom`, error mapping | RoomPlan, ARKit |
| Domain | `RoomScanner/Domain` | `ScanInput` (neutral scan snapshot), `FloorPlan` / `House` / `Story` pivot types, `FloorPlanBuilder` (ScanInput → 2D projection), `WallGeometry` (wall boxes / panels shared by viewer and mesh export), `Measurements`, `RoomNaming`; v2: `StructureInput` (per-room scans in a shared world frame + merged surfaces), `StoryDetector` (stories from floor heights), `HouseBuilder` (StructureInput → `House`) | Foundation, simd only (RoomPlan types are consumed at the boundary) |
| Viewer | `RoomScanner/Viewer` | `PlanSceneBuilder` (House → RealityKit entities), `ViewerView` (SwiftUI `RealityView`, shared iOS/macOS), `ViewerMode` (3D / 2D zenith camera), `ARPlacementController` (iOS: `SpatialTrackingSession`, plane anchors, 1:20 / 1:50 / 1:1), `ViewerControls` | Domain, RealityKit, Export (floor texture from `PlanRenderer`) |
| Export | `RoomScanner/Export` | `ExportFormat` (groups, `UTType`), `ExportService` (temp folder, sanitized file names, `availableFormats`), `PlanRenderer` (PDF/PNG/thumbnail/floor texture), `SVGExporter`, `DXFExporter`; USDZ copied from the package; `PlanMeshBuilder` + `MeshWriters` (OBJ/STL/PLY from the plan), `ModelIOConverter` (scan mesh) | Domain, Core Graphics, Model I/O, RoomPlan (USDZ) |
| Storage | `RoomScanner/Storage` | `RoomStore` (CRUD of `.roomscan` and `.housescan` packages, iCloud activation/switch, import, exports to `Exports/<Room>/`), `RoomPackage` (UTType, `NSFileCoordinator`), `StorageLocation` (iCloud or local root), `RoomRecord`, `CloudAvailability` (container resolution off main thread, `setUbiquitous` migration), `UbiquityMonitor` (`NSMetadataQuery` → `CloudItemStatus`, auto-download), `ConflictResolver` (`NSFileVersion`, newest wins, "(conflict)" copy with new UUID) | Domain, Export (thumbnail), Foundation |
| Sync | `RoomScanner/Sync` | `UbiquityMonitor` (`NSMetadataQuery` live list, download-on-demand, per-room status), `CloudAvailability` (iCloud ↔ local switch, migration), `ConflictResolver` (`NSFileVersion`) | Storage, Foundation |
| MacUI | `RoomScanner/MacUI` (macOS target only) | `MacRootView` (`NavigationSplitView`, search, context menu, package drag), `MacAppState` (selection + menu actions via `focusedSceneValue`), `MacMenuCommands` (⌘O import, ⌘E export + per-format submenu, ⌘P print, ⇧⌘R Reveal in Finder, open library folder), `PrintController` (`NSPrintOperation` on the vector PDF), `DragExportProvider` (`NSItemProvider.registerFileRepresentation`, generated on demand), `OpenWithMenu` (`NSWorkspace.urlsForApplications(toOpen:)`), `MacEmptyStateView`, `UpdaterController` (Sparkle `SPUStandardUpdaterController`, started only when `SUPublicEDKey` is present) | UI, Export, AppKit, Sparkle |
| UI | `RoomScanner/UI` | SwiftUI screens: list (delete confirmation, settings), detail (Plan 2D / 3D / Measures), export sheet, `CloudStatusBadge`, error screens, `SettingsView` (iCloud toggle, folder, updates on Mac, about) | App, Domain, Export, Storage, QuickLook |

Rules: **Domain, Export, Storage and Sync never import SwiftUI, UIKit or AppKit**; Viewer's `PlanSceneBuilder` is pure RealityKit (testable), only `ViewerView`/`ViewerControls` are SwiftUI; Export depends on RoomPlan only in `USDZExporter`; `PlanRenderer` is pure Core Graphics (`CGContext` PDF and bitmap) so it renders identically on both platforms; `Scan/` and `ARPlacementController` are excluded from the macOS target (RoomPlan does not exist on macOS, verified).
Everything below UI is testable on the simulator from JSON fixtures.

## Key types

- `CapturedRoom` (Apple, `Codable`) — persisted as-is in `room.json`; source of truth for v2 merging. **Readable on iOS only** (RoomPlan does not exist on macOS).
- `ScanInput` — platform-neutral snapshot of a scan (`ScanSurface`/`ScanObject`: category, `dimensions`, `transform` simd, confidence, parent id, polygon corners). Produced by `CapturedRoomAdapter` (`Scan/`, iOS); the only input of `FloorPlanBuilder`; what tests and fixtures use on both platforms. Persisted as `scan.json`.
- `House` — `stories: [Story]`, `Story` — `index, rooms: [FloorPlan]`. Every renderer, scene builder and exporter takes a `House`; v1 always holds one room (D14).
- `FloorPlan` — `walls: [Wall]`, `openings: [Opening]`, `objects: [PlacedObject]`, `floorPolygon: [Point2D]`, `ceilingHeight: ClosedRange<Double>`, `bounds`, `transform` (placement in the house frame, identity in v1). Metres, `Double`, `Codable`, `Equatable`. Persisted as `plan.json` (with `schemaVersion`) so the Mac can read it without RoomPlan; recomputed from `room.json` on iPhone when the schema changes.
- `RoomMeasurements` — area (shoelace), perimeter, ceiling min/max, per-element lists.
- `HouseMeasurements` — house floor area as the **union** of the rooms of each storey (storeys are added, since they stack in plan), room and storey counts. Adjacent rooms overlap slightly (wall thickness, imprecise scan outlines), so summing their areas double-counts — measured at +2.14 m² on the first real house (D27). `Polygon2D.unionArea` runs inclusion–exclusion and only ever clips by a triangle, the one case where Sutherland–Hodgman is valid.
- `RoomNaming` — a room is named from **every** RoomPlan section of its capture ("Dining room / Kitchen"): one `CapturedRoom` can carry several sections. `.unidentified` is dropped as soon as another section exists; duplicates get a counter ("Bedroom 2").
- **No house-level de-duplication (D26)** — on the first real `CapturedStructure`, no wall identifier is shared between two rooms: `StructureBuilder` drops 7 per-room walls and synthesises 3 (52 → 48), and merges the 3 room floors into 1. Doors, windows, openings and objects pass through unchanged. The party wall is therefore a rebuild, not a duplicate we could detect — `StructureInput.mergedWalls` / `mergedFloors` carry Apple's merged surfaces for house-level geometry; per-room `FloorPlan`s stay the source for everything per-room.
- `ExportFormat` — `pdf, png, svg, dxf, usdzParametric, usdzMesh, obj, stl, ply, json, zip` with `UTType`, extension, localized label.
- `RoomRecord` — `meta.json`: `id, name, createdAt, label, areaM2, storyIndex, schemaVersion`.
- `RoomPackage` — the `.roomscan` package (UTType `io.github.itsmebablu.dwalkscan.room`, conforms to `com.apple.package`): `room.json`, `room.usdz`, `meta.json`, `thumbnail.png`. Seen as one file in Files/Finder; double-click opens the Mac app; AirDrop-able.
- `StorageLocation` — protocol over the storage root: iCloud ubiquity container (`iCloud.io.github.itsmebablu.dwalkscan`) when `ubiquityIdentityToken != nil`, else local Documents.

## Coordinate conventions

- RoomPlan: Y up, floor = XZ plane, metres. Surface `transform` (4×4) + `dimensions` (width, height, depth).
- Wall segment: centre `(t.x, t.z)`, direction = column 0 of `transform` projected on XZ; endpoints = centre ± dir × width/2.
- Plan 2D: `x_plan = x_room`, `y_plan = −z_room` (top-down view). Wall graphic thickness: constant 0.10 m (RoomPlan does not measure it).
- Window sill height = `(t.y − height/2) − floorY`.

## RealityKit viewer (D13)

- SwiftUI **`RealityView`** (iOS 18+ / macOS 15+ — the reason for the deployment targets), one component shared by both platforms. `content.camera = .virtual` for the 3D and 2D modes with the built-in `realityViewCameraControls(.orbit)` / `.pan` + `.dolly`; `content.camera = .spatialTracking` for AR on iOS (camera passthrough, `SpatialTrackingSession`, `AnchorEntity(.plane(.horizontal, …))`).
- Scene is **parametric**, built from `House` by `PlanSceneBuilder`: one root entity per house, one child per room (positioned by `FloorPlan.transform`); walls = `generateBox` (length × height × 0.10 m), walls with openings split into 3 boxes + panel (door: thin brown box; window: translucent blue box); floor = `generatePlane` textured (`UnlitMaterial`) with the 2D plan PNG from `PlanRenderer`; objects = grey translucent boxes + label; optional 3D dimension labels.
- Modes: **3D** (`.virtual`, orbit controls), **2D** (`.virtual`, zenith `PerspectiveCamera`, walls flattened to 0.02 m, pan/dolly only), **AR** (iOS only — `.spatialTracking`, horizontal plane anchors, tap to place at 1:20 / 1:50 / 1:1, drag / two-finger rotate). Switching modes only changes `content.camera`, the virtual camera and wall visibility; entities are built once.
- QuickLook on `room.usdz` kept as a secondary "Quick preview" button.

## Export specifications (summary)

| Format | Implementation | Units |
|---|---|---|
| PDF | `PlanRenderer.pdfData` — `CGContext` PDF (Core Graphics / Core Text), A4 landscape, standard scale (1:20/25/50/100), title block; also used for Mac printing | pt (drawing in m → scaled) |
| Floor texture | `PlanRenderer` "texture" mode (no title block), consumed by `PlanSceneBuilder` | px |
| PNG | `PlanRenderer.pngData` — `CGContext` bitmap @3× + `CGImageDestination` | px |
| SVG | `SVGExporter` text writer, `viewBox` in mm (y flipped), `<g id>` floors/objects/walls/doors/windows/openings/dimensions/text, arrow markers, door swing `<path>` arc | mm |
| DXF | `DXFExporter` R12 ASCII: `HEADER` (`$ACADVER` AC1009, `$INSUNITS`=6, `$EXTMIN/MAX`), `TABLES` LTYPE/LAYER (WALLS, DOORS, WINDOWS, OPENINGS, FLOOR, OBJECTS, DIMENSIONS, TEXT)/STYLE, `ENTITIES` (walls and objects as closed `POLYLINE`, door `ARC`, dimension `LINE` + ticks + centred `TEXT`) | m |
| USDZ | `CapturedRoom.export(to:exportOptions:)` at scan time: `.parametric` → `room.usdz`, `.mesh` → `room-mesh.usdz`; exports copy them (Model I/O cannot write USDZ, verified) | m |
| OBJ/STL/PLY | default: `PlanMeshBuilder` (`TriangleMesh` from `House`: wall boxes via `WallGeometry`, door/window panels, polygon floor slab, objects; groups walls/doors/windows/floor/objects) + `MeshWriters` (OBJ text, STL binary, PLY ASCII); option "scan mesh": `ModelIOConverter` (`MDLAsset(url: room-mesh.usdz).export(to:)`), off main thread | m, y up, z = −y_plan |
| ZIP | `ArchiveExporter`: every export + localized `README.txt` in `<Room>/`, zipped through `NSFileCoordinator(.forUploading)` (no dependency, iOS + macOS) | — |
| JSON | `plan.json` content (`FloorPlan`, `RoomPackage.encoder`) — readable on both platforms, unlike Apple's `room.json` | m |
| ZIP | all of the above + README.txt | — |

## Storage layout & iCloud sync (D6, D16, D17)

```
<root>/Documents/                      root = iCloud container (shown as "iCloud Drive / dWalkScan") or local fallback
  Rooms/<uuid>.roomscan/               package = one file in Files / Finder
    room.json       CapturedRoom (source of truth; iOS-only readable)
    scan.json       ScanInput (neutral snapshot)
    plan.json       FloorPlan (schemaVersion) — read by the Mac and the exporters
    room.usdz       parametric export, written at save time
    room-mesh.usdz  raw scan mesh (optional, iPhone capture only)
    meta.json       RoomRecord
    thumbnail.png   600×400 plan preview
  Exports/<Room name>/<Room name>.pdf|dxf|svg|usdz|obj…   "Save to iCloud Drive" — readable by any 2D/3D app on both devices
  Houses/<uuid>.housescan/             v2 — one package per house (UTType io.github.itsmebablu.dwalkscan.house)
    meta.json             HouseRecord (name, room/story counts, area)
    house.json            House (stories → FloorPlans, shared world frame) — rebuilt from structure.json when present
    structure.json        StructureInput (neutral: per-room ScanInputs + merged surfaces)
    structure-apple.json  CapturedStructure (iOS-only readable; source of truth)
    rooms/<uuid>.roomscan nested room packages (not listed as standalone rooms)
    house.usdz            parametric export of the whole structure
    thumbnail.png         ground-floor preview
```
- Root chosen at launch by `StorageLocation`; local → iCloud migration offered when iCloud becomes available.
- Live listing via `NSMetadataQuery` (ubiquitous documents scope, `*.roomscan`), status badge from downloading/uploaded keys; download-on-demand with `startDownloadingUbiquitousItem`.
- Every read/write goes through `NSFileCoordinator`; a package is written in one coordinated operation so it arrives complete on the other device.
- Conflicts (`NSFileVersion`): newest wins, the other is kept as `<name> (conflict).roomscan` — a scan is never lost.
- Info.plist on both targets: `NSUbiquitousContainers` with `NSUbiquitousContainerIsDocumentScopePublic = true`, `NSUbiquitousContainerName = "dWalkScan"`; `UTExportedTypeDeclarations` for `.roomscan`; Mac adds `CFBundleDocumentTypes`.
- Entitlements: iCloud Documents + container `iCloud.io.github.itsmebablu.dwalkscan` (both — created automatically by `xcodebuild -allowProvisioningUpdates`, as for TheNews); Mac adds App Sandbox, user-selected files r/w, print, network client, Sparkle mach-lookup exceptions (`-spks`, `-spki`); a `-Release.entitlements` sets `icloud-container-environment = Production` for the DMG.
- Temporary exports live in `tmp/` and are regenerated on demand. iOS keeps `UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace` for the local fallback folder.

## Error handling

`enum AppError: LocalizedError` — `unsupportedDevice`, `cameraDenied`, `scanFailed(RoomPlan.Error)`,
`exportFailed(format, underlying)`, `storageFailed`, `cloudUnavailable`, `downloadFailed`, `conflictResolved(kept:)`. `room.json` is written **before** any conversion so
an export failure never loses a scan. RoomPlan errors are mapped to human-readable localized messages.

## Mac auto-update (D18)

Sparkle 2 (SPM, Mac target only). `SUFeedURL` → `appcast.xml` at the repo root on `main` (raw GitHub); `SUPublicEDKey` embedded; the EdDSA private key lives in the login keychain (account `RoomScanner`), generated **once** and backed up — never regenerated. Sandboxed app → `SUEnableInstallerLauncherService = YES`. `Scripts/release.sh` (from `Templates/Scripts/release-full.sh`) builds, signs (Developer ID, hardened runtime), notarizes, staples, packages the DMG into `release/`, runs `sign_update` and rewrites `appcast.xml`.

## Delivery (D19)

Public repo `BabuReddy/dWalkScan`. One branch per phase `feat/phase-N-<name>` → PR → merge to `main`, chained without intermediate approval; tags and GitHub Releases are always confirmed by Vincent. Landing page `docs/index.html` (GitHub Pages from `/docs`, trilingual, hub `assets/base.css`), a row in the `BabuReddy.github.io` hub and an entry in the profile README.

## Testing strategy

- Simulator **and macOS** (same test sources run on both): unit tests for Domain (fixtures + synthetic rooms), golden-file tests for SVG/DXF,
  structural DXF validation, PNG sanity, `PlanSceneBuilder` entity count/placement, `RoomStore`/`RoomPackage` on a local `StorageLocation` in a temp directory, `ConflictResolver` with mocked versions.
- Device: manual checklist (scan accuracy vs tape measure < 2 %, each export opened in an external
  reader: Preview, LibreCAD/QCAD, Blender, Files; iCloud round-trip iPhone → Mac < 1 min, airplane-mode fallback, `.roomscan` AirDrop import; Mac double-click, ⌘P, drag & drop, Open With).

## Decisions log

See §3 of the design spec (`docs/superpowers/specs/2026-09-05-3dscanner-design.md`): D1 RoomCaptureView,
D2 SwiftUI, D3 pivot model, D4 hand-written 2D writers, D5 Model I/O for OBJ (glTF v2), D6 file storage,
D7 single room v1, D8 share sheet, D9 metric units, D10 no SPM deps, D11 fr/en, D12 naming (to confirm),
D13 RealityKit `ARView` viewer (3D / 2D / AR) built parametrically from `House`, D14 house-ready aggregate `House` + shared `ARSession` from v1,
D15 Mac companion on the shared codebase (two targets, pure Core Graphics renderer, no scan on Mac), D16 iCloud Drive ubiquity container as primary storage with local fallback (CloudKit rejected: exposes no files to third-party apps), D17 `.roomscan` package type,
D18 Sparkle auto-update on Mac, D19 public repo + branch per phase + landing page.

## v2 readiness (whole house)

- Scan flow v2 (done, device validation pending): `ScanCoordinator(mode: .house)` keeps one `ARSession` across rooms (`RoomCaptureView(frame:arSession:)`, `stop(pauseARSession: false)`), accumulates `CapturedRoom`s, then `StructureBuilder(options: [.beautifyObjects]).capturedStructure(from:)` → `CapturedStructure` → `CapturedStructureAdapter` → `StructureInput` → `HouseBuilder` → `HousePackage.assemble` → `.housescan`. `ScanView` drives it with "Room done" / "Next room" / "Finish the house"; the library toolbar offers "Scan a room" / "Scan a house" (`ScanMode`).
- Downstream: `PlanRenderer`, `PlanSceneBuilder` and every exporter iterate over `house.allRooms`. Houses get one PDF page per story (`PlanRenderer.pages(of:)`, PNG pages stacked vertically) and a pastel floor tint per room (`PlanRenderer.roomPalette`, applied to the 2D plan and to the 3D floor texture); `HouseDetailView` filters plan, viewer and measures by story.
- Storage v2 (done): `Documents/Houses/<uuid>.housescan/` packages (`HousePackage`, `HouseRecord`); `RoomStore` exposes `houseRecords`, `saveHouse`, `house(for:)`, `importAny`; `LibraryItem` (room | house) drives the two-section library on iOS and the Mac sidebar; `ExportSubject` (room | house) is the single input of `ExportService`, `ExportSheet`, `DragExportProvider` and the archive README. Remaining: multi-room capture on iPhone (`CapturedStructureAdapter`), shared-wall dedup, `.housescan` conflict resolution.

## Design system — S0 audit (2026-11-26)

S1 implementation: the existing AppTheme.swift now lives in DesignSystem/, alongside
DS.swift, fixed ExportPalette.swift and Colors.xcassets. AppTheme is a compatibility
facade over the same tokens, not a parallel theme. DS namespaces color roles,
spacing, radii, stroke, shadow, system typography, accessible sizes and Reduce
Motion-aware animation. ScaledSizes provides a Dynamic Type-relative thumbnail.
ColorToken.platformColor bridges the named assets for UIKit/AppKit rendering.

AccentColor is the single app accent: dark amber on light surfaces, brand-family
yellow on dark surfaces, with explicit increased-contrast variants. Brand remains
#facc15 fill with dark OnBrand. Root application scenes apply dsAppTheme once;
eight blue overrides are removed. Recording and camera indicator roles are the
only centralized semantic tint exceptions. The native prominent-control helper
retains system button layout and chooses OnAccent/OnRecording labels for contrast.
No navigation, tab, list, sheet or AR lifecycle is replaced. Existing fixed export
palette constants remain independent of appearance, and exporter source is unchanged.

Add a color by adding all four variants to Colors.xcassets and a ColorToken case;
add its supported foreground/background pairs to contrast tests. Use semantic
system-font tokens, never fixed text sizes. Add future reusable styles beside
AppTheme; evolve liquidGlass instead of adding another material stack. S2 components
and S3 remaining-view migration are pending. S0 inventory below is historical.
Apple builds, resolved-color Swift tests and visual checks remain unverified.
Source snapshot: UI redesign Phase 0 commit `268505c`. S0 changes documentation only.
Reuse `UI/AppTheme.swift` and its liquidGlass modifiers; there is no second theme.
The intended destination is `RoomScanner/DesignSystem/`, shared by both targets.
Lexical counts below are candidates, not AST findings or approved exceptions. They
include platform/3D colors; comments/strings and multiline variants may affect matching.
| Pattern | Occurrences | Files |
|---|---:|---:|
| RGB Color literals | 6 | 2 |
| Named color candidates | 86 | 37 |
| Fixed system font sizes | 9 | 7 |
| Literal corner radii | 31 | 14 |
| Literal padding | 82 | 23 |
| Material backgrounds/fills | 41 | 15 |
| Button styles | 59 | 26 |
| Tint modifiers | 11 | 11 |
| Root blue tint | 8 | 8 |
| Shadows | 3 | 3 |
| Animations | 2 | 2 |

Blue count includes one root `.tint(.blue)` (`UI/RootView.swift:36`) and seven
per-view overrides. `AccentColor.colorset` currently defines one universal yellow
(#facc15 approximately), without dark or high-contrast variants. `AppTheme` duplicates
that fixed RGB palette in SwiftUI, CGColor and platform colors. This conflicts with
forced blue and cannot yet provide contextual contrast. S1 must keep brand yellow
as a fill with dark OnBrand, select contrast-tested link/icon Accent variants, and
remove per-view overrides. No color/contrast correction has been applied in S0.

### Classification before migration
- UI candidates: statuses, recording controls, cards, badges, lists, inspectors,
  photo controls and toolbars should use semantic tokens/styles. Native buttonStyle
  usage is legitimate; centralization should preserve native controls and actions.
- Icon sizes: seven of the nine fixed-font candidates appear to size glyphs; retain
  centrally named icon-size tokens after context review. The two Plan2DView text
  labels (lines 58/75) need separate Dynamic Type/plan-overlay review. No blanket
  exemption for every fixed font is approved.
- SceneKit/RealityKit/ARKit: mesh materials, marker textures, confidence colors and
  native overlay geometry can legitimately need platform color/geometry values.
  Examples: Viewer/AnnotationIcon, TechnicalRoom/Capture/TechnicalRoomScanCoordinator,
  HouseRadiators/Capture/HouseRadiatorScanCoordinator and SceneEditing/StudioEngineering.
  Review individual render expressions; surrounding SwiftUI HUDs are not exempt.
- Exports: Export/PlanRenderer, SVGExporter, DXFExporter and TechnicalMeshExporter
  have fixed drawing/format colors. PlanSceneBuilder also consumes plan textures.
  Preserve their output bytes/palettes independently of UI appearance. Future
  ExportPalette must not depend on SwiftUI or dynamic theme assets. Raw CGColor
  literals are intentionally outside the SwiftUI Color(red:) count.
- Existing AppTheme material/shadow implementations are centralization candidates.
  Do not add new material layers or custom navigation chrome. S2 evolves these
  existing modifiers; S0 has not changed their appearance.
- Motion review: Plan2DView animation and ScanPhotoButton feedback are the two
  explicit animation calls found. Both require Reduce Motion review.

### Files containing matches
Paths below are relative to `RoomScanner/`. Category counts are per file and may
overlap. Blue is included in Tint; Color also includes render-only candidates.
| File | Categories (occurrences) |
|---|---|
| `HouseRadiators/Capture/HouseRadiatorScanCoordinator.swift` | Color:1, Radius:1, Padding:1, Material:1 |
| `HouseRadiators/Capture/HouseRadiatorScanView.swift` | Color:2, Button:2, Tint:1, Blue:1 |
| `HouseRadiators/HouseRadiatorViews.swift` | Color:3, Tint:1, Blue:1 |
| `MacUI/MacRootView.swift` | Radius:2, Padding:2 |
| `MacUI/OrganisedExportSheet.swift` | Font:1, Button:2 |
| `Notes/ProjectVoiceNotesView.swift` | Color:1, Padding:1, Button:1, Tint:1 |
| `Notes/VoiceNotePlayerSheet.swift` | Color:2, Button:2, Tint:1 |
| `Scan/CapturePins.swift` | Color:3 |
| `Scan/HoldMicrophoneControl.swift` | Color:1 |
| `Scan/LiveScanNotes.swift` | Color:1, Radius:1, Padding:3, Material:5 |
| `Scan/RoomCaptureViewRepresentable.swift` | Color:1 |
| `Scan/ScanRelocalizationProbe.swift` | Color:1, Radius:1, Material:1 |
| `Scan/ScanSaveStatus.swift` | Color:1, Padding:1, Material:1 |
| `Scan/ScanView.swift` | Color:2, Radius:4, Padding:5, Material:3, Button:4 |
| `Scan/TechnicalRoomScanView.swift` | Color:8, Radius:2, Padding:4, Material:4, Button:4, Tint:1, Blue:1, Shadow:1 |
| `SceneEditing/StudioEditorView.swift` | RGB:1, Color:4, Font:2, Radius:9, Padding:33, Material:13, Button:8, Tint:1, Blue:1, Shadow:1 |
| `SceneEditing/StudioEngineering.swift` | Color:1 |
| `SceneEditing/StudioLibraryView.swift` | Color:1, Button:1, Tint:1, Blue:1 |
| `SceneEditing/StudioTechnicalData.swift` | Color:1 |
| `TechnicalRoom/Capture/TechnicalRoomScanCoordinator.swift` | Color:3 |
| `TechnicalRoom/TechnicalAnnotationEditor.swift` | Color:4 |
| `TechnicalRoom/TechnicalGoogleAIAccount.swift` | Button:1 |
| `TechnicalRoom/TechnicalMEPReviewView.swift` | Color:1, Padding:1, Button:1 |
| `TechnicalRoom/TechnicalRoomLibraryView.swift` | Color:3, Radius:1, Padding:2, Button:1, Tint:1, Blue:1 |
| `TechnicalRoom/TechnicalSavedScanView.swift` | Color:1, Padding:4, Material:2, Button:6 |
| `TechnicalRoom/TechnicalSurveyPhotoView.swift` | Color:1, Button:1 |
| `UI/AppTheme.swift` | RGB:5, Color:1, Material:2, Shadow:1 |
| `UI/ExportSheet.swift` | Color:2, Material:1, Button:1 |
| `UI/HouseDetailView.swift` | Radius:1, Padding:3, Material:1, Button:1 |
| `UI/HousePhotosTabView.swift` | Radius:1, Button:1 |
| `UI/Plan2DView.swift` | Color:12, Font:2, Padding:1, Material:2, Button:4, Motion:1 |
| `UI/Projects/ProjectPinsView.swift` | Color:1 |
| `UI/Projects/ProjectPrivacyView.swift` | Color:1 |
| `UI/Projects/ProjectQuantitiesView.swift` | Color:1 |
| `UI/Projects/ProjectScanPreview.swift` | Color:1, Button:1 |
| `UI/Projects/ProjectVerificationView.swift` | Color:1 |
| `UI/Projects/RenovationNavigation.swift` | Font:1, Radius:3, Padding:3, Button:4 |
| `UI/Projects/UnfinishedScansView.swift` | Padding:1, Button:1 |
| `UI/RoomDetailView.swift` | Color:2, Padding:2, Material:1 |
| `UI/RoomListView.swift` | Color:1, Font:1, Radius:3, Padding:1, Button:4, Tint:1, Blue:1 |
| `UI/RootView.swift` | Color:1, Font:1, Padding:2, Button:1, Tint:1, Blue:1 |
| `UI/ScanPhotoButton.swift` | Color:5, Padding:1, Button:1, Tint:1, Motion:1 |
| `UI/SettingsView.swift` | Font:1, Padding:2 |
| `UI/SurveyPhotoGallery.swift` | Padding:2, Button:3 |
| `Viewer/AnnotationIcon.swift` | Color:6 |
| `Viewer/ViewerControls.swift` | Radius:1, Padding:3, Material:1, Button:1 |
| `Viewer/ViewerView.swift` | Color:4, Radius:1, Padding:4, Material:3, Button:2 |

S0 verification: inventory actually generated from tracked Swift source; no app
rendering, contrast resolution, Apple build or Dynamic Type check occurred. No
production line changes, removed component or dependency in S0. S1–S4 are pending;
no app-wide token migration or visual quality claim is made. Physical checks are
listed in `docs/DEVICE_TEST_CHECKLIST.md` as device validation pending.

## UI redesign: scan organization (2026-11-26)

`ScanOrganization` is optional Foundation-only catalogue metadata, keyed by the
unchanged `ProjectReference.id` in `ProjectIndex.scanOrganization`. It contains a
numeric or named level, building, zone, number, kind and optional detected-story
to building-level mapping. Missing metadata means Unassigned, never level zero.
Labels are derived; UUID package paths, raw story indices and geometry are not
modified. Existing custom display names remain until organization is explicitly
saved. Studio references inherit source-scan organization unless independently
labelled. Project report inputs receive resolved catalogue names. Existing export
filename sanitization remains in ExportService/ArchivePath; no second writer.

The shared native setup Form prepares a CapturePersistence draft before either
scanner is presented. The existing ScanSession manifest gains only an optional
validated organization field; old manifests decode unchanged. Labels are copied
to the catalogue before a newly saved scan is marked completed, and during the
existing recovery catalogue transaction. No scan package format, AR lifecycle or
checkpoint policy changes. The independent scanners still own their sessions.

The fixed picker offers levels -3 through 20 plus a named Other level; validated
imported numeric levels outside the picker are retained. Collision checks are
scoped by project/building/level/zone/kind; Keep both never overwrites an item.
Metadata editing includes optimistic conflict rejection and numeric story mapping.
The redesigned dashboard, grouped libraries, artifact identity and project-scoped
preference cleanup remain subsequent UI phases; this is not the completed redesign.

## UI redesign: project overview and navigation checkpoint (2026-11-26)

Projects remains a standalone NavigationStack with no TabView. It offers native
list/grid, persisted sort/layout, search, rename and a scoped entry into the
existing deletion preflight/confirmation flow. The project workspace alone owns
the five iOS 18 Tabs, each with its own NavigationStack and scan destination.

RenovationProjectPage is now a read-only dashboard with an Edit sheet reusing
ProjectDetailsEditor, existing thumbnail gallery, scan statistics and links to
media/notes/report tools. The old editable overview was removed; its conflict-aware
notes editor remains as ProjectWrittenNotesView. ProjectScanSummary reuses
HouseMeasurements and RenovationQuantities. A bounded 128-entry actor cache checks
plan/house file path, size, modification date and filesystem identity during
catalogue reload, decoding only changed plan geometry (no raw capture/media).
Dashboard appearance does not decode packages or create exports. Scan totals are
explicitly sums across potentially overlapping scans; Studio copies are excluded.
The native preview/layout/device checks remain pending; recent media rows and
broader summary counters are still to follow in the media phase.

ProjectScanGrouping derives building/floor/scan sections without changing identity.
ProjectScanLibraryView is shared by the independent House and Technik tabs. Room
names/areas/story indices come from the existing bounded summary cache, not from
package decoding during view rendering. Optional story-level mappings affect labels
only. Scan context menus remain on the shared entry row; + uses durable setup.

Dashboard evidence previews use a 16-project metadata-only revision cache, keeping
at most six photo references and three note records per project. Existing file
readers remain authoritative. InlineVoiceNoteRow is shared between the voice library
and dashboard; starting another playback intent prevents late older clip loads
from taking over. No image or audio upload is performed by these components.

SelectedPhotosExporter is an export-only handoff over lazy ProjectPhotoAsset
references. It serially reads selected JPEGs into a temporary staging tree, reuses
the existing camera/index record contracts and verifies SHA-256 inventory entries
before the existing atomic ZIP writer publishes the file. Native scan formats are
unchanged. Selection export uses building/floor/room folders with original photo
numbers and explicit Unassigned legacy levels; raw camera poses remain Y-up metres.

Export selection is now side-effect free. ExportSheet and project deliverables use
explicit generation with per-request identity and worker cancellation. The project
export library reads file metadata only, categorizes saved types, and reuses native
Quick Look/Share/fileExporter. ProjectArtifacts' coordinated rename/remove methods
operate only on checked regular files directly inside that project's Exports folder;
no source packages or legacy files are automatically removed. Logical export reuse
and revision indexing remain pending; the legacy save API still creates UUID files.

Project details use an optimistic baseline via ProjectIndexStore.updateDetails,
inside the existing coordinated index transaction. A stale save preserves the
local draft and surfaces conflict instead of overwriting another window. The edit
sheet owns dirty-close confirmation. Studio's existing action methods back the
floating control layout; macOS uses only its native inspector presentation.

ProjectPreferenceResolution is pure Foundation and side-effect free. SwiftUI scopes
project preferences/locale around a project and its capture presentation; app defaults
remain fallback values. A prepared capture includes its resolved library location;
a local override creates a separate RoomStore instead of changing the app's browsing
store. Native format/AR state stays independent. Technical capture retains local
storage; requesting iCloud for House requires an already connected app library.

Project deliverable reuse is an export-only contract: ProjectExportRequest hashes a
validated selected-project metadata subset and referenced source contents, with a
bounded filesystem-revision hash cache. ProjectArtifactIndex is optional and lives
under that project's Exports folder. It maps logical requests to checksum-verified
readable revision files; native scan formats are unaffected. Existing UUID artifacts
remain visible. ProjectArtifactGenerator rechecks source/catalogue revision after
generation and publishes through a coordinated index transaction. Missing, modified
or renamed exports are handled without overwriting user files; index failure rolls
back the new file where possible. Crash leftovers are retained for manual review.

Export filenames now derive from real project/source names, with numeric versions
for changed content; request digests stay internal to the artifact index. Publication
also compares byte size and SHA-256 against existing same-extension exports so a
new logical label cannot duplicate identical data. Shared-file records are updated
together on rename/delete. RoomStore's export-only save path similarly deduplicates
and preserves changed versions through SavedExportFiles, without changing capture.

Written and voice libraries are two views over existing ARNote records, not separate
schemas. NoteTextEditor is shared; written-part deletion is conflict-checked and
preserves audio/transcripts. New nonspatial written notes link to a source scan and
optional room/explicit level; building/zone metadata stays on the scan catalogue.
Project prose stays in RenovationProject.notes. The existing player sheet reuses
the durable revision outbox for replacement audio, with in-memory retry and dirty
close guards; recording does not silently save text drafts.

PhotoArchiveLayout now owns export photo folder naming across selection, all-photo,
project bundles and individual scan ZIPs. It groups by stable source/room identities,
uses explicit building-level mappings when available, retains original numbering,
and resolves same-name rooms without overwrites. Unassigned remains explicit for
legacy scans. The existing photo-index/camera record contracts retain their fields;
only export-relative paths change, never native package paths or camera coordinates.

AnnotationPresentation in DesignSystem owns native camera/waveform symbols and
symbolic direction-guide presentation constants. AnnotationIcon produces transparent
textures reused by RealityKit/SceneKit; marker identifiers/collision targets remain.
Plan2DView renders a paper drafting style with transparent evidence glyphs and a
camera-axis direction outline. These changes affect presentation only, not recorded
camera transforms, coordinates or export geometry. DS root appearance follows app
System/Light/Dark selection; media paper surfaces remain intentionally white.

ProjectScanExportSheet is a presentation adapter around existing exporters and
package readers. ProjectScanRemoval is a separate checked catalogue transaction:
one exact source/design item is moved to sibling hidden trash, dependent Studio
sources are protected, and notes/shared artifacts remain. Catalogue failure rolls
back the move. Trash is retained rather than purged. No native scan schema or
capture/session lifecycle changes are part of these library actions.

## Core consolidation checkpoint — 2026-11-26 (Apple verification pending)

The following shared authorities replace duplicated plumbing while native package
schemas and independent House/Technical Room capture lifecycles remain unchanged:

- `PackageReplacement.commitPrepared`: rename/rollback primitive. Each package
  keeps its existing validation, file coordination and backup recovery convention.
- `PackageCatalogue`: room/house/technical metadata enumeration and identity/version
  diagnostics. Stores retain library-root selection, migration and presentation;
  this is not a second persistent catalogue or an iCloud availability cache.
- `BackgroundWork`: detached encoding/I/O ownership with cancellation forwarding
  and a final cancellation check. Durable note saves retain their existing recovery
  policy; cancellation is not a rollback guarantee for blocking Foundation calls.
- `PhotoImageProcessor` and `PhotoThumbnailCache`: bounded, orientation-aware image
  processing and one actor-owned thumbnail cache. House photos use lazy source
  references and the existing project gallery. Raw frame/depth capture adapters
  remain separate and imported-photo processing does not control an AR session.
- `OperationLifetime`: transient voice-library operation identity. A slow-write
  warning never releases writer ownership or permits an overlapping retry.
- `ScanDetailControls`: shared Room/House toolbar, tab picker and Mac shortcuts.
  House-only levels, radiators and per-room actions stay in the House adapter.
- `StudioSceneController`: still the viewport authority. Object-only changes patch
  affected nodes when all non-object state is equal; other changes use the existing
  full scene builder. No new geometry engine or persistence format is introduced.

`PerformanceTrace`, the iOS MetricKit receipt subscriber, synthetic performance
workloads and manual diagnostics workflow prepare measurement. No measured speed,
memory, accuracy or standards-compliance result has been established on Windows.
Source/backend checks cannot substitute for both Xcode schemes or physical-device
capture/audio/iCloud testing. See `docs/QA_VALIDATION_REPORT.md` and `runChecks.md`.

Requested output/presentation additions: min/max room height in Excel-readable CSV;
window symbols projected onto resolved host walls without rewriting raw openings;
an explicit PDF-photo option participating in export reuse identity; and Studio
tile presets/wood direction using existing design fields. Export generator revision
2 accepts legacy revision 1; native scan schema versions remain unchanged.

Saved 2D/3D views also share `SavedScanEvidence`: notes and photo metadata fail
independently, cancellation propagates, and gallery pages load image bytes lazily.
`RoomStore` owns native `LibraryItem` rename/export preparation; project-index labels
remain separate from package renaming. `Scripts/audit_swift_concurrency.py` supplies
a reproducible, explicitly unreviewed source-site inventory for the remaining audit.

`SavedFileRevision` is the shared regular-file metadata identity for geometry and
evidence summaries, file thumbnails and export hashes. It includes path, byte
count, modification date and file identity so atomic replacements can invalidate
caches even when size/date are preserved. Callers retain safe-path checks, budgets
and coordination; revision metadata is not a content hash or a persistence format.

`NoteSaveWorker` is the common durable note-write boundary for saved and live note
controls. It deliberately awaits a write independent of view cancellation, reloads
the destination before success, and preserves pending drafts on failure. Audio
revision recovery checks the actual destination revision/bytes before outbox cleanup;
superseded audio stays available and reports a conflict. Targeted new-recording
recovery touches only its note ID. Existing recorder/audio-session and AR ownership
remain unchanged. Swift/device validation for these local changes is pending.

Unresolved dual-copy recovery is conservative: when target and backup both exist,
PackageReplacement keeps both and refuses a new replacement with a localized
conflict. Notes use the same guarded publication primitive. Session orphan cleanup
preserves unknown hidden/recovery files. Capture completion states are ordered and
idempotent, without changing either capture engine. Legacy backup paths and native
schemas are unchanged; recovery/device validation remains pending.

Artifact generation revalidates source/request identity for both reuse and fresh
publication. The coordinated artifact writer checks cancellation before index
updates and uses the existing new-file rollback path for pre-index failure.
`ArtifactPublicationBoundaryTests` injects faults without changing production
defaults. Existing files and schema versions are preserved; cross-file snapshot
atomicity and rollback under additional cleanup failures are not guaranteed.
# Assembly measurement terminology (9 December 2026)

- Net room dimensions and area refer to the visible inner finished surfaces.
  Thickness edits must not change those clear dimensions or original polygons.
- Wall thickness describes the total between the two identified finished faces;
  plaster/render/insulation inclusion is unknown unless separately established.
  Observed face spacing without verified independent placement remains assumed.
- Registration RMS/max residuals describe agreement of selected correspondences,
  expressed in cm in diagnostics. They are not physical measurement accuracy.
  Two points or collinear matches cannot reliably expose inconsistency.
- Field-entered reference lengths produce a signed/relative comparison, never
  automatic scale correction. Accuracy remains unknown until independently tested.
- The v3 brief's 5–7 cm house-noise figures and proposed area targets are supplied
  hypotheses, not validated device bounds. No field reference table was provided.
