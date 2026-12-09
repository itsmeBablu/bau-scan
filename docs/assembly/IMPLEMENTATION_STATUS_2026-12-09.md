# Assembly continuation — 9 December 2026

Branch: `codex/assembly-completion-20261209`, based on `4c1826f`.
Status: local implementation in progress; **the full goal is not complete**.
No push, Apple build, independent CAD/USD reader run or installation performed.
Earlier handoff Mac results apply to the pulled checkpoint, not these changes.

## Code implemented in this continuation

1. **USD hierarchy:** direct named SceneKit floor/room/element nodes; compact
   vertex/normal buffers; disjoint ranges of one semantic element combined into
   one node; whole-floor wall resolution retained. Envelope faces and opening
   outlines retain IDs. Native units/header guards retained. Material/schema
   conformance is still explicitly unverified in the manifest.
2. **Custom capture presentation:** app-owned RealityKit camera sharing the
   coordinator's ARSession, with RoomCaptureSession callbacks and RoomBuilder
   final processing. RoomCaptureView is no longer instantiated. One Finish,
   optional per-room completion, checkpoints, photos/audio/radiators and final
   StructureBuilder path are retained. Mesh classification is requested where
   supported before RoomPlan runs and the new next-session experimental mesh
   preference is explicitly enabled (off by default). Coaching uses public delegate
   instructions. This is a material capture integration change: **device
   validation pending**, including regression against November 23.
   Raw CapturedRoomData is saved as a separate draft artifact before RoomBuilder
   runs; failed processing/writes retain in-memory retry input. An unexpected
   session end is surfaced for explicit retry, not silently finalized.
   Finish/retry/save/merge tasks are now tracked with cancellation and generation
   checks, including after asynchronous persistence. Dismissed scans cannot apply
   late results. Retry is disabled while a final-result write is pending, and is
   unavailable for an idle/closed scanner. The iOS-only RoomPlanDraftRecovery
   adapter reprocesses a retained opaque result during draft promotion; malformed
   or conflicting final results fail without deleting originals. Checkpoints of
   other room IDs remain available, including a newer partial next room. Mac
   recovery retains the existing portable checkpoint path without RoomPlan.
   Duplicate room IDs fail validation before dictionary construction. Valid raw
   capture reprocessing still requires an actual device/native draft replay.
3. **Live performance:** one depth/confidence read-only lock per coverage update;
   cached frame transforms; bounded spatial boundary index replacing repeated
   all-face edge searches. Same conservative depth/viewpoint evidence gates.
   No measured FPS, thermal, memory or accuracy improvement is claimed.
4. **Capture drafts:** independent `Projects/<id>/layout-capture-drafts.json`
   proposals after successful scan save; original geometry/dimensions/elevations
   retained. Idempotent retries and reopen. Proposals do not silently alter an
   accepted layout or align independent sessions. Layout editor loads available
   unaccepted floors, including multiple stories of one source.
   A project-only CaptureFloorSeparation proposal now handles a single continuous
   raw ScanInput with multiple observed horizontal floor polygons, separated
   datums and sufficient wall-bottom support per level. Stair-sized level changes,
   missing support and spanning surfaces are not forced into storeys. Source
   capture IDs remain traceable; unassigned element IDs are retained explicitly
   in optional derived `floorSeparation` evidence and export warnings. The ordinary
   HouseBuilder and original package bytes are unchanged. Raw data is necessary;
   exported FloorPlan JSON cannot recover missing vertical evidence.
5. **Joint placement:** user-confirmed feature pairs solve rigid poses together,
   with one fixed group and rejection of disconnected/inconsistent systems.
   Independently scanned sources move together. For a single continuous house
   source, individual rooms can be aligned without scaling local dimensions.
   Worker runs outside UI; stale results are rejected. Original scan packages
   are unchanged. In a derived accepted floor, optional `jointPlacement` stores
   matches, corrections, residual/method and null accuracy. Raw packages and
   TechnicalRoom v1 remain unchanged. Ambiguous source ownership, existing
   envelope/feature attachments and cross-group locked thickness conflicts
   currently refuse placement rather than leaving attached geometry behind.
6. **Measured length:** explicit preview/Apply moves one supported corner along
   its measured wall. Refuses locked neighbours, branches, invalid boundaries,
   moved opening hosts and attached envelope/features. No global scaling.
7. **Openings:** unique-host projection preserves observed width/height/sill and
   axis sign. Shared-room mismatches appear in UI and the delivery manifest.
   Explicit observation choice can reconcile both room-side openings, preserving
   their IDs and finished-face hosts. Optional accepted-floor `openingResolutions`
   records the choice and null accuracy. Ambiguity is not averaged away.
8. **Beams:** optional Adjust Plan proposal joins only one unambiguous supported
   adjacent pair beneath a confirmed overhead beam. Original regions remain
   alternatives; unrelated small rooms survive. General noisy/complex joins
   remain unresolved. Confirmed beam solids are retained above walking height.
9. **Attic surfaces:** bounded deterministic robust plane fitting of observed
   components, original vertices retained; paired cross-anchor edge cleanup with
   plane/displacement/topology checks. No missing face is invented. Original
   reconstructed vertices are transformed with faces during survey registration.
   A face-plane drag editor now updates the numeric corner draft beside the 3D
   preview. Metre projection round-trip has a new test. Shared-face/opening
   validation still gates Apply; this is not unrestricted 3D world dragging.
10. **Dormer topology:** conservative front/window/cheeks/cap/main-slope proposals;
    no ordinary ground-reaching wall is labelled a dormer from a window alone.
    Vertical observed window review is opt-in. Confirmed vertical windows export
    as IFC WINDOW rather than SKYLIGHT. Fragmented glass/reveals and arbitrary
    dormer reconstruction are not claimed solved.
11. **Stairs:** manual four-corner flight/landing surface and endpoint heights;
    semantic IFC stair/flight/landing elements and connections; unknown tread,
    riser and structural-thickness values remain unknown. Flight links check
    endpoint heights against landings where geometry is supplied. Confirmed
    stair voids cut project OBJ/USD floor solids and IFC slabs/spaces; IFC also
    carries slab void relationships. No fabricated steps or inferred storey
    heights. Ordinary House mesh/export defaults remain unchanged.
    Confirmed void areas also feed project drawing room labels/title blocks,
    DXF labels, report plan pages and room rows. The report lists observed area,
    void area and net area separately. Project preview annotations rotate with
    the plan; default ordinary House views receive no feature overrides.
    Flight links now check plan-space contact with both landings as well as
    endpoint heights. These thresholds check layout consistency, not accuracy.
    Level landings partition existing project floor pieces under their stable
    IDs in OBJ/USD rather than duplicating coplanar floor surfaces. Overlapping
    annotations have deterministic ownership without adding floor area; elevated
    landings retain observed height. Landing structure/thickness is not inferred.
    Concave stair-void measurements now clip triangles on both sides, matching
    mesh subtraction instead of creating bridged rings during area clipping.
12. **Evidence delivery/transfer:** optional raw source meshes in a separate
    SourceMeshes folder, source IDs/checksums/original-frame warnings and missing
    mesh diagnostics. Bounded snapshot bytes and identical-byte deduplication.
    AirDrop staging now localizes accepted history, drafts, registrations and
    joint source keys; sender data stays unchanged. Native package formats are
    not rewritten.
    Localization now rejects cloud/local ID collisions inside layout history
    itself, not only in the current project catalogue, before a pose can be lost.
13. **UI/catalog:** missing assembly static labels and coaching now have English/
    German catalog entries; the existing shared style tokens replace three
    bypasses. Static coverage does not verify generated/dynamic strings or UI.
14. **v3 quality diagnostics:** see `V3_COMPARISON_AND_ADOPTION.md`. Nonpersistent
    registration diagnostics expose RMS/max, point count, weak/collinear evidence,
    warnings and per-room report lines with stable IDs. Floor reports list the
    worst available room residual and how many rooms have diagnostic evidence.
    Field length comparisons show signed and relative differences without scaling
    the plan. Two points never establish redundant evidence; spread is tested in
    both frames independent of selection order. Thickness proposals reuse this
    evidence gate. New tests are written but unrun on Apple. No format change.
    The v3 off-by-default mesh experiment now has an explicit next-session policy
    gate and Settings toggle; device/performance acceptance remains unverified.
15. **Thickness diagnostic continuation:** SharedWallEstimator now exposes named
    gate settings and distinct reasons for missing independent registration,
    excessive residual, insufficient common height/overlap, nonparallel/nonopposing
    faces, opening occlusion, wrong-side evidence and unstable samples. Derived
    sample count/median/MAD are available for review without persistent schema
    additions. Accepted alternatives are excluded from new estimates. Review runs
    off the UI thread, discards stale results and refuses stale Apply. Manual
    entry now uses the same lock-conflict merge path as estimates.
    WallThicknessReview flags entered thickness versus observed opposing-face
    gap in UI/report/manifest diagnostics. Two new test files cover reasons and
    measurement-to-graph consistency while preserving clear polygons/segments.
    The conflicting-lock solid still uses the stored value; automatic clipping or
    source relocation is **not solved** by this warning. Do not claim all v3
    no-overlap invariants or thickness consumers verified. Five tests added here
    are UNRUN; physical reveals/independent readers remain pending.
16. **Complete primary OBJ and opening acceptance:** ProjectOBJExporter now
    appends accepted envelope polygons and opening outlines to the floor model,
    preserving face IDs, positive vertex indices and a single building-elevation
    offset. The duplicate InteriorEnvelope.obj companion is no longer generated
    by the project ZIP path. A floor with no envelope retains its prior mesh bytes.
    Unconfirmed inclined-window candidates are consistently omitted from accepted
    OBJ/USD/DXF/PDF geometry, retained in JSON and explicitly listed for review.
    Three new OBJ tests and one USD/DXF acceptance test are written, UNRUN. Native
    reader/print-size tests remain required; no export completeness certification.
17. **Capture experiment isolation:** ArchitecturalCapturePolicy defaults mesh
    opt-in to false and freezes preferences at scanner creation. The configuration
    builder requests classified reconstruction only when opted in and supported;
    it runs only before RoomPlan starts, never from Settings/passive observers.
    Existing House depth semantics remain. Empty extracted faces cannot count as
    a complete inventory; missing envelope evidence keeps readiness orange.
    Two portable-domain Swift tests and one iOS configuration test are added but
    UNRUN. No claim that the session preserves/returns classified mesh until
    baseline/experimental physical testing has run. Native formats unchanged.
18. **Independent attic USD gate:** the OpenUSD inspection script now checks
    named interior-envelope faces as well as room elements, including analytic
    net surface area, explicit cut-face bounds and exact confirmed-window edges.
    Unconfirmed/extra geometry and nonfinite/invalid topology are rejected.
    Linear BasisCurves are supported for opening outlines; any different native
    representation fails explicitly until inspected, rather than silently ignored.
    A new native USDC/USDZ attic fixture test writes `attic-hierarchy.*` and known
    expected area/bounds when DWALK_LAYOUT_INSPECTION is set. This test is UNRUN.
    Four Python numeric-validator tests passed on Windows; they neither load
    native USD nor establish native exporter/reader conformance. The analytic
    hole-area check targets nonoverlapping confirmed rectangular openings; complex
    overlapping/fragmented cases still need explicit fixtures and review.
19. **Room-label placement:** a bounded Foundation-only drawing-space solver
    now tries preferred/interior/grid positions using UUID tie-breaks and actual
    CoreText name/area widths. Fitted boxes stay inside their room (including
    re-entrant notch checks) and avoid other fitted boxes. Project PDF/report and
    Adjust Plan previews opt in; ordinary House-view defaults remain unchanged.
    Names, area values and all room geometry are unchanged. Three new Swift tests
    are UNRUN. Labels that cannot fit retain the prior fallback, so overlaps are
    not universally eliminated; dimension/opening/object-label collisions and
    small-room fallback/legend design remain open. Print/device review required.
20. **Supported contour reconstruction:** project Adjust Plan now explicitly
    previews an unsupported wall-derived contour rebuilt from a single unique
    closed observed wall loop. Original scan bytes/room IDs/wall segments/openings
    stay unchanged; accepting uses existing derived revision/Undo storage. Gaps,
    branches, multiple components, low-confidence walls, locks and captured floor
    surfaces refuse this repair. True angles and concave returns are retained;
    no hull or orthogonal snapping is used. Other PlanAdjustmentEngine callers
    retain the old default unless explicitly opted in. Three new Swift tests are
    UNRUN. This does not repair the supplied UG missing-wall case or general noisy
    topology; raw observations/field references and Mac/device replay remain needed.
21. **Approved field-thickness placement:** user approved optional derived-layout
    provenance on 9 December; see FIELD_PLACEMENT_PROVENANCE_PROPOSAL.md. Explicit
    fixed/moving-side Preview/Apply translates one room/source group, preserves
    local clear geometry and manual locks, rejects new overlaps/competing locks,
    and records optional `fieldPlacementCorrections`. Historical registrations
    retain source ownership but are removed from current independent evidence;
    affected unlocked estimates become assumed. Transfer localizes archived source
    references. JSON, report warnings and IFC storey provenance retain IDs/method.
    The accepted-layout schema remains v1 with absent metadata decoded as nil;
    older editors may drop new metadata when resaving, as documented. Native
    package formats are unchanged. ProjectLayoutStore now uses staged recoverable
    replacement and refuses to overwrite an existing conflicting backup. Six tests
    include a synthetic frozen legacy-schema fixture, dimension preservation,
    provenance/transfer, journal/stale/Undo, backup recovery and negative cases;
    all are UNBUILT/UNRUN. General tapered/attached/large-gap cases remain refused.
22. **Distinct-room raw recovery:** the initial raw-result recovery rejected any
    multi-result session. It now reprocesses a bounded set sequentially and merges
    distinct room IDs, keeping durable completed checkpoints and a newer partial
    different room. Duplicate final IDs remain ambiguous; malformed results retain
    all original artifacts and fail rather than partially promoting the session.
    A single-room package rejects several room identities instead of selecting the
    first UUID. Neutral merge tests cover ordering, thumbnails, completed data and
    duplicate IDs; an integration test covers single-room refusal. Five new Swift
    tests are UNRUN, and valid multi-result RoomPlan/device recovery remains pending.
    Recovery currently bounds final/checkpoint sets to 100 rooms for resource
    safety; hitting the bound fails without deleting originals. No schema change.
23. **IFC landing partition consistency:** the resolved IFC floor mapper and
    semantic landing mapper now share the labelled floor/landing/void pieces.
    A level landing owns its floor portion once, with each owning room's explicitly
    assumed display slab depth; it is not duplicated as the top of a generic floor
    slab. Structural thickness remains unverified. Landing void relationships are
    retained; elevated landings and flights retain their observed surface heights.
    Two new Swift tests cover partitioned area, IFC4/IFC2X3 semantic counts and
    deterministic output, generating landing-partition-ifc4.ifc and
    landing-partition-ifc2x3.ifc for independent inspection. Both tests are UNRUN.
    IfcOpenShell schema/geometry checks, Revit and actual reader shape/overlap
    acceptance remain pending; text counts are not a substitute for them.

24. **Phase 9.1 saved-room checks — partial, user-approved implementation.**
    New Foundation-only `ElementCheckEngine` screens saved contour support,
    unconnected endpoints, low-confidence walls/openings, door/window dimensions,
    wall-height surrogate ranges, possible supported room splits and registration
    residuals. Named session-local ranges, stable room/element IDs, deterministic
    sorting and explicit analysis-budget flags are provided. Generic openings
    are not silently classified as doors/windows. Wall heights do not establish
    ceiling height, especially under pitched roofs.

    `ElementCheckReviewView` runs checks in background against a snapshot, drops
    stale results and opens each flag in its room's existing 2D plan. Host walls
    are highlighted; this is not yet a precise opening-specific focus marker.
    Project layouts link to the existing `WallMeasurementEditor`, preselecting
    the relevant wall. Existing FieldWallLength locks and explicit layout Accept
    remain authoritative. User separately approved companion storage/mapping.
    `ElementReview` and `ElementReviewStore` now retain saved room snapshots,
    append-only notes/status/source references and independent revision tracking.
    Exact unchanged-room associations only; changed/duplicate/unresolved IDs stay
    historical. Review history remains accessible when flags disappear. Bounded
    coordinated staged replacement preserves backups and rejects stale writes.
    Read `ELEMENT_REVIEW_STORAGE_V1.md`. Native formats and live IDs are untouched.

    `ScanView` now presents read-only review **after final durable save**, releases
    the camera/radiator sampling and returns through its original callback on Done.
    Multi-storey captures are reviewed per story rather than flattened. This does
    not interrupt continuous Finish-once house scanning. Per-room RoomDone review
    during a continuous house session is not added. The post-save view directs
    edits to Project layouts instead of recording changes in a temporary snapshot.

    Five new Swift tests cover supported geometry, gap/confidence/opening flags,
    invalid settings/budgets, generic openings, deterministic IDs, existing layout
    round-trip and lock retention, and configurable registration residuals. All
    are **UNBUILT/UNRUN on Mac/iOS**. Full app schemes and final-save UI/lifecycle
    acceptance still need Mac and iPhone. Capture-derived data remains **device
    validation pending**. Four further Swift storage/mapping tests are unrun:
    round-trip/reuse, stale/backup-conflict preservation, backup-only recovery and
    unknown/corrupt preservation, changed/ambiguous/unresolved association checks.
    Re-measure, direct rescan actions and live-to-saved mapping
    remain unfinished. AirDrop companion inclusion is implemented in section 25
    but unverified. Device interruption and
    recovery acceptance remain unverified. Live hints/Inspect
    remain unstarted and gated. **9.1 and the full goal are not complete.**

25. **Element-review project sharing — implemented, unverified.**
    `ElementReviewTransfer` stages the approved companion independently through
    the existing project-owned payload. Only the staged source references become
    local; snapshots, event IDs, status/history and source bytes are retained.
    Missing source packages remain explicitly unresolved. Historical cloud/local
    identity collisions, conflicting backups and concurrent source edits reject
    publication. `ProjectTransferPackage` validates incoming review data before
    publishing any assets, while its existing inventory/import journal protects
    the companion through interruption/rollback. Native scan formats and transfer
    manifest schemaVersion remain unchanged.

    Three new helper tests and two project-transfer integration tests are
    **UNBUILT/UNRUN on Mac/iOS**. They cover localization/missing refs, historical
    source collisions, concurrent changes, complete transfer with exact saved
    association and sender/native-byte preservation, and malformed companion
    rejection even with a valid inventory. Physical AirDrop, recipient opening,
    interrupted import and backwards re-export acceptance remain pending.

26. **Explicit existing-note links in element review — implemented, unverified.**
    The approved note-ID fields are now wired to a searchable picker. User selects
    context explicitly; no proximity/ID guess auto-binds a note. Selection is
    bounded, and the store requires existing same-project/same-floor-source notes.
    Unknown, duplicated or wrong-source links fail without replacing review data.
    Current linked text is displayed in detail and saved history; unavailable
    references remain visible. Original note text/audio and all scan geometry are
    untouched. Editing controls are disabled during the captured save operation.
    One more `ElementReviewStoreTests` case covers round-trip, rejected links and
    preservation. **UNBUILT/UNRUN on Mac/iOS**, device validation pending.

## Requirement-by-requirement gates still open

**New Phase 9 amendment:** Element checks and re-measure replaces any earlier
Phase 9. The architecture/API proposal is saved in
`PHASE_9_ELEMENT_CHECKS_PROPOSAL.md`; user has approved 9.1 implementation.
Section 24 above records its partial implementation and separately approved
companion schema. Live hints follow 9.1, and Inspect waits for device testing
of both earlier sub-steps. Neither is implemented or verified.

| Requirement | Code status | Required evidence / remaining implementation |
|---|---|---|
| Good room dimensions survive whole-house correction | Rigid per-room/source fit and explicit length tool | Actual problematic house replay, doorway/corner and field-length comparisons |
| Automatic settling | Separate durable proposals wired after save | Mac/device save/retry/reopen; automatic joint feature selection remains reviewable, not silently accepted |
| Noisy topology and T-junctions | Existing supported endpoint repairs plus unique host repair and beam join proposal | General noisy duplicate/boundary/split/join cases remain partial |
| Thickness evidence/locks | Existing independent-face estimator retained; moved registration residuals cannot be reused as measured evidence | Physical doorway-reveal checks and independent registration replay |
| Orange/green-only live outlines | Custom camera/session presentation implemented | iPhone classified-mesh availability, omitted roof-window-edge acceptance, later-conflict orange and partial Finish |
| Continuous multistorey stairs | Project-only separation now uses multiple observed floor polygons and wall-bottom support; spanning evidence retained unresolved | Raw multilevel capture replay and physical stair walk; one combined/missing floor datum still cannot establish separate levels |
| Attic/dormer reconstruction | Observed plane/seam/topology support added | General noisy/fragmented/occluded glass, arbitrary dormers, direct 3D corner dragging remain unfinished |
| Stairs in all outputs | Observed surfaces/voids in project mesh and semantic IFC, existing 2D outlines | Independent IFC validation; no full tread survey model or arbitrary stair reconstruction |
| USDC/JSON identity/units | Direct hierarchy and inspection fixtures/script added | Native reimport, OpenUSD exact paths/counts/world bounds and usdchecker on Mac |
| CAD/DWG | DXF available; no fake DWG | Independent CAD reader; genuine supported/licensed DWG writer remains unavailable |
| PDFs | Existing vector preset/scale/preview | Real multi-floor print-size clipping/label/dimension inspection |
| Optional original meshes | Separate source snapshot/delivery path | Real saved-mesh export, byte identity/dedup/coordinate tests and reader review |
| Original data / undo / AirDrop | Derived drafts/revisions and localized staging | Old native packages, Undo/reopen, notes/photos/radiators, two-device AirDrop |
| Installation and physical accuracy | Not performed here | Both schemes, signed build, paired phone, tape checks and real scanning acceptance |

The user has now supplied four **export ZIPs**, audited read-only. Their neutral
JSON and drawings are usable regression evidence but original native RoomPlan
packages remain unavailable. See `SUPPLIED_EXPORT_REPLAY.md`: real unsupported
wall-derived contour edges were found in UG and EG. PlanBoundaryReview now flags
these in project UI/area completeness/export diagnostics without guessing new
walls. The raw archives remain unchanged; private inspection copies are ignored.

## Verification commands on the next Mac

Use a fresh inspection folder; one Xcode job at a time. Do not uninstall/reset
apps or original scan data. Run all tests, not only the new focused tests.

```sh
xcodegen generate
TEST_RUNNER_DWALK_LAYOUT_INSPECTION="$PWD/.worktrees/usd-inspection-20261209" \
  xcodebuild -project RoomScanner.xcodeproj -scheme RoomScannerMac \
  -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
xcodebuild -project RoomScanner.xcodeproj -scheme RoomScanner \
  -destination 'platform=iOS Simulator,name=<installed iPhone simulator>' \
  CODE_SIGNING_ALLOWED=NO test
xcodebuild -project RoomScanner.xcodeproj -scheme RoomScanner \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

In an existing OpenUSD Python environment, without adding an app dependency:

```sh
python3 Scripts/inspect_project_usd.py \
  .worktrees/usd-inspection-20261209/direct-hierarchy.usdc \
  .worktrees/usd-inspection-20261209/direct-hierarchy.json \
  --expected .worktrees/usd-inspection-20261209/direct-hierarchy-expected.json
python3 Scripts/inspect_project_usd.py \
  .worktrees/usd-inspection-20261209/direct-hierarchy.usdz \
  .worktrees/usd-inspection-20261209/direct-hierarchy.json \
  --expected .worktrees/usd-inspection-20261209/direct-hierarchy-expected.json
usdchecker .worktrees/usd-inspection-20261209/direct-hierarchy.usdc
usdchecker .worktrees/usd-inspection-20261209/direct-hierarchy.usdz
python3 Scripts/inspect_project_usd.py \
  .worktrees/usd-inspection-20261209/attic-hierarchy.usdc \
  .worktrees/usd-inspection-20261209/attic-hierarchy.json \
  --expected .worktrees/usd-inspection-20261209/attic-hierarchy-expected.json
python3 Scripts/inspect_project_usd.py \
  .worktrees/usd-inspection-20261209/attic-hierarchy.usdz \
  .worktrees/usd-inspection-20261209/attic-hierarchy.json \
  --expected .worktrees/usd-inspection-20261209/attic-hierarchy-expected.json
usdchecker .worktrees/usd-inspection-20261209/attic-hierarchy.usdc
usdchecker .worktrees/usd-inspection-20261209/attic-hierarchy.usdz
```

Native triangle/bounds checks do not replace independent schema/material checks.
An unavailable reader or missing toolchain is not a passed check.

## Actual checks on Windows

Ten existing portable Node tests passed during this continuation. Strict style
audit passed. Strict localization static audit passes with 1,946 catalog keys,
no missing German entries and no unextracted static literals. Dynamic/generated
text and physical German UI review remain separate checks.
`git diff --check` passed during implementation; final result is rerun at each
checkpoint. Swift/XcodeGen/xcodebuild are unavailable: all new Swift code/tests
are **unbuilt and unrun**. Python inspection CLI/syntax can be checked locally,
but no generated native USD fixture or OpenUSD reader has been run here.
The supplied-export Python audits ran against all four archives; their five
portable tests passed (three neutral-export checks and two limited USDA checks).
Four additional USD numeric-validator tests also passed. No pxr/OpenUSD import,
stage read or native generated fixture was available on this Windows host.
The initial combined unittest command used the wrong import search path and
failed to load both modules; direct script invocations then ran all five tests.
New Swift source-replay, recovery, landing and multilevel separation tests
remain unrun. Source polygon warnings are not field accuracy measurements.

Public API references reviewed before custom presentation implementation:
https://developer.apple.com/documentation/roomplan/roomcapturesession
https://developer.apple.com/documentation/roomplan/capturedroomdata
https://developer.apple.com/documentation/roomplan/roomcapturesession/instruction

All capture-derived work remains **device validation pending**. No accuracy or
DIN compliance is claimed; unknown accuracy is not filled with a default.
