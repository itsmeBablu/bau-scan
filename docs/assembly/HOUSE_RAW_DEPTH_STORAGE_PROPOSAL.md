# House raw-depth evidence — implementation proposal

13 December 2026. **Proposed; persistence and live sampling not yet approved or implemented.**

## Purpose and authority

P0 measurement-first requirements call for retained raw LiDAR depth, confidence, calibrated images and tracking evidence. HouseSurveyPhotoCapture currently preserves calibrated deliberate photographs, whereas TechnicalDepthSnapshot / TechnicalCaptureKeyframe already represent paired Technik evidence. House lacks a retained raw-depth route. Reusing the existing optical/projection models avoids another depth engine. This proposal is a new optional package companion contract; the master plan's Authority and change policy requires documenting migration/rollback and obtaining approval before this storage change.

## Acquisition

Use only RoomPlan's existing ARSession/currentFrame. Never replace its delegate, create another session, restart configuration, change native coaching/furniture recognition or condition Finish on evidence availability. Sampling is serial and at most one frame is being copied/encoded/written. Do not retain ARFrame/CVPixelBuffer references after bounded copying completes.

Retain raw `sceneDepth` with its paired confidence map, source camera intrinsics, pixel resolutions, camera-to-capture-world transform, timestamp, capture-session identity and CaptureFrameEvidence. Do not label temporally smoothed depth as raw. Each paired JPEG is generated from that exact ARFrame through TechnicalRoomKeyframeCollector with its existing calibration and EXIF contract. Missing depth/confidence/normal tracking means no refinement-qualified sample; capture and saving still work. Absence and dropped samples must be reported honestly.

Initial collection uses conservative viewpoint novelty and rate limits, not walking-loop/green status. Capture identity is provenance, not independent registration. No automatic surface masks, furniture exclusions or physical accuracy are claimed. Thermal serious/critical, memory pressure, lifecycle exit and cancellation stop optional sampling without blocking RoomPlan finalization.

## Version 1 companion layout

Under the existing House package:

- `capture-depth/index.json`: version 1; package/capture identity; coordinate convention; bounded frame descriptors; dropped count and explicit stop reason; retention budget and completeness status.
- `capture-depth/frames/<UUID>.json`: existing TechnicalCaptureKeyframe optical/depth/evidence values with JPEG bytes omitted; raw depth remains native pixel order in metres, invalid samples nil and confidence unchanged. Frame descriptor includes raw/smoothed provenance fixed to raw for v1. Explicit encoded-byte limits apply before decoding.
- `capture-depth/images/<UUID>.jpg`: exact paired reconstruction image, distinct from deliberate survey photos/gallery assets.

Index descriptors contain frame identity, relative paths, encoded byte lengths and SHA-256 for both payloads. Validate IDs, same capture identity, unique (captureID,timestamp), timestamp/pose/intrinsics agreement, lengths/hashes and existing keyframe validation before making a frame available. No absolute paths, traversal, symlinks or unbounded allocation. Never infer unavailable metadata for older records.

Budgets: at most 512 retained frames, 4 MiB per JPEG, 8 MiB per frame JSON, 256 MiB total encoded evidence per House capture, plus one in-flight frame. These are storage/scheduling limits, not accuracy thresholds or proof of photographic coverage. Stop acquiring at the budget; retain all committed evidence rather than evict it silently. This is a bounded first acquisition route; representative whole-house coverage and device throughput must be measured before claiming sufficiency.

## Crash safety, recovery and package transfer

Stage and validate each frame/image, then atomically publish its index entry. Orphan staging files never become evidence. Use the existing ScanSessionStore journal mechanism for draft retention and resume recovery; do not broaden its global byte limits. Finish copies committed evidence to a staged House companion and publishes the index last. Optional evidence failure remains visible and must not turn a valid RoomPlan scan into an unsavable scan. Preserve draft evidence on failed finalization. Retry must be idempotent by frame ID/content hash.

Include the optional companion in existing private project/package transfer and iCloud coordination paths with the same bounded validation. Validate the entire incoming companion before replacing destination data; on conflict, preserve original packages. No upload, cloud processing or new service is authorized. Reconstruction images must not unexpectedly appear as user survey photos.

## Migration and rollback

No rewriting of original RoomPlan structure, USDZ, deliberate photos, measurements, accepted revisions or existing journals. A package without the companion retains existing behavior and explicitly has no retained raw House depth. Unknown future versions are reported as unsupported and left untouched; malformed companions are quarantined from refinement while the original scan remains accessible. Older clients may ignore/drop optional files when rewriting/exporting, so retain original packages and document this limitation. Reverting the app code leaves companion files intact; removal is only through an explicitly requested package/data deletion.

## Consumer and measurement boundary

Expose lazy validated frames to RegisteredDepthPlaneRefinement. Existing reviewed masks and explicit registrations remain required. Do not mark the same native capture ID as an independently verified alignment, use depth residuals as physical uncertainty, or turn a plane-to-plane gap into verified thickness without shared-wall/reveal support. Original/refined/accepted engineering geometry remain separate. No automatic layout mutation or measurement override is part of this proposal.

## Required checks before enabling

1. Synthetic round-trip preserves depth/confidence/calibration/image bytes; legacy missing companion works without rewriting originals.
2. Reject corrupt hash/length, wrong timestamp/pose, duplicate observation under new UUID, future version, invalid confidence, traversal/symlink and oversized payload before loading it for refinement.
3. Interrupted write, failed finalization, retry, reopen and private package transfer retain valid originals and committed evidence; stale index never publishes incomplete frames.
4. Budget/cancellation/thermal/memory tests prove bounded work and no stalled Finish. New reconstruction evidence stays outside deliberate photo gallery.
5. Physical iPhone: continuous Finish-once RoomPlan/native coaching/furniture unchanged; retained depth and JPEG actually synchronized and oriented; optional failure still saves scan; draft survives interruption. Physical live-sampling approval/device gate must pass before default enablement.
6. No measurement accuracy, thickness accuracy or full-goal completion claim without separate independent physical references and acceptance results.

## Requested approval

Approve implementing this optional v1 companion, draft/transfer preservation and tests, with live collection kept behind its physical-device acceptance gate. No dependencies, network upload or automatic geometry application are included.
