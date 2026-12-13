import Foundation

/// Joint proper-rigid least squares over independently captured source groups.
/// Rooms belonging to one capture move together; good clear dimensions survive.
enum JointRoomPlacement {
    enum Failure:Error { case ambiguousSource, disconnected, invalidEvidence, inconsistent, notConverged }
    struct Group:Identifiable { var id:String;var roomIDs:Set<UUID>;var house:House }
    struct Pair:Codable,Equatable,Hashable { var first:Point2D;var second:Point2D }
    struct Constraint:Codable,Equatable,Hashable { var first:String;var second:String;var pairs:[Pair] }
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
        var pairFits:[Transform2D] = []
        for constraint in constraints {
            guard constraint.first != constraint.second,ids.contains(constraint.first),ids.contains(constraint.second),constraint.pairs.count >= 2,constraint.pairs.count <= 100 else { throw Failure.invalidEvidence }
            pairFits.append(try RoomFeatureAlignment.solve(constraint.pairs.map { .init(local:$0.first,floor:$0.second) },maximumResidual:tolerance).transform)
        }
        for _ in groups.indices {
            for c in constraints where connected.contains(c.first) || connected.contains(c.second) { connected.insert(c.first);connected.insert(c.second) }
        }
        guard connected == ids else { throw Failure.disconnected }
        func compose(_ outer:Transform2D,_ inner:Transform2D) -> Transform2D {
            .init(translation:outer.apply(inner.translation),rotation:outer.rotation+inner.rotation)
        }
        func inverse(_ pose:Transform2D) -> Transform2D {
            let rotation = Transform2D(translation:.zero,rotation:-pose.rotation)
            return .init(translation:rotation.apply(pose.translation * -1),rotation:-pose.rotation)
        }
        // Establish an anchor-connected rigid pose from the already verified
        // pair fits. Starting every source at identity makes even exact long
        // chains converge too slowly, especially with large translations.
        // This is initialization only: every connection is still refined and
        // checked below, so a spanning path cannot hide a conflicting cycle.
        var poses:[String:Transform2D] = [anchor:.identity]
        for _ in groups.indices {
            for (index,c) in constraints.enumerated() {
                if poses[c.first] == nil,let second = poses[c.second] {
                    poses[c.first] = compose(second,pairFits[index])
                } else if poses[c.second] == nil,let first = poses[c.first] {
                    poses[c.second] = compose(first,inverse(pairFits[index]))
                }
            }
        }
        guard poses.count == ids.count else { throw Failure.disconnected }
        let variables = ids.sorted().filter {$0 != anchor}
        let offsets = Dictionary(uniqueKeysWithValues:variables.enumerated().map {($0.element,$0.offset*3)})
        let dimension = variables.count*3
        var observations:[String:[Point2D]] = [:]
        for c in constraints {
            observations[c.first,default:[]] += c.pairs.map(\.first)
            observations[c.second,default:[]] += c.pairs.map(\.second)
        }
        let centers = observations.mapValues {points in points.reduce(.zero,+)*(1/Double(points.count))}
        func objective(_ values:[String:Transform2D]) -> Double {
            constraints.reduce(0) { total,c in
                total+c.pairs.reduce(0) { sum,pair in
                    let delta = (values[c.first] ?? .identity).apply(pair.first)-(values[c.second] ?? .identity).apply(pair.second)
                    return sum+delta.x*delta.x+delta.y*delta.y
                }
            }
        }
        var converged = false
        for _ in 0..<50 {
            try Task.checkCancellation()
            var h = Array(repeating:0.0,count:dimension*dimension),g = Array(repeating:0.0,count:dimension)
            for c in constraints {
                guard let first = poses[c.first],let second = poses[c.second] else { throw Failure.disconnected }
                for pair in c.pairs {
                    let a = first.apply(pair.first),b = second.apply(pair.second),residual = a-b
                    // Rotate about observed group centroids so distant source
                    // origins do not make translation/rotation nearly singular.
                    let ra = a-first.apply(centers[c.first] ?? .zero),rb = b-second.apply(centers[c.second] ?? .zero)
                    var x:[(Int,Double)] = [],y:[(Int,Double)] = []
                    if let i = offsets[c.first] { x += [(i,1),(i+2,-ra.y)];y += [(i+1,1),(i+2,ra.x)] }
                    if let i = offsets[c.second] { x += [(i,-1),(i+2,rb.y)];y += [(i+1,-1),(i+2,-rb.x)] }
                    for (row,error) in [(x,residual.x),(y,residual.y)] {
                        for (i,u) in row {
                            g[i] += u*error
                            for (j,v) in row { h[i*dimension+j] += u*v }
                        }
                    }
                }
            }
            guard let step = linearStep(h,gradient:g,dimension:dimension) else { throw Failure.notConverged }
            let change = step.map(abs).max() ?? .infinity
            if change<1e-8 { converged = true;break }
            let before = objective(poses)
            guard before.isFinite else { throw Failure.invalidEvidence }
            var accepted = false,scale = 1.0
            for _ in 0..<20 {
                var candidate = poses
                for id in variables {
                    guard let i = offsets[id],let old = poses[id] else { throw Failure.invalidEvidence }
                    let rotation = old.rotation+step[i+2]*scale,center = centers[id] ?? .zero
                    let pivot = old.apply(center)+Point2D(x:step[i]*scale,y:step[i+1]*scale)
                    candidate[id] = .init(translation:pivot-Transform2D(translation:.zero,rotation:rotation).apply(center),rotation:rotation)
                }
                let after = objective(candidate)
                if after.isFinite,after<=before {
                    poses = candidate;accepted = true;break
                }
                scale *= 0.5
            }
            guard accepted else { throw Failure.notConverged }
        }
        guard converged else { throw Failure.notConverged }
        let residual = constraints.flatMap { c in c.pairs.map { (poses[c.first] ?? .identity).apply($0.first).distance(to:(poses[c.second] ?? .identity).apply($0.second)) } }.max() ?? .infinity
        guard residual <= tolerance else { throw Failure.inconsistent }
        return .init(anchor:anchor,constraints:constraints,corrections:poses,maximumResidual:residual)
    }
    /// Bounded (at most87 unknowns) diagonally scaled normal-equation solve.
    /// No scale/shear parameters, regularization prior or orthogonal snapping.
    /// Partial pivoting rejects an unobservable/singular network explicitly.
    private static func linearStep(_ h:[Double],gradient:[Double],dimension:Int) -> [Double]? {
        guard dimension>0,dimension<=87,h.count==dimension*dimension,gradient.count==dimension,
              h.allSatisfy(\.isFinite),gradient.allSatisfy(\.isFinite) else { return nil }
        let scales = (0..<dimension).map {sqrt(h[$0*dimension+$0])}
        guard scales.allSatisfy({$0.isFinite && $0>1e-12}) else { return nil }
        var matrix = h,rhs = gradient.indices.map {-gradient[$0]/scales[$0]}
        for i in 0..<dimension { for j in 0..<dimension { matrix[i*dimension+j] /= scales[i]*scales[j] } }
        for column in 0..<dimension {
            guard let pivot = (column..<dimension).max(by:{abs(matrix[$0*dimension+column])<abs(matrix[$1*dimension+column])}),
                  abs(matrix[pivot*dimension+column])>1e-12 else { return nil }
            if pivot != column {
                for j in column..<dimension { matrix.swapAt(column*dimension+j,pivot*dimension+j) }
                rhs.swapAt(column,pivot)
            }
            for i in (column+1)..<dimension {
                let factor = matrix[i*dimension+column]/matrix[column*dimension+column]
                matrix[i*dimension+column] = 0
                for j in (column+1)..<dimension { matrix[i*dimension+j] -= factor*matrix[column*dimension+j] }
                rhs[i] -= factor*rhs[column]
            }
        }
        var result = Array(repeating:0.0,count:dimension)
        for i in (0..<dimension).reversed() {
            var value = rhs[i]
            for j in (i+1)..<dimension { value -= matrix[i*dimension+j]*result[j] }
            result[i] = value/matrix[i*dimension+i]
        }
        let step = result.enumerated().map {$0.element/scales[$0.offset]}
        return step.allSatisfy(\.isFinite) ? step : nil
    }
    static func applying(_ record:Record,to floor:ProjectLayoutRevision.Floor) throws -> ProjectLayoutRevision.Floor {
        let allowed = Set(floor.sources.map(\.id)+floor.house.allRooms.map {"room:"+$0.id.uuidString})
        try validate(record,allowedKeys:allowed)
        if let applied = floor.jointPlacement {
            try validate(applied,allowedKeys:allowed)
            // No movement is required for evidence already applied to these
            // scoped sources, even if a roof/beam was attached afterwards.
            if samePlacement(applied,record) { return floor }
        }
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


extension JointRoomPlacement {
    struct ConnectionProposal:Identifiable {
        var id:Int
        var constraint:Constraint
        var supportingCorners:Int
    }
    struct ConnectionDiscovery {
        var proposals:[ConnectionProposal] = []
        var requiresCornerReview = false
        var exceedsMatchLimit = false
    }
    private static func checkGroups(_ first:Group,_ second:Group) throws {
        guard !first.id.isEmpty,!second.id.isEmpty,first.id != second.id,
              !first.roomIDs.isEmpty,!second.roomIDs.isEmpty,first.roomIDs.isDisjoint(with:second.roomIDs),
              Set(first.house.allRooms.map(\.id)) == first.roomIDs,first.house.allRooms.count == first.roomIDs.count,
              Set(second.house.allRooms.map(\.id)) == second.roomIDs,second.house.allRooms.count == second.roomIDs.count else { throw Failure.invalidEvidence }
    }
    /// A selected source pair is searched in the same floor-space coordinates
    /// as manual matching. Results are suggestions, never accepted constraints.
    static func discoverConnections(first:Group,second:Group) throws -> ConnectionDiscovery {
        try checkGroups(first,second)
        let found = RoomFeatureAlignment.discover(candidate:first.house,floor:second.house)
        var result = ConnectionDiscovery(requiresCornerReview:found.requiresCornerReview)
        for proposal in found.proposals {
            guard proposal.matches.count <= 100 else { result.exceedsMatchLimit = true;continue }
            let constraint = try makeConstraint(first:first,second:second,firstPoints:proposal.matches.map(\.local),secondPoints:proposal.matches.map(\.floor))
            result.proposals.append(.init(id:proposal.id,constraint:constraint,supportingCorners:proposal.supportingCorners))
        }
        return result
    }
    static func makeConstraint(first:Group,second:Group,firstPoints:[Point2D],secondPoints:[Point2D]) throws -> Constraint {
        try checkGroups(first,second)
        guard (2...100).contains(firstPoints.count),firstPoints.count == secondPoints.count,
              Set(firstPoints).count == firstPoints.count,Set(secondPoints).count == secondPoints.count else { throw Failure.invalidEvidence }
        func supported(_ points:[Point2D],by house:House) -> Bool {
            let features = house.allRooms.flatMap { room in
                (room.walls.flatMap {[$0.start,$0.end]}+room.openings.flatMap {[$0.segment.start,$0.segment.end]}).map(room.transform.apply)
            }
            return points.allSatisfy { p in
                p.x.isFinite && p.y.isFinite && abs(p.x) < 100_000 && abs(p.y) < 100_000 && features.contains {$0.distance(to:p) <= 1e-6}
            }
        }
        guard supported(firstPoints,by:first.house),supported(secondPoints,by:second.house) else { throw Failure.invalidEvidence }
        _ = try RoomFeatureAlignment.solve(zip(firstPoints,secondPoints).map {.init(local:$0.0,floor:$0.1)})
        return .init(first:first.id,second:second.id,pairs:zip(firstPoints,secondPoints).map {.init(first:$0.0,second:$0.1)})
    }
    static func sameConnection(_ a:Constraint,_ b:Constraint) -> Bool {
        if a.first == b.first && a.second == b.second { return Set(a.pairs) == Set(b.pairs) }
        if a.first == b.second && a.second == b.first { return Set(a.pairs) == Set(b.pairs.map {.init(first:$0.second,second:$0.first)}) }
        return false
    }
}


extension JointRoomPlacement {
    private static func samePlacement(_ a:Record,_ b:Record) -> Bool {
        // These feature coordinates describe the already applied step's input
        // frame. Re-solving the same evidence is not a new delta in the current
        // frame, even if summation order changes its last numerical digits.
        guard a.anchor == b.anchor,a.source == b.source,a.method == b.method,a.accuracyMm == b.accuracyMm,
              a.constraints.count == b.constraints.count,Set(a.corrections.keys) == Set(b.corrections.keys) else { return false }
        var remaining = b.constraints
        for constraint in a.constraints {
            guard let index = remaining.firstIndex(where:{sameConnection(constraint,$0)}) else { return false }
            remaining.remove(at:index)
        }
        return remaining.isEmpty
    }
}


extension JointRoomPlacement {
    /// Validate stored proof without re-running iterative joint optimization on
    /// every journal read. Check the actual residuals of the stated rigid poses.
    static func validate(_ record:Record,allowedKeys:Set<String>) throws {
        let keys = Set(record.corrections.keys)
        guard record.source == "entered",record.method == "confirmedFeatureMatchesJointRigidLeastSquares",record.accuracyMm == nil,
              record.maximumResidual.isFinite,(0...0.1).contains(record.maximumResidual),
              (2...30).contains(keys.count),keys.isSubset(of:allowedKeys),record.corrections[record.anchor] == .identity,
              (1...200).contains(record.constraints.count),record.corrections.values.allSatisfy({$0.translation.x.isFinite && $0.translation.y.isFinite && $0.rotation.isFinite}) else { throw Failure.invalidEvidence }
        var connected:Set<String> = [record.anchor],actual = 0.0
        for constraint in record.constraints {
            guard constraint.first != constraint.second,let a = record.corrections[constraint.first],let b = record.corrections[constraint.second],
                  (2...100).contains(constraint.pairs.count),constraint.pairs.allSatisfy({p in
                      [p.first,p.second].allSatisfy {$0.x.isFinite && $0.y.isFinite && abs($0.x) < 100_000 && abs($0.y) < 100_000}
                  }) else { throw Failure.invalidEvidence }
            // Every edge must retain sufficient noncollapsed rigid evidence.
            _ = try RoomFeatureAlignment.solve(constraint.pairs.map {.init(local:$0.first,floor:$0.second)},maximumResidual:0.1000001)
            for pair in constraint.pairs {
                let residual = a.apply(pair.first).distance(to:b.apply(pair.second))
                guard residual.isFinite else { throw Failure.invalidEvidence }
                actual = max(actual,residual)
            }
        }
        for _ in keys.indices {
            for constraint in record.constraints where connected.contains(constraint.first) || connected.contains(constraint.second) {
                connected.insert(constraint.first);connected.insert(constraint.second)
            }
        }
        guard connected == keys,actual <= 0.1000001,abs(actual-record.maximumResidual) <= 1e-7 else { throw Failure.inconsistent }
    }
}
