import Foundation
import GeometryKit

/// Pure, review-only endpoint proposals in metres. This does not fit lines,
/// snap angles, merge source IDs, modify openings or establish measurement error.
public enum EndpointCleanup {
    public struct Wall: Equatable {
        public var id: UUID
        public var segment: Segment2D
        public var isSupported: Bool
        public var isLocked: Bool
        public var openings: [Segment2D]
        public init(id: UUID, segment: Segment2D, isSupported: Bool = true,
                    isLocked: Bool = false, openings: [Segment2D] = []) {
            self.id = id; self.segment = segment; self.isSupported = isSupported
            self.isLocked = isLocked; self.openings = openings
        }
    }
    public struct Settings: Equatable {
        /// Explicit maximum endpoint movement, not scanner uncertainty.
        public var maximumMovement: Double
        public init(maximumMovement: Double = 0.05) { self.maximumMovement = maximumMovement }
    }
    public struct Change: Equatable, Identifiable {
        public var id: UUID { wallID }
        public var wallID: UUID
        public var before: Segment2D
        public var after: Segment2D
    }
    public enum Issue: Equatable { case invalidSettings, invalidGeometry, tooManyWalls }
    public struct Proposal: Equatable {
        public var changes: [Change]
        public var issues: [Issue]
    }

    public static func propose(_ walls: [Wall], settings: Settings = .init()) -> Proposal {
        let tolerance = settings.maximumMovement
        guard tolerance.isFinite, tolerance > 0, tolerance <= 0.1 else {
            return .init(changes: [], issues: [.invalidSettings])
        }
        guard walls.count <= 1000 else { return .init(changes: [], issues: [.tooManyWalls]) }
        func finite(_ segment: Segment2D) -> Bool {
            [segment.start.x, segment.start.y, segment.end.x, segment.end.y].allSatisfy(\.isFinite)
        }
        guard Set(walls.map(\.id)).count == walls.count,
              walls.allSatisfy({ finite($0.segment) && $0.openings.allSatisfy(finite) }) else {
            return .init(changes: [], issues: [.invalidGeometry])
        }
        var changes: [Change] = []
        for wall in walls where wall.isSupported && !wall.isLocked && wall.segment.length > 1e-8 {
            var segment = wall.segment
            for endpoint in 0...1 {
                let point = endpoint == 0 ? wall.segment.start : wall.segment.end
                var candidates: [Point2D] = []
                for other in walls where other.id != wall.id && other.isSupported && other.segment.length > 1e-8 {
                    let a = wall.segment.direction, b = other.segment.direction
                    let cross = a.x*b.y-a.y*b.x
                    guard abs(cross) > sin(10 * .pi/180) else { continue }
                    let delta = other.segment.start-wall.segment.start
                    let distance = (delta.x*b.y-delta.y*b.x)/cross
                    let intersection = wall.segment.start+a*distance
                    let opposite = endpoint == 0 ? wall.segment.end : wall.segment.start
                    // A nearby junction belongs to the nearer end. Otherwise
                    // both ends of a real short return can collapse to it.
                    if intersection.distance(to:point) < intersection.distance(to:opposite),
                       intersection.distance(to:point) <= tolerance && other.segment.distance(to:intersection) <= tolerance {
                        candidates.append(intersection)
                    }
                }
                // Retain a supported intersection, never an average of distinct
                // junctions. Coordinate ordering is independent of wall order.
                let ordered = candidates.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
                guard let target = ordered.first,
                      ordered.allSatisfy({ $0.distance(to:target) < 0.001 }) else { continue }
                if endpoint == 0 { segment.start = target } else { segment.end = target }
            }
            // Existing short returns are real observations: do not require them
            // to grow to 5 cm, and never shorten them below their observed length.
            guard segment.length >= min(0.05,wall.segment.length),
                  max(segment.start.distance(to:wall.segment.start),segment.end.distance(to:wall.segment.end)) > 1e-8,
                  wall.openings.allSatisfy({ segment.distance(to:$0.start) <= 0.01 && segment.distance(to:$0.end) <= 0.01 }) else { continue }
            changes.append(.init(wallID:wall.id,before:wall.segment,after:segment))
        }
        return .init(changes:changes.sorted { $0.wallID.uuidString < $1.wallID.uuidString },issues:[])
    }
}
