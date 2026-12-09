import Foundation

enum SharedWallEstimator {
    struct Face {
        var roomID:UUID
        var wallID:UUID
        var segment:Segment2D
        var inward:Point2D
        var bottom:Double
        var top:Double
        var openings:[Segment2D]
        var independentlyRegistered:Bool
        var registrationResidual:Double
    }
    static func estimate(_ a:Face,_ b:Face) -> SharedWallMeasurement {
        func unknown() -> SharedWallMeasurement { .init(roomIDs:[a.roomID,b.roomID],wallIDs:[a.wallID,b.wallID],source:.unknown,locked:false) }
        guard a.roomID != b.roomID,a.wallID != b.wallID,a.independentlyRegistered,b.independentlyRegistered,
              a.registrationResidual.isFinite,b.registrationResidual.isFinite,
              a.registrationResidual <= 0.03,b.registrationResidual <= 0.03,
              min(a.top,b.top)-max(a.bottom,b.bottom) >= 1,
              a.segment.length > 0.3,b.segment.length > 0.3 else { return unknown() }
        let u = a.segment.direction,v = b.segment.direction
        guard abs(u.x*v.x+u.y*v.y) >= cos(3 * .pi/180),a.inward.x*b.inward.x+a.inward.y*b.inward.y < -0.9 else { return unknown() }
        func along(_ point:Point2D) -> Double { let d=point-a.segment.start;return d.x*u.x+d.y*u.y }
        let low = max(0,min(along(b.segment.start),along(b.segment.end)))
        let high = min(a.segment.length,max(along(b.segment.start),along(b.segment.end)))
        guard high-low >= 0.3 else { return unknown() }
        var separations:[Double] = []
        for i in 0..<9 {
            let p = a.segment.start+u*(low+(high-low)*(Double(i)+0.5)/9)
            let q = b.segment.closestPoint(to:p)
            guard !a.openings.contains(where:{ $0.distance(to:p) < 0.1 }),!b.openings.contains(where:{ $0.distance(to:q) < 0.1 }) else { continue }
            // Neighboring finished faces must lie behind each room's inward normal.
            let gap = q-p
            guard gap.x*a.inward.x+gap.y*a.inward.y < 0,
                  (-gap.x)*b.inward.x+(-gap.y)*b.inward.y < 0 else { continue }
            separations.append(p.distance(to:q))
        }
        return SharedWallMeasurement.estimate(roomIDs:[a.roomID,b.roomID],wallIDs:[a.wallID,b.wallID],separations:separations,independentlyRegistered:true)
    }
}

extension SharedWallEstimator {
    /// Existing room transforms alone do not prove independent registration.
    /// Both contributors need distinct retained source records and a separate
    /// corner beyond a doorway baseline. Preset thickness is never an input.
    static func proposals(_ floor:ProjectLayoutRevision.Floor) -> [SharedWallMeasurement] {
        let records = (floor.roomRegistrations ?? []).filter { record in
            guard floor.sources.contains(record.source),(try? record.validate()) != nil,record.maximumResidual <= 0.03,record.matches.count >= 3 else { return false }
            let a = record.matches[0].local,b = record.matches[1].local,axis = (b-a).normalized
            return record.matches.dropFirst(2).contains { match in
                let delta = match.local-a
                return abs(delta.x*axis.y-delta.y*axis.x) >= 0.2
            }
        }
        guard floor.house.allRooms.count <= 100,floor.house.allRooms.reduce(0,{$0+$1.walls.count}) <= 1000 else { return [] }
        var faces:[(face:Face,source:ProjectReference)] = []
        for room in floor.house.allRooms {
            let matches = records.filter { record in record.roomIDs.contains(room.id) || room.sourceCaptureID.map { record.roomIDs.contains($0) } == true }
            guard matches.count == 1,let registration = matches.first,room.floorOutlineSource != .boundsEstimate else { continue }
            let polygon = room.floorPolygon.map(room.transform.apply)
            guard polygon.count >= 3,Polygon2D.triangulation(polygon).complete else { continue }
            for wall in room.walls where wall.confidence >= .medium {
                let segment = Segment2D(start:room.transform.apply(wall.start),end:room.transform.apply(wall.end))
                let normal = segment.leftNormal,mid = segment.midpoint
                let left = Polygon2D.contains(polygon,mid+normal*0.05),right = Polygon2D.contains(polygon,mid-normal*0.05)
                guard left != right else { continue }
                let openings = room.openings.filter { $0.wallID == wall.id }.map { Segment2D(start:room.transform.apply($0.segment.start),end:room.transform.apply($0.segment.end)) }
                faces.append((Face(roomID:room.id,wallID:wall.id,segment:segment,inward:left ? normal : normal * -1,bottom:0,top:wall.height,openings:openings,independentlyRegistered:true,registrationResidual:registration.maximumResidual),registration.source))
            }
        }
        var result:[SharedWallMeasurement] = [],seen = Set<String>()
        for i in faces.indices { for j in faces.indices where j > i && faces[i].source != faces[j].source {
            // Clearly distant faces are not neighboring wall observations.
            guard faces[i].face.segment.distance(to:faces[j].face.segment.midpoint) <= 0.5 else { continue }
            let value = estimate(faces[i].face,faces[j].face)
            guard value.source == .estimatedFromBothRooms,value.thickness != nil else { continue }
            let key = value.wallIDs.map(\.uuidString).sorted().joined(separator:"/")
            if seen.insert(key).inserted { result.append(value) }
        } }
        return result
    }
}
