import Foundation
import simd

/// Session-only evidence in a fixed opening frame. Never encode the samples,
/// use a frame depth as a wall width, or apply a local value to a whole wall.
struct OpeningRevealReview {
    typealias Point = SIMD3<Float>
    struct Result: Equatable {
        let openingID: UUID
        let wallID: UUID
        let metres: Double
        let spread: Double
    }

    struct Target {
        let opening: ScanSurface
        let host: ScanSurface
        let inverse: simd_float4x4

        init?(_ opening: ScanSurface, host: ScanSurface) {
            guard opening.category == .door || opening.category == .window,
                  opening.parentID == host.id, host.category == .wall, host.id != opening.id,
                  NativeWallFaceReview.verticalExtent(opening) != nil,
                  NativeWallFaceReview.verticalExtent(host) != nil,
                  opening.dimensions.x >= 0.4, opening.dimensions.y >= 0.5,
                  abs(opening.transform.columns.1.y) > 0.9998,
                  abs(host.transform.columns.1.y) > 0.9998 else { return nil }
            let relative = host.transform.inverse * opening.transform
            guard abs(relative.columns.0.x) > 0.9998,
                  abs(relative.columns.3.z) <= 0.04,
                  abs(relative.columns.3.x) + opening.dimensions.x / 2 + 0.25 <= host.dimensions.x / 2,
                  abs(relative.columns.3.y) + opening.dimensions.y / 2 <= host.dimensions.y / 2 + 0.03 else { return nil }
            self.opening = opening
            self.host = host
            inverse = opening.transform.inverse
        }

        func matches(_ other: Target) -> Bool {
            guard opening.id == other.opening.id, host.id == other.host.id,
                  opening.category == other.opening.category else { return false }
            guard WallPatchReview.sameSupport(host,other.host) else { return false }
            for sx: Float in [-0.5,0.5] {
                for sy: Float in [-0.5,0.5] {
                    let p = opening.transform * SIMD4(opening.dimensions.x * sx,opening.dimensions.y * sy,0,1)
                    let q = other.opening.transform * SIMD4(other.opening.dimensions.x * sx,other.opening.dimensions.y * sy,0,1)
                    guard simd_distance(p,q) <= 0.025 else { return false }
                }
            }
            return true
        }
    }

    // Preserve lateral position as well as depth. Two pieces of casing
    // can cover the depth interval while lying on different return planes.
    private struct ReturnHit {
        let depth: Float
        let lateral: Float
    }

    private struct View {
        let camera: Point
        let offset: Float
        let faces: [Float?]
        let rows: [[ReturnHit]]
        var support: Int { rows.reduce(0) { $0 + min(16, $1.count) } }
    }

    let target: Target
    private var views = Array(repeating: [View](), count: 4)
    private var lastTime: Double = -.infinity
    private(set) var conflict = false
    init(target: Target) { self.target = target }

    /// Translating straight along the wall normal repeats the centre ray.
    /// Require a baseline across the observed surface as well as 3D motion.
    static func distinct(_ a: Point, _ b: Point, minimum: Float) -> Bool {
        let delta = a - b
        return simd_length(delta) >= minimum && simd_length(SIMD2(delta.x,delta.y)) >= 0.10
    }

    private static func median(_ values: [Float]) -> Float {
        let v = values.sorted()
        return (v[(v.count - 1) / 2] + v[v.count / 2]) / 2
    }

    /// Sample the wall away from casing and sample the perpendicular return
    /// separately. The callback must return a high-confidence unprojected
    /// depth pixel, in opening-local metres, rather than the requested point.
    mutating func observe(camera: Point, timestamp: Double, sample: (Point) -> Point?) {
        guard !conflict, timestamp.isFinite, timestamp >= 0, timestamp - lastTime >= 0.2,
              simd_length(camera) < 3.5, abs(camera.z) >= 0.45 else { return }
        lastTime = timestamp
        let side: Float = camera.z > 0 ? 1 : -1
        let half = target.opening.dimensions.x / 2
        for j in 0..<2 {
            let sign: Float = j == 0 ? -1 : 1
            let index = (side > 0 ? 2 : 0) + j
            let hostSpace = target.host.transform.inverse * target.opening.transform
            let along = hostSpace.columns.3.x + sign * half * hostSpace.columns.0.x
            let available = target.host.dimensions.x / 2 - along * sign * (hostSpace.columns.0.x < 0 ? -1 : 1)
            // A nearby revisit can improve a poor sightline, but must never
            // count as a second viewpoint or collapse two independent views.
            let nearby = views[index].indices.filter { !Self.distinct(camera,views[index][$0].camera,minimum:0.15) }
            guard nearby.count <= 1 else { continue }
            // Fit four rays onto short wall returns near corners without
            // entering the trim band or borrowing the perpendicular wall.
            let step = min(Float(0.06), (available - 0.14) / 3)
            let stations: [Float] = (0..<4).map { 0.125 + Float($0) * step }
            var faces: [Float?] = []
            var rows: [[ReturnHit]] = []
            for level: Float in [-0.28,0,0.28] {
                let y = level * target.opening.dimensions.y
                var strip: [Point] = []
                // Vary nominal depth to find the visible face even when
                // RoomPlan places its reference plane on the opposite side.
                func collect(at z: Float) {
                    for x in stations {
                        guard let p = sample(.init(sign * (half + x), y, z)),
                              abs(p.y - y) <= 0.09, (0.11...0.35).contains(sign * p.x - half),
                              sign * p.x - half <= available - 0.01,
                              (-0.05...0.62).contains(side * p.z), side * (camera.z - p.z) >= 0.35,
                              !strip.contains(where: { abs($0.x - p.x) < 0.025 }) else { continue }
                        strip.append(p)
                    }
                }
                for z: Float in [0,0.15,0.30,0.45,0.60] { collect(at:side * z) }
                // On short strips, parallax at the nominal depth can put
                // the outermost ray beyond the corner. Reproject all four
                // stations at the observed plane and validate from scratch.
                if available < 0.33, !strip.isEmpty {
                    let provisional = Self.median(strip.map(\.z))
                    strip.removeAll(keepingCapacity:true)
                    collect(at:provisional)
                }
                // A return is useful only with a supported adjacent face
                // in the same frame at this same elevation.
                rows.append([])
                faces.append(nil)
                guard strip.count >= 3 else { continue }
                let center = Self.median(strip.map(\.z))
                let inliers = strip.filter { abs($0.z - center) <= 0.012 }
                let xs = inliers.map(\.x)
                guard inliers.count * 5 >= strip.count * 4, let lo = xs.min(), let hi = xs.max(),
                      hi - lo >= 0.09 else { continue }
                let plane = Self.median(inliers.map(\.z))
                faces[faces.count - 1] = plane
                var depths: [ReturnHit] = []
                // Sweep inward from the measured face. Twice the old sampling
                // density for thin partitions at the same 49-ray budget.
                if half - sign * camera.x > 0.22 {
                    for i in 0...48 {
                        let z = plane - side * Float(i) * 0.0125
                        guard let p = sample(.init(sign * half,y,z)),
                              abs(sign * p.x - half) <= 0.025, abs(p.y - y) <= 0.055,
                              abs(p.z - z) <= 0.025,
                              !depths.contains(where: { abs($0.depth - p.z) < 0.012 }) else { continue }
                        depths.append(ReturnHit(depth:p.z,lateral:sign * p.x - half))
                    }
                }
                rows[rows.count - 1] = depths.sorted { $0.depth < $1.depth }
            }
            let face = faces.compactMap { $0 }
            guard face.count >= 2, let minZ = face.min(), let maxZ = face.max(), maxZ - minZ <= 0.015 else { continue }
            let offset = Self.median(face)
            if views[index].contains(where: { abs($0.offset - offset) > 0.02 }) {
                conflict = true
                return
            }
            let view = View(camera: camera, offset: offset, faces:faces, rows: rows)
            if let i = nearby.first {
                guard view.support > views[index][i].support else { continue }
                views[index].remove(at:i)
            } else if views[index].count >= 6 {
                guard let i = views[index].indices.min(by: { views[index][$0].support < views[index][$1].support }),
                      view.support >= views[index][i].support else { continue }
                views[index].remove(at:i)
            }
            views[index].append(view)
        }
    }

    var hasBothFaces: Bool { views.allSatisfy { $0.count >= 2 } }

    // Each retained return must repeat from another camera position on
    // that side. A single lucky ray must not fill a gap in a partial recess.
    private func repeatedDepths(_ group: [View], row: Int, low: Float, high: Float) -> [ReturnHit] {
        let strips = group.map { view in
            view.rows[row].filter { $0.depth > low + 0.01 && $0.depth < high - 0.01 }
        }.filter { $0.count >= 2 }
        guard strips.count >= 2 else { return [] }
        var repeated: [ReturnHit] = []
        for i in strips.indices {
            for j in strips.indices where j > i {
                var a = 0, b = 0
                let first = strips[i], second = strips[j]
                while a < first.count && b < second.count {
                    let p = first[a], q = second[b]
                    let distance = p.depth - q.depth
                    if abs(distance) <= 0.012 && abs(p.lateral-q.lateral) <= 0.012 {
                        repeated.append(.init(depth:(p.depth+q.depth)/2,lateral:(p.lateral+q.lateral)/2))
                        a += 1
                        b += 1
                    } else if distance < 0 { a += 1 } else { b += 1 }
                }
            }
        }
        return repeated.sorted { $0.depth < $1.depth }
    }

    private func continuousReturn(_ front: [ReturnHit], _ back: [ReturnHit], low: Float, high: Float) -> Bool {
        guard !front.isEmpty, !back.isEmpty else { return false }
        let first = Self.median(front.map(\.lateral)), second = Self.median(back.map(\.lateral))
        guard abs(first-second) <= 0.012 else { return false }
        let center = (first+second)/2
        // Near an edge the two cameras sample different pixel centres.
        // Each must see its own half, and the union must still cover both
        // edges and the interior with the same strict maximum gap.
        let limit = min(Float(0.035),(high-low)*0.4)
        let edgeLimit = min(Float(0.04),(high-low)*0.46)
        var combined = [Float]()
        for (strip,edge) in [(front,low),(back,high)] {
            let valid = strip.filter { abs($0.lateral-center) <= 0.012 }.map(\.depth)
            guard valid.count * 5 >= strip.count * 4,
                  let start = valid.first, let end = valid.last, end-start >= 0.012,
                  min(abs(start-edge),abs(end-edge)) <= edgeLimit else { return false }
            combined += valid
        }
        combined += [low,high]
        combined.sort()
        return zip(combined,combined.dropFirst()).allSatisfy { $1-$0 <= limit }
    }

    var result: Result? {
        guard !conflict, hasBothFaces, let wall = target.opening.parentID else { return nil }
        let offsets = views.map { Self.median($0.map(\.offset)) }
        let left = offsets[2] - offsets[0], right = offsets[3] - offsets[1]
        guard (0.08...0.60).contains(left), (0.08...0.60).contains(right),
              abs(left - right) <= 0.015, abs(offsets[0] - offsets[1]) <= 0.015,
              abs(offsets[2] - offsets[3]) <= 0.015 else { return nil }
        // Pair only measurements made at the same elevation. A median
        // across heights before subtraction can hide a tapered return.
        var intervals: [Float] = []
        var widths: [Float] = []
        for row in 0..<3 {
            var pair: [Float] = []
            for j in 0..<2 {
                let lower = views[j].compactMap { $0.faces[row] }
                let upper = views[j+2].compactMap { $0.faces[row] }
                guard lower.count >= 2, upper.count >= 2 else { continue }
                let low = Self.median(lower), high = Self.median(upper)
                guard (0.08...0.60).contains(high-low) else { return nil }
                // Include disagreement even at a level with an occluded
                // jamb. Never discard a conflicting face to get a value.
                for a in lower { for b in upper { intervals.append(b-a) } }
                let front = repeatedDepths(views[j],row:row,low:low,high:high)
                let back = repeatedDepths(views[j+2],row:row,low:low,high:high)
                if continuousReturn(front,back,low:low,high:high) {
                    pair.append(high-low)
                }
            }
            if pair.count == 2 {
                guard abs(pair[0]-pair[1]) <= 0.015 else { return nil }
                widths.append((pair[0]+pair[1])/2)
            }
        }
        guard widths.count >= 2, let narrow = intervals.min(), let wide = intervals.max(),
              wide - narrow <= 0.020 else { return nil }
        return Result(openingID: target.opening.id, wallID: wall,
                      metres: Double(Self.median(widths)), spread: Double(wide - narrow))
    }
}

extension OpeningRevealReview {
    /// Rebind only to unchanged final observations. The local estimate is
    /// useful for this opening, never a replacement for locked geometry.
    struct Summary {
        struct Entry: Identifiable {
            let opening: Opening
            let wall: Wall
            let result: Result
            var id: UUID { opening.id }
        }
        let captureID: UUID
        let entries: [Entry]
        private let patches: [UUID:(Wall,[Opening],WallPatchReview.Result)]
        func patch(for id: UUID, in room: FloorPlan) -> WallPatchReview.Result? {
            guard let (wall,openings,result) = patches[id], room.walls.contains(wall),
                  room.openings == openings else { return nil }
            return result
        }

        init(captureID: UUID, reviews: [UUID: OpeningRevealReview], scans: [ScanInput], house: House, wallReviews: [UUID:WallPatchReview] = [:]) {
            self.captureID = captureID
            let surfaces = Dictionary(grouping: scans.flatMap(\.surfaces), by: \.id)
            let rooms = house.allRooms
            var valid: [UUID:(Wall,[Opening],WallPatchReview.Result)] = [:]
            for (id,review) in wallReviews {
                guard let final = surfaces[id], final.count == 1,
                      let value = review.updated(for:final[0])?.result else { continue }
                let matches = rooms.filter { $0.walls.contains(where: { $0.id == id }) }
                guard matches.count == 1, let room = matches.first,
                      let wall = room.walls.first(where: { $0.id == id }),
                      RoomMeasurements.supportedThickness(for:wall) == nil,
                      let scan = scans.first(where: { $0.walls.contains(where: { $0.id == id }) }),
                      review.clear(in:scan) else { continue }
                valid[id] = (wall,room.openings,value)
            }
            patches = valid
            entries = reviews.values.compactMap { review -> Entry? in
                guard let result = review.result,
                      let openings = surfaces[result.openingID], openings.count == 1,
                      let hosts = surfaces[result.wallID], hosts.count == 1,
                      let target = Target(openings[0], host: hosts[0]), review.target.matches(target) else { return nil }
                let matches = rooms.flatMap { room in
                    room.openings.filter { $0.id == result.openingID && $0.wallID == result.wallID }.map { (room,$0) }
                }
                guard matches.count == 1, let (room, opening) = matches.first,
                      let wall = room.walls.first(where: { $0.id == result.wallID }),
                      RoomMeasurements.supportedThickness(for: wall) == nil else { return nil }
                return Entry(opening: opening, wall: wall, result: result)
            }.sorted { $0.id.uuidString < $1.id.uuidString }
        }

        func value(for openingID: UUID, in room: FloorPlan) -> Result? {
            guard let entry = entries.first(where: { $0.id == openingID }),
                  room.openings.contains(entry.opening), room.walls.contains(entry.wall) else { return nil }
            return entry.result
        }
    }
}

/// Local finished-face separation on the same tracked partition. Only
/// fitted planes survive a frame. A local patch never sets a whole-wall width.
struct WallPatchReview {
    typealias Point = SIMD3<Float>
    struct Result: Equatable {
        let metres: Double
        let spread: Double
        let distanceFromNearEnd: Double
    }
    struct Mask {
        let local: simd_float4x4
        let half: Point
        let opening: Bool

        func excludes(_ p: Point) -> Bool {
            let q = local * SIMD4(p,1)
            let margin: Float = opening ? 0.12 : 0.05
            return abs(q.x) <= half.x + margin && abs(q.y) <= half.y + margin &&
                abs(q.z) <= half.z + (opening ? 0.65 : margin)
        }
    }
    private struct View {
        let eye: Point
        let plane: ObservedPlaneFit.Plane
        func depth(_ x: Double, _ y: Double) -> Double {
            -plane.signedDistance(.init(x:x,y:y,z:0)) / plane.normal.z
        }
    }
    let wall: ScanSurface
    let offset: Float
    var transform: simd_float4x4 {
        var matrix = wall.transform
        matrix.columns.3 += matrix.columns.0 * offset
        return matrix
    }
    private(set) var distanceFromNearEnd: Double
    var hasEvidence: Bool { views.contains { !$0.isEmpty } }
    var completedSides: Int { views.filter { $0.count >= 2 }.count }

    /// Pick a site from the optical axis once. Both faces then use the
    /// same world location even when the user turns around the partition.
    static func aimed(at wall: ScanSurface, camera: simd_float4x4) -> Self? {
        let local = wall.transform.inverse * camera
        let eye = local.columns.3, forward = -local.columns.2
        guard abs(forward.z) > 0.75 else { return nil }
        let distance = -eye.z / forward.z
        guard (0.5...3.2).contains(distance) else { return nil }
        let x = eye.x + forward.x * distance
        let limit = wall.dimensions.x/2 - 0.6
        guard limit >= 0, abs(x) <= limit + 0.3 else { return nil }
        let station = min(limit,max(-limit,(x*4).rounded()/4))
        return Self(wall,offset:station)
    }
    private var views = [[View](),[View]()]
    private var last = -Double.infinity
    private(set) var conflict = false
    private static let stations = [(0.0,0.0),(-0.4,-0.4),(-0.4,0.4),(0.4,-0.4),(0.4,0.4)]

    init?(_ wall: ScanSurface, offset: Float = 0) {
        guard wall.category == .wall, offset.isFinite, abs(offset) <= wall.dimensions.x/2 - 0.6, wall.dimensions.x >= 1.2, wall.dimensions.y >= 1.5,
              NativeWallFaceReview.verticalExtent(wall) != nil,
              abs(wall.transform.columns.1.y) > 0.9998 else { return nil }
        self.wall = wall
        self.offset = offset
        distanceFromNearEnd = Double(wall.dimensions.x/2 - abs(offset))
    }

    /// As RoomPlan discovers an endpoint, the wall origin can move along
    /// its length. Require the entire original rectangle to remain on the
    /// updated plane. Always compare with the original, never chain drift.
    static func sameSupport(_ original: ScanSurface, _ current: ScanSurface) -> Bool {
        guard current.id == original.id, current.category == .wall,
              NativeWallFaceReview.verticalExtent(current) != nil,
              abs(current.transform.columns.1.y) > 0.9998 else { return false }
        let relative = current.transform.inverse * original.transform
        guard relative.columns.0.x > 0.9998, relative.columns.1.y > 0.9998 else { return false }
        for x: Float in [-0.5,0.5] {
            for y: Float in [-0.5,0.5] {
                let corner = relative * SIMD4(original.dimensions.x*x,original.dimensions.y*y,0,1)
                guard abs(corner.z) <= 0.012,
                      abs(corner.x) <= current.dimensions.x/2 + 0.025,
                      abs(corner.y) <= current.dimensions.y/2 + 0.025 else { return false }
            }
        }
        return true
    }

    func matches(_ current: ScanSurface) -> Bool { updated(for:current) != nil }

    func updated(for current: ScanSurface) -> Self? {
        guard Self.sameSupport(wall,current) else { return nil }
        let site = current.transform.inverse * transform.columns.3
        let clearance = current.dimensions.x/2 - abs(site.x)
        guard clearance >= 0.5999, current.dimensions.y/2 - abs(site.y) >= 0.575 else { return nil }
        var copy = self
        copy.distanceFromNearEnd = Double(clearance)
        return copy
    }

    func masks(in scan: ScanInput) -> [Mask] {
        let apertures = scan.surfaces.filter { $0.category.isOpening }.map {
            Mask(local:$0.transform.inverse * transform,half:$0.dimensions/2,opening:true)
        }
        return apertures + scan.objects.map {
            Mask(local:$0.transform.inverse * transform,half:$0.dimensions/2,opening:false)
        }
    }

    // Check again after RoomPlan updates its opening and object inventory.
    func clear(in scan: ScanInput) -> Bool {
        // Another tracked wall through the patch can mean two different
        // partitions or a narrow void. Never certify that gap as one wall.
        if let lower = views[0].first, let upper = views[1].first {
            for other in scan.walls where other.id != wall.id {
                let local = transform.inverse * other.transform
                guard abs(local.columns.2.z) > 0.98 else { continue }
                let center = local.columns.3
                if abs(center.x) <= other.dimensions.x/2 + 0.4,
                   abs(center.y) <= other.dimensions.y/2 + 0.4,
                   Double(center.z) > lower.depth(0,0) + 0.02,
                   Double(center.z) < upper.depth(0,0) - 0.02 { return false }
            }
        }
        let obstacles = masks(in:scan)
        for group in views {
            guard let view = group.first else { continue }
            for i in -2...2 {
                for j in -2...2 {
                    let x = Double(i)*0.2, y = Double(j)*0.2
                    let p = Point(Float(x),Float(y),Float(view.depth(x,y)))
                    if obstacles.contains(where: { $0.excludes(p) }) { return false }
                }
            }
        }
        return true
    }

    mutating func observe(camera: Point, timestamp: Double, masks: [Mask] = [], sample: (Point) -> Point?) {
        guard !conflict, timestamp.isFinite, timestamp >= 0, timestamp - last >= 0.24,
              abs(camera.z) >= 0.65, simd_length(camera) <= 3.2,
              abs(camera.z) > 0.75 * simd_length(camera) else { return }
        last = timestamp
        let side = camera.z > 0 ? 1 : 0
        let sign: Float = side == 1 ? 1 : -1
        guard views[side].allSatisfy({ OpeningRevealReview.distinct($0.eye,camera,minimum:0.18) }) else { return }
        // One invalid centre pixel should not discard an otherwise clear
        // patch. Find a robust initial depth, then verify the full grid.
        let seeds: [Point] = [.zero, .init(0.14,0,0), .init(-0.14,0,0), .init(0,0.14,0), .init(0,-0.14,0)]
        var depths: [Float] = []
        for probe in seeds {
            guard let hit = sample(probe), abs(hit.x) < 0.4, abs(hit.y) < 0.4,
                  (-0.04...0.61).contains(sign * hit.z), sign * (camera.z-hit.z) >= 0.5,
                  !masks.contains(where:{ $0.excludes(hit) }) else { continue }
            depths.append(hit.z)
        }
        guard depths.count >= 3 else { return }
        depths.sort()
        let seed = depths[depths.count/2]
        var points = [TechnicalPoint3]()
        for i in -2...2 {
            for j in -2...2 {
                let request = Point(Float(i)*0.2,Float(j)*0.2,seed)
                guard let p = sample(request), simd_distance(p,request) <= 0.055,
                      !masks.contains(where: { $0.excludes(p) }) else { continue }
                points.append(.init(x:Double(p.x),y:Double(p.y),z:Double(p.z)))
            }
        }
        guard points.count >= 21, let plane = ObservedPlaneFit.fit(points,tolerance:0.01),
              plane.inlierCount >= 21, abs(plane.normal.z) >= 0.9995 else { return }
        let supported = points.filter { abs(plane.signedDistance($0)) <= 0.01 }
        for x in [-1.0,1.0] {
            for y in [-1.0,1.0] {
                guard supported.filter({ $0.x*x > 0.12 && $0.y*y > 0.12 }).count >= 3 else { return }
            }
        }
        let view = View(eye: camera,plane: plane)
        for previous in views[side] {
            for (x,y) in Self.stations where abs(previous.depth(x,y) - view.depth(x,y)) > 0.015 {
                conflict = true
                return
            }
        }
        if views[side].count < 5 { views[side].append(view) }
    }

    var result: Result? {
        guard !conflict, views.allSatisfy({ $0.count >= 2 }) else { return nil }
        var distances = [Double]()
        var centers = [Double]()
        for a in views[0] {
            for b in views[1] {
                let lower = a.depth(0,0), upper = b.depth(0,0)
                // RoomPlan's reference must coincide with one face or the
                // midplane. Do not combine two unrelated depth layers.
                guard min(abs(lower),abs(upper),abs((lower+upper)/2)) <= 0.025 else { return nil }
                let scale = (abs(a.plane.normal.z) + abs(b.plane.normal.z)) / 2
                centers.append((upper-lower)*scale)
                for (x,y) in Self.stations {
                    distances.append((b.depth(x,y)-a.depth(x,y))*scale)
                }
            }
        }
        guard let lo = distances.min(), let hi = distances.max(),
              lo >= 0.08, hi <= 0.60, hi-lo <= 0.020 else { return nil }
        centers.sort()
        return Result(metres:(centers[(centers.count-1)/2]+centers[centers.count/2])/2,spread:hi-lo,
                      distanceFromNearEnd:distanceFromNearEnd)
    }
}
