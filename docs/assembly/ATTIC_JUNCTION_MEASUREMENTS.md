# Supported attic junction measurements

The envelope review distinguishes face slope relative to horizontal from the
interior wall-to-slope and ridge angle. Junctions require a complete observed,
consistently oriented shell, a horizontal observed floor datum, and a shared
horizontal edge longer than 0.1 m. Supporting planes establish the convex
interior angle. Concave/reflex or mixed unsupported geometry is withheld instead
of reporting its acute complement as the interior angle.

Heights are measured from the observed floor datum, not absolute survey Y.
The known 4 m span, 5 m length, 1 m knee wall, 3 m ridge fixture verifies 45° slope,
135° wall-to-slope angle, 90° ridge angle, 1 m knee height, 3 m ridge height and
40 m³ volume. Incomplete/inferred shells do not establish definitive values.

This addition does not complete automatic cross-anchor face fitting, dormer
reconstruction, roof-window detection, or physical scan acceptance. Those remain
part of the active goal.

The accepted-floor editor now includes Edit attic faces. Users can change the
existing ordered vertices of a selected face in registered metre/Y-up coordinates.
Coincident shared corners propagate to every incident face. Changed faces retain
originalVertices once, leaving the saved source mesh untouched. Each affected face
must remain a valid planar polygon, and every hosted opening must remain valid.
Inferred flags are retained; manual editing never silently promotes an inferred
surface into observed evidence. Apply edits the floor draft, while accepting the
project revision provides the persistent Apply/Undo boundary.

This numeric vertex editor does not yet provide direct 3D dragging, insertion or
removal of vertices, cross-anchor plane fitting, or automatic dormer topology.

Registered saved Technik survey extraction now retains classified window faces
separately as observedRoofWindows. They do not become ceiling shell faces.
Roof-window review proposes four observed corners only when redundant collinear
mesh vertices can be removed without extending/fitting a rectangle, the result
passes in-plane rectangular validation, and exactly one observed slope hosts it.
Furniture classifications, inferred faces, ambiguous hosts, and incomplete
polygons do not create proposals. Users review/edit the corners and confirm them;
the original observation ID survives confirmation. Unconfirmed observations remain
listed as unresolved in the export manifest. Surface cuts require confirmation.

This path depends on the saved mesh actually containing classified window geometry;
glass gaps or fragmented/nonplanar components still require manual observations.
Cross-anchor window fitting and physical missing-edge acceptance remain open.

ArchitecturalMeshFaces now stitches touching coplanar observed patches after
extraction, including patches from different anchors. Stitching nodes shared edge
vertices, cancels opposite internal boundary segments, and accepts only a single
valid planar outer loop whose area equals the sum of its contributors. It retains
sourceFaceIDs and a stable surviving face ID. Gaps, overlaps, branches, holes,
inferred/manual-edited faces, non-coplanarity and oversized inputs remain separate;
no convex hull or missing ceiling fill is introduced. Bounding-box rejection
limits needless pair work. This supports exact observed anchor seams; noisy
plane fitting, global shared-corner reconstruction and dormer topology remain open.

Closed-envelope validation now nodes each boundary edge at observed intermediate
vertices before comparing paired edge segments and winding. A long ridge edge
opposite two shorter observed ridge segments can therefore establish closure
without changing source geometry. A bounded, X-sorted vertex search avoids scanning
irrelevant distant vertices. Actual gaps, warped faces, missing/inferred surfaces,
non-manifold segment counts, and inconsistent winding continue to withhold volume.
The known gable regression remains 40 m³ after one ridge is subdivided; moving the
intermediate ridge vertex out of plane by 2 cm withholds volume. This does not
establish closure across noisy or unobserved gaps.
