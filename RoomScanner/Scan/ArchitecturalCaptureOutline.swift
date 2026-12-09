#if canImport(RoomPlan)
import SwiftUI
import ARKit
import RoomPlan

/// App-owned architectural overlay. Furniture is deliberately never included.
struct ArchitecturalCaptureOutline:View {
    let coordinator:ScanCoordinator
    var body:some View {
        TimelineView(.animation(minimumInterval:0.1)) { _ in
            Canvas { context,size in
                guard let frame = coordinator.arSession.currentFrame else { return }
                let status = coordinator.reviewStatus
                let edges = coordinator.architecturalEdges
                let orientation = coordinator.captureViewport.window?.windowScene?.interfaceOrientation ?? .portrait
                let inverse = frame.camera.transform.inverse
                for edge in edges {
                    let a = frame.camera.projectPoint(edge.0,orientation:orientation,viewportSize:size)
                    let b = frame.camera.projectPoint(edge.1,orientation:orientation,viewportSize:size)
                    guard (inverse*SIMD4(edge.0,1)).z < 0,(inverse*SIMD4(edge.1,1)).z < 0,
                          a.x.isFinite,a.y.isFinite,b.x.isFinite,b.y.isFinite else { continue }
                    var path = Path();path.move(to:a);path.addLine(to:b)
                    context.stroke(path,with:.color(status.ready ? .green : .orange),lineWidth:status.focusedFeature == edge.2 ? 5 : 2)
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
#endif
