import Foundation
import CryptoKit

/// Rebuild semantic regions from observed architectural walls. Names alone do
/// not partition a room; opening thresholds retain traversable door drawings.
enum AdjustedRoomBoundaries {
    /// Update an existing wall-derived contour only when both incident edges
    /// have supported, non-conflicting corrected endpoints. Captured floor
    /// surfaces and locked clear dimensions are independent evidence.
    static func followingRepairs(original:FloorPlan,adjusted:FloorPlan,lockedWalls:Set<UUID>,tolerance:Double) -> FloorPlan {
        guard original.floorOutlineSource == .wallBoundary,original.floorPolygon.count >= 3,
              original.floorPolygon.count <= 1000,original.walls.count <= 500 else { return adjusted }
        var polygon = original.floorPolygon
        for i in polygon.indices {
            let vertex = original.floorPolygon[i]
            let incident = original.walls.filter { min($0.start.distance(to:vertex),$0.end.distance(to:vertex)) <= tolerance }
            guard incident.count >= 2,!incident.contains(where:{lockedWalls.contains($0.id)}) else { continue }
            var endpoints:[Point2D] = []
            for wall in incident {
                guard let repaired = adjusted.walls.first(where:{$0.id == wall.id}) else { continue }
                endpoints.append(wall.start.distance(to:vertex) < wall.end.distance(to:vertex) ? repaired.start : repaired.end)
            }
            guard endpoints.count == incident.count,let first = endpoints.first,
                  endpoints.allSatisfy({$0.distance(to:first) <= 0.001}),first.distance(to:vertex) <= tolerance else { continue }
            polygon[i] = first
        }
        guard Polygon2D.triangulation(polygon).complete,Polygon2D.area(polygon) > 1e-8,
              polygon.indices.allSatisfy({polygon[$0].distance(to:polygon[($0+1)%polygon.count]) >= 0.01}) else { return adjusted }
        var result = adjusted;result.floorPolygon = polygon;return result
    }

    static func splitSupportedRooms(_ house:House) -> House {
        var result = house
        for si in result.stories.indices {
            result.stories[si].rooms = house.stories[si].rooms.flatMap { room -> [FloorPlan] in
                // An explicit semantic join must not be undone by the generic
                // automatic split toggle on the same captured evidence.
                guard room.joinedFromRoomIDs == nil else { return [room] }
                let scan = ScanInput(id:room.sourceCaptureID ?? room.id,story:room.story,surfaces:[],objects:[])
                var regions = RoomRegionBuilder.rooms(from:room,scan:scan)
                guard regions.count > 1 else { return [room] }
                var names:[String] = []
                for i in regions.indices {
                    let labels = RoomNaming.suggestedLabels(objects:regions[i].objects)
                    regions[i].name = RoomNaming().proposedName(for:labels,existingNames:names)
                    regions[i].label = labels.first ?? .unidentified
                    names.append(regions[i].name)
                }
                return regions
            }
        }
        return result
    }
}


extension AdjustedRoomBoundaries {
    enum JoinFailure:Error { case unsupportedBoundary, invalidIdentity }
    static func joining(_ first:UUID,_ second:UUID,name:String,in floor:ProjectLayoutRevision.Floor) throws -> ProjectLayoutRevision.Floor {
        let active = floor.observationHouse.allRooms
        guard first != second,let a = active.first(where:{$0.id == first}),let b = active.first(where:{$0.id == second}),
              a.story == b.story,a.joinedFromRoomIDs == nil,b.joinedFromRoomIDs == nil,
              a.floorOutlineSource != .boundsEstimate,b.floorOutlineSource != .boundsEstimate,
              !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,name.count <= 120 else { throw JoinFailure.invalidIdentity }
        func surface(_ room:FloorPlan) -> ArchitecturalEnvelope.Face {
            .init(id:room.id,kind:.floor,vertices:room.floorPolygon.map(room.transform.apply).map { .init(x:$0.x,y:0,z:-$0.y) },inferred:false)
        }
        let united = ArchitecturalMeshFaces.stitch([surface(a),surface(b)])
        guard united.count == 1,let boundary = united.first else { throw JoinFailure.unsupportedBoundary }
        let ids = [first,second].sorted { $0.uuidString < $1.uuidString }
        let digest = Array(SHA256.hash(data:Data(ids.map(\.uuidString).joined(separator:"/join/").utf8)).prefix(16))
        let id = UUID(uuid:(digest[0],digest[1],digest[2],digest[3],digest[4],digest[5],digest[6],digest[7],digest[8],digest[9],digest[10],digest[11],digest[12],digest[13],digest[14],digest[15]))
        guard !floor.house.allRooms.contains(where:{$0.id == id}) else { throw JoinFailure.invalidIdentity }
        var merged = a;merged.id = id;merged.name = name.trimmingCharacters(in:.whitespacesAndNewlines);merged.label = .unidentified
        merged.transform = .identity;merged.floorPolygon = boundary.vertices.map { .init(x:$0.x,y:-$0.z) };merged.floorOutlineSource = .wallBoundary
        merged.joinedFromRoomIDs = ids
        merged.joinedCaptureIDs = Array(Set([a.sourceCaptureID ?? a.id,b.sourceCaptureID ?? b.id])).sorted { $0.uuidString < $1.uuidString }
        merged.sourceCaptureID = a.sourceCaptureID == b.sourceCaptureID ? a.sourceCaptureID : nil
        merged.ceilingHeight = min(a.ceilingHeight.lowerBound,b.ceilingHeight.lowerBound)...max(a.ceilingHeight.upperBound,b.ceilingHeight.upperBound)
        merged.walls = [];merged.openings = [];merged.objects = []
        for room in [a,b] {
            for var wall in room.walls {
                wall.segment = .init(start:room.transform.apply(wall.start),end:room.transform.apply(wall.end))
                if let existing = merged.walls.first(where:{$0.id == wall.id}) { guard existing == wall else { throw JoinFailure.invalidIdentity } }
                else { merged.walls.append(wall) }
            }
            for var opening in room.openings {
                opening.center = room.transform.apply(opening.center);opening.angle += room.transform.rotation
                if let existing = merged.openings.first(where:{$0.id == opening.id}) { guard existing == opening else { throw JoinFailure.invalidIdentity } }
                else { merged.openings.append(opening) }
            }
            for var object in room.objects {
                object.center = room.transform.apply(object.center);object.angle += room.transform.rotation
                if let existing = merged.objects.first(where:{$0.id == object.id}) { guard existing == object else { throw JoinFailure.invalidIdentity } }
                else { merged.objects.append(object) }
            }
        }
        var result = floor
        guard let si = result.house.stories.firstIndex(where:{$0.index == a.story}) else { throw JoinFailure.invalidIdentity }
        result.house.stories[si].rooms.append(merged)
        result.alternativeRoomIDs = Array(Set((result.alternativeRoomIDs ?? [])+ids)).sorted { $0.uuidString < $1.uuidString }
        return result
    }
    static func undoJoin(_ roomID:UUID,in floor:ProjectLayoutRevision.Floor) -> ProjectLayoutRevision.Floor {
        guard let joined = floor.house.allRooms.first(where:{$0.id == roomID}),let originals = joined.joinedFromRoomIDs else { return floor }
        var result = floor
        for i in result.house.stories.indices { result.house.stories[i].rooms.removeAll {$0.id == roomID} }
        result.alternativeRoomIDs?.removeAll { originals.contains($0) || $0 == roomID }
        return result
    }
}
