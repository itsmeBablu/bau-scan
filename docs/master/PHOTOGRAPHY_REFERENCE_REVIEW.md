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
