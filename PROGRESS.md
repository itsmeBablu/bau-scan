## 18 December — matching wall sites and reveal heights, build 3209

The first supported clear wall patch fixes a local site at mid-height along the wall using the camera aim, in 0.25 m steps bounded by a 0.60 m end clearance. Distance to the nearer wall end is shown for context. A median seed from five probes tolerates an isolated missing centre pixel. Both wall and opening views require motion across the observed surface. Door and window checks compare corresponding face heights before aggregating. Opposing tapers cannot cancel through separate overall medians. Multiple local opening estimates can flag disagreement even without a paired wall estimate. Derived readings remain temporary and local. No new storage, export changes, push or dependency.

Focused Mac 86 tests passed before the final baseline guard. Final full Mac 1038 and iOS Simulator 1062 tests, each with 9 skips and zero failures. Includes synthetic off-centre opposite views with missing centre depth, tapered openings and normal-only camera motion. Strict localization, style and whitespace checks passed. Logs /tmp/dwalk-1218-3209-full-RoomScannerMac.log, /tmp/dwalk-1218-3209-full-RoomScanner.log and /tmp/dwalk-1218-3209.log. No physical benchmark acceptance. Actual capture still depends on stable RoomPlan identity, unobstructed depth, independently measured references, and device testing through Finish and reopen.

Signed and verified t1 build 3209 installed in place over 3208. Both versions confirmed including separate localtest build 1. The 28 saved house IDs matched before and after installation. Media contents were not byte-compared. iOS denied launch while locked on all attempts. Launch confirmation pending.

## 18 December — direct wall-centre checks and signed build 3208

Confirmed 3207 launch after unlock. Updated t1 in place to signed 3208, verified both build numbers and identical 28 house package IDs. After an initial lock denial and connection retry, launched 3208 and matched the running process to its install path. No media byte verification, uninstall, sync or push.

Bounded 5×5 depth sampling at the centre of a stable tracked partition fits observed planes using ObservedPlaneFit. Requires two separated views per side, matching local coverage, stable separation and reference alignment. Checks intervening walls, openings and detected objects. Double tap the wall for the temporary centre reading. The latest unchanged scan can show the result in Measurements. Local disagreement can veto a paired estimate. Reveal review now requires two common elevations on both jambs and excludes detected furniture. No permanent raw depth, new schema or structural override.

Focused Mac 84 checks passed. Final standard suites passed on Mac (1035 tests including 9 skips) and iOS simulator (1059 including 9 skips). Strict localization and styles passed. Logs /tmp/dwalk-1218-3208-full-RoomScannerMac.log, /tmp/dwalk-1218-3208-full-RoomScanner.log and /tmp/dwalk-1218-3208.log. Real-world accuracy, tracking across both faces, device performance and fresh Finish/reopen remain unverified. No full goal acceptance.

## 18 December — automatic wall and reveal review, signed build 3207

Paired wall review now checks separation at both ends of the common overlap even when openings hide taper. A variation above 20 mm withholds the estimate. House Measurements checks paired faces against unchanged temporary opening estimates. Disagreement above 20 mm flags both walls and withholds their paired estimate. The thresholds are rejection rules, not field accuracy ratings.

Temporary reveal review uses measured face offsets to probe inward every 12.5 mm at the same 49-ray budget per elevation. Short wall strips near corners reproject at the provisional face depth. Evidence now requires repeated return depths per side, supported adjacent face at matching elevation, and bounded spread across independent camera positions. A better revisit can replace a poor view without double counting. Tracking loss during relocalization, initialization or unavailable tracking clears the temporary samples. The review displays repeat spread. No new data format, raw depth storage, dependency or push.

The first short-host test exposed parallax near a corner. Reprojection fixed it. 82 focused Mac tests passed including quantized synthetic door/window cases from 90 to 490 mm and 27 geometry-only snapshots (434 walls, 272 eligible faces, 290 pairs, zero displayable thickness estimates). The initial full Mac run incorrectly supplied these geometry-only folders to a separate complete-package replay requiring meta.json. That test failed for missing metadata. Standard Mac run 1033 tests, iOS simulator 1057 tests, each with 9 skips and zero failures. Full private package replay remains unverified. Localization and style audits passed. Logs /tmp/dwalk-1218-ar7b-RoomScannerMac.log, /tmp/dwalk-1218-3207-standard-RoomScannerMac.log, /tmp/dwalk-1218-3207-full-RoomScanner.log and /tmp/dwalk-1218-3207.log.

Field gates remain open. Capture both sides of a known partition, sweep both jambs obliquely at multiple elevations, check temporary values against independent finished-face measurements, then Finish and reopen the house. One-sided, glazed or occluded openings may stay unknown. No verified accuracy or whole-wall structural thickness from a local reveal.

Verified signature, identity and version. Installed 3207 over 3206 in place on the iPhone 14 Pro. Device inventory confirmed t1 build 3207 and localtest build 1. All 28 house IDs matched the pre-install inventory, without comparing media bytes. iOS denied launch while locked. Further attempts timed out or returned CoreDevice 4000 remote service unavailable. Launch and physical scanning still need confirmation.

## 18 December — Studio furniture, scan colours and temporary opening checks, build 3206

Signed t1 build 3206 installed over 3205 and launched on the paired iPhone 14 Pro. Running process matched the installation path. Separate localtest build 1 still present. All 28 house package IDs identical before and after launch. This compares identifiers only. No uninstall, sync or push.

Temporary depth checks use the existing AR session. Opening review needs multiple views of both wall faces and both jamb returns, rejects incomplete or conflicting evidence and binds estimates to unchanged opening geometry. Derived estimates for the latest scan are temporary, local to the opening and excluded from structural decisions and exports. No raw depth or additional photos saved. Synthetic 240 mm door/window checks do not establish field accuracy. Independent tape/laser comparison, fresh continuous capture, Finish/reopen, tracking and thermal tests remain open.

Studio uses robust overall wall/floor shades and per-object tints from the latest scan or supported existing calibrated photos. Save the Studio design to retain applied colours. New designs apply available colours automatically. Existing designs offer Use scan colours. Updated lighting, woven cushions, curved chair backs, tapered supports, office chair base, bedding and continuous wood grain are visual approximations. Technical envelopes remain separate. Compare colour fidelity, furniture fit and performance in real houses on device.

Full suites before the last furniture revision passed on Mac (1027 including 5 skips) and iOS Simulator (1051 including 9 skips). Logs /tmp/dwalk-1218-studio-full-RoomScanner{Mac,}.log. Initial furniture checks found a USDZ exception and an incorrect assumption about the neutral SceneKit multiply property. Revised cone geometry/material handling, removed duplicate mesh names and checked actual texture types. Final focused suites passed on Mac (68) and simulator (76), including USDZ reopen, OBJ, finish changes, bounds and reveal checks. Logs /tmp/dwalk-1218-furniture3-RoomScanner{Mac,}.log and /tmp/dwalk-1218-3206.log. Synthetic Mac render inspected. Physical accuracy and full master acceptance remain open.

## 18 December — signed build 3205 installed and launched, measurement evidence review

Same local checkout, no sync or push. Original t1 identity, team and paired iPhone verified. The installed 3201 was replaced in place by 3204, whose launch was denied by iOS. After the additional work below, signed 3205 installed and launched successfully. A subsequent process check matched its installation URL. Main 3205, separate localtest v1 build 1 and the same 27 local house package IDs confirmed after launch. This inventory comparison does not verify all media bytes. Neither historical December 1 house ID was present in the local Documents listing before installation. The later session is completed with nine room records. Recovery settings and layout journal for the earlier displayed package could not be established. No historical data restored over current data.

Reference review in docs/master/PHOTOGRAPHY_REFERENCE_REVIEW.md. Passive review now accumulates two depth-supported viewpoints per edge section, bounds per-edge work, rejects offscreen observations and clears stale evidence on geometry/room changes. No new capture lifecycle, renderer, dependency or storage. Direct field entry starts empty, resets on wall change and checks existing locks. Thickness sampling uses symmetric transverse lines and checks the entire common footprint for intervening occupied space. An initial boundary check rejected valid adjacent synthetic faces because of floating-point overlap. Preserving the previous 1 mm boundary exclusion restored the 240 mm fixture. A field editor compile issue was corrected before verification.

Private geometry-only replay in /tmp/dwalk-state-HZu65PSJ/native (restricted temporary directory, never commit or upload). All 27 neutral structures preserved, 434 walls with zero native depth, 272 eligible faces, 290 evaluated pairs. The 1.229 m gap was blocked by occupied area. The 0.857 m candidate still passes geometric pairing but is withheld by the existing 0.05–0.60 m display filter. Zero displayed automatic thickness estimates in this corpus. No claim of automatic thickness acceptance. This snapshot lacks full packages, media and journals.

Final focused Mac run 65 tests, zero skips/failures including both historical replays and the 27 current structures (/tmp/dwalk-1218-focus5-RoomScannerMac.log). Full Mac 1020 tests including seven skips, full iOS simulator 1044 including nine skips, zero failures (/tmp/dwalk-1218-full-RoomScannerMac.log and /tmp/dwalk-1218-full-RoomScanner.log). Skips cover optional private fixtures, SceneKit tessellation and opt-in export paths. Two optional Mac export tests separately passed (/tmp/dwalk-1218-ifc-checks.log). Synthetic ZIP integrity, semantic accepted JSON equality despite serialization differences, IFC metre declarations, unique STEP entity numbers and elevations 0/3.25 m checked. Five gable IFC files show BRep and NetVolume 40. No independent IFC reader acceptance. Strict localization, styles, 10 Node checks, six synthetic benchmark tests and whitespace checks passed. Signed build log /tmp/dwalk-1218-3205.log.

Physical gates remain open for continuous Finish-once capture, coaching, furniture, partitions after reopen, edge sampling performance and accuracy against independent readings. No new House depth persistence or external reader installed. Full assembly, architecture, CAD/BIM/MEP, reconstruction and master acceptance remain incomplete.

## 18 December — completed-session open-time recovery verified

Added integration coverage of recoverAvailable using actual ScanSessionStore latest records and HousePackage: active sessions cannot supply final-library recovery; completed sessions produce the supported partition report; disabling recovery remains byte-for-byte unchanged on subsequent opens; source structure bytes remain unchanged. Focused Mac regression passed (/tmp/dwalk-20261218-recovery-on-open.log). Initial test fixture compile failure (required raw Data) corrected before successful run. No additional production defect established by this test, and no phone-state cause inferred. Full goal/device acceptance remains open; no push/install.

## 18 December — later recovery survives real saved-library reopen

Extended the private later-capture regression through HousePackage.assemble without recovery (merged starting plan), RoomStore.saveHouse, retained recovery sidecar, RoomStore.house rebuild, and a new RoomStore instance/reopen. Bedroom14.84m² and Living room / Kitchen22.12m² remain separate; reopened House equals loaded House and packaged structure bytes equal original encoded input. Targeted Mac integration passed (/tmp/dwalk-20261218-recovery-library.log). Existing nonempty accepted ProjectLayout journals deliberately make stored House authoritative; do not bypass that protection to force new partitions into an accepted revision. Missing completed-session snapshots, recovery toggle state, accepted revisions and physical UI remain possible distinctions from the user's earlier screen; no cause claimed without its actual state. No install/push/schema change; full goal remains open.

## 18 December — later merged-bedroom native replay passes current recovery

Added opt-in DWALK_LATER_OBSERVATION_REPLAY regression for the retained second December1 capture and its eight partial checkpoints. Current production recovery plus HouseBuilder yields separate Bedroom14.84m² and Living room / Kitchen22.12m² (0.1m² regression tolerance against historical replay), saved-report application matches, and original structure bytes remain unchanged. Targeted Mac native replay passed with no skip/failure (/tmp/dwalk-20261218-later-recovery.log). This corrects the broad statement that later-scan recovery itself was unresolved: current retained-input replay succeeds; why the user-visible saved plan remained merged and fresh capture acceptance still require investigation/device evidence. No physical area accuracy inferred.

Prior recovery host change passed iOS seven executed tests plus one explicit unavailable-private-fixture skip (/tmp/dwalk-20261218-recovery-host-ios.log). No install/push/schema/dependency changes. Full goal remains incomplete.

## 18 December — recovered apertures require full observed host support

Recovery generation and saved-report application now require door orientation, both jambs and vertical span to fit the retained host wall within the existing 0.2m observation tolerance. The previous midpoint-only check could admit perpendicular, overhanging or vertically displaced doors as partition evidence. Recovered extended hosts replace their shorter source extent for this validation; original source data is preserved. No schema/default capture change.

Eight focused Mac recovery tests passed, zero skips/failures, including the retained December1 native fixture still recovering two walls/two doors/four rooms and malformed generation/reload rejection. Log /tmp/dwalk-20261218-recovery-host.log. iOS/device verification remains pending; this does not resolve the later native merged-bedroom capture or physical thickness. No push/install.

## 18 December — retained native observation replay verified

Added opt-in DWALK_OBSERVATION_REPLAY regression using the private December 1 structure and retained partial checkpoints. Current production recovery restores two observed walls and two doors and yields four rooms for that specific fixture; reapplication and reversed snapshot ordering agree, and original structure bytes remain unchanged. Focused Mac CaptureObservationRecoveryTests passed, including the native fixture (/tmp/dwalk-20261218-observation-replay.log). No private data embedded or uploaded. This confirms existing recovery for the earlier capture, not a fix for the later merged-bedroom scan or automatic thickness.

Prior capture work-budget checks completed successfully: 29 iOS and 10 Mac tests. Signed phone build3202 succeeded, but both installation attempts failed with CoreDevice remote connection errors; installation is unconfirmed and previous3201 is the last confirmed device checkpoint. No push. Full goal and physical acceptance remain open.

## 13 December — actual PDF page preview and prepared-export invalidation

Added bounded ProjectDrawingSet.previewPage from the actual vector PDF, returning selected page/count/index. UI preview now pages through floor plans, room keys and observed sections with the same section toggle/custom cuts and selected floors as export. Floor PNG exports remain plan-only. Preview request identity includes page/cuts/locale/unit/preset/name/revision refresh; previous image clears before async rendering, cancelled/stale responses cannot publish, and a reduced page count clamps safely.

Found prepared-export lifecycle defects while connecting preview: paper/scale/margin/unit/language changes did not invalidate ready ZIPs, in-flight stale requests could publish afterward, and disappearance cleanup deleted a scratch folder while retaining its ready URL. Invalidation now rotates request identity, clears file/size with cleanup, and defers deletion while a Save panel owns the URL. Existing fields only; no new persisted contract. This is code-level lifecycle correction; full Share/AirDrop cancellation/device acceptance is still open.

Mac34 drawing/export tests passed with2optional inspection skips (/tmp/dwalk-20261213-section-preview-mac.log). iOS34 passed with no skips/failures and both inspection fixtures enabled (/tmp/dwalk-20261213-section-preview-ios.log). Includes genuine PNG decoding842x595, actual3page/2custom/1disabled page counts, clamping, negative-index rejection and different plan/section raster bytes. Subsequent lifecycle-only edits passed5MacUI tests and final unsigned iOS simulator build (/tmp/dwalk-20261213-section-preview-lifecycle-mac.log, /tmp/dwalk-20261213-section-preview-final-build.log); no phone installation.7repository UI tests, strict2301-key localization/style/whitespace clean. New preview UI interaction remains physically unverified.

No dependency/schema change, push or install; phone3201 and mainc6bd527 remain preceding checkpoint. Full master goal, thickness acquisition, room separation, reader and physical gates remain incomplete.

## 13 December — export-only custom section cuts and on/off control

Project export sheet now offers observed PDF section sheets on/off and a per-floor custom two-point vertical cut. Editor reuses existing feature-selection viewport with opt-in drawing-position picking, two-point cap, dashed cut preview, zoom/pan, accessible diagonal initialization and typed metre coordinates. Default registration matching remains feature-only/12point behavior; drawing taps are explicitly not measurement evidence. Selection is @State/export-request data only, no persisted schema or geometry change. Restoring automatic cuts removes the custom override.

Immutable cut/options snapshot is forwarded to both named floor PDFs and combined drawing-set PDF. Writer rejects stale/unknown floor IDs and invalid cut arrays before touching destination. Custom cuts with no drawable intersection now report actionable EN/DE errors; section scale/paper errors also explain the actual cause. Legacy default call sites remain compatible; model/CSV/native scan geometry unchanged.

Mac46 drawing/export/feature tests passed with2optional inspection skips (/tmp/dwalk-20261213-section-controls-mac.log). Additional actual custom ZIP export/unpack/PDFKit checks passed for both floor and combined PDF, each2pages, and invalid settings retained existing export bytes (/tmp/dwalk-20261213-section-custom-zip-mac.log). Final iOS46tests passed, no skips/failures, with both single-gable and accepted-two-floor fixtures explicitly enabled (/tmp/dwalk-20261213-section-controls-ios.log). Includes custom2page/disabled1page/default3page results, diagonal/reversed intersection lengths, zoomed+panned inverse coordinates, and missed-cut error. Xcode startup/result delay observed on same live job; no restart. Strict localization2299keys/style/whitespace clean.

Phone interaction/visual acceptance of new controls remains open. Stair-void sections/facade elevations/complete professional drawings and full master goal remain incomplete. No storage/dependency changes, installation or push; phone3201 and mainc6bd527 remain preceding checkpoint. Reader/raw-depth approvals pending.

## 13 December — initial observed-envelope section sheets in accepted PDF drawing sets

ArchitecturalEnvelope.section now intersects a selected vertical plan cut with actual opening-cut face polygons, retains face IDs/inference status, joins only touching numerical intervals to remove triangulation seams, preserves aperture gaps and locates confirmed opening labels. No hidden thickness, glazing/reveal solids, missing caps or furniture are invented. Coplanar faces are omitted with an explicit review note. Source envelope/accepted measurements remain unchanged.

ProjectDrawingSet PDFs append automatic center A–A/B–B sheets where surface intersections exist, with cut-location key plans, accepted elevation applied once, width/height annotations, standard or requested1:n print scale, inferred-line dashes and physical-accuracy-unknown scope. A selected scale that clips a section rejects. Confirmed stair-void sections are withheld with a review page; stair geometry/interactive cut selection/facade elevations and full professional drawing acceptance remain unfinished. Floor PNG/preview keeps existing plan-only behavior; no persisted preset field/schema or live scanner change.

Mac drawing/export suites passed34 tests (two optional inspection skips), subsequent opening/scale/clipping regression checks passed; final iOS34 tests passed with one explicit accepted-two-floor inspection skipped, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261213-section-final-ios.log). Prior single-gable fixture explicitly enabled on iOS. Analytic gable cut has5boundary intervals and6..9m accepted heights; roof-window gap remains two source-face intervals. PDFKit checks3pages,key plan,opening label,1:25scale and842x595paper. Actual vector PDF raster inspected locally (/tmp/dwalk-20261213-section-visual-final/section.png); scale-specific artifact /tmp/dwalk-20261213-section-scale-visual. Tall-roof selected-scale rejection separately passed (/tmp/dwalk-20261213-section-clipping-mac.log). Strict localization2284 keys/style/whitespace clean.

This is generated drawing/analytic evidence, not physical accuracy or full sections/elevations acceptance. External IFC reader/raw House depth storage approvals remain pending. No new dependencies, storage schema, install or push; phone3201, published mainc6bd527. Full master goal active/incomplete.

## 13 December — accepted report volumes share IFC observed-space qualification

Moved pure closed-room envelope ownership/coverage qualification from IFC adapter into Floor.closedRoomEnvelopes in ProjectLayoutGeometry. No qualification gates or persisted geometry changed. IFC BReps/NetVolume and accepted-layout report detail lines now consume the same qualified room shells. Added explicit observed enclosed m³ values and a derived/physical-accuracy-unknown note to accepted PDF reports; height-based legacy CSV ranges remain labelled and unchanged. Unsupported/incomplete/inferred/shared-roof/stair cases receive no new claimed observed volume. EN/DE labels added (2277 localization keys, strict audit clean).

42 Mac and42 iOS report/IFC/layout-export tests passed, one explicit opt-in accepted-two-floor inspection skipped in each, zero failures (/tmp/dwalk-20261213-shared-volume-{mac,ios}.log). Prior single-gable fixture explicitly enabled. PDFKit reads two40m³ values from generated multi-shell report; German labels/decimal commas verified. Additional Mac actual accepted-layout reports ZIP export/unpack/PDFKit-read check passed (/tmp/dwalk-20261213-shared-volume-archive-mac.log), proving both values/provenance reach floor archive output. This proves generated report/quantity consistency, not independent IFC mesh volume or physical accuracy; external reader restoration approval remains pending. Style/whitespace clean. No schema/dependency change, install or push; phone3201 and remote mainc6bd527 remain preceding checkpoint. Full master goal incomplete.

## 13 December — flagged openings visible in saved review previews

Added default-empty highlightedOpeningIDs to PlanRenderer/Plan2DView and forwarded the flagged or historical saved element ID from review details/history. The overlay marks the actual opening span and both jambs, instead of relying only on its host wall highlight. Existing door/window symbols, dimensions, source positions and default unhighlighted exports remain unchanged. Continuous scanner code and persistence schemas untouched.

New pixel regression distinguishes two selected openings in a translated/rotated room, checks unknown IDs produce no orange overlay, and retains input geometry. All21 PlanRendererTests passed on Mac and iOS, zero failures, both terminal TEST SUCCEEDED (/tmp/dwalk-20261213-review-opening-{mac,ios}.log). Style and whitespace clean. Physical saved-review UI acceptance remains open; tests are renderer/source checks, not a phone interaction recording. Not installed or pushed; phone3201/published mainc6bd527 remain preceding checkpoint. Full master goal incomplete.

## 13 December — saved review routes to the flagged measurement quantity

Found actual saved-review navigation defect: opening-height flags launched generic opening-width entry; wall-height-surrogate flags launched wall-length entry. ElementCheckDetailView now supplies the intended opening height/width or clear-ceiling-height quantity. Ceiling entry remains empty and requires the existing explicit independent floor-to-ceiling confirmation; no knee-wall value is copied. Added central entry-target resolution requiring a unique identity of the correct element kind. Missing, duplicate or wrong-category IDs do not silently become another wall/opening. Generic 2D entry retains wall-length/opening-width defaults.

14 measurement-entry/evidence/dimension-override tests passed on Mac and iOS, zero failures, both terminal TEST SUCCEEDED (/tmp/dwalk-20261213-review-quantity-{mac,ios}.log). Strict localization2275 keys remains clean. Code/test delta4files +48/-4; no storage/scan/schema change. This delta is not installed or pushed; phone3201 and published mainc6bd527 remain the preceding checkpoint. Main publication was verified by ls-remote in prior turn. Full master goal and physical saved-review acceptance remain incomplete.

## 13 December — authorized main publication and iPhone3201 installation

User explicitly requested push to main and install in iPhone. Fetched origin/main43e84f7; it is an ancestor of local HEAD (0remote-only/19local commits), allowing normal fast-forward publication. Signed Debug build3201 succeeded and installed in-place on paired iPhone14Pro. Inventory confirms main3201 plus separate v1 build1. Launch attempt was denied because the phone is locked; launch is not verified. No uninstall/reset performed. Logs /tmp/dwalk-20261213-3201-{build,install,launch,apps}.log.

Publication scope is current app/test/export/tooling/docs and earlier goal commits. Unrelated four .agents skill edits and generated Scripts/__pycache__ are excluded and preserved locally. Pending proposals remain pending; this checkpoint is not full-goal completion or physical acceptance. Latest full baselines1002Mac/1026iOS tests with6skips each/zero failures, subsequent5MacUI metadata checks and signed phone build passed. Push outcome must be verified against remote main after committing; no force push authorized.

## 13 December — full regression and DXF drag declaration

Full accumulated source after joint solver/attic spaces/divider/depth/recovery updates passed1002 Mac tests and1026 iOS tests, each six explicit skips/zero failures, both Xcode processes terminal TEST SUCCEEDED (/tmp/dwalk-20261213-joint-full-{mac,ios}.log). Explicit closed-gable fixture ran/passed. Skips are native CPU SceneKit tessellation, opt-in private topology/native replay/native face/supplied exports, and accepted two-floor IFC fixture destination absent. Their separate scoped evidence is not replaced by these skips. No physical acceptance inferred.

Strict localization2275 keys: no missing German/unextracted strings; style zero;10 Node repository tests and3 compiler-warning tool tests passed. Compiler warning reports record zero unique Swift warnings,7 Mac/9 iOS build/runtime diagnostics, baseline-only with no configured warning budget. QoS/SceneKit diagnostics remain, so not warning-free.

One actual Mac DXF drag diagnostic identified missing com.autodesk.dxf declaration. Added UTImportedTypeDeclarations for the existing .dxf output in both platform Info plists and corresponding XcodeGen properties. No file-import UI/document handling or export bytes changed. Both plists lint clean; existing5 MacUITests passed and missing-declaration diagnostic absent in /tmp/dwalk-20261213-dxf-type-mac.log. Full suites above predate only this metadata addition; targeted Mac check verifies final plist behavior. No dependencies, storage schema, install or push. Phone3200; full goal incomplete.

## 13 December — simultaneous rigid loop adjustment for thirty rooms

Confirmed convergence defect with synthetic30-room loop:29 agreeing connections plus30mm closure mismatch failed with notConverged under old200-pass coordinate descent (/tmp/dwalk-20261213-joint-loop-before.log). JointRoomPlacement now jointly linearizes all nonanchor SE(2) poses, solves bounded diagonally scaled normal equations with partial pivoting, and uses objective-decreasing line search. At most87 unknowns/50 iterations; cancellation checked. Rotation increments are centered on observed group centroids to avoid poor conditioning from distant source origins. Anchor stays identity; no scale/shear/forced orthogonality or source wall/clear-dimension edits. Existing explicit Preview/Apply and locks remain.

New analytic loop regression distributes30mm closure mismatch to1mm residual per edge, exercises arbitrary rotations/source origins around50km, reversed constraint ordering and rigid distance preservation. These are synthetic mathematical residuals, not field registration accuracy. Added accepted prior-pose record round-trip/reapply test with a valid nonoptimal residual: stored placements are not reoptimized on read or reapplied a second time. No persisted record fields/method or validator semantics changed.

Final35 alignment/registration/thickness-placement checks passed on Mac and iOS, zero failures, both TEST SUCCEEDED (/tmp/dwalk-20261213-joint-centered-final-{mac,ios}.log). Earlier large-coordinate reversal assertion incorrectly compared points near zero,50km away from the observations; corrected to compare corresponding observed source points without relaxing1e-7 tolerance (initial failed log retained /tmp/dwalk-20261213-joint-centered-mac.log). Existing exact30-room chain, inconsistent/disconnected cycles and lock cases passed. Physical independent registration/ICP and full master goal remain incomplete. No schema/dependency change, install or push; phone3200. Storage/reader approvals still pending.

## 13 December — separate observed attic shells now export per-room IFC spaces

RevitEnvelopeMapper.closedSpaces now associates each separate closed observed shell with exactly one accepted room using complete floor-footprint coverage. A multiroom floor qualifies only with a one-to-one mapping for all rooms/shells and no overlapping floor area. Topological grouping does not snap/change exported vertices. Each room receives its own BRep and derived NetVolume; both resolved/alternate IFC4/IFC2x3 architecture paths use the same mapping. Existing single-room wrapper remains compatible. Incomplete/inferred/mismatched/duplicate ownership stays unqualified, as do stair voids and a shared roof lacking independently closed observed room shells. General multiroom roof clipping and stair-space reconstruction remain unfinished, not replaced by this increment.

New two-gable-room regression exercises each40m³ shell,6m floor elevation, four schema/mapper combinations, rejection cases and unchanged input. Mac envelope/IFC suites passed16 tests with one explicit opt-in fixture skipped (/tmp/dwalk-20261213-multiroom-shell-mac.log). Final iOS suites passed16 with no skips/failures, explicitly enabling prior single-gable qualification/rejection fixture (/tmp/dwalk-20261213-multiroom-shell-ios.log). Local synthetic artifacts /tmp/dwalk-20261213-multiroom-shell-artifacts contain four IFCs and accepted-layout.json. Independent external schema/geometry/volume acceptance remains pending reader restoration approval; generated quantities are not independent validation or physical accuracy. No storage schema/dependency change, install or push. Phone3200, full goal active/incomplete.

## 13 December — divider trial uses interior intervals, not whole-wall midpoints

Confirmed an exact-topology defect with failing synthetic regression: original wall segments extending beyond a region were dropped when their midpoint fell outside, even though their interior intervals completed a supported three-cell divider. Regression returned one cell instead of three (/tmp/dwalk-20261213-divider-interval-before.log). Trial selection now splits candidate parameter intervals at observed contour intersections and retains walls with a nonzero interior interval. Planar graph still clips support only; source segments remain whole, no endpoints move or unsupported gap closes. Production useConnectedDividers remains false.

All20 ContinuousRoomTests passed on Mac and iOS, zero failures (/tmp/dwalk-20261213-divider-interval-after-{mac,ios}.log). Private visual/source-byte replay passed all25 saved packages (/tmp/dwalk-20261213-divider-interval-native.log); outputs remain private in /tmp/dwalk-20261211-native-replay/native-divider-interval-review. Compared with prior native-ifc-span-final metadata: no trial or repaired-trial room counts changed; reported 1B6B bedroom still2regions. Therefore this fixes a demonstrated general graph interval case, not the reported native bedroom gap. Unsupported boundary repair/manual review remains required; no production enablement, install, push or accuracy claim. Phone3200; full goal incomplete. Raw-depth companion and external-reader restore approvals remain pending.

## 13 December — concrete House raw-depth companion proposal

Inspected HouseSurveyPhotoCapture, TechnicalRoomKeyframeCollector, TechnicalCaptureKeyframe and ScanSessionStore: House retains calibrated deliberate photos but lacks raw depth/confidence retention needed for P0 refinement. Wrote docs/assembly/HOUSE_RAW_DEPTH_STORAGE_PROPOSAL.md with reuse of existing optical model/session, bounded optional per-frame companion, integrity validation, draft/crash recovery, transfer, legacy/rollback behavior and physical-device enablement gate. Requested explicit storage-contract approval as required by master Authority/change policy; pending, no persistence or live collection implemented. No new dependencies/upload/install/push. Updated top continuation checkpoint to actual installed3200, preserving historical records. Full master goal active; acquisition, automatic thickness, native room separation and physical references remain unfinished.

## 13 December — every registered depth frame must support the proposed plane

Confirmed defect with a failing regression: seven agreeing depth frames allowed the robust aggregate fit to discard a complete eighth conflicting frame (/tmp/dwalk-20261213-depth-frame-before.log, one expected regression failure). RegisteredDepthPlaneRefinement now retains sampled point ranges per frame and applies the same 30mm numerical residual / 80% support gate to each contributing frame after the aggregate fit. Relative weights cannot hide an entire conflicting observation. No captured bytes, accepted revisions, persistence schema or native live capture changed. This is proposal qualification, not physical accuracy or automatic thickness acquisition.

All12 ObservedPlaneFitTests passed on Mac and iOS, zero failures, both TEST SUCCEEDED (/tmp/dwalk-20261213-depth-frame-after-{mac,ios}.log). Includes camera/reference transform, masks, confidence, existing weighted near-plane observations and source preservation. Whitespace clean. Delta2 source/test files +21/-1. Not installed or pushed; phone remains3200. Full master goal active/incomplete.

## 13 December — build 3200 installed and launched

Latest recovery/persistence iOS run passed 21 tests, zero failures (/tmp/dwalk-20261213-recovery-aperture-ios.log). Signed iPhone build 3200 succeeded, installed in-place and launched on paired iPhone 14 Pro. Inventory confirms main3200 and separate v1 build1. Logs /tmp/dwalk-20261213-3200-{build,install,launch,apps}.log. No reset/uninstall/push. Daily scoped changes and counts documented in docs/assembly/UPDATE_REPORT_2026-12-13.md, distinguishing accumulated dirty scope from today-only commit. Physical thickness and full master goal remain incomplete.

## 13 December — loaded recovery cannot duplicate final aperture

CaptureObservationRecovery.applying now repeats generator's aperture duplicate gate: recovered door ID must not exist in final surfaces and no final opening may geometrically match its aperture. Prevents a loaded/stale sidecar duplicating a finalized door under another ID. Added test with retained final aperture/new ID, requiring rejection, unchanged original and generator withholding the same report. Six domain recovery tests plus all25 private production package replays passed on Mac (/tmp/dwalk-20261213-recovery-aperture-mac.log), zero failures. Existing valid/reversible recovery flow retained; no schema/raw capture rewrite. iOS delta validation pending. No install/push or dependency changes, phone3199; full goal incomplete.

## 13 December — recovery-load native compatibility and iOS verification

Production-reader private replay passed all25 saved packages on disposable copies after restoring generator-equivalent minimum wall-support gates in CaptureObservationRecovery.applying. Original raw/source evidence unchanged; log /tmp/dwalk-20261213-recovery-native-replay.log. iOS CaptureObservationRecoveryTests and ScanSessionIntegrationTests passed, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261213-recovery-support-ios.log). Includes valid/reversible report, malformed short-wall rejection and capture/persistence integration; does not establish live RoomPlan quality or bedroom boundary correctness. Both jobs terminal. No install/push or schema/dependency change; phone3199 and full goal incomplete.

## 13 December — recovery sidecar wall support revalidation

Capture audit confirms live finalization uses final RoomBuilder/StructureBuilder output; package assembly optionally applies retained CaptureObservationRecovery report to derived planning, preserving raw structure. Found loaded report application omitted generator's minimum1m wall length and0.8m missing-support gates. Added those same checks before applying recovered walls, so malformed/stale reports cannot introduce short/redundant partitions that generation would withhold. No threshold increased or raw geometry overwritten. Extended existing valid/reversible recovery test with a short-wall sidecar negative. Mac CaptureObservationRecoveryTests passed (/tmp/dwalk-20261213-recovery-support-mac.log). Native package replay and iOS follow-up remain pending; does not establish bedroom separation fix. No install/push or schema change, phone3199; full goal incomplete.

## 13 December — iOS OBJ cache saturation verified

Extended existing5000-distinct-coordinate saturation fixture with OBJ v/vn checks before/after4096-key capacity, matching selected records against separately uncached-validated PLY values and literal normalized normals. All5 iOS MeshWritersTests passed, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261213-obj-cache-ios.log). Includes full OBJ per-record formatter equivalence, face/group/index assertions and PLY equivalence/saturation. No OBJ timing improvement claimed; cache-memory ceiling remains4096 entries per export. No new dependencies/install/push. Current OBJ delta uncommitted; full goal incomplete, phone3199 and reader restoration approval pending.

## 13 December — bounded OBJ formatting reuse

MeshWriters.obj now uses an export-local4096-entry exact float-bit-pattern text cache matching the verified PLY strategy. Precision, signed-zero normalization, face indices and groups remain unchanged. Extended existing OBJ test to compare every v/vn line to uncached POSIX formatter; existing index/group/locale assertions remain. All5 Mac MeshWritersTests passed (/tmp/dwalk-20261213-obj-cache-mac.log). No OBJ timing improvement claimed without a measured baseline; PLY results do not prove OBJ performance. OBJ saturation/large-value/iOS checks pending. This change is uncommitted after scoped PLY6f0e81f. No install/push or dependency changes; full goal incomplete, phone3199.

## 13 December — multi-pitch shared-frame iOS verification

Corrected multi-pitch/seven-sided-gable/polygon-window fixture passes on iOS, one test zero failures, TEST SUCCEEDED (/tmp/dwalk-20261213-multipitch-space-ios.log). Includes closed45m³ domain envelope, matching room footprint qualification, literal45m³ IFC4/IFC2x3 volume quantity and roof-window scene triangulation assertions. Quiet simulator launch was observed live; original Xcode run completed exit0 without restart. No independent reader acceptance claimed: restoration approval still pending. No new app source change/install/push in this check. Phone3199; full goal, physical accuracy and multiroom/stair envelopes remain incomplete.

## 13 December — multi-pitch closed-space fixture and frame correction

Extended existing four-slope/seven-sided-gable/pentagonal roof-window export test to require closed-space qualification and45m³ NetVolume in IFC4 and IFC2x3. Initial run FAILED three new assertions (/tmp/dwalk-20261213-multipitch-space-mac.log): fixture room used standalone longest-wall rotation while its envelope retained original coordinates. Qualification correctly refused mismatched geometry. Corrected only fixture setup to build room without longest-wall alignment, preserving original shared capture frame; no production tolerance relaxed. Existing polygon pane/scene/export assertions retained. Final test passes (/tmp/dwalk-20261213-multipitch-space-final-mac.log). Independent reader and iOS validation on corrected fixture remain pending; earlier historical multi-pitch artifact files do not establish this updated result. No install/push or app geometry change. Full goal incomplete, phone3199.

## 13 December — scoped local PLY checkpoint

Local commit6f0e81f records only MeshWriters.swift and MeshWritersTests.swift (+44/-1). Reviewed staged scope before commit; no other dirty goal/UI/skill files staged or changed. Covers4096-entry export-local exact float text cache plus byte-equivalence/saturation tests. Same synthetic iOS workload25.596→0.419s; broader irregular performance remains unproven. No push/install. Both committed files now clean; extensive earlier goal work remains dirty/preserved. Tests were run in accumulated worktree, not a clean release at this SHA. IFC-reader restore approval still pending. Full goal remains active/incomplete.

## 13 December — PLY cache saturation and iOS byte equivalence

Added5000-vertex distinct-coordinate test exceeding4096 cached float keys, including signed zeros and selected records before/after capacity. Requires original numeric text and repeated-export identity. Complete iOS MeshWritersTests suite passed5 tests, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261213-ply-saturation-ios.log), including every vertex/normal record comparison on2000triangle workload. Cache saturation test0.556s. This establishes selected irregular-value correctness, not a representative irregular100k-mesh speed benchmark. Earlier0.419s performance remains synthetic repeated-coordinate scope. No install/push or new dependency. Reader restore approval still pending; full goal incomplete, phone3199.

## 13 December — bounded PLY numeric cache removes export bottleneck

MeshWriters.ply now caches exact float-bit-pattern numeric text within each export, capped4096 entries; zero sign normalized as before. No rounded keys/global mutable cache/precision or geometry change. Cache miss uses original formatter. On same iPhone18Pro iOS27.2 simulator and100k triangle synthetic workload, average measured write time25.596s before (/tmp/dwalk-20261213-envelope-full-ios.log) vs0.419s after (/tmp/dwalk-20261213-ply-cache-ios.log); test total108.166s vs2.186s. Timing is synthetic/local, not representative device/commercial mesh guarantee. Cache capacity memory bounded; general irregular-value performance still to measure.

Added MeshWritersTests.testPLYVertexBytesMatchUncachedFormatting checking every position/normal record of2000triangle workload against original uncached formatter. Mac mesh-writer suite passed (/tmp/dwalk-20261213-ply-equivalence-mac.log). iOS performance check passed; new equivalence test iOS run and cache-overflow/irregular-values negatives still pending. Full suite baseline predates this cache. No install/push or dependency changes; phone3199 and full goal incomplete.

## 13 December — full accumulated iOS regression completed

Full current-worktree iOS suite passed1019 tests, six explicit skips, zero failures (/tmp/dwalk-20261213-envelope-full-ios.log). TEST SUCCEEDED, Xcode process exited0. The explicitly enabled closed-gable fixture ran, including subdivided/reversed qualification and volume/surrogate guards. Six skips: SceneKit CPU tessellation unavailable; private topology/native replay/native face/export fixtures absent in this run; opt-in accepted two-floor IFC fixture destination absent. Their separate historical results are not replaced by these skips. Test execution151.060s; large100k-triangle PLY workload passed108.166s, not a hung run. Sources unchanged throughout.

This supersedes in-progress session3192 note below. Full Mac baseline predates current closed-envelope changes; current focused Mac results remain scoped. External reader restoration approval pending; no installation/dependency/push in this checkpoint. Physical thickness/room topology/coverage and full master goal remain incomplete. Phone3199.

## 13 December — full accumulated iOS regression in progress

Started full iOS suite with explicit closed-gable inspection environment so its acceptance/rejection fixture is exercised rather than skipped. Live session3192, log /tmp/dwalk-20261213-envelope-full-ios.log; latest observed test CorePerformanceTests.testLargeMeshPLYWrite. Resume/inspect this same run before edits or another Xcode job; do not restart merely because output is quiet. No full-suite pass claimed yet.

Ancillary strict localization2275 keys with no missing German/unextracted strings, style zero violations and whitespace clean. Six benchmark-tool tests passed via python3 Scripts/test_measurement_benchmark.py (/tmp/dwalk-20261213-benchmark-tools-corrected.log). Earlier python3 -m unittest invocation from root failed sibling-module import; invocation error not an algorithm failure, retained initial log. No source changes, install/push or reader restoration; external-tool approval still pending. Full goal incomplete.

## 13 December — subdivided observed floors qualify closed spaces

RevitEnvelopeMapper.closedSpaceShape now accepts multiple coplanar Y=0 observed floor faces when summed area, union area and summed intersection with the sole accepted room footprint all agree. Together with existing closed-envelope analysis, this supports scan mesh subdivision without permitting overlap, holes or mismatched room coverage. All prior single-room/no-stair/allowed-boundary/inference gates remain. Tests split analytic gable floor into two matching triangles (domain40m³ retained) and reverse every shell winding; both qualify. Mac envelope suite passed6 tests (/tmp/dwalk-20261213-subdivided-space-mac.log). This is qualification/domain validation; external-reader shape checks on subdivided/reversed cases and iOS follow-up remain pending, reader restoration approval pending. No install/push, phone3199; full goal incomplete.

## 13 December — iOS space provenance verification

Current envelope/IFC iOS suites passed15 tests, no skips/failures, TEST SUCCEEDED (/tmp/dwalk-20261213-space-scope-ios.log). Includes qualified NetVolume, absence on unsupported candidates, both mapper/schema artifact routes and surrogate-method metadata. Jobs terminal; style/whitespace checks clean. Requested explicit user approval to restore previously used IfcOpenShell0.9.0.post1 in isolated temporary validation environment, because external reader is incomplete and governing goal disallows unapproved dependency installation. Approval pending; no installation attempted. External elevated/schema/volume checks remain unproven, not blocked whole goal. No phone installation/push, phone3199; full goal incomplete.

## 13 December — explicit IFC space geometry provenance

Both IFC architecture paths now attach SurveySpaceGeometry properties to spaces: Method identifies qualified closed observed envelope derived volume versus floor footprint/maximum-wall-height surrogate; ClosedEnvelopeQualified distinguishes paths, AccuracyMm remains unknown and FieldVerified false. This does not substitute for multiroom envelope/stair reconstruction; unqualified solids remain visually surrogate and receive no NetVolume. Export-only properties, no persisted app schema change.

Fifteen Mac envelope/IFC tests passed (/tmp/dwalk-20261213-space-scope-mac.log), with explicit surrogate-text checks on unqualified candidates. Existing environment inventory found no complete alternative IfcOpenShell import source in repo worktrees/tmp; no reader installed. Independent validation and new provenance iOS follow-up remain pending. No install/push, phone3199; full goal incomplete.

## 13 December — iOS qualified volume and no-volume rejection checks

Extended explicitly enabled gable fixture to export incomplete/inferred/shifted/multiroom accepted candidates and assert no NetVolume token for them; matching qualified closed envelope must emit40m³. iOS envelope/IFC suite passed15 tests, no skips/failures, TEST SUCCEEDED (/tmp/dwalk-20261213-volume-guard-ios.log). Includes both architecture paths and elevated IFC4/IFC2x3 artifact generation. This closes iOS domain/generation verification for current qualified-volume delta, not external schema/geometry validation of new artifacts. Reader environment still incomplete. Source physical accuracy, general multiroom/stair envelopes and full goal remain unfinished. No install/push, phone3199.

## 13 December — qualified closed-envelope volume quantity

RevitIFCExporter now passes an ephemeral room-volume map only alongside a qualified closed-envelope space shape. Both resolved and alternate architecture mappers add IFCQUANTITYVOLUME NetVolume to the same BaseQuantities set as NetFloorArea when that map has an entry. Incomplete/multiroom/mismatched/stair cases receive no new claimed volume. Derived observed envelope volume is not independent sensor accuracy; no persistence schema change.

Fifteen Mac envelope/IFC tests passed (/tmp/dwalk-20261213-volume-quantity-mac.log). All five generated gable files (base, elevated IFC4/IFC2x3, alternate mapper variants) contain exactly one literal NetVolume40 quantity; this is lexical wire inspection, not external schema/geometry proof. Outputs /tmp/dwalk-20261213-gable-volume-quantity. Independent reader remains unavailable; iOS and explicit no-volume fallback regression pending. No install/push, phone3199; full goal incomplete.

## 13 December — qualified space shared by both IFC architecture mappers

RevitHouseMapper's non-resolved path now uses the same qualified per-room closed-envelope shape as the resolved mapper, otherwise retains its prior extrusion behavior. Extended analytic fixture to emit elevated IFC4/IFC2x3 variants with useResolvedArchitecture=false as well. Fifteen Mac envelope/IFC tests passed (/tmp/dwalk-20261213-both-space-mappers-mac.log). Output /tmp/dwalk-20261213-closed-gable-both-mappers. A separate STEP reference traversal confirms the sole IfcSpace representation reaches IFCFACETEDBREP in all5 generated files, rather than merely detecting an unused BRep token; report space-references.json. This simple reference inspection is not independent schema/geometry validation; reader remains unavailable and new alternate-mapper iOS checks pending. No install/push, phone3199; full goal incomplete.

## 13 December — iOS closed-envelope space qualification verified

Envelope/IFC iOS suites passed15 tests, one expected opt-in fixture skip, zero failures (/tmp/dwalk-20261213-closed-space-ios.log). Then explicitly enabled DWALK_CLOSED_GABLE_INSPECTION and ran closed-gable fixture: one test passed with no skip, TEST SUCCEEDED (/tmp/dwalk-20261213-closed-gable-explicit-ios.log). Exercises accepted closed shape, incomplete/inferred/mismatched/multiroom rejection and generation of elevated IFC4/IFC2x3 variants. Both jobs terminal. These domain/export-generation assertions are not independent-reader validation of elevated files. The temporary external reader remains incomplete; prior12Dec40m³ reader evidence remains scoped. No new dependency, install or push. Build3199 remains installed and does not include closed-space work. Full goal and multiroom/stair/multipitch/physical gates remain open.

## 13 December — closed-space qualification and elevated schema fixtures

Extended closed-gable opt-in fixture with IFC4/IFC2x3 exports at6m elevation plus direct qualification assertions: full matching closed envelope qualifies; missing face, inferred face, translated room footprint and multiple accepted rooms reject. All6 Mac envelope tests pass (/tmp/dwalk-20261213-closed-gable-mac.log). Outputs /tmp/dwalk-20261213-closed-gable.

Independent reader rerun unavailable: previously used /tmp/dwalk-ifc-reader now lacks pyvenv.cfg and importable IfcOpenShell (ModuleNotFoundError; remaining site-packages directory is incomplete/namespace-only). No dependency installed. Therefore elevated bounds and IFC2x3 geometry/schema are NOT verified by this run; prior12Dec40m³ IFC4 reader result remains historical scoped evidence. Restore an authorized independent reader before claiming those gates passed. iOS qualification tests also remain pending. No install/push; phone3199 and full goal incomplete.

## 12 December — qualified closed-envelope IFC space fixes40m³ gable

RevitEnvelopeMapper.closedSpaceShape now creates IFCFACETEDBREP from validated closed observed envelope faces only when one accepted room matches the single flat floor face in world footprint, floor Y=0, allowed boundary face kinds, no stair opening and domain volume available. Outward winding is normalized using signed shell volume. Original envelope remains untouched. RevitIFCExporter passes per-room ephemeral shape IDs through HouseMapper into resolved space mapping; qualified shape replaces maximum-height extrusion, with existing elevation placement applied once. Incomplete/multiroom/nonmatching/stair envelopes retain existing path; their true-volume support remains unfinished. Legacy unresolved architecture path not upgraded yet.

Mac RevitEnvelopeMapperTests passed (/tmp/dwalk-20261212-closed-space-mac.log). Independent existing IfcOpenShell schema/geometry/metre/one-storey gate passed /tmp/dwalk-20261212-closed-gable-fixed/closed-gable.ifc. Exactly one space measures39.99999999999999m³ versus analytic40m³, correcting prior60m³. Reports schema.json/volume.json in same temporary directory. Synthetic numerical correctness, not physical accuracy. Explicit qualification rejection/shifted-elevation/multipitch/IFC2x3 and iOS regressions pending. Not installed or pushed; phone3199. Full goal incomplete.

## 12 December — closed-gable IFC volume defect reproduced

Added opt-in RevitEnvelopeMapperTests.testClosedGableIFCSpaceInspectionFixture with full seven-face observed envelope: width4m, length5m, knee1m, ridge3m; domain analysis correctly reports40m³. Matching room floor20m² and upper height3m export through accepted project route. Fixture generation Mac check passes (/tmp/dwalk-20261212-closed-gable-mac.log), but independent IfcOpenShell space mesh volume is60m³, NOT40. Explicit acceptance false in /tmp/dwalk-20261212-closed-gable/independent-volume.json. Actual IFC and accepted-layout.json retained there. Test generation is not volume acceptance. This reproduces the maximum-height box defect with complete envelope evidence; prior historical single-face fixture could not prove it.

Next implement a qualified closed-envelope space representation for the appropriate room/floor without assigning a whole-floor envelope to multiple rooms, duplicating spaces or treating inferred/incomplete faces as a measured solid. Preserve separate original observations, accepted elevation and inclined openings. iOS/new-volume reader gate remains pending. Build3199 installed earlier does not fix this. No install/push/schema/dependency change; full goal incomplete.

## 12 December — build3199 installed

User requested installation and today's file/line report. Signed device build and in-place installation succeeded (/tmp/dwalk-20261212-3199-build.log, -3199-install.log). Inventory confirms t1 build3199 and v1/localtest build1 (-3199-apps.json). No uninstall/reset/push. Launch outcome retained -3199-launch.log; physical acceptance remains unverified. Includes current IFC host-owner/span fixes and disabled room graph trial. Today's10 local commits change33 unique files +3000/-35 against cebd720 parent; current dirty worktree also contains earlier accumulated changes and cannot be honestly labeled entirely today's work. Recent scoped8 implementation/tooling files +291/-14, seven associated test files +465/-1 against HEAD; these diffs can also include earlier goal work. Full goal remains incomplete.

## 12 December — attic IFC space path audit

Code inspection confirms RevitResolvedHouseMapper creates ordinary IfcSpace geometry by extruding room floor contours to ceilingHeight.upperBound (or stair-cut floor pieces); RevitEnvelopeMapper separately emits observed wall/slope/ceiling surfaces, with no closed-envelope space-volume override. Thus earlier native NetFloorArea agreement is not attic-space volume acceptance.

Inspected historical /tmp/dwalk-20261210-multipitch-final/combined-gable-building.ifc with independent reader: two ordinary room spaces ~30m³ each. Its companion accepted JSON has ONLY ONE envelope gable face for the attic, not a closed roof envelope; it cannot establish a volume discrepancy or prove attic volume. Audit /tmp/dwalk-20261212-attic-space-audit.json is explicitly historical, not latest rebuild. Next use complete closed gable analytic fixture (existing40m³ requirement) to test and implement envelope-aware space representation, leaving incomplete envelopes unknown rather than claiming maximum-wall-height extrusion is measured attic volume. No source geometry changed, install or push. Full goal incomplete.

## 12 December — native IFC area quantity versus independent mesh

Using existing IfcOpenShell, independently tessellated all42 IfcSpace solids across the25 current native IFCs. Summed absolute XY triangle area on each mesh's minimum-Z base and compared with exported BaseQuantities.NetFloorArea; all42 agree within1e-5m², zero missing quantities/mismatches. Source native export meshes are ordinary extruded captured/derived contours; this check does not claim roof-envelope/attic volume correctness. Detailed per-space IDs/areas/differences retained privately at /tmp/dwalk-20261211-native-replay/native-ifc-span-final/space-area-reader-report.json. No original data or app geometry changed. Internal file agreement is not sensor accuracy or correct semantic room separation. No install/push; full goal incomplete.

## 12 December — final host-span native IFC reader rerun

Independent existing IfcOpenShell environment revalidated all25 IFCs generated after the host overlap coverage guard. All passed schema validation, geometry generation and unprefixed SI metre gate. Report /tmp/dwalk-20261211-native-replay/native-ifc-span-final/reader-report.json includes each file SHA256. These are native saved-scan exports, not independent dimension references; incorrect semantic room regions and physical accuracy remain unaccepted. iOS graph/IFC/resolved checks passed27 tests, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261212-host-span-ios.log); jobs terminal. Style/whitespace checks pass, no install/push, phone3198. Explicit offset/thickness/partial-span negative regression remains pending.

## 12 December — opening span coverage for duplicate solid owners

HouseWallGraph now unions candidate physical-owner projected intervals and requires complete coverage of the original host/opening overlap before reassignment. A midpoint-only match cannot silently shorten a captured opening; uncovered overlap keeps its unresolved original host. Existing identity/thickness/axis gates remain.

First combined check failed the unrelated-owner regression because randomly generated room IDs changed canonical exporter ordering: its premise that the opening-bearing region was absorbed was not stable. Set explicit ordered room IDs in that synthetic negative fixture. No production rejection gate removed. Final16 graph tests plus all25 native export/source replay passed (/tmp/dwalk-20261212-host-span-final-mac.log). Earlier failed run retained /tmp/dwalk-20261212-host-span-mac.log. Span-specific negative regression, iOS follow-up and independent-reader recheck after this guard remain pending; earlier25 reader results predate it. No install/push; phone3198, full goal incomplete.

## 12 December — unrelated overlapping solid-owner rejection

Added synthetic HouseWallGraph regression with coincident room/wall geometry but different original source-wall identities. Only the absorbed second observation owns captured openings. Test requires those hosts to remain explicitly unresolved/empty and IFC export to reject, rather than borrowing an unrelated first observation's solid. All16 Mac graph tests passed (/tmp/dwalk-20261212-unrelated-owner-mac.log). Matching iOS graph suite passed16 tests, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261212-unrelated-owner-ios.log); both jobs terminal. Different-offset/thickness/span edge cases still need explicit coverage; do not broaden ownership tolerances. No installation/push. Earlier all25 native reader success remains scoped to its exact worktree.

## 12 December — absorbed host synthetic regression

Added HouseWallGraphTests.testAbsorbedDuplicateSourceWallRetainsOpeningOnPhysicalOwner. Two semantic regions retain the same source wall surfaces; only the second carries the observed openings. Test requires actual empty duplicate footprints, nonempty physical host IDs sharing each captured wall ID, successful IFC export and unchanged original house/openings. All15 Mac HouseWallGraphTests passed (/tmp/dwalk-20261212-absorbed-host-regression-mac.log). Combined iOS graph/IFC/resolved export checks passed, TEST SUCCEEDED (/tmp/dwalk-20261212-absorbed-host-ios.log); both jobs terminal. Explicit different-source/offset/thickness rejection regression remains to add; no broader acceptance claim. Phone remains3198; no install/push.

## 12 December — native IFC duplicate-solid host correction

HouseWallGraph opening ownership now maps an empty-footprint duplicate to retained solid owners only when they share original source-wall identity, equal thickness, effectively identical axis and mutually coincident finite-segment midpoints. No nearest unrelated wall mapping, source movement or guessed wall. Unsupported owners are retained individually so exporters still reject missing solids instead of silently omitting those host contributions. This fixes F834's three openings on an absorbed duplicate source surface. Generic shared graph means all consumers see the same ownership correction.

Final Mac HouseWallGraphTests plus all-25 private export/source-preservation replay passed (/tmp/dwalk-20261212-ifc-owner-final-mac.log). Independent existing IfcOpenShell validator then passed schema, geometry generation and metre-unit gate on ALL25 resulting native IFCs: private /tmp/dwalk-20261211-native-replay/native-ifc-owner-final/reader-report.json. No native assets committed/uploaded. This supersedes the earlier failing host-footprint replay, not other room-separation/accuracy failures. Focused synthetic absorbed-host negative/positive regression and iOS validation still required; no broad physical or Revit acceptance claim. Not installed, no push; phone3198.

## 12 December — failing native IFC host traced to footprint ownership

Read HouseWallGraph and WallJunctions ownership flow and added opt-in empty-footprint diagnostics before native IFC generation. Diagnostic replay still fails as expected (/tmp/dwalk-20261212-native-ifc-diagnostic.log). In F834... resolved wall10 (source FE13DE8E-28B8-4BC9-8745-1E3B4A6D0F33) has empty footprint after junction/occupied-footprint subtraction but remains host for three captured openings (70C862FC..., E7DA1F60..., 00227070...). Its resolved segment spans approximately (3.141,-3.673) to (-5.647,-0.616). Wall9 also has empty footprint but no hosted opening; other cases have empty unhosted pieces and export successfully. Thus host presence alone is insufficient: subtractive solid ownership and opening-host ownership diverge. No missing wall should be invented and no opening silently discarded. Next reproduce overlapping/absorbed observed host in a synthetic regression and resolve equivalent physical host ownership or expose an explicit supported unresolved rejection. Production fix is not yet implemented. Original scans untouched; no install/push.

## 12 December — native IFC replay exposes rejected host footprint

Extended opt-in private HousePackage topology diagnostic to export original baseline regions through RevitScanEvidence and RevitIFCExporter before rendering. The real replay FAILED (/tmp/dwalk-20261212-native-ifc-export-mac.log): F8347306-A0D2-44E6-81D0-8305D7B2C219 throws invalid("Opening host has no solid footprint") in RevitResolvedHouseMapper. Twenty-four preceding IFCs were generated privately in /tmp/dwalk-20261211-native-replay/native-ifc-review; no validation claim for those files yet, no 25-case pass. Original input is read only, no source modification or fallback format. New failing diagnostic must remain visible until fixed; do not cite older successful topology replays as coverage for this added export step. Next trace host mapped graph/footprint validity for F834, preserving opening evidence and rejecting invented geometry. No install/push; full goal incomplete.

## 12 December — accepted IFC world-space and per-floor validation

Independent IfcOpenShell world-coordinate meshes of both accepted-project synthetic spaces match bounds computed directly from archived local floor vertices, rigid rotation/translation and storey elevation. Maximum coordinate difference: room0 ~1.33e-15m, transformed room1 ~3.52e-10m (serialization/numerical agreement, not sensor accuracy). Upper space Z range3.25–5.75m; transform/elevation are applied once for this fixture. Report /tmp/dwalk-20261212-accepted-ifc/space-world-bounds.json.

Both individual floor IFC files separately pass independent schema/geometry/unprefixed-metre/exact-one-storey gates, with correct elevations0/3.25m. Report per-floor-readers.json in the same temporary fixture directory. This extends combined-file acceptance evidence only for the synthetic two-floor rectangular fixture; sloped/mixed native rooms, other export-format agreement, physical accuracy and real CAD interoperability remain open. No app/source geometry change, installation or push in this checkpoint.

## 12 December — accepted two-floor IFC handoff inspection

Added opt-in ProjectLayoutExporterTests.testAcceptedTwoFloorIFCHandoffRetainsRevisionAndElevations using explicit DWALK_ACCEPTED_IFC_INSPECTION destination. Synthetic revision7 contains two transformed rooms at elevations0/3.25m and an unresolved accuracy note. Actual writeCustom generates floor IFC/JSON plus combined root IFC and accepted snapshot, with input revision byte preservation. Mac test passed (/tmp/dwalk-20261212-accepted-ifc-mac.log). Output /tmp/dwalk-20261212-accepted-ifc/accepted-project.zip retained for reader inspection, no user library access.

Independent IfcOpenShell schema/geometry/metre gate passed combined IFC: two storeys, eight walls, two spaces, four void and four fill relations, zero issues (reader.json in that temporary directory). Independent inspection confirms elevations exactly0/3.25 and archived accepted-layout.json decoded equal to expected revision7 snapshot. This does not yet verify all transformed world bounds, every floor IFC, other format agreement, physical/native accuracy or Revit acceptance. Test intentionally skips absent explicit destination; iOS run pending. No install/push/schema/dependency change.

## 12 December — repeatable IFC unit gate

Scripts/validate_ifc.py now reports project length-unit declarations and void/fill relationship counts alongside existing independent schema/geometry checks. Optional --require-metres rejects absent/multiple/non-SI/prefixed project length units; generic validator use remains compatible without the flag. Unit filtering tolerates monetary units without UnitType. Current app-generated IFC passed --require-metres --storeys 1 --pipes 0 (/tmp/dwalk-20261212-ifc-unit-gate.json). A disposable independent-reader copy changed to millimetres failed the gate as expected; original source bytes remained exact. Python compilation and whitespace checks passed. No dependency added, private upload, app installation or push; physical accuracy and Revit acceptance not established.

## 12 December — current IFC independent-reader checkpoint

Used existing /tmp/dwalk-ifc-reader environment (no dependency installation) to open the current app-generated representative review.ifc from the formatter-fixed continuation export. Scripts/validate_ifc.py passed IFC4 schema and geometry generation with zero issues: one storey, 51 walls, three spaces. Report /tmp/dwalk-20261212-current-ifc-reader.json. Separate independent relation/unit inspection confirms unprefixed METRE, SQUARE_METRE, CUBIC_METRE and RADIAN, seven void relationships and five fill relationships with no invalid void endpoint types. Report /tmp/dwalk-20261212-current-ifc-relations.json binds source SHA256 473ecf6236141386888cfe0d7adb1844a3e0fb8f28bc8083fedb9856cc9d8698.

This is the synthetic house.structure fixture exported by the application, not private physical ground truth. Does not prove Revit/Archicad acceptance, field accuracy or entire-project accepted-revision consistency. All those gates and the full goal remain open. No source changes, installation, push or upload in this checkpoint.

## 12 December — iOS export formatter verification and literal STEP regression

Twenty focused iOS continuation/resolved/IFC/envelope/architectural export tests passed, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261212-export-number-ios.log), with no argument-type warnings. Added a literal STEP token regression for positive/negative zero, integer-valued reals, negative fractions and a 1e-9 coordinate; unlike existing self-comparisons this asserts exact expected wire tokens. The new test passed on Mac (/tmp/dwalk-20261212-step-real-mac.log). That added test has not yet run on iOS; production formatter changes are covered by the preceding iOS run. No additional dependencies, install or push. Independent external reader/physical acceptance and whole goal remain incomplete.

## 12 December — explicit floating zero in engineering export formatters

Traced full-suite %.9f/Swift.Int warnings to zero normalization ternaries passed through String(format:) variadic arguments in IFCWriter.number and ResolvedGeometryExporter. Changed the zero branch to Double.zero, retaining negative-zero normalization and decimal format. Representative continuation/resolved export checks passed three tests with no argument-type warnings (/tmp/dwalk-20261212-export-number-mac.log). The first command included a nonexistent RevitExporterTests selector; no IFC coverage is claimed from it. Separate actual RevitIFCExportTests, RevitEnvelopeMapperTests and RevitArchitecturalFeatureTests passed (/tmp/dwalk-20261212-export-number-ifc-mac.log), with no type-mismatch warnings. This fixes formatter typing; does not establish physical accuracy or broader external-reader conformance. iOS revalidation pending; no installation/push. Phone remains3198.

## 12 December — accumulated qualified-host full Mac regression

Full current-worktree Mac suite passed 990 tests, five explicit skips, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261212-qualified-host-full-mac.log). Includes production qualified opening-host fallback, opening lock protection and disabled graph/clipping/leaf trials. The five skips remain opt-in private/external fixtures and unsupported SceneKit CPU tessellation; separate private replay is scoped in prior entries. Strict localization 2275 keys, no missing German/unextracted strings; style audit zero violations and whitespace check clean. Full iOS baseline predates these follow-ups, with subsequent focused results recorded separately. Native measurement/room topology and field accuracy gates remain open. No installation or push in this verification checkpoint; phone remains build3198.

The full run emitted String(format:) type-mismatch warnings for a %.9f format receiving an Int. Tests passed, but identify the originating formatter before considering export numeric formatting fully reviewed; no evidence yet of a wrong generated file from these warnings.

## 12 December — partial-wall leaves no longer suppress bounded trial faces

Disabled connected-divider planar graph now peels non-boundary degree-one nodes recursively before face tracing. Only graph adjacency changes: original partial walls remain assigned in room evidence. Cycles are not peeled, contour nodes are protected, disconnected remaining cycles/islands still reject, and minimum area/simple contour/total area gates remain. Synthetic crossing/dangling branches retain the complete divider's two regions and the original branch wall; no gap is closed.

20 Mac ContinuousRoomTests passed (/tmp/dwalk-20261212-dangling-branch-mac.log). All-25 native replay passed source byte checks (/tmp/dwalk-20261212-dangling-native-mac.log). Compared with clipped trial, 38BE... changes two to three regions, 5560... one to two; reported Dec1 bedroom unchanged. Private images inspected under topology-leaf-review: 5560 gives one upper room and a combined kitchen/corridor; 38BE still labels a combined bathroom/corridor region. Increased counts are not accepted topology or physical ground truth. Production trial remains OFF, no install/push. iOS check passed 20 tests, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261212-dangling-ios.log). Both jobs terminal.

## 12 December — native unresolved-endpoint evidence changes next action

Read original Dec1 1B6... structure surfaces directly and measured projected endpoints to other finite observed wall segments, excluding each endpoint's own wall. Eight endpoints exceed the existing 5 cm repair limit: approximately 0.645, 0.254, 0.183, 0.051, 0.948, 0.134, 0.551 and 0.849 m. This is diagnostic geometry, not physical gap/accuracy evidence or permission to bridge. Door jambs themselves lie on their native host segments; distances to unrelated wall endpoints must not be used to replace those hosts. Original source SHA256 eb4d1bc321c198eb9e4f6f61db7b8d669834df407935c06064a31114ad181d1f was retained; private report /tmp/dwalk-20261211-native-replay/bedroom-unconnected-endpoints.json, mode0600, outside git.

Next graph action: retain valid bounded faces in the presence of dangling observed interior branches, while preserving all partial walls in source/derived room evidence and refusing islands/holes or invented closing edges. The current trial rejects every dangling interior node, which can suppress an otherwise valid boundary. Must validate on native rendered regions and source bytes before any production opt-in. Do not solve this by increasing the endpoint movement limit. Full goal and bedroom separation remain incomplete; no installation/push in this diagnostic checkpoint.

## 12 December — graph-only region clipping verified on Mac

Completed the previously interrupted graph-clipping check: 20 ContinuousRoomTests passed, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261212-region-clip-final-mac.log). Planar graph cuts now retain interior intervals between exact contour crossings instead of rejecting an otherwise supported chain whose original wall endpoints extend beyond this region. Original stored wall segments remain whole. Regression checks retain three bounded cells, total area and original wall values with extended source segments. Production connected-divider trial remains disabled.

All-25 native/repaired diagnostic replay passed source byte checks (/tmp/dwalk-20261212-region-clip-native-mac.log). Private output topology-clipped-review has no changed region metadata compared with qualified-host review; bedroom remains unresolved. Matching iOS check passed 20 tests, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261212-region-clip-final-ios.log); both jobs are terminal. Build 3198 already contains this change, but its prior installation did not establish these checks or physical acceptance. No new installation/push.

## 12 December — build 3198 installed on iPhone

User requested installation of latest updates. Signed device build succeeded (/tmp/dwalk-20261212-3198-iphone-build.log). Initial installation failed remote connection; fresh availability check and retry succeeded (/tmp/dwalk-20261212-3198-install-retry.log). App inventory independently confirms t1 build 3198 and separate v1/localtest still build 1 (/tmp/dwalk-20261212-3198-apps.json). In-place update only, no uninstall/reset/push. Launch refused because phone locked (/tmp/dwalk-20261212-3198-launch.log); startup and physical acceptance remain unverified. Includes current dirty worktree and disabled graph trial, including latest graph-only region clipping; interrupted Mac clipping test did not finish, so do not claim that follow-up passed. Device build compilation passed, prior scoped test results remain scoped. Bedroom separation and automatic thickness remain unfinished.

## 12 December — qualified fallback opening hosts

FloorPlanBuilder no longer assigns a missing-parent opening to the arbitrary nearest wall. It retains a unique explicit native parent, and uses fallback only when no parent was recorded and exactly one medium/high compatible wall supports the full opening span within 5 cm and three degrees. Missing explicit parents and competing, distant, perpendicular or short hosts stay unresolved. Opening observations and dimensions remain retained; no geometry projection or source rewrite occurs at acquisition conversion. These gates are association policy, not measurement accuracy.

37 focused Mac checks passed (/tmp/dwalk-20261212-native-host-support-mac.log). All-25 private topology/repaired-proposal replay passed original structure-byte checks (/tmp/dwalk-20261212-qualified-host-native-mac.log); region metadata unchanged from prior replay. Bedroom separation remains unresolved. Matching iOS check passed 37 tests, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261212-native-host-support-ios.log); both jobs are terminal. No install or push; full earlier suite predates this follow-up.

## 12 December — supported-repair replay and opening lock protection

Extended the opt-in private topology diagnostic to render a third, explicitly proposed-repair trial using existing PlanAdjustmentEngine at 5 cm, followed by the disabled connected-divider graph. All 25 original structure files remained byte-identical; each proposed wall endpoint movement was checked against the configured limit. No proposal was accepted or written to a scan. Replay passed (/tmp/dwalk-20261212-supported-repairs-native-mac.log), private output /tmp/dwalk-20261211-native-replay/topology-supported-repairs-review. Across the corpus 409 wall changes were proposed, but region counts did not improve: Dec1 remains two, F133 remains three with the known merged region. Do not increase the repair limit or enable the graph on that basis. Repair displacement is not accuracy.

Found and fixed a production lock gap: PlanAdjustmentEngine excluded locked walls from endpoint cleanup but did not pass those locks into OpeningHostRepair. The host repair now leaves an opening unchanged if its original host, current host or otherwise qualifying candidate host is locked. Original evidence, opening width/height/sill and wall values remain protected; unlocked compatible repair behavior is retained. No persistence change. Eleven focused Mac checks passed (/tmp/dwalk-20261212-locked-opening-host-mac.log). Matching iOS check passed all 11 tests, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261212-locked-opening-host-ios.log). Both jobs are terminal; style audit and whitespace checks passed. Native interaction acceptance and actual bedroom separation remain open; no install or push.

## 12 December — observed planar junction graph trial

RoomRegionBuilder's existing disabled connected-divider trial now subdivides exact observed wall/contour intersections and traces bounded planar faces. Handles bent dividers with a supported mid-edge T branch without extending stored walls. Bounded input/graph/walk budgets, connectedness, non-dangling interior nodes, valid simple polygons, minimum areas and total-area preservation gate the result. Disconnected islands, ambiguous collinear overlaps and unsupported gaps remain unresolved. Doorway threshold endpoints can meet the interior of a captured wall segment, not only its stored endpoints; they still require the existing captured opening/host/confidence/height/sill support. No threshold becomes a wall solid.

20 focused Mac ContinuousRoomTests passed (/tmp/dwalk-20261212-jamb-interior-mac.log). Earlier planar graph checks also passed 20 Mac and 20 iOS tests (/tmp/dwalk-20261212-planar-junction-{final-mac,ios}.log). The first graph test run failed two new assertions: input reversal preserves wall array order, and a disconnected extra branch does not invalidate the original complete divider. Corrected those assertions to compare region identity/geometry and wall sets, and require two valid original rooms rather than an invented third. Source preservation and gap rejection assertions remain.

Two opt-in native visual replays each passed all 25 source-package byte checks. Latest /tmp/dwalk-20261212-jamb-interior-native-mac.log, private output /tmp/dwalk-20261211-native-replay/topology-jamb-interior-review. Region metadata is unchanged in all 25 cases versus the previous doorway trial. Dec1 1B6... still two regions; F133... still three with the incorrect merged region. This is not a native room-separation fix or physical accuracy evidence; production trial remains OFF. Final interior-jamb iOS check passed all 20 tests, zero failures, TEST SUCCEEDED (/tmp/dwalk-20261212-jamb-interior-ios.log). Both jobs are terminal. No installation, push, schema or dependency change. The earlier full-suite baseline predates this graph addition.

## 12 December — accumulated iOS verification completed

Full current-worktree iOS simulator suite finished with TEST SUCCEEDED: 1011 tests, five explicit skips, zero failures in 162.498 seconds of test execution. Log: /tmp/dwalk-20261212-measurement-full-ios.log. Xcode result: Test-RoomScanner-2026.12.12_11-19-38-+0100.xcresult in the current DerivedData Logs/Test directory. The Xcode process exited zero; no test/build job remains active from this run. This supersedes pending-iOS notes below for the accumulated changes tested here.

The five skips are unsupported SceneKit CPU tessellation and four opt-in private/native/export fixture checks. Private replay results remain separately scoped; neither skipped checks nor simulator success establishes physical measurement or capture acceptance. Mac baseline remains 987 tests, five skips, zero failures. No installation, push, dependency or source-geometry change in this verification checkpoint. Room topology, automatic thickness, raw House depth retention and physical accuracy remain unfinished; keep the goal active.

## 12 December — accumulated measurement full Mac verification

Full current-worktree RoomScannerMac suite passed: 987 tests, five explicit skips, zero failures (/tmp/dwalk-20261212-measurement-full-mac.log). Includes measurement corrections, export accepted-revision work, registered depth/plane/seam refinement, native topology trial defaults and opening-host diagnostics. Explicit skipped private/native/external fixture or unsupported tessellation tests are not acceptance. Consult exact test count below/log, not earlier baselines. This run does not replace private replay runs or physical scanning/measurement/UX gates.

Ancillary checks: strict localization 2275 keys with no missing German/unextracted strings; style audit zero violations; git diff --check clean; ten JS design/JSON checks passed; six benchmark-tool tests passed. Logs /tmp/dwalk-20261212-measurement-{localization,styles,node}.log. No new dependencies, phone install, push or release. Full iOS suite after all accumulated changes remains pending; individual earlier targeted iOS results remain scoped to their checkpoints. Main native room topology, automatic thickness, raw House depth retention and independent physical accuracy targets remain open.

## 12 December — unsupported opening-host review

Measured native jamb-to-wall endpoint distances in reported Dec1 capture: several exceed small endpoint-repair limits, with some door endpoints inside a longer host rather than at its endpoints. This is diagnostic geometry, not physical gap/accuracy evidence; cannot extend walls from those distances alone. Added ElementCheckEngine openingHost flag for absent/duplicate host, incompatible axis or opening endpoints outside configured host support. Saved-element review identifies the exact opening and matched wall IDs without changing geometry. Existing repair pipeline remains unchanged.

Mac ElementCheckEngineTests/OpeningHostRepairTests passed (/tmp/dwalk-20261212-opening-host-review-mac.log); strict localization 2275 keys, no missing German/unextracted strings. Tests distinguish aligned host from missing/offset/perpendicular/overshooting opening and retain originals. iOS revalidation pending. No new persisted field, install, push or automatic missing-wall repair. Bedroom/corridor graph reconstruction and physical accuracy remain unfinished.

## 12 December — captured doorway thresholds in opt-in boundary graph

Connected-divider trial now accepts captured door/floor-level opening threshold edges only with medium/high confidence, unique compatible observed host, collinear host axis, floor-level sill, adequate opening height and supported jamb endpoints. Already-spanned openings add no overlapping graph edge. Windows, raised openings, missing hosts and remaining jamb gaps do not close boundaries. Thresholds never enter stored wall arrays/solids; original openings remain unchanged.

Mac ContinuousRoomTests: 19 passed (/tmp/dwalk-20261212-doorway-divider-mac.log). Includes an S divider with a captured door gap, preserved area/wall/opening values and invalid-host/window/raised/gapped negatives. Private all-25 native visual replay passed source byte checks (/tmp/dwalk-20261212-doorway-divider-native-mac.log); output /tmp/dwalk-20261211-native-replay/topology-doorway-review. Reported Dec1 case still 2→2; F133 remains 2→3. Exact current captured host/jamb/junction support is insufficient for the reported split. No thresholds or wall endpoints were extrapolated to force the count. Trial remains OFF, no production opt-in. iOS trial validation pending. No install or push; real connected native topology remains unfinished.

## 12 December — native topology visual review changes next action

Added opt-in HousePackageTests.testPrivateConnectedDividerVisualReviewRetainsSourceBytes. It reads original structure.json, uses unaligned source-frame FloorPlanBuilder and compares production vs explicit connected-divider regions; renders private PNGs and polygon/wall/area metadata to an explicit private destination, checking original structure bytes remain unchanged. No assets enter git. Actual 25-capture review passed (/tmp/dwalk-20261212-native-topology-visual-mac.log). Private images/data under /tmp/dwalk-20261211-native-replay/topology-review, mode0700.

Inspected F133... trial and reported Dec1 1B6... baseline images. With unresolved interior junction rejection, F133 source-frame trial is two→three (earlier candidate was two→four), with an unresolved Bathroom-labelled 33.538 m² combined region. This is not accepted room topology. Dec1 stays two: Bedroom/Kitchen ~42.134 m² and Bathroom ~7.493 m². Its bedroom divider stops at a captured doorway gap; exact wall-only graph cannot close the region. Increasing count alone would be misleading. Next algorithm must incorporate validated captured opening/host threshold edges and supported junctions, while keeping wall solids/door geometry original; no extrapolated wall across a doorway. Native images are geometric diagnostics, not physical measurements. Trial remains off; no install/push.

## 12 December — bent-divider interior-junction rejection

The opt-in connected-divider trial previously considered endpoint adjacency only. Added an explicit check for other observed segments crossing/joining a candidate chain inside an edge, including collinear overlaps; these require graph subdivision and now remain unresolved rather than selecting one branch. Added synthetic crossing and mid-edge T-junction regressions alongside exact-chain/gap/permutation checks. Mac ContinuousRoomTests passed 18 checks (/tmp/dwalk-20261212-bent-junction-mac.log); trial remains OFF in production. Native changed-case geometric acceptance, iOS trial verification and the reported December bedroom separation remain open. No automatic source or accepted geometry rewrite, no install/push.

## 12 December — connected bent-divider algorithm trial

RoomRegionBuilder now has an explicit useConnectedDividers=false trial. With opt-in, exact observed connected wall chains joining contour points can cut a region along a bent polyline rather than extend every segment into an infinite line. Requires medium/high observed walls, exact endpoint agreement, unbranched internal nodes, boundary endpoints, valid contour/regions, preserved total area and existing area policy. Bounded 100 internal segments / 256 contour points. No endpoint repair/snapping, missing-wall inference, source scaling or metadata schema change. Original observed walls remain unchanged.

Initial 18 Mac ContinuousRoomTests passed for an S-shaped divider, source walls, permutation and a 20 mm disconnected junction. Native replay all 25 packages passed source preservation; enabling trial in the initial production candidate changed one saved capture from two to four regions. Private report /tmp/dwalk-20261211-native-replay/bent-divider-replay.json; log /tmp/dwalk-20261212-bent-divider-native-mac.log. Reported December bedroom capture did not change. Room-count increase is not validation, so trial now defaults OFF with no production opt-in; geometry review of changed native case remains required. Final opt-in Mac ContinuousRoomTests passed 18 tests, no failures (/tmp/dwalk-20261212-bent-divider-optin-mac.log). iOS trial verification remains pending. Initial test compile error comparing Set<Wall> fixed to identities plus full value preservation; no production conformance change.

Connected network branches, T intersections at segment interiors, imperfect native junctions, doorway thresholds and physical/native topology acceptance remain unfinished. No install or push. Next: review the changed native contour/chain and extend graph-level support rather than relax area/gap limits blindly.

## 12 December — default topology restored and verified

Final Mac ContinuousRoomTests plus private native replay passed: 18 tests, no failures. Restored-default report matches all 25 previous rebuilt room counts; zero topology count changes and zero replay failures, original source bytes preserved. Log /tmp/dwalk-20261212-small-room-default-restored-mac.log. The lower region-area cutoff is experimental only and not opted into by production. Small-WC/bent-corridor topology remains open. No install or push.

## 12 December — native small-region regression; global change withdrawn

The prior lower-area cutoff passed 17 synthetic continuous-room tests on Mac/iOS but native replay contradicted safe adoption: ten of 25 saved captures gained extra regions, including v1 from four to eight. Source bytes were preserved, but derived topology is not accepted. Earlier statement that a supported small-room fix was ready was too broad. Private trial report: /tmp/dwalk-20261211-native-replay/small-room-replay.json; log /tmp/dwalk-20261212-small-room-native-mac.log. No installation occurred.

Restored production minimumRegionArea default to 1 m². The 0.1 m² behavior remains an explicit internal experiment with validated parameter and synthetic test; no production caller opts in. Small-WC support remains unfinished until topology distinguishes true small compartments from slivers. Restored-default native replay and ContinuousRoomTests running (/tmp/dwalk-20261212-small-room-default-restored-mac.log); inspect terminal result before claiming default preservation. This is a geometry policy, not lawful minimum room size. Bent-divider network work remains open.

## 12 December — preserve supported small compartments

RoomRegionBuilder previously rejected any split creating a region below 1 m², including complete supported partitions. Lowered only the area degeneracy guard to 0.1 m²; observed spanning-wall, contour, triangulation, total-area and source-preservation checks remain. Added controlled 0.8 m² compartment regression with exact total area and unchanged original divider, deterministic repeat result and rejection after shortening the divider into a freestanding partial wall. This is not a minimum lawful room area or accuracy claim.

ContinuousRoomTests passed on Mac (/tmp/dwalk-20261212-small-room-mac.log). iOS and actual native bent-divider topology replay remain pending. The separate bent/corridor network defect is not solved by this size correction; no new room is inferred from labels. No installation or push.

## 12 December — registration diagnostics cross-platform checkpoint

Final iOS RegistrationQuality/SharedWallEstimator/JointRoomPlacement targeted run passed with no failures or skips (/tmp/dwalk-20261212-registration-duplicates-ios.log); Mac counterpart previously passed 29. Derived diagnostic unique-pair handling leaves historical RoomFeatureAlignment.Record validation/solver unchanged, preserving stored transforms and residual compatibility. Six measurement benchmark tooling tests rerun successfully; no physical benchmark supplied or passed. Measurement roadmap documents unique-pair qualification and continuing global-registration/ICP/field gates. No installation or push.

## 12 December — independent registration support diagnostics

RegistrationQuality now deduplicates exact source/target correspondence pairs before reporting count/RMS/spatial support. Repeated taps cannot dilute an inconsistent residual or inflate count; conflicting reuse of one source or target for different counterparts returns no qualifying report. Nonfinite checks, maximum residual and spatial baseline gates remain. No stored correspondence, transform, lock or accepted geometry is rewritten. Added regressions for 100 repeated good pairs, conflicting source/target associations and one unique pair repeated many times.

Targeted Mac RegistrationQuality/SharedWallEstimator/JointRoomPlacement suites passed (/tmp/dwalk-20261212-registration-duplicates-mac.log). This is derived diagnostic/evidence qualification; the alignment solver and historical record validation remain unchanged. iOS revalidation remains pending; no field accuracy or automatic drift-correction claim. No installation or push.

## 12 December — thickness gate cross-platform/native verification

Thickness-normal validation passed iOS targeted suite: 20 tests, one private-corpus skip, zero failures (/tmp/dwalk-20261212-thickness-normal-ios.log), including calibrated partial recovery. Preserved distinct nonparallel-face reason by checking parallelism before malformed-normal validation; both remain rejection paths. Broadened Mac diagnostics plus opt-in native face/source replay: 24 tests, no skips/failures (/tmp/dwalk-20261212-thickness-normal-native-mac.log). All 25 retained native houses replayed without modifying original evidence. Report remains private: /tmp/dwalk-20261211-native-replay/native-face-normal-review.json.

Two native diagnostic face pairs still qualify geometrically but do not establish a shared wall; no automatic thickness application or accuracy claim. This check validates malformed-normal rejection, supported rotation cases, diagnostic categories and source preservation, not hidden wall/core reconstruction. No install or push. Original defaults remain unknown/assumed, accepted field values remain protected.

## 12 December — thickness face-normal validation

SharedWallEstimator.evaluate now requires each inward vector to be unit length and perpendicular to its own observed edge. Opposite diagonal/scaled vectors could previously satisfy dot/side checks despite not representing face normals. This rejects invalid geometry rather than normalizing it into apparent evidence. Added regression retains a valid 24 cm pair and rejects zero/scaled/diagonal normals on either face; existing rotation tests stay green.

Targeted Mac suite: 19 tests, one explicit private-corpus skip, zero failures (/tmp/dwalk-20261212-thickness-normal-mac.log). No new private replay or iOS run at this checkpoint. No physical accuracy/automatic thickness acquisition claim. Original captures, persisted format and accepted measurements unchanged. No installation or push; continue registered/reveal evidence qualification and physical benchmark gates.

## 12 December — calibrated photo index and recovery verified

Final iOS ProjectPhotoAssetTests/SurveyPhotoTests: 13 passed, zero skips/failures (/tmp/dwalk-20261212-photo-index-ios.log), matching 13 Mac checks. Lazy Technik project photo metadata retains calibration/frame provenance and rejects mismatched timestamps without loading raw depth/other images. Extended existing partial-House recovery regression with calibrated SurveyPhoto + acquisition metadata; promotion retains photo record/JPEG bytes, repeated recovery preserves photo-index bytes. Targeted Mac recovery test passed (/tmp/dwalk-20261212-calibrated-recovery-mac.log). This is disposable-fixture recovery, not an actual killed-device capture or physical alignment test. iOS recovery counterpart not rerun in this checkpoint. No install or push; automatic wall thickness and House raw-depth retention remain open.

## 12 December — lazy project photo metadata preservation

ProjectPhotoAsset's Technik EvidenceIndex previously dropped newly retained calibration/frameEvidence when constructing project gallery/export assets. It now decodes and forwards those optional fields without reading depth grids or unrelated image data. Legacy metadata remains nil; invalid timestamp evidence rejects through SurveyPhoto validation. Added regression covers legacy read, calibrated metadata/image forwarding and mismatched timestamp rejection. Targeted Mac ProjectPhotoAssetTests and SurveyPhotoTests passed; log /tmp/dwalk-20261212-photo-index-mac.log. iOS revalidation and broader gallery/export checks remain pending. No install or push. House raw-depth retention remains a gap requiring a bounded persistence/recovery contract; no capture session changes made.

## 12 December — supported shallow attic seam defect reproduced and fixed

A 5-degree observed floor/slope pair with corresponding edges ~10 mm apart failed to reconcile under the fixed 40-cycle projection method. Reproduced before implementation (/tmp/dwalk-20261212-shallow-seam-before-mac.log). Added ObservedPlaneFit.closestIntersection using an orthonormal constraint basis; ObservedEnvelopeSeams now uses it for uniquely paired observed edges, retaining all prior movement, endpoint, polygon and area guards. No plane angle change, absent face inference or tolerance increase. Redundant incident planes supported; inconsistent parallel planes and distant intersections reject.

First replacement repaired the gap but exact repeat-review test exposed ~1e-16 m numerical drift. Retained failed log /tmp/dwalk-20261212-shallow-seam-after-mac.log. Already-welded corners now stay unchanged; the assertion remains exact. Final direct/corner/attic/dormer suite: 19 Mac / 19 iOS, no failures or skips. Logs /tmp/dwalk-20261212-shallow-seam-fixed-{mac,ios}.log. Original vertices, arbitrary angles, input permutation and repeated review are checked. Actual production caller is ArchitecturalMeshFaces reconstruction; its nine Mac and nine iOS integration checks also passed (/tmp/dwalk-20261212-seam-mesh-integration-{mac,ios}.log). Total 28 targeted checks per platform across the disjoint suites. No raw/accepted file rewrite, physical accuracy claim, install or push.

Next measurement P0 remains multi-evidence thickness/reveal qualification and real benchmark/registration gates; this is geometric seam correctness, not proof of sensor accuracy. Documentation in docs/MEASUREMENT_ACCURACY_AND_WALL_THICKNESS.md retains limitations and failed/successful evidence.

## 12 December — registered raw-depth refinement trial

RegisteredDepthPlaneRefinement added beside TechnicalDepthSnapshot, reusing existing projection, EnvelopeRegistration and ObservedPlaneFit. Explicit reviewed architectural masks, valid calibrated keyframes, same-frame normal tracking metadata, unique capture/timestamp identities and four-or-more rigid registration correspondences are mandatory. One shared reference ID alone is not registration proof. Native confidence levels filter samples without invented probability weights. Relative per-frame weights remain explicit experimental inputs. Sources sorted by stable IDs; cancellation checked; 2–8 frames, estimated keyframe budget 64 MiB, <=500 samples/frame and <=4000 points total. No missing-depth interpolation, segmentation claim, geometry mutation or persistent schema change.

Final Mac 32 / iOS simulator 32 tests passed, zero skips/failures. Logs /tmp/dwalk-20261212-registered-depth-{mac,ios}.log. Controlled tests cover depth-plane bias, confidence thresholds/invalid levels, camera-world-reference transforms exactly once, masks, duplicate frames, missing tracking/registration, mismatched references, contradictory planes, order stability, cancellation and original bytes. Synthetic/model checks only; no new native sensor or independent physical benchmark. No automatic changes to approved walls, thickness, attic geometry or quantities.

The measurement roadmap records this trial and remaining raw-depth qualification/segmentation/uncertainty/reveal/thickness/field benchmark gates. No installation or push. Next: review existing observed envelope seam/corner refinement and qualify thickness evidence without interpreting unobserved gaps or default widths as measured walls.

## 12 December — project plan selection and direct saved-scan Undo

ProjectLayoutEditor floor preview now passes a dimension-selection callback into Plan2DView, opening ElementMeasurementEntryView bound to that project floor. It uses existing project evidence and Preview/Apply; project Accept remains authoritative. Local saved-scan dimension sheets retain their own package-scoped journal path. No new schema or independent model. Added direct Undo last layout change to SavedPlanDimensionEditingView, disabled while an unaccepted draft differs from baseline; storage stale-write gates remain and measurement history is retained.

Project/correction/export checks passed: 24 Mac / 23 iOS simulator tests, no failures or skips. Logs /tmp/dwalk-20261212-project-dimension-{mac,ios}.log. Direct Undo single-room storage regression passed on Mac (/tmp/dwalk-20261212-dimension-undo-mac.log). Final iOS simulator build-for-testing succeeded (/tmp/dwalk-20261212-dimension-undo-ios-build.log), including both simulator architectures. This compiles the final Undo control; it is not a new runtime or device interaction pass. Strict localization, styles and whitespace clean. Native crowded-selection, zoom/rotation and all-app catalogue/thumbnail consistency remain open. No install or push. Next: return to measurement P0 raw-depth/thickness refinement with actual registration/provenance gates.

## 12 December — post-scan dimension workflow checks passed

Final targeted correction/entry/storage/export suite: 28 Mac and 27 iOS simulator tests, no failures or skips. Logs /tmp/dwalk-20261212-dimension-edit-{mac,ios}.log. Saved House/Room 2D views expose Edit dimensions; labelled wall/opening values open existing evidence entry, Preview/Apply and explicit Accept. Source geometry stays original. Stable single-room ID, accepted journal export resolution, Undo and original-byte preservation have regression coverage. Native interaction, crowded labels, project-level sheet selection and wider catalogue/thumbnail consistency remain open. No install or push. User's clarification supplied no independent physical reference measurements, so field accuracy gates remain open.

Plane refinement trial checkpoint d422a04 is committed locally. UI/correction source changes remain in the accumulated worktree with earlier approved assembly work; tests describe the whole current worktree, not a clean standalone release commit. Unrelated .agents skill edits remain untouched.

## 12 December — weighted refinement trial and post-scan dimension entry

ObservedPlaneFit gained explicit bounded relative weights for robust-hypothesis tie-breaking and weighted orthogonal least squares, preserving existing unit-weight callers/gates. Controlled biased slope + outlier test measured truth-plane distance 0.008944200352961453 m baseline vs 0.00017711423968730115 m weighted on simulator. This is synthetic algorithm behavior, not LiDAR accuracy or a thickness result. Weighted mode is not automatically applied to engineering geometry. Final affected-plane/attic/envelope checks: 19 Mac and 19 iOS, no failures. Logs /tmp/dwalk-20261212-weighted-plane-{mac,ios}.log.

User clarified desired post-scan interaction instead of supplying independent physical reference values. Added Edit dimensions to saved House/Room 2D plans, selectable wall/opening labels, existing manual/laser evidence editor and Preview/Apply/Accept. New SavedPlanDimensionEditingView uses the existing package-local revision journal and measurement companion, with stale-write checks, retained originals and undo history. No geometry changes merely by typing a value. Fixed single-room wrappers' random identity for this workflow; RoomDetail resolves accepted geometry and ExportSubject/export availability recognizes accepted room journals. Raw RoomStore.plan rebuilding/rename behavior remains untouched.

Mac correction/entry/storage/export tests passed; final iOS verification running (see next checkpoint). New regression checks stable ID, accepted thickness geometry/export availability, Undo and original-byte preservation. Localization/style/whitespace checks pass. Native crowded-label selection, zoom/rotation and full project-sheet editing remain pending; no installation/push. No physical accuracy target or independent benchmark passed.

## 12 December — measurement-first strategy now governs

User update retained verbatim at docs/master/MEASUREMENT_FIRST_UPDATE_2026-12-12.md. docs/DWALKSCAN_MASTER_IMPLEMENTATION_PLAN.md now makes its P0/P1/P2/P3 priorities authoritative, preserving the original master and additional assembly requirements. Dedicated roadmap docs/MEASUREMENT_ACCURACY_AND_WALL_THICKNESS.md records existing algorithms, raw 100 mm evidence limitation, multi-evidence thickness/global alignment/instrument gaps, benchmarks and aspirational targets. Physical accuracy remains unverified.

Completed active frame metadata safely: same-frame tracking/exposure/purpose and optional capture-journal ID, distinct from coordinate registration. Optional metadata preserved through House photos and Technik package/gallery, legacy absent stays unknown. No session/camera setting or photo cadence changed. Final Mac 44 / iOS simulator 45 focused tests passed with no skips/failures. Logs /tmp/dwalk-20261212-frame-evidence-mac.log and /tmp/dwalk-20261212-frame-evidence-ios.log. Device exposure/pose acceptance remains open.

Functional measurement benchmark implemented in Scripts/measurement_benchmark.py with six passing tests. Local bounded JSON input, explicit independent reference metadata, expected-attempt denominators, separate quantity/units, MAE/median/RMSE/P95/max/bias/repeatability, success/rejected/unresolved rates and paired algorithm comparisons. Includes SHA256/input preservation and atomic reports; no automatic adoption/certification. Runnable synthetic template is clearly labelled; no physical references were invented. These six synthetic tests and template reports are tooling verification, not measurement improvement or target acceptance.

Next measurement P0: complete audit of listed existing algorithms; confidence-filtered raw-depth multi-frame plane refinement, independently supported reveal/opposing-face thickness, drift/rigid global alignment and real independent field corpus. Do not prioritize automatic photography/textures ahead of those. No installation, push, upload, new external dependency or claimed Bluetooth-device support.

## 12 December — Technik RGB/depth calibration retained end to end

New TechnicalCaptureKeyframe calibration uses the shared SurveyPhotoCalibration v1. The native collector requires the same frame timestamp, pose, intrinsics and source pixel resolution as its depth snapshot. Keyframe validation rejects mismatched encoded dimensions, intrinsics or source size. SurveyPhotoStore forwards explicit calibration while preserving original camera pose and independent gallery registration. Historical keyframes remain nil; no orientation guessed or old package rewritten on read. Storage/rollback extension recorded in docs/master/PHOTO_CALIBRATION_V1.md.

Regression evidence: final Mac 42 tests passed, iOS simulator 43 passed, no skips/failures. Logs /tmp/dwalk-20261212-technik-calibration-mac.log and /tmp/dwalk-20261212-technik-calibration-ios.log. Includes actual technical package save/reopen and gallery conversion, legacy nil, calibrated round-trip, and mismatched depth/RGB metadata rejection. Strict localization and git diff --check pass. These are current dirty-worktree checks, not a clean release or device projection/scan-performance acceptance. No install or push.

Pinned public photography reference at 31b2dc9da3fb541e501f2f0936e55b32afb70ee8: focused quality/camera/selection/coverage review in docs/master/PHOTOGRAPHY_REFERENCE_REVIEW.md. No copied source/assets or new dependency. Avoid importing its session owner, white-balance changes or fixed photo-count readiness into native RoomPlan. Next P0: unified provenance/frame/session/exposure contract and bounded candidate selection, with original evidence and manual photos retained. Full master and older carried-forward geometry/device/export gates stay open.

## 12 December — final calibration verification

Final targeted iOS photo suite: 19 passed, no skips/failures (/tmp/dwalk-20261212-calibration-ios.log). Final Mac photo suite: 19 passed. Full earlier baselines: 959 Mac and 983 iOS, four explicit skips each, zero failures. Final token changes compiled in both targeted schemes; style audit and whitespace are clean. No phone installation or push. Next: finish unified capture-frame/depth/session evidence contract and reference implementation audit; continue the P0 roadmap without calling the full goal complete.

## 12 December — calibrated House photographs implemented

Full iOS simulator suite passed: 983 tests / four skipped / zero failures (/tmp/dwalk-20261212-master-ios.log). Includes the calibrated capture adapter, before final regression additions/style-token edits. Final focused Mac photo suite: 19 passed (/tmp/dwalk-20261212-calibration-mac.log). An initial added test used a nonexistent TechnicalTransform.identity shorthand; corrected to the actual initializer. No production transform changed.

New SurveyPhoto optional calibration v1 stores source intrinsics/resolution, encoded resolution and exact JPEG EXIF orientation. Derived scaled intrinsics keep camera/sensor coordinates independent of displayPose. Same-frame capture guards pixel-buffer size; legacy photos stay nil. Tests exercise nonuniform resizing, eight EXIF orientations, behind-camera/nonfinite points, round-trip poses, legacy absence and invalid/future metadata. Still no claim of physical camera alignment or measurement accuracy. Technik metadata adaptation, shared session/frame evidence and automatic keyframe quality remain unfinished P0.

Style audit found five literals in existing gallery/tap-map work. Replaced with semantic tokens (same radii/font dimensions), retaining layout; zero remaining violations. Localization clean; 10 JS tests, runner/concurrency-audit/warning-report tooling tests passed. Service tests unavailable in system Python (pytest missing), not a backend pass. Full runChecks service setup and remaining audits still open. No new dependencies installed.

## 12 December — master goal first; evidence foundations

The new 34-section master is now the primary scope. Read docs/DWALKSCAN_MASTER_IMPLEMENTATION_PLAN.md and its verbatim source in docs/master/. Earlier uncovered assembly/device/export details are appended, not discarded. No claim that the full master is implemented. No push or install in this pass.

New occupied-room-space thickness guard and regressions: 18 selected Mac tests passed with the opt-in 25-house replay enabled. An earlier synthetic fixture expected a late rejection although its invalid boundary is rejected before that stage; fixed the assertion without relaxing rejection. Raw native structure bytes are unchanged. Importantly, two large native face separations still qualify geometrically because occupied gap evidence is absent; the adapter remains an uninstalled/unwired review prototype, not automatic thickness acquisition. Never apply those as measured wall thickness without corroboration.

Full pre-calibration Mac baseline: 959 tests, four explicit skips, no failures. Log /tmp/dwalk-20261212-master-baseline-mac.log. Strict localization: 2272 keys, no missing German/unextracted strings. git diff --check clean at this checkpoint. Initial sandboxed Xcode attempt could not write caches; authorized cache-access retry succeeded. No false build failure attributed to app code.

P0 photo calibration is being verified: same-ARFrame sensor intrinsics, original/encoded resolution, scaled matrix and EXIF orientation; legacy nil remains uncalibrated. Contract/migration/rollback in docs/master/PHOTO_CALIBRATION_V1.md. No second session, automatic upload, texture modification or physical accuracy claim. iOS full suite running; consult next checkpoint for results before installation.

# Active product and assembly goal progress

Updated 11 December 2026. Read docs/assembly/CONTINUE_ON_OTHER_DEVICE.md,
GOAL_AMENDMENT_2026-12-11.md and the dated Mac continuation before historic notes.
The full goal is unfinished. The latest user request authorizes an in-place iPhone
installation; pushing remains unauthorized.

## Latest user fixes and installed build 3194

User reported thickness and photo swipe problems. Saved-house Adjust Plan now
retains thickness/locks and stale-revision protection; House view/Studio/export
use the accepted architectural overlay. Native iOS photo paging owns page swipes
and yields to zoomed image panning. A missing scene manifest uncovered by the
full iOS suite is fixed in project.yml; the failed checks were not skipped.
76 hosted-scene checks and 40 final targeted photo/thickness checks passed.
Full iOS rerun is /tmp/dwalk-20261211-photo-thickness-full-ios.log (result pending
at this entry). Hardware build 3194 installed; app inventory confirms 3194 and
preserved v1. Launch again refused by locked phone. Physical feel/accuracy unproven.

## Installation confirmed — later 11 December retry

CoreDevice successfully installed build 3193 in place. A fresh installed-app
inventory confirms t1 at 3193 and separate localtest/v1 still at version 1.
Installation log: /tmp/dwalk-20261211-geometrykit-install-retry.log;
confirmation: /tmp/dwalk-20261211-iphone-apps-confirmed.json. Automatic launch was
refused because the phone was locked; app startup/field behavior is not verified.
No uninstall, reset or push. Earlier timeout below remains historical evidence.

## Latest geometry extraction and install attempt

GeometryKit now supplies the app's geometry and rigid transforms through a local
SwiftPM product: 22 standalone tests passed; the full Mac suite passed 932 tests,
2 skipped, zero failures. Signed iPhone build 3193 succeeded with the existing
io.github.itsmebablu.dwalkscan.t1 identity. Logs:
/tmp/dwalk-20261211-geometrykit-final-swift-test.log,
/tmp/dwalk-20261211-geometrykit-full-mac-fixed.log,
/tmp/dwalk-20261211-geometrykit-iphone-signed.log.

Installation was attempted at the user's request but timed out after the device
connection dropped. A fresh inventory reports the phone unavailable; installed
version could not be rechecked. Do not claim build 3193 installed. No uninstall,
data reset, v1 modification or push was performed. Full iOS simulator regression
for the geometry extraction is still pending. Linux/old-toolchain tests remain
unverified. Initial sandbox module-cache failure, independent-fixture compile
failure and app operator-import compile failure were fixed; failed logs retained.

## Done and checked within the stated scope

- Product prompt retained verbatim; new requirements/conflicts adopted in the
  goal amendment and linked from the existing goal entry point.
- Close-corner picker display math, conservative matching, joint placement,
  floor assembly, deterministic endpoint repairs, boundary and opening-host
  checks: 35 focused Mac checks (26 + 9) and 35 combined iOS checks passed.
  Logs: /tmp/dwalk-20261211-close-corners-mac.log,
  /tmp/dwalk-20261211-stable-adjustment-mac.log,
  /tmp/dwalk-20261211-picker-adjustment-ios.log.
- Earlier full suites: Mac 924 / iOS 945 tests, two skipped in each, no failures.
  These preceded the latest picker/endpoint delta; not final full-goal proof.
- Hardware build passed before the last Foundation-only endpoint refinement:
  /tmp/dwalk-20261211-close-corners-iphone-build.log. No phone installation.
- Locale audit: 2266 keys, no missing German/unextracted literals; diff check
  passed at the code checkpoint. These are not physical gesture verification.

## Implemented but device acceptance remains open

- Native capture/loop display/double-tap and save recovery; actual outline tint
  capability remains unproven, not merely a missing test result.
- Assembly/Adjust Plan/measurement companions and accepted-revision exporters,
  as scoped in docs/assembly/MAC_CONTINUATION_2026-12-09.md. Synthetic reader
  results do not prove arbitrary actual house/attic reconstruction.
- Picker pinch/pan/scroll ownership, photos, interrupted measurement sessions,
  field comparison and cross-device transfer need physical checks.

## Remaining

- Step 0 is an initial inspected inventory, not an exhaustive audit. Complete
  docs/GAP_ANALYSIS.md with stronger implementation and acceptance evidence.
- Real native house/attic replay, general noisy topology/dormers/stairs and all
  original gates; source-package folder path remains unavailable.
- Finish remaining SwiftPM engines/consumer integration and shared typed command
  layer; GeometryKit is the first extracted product, not the whole architecture.
- Full configurable cleanup/reference-mode thickness/junction/property corpus.
- Supported stair/beam detection metadata and measured fixture precision/recall.
- Configurable headroom zones/sections, expanded constraints/undo/redo, export
  independent-reader/CI acceptance and every discovered schema migration.
- Complete non-LiDAR manual drawing workflow and optional local AI assistant.
- DWG options verification/hook, exact README verification inventory, scoped
  review/local commits of accumulated code, then remaining physical gates.

Details and file evidence: docs/CURRENT_STATE.md, docs/GAP_ANALYSIS.md,
docs/ENGINE_ARCHITECTURE.md, docs/DEVICE_TESTS.md and BLOCKERS.md.


Final iOS rerun for build 3194: 956 tests, 2 skipped, zero failures,
TEST SUCCEEDED, exit 0, /tmp/dwalk-20261211-photo-thickness-full-ios.log.
This supersedes the earlier missing-scene failure, not its retained failure log.
Installed-app confirmation: /tmp/dwalk-20261211-photo-thickness-apps.json.
Launch was refused because the phone was locked; physical feel/accuracy unverified.


Final Mac shared-path verification passed 52 tests, zero failures,
/tmp/dwalk-20261211-photo-thickness-mac.log. All Xcode jobs are terminal.
Local code checkpoints: f9fd570 (GeometryKit + generated scene support) and
87d1ff0 (native paging + saved thickness). Tests used the complete existing dirty
worktree; these are not claims of a clean-checkout full-goal release at either SHA.
Earlier unrelated goal changes remain preserved/uncommitted; no push. Build 3194
contains the tested worktree, not just these two scoped commits. Physical swipe
feel, scanner accuracy and original house/attic replay remain acceptance gaps.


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
