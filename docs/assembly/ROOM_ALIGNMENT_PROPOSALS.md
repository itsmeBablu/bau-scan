# Doorway and corner alignment proposals

Separate capture placement remains a proper rigid transform: translation and
rotation only. The new proposal search seeds both orientations of compatible
observed doorway jamb pairs, then requires at least one separate non-collinear
corner from medium/high confidence walls. A corner is eligible only where
nonparallel wall endpoints meet. Each local corner must have exactly one unused
nearby target corner. The final least-squares rigid fit must satisfy the residual
threshold for all proposed correspondences.

Doorway-only and parallel-wall-only evidence cannot create a proposal. Similar
or symmetric rooms can create alternative proposals; the UI presents previews
for review and does not apply the first result automatically. Captured local
wall lengths, openings and polygons remain untouched. Existing manual feature
selection remains available when the bounded search cannot establish evidence.

Work is bounded by room, wall, corner and doorway counts. Exceeding those bounds
returns no automatic proposals rather than truncating observations and claiming
certainty. Source identity, original packages, and accepted floor identity remain
preserved by the existing assembly path.

Verified synthetic tests cover translated/rotated capture recovery, insufficient
corner evidence, rigid length preservation, invalid correspondences, and preview
rotation. Saved real-scan replay, simultaneous neighboring-room optimization,
duplicate-observation choice, and physical registration accuracy remain open.

Accepted feature matching now stores an optional roomRegistrations array on the
floor revision. Each record retains the source reference, contributing room IDs,
matched local/floor points, proper rigid transform and maximum residual. Validation
recomputes the fit and rejects changed transforms/residuals, duplicate sources,
or references outside the accepted floor. The field is optional for older files.
Structured floor/revision JSON carries these records into exports and Undo history.
This preserves evidence but does not by itself establish physical wall thickness;
independent face observations and registration quality must still be checked.

Shared-wall review now offers estimates only when both contributing room faces
have distinct retained source-registration records, residuals at most 3 cm, and
non-collinear feature support. Medium/high-confidence faces must have an
unambiguous inward side from a valid observed floor polygon. Opposing orientation,
height overlap, longitudinal overlap, opening exclusion, sample spread and
separation checks remain enforced by SharedWallEstimator. Visual preset thickness
is not read by this estimator. Users review and apply each estimate explicitly;
conflicting locked measurements remain unchanged. Single-source and unregistered
rooms intentionally produce no physical-thickness proposal. Physical validation
and registration provenance for original continuous-session face pairs remain
outstanding.

## Reversible choice of overlapping room observations

Accepted floors can retain alternativeRoomIDs. The source House, original room
geometry and capture references retain all observations; observationHouse and
architecturalHouse omit only explicitly selected alternatives from accepted
geometry. Area calculation, PDF/OBJ/USD/IFC paths use architecturalHouse.
Structured revision JSON retains both evidence and the selection. Alternatives
can be restored and accepted revisions remain undoable.

The floor editor presents overlap hints for valid same-storey polygons with at
least 50% overlap of the smaller comparable room. This is not an automatic
physical-room classification: users compare the preview and explicitly choose.
Later floor adjustments operate on active observations and append untouched
alternatives back to the evidence snapshot. Selection validation prevents missing
room IDs, duplicate selections, or excluding every observation. Automatic
multi-room identity resolution and physical alignment verification remain open.
