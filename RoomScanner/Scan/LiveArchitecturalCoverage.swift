#if canImport(RoomPlan)
import Foundation
import ARKit
import RoomPlan
import UIKit

/// Depth-supported edge observations, independent of walk duration or loops.
@MainActor final class LiveArchitecturalCoverage {
    static func edgeID(_ surface:UUID,index:Int) -> UUID {
        ArchitecturalEdgeCoverage.identity(surface:surface,index:index)
    }
    var envelope:ArchitecturalEnvelope?
    var meshInventoryComplete = false
    private(set) var meshEdges:[(SIMD3<Float>,SIMD3<Float>,UUID)] = []
    private var coverage = ArchitecturalEdgeCoverage()
    private var geometry:[UUID:(SIMD3<Float>,SIMD3<Float>,Int)] = [:]
    func update(room:CapturedRoom,frame:ARFrame,size:CGSize,orientation:UIInterfaceOrientation) -> RoomReviewReadiness.Evidence {
        let depth = DepthSampler(frame:frame,size:size,orientation:orientation)
        defer { depth?.close() }
        let stable:Bool
        if case .normal = frame.camera.trackingState { stable = true } else { stable = false }
        var features:[RoomReviewReadiness.Feature] = []
        let camera = frame.camera.transform.columns.3
        for surface in room.walls+room.doors+room.windows+room.openings {
            let x = surface.dimensions.x/2,y = surface.dimensions.y/2
            let corners = [SIMD4<Float>(-x,-y,0,1),SIMD4<Float>(x,-y,0,1),SIMD4<Float>(x,y,0,1),SIMD4<Float>(-x,y,0,1)].map { surface.transform*$0 }.map { SIMD3($0.x,$0.y,$0.z) }
            for i in 0..<4 {
                let id = Self.edgeID(surface.identifier,index:i)
                let a = corners[i],b = corners[(i+1)%4],previous = geometry[id]
                let changed = previous.map { simd_distance($0.0,a) > 0.05 || simd_distance($0.1,b) > 0.05 } ?? false
                let revision = (previous?.2 ?? 0)+(changed ? 1 : 0)
                geometry[id] = (a,b,revision)
                let midpoint = (a+b)/2,direction = midpoint-SIMD3(camera.x,camera.y,camera.z)
                let supported = [a,midpoint,b].filter { depth?.supports($0) == true }.count
                coverage.observe(id:id,geometryRevision:revision,camera:.init(x:Double(camera.x),y:Double(camera.y),z:Double(camera.z)),direction:.init(x:Double(direction.x),y:Double(direction.y),z:Double(direction.z)),visibleFraction:Double(supported)/3,depthAgreement:supported == 3,trackingStable:stable)
                let instruction = room.windows.contains(where:{ $0.identifier == surface.identifier }) ? "Capture the window edge from another view" : room.doors.contains(where:{ $0.identifier == surface.identifier }) ? "Scan the door frame from another view" : "Aim at the wall edge from another view"
                features.append(.init(id:id,category:room.walls.contains(where:{ $0.identifier == surface.identifier }) ? .wall : .openingEdge,supported:coverage.supported(id,geometryRevision:revision),conflict:changed,instruction:instruction))
            }
        }
        meshEdges = []
        var complete = false
        if let envelope,envelope.faces.count <= 512 {
            let boundaryIndex = ArchitecturalBoundaryIndex(envelope.faces)
            complete = meshInventoryComplete && !envelope.analyze().missingOrInferredBoundary
            for face in envelope.faces where face.kind != .floor {
                guard meshEdges.count+face.vertices.count <= 1_000 else { complete = false;break }
                guard face.vertices.count <= 128 else { complete = false;continue }
                for i in face.vertices.indices {
                    let id = Self.edgeID(face.id,index:i)
                    let p = face.vertices[i],q = face.vertices[(i+1)%face.vertices.count]
                    let a = SIMD3<Float>(Float(p.x),Float(p.y),Float(p.z)),b = SIMD3<Float>(Float(q.x),Float(q.y),Float(q.z))
                    meshEdges.append((a,b,id))
                    let old = geometry[id]
                    let changed = old.map { simd_distance($0.0,a) > 0.05 || simd_distance($0.1,b) > 0.05 } ?? false
                    let revision = (old?.2 ?? 0)+(changed ? 1 : 0)
                    geometry[id] = (a,b,revision)
                    let middle = (a+b)/2,direction = middle-SIMD3(camera.x,camera.y,camera.z)
                    let supports = [a,middle,b].filter { depth?.supports($0) == true }.count
                    coverage.observe(id:id,geometryRevision:revision,camera:.init(x:Double(camera.x),y:Double(camera.y),z:Double(camera.z)),direction:.init(x:Double(direction.x),y:Double(direction.y),z:Double(direction.z)),visibleFraction:Double(supports)/3,depthAgreement:supports == 3,trackingStable:stable)
                    let roofWindow = face.kind == .window && (face.slopeFromHorizontal ?? 90) < 80
                    let neighbor = boundaryIndex.neighbour(faceID:face.id,start:p,end:q)
                    let junction:RoomReviewReadiness.Category? = face.kind == .slope ? (neighbor == .slope ? .ridge : neighbor == .wall ? .wallSlopeJunction : nil) : nil
                    let category:RoomReviewReadiness.Category = junction ?? (roofWindow ? .roofWindowEdge : face.kind == .window || face.kind == .door ? .openingEdge : face.kind == .ceiling || face.kind == .slope ? .ceiling : abs(a.y-b.y) > 0.2 ? .corner : .wall)
                    let instruction = category == .ridge ? "Capture the roof ridge from another view" : roofWindow ? "Capture the roof-window edge from another view" : face.kind == .slope ? "Aim where the wall meets the slope" : face.kind == .ceiling ? "Capture the ceiling junction from another view" : "Capture the architectural corner from another view"
                    features.append(.init(id:id,category:category,supported:coverage.supported(id,geometryRevision:revision),conflict:changed,instruction:instruction))
                }
                if face.kind == .ceiling || face.kind == .slope {
                    let ids = Set(face.vertices.indices.map { Self.edgeID(face.id,index:$0) })
                    let edges = features.filter { ids.contains($0.id) }
                    features.append(.init(id:face.id,category:.ceiling,supported:edges.count == ids.count && edges.allSatisfy(\.supported),conflict:edges.contains(where:{$0.conflict}),instruction:"Capture the remaining ceiling junction"))
                }
            }
        }
        let currentIDs = Set(features.map(\.id))
        coverage.retain(currentIDs)
        geometry = geometry.filter { currentIDs.contains($0.key) }
        if !complete {
            features.append(.init(id:room.identifier,category:.ceiling,supported:false,conflict:false,instruction:"Capture the ceiling and wall-to-slope junctions"))
        }
        return .init(trackingStable:stable,boundaryConsistent:complete && !features.contains(where:{$0.conflict}),architecturalInventoryComplete:complete,features:features)
    }
    private final class DepthSampler {
        let camera:ARCamera,size:CGSize,orientation:UIInterfaceOrientation
        let inverse:simd_float4x4,display:CGAffineTransform
        let map:CVPixelBuffer,confidence:CVPixelBuffer
        private var closed = false
        init?(frame:ARFrame,size:CGSize,orientation:UIInterfaceOrientation) {
            guard size.width > 0,size.height > 0,let depth = frame.sceneDepth,let confidence = depth.confidenceMap,
                  CVPixelBufferGetPixelFormatType(depth.depthMap) == kCVPixelFormatType_DepthFloat32,
                  CVPixelBufferGetPixelFormatType(confidence) == kCVPixelFormatType_OneComponent8,
                  CVPixelBufferGetWidth(confidence) == CVPixelBufferGetWidth(depth.depthMap),
                  CVPixelBufferGetHeight(confidence) == CVPixelBufferGetHeight(depth.depthMap) else { return nil }
            self.camera = frame.camera;self.size = size;self.orientation = orientation
            inverse = frame.camera.transform.inverse
            display = frame.displayTransform(for:orientation,viewportSize:size).inverted()
            map = depth.depthMap;self.confidence = confidence
            guard CVPixelBufferLockBaseAddress(map,.readOnly) == kCVReturnSuccess else { return nil }
            guard CVPixelBufferLockBaseAddress(confidence,.readOnly) == kCVReturnSuccess else { CVPixelBufferUnlockBaseAddress(map,.readOnly);return nil }
        }
        func close() {
            guard !closed else { return };closed = true
            CVPixelBufferUnlockBaseAddress(confidence,.readOnly);CVPixelBufferUnlockBaseAddress(map,.readOnly)
        }
        func supports(_ point:SIMD3<Float>) -> Bool {
            guard !closed,let base = CVPixelBufferGetBaseAddress(map),let levels = CVPixelBufferGetBaseAddress(confidence) else { return false }
            let view = camera.projectPoint(point,orientation:orientation,viewportSize:size)
            let normalized = CGPoint(x:view.x/size.width,y:view.y/size.height).applying(display)
            guard (0..<1).contains(normalized.x),(0..<1).contains(normalized.y) else { return false }
            let x = Int(normalized.x*Double(CVPixelBufferGetWidth(map))),y = Int(normalized.y*Double(CVPixelBufferGetHeight(map)))
            let level = levels.advanced(by:y*CVPixelBufferGetBytesPerRow(confidence)).assumingMemoryBound(to:UInt8.self)[x]
            guard level == UInt8(ARConfidenceLevel.high.rawValue) else { return false }
            let measured = base.advanced(by:y*CVPixelBufferGetBytesPerRow(map)).assumingMemoryBound(to:Float.self)[x]
            let local = inverse*SIMD4(point,1)
            return local.z < 0 && measured.isFinite && abs(measured+local.z) <= 0.05
        }
    }
}
#endif
