# MASTER GOAL UPDATE — Measurement-First Engineering Strategy

Continue executing the existing dWalkScan master implementation goal. Do not abandon, reset or unnecessarily rewrite completed or in-progress implementations.

This instruction supplements the existing master goal and supersedes its previous implementation priorities wherever they conflict.

## Primary strategic objective

dWalkScan must become a reliable professional building surveying, architectural CAD, BIM and TGA engineering platform before prioritizing photorealistic visualization.

The most important product characteristics are:

1. Reliable scan measurements.
2. Accurate wall thickness estimation.
3. Reliable multi-room and multi-story alignment.
4. Correct architectural geometry.
5. Validated engineering calculations.
6. Professional CAD editing.
7. BIM interoperability.
8. Photorealistic reconstruction and AI visualization.

## P0 — Mandatory measurement accuracy foundation

Audit existing implementations and extend them wherever necessary:

- SharedWallEstimator.swift
- WallThicknessReview.swift
- ThicknessPlacementProposal.swift
- FieldLengthCorrection.swift
- ObservedPlaneFit.swift
- RegistrationQuality.swift
- JointRoomPlacement.swift
- ArchitecturalEnvelope.swift
- ArchitecturalEdgeCoverage.swift
- LiveArchitecturalCoverage.swift
- ScanCoordinator.swift
- TechnicalDepthSnapshot.swift
- TechnicalRoomFrameProcessor.swift

Do not duplicate existing algorithms. Improve and consolidate them where justified by measurable results.

Implement an advanced measurement refinement engine using:

- Confidence-filtered raw LiDAR depth.
- Multi-frame depth fusion.
- Robust RANSAC plane fitting.
- Weighted least-squares optimization.
- Architectural corner intersection refinement.
- Outlier rejection.
- Furniture and obstruction exclusion.
- Independently validated ICP registration.
- Loop closure and global alignment optimization.
- Calibrated photographic observations.
- Independent field measurements.

Improve measurement reliability for:

- Wall lengths.
- Wall thicknesses.
- Room dimensions.
- Floor areas.
- Ceiling heights.
- Door dimensions.
- Window dimensions.
- Window parapet heights.
- Roof slopes.
- Stair geometry.
- Building exterior dimensions.
- Technical equipment dimensions.
- Pipe and duct geometry.

## Automatic wall thickness determination

Implement a multi-evidence wall thickness estimation system.

Use the following evidence sources:

- Opposing wall planes captured from adjacent rooms.
- Exposed wall edges.
- Door reveals.
- Window reveals.
- Interior and exterior wall surfaces.
- Independently registered scans.
- Multiple perpendicular depth samples.
- Manual field measurements.
- Compatible Bluetooth laser distance meters.

Calculate thickness using robust statistical methods and measurement uncertainty.

Support:

- Interior partitions.
- Exterior walls.
- Historical masonry.
- Reinforced concrete.
- Drywall.
- Insulated exterior walls.
- Variable wall thickness.
- Tapered and nonparallel walls.
- Curved walls.
- Multi-layer wall assemblies where composition is independently known.

Do not force walls into standard thickness categories.

Do not confuse door frames, skirting boards, decorative finishes or window frame depths with actual wall thickness.

Distinguish finished face-to-face thickness from structural core thickness.

If thickness cannot be determined from available evidence, explicitly mark it as unknown or assumed.

Never fabricate hidden geometry.

## Global building accuracy

Implement a non-destructive building-wide optimization system capable of:

- Reducing accumulated ARKit tracking drift.
- Aligning independently scanned rooms.
- Detecting inconsistent room placement.
- Matching shared architectural features.
- Preserving observed clear room dimensions.
- Reconciling shared wall thickness.
- Correcting supported floor elevation discrepancies.
- Maintaining consistent vertical alignment across stories.
- Detecting overlapping rooms and unexplained gaps.
- Preserving independently verified measurements.

Do not automatically force buildings into orthogonal or rectangular geometry.

Do not introduce artificial room scaling to conceal measurement errors.

Use constrained optimization and preserve original observations.

## Independent laser measurement integration

Introduce a common interface for external measurement instruments.

Investigate compatible Bluetooth laser distance meters from manufacturers such as Leica, Bosch and STABILA.

Verify actual device protocols, SDK availability, licensing and platform compatibility before claiming support.

Support manual measurement entry independently of Bluetooth integration.

Allow users to:

- Assign measurements to walls, rooms and openings.
- Lock verified dimensions.
- Correct scanned geometry using independent measurements.
- Compare LiDAR measurements against laser measurements.
- Review discrepancies.
- Preserve measurement device metadata and timestamps.

Never overwrite a verified dimension without explicit user approval.

## Measurement provenance and uncertainty

Every engineering measurement must include appropriate provenance and validation information.

Distinguish between:

- Directly observed.
- Scan-derived.
- Algorithmically refined.
- Estimated from opposing surfaces.
- Estimated from opening reveals.
- Assumed.
- Manually entered.
- Independently field-verified.
- AI-inferred.

Retain supporting evidence, registration residuals, measurement spread, observation count and validation status.

Do not display fabricated confidence percentages or statistically unsupported accuracy tolerances.

Where reliable uncertainty cannot be established, show that validation remains pending.

## Measurement consistency across the application

Ensure that approved geometry and measurement corrections propagate consistently into:

- 2D floor plans.
- 3D architectural models.
- CAD Studio.
- Technik models.
- BIM models.
- IFC exports.
- DXF exports.
- SVG exports.
- PDF reports.
- Sections and elevations.
- Material takeoffs.
- Renovation quantities.

Use one authoritative approved engineering geometry model.

Preserve separate representations for:

1. Original captured evidence.
2. Refined measurement geometry.
3. Approved engineering geometry.
4. Proposed renovation geometry.
5. Photorealistic and AI-generated visual geometry.

Never allow visual reconstruction to silently modify engineering dimensions.

## Physical measurement benchmark

Create a persistent measurement benchmark framework.

Test against independently measured reference geometry, preferably using suitable laser distance meters and calibrated measurement equipment.

Include:

- Small and large rooms.
- Long corridors.
- Multiple connected rooms.
- Multi-story buildings.
- Different wall materials.
- Different wall thicknesses.
- Irregular historical buildings.
- Roof slopes.
- Glass and reflective surfaces.
- Furnished and unfurnished rooms.
- Technical plant rooms.

Calculate:

- Mean absolute error.
- Median absolute error.
- Root mean square error.
- 95th percentile absolute error.
- Maximum absolute error.
- Measurement bias.
- Repeatability.
- Registration error.
- Thickness estimation error.
- Successful measurement rate.
- Rejected or unresolved measurement rate.

Compare the existing application against every proposed measurement refinement algorithm using the same reference datasets.

Only adopt algorithms that demonstrate improved accuracy, reliability or robustness without unacceptable regression.

## Desired development targets

Treat the following as aspirational benchmark targets, not guaranteed device capabilities:

- Short wall length error: 10 mm or less.
- Room dimension error: 20 mm or less.
- Interior wall thickness error: 10 mm or less.
- Observable exterior wall thickness error: 15 mm or less.
- Door and window dimension error: 10–15 mm or less.
- Ceiling height error: 15 mm or less.
- Multi-room registration error: 20 mm or less.

Report actual measured results even when targets are not achieved.

Never claim survey-grade, millimeter-level, DIN-compliant or certified engineering accuracy without appropriate independent verification.

## Revised implementation order

P0:
- Measurement accuracy.
- Automatic wall thickness estimation.
- Multi-room and multi-story registration.
- Drift correction.
- Raw depth and calibrated photographic evidence.
- Architectural geometry refinement.
- Independent field measurement integration.
- Measurement provenance.
- Regression and accuracy benchmarks.

P1:
- Clipper2 computational geometry.
- Professional 2D CAD Studio.
- Open CASCADE 3D CAD modeling.
- Parametric architectural geometry.
- Technik and MEP engineering.
- IFC import and validation.
- Professional engineering deliverables.

P2:
- Automatic photographic coverage.
- Photorealistic mesh textures.
- Advanced visual reconstruction.
- Matched-camera visual validation.
- Additional CAD interoperability.

P3:
- AI-assisted detailed object reconstruction.
- Interactive web digital twins.
- Advanced interior design automation.
- Browser-based walkthroughs.

## Execution instructions

Inspect the current implementation progress before changing priorities.

Preserve completed functionality and existing work.

Complete or safely checkpoint any active implementation before transitioning to the revised P0 priorities.

Update docs/DWALKSCAN_MASTER_IMPLEMENTATION_PLAN.md to reflect this measurement-first strategy.

Create a dedicated measurement accuracy and wall thickness roadmap:

docs/MEASUREMENT_ACCURACY_AND_WALL_THICKNESS.md

Record existing capabilities, identified gaps, planned algorithms, actual benchmark results, limitations and implementation status.

Continue implementing the previous master goal under these updated priorities.

Do not stop after updating documentation. Implement functional improvements, add tests and validate results.

Do not mark physical-device validation as completed unless actual physical-device testing was performed.

The fundamental objective is:

Build dWalkScan as a measurement-first, evidence-driven engineering platform where CAD, BIM, AI reconstruction and visualization all derive from reliable and traceable spatial data.