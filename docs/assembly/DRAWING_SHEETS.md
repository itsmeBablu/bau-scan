# Accepted-layout drawing sheets

Project drawing sheets use a single PDF generation path. The in-app preview
rasterizes that PDF; it does not independently reconstruct its title, units,
features, scale, or margins. The selected floor retains the accepted revision
identity while cross-floor links are omitted from its preview-only snapshot.

Each sheet resolves a supported standard scale against the available drawing
area, including dimension clearance and the reserved title/scale-bar band. A
fixed scale that clips, or an automatic selection that cannot fit even at the
largest supported denominator, is rejected before delivery. The scale bar uses
physical PDF points per metre and labels metric, feet, or inches as selected.

Room names have a quiet white backing. Furniture geometry remains visible;
object captions are suppressed on project drawing sheets to keep room names and
areas readable. Interactive plan presentation defaults are otherwise unchanged.

Verification: ProjectDrawingSetTests checks one vector PDF page per floor,
invalid/fixed/automatic clipping, preview PNG generation, and metric/imperial
scale-bar lengths. ProjectLayoutExporterTests verifies archive/revision contents.
The generated known-room sheet and its in-app preview were visually inspected;
the PDF was independently rasterized with Poppler. This fixture review does not
prove layout quality for every saved capture, complex attic, or long floor name.
