import Foundation

/// Joint proper-rigid least squares over independently captured source groups.
/// Rooms belonging to one capture move together; good clear dimensions survive.
enum JointRoomPlacement {
    enum Failure:Error { case ambiguousSource, disconnected, invalidEvidence, inconsistent, notConverged }
    struct Group:Identifiable { var id:String;var roomIDs:Set<UUID>;var house:House }
    struct Pair:Codable,Equatable { var first:Point2D;var second:Point2D }
    struct Constraint:Codable,Equatable { var first:String;var second:String;var pairs:[Pair] }
    struct Record:Codable,Equatable {
        var anchor:String
        var constraints:[Constraint]
        var corrections:[String:Transform2D]
        var maximumResidual:Double
        var source = "entered"
        var method = "confirmedFeatureMatchesJointRigidLeastSquares"
        var accuracyMm:Double? = nil
    }
    static func groups(_ floor:ProjectLayoutRevision.Floor) throws -> [Group] {
        // A registered envelope and manually classified footprint are already in
        // floor space. Their source ownership must be resolved before moving
        // only part of that space; never leave roofs/voids behind silently.
        guard floor.envelope == nil,(floor.architecturalFeatures ?? []).isEmpty,
              (floor.alternativeRoomIDs ?? []).isEmpty else { throw Failure.ambiguousSource }
        var records = floor.roomRegistrations ?? []
        // Historical registrations retain source ownership after a field-based
        // placement, but are never restored as current independent evidence.
        for record in (floor.fieldPlacementCorrections ?? []).reversed().flatMap(\.invalidatedRegistrations) where !records.contains(where:{$0.source == record.source}) {
            records.append(record)
        }
        if floor.sources.count == 1,records.isEmpty {
            let rooms = floor.observationHouse.allRooms
            guard rooms.allSatisfy({ $0.joinedFromRoomIDs == nil }) else { throw Failure.ambiguousSource }
            // Continuous Finish-once scans may accumulate relative room drift.
            // Correct their placements jointly without changing local lengths.
            return rooms.sorted { $0.id.uuidString < $1.id.uuidString }.map { room in
                .init(id:"room:"+room.id.uuidString,roomIDs:[room.id],house:House(room:room))
            }
        }
        let registered = Set(records.map(\.source))
        let bases = floor.sources.filter { !registered.contains($0) }
        guard bases.count == 1,Set(floor.sources).count == floor.sources.count else { throw Failure.ambiguousSource }
        var rooms:[String:[FloorPlan]] = [:]
        for room in floor.observationHouse.allRooms {
            guard room.joinedFromRoomIDs == nil else { throw Failure.ambiguousSource }
            let candidates = records.filter { $0.roomIDs.contains(room.id) || $0.roomIDs.contains(room.sourceCaptureID ?? room.id) }
            guard candidates.count <= 1 else { throw Failure.ambiguousSource }
            let reference = candidates.first?.source ?? bases[0]
            rooms[reference.id,default:[]].append(room)
        }
        return rooms.keys.sorted().map { key in
            let members = rooms[key] ?? []
            return .init(id:key,roomIDs:Set(members.map(\.id)),house:House(name:members.map(\.name).joined(separator:" / "),stories:[.init(index:floor.order,rooms:members)]))
        }
    }
    static func solve(groups:[Group],constraints:[Constraint],anchor:String,tolerance:Double = 0.1) throws -> Record {
        let ids = Set(groups.map(\.id))
        guard groups.count >= 2,groups.count <= 30,ids.count == groups.count,ids.contains(anchor),
              constraints.count <= 200,!constraints.isEmpty,tolerance.isFinite,(0.001...0.1).contains(tolerance) else { throw Failure.invalidEvidence }
        var connected:Set<String> = [anchor]
        for constraint in constraints {
            guard constraint.first != constraint.second,ids.contains(constraint.first),ids.contains(constraint.second),constraint.pairs.count >= 2,constraint.pairs.count <= 100 else { throw Failure.invalidEvidence }
            _ = try RoomFeatureAlignment.solve(constraint.pairs.map { .init(local:$0.first,floor:$0.second) },maximumResidual:tolerance)
        }
        for _ in groups.indices {
            for c in constraints where connected.contains(c.first) || connected.contains(c.second) { connected.insert(c.first);connected.insert(c.second) }
        }
        guard connected == ids else { throw Failure.disconnected }
        var poses = Dictionary(uniqueKeysWithValues:ids.map { ($0,Transform2D.identity) }),converged = false
        for _ in 0..<200 {
            var change = 0.0
            for id in ids.sorted() where id != anchor {
                var matches:[RoomFeatureAlignment.Match] = []
                for c in constraints {
                    if c.first == id,let other = poses[c.second] { matches += c.pairs.map { .init(local:$0.first,floor:other.apply($0.second)) } }
                    if c.second == id,let other = poses[c.first] { matches += c.pairs.map { .init(local:$0.second,floor:other.apply($0.first)) } }
                }
                let fit = try RoomFeatureAlignment.solve(matches,maximumResidual:1_000_000).transform
                let previous = poses[id] ?? .identity
                let angleChange = atan2(sin(previous.rotation-fit.rotation),cos(previous.rotation-fit.rotation))
                change = max(change,max(previous.translation.distance(to:fit.translation),abs(angleChange)))
                poses[id] = fit
            }
            if change < 1e-8 { converged = true;break }
        }
        guard converged else { throw Failure.notConverged }
        let residual = constraints.flatMap { c in c.pairs.map { (poses[c.first] ?? .identity).apply($0.first).distance(to:(poses[c.second] ?? .identity).apply($0.second)) } }.max() ?? .infinity
        guard residual <= tolerance else { throw Failure.inconsistent }
        return .init(anchor:anchor,constraints:constraints,corrections:poses,maximumResidual:residual)
    }
    static func applying(_ record:Record,to floor:ProjectLayoutRevision.Floor) throws -> ProjectLayoutRevision.Floor {
        let grouped = try groups(floor)
        let verified = try solve(groups:grouped,constraints:record.constraints,anchor:record.anchor)
        guard abs(verified.maximumResidual-record.maximumResidual) < 1e-7,verified.corrections == record.corrections,
              record.accuracyMm == nil else { throw Failure.invalidEvidence }
        var result = floor
        for group in grouped {
            guard let correction = record.corrections[group.id] else { throw Failure.invalidEvidence }
            let moved = correction.translation.length > 1e-8 || abs(correction.rotation) > 1e-8
            if moved && (floor.wallMeasurements ?? []).contains(where:{ $0.locked && !Set($0.roomIDs).isDisjoint(with:group.roomIDs) && $0.roomIDs.contains(where:{ !group.roomIDs.contains($0) }) }) {
                throw Failure.inconsistent
            }
            for si in result.house.stories.indices { for ri in result.house.stories[si].rooms.indices where group.roomIDs.contains(result.house.stories[si].rooms[ri].id) {
                let original = result.house.stories[si].rooms[ri].transform
                result.house.stories[si].rooms[ri].transform = .init(translation:correction.apply(original.translation),rotation:original.rotation+correction.rotation)
            } }
        }
        // Retain original source matches for tracing, but do not reuse their
        // residuals as independent thickness evidence after changing the frame.
        result.jointPlacement = record
        result.wallMeasurements = result.wallMeasurements?.map { measurement in
            guard measurement.source == .estimatedFromBothRooms,!measurement.locked else { return measurement }
            var value = measurement;value.source = .assumed;value.spread = nil;return value
        }
        return result
    }
}
