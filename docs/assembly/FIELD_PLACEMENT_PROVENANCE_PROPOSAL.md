# Field-thickness placement provenance — approval proposal

Status: user approved “Approve optional layout provenance” on 9 December 2026.
Implemented locally, UNBUILT/UNRUN on Apple. No native scan format changes.

A locked thickness that conflicts with two scanned faces cannot be made into a
clean solid simply by increasing the solid width: that invades clear room space.
An explicit placement preview can instead translate one independent source group
or one continuous-scan room while preserving local geometry. This is a field
constraint, **not** a match of identical observed features or independent proof of
registration accuracy. The transient ThicknessPlacementProposal computes this
preview and refuses branches in ownership, attached envelopes/features, competing
locks, nonparallel faces, excessive moves and newly introduced room overlap.

## Proposed additive derived-layout field

Add optional `fieldPlacementCorrections` to ProjectLayoutRevision.Floor only.
Each record contains stable ID; fixed/moving room IDs and wall IDs; moved room IDs;
before/after transforms; confirmed thickness and original gap; invalidated source
registration records; method `userConfirmedFieldThicknessPlacement`; source
`entered`; `accuracyMm: null`; device-validation-pending status. No new enum cases
in existing Codable types. No changes to roomscan, housescan, technicalroom or
TechnicalRoom v1; original scans and field locks stay untouched.

## Apply, compatibility, backup and rollback

1. Preview is transient. Apply requires the exact unchanged baseline and explicit
   choice of fixed/moving side. Never infer which room is wrong.
2. Save through the existing atomic ProjectLayoutStore accept/history journal.
   Keep the previous accepted revision and its full transforms/registrations for
   Undo. Verify backup/replacement recovery before any new write.
3. Absence of the optional field decodes as no correction. Add a legacy fixture
   round-trip, correction round-trip, stale-write rejection and Undo tests on both
   schemes. SchemaVersion stays 1 only if the optional extension is approved.
4. Remove moved-source registration records from the current evidence set and
   retain them in correction/history provenance; do not manufacture matching
   points to preserve a false residual. Unlocked thickness estimates affected by
   movement become assumed. Manual locks stay entered/locked. Re-registration is
   needed before those sources can establish independent measured thickness.
5. JSON/export reports expose the placement method and unknown accuracy. Existing
   older readers may ignore the optional metadata; document that editing/resaving
   with those versions loses this new provenance. Do not silently downgrade files
   or claim lossless old-editor round-trip.
6. Rollback uses Undo/previous accepted journal; never reverse-edit source packages.

The alternative was preview-only with no Apply/save. Approval was requested under
v3 hard rule 3: “No persistent schema change without:
proposal, additive-only optional fields, migration, backup, rollback, legacy-fixture
tests, and MY approval.” The design above proposes identity migration for absent
metadata and an explicit older-editor limitation; it does not claim that migration
or backup tests have passed. All new Swift remains unbuilt/unrun on Windows.

## Local implementation and validation still required

- Optional `fieldPlacementCorrections` is implemented in derived Floor only.
  Record contains before/after poses, rooms/walls, translation, field thickness,
  original gap, invalidated registrations and explicit method/unknown accuracy.
- UI: Project Adjust Plan → Wall measurements → Review shared-wall estimates →
  Preview field-thickness placement. Choose fixed and moving sides, Preview,
  Apply to draft, then Accept project layout. Undo uses the accepted journal.
- Shared faces currently need an observed gap of 0.01–0.50 m and an entered value
  of 0.02–0.50 m so the result remains within the existing wall graph's merge
  range. Nonparallel/tapered pairs, attached envelope/features and new room
  overlap are refused. This does not resolve every thickness-conflict case.
- ProjectLayoutStore stages file replacement with recoverable backup; an existing
  conflicting backup blocks writes while retaining both versions. Native package
  writers are unchanged.
- ThicknessPlacementTests includes six tests: a frozen synthetic legacy-v1
  fixture, local dimension preservation, registration/transfer provenance,
  accepted-journal round-trip/stale write/Undo, backup recovery/conflict protection,
  and rejection of competing locks/attachments/tampered provenance. All UNRUN.
  The frozen fixture is synthetic legacy-schema data, not a customer's old scan.
