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
    var envelope:ArchitecturalEnvelope? { didSet { if oldValue != envelope { cachedEvidence = nil } } }
    var meshInventoryComplete = false { didSet { if oldValue != meshInventoryComplete { cachedEvidence = nil } } }
    private var cadence = ArchitecturalCapturePolicy.CoverageCadence()
    private var cachedEvidence:RoomReviewReadiness.Evidence?
    private(set) var meshEdges:[(SIMD3<Float>,SIMD3<Float>,UUID)] = []
    private var coverage = ArchitecturalSpanCoverage()
    private(set) var reveals: [UUID: OpeningRevealReview] = [:]
    private(set) var wallReviews: [UUID:WallPatchReview] = [:]
    private var revealRoom: UUID?
    private var lastSample = -Double.infinity
    private var lastColor = -Double.infinity
    private(set) var palette = StudioScanPalette()

    /// Never combine one side observed before a world-tracking reset
    /// with the other side observed in a potentially different frame.
    func invalidateIfTrackingLost(_ state: ARCamera.TrackingState) {
        switch state {
        case .notAvailable, .limited(.relocalizing), .limited(.initializing):
            reveals.removeAll()
            wallReviews.removeAll()
        default: break
        }
    }

    func discardReveals() {
        reveals.removeAll()
        wallReviews.removeAll()
        revealRoom = nil
        lastSample = -.infinity
        lastColor = -.infinity
        palette = StudioScanPalette()
    }

    private func checkWall(_ room: CapturedRoom, frame: ARFrame, depth: DepthSampler) {
        guard room.objects.count + room.openings.count + room.windows.count + room.doors.count <= 160,
              room.walls.count <= 128 else { wallReviews.removeAll(); return }
        let scan = CapturedRoomAdapter.scanInput(from:room)
        let walls = Dictionary(grouping:scan.walls,by: \.id)
        for (id,review) in wallReviews {
            guard let matches = walls[id], matches.count == 1 else {
                wallReviews[id] = nil
                continue
            }
            wallReviews[id] = review.updated(for:matches[0])
        }
        // Fit one patch per tick. A valid first observation fixes its
        // location, so the opposite side cannot silently sample another bay.
        var nearest: WallPatchReview?
        var score: Float = .infinity
        for wall in scan.walls where walls[wall.id]?.count == 1 {
            let previous = wallReviews[wall.id]
            let fixed = previous?.hasEvidence == true ? previous : nil
            guard let candidate = fixed ?? WallPatchReview.aimed(at:wall,camera:frame.camera.transform) else { continue }
            let p = depth.inverse * candidate.transform.columns.3
            guard p.z < -0.5, p.z >= -3.2, abs(p.x) < -p.z*0.45, abs(p.y) < -p.z*0.45 else { continue }
            let distance = abs(p.x) + abs(p.y) - p.z*0.15
            if distance < score { nearest = candidate; score = distance }
        }
        guard var review = nearest else { return }
        let toCamera = depth.inverse * review.transform
        let toLocal = toCamera.inverse
        let eye = toLocal.columns.3
        let masks = review.masks(in:scan)
        review.observe(camera:SIMD3(eye.x,eye.y,eye.z),timestamp:frame.timestamp,masks:masks) { request in
            guard let hit = depth.cameraPoint(at:toCamera * SIMD4(request,1)) else { return nil }
            let p = toLocal * SIMD4(hit,1)
            return SIMD3(p.x,p.y,p.z)
        }
        wallReviews[review.wall.id] = review.clear(in:scan) ? review : nil
    }

    private func checkReveals(_ room: CapturedRoom, frame: ARFrame, depth: DepthSampler?) {
        if revealRoom != room.identifier || frame.timestamp < lastSample {
            discardReveals()
            revealRoom = room.identifier
        }
        guard frame.timestamp - lastSample >= 0.24, room.walls.count <= 1000,
              room.windows.count + room.doors.count <= 128,
              ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue else { return }
        lastSample = frame.timestamp
        let walls = Dictionary(grouping: room.walls, by: \.identifier)
        let apertures = Dictionary(grouping: room.doors + room.windows, by: \.identifier)
        reveals = reveals.filter { apertures[$0.key]?.count == 1 }
        let doorIDs = Set(room.doors.map(\.identifier))
        let inverseCamera = frame.camera.transform.inverse
        var candidates: [(OpeningRevealReview.Target, Float)] = []
        for (id, matches) in apertures {
            guard matches.count == 1, let opening = matches.first,
                  let parent = opening.parentIdentifier, let hosts = walls[parent], hosts.count == 1,
                  let target = OpeningRevealReview.Target(
                    CapturedRoomAdapter.surface(opening, doorIDs.contains(id) ? .door : .window),
                    host: CapturedRoomAdapter.surface(hosts[0], .wall)) else {
                reveals[id] = nil
                continue
            }
            if let previous = reveals[id], !previous.target.matches(target) { reveals[id] = nil }
            let local = inverseCamera * opening.transform.columns.3
            if local.z < -0.35, simd_length(SIMD3(local.x,local.y,local.z)) <= 3.5 {
                candidates.append((target, abs(local.x) + abs(local.y) - local.z * 0.25))
            }
        }
        guard frame.camera.trackingState == .normal, let depth else { return }
        checkWall(room,frame:frame,depth:depth)
        if frame.timestamp - lastColor >= 1 {
            lastColor = frame.timestamp
            depth.samplePalette(frame: frame, room: room, palette: &palette)
        }
        guard room.objects.count <= 160 else { return }
        for (target, _) in candidates.sorted(by: { $0.1 < $1.1 }).prefix(2) {
            let id = target.opening.id
            var review = reveals[id] ?? OpeningRevealReview(target: target)
            let localToCamera = depth.inverse * review.target.opening.transform
            let cameraToLocal = localToCamera.inverse
            let eye = cameraToLocal.columns.3
            let objects = room.objects.map {
                WallPatchReview.Mask(local:$0.transform.inverse * review.target.opening.transform,
                                     half:$0.dimensions/2,opening:false)
            }
            review.observe(camera: SIMD3(eye.x,eye.y,eye.z), timestamp: frame.timestamp) { point in
                let request = localToCamera * SIMD4(point,1)
                guard let hit = depth.cameraPoint(at: request) else { return nil }
                let local = cameraToLocal * SIMD4(hit,1)
                let measured = SIMD3(local.x,local.y,local.z)
                return objects.contains(where: { $0.excludes(measured) }) ? nil : measured
            }
            reveals[id] = review
        }
    }

    func update(room:CapturedRoom,frame:ARFrame,size:CGSize,orientation:UIInterfaceOrientation) -> RoomReviewReadiness.Evidence {
        guard frame.timestamp.isFinite,frame.timestamp>=0 else {
            return .init(trackingStable:false,boundaryConsistent:false,architecturalInventoryComplete:false,features:[])
        }
        invalidateIfTrackingLost(frame.camera.trackingState)
        let stable = frame.camera.trackingState == .normal
        guard cadence.allows(timestamp:frame.timestamp,roomID:room.identifier,trackingStable:stable,force:cachedEvidence == nil) else {
            return cachedEvidence ?? .init(trackingStable:false,boundaryConsistent:false,architecturalInventoryComplete:false,features:[])
        }
        let interval = PerformanceTrace.begin("HouseCoverageUpdate")
        defer { interval.end() }
        let depth = DepthSampler(frame:frame,size:size,orientation:orientation)
        defer { depth?.close() }
        var features:[RoomReviewReadiness.Feature] = []
        checkReveals(room, frame: frame, depth: depth)
        coverage.begin(room: room.identifier)
        let position = frame.camera.transform.columns.3
        let camera = SIMD3(position.x, position.y, position.z)
        for surface in room.walls+room.doors+room.windows+room.openings {
            let corners = ArchitecturalSurfaceOutline.corners(dimensions:surface.dimensions,transform:surface.transform,polygon:surface.polygonCorners)
            for i in corners.indices {
                let id = Self.edgeID(surface.identifier,index:i)
                let a = corners[i],b = corners[(i+1)%corners.count]
                let evidence = coverage.observe(id: id, start: a, end: b, camera: camera, stable: stable) {
                    depth?.supports($0) == true
                }
                let instruction = room.windows.contains(where:{ $0.identifier == surface.identifier }) ? "Capture the window edge from another view" : room.doors.contains(where:{ $0.identifier == surface.identifier }) ? "Scan the door frame from another view" : "Aim at the wall edge from another view"
                features.append(.init(id:id,category:room.walls.contains(where:{ $0.identifier == surface.identifier }) ? .wall : .openingEdge,supported:evidence.supported,conflict:evidence.changed,instruction:instruction))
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
                    let evidence = coverage.observe(id: id, start: a, end: b, camera: camera, stable: stable) {
                        depth?.supports($0) == true
                    }
                    let roofWindow = face.kind == .window && (face.slopeFromHorizontal ?? 90) < 80
                    let neighbor = boundaryIndex.neighbour(faceID:face.id,start:p,end:q)
                    let junction:RoomReviewReadiness.Category? = face.kind == .slope ? (neighbor == .slope ? .ridge : neighbor == .wall ? .wallSlopeJunction : nil) : nil
                    let category:RoomReviewReadiness.Category = junction ?? (roofWindow ? .roofWindowEdge : face.kind == .window || face.kind == .door ? .openingEdge : face.kind == .ceiling || face.kind == .slope ? .ceiling : abs(a.y-b.y) > 0.2 ? .corner : .wall)
                    let instruction = category == .ridge ? "Capture the roof ridge from another view" : roofWindow ? "Capture the roof-window edge from another view" : face.kind == .slope ? "Aim where the wall meets the slope" : face.kind == .ceiling ? "Capture the ceiling junction from another view" : "Capture the architectural corner from another view"
                    features.append(.init(id:id,category:category,supported:evidence.supported,conflict:evidence.changed,instruction:instruction))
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
        if !complete {
            features.append(.init(id:room.identifier,category:.ceiling,supported:false,conflict:false,instruction:"Capture the ceiling and wall-to-slope junctions"))
        }
        let result = RoomReviewReadiness.Evidence(trackingStable:stable,boundaryConsistent:complete && !features.contains(where:{$0.conflict}),architecturalInventoryComplete:complete,features:features)
        cachedEvidence = result
        return result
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
        /// Raw sensor coordinates. Reconstruct the measured pixel centre
        /// instead of snapping the depth value to the requested reveal ray.
        func cameraPoint(at point: SIMD4<Float>) -> SIMD3<Float>? {
            guard !closed, point.z < -0.25, let base = CVPixelBufferGetBaseAddress(map),
                  let levels = CVPixelBufferGetBaseAddress(confidence) else { return nil }
            let k = camera.intrinsics, size = camera.imageResolution
            let w = CVPixelBufferGetWidth(map), h = CVPixelBufferGetHeight(map)
            let u = (k[2].x - k[0].x * point.x / point.z) * Float(w) / Float(size.width)
            let v = (k[2].y + k[1].y * point.y / point.z) * Float(h) / Float(size.height)
            guard u >= 0, v >= 0, u < Float(w), v < Float(h) else { return nil }
            let x = Int(u), y = Int(v)
            let level = levels.advanced(by: y * CVPixelBufferGetBytesPerRow(confidence)).assumingMemoryBound(to: UInt8.self)[x]
            guard level == UInt8(ARConfidenceLevel.high.rawValue) else { return nil }
            let z = base.advanced(by: y * CVPixelBufferGetBytesPerRow(map)).assumingMemoryBound(to: Float.self)[x]
            guard z >= 0.25, z <= 4,
                  let p = TechnicalDepthProjection.cameraPoint(
                    pixelX: (Double(x) + 0.5) * size.width / Double(w),
                    pixelY: (Double(y) + 0.5) * size.height / Double(h), depthMetres: Double(z),
                    fx: Double(k[0].x), fy: Double(k[1].y), cx: Double(k[2].x), cy: Double(k[2].y)) else { return nil }
            return SIMD3(Float(p.x),Float(p.y),Float(p.z))
        }

        // One sparse pass per second. Classify actual visible depth points
        // before looking up colour, so furniture cannot paint a wall behind it.
        func samplePalette(frame: ARFrame, room: CapturedRoom, palette: inout StudioScanPalette) {
            let image = frame.capturedImage
            let w = CVPixelBufferGetWidth(image), h = CVPixelBufferGetHeight(image)
            guard w == Int(camera.imageResolution.width), h == Int(camera.imageResolution.height),
                  room.objects.count + room.walls.count + room.doors.count + room.windows.count + room.openings.count < 160,
                  CVPixelBufferLockBaseAddress(image,.readOnly) == kCVReturnSuccess else { return }
            defer { CVPixelBufferUnlockBaseAddress(image,.readOnly) }
            let matrix = CVBufferCopyAttachment(image, kCVImageBufferYCbCrMatrixKey, nil) as? String
            let hd = matrix == (kCVImageBufferYCbCrMatrix_ITU_R_709_2 as String)
            let k = camera.intrinsics
            let objects = room.objects.map { ($0.identifier,$0.transform.inverse,$0.dimensions / 2) }
            let holes = (room.doors + room.windows + room.openings).map { ($0.transform.inverse,$0.dimensions / 2) }
            let walls = room.walls.map { ($0.transform.inverse,$0.dimensions / 2) }
            let floors = room.floors.map { $0.transform.columns.3.y }
            var colors: [StudioScanPalette.Surface:[TechnicalPoint3]] = [:]
            for row in 1..<15 { for col in 1..<21 {
                let x = w * col / 21, y = h * row / 15
                let ray = SIMD4((Float(x)-k[2].x)/k[0].x,(k[2].y-Float(y))/k[1].y,-1,1)
                guard let p = cameraPoint(at:ray) else { continue }
                let world = camera.transform * SIMD4(p,1)
                let key: StudioScanPalette.Surface
                if let object = objects.first(where: { entry in
                    let q = entry.1 * world
                    return abs(q.x) <= entry.2.x + 0.025 && abs(q.y) <= entry.2.y + 0.025 && abs(q.z) <= entry.2.z + 0.025
                }) {
                    guard !floors.contains(where:{ abs($0 - world.y) < 0.05 }) else { continue }
                    key = .object(object.0)
                } else if floors.contains(where:{ abs($0 - world.y) < 0.04 }) {
                    key = .floor
                } else {
                    guard walls.contains(where: { entry in
                        let q = entry.0 * world
                        return abs(q.z) < 0.04 && abs(q.x) < entry.1.x - 0.08 && abs(q.y) < entry.1.y - 0.18
                    }), !holes.contains(where: { entry in
                        let q = entry.0 * world
                        return abs(q.z) < 0.25 && abs(q.x) < entry.1.x + 0.08 && abs(q.y) < entry.1.y + 0.08
                    }) else { continue }
                    key = .wall
                }
                guard let rgb = TechnicalRoomMeshCollector.cameraColor(image,x:x,y:y,kr:hd ? 0.2126 : 0.299,kb:hd ? 0.0722 : 0.114) else { continue }
                colors[key,default:[]].append(rgb)
            } }
            palette.addFrame(colors)
        }

        func supports(_ point:SIMD3<Float>) -> Bool {
            guard !closed,let base = CVPixelBufferGetBaseAddress(map),let levels = CVPixelBufferGetBaseAddress(confidence) else { return false }
            let view = camera.projectPoint(point,orientation:orientation,viewportSize:size)
            guard view.x >= 0, view.x < size.width, view.y >= 0, view.y < size.height else { return false }
            let normalized = CGPoint(x:view.x/size.width,y:view.y/size.height).applying(display)
            guard (0..<1).contains(normalized.x),(0..<1).contains(normalized.y) else { return false }
            let x = Int(normalized.x*Double(CVPixelBufferGetWidth(map))),y = Int(normalized.y*Double(CVPixelBufferGetHeight(map)))
            let level = levels.advanced(by:y*CVPixelBufferGetBytesPerRow(confidence)).assumingMemoryBound(to:UInt8.self)[x]
            guard level == UInt8(ARConfidenceLevel.high.rawValue) else { return false }
            let measured = base.advanced(by:y*CVPixelBufferGetBytesPerRow(map)).assumingMemoryBound(to:Float.self)[x]
            let local = inverse*SIMD4(point,1)
            return local.z < 0 && measured.isFinite && measured > 0 && abs(measured+local.z) <= 0.05
        }
    }
}
#endif
