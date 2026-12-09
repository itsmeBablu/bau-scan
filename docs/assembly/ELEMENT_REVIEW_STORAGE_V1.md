# Element review companion — schema 1

User explicitly approved separate review storage and mapping after approving 9.1.
Implementation is local, **unbuilt/unrun on Apple**, device validation pending.

Path: `Documents/Projects/<project UUID>/element-reviews.json`. Existing native
packages, layout revisions and Technical Room v1 are unchanged. This first
increment stores notes/status and references only, not re-measurement evidence
or accepted geometric overrides. FieldWallLength remains in its existing layout
journal; no value is copied from a review event into geometry.

## Data

- `schemaVersion: 1`, `projectID`, monotonic `revision` for stale-write detection.
- `snapshots`: UUID, floor UUID and the complete saved room observation. Identical
  room/floor snapshots are reused across events. Historical snapshots are retained.
- `events`: UUID/time, snapshot/room/optional element IDs, source capture ID and
  project source references, review status, plain-text note and existing-note UUID
  references. `unresolvedSourceIDs` can retain unmapped IDs without accepting them.
- Status is `noted`, `needsMeasurement` or `reviewedByUser`. The last is a user's
  review action, never a certification of accuracy, compliance or completeness.
- `method: savedSnapshotExactID`, `accuracyMm: null`/absent (Codable optional),
  `deviceValidationPending: true`. No default accuracy is introduced.

The current UI saves text/status and explicitly selected existing project-note
references. A searchable picker shows up to 100 matching notes from the floor's
source scans and caps selection at 100. New links must exist in the same project
and belong to one of those sources. Unknown/duplicate/wrong-source links reject
the write. Linked notes show their current text, not an immutable text snapshot;
history retains the UUID if a note becomes unavailable. No note position or
dimension becomes verified by linking. Original notes/audio are not edited.
Measurement quantities, raw tap hits, repeats and alignment
observations will need an additive optional extension and their own tests before
the re-measure action is enabled. No fake measurement is recorded as a note.

## Mapping and recovery

An association is usable for display only if the stored snapshot, floor ID,
unique room ID, room geometry/metadata and source references match the current
room exactly. The referenced element must occur exactly once in the saved room.
Changes, duplicate IDs, unmatched live IDs or removed rooms fail closed as
historical/unresolved. This conservative implementation does not perform retained
source-ID remapping or offer geometric/manual correspondence yet. It never uses
room names, array order or a nearest wall to bind a measurement. Reopening unchanged
data restores exact associations; Undo restoring the same snapshot can do likewise.

Absent file means an empty document at revision 0; no migration writes occur.
Unsupported versions, oversized data, dangling references and invalid metadata
are rejected with original bytes preserved. Additive optional evolution is the
intended future policy; changing required fields/version requires review.

Writes are coordinated, staged beside the destination, bounded to 16 MiB and
published through PackageReplacement's rename/rollback. Existing conflicting
backups block replacement. Backup-only interruption restores the retained copy.
Caps: 100 snapshots, 2,000 events, 16,000 UTF-8 bytes per note, bounded per-room
geometry. Storage-full/corrupt/conflict errors are shown, never treated as success.
Review events are append-only in this increment. Layout measurement Undo stays
in the existing accepted-revision journal; review history does not disappear.

Rollback: retain/restore the companion backup, or remove its derived association
in a future reviewed tool. Removing the companion does not alter source scans,
media or accepted layout values. Keep a copy before manual rollback.

Project-transfer inclusion and receiver source-reference localization are now
implemented locally in `ElementReviewTransfer`, **unbuilt/unrun**. The existing
project-owned payload and manifest version are retained; native packages are not
edited. Validated review data is staged separately and source references become
local only in the transfer copy. Snapshot/event UUIDs, notes/status and revision
are retained. Missing source packages add unresolved source IDs; their history is
kept without asserting a usable association. Historical cloud/local identities
that collapse onto one receiver reference reject the export rather than merge.
Existing backup conflicts reject export. A final source-document comparison
rejects concurrent edits instead of publishing an outdated review snapshot.
The receiver validates the companion before publishing project assets. Transfer
inventory hashes and recovery journal cover it like other project-owned files.
Older apps may omit it on re-export; the sender must retain their original copy.
Physical AirDrop delivery and opening on a second device remain **unverified**.

## Tests and manual checks

`ElementReviewStoreTests` adds five unrun Swift tests: absent-file/round-trip and
snapshot reuse, stale/backup-conflict preservation, backup-only recovery and
unknown/corrupt-file preservation, changed/ambiguous/unresolved association checks.
The fifth covers note-reference round-trip, original note retention and rejection
of unknown, duplicate or wrong-source links without replacing the saved review.
Run in both schemes. No test passes are claimed on Windows.

`ElementReviewTransferTests` adds three unrun tests for localization/preserved
identity/missing source, historical cloud/local identity collision, and concurrent
write detection. Two new `ProjectTransferTests` exercise full project transfer
with source/layout/review associations and native-package byte preservation, and
malformed-companion rejection before publication despite a matching inventory.

On iPhone/Mac: save a note/status, reopen, change a wall and confirm the old note
is historical, restore/Undo and confirm no measurement changed, kill during a
companion write and check recovery, provoke a stale writer and keep both versions.
Check project-layout note history remains accessible when its flag disappears.
Also test final scan save/review/Done with continuous house capture, photos,
voice notes and radiator sampling. Capture-derived data: **device validation pending**.
