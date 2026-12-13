import Foundation

struct HouseWallSettings {
    var exteriorThickness = FloorPlan.defaultWallThickness
    var interiorThickness = FloorPlan.defaultWallThickness
    var maximumAngle = 3.0 * Double.pi / 180
    var maximumGap = 0.5
    var minimumOverlap = 0.3
}

struct ResolvedWall {
    enum WallType { case exterior, interior }
    enum ThicknessSource { case measured, entered, assumed, defaultValue }
    var id: Int
    var segment: Segment2D
    var footprints: [[Point2D]] = []
    let thickness: Double
    let wallType: WallType
    let thicknessSource: ThicknessSource
    let roomIdsOnSideA: Set<UUID>
    let roomIdsOnSideB: Set<UUID>
    let sourceWallIds: Set<UUID>
}

/// Derived geometry only. Original room polygons and packages remain untouched.
struct HouseWallGraph {
    struct OpeningHost {
        let roomID: UUID
        let openingID: UUID
        let wallIDs: [Int]
    }
    let walls: [ResolvedWall]
    let openingHosts: [OpeningHost]

    func hostThickness(roomID: UUID, openingID: UUID) -> Double {
        let host = openingHosts.first { $0.roomID == roomID && $0.openingID == openingID }
        return walls.first { host?.wallIDs.contains($0.id) == true }?.thickness ?? FloorPlan.defaultWallThickness
    }

    func panelOwner(roomID: UUID, opening: Opening, house: House) -> Bool {
        let hosts = openingHosts.first { $0.roomID == roomID && $0.openingID == opening.id }?.wallIDs ?? []
        guard !hosts.isEmpty else { return true }
        var accepted: [(Opening.Kind, Point2D, [Int])] = []
        for room in house.allRooms {
            for candidate in room.openings {
                let candidateHosts = openingHosts.first { $0.roomID == room.id && $0.openingID == candidate.id }?.wallIDs ?? []
                let center = room.transform.apply(candidate.center)
                let duplicate = accepted.contains {
                    $0.0 == candidate.kind && $0.1.distance(to: center) <= 0.5 &&
                    !Set($0.2).isDisjoint(with: candidateHosts)
                }
                if room.id == roomID && candidate.id == opening.id { return !duplicate }
                if !duplicate { accepted.append((candidate.kind, center, candidateHosts)) }
            }
        }
        return true
    }

    private struct Source {
        let roomID: UUID
        let wallID: UUID
        let segment: Segment2D
        let inward: Point2D
        let thickness: Double
        let provenance: SharedWallMeasurement.Source?
    }

    init(house: House, settings: HouseWallSettings = HouseWallSettings()) {
        if house.stories.count > 1 {
            var all: [ResolvedWall] = [],hosts: [OpeningHost] = []
            for story in house.stories {
                let graph = Self(house:House(id:house.id,name:house.name,stories:[story]),settings:settings),offset = all.count
                all += graph.walls.map { wall in var copy = wall; copy.id += offset; return copy }
                hosts += graph.openingHosts.map { OpeningHost(roomID:$0.roomID,openingID:$0.openingID,wallIDs:$0.wallIDs.map { $0+offset }) }
            }
            walls = all; openingHosts = hosts; return
        }
        var sources: [Source] = []
        for room in house.allRooms {
            let polygon = room.floorPolygon.map(room.transform.apply)
            for wall in room.walls where wall.length > 0.000001 {
                let segment = Segment2D(start: room.transform.apply(wall.start), end: room.transform.apply(wall.end))
                let normal = segment.leftNormal
                let probe = segment.midpoint + normal * 0.02
                let inward = Polygon2D.contains(polygon, probe) ? normal : normal * -1
                sources.append(Source(roomID:room.id,wallID:wall.id,segment:segment,inward:inward,thickness:wall.thickness,provenance:wall.thicknessProvenance))
            }
        }
        var cuts = sources.map { [0.0, $0.segment.length] }
        var matches: [(Int, Int)] = []
        for i in sources.indices {
            for j in sources.indices where j > i {
                let a = sources[i], b = sources[j]
                guard a.roomID != b.roomID else { continue }
                let direction = a.segment.direction
                let cosine = min(1, abs(Self.dot(direction, b.segment.direction)))
                guard acos(cosine) < settings.maximumAngle else { continue }
                // Only opposing room faces can bound a party wall.
                guard Self.dot(a.inward, b.inward) < 0 else { continue }
                let gap = abs(Self.dot(b.segment.midpoint - a.segment.midpoint, a.segment.leftNormal))
                guard gap <= settings.maximumGap else { continue }
                let b0 = Self.dot(b.segment.start - a.segment.start, direction)
                let b1 = Self.dot(b.segment.end - a.segment.start, direction)
                let low = max(0, min(b0, b1)), high = min(a.segment.length, max(b0, b1))
                guard high - low >= settings.minimumOverlap else { continue }
                cuts[i] += [low, high]
                let first = a.segment.start + direction * low
                let last = a.segment.start + direction * high
                cuts[j] += [Self.dot(first - b.segment.start, b.segment.direction),
                            Self.dot(last - b.segment.start, b.segment.direction)]
                matches.append((i, j))
            }
        }
        var resolved: [ResolvedWall] = []
        for i in sources.indices {
            let source = sources[i]
            let stops = Array(Set(cuts[i].map { min(source.segment.length, max(0, $0)) })).sorted()
            for (low, high) in zip(stops, stops.dropFirst()) where high - low > 0.000001 {
                let midpoint = source.segment.start + source.segment.direction * ((low + high) / 2)
                let peers = matches.compactMap { pair -> Int? in
                    let peer: Int
                    if pair.0 == i { peer = pair.1 }
                    else if pair.1 == i { peer = pair.0 }
                    else { return nil }
                    let other = sources[peer].segment
                    let along = Self.dot(midpoint - other.start, other.direction)
                    return along >= -0.000001 && along <= other.length + 0.000001 ? peer : nil
                }
                if peers.contains(where: { $0 < i }) { continue }
                let peer = peers.first.map { sources[$0] }
                let gap = peer.map { abs(Self.dot($0.segment.midpoint - midpoint, source.segment.leftNormal)) }
                let measured = gap.map { $0 >= 0.05 && $0 <= 0.50 } ?? false
                let entered = ([source.thickness]+peers.map { sources[$0].thickness }).filter {
                    $0.isFinite && $0 > 0 && $0 <= 2 && abs($0-FloorPlan.defaultWallThickness) > 0.000001
                }.max()
                var certified:[Source] = []
                let contributors:[Source] = [source]+peers.map { sources[$0] }
                for item in contributors {
                    guard let provenance = item.provenance,provenance != SharedWallMeasurement.Source.unknown,
                          item.thickness.isFinite,item.thickness > 0,item.thickness <= 2 else { continue }
                    certified.append(item)
                }
                let preferred:Source? = certified.first(where:{ $0.provenance == SharedWallMeasurement.Source.manuallyVerified }) ?? certified.first
                let fallbackThickness:Double = measured ? (gap ?? settings.interiorThickness) : (peer == nil ? settings.exteriorThickness : settings.interiorThickness)
                let thickness:Double = preferred?.thickness ?? entered ?? fallbackThickness
                let thicknessSource:ResolvedWall.ThicknessSource
                if let provenance = preferred?.provenance {
                    switch provenance {
                    case .manuallyVerified: thicknessSource = .entered
                    case .estimatedFromBothRooms: thicknessSource = .measured
                    case .assumed,.unknown: thicknessSource = .assumed
                    }
                } else { thicknessSource = entered != nil ? .entered : measured ? .assumed : .defaultValue }
                let offset: Point2D
                if let peer {
                    offset = source.segment.leftNormal * (Self.dot(peer.segment.midpoint - midpoint, source.segment.leftNormal) / 2)
                } else {
                    offset = source.inward * (-thickness / 2)
                }
                let segment = Segment2D(start: source.segment.start + source.segment.direction * low + offset,
                                        end: source.segment.start + source.segment.direction * high + offset)
                let positive = Self.dot(source.inward, segment.leftNormal) > 0
                let own: Set<UUID> = [source.roomID]
                let other = Set(peers.map { sources[$0].roomID })
                resolved.append(ResolvedWall(id: resolved.count, segment: segment, thickness: thickness,
                    wallType: peer == nil ? .exterior : .interior,
                    thicknessSource: thicknessSource,
                    roomIdsOnSideA: positive ? own : other, roomIdsOnSideB: positive ? other : own,
                    sourceWallIds: Set([source.wallID] + peers.map { sources[$0].wallID })))
            }
        }
        WallJunctions.resolve(&resolved)
        walls = resolved
        openingHosts = house.allRooms.flatMap { room in
            room.openings.map { opening in
                let center = room.transform.apply(opening.center)
                let candidates = resolved.filter {
                    $0.sourceWallIds.contains(opening.wallID ?? opening.id) &&
                    ($0.roomIdsOnSideA.contains(room.id) || $0.roomIdsOnSideB.contains(room.id))
                }
                let hosts = candidates.filter {
                    let along = Self.dot(center - $0.segment.start, $0.segment.direction)
                    return along + opening.width / 2 > 0 && along - opening.width / 2 < $0.segment.length
                }
                let physicalHosts = hosts.flatMap { host -> [ResolvedWall] in
                    guard host.footprints.isEmpty else { return [host] }
                    // Repeated semantic regions can retain the same source
                    // surface after its duplicate solid was subtracted. Only
                    // an equivalent piece of that source can own its opening.
                    let owners = resolved.filter { owner in
                        !owner.footprints.isEmpty && !owner.sourceWallIds.isDisjoint(with:host.sourceWallIds) &&
                        abs(owner.thickness-host.thickness)<1e-8 &&
                        abs(Self.dot(owner.segment.direction,host.segment.direction))>1-1e-10 &&
                        owner.segment.distance(to:host.segment.midpoint)<1e-6 &&
                        host.segment.distance(to:owner.segment.midpoint)<1e-6
                    }
                    let along = Self.dot(center-host.segment.start,host.segment.direction)
                    let low = max(0,along-opening.width/2),high = min(host.segment.length,along+opening.width/2)
                    let intervals = owners.map { owner -> (Double,Double) in
                        let a = Self.dot(owner.segment.start-host.segment.start,host.segment.direction)
                        let b = Self.dot(owner.segment.end-host.segment.start,host.segment.direction)
                        return (min(a,b),max(a,b))
                    }.sorted {$0.0<$1.0}
                    var covered = low
                    for interval in intervals where interval.1>covered {
                        if interval.0>covered+1e-6 { break }
                        covered = max(covered,interval.1)
                    }
                    // Retain the unresolved host if any observed overlap would
                    // disappear. A shorter same-source piece is not sufficient.
                    return !owners.isEmpty && high>low && covered>=high-1e-6 ? owners : [host]
                }
                let ids = Set(physicalHosts.map(\.id))
                return OpeningHost(roomID: room.id, openingID: opening.id, wallIDs: ids.sorted())
            }
        }
    }

    private static func dot(_ a: Point2D, _ b: Point2D) -> Double { a.x * b.x + a.y * b.y }
}
