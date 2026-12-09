# v3 comparison and adoption — 9 December 2026

The user supplied the v3 stitching/quality/thickness/structural-elements brief
and asked to compare it with the active goal, include improvements and **keep
running that goal**. This document supplements ORIGINAL_GOAL.md; it does not
replace it or declare any implementation verified.

## What improves the active goal

| v3 addition | Decision / current evidence |
|---|---|
| RMS/max registration residuals, weak two-point evidence and correspondence count | Adopt. Derive from existing matches; no schema change. RegistrationQuality now supplies preview and per-room report diagnostics. Residuals are correspondence agreement, never physical accuracy. |
| Well-spread redundant matches | Adopt. Test spread in both coordinate sets independent of selection order. Two points and collinear points stay weak. Existing rigid solver remains; no scaling. |
| Named warning/rejection/thickness thresholds | Adopt in derived registration diagnostics: 5/10/3 cm respectively. These are review gates, not declared scanner accuracy. Existing solver rejection remains 10 cm. No override above it is added. |
| Continuous-house doorway comparisons and field-length residuals | Add to the active backlog; original scans must not be changed. Field lengths already have conflict diagnostics; a scale ratio is diagnostic only. |
| Stray fragments distinguished from closed structural loops | Adopt as a review proposal, preserving short returns, niches, real small rooms and opening hosts. No blanket short-wall deletion. Automatic hiding requires a reversible design and tests first. |
| Structural candidates always confirmable; no sensor accuracy from geometry | Adopt. Keep existing ArchitecturalFeature. Pilaster enum changes, repeat measurements and new stored confidence/sample fields require a compatibility proposal and approval. |
| Explicit reasons when thickness is unknown; provenance everywhere | Adopt. SharedWallEstimator now supplies reason/sample/MAD review diagnostics; stored schema unchanged. Existing editor runs review on a worker and rejects stale Apply/lock conflicts. No silent German preset/default change or preset-based measurement. |
| Privacy, general synthetic benchmarks, exact-SHA validation | Adopt. Private scan ZIPs and extracted evidence stay outside version control. An export mismatch is not a measured physical error. No phase verified without exact-revision logs. |

## What remains from the broader active goal

Continuous Finish-once capture, reversible room/floor assembly, shared-wall
thickness, stairs/landings/voids, attic/dormer/roof-window evidence, accepted-revision
PDF/DXF/OBJ/USD/IFC/JSON and project sharing remain required. v3 does not replace
these with a smaller scan-quality-only task. No genuine DWG writer is available;
DXF stays explicit. A true DWG reader test is not fabricated.

## Conflicts resolved or kept explicit

- v3 describes a clean `main`/`codex/scan-accuracy` task at 4c1826f. Actual local
  work is uncommitted on `codex/assembly-completion-20261209`, based on that SHA.
  The user's explicit request is to continue this existing goal. Do not discard
  or duplicate it into a parallel alignment implementation. Do not push main.
- v3 says stop at Phase G and after each phase. The user explicitly asks to keep
  this goal running; continue local implementation and concise reports. Mac/CI
  verification remains a release/acceptance gate, not a fictional local pass.
  No new push, PR or remote CI run is authorized by this comparison request.
- v3 proposes global joint fitting only after approval. The active goal already
  explicitly requested neighboring placements solved together and authorized its
  current review-only joint rigid solver. Keep it explicit Preview/Apply, never
  silently distribute drift or change clear local dimensions.
- v3's lifecycle description is stale for this dirty branch: the current local
  implementation uses RoomCaptureSession plus an app-owned ARView, not
  RoomCaptureView. This was needed for public orange/green presentation. It is a
  material integration change and remains device validation pending.
- v3 requires experimental reconstruction off by default. Local code now snapshots
  ArchitecturalCapturePolicy when creating the scanner, default false. Settings
  has an explicit experiment toggle for the next scan. Classification is requested
  only when opted in and supported, before RoomPlan starts; Settings cannot rerun
  a live session. Empty mesh proposals cannot establish a complete inventory.
  Baseline/experiment device performance and capture regression remain pending;
  this code gate does not prove availability or compatibility during RoomPlan.
- Persistent additions proposed by v3 are not approved merely by adopting better
  diagnostics: repeat-tap measurements, new enum cases, Wohnfläche, numbering
  fields, structural-candidate dismissal and schema/sample changes need a specific
  compatibility/migration/rollback proposal. Native package formats remain fixed.
  Exception approved on 9 December: optional derived-layout field placement
  provenance, documented in FIELD_PLACEMENT_PROVENANCE_PROPOSAL.md. This approval
  does not authorize unrelated v3 persistent additions.

## Reverified facts, not assumptions

- HouseWallSettings currently defaults exterior/interior to 0.10 m; no 0.365 m
  preset has been substituted. A bare opposing-face gap may supply a displayed
  thickness but is labelled assumed; independent registration is required before
  labelling it estimated from both rooms. See HouseWallGraph lines 132–158.
- SharedWallEstimator requires independent registrations, maximum residual at
  most 3 cm, 3° parallelism, 0.3 m overlap, 1 m shared height and nine candidate
  samples excluding opening proximity. Proposals additionally require redundant
  planar evidence. Joint placement currently invalidates reuse of old thickness
  registration evidence rather than relabelling it measured.
- The radiator preference is currently limited to `.house` in ScanCoordinator;
  no claim of single-room automatic detection or a trained MEP classifier.
- The four supplied export ZIPs have no native raw RoomPlan packages or field
  measurement table. Room names/areas or drawing differences cannot prove the
  v3 benchmark's noise, numbering causes, expected widths or physical room count.
- Existing green Node/Python audits do not build either Apple scheme. All local
  Swift additions remain UNBUILT/UNRUN. No CI URL exists for the dirty tree.

## Next actions within the active goal

The user's replacement Phase 9 is now included in this goal; see
`PHASE_9_ELEMENT_CHECKS_PROPOSAL.md`. It requires a proposal/review stop before
implementation, and its own persistence approval. Post-room checks precede live
hints; Inspect comes last after device testing. Continuous one-Finish is retained.

1. Finish nonpersistent registration/field-length/doorway diagnostics with tests.
2. Audit both thickness consumers and add consistency cases before new defaults.
3. Design reversible structural/stray proposals and the explicit capture experiment
   gate; avoid conflating coverage readiness with engineering accuracy.
4. Run both Apple schemes, independent readers and device checklist on the exact
   final revision; preserve failures and private benchmark evidence.

Optional Wohnfläche, radiator refinement, reveal-tap survey and reference-overlay
work remains approval-scoped. No DIN, survey-grade or universal accuracy claim.
