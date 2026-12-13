# Mac continuation — 9 December 2026

Same unfinished goal, resumed by the user. Source requirements are
CONTINUE_ON_OTHER_DEVICE.md and its referenced documents. The task is not reduced
to compilation or installation. Preserve continuous Finish-once capture, original
native packages/media, locked dimensions, latest UI and unknown accuracy.
Approved Phase 9.1 may continue; live hints/Inspect and unrelated schema changes
retain their separate gates. No push is authorized.

## Safe main sync

Fetched itsmeBablu/bau-scan and fast-forwarded main from 4c1826f to 43e84f7.
Continued on codex/assembly-continuation-mac-20261209. Four pre-existing modified
sync-upstream-features skill files were retained without alteration. Incoming UI
changes are preserved. No reset, clean, data removal or dependency update to the
app was performed.

## Mac verification and actual fixes

Evidence folder: `.worktrees/mac-checks/20261209-continuation/` (ignored).
Toolchain: Xcode 27.2 (27B52), Swift 6.4.2, macOS 27.0.1 arm64, XcodeGen 2.48.0.

- Initial Mac build failed. Fixed grouped SwiftUI State declarations in joint
  placement/stair/field placement editors, a floor-piece initializer type,
  nonexistent PNG export error type, icon-size raw value, caught-error shadowing,
  and the scan-name dialog's state-variable typo. Latest UI design is retained.
- First complete Mac run executed 827 tests, 2 skipped, 5 assertion failures.
  Two floor-cap tests exposed clipping duplicate vertices; project mesh output
  now removes numerical duplicate/collinear points at 1e-10 m before capping.
  Source room polygons/areas are not rewritten.
- Photo-only ZIP test expected the obsolete unnumbered floor folder. Updated its
  assertion to the existing `0.Ground floor` naming; export behavior unchanged.
- Native SceneKit USD silently discarded window line primitives. Confirmed
  windows now export a two-triangle pane at the four observed corners, with no
  inferred depth/frame. Independent inspection checks the four exterior edges,
  shared diagonal, area and world bounds; it does not merely relax line checks.
- Those three affected regression suites pass after fixes.
- Portable baseline passes localization, Node, style, tooling, all 13 backend
  tests, six source plists and whitespace. Full Python tool discovery: initially 25 passed, then 26 after the pane-boundary test.
  Initial system-Python backend attempt lacked pytest; rerun in isolated pinned
  development environment passed, including HTTP tests. Baseline script itself
  intentionally returns 1 for its unverified Apple-schemes placeholder.
- iOS test compilation exposed unavailable sceneReconstruction `.none`; corrected
  empty OptionSet expectations to `[]` without changing the assertions' meaning.
- Full Mac run after export/containment fixes: 830 tests, 2 skipped, zero failures
  in 99.432 seconds (`mac-final.log`/`mac-final.xcresult`).
- Full simulator run: 846 tests, 2 skipped, one failure in raw opaque recovery.
  RoomBuilder on this SDK accepts `{}` and returns an empty room; recovery now
  explicitly rejects final data without walls/floors and retains all drafts.
  A fresh focused capture/recovery run and full follow-up are pending.
- The user reported no live lines and inability to save on the first installed
  custom-presentation build. This is actual physical failure evidence, not a
  passing capture gate. RoomPlan-derived guidance indicates live surface callbacks
  were received, but the missing lines are not independently diagnosed on device.
  Replaced Canvas (camera/edges read only inside its render closure) with an
  explicitly refreshed transparent CAShapeLayer overlay at 10 Hz. Added camera
  near-plane segment clipping and a regression. No ARSession reconfiguration.
  Physical line rendering and Finish/save still require the user's retest.
- At the user's request, scanning status and guidance now share a material card
  at bottom left above the mic; top capture controls and camera remain available.

## Continued assembly implementation

Implemented the handoff's identified concave-host containment repair.
PolygonFootprintContainment partitions each opening edge at host intersections
and tests every interval, rejecting narrow notches that corners/midpoints miss.
InclinedOpening uses this full-footprint check before confirmed export cuts.
Tests cover winding, touching boundaries, narrow notches, degenerate input and
inclined-plane integration. Foundation-only; no schema/capture/UI change.
The three new tests passed in the full 830-test Mac run. Simulator coverage is included in the follow-up suite.

## Independent export readers

OpenUSD checks passed for the direct named multi-floor USDC fixture and the
corrected attic USDC: metres, Y-up, IDs, compact mesh topology, world bounds,
elevation, analytic cut area and confirmed window boundary. Both USDC and USDZ direct/attic fixture inspections pass (four checks).
`usdchecker` still fails native material-binding API validation and warns about
constant occlusion. No material/schema conformance claim; the limitation remains.
IfcOpenShell schema checks pass landing-partition IFC4/IFC2x3; 26 represented
products tessellate without shape errors across those fixtures. Visual overlap,
Revit and actual physical/reader acceptance remain separate checks.
Reader dependencies exist only in a temporary Python environment, not the app.

## Approved Phase 9.1 continuation

Project layout element review now offers an explicit Rescan room confirmation,
routed to the existing project-owned single-room setup/capture flow. Original
observations and accepted layouts are never replaced automatically. Matching or
choosing the new observation remains explicit. EN/DE strings added. Post-final-
save read-only review has no project context and does not expose this action.
Tap re-measurement persistence/alignment and live mapping remain unfinished.
No new schema, measurement session or Inspect implementation was introduced.
Device routing/cancellation and unsaved-draft retention require acceptance.

## iPhone installation

Signed Debug build succeeded and installed in-place on the paired iPhone 14 Pro
(bundle io.github.itsmebablu.dwalkscan.t1). No uninstall/reset. This initial
installation contained compiler fixes, before the later floor-cap/USD/containment
repairs. The user is checking debug behavior. A second signed update including floor-cap/USD/containment/rescan and the live-
outline/bottom-left guidance changes was installed in place successfully. The
user reported no saveable scan before installation; no app data was removed.
Native device log: `device-outline-fix-2.log` (BUILD SUCCEEDED).
Physical capture/attic/10-minute profiling/AirDrop acceptance remain unverified.

## Still open

Phase 9.1 re-measure/alignment evidence and rescan device acceptance, general noisy
topology/automatic matching, arbitrary attic/dormer reconstruction, raw-package
replay, genuine DWG availability, PDF print/device UI review and independent
material compliance retain their documented limitations. No new persistence is
approved implicitly. Live hints and Inspect remain gated. The full goal is not
complete and no push has occurred.

## Subsequent physical feedback and follow-up

The user confirmed orange lines appeared after the first overlay repair, but
reported shaking and `Saving failed · draft retained`; Finish/save acceptance
therefore remains FAILED/PENDING, not passed. The guidance card was requested at
bottom left above the mic and is installed. Read-only device preferences reported
NSCocoaErrorDomain 4866; the retained raw-final-artifact listing was empty.
The current narrow workaround allows RoomBuilder processing after this specific
opaque recovery-archive encoding error only; storage/full-disk/permission errors
still fail. The final native room/package must still save successfully. This
workaround is not yet physically verified, and raw-result crash recovery is
explicitly limited if that archive cannot be encoded. Partial snapshots remain.

The first 10 Hz explicit line layer established visible orange lines but is not
smooth enough physically. Follow-up uses CADisplayLink 30–60 Hz and RealityKit's
rendered-camera projection, with architecture/status snapshots at 10 Hz. Small
vertex revisions are presentation-smoothed over 80 ms, large changes jump to the
current observation, and new edges have a 350 ms visual reveal. These durations
are decoration/scheduling only, never readiness evidence or measurement changes.
Native RoomCaptureView tracing cannot simply be tinted through public APIs; no
exact equivalence to Apple's animation or performance is claimed.

ArchitecturalSurfaceOutline now preserves RoomPlan local-plane polygons rather
than using rectangular dimensions for every wall. Gable peaks and all observed
corners feed both live lines and coverage identities. Three tests cover a
five-sided wall, inclined/closed polygon and invalid-polygon refusal. Existing
classified mesh envelope edges already include observed slopes/ceilings where
available. Mesh opt-in/default/device gates remain unchanged; missing roof faces
are not synthesized. Apple polygon contract:
https://developer.apple.com/documentation/roomplan/capturedroom/surface/polygoncorners

Before these latest display/raw-archive/attic-outline follow-ups, both full schemes
passed: iOS 847 tests / 2 skipped / zero failures (157.700 s), Mac 830 / 2 skipped /
zero failures (98.140 s). Generic unsigned iOS build passed. These are exact prior
iteration results, not verification of the follow-up. Focused new checks and a
fresh signed installation are pending. Full goal remains ACTIVE and unfinished.

## Latest user-approved loop/coaching amendment

The user explicitly answered **Change to loop-completed green**, superseding the
older evidence-only display trigger. LIVE_CAPTURE_REQUIREMENT.md and the current
handoff now record this. RoomLoopProgress detects a stable full viewing turn or
closed spatial walk; an out-and-back walk does not count. Missing geometry,
tracking loss and pose jumps cannot establish the milestone. Later observed
conflicts return orange. Green text is **Room loop complete**, not a coverage or
accuracy claim; saved evidence remains unchanged and incomplete areas survive.

Startup presentation now targets an observed lower wall corner and its upper
corner before tracking the room loop. Capture continues and Finish remains
available; guidance never runs/pauses/reconfigures ARSession. Targets use real
polygon vertices. The UI shows a small target ring with bottom-left instructions.
Optional Next Room resets the guide and loop, retaining the shared capture world.

Signed `device-loop-final.log` build succeeded and installed in place on iPhone.
The preceding focused iOS run passed 14 tests covering archive-error policy,
recovery, projection, polygon preservation and concave host containment. The new
loop tests are in the full Mac run `mac-loop-final.log`; result pending below.
Actual spreading/coaching/green and Finish/save remain user device checks.
No push, reset or source/native-format change. Full assembly goal remains active.

Final shared-code verification: mac-loop-final.xcresult completed successfully:
836 tests, 2 skipped, 0 failures (95.133 seconds).
All three RoomLoopProgressTests pass. Latest signed loop/corner-coaching build
installed in place successfully. No physical Finish/save pass or user approval
of exact visual equivalence has been received. The native-style limitation and
raw archive recovery limitation remain explicit. No push has occurred.

## Native restoration and double-tap — latest state

User rejected the custom outlines/coaching as too complex and reported furniture
not capturing. Restored native RoomCaptureView, native initial guidance/furniture
preview and its delegate-driven final processing. RoomCheckpointObserver forwards
the native session delegate, observing checkpoints only. ARSession authority now
comes from the native view's actual captureSession, so notes/photos/radiators use
the same world even when the SDK substitutes the injected session on simulator.
The former custom camera/line renderer and custom corner gate are removed.
TintColor is set orange/green; no claim that native outlines honor this tint.
Loop milestone status remains green as separately requested. Original package
formats are unchanged. Physical native capture/furniture/save acceptance pending.

Raw final-result archiving is independent of native final processing. Encoding
occurs before optional recovery writes; the SDK's opaque encoding error no longer
poisons ordinary checkpoint state. Actual I/O failure still reports an error.
A new iOS lifecycle regression proves completed checkpoint bytes survive optional
raw-artifact writes and invalid-key errors/retry. No app data reset/uninstall.

The user explicitly authorized double-tap to show rectangle/cube dimensions and
area. LiveElementInspection performs one bounded ray selection on the tap, using
finite polygon faces and oriented object boxes, with optional observed-depth
occlusion. Nearest opening wins over its host within 2 cm; duplicate identities,
invalid shapes, missing/stale frames fail closed. Card shows preliminary length,
height, object depth and surface/footprint area. Highlight is the detected polygon
or 12 box edges. No geometry edits, measurements saved, hit-testing loop, automatic
session restart or new persistent schema. Latest explicit user instruction
supersedes the former live-Inspect implementation stop for this limited behavior.

Focused iOS native restoration/double-tap/rendering suites passed 46 tests after
fixing the actual native-session ownership difference on simulator. Signed
native restoration installed; final double-tap/building update pending below.

## Building and drawing output continuation

User requested attic/dormer multi-sided walls/roof in Studio and USDC/IFC/OBJ,
then one entire-building 3D model. Existing accepted envelope polygons already
feed per-floor USDC/IFC/OBJ. Added Studio Building 3D model route from the accepted
layout, sharing ProjectUSDCExporter.makeScene exactly (no copy into an incompatible
legacy Studio design schema). It presents all floors at their accepted elevations,
with unknown elevations warned. Display-only materials are double-sided and
appearance-aware. Original saved furniture designs remain separate.
Added combined building OBJ with global vertex/normal index offsets and stable
floor/room/envelope groups; complete project export now includes it beside the
combined USDC and IFC. General arbitrary dormer reconstruction remains partial;
observed faces must be supplied/registered and confirmed, never generated from
floor-plan heights alone. No exterior roof construction claim.

PNG export now rasterizes the actual vector sheet (same annotations/alignment,
scale/title), records effective DPI and bounds bitmap allocation to 16 Mi pixels.
SVG accepts roof-window/overhead/stair layers with IDs, and subtracts confirmed
stair voids from floor fills/area labels. PlanRenderer likewise leaves confirmed
voids unpainted. Ordinary SVG output with no annotations remains byte-compatible.
Focused regressions include gable/combined OBJ index/elevation checks, SVG floor
area, PNG DPI/clipping/window visibility and raster allocation bounds. Final
Mac/phone results will be appended; no golden baselines replaced or push made.

## Building continuation verification

Focused Mac suites pass 51 tests (mac-building-final.log): LiveElementInspection,
SVGExporter, PlanRenderer, ProjectDrawingSet, ProjectLayoutExporter and
ProjectOBJExporter. Fixed a test color-channel assumption by using black floor
fill to count the removed void area independently of bitmap byte channel order.
New combined OBJ checks validate every global face/normal index, stable floor
IDs, gable vertices and upper-floor elevation exactly once. Native reimport of
the combined OBJ remains a separate reader gate. PNG DPI test and observed-window
visibility pass; no existing golden was regenerated.

Focused iOS native restoration/double-tap suites pass 46 tests
(ios-native-doubletap-final.log). This supersedes the earlier selected-run failure
which exposed SDK session substitution: coordinator now reads the authoritative
native view's session. Signed device-building-doubletap-final.log build succeeded;
last tiny OBJ-only export-route fix is building in device-install-ready.log.
No capture/furniture/save success is claimed before physical retest. Native tint
behavior is unknown. No private rendering APIs, schema additions or push.

Final current installation: device-install-ready.log BUILD SUCCEEDED and the
update installed in place on iPhone 14 Pro (bundle io.github.itsmebablu.dwalkscan.t1,
CoreDevice database sequence 3080). No reset/uninstall; saved scans retained.
Latest strict localization: 2,030 keys, no missing German/static literals;
style zero findings, whitespace passed, Python tools 26 passed. Current focused
Mac 51 / simulator 46 checks are iteration-specific; prior full scheme totals do
not certify later UI changes. Physical tint/furniture/double-tap/save, building
viewer interaction, whole-building reader inspection and remaining goal gates
are still pending. No push has occurred; full goal remains active.

## 10 December — independent whole-building geometry verification

Added native Model I/O reimport to the combined-building OBJ regression. It loads
actual meshes and checks the building's below-zero slab and 9 m gable peak, not
only OBJ text indices. Generated ignored matching OBJ/USDC/IFC/accepted-JSON
fixtures at .worktrees/mac-checks/20261210-building/fixtures. The synthetic upper
room has its own identity, as required by the IFC building contract; the first
fixture attempt correctly rejected the reused room ID and its failed log remains.
No original customer capture is represented by this synthetic fixture.

Independent OpenUSD and IfcOpenShell shape inspection verified all five gable
corners in world coordinates: accepted attic elevation 6 m, peak 9 m. Combined
IFC has two storeys and schema/shape validation reports zero issues. Native OBJ
reimport passed. USDC material-binding conformance remains a separate known gap.

Observed envelope walls now export as IFCWALL (IFC4/IFC2x3), retaining polygon
surface geometry, face ID and explicit unknown structural thickness. Inferred
faces remain proxies. New regression checks both schemas and inferred fallback.
IfcOpenShell independently reports zero schema/shape issues for both gable wall
fixtures. Eight focused tests pass in /tmp/dwalk-20261210-gable-ifc-tests.log;
failed initial fixture log /tmp/dwalk-20261210-building-tests.log is retained.
No native scan schema, scanner, UI, alignment, wall measurement or source data
changed in this pass. iPhone signed build in progress at
.worktrees/mac-checks/20261210-building/device-build.log. No push.

## 10 December — all-correspondence envelope registration

EnvelopeRegistration now fits every supplied correspondence with a proper rigid
Horn quaternion least-squares pose. Stable ordering removes tap-order dependence;
baseline/non-collinear spread and maximum residual still reject inadequate or
conflicting evidence. No scale, reflection, dropped outliers, automatic Apply or
source geometry edits. Historical accepted journals validate their exact legacy
residual calculation without being moved or rewritten. No schema change.

New regressions cover noisy redundant matches with initially collinear points,
order invariance, distance preservation, scale/reflection rejection, insufficient
spread, historical residual validation, planar corners and half-turn rotations.
Full Mac run passed 848 tests (2 skipped, zero failures). Focused iOS run passed
11 tests, including the planar/half-turn test added after the Mac build began.
Logs: .worktrees/mac-checks/20261210-registration/{mac,ios}.log; exits.tsv records
both exit codes as zero. These synthetic fits do not establish field accuracy.

The paired iPhone is currently unavailable according to elevated devicectl.
Device-specific build exited 70 because its destination was unavailable. Preparing
a generic signed iOS build; no installation of this alignment update yet.
No push. The previous building/export update remains the last installed version.

Generic signed iOS build subsequently succeeded (device-generic-build.log).
The compiled update is ready for installation when the paired iPhone reconnects.

## Alignment selection correction controls

EnvelopeAlignmentView already supports up to 12 point pairs. It now marks each
selected point with its correspondence number, prevents duplicate point choices
and more than one unmatched choice, and allows undoing the last pair without
clearing earlier work. Incomplete pairs and rejected rigid fits have explicit
guidance. Applying to the draft is still explicit; saved scans are unchanged.
English/German localization audit passes 2,034 keys; whitespace passes. Signed
iOS build succeeds in 20261210-registration/alignment-ui-build.log. Physical
alignment-screen interaction remains pending with the unavailable phone.

## Concave attic face/window export acceptance fixture

Added an L-shaped inclined face regression with a confirmed window in one arm,
checking both polygon windings. Analytic remaining surface area is
6.75*sqrt(2) = 9.545941546018392 square metres. Native export fixtures were
generated using TEST_RUNNER_DWALK_LAYOUT_INSPECTION (plain environment variables
are not forwarded by this Xcode test runner). Both selected tests pass; logs
/tmp/dwalk-20261210-concave.log and /tmp/dwalk-20261210-concave-fixtures.log.

Independent OpenUSD reads of USDC/USDZ, an OBJ parser and IfcOpenShell geometry
reads of IFC4/IFC2X3 all reproduce that area and Y bounds 6..10 m, applying the
floor elevation once. Sampled triangle interiors do not fill the concave notch
or the confirmed opening. OBJ convex cut pieces are triangulated by the reader;
its first invocation rejected an unexpected quad before that reader was corrected.
Fixtures, repeatable reader script and numerical report are under ignored
.worktrees/mac-checks/20261210-concave/. No production geometry change was needed.
This verifies the synthetic concave export path, not physical attic capture,
arbitrary dormer reconstruction or strict USD material conformance.

## Shared drawing text obstacles

PlanRenderer now records actual Core Text glyph bounds for drawn wall dimensions,
opening dimensions, window sill labels and object text, including their baseline
and rotation. Collision-aware room-name placement avoids these sheet-space boxes
as well as other room names. This is drawing-only: no wall, area, name, measurement
or stored geometry changes. Extra glyph-path bounds are measured only when the
collision-aware option is enabled. Existing non-collision drawing paths retain
their behavior. Bounds are finite/capped and the Foundation placement helper
reports impossible placement rather than silently deleting a label.

Final focused Mac suites pass 30 tests: RoomLabelPlacement, PlanRenderer and
ProjectDrawingSet. New tests check obstacle displacement, impossible/invalid
obstacles and actual rotated glyph-box bounds. Log:
/tmp/dwalk-20261210-label-obstacles-final.log. No golden regeneration.
This does NOT finish print acceptance: oversized room labels still use the legacy
fallback, clashes between dimension/opening labels themselves and the small-room
legend remain pending, as does rendered print-scale review. iOS signed build is
running at 20261210-registration/label-obstacles-ios-build.log. No push.
That signed iOS build subsequently succeeded; localization and whitespace checks
also pass. Physical drawing/interaction acceptance remains pending.

## Direct 3D attic corner correction

EnvelopeFaceDragView now offers the retained face-plane editor and an orthographic
3D axis editor. Choose X/Y/Z, rotate by 45 degrees or tilt between 30/60 degrees,
then drag numbered corners. Dashed original and solid draft boundaries remain
visible. Drag coordinates use a fixed named space to avoid handle-position
feedback; the camera/axis controls are locked during a drag. Nearly end-on axes,
non-finite coordinates and extreme per-gesture changes reject instead of jumping.
Numeric vertex editing remains available.

The Foundation EnvelopeCornerProjection changes exactly one world coordinate.
Existing ArchitecturalEnvelope.replacing performs shared-corner updates and
retains originalVertices once. Apply is unavailable for invalid incident planes
or invalid hosted openings. No native package, schema, scan session, source mesh,
locked field measurement or accepted revision is implicitly changed.

Five focused Mac tests pass; five iOS tests pass, including the added analytic
gable-ridge correction: raising both ridge endpoints by 0.5 m preserves shared
planar faces and changes the synthetic closed volume from 40 to 45 m³ while
retaining originals. Projection tests cover X/Y/Z across camera orientations,
end-on/invalid input and excessive drag rejection. Logs:
/tmp/dwalk-20261210-spatial-corners.log and -spatial-corners-ios.log.
Strict German/localization audit passes 2,042 keys and style audit has zero
findings. Signed build is running in
20261210-registration/spatial-corners-ios-build.log. iPhone remains unavailable.
Physical corner-drag hit targets, German layout, light/dark appearance and
Apply/reopen/Undo still require device acceptance; no field accuracy is claimed.
The signed iOS build subsequently succeeded. No push or installation occurred.

## Joint room-chain convergence

Reproduced a real solver failure with 30 sources joined by exact doorway/corner
correspondences, with translations up to 203 m and rotations up to 3.19 radians.
The identity-initialized solver exhausted its iterations and returned notConverged
(/tmp/dwalk-20261210-joint-chain-before.log). These deliberately synthetic poses
test registration algebra, not a physical 30-room house or room-overlap validity.

JointRoomPlacement now initializes an anchor-connected rigid pose from each
already verified pair fit before the existing joint refinement. Every constraint
still participates in refinement and the final maximum-residual gate, including
cycles. No source is discarded and no scale or geometry changes are introduced.
The fixed source stays identity; existing locked shared-measurement checks and
explicit preview/Apply remain in force. Stored accepted revisions are not solved
again or rewritten on read. No record/schema changes.

Sixteen focused Mac tests pass (JointRoomPlacement, RoomFeatureAlignment and
ThicknessPlacement); the initially requested ProjectLayoutTransferTests class
does not exist and is not counted as coverage. Current iOS run requests the real
ProjectTransferTests class, plus long-chain/reversed-order and existing conflict,
disconnected-graph, dimension-preservation and locked-placement tests.
Log: /tmp/dwalk-20261210-joint-chain-ios.log. Automatic discovery of ambiguous
neighbor connections remains partial; this fixes solving confirmed connections.
The focused iOS run subsequently passed all 26 tests, including reversed input
ordering. Signed device build is running at
20261210-registration/joint-chain-ios-build.log. No push or install yet.
That signed build succeeded. Elevated devicectl still lists the paired iPhone
as unavailable; installation remains pending without resetting any app data.

## Approved measurement evidence — model and append-only storage

User explicitly approved ELEMENT_MEASUREMENT_STORAGE_PROPOSAL.md as specified on
10 December. This includes the independent file and typed optional derived
overlays, mapping, transfer and explicit acceptance workflow. Do not ask again
for this same scope. Physical gates, source preservation and unknown accuracy
remain mandatory. The complete feature is not finished.

Added Foundation ElementMeasurement types for quantities, typed sources/methods,
repeat values, raw fresh/stable depth/plane hits, exact saved snapshots and
unbound/confirmed-rigid sessions. Confirmed sessions validate their recorded pose
against all retained feature correspondences. Unbound tap evidence cannot claim
a saved element. Repeat median/spread are distinct from physical accuracy; an
invented accuracy value, stale hit, mismatched distance, changed pose or wrong
target category rejects validation. Full snapshot data remain retained.

ElementMeasurementStore now uses the approved independent element-measurements.json
file, schema 1, 16 MiB bound, coordinated staged writes and recoverable backups.
It appends observations, reuses only identical snapshot/session identities, rejects
stale revision or changed saved-room context and never rewrites older history or
native scans. No UI invokes this store yet. Recording an observation does not add
an accepted override. No new dependency or native scan schema change.

Also strengthened current ElementReview snapshot validation for finite/bounded
geometry and duplicate provenance IDs, without rejecting unusual polygon shapes
or deleting malformed files. Nineteen focused old-format Mac tests passed.
New model/storage plus review suites pass 15 focused Mac tests; iOS run ongoing at
/tmp/dwalk-20261210-measurement-storage-ios.log. Logs also include
/tmp/dwalk-20261210-{review-bounds,measurement-schema,measurement-storage}.log.

Remaining approved work: companion transfer/localization and full import gates;
typed laser/manual entry/history; typed optional accepted layout overrides with
Preview/Apply/Accept/Undo and existing wall lock precedence; separately owned
tap session/alignment checkpoints; field/device and two-device acceptance.
Do not expose a working re-measure action or claim completion from these types.
The focused iOS run subsequently passed the same 15 tests, including malformed
review-file preservation and new measurement recovery. No field measurements
were collected or acceptance/device gates passed by these synthetic checks.

## Measurement companion project transfer

ProjectTransferPackage now prepares and validates the approved optional
element-measurements.json companion before publication. Source references are
localized only in the staged copy; collisions between historical cloud/local
identities reject instead of collapsing them. Missing references retain their
target/raw evidence and an explicit unresolved reason; mapping stays historical,
not an accepted measurement. Unbound tap evidence stays unbound. Snapshot/session
and raw repeat data are unchanged. Sender primary bytes are not re-encoded.

Added final concurrent-write/backup checks and receiver validation before native
asset moves. A project-owned compatibility notice explains older-app re-export
and optional-overlay resave limitations. Existing projects with no companion
continue to transfer. No native package, project manifest schema or dependency
change. Bound historical observations may retain a nonempty unresolved reason;
storage still refuses to append them as current exact bindings.

Twenty-one focused Mac tests pass across model/storage/transfer and ProjectTransfer.
Regressions verify byte-identical sender file, native scan inventory, exact or
historical mapping, raw evidence, cloud/local collisions and concurrent writes.
A malformed companion with a recomputed matching inventory is rejected before
any recipient asset/catalogue publication. iOS run is ongoing at
/tmp/dwalk-20261210-measurement-transfer-ios.log; Mac log ends in -transfer.log.
Two-physical-device AirDrop remains pending. Laser/manual UI, typed accepted
overrides and independently owned tap-session workflows are not implemented yet.
The focused iOS run subsequently passed the same 21 tests. Signed build is running
at 20261210-registration/measurement-transfer-ios-build.log. No push.
That signed build succeeded. The paired iPhone remains unavailable; no install.
This integration covers the native entire-project transfer payload. The separate
accepted-layout drawing/model ZIP must also carry referenced measurement evidence
when typed accepted overrides are introduced; do not count that future integration
as complete from these transfer tests.

## Entered measurement evidence and current iPhone update

Added room/element entry and project evidence history routes to element review,
including rooms with no flags. Laser/manual input records typed targets, individual
repeats and their median/spread with unknown accuracy. It does not apply geometry
or change locked values. A clear-height entry requires explicit confirmation and
never copies a wall-height surrogate. Opening/wall identities remain distinct.
History labels exact, historical, unbound and other-floor associations separately.

Entry supports metres/mm/feet/inches and combined whole-feet/fractional-inches,
using the selected locale's decimal separator. Thousands separators and partial
parses reject. The first targeted test exposed Foundation accepting `12junk` as
12 despite lenient:false; a full decimal grammar now prevents this. A compiler
crash exposed a catch-variable/property name collision; explicit self.error fixes
it. Failed logs remain /tmp/dwalk-20261210-measurement-entry{,-fixed}.log.

Eight final focused Mac tests pass in -measurement-entry-final.log, including
unit/locale parsing, typed target rejection, retained repeats, geometry identity,
storage recovery and malformed data preservation. Signed connected-device build
succeeded at 20261210-registration/measurement-entry-device-build.log. Strict
localization passes 2,081 keys; style and whitespace pass. iOS UI compilation is
verified by this signed build; final entry interaction still needs device testing.

User explicitly requested installation; paired iPhone is available. Installing
bundle io.github.itsmebablu.dwalkscan.t1 in place, without uninstall/reset. Result
will follow. Accepted typed overrides and live tap re-measure remain unfinished;
existing locked wall-length editor remains separate. No push.
Installation confirmed on iPhone 14 Pro: CoreDevice database sequence 3152,
application bundle 9BDCD81E-0AFE-4EA1-98EC-1ED312C39476. No uninstall/reset.

## User amendment — thickness measurements, persistent compact AR card, tips

User prioritized wall thickness in 2D measurements and installation, confirmed
scan values should load automatically with optional later field entry, then asked
for a smaller persistent double-tap card and Settings tips/scanning instructions.
RoomMeasurements now exposes supported entered/estimated thickness provenance,
and room/house measurement lists display per-wall thickness. Assumed drawing
defaults and invalid/missing values display as not established from this scan;
they are never promoted to measured thickness. No new thickness estimator or
automatic confirmation was added. Physical thickness acceptance remains pending.

AR detail card is narrower/denser while retaining a 44-point close target. It
keeps its cached selection through temporary RoomPlan ID removal. A second tap
refreshes/selects current scan details; an empty tap does not dismiss the card.
Existing display-link projection closes it only after the element stays outside
the view context for 0.6 seconds or lies over 8 m beyond its bounds; tracking loss
does not trigger dismissal. No fixed lifetime, additional hit-testing loop,
measurement write, AR session restart or capture outline change. Still preliminary
scan dimensions, not the separate aligned tap re-measurement workflow.

Tips is available in app and project settings, with the user's walking/distance,
wall/corner/frame, lighting, small-room, doorway, photo/note/audio guidance and
double-tap behavior. Guidance preserves continuous Finish-once capture and the
loop-green/unknown-accuracy distinction. English/German, system-aware light/dark.

Twelve focused Mac measurement/inspection tests pass; strict localization passes
2,108 keys, style/whitespace pass. Signed iOS build succeeds at
20261210-registration/thickness-tips-device-build.log. Installing on available
iPhone now; gesture behavior, popup size and actual scan thickness need physical
acceptance. No push or reset.
Installation confirmed: iPhone 14 Pro, same t1 bundle, CoreDevice database sequence
3160, application 08887671-1B2F-4B53-AA7C-DF62CB0F9BD8. No uninstall/reset.

## 10 December — approved typed measurement corrections

Implemented the approved independent evidence-to-layout workflow in
`ElementDimensionOverride.swift` and `ElementDimensionCorrectionView.swift`.
Entered wall lengths and opening width/height/sill values require exact current
source snapshots, explicit Preview and Apply to draft, followed by parent Accept.
Matching shared opening observations update together; host bounds, overlap and
locked conflicts are checked. Raw measurements/native scans remain unchanged.
Records retain pre-edit target snapshots; journal Undo retains evidence history.
Clear-height correction requires one closed registered observed flat envelope,
matching complete plan boundary, and observed horizontal floor/ceiling surfaces.
Uniform wall heights alone are insufficient. Sloped, inferred, incomplete and
ambiguous ceiling geometry is rejected rather than flattened.

Journal acceptance and transfer validate linked measurement evidence. Layout ZIPs
include matching evidence plus accepted revision metadata even for PDF/model-only
selection. Missing evidence rejects publication; historical associations remain
visible. Optional entered values do not replace automatic scan measurements.

Verification of this revision: 37 focused Mac tests and 37 focused iOS Simulator
tests passed (override, revision, transfer, layout exporter). Strict localization
passed, 2,124 keys with no missing German or unextracted literals. Logs:
`/tmp/dwalk-20261210-dimension-overrides-complete.log` and
`/tmp/dwalk-20261210-overrides-ios.log`. Device build/install follows separately.
These checks do not certify measurement accuracy, physical scanner behavior or
full assembly-goal completion. Separately owned AR tap remeasurement session,
physical transfer/Accept/Undo checks and existing goal gates remain outstanding.

Signed generic iOS build succeeded (`/tmp/dwalk-20261210-overrides-device.log`).
Installed in place on paired iPhone 14 Pro, bundle
`io.github.itsmebablu.dwalkscan.t1`, database sequence 3168, installation
`0AABE8A2-ABDD-47B5-BFCE-1ABCFBED256D/dWalkScan.app`.
No uninstall/reset or Git push. Native device interaction remains user verification.

## 10 December — separate unbound tap measurement session

Added `TapMeasurementDraft` and `TapMeasurementView`, linked from saved Project
layout element review (not live RoomPlan/post-save capture review). Start is
explicit and requests camera access. The view creates and owns its own ARSession;
it never accesses/reconfigures RoomPlan. Two taps use existing detected plane
geometry only, normal tracking and fresh frames (<=0.5s), bounded hit distance,
retained frame/time/method and nil normal when not measured. No estimated-plane
hit, nearest saved element mapping or implicit alignment is used. Endpoint markers
and paired lines show retained readings. The quantity is fixed once started.

Tracking loss after first stable tracking, session interruption/failure,
backgrounding and leaving the view stop/pause the session and invalidate the
incomplete pair. Completed repeats remain available for saving, up to 20 with
median and raw hit pairs. Reopening starts a new session identity. Saving uses
the coordinated independent measurement companion and stale-write checks, with
no geometry edit or source snapshot association. These observations remain
explicitly unbound in measurement history. Rigid correspondence/alignment UI
and binding of tap observations are still unfinished; typed override application
continues to reject tap sources.

Verification: 9 focused Mac and 9 focused iOS Simulator checks passed (draft,
measurement schema and store), including invalid/stale/reversed-time hits,
interruption across endpoint pairs, retained completed readings and repeat cap.
Logs `/tmp/dwalk-20261210-tap-mac.log` and
`/tmp/dwalk-20261210-tap-ios.log`. Localization passed: 2,140 keys, no gaps.
Physical gate: detect wall planes, choose/repeat actual dimension endpoints,
compare with a laser, leave/reenter the view, background during a pair, save and
reopen unbound evidence, confirm native scans unchanged and RoomPlan camera
ownership unaffected. Plane hits and synthetic checks do not certify accuracy.

Final tap-screen recovery refinement: Reload measurement evidence preserves the
current unsaved readings after a stale-write failure. Strict localization now
passes 2,141 keys. Signed device build succeeded
(`/tmp/dwalk-20261210-tap-device-final.log`); installed in place on iPhone 14 Pro,
bundle `io.github.itsmebablu.dwalkscan.t1`, sequence 3184, installation
`1C22A6AF-77D6-444F-925E-66128A536358/dWalkScan.app`. No reset/uninstall/push.
Physical interaction/alignment acceptance is still pending.

## 10 December — drawing readability, pillars/beams and irregular openings

User explicitly asked to keep progressing, proactively improve the app, recognize
pillars/beams, support multi-shaped roofs/rooms/windows/doors and German/commercial
building use. These supplement the existing goal; physical gates remain open.

Implemented conservative `ArchitecturalFeatureRecognition`: closed interior
wall loops (not a room's outer boundary, open loops, door-hosted loops or furniture)
become possible pillar/shaft proposals. Narrow observed elevated horizontal faces
can propose a beam/bulkhead underside; its top and clear space below remain unknown.
`ArchitecturalFeatureEditor` shows these proposals, requiring explicit classification,
floor contact or clear space, and valid vertical interval. Pillars do not partition
rooms. Confirmed pillar geometry is separate from original scan walls and reaches
project mesh/USDC/OBJ, 2D outlines, DXF STUETZEN/COLUMNS and semantic IFC columns.
Original captures remain unchanged; parent Accept/Undo remain explicit.

`InclinedOpening` adds optional polygonal and elementKind fields (absent retains
legacy rectangular-window interpretation). Three to 128 ordered observed corners
are supported only in explicit polygon mode; legacy incomplete rectangles still
reject. Concave host cuts subtract triangulated opening footprints, not their
convex hull. Width/height are explicitly marked in-plane bounding spans for
irregular outlines. Vertical polygon doors retain door semantics; unsupported
sloped doors reject. Registered mesh door/window observations remain separate
from the envelope. Editors now expose observed host faces and all boundary corners.
USDC triangulates the actual boundary; OBJ indices/loops retain every corner;
SVG/DXF no longer silently skip non-four-corner openings; IFC retains host/void/fill
relationships and emits IFCDOOR for door outlines. No frame/reveal depth or door
swing is invented. Old apps may reject/drop new optional polygon data on resave;
no lossless backwards-editing claim.

Added optional commercial-room use suggestions from observed furniture/geometry:
office, meeting/training/classroom, kitchenette, WC, storage and circulation.
Ambiguous alternatives remain visible. Explicit naming edits the derived layout
draft only; no automatic renaming, room splitting, occupancy or DIN certification.
Native RoomPlan residential taxonomy and scan formats remain unchanged. German
terms include Stütze, Unterzug, Schacht, Podest and Fenster-/Türumrisse.

PDF export now substitutes short stable room identifiers for labels that cannot
fit, preserving full names/areas on paginated room-key sheets. PNG includes all
key sheets rather than exporting orphan identifiers. The fixed architectural scale
and source geometry remain unchanged. CoreText wraps the key without dropping
text. Export-only annotation lanes move colliding dimension text with leaders;
all measured values are retained. The renderer draws furniture/opening/dimension
passes before room labels so later furniture cannot paint over earlier text.
Highly saturated pages may still need manual print/layout review; no universal
non-overlap claim is made. Native UI label defaults remain unchanged.

Verification so far: full Mac suite passed 890 tests, 2 skipped, zero failures
(`/tmp/dwalk-20261210-extended-goal-mac.log`). Subsequent dimension-lane delta passed
42 focused Mac drawing/export checks (`/tmp/dwalk-20261210-drawing-lanes-mac.log`).
Full iOS run is in progress (`/tmp/dwalk-20261210-extended-goal-ios.log`).
Strict localization passed 2,196 keys, no German/literal gaps. Poppler rendered
both small-room-key pages and they were visually inspected in
`/tmp/dwalk-20261210-room-key-final/`. IFC4 and IFC2x3 pillar and polygon-door
fixtures passed independent IfcOpenShell schema and geometry validation with zero
issues (`/tmp/dwalk-20261210-members/`). Reader success is synthetic, not device,
Revit or measurement-accuracy acceptance. Full goal remains active/unfinished.

## 10 December — multi-pitch verification and photo gallery modernization

Full iOS baseline passed 910 tests, 2 skipped, zero failures
(`/tmp/dwalk-20261210-extended-goal-ios.log`). Follow-up member/render/multi-pitch
Mac delta passed 40 focused tests. New synthetic roof fixture has four slopes,
seven-sided gables, a pentagonal window and analytic interior volume 45 m³.
Native USDC and USDZ files passed independent OpenUSD metre/Y-up/identity,
world-bounds, face-area and exact five-edge pane checks. IFC4 and IFC2x3 passed
independent schema/geometry checks with exactly one storey and zero issues.
Files: `/tmp/dwalk-20261210-multipitch-final/`. Inspector was extended to validate
simple polygon panes, retaining corner-count, boundary, area and topology checks;
six portable inspector tests pass. Initial reader failures were fixture inventory
and four-corner reader assumptions, corrected without weakening geometry checks.
Strict USD material-binding conformance is still a known separate limitation.

At the user's request, modernized project photos: default dated All photos grid
(adaptive on larger screens), retained By room/Albums, immersive full-screen library
presentation on iOS, stable image viewport when controls toggle, adjacent-page
loading and initial selection assigned before display. Removed onAppear resets
that could jump back to the initial photo after sharing. Native iOS UIScrollView
owns pinch/double-tap zoom and enables image panning only when zoomed, leaving the
parent pager free at fit scale. Source orientation/EXIF/legacy pose handling stays
in PhotoImageProcessor; originals and room/project associations are unchanged.
Swipe-down dismissal is guarded while zoomed. Filmstrip has accessible labels,
selected traits, minimum hit areas and Reduce Motion-aware selection animation.
Added native zoom accessibility actions. No system Photos import or permission.

Verification: 19 focused iOS photo/shape checks passed, then 12 focused native
zoom/orientation/cache/asset checks passed. Logs:
`/tmp/dwalk-20261210-photos-shapes-ios.log` and
`/tmp/dwalk-20261210-photo-zoom-ios.log`. Strict localization passes 2,202 keys.
Signed build `/tmp/dwalk-20261210-gallery-members-device.log` succeeded and was
installed in place on paired iPhone 14 Pro, bundle
`io.github.itsmebablu.dwalkscan.t1`, sequence 3192, installation
`778D3A61-23E9-4FEA-9D79-E6E5AD052278/dWalkScan.app`. No reset/uninstall/push.
Physical paging/zoom/dismissal, scan/save, furniture, room separation and measurement
acceptance remain pending; installation is not acceptance. Goal remains active.

## 11 December — installation hold, paging correction and reviewed tap alignment

Latest explicit user instruction: continue coding, DO NOT INSTALL NOW; install
only after the goal work. The phone still has sequence 3192. No subsequent local
fix below has been installed. No Git push is authorized.

User reported that horizontal photo paging still misbehaved in 3192. Removed the
parent SwiftUI DragGesture competing with UIKit paging. Dismissal is now a native
one-finger recognizer on the image: only clearly downward travel at fit scale can
begin dismissal, and it permits simultaneous parent page pans so a swipe that
starts diagonally cannot lock out horizontal paging. Native zoomed image owns
panning; no dismissal while zoomed. Added direction, fit-scale and recognizer
coexistence checks. Separated bounded 32 MiB/three-entry viewer cache from the
12 MiB thumbnail cache; full-size pages no longer evict the filmstrip. Thumbnail
decodes use utility priority. Thirteen focused iOS checks passed, no installation
(`/tmp/dwalk-20261210-photo-paging-final-ios.log`). Shared gallery Mac compatibility
checks also passed (`/tmp/dwalk-20261210-gallery-compat-mac.log`). Physical swiping
remains unverified until the user permits the post-goal installation.

Implemented `TapMeasurementAlignment` and optional reviewed saved-room alignment
in the separate measurement screen. User chooses a target and explicitly matches
at least three supported saved corners to fresh hits. Proper rigid fit is bounded
and rejects inverted/gravity-inconsistent, stale, duplicate or poorly spread
matches. Preview then explicit Confirm; no nearest-element binding or rescaling.
Recording requires no capture-session restart/reconfiguration. User can continue
unbound if alignment cannot be established. Tracking loss stops the session and
discards only an unfinished pair. Removing an unsaved association retains raw
repeat hits. A changed floor invalidates association review and prevents bound
saving; readings may be retained unbound. Retried saves reuse their observation
identity rather than silently appending another copy after a recoverable failure.
Source native geometry is unchanged; unknown accuracy remains nil.

Aligned tap values now support the same explicit correction Preview -> Apply to
draft -> parent Accept/Undo workflow. Only an exact current snapshot, confirmed
rigid session with supported distinct source-corner matches and Y-up pose may
qualify. Unbound/historical/inverted evidence cannot drive geometry. Original hit
pairs, source=Tap, method, snapshot and session remain in the companion and linked
accepted revision; no relabeling as manual/laser or verified accuracy. Existing
host, opening, clear-height envelope and lock checks remain. Wall-length rows now
show evidence source and locale/unit-aware display. Physical alignment, gesture,
laser, interruption and transfer acceptance remain required; live 9.2/9.3 gates
have not been waived.

Verification: 17 focused Mac alignment/evidence/photo checks passed, then 16 iOS
alignment/paging checks passed. Subsequent aligned-correction/store/transfer Mac
run passed 27 checks (`/tmp/dwalk-20261210-reviewed-tap-corrections-mac.log`). Latest
opening-host/shape/tap regression run passed 21 Mac checks
(`/tmp/dwalk-20261211-opening-hosts-mac.log`). Current expanded iOS delta must still
be run. Strict localization passes 2,235 keys. Goal is ACTIVE and unfinished.

## 11 December — observed opening-aware architectural hosts

`ArchitecturalMeshFaces` now processes validated classified window/door components
before host components. Closed coplanar observed panes may complete a roof's
window hole or a wall's door notch, with source face IDs retained. This makes
unique host detection possible for real classified meshes rather than only
synthetic full uncut roof rectangles. Unknown/furniture gaps, inset/noncoplanar
panes, conflicting host classifications, branched/non-manifold boundaries and
unsupported dense contours remain rejected/unresolved. A boundary adjacency walk
replaces repeated linear boundary searches. Source mesh remains unchanged.
Small classified opening polygons can survive the general architectural-area
filter for explicit review. No missing ceiling or roof is inferred from furniture.

Added regression fixtures for a sloped roof ring around a flush classified window,
a door notch touching a wall boundary, furniture/inset counterexamples, analytic
net cut area and stable source IDs. Irregular door/window bounding spans now use
horizontal/upward axes within a vertical/sloped host, independent of starting
corner; legacy rectangular records preserve their interpretation. Polygon doors
require a sufficiently vertical observed host. Dec11 Mac checks above passed;
iOS/independent replay of this latest extraction delta remains pending.

### 11 December — frame alignment and current paging checkpoint

Installation remains on hold at the user's request; phone build 3192 does not
contain these local fixes. No push. The parent gallery drag gesture is removed;
fitted images leave horizontal panning to the page controller, while downward
dismissal requires a deliberate vertical gesture and never dismisses a zoomed
image. Physical paging feel remains unverified.

Saved-room tap alignment can now use observed hosted door/window lower and upper
frame corners when legacy or curved room contours lack supported floor corners.
Unsupported bounding-box corners remain excluded. The corner map uses a 3D
orthographic projection to distinguish upper/lower corners. Coordinates remain
scan estimates; users explicitly identify, preview and confirm correspondences.
No measurement accuracy or automatic physical correspondence is claimed.

Current iOS targeted run: `/tmp/dwalk-20261211-frame-hosts-ios.log`, 25 tests,
zero failures, TEST SUCCEEDED. Covers frame alignment, typed corrections, opening
host reconstruction, irregular openings and native photo paging/zoom policy.
Localization audit: 2241 keys, no missing German or unextracted literals.
`git diff --check` passes. A full Mac regression was started; first invocation
failed only because development entitlements require signing. The documented
CODE_SIGNING_ALLOWED=NO invocation passed: 902 tests, two skipped, zero
failures, TEST SUCCEEDED in `/tmp/dwalk-20261211-current-goal-mac-unsigned.log`.
The full iOS simulator suite passed: 923 tests, two skipped, zero failures,
TEST SUCCEEDED in `/tmp/dwalk-20261211-current-goal-ios.log`. Eleven Python
export-inspector tooling checks
also pass (run from Scripts, where their direct imports resolve). Full goal and
all physical gates remain unfinished.

Generic iPhone arm64 build also ended BUILD SUCCEEDED with signing disabled:
`/tmp/dwalk-20261211-current-goal-device-build.log`. No physical device was
installed, launched or modified. Remaining physical capture, photo gesture feel,
measurement/alignment and transfer gates are open; strict native USD material
conformance and genuine DWG support are not claimed.

## 11 December — explicit native model delivery and collision protection

Project export now offers USDC separately, with native USDC per selected floor
and a combined building scene. All formats / all layouts include USDC. USDZ
selection now produces a genuine combined USDZ file when combined output is
enabled, including single-floor selections; no differently named format stands
in for it. USDC and USDZ use their own format folders. Individual floor source
data and the selected immutable revision remain unchanged.

Combined OBJ/IFC/PDF/USDC/USDZ names are chosen around already written floor
files, preventing a floor named like the project/building from being overwritten.
The JSON accepted-layout entry point is reserved before allocating floor stems,
so a floor named Accepted-Layout receives a suffix and both JSON types survive.
The DWG limitation no longer claims DXF was supplied when it was not selected.

Mac ProjectLayoutExporterTests: 16 passed, zero failures, TEST SUCCEEDED in
`/tmp/dwalk-20261211-native-delivery-final-mac.log`. Disposable exported fixture:
`/tmp/dwalk-20261211-native-delivery-final/native-model-delivery`. Apple Model I/O
reopens per-floor and combined native models and confirms vertical bounds.
Independent OpenUSD inspection of six USDC/USDZ files confirms exact floor UUIDs,
nonempty mesh geometry, metre units, Y-up and both-floor combined height. Reader
report is `independent-openusd-check.json` in that fixture (outside the delivered
ZIP). Initial checker mistakenly counted floor_slab mesh names as floor roots;
corrected reader compares the exact manifest floor UUIDs and Xform prims. Strict
material conformance remains unproven; manifest retains the known warning.

iOS native-export/hierarchy run passed: 22 tests, zero failures, TEST SUCCEEDED
in `/tmp/dwalk-20261211-native-delivery-ios.log`. A subsequent defensive filename
allocation change propagates directory-read failures instead of guessing that a
directory is empty; 16 Mac export checks passed, zero failures, TEST SUCCEEDED in
`/tmp/dwalk-20261211-native-delivery-read-errors-mac.log`. No Xcode job remains
running at this checkpoint. Localization: 2243 keys, no missing German or
unextracted literals. No installation or push; full goal remains unfinished.

## 11 December — original mesh registration traceability

Model-only grouped delivery previously copied original scan meshes but omitted
the revision carrying their registrations, and its coordinate notice referenced
a JSON path that might not exist. Source-mesh deliveries now always retain the
exact selected layout snapshot: JSON/accepted-layout.json when JSON is selected,
Evidence/accepted-layout.json for grouped model-only output, or the established
root accepted-layout.json otherwise. Measurement overrides reuse this same
snapshot rather than serializing a second independent copy. Snapshot payload is
bounded at 64 MiB. Raw mesh bytes stay in original session coordinates, unchanged.

Source manifest records point to the actual retained snapshot path and state
that missing registrations remain unresolved. Mesh sources must belong to the
selected floors or their registered envelope source; unrelated source payloads
reject before publication. Identical payload bytes still deduplicate on disk
while every source association is retained.

Mac checks passed: 24 tests, zero failures, TEST SUCCEEDED in
`/tmp/dwalk-20261211-source-registration-mac.log`. Tests compare full retained
revision/registration values, original mesh bytes and SHA-256 across grouped
model-only, grouped JSON+model and legacy folder layouts. They also verify
unrelated source rejection preserves an existing destination byte-for-byte.
iOS regression passed: 24 tests, zero failures, TEST SUCCEEDED in
`/tmp/dwalk-20261211-source-registration-ios.log`. No install or push.

The original USDC + JSON requirement also applies when USDC alone is selected.
Such deliveries now include Evidence/accepted-layout.json even without source
meshes or entered corrections. The USDC row explicitly describes the matching
JSON. A new archive regression verifies the exact revision and unresolved items
survive, per-floor and combined native files exist, and no USDZ is manufactured
when only USDC was requested. Final Mac subset: 25 tests, zero failures,
TEST SUCCEEDED (`/tmp/dwalk-20261211-usdc-json-mac.log`). Locale audit: 2244 keys,
no missing German/unextracted literals; diff check clean. Unsigned iPhone arm64 build ended BUILD SUCCEEDED in
`/tmp/dwalk-20261211-source-registration-device-build.log`. No Xcode job remains
running at this checkpoint. Full goal and physical gates remain open.

## 11 December — fragmented observed attic surfaces

ArchitecturalMeshFaces now welds only exact coincident coordinates when saved
triangles use separate indices for the same vertex. This restores connectivity
without moving or snapping capture evidence. Finite coordinates and the existing
250,000-vertex saved-mesh bound are checked before hashing. Valid small observed
components are retained in a bounded 512-candidate buffer until existing exact
coplanar stitching runs; the area cutoff then applies to their reconstructed
union. Gaps, overlaps and furniture do not supply missing roof geometry.

Small window/door fragments below the retained opening threshold cannot back a
host hole before they have a valid retained component; they cannot disappear
while silently leaving a filled gross roof. Tests cover exact repeated triangle
vertices, adjacent individually subthreshold anchors, input-order stability,
gap/furniture counterexamples, duplicate overlapping triangles, nonfinite input
and a filtered tiny pane inside a roof hole.

Mac delta: 17 tests, zero failures, TEST SUCCEEDED in
`/tmp/dwalk-20261211-fragmented-envelope-final-mac.log`. An initial new furniture
fixture wrongly expected rejection of a triangle whose analytic area exceeded
the cutoff; its dimensions were corrected to test the intended subthreshold
case. The earlier failed log remains preserved. iOS delta also passed 17 tests,
zero failures, TEST SUCCEEDED in `/tmp/dwalk-20261211-fragmented-envelope-ios.log`.
General noisy/fragmented/glass reconstruction and physical acceptance are still
not claimed complete. No install or push.

The original known-gable acceptance case now also runs through classified saved
triangle extraction rather than starting with prepared polygon faces. Every
triangle has separate vertex indices. The reconstructed 4 m span / 5 m length /
1 m knee wall / 3 m ridge yields seven observed faces, two five-vertex gables,
two 45-degree slopes, ridge height 3 m and volume 40 m³. Removing one observed
roof surface leaves volume unknown and reports an incomplete boundary. Raw input
and deterministic output checks are retained. Mac: 14 tests passed, zero failures,
TEST SUCCEEDED in `/tmp/dwalk-20261211-triangle-gable-mac.log`. iOS also passed
14 tests, zero failures, TEST SUCCEEDED in
`/tmp/dwalk-20261211-triangle-gable-ios.log`. No Xcode job remains running at
this checkpoint.

Read-only CoreDevice inventory on 11 December found the physical iPhone's tunnel
unavailable. No app-container copy, install, launch, reset or device write was
attempted. Native house replay and physical acceptance remain missing; the
triangle fixtures above are synthetic, not surveyed building measurements.

## 11 December — native USD material conformance on OS 27+

Investigated the actual native writer failure rather than suppressing validation.
Model I/O can export binary USDC on this SDK, but its trial re-export loses
authored metre metadata and introduces 66 shader type errors (67 total errors).
RealityKit Entity.write generates a compiled asset bundle under the trial USD
names; OpenUSD rejects it. Neither conversion was adopted. Temporary probe logs
and failed files remain under /tmp/dwalk-20261211-*.

The installed public USDKit framework provides the required solution on iOS/macOS
27+. The exporter now writes its generated SceneKit scene to a private temporary
USDC, applies MaterialBindingAPI to bound prims through USDStage/ USDPrim, and
exports genuine binary USDC or a native USDZ package. It does not rescale, rebuild
mesh geometry, change accepted IDs or edit original scans. This is a public system
SDK API, with conditional import/runtime guard; no external dependency, package
or schema change. Failure propagates. Unsupported extensions reject before any
destination write. Older runtime fallback keeps the explicit usdMaterials
limitation; older-runtime material conformance is NOT proven.

The actual production exporter regenerated direct multi-floor, attic/window and
multi-pitch fixtures in `/tmp/dwalk-20261211-usdkit-production`. All six native
USDC/USDZ files passed the 30 available independent OpenUSD validators with
strict warnings (zero errors/warnings), plus the separate geometry/ID/hierarchy/
triangle/world-bound/cut-area/window-boundary/metre/Y-up inspector. The three USDZ
archives additionally have a USD root as first entry, uncompressed unencrypted
64-byte-aligned entries and valid CRCs. Material-binding conformance is no longer
a known failure on the tested OS 27 production path. This does not certify
physical measurements or every possible future scene/shader.

Verification: 25 Mac export/native-hierarchy tests passed, zero failures,
`/tmp/dwalk-20261211-usdkit-production-mac.log`; two subsequent direct schema/metre
and unsupported-extension assertions passed in
`/tmp/dwalk-20261211-usdkit-schema-assertions-mac.log`. iOS passed all 27 export/
hierarchy checks, zero failures, TEST SUCCEEDED in
`/tmp/dwalk-20261211-usdkit-production-ios.log`. Mac binary load command verified
LC_LOAD_WEAK_DYLIB for USDKit; older deployment targets were retained. Hardware
compile ended BUILD SUCCEEDED in `/tmp/dwalk-20261211-usdkit-device-build.log`.
The iPhone debug dylib also has LC_LOAD_WEAK_DYLIB for USDKit. No Xcode job remains
running at this checkpoint.

New independent gate: Scripts/check_project_usd_schema.py requires the material
binding, shader SDR and stage metadata validators; unavailable readers/validators
never pass. Errors/strict warnings fail. Reports cannot overwrite their source
even through hard links. Five checker regressions pass in the existing temporary
OpenUSD Python environment, plus six existing geometry-inspector tooling checks.
Retained old SceneKit-only files fail as negative controls (16 errors per combined
USDC/USDZ fixture); their bytes were verified unchanged.

Read docs/assembly/USD_EXPORT_CONFORMANCE.md and the appended runChecks.md gate.
Recorded device OS is 27.2.1 but its tunnel is unavailable; no phone execution,
installation, push or physical reader acceptance occurred. Full goal remains
active with raw house replay, field/device/transfer, general noisy topology and
other remaining gates still open.

## 11 December — adding aligned captures preserves floor evidence

Found an actual data-loss path in RoomAlignmentView: rebuilding a Floor through
a manual metadata whitelist dropped elementDimensionOverrides while retaining
the altered opening dimensions. The correction's provenance and lock could
therefore disappear when another capture was added. Moved assembly into
ProjectFloorAssembly.addingAlignedCapture. It starts with the existing Floor
value and replaces only the assembled house/source list plus the new validated
rigid registration. Existing field values, override records, target snapshots,
architectural metadata, floor identity/name/order/elevation and source references
are retained. Incoming local walls/openings/polygons remain unchanged; only the
room transforms are composed. Repeated capture identity (including local/cloud
aliases with the same kind/item ID) rejects before changing the draft.

Also fixed provenance revival: the previous flow cleared jointPlacement after
adding a source, allowing old source-registration residuals to appear independent
again. Existing scoped joint constraints/corrections now remain attached to their
unchanged old groups. The new source receives its own registration and is not
inserted into historical constraints. RegistrationQuality continues to withhold
old independent thickness evidence; no residual becomes physical accuracy.

RoomAlignmentView now freezes a draft baseline, clears pending matches/proposals
when the supplied floor changes and invalidates late asynchronous proposal loads.
The parent checks the floor again before adoption. A failed/stale callback keeps
the sheet open with an explicit reopen message; repeat submits and late proposal
publication during dismissal are guarded. English/German strings are present.
These UI interaction guards compile but still require a physical interaction test.

Verification: final targeted Mac set passed 20 tests, zero failures, TEST SUCCEEDED
in `/tmp/dwalk-20261211-aligned-capture-provenance-mac.log`; same 20 checks passed
on iOS in `/tmp/dwalk-20261211-aligned-capture-provenance-ios.log`. Earlier focused
alignment sets also passed; do not sum overlapping subsets into a full-suite
claim. Tests exercise adding a capture after an applied laser opening-height
correction, retained wall locks, explicit Accept/reopen/Undo, byte-identical
measurement companion, source-ID duplication and retained joint residual status.
Strict locale audit: 2246 keys, no missing German/unextracted literals; diff check
passes. No Xcode job remains running at this checkpoint. No installation or push.
General automatic alignment/noisy topology and physical/native replay remain
unfinished; this evidence-preservation fix does not complete the full goal.

## 11 December — mutual corner evidence for placement proposals

RoomFeatureAlignment previously greedily claimed each target corner for the
first nearby source corner. Two source corners 6 cm apart could compete for one
target within the existing 8 cm proposal tolerance, and iteration order selected
one as independent supporting evidence. Discovery now collects the complete
nearby graph for each doorway seed and accepts only mutually unique corner
correspondences. Ambiguous corners are withheld from automatic supporting matches
and surfaced in the matching UI for explicit physical-feature selection. Other
independent supported correspondences/placements remain available; two distinct
doorway placements still appear as alternatives rather than being auto-selected.

Rooms, walls and doors are traversed by stable IDs before proposal construction.
A bounded spatial lookup replaces the repeated scan of every target corner;
finite/bounded world coordinates are checked before integer cell conversion.
No speed or physical-accuracy improvement is claimed without a real benchmark.
The established doorway/corner evidence and proposal count limits remain. A new
ephemeral Discovery result carries review feedback; stored records/schemas are
unchanged. The existing proposals API remains available. The UI also states when
more than eight alternatives exist instead of implying the displayed prefix is
exhaustive. No proposal is applied without the existing confirmation workflow.

Tests cover source-to-target competition in both directions, a valid unique
correspondence control, distinct doorway placements, identical proposals after
room/wall/opening input permutation, negative-coordinate rigid placement, invalid
world coordinates and unchanged source room geometry. Mac and iOS each passed
17 focused alignment/assembly/joint-placement checks, zero failures, TEST SUCCEEDED:
`/tmp/dwalk-20261211-mutual-feature-matches-mac.log` and
`/tmp/dwalk-20261211-mutual-feature-matches-ios.log`. Strict locale audit: 2248
keys, no missing German/unextracted literals; diff check passes. No Xcode job
remains running at this checkpoint. No installation or push. Native house replay,
physical interaction, general noisy topology and automatic joint matching remain
unfinished; this is a proposal-evidence correction, not completion of the goal.


## 11 December — assisted joint placement and stored proof

Joint placement now offers mutually supported doorway/corner suggestions between
selected capture groups. Reviewing a suggestion only fills the point pairs;
confirming a connection, previewing the joint solution, applying to the draft,
and accepting the floor remain separate actions. Manual matching remains.
Connections can be removed individually; reversed/reordered duplicates reject.
Late work is invalidated when the source floor changes or the view closes.

Domain checks require distinct supported points and disjoint source groups.
Reapplying the same evidence is an exact no-op, including reversed directions and
reordered pairs, rather than a second rigid movement. Stored joint records now
validate their actual pose residuals, connected anchor graph and per-edge rigid
support during journal loading/transfer; forged poses and residuals reject.
No stored fields or source scan geometry were added or rewritten.

Focused Mac checks: 35 passed, zero failures, in
/tmp/dwalk-20261211-joint-proof-mac.log. Full Mac regression: 924 tests,
2 skipped, zero failures, TEST SUCCEEDED in
/tmp/dwalk-20261211-joint-full-mac.log. An earlier synthetic alignment assertion
used 1e-8 despite Float32 input and failed at 4.254e-8; its geometric tolerance is
now explicitly 1e-6. Repeat-apply equality remains exact. Initial failure retained
in /tmp/dwalk-20261211-joint-connections-mac.log.

Native UI and actual capture replay remain unverified. In particular the manual
feature picker still lacks zoom/pan, so close corners can have overlapping touch
targets. This is a concrete remaining interaction gap. No installation or push;
the user requested installation only after the goal. The full goal is unfinished.


Full iOS simulator regression also passed: 945 tests, 2 skipped, zero failures,
TEST SUCCEEDED, exit 0 in /tmp/dwalk-20261211-joint-full-ios.log. Localization:
2263 keys, no missing German or unextracted literals; git diff --check passed.
Both Xcode processes are terminal. These results validate the joint placement and
stored-proof changes above, not physical accuracy or native gesture acceptance.


## 11 December — close-corner selection and deterministic repairs

FeatureSelectionPlan now has bounded 1–64x display zoom, pinch about its start
anchor, explicit Zoom in/out and Fit, and pan when enlarged. At fit, a one-finger
vertical drag remains available to the containing scroll view. Screen markers
stay 12 pt; hit selection uses the nearest point within 22 pt, withholding a tie
within 2 pt until enlarged. Tapping a chosen point removes it rather than adding
a duplicate. Accessibility offers individual point actions. House changes reset
the viewport; cancelled transient gestures reset through GestureState. Matching
coordinates, transforms, clear dimensions, sources and exports are unchanged.

Automatic discovery also no longer merges all corners within 3 cm: distinct
observed endpoints survive and compete in the mutually unique correspondence
check. Unjoined nearby endpoints are not arbitrarily snapped into one feature.
Only numerical copies within 1e-6 m coalesce. Synthetic controls cover corners
2 cm apart, reverse matching and input permutation, while unique matches still
work. The picker checks show separate selection after enlargement, anchor
preservation, bounded pan/zoom, empty distant picks and exact Fit restoration.

Mac: 26 focused picker/alignment/joint/assembly tests passed, zero failures,
/tmp/dwalk-20261211-close-corners-mac.log. iOS: same 26 passed,
/tmp/dwalk-20261211-close-corners-ios.log. iPhone target BUILD SUCCEEDED,
/tmp/dwalk-20261211-close-corners-iphone-build.log. That hardware build preceded
the endpoint-order refinement below. An initial Mac command named the iOS test
target incorrectly and exited 70 before compilation; corrected to
RoomScannerMacTests. Retained log: /tmp/dwalk-20261211-feature-viewport-mac.log.

PlanAdjustmentEngine now selects among compatible observed intersections in
coordinate order, not source wall enumeration order; conflicting hypotheses stay
withheld. Sub-1e-8 m floating-point noise does not become a new repair. New tests
cover permutation, exact second-pass identity, a genuine short return/conflicting
intersection, retained objects and unchanged source observations. Mac: 9 focused
adjustment/host/boundary tests passed, zero failures,
/tmp/dwalk-20261211-stable-adjustment-mac.log.

Native zoom/pan/scroll interaction still needs device acceptance. Original native
house/attic packages are still needed for actual failure replay; a folder path
was requested asynchronously. General noisy topology/dormer reconstruction,
field accuracy, device recovery/transfer and the gated live phases remain open.
No device installation or push. Do not mark the full goal complete.


Final combined iOS verification: 35 tests, zero failures, TEST SUCCEEDED, exit 0,
/tmp/dwalk-20261211-picker-adjustment-ios.log. This includes the final endpoint
refinement along with picker, matching, joint placement, assembly, boundary and
opening-host checks. Mac equivalents passed as the 26 + 9 focused runs above.
Localization: 2266 keys, no missing German or unextracted literals; diff check
passed. All Xcode jobs are terminal; nothing was installed on the iPhone or pushed.
The earlier full suites (924 Mac / 945 iOS) preceded this latest delta and are
not represented as reruns of it. Native gesture/real capture gates remain open.


## 11 December — first production GeometryKit extraction and build 3193

Packages/GeometryKit is a local dependency-free SwiftPM library (tools 5.9),
containing the existing point/size/segment/bounds/polygon/union/rigid-transform
implementation. The app uses those types through aliases and an operator module
re-export; no duplicate model math is maintained. Apple simd matrix helpers stay
in the app adapter. Both app targets link the local product through project.yml.
Algorithm-source comparison after removing visibility/explicit-public-initializer
changes matched the original geometry implementation exactly. Codable field names,
metres, radians and (x,-z) projection are unchanged; no schema bump or raw rewrite.

22 standalone public-API tests passed, including historic point/segment/size/
bounds/pose JSON shapes, length preservation, L-shaped triangulation and the
seeded independent integer-cell polygon-union oracle. Log:
/tmp/dwalk-20261211-geometrykit-final-swift-test.log. Linux and older Swift compiler
execution remain unverified. README documents the public local consumer product;
SmartBAU Arch itself was not modified. Full other engine/command extraction remains.

Full Mac test suite: 932 tests, two skipped, zero failures, TEST SUCCEEDED, exit 0,
/tmp/dwalk-20261211-geometrykit-full-mac-fixed.log. Initial alias-only app compilation
could not discover package operators; fixed with the compatibility module
re-export. Initial isolated fixture reference and sandbox module-cache failures
were resolved; failed logs retained rather than reported as passes. Full iOS
simulator regression is running in /tmp/dwalk-20261211-geometrykit-full-ios.log.

Signed hardware build 3193 passed, /tmp/dwalk-20261211-geometrykit-iphone-signed.log.
The user's explicit installation request superseded the previous hold. First
installation attempt lost its connection; fresh app inventory proved it had not
landed. Retry succeeded, /tmp/dwalk-20261211-geometrykit-install-retry.log, and
/tmp/dwalk-20261211-iphone-apps-confirmed.json confirms t1 build 3193 with separate
v1/localtest still present at 1. Automatic launch was refused because the phone
was locked. Native startup/scan/gesture/accuracy acceptance is not established.
A read-only Documents inventory could not complete, so source-package evidence
and a byte comparison are still unavailable. No uninstall, data reset or push.


## 11 December — iOS scene manifest, native paging and saved-house thickness

The full geometry-extraction iOS run failed: 953 tests, 3 skipped, 7 failures,
/tmp/dwalk-20261211-geometrykit-full-ios.log. All seven failures were missing
UIWindowScene in hosted layout tests. Inspection found no UIApplicationSceneManifest
in the generated app. XcodeGen regeneration had not retained scene support from
the previous generated project. project.yml now explicitly declares the scene
manifest with single-scene support and runtime SwiftUI configuration. A built-app
manifest assertion prevents its silent omission. No failing layout assertion was
weakened/skipped. The 76 scene/lifecycle/preferences checks passed in
/tmp/dwalk-20261211-scene-manifest-ios.log. Official reference inspected:
https://developer.apple.com/documentation/uikit/specifying-the-scenes-your-app-supports

User then reported thickness still wrong and gallery swiping odd. Concrete fixes:
ProjectLayoutStore.applyHouseAdjustment now preserves accepted floor/root metadata,
including thickness, locks, findings and retained history, and rejects stale
revisions/original geometry. AdjustPlanView uses those locks in repairs instead
of rebuilding an empty floor record. HouseDetailView renders accepted architectural
thickness/classification overlays for plan, model, measurements, Studio seed and
exports, retaining the raw house as evidence. The unhosted-opening fallback now
uses the same default as the wall model rather than an unrelated 0.115 m constant.
None of this proves automatic one-sided thickness measurement or field accuracy.

The iOS gallery now has one native UIPageViewController paging owner and stable
nearby image controllers. Zoomed image panning disables interactive page changes
through the public dataSource property; offscreen zoom callbacks cannot override
current-page ownership. Filmstrip selection is serialized with ongoing transitions;
page cache is trimmed after settling. Mac retains its existing view path. An
initial test caught relying on a completion callback for nonanimated initialization;
that state is now settled synchronously. Closed pager callbacks are invalidated.

40 targeted iOS checks passed, /tmp/dwalk-20261211-photo-thickness-ios-fixed.log:
pager/cache identity/zoom ownership, image fitting, thickness retention, raw
house.json byte preservation, stale rejection, Undo, wall graph and lifecycle.
The preceding pager failure remains in /tmp/dwalk-20261211-photo-thickness-ios.log.
Full iOS rerun is in /tmp/dwalk-20261211-photo-thickness-full-ios.log; read terminal
result before claiming full regression. Locale 2266/no missing German; diff clean.

Signed hardware build 3194 succeeded and installed in place. Fresh app inventory
/tmp/dwalk-20261211-photo-thickness-apps.json confirms t1 at 3194 and v1/localtest
still at 1. Installation log: /tmp/dwalk-20261211-photo-thickness-install.log.
Automatic launch was refused because the phone was locked; no actual launch,
swipe feel, scan or physical measurement acceptance is claimed. No uninstall,
data reset or push. User authorization to install supersedes earlier hold notes.


The full final iOS rerun completed: 956 tests, 2 skipped, zero failures,
TEST SUCCEEDED, exit 0, /tmp/dwalk-20261211-photo-thickness-full-ios.log. The
remaining skips are existing unavailable CPU tessellation/private native evidence;
no missing-scene tests were skipped. Mac shared-thickness/geometry check is running
in /tmp/dwalk-20261211-photo-thickness-mac.log. Build 3194 remains installed,
physical launch refused by device lock. Full goal remains unfinished.


Final Mac shared-path set passed 52 tests, zero failures, TEST SUCCEEDED, exit 0,
/tmp/dwalk-20261211-photo-thickness-mac.log. All Xcode jobs are terminal. Scoped
local code commits f9fd570 and 87d1ff0 were made after verification; prior dirty
goal work remains unstaged/preserved. Tests exercised the full worktree, not a
clean-checkout release at those commits. No push. Build 3194 remains installed;
locked-device launch refusal and physical acceptance remain explicit gaps.


## 11 December follow-up — accepted exports and photo lifecycle

The public saved-house export route now freezes the accepted layout and required
measurement evidence once, preserving that snapshot across archive formats. The
library export factory retains accepted thickness; native original model bytes
are not overwritten. Accepted parametric USDZ uses the architectural writer,
while raw scan-mesh exports retain their original-source meaning. Output is staged
before coordinated replacement; failed generation preserves an existing good
export, and directory/symlink destinations or directory recovery copies are not
consumed as files.

A reproduced nested NSFileCoordinator deadlock during accepted typed-measurement
writes was diagnosed by stack sample, then fixed with one combined layout/evidence
access claim. The sample is /tmp/dwalk-20261211-evidence-test-sample.txt. Companion
reads inside that claim do not acquire a second coordinator. Gallery lifecycle
callbacks now reject stale/disposed zoom notifications and closed-page actions;
loading/error pages use the dark gallery appearance. Physical swipe feel remains
unverified.

Verification of this follow-up (complete dirty worktree, not a clean release):
- 31 focused Mac checks passed: /tmp/dwalk-20261211-accepted-export-final-mac.log.
- 36 focused iOS checks passed: /tmp/dwalk-20261211-export-lifecycle-ios.log.
- Full Mac: 940 tests, two skipped, zero failures, TEST SUCCEEDED:
  /tmp/dwalk-20261211-export-storage-full-mac.log.
- Public-route synthetic USDZ was regenerated by ExportServiceTests; OpenUSD
  independently read eight semantic elements / 160 triangles with accepted IDs,
  world bounds, metre units and Y-up. All 30 schema validators passed with strict
  warnings, zero errors/warnings. Fixture/report root:
  /tmp/dwalk-20261211-legacy-native-production. Expected geometry comes from the
  accepted pre-native mesh, so this is conversion consistency, not field accuracy.
- Full iOS: 964 tests, two skipped, zero failures, TEST SUCCEEDED, exit 0:
  /tmp/dwalk-20261211-export-storage-full-ios.log. Both Xcode jobs are terminal.
- Reader-tool regressions: six geometry tests and five OpenUSD schema tests
  passed. Gallery lifecycle checkpoint: local commit 1f83bc7; no push.

These follow-ups are not installed yet. Installed build remains 3194; no push,
reset or uninstall. Original native house/attic replay, physical measurements,
photo gestures and transfer gates remain open, along with the expanded backlog.


## Installation checkpoint — 11 December, build 3195

Signed iPhone build and in-place installation succeeded. App inventory confirms
io.github.itsmebablu.dwalkscan.t1 at 3195 and separate localtest/v1 still at 1.
No uninstall/reset/push. Launch was refused by the locked phone, not observed as
an app crash. Physical launch, gallery feel, scanning and thickness accuracy remain
unverified. Logs: /tmp/dwalk-20261211-export-storage-iphone-build.log,
/tmp/dwalk-20261211-export-storage-install.log,
/tmp/dwalk-20261211-export-storage-apps.json and
/tmp/dwalk-20261211-export-storage-launch.log.

Local follow-up commits: 1f83bc7 gallery lifecycle, 1636abc library accepted thickness.
The full tested worktree contains additional uncommitted approved goal changes;
3195 is not a clean-release claim for either SHA. Mac 940 / iOS 964 tests passed
(two skipped each), and synthetic public-route USDZ passed independent geometry
and 30 strict OpenUSD validators. The full goal remains unfinished.


## 11 December — cleanup package and numeric 2D thickness amendment

Production endpoint repair now uses the local PlanCleanup SwiftPM product with
only GeometryKit/Foundation dependencies. Six standalone tests passed, including
a seeded 64-case synthetic angled-junction corpus. Adjust Plan exposes 1/3/5 cm
maximum endpoint movement; this is policy tolerance, not measurement accuracy.
The short-return test reproduced both ends collapsing to one junction. Assigning
that junction only to the nearer end fixes the problem without deleting source
IDs, snapping angles, changing openings or touching locked walls. Broader cleanup,
line fitting, angle/collinear policies and typed command extraction remain open.

Latest user steering supersedes the earlier labelled thickness prototype: show
two face witness lines, a cross-wall dimension and numeric value only. Production
2D/PDF/SVG/DXF now share WallThicknessDimension from the resolved wall graph.
Length labels remain separate. Values describe the displayed accepted/assumed
width; no new automatic thickness measurement is inferred. Provenance stays in
the model/details. A synthetic PDF was rendered and inspected; early corner-label
overlap was corrected with a separate dimension lane and larger margins. Source
scan geometry is unchanged. Earlier prototype screenshots/tests are not final
acceptance evidence for this presentation.

Current logs: /tmp/dwalk-20261211-plan-cleanup-package-fixed.log (6 passed);
/tmp/dwalk-20261211-cleanup-thickness-final-mac.log (48 passed) and
/tmp/dwalk-20261211-cleanup-thickness-ios.log (61 passed) precede numeric-only
steering. The final numeric regression passed 48 iOS checks, zero failures, TEST SUCCEEDED:
/tmp/dwalk-20261211-thickness-numeric-final-ios.log. The Mac numeric presentation
checks exposed outdated text-count/scale/viewBox expectations after adding the
thickness lane; those exact expectations were updated and passed on iOS. Do not
call the earlier Mac spacing run green. Local cleanup commit: b774f4f.
Numeric PDF/SVG/DXF fixtures: /tmp/dwalk-20261211-thickness-numeric.
Build 3195 remains installed until the numeric-only 3196 installation is confirmed.
No push/reset. Physical thickness accuracy and full-goal acceptance remain open.


## Build 3196 — numeric thickness dimensions installed, 11 December

Latest user request: wall thickness as two face lines/cross-wall dimension with
only the numeric value, no Thickness/source text beside it. The earlier inline
label prototype is superseded. Shared WallThicknessDimension uses resolved wall
geometry and actual solid anchors outside opening cuts; length labels remain
separate. Two parallel witness lines and ticks show the displayed width. Source
provenance remains in model/details. No new automatic measurement or physical
accuracy is established by this display change. Dimension margins were increased
to avoid corner-label clipping; print scale selection includes that extra lane.

Final checks: 48 focused iOS tests passed, zero failures,
/tmp/dwalk-20261211-thickness-numeric-final-ios.log; final Mac 36 tests passed,
zero failures, /tmp/dwalk-20261211-thickness-numeric-verified-mac.log. The earlier
Mac text-count/scale/viewBox failures are retained and superseded by this verified
rerun, not skipped. PDF was rendered/visually inspected at
/tmp/dwalk-20261211-thickness-numeric/spaced-preview.png. Locale audit: 2271 keys,
no missing German/unextracted literals; git diff --check passed.

Signed build 3196 and in-place installation succeeded. Device app inventory
confirms t1 at 3196 and separate localtest/v1 still at 1. No reset/uninstall/push.
Logs: /tmp/dwalk-20261211-thickness-numeric-iphone-build.log,
/tmp/dwalk-20261211-thickness-numeric-install.log and
/tmp/dwalk-20261211-thickness-numeric-apps.json. User will check on the phone;
physical thickness and gesture acceptance remain open. Local cleanup checkpoint
b774f4f is committed; additional authorized goal/export/display work remains
uncommitted. The full assembly/expanded goal is still unfinished.


## 11 December — native evidence recovered and thickness evidence fixes

Read-only phone access now works. Copied 25 house packages / 342 files /
24,504,713 bytes and two Technik packages / 20 files / 17,106,667 bytes into
/tmp/dwalk-20261211-native-replay (0700). No private data entered the repo or was
uploaded. Phone house inventory before/after copying had zero file-size/time
differences. Local baseline-manifest.json and technik-baseline-manifest.json hold
SHA-256 hashes. Source copy commands did not modify the device. Source availability
blocker is resolved for these packages; actual field accuracy is not established.

HousePackageTests.testPrivateNativeHouseReplayPreservesCapturedEvidence uses
DWALK_NATIVE_HOUSE_REPLAY to run the real readers/migrations on disposable copies.
It checks captured/source/companion hashes, original snapshot preservation and
deterministic builder output. No fixture path -> explicit skip, never a native
acceptance pass. The first run exposed a test path-canonicalization error between
/var and /private/var; canonical component-relative paths fixed it without relaxing
the root-derived-file exception. Final real-corpus run passed all 25 packages:
/tmp/dwalk-20261211-native-house-replay-fixed-mac.log. Private report:
/tmp/dwalk-20261211-native-replay/replay-report.json.

Native replay confirms the December combined-area case still rebuilds to two
regions while the November reference scan rebuilds to four. Loading success is
not room-topology acceptance. Next: trace the connected observed divider network
(including doorway thresholds/T-junctions) rather than inventing walls from names
or increasing a gap threshold. Confirm the private Technik archive's actual mesh
contents before claiming attic reconstruction can be replayed.

SharedWallEstimator fixes, all regression-first: symmetric candidate bounds
restore unequal overlapping faces regardless of enumeration; no cross-storey
pairs; accepted overhead/column exclusions share architectural rendering policy;
visible wrong-side/crossing samples invalidate the estimate rather than retaining
the convenient half. Candidate bounds use the existing <2 m model range, not a
50 cm construction preset. Registered synthetic 60 cm cases are rotation tested.
No storage schema, dependency, preset measurement or locked value changed.
33 Mac and 33 iOS focused checks passed, zero failures:
/tmp/dwalk-20261211-thickness-evidence-final-mac.log and
/tmp/dwalk-20261211-thickness-evidence-final-ios.log. Actual failures remain logged
in thickness-evidence-before-mac.log and thickness-crossing-before-mac.log.
These estimates still require independent registration and explicit acceptance;
residuals are not physical accuracy. Latest estimator fixes are not installed.
Phone remains on 3196 for the user's review; no push/reset/reinstall.


Private project-side data is also copied read-only: 20 files / 27,393,824 bytes
under /tmp/dwalk-20261211-native-replay/Projects, including the actual index with
seven projects and 42 source references, saved PDFs and voice-note sidecars/audio.
projects-baseline-manifest.json records local hashes. These are private replay
inputs, never repository fixtures or uploads. The native replay test checkpoint
is local commit faa15db. Further Studio source availability is being inventoried.


## Build 3197 — reject assumed thickness dimensions

User physically reported every wall still showing 100 mm in 3196. Inspection of
the actual saved corpus explains it: 440 stored wall widths all equal 0.1 m with
no provenance; 417 original wall surface depths are zero; accepted journals have
zero thickness records. Private evidence: native-replay/thickness-source-audit.json.
These widths were drawing fallbacks, not measurements. Do not claim automatic
wall-thickness acquisition is fixed or change the default to another guessed size.

RoomMeasurements.supportedThickness now centralizes measurement eligibility.
WallThicknessDimension requires a matching explicitly supported source wall; raw
legacy values, nil/assumed/unknown sources do not produce numeric thickness labels.
Explicit entered/estimated values equal to 100 mm remain valid and are tested.
No raw scan geometry or persisted source value is rewritten by this display policy.
Automatic opposing-face/reveal evidence integration remains unfinished; single
visible wall faces cannot establish physical thickness.

59 focused Mac and 59 iOS checks passed, zero failures:
/tmp/dwalk-20261211-no-assumed-thickness-mac.log and
/tmp/dwalk-20261211-no-assumed-thickness-ios.log. Signed build/install succeeded;
phone inventory confirms t1 at 3197 and v1/localtest still at 1. Launch succeeded
without terminating an existing process. Logs: no-assumed-thickness-iphone-build.log,
no-assumed-thickness-install.log, no-assumed-thickness-apps.json and
no-assumed-thickness-launch.log under /tmp/dwalk-20261211-. No reset/push.
3197 contains the current estimator evidence fixes as well as the numeric filter;
prior statements that those fixes are uninstalled are superseded. User field
accuracy/interaction acceptance and the full goal remain open.

Private native source recovery also includes 15 Studio JSON designs / 491,074
bytes, inventory-checked and hashed in studio-baseline-manifest.json. The project
index has seven projects and 42 unique local references: 25 houses, two Technik,
14 House designs and one Technik design. All these source categories are copied
locally; complete native project/export replay is still to be implemented/verified.
Keep private snapshots outside git; the optional replay test checkpoint is faa15db.
