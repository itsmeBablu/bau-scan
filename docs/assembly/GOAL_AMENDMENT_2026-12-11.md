# Product backlog added to the existing assembly goal — 11 December 2026

The user explicitly requested review and addition of the supplied product prompt
to the current running goal. It expands this same goal; it does not replace the
unfinished original assembly/export requirements or reset their acceptance gates.
The exact supplied text is retained in PRODUCT_BACKLOG_SOURCE_2026-12-11.txt.
This amendment resolves conflicts; the source is not an implementation report.

## Review and precedence

The prompt improves the goal through prioritized P0/P1/P2 work, portable engines,
typed commands, an explicit regression corpus, non-LiDAR drawing, migration tests,
and an optional local assistant. Those are adopted requirements, not claims that
the app currently has these capabilities. Its broad description must be reconciled
with the following established user requirements:

1. Keep the latest UI, native house scanner, separate Technik scan engine,
   furniture/coaching and continuous Finish-once capture. Per-room native
   observations may be separate units inside that continuous capture. Offer
   individual-room capture without requiring Next Room/Finish Room between rooms.
2. Keep the user's loop-completed green semantics and read-only double-tap
   inspection. LIVE_CAPTURE_REQUIREMENT.md remains authoritative. Do not restore
   the rejected custom renderer to satisfy a colour requirement that public native
   APIs have not been proven to expose. Green does not certify coverage/accuracy.
3. Optional snapping/strength settings operate on reviewable derived geometry.
   Keep real angles, niches, short returns, small rooms, pillars and hosted
   openings. No unconditional orthogonalization or tiny-segment deletion. Show
   the tolerance and changes, require explicit Apply/Accept and retain Undo/raw
   originals. A configurable tolerance is not a measured scanner error.
4. Preserve observed finished room faces and verified clear dimensions. Thickness
   centerlines/solids are derived, with an explicit reference convention. Presets
   never become measured evidence or silently move a good room face. Raw estimate,
   spread/residual, selected value, source and uncertainty stay distinguishable.
   Confidence is evidence quality, not accuracy or probability without calibration.
5. Continue the approved review/measurement companion contracts. Record any new
   command/model schema, migration, rollback and old-reader limitations before
   implementation; do not silently rewrite native packages or fabricate migrations.
   Routine reversible implementation decisions do not need another permission
   question. Platform/legal/security approval requirements still apply where real.
6. Synthetic workarounds allow implementation progress but do not pass physical
   capture, alignment, accuracy, gesture, recovery or two-device transfer gates.
   Phase 9.2/9.3 gates remain; the specifically authorized read-only double-tap is
   the documented exception. Log unavailable checks without calling them passes.
7. Pure engines contain no Apple-only imports. Apple PDF drawing, coordinated
   storage, USDKit/SceneKit export and capture/rendering stay in platform adapters.
   A portable PDF/export module can supply layout/vector commands and protocols;
   do not move CoreGraphics into a supposedly portable package. Reuse one model
   and versioned adapters rather than introducing a competing authoritative model.
8. SmartBAU Arch reuse is a design/portability requirement. No changes or pushes
   to try-bau, shared-server deployment, model download, paid SDK/service purchase,
   or source-project upload are implied. Keep both scanners' integration stable
   while extracting shared non-scanner logic incrementally.
9. DWG may be a documented exporter integration hook with DXF the working route
   if licensing/platform constraints prevent a genuine implementation. Never
   rename DXF or fabricate a DWG-reader result. The local assistant is optional,
   provider-replaceable, bounded-query and command-only; consequential changes
   still require user review. No silent cloud fallback.
10. The current direct instruction is **do not install or push now**. Local
    commits after verified working steps are authorized by the adopted work mode;
    scope them to reviewed task files and preserve unrelated dirty edits/private
    scans. No reset, clean, broad staging or automatic main synchronization.

## Expanded requirements and acceptance

Implementation priority is Step 0, then P0-1 through P0-6, P1-1 through P1-4,
then P2-1/P2-2. Existing fixes/tests remain; do not restart an alternative scanner
or undo the accepted architecture to follow this ordering mechanically.

- **Step 0:** maintain docs/CURRENT_STATE.md with inspected facts and evidence
  scope, docs/GAP_ANALYSIS.md with every backlog ID/files, and decision/progress/
  blocker logs. Do not turn old checkpoint descriptions into current verification.
- **Portable architecture:** reusable SwiftPM FloorPlanModel, GeometryKit,
  PlanCleanup, WallSolver, RoomMerge, Exporters, separate IFC module,
  PersistenceKit and ManualDrawing; later AITools. Public stable IDs, versioned
  Codable schemas, adapter compatibility, no Apple-only imports in engines,
  swift test coverage, and an actual future consumer integration contract.
- **Command layer:** typed validated undoable operations for all edits, common
  to manual drawing, cleanup, constraints and AI proposals. Before/after preview,
  locked-value precedence, deterministic replay, stale revision rejection,
  correction history and undo/redo round trips.
- **P0-1:** per-room source identity/frame/name/level and unchanged observations;
  supported door/window/wall registration, residual/quality UI, cycle closure,
  low-confidence manual review, rigid move/rotate/re-snap. Ground-truth fixture
  errors in cm must be labelled synthetic; physical error needs field references.
- **P0-2:** noise/line fitting, configurable optional angle snapping, collinear
  merge, supported gap/artifact/polygon repair and recomputed areas. Reversible
  cleanup strength, golden tests, idempotency, explicit review beyond tolerance.
- **P0-3:** independent face/reveal/end evidence, editable wall-type presets,
  explicit reference mode, evidence estimate versus selected value/provenance/
  quality, joins/openings/area propagation, gross/net definitions and conflicts.
- **P0-4:** wall graph L/T/X/free-end junctions, mixed thicknesses, mitre/butt/
  extend rules, supported gap/overlap/duplicate fixes, near-corner openings,
  explainable issue actions, seeded randomized/property and visual regressions.
- **P0-5:** verify native API categories; geometric beam and stair-run proposals
  where APIs do not report them. Typed supported dimensions/step/run metadata,
  quality/accept/edit/reject, manual fallback, synthetic precision/recall with
  documented corpus denominator. Never invent step counts from a stair void.
- **P0-6:** documented schema/native separation, known-version migrations,
  atomic replacement/checksums/backups/autosave/recovery, bounded/streaming large
  assets, last-good-copy preservation and actionable failure. Reopen/transfer on
  iPhone/iPad/Mac; equality, corruption/interruption and performance evidence.
- **P1-1:** robust observed plane fitting, multi-sided roof/wall faces, gable/
  shed/dormer/eaves/knee/ridge data, section views and configurable headroom-zone
  areas. Preserve incomplete-envelope uncertainty; no legal-area/DIN claim.
- **P1-2:** typed dimension edits and explicit affected-wall/room constraints,
  measured-versus-corrected display, impossibility explanations, locks,
  correction history, solver conflicts and undo/redo tests.
- **P1-3:** vector scaled PDF sheets/title/north/legend/dimensions per floor;
  layered correctly scaled DXF with opening symbols/blocks and stairs/beams;
  independent architectural IFC4 hierarchy/site/spaces/walls/openings/structural
  elements/roofs and units, separate from Technik exporters. Independent reader
  geometry/count/area checks against the same accepted revision; CI where usable.
  Retain the original USDC/USDZ/OBJ/JSON/building/report ZIP requirements too.
- **P1-4:** complete non-LiDAR drawing/edit/save/reopen/export with typed lengths,
  angles, walls/rooms/doors/windows and manual/scanned coexistence through the
  same model, cleanup, exports and commands. Runtime capability explanation;
  camera-assisted measurement only after public API/physical verification.
- **P2-1:** docs/DWG_OPTIONS.md compares actual licensing/cost/platform/App Store
  implications, DECISIONS.md records choice, replaceable exporter hook. A genuine
  writer needs real-reader validation; licensed blockers remain explicit.
- **P2-2:** optional verified on-device model API behind a replaceable provider,
  targeted queries, bounded context, command-only proposals/diffs and explicit
  acceptance. App fully usable with no provider. Platform availability verified
  against the minimum supported OS, not just the current SDK.
- **UI:** preserve native current design across all three Apple platforms;
  contextual selected-element tools, iPad Studio floating tools, Mac menus/
  shortcuts, and clear cleanup/merge/validation issue lists. Do not substitute
  the reference prompt's styling phrase for a wholesale redesign.

## Completion remains a full audit

All numbered original acceptance cases, later amendments, expanded backlog IDs,
named artifacts/commands/tests, compatibility invariants and device gates remain
in scope. Documents must reflect actual state. README needs exact build/run/test
steps and an evidence-labelled feature comparison; the final report needs fixture
errors, unverified/blocked work, limitations and the next ten tasks. All authorized
goal changes must be reviewed and committed locally before delivery, with private
fixtures excluded and installation/push still deferred.

The source prompt permits explicitly logging blocked items at its Definition of
Done boundary. For this running goal, that is a progress checkpoint, not permission
to mark the entire goal achieved while required implementation or acceptance is
missing. Keep implementation complete, device-unverified, unavailable and blocked
distinct. Never redefine the goal around current passing tests.
