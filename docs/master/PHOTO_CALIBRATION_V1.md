# Survey photo calibration v1 — 12 December 2026

Authorized by master section 5 (versioned backward-compatible calibrated photos).

Extend the existing SurveyPhoto JSON object with optional calibration. No new package, journal or ARSession. Existing required fields and JPEG paths stay unchanged. Calibration describes the encoded **sensor pixel buffer**, not EXIF-rotated display pixels: original pixel dimensions, encoded pixel dimensions, original column-major 3x3 intrinsics, scaled encoded intrinsics and JPEG EXIF orientation (1–8). Existing pose remains camera-to-capture-world, right-handed Y-up/metres, optical forward -Z. Existing displayPose remains separate. No capture-to-project registration is invented.

New records validate version, bounded dimensions, positive focal lengths, homogeneous camera matrix and orientation; scaling must match actual encoded width/height independently. Projection returns sensor image pixels; a separate EXIF mapping returns displayed pixels. Resizing does not rotate intrinsics. No lens-distortion correction or physical accuracy claim.

Legacy objects without calibration decode as nil and re-encode without calibration. No existing files are rewritten on read. New capture metadata comes from the same ARFrame used to encode the JPEG. Unknown future calibration versions fail explicitly rather than being misinterpreted; malformed calibration is not downgraded silently. Older existing app versions ignore the optional key, but rewriting there can lose calibration; original packages must be retained for rollback. User survey photos remain deliberate captures; automatic reconstruction keyframe selection is a separate task.

Tests: legacy decoding, exact round-trip, resized projection, EXIF rotations/mirrors, off-centre pixels, invalid dimensions/matrix/version/orientation, and preservation of original camera/display poses. Physical camera alignment and full-resolution image-to-depth synchronization still require device verification.

Implementation: SurveyPhoto.swift, HouseSurveyPhotoCapture.swift and TechnicalRoomKeyframeCollector.swift. Deliberate House photo capture writes this metadata; New Technik keyframes now explicitly retain the same calibration and validate it against paired depth; historical keyframes remain nil. Physical orientation/synchronization still requires device acceptance. Existing gallery rendering is unchanged. Mac focused 19 checks passed; see PROGRESS.md for final simulator/checkpoint results.

## Technik extension — same v1 optical contract

TechnicalCaptureKeyframe gains optional calibration with the same representation. New collector records must use matching frame timestamp, pose, intrinsics and source pixel resolution from the paired depth snapshot. Validation cross-checks calibration against depth and encoded dimensions. Existing keyframes remain nil; no orientation is inferred for historical JPEGs. SurveyPhotoStore forwards explicit calibration into gallery/export photo records, retaining source pose separately from registered display pose. Existing journal/package layout and photo budgets remain; no new file or depth copying. Older-version rewriting may drop the optional metadata, so retain original packages.
