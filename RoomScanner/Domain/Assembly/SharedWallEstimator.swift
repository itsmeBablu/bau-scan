import Foundation

enum SharedWallEstimator {
    struct Settings {
        var maximumRegistrationResidual = 0.03
        var maximumAngleDegrees = 3.0
        var minimumSharedHeight = 1.0
        var minimumOverlap = 0.3
        var openingExclusion = 0.1
        var sampleCount = 9
    }
    enum Reason:String {
        case invalidGeometry,notIndependent,registrationResidual,sharedHeight,notParallel,notOpposing,shortOverlap,openingOcclusion,wrongSide,unstableSamples,roomSpaceBetweenFaces
        var message:String {
            switch self {
            case .invalidGeometry:return "Invalid wall evidence; review the original observations."
            case .notIndependent:return "Independent registration is missing; match a doorway and a separate corner first."
            case .registrationResidual:return "Registration residual exceeds the thickness gate; review matching features."
            case .sharedHeight:return "The wall observations do not share enough height."
            case .notParallel:return "The observed faces are not parallel enough for thickness estimation."
            case .notOpposing:return "The room sides do not oppose each other; review room boundaries."
            case .shortOverlap:return "The wall observations overlap too little; capture more of both faces."
            case .openingOcclusion:return "Openings leave too few unobstructed wall samples."
            case .wrongSide:return "The observed faces do not bound space outside both rooms."
            case .unstableSamples:return "Too few consistent thickness samples remain; verify a reveal independently."
            case .roomSpaceBetweenFaces:return "Room or corridor space lies between these faces; they do not establish one wall thickness."
            }
        }
    }
    struct Evaluation:Identifiable {
        var measurement:SharedWallMeasurement
        var reason:Reason?
        var sampleCount:Int
        var median:Double?
        var medianAbsoluteDeviation:Double?
        var blockingRoomIDs:[UUID] = []
        var id:String { measurement.roomIDs.map(\.uuidString).sorted().joined(separator:"/")+"/"+measurement.wallIDs.map(\.uuidString).sorted().joined(separator:"/") }
    }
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
        /// Only the original-capture adapter may supply this. Arbitrary placed
        /// room transforms do not establish a shared native coordinate frame.
        var originalCaptureID:UUID? = nil
    }
    static func estimate(_ a:Face,_ b:Face) -> SharedWallMeasurement {
        evaluate(a,b).measurement
    }
    static func evaluate(_ a:Face,_ b:Face,settings:Settings = .init()) -> Evaluation {
        func unknown(_ reason:Reason,samples:Int = 0) -> Evaluation {
            .init(measurement:.init(roomIDs:[a.roomID,b.roomID],wallIDs:[a.wallID,b.wallID],source:.unknown,locked:false),reason:reason,sampleCount:samples)
        }
        guard [settings.maximumRegistrationResidual,settings.maximumAngleDegrees,settings.minimumSharedHeight,settings.minimumOverlap,settings.openingExclusion].allSatisfy({ $0.isFinite && $0 > 0 }),
              (3...99).contains(settings.sampleCount),settings.maximumAngleDegrees < 90,
              a.roomID != b.roomID,a.wallID != b.wallID,
              [a.segment.start.x,a.segment.start.y,a.segment.end.x,a.segment.end.y,b.segment.start.x,b.segment.start.y,b.segment.end.x,b.segment.end.y,a.bottom,a.top,b.bottom,b.top,a.inward.x,a.inward.y,b.inward.x,b.inward.y].allSatisfy(\.isFinite) else { return unknown(.invalidGeometry) }
        guard (a.openings+b.openings).allSatisfy({ [$0.start.x,$0.start.y,$0.end.x,$0.end.y].allSatisfy(\.isFinite) }) else { return unknown(.invalidGeometry) }
        let originalFrame = a.originalCaptureID != nil && a.originalCaptureID == b.originalCaptureID
        guard originalFrame || (a.independentlyRegistered && b.independentlyRegistered) else { return unknown(.notIndependent) }
        if !originalFrame {
            guard a.registrationResidual.isFinite,b.registrationResidual.isFinite,a.registrationResidual >= 0,b.registrationResidual >= 0,
                  a.registrationResidual <= settings.maximumRegistrationResidual,b.registrationResidual <= settings.maximumRegistrationResidual else { return unknown(.registrationResidual) }
        }
        guard min(a.top,b.top)-max(a.bottom,b.bottom) >= settings.minimumSharedHeight else { return unknown(.sharedHeight) }
        guard a.segment.length > settings.minimumOverlap,b.segment.length > settings.minimumOverlap else { return unknown(.shortOverlap) }
        let u = a.segment.direction,v = b.segment.direction
        guard abs(u.x*v.x+u.y*v.y) >= cos(settings.maximumAngleDegrees * .pi/180) else { return unknown(.notParallel) }
        // Inward vectors are oriented face normals, not arbitrary opposite
        // directions. A diagonal/scaled vector can otherwise satisfy the side
        // checks and incorrectly qualify the space between unrelated faces.
        guard abs(a.inward.x*a.inward.x+a.inward.y*a.inward.y-1) <= 1e-6,
              abs(b.inward.x*b.inward.x+b.inward.y*b.inward.y-1) <= 1e-6,
              abs(u.x*a.inward.x+u.y*a.inward.y) <= 1e-6,
              abs(v.x*b.inward.x+v.y*b.inward.y) <= 1e-6 else { return unknown(.invalidGeometry) }
        guard a.inward.x*b.inward.x+a.inward.y*b.inward.y < -0.9 else { return unknown(.notOpposing) }
        func along(_ point:Point2D) -> Double { let d=point-a.segment.start;return d.x*u.x+d.y*u.y }
        let low = max(0,min(along(b.segment.start),along(b.segment.end)))
        let high = min(a.segment.length,max(along(b.segment.start),along(b.segment.end)))
        guard high-low >= settings.minimumOverlap else { return unknown(.shortOverlap) }
        var separations:[Double] = []
        var occluded = 0
        var wrongSide = 0
        for i in 0..<settings.sampleCount {
            let p = a.segment.start+u*(low+(high-low)*(Double(i)+0.5)/Double(settings.sampleCount))
            let q = b.segment.closestPoint(to:p)
            guard !a.openings.contains(where:{ $0.distance(to:p) < settings.openingExclusion }),!b.openings.contains(where:{ $0.distance(to:q) < settings.openingExclusion }) else { occluded += 1;continue }
            // Neighboring finished faces must lie behind each room's inward normal.
            let gap = q-p
            guard gap.x*a.inward.x+gap.y*a.inward.y < 0,
                  (-gap.x)*b.inward.x+(-gap.y)*b.inward.y < 0 else { wrongSide += 1;continue }
            separations.append(p.distance(to:q))
        }
        // A visible contradiction is not an isolated thickness outlier. Keeping
        // only the convenient half of crossing faces fabricates a narrow wall.
        guard wrongSide == 0 else { return unknown(.wrongSide,samples:separations.count) }
        guard separations.count >= 3 else { return unknown(occluded > 0 ? .openingOcclusion : .wrongSide,samples:separations.count) }
        let measurement = SharedWallMeasurement.estimate(roomIDs:[a.roomID,b.roomID],wallIDs:[a.wallID,b.wallID],separations:separations,independentlyRegistered:true)
        let sorted = separations.sorted(),median = sorted[sorted.count/2],deviations = separations.map { abs($0-median) }.sorted()
        return .init(measurement:measurement,reason:measurement.thickness == nil ? .unstableSamples : nil,sampleCount:separations.count,median:median,medianAbsoluteDeviation:deviations[deviations.count/2])
    }
}

extension SharedWallEstimator {
    /// Existing room transforms alone do not prove independent registration.
    /// Both contributors need distinct retained source records and a separate
    /// corner beyond a doorway baseline. Preset thickness is never an input.
    static func proposals(_ floor:ProjectLayoutRevision.Floor) -> [SharedWallMeasurement] {
        reviews(floor).compactMap { $0.reason == nil ? $0.measurement : nil }
    }
    static func reviews(_ floor:ProjectLayoutRevision.Floor) -> [Evaluation] {
        guard floor.jointPlacement == nil else { return [] }
        let records = (floor.roomRegistrations ?? []).filter { record in
            floor.sources.contains(record.source) && (try? record.validate()) != nil
        }
        let house = floor.observationHouse
        guard house.allRooms.count <= 100,house.allRooms.reduce(0,{$0+$1.walls.count}) <= 1000 else { return [] }
        let excluded = floor.excludedPartitionWallIDs
        var faces:[(face:Face,source:ProjectReference?,story:Int)] = []
        for story in house.stories { for room in story.rooms where room.story == story.index {
            let matches = records.filter { record in record.roomIDs.contains(room.id) || room.sourceCaptureID.map { record.roomIDs.contains($0) } == true }
            guard matches.count <= 1,room.floorOutlineSource != .boundsEstimate else { continue }
            let registration = matches.first
            let quality = registration.flatMap { RegistrationQuality.report(matches:$0.matches,transform:$0.transform) }
            let polygon = room.floorPolygon.map(room.transform.apply)
            guard polygon.count >= 3,Polygon2D.triangulation(polygon).complete else { continue }
            for wall in room.walls where wall.confidence >= .medium && !excluded.contains(wall.id) {
                let segment = Segment2D(start:room.transform.apply(wall.start),end:room.transform.apply(wall.end))
                let normal = segment.leftNormal,mid = segment.midpoint
                let left = Polygon2D.contains(polygon,mid+normal*0.05),right = Polygon2D.contains(polygon,mid-normal*0.05)
                guard left != right else { continue }
                let openings = room.openings.filter { $0.wallID == wall.id }.map { Segment2D(start:room.transform.apply($0.segment.start),end:room.transform.apply($0.segment.end)) }
                faces.append((Face(roomID:room.id,wallID:wall.id,segment:segment,inward:left ? normal : normal * -1,bottom:0,top:wall.height,openings:openings,independentlyRegistered:quality?.evidence == .redundant,registrationResidual:registration?.maximumResidual ?? .infinity),registration?.source,story.index))
            }
        } }
        return evaluatePairs(faces,occupiedFloors:occupiedFloors(in:house))
    }
    struct OccupiedFloor {
        var roomID:UUID
        var story:Int
        var polygon:[Point2D]
        var bounds:Rect2D
    }
    static func occupiedFloors(in house:House) -> [OccupiedFloor] {
        house.stories.flatMap { story in story.rooms.compactMap { room -> OccupiedFloor? in
            guard room.floorOutlineSource != .boundsEstimate,room.floorPolygon.count <= 1000,
                  Polygon2D.triangulation(room.floorPolygon).complete else { return nil }
            let polygon = room.floorPolygon.map(room.transform.apply)
            return .init(roomID:room.id,story:story.index,polygon:polygon,bounds:.bounding(polygon))
        } }
    }
    static func evaluatePairs(_ faces:[(face:Face,source:ProjectReference?,story:Int)],occupiedFloors:[OccupiedFloor]) -> [Evaluation] {
        guard faces.count <= 1000 else { return [] }
        var result:[Evaluation] = [],seen = Set<String>()
        for i in faces.indices { for j in faces.indices where j > i && faces[i].face.roomID != faces[j].face.roomID && faces[i].story == faces[j].story {
            if let source = faces[i].source,source == faces[j].source { continue }
            // A midpoint-only test drops a short face overlapping one end of
            // a longer face and depends on room order. Symmetric expanded bounds
            // are only a broad phase; evaluate still requires overlap, opposing
            // sides, registration, height and consistent unobstructed samples.
            // Use the existing model's <2 m admissible range, not a 0.5 m
            // construction preset that rejects wide walls depending on rotation.
            let a = faces[i].face.segment,b = faces[j].face.segment
            let boundsA = Rect2D.bounding([a.start,a.end]).insetBy(2)
            let boundsB = Rect2D.bounding([b.start,b.end])
            guard boundsA.minX <= boundsB.maxX,boundsB.minX <= boundsA.maxX,
                  boundsA.minY <= boundsB.maxY,boundsB.minY <= boundsA.maxY else { continue }
            var value = evaluate(faces[i].face,faces[j].face)
            if value.reason == nil {
                let blocking = blockingFloors(between:faces[i].face,and:faces[j].face,
                    floors:occupiedFloors.filter {$0.story == faces[i].story})
                if !blocking.isEmpty {
                    value.measurement = .init(roomIDs:value.measurement.roomIDs,wallIDs:value.measurement.wallIDs,source:.unknown,locked:false)
                    value.reason = .roomSpaceBetweenFaces;value.blockingRoomIDs = blocking
                }
            }
            let key = value.id
            if seen.insert(key).inserted { result.append(value) }
        } }
        return result.sorted { $0.id < $1.id }
    }
    private static func blockingFloors(between a:Face,and b:Face,floors:[OccupiedFloor]) -> [UUID] {
        let u = a.segment.direction
        func along(_ p:Point2D) -> Double { let d = p-a.segment.start;return d.x*u.x+d.y*u.y }
        let low = max(0,min(along(b.segment.start),along(b.segment.end)))
        let high = min(a.segment.length,max(along(b.segment.start),along(b.segment.end)))
        var blocking = Set<UUID>()
        for i in 0..<9 {
            let p = a.segment.start+u*(low+(high-low)*(Double(i)+0.5)/9)
            let q = b.segment.closestPoint(to:p)
            guard !a.openings.contains(where:{$0.distance(to:p)<0.1}),!b.openings.contains(where:{$0.distance(to:q)<0.1}) else { continue }
            let gap = Segment2D(start:p,end:q),bounds = Rect2D.bounding([p,q])
            for floor in floors where !blocking.contains(floor.roomID) {
                guard bounds.minX <= floor.bounds.maxX,floor.bounds.minX <= bounds.maxX,
                      bounds.minY <= floor.bounds.maxY,floor.bounds.minY <= bounds.maxY else { continue }
                if crossesInterior(gap,polygon:floor.polygon) { blocking.insert(floor.roomID) }
            }
        }
        return blocking.sorted {$0.uuidString < $1.uuidString}
    }
    private static func crossesInterior(_ segment:Segment2D,polygon:[Point2D]) -> Bool {
        let d = segment.end-segment.start
        guard segment.length > 0.002 else { return false }
        var cuts = [0.0,1.0]
        for i in polygon.indices {
            let a = polygon[i],b = polygon[(i+1)%polygon.count],edge = b-a
            let cross = d.x*edge.y-d.y*edge.x
            guard abs(cross)>1e-12 else { continue }
            let delta = a-segment.start
            let t = (delta.x*edge.y-delta.y*edge.x)/cross
            let v = (delta.x*d.y-delta.y*d.x)/cross
            if t>0,t<1,v>=0,v<=1 { cuts.append(t) }
        }
        cuts.sort()
        for (start,end) in zip(cuts,cuts.dropFirst()) where (end-start)*segment.length>0.002 {
            let p = segment.start+d*((start+end)/2)
            guard Polygon2D.contains(polygon,p) else { continue }
            let edgeDistance = polygon.indices.map { Segment2D(start:polygon[$0],end:polygon[($0+1)%polygon.count]).distance(to:p) }.min() ?? 0
            if edgeDistance>0.001 { return true }
        }
        return false
    }
}
