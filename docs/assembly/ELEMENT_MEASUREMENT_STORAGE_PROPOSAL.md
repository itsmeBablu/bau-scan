# Saved re-measurement and typed overrides — approval proposal

Status: user explicitly approved implementation as specified on 10 December 2026.
Implementation is in progress; approval is not evidence of completion or physical
acceptance. Supplements Phase 9.1; does not replace the whole-house goal. The
approved notes/status companion remains intact.

## Concrete storage boundary

New independent project file: `element-measurements.json`, schemaVersion 1.
Native Room/House/Technical Room formats and `element-reviews.json` stay unchanged.
Absent file means no measurements. Unsupported versions are rejected and retained.
No external dependency, upload, new capture session restart or automatic geometry edit.

Document fields: schemaVersion, projectID, revision, snapshots, sessions,
observations. Snapshots reuse the existing ElementReview.Snapshot representation
(UUID, floor UUID, exact saved FloorPlan). Max 100 snapshots, 100 sessions,
2,000 observations, 16 MiB encoded. Duplicate IDs and non-finite/out-of-bounds
values reject the write. Writes use the existing coordinated/staged backup flow
and expected-revision conflict detection. Corrupt originals are preserved.

Session fields: UUID, createdAt, alignment state (unbound/confirmedRigid), optional
snapshotID, explicit saved-room feature correspondences, rigid transform and
maximum registration residual. Correspondences retain both measurement-session
and saved-room coordinates. Validate proper rigid pose from at least three
non-collinear, adequately spread 3D matches; no scaling/reflection. Alignment is
invalidated by tracking loss, interrupted/restarted sessions or changed snapshot.
Normal tracking alone never establishes alignment. Accuracy stays unknown.

Observation fields: UUID/date, sessionID (absent for entered laser/manual values),
optional snapshotID/roomID/elementID, quantity, metres, source (laser/manual/tap),
method, repeats, raw hit evidence, optional accuracyMm (must remain nil),
deviceValidationPending true, and unresolved association reason where applicable.
Quantities initially: wall length, opening width/height/sill height and clear
ceiling height. A wall-height surrogate cannot be recorded as clear ceiling height.
Up to 20 repeats; retain each value, method and hit pair rather than only an average.
A raw hit retains position, optional observed normal, depth/plane method, frame
identity/time, tracking state and freshness. A normal is not invented if unavailable.

Tap hits require a fresh frame and stable tracking at capture; stale/invalid hits
are rejected. After scan Finish, measurement uses a separately owned, explicitly
started session. It cannot run/reconfigure the RoomPlan session. Unverified
alignment may save an unbound observation only, never a saved-element binding.
Mapping uses exact snapshot and element IDs or explicit reviewed correspondence;
never name, array position or nearest geometry alone. Changed geometry leaves a
historical/unresolved observation, not an automatically reassigned measurement.

## Accepted typed override boundary

Wall lengths continue to use existing FieldWallLength and its lock precedence.
Other quantities need an additive optional `elementDimensionOverrides` array in
ProjectLayoutRevision.Floor. Each entry retains UUID/date, measurement-document
observation ID, exact saved target identity/snapshot, quantity, metres, source,
method, lock and unknown accuracy. Maximum 2,000 entries. No accepted value is
stored solely in a free-text note, nor is a doorway ID reused as a wall ID.

Recording an observation does not add an override. The user must explicitly
choose it, preview its geometric effect, Apply to a draft and Accept the revision.
A conflicting locked value requires an explicit reviewed choice. All affected
hosts, openings, room boundaries and other locks must validate; otherwise no
change is published. Measurements that cannot safely drive geometry remain
observations. Undo restores the previous layout revision and retains observation
history. Original scans, furniture and media are never rewritten.

## Transfer and compatibility

Include the optional independent file in project AirDrop/ZIP with sender bytes
unchanged. Validate paths, project IDs, counts, snapshot/source identity and all
references before publishing recipient assets. Localize source references with
the existing collision checks. Missing associated data stays visibly unresolved.
Older versions may omit the new companion on re-export and may drop optional
layout fields on resave; document this limitation in export metadata/readme.
No claim of lossless editing through old app versions.

## Implementation and acceptance after approval

1. Foundation types/validation and compatibility fixtures; no UI writes yet.
2. Coordinated storage/recovery, corrupt preservation, stale writes and validated
   transfer/localization on Mac and iOS. Never accept malformed partial imports.
3. Typed laser/manual observation entry; reuse wall locks and add explicit
   preview/Apply/Accept/Undo for supported opening/ceiling overrides.
4. Separately owned tap-session alignment and raw-hit capture. Physical alignment,
   interruption, repeat/laser comparisons, camera release and gesture ownership
   remain gates. No physical accuracy inferred from synthetic residuals.
5. Reopen/Undo and two-device AirDrop with historical/unbound mappings; verify
   native source-package bytes and all media remain unchanged.

Approval requested for this specific independent file, typed optional derived
layout overlay, mapping and transfer behavior. No approval is inferred from silence.
