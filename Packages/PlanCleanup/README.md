# PlanCleanup

Dependency-free local SwiftPM engine apart from the sibling GeometryKit product.
Uses Foundation and standard Swift only; no capture, UI or persistence adapters.

`EndpointCleanup.propose` consumes per-room supported wall segments in metres,
locks and hosted-opening segments. It returns explicit before/after proposals.
The caller owns preview, acceptance, boundary updates and undo. Inputs are never
mutated. No new native scan or accepted-layout storage schema is introduced.

The movement limit must be finite and in (0, 0.1] metres. The app exposes 1, 3 and
5 cm review limits. These are policy tolerances, not calibrated measurement error.
Distinct junction hypotheses, near-parallel gaps and unsupported walls stay put.
Real angles, IDs, short returns, locks and opening coverage are retained. The API
rejects duplicate IDs, nonfinite geometry and more than 1000 walls per request.

```swift
import PlanCleanup
import GeometryKit
import Foundation

let wall = EndpointCleanup.Wall(id: UUID(), segment:
    Segment2D(start: Point2D(x: 0.02, y: 0), end: Point2D(x: 3, y: 0)))
let support = EndpointCleanup.Wall(id: UUID(), segment:
    Segment2D(start: .zero, end: Point2D(x: 0, y: 3)))
let preview = EndpointCleanup.propose([wall, support],
    settings: .init(maximumMovement: 0.03))
// Review preview.changes before applying them to the authoritative model.
```

Run `swift test --package-path Packages/PlanCleanup` from the repository root.
Tests include a seeded 64-case synthetic angled-junction corpus. This package is
the endpoint-repair slice; line fitting, optional angular cleanup, collinear merge,
general noisy topology and shared typed commands remain unfinished. Linux and
external-consumer execution must be verified separately.
