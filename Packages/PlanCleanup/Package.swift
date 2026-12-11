// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PlanCleanup",
    products: [.library(name: "PlanCleanup", targets: ["PlanCleanup"])],
    dependencies: [.package(path: "../GeometryKit")],
    targets: [
        .target(name: "PlanCleanup", dependencies: ["GeometryKit"]),
        .testTarget(name: "PlanCleanupTests", dependencies: ["PlanCleanup", "GeometryKit"])
    ]
)
