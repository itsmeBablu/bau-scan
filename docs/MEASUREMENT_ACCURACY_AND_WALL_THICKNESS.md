# Measurement accuracy and wall thickness roadmap

12 December 2026. **Active, incomplete.** Governing source: master/MEASUREMENT_FIRST_UPDATE_2026-12-12.md. Existing master scope retained; this changes implementation priority.

## Existing capabilities and evidence

Reuse SharedWallEstimator, WallThicknessReview, ThicknessPlacementProposal, FieldLengthCorrection, ObservedPlaneFit, RegistrationQuality, JointRoomPlacement, ArchitecturalEnvelope, ArchitecturalEdgeCoverage, LiveArchitecturalCoverage, ScanCoordinator, TechnicalDepthSnapshot and TechnicalRoomFrameProcessor. Do not fork their geometry models. Initial inspection: ObservedPlaneFit already performs deterministic robust hypotheses, inlier rejection and covariance/Jacobi refinement; registration already records redundant feature residuals. These residuals are not physical accuracy. Further per-module audit is required before replacing algorithms.

SharedWallEstimator gates independent registration, opposing faces, height/overlap, opening exclusion, sample consistency and known occupied floor space. Two native large face gaps still lack proof of a shared wall: native adapter remains unwired. Saved corpus has 440 default 100 mm widths, 417 native depths zero, and no accepted thickness records. Unknown/assumed values are not measured dimensions. Accepted manual locks and separate originals already have regression coverage.

House and Technik calibrated photos now retain source/encoded intrinsics, EXIF orientation and camera pose. Shared frame tracking/exposure evidence is in verification. Raw Technik depth/confidence exists. Neither photo calibration nor successful replay verifies field accuracy.

## P0 implementation sequence

1. Persistent benchmark input/report/comparison framework, exact provenance and independent reference identity. Synthetic fixtures validate mathematics only; actual physical corpus must be collected without uploading private data.
2. Confidence-filtered, spatially bounded multi-frame raw-depth evidence and furniture/obstruction exclusions. Reuse existing depth projection and robust plane fit; validate weighted least squares and corner intersections against baseline and outliers. Do not infer hidden surfaces.
3. Multi-evidence thickness: opposing planes, exposed edges and verified door/window reveals, interior/exterior faces, independent registrations and perpendicular depth samples. Reconcile manual/field-verified evidence with explicit approval and locks. Finished face thickness is distinct from structural core. No standard-category snapping. Curves, taper/variable thickness and known multilayer composition require supported local geometry; unresolved cases stay unknown.
4. Rigid building-wide constrained optimization with independent ICP validation, loop closure, feature matching, floor elevations, shared thickness and inconsistency diagnostics. Preserve original clear dimensions, irregular angles and locked measurements. No artificial scaling or forced orthogonality.
5. Common external-instrument interface alongside existing manual entry, device metadata/timestamps, discrepancy review and approved corrections. Investigate Leica/Bosch/STABILA actual Bluetooth protocols/SDK/license/Apple compatibility before naming any device supported. No hardware support currently verified.
6. One authoritative approved engineering revision drives 2D/3D/CAD/Technik/BIM/IFC/DXF/SVG/PDF/sections/elevations/material and renovation quantities. Keep original, refined, approved, renovation and visual/AI geometry separate; independent-reader and reopen/Undo checks required.

## Benchmark protocol

Reference cases must include small/large rooms, long corridors, connected rooms, multiple storeys, wall materials/thicknesses, irregular historical geometry, slopes, glass/reflective surfaces, furnished/unfurnished rooms and plant rooms. Independent calibrated reference device/measurement source, timestamp, units and case identity are mandatory for physical results. Keep references immutable and repeat each algorithm against the same cases/attempts; missing/rejected outputs remain in denominators.

Report MAE, median absolute error, RMSE, 95th percentile absolute error, maximum error, signed bias, repeatability, registration error, thickness error, success and rejected/unresolved rates. Repeatability needs repeated observations, never one reading. Report per dimension/category and paired comparison; improvements in successful-only error must not conceal a falling success rate. Spread/residuals are not uncertainty or physical confidence percentages.

**Actual physical benchmark results: none established.** Private saved scans lack independent reference measurements. No physical target has passed. Synthetic statistics tests are tooling checks only.

## Aspirational targets, not promises

Short walls <=10 mm; room dimensions <=20 mm; interior thickness <=10 mm; observable exterior thickness <=15 mm; doors/windows <=10–15 mm; ceiling height <=15 mm; room registration <=20 mm. Publish observed results even when targets fail. No survey-grade, certified, DIN-compliant or millimetre-level claim without appropriate independent verification.

## Remaining gates

Full listed-module/algorithm audit; weighted fusion, independently validated ICP/global optimization; reliable reveal extraction/core distinction; curved/tapered wall modeling; instrument integration; physical corpus and comparative metrics; export consistency and device performance. No automatic algorithm adoption based solely on synthetic error, fitted residuals or visual appearance. Existing device/approval/data-preservation gates remain.

## Implemented benchmark tooling

`python3 Scripts/measurement_benchmark.py private-reference.json --output private-report.json` runs locally with Python standard library only. `python3 Scripts/test_measurement_benchmark.py` verifies six synthetic mathematics/contract/CLI cases. This is a persistent evaluation framework, not physical validation or a measurement algorithm. Private inputs/reports must stay outside git.

Input JSON schemaVersion 1 requires datasetID, referenceKind (`synthetic` or `physical`), unique algorithms, cases and observations. Each case declares unique id, quantity (e.g. finishedThickness, coreThickness, registration, floorArea), unit (`m`, `m2`, `rad`), nonnegative referenceValue and unique expected attempts. Each observation declares algorithm, caseID, attempt, status (`measured`, `rejected`, `unresolved`) and value only when measured. Missing observations count unresolved. Keep units normalized and quantities semantically distinct.

Physical reference metadata requires independent=true plus source, instrument, measuredAt and calibrationRecord. These are user-supplied provenance, not authenticated by the tool. Reports always state physicalAcceptanceEstablished=false; a physical label alone never establishes certification. Reference values/metadata must be independently reviewed.

Results are grouped by quantity and unit (no mixed-unit aggregate), with successful-only error statistics, full expected success/rejected/unresolved rates, paired algorithm differences, and pooled within-case sample standard deviation for repeatability. P95 uses linear interpolation at p*(n-1). Single measurements cannot establish repeatability. Registration/thickness metrics are obtained from their corresponding reference quantities, not from an unrelated fitted residual.

The bounded parser rejects duplicate JSON keys/identities, nonfinite or negative values, unsupported units/schema, observations outside expected attempts and incompatible status/value pairs. Reports contain input SHA256 and are atomically replaced; reference input cannot be overwritten by the output path. No network or geometry mutation. Comparison does not adopt an algorithm automatically; paired accuracy, success rate, representative physical conditions and performance must all be reviewed.

Current test outcome: six synthetic tooling checks passed. Actual physical results remain unavailable; no aspirational target is marked achieved.

A runnable, explicitly synthetic input template is master/MEASUREMENT_BENCHMARK_SYNTHETIC.json. Run it with the CLI and an output path under /tmp. Its invented baseline/candidate values demonstrate the statistics only; they are not app results or reference device measurements.

## Weighted plane refinement checkpoint

ObservedPlaneFit now accepts bounded explicit relative reliability weights for robust-hypothesis tie-breaking and orthogonal covariance/Jacobi least-squares refinement. Existing unweighted callers pass unit weights and retain support, outlier, degeneracy and residual gates. Invalid/missing/zero/nonfinite/out-of-range weights reject. Weight values are not probabilities, sensor confidence percentages or uncertainty estimates. The bounded unweighted entry checks size before allocating weights.

Controlled comparison uses repeated 5x5 sloped-plane samples, one observation with known 20 mm bias assigned a low relative weight, and a gross outlier. Weighted truth-plane distance must be less than one tenth of baseline; uniform weights must reproduce baseline; collinear and malformed inputs must reject. This proves an algorithmic synthetic case only, not that ARKit confidence can be converted to those weights. Full representative comparisons and physical data remain required.

Weighted mode is not automatically used to change stored scan/engineering geometry. Confidence-filtered depth fusion, independently registered frames, furniture exclusion, true statistical uncertainty and raw-depth-backed thickness/refined corners remain unfinished. No physical target or automatic wall-thickness acquisition claim.

## User clarification — post-scan manual correction

The user requested a 2D plan option to select a dimension and change it after scanning. This is a workflow requirement, not independent benchmark data. Saved House/Room plan views now expose Edit dimensions with selectable wall-length/opening-width labels, opening the existing measurement-entry and Preview/Apply/Accept contract. Manual values remain optional and retain manual provenance; no laser compatibility or verification is inferred. Raw scan files stay untouched.

Saved-capture revisions and measurement evidence use the existing package-local journal/companion. Single-room correction wrappers now use the stable saved room ID; accepted export resolution also supports that room journal. Original/accepted revisions and Undo are retained. Locks and correction validity still gate Apply. Project floor-plan sheets now route dimension selection into the same project draft/evidence editor. Saved-scan sheets expose revision Undo directly, gated against unaccepted draft changes. Crowded-label/zoom/rotation interactions and physical/native UX acceptance remain to be checked; domain tests and compilation do not establish gesture acceptance. All-app thumbnail/catalogue/quantity propagation still needs the broader consistency audit.

## Registered raw-depth refinement trial

RegisteredDepthPlaneRefinement reuses TechnicalCaptureKeyframe/TechnicalDepthProjection, EnvelopeRegistration's proper-rigid all-match solver and ObservedPlaneFit's weighted refinement. It combines only explicitly masked architectural support from 2–8 frames; default highest native depth confidence is filtered, not converted into probability weights. Relative per-frame reliability remains an explicit experimental input. It is not TSDF fusion or automatic segmentation.

Each frame requires valid calibration/rigid camera pose, same-frame normal tracking metadata, capture-journal identity and at least four explicit source/reference correspondences. All frames must name one reference space. Capture IDs alone never establish registration. Duplicate frame identity/timestamp, missing masks/metadata, inconsistent registrations and insufficient selected depth reject. Camera-to-world then registered world-to-reference transforms are applied once. Per-frame spatial-index sampling is bounded, estimated retained keyframe evidence <=64 MiB, total selected points <=4000; no missing-depth interpolation.

Proposal includes reference identity, source frame sample counts, registration residuals and observed-plane diagnostics. These are fit diagnostics, not physical accuracy or independent uncertainty. Original data is not changed. Callers must provide reviewed masks excluding furniture/obstructions; no furniture detector is claimed. No automatic application to layouts, thickness values or approved engineering geometry is enabled.

Tests use synthetic depth planes: weighted biased observations, source byte preservation, confidence level filtering, camera/reference translation, missing registration, copied frames, absent tracking metadata, empty masks and mixed reference spaces. Real sensor validation, independent registration audit, segmentation, temporal correlation/uncertainty, representative benchmark comparison, thickness/reveal extraction and approved propagation remain open. Legacy frames without qualifying metadata stay unqualified rather than borrow newer observations.

The trial checks task cancellation before processing, between frames and before returning. Source frames are sorted by stable identity so enumeration order cannot choose a different fit. Conflicting parallel depth layers remain unresolved even when one has a small relative weight; weighting does not waive the robust support gate.

## Supported seam/corner refinement — shallow-slope defect

Reproduced a 5-degree observed floor/slope pair with corresponding edges about 10 mm apart: the old fixed 40-cycle projection loop left the supported seam open. Failure log /tmp/dwalk-20261212-shallow-seam-before-mac.log. The replacement reuses ObservedPlaneFit with an orthonormal constraint basis to find a closest intersection, without rotating planes, snapping angles, inferring a missing face or increasing movement limits.

ObservedEnvelopeSeams still requires unique paired edges, allowed observed face kinds, valid fitted planes, every endpoint within the requested 1–30 mm movement policy, valid resulting polygons and the existing area-change cap. Nearly parallel/contradictory constraints and distant intersections remain unresolved. Redundant incident planes are supported. Movement and numerical residual gates are not measurement accuracy guarantees. Already-welded corners remain exact to prevent repeated floating-point drift. Original vertices remain retained.

A first replacement closed the seam but the unchanged exact repeatability assertion exposed femtometre drift; fixed by leaving welded corners unchanged, not by weakening the assertion. Initial replacement log /tmp/dwalk-20261212-shallow-seam-after-mac.log retained separately. Final checks include the shallow seam, input-order/repeat stability, three-plane corners, redundant planes, nonorthogonal geometry, parallel conflict and excessive movement rejection, plus existing attic/dormer/envelope tests. Physical sensor/accuracy and native interaction gates remain open.

## Independent feature support qualification

RegistrationQuality derives count/RMS and noncollinear support from unique exact source/target pairs. Repeating a good tap cannot dilute RMS or increase evidence count. One source associated with two different targets, or one target with two different sources, produces no qualifying report. Distinct near corners are not merged by this rule. Maximum residual, independent spatial baseline and thickness residual gates remain; these are not physical accuracy percentages.

Historical RoomFeatureAlignment.Record validation retains its original solve calculation so saved transforms/residuals remain readable. This change does not recompute or move accepted layouts. Actual independent feature identity, global registration/ICP and physical benchmarks remain unfinished. Mac registration/thickness/joint-placement checks passed 29 tests; consult dated PROGRESS.md for iOS result.

## 13 December — per-viewpoint depth support

RegisteredDepthPlaneRefinement now requires the existing 80% / 30mm numerical plane-support threshold within every sampled frame, in addition to aggregate robust fitting. A seven-frame majority cannot erase an eighth completely contradictory observation. Regression failed before the change and all12 refinement tests pass on Mac and iOS afterward. These are synthetic proposal gates, not field uncertainty or an automatic wall-thickness measurement. Original evidence and accepted layouts remain unchanged. See PROGRESS.md for logs.

## 13 December — simultaneous rigid loop settling

JointRoomPlacement replaces slow block coordinate descent with simultaneous bounded SE(2) least squares, centroid-centered rotation Jacobians, diagonal scaling/pivoting and objective-decreasing line search. A synthetic30-room noisy loop previously failed convergence; it now distributes a30mm closure inconsistency to1mm per equal-weight connection while keeping lengths and the anchor fixed. Arbitrary rotations and distant source-coordinate origins are covered. Existing accepted records remain read/reapply stable; no new persisted contract or automatic application.35 Mac and35 iOS tests passed. This is solver correctness evidence, not independent ICP, physical registration accuracy or complete building assembly acceptance.
