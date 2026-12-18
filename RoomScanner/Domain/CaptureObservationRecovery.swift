import Foundation
import simd

/// Conservative support from repeated live RoomPlan observations, not inferred
/// walls from furniture or labels. The original processed Apple result is kept.
enum CaptureObservationRecovery {
    struct Evidence:Codable,Equatable {
        let roomID:UUID
        let surface:ScanSurface
        let snapshots:[UUID]
        let highConfidenceSnapshots:[UUID]
    }
    struct Report:Codable,Equatable {
        var schemaVersion = 2
        var surfaces:[Evidence] = []
        var applied = true
    }
    private struct Observation { let snapshot:UUID; let surface:ScanSurface }

    static func recover(_ final:StructureInput,snapshots:[ScanInput]) -> (StructureInput,Report) {
        // Separately captured rooms already provide their own boundaries. This
        // fallback is restricted to a continuous, semantically combined room.
        guard final.rooms.count == 1,let room = final.rooms.first,
              Set(room.sectionLabels.filter { $0 != .unidentified }).count > 1,
              snapshots.count <= 256,room.surfaces.count <= 2000 else { return (final,Report()) }
        let finalWalls = room.walls
        guard Set(finalWalls.map(\.id)).count == finalWalls.count else { return (final,Report()) }
        let byID = Dictionary(uniqueKeysWithValues:finalWalls.map { ($0.id,$0) })
        var observations:[UUID:[Observation]] = [:],seen = Set<UUID>()
        for snapshot in snapshots.sorted(by:{ $0.id.uuidString < $1.id.uuidString }) where seen.insert(snapshot.id).inserted && snapshot.surfaces.count <= 2000 {
            // Require multiple surviving wall anchors to establish that these
            // observations still use the final capture's coordinate frame.
            guard Set(snapshot.surfaces.map(\.id)).count == snapshot.surfaces.count else { continue }
            let shared = snapshot.walls.filter { byID[$0.id] != nil }
            let anchors = shared.filter { surface in
                guard let match = byID[surface.id] else { return false }
                let delta = center(surface)-center(match),n = segment(match).leftNormal
                // A wall's midpoint moves as its observed extent grows. Its
                // supporting plane, rather than midpoint, anchors the frame.
                return abs(delta.x*n.x+delta.y*n.y) <= 0.2 && parallel(surface,match) &&
                    abs(Double(surface.transform.translation.y-match.transform.translation.y)) <= 0.2
            }
            let nonparallel = anchors.contains { a in anchors.contains { b in
                let x = direction(a).normalized,y = direction(b).normalized
                return abs(x.x*y.x+x.y*y.y) < cos(10 * .pi / 180)
            } }
            guard anchors.count >= max(2,(shared.count*2+2)/3),nonparallel else { continue }
            for surface in snapshot.surfaces where valid(surface) && surface.confidence >= .medium && (surface.category == .wall || surface.category == .door) {
                observations[surface.id,default:[]].append(.init(snapshot:snapshot.id,surface:surface))
            }
        }
        var stable:[Evidence] = []
        let finalIDs = Set(room.surfaces.map(\.id))
        for id in observations.keys.sorted(by:{ $0.uuidString < $1.uuidString }) {
            let values = (observations[id] ?? []).sorted { a,b in
                a.surface.confidence == b.surface.confidence ? a.snapshot.uuidString < b.snapshot.uuidString : a.surface.confidence > b.surface.confidence
            }
            var best:[Observation] = [],representative:ScanSurface?
            for value in values {
                let cluster = values.filter { compatible(value.surface,$0.surface) }
                if cluster.count > best.count { best = cluster; representative = value.surface }
            }
            guard let surface = representative else { continue }
            let high = best.filter { $0.surface.confidence == .high }.count
            let supported = high >= 3 || (surface.category == .wall && best.count >= 5)
            guard supported else { continue }
            if surface.category == .wall {
                if let original = byID[id] {
                    guard extends(surface,original) else { continue }
                } else if finalIDs.contains(id) { continue }
                guard Double(surface.dimensions.x) >= 1.0,missingLength(surface,among:finalWalls) >= 0.8 else { continue }
            } else {
                guard !finalIDs.contains(id),!room.openings.contains(where:{ apertureMatches(surface,$0) }) else { continue }
            }
            stable.append(.init(roomID:room.id,surface:surface,snapshots:best.map(\.snapshot).sorted { $0.uuidString < $1.uuidString },highConfidenceSnapshots:best.filter { $0.surface.confidence == .high }.map(\.snapshot).sorted { $0.uuidString < $1.uuidString }))
        }
        // A disappearing wall needs a repeatedly observed hosted door. A door
        // needs a surviving or independently supported wall; never float it.
        let supportedWalls = stable.filter { wall in
            wall.surface.category == .wall && stable.contains { door in
                door.surface.category == .door && door.surface.parentID == wall.surface.id &&
                Set(door.snapshots).intersection(wall.snapshots).count >= 3 &&
                hosted(door.surface,on:wall.surface)
            }
        }
        let hosts = finalWalls.filter { wall in !supportedWalls.contains {$0.surface.id == wall.id} }+supportedWalls.map(\.surface)
        let doors = stable.filter { door in door.surface.category == .door && hosts.contains { hosted(door.surface,on:$0) } }
        let recovered = supportedWalls+doors
        guard recovered.count <= 64 else { return (final,Report()) }
        var result = final
        let recoveredIDs = Set(recovered.map { $0.surface.id })
        result.rooms[0].surfaces.removeAll { recoveredIDs.contains($0.id) }
        result.rooms[0].surfaces += recovered.map(\.surface)
        return (result,Report(surfaces:recovered))
    }
    static func applying(_ report:Report?,to final:StructureInput) throws -> StructureInput {
        guard let report else { return final }
        guard (1...2).contains(report.schemaVersion),report.surfaces.count <= 64,
              Set(report.surfaces.map { $0.surface.id }).count == report.surfaces.count else { throw CocoaError(.fileReadCorruptFile) }
        if report.surfaces.isEmpty { return final }
        guard final.rooms.count == 1,let room = final.rooms.first,
              Set(room.sectionLabels.filter { $0 != .unidentified }).count > 1 else { throw CocoaError(.fileReadCorruptFile) }
        let originalIDs = Set(room.surfaces.map(\.id))
        for value in report.surfaces {
            let all = Set(value.snapshots),high = Set(value.highConfidenceSnapshots)
            guard value.roomID == room.id,valid(value.surface),
                  all.count == value.snapshots.count,all.count <= 256,high.count == value.highConfidenceSnapshots.count,
                  high.isSubset(of:all),value.surface.confidence >= .medium,
                  high.count >= 3 || (value.surface.category == .wall && all.count >= 5),
                  value.surface.category == .wall || value.surface.category == .door else { throw CocoaError(.fileReadCorruptFile) }
        }
        for value in report.surfaces where originalIDs.contains(value.surface.id) {
            guard value.surface.category == .wall,let original = room.walls.first(where:{ $0.id == value.surface.id }),
                  extends(value.surface,original) else { throw CocoaError(.fileReadCorruptFile) }
        }
        let walls = report.surfaces.filter { $0.surface.category == .wall }
        let doors = report.surfaces.filter { $0.surface.category == .door }
        guard doors.allSatisfy({ door in
            !originalIDs.contains(door.surface.id) && !room.openings.contains { apertureMatches(door.surface,$0) }
        }) else { throw CocoaError(.fileReadCorruptFile) }
        guard walls.allSatisfy({Double($0.surface.dimensions.x)>=1 && missingLength($0.surface,among:room.walls)>=0.8}) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let hosts = room.walls.filter { wall in !walls.contains {$0.surface.id == wall.id} }+walls.map(\.surface)
        guard doors.allSatisfy({ door in hosts.contains { hosted(door.surface,on:$0) } }),
              walls.allSatisfy({ wall in doors.contains { door in
                  door.surface.parentID == wall.surface.id && Set(door.snapshots).intersection(wall.snapshots).count >= 3 &&
                  hosted(door.surface,on:wall.surface)
              } }) else { throw CocoaError(.fileReadCorruptFile) }
        guard report.applied else { return final }
        var result = final
        let recoveredIDs = Set(report.surfaces.map { $0.surface.id })
        result.rooms[0].surfaces.removeAll { recoveredIDs.contains($0.id) }
        result.rooms[0].surfaces += report.surfaces.map(\.surface); return result
    }
    private static func hosted(_ door:ScanSurface,on wall:ScanSurface) -> Bool {
        guard door.parentID == wall.id,parallel(door,wall) else { return false }
        let host = segment(wall),aperture = segment(door)
        // A nearby midpoint alone can attach a perpendicular or overhanging
        // aperture. Both jambs must be supported by the observed host extent.
        guard host.distance(to:aperture.start) <= 0.2,host.distance(to:aperture.end) <= 0.2 else { return false }
        let doorBottom = Double(door.transform.translation.y-door.dimensions.y/2)
        let doorTop = Double(door.transform.translation.y+door.dimensions.y/2)
        let wallBottom = Double(wall.transform.translation.y-wall.dimensions.y/2)
        let wallTop = Double(wall.transform.translation.y+wall.dimensions.y/2)
        return doorBottom >= wallBottom-0.2 && doorTop <= wallTop+0.2
    }
    private static func extends(_ observed:ScanSurface,_ final:ScanSurface) -> Bool {
        guard parallel(observed,final),observed.dimensions.x > final.dimensions.x+0.8 else { return false }
        let line = segment(observed)
        // Both existing endpoints must remain supported. Never rotate/move or
        // replace a wall with a conflicting or shorter live estimate.
        let original = segment(final)
        return line.distance(to:original.start) <= 0.2 && line.distance(to:original.end) <= 0.2 &&
            abs(Double(observed.transform.translation.y-final.transform.translation.y)) <= 0.2
    }
    private static func apertureMatches(_ a:ScanSurface,_ b:ScanSurface) -> Bool {
        parallel(a,b) && center(a).distance(to:center(b)) <= 0.3 &&
            abs(Double(a.transform.translation.y-b.transform.translation.y)) <= 0.25 &&
            abs(Double(a.dimensions.x-b.dimensions.x)) <= 0.3
    }
    private static func valid(_ s:ScanSurface) -> Bool {
        let t = s.transform
        return (0..<4).allSatisfy { c in (0..<4).allSatisfy { t[c][$0].isFinite } } &&
            s.dimensions.x.isFinite && s.dimensions.y.isFinite && s.dimensions.x > 0.5 && s.dimensions.x < 30 && s.dimensions.y > 1.5 && s.dimensions.y < 5
    }
    private static func center(_ s:ScanSurface) -> Point2D { Point2D(projecting:s.transform.translation) }
    private static func direction(_ s:ScanSurface) -> Point2D {
        .init(x:Double(s.transform.columns.0.x),y:-Double(s.transform.columns.0.z))
    }
    private static func parallel(_ a:ScanSurface,_ b:ScanSurface) -> Bool {
        let x = direction(a).normalized,y = direction(b).normalized
        return abs(x.x*y.x+x.y*y.y) >= cos(3 * .pi / 180)
    }
    private static func compatible(_ a:ScanSurface,_ b:ScanSurface) -> Bool {
        a.category == b.category && a.parentID == b.parentID && parallel(a,b) &&
        center(a).distance(to:center(b)) <= 0.25 &&
        abs(Double(a.dimensions.x-b.dimensions.x)) <= (a.category == .wall ? 0.35 : 0.15) &&
        abs(Double(a.dimensions.y-b.dimensions.y)) <= 0.2 && abs(Double(a.transform.translation.y-b.transform.translation.y)) <= 0.2
    }
    private static func segment(_ s:ScanSurface) -> Segment2D {
        let half = direction(s).normalized * (Double(s.dimensions.x)/2),c = center(s)
        return .init(start:c-half,end:c+half)
    }
    private static func missingLength(_ s:ScanSurface,among walls:[ScanSurface]) -> Double {
        let line = segment(s),d = line.direction
        func projection(_ p:Point2D) -> Double { let v = p-line.start; return v.x*d.x+v.y*d.y }
        let intervals = walls.filter { wall in
            let delta = center(wall)-line.start
            return parallel(s,wall) && abs(delta.x*line.leftNormal.x+delta.y*line.leftNormal.y) <= 0.15
        }.compactMap { wall -> (Double,Double)? in
            let other = segment(wall),a = projection(other.start),b = projection(other.end)
            let low = max(0,min(a,b)),high = min(line.length,max(a,b))
            return high > low ? (low,high) : nil
        }.sorted { $0.0 < $1.0 }
        var covered = 0.0,end = 0.0
        for interval in intervals { covered += max(0,interval.1-max(end,interval.0)); end = max(end,interval.1) }
        return max(0,line.length-covered)
    }
}
