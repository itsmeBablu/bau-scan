# Supplied scan exports — 9 December 2026

The user supplied UG.zip, EG_1.zip, 1. OG _ flur.zip and 2. OG _ Flur.zip from
8 December scans. Original archives were read only. Inspection copies and images
are ignored under `.worktrees/pascal-scan-audit`; private scan data is not added
to Git. The archives contain exported plans/models, neutral House or FloorPlan
JSON and resolved-geometry.json. They do **not** contain room.json, scan.json,
structure.json or structure-apple.json. Source USDZ is labelled original RoomPlan
parametric geometry, not raw LiDAR evidence or complete room-capture input.

## Observed exported state

| Archive | Exported room count | Supported conclusion |
|---|---:|---|
| UG | 3 | One four-edge wall-derived region has only two stored walls. Two edge midpoints are 1.272 m and 2.009 m from its nearest room wall. This contour needs review. |
| EG_1 | 2 | Living-room polygon has one edge midpoint 0.778 m from its nearest stored room wall. Ground-floor room partition count cannot be verified against reality from this export alone. |
| 1. OG _ flur | 1 | FloorPlan JSON with a captured floor surface and generic name Room; height range 2.40–3.15 m. No large midpoint/host offsets found by this screening check. |
| 2. OG _ Flur | 2 | Two wall-derived regions with generic names Room/Room 2 and copied height range 2.392–3.030 m. No large midpoint/host offsets found by this screening check. |

No opening center-to-host warning exceeded the script's 5 cm screening threshold
in these four exports. This does not prove opening widths, elevations or physical
accuracy. Heights in split regions may describe inherited source walls, not an
independent ceiling survey per region. No guessed correction is applied.
The three flagged midpoint distances were also checked against every wall in
each exported House. They remain large (1.272 m, 2.009 m and 0.778 m), so these
specific gaps are not explained by a supporting wall merely assigned to a
neighbouring semantic room. Actual missing-wall positions remain unknown.

## Limited Apple USDA asset comparison

All four nested USDZ files contain readable USDA parametric assets. A separate
read-only script, `Scripts/audit_roomplan_usda.py`, compares the authored local
floor-top triangle areas and UUID-matched simple cube-wall endpoints to JSON.
It deliberately is **not a USD composition parser or independent USD validator**.
It does not evaluate arbitrary ancestor transforms, references, variants or
inheritance. It refuses unrecognised topology/ambiguous attributes. One non-cube
wall asset in EG is reported unsupported rather than being guessed as a cube.

| Archive | JSON room polygon area sum | Authored Apple floor-top triangle area sum | Compared simple wall assets | Largest best-match endpoint difference |
|---|---:|---:|---:|---:|
| UG | 65.333 m² | 53.841 m² | 34 | 0.082 m |
| EG_1 | 67.039 m² | 66.889 m² | 32 | 0.200 m |
| 1. OG _ flur | 12.038 m² | 12.038 m² | 9 | below 0.000001 m |
| 2. OG _ Flur | 26.738 m² | 26.744 m² | 16 | below 0.000001 m |

These are comparisons of authored artifacts, not physical measurements. JSON
room area sums can include overlap; floor triangle sums can themselves have
topology/coverage issues. Therefore their difference is a regression signal,
not an established amount of real floor-area error. It establishes that the UG
outputs differ substantially and need source-pipeline replay; it does not prove
the Apple floor is ground truth or that a specific capture algorithm caused it.
The independent OpenUSD/actual room checks remain necessary. Script output is
ignored locally at `.worktrees/pascal-scan-audit/usda-audit.json`.

Run the same archive arguments as the export audit with
`Scripts/audit_roomplan_usda.py`. It ran on all four supplied archives on Windows.
Its two parser/synthetic nested-archive tests also ran and passed. No source was
changed; no original wall positions or room partitions were overwritten.

The exported floor elevations (approximately -1.4 to -1.6 m) are capture-local
coordinates. These independent scans cannot establish basement/ground/upper-storey
separations from those numbers. User-provided archive names identify intended
levels, not verified building elevation offsets. No stair or roof geometry is
invented from these values. The exported JSON does not retain raw height evidence
needed to split a continuous multilevel Apple capture reliably.

## Reproducible checks

`Scripts/audit_scan_exports.py` reads ZIP entries without extracting files,
enforces entry/byte/JSON-selection budgets, reports SHA-256 identity and preserves
null accuracy. The wall-boundary screening uses the existing 26 cm topology
support radius, not an instrument accuracy bound. It checks edge midpoints only;
passing it is not proof of a complete, physically correct boundary.

```powershell
.worktrees/service-tests-env/Scripts/python.exe -B Scripts/audit_scan_exports.py `
  'C:/Users/kanala/Desktop/color/2026-12-08 pascal/UG.zip' `
  'C:/Users/kanala/Desktop/color/2026-12-08 pascal/EG_1.zip' `
  'C:/Users/kanala/Desktop/color/2026-12-08 pascal/1. OG _ flur.zip' `
  'C:/Users/kanala/Desktop/color/2026-12-08 pascal/2. OG _ Flur.zip'
```

Actual audit script ran against all four archives on Windows. The PNG contact
sheet was visually inspected; it shows crowded central dimensions in UG/EG,
generic hallway names, and mismatched region/wall coverage in UG. No CAD/USD
reader was used for this review, and no physical dimensions were validated.

## Code response and Mac replay

PlanBoundaryReview exposes unsupported wall-derived contour edges without
changing source polygons. Project area `boundaryComplete` now stays false for
these cases; the UI labels the area provisional and offers boundary support
review. Delivery manifests carry room/edge diagnostics. Captured floor surfaces
remain independent evidence and are not invalidated merely by sparse walls.

PlanBoundaryReviewTests contains an optional replay against the extracted JSONs.
Copy the ignored inspection folder to Mac privately, or extract each exported
JSON to `<folder>/<archive stem>/house.json`; even the single FloorPlan export
uses that test filename. Then run both full schemes with:

```sh
TEST_RUNNER_DWALK_PASCAL_EXPORTS='/path/to/private/pascal-scan-audit' \
  xcodebuild -project RoomScanner.xcodeproj -scheme RoomScannerMac \
  -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
```

Replay checks decoded source immutability, room/media-element identities and
diagnostic reproduction. It does not claim repaired physical topology. That
requires the original native packages and known room/field references. Swift
replay tests are written but **unrun on this Windows host**.
