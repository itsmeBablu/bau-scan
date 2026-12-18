# Photography reference review — 12 December 2026

Reference: [wesbos/3d-model-anything at 31b2dc9](https://github.com/wesbos/3d-model-anything/tree/31b2dc9da3fb541e501f2f0936e55b32afb70ee8). Read CaptureQuality.swift and CameraControl.swift, plus relevant photo selection, motion prediction, budget and surface scoring sections in CaptureController.swift and CoverageEngine.swift under apps/house-capture/HouseCapture. This is a focused review, not an exhaustive audit. No source was copied or linked and no demo assets fetched. MIT source/notice and separate asset terms remain in DEPENDENCY_AUDIT_2026-12-12.md.

## Findings and decisions

The reference separates camera settings, resource throttling, photographic coverage and capture orchestration. Photo selection considers predicted motion during exposure and marginal coverage gain. Surface scoring uses camera projection, viewpoint angle, sampling detail and depth occlusion; it is photographic usefulness, not engineering accuracy. Resource pressure reduces sampling work. The camera helper can lock white balance while leaving exposure automatic.

Reuse these separation principles, not its session owner or configuration changes. dWalkScan must retain native RoomPlan session ownership and deliberate survey-photo capture. Do not copy a fixed photo-count readiness threshold into room geometry readiness; small rooms and missing roof/window edges need separate observed evidence. Do not change white balance/session configuration before actual device comparison. Unknown depth/occlusion must remain explicit rather than become a measured-quality assertion.

## Implementation order

1. Retain explicit same-frame RGB calibration and pose (House implemented; Technik paired-depth calibration implemented and being verified). Keep legacy metadata unknown.
2. Define shared versioned frame provenance/tracking/exposure and registration references with migration/rollback, bounded storage and no voice data. Original and registered coordinates remain distinct.
3. Implement and test deterministic candidate quality/coverage policy independently of ARKit. Separate manual, balanced, high-detail and performance capture modes; deliberate photos must not be evicted by reconstruction frames.
4. Add a bounded worker driven by the existing session callback; measure frame time, memory, thermal behavior, cancellation and retention. Avoid queued ARFrame/buffer growth.
5. Wire accessible photographic coverage indicators and inspect missing-view guidance. No texture-quality score may certify dimensions or override live room/loop feedback.

Open: full CoverageEngine/CaptureController review, PhotoTextures/VertexColorBaker and reconstruction scripts, reference platform build/dependency audit, actual auto selection/quality/coverage implementation, matched-camera rendering, hardware calibration/performance acceptance. This note does not mark those features complete.

## 18 December follow-up — spatial coverage and measurement safeguards

Re-read the public repository on its default branch. Source files reviewed (Git blob IDs for reproducibility):

- [CoverageEngine.swift](https://github.com/wesbos/3d-model-anything/blob/main/apps/house-capture/HouseCapture/CoverageEngine.swift) (`56b57fd9830b`)
- [CaptureController.swift](https://github.com/wesbos/3d-model-anything/blob/main/apps/house-capture/HouseCapture/CaptureController.swift) (`f6ceaec6c28a`)
- [VertexColorBaker.swift](https://github.com/wesbos/3d-model-anything/blob/main/apps/house-capture/HouseCapture/VertexColorBaker.swift) (`06b51e1133c3`)
- [PhotoTextures.swift](https://github.com/wesbos/3d-model-anything/blob/main/apps/house-capture/HouseCapture/PhotoTextures.swift) (`8d24befe5695`)
- [house_to_rooms.py](https://github.com/wesbos/3d-model-anything/blob/main/.agents/skills/scan-to-threejs/scripts/house_to_rooms.py) (`18aeca24faa5`)
- [bundle_to_room.py](https://github.com/wesbos/3d-model-anything/blob/main/.agents/skills/scan-to-threejs/scripts/bundle_to_room.py) (`c99de47f927e`)
- [prepare_photos.py](https://github.com/wesbos/3d-model-anything/blob/main/.agents/skills/scan-to-threejs/scripts/prepare_photos.py) (`098b662dbc81`)

### Applied to dWalkScan

The reference tests projected surface visibility, angle, detail, exposure motion and occlusion for photography. Its texture assignment checks multiple points on a triangle. We adapted the visibility principle to the existing passive AR depth review. Native RoomPlan retains session ownership, guidance, furniture recognition and one Finish. No reference source, models, images or third-party dependencies were imported.

Long edges can now be reviewed progressively in up to eight sections, with a target span of 0.75 m. Each section needs both ends and its midpoint inside the viewport with high-confidence agreeing depth from two distinct viewpoints. Completed sections skip redundant depth reads. At most 17 depth projections per edge per evaluated frame, with the existing 4 Hz steady-state cadence. Geometry drift invalidates old observations. Room changes and removed edges discard stale state. These are transient review criteria. Sampling can still miss small obstructions. This neither refines RoomPlan endpoints nor certifies measured accuracy. Measure latency, thermal cost, missed edges and false readiness on a physical phone.

### Next improvements in priority order

1. **Wall evidence.** Compare independent transverse observations of finished faces with visible jamb returns and laser or tape checks in the same coordinate system. Exclude trim, skirting and window frames. Retain conflicts and unknowns. No structural-core inference. House raw depth collection and persistence remain approval-gated.
2. **Placement.** The reference composes session, zone and house transforms and rejects unaligned sessions. Validate surveyed control points, transform direction, room identity and out-of-sample residuals before combining separately captured material. Apply a single accepted placement consistently to geometry, cameras and annotations. Preserve original and undoable revisions.
3. **Photos.** Rank optional reconstruction frames by predicted motion during exposure, coverage gain and thermal budget. Protect deliberate photographs. Treat missing depth as unknown visibility. Test calibrated sensor-to-display reprojection for rotated JPEGs before adding matched-camera overlay comparisons.
4. **Visual reconstruction.** Use depth-based occlusion checks, corner and center visibility, bounded texture crops and an explicit fallback for unobserved faces. Check silhouettes against multiple held-out photographs. Visual completion must never modify wall thickness, openings, quantities or accepted export geometry.

The upstream [reconstruction workflow](https://github.com/wesbos/3d-model-anything/blob/main/.agents/skills/scan-to-threejs/SKILL.md) is a reference for visual review. A photo match cannot substitute for physical measurement.
