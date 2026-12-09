# Project export verification

A selected-floor delivery now contains one combined IFC project/building in
addition to the individual floor IFC files. Storeys use accepted floor names and
stable Floor.id-based GlobalIds. Project ID, accepted revision, floor IDs and
room IDs are explicit properties. Export routing indices do not replace the
accepted identities. Unknown floor elevations remain labelled local datums.

The manifest lists combined project files as well as each floor's files.
Individual PDF and IFC snapshots omit cross-floor stair links from their
validation-only subset; the accepted JSON revision retains those links intact.

## Independent IFC checks

The generated two-floor fixture was opened using IfcOpenShell in a temporary
reader environment. Schema validation reported zero issues. Named storeys were
Keller at -2.8 m and Dachgeschoss at 6 m. Independently tessellated wall geometry
had Z ranges -2.8 to -0.3 m and 6 to 8.5 m, respectively. Project revision and
room-ID properties were read back independently. This is a synthetic regression,
not physical device measurement validation or complete semantic attic approval.

## Remaining native USD limitation

`usdcat` reads the native Model I/O output as genuine binary USD with Y-up
coordinates, but no explicit `metersPerUnit` metadata. Vertex values are metres.
The public MDLAsset export interface inspected in the installed iOS SDK exposes
upAxis but no unit-metadata setter. The manifest and export UI now disclose that
readers must be configured for metres. Explicit USD unit metadata, full
per-element traceability, and automatic physical scale interoperability remain
unfinished; binary format recognition alone does not satisfy those requirements.

DWG remains unavailable until a genuine supported writer is integrated and its
output is independently verified. Attic IFC faces still use surface proxies;
semantic roof/window/void relationships remain unfinished.

## Floor-folder ZIP and USDZ addition

The project layout share flow requests `floorFolders:true`. Each selected floor
gets `Floors/<order>_<name>/` with PDF drawing, PDF report, JSON, native USDZ,
DXF, OBJ and IFC, plus supported envelope OBJ. Existing callers retain the
previous flat Layouts structure. The report is regenerated from the accepted
floor snapshot; collection of previously saved report artifacts is unfinished.
Separate format-category ZIP choices and export without a previously accepted
layout remain unfinished. DWG is not produced by renaming DXF.

Model I/O cannot directly export USDZ on the tested host. SceneKit's native
USDZ writer is used after bridging the same accepted-geometry Model I/O asset.
The focused archive test unpacks the floor folder, checks report/JSON/PDF/USDZ
presence, reopens USDZ through Model I/O, and verifies its floor elevation.

Format selection now generates separate floor-folder ZIP deliveries for all PDFs,
JSON + USDZ, CAD DXF, reports, or all layouts and reports. The selection controls
are disabled during preparation so visible choices cannot drift from the export
snapshot. A focused test unpacks each category ZIP and verifies the exact floor
file list. DWG availability remains explicitly separate from the DXF choice.

Saved project PDFs are snapshotted for report-containing ZIP selections. Indexed
report checksums are verified; legacy project PDFs retain an unknown request ID.
Original bytes are preserved under Reports/Saved and identical SHA-256 contents
are included once. Manifest savedReports entries explicitly mark these as
historical, separate from accepted-revision floor reports. Reads are bounded to
100 MiB per PDF and 256 MiB total, and invalid or encrypted PDFs fail explicitly.

## Semantic attic surfaces and roof windows — 9 December

Observed inclined interior faces now export as IfcSlab/ROOF surface geometry;
observed flat ceilings and floors use IfcCovering/CEILING and FLOORING. These are
interior survey surfaces, explicitly labelled with unknown structural thickness
and unverified exterior construction. Inferred/other faces remain identified
proxies rather than being promoted into measured roof construction.

Confirmed roof windows export as IfcWindow with in-plane overall dimensions,
IfcOpeningElement, IfcRelVoidsElement to the observed host and IfcRelFillsElement
to the window. Opening and host source IDs are explicit properties. Actual host
surface polygons have the confirmed hole removed. IFC2X3 products receive separate
placements/representations to satisfy its inverse cardinality constraints.

Independent IfcOpenShell validation reports zero schema issues for both generated
IFC4 and IFC2X3 fixtures. Tessellation verifies the roof-window world height range
4.2–5.2 m, width 1 m, in-slope height sqrt(2) m, and cut host area 7*sqrt(2) m².
These checks replace the earlier proxy-only limitation for these supported faces.
Semantic stair construction, complete observed reveal geometry, physical attic
acceptance, and cross-anchor reconstruction remain incomplete.

## Traceable architecture groups and shared-wall USD

Project OBJ meshes now use a traceable grouping mode on the same solid builder.
Group names include stable floor and room IDs, readable names, contributing wall
face IDs, opening IDs and object IDs. Resolved shared walls are emitted once and
list all contributing source wall IDs. Exact vertices, normals and triangle order
are regression-compared against the established geometry builder, and triangle
ranges are checked for complete single coverage.

Binary USD/USDZ now builds the complete resolved floor once before native export,
rather than rebuilding each room independently. The prior per-room path could
duplicate party walls and bypass accepted opposing-face wall resolution. A test
reopens the binary USD and verifies its total triangle count against the resolved
multi-room floor mesh. Native importer preservation of every group path and
explicit USD units still require independent schema/traceability verification;
source IDs in OBJ grouping alone do not prove complete USD element semantics.

## Explicit USD metre metadata — 9 December

A public SceneKit-native USDC probe authored genuine PXR-USDC binary data with
metersPerUnit = 1 and upAxis = Y. The project exporter now uses that native writer
for both USDC and USDZ, replacing Model I/O's direct USDC serialization. The
independently decoded project fixture confirms these attributes, and existing
native reimport tests still verify elevation and resolved triangle counts. The
previous unit-metadata limitation is therefore superseded for the tested writer.

A stricter independent `usdchecker` pass reports missing MaterialBindingAPI metadata
and material-subset family metadata in native writer output. This is now disclosed
under usdMaterials in the manifest. Binary recognition, units and geometric
reimport are proven for the fixture; full material/schema conformance is not.
Inspection also shows Model I/O's OBJ import collapses element groups into material
subsets, leaving the intended room containers empty in that fixture. Complete
per-element USD traceability still requires a direct scene hierarchy path rather
than assuming OBJ group names survive native conversion.
