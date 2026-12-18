# dWalkScan master implementation plan

Updated 12 December 2026. **Active, incomplete.** The user's master goal is the primary scope; the older assembly goal is retained in the final appendix where it supplies additional acceptance requirements. This plan does not narrow the master goal to existing features.

## Governing priority update — measurement first

The [12 December measurement-first update](master/MEASUREMENT_FIRST_UPDATE_2026-12-12.md) supplements the master and supersedes conflicting priorities below. Preserve completed and in-progress work; safely checkpoint frame-evidence metadata before transitioning. See [the dedicated measurement roadmap](MEASUREMENT_ACCURACY_AND_WALL_THICKNESS.md).

Post-scan manual correction clarification: saved House/Room 2D plans now offer Edit dimensions and reuse the optional measurement evidence / Preview / Apply / Accept flow. Locked values and original scans remain protected; project-sheet/native interaction and broader consistency gates remain open. See the dedicated roadmap.

- P0: measurement accuracy, multi-evidence automatic thickness, multi-room/story registration, drift correction, raw depth/calibrated evidence, architectural refinement, independent field measurements, provenance and regression/physical benchmarks.
- P1: Clipper2, professional 2D CAD, OCCT, parametric architecture, Technik/MEP, IFC import/validation and engineering deliverables.
- P2: automatic photographic coverage, textures, visual reconstruction, matched-camera visual validation and additional CAD interoperability.
- P3: detailed AI reconstruction, web digital twins, advanced interior design and browser walkthroughs.

The earlier phase headings below retain implementation inventory; their old priority labels no longer govern scheduling. The complete original master and additional assembly acceptance remain in scope. No survey-grade, DIN, millimetre-accuracy or physical validation claim follows from synthetic tests.

Latest accumulated baselines (12 December): Mac 987 tests and iOS simulator 1011 tests, each with five explicit skips and zero failures. Both Xcode jobs finished with TEST SUCCEEDED. Logs: /tmp/dwalk-20261212-measurement-full-mac.log and /tmp/dwalk-20261212-measurement-full-ios.log. Private-fixture skips and simulator checks do not establish physical acceptance. Trial graph splitting remains disabled; automatic thickness and bedroom/corridor separation are not complete.

Latest graph follow-up: the disabled connected-divider trial subdivides exact observed intersections and supports wall-interior doorway jambs. Twenty focused checks passed on Mac and iOS, plus all-25 private source-preservation replay. Native region metadata is unchanged; the reported bedroom remains merged. Full-suite baselines above predate this trial addition. See PROGRESS.md for logs and scope. No automatic production opt-in.

Latest iOS accumulated regression:1019 tests, six explicit skips, zero failures (13 December; /tmp/dwalk-20261213-envelope-full-ios.log). Closed-gable fixture explicitly exercised. Does not establish independent-reader/physical acceptance or the full goal. See PROGRESS.md for exact skip scope and earlier Mac baselines.

Latest attic-space increment (13 December): accepted floors with separate fully observed closed room shells can now export a BRep/derived NetVolume for every uniquely footprint-matched room. Multiroom shared-roof clipping and stair-space reconstruction remain unfinished; incomplete/inferred/ambiguous shells receive no claimed volume. Both IFC schemas/mapper paths have synthetic regression coverage; external-reader and physical gates remain open. See PROGRESS.md.

Latest full regression (13 December, after joint solver and multi-shell attic IFC work):1002 Mac /1026 iOS tests, each six explicit skips and zero failures. Both jobs terminal. Strict localization/style and10 Node checks passed. Subsequent DXF type-declaration metadata fix passed existing5 Mac UI tests; no import UI added. Full physical/dependency/reader gates remain open. See PROGRESS.md for logs and exact skip/warning scope.

## Authority and change policy

Read [the verbatim master](master/MASTER_GOAL_SOURCE_2026-12-12.md), including all 34 sections and 17 final outcomes. This plan tracks implementation; the source defines acceptance. Preserve the current app, branding, EN/DE, local/iCloud data, UI changes and native capture. No push, hosted publication, private-data upload, release, or unverified dependency integration. Local-first processing and reversible engineering edits remain mandatory. Existing persistence approvals remain applicable; document new contracts and migration/rollback before changing storage.

## Initial audit and baseline — in progress (master sections 2–4)

The repository is a shared SwiftUI iOS/macOS app with Domain/Assembly, TechnicalRoom, Scan, SceneEditing, Storage and Export adapters. GeometryKit and PlanCleanup already exist as local Swift packages; reuse them. Existing project.yml includes GoogleSignIn and Mac Sparkle; its historical 'sole dependency' comment is stale. CAD/BIM/reconstruction integrations listed by the master are not installed merely by recording this plan. Initial official-source/license discovery is in master/DEPENDENCY_AUDIT_2026-12-12.md; detailed implementation/platform/transitive-license audits remain open.

Reviewed capture entry points: Before this master implementation, SurveyPhoto stored pose/displayPose and timestamps without RGB intrinsics or encoded image size; HouseSurveyPhotoCapture uses the existing ARSession and bounded JPEG encoder. TechnicalDepthSnapshot already stores raw depth, confidence, image size, pose and intrinsics; retain it as evidence rather than create a competing depth engine. TechnicalRoomFrameProcessor handles projection and bounded raw-depth sampling. TechnicalRoomKeyframeCollector writes resized sensor pixels with an EXIF display orientation, which calibration must describe explicitly.

The prior 940 Mac / 964 simulator baseline predates recent changes. Build 3197 passed 59 focused checks per platform and was installed in place; this is not a new full baseline or physical accuracy acceptance. New full Mac baseline: 959 tests, four explicitly skipped, zero failures (/tmp/dwalk-20261212-master-baseline-mac.log). This precedes photo calibration. Full iOS suite passed 983 tests, four skipped, zero failures (/tmp/dwalk-20261212-master-ios.log), including the first calibration adapter. Final calibration regressions passed 19 on Mac; final iOS focused suite also passed 19 with no skips/failures (/tmp/dwalk-20261212-calibration-ios.log). Remaining source/dependency audits and field checks are outstanding. README capability claims are inventory, not acceptance proof. Architecture, checks, CI, module/test inventory and reference repository audits need completion before their corresponding new phase is promoted.

Registered raw-depth refinement now has a bounded proposal engine and 32 Mac / 32 iOS synthetic/model checks. It requires reviewed masks and explicit registrations, reuses existing solvers, and never automatically changes approved geometry. Physical benchmarking and automatic wall-thickness acquisition remain open; see the measurement roadmap.

Supported shallow attic seam defect fixed in existing observed-face reconstruction: closest bounded intersections preserve angles/original vertices and exact repeated-review stability. Direct and mesh integration checks passed 28 per platform; physical measurement acceptance remains open. See measurement roadmap and dated PROGRESS.md logs.

## P0 — capture evidence and native CAD foundations

1. **Unified evidence and calibrated photographs (section 5): in progress.** The implementation adds optional v1 calibration to SurveyPhoto and TechnicalCaptureKeyframe, captures it from the same ARFrame as the resized JPEG, and validates Technik calibration against paired depth; see master/PHOTO_CALIBRATION_V1.md. Legacy decoding, calibration round-trip, anisotropic resize, eight EXIF orientations and malformed/future metadata rejection now have tests. Technik package/gallery preservation and mismatch rejection passed 42 Mac / 43 iOS focused checks. Physical projection acceptance remains open. Extend remaining evidence with versioned contracts. Keep sensor pixels, EXIF orientation, resized intrinsics, original camera pose and display/project transform distinct. Legacy photos remain uncalibrated. Round-trip and transform tests required; never synthesize calibration from old image sizes. Raw/processed meshes, depth confidence, exposure/sharpness/tracking and session registration need a shared bounded evidence contract.
2. **Intelligent photography (section 6): not implemented.** A pinned, focused reference review is recorded in master/PHOTOGRAPHY_REFERENCE_REVIEW.md; exhaustive component/dependency review and implementation remain open. Manual, balanced, high-detail and performance modes; deliberate survey photos remain distinct from selected reconstruction frames. Useful coverage, motion, exposure, angle, occlusion, redundancy, thermal, memory and storage budgets need actual behavior and benchmarks.
3. **Coverage feedback (section 7): partial.** LiveArchitecturalCoverage exists. Separate geometry, depth, texture and tracking indicators with accessible labels; photographic coverage cannot certify dimensions. Preserve native RoomPlan coaching/furniture; no second ARSession or delegate takeover. Existing outline color/loop contract remains distinct from evidence-quality indicators.
4. **Robust polygon operations (section 8): partial local foundations.** GeometryKit and PlanCleanup are active production packages. Clipper2 is not integrated; verify official license/platform and controlled integer scale/overflow/tolerances before choosing it. Preserve arcs and real short returns.
5. **Native 2D CAD (section 9): partial.** Existing floor-plan rendering and feature editors are not a full CAD editor. Implement drawing primitives, precision snaps/numeric input, editing tools, associative dimensions, layers/blocks/styles/sheets, iPhone/iPad/Pencil/Mac input and Undo/Redo with shared commands. Validate spatial indexing and large-layout responsiveness.
6. **Editable scanned plans (section 10): partial.** Adjust Plan, locks, measurements, roof/opening/feature editors exist. Complete supported geometry edits, original/edited comparison, provenance, dependency invalidation, error recovery and Undo/reopen. Connected divider networks and automatic thickness acquisition remain actual defects, not completed features.

## P1 — CAD solids, MEP, photographs and BIM import

- **OCCT (section 11): not integrated.** Official dependency/license audit and isolated macOS prototype first. Minimal bridge, deterministic errors, BRep validity and tessellation; iOS binary/performance/license gate before enabling. Extrude/revolve/sweep/loft, Booleans and finishing tools require real geometry tests.
- **Parametric architecture (sections 12–13): partial assembly/export meshes, not a CAD kernel.** Implement editable walls/layers/curves, floors/ceilings/holes, hosted openings, flat/gable/hip/dormer roofs, structures and stairs. Regenerate through explicit dependencies. Validate sections/elevations/net/gross/volumes/clearances/quantities and provenance; no certification claims.
- **MEP/TGA (sections 14–15): partial existing Technik entities.** Extend parametric equipment/connectors and routing, topology, collisions, schedules and German metadata. Inferred unseen connections must stay proposals. No unsupported hydraulic or ventilation sizing.
- **Photo textures (sections 16–17): not implemented.** Reuse licensed algorithms only; add projection, occlusion, view selection, vertex color/UV atlas, seam/exposure handling, bounded caches and evidence/hybrid/wireframe modes. Texture cannot alter measured geometry.
- **Matched camera (section 25): not implemented.** Calibrated original/model comparison, overlay/difference, discrepancy selection and correction; separate photometric similarity from geometric residuals.
- **DXF and IFC import/validation (sections 22–24): not implemented as full import workflows.** Existing export writers do not establish import/edit support. Preserve stable IDs, hierarchy, materials, properties and unsupported information where practical; independent-reader tests required.

## P2 — reconstruction, registration, BIM and delivery

- **Offline reconstruction (section 18): not implemented.** Investigate Open3D on Mac for RGB-D fusion/TSDF, points, normals, filtering, simplification and textures. Background progress/cancel/resource limits/checkpoints; original, reconstructed and CAD models separate.
- **Multi-session registration (section 19): partial rigid assembly.** ARWorldMap/relocalization, residuals, manual alignment/optional ICP, confidence/versioning/recovery and multi-day acceptance outstanding. Names are never registration evidence.
- **BIM editing and deviations (sections 22–23): not implemented.** IfcOpenShell audit; IFC2x3/4 import, IFC4.3 separately gated, editable hierarchy/psets/quantities/MEP, scan overlay/deviations and renovation. Validate Revit/Archicad/FreeCAD/Bonsai interoperability.
- **Formats (section 24): partial existing export stack.** Complete SVG/DXF import, STEP/IGES/IFC native editable workflows; USDZ/USDC/OBJ/PLY/STL/GLB/glTF/points, PDF/CSV/JSON/ZIP and schedules with independent units/coords/IDs/geometry verification. Genuine DWG only through a licensed converter; never rename DXF.
- **Web digital twin (section 26): not implemented.** Build web/dwalkscan-viewer with local/offline packaging, navigation, floors/rooms, sections, measures, MEP, photos/notes/BIM visibility and renovation states. Hosting requires explicit authorization, authentication and revocation.

## P3 — controlled AI assistance

**Sections 20–21: not implemented as the requested controlled modeling workflow.** Existing Google AI functionality is not completion. Create scan-to-dwalkscan skill using skill-authoring instructions when this phase begins. Restrict operations to validated structured JSON proposals; inspect sources, use calibrated evidence, render matched views and iterate with discrepancies. Engineering geometry requires user approval. Maintain observed/scan-derived/manual/reconstructed/AI-inferred/designed/user-verified provenance; unverified AI cannot enter engineering IFC, certified reports, takeoffs or calculations. Never upload voice notes.

## Observed engineering drawings increment — 13 December

Accepted PDF drawing sets now include initial automatic center sections of retained envelope geometry, with cut-location keys, opening gaps/labels, elevation, explicit print scale and incomplete/inferred scope. Floor PNG/preview remains plan-only. Generated section geometry and PDF text/scale/clipping have synthetic tests and a locally inspected raster. Export-only custom two-point cuts and an include/exclude control are now implemented with zoom/pan/coordinate editing and immutable per-floor/combined PDF routing; phone interaction acceptance is still open. Stair-void sections, facade elevations, broader architecture/MEP sections, whole-building coordination and physical/reader acceptance remain unfinished; this is not the final drawings outcome.

Drawing preview follow-up: actual PDF plan/room-key/section pages can now be selected before export, with matching selected floors/cuts/options and bounded PNG rasterization. Paper/scale/unit changes invalidate cached/in-flight prepared artifacts. iOS34 focused checks and final simulator build passed; native UI/sharing lifecycle acceptance remains open. See PROGRESS.md.

## Cross-cutting work (sections 27–33)

- Workspaces: evolve Survey, CAD Studio, Technik, Reality, Studio AI, BIM and Deliverables coherently using existing navigation; preserve latest Liquid Glass UI.
- Architecture: reuse existing models and packages; separate capture/evidence/geometry/CAD/BIM/reconstruction/AI/visual/export responsibilities. Experimental integrations behind meaningful flags; no parallel duplicate engines.
- Performance: bounded background workers, cancellation, progress, LOD, spatial indexes, lazy data, thermal/memory budgets, atomic writes and recovery. Benchmark; preserve capture responsiveness.
- Privacy/licensing: local-first explicit upload consent, archive/input limits, secret-free logs, retained originals, open-source notices. Audit each exact dependency/version/platform/license before adoption; GPL/App Store compatibility and DWG licensing remain gates.
- Verification: full Mac and iOS baselines, migrations, transforms/projection/orientation/intrinsics, depth, geometry/CAD/Undo, BIM/DXF independent readers, textures/registration, cancellation/memory/privacy/recovery. Separate unit/simulator/Mac/device/external-reader/physical accuracy evidence.
- Each implemented task: inspect/reuse, record decision, functional code, meaningful tests, relevant regression/platform checks, limitation and focused checkpoint. No placeholder/demo geometry or unsupported accuracy claims.

## Final acceptance (section 34) — all remain open as a unified workflow

Whole-building capture; useful automatic photography; retained evidence; honest quality; clean floor plans; precision CAD; parametric 3D; connected MEP; textured twins; matched-camera validation; CAD/BIM import; deviation analysis; renovation; validated quantities; drawings/sections; interoperable exports/client sharing; controlled AI without corrupting measurement integrity. Existing partial features do not prove these end-to-end outcomes.

## Carried forward from the unfinished assembly goal — additional acceptance

These details supplement the master rather than compete with its priority. Consult assembly/CONTINUE_ON_OTHER_DEVICE.md historical checkpoints and referenced original requirements.

- Fix actual bent divider/corridor topology: compare private December merged bedroom/living scans against November v1 four-room reference. Continuous Finish once and native coaching/furniture remain. Never invent partitions to match a count.
- Live native spreading outlines: orange Scanning, green loop-completed per latest user correction; accessible status and compact bottom-left guidance. Native outline color control remains unproven. Separate evidence-quality indicators from loop feedback. Retain read-only double-tap rectangle/cube details and tips; Phase 9.2/9.3 live hints/Inspect device and approval gates remain.
- Wall thickness: qualified independent faces/reveals, 24 cm synthetic fixture, one-sided/default 100 mm stays unknown, accepted locks survive. Numeric-only span between two witness lines in 2D, PDF, SVG and DXF. Current native review prototype is not automatic acquisition or field acceptance; reject room/corridor space between faces.
- Attic/dormer: multi-shaped walls/roofs/openings, real observed slope boundaries and missing-face uncertainty. Preserve gable fixture (4 m span, 5 m length, knee 1 m/ridge 3 m, 45 degrees, 40 cubic metres). Roof-window in-plane cuts, beams create zero fake rooms, real WC retained; stair void/landing/floor separation.
- Reversible Adjust Plan: usable canvas, zoom/pan/rotation, Original and Adjusted share view, true angles/short returns/opening hosts/locks retained, repeatable repairs and Undo/reopen. Native close-corner/VoiceOver acceptance still open.
- Existing Share/AirDrop project action: all or selected floors in one ZIP, combined vector PDF plus floor sheets, named floor folders/current names/German/collision safety, genuine licensed DWG or truthful DXF, reports without duplicates, original assets/media. JSON, USDZ/USDC, OBJ and IFC must use one coherent accepted revision with stable IDs, units/elevations.
- Preserve independent saved measurement companion (approved proposal), explicit Preview/Apply/Accept, originals and Undo; no implicit overrides. Shared typed commands/replay and universal Undo/Redo; GeometryKit/PlanCleanup should serve future SmartBAU without duplicate models.
- Complete non-LiDAR draw/edit/save/reopen/export acceptance. Preserve metric default and existing feet/inches choices.
- Preserve photo portrait/landscape, improve physical swipe feel; keep latest individual list cards, in-card glass badges, bottom-bar size and smooth slide-hide/return behavior. These need native UI checks, not source-only claims.
- Keep current and November v1 apps separately installable without resetting data. Installed current build 3197 is the last verified installation, not current uninstalled source.
- App Store remains a separate release gate: developer enrollment was blocked; signing, privacy/support metadata, iPhone/iPad review and actual device acceptance remain unverified. No push/release/upload by default.
- Private native corpus: 25 houses, two Technik packages, 15 Studio designs, seven project records/42 references under protected /tmp. Do not copy scans/photos/audio into git or upload. Synthetic and read-only replay cannot certify engineering accuracy.
