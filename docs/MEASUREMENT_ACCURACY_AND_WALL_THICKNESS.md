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
