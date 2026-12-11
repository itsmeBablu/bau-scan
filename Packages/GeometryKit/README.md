# GeometryKit

Dependency-free shared Swift geometry used by dWalkScan. Swift tools minimum:
5.9. Only Foundation and standard Swift SIMD values are used; no RoomPlan,
ARKit, CoreGraphics, UIKit, AppKit, Apple simd module, network or file access.

Public types: Point2D, Size2D, Segment2D, Rect2D, Polygon2D and Transform2D.
Lengths are metres, angles radians and plan Y is upward. The projection helper
maps a standard SIMD3 world value (x,y,z) to plan (x,-z), without a scanner SDK.
Triangulation completeness is explicit; geometry alone is not physical accuracy.

The implementation was extracted from the app without changing its algorithms,
tolerances or Codable field names. App compatibility aliases refer to these types,
with a module re-export for legacy operator lookup. Apple matrix helpers remain
in the app adapter. Polygon union is accessed through Polygon2D.unionArea.

## Test and use

From the repository root:

```sh
swift test --package-path Packages/GeometryKit
```

A local consumer can add this Package.swift dependency and target product:

```swift
dependencies: [.package(path: "../bau-scan/Packages/GeometryKit")]
// In the consuming target's dependencies:
.product(name: "GeometryKit", package: "GeometryKit")
```

```swift
import GeometryKit
let wall = Segment2D(start: .init(x: 0, y: 0), end: .init(x: 4, y: 3))
let placed = Transform2D(translation: .init(x: 2, y: 1), rotation: .pi / 2)
let lengthInMetres = wall.length // 5; placement does not rescale it
let startOnFloor = placed.apply(wall.start)
```

This is a local product boundary, not a published version or completed integration
with SmartBAU Arch. Mac SwiftPM tests have run; Linux execution and older-toolchain
CI remain unverified. No external consumer repository was modified. Full model,
cleanup, solver, commands, exports and persistence extraction remain in the goal.
