# Physical acceptance scripts — expanded goal

Updated 11 December 2026. **Physical acceptance not run for the current changes.**
The later explicit installation request was fulfilled with build 3194 in place;
automatic launch was refused by device lock. Do not push. For subsequent updates,
preserve both current/v1 apps and all data, and record exact commit/build, device,
OS, source IDs, actions, results and retained evidence. Existing
DEVICE_TEST_CHECKLIST.md and assembly/runChecks references remain additive.

## Capture and original-data safety

Scan an ordinary room, small WC, furnished room and continuous multi-room floor,
pressing Finish once. Confirm native coaching/furniture, save/reopen and independent
per-room identity. Record whether native spreading outlines actually recolour;
tint assignment alone is not a pass. Loop-completed green is UI state, not measured
accuracy. Partial Finish must retain unresolved evidence. Interrupt/tracking-loss/
low-storage cases must retain drafts/last-good packages and actionable errors.

## Assembly and picker

Use independent rooms with a common doorway plus a second corner. At fit, scroll
the enclosing screen. Pinch around an off-centre corner, pan while enlarged,
select two close jambs/corners individually and deselect one. Test Fit, cancelled
pinch, source change and VoiceOver. Confirm correspondence order, preview both
rooms, Apply draft, Accept/reopen and Undo. Verify clear dimensions/source bytes
unchanged. Repeat symmetric/ambiguous rooms, a source cycle and stale second-window
edits; ambiguity must not silently move a room or replace a lock.

## Structure and attic

Capture a beam beside a true small enclosed room, a pillar/shaft ambiguity, and
stairs connecting two levels. Compare suggested classes with actual evidence;
accept/edit/reject and manual fallback. Retain each landing, stair void and real
room independently. Run/rise/going/count need actual observed steps and field
comparison; a stair opening alone cannot pass.

Capture measured gable/shed/dormer and irregular window/door examples with known
reference lengths/heights/angles. Deliberately omit a roof-window edge or face;
keep that uncertainty visible even after loop completion. Review actual polygon
faces, edits/shared corners, slopes, ridge/knee/eaves, supported volume, section
views and configurable headroom areas. Missing surfaces cannot become measured.

## Measurements, commands and manual drawing

Compare wall length/thickness/reveals and opening dimensions with field references;
record repeats, spread and reference method separately from registration residual.
Exercise lock conflicts and explicit movement choices, Preview/Apply/Accept,
Undo/Redo/reopen and command history. Interrupt tap alignment; unbound/historical
evidence must not become a current saved-element measurement.

On non-LiDAR hardware, create an entire project from scratch, draw typed angled
walls/rooms/doors/windows, edit, save/reopen and export. Mix a manual room with a
scanned room. Capability messaging must offer the available workflow; camera
measurement cannot be claimed without separate feasibility/accuracy evidence.

## Media, transfer and delivery

Swipe portrait/landscape photos at fit and while zoomed; verify page/dismiss/pan
ownership, orientation, filmstrip and memory on a large library. While zoomed,
jump to another photo using the filmstrip, return, then reset zoom and verify page
swipes resume; offscreen/disposed-image zoom callbacks must not take ownership. Share a renamed
multi-floor project with all requested categories, reports and retained companions.
Reopen on iPhone/iPad/Mac via Files/AirDrop/iCloud, including duplicate names,
corruption, stale writes and interruption. Compare IDs/source checksums and media.

Open exported PDF at print size and inspect scale/title/north/legend/dimensions;
use independent DXF/IFC/USD/OBJ readers for IDs, geometry, units, elevations,
openings, areas and known measurements against the same accepted revision. A DWG
hook is not a readable DWG file. Verify iPad contextual tools/Mac shortcuts.

## Optional assistant

With a supported verified provider, test bounded wall/room/export queries and
consequential command proposals, diff, accept/reject, lock conflict and Undo.
Repeat with no model/provider/network: all normal app functions must still work.
No source package/code upload or silent cloud fallback is permitted.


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
