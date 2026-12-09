# Derived room contours after endpoint repairs

Adjust Plan now updates wall-derived floor vertices when all incident observed
wall endpoints agree on the repaired corner. This makes the accepted polygon,
room area and labels follow the same correction as wall geometry and exports.

Only vertices within the proposal tolerance can move. Conflicting endpoint
candidates, invalid or degenerate polygons, captured floor-surface outlines, and
corners incident to locked walls retain their previous contours. Original capture
snapshots remain unchanged. Supported angled corners are not orthogonally snapped.

Focused regressions verify derived area changes, lock preservation, independent
captured-surface preservation, and idempotence. This is not a complete topology
solver: duplicate-observation selection, general T-junction rebuilding, explicit
room joins and beam-driven region merging still need implementation and saved-scan
acceptance evidence.

Beam review now includes a live architectural plan and area preview, explicit
bottom/top-above-floor fields, and confirmation of observed continuous space
below before a new overhead-beam classification can be applied. Removing a
classification restores captured wall interpretation immediately. Original
observed walls remain in the stored house. This makes the classification effect
reviewable but does not reverse previously inferred room splits; targeted room
join/topology reconstruction remains incomplete rather than using an invented
bounding rectangle or convex hull.

## Targeted adjacent-room joins

Room observation review now offers two-room selection, a joined name, accepted
geometry preview, Apply to draft and Undo join. Polygon joining reuses the
observed-boundary stitching operation: only touching coplanar contours with a
single valid area-preserving loop can join. Gaps, overlaps and ambiguous topology
are rejected; no bounding rectangle or convex hull fills absent evidence.

The source rooms remain stored as alternatives. A deterministic joined room ID,
joinedFromRoomIDs and joinedCaptureIDs retain observation and capture associations.
World-coordinate walls/openings/objects are combined with conflicting duplicate
identities rejected. Internal architectural walls remain unless explicitly
classified otherwise; overhead removal still uses its reviewed feature record.
Photo/note visibility and thickness interpretation recognize contributing source
room identities. Undo removes the derived joined room and restores the originals.
The generic automatic split toggle does not undo an explicit join silently.

This supports adjacent region contours, not arbitrary independently scanned rooms
separated by an unknown wall thickness or gap. General noisy joins and automatic
beam-driven topology revision remain unfinished.

Clear-wall field lengths now have optional persisted FieldWallLength records,
separate from finished-face thickness. A locked field length excludes its source
wall from automatic endpoint repair. The original measured value, tolerance and
lock survive revisions, joins and registration metadata preservation. Geometry
that differs beyond tolerance is explicitly shown in wall review and exported as
an unresolved manifest item; entering a value does not silently rescale a room or
replace its geometric dimension labels. A regression verifies a 0.12 m mismatch
is retained while the wall's captured endpoints remain locked. A constrained
manual geometry correction solver that enforces a conflicting field length is
still outstanding.
