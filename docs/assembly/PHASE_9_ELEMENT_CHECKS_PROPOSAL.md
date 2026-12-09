# Phase 9 — Element checks and re-measure

Status: **proposal only; implementation not approved or started**.
User amendment, 9 December 2026: this replaces any earlier Phase 9. The rest of
the architectural assembly goal remains intact. Delivery order is 9.1 → 9.2 →
device testing → 9.3. Stop after this proposal for user review.

## Invariants

- Continuous House capture still has one Finish. Review never forces Room Done
  between rooms, starts another capture automatically or modifies original scans.
- Room/House/Technical Room package formats and Technical Room v1 stay unchanged.
- A flag is a request to check evidence, not proof of an error or failed standard.
  No geometry, opening category, room split, thickness or scale changes automatically.
- Existing locked measurement precedence and explicit Preview/Apply/Accept/Undo
  remain authoritative. Registration residual is not physical measurement accuracy.
- Unknown accuracy stays nil/null. No DIN, survey-grade or sub-centimetre claim.
- No session reconfiguration by hints, selection, tap tools or passive observers.
  New Domain code uses Foundation only; no new dependencies.

## Current code findings

1. `ScanView.saveState` saves the completed native package, project metadata and
   derived proposal before dismissing. `.roomSaved` is the optional Room Done
   state; it currently pauses radiator observation without presenting element review.
   A post-save review route must be added after successful writes, not inserted as
   a prerequisite to durability. Failed saves retain the existing retry flow.
2. `CapturedRoomAdapter.surface` copies Apple's UUID/confidence/parent ID into
   ScanSurface. FloorPlanBuilder carries wall IDs into Wall. RoomRegionBuilder,
   whole-house assembly, accepted edits and shared wall resolution still require
   explicit source-to-derived correspondence; display names/array indices are not IDs.
3. PlanBoundaryReview, RegistrationQuality, SharedOpeningReview and
   LayoutMeasurementResolution already supply part of the checks. Reuse them.
   Existing RoomReviewReadiness/capture-review-evidence tracks coverage separately.
4. FieldWallLength stores wall ID, entered metres, tolerance and lock. It is not a
   generic door-width/window-height/ceiling-height model. Do not overload its wall
   ID with another element category or silently resize a door through that editor.
5. CaptureSurfacePoint supports centre/tapped depth/plane hits, but a stale frame
   after a stopped session is not a valid new measurement. CapturePins already
   owns pin selection/placement; existing voice/photo controls must keep priority.
6. ScanRelocalizationProbe explicitly treats normal tracking as only a candidate,
   not proof that a resumed world agrees with the saved room. Reuse that rule.

## 9.1 — Post-room review first

### Entry and navigation

- Save first, then offer a nonblocking **Review elements** screen for the saved
  room. Also expose it when reopening that room/layout; dismissal never loses data.
- For a continuous one-Finish house, present the completed rooms as a review list
  after final save. Do not stop capture or force review at inferred room boundaries.
- Optional Room Done may offer review of that completed checkpoint, with Continue
  scanning still explicit. Live-to-final identity remains preliminary until mapped.
- Selecting a flag opens the existing 2D plan focused/highlighted on its saved
  element. Show value/unit, category, confidence, source/method, accuracy unknown,
  why flagged, and whether the target is source evidence or an accepted revision.

### Flag engine: read-only, deterministic, bounded

Proposed `ElementCheckSettings` and `ElementCheckEngine` in Domain/Assembly;
`ElementCheckReviewView` is a thin SwiftUI adapter. Flags are computed from the
saved snapshot and retained registration evidence, not persisted as truth.

| Flag | Evidence / action |
|---|---|
| Unclosed/unsupported boundary | Existing boundary support plus an explicit unmatched-endpoint check; identify gaps. Sparse captured floor evidence is kept distinct from wall-derived guesses. |
| Low confidence | Original saved surface confidence. Missing confidence is unknown, not high. |
| Implausible opening dimensions | Named configurable width/height/sill ranges; retain RoomPlan's door/window/opening category. |
| Ceiling dimensions need checking | Use observed ceiling evidence where available. A wall-height range or knee wall is labelled a surrogate, not silently treated as a measured ceiling. |
| Possible merged room | Supported separation evidence/section disagreement; never room area or a generic name alone. Reuse split proposals and require review. |
| Large/weak registration residual | Existing RMS/max and redundancy diagnostics. Missing independent registration is explicit; a low residual never establishes physical accuracy. |

Initial **review-only range proposals**, to be confirmed on the benchmark:
door width 0.40–2.50 m, door height 1.80–3.20 m; window width 0.20–5.00 m,
window height 0.20–3.00 m; observed clear ceiling height 1.80–5.00 m.
Outside a range means “check”, not invalid/rejected. Historic buildings, double
doors, attic slopes and unusual openings legitimately exceed these ranges.
Re-use the current 0.05 m residual warning / 0.10 m rejection defaults. Thresholds
have names and boundary tests; they are not accuracy limits or German standards.
First implementation can keep range edits session-local. Persistent per-project
profiles would be included in the separate persistence approval below.

### Actions and precedence

- **Enter laser value:** wall length reuses WallMeasurementEditor/FieldWallLength.
  A competing value cannot replace a lock silently. Recording a value does not
  automatically move an endpoint; correction remains Preview/Apply. Laser values
  for opening width/height and ceiling height need a separate approved typed
  observation overlay; do not pretend FieldWallLength already supports them.
- **Tap re-measure:** enter an explicit measurement flow only with a fresh frame
  and verified alignment to this saved room. After capture is stopped, require an
  independently owned measurement session plus alignment checkpoints; do not
  restart/reconfigure the capture session. If alignment is unverified, store only
  an unbound observation for review. Keep raw hit positions/normals, method and
  repeats; unknown accuracy remains null. Geometry is unchanged until accepted.
- **Add note:** reuse the existing independent notes store and retain an element
  reference when approved; do not duplicate audio/photo payloads in review data.
- **Rescan room:** start a new room observation after explicit user action; retain
  the old package and registration/history. Re-register/choose observation through
  existing assembly. Do not imply RoomPlan can replace just one wall on command.

## 9.2 — Bounded live hints second

- Reuse the app-owned architectural overlay. Consume one immutable, bounded
  low-confidence hint snapshot, proposed maximum 1 Hz / 512 candidate surfaces.
  These are scheduling budgets, not evidence thresholds; tune only after profiling.
- No numeric cards, per-frame SwiftUI state updates, repeated hit tests or geometry
  rebuilding. Rendering may draw the cached snapshot at display rate.
- Keep the active orange/green rule: incomplete capture stays orange. Use line
  weight/dash/focus and one short instruction for a low-confidence surface; do
  not introduce conflicting independent “green means measured” element colours.
- Tracking loss, stale IDs, truncation or changed geometry invalidates the hint.
  No call to ARSession.run or RoomCaptureSession.run from this path.

## 9.3 — Inspect mode last

Only after device validation of 9.1 and 9.2, with a separate user review gate.

- An explicit Inspect button changes tap intent; off by default. Values say
  **Preliminary** until final capture and source-ID mapping finish.
- Hit-test only on the tap, against a bounded ScanInput snapshot. Reuse the
  current surface-hit adapter; ambiguous hits show a choice, not a guessed binding.
- Pin placement and Inspect are mutually exclusive. Pin mode keeps its current
  gesture owner; photo buttons and hold-to-record retain their touch regions and
  gesture priority. No recognizer is added to the microphone control.
- Double-tap is optional later, never the only accessible route. No background
  hit-testing or numeric cards appear during ordinary scanning.

## 9.4 — Facts and persistence proposal (subsequently approved)

Decision update: user approved 9.1 implementation and then explicitly approved
the separate review storage and mapping. The initial notes/status implementation
is documented in `ELEMENT_REVIEW_STORAGE_V1.md` and status section 24. This file
retains the proposal scope; it is not evidence that all proposed actions are done.

Public API review on 9 December:

- The inspected RoomCaptureSession API exposes session run/stop and coaching,
  with no selective-surface-rescan entry point. Asking the user to revisit a wall
  is guidance; it is not an API command to rescan/replace that one surface.
  [Apple RoomCaptureSession](https://developer.apple.com/documentation/roomplan/roomcapturesession).
- Apple's surface identifier reference describes an assigned UUID. It does not
  establish a cross-merge/finalization persistence guarantee. Delegate callbacks
  include surface additions/removals and dimension/transform changes. Treat IDs
  as snapshot identities until verified; actual ID changes during merges in this
  app are **device validation pending**, not an observed fact from this review.
  [Surface identifier](https://developer.apple.com/documentation/roomplan/capturedroom/surface/identifier),
  [Session delegate](https://developer.apple.com/documentation/roomplan/roomcapturesessiondelegate).

Proposed independent file: `Documents/Projects/<projectID>/element-reviews.json`.
No native-package additions and no Technical Room v1 changes. New versioned data
would contain review-event UUID, source reference/capture ID, saved room/element
IDs, snapshot/revision identity, unresolved source IDs, mapping method/state,
manual observations and references to existing notes. Measurement records retain
value/unit/source/method/raw hit evidence/repeats/alignment evidence and null
accuracy. Flags remain recomputable; no persisted “verified” boolean from a hint.

Mapping precedence: exact retained ID in the final snapshot → retained source IDs
from an existing derived element → unique geometry/category/host correspondence
offered for manual confirmation → unresolved. Never bind by name, array position
or nearest surface alone. Ambiguous/live-removed IDs stay visible as unbound;
interruption/recovery must not silently attach a measurement to a different wall.

Before writing this file or adding an accepted measurement overlay:

1. Obtain explicit approval for this specific schema/mapping design. Earlier
   field-placement provenance approval does **not** cover Phase 9 storage.
2. Document schemaVersion 1, absent-file = empty reviews (identity migration),
   additive optional evolution and rejection of unknown unsupported versions.
3. Use bounded/coordinated staged writes with recoverable backup; preserve the
   existing file on failure/conflict. Never write into source scans.
4. Backup/recovery, legacy absent-file, source mapping, stale-write and corruption
   tests on both schemes. Undo an accepted value through the existing revision
   journal; retain observation history. Rollback removes the derived association
   or restores the previous journal without deleting original captures/media.
5. Propose AirDrop inclusion/receiver localization of this independent file; old
   app versions may omit the new data on re-export. Document that limitation.

## 9.5 — Planned verification and gates

| Stage | Required checks before advancing |
|---|---|
| 9.1 | Synthetic plausibility boundaries, deterministic flag generation, saved-ID mapping/ambiguity, action routing, locked precedence, old packages unchanged, notes/observations and accepted values after interruption/recovery; both full Xcode schemes on exact revision. |
| 9.2 | Snapshot throttling/caps, stale-ID/tracking invalidation and no session reconfiguration; physical false positives/negatives and performance. |
| 9.3 | Synthetic tap-only ScanInput selection, ambiguous/no hit, preliminary status, gesture-owner tests; device validation of pin/photo/hold-record coexistence. |

Device checklist: count useful flags, false positives and missed problems; compare
tap re-measurements against laser references and report signed/absolute error and
repeat spread; test interruptions/alignment recovery; test all gesture conflicts;
record FPS/frame-time, memory and thermal state through a 10-minute baseline and
enabled scan. “Unchanged frame rate” needs repeated comparable runs within their
observed variation, not a claim from a throttle constant. No default accuracy is
filled from results on one room/device.

## Files anticipated after approval (not created/modified for this proposal)

- Domain/Assembly: ElementCheckSettings, ElementCheckEngine, saved-element
  reference/mapping and typed measurement-observation definitions.
- UI/Projects: ElementCheckReviewView; reuse Plan2DView and WallMeasurementEditor.
- Scan: post-save routing in ScanView; later bounded hint adapter/overlay; later
  explicit Inspect routing using CaptureSurfacePoint/CapturePins interfaces.
- Storage: independent ElementReviewStore with revision/backup/conflict policy.
- Tests: flag/range/mapping/action/precedence/recovery/tap-selection fixtures.
- Resources/Localizable.xcstrings: EN/DE review/hint strings; existing design tokens.

No implementation, new schema, AR lifecycle change, tests or device run is claimed
by this proposal. **Report and stop for review.**
