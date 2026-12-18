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
    /// Pair points on a common transverse line. Projecting onto only the
    /// first face biases tapered walls when room enumeration is reversed.
    private struct Overlap {
        let first: Segment2D
        let second: Segment2D
        let length: Double

        init?(_ a: Segment2D, _ b: Segment2D) {
            let u = a.direction, v = b.direction
            let axis = (u + v * (u.x * v.x + u.y * v.y < 0 ? -1 : 1)).normalized
            func along(_ point: Point2D) -> Double {
                let d = point - a.start
                return d.x * axis.x + d.y * axis.y
            }
            let x = along(a.end), y = along(b.start), z = along(b.end)
            let low = max(0, min(y, z)), high = min(x, max(y, z))
            guard high > low, x.isFinite, y.isFinite, z.isFinite, abs(z - y) > 1e-10 else { return nil }
            func onB(_ t: Double) -> Point2D { b.start + (b.end - b.start) * ((t - y) / (z - y)) }
            length = high - low
            first = .init(start: a.start + (a.end - a.start) * (low / x), end: a.start + (a.end - a.start) * (high / x))
            second = .init(start: onB(low), end: onB(high))
        }

        /// Exclude the same 1 mm boundary band as the previous ray check.
        /// Float transforms can otherwise make a face overlap its own floor.
        var interior: [Point2D] {
            let start = (second.start - first.start).normalized * 0.001
            let end = (second.end - first.end).normalized * 0.001
            return [first.start + start, first.end + end, second.end - end, second.start - start]
        }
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
        guard let overlap = Overlap(a.segment, b.segment), overlap.length >= settings.minimumOverlap else {
            return unknown(.shortOverlap)
        }
        // Signed separation varies linearly. Check both limits, even if an
        // opening hides the crossing or it falls before the first sample.
        for gap in [overlap.second.start - overlap.first.start, overlap.second.end - overlap.first.end] {
            guard gap.length > 0.002, gap.x * a.inward.x + gap.y * a.inward.y < 0,
                  gap.x * b.inward.x + gap.y * b.inward.y > 0 else { return unknown(.wrongSide) }
        }
        var separations:[Double] = []
        var occluded = 0
        for i in 0..<settings.sampleCount {
            let t = (Double(i) + 0.5) / Double(settings.sampleCount)
            let p = overlap.first.start + (overlap.first.end - overlap.first.start) * t
            let q = overlap.second.start + (overlap.second.end - overlap.second.start) * t
            guard !a.openings.contains(where:{ $0.distance(to:p) < settings.openingExclusion }),!b.openings.contains(where:{ $0.distance(to:q) < settings.openingExclusion }) else { occluded += 1;continue }
            separations.append(p.distance(to:q))
        }
        guard separations.count >= 3 else { return unknown(occluded > 0 ? .openingOcclusion : .wrongSide,samples:separations.count) }
        // An opening can mask almost all of a taper. The extrema of
        // the linear separation occur at the ends of the shared interval.
        let startGap = overlap.first.start.distance(to: overlap.second.start)
        let endGap = overlap.first.end.distance(to: overlap.second.end)
        let fullSpread = abs(startGap - endGap)
        guard fullSpread <= 0.020 else { return unknown(.unstableSamples,samples:separations.count) }
        var measurement = SharedWallMeasurement.estimate(roomIDs:[a.roomID,b.roomID],wallIDs:[a.wallID,b.wallID],separations:separations,independentlyRegistered:true)
        if measurement.thickness != nil { measurement.spread = fullSpread }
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
        guard let overlap = Overlap(a.segment, b.segment) else { return [] }
        let footprint = overlap.interior
        let bounds = Rect2D.bounding(footprint)
        var blocking = Set<UUID>()
        // A short corridor or recess can fall entirely between sample rays.
        // Check the whole common strip against observed same-storey interiors.
        for floor in floors {
            guard bounds.minX <= floor.bounds.maxX, floor.bounds.minX <= bounds.maxX,
                  bounds.minY <= floor.bounds.maxY, floor.bounds.minY <= bounds.maxY else { continue }
            if Polygon2D.intersectionArea([footprint, floor.polygon]) > 1e-8 {
                blocking.insert(floor.roomID)
            }
        }
        return blocking.sorted { $0.uuidString < $1.uuidString }
    }
}
